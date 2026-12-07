# playermenu.gd - what you can do with somebody, wherever their name is
# clicked (0.43.0).
#
# The owner: "remember when clicking over a person should have add friend inv
# to guild or party and report button that syncs to our mod/dev/owner same
# thing in chat if i hover over some ones name". Three places show a name: the
# name over a player in the world (remoteplayer.gd), the Players window, and a
# line in chat. All three put these items in their menu, in this order, so a
# name means the same wherever it is:
#
#   Whisper, Add friend, Trade, Invite to party, Invite to guild,
#   then Report: one item per reason.
#
# A MENU THAT LOOKS LIKE THE GAME'S (0.186.0). The owner: "that menu looks ai
# we need to make it look more realistic". The name over a player opened a
# bare grey box - the HUD's menu never wore the game's theme - with five
# report reasons piled under the rest. Now every menu here wears the game's
# look (dress()): their name on top in gold, "Level 4 Mage" under it when the
# name came with it (head()), the five things to do, and one Report that
# opens its reasons beside it (fill(): a submenu whose picks arrive as the
# menu's own id_pressed, so every caller works as before).
#
# What each does lives where it already did - the Friends, Trade and Party
# windows, the guild's invite route - and CharacterHUD.player_action() sends
# each item there. A report about a PLAYER goes to POST /api/report/player and
# lands on that player's card on the staff Reports tab, beside any reported
# lines (app.py, report_player()); chat keeps its own "Report this message"
# for a line, which carries the line itself as the evidence.
extends RefCounted
class_name PlayerMenu


const WHISPER := 101
const FRIEND := 102
const TRADE := 103
const PARTY := 104
const GUILD := 105
const REPORT := 120

const REPORT_REASONS := [["spam", "Spam"], ["harassment", "Harassment"], ["hate", "Hate speech"],
	["cheating", "Cheating or scams"], ["other", "Something else"]]
const THEME_PATH := "res://assets/themes/rpg_ui_theme.tres"
const REPORT_MENU := "reportmenu"
# Not a pick: the "Level 4 Mage" line under the name.
const ABOUT := 99
const NAME_SIZE := 16


static func dress(menu: PopupMenu) -> void:
	"""The game's look - a dark box in a gold frame (rpg_ui_theme.tres) - on a
	menu that may sit under no themed window."""
	if menu.theme == null and ResourceLoader.exists(THEME_PATH):
		menu.theme = load(THEME_PATH) as Theme
	# The frame's rounded corners over nothing, not over the window's grey.
	menu.transparent_bg = true


static func about_line(about: Dictionary) -> String:
	"""'Level 4 Mage' from {"lvl", "cls"} - either alone, or "" with neither."""
	var parts: PackedStringArray = []
	if int(about.get("lvl", 0)) > 0:
		parts.append("Level %d" % int(about.get("lvl", 0)))
	var cls: String = str(about.get("cls", ""))
	if cls != "":
		parts.append(cls.capitalize())
	return " ".join(parts)


static func head(menu: PopupMenu, who: String, about: Dictionary = {}) -> void:
	"""Their name on top, and what they are under it when it is known."""
	dress(menu)
	# The name a little bigger than the theme's separator titles.
	menu.add_theme_font_size_override("font_separator_size", NAME_SIZE)
	menu.add_separator(who)
	var line: String = about_line(about)
	if line != "":
		menu.add_item(line, ABOUT)
		var at: int = menu.get_item_index(ABOUT)
		menu.set_item_disabled(at, true)


static func fill(menu: PopupMenu, who: String, whisper: bool = true, report: bool = true) -> void:
	"""Add the items for `who` to `menu` (after anything already in it)."""
	dress(menu)
	if whisper:
		menu.add_item("Whisper", WHISPER)
	menu.add_item("Add friend", FRIEND)
	menu.add_item("Trade", TRADE)
	menu.add_item("Invite to party", PARTY)
	if Party.is_member(who):
		var at: int = menu.get_item_index(PARTY)
		menu.set_item_disabled(at, true)
		menu.set_item_tooltip(at, "Already in your party.")
	menu.add_item("Invite to guild", GUILD)
	if report:
		menu.add_separator()
		var reasons: PopupMenu = menu.get_node_or_null(REPORT_MENU) as PopupMenu
		if reasons == null:
			reasons = PopupMenu.new()
			reasons.name = REPORT_MENU
			reasons.transparent_bg = true
			menu.add_child(reasons)
			# Its picks are the menu's: whoever listens to the menu hears them.
			reasons.id_pressed.connect(func(id: int) -> void: menu.id_pressed.emit(id))
		reasons.clear()
		for i in REPORT_REASONS.size():
			reasons.add_item(REPORT_REASONS[i][1], REPORT + i)
		menu.add_submenu_node_item("Report %s" % who, reasons)


static func reasons_of(menu: PopupMenu) -> PopupMenu:
	"""The Report submenu fill() put on `menu`, or null."""
	return menu.get_node_or_null(REPORT_MENU) as PopupMenu


static func action_of(id: int) -> Array:
	"""[what, reason] for a menu id: what is whisper, friend, trade, party,
	guild or report (with its reason), or "" for an id not from fill()."""
	match id:
		WHISPER:
			return ["whisper", ""]
		FRIEND:
			return ["friend", ""]
		TRADE:
			return ["trade", ""]
		PARTY:
			return ["party", ""]
		GUILD:
			return ["guild", ""]
	if id >= REPORT and id < REPORT + REPORT_REASONS.size():
		return ["report", REPORT_REASONS[id - REPORT][0]]
	return ["", ""]


static func is_ours(id: int) -> bool:
	return action_of(id)[0] != ""
