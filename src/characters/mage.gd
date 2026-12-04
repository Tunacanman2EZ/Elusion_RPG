# mage character — glass-cannon caster that drops AOE damage at the cursor.
#
# THIS COMMENT USED TO START MID-SENTENCE. The opening lines were lost at some
# point and the file began "# - high stamina growth", a bullet belonging to a
# list whose heading no longer existed. Nothing breaks when a header goes
# missing, which is why it stayed missing.
#
# class identity:
# - lowest HP in the game (squishy floor) and the deepest mana pool
# - high stamina growth — kiting survival fuel, not flee
# - 1 ability: stalagmite drop, drops at cursor for AOE damage
# - magic skill climbs 50% faster than for any other class (see
#   _set_skill_proficiency)
#
# THE STAT CURVE IS NOT WRITTEN DOWN HERE ON PURPOSE. It lives in
# data/classes/mage.tres and nowhere else. It used to be listed here too, which
# is a second copy nobody can check against the first — the moment the .tres is
# retuned the comment is a lie that reads like documentation. CLASS_DATA below
# is the one source.
#
# animation flow:
# - mage plays directional cast animation (attackdown/up/left/right) with
#   6 frames each. frame 3 is the visual peak (staff orb glowing).
# - spell scene plays its own 8-frame "fall" animation independently in the
#   world at cursor position. damages on frame 4 (impact).
# - both animations run in parallel and complete independently.
#
# kite-while-casting:
# mage does NOT set is_attacking = true when casting. this lets the player
# move while spell drops at cursor — essential for ranged class survival.
# the spell spawns immediately on call, so even if walk animation overrides
# the cast animation visually, the stalagmite still drops correctly.
#
# input model:
# - spacebar OR left-click → player.gd's _poll_attack_pressed() → this class's
#   attack_action() → the cast. mage used to poll right-click privately; that
#   copy is gone, because attack_action() IS the cast and the shared path lands
#   on exactly the spell the private poll was reaching for.
# - since 0.181.0 the press STARTS A CHARGE (THE CHARGED STALAGMITE, below)
#   and letting go casts it; with the Meteorite it is still the meteor, at
#   once. Right-click is THE CHAIN (below), every staff.
extends "res://src/characters/player.gd"

const CircleLasers := preload("res://src/projectiles/circlelasers.gd")
const ChainLightning := preload("res://src/projectiles/chainlightning.gd")

# This class's stat curve. See ClassData — hp_base and friends used to be
# literals in _set_stat_curve() below, which meant the server knew your level
# and your class and still could not work out your maximum health.
const CLASS_DATA := preload("res://data/classes/mage.tres")
# How fast this class walks, before agility and sprinting (player.gd). A
# constant so the exporter can read it: presence.py holds a character to it
# (gamedata.py, "COMBAT BOUNDS").
const CLASS_SPEED := 165


# =============================================================================
# EXPORTED SETTINGS
# =============================================================================

# the stalagmite spell scene — assigned in the inspector on mage.tscn
@export var target_circle_scene: PackedScene

# THE METEORITE'S ATTACK, in place of the stalagmite while one is equipped. Same
# mana, same cooldown and the same damage formula - the weapon's own damage and
# the bigger hit are the upgrade. See meteor.gd.
const METEOR_SCENE := preload("res://scene/projectiles/meteor.tscn")

# A double cast's second meteor lands this far from the first, in a random
# direction: far enough apart to read as two strikes and to reach enemies the
# first missed, close enough that both are where the player aimed. The two hit
# areas (22 each) still overlap a little at the near end.
const METEOR_SPREAD_MIN := 30.0
const METEOR_SPREAD_MAX := 40.0

# ...and starts falling this much later, so the two land one after the other.
const METEOR_SECOND_DELAY := 0.18

# THE SPIKE FINDS ITS MARK (0.70.0). The owner: "mage is the weakest of all my
# chars ... a single ice spike is kinda lame". The spike lands a third of a
# second after the cast (IMPACT_FRAME at 12 frames a second), and its circle
# is 18 px: a monster walking at 60 px/s was 20 px on by then, and most casts
# at anything moving missed. Now a cast takes the nearest monster within
# SPIKE_SEEK_RADIUS of where it was aimed - one the mage can see - and the
# spike follows it down until it strikes (spelltargetcircle.gd's `target`).
const SPIKE_SEEK_RADIUS := 48.0

# THE THIRD CAST (0.70.0): every TRIPLE_EVERY-th stalagmite drops TRIPLE_SPIKES,
# the first on the mark and the others on the next nearest monsters within
# TRIPLE_REACH of it, or round it, TRIPLE_SPREAD out, when there are none.
# A MONSTER TAKES ONE SPIKE A CAST, however many land on it - the three share
# what they hit - so the third cast is for a crowd. (And up to two of the
# cast's ice shards on top since 0.71.1, frostring.gd; the server's bound on a
# mage, gamedata.combat_bounds(), counts both.) One mage's cast: four players
# on one monster each land every hit they make.
const TRIPLE_EVERY := 3
const TRIPLE_SPIKES := 3
const TRIPLE_REACH := 110.0
const TRIPLE_SPREAD := 44.0
# The most shapes the aim's query brings back (spike_marks()).
const SPIKE_QUERY_MOST := 512

# THE CRITICAL SPIKE (0.71.0): one cast in five (CRIT_CHANCE) hits CRIT_MULT
# times as hard and drops the third cast's three spikes too. It comes down
# gold, as every class's big roll is (the owner: "we need that critical to be
# gold like the other chars"), with gold shards and big gold numbers, and it
# shatters wider (spelltargetcircle.gd). Rolled once a cast. The owner panel's
# "Always roll the 10%" switch makes every cast one (common_forced()). The
# server's bound on a mage counts it (gamedata.combat_bounds(): crit_chance
# and crit_mult are exported with the class).
const CRIT_CHANCE := 0.2
const CRIT_MULT := 2.0
# This mage's chance, CRIT_CHANCE unless a test pins it (0 never, 1 always).
var crit_chance: float = CRIT_CHANCE

# THE CHARGED STALAGMITE (0.181.0). The owner: "mage is the weakest character",
# and of the stalagmite, "6 with a bar that shows charge, crit is fine". The
# attack held fills a bar under the mage (only while no cast is cooling down),
# and letting go casts by how far it got:
#   a tap, under CHARGE_LANCE: the spike, as it always was (the third cast's
#     three, the critical's three);
#   CHARGE_LANCE: THE ICE LANCE - LANCE_SPIKES spikes in a line toward where
#     it was aimed, from LANCE_START out, LANCE_GAP apart, one after another
#     LANCE_STEP apart; one spike a monster, as a cast's spikes share;
#   CHARGE_FULL: CIRCLE LASERS (circlelasers.gd) - "this 1", rings of light
#     bursting out of where it was aimed, each ring a hit.
# Each its own mana (CAST_MANA); let go short of the mana for one, the one
# below it. Both times are hastened, as the cooldown is - the server's bound
# (gamedata.combat_bounds()) reads the lasers' rate as RINGS a cooldown plus
# a full charge. The crit rolls for each, as for the spike. With the
# Meteorite nothing charges: the meteor falls at the press, as before.
const CAST_TAP := 0
const CAST_LANCE := 1
const CAST_LASERS := 2
const CHARGE_LANCE := 0.45
const CHARGE_FULL := 1.0
const LANCE_MANA := 30
const LASERS_MANA := 45
const LANCE_SPIKES := 6
const LANCE_START := 30.0
const LANCE_GAP := 26.0
const LANCE_STEP := 0.05
# The bar: shown once a hold is longer than a tap, under the robe's hem.
const CHARGE_SHOWN_AFTER := 0.12
const BAR_WIDTH := 24.0
const BAR_HEIGHT := 3.0
const BAR_BELOW := 5.0
const BAR_BACK := Color(0.05, 0.07, 0.12, 0.7)
const BAR_FROST := Color(0.55, 0.85, 1.0, 1.0)
const BAR_LANCE := Color(0.85, 0.95, 1.0, 1.0)
const BAR_FULL := Color(1.0, 0.85, 0.35, 1.0)

# Whether the attack is held for a charge, and for how long it has filled.
var charging: bool = false
var charge_held: float = 0.0
var _charge_bar: Node2D = null

# THE CHAIN (0.181.0). The owner: "so mage I think I want chain lightning
# 10% chance to rain lightning down that travels up to 8 enemies in different
# directions 1% chance to summon giant meteor". Right-click (the touch pad's
# Chain), every staff: from the staff to the monster nearest where it was
# aimed, then on to the next nearest, ChainLightning.JUMPS times, each once -
# CHAIN_FIRST of a cast on the first and CHAIN_FALLOFF less a jump. Once in
# CHAIN_COOLDOWN, for CHAIN_MANA. Nothing near where it was aimed: nothing
# spent, and it says so.
# WITH THE METEORITE ("for the mythic weapon this is the fun part"), a
# right-click rolls: one in a hundred (GIANT_CHANCE, the owner panel's "Always
# roll the 1%") THE GIANT METEOR - the stone GIANT_MULT casts hard, three times
# the size (meteor.gd); else one in ten (RAIN_CHANCE, "Always roll the 10%")
# THE RAIN - bolts down out of the sky onto the first monster, RAIN_FIRST of a
# cast, and on to the nearest in each of eight directions, RAIN_EACH each
# (ChainLightning.rain_targets()).
const CHAIN_COOLDOWN := 3.0
const CHAIN_MANA := 30
const CHAIN_FIRST := 1.5
const CHAIN_FALLOFF := 0.8
const CHAIN_MAGIC_XP := 5
# A finger on the Chain button: the monster nearest the feet (or where it was
# dragged) within this, not the cursor's SEEK.
const CHAIN_TOUCH_SEEK := 150.0
const CHAIN_TOUCH_REACH := 160.0
const RAIN_CHANCE := 0.10
const RAIN_FIRST := 2.0
const RAIN_EACH := 1.0
const GIANT_CHANCE := 0.01
const GIANT_MULT := 8.0
var chain_cooldown_left: float = 0.0
# The rolls' chances, RAIN_CHANCE and GIANT_CHANCE unless a test pins them.
var rain_chance: float = RAIN_CHANCE
var giant_chance: float = GIANT_CHANCE
var _right_was_down: bool = false

# mana drained per stalagmite cast
#
# THE HEAVY SPIKE (0.71.0). The owner: "consumes more mana deals more damage".
# It was 15 mana for 9 damage every 0.45 s - a level 1 mage's whole bar of 250
# was 144 damage, short of a single Wind Sprite (233), and the healer got five
# times as much out of a point of mana. Now 20 mana for 30 damage, once a
# second: a sprite is about eight casts, and a bar is two of them.
@export var spell_mana_cost: int = 20

# cooldown between casts (seconds). prevents spell spam beyond animation duration.
# One a second since 0.71.0: a heavy spell, not a machine gun.
@export var spell_cooldown: float = 1.0

# damage scales with magic skill: total = magic × damage_per_magic
#
# THIRTY, ONCE A SECOND (0.71.0). It was NINE over 0.45 s, 20/s, set when the
# warrior's swing was its only damage: 0.85x of 24/s. The warrior's swing has
# since gained the wave (three quarters of the swing again) and the sword's
# fan, so a warrior does about 48/s while its mana lasts, and the mage at 20
# could not finish a level 1 sprite on a full bar. At 30 over 1.0 s it is
# 30/s - a quarter above the swing alone, well under the warrior's whole - and
# 36/s with the crit. Every staff is scaled to match (THE LADDER, the API's
# test_equipment.py: a staff adds what the sword adds, times 30/24), so a
# weapon lifts a mage by the same multiple as everyone else.
#
# (Before the retune that set nine it was 25 over 0.45 s, 55.6/s - 2.3x the
# warrior at every tier - which is why the ladder rule is about dps, not base
# damage.)
@export var damage_per_magic: int = 30


# =============================================================================
# STATE
# =============================================================================

# true while a spell cast is in flight (within cooldown window).
# independent from parent's is_attacking — blocks new casts until cooldown ends.
var is_casting: bool = false

# Stalagmites cast, for THE THIRD CAST.
var stalagmite_casts: int = 0

# the mouse attack's edge detection moved to Player — see its ATTACK INPUT
# section (left-click since 0.40.0, right-click before).
# mage doesn't need a private copy: attack_action() below already IS the
# stalagmite cast, so the shared right-click path lands on exactly the spell
# this class used to poll for itself.


# =============================================================================
# STAT CURVE
# =============================================================================

func _set_stat_curve() -> void:
	# mage: lowest HP (squishy), deepest mana pool (spell spam is its whole
	# kit), high stamina for kiting. called before recompute in player.gd.
	_apply_class_data(CLASS_DATA)


# =============================================================================
# SKILL PROFICIENCY
# =============================================================================

func _set_skill_proficiency() -> void:
	# mage's specialty: magic climbs 50% faster than any other class
	# landing the same spell hits. The server applies it to what
	# /api/skill/train is told (its own SKILL_PROFICIENCY). Attack trains
	# only at the kill, at the base rate for this class.
	#
	# This replaced a flat +1 magic / +1 agility granted on every character
	# level-up, which paid out however the level was earned — a mage who
	# levelled on fishing XP got spell power for it. This only pays for casting.
	skill_proficiency["magic"] = 1.5


# =============================================================================
# LIFECYCLE
# =============================================================================

func _ready() -> void:
	# class identity — always set, regardless of save state.
	character_name = "mage"
	speed = CLASS_SPEED

	# super._ready() calls _set_stat_curve(), loads save, recomputes maxes
	# from level, and fills resources to full. no manual stat block needed.
	super._ready()

	# THE AIM RING (player.gd, 0.33.0): "meant mage and tank just aim ring".
	_add_aim_ring()
	_add_charge_bar()


func _add_charge_bar() -> void:
	"""THE CHARGED STALAGMITE's bar: drawn in code under the mage, over the
	floor and everything standing on it."""
	if _charge_bar != null:
		return
	_charge_bar = Node2D.new()
	_charge_bar.name = "chargebar"
	_charge_bar.z_as_relative = false
	_charge_bar.z_index = 4
	_charge_bar.visible = false
	_charge_bar.draw.connect(_draw_charge_bar)
	add_child(_charge_bar)


func aim_ring_feet() -> Vector2:
	# The aim ring (player.gd): the hem of the mage's robe is at its origin
	# (0 facing down or up, 1 px above facing across), and the ring sits a pixel
	# above it. Since 0.68.1 the mage's body is not y-sorted (see mage.tscn and
	# the CLAUDE.md note on it), so the ring is placed right here, as the first
	# child, and drawn under the robe by tree order.
	return Vector2(0.0, -1.0)


func _physics_process(delta: float) -> void:
	# parent handles movement (WASD), attack dispatch from BOTH spacebar and
	# right-click, animation switching, universal regen, and universal sprint.
	# both inputs land on attack_action(), which is the stalagmite cast, so
	# mage adds nothing to the input path any more.
	#
	# the is_casting cooldown that used to be checked here is still enforced —
	# _cast_stalagmite_drop() guards on it itself, which is what made this
	# second check redundant.
	super._physics_process(delta)
	# The ball points at where the next spell comes down: the cursor, for the
	# stalagmite and the meteor alike.
	_point_aim_ring_at(aim_point())
	_charge_tick(delta)
	# THE CHAIN: right-click, or the touch pad's Chain let go - at the feet, or
	# where it was dragged.
	var touched: bool = TouchControls.skill_fired
	_chain_click(delta, right_click_held() or touched,
		TouchControls.skill_point(self, TouchControls.skill_fired_drag) if touched else aim_point(),
		CHAIN_TOUCH_SEEK if touched else ChainLightning.SEEK)


# =============================================================================
# ATTACK ACTION OVERRIDE
# =============================================================================

func base_attack_damage() -> int:
	# See player.gd's base_attack_damage().
	return damage_per_magic


func attack_period() -> float:
	# One stalagmite per cooldown. See player.gd's attack_period() for what
	# reads this and why it is asked of the live character rather than looked
	# up in a table. The dps it gives is single-target; the stalagmite is an
	# explosion, so a crowded cast is worth more than the number shown.
	# hasten() applies agility, so this is the rate actually delivered.
	return hasten(spell_cooldown)


func touch_attack_repeats() -> bool:
	"""THE TOUCH PAD'S ATTACK, HELD (touchcontrols.gd): cast after cast with
	the Meteorite. Since 0.181.0 the stalagmite's hold is a charge, not a
	repeat (THE CHARGED STALAGMITE), so a held button stays held."""
	return equipped_weapon_attack() == ItemData.WeaponAttack.METEOR


func touch_skill_name() -> String:
	return "Chain"


func touch_skill_reach() -> float:
	return CHAIN_TOUCH_REACH


func touch_attack_ready() -> bool:
	"""The next cast when this one is over and there is the mana for it. Not
	pressed while the mana is short: every press is a frame the mage does not
	walk, and a held button would halve its pace. The tap that started the
	hold still says "Not enough mana"."""
	return not is_casting and mana >= spell_mana_cost


func attack_action() -> void:
	# OVERRIDE: mage's spacebar attack IS the stalagmite drop spell.
	# parent's _physics_process calls this when player presses attack action.
	# With the Meteorite it casts at once; otherwise it starts THE CHARGED
	# STALAGMITE's charge, which _charge_tick() casts when the attack is let go.
	if equipped_weapon_attack() == ItemData.WeaponAttack.METEOR:
		_cast_stalagmite_drop()
		return
	if charging:
		return
	charging = true
	charge_held = 0.0


# =============================================================================
# THE CHARGED STALAGMITE (0.181.0) - see the constants
# =============================================================================

func charge_power(held: float) -> int:
	"""Which cast a charge of `held` seconds lets go: CAST_TAP, CAST_LANCE or
	CAST_LASERS, each threshold hastened."""
	if held >= hasten(CHARGE_FULL):
		return CAST_LASERS
	if held >= hasten(CHARGE_LANCE):
		return CAST_LANCE
	return CAST_TAP


func cast_mana(power: int) -> int:
	if power == CAST_LASERS:
		return LASERS_MANA
	if power == CAST_LANCE:
		return LANCE_MANA
	return spell_mana_cost


func attack_held() -> bool:
	"""The attack still held: the key, a left click no window took, or the
	touch pad's Attack (which holds the key's action)."""
	return Input.is_action_pressed("attack") or left_click_attack_held()


func _charge_tick(delta: float, held: Variant = null) -> int:
	"""One tick of a charge: filling while held (and no cast cooling down),
	cast when let go. Returns the cast let go (CAST_*), or -1. The suite
	passes `held`."""
	if not charging:
		_show_charge(false)
		return -1
	if is_dying or GameState.loading_screen or equipped_weapon_attack() == ItemData.WeaponAttack.METEOR:
		drop_charge()
		return -1
	var still: bool = bool(held) if held != null else attack_held()
	if still:
		if not is_casting and effects_let_attack():
			charge_held = minf(charge_held + delta, hasten(CHARGE_FULL))
		_show_charge(charge_held >= CHARGE_SHOWN_AFTER)
		return -1
	# LET GO: the cast it reached - unless the last is still cooling down (a
	# press then never cast anything) or the mage is frozen.
	var power: int = charge_power(charge_held)
	drop_charge()
	if is_casting or not effects_let_attack():
		return -1
	# Short of the mana for it, the one below that the mana pays for.
	while power > CAST_TAP and mana < cast_mana(power):
		power -= 1
	_cast_stalagmite_drop(power)
	return power


func drop_charge() -> void:
	charging = false
	charge_held = 0.0
	_show_charge(false)


func _show_charge(on: bool) -> void:
	if _charge_bar == null:
		return
	_charge_bar.visible = on
	if on:
		_charge_bar.queue_redraw()


func _draw_charge_bar() -> void:
	# Frost to the lance's mark, paler to the full, gold and pulsing there; a
	# notch at the lance's mark.
	var full: float = hasten(CHARGE_FULL)
	var share: float = clampf(charge_held / full, 0.0, 1.0)
	var left: float = -round(BAR_WIDTH * 0.5)
	var top: float = BAR_BELOW
	_charge_bar.draw_rect(Rect2(left - 1.0, top - 1.0, BAR_WIDTH + 2.0, BAR_HEIGHT + 2.0), BAR_BACK)
	var fill: Color = BAR_FROST
	match charge_power(charge_held):
		CAST_LANCE:
			fill = BAR_LANCE
		CAST_LASERS:
			fill = BAR_FULL.lerp(Color.WHITE, 0.35 + 0.35 * sin(Time.get_ticks_msec() * 0.012))
	_charge_bar.draw_rect(Rect2(left, top, round(BAR_WIDTH * share), BAR_HEIGHT), fill)
	var notch: float = left + round(BAR_WIDTH * hasten(CHARGE_LANCE) / full)
	_charge_bar.draw_rect(Rect2(notch, top - 1.0, 1.0, BAR_HEIGHT + 2.0), Color(1, 1, 1, 0.8))


# =============================================================================
# STALAGMITE CAST
# =============================================================================

func _cast_stalagmite_drop(power: int = CAST_TAP) -> void:
	# The cast. Reached from attack_action() (the Meteorite) and from a charge
	# let go (_charge_tick(), with how far it got). Validates state, deducts
	# mana, plays the animation, spawns the spell at the cursor, then holds
	# the cooldown.

	# guards: already casting, not enough mana, missing scene reference
	if is_casting:
		return
	var meteor: bool = equipped_weapon_attack() == ItemData.WeaponAttack.METEOR
	if meteor:
		power = CAST_TAP
	var cost: int = cast_mana(power)
	if mana < cost:
		# THE ONE THAT MOST NEEDED THE COOLDOWN IN show_notice(). Attack is
		# held down, not tapped, so an out-of-mana mage runs this branch on
		# every input poll — without de-duplication it would bury the screen
		# in labels for as long as the button was down.
		Audio.play("refused")
		show_notice("Not enough mana")
		return
	if target_circle_scene == null:
		push_warning("Mage: target_circle_scene not assigned in inspector")
		return

	# casting counts as activity — reset regen timer
	_set_active()

	# deduct mana and lock casting state.
	# NOTE: we do NOT set is_attacking = true. mage can move while casting.
	# walk animation overrides cast animation visually if the player moves,
	# but the spell still fires correctly because spawn is immediate.
	mana -= cost
	is_casting = true

	# Below every guard, so a cast refused for mana or a missing scene stays
	# silent. show_notice() already tells the player why.
	Audio.play("spell_cast")
	if OS.is_debug_build():
		print("[MAGE] casting stalagmite (mana now %d)" % mana)

	_play_cast_animation()
	# NOT ON THE FAR SIDE OF A WALL (0.69.1): the spell lands where it was
	# aimed, or this side of the first wall on the way (reach_short_of_wall()).
	if meteor:
		call_meteor(reach_short_of_wall(aim_point()))
	elif power == CAST_LANCE:
		cast_lance(aim_point())
	elif power == CAST_LASERS:
		cast_lasers(reach_short_of_wall(aim_point()))
	else:
		_spawn_stalagmite()
	_aim_ring_fired()
	# Motes off the staff (castsparkle.gd, 0.35.0): frost for the stalagmite,
	# embers for the meteor, streaking the way the spell went.
	CastSparkle.burst(self, _direction_to_string(last_direction), aim_point(),
		CastSparkle.EMBER if meteor else CastSparkle.FROST)

	# Cooldown unlocks casting after spell_cooldown seconds. This is the ONLY
	# way is_casting clears — there is no animation_finished hook, because the
	# cast deliberately doesn't gate on is_attacking.
	#
	# WHICH MAKES THE GUARD BELOW LOAD-BEARING, not defensive decoration. The
	# line after the await writes a member of `self`, and a mage who dies or
	# leaves the scene inside that second (spell_cooldown) is freed while this timer keeps
	# running. Same await hazard, same guard, as warrior's attack lock and
	# tank's activate_expand.
	# hasten() applies agility. Read once, here, rather than after the await:
	# the timer's length is decided when it is created, and re-reading a stat
	# on the far side of a second's wait would be asking a different
	# question than the one that set the timer.
	await get_tree().create_timer(hasten(spell_cooldown)).timeout
	if not is_instance_valid(self) or not is_inside_tree():
		return
	is_casting = false


func _play_cast_animation() -> void:
	# play directional cast animation matching last_direction.
	# walk animation will override visually if the player moves during the
	# cast — acceptable tradeoff for kite-while-casting gameplay.
	# get_node_or_null() rather than has_node() then $node, which walked the
	# same path twice to answer one question. sprite_frames is checked too:
	# has_animation() on a null SpriteFrames is a crash, not a false.
	var sprite: AnimatedSprite2D = get_node_or_null("animatedsprite2d")
	if sprite == null or sprite.sprite_frames == null:
		return

	var cast_anim: String = "attack" + _direction_to_string(last_direction)
	if sprite.sprite_frames.has_animation(cast_anim):
		sprite.play(cast_anim)
	else:
		# a missing animation is a scene defect, not a runtime condition —
		# the cast still fires, it just plays nothing, which looks like the
		# spell failed. push_warning so it is not lost in the boot chatter.
		push_warning("Mage: animatedsprite2d has no animation named '%s'" % cast_anim)


func _spawn_stalagmite() -> Array[Node]:
	"""This cast's spikes: one, or TRIPLE_SPIKES on every TRIPLE_EVERY-th
	cast, each on its mark (spike_marks()). Returns them, for the tests."""
	stalagmite_casts += 1
	# THE CRITICAL SPIKE: rolled once a cast, and it drops the three as well.
	var critical: bool = rolls_critical()
	var count: int = TRIPLE_SPIKES if critical or stalagmite_casts % DescentBoons.triple_every(TRIPLE_EVERY) == 0 else 1
	# This side of a wall aimed past (0.69.1) - a spike called down in the
	# next room through a crypt door was the owner's "through doors/walls".
	var aimed: Vector2 = reach_short_of_wall(aim_point())
	# damage_per_magic is a flat base damage value scaled by
	# get_damage_multiplier(), the shared function every class's damage uses
	# (see player.gd), which folds in magic AND attack.
	#
	# NEW: THE EQUIPPED STAFF, ADDED RATHER THAN SUBSTITUTED — the same rule
	# all four classes now share; see player.gd's weapon_damage_roll(). Rolled
	# once per CAST, so every enemy a cast catches - under one spike or three -
	# takes the same number. roundi rather than int, because truncating toward
	# zero cost a fraction of a point on every single cast.
	var damage: int = cast_damage(critical)
	# What this cast's spikes have hit between them - one spike a monster - and
	# how often their ice shards have (frostring.gd: SHARD_HITS_EACH a monster).
	# This mage's cast only: another player's hits are theirs.
	var struck: Dictionary = {}
	var shard_hits: Dictionary = {}
	var made: Array[Node] = []
	for mark in spike_marks(aimed, count):
		var spell: Node = _drop_spike(mark["at"], mark["target"], damage, struck, critical, shard_hits)
		if spell != null:
			made.append(spell)
	return made


func cast_damage(critical: bool) -> int:
	"""One cast's hit: the class's base and the staff's roll, by the damage
	multiplier, and CRIT_MULT on a critical."""
	return roundi((damage_per_magic + weapon_damage_roll()) * get_damage_multiplier()
		* (DescentBoons.crit_mult(CRIT_MULT) if critical else 1.0))


static func lance_marks(any: Node2D, from: Vector2, toward: Vector2) -> Array:
	"""THE ICE LANCE's spikes: LANCE_SPIKES in a line from `from` toward
	`toward`, the first LANCE_START out, LANCE_GAP apart - stopping at the
	first wall. The same for a picture of it (remoteattacks.gd)."""
	var way: Vector2 = toward - from
	way = way.normalized() if way.length() > 1.0 else Vector2.DOWN
	var marks: Array = []
	for k in LANCE_SPIKES:
		var at: Vector2 = from + way * (LANCE_START + LANCE_GAP * float(k))
		if any != null and any.is_inside_tree() and not Targets.clear_between(any, from, at):
			break
		marks.append(at)
	return marks


func cast_lance(toward: Vector2) -> Array[Node]:
	"""THE ICE LANCE: a cast's spikes in a line toward `toward`, one after
	another, sharing what they hit. One picture for all of them."""
	var critical: bool = rolls_critical()
	var damage: int = cast_damage(critical)
	var struck: Dictionary = {}
	var shard_hits: Dictionary = {}
	var made: Array[Node] = []
	var marks: Array = lance_marks(self, global_position, toward)
	for k in marks.size():
		var spell: Node = _drop_spike(marks[k], null, damage, struck, critical, shard_hits,
			LANCE_STEP * float(k), false)
		if spell != null:
			made.append(spell)
	Presence.tell_attack("stalag", global_position, toward, 0.0,
		RemoteAttacks.FLAG_LANCE | (RemoteAttacks.FLAG_CRITICAL if critical else 0))
	return made


func cast_lasers(aimed: Vector2) -> Node2D:
	"""CIRCLE LASERS: the rings burst out of the monster nearest where it was
	aimed (as the spike finds its mark), or out of the aim itself."""
	var critical: bool = rolls_critical()
	var at: Vector2 = spike_marks(aimed, 1)[0]["at"]
	var lasers: Node2D = CircleLasers.new()
	lasers.set("damage", cast_damage(critical))
	lasers.set("critical", critical)
	lasers.set("caster", self)
	spawn_parent(false).add_child(lasers)
	lasers.global_position = at
	lasers.reset_physics_interpolation()
	Presence.tell_attack("stalag", global_position, at, 0.0,
		RemoteAttacks.FLAG_LASERS | (RemoteAttacks.FLAG_CRITICAL if critical else 0))
	return lasers


func rolls_critical() -> bool:
	"""THE CRITICAL SPIKE's roll: CRIT_CHANCE, or always with the owner panel's
	"Always roll the 10%" switch on."""
	return common_forced() or randf() < crit_chance + DescentBoons.crit_more()


func spike_marks(aimed: Vector2, count: int) -> Array:
	"""Where `count` spikes aimed at `aimed` go, as {at, target}: the first on
	the nearest monster within SPIKE_SEEK_RADIUS of the aim (target null, and
	the aim itself, when there is none); the rest on the next nearest others
	within TRIPLE_REACH of the first, or round it when the monsters run out.
	Only monsters the mage can see (can_hit()) and that can be aimed at.
	FOUND BY THE PHYSICS (0.181.0, ChainLightning.monsters_near()): one
	query round the aim, not every monster in the area read - a cast at 16x
	read thousands, about 2 ms a cast at 3,000 slimes and 200 others."""
	var candidates: Array = []
	for node in ChainLightning.monsters_near(self, aimed, SPIKE_SEEK_RADIUS + TRIPLE_REACH, SPIKE_QUERY_MOST):
		var monster := node as Node2D
		if monster == null or not is_instance_valid(monster) or not monster.is_visible_in_tree():
			continue
		var feet: Vector2 = Targets.body_point(monster)
		if feet.distance_to(aimed) > SPIKE_SEEK_RADIUS + TRIPLE_REACH:
			continue
		candidates.append([feet.distance_to(aimed), monster, feet])
	candidates.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	var marks: Array = []
	var taken: Dictionary = {}
	for entry in candidates:
		if float(entry[0]) > SPIKE_SEEK_RADIUS:
			break
		if can_hit(entry[1]):
			marks.append({"at": entry[2], "target": entry[1]})
			taken[(entry[1] as Node).get_instance_id()] = true
			break
	if marks.is_empty():
		marks.append({"at": aimed, "target": null})
	var first: Vector2 = marks[0]["at"]
	if count > 1:
		var others: Array = []
		for entry in candidates:
			var monster: Node2D = entry[1]
			if taken.has(monster.get_instance_id()):
				continue
			var far: float = (entry[2] as Vector2).distance_to(first)
			if far <= TRIPLE_REACH:
				others.append([far, monster, entry[2]])
		others.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
		for entry in others:
			if marks.size() >= count:
				break
			if can_hit(entry[1]):
				marks.append({"at": entry[2], "target": entry[1]})
	# Round the first, evenly, for the rest - this side of any wall.
	var spare: int = count - marks.size()
	for k in spare:
		var way := Vector2.from_angle(TAU * float(k) / float(maxi(spare, 1)) - PI / 2.0)
		marks.append({"at": Targets.short_of_wall(self, first, first + way * TRIPLE_SPREAD), "target": null})
	return marks


func _drop_spike(at: Vector2, target: Node2D, damage: int, struck: Dictionary, critical: bool = false,
		shard_hits: Dictionary = {}, wait: float = 0.0, tell: bool = true) -> Node:
	# spawn the spell scene at its mark. parented to the scene ROOT (not to
	# mage) so the spell stays where it was cast if the mage moves during the
	# fall animation. spell.tscn plays its own 8-frame fall animation and
	# damages on impact frame (frame 4).
	var spell: Node = target_circle_scene.instantiate()
	# Before add_child(): the mark it follows down, and what the cast's other
	# spikes have hit.
	if "target" in spell:
		spell.set("target", target)
	if "struck" in spell:
		spell.set("struck", struck)
	if "shard_hits" in spell:
		spell.set("shard_hits", shard_hits)
	if "critical" in spell:
		spell.set("critical", critical)
	# THE ICE LANCE's spikes come down one after another.
	if wait > 0.0 and "delay" in spell:
		spell.set("delay", wait)
	get_tree().current_scene.add_child(spell)
	spell.global_position = at

	# The target circle used to SLIDE into place instead of appearing at the
	# cursor.
	#
	# This project runs physics_interpolation, so the renderer draws every node
	# blended between its previous and current physics transforms. A node that
	# has just entered the tree has no meaningful previous transform, so its
	# first rendered frame is a blend from wherever it was born toward where we
	# just put it — visible as a short slide across the screen.
	#
	# reset_physics_interpolation() collapses previous and current to the same
	# value, leaving nothing to blend. It MUST come AFTER global_position is
	# set, never before.
	spell.reset_physics_interpolation()
	# Guarded the same way `caster` is, two lines down. Assigning a property a
	# scene may not have is a hard error.
	if "explosion_damage" in spell:
		spell.explosion_damage = damage
	# Identifies the mage for spelltargetcircle.gd's XP-on-hit — same
	# pattern as slashwave.gd's caster reference for warrior.
	if "caster" in spell:
		spell.caster = self
	# A picture of it for everyone else in the area (0.19.0, remoteattacks.gd),
	# and whether it was critical - their picture shatters as wide. The lance
	# tells one picture for all its spikes (cast_lance()).
	if tell:
		Presence.tell_attack("stalag", global_position, at, 0.0,
			RemoteAttacks.FLAG_CRITICAL if critical else 0)
	return spell


# =============================================================================
# METEOR CAST
# =============================================================================

func call_meteor(target: Vector2) -> Array[Meteor]:
	# One meteor at the target, and one cast in ten a second beside it (see
	# Player.rolls_double()). Returns what was dropped, for the tests. The mana
	# and the cooldown were paid by the caller, once, whichever it is.
	var dropped: Array[Meteor] = [_drop_meteor(target, 0.0)]
	if rolls_double():
		var away := Vector2.from_angle(randf() * TAU) * randf_range(METEOR_SPREAD_MIN, METEOR_SPREAD_MAX)
		# Beside the first, and this side of any wall between them (0.69.1).
		dropped.append(_drop_meteor(Targets.short_of_wall(self, target, target + away), METEOR_SECOND_DELAY))
	# METEOR SHOWER (a Descent run's, 0.124.0): two more beside it, one after
	# the other.
	if DescentBoons.meteor_shower():
		for k in 2:
			var aside := Vector2.from_angle(randf() * TAU) * randf_range(METEOR_SPREAD_MIN, METEOR_SPREAD_MAX)
			dropped.append(_drop_meteor(Targets.short_of_wall(self, target, target + aside), METEOR_SECOND_DELAY * float(k + 1)))
	return dropped


func _drop_meteor(at: Vector2, delay: float) -> Meteor:
	var meteor: Meteor = METEOR_SCENE.instantiate()
	# The stalagmite's formula, rolled per meteor - two meteors are two hits.
	meteor.explosion_damage = roundi((damage_per_magic + weapon_damage_roll()) * get_damage_multiplier())
	meteor.caster = self
	meteor.delay = delay
	# One meteor in a hundred draws the pack in as it falls (meteor.gd, THE PULL),
	# rolled for each - and before add_child(), because the meteor builds its
	# ring of fire at the size that tells the player which kind it is.
	meteor.pulls = rare_forced() or Meteor.rolls_pull(randf())
	# THE THREE METEORS (0.181.0, meteor.gd): fire, ice or lightning, a third
	# each, rolled for each.
	meteor.element = randi() % Meteor.KINDS
	# The scene root, like the stalagmite: it stays where it was aimed if the
	# mage walks off, and draws its own layers - see meteor.gd.
	spawn_parent(false).add_child(meteor)
	meteor.global_position = at
	meteor.reset_physics_interpolation()
	Presence.tell_attack("meteor", global_position, at, delay,
		(RemoteAttacks.FLAG_PULL if meteor.pulls else 0) | RemoteAttacks.meteor_flags(meteor.element, false))
	return meteor


# =============================================================================
# THE CHAIN (0.181.0) - see the constants
# =============================================================================

func chain_refusal() -> String:
	"""Why a right-click now would cast nothing, in words - or "" when it
	would cast."""
	if is_dying:
		return ""
	if chain_cooldown_left > 0.0:
		return "Chain ready in %ds" % ceili(chain_cooldown_left)
	if mana < CHAIN_MANA:
		return "Not enough mana"
	return ""


func _chain_click(delta: float, down: bool, cursor: Vector2, seek: float) -> Dictionary:
	"""One frame of right-click: the frame it goes down, the chain (or the
	Meteorite's roll) where it was aimed if it is ready, or why not. Holding
	it does nothing more."""
	chain_cooldown_left = maxf(chain_cooldown_left - delta, 0.0)
	var clicked: bool = down and not _right_was_down
	_right_was_down = down
	if not clicked or is_dying or not effects_let_attack():
		return {}
	var refusal: String = chain_refusal()
	if refusal != "":
		if is_inside_tree():
			show_notice(refusal)
		return {}
	return cast_chain(reach_short_of_wall(cursor), seek)


func cast_chain(aimed: Vector2, seek: float = ChainLightning.SEEK) -> Dictionary:
	"""THE CHAIN where it was aimed - or with the Meteorite, the giant meteor
	or the rain when they roll. Returns {kind, struck, made} for the tests:
	"chain", "rain" or "giant", and {} when there was nothing to strike."""
	var meteorite: bool = equipped_weapon_attack() == ItemData.WeaponAttack.METEOR
	var unit: int = cast_damage(false)
	if meteorite and (rare_forced() or randf() < giant_chance):
		_paid_chain(aimed)
		return {"kind": "giant", "struck": [], "made": _drop_giant(aimed, unit)}
	# The rain rolled first: it needs only the first monster, not the chain.
	var rain: bool = meteorite and (common_forced() or randf() < rain_chance)
	var chain: Array = ChainLightning.chain_targets(self, aimed, 0 if rain else ChainLightning.JUMPS, seek)
	if chain.is_empty():
		if is_inside_tree():
			show_notice("Nothing to strike")
		return {}
	var first: Node2D = chain[0]
	_paid_chain(Targets.body_point(first))
	var parent: Node = spawn_parent(false)
	var points: Array = []
	var struck: Array = []
	if rain:
		struck = [first] + ChainLightning.rain_targets(self, first)
		for k in struck.size():
			_chain_hit(struck[k], roundi(unit * (RAIN_FIRST if k == 0 else RAIN_EACH)))
			points.append(Targets.body_point(struck[k]))
		ChainLightning.bolt(parent, points, true)
		Audio.play("meteor_impact")
	else:
		struck = chain
		points.append(staff_point())
		for k in struck.size():
			_chain_hit(struck[k], roundi(unit * CHAIN_FIRST * pow(CHAIN_FALLOFF, k)))
			points.append(Targets.body_point(struck[k]))
		ChainLightning.bolt(parent, points, false)
	# A picture for everyone else: their game finds the same chain from the
	# first monster on its own copies (remoteattacks.gd "chain").
	Presence.tell_attack("chain", global_position, points[0] if rain else points[1], 0.0,
		RemoteAttacks.FLAG_RAIN if rain else 0)
	return {"kind": "rain" if rain else "chain", "struck": struck, "made": null}


func staff_point() -> Vector2:
	"""Where a bolt leaves the mage: the staff's orb, about head height on
	the side it faces."""
	return global_position + Vector2(signf(last_direction.x) * 6.0, -18.0)


func _paid_chain(toward: Vector2) -> void:
	"""The cost of a right-click that casts: the mana, the cooldown, the cast
	animation toward it."""
	_set_active()
	mana -= CHAIN_MANA
	chain_cooldown_left = hasten(CHAIN_COOLDOWN)
	Audio.play("spell_cast")
	var way: Vector2 = toward - global_position
	if way.length() > 1.0:
		last_direction = way.normalized()
	_play_cast_animation()
	_aim_ring_fired()


func _chain_hit(monster: Node2D, amount: int) -> void:
	if monster == null or not is_instance_valid(monster) or not monster.has_method("take_damage"):
		return
	monster.call("take_damage", maxi(1, amount), Element.Type.LIGHTNING)
	gain_magic_xp(CHAIN_MAGIC_XP)


func _drop_giant(at: Vector2, unit: int) -> Meteor:
	"""THE GIANT METEOR (meteor.gd): GIANT_MULT casts on what it lands on, its
	crater burning as an ordinary meteor's does."""
	var meteor: Meteor = METEOR_SCENE.instantiate()
	meteor.explosion_damage = roundi(unit * GIANT_MULT)
	meteor.crater_hit = unit
	meteor.giant = true
	meteor.caster = self
	spawn_parent(false).add_child(meteor)
	meteor.global_position = at
	meteor.reset_physics_interpolation()
	Presence.tell_attack("meteor", global_position, at, 0.0, RemoteAttacks.meteor_flags(Meteor.FIRE, true))
	return meteor


# =============================================================================
# HELPERS
# =============================================================================

func _direction_to_string(dir: Vector2) -> String:
	# Snap a Vector2 to one of four cardinals for animation name lookup. The same
	# rule every other class uses - see Facing.
	return Facing.from_vec_total(dir)
