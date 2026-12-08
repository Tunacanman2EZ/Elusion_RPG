# movetool.gd - Move things (0.187.0): the owner drags what stands in an
# area with the mouse - houses, signs, chests, the firepit, trees, flowers -
# and Save writes the new spots into the area's scene file. AND ADDS AND TAKES
# AWAY (0.188.0): Copy, Delete, and a box of every prop to place.
#
# The owner: "i was wondering if i could have the power to move objects like
# houses signs chest or firepit in the game and being able to save after I
# move stuff instead of having to move in in godot just drag and drop with my
# mouse ... like the sims". Then: "having the power to add props to any scene
# would benefit me a lot ... simple things like props should be managable"
# (monsters he places in Godot: the server knows them). Opened from GM panel
# > World > Move things.
#
# ONLY FROM GODOT (F5). Save writes res://scene/<area>.tscn, which only a game
# run from the editor can write - an exported game's res:// is packed and
# read-only. Out of the editor the World tab says so instead of opening this.
#
# WHAT MOVES: every child of the area's ysortworld/props and
# ysortworld/interactables, and the server's signs (signboard.gd), which go
# to the server as they land (PUT, as the sign editor's Move here) - they are
# not in the scene file. NOT what the server keeps the spot of
# (gamedata.json's areas): the levers and the arrival markers; and not the
# doors to other areas (a destination of their own, leavetown.gd, ladder.gd).
# Monsters never stand under props.
#
# ADDING AND TAKING AWAY (0.188.0):
#   Copy (Ctrl+D)   the thing under the mouse, again, carried by the mouse
#                   until a click puts it down (the button: one tile off,
#                   chosen); a copy of anything that moves
#   Delete (Del)    the chosen thing out of the world; Undo puts it back
#   Props           the box (propbox.gd): one of each kind already here, and
#                   every prop scene in the game's folders, with pictures -
#                   pick one, and each click places one more until
#                   right-click or Esc
# A server sign is copied and taken away in its own editor (walk up, E).
#
# SAVE CHANGES ONLY WHAT CHANGED (scenetext.gd). A moved thing's
# `position =` line; a copy's [node] lines copied from its first one's (and
# everything under it), with new unique_ids; a box prop as a new [node] of
# its scene (its [ext_resource] added when the file had none); a deleted
# thing's lines gone, with any resource only it used. Nothing else in the
# file is touched. Godot then asks to Reload the scene: yes. The game's own
# copy of the scene is read again too, so leaving and coming back shows it
# all without a restart. After a Save, Undo starts again from there.
#
# A TILE AT A TIME: a drag moves a thing in whole ground tiles (16 px in
# town) from where it stood, so what was lined up stays lined up; Shift, to
# the pixel. A box prop lands on the tile grid. Ctrl+Z takes back the last
# change; Esc mid-drag (or right-click) puts it back where it was picked up;
# Ctrl+S saves.
#
# THE WORLD HOLDS STILL UNDER IT: a sheet over the whole screen takes every
# click, so picking a thing up never swings a weapon (player.gd only reads
# clicks no window took). The keyboard still walks, to reach far things.
extends CanvasLayer


const THEME := preload("res://assets/themes/rpg_ui_theme.tres")
const SignEditor := preload("res://src/ui/owner/signeditor.gd")
const SceneText := preload("res://src/ui/owner/scenetext.gd")
const PropBox := preload("res://src/ui/owner/propbox.gd")

# Above the sign editor (60): the bar is the one thing to click while moving.
const LAYER := 70
const GROUP := &"movetool"
const SIGN_META := &"sign_id"
const SIGN_PATH := "/api/world/signs"
# On a thing made here and not saved yet: how Save writes it -
# {"copy": the path of the thing in the file it copies} or {"scene": a prop
# scene's res:// path}.
const MADE_META := &"move_made"
# Where an area's things stand.
const LISTS := ["ysortworld/props", "ysortworld/interactables"]
# Where a box prop goes.
const PROPS := "ysortworld/props"
# A door to another area: these name where it goes.
const DOOR_KEYS := ["destination_scene", "destination_scene_path", "target_spawn_id"]
# The ground's tile when an area has no tile set to ask.
const TILE := 16.0
# A thing with nothing drawn and no shape is this big around its spot.
const BARE := 16.0
# A new thing in the mouse's hand, see-through till it is put down.
const CARRIED_ALPHA := 0.6
const GOLD := Color(0.929, 0.729, 0.302)
const QUIET := Color(0.55, 0.51, 0.45)
const SAY_GOOD := Color(0.55, 0.85, 0.5)
const SAY_BAD := Color(0.95, 0.45, 0.35)
const SAY_NOTE := Color(0.8, 0.78, 0.72)
const AMBER := Color(0.95, 0.75, 0.3)
# Changed and not saved yet: a thin green edge, so the owner sees what changed.
const MOVED_EDGE := Color(0.55, 0.85, 0.5, 0.7)
const HOVER_EDGE := Color(0.929, 0.729, 0.302, 0.55)
const TAG_GROUND := Color(0.08, 0.07, 0.06, 0.88)
const HINT := "Drag: a tile at a time (Shift: to the pixel)  -  Ctrl+D: copy  -  Del: delete  -  Ctrl+Z: undo  -  Ctrl+S: save"

# The area being changed: the scene the owner stands in. Set before adding.
var area: Node = null
# Its scene file, which Save writes. THE SUITE'S SEAM: a copy.
var scene_path: String = ""
var grid: float = TILE
# Where each thing in the file stands there, by thing, once touched. A
# server sign is never here: it is saved as it lands.
var home: Dictionary = {}
# Things made here (Copy, the box) and not saved: they carry MADE_META.
var added: Array = []
# Things taken away and not saved: {"thing", "parent", "index"}. Kept, out
# of the tree, so Undo (or Done) can put them back.
var gone: Array = []
# Every change, oldest first: {"kind": "move", "thing", "from", "to"},
# {"kind": "add", "thing"}, {"kind": "delete", "thing", "parent", "index"}.
var undo: Array = []
var hovered: Node2D = null
# The thing last picked up: what Copy and Delete act on.
var chosen: Node2D = null
var dragging: Node2D = null
var drag_from: Vector2 = Vector2.ZERO
var press_at: Vector2 = Vector2.ZERO
# A new thing following the mouse until a click puts it down (not a press-
# and-drag): a Ctrl+D copy, or the box's.
var carrying: bool = false
# The box's pick, placed again after each click: a recipe (MADE_META's) and
# its name.
var holding: Dictionary = {}
# Done pressed once with changes not saved; a second Done puts them back.
var leaving: bool = false
# THE SUITE'S SEAM: (path, body) -> an Api-shaped answer, for a server sign.
var send: Callable = Callable()

var sheet: Control = null
var bar: PanelContainer = null
var box: Control = null
var where_label: Label = null
var count_label: Label = null
var status_label: Label = null
var copy_button: Button = null
var delete_button: Button = null
var props_button: Button = null
var save_button: Button = null
var undo_button: Button = null
var done_button: Button = null


func _init() -> void:
	layer = LAYER
	name = "movetool"
	_build()


func _ready() -> void:
	add_to_group(GROUP)
	if area == null:
		area = get_parent()
	if scene_path == "" and area != null:
		scene_path = area.scene_file_path
	grid = grid_of(area)
	if not send.is_valid():
		send = _put
	where_label.text = "in %s" % scene_path.get_file()
	# Room inside the bar's edge: the theme's panel sits tight to its words.
	var look: StyleBox = bar.get_theme_stylebox(&"panel")
	if look != null:
		look = look.duplicate() as StyleBox
		look.content_margin_left = 14.0
		look.content_margin_right = 14.0
		look.content_margin_top = 8.0
		look.content_margin_bottom = 8.0
		bar.add_theme_stylebox_override(&"panel", look)
	_paint()


func _process(_delta: float) -> void:
	if hovered != null and not is_instance_valid(hovered):
		hovered = null
	if chosen != null and not is_instance_valid(chosen):
		chosen = null
	if dragging != null and not is_instance_valid(dragging):
		dragging = null
		carrying = false
	# The camera follows the owner, so the outlines are drawn again each frame.
	sheet.queue_redraw()


func _notification(what: int) -> void:
	# Things taken away and never put back are nobody's: freed with the tool
	# (the area left with them unsaved, or saved without them).
	if what == NOTIFICATION_PREDELETE:
		for entry in gone:
			var thing: Variant = (entry as Dictionary).get("thing")
			if is_instance_valid(thing) and not (thing as Node).is_inside_tree():
				(thing as Node).free()
		gone.clear()


# =============================================================================
# WHAT CAN MOVE, AND WHERE IT IS
# =============================================================================

static func refusal(is_owner: bool, in_editor: bool, area_node: Node) -> String:
	"""Why Move things cannot open here, or "" when it can."""
	if not is_owner:
		return "Only the owner can move things."
	if not in_editor:
		return "Run the game from Godot (F5) to move things - only there can Save write the scene."
	if area_node == null or area_node.scene_file_path == "" or things_in(area_node).is_empty():
		return "Nothing here can be moved."
	return ""


static func movable(node: Node) -> bool:
	"""A thing the owner may move: drawn in the world, and not something the
	server keeps the spot of or a door to another area."""
	if not node is Node2D:
		return false
	var low: String = str(node.name).to_lower()
	if low.contains("arrival") or low.begins_with("lever"):
		return false
	for key in DOOR_KEYS:
		if key in node:
			return false
	return true


static func things_in(area_node: Node) -> Array[Node2D]:
	"""Everything in `area_node` the owner can pick up."""
	var found: Array[Node2D] = []
	if area_node == null:
		return found
	for list_path in LISTS:
		var list: Node = area_node.get_node_or_null(NodePath(list_path))
		if list == null:
			continue
		for child in list.get_children():
			if movable(child):
				found.append(child as Node2D)
	var board: Node = area_node.find_child("signboard", true, false)
	if board != null:
		for child in board.get_children():
			if child is Node2D and child.has_meta(SIGN_META):
				found.append(child as Node2D)
	return found


static func grid_of(area_node: Node) -> float:
	"""The area's ground tile: a drag's step."""
	var ground: TileMapLayer = area_node.get_node_or_null(^"ground") as TileMapLayer if area_node != null else null
	if ground != null and ground.tile_set != null:
		return float(ground.tile_set.tile_size.x)
	return TILE


static func rect_of(thing: Node2D) -> Rect2:
	"""Where `thing` is drawn, in the world: every sprite in it; with none,
	its shapes; with neither, a small square around its spot."""
	var parts: Array[Node] = [thing]
	parts.append_array(thing.find_children("*", "", true, false))
	for pass_number in 2:
		var bounds := Rect2()
		var any: bool = false
		for part in parts:
			var r: Rect2 = _drawn_rect(part) if pass_number == 0 else _shape_rect(part)
			if r.size == Vector2.ZERO:
				continue
			bounds = r if not any else bounds.merge(r)
			any = true
		if any:
			return bounds
	return Rect2(thing.global_position - Vector2(BARE, BARE) * 0.5, Vector2(BARE, BARE))


static func _drawn_rect(part: Node) -> Rect2:
	if not part is CanvasItem or not (part as CanvasItem).is_visible_in_tree():
		return Rect2()
	if part is Sprite2D and (part as Sprite2D).texture != null:
		var sprite := part as Sprite2D
		return sprite.get_global_transform() * sprite.get_rect()
	if part is AnimatedSprite2D:
		var moving := part as AnimatedSprite2D
		if moving.sprite_frames == null or not moving.sprite_frames.has_animation(moving.animation):
			return Rect2()
		if moving.sprite_frames.get_frame_count(moving.animation) == 0:
			return Rect2()
		var frame: Texture2D = moving.sprite_frames.get_frame_texture(moving.animation, moving.frame)
		if frame == null:
			return Rect2()
		var size: Vector2 = frame.get_size()
		var at: Vector2 = moving.offset - (size * 0.5 if moving.centered else Vector2.ZERO)
		return moving.get_global_transform() * Rect2(at, size)
	return Rect2()


static func _shape_rect(part: Node) -> Rect2:
	if part is CollisionShape2D and (part as CollisionShape2D).shape != null:
		var shape := part as CollisionShape2D
		return shape.get_global_transform() * shape.shape.get_rect()
	if part is CollisionPolygon2D and (part as CollisionPolygon2D).polygon.size() > 0:
		var poly := part as CollisionPolygon2D
		var r := Rect2(poly.polygon[0], Vector2.ZERO)
		for point in poly.polygon:
			r = r.expand(point)
		return poly.get_global_transform() * r
	return Rect2()


static func solid_at(thing: Node2D, world: Vector2) -> bool:
	"""A drawn pixel of `thing` under `world`, not just its rectangle - so the
	flower in front of a tree's empty corner is the one picked up."""
	var parts: Array[Node] = [thing]
	parts.append_array(thing.find_children("*", "Sprite2D", true, false))
	for part in parts:
		var sprite := part as Sprite2D
		if sprite == null or sprite.texture == null or not sprite.is_visible_in_tree():
			continue
		var local: Vector2 = sprite.to_local(world)
		if sprite.get_rect().has_point(local) and sprite.is_pixel_opaque(local):
			return true
	return false


func thing_at(world: Vector2) -> Node2D:
	"""What the mouse is on: a drawn pixel beats an empty corner; between two
	drawn ones, the one in front (lower on the screen, drawn later); between
	two corners, the smaller thing."""
	var best: Node2D = null
	var best_solid: bool = false
	var best_y: float = -INF
	var best_size: float = INF
	for thing in things_in(area):
		if not thing.is_visible_in_tree():
			continue
		var r: Rect2 = rect_of(thing)
		if not r.has_point(world):
			continue
		var solid: bool = solid_at(thing, world)
		var y: float = thing.global_position.y
		var size: float = r.get_area()
		var better: bool = best == null
		if not better:
			if solid != best_solid:
				better = solid
			elif solid:
				better = y >= best_y
			else:
				better = size < best_size
		if better:
			best = thing
			best_solid = solid
			best_y = y
			best_size = size
	return best


# For the box (propbox.gd), which cannot preload this script back.
func area_things() -> Array[Node2D]:
	return things_in(area)


func can_move(node: Node) -> bool:
	return movable(node)


func rect_for(node: Node2D) -> Rect2:
	return rect_of(node)


func plain_name(called: String) -> String:
	return base_name(called)


func to_world(screen: Vector2) -> Vector2:
	return get_viewport().get_canvas_transform().affine_inverse() * screen


func to_screen_rect(world_rect: Rect2) -> Rect2:
	return get_viewport().get_canvas_transform() * world_rect


func mouse_world() -> Vector2:
	return to_world(sheet.get_local_mouse_position())


# =============================================================================
# PICKING UP, DRAGGING, PUTTING DOWN
# =============================================================================

func pick(thing: Node2D, world: Vector2) -> void:
	if thing == null:
		return
	dragging = thing
	hovered = thing
	chosen = thing
	press_at = world
	drag_from = thing.position
	leaving = false
	if not thing.has_meta(SIGN_META) and not thing.has_meta(MADE_META) and not home.has(thing):
		home[thing] = thing.position


func drag_to(world: Vector2, free: bool) -> void:
	"""Where the mouse is now: whole tiles from where it was picked up, or
	whole pixels with Shift."""
	if dragging == null or not is_instance_valid(dragging):
		dragging = null
		return
	var step: Vector2 = world - press_at
	step = step.round() if free else (step / grid).round() * grid
	var parent: Node2D = dragging.get_parent() as Node2D
	if parent != null:
		step = parent.global_transform.affine_inverse().basis_xform(step)
	dragging.position = drag_from + step
	dragging.reset_physics_interpolation()


func drop() -> void:
	var thing: Node2D = dragging
	var was_carried: bool = carrying
	dragging = null
	carrying = false
	if thing == null or not is_instance_valid(thing):
		_paint()
		return
	if was_carried:
		# A new thing put down: solid again, and one change to undo.
		thing.modulate.a = 1.0
		undo.append({"kind": "add", "thing": thing})
		chosen = thing
		if not holding.is_empty():
			_take_from_box(mouse_world())
	elif thing.position != drag_from:
		undo.append({"kind": "move", "thing": thing, "from": drag_from, "to": thing.position})
		if thing.has_meta(SIGN_META):
			_tell_server(thing)
	_paint()


func put_back() -> void:
	"""Esc mid-drag: back where it was picked up. A new thing still in the
	hand is not put down at all."""
	if carrying:
		_drop_carried()
		return
	if dragging != null and is_instance_valid(dragging):
		dragging.position = drag_from
		dragging.reset_physics_interpolation()
	dragging = null
	_paint()


func _drop_carried() -> void:
	"""The new thing in the hand, gone, and the box's pick let go."""
	var thing: Node2D = dragging
	dragging = null
	carrying = false
	holding = {}
	if thing != null and is_instance_valid(thing):
		added.erase(thing)
		thing.queue_free()
	if box != null:
		box.call(&"show_held", "")
	_paint()


func take_back() -> void:
	"""Undo: the last change, taken back - a move, a new thing, a deletion."""
	if dragging != null:
		put_back()
		return
	while not undo.is_empty():
		var last: Dictionary = undo.pop_back()
		var thing: Variant = last.get("thing")
		if not is_instance_valid(thing):
			continue
		match str(last.get("kind", "move")):
			"add":
				added.erase(thing)
				if chosen == thing:
					chosen = null
				(thing as Node).queue_free()
			"delete":
				var parent: Node = last.get("parent")
				if not is_instance_valid(parent):
					continue
				parent.add_child(thing as Node)
				parent.move_child(thing as Node, mini(int(last.get("index", 0)), parent.get_child_count() - 1))
				(thing as Node2D).reset_physics_interpolation()
				gone = gone.filter(func(e: Dictionary) -> bool: return e.get("thing") != thing)
			_:
				(thing as Node2D).position = last.get("from")
				(thing as Node2D).reset_physics_interpolation()
				if (thing as Node2D).has_meta(SIGN_META):
					_tell_server(thing as Node2D)
		break
	leaving = false
	_paint()


# =============================================================================
# COPY, DELETE, AND THE BOX
# =============================================================================

func copy_thing(thing: Node2D, carry: bool) -> Node2D:
	"""`thing` again: carried by the mouse (Ctrl+D), or one tile off it and
	chosen (the button). Null, and why on the bar, when it cannot be."""
	if thing == null or not is_instance_valid(thing):
		_say("Point at something, or pick it up, to copy it.", SAY_NOTE)
		return null
	if thing.has_meta(SIGN_META):
		_say("A server sign is copied in its own editor: walk up to it and press E.", SAY_NOTE)
		return null
	var recipe: Dictionary = made_from(thing)
	var copy: Node2D = thing.duplicate() as Node2D
	copy.name = free_name(thing.get_parent(), base_name(str(thing.name)))
	copy.set_meta(MADE_META, recipe)
	thing.get_parent().add_child(copy)
	copy.position = thing.position + Vector2(grid, grid)
	copy.reset_physics_interpolation()
	added.append(copy)
	leaving = false
	if carry:
		_carry(copy, mouse_world())
	else:
		undo.append({"kind": "add", "thing": copy})
		chosen = copy
	_say("A copy of %s. Save writes it into the scene." % str(thing.name), SAY_NOTE)
	_paint()
	return copy


func delete_thing(thing: Node2D) -> bool:
	"""`thing` out of the world till Save (or Undo, or Done) - kept, not freed."""
	if thing == null or not is_instance_valid(thing):
		_say("Pick something up first, then Delete.", SAY_NOTE)
		return false
	if thing.has_meta(SIGN_META):
		_say("A server sign is taken away in its own editor: walk up to it and press E.", SAY_NOTE)
		return false
	if dragging == thing:
		put_back()
		if not is_instance_valid(thing):
			return false
	var parent: Node = thing.get_parent()
	var index: int = thing.get_index()
	parent.remove_child(thing)
	gone.append({"thing": thing, "parent": parent, "index": index})
	undo.append({"kind": "delete", "thing": thing, "parent": parent, "index": index})
	if chosen == thing:
		chosen = null
	if hovered == thing:
		hovered = null
	leaving = false
	_say("%s taken away. Undo puts it back; Save makes it so." % str(thing.name), SAY_NOTE)
	_paint()
	return true


func hold(recipe: Dictionary, called: String) -> void:
	"""The box's pick: a new one in the hand now, and another after each
	click, until right-click or Esc."""
	if carrying:
		_drop_carried()
	holding = recipe.duplicate()
	holding["called"] = called
	_take_from_box(mouse_world())
	if box != null:
		box.call(&"show_held", called)


func _take_from_box(world: Vector2) -> void:
	var fresh: Node2D = make(holding)
	if fresh == null:
		holding = {}
		if box != null:
			box.call(&"show_held", "")
		return
	var parent: Node2D = fresh.get_parent() as Node2D
	var local: Vector2 = parent.to_local(world) if parent != null else world
	fresh.position = (local / grid).round() * grid
	fresh.reset_physics_interpolation()
	_carry(fresh, world)
	_say("Placing %s - click to put one down, again for another; right-click or Esc stops." % str(holding.get("called", "")), SAY_NOTE)


func make(recipe: Dictionary) -> Node2D:
	"""A new thing from a recipe, in the area and counted as added; null when
	the recipe's scene or source is gone."""
	var fresh: Node2D = null
	var parent: Node = null
	if recipe.has("scene"):
		var packed: PackedScene = load(str(recipe["scene"])) as PackedScene
		fresh = packed.instantiate() as Node2D if packed != null else null
		parent = area.get_node_or_null(PROPS) if area != null else null
		if parent == null and area != null:
			parent = area.get_node_or_null(NodePath(LISTS[1]))
		if fresh != null:
			fresh.name = free_name(parent, base_name(str(recipe["scene"]).get_file().get_basename()))
	elif recipe.has("copy"):
		var source: Node2D = area.get_node_or_null(NodePath(str(recipe["copy"]))) as Node2D if area != null else null
		if source != null:
			fresh = source.duplicate() as Node2D
			parent = source.get_parent()
			fresh.name = free_name(parent, base_name(str(source.name)))
	if fresh == null or parent == null:
		if fresh != null:
			fresh.free()
		_say("That one cannot be made here.", SAY_BAD)
		return null
	fresh.set_meta(MADE_META, {"scene": recipe["scene"]} if recipe.has("scene") else {"copy": recipe["copy"]})
	parent.add_child(fresh)
	added.append(fresh)
	leaving = false
	return fresh


func _carry(thing: Node2D, world: Vector2) -> void:
	dragging = thing
	carrying = true
	press_at = world
	drag_from = thing.position
	thing.modulate.a = CARRIED_ALPHA
	_paint()


func made_from(thing: Node2D) -> Dictionary:
	"""How Save writes a copy of `thing`: its own recipe when it is new, else a
	copy of its lines in the file."""
	if thing.has_meta(MADE_META):
		return (thing.get_meta(MADE_META) as Dictionary).duplicate()
	return {"copy": str(area.get_path_to(thing))}


static func base_name(called: String) -> String:
	"""A name with its number off: "pillar5" -> "pillar"."""
	var end: int = called.length()
	while end > 1 and called[end - 1].is_valid_int():
		end -= 1
	return called.substr(0, end)


func free_name(parent: Node, base: String) -> String:
	"""`base` with the next number no child here - nor in the file, nor taken
	away and not saved - has."""
	var taken: Dictionary = {}
	if parent != null:
		for child in parent.get_children():
			taken[str(child.name)] = true
	for entry in gone:
		var thing: Variant = (entry as Dictionary).get("thing")
		if is_instance_valid(thing):
			taken[str((thing as Node).name)] = true
	if parent != null and area != null and scene_path != "":
		var file := SceneText.new()
		file.read(FileAccess.get_file_as_string(scene_path))
		for called in file.names_under(str(area.get_path_to(parent))):
			taken[str(called)] = true
	var n: int = 2
	while taken.has("%s%d" % [base, n]):
		n += 1
	return "%s%d" % [base, n]


# =============================================================================
# WHAT IS NOT SAVED
# =============================================================================

func moved() -> Array[Node2D]:
	"""Things of the file standing somewhere other than the file says."""
	var list: Array[Node2D] = []
	for thing in home.keys():
		if is_instance_valid(thing) and (thing as Node).is_inside_tree() and not added.has(thing) \
				and (thing as Node2D).position != home[thing]:
			list.append(thing as Node2D)
	return list


func made() -> Array[Node2D]:
	"""Things made here, standing in the world, not saved."""
	var list: Array[Node2D] = []
	for thing in added:
		if is_instance_valid(thing) and (thing as Node).is_inside_tree() and not (carrying and thing == dragging):
			list.append(thing as Node2D)
	return list


func taken_away() -> Array:
	"""Things of the file taken away and not saved: {"thing", "parent", "index"}."""
	var list: Array = []
	for entry in gone:
		var thing: Variant = (entry as Dictionary).get("thing")
		if is_instance_valid(thing) and not added.has(thing):
			list.append(entry)
	return list


func changes() -> int:
	return moved().size() + made().size() + taken_away().size()


func _tell_server(thing: Node2D) -> void:
	var id: int = int(thing.get_meta(SIGN_META))
	var at: Vector2 = thing.global_position
	_say("Sign %d: telling the server..." % id, SAY_NOTE)
	var res: Dictionary = await send.call("%s/%d" % [SIGN_PATH, id], {"x": at.x, "y": at.y})
	if not is_inside_tree():
		return
	if res.get("ok", false):
		_say("Sign %d moved - saved on the server; everyone sees it within about 10 seconds." % id, SAY_GOOD)
		var board: Node = area.find_child("signboard", true, false) if area != null else null
		if board != null and board.has_method(&"refresh"):
			board.call(&"refresh")
	else:
		_say("The server did not take sign %d's move - it goes back on the next refresh." % id, SAY_BAD)


func _put(path: String, body: Dictionary) -> Dictionary:
	return await Api.put(path, body)


# =============================================================================
# SAVING INTO THE SCENE FILE
# =============================================================================

func save() -> bool:
	"""Every change into the scene file. True when written."""
	if dragging != null:
		put_back()
	var moving: Array[Node2D] = moved()
	var making: Array[Node2D] = made()
	var taking: Array = taken_away()
	if moving.is_empty() and making.is_empty() and taking.is_empty():
		_say("Nothing changed yet - nothing to save.", SAY_NOTE)
		return false
	var text: String = FileAccess.get_file_as_string(scene_path)
	if text == "":
		_say("Could not read %s." % scene_path.get_file(), SAY_BAD)
		return false
	var file := SceneText.new()
	file.read(text)
	var missing: Array = []
	var wrote_made: Array = []
	# New things first, while what they copy is still in the file as it was.
	for thing in making:
		var recipe: Dictionary = thing.get_meta(MADE_META)
		var parent_path: String = str(area.get_path_to(thing.get_parent()))
		var at_path: String = ""
		if recipe.has("scene"):
			var scene: String = str(recipe["scene"])
			var uid: int = ResourceLoader.get_resource_uid(scene)
			at_path = file.add_instance(parent_path, str(thing.name), scene,
				ResourceUID.id_to_text(uid) if uid != ResourceUID.INVALID_ID else "", thing.position)
		else:
			at_path = file.copy(str(recipe["copy"]), str(thing.name), thing.position)
		if at_path == "":
			missing.append(str(thing.name))
		else:
			wrote_made.append(thing)
	var wrote_moved: Array = []
	for thing in moving:
		if file.set_position(str(area.get_path_to(thing)), thing.position):
			wrote_moved.append(thing)
		else:
			missing.append(str(thing.name))
	var wrote_gone: Array = []
	for entry in taking:
		var thing: Node = entry.get("thing")
		var parent: Node = entry.get("parent")
		if is_instance_valid(parent) and file.remove(str(area.get_path_to(parent)) + "/" + str(thing.name)):
			wrote_gone.append(entry)
		else:
			missing.append(str(thing.name))
	if wrote_made.is_empty() and wrote_moved.is_empty() and wrote_gone.is_empty():
		_say("None of it is in %s - change it in Godot." % scene_path.get_file(), SAY_BAD)
		return false
	var out := FileAccess.open(scene_path, FileAccess.WRITE)
	if out == null:
		_say("Could not write %s (error %d)." % [scene_path.get_file(), FileAccess.get_open_error()], SAY_BAD)
		return false
	out.store_string(file.text())
	out.close()
	# What is saved is the file's now: new things are its own, the moved
	# stand at home, the taken-away are freed, and Undo starts again here.
	for thing in wrote_made:
		thing.remove_meta(MADE_META)
		added.erase(thing)
		home[thing] = thing.position
	for thing in wrote_moved:
		home[thing] = thing.position
	for entry in wrote_gone:
		gone.erase(entry)
		(entry.get("thing") as Node).free()
	undo.clear()
	leaving = false
	_read_scene_again()
	var parts: PackedStringArray = PackedStringArray()
	if not wrote_moved.is_empty():
		parts.append("%d moved" % wrote_moved.size())
	if not wrote_made.is_empty():
		parts.append("%d added" % wrote_made.size())
	if not wrote_gone.is_empty():
		parts.append("%d taken away" % wrote_gone.size())
	var said: String = "Saved %s in %s. In Godot, press Reload when it asks." % [", ".join(parts), scene_path.get_file()]
	if not missing.is_empty():
		said += " Not in the file, so not saved: %s." % ", ".join(PackedStringArray(missing))
	if area != null and not area.find_children("*", "NavigationRegion2D", true, false).is_empty():
		said += " This area has a walking map: in Godot, select its NavigationRegion2D and Bake it."
	_say(said, SAY_GOOD if missing.is_empty() else SAY_BAD)
	_paint()
	return true


static func retext(text: String, moves: Array) -> Dictionary:
	"""`text` (a .tscn) with each move's position line written: moves are
	{"name", "parent", "at"} (parent as the file says it, "." for the root's
	children). Returns {"text", "saved": the moves written, "missing": the
	names not found}."""
	var file := SceneText.new()
	file.read(text)
	var saved: Array = []
	var missing: Array = []
	for move in moves:
		var parent: String = str(move.get("parent", ""))
		var called: String = str(move.get("name", ""))
		if file.set_position(called if parent == "." else parent + "/" + called, move.get("at")):
			saved.append(move)
		else:
			missing.append(called)
	return {"text": file.text(), "saved": saved, "missing": missing}


static func vector_text(v: Vector2) -> String:
	return SceneText.vector_text(v)


static func number_text(n: float) -> String:
	return SceneText.number_text(n)


func _read_scene_again() -> void:
	"""The game keeps the area's scene once loaded (AreaRegistry); read it again
	so the next visit is the saved one."""
	if scene_path.begins_with("res://") and ResourceLoader.has_cached(scene_path):
		ResourceLoader.load(scene_path, "", ResourceLoader.CACHE_MODE_REPLACE)


# =============================================================================
# DONE
# =============================================================================

func done() -> void:
	"""Close. With changes not saved, the first press says so; the second puts
	it all back as the file has it."""
	if dragging != null:
		put_back()
	var count: int = changes()
	if count > 0 and not leaving:
		leaving = true
		_say("%d not saved: Save them, or press Done again to put it all back." % count, SAY_BAD)
		_paint()
		return
	for thing in moved():
		thing.position = home[thing]
		thing.reset_physics_interpolation()
	for thing in added:
		if is_instance_valid(thing):
			(thing as Node).queue_free()
	added.clear()
	for i in range(gone.size() - 1, -1, -1):
		var entry: Dictionary = gone[i]
		var parent: Node = entry.get("parent")
		var thing: Node = entry.get("thing")
		if is_instance_valid(parent) and is_instance_valid(thing):
			parent.add_child(thing)
			parent.move_child(thing, mini(int(entry.get("index", 0)), parent.get_child_count() - 1))
	gone.clear()
	queue_free()


# =============================================================================
# THE SHEET AND THE BAR
# =============================================================================

func _build() -> void:
	sheet = Control.new()
	sheet.name = "sheet"
	sheet.set_anchors_preset(Control.PRESET_FULL_RECT)
	sheet.mouse_filter = Control.MOUSE_FILTER_STOP
	sheet.gui_input.connect(_on_sheet_input)
	sheet.draw.connect(_draw_sheet)
	add_child(sheet)

	bar = PanelContainer.new()
	bar.name = "bar"
	bar.theme = THEME
	bar.mouse_filter = Control.MOUSE_FILTER_STOP
	bar.set_anchors_preset(Control.PRESET_CENTER_TOP)
	bar.grow_horizontal = Control.GROW_DIRECTION_BOTH
	bar.offset_top = 10.0
	add_child(bar)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 4)
	bar.add_child(rows)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	rows.add_child(row)
	var names := VBoxContainer.new()
	names.add_theme_constant_override("separation", 0)
	row.add_child(names)
	_words(names, "Move things", 17, GOLD)
	where_label = _words(names, "", 11, QUIET)
	count_label = _words(row, "", 14, SAY_NOTE)
	count_label.name = "count"
	count_label.custom_minimum_size = Vector2(150.0, 0.0)
	count_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	count_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	copy_button = _button(row, "Copy", "Copy what you picked up, one tile off (Ctrl+D copies what the mouse is on)", _on_copy_pressed)
	copy_button.name = "copy"
	delete_button = _button(row, "Delete", "Take away what you picked up (Del) - Undo puts it back", _on_delete_pressed)
	delete_button.name = "delete"
	props_button = _button(row, "Props", "Every prop to place: what is here, and the game's own", _on_props_pressed)
	props_button.name = "props"
	props_button.toggle_mode = true
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(6.0, 0.0)
	row.add_child(gap)
	save_button = _button(row, "Save", "Write every change into the scene file (Ctrl+S)", save)
	save_button.name = "save"
	SignEditor._dress(save_button, Color(0.6, 0.44, 0.14), Color(0.95, 0.78, 0.4), Color(0.12, 0.08, 0.03))
	undo_button = _button(row, "Undo", "Take back the last change (Ctrl+Z)", take_back)
	undo_button.name = "undo"
	done_button = _button(row, "Done", "Stop moving things", done)
	done_button.name = "done"
	_words(rows, HINT, 11, QUIET)
	status_label = _words(rows, "", 12, SAY_NOTE)
	status_label.name = "status"
	status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status_label.custom_minimum_size = Vector2(560.0, 0.0)
	status_label.visible = false


func _words(where: Control, said: String, font_size: int, colour: Color) -> Label:
	var label := Label.new()
	label.text = said
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", colour)
	where.add_child(label)
	return label


func _button(row: HBoxContainer, words: String, hint: String, pressed: Callable) -> Button:
	var b := Button.new()
	b.text = words
	b.tooltip_text = hint
	b.focus_mode = Control.FOCUS_NONE
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.pressed.connect(pressed)
	row.add_child(b)
	return b


func _on_copy_pressed() -> void:
	copy_thing(chosen, false)


func _on_delete_pressed() -> void:
	delete_thing(chosen)


func _on_props_pressed() -> void:
	show_box(props_button.button_pressed)


func show_box(on: bool) -> void:
	"""The box of props, opened (built the first time) or closed."""
	if on and box == null:
		box = PropBox.new()
		box.set("tool", self)
		add_child(box)
	if box != null:
		box.visible = on
	if props_button.button_pressed != on:
		props_button.set_pressed_no_signal(on)
	if not on and carrying and not holding.is_empty():
		_drop_carried()


func _paint() -> void:
	"""The count and the buttons, as things stand."""
	var count: int = changes()
	count_label.text = ("Nothing changed yet" if home.is_empty() and undo.is_empty() else "All saved") if count == 0 \
		else ("1 change, not saved" if count == 1 else "%d changes, not saved" % count)
	count_label.add_theme_color_override("font_color", AMBER if count > 0 else SAY_NOTE)
	save_button.disabled = count == 0
	undo_button.disabled = undo.is_empty() and dragging == null
	var can: bool = chosen != null and is_instance_valid(chosen) and not chosen.has_meta(SIGN_META)
	copy_button.disabled = not can
	delete_button.disabled = not can
	sheet.mouse_default_cursor_shape = Control.CURSOR_MOVE if hovered != null or carrying else Control.CURSOR_ARROW
	sheet.queue_redraw()


func _say(words: String, colour: Color) -> void:
	status_label.text = words
	status_label.visible = words != ""
	status_label.add_theme_color_override("font_color", colour)


func _hover(thing: Node2D) -> void:
	if thing == hovered:
		return
	hovered = thing
	_paint()


func _on_sheet_input(event: InputEvent) -> void:
	var motion := event as InputEventMouseMotion
	if motion != null:
		var world: Vector2 = to_world(motion.position)
		if dragging != null:
			drag_to(world, motion.shift_pressed)
		else:
			_hover(thing_at(world))
		return
	var click := event as InputEventMouseButton
	if click == null:
		return
	if click.button_index == MOUSE_BUTTON_LEFT:
		if click.pressed:
			if carrying:
				drop()
				return
			var world: Vector2 = to_world(click.position)
			var thing: Node2D = thing_at(world)
			if thing != null:
				pick(thing, world)
			else:
				chosen = null
			_paint()
		elif dragging != null and not carrying:
			drop()
	elif click.button_index == MOUSE_BUTTON_RIGHT and click.pressed and dragging != null:
		put_back()


func _input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	# Typing in the box's search is the search's.
	var typing: Control = get_viewport().gui_get_focus_owner()
	if typing is LineEdit and key.keycode != KEY_ESCAPE:
		return
	if key.keycode == KEY_ESCAPE:
		if typing is LineEdit:
			typing.release_focus()
		elif dragging != null:
			put_back()
		else:
			done()
		get_viewport().set_input_as_handled()
	elif key.ctrl_pressed and key.keycode == KEY_Z:
		take_back()
		get_viewport().set_input_as_handled()
	elif key.ctrl_pressed and key.keycode == KEY_S:
		save()
		get_viewport().set_input_as_handled()
	elif key.ctrl_pressed and key.keycode == KEY_D:
		if not carrying:
			copy_thing(hovered if hovered != null else chosen, true)
		get_viewport().set_input_as_handled()
	elif key.keycode == KEY_DELETE and not carrying:
		delete_thing(chosen if chosen != null else hovered)
		get_viewport().set_input_as_handled()


func _tag(thing: Node2D) -> String:
	var called: String = "Sign %d (server)" % int(thing.get_meta(SIGN_META)) if thing.has_meta(SIGN_META) \
		else str(thing.name)
	if thing == dragging:
		return "%s   %s, %s" % [called, number_text(thing.position.x), number_text(thing.position.y)]
	return called


func _draw_sheet() -> void:
	for thing in moved() + made():
		if thing != hovered and thing != dragging and thing != chosen:
			_outline(thing, MOVED_EDGE, 1.0, "")
	if hovered != null and is_instance_valid(hovered) and hovered != chosen and hovered != dragging:
		_outline(hovered, HOVER_EDGE, 1.0, str(hovered.name) if chosen == null else "")
	var lit: Node2D = dragging if dragging != null else chosen
	if lit != null and is_instance_valid(lit) and lit.is_inside_tree():
		_outline(lit, GOLD, 2.0, _tag(lit))


func _outline(thing: Node2D, colour: Color, width: float, tag: String) -> void:
	var r: Rect2 = to_screen_rect(rect_of(thing)).grow(2.0)
	sheet.draw_rect(r, colour, false, width)
	if tag == "":
		return
	var font: Font = sheet.get_theme_default_font()
	var font_size: int = 13
	var size: Vector2 = font.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
	var at := Vector2(r.position.x, r.position.y - 8.0)
	# Off the top of the screen, or under the bar: below the thing instead.
	if at.y - size.y < bar.get_rect().end.y + 4.0:
		at.y = r.end.y + size.y + 6.0
	sheet.draw_rect(Rect2(at.x - 5.0, at.y - size.y, size.x + 10.0, size.y + 6.0), TAG_GROUND)
	sheet.draw_string(font, at, tag, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, GOLD)
