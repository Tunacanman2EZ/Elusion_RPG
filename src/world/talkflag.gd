# talkflag.gd - A FLAG THAT STARTS THE HERO TALKING (0.186.1).
#
# The owner: "when we deleted the teleporter we got rid of dialog for
# characters i want those dialog to pop up soon as the enter town", with a
# picture of the road's end where it meets the town square - "this should be
# the flag for it to start this spot" - and "so we have dialog at the spawn
# and right there". The hero still talks at the spawn (elusion.gd,
# Talk.arrive()); walking onto this box - an Area2D in the town scene, to
# move or size in the editor - starts the NEXT part of the same arrival
# scene (data/story/arrive_elusion/<class>.txt, a part between each ---),
# FLAG_DELAY after. Once a visit to the area: the box is spent when it
# starts one, and only for the playing character (the "player" group). A
# talk already going leaves it unspent, to try the next time it is walked
# onto. A hero with no part left says nothing - add a --- part to say more.
extends Area2D

const Talk := preload("res://src/shared/talk.gd")
const FLAG_DELAY := 0.3

# The arrival scene it says the next part of: the area's own, unless set.
@export var scene: String = ""

var spent: bool = false


func _ready() -> void:
	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node) -> void:
	if spent or not body.is_in_group(&"player"):
		return
	start_talk()


func start_talk(for_class: String = "") -> Node:
	"""The next part of the arrival scene, said by the hero, or null (spent,
	a talk already going, or no part left)."""
	if spent:
		return null
	var area: Node = get_parent()
	while area != null and area.scene_file_path == "":
		area = area.get_parent()
	if area == null:
		return null
	if area.get_children().any(func(child: Node) -> bool: return child.get_script() == Talk):
		return null
	var talk: Node = Talk.arrival(area, for_class, scene)
	spent = true
	if talk != null:
		talk.set("wait_left", FLAG_DELAY)
	return talk
