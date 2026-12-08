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
#
# THE PEN, DRESSED (0.186.1). The owner, of the first one: "upgrade the ui
# for me". A header like the GM panel's - the sign's name in gold, where it
# stands, a × to close - then WHAT PLAYERS SEE: the words in the sign's own
# box and colour (sign.tscn's panel and label), live as they are typed; the
# words; the count, amber near a limit and red past it, beside "Ctrl+Enter
# saves"; Save in gold, Move here and Copy, and Delete in red apart from
# them; what the server said; and that everyone sees it within seconds.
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
const WIDTH := 380.0
# The GM panel's own: its title's gold, its grey, its section headings.
const TITLE_GOLD := Color(0.929, 0.729, 0.302)
const QUIET := Color(0.55, 0.51, 0.45)
const HEADING := Color(0.82, 0.7, 0.45)
const AMBER := Color(0.95, 0.75, 0.3)
# Amber from this share of a limit.
const NEAR := 0.9
# The sign's own words (sign.tscn's label), a little bigger than its 10 px:
# the world draws them three times over.
const PREVIEW_SIZE := 15
const GROUND := Color(0.12, 0.15, 0.11)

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
var where_label: Label = null
var preview_label: Label = null
var hint_label: Label = null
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
	custom_minimum_size = Vector2(WIDTH, 0.0)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	add_child(box)
	# ---- the header: its name, where it stands, the × ----
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	box.add_child(head)
	var names := VBoxContainer.new()
	names.add_theme_constant_override("separation", 0)
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(names)
	title = _words(names, "", 17, TITLE_GOLD)
	where_label = _words(names, "", 11, QUIET)
	close_button = Button.new()
	close_button.name = "close"
	close_button.text = "×"
	close_button.tooltip_text = "Close (Esc)"
	close_button.focus_mode = Control.FOCUS_NONE
	close_button.add_theme_font_size_override("font_size", 13)
	close_button.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	close_button.pressed.connect(close)
	head.add_child(close_button)
	# ---- what players see ----
	_words(box, "WHAT PLAYERS SEE", 11, HEADING)
	var stage := PanelContainer.new()
	stage.name = "stage"
	var ground := StyleBoxFlat.new()
	ground.bg_color = GROUND
	ground.set_corner_radius_all(3)
	ground.set_content_margin_all(10.0)
	stage.add_theme_stylebox_override("panel", ground)
	stage.custom_minimum_size = Vector2(0.0, 72.0)
	box.add_child(stage)
	var middle := CenterContainer.new()
	stage.add_child(middle)
	var sign_box := PanelContainer.new()
	sign_box.name = "preview"
	middle.add_child(sign_box)
	preview_label = Label.new()
	preview_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var ink := LabelSettings.new()
	ink.font_size = PREVIEW_SIZE
	ink.line_spacing = 1.0
	# White, as the world draws it: a LabelSettings' own colour is the one
	# a sign's words wear (sign.tscn), whatever the label's theme says.
	preview_label.label_settings = ink
	sign_box.add_child(preview_label)
	# ---- the words ----
	_words(box, "WORDS", 11, HEADING)
	words_box = TextEdit.new()
	words_box.custom_minimum_size = Vector2(0.0, 96.0)
	words_box.placeholder_text = "What the sign says - up to %d lines" % MOST_LINES
	words_box.add_theme_font_size_override("font_size", 14)
	words_box.text_changed.connect(_count)
	box.add_child(words_box)
	var under := HBoxContainer.new()
	box.add_child(under)
	hint_label = _words(under, "Ctrl+Enter saves", 11, QUIET)
	hint_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	count_label = _words(under, "", 12, SAY_NOTE)
	count_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	# ---- the buttons: Save first, Delete apart ----
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	box.add_child(row)
	save_button = _button(row, "Save", _save)
	_dress(save_button, Color(0.6, 0.44, 0.14), Color(0.95, 0.78, 0.4), Color(0.12, 0.08, 0.03))
	move_button = _button(row, "Move here", _move_here)
	move_button.tooltip_text = "This sign to where you stand"
	copy_button = _button(row, "Copy", _copy)
	copy_button.tooltip_text = "A new sign with these words where you stand"
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(gap)
	delete_button = _button(row, "Delete", _delete)
	delete_button.tooltip_text = "Take this sign away - asks again first"
	_dress(delete_button, Color(0.3, 0.08, 0.06), Color(0.85, 0.35, 0.28), Color(1.0, 0.82, 0.78))
	status_label = _words(box, "", 12, SAY_NOTE)
	status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_words(box, "Everyone sees a change within about 10 seconds.", 11, QUIET)


func _words(where: Control, said: String, font_size: int, colour: Color) -> Label:
	var label := Label.new()
	label.text = said
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", colour)
	where.add_child(label)
	return label


func _button(row: HBoxContainer, words: String, pressed: Callable) -> Button:
	var b := Button.new()
	b.text = words
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(pressed)
	row.add_child(b)
	return b


static func _dress(button: Button, fill: Color, edge: Color, ink: Color) -> void:
	"""A button of its own colour: `fill` with an `edge`, lighter hovered,
	darker pressed, and `ink` for its words."""
	for state in [["normal", 0.0], ["hover", 0.18], ["pressed", -0.2], ["focus", 0.0]]:
		var look := StyleBoxFlat.new()
		var shade: float = float(state[1])
		look.bg_color = fill.lightened(shade) if shade >= 0.0 else fill.darkened(-shade)
		look.border_color = edge
		look.set_border_width_all(1)
		look.set_corner_radius_all(3)
		look.content_margin_left = 10.0
		look.content_margin_right = 10.0
		look.content_margin_top = 3.0
		look.content_margin_bottom = 3.0
		button.add_theme_stylebox_override(str(state[0]), look)
	for key in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		button.add_theme_color_override(key, ink)


func _ready() -> void:
	if not send.is_valid():
		send = _send_api


func _process(delta: float) -> void:
	if _armed_left > 0.0:
		_armed_left -= delta
		if _armed_left <= 0.0:
			delete_button.text = "Delete"


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed(&"ui_cancel"):
		close()
		get_viewport().set_input_as_handled()
		return
	# CTRL+ENTER SAVES, before the box takes it as a new line.
	var key := event as InputEventKey
	if key != null and key.pressed and not key.echo and key.ctrl_pressed \
			and (key.keycode == KEY_ENTER or key.keycode == KEY_KP_ENTER):
		get_viewport().set_input_as_handled()
		_save()


# =============================================================================
# OPENING AND CLOSING
# =============================================================================

func open_sign(id: int, words: String) -> void:
	"""Change sign `id`, which says `words`."""
	sign_id = id
	title.text = "Sign %d" % id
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
	where_label.text = "%s - everyone sees it" % AreaRegistry.display_name(_area())
	visible = true
	# Top right: the sign being changed shows its words above the owner's
	# head, in the middle of the screen, and the pen must not cover them.
	# Held by its right edge (0.186.1): placed by its size, it was placed
	# before its layout had its width, and ran off the screen.
	anchor_left = 1.0
	anchor_right = 1.0
	grow_horizontal = Control.GROW_DIRECTION_BEGIN
	offset_right = -EDGE
	offset_left = -EDGE - WIDTH
	offset_top = EDGE
	reset_size()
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
	count_label.text = "%d/%d letters   %d/%d lines" % [trimmed.length(), MOST_LETTERS, lines, MOST_LINES]
	var over: bool = trimmed.length() > MOST_LETTERS or lines > MOST_LINES
	var near: bool = trimmed.length() >= roundi(MOST_LETTERS * NEAR) or lines >= MOST_LINES
	count_label.add_theme_color_override("font_color", SAY_BAD if over else (AMBER if near else SAY_NOTE))
	# WHAT PLAYERS SEE, as they type it.
	if preview_label != null:
		preview_label.text = trimmed if trimmed != "" else "(no words yet)"
		preview_label.modulate.a = 1.0 if trimmed != "" else 0.5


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
		title.text = "Sign %d" % sign_id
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
