extends CanvasLayer
# loadingscreen.gd - THE WAY INTO THE WORLD, COVERED (0.178.0). The owner:
# "when character loads in we want a loading screen to load everything
# instead of stalling the player making the game look broken the moment they
# log in". Measured first (zz/enterbench.gd, the container, drawn): after Play
# the town is made in one frame of about a quarter second, then the graphics
# warm-up (shaderwarm.gd, examplewarm.gd) holds one frame of about 0.7 s and a
# second of stutter - in front of the player, standing in town.
#
# HOW. Character select puts this up the moment Play is pressed (put_up(),
# on the tree's root, so it outlives the scene change) and it stays over the
# town until the town is ready to play:
#   LOADING   the town's file still loading (AreaRegistry, behind the screen)
#   BUILDING  loaded, not yet arrived (the town and its player being made)
#   WARMING   the graphics warm-ups still drawing (their nodes still in it)
#   MEETING   the presence link not yet welcomed (Presence.my_id()), at most
#             MEET_MOST - the other players are drawn by then
#   SETTLING  until CALM_SECONDS of frames none over CALM_FRAME
# then it fades over FADE_SECONDS and goes. Never more than HOLD_MOST after
# arriving, whatever is still slow. While it is up `GameState.loading_screen`
# holds the player still (player.gd: no walking, no swing).
#
# A FAILED LOAD lifts it at once (lift_now()): character select's own line -
# "The world failed to load - try again" - must be seen. And it never outstays
# a trip that went elsewhere: a scene with no player in it for ELSEWHERE_MOST
# (logged out while it loaded), or UP_MOST in all, and it goes.
#
# THE PICTURE is the owner's, the character select's own (art/menu). The words
# say what is happening, in the order it happens. No class_name: preload it.
const PATH := "res://src/ui/menus/loadingscreen.gd"
const NODE_NAME := "loadingscreen"
const BACKDROP := "res://art/menu/1920x1080.png"
const THEME_PATH := "res://assets/themes/rpg_ui_theme.tres"
# Over the scene fade (SceneTransition, 100) and the story (100); under the
# sign-out card (120), which must be read.
const LAYER := 110
const HOLD_MOST := 10.0
const ELSEWHERE_MOST := 2.0
const UP_MOST := 30.0
const MEET_MOST := 3.0
# Frames after arriving before the warm-ups are looked for: they are added on
# the scene change, a frame or two in.
const ARRIVE_FRAMES := 3
const CALM_SECONDS := 0.4
const CALM_FRAME := 0.1
const FADE_SECONDS := 0.25
# How fast the bar catches up with where it should be, a second.
const BAR_EASE := 6.0

enum Step { LOADING, BUILDING, WARMING, MEETING, SETTLING, DONE }
const WORDS := {
	Step.LOADING: "Loading the town",
	Step.BUILDING: "Building the town",
	Step.WARMING: "Warming up the graphics",
	Step.MEETING: "Meeting the other players",
	Step.SETTLING: "Almost there",
	Step.DONE: "Ready",
}
# Where the bar stands at the start of each step, and how far a step may take
# it (LOADING by the file's own progress, the rest eased toward the next).
const BAR_AT := {
	Step.LOADING: 0.0, Step.BUILDING: 0.45, Step.WARMING: 0.55,
	Step.MEETING: 0.85, Step.SETTLING: 0.92, Step.DONE: 1.0,
}

var step: int = Step.LOADING
# The scene that was current when it went up (character select), by its id -
# it is freed on the way: arriving is a different scene, with a player in it.
var from_id: int = 0
var area_id: String = "elusion"
var bar: float = 0.0
var _arrived_frames: int = -1
var _age: float = 0.0
var _elsewhere: float = 0.0
var _since_arrived: float = 0.0
var _meeting_for: float = 0.0
var _calm: float = 0.0
var _fading: float = -1.0
var _root: Control = null
var _fill: ColorRect = null
var _line: Label = null


static func put_up(tree: SceneTree, area: String) -> CanvasLayer:
	"""The screen over everything, from now until the town is ready."""
	var old: Node = tree.root.get_node_or_null(NODE_NAME)
	if old != null:
		# Gone now, not at the frame's end: its going clears the hold.
		old.free()
	var screen: CanvasLayer = (load(PATH) as GDScript).new()
	screen.name = NODE_NAME
	screen.set("area_id", area)
	screen.set("from_id", tree.current_scene.get_instance_id() if tree.current_scene != null else 0)
	tree.root.add_child(screen)
	GameState.loading_screen = true
	return screen


static func lift_now(tree: SceneTree) -> void:
	"""Gone at once, no fade - for a load that failed."""
	var screen: Node = tree.root.get_node_or_null(NODE_NAME)
	if screen != null:
		screen.queue_free()
	GameState.loading_screen = false


func _ready() -> void:
	layer = LAYER
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build()


func _exit_tree() -> void:
	GameState.loading_screen = false


func _build() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	var theme_res: Resource = load(THEME_PATH)
	if theme_res is Theme:
		_root.theme = theme_res
	add_child(_root)
	var black := ColorRect.new()
	black.color = Color(0.04, 0.03, 0.06)
	black.set_anchors_preset(Control.PRESET_FULL_RECT)
	black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(black)
	var picture := TextureRect.new()
	picture.texture = load(BACKDROP) as Texture2D
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	picture.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	picture.set_anchors_preset(Control.PRESET_FULL_RECT)
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(picture)
	# The words and the bar, bottom right, over the dark of the picture.
	var box := VBoxContainer.new()
	box.anchor_left = 1.0
	box.anchor_right = 1.0
	box.anchor_top = 1.0
	box.anchor_bottom = 1.0
	box.offset_left = -470.0
	box.offset_right = -56.0
	box.offset_top = -150.0
	box.offset_bottom = -56.0
	box.add_theme_constant_override("separation", 10)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(box)
	var title := Label.new()
	title.text = "ELUSION RPG"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	title.add_theme_font_size_override("font_size", 30)
	title.add_theme_color_override("font_color", Color(0.95, 0.85, 0.6))
	title.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	title.add_theme_constant_override("outline_size", 6)
	box.add_child(title)
	_line = Label.new()
	_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_line.add_theme_font_size_override("font_size", 18)
	_line.add_theme_color_override("font_color", Color(0.88, 0.84, 0.78))
	_line.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	_line.add_theme_constant_override("outline_size", 4)
	box.add_child(_line)
	var track := ColorRect.new()
	track.custom_minimum_size = Vector2(0, 10)
	track.color = Color(0.0, 0.0, 0.0, 0.6)
	track.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(track)
	_fill = ColorRect.new()
	_fill.color = Color(0.95, 0.78, 0.4)
	_fill.anchor_bottom = 1.0
	_fill.offset_left = 2.0
	_fill.offset_top = 2.0
	_fill.offset_bottom = -2.0
	_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	track.add_child(_fill)
	_paint()


func _process(delta: float) -> void:
	var scene: Node = get_tree().current_scene
	var player: Node = get_tree().get_first_node_in_group(&"player")
	advance(delta, scene, player, Presence.my_id() >= 0, _load_share())


func _load_share() -> float:
	"""How far the town's file has loaded, 0-1 (1 once AreaRegistry has it)."""
	if AreaRegistry.is_ready(area_id):
		return 1.0
	var path: String = str(AreaRegistry.AREAS.get(area_id, ""))
	if path == "" or not AreaRegistry.is_loading(area_id):
		return 0.0
	var progress: Array = []
	ResourceLoader.load_threaded_get_status(path, progress)
	return float(progress[0]) if not progress.is_empty() else 0.0


func advance(delta: float, scene: Node, player: Node, welcomed: bool, load_share: float) -> void:
	"""One frame: which step it is on, the bar, and when to go. Everything it
	reads is passed in, so the suite can walk it through a login."""
	if _fading >= 0.0:
		_fading += delta
		_root.modulate.a = clampf(1.0 - _fading / FADE_SECONDS, 0.0, 1.0)
		if _fading >= FADE_SECONDS:
			GameState.loading_screen = false
			queue_free()
		return
	_age += delta
	var moved_on: bool = scene == null or scene.get_instance_id() != from_id
	var arrived: bool = moved_on and scene != null and player != null
	if arrived:
		_arrived_frames += 1
		_since_arrived += delta
	elif moved_on:
		_elsewhere += delta
	if _age >= UP_MOST or _elsewhere >= ELSEWHERE_MOST:
		step = Step.DONE
	match step:
		Step.LOADING:
			if arrived:
				step = Step.BUILDING
			elif load_share >= 1.0:
				step = Step.BUILDING
		Step.BUILDING:
			if arrived and _arrived_frames >= ARRIVE_FRAMES:
				step = Step.WARMING
		Step.WARMING:
			if scene.get_node_or_null("shaderwarm") == null and scene.get_node_or_null("examplewarm") == null:
				step = Step.MEETING
		Step.MEETING:
			_meeting_for += delta
			if welcomed or _meeting_for >= MEET_MOST:
				step = Step.SETTLING
		Step.SETTLING:
			_calm = _calm + delta if delta <= CALM_FRAME else 0.0
			if _calm >= CALM_SECONDS:
				step = Step.DONE
	if arrived and _since_arrived >= HOLD_MOST:
		step = Step.DONE
	var target: float = BAR_AT[step]
	if step == Step.LOADING:
		target = BAR_AT[Step.BUILDING] * clampf(load_share, 0.0, 1.0)
	elif step != Step.DONE:
		# Toward the next step's mark, never reaching it before the step ends.
		target = lerpf(BAR_AT[step], BAR_AT[step + 1], 0.8)
	bar = maxf(bar, lerpf(bar, target, clampf(delta * BAR_EASE, 0.0, 1.0)))
	if step == Step.DONE:
		bar = 1.0
		_fading = 0.0
	_paint()


func _paint() -> void:
	if _line == null:
		return
	_line.text = WORDS[step]
	var track: Control = _fill.get_parent() as Control
	_fill.offset_right = 2.0 + maxf(0.0, track.size.x - 4.0) * bar
	_fill.anchor_right = 0.0
