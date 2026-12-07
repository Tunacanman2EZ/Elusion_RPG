# signboard.gd - the world's signs in this area (0.186.0).
#
# The owner: "if i could edit the signs freely as gm that would be even cooler
# because then i could copy sign place and edit in game". The server keeps the
# signs (the API's world/ package, GET /api/world/signs?area=): where each
# stands and what it says. AreaRegistry adds one of these to every area; it
# asks for the area's signs when it arrives and draws each with the sign scene
# the town's own sign uses (scene/interactables/sign.tscn), its words set by
# set_message().
#
# HEARD, NOT POLLED. Every change on the server is one more on the signs'
# version, which rides the HUD's broadcast poll (the poll's "signs"); the HUD
# hands it here (heard_version()) and only a new one asks again. What is
# drawn is matched by id: a sign that moved moves, one with new words says
# them, one gone goes, the rest are left alone.
#
# THE OWNER'S PEN. The owner and the co-owners change a sign by walking up to
# it and pressing the interact key (sign.gd asks edit() here), and place one
# from the GM panel's World tab (start_new()); both open the sign editor
# (src/ui/owner/signeditor.gd), on a layer of its own over the HUD.
#
# A sign the scene itself holds (the town's goal sign, the ones the owner
# places in the editor with their Message box) is not the server's and is
# left alone: only signs with SIGN_META were made here.
extends Node2D

const SignEditor := preload("res://src/ui/owner/signeditor.gd")
const SIGN_SCENE := preload("res://scene/interactables/sign.tscn")

const NODE_NAME := "signboard"
const GROUP := &"signboard"
const SIGN_META := &"sign_id"
const PATH := "/api/world/signs"
# Over the HUD (characterhud's own layers are below 10) and the GM panel.
const EDITOR_LAYER := 60

# Which area's signs these are (AreaRegistry.current_area_id() at arrival).
var area_id: String = ""
# The version of what is drawn; -1 before the first answer.
var version: int = -1
# id -> the sign drawn for it.
var signs: Dictionary = {}
# THE SUITE'S SEAM: (path) -> an Api-shaped answer ({"ok", "status", "data"}).
# Unset, Api.get_json.
var fetch: Callable = Callable()
var editor: Control = null
var _asking: bool = false
var _again: bool = false


static func add_to(scene: Node) -> Node:
	"""One board in `scene`, under its ysortworld when it has one, so the signs
	are drawn in front of and behind the player as everything standing is."""
	var board: Node2D = (load("res://src/world/signboard.gd") as GDScript).new() as Node2D
	board.name = NODE_NAME
	var world: Node = scene.get_node_or_null(^"ysortworld")
	board.y_sort_enabled = true
	(world if world != null else scene).add_child(board)
	return board


func _ready() -> void:
	add_to_group(GROUP)
	if area_id == "":
		area_id = AreaRegistry.current_area_id()
	if not fetch.is_valid():
		fetch = Api.get_json
	refresh()


func heard_version(v: int) -> void:
	"""The broadcast poll's "signs": ask again only when it moved."""
	if v >= 0 and v != version:
		refresh()


func refresh() -> void:
	"""Ask the server for this area's signs and draw them. One request at a
	time; a second ask while one is out asks again once it is back."""
	if area_id == "":
		return
	if _asking:
		_again = true
		return
	_asking = true
	var res: Dictionary = await fetch.call(PATH + "?area=" + area_id.uri_encode())
	if not is_inside_tree():
		return
	_asking = false
	var body: Variant = res.get("data", {})
	if res.get("ok", false) and body is Dictionary and (body as Dictionary).get("signs") is Array:
		show_signs((body as Dictionary).get("signs"), int((body as Dictionary).get("v", 0)))
	if _again:
		_again = false
		refresh()


func show_signs(list: Array, v: int) -> void:
	"""Draw `list` ({id, x, y, text} each), matched by id to what is drawn."""
	version = v
	var seen: Dictionary = {}
	for entry in list:
		if not entry is Dictionary:
			continue
		var id: int = int((entry as Dictionary).get("id", 0))
		if id <= 0:
			continue
		seen[id] = true
		var sign_node: Node2D = signs.get(id) as Node2D
		if sign_node == null or not is_instance_valid(sign_node):
			sign_node = SIGN_SCENE.instantiate() as Node2D
			sign_node.set_meta(SIGN_META, id)
			sign_node.name = "sign_%d" % id
			add_child(sign_node)
			signs[id] = sign_node
		sign_node.global_position = Vector2(float(entry.get("x", 0.0)), float(entry.get("y", 0.0)))
		sign_node.reset_physics_interpolation()
		sign_node.call(&"set_message", str(entry.get("text", "")))
	for id in signs.keys():
		if not seen.has(id):
			var gone: Node = signs[id]
			signs.erase(id)
			if is_instance_valid(gone):
				gone.queue_free()


func sign_words(id: int) -> String:
	var sign_node: Node = signs.get(id)
	return str(sign_node.get("message")) if sign_node != null and is_instance_valid(sign_node) else ""


# =============================================================================
# THE OWNER'S PEN
# =============================================================================

func edit(sign_node: Node) -> void:
	"""sign.gd: the owner pressed the interact key at a sign of ours."""
	if not Api.is_owner or sign_node == null or not sign_node.has_meta(SIGN_META):
		return
	_editor().open_sign(int(sign_node.get_meta(SIGN_META)), str(sign_node.get("message")))


func start_new(at: Vector2) -> void:
	"""The GM panel's New sign."""
	if not Api.is_owner:
		return
	_editor().open_new(at)


func _editor() -> Control:
	if editor == null or not is_instance_valid(editor):
		var layer := CanvasLayer.new()
		layer.layer = EDITOR_LAYER
		layer.name = "signeditorlayer"
		add_child(layer)
		editor = SignEditor.new()
		editor.set("board", self)
		layer.add_child(editor)
	return editor
