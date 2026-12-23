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
	# ---- the run: alone, and (0.190.0) a party that merges as one ----
	var run_code: String = _code_src("res://src/world/endless/endlessrun.gd")
	var as_party: String = _func_body(run_code, "func _merge_as_party(")
	check("the run merges alone, and in a party only while it merges as one, the leader deciding (0.190.0; _test_slimes_merge_in_a_party() plays it)",
		_func_body(run_code, "func start(").contains("swarm.set(\"merging\", not shared() or bool(party.call(\"shares_merges\")))")
		and _func_body(run_code, "func _timed_process(").contains("_merge_as_party()")
		and as_party.contains("swarm.set(\"merging\", as_one)") and as_party.contains("swarm.set(\"merge_decides\", leading())"))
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
	# (0.183.0: stronger and further, "slimes need to merge faster" - a 1x's
	# nudge was 0.145 of a step within 20 px.)
	check("  the biggest pull hardest and furthest: a 1x a nudge close by (under a third of a step), a 20x a whole step from far off",
		pull_small < 0.34 and pull_big > 0.9 and SwarmScript.PULL_REACH_BASE + SwarmScript.PULL_REACH * 20.0 > 200.0
		and SwarmScript.PULL_REACH_BASE + SwarmScript.PULL_REACH < 40.0, [pull_small, pull_big])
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


func _barrier_sim(ring: Node2D, crowd: Array, fps: float, seconds: float) -> Dictionary:
	"""(_test_the_axe_barrier().) The barrier on two clocks, as the game runs
	it: the turn moved each frame (_process()'s sum), advance() each of 80
	physics ticks, for `seconds`. Then every cut is matched to a real
	crossing - an axe over that monster's angle, worked out here from the
	geometry, not read from the ring: a cut may only be for a crossing the
	axes came within SWEEP of since the check before it, and each crossing
	takes one cut. A cut with no crossing left to be is a double count; a
	crossing well inside the run with no cut is a miss. Returns the fewest and
	most cuts on one monster, the crossings, the doubles and the misses."""
	const Barrier := preload("res://src/projectiles/axebarrier.gd")
	ring.set("_last_cut", {})
	ring.set("_turn_checked", -1.0)
	ring.set("_spun", 0.0)
	ring.set("_check_left", 0.0)
	ring.set("turn", 0.0)
	for m in crowd:
		(m.get("taken") as Array).clear()
	var turn_time: float = float(ring.call("turn_seconds"))
	var spun: float = 0.0
	var at_check: float = -1.0
	var biggest_move: float = 0.0
	# Per monster, [the turn at the cut's check, how far it had come since the one before].
	var cuts: Array = []
	for m in crowd:
		cuts.append([])
	var frame_at: float = 0.0
	var tick_at: float = 0.0
	var tick: float = 1.0 / 80.0
	while tick_at < seconds:
		if frame_at <= tick_at:
			frame_at += 1.0 / fps
			spun += TAU / fps / turn_time
			ring.set("turn", fposmod(spun, TAU))
			continue
		var before: Array = []
		for m in crowd:
			before.append((m.get("taken") as Array).size())
		ring.call("advance", tick, crowd)
		tick_at += tick
		if is_equal_approx(float(ring.get("_check_left")), Barrier.CHECK_SECONDS):
			var came: float = spun - at_check if at_check >= 0.0 else 0.0
			at_check = spun
			biggest_move = maxf(biggest_move, came)
			for k in crowd.size():
				if (crowd[k].get("taken") as Array).size() > int(before[k]):
					(cuts[k] as Array).append([spun, came])
	var middle: Vector2 = ring.global_position
	var doubles: int = 0
	var misses: int = 0
	var crossings: int = 0
	var fewest: int = 1 << 30
	var most: int = 0
	for k in crowd.size():
		var angle: float = ((crowd[k] as Node2D).global_position - middle).angle()
		var times: Array = []
		for axe in Barrier.AXES:
			var first: float = fposmod(angle - TAU * float(axe) / float(Barrier.AXES), TAU) - TAU
			while first <= spun + TAU:
				times.append(first)
				first += TAU
		times.sort()
		var taken: Array = []
		taken.resize(times.size())
		taken.fill(false)
		for cut in cuts[k]:
			var s_at: float = float(cut[0])
			var came: float = float(cut[1])
			var found: bool = false
			for j in times.size():
				var c: float = float(times[j])
				if not bool(taken[j]) and c >= s_at - came - Barrier.SWEEP - 0.0001 and c <= s_at + Barrier.SWEEP + 0.0001:
					taken[j] = true
					found = true
					break
			if not found:
				doubles += 1
		for j in times.size():
			var c: float = float(times[j])
			if c >= Barrier.SWEEP and c <= at_check - 2.0 * (biggest_move + Barrier.SWEEP):
				crossings += 1
				if not bool(taken[j]):
					misses += 1
		fewest = mini(fewest, (cuts[k] as Array).size())
		most = maxi(most, (cuts[k] as Array).size())
	return {"fewest": fewest, "most": most, "crossings": crossings, "doubles": doubles, "misses": misses}


func _barrier_movers(ring: Node2D, hero: Node2D, monster_script: GDScript, seconds: float) -> Array:
	"""(_test_the_axe_barrier().) Cuts a second on one monster for three
	movers, 6 of each round the ring, on real clocks (60 frames, 80 physics
	ticks a second): orbiting at RADIUS with the turn at 2 rad/s, against it,
	and jittering 8 px from the middle."""
	const Barrier := preload("res://src/projectiles/axebarrier.gd")
	ring.set("_last_cut", {})
	ring.set("_turn_checked", -1.0)
	ring.set("_spun", 0.0)
	ring.set("_check_left", 0.0)
	hero.set("mana", 100000)
	var crowd: Array = []
	for kind in 3:
		for j in 6:
			var m: Node2D = monster_script.new()
			m.set_meta("kind", kind)
			m.set_meta("at", TAU * float(j) / 6.0 + 0.2 * float(kind))
			hero.add_child(m)
			crowd.append(m)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var turn_time: float = float(ring.call("turn_seconds"))
	var spun: float = 0.0
	var frame_at: float = 0.0
	var tick_at: float = 0.0
	var tick: float = 1.0 / 80.0
	while tick_at < seconds:
		if frame_at <= tick_at:
			frame_at += 1.0 / 60.0
			spun += TAU / 60.0 / turn_time
			ring.set("turn", fposmod(spun, TAU))
			continue
		for m in crowd:
			var at: float = float(m.get_meta("at"))
			match int(m.get_meta("kind")):
				0:
					m.position = Vector2(Barrier.RADIUS, 0).rotated(at + 2.0 * tick_at) + Barrier.MIDDLE
				1:
					m.position = Vector2(Barrier.RADIUS, 0).rotated(at - 2.0 * tick_at) + Barrier.MIDDLE
				_:
					m.position = Vector2(8, 0).rotated(at) + Vector2(rng.randf_range(-3, 3), rng.randf_range(-3, 3)) + Barrier.MIDDLE
		ring.call("advance", tick, crowd)
		tick_at += tick
	var rates: Array = [0.0, 0.0, 0.0]
	for m in crowd:
		rates[int(m.get_meta("kind"))] = float(rates[int(m.get_meta("kind"))]) + float((m.get("taken") as Array).size()) / 6.0 / seconds
		m.queue_free()
	return rates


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
	# A turn to warm up, then one counted: a turn counted from just anywhere
	# can catch the first axe again as it comes round, a sweep early.
	for k in steps * 2:
		if k == steps:
			(near.get("taken") as Array).clear()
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
	hero.add_child(wide_ring)
	await get_tree().process_frame
	wide_ring.set_process(false)
	wide_ring.set_physics_process(false)
	var out_there: Node2D = monster_script.new()
	out_there.position = Vector2(Barrier.RADIUS * 1.4, 0).rotated(0.3) + Barrier.MIDDLE
	hero.add_child(out_there)
	for k in steps * 2:
		if k == steps:
			(out_there.get("taken") as Array).clear()
		wide_ring.set("turn", fposmod(float(wide_ring.get("turn")) + TAU / float(steps), TAU))
		wide_ring.call("advance", Barrier.CHECK_SECONDS, [out_there])
	check("the roll applies (the owner: \"1% and 10% still apply\"): a wide one reaches WIDE_REACH times as far and cuts what is out there, no harder",
		is_equal_approx(float(wide_ring.call("radius")), Barrier.RADIUS * SpinningAxe.WIDE_REACH)
		and (out_there.get("taken") as Array).size() == 5 and (out_there.get("taken") as Array).all(func(a): return int(a) == 25),
		out_there.get("taken"))
	wide_ring.queue_free()
	# ---- the bloody roll (0.180.0): red, and twice as fast ----
	var red_ring: Node2D = Barrier.new()
	red_ring.set("caster", hero)
	red_ring.set("wounds", false)
	red_ring.set("bloody", true)
	hero.add_child(red_ring)
	await get_tree().process_frame
	red_ring.set_process(false)
	red_ring.set_physics_process(false)
	check("  a bloody one flings blood off the ring and spatters round it, its lightning red",
		red_ring.get_node_or_null("blood") is CPUParticles2D and red_ring.get_node_or_null("spatter") is CPUParticles2D
		and ring.get_node_or_null("blood") == null)
	var red_turn: float = float(red_ring.call("turn_seconds"))
	var in_red: Node2D = monster_script.new()
	in_red.position = Vector2(Barrier.RADIUS, 0).rotated(2.0) + Barrier.MIDDLE
	hero.add_child(in_red)
	var red_steps: int = int(round(red_turn / Barrier.CHECK_SECONDS))
	for k in red_steps * 4:
		if k == red_steps * 2:
			(in_red.get("taken") as Array).clear()
		red_ring.set("turn", fposmod(float(red_ring.get("turn")) + TAU / float(red_steps), TAU))
		red_ring.call("advance", Barrier.CHECK_SECONDS, [in_red])
	var combat: Dictionary = (JSON.parse_string(FileAccess.get_file_as_string("res://data/gamedata.json")) as Dictionary)["combat"]
	var row: Dictionary = combat["classes"]["warrior"]
	var bound: float = 1.0 / float(row["cooldown"]) + (1.0 + float(row["axe_spin_max_rate"])) / float(row["swing_seconds"])
	var red_rate: float = float(Barrier.AXES) * Barrier.CUT_SHARE / red_turn
	check("the 1%% (\"speed up the spin ... when 1%% happens\"): a bloody barrier turns twice as fast and cuts as it goes - 10 cuts in a second, %.2f swings a second, under the Double Axe's server bound (%.1f)" % [red_rate, bound],
		is_equal_approx(red_turn, Barrier.TURN_SECONDS * Barrier.BLOODY_TURN) and Barrier.BLOODY_TURN == 0.5
		and (in_red.get("taken") as Array).size() == 10 and red_rate <= bound / 3.0, in_red.get("taken"))
	var plain_swirl: float = float(ring.get("swirl"))
	ring.call("_process", 0.1)
	var red_swirl: float = float(red_ring.get("swirl"))
	red_ring.call("_process", 0.1)
	check("each axe its whirlwind (\"all of them get white and [then] red on 1%\"): the thrown axe's two rings of streaks round every axe, turning - twice as fast on a bloody one",
		Barrier.WHIRL_RADIUS == SpinningAxe.HIT_RADIUS and Barrier.WHIRL_RED != Barrier.WHIRL_WHITE
		and is_equal_approx(float(red_ring.get("swirl")) - red_swirl, 2.0 * (float(ring.get("swirl")) - plain_swirl))
		and float(ring.get("swirl")) > plain_swirl
		and _func_body(_code_src("res://src/projectiles/axebarrier.gd"), "func _draw_bolts(").contains("_draw_whirls(points)")
		and _func_body(_code_src("res://src/projectiles/axebarrier.gd"), "func _draw_whirls(").contains("WHIRL_RED if bloody else WHIRL_WHITE"))
	red_ring.set("_turn_checked", 0.7)
	red_ring.set("turn", 1.0)
	check("  a fast turn never jumps past a monster: an axe cuts what it came past since the last check, not only what it is on now",
		bool(red_ring.call("_swept", 0.6)) and not bool(red_ring.call("_swept", 1.5)))
	red_ring.queue_free()
	# NO DOUBLE COUNT AT SPEED (0.180.0, the owner: "verify that sweeping between
	# the axe's previous and current angle still respects per-monster hit
	# cooldowns so a single monster sitting near the edge of the orbit doesn't
	# get double-counted across consecutive swept segments"). Real clocks: the
	# turn moved by frames (20, 60, 144 a second), the checks by 80 physics ticks
	# a second, for 6 s, on 48 monsters round the ring - every other one at the
	# very edge of its reach - and every cut matched to a real crossing
	# (_barrier_sim()). Against 0.179.0's cooldown in time it finds the bloody
	# turn missing a pass in five (528 of 2,724); with the crossing guard taken
	# out, about 2,300 doubles.
	var crowd: Array = []
	for i in 48:
		var m: Node2D = monster_script.new()
		var at_r: float = (Barrier.RADIUS + Barrier.AXE_REACH - 0.5) if i % 2 == 0 else Barrier.RADIUS
		m.position = Vector2(at_r, 0).rotated(TAU * float(i) / 48.0 + 0.013) + Barrier.MIDDLE
		hero.add_child(m)
		crowd.append(m)
	hero.set("mana", 100000)
	var said: Array = []
	var held: bool = true
	for is_bloody in [true, false]:
		var sim: Node2D = Barrier.new()
		sim.set("caster", hero)
		sim.set("wounds", false)
		sim.set("bloody", is_bloody)
		hero.add_child(sim)
		await get_tree().process_frame
		sim.set_process(false)
		sim.set_physics_process(false)
		for fps in [20.0, 60.0, 144.0]:
			var got: Dictionary = _barrier_sim(sim, crowd, fps, 6.0)
			said.append("%s %d fps: %d-%d cuts a monster, %d crossings checked, %d double, %d missed" % [
				"bloody" if is_bloody else "plain", int(fps), got["fewest"], got["most"], got["crossings"],
				got["doubles"], got["misses"]])
			held = held and int(got["doubles"]) == 0 and int(got["misses"]) == 0 and int(got["crossings"]) > 0
		sim.queue_free()
	for m in crowd:
		m.queue_free()
	hero.set("mana", 1000)
	print("  " + "\n  ".join(said))
	check("  and never counted twice: on real clocks, at 20, 60 and 144 frames a second, every cut is one axe's crossing and every crossing is cut - at the edge of the reach too, plain or bloody",
		held, said)
	# AND MONSTERS THAT MOVE (zz/movesim.gd): one orbiting with the turn at 2
	# rad/s meets the axes slower, one against it faster, by exactly that much;
	# one jittering by the warrior's middle is no more than one standing still.
	# (A first version kept one crossing a monster, not one an axe; this
	# would have shown a moving monster's crossing creeping on.)
	var moving: Array = []
	var moved_right: bool = true
	for is_bloody in [false, true]:
		var mover_ring: Node2D = Barrier.new()
		mover_ring.set("caster", hero)
		mover_ring.set("wounds", false)
		mover_ring.set("bloody", is_bloody)
		hero.add_child(mover_ring)
		await get_tree().process_frame
		mover_ring.set_process(false)
		mover_ring.set_physics_process(false)
		var rates: Array = _barrier_movers(mover_ring, hero, monster_script, 6.0)
		var w: float = TAU / float(mover_ring.call("turn_seconds"))
		var want: Array = [float(Barrier.AXES) * (w - 2.0) / TAU, float(Barrier.AXES) * (w + 2.0) / TAU,
			float(Barrier.AXES) * w / TAU]
		moving.append("%s: with %.2f (%.2f), against %.2f (%.2f), jitter %.2f (at most %.2f)" % [
			"bloody" if is_bloody else "plain", rates[0], want[0], rates[1], want[1], rates[2], want[2]])
		moved_right = moved_right and absf(float(rates[0]) - float(want[0])) <= 0.3 \
			and absf(float(rates[1]) - float(want[1])) <= 0.3 and float(rates[2]) <= float(want[2]) + 0.2
		mover_ring.queue_free()
	hero.set("mana", 1000)
	print("  " + "\n  ".join(moving))
	check("  and monsters that move are cut once a crossing too - orbiting with the turn fewer, against it more, jittering at the middle no more than standing",
		moved_right, moving)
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
	# Its own clock, not the run's: a quick run's two frames can be under 0.01 s.
	picture.call("_process", 0.02)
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
	# Appended after the kinds before it - "chain" since 0.181.0 - so every
	# number on the wire before it holds.
	check("\"ring\" comes after every kind before it, so every number on the wire before it holds",
		RemoteAttacks.KINDS.find("ring") == 9 and RemoteAttacks.KINDS.find("laser") == 8)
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
		gear.contains("lower_barrier()") and click.contains("if is_dying or down_in_run:\n\t\t\tlower_barrier()")
		and raise.contains("Presence.tell_attack(\"ring\"") and _func_body(code, "func lower_barrier(").contains("Presence.tell_attack(\"ring\""))
	print("  the axe barrier: done")


# THE CROWD WAITING SHOWS NOTHING (0.180.0) - the owner: "when i spawn enemies
# from gm panel they all have health bars etc", and "the goal is optmize".
func _test_the_waiting_crowd_shows_nothing() -> void:
	section("THE CROWD WAITING SHOWS NOTHING (0.180.0): a waiter at full health wears no bar and no rings; a seat or a wound brings them back")
	BaseEnemy._seats.clear()
	var was_aim: Variant = Settings.get_value("aim_rings")
	var was_circles: Variant = Settings.get_value("range_circles")
	Settings.set_value("aim_rings", true)
	Settings.set_value("range_circles", true)
	var world := Node2D.new()
	add_child(world)
	var target := Node2D.new()
	target.add_to_group("player")
	target.position = Vector2(-30000, -30000)
	world.add_child(target)
	var crowd: Array = []
	for i in 66:
		var monster: BaseEnemy = (load("res://scene/enemy/icefiresprite.tscn") as PackedScene).instantiate()
		monster.position = target.position + Vector2(90, 0).rotated(float(i) * 0.1)
		world.add_child(monster)
		crowd.append(monster)
	await get_tree().process_frame
	for monster in crowd:
		monster.set_physics_process(false)
		monster.player = target
		monster.engaged = true
	for i in 64:
		crowd[i].take_seat(50.0 + i)
	var fighter: BaseEnemy = crowd[0]
	var waiter: BaseEnemy = crowd[64]
	var other: BaseEnemy = crowd[65]
	waiter._wait_turn()
	other._wait_turn()
	var bar_shown := func(m: BaseEnemy) -> bool:
		var bar: CanvasItem = m.get_node_or_null("healthbar") as CanvasItem
		return bar != null and bar.visible
	var rings_shown := func(m: BaseEnemy) -> Array:
		var ring: Node = m.get("_threat_ring")
		if ring == null:
			return [false, false]
		m.set_physics_process(true)
		ring.call("refresh")
		m.set_physics_process(false)
		var sense: CanvasItem = ring.get("sense") as CanvasItem
		return [(ring as CanvasItem).visible, sense != null and sense.visible]
	check("a fighter at full health wears its bar, its aim ring and its circle, as before",
		fighter.get_node_or_null("healthbar") != null and bar_shown.call(fighter) and rings_shown.call(fighter) == [true, true],
		[bar_shown.call(fighter), rings_shown.call(fighter)])
	check("  a monster waiting its turn at full health wears none of them",
		waiter.waiting_turn and not bar_shown.call(waiter) and rings_shown.call(waiter) == [false, false],
		[waiter.waiting_turn, bar_shown.call(waiter), rings_shown.call(waiter)])
	crowd[1].leave_seat()
	# Its beat to ask again (it asked on the first tick, before its brain was stopped).
	other._seat_due_tick = 0
	other.take_seat(40.0)
	check("  a seat brings them back that tick", not other.waiting_turn and bar_shown.call(other)
		and rings_shown.call(other) == [true, true], [other.waiting_turn, bar_shown.call(other)])
	waiter.hp = waiter.max_hp - 1
	waiter._paint_bar_shown()
	check("  and a waiter that is hurt shows its bar (its rings stay down while it waits)",
		waiter.waiting_turn and bar_shown.call(waiter) and rings_shown.call(waiter) == [false, false])
	var bar_code: String = _func_body(_code_src("res://src/enemies/baseenemy.gd"), "func _paint_bar_shown(")
	check("  only what is drawn changes: the bar's rule reads the waiter, nothing in the brain does",
		bar_code.contains("(engaged and not waiting_turn)"))
	BaseEnemy._seats.clear()
	world.queue_free()
	Settings.set_value("aim_rings", was_aim)
	Settings.set_value("range_circles", was_circles)
	await get_tree().process_frame
	print("  the waiting crowd shows nothing: done")


# INFINITE MANA (0.180.0) - the owner: "i also need a infinite mana option in
# my gm panel".
func _test_infinite_mana() -> void:
	section("INFINITE MANA (0.180.0): the GM panel's switch - every spend is put straight back; the owner's alone")
	var was_role: String = Api.role
	var was_on: bool = GameState.infinite_mana
	var body: Node = (load("res://src/characters/player.gd") as GDScript).new()
	body.set("max_mana", 100)
	GameState.infinite_mana = false
	Api.role = "owner"
	body.set("mana", 40)
	var off_keeps: bool = int(body.get("mana")) == 40
	GameState.infinite_mana = true
	body.set("mana", int(body.get("mana")) - 25)
	var on_full: bool = int(body.get("mana")) == 100
	Api.role = "player"
	body.set("mana", 40)
	check("off, mana is spent; on, a spend is put back to full on the spot; the rank asked on every write",
		off_keeps and on_full and int(body.get("mana")) == 40, body.get("mana"))
	body.free()
	GameState.infinite_mana = false
	Api.role = "owner"
	var gm: Control = (load("res://scene/ui/owner/ownerpanel.tscn") as PackedScene).instantiate() as Control
	add_child(gm)
	await get_tree().process_frame
	var mana: CheckButton = gm.get_node_or_null("%manabutton") as CheckButton
	# On the switches' head row since 0.181.0 (ownerpanel.gd HEAD_SWITCH):
	# in the grid it was a fourth row, and the panel passed the menu bar.
	check("the switch is on the Testing tab's SWITCHES row, named, its hint in its tooltip",
		mana != null and str(mana.get_parent().name) == "switchesrow"
		and mana.text == "Infinite mana" and mana.tooltip_text.contains("never runs out"))
	if mana != null:
		gm.call("_sync_god_mode_button")
		mana.button_pressed = true
		var on: bool = GameState.infinite_mana and (gm.call("active_now") as Array).has("Mana")
		mana.button_pressed = false
		var off: bool = not GameState.infinite_mana and not (gm.call("active_now") as Array).has("Mana")
		Api.role = "player"
		gm.call("_on_mana_toggled", true)
		check("  on, it is on the ACTIVE strip; off again; and pressed below the owner it does nothing",
			on and off and not GameState.infinite_mana and not mana.button_pressed)
	gm.queue_free()
	Api.role = was_role
	GameState.infinite_mana = was_on
	await get_tree().process_frame
	print("  infinite mana: done")


# THE GOLD STAFF'S ROLLS (0.180.0) - the owner: "healers staff 10% chance for
# double heal 1% chance to heal every allie in the party".
const _PARTY_PICTURE := "extends Node2D\nvar display_name: String = \"\"\nvar max_hp: int = 200\nvar is_dying: bool = false\n\n\nfunc aim_ring_feet() -> Vector2:\n\treturn Vector2.ZERO\n"


func _test_the_gold_staff_rolls() -> void:
	section("THE GOLD STAFF'S ROLLS (0.180.0): 10% an aura heals double and comes down gold, 1% it comes down on the whole party")
	var arena := Node2D.new()
	add_child(arena)
	# ---- the double ----
	var me: Node2D = _aura_patient(arena, Vector2(400, 400), 200)
	var gold: HealAura = HealAura.drop(arena, Vector2(400, 400), 0, true, HealAura.ROLL_DOUBLE)
	(gold.get_node(^"picture") as AnimatedSprite2D).stop()
	gold.heal_target = me
	for frame in [HealAura.LANDS_ON, 6, 8, 10]:
		gold.reached(frame)
	var healed: Array = me.get("got")
	var total: int = 0
	for n in healed:
		total += int(n)
	check("doubled, its four ticks heal twice the share - half the maximum, rounded up a tick at a time",
		healed.size() == 4 and total >= 100 and total <= 104 and healed[0] == HealAura.heal_each(200, HealAura.DOUBLED),
		[healed, total])
	var picture: AnimatedSprite2D = gold.get_node(^"picture") as AnimatedSprite2D
	check("  and it comes down gold: his art through the gold shader, the glow, the light and the sparkles gold",
		picture.material == HealAura.gold_material() and gold.shaft.material == HealAura.gold_material()
		and Color(gold.ring_glow.modulate, 1.0) == HealAura.GOLD_GLOW and gold.light.color == HealAura.GOLD_LIGHT
		and gold.sparkles.color_ramp.colors[1] != HealAura.sparkle_colours().colors[1])
	var plain: HealAura = HealAura.drop(arena, Vector2(400, 1000), 0, true)
	(plain.get_node(^"picture") as AnimatedSprite2D).stop()
	check("  a plain aura is green, as he drew it, and heals the share", not (plain.get_node(^"picture").material is ShaderMaterial)
		and HealAura.heal_each(200) * 4 >= 50 and HealAura.heal_each(200) * 4 <= 52)
	var outside: Node2D = _aura_patient(arena, Vector2(400, 1700), 200)
	var blobby: HealAura = HealAura.drop(arena, Vector2(500, 1700), 0, true, HealAura.ROLL_DOUBLE)
	(blobby.get_node(^"picture") as AnimatedSprite2D).stop()
	blobby.heal_target = outside
	blobby.reached(HealAura.LANDS_ON)
	var sent: int = 0
	for blob in blobby.blobs:
		if is_instance_valid(blob) and blob.heals:
			sent += blob.amount
	var all_gold: bool = not blobby.blobs.is_empty()
	for blob in blobby.blobs:
		all_gold = all_gold and is_instance_valid(blob) and blob.gold
	check("  its blobs are gold and carry twice the share", sent >= 100 and sent <= 108 and all_gold, sent)
	# ---- the party ----
	var was_user: String = Api.username
	Api.username = "medic"
	Party.apply({"id": 77, "leader": "medic", "members": ["medic", "pal"]}, "medic")
	var picture_script := GDScript.new()
	picture_script.source_code = _PARTY_PICTURE
	picture_script.reload()
	var pal := Node2D.new()
	pal.set_script(picture_script)
	pal.set("display_name", "pal")
	pal.add_to_group("remoteplayers")
	arena.add_child(pal)
	pal.global_position = Vector2(3000, 3000)
	var stranger := Node2D.new()
	stranger.set_script(picture_script)
	stranger.set("display_name", "stranger")
	stranger.add_to_group("remoteplayers")
	arena.add_child(stranger)
	stranger.global_position = Vector2(3100, 3000)
	var far_me: Node2D = _aura_patient(arena, Vector2(-3000, -3000), 200)
	var whole: HealAura = HealAura.drop(arena, Vector2(400, 2400), 0, true, HealAura.ROLL_PARTY)
	(whole.get_node(^"picture") as AnimatedSprite2D).stop()
	whole.heal_target = far_me
	whole.reached(HealAura.LANDS_ON)
	var onto: Array = []
	for copy in whole.party_copies:
		onto.append(copy.for_only)
	check("the party roll comes down on every party member this game draws, however far - you and your party's pictures, not a stranger",
		whole.party_copies.size() == 2 and onto.has(far_me) and onto.has(pal) and not onto.has(stranger), onto)
	var mine: HealAura = null
	var theirs: HealAura = null
	for copy in whole.party_copies:
		(copy.get_node(^"picture") as AnimatedSprite2D).stop()
		if copy.for_only == far_me:
			mine = copy
		else:
			theirs = copy
	for frame in [HealAura.LANDS_ON, 6, 8, 10]:
		if theirs != null:
			theirs.reached(frame)
	var after_theirs: int = (far_me.get("got") as Array).size()
	far_me.global_position = Vector2(-3200, -3100)
	if mine != null:
		mine._physics_process(0.0)
		for frame in [HealAura.LANDS_ON, 6, 8, 10]:
			mine.reached(frame)
	var mine_total: int = 0
	for n in far_me.get("got"):
		mine_total += int(n)
	check("  each copy heals only its member, in that member's own game - yours heals you the share, following you as you walk",
		after_theirs == 0 and mine != null and mine.global_position == far_me.global_position
		and mine_total >= 50 and mine_total <= 52 and mine.blobs.is_empty() and mine.cosmetic, [after_theirs, mine_total])
	pal.global_position = Vector2(400, 3200)
	var near: HealAura = HealAura.drop(arena, Vector2(400, 3200), 0, true, HealAura.ROLL_PARTY)
	(near.get_node(^"picture") as AnimatedSprite2D).stop()
	near.heal_target = far_me
	near.reached(HealAura.LANDS_ON)
	var near_onto: Array = []
	for copy in near.party_copies:
		near_onto.append(copy.for_only)
	check("  not on one the ring already reaches - each is healed the share once", near_onto == [far_me], near_onto)
	var from_stranger: HealAura = HealAura.drop(arena, Vector2(400, 3800), 0, true, HealAura.ROLL_PARTY, stranger)
	(from_stranger.get_node(^"picture") as AnimatedSprite2D).stop()
	from_stranger.heal_target = far_me
	from_stranger.reached(HealAura.LANDS_ON)
	var from_pal: HealAura = HealAura.drop(arena, Vector2(400, 4400), 0, true, HealAura.ROLL_PARTY, pal)
	(from_pal.get_node(^"picture") as AnimatedSprite2D).stop()
	from_pal.heal_target = far_me
	from_pal.reached(HealAura.LANDS_ON)
	check("  a picture's party roll reaches you only when its healer is in your party",
		from_stranger.party_copies.is_empty() and from_pal.party_copies.size() >= 1)
	Party.forget()
	var alone: HealAura = HealAura.drop(arena, Vector2(400, 5000), 0, true, HealAura.ROLL_PARTY)
	(alone.get_node(^"picture") as AnimatedSprite2D).stop()
	alone.heal_target = far_me
	alone.reached(HealAura.LANDS_ON)
	check("  and in no party, it is the plain aura", alone.party_copies.is_empty())
	Api.username = was_user
	# ---- the wire and the healer ----
	check("the rolls are the picture's flags: the double the orb's gold bit, the party a bit of its own",
		HealAura.ROLL_DOUBLE == RemoteAttacks.FLAG_DOUBLE and HealAura.ROLL_PARTY == RemoteAttacks.FLAG_PARTY
		and RemoteAttacks.FLAG_DOUBLE != RemoteAttacks.FLAG_PARTY)
	var body := Node2D.new()
	arena.add_child(body)
	var drawn: Array = RemoteAttacks.fire(body, ["heal", 0, 0.0, 0.0, 600.0, 6000.0, 0, RemoteAttacks.FLAG_DOUBLE | RemoteAttacks.FLAG_PARTY])
	var seen: HealAura = drawn[0] as HealAura if not drawn.is_empty() else null
	check("  another game's aura is drawn with its rolls and knows whose it is",
		seen != null and seen.doubled and seen.party and seen.caster == body and seen.cosmetic)
	var code: String = _code_src("res://src/characters/healer.gd")
	var rolls: String = _func_body(code, "func aura_rolls(")
	var drop: String = _func_body(code, "func drop_aura(")
	check("the healer rolls each aura only with the Gold Staff in hand: 10% the double, 1% the party - the GM panel's Roll switches too",
		is_equal_approx(load("res://src/characters/healer.gd").get_script_constant_map().get("GOLD_DOUBLE_CHANCE", 0.0), 0.1)
		and is_equal_approx(load("res://src/characters/healer.gd").get_script_constant_map().get("GOLD_PARTY_CHANCE", 0.0), 0.01)
		and rolls.contains("if not wields_laser():\n\t\treturn 0")
		and rolls.contains("common_forced() or randf() < gold_double_chance")
		and rolls.contains("rare_forced() or randf() < gold_party_chance"))
	check("  and the aura and the picture carry the same rolls",
		drop.contains("var rolls: int = aura_rolls()") and drop.contains("false, rolls, self)")
		and drop.contains("Presence.tell_attack(\"heal\", global_position, at, 0.0, rolls)"))
	arena.queue_free()
	await get_tree().process_frame
	print("  the gold staff's rolls: done")


# =============================================================================
# THE MAGE'S KIT (0.181.0)
# =============================================================================
# The owner: "mage is the weakest character", then of the plan - the charged
# stalagmite (a tap, the ice lance, circle lasers), chain lightning on
# right-click with the Meteorite's rain and giant meteor, and the three
# meteors - "lets build it all and see what happens member to optimize ms
# also".
func _test_the_mages_new_kit() -> void:
	section("THE MAGE'S KIT - the charge, the lance, circle lasers, the chain, the rain, the giant and the three meteors (0.181.0)")
	const Mage := preload("res://src/characters/mage.gd")
	const Lasers := preload("res://src/projectiles/circlelasers.gd")
	const Chain := preload("res://src/projectiles/chainlightning.gd")
	const Ground := preload("res://src/projectiles/chargedground.gd")
	const Targets := preload("res://src/shared/targets.gd")
	# What this test leaves in the scene (spikes still falling, their frost on
	# the floor) is freed at the end, so the next test counts only its own.
	var scene_had: int = get_tree().current_scene.get_child_count()
	var arena := Node2D.new()
	add_child(arena)
	var base := Vector2(-131000.0, 77000.0)
	var mage: Node2D = (load("res://scene/characters/mage.tscn") as PackedScene).instantiate()
	arena.add_child(mage)
	mage.set_physics_process(false)
	mage.global_position = base
	mage.set("spawn_parent_override", arena)
	mage.set("equipped", {})
	mage.set("crit_chance", 0.0)
	mage.set("max_mana", 1000)
	mage.set("mana", 1000)
	var full: float = float(mage.call("hasten", Mage.CHARGE_FULL))
	var half: float = float(mage.call("hasten", Mage.CHARGE_LANCE))

	# ---- THE CHARGE -----------------------------------------------------------
	check("a tap, half a charge and a full one: the spike, the lance and the lasers - 20, 30 and 45 mana",
		int(mage.call("charge_power", half * 0.5)) == Mage.CAST_TAP
		and int(mage.call("charge_power", half)) == Mage.CAST_LANCE
		and int(mage.call("charge_power", full)) == Mage.CAST_LASERS
		and int(mage.call("cast_mana", Mage.CAST_TAP)) == 20 and Mage.LANCE_MANA == 30 and Mage.LASERS_MANA == 45)
	mage.call("attack_action")
	check("the attack pressed starts a charge and casts nothing yet",
		bool(mage.get("charging")) and int(mage.get("mana")) == 1000 and not bool(mage.get("is_casting")))
	var bar: Node2D = mage.get_node_or_null("chargebar") as Node2D
	mage.call("_charge_tick", 0.05, true)
	var hidden_for_a_tap: bool = bar != null and not bar.visible
	mage.call("_charge_tick", 0.2, true)
	check("  a bar under the mage shows it filling, once it is held longer than a tap",
		hidden_for_a_tap and bar.visible and bar.position.y >= 0.0, [bar != null, mage.get("charge_held")])
	mage.set("is_casting", true)
	var before_wait: float = float(mage.get("charge_held"))
	mage.call("_charge_tick", 0.3, true)
	check("  and it fills only while no cast is cooling down",
		is_equal_approx(float(mage.get("charge_held")), before_wait))
	check("  let go before the cooldown is over, it casts nothing, as a press then never did",
		int(mage.call("_charge_tick", 0.0, false)) == -1 and not bool(mage.get("charging")) and not bar.visible
		and int(mage.get("mana")) == 1000)
	mage.set("is_casting", false)
	mage.call("attack_action")
	mage.call("_charge_tick", 0.05, true)
	var spikes_before: int = get_tree().current_scene.get_child_count()
	check("a tap let go is the spike, for 20", int(mage.call("_charge_tick", 0.0, false)) == Mage.CAST_TAP
		and int(mage.get("mana")) == 980 and get_tree().current_scene.get_child_count() > spikes_before)
	mage.set("is_casting", false)
	mage.call("attack_action")
	mage.call("_charge_tick", half + 0.01, true)
	check("half a charge let go is the lance, for 30", int(mage.call("_charge_tick", 0.0, false)) == Mage.CAST_LANCE
		and int(mage.get("mana")) == 950)
	mage.set("is_casting", false)
	mage.set("mana", 40)
	mage.call("attack_action")
	mage.call("_charge_tick", 5.0, true)
	check("  a full charge with mana for the lance and not the lasers is the lance",
		is_equal_approx(float(mage.get("charge_held")), full)
		and int(mage.call("_charge_tick", 0.0, false)) == Mage.CAST_LANCE and int(mage.get("mana")) == 10)
	mage.set("is_casting", false)
	mage.set("mana", 1000)
	check("the touch pad's Attack held repeats only with the Meteorite, and its skill is the Chain",
		not bool(mage.call("touch_attack_repeats")) and str(mage.call("touch_skill_name")) == "Chain")
	mage.set("equipped", {"weapon": "meteorite"})
	var meteors_before: int = arena.get_children().filter(func(n: Node) -> bool: return n is Meteor).size()
	mage.call("attack_action")
	var meteors_after: int = arena.get_children().filter(func(n: Node) -> bool: return n is Meteor).size()
	check("  with the Meteorite the press is the meteor at once, nothing charged",
		bool(mage.call("touch_attack_repeats")) and not bool(mage.get("charging")) and meteors_after > meteors_before)
	mage.set("equipped", {})
	mage.set("is_casting", false)
	for n in arena.get_children():
		if n is Meteor:
			n.queue_free()

	# ---- THE ICE LANCE --------------------------------------------------------
	var lance_at := base + Vector2(0, 3000)
	mage.global_position = lance_at
	var marks: Array = Mage.lance_marks(mage, lance_at, lance_at + Vector2(400, 0))
	var in_line: bool = marks.size() == Mage.LANCE_SPIKES
	for k in marks.size():
		in_line = in_line and (marks[k] as Vector2).is_equal_approx(lance_at + Vector2(Mage.LANCE_START + Mage.LANCE_GAP * k, 0))
	check("the lance: six spikes in a line toward the aim, LANCE_START out and LANCE_GAP apart", in_line, marks)
	_attack_wall(arena, lance_at + Vector2(100, 0), Vector2(8, 200), 1)
	for i in 4:
		await get_tree().physics_frame
	var walled: Array = Mage.lance_marks(mage, lance_at, lance_at + Vector2(400, 0))
	check("  stopping at a wall across its way", walled.size() == 3, walled.size())
	var lane := base + Vector2(0, 3600)
	mage.global_position = lane
	var between: CharacterBody2D = _kit_dummy(arena, lane + Vector2(Mage.LANCE_START + Mage.LANCE_GAP * 1.5, 0))
	for i in 4:
		await get_tree().physics_frame
	var spikes: Array = mage.call("cast_lance", lane + Vector2(400, 0))
	var waits: bool = spikes.size() == Mage.LANCE_SPIKES
	for k in spikes.size():
		waits = waits and is_equal_approx(float(spikes[k].get("delay")), Mage.LANCE_STEP * k) \
			and (spikes[k] as CanvasItem).visible == (k == 0) and is_same(spikes[k].get("struck"), spikes[0].get("struck"))
	check("  each spike a LANCE_STEP after the one before, unseen until then, all sharing what they hit", waits)
	for i in 4:
		await get_tree().physics_frame
	spikes[1].call("_apply_area_damage")
	spikes[2].call("_apply_area_damage")
	check("  a monster under two of its spikes takes one", between.taken.size() == 1, between.taken)
	spikes[3].call("_physics_process", Mage.LANCE_STEP * 3 + 0.01)
	check("  and a spike comes down when its turn comes", (spikes[3] as CanvasItem).visible)
	for spell in spikes:
		(spell as Node).queue_free()

	# ---- CIRCLE LASERS --------------------------------------------------------
	var ring_at := base + Vector2(0, 6000)
	var near: CharacterBody2D = _kit_dummy(arena, ring_at + Vector2(40, 0))
	var mid: CharacterBody2D = _kit_dummy(arena, ring_at + Vector2(0, 120))
	var past: CharacterBody2D = _kit_dummy(arena, ring_at + Vector2(-200, 0))
	var hand: Node2D = _weapon_hand(arena, ring_at + Vector2(0, -300))
	for i in 4:
		await get_tree().physics_frame
	var lasers: Node2D = Lasers.new()
	lasers.set("damage", 30)
	lasers.set("caster", hand)
	arena.add_child(lasers)
	lasers.global_position = ring_at
	var ring_pool: Array = [near, mid, past]
	var t: float = 0.0
	while t < float(lasers.call("lifetime")) - 0.02:
		lasers.call("advance", 1.0 / 60.0, ring_pool)
		t += 1.0 / 60.0
	check("circle lasers: each of the three rings strikes every monster it passes, once, as far as REACH",
		near.taken.size() == Lasers.RINGS and mid.taken.size() == Lasers.RINGS and past.taken.is_empty()
		and near.taken.all(func(h: Array) -> bool: return h[0] == 30 and h[1] == Element.Type.LIGHT),
		[near.taken, mid.taken, past.taken])
	check("  and pays the caster the spike's magic XP for each strike",
		int(hand.get("magic_xp")) == Lasers.MAGIC_XP_ON_HIT * Lasers.RINGS * 2, hand.get("magic_xp"))
	check("  the Endless's swarm puts stand-ins where it reaches",
		lasers.is_in_group(&"swarm_focus") and is_equal_approx(float(lasers.call("swarm_reach")), Lasers.REACH))
	lasers.free()
	var gold: Node2D = Lasers.new()
	gold.set("damage", 60)
	gold.set("critical", true)
	arena.add_child(gold)
	gold.global_position = ring_at
	var crit_before: int = near.crits
	gold.call("advance", 0.2, ring_pool)
	check("  a critical cast's rings are gold and its hits critical", near.crits > crit_before)
	gold.free()
	var shown_only: Node2D = Lasers.new()
	shown_only.set("damage", 30)
	shown_only.set("cosmetic", true)
	arena.add_child(shown_only)
	shown_only.global_position = ring_at
	var near_was: int = near.taken.size()
	shown_only.call("advance", 0.4, ring_pool)
	check("  another player's lasers drawn here strike nothing", near.taken.size() == near_was)
	shown_only.free()
	mage.global_position = ring_at + Vector2(0, -60)
	mage.set("crit_chance", 0.0)
	var cast: Node2D = mage.call("cast_lasers", ring_at + Vector2(30, 10))
	check("the full charge bursts its rings out of the monster nearest the aim, for a cast's hit",
		cast != null and cast.global_position.is_equal_approx(Targets.body_point(near))
		and int(cast.get("damage")) == int(mage.call("cast_damage", false)), cast.global_position if cast else null)
	cast.free()

	# ---- THE CHAIN -------------------------------------------------------------
	var row := base + Vector2(0, 9000)
	mage.global_position = row + Vector2(-200, 0)
	var links: Array = []
	for k in 6:
		links.append(_kit_dummy(arena, row + Vector2(20.0 + 100.0 * k, 0)))
	for i in 4:
		await get_tree().physics_frame
	var found: Array = Chain.chain_targets(mage, row)
	check("the chain: the monster nearest the aim, then the next nearest, JUMPS times, each once",
		found.size() == Chain.JUMPS + 1 and found == links.slice(0, Chain.JUMPS + 1), found.size())
	var unit: int = int(mage.call("cast_damage", false))
	mage.set("chain_cooldown_left", 0.0)
	mage.set("mana", 1000)
	var struck: Dictionary = mage.call("cast_chain", row)
	var falls: bool = str(struck.get("kind", "")) == "chain"
	for k in Chain.JUMPS + 1:
		var h: Array = (links[k] as Node).get("taken")
		falls = falls and h.size() == 1 and int(h[0][0]) == roundi(unit * Mage.CHAIN_FIRST * pow(Mage.CHAIN_FALLOFF, k)) \
			and int(h[0][1]) == Element.Type.LIGHTNING
	check("  CHAIN_FIRST of a cast on the first, CHAIN_FALLOFF less a jump, as lightning - the sixth untouched",
		falls and links[5].taken.is_empty(), [unit, links[0].taken, links[4].taken])
	check("  for CHAIN_MANA, once in CHAIN_COOLDOWN",
		int(mage.get("mana")) == 1000 - Mage.CHAIN_MANA
		and is_equal_approx(float(mage.get("chain_cooldown_left")), float(mage.call("hasten", Mage.CHAIN_COOLDOWN))))
	check("  not ready yet, it says when", str(mage.call("chain_refusal")) == "Chain ready in 3s",
		mage.call("chain_refusal"))
	mage.set("chain_cooldown_left", 0.0)
	var nothing: Dictionary = mage.call("cast_chain", row + Vector2(0, 400))
	check("  nothing near where it was aimed: nothing cast, nothing spent",
		nothing.is_empty() and int(mage.get("mana")) == 1000 - Mage.CHAIN_MANA)
	mage.set("mana", 1000)
	var first_down: Dictionary = mage.call("_chain_click", 0.0, true, row, Chain.SEEK)
	mage.set("chain_cooldown_left", 0.0)
	var still_down: Dictionary = mage.call("_chain_click", 0.0, true, row, Chain.SEEK)
	check("right-click casts it the frame it goes down, not again while held",
		not first_down.is_empty() and still_down.is_empty())
	mage.call("_chain_click", 0.0, false, row, Chain.SEEK)
	var walled_row := base + Vector2(0, 9600)
	var w0: CharacterBody2D = _kit_dummy(arena, walled_row)
	var w1: CharacterBody2D = _kit_dummy(arena, walled_row + Vector2(80, 0))
	_kit_dummy(arena, walled_row + Vector2(180, 0))
	_attack_wall(arena, walled_row + Vector2(130, 0), Vector2(8, 300), 1)
	for i in 4:
		await get_tree().physics_frame
	var stopped: Array = Chain.chain_targets(mage, walled_row)
	check("  and it does not jump through a wall", stopped == [w0, w1], stopped.size())

	# ---- THE RAIN AND THE GIANT -------------------------------------------------
	var rain_at := base + Vector2(0, 12000)
	mage.global_position = rain_at + Vector2(-250, 0)
	var centre: CharacterBody2D = _kit_dummy(arena, rain_at)
	var ways: Array = []
	for k in Chain.RAIN_WAYS:
		ways.append(_kit_dummy(arena, rain_at + Vector2.from_angle(TAU * (k + 0.5) / Chain.RAIN_WAYS) * 100.0))
	var further: CharacterBody2D = _kit_dummy(arena, rain_at + Vector2.from_angle(TAU * 0.5 / Chain.RAIN_WAYS) * 180.0)
	for i in 4:
		await get_tree().physics_frame
	var spread: Array = Chain.rain_targets(mage, centre)
	check("the rain: from the first monster to the nearest in each of eight directions",
		spread.size() == Chain.RAIN_WAYS and not spread.has(further) and not spread.has(centre), spread.size())
	mage.set("equipped", {"weapon": "meteorite"})
	mage.set("rain_chance", 1.0)
	mage.set("giant_chance", 0.0)
	mage.set("chain_cooldown_left", 0.0)
	mage.set("mana", 1000)
	var rained: Dictionary = mage.call("cast_chain", rain_at)
	var each: int = int(ways[0].taken[0][0]) if not ways[0].taken.is_empty() else -1
	var top: int = int(centre.taken[0][0]) if not centre.taken.is_empty() else -1
	check("  with the Meteorite, one right-click in ten: RAIN_FIRST on the first, RAIN_EACH on each of the eight",
		str(rained.get("kind", "")) == "rain" and (rained.get("struck", []) as Array).size() == Chain.RAIN_WAYS + 1
		and ways.all(func(d: Node) -> bool: return (d.get("taken") as Array).size() == 1)
		and further.taken.is_empty() and absi(top - each * 2) <= 1, [top, each])
	mage.set("rain_chance", 0.0)
	mage.set("giant_chance", 1.0)
	mage.set("chain_cooldown_left", 0.0)
	var giant_at := base + Vector2(0, 15000)
	mage.global_position = giant_at + Vector2(-300, 0)
	var crushed: CharacterBody2D = _kit_dummy(arena, giant_at + Vector2(100, 0))
	var called: Dictionary = mage.call("cast_chain", giant_at)
	var giant: Meteor = called.get("made") as Meteor
	check("  and one in a hundred, THE GIANT METEOR: GIANT_MULT casts, three times the size",
		str(called.get("kind", "")) == "giant" and giant != null and giant.giant
		and giant.explosion_damage == roundi(giant.crater_hit * Mage.GIANT_MULT)
		and giant.scale.is_equal_approx(Vector2.ONE * Meteor.GIANT_SCALE)
		and is_equal_approx(giant.hit_reach(), Meteor.HIT_RADIUS * Meteor.GIANT_SCALE)
		and is_equal_approx(giant.fall_seconds, Meteor.GIANT_FALL), called)
	if giant != null:
		giant.set_physics_process(false)
		for i in 4:
			await get_tree().physics_frame
		giant.advance(giant.fall_seconds + 0.01)
		var before_the_wave: int = crushed.taken.size()
		for i in 20:
			giant.advance(Meteor.GIANT_WAVE / 10.0)
		var craters: Array = arena.get_children().filter(func(n: Node) -> bool: return n is BurningCrater)
		var crater: BurningCrater = craters[-1] if not craters.is_empty() else null
		check("  it lands on what stands a hundred pixels off - its hit going out over GIANT_WAVE - and burns as wide, from an ordinary cast",
			before_the_wave == 0 and crushed.taken.size() == 1 and int(crushed.taken[0][0]) == giant.explosion_damage
			and crater != null and is_equal_approx(crater.radius * crater.scale.x, giant.hit_reach())
			and is_equal_approx(crater.swarm_reach(), giant.hit_reach()) and crater.hit_damage == giant.crater_hit,
			crushed.taken)
	mage.set("giant_chance", Mage.GIANT_CHANCE)
	mage.set("rain_chance", Mage.RAIN_CHANCE)
	check("  both rolled from their chances, or every time with the owner panel's switches",
		_func_body(_code_src("res://src/characters/mage.gd"), "func cast_chain(").contains("meteorite and (rare_forced() or randf() < giant_chance)")
		and _func_body(_code_src("res://src/characters/mage.gd"), "func cast_chain(").contains("meteorite and (common_forced() or randf() < rain_chance)")
		and is_equal_approx(Mage.GIANT_CHANCE, 0.01) and is_equal_approx(Mage.RAIN_CHANCE, 0.1))

	# ---- THE THREE METEORS -------------------------------------------------------
	mage.set("double_cast_chance", 0.0)
	var kinds: Dictionary = {}
	var sky := base + Vector2(0, 18000)
	for i in 120:
		var dropped: Array = mage.call("call_meteor", sky)
		for m in dropped:
			kinds[int(m.element)] = int(kinds.get(int(m.element), 0)) + 1
			m.free()
	check("each meteor is fire, ice or lightning, a third each",
		kinds.size() == Meteor.KINDS and kinds.values().all(func(n: int) -> bool: return n > 20), kinds)
	var ice_at := base + Vector2(0, 21000)
	var chilled: CharacterBody2D = _kit_dummy(arena, ice_at + Vector2(12, 0))
	var warm: CharacterBody2D = _kit_dummy(arena, ice_at + Vector2(Meteor.HIT_RADIUS + 30.0, 0))
	var ice: Meteor = (load("res://scene/projectiles/meteor.tscn") as PackedScene).instantiate()
	ice.element = Meteor.ICE
	ice.explosion_damage = 50
	ice.caster = hand
	arena.add_child(ice)
	ice.global_position = ice_at
	ice.set_physics_process(false)
	for i in 4:
		await get_tree().physics_frame
	var fires_before: int = arena.get_children().filter(func(n: Node) -> bool: return n is BurningCrater).size()
	ice.advance(ice.fall_seconds + 0.01)
	check("an ice meteor falls frost-blue, hits, and freezes what it hits for ICE_FREEZE - and leaves no fire",
		chilled.taken.size() == 1 and is_equal_approx(chilled.frozen, Meteor.ICE_FREEZE) and is_zero_approx(warm.frozen)
		and arena.get_children().filter(func(n: Node) -> bool: return n is BurningCrater).size() == fires_before
		and ice.palette()["arc"] == Meteor.PALETTES[Meteor.ICE]["arc"], [chilled.taken, chilled.frozen, warm.frozen])
	var shock_at := base + Vector2(0, 24000)
	_kit_dummy(arena, shock_at + Vector2(12, 0))
	var shock: Meteor = (load("res://scene/projectiles/meteor.tscn") as PackedScene).instantiate()
	shock.element = Meteor.SHOCK
	shock.explosion_damage = 50
	shock.caster = hand
	arena.add_child(shock)
	shock.global_position = shock_at
	shock.set_physics_process(false)
	for i in 4:
		await get_tree().physics_frame
	shock.advance(shock.fall_seconds + 0.01)
	var grounds: Array = arena.get_children().filter(func(n: Node) -> bool: return str(n.name).begins_with("chargedground"))
	check("a lightning meteor leaves the ground charged, zapping ZAP_SHARE of its hit",
		grounds.size() == 1 and int(grounds[0].get("damage")) == roundi(50 * Ground.ZAP_SHARE), grounds.size())
	var zap_at := base + Vector2(0, 27000)
	var zapped: Array = []
	for k in 4:
		zapped.append(_kit_dummy(arena, zap_at + Vector2(10.0 + 12.0 * k, 0)))
	var ground: Node2D = Ground.spawn(arena, zap_at, 50, false, hand)
	var other_patch: Node2D = Ground.spawn(arena, zap_at, 50, false, hand)
	ground.call("advance", 0.01, zapped)
	other_patch.call("advance", 0.01, zapped)
	check("  the ZAPS nearest in it at once, as lightning - and a second patch on them zaps only one the first left",
		zapped.all(func(d: Node) -> bool: return (d.get("taken") as Array) == [[10, Element.Type.LIGHTNING]])
		and int(ground.get("zaps_made")) == Ground.ZAPS and int(other_patch.get("zaps_made")) == 1,
		[zapped[0].taken, zapped[3].taken, other_patch.get("zaps_made")])
	ground.call("advance", Ground.SECONDS, [])
	check("  and the charge runs out after SECONDS", ground.is_queued_for_deletion())
	other_patch.free()

	# A real monster, frozen.
	var sprite: BaseEnemy = (load("res://scene/enemy/firesprite.tscn") as PackedScene).instantiate()
	arena.add_child(sprite)
	sprite.global_position = base + Vector2(0, 30000)
	sprite.set_physics_process(false)
	sprite.freeze(1.0)
	var look: AnimatedSprite2D = sprite.get_node_or_null("animatedsprite2d") as AnimatedSprite2D
	var held_still: bool = bool(sprite.call("_frozen_tick", 0.6))
	var frost: Sprite2D = look.get_node_or_null(BaseEnemy.FROST_NODE) as Sprite2D if look != null else null
	check("a monster frozen stands still, its picture stopped and frosted over - its own frame, in FROZEN_TINT",
		sprite.is_frozen() and held_still and look != null and not look.is_playing()
		and frost != null and frost.texture == look.sprite_frames.get_frame_texture(look.animation, look.frame)
		and frost.material == BaseEnemy.frost_material())
	var thawed: bool = not bool(sprite.call("_frozen_tick", 0.5))
	check("  and thaws when its time is up", thawed and not sprite.is_frozen() and look.is_playing()
		and (look.get_node_or_null(BaseEnemy.FROST_NODE) == null or look.get_node(BaseEnemy.FROST_NODE).is_queued_for_deletion()))
	sprite.add_to_group(&"unpushable")
	sprite.freeze(1.0)
	check("  a boss holds its ground", not sprite.is_frozen())
	sprite.free()

	# ---- THE PICTURES ------------------------------------------------------------
	var was_shown: Variant = Settings.get_value("others_attacks")
	Settings.set_value("others_attacks", true)
	var picture := Node2D.new()
	arena.add_child(picture)
	var pic_at := base + Vector2(0, 33000)
	picture.global_position = pic_at + Vector2(-200, 0)
	var stand_in: CharacterBody2D = _kit_dummy(arena, pic_at + Vector2(8, 0))
	for i in 4:
		await get_tree().physics_frame
	check("on the wire: \"chain\" after the barrier's \"ring\" (the tank's \"dome\" after it since 0.182.0), and a meteor's kind in its flags",
		RemoteAttacks.KINDS.find("chain") == RemoteAttacks.KINDS.find("ring") + 1 and RemoteAttacks.meteor_element(RemoteAttacks.meteor_flags(Meteor.ICE, false)) == Meteor.ICE
		and RemoteAttacks.meteor_element(RemoteAttacks.meteor_flags(Meteor.SHOCK, false)) == Meteor.SHOCK
		and RemoteAttacks.meteor_element(RemoteAttacks.meteor_flags(Meteor.FIRE, true)) == Meteor.FIRE
		and RemoteAttacks.meteor_flags(Meteor.FIRE, true) & RemoteAttacks.FLAG_GIANT != 0)
	var seen: Array = RemoteAttacks.fire(picture, ["meteor", 0, picture.global_position.x, picture.global_position.y,
		pic_at.x, pic_at.y, 0, RemoteAttacks.FLAG_ICE])
	var ice_pic: Meteor = seen[0] as Meteor if not seen.is_empty() else null
	if ice_pic != null:
		ice_pic.set_physics_process(false)
		ice_pic.advance(ice_pic.fall_seconds + 0.01)
	check("another player's ice meteor freezes the monsters this game runs, and hits nothing",
		ice_pic != null and ice_pic.cosmetic and ice_pic.element == Meteor.ICE
		and is_equal_approx(stand_in.frozen, Meteor.ICE_FREEZE) and stand_in.taken.is_empty())
	var drawn_before: int = get_tree().current_scene.get_child_count()
	RemoteAttacks.fire(picture, ["stalag", 0, picture.global_position.x, picture.global_position.y,
		pic_at.x + 300.0, pic_at.y, 0, RemoteAttacks.FLAG_LANCE])
	var lance_pics: Array = get_tree().current_scene.get_children().slice(drawn_before).filter(
		func(n: Node) -> bool: return "delay" in n and n.get("cosmetic") == true)
	check("  their lance is six spikes, one after another, touching nothing",
		lance_pics.size() == Mage.LANCE_SPIKES and is_equal_approx(float(lance_pics[-1].get("delay")), Mage.LANCE_STEP * 5),
		lance_pics.size())
	for n in lance_pics:
		n.queue_free()
	var rings: Array = RemoteAttacks.fire(picture, ["stalag", 0, picture.global_position.x, picture.global_position.y,
		pic_at.x, pic_at.y, 0, RemoteAttacks.FLAG_LASERS])
	check("  their lasers, rings that strike nothing",
		not rings.is_empty() and rings[0].get("cosmetic") == true and rings[0].get_script() == Lasers)
	for n in rings:
		n.queue_free()
	var bolts: Array = RemoteAttacks.fire(picture, ["chain", 0, picture.global_position.x, picture.global_position.y,
		pic_at.x, pic_at.y, 0, 0])
	check("  and their chain, found again from the first monster on this game's copies",
		not bolts.is_empty() and (bolts[0].get("links") as Array).size() >= 1 and stand_in.taken.is_empty())
	for n in bolts:
		n.queue_free()
	Settings.set_value("others_attacks", was_shown)
	mage.queue_free()
	arena.queue_free()
	for n in get_tree().current_scene.get_children().slice(scene_had):
		n.queue_free()
	for mark in get_tree().get_nodes_in_group("blastmarks"):
		mark.queue_free()
	await get_tree().process_frame
	print("  the mage's kit: done")


func _test_the_tanks_fire_dome() -> void:
	section("THE TANK'S FIRE DOME - right-click, his fire ring, lasers round it, a glass dome, heat, burst, Inferno (0.182.0)")
	const Tank := preload("res://src/characters/tank.gd")
	const FireDome := preload("res://src/projectiles/firedome.gd")
	const ForgeRun := preload("res://src/world/forge/forgerun.gd")
	const HitSource := preload("res://src/shared/hitsource.gd")
	var scene_had: int = get_tree().current_scene.get_child_count()
	var arena := Node2D.new()
	add_child(arena)
	var base := Vector2(-139000.0, 81000.0)
	var tank: Node2D = (load("res://scene/characters/tank.tscn") as PackedScene).instantiate()
	arena.add_child(tank)
	tank.set_physics_process(false)
	tank.global_position = base
	tank.set("spawn_parent_override", arena)
	tank.set("equipped", {})
	tank.set("max_mana", 1000)
	tank.set("mana", 1000)

	# ---- THE AURA, CENTRED --------------------------------------------------
	var fire: Node2D = tank.get_node(^"firering") as Node2D
	var own: Node2D = tank.get_node(^"ring") as Node2D
	var shape: CollisionShape2D = tank.get_node(^"aura/collisionshape2d") as CollisionShape2D
	var feet: Vector2 = tank.call("aim_ring_feet")
	var fire_middle: Vector2 = fire.position + FireDome.RING_MIDDLE * fire.scale
	var aura_middle: Vector2 = (shape.get_parent() as Node2D).position + shape.position
	check("the tank's fire ring, his small ring and the aura's reach all have their middle on his feet (the owner: \"tanks aura is not symetrical\")",
		feet.is_equal_approx(Vector2(-0.5, -18.0)) and fire_middle.is_equal_approx(feet) and aura_middle.is_equal_approx(feet)
		and ForgeRun.AURA_OFFSET.is_equal_approx(feet), [feet, fire_middle, aura_middle])
	check("  and the fire ring's art is scaled the same both ways, as the dome draws it",
		is_equal_approx(fire.scale.x, fire.scale.y) and is_equal_approx(fire.scale.x, FireDome.AURA_SCALE), fire.scale)

	# ---- THE RIGHT-CLICK ----------------------------------------------------
	check("the touch pad's skill button is the tank's Dome, and the loop reads right-click (or it) every frame",
		str(tank.call("touch_skill_name")) == "Dome"
		and _func_body(_code_src("res://src/characters/tank.gd"), "func _physics_process(").contains(
			"_dome_click(delta, right_click_held() or TouchControls.skill_fired)"))
	tank.set("dome_sticks_chance", 1.0)
	tank.set("dome_inferno_chance", 1.0)
	var made: Dictionary = tank.call("_dome_click", 0.0, true)
	var dome: Node2D = made.get("dome") as Node2D
	check("a right-click plants a dome on his feet, any weapon, for 40 mana and a 10 s cooldown - and rolls nothing without Dynamite",
		str(made.get("kind")) == "dome" and dome != null and dome.global_position.is_equal_approx(base + feet)
		and not bool(dome.get("inferno")) and (made.get("sticks") as Array).is_empty()
		and int(tank.get("mana")) == 1000 - Tank.DOME_MANA
		and is_equal_approx(float(tank.get("dome_cooldown_left")), float(tank.call("hasten", Tank.DOME_COOLDOWN))), made)
	var held: Dictionary = tank.call("_dome_click", 0.1, true)
	tank.call("_dome_click", 0.1, false)
	var cooling: Dictionary = tank.call("_dome_click", 0.1, true)
	check("  held, nothing more; clicked again while it cools down, nothing, and it says when",
		held.is_empty() and cooling.is_empty() and int(tank.get("mana")) == 1000 - Tank.DOME_MANA
		and str(tank.call("dome_refusal")).begins_with("Dome ready in"))
	tank.set("dome_cooldown_left", 0.0)
	tank.set("mana", Tank.DOME_MANA - 1)
	check("  and short of mana it says so", str(tank.call("dome_refusal")) == "Not enough mana")
	tank.set("mana", 1000)
	if dome != null:
		dome.queue_free()

	# ---- WHAT IT IS ---------------------------------------------------------
	var at := base + Vector2(0, 2000)
	var d1: Node2D = FireDome.spawn(arena, at, 10, false, false, null)
	d1.set_physics_process(false)
	var outline: Vector3 = d1.call("size")
	check("as wide as his fire ring, as deep in front as the ring is, and 0.8 of its width tall",
		is_equal_approx(FireDome.RADIUS, FireDome.RING_HALF.x * FireDome.AURA_SCALE)
		and is_equal_approx(outline.x, FireDome.RADIUS) and is_equal_approx(outline.y, FireDome.RADIUS * FireDome.HEIGHT)
		and is_equal_approx(outline.z, FireDome.RADIUS * FireDome.RING_HALF.y / FireDome.RING_HALF.x), outline)
	check("its outline: half an ellipse over the floor ring, the floor ring's own under",
		BulletField.in_dome(Vector2(0, -outline.y + 2), outline) and not BulletField.in_dome(Vector2(0, -outline.y - 2), outline)
		and BulletField.in_dome(Vector2(0, outline.z - 2), outline) and not BulletField.in_dome(Vector2(0, outline.z + 2), outline)
		and BulletField.in_dome(Vector2(outline.x - 2, 0), outline) and not BulletField.in_dome(Vector2(outline.x + 2, 0), outline))
	var floor_ring: Sprite2D = d1.get("_floor") as Sprite2D
	var aura_art: Texture2D = ((fire as AnimatedSprite2D).sprite_frames.get_frame_texture(&"firering", 0) as AtlasTexture).atlas
	check("made of his fire ring - the aura's own art, on the floor under everybody - lasers round it and a glass dome over them",
		floor_ring != null and floor_ring.texture == aura_art and floor_ring.material is ShaderMaterial
		and (d1.get("_back") as Node2D).z_index == FireDome.FLOOR_Z and d1.z_index == FireDome.FRONT_Z
		and FireDome.LASERS == 3 and d1.get_node_or_null(^"nearlasers") != null)
	check("  the Endless's swarm finds it (swarm_focus) as far as its burst reaches",
		d1.is_in_group(&"swarm_focus") and is_equal_approx(float(d1.call("swarm_reach")), FireDome.RADIUS + FireDome.BURST_REACH))

	# ---- THE HEAT -----------------------------------------------------------
	d1.set("heat", 0.0)
	var cold: Color = d1.call("heat_colour")
	var cold_edge: float = d1.call("edge_multiplier")
	var cold_burst: float = d1.call("burst_multiplier")
	d1.set("heat", 1.0)
	var hot: Color = d1.call("heat_colour")
	check("heat is its colour - the fire ring's orange cold, blue at full - and its edge burns up to 3x, its burst up to 5x",
		cold.is_equal_approx(FireDome.HEAT_COLOURS[0]) and hot.is_equal_approx(FireDome.HEAT_COLOURS[3])
		and is_equal_approx(cold_edge, 1.0) and is_equal_approx(float(d1.call("edge_multiplier")), 3.0)
		and is_equal_approx(cold_burst, 1.0) and is_equal_approx(float(d1.call("burst_multiplier")), 5.0))
	d1.set("heat", 0.0)

	# ---- THE EDGE -----------------------------------------------------------
	var inside: CharacterBody2D = _kit_dummy(arena, at + Vector2(0, -20))
	var on_edge: CharacterBody2D = _kit_dummy(arena, at + Vector2(FireDome.RADIUS + 4.0, 0))
	var outside: CharacterBody2D = _kit_dummy(arena, at + Vector2(FireDome.RADIUS + 40.0, 0))
	for i in 4:
		await get_tree().physics_frame
	var pool: Array = [inside, on_edge, outside]
	d1.call("advance", 0.0, pool)
	check("a monster inside it or touching its edge burns - a ring tick of fire - and heats it; one further out does not",
		inside.get("taken") == [[10, Element.Type.FIRE]] and on_edge.get("taken") == [[10, Element.Type.FIRE]]
		and (outside.get("taken") as Array).is_empty() and int(d1.get("touches")) == 2
		and is_equal_approx(float(d1.get("heat")), 2.0 * FireDome.HEAT_PER_TOUCH),
		[inside.get("taken"), on_edge.get("taken"), outside.get("taken"), d1.get("heat")])
	d1.call("advance", FireDome.EDGE_EVERY * 0.5, pool)
	var waited: bool = (inside.get("taken") as Array).size() == 1
	d1.set("heat", 1.0)
	d1.call("advance", FireDome.EDGE_EVERY * 0.5, pool)
	check("  every EDGE_EVERY, not every tick - and hot, three times as hard",
		waited and (inside.get("taken") as Array).size() == 2 and int((inside.get("taken") as Array)[1][0]) == 30,
		inside.get("taken"))

	# ---- THE BURST ----------------------------------------------------------
	for body in pool:
		body.set("taken", [])
	d1.call("advance", FireDome.SECONDS, pool)
	var burst_hit: int = roundi(10 * FireDome.BURST_TICKS * FireDome.BURST_MOST)
	check("when it ends it bursts: fire on everything within BURST_REACH of its edge, 6 ring ticks - 5x at full heat",
		inside.get("taken") == [[burst_hit, Element.Type.FIRE]] and on_edge.get("taken") == [[burst_hit, Element.Type.FIRE]]
		and (outside.get("taken") as Array).is_empty() and int(d1.get("burst_hits")) == 2,
		[inside.get("taken"), outside.get("taken"), burst_hit])
	# THE SHOCKWAVE (0.183.0): "need a shockwave after bubble pops".
	var popped_front: float = d1.call("shock_front")
	var bend: ColorRect = d1.get_node_or_null(^"behind/shockbend") as ColorRect
	var popped_bending: bool = bend != null and bend.visible and bend.material is ShaderMaterial
	d1.call("advance", FireDome.SHOCK_SECONDS * 0.5, pool)
	var half_front: float = d1.call("shock_front")
	var half_there: bool = not d1.is_queued_for_deletion() and bend.visible
	check("as it pops a shockwave runs out across the floor from its edge, the floor bent under its front, fast then slowing",
		popped_bending and is_equal_approx(popped_front, FireDome.RADIUS)
		and half_front > FireDome.RADIUS + (float(d1.call("shock_reach")) - FireDome.RADIUS) * 0.5
		and half_front < float(d1.call("shock_reach")) and half_there
		and is_equal_approx(float(d1.call("shock_reach")), FireDome.RADIUS * FireDome.SHOCK_REACH)
		and bend.z_index == 0 and (d1.get("_back") as Node2D).is_ancestor_of(bend),
		[popped_front, half_front, popped_bending])
	var unpopped: Node2D = FireDome.new()
	var no_front: float = unpopped.call("shock_front")
	unpopped.free()
	check("  and before it pops there is none", no_front == -1.0)
	d1.call("advance", FireDome.SHOCK_SECONDS * 0.5 + 0.01, pool)
	check("  and once the wave has run out the dome is gone", d1.is_queued_for_deletion())

	# ---- BULLETS ------------------------------------------------------------
	var field := BulletField.new()
	arena.add_child(field)
	field.bounds = Rect2(-1000, -1000, 2000, 2000)
	var slot: int = field.add_dome(Vector2.ZERO, outline.x, outline.y, outline.z, false)
	field.spawn(Vector2(-200, 0), 0.0, 400.0, Color.RED, false, 0.0, 0.0, 14.0, 7, 0)
	field.spawn(Vector2(-200, 200), 0.0, 400.0, Color.RED, false, 0.0, 0.0, 14.0, 7, 0)
	var struck: int = 0
	for i in 20:
		struck += field.step(0.05, Vector2(0, -10), 8.0, 0.0, false).x
	var burnt: PackedVector2Array = field.take_dome(slot)
	check("a bullet that comes into its outline burns up, where and for how much it would have hit written down; one going by does not",
		field.count == 1 and burnt.size() == 1 and absf(burnt[0].x + outline.x) < 22.0 and field.dome_damage(slot) == 7
		and struck == 0 and field.position_of(0).y > 100.0, [field.count, burnt, struck])
	check("  so whoever stands inside is safe from them; asked again, nothing new", field.take_dome(slot).is_empty())
	field.drop_dome(slot)
	field.clear()
	field.spawn(Vector2(-200, 0), 0.0, 400.0, Color.RED, false, 0.0, 0.0, 14.0, 7, 0)
	for i in 20:
		field.step(0.05, Vector2(0, 600), 8.0, 0.0, false)
	check("  taken away, bullets pass where it stood, and the field asks nothing more of a step",
		field.count == 1 and int(field.get("_domes")) == 0
		and _func_body(_code_src("res://src/shared/bulletfield.gd"), "func step(").contains("var domed: bool = _domes > 0")
		and _func_body(_code_src("res://src/shared/bulletfield.gd"), "func step(").contains("if domed and drawn.x > dome_left"))
	field.clear()
	var bouncy: int = field.add_dome(Vector2.ZERO, outline.x, outline.y, outline.z, true)
	field.spawn(Vector2(-200, 0), 0.0, 400.0, Color.RED, false, 0.0, 0.0, 14.0, 7, 0)
	field.spawn(Vector2(0, -20), 0.0, 400.0, Color.RED, false, 0.0, 0.0, 14.0, 7, 0)
	var bounced_struck: int = 0
	for i in 20:
		bounced_struck += field.step(0.05, Vector2(-300, 0), 8.0, 0.0, false).x
	var back_one: int = 0 if field.position_of(0).x < field.position_of(1).x else 1
	check("the Inferno's dome throws a bullet coming in back out, white and harmless - it passes through a player - and keeps its damage",
		field.count == 2 and field.velocity_of(back_one).x < 0.0 and field.damage_of(back_one) == -1
		and field.colour_of(back_one).is_equal_approx(BulletField.BOUNCED_COLOUR) and bounced_struck == 0
		and field.dome_damage(bouncy) == 7 and field.take_dome(bouncy).size() == 1,
		[field.count, field.velocity_of(back_one), field.damage_of(back_one), bounced_struck])
	check("  and lets one already going out go", field.velocity_of(1 - back_one).x > 0.0 and field.damage_of(1 - back_one) == 7)
	field.drop_dome(bouncy)
	field.clear()

	# ---- THE DOME READS ITS FIELD -------------------------------------------
	var at2 := base + Vector2(0, 4000)
	var d2: Node2D = FireDome.spawn(arena, at2, 10, false, false, null)
	d2.set_physics_process(false)
	d2.call("_let_go_of_the_bullets")
	field.bounds = Rect2(at2 - Vector2(1000, 1000), Vector2(2000, 2000))
	d2.set("_field", field)
	d2.set("_slot", field.add_dome(at2, outline.x, outline.y, outline.z, false))
	for k in 5:
		field.spawn(at2 + Vector2(-200, -10 + k * 4), 0.0, 400.0, Color.RED, false, 0.0, 0.0, 14.0, 7, 0)
	for i in 20:
		field.step(0.05, at2 + Vector2(0, 600), 8.0, 0.0, false)
	d2.call("advance", 0.01, [])
	check("each bullet it burns heats it HEAT_PER_BULLET, and sparks where it burnt",
		int(d2.get("bullets_burnt")) == 5 and is_equal_approx(float(d2.get("heat")), 5 * FireDome.HEAT_PER_BULLET)
		and (d2.get("_sparks") as Array).size() == 5, [d2.get("bullets_burnt"), d2.get("heat")])
	var holder: Node = get_tree().get_first_node_in_group(&"projectiles")
	var made_holder: bool = holder == null
	if made_holder:
		holder = Node2D.new()
		arena.add_child(holder)
		holder.add_to_group(&"projectiles")
	var arrow := Node2D.new()
	arrow.set_meta(HitSource.HIT_META, 1)
	holder.add_child(arrow)
	arrow.global_position = at2 + Vector2(10, -10)
	var far_arrow := Node2D.new()
	far_arrow.set_meta(HitSource.HIT_META, 1)
	holder.add_child(far_arrow)
	far_arrow.global_position = at2 + Vector2(300, 0)
	var own_shot := Node2D.new()
	holder.add_child(own_shot)
	own_shot.global_position = at2 + Vector2(-10, -10)
	d2.call("advance", FireDome.SHOTS_EVERY + 0.01, [])
	check("  a monster's own shot inside it (an arrow, a fire orb) burns up too; one outside, and a player's, do not",
		arrow.is_queued_for_deletion() and not far_arrow.is_queued_for_deletion() and not own_shot.is_queued_for_deletion()
		and int(d2.get("bullets_burnt")) == 6)
	for n in [arrow, far_arrow, own_shot]:
		if is_instance_valid(n):
			n.queue_free()
	if made_holder:
		holder.queue_free()
	d2.call("burst", [])
	check("  and bursting, it lets go of the field's bullets", int(field.get("_domes")) == 0 and int(d2.get("_slot")) == -1)

	# ---- SOMEBODY ELSE'S ----------------------------------------------------
	var at3 := base + Vector2(0, 6000)
	var seen_dummy: CharacterBody2D = _kit_dummy(arena, at3 + Vector2(0, -10))
	for i in 4:
		await get_tree().physics_frame
	var was_shown: Variant = Settings.get_value("others_attacks")
	Settings.set_value("others_attacks", true)
	var picture := Node2D.new()
	arena.add_child(picture)
	picture.global_position = at3
	var pics: Array = RemoteAttacks.fire(picture, ["dome", 0, at3.x, at3.y, at3.x, at3.y, 0, RemoteAttacks.FLAG_INFERNO])
	var pic: Node2D = pics[0] as Node2D if not pics.is_empty() else null
	check("another player's dome is \"dome\": drawn where they planted it - the Inferno by its flag - hurting nothing",
		RemoteAttacks.KINDS.has("dome") and pic != null and bool(pic.get("cosmetic")) and bool(pic.get("inferno"))
		and pic.global_position.is_equal_approx(at3) and is_equal_approx(float(pic.get("radius")), FireDome.RADIUS * FireDome.INFERNO_SIZE))
	if pic != null:
		pic.set_physics_process(false)
		pic.call("advance", 0.0, [seen_dummy])
		pic.call("advance", float(pic.get("lasts")) + 0.01, [seen_dummy])
	check("  its edge and its burst touch the monsters this game runs and hurt none of them",
		pic != null and (seen_dummy.get("taken") as Array).is_empty() and int(pic.get("touches")) >= 1)
	Settings.set_value("others_attacks", was_shown)

	# ---- WITH DYNAMITE IN HAND ----------------------------------------------
	tank.set("equipped", {"weapon": "dynamite"})
	tank.set("dome_inferno_chance", 0.0)
	tank.set("dome_sticks_chance", 1.0)
	tank.set("dome_cooldown_left", 0.0)
	var stuck: Dictionary = tank.call("plant_dome")
	var sticks: Array = stuck.get("sticks", []) as Array
	var stuck_dome: Node2D = stuck.get("dome") as Node2D
	var on_ring: bool = sticks.size() == Tank.DOME_STICKS
	var spots: Array = Tank.dome_stick_spots(base + feet, outline)
	for p in spots:
		var from_middle: Vector2 = (p as Vector2) - (base + feet)
		on_ring = on_ring and absf(pow(from_middle.x / outline.x, 2) + pow(from_middle.y / outline.z, 2) - 1.0) < 0.001
	var timed: bool = true
	for s in sticks:
		timed = timed and is_equal_approx(float((s as Dynamite).delay), FireDome.SECONDS - Dynamite.FLIGHT_SECONDS - Dynamite.FUSE_SECONDS)
	check("Dynamite in hand, the 10%: six sticks round its floor ring, lit to go off with its burst",
		str(stuck.get("kind")) == "sticks" and on_ring and timed and stuck_dome != null and not bool(stuck_dome.get("inferno")),
		[stuck.get("kind"), sticks.size(), timed])
	for s in sticks:
		(s as Node).queue_free()
	if stuck_dome != null:
		stuck_dome.queue_free()
	tank.set("dome_inferno_chance", 1.0)
	tank.set("dome_cooldown_left", 0.0)
	var hell: Dictionary = tank.call("plant_dome")
	var inferno: Node2D = hell.get("dome") as Node2D
	check("  the 1%: THE INFERNO - twice as big, twice as long, at full heat from the start, no sticks",
		str(hell.get("kind")) == "inferno" and inferno != null and bool(inferno.get("inferno"))
		and is_equal_approx(float(inferno.get("radius")), FireDome.RADIUS * FireDome.INFERNO_SIZE)
		and is_equal_approx(float(inferno.get("lasts")), FireDome.SECONDS * FireDome.INFERNO_SIZE)
		and is_equal_approx(float(inferno.get("heat")), 1.0) and (hell.get("sticks") as Array).is_empty())
	if inferno != null:
		inferno.set_physics_process(false)
		inferno.set("absorbed", 1000000)
		var plain: int = roundi(float(inferno.get("damage")) * FireDome.BURST_TICKS * FireDome.BURST_MOST)
		var capped: int = int(inferno.call("burst_damage"))
		inferno.set("absorbed", 7)
		check("  what the bullets it threw back would have hit for goes into its burst - at most as much again",
			capped == plain + roundi(plain * FireDome.ABSORB_MOST) and int(inferno.call("burst_damage")) == plain + 7,
			[capped, plain])
		inferno.queue_free()

	tank.queue_free()
	arena.queue_free()
	for n in get_tree().current_scene.get_children().slice(scene_had):
		n.queue_free()
	for mark in get_tree().get_nodes_in_group("blastmarks"):
		mark.queue_free()
	await get_tree().process_frame
	print("  the tank's fire dome: done")


const _FAKE_LAVA := "extends Node2D\nvar lava: float = 1.0\nvar _room := Rect2(0, 0, 1600, 1400)\nvar dry_rect := Rect2(500, 400, 600, 600)\nvar pocket := Rect2()\n\n\nfunc dry() -> Rect2:\n\treturn dry_rect\n\n\nfunc in_lava(at: Vector2) -> bool:\n\treturn _room.has_point(at) and not dry_rect.has_point(at) and not pocket.has_point(at)\n"


# SLIMES MEET, THE LAVA, THE BIG ONES ARE HEAVY (0.183.0). The owner: "slimes
# need to merge faster", "i find that alot of them hop around and are unable to
# merge", "large slimes were wondering around", and "we might want to push
# enemies with the lava also".
func _test_slimes_meet_and_the_lava() -> void:
	section("SLIMES MEET, THE LAVA, THE BIG ONES ARE HEAVY (0.183.0): slimes merge sooner and from a square apart; the Fire boss's lava carries them out; a big one is not shoved about")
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
	check("a newborn may merge after 1 s (it was 6), and again half a second after a merge (it was 1.5)",
		is_equal_approx(SwarmScript.MERGE_FIRST, 1.0) and is_equal_approx(SwarmScript.MERGE_REST, 0.5))
	# ---- SLIMES MEET ----
	swarm.call("clear")
	swarm.call("spawn", 2, Vector2(-9999, -9999))
	_put_slimes(swarm, [0], Vector2(390, 400))
	_put_slimes(swarm, [1], Vector2(410, 404))
	swarm.set("_clock", float(swarm.get("_clock")) + SwarmScript.MERGE_FIRST + 1.0)
	swarm.call("_step", Vector2(1500, 1300), true)
	check("two rested slimes 20 px apart - each alone in its cell, but in one MEET_CELL square - merge",
		int(swarm.get("alive")) == 1 and maxi((swarm.get("held") as PackedInt32Array)[0], (swarm.get("held") as PackedInt32Array)[1]) == 2,
		[swarm.get("alive"), swarm.get("held")])
	swarm.call("clear")
	swarm.call("spawn", 2, Vector2(-9999, -9999))
	_put_slimes(swarm, [0], Vector2(380, 400))
	_put_slimes(swarm, [1], Vector2(420, 400))
	swarm.set("_clock", float(swarm.get("_clock")) + SwarmScript.MERGE_FIRST + 1.0)
	swarm.call("_step", Vector2(1500, 1300), true)
	check("  two 40 px apart, in two squares, do not", int(swarm.get("alive")) == 2, swarm.get("alive"))
	# ---- THE LAVA ----
	var fire_script := GDScript.new()
	fire_script.source_code = _FAKE_LAVA
	fire_script.reload()
	var fire: Node2D = fire_script.new()
	fire.add_to_group(SwarmScript.LAVA_GROUP)
	world.add_child(fire)
	swarm.call("clear")
	swarm.call("spawn", 2, Vector2(-9999, -9999))
	_put_slimes(swarm, [0], Vector2(200, 700))
	_put_slimes(swarm, [1], Vector2(800, 700))
	swarm.call("_step", Vector2(800, 700), true)
	var carried: Vector2 = Vector2((swarm.get("px") as PackedFloat32Array)[0], (swarm.get("py") as PackedFloat32Array)[0])
	var stayed: Vector2 = Vector2((swarm.get("px") as PackedFloat32Array)[1], (swarm.get("py") as PackedFloat32Array)[1])
	check("the Fire boss's lava carries a slime it reaches to the dry ground's edge, packed just inside - never left in the lava",
		carried.x >= 500.0 and carried.x <= 500.0 + 1.0 + SwarmScript.LAVA_PACK + 0.5 and absf(carried.y - 700.0) < 6.0,
		carried)
	check("  one on the dry ground is left be", stayed.distance_to(Vector2(800, 700)) < 6.0, stayed)
	fire.set("pocket", Rect2(100, 600, 200, 200))
	_put_slimes(swarm, [0], Vector2(200, 700))
	swarm.call("_step", Vector2(800, 700), true)
	var held_back: float = (swarm.get("px") as PackedFloat32Array)[0]
	check("  where the Earth boss's box holds the lava back (its in_lava()), a slime walks on", held_back < 230.0, held_back)
	fire.set("pocket", Rect2())
	var slots: PackedInt32Array = swarm.call("take_slots", 1)
	swarm.call("_place", slots[0], Vector2(50, 900), 0.5, 1, 10.0, 0)
	var born: Vector2 = Vector2((swarm.get("px") as PackedFloat32Array)[slots[0]], (swarm.get("py") as PackedFloat32Array)[slots[0]])
	check("  a slime born in the lava comes up on the dry ground's edge",
		born.x >= 500.0 and born.x <= 500.0 + 1.0 + SwarmScript.LAVA_PACK + 0.5 and absf(born.y - 900.0) < 1.0, born)
	fire.set("lava", 0.0)
	_put_slimes(swarm, [0], Vector2(200, 700))
	swarm.call("_step", Vector2(800, 700), true)
	check("  and no lava risen, nothing is carried", (swarm.get("px") as PackedFloat32Array)[0] < 230.0,
		(swarm.get("px") as PackedFloat32Array)[0])
	fire.queue_free()
	# ---- THE BIG ONES ARE HEAVY ----
	var plain: float = await _crowd_shove(1)
	var heavy: float = await _crowd_shove(5000)
	check("a big one in a crowd is shoved a size's share as far as a small one (the owner: \"large slimes were wondering around\")",
		plain > 0.5 and heavy < plain / 10.0, [plain, heavy])
	world.queue_free()
	await get_tree().process_frame
	print("  slimes meet, the lava, the big ones are heavy: done")


func _crowd_shove(inside: int) -> float:
	"""(_test_slimes_meet_and_the_lava().) Slot 0 holding `inside`, with five
	newborns on top of it (none may merge yet), nobody to chase: how far the
	crowd moved it in one step."""
	const SwarmScript := preload("res://src/world/endless/swarm.gd")
	var holder := Node2D.new()
	add_child(holder)
	var swarm: Node2D = SwarmScript.new()
	swarm.set("arena", Rect2(0, 0, 1600, 1400))
	holder.add_child(swarm)
	await get_tree().process_frame
	swarm.set_process(false)
	swarm.set_physics_process(false)
	swarm.set("max_hp", 10.0)
	swarm.set("speed", 40.0)
	swarm.set("merging", true)
	swarm.call("spawn", 6, Vector2(-9999, -9999))
	_make_big(swarm, 0, inside, 10.0)
	_put_slimes(swarm, [0], Vector2(800, 700))
	for k in range(1, 6):
		_put_slimes(swarm, [k], Vector2(802.0 + float(k), 701.0 + float(k % 2)))
	swarm.call("_step", Vector2(800, 700), false)
	var moved: float = Vector2((swarm.get("px") as PackedFloat32Array)[0], (swarm.get("py") as PackedFloat32Array)[0]).distance_to(Vector2(800, 700))
	holder.queue_free()
	await get_tree().process_frame
	return moved


func _test_marbled_slimes() -> void:
	section("MARBLED SLIMES (0.184.0): a merged slime keeps how many of each land are inside it, sheds them by share, and tells the shader its four biggest")
	const SwarmScript := preload("res://src/world/endless/swarm.gd")
	const E := Element.Type
	var world := Node2D.new()
	add_child(world)
	var swarm: Node2D = SwarmScript.new()
	swarm.set("arena", Rect2(0, 0, 1600, 1400))
	world.add_child(swarm)
	await get_tree().process_frame
	swarm.set_process(false)
	swarm.set_physics_process(false)
	swarm.set("max_hp", 10.0)
	swarm.set("merging", true)
	swarm.call("spawn", 5, Vector2(-9999, -9999))
	_land_slimes(swarm, [[0, E.FIRE, 40], [1, E.WATER, 41], [2, E.ICE, 19], [3, E.WATER, 5], [4, E.WATER, 6]])
	swarm.call("merge_slimes", 0, 1)
	var mixed: PackedByteArray = swarm.get("mixed")
	check("fire 40 and water 41 merge into one marbled slime holding both",
		mixed[1] == 1 and (swarm.call("mix_of", 1) as Dictionary) == {E.FIRE: 40, E.WATER: 41},
		[mixed[1], swarm.call("mix_of", 1)])
	check("  the shader is told fire then water, half each (sixteenths)",
		_told(swarm, 1) == [[E.FIRE, 0, 8], [E.WATER, 8, 16]], _told(swarm, 1))
	swarm.call("merge_slimes", 3, 4)
	mixed = swarm.get("mixed")
	check("two of one land stay one land: nothing marbled, the hue as before",
		mixed[4] == 0 and (swarm.get("_mix_b") as PackedFloat32Array)[4] == 0.0
		and (swarm.call("mix_of", 4) as Dictionary) == {E.WATER: 11}, [mixed[4], swarm.call("mix_of", 4)])
	swarm.call("merge_slimes", 1, 2)
	check("a third land merging in is added: ice 19, fire 40, water 41",
		(swarm.call("mix_of", 1) as Dictionary) == {E.FIRE: 40, E.WATER: 41, E.ICE: 19}
		and _told(swarm, 1) == [[E.ICE, 0, 3], [E.FIRE, 3, 9], [E.WATER, 9, 16]],
		[swarm.call("mix_of", 1), _told(swarm, 1)])
	# ---- what the shader is told, over many mixes ----
	var rng := RandomNumberGenerator.new()
	rng.seed = 184
	var bad: Array = []
	for n in 400:
		var counts := PackedInt32Array()
		for k in SwarmScript.LANDS.size():
			counts.append(rng.randi_range(0, 3) * rng.randi_range(0, 900) if rng.randf() < 0.7 else 0)
		if n == 0:
			counts = PackedInt32Array([1, 4999, 0, 0, 0, 0, 0])
		var code: Vector2 = SwarmScript.encode_mix(counts)
		var lands: Array = []
		for k in counts.size():
			if counts[k] > 0:
				lands.append([counts[k], k])
		lands.sort_custom(func(p: Array, q: Array) -> bool: return p[0] > q[0] or (p[0] == q[0] and p[1] < q[1]))
		var want: Array = []
		for entry in lands.slice(0, SwarmScript.MIX_SHOWN):
			want.append(SwarmScript.LANDS[entry[1]])
		var told: Array = SwarmScript.decode_mix(code.x, code.y)
		var got: Array = told.map(func(r: Array) -> int: return r[0])
		var whole: bool = code.x == roundf(code.x) and code.y == roundf(code.y) and code.x <= 2048.0 and code.y >= -2048.0
		var even: bool = true
		var from: int = 0
		for r in told:
			even = even and r[1] == from and r[2] > r[1]
			from = r[2]
		if lands.size() < 2:
			if code != Vector2.ZERO:
				bad.append([counts, code])
		elif not whole or from != 16 or not even or got.size() != want.size() or not got.all(func(l: int) -> bool: return want.has(l)):
			bad.append([counts, code, told])
	check("400 mixes: the four biggest lands (ties to the first), every land at least a sixteenth, whole numbers a half float holds", bad.is_empty(), bad.slice(0, 3))
	# ---- shedding ----
	var unit: PackedFloat32Array = swarm.get("unit")
	var hp: PackedFloat32Array = swarm.get("hp")
	unit[1] = 10.0
	hp[1] = 500.0
	swarm.set("unit", unit)
	swarm.set("hp", hp)
	swarm.call("_shed", 1)
	var kept: Dictionary = swarm.call("mix_of", 1)
	var total: int = 0
	for land in kept:
		total += int(kept[land])
	check("shedding half keeps half of each land: fire 20, water 20 or 21, ice 9 or 10, 50 in all",
		total == 50 and int(kept.get(E.FIRE, 0)) == 20 and absi(int(kept.get(E.WATER, 0)) - 20) <= 1
		and absi(int(kept.get(E.ICE, 0)) - 10) <= 1, kept)
	var popped: Array = []
	var st: PackedByteArray = swarm.get("state")
	var elem: PackedByteArray = swarm.get("elem")
	for i in int(swarm.get("_high")):
		if st[i] == 2:
			popped.append(elem[i])
	check("  the slimes it throws off are the lands it lost", popped.size() == SwarmScript.SHED_POPS
		and popped.all(func(l: int) -> bool: return [E.FIRE, E.WATER, E.ICE].has(l)) and popped.has(E.FIRE), popped)
	swarm.call("clear")
	swarm.call("spawn", 3, Vector2(-9999, -9999))
	_land_slimes(swarm, [[0, E.FIRE, 1], [1, E.WATER, 19], [2, E.LIGHT, 1]])
	swarm.call("merge_slimes", 0, 1)
	unit = swarm.get("unit")
	hp = swarm.get("hp")
	unit[1] = 10.0
	hp[1] = 50.0
	swarm.set("unit", unit)
	swarm.set("hp", hp)
	swarm.call("_shed", 1)
	mixed = swarm.get("mixed")
	check("shed down to one land it is plain again, that land's colour",
		mixed[1] == 0 and (swarm.get("elem") as PackedByteArray)[1] == E.WATER
		and is_equal_approx((swarm.get("hue") as PackedFloat32Array)[1], Element.hue_for(E.WATER))
		and (swarm.get("_mix_b") as PackedFloat32Array)[1] == 0.0, [mixed[1], swarm.call("mix_of", 1)])
	# ---- the buffer ----
	swarm.call("clear")
	swarm.call("spawn", 4, Vector2(-9999, -9999))
	_land_slimes(swarm, [[0, E.DARK, 3], [1, E.LIGHT, 3], [2, E.WIND, 1], [3, E.ICE, 1]])
	swarm.call("merge_slimes", 0, 1)
	var marbled: int = 0 if int((swarm.get("state") as PackedByteArray)[0]) == 1 else 1
	_put_slimes(swarm, [marbled], Vector2(100, 400))
	_put_slimes(swarm, [2], Vector2(300, 500))
	_put_slimes(swarm, [3], Vector2(500, 500))
	swarm.call("_write_buffer")
	var one: Array = _drawn_as(swarm, 100.0)
	var plain: Array = _drawn_as(swarm, 300.0)
	check("the buffer: a marbled one's COLOR.b and CUSTOM.w are its two numbers, a plain one's 0 and its hue",
		one == [(swarm.get("_mix_b") as PackedFloat32Array)[marbled], (swarm.get("_mix_w") as PackedFloat32Array)[marbled]]
		and one[0] > 0.0 and plain[0] == 0.0 and is_equal_approx(plain[1], Element.hue_for(E.WIND)), [one, plain])
	_put_slimes(swarm, [marbled], Vector2(700, 900))
	_put_slimes(swarm, [2], Vector2(100, 400))
	swarm.call("_write_buffer")
	var moved: Array = _drawn_as(swarm, 100.0)
	check("  the instance that drew it draws a plain one next: 0 again, not left over", moved[0] == 0.0 and is_equal_approx(moved[1], Element.hue_for(E.WIND)), moved)
	swarm.call("clear")
	swarm.call("spawn", 4, Vector2(-9999, -9999))
	var reborn: bool = false
	st = swarm.get("state")
	for i in int(swarm.get("_high")):
		if st[i] == 1 and (swarm.get("mixed") as PackedByteArray)[i] == 1:
			reborn = true
	check("a slime born where a marbled one died is plain", not reborn, swarm.get("mixed"))
	var mat: ShaderMaterial = swarm.get("_material")
	check("the shader holds each land's hue in LANDS' order",
		mat != null and mat.get_shader_parameter("land_hues") == SwarmScript.land_hues()
		and is_equal_approx(SwarmScript.land_hues()[SwarmScript.LANDS.find(E.FIRE)], Element.hue_for(E.FIRE)),
		mat.get_shader_parameter("land_hues") if mat != null else null)
	var touch_src: String = FileAccess.get_file_as_string("res://src/world/endless/swarm.gd")
	check("only the look: the touch is still the stage's land", touch_src.contains("player.call(\"take_damage\", hit, element)"))
	world.queue_free()
	await get_tree().process_frame
	print("  marbled slimes: done")


func _land_slimes(swarm: Node2D, rows: Array) -> void:
	"""(_test_marbled_slimes().) Each [slot, land, inside]: that land, that
	many inside, one health each."""
	var elem: PackedByteArray = swarm.get("elem")
	var hue: PackedFloat32Array = swarm.get("hue")
	for row in rows:
		elem[int(row[0])] = int(row[1])
		hue[int(row[0])] = Element.hue_for(int(row[1]))
	swarm.set("elem", elem)
	swarm.set("hue", hue)
	for row in rows:
		_make_big(swarm, int(row[0]), int(row[2]), 1.0)


func _told(swarm: Node2D, i: int) -> Array:
	"""(_test_marbled_slimes().) What slime `i`'s two numbers tell the shader."""
	return (load("res://src/world/endless/swarm.gd") as GDScript).decode_mix(
		(swarm.get("_mix_b") as PackedFloat32Array)[i], (swarm.get("_mix_w") as PackedFloat32Array)[i])


func _drawn_as(swarm: Node2D, x: float) -> Array:
	"""(_test_marbled_slimes().) [COLOR.b, CUSTOM.w] of the instance written
	at `x`, from the swarm's buffer."""
	var buf: PackedFloat32Array = swarm.get("_buffer")
	for k in int(swarm.get("drawn")):
		if is_equal_approx(buf[k * 16 + 3], x):
			return [buf[k * 16 + 10], buf[k * 16 + 15]]
	return []


func _test_the_world_signs() -> void:
	section("THE WORLD'S SIGNS (0.186.0): the server's signs drawn in each area, and the owner's pen - place, change, move, copy, take away")
	const SignBoardScript := preload("res://src/world/signboard.gd")
	const SignEditorScript := preload("res://src/ui/owner/signeditor.gd")
	const WorldTabScript := preload("res://src/ui/owner/worldtab.gd")
	var was_owner: bool = Api.is_owner
	var asked: Array = []
	var answers: Array = []
	var area := Node2D.new()
	add_child(area)
	var board: Node2D = SignBoardScript.new()
	board.set("area_id", "elusion")
	answers.append({"ok": true, "status": 200, "data": {"area": "elusion", "v": 4, "signs": [
		{"id": 1, "x": 100.0, "y": 200.0, "text": "First\nsign\nof\nfour"},
		{"id": 2, "x": 300.0, "y": 40.0, "text": "Second"}]}})
	board.set("fetch", _sign_fetch.bind(asked, answers))
	area.add_child(board)
	await get_tree().process_frame
	await get_tree().process_frame
	var drawn: Dictionary = board.get("signs")
	var first: Node2D = drawn.get(1) as Node2D
	check("on arrival the board asks for its area's signs", asked == ["/api/world/signs?area=elusion"], asked)
	check("  and draws each with the sign scene: its spot, its words, its id",
		drawn.size() == 2 and first != null and first.global_position == Vector2(100, 200)
		and str(first.get("message")) == "First\nsign\nof\nfour" and (first.get_node("signpanel/label") as Label).text == "First\nsign\nof\nfour"
		and int(first.get_meta(SignBoardScript.SIGN_META)) == 1 and int(board.get("version")) == 4,
		[drawn.keys(), first.global_position if first != null else null])
	await get_tree().process_frame
	var box_of_four: Control = first.get_node("signpanel") as Control if first != null else null
	var bare_sign: Node = (load("res://scene/interactables/sign.tscn") as PackedScene).instantiate()
	var scene_bottom: float = (bare_sign.get_node("signpanel") as Control).offset_bottom
	bare_sign.free()
	check("  four lines grow its box UP from where the scene's box ends, so they never cover the post",
		box_of_four != null and box_of_four.size.y > 40.0
		and absf(box_of_four.position.y + box_of_four.size.y - scene_bottom) < 1.0,
		[box_of_four.position, box_of_four.size, scene_bottom] if box_of_four != null else null)
	board.call("heard_version", 4)
	await get_tree().process_frame
	check("the poll's version, unchanged: nothing asked", asked.size() == 1, asked)
	answers.append({"ok": true, "status": 200, "data": {"area": "elusion", "v": 5, "signs": [
		{"id": 1, "x": 120.0, "y": 210.0, "text": "New words"},
		{"id": 3, "x": 5.0, "y": 6.0, "text": "Third"}]}})
	board.call("heard_version", 5)
	await get_tree().process_frame
	await get_tree().process_frame
	drawn = board.get("signs")
	check("a new version: asked again, and matched by id - the first moved with new words, the second gone, a third",
		asked.size() == 2 and drawn.keys() == [1, 3] and drawn.get(1) == first and first.global_position == Vector2(120, 210)
		and str(first.get("message")) == "New words" and str((drawn.get(3) as Node).get("message")) == "Third",
		[asked, drawn.keys()])
	var hud_src: String = _func_body(_code_src("res://src/ui/characterhud.gd"), "func _apply_broadcast(")
	check("the HUD's poll hands the signs' version to the board, unless the server left it out",
		hud_src.contains("if not missing.has(\"signs\"):") and hud_src.contains("_read_signs(data.get(\"signs\"))")
		and _func_body(_code_src("res://src/ui/characterhud.gd"), "func _read_signs(").contains("heard_version"))
	check("every area gets a board (AreaRegistry)",
		_func_body(_code_src("res://src/systems/arearegistry.gd"), "func _on_scene_changed(").contains("SignBoard.add_to(scene)"))
	# ---- the pen ----
	Api.is_owner = false
	board.call("edit", first)
	check("a player at a sign: no pen", board.get("editor") == null)
	Api.is_owner = true
	var sent: Array = []
	var replies: Array = []
	board.call("edit", first)
	var pen: Control = board.get("editor") as Control
	check("the owner at a sign: the pen opens with its words", pen != null and pen.visible
		and (pen.get("words_box") as TextEdit).text == "New words" and int(pen.get("sign_id")) == 1)
	pen.set("send", _sign_send.bind(sent, replies))
	var me := Node2D.new()
	me.add_to_group(&"player")
	area.add_child(me)
	me.global_position = Vector2(321, 654)
	var box: TextEdit = pen.get("words_box") as TextEdit
	for refused in [["", "some words"], ["a".repeat(201), "200 letters"], ["1\n2\n3\n4\n5\n6", "5 lines"],
			["a dot ●", "cannot draw"]]:
		box.text = refused[0]
		await pen.call("_save")
		check("  refused before sending: %s" % refused[1], sent.is_empty()
			and (pen.get("status_label") as Label).text.contains(refused[1]), (pen.get("status_label") as Label).text)
	box.text = "  Changed\nwords  "
	replies.append({"ok": true, "status": 200, "data": {"sign": {"id": 1}, "v": 6}})
	answers.append({"ok": true, "status": 200, "data": {"v": 6, "signs": []}})
	await pen.call("_save")
	check("Save: new words for this sign", sent.size() == 1 and sent[0] == ["PUT", "/api/world/signs/1", {"text": "Changed\nwords"}], sent)
	await get_tree().process_frame
	check("  and the board asks for the area's signs again", asked.size() == 3, asked)
	replies.append({"ok": true, "status": 200, "data": {"v": 7}})
	await pen.call("_move_here")
	check("Move here: this sign to where the owner stands", sent.size() == 2
		and sent[1] == ["PUT", "/api/world/signs/1", {"x": 321.0, "y": 654.0}], sent)
	replies.append({"ok": true, "status": 200, "data": {"v": 8}})
	await pen.call("_copy")
	check("Copy: a new sign with these words where the owner stands", sent.size() == 3
		and sent[2] == ["POST", "/api/world/signs", {"area": "elusion", "x": 321.0, "y": 654.0, "text": "Changed\nwords"}], sent)
	await pen.call("_delete")
	check("Delete asks first: Sure?, and nothing sent", sent.size() == 3
		and (pen.get("delete_button") as Button).text == "Sure?")
	replies.append({"ok": false, "status": 404, "data": {"message": "No such sign."}})
	await pen.call("_delete")
	check("  the second press takes it away; a refusal is said in the server's words, the pen stays",
		sent.size() == 4 and sent[3] == ["POST", "/api/world/signs/1/remove", {}]
		and (pen.get("status_label") as Label).text == "No such sign." and pen.visible, sent)
	await pen.call("_delete")
	replies.append({"ok": true, "status": 200, "data": {"removed": 1, "v": 9}})
	await pen.call("_delete")
	check("  and once it is taken away the pen shuts", sent.size() == 5 and not pen.visible, sent.size())
	var esc := InputEventAction.new()
	esc.action = &"ui_cancel"
	esc.pressed = true
	board.call("start_new", Vector2(50, 60))
	check("a new sign: the pen opens empty, without Move here, Copy or Delete",
		pen.visible and box.text == "" and not (pen.get("move_button") as Button).visible
		and not (pen.get("delete_button") as Button).visible)
	box.text = "Hello"
	replies.append({"ok": true, "status": 200, "data": {"sign": {"id": 12, "x": 50.0, "y": 60.0, "text": "Hello"}, "v": 10}})
	await pen.call("_save")
	check("  Save places it where the owner stood when it opened, and the pen is now that sign's",
		sent.size() == 6 and sent[5] == ["POST", "/api/world/signs", {"area": "elusion", "x": 50.0, "y": 60.0, "text": "Hello"}]
		and int(pen.get("sign_id")) == 12 and (pen.get("delete_button") as Button).visible, sent)
	pen.call("_input", esc)
	check("Escape shuts the pen", not pen.visible)
	# THE PEN, DRESSED (0.186.1): the owner, "upgrade the ui for me".
	pen.call("open_sign", 1, "")
	box.text = "Hello\nthere"
	pen.call("_count")
	var shown_words: String = (pen.get("preview_label") as Label).text
	var calm: Color = (pen.get("count_label") as Label).get_theme_color("font_color")
	box.text = "a".repeat(185)
	pen.call("_count")
	var near: Color = (pen.get("count_label") as Label).get_theme_color("font_color")
	check("the pen, dressed: its name in the header, what players see as it is typed, the count amber near a limit",
		(pen.get("title") as Label).text == "Sign 1" and shown_words == "Hello\nthere"
		and calm == pen.SAY_NOTE and near == pen.AMBER, [(pen.get("title") as Label).text, shown_words])
	check("  held by the screen's right edge, so it never runs off it",
		is_equal_approx(pen.anchor_left, 1.0) and is_equal_approx(pen.offset_right, -pen.EDGE)
		and pen.grow_horizontal == Control.GROW_DIRECTION_BEGIN)
	box.text = "Ctrl Enter"
	replies.append({"ok": true, "status": 200, "data": {"v": 11}})
	var ctrl_enter := InputEventKey.new()
	ctrl_enter.keycode = KEY_ENTER
	ctrl_enter.ctrl_pressed = true
	ctrl_enter.pressed = true
	pen.call("_input", ctrl_enter)
	await get_tree().process_frame
	check("  Ctrl+Enter saves", sent.size() == 7 and sent[6] == ["PUT", "/api/world/signs/1", {"text": "Ctrl Enter"}], sent.back())
	(pen.get("close_button") as Button).pressed.emit()
	check("  and the × closes it", not pen.visible)
	# ---- the World tab ----
	var tab: VBoxContainer = WorldTabScript.new()
	area.add_child(tab)
	var place: Button = tab.find_child("placesign", true, false) as Button
	check("the GM panel's World tab has New sign", place != null and place.text == "New sign")
	tab.call("place_sign")
	check("  which opens the pen for a new sign where the owner stands",
		pen.visible and int(pen.get("sign_id")) == 0 and pen.get("new_at") == Vector2(321, 654))
	pen.call("close")
	var sign_src: String = _func_body(_code_src("res://src/world/sign.gd"), "func _process(")
	check("a sign of the board's opens the pen for the owner at the interact key, not while typing",
		sign_src.contains("has_meta(&\"sign_id\")") and sign_src.contains("Api.is_owner")
		and sign_src.contains("is_action_just_pressed(\"interact\")") and sign_src.contains("_typing()")
		and sign_src.contains("call(&\"edit\", self)"))
	Api.is_owner = was_owner
	area.queue_free()
	await get_tree().process_frame
	print("  the world's signs: done")


func _sign_fetch(path: String, asked: Array, answers: Array) -> Dictionary:
	"""(_test_the_world_signs().) The board's seam: the path noted, the next
	answer handed back."""
	asked.append(path)
	return answers.pop_front() if not answers.is_empty() else {"ok": false, "status": 0}


func _sign_send(method: String, path: String, body: Dictionary, sent: Array, replies: Array) -> Dictionary:
	"""(_test_the_world_signs().) The pen's seam."""
	sent.append([method, path, body])
	return replies.pop_front() if not replies.is_empty() else {"ok": false, "status": 0}


func _test_down_in_the_forge_and_the_domes_heat() -> void:
	section("DOWN IN A FORGE PARTY, AND THE DOME'S HEAT (0.186.0): a fallen player's blows land nowhere and look see-through everywhere; a dome is as hot on every screen")
	const FireDome := preload("res://src/projectiles/firedome.gd")
	const ForgeRun := preload("res://src/world/forge/forgerun.gd")
	const Remote := preload("res://src/characters/remoteplayer.gd")
	var arena := Node2D.new()
	add_child(arena)
	var base := Vector2(-151000.0, 83000.0)

	# ---- THE TANK'S RING ----------------------------------------------------
	var tank: Node2D = (load("res://scene/characters/tank.tscn") as PackedScene).instantiate()
	arena.add_child(tank)
	tank.set_physics_process(false)
	tank.global_position = base
	tank.set("max_mana", 1000)
	tank.set("mana", 1000)
	tank.call("_activate_aura")
	tank.call("_tick_aura", 0.1)
	var lit_standing: bool = bool(tank.get("aura_active"))
	tank.set("down_in_run", true)
	tank.call("_tick_aura", 0.1)
	check("the owner: \"when player is dead his hits still land\" - a tank's ring lit when he falls goes out (the key that puts it out is the one a fall takes away)",
		lit_standing and not bool(tank.get("aura_active")) and not (tank.get_node(^"firering") as CanvasItem).visible)

	# ---- HIS DOME -----------------------------------------------------------
	var dummy: CharacterBody2D = _kit_dummy(arena, base + Vector2(0, 3000))
	for i in 4:
		await get_tree().physics_frame
	var his: Node2D = FireDome.spawn(arena, base + Vector2(0, 3010), 10, false, false, tank)
	his.set_physics_process(false)
	his.call("advance", FireDome.EDGE_EVERY + 0.01, [dummy])
	his.call("advance", float(his.get("lasts")) + 0.01, [dummy])
	check("  a dome he planted standing burns and bursts on, and hurts nothing once he is down",
		(dummy.get("taken") as Array).is_empty() and int(his.get("touches")) >= 1 and int(his.get("burst_hits")) == 0,
		dummy.get("taken"))
	tank.set("down_in_run", false)
	var standing_dome: Node2D = FireDome.spawn(arena, base + Vector2(0, 3010), 10, false, false, tank)
	standing_dome.set_physics_process(false)
	standing_dome.call("advance", FireDome.EDGE_EVERY + 0.01, [dummy])
	check("  and on his feet, the same dome burns it (the check is real)", not (dummy.get("taken") as Array).is_empty())
	standing_dome.queue_free()

	# ---- THE WARRIOR'S BARRIER AND A HEALER'S AURA --------------------------
	var warrior: Node2D = (load("res://scene/characters/warrior.tscn") as PackedScene).instantiate()
	arena.add_child(warrior)
	warrior.set_physics_process(false)
	warrior.global_position = base + Vector2(400, 0)
	warrior.set("max_mana", 1000)
	warrior.set("mana", 1000)
	warrior.call("raise_barrier")
	var raised: bool = bool(warrior.call("barrier_is_up"))
	warrior.set("down_in_run", true)
	warrior.call("_barrier_click", 0.1)
	check("a warrior's axe barrier comes down when he falls, as in dying", raised and not bool(warrior.call("barrier_is_up")))
	var healer: Node2D = (load("res://scene/characters/healer.tscn") as PackedScene).instantiate()
	arena.add_child(healer)
	healer.set_physics_process(false)
	healer.global_position = base + Vector2(800, 0)
	healer.set("max_mana", 1000)
	healer.set("mana", 1000)
	healer.set("down_in_run", true)
	var none: Variant = healer.call("_aura_click", 0.1, true, base + Vector2(820, 0))
	healer.call("_aura_click", 0.1, false, base + Vector2(820, 0))
	check("a healer down drops no aura on a right-click, and spends nothing", none == null and int(healer.get("mana")) == 1000)
	healer.set("down_in_run", false)
	var dropped: Variant = healer.call("_aura_click", 0.1, true, base + Vector2(820, 0))
	check("  and standing, the same click drops one (the check is real)", dropped != null)

	# ---- A PET --------------------------------------------------------------
	var pet: Node2D = (load("res://scene/pets/petfiresprite.tscn") as PackedScene).instantiate()
	pet.set("owner_player", warrior)
	arena.add_child(pet)
	pet.set("player", warrior)
	pet.set_physics_process(false)
	pet.global_position = base + Vector2(400, 40)
	var near_pet: CharacterBody2D = _kit_dummy(arena, base + Vector2(430, 60))
	for i in 3:
		await get_tree().physics_frame
	pet.call("_physics_process", 0.016)
	var held_fire: bool = pet.get("_current_target") == null
	warrior.set("down_in_run", false)
	pet.call("_physics_process", 0.016)
	check("a pet whose owner is down follows and fights nothing; standing, it picks the monster beside it",
		held_fire and pet.get("_current_target") == near_pet, [held_fire, pet.get("_current_target"), near_pet, pet.get("player")])

	# ---- SEE-THROUGH ON EVERY SCREEN ----------------------------------------
	warrior.set("down_in_run", true)
	var said: Dictionary = Presence.state_for(warrior)
	warrior.set("down_in_run", false)
	var said_up: Dictionary = Presence.state_for(warrior)
	check("a game down sends \"down\" among its effects, and stops on its feet",
		(said.get("fx") as Array).has(Presence.DOWN_EFFECT) and not (said_up.get("fx") as Array).has(Presence.DOWN_EFFECT),
		[said.get("fx"), said_up.get("fx")])
	var them: Node2D = Remote.new()
	them.user_id = 611
	arena.add_child(them)
	them.set_identity({"id": 611, "name": "Fallen", "cls": "tank", "lvl": 9, "v": 2})
	them.set_process(false)
	them.call("set_motion", "idledown", [Presence.DOWN_EFFECT], "")
	var faded: float = them.modulate.a
	them.call("set_motion", "idledown", [], "")
	check("  and every other screen draws them see-through, as their own game does (ForgeRun.OUT_ALPHA), and whole again after",
		is_equal_approx(faded, ForgeRun.OUT_ALPHA) and is_equal_approx(Remote.DOWN_ALPHA, ForgeRun.OUT_ALPHA)
		and is_equal_approx(them.modulate.a, 1.0), [faded, them.modulate.a])

	# ---- THE DOME'S HEAT ----------------------------------------------------
	var was_shown: Variant = Settings.get_value("others_attacks")
	Settings.set_value("others_attacks", true)
	var at := base + Vector2(0, 5000)
	them.global_position = at + Vector2(0, 30)
	var pics: Array = RemoteAttacks.fire(them, ["dome", 0, at.x, at.y, at.x, at.y, 0, 0])
	var pic: Node2D = pics[0] as Node2D if not pics.is_empty() else null
	var far_dummy: CharacterBody2D = _kit_dummy(arena, at + Vector2(0, -10))
	for i in 3:
		await get_tree().physics_frame
	if pic != null:
		pic.set_physics_process(false)
		pic.call("advance", FireDome.EDGE_EVERY + 0.01, [far_dummy])
	check("a friend's dome on this screen never heats itself (the owner: \"dome not changing color\" - it heated only from what touched it here)",
		pic != null and int(pic.get("touches")) >= 1 and is_equal_approx(float(pic.get("heat")), 0.0))
	var reached: Array = RemoteAttacks.fire(them, ["heat", 0, them.global_position.x, them.global_position.y, at.x, at.y, 0, 204])
	check("  their game's \"heat\" (the last kind) sets it - 204 of 255 is 0.8 - and its colour with it",
		RemoteAttacks.KINDS[-1] == "heat" and RemoteAttacks.KINDS[-2] == "dome" and reached.size() == 1 and reached[0] == pic
		and is_equal_approx(float(pic.get("heat")), 0.8) and pic.call("heat_colour") != FireDome.HEAT_COLOURS[0],
		[reached, pic.get("heat") if pic != null else null])
	RemoteAttacks.fire(them, ["heat", 0, them.global_position.x, them.global_position.y, at.x, at.y, 0, 51])
	RemoteAttacks.fire(them, ["heat", 0, them.global_position.x, them.global_position.y, at.x + 40.0, at.y, 0, 255])
	check("    an older, cooler word never cools it, and a word for a dome somewhere else is not this one's",
		is_equal_approx(float(pic.get("heat")), 0.8), pic.get("heat"))
	Settings.set_value("others_attacks", was_shown)

	# The tank's own dome tells it.
	Presence.set_process(false)
	Presence.stop()
	Presence._phase = "open"
	Presence.handle_message({"t": "welcome", "id": 7, "v": 2, "books": true, "x": 1})
	Presence.clock_override_ms = 4000
	var mine: Node2D = FireDome.spawn(arena, base + Vector2(0, 7000), 10, false, false, tank)
	mine.set_physics_process(false)
	tank.global_position = base + Vector2(0, 6990)
	mine.set("heat", 0.02)
	mine.call("advance", 0.3, [])
	var quiet: bool = Presence.attacks_queued().is_empty()
	mine.set("heat", 0.5)
	mine.call("advance", 0.3, [])
	var told: Array = Presence.attacks_queued().duplicate(true)
	mine.set("heat", 0.53)
	mine.call("advance", 0.3, [])
	var after_small: int = Presence.attacks_queued().size()
	Presence.clock_override_ms = -1
	Presence.stop()
	Presence._server_relays = false
	Presence._last_state = {}
	Presence.set_process(true)
	check("the tank's own dome tells its heat when it has risen a step: from him to it, 0 to 255 - and a smaller rise says nothing",
		quiet and told.size() == 1 and str(told[0][0]) == "heat"
		and Vector2(float(told[0][2]), float(told[0][3])).is_equal_approx(base + Vector2(0, 6990))
		and Vector2(float(told[0][4]), float(told[0][5])).is_equal_approx(base + Vector2(0, 7000))
		and int(told[0][7]) == roundi(0.5 * 255.0) and after_small == 1, [quiet, told, after_small])
	check("  and a dome's heat is no aim-ring flash on the others' screens",
		_func_body(_code_src("res://src/characters/remoteplayer.gd"), "func _process(").contains("str(due[1][0]) != \"heat\"")
		or _code_src("res://src/characters/remoteplayer.gd").contains("and str(due[1][0]) != \"heat\":"))
	arena.queue_free()
	await get_tree().process_frame
	print("  down in the forge and the dome's heat: done")


func _test_back_to_town_and_the_games_opened() -> void:
	section("BACK TO TOWN, CROWNFALL AND THE TABLE OPEN, THE TESTING GROUND FOR EVERYONE (0.186.0)")
	const Ground := preload("res://src/world/endless/testingground.gd")
	# ---- TOWN ON THE BAR ----------------------------------------------------
	var me_script := GDScript.new()
	me_script.source_code = "extends Node2D\nvar hp: int = 100\nvar is_dying: bool = false\nvar said: Array = []\nfunc show_notice(t: String) -> void:\n\tsaid.append(t)\n"
	me_script.reload()
	var me := Node2D.new()
	me.set_script(me_script)
	me.add_to_group(&"player")
	add_child(me)
	me.global_position = Vector2(-160000, 90000)
	var hud: Node = (load("res://scene/ui/characterhud.tscn") as PackedScene).instantiate()
	var went: Array = []
	var where: Array = ["field"]
	hud.set("area_now", func() -> String: return str(where[0]))
	hud.set("town_travel", func() -> void: went.append(true))
	add_child(hud)
	await get_tree().process_frame
	var town: Button = hud.get_node("%townbutton")
	var row: Array = hud.get_node("%navbuttons").get_children().map(func(c: Node) -> String: return String(c.name))
	hud.call("paint_town_button")
	check("the owner: \"a button on screen to return to town for all players\" - Town on the bar, after Map, and in the phone's menu",
		town != null and row.find("townbutton") == row.find("mapbutton") + 1 and not town.disabled and town.text == "Town"
		and Array(preload("res://src/ui/touchmenu.gd").ITEMS).has("townbutton"), row)
	town.pressed.emit()
	var counting: String = town.text
	hud.call("tick_town", 1.1)
	var later: String = town.text
	hud.call("tick_town", 1.0)
	hud.call("tick_town", 1.0)
	check("  pressed, the player stands still while it counts 3, 2, 1 - and then goes home, the way dying does",
		counting == "Town 3" and later == "Town 2" and went.size() == 1 and town.text == "Town"
		and str((me.get("said") as Array)[0]).contains("stand still"), [counting, later, went])
	town.pressed.emit()
	me.global_position += Vector2(10, 0)
	hud.call("tick_town", 0.5)
	hud.call("tick_town", 3.0)
	var moved_said: String = str((me.get("said") as Array).back())
	town.pressed.emit()
	me.set("hp", 90)
	hud.call("tick_town", 0.5)
	hud.call("tick_town", 3.0)
	var hit_said: String = str((me.get("said") as Array).back())
	me.set("hp", 100)
	town.pressed.emit()
	town.pressed.emit()
	hud.call("tick_town", 3.5)
	check("  a step, a hit, or Town again calls it off - no escape from a fight",
		went.size() == 1 and moved_said.contains("moved") and hit_said.begins_with("Hit") and town.text == "Town",
		[went.size(), moved_said, hit_said])
	where[0] = "elusion"
	hud.call("paint_town_button")
	var in_town: bool = town.disabled
	where[0] = "forge"
	hud.call("paint_town_button")
	var in_run: bool = town.disabled and town.tooltip_text.contains("own way out")
	where[0] = "field"
	me.set("is_dying", true)
	hud.call("paint_town_button")
	var dying: bool = town.disabled
	me.set("is_dying", false)
	hud.call("paint_town_button")
	check("  grey in town, in a run (it has its own way out), and while dying",
		in_town and in_run and dying and not town.disabled)
	hud.queue_free()
	me.queue_free()
	var hud_src: String = _code_src("res://src/ui/characterhud.gd")
	check("  and home is the town's own spawn, as a death's return",
		_func_body(hud_src, "func _go_to_town(").contains("AreaRegistry.go_to(TOWN_AREA)")
		and _func_body(hud_src, "func _go_to_town(").contains("GameState.next_spawn_id = \"\""))

	# ---- THE GAMES OPEN -----------------------------------------------------
	var was_owner: bool = Api.is_owner
	Api.is_owner = false
	var card: Node = (load("res://src/ui/minigames/minigamescard.gd") as GDScript).new()
	add_child(card)
	card.set("in_party", func() -> bool: return false)
	card.set("area_now", func() -> String: return "elusion")
	card.call("paint")
	var tags: Array = []
	for tag in card.find_children("tag", "Label", true, false):
		if (tag as Label).is_visible_in_tree():
			tags.append((tag as Label).text)
	var solo_tags: Array = (card.get("testing_box") as Node).find_children("tag", "Label", true, false).map(
		func(l: Label) -> String: return l.text)
	check("a player's card: Crownfall, the Beholder's Table and the Testing Ground - none marked TESTING, the Testing Ground SOLO",
		(card.get("crown_box") as Control).visible and (card.get("pinball_box") as Control).visible
		and (card.get("testing_box") as Control).visible and not tags.has("TESTING") and solo_tags == ["SOLO"]
		and not (card.get("testing_go") as Button).disabled, [tags, solo_tags])
	card.queue_free()

	# ---- THE TESTING GROUND, A PLAYER'S -------------------------------------
	# The owner's switches the readout on: put back after.
	var was_shown: bool = PerfOverlay.is_shown()
	PerfOverlay.set_shown(false)
	var players: Node = Ground.new()
	players.set("owner_tools", false)
	players.set_process(false)
	add_child(players)
	var sizes: Array = (players.get("_horde_buttons") as Array).map(func(b: Button) -> String: return String(b.name))
	players.call("set_horde", 10000)
	check("a player's Testing Ground: the horde to 3,000 (10,000 can stop a phone), no Find the limit, no work readout",
		sizes == ["horde0", "horde1000", "horde3000"] and int(players.get("horde")) == 3000 and players.get("sweep") == null
		and not (players.get("_work_label") as Control).visible and not (players.get("_work_bar") as Control).visible,
		[sizes, players.get("horde")])
	players.call("toggle_folded")
	players.call("toggle_folded")
	check("  and folding the panel and opening it again never shows the work bar; nor is the readout switched on for a player",
		not (players.get("_work_bar") as Control).visible and not PerfOverlay.is_shown())
	players.queue_free()
	var owners: Node = Ground.new()
	owners.set("owner_tools", true)
	owners.set_process(false)
	add_child(owners)
	check("  the owner's has all five hordes and Find the limit (the check is real)",
		(owners.get("_horde_buttons") as Array).size() == Ground.HORDES.size() and owners.get("sweep") != null)
	owners.queue_free()
	PerfOverlay.set_shown(was_shown)
	Api.is_owner = was_owner
	var warrior: Node2D = (load("res://scene/characters/warrior.tscn") as PackedScene).instantiate()
	add_child(warrior)
	warrior.set_physics_process(false)
	var was_testing: bool = GameState.testing_ground
	GameState.testing_ground = true
	var trains_there: bool = bool(warrior.call("_xp_is_earned"))
	GameState.testing_ground = false
	var trains_here: bool = bool(warrior.call("_xp_is_earned"))
	GameState.testing_ground = was_testing
	check("  and nothing trains there - a horde to stand in is no place to farm Defence; anywhere else it does",
		not trains_there and trains_here)
	warrior.queue_free()
	await get_tree().process_frame
	print("  back to town and the games opened: done")


func _test_more_power_and_a_table_without_a_freeze() -> void:
	section("MORE POWER, THE PADDLE UNDER THE MOUSE, A TABLE WITHOUT A FREEZE (0.186.1): Lord's first games of Crownfall and the Beholder's Table")
	const Run := preload("res://src/world/crownfall/crownfallrun.gd")
	const Table := preload("res://src/world/pinball/pinballrun.gd")
	var run: Node2D = Run.new()
	run.set("running_by_clock", false)
	add_child(run)
	_cf_bare(run)
	run.active = {}
	run.call("_take", "wide")
	var once: float = float(run.active.get("wide", 0.0))
	run.call("_take", "wide")
	var twice: float = float(run.active.get("wide", 0.0))
	run.call("_take", "wide")
	var thrice: float = float(run.active.get("wide", 0.0))
	run.call("_take", "laser")
	check("Lord: \"allow multiple powers simultaneously\" - one caught again ADDS its time, to twice its own, and others run beside it",
		is_equal_approx(once, 13.0) and is_equal_approx(twice, 26.0) and is_equal_approx(thrice, 26.0)
		and run.active.has("laser") and run.active.has("wide"), [once, twice, thrice, run.active.keys()])
	check("  one falls every 15 bricks (it was 30), and each lasts half as long again (Wide 13 s, it was 9)",
		Run.BONUS_EVERY == 15 and is_equal_approx(float(Run.BONUS["wide"]["secs"]), 13.0)
		and is_equal_approx(float(Run.BONUS["magnet"]["secs"]), 18.0) and is_equal_approx(Run.STACK_MOST, 2.0))
	# ---- the paddle ----
	run.active = {}
	run.balls = []
	run.paddle_x = 400.0
	run.target_x = 900.0
	run.by_mouse = true
	run.call("step", 1.0 / 60.0)
	var under_mouse: float = float(run.paddle_x)
	run.paddle_x = 400.0
	run.by_mouse = false
	run.call("step", 1.0 / 60.0)
	var by_keys: float = float(run.paddle_x)
	run.paddle_x = 400.0
	run.by_mouse = true
	run.heavy = 2.0
	run.call("step", 1.0 / 60.0)
	var heavy_mouse: float = float(run.paddle_x)
	run.heavy = 0.0
	check("Lord: \"the pad speed is slow while playing with mouse\" - with the mouse it is where the mouse is; keys keep their speed; heavy still slows it",
		is_equal_approx(under_mouse, 900.0) and by_keys < 440.0 and heavy_mouse < 440.0, [under_mouse, by_keys, heavy_mouse])
	var screen_src: String = _code_src("res://src/world/crownfall/crownfallscreen.gd")
	check("  and the screen says when the mouse has it", screen_src.contains("run.set(\"by_mouse\", _by_mouse and absf(way) <= 0.0 and not _touching())"))
	run.queue_free()
	# ---- the table ----
	var table: Node = Table.new()
	table.set("headless", true)
	check("the Beholder's Table, headless, takes no warm looks (nothing to draw)", int(table.call("warm_looks")) == 0)
	table.free()
	# The real one: built in a world of its own, as the screen makes it.
	var view := SubViewport.new()
	view.own_world_3d = true
	view.size = Vector2i(320, 180)
	add_child(view)
	var real: Node = Table.new()
	real.set("seed_now", 7)
	real.set("paused", true)
	view.add_child(real)
	await get_tree().process_frame
	real.call("build_world_now")
	var world3: Node3D = real.get("world") as Node3D
	var before: Dictionary = {}
	var hidden_parts: int = 0
	for n in world3.find_children("*", "Node3D", true, false):
		before[n] = (n as Node3D).visible
		if not (n as Node3D).visible and not (n is Light3D or n is Camera3D):
			hidden_parts += 1
	var looks: int = int(real.call("warm_looks"))
	var cam: Camera3D = real.get("cam3") as Camera3D
	var heights: Array = []
	var all_shown: bool = true
	for i in looks:
		real.call("warm_look", i)
		heights.append(cam.position.z)
		if i == 0:
			for n in world3.find_children("*", "Node3D", true, false):
				if not (n is Light3D or n is Camera3D) and not (n as Node3D).visible:
					all_shown = false
	real.call("warm_done")
	var same: bool = true
	for n in before:
		if is_instance_valid(n) and (n as Node3D).visible != bool(before[n]) and not (n is Camera3D):
			same = false
	check("  the real table: %d looks up it, the camera climbing each one, every one of its %d hidden parts shown - and afterwards every part as it was" % [looks, hidden_parts],
		looks == 13 and hidden_parts > 0 and all_shown and same and float(heights[0]) > float(heights[looks - 1]),
		[looks, hidden_parts, all_shown, same, heights.slice(0, 3)])
	view.queue_free()
	var pin_src: String = _code_src("res://src/world/pinball/pinballscreen.gd")
	var look_src: String = _func_body(_code_src("res://src/world/pinball/pinballrun.gd"), "func warm_look(")
	var done_src: String = _func_body(_code_src("res://src/world/pinball/pinballrun.gd"), "func warm_done(")
	check("Lord: \"it freezes for a bit after we launch the ball\" - behind the cover the camera looks up the whole table, every hidden part shown, then all put back and the camera on the ball",
		pin_src.contains("for i in looks:\n\t\trun.call(\"warm_look\", i)") and pin_src.contains("run.call(\"warm_done\")")
		and look_src.contains("world.find_children(\"*\", \"Node3D\", true, false)") and look_src.contains("n is Light3D or n is Camera3D")
		and done_src.contains("(n as Node3D).visible = false") and done_src.contains("_follow(true)"))
	await get_tree().process_frame
	print("  more power and a table without a freeze: done")


func _test_the_talk_flag() -> void:
	section("A FLAG THAT STARTS THE HERO TALKING (0.186.1): at the road's end into the town square, the next part of the town's arrival lines")
	const Flag := preload("res://src/world/talkflag.gd")
	const TalkScript := preload("res://src/shared/talk.gd")
	const Said := preload("res://src/shared/speechbubble.gd")
	var town_src: String = FileAccess.get_file_as_string("res://scene/elusion.tscn")
	check("the owner: \"this should be the flag for it to start this spot\" - a box in the town scene where the road meets the square, felt by the player's layer",
		town_src.contains("[node name=\"talkflag\" type=\"Area2D\" parent=\".\"") and town_src.contains("position = Vector2(532, 943)")
		and town_src.contains("path=\"res://src/world/talkflag.gd\"") and town_src.contains("collision_mask = 4\nmonitorable = false"))
	var was_seen: String = ControlsPanel.seen_path
	ControlsPanel.seen_path = "user://_talkflag_test_%d.cfg" % Time.get_ticks_usec()
	var key: String = TalkScript.seen_key("arrive_elusion")
	var area := Node2D.new()
	area.scene_file_path = "res://scene/elusion.tscn"
	add_child(area)
	var flag: Area2D = Flag.new()
	area.add_child(flag)
	var stranger := Node2D.new()
	area.add_child(stranger)
	flag.call("_on_body_entered", stranger)
	var none_for_strangers: bool = not bool(flag.get("spent"))
	# The spawn's own talk still going: the flag waits for another time.
	var going: Node = TalkScript.new()
	going.set("waiting_scene", "x")
	going.set("wait_left", 100.0)
	area.add_child(going)
	var while_going: Variant = flag.call("start_talk", "mage")
	var still_unspent: bool = not bool(flag.get("spent"))
	going.free()
	# The spawn said the mage's first part: the flag says the next.
	Said.note_said(key)
	var talk: Node = flag.call("start_talk", "mage")
	var again: Variant = flag.call("start_talk", "mage")
	check("  walked onto, it starts the NEXT part (the spawn said the first) - not for anyone but the player, not over a talk already going, once a visit",
		none_for_strangers and while_going == null and still_unspent and talk != null and int(talk.get("part")) == 1
		and str(talk.get("waiting_scene")) == "arrive_elusion" and is_equal_approx(float(talk.get("wait_left")), Flag.FLAG_DELAY)
		and again == null and bool(flag.get("spent")), [none_for_strangers, while_going, still_unspent, talk.get("part") if talk != null else null])
	var lines: Array = TalkScript.lines_for("arrive_elusion", "mage", 1)
	check("  and the mage's second part is the one written for it", not lines.is_empty() and str(lines[0]).contains("learn new magic"), lines)
	area.queue_free()
	await get_tree().process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(ControlsPanel.seen_path))
	ControlsPanel.seen_path = was_seen
	print("  the talk flag: done")


func _test_move_things() -> void:
	section("MOVE THINGS (0.187.0): the owner drags what stands in an area with the mouse, and Save writes the new spots into its scene file")
	const MoveTool := preload("res://src/ui/owner/movetool.gd")
	const Door := preload("res://src/world/leavetown.gd")

	# ---- the file: only the moved lines change ----
	var sample: String = "\n".join(PackedStringArray([
		"[gd_scene format=3]", "",
		"[node name=\"town\" type=\"Node2D\"]", "",
		"[node name=\"tree\" type=\"Sprite2D\" parent=\"ysortworld/props\" unique_id=1]",
		"position = Vector2(10, 20)", "texture = ExtResource(\"1\")", "",
		"[node name=\"chest\" parent=\"ysortworld/props\" unique_id=2 instance=ExtResource(\"2\")]",
		"modulate = Color(1, 1, 1, 1)", "z_index = 2", "script = ExtResource(\"3\")", "",
		"[node name=\"tree\" type=\"Sprite2D\" parent=\"ysortworld/other\" unique_id=3]",
		"position = Vector2(5, 5)", ""]))
	var done: Dictionary = MoveTool.retext(sample, [
		{"name": "tree", "parent": "ysortworld/props", "at": Vector2(42, 20)},
		{"name": "chest", "parent": "ysortworld/props", "at": Vector2(10.5, -3)},
		{"name": "ghost", "parent": "ysortworld/props", "at": Vector2(1, 1)}])
	var before: PackedStringArray = sample.split("\n")
	var after: PackedStringArray = str(done.get("text")).split("\n")
	# The one line added taken out again, what is left matches line for line.
	var without: PackedStringArray = after.duplicate()
	without.remove_at(11)
	var differ: Array = []
	for i in mini(before.size(), without.size()):
		if before[i] != without[i]:
			differ.append(i)
	check("a moved thing's position line is rewritten, found by its name AND parent - the other \"tree\" keeps its own",
		after[5] == "position = Vector2(42, 20)" and after.has("position = Vector2(5, 5)"), after)
	check("  one with no position line gets one where Godot writes it: after modulate and z_index, before its script",
		after.size() == before.size() + 1 and after[10] == "z_index = 2" and after[11] == "position = Vector2(10.5, -3)"
		and after[12] == "script = ExtResource(\"3\")", after.slice(8, 14))
	check("  and nothing else in the file changes; a name not in it is said, not guessed",
		differ == [5] and before.size() == without.size() and done.get("missing") == ["ghost"] and (done.get("saved") as Array).size() == 2, [differ, done.get("missing")])
	var windows: String = MoveTool.retext(sample.replace("\n", "\r\n"), [
		{"name": "tree", "parent": "ysortworld/props", "at": Vector2(42, 20)}]).get("text")
	check("  a file with Windows line ends keeps them", windows.contains("position = Vector2(42, 20)\r\n")
		and not windows.replace("\r\n", "").contains("\n"))
	check("  numbers as Godot writes them", MoveTool.vector_text(Vector2(1680, 512.00003)) == "Vector2(1680, 512)"
		and MoveTool.vector_text(Vector2(-0.5, 3)) == "Vector2(-0.5, 3)", MoveTool.vector_text(Vector2(1680, 512.00003)))

	# ---- what moves: never what the server keeps the spot of, never a door ----
	var lever := Node2D.new()
	lever.name = "levergatesin"
	var arrival := Node2D.new()
	arrival.name = "ladderarrival"
	var door: Area2D = Door.new()
	door.name = "leavetown"
	var bush := Sprite2D.new()
	bush.name = "bush"
	var plain := Node.new()
	check("a lever, an arrival and a door to another area stay put; a bush moves",
		not MoveTool.movable(lever) and not MoveTool.movable(arrival) and not MoveTool.movable(door)
		and MoveTool.movable(bush) and not MoveTool.movable(plain))
	for n in [lever, arrival, door, bush, plain]:
		n.free()
	var town: Node = (load("res://scene/elusion.tscn") as PackedScene).instantiate()
	var names: Array = []
	for thing in MoveTool.things_in(town):
		names.append(str(thing.name))
	check("  in the town: the houses, the chest, the fishing spot, the tree, the sign - not the road out",
		names.has("smithhouse") and names.has("shophouse") and names.has("bankchest")
		and names.has("fishingspot") and names.has("largetree") and names.has("sign") and not names.has("leavetown"), names)
	check("  it opens for the owner in a game run from Godot, and says why not otherwise",
		MoveTool.refusal(true, true, town) == "" and MoveTool.refusal(false, true, town).contains("owner")
		and MoveTool.refusal(true, false, town).contains("from Godot (F5)")
		and MoveTool.refusal(true, true, null).contains("Nothing here"))
	town.free()

	# ---- picking up, dragging, undo, save, Done ----
	var area := Node2D.new()
	area.name = "fakearea"
	add_child(area)
	var world := Node2D.new()
	world.name = "ysortworld"
	area.add_child(world)
	var props := Node2D.new()
	props.name = "props"
	world.add_child(props)
	var picture := Image.create(16, 32, false, Image.FORMAT_RGBA8)
	picture.fill(Color.WHITE)
	var tree := Sprite2D.new()
	tree.name = "tree"
	tree.texture = ImageTexture.create_from_image(picture)
	tree.position = Vector2(10, 20)
	props.add_child(tree)
	var chest := Sprite2D.new()
	chest.name = "chest"
	chest.texture = tree.texture
	chest.position = Vector2(12, 30)
	props.add_child(chest)
	var board := Node2D.new()
	board.name = "signboard"
	world.add_child(board)
	var sign_node := Sprite2D.new()
	sign_node.texture = tree.texture
	sign_node.set_meta(&"sign_id", 7)
	sign_node.position = Vector2(300, 300)
	board.add_child(sign_node)
	var kept_at: String = "user://_movetool_test_%d.tscn" % Time.get_ticks_usec()
	var file := FileAccess.open(kept_at, FileAccess.WRITE)
	file.store_string(sample.replace("ysortworld/other", "ysortworld/elsewhere"))
	file.close()
	var asked: Array = []
	var tool: CanvasLayer = MoveTool.new()
	tool.set("area", area)
	tool.set("scene_path", kept_at)
	tool.set("send", _move_tool_send.bind(asked))
	area.add_child(tool)
	await get_tree().process_frame
	check("the tool: above the sign editor, a sheet over the screen that takes every click, and the bar's Save, Undo and Done",
		tool.layer > 60 and (tool.get("sheet") as Control).mouse_filter == Control.MOUSE_FILTER_STOP
		and tool.find_child("save", true, false) is Button and tool.find_child("undo", true, false) is Button
		and tool.find_child("done", true, false) is Button)
	var on_tree: Variant = tool.call("thing_at", Vector2(10, 12))
	var on_both: Variant = tool.call("thing_at", Vector2(12, 26))
	var on_nothing: Variant = tool.call("thing_at", Vector2(500, 500))
	check("  the mouse on the tree picks the tree; where the chest stands in front of it, the chest; on grass, nothing",
		on_tree == tree and on_both == chest and on_nothing == null, [on_tree, on_both, on_nothing])
	tool.call("pick", tree, Vector2(10, 20))
	tool.call("drag_to", Vector2(47, 25), false)
	var by_tiles: Vector2 = tree.position
	tool.call("drag_to", Vector2(47, 25), true)
	var by_pixels: Vector2 = tree.position
	tool.call("drag_to", Vector2(42, 20), false)
	tool.call("drop")
	check("  dragged, it moves a whole tile at a time (37 px is 2 tiles, 5 is none); with Shift, to the pixel",
		by_tiles == Vector2(42, 20) and by_pixels == Vector2(47, 25) and tree.position == Vector2(42, 20), [by_tiles, by_pixels])
	tool.call("pick", chest, Vector2(12, 30))
	tool.call("drag_to", Vector2(80, 80), false)
	tool.call("put_back")
	var moved_now: Array = tool.call("moved")
	check("  Esc mid-drag puts it back where it was picked up; the bar counts what moved",
		chest.position == Vector2(12, 30) and moved_now == [tree] and (tool.get("undo") as Array).size() == 1
		and str((tool.find_child("count", true, false) as Label).text) == "1 change, not saved", moved_now)
	tool.call("take_back")
	check("  Undo puts the last move back", tree.position == Vector2(10, 20) and (tool.call("moved") as Array).is_empty())
	tool.call("pick", tree, Vector2(10, 20))
	tool.call("drag_to", Vector2(42, 20), false)
	tool.call("drop")
	var wrote: bool = tool.call("save")
	var saved_text: String = FileAccess.get_file_as_string(kept_at)
	check("  Save writes the moved spot into the scene file, and the bar then says all is saved",
		wrote and saved_text.contains("unique_id=1]\nposition = Vector2(42, 20)\n") and saved_text.contains("position = Vector2(5, 5)")
		and (tool.call("moved") as Array).is_empty() and str((tool.find_child("count", true, false) as Label).text) == "All saved"
		and str((tool.find_child("status", true, false) as Label).text).contains("press Reload"),
		(tool.find_child("status", true, false) as Label).text)
	tool.call("pick", sign_node, Vector2(300, 300))
	tool.call("drag_to", Vector2(332, 316), false)
	tool.call("drop")
	await get_tree().process_frame
	check("  a server sign goes to the server as it lands, and is not counted as a move to save",
		asked.size() == 1 and str(asked[0][0]) == "/api/world/signs/7" and is_equal_approx(float(asked[0][1].get("x")), 332.0)
		and is_equal_approx(float(asked[0][1].get("y")), 316.0) and (tool.call("moved") as Array).is_empty(), asked)
	tool.call("pick", chest, Vector2(12, 30))
	tool.call("drag_to", Vector2(44, 30), false)
	tool.call("drop")
	tool.call("done")
	var still_open: bool = not tool.is_queued_for_deletion()
	tool.call("done")
	check("  Done with a move not saved asks first; pressed again it puts it back and closes",
		still_open and chest.position == Vector2(12, 30) and tool.is_queued_for_deletion())
	var ground := TileMapLayer.new()
	ground.name = "ground"
	ground.tile_set = TileSet.new()
	ground.tile_set.tile_size = Vector2i(32, 32)
	area.add_child(ground)
	check("  a tile is the area's own ground tile (the forge's are 32)", MoveTool.grid_of(area) == 32.0
		and MoveTool.grid_of(null) == 16.0)
	area.queue_free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(kept_at))

	# ---- the GM panel's World tab ----
	var tab := WorldTab.new()
	add_child(tab)
	var button: Button = tab.find_child("movethings", true, false) as Button
	var was_owner: bool = Api.is_owner
	Api.is_owner = true
	tab.in_editor = false
	var refused: Variant = tab.move_things()
	var said_editor: String = str((tab.find_child("say", true, false) as Label).text)
	Api.is_owner = was_owner
	var hint: Label = tab.find_child("movehint", true, false) as Label
	check("World tab: Move things with two lines saying what it does; out of Godot it says to run the game from Godot instead",
		button != null and hint != null and button.get_parent() == hint.get_parent() and hint.text.contains("houses, signs, trees")
		and refused == null and said_editor.contains("from Godot (F5)"), said_editor)
	check("  where stirring by hand went is still said, beside the heading",
		(tab.find_child("toevents", true, false) as Label).text == WorldTab.TO_EVENTS
		and (tab.find_child("toevents", true, false) as Label).get_parent().name == "head")
	tab.queue_free()
	await get_tree().process_frame
	print("  move things: done")


func _move_tool_send(path: String, body: Dictionary, asked: Array) -> Dictionary:
	"""_test_move_things(): the server, taking a sign's move."""
	asked.append([path, body])
	return {"ok": true, "status": 200, "data": {}}


func _test_the_fire_in_the_furnace() -> void:
	section("THE FIRE IN THE FURNACE (0.187.1): the town's fire pit burns in the smithy's furnace, and smoke rises from the chimney")
	var town_src: String = FileAccess.get_file_as_string("res://scene/elusion.tscn")
	var house: Node2D = (load("res://scene/walls/smithhouse.tscn") as PackedScene).instantiate() as Node2D
	var fire: Node2D = house.get_node_or_null("interiorfurniture/firepit") as Node2D
	var furnace: Sprite2D = house.get_node_or_null("interiorfurniture/forge") as Sprite2D
	check("the owner: \"i want to put my fire pit inside of the furnace\" - one fire pit, in the smithy, none left on the square",
		fire != null and fire.get_script() != null and (fire.get_script() as Script).resource_path == "res://src/world/firepit.gd"
		and not town_src.contains("res://scene/interactables/firepit.tscn") and furnace != null)
	if fire == null or furnace == null:
		house.free()
		return
	# The furnace's mouth, in the house's own space: the picture's arch.
	var top_left: Vector2 = furnace.position + furnace.offset
	var mouth := Rect2(top_left + Vector2(10, 42), Vector2(40, 30))
	var flame: AnimatedSprite2D = fire.get_node("animatedsprite2d") as AnimatedSprite2D
	var drawn: Rect2 = Rect2(fire.position + flame.position - Vector2(16, 16) * flame.scale, Vector2(32, 32) * flame.scale)
	check("  it burns in the furnace's mouth, drawn in front of the furnace, hidden with the rest of the inside from the street",
		mouth.encloses(drawn) and fire.position.y > furnace.position.y and fire.get_parent().name == "interiorfurniture", [mouth, drawn])
	var reach: CollisionShape2D = fire.get_node("collisionshape2d") as CollisionShape2D
	var block: CollisionShape2D = house.get_node("walls/forge") as CollisionShape2D
	var front: Vector2 = block.position + Vector2(0, (block.shape as RectangleShape2D).size.y * 0.5 + 6.0)
	check("  it is still lit and cooked at: its reach takes in a player at the furnace's front, and its own block stands aside for the furnace's",
		(fire.position + reach.position).distance_to(front) < (reach.shape as CircleShape2D).radius
		and (fire.get_node("body/collision") as CollisionShape2D).disabled, front)
	var smoke: Array = []
	for path in ["smithexterior/roofsmoke", "interiorfurniture/furnacesmoke"]:
		var puffs: CPUParticles2D = house.get_node_or_null(path) as CPUParticles2D
		if puffs != null and puffs.emitting and puffs.texture == null and puffs.z_index > 0 and puffs.preprocess > 0.0 \
				and puffs.position.y < furnace.position.y + furnace.offset.y + 10.0:
			smoke.append(path)
	check("  smoke from the roof's chimney outside and the furnace's chimney inside - squares drawn in code, no picture, over the roof, already rising on arrival",
		smoke.size() == 2, smoke)
	house.free()
	print("  the fire in the furnace: done")


func _test_props_added_and_taken_away() -> void:
	section("PROPS ADDED AND TAKEN AWAY (0.188.0): Move things copies, deletes and places props from a box, and Save writes them into the scene")
	const MoveTool := preload("res://src/ui/owner/movetool.gd")
	const SceneText := preload("res://src/ui/owner/scenetext.gd")
	var sample: String = "\n".join(PackedStringArray([
		"[gd_scene format=3 uid=\"uid://bmovetest01\"]", "",
		"[ext_resource type=\"Texture2D\" path=\"res://art/images/firepit.png\" id=\"1_tex\"]", "",
		"[sub_resource type=\"RectangleShape2D\" id=\"Shape_a\"]", "size = Vector2(4, 4)", "",
		"[node name=\"fakearea\" type=\"Node2D\" unique_id=10]", "",
		"[node name=\"ysortworld\" type=\"Node2D\" parent=\".\" unique_id=11]", "",
		"[node name=\"props\" type=\"Node2D\" parent=\"ysortworld\" unique_id=12]", "",
		"[node name=\"tree\" type=\"Sprite2D\" parent=\"ysortworld/props\" unique_id=13]",
		"position = Vector2(10, 20)", "texture = ExtResource(\"1_tex\")", "",
		"[node name=\"block\" type=\"StaticBody2D\" parent=\"ysortworld/props/tree\" unique_id=14]", "",
		"[node name=\"shape\" type=\"CollisionShape2D\" parent=\"ysortworld/props/tree/block\" unique_id=15]",
		"shape = SubResource(\"Shape_a\")", "",
		"[node name=\"chest\" type=\"Sprite2D\" parent=\"ysortworld/props\" unique_id=16]",
		"position = Vector2(12, 30)", "texture = ExtResource(\"1_tex\")", "",
		"[connection signal=\"visibility_changed\" from=\"ysortworld/props/tree\" to=\".\" method=\"queue_redraw\"]", ""]))

	# ---- the file, as text ----
	var file := SceneText.new()
	file.read(sample)
	var same: bool = file.text() == sample
	file.read(sample.replace("\n", "\r\n"))
	var same_windows: bool = file.text() == sample.replace("\n", "\r\n")
	check("a scene read and written back unchanged is the same file, byte for byte (Windows line ends too)", same and same_windows)
	file.read(sample)
	var copied: String = file.copy("ysortworld/props/tree", "tree2", Vector2(42, 20))
	var placed: String = file.add_instance("ysortworld/props", "candle2", "res://scene/crypt/candle.tscn", "uid://bcandletest", Vector2(64, 64))
	var out: String = file.text()
	var ids: Array = []
	for line in out.split("\n"):
		if line.contains(" unique_id="):
			ids.append(SceneText.unique_id_of(line))
	var distinct: Dictionary = {}
	for id in ids:
		distinct[id] = true
	check("  a copy is the thing and all under it again, renamed, with new unique_ids, at its own spot, its signal too",
		copied == "ysortworld/props/tree2" and out.contains("[node name=\"tree2\" type=\"Sprite2D\" parent=\"ysortworld/props\"")
		and out.contains("parent=\"ysortworld/props/tree2\"") and out.contains("parent=\"ysortworld/props/tree2/block\"")
		and out.contains("position = Vector2(42, 20)") and out.contains("from=\"ysortworld/props/tree2\"")
		and out.contains("[node name=\"tree\" type=\"Sprite2D\" parent=\"ysortworld/props\" unique_id=13]")
		and ids.size() == 11 and distinct.size() == 11, ids)
	check("  a box prop is its scene, added once to the file's resources, as the last child of props",
		placed == "ysortworld/props/candle2"
		and out.contains("[ext_resource type=\"PackedScene\" uid=\"uid://bcandletest\" path=\"res://scene/crypt/candle.tscn\" id=\"move_1\"]")
		and out.contains("instance=ExtResource(\"move_1\")]\nposition = Vector2(64, 64)")
		and out.find("[node name=\"candle2\"") > out.find("[node name=\"chest\""))
	file.read(sample)
	var took_tree: bool = file.remove("ysortworld/props/tree")
	var without_tree: String = file.text()
	var took_chest: bool = file.remove("ysortworld/props/chest")
	var without_both: String = file.text()
	check("  taken away: it and all under it, its signal, and a resource only it used - one still in use stays",
		took_tree and not without_tree.contains("name=\"tree\"") and not without_tree.contains("name=\"block\"")
		and not without_tree.contains("[connection") and not without_tree.contains("Shape_a") and without_tree.contains("id=\"1_tex\"")
		and took_chest and not without_both.contains("1_tex") and not file.remove("ysortworld/props/ghost"), without_both)

	# ---- Godot reads what was written ----
	var kept_at: String = "user://_props_test_%d.tscn" % Time.get_ticks_usec()
	var write := FileAccess.open(kept_at, FileAccess.WRITE)
	write.store_string(out)
	write.close()
	var loaded: PackedScene = ResourceLoader.load(kept_at, "", ResourceLoader.CACHE_MODE_IGNORE) as PackedScene
	var built: Node = loaded.instantiate() if loaded != null else null
	check("  and Godot loads the file written: the copy with its children, the box prop as its scene",
		built != null and built.get_node_or_null("ysortworld/props/tree2/block/shape") is CollisionShape2D
		and (built.get_node_or_null("ysortworld/props/tree2") as Node2D).position == Vector2(42, 20)
		and built.get_node_or_null("ysortworld/props/candle2") != null
		and (built.get_node("ysortworld/props/candle2") as Node).scene_file_path == "res://scene/crypt/candle.tscn")
	if built != null:
		built.free()

	# ---- in the game: copy, the box, delete, undo, save ----
	write = FileAccess.open(kept_at, FileAccess.WRITE)
	write.store_string(sample)
	write.close()
	var area := Node2D.new()
	area.name = "fakearea"
	add_child(area)
	var world := Node2D.new()
	world.name = "ysortworld"
	area.add_child(world)
	var props := Node2D.new()
	props.name = "props"
	world.add_child(props)
	var picture := Image.create(16, 32, false, Image.FORMAT_RGBA8)
	picture.fill(Color.WHITE)
	var tree := Sprite2D.new()
	tree.name = "tree"
	tree.texture = ImageTexture.create_from_image(picture)
	tree.position = Vector2(10, 20)
	props.add_child(tree)
	var chest := Sprite2D.new()
	chest.name = "chest"
	chest.texture = tree.texture
	chest.position = Vector2(12, 30)
	props.add_child(chest)
	var signs := Node2D.new()
	signs.name = "signboard"
	world.add_child(signs)
	var a_sign := Sprite2D.new()
	a_sign.texture = tree.texture
	a_sign.set_meta(&"sign_id", 3)
	signs.add_child(a_sign)
	var tool: CanvasLayer = MoveTool.new()
	tool.set("area", area)
	tool.set("scene_path", kept_at)
	area.add_child(tool)
	await get_tree().process_frame
	var copy: Node2D = tool.call("copy_thing", tree, false)
	check("Copy: the thing again one tile off, the next free name, counted, chosen",
		copy != null and str(copy.name) == "tree2" and copy.position == Vector2(26, 36) and copy.get_parent() == props
		and (copy.get_meta(MoveTool.MADE_META) as Dictionary) == {"copy": "ysortworld/props/tree"}
		and tool.get("chosen") == copy and str((tool.find_child("count", true, false) as Label).text) == "1 change, not saved")
	tool.call("take_back")
	await get_tree().process_frame
	check("  Undo takes a copy away again", not is_instance_valid(copy) and int(tool.call("changes")) == 0)
	copy = tool.call("copy_thing", tree, false)
	tool.call("hold", {"scene": "res://scene/crypt/candle.tscn"}, "candle")
	var first: Node2D = tool.get("dragging")
	var see_through: bool = first != null and first.modulate.a < 1.0 and bool(tool.get("carrying"))
	tool.call("drop")
	var second: Node2D = tool.get("dragging")
	var next_ready: bool = second != null and second != first and bool(tool.get("carrying"))
	tool.call("put_back")
	await get_tree().process_frame
	check("the box: its prop in the hand see-through, put down solid, the next one ready - Esc lets the hand go",
		see_through and first.modulate.a == 1.0 and str(first.name) == "candle2" and first.scene_file_path == "res://scene/crypt/candle.tscn"
		and next_ready and not is_instance_valid(second) and (tool.get("holding") as Dictionary).is_empty()
		and (tool.call("made") as Array).size() == 2, [see_through, first.modulate.a, first.name, first.scene_file_path,
		second, is_instance_valid(second), tool.get("holding"), tool.call("made")])
	var refused_copy: Variant = tool.call("copy_thing", a_sign, false)
	var refused_delete: bool = tool.call("delete_thing", a_sign)
	tool.call("delete_thing", chest)
	var out_of_world: bool = chest.get_parent() == null and is_instance_valid(chest)
	tool.call("take_back")
	var back: bool = chest.get_parent() == props
	tool.call("delete_thing", chest)
	check("Delete takes it out of the world, kept for Undo; a server sign is copied and taken away in its own editor",
		out_of_world and back and chest.get_parent() == null and refused_copy == null and not refused_delete
		and int(tool.call("changes")) == 3, tool.call("changes"))
	var wrote: bool = tool.call("save")
	var saved: String = FileAccess.get_file_as_string(kept_at)
	var reread: PackedScene = ResourceLoader.load(kept_at, "", ResourceLoader.CACHE_MODE_IGNORE) as PackedScene
	var rebuilt: Node = reread.instantiate() if reread != null else null
	check("  Save writes it all - the copy, the box's candle, the chest gone - and Godot loads the scene",
		wrote and saved.contains("[node name=\"tree2\"") and saved.contains("position = Vector2(26, 36)")
		and saved.contains("path=\"res://scene/crypt/candle.tscn\"") and not saved.contains("name=\"chest\"")
		and rebuilt != null and rebuilt.get_node_or_null("ysortworld/props/tree2/block/shape") != null
		and rebuilt.get_node_or_null("ysortworld/props/candle2") != null and rebuilt.get_node_or_null("ysortworld/props/chest") == null
		and str((tool.find_child("status", true, false) as Label).text).contains("2 added, 1 taken away"),
		(tool.find_child("status", true, false) as Label).text)
	if rebuilt != null:
		rebuilt.free()
	check("  and then nothing is unsaved: the chest is freed, the new things are the file's, Undo starts again",
		not is_instance_valid(chest) and int(tool.call("changes")) == 0 and (tool.get("undo") as Array).is_empty()
		and not copy.has_meta(MoveTool.MADE_META))
	var late: Node2D = tool.call("copy_thing", tree, false)
	tool.call("done")
	tool.call("done")
	await get_tree().process_frame
	check("  Done twice with a copy not saved: the copy goes, and the tool closes",
		not is_instance_valid(late) and not is_instance_valid(tool))
	check("  names: \"pillar5\" is a pillar", MoveTool.base_name("pillar5") == "pillar" and MoveTool.base_name("tree") == "tree")

	# ---- the box ----
	var again: CanvasLayer = MoveTool.new()
	again.set("area", area)
	again.set("scene_path", kept_at)
	area.add_child(again)
	await get_tree().process_frame
	again.call("show_box", true)
	await get_tree().process_frame
	var box: Control = again.get("box")
	var called: Array = []
	for entry in box.get("entries"):
		called.append(str(entry["called"]))
	check("the box: what is here already, one of each kind, then the game's prop scenes - not doors, levers, loot, the anvil or the sign",
		box != null and box.visible and called.has("tree") and called.has("candle") and called.has("firepit")
		and called.has("bankchest") and called.has("smithhouse") and called.has("animatedshrub") and not called.has("lever")
		and not called.has("teleports") and not called.has("anvil") and not called.has("sign") and not called.has("lootbag")
		and called.count("tree") == 1, called)
	(box.find_child("search", true, false) as LineEdit).text = "candle"
	box.call("_on_search", "candle")
	var shown: Array = []
	for entry in box.get("entries"):
		if (entry["cell"] as Control).visible:
			shown.append(str(entry["called"]))
	check("  its search keeps the props whose name holds the words", not shown.is_empty()
		and shown.all(func(n: String) -> bool: return n.contains("candle")), shown)
	again.call("done")
	area.queue_free()
	await get_tree().process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(kept_at))
	print("  props added and taken away: done")


func _test_time_played_shows() -> void:
	section("TIME PLAYED (0.189.0): the day the account was made and how long it has played, on the Stats window and under each hero")
	const Stats := preload("res://src/ui/statsscreen.gd")
	check("a stretch of time in words: under a minute, minutes, hours and minutes, whole hours, hours past a day",
		LocalTime.span(30) == "under a minute" and LocalTime.span(2400) == "40 m" and LocalTime.span(11100) == "3 h 5 m"
		and LocalTime.span(10800) == "3 h" and LocalTime.span(166200) == "46 h 10 m",
		[LocalTime.span(30), LocalTime.span(2400), LocalTime.span(11100), LocalTime.span(10800), LocalTime.span(166200)])
	var made: int = 1791000000
	var long_ago: String = Stats.made_words(made, made + 66 * 86400 + 5)
	check("  the account's day: its date, and how many days ago - today, yesterday, or a number",
		long_ago == "Account made %s, 66 days ago" % LocalTime.date(made)
		and Stats.made_words(made, made + 100).ends_with(", today")
		and Stats.made_words(made, made + 86400 + 1).ends_with(", yesterday") and Stats.made_words(0, made) == "", long_ago)
	check("  and the time played, the account's and this hero's",
		Stats.played_words(166200, 11100) == "Played 46 h 10 m  -  this hero 3 h 5 m")

	# ---- the Stats window ----
	var was_slot: int = CharacterData.active_character_index
	CharacterData.active_character_index = 0
	var asked: Array = []
	var screen: Control = (load("res://scene/ui/statsscreen.tscn") as PackedScene).instantiate()
	screen.set("fetch_time", _time_answer.bind(asked, true))
	add_child(screen)
	screen.visible = true
	for i in 3:
		await get_tree().process_frame
	var made_line: Label = screen.find_child("timemade", true, false) as Label
	var played_line: Label = screen.find_child("timeplayed", true, false) as Label
	check("the Stats window asks GET /api/account/time when it opens, and shows the day and the time played",
		asked.has("/api/account/time") and made_line != null and made_line.text.begins_with("Account made ")
		and made_line.text.ends_with(", 66 days ago") and played_line.text == "Played 46 h 10 m  -  this hero 3 h 5 m",
		[asked, made_line.text if made_line else null, played_line.text if played_line else null])
	var times_asked: int = asked.size()
	screen.set("fetch_time", _time_answer.bind(asked, false))
	screen.visible = false
	screen.visible = true
	for i in 3:
		await get_tree().process_frame
	check("  asked again each time it opens; a server out of reach is said, not left blank",
		asked.size() == times_asked + 1 and made_line.text.contains("could not be reached") and played_line.text == "",
		made_line.text)
	screen.queue_free()
	CharacterData.active_character_index = was_slot

	# ---- hero select ----
	var was_slots: Array = CharacterData.character_slots.duplicate(true)
	CharacterData.character_slots = [{"character": "warrior", "level": 14}, null, {"character": "tank", "level": 2}, null]
	var pick: Control = (load("res://scene/ui/menus/characterselect.tscn") as PackedScene).instantiate()
	pick.set("fetch_time", _time_answer.bind([], true))
	add_child(pick)
	for i in 3:
		await get_tree().process_frame
	var texts: Array = []
	var shown: bool = true
	for line in pick.get("played_lines"):
		texts.append((line as Label).text if line != null else null)
		shown = shown and line != null and (line as Label).visible
	check("hero select: under each hero's level its own time played; an empty slot or a hero not played yet keeps a blank line of the same height",
		texts == ["3 h 5 m played", " ", " ", " "] and shown, texts)
	pick.queue_free()
	await get_tree().process_frame
	CharacterData.character_slots = was_slots
	print("  time played: done")


func _time_answer(path: String, asked: Array, ok: bool) -> Dictionary:
	"""_test_time_played_shows(): the server, answering GET /api/account/time."""
	asked.append(path)
	if not ok:
		return {"ok": false, "status": 0, "data": {}}
	return {"ok": true, "status": 200, "data": {"created_at": 1791000000, "played": 166200,
		"heroes": {"0": 11100, "1": 2400}, "now": 1791000000 + 66 * 86400 + 5}}


# =============================================================================
# THE REPAIR CARD MENDS EVERY WALL (0.189.1)
# =============================================================================
# The owner: "instead of repair lowest wall in mages stand i need to make it
# repair all walls".

func _test_repair_mends_every_wall() -> void:
	section("THE REPAIR CARD MENDS EVERY WALL (0.189.1): the gate and every stretch, every breach rebuilt")
	const StandScript := preload("res://src/world/magestand/magestand.gd")
	var stand = StandScript.new()
	stand.set("seed_value", 4)
	stand.set("steer", func() -> float: return 0.0)
	add_child(stand)
	await get_tree().process_frame
	var most: float = StandScript.WALL_MOST
	var share: float = StandScript.PATCH_SHARE
	stand.door = stand.door_most * 0.5
	stand.stretches[0]["health"] = most * 0.2
	stand.stretches[2]["health"] = most * 0.9
	stand.call("_breach", 4)
	stand.state = StandScript.State.PICK
	stand.picks_left = 1
	stand.offers = ["patch"]
	stand.pick(0)
	var healths: Array = []
	for one in stand.stretches:
		healths.append(snappedf(float(one["health"]) / most, 0.01))
	check("one Repair: the gate +30%, every stretch +30% (to its most at the most), the breach rebuilt, the whole ones as they were",
		is_equal_approx(stand.door, stand.door_most * 0.8)
		and healths == [0.5, 1.0, 1.0, 1.0, snappedf(share, 0.01), 1.0] and stand.breaches() == 0, [stand.door, healths])
	check("  and its card says so",
		str(StandScript.UPGRADES["patch"]["does"]) == "Mends every wall 30%")
	stand.queue_free()
	await get_tree().process_frame
	print("  the Repair card: done")


# =============================================================================
# THE ENDLESS: THE DOOR IS THE LINE, A WAIT BEFORE THE END, NO WAY IN LATE
# (0.189.1)
# =============================================================================
# The owner: "team mate died in slimes and while i was still in it he walked
# through the door and the map reset" (his video: he stood against the shut
# door from inside, his partner already fallen).

func _test_the_endless_door_is_the_line() -> void:
	section("THE ENDLESS (0.189.1): against the door from inside is in; a run ends only after nobody is in for a while; a late joiner's door shuts")
	const RunScript := preload("res://src/world/endless/endlessrun.gd")
	# ---- where a player stands, pressed to the shut door from inside --------------
	var room: Node = (load("res://scene/endless.tscn") as PackedScene).instantiate()
	var real_run: Node = room.get_node("endlessrun")
	var door_at: Vector2 = (room.get_node("ysortworld/props/rundoor") as Node2D).position
	var arena: Rect2 = real_run.get("arena_rect")
	var corridor: Rect2 = real_run.get("corridor_rect")
	var wake: Vector2 = real_run.get("wake_spot")
	room.free()
	var door_scene: Node = (load("res://scene/crypt/door.tscn") as PackedScene).instantiate()
	var shut := door_scene.get_node("body/shut") as CollisionShape2D
	var slab_top: float = door_at.y + shut.position.y - (shut.shape as RectangleShape2D).size.y / 2.0
	door_scene.free()
	var hero: Node = (load("res://scene/characters/tank.tscn") as PackedScene).instantiate()
	var body := hero.get_node("bodyshape") as CollisionShape2D
	var feet_under_body: float = -(body.position.y + (body.shape as CapsuleShape2D).height / 2.0)
	hero.free()
	var pressed := Vector2(door_at.x, slab_top + feet_under_body)
	# ---- a run with the scene's rects and a door that says when it is locked ------
	var world := Node2D.new()
	add_child(world)
	var props := Node2D.new()
	props.name = "ysortworld"
	world.add_child(props)
	var shelf := Node2D.new()
	shelf.name = "props"
	props.add_child(shelf)
	var lock_stub := GDScript.new()
	lock_stub.source_code = "extends Node2D\nvar locked: bool = false\nfunc lock(on: bool) -> void:\n\tlocked = on\nfunc hold(_on: bool) -> void:\n\tlocked = false\n"
	lock_stub.reload()
	var door := Node2D.new()
	door.name = "rundoor"
	door.set_script(lock_stub)
	door.position = door_at
	shelf.add_child(door)
	var run: Node = RunScript.new()
	run.set("asks_ready", false)
	run.set("arena_rect", arena)
	run.set("corridor_rect", corridor)
	world.add_child(run)
	await get_tree().process_frame
	run.process_mode = Node.PROCESS_MODE_DISABLED
	check("pressed to the shut door from inside, a player's feet are in the old corridor line - and now count as in the run",
		corridor.has_point(pressed) and pressed.y < door_at.y and bool(run.call("on_floor", pressed)),
		[pressed, corridor, door_at])
	check("  past the door's foot is out: the corridor, and where a fall wakes you",
		not bool(run.call("on_floor", Vector2(door_at.x, door_at.y + 24.0))) and not bool(run.call("on_floor", wake))
		and float(run.call("door_foot")) == door_at.y)
	# ---- the slimes see it too (the owner: "lets fix the arena") ------------------
	const SwarmScript := preload("res://src/world/endless/swarm.gd")
	var crowd: Node = run.get("swarm")
	var aim: Vector2 = crowd.call("floor_point", pressed)
	var front_rank := Vector2(pressed.x, corridor.position.y - 0.5)
	check("the slimes count a player against the door from inside on their floor, and come for a point in front of the corridor - near enough to bite",
		float(crowd.get("door_line")) == door_at.y and bool(crowd.call("on_floor", pressed))
		and not corridor.has_point(aim) and aim.distance_to(front_rank) <= SwarmScript.BITE,
		[crowd.get("door_line"), aim])
	check("  past the door they still do not",
		not bool(crowd.call("on_floor", Vector2(door_at.x, door_at.y + 24.0))) and not bool(crowd.call("on_floor", wake)))
	# ---- the wait before a party run ends -----------------------------------------
	run.set("_grace_left", 0.0)
	var ended_at: float = -1.0
	var said: Array = []
	run.call("over_for_nobody", 0.1, true)
	for i in 30:
		if bool(run.call("over_for_nobody", 0.1, false)):
			ended_at = 0.1 * float(i + 1)
			break
	said.append(ended_at)
	run.set("_grace_left", 0.0)
	run.call("over_for_nobody", 0.1, true)
	var back_in_saves: bool = true
	for i in 15:
		back_in_saves = back_in_saves and not bool(run.call("over_for_nobody", 0.1, false))
	run.call("over_for_nobody", 0.1, true)
	for i in 15:
		back_in_saves = back_in_saves and not bool(run.call("over_for_nobody", 0.1, false))
	check("nobody in ends a party run only after NOBODY_IN_SECONDS; somebody back in before then starts the wait again",
		ended_at > RunScript.NOBODY_IN_SECONDS - 0.15 and ended_at < RunScript.NOBODY_IN_SECONDS + 0.15 and back_in_saves, said)
	check("  the leader asks it every frame of a party run",
		_func_body(_code_src("res://src/world/endless/endlessrun.gd"), "func _timed_process(").contains("over_for_nobody(delta, my_in or"))
	# ---- a game that comes in part-way ----------------------------------------------
	var locked_before: bool = bool(door.get("locked"))
	run.call("follow_line", [RunScript.State.RUNNING, 90000, 1, 0, 0, 2, 500, 1])
	check("a game that joins a run part-way locks its door: it waits for the next run",
		not locked_before and int(run.get("state")) == RunScript.State.RUNNING and bool(door.get("locked")),
		[locked_before, run.get("state")])
	world.queue_free()
	await get_tree().process_frame
	print("  the Endless door: done")


# =============================================================================
# THE DESCENT ASKS READY ONCE, AND SAYS WHAT ITS BARS ARE (0.189.1)
# =============================================================================
# The owner: "at the end of the decent party menu popped up also we need a
# explanation for fury and ward my player friend had no idea about it".

func _test_the_descent_asks_once_and_says_its_bars() -> void:
	section("THE DESCENT (0.189.1): Ready asked on the way in only; Ward and Fury explained on the panel and under the bars")
	const DescentRun := preload("res://src/world/descent/descentrun.gd")
	const Boons := preload("res://src/world/descent/descentboons.gd")
	var made: Array = _descent_room_for_test(_endless_body_script(), true)
	var room: Node2D = made[0]
	var descent: Node = made[1]
	await get_tree().process_frame
	descent.call("_timed_process", 0.05)
	var panel := descent.get("ready_panel") as CanvasLayer
	var asked_first: bool = panel.visible
	panel.call("press")
	descent.call("_timed_process", 0.05)
	var doors: Array = descent.get("doors")
	(doors[0] as Node).emit_signal("walked_in", doors[0])
	var began: bool = int(descent.get("state")) != DescentRun.State.WAITING
	descent.call("_timed_process", 0.05)
	descent.call("_end_run", false)
	descent.call("_timed_process", 0.05)
	descent.call("_timed_process", 0.05)
	check("asked on the way in; after a run, no panel - the gate stays open and the doors with it",
		asked_first and began and int(descent.get("state")) == DescentRun.State.WAITING
		and bool(descent.get("gate_open")) and not panel.visible and bool(descent.call("_doors_open")),
		[asked_first, began, descent.get("gate_open"), panel.visible])
	# ---- the panel's lines ----
	var ward_at: int = DescentRun.READY_KEYS.find("Ward")
	var fury_at: int = DescentRun.READY_KEYS.find("Fury")
	check("the Ready panel says what Ward and Fury are, Fury's number its own",
		ward_at >= 0 and fury_at >= 0 and DescentRun.READY_KEYS.size() == DescentRun.READY_LINES.size()
		and DescentRun.READY_LINES[ward_at] == Boons.WARD_WORDS and DescentRun.READY_LINES[fury_at] == Boons.FURY_WORDS
		and Boons.FURY_WORDS.contains(" %d," % Boons.FURY_NEEDS), [ward_at, fury_at])
	# ---- under the bars ----
	(doors[0] as Node).emit_signal("walked_in", doors[0])
	for i in 3:
		descent.call("_process", DescentRun.FADE_SECONDS)
	Boons.ward_most = 100
	Boons.ward = 50
	var hud: Node = descent.get("hud")
	hud.call("paint")
	await get_tree().process_frame
	hud.call("paint")
	var ward_row := hud.get("ward_row") as Control
	var help := hud.get("bar_help") as Label
	var on_ward: String = str(hud.call("bar_help_for", ward_row.get_global_rect().get_center()))
	var elsewhere: String = str(hud.call("bar_help_for", Vector2(-50, -50)))
	check("the mouse on the Ward bar shows its line under the bars; anywhere else, nothing",
		ward_row.is_visible_in_tree() and on_ward == Boons.WARD_WORDS and elsewhere == "", [on_ward, elsewhere])
	check("  and every click still goes through to the fight: the bars and the line take no mouse",
		ward_row.mouse_filter == Control.MOUSE_FILTER_IGNORE and (hud.get("fury_row") as Control).mouse_filter == Control.MOUSE_FILTER_IGNORE
		and help.mouse_filter == Control.MOUSE_FILTER_IGNORE)
	Boons.clear()
	room.queue_free()
	await get_tree().process_frame
	print("  the Descent's Ready and bars: done")


# =============================================================================
# NO LANDING IN THE BLACK (0.189.1)
# =============================================================================
# The owner: "i teleported to player and i ended up in the black". Town has no
# navigation, so SafeSpot asked only the walls - and the black has none.

func _test_no_landing_in_the_black() -> void:
	section("NO LANDING IN THE BLACK (0.189.1): with no navigation, a landing must be on a ground tile, not water")
	# Its own world: no navigation from any other test, no walls but its own.
	var view := SubViewport.new()
	view.size = Vector2i(64, 64)
	add_child(view)
	var area := Node2D.new()
	view.add_child(area)
	var tiles := TileSet.new()
	tiles.tile_size = Vector2i(32, 32)
	var source := TileSetAtlasSource.new()
	var image := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	source.texture = ImageTexture.create_from_image(image)
	source.texture_region_size = Vector2i(32, 32)
	source.create_tile(Vector2i.ZERO)
	tiles.add_source(source, 0)
	var ground := TileMapLayer.new()
	ground.name = "ground"
	ground.tile_set = tiles
	area.add_child(ground)
	var water := TileMapLayer.new()
	water.name = "water"
	water.tile_set = tiles
	area.add_child(water)
	for x in 10:
		for y in 5:
			ground.set_cell(Vector2i(x, y), 0, Vector2i.ZERO)
	water.set_cell(Vector2i(5, 2), 0, Vector2i.ZERO)
	var world := Node2D.new()
	world.name = "ysortworld"
	area.add_child(world)
	var body := CharacterBody2D.new()
	var shape := CollisionShape2D.new()
	shape.name = "bodyshape"
	var circle := CircleShape2D.new()
	circle.radius = 8.0
	shape.shape = circle
	body.add_child(shape)
	world.add_child(body)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var on_ground := Vector2(80, 80)
	var in_black := Vector2(80, 400)
	var by_edge := Vector2(80, 190)
	var on_water := Vector2(176, 80)
	var kept: Vector2 = SafeSpot.find(body, on_ground, 0)
	var black: Vector2 = SafeSpot.find(body, in_black, 0)
	var edge: Vector2 = SafeSpot.find(body, by_edge, 0)
	var wet: Vector2 = SafeSpot.find(body, on_water, 0)
	var edge_cell: Vector2i = ground.local_to_map(edge) if edge != Vector2.INF else Vector2i(-1, -1)
	var wet_cell: Vector2i = ground.local_to_map(wet) if wet != Vector2.INF else Vector2i(-1, -1)
	check("on the ground, the spot itself; out in the black with no ground near, no spot at all",
		kept == on_ground and black == Vector2.INF, [kept, black])
	check("  just off the edge, the nearest ring spot back on the ground",
		edge != Vector2.INF and ground.get_cell_source_id(edge_cell) != -1, [edge, edge_cell])
	check("  on the water, a spot beside it on dry ground",
		wet != Vector2.INF and wet != on_water and ground.get_cell_source_id(wet_cell) != -1
		and water.get_cell_source_id(wet_cell) == -1, [wet, wet_cell])
	var hud_code: String = _code_only(FileAccess.get_file_as_string("res://src/ui/characterhud.gd"))
	check("an arriving teleport is checked only on the map it lands on: another area's spot is taken as given",
		hud_code.contains("SafeSpot.find(body, spot, 0) if area == AreaRegistry.current_area_id() else spot"))
	view.queue_free()
	await get_tree().process_frame
	print("  no landing in the black: done")


# =============================================================================
# SLIMES MERGE IN A PARTY (0.190.0)
# =============================================================================
# The owner, of the marbled slimes in party runs: "lets get it all done
# improve and upgrade as needed". Two games, then a third, on stand-in links
# that pass "en" as the server does (testrunner_8's), the server saying it
# passes merges ("rm").

func _test_slimes_merge_in_a_party() -> void:
	section("SLIMES MERGE IN A PARTY (0.190.0): the leader's copy merges, every copy makes the same merges, blows and big slimes agree, a late arrival sees the marbles")
	var Run: GDScript = load("res://src/world/endless/endlessrun.gd") as GDScript
	const SwarmScript := preload("res://src/world/endless/swarm.gd")
	const PartyScript := preload("res://src/world/endless/endlessparty.gd")
	var LinkScript := GDScript.new()
	LinkScript.source_code = _party_link_script().source_code \
		+ "var merges_ok: bool = true\nfunc run_merges() -> bool:\n\treturn merges_ok\n"
	LinkScript.reload()
	var la: Node = LinkScript.new()
	var lb: Node = LinkScript.new()
	la.set("me", 1)
	lb.set("me", 2)
	for l in [la, lb]:
		l.set("leader", 1)
		l.set("others", 1)
		add_child(l)
	la.set("peers", [lb])
	lb.set("peers", [la])
	var a: Array = _party_game(Run, la, Vector2(760, 1200))
	var b: Array = _party_game(Run, lb, Vector2(780, 1200))
	await get_tree().process_frame
	await get_tree().process_frame
	la.set("bodies", {2: b[3]})
	lb.set("bodies", {1: a[3]})
	var run_a: Node = a[1]
	var run_b: Node = b[1]
	var party_a: Node = a[2]
	var party_b: Node = b[2]
	var swarm_a: Node = run_a.get("swarm")
	var swarm_b: Node = run_b.get("swarm")
	(b[3] as Node2D).global_position = Vector2(768, 1000)
	_party_frames([a, b], 0.3)
	(a[3] as Node2D).global_position = Vector2(700, 800)
	(b[3] as Node2D).global_position = Vector2(840, 800)
	_party_frames([a, b], 5.0)
	_party_frames([a, b], 2.0)
	check("both games merge as one: merging on, the leader's copy deciding, the other's making what it is told",
		int(run_a.get("state")) == 1 and bool(party_a.call("shares_merges")) and bool(party_b.call("shares_merges"))
		and bool(swarm_a.get("merging")) and bool(swarm_b.get("merging"))
		and bool(swarm_a.get("shared_merges")) and bool(swarm_b.get("shared_merges"))
		and bool(swarm_a.get("merge_decides")) and not bool(swarm_b.get("merge_decides")),
		[run_a.get("state"), party_a.call("shares_merges"), party_b.call("shares_merges")])
	# A land of their own beside the stage's: fire slimes, born on both.
	party_a.call("spawn", 4, PackedVector2Array(), 60, Element.Type.FIRE)
	_party_frames([a, b], 0.3)
	var fire: Array = []
	var plain: Array = []
	var sa: PackedByteArray = swarm_a.get("state")
	var sb: PackedByteArray = swarm_b.get("state")
	var ea: PackedByteArray = swarm_a.get("elem")
	for i in int(swarm_a.get("_high")):
		if sa[i] == 1 and sb[i] == 1:
			if ea[i] == Element.Type.FIRE:
				fire.append(i)
			elif plain.size() < 6 and (swarm_a.get("hp") as PackedFloat32Array)[i] > 10.0:
				plain.append(i)
	var k: int = plain[0]
	var made: bool = bool(swarm_a.call("merge_slimes", k, plain[1])) and bool(swarm_a.call("merge_slimes", k, fire[0])) \
		and bool(swarm_a.call("merge_slimes", k, plain[2]))
	_party_frames([a, b], 0.3)
	check("the leader's merges reach the other copy: the same keeper holds the same slimes, health and lands - marbled on both",
		made and _big_alike(swarm_a, swarm_b, k) and int((swarm_b.get("held") as PackedInt32Array)[k]) == 4
		and (swarm_b.get("mixed") as PackedByteArray)[k] == 1 and _same_swarm(swarm_a, swarm_b).is_empty(),
		[made, _big_of(swarm_a, k), _big_of(swarm_b, k), _same_swarm(swarm_a, swarm_b)])
	# ---- a blow on a big one ----
	var before: float = (swarm_a.get("hp") as PackedFloat32Array)[k]
	var worth: int = int((swarm_b.get("size_x") as PackedFloat32Array)[k])
	swarm_b.call("hurt", k, 5.0)
	_party_frames([a, b], 0.3)
	check("a blow on a big one is told whole - the blow times its size (%d) - and both copies take the same" % worth,
		worth >= 2 and is_equal_approx(before - (swarm_a.get("hp") as PackedFloat32Array)[k], 5.0 * worth)
		and _big_alike(swarm_a, swarm_b, k), [before, _big_of(swarm_a, k), _big_of(swarm_b, k)])
	# ---- a blow and a merge cross on the wire ----
	var x: int = plain[3]
	swarm_a.call("merge_slimes", k, x)
	swarm_b.call("hurt", x, 3.0)
	_party_frames([a, b], 0.3)
	check("  a blow on its way for a slime just merged away goes on to the one that took it in: the copies still agree",
		_big_alike(swarm_a, swarm_b, k) and (swarm_a.get("state") as PackedByteArray)[x] != 1
		and (swarm_b.get("state") as PackedByteArray)[x] != 1, [_big_of(swarm_a, k), _big_of(swarm_b, k)])
	# ---- the leader's word brings a copy back ----
	var hb: PackedFloat32Array = swarm_b.get("hp")
	hb[k] -= 7.0
	swarm_b.set("hp", hb)
	var held_b: PackedInt32Array = swarm_b.get("held")
	held_b[k] += 2
	swarm_b.set("held", held_b)
	swarm_b.set("_clock", 10.0)
	swarm_a.set("_bigs", PackedInt32Array([k]))
	var went_own_way: bool = not _big_alike(swarm_a, swarm_b, k)
	_party_frames([a, b], PartyScript.BIG_EVERY + 0.3)
	check("a copy that went its own way is brought back by the leader's word on its big slimes ('bg')",
		went_own_way and _big_alike(swarm_a, swarm_b, k), [_big_of(swarm_a, k), _big_of(swarm_b, k)])
	swarm_a.call("forget_truths")
	var older: PackedInt32Array = swarm_a.call("big_truths", PartyScript.BIGS_MOST)
	swarm_b.call("hurt", k, 2.0)
	var struck_hp: float = (swarm_b.get("hp") as PackedFloat32Array)[k]
	swarm_b.call("apply_truths", older)
	check("  but not a word from before its own player's blow: that would heal it for a moment",
		is_equal_approx((swarm_b.get("hp") as PackedFloat32Array)[k], struck_hp))
	swarm_b.set("_clock", 20.0)
	_party_frames([a, b], PartyScript.BIG_EVERY + 0.3)
	check("  and once the leader has that blow too, they agree again", _big_alike(swarm_a, swarm_b, k),
		[_big_of(swarm_a, k), _big_of(swarm_b, k)])
	# ---- somebody walks in ----
	var lc: Node = LinkScript.new()
	lc.set("me", 3)
	lc.set("leader", 1)
	lc.set("others", 2)
	add_child(lc)
	la.set("others", 2)
	lb.set("others", 2)
	la.set("peers", [lb, lc])
	lb.set("peers", [la, lc])
	lc.set("peers", [la, lb])
	var c: Array = _party_game(Run, lc, Vector2(768, 1200))
	await get_tree().process_frame
	await get_tree().process_frame
	lc.set("bodies", {1: a[3], 2: b[3]})
	la.set("bodies", {2: b[3], 3: c[3]})
	lb.set("bodies", {1: a[3], 3: c[3]})
	_party_frames([a, b, c], 0.3)
	_party_frames([a, b, c], PartyScript.BIG_EVERY + 0.3)
	var swarm_c: Node = (c[1] as Node).get("swarm")
	check("a game that walks in mid-run gets the big ones as they stand - their count, health and marbles",
		_big_alike(swarm_a, swarm_c, k) and (swarm_c.get("mixed") as PackedByteArray)[k] == 1
		and bool(party_a.call("shares_merges")), [_big_of(swarm_a, k), _big_of(swarm_c, k)])
	# ---- who merges as one ----
	var members: Dictionary = party_a.get("_members")
	var was: Array = members[3]
	members[3] = [1, 0, 0, 0, 1]
	var with_old: bool = bool(party_a.call("shares_merges"))
	run_a.call("_merge_as_party")
	var old_stops: bool = not bool(swarm_a.get("merging")) and not bool(swarm_a.get("shared_merges"))
	members[3] = was
	la.set("merges_ok", false)
	var old_server: bool = bool(party_a.call("shares_merges"))
	la.set("merges_ok", true)
	run_a.call("_merge_as_party")
	check("a game from before (no sixth number in its 'me') or a server that does not pass merges: nobody merges, as before",
		not with_old and old_stops and not old_server and bool(swarm_a.get("merging")), [with_old, old_server])
	for g in [a, b, c]:
		(g[0] as Node).queue_free()
	for l in [la, lb, lc]:
		(l as Node).queue_free()
	await get_tree().process_frame
	print("  slimes merge in a party: done")


func _big_of(swarm: Node, i: int) -> Array:
	"""_test_slimes_merge_in_a_party(): what slot `i` is on one copy."""
	return [(swarm.get("state") as PackedByteArray)[i], (swarm.get("held") as PackedInt32Array)[i],
		snappedf((swarm.get("hp") as PackedFloat32Array)[i], 0.01), (swarm.get("size_x") as PackedFloat32Array)[i],
		swarm.call("mix_of", i)]


func _big_alike(one: Node, other: Node, i: int) -> bool:
	return _big_of(one, i) == _big_of(other, i) and (one.get("state") as PackedByteArray)[i] == 1


# =============================================================================
# GOLD PER KILL, BAG COLOURS AND NO STUCK BAG (0.191.0)
# =============================================================================
# Lord, a player: gold per kill, auto loot, bags that show what is in them; the
# owner: "look deeper into e". A kill's gold goes to the purse, a bag lights
# up in its best piece's colour, and opening a second bag no longer leaves
# the first one stuck "open" for good.
const _LOOT_BAG_SCENE := "res://scene/interactables/lootbag.tscn"
const _LOOT_PANEL_SCENE := "res://scene/ui/lootbag/lootbaginventory.tscn"


func _first_item_of_tier(tier: int) -> String:
	for data in ItemRegistry.get_all_items():
		if int(data.tier) == tier and data.type != ItemData.Type.CURRENCY and data.type != ItemData.Type.PET:
			return data.item_id
	return ""


func _test_kill_gold_and_bags() -> void:
	section("GOLD PER KILL, BAG COLOURS, NO STUCK BAG (0.191.0)")
	var holder := Node2D.new()
	add_child(holder)
	var hud_script := GDScript.new()
	hud_script.source_code = ("extends CanvasLayer\nvar lootbag_panel: Node = null\n"
		+ "func open_lootbag(bag: Node, player: Node) -> void:\n\tlootbag_panel.open_for_bag(bag, player)\n")
	hud_script.reload()
	var hud: CanvasLayer = hud_script.new()
	hud.add_to_group("hud")
	holder.add_child(hud)
	var panel: Node = (load(_LOOT_PANEL_SCENE) as PackedScene).instantiate()
	hud.add_child(panel)
	hud.set("lootbag_panel", panel)
	var who := CharacterBody2D.new()
	holder.add_child(who)
	var common: String = _first_item_of_tier(1)
	var jade: String = _first_item_of_tier(2)
	var epic: String = _first_item_of_tier(4)
	var bags: Array = []
	for i in 3:
		var bag: Node = (load(_LOOT_BAG_SCENE) as PackedScene).instantiate()
		bag.position = Vector2(4000 + i * 10, 4000)
		holder.add_child(bag)
		bag.set_bag_id("test-bag-%d" % i)
		bag.set_contents([{"item_id": [common, jade, epic][i], "quantity": 1}])
		bags.append(bag)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var a: Node = bags[0]
	var b: Node = bags[1]
	for bag in bags:
		bag.set("_player_nearby", who)
	a.call("_try_open")
	var opened_a: bool = bool(a.get("_is_open")) and bool(panel.call("showing", a))
	b.call("_try_open")
	var timer: Timer = a.get("despawn_timer") as Timer
	check("E by a second bag: the window shows it, and the first is told - closed, its timer running again",
		opened_a and bool(panel.call("showing", b)) and not bool(a.get("_is_open"))
		and (timer == null or not timer.paused), [opened_a, a.get("_is_open"), timer.paused if timer else null])
	panel.call("close_panel")
	# What E does by a bag (lootbag.gd _process): an "open" bag takes all from
	# the window, a closed one opens it. Both must be closed once it is shut.
	var both_closed: bool = not bool(a.get("_is_open")) and not bool(b.get("_is_open"))
	a.call("_try_open")
	check("  so E on the first bag opens it again, rather than taking from a window showing another",
		both_closed and bool(a.get("_is_open")) and bool(panel.call("showing", a)), [both_closed, a.get("_is_open")])
	panel.call("close_panel")

	var lit := func(bag: Node, part: String) -> bool:
		var glow: Node = bag.get_node_or_null("rareglow")
		if glow == null or not (glow as CanvasItem).visible:
			return false
		var piece: CanvasItem = glow.get_node_or_null(part) as CanvasItem
		return piece != null and piece.visible
	check("bag colours: a common bag stays plain", common != "" and not lit.call(a, "pool"), common)
	var pool_b: Sprite2D = b.get_node_or_null("rareglow/pool") as Sprite2D
	var jade_colour: Color = GameConstants.rarity_colour(2)
	check("  an uncommon bag has its pool of light in jade, and no pillar",
		jade != "" and lit.call(b, "pool") and not lit.call(b, "pillar") and pool_b != null
		and ((pool_b.texture as GradientTexture2D).gradient.get_color(0) as Color).is_equal_approx(
			Color(jade_colour, (pool_b.texture as GradientTexture2D).gradient.get_color(0).a)), jade)
	check("  an epic bag keeps its pillar as well", epic != "" and lit.call(bags[2], "pool")
		and lit.call(bags[2], "pillar"), epic)

	# THE KILL'S GOLD: the purse set to the server's figure, said once for a handful.
	var spender_script := GDScript.new()
	spender_script.source_code = ("extends Node2D\nvar gold: int = 0\nvar said: Array = []\n"
		+ "func set_gold(total: int) -> void:\n\tgold = total\n"
		+ "func add_gold(amount: int) -> void:\n\tgold += amount\n"
		+ "func show_notice(text: String) -> void:\n\tsaid.append(text)\n")
	spender_script.reload()
	var spender: Node2D = spender_script.new()
	spender.add_to_group("player")
	holder.add_child(spender)
	var combat: Node = get_node_or_null("/root/Combat")
	var applied: bool = combat != null and combat.has_method("_apply_gold")
	if applied:
		combat.call("_apply_gold", spender, {"gold": 12, "purse": 512})
		combat.call("_apply_gold", spender, {"gold": 30, "purse": 542})
		combat.call("_apply_gold", spender, {"gold": 0})
		await get_tree().create_timer(0.45).timeout
	check("a kill's gold: the purse is the server's figure, and two kills together say one \"+42 gold\"",
		applied and spender.get("gold") == 542 and spender.get("said") == ["+42 gold"],
		[applied, spender.get("gold"), spender.get("said")])
	spender.remove_from_group("player")
	holder.queue_free()
	await get_tree().process_frame
	print("  gold per kill and bags: done")


# LANDING BY THE PORTAL (0.191.0): every arrival in town lands on the path just
# below the field portal, clear of its doorway and on dry ground; a brand-new
# character still starts where the town's story begins.
func _test_town_arrivals_land_by_the_portal() -> void:
	section("TOWN ARRIVALS LAND BY THE FIELD PORTAL (0.191.0)")
	var town: Node = (load("res://scene/elusion.tscn") as PackedScene).instantiate()
	var start: Node2D = town.get_node_or_null("playerspawn") as Node2D
	var by_portal: Node2D = town.get_node_or_null("portalarrival") as Node2D
	var door: CollisionShape2D = town.get_node_or_null("ysortworld/interactables/leavetown/collisionshape2d") as CollisionShape2D
	var ground: TileMapLayer = town.get_node_or_null("ground") as TileMapLayer
	var water: TileMapLayer = town.get_node_or_null("water") as TileMapLayer
	var script: GDScript = load("res://src/world/elusion.gd") as GDScript
	var landed: Vector2 = Vector2.INF
	var door_box := Rect2()
	if by_portal != null and door != null:
		landed = by_portal.position
		var leave: Node2D = door.get_parent() as Node2D
		var size: Vector2 = (door.shape as RectangleShape2D).size * door.scale
		door_box = Rect2(leave.position + door.position - size / 2.0, size)
	var cell: Vector2i = ground.local_to_map(landed) if ground != null and landed != Vector2.INF else Vector2i.ZERO
	check("the landing is beside the portal (under 100 px), clear of its doorway by a body's width, on dry ground",
		landed != Vector2.INF and landed.distance_to(door_box.get_center()) < 100.0
		and not door_box.grow(16.0).has_point(landed)
		and ground.get_cell_source_id(cell) != -1 and (water == null or water.get_cell_source_id(cell) == -1),
		[landed, door_box])
	var veteran := {"level": 7, "xp": 300}
	var newcomer := {"level": 1, "xp": 0}
	check("  a character with any XP lands there; a brand-new one starts at the start, as does no slot at all",
		start != null and script.arrival_spot(start, by_portal, veteran) == by_portal.global_position
		and script.arrival_spot(start, by_portal, newcomer) == start.global_position
		and script.arrival_spot(start, by_portal, null) == start.global_position
		and script.arrival_spot(start, null, veteran) == start.global_position)
	town.free()


# =============================================================================
# THE DIFFICULTY DIALS (0.192.0)
# =============================================================================
# The owner: "i should be able to increase difficulty freely and make the tests
# into real enemies so i do not have to place many enemies i could place 1 and
# get the same result by upping to desired difficulty".
const _DialTab := preload("res://src/ui/owner/dialtab.gd")


func _test_the_difficulty_dials() -> void:
	section("THE DIFFICULTY DIALS (0.192.0): more of each placed monster, and tougher ones, an area at a time")
	const SwellScript := preload("res://src/world/swell.gd")
	var now: int = int(Time.get_unix_time_from_system())
	# ---- what the server says ----
	Lands.apply({"element": 0, "now": now, "dials": {"field": {"more": 4, "tougher": 50, "since": now - 100},
		"elusion": {"more": 99, "tougher": 999, "since": now - 100}, "town": {"more": 3, "tougher": 0, "since": now},
		"junk": "lots"}})
	check("the poll's dials, acted on once settled: the Field 4x and half again as tough; too much held to 16x and 300%",
		Lands.more_for("field") == 4 and is_equal_approx(Lands.tougher_for("field"), 1.5)
		and Lands.more_for("elusion") == 16 and is_equal_approx(Lands.tougher_for("elusion"), 4.0)
		and Lands.more_for("bigfield") == 1 and is_equal_approx(Lands.tougher_for("bigfield"), 1.0),
		[Lands.dials])
	check("  one just changed waits until the server's books have heard it (%d s)" % Lands.DIAL_SETTLE_SECONDS,
		Lands.more_for("town") == 1 and Lands.dial_waiting("town") > 0 and Lands.dials.has("town"))
	var heard: Array = [0]
	var on_change := func() -> void: heard[0] += 1
	Lands.changed.connect(on_change)
	Lands.apply({"element": 0, "now": now + Lands.DIAL_SETTLE_SECONDS + 1, "dials": {
		"field": {"more": 4, "tougher": 50, "since": now - 100}, "elusion": {"more": 99, "tougher": 999, "since": now - 100},
		"town": {"more": 3, "tougher": 0, "since": now}}})
	Lands.changed.disconnect(on_change)
	check("  and the poll that finds it settled says so (Lands.changed), so standing monsters act on it",
		heard[0] == 1 and Lands.more_for("town") == 3, [heard[0], Lands.more_for("town")])
	Lands.clear()
	check("  logged out: none", Lands.dials.is_empty() and Lands.more_for("field") == 1)

	# ---- more of each, in any area ----
	var area := Node2D.new()
	area.scene_file_path = "res://scene/field.tscn"
	add_child(area)
	var floor_region := NavigationRegion2D.new()
	var floor_shape := NavigationPolygon.new()
	floor_shape.vertices = PackedVector2Array([Vector2(0, 0), Vector2(1400, 0), Vector2(1400, 900), Vector2(0, 900)])
	floor_shape.add_polygon(PackedInt32Array([0, 1, 2, 3]))
	floor_region.navigation_polygon = floor_shape
	area.add_child(floor_region)
	var holder := Node2D.new()
	holder.name = "enemies"
	area.add_child(holder)
	var placed := {"fire": ["res://scene/enemy/firesprite.tscn", Vector2(300, 400)],
		"water": ["res://scene/enemy/watersprite.tscn", Vector2(700, 400)],
		"boss": ["res://scene/enemy/lightboss.tscn", Vector2(1100, 400)]}
	for key in placed:
		var one: Node2D = (load(placed[key][0]) as PackedScene).instantiate() as Node2D
		one.position = placed[key][1]
		one.set_meta(&"net_origin", "ysortworld/enemies/%s_001" % key)
		holder.add_child(one)
	var dial: Array = [3]
	var swell: Node = SwellScript.add_to(area)
	swell.set("land_now", func() -> int: return 0)
	swell.set("more_now", func() -> int: return dial[0])
	swell.set("authority_now", func() -> bool: return true)
	swell.set("wait_override", 0.2)
	(swell.get("_timer") as Timer).stop()
	var nav_map: RID = area.get_world_2d().navigation_map
	for i in 120:
		if NavigationServer2D.map_get_closest_point(nav_map, Vector2(330, 400)).distance_to(Vector2(330, 400)) < 1.0:
			break
		await get_tree().physics_frame
	await swell.call("check")
	await get_tree().process_frame
	var origins: Array = []
	for e in holder.get_children():
		if SwellScript.is_swell(e) and not e.is_queued_for_deletion():
			origins.append(str(e.get_meta(&"net_origin", "")))
	origins.sort()
	check("the Field at 3x, nothing stirring: two more of each placed monster beside it - and none of the boss",
		origins == ["ysortworld/enemies/fire_001#swell1", "ysortworld/enemies/fire_001#swell2",
			"ysortworld/enemies/water_001#swell1", "ysortworld/enemies/water_001#swell2"], origins)
	dial[0] = 1
	await swell.call("check")
	await get_tree().process_frame
	check("  turned back to 1x: they go once out of a fight", int(swell.call("copy_count")) == 0,
		swell.call("copy_count"))
	area.queue_free()
	await get_tree().process_frame

	# ---- tougher ----
	var here: String = AreaRegistry.current_area_id()
	Lands.apply({"element": 0, "now": now, "dials": {here: {"more": 1, "tougher": 100, "since": now - 100}}})
	var sprite: Node2D = (load("res://scene/enemy/firesprite.tscn") as PackedScene).instantiate() as Node2D
	sprite.position = Vector2(-5000, -5000)
	add_child(sprite)
	await get_tree().process_frame
	var catalogue: int = int((sprite.get("enemy_data") as Resource).get("max_hp"))
	var born: int = int(sprite.get("max_hp"))
	sprite.set("hp", born - 10)
	Lands.apply({"element": 0, "now": now, "dials": {here: {"more": 1, "tougher": 200, "since": now - 100}}})
	check("100% tougher here: born with twice its health; turned up to 200% while it stands, three times - the damage it took kept",
		born == catalogue * 2 and int(sprite.get("max_hp")) == catalogue * 3 and int(sprite.get("hp")) == catalogue * 3 - 10,
		[catalogue, born, sprite.get("max_hp"), sprite.get("hp")])
	Lands.apply({"element": 0, "now": now, "dials": {}})
	check("  turned down: never lowered while it stands (the server's books count what it was told)",
		int(sprite.get("max_hp")) == catalogue * 3)
	sprite.queue_free()
	Lands.clear()
	check("  and its hits on a player land that much harder (Player.damage_taken())",
		_func_body(_code_src("res://src/characters/player.gd"), "func damage_taken(").contains("Lands.tougher_here()"))

	# ---- the GM panel's Difficulty tab ----
	var tab: VBoxContainer = _DialTab.new()
	add_child(tab)
	var server := {"dials": [{"area": "bigfield", "placed": 536, "top": 1, "more": 1, "tougher": 0},
		{"area": "field", "placed": 27, "top": 16, "more": 1, "tougher": 0}], "dial_limits": {"drawn": 640}}
	var sent: Array = []
	tab.set("fetch", func(_path: String) -> Dictionary: return {"ok": true, "status": 200, "data": server})
	var fake_send := func(path: String, body: Dictionary) -> Dictionary:
		sent.append([path, body])
		var after: Dictionary = server.duplicate(true)
		for row in after["dials"]:
			if row["area"] == body["area"]:
				row["more"] = body["more"]
				row["tougher"] = body["tougher"]
		return {"ok": true, "status": 200, "data": after}
	tab.set("send", fake_send)
	await tab.call("refresh")
	var rows: Dictionary = tab.get("rows")
	check("the Difficulty tab: a row for each area, the Big Field's More shut (no room), the Field's up to 16x",
		rows.size() == 2 and not (rows["bigfield"]["more"] as SpinBox).editable
		and (rows["field"]["more"] as SpinBox).editable and int((rows["field"]["more"] as SpinBox).max_value) == 16,
		rows.keys())
	(rows["field"]["more"] as SpinBox).value = 8
	(rows["field"]["tougher"] as SpinBox).value = 50
	await tab.call("save")
	check("  Save sends the area that changed, and says so",
		sent == [[_DialTab.SET_PATH, {"area": "field", "more": 8, "tougher": 50}]]
		and str((tab.get("say_label") as Label).text).begins_with("Saved: Field 8x, 50% tougher."),
		[sent, (tab.get("say_label") as Label).text])
	tab.queue_free()
	await get_tree().process_frame
	print("  the difficulty dials: done")


# =============================================================================
# THE BIG FIELD TRIMMED, ONE LAND AN AREA, ON THE MAP (0.193.0)
# =============================================================================
# The owner: "first i need to trim the large field by getting rid of all the
# small boxs around the map", then "apply elements to each of those land and
# keep elemental monsters in those areas color mark it on the map or label
# them as areas", "earth dousnt need two areas" - the arena the skeletons'.
func _test_the_lands_on_the_map() -> void:
	section("THE BIG FIELD (0.193.0): no pad ring, one land an area, each tinted and named on the map")
	var plan: Variant = JSON.parse_string(FileAccess.get_file_as_string(BIG_FIELD_BUILD))
	var rooms: Array = (plan as Dictionary).get("rooms", []) if plan is Dictionary else []
	var pads: Array = rooms.filter(func(r: Dictionary) -> bool: return str(r.get("kind", "")) == "pad")
	check("the plan has no pads round the edge", not rooms.is_empty() and pads.is_empty(), pads.size())
	var area: Node = (load(BIG_FIELD) as PackedScene).instantiate()
	var lands: Array = WorldMap.lands_of(area)
	var named: Dictionary = {}
	for land in lands:
		named[str(land["name"])] = int(land["element"])
	check("the scene keeps nine areas for the map, each its land's element - the Crypt and the Arena the skeletons'",
		named == {"Light": Element.Type.LIGHT, "Wind": Element.Type.WIND, "Ice": Element.Type.ICE,
			"Water": Element.Type.WATER, "Earth": Element.Type.EARTH, "Fire": Element.Type.FIRE,
			"Dark": Element.Type.DARK, "Crypt": Element.Type.NONE, "Arena": Element.Type.NONE}, named)
	# Every monster stands in an area of its own land.
	var stray: Array = []
	for enemy in area.get_node("ysortworld/enemies").get_children():
		var at: Vector2 = (enemy as Node2D).position
		var land: String = str(enemy.name).get_slice("_", 0)
		var want: int = Element.Type.NONE if land == "plain" else int(WorldMap.LAND_ELEMENTS.get(land, -1))
		var inside: bool = false
		for l in lands:
			for r in l["rects"]:
				if (r as Rect2).has_point(at) and int(l["element"]) == want:
					inside = true
		if not inside:
			stray.append(enemy.name)
	check("every monster stands inside an area of its own land on the map", stray.is_empty(), stray.slice(0, 4))
	area.free()
	check("the map screen draws them, under the pins (mapscreen.gd _draw_lands())",
		_func_body(_code_src("res://src/ui/menus/mapscreen.gd"), "func _draw_markers(").contains("_draw_lands()"))
	var words: Array = []
	for element in [Element.Type.LIGHT, Element.Type.WIND, Element.Type.ICE, Element.Type.WATER]:
		words.append(str(Lands.WINGS[element][2]))
	check("the stirring lands' line names the area: the Courts' plazas and halls, the Chasm's north and south banks",
		words == ["the Courts' plazas", "the Courts' halls", "the Chasm's north bank", "the Chasm's south bank"], words)
	print("  the lands on the map: done")


# =============================================================================
# THE DIFFICULTY COUNTDOWN (0.194.0)
# =============================================================================
# The owner: "need a countdown global for enemy change in difficulty".
func _test_the_difficulty_countdown() -> void:
	section("THE DIFFICULTY COUNTDOWN (0.194.0): a minute everyone sees, the monsters as they were until it lands")
	var now: int = int(Time.get_unix_time_from_system())
	Lands.clear()
	Lands.apply({"element": 0, "now": now, "dials": {
		"field": {"more": 4, "tougher": 150, "since": now - 5, "lands": now + 55, "from": {"more": 2, "tougher": 50}},
		"bigfield": {"more": 1, "tougher": 0, "since": now - 30, "lands": now + 30, "from": {"more": 1, "tougher": 100}},
		"elusion": {"more": 3, "tougher": 0, "since": now - 100, "lands": now - 40}}})
	check("while it counts down the monsters stay as they were: the Field 2x and 50% tougher, the Big Field 100%",
		Lands.more_for("field") == 2 and is_equal_approx(Lands.tougher_for("field"), 1.5)
		and Lands.more_for("bigfield") == 1 and is_equal_approx(Lands.tougher_for("bigfield"), 2.0)
		and Lands.more_for("elusion") == 3, [Lands.dials])
	var running: Array[Dictionary] = Lands.countdowns()
	check("  two count down, the soonest first; the one that landed counts nothing",
		running.size() == 2 and running[0]["area"] == "bigfield" and running[1]["area"] == "field"
		and Lands.dial_waiting("field") == 55 and Lands.dial_waiting("elusion") == 0, running)
	var harder: String = Lands.countdown_line(running[1], "Field")
	var easier: String = Lands.countdown_line(running[0], "Big Field")
	check("  the line at the top: '%s' / '%s'" % [harder, easier],
		harder == "Field gets harder in 0:55 - x4 monsters, 150% tougher"
		and easier == "Big Field gets easier in 0:30 - back to normal")
	var both: Dictionary = {"area": "field", "seconds": 61, "more": 4, "tougher": 0, "from_more": 1, "from_tougher": 50}
	check("  more monsters but less tough: it 'changes' - '%s'" % Lands.countdown_line(both, "Field"),
		Lands.dial_way(both) == 0 and Lands.countdown_line(both, "Field") == "Field changes in 1:01 - x4 monsters")
	check("  and the banner when it lands",
		Lands.landed_banner(running[1], "Field") == PackedStringArray(["FIELD GROWS HARDER", "Now: x4 monsters, 150% tougher."])
		and Lands.landed_banner(running[0], "Big Field") == PackedStringArray(["BIG FIELD GROWS EASIER", "Its monsters are back to normal."]))
	# A server before 0.194.0 says no "lands" and no "from": a minute after
	# "since", plain until then.
	Lands.apply({"element": 0, "now": now, "dials": {"field": {"more": 4, "tougher": 0, "since": now - 10}}})
	check("  a server that says only \"since\": it lands a minute after, plain until then",
		Lands.more_for("field") == 1 and Lands.dial_waiting("field") == Lands.DIAL_SETTLE_SECONDS - 10
		and Lands.DIAL_SETTLE_SECONDS == 60)

	# ---- on every player's screen ----
	Lands.clear()
	var hud: Node = (load("res://scene/ui/characterhud.tscn") as PackedScene).instantiate()
	add_child(hud)
	await get_tree().process_frame
	Lands.apply({"element": 0, "now": now, "dials": {
		"field": {"more": 4, "tougher": 150, "since": now - 5, "lands": now + 55, "from": {"more": 2, "tougher": 50}}}})
	hud.call("_paint_dial_countdown")
	var states: Dictionary = hud.get("_status_states")
	var said: String = str((states.get("dials", {}) as Dictionary).get("text", ""))
	var order: Array = hud.get("STATUS_PRIORITY")
	check("the HUD's strip counts it down - '%s' - last, under anything wrong" % said,
		said.begins_with("Field gets harder in 0:5") and said.ends_with("x4 monsters, 150% tougher")
		and order.back() == "dials", [said, order])
	var heard: Array = [0]
	var on_change := func() -> void: heard[0] += 1
	Lands.changed.connect(on_change)
	# A minute on: the HUD's clock finds it over, before any poll.
	Lands.set("_clock_offset", int(Lands.get("_clock_offset")) + 56)
	hud.call("_paint_dial_countdown")
	Lands.changed.disconnect(on_change)
	var banner: Variant = hud.get("mythic_banner")
	var shown: Array = []
	if is_instance_valid(banner) and banner is Node:
		for label in (banner as Node).find_children("*", "Label", true, false):
			shown.append((label as Label).text)
	states = hud.get("_status_states")
	check("  when it runs out, on the HUD's clock: the monsters act on it at once (Lands.changed), the strip "
		+ "clears and everyone gets the banner",
		heard[0] == 1 and Lands.more_for("field") == 4 and is_equal_approx(Lands.tougher_for("field"), 2.5)
		and not states.has("dials") and shown.has("FIELD GROWS HARDER"), [heard[0], states.keys(), shown])
	# One the owner puts back before it lands says nothing when it stops.
	if is_instance_valid(banner) and banner is Node:
		(banner as Node).free()
	hud.set("mythic_banner", null)
	Lands.apply({"element": 0, "now": now, "dials": {
		"field": {"more": 6, "tougher": 150, "since": now, "lands": now + 60, "from": {"more": 4, "tougher": 150}}}})
	hud.call("_paint_dial_countdown")
	Lands.apply({"element": 0, "now": now + 20, "dials": {
		"field": {"more": 4, "tougher": 150, "since": now + 20, "lands": now + 80, "from": {"more": 4, "tougher": 150}}}})
	hud.call("_paint_dial_countdown")
	banner = hud.get("mythic_banner")
	check("  and a countdown the owner put back as it was stops, with no banner",
		not (hud.get("_status_states") as Dictionary).has("dials")
		and not is_instance_valid(banner), hud.get("_status_states"))
	hud.queue_free()
	Lands.clear()
	await get_tree().process_frame
	check("the GM panel's Difficulty tab says it: a one-minute countdown", _DialTab.ARRIVES.contains("one-minute countdown"))
	print("  the difficulty countdown: done")


# =============================================================================
# THE BACK CORNERS DRAWN IN ORDER (0.194.0)
# =============================================================================
# The owner, with a picture of his warrior hidden behind a corner of the Big
# Field but for his feet: "also all the corner pieces are messed up". A back
# corner piece is placed 8 px below its wall's foot (its column goes down
# that far), and the game draws by that point - so a player against the wall
# at a corner was drawn behind it. Its picture now stands at the wall's
# foot, drawn where it was.
func _test_the_back_corners_draw_in_order() -> void:
	section("THE BACK CORNERS (0.194.0): drawn in order with their wall, so a player against one is in front")
	for kind in ["wallcornerbackleft", "wallcornerbackright"]:
		var piece: Node2D = (load("res://scene/crypt/%s.tscn" % kind) as PackedScene).instantiate() as Node2D
		var art: Sprite2D = piece.get_node("sprite") as Sprite2D
		check("%s: its picture sorts at the wall's foot (8 px above where it is placed), drawn where it was" % kind,
			piece.y_sort_enabled and is_equal_approx(art.position.y, -8.0)
			and is_equal_approx(art.position.y + art.offset.y, -18.0), [piece.y_sort_enabled, art.position, art.offset])
		piece.free()
	var area: Node = (load(BIG_FIELD) as PackedScene).instantiate()
	var corners: int = 0
	var wrong: Array = []
	var feet: Dictionary = {}
	for sprite in area.find_children("*", "Sprite2D", true, false):
		var kind: String = str((sprite as Node).get_meta(&"piece", ""))
		if kind.begins_with("wallrun") or kind == "pillar":
			feet[roundi((sprite as Sprite2D).position.y)] = true
	for sprite in area.find_children("*", "Sprite2D", true, false):
		var kind: String = str((sprite as Node).get_meta(&"piece", ""))
		if not kind.begins_with("wallcornerback"):
			continue
		corners += 1
		var picture := sprite as Sprite2D
		if not is_equal_approx(picture.offset.y, -10.0) or not feet.has(roundi(picture.position.y)):
			wrong.append("%s %s" % [kind, picture.position])
	area.free()
	check("  the Big Field's %d back corners, rebuilt: each sorts at the foot of a back wall" % corners,
		corners == 150 and wrong.is_empty(), wrong.slice(0, 4))
	print("  the back corners: done")


# =============================================================================
# THE BIG FIELD'S FLOOR DRESSED (0.194.0)
# =============================================================================
# The owner: "i need some floor decor in big field", and of a first try "less
# clutter".
func _test_the_big_field_floor_dressed() -> void:
	section("THE BIG FIELD'S FLOOR (0.194.0): small things walked over, each land its own, and dirt in the floor")
	const Chunks := preload("res://src/world/propchunks.gd")
	const Build := preload("res://src/tools/buildbigfield.gd")
	const Floor := preload("res://src/world/groundchunks.gd")
	var plan: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(BIG_FIELD_BUILD))
	var wanted: Array = plan.get("floordecor", [])
	var patches: Array = plan.get("dirt", [])
	check("the plan has %d pieces and %d dirt patches - about one piece for 35 cells of clear floor, not a clutter"
		% [wanted.size(), patches.size()], wanted.size() > 1000 and wanted.size() < 3000 and patches.size() > 50)
	var area: Node = (load(BIG_FIELD) as PackedScene).instantiate()
	var flat: Node2D = area.get_node_or_null("floordecor") as Node2D
	var ground: Node2D = area.get_node("ground") as Node2D
	check("  a layer of its own, just over the floor and under everything that stands, not y-sorted",
		flat != null and flat.z_index == Build.FLOOR_DECOR_Z and flat.z_index > ground.z_index and flat.z_index < 0
		and not flat.y_sort_enabled)
	var pictures: Array = []
	var wrong_chunks: Array = []
	for chunk in (flat.get_children() if flat != null else []):
		if not chunk.is_in_group(Chunks.GROUP) or not chunk.has_meta(Chunks.REACH) or (chunk as Node2D).y_sort_enabled:
			wrong_chunks.append(chunk.name)
		pictures.append_array(chunk.get_children())
	check("  every piece in a chunk PropChunks shows near the view (flat, not y-sorted): %d pictures" % pictures.size(),
		wrong_chunks.is_empty() and pictures.size() == wanted.size(), wrong_chunks.slice(0, 3))
	var solid: Array = []
	var kinds: Dictionary = {}
	for picture in pictures:
		var kind: String = str((picture as Node).get_meta(&"piece", ""))
		kinds[kind] = true
	for kind in kinds:
		var model: Node = (load("res://scene/crypt/%s.tscn" % kind) as PackedScene).instantiate()
		if model.get_node_or_null("body") != null or not model.find_children("*", "Light2D", true, false).is_empty():
			solid.append(kind)
		model.free()
	check("  all of it walked over: no piece blocks or lights (%s)" % ", ".join(kinds.keys()), solid.is_empty() and kinds.size() >= 6, solid)
	# Each land its own.
	var bones: Array = ["bones", "bone", "bonefragment", "skullsmall", "skullbones", "ribcage"]
	var stone: Array = ["rubble1", "rubble2", "rubble3", "rubble6", "dirtpile1", "dirtpile2", "dirtpile3", "rockcluster3"]
	var astray: Array = []
	for land in WorldMap.lands_of(area):
		var allowed: Array = bones if str(land["name"]) in ["Crypt", "Arena"] else (stone if str(land["name"]) == "Earth" else [])
		if allowed.is_empty():
			continue
		for picture in pictures:
			var at: Vector2 = (picture as Node2D).position
			for r in land["rects"]:
				if (r as Rect2).has_point(at) and not allowed.has(str(picture.get_meta(&"piece", ""))):
					astray.append("%s in %s" % [picture.get_meta(&"piece", ""), land["name"]])
	check("  each land its own: bones in the Crypt and the Arena, rocks, rubble and dirt in Earth", astray.is_empty(), astray.slice(0, 4))
	# Clear of where people stand and arrive.
	var crowded: Array = []
	var marks: Array = [_vec_of(plan["arrival"]), _vec_of(plan["ladder"])]
	for stone_at in (plan["waystones"] as Dictionary).values():
		marks.append(_vec_of(stone_at))
	for picture in pictures:
		for mark in marks:
			if (picture as Node2D).position.distance_to(mark) < 64.0:
				crowded.append("%s at %s" % [picture.get_meta(&"piece", ""), (picture as Node2D).position])
	check("  none within four tiles of the arrival, a waystone or the ladder", crowded.is_empty(), crowded.slice(0, 3))
	# The dirt, painted into the floor itself.
	var kept: TileMapLayer = Floor.whole(area.get_node("ground") as TileMapLayer)
	var wrong_dirt: Array = []
	for patch in patches:
		var x: int = int(patch[0])
		var y: int = int(patch[1])
		var w: int = int(patch[2])
		var h: int = int(patch[3])
		for cell in [Vector2i(x - 1, y - 1), Vector2i(x, y), Vector2i(x + w - 1, y + h - 1), Vector2i(x + w, y + h)]:
			if kept.get_cell_atlas_coords(cell) != Build.dirt_cell(x, y, w, h, cell):
				wrong_dirt.append([patch, cell, kept.get_cell_atlas_coords(cell)])
	kept.free()
	check("  every dirt patch in the floor in the tileset's own dirt, its ring of stone round it",
		wrong_dirt.is_empty() and Build.dirt_cell(10, 10, 4, 3, Vector2i(9, 9)) == Vector2i(0, 8)
		and Build.dirt_cell(10, 10, 4, 3, Vector2i(10, 10)) == Vector2i(1, 9)
		and Build.dirt_cell(10, 10, 4, 3, Vector2i(14, 13)) == Vector2i(5, 13), wrong_dirt.slice(0, 2))
	area.free()
	print("  the Big Field's floor dressed: done")


func _vec_of(value: Variant) -> Vector2:
	return Vector2(float(value[0]), float(value[1])) if value is Array and (value as Array).size() >= 2 else Vector2.INF


# 0.194.1. The town's big tree is drawn in tiles, and its top stands past the
# water's edge. The backdrop puts grey under every tile any layer draws, so a
# grey box stood in the black behind the crown. The tree's layer says it is
# not floor (mapbackdrop.gd NOT_FLOOR); the floor under the rest of it is
# covered by the floor's own cells.
func _test_the_town_tree_has_black_behind_it() -> void:
	section("THE TOWN'S BIG TREE - black behind its crown, not a grey box")
	const Backdrop := preload("res://src/world/mapbackdrop.gd")
	var town: Node = (load("res://scene/elusion.tscn") as PackedScene).instantiate()
	var tree: Node2D = town.get_node("ysortworld/props/largetree") as Node2D
	var layer: TileMapLayer = tree.get_node("largetreepysics0") as TileMapLayer
	var cover: Array[Rect2] = Backdrop.cover(town)
	var to_town: Transform2D = tree.transform * layer.transform
	var crown: Array = [to_town * layer.map_to_local(Vector2i(-1, -3)), to_town * layer.map_to_local(Vector2i(0, -3))]
	var trunk: Vector2 = to_town * layer.map_to_local(Vector2i(0, 0))
	var covered := func(at: Vector2) -> bool:
		return cover.any(func(r: Rect2) -> bool: return r.has_point(at))
	check("the two cells at the top of the tree have black behind them, not grey (%s)" % [crown],
		not covered.call(crown[0]) and not covered.call(crown[1]), crown)
	check("  the grass by its trunk and the water are still grey underneath, as every floor is",
		covered.call(trunk) and covered.call(Vector2(-300, 500)), [trunk])
	check("  the tree is still solid: its layer keeps its 8 tiles and its collision, only marked not floor",
		layer.has_meta(Backdrop.NOT_FLOOR) and layer.get_used_cells().size() == 8
		and layer.tile_set.get_physics_layers_count() >= 1, [layer.get_used_cells().size()])
	town.free()


# 0.194.2. The owner, on the mage in the Descent: "why douse character look
# like its floating?" The ward's gold ring sat 12 px under every class's
# origin - the warrior's feet only. Now each class's own feet, the spot its
# aim ring already uses (aim_ring_feet()).
func _test_the_ward_ring_at_each_class_feet() -> void:
	section("THE WARD'S RING - round each class's own feet, so nobody floats over it")
	const Run := preload("res://src/world/descent/descentrun.gd")
	var spots: Dictionary = {}
	var wrong: Array = []
	for c in ["warrior", "mage", "healer", "tank"]:
		var body: Node2D = (load("res://scene/characters/%s.tscn" % c) as PackedScene).instantiate() as Node2D
		var at: Vector2 = Run.ward_ring_at(body)
		spots[c] = at
		if not body.has_method("aim_ring_feet") or at != body.call("aim_ring_feet"):
			wrong.append(c)
		body.free()
	check("each class's ring is where it says its feet are: %s" % [spots], wrong.is_empty(), wrong)
	check("  the mage and the healer stand on theirs, not 13 px above it; the tank's is up at its soles",
		absf(float(spots["mage"].y)) <= 2.0 and absf(float(spots["healer"].y)) <= 2.0
		and float(spots["tank"].y) < -10.0, spots)
	check("  the warrior's is where it always was, and a body that says nothing gets the old spot",
		absf(float(spots["warrior"].y) - Run.WARD_RING_AT.y) <= 1.0 and Run.ward_ring_at(null) == Run.WARD_RING_AT
		and _code_src("res://src/world/descent/descentrun.gd").contains("_ward_ring.position = ward_ring_at(player)"),
		[spots["warrior"]])


# 0.194.3. The owner's readout from the warrior's Descent after floor 6:
# drawing hitches as the keeper cast and its volleys came. Measured in the
# container on floor 7's keeper, candles on or off drew the same; what changed
# mid-fight was the batches' slots, each new number a stall in the browser
# (meshring.gd, THE COUNT DRAWN IS THE STALL). Now every size is drawn once,
# blank, as the area arrives.
func _test_batches_warm_every_size() -> void:
	section("EVERY SIZE WARMED ON ARRIVAL (0.194.3) - bullets, spike rings, sparks, the horde and the Healer's Run shots")
	const Ring := preload("res://src/shared/meshring.gd")
	var shader := Shader.new()
	shader.code = "shader_type canvas_item;\n// the warm test, %d\nvoid fragment() { COLOR = vec4(1.0); }\n" % Time.get_ticks_usec()
	var drawers: Array = []
	var rings: Array = []
	for k in 2:
		var multi := MultiMesh.new()
		multi.transform_format = MultiMesh.TRANSFORM_2D
		multi.use_colors = true
		multi.use_custom_data = true
		multi.mesh = QuadMesh.new()
		multi.instance_count = 0
		var shading := ShaderMaterial.new()
		shading.shader = shader
		var drawer := MultiMeshInstance2D.new()
		drawer.multimesh = multi
		drawer.material = shading
		add_child(drawer)
		var ring: RefCounted = Ring.new()
		ring.call("wear", drawer, 16)
		drawers.append(drawer)
		rings.append(ring)
	var first: int = int(rings[0].call("warm_sizes"))
	var copies: Array = rings[0].get("_warm_multis")
	var sizes: Array = []
	var blank: bool = true
	for copy in copies:
		sizes.append(RenderingServer.multimesh_get_instance_count(copy))
		var buffer: PackedFloat32Array = RenderingServer.multimesh_get_buffer(copy)
		if buffer.size() > 0 and (buffer.count(0.0) != buffer.size()):
			blank = false
	check("a batch set up with its area draws itself once at each size it can grow to: %s" % [sizes],
		first == Ring.WARM_SIZES.size() and int(rings[0].call("warming")) == Ring.WARM_SIZES.size()
		and (sizes == Ring.WARM_SIZES or sizes.count(0) == sizes.size()), [first, sizes])
	check("  every copy blank - all zeros, so nothing of it shows", blank)
	check("  a second batch of the same look in the same area draws nothing more",
		int(rings[1].call("warm_sizes")) == 0 and int(rings[1].call("warming")) == 0)
	for k in Ring.WARM_FRAMES + 1:
		await get_tree().process_frame
	check("  the copies are gone after %d frames" % Ring.WARM_FRAMES, int(rings[0].call("warming")) == 0)
	check("  the sizes reach past floor 7's keeper fight (bullets 256, rings and sparks 128), to %d" % Ring.WARM_SIZES.max(),
		Ring.WARM_SIZES.has(128) and Ring.WARM_SIZES.has(256) and int(Ring.WARM_SIZES.max()) >= 512
		and Ring.WARM_SIZES.all(func(n: int) -> bool: return n == nearest_po2(n)))
	var callers: Dictionary = {
		"res://src/shared/bulletfield.gd": "_ring.warm_sizes()",
		"res://src/projectiles/spikefx.gd": "_spark_send.warm_sizes()",
		"res://src/world/endless/swarm.gd": "_front_ring.warm_sizes()",
		"res://src/world/healerrun/healerrun.gd": "_shot_send.warm_sizes()",
	}
	var missing: Array = []
	for path in callers:
		if not _code_src(path).contains(callers[path]):
			missing.append(path.get_file())
	var spikes: String = _code_src("res://src/projectiles/spikefx.gd")
	check("  the bullets, spike rings and sparks, the horde and the Healer's Run shots each warm; the effects' particles do not (made mid-fight)",
		missing.is_empty() and spikes.contains("_ring_send.warm_sizes()") and _code_src("res://src/world/endless/swarm.gd").contains("_mesh_ring.warm_sizes()")
		and not _code_src("res://src/shared/fxparticles.gd").contains("warm_sizes()"), missing)
	check("  the spike rings' and sparks' buffers grow in powers of two, so every size they draw is one warmed",
		spikes.contains("_ring_buf.resize(maxi(ROOM, nearest_po2((i + 1) * 2)) * RING_STRIDE)")
		and spikes.contains("_spark_buf.resize(maxi(ROOM, nearest_po2((i + 1) * 2)) * SPARK_STRIDE)"))
	for d in drawers:
		(d as Node).queue_free()


# 0.194.3. Knocked out alone in the Descent, the hit that does it ends the run
# inside take_damage() (descentrun.gd knock_out() -> _end_run()), which takes
# every shot away - the zone's hits with them - while BulletZone was still
# counting them: "Out of bounds get index 2", in the floor 7 bench.
func _test_a_knock_out_mid_volley() -> void:
	section("A HIT THAT ENDS THE RUN MID-VOLLEY (0.194.3) - the count stops, no error")
	const Targets := preload("res://src/shared/targets.gd")
	var world := Node2D.new()
	add_child(world)
	var zone := BulletZone.new()
	world.add_child(zone)
	zone.set_process(false)
	var origin := Vector2(-52000, -52000)
	zone.field.bounds = Rect2(origin - Vector2(300, 300), Vector2(600, 600))
	var victim_code := GDScript.new()
	victim_code.source_code = "extends Node2D\nvar zone: Node = null\nvar is_dying: bool = false\nvar taken: int = 0\n\n\nfunc take_damage(_amount: int, _element: int = 0) -> void:\n\ttaken += 1\n\tzone.field.clear()\n"
	victim_code.reload()
	var victim := Node2D.new()
	victim.set_script(victim_code)
	victim.set("zone", zone)
	world.add_child(victim)
	victim.global_position = origin
	# The zone hits the first in "player": the others step out for this.
	var others: Array = get_tree().get_nodes_in_group(&"player")
	for other in others:
		(other as Node).remove_from_group(&"player")
	victim.add_to_group(&"player")
	for k in 3:
		zone.field.spawn(Targets.body_point(victim), 0.0, 0.0, Color.WHITE, true, 0.0, 0.0, 14.0, 5, 0)
	var errors_before: int = _script_errors.count if _script_errors != null else 0
	zone._process(0.016)
	var errors_after: int = _script_errors.count if _script_errors != null else 0
	check("three shots on a player whose first hit ends the run: one hit taken, no script error, nothing left flying",
		int(victim.get("taken")) == 1 and errors_after == errors_before and zone.field.count == 0,
		[victim.get("taken"), errors_after - errors_before, zone.field.count])
	victim.remove_from_group(&"player")
	for other in others:
		if is_instance_valid(other):
			(other as Node).add_to_group(&"player")
	world.free()


# =============================================================================
# EVERY AREA (0.194.0)
# =============================================================================
# The owner: "if you wanna check the rest of the game can always add new
# things into the test area also" - the button first.
func _test_measure_every_area() -> void:
	section("EVERY AREA (0.194.0): the readout's Measure taken to each area in turn, kept, and home to the Testing Ground")
	const Measure := preload("res://src/systems/placemeasure.gd")
	const Sweep := preload("res://src/world/endless/limitsweep.gd")
	var god_was: bool = GameState.god_mode
	var ground_was: bool = GameState.testing_ground
	var spawn_was: String = GameState.next_spawn_id
	# A tour switches the readout on; left on, later sections fail.
	var readout_was: bool = PerfOverlay.is_shown()
	GameState.god_mode = false
	var measure: Node = Measure.new()
	measure.set("save_path", "")
	measure.set("overlay", PerfOverlay)
	add_child(measure)
	measure.set("places", {})
	measure.set("order", [])
	var went: Array = []
	var here: Array = [""]
	var travel := func(area: String) -> bool:
		went.append(area)
		return true
	measure.set("go_to", travel)
	measure.set("area_now", func() -> String: return str(here[0]))
	measure.set("arrived", func() -> bool: return true)
	measure.set("label_now", func() -> String: return "Somewhere - 3 other monsters")
	var no_lights: Array = []
	measure.set("lights_now", func() -> Array: return no_lights)
	var began: bool = bool(measure.call("tour", ["elusion", "field"]))
	var first_word: String = str(measure.call("word"))
	var god_on: bool = GameState.god_mode
	measure.call("_process", 0.1)
	var still_going: bool = int(measure.get("phase")) == Measure.Phase.GOING
	here[0] = "elusion"
	measure.call("_process", 0.1)
	var settling: bool = int(measure.get("phase")) == Measure.Phase.SETTLING
	measure.call("_process", Measure.SETTLE_SECONDS + 0.1)
	for k in Measure.FRAMES:
		PerfOverlay.call("_keep_work", 5.0, Vector3(1.0, 2.0, 2.0))
	measure.call("_process", 0.016)
	var kept: Dictionary = measure.get("places")
	check("a tour: off to the first area in God mode, waits to arrive, settles, measures and keeps it as \"Every area - \" and the place, then on to the next",
		began and first_word == "Area 1 of 2" and god_on and still_going and settling
		and went == ["elusion", "field"] and kept.has("Every area - Somewhere - 3 other monsters")
		and is_equal_approx(float(kept["Every area - Somewhere - 3 other monsters"]["median"]), 5.0)
		and str(measure.call("word")) == "Area 2 of 2", [began, first_word, went, kept.keys(), measure.call("word")])
	# The Field never comes: passed by, and the tour goes home.
	measure.call("_process", Measure.TOUR_ARRIVE_MOST + 0.1)
	check("  an area that does not come is passed by; at the end, home to the Testing Ground, God mode as it was, and it says so",
		went.back() == Measure.TOUR_HOME and GameState.testing_ground and GameState.next_spawn_id == Measure.TOUR_HOME_SPAWN
		and not GameState.god_mode and str(measure.get("tour_area")) == ""
		and str(measure.get("last_line")).contains("1 of 2 measured") and str(measure.get("last_line")).contains("1 did not come"),
		[went, measure.get("last_line")])
	GameState.god_mode = false
	var went_before: int = went.size()
	measure.call("tour", ["elusion", "field"])
	measure.call("start")
	check("  Measure on the readout stops a tour where it is: nothing more visited, God mode put back",
		str(measure.get("tour_area")) == "" and not GameState.god_mode and str(measure.call("word")) == "Measure"
		and went.size() == went_before and str(measure.get("last_line")).begins_with("Every area: stopped"), [went, measure.get("last_line")])
	# AND AGAIN IN THE DARK: an area with lights is measured twice.
	var lamp := PointLight2D.new()
	add_child(lamp)
	no_lights.append(lamp)
	measure.call("tour", ["elusion"])
	measure.call("_process", 0.1)
	measure.call("_process", Measure.SETTLE_SECONDS + 0.1)
	for k in Measure.FRAMES:
		PerfOverlay.call("_keep_work", 7.0, Vector3(1.0, 2.0, 4.0))
	measure.call("_process", 0.016)
	var dark_now: bool = not lamp.enabled and str(measure.call("word")).ends_with(", dark")
	measure.call("_process", Measure.TOUR_DARK_SETTLE + 0.1)
	for k in Measure.FRAMES:
		PerfOverlay.call("_keep_work", 3.0, Vector3(1.0, 1.0, 1.0))
	measure.call("_process", 0.016)
	kept = measure.get("places")
	check("  an area with lights is measured again with all of them off (%.0f then %.0f ms here), and they are put back"
		% [float(kept.get("Every area - Somewhere - 3 other monsters", {}).get("median", 0.0)),
			float(kept.get("Every area, lights off - Somewhere - 3 other monsters", {}).get("median", 0.0))],
		dark_now and lamp.enabled and is_equal_approx(float(kept["Every area, lights off - Somewhere - 3 other monsters"]["median"]), 3.0)
		and is_equal_approx(float(kept["Every area - Somewhere - 3 other monsters"]["median"]), 7.0)
		and str(measure.get("tour_area")) == "", [dark_now, lamp.enabled, kept.keys()])
	lamp.queue_free()
	no_lights.clear()
	measure.call("tour", ["elusion"])
	measure.call("cancel")
	check("  and so does closing the readout; the tour's places are the world's own, no minigame (%s)" % ", ".join(Measure.TOUR_AREAS),
		str(measure.get("tour_area")) == "" and Measure.TOUR_AREAS.all(func(a: String) -> bool: return AreaRegistry.AREAS.has(a))
		and not Measure.TOUR_AREAS.has("endless") and not Measure.TOUR_AREAS.has("descent") and not Measure.TOUR_AREAS.has("forge")
		and Sweep.EVERY_AREA == "every area")
	measure.queue_free()
	PerfOverlay.forget_work()
	PerfOverlay.set_shown(readout_was)
	GameState.god_mode = god_was
	GameState.testing_ground = ground_was
	GameState.next_spawn_id = spawn_was
	await get_tree().process_frame
	print("  every area: done")
