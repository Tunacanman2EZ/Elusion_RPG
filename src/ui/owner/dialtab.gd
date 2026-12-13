# dialtab.gd - the GM panel's Difficulty tab: THE DIFFICULTY DIALS (0.192.0).
#
# The owner: "i dont think they are tests anymore i think i should be able to
# increase difficulty freely and make the tests into real enemies so i do not
# have to place many enemies i could place 1 and get the same result by upping
# to desired difficulty". Two dials for each area with placed monsters:
#
#   - MORE: how many of each placed monster stand at its place, 1x up to the
#     area's top - real ones, every player sees and fights them, and they pay
#     (swell.gd builds them; the server's books and kill ceiling count them).
#     Never a boss. The top is what a game can draw: 640 monsters an area, so
#     the Field's 27 go to 16x and the Big Field's 445 (0.193.0) cannot go up at all.
#   - TOUGHER: how much more health and harder hits every monster there has,
#     0% to 300%. It costs the network nothing, so it works everywhere.
#
# A change reaches the monsters a minute after Save (0.194.0, the owner: "need
# a countdown global for enemy change in difficulty"): every player online
# sees it count down at the top of the screen, the monsters as they were
# until it lands, and a banner when it does (Lands.countdowns(),
# characterhud.gd). The minute is the server's (DIAL_SETTLE_SECONDS).
#
# Read with the world (GET /api/server/world, "dials") when the panel opens,
# when the tab is picked and on the panel's clock (OwnerPanel.refresh_tab());
# Save sends each area that changed to POST /api/server/world/dials - the
# password again on a hardened login, as every world change. What each did is
# said on the tab and in the panel's Results box (`report`). No class_name:
# preloaded by ownerpanel.gd and the suite.
extends VBoxContainer


const PATH := "/api/server/world"
const SET_PATH := "/api/server/world/dials"
const SAY_GOOD := Color(0.55, 0.86, 0.6)
const SAY_BAD := Color(0.95, 0.55, 0.5)
const SAY_NOTE := Color(0.84, 0.8, 0.72)
const QUIET := Color(0.55, 0.51, 0.45)
const HEAD := Color(0.93, 0.73, 0.3)
const WIDTH := 250.0
const TOUGHER_MOST := 300
const TOUGHER_STEP := 10.0
const HELP := "More: how many of each placed monster stand at its place - real ones, everyone fights them and they pay. Never a boss. Tougher: more health and harder hits."
const ARRIVES := "Everyone gets a one-minute countdown, then the monsters change."

# Where requests go; seams for the suite.
var fetch: Callable = Callable(Api, "get_json")
var send: Callable = Callable(Api, "post")
# The GM panel's Results box (OwnerPanel._say); unset, the tab alone.
var report: Callable = Callable()
# The last answer from the server.
var answer: Dictionary = {}
# area id -> {"more": SpinBox, "tougher": SpinBox, "name": Label, "placed": Label}
var rows: Dictionary = {}
# A dial changed here and not yet saved: never put back by a read on its own.
var edited: bool = false

var status_label: Label
var grid: GridContainer
var save_button: Button
var refresh_button: Button
var say_label: Label
var _busy: bool = false


func _init() -> void:
	name = "difficulty"
	add_theme_constant_override("separation", 6)
	_build()


func _build() -> void:
	add_child(EventsTab.heading("DIFFICULTY"))
	status_label = _label("Not read yet.", HEAD)
	status_label.name = "status"
	add_child(status_label)
	var help: Label = _label(HELP, SAY_NOTE)
	help.name = "help"
	help.add_theme_font_size_override("font_size", 12)
	add_child(help)
	grid = GridContainer.new()
	grid.name = "dials"
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 2)
	add_child(grid)
	for words in ["Area", "Placed", "More", "Tougher"]:
		var head: Label = _label(words, QUIET, false)
		head.add_theme_font_size_override("font_size", 12)
		grid.add_child(head)
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 6)
	add_child(buttons)
	save_button = _button("Save", "Send every area you changed to the server.")
	save_button.name = "save"
	save_button.disabled = true
	save_button.pressed.connect(save)
	buttons.add_child(save_button)
	refresh_button = _button("Refresh", "Read the dials again from the server.")
	refresh_button.name = "refresh"
	refresh_button.pressed.connect(refresh.bind(true))
	buttons.add_child(refresh_button)
	say_label = _label("", SAY_NOTE)
	say_label.name = "say"
	add_child(say_label)


func _label(text: String, colour: Color, wraps: bool = true) -> Label:
	var label := Label.new()
	label.text = text
	if wraps:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.custom_minimum_size = Vector2(WIDTH, 0)
	label.add_theme_color_override("font_color", colour)
	label.add_theme_font_size_override("font_size", 13)
	return label


func _button(text: String, hint: String) -> Button:
	var button := Button.new()
	button.text = text
	button.tooltip_text = hint
	button.focus_mode = Control.FOCUS_NONE
	return button


func _spin(low: float, high: float, step: float, suffix: String) -> SpinBox:
	var box := SpinBox.new()
	box.min_value = low
	box.max_value = high
	box.step = step
	box.suffix = suffix
	box.custom_minimum_size = Vector2(76, 0)
	box.value_changed.connect(_on_edited.unbind(1))
	return box


func _on_edited() -> void:
	edited = true


func _say(line: String, colour: Color = SAY_NOTE) -> void:
	say_label.text = line
	say_label.add_theme_color_override("font_color", colour)
	if report.is_valid():
		report.call("[DIFFICULTY] " + line, colour)


static func refusal(res: Dictionary) -> String:
	"""The server's own words for a refusal."""
	var status: int = int(res.get("status", 0))
	if status == 0:
		return "Could not reach the server."
	var said: Variant = res.get("data", {})
	var words: String = str((said as Dictionary).get("message", "")) if said is Dictionary else ""
	if words == "":
		words = str(res.get("error", ""))
	if status == 404:
		return "This server does not have the difficulty dials yet (404). Update the server, then Refresh."
	return "The server refused (%d): %s" % [status, words]


static func dial_text(dial: Dictionary) -> String:
	"""'Field 8x, 50% tougher' - 'Field as placed' for one at 1x and 0%."""
	var called: String = AreaRegistry.display_name(str(dial.get("area", "")))
	var bits: Array[String] = []
	if int(dial.get("more", 1)) > 1:
		bits.append("%dx" % int(dial.get("more", 1)))
	if int(dial.get("tougher", 0)) > 0:
		bits.append("%d%% tougher" % int(dial.get("tougher", 0)))
	return "%s %s" % [called, ", ".join(bits) if not bits.is_empty() else "as placed"]


static func status_text(dials: Array) -> String:
	"""'Dialled up: Field 8x, 50% tougher.' - or 'Every area as placed.'"""
	var up: Array[String] = []
	for dial in dials:
		if dial is Dictionary and (int(dial.get("more", 1)) > 1 or int(dial.get("tougher", 0)) > 0):
			up.append(dial_text(dial))
	return "Every area as placed." if up.is_empty() else "Dialled up: %s." % "; ".join(up)


# =============================================================================
# THE SERVER
# =============================================================================

func refresh(by_hand: bool = false) -> void:
	"""Read the dials. By hand, what was read is said; the panel reads
	quietly."""
	if _busy:
		return
	if by_hand:
		edited = false
	_busy = true
	var res: Dictionary = await fetch.call(PATH)
	_busy = false
	if not is_instance_valid(self):
		return
	if not res.get("ok", false) or not (res.get("data") is Dictionary):
		answer = {}
		save_button.disabled = true
		status_label.text = "Not read."
		_say(refusal(res), SAY_BAD)
		return
	var data: Dictionary = res.get("data")
	if not (data.get("dials") is Array):
		answer = {}
		save_button.disabled = true
		status_label.text = "Not read."
		_say("This server does not have the difficulty dials yet. Update the server, then Refresh.", SAY_BAD)
		return
	show_answer(data)
	if by_hand:
		_say("Read from the server. " + status_text(data.get("dials")), SAY_GOOD)


func show_answer(data: Dictionary) -> void:
	answer = data
	var dials: Array = data.get("dials", []) if data.get("dials") is Array else []
	var limits: Dictionary = data.get("dial_limits", {}) if data.get("dial_limits") is Dictionary else {}
	var drawn: int = int(limits.get("drawn", 640))
	for dial in dials:
		if not (dial is Dictionary):
			continue
		var area: String = str(dial.get("area", ""))
		if not rows.has(area):
			_add_row(area)
		var row: Dictionary = rows[area]
		var top: int = maxi(1, int(dial.get("top", 1)))
		var placed: int = int(dial.get("placed", 0))
		var more: SpinBox = row["more"]
		more.max_value = top
		more.editable = top > 1
		more.tooltip_text = ("1x to %dx here: %d placed, and a game draws %d at the most." % [top, placed, drawn]) \
			if top > 1 else "No room here: %d placed already, and a game draws %d at the most. Tougher still works." \
			% [placed, drawn]
		(row["placed"] as Label).text = str(placed)
		if not edited:
			more.set_value_no_signal(float(int(dial.get("more", 1))))
			(row["tougher"] as SpinBox).set_value_no_signal(float(int(dial.get("tougher", 0))))
	status_label.text = status_text(dials)
	save_button.disabled = false


func _add_row(area: String) -> void:
	var name_label: Label = _label(AreaRegistry.display_name(area), SAY_NOTE, false)
	name_label.name = "%s_name" % area
	grid.add_child(name_label)
	var placed: Label = _label("", QUIET, false)
	placed.name = "%s_placed" % area
	grid.add_child(placed)
	var more: SpinBox = _spin(1.0, 16.0, 1.0, "x")
	more.name = "%s_more" % area
	grid.add_child(more)
	var tougher: SpinBox = _spin(0.0, float(TOUGHER_MOST), TOUGHER_STEP, "%")
	tougher.name = "%s_tougher" % area
	tougher.tooltip_text = "How much more health and harder hits every monster here has."
	grid.add_child(tougher)
	rows[area] = {"name": name_label, "placed": placed, "more": more, "tougher": tougher}


func changes() -> Array:
	"""What Save sends: {"area", "more", "tougher"} for each area whose dials
	differ from the server's last answer."""
	var out: Array = []
	var dials: Array = answer.get("dials", []) if answer.get("dials") is Array else []
	for dial in dials:
		if not (dial is Dictionary) or not rows.has(str(dial.get("area", ""))):
			continue
		var row: Dictionary = rows[str(dial["area"])]
		var more: int = int((row["more"] as SpinBox).value)
		var tougher: int = int((row["tougher"] as SpinBox).value)
		if more != int(dial.get("more", 1)) or tougher != int(dial.get("tougher", 0)):
			out.append({"area": str(dial["area"]), "more": more, "tougher": tougher})
	return out


func save() -> void:
	if _busy or answer.is_empty():
		return
	var sending: Array = changes()
	if sending.is_empty():
		_say("Nothing changed.", SAY_NOTE)
		return
	_busy = true
	say_label.text = "Saving..."
	var saved: Array[String] = []
	var last: Dictionary = {}
	for body in sending:
		var res: Dictionary = await send.call(SET_PATH, body)
		if not is_instance_valid(self):
			return
		if not res.get("ok", false):
			_busy = false
			if last.is_empty():
				_say(refusal(res), SAY_BAD)
			else:
				edited = false
				show_answer(last)
				_say("Saved %s, then: %s" % ["; ".join(saved), refusal(res)], SAY_BAD)
			return
		last = res.get("data", {}) if res.get("data") is Dictionary else {}
		saved.append(dial_text(body))
	_busy = false
	edited = false
	if last.get("dials") is Array:
		show_answer(last)
	_say("Saved: %s. %s" % ["; ".join(saved), ARRIVES], SAY_GOOD)
