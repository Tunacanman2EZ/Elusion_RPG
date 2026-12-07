# tank character — defensive frontliner with placeable aura damage.
# the tank's signature mechanic: a passive AoE damage aura (firering) that
# drains mana while active. press attack to toggle on/off. when mana runs
# out the aura auto-deactivates.
#
# class identity:
# - highest HP by far (the durability king), slowest mover, heavy frontline
# - mana powers the AOE aura instead of casts
# - aura is the ONLY attack — no direct strike, just radiating damage
# - defense climbs faster than other classes via skill_proficiency (see
#   SKILL PROFICIENCY below), through actually taking damage — not a flat
#   per-level bonus. CORRECTED: this comment used to claim a flat +2
#   defense on every character level-up, but no _apply_level_up_skill_bonus()
#   override for that was ever actually in this file — the comment
#   described intended design that was never coded. removed the claim
#   rather than add the bonus now, matching the same "proficiency
#   multiplier does this job, not a flat stack" decision made for
#   warrior/mage/healer.
#
# stat curve (recompute-from-level, set in _set_stat_curve):
#   HP   260 base / +22 per level   (steepest HP — earns it by standing in fire)
#   Mana 200 base / +10 per level   (aura uptime)
#   Stam 100 base / +5  per level
#
# physics_process override:
# tank fully overrides _physics_process for its lerp-based movement (smooth
# heavy-class feel), so nothing written inline in player.gd's loop runs here.
# The steps every class takes are player.gd functions this loop calls by name -
# _stamp_input(), _read_move_direction(), _sprint_tick(), _stop_sprint(),
# _accrue_agility_from_travel(), _tick_regen() and the `moved` signal. A copy
# of any of them goes stale: on day 1 the copied walk had none of the first
# five, and a tank was "away" three minutes after launch and never trained
# agility or defence again. _test_the_tank_loop_takes_every_step holds it.
#
# aura mechanics:
# - toggle on/off via attack button (spacebar)
# - drains mana_drain_cost mana every mana_drain_tick seconds
# - damages enemies in $aura collision area every aura_tick seconds
# - auto-deactivates when mana hits 0 OR tank dies
#
# NO ATTACK XP PER TICK. The aura used to add 2 attack XP per enemy per tick
# on this screen only; attack trains at the kill, on the server, and the bar
# shows that (Player.apply_server_attack()).
extends "res://src/characters/player.gd"

# This class's stat curve. See ClassData — hp_base and friends used to be
# literals in _set_stat_curve() below, which meant the server knew your level
# and your class and still could not work out your maximum health.
const CLASS_DATA := preload("res://data/classes/tank.tres")
# How fast this class walks, before agility and sprinting (player.gd). A
# constant so the exporter can read it: presence.py holds a character to it
# (gamedata.py, "COMBAT BOUNDS").
const CLASS_SPEED := 160


# =============================================================================
# AURA SETTINGS
# =============================================================================

# FOUR, NOT NINE. See mage.gd's note on damage_per_magic. 9 across a 0.25s
# tick was 36/s per enemy against the warrior's 24/s — and this number lands
# on EVERYTHING in range, so a tank in a pack of six was already dealing six
# times it. 4 gives 16/s per enemy, the 0.70x this class is aimed at, and the
# pack multiplier is what the tank is actually paid in.
@export var aura_damage: int = 4
@export var aura_tick: float = 0.25
@export var mana_drain_tick: float = 0.5
@export var mana_drain_cost: int = 2

# =============================================================================
# DYNAMITE SETTINGS
# =============================================================================
# THE DYNAMITE'S ATTACK - see dynamite.gd. Attack throws a lit stick where
# the tank aims, and since 0.14.0 the ring burns as well.
#
# THE OWNER, 0.14.0: "dynamite needs a bigger blast radios need to be able to
# throw faster and use tank ring i feel like 1 by its self is not enough to be
# impressive", and of all three mythics, "powerful but balanced i mean the
# odds of getting one might aswell pay for". So, against 0.13.0:
#
#   the blast       the meteor's size, 44 (dynamite.gd HIT_RADIUS; was 28)
#   a throw         every 0.75 s (dynamite_cooldown; was 1.0)
#   the ring        LIT BY THROWING: a throw lights it, or keeps it lit, and
#                   it goes out DYNAMITE_RING_LINGER seconds after the last
#                   one. It burns no mana of its own while it is lit that way
#                   - the throws pay for it (was: put out while Dynamite is
#                   worn)
#   the mana        3 a throw (was 4): at 0.75 s that is the ring's own 4 a
#                   second, so Dynamite costs what the ring costs - until
#                   0.59.0, see DYNAMITE'S MANA below
#   a stick         worth dynamite_stick_ticks ring ticks, 1.5 (was the
#                   cooldown's worth, 4): smaller, because there are more of
#                   them and the ring is burning too
#   every 5th throw a bundle: DYNAMITE_BUNDLE_STICKS sticks in a triangle,
#                   close enough that the first sets off the rest (until
#                   0.18.0 - see THE ROLL, below)
#
# WHAT THAT COMES TO, one target at level 22 with Ember-tier gear, by the
# Boss Sim's model (the site's bosssim.js): an Ember maul tank about 165 a
# second; Dynamite in 0.13.0 about 338; Dynamite now about 440 - the ring
# about half of it, and the bigger blast and the ring both reach more of a
# crowd than one target says.
#
# THE ROLL (0.18.0). The owner, setting one rule for all three mythics - a
# 10% roll and a rarer 1% one - and of this one, "dynamite is already getting a
# bonus from aoe of ring hmm / 10% chance to toss 3 dynamite / 1% chance to toss
# 5 sticks". So the every-fifth-throw bundle and the one-in-ten double are
# gone, and every throw rolls once:
#
#   1 in 100   a barrage: DYNAMITE_BARRAGE_STICKS (5) in a ring round the aim
#   1 in 10    a bundle: DYNAMITE_BUNDLE_STICKS (3) in a triangle round it
#   otherwise  one stick
#
# 1.24 sticks a throw on average where it was 1.48, so Dynamite comes down a
# little: by the Boss Sim's model, at level 22 in Ember gear with skills at 30,
# from about 523 a second to about 486, 7% - the ring is where its weight is.
# The most one throw can be is the barrage's five: the exporter writes the
# bundle's and the barrage's sticks and chances, and gamedata.combat_bounds()
# allows a throw the most of them.
const DYNAMITE_SCENE := preload("res://scene/projectiles/dynamite.tscn")

# The furthest a stick goes. A spot further than this is taken as the
# direction, and the stick lands here.
const DYNAMITE_MAX_THROW := 150.0

# Each stick of a throw of several leaves this much after the one before.
const DYNAMITE_SECOND_DELAY := 0.06

# THE BUNDLE: one throw in ten is DYNAMITE_BUNDLE_STICKS sticks, in a triangle
# DYNAMITE_BUNDLE_SPREAD from the aim (well inside each other's blast, so the
# middle is hit by all three, and inside CHAIN_RADIUS, so the first sets off
# the rest), each DYNAMITE_SECOND_DELAY behind the last.
const DYNAMITE_BUNDLE_CHANCE := 0.10
const DYNAMITE_BUNDLE_STICKS := 3
const DYNAMITE_BUNDLE_SPREAD := 14.0

# THE BARRAGE: one throw in a hundred is DYNAMITE_BARRAGE_STICKS sticks in a
# ring DYNAMITE_BARRAGE_SPREAD from the aim - wider, so it covers more ground,
# and still well inside CHAIN_RADIUS of its neighbours, so it goes up as one.
const DYNAMITE_BARRAGE_CHANCE := 0.01
const DYNAMITE_BARRAGE_STICKS := 5
const DYNAMITE_BARRAGE_SPREAD := 24.0

# The ring a throw lights stays lit this long after the last throw.
const DYNAMITE_RING_LINGER := 3.0

# DYNAMITE'S MANA, A SHARE OF THE BAR (0.59.0). The owner, 19 Oct: "not
# enough mana burn we need to account for level on equipping and what stats
# are manageable at that level ... if players wanna spam they can waste magic
# potions" - and of how many throws a full bar should give, "much less then 10
# ... if even 3 people have these weps could break the game if it is too
# easy". 3 mana a throw was 137 throws on a level-22 bar: about a hundred
# seconds of throwing without a pause.
#
# So a throw costs 1/DYNAMITE_THROWS_PER_BAR of the mana the tank has AT ITS
# LEVEL - the class's own curve, PlayerStats.max_for(), before gear - and the
# same few throws empty the bar at every level: 82 a throw at level 22 (the
# Dynamite's own), 102 at 32, 132 at 47. Mana gear is not charged for: what it
# adds is spare, toward one more throw. Past that a mana potion buys throws
# back (a Greater, 260, three at level 22), and a rest refills the bar as it
# always has. The ring a throw lights still burns nothing of its own: the
# throws pay for it.
const DYNAMITE_THROWS_PER_BAR := 5

# IN THE FORGE, A TENTH (0.119.2). The owner, of the tank's own minigame:
# "need major reduction on dynamite cost on mp", and "click to hold spam fire
# would be nice for this mini game". 9 mana a throw at level 22 where it is 82
# - less than the bar refills between throws, so held, it never runs dry. The
# Forge pays nothing, so this breaks nothing anywhere else. Asked for by the
# run's group (forgerun.gd, "forge_run"), so it holds for the whole island.
const FORGE_DYNAMITE_SHARE := 0.1
const FORGE_GROUP := &"forge_run"

var dynamite_mana_cost: int:
	get:
		var cost: int = dynamite_mana_cost_at(mana_base, mana_per_lvl, level)
		if in_the_forge():
			return maxi(1, ceili(cost * FORGE_DYNAMITE_SHARE))
		return cost
@export var dynamite_cooldown: float = 0.75
# What a stick is worth, in ring ticks. The exporter writes it for the
# server's books (gamedata.combat_bounds()).
@export var dynamite_stick_ticks: float = 1.5

var _dynamite_cooldown_left: float = 0.0
# The two chances, as vars so a test can make a roll certain either way rather
# than throwing until the dice agree (as Player.double_cast_chance is).
var dynamite_bundle_chance: float = DYNAMITE_BUNDLE_CHANCE
var dynamite_barrage_chance: float = DYNAMITE_BARRAGE_CHANCE
# TRUE while the ring is lit by throwing rather than by the aura key: it
# burns no mana and goes out when _ring_linger_left runs out.
var ring_by_dynamite: bool = false
var _ring_linger_left: float = 0.0

# =============================================================================
# NODE REFERENCES
# =============================================================================
# Resolved once at _ready() instead of looked up by name every time they are
# touched. has_node("x") followed by $x walked the tree twice to answer one
# question, and tank did that on nine sites — two of them in _handle_moving()
# and _handle_idle(), which run EVERY FRAME, and one in _deal_aura_damage(),
# which runs four times a second for as long as the aura is up.
#
# get_node_or_null() rather than $x so a scene without the optional firering
# still loads; every use site checks for null exactly as the old has_node()
# guards did.
@onready var _sprite: AnimatedSprite2D = get_node_or_null("animatedsprite2d")
@onready var _aura: Area2D = get_node_or_null("aura")
@onready var _firering: AnimatedSprite2D = get_node_or_null("firering")


# =============================================================================
# THE AIM RING (player.gd, 0.33.0)
# =============================================================================
# The owner: "meant mage and tank just aim ring". The tank already wears an
# orange ring at its feet - tank.tscn's "ring", smalltankring.png, always on;
# not the aura's fire ring - so its ball rides that one, at its size, and the
# aim ring draws no line of its own inside it.
#
# The orange ellipse, measured off the art in the frame's own pixels (each
# 128 px frame, drawn centred): the middle of its 2 px line runs 31.5 px out
# to each side and 16.5 up and down, round a point 0.5 right of and 19.5 below
# the middle of the frame. Where the frame is drawn, and how big, is read off
# the node, so moving the ring in the editor moves the ball's with it.
const OWN_RING_FROM_FRAME_MIDDLE := Vector2(0.5, 19.5)
const OWN_RING_HALF := Vector2(31.5, 16.5)


# =============================================================================
# AURA STATE
# =============================================================================

var aura_timer:       float = 0.0
var mana_drain_timer: float = 0.0
var aura_active: bool = false

# the mouse attack's edge detection moved to Player — see its ATTACK INPUT
# section (left-click since 0.40.0, right-click before).
# tank still needs its own _physics_process (it replaces the base loop rather
# than extending it), so it calls the inherited _poll_attack_pressed() below
# instead of keeping a private tracker.


# =============================================================================
# STAT CURVE
# =============================================================================

func _set_stat_curve() -> void:
	# tank: steepest HP curve in the game (frontline durability is the whole
	# kit), solid mana for aura uptime. called before recompute in player.gd.
	_apply_class_data(CLASS_DATA)


# =============================================================================
# SKILL PROFICIENCY  (NEW)
# =============================================================================

func _set_skill_proficiency() -> void:
	# tank's specialty: defense climbs 50% faster than any other class
	# taking the same damage. every class already gains SOME defense XP
	# from taking damage at all (see player.gd's take_damage(), which was
	# already universal before this system existed) — this is what keeps
	# tank true to its "durability king" identity on top of that. starting
	# value, tune to taste.
	skill_proficiency["defense"] = 1.5


# =============================================================================
# LIFECYCLE
# =============================================================================

func _ready() -> void:
	# class identity — always set, regardless of save state.
	character_name = "tank"
	speed = CLASS_SPEED

	# super._ready() calls _set_stat_curve(), loads save, recomputes maxes
	# from level, and fills resources to full. no manual stat block needed.
	super._ready()

	# preload the aura sprite but keep it hidden until aura activates
	if _firering != null:
		_firering.play("firering")
		_firering.visible = false

	# THE AIM RING (player.gd, and above): "meant mage and tank just aim ring".
	_add_aim_ring()
	# THE AURA BURNS ON THE GROUND (auraburn.gd, 0.34.0): a glow and flames on
	# the floor inside the fire ring while it is lit, embers off it, and
	# scorch left behind.
	AuraBurn.on(self)


func _own_ring() -> Node2D:
	return get_node_or_null(^"ring") as Node2D


func aim_ring_feet() -> Vector2:
	# The aim ring (player.gd): the middle of the orange ring, which is round
	# the tank's feet (their soles are 17 to 18 px above its origin).
	var own: Node2D = _own_ring()
	if own == null:
		return Vector2(0.0, -16.0)
	return own.position + OWN_RING_FROM_FRAME_MIDDLE * own.scale


func aim_ring_radii() -> Vector2:
	# The orange ring's half-width and half-height, as drawn.
	var own: Node2D = _own_ring()
	return OWN_RING_HALF * (own.scale if own != null else Vector2.ONE)


func aim_ring_has_line() -> bool:
	# The orange ring is the line.
	return false


func aim_ring_point() -> Vector2:
	"""Where the ball points: where a stick would come down, with Dynamite on
	- the cursor, or as far toward it as a throw goes; the cursor, without."""
	var cursor: Vector2 = aim_point()
	if equipped_weapon_attack() == ItemData.WeaponAttack.DYNAMITE:
		return dynamite_landing(cursor)
	return cursor


func _physics_process(delta: float) -> void:
	# Sampled FIRST, before every early return below, because the edge
	# detector has to see each frame — a click held through death or an attack
	# lockout must not read as a fresh press the instant that block lifts.
	# Tank replaces the base loop rather than extending it, so it calls the
	# inherited poll explicitly; every other class gets this from super().
	_stamp_input()
	var attack_pressed: bool = _poll_attack_pressed()
	# Space in a chat message is not the aura key. Discarded after the poll,
	# never instead of it - see player.gd's loop.
	if attack_pressed and _typing_in_ui() and not TouchControls.holds(&"attack"):
		attack_pressed = false

	# The ball, every frame - and none while dying (player.gd's _point_aim_ring()).
	_point_aim_ring_at(aim_ring_point())

	# block all input/movement during death sequence so the death animation
	# can play through without being overwritten by walk/idle animations.
	if is_dying:
		velocity = Vector2.ZERO
		move_and_slide()
		return

	_tick_aura(delta)
	_dynamite_cooldown_left = maxf(0.0, _dynamite_cooldown_left - delta)
	_dome_click(delta, right_click_held() or TouchControls.skill_fired)

	# attack lockout — frozen in place while attack animation plays
	if is_attacking:
		move_by_push_only()
		_set_active()
		return

	# spacebar OR left-click toggles the aura — both land on attack_action(),
	# same as every other class.
	if attack_pressed:
		attack_action()
		return

	_handle_movement(delta)
	_tick_regen(delta)   # player.gd's, not a local copy


# =============================================================================
# AURA TICKING
# =============================================================================

func _tick_aura(delta: float) -> void:
	# runs every frame while the aura is active. handles both mana drain
	# and damage ticks, plus the auto-deactivate when mana hits 0.
	if not aura_active:
		return
	# DOWN IN A FORGE PARTY (0.186.0): the ring goes out. Lit when he fell,
	# it burnt on - and the attack key that puts it out is the one a fall
	# takes away (effects_let_attack()).
	if down_in_run:
		_deactivate_aura()
		return

	# active aura counts as "doing something" — reset idle timer so regen
	# doesn't kick in while the tank is actively damaging enemies
	_set_active()

	if ring_by_dynamite:
		# Lit by throwing: the throws paid for it, and it goes out a little
		# after the last one (DYNAMITE SETTINGS).
		_ring_linger_left -= delta
		if _ring_linger_left <= 0.0:
			_deactivate_aura()
			return
	else:
		# mana drain tick
		mana_drain_timer += delta
		if mana_drain_timer >= mana_drain_tick:
			mana_drain_timer = 0.0
			mana = clamp(mana - mana_drain_cost, 0, max_mana)
			if mana <= 0:
				_deactivate_aura()
				return

	# damage tick. hasten() applies agility — read per tick rather than cached,
	# because agility can go up mid-fight on a skill-up and the aura is the one
	# attack in the game that is already running when that happens.
	aura_timer += delta
	if aura_timer >= hasten(aura_tick):
		aura_timer = 0.0
		_deal_aura_damage()


# =============================================================================
# MOVEMENT (LERP, ON PLAYER.GD'S SHARED STEPS)
# =============================================================================

func _handle_movement(delta: float) -> void:
	# The same WASD as every class (nothing while typing); only the easing of
	# the velocity below is the tank's own.
	var direction: Vector2 = _read_move_direction()

	if direction != Vector2.ZERO:
		_handle_moving(direction, delta)
	else:
		_handle_idle()

	# THE SAME WADE AS EVERY OTHER CLASS, WIRED BY HAND.
	#
	# Tank replaces player.gd's _physics_process instead of extending it, so it
	# inherits these functions but not the call to them - anything added to the
	# base loop has to be repeated here or tank silently does without it. The
	# shove this replaced was never wired here at all, and tank's mask has
	# excluded the enemies layer since well before that, so tank has been
	# walking through enemies with no weight and no latch this entire time.
	var wading: Array[CharacterBody2D] = _enemies_overlapping()
	if not wading.is_empty():
		velocity *= _wade_drag_factor(wading.size())

	var position_before: Vector2 = global_position
	# A shove or a pull rides on the move and comes off after it, so the ease
	# above never carries it into the next frame (0.77.0).
	var push: Vector2 = effects_push()
	velocity += push
	move_and_slide()
	velocity -= push
	_displace_wading_enemies(wading, delta)
	_accrue_agility_from_travel(global_position.distance_to(position_before))


func _handle_moving(direction: Vector2, delta: float) -> void:
	# WALKING DOES NOT STOP REGENERATION (0.176.5). The owner:
	# "warrior seems to be the only char that regends while moving". Since
	# 0.117.0 walking regenerates for every class - player.gd's loop - but
	# this, the tank's own loop, still called _set_active() here ("moving
	# counts as activity"), so the tank alone came back only standing still.
	# Attacking, the aura, dynamite and being hit still stop it.

	# sprint check — duplicated from player.gd because tank overrides
	# _physics_process entirely with its lerp-based movement
	var wants_sprint: bool = Input.is_action_pressed("sprint") and stamina > 0 \
		and effects_let_sprint()
	_is_sprinting = wants_sprint

	# compute target velocity, then lerp toward it for smooth heavy-class feel
	# - chilled slower, frozen or rooted still (0.77.0, player.gd's effects).
	var base_speed:   float = speed + (agility - 1) * PlayerStats.AGILITY_SPEED_PER_LEVEL
	var actual_speed: float = base_speed * sprint_speed_multiplier if _is_sprinting else base_speed
	velocity = velocity.lerp(direction.normalized() * actual_speed * effects_speed_scale(), 0.3)

	# stamina out and agility XP in, the same as every class
	if _is_sprinting:
		_sprint_tick(delta)

	# animation + speed scale for sprint visual polish
	if _sprite != null and not effects_still_sprite(_sprite):
		_sprite.play(get_walk_animation(direction))
		_sprite.speed_scale = sprint_speed_multiplier if _is_sprinting else 1.0

	last_direction = direction
	take_step()
	# The map uncovers on this signal (player.gd's _on_moved_for_map).
	moved.emit(global_position, str(last_direction))


func _handle_idle() -> void:
	# lerp velocity to zero for smooth stop (no sudden halt)
	velocity = velocity.lerp(Vector2.ZERO, 0.3)
	_stop_sprint()
	if _sprite != null and not effects_still_sprite(_sprite):
		_sprite.play(get_idle_animation())
		_sprite.speed_scale = 1.0


# =============================================================================
# REGEN (DUPLICATED FROM PLAYER.GD)
# =============================================================================

# REGEN (REMOVED — INHERITED FROM PLAYER.GD)
# =============================================================================
# tank used to carry its own copy of _tick_regen(), from when it fully overrode
# _physics_process() and player.gd's regen therefore never ran. It called
# regen_rate and _regen_stats(), neither of which exists any more: player.gd's
# regen was rewritten to scale with each stat's maximum, because a flat rate of
# 1.0/second against a mana pool that grows by 16 a level meant a high-level
# mage waited minutes for a bar the game expected to refill in about one.
#
# Two copies of a rule is how that drift happens. There is one.


# =============================================================================
# ATTACK OVERRIDE — AURA TOGGLE
# =============================================================================

func in_the_forge() -> bool:
	return is_inside_tree() and get_tree().get_first_node_in_group(FORGE_GROUP) != null


# HELD, THE DYNAMITE KEEPS THROWING (0.119.2). The owner: "click to hold i
# think limiting the attack was a bad idea". 0.117.0 left the tank out of the
# held attack because attack is its aura's switch, and a held switch flicks
# it on and off - but with the Dynamite out a second press is another throw,
# as the warrior's is another swing. Everywhere, not only in the Forge: the
# pace is still the cooldown's and each throw still costs its mana.
func touch_attack_repeats() -> bool:
	"""Held, the Dynamite throws stick after stick; the aura's switch never
	repeats."""
	return equipped_weapon_attack() == ItemData.WeaponAttack.DYNAMITE


func touch_attack_ready() -> bool:
	"""The next throw once the last one's cooldown is over and there is the
	mana for it - so a held button with an empty bar is quiet (the press that
	started it still says "Not enough mana"), as the mage's is."""
	return _dynamite_cooldown_left <= 0.0 and mana >= dynamite_mana_cost


func attack_action() -> void:
	# OVERRIDE: tank's spacebar attack TOGGLES the aura on or off.
	# the tank has no direct strike — the aura IS the attack. Unless Dynamite is
	# equipped, when attack throws a stick, and the throw lights the ring.
	if equipped_weapon_attack() == ItemData.WeaponAttack.DYNAMITE:
		throw_dynamite(aim_point())
		return
	if aura_active:
		_deactivate_aura()
	else:
		_activate_aura()


func _activate_aura() -> void:
	# A TICK'S MANA, AND IT IS PAID NOW (0.56.0). The drain clock started again
	# at every switch and charged nothing on the way in, so switching off and on
	# every 0.45 s burned enemies for nothing - with 1 mana left.
	if mana < mana_drain_cost:
		# show_notice() comes from player.gd, which this class extends —
		# no reference to look up, and the de-duplication there means
		# mashing the aura key with an empty bar shows one label, not forty.
		Audio.play("refused")
		show_notice("Not enough mana")
		return

	# toggling aura on counts as activity
	_set_active()

	# Below the mana guard — an aura that refused to start should not announce
	# itself. There is no matching id for switching it off; if that turns out
	# to want one, it is a new entry in audio.gd rather than a change here.
	Audio.play("aura_on")
	mana = clamp(mana - mana_drain_cost, 0, max_mana)

	aura_active      = true
	ring_by_dynamite = false
	aura_timer       = 0.0
	mana_drain_timer = 0.0
	_aim_ring_fired()

	if _firering != null:
		_firering.visible = true
		_firering.play("firering")


func _deactivate_aura() -> void:
	aura_active = false
	ring_by_dynamite = false
	_ring_linger_left = 0.0
	if _firering != null:
		_firering.visible = false


# =============================================================================
# DYNAMITE
# =============================================================================

func throw_dynamite(aimed_at: Vector2) -> Array[Dynamite]:
	# One stick; or one throw in ten a bundle of three; or one in a hundred a
	# barrage of five (THE ROLL) - all for one price. Returns what was thrown
	# - empty when refused - for the tests.
	var thrown: Array[Dynamite] = []
	if _dynamite_cooldown_left > 0.0:
		return thrown
	if mana < dynamite_mana_cost:
		Audio.play("refused")
		show_notice("Not enough mana")
		return thrown

	_set_active()
	mana -= dynamite_mana_cost
	# hasten() applies agility, the same as the aura's tick and the mage's cast.
	_dynamite_cooldown_left = hasten(dynamite_cooldown)
	_light_ring_by_dynamite()
	Audio.play("dynamite_throw")
	_aim_ring_fired()

	var landing: Vector2 = dynamite_landing(aimed_at)
	var reach: Vector2 = landing - global_position
	# The line of the throw. A throw at the tank's own feet has none, so it is
	# taken as thrown to the right.
	var along: Vector2 = reach.normalized() if reach.length() > 0.5 else Vector2.RIGHT
	# The owner panel's "Always roll the 1%" (Player.rare_forced()) is the
	# barrage, and its "Always roll the 10%" (common_forced()) the bundle - the
	# rare one first, with both on, as the dice take it first.
	var count: int = sticks_for(randf(), DescentBoons.barrage_chance(dynamite_barrage_chance),
		DescentBoons.bundle_chance(dynamite_bundle_chance))
	if rare_forced():
		count = DYNAMITE_BARRAGE_STICKS
	elif common_forced():
		count = DYNAMITE_BUNDLE_STICKS
	if count == 1:
		thrown.append(_throw_stick(landing, 0.0))
		return thrown
	# A ring round the aim, one point toward the throw: a bundle's triangle or
	# a barrage's wider five.
	var spread: float = DYNAMITE_BARRAGE_SPREAD if count == DYNAMITE_BARRAGE_STICKS else DYNAMITE_BUNDLE_SPREAD
	for i in count:
		var at: Vector2 = landing + along.rotated(TAU * i / count) * spread
		# The ring of sticks round the aim stays this side of a wall too.
		at = Targets.short_of_wall(self, landing, at)
		thrown.append(_throw_stick(at, DYNAMITE_SECOND_DELAY * i))
	return thrown


func dynamite_landing(aimed_at: Vector2) -> Vector2:
	"""Where a stick aimed at `aimed_at` comes down: there, or
	DYNAMITE_MAX_THROW toward it. The aim ring's ball points here too."""
	var reach: Vector2 = aimed_at - global_position
	if reach.length() > DYNAMITE_MAX_THROW:
		reach = reach.normalized() * DYNAMITE_MAX_THROW
	# This side of a wall thrown at (0.69.1): a stick does not go through a
	# crypt door into the next room (reach_short_of_wall()).
	return reach_short_of_wall(global_position + reach)


static func dynamite_mana_cost_at(class_mana_base: int, class_mana_per_level: int, at_level: int) -> int:
	"""What one throw costs a tank of this class curve at this level: the
	level's own bar over DYNAMITE_THROWS_PER_BAR, rounded up, never under 1."""
	var bar: int = PlayerStats.max_for(class_mana_base, class_mana_per_level, maxi(at_level, 1))
	return maxi(1, ceili(float(bar) / float(DYNAMITE_THROWS_PER_BAR)))


static func sticks_for(roll: float, barrage_chance: float, bundle_chance: float) -> int:
	"""How many sticks a throw is, for a roll of randf(): the barrage's five
	for the lowest barrage_chance of rolls, the bundle's three for the next
	bundle_chance, one for the rest."""
	if roll < barrage_chance:
		return DYNAMITE_BARRAGE_STICKS
	if roll < barrage_chance + bundle_chance:
		return DYNAMITE_BUNDLE_STICKS
	return 1


func _light_ring_by_dynamite() -> void:
	# A throw lights the ring, or keeps it lit. A ring already lit by the aura
	# key cannot be here: putting Dynamite on puts that one out (_on_gear_changed).
	_ring_linger_left = DYNAMITE_RING_LINGER
	if aura_active:
		return
	Audio.play("aura_on")
	aura_active = true
	ring_by_dynamite = true
	aura_timer = 0.0
	mana_drain_timer = 0.0
	if _firering != null:
		_firering.visible = true
		_firering.play("firering")


# =============================================================================
# THE FIRE DOME (0.182.0)
# =============================================================================
# The owner: "so the tank has pure fire resistance and mythic dynamite, dome
# is pretty cool idea", "stored heat changes the color of dome and increases
# fire damage by a lot", "anything that touches the dome heats it up and deals
# damage". Right-click (the touch pad's "Dome") plants one where the tank
# stands, any weapon - firedome.gd is the dome itself. It is worth a ring
# tick at its edge (dome_tick()), so it grows with the weapon as the ring
# does.
#
# With Dynamite in hand every dome rolls, as the mythic's throws do:
#   1 in 100   THE INFERNO: twice as big, twice as long, at full heat from
#              the start, and bullets bounce off it (firedome.gd)
#   1 in 10    DOME_STICKS sticks round its edge, lit to go off with its burst
const FireDome := preload("res://src/projectiles/firedome.gd")
const DOME_MANA := 40
const DOME_COOLDOWN := 10.0
const DOME_STICKS := 6
var dome_cooldown_left: float = 0.0
var dome_sticks_chance: float = 0.10
var dome_inferno_chance: float = 0.01
var _right_was_down: bool = false


func touch_skill_name() -> String:
	return "Dome"


func dome_refusal() -> String:
	"""Why a right-click now would plant nothing, in words - or "" when it
	would."""
	if is_dying:
		return ""
	if dome_cooldown_left > 0.0:
		return "Dome ready in %ds" % ceili(dome_cooldown_left)
	if mana < DOME_MANA:
		return "Not enough mana"
	return ""


func _dome_click(delta: float, down: bool) -> Dictionary:
	"""One frame of right-click: the frame it goes down, a dome if it is
	ready, or why not. Holding it does nothing more."""
	dome_cooldown_left = maxf(dome_cooldown_left - delta, 0.0)
	var clicked: bool = down and not _right_was_down
	_right_was_down = down
	if not clicked or is_dying or not effects_let_attack():
		return {}
	var refusal: String = dome_refusal()
	if refusal != "":
		if is_inside_tree():
			show_notice(refusal)
		return {}
	return plant_dome()


func dome_tick() -> int:
	"""What the dome's edge burns for, cold: a ring tick, rolled."""
	return roundi((aura_damage + weapon_damage_roll()) * get_damage_multiplier())


func plant_dome() -> Dictionary:
	"""THE FIRE DOME where the tank stands, paid for. Returns {kind, dome,
	sticks} for the tests: "dome", "sticks" or "inferno"."""
	_set_active()
	mana -= DOME_MANA
	dome_cooldown_left = hasten(DOME_COOLDOWN)
	var dynamite: bool = equipped_weapon_attack() == ItemData.WeaponAttack.DYNAMITE
	var inferno: bool = dynamite and (rare_forced() or randf() < dome_inferno_chance)
	var sticks: bool = dynamite and not inferno and (common_forced() or randf() < dome_sticks_chance)
	# On his feet: the middle of his own rings.
	var at: Vector2 = global_position + aim_ring_feet()
	var dome: Node2D = FireDome.spawn(spawn_parent(false), at, dome_tick(), inferno, false, self)
	Audio.play("dynamite_throw")
	var flags: int = (RemoteAttacks.FLAG_INFERNO if inferno else 0) | (RemoteAttacks.FLAG_STICKS if sticks else 0)
	Presence.tell_attack("dome", at, at, 0.0, flags)
	var thrown: Array = []
	if sticks:
		for landing in dome_stick_spots(at, (dome.call("size") as Vector3)):
			thrown.append(_throw_stick(landing, dome_stick_delay(float(dome.get("lasts")))))
	return {"kind": "inferno" if inferno else ("sticks" if sticks else "dome"), "dome": dome, "sticks": thrown}


static func dome_stick_spots(at: Vector2, outline: Vector3) -> Array:
	"""Where the 10%'s sticks land: evenly round the dome's floor ring."""
	var spots: Array = []
	for k in DOME_STICKS:
		var turn: float = TAU * float(k) / float(DOME_STICKS) - PI * 0.5
		spots.append(at + Vector2(cos(turn) * outline.x, sin(turn) * outline.z))
	return spots


static func dome_stick_delay(lasts: float) -> float:
	"""How long a stick waits after landing, so it goes off with the burst."""
	return maxf(lasts - Dynamite.FLIGHT_SECONDS - Dynamite.FUSE_SECONDS, 0.0)


func _throw_stick(landing: Vector2, delay: float) -> Dynamite:
	var stick: Dynamite = DYNAMITE_SCENE.instantiate()
	# A stick is worth dynamite_stick_ticks ring ticks - see DYNAMITE SETTINGS.
	# Rolled per stick: two sticks are two hits.
	stick.explosion_damage = roundi((aura_damage + weapon_damage_roll()) * get_damage_multiplier() * dynamite_stick_ticks)
	stick.caster = self
	stick.delay = delay
	spawn_parent().add_child(stick)
	stick.throw_from(global_position, landing)
	# A picture of it for everyone else in the area (0.19.0, remoteattacks.gd).
	Presence.tell_attack("dyn", global_position, landing, delay)
	return stick


func _on_gear_changed() -> void:
	var dynamite: bool = equipped_weapon_attack() == ItemData.WeaponAttack.DYNAMITE
	# Dynamite put on while the aura key's ring is burning: it goes out,
	# because attack no longer reaches it to turn it off. The first throw
	# lights it again, the Dynamite's way.
	if aura_active and dynamite and not ring_by_dynamite:
		_deactivate_aura()
	# Dynamite taken off while its throws have the ring lit: out, or it would
	# burn on with nothing paying for it.
	if aura_active and ring_by_dynamite and not dynamite:
		_deactivate_aura()


func _deal_aura_damage() -> void:
	# damage all enemies currently inside the $aura collision area.
	#
	# This used to also emit GameState.aura_damage_dealt on every hit,
	# described as being "for analytics / multiplayer sync." Neither existed —
	# nothing connected to that signal, and it fired once per enemy per aura
	# tick into an empty bus, which is the most expensive place in this file to
	# do nothing. The emit went first; the declaration went with the rest of
	# that bus later (see the note at the top of gamestate.gd). When multiplayer
	# is real, the signal it needs should be designed around what listens.
	if _aura == null:
		return

	# Scaled by get_damage_multiplier(), the same shared function every class's
	# damage uses (see player.gd). It was a flat aura_damage constant with no
	# scaling at all, so the tank gained attack XP from every tick while that
	# skill never affected the tank's own output. Computed once outside the
	# loop: every enemy in range takes the same number, and the multiplier is
	# not recomputed per body.
	# NEW: THE EQUIPPED MAUL, ADDED TO THE AURA RATHER THAN REPLACING IT.
	#
	# A weapon's damage is one number and an aura tick is not one kind of hit —
	# this one lands four times a second on everything in range, which is why
	# aura_damage is 9 where the warrior's swing is 24. The maul ladder is
	# scaled to that: 8 at iron rather than the 24 it was authored with, so a
	# maul adds the same PROPORTION of the tank's damage that a sword adds of
	# the warrior's. Authored flat, an ember maul would have put 120 on a tick
	# that fires four times a second and made the tank do 968 dps to the
	# warrior's 233.
	#
	# ROLLED ONCE PER TICK AND SHARED, not once per enemy. A tick is a single
	# event that happens to touch several things — the whole ring pulses with
	# one value, and rolling per body would make a crowd look like static.
	var scaled_aura_damage: int = roundi(
		(aura_damage + weapon_damage_roll()) * get_damage_multiplier() * DescentBoons.aura_scale())

	# NO XP HERE - see the class comment. Attack trains at the kill, on the
	# server; this loop only hurts things.
	# BODIES AND HURTBOXES, each once (Targets.touching(), 0.93.1): the
	# Endless's swarm is hurtboxes alone, and the ring read bodies alone.
	for body in Targets.touching(_aura):
		if not body.is_in_group("enemies"):
			continue
		if not body.has_method("take_damage"):
			continue
		# NOT THROUGH A WALL (0.69.1). The ring reaches 74 px either side and
		# 42 up and down - through a crypt door, a pillar or the wall of the
		# next room. The line from the tank's body to each monster's must be
		# clear (can_hit()).
		if not can_hit(body):
			continue
		body.take_damage(scaled_aura_damage)


# =============================================================================
# ANIMATION OVERRIDES
# =============================================================================

# get_walk_animation() and get_idle_animation() used to be overridden here with
# code CHARACTER FOR CHARACTER IDENTICAL to Player's. They are deleted rather
# than converted: an override that does exactly what it overrides is a place for
# the two to drift apart, and that already happened once in this file with the
# regen loop, whose own comment read "DUPLICATED FROM PLAYER.GD".
#
# get_attack_animation below is a real override - the tank has no attack
# animation and holds its idle pose - so it stays.
func get_attack_animation(_dir: Vector2) -> String:
	# tank has no direct attack — toggling the aura doesn't play an
	# attack animation. fall back to idle so the player sprite stays
	# in a clean state if attack_action ever calls this externally.
	return get_idle_animation()


func base_attack_damage() -> int:
	# See player.gd's base_attack_damage(). The aura's per-tick damage, which
	# lands on everything in range rather than on one target.
	return aura_damage


func attack_period() -> float:
	# The aura's tick, four times a second. See player.gd's attack_period()
	# for what reads this and why it is asked of the live character.
	#
	# The dps it produces is PER ENEMY IN RANGE, not total. A tank standing in
	# a pack of six is dealing six times the number the tooltip shows, which is
	# the tank's entire point and not something one figure can say.
	# hasten() applies agility, so this is the rate actually delivered.
	return hasten(aura_tick)


# =============================================================================
# DAMAGE HANDLING OVERRIDE
# =============================================================================

func take_damage(amount: int, element: int = Element.Type.NONE) -> void:
	# wraps player.take_damage with tank-specific behavior:
	# - deactivates the aura if the hit killed the tank
	#
	# THE TANK USED TO PLAY ITS hitflash ANIMATION HERE, the one class that did,
	# which swapped out whatever it was showing - a ring cast cut short. Since
	# 0.58.0 every class flashes the same way, the artist's white drawn over the
	# frame on screen (player.gd _play_hit_flash(), hitflash.gd), and the tank's
	# hitflash frames stay on the sheet for older games that relay them.
	var was_alive: bool = hp > 0
	# BASTION (a Descent run's, 0.124.0): less while the aura burns.
	if aura_active and amount > 0:
		amount = maxi(1, roundi(float(amount) * DescentBoons.bastion_scale(true)))
	super.take_damage(amount, element)

	# deactivate aura if tank just died so it doesn't keep ticking damage
	# during the death animation
	if was_alive and hp <= 0:
		_deactivate_aura()


# =============================================================================
# PHASE 2 ABILITY STUB
# =============================================================================

# TRUE while an expand is running. See the note in activate_expand().
var _expanding: bool = false


func activate_expand() -> void:
	# 4-second sprite scale-up. costs 25 mana.
	#
	# NOTHING CALLS THIS YET - it is the Phase 2 stub. The two guards below are
	# here anyway, because the bug they prevent is invisible while the function
	# is unreachable and lands on whoever wires it up.
	#
	# FOUR SECONDS IS A LONG AWAIT ON A TANK. This is the class built to stand
	# in damage, so dying during the hold is the expected case, not the edge
	# one - and a death takes the scene with it. There is nothing in the log
	# when that happens: a coroutine whose node is gone is dropped silently, not
	# with an error. combat.gd has the measured table.
	#
	# Death is the harmless version, because the node and its 1.5 scale go
	# together. The case to actually think about when wiring this up is the one
	# the guard catches - alive, out of the tree - because the guard returns
	# BEFORE `_expanding = false`. Come back into the tree and the flag is still
	# true, so the `if _expanding: return` at the top rejects every future press
	# and the sprite stays at 1.5 forever. Whoever calls this first should decide
	# whether the restore belongs in a deferred/`tree_exiting` path instead; it
	# is left as-is rather than guessed at, since nothing calls it yet.
	#
	# AND IT MUST NOT OVERLAP ITSELF. Two presses inside four seconds used to
	# start two timers; the first to fire shrank the sprite while the second
	# hold was still paid for and supposedly running. The player loses the
	# ability they just spent 25 mana on.
	if _expanding:
		return
	if mana >= 25:
		_expanding = true
		mana = clamp(mana - 25, 0, max_mana)
		# RESTORE WHAT WAS THERE, NOT WHAT SOMEBODY ASSUMED WAS THERE.
		#
		# The shrink below used to write Vector2(1.0, 1.0) to both. The scene had
		# the root at 0.9 and the fire ring at 1.625 x 1.597, so the first expand
		# would have left the tank permanently resized and the ring a third
		# smaller - invisible only because nothing calls this yet.
		#
		# The root is 1.0 in the scene now (the 0.9 made the sprite ripple while
		# walking - see the commit that changed tank.tscn), which happens to make
		# the old root line right. The ring's would still have been wrong, and the
		# next person to tune either value in the editor would break it again.
		# Captured here, so neither number is written down twice.
		var root_scale_before: Vector2 = scale
		var ring_scale_before: Vector2 = _firering.scale if _firering != null else Vector2.ONE
		scale = Vector2(1.5, 1.5)
		if _firering != null:
			_firering.scale = Vector2(1.5, 1.5)
		await get_tree().create_timer(4.0).timeout
		# PAST AN AWAIT - same guard and same reason as fishingspot.gd and
		# characterhud.gd. Nothing below is safe on a node that has been freed.
		if not is_instance_valid(self) or not is_inside_tree():
			return
		_expanding = false
		scale = root_scale_before
		# is_instance_valid rather than a null check, uniquely here: this is the
		# far side of a four-second await, and a cached reference to a freed
		# node is non-null while has_node() would have returned false.
		if is_instance_valid(_firering):
			_firering.scale = ring_scale_before
