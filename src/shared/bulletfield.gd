# bulletfield.gd - enemy bullets as a few packed arrays and ONE draw.
#
# WHAT USES IT: BulletZone (src/world/bulletzone.gd), which an area turns on
# with field.gd's `bullet_zone` - the Field since 0.22.0 - and the bullet-hell
# preview (scene/prototype/bullethellpreview.tscn), which is where it began.
#
# WHY NOT ONE NODE PER BULLET, which is what every other projectile in the game
# is (scene/projectiles/arrow.tscn: an Area2D, a Sprite2D, a collision shape, a
# visibility notifier and a script with its own _physics_process). That is
# right for dozens and wrong for hundreds: every one is a node in the tree, a
# body in the physics server and a separate script call every frame. Measured
# headless on 11 Oct, 4,000 of them cost 14.89 ms a frame as arrows and 1.66 ms
# here.
#
# AN ENEMY BULLET ONLY HAS TO HIT ONE THING: the player this game draws (see
# monstersync.gd, "EACH GAME IS HURT ONLY BY WHAT IT DRAWS"). So there is no
# physics. Each bullet is a slot in packed arrays; a frame moves every slot,
# checks one cell of the wall grid, measures one distance to the player's
# hitbox, and writes two numbers into a MultiMesh buffer that the renderer
# draws in a single call. Removing a bullet swaps the last one into its slot,
# so nothing is ever searched for or shifted.
#
# UNSHADED, AND THAT IS NOT COSMETIC. The Field is a crypt under a
# CanvasModulate of (0.28, 0.3, 0.4). Drawn like everything else, an orb came
# out a dim smudge on the dark floor - a frame grabbed under that modulate
# measured its white-hot core at (71, 77, 102). `render_mode unshaded` keeps
# both the modulate and the lights off it: the same core measured (255, 255,
# 255). A bullet you cannot see is the one thing a bullet hell may not have.
#
# THE TEXTURE AND SHADER ARE MADE HERE, not loaded: an 8x8 orb whose red
# channel marks the white core, tinted per bullet by the instance colour, which
# is the element's own (Element.colour_for). No art file, so it runs in a
# clone without the private art pack.
class_name BulletField
extends Node2D

const HitSource := preload("res://src/shared/hitsource.gd")
const MeshRing := preload("res://src/shared/meshring.gd")


# Floats per bullet in the MultiMesh buffer: a 2D transform is 8
# (x.x, y.x, pad, origin.x, x.y, y.y, pad, origin.y), the colour is 4 more.
const STRIDE: int = 12

# Drawn sizes in pixels. The orb is 8x8, so these are 1:1 and 2:1 - whole
# multiples, or nearest-neighbour filtering smears the pixel art.
const SMALL_SIZE: float = 8.0
const BIG_SIZE: float = 16.0

# How far from its centre a bullet counts as touching. Smaller than it is
# drawn, on purpose: the rim is decoration, and a hit the player cannot see
# coming is what makes a bullet hell feel unfair.
const SMALL_RADIUS: float = 2.5
const BIG_RADIUS: float = 5.5

# DRAWN ALONG ITS FLIGHT (0.72.0). The owner: "we need to upgrade bullets to be
# way more refined darza managed this ability nicely" - bullets that face where
# they fly, for the monsters' too. A flying bullet is drawn STRETCH_LONG long
# and STRETCH_SHORT wide along its velocity, the same orb turned and drawn
# longer; one slower than STRETCH_SPEED px/s - a mine settling, or lying still
# - is round and square to the screen, because a round orb turned a little is
# only its pixels made ragged. The hit circle above is still its bright body.
const STRETCH_LONG: float = 1.25
const STRETCH_SHORT: float = 0.8
const STRETCH_SPEED: float = 30.0

# A settled bullet (spawn_settling) fades out over its last this-many seconds:
# the ground it guards is about to be safe again. The same 0.75 s an acid
# puddle takes (acidpuddle.gd's fade_duration), so the two read alike.
const FADE_SECONDS: float = 0.75
# How far behind the target a moving orb's hit_from is put: any distance
# names the direction; this one is about an orb's own length.
const HIT_FROM_BEHIND: float = 8.0

# The bullet's own colour is taken in vertex(): by fragment(), COLOR has
# already been multiplied by the texture, which tinted every bullet the orb's
# green in the first preview.
const SHADER_CODE: String = """
shader_type canvas_item;
render_mode unshaded;
// r = white-hot core, g = brightness of the body, a = coverage.
varying vec4 tint;
// Options' Projectile brightness (0.55.0), set from Settings.
uniform float brightness = 1.0;
void vertex() {
	tint = COLOR;
}
void fragment() {
	vec4 orb = texture(TEXTURE, UV);
	COLOR = vec4(mix(tint.rgb * orb.g, vec3(1.0), orb.r) * brightness, orb.a * tint.a);
}
"""

@export var capacity: int = 12000

# Bullets leaving this rectangle are gone. The zone sets it to the area's
# floor; the preview to its arena.
#
# IT IS ALSO WHERE THE RENDERER IS TOLD THE BULLETS ARE (custom_aabb). Left to
# itself it culled the whole MultiMesh by a box around the world origin, so
# the preview - whose arena is centred on the origin - drew every orb, and the
# Field, where the player stands 900 px from it, drew none.
var bounds: Rect2 = Rect2(-400.0, -260.0, 800.0, 520.0):
	set(value):
		bounds = value
		_fit_culling()
var count: int = 0

# How long the last step() took, in microseconds.
var last_step_usec: int = 0

# What the last step() hit, one entry per bullet: (damage, element). Read it
# after step(); it is cleared at the start of the next one.
var hits: Array[Vector2i] = []
# WHERE EACH OF THOSE HITS CAME FROM (0.77.0), one entry per hit, in the same
# order: a point behind the target along the orb's flight, or - for an orb
# lying still, a settled mine - where it lay. A wind boss's orb knocks you
# along the line it flew (StatusEffects, shove), and nothing else here knew
# which way that was.
var hit_from: PackedVector2Array = PackedVector2Array()
# WHAT HIT ME (0.85.0): each hit's source (HitSource.name_of()), beside hits.
var hit_source: PackedInt32Array = PackedInt32Array()

var _pos: PackedVector2Array = PackedVector2Array()
var _vel: PackedVector2Array = PackedVector2Array()
var _turn: PackedFloat32Array = PackedFloat32Array()
var _age: PackedFloat32Array = PackedFloat32Array()
var _life: PackedFloat32Array = PackedFloat32Array()
var _radius: PackedFloat32Array = PackedFloat32Array()
var _damage: PackedInt32Array = PackedInt32Array()
var _element: PackedInt32Array = PackedInt32Array()
# Each orb's source, stamped as it is spawned (HitSource.stamp).
var _source: PackedInt32Array = PackedInt32Array()
var _grazed: PackedByteArray = PackedByteArray()
# THE SWAY (0.24.0): a bullet whose drawn place weaves about the point it is
# flying - `_pos` is that point, and the orb is drawn, hit and walled at
#   point + side * sin(rate * age + phase) * (across the flight)
#         + along * cos(rate * age + phase) * (along the flight)
# so side alone is a weave (the sniper's helix: two orbs with phases half a
# turn apart cross over the arrow), and side == along is an orbit round it.
# A function of age, like everything here, so every screen draws it the same.
var _sway_side: PackedFloat32Array = PackedFloat32Array()
var _sway_along: PackedFloat32Array = PackedFloat32Array()
var _sway_rate: PackedFloat32Array = PackedFloat32Array()
var _sway_phase: PackedFloat32Array = PackedFloat32Array()
# THE BRAKE (0.25.0): px/s of speed lost every second, 0 for none. A braking
# bullet slows evenly to a stop, lies where it stopped - a mine on the floor -
# until its life is up, and fades over the last FADE_SECONDS of it. The large
# slime's spray and its mortar's crater ("control the floor"). `_alpha` is
# the colour's own alpha, which the fade is a share of.
var _brake: PackedFloat32Array = PackedFloat32Array()
var _alpha: PackedFloat32Array = PackedFloat32Array()
var _buffer: PackedFloat32Array = PackedFloat32Array()
# The bullets' material: Options' Projectile brightness is set on it.
var _shading: ShaderMaterial = null
var _multimesh: MultiMesh = null
# SENT WITHOUT WAITING (0.173.2, meshring.gd): each frame's bullets go to the
# next MultiMesh round, holding only the slots in use. The owner's sweep: 20
# archers, drawing 1.3 -> 17.1 ms a frame in his browser, from 12,000 slots
# sent every frame into the MultiMesh being drawn.
var _ring: MeshRing = null

# THE WALLS, as a grid of cells: 1 is solid. A bullet whose centre enters a
# solid cell is gone. Built once per area by BulletZone (set_walls); empty
# means no walls, which is what the preview has.
var _walls: PackedByteArray = PackedByteArray()
var _walls_origin: Vector2 = Vector2.ZERO
var _walls_cell: float = 8.0
var _walls_size: Vector2i = Vector2i.ZERO

# MIRRORS (0.139.0, the Light Keeper's arena - lightarena.gd). A cell of the
# wall grid holding MIRROR_FIRST + k is mirror k's: a bullet whose centre
# enters it heading into the mirror's face, from either side, is turned back
# off it (its velocity reflected across the face, its curve turned the other
# way) and stays where it was, outside - so it costs a bullet nothing it did
# not already pay, one cell read. A bullet turned is drawn BOUNCED_COLOUR from
# then on, so a lane of light from a mirror reads apart from the boss's own.
# `bounces` is which mirror each bounce of the last step() was off (the arena
# flashes them); cleared at the start of the next.
const MIRROR_FIRST: int = 2
const MIRRORS_MOST: int = 8
# A PAINTED WALL (0.142.0, the Ice boss's walls - icearena.gd): a cell from
# SOLID_FIRST up ends a bullet as a wall's does, and is the arena's to take
# away again (BulletZone.paint_solid()).
const SOLID_FIRST: int = 16
const BOUNCED_COLOUR := Color(1.0, 1.0, 1.0)
var bounces: PackedInt32Array = PackedInt32Array()
var _mirror_point: PackedVector2Array = PackedVector2Array()
var _mirror_normal: PackedVector2Array = PackedVector2Array()

# THE WIND (0.140.0, the Wind boss's arena - windarena.gd). Every orb in
# flight gains `wind` px/s every second (a crosswind bends a fan), and within
# `swirl_radius` of `swirl_at` is turned `swirl_rate` radians a second round
# it (the tornado carries them). A mine lying still (braking) is left where it
# lies. Zero, nothing - and nothing extra a step.
var wind: Vector2 = Vector2.ZERO
var swirl_at: Vector2 = Vector2.ZERO
var swirl_radius: float = 0.0
var swirl_rate: float = 0.0

# THE TANK'S FIRE DOME (0.182.0, firedome.gd). A bullet that comes inside a
# dome's outline - half an ellipse `up` tall over the floor's, `half` wide and
# `down` deep - burns up on it - where it burnt is kept for the dome to read
# (take_dome()), with what it would have hit for - so whoever stands inside is
# safe. A bouncing dome (the Inferno) throws a bullet heading in straight back
# out, the mirrors' white, and harmless (its damage -1, which no hit counts);
# one already heading out is left to go. No dome, nothing extra a step; with
# one, a bullet outside the box round every dome (_dome_box) costs four
# comparisons, and only one inside it is measured (_in_a_dome()).
const DOMES_MOST: int = 8
var _domes: int = 0
# The slots standing, and the box round all of them.
var _dome_order: PackedInt32Array = PackedInt32Array()
var _dome_box: Rect2 = Rect2()
var _dome_at: PackedVector2Array = PackedVector2Array()
# Each dome's half-width, height over its middle and depth under it.
var _dome_size: PackedVector3Array = PackedVector3Array()
var _dome_bounce: PackedByteArray = PackedByteArray()
var _dome_live: PackedByteArray = PackedByteArray()
var _dome_burnt: Array[PackedVector2Array] = []
var _dome_damage: PackedInt32Array = PackedInt32Array()


func _ready() -> void:
	_pos.resize(capacity)
	_vel.resize(capacity)
	_turn.resize(capacity)
	_age.resize(capacity)
	_life.resize(capacity)
	_radius.resize(capacity)
	_damage.resize(capacity)
	_element.resize(capacity)
	_source.resize(capacity)
	_grazed.resize(capacity)
	_sway_side.resize(capacity)
	_sway_along.resize(capacity)
	_sway_rate.resize(capacity)
	_sway_phase.resize(capacity)
	_brake.resize(capacity)
	_alpha.resize(capacity)
	_buffer.resize(capacity * STRIDE)

	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2.ONE
	_multimesh = MultiMesh.new()
	_multimesh.transform_format = MultiMesh.TRANSFORM_2D
	_multimesh.use_colors = true
	_multimesh.mesh = quad
	# None yet: the ring sizes each to the bullets in flight (meshring.gd).
	_multimesh.instance_count = 0
	_multimesh.visible_instance_count = 0

	var shader: Shader = Shader.new()
	shader.code = SHADER_CODE
	var shading: ShaderMaterial = ShaderMaterial.new()
	shading.shader = shader
	# PROJECTILE BRIGHTNESS (0.55.0): the bullets are drawn unshaded, as the
	# top of this file says, so this is the only thing that dims them.
	_shading = shading
	var settings: Node = get_node_or_null(^"/root/Settings")
	if settings != null:
		shading.set_shader_parameter("brightness", float(settings.call("get_value", "projectile_brightness")))
		settings.connect("changed", _on_setting_changed)

	_fit_culling()

	var drawer: MultiMeshInstance2D = MultiMeshInstance2D.new()
	drawer.name = "bullets"
	drawer.multimesh = _multimesh
	drawer.texture = orb_texture()
	drawer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	drawer.material = shading
	# NOT PHYSICS-INTERPOLATED. The project interpolates physics, and on the
	# desktop renderer a MultiMesh under an interpolated node is blended between
	# buffers set on physics ticks - so a buffer set every rendered frame, from
	# _process, drew orbs blended toward a stale copy and logged, the first time
	# the owner played the Field from the editor (12 Oct):
	#   "[Physics interpolation] MultiMesh interpolation is being triggered from
	#    outside physics process, this might lead to issues (possibly benign)."
	# The orbs are moved every frame, so there is nothing to blend: off on the
	# node, and off on the MultiMesh itself.
	drawer.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(drawer)
	RenderingServer.multimesh_set_physics_interpolated(_multimesh.get_rid(), false)
	_ring = MeshRing.new()
	_ring.wear(drawer, STRIDE)
	# Every size it can grow to, drawn once as the area arrives (0.194.3).
	_ring.warm_sizes()


func _fit_culling() -> void:
	if _multimesh == null:
		return
	var box: Rect2 = bounds.grow(BIG_SIZE)
	_multimesh.custom_aabb = AABB(Vector3(box.position.x, box.position.y, -1.0),
		Vector3(box.size.x, box.size.y, 2.0))
	if _ring != null:
		_ring.set_bounds(_multimesh.custom_aabb)


func set_walls(cells: PackedByteArray, origin: Vector2, cell: float, size: Vector2i) -> void:
	_walls = cells
	_walls_origin = origin
	_walls_cell = maxf(cell, 1.0)
	_walls_size = size


func set_mirror(k: int, point: Vector2, normal: Vector2) -> void:
	"""Mirror k's face: a point on it and the way it faces (either way - a
	mirror turns a bullet back from both sides). Its cells are painted into
	the grid by BulletZone.paint_mirror()."""
	if k < 0 or k >= MIRRORS_MOST:
		return
	if _mirror_point.size() < MIRRORS_MOST:
		_mirror_point.resize(MIRRORS_MOST)
		_mirror_normal.resize(MIRRORS_MOST)
	_mirror_point[k] = point
	_mirror_normal[k] = normal.normalized()


func add_dome(at: Vector2, half: float, up: float, down: float, bounce: bool) -> int:
	"""A dome at `at`: bullets inside its outline burn up (or, bouncing, are
	thrown back). Its slot, or -1 when DOMES_MOST stand already."""
	if _dome_live.size() < DOMES_MOST:
		_dome_at.resize(DOMES_MOST)
		_dome_size.resize(DOMES_MOST)
		_dome_bounce.resize(DOMES_MOST)
		_dome_live.resize(DOMES_MOST)
		_dome_damage.resize(DOMES_MOST)
		_dome_burnt.resize(DOMES_MOST)
	for k in DOMES_MOST:
		if _dome_live[k] == 0:
			_dome_at[k] = at
			_dome_size[k] = Vector3(half, up, down)
			_dome_bounce[k] = 1 if bounce else 0
			_dome_live[k] = 1
			_dome_damage[k] = 0
			_dome_burnt[k] = PackedVector2Array()
			_domes += 1
			_box_the_domes()
			return k
	return -1


func drop_dome(k: int) -> void:
	if k >= 0 and k < _dome_live.size() and _dome_live[k] == 1:
		_dome_live[k] = 0
		_dome_burnt[k] = PackedVector2Array()
		_domes -= 1
		_box_the_domes()


func _box_the_domes() -> void:
	_dome_order.clear()
	_dome_box = Rect2()
	for k in _dome_live.size():
		if _dome_live[k] == 0:
			continue
		var size: Vector3 = _dome_size[k]
		var box := Rect2(_dome_at[k] - Vector2(size.x, size.y), Vector2(size.x * 2.0, size.y + size.z))
		_dome_box = box if _dome_order.is_empty() else _dome_box.merge(box)
		_dome_order.append(k)


func take_dome(k: int) -> PackedVector2Array:
	"""Where bullets burnt (or bounced) on dome k since the last asking."""
	if k < 0 or k >= _dome_live.size() or _dome_live[k] == 0:
		return PackedVector2Array()
	var burnt: PackedVector2Array = _dome_burnt[k]
	_dome_burnt[k] = PackedVector2Array()
	return burnt


func dome_damage(k: int) -> int:
	"""What the bullets dome k took would have hit for, all told."""
	return _dome_damage[k] if k >= 0 and k < _dome_damage.size() else 0


static func dome_face(from_middle: Vector2, size: Vector3) -> Vector2:
	"""Which way a dome's outline faces at a point `from_middle` of its middle:
	out, square to the half-ellipse it is in. ZERO is the middle itself."""
	var deep: float = size.y if from_middle.y < 0.0 else size.z
	return Vector2(from_middle.x / (size.x * size.x), from_middle.y / (deep * deep)).normalized()


static func in_dome(from_middle: Vector2, size: Vector3) -> bool:
	"""Whether a point `from_middle` of a dome's middle is inside its outline."""
	var deep: float = size.y if from_middle.y < 0.0 else size.z
	var across: float = from_middle.x / size.x
	var along: float = from_middle.y / deep
	return across * across + along * along < 1.0


func _in_a_dome(i: int, drawn: Vector2, velocity: Vector2) -> int:
	# Which dome bullet i is inside, or -1. Asked only of a bullet inside the
	# box round them all; in_dome() written out, as step() writes _shape().
	for k in _dome_order:
		var size: Vector3 = _dome_size[k]
		var from_middle: Vector2 = drawn - _dome_at[k]
		var across: float = from_middle.x / size.x
		var along: float = from_middle.y / (size.y if from_middle.y < 0.0 else size.z)
		if across * across + along * along >= 1.0:
			continue
		if _dome_bounce[k] == 1 and (_damage[i] < 0 or velocity.dot(dome_face(from_middle, size)) >= 0.0):
			continue
		return k
	return -1


func is_wall(at: Vector2) -> bool:
	var cell: int = wall_cell(at)
	return cell == 1 or cell >= SOLID_FIRST


func wall_cell(at: Vector2) -> int:
	"""What the grid holds at `at`: 0 open, 1 solid, MIRROR_FIRST + k mirror k."""
	if _walls.is_empty():
		return 0
	var cx: int = floori((at.x - _walls_origin.x) / _walls_cell)
	var cy: int = floori((at.y - _walls_origin.y) / _walls_cell)
	if cx < 0 or cy < 0 or cx >= _walls_size.x or cy >= _walls_size.y:
		return 0
	return _walls[cy * _walls_size.x + cx]


func spawn(origin: Vector2, angle: float, speed: float, colour: Color, big: bool = false,
		turn: float = 0.0, catch_up: float = 0.0, life: float = 14.0,
		damage: int = 0, element: int = 0) -> void:
	# catch_up: how late this shot is. A pattern fires on its own clock, not on
	# frames, so a shot that was due a few milliseconds before this frame is
	# moved on by those milliseconds. That is what puts the same bullet in the
	# same place on every screen, whatever each one's frame rate.
	if count >= capacity:
		return
	var velocity: Vector2 = Vector2.from_angle(angle) * speed
	var at: Vector2 = origin + velocity * catch_up
	if turn != 0.0 and catch_up > 0.0:
		# A curving shot caught up along its ARC, not along a straight line:
		# the chord of a turn of (turn * catch_up) radians, pointed halfway
		# round it. Straight-then-turn put a late orb several pixels off the
		# one fired on time.
		var swept: float = turn * catch_up
		var chord: float = 2.0 * speed / turn * sin(swept * 0.5)
		at = origin + Vector2.from_angle(angle + swept * 0.5) * chord
		velocity = velocity.rotated(swept)

	var i: int = count
	_pos[i] = at
	_vel[i] = velocity
	_turn[i] = turn
	_age[i] = catch_up
	_life[i] = life
	_radius[i] = BIG_RADIUS if big else SMALL_RADIUS
	_damage[i] = damage
	_element[i] = element
	_source[i] = HitSource.stamp
	_grazed[i] = 0
	_sway_side[i] = 0.0
	_sway_along[i] = 0.0
	_sway_rate[i] = 0.0
	_sway_phase[i] = 0.0
	_brake[i] = 0.0
	_alpha[i] = colour.a

	var size: float = BIG_SIZE if big else SMALL_SIZE
	var o: int = i * STRIDE
	_buffer[o + 2] = 0.0
	_buffer[o + 3] = roundf(at.x)
	_buffer[o + 6] = 0.0
	_buffer[o + 7] = roundf(at.y)
	_shape(o, velocity, size)
	_buffer[o + 8] = colour.r
	_buffer[o + 9] = colour.g
	_buffer[o + 10] = colour.b
	_buffer[o + 11] = colour.a
	count += 1


func spawn_swaying(origin: Vector2, angle: float, speed: float, colour: Color, side: float,
		along: float, rate: float, phase: float, damage: int = 0, element: int = 0,
		life: float = 14.0, big: bool = false) -> void:
	"""A bullet flying `angle` at `speed` and drawn weaving about that line -
	see _sway_side above."""
	if count >= capacity:
		return
	spawn(origin, angle, speed, colour, big, 0.0, 0.0, life, damage, element)
	var i: int = count - 1
	_sway_side[i] = side
	_sway_along[i] = along
	_sway_rate[i] = rate
	_sway_phase[i] = phase
	var drawn: Vector2 = _drawn(i, _pos[i], _vel[i], 0.0)
	_buffer[i * STRIDE + 3] = roundf(drawn.x)
	_buffer[i * STRIDE + 7] = roundf(drawn.y)


func spawn_settling(origin: Vector2, angle: float, speed: float, colour: Color, stop_at: float,
		linger: float, damage: int = 0, element: int = 0, big: bool = false) -> void:
	"""A bullet that leaves at `speed`, slows evenly to a stop `stop_at` px
	along `angle`, and lies there for `linger` seconds - see _brake above.
	Slowing evenly from v to rest over a distance d takes a brake of
	v * v / (2 * d) and a time of 2 * d / v."""
	if count >= capacity:
		return
	var distance: float = maxf(stop_at, 1.0)
	var moving: float = 0.0 if speed <= 0.0 else 2.0 * distance / speed
	spawn(origin, angle, speed, colour, big, 0.0, 0.0, moving + maxf(linger, 0.0), damage, element)
	if speed > 0.0:
		_brake[count - 1] = speed * speed / (2.0 * distance)


func _shape(o: int, velocity: Vector2, size: float) -> void:
	"""The bullet's drawn shape in the buffer at `o`: `size` across - stretched
	along `velocity` while it flies, round once it is slow (STRETCH_* above)."""
	var speed: float = velocity.length()
	var flying: bool = speed >= STRETCH_SPEED
	var along: float = size * (STRETCH_LONG if flying else 1.0)
	var across: float = size * (STRETCH_SHORT if flying else 1.0)
	var ahead: Vector2 = velocity / speed if flying else Vector2.RIGHT
	_buffer[o] = ahead.x * along
	_buffer[o + 4] = ahead.y * along
	_buffer[o + 1] = -ahead.y * across
	_buffer[o + 5] = ahead.x * across


func shape_of(i: int) -> Transform2D:
	"""How bullet `i` is drawn: its axes and where (for the tests)."""
	var o: int = i * STRIDE
	return Transform2D(Vector2(_buffer[o], _buffer[o + 4]), Vector2(_buffer[o + 1], _buffer[o + 5]),
		Vector2(_buffer[o + 3], _buffer[o + 7]))


func _drawn(i: int, point: Vector2, velocity: Vector2, age: float) -> Vector2:
	var rate: float = _sway_rate[i]
	if rate == 0.0:
		return point
	var ahead: Vector2 = velocity.normalized()
	var turn: float = rate * age + _sway_phase[i]
	return point + ahead.orthogonal() * (_sway_side[i] * sin(turn)) + ahead * (_sway_along[i] * cos(turn))


func step(delta: float, target: Vector2, target_radius: float, graze_radius: float,
		untouchable: bool) -> Vector2i:
	# Moves every bullet and answers (hits, grazes) against one hitbox; what
	# each hit carried is left in `hits`. A bullet that hits is spent. While
	# untouchable, bullets pass through, as they would through a ghost.
	var started: int = Time.get_ticks_usec()
	hits.clear()
	hit_from.clear()
	hit_source.clear()
	bounces.clear()
	var grazes: int = 0
	var area: Rect2 = bounds
	var walled: bool = not _walls.is_empty()
	var blowing: bool = wind != Vector2.ZERO or swirl_radius > 0.0
	var swirl_reach: float = swirl_radius * swirl_radius
	var domed: bool = _domes > 0
	var dome_left: float = _dome_box.position.x
	var dome_top: float = _dome_box.position.y
	var dome_right: float = _dome_box.end.x
	var dome_bottom: float = _dome_box.end.y
	var i: int = 0
	while i < count:
		var velocity: Vector2 = _vel[i]
		var turn: float = _turn[i]
		var brake: float = _brake[i]
		var blown: bool = blowing and brake <= 0.0
		if blown:
			# THE WIND (see the top).
			velocity += wind * delta
			if swirl_radius > 0.0 and _pos[i].distance_squared_to(swirl_at) < swirl_reach:
				velocity = velocity.rotated(swirl_rate * delta)
			_vel[i] = velocity
		var at: Vector2
		if brake > 0.0:
			# Evenly slower: the distance is the frame's average speed times
			# its length, or - in the frame it stops - all that was left,
			# v * v / (2 * brake). Exact however the time is cut into frames.
			var speed: float = velocity.length()
			at = _pos[i]
			if speed > 0.0:
				var slower: float = maxf(speed - brake * delta, 0.0)
				var travelled: float = (speed + slower) * 0.5 * delta if slower > 0.0 \
					else speed * speed / (2.0 * brake)
				var heading: Vector2 = velocity / speed
				at += heading * travelled
				velocity = heading * slower
				_vel[i] = velocity
		elif turn != 0.0:
			# Along the arc's chord, half a turn in - the same sum spawn()
			# catches a late shot up with, so a curving orb lands in the same
			# place however the time is cut into frames.
			var swept: float = turn * delta
			var chord: float = velocity.length() * delta
			if absf(swept) > 0.000001:
				chord = 2.0 * velocity.length() / turn * sin(swept * 0.5)
			at = _pos[i] + velocity.rotated(swept * 0.5).normalized() * chord
			velocity = velocity.rotated(swept)
			_vel[i] = velocity
		else:
			at = _pos[i] + velocity * delta
		var age: float = _age[i] + delta
		var drawn: Vector2 = at if _sway_rate[i] == 0.0 else _drawn(i, at, velocity, age)
		var cell: int = wall_cell(drawn) if walled else 0
		if age > _life[i] or not area.has_point(drawn) or cell == 1 or cell >= SOLID_FIRST:
			_remove(i)
			continue
		var reshape: bool = turn != 0.0 or brake > 0.0 or blown
		if cell >= MIRROR_FIRST and cell - MIRROR_FIRST < mini(_mirror_normal.size(), MIRRORS_MOST):
			# MIRRORS (see the top): turned back only heading into the face
			# from the side it is on, and kept where it was, outside.
			var k: int = cell - MIRROR_FIRST
			var face: Vector2 = _mirror_normal[k]
			var into: float = velocity.dot(face)
			if into * (_pos[i] - _mirror_point[k]).dot(face) < 0.0:
				velocity -= 2.0 * into * face
				_vel[i] = velocity
				_turn[i] = -turn
				at = _pos[i]
				drawn = at if _sway_rate[i] == 0.0 else _drawn(i, at, velocity, age)
				bounces.append(k)
				var tinted: int = i * STRIDE
				_buffer[tinted + 8] = BOUNCED_COLOUR.r
				_buffer[tinted + 9] = BOUNCED_COLOUR.g
				_buffer[tinted + 10] = BOUNCED_COLOUR.b
				reshape = true
		if domed and drawn.x > dome_left and drawn.x < dome_right and drawn.y > dome_top and drawn.y < dome_bottom:
			# THE FIRE DOME (see the top).
			var d: int = _in_a_dome(i, drawn, velocity)
			if d >= 0:
				var burnt: PackedVector2Array = _dome_burnt[d]
				burnt.append(drawn)
				_dome_burnt[d] = burnt
				_dome_damage[d] += maxi(_damage[i], 1)
				if _dome_bounce[d] == 0:
					_remove(i)
					continue
				var face: Vector2 = dome_face(drawn - _dome_at[d], _dome_size[d])
				velocity -= 2.0 * velocity.dot(face) * face
				_vel[i] = velocity
				_turn[i] = -turn
				_damage[i] = -1
				at = _pos[i]
				drawn = at if _sway_rate[i] == 0.0 else _drawn(i, at, velocity, age)
				var lit: int = i * STRIDE
				_buffer[lit + 8] = BOUNCED_COLOUR.r
				_buffer[lit + 9] = BOUNCED_COLOUR.g
				_buffer[lit + 10] = BOUNCED_COLOUR.b
				reshape = true
		var reach: float = _radius[i] + target_radius
		var gap_squared: float = drawn.distance_squared_to(target)
		if gap_squared < reach * reach and not untouchable and _damage[i] >= 0:
			hits.append(Vector2i(_damage[i], _element[i]))
			hit_source.append(_source[i])
			hit_from.append(drawn if velocity.length_squared() < 1.0
				else target - velocity.normalized() * HIT_FROM_BEHIND)
			_remove(i)
			continue
		var near: float = reach + graze_radius
		if graze_radius > 0.0 and gap_squared < near * near and _grazed[i] == 0:
			_grazed[i] = 1
			grazes += 1
		_pos[i] = at
		_age[i] = age
		var o: int = i * STRIDE
		_buffer[o + 3] = roundf(drawn.x)
		_buffer[o + 7] = roundf(drawn.y)
		# A curving bullet turns, a slowing one rounds off, a bounced one turns
		# once; a straight one keeps the shape it was given. _shape(), written
		# out here: this runs
		# for every curving bullet every frame, and a call costs more than the
		# sums (the bench's stress test, 2,652 at once).
		if reshape:
			var size: float = BIG_SIZE if _radius[i] > SMALL_RADIUS else SMALL_SIZE
			var fast: float = velocity.length()
			if fast >= STRETCH_SPEED:
				var long: float = size * STRETCH_LONG / fast
				var wide: float = size * STRETCH_SHORT / fast
				_buffer[o] = velocity.x * long
				_buffer[o + 4] = velocity.y * long
				_buffer[o + 1] = -velocity.y * wide
				_buffer[o + 5] = velocity.x * wide
			else:
				_buffer[o] = size
				_buffer[o + 4] = 0.0
				_buffer[o + 1] = 0.0
				_buffer[o + 5] = size
		if brake > 0.0:
			_buffer[o + 11] = _alpha[i] * clampf((_life[i] - age) / FADE_SECONDS, 0.0, 1.0)
		i += 1

	# Only the slots in use, to a MultiMesh the card is not drawing - and
	# nothing at all while there is nothing to draw (meshring.gd).
	_ring.send(_buffer, count)
	last_step_usec = Time.get_ticks_usec() - started
	return Vector2i(hits.size(), grazes)


func position_of(i: int) -> Vector2:
	"""Where the bullet is drawn - and hits, and meets walls."""
	return _drawn(i, _pos[i], _vel[i], _age[i]) if i >= 0 and i < count else Vector2.INF


func anchor_of(i: int) -> Vector2:
	"""The point a swaying bullet weaves about; for any other, where it is."""
	return _pos[i] if i >= 0 and i < count else Vector2.INF


func velocity_of(i: int) -> Vector2:
	return _vel[i] if i >= 0 and i < count else Vector2.ZERO


func brake_of(i: int) -> float:
	return _brake[i] if i >= 0 and i < count else 0.0


func life_of(i: int) -> float:
	return _life[i] if i >= 0 and i < count else 0.0


func radius_of(i: int) -> float:
	return _radius[i] if i >= 0 and i < count else 0.0


func damage_of(i: int) -> int:
	return _damage[i] if i >= 0 and i < count else 0


func element_of(i: int) -> int:
	return _element[i] if i >= 0 and i < count else -1


func colour_of(i: int) -> Color:
	if i < 0 or i >= count:
		return Color(0, 0, 0, 0)
	var o: int = i * STRIDE
	return Color(_buffer[o + 8], _buffer[o + 9], _buffer[o + 10], _buffer[o + 11])


func danger_at(point: Vector2, ahead: float, radius: float) -> float:
	# How crowded `point` will be in `ahead` seconds: every bullet's predicted
	# position within `radius`, weighted by closeness. Only the preview's
	# autopilot asks; nothing a player does goes through here.
	var total: float = 0.0
	var radius_squared: float = radius * radius
	for i in count:
		var future: Vector2 = _pos[i] + _vel[i] * ahead
		var gap_squared: float = future.distance_squared_to(point)
		if gap_squared < radius_squared:
			total += 1.0 / maxf(gap_squared, 4.0)
	return total


func clear() -> void:
	count = 0
	hits.clear()
	hit_from.clear()
	hit_source.clear()
	if _ring != null:
		_ring.send(_buffer, 0)


func _remove(i: int) -> void:
	var last: int = count - 1
	if i != last:
		_pos[i] = _pos[last]
		_vel[i] = _vel[last]
		_turn[i] = _turn[last]
		_age[i] = _age[last]
		_life[i] = _life[last]
		_radius[i] = _radius[last]
		_damage[i] = _damage[last]
		_element[i] = _element[last]
		_source[i] = _source[last]
		_grazed[i] = _grazed[last]
		_sway_side[i] = _sway_side[last]
		_sway_along[i] = _sway_along[last]
		_sway_rate[i] = _sway_rate[last]
		_sway_phase[i] = _sway_phase[last]
		_brake[i] = _brake[last]
		_alpha[i] = _alpha[last]
		var o: int = i * STRIDE
		var from: int = last * STRIDE
		for k in STRIDE:
			_buffer[o + k] = _buffer[from + k]
	count = last


static func orb_texture() -> ImageTexture:
	# 8x8: a white-hot core (r), a lit body and a darker rim (g), and the rest
	# clear. Pixel centres are measured from (3.5, 3.5), so it is symmetric.
	var image: Image = Image.create(8, 8, false, Image.FORMAT_RGBA8)
	for y in 8:
		for x in 8:
			var gap: float = Vector2(x - 3.5, y - 3.5).length()
			var pixel: Color = Color(0.0, 0.0, 0.0, 0.0)
			if gap <= 1.6:
				pixel = Color(1.0, 1.0, 0.0, 1.0)
			elif gap <= 2.6:
				pixel = Color(0.0, 1.0, 0.0, 1.0)
			elif gap <= 3.9:
				pixel = Color(0.0, 0.55, 0.0, 1.0)
			image.set_pixel(x, y, pixel)
	return ImageTexture.create_from_image(image)


func _on_setting_changed(key: String, value: Variant) -> void:
	if key == "projectile_brightness" and _shading != null:
		_shading.set_shader_parameter("brightness", float(value))
