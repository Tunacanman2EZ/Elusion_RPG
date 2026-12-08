# propbox.gd - Move things' box of props (0.188.0): every prop the owner can
# place, each with its picture. Opened by the bar's Props (movetool.gd).
#
# The owner: "having the power to add props to any scene would benefit me a
# lot". Two kinds of entry:
#   Here already   one of each kind of thing standing in this area (by its
#                  scene, or by its picture for a plain sprite: the town's
#                  bushes, flowers and barrels) - placed as a COPY of it
#   the folders    every prop scene in scene/crypt, scene/plants, scene/walls
#                  and scene/interactables - placed as a new one of the scene
# Not a prop (SKIP): parts of a building, doors, levers, loot bags, the anvil
# (the town has its one; the Forge has its own) and the sign (the server's:
# World tab > New sign).
#
# THE PICTURES are the props themselves, drawn once: every entry's prop is
# stood in a big cell of one SubViewport (shrunk only if it would not fit),
# its scripts, sounds, lights and smoke taken out first so nothing in it runs
# or spreads; one frame is drawn. Then each cell is cut to what was really
# drawn in it (Image.get_used_rect()) - so a prop that draws past its own
# rectangle is never cut off - scaled to fit its button, and stood in the
# middle: every picture the same size and centred (the owner: "some of the
# props are off screen etc make symetrical"). In a game with no screen (the
# suite) there is no picture and the entry shows its name alone.
#
# Pick one: the tool puts a new one in the mouse's hand, and each click
# places one more until right-click or Esc (MoveTool.hold()). The search
# keeps the entries whose name holds what is typed.
extends PanelContainer


const THEME := preload("res://assets/themes/rpg_ui_theme.tres")
const FOLDERS := [["Crypt", "res://scene/crypt/"], ["Plants", "res://scene/plants/"],
	["Buildings", "res://scene/walls/"], ["Things to use", "res://scene/interactables/"]]
const SKIP := ["shopexterior.tscn", "shopinterior.tscn", "lever.tscn", "lootbag.tscn",
	"spikedoor.tscn", "teleports.tscn", "anvil.tscn", "sign.tscn", "area_2d.tscn",
	"area_2d2.tscn", "cryptambience.tscn"]
const WIDTH := 252.0
const EDGE := 12.0
const COLUMNS := 3
# A button's picture, and the room the prop gets in it.
const CELL := 64
const ROOM := 56.0
# Small props drawn bigger, but never past this.
const MOST_SCALE := 4.0
# Each prop's cell where it is drawn first, and the room around its own
# rectangle for what it draws past it.
const STAGE_CELL := 192
const MARGIN := 1.4
const GOLD := Color(0.929, 0.729, 0.302)
const QUIET := Color(0.55, 0.51, 0.45)
const HEADING := Color(0.82, 0.7, 0.45)
const AMBER := Color(0.95, 0.75, 0.3)

var tool: Node = null
var search: LineEdit = null
var held_label: Label = null
var list: VBoxContainer = null
# {"called", "recipe", "cell": the entry's box, "button", "section": its
# heading and grid}
var entries: Array = []
var _sections: Array = []


func _init() -> void:
	name = "propbox"
	theme = THEME
	mouse_filter = Control.MOUSE_FILTER_STOP
	anchor_left = 1.0
	anchor_right = 1.0
	anchor_top = 0.0
	anchor_bottom = 1.0
	offset_left = -WIDTH - EDGE
	offset_right = -EDGE
	offset_top = EDGE
	offset_bottom = -EDGE
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 6)
	add_child(rows)
	_words(rows, "Props", 17, GOLD)
	var hint: Label = _words(rows, "Pick one, then click the ground. Each click places one more; right-click or Esc stops.", 11, QUIET)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.custom_minimum_size = Vector2(WIDTH - 30.0, 0.0)
	held_label = _words(rows, "", 12, AMBER)
	held_label.name = "held"
	held_label.visible = false
	search = LineEdit.new()
	search.name = "search"
	search.placeholder_text = "Find a prop..."
	search.clear_button_enabled = true
	search.text_changed.connect(_on_search)
	rows.add_child(search)
	var scroll := ScrollContainer.new()
	scroll.name = "scroll"
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	rows.add_child(scroll)
	list = VBoxContainer.new()
	list.name = "list"
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 6)
	scroll.add_child(list)


func _ready() -> void:
	fill()
	_draw_pictures()


# =============================================================================
# WHAT IS IN IT
# =============================================================================

func fill() -> void:
	"""Every entry, by section: what is here already, then the folders."""
	var here: Array = []
	var seen: Dictionary = {}
	var area: Node = tool.get("area") if tool != null else null
	if area != null:
		for thing in tool.call(&"area_things"):
			if (thing as Node).has_meta(&"sign_id") or (thing as Node).has_meta(&"move_made"):
				continue
			var key: String = kind_key(thing)
			if seen.has(key):
				continue
			seen[key] = true
			here.append({"called": str(tool.call(&"plain_name", str(thing.name))),
				"recipe": {"copy": str(area.get_path_to(thing))}, "source": thing})
	here.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return str(a["called"]) < str(b["called"]))
	_section("Here already", here)
	for folder in FOLDERS:
		_section(str(folder[0]), scenes_in(str(folder[1])))


func scenes_in(folder: String) -> Array:
	"""The prop scenes of `folder`: those not SKIPped that a thing in the world
	could be - drawn, and neither a door nor a lever."""
	var found: Array = []
	var files: PackedStringArray = DirAccess.get_files_at(folder)
	var names: Array = []
	for file in files:
		# An exported game lists a scene as name.tscn.remap.
		var plain: String = file.trim_suffix(".remap")
		if plain.ends_with(".tscn") and not SKIP.has(plain) and not names.has(plain):
			names.append(plain)
	names.sort()
	for file in names:
		var path: String = folder + str(file)
		var packed: PackedScene = load(path) as PackedScene
		if packed == null or not packed.can_instantiate():
			continue
		var probe: Node = packed.instantiate()
		var fits: bool = probe is Node2D and bool(tool.call(&"can_move", probe)) and _drawn(probe)
		probe.free()
		if fits:
			found.append({"called": str(file).get_basename(), "recipe": {"scene": path}})
	return found


static func kind_key(thing: Node) -> String:
	"""Things of one kind share this: their scene, or the picture they show."""
	if thing.scene_file_path != "":
		return "scene:" + thing.scene_file_path
	for part in [thing] + thing.find_children("*", "", true, false):
		var sprite := part as Sprite2D
		if sprite != null and sprite.texture != null:
			return "sprite:%s|%s|%d" % [sprite.texture.resource_path, sprite.region_rect, sprite.frame]
		var moving := part as AnimatedSprite2D
		if moving != null and moving.sprite_frames != null:
			return "frames:%s" % moving.sprite_frames.resource_path if moving.sprite_frames.resource_path != "" \
				else "frames:%d" % moving.sprite_frames.get_instance_id()
	return "name:" + str(thing.name).rstrip("0123456789")


static func _drawn(node: Node) -> bool:
	for part in [node] + node.find_children("*", "", true, false):
		if (part is Sprite2D and (part as Sprite2D).texture != null) or (part is AnimatedSprite2D and (part as AnimatedSprite2D).sprite_frames != null):
			return true
	return false


func _section(heading: String, items: Array) -> void:
	if items.is_empty():
		return
	var head: Label = _words(list, heading.to_upper(), 11, HEADING)
	var grid := GridContainer.new()
	grid.columns = COLUMNS
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	list.add_child(grid)
	var section := {"head": head, "grid": grid}
	_sections.append(section)
	for item in items:
		var cell := VBoxContainer.new()
		cell.add_theme_constant_override("separation", 1)
		grid.add_child(cell)
		var button := Button.new()
		button.custom_minimum_size = Vector2(CELL + 6, CELL + 6)
		button.focus_mode = Control.FOCUS_NONE
		button.expand_icon = true
		button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		button.tooltip_text = str(item["called"])
		button.text = ""
		button.pressed.connect(_on_pick.bind(item["recipe"], str(item["called"])))
		cell.add_child(button)
		var words: Label = _words(cell, str(item["called"]), 10, QUIET)
		words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		words.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		words.custom_minimum_size = Vector2(CELL + 6, 0.0)
		var entry: Dictionary = item.duplicate()
		entry["cell"] = cell
		entry["button"] = button
		entry["section"] = section
		entries.append(entry)


func _on_pick(recipe: Dictionary, called: String) -> void:
	if tool != null:
		tool.call(&"hold", recipe, called)


func show_held(called: String) -> void:
	held_label.text = "Placing: %s" % called if called != "" else ""
	held_label.visible = called != ""


func _on_search(words: String) -> void:
	var want: String = words.strip_edges().to_lower()
	for entry in entries:
		(entry["cell"] as Control).visible = want == "" or str(entry["called"]).to_lower().contains(want)
	for section in _sections:
		var any: bool = false
		for cell in (section["grid"] as Node).get_children():
			if (cell as Control).visible:
				any = true
				break
		(section["head"] as Control).visible = any
		(section["grid"] as Control).visible = any


func _words(where: Control, said: String, font_size: int, colour: Color) -> Label:
	var label := Label.new()
	label.text = said
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", colour)
	where.add_child(label)
	return label


# =============================================================================
# THE PICTURES
# =============================================================================

func _draw_pictures() -> void:
	"""Each entry's prop drawn once, then each cut to what it drew, scaled to
	fit its button and centred."""
	if entries.is_empty() or DisplayServer.get_name() == "headless":
		return
	var side: int = ceili(sqrt(float(entries.size())))
	var stage := SubViewport.new()
	stage.name = "pictures"
	stage.size = Vector2i(side * STAGE_CELL, side * STAGE_CELL)
	stage.transparent_bg = true
	stage.disable_3d = true
	stage.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	stage.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(stage)
	for i in entries.size():
		var prop: Node2D = _stand_in(entries[i])
		if prop == null:
			continue
		var holder := Node2D.new()
		# Drawn where it is put at once: the game smooths movement between
		# physics ticks, and this picture is taken on the very next frame.
		holder.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		stage.add_child(holder)
		holder.add_child(prop)
		var drawn: Rect2 = tool.call(&"rect_for", prop)
		var longest: float = maxf(drawn.size.x, drawn.size.y)
		if longest <= 0.0:
			holder.queue_free()
			continue
		var fit: float = minf(1.0, STAGE_CELL / (longest * MARGIN))
		holder.scale = Vector2(fit, fit)
		var middle := Vector2((i % side) * STAGE_CELL + STAGE_CELL * 0.5, (i / side) * STAGE_CELL + STAGE_CELL * 0.5)
		holder.position = middle - drawn.get_center() * fit
	await RenderingServer.frame_post_draw
	if not is_inside_tree():
		return
	var shot: Image = stage.get_texture().get_image()
	stage.queue_free()
	if shot == null or shot.is_empty():
		return
	shot.convert(Image.FORMAT_RGBA8)
	for i in entries.size():
		var picture: Image = picture_of(shot.get_region(Rect2i((i % side) * STAGE_CELL, (i / side) * STAGE_CELL, STAGE_CELL, STAGE_CELL)))
		if picture != null:
			(entries[i]["button"] as Button).icon = ImageTexture.create_from_image(picture)


static func picture_of(cell: Image) -> Image:
	"""What was drawn in `cell`, cut to its own edges, scaled to fit ROOM (up
	to MOST_SCALE for a small one) and centred in a CELL square. Null when
	nothing was drawn."""
	var used: Rect2i = cell.get_used_rect()
	if used.size.x <= 0 or used.size.y <= 0:
		return null
	var cut: Image = cell.get_region(used)
	var k: float = minf(MOST_SCALE, minf(ROOM / used.size.x, ROOM / used.size.y))
	var w: int = clampi(roundi(used.size.x * k), 1, CELL)
	var h: int = clampi(roundi(used.size.y * k), 1, CELL)
	# Pixel art grows by whole pixels; shrunk, it is smoothed so it keeps its shape.
	cut.resize(w, h, Image.INTERPOLATE_NEAREST if k >= 1.0 else Image.INTERPOLATE_BILINEAR)
	var picture: Image = Image.create(CELL, CELL, false, Image.FORMAT_RGBA8)
	picture.blit_rect(cut, Rect2i(0, 0, w, h), Vector2i((CELL - w) / 2, (CELL - h) / 2))
	return picture


func _stand_in(entry: Dictionary) -> Node2D:
	"""The entry's prop to draw: a new one of its scene or a copy of the thing
	here, with every script and sound taken out so nothing in it runs."""
	var prop: Node = null
	var recipe: Dictionary = entry["recipe"]
	if recipe.has("scene"):
		var packed: PackedScene = load(str(recipe["scene"])) as PackedScene
		prop = packed.instantiate() if packed != null else null
	elif entry.has("source") and is_instance_valid(entry["source"]):
		prop = (entry["source"] as Node).duplicate(0)
	if not prop is Node2D:
		if prop != null:
			prop.free()
		return null
	for part in [prop] + prop.find_children("*", "", true, false):
		if not is_instance_valid(part):
			continue
		# Sounds would play, and lights and smoke spread past the prop itself.
		if part is AudioStreamPlayer or part is AudioStreamPlayer2D or part is Light2D or part is LightOccluder2D \
				or part is CPUParticles2D or part is GPUParticles2D:
			(part as Node).free()
		else:
			(part as Node).set_script(null)
	(prop as Node2D).position = Vector2.ZERO
	(prop as Node2D).modulate.a = 1.0
	return prop as Node2D
