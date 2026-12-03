# leaveprompt.gd - "Leave the Endless?", with Leave and Stay (0.176.4).
#
# The owner, 2 Dec, after walking up the Endless's ladder by accident at stage
# 18 before taking his loot: "lets just add the confirmation to the ladder so
# player cant leave on accident". Leaving the Endless is to town, and coming
# back is a new Go - which empties the chest. Since 0.94.1 the ladder had
# asked once, by a line over the player's head, and the next step went: in
# the press of a long run a line is easy to miss and a second step easy to
# take.
#
# Now every step on the ladder holds the player and puts up this card (the
# Endless's chest asks it, endlesschest.gd holds_ladder()):
#
#   Leave   the ladder's own trip (ladder.gd leave())
#   Stay    the card goes, and the player stays
#
# Stepping off the ladder takes the card down too: nobody is asked about a
# ladder they are not on. Only a click or a tap answers it - its buttons take
# no keys, so the interact key pressed at the chest beside the ladder can
# never say Leave.
#
# The trade card's shape and look (tradeprompt.gd). Built by attach(), no
# class_name, so a fresh checkout needs no editor rescan.
extends PanelContainer

const COLOUR := Color(1.0, 0.86, 0.45)
const FONT_SIZE := 14
# JUST OVER THE BAR. The top of the screen holds the status strip and the
# Endless's own line ("Open the door and step through to begin."), and its
# middle the Start panel, which is up again after every run - just when a
# player walks to the ladder. Over the bar there is room.
const OVER_BAR := 12.0
# With no bar to stand on (the suite's card), this far up from the bottom.
const FROM_BOTTOM := 64.0

var hud: Node = null
# The ladder asked about and who stands on it; the card is up while both are.
var ladder: Node = null
var standing: Node = null
var words: Label = null
var leave_button: Button = null
var stay_button: Button = null


static func attach(on_hud: Node) -> Control:
	var card: Control = (load("res://src/ui/minigames/leaveprompt.gd") as GDScript).new()
	card.name = "leaveprompt"
	card.set("hud", on_hud)
	on_hud.add_child(card)
	return card


static func on(on_hud: Node) -> Node:
	"""The HUD's card, made the first time it is asked for."""
	if on_hud == null:
		return null
	var card: Node = on_hud.get_node_or_null("leaveprompt")
	return card if card != null else attach(on_hud)


func _init() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	add_child(row)
	words = Label.new()
	words.name = "words"
	words.add_theme_font_size_override("font_size", FONT_SIZE)
	words.add_theme_color_override("font_color", COLOUR)
	words.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(words)
	leave_button = _button("leave", "Leave", _on_leave)
	row.add_child(leave_button)
	stay_button = _button("stay", "Stay", clear)
	row.add_child(stay_button)
	set_process(false)


func _button(id: String, text: String, then: Callable) -> Button:
	var button := Button.new()
	button.name = id
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size = Vector2(72, 28)
	button.pressed.connect(then)
	return button


func _ready() -> void:
	# THE BAR'S LOOK: its theme and panel, as the trade card takes them.
	var nav: Control = hud.get_node_or_null("%navframe") as Control if hud != null else null
	if nav != null:
		theme = nav.theme
		var style: StyleBox = nav.get_theme_stylebox("panel")
		if style != null:
			add_theme_stylebox_override("panel", style)


static func words_for(place: String, held: int) -> String:
	"""What the card says: where you would leave, and the loot left behind."""
	var line: String = "Leave %s?" % place
	if held > 0:
		line += " Your chest holds %d - your next Go empties it." % held
	return line


func ask(text: String, on_ladder: Node, who: Node) -> void:
	ladder = on_ladder
	standing = who
	words.text = text
	if not visible:
		visible = true
		move_to_front()
	set_process(true)
	_place()


func clear() -> void:
	ladder = null
	standing = null
	visible = false
	set_process(false)


func asking() -> bool:
	return visible and ladder != null


func _process(_delta: float) -> void:
	if not still_on():
		clear()


func still_on() -> bool:
	"""Whether the one asked still stands on the ladder asked about."""
	if ladder == null or standing == null or not is_instance_valid(ladder) or not is_instance_valid(standing):
		return false
	var area: Area2D = ladder as Area2D
	var body: Node2D = standing as Node2D
	return area != null and body != null and area.is_inside_tree() and area.overlaps_body(body)


func _on_leave() -> void:
	var going: Node = ladder if ladder != null and is_instance_valid(ladder) else null
	clear()
	if going != null and going.has_method("leave"):
		going.call("leave")


func _place() -> void:
	if not is_inside_tree():
		return
	reset_size()
	var grow: float = 1.0
	if TouchControls.active:
		var menu: GDScript = load("res://src/ui/touchmenu.gd") as GDScript
		grow = clampf(float(menu.call("thumb_scale_of", self)), 1.0, 1.6)
	scale = Vector2(grow, grow)
	var screen: Vector2 = get_viewport_rect().size
	var floor_y: float = screen.y - FROM_BOTTOM
	var bar: Control = hud.get_node_or_null("%navframe") as Control if hud != null else null
	if bar != null and bar.is_visible_in_tree():
		floor_y = bar.get_global_rect().position.y
	position = Vector2(maxf(0.0, (screen.x - size.x * grow) / 2.0),
		maxf(0.0, floor_y - OVER_BAR - size.y * grow)).floor()
