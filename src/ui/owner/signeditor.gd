# signeditor.gd - the owner's pen for the world's signs (0.186.0).
#
# Opened by the area's sign board (signboard.gd): at a sign, when the owner
# or a co-owner presses the interact key (open_sign()), and from the GM
# panel's World tab, "New sign" (open_new()). The server keeps the
# signs and says no to anybody else (the API's world/ package); this only
# asks it.
#
#   Save        the words in the box: a new sign where the owner stood, or
#               new words for this one (PUT /api/world/signs/<id>)
#   Move here   this sign to where the owner stands now
#   Copy        a new sign with these words where the owner stands now
#   Delete      asks again ("Sure?") for ARM_SECONDS, then takes it away
#               (POST /api/world/signs/<id>/remove)
#   Close       or Escape
#
# THE SAME LIMITS AS THE SERVER'S (world/services.py): MOST_LETTERS letters,
# MOST_LINES lines, and - the game's own rule - only letters the game's font
# can draw, said before anything is sent (the count under the box goes red).
# After every change the board asks for the area's signs again, so what is
# drawn is what the server holds.
extends PanelContainer

const MOST_LETTERS := 200
const MOST_LINES := 5
const ARM_SECONDS := 4.0
const EDGE := 16.0
const PATH := "/api/world/signs"
const THEME := preload("res://assets/themes/rpg_ui_theme.tres")
const SAY_GOOD := Color(0.55, 0.85, 0.5)
const SAY_BAD := Color(0.95, 0.45, 0.35)
const SAY_NOTE := Color(0.8, 0.78, 0.72)

# The sign board that opened this (signboard.gd): its area, and refresh().
var board: Node = null
# THE SUITE'S SEAM: (method "GET"/"POST"/"PUT", path, body) -> an Api-shaped
# answer ({"ok", "status", "data"}). Unset, the Api.
var send: Callable = Callable()
# The sign being changed; 0 for a new one.
var sign_id: int = 0
# Where a new sign goes (open_new()).
var new_at: Vector2 = Vector2.ZERO

var title: Label = null
var words_box: TextEdit = null
var count_label: Label = null
var status_label: Label = null
var save_button: Button = null
var move_button: Button = null
var copy_button: Button = null
var delete_button: Button = null
var close_button: Button = null
var _armed_left: float = 0.0
var _busy: bool = false


func _init() -> void:
	theme = THEME
	visible = false
	name = "signeditor"
	mouse_filter = Control.MOUSE_FILTER_STOP
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	add_child(box)
	title = Label.new()
	title.add_theme_font_size_override("font_size", 16)
	box.add_child(title)
	words_box = TextEdit.new()
	words_box.custom_minimum_size = Vector2(340, 110)
	words_box.placeholder_text = "What the sign says"
	words_box.text_changed.connect(_count)
	box.add_child(words_box)
	count_label = Label.new()
	count_label.add_theme_font_size_override("font_size", 12)
	box.add_child(count_label)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	box.add_child(row)
	save_button = _button(row, "Save", _save)
	move_button = _button(row, "Move here", _move_here)
	copy_button = _button(row, "Copy", _copy)
	delete_button = _button(row, "Delete", _delete)
	close_button = _button(row, "Close", close)
	status_label = Label.new()
	status_label.add_theme_font_size_override("font_size", 12)
	status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status_label.custom_minimum_size = Vector2(340, 0)
	box.add_child(status_label)


func _button(row: HBoxContainer, words: String, pressed: Callable) -> Button:
	var b := Button.new()
	b.text = words
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(pressed)
	row.add_child(b)
	return b


func _ready() -> void:
	if not send.is_valid():
		send = _send_api


func _process(delta: float) -> void:
	if _armed_left > 0.0:
		_armed_left -= delta
		if _armed_left <= 0.0:
			delete_button.text = "Delete"


func _input(event: InputEvent) -> void:
	if visible and event.is_action_pressed(&"ui_cancel"):
		close()
		get_viewport().set_input_as_handled()


# =============================================================================
# OPENING AND CLOSING
# =============================================================================

func open_sign(id: int, words: String) -> void:
	"""Change sign `id`, which says `words`."""
	sign_id = id
	title.text = "Sign"
	_show(words)


func open_new(at: Vector2) -> void:
	"""A new sign, to stand at `at`."""
	sign_id = 0
	new_at = at
	title.text = "A new sign"
	_show("")


func _show(words: String) -> void:
	words_box.text = words
	move_button.visible = sign_id > 0
	copy_button.visible = sign_id > 0
	delete_button.visible = sign_id > 0
	_disarm()
	_say("", SAY_NOTE)
	_count()
	visible = true
	reset_size()
	# Top right: the sign being changed shows its words above the owner's
	# head, in the middle of the screen, and the pen must not cover them.
	position = Vector2(maxf(0.0, get_viewport_rect().size.x - size.x - EDGE), EDGE)
	words_box.grab_focus()
	words_box.set_caret_line(words_box.get_line_count() - 1)
	words_box.set_caret_column(words_box.get_line(words_box.get_line_count() - 1).length())


func close() -> void:
	visible = false
	_disarm()
	if words_box.has_focus():
		words_box.release_focus()


# =============================================================================
# THE WORDS
# =============================================================================

static func problem_with(words: String) -> String:
	"""Why the server or the sign would refuse `words`, or "" when it would
	not: some words, MOST_LETTERS letters, MOST_LINES lines, and nothing the
	game's font cannot draw."""
	var trimmed: String = words.strip_edges()
	if trimmed == "":
		return "A sign needs some words."
	if trimmed.length() > MOST_LETTERS:
		return "A sign holds %d letters at most." % MOST_LETTERS
	if trimmed.split("\n").size() > MOST_LINES:
		return "A sign holds %d lines at most." % MOST_LINES
	var font: Font = ThemeDB.fallback_font
	var cannot: String = ""
	for i in trimmed.length():
		var code: int = trimmed.unicode_at(i)
		if code != 10 and (code < 32 or not font.has_char(code)) and not cannot.contains(trimmed[i]):
			cannot += trimmed[i]
	if cannot != "":
		return "The game cannot draw: %s" % cannot
	return ""


func _count() -> void:
	var trimmed: String = words_box.text.strip_edges()
	var lines: int = 0 if trimmed == "" else trimmed.split("\n").size()
	count_label.text = "%d of %d letters, %d of %d lines" % [trimmed.length(), MOST_LETTERS, lines, MOST_LINES]
	var over: bool = trimmed.length() > MOST_LETTERS or lines > MOST_LINES
	count_label.add_theme_color_override("font_color", SAY_BAD if over else SAY_NOTE)


# =============================================================================
# THE BUTTONS
# =============================================================================

func _save() -> void:
	var words: String = words_box.text.strip_edges()
	var why: String = problem_with(words)
	if why != "":
		_say(why, SAY_BAD)
		return
	if sign_id > 0:
		await _ask("PUT", "%s/%d" % [PATH, sign_id], {"text": words}, "Saved.")
		return
	var res: Dictionary = await _ask("POST", PATH, {"area": _area(), "x": new_at.x, "y": new_at.y, "text": words},
		"Placed. Walk up to it and press E to change it.")
	var placed: Variant = (res.get("data", {}) as Dictionary).get("sign") if res.get("data") is Dictionary else null
	if res.get("ok", false) and placed is Dictionary:
		sign_id = int((placed as Dictionary).get("id", 0))
		title.text = "Sign"
		move_button.visible = true
		copy_button.visible = true
		delete_button.visible = true


func _move_here() -> void:
	var at: Vector2 = _feet()
	await _ask("PUT", "%s/%d" % [PATH, sign_id], {"x": at.x, "y": at.y}, "Moved to where you stand.")


func _copy() -> void:
	var words: String = words_box.text.strip_edges()
	var why: String = problem_with(words)
	if why != "":
		_say(why, SAY_BAD)
		return
	var at: Vector2 = _feet()
	await _ask("POST", PATH, {"area": _area(), "x": at.x, "y": at.y, "text": words},
		"Copied to where you stand.")


func _delete() -> void:
	if _armed_left <= 0.0:
		_armed_left = ARM_SECONDS
		delete_button.text = "Sure?"
		_say("Press Sure? to take this sign away.", SAY_NOTE)
		return
	_disarm()
	var res: Dictionary = await _ask("POST", "%s/%d/remove" % [PATH, sign_id], {}, "Taken away.")
	if res.get("ok", false):
		sign_id = 0
		close()


func _disarm() -> void:
	_armed_left = 0.0
	if delete_button != null:
		delete_button.text = "Delete"


# =============================================================================
# ASKING THE SERVER
# =============================================================================

func _ask(method: String, path: String, body: Dictionary, done_words: String) -> Dictionary:
	"""One request; what it said, on the editor; the board asked again after
	any change that went through."""
	if _busy:
		return {}
	_busy = true
	_say("...", SAY_NOTE)
	var res: Dictionary = await send.call(method, path, body)
	_busy = false
	if not is_inside_tree():
		return res
	if res.get("ok", false):
		_say(done_words, SAY_GOOD)
		if board != null and is_instance_valid(board):
			board.call(&"refresh")
	else:
		var said: Variant = res.get("data", {})
		var message: String = str((said as Dictionary).get("message", "")) if said is Dictionary else ""
		if message == "":
			message = "Could not reach the server - try again." if int(res.get("status", 0)) == 0 \
				else "The server said no (%d)." % int(res.get("status", 0))
		_say(message, SAY_BAD)
	return res


func _send_api(method: String, path: String, body: Dictionary) -> Dictionary:
	if method == "PUT":
		return await Api.put(path, body)
	if method == "GET":
		return await Api.get_json(path)
	return await Api.post(path, body)


func _area() -> String:
	return str(board.get("area_id")) if board != null and is_instance_valid(board) else AreaRegistry.current_area_id()


func _feet() -> Vector2:
	var me: Node2D = get_tree().get_first_node_in_group(&"player") as Node2D if is_inside_tree() else null
	return me.global_position if me != null else new_at


func _say(words: String, colour: Color) -> void:
	status_label.text = words
	status_label.add_theme_color_override("font_color", colour)
