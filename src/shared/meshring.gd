# meshring.gd - a MultiMesh rewritten often, drawn without stalling the
# browser (0.173.2, 0.174.2).
#
# The owner's limit sweep in his browser (21 Nov), "either way we need to
# optimize all of that": 20 archers took drawing from 1.3 ms a frame to 17.1,
# and the large slime, both sprites, the dark boss and the horde stopped on
# slow frames of 20 to 25 ms while their usual frames were 2 to 4. Skeletons
# and bush mages, which put nothing in a MultiMesh, never did.
#
# 0.173.2 guessed that the card was still drawing from the buffer being
# rewritten, and gave each drawer a RING of MultiMeshes so a send never goes
# to the one on screen. Measured since on his card, that changed nothing; it
# is kept because it costs nothing.
#
# THE COUNT DRAWN IS THE STALL (0.174.2). The owner: "yes" to measuring the
# horde's fill, "this game needs to be strong to love". On his card, 1,000
# slimes filling the Testing Ground gave 50 to 85 frames over 14 ms, each with
# about 20 ms of drawing, all while the horde walked onto the screen - and
# none once it stood: 1,000 drawn then cost 1.3 ms. Changing the order of the
# sends, never resizing, the lights off, slimes a quarter the size, plain
# colours and skipping their clear pixels all left it at 47 to 83. Godot's
# Compatibility renderer gives every instanced draw a step the size of the
# number of instances drawn (glVertexAttribDivisor(..., instance_count),
# rasterizer_canvas_gles3.cpp _enable_attributes()), and the browser builds
# its drawing anew for each number it has not seen. Walking on, the horde's
# count changed twenty times a second.
#
# So each MultiMesh draws EVERY ONE OF ITS SLOTS (visible_instance_count -1),
# and the slots past `count` are sent blank - all zeros, a transform of no
# size, so nothing of them is drawn - from a strip of zeros joined on with
# no loop in GDScript. The number drawn changes only with the slots, in
# powers of two (slots_for()), and the browser keeps the few it has built.
# Measured the same way: 18 and 30 slow frames, the worst 16 ms, no stall
# of 20. What is drawn is the same, instance for instance.
#
# `shown` (and shown_on() for a drawer) is how many are really drawn; the
# MultiMesh's visible_instance_count no longer says it.
#
# No class_name: preload it by path. Made with new(), worn with wear().
extends RefCounted

# MultiMeshes round: the one on screen, the one before it, and the one sent to.
const RING := 3
# The fewest slots one holds: a handful of bullets never resizes it.
const LEAST := 64
# How many of a MultiMesh's slots hold something, on the MultiMesh itself.
const SHOWN_META := &"ring_shown"

var drawer: MultiMeshInstance2D = null
var meshes: Array[MultiMesh] = []
# Floats an instance takes in the buffers sent (12 a bullet, 16 a slime).
var stride: int = 12
# How many the drawer draws now.
var shown: int = 0
# Sends made, and resizes (the suite reads them).
var sends: int = 0
var resizes: int = 0
var _turn: int = 0
# Zeros: the blank slots joined onto a send, grown to the widest gap yet.
var _blank := PackedFloat32Array()


func wear(on: MultiMeshInstance2D, floats: int) -> void:
	"""`on` draws from this ring from now: its own MultiMesh and RING - 1 more
	of the same kind (format, mesh, bounds), none of them interpolated."""
	drawer = on
	stride = floats
	var first: MultiMesh = on.multimesh
	meshes = [first]
	for k in RING - 1:
		meshes.append(_like(first))
	_turn = 0
	shown = maxi(first.visible_instance_count, 0)
	first.set_meta(SHOWN_META, shown)


static func _like(of: MultiMesh) -> MultiMesh:
	var multi := MultiMesh.new()
	multi.transform_format = of.transform_format
	multi.use_colors = of.use_colors
	multi.use_custom_data = of.use_custom_data
	multi.mesh = of.mesh
	multi.custom_aabb = of.custom_aabb
	multi.instance_count = 0
	multi.set_meta(SHOWN_META, 0)
	# As the drawers' own (0.93.5): a buffer rewritten in another order must
	# not be blended by the engine.
	RenderingServer.multimesh_set_physics_interpolated(multi.get_rid(), false)
	return multi


func set_bounds(box: AABB) -> void:
	"""Where the renderer is told the instances are, for every one round."""
	for multi in meshes:
		multi.custom_aabb = box


func current() -> MultiMesh:
	return drawer.multimesh if drawer != null else null


static func shown_on(on: MultiMeshInstance2D) -> int:
	"""How many instances `on` really draws: what its ring sent, or for a
	MultiMesh no ring sends to, its visible_instance_count."""
	if on == null or on.multimesh == null:
		return 0
	var multi: MultiMesh = on.multimesh
	if multi.has_meta(SHOWN_META):
		return int(multi.get_meta(SHOWN_META))
	return multi.visible_instance_count if multi.visible_instance_count >= 0 else multi.instance_count


static func slots_for(count: int, have: int, most: int) -> int:
	"""How many slots a MultiMesh holding `have` should hold to draw `count`:
	`have` while it fits and is not over four times too big, else the power of
	two at or above `count` (LEAST at the least) - never more than `most`, the
	buffer's own size."""
	if have >= count and have <= maxi(LEAST, count * 4) and have <= most:
		return have
	return mini(maxi(LEAST, nearest_po2(count)), most)


func send(buffer: PackedFloat32Array, count: int) -> void:
	"""The first `count` instances of `buffer` (`stride` floats each) drawn
	from now, the rest of the MultiMesh's slots sent blank. Nothing is sent
	while nothing was and nothing is drawn."""
	if drawer == null or stride <= 0:
		return
	@warning_ignore("integer_division")
	var most: int = buffer.size() / stride
	count = mini(count, most)
	if count <= 0:
		if shown != 0:
			var on_screen: MultiMesh = current()
			on_screen.visible_instance_count = 0
			on_screen.set_meta(SHOWN_META, 0)
			shown = 0
		return
	_turn = (_turn + 1) % meshes.size()
	var multi: MultiMesh = meshes[_turn]
	var slots: int = slots_for(count, multi.instance_count, most)
	if multi.instance_count != slots:
		multi.instance_count = slots
		resizes += 1
	multi.buffer = _with_blanks(buffer, count, slots, most)
	# Every slot, whatever `count` is: the number drawn stays put.
	multi.visible_instance_count = -1
	multi.set_meta(SHOWN_META, count)
	if drawer.multimesh != multi:
		drawer.multimesh = multi
	shown = count
	sends += 1


func _with_blanks(buffer: PackedFloat32Array, count: int, slots: int, most: int) -> PackedFloat32Array:
	"""`slots` instances: the first `count` of `buffer`, then blank ones."""
	if count >= slots:
		return buffer if slots == most else buffer.slice(0, slots * stride)
	var gap: int = (slots - count) * stride
	if _blank.size() < gap:
		_blank.resize(gap)
		_blank.fill(0.0)
	var sent: PackedFloat32Array = buffer.slice(0, count * stride)
	sent.append_array(_blank if _blank.size() == gap else _blank.slice(0, gap))
	return sent


# =============================================================================
# EVERY SIZE WARMED ON ARRIVAL (0.194.3)
# =============================================================================
#
# The owner's readout, the warrior's Descent after floor 6: five frames of
# 20 to 22 ms of drawing in one second as the keeper cast, "spikes appear x10",
# and hitches at the boss's casts (19%) and volleys. Measured in the container
# (zz/descentbench.gd, floor 7's keeper): candles on or off drew the same (104
# draws either way); what changed mid-fight was the slots - the bullets 64 ->
# 128 -> 256, the spike rings and sparks 64 -> 128 - each a number the browser
# had not drawn before, which is the 20 ms of THE COUNT DRAWN IS THE STALL
# above. The browser keeps the few it has built, so each is paid once, but in
# the middle of a fight.
#
# So a drawer that comes with its area (bullets, spike rings and sparks, the
# horde, the Healer's Run's shots) calls warm_sizes() as it is made: for
# WARM_FRAMES frames it draws one blank copy of itself at each of WARM_SIZES -
# its own mesh, material, texture, layout and light mask, so it is the very
# drawing the fight will ask for, every transform zero so nothing shows. Once
# a session for each look in each area (lit and unlit are drawn differently,
# and an area's lights decide which). Not the effects' particles
# (fxparticles.gd): a kind of those is made at its first use, mid-fight, where
# five sizes at once would be the stall itself.
const WARM_SIZES := [64, 128, 256, 512, 1024]
const WARM_FRAMES := 3
# Looks warmed this session, by look_of() and area.
static var _warmed: Dictionary = {}
# [canvas items, multimeshes] drawn now, and the frames they have left.
var _warm_items: Array[RID] = []
var _warm_multis: Array[RID] = []
var _warm_left: int = 0
var _warm_tree: SceneTree = null


static func look_of(on: MultiMeshInstance2D) -> int:
	"""What makes a drawing a different one to the browser: the shader (by its
	code) or the plain material's blend and light, the mesh's layout, the
	MultiMesh's, a texture or none, lit or not."""
	var multi: MultiMesh = on.multimesh
	var material_key: Variant = 0
	if on.material is ShaderMaterial and (on.material as ShaderMaterial).shader != null:
		material_key = (on.material as ShaderMaterial).shader.code.hash()
	elif on.material is CanvasItemMaterial:
		var plain: CanvasItemMaterial = on.material
		material_key = [plain.blend_mode, plain.light_mode]
	# Which arrays the mesh has (a QuadMesh has no surface_get_format()).
	var mesh_format: int = -1
	if multi != null and multi.mesh != null and multi.mesh.get_surface_count() > 0:
		mesh_format = 0
		var arrays: Array = multi.mesh.surface_get_arrays(0)
		for k in arrays.size():
			if arrays[k] != null:
				mesh_format |= 1 << k
	return hash([material_key, mesh_format, multi.transform_format if multi != null else -1,
		multi.use_colors if multi != null else false, multi.use_custom_data if multi != null else false,
		on.texture != null, on.light_mask != 0])


func warm_sizes() -> int:
	"""Each of WARM_SIZES drawn once, blank, as this drawer will draw it (see
	above). How many were drawn: none for a look already warmed in this area,
	or a drawer not yet on screen (it is warmed when it gets there)."""
	if drawer == null or drawer.multimesh == null or drawer.multimesh.mesh == null:
		return 0
	if not drawer.is_inside_tree():
		if not drawer.tree_entered.is_connected(warm_sizes):
			drawer.tree_entered.connect(warm_sizes, CONNECT_ONE_SHOT | CONNECT_DEFERRED)
		return 0
	var tree: SceneTree = drawer.get_tree()
	var area: String = tree.current_scene.scene_file_path if tree.current_scene != null else ""
	var key: int = hash([look_of(drawer), area])
	if _warmed.has(key):
		return 0
	_warmed[key] = true
	var multi: MultiMesh = drawer.multimesh
	var floats: int = 8 + (4 if multi.use_colors else 0) + (4 if multi.use_custom_data else 0)
	var texture: RID = drawer.texture.get_rid() if drawer.texture != null else RID()
	for size in WARM_SIZES:
		var copy: RID = RenderingServer.multimesh_create()
		RenderingServer.multimesh_set_mesh(copy, multi.mesh.get_rid())
		RenderingServer.multimesh_allocate_data(copy, size, RenderingServer.MULTIMESH_TRANSFORM_2D,
			multi.use_colors, multi.use_custom_data)
		var zeros := PackedFloat32Array()
		zeros.resize(size * floats)
		RenderingServer.multimesh_set_buffer(copy, zeros)
		# Drawn wherever the view is: zero transforms sit at the origin.
		RenderingServer.multimesh_set_custom_aabb(copy, AABB(Vector3(-1.0e6, -1.0e6, -1.0), Vector3(2.0e6, 2.0e6, 2.0)))
		RenderingServer.multimesh_set_physics_interpolated(copy, false)
		var item: RID = RenderingServer.canvas_item_create()
		RenderingServer.canvas_item_set_parent(item, drawer.get_canvas_item())
		RenderingServer.canvas_item_set_light_mask(item, drawer.light_mask)
		if drawer.material != null:
			RenderingServer.canvas_item_set_material(item, drawer.material.get_rid())
		RenderingServer.canvas_item_add_multimesh(item, copy, texture)
		_warm_multis.append(copy)
		_warm_items.append(item)
	_warm_left = WARM_FRAMES
	_warm_tree = tree
	if not tree.process_frame.is_connected(_warm_tick):
		tree.process_frame.connect(_warm_tick)
	return WARM_SIZES.size()


func _warm_tick() -> void:
	_warm_left -= 1
	if _warm_left > 0:
		return
	if _warm_tree != null and _warm_tree.process_frame.is_connected(_warm_tick):
		_warm_tree.process_frame.disconnect(_warm_tick)
	_warm_tree = null
	_free_warm()


func warming() -> int:
	"""How many blank copies are being drawn now (the suite reads it)."""
	return _warm_items.size()


func _free_warm() -> void:
	for item in _warm_items:
		RenderingServer.free_rid(item)
	for copy in _warm_multis:
		RenderingServer.free_rid(copy)
	_warm_items.clear()
	_warm_multis.clear()


func _notification(what: int) -> void:
	# Gone before its frames were up: the copies go with it. Inline - a
	# RefCounted being deleted cannot call its own functions.
	if what == NOTIFICATION_PREDELETE:
		for item in _warm_items:
			RenderingServer.free_rid(item)
		for copy in _warm_multis:
			RenderingServer.free_rid(copy)
