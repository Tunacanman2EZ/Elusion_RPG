extends Node2D
# axebarrier.gd - THE AXE BARRIER (0.179.0): the warrior's right-click with the
# Double Axe in hand. The owner: "lets add warriors right click attack i want
# 5 mythic axes to spawn around character and spin in a circle around the
# character like a barrior", "right click only works when the axe is
# equipped", and "add some lightning effects so the weapon looks more
# attractable make sure to measure ms and optimize".
#
# FIVE AXES round the warrior (AXES, RADIUS), a whole turn every TURN_SECONDS,
# each spinning on itself as the thrown axe does (its own picture,
# art/maincharacter/axe.png, through spinningaxe.tscn's frames). Lightning runs
# from each axe to the next (_draw(), BOLT_POINTS a bolt, its zigzag drawn
# again every BOLT_EVERY), and a spark jumps where it cuts.
#
# WHAT IT CUTS: every monster round the warrior within RADIUS + AXE_REACH,
# as an axe sweeps past it (within SWEEP of its angle): CUT_SHARE of a swing
# (warrior.gd _calculate_melee_damage()), and the axe's bleed (bleed.gd). An
# axe cuts a monster once a pass (ONE CUT A CROSSING, below) - so a
# monster in the ring takes AXES x CUT_SHARE swings a turn, 1.25 a second,
# under what the thrown axe already deals spinning (the server's books for the
# Double Axe, gamedata.py combat_bounds(), allow both; the warrior throws or
# raises the barrier, never both - warrior.gd). Not through a wall
# (Targets.can_reach()).
#
# CHEAP (the owner: "make sure to measure ms and optimize"): the physics asked
# once every CHECK_SECONDS what is in the whole ring (one shape query - not an
# Area2D, which the physics would keep up to date every tick, and not one per
# axe); the five pictures turned by the frame; the bolts one node, drawn in a
# few lines. Measured (zz/barrierbench.gd, the Testing Ground, 3,000 slimes
# and 200 poison slimes): a check of 85 monsters 0.04 ms.
#
# IT COSTS MANA: MANA_SHARE of the warrior's mana a second; at none it drops
# (the warrior's lower_barrier()).
#
# THE ROLL, as the thrown axe's (spinningaxe.gd, 0.18.0) - the owner: "1% and
# 10% still apply to that attack". warrior.gd rolls both each time it is
# raised, apart:
#   WIDE (1 in 10)     the ring SpinningAxe.WIDE_REACH times as far out
#                      (radius()): more is cut, nothing harder.
#   BLOODY (1 in 100)  blood flung off the ring (_blood) and spattered round
#                      it (_spatter), the lightning and the whirlwinds run
#                      red, and it turns BLOODY_TURN as long: twice as fast,
#                      so it cuts twice as often (0.180.0, below). Each axe
#                      spins on itself twice as fast too, and a faint red
#                      gleam lies behind it (_draw(): the owner, "adding a
#                      faint red gleam ... will make the double-speed
#                      rotation feel even faster") - the blade stays white,
#                      so its reach still reads. Not flecks trailing behind:
#                      the warrior has no trails.
#
# EACH AXE ITS WHIRLWIND (0.180.0). The owner, with a picture of a bloody
# thrown axe: "each axe on right click for warrior needs this circle around
# the axes and speed up the spin around the character for when 1% happens",
# and "all of them get white and [then] red on 1%". Round each axe the thrown
# axe's wind at the top of its spin (spinningaxe.gd _draw()): two rings of
# WHIRL_ARCS streaks, the outer WHIRL_RADIUS (the thrown axe's own reach),
# the inner WHIRL_INNER of it turning half again as fast - white, red on a
# bloody one. Drawn by the bolts' node in the same pass (_draw_whirls()),
# each ring's streaks made once (whirl_shape()) and turned into place: two
# calls a ring, no node more - 0.009 ms a frame in the container, where one
# arc a streak was 0.068 (zz/whirlbench.gd). The bloody turn, BLOODY_TURN
# of TURN_SECONDS (turn_seconds()), is 2.5 swings a second on one monster,
# under a third of the Double Axe's server bound. And an axe now cuts what
# it has come past since the last check (_crossing()), so no turn is too
# fast to skip a monster between two checks.
#
# ONE CUT A CROSSING (the same 0.180.0). The owner: "verify that sweeping
# between the axe's previous and current angle still respects per-monster hit
# cooldowns so a single monster sitting near the edge of the orbit doesn't get
# double-counted across consecutive swept segments". A cooldown in time
# (0.179.0's CUT_GAP, 0.8 of the time between two axes) could not be right at
# both speeds: the checks fall every fifth physics tick at 80 (0.0625 s), so
# on the bloody turn the 0.08 s gap often outlasted one check and held a
# pass back - 528 of 2,724 crossings missed in the suite's sim, one in five. (It never cut
# twice on the plain ring; the sim matched every cut.) Now each crossing - an
# axe over a monster's angle - has a number: where the turn stands, unwrapped
# (`_spun`), as that axe is over it. A monster keeps, for each axe, the
# crossing that axe last cut it on (`_last_cut`), and that axe cuts it again
# only on a crossing LAP_APART later (half a turn): once a crossing, at any
# speed and any frame rate. Per axe, not per monster: a first version kept
# one number a monster, and a monster moving with the turn made the same
# axe's crossing creep on past it - with the rolls forced in the Testing
# Ground that was three times the cuts (zz/barrierbench.gd). One axe once a
# lap holds a moving monster too: at most AXES cuts a lap however it runs.
#
# A PICTURE FOR EVERYONE ELSE (`cosmetic`, remoteattacks.gd "ring"): the same
# axes and lightning, cutting nothing, costing nothing, gone HOLD_SECONDS
# after the last word that it is up (the warrior says so every RESEND).
#
# No class_name: preload it by path.

const PATH := "res://src/projectiles/axebarrier.gd"
const NODE_NAME := "axebarrier"
const AXE_SCENE := "res://scene/projectiles/spinningaxe.tscn"
const Targets := preload("res://src/shared/targets.gd")
const RangeRing := preload("res://src/shared/rangering.gd")
const AXES := 5
const RADIUS := 46.0
const TURN_SECONDS := 1.0
# How near an axe's sweep a monster must be, as an angle from the middle.
const SWEEP := 0.32
const AXE_REACH := 14.0
const CUT_SHARE := 0.25
# ONE CUT A CROSSING: one axe's crossings on one monster are a whole turn
# apart; the same one, seen at two checks, is the same number. Half way.
const LAP_APART := TAU * 0.5
const CHECK_SECONDS := 0.05
# Shapes a query brings back at the most: hurtboxes and bodies both count.
const QUERY_MOST := 256
const MANA_SHARE := 0.05
const BOLT_POINTS := 6
const BOLT_EVERY := 0.06
const BOLT_SWAY := 5.0
const SPARK_SECONDS := 0.12
const SPARKS_MOST := 12
const BOLT_CORE := Color(0.92, 0.98, 1.0, 1.0)
const BOLT_GLOW := Color(0.35, 0.7, 1.0, 0.45)
# Each bolt two strands (the second thinner), and a short branch off it.
const STRANDS := 2
const BRANCH := 9.0
const HOLD_SECONDS := 4.0
const RESEND := 2.0
# The ring's middle, from the warrior's origin (the body, not the feet).
const MIDDLE := Vector2(0, -4)
# A bloody barrier's lightning.
const BLOOD_CORE := Color(1.0, 0.82, 0.82, 1.0)
const BLOOD_GLOW := Color(0.85, 0.06, 0.1, 0.5)
# EACH AXE ITS WHIRLWIND - see the header.
const BLOODY_TURN := 0.5
const WHIRL_RADIUS := SpinningAxe.HIT_RADIUS
const WHIRL_INNER := 0.62
const WHIRL_ARCS := 4
# Straight pieces a streak is drawn in.
const WHIRL_STEPS := 6
# The thrown axe's at the top of its spin: its turn a second, the streaks'
# length (radians) and their brightness.
const WHIRL_TURN := TAU * 2.4
const WHIRL_LENGTH := 1.1
const WHIRL_ALPHA := 0.6
const WHIRL_WHITE := Color(0.92, 0.95, 1.0)
const WHIRL_RED := Color(0.85, 0.1, 0.12)
# A bloody axe's gleam, behind it: a wide faint red and a smaller, brighter.
const GLEAM_RADIUS := 10.0
const GLEAM := Color(0.95, 0.08, 0.1, 0.2)
const GLEAM_CORE := Color(1.0, 0.3, 0.3, 0.28)

static var _frames: SpriteFrames = null
# EACH AXE ITS WHIRLWIND: each ring's streaks, made once (whirl_shape()).
static var _whirl_shapes: Array = []
# A monster no axe has cut yet (ONE CUT A CROSSING): -INF for each axe.
static var _none_cut: PackedFloat64Array = _no_cuts()

var caster: Node = null
var cosmetic: bool = false
# THE ROLL: set before add_child(), as the thrown axe's are.
var wide: bool = false
var bloody: bool = false
var _blood: CPUParticles2D = null
var _spatter: CPUParticles2D = null
# Cuts open wounds (bleed.gd). The suite turns it off to count the cuts alone.
var wounds: bool = true
# Seconds left of a picture's word (cosmetic); a warrior's own never runs out.
var hold_left: float = HOLD_SECONDS
var turn: float = 0.0
var cuts: int = 0
var _axes: Array[AnimatedSprite2D] = []
var _bolts: Node2D = null
var _query: PhysicsShapeQueryParameters2D = null
var _check_left: float = 0.0
var _mana_owed: float = 0.0
var _bolt_left: float = 0.0
# BOLT_POINTS - 2 sideways offsets a strand, STRANDS strands a bolt, AXES bolts.
var _sway := PackedFloat32Array()
# Each bolt's branch: where along it (a point), its turn, and the flicker.
var _branch := PackedFloat32Array()
var _flicker: float = 1.0
# [local position, age]
var _sparks: Array = []
# instance id (or a slime's pass key) -> for each axe, the crossing (in
# `_spun`) it last cut it on, -INF for none (ONE CUT A CROSSING)
var _last_cut: Dictionary = {}
# The turn at the last check (-1 before the first): what the axes have swept
# since (_crossing()).
var _turn_checked: float = -1.0
# The turn unwrapped, as it stood at the last check: crossings are counted on it.
var _spun: float = 0.0
# The whirlwinds' own turn.
var swirl: float = 0.0


static func axe_frames() -> SpriteFrames:
	"""The thrown axe's own frames, read once from its scene without making it."""
	if _frames != null:
		return _frames
	var scene: PackedScene = load(AXE_SCENE) as PackedScene
	if scene == null:
		return null
	var state: SceneState = scene.get_state()
	for n in state.get_node_count():
		for p in state.get_node_property_count(n):
			if state.get_node_property_name(n, p) == &"sprite_frames":
				_frames = state.get_node_property_value(n, p) as SpriteFrames
				return _frames
	return null


func _ready() -> void:
	name = NODE_NAME
	position = MIDDLE
	_sway.resize(AXES * STRANDS * (BOLT_POINTS - 2))
	_branch.resize(AXES * 2)
	_new_bolts()
	_bolts = Node2D.new()
	_bolts.name = "bolts"
	_bolts.z_index = 1
	_bolts.material = RangeRing.unshaded()
	_bolts.draw.connect(_draw_bolts)
	add_child(_bolts)
	var frames: SpriteFrames = axe_frames()
	for k in AXES:
		var axe := AnimatedSprite2D.new()
		axe.sprite_frames = frames
		axe.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		if frames != null and frames.has_animation(&"spin"):
			axe.play(&"spin")
			axe.frame = k % maxi(1, frames.get_frame_count(&"spin"))
		# Spinning on itself as fast as the ring turns: twice, bloody.
		axe.speed_scale = TURN_SECONDS / turn_seconds()
		add_child(axe)
		_axes.append(axe)
	if not cosmetic:
		# The monsters' hurtboxes (layer 8, as the thrown axe looks for them)
		# and bodies, in the whole ring.
		_query = PhysicsShapeQueryParameters2D.new()
		var circle := CircleShape2D.new()
		circle.radius = radius() + AXE_REACH
		_query.shape = circle
		_query.collision_mask = 8
		_query.collide_with_areas = true
		_query.collide_with_bodies = true
	if bloody:
		_build_blood()
		# The gleam is drawn by this node, under its axes; the dark does not
		# eat it.
		material = RangeRing.unshaded()
	_place_axes()


func turn_seconds() -> float:
	"""How long a whole turn takes: BLOODY_TURN as long on a bloody roll."""
	return TURN_SECONDS * (BLOODY_TURN if bloody else 1.0)


func radius() -> float:
	"""How far out the axes go: further on a wide roll (THE ROLL)."""
	return RADIUS * (SpinningAxe.WIDE_REACH if wide else 1.0)


func axe_points() -> PackedVector2Array:
	"""Where each axe is, round the middle (local)."""
	var out := PackedVector2Array()
	var r: float = radius()
	for k in AXES:
		var a: float = turn + TAU * float(k) / float(AXES)
		out.append(Vector2(cos(a), sin(a)) * r)
	return out


func _build_blood() -> void:
	"""BLOODY: drops flung off the whole ring, round with it and down to the
	ground, and spatter left round it - the thrown axe's own (spinningaxe.gd
	_build_blood()), on the ring instead of one axe."""
	_blood = CPUParticles2D.new()
	_blood.name = "blood"
	_blood.amount = 48
	_blood.lifetime = 0.7
	_blood.local_coords = false
	_blood.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE_SURFACE
	_blood.emission_sphere_radius = radius()
	_blood.direction = Vector2(0, -1)
	_blood.spread = 180.0
	_blood.initial_velocity_min = 45.0
	_blood.initial_velocity_max = 110.0
	_blood.tangential_accel_min = 60.0
	_blood.tangential_accel_max = 140.0
	_blood.damping_min = 20.0
	_blood.damping_max = 40.0
	_blood.gravity = Vector2(0, 220)
	_blood.scale_amount_min = 1.0
	_blood.scale_amount_max = 2.5
	_blood.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var drops := Gradient.new()
	drops.offsets = PackedFloat32Array([0.0, 0.6, 1.0])
	drops.colors = PackedColorArray([Color(0.9, 0.06, 0.08), Color(0.62, 0.02, 0.05), Color(0.38, 0.0, 0.02, 0.0)])
	_blood.color_ramp = drops
	add_child(_blood)
	_spatter = CPUParticles2D.new()
	_spatter.name = "spatter"
	_spatter.amount = 40
	_spatter.lifetime = 2.5
	_spatter.local_coords = false
	_spatter.z_as_relative = false
	_spatter.z_index = -1
	_spatter.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	_spatter.emission_sphere_radius = radius() + AXE_REACH
	_spatter.gravity = Vector2.ZERO
	_spatter.initial_velocity_min = 0.0
	_spatter.initial_velocity_max = 0.0
	_spatter.scale = Vector2(1.0, 0.7)
	_spatter.scale_amount_min = 1.0
	_spatter.scale_amount_max = 2.0
	_spatter.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var stains := Gradient.new()
	stains.offsets = PackedFloat32Array([0.0, 0.8, 1.0])
	stains.colors = PackedColorArray([Color(0.55, 0.02, 0.05, 0.9), Color(0.4, 0.01, 0.03, 0.7), Color(0.3, 0.0, 0.02, 0.0)])
	_spatter.color_ramp = stains
	add_child(_spatter)


func _place_axes() -> void:
	var points: PackedVector2Array = axe_points()
	for k in AXES:
		var axe: AnimatedSprite2D = _axes[k]
		axe.position = points[k]
		# Behind the warrior on the far side of the ring, in front on the near.
		axe.z_index = 1 if points[k].y > 0.0 else 0


func _process(delta: float) -> void:
	turn = fposmod(turn + TAU * delta / turn_seconds(), TAU)
	swirl = fmod(swirl + delta * WHIRL_TURN * TURN_SECONDS / turn_seconds(), TAU * 8.0)
	_place_axes()
	_bolt_left -= delta
	if _bolt_left <= 0.0:
		_bolt_left = BOLT_EVERY
		_new_bolts()
	for spark in _sparks:
		spark[1] = float(spark[1]) + delta
	while not _sparks.is_empty() and float(_sparks[0][1]) >= SPARK_SECONDS:
		_sparks.pop_front()
	_bolts.queue_redraw()
	if bloody:
		queue_redraw()
	if cosmetic:
		hold_left -= delta
		if hold_left <= 0.0:
			queue_free()


func _physics_process(delta: float) -> void:
	if cosmetic:
		return
	advance(delta, null)


func advance(delta: float, touching: Variant) -> void:
	"""One tick of a warrior's own barrier: its mana, and on CHECK_SECONDS its
	cuts. `touching` - the monsters to try - is the ring's own when null (the
	suite passes its own)."""
	if caster != null and is_instance_valid(caster):
		_mana_owed += float(caster.get("max_mana")) * MANA_SHARE * delta
		var owed: int = int(_mana_owed)
		if owed > 0:
			_mana_owed -= float(owed)
			var left: int = int(caster.get("mana")) - owed
			caster.set("mana", maxi(0, left))
			if left <= 0:
				caster.call("lower_barrier")
				return
	_check_left -= delta
	if _check_left > 0.0:
		return
	_check_left = CHECK_SECONDS
	cut_round(touching if touching is Array else _enemies_touching())


func cut_round(enemies: Array) -> int:
	"""Each of `enemies` an axe is sweeping past, cut - once a pass. Returns how
	many were cut."""
	var middle: Vector2 = global_position
	var swing: int = int(caster.call("_calculate_melee_damage")) if caster != null and caster.has_method("_calculate_melee_damage") else 0
	var damage: int = maxi(1, roundi(float(swing) * CUT_SHARE))
	var reach2: float = (radius() + AXE_REACH) * (radius() + AXE_REACH)
	var moved: float = _moved()
	_spun += moved
	var made: int = 0
	for enemy in enemies:
		if not is_instance_valid(enemy) or not (enemy as Node).has_method("take_damage"):
			continue
		var at: Vector2 = (enemy as Node2D).global_position
		var off: Vector2 = at - middle
		if off.length_squared() > reach2:
			continue
		var id: int = int(enemy.call("pass_key")) if enemy.has_method("pass_key") else (enemy as Object).get_instance_id()
		var seen: bool = _last_cut.has(id)
		var last: PackedFloat64Array = _last_cut[id] if seen else _none_cut
		var crossing: Vector2 = _crossing(off.angle(), moved, last)
		if crossing.x < 0.0:
			continue
		if not Targets.can_reach(self, middle, enemy):
			continue
		enemy.call("take_damage", damage)
		if not seen:
			last = _no_cuts()
		last[int(crossing.x)] = crossing.y
		_last_cut[id] = last
		made += 1
		cuts += 1
		if wounds and swing > 0:
			Bleed.open(enemy, swing, caster)
		if _sparks.size() < SPARKS_MOST:
			_sparks.append([to_local(at), 0.0])
	if _last_cut.size() > 512:
		_forget_old_cuts()
	_turn_checked = turn
	return made


func _moved() -> float:
	"""How far the ring has turned since the last check (none before the
	first), at most a turn less two SWEEPs - past that, which way an axe
	came is unknowable."""
	if _turn_checked < 0.0:
		return 0.0
	return minf(fposmod(turn - _turn_checked, TAU), TAU - 2.0 * SWEEP)


func _crossing(angle: float, moved: float, last: PackedFloat64Array) -> Vector2:
	"""ONE CUT A CROSSING: the earliest crossing of an axe over `angle` that
	the axes have come within SWEEP of since the last check - from where each
	was to where it is now, SWEEP either side, so a fast turn never jumps past
	a monster between two checks - and that is LAP_APART past the crossing
	that axe last cut it on (`last`, one an axe). (the axe, its number in
	`_spun`); the axe -1 for none."""
	var best := Vector2(-1.0, INF)
	for k in AXES:
		var a: float = turn + TAU * float(k) / float(AXES)
		# How far the axe has gone past the angle.
		var past: float = fposmod(a - angle, TAU)
		var c: float = 0.0
		if past <= moved + SWEEP:
			c = _spun - past
		elif past >= TAU - SWEEP:
			c = _spun + (TAU - past)
		else:
			continue
		if c > last[k] + LAP_APART and c < best.y:
			best = Vector2(float(k), c)
	return best


func _swept(angle: float) -> bool:
	"""Whether an axe has come within SWEEP of `angle` since the last check."""
	return _crossing(angle, _moved(), _none_cut).x >= 0.0


static func _no_cuts() -> PackedFloat64Array:
	var none := PackedFloat64Array()
	none.resize(AXES)
	none.fill(-INF)
	return none


func _forget_old_cuts() -> void:
	for id in _last_cut.keys():
		var newest: float = -INF
		for c in (_last_cut[id] as PackedFloat64Array):
			newest = maxf(newest, c)
		if newest < _spun - TAU:
			_last_cut.erase(id)


func _enemies_touching() -> Array:
	"""Bodies and hurtboxes in the ring now, one entry a monster (as
	spinningaxe.gd reads them) - one shape query."""
	var found: Array = []
	if _query == null or not is_inside_tree():
		return found
	_query.transform = Transform2D(0.0, global_position)
	var seen: Dictionary = {}
	for hit in get_world_2d().direct_space_state.intersect_shape(_query, QUERY_MOST):
		var thing: Object = hit.get("collider")
		var monster: Node = null
		if thing is Area2D:
			monster = (thing as Node).get_parent()
		elif thing is Node:
			monster = thing as Node
		if monster != null and monster.is_in_group("enemies") and not seen.has(monster.get_instance_id()):
			seen[monster.get_instance_id()] = true
			found.append(monster)
	return found


func has_reach() -> bool:
	"""A warrior's own barrier looks for what to cut; a picture does not."""
	return _query != null


func keep_up() -> void:
	"""(A picture.) Word that it is still up."""
	hold_left = HOLD_SECONDS


func _new_bolts() -> void:
	for k in _sway.size():
		_sway[k] = randf_range(-BOLT_SWAY, BOLT_SWAY)
	for k in AXES:
		_branch[k * 2] = float(randi_range(1, BOLT_POINTS - 2))
		_branch[k * 2 + 1] = randf_range(-1.2, 1.2)
	_flicker = randf_range(0.7, 1.0)


func _draw_bolts() -> void:
	"""Lightning from each axe to the next - two strands, glow under core, a
	branch, flickering - and the sparks where it cut."""
	var points: PackedVector2Array = axe_points()
	var inner: int = BOLT_POINTS - 2
	var glow_was: Color = BLOOD_GLOW if bloody else BOLT_GLOW
	var core_was: Color = BLOOD_CORE if bloody else BOLT_CORE
	var glow := Color(glow_was.r, glow_was.g, glow_was.b, glow_was.a * _flicker)
	var core := Color(core_was.r, core_was.g, core_was.b, core_was.a * _flicker)
	_draw_whirls(points)
	for k in AXES:
		var from: Vector2 = points[k]
		var to: Vector2 = points[(k + 1) % AXES]
		var across: Vector2 = (to - from).orthogonal().normalized()
		for strand in STRANDS:
			var bolt := PackedVector2Array([from])
			var base: int = (k * STRANDS + strand) * inner
			for j in inner:
				var t: float = float(j + 1) / float(BOLT_POINTS - 1)
				bolt.append(from.lerp(to, t) + across * _sway[base + j])
			bolt.append(to)
			if strand == 0:
				_bolts.draw_polyline(bolt, glow, 5.0)
				_bolts.draw_polyline(bolt, core, 1.5)
				var at: Vector2 = bolt[int(_branch[k * 2])]
				var out: Vector2 = across.rotated(_branch[k * 2 + 1]) * BRANCH
				_bolts.draw_polyline(PackedVector2Array([at, at + out * 0.5 + across * 2.0, at + out]), core, 1.0)
			else:
				_bolts.draw_polyline(bolt, core, 1.0)
	for spark in _sparks:
		var at: Vector2 = spark[0]
		var fade: float = 1.0 - float(spark[1]) / SPARK_SECONDS
		var c := Color(BOLT_CORE.r, BOLT_CORE.g, BOLT_CORE.b, fade)
		for j in 3:
			var a: float = float(j) * TAU / 3.0 + float(spark[1]) * 20.0
			_bolts.draw_line(at, at + Vector2(cos(a), sin(a)) * 6.0, c, 1.0)


func _draw() -> void:
	"""A bloody barrier's gleam behind each axe (THE ROLL), flickering with
	the lightning. Under the axes, which this node's children are."""
	if not bloody:
		return
	var halo := Color(GLEAM.r, GLEAM.g, GLEAM.b, GLEAM.a * _flicker)
	var core := Color(GLEAM_CORE.r, GLEAM_CORE.g, GLEAM_CORE.b, GLEAM_CORE.a * _flicker)
	for at in axe_points():
		draw_circle(at, GLEAM_RADIUS, halo)
		draw_circle(at, GLEAM_RADIUS * 0.55, core)


func _draw_whirls(points: PackedVector2Array) -> void:
	"""EACH AXE ITS WHIRLWIND: two rings of streaks round each axe, the thrown
	axe's at the top of its spin - white, red on a bloody roll. Each ring's
	streaks are made once (whirl_shape()) and turned into place: two calls a
	ring, not one a streak."""
	var hue: Color = WHIRL_RED if bloody else WHIRL_WHITE
	var outer := Color(hue.r, hue.g, hue.b, WHIRL_ALPHA)
	var inner := Color(hue.r, hue.g, hue.b, WHIRL_ALPHA * 0.7)
	var outer_shape: PackedVector2Array = whirl_shape(0)
	var inner_shape: PackedVector2Array = whirl_shape(1)
	for k in AXES:
		var at: Vector2 = points[k]
		_bolts.draw_set_transform(at, swirl + float(k))
		_bolts.draw_multiline(outer_shape, outer, 2.0)
		_bolts.draw_set_transform(at, swirl * 1.5 + 0.5 + float(k))
		_bolts.draw_multiline(inner_shape, inner, 1.0)
	_bolts.draw_set_transform(Vector2.ZERO)



static func whirl_shape(ring: int) -> PackedVector2Array:
	"""One ring's WHIRL_ARCS streaks as line pairs, from angle 0 - the outer
	(0) at WHIRL_RADIUS, the inner (1) at WHIRL_INNER of it. Made once."""
	if _whirl_shapes.is_empty():
		for r in [WHIRL_RADIUS, WHIRL_RADIUS * WHIRL_INNER]:
			var pairs := PackedVector2Array()
			for i in WHIRL_ARCS:
				var from: float = TAU * float(i) / float(WHIRL_ARCS)
				for j in WHIRL_STEPS:
					var a: float = from + WHIRL_LENGTH * float(j) / float(WHIRL_STEPS)
					var b: float = from + WHIRL_LENGTH * float(j + 1) / float(WHIRL_STEPS)
					pairs.append(Vector2(cos(a), sin(a)) * float(r))
					pairs.append(Vector2(cos(b), sin(b)) * float(r))
			_whirl_shapes.append(pairs)
	return _whirl_shapes[ring]
