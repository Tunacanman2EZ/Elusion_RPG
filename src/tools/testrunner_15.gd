# testrunner_15.gd - part 15 of the suite (testrunner.gd says how it is
# split; part 14 passed 280 KB): _test_gamedata_is_what_the_exporter_writes and
# _test_a_kill_answered_after_a_portal and _test_gear_changed_just_before_a_portal.
extends "res://src/tools/testrunner_14.gd"


# =============================================================================
# THE GAME DATA, WHOLE
# =============================================================================
# The server pays loot, XP and prices out of data/gamedata.json. Until 0.194.5
# the exporter ran only in the editor, so a release made without one had its
# numbers typed into the file by hand, and the checks that compare parts of it
# were all that stood behind the typing. This works the whole file out again,
# as export_gamedata.ps1 does, and compares every value.
func _test_gamedata_is_what_the_exporter_writes() -> void:
	section("GAMEDATA.JSON IS WHAT THE EXPORTER WRITES - every value, worked out again from the game's own files")
	const Exporter := preload("res://src/tools/exportgamedata.gd")
	var exporter := Exporter.new()
	var built: Dictionary = exporter.build()
	check("the export finds nothing wrong with the game's files", not built.is_empty(), exporter.verdicts())
	if built.is_empty():
		return
	var text: String = FileAccess.get_file_as_string("res://data/gamedata.json")
	var stale: Array[String] = Exporter.differences(text, built)
	check("data/gamedata.json is what it writes (if not: .\\export_gamedata.ps1, never by hand)",
		stale.is_empty(), "%d difference(s): %s" % [stale.size(), "; ".join(stale.slice(0, 12))])

	# THE COMPARISON SEES. A hand edit of each kind, on a file that agrees.
	var good: String = Exporter.to_text(built)
	check("  a file it wrote itself is no different, whenever it was made and with or without a last line break",
		Exporter.differences(good, built).is_empty() and Exporter.differences(good.strip_edges(), built).is_empty()
		and Exporter.differences(good.replace("\"generated_at\": %d" % int(built["generated_at"]), "\"generated_at\": 1"), built).is_empty())
	var row: Dictionary = built["items"][0]
	var id: String = str(row["item_id"])
	var price: int = int(row["value"])
	var edited: Dictionary = built.duplicate(true)
	edited["items"][0]["value"] = price + 1
	var said: Array[String] = Exporter.differences(Exporter.to_text(edited), built)
	check("  a price typed in by hand is named, with what it should be", said.size() == 1
		and said[0].begins_with("items / %s / value: " % id) and said[0].contains(" -> "), said)
	edited = built.duplicate(true)
	edited["enemies"].remove_at(0)
	edited["items"][0].erase("value")
	said = Exporter.differences(Exporter.to_text(edited), built)
	check("  so are a row and a value left out", said.size() == 2
		and said.any(func(line: String) -> bool: return line.begins_with("enemies / %s: new" % built["enemies"][0]["enemy_id"]))
		and said.any(func(line: String) -> bool: return line.begins_with("items / %s / value: new" % id)), said)
	edited = built.duplicate(true)
	edited["items"][0]["value"] = float(price)
	said = Exporter.differences(Exporter.to_text(edited), built)
	check("  and 8.0 written for 8, which Python reads as another kind of number", said.size() == 1, said)
	check("  and no file at all", Exporter.differences("", built).size() == 1)
	print("  %d items, %d enemies and %d areas worked out again" % [
		(built["items"] as Array).size(), (built["enemies"] as Array).size(), (built["areas"] as Dictionary).size()])


# =============================================================================
# A KILL ANSWERED AFTER A PORTAL
# =============================================================================
# A scene change frees the player while the server's answer is on its way, and
# a freed object handed to a typed parameter stops the function on that line.
# From 19 September to 0.194.5 _reward_target() was handed the raw killer after
# the wait, so the answer was dropped: no XP on the bar and no loot bag, which
# nothing finds again. Every other check here keeps its killer alive.
func _test_a_kill_answered_after_a_portal() -> void:
	section("A KILL ANSWERED AFTER A PORTAL - the player who was there is gone, the one who is here is paid")
	var stand_script := GDScript.new()
	stand_script.source_code = "extends Node2D\nvar xp: int = 0\nvar notices: Array = []\n" \
		+ "func gain_xp(n: int) -> void:\n\txp += n\n" \
		+ "func show_notice(message: String) -> void:\n\tnotices.append(message)\n"
	stand_script.reload()
	var stand_in := func() -> Node2D:
		var made := Node2D.new()
		made.set_script(stand_script)
		made.add_to_group("player")
		add_child(made)
		return made
	var kept_post: Callable = Combat.kill_post
	var kept_token: String = Api.token
	var kept_known: bool = Api.reachability_known
	var kept_online: bool = Api.server_online
	Api.token = "test-not-a-real-token"
	var bags_before: Array = get_tree().get_nodes_in_group(&"lootbags")

	# IN PLACE OF THE SERVER: the player goes and the next area's stands there,
	# as a portal does it, and then the answer comes. Held in an array, because
	# a lambda keeps the value a local had, not the local.
	var players: Array = []
	var answer: Array = []
	Combat.kill_post = func(_path: String, _body: Dictionary, _timeout: float) -> Dictionary:
		await get_tree().process_frame
		(players[0] as Node).free()
		players[0] = stand_in.call()
		await get_tree().process_frame
		return answer[0]

	# CALLED, NOT AWAITED: a function that stops on an error is not one to wait for.
	players.append(stand_in.call())
	answer.append({"ok": true, "status": 200, "data": {"enemy_id": "bushmage", "xp_gained": 7,
		"bag_id": "test-portal-bag", "contents": [{"position": 0, "item_id": "mediumhealthpotion", "quantity": 1}]}})
	Api.reachability_known = true
	Api.server_online = true
	Combat.report_kill.call("bushmage", Vector2(40.0, 40.0), players[0])
	await get_tree().create_timer(0.3).timeout
	var bags: Array = get_tree().get_nodes_in_group(&"lootbags").filter(
		func(bag: Node) -> bool: return not bags_before.has(bag))
	check("the new area's player is given the XP", int(players[0].get("xp")) == 7, players[0].get("xp"))
	check("  and the loot bag is there to be picked up", bags.size() == 1, bags.size())
	for bag in bags:
		(bag as Node).queue_free()

	# THE SAME FROM A MINIGAME: leaving the Endless before the chest's answer.
	answer[0] = {"ok": true, "status": 200, "data": {"pet_won": true, "contents": [], "cut": []}}
	Api.reachability_known = true
	Api.server_online = true
	Combat.report_endless_kill.call("bushmage", players[0])
	await get_tree().create_timer(0.3).timeout
	check("  and a pet won in a minigame is still said after leaving it",
		(players[0].get("notices") as Array).size() == 1, players[0].get("notices"))


	# ANOTHER CHARACTER PICKED DURING THE WAIT (0.194.7) is not paid for it.
	var kept_slot: int = CharacterData.active_character_index
	Combat.kill_post = func(_path: String, _body: Dictionary, _timeout: float) -> Dictionary:
		await get_tree().process_frame
		(players[0] as Node).free()
		CharacterData.active_character_index = kept_slot + 1
		players[0] = stand_in.call()
		return answer[0]
	answer[0] = {"ok": true, "status": 200, "data": {"enemy_id": "bushmage", "xp_gained": 7, "contents": []}}
	Api.reachability_known = true
	Api.server_online = true
	Combat.report_kill.call("bushmage", Vector2.ZERO, players[0])
	await get_tree().create_timer(0.2).timeout
	check("  but a different character picked during the wait is not shown it",
		int(players[0].get("xp")) == 0, players[0].get("xp"))
	CharacterData.active_character_index = kept_slot

	Combat.kill_post = kept_post
	Api.token = kept_token
	Api.reachability_known = kept_known
	Api.server_online = kept_online
	(players[0] as Node).queue_free()


# =============================================================================
# GEAR CHANGED JUST BEFORE A PORTAL
# =============================================================================
# CharacterData is an autoload: it outlives the area, so an equip answered after
# a portal carried on with the freed player and stopped there (until 0.194.7).
# The server had moved the item; the next area drew the old gear and the old bag.
func _test_gear_changed_just_before_a_portal() -> void:
	section("GEAR CHANGED JUST BEFORE A PORTAL - the answer reaches the player who is here now")
	var stand_script := GDScript.new()
	stand_script.source_code = "extends Node2D\nvar equipped: Dictionary = {\"weapon\": \"old\"}\nvar notices: Array = []\n" \
		+ "func show_notice(message: String) -> void:\n\tnotices.append(message)\n"
	stand_script.reload()
	var stand_in := func() -> Node2D:
		var made := Node2D.new()
		made.set_script(stand_script)
		made.add_to_group("player")
		add_child(made)
		return made
	var kept_request: Callable = CharacterData.equip_request
	var kept_slot: int = CharacterData.active_character_index
	var players: Array = [stand_in.call()]
	var answer: Array = [{}]
	var picked: Array = [kept_slot]
	CharacterData.equip_request = func(_path: String, _body: Dictionary) -> Dictionary:
		await get_tree().process_frame
		(players[0] as Node).free()
		CharacterData.active_character_index = picked[0]
		players[0] = stand_in.call()
		await get_tree().process_frame
		return answer[0]

	# CALLED, NOT AWAITED, as in the kill's test above.
	answer[0] = {"ok": true, "status": 200, "data": {"equipment": {"weapon": "ironsword"}, "inventory": []}}
	CharacterData.equip_item.call(players[0], "ironsword")
	await get_tree().create_timer(0.2).timeout
	check("an equip shows on the new area's player",
		str(players[0].get("equipped").get("weapon", "")) == "ironsword", players[0].get("equipped"))

	answer[0] = {"ok": true, "status": 200, "data": {"equipment": {}, "inventory": [], "unequipped": "old"}}
	CharacterData.unequip_slot.call(players[0], "weapon")
	await get_tree().create_timer(0.2).timeout
	check("  so does taking a piece off", (players[0].get("equipped") as Dictionary).is_empty(), players[0].get("equipped"))

	answer[0] = {"ok": false, "status": 409, "error_message": "No room in your bag."}
	CharacterData.unequip_slot.call(players[0], "weapon")
	await get_tree().create_timer(0.2).timeout
	check("  and a refusal is still said", players[0].get("notices") == ["No room in your bag."], players[0].get("notices"))

	picked[0] = kept_slot + 1
	answer[0] = {"ok": true, "status": 200, "data": {"equipment": {"weapon": "ironsword"}, "inventory": []}}
	CharacterData.equip_item.call(players[0], "ironsword")
	await get_tree().create_timer(0.2).timeout
	check("  but a different character picked during the wait keeps their own gear",
		str(players[0].get("equipped").get("weapon", "")) == "old", players[0].get("equipped"))

	CharacterData.equip_request = kept_request
	CharacterData.active_character_index = kept_slot
	(players[0] as Node).queue_free()
