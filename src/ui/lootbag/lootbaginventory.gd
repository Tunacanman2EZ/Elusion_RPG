# lootbaginventory.gd — the draggable loot-bag panel.
#
# THIS PANEL ASKS. IT NO LONGER TELLS.
# ------------------------------------
# It used to move items itself: double-click took the stack out of the loot
# container and put it in the player's inventory, right there on the player's
# machine, and the next save simply told the server what was now being carried.
# The server had rolled the loot and then had no idea what happened to it.
#
# Now the bag's real contents are rows on the server (loot_bags /
# loot_bag_items), this panel renders a copy, and taking something is
#
#     POST /api/loot/take {bag_id, position}
#
# which checks the bag is yours, that it still holds that cell, and moves the
# item into your backpack or your balance. What comes back is what happened, and
# that is what gets applied here — including the gold and lusion TOTALS rather
# than the amounts, so a response this client misses is corrected by the next
# one it gets instead of being lost on the following save.
#
# POSITION IS THE GRID CELL, ON BOTH SIDES
# ----------------------------------------
# InventoryContainer.load_save_array() writes index i into slot i and reads a
# null entry as an empty cell, so handing it a position-aligned array makes
# slot_index the server's position with no map to keep in sync. That is why
# _load_contents() below pads to LOOT_SIZE and assigns by index instead of
# appending: the old version skipped entries it could not resolve, which
# silently shifted everything after them one cell to the left.
#
# DRAGGING OUT IS BLOCKED, AND THAT IS THE POINT
# ----------------------------------------------
# A drag moves a stack between containers synchronously, with no request. Left
# enabled it would be a duplication bug the moment the server owned the bag:
# drag the potion into your backpack, then double-click the same cell and be
# handed it again, because the server was never told about the drag. So this
# panel's slots are marked "lootbag" in open_for_bag() and InventorySlot refuses
# to start a drag from one. Double-click is how items leave a bag.
#
# AUTO-CLOSE ON DISTANCE:
# lootbag.gd emits player_left_range when the player who has this panel open
# walks out of its Area2D. we connect to that signal in open_for_bag() and route
# it straight into _on_close_pressed() — the exact same close path the X button
# uses — so there's only ever one way this panel actually closes, not two
# divergent ones. the connection is torn down in _disconnect_world_bag_signal(),
# called both when closing normally and before wiring a new bag, so a stale
# connection to a previous (possibly despawned) bag can never fire against
# whatever bag the panel is currently pointed at.
extends Control


# NINE CELLS, three rows of three, and the server's LOOT_BAG_CAPACITY must match.
# It was six, and a boss bag's coins, gear, potion and pet ran past that.
const LOOT_SIZE := 9
const LUSION_ITEM_ID := "lusions"

# Matches Combat.KILL_TIMEOUT's reasoning. A take is a request the player made
# and is watching for, so it earns more patience than a background probe — but
# not the full ten seconds, because ten seconds of a frozen loot panel reads as
# a broken game rather than a slow one.
const TAKE_TIMEOUT := 4.0


@onready var loot_container: Node = %lootcontainer
@onready var close_button: Button = %closebutton
@onready var take_all_button: Button = get_node_or_null("%takeallbutton")

# Cells per row. The grid shows only the rows its items reach, so a bag with
# one piece of gear and a coin is one row tall, not two with a blank under it.
const LOOT_COLUMNS := 3

# A CHEST IS SHOWN HERE TOO (0.93.4): the Endless's chest in its corridor
# (endlesschest.gd) is a world "bag" whose panel_cells, panel_columns and
# panel_title say its size and name - 36 cells, six wide, "Your chest" - and
# whose id, "chest:endless:0", /api/loot/take reads as the chest's. A world bag
# without them is a loot bag: LOOT_SIZE, LOOT_COLUMNS, "Loot Bag".
const BAG_TITLE := "Loot Bag"
var _cells: int = LOOT_SIZE
var _columns: int = LOOT_COLUMNS

# While Take all is walking the bag, so a second press cannot start a second
# walk over the same cells.
var _taking_all: bool = false

# THE SUITE'S DOOR INTO A TAKE. Left invalid in the game, where a take is
# Api.post("/api/loot/take"). The suite sets it to answer as the server would,
# so Take all's order and its stop-and-skip rules are tested without a server.
var take_request: Callable = Callable()


var _world_bag: Node = null
var _player: Node = null
var _loading: bool = false

# The server's id for the bag this panel is currently pointed at.
var _bag_id: String = ""

# One take at a time. A double-click on a second cell while the first request is
# still out would be two claims against a bag neither of them has seen the state
# of — and the second would be applied to a grid that is about to be redrawn.
var _taking: bool = false


func _notify(message: String) -> void:
	# mirrors inventoryscreen.gd's funnel. _player is whoever opened this bag
	# (set by open_for_bag), and it is null whenever the panel is closed.
	if is_instance_valid(_player) and _player.has_method("show_notice"):
		_player.show_notice(message)


func _notify_player(player: Node, message: String) -> void:
	# Same thing against a CAPTURED reference rather than _player — used after
	# an await, where the panel may already have moved to another bag or closed.
	# The caller must have collapsed a freed reference to null first: GDScript
	# checks argument types at the CALL boundary, so a freed object fails before
	# this function's body gets a turn. Same trap as combat.gd's _notify().
	if is_instance_valid(player) and player.has_method("show_notice"):
		player.show_notice(message)


# =============================================================================
# LIFECYCLE
# =============================================================================

# Drag by the header, resize from any edge, and come back where it was left.
# One component for all sixteen panels - see src/shared/panelwindow.gd for why
# this is not thirty lines copied into each of them.
#
# HELD IN A MEMBER, not discarded. It is a RefCounted carrying the drag state
# and the signal connections; letting it go frees it and the panel quietly
# stops responding.
var _window: PanelWindow


func _ready() -> void:
	_window = PanelWindow.attach(self, "lootbag")
	if close_button != null and not close_button.pressed.is_connected(_on_close_pressed):
		close_button.pressed.connect(_on_close_pressed)

	if loot_container.has_signal("inventory_changed"):
		if not loot_container.inventory_changed.is_connected(_on_container_changed):
			loot_container.inventory_changed.connect(_on_container_changed)

	if loot_container.has_signal("slot_double_clicked"):
		if not loot_container.slot_double_clicked.is_connected(_on_slot_double_clicked):
			loot_container.slot_double_clicked.connect(_on_slot_double_clicked)

	if take_all_button != null and not take_all_button.pressed.is_connected(_on_take_all_pressed):
		take_all_button.pressed.connect(_on_take_all_pressed)

	visible = false


func take_all_hint() -> String:
	"""Said on Take all: the key does it too (0.93.3), named as bound."""
	return "Or press %s again" % ControlsPanel.action_key("interact")


# =============================================================================
# OPEN / CLOSE
# =============================================================================

func open_for_bag(world_bag: Node, player: Node) -> void:
	# THE BAG THIS WINDOW SHOWED IS CLOSED PROPERLY FIRST (0.191.0). Opening a
	# second bag used to swap the window straight over, so the first was never
	# told: it stayed "open" with its despawn timer paused, and E on it took
	# "all" from a window that now showed the other bag - nothing happened, and
	# the bag sat there for good (the owner: "look deeper into e"). Now the
	# first bag keeps what is left in it, is told the window has gone, and its
	# timer runs again - exactly as the X does.
	if visible and is_instance_valid(_world_bag) and _world_bag != world_bag:
		_mirror_to_bag()
		if _world_bag.has_method("notify_panel_closed"):
			_world_bag.notify_panel_closed()

	# tear down any leftover connection to a PREVIOUS bag before pointing
	# this panel at a new one — prevents a stale signal from an old bag
	# ever reaching _on_close_pressed() once we've moved on.
	_disconnect_world_bag_signal()

	_world_bag = world_bag
	_player = player
	_taking = false

	_bag_id = str(world_bag.get_bag_id()) if world_bag.has_method("get_bag_id") else ""
	if _bag_id == "":
		# Nothing here works without it, and the failure is worth naming: a bag
		# the server never registered refuses every take, and the player
		# deserves better than clicking at it and wondering.
		push_warning("LootBagInventory: bag has no server id — every take will be refused")

	_cells = int(world_bag.get("panel_cells")) if "panel_cells" in world_bag else LOOT_SIZE
	_columns = int(world_bag.get("panel_columns")) if "panel_columns" in world_bag else LOOT_COLUMNS
	if loot_container.has_method("resize_grid"):
		loot_container.resize_grid(_columns, ceili(float(_cells) / float(maxi(_columns, 1))))
	var header: Label = get_node_or_null("mainpanel/margincontainer/vboxcontainer/headerpanel/hboxcontainer/headerlabel")
	if header != null:
		header.text = str(world_bag.get("panel_title")) if "panel_title" in world_bag else BAG_TITLE

	_loading = true
	_load_contents(world_bag.get_contents())
	_loading = false

	# EVERY SLOT IN THIS PANEL IS A LOOT SLOT, and InventorySlot refuses to start
	# a drag from one — see the header. Done here rather than in the scene
	# because the slots are instantiated at runtime by InventoryContainer.
	if loot_container.has_method("set_slot_type"):
		loot_container.set_slot_type("lootbag")

	visible = true
	if take_all_button != null:
		take_all_button.tooltip_text = take_all_hint()

	# snap the panel's size to its real content (header + 6-slot grid) instead
	# of whatever fixed size was last set in the editor. only works correctly
	# now that lootscroll (a ScrollContainer) has been removed from the
	# hierarchy — ScrollContainers don't propagate their child's actual size
	# upward, which is what caused the dead space below the grid. called after
	# visible = true since Godot needs the control to be visible to compute an
	# accurate combined minimum size.
	reset_size()

	# listen for the bag telling us the player walked out of range.
	if _world_bag != null and _world_bag.has_signal("player_left_range"):
		if not _world_bag.player_left_range.is_connected(_on_close_pressed):
			_world_bag.player_left_range.connect(_on_close_pressed)


func showing(world_bag: Node) -> bool:
	"""Whether this panel is on screen for `world_bag` - lootbag.gd asks
	before a second press of interact takes all (0.93.3)."""
	return visible and world_bag != null and _world_bag == world_bag


func close_panel() -> void:
	"""The public name for "shut this", which the HUD's Escape calls. The x and
	walking out of range come through _on_close_pressed(); calling a private
	handler from another script is how a rename turns into a silent no-op."""
	_on_close_pressed()


func _on_close_pressed() -> void:
	_mirror_to_bag()

	# tell the bag we're closed, regardless of why (X button, walked away,
	# etc.) — is_instance_valid guards against the bag already being freed
	# (e.g. this fires as part of the empty-bag despawn path too, where the bag
	# is gone or about to be). see notify_panel_closed() in lootbag.gd for why
	# this matters beyond the despawn-pause: it's also the only thing that
	# resets _is_open when closing via X while still standing in range, since
	# that path never triggers body_exited.
	if is_instance_valid(_world_bag) and _world_bag.has_method("notify_panel_closed"):
		_world_bag.notify_panel_closed()

	_disconnect_world_bag_signal()
	visible = false
	_world_bag = null
	_bag_id = ""


func _disconnect_world_bag_signal() -> void:
	# shared cleanup so the player_left_range connection never outlives its
	# usefulness — called before wiring a new bag AND when closing.
	if _world_bag != null and _world_bag.has_signal("player_left_range"):
		if _world_bag.player_left_range.is_connected(_on_close_pressed):
			_world_bag.player_left_range.disconnect(_on_close_pressed)


# =============================================================================
# CONTENT LOAD
# =============================================================================

func _load_contents(contents: Array) -> void:
	# INDEX IN, INDEX OUT. resize() fills with null and load_save_array() reads
	# a null as an empty cell, so every entry lands in the slot whose index is
	# the server's position for it.
	#
	# The previous version appended to a list and skipped anything it could not
	# resolve, which moved every later item one cell to the left. That was
	# harmless while the client owned the bag. Now the cell number is what gets
	# sent, so it would be the player clicking one item and being handed a
	# different one.
	var resolved: Array = []
	resolved.resize(_cells)

	for i in range(mini(contents.size(), _cells)):
		var entry = contents[i]
		if not (entry is Dictionary):
			continue

		var item_id: String = str(entry.get("item_id", ""))
		if item_id == "":
			continue

		var data: ItemData = ItemRegistry.get_item(item_id)
		if data == null:
			# An item the server knows about and this build does not. Leaving
			# the cell empty is the safe read: the player cannot click what they
			# cannot see, so they cannot ask for something this client would
			# have no way to render once it arrived.
			push_warning("LootBagInventory: no ItemData for '%s' — cell %d left empty" % [item_id, i])
			continue

		if data.type == ItemData.Type.PET and _player_owns_pet(item_id):
			# COSMETIC ONLY. The server makes this same call for real, in
			# /api/loot/take, against rows it owns rather than a local copy.
			# This just means the player sees lusions sitting in the bag instead
			# of a pet that turns into lusions when clicked.
			#
			# If the two ever disagree — the pet was banked or sold between
			# opening the bag and taking from it — the server's answer is what
			# happens, and the notice says what was actually granted.
			resolved[i] = {
				"item_id": LUSION_ITEM_ID,
				"quantity": GameConstants.DUPE_PET_LUSIONS,
			}
		else:
			resolved[i] = {
				"item_id": item_id,
				"quantity": maxi(int(entry.get("quantity", 1)), 1),
			}

	if contents.size() > _cells:
		# The server caps a bag at LOOT_BAG_CAPACITY for exactly this reason. If
		# this ever fires, the two capacities have drifted apart and there is
		# loot sitting behind a cell the player has no way to reach.
		push_warning("LootBagInventory: bag has %d cells, the panel shows %d" % [
			contents.size(), _cells
		])

	loot_container.load_save_array(resolved)
	_show_rows(rows_needed(resolved, _columns))


static func rows_needed(cells: Array, columns: int) -> int:
	"""How many grid rows the bag's items reach: never fewer than one."""
	var last: int = -1
	for i in cells.size():
		if cells[i] is Dictionary and str(cells[i].get("item_id", "")) != "":
			last = i
	return maxi(1, ceili(float(last + 1) / float(maxi(columns, 1))))


func _show_rows(rows: int) -> void:
	# FIT TO THE ITEMS. The panel used to hold a 200-pixel scroll area whatever
	# the bag held, so a two-item bag sat above a blank the size of itself.
	# Rows past the last item are hidden; open_for_bag()'s reset_size() then
	# shrinks the window round what is left.
	for slot in loot_container.get_children():
		if slot is InventorySlot:
			slot.visible = slot.slot_index < rows * _columns


# =============================================================================
# DOUBLE-CLICK → ASK THE SERVER FOR IT
# =============================================================================

func _on_slot_double_clicked(slot: InventorySlot) -> void:
	_take_slot(slot)


func _take_slot(slot: InventorySlot) -> Dictionary:
	"""Ask the server for one cell. Returns the answer ({} when nothing was
	asked), so Take all can tell a full backpack from a lost connection."""
	if slot == null or slot.is_empty():
		return {}

	if _taking:
		# Silent. The player double-clicked twice inside the time one request
		# takes, which is not a mistake worth a message — and the request
		# already out is about to redraw the grid underneath them anyway.
		return {}

	if _bag_id == "":
		# NO LOCAL FALLBACK, deliberately. Handing the item over because the
		# server could not be asked is the whole exploit: a client that can
		# produce loot by making a request fail does not need permission for
		# anything.
		_notify("This bag isn't registered with the server.")
		return {}

	if not take_request.is_valid() and not Api.is_logged_in():
		_notify("Not connected — can't take that.")
		return {}

	# CAPTURED BEFORE THE AWAIT, ALL OF IT.
	#
	# Four seconds is long enough to close the panel, walk away, open a
	# different bag, or die. _bag_id, _world_bag and _player can all be
	# something else by the time the response lands — and the item has already
	# moved on the server by then, so the grant has to be applied to the player
	# who asked for it rather than to whoever _player happens to be now.
	var bag_id: String = _bag_id
	var cell: int = slot.slot_index
	var player: Node = _player if is_instance_valid(_player) else null

	_taking = true
	var res: Dictionary = {}
	if take_request.is_valid():
		res = await take_request.call(bag_id, cell)
	else:
		res = await Api.post("/api/loot/take", {
			"bag_id": bag_id,
			"position": cell,
		}, TAKE_TIMEOUT)

	# PAST A FOUR-SECOND AWAIT — see bankinventory.request_transfer() for the
	# full version. This file is careful about its captured values and was not
	# careful about itself.
	if not is_instance_valid(self) or not is_inside_tree():
		return res

	_taking = false

	# Re-collapse: valid a moment ago is not valid now.
	player = player if is_instance_valid(player) else null

	if not res.get("ok", false):
		_handle_refusal(res, player, bag_id, cell)
		return res

	var data: Dictionary = res.get("data", {}) if res.get("data", {}) is Dictionary else {}

	_apply_grant(player, data)
	_clear_cell(bag_id, cell)

	if bool(data.get("bag_empty", false)):
		_close_emptied_bag(bag_id)

	if OS.is_debug_build():
		print("[LOOT] took cell %d — %d x %s -> %s" % [
			cell,
			int(data.get("granted_quantity", 0)),
			str(data.get("granted_item_id", "")),
			str(data.get("credited", "")),
		])

	return res


func _on_take_all_pressed() -> void:
	take_all()


func take_all() -> int:
	"""Take every item, in cell order. Returns how many came out.

	A FULL BACKPACK SKIPS, IT DOES NOT STOP. Gold and lusions go to a balance
	and always fit, so a bag whose sword will not fit still hands over its
	coins; the sword stays in the bag and the player hears "Inventory full"
	once per cell, the same line a double-click gives. A cell already gone is
	skipped too. Anything else - no connection, the bag expired - stops the
	walk, because every cell after it would fail the same way."""
	if _taking_all:
		return 0
	_taking_all = true
	if take_all_button != null:
		take_all_button.disabled = true
	var taken: int = 0
	var bag_id: String = _bag_id
	for slot in loot_container.get_children():
		if not (slot is InventorySlot) or slot.is_empty():
			continue
		if _bag_id != bag_id or not visible:
			break
		var res: Dictionary = await _take_slot(slot)
		if not is_instance_valid(self):
			return taken
		if res.get("ok", false):
			taken += 1
			continue
		var code: int = int(res.get("status", 0))
		if code == 409 or code == 404:
			continue
		break
	_taking_all = false
	if take_all_button != null:
		take_all_button.disabled = false
	return taken


func _apply_grant(player: Node, data: Dictionary) -> void:
	# player must already be valid-or-null. See the capture in the caller.
	if player == null:
		# The item is on the server and this client is no longer in a position
		# to show it. The next load reads the server's rows, so nothing is
		# lost — it just does not appear until then.
		return

	var granted_id: String = str(data.get("granted_item_id", ""))
	var granted_qty: int = maxi(int(data.get("granted_quantity", 0)), 0)
	var credited: String = str(data.get("credited", ""))

	match credited:
		"gold":
			# THE TOTAL, NOT THE DELTA. This client still pushes `gold` on every
			# save, so a figure it worked out for itself and got wrong once
			# would overwrite the server's row with the wrong number on the very
			# next save — and the loss would look like nothing at all.
			var status: Dictionary = data.get("status", {}) if data.get("status", {}) is Dictionary else {}
			if status.has("gold") and player.has_method("set_gold"):
				player.set_gold(int(status["gold"]))
			elif player.has_method("add_gold"):
				player.add_gold(granted_qty)
			Audio.play("coin")
			_notify_player(player, "+%d gold" % granted_qty)

		"lusions":
			if data.has("lusions") and player.has_method("set_lusions"):
				player.set_lusions(int(data["lusions"]))
			elif player.has_method("add_lusions"):
				player.add_lusions(granted_qty)

			Audio.play("coin")

			if bool(data.get("duplicate_pet", false)):
				_notify_player(player, "Already owned — +%s" % GameConstants.counted(granted_qty, "lusion"))
			else:
				_notify_player(player, "+%s" % GameConstants.counted(granted_qty, "lusion"))

		"inventory":
			var applied: bool = _apply_inventory(data)
			Audio.play("item_pickup")
			var item: ItemData = ItemRegistry.get_item(granted_id)
			var label: String = item.display_name if item != null else granted_id
			_notify_player(player, ("+%d %s" % [granted_qty, label]) if granted_qty > 1 else label)

			# ONLY SAVE IF THE GRID ACTUALLY TOOK THE SERVER'S ANSWER.
			#
			# save_character_state() captures the backpack from that same
			# container, so saving after a failed apply would push the grid as
			# it was BEFORE the pickup straight over the server's carry_items —
			# turning "this screen could not show it" into "this item no longer
			# exists". Skipping the save leaves the server's rows alone, and the
			# next load reads them.
			if applied:
				CharacterData.save_character_state(player)

		_:
			push_warning("LootBagInventory: server credited '%s', which this build does not handle" % credited)


func _apply_inventory(data: Dictionary) -> bool:
	# THE SERVER'S LAYOUT, NOT A LOCAL add_stack().
	#
	# /api/loot/take returns the whole backpack, and it builds it the way
	# InventoryContainer would — topping up an existing stack before opening a
	# new cell. Applying that array rather than adding the item here is what
	# stops the two laying the same pickup out differently, which is what would
	# have happened the first time a potion landed on a part-used stack.
	#
	# Returns false when the grid could not be reached. The caller must not save
	# in that case; see the comment there.
	var cells: Array = data.get("inventory", []) if data.get("inventory", []) is Array else []
	if cells.is_empty():
		return false

	var inv_container: Node = _get_player_inventory_container()
	if inv_container == null:
		push_warning("LootBagInventory: player inventory not found — the server has the item, this screen does not")
		return false

	# The coercion and the load both live on the container now - /api/staff/grant
	# needed the identical thing, and two copies of "parse the server's array"
	# is how they stop agreeing.
	inv_container.load_server_array(cells)
	return true


func _clear_cell(bag_id: String, cell: int) -> void:
	# ONLY IF THE PANEL IS STILL ON THIS BAG. After the await it may be showing
	# a different one, and clearing cell 2 of the bag in front of the player
	# because cell 2 of a bag they walked away from was taken is exactly what
	# "my items vanished" looks like from the outside.
	if _bag_id != bag_id:
		return

	# _loading around it so _on_container_changed() does not also fire a mirror
	# mid-removal; the mirror below is the one that should happen.
	_loading = true
	loot_container.remove_stack_at(cell)
	_loading = false

	_mirror_to_bag()


func _handle_refusal(res: Dictionary, player: Node, bag_id: String, cell: int) -> void:
	var code: int = int(res.get("status", 0))

	match code:
		404:
			# Already taken, or never there — the same answer either way, and it
			# is the answer that makes a duplicate request harmless. Clear the
			# cell, because the grid was showing something the bag does not
			# have.
			_clear_cell(bag_id, cell)
			_notify_player(player, "That's already gone.")
		409:
			# The refusal has its own sound. A take that does nothing and says
			# nothing audible is indistinguishable from a click that missed.
			Audio.play("refused")
			_notify_player(player, "Inventory full")
		410:
			_notify_player(player, "That bag is gone.")
			_close_emptied_bag(bag_id)
		_:
			# Including a timeout, which is the common one. Nothing moved on
			# either side, so the cell stays exactly where it is and the player
			# can try again.
			_notify_player(player, "No connection — try again.")

	if OS.is_debug_build():
		print("[LOOT] take refused (%d) — %s" % [code, res.get("error", "")])


func _close_emptied_bag(bag_id: String) -> void:
	if _bag_id != bag_id:
		return
	if is_instance_valid(_world_bag) and _world_bag.has_method("despawn_now"):
		_world_bag.despawn_now()
	_disconnect_world_bag_signal()
	_world_bag = null
	_bag_id = ""
	visible = false


func _get_player_inventory_container() -> Node:
	var hud: Node = get_tree().get_first_node_in_group("hud")
	if hud == null:
		return null
	var inv_screen: Node = hud.get("inventory_screen") if "inventory_screen" in hud else null
	if inv_screen == null:
		return null
	return inv_screen.get_node_or_null("%inventorycontainer")


# =============================================================================
# THE DISPLAY MIRROR
# =============================================================================

func _on_container_changed() -> void:
	# The grid only changes now because this panel changed it — a drag out of a
	# loot slot is refused, and a take goes through _clear_cell(), which raises
	# _loading around the removal for exactly this reason. So reaching here
	# un-guarded means something moved that this file did not move, and keeping
	# the bag's copy honest is the safe response.
	if _loading:
		return
	_mirror_to_bag()


func _mirror_to_bag() -> void:
	# NOT A SAVE. This writes the panel's view back onto the world node so that
	# re-opening the bag shows what is left without another round trip. The
	# server's rows are the bag; this is the picture of them.
	#
	# to_save_array() is fixed-length with null in every empty cell, which is
	# what keeps index == the server's position across a close and a re-open.
	if not is_instance_valid(_world_bag):
		return
	if _world_bag.has_method("set_contents"):
		_world_bag.set_contents(loot_container.to_save_array())


# =============================================================================
# PET OWNERSHIP CHECK — FOR DISPLAY ONLY
# =============================================================================

func _player_owns_pet(pet_id: String) -> bool:
	# The real decision is the server's, in /api/loot/take. This only decides
	# whether the bag DRAWS a pet or a pile of lusions.
	if _player == null:
		return false

	var hud: Node = get_tree().get_first_node_in_group("hud")
	if hud != null and hud.get("inventory_screen") != null:
		var inv: Node = hud.inventory_screen.get_node_or_null("%inventorycontainer")
		if inv != null and inv.has_method("find_first_index_of"):
			if inv.find_first_index_of(pet_id) != -1:
				return true

	# THE null GUARD HERE IS THE WHOLE BUG.
	#
	# get_bank_inventory() returns a FIXED-LENGTH array padded to
	# BANK_MAX_SLOTS, with null standing in for every empty slot — so
	# entry.get(...) hit "Nonexistent function 'get' in base 'Nil'" on the
	# first empty bank slot. This only runs when a PET drops, which is why it
	# looked like pets specifically broke the loot panel.
	#
	# _load_contents() above already guards the identical case, with a comment
	# describing this exact crash. This copy of the loop never got it.
	#
	# The damage went past the one bag: this is called from _load_contents(),
	# which runs between `_loading = true` and `_loading = false` in
	# open_for_bag(). A crash there aborts before the flag is lowered, and
	# _on_container_changed() returns early while _loading is true — so loot
	# taken after that point silently stopped saving until a bag opened
	# cleanly again.
	var bank: Array = CharacterData.get_bank_inventory()
	if bank != null:
		for entry in bank:
			if not (entry is Dictionary):
				continue
			if entry.get("item_id", "") == pet_id:
				return true
	return false
