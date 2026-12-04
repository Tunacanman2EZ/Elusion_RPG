# bushmage enemy — caster that summons a stationary vine attack in front of
# itself, stretching toward the player. Presses in to its wedge on the ring
# around the player (Formation.RING_RADIUS, 36px) and casts from there. It never
# retreats.
#
# attack flow:
# 1. bushmage plays directional attack animation (attackleft/right/up/down)
# 2. on contact_frame, spawns vine.tscn AT THE PLAYER's position, parented
#    into the Y-sorted "groundeffects" group so it renders under the player
# 3. vine plays its own stretch animation in the same direction
# 4. vine damages player on its own impact frame
# 5. vine despawns when its animation finishes
#
# spawn guard:
# _vine_spawned_this_attack flag ensures only ONE vine per attack cycle,
# even if the attack animation loops or frame_changed fires extra times.
# the flag resets at the start of each new _trigger_attack call.
#
# WHY THIS CLASS STILL REPLACES BaseEnemy._physics_process. It uses the same
# formation slots every other enemy does, so the reason is no longer positioning
# - it is that BaseEnemy's state machine can flee and hold fire, and this one
# must do neither. A mage that backs off is the exact bug this class was rebuilt
# to remove, and a mage that stops to check attack_range before casting would
# hold position outside a reach it is already well inside.
#
# The cost of overriding is real and has bitten before: BaseEnemy grows a rule,
# this class does not get it. The leash below is the scar from the last time.
# Anything added to BaseEnemy._physics_process needs a decision about this file.
extends BaseEnemy
class_name BushMage

# How far a bush mage chases: the class's own leash, set in _init() (below).
const CHASE_LEASH := 1500.0

# This enemy's reward profile. See BaseEnemy.enemy_data — the hp, xp, loot tier
# and pet that used to be assigned in _ready() below all live in this file now.
const ENEMY_DATA := preload("res://data/enemies/bushmage.tres")


# =============================================================================
# EXPORTED SETTINGS
# =============================================================================

# damage dealt by the vine effect (passed to the spawned vine instance)
@export var attack_power: int = 8

# WHERE THE MAGE CASTS FROM: its wedge on the ring, at Formation.RING_RADIUS.
#
# desired_distance and distance_tolerance USED TO LIVE HERE and are gone. They
# held the mage at 24px from the player, and 24px is a number with a consequence
# nobody had worked out: only SEVEN bodies of radius 10 fit shoulder to shoulder
# on a circle that small. Mage eight onward had nowhere to stand, so they pressed
# against the ones already there and circled looking for a gap that could not
# exist. The ring radius is 36, where exactly eleven fit - so the eighth, ninth,
# tenth and eleventh mages now have a place to be, and the twelfth is the first
# one left outside.
#
# The vine damages a 150x149 box centred where it spawns, reaching about 75px in
# every direction, so casting from 36px lands comfortably. Standing on the ring
# is not standing back.

# How close to the PLAYER a mage has to be before it will cast.
#
# Set past ring 2 (56px) on purpose, so the mages that could not fit on the
# inner ring still fight instead of standing behind the front rank watching.
# Still well inside the vine's ~75px reach, so every cast this permits is a cast
# that can actually connect.
const CAST_RANGE := Formation.RING_RADIUS + 24.0

# frame of the bushmage attack animation where the vine spawns
@export var contact_frame: int = 3

# vine projectile scene — assign in inspector or rely on the default preload
@export var vine_scene: PackedScene = preload("res://scene/projectiles/vine.tscn")

# THE RING (0.23.0). In an area with a BulletZone - the Field - the vine still
# erupts as it always has (the heavy hit, from below) and the mage also sends a
# slow ring of orbs out from itself (the chip). The ring leaves with a GAP
# toward the player, half a step round: the vine already punishes standing
# where you are, and the ring punishes the panicked sidestep into it.
const RING_ORBS := 10
const RING_SPEED := 70.0       # px/s
const RING_SHARE := 0.35       # of the vine's damage, per orb


# =============================================================================
# STATE
# =============================================================================

# guards against multiple vine spawns within a single attack cycle.
# set false on each _trigger_attack, set true after the first spawn.
var _vine_spawned_this_attack: bool = false


# =============================================================================
# NODE REFERENCES
# =============================================================================

@onready var sprite: AnimatedSprite2D = $animatedsprite2d


# =============================================================================
# LIFECYCLE
# =============================================================================

func _init() -> void:
	# COMMIT TO THE CHASE. The default leash is 400, so the mage gave up and
	# walked home the moment the player got that far - which is exactly why the
	# mages in the field sat at the edge casting into empty space. A rush-in
	# caster pursues across the room instead of guarding a spot.
	#
	# IN _init, NOT _ready, so a level can still choose. Instancing a scene
	# runs _init and then writes the values the scene file stores, so this is
	# the class's default and a placement that sets leash_range keeps its own.
	# It used to be set in _ready(), after the scene's values, which overwrote
	# every placement - the Big Field's mages, set to 250 so one field does not
	# pull the next, chased from 1,500 like any other. bushmage.tscn carries no
	# leash_range for the same reason: a stored value would replace this one.
	# The number is CHASE_LEASH so the exporter can read it in the editor,
	# where this never runs (BaseEnemy.authored_leash(), 0.69.2).
	leash_range = CHASE_LEASH


func _ready() -> void:
	# class-specific stat overrides BEFORE super._ready() so BaseEnemy
	# wires the healthbar and attack timer with the right values
	# Guarded so a per-placement override set in the Inspector still wins.
	if enemy_data == null:
		enemy_data = ENEMY_DATA

	# COMBAT TUNING STAYS HERE. Only the reward profile moved to the .tres.
	# attack_range in particular could not move: it is derived from the ring
	# geometry, so it is not a number you can write down in a data file.
	attack_cooldown = 1.2
	# Kept EQUAL to CAST_RANGE rather than near it. This class decides its own
	# casts from CAST_RANGE, but inherited code still reads attack_range, and two
	# numbers that mean "close enough to fight" will eventually disagree.
	attack_range    = CAST_RANGE

	super._ready()

	# wire frame_changed so we can spawn the vine on contact_frame
	sprite.frame_changed.connect(_on_frame_changed)


func _physics_process(_delta: float) -> void:
	# override BaseEnemy's _physics_process entirely — bushmage uses
	# chase-and-hold instead of the default flee/attack/idle pattern.
	#
	# Which means the base class's mirror check never runs here either: a
	# mirror (shared monsters) only follows the leader's mage.
	# FROZEN (BaseEnemy, 0.181.0) as the base brain is.
	var frozen: bool = _frozen_tick(_delta)
	if net_mirror:
		_net_follow(_delta)
		return
	if frozen:
		return
	if _dozes():
		return
	if waits_this_tick():
		_wait_drift()
		return
	# is_instance_valid, not == null: the target may be another player's
	# picture (shared monsters), freed the moment they leave the area.
	if not is_instance_valid(player):
		_resolve_player()
		return

	attack_direction = _get_direction_to_player()

	# while attacking, freeze in place and let the animation play out - except
	# for easing out from under the player, which does not interrupt the cast.
	# See BaseEnemy._standoff_velocity().
	if is_attacking:
		_keep_seat()
		velocity = _standoff_velocity()
		_slide()
		return

	var dist: float = global_position.distance_to(player.global_position)

	# LEASH.
	#
	# BaseEnemy._physics_process does this check, but this class replaces that
	# method wholesale rather than extending it — so bush mages had no leash
	# at all. They followed the player across the entire map and never went
	# home, which is also why they ended up far from the bushes they spawn in.
	# Every other enemy respects leash_range; this one silently opted out by
	# overriding the only place it was enforced.
	#
	# AND NOTICE (0.30.0): it comes after you inside notice_range, like every
	# other monster (BaseEnemy.keep_after()), and only then follows you out to
	# its 1,500 - it used to notice you from 1,500 too.
	if not keep_after(dist) and _retarget_nearer(_delta):
		dist = global_position.distance_to(player.global_position)
		keep_after(dist)
	if not engaged:
		_handle_return_home()
		return
	is_returning_home = false
	# A SEAT, OR IT WAITS ITS TURN (BaseEnemy, SEATS).
	if not take_seat(dist):
		_wait_turn()
		return

	# TAKE A PLACE ON THE RING AND CAST FROM IT.
	#
	# THIS IS A RETURN TO THE FORMATION, AND THE HISTORY MATTERS because the last
	# time mages used it they cast from across the room. Two causes, both dealt
	# with rather than worked around:
	#
	#   * They BACKED OFF when the player closed. That kiting branch is gone and
	#     is not coming back - a mage never retreats now.
	#   * Their slot sat on a square grid whose ring was 40 to 60px out, tuned by
	#     a stride constant that moved the radius and the spacing together. Now
	#     the ring is a fixed 36px, which is inside the vine's reach with room to
	#     spare, and the count is derived from it instead of fighting it.
	#
	# What the formation buys that charging the player does not: eleven mages get
	# eleven DIFFERENT places to stand, all of them in casting range, spread the
	# whole way around. Charging one point means they all want the same pixel and
	# the ones behind spend the fight circling for a gap.
	var slot_target: Vector2 = _get_slot_target_position()

	# CAST WHEN THE SPELL CAN REACH, not when standing exactly on the wedge.
	#
	# Slot arrival is a 6px window around a point that moves with the player, and
	# movement here is cardinal-only - so a mage chasing a player who is actually
	# running would keep just missing that window and never fire a single vine.
	# Whether a vine lands is a question about range to the PLAYER, so ask that
	# instead, and keep walking to the wedge the rest of the time. The result is
	# a mage that closes and casts on the way in rather than casting only once
	# parked, which is the aggression the formation was supposed to add to, not
	# replace.
	if attack_ready and dist <= CAST_RANGE and _has_line_of_sight(target_point()):
		velocity = _standoff_velocity()
		_slide()
		_trigger_attack()
		return

	if global_position.distance_to(slot_target) > Formation.ARRIVAL_THRESHOLD:
		_press_to(slot_target)
	else:
		_hold_and_attack()


# =============================================================================
# MOVEMENT MODES
# =============================================================================

func _press_to(slot_target: Vector2) -> void:
	# PUSH IN AND TAKE THE SPOT. _steered_direction_to takes a clear line when
	# there is one, routes around walls when there is not, and goes AROUND other
	# enemies in the way rather than into them - which is what lets a mage work
	# its way through the crowd already standing on the ring instead of jamming
	# behind them.
	#
	# MOVE by the steered heading, FACE toward the player. The heading turns
	# corners while going around people and would spin the sprite with it; what
	# the player should see is a mage bearing down on them the whole time.
	var pos_before: Vector2 = global_position
	var step: String = _steered_direction_to(slot_target)
	velocity = _vec_from_dir(step) * get_move_speed() * stir_speed()
	_slide()
	_walk_facing = Facing.from_vec_stable(player.global_position - global_position, _walk_facing)
	play_walk_animation(_walk_facing)
	_record_nav_movement_result(pos_before)


func _hold_and_attack() -> void:
	# in the sweet spot — stop and cast when ready, otherwise idle.
	#
	# NOT QUITE STOPPED: the standoff still runs, so a mage the player walks
	# onto slides out from underneath instead of being stood on. It is zero
	# whenever there is no overlap, which is nearly always, so this is the same
	# "hold still and cast" it has always been.
	velocity = _standoff_velocity()
	_slide()
	if attack_ready:
		_trigger_attack()
	else:
		play_idle_animation(attack_direction)


# =============================================================================
# ATTACK OVERRIDE
# =============================================================================

func _trigger_attack() -> void:
	# reset the spawn guard so this attack can spawn a vine.
	# then delegate to BaseEnemy._trigger_attack which sets attack_ready,
	# is_attacking, starts the cooldown timer, and plays the attack animation.
	_vine_spawned_this_attack = false
	super._trigger_attack()


# =============================================================================
# SUBCLASS OVERRIDES
# =============================================================================

func get_move_speed() -> float:
	# FASTER THAN THE PLAYER (base 90) on purpose. A caster that means to rush in
	# and cast at close range cannot be slower than the thing it is chasing, or
	# it never closes the gap - it just trails the player to its leash limit and
	# gives up. This is the other half of why the mages hung back.
	return 115.0


# bushmage doesn't use the BaseEnemy fire_projectile hook because we spawn
# from frame_changed instead. kept empty for documentation.
func fire_projectile() -> void:
	pass


# =============================================================================
# VINE SPAWNING
# =============================================================================

func _on_frame_changed() -> void:
	# A mirror's cast is a picture; the vine is the leader's (shared monsters).
	if net_mirror:
		return
	# spawn the vine ONCE per attack cycle, on contact_frame.
	# the spawn guard prevents multiple vines if the attack animation loops
	# or frame_changed fires repeatedly during the same cast.

	# if we're not in an attack animation, reset the guard so the next
	# attack can spawn fresh (covers the idle->attack transition cleanly)
	if not sprite.animation.begins_with("attack"):
		_vine_spawned_this_attack = false
		return

	# guard: already spawned this attack
	if _vine_spawned_this_attack:
		return

	# guard: not on the contact frame yet
	if sprite.frame != contact_frame:
		return

	_spawn_vine()
	_vine_spawned_this_attack = true


func _spawn_vine() -> void:
	# instantiate vine at bushmage's OWN position (this is the original,
	# intended design — the vine's stretch animation visually reaches
	# toward the player from here; only petvine.gd spawns at the target
	# directly, since pets use a different no-travel eruption style).
	# parented into the Y-sorted "groundeffects" group so it still renders
	# under characters correctly, regardless of where it spawns. falls back
	# to current_scene if no groundeffects group exists yet, same fallback
	# pattern as pet.gd.
	if vine_scene == null:
		push_warning("BushMage: vine_scene not assigned")
		return

	# THE ELEMENT PICKS THE VINE — see bushsniper.gd. The plain bush mage is
	# EARTH and has no variant, so it gets vine_scene back and the artist's own
	# green. vine_scene is @export, so anything pointed at a custom scene is not
	# in the table and comes back untouched.
	_place_vine(global_position, attack_direction)

	# SHARED MONSTERS: the same vine, from the same spot, on every screen.
	if _net_sync != null and not net_mirror:
		_net_sync.leader_event(self, {"k": "v", "x": snappedf(global_position.x, 0.1),
			"y": snappedf(global_position.y, 0.1), "d": attack_direction})

	# IN THE BULLET-HELL ZONE, THE RING TOO - after the vine, so the "v" goes
	# out ahead of the "b" and every screen plays them in the same order.
	var zone: BulletZone = BulletZone.find(self)
	if zone != null:
		var aim: float = (target_point() - global_position).angle() if is_instance_valid(player) \
			else _vec_from_dir(attack_direction).angle()
		# THE ELEMENT KIT (0.84.0, elementkit.gd) in place of the ring.
		var kit: String = kit_volley()
		var reach: float = global_position.distance_to(target_point()) if is_instance_valid(player) else 0.0
		fire_volley(zone, global_position, aim, kit, reach)
		if _net_sync != null and not net_mirror:
			_net_sync.leader_bullets(self, global_position, aim, kit, reach)


func fire_volley(zone: BulletZone, origin: Vector2, aim: float, volley: String = "",
		reach: float = 0.0) -> void:
	"""The ring, from `origin`, its gap toward `aim` - or its element's kit
	when `volley` names one (elementkit.gd); the vine is placed apart either
	way. This mage's own damage and element, as for every volley
	(BulletZone's header has the contract)."""
	var damage: int = BulletZone.share_of(BulletZone.base_damage(self, null, attack_power), RING_SHARE)
	HitSource.stamp_for(self, "ring")
	if ElementKit.is_kit(volley):
		# No shot of its own to send down the middle; a boulder lands for
		# twice an orb.
		fire_kit(zone, origin, aim, volley, reach, null, damage, damage * 2)
		return
	zone.fire_ring(origin, aim + PI / RING_ORBS, RING_ORBS, RING_SPEED, damage, current_element())


# The vine itself, at `at`, facing `dir`. Split from _spawn_vine() so a mirror
# of this mage (shared monsters) can place the leader's vine with the very
# same steps.
func _place_vine(at: Vector2, dir: String) -> void:
	if vine_scene == null:
		return
	var vine: Node2D = Projectiles.variant_of(vine_scene, current_element()).instantiate()

	# STAMPED HERE BECAUSE THE VINE DOES NOT GO THROUGH spawn_projectile_node().
	#
	# It is a ground effect, not a shot: it parents into "groundeffects" so it
	# draws under characters, which means it skips the one function that stamps
	# the caster's element onto everything else an enemy throws. Nothing noticed,
	# because vine.gd defaults to EARTH and the original bush mage IS earth — so
	# it looked right for exactly one of the seven mages and every elemental
	# variant's vine has been dealing earth damage since the day they existed.
	#
	# BEFORE add_child, which is what runs _ready(). vine.gd does not read
	# element there today; _spawn_one_eruption() in bossenemy.gd is the cautionary
	# tale for what happens when that changes and the assignment is a line late.
	if "element" in vine:
		vine.element = current_element()
	HitSource.tag(vine, self, "vine")

	# DAMAGE MOVED UP HERE TOO, and it was below add_child until the suite
	# started checking. vine.gd does not read it in _ready() today, so nothing
	# was broken - but "nothing is broken today" is what the note above already
	# says about element, and the two have no reason to sit on opposite sides of
	# the call that runs _ready(). Uniform beats individually-justified: the
	# rule is now checkable, and a rule with one documented exception is a rule
	# nobody can apply without reading the exception first.
	# THE PROFILE'S NUMBER WHEN IT HAS ONE. Every other enemy's shot takes
	# EnemyData.projectile_damage through BaseEnemy.spawn_projectile_node(); the
	# vine is placed by hand here and never passed through it, so every mage in
	# the game hit for attack_power's 8 whatever its .tres said - a dark mage and
	# a light one alike. attack_power stays the fallback for a profile with none.
	vine.damage = enemy_data.projectile_damage \
		if enemy_data != null and enemy_data.projectile_damage > 0 else attack_power

	var container: Node = get_tree().get_first_node_in_group("groundeffects")
	if container == null:
		container = get_tree().current_scene
	container.add_child(vine)
	vine.global_position = at
	vine.fire(dir)
	# AFTER fire(), not before: fire() sets the vine's facing, and rotation is
	# part of the transform being interpolated. Resetting first would collapse
	# the position blend and leave the rotation one to spin the vine into place.
	# See BaseEnemy.spawn_projectile_node() for why any of this is needed.
	vine.reset_physics_interpolation()
