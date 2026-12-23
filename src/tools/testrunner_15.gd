# testrunner_15.gd - part 15 of the suite (testrunner.gd says how it is
# split; part 14 passed 280 KB): _test_gamedata_is_what_the_exporter_writes.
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
