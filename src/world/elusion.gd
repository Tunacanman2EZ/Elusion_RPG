# elusion.gd main game scene controller — spawns the active player character based on
# the slot selected at character select, then wires its signals into
# GameState for the rest of the game to react to.
#
# the player is fully driven by signals: combat, XP, gold, movement all
# emit through GameState so any system (achievements, multiplayer sync,
# analytics) can subscribe without coupling to the player directly.
#
# y-sort: the player spawns into ysortworld/player so it depth-sorts against
# pre-placed enemies. everything upright (player, enemies, projectiles, pets,
# props) lives under the y-sorted ysortworld container.
extends Node2D


# =============================================================================
# STATE
# =============================================================================

# reference to the currently active player node — set on spawn, freed on logout
const Talk := preload("res://src/shared/talk.gd")

var current_player: Node = null

# HUD canvas layer that displays bars and owns the lazy-instantiated panels.
# resolved on _ready via the @onready binding.
@onready var active_char_ui = $hudcontrol


# =============================================================================
# LIFECYCLE
# =============================================================================

func _ready() -> void:
	# no "ELUSION READY CALLED" line here any more. It only ever said that a
	# function had started, which the [WORLD] line in spawn_player_from_selection()
	# already implies — and that one also says whether the spawn actually
	# worked, which is the part worth reading.
	spawn_player_from_selection()
	# THE HERO SAYS SOMETHING ON ARRIVING (0.171.0): the next part of
	# data/story/arrive_elusion/ for their class, or of after_death/ when they
	# come back from dying (talk.gd); signing in says the first part at most.
	Talk.arrive(self, Talk.came_back_from_death(), "", Talk.just_signed_in())


# =============================================================================
# PLAYER SPAWN
# =============================================================================

func spawn_player_from_selection() -> void:
	# instantiates the character scene matching the slot selected at
	# character select, parents it into the y-sorted player container so it
	# depth-sorts correctly against pre-placed enemies, then wires signals.
	var slot_idx: int = CharacterData.active_character_index

	# preloaded character scenes — array index matches slot index, so
	# warrior is always slot 0, mage always slot 1, etc.
	var scenes := [
		preload("res://scene/characters/warrior.tscn"),  # slot 0
		preload("res://scene/characters/mage.tscn"),     # slot 1
		preload("res://scene/characters/tank.tscn"),     # slot 2
		preload("res://scene/characters/healer.tscn"),   # slot 3
	]

	if slot_idx < 0 or slot_idx >= scenes.size():
		push_error("no valid character slot selected! index: %d" % slot_idx)
		return

	# clean up any existing player (e.g., on re-spawn after a death revive)
	if current_player and current_player.is_inside_tree():
		current_player.queue_free()

	# instantiate the chosen character scene
	var player: Node = scenes[slot_idx].instantiate()
	if player == null:
		push_error("player scene failed to instance!")
		return

	# locate the spawn marker placed in the editor — without it we can't
	# position the player and the spawn aborts
	var spawn: Node = get_node_or_null("playerspawn")
	if spawn == null:
		push_error("playerspawn node not found!")
		return

	# resolve the spawn container. the player MUST land inside ysortworld's
	# sort space to depth-sort against enemies. prefer ysortworld/player,
	# fall back to ysortworld, then to self (degraded but non-crashing).
	var spawn_parent: Node = self
	var ysort_world: Node = get_node_or_null("ysortworld")
	if ysort_world != null:
		var player_container: Node = ysort_world.get_node_or_null("player")
		spawn_parent = player_container if player_container != null else ysort_world

	# position then attach. attach last so player._ready() runs with the
	# correct global_position when CharacterData.load_character_state(self)
	# pulls saved stats onto the instance.
	player.global_position = arrival_spot(spawn, get_node_or_null("portalarrival"), _active_slot())
	spawn_parent.add_child(player)
	current_player = player

	if OS.is_debug_build():
		# names the container the player ACTUALLY landed in, not the one we
		# hoped for. This is the line that would have caught the ysortworld
		# typo in a single launch: a misspelled node name does not raise
		# anything, get_node_or_null just returns null and the fallback above
		# quietly parents the player to the scene root. The only symptom is
		# the player drawing over everything instead of sorting against it,
		# which is easy to mistake for a z-index problem and hunt in the
		# wrong file for an hour.
		var fallback_note: String = ""
		if spawn_parent == self:
			fallback_note = "  (FALLBACK — no ysortworld, Y-sorting is OFF)"
		print("[WORLD] elusion — %s into %s%s" % [
			player.name,
			spawn_parent.name,
			fallback_note,
		])

	_attach_player_to_hud()


# WHERE TO LAND (0.191.0; Lord, a player: arriving in town - from the field,
# by teleport, after dying - put him back at the old start, a long walk from
# the field portal). Every arrival lands on the path just below the portal
# ("portalarrival", clear of its doorway, so nobody is sent straight back
# out). A brand-new character - level 1, no XP yet - still starts at
# "playerspawn", where the town's story begins. A teleport to a player moves
# them on from here as before (characterhud.gd).
static func arrival_spot(start: Node, by_portal: Node, slot: Variant) -> Vector2:
	var start_at: Vector2 = (start as Node2D).global_position if start is Node2D else Vector2.ZERO
	if not (by_portal is Node2D) or is_brand_new(slot):
		return start_at
	return (by_portal as Node2D).global_position


static func is_brand_new(slot: Variant) -> bool:
	if not (slot is Dictionary):
		return true
	return int(slot.get("level", 1)) <= 1 and int(slot.get("xp", 0)) <= 0


func _active_slot() -> Variant:
	var index: int = CharacterData.active_character_index
	if index < 0 or index >= CharacterData.character_slots.size():
		return null
	return CharacterData.character_slots[index]


# =============================================================================
# GLOBAL EVENT RELAY  (REMOVED)
# =============================================================================
# This file used to carry a _wire_player_signals() that bridged the player's
# own signals onto GameState's global bus. It was deleted, along with the
# identical copies in the other two world scripts, because NOTHING SUBSCRIBED
# TO THAT BUS - see the note in gamestate.gd.
#
# The worst of it was player_moved: player.gd emits `moved` on every physics
# frame it is walking, which at 180 ticks/second meant 180 lambda dispatches
# and 180 three-argument signal emissions a second, all arriving nowhere.
#
# gamestate.gd still declares the signals, and its comment explains exactly how
# to wire this back when there is something on the other end.


func _attach_player_to_hud() -> void:
	# hands the player reference to the HUD so stat bars can poll for
	# changes AND so the inventory panel can populate from inventory_data
	# on first open.
	if active_char_ui and active_char_ui.has_method("set_active_character"):
		active_char_ui.set_active_character(current_player)
