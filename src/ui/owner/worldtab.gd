# worldtab.gd - the GM panel's World tab: the stirring lands (0.46.0).
#
# The owner: "just make those switches in my gm panel under a new tab that can
# be adjusted". Everything about the stirring lands the server lets the owner
# set (app.py, THE STIRRING LANDS), on one tab:
#
#   - the lands on or off, and how many hours a stir lasts
#   - each effect, a switch and an amount: monsters hit harder (%), have more
#     health (%) and move faster (%), loot drops more often (x), resistance
#     counts more (x), more XP (%)
#   - what is stirring now, the last few stirs, and how hunted each land has
#     been today (the least hunted is the next to stir)
#
# Read from GET /api/server/world when the panel opens or Refresh is pressed;
# what each button did is said on the tab AND in the panel's Results box
# (`report`, OwnerPanel._say) - the owner: "i want refresh to say it in the
# results". Opening the panel reads quietly; only a failure is reported then.
# Save sends every setting at once to POST /api/server/world: owner-only, and
# it asks for the password again on a hardened login (STEP-UP, the HUD's
# prompt). The server checks every value; the controls only offer the ranges
# it allows.
#
# STIRRING BY HAND IS THE EVENTS TAB'S (0.112.1). The owner: "in events we can
# stir the world and in world we have stir also" - and, asked which to keep,
# Events: "A land stirs" there is now or later, for 1 to 72 hours, named, with
# a dry run and a report. This tab's "Stir it now" (POST /api/server/world/stir,
# still on the server) is gone, and a line says where it went (TO_EVENTS).
#
# KEPT WHILE EDITED (0.112.1, LIVE). The GM panel reads this tab again while
# it is open; a setting changed and not saved (`edited`) is never put back
# from the server by a read on its own - only Save, or Refresh by hand, which
# asks for the server's settings.
#
# THE NEXT STIR AND WHY (0.50.0). The server says which land it would stir
# when the stir on now ends, and why ("next", the API's insights/ package) -
# it passes over a land where a new player is learning. The tab says it.
# "Lands" opens the Lands window (landreport.gd): every land's numbers and
# when players are on.
#
# MOVE THINGS (0.187.0): the owner drags what stands in the area and saves
# it into the scene file (movetool.gd) - only in a game run from Godot. Its
# button and two lines saying what it does sit where the Events line was,
# and that line moved up beside the heading: a row more made the panel a
# pixel taller than the screen allows.
extends VBoxContainer
class_name WorldTab

const MoveTool := preload("res://src/ui/owner/movetool.gd")


const PATH := "/api/server/world"
# Where stirring a land by hand went (STIRRING BY HAND IS THE EVENTS TAB'S).
const TO_EVENTS := "Stir a land by hand: Events tab."
# What Move things does, beside its button (0.187.0).
const MOVE_HINT := "Drag houses, signs, trees into place.\nOnly when run from Godot (F5)."
const QUIET := Color(0.55, 0.51, 0.45)
const SAY_GOOD := Color(0.55, 0.86, 0.6)
const SAY_BAD := Color(0.95, 0.55, 0.5)
const SAY_NOTE := Color(0.84, 0.8, 0.72)
const HEAD := Color(0.93, 0.73, 0.3)
# The GM panel's inside width, near enough: it is 370 wide.
const WIDTH := 250.0
# The effects, in the order they are drawn: [switch key, amount key, words,
# unit, low, high, step, hint].
const EFFECTS := [
	["hit_on", "hit_percent", "Hit harder", "%", 0.0, 100.0, 5.0,
		"How much harder the stirring land's monsters hit."],
	["health_on", "health_percent", "More health", "%", 0.0, 200.0, 10.0,
		"How much more health its monsters have - from birth, or from the stir's start for one already standing."],
	["speed_on", "speed_percent", "Faster", "%", 0.0, 50.0, 5.0,
		"How much faster its monsters move."],
	["bags_on", "bags_times", "More loot", "x", 1.0, 3.0, 0.1,
		"How many times as often its monsters drop a loot bag (the server rolls it)."],
	["resist_on", "resist_times", "Resistance", "x", 1.0, 2.0, 0.05,
		"How many times armour's resistance to it counts - still held to the 50% cap."],
	["xp_on", "xp_percent", "More XP", "%", 0.0, 100.0, 5.0,
		"How much more XP its monsters give (the server pays it)."],
	# THE SWELL (0.97.1): the stress test made real - swell.gd.
	["swell_on", "swell_size", "Swell", "x", 2.0, 4.0, 1.0,
		"How many of each of its monsters stand in the Big Field: 2x is one more beside each. Real ones - every player sees them, and they pay."],
]

# Where requests go; seams for the suite.
var fetch: Callable = Callable(Api, "get_json")
var send: Callable = Callable(Api, "post")
# Where results also go: the GM panel's Results box, set by the panel
# (OwnerPanel._say). Unset, they show on the tab alone.
var report: Callable = Callable()
# THE WORLD'S SIGNS (0.186.0): New sign.
var place_sign_button: Button = null
# MOVE THINGS (0.187.0).
var move_button: Button = null
# Closes the GM panel, set by the panel, so the world can be seen.
var close_panel: Callable = Callable()
# A game run from Godot, the one place Save can write the scene. A seam.
var in_editor: bool = OS.has_feature("editor")
# Opens the Lands window, set by the panel (through the HUD); false out of
# the game.
var open_lands: Callable = Callable()
# The last answer from the server.
var answer: Dictionary = {}

var status_label: Label
var on_switch: CheckButton
var hours_box: SpinBox
var effect_switches: Dictionary = {}
var effect_amounts: Dictionary = {}
var save_button: Button
var refresh_button: Button
var lands_button: Button
var to_events_label: Label
var move_hint_label: Label
var lands_label: Label
var recent_label: Label
var say_label: Label
var _busy: bool = false
# A setting changed here and not yet saved (KEPT WHILE EDITED).
var edited: bool = false


func _init() -> void:
	name = "world"
	add_theme_constant_override("separation", 6)
	_build()


func _build() -> void:
	# NARROW AND SHORT: the GM panel is 370 wide and holds its tallest tab at
	# its drawn size (the suite measures it), so this tab is laid out to fit.
	# The heading, and where stirring by hand went on its right: the line
	# below the buttons is Move things' own (0.187.0).
	var head := HBoxContainer.new()
	head.name = "head"
	add_child(head)
	var heading: Label = EventsTab.heading("THE STIRRING LANDS")
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(heading)
	to_events_label = _label(TO_EVENTS, QUIET, false)
	to_events_label.name = "toevents"
	to_events_label.tooltip_text = "Events tab, \"A land stirs\": now or later, for 1 to 72 hours, with a dry run and a report."
	to_events_label.mouse_filter = Control.MOUSE_FILTER_PASS
	to_events_label.add_theme_font_size_override("font_size", 11)
	head.add_child(to_events_label)
	status_label = _label("The stirring lands: not read yet.", HEAD)
	status_label.name = "status"
	add_child(status_label)

	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 6)
	add_child(top)
	on_switch = CheckButton.new()
	on_switch.name = "on"
	on_switch.text = "Lands stir"
	on_switch.focus_mode = Control.FOCUS_NONE
	on_switch.tooltip_text = "Off: nothing stirs, and the game is as it was."
	top.add_child(on_switch)
	on_switch.toggled.connect(_on_edited.unbind(1))
	top.add_child(_label("Each lasts", SAY_NOTE, false))
	hours_box = _spin(1.0, 24.0, 1.0, " h")
	hours_box.name = "hours"
	hours_box.tooltip_text = "Hours a land stirs. A change applies from the next stir."
	top.add_child(hours_box)
	hours_box.value_changed.connect(_on_edited.unbind(1))

	var grid := GridContainer.new()
	grid.name = "effects"
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 8)
	# A PIXEL BETWEEN ROWS (2 Nov): the Swell's row (0.97.1) made this the
	# GM panel's tallest tab, 17 px past the rectangle the panel opens at,
	# which cannot grow without reaching the menu bar - the suite's "its
	# default size holds its tallest tab".
	grid.add_theme_constant_override("v_separation", 1)
	add_child(grid)
	for effect in EFFECTS:
		var box := CheckBox.new()
		box.name = str(effect[0])
		box.text = str(effect[2])
		box.tooltip_text = str(effect[7])
		box.focus_mode = Control.FOCUS_NONE
		grid.add_child(box)
		box.toggled.connect(_on_edited.unbind(1))
		effect_switches[effect[0]] = box
		var amount: SpinBox = _spin(float(effect[4]), float(effect[5]), float(effect[6]), " " + str(effect[3]))
		amount.name = str(effect[1])
		amount.tooltip_text = str(effect[7])
		grid.add_child(amount)
		amount.value_changed.connect(_on_edited.unbind(1))
		effect_amounts[effect[1]] = amount

	var buttons := HBoxContainer.new()
	# 6, not 8 (0.186.0): with New sign on it, 8 made the row 371 wide.
	buttons.add_theme_constant_override("separation", 6)
	add_child(buttons)
	save_button = _button("Save settings", "Send every setting above to the server.")
	save_button.name = "save"
	save_button.pressed.connect(save)
	# NOT UNTIL THE SERVER HAS BEEN READ: unread, the controls hold their
	# lowest values, and Save would send those as the owner's settings.
	save_button.disabled = true
	buttons.add_child(save_button)
	refresh_button = _button("Refresh", "Read them again from the server.")
	refresh_button.name = "refresh"
	refresh_button.pressed.connect(refresh.bind(true))
	buttons.add_child(refresh_button)
	lands_button = _button("Lands", "Every land this week - kills, players, new players there now, busy or ignored - the next stir and why, and when players are on.")
	lands_button.name = "lands"
	lands_button.pressed.connect(_on_lands_pressed)
	buttons.add_child(lands_button)

	# THE WORLD'S SIGNS (0.186.0): a new one where the owner stands. One
	# already standing is changed by walking up to it and pressing E. On
	# the row above, not a row of its own: the World tab is the panel's
	# tallest, and the panel's height is already all the screen allows -
	# and "New sign", short, so the row still fits the panel's 370.
	place_sign_button = _button("New sign",
		"A new sign where you stand: type its words and Save. To change one, walk up to it and press E.")
	place_sign_button.name = "placesign"
	place_sign_button.pressed.connect(place_sign)
	buttons.add_child(place_sign_button)

	var foot := HBoxContainer.new()
	foot.name = "foot"
	foot.add_theme_constant_override("separation", 6)
	add_child(foot)
	move_hint_label = _label(MOVE_HINT, SAY_NOTE, false)
	move_hint_label.name = "movehint"
	move_hint_label.add_theme_font_size_override("font_size", 12)
	move_hint_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	move_hint_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	foot.add_child(move_hint_label)
	move_button = _button("Move things",
		"Drag what stands here - houses, signs, chests, trees - with the mouse, and Save it into the scene. Only in a game run from Godot (F5).")
	move_button.name = "movethings"
	move_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	move_button.pressed.connect(move_things)
	foot.add_child(move_button)

	lands_label = _label("", SAY_NOTE)
	lands_label.name = "lands"
	add_child(lands_label)
	recent_label = _label("", SAY_NOTE)
	recent_label.name = "recent"
	add_child(recent_label)
	say_label = _label("", SAY_NOTE)
	say_label.name = "say"
	add_child(say_label)


func _on_edited() -> void:
	edited = true


func place_sign() -> void:
	"""The World tab's New sign: the area's sign board opens the sign
	editor for a new sign where the owner stands (signboard.gd)."""
	var board: Node = get_tree().get_first_node_in_group(&"signboard")
	var me: Node2D = get_tree().get_first_node_in_group(&"player") as Node2D
	if board == null or me == null:
		_say_here("No sign can stand here - this area has no sign board.", SAY_BAD)
		return
	board.call(&"start_new", me.global_position)
	_say_here("A new sign where you stand: type its words and Save.", SAY_NOTE)


func move_things() -> Node:
	"""The World tab's Move things: the move tool over the area the owner
	stands in, and the panel out of the way. Null, and why on the tab, when
	it cannot open here."""
	var area: Node = get_tree().current_scene
	var why: String = MoveTool.refusal(Api.is_owner, in_editor, area)
	if why != "":
		_say_here(why, SAY_BAD)
		return null
	var tool: Node = get_tree().get_first_node_in_group(MoveTool.GROUP)
	if tool == null or tool.is_queued_for_deletion():
		tool = MoveTool.new()
		tool.set("area", area)
		area.add_child(tool)
	if close_panel.is_valid():
		close_panel.call()
	return tool


func _label(text: String, colour: Color, wraps: bool = true) -> Label:
	var label := Label.new()
	label.text = text
	if wraps:
		# A WRAPPING LABEL WITH NO WIDTH OF ITS OWN is measured at one word
		# a line, which made this tab 720 tall in a 626 window. Given the
		# tab's width, it is measured as it will be drawn.
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.custom_minimum_size = Vector2(WIDTH, 0)
	label.add_theme_color_override("font_color", colour)
	label.add_theme_font_size_override("font_size", 13)
	return label


func _spin(low: float, high: float, step: float, suffix: String) -> SpinBox:
	var box := SpinBox.new()
	box.min_value = low
	box.max_value = high
	box.step = step
	box.suffix = suffix.strip_edges()
	box.custom_minimum_size = Vector2(84, 0)
	return box


func _button(text: String, hint: String) -> Button:
	var button := Button.new()
	button.text = text
	button.tooltip_text = hint
	button.focus_mode = Control.FOCUS_NONE
	return button


func _say(line: String, colour: Color = SAY_NOTE, results: String = "") -> void:
	"""On the tab, and in the Results box: `results` there when given (a
	fuller line), else the same words. A line still in progress ("Saving...")
	is the tab's alone - say it with _say_here()."""
	_say_here(line, colour)
	if report.is_valid():
		report.call("[WORLD] " + (results if results != "" else line), colour)


func _say_here(line: String, colour: Color = SAY_NOTE) -> void:
	say_label.text = line
	say_label.add_theme_color_override("font_color", colour)


static func settings_text(settings: Dictionary) -> String:
	"""The settings in a line: 'Each stir lasts 3 h. On: hit harder 25%, more
	health 50%, ... Off: more XP.' - or 'Switched off.'"""
	if not bool(settings.get("on", false)):
		return "Switched off: nothing stirs."
	var on: Array[String] = []
	var off: Array[String] = []
	for effect in EFFECTS:
		var amount: float = float(settings.get(effect[1], effect[4]))
		var shown: String = ("%d%%" % roundi(amount)) if str(effect[3]) == "%" else (_times_text(amount) + "x")
		# "More XP" reads "more XP": only the first letter comes down.
		var words: String = str(effect[2]).left(1).to_lower() + str(effect[2]).substr(1)
		if bool(settings.get(effect[0], false)):
			on.append("%s %s" % [words, shown])
		else:
			off.append(words)
	var text: String = "Each stir lasts %d h." % int(settings.get("hours", 3))
	if not on.is_empty():
		text += " On: " + ", ".join(on) + "."
	if not off.is_empty():
		text += " Off: " + ", ".join(off) + "."
	return text


static func _times_text(value: float) -> String:
	"""1.5 -> '1.5', 2.0 -> '2', 1.25 -> '1.25'."""
	var text: String = "%.2f" % value
	while text.ends_with("0"):
		text = text.substr(0, text.length() - 1)
	return text.trim_suffix(".")


static func refusal(res: Dictionary) -> String:
	var status: int = int(res.get("status", 0))
	if status == 0:
		return "Could not reach the server."
	if status == 404:
		# Only the owner sees this tab, so a 404 here is a server from before
		# 0.46.0 - its update not pushed, or update_server.sh not run since.
		return "This server does not have the stirring lands yet (404). Update the server, then Refresh."
	return "The server refused (%d): %s" % [status, str(res.get("error", ""))]


# =============================================================================
# THE SERVER
# =============================================================================

func refresh(by_hand: bool = false) -> void:
	"""Read the settings and the world again. By hand (Refresh), what was read
	goes in the Results box; opening the panel reads quietly."""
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
		# What the controls hold now is not the server's, so nothing is sent
		# from them until a read works.
		answer = {}
		save_button.disabled = true
		status_label.text = "The stirring lands: not read."
		_say(refusal(res), SAY_BAD)
		return
	show_answer(res.get("data"))
	if by_hand:
		var data: Dictionary = res.get("data")
		var settings: Dictionary = data.get("settings", {}) if data.get("settings") is Dictionary else {}
		_say("Read from the server.", SAY_GOOD,
			"Read from the server. %s %s" % [status_text(data), settings_text(settings)]
			if bool(settings.get("on", false)) else "Read from the server. " + settings_text(settings))


func settings_from_controls() -> Dictionary:
	"""Every setting as the controls have it - what Save sends."""
	var out := {"on": on_switch.button_pressed, "hours": int(hours_box.value)}
	for effect in EFFECTS:
		out[effect[0]] = (effect_switches[effect[0]] as CheckBox).button_pressed
		var amount: float = (effect_amounts[effect[1]] as SpinBox).value
		# A percent, or a count stepped by ones (the swell), is a whole number.
		if str(effect[3]) == "%" or float(effect[6]) >= 1.0:
			out[effect[1]] = int(roundf(amount))
		else:
			out[effect[1]] = snappedf(amount, 0.01)
	return out


func save() -> void:
	if _busy or answer.is_empty():
		return
	_busy = true
	_say_here("Saving...")
	var res: Dictionary = await send.call(PATH, settings_from_controls())
	_busy = false
	if not is_instance_valid(self):
		return
	if not res.get("ok", false):
		_say(refusal(res), SAY_BAD)
		return
	var saved: Dictionary = res.get("data", {}) if res.get("data") is Dictionary else {}
	edited = false
	show_answer(saved)
	var now_set: Dictionary = saved.get("settings", {}) if saved.get("settings") is Dictionary else {}
	_say("Saved. The game hears it within one poll.", SAY_GOOD,
		"Saved - the game hears it within one poll. " + settings_text(now_set))


# =============================================================================
# WHAT IT SHOWS
# =============================================================================

func show_answer(data: Dictionary) -> void:
	answer = data
	var settings: Dictionary = data.get("settings", {}) if data.get("settings") is Dictionary else {}
	# KEPT WHILE EDITED: the owner's unsaved settings stay as typed.
	if not edited:
		on_switch.set_pressed_no_signal(bool(settings.get("on", false)))
		hours_box.set_value_no_signal(float(settings.get("hours", 3)))
		for effect in EFFECTS:
			(effect_switches[effect[0]] as CheckBox).set_pressed_no_signal(bool(settings.get(effect[0], false)))
			(effect_amounts[effect[1]] as SpinBox).set_value_no_signal(float(settings.get(effect[1], effect[4])))
	status_label.text = status_text(data)
	var state: Dictionary = data.get("state", {}) if data.get("state") is Dictionary else {}
	var land: int = int(state.get("element", 0))
	status_label.add_theme_color_override("font_color",
		Element.colour_for(land).lightened(0.35) if land != 0 else HEAD)
	lands_label.text = next_text(data) if data.get("next") is Dictionary else lands_text(data.get("lands", []))
	recent_label.text = recent_text(data.get("recent", []))
	save_button.disabled = false


static func status_text(data: Dictionary) -> String:
	var settings: Dictionary = data.get("settings", {}) if data.get("settings") is Dictionary else {}
	var state: Dictionary = data.get("state", {}) if data.get("state") is Dictionary else {}
	if not bool(settings.get("on", false)):
		return "Switched off: nothing stirs."
	var land: int = int(state.get("element", 0))
	if land == 0:
		return "Nothing is stirring."
	var left: int = maxi(0, int(state.get("ends_at", 0)) - int(data.get("now", state.get("now", 0))))
	return "The %s lands are stirring - %s left (stir %d)." % [Element.name_for(land).capitalize(),
		Lands.time_text(left), int(state.get("tick", 0))]


static func next_text(data: Dictionary) -> String:
	"""'Next to stir (15:00): Wind: the least hunted in the last day (2 kills)
	without new players in it - passing over Ice (1 new player), where they
	are learning.'"""
	var upcoming: Dictionary = data.get("next", {}) if data.get("next") is Dictionary else {}
	var now: int = int(data.get("now", 0))
	return "Next to stir (%s): %s" % [LocalTime.stamp(int(upcoming.get("at", now)), now), str(upcoming.get("reason", ""))]


func _on_lands_pressed() -> void:
	if not open_lands.is_valid() or not bool(open_lands.call()):
		_say("The Lands window opens from inside the game.", SAY_BAD)


static func lands_text(lands: Variant) -> String:
	"""'Hunted today: dark 12, light 0, ...' - the least hunted stirs next."""
	if not (lands is Array) or (lands as Array).is_empty():
		return ""
	var bits: Array[String] = []
	for row in lands:
		if row is Dictionary:
			bits.append("%s %d" % [str(row.get("name", "?")), int(row.get("kills", 0))])
	return "Kills in the last day: %s. The least hunted stirs next." % ", ".join(bits)


static func recent_text(recent: Variant) -> String:
	"""'Last stirs: 12 Fire, 11 Ice (by Tunacan), ...' - newest first; one
	stirred by hand names who did it."""
	if not (recent is Array) or (recent as Array).is_empty():
		return ""
	var bits: Array[String] = []
	for row in recent:
		if not (row is Dictionary):
			continue
		var who: String = str(row.get("chosen_by", ""))
		bits.append("%d %s%s" % [int(row.get("tick", 0)), str(row.get("name", "?")).capitalize(),
			" (by %s)" % who if who != "" else ""])
	return "Last stirs: %s." % ", ".join(bits)
