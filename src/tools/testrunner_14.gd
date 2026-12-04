# testrunner_14.gd - part 14 of the suite (testrunner.gd says how it is
# split; part 13 passed 255 KB): _test_the_big_field_floor_kept_once,
# _test_zooming_walks_no_tree, _test_the_ladder_asks_first,
# _test_every_class_regenerates_walking, _test_the_forge_anvil_does_not_craft,
# _test_a_swallowed_key_still_counts, _test_a_rattled_bumper_freezes.
extends "res://src/tools/testrunner_13.gd"


# =============================================================================
# THE BIG FIELD'S FLOOR KEPT ONCE (0.176.2)
# =============================================================================
# The owner: "fix floor". The ground's 135,926 cells were kept twice - by the
# chunks that draw them, and by the ground, never drawn, for what reads it:
# 27-33 ms to build as the area loaded, 40-50 to take apart as it was left,
# and its world map picture 21-24 ms more. buildbigfield.gd keeps them once,
# in the ground's meta (groundchunks.gd keep_once()). These hold that it is
# the same floor, read the same way.
func _test_the_big_field_floor_kept_once() -> void:
	section("THE BIG FIELD'S FLOOR KEPT ONCE - in its meta, drawn by its chunks, read through groundchunks.gd (0.176.2)")
	const Ground := preload("res://src/world/groundchunks.gd")
	const Map := preload("res://src/systems/worldmap.gd")
	const Preview := preload("res://src/world/floorpreview.gd")
	const Spawner := preload("res://src/world/gmspawner.gd")

	# ---- the saved Big Field ---------------------------------------------------------
	var area: Node = (load(BIG_FIELD) as PackedScene).instantiate()
	var ground: TileMapLayer = area.get_node("ground")
	var data: PackedByteArray = Ground.cells_of(ground)
	var whole := TileMapLayer.new()
	whole.tile_set = ground.tile_set
	whole.tile_map_data = data
	var cells: int = whole.get_used_cells().size()
	check("the ground holds no cells; its %d are in its meta, with their rectangle %s and chunk ranges that fit"
		% [cells, Ground.used_rect(ground)],
		Ground.kept_once(ground) and ground.get_used_cells().is_empty() and cells > 100000
		and Ground.used_rect(ground) == whole.get_used_rect()
		and Ground.ranges_fit(ground.get_meta(Ground.RANGES_META, PackedInt32Array()), data.size()),
		[ground.get_used_cells().size(), cells])
	var probes: int = 0
	var on_floor: int = 0
	var differ: Array = []
	var span: Rect2i = whole.get_used_rect().grow(2)
	for y in range(span.position.y, span.end.y, 37):
		for x in range(span.position.x, span.end.x, 41):
			var cell := Vector2i(x, y)
			probes += 1
			if whole.get_cell_source_id(cell) != -1:
				on_floor += 1
			if Ground.source_at(ground, cell) != whole.get_cell_source_id(cell):
				differ.append(cell)
	check("  read with no helper yet (source_at()), %d cells across it - %d on the floor - answer as the whole floor does"
		% [probes, on_floor], differ.is_empty() and on_floor > 20 and probes - on_floor > 5, differ.slice(0, 4))
	check("  the ground wears floorpreview.gd, which draws the meta in the editor alone (the same meta name)",
		ground.get_script() == Preview and Preview.CELLS_META == Ground.CELLS_META)

	# ---- its map, baked with it ------------------------------------------------------
	var baked: Dictionary = Map.baked_picture(area)
	# Painted where nothing was baked: the meta read whole.
	var from_meta: Dictionary = Map.picture_of(area, "bigfield")
	Ground.restore(ground)
	check("  restore() gives the layer its cells back, whole, as before it was kept once",
		not Ground.kept_once(ground) and ground.get_used_cells().size() == cells and ground.get_used_rect() == whole.get_used_rect())
	var painted: Dictionary = Map.picture_of(area, "bigfield")
	var same_picture: bool = not baked.is_empty() and not painted.is_empty()
	if same_picture:
		same_picture = baked["origin"] == painted["origin"] and baked["size"] == painted["size"] \
			and baked["tile"] == painted["tile"] and (baked["image"] as Image).get_format() == (painted["image"] as Image).get_format() \
			and (baked["image"] as Image).get_data() == (painted["image"] as Image).get_data()
	var meta_same: bool = not from_meta.is_empty() and not painted.is_empty() and from_meta["origin"] == painted["origin"] \
		and (from_meta["image"] as Image).get_data() == (painted["image"] as Image).get_data()
	check("the world map's picture was baked with the map (%s), and is the one painted from its cells, to the pixel"
		% [baked.get("size", "none")], same_picture, [baked.get("size"), painted.get("size")])
	check("  painted with nothing baked, it reads the floor kept once whole: the same picture", meta_same)
	var build_body: String = _func_body(_code_src("res://src/systems/worldmap.gd"), "func _build(")
	check("  and the map takes it as it is: _build() asks for the baked one before painting",
		build_body.find("baked_picture(scene)") != -1 and build_body.find("baked_picture(scene)") < build_body.find("picture_of(scene, area)"))
	area.free()

	# ---- live, on a small floor kept once -------------------------------------------
	var small := TileMapLayer.new()
	small.name = "ground"
	small.tile_set = load("res://scene/world/underground.tres")
	for k in 400:
		small.set_cell(Vector2i(posmod(k * 37, 301) - 100, posmod(k * 53, 211) - 60), 1, Vector2i(1 + k % 4, 1 + k % 3))
	var truth := TileMapLayer.new()
	truth.tile_set = small.tile_set
	truth.tile_map_data = small.tile_map_data
	Ground.order_by_chunks(small, 16)
	Ground.keep_once(small)
	# A cell painted on it by hand since (the editor): drawn with the rest.
	var by_hand := Vector2i(400, 300)
	small.set_cell(by_hand, 1, Vector2i(2, 2))
	var world := Node2D.new()
	world.add_child(small)
	add_child(world)
	var helper: Node = Ground.add_to(world)
	check("a floor kept once gets its helper, which takes its cells from the meta",
		helper != null and not small.enabled and int(helper.call("chunk_count")) > 1)
	if helper == null:
		truth.free()
		world.free()
		return
	var asked: int = 0
	var wrong: Array = []
	var rect: Rect2i = truth.get_used_rect()
	for y in range(rect.position.y - 1, rect.end.y + 1, 7):
		for x in range(rect.position.x - 1, rect.end.x + 1, 5):
			asked += 1
			if Ground.source_at(small, Vector2i(x, y)) != truth.get_cell_source_id(Vector2i(x, y)):
				wrong.append(Vector2i(x, y))
	check("  through it, %d cells answer as before - each chunk asked is made then" % asked,
		wrong.is_empty() and asked > 1000, wrong.slice(0, 4))
	check("  the cell painted by hand is drawn by a chunk too, and counts",
		Ground.source_at(small, by_hand) == 1 and _chunk_has(helper, by_hand)
		and Ground.used_rect(small) == rect.merge(Rect2i(by_hand, Vector2i.ONE)))
	var put_at := Vector2i(-300, -200)
	Ground.put(small, put_at, 1, Vector2i(3, 1))
	check("  a cell the game puts off its old edge is drawn, read, and widens its rectangle",
		Ground.source_at(small, put_at) == 1 and _chunk_has(helper, put_at)
		and Ground.used_rect(small).has_point(put_at) and Ground.used_rect(small).encloses(rect))
	# What reads the floor asks groundchunks.gd: scorch marks, the GM's spawns.
	var on_cell: Vector2i = truth.get_used_cells()[0]
	var off_cell := Vector2i(rect.end.x + 40, rect.end.y + 40)
	var marks := ScorchMarks.new()
	small.add_child(marks)
	var scorch_right: bool = marks.has_floor(small.to_global(small.map_to_local(on_cell))) \
		and not marks.has_floor(small.to_global(small.map_to_local(off_cell)))
	var spawn_right: bool = Spawner.on_floor(small.to_global(small.map_to_local(on_cell)), [small, null], null) \
		and not Spawner.on_floor(small.to_global(small.map_to_local(off_cell)), [small, null], null)
	check("  a scorch mark burns on it and not off it; the GM's spawns stand on it and not off it",
		scorch_right and spawn_right, [scorch_right, spawn_right])
	check("  and the bullets' edge of the world is its rectangle (BulletZone._floor_rect())",
		_func_body(_code_src("res://src/world/bulletzone.gd"), "func _floor_rect(").contains("GroundChunks.used_rect(ground)"))
	world.free()
	truth.free()

	# ---- ranges that do not fit -------------------------------------------------------
	var stale := TileMapLayer.new()
	stale.name = "ground"
	stale.tile_set = load("res://scene/world/underground.tres")
	stale.set_cell(Vector2i(3, 3), 1, Vector2i(1, 1))
	stale.set_cell(Vector2i(4, 3), 1, Vector2i(2, 1))
	Ground.keep_once(stale)
	stale.set_meta(Ground.RANGES_META, PackedInt32Array([0, 0, 2, 14]))
	var bare := Node2D.new()
	bare.add_child(stale)
	add_child(bare)
	check("a floor kept once whose ranges do not fit gets no helper, and its cells back to draw itself",
		Ground.add_to(bare) == null and stale.enabled and stale.get_used_cells().size() == 2 and not Ground.kept_once(stale))
	bare.free()

	# ---- the builder, the Field's, and the art audit ---------------------------------
	var build: String = _func_body(_code_src("res://src/tools/buildbigfield.gd"), "func build(")
	var cover_at: int = build.find("MapBackdrop.cover(_root)")
	var bake_at: int = build.find("WorldMap.bake(_root, root_name)")
	var keep_at: int = build.find("GroundChunks.keep_once(ground)")
	check("the builder works the backdrop and the map out from the cells, then keeps them once, then dresses the ground for the editor",
		cover_at != -1 and cover_at < bake_at and bake_at < keep_at and keep_at < build.find("ground.set_script(FloorPreview)"))
	check("  the Field's builder keeps its floor as it was",
		_code_src("res://src/tools/buildfield.gd").contains("keep_floor_once = false"))
	const Audit := preload("res://src/tools/atlasaudit.gd")
	var header := PackedByteArray([0, 0])
	var one := PackedByteArray([0, 0, 1, 0, 2, 0, 1, 0, 1, 0, 1, 0, 0, 0])
	check("  the art audit counts a floor kept once: its meta's cells, with the layer's own",
		_code_src("res://src/tools/atlasaudit.gd").contains("\"metadata/chunk_cells\":")
		and Audit._cells_after_header(PackedByteArray(), one) == one
		and Audit._cells_after_header(header, one).size() == 12)
	print("  (the big field's floor kept once: done)")


# =============================================================================
# ZOOMING WALKS NO TREE (0.176.3)
# =============================================================================
# The owner: "zooming in and out takes a large cost". Each notch walked the
# whole tree for its cameras - 10-17 ms in the Big Field (zz/zoomcost.gd).
# Settings keeps every camera as it arrives instead.
func _test_zooming_walks_no_tree() -> void:
	section("ZOOMING WALKS NO TREE - the cameras kept as they arrive, a notch reaches each (0.176.3)")
	var was: float = float(Settings.get_value("camera_zoom"))
	var sharp_was: bool = bool(Settings.get_value("sharp_pixels"))
	Settings.set_value("sharp_pixels", false)
	Settings.set_value("camera_zoom", 3.0)
	var holder := Node2D.new()
	add_child(holder)
	var camera := Camera2D.new()
	holder.add_child(camera)
	var inner := SubViewport.new()
	holder.add_child(inner)
	var deep := Camera2D.new()
	inner.add_child(deep)
	var kept: Array[Camera2D] = Settings.cameras()
	check("a camera arriving anywhere - in a viewport of its own too - is known, and takes the zoom as it comes",
		kept.has(camera) and kept.has(deep) and is_equal_approx(camera.zoom.x, 3.0) and is_equal_approx(deep.zoom.x, 3.0))
	Settings.set_value("camera_zoom", 2.0)
	var moved: bool = is_equal_approx(camera.zoom.x, 2.0) and is_equal_approx(deep.zoom.x, 2.0)
	var out := Camera2D.new()
	holder.add_child(out)
	holder.remove_child(out)
	Settings.set_value("camera_zoom", 1.5)
	var gone_id: int = deep.get_instance_id()
	inner.free()
	Settings.set_value("camera_zoom", 2.5)
	check("  a notch reaches every camera in the tree; one taken out is left alone; one freed is forgotten",
		moved and is_equal_approx(camera.zoom.x, 2.5) and is_equal_approx(out.zoom.x, 2.0)
		and not Settings.cameras().has(out) and not Settings._cameras.has(gone_id), [camera.zoom.x, out.zoom.x])
	out.free()
	holder.free()
	Settings.set_value("camera_zoom", was)
	Settings.set_value("sharp_pixels", sharp_was)
	check("  and no notch walks the tree for them (find_children cost 10-17 ms in the Big Field)",
		not _func_body(_code_src("res://src/systems/settings.gd"), "func _apply_camera_zoom_everywhere(").contains("find_children")
		and not _func_body(_code_src("res://src/systems/settings.gd"), "func cameras(").contains("find_children"))
	print("  (zooming walks no tree: done)")


func _chunk_has(helper: Node, cell: Vector2i) -> bool:
	"""Whether a chunk the helper has made draws `cell`."""
	for layer: TileMapLayer in helper.call("chunk_layers"):
		if layer.get_cell_source_id(cell) != -1:
			return true
	return false


# =============================================================================
# THE LADDER ASKS FIRST, AND THE DOOR SAYS IT IS LOCKED (0.176.4)
# =============================================================================
# The owner, 2 Dec, at stage 18: "i accindentally walked out the ladder before
# claiming my loot", then "lets just add the confirmation to the ladder so
# player cant leave on accident also door opens still when inside the
# minigame i need it to say the door is locked is a 1 way thing". The ladder
# asked once by a line over the head (0.94.1) and the next step went; the
# one-way door lifted its planks for a player in the arena who could not walk
# through, and a locked one said nothing. Now every step on the ladder puts up
# "Leave the Endless?" (leaveprompt.gd) and only its Leave makes the trip, and
# the door says it is locked - and, from the arena, that it only opens one way.
func _test_the_ladder_asks_first() -> void:
	section("THE LADDER ASKS FIRST, AND THE DOOR SAYS IT IS LOCKED - a Leave card every step, a one-way door that says so (0.176.4)")
	const Prompt := preload("res://src/ui/minigames/leaveprompt.gd")
	const Chest := preload("res://src/world/endless/endlesschest.gd")
	const LadderScript := preload("res://src/world/ladder.gd")
	const Door := preload("res://scene/crypt/door.tscn")

	# ---- what the card says ----
	check("the card asks where you would leave", Prompt.words_for("the Endless", 0) == "Leave the Endless?",
		Prompt.words_for("the Endless", 0))
	check("  and, with loot in the chest, that your next Go empties it",
		Prompt.words_for("the Endless", 12) == "Leave the Endless? Your chest holds 12 - your next Go empties it.",
		Prompt.words_for("the Endless", 12))

	# ---- the chest holds the player every step, and asks the card ----
	var card: Control = Prompt.new()
	add_child(card)
	var chest: Node2D = Chest.new()
	chest.set("chest_request", func(_game: String, _slot: int) -> Dictionary: return {"ok": false})
	chest.set("slot_now", func() -> int: return 0)
	chest.set("prompt", card)
	add_child(chest)
	chest.global_position = Vector2(-63000, -63000)
	await get_tree().process_frame
	var body := Node2D.new()
	body.set_script(_fallen_body_script())
	add_child(body)
	var asked: Array = []
	for i in 3:
		asked.append(bool(chest.call("holds_ladder", null, body)))
	check("an empty chest still holds you at the ladder, every step", asked == [true, true, true], asked)
	check("  and the card asks \"Leave the Endless?\"", card.visible and (card.get("words") as Label).text == "Leave the Endless?",
		(card.get("words") as Label).text)
	chest.call("note_used", 5)
	check("  with loot, every step too, and the card says what is in it",
		bool(chest.call("holds_ladder", null, body)) and bool(chest.call("holds_ladder", null, body))
		and (card.get("words") as Label).text.find("Your chest holds 5") != -1, (card.get("words") as Label).text)
	check("  no line over the head while there is a card to ask on", (body.get("notices") as Array).is_empty(),
		body.get("notices"))
	chest.set("prompt", null)
	# No HUD either: one an earlier section left would be handed a card.
	var huds: Array = get_tree().get_nodes_in_group(&"hud")
	for hud in huds:
		(hud as Node).remove_from_group(&"hud")
	check("  and with no card at all it still holds you, and says it over the head",
		bool(chest.call("holds_ladder", null, body)) and (body.get("notices") as Array).size() == 1
		and str((body.get("notices") as Array)[0]).begins_with("Leave the Endless?"), body.get("notices"))
	for hud in huds:
		if is_instance_valid(hud):
			(hud as Node).add_to_group(&"hud")
	var src: String = _code_src("res://src/world/endless/endlesschest.gd")
	check("  the ask-once flag is gone", src.find("_ladder_warned") == -1)

	# ---- the card: Stay, Leave, keys, stepping off ----
	var trip_script := GDScript.new()
	trip_script.source_code = "extends Area2D\nvar trips: int = 0\nfunc leave() -> void:\n\ttrips += 1\n"
	trip_script.reload()
	var ladder := Area2D.new()
	ladder.set_script(trip_script)
	add_child(ladder)
	card.call("ask", "Leave the Endless?", ladder, body)
	(card.get("stay_button") as Button).pressed.emit()
	check("Stay takes the card down and makes no trip", not card.visible and int(ladder.get("trips")) == 0)
	card.call("ask", "Leave the Endless?", ladder, body)
	(card.get("leave_button") as Button).pressed.emit()
	check("  Leave takes it down and makes the ladder's trip", not card.visible and int(ladder.get("trips")) == 1,
		ladder.get("trips"))
	check("  its buttons take no keys - the interact key at the chest can never say Leave",
		(card.get("leave_button") as Button).focus_mode == Control.FOCUS_NONE
		and (card.get("stay_button") as Button).focus_mode == Control.FOCUS_NONE)

	# Stepping off: a real ladder's area and a body, through physics.
	var area := Area2D.new()
	area.collision_layer = 0
	area.collision_mask = 4
	var ring := CollisionShape2D.new()
	var round_shape := CircleShape2D.new()
	round_shape.radius = 20.0
	ring.shape = round_shape
	area.add_child(ring)
	add_child(area)
	area.global_position = Vector2(-64000, -64000)
	area.reset_physics_interpolation()
	var walker := CharacterBody2D.new()
	walker.collision_layer = 4
	walker.collision_mask = 0
	var feet := CollisionShape2D.new()
	var feet_shape := CircleShape2D.new()
	feet_shape.radius = 6.0
	feet.shape = feet_shape
	walker.add_child(feet)
	add_child(walker)
	walker.global_position = area.global_position
	walker.reset_physics_interpolation()
	# A new area hears a body only a few ticks in: two were not enough.
	for i in 5:
		await get_tree().physics_frame
	card.call("ask", "Leave the Endless?", area, walker)
	card.call("_process", 0.1)
	check("  the card stays while you stand on the ladder", card.visible and bool(card.call("still_on")))
	walker.global_position = area.global_position + Vector2(0, 80)
	walker.reset_physics_interpolation()
	for i in 5:
		await get_tree().physics_frame
	card.call("_process", 0.1)
	check("  and goes when you step off it", not card.visible)

	# ---- the ladder: held first, the trip once ----
	var ladder_src: String = _code_src("res://src/world/ladder.gd")
	var enter: String = _func_body(ladder_src, "func _on_body_entered(")
	check("the ladder asks its guards before it starts the trip",
		enter.find("held_back(body)") != -1 and enter.find("leave()") > enter.find("held_back(body)"))
	var trip: String = _func_body(ladder_src, "func leave(")
	check("  and its trip runs once: can_teleport goes false before the scene changes",
		trip.find("can_teleport = false") != -1 and trip.find("can_teleport = false") < trip.find("SceneTransition.change_scene"))
	check("  the chest is a ladder guard", src.find("add_to_group(&\"ladder_guard\")") != -1)
	var real_ladder: Area2D = LadderScript.new()
	check("  a ladder has leave(), for the card to call", real_ladder.has_method("leave"))
	real_ladder.free()

	# ---- the door says why it stays shut ----
	var door: Node2D = Door.instantiate()
	add_child(door)
	door.global_position = Vector2(-65000, -65000)
	door.call("one_way", true)
	var gap_y: float = (door.get_node("body/shut") as CollisionShape2D).global_position.y
	var player := Node2D.new()
	player.set_script(_fallen_body_script())
	var player_feet := CollisionShape2D.new()
	player_feet.position = Vector2(0, 13)
	player.add_child(player_feet)
	add_child(player)
	door.set("_player_nearby", player)
	var notices: Array = player.get("notices")

	player.global_position = Vector2(door.global_position.x, gap_y - 40.0)
	door.call("work")
	check("from the arena, a one-way door never opens", not bool(door.call("is_open")))
	check("  and says it only opens one way", notices.size() == 1 and str(notices[-1]) == "The door is locked - it only opens one way.",
		notices)
	player.global_position = Vector2(door.global_position.x, gap_y - 6.0)
	check("  by the feet, not the origin: pressed to it from the corridor, origin over the gap, it is the near side",
		not bool(door.call("far_side", player)))
	player.global_position = Vector2(door.global_position.x, gap_y + 30.0)
	door.call("work")
	check("  from the corridor, unlocked, it opens as ever", bool(door.call("is_open")) and notices.size() == 1)
	door.call("_show", false, false)
	door.call("lock", true)
	door.call("work")
	check("locked, from the corridor, it stays shut and says it is locked",
		not bool(door.call("is_open")) and str(notices[-1]) == "The door is locked.", notices)
	player.global_position = Vector2(door.global_position.x, gap_y - 40.0)
	door.call("work")
	check("  locked, from the arena, it says it only opens one way",
		not bool(door.call("is_open")) and str(notices[-1]) == "The door is locked - it only opens one way.", notices)
	door.call("lock", false)
	door.call("one_way", false)
	door.call("work")
	check("  a door that is not one way opens from either side", bool(door.call("is_open")))

	for node in [card, chest, body, ladder, area, walker, door, player]:
		if is_instance_valid(node):
			(node as Node).queue_free()
	await get_tree().process_frame
	print("  the ladder asks first, the door says it is locked: done")


# =============================================================================
# EVERY CLASS REGENERATES WALKING (0.176.5)
# =============================================================================
# The owner: "warrior seems to be the only char that regends while moving".
# Measured here before the fix: warrior, mage and healer came back walking;
# the tank did not - its own loop (tank.gd _handle_moving()) still called
# _set_active() on every step, the one branch 0.117.0's "walking no longer
# stops regeneration" never reached (that check read player.gd's loop only).
# This walks each class's real scene through its own _physics_process.
func _test_every_class_regenerates_walking() -> void:
	section("EVERY CLASS REGENERATES WALKING - each class's own loop, walked for three seconds (0.176.5)")
	var holder := Node2D.new()
	add_child(holder)
	holder.global_position = Vector2(-70000, -70000)
	var came_back: Dictionary = {}
	for cls in ["warrior", "mage", "healer", "tank"]:
		var hero: Node2D = (load("res://scene/characters/%s.tscn" % cls) as PackedScene).instantiate()
		holder.add_child(hero)
		hero.set_physics_process(false)
		await get_tree().process_frame
		hero.set("hp", int(hero.get("max_hp")) / 2)
		hero.set("mana", int(hero.get("max_mana")) / 2)
		var hp_was: int = int(hero.get("hp"))
		var mana_was: int = int(hero.get("mana"))
		var x_was: float = hero.global_position.x
		Input.action_press("move_right")
		for i in 240:
			hero.call("_physics_process", 1.0 / 80.0)
		Input.action_release("move_right")
		came_back[cls] = [int(hero.get("hp")) > hp_was, int(hero.get("mana")) > mana_was,
			hero.global_position.x > x_was + 1.0]
		hero.queue_free()
	for cls in came_back.keys():
		var said: Array = came_back[cls]
		check("the %s walks, and its health and mana come back as it does" % cls,
			bool(said[2]) and bool(said[0]) and bool(said[1]), said)
	var tank_walk: String = _func_body(_code_src("res://src/characters/tank.gd"), "func _handle_moving(")
	check("  the tank's own walk calls no _set_active()", tank_walk != "" and not tank_walk.contains("_set_active()"))
	holder.queue_free()
	await get_tree().process_frame
	print("  every class regenerates walking: done")


# =============================================================================
# THE FORGE'S ANVIL DOES NOT CRAFT (0.176.5)
# =============================================================================
# The owner: "holding e on anvil opens craft menu". The Forge stands the town
# smith's anvil scene in its middle, and its first press opened the smith
# window over the forge, whose own hold lights it and works the hammer. The
# anvil has `crafts` now; the Forge sets it false.
func _test_the_forge_anvil_does_not_craft() -> void:
	section("THE FORGE'S ANVIL DOES NOT CRAFT - the smith's window only in town (0.176.5)")
	const AnvilScene := preload("res://scene/interactables/anvil.tscn")
	var stub := GDScript.new()
	stub.source_code = "extends Node\nvar opened: int = 0\nfunc open_smith(_anvil: Node, _who: Node) -> void:\n\topened += 1\n"
	stub.reload()
	var huds: Array = get_tree().get_nodes_in_group(&"hud")
	for hud in huds:
		(hud as Node).remove_from_group(&"hud")
	var fake_hud := Node.new()
	fake_hud.set_script(stub)
	fake_hud.add_to_group(&"hud")
	add_child(fake_hud)
	var who := Node2D.new()
	add_child(who)
	who.global_position = Vector2(-71000, -71000)
	var anvil: Area2D = AnvilScene.instantiate()
	add_child(anvil)
	anvil.global_position = who.global_position
	await get_tree().process_frame
	anvil.set("spawn_timer", 0.0)
	anvil.set("player_in_range", who)
	anvil.set("crafts", false)
	Input.action_press("interact")
	anvil.call("_process", 0.016)
	Input.action_release("interact")
	check("an anvil that does not craft opens nothing on interact",
		int(fake_hud.get("opened")) == 0 and not bool(anvil.get("_is_open")))
	await get_tree().process_frame
	anvil.set("crafts", true)
	Input.action_press("interact")
	anvil.call("_process", 0.016)
	Input.action_release("interact")
	check("  the smith's anvil still opens its window (the case is real)",
		int(fake_hud.get("opened")) == 1 and bool(anvil.get("_is_open")), fake_hud.get("opened"))

	var forge: Node = (load("res://scene/forge.tscn") as PackedScene).instantiate()
	var in_forge: Node = forge.get_node_or_null("ysortworld/props/anvil")
	check("  the Forge's anvil is that scene, at ysortworld/props/anvil",
		in_forge != null and in_forge.get_script() != null
		and (in_forge.get_script() as Script).resource_path == "res://src/world/anvil.gd")
	forge.free()
	var run_ready: String = _func_body(_code_src("res://src/world/forge/forgerun.gd"), "func _ready(")
	check("  and the Forge switches its crafting off as it starts",
		run_ready.contains("area.get_node_or_null(\"ysortworld/props/anvil\")") and run_ready.contains("forge_anvil.set(\"crafts\", false)"))

	for node in [anvil, who, fake_hud]:
		if is_instance_valid(node):
			(node as Node).queue_free()
	for hud in huds:
		if is_instance_valid(hud):
			(hud as Node).add_to_group(&"hud")
	await get_tree().process_frame
	print("  the Forge's anvil does not craft: done")


# =============================================================================
# A SWALLOWED KEY STILL WAKES THE SCREEN (0.176.6)
# =============================================================================
# The owner, playing pinball on the keys: "the game went into sleep mode while
# playing". pinballscreen.gd takes every key in _input and marks it handled,
# and Settings - an autoload, first among the root's children - gets _input
# last, so two minutes of flippers looked like nobody. Settings listens to the
# root window's window_input now, which comes before any node can swallow it.
# Driven here with real events through Input.parse_input_event().
func _test_a_swallowed_key_still_counts() -> void:
	section("A SWALLOWED KEY STILL COUNTS - the screen rests for nobody, not for a pinball player (0.176.6)")
	var eater_script := GDScript.new()
	eater_script.source_code = "extends Node\nfunc _input(event: InputEvent) -> void:\n\tif event is InputEventKey:\n\t\tget_viewport().set_input_as_handled()\n"
	eater_script.reload()
	var eater := Node.new()
	eater.set_script(eater_script)
	add_child(eater)
	await get_tree().process_frame
	var long_ago: int = Time.get_ticks_msec() - 100000
	Settings.set("_last_input_msec", long_ago)
	var press := InputEventKey.new()
	press.keycode = KEY_Z
	press.physical_keycode = KEY_Z
	press.pressed = true
	Input.parse_input_event(press)
	await get_tree().process_frame
	var release := InputEventKey.new()
	release.keycode = KEY_Z
	release.physical_keycode = KEY_Z
	Input.parse_input_event(release)
	await get_tree().process_frame
	var heard_at: int = int(Settings.get("_last_input_msec"))
	check("a key a screen swallows (as pinball's flippers are) still tells the game a person is here",
		heard_at > long_ago + 50000, [long_ago, heard_at])
	check("  through the root window's window_input",
		get_tree().root.window_input.is_connected(Callable(Settings, "_on_window_input")))
	var settings_src: String = _code_src("res://src/systems/settings.gd")
	check("  and the pinball screen is one that swallows keys (the case is real)",
		_code_src("res://src/world/pinball/pinballscreen.gd").contains("get_viewport().set_input_as_handled()")
		and settings_src.contains("func _on_window_input("))
	Settings.note_input()
	eater.queue_free()
	await get_tree().process_frame
	print("  a swallowed key still counts: done")


# =============================================================================
# A RATTLED BALL FREEZES THE BUMPERS, THEN THEY THAW (0.176.6)
# =============================================================================
# The owner: "bumpers in pinball need to stop bumping after 3 taps to prevent
# ball from getting stuck on bumpers", then "perhaps they can freeze after 3
# hits then defrost". Before, of 132 balls dropped round the 11 bumpers the
# worst rattled 11 kicks in a row - bumper to bumper across a cluster, so
# counting each bumper's own hits barely helped (11 still). The ball counts
# its taps now; from the third in a rattle, every bumper it touches ices
# over for FREEZE_SECONDS, and thaws after. The drops below are that probe's
# five worst, replayed exactly (the same seeded draws), with and without.
const _RATTLE_SEED := 11
const _RATTLE_TRIES := 12
const _RATTLE_WORST := [[8, 9], [1, 11], [4, 9], [1, 0], [6, 4]]

func _test_a_rattled_bumper_freezes() -> void:
	section("A RATTLED BALL FREEZES THE BUMPERS, THEN THEY THAW - no ball kept on the bumpers (0.176.6)")
	const Run := preload("res://src/world/pinball/pinballrun.gd")
	var run = Run.new()
	run.headless = true
	run.seed_now = 7
	add_child(run)
	# ---- one bumper, by hand ----
	var bumper: Dictionary = run.bumpers[8]
	var ball: Dictionary = run.balls[0]
	ball["held"] = false
	var kicks: Array = []
	for i in 4:
		bumper["cool"] = 0.0
		ball["p"] = (bumper["p"] as Vector2) + Vector2(0, -35)
		ball["v"] = Vector2(0, 200)
		var scored: int = int(run.stats["bumpers"])
		run._hit_bumpers(ball)
		kicks.append([int(run.stats["bumpers"]) - scored, snappedf((ball["v"] as Vector2).y, 1.0)])
	check("three quick taps kick and score; the third freezes it; the fourth is a dead bounce, nothing scored",
		int(kicks[0][0]) == 1 and int(kicks[2][0]) == 1 and int(kicks[3][0]) == 0
		and float(kicks[2][1]) < -Run.BUMPER_KICK + 1.0 and float(kicks[3][1]) > -Run.BUMPER_KICK * 0.5
		and run.frozen(bumper) and int(run.stats["frozen"]) == 1, kicks)
	var other: Dictionary = run.bumpers[10]
	other["cool"] = 0.0
	ball["p"] = (other["p"] as Vector2) + Vector2(0, -35)
	ball["v"] = Vector2(0, 200)
	run._hit_bumpers(ball)
	check("  and a different bumper the rattling ball reaches ices before it can kick",
		run.frozen(other) and (ball["v"] as Vector2).y > -Run.BUMPER_KICK * 0.5, ball["v"])
	check("  it looks iced while frozen", is_equal_approx(run.ice_share(bumper), 1.0))
	ball["held"] = true
	run.step_frames(int(Run.FREEZE_SECONDS * Run.FPS * 0.8))
	var thawing: float = run.ice_share(bumper)
	run.step_frames(int(Run.FREEZE_SECONDS * Run.FPS * 0.25))
	check("  and thaws: the ice fades over the last of its time, then it kicks again",
		thawing > 0.0 and thawing < 1.0 and not run.frozen(bumper) and run.ice_share(bumper) == 0.0, [thawing])
	ball["held"] = false
	for i in 4:
		bumper["cool"] = 0.0
		ball["since_bump"] = Run.BUMPER_RATTLE + 0.5
		ball["p"] = (bumper["p"] as Vector2) + Vector2(0, -35)
		ball["v"] = Vector2(0, 200)
		run._hit_bumpers(ball)
	check("  taps further apart than a rattle never freeze it", not run.frozen(bumper))
	run.free()

	# ---- the probe's five worst drops, replayed ----
	var worst: Array = []
	for freezing in [false, true]:
		var rng := RandomNumberGenerator.new()
		rng.seed = _RATTLE_SEED
		var longest: int = 0
		for bi in 11:
			for t in _RATTLE_TRIES:
				var ang: float = rng.randf() * TAU
				var reach: float = rng.randf_range(42.0, 90.0)
				var vx: float = rng.randf_range(-300, 300)
				var vy: float = rng.randf_range(-300, 300)
				if not _RATTLE_WORST.has([bi, t]):
					continue
				var table = Run.new()
				table.headless = true
				table.seed_now = 7
				add_child(table)
				var tb: Dictionary = table.balls[0]
				tb["held"] = false
				tb["p"] = (table.bumpers[bi]["p"] as Vector2) + Vector2(cos(ang), sin(ang)) * reach
				tb["v"] = Vector2(vx, vy)
				var was: int = int(table.stats["bumpers"])
				var in_a_row: int = 0
				var quiet_frames: int = 0
				for f in 600:
					if not freezing:
						tb["rattle"] = 0
					table.step_frames(1)
					var now: int = int(table.stats["bumpers"])
					if now > was:
						in_a_row += now - was
						quiet_frames = 0
					else:
						quiet_frames += 1
						if quiet_frames > int(Run.BUMPER_RATTLE * Run.FPS):
							in_a_row = 0
					longest = maxi(longest, in_a_row)
					was = now
				table.free()
		worst.append(longest)
	check("the probe's worst drops: %d kicks in a row with no freezing, at most %d now" % [int(worst[0]), Run.FREEZE_AFTER + 1],
		int(worst[0]) >= 9 and int(worst[1]) <= Run.FREEZE_AFTER + 1, worst)
	await get_tree().process_frame
	print("  a rattled ball freezes the bumpers: done")


# SLIMES MERGE (0.177.0) - the owner, of the Endless: "slimes merge ... into
# bigger ones", "x amount of x6 increases to the next one", "a total of 5000
# that merge into 1 then the merge will stop", and a hit worth its size
# ("it only get smaller as players are attacking"). Pictured first in his
# mock-up videos. Alone only for now: a party's copies cannot yet agree on a
# merge, so with merging off a swarm plays exactly as before.
func _test_slimes_merge() -> void:
	section("SLIMES MERGE (0.177.0): two rested slimes in a cell become one; it grows through the sizes, is hit for its size and sheds as it falls")
	const SwarmScript := preload("res://src/world/endless/swarm.gd")
	var sizes: Array = []
	for inside in [1, 2, 3, 8, 9, 27, 80, 81, 243, 729, 2187, 4999, 5000]:
		sizes.append(int(SwarmScript.size_for(inside)))
	check("the sizes: 1, 3, 9, 27, 81, 243, 729, 2,187 and 5,000 inside are 1, 2, 3, 4, 6, 8, 12, 16 and 20 times a slime",
		sizes == [1, 1, 2, 2, 3, 4, 4, 6, 8, 12, 16, 16, 20], sizes)
	var world := Node2D.new()
	add_child(world)
	var swarm: Node2D = SwarmScript.new()
	swarm.set("arena", Rect2(0, 0, 1600, 1400))
	world.add_child(swarm)
	await get_tree().process_frame
	swarm.set_process(false)
	swarm.set_physics_process(false)
	swarm.set("max_hp", 10.0)
	var far := Vector2(1500, 1300)
	# ---- off: as before ----
	swarm.call("spawn", 2, Vector2(-9999, -9999))
	_put_slimes(swarm, [0, 1], Vector2(400, 400))
	swarm.set("_clock", 100.0)
	swarm.call("_step", far, true)
	check("merging off (a party, the Crowned, the Testing Ground): two rested slimes on one spot stay two",
		int(swarm.get("alive")) == 2, swarm.get("alive"))
	# ---- on, but newborn ----
	swarm.call("clear")
	swarm.set("merging", true)
	swarm.call("spawn", 2, Vector2(-9999, -9999))
	_put_slimes(swarm, [0, 1], Vector2(400, 400))
	swarm.call("_step", far, true)
	check("  on: two newborns on one spot do not merge before MERGE_FIRST", int(swarm.get("alive")) == 2)
	# ---- on, rested ----
	swarm.set("_clock", float(swarm.get("_clock")) + SwarmScript.MERGE_FIRST)
	_put_slimes(swarm, [0, 1], Vector2(400, 400))
	swarm.call("_step", far, true)
	var held: PackedInt32Array = swarm.get("held")
	var hp: PackedFloat32Array = swarm.get("hp")
	var keeper: int = 0 if int((swarm.get("state") as PackedByteArray)[0]) == 1 else 1
	check("  rested, they become one: one on the map, two inside, both slimes' health",
		int(swarm.get("alive")) == 1 and held[keeper] == 2 and is_equal_approx(hp[keeper], 20.0),
		[swarm.get("alive"), held[keeper], hp[keeper]])
	swarm.call("_step", far, true)
	check("  and it rests MERGE_REST before it merges again",
		float((swarm.get("rest") as PackedFloat32Array)[keeper]) > float(swarm.get("_clock")))
	# ---- a big one: hit for its size, sheds, shrinks ----
	swarm.call("clear")
	swarm.call("spawn", 1, Vector2(-9999, -9999))
	_make_big(swarm, 0, 729, 10.0)
	swarm.set("slain", 0)
	swarm.set("my_slain", 0)
	swarm.call("hurt", 0, 10.0)
	held = swarm.get("held")
	var dying: int = 0
	var states: PackedByteArray = swarm.get("state")
	for i in int(swarm.get("_high")):
		if states[i] == 2:
			dying += 1
	check("a 729 (12x) hit for one slime's health loses 12: 717 left, 12 slain and yours, drawn 8x now, a few small ones thrown up dying",
		held[0] == 717 and int(swarm.get("slain")) == 12 and int(swarm.get("my_slain")) == 12
		and is_equal_approx(float((swarm.get("size_x") as PackedFloat32Array)[0]), 8.0)
		and dying >= 1 and dying <= SwarmScript.SHED_POPS and int(swarm.get("alive")) == 1,
		[held[0], swarm.get("slain"), swarm.get("my_slain"), (swarm.get("size_x") as PackedFloat32Array)[0], dying])
	swarm.call("hurt", 0, 1.0)
	check("  a blow worth less than a slime (1 x 8 of 10) takes part of one: nothing more slain until a whole one is gone",
		int((swarm.get("held") as PackedInt32Array)[0]) == 717 and int(swarm.get("slain")) == 12,
		[(swarm.get("held") as PackedInt32Array)[0], swarm.get("slain")])
	swarm.call("_write_buffer")
	var buf: PackedFloat32Array = swarm.get("_buffer")
	var big_scale: float = 0.0
	var small_scale: float = 0.0
	for k in int(swarm.get("drawn")):
		if is_equal_approx(buf[k * 16 + 3], (swarm.get("px") as PackedFloat32Array)[0]) \
				and is_equal_approx(buf[k * 16 + 7], (swarm.get("py") as PackedFloat32Array)[0]):
			big_scale = buf[k * 16]
		else:
			small_scale = buf[k * 16 + 5]
	check("  it is drawn at its size (the instance's scale), a small one dying beside it at 1",
		is_equal_approx(big_scale, 8.0) and is_equal_approx(small_scale, 1.0), [big_scale, small_scale])
	swarm.set("slain", 0)
	swarm.call("hurt", 0, 999999.0)
	check("  and its death is every slime still inside it", int(swarm.get("slain")) == 717 and int(swarm.get("alive")) == 0,
		swarm.get("slain"))
	# ---- the most, and taking in ----
	swarm.call("clear")
	swarm.call("spawn", 2, Vector2(-9999, -9999))
	_make_big(swarm, 0, 4000, 10.0)
	_make_big(swarm, 1, 1500, 10.0)
	check("nothing holds more than MERGE_MOST (5,000, the boss): 4,000 and 1,500 do not merge",
		not bool(swarm.call("merge_slimes", 0, 1)) and int(swarm.get("alive")) == 2)
	swarm.call("clear")
	swarm.call("spawn", 4, Vector2(-9999, -9999))
	_make_big(swarm, 0, 81, 10.0)
	_put_slimes(swarm, [0], Vector2(800, 700))
	_put_slimes(swarm, [1], Vector2(800 + 24, 700))
	_put_slimes(swarm, [2], Vector2(800 - 10, 700 + 20))
	_put_slimes(swarm, [3], Vector2(800 + 200, 700))
	swarm.set("_clock", float(swarm.get("_clock")) + SwarmScript.MERGE_FIRST + 1.0)
	var rests: PackedFloat32Array = swarm.get("rest")
	rests[0] = 0.0
	swarm.set("rest", rests)
	swarm.call("_step", far, true)
	check("  a big one (27 or more) takes in rested slimes round it, in other cells, not one far off",
		int((swarm.get("held") as PackedInt32Array)[0]) == 83 and int(swarm.get("alive")) == 2,
		[(swarm.get("held") as PackedInt32Array)[0], swarm.get("alive")])
	# ---- merging off again: a big one left is hit as it was dealt ----
	swarm.set("merging", false)
	swarm.set("slain", 0)
	var hp_was: float = (swarm.get("hp") as PackedFloat32Array)[0]
	swarm.call("hurt", 0, 10.0)
	check("  with merging off a blow on a big one is worth what was dealt (every party copy takes it alike)",
		is_equal_approx((swarm.get("hp") as PackedFloat32Array)[0], hp_was - 10.0), [hp_was, (swarm.get("hp") as PackedFloat32Array)[0]])
	# ---- the stand-in's hurtbox grows ----
	const ProxyScript := preload("res://src/world/endless/swarmproxy.gd")
	var proxy: Node2D = ProxyScript.new()
	world.add_child(proxy)
	proxy.call("set_size", 6.0)
	check("a stand-in on a big one has a hurtbox its size",
		(proxy.get("_box") as Node2D).scale == Vector2(6, 6) and is_equal_approx(float(proxy.get("size_now")), 6.0))
	world.queue_free()
	await get_tree().process_frame
	# ---- the run: alone only ----
	var run_code: String = _code_src("res://src/world/endless/endlessrun.gd")
	check("the run merges alone and never in a party: on at its start as not shared(), off once somebody comes in",
		_func_body(run_code, "func start(").contains("swarm.set(\"merging\", not shared())")
		and _func_body(run_code, "func _timed_process(").contains("swarm.set(\"merging\", false)"))
	print("  slimes merge: done")


func _put_slimes(swarm: Node2D, slots: Array, at: Vector2) -> void:
	var px: PackedFloat32Array = swarm.get("px")
	var py: PackedFloat32Array = swarm.get("py")
	var bx: PackedFloat32Array = swarm.get("bx")
	var by: PackedFloat32Array = swarm.get("by")
	for i in slots:
		px[i] = at.x
		py[i] = at.y
		bx[i] = at.x
		by[i] = at.y
	swarm.set("px", px)
	swarm.set("py", py)
	swarm.set("bx", bx)
	swarm.set("by", by)


func _make_big(swarm: Node2D, i: int, inside: int, one: float) -> void:
	"""Slot `i` as a slime of `inside`, each `one` health, at full health."""
	var held: PackedInt32Array = swarm.get("held")
	var unit: PackedFloat32Array = swarm.get("unit")
	var hp: PackedFloat32Array = swarm.get("hp")
	var grown: PackedFloat32Array = swarm.get("size_x")
	held[i] = inside
	unit[i] = one
	hp[i] = one * float(inside)
	grown[i] = (load("res://src/world/endless/swarm.gd") as GDScript).size_for(inside)
	swarm.set("held", held)
	swarm.set("unit", unit)
	swarm.set("hp", hp)
	swarm.set("size_x", grown)
	swarm.set("_had_big", true)


# THE LOADING SCREEN (0.178.0) - the owner: "when character loads in we want
# a loading screen to load everything instead of stalling the player making
# the game look broken the moment they log in". Measured (zz/enterbench.gd):
# the town made in one frame of a quarter second, then the graphics warm-up's
# frame of 0.7 s and a second of stutter, all in front of the player.
func _test_the_loading_screen() -> void:
	section("THE LOADING SCREEN (0.178.0): up from Play until the town is built, warmed, met and steady; never stuck")
	const Screen := preload("res://src/ui/menus/loadingscreen.gd")
	var screen: CanvasLayer = Screen.put_up(get_tree(), "elusion")
	screen.set_process(false)
	check("it goes up on the tree's root, over the scene fade and under the sign-out card, and holds the player still",
		screen.get_parent() == get_tree().root and screen.layer > 100 and screen.layer < 120 and GameState.loading_screen)
	var here: Node = get_tree().current_scene
	screen.call("advance", 0.016, here, null, false, 0.5)
	var loading_bar: float = float(screen.get("bar"))
	check("  loading the town: the bar follows the file's own progress",
		int(screen.get("step")) == Screen.Step.LOADING and loading_bar > 0.0 and loading_bar < Screen.BAR_AT[Screen.Step.BUILDING])
	screen.call("advance", 0.016, here, null, false, 1.0)
	check("  loaded: building the town", int(screen.get("step")) == Screen.Step.BUILDING)
	var town := Node.new()
	add_child(town)
	var hero := Node2D.new()
	town.add_child(hero)
	var warm := Node.new()
	warm.name = "shaderwarm"
	town.add_child(warm)
	for f in Screen.ARRIVE_FRAMES + 2:
		screen.call("advance", 0.016, town, hero, false, 1.0)
	check("  arrived, with the graphics warm-up still drawing: warming up the graphics",
		int(screen.get("step")) == Screen.Step.WARMING, screen.get("step"))
	warm.free()
	screen.call("advance", 0.016, town, hero, false, 1.0)
	screen.call("advance", Screen.MEET_MOST * 0.5, town, hero, false, 1.0)
	check("  warmed: meeting the other players, waiting on the presence link's welcome",
		int(screen.get("step")) == Screen.Step.MEETING)
	screen.call("advance", 0.016, town, hero, true, 1.0)
	screen.call("advance", 0.3, town, hero, true, 1.0)
	screen.call("advance", 0.2, town, hero, true, 1.0)
	check("  welcomed: almost there, and a slow frame starts the steady count again",
		int(screen.get("step")) == Screen.Step.SETTLING)
	for f in 10:
		screen.call("advance", 0.05, town, hero, true, 1.0)
	check("  steady for CALM_SECONDS: ready, the bar full, fading",
		int(screen.get("step")) == Screen.Step.DONE and is_equal_approx(float(screen.get("bar")), 1.0) and GameState.loading_screen)
	screen.call("advance", Screen.FADE_SECONDS + 0.01, town, hero, true, 1.0)
	await get_tree().process_frame
	check("  faded out: gone, and the player is free", not is_instance_valid(screen) and not GameState.loading_screen)
	# ---- never stuck ----
	screen = Screen.put_up(get_tree(), "elusion")
	screen.set_process(false)
	var warm2 := Node.new()
	warm2.name = "examplewarm"
	town.add_child(warm2)
	for f in 8:
		screen.call("advance", 0.016, town, hero, false, 1.0)
	for k in int(Screen.HOLD_MOST / 0.5) + 1:
		screen.call("advance", 0.5, town, hero, false, 1.0)
	check("a warm-up that never ends: ready anyway HOLD_MOST after arriving",
		int(screen.get("step")) == Screen.Step.DONE)
	Screen.lift_now(get_tree())
	await get_tree().process_frame
	screen = Screen.put_up(get_tree(), "elusion")
	screen.set_process(false)
	var login := Node.new()
	add_child(login)
	for k in int(Screen.ELSEWHERE_MOST / 0.25) + 1:
		screen.call("advance", 0.25, login, null, false, 0.3)
	check("  a trip that went elsewhere (a scene with no player - logged out while it loaded): it goes",
		int(screen.get("step")) == Screen.Step.DONE)
	var other: CanvasLayer = Screen.put_up(get_tree(), "elusion")
	await get_tree().process_frame
	check("  a second one replaces the first, still holding",
		not is_instance_valid(screen) and is_instance_valid(other) and GameState.loading_screen)
	Screen.lift_now(get_tree())
	await get_tree().process_frame
	check("  a failed load lifts it at once: gone, the player free", not is_instance_valid(other) and not GameState.loading_screen)
	town.queue_free()
	login.queue_free()
	# ---- the wiring ----
	var select_code: String = _code_src("res://src/ui/menus/characterselect.gd")
	var enter: String = _func_body(select_code, "func _enter_world(")
	check("character select puts it up as Play starts the world, before the town is taken",
		enter.find("LoadingScreen.put_up(") >= 0 and enter.find("LoadingScreen.put_up(") < enter.find("AreaRegistry.scene_for("))
	check("  and lifts it on both failures, so their lines are seen",
		enter.contains("LoadingScreen.lift_now(get_tree())\n\t\t\t\t_slot_labels()[idx].text = \"The world did not finish")
		and enter.contains("LoadingScreen.lift_now(get_tree())\n\t\t_entering = false"))
	var player_code: String = _code_src("res://src/characters/player.gd")
	var walk: String = _func_body(player_code, "func _read_move_direction(")
	var tick: String = _func_body(player_code, "func _physics_process(")
	check("the player neither walks nor swings under it",
		walk.find("if GameState.loading_screen:") >= 0 and walk.find("if GameState.loading_screen:") < walk.find("Input.is_action_pressed")
		and tick.contains("if GameState.loading_screen:\n\t\tattack_pressed = false")
		and tick.find("if GameState.loading_screen:") < tick.find("if attack_pressed:\n\t\tattack_action()"))
	var talk_code: String = _code_src("res://src/shared/talk.gd")
	var arrive_wait: String = _func_body(talk_code, "func _wait_to_arrive(")
	check("  and the hero's arrival line waits until it has lifted",
		arrive_wait.find("if GameState.loading_screen:\n\t\treturn") >= 0
		and arrive_wait.find("if GameState.loading_screen:") < arrive_wait.find("wait_left -= delta"))
	print("  the loading screen: done")


# THE MAGNET AND THE TIDE (0.179.0) - the owner: "slimes to converge no matter
# what size it only grows when it hits the number slimes should have a slight
# magnet pull that pulls other slimes into it the biggest slimes have the
# biggest pull", and "water is not pushing enemies".
const _FAKE_WATER := "extends Node\nvar side: int = 0\nvar rect := Rect2()\nvar coming: bool = true\n\n\nfunc flood() -> Rect2:\n\treturn rect\n\n\nfunc coming_in() -> bool:\n\treturn coming\n"

func _test_the_magnet_and_the_tide() -> void:
	section("THE MAGNET AND THE TIDE (0.179.0): merged slimes pull in smaller ones and take in what touches them; the tide carries slimes to its front")
	const SwarmScript := preload("res://src/world/endless/swarm.gd")
	var world := Node2D.new()
	add_child(world)
	var swarm: Node2D = SwarmScript.new()
	swarm.set("arena", Rect2(0, 0, 1600, 1400))
	world.add_child(swarm)
	await get_tree().process_frame
	swarm.set_process(false)
	swarm.set_physics_process(false)
	swarm.set("max_hp", 10.0)
	swarm.set("speed", 40.0)
	swarm.set("merging", true)
	# ---- the pull: the same slime, the same stopped clock (_SWARM_CLOCK), once
	# beside a 6x and once beside a plain slime - the difference is the pull ----
	var pulled_dy: float = await _pull_run(81)
	var plain_dy: float = await _pull_run(1)
	check("a 6x (81 inside) pulls a slime 70 px off toward it as both chase the player; beside a plain slime it is not pulled",
		pulled_dy - plain_dy > 6.0, [pulled_dy, plain_dy])
	var pull_small: float = minf(SwarmScript.PULL_MOST, SwarmScript.PULL_BASE + SwarmScript.PULL_GROW * 1.0)
	var pull_big: float = minf(SwarmScript.PULL_MOST, SwarmScript.PULL_BASE + SwarmScript.PULL_GROW * 20.0)
	check("  the biggest pull hardest and furthest: a 1x a slight nudge close by, a 20x nearly a step from far off",
		pull_small < 0.2 and pull_big > 0.9 and SwarmScript.PULL_REACH_BASE + SwarmScript.PULL_REACH * 20.0 > 200.0
		and SwarmScript.PULL_REACH_BASE + SwarmScript.PULL_REACH < 30.0, [pull_small, pull_big])
	# ---- any size takes in what touches it ----
	swarm.call("clear")
	swarm.call("spawn", 2, Vector2(-9999, -9999))
	_make_big(swarm, 0, 2, 10.0)
	_put_slimes(swarm, [0], Vector2(399, 400))
	_put_slimes(swarm, [1], Vector2(406, 400))
	swarm.set("_clock", float(swarm.get("_clock")) + SwarmScript.MERGE_FIRST + 1.0)
	swarm.call("_step", Vector2(1500, 1300), true)
	check("any merged slime takes in a rested one touching it, in the next cell (2 inside - it was 27 and up)",
		int((swarm.get("held") as PackedInt32Array)[0]) == 3 and int(swarm.get("alive")) == 1,
		[(swarm.get("held") as PackedInt32Array)[0], swarm.get("alive")])
	check("  and it is still drawn 1x until it holds 3: it grows only at the numbers",
		is_equal_approx(float(SwarmScript.size_for(2)), 1.0) and is_equal_approx(float(SwarmScript.size_for(3)), 2.0))
	# ---- the tide ----
	var water_script := GDScript.new()
	water_script.source_code = _FAKE_WATER
	water_script.reload()
	var water: Node = water_script.new()
	water.add_to_group(&"water_arena")
	water.set("rect", Rect2(0, 0, 300, 1400))
	world.add_child(water)
	swarm.call("clear")
	swarm.call("spawn", 2, Vector2(-9999, -9999))
	_put_slimes(swarm, [0], Vector2(100, 500))
	_put_slimes(swarm, [1], Vector2(800, 500))
	swarm.call("_step", Vector2(1500, 500), true)
	var carried: float = (swarm.get("px") as PackedFloat32Array)[0]
	var wet: bool = float((swarm.get("rest") as PackedFloat32Array)[0]) <= float(swarm.get("_clock"))
	var dry: bool = float((swarm.get("rest") as PackedFloat32Array)[1]) > float(swarm.get("_clock"))
	check("the tide coming in carries a slime it reaches to its front, packed just past it - not left in the wall of water",
		carried > 300.0 and carried <= 300.0 + 1.0 + SwarmScript.TIDE_PACK + 1.0, carried)
	check("  and a wet slime may merge at once; a dry one still rests", wet and dry,
		[wet, dry, (swarm.get("rest") as PackedFloat32Array)[0], (swarm.get("rest") as PackedFloat32Array)[1], swarm.get("_clock")])
	water.set("coming", false)
	_put_slimes(swarm, [0], Vector2(200, 500))
	_put_slimes(swarm, [1], Vector2(800, 500))
	var vx: PackedFloat32Array = swarm.get("vx")
	var vy: PackedFloat32Array = swarm.get("vy")
	vx.fill(0.0)
	vy.fill(0.0)
	swarm.set("vx", vx)
	swarm.set("vy", vy)
	swarm.call("_step", Vector2(1500, 500), true)
	var waded: float = (swarm.get("px") as PackedFloat32Array)[0] - 200.0
	var walked: float = (swarm.get("px") as PackedFloat32Array)[1] - 800.0
	check("  standing water: a slime in it wades (about WADE of a step), not carried out",
		waded > 0.0 and walked > 0.0 and waded < walked * 0.8 and (swarm.get("px") as PackedFloat32Array)[0] < 300.0,
		[waded, walked])
	var slots: PackedInt32Array = swarm.call("take_slots", 1)
	swarm.call("_place", slots[0], Vector2(50, 900), 0.5, 1, 10.0, 0)
	var born_x: float = (swarm.get("px") as PackedFloat32Array)[slots[0]]
	check("  a slime born in the water floats up to its front",
		born_x > 300.0 and born_x <= 300.0 + 1.0 + SwarmScript.TIDE_PACK + 1.0, born_x)
	world.queue_free()
	await get_tree().process_frame
	print("  the magnet and the tide: done")


# WAITERS WALK IN (0.179.0) - the owner, spawning hundreds into the Testing
# Ground: "if i spawn in more enemies through testing they just stand there".
# 64 fight a player at once (SEATS, 0.76.0); the rest waited wherever they
# appeared. Now each walks to a place of its own behind the fighters.
func _test_waiters_walk_in() -> void:
	section("WAITERS WALK IN (0.179.0): a monster waiting its turn walks to its own place behind the fighters, on its own side, and stands")
	BaseEnemy._seats.clear()
	var world := Node2D.new()
	add_child(world)
	var target := Node2D.new()
	target.add_to_group("player")
	target.position = Vector2(-20000, -20000)
	world.add_child(target)
	var crowd: Array = []
	for i in 66:
		var monster: BaseEnemy = (load("res://scene/enemy/icefiresprite.tscn") as PackedScene).instantiate()
		monster.position = target.position + Vector2(600, 0).rotated(float(i) * 0.3)
		world.add_child(monster)
		crowd.append(monster)
	await get_tree().process_frame
	for monster in crowd:
		monster.set_physics_process(false)
		monster.player = target
		monster.engaged = true
	for i in 64:
		crowd[i].take_seat(100.0 + i)
	var walker: BaseEnemy = crowd[64]
	walker.global_position = target.global_position + Vector2(0, 420)
	var place: float = walker.wait_place()
	var inner: float = Formation.ring_radius(Formation.RING_COUNT)
	check("its place is behind the fighters' outer ring, within the band",
		place >= inner + BaseEnemy.WAIT_RING_IN and place <= inner + BaseEnemy.WAIT_RING_IN + BaseEnemy.WAIT_RING_DEEP,
		[place, inner])
	var start: float = walker.global_position.distance_to(target.global_position)
	var closest: float = INF
	for beat in 600:
		walker._wait_turn()
		for tick in BaseEnemy.WAIT_STRIDE - 1:
			walker._wait_drift()
		closest = minf(closest, walker.global_position.distance_to(target.global_position))
	var end: float = walker.global_position.distance_to(target.global_position)
	var side: Vector2 = (walker.global_position - target.global_position).normalized()
	check("a waiter 420 px off walks in to its place and stands there - never past it",
		start > place and absf(end - place) <= BaseEnemy.WAIT_ARRIVED + 1.0 and closest >= place - 1.0
		and walker.waiting_turn and walker.velocity == Vector2.ZERO, [start, end, place, closest])
	check("  on its own side of its target (it came from below, it stands below)", side.y > 0.99, side)
	var near: BaseEnemy = crowd[65]
	near.global_position = target.global_position + Vector2(-30, 0)
	for beat in 20:
		near._wait_turn()
		near._wait_drift()
	check("  one already nearer than its place stands where it is - only ever in, never out",
		near.global_position.is_equal_approx(target.global_position + Vector2(-30, 0)) and near.waiting_turn)
	check("  it does not slide while it waits: hundreds standing in a crowd were twice the physics",
		not _func_body(_code_src("res://src/enemies/baseenemy.gd"), "func _wait_turn(").contains("_slide()"))
	var base_tick: String = _func_body(_code_src("res://src/enemies/baseenemy.gd"), "func _physics_process(")
	var mage_tick: String = _func_body(_code_src("res://src/enemies/bushmage.gd"), "func _physics_process(")
	check("  between its think beats it keeps walking, in every brain (the bush mage's too)",
		base_tick.contains("if waits_this_tick():\n\t\t_wait_drift()\n\t\treturn")
		and mage_tick.contains("if waits_this_tick():\n\t\t_wait_drift()\n\t\treturn"))
	BaseEnemy._seats.clear()
	world.queue_free()
	await get_tree().process_frame
	print("  waiters walk in: done")


func _pull_run(magnet_holds: int) -> float:
	"""(_test_the_magnet_and_the_tide().) A slime 70 px north of slot 0 holding
	`magnet_holds`, both chasing a player due east, 30 steps on a stopped
	clock: how far south the slime went."""
	var clock_script := GDScript.new()
	clock_script.source_code = _SWARM_CLOCK
	clock_script.reload()
	var holder := Node2D.new()
	add_child(holder)
	var swarm: Node2D = clock_script.new()
	swarm.set("arena", Rect2(0, 0, 1600, 1400))
	holder.add_child(swarm)
	await get_tree().process_frame
	swarm.set_process(false)
	swarm.set_physics_process(false)
	swarm.set("max_hp", 10.0)
	swarm.set("speed", 40.0)
	swarm.set("merging", true)
	swarm.call("spawn", 2, Vector2(-9999, -9999))
	_make_big(swarm, 0, magnet_holds, 10.0)
	_put_slimes(swarm, [0], Vector2(700, 700))
	_put_slimes(swarm, [1], Vector2(700, 630))
	var phases: PackedFloat32Array = swarm.get("phase")
	phases[0] = 0.25
	phases[1] = 0.5
	swarm.set("phase", phases)
	var rests: PackedFloat32Array = swarm.get("rest")
	rests[0] = 9999.0
	rests[1] = 9999.0
	swarm.set("rest", rests)
	for k in 30:
		swarm.call("_step", Vector2(1590, 630), true)
	var dy: float = (swarm.get("py") as PackedFloat32Array)[1] - 630.0
	holder.queue_free()
	return dy


# THE AXE BARRIER (0.179.0) - the owner: "lets add warriors right click attack
# i want 5 mythic axes to spawn around character and spin in a circle around
# the character like a barrior", "right click only works when the axe is
# equipped", "add some lightning effects ... make sure to measure ms and
# optimize".
const _FAKE_WARRIOR := "extends Node2D\nvar mana: int = 1000\nvar max_mana: int = 1000\nvar lowered: int = 0\n\n\nfunc _calculate_melee_damage() -> int:\n\treturn 100\n\n\nfunc lower_barrier() -> void:\n\tlowered += 1\n"
const _FAKE_MONSTER := "extends Node2D\nvar taken: Array = []\n\n\nfunc take_damage(amount, _element = 0) -> void:\n\ttaken.append(amount)\n"

func _test_the_axe_barrier() -> void:
	section("THE AXE BARRIER (0.179.0): right-click with the Double Axe - five axes and lightning round the warrior, cutting what they sweep past")
	const Barrier := preload("res://src/projectiles/axebarrier.gd")
	var warrior_script := GDScript.new()
	warrior_script.source_code = _FAKE_WARRIOR
	warrior_script.reload()
	var monster_script := GDScript.new()
	monster_script.source_code = _FAKE_MONSTER
	monster_script.reload()
	var world := Node2D.new()
	add_child(world)
	var hero: Node2D = warrior_script.new()
	hero.position = Vector2(30000, 30000)
	world.add_child(hero)
	var ring: Node2D = Barrier.new()
	ring.set("caster", hero)
	ring.set("wounds", false)
	hero.add_child(ring)
	await get_tree().process_frame
	ring.set_process(false)
	ring.set_physics_process(false)
	var points: PackedVector2Array = ring.call("axe_points")
	var even: bool = points.size() == 5
	for k in points.size():
		even = even and is_equal_approx(points[k].length(), Barrier.RADIUS) \
			and is_equal_approx(absf(angle_difference(points[k].angle(), points[(k + 1) % 5].angle())), TAU / 5.0)
	check("five axes, evenly round the warrior at RADIUS, each with the thrown axe's picture spinning",
		even and Barrier.axe_frames() != null and bool(ring.call("has_reach")), points)
	# ---- the cuts ----
	var near: Node2D = monster_script.new()
	near.position = Vector2(Barrier.RADIUS, 0).rotated(0.7) + Barrier.MIDDLE
	hero.add_child(near)
	var far: Node2D = monster_script.new()
	far.position = Vector2(Barrier.RADIUS + Barrier.AXE_REACH + 20.0, 0) + Barrier.MIDDLE
	hero.add_child(far)
	var steps: int = int(round(Barrier.TURN_SECONDS / Barrier.CHECK_SECONDS))
	for k in steps:
		ring.set("turn", fposmod(float(ring.get("turn")) + TAU / float(steps), TAU))
		ring.call("advance", Barrier.CHECK_SECONDS, [near, far])
	var taken: Array = near.get("taken")
	check("a monster in the ring is cut once by each axe as it sweeps past: 5 a turn, a quarter of a swing each",
		taken.size() == 5 and taken.all(func(a): return int(a) == 25), taken)
	check("  one past the ring is not cut", (far.get("taken") as Array).is_empty())
	var per_second: float = float(Barrier.AXES) * Barrier.CUT_SHARE / Barrier.TURN_SECONDS
	check("  1.25 swings a second on one monster - under the thrown axe spinning at its slowest (2 swings a second at a 1 s swing): the server's books need nothing new",
		per_second <= 2.0, per_second)
	# ---- the roll: 10% wide, 1% bloody, as every throw ----
	var wide_ring: Node2D = Barrier.new()
	wide_ring.set("caster", hero)
	wide_ring.set("wounds", false)
	wide_ring.set("wide", true)
	wide_ring.set("bloody", true)
	hero.add_child(wide_ring)
	await get_tree().process_frame
	wide_ring.set_process(false)
	wide_ring.set_physics_process(false)
	var out_there: Node2D = monster_script.new()
	out_there.position = Vector2(Barrier.RADIUS * 1.4, 0).rotated(0.3) + Barrier.MIDDLE
	hero.add_child(out_there)
	for k in steps:
		wide_ring.set("turn", fposmod(float(wide_ring.get("turn")) + TAU / float(steps), TAU))
		wide_ring.call("advance", Barrier.CHECK_SECONDS, [out_there])
	check("the roll applies (the owner: \"1% and 10% still apply\"): a wide one reaches WIDE_REACH times as far and cuts what is out there, no harder",
		is_equal_approx(float(wide_ring.call("radius")), Barrier.RADIUS * SpinningAxe.WIDE_REACH)
		and (out_there.get("taken") as Array).size() == 5 and (out_there.get("taken") as Array).all(func(a): return int(a) == 25),
		out_there.get("taken"))
	check("  a bloody one flings blood off the ring and spatters round it, its lightning red",
		wide_ring.get_node_or_null("blood") is CPUParticles2D and wide_ring.get_node_or_null("spatter") is CPUParticles2D
		and ring.get_node_or_null("blood") == null)
	wide_ring.queue_free()
	# ---- the mana ----
	var mana_was: int = int(hero.get("mana"))
	for k in 20:
		ring.call("advance", 0.05, [])
	check("it costs MANA_SHARE of the mana a second", int(hero.get("mana")) == mana_was - 50, [mana_was, hero.get("mana")])
	hero.set("mana", 10)
	for k in 10:
		ring.call("advance", 0.05, [])
	check("  at none it asks the warrior to put it away", int(hero.get("lowered")) >= 1 and int(hero.get("mana")) == 0, [hero.get("lowered"), hero.get("mana")])
	world.queue_free()
	await get_tree().process_frame
	# ---- everyone else's picture ----
	var body := Node2D.new()
	add_child(body)
	var shown: Array = RemoteAttacks.fire(body, ["ring", 0, 0.0, 0.0, 0.0, 0.0, 0, 1])
	await get_tree().process_frame
	var picture: Node = body.get_node_or_null(Barrier.NODE_NAME)
	var again: Array = RemoteAttacks.fire(body, ["ring", 0, 0.0, 0.0, 0.0, 0.0, 0, 1])
	check("another player sees it: \"ring\" up puts the axes round their picture - cutting nothing, no reach of its own - and again only keeps it up",
		shown.size() == 1 and picture != null and bool(picture.get("cosmetic")) and not bool(picture.call("has_reach"))
		and again.is_empty() and body.get_child_count() == 1)
	picture.set("hold_left", 0.01)
	await get_tree().process_frame
	await get_tree().process_frame
	check("  and it goes on its own when the word stops (HOLD_SECONDS)", not is_instance_valid(picture))
	RemoteAttacks.fire(body, ["ring", 0, 0.0, 0.0, 0.0, 0.0, 0, 1])
	RemoteAttacks.fire(body, ["ring", 0, 0.0, 0.0, 0.0, 0.0, 0, 0])
	await get_tree().process_frame
	check("  or at once on \"ring\" away", body.get_node_or_null(Barrier.NODE_NAME) == null)
	RemoteAttacks.fire(body, ["ring", 0, 0.0, 0.0, 0.0, 0.0, 0, 1 | RemoteAttacks.FLAG_WIDE | RemoteAttacks.FLAG_BLOODY])
	await get_tree().process_frame
	var rolled: Node = body.get_node_or_null(Barrier.NODE_NAME)
	check("  and they see its roll: wide and bloody ride the word",
		rolled != null and bool(rolled.get("wide")) and bool(rolled.get("bloody")))
	body.queue_free()
	check("\"ring\" is the last of the kinds, so every number on the wire before it holds",
		RemoteAttacks.KINDS[RemoteAttacks.KINDS.size() - 1] == "ring" and RemoteAttacks.KINDS.find("laser") == 8)
	# ---- the warrior ----
	var code: String = _code_src("res://src/characters/warrior.gd")
	var tick: String = _func_body(code, "func _physics_process(")
	var attack: String = _func_body(code, "func attack_action(")
	var click: String = _func_body(code, "func _barrier_click(")
	var raise: String = _func_body(code, "func raise_barrier(")
	var gear: String = _func_body(code, "func _on_gear_changed(")
	check("the warrior: right-click (or the touch pad's Axes) the frame it goes down, only with the Double Axe in hand",
		tick.contains("_barrier_click(delta)") and click.contains("right_click_held() or TouchControls.skill_fired")
		and click.contains("down and not _right_was_down") and click.contains("elif equipped_weapon_attack() == ItemData.WeaponAttack.SPINNING_AXE:\n\t\traise_barrier()")
		and _func_body(code, "func touch_skill_name(").contains("\"Axes\""))
	check("  it rolls as a throw does, each raise: the same chances and the GM panel's Roll switches",
		raise.contains("common_forced() or SpinningAxe.rolls(randf(), axe_wide_chance)")
		and raise.contains("rare_forced() or SpinningAxe.rolls(randf(), axe_blood_chance)")
		and raise.find("set(\"wide\"") < raise.find("add_child(_barrier)"))
	check("  the barrier and the throw take turns: raising calls the axe home, a throw puts the barrier away",
		raise.contains("_axe.recall()") and attack.find("lower_barrier()") >= 0
		and attack.find("lower_barrier()") < attack.find("throw_axe("))
	check("  and it goes with the axe taken off, with a death, and tells everyone else up and away",
		gear.contains("lower_barrier()") and click.contains("if is_dying:\n\t\t\tlower_barrier()")
		and raise.contains("Presence.tell_attack(\"ring\"") and _func_body(code, "func lower_barrier(").contains("Presence.tell_attack(\"ring\""))
	print("  the axe barrier: done")
