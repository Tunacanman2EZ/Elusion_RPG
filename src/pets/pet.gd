# pet.gd — a companion entity. a shrunk, ally-flipped version of an enemy:
# instead of hunting the player, it FOLLOWS the player and attacks the nearest
# ENEMY within aggro range.
#
# supports two attack archetypes so different pets play differently:
#   PROJECTILE — fires projectile_scene at range, traveling toward the target
#   VINE       — spawns projectile_scene AT THE TARGET's position, no travel
#
# design: composition, NOT inheritance from BaseEnemy. every combat value is
# an export so each pet variant tunes individually.
#
# attack animation lock: while _is_attacking is true, _update_follow skips
# walk/idle animation changes so movement doesn't stomp the attack visual.
#
# render order:
# - projectile attacks parent under the "projectiles" group (Y-sorted
#   Projectiles container) so they depth-sort with characters.
# - vine attacks parent under the "groundeffects" group (Y-sorted
#   GroundEffects container) so they root at the target's feet, under bodies.
#
# DEFERRED SPAWN TIMING (IMPORTANT):
# _parent_to_group() deliberately uses add_child.call_deferred() rather than
# add_child() directly, to avoid mutating the tree mid-physics-frame. that
# means the spawned node's _ready() — and therefore any @onready vars on it,
# like a sprite reference — does NOT run until later in the same frame's
# deferred-call flush. calling a method like fire()/shoot_vector() on that
# node SYNCHRONOUSLY right after spawning it will hit those @onready vars
# before they're assigned (still null), crashing with "Invalid access to
# property or key '...' on a base object of type 'Nil'". both _fire_vine()
# and _fire_projectile() defer their trigger call for exactly this reason —
# deferred calls run in the order they were queued, so the deferred add_child
# (which triggers _ready()) always completes before the deferred fire/shoot
# call runs, even though both were queued within the same physics frame.
extends CharacterBody2D
class_name Pet

# Whether a wall stands between this and what it would hit (0.69.1,
# src/shared/targets.gd).
const Targets := preload("res://src/shared/targets.gd")


# =============================================================================
# ATTACK TYPE
# =============================================================================

enum AttackType { PROJECTILE, VINE }


# =============================================================================
# EXPORTED SETTINGS — PER-PET TUNING
# =============================================================================

@export var attack_type: AttackType = AttackType.PROJECTILE
@export var projectile_scene: PackedScene = null
@export var projectile_damage: int = 5

# Degrees per second a fired projectile may turn to keep following its target.
# 0 makes pets fire straight again, which is what they did before this existed.
#
# 180 IS A TURNING CIRCLE, NOT A GUARANTEE. Turn radius is speed / rate, so a
# 300 px/s orb at 180 deg/s sweeps a circle about 95px across. It tracks a
# walking enemy without visibly curving, arcs noticeably after one that runs,
# and cleanly misses one that is already beside it — and then keeps going,
# because Homing latches off once the shot is past. Raise it toward 360 to make
# pets close to unmissable; drop it to 90 for a shot that only nudges.
#
# Only the PROJECTILE attack type uses this. A vine spawns on top of its target
# and has nothing to steer.
@export var homing_turn_rate: float = 180.0

# How far a pet will look for a target, measured from ITSELF.
#
# 280 matches the longest-ranged enemy in the game (electricsprite.gd), and it
# is set here rather than per-scene because no pet scene overrides it — one
# number, one place.
#
# WHY IT HAS TO EXCEED THE ENEMY'S, not merely equal it: this is measured from
# the pet, and a pet trails the player by follow_distance (60). An enemy that
# opens fire from 260 away from the PLAYER is 320 away from a pet sitting
# behind them, so a pet matched at 280 would sit and watch its owner get shot.
# The gap between 280 and the enemies' 200-280 spread is what buys back that
# trailing distance.
@export var aggro_range: float = 280.0
@export var attack_cooldown: float = 2.0
@export var move_speed: float = 100.0
@export var follow_distance: float = 60.0

# Below this closing speed the pet is settling, not walking, and should idle.
# In px/s, deliberately well under any real follow speed: the point is to catch
# the last fraction of a pixel as a pet comes to rest, not to be a second
# movement threshold.
const WALK_ANIMATION_SPEED := 5.0
@export var teleport_distance: float = 600.0
@export var scale_factor: float = 0.5

# Name prefix of the per-direction Marker2D children that say where a
# projectile leaves this pet. The four suffixes are always top, bottom, left
# and right — so "projectile" finds projectiletop, projectilebottom,
# projectileleft and projectileright.
#
# "projectile" IS THE PROJECT'S ONE SPELLING, and it was not always. The
# sprites named their markers orbspawn*, the sniper arrowspawn*, and only the
# slimes projectile* — three vocabularies for one idea, so every new scene was
# a guess. A guess here fails SILENTLY: the lookup is exact and a miss just
# falls back to the centre offset. They are all projectile* now, in the enemy
# scenes as well as the pets.
#
# Left EMPTY (the default) a pet keeps the offset behaviour: the shot spawns
# MUZZLE_OFFSET pixels from the pet's centre, straight toward the target. That
# is correct for a pet with no muzzle — petmage spawns a vine at the player
# rather than firing and has no markers at all. It is a BUG for a pet that does
# have them: three of them carried four correctly-placed markers that nothing
# read, because this was blank.
@export var muzzle_marker_prefix: String = ""

# NEW: which frame of the attack animation actually releases the shot, the
# same idea as bushsniper.gd's ARROW_RELEASE_FRAME. the projectile used to
# spawn BEFORE the animation had played a single frame, so the pet fired and
# then wound up.
#
# -1 means "fire immediately", which is the old behaviour — a pet whose
# release frame hasn't been picked yet keeps working exactly as it did.
# set it to the frame where the art visibly throws/looses/casts.
@export var release_frame: int = -1


# =============================================================================
# STATE
# =============================================================================

# Who this pet belongs to. Set by PetController.attach(), the single place a pet
# enters the world, and set BEFORE add_child() so it is already in place when
# _ready() resolves the player.
#
# WHY THIS EXISTS AT ALL: _resolve_player() used to take
# get_nodes_in_group("player")[0], i.e. whichever player node happens to sit
# first in the group. With exactly one player that is always the right
# answer. With two it is an arbitrary one — and once this is networked,
# potentially a DIFFERENT one on each client, so your pet could visibly
# follow someone else's character on their screen and yours on yours.
# A pet's owner is a fact, not something to infer from tree order.
var owner_player: Node = null

var player: Node = null
var _attack_ready: bool = true
# The heading this pet is currently drawn at, kept so Facing.from_vec_stable()
# has a previous value to be sticky about. Empty until the first frame it
# animates, which resolves through from_vec_total() like before.
var _facing: String = ""

var _current_target: Node = null
var _is_attacking: bool = false

# NEW: an attack that's mid-animation, waiting for release_frame. the target
# and direction are captured at the START of the swing rather than read again
# at release, so the shot goes where the pet was aiming when it committed.
#
# _pending_target IS EXPECTED TO GO STALE. release_frame deliberately puts
# several frames between committing to an attack and the shot leaving, and an
# enemy can die inside that window — usually to this pet's own previous shot.
# Nothing here holds a reference that keeps it alive, so by release time it can
# be a freed Object. Always read it through _consume_pending_target().
# WHICH ATTACK THE LOCK BELONGS TO.
#
# _release_attack_lock_after() awaits a timer sized to the attack animation and
# then clears _is_attacking. One of those is started per attack, and they run
# CONCURRENTLY — so when a new attack begins before the previous one's timer has
# expired, the OLD timer fires in the middle of the NEW attack and unlocks it.
# _update_follow() then plays walk or idle over the top, the sprite stops
# showing an attack animation, and _on_sprite_frame_changed() can no longer
# reach its release frame.
#
# That is not a race - it is guaranteed whenever the cooldown is shorter than
# the animation, which is every pet in the game. Simulated against the small
# slime's real frame data: attack #2 begins at 2.03s and is stomped at 2.33s on
# frame 2, every single time, and the pet fires exactly ONE shot and then never
# attacks again because _awaiting_release is left true forever.
#
# Tagging each lock with the attack that started it means only the newest one
# can clear the flag. Same fix, same reason, as _consume_pending_target()
# guarding against a stale target: an older operation must not act on newer
# state.
var _attack_generation: int = 0

var _awaiting_release: bool = false
var _pending_target: Node = null
var _pending_dir: Vector2 = Vector2.ZERO


# =============================================================================
# NODE REFERENCES
# =============================================================================

@onready var attack_timer: Timer = _make_attack_timer()


# =============================================================================
# LIFECYCLE
# =============================================================================

func _ready() -> void:
	add_to_group("pets")
	scale = Vector2(scale_factor, scale_factor)
	_resolve_player()

	if has_node("animatedsprite2d"):
		var sprite: AnimatedSprite2D = $animatedsprite2d
		if sprite.sprite_frames != null and sprite.sprite_frames.has_animation("idledown"):
			sprite.play("idledown")
		if not sprite.animation_finished.is_connected(_on_sprite_animation_finished):
			sprite.animation_finished.connect(_on_sprite_animation_finished)
		# NEW: drives the release_frame shot — see _on_sprite_frame_changed().
		if not sprite.frame_changed.is_connected(_on_sprite_frame_changed):
			sprite.frame_changed.connect(_on_sprite_frame_changed)


func _make_attack_timer() -> Timer:
	var t := Timer.new()
	t.one_shot = true
	t.wait_time = attack_cooldown
	add_child(t)
	t.timeout.connect(func(): _attack_ready = true)
	return t


func _physics_process(delta: float) -> void:
	# is_instance_valid(), NOT == null. A freed node is not null - it is a
	# dangling reference, and touching one throws. _resolve_player() below
	# already knew this and said so in its own comment; this guard, twenty
	# lines above it, did not. The player is freed on death and on every scene
	# change, so a stale reference here reached _update_follow() and touched a
	# freed instance every physics tick.
	if not is_instance_valid(player):
		_resolve_player()
		return

	_update_follow(delta)

	# ITS OWNER DOWN IN A FORGE PARTY (0.186.0, Player.down_in_run): it
	# follows and fights nothing - a fallen player's blows land nowhere.
	_current_target = null if player.get("down_in_run") == true else _find_nearest_enemy()

	# NOT WHILE A SHOT IS STILL ON ITS WAY OUT. _play_attack() force-restarts
	# the animation from frame 0 every time, so a second attack starting before
	# the first has reached its release_frame throws the pending shot away and
	# begins a new wind-up that will be thrown away in its turn.
	#
	# THIS IS WHAT "THE PET DOES NOT ATTACK" LOOKED LIKE. The small poison
	# slime's attack animation runs 4.60s and releases on frame 14, at 2.80s,
	# against a 2.0s attack_cooldown — so it re-fired 0.8s before the shot
	# would have left, every time, forever. It wound up constantly and threw
	# nothing. The animation never finished either, so the failsafe in
	# _on_sprite_animation_finished() never got a turn.
	#
	# _get_scaled_cooldown() below now refuses to return a cooldown shorter
	# than the release, which fixes the pacing properly. This guard is the belt
	# to those braces and costs one bool.
	# A PENDING SHOT CAN NEVER OUTLIVE ITS ANIMATION.
	#
	# _awaiting_release is cleared in exactly two places, and both require the
	# sprite to still be playing an attack animation. Anything that switches the
	# animation away mid-attack therefore strands the flag set, and the guard
	# below then blocks this pet from ever attacking again - a permanent, silent
	# death from a transient event.
	#
	# The generation-tagged lock removes the cause that was actually happening
	# (see _attack_generation). This makes the whole class of it impossible: if
	# the flag is set and the animation is not an attack, the shot was earned
	# and is fired rather than lost. It did not trigger once in simulation after
	# the lock was fixed, which is the point - it is here so a future path that
	# changes the animation cannot brick the pet.
	if _awaiting_release and not _attack_anim_playing():
		_awaiting_release = false
		_release_shot(_consume_pending_target(), _pending_dir)

	if _current_target != null and _attack_ready and not _awaiting_release:
		_fire_at(_current_target)


func _attack_anim_playing() -> bool:
	if not has_node("animatedsprite2d"):
		return false
	return ($animatedsprite2d as AnimatedSprite2D).animation.begins_with("attack")


# =============================================================================
# PLAYER RESOLUTION
# =============================================================================

func _resolve_player() -> void:
	# CHANGED: prefer the explicit owner. see owner_player's comment for why
	# the group lookup below is not good enough on its own.
	#
	# is_instance_valid() rather than != null: a freed node is NOT null, it's
	# a dangling reference, and touching one throws "Attempt to call function
	# on a previously freed instance". this matters here because the player
	# gets freed on death and on every scene change.
	if is_instance_valid(owner_player):
		player = owner_player
		return

	# fallback for a pet nobody claimed — correct while there is exactly one
	# player, arbitrary the moment there is more than one.
	var players: Array = get_tree().get_nodes_in_group("player")
	if players.size() > 0:
		player = players[0]


# =============================================================================
# FOLLOW MOVEMENT
# =============================================================================

func _update_follow(delta: float) -> void:
	var to_player: Vector2 = player.global_position - global_position
	var dist: float = to_player.length()

	if dist > teleport_distance:
		global_position = player.global_position - to_player.normalized() * follow_distance
		# NEW: same discontinuity as teleporter.gd — this is a teleport, not
		# movement, so the renderer must not blend across the gap. Without
		# this the pet visibly streaks the whole way when it catches up.
		# See teleporter.gd's comment for the full explanation.
		reset_physics_interpolation()
		velocity = Vector2.ZERO
		move_and_slide()
		return

	# CLOSE THE GAP, NEVER OVERSHOOT IT — and this is the whole fix for a pet
	# that shook whenever its owner walked.
	#
	# THE OLD RULE WAS BINARY: past follow_distance run at move_speed, inside it
	# stop dead. A pet is FASTER than a player (100 against 90), so it always
	# reached the leash and stopped — then the player's next step reopened the
	# gap by 1.5px and it ran again for one tick. Move, stop, move, stop, sixty
	# times a second.
	#
	# The position wobble was the smaller half. The visible damage was to the
	# ANIMATION: walk and idle alternated every tick, and _play_directional()
	# plays a clip whenever the name changes, so both restarted from frame 0
	# forever. The pet was not animating at all - it was flickering between two
	# first frames. That is what "jittery when the player moves" was.
	#
	# gap / delta IS THE SPEED THAT ARRIVES EXACTLY ON THE LEASH THIS TICK, so
	# capping move_speed with it removes overshoot by construction rather than
	# by a tolerance somebody has to tune. It also self-corrects: trailing a
	# player at 90, the pet settles a hair past follow_distance where
	# gap / delta == 90, and simply matches their speed. No threshold is
	# crossed, so nothing oscillates.
	var gap: float = dist - follow_distance
	if gap > 0.0 and dist > 0.0:
		var closing: float = move_speed
		if delta > 0.0:
			closing = minf(move_speed, gap / delta)
		velocity = to_player.normalized() * closing
	else:
		velocity = Vector2.ZERO

	# DECIDED ON SPEED, NOT ON DISTANCE. A distance test is the threshold this
	# function just stopped using; asking "am I actually moving" cannot
	# disagree with the velocity set two lines above it.
	if not _is_attacking:
		if velocity.length() > WALK_ANIMATION_SPEED:
			_play_walk(to_player)
		else:
			_play_idle()

	move_and_slide()


# =============================================================================
# TARGETING
# =============================================================================

# How far past aggro_range a target may drift before the pet gives it up.
# 1.15 is a 15% hysteresis band: wide enough that an enemy loitering on the
# edge is not dropped and re-acquired every other frame, narrow enough that one
# genuinely walking away is released promptly. See _find_nearest_enemy().
const TARGET_KEEP_SLACK := 1.15

func _find_nearest_enemy() -> Node:
	# STICKY, AND THAT IS THE OTHER HALF OF "BAD AIM".
	#
	# This runs every physics frame. The old version re-ran a pure nearest-wins
	# search each time, so two enemies within a pixel of the same distance made
	# the pet alternate between them sixty times a second — its facing jittered,
	# and _fire_at() committed to whichever one happened to win the frame the
	# cooldown expired. A pet cannot lock onto anything if it re-decides what it
	# is looking at every tick.
	#
	# So the current target keeps the slot while it is alive and still roughly
	# in range. THE SLACK IS WHY THIS DOES NOT FLICKER AT THE BOUNDARY: without
	# it, an enemy hovering exactly at aggro_range would be dropped and instantly
	# re-acquired, which is the same oscillation one step further out.
	#
	# The cost is that the pet will not abandon its target for a closer one that
	# wanders past. That is a deliberate trade — committing to a kill is what a
	# lock-on IS, and the alternative is the flapping above.
	if is_instance_valid(_current_target) and _current_target is Node2D and can_shoot_at(_current_target) \
			and sees(_current_target):
		var held: float = global_position.distance_to(_current_target.global_position)
		if held <= aggro_range * TARGET_KEEP_SLACK:
			return _current_target

	# NEAREST FIRST, AND ONLY ONE IT CAN SEE (0.69.1). A pet shot whatever was
	# nearest, through walls - into the next crypt room, through a door. The
	# ones in range are put in order and the first with a clear line wins, so
	# a crowd costs a ray or two a tick, not one each.
	#
	# ASKED OF THE PHYSICS SERVER, IN RINGS (0.175.1). This runs every tick the
	# pet holds nothing, and it read every monster in the area: in the Big
	# Field's 16x stress test 8,723, nearly all asleep rooms away (the owner:
	# "healers bullets ate that budget", and the pet's search was the same
	# walk). Now what stands within aggro_range is asked for - the hurt layer's
	# bodies and hurtboxes - nearest ring first, so a crowd fills a ring
	# before the next is asked.
	if not is_inside_tree():
		return null
	var space: PhysicsDirectSpaceState2D = get_world_2d().direct_space_state
	if space == null:
		return null
	for share in SEEK_RING_SHARES:
		var in_range: Array = []
		var seen: Dictionary = {}
		for row in space.intersect_shape(_seek_query(aggro_range * float(share)), SEEK_MOST):
			var thing: Node = row.get("collider") as Node
			var enemy: Node = thing if thing != null and thing.is_in_group(&"enemies") \
				else (thing.get_parent() if thing != null else null)
			if enemy == null or not (enemy is Node2D) or not enemy.is_in_group(&"enemies") \
					or seen.has(enemy.get_instance_id()) or not can_shoot_at(enemy):
				continue
			seen[enemy.get_instance_id()] = true
			var d: float = global_position.distance_to((enemy as Node2D).global_position)
			if d <= aggro_range:
				in_range.append([d, enemy])
		in_range.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
		for pair in in_range:
			if sees(pair[1]):
				return pair[1]
	return null


# The search's rings, as shares of aggro_range, and the most a ring reads.
const SEEK_RING_SHARES := [0.35, 0.7, 1.0]
const SEEK_MOST := 64
# The monsters' layer - their bodies and their hurtboxes.
const HURT_LAYER := 8
var _seek_circle: CircleShape2D = null
var _seek: PhysicsShapeQueryParameters2D = null


func _seek_query(radius: float) -> PhysicsShapeQueryParameters2D:
	if _seek == null:
		_seek_circle = CircleShape2D.new()
		_seek = PhysicsShapeQueryParameters2D.new()
		_seek.shape = _seek_circle
		_seek.collision_mask = HURT_LAYER
		_seek.collide_with_areas = true
		_seek.collide_with_bodies = true
	_seek_circle.radius = maxf(radius, 1.0)
	_seek.transform = Transform2D(0.0, global_position)
	return _seek


func sees(enemy: Node) -> bool:
	"""Whether a wall stands between this pet and `enemy` (Targets): a pet
	shoots only what it could hit."""
	return Targets.can_reach(self, Targets.body_point(self), enemy)


static func can_shoot_at(enemy: Node) -> bool:
	"""NOT A CAGED BOSS, NOT A CORPSE (0.56.0). A pet locked onto a boss still
	behind its gate in the arena - six of them stand within its reach - and
	shot it for the whole fight, every hit refused; or onto a monster playing
	out its death. The same test a touch screen's auto-aim makes."""
	return not enemy.has_method("can_be_aimed_at") or bool(enemy.call("can_be_aimed_at"))


# =============================================================================
# ATTACK
# =============================================================================

func _get_scaled_damage() -> int:
	# CHANGED: was pure level-based scaling. now reads the player's actual
	# attack+magic damage multiplier — the same get_damage_multiplier()
	# every class's own damage routes through (see player.gd) — at a flat
	# 50%. a pet contributes real, growing damage as the player invests in
	# attack/magic, but deliberately less than the player's own hits, so a
	# pet stays a meaningful helper rather than a second character.
	# computed live at fire time (not cached at spawn) so damage stays
	# current as the player's stats keep growing, without needing to
	# re-summon the pet. attack_cooldown (already exported, per-pet) is
	# the lever for making a specific pet variant hit harder/faster than a
	# regular enemy without touching this 50% ratio.
	if player == null or not player.has_method("get_damage_multiplier"):
		return projectile_damage
	return int(projectile_damage * player.get_damage_multiplier() * PET_STAT_SHARE)


# Fraction of the player's stat bonus a pet receives. Damage has always used
# this ratio; attack speed now uses the same one, so "a pet is half as good at
# this as you are" is one rule rather than two numbers that can drift apart.
const PET_STAT_SHARE: float = 0.5

# A pet can never attack faster than this, whatever the player's agility.
# attack_timer drives the attack ANIMATION as well as the shot, so a cooldown
# shorter than the animation would restart it every time and the pet would
# twitch on frame 0 forever instead of ever showing a throw.
#
# THIS FLOOR DESCRIBED THE RIGHT BUG AND WAS THE WRONG SHAPE. A fixed 0.35s
# cannot protect an animation whose release frame lands at 2.80s, and the small
# poison slime's does — so the failure it was written to prevent happened
# anyway, permanently, on a pet shipped in the game. The real floor is not a
# constant at all: it is however long THIS animation takes to reach ITS release
# frame, which _release_delay() measures off the art. This value survives as the
# floor for pets that release immediately (release_frame < 0), where there is no
# animation deadline to derive one from.
const MIN_ATTACK_COOLDOWN: float = 0.35

# Breathing room after the attack animation ENDS, before the next one may start.
#
# EVERY FRAME OF AN ATTACK GETS SHOWN. Without this the next attack begins on
# the exact tick the last frame is completing, and whichever of the two lands
# first that physics frame decides whether the player ever sees it. Measured on
# the small slime's 23-frame attack, the tail was being cut on frame 20 of 22
# on most attacks and frame 22 of 22 on the rest.
#
# 0.05 was enough to take both slimes to zero cut animations in simulation.
# 0.10 is what ships because it costs nothing — the shot count over 20 seconds
# is identical at 0.05 and at 0.20 — and leaves room for a frame-rate dip.
const ATTACK_FOLLOW_THROUGH: float = 0.10


# How long this attack animation takes to reach its release frame, in seconds.
#
# MEASURED OFF THE SPRITEFRAMES, not written down, for the same reason
# _attack_anim_duration() below is: per-frame durations and animation speed are
# both editor-authored and both change without anyone thinking about this file.
# The boss's hazards learned the same lesson — see _measure_impact_delay() in
# bossprojectile.gd, which does this exact sum for the same exact reason.
#
# Returns 0.0 when there is no release to wait for, which makes it a harmless
# floor for the fire-immediately path.
func _release_delay(anim: String) -> float:
	if release_frame < 0 or anim == "" or not has_node("animatedsprite2d"):
		return 0.0
	var sf: SpriteFrames = $animatedsprite2d.sprite_frames
	if sf == null or not sf.has_animation(anim):
		return 0.0
	var fps: float = sf.get_animation_speed(anim)
	if fps <= 0.0:
		return 0.0

	# Summed rather than assumed equal: SpriteFrames allows a per-frame
	# duration and nothing stops an artist using one.
	var upto: int = mini(release_frame, sf.get_frame_count(anim))
	var total: float = 0.0
	for i in range(upto):
		total += sf.get_frame_duration(anim, i)
	# Scaled for the same reason as _attack_anim_duration() above.
	return (total / fps) / _attack_speed_factor()


func _attack_speed_factor() -> float:
	# How much faster than its authored pacing this pet attacks right now.
	#
	# HALF THE BONUS, NOT HALF THE SPEED. The player's multiplier is reduced to
	# its bonus (mult - 1), halved, then re-applied — so at agility 1 a pet runs
	# at exactly its authored attack_cooldown rather than being penalised for the
	# player having no agility yet. Multiplying by a half-multiplier instead
	# would make every pet permanently twice as slow as its own tuning.
	#
	# Read live rather than cached, so a pet keeps up as the player levels
	# without needing to be re-summoned.
	if player == null or not player.has_method("get_attack_speed_multiplier"):
		return 1.0
	var bonus: float = player.get_attack_speed_multiplier() - 1.0
	return maxf(0.01, 1.0 + bonus * PET_STAT_SHARE)


func _get_scaled_cooldown(anim: String = "") -> float:
	# Seconds between this pet's attacks, shortened by the player's agility.
	#
	# Read live at fire time, exactly like _get_scaled_damage() above, so a pet
	# keeps up as the player levels without needing to be re-summoned.
	#
	# HALF THE BONUS, NOT HALF THE SPEED. The player's multiplier is reduced to
	# its bonus (mult - 1), halved, then re-applied — so at agility 1 a pet is
	# exactly its authored attack_cooldown rather than being penalised for the
	# player having no agility yet. Dividing the cooldown by a half-multiplier
	# instead would make every pet permanently twice as slow as its own tuning.
	# THE FLOOR IS THE ART'S, NOT A CONSTANT. A cooldown shorter than the time
	# this animation needs to reach its release frame restarts the wind-up
	# before the shot leaves, and the pet never attacks at all. See
	# MIN_ATTACK_COOLDOWN and _release_delay(). This also protects every OTHER
	# pet as the player's agility climbs: the large slime releases at 1.00s and
	# would have hit the same wall the moment a halved cooldown went under it.
	# THE WHOLE ANIMATION, not just the part up to the throw. A cooldown that
	# only clears the release frame lets the next attack restart the sprite
	# partway through the follow-through, so the last frames of the art are
	# never seen — the small slime was losing frames 21 and 22 of 23 on every
	# attack that way.
	#
	# BOTH MEASUREMENTS, because neither covers the other. _attack_anim_duration
	# falls back to 0.4 for a LOOPING attack animation, which would be shorter
	# than the release on any real one and would put back the bug that stopped
	# the small slime attacking at all. _release_delay knows nothing about the
	# frames after the throw. The larger of the two is the only safe floor.
	# THE FLOOR MOVES NOW, WHICH IS THE WHOLE POINT.
	#
	# This floor is the time the art needs, and for most pets it sat ABOVE the
	# agility-shortened cooldown — so agility bought nothing. Measured before
	# this changed: the small slime went from 2.40s at agility 1 to 2.40s at
	# agility 99, completely inert, because its 23-frame attack at 10fps is 2.3s
	# long on its own. The sniper and large slime gained 0.10s over ninety-eight
	# levels. Only the electric and fire sprites saw as much as half a second.
	#
	# The animation is played faster too (see _play_attack), so its duration now
	# shrinks by the same factor the cooldown does — _attack_anim_duration() and
	# _release_delay() both return the scaled time. The floor follows the art
	# down instead of pinning every pet to the art's authored length.
	var anim_seconds: float = maxf(_attack_anim_duration(anim), _release_delay(anim))
	var floor_seconds: float = maxf(MIN_ATTACK_COOLDOWN, anim_seconds + ATTACK_FOLLOW_THROUGH)
	return maxf(floor_seconds, attack_cooldown / _attack_speed_factor())


func _fire_at(target: Node) -> void:
	if projectile_scene == null:
		push_warning("Pet: projectile_scene not assigned")
		return

	var dir: Vector2 = (target.global_position - global_position).normalized()

	# Claimed before anything else, so the lock started at the bottom of this
	# function can tell whether it is still the current attack when it expires.
	_attack_generation += 1
	var generation: int = _attack_generation

	# CHANGED: the animation now starts FIRST. the shot used to be spawned
	# above this line, before _play_attack() had run a single frame — the pet
	# fired and then wound up.
	_is_attacking = true
	var anim: String = _play_attack(dir)

	_attack_ready = false
	# The animation it actually played decides the floor — see _release_delay().
	attack_timer.wait_time = _get_scaled_cooldown(anim)
	attack_timer.start()

	# with release_frame set, the shot leaves on the frame the art actually
	# throws it on (see _on_sprite_frame_changed). left at -1, or with no
	# attack animation to hang it on, it fires immediately as before.
	if release_frame < 0 or anim == "":
		_release_shot(target, dir)
	else:
		_pending_target = target
		_pending_dir = dir
		_awaiting_release = true

	# CHANGED: was a hardcoded 0.4s. every attack animation in the game is
	# longer than that — a 9-frame attack at 5 fps runs 1.8s — so the lock
	# dropped at roughly 22% and _update_follow immediately stomped the
	# attack with walk/idle. deriving it from the animation's own length
	# means changing an animation's fps in the editor now moves the lock
	# with it, instead of silently desyncing from it.
	#
	# NOTE this costs nothing in mobility: _update_follow() sets velocity and
	# calls move_and_slide() unconditionally. _is_attacking only gates which
	# ANIMATION plays, never whether the pet moves — so a pet holding its
	# attack animation still follows you at full speed.
	# THE ANIMATION FINISHING IS WHAT UNLOCKS, NORMALLY. This timer is sized a
	# follow-through longer than the animation so animation_finished gets there
	# first and _update_follow() cannot play walk or idle over the final frame.
	# It stays as the failsafe for the cases that never emit that signal: a
	# looping attack animation, or none at all.
	_release_attack_lock_after(
		_attack_anim_duration(anim) + ATTACK_FOLLOW_THROUGH, generation)


func _consume_pending_target() -> Node:
	# Reads _pending_target once, downgrading a freed object to null, and
	# clears it so a stale reference can never be read twice.
	#
	# WHY A CALLER-SIDE CHECK, when _release_shot() already calls
	# is_instance_valid() on its argument: GDScript validates a TYPED
	# parameter at the call boundary, before the function body runs. Passing a
	# freed object to `target: Node` raises
	#
	#   Invalid type in function '_release_shot' ... the Object-derived class
	#   of argument 1 (previously freed) is not a subclass of the expected
	#   argument class
	#
	# and the guard inside never gets the chance to execute. A guard in the
	# callee cannot protect the callee's own signature. null, by contrast, is
	# a perfectly legal value for a typed Node parameter — so converting here
	# is what lets the existing check downstream do its job.
	var target: Node = _pending_target if is_instance_valid(_pending_target) else null
	_pending_target = null
	return target


func _release_shot(target: Node, dir: Vector2) -> void:
	# the actual spawn, shared by the fire-immediately and release_frame
	# paths so there's one definition of what an attack does.
	#
	# `target` may legitimately be null here — see _consume_pending_target().
	# That is not a reason to abandon the shot: a PROJECTILE flies along the
	# `dir` captured when the pet committed, so it still fires where it was
	# aiming even though whatever it aimed at is gone. Only a VINE, which
	# spawns AT the target, has nothing left to act on.
	# RE-AIMED HERE, NOT AT COMMIT — and this is half of why pets missed.
	#
	# _fire_at() captured `dir` when the wind-up STARTED, and release_frame can
	# be most of a second later; the small poison slime releases on frame 14 of
	# a 5fps animation, which is 2.80s after it committed. The shot left along a
	# direction that was almost three seconds stale, so a pet reliably hit the
	# patch of ground an enemy had walked away from.
	#
	# Homing could recover from that, but only by spending its entire turning
	# budget undoing a known-wrong start. Fixing the launch angle first means
	# the turn rate is spent on what the enemy does NEXT, which is what it is
	# for. `dir` stays the fallback for a target that died mid-wind-up — see
	# _consume_pending_target().
	var aim: Vector2 = dir
	if is_instance_valid(target) and target is Node2D:
		var fresh: Vector2 = (target.global_position - global_position).normalized()
		if fresh != Vector2.ZERO:
			aim = fresh

	match attack_type:
		AttackType.PROJECTILE:
			_fire_projectile(aim, target)
		AttackType.VINE:
			# vines spawn AT the target, so a target that died during the
			# wind-up has nowhere to put one.
			if is_instance_valid(target):
				_fire_vine(target, dir)


func _attack_anim_duration(anim: String) -> float:
	# how long the attack animation actually runs, in seconds.
	#
	# falls back to the old fixed window when there's nothing to measure: no
	# animation, or a LOOPING one — a loop never ends, so it can't define a
	# lock duration. that looping case is what the previous comment here was
	# worried about, and it's still handled; it just no longer punishes the
	# non-looping animations that every pet actually uses.
	const FALLBACK := 0.4
	if anim == "" or not has_node("animatedsprite2d"):
		return FALLBACK
	var sf: SpriteFrames = $animatedsprite2d.sprite_frames
	if sf == null or not sf.has_animation(anim):
		return FALLBACK
	if sf.get_animation_loop(anim):
		return FALLBACK
	var fps: float = sf.get_animation_speed(anim)
	if fps <= 0.0:
		return FALLBACK
	# Divided by the speed factor because _play_attack() sets speed_scale to it:
	# this reports how long the clip will ACTUALLY take, not how long it was
	# authored to take. Both callers want the real one — the cooldown floor, and
	# the attack lock in _fire_at().
	return (float(sf.get_frame_count(anim)) / fps) / _attack_speed_factor()


func _release_attack_lock_after(seconds: float, generation: int) -> void:
	await get_tree().create_timer(seconds).timeout

	# ONLY THE ATTACK THAT STARTED THIS LOCK MAY CLEAR IT. See
	# _attack_generation for what an older timer did to a newer attack, and why
	# it happened every time rather than occasionally.
	if generation != _attack_generation:
		return

	_is_attacking = false


const MUZZLE_OFFSET := 24.0


func _muzzle_position(dir: Vector2) -> Vector2:
	# Where a projectile is born. A directional Marker2D wins when the pet
	# names one (muzzle_marker_prefix); otherwise fall back to a fixed offset
	# from the pet's centre toward the target, which is what every pet did
	# before markers were read at all.
	#
	# The fallback isn't a failure case — it's correct for a round pet whose
	# shot leaves from the middle. Markers earn their keep when the art is
	# off-centre, like a mouth on one side of the sprite, where a shot from
	# the centre reads as coming out of nowhere.
	if muzzle_marker_prefix != "":
		var marker: Node = _find_muzzle_marker(dir)
		if marker is Node2D:
			return (marker as Node2D).global_position

	return global_position + dir * MUZZLE_OFFSET


# Marker NODES are named top/bottom/left/right. Animations are named
# up/down/left/right. Same four directions, two vocabularies, because one names
# art and the other names nodes - see _find_muzzle_marker() for why neither is
# changing. This is the only place the two are mapped onto each other.
const MARKER_SUFFIX := {
	Facing.UP:    "top",
	Facing.DOWN:  "bottom",
	Facing.LEFT:  "left",
	Facing.RIGHT: "right",
}


func _find_muzzle_marker(dir: Vector2) -> Node:
	# MARKERS ARE projectiletop / projectilebottom / projectileleft /
	# projectileright. One spelling, every scene, no fallbacks — a lenient
	# lookup would only hide a typo, and the prefix is what varies, not the
	# four suffixes.
	# about and a lenient lookup would only hide a typo.
	#
	# NOT to be confused with the ANIMATION suffixes, which are up/down/left/
	# right (walkup, idledown). Those are a separate naming scheme baked into
	# every SpriteFrames in the game and are not changing — see
	# _play_directional(). Same four directions, two different vocabularies,
	# because one names art and the other names nodes.
	# Facing decides the AXIS; MARKER_SUFFIX translates its word into this
	# vocabulary. The decision is shared, the spelling is not - which is the
	# honest shape of "same four directions, two different names for them".
	return get_node_or_null(
		muzzle_marker_prefix + MARKER_SUFFIX[Facing.from_vec_total(dir)])


func _fire_projectile(dir: Vector2, target: Node = null) -> void:
	# flying projectile → parent to the "projectiles" group (Y-sorted), spawn
	# at this pet's muzzle for the direction it's facing, then aim.
	var projectile: Node = projectile_scene.instantiate()
	_parent_to_group(projectile, "projectiles")

	projectile.set_deferred("global_position", _muzzle_position(dir))

	if "damage" in projectile:
		projectile.damage = _get_scaled_damage()

	# HANDED THE TARGET, NOT A PREDICTED POINT. The projectile steers toward
	# wherever the enemy IS each frame, so it stays correct however the enemy
	# moves — a lead computed here would only be right if the enemy kept doing
	# exactly what it was doing at the instant of the shot.
	#
	# has_method() rather than an assumption: petvine has no home_on(), and
	# neither will anything else a pet scene is later pointed at. A projectile
	# that does not know about homing simply flies straight, which is the old
	# behaviour rather than an error.
	if projectile.has_method("home_on"):
		var follow: Node2D = target as Node2D if is_instance_valid(target) else null
		projectile.home_on(follow, homing_turn_rate)

	# NEW: deferred for the same reason as _fire_vine's fire() call below —
	# see the DEFERRED SPAWN TIMING note at the top of this file. this
	# wasn't crashing visibly (unlike petvine.gd's fire()), but it's the
	# identical latent timing bug: if any projectile's shoot_vector() ever
	# touches an @onready sprite reference, it'll hit the same null crash
	# the moment that code path changes. deferring here costs nothing and
	# closes the gap for all projectile types at once, not just the ones
	# lucky enough not to have tripped it yet.
	if projectile.has_method("shoot_vector"):
		projectile.call_deferred("shoot_vector", dir)

	# LAST IN THE QUEUE ON PURPOSE. Deferred calls flush in the order they were
	# queued, so by the time this runs the projectile is in the tree, at its
	# muzzle position, and pointed the right way — and rotation is part of the
	# transform being interpolated, so resetting before shoot_vector() would
	# leave the projectile spinning into its heading over one frame.
	#
	# Without it the shot is drawn once at the world origin and streaks to the
	# muzzle, through whatever walls are in between. See
	# BaseEnemy.spawn_projectile_node() for the full explanation.
	projectile.call_deferred("reset_physics_interpolation")


func _fire_vine(target: Node, dir: Vector2) -> void:
	# ground-rooted vine → parent to the "groundeffects" group (Y-sorted),
	# spawn AT THE TARGET's position so it roots at their feet.
	var vine: Node = projectile_scene.instantiate()
	_parent_to_group(vine, "groundeffects")
	vine.set_deferred("global_position", target.global_position)
	if "damage" in vine:
		vine.damage = _get_scaled_damage()

	# NEW: fire() must be deferred — _parent_to_group's add_child is itself
	# deferred, so vine._ready() (and its @onready sprite assignment) hasn't
	# run yet at this point in the same physics frame. calling fire()
	# synchronously here is exactly what produced "Invalid access to
	# property or key 'sprite_frames' on a base object of type 'Nil'" —
	# petvine.gd's fire() touches sprite.sprite_frames immediately, and
	# sprite was still unassigned. deferring queues fire() to run right
	# after the deferred add_child completes _ready(), in the same
	# end-of-frame flush, in queue order — so sprite is guaranteed set.
	if vine.has_method("fire"):
		vine.call_deferred("fire", _dir_to_cardinal(dir))

	# Queued last, after fire(), for the same reason as _fire_projectile above.
	vine.call_deferred("reset_physics_interpolation")


func _parent_to_group(node: Node, group_name: String) -> void:
	# parent under the named group container (a Y-sorted node inside
	# YSortWorld) if one exists, matching how enemy attacks parent so
	# depth-sorting stays consistent. falls back to the scene root.
	# uses call_deferred so we don't mutate the tree mid-physics-frame.
	var container: Node = get_tree().get_first_node_in_group(group_name)
	if container == null:
		container = get_tree().current_scene
	container.add_child.call_deferred(node)


func _dir_to_cardinal(dir: Vector2) -> String:
	return Facing.from_vec_total(dir)


# =============================================================================
# ANIMATION HELPERS
# =============================================================================

func _play_walk(dir: Vector2) -> void:
	# Back to authored speed. speed_scale belongs to the sprite, not to the clip,
	# so an attack that sped it up leaves it sped up — a pet would walk and idle
	# at attack pace for the rest of its life.
	_reset_anim_speed()
	_play_directional("walk", dir)


func _play_attack(dir: Vector2) -> String:
	# CHANGED: returns the animation it played so the caller can measure its
	# length. force_restart is true because an attack must replay from frame
	# 0 every time — see _play_directional().
	#
	# THE ANIMATION HAS TO KEEP UP WITH THE COOLDOWN. Shortening the gap between
	# attacks without shortening the attack itself only means the next one
	# interrupts the last — which is the failure _get_scaled_cooldown()'s floor
	# exists to prevent, and the reason that floor made agility inert for pets.
	# The player's own warrior has scaled its swing from the start
	# (attack_animation_speed); pets never touched speed_scale at all, so their
	# art always played at its authored rate however fast they were meant to go.
	var anim: String = _play_directional("attack", dir, true)
	if anim != "" and has_node("animatedsprite2d"):
		($animatedsprite2d as AnimatedSprite2D).speed_scale = _attack_speed_factor()
	return anim


func _play_idle() -> void:
	_reset_anim_speed()
	if has_node("animatedsprite2d"):
		var sprite: AnimatedSprite2D = $animatedsprite2d
		if sprite.sprite_frames != null and sprite.sprite_frames.has_animation("idledown"):
			if sprite.animation != "idledown":
				sprite.play("idledown")


func _reset_anim_speed() -> void:
	if has_node("animatedsprite2d"):
		($animatedsprite2d as AnimatedSprite2D).speed_scale = 1.0


func _play_directional(prefix: String, dir: Vector2, force_restart: bool = false) -> String:
	# CHANGED: now returns the animation name it settled on ("" if there
	# wasn't one), so _fire_at() can measure the attack's real duration.
	if not has_node("animatedsprite2d"):
		return ""
	var sprite: AnimatedSprite2D = $animatedsprite2d
	if sprite.sprite_frames == null:
		return ""
	# from_vec_stable(), NOT from_vec_total(), and pets were the last thing in
	# the game still using the raw one.
	#
	# from_vec() picks the dominant axis on a knife-edge. A pet trails directly
	# behind its owner, so the vector handed in here points exactly along the
	# direction of travel - and walking diagonally parks it on that boundary. It
	# flipped thirteen times a second in simulation, and because the branch
	# below plays a clip whenever the NAME changes, both clips restarted from
	# frame 0 forever. The pet never animated; it alternated between two first
	# frames.
	#
	# baseenemy.gd has called from_vec_stable() for this exact reason since
	# before pets existed - its own comment says "the walk animation strobes".
	# Enemies were fixed and pets were not, which is why this looked like a pet
	# problem rather than a shared one.
	#
	# _facing is remembered across calls because hysteresis needs somewhere to
	# hold "what I was doing" - that is the whole mechanism.
	_facing = Facing.from_vec_stable(dir, _facing)
	var anim: String = prefix + _facing
	if not sprite.sprite_frames.has_animation(anim):
		return ""

	# NEW: force_restart exists for attacks. the `animation != anim` check
	# alone meant a SECOND attack in the same direction never called play()
	# again — the non-looping animation stayed parked on its final frame and
	# that shot had no visible wind-up at all. walk/idle still use the cheap
	# check, since restarting a loop every frame would freeze it on frame 0.
	if force_restart:
		sprite.play(anim)
		sprite.set_frame_and_progress(0, 0.0)
	elif sprite.animation != anim:
		sprite.play(anim)

	return anim


# =============================================================================
# ATTACK ANIMATION LOCK
# =============================================================================

func _on_sprite_frame_changed() -> void:
	# NEW: releases the shot on release_frame, mirroring bushsniper.gd's
	# _on_frame_changed(). uses >= rather than == so a frame skipped by a
	# dropped physics frame doesn't swallow the attack entirely.
	if not _awaiting_release:
		return
	if not has_node("animatedsprite2d"):
		return
	var sprite: AnimatedSprite2D = $animatedsprite2d
	if not sprite.animation.begins_with("attack"):
		return
	if sprite.frame < release_frame:
		return

	_awaiting_release = false
	_release_shot(_consume_pending_target(), _pending_dir)


func _on_sprite_animation_finished() -> void:
	if not has_node("animatedsprite2d"):
		return
	var sprite: AnimatedSprite2D = $animatedsprite2d
	if not sprite.animation.begins_with("attack"):
		return

	# NEW: failsafe. if release_frame was set past the last frame of the
	# animation, the frame callback never fires and the shot would be
	# silently swallowed — the pet would play a full attack and do nothing.
	# fire it here rather than lose it.
	if _awaiting_release:
		_awaiting_release = false
		_release_shot(_consume_pending_target(), _pending_dir)

	_is_attacking = false
