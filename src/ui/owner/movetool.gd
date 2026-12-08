# movetool.gd - Move things (0.187.0): the owner drags what stands in an
# area with the mouse - houses, signs, chests, the firepit, trees, flowers -
# and Save writes the new spots into the area's scene file.
#
# The owner: "i was wondering if i could have the power to move objects like
# houses signs chest or firepit in the game and being able to save after I
# move stuff instead of having to move in in godot just drag and drop with my
# mouse ... like the sims". Opened from GM panel > World > Move things.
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
# SAVE CHANGES ONLY THE MOVED LINES (retext()). Each moved thing's [node]
# header is found in the .tscn by its name and parent, and its `position = `
# line replaced - or added where Godot would put it, when it had none (it
# stood where its own scene put it). Nothing else in the file is touched, so
# the diff is the moves alone. Godot then asks to Reload the scene: yes. The
# game's own copy of the scene is read again too, so leaving and coming back
# shows the new spots without a restart.
#
# A TILE AT A TIME: a drag moves a thing in whole ground tiles (16 px in
# town) from where it stood, so what was lined up stays lined up; Shift, to
# the pixel. Ctrl+Z takes back the last move; Esc mid-drag (or right-click)
# puts it back where it was picked up; Ctrl+S saves.
#
# THE WORLD HOLDS STILL UNDER IT: a sheet over the whole screen takes every
# click, so picking a thing up never swings a weapon (player.gd only reads
# clicks no window took). The keyboard still walks, to reach far things.
extends CanvasLayer


const THEME := preload("res://assets/themes/rpg_ui_theme.tres")
const SignEditor := preload("res://src/ui/owner/signeditor.gd")

# Above the sign editor (60): the bar is the one thing to click while moving.
const LAYER := 70
const GROUP := &"movetool"
const SIGN_META := &"sign_id"
const SIGN_PATH := "/api/world/signs"
# Where an area's things stand.
const LISTS := ["ysortworld/props", "ysortworld/interactables"]
# A door to another area: these name where it goes.
const DOOR_KEYS := ["destination_scene", "destination_scene_path", "target_spawn_id"]
# The ground's tile when an area has no tile set to ask.
const TILE := 16.0
# A thing with nothing drawn and no shape is this big around its spot.
const BARE := 16.0
# The properties Godot writes before a Node2D's position (Node's and
# CanvasItem's), so a position added where there was none goes where Godot
# itself would write it, and its next save of the scene moves nothing.
const BEFORE_POSITION := ["process_mode", "process_priority",
	"process_physics_priority", "process_thread_group", "physics_interpolation_mode",
	"auto_translate_mode", "editor_description", "unique_name_in_owner", "visible",
	"modulate", "self_modulate", "show_behind_parent", "top_level", "clip_children",
	"light_mask", "visibility_layer", "z_index", "z_as_relative", "y_sort_enabled",
	"texture_filter", "texture_repeat", "material", "use_parent_material"]
const GOLD := Color(0.929, 0.729, 0.302)
const QUIET := Color(0.55, 0.51, 0.45)
const SAY_GOOD := Color(0.55, 0.85, 0.5)
const SAY_BAD := Color(0.95, 0.45, 0.35)
const SAY_NOTE := Color(0.8, 0.78, 0.72)
const AMBER := Color(0.95, 0.75, 0.3)
# Moved and not saved yet: a thin green edge, so the owner sees what changed.
const MOVED_EDGE := Color(0.55, 0.85, 0.5, 0.7)
const TAG_GROUND := Color(0.08, 0.07, 0.06, 0.88)
const HINT := "Drag to move, a tile at a time  -  Shift: to the pixel  -  Ctrl+Z: undo  -  Esc: put a drag back"

# The area being changed: the scene the owner stands in. Set before adding.
var area: Node = null
# Its scene file, which Save writes. THE SUITE'S SEAM: a copy.
var scene_path: String = ""
var grid: float = TILE
# Where each thing touched stands in the scene file, by thing. A server
# sign is never here: it is saved as it lands.
var home: Dictionary = {}
# Every move, oldest first: {"thing", "from", "to"}.
var undo: Array = []
var hovered: Node2D = null
var dragging: Node2D = null
var drag_from: Vector2 = Vector2.ZERO
var press_at: Vector2 = Vector2.ZERO
# Done pressed once with moves not saved; a second Done puts them back.
var leaving: bool = false
# THE SUITE'S SEAM: (path, body) -> an Api-shaped answer, for a server sign.
var send: Callable = Callable()

var sheet: Control = null
var bar: PanelContainer = null
var where_label: Label = null
var count_label: Label = null
var status_label: Label = null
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
	if dragging != null and not is_instance_valid(dragging):
		dragging = null
	# The camera follows the owner, so the outlines are drawn again each frame.
	sheet.queue_redraw()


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
		var box := Rect2()
		var any: bool = false
		for part in parts:
			var r: Rect2 = _drawn_rect(part) if pass_number == 0 else _shape_rect(part)
			if r.size == Vector2.ZERO:
				continue
			box = r if not any else box.merge(r)
			any = true
		if any:
			return box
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


func to_world(screen: Vector2) -> Vector2:
	return get_viewport().get_canvas_transform().affine_inverse() * screen


func to_screen_rect(world_rect: Rect2) -> Rect2:
	return get_viewport().get_canvas_transform() * world_rect


# =============================================================================
# PICKING UP, DRAGGING, PUTTING DOWN
# =============================================================================

func pick(thing: Node2D, world: Vector2) -> void:
	if thing == null:
		return
	dragging = thing
	hovered = thing
	press_at = world
	drag_from = thing.position
	leaving = false
	if not thing.has_meta(SIGN_META) and not home.has(thing):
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
	dragging = null
	if thing == null or not is_instance_valid(thing):
		_paint()
		return
	if thing.position != drag_from:
		undo.append({"thing": thing, "from": drag_from, "to": thing.position})
		if thing.has_meta(SIGN_META):
			_tell_server(thing)
	_paint()


func put_back() -> void:
	"""Esc mid-drag: back where it was picked up."""
	if dragging != null and is_instance_valid(dragging):
		dragging.position = drag_from
		dragging.reset_physics_interpolation()
	dragging = null
	_paint()


func take_back() -> void:
	"""Undo: the last move, put back."""
	if dragging != null:
		put_back()
		return
	while not undo.is_empty():
		var last: Dictionary = undo.pop_back()
		var thing: Variant = last.get("thing")
		if not is_instance_valid(thing):
			continue
		(thing as Node2D).position = last.get("from")
		(thing as Node2D).reset_physics_interpolation()
		if (thing as Node2D).has_meta(SIGN_META):
			_tell_server(thing as Node2D)
		break
	leaving = false
	_paint()


func moved() -> Array[Node2D]:
	"""What stands somewhere other than the scene file says."""
	var list: Array[Node2D] = []
	for thing in home.keys():
		if is_instance_valid(thing) and (thing as Node2D).position != home[thing]:
			list.append(thing as Node2D)
	return list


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
	"""Write every moved thing's spot into the scene file. True when written."""
	if dragging != null:
		put_back()
	var list: Array[Node2D] = moved()
	if list.is_empty():
		_say("Nothing moved yet - nothing to save.", SAY_NOTE)
		return false
	var text: String = FileAccess.get_file_as_string(scene_path)
	if text == "":
		_say("Could not read %s." % scene_path.get_file(), SAY_BAD)
		return false
	var moves: Array = []
	for thing in list:
		moves.append({"name": str(thing.name), "parent": str(area.get_path_to(thing.get_parent())),
			"at": thing.position, "thing": thing})
	var written: Dictionary = retext(text, moves)
	var saved: Array = written.get("saved", [])
	var missing: Array = written.get("missing", [])
	if saved.is_empty():
		_say("None of them is in %s - move them in Godot." % scene_path.get_file(), SAY_BAD)
		return false
	var file := FileAccess.open(scene_path, FileAccess.WRITE)
	if file == null:
		_say("Could not write %s (error %d)." % [scene_path.get_file(), FileAccess.get_open_error()], SAY_BAD)
		return false
	file.store_string(str(written.get("text", "")))
	file.close()
	for move in saved:
		var thing: Variant = (move as Dictionary).get("thing")
		if is_instance_valid(thing):
			home[thing] = (move as Dictionary).get("at")
	_read_scene_again()
	leaving = false
	var said: String = "Saved %d to %s. In Godot, press Reload when it asks." % [saved.size(), scene_path.get_file()]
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
	var eol: String = "\r\n" if text.contains("\r\n") else "\n"
	var lines: PackedStringArray = text.split(eol)
	var heads: Dictionary = {}
	for i in lines.size():
		var line: String = lines[i]
		if not line.begins_with("[node name=\""):
			continue
		var name_end: int = line.find("\"", 12)
		var parent_at: int = line.find(" parent=\"")
		if name_end < 0 or parent_at < 0:
			continue
		var parent_end: int = line.find("\"", parent_at + 9)
		heads[line.substr(parent_at + 9, parent_end - parent_at - 9) + "|" + line.substr(12, name_end - 12)] = i
	var todo: Array = []
	var missing: Array = []
	for move in moves:
		var key: String = str(move.get("parent", "")) + "|" + str(move.get("name", ""))
		if heads.has(key):
			todo.append([int(heads[key]), move])
		else:
			missing.append(str(move.get("name", "")))
	# From the bottom up, so a line added never moves a header still to come.
	todo.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	var saved: Array = []
	for item in todo:
		var head: int = item[0]
		var said: String = "position = " + vector_text(item[1].get("at"))
		var insert_at: int = head + 1
		var replaced: bool = false
		var j: int = head + 1
		while j < lines.size() and lines[j] != "" and not lines[j].begins_with("["):
			var key: String = lines[j].get_slice(" = ", 0)
			if key == "position":
				lines[j] = said
				replaced = true
				break
			if insert_at == j and BEFORE_POSITION.has(key):
				insert_at = j + 1
			j += 1
		if not replaced:
			lines.insert(insert_at, said)
		saved.append(item[1])
	return {"text": eol.join(lines), "saved": saved, "missing": missing}


static func vector_text(v: Vector2) -> String:
	"""As Godot writes it: Vector2(1680, 512), Vector2(10.5, -3)."""
	return "Vector2(%s, %s)" % [number_text(v.x), number_text(v.y)]


static func number_text(n: float) -> String:
	if is_equal_approx(n, roundf(n)):
		return str(int(roundf(n)))
	return str(n)


func _read_scene_again() -> void:
	"""The game keeps the area's scene once loaded (AreaRegistry); read it again
	so the next visit is the saved one."""
	if scene_path.begins_with("res://") and ResourceLoader.has_cached(scene_path):
		ResourceLoader.load(scene_path, "", ResourceLoader.CACHE_MODE_REPLACE)


# =============================================================================
# DONE
# =============================================================================

func done() -> void:
	"""Close. With moves not saved, the first press says so; the second puts
	them back where the file has them."""
	if dragging != null:
		put_back()
	var left: Array[Node2D] = moved()
	if not left.is_empty() and not leaving:
		leaving = true
		_say("%d not saved: Save them, or press Done again to put them back." % left.size(), SAY_BAD)
		_paint()
		return
	for thing in left:
		thing.position = home[thing]
		thing.reset_physics_interpolation()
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
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	bar.add_child(box)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	box.add_child(row)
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
	save_button = _button(row, "Save", "Write the new spots into the scene file (Ctrl+S)", save)
	save_button.name = "save"
	SignEditor._dress(save_button, Color(0.6, 0.44, 0.14), Color(0.95, 0.78, 0.4), Color(0.12, 0.08, 0.03))
	undo_button = _button(row, "Undo", "Put the last move back (Ctrl+Z)", take_back)
	undo_button.name = "undo"
	done_button = _button(row, "Done", "Stop moving things", done)
	done_button.name = "done"
	_words(box, HINT, 11, QUIET)
	status_label = _words(box, "", 12, SAY_NOTE)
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


func _paint() -> void:
	"""The count and the buttons, as things stand."""
	var count: int = moved().size()
	count_label.text = "Nothing moved yet" if count == 0 and home.is_empty() \
		else ("All saved" if count == 0 else "%d moved, not saved" % count)
	count_label.add_theme_color_override("font_color", AMBER if count > 0 else SAY_NOTE)
	save_button.disabled = count == 0
	undo_button.disabled = undo.is_empty() and dragging == null
	sheet.mouse_default_cursor_shape = Control.CURSOR_MOVE if hovered != null else Control.CURSOR_ARROW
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
			var world: Vector2 = to_world(click.position)
			var thing: Node2D = thing_at(world)
			if thing != null:
				pick(thing, world)
				_paint()
		elif dragging != null:
			drop()
	elif click.button_index == MOUSE_BUTTON_RIGHT and click.pressed and dragging != null:
		put_back()


func _input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	if key.keycode == KEY_ESCAPE:
		if dragging != null:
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


func _tag(thing: Node2D) -> String:
	var called: String = "Sign %d (server)" % int(thing.get_meta(SIGN_META)) if thing.has_meta(SIGN_META) \
		else str(thing.name)
	if thing == dragging:
		return "%s   %s, %s" % [called, number_text(thing.position.x), number_text(thing.position.y)]
	return called


func _draw_sheet() -> void:
	for thing in moved():
		if thing != hovered and thing != dragging:
			_outline(thing, MOVED_EDGE, 1.0, "")
	var lit: Node2D = dragging if dragging != null else hovered
	if lit != null and is_instance_valid(lit):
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
