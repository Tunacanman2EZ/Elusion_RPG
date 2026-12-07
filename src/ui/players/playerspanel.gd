# playerspanel.gd — who is playing right now, and where.
#
# THE HONEST VERSION OF PRESENCE, and the wording is chosen to match what the
# server actually knows rather than what a player might assume. There are no
# positions on the server and no remote bodies in the client - you cannot see
# another player at all yet, which /api/players/nearby says in its own comment.
# What the server DOES know is which area a character is in, so that is what
# this shows: who is on, and whether they are in the room with you.
#
# The server says so itself, in a `precision` field, and this panel reads that
# field rather than hardcoding the word "area". When real positions arrive the
# route starts saying something else and the heading follows it, instead of
# going on promising a distance nobody ever measured.
#
# ANYONE CAN OPEN IT. No rank, no friends list, no guild - it is the "who else
# is here" list every game has. What it discloses is every online player's
# account name, character, level and area to every other player, which is what
# such a list IS, and no more than the nameplate already over their head.
#
# ONLINE MEANS THE HEARTBEAT, not a live session. A token lasts thirty days and
# survives the game being closed; the server filters on last_seen_at within
# ONLINE_WINDOW_SECONDS, which is three missed beats. This panel does not
# re-derive that - it asks and prints.
extends Control


# How often an open panel re-reads. The server calls somebody offline after 45
# seconds of silence, so refreshing slower than this would leave people on the
# list who had already gone. Same number as the friends panel, for the same
# reason, and it only runs while the panel is open.
const REFRESH_SECONDS := 15.0

# How a name is drawn - its player's colour, and the crown or MOD / DEV.
const NameTag := preload("res://src/shared/nametag.gd")

@onready var count_label: Label = get_node_or_null("%playerscount")
@onready var refresh_button: Button = get_node_or_null("%playersrefreshbutton")
@onready var close_button: Button = get_node_or_null("%playersclosebutton")
@onready var pvp_box: Control = get_node_or_null("%playerspvp")
@onready var pvp_label: Label = get_node_or_null("%playerspvplabel")
@onready var notice_label: Label = get_node_or_null("%playersnotice")
@onready var rows: VBoxContainer = get_node_or_null("%playersrows")

var _loading: bool = false

# RIGHT-CLICK A NAME: Whisper, Add friend, Trade. This window only asks - the
# HUD connects these to the chat window, the friends window and the trade
# window, which already know how to do each, so a second way to send a friend
# request cannot check names differently from the first.
signal whisper_asked(who: String)
signal friend_asked(who: String)
signal trade_asked(who: String)
# And, since 0.42.0, Invite to party (partypanel.gd).
signal party_asked(who: String)
# 0.43.0 (playermenu.gd): the guild's invite, and a report to staff.
signal guild_asked(who: String)
signal report_asked(who: String, reason: String)

# The menu's ids are PlayerMenu's (0.43.0): one menu for a name wherever it is.
const MENU_WHISPER := PlayerMenu.WHISPER
const MENU_FRIEND := PlayerMenu.FRIEND
const MENU_TRADE := PlayerMenu.TRADE
const MENU_PARTY := PlayerMenu.PARTY
const MENU_GUILD := PlayerMenu.GUILD
const ROW_HINT := "Right-click to whisper, add as a friend, trade or invite to your party"

var row_menu: PopupMenu = null
var _menu_who: String = ""
# (0.186.0) Each row's entry by account, lower-cased: the level for the menu's
# "Level 4" under the name (PlayerMenu.head()).
var _entries: Dictionary = {}


# Drag by the header, resize from any edge, and come back where it was left.
# One component for all sixteen panels - see src/shared/panelwindow.gd for why
# this is not thirty lines copied into each of them.
#
# HELD IN A MEMBER, not discarded. It is a RefCounted carrying the drag state
# and the signal connections; letting it go frees it and the panel quietly
# stops responding.
var _window: PanelWindow


func _ready() -> void:
	_window = PanelWindow.attach(self, "players")
	visible = false

	if refresh_button != null and not refresh_button.pressed.is_connected(_on_refresh_pressed):
		refresh_button.pressed.connect(_on_refresh_pressed)
	if close_button != null and not close_button.pressed.is_connected(close):
		close_button.pressed.connect(close)

	var timer := Timer.new()
	timer.name = "PlayersRefresh"
	timer.wait_time = REFRESH_SECONDS
	timer.one_shot = false
	timer.autostart = true
	timer.timeout.connect(_on_refresh_timeout)
	add_child(timer)


# =============================================================================
# OPENING AND CLOSING
# =============================================================================

func toggle() -> void:
	if visible:
		close()
	else:
		open()


func open() -> void:
	visible = true
	_set_notice("")
	_load()


func close() -> void:
	visible = false


func _on_refresh_timeout() -> void:
	# ONLY WHILE OPEN. A panel nobody has looked at should not be polling a
	# route every fifteen seconds for the whole session - the same rule the
	# guild panel states where it is built on first use.
	if visible:
		_load()


func _on_refresh_pressed() -> void:
	_load()


# =============================================================================
# THE LIST
# =============================================================================

func _load() -> void:
	# ONE AT A TIME. The refresh button and the timer can land together, and two
	# replies arriving out of order would paint the older one last.
	if _loading:
		return
	_loading = true

	var res: Dictionary = await Api.get_json("/api/players/online", Api.PROBE_TIMEOUT)

	# PAST AN AWAIT. The panel may have been closed, or the scene changed, while
	# the request was out - see the measured table in combat.gd for why the
	# is_inside_tree() half is the one that fires.
	if not is_instance_valid(self) or not is_inside_tree():
		return
	_loading = false

	if not res.get("ok", false):
		_set_notice("Could not read the list. The server may be busy.")
		return

	var data: Dictionary = res.get("data", {}) if res.get("data") is Dictionary else {}
	var players: Array = data.get("players", []) if data.get("players") is Array else []

	_set_notice("")
	_paint_pvp(bool(data.get("pvp", false)))

	if count_label != null:
		count_label.text = "%d online" % int(data.get("online", players.size()))

	if rows == null:
		return
	for child in rows.get_children():
		child.queue_free()

	if players.is_empty():
		# NOT AN ERROR, and worded so it does not read like one. An empty list on
		# a small server at four in the morning is the truth.
		rows.add_child(_plain("Nobody else is playing right now."))
		return

	# HERE FIRST, THEN ELSEWHERE. The server marks with_you rather than making
	# this compare area strings, so the grouping cannot disagree with the answer
	# the server gave about its own precision.
	var here: Array = []
	var away: Array = []
	for entry in players:
		if not (entry is Dictionary):
			continue
		if bool(entry.get("with_you", false)):
			here.append(entry)
		else:
			away.append(entry)

	var where: String = str(data.get("area", ""))
	if not here.is_empty():
		var heading: String = "Nearby"
		if str(data.get("precision", "area")) == "area" and where != "":
			# THE SERVER'S OWN WORD FOR HOW PRECISE THIS IS. It says "area"
			# today, so the heading says the room rather than implying a
			# distance nobody measured.
			heading = "In %s with you" % AreaRegistry.display_name(where)
		rows.add_child(_heading(heading))
		for entry in here:
			rows.add_child(_row(entry))

	if not away.is_empty():
		rows.add_child(_heading("Elsewhere"))
		for entry in away:
			rows.add_child(_row(entry))


# The box behind a row, and the brighter one behind YOUR row.
#
# BOTH ARE THEME VARIATIONS RATHER THAN StyleBoxFlats BUILT HERE, and that is
# the same argument Api owns colour_for_role and GUILD_TAG_COLOUR for: a colour
# written at the call site is a colour that stops matching the moment the theme
# moves. rpg_ui_theme.tres already carries both of these and the rest of the UI
# already wears them - PanelStatBg is the stat chip, PanelSub is the PvP banner.
#
# THE SUBTLE ONE IS THE DEFAULT ON PURPOSE. PanelStatBg is a translucent fill
# with no border, so a list of twenty reads as twenty rows. PanelSub has a 2px
# border, and twenty of those inside a panel that already has a border is a
# stack of boxes competing with the frame around them - which is why the one
# with the border is spent on the single row worth finding fast.
const ROW_BOX := &"PanelStatBg"
const OWN_ROW_BOX := &"PanelSub"

# Breathing room inside the box. Without it the text sits on the border.
const ROW_PAD_X := 6
const ROW_PAD_Y := 3


static func row_name(who: String, character: String) -> String:
	"""The account, and the character in brackets when it is called something
	else. "Tunacan  (Tunacan)" said one name twice (the window sweep, 0.88.0);
	most players name their first character after themselves."""
	if character == "" or character.to_lower() == who.to_lower():
		return who
	return "%s  (%s)" % [who, character]


func _row(entry: Dictionary) -> Control:
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 6)

	var who: String = str(entry.get("username", "?"))
	var character: String = str(entry.get("name", ""))
	_entries[who.to_lower()] = entry
	# THE SAME NAME THE WORLD DRAWS: their own colour, and the crown or MOD /
	# DEV in front. nametag.gd is shared by chat, friends and the guild roster,
	# because a fourth opinion about what staff look like is how they stop
	# being recognisable.
	var name_label: Label = NameTag.add_to(line,
		row_name(who, character),
		str(entry.get("role", "player")), entry.get("name_hue"))
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	# WHO THEY RUN WITH, in its own label rather than glued onto the name. The
	# name label above expands to fill and would push the tag off the edge on a
	# long character name; a separate label keeps the tag and the level column
	# together at the right, where the eye is already scanning for facts about
	# the row rather than for the person's name.
	#
	# ADDED ONLY WHEN THERE IS ONE. An empty bracket pair beside everybody in no
	# guild would be a column of nothing, and the server sends "" rather than a
	# null precisely so this is one test.
	var tag: String = Api.guild_tag_text(str(entry.get("guild_tag", "")))
	if tag != "":
		var guild_label := Label.new()
		guild_label.text = tag
		guild_label.add_theme_font_size_override("font_size", 10)
		# THE SAME VIOLET AS THE CHAT LINE AND THE BOARD. Api owns it for the
		# same reason it owns colour_for_role: a guild that is a different
		# colour on each screen is not recognisable on any of them.
		guild_label.add_theme_color_override("font_color", Api.GUILD_TAG_COLOUR)
		guild_label.tooltip_text = "In %s" % str(entry.get("guild", tag))
		# PASS, not STOP: the tooltip still shows, and a right-click on the tag
		# still reaches the row's menu instead of stopping here.
		guild_label.mouse_filter = Control.MOUSE_FILTER_PASS
		line.add_child(guild_label)

	var where := Label.new()
	var area: String = str(entry.get("area", ""))
	where.text = "lvl %d  %s" % [int(entry.get("level", 1)), AreaRegistry.display_name(area)]
	where.add_theme_font_size_override("font_size", 11)
	where.add_theme_color_override("font_color", Color(0.62, 0.58, 0.52))
	line.add_child(where)

	var box: Control = _boxed(line, _is_me(entry))
	# NOT ON YOUR OWN ROW - nobody whispers, befriends or trades with themselves,
	# and the server refuses all three. Not on a row with no account name either.
	if who != "" and who != "?" and not _is_me(entry):
		box.tooltip_text = ROW_HINT
		box.gui_input.connect(_on_row_input.bind(who, box))
	return box


# =============================================================================
# THE RIGHT-CLICK MENU
# =============================================================================

func _on_row_input(event: InputEvent, who: String, box: Control) -> void:
	# A TAP TOO, ON A TOUCH SCREEN (0.56.0): a phone has no right button, and the
	# list was the one place it could not open somebody's menu. A mouse's left
	# click still opens nothing, as it never has.
	var click := event as InputEventMouseButton
	if click == null or not click.pressed:
		return
	var tapped: bool = click.button_index == MOUSE_BUTTON_LEFT and TouchControls.active
	if click.button_index != MOUSE_BUTTON_RIGHT and not tapped:
		return
	box.accept_event()
	open_row_menu(who)


func _ensure_row_menu() -> PopupMenu:
	if row_menu == null:
		row_menu = PopupMenu.new()
		row_menu.name = "rowmenu"
		add_child(row_menu)
		row_menu.id_pressed.connect(_on_row_menu_id)
	return row_menu


func open_row_menu(who: String) -> void:
	"""The menu for one player, at the mouse. Same shape as the chat log's name
	menu: their name on top, then what you can do."""
	if who == "" or (Api.username != "" and who.to_lower() == Api.username.to_lower()):
		return
	var menu: PopupMenu = _ensure_row_menu()
	menu.clear()
	_menu_who = who
	PlayerMenu.head(menu, who, _about(who))
	# THE SAME ITEMS AS EVERY OTHER NAME (playermenu.gd, 0.43.0).
	PlayerMenu.fill(menu, who)
	menu.reset_size()
	if is_inside_tree():
		menu.position = Vector2i(get_viewport().get_mouse_position())
		menu.popup()


func _about(who: String) -> Dictionary:
	"""What the list says of `who` for the menu's second line."""
	var entry: Dictionary = _entries.get(who.to_lower(), {})
	return {"lvl": int(entry.get("level", 0)), "cls": str(entry.get("class", ""))}


func _on_row_menu_id(id: int) -> void:
	var who: String = _menu_who
	if who == "":
		return
	var chosen: Array = PlayerMenu.action_of(id)
	match chosen[0]:
		"whisper":
			whisper_asked.emit(who)
		"friend":
			friend_asked.emit(who)
		"trade":
			trade_asked.emit(who)
		"party":
			party_asked.emit(who)
		"guild":
			guild_asked.emit(who)
		"report":
			report_asked.emit(who, str(chosen[1]))


func _boxed(line: Control, mine: bool) -> Control:
	"""`line`, on a background.

	A PanelContainer around a MarginContainer around the row. The margin is a
	node rather than content_margin on the style because BOTH variations are
	shared with other screens - PanelStatBg is the stat chip and PanelSub is the
	PvP banner - and padding written into the style would follow them there.
	Padding is this list's business; the fill and the border are the theme's."""
	var box := PanelContainer.new()
	# PASS, not the PanelContainer's STOP (0.56.0): the row still hears its own
	# clicks, and a swipe over it reaches the scroll - on a phone the list could
	# not be swiped where there were rows.
	box.mouse_filter = Control.MOUSE_FILTER_PASS
	box.theme_type_variation = OWN_ROW_BOX if mine else ROW_BOX

	var pad := MarginContainer.new()
	pad.add_theme_constant_override("margin_left", ROW_PAD_X)
	pad.add_theme_constant_override("margin_right", ROW_PAD_X)
	pad.add_theme_constant_override("margin_top", ROW_PAD_Y)
	pad.add_theme_constant_override("margin_bottom", ROW_PAD_Y)

	box.add_child(pad)
	pad.add_child(line)
	return box


func _is_me(entry: Dictionary) -> bool:
	"""Is this row the person reading it?

	THE ACCOUNT NAME, NOT THE CHARACTER NAME. One account can have several
	characters and nothing stops two accounts naming a character the same thing,
	so matching on `name` would highlight a stranger. `username` is what the
	server keys the session on and what Api.username holds.

	CASE-INSENSITIVE, because the users table is declared COLLATE NOCASE - the
	server treats Tunacan and tunacan as one account, so a case-sensitive test
	here could fail to find you in your own list depending on how you typed it
	at the login screen.

	AN EMPTY Api.username MATCHES NOBODY. It is empty before login and after
	sign-out, and `"" == ""` against an absent username would put the bright box
	on a row belonging to somebody else."""
	if Api == null or Api.username == "":
		return false
	return str(entry.get("username", "")).to_lower() == Api.username.to_lower()


func _heading(text: String) -> Control:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 11)
	label.add_theme_color_override("font_color", Color(0.95, 0.85, 0.6))
	return label


func _plain(text: String) -> Control:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 11)
	label.add_theme_color_override("font_color", Color(0.7, 0.66, 0.6))
	return label


func _paint_pvp(on: bool) -> void:
	# SHOWN HERE BECAUSE THIS IS WHERE PLAYERS ARE. A rule about whether other
	# people may hurt you belongs on the screen listing the other people.
	#
	# THE WORDING IS DELIBERATELY EXACT. The switch is real and the server holds
	# it, but nothing can damage another player yet - there are no positions on
	# the server and no remote bodies here. Saying "PvP is on" without the second
	# half would be this panel making a promise the game cannot keep, which is
	# the same failure as a comment describing a wire nobody ran.
	if pvp_box == null:
		return
	pvp_box.visible = on
	if on and pvp_label != null:
		# THE WORLD'S OWN WORDING, matching the line that goes out in chat, with
		# the honest half after it. "Hostile" is the event; "cannot hurt them
		# yet" is the truth, and a panel that printed only the first would be
		# promising combat this game does not have.
		pvp_label.text = "The owner has gone hostile. Nobody can damage anybody" \
			+ " yet - the switch is set and the combat is not built."


func _set_notice(text: String) -> void:
	if notice_label == null:
		return
	notice_label.text = text
	notice_label.visible = text != ""
