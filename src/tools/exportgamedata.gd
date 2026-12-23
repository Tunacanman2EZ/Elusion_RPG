# exportgamedata.gd — writes res://data/gamedata.json, the single source of
# truth that BOTH the game and the Flask server read.
#
# HOW TO RUN IT, from the game folder:
#
#     .\export_gamedata.ps1
#
# It works everything out from the game's own files, says what changed, writes
# this project's data/gamedata.json and the API's copy, and writes nothing when
# nothing changed. Neither file is ever edited by hand: the suite works the
# whole thing out again and fails, naming the value, on anything else
# (_test_gamedata_is_what_the_exporter_writes).
#
# IT USED TO BE AN EditorScript, run with Ctrl+Shift+X from the script editor
# and from nowhere else. Nothing in it needed the editor. But a release made
# without one open had no way to export, so its numbers were typed into the
# JSON by hand, at least four times by 0.194.5. Since then it is a plain
# script and the command is the only way. src/tools/ is left out of every
# build, so it never ships.
#
# WHY THIS EXISTS
# ---------------
# Moving loot rolls to the server means the server needs the game's data: every
# item's tier and type, every enemy's reward profile. That data currently lives
# in Godot resources and scenes, which Python cannot read.
#
# The obvious fix is to hand-maintain a second copy in the API repo. Do not do
# that. Two hand-maintained copies of the same numbers drift, and drift here
# means the client showing a drop the server never granted — the exact class of
# bug that has cost this project the most time. One authored source (Godot),
# one generated artifact (this JSON), one consumer on each side.
#
# WHY IT READS THROUGH THE REAL LOADER
# ------------------------------------
# A Python script could parse the .tres files directly — they are plain text.
# It would also have to replicate every default from itemdata.gd, because a
# .tres only stores fields that DIFFER from the default. smallhealthpotion.tres
# has no `tier` line at all; its tier is 1 because that is what ItemData says.
# A parser that did not know that would silently export tier 0 for most of the
# catalogue and quietly reshape every loot table in the game.
#
# ResourceLoader.load() applies those defaults for us, because it builds the
# same object the running game builds. Whatever the game sees is what gets
# written here, with nothing restated in a second place.
#
# ENEMIES USED TO BE READ BY INSTANTIATING THEIR SCENES. That never worked and
# the per-enemy print below is what caught it: every enemy came out at 50 hp and
# 20 xp, because their stats were assigned inside _ready() and instantiate()
# does not run _ready(). That is why EnemyData exists — the rewards are now
# .tres files, read exactly the same way items are.
#
# AFTER RUNNING IT: commit both copies, this project's and the API's. It is a
# build artifact, but it is the artifact the server's behaviour depends on, so
# it belongs in history.
extends RefCounted


# =============================================================================
# CONFIGURATION
# =============================================================================

const ITEMS_PATH := "res://data/items/"
const ENEMIES_PATH := "res://data/enemies/"
const CLASSES_PATH := "res://data/classes/"
const SHOPS_PATH := "res://data/shops/"
const OUTPUT_PATH := "res://data/gamedata.json"

# Bump this when the SHAPE of the JSON changes — a renamed key, a removed
# field. The server refuses a schema it was not written for rather than
# reading a field that has quietly changed meaning.
const SCHEMA_VERSION := 1

# Mirrors ItemData.Type. Exported as names alongside the raw integers so the
# Python side can read `"type_name": "PET"` instead of hard-coding that PET
# happens to be 5 — an enum reordered in Godot would otherwise silently
# repoint every type check on the server.
#
# NOT A SCHEMA BUMP when a name is APPENDED here. SCHEMA_VERSION is about the
# shape of the JSON — a renamed key, a removed field — and a new enum member
# changes neither. Bumping it would make the server refuse to start against
# every gamedata.json already deployed, to announce a value it would have read
# correctly anyway. _type_name() below is what catches a genuine drift between
# this list and ItemData.Type, and it does so loudly.
const TYPE_NAMES := [
	"CONSUMABLE", "WEAPON", "ARMOR", "MATERIAL", "QUEST", "PET", "CURRENCY",
	"FISH",
]

# ItemData.RestoreTarget, in its own order. Same job as TYPE_NAMES: the server
# reads the NAME, so inserting a value into that enum renumbers the integers
# and this list is the thing that has to be updated with it. _restore_target_name()
# fails loudly rather than inventing an "UNKNOWN" that would sail into a heal
# comparison and quietly stop matching anything.
const RESTORE_TARGET_NAMES := [
	"NONE", "HP", "MANA", "STAMINA",
]

# ItemData.EquipSlot, in its own order, for the third time and for the same
# reason — with one extra motive, because this one had already gone wrong
# before the list existed.
#
# app.py was written against a slot vocabulary typed from memory: weapon, helm,
# chest, ROBE, legs, shield, ring, amulet. That has a slot the enum has never
# had and is missing BOOTS, which it does. Nothing would have errored; the
# server would simply have refused every pair of boots in the game and happily
# stored a "robe" no client could ever ask for.
#
# So the names are EXPORTED now. There is one list, it lives next to the enum
# it mirrors, and _equip_slot_name() below refuses the export if ItemData gains
# a slot this does not know — rather than letting a server hold a private copy
# that drifts in silence.
const EQUIP_SLOT_NAMES := [
	"NONE", "WEAPON", "HELM", "CHEST", "LEGS", "BOOTS", "SHIELD", "RING",
	"AMULET",
]

# Everything _fail() and _warn() have said this run.
#
# WHY COUNTERS AND NOT JUST push_error(). Two reasons, and the second is the
# one that actually bit.
#
# First, restore_amount / restore_target are checked in _export_items(), where
# the ItemData is still open, because they are not in the exported rows - the
# server does not read them. A verdict found there has to reach _validate(),
# which is the thing that decides whether to write.
#
# Second: a verdict has to be where the summary is being read. The boss's
# decorative pet odds were flagged on the very first run and went unread, and
# after that a tally was printed with nowhere to read what it counted. So the
# messages are kept, and printed with the summary.
var _errors: int = 0
var _warnings: int = 0
# Enemy scene -> enemy_id, filled by _annotate_placement() and read again by
# _export_areas(), which needs to know what each placed monster is.
var _scene_to_enemy: Dictionary = {}
# A splitting monster's scene that names its data only as LARGE_DATA (the
# poison slime, which holds both its forms): what it is, for the books - NOT
# counted toward placed_count, which this export leaves exactly as it was.
var _splitter_scene_to_enemy: Dictionary = {}

# The text of every verdict this run, in the order it was reached, already
# prefixed for printing. Kept rather than counted so the summary can show what
# was actually wrong - see the note above about where the messages went.
var _verdicts: Array[String] = []

# Items whose icon did not resolve. Collected during the item pass, where the
# ItemData is open, and reported once at the end - see _check_icon().
var _iconless: Array = []


func _fail(message: String) -> void:
	push_error("exportgamedata: " + message)
	_errors += 1
	_verdicts.append("      ERROR    " + message)


func _warn(message: String) -> void:
	push_warning("exportgamedata: " + message)
	_warnings += 1
	_verdicts.append("      warning  " + message)


func _print_verdicts() -> void:
	# Wrapped, because the Output pane does not soft-wrap: a long verdict runs
	# off the side, and the end of the sentence is the half that says what to do
	# about it. 84 characters of message, 99 with the 15-character prefix, which
	# fits without the pane scrolling sideways at a normal editor width.
	#
	# Continuations are indented under the message rather than to the left
	# margin, so a wrapped verdict still reads as one entry instead of as two.
	for line in _verdicts:
		var indent: String = "               "
		var prefix: String = line.substr(0, 15)
		var body: String = line.substr(15)
		var out: String = prefix
		var width: int = 0
		for word in body.split(" ", false):
			if width > 0 and width + word.length() + 1 > 84:
				print(out)
				out = indent
				width = 0
			if width > 0:
				out += " "
				width += 1
			out += word
			width += word.length()
		if width > 0 or out.strip_edges() != "":
			print(out)


# =============================================================================
# ENTRY POINT
# =============================================================================

func build() -> Dictionary:
	"""Everything in gamedata.json, worked out from the game's own files. Empty
	when something is wrong with them - verdicts() says what. Writes nothing."""
	# Constants first: _export_enemies() needs the pet-odds table out of them.
	_errors = 0
	_warnings = 0
	_verdicts.clear()
	_iconless.clear()
	_scene_to_enemy.clear()
	_splitter_scene_to_enemy.clear()
	var constants: Dictionary = _export_constants()
	var items: Array = _export_items()
	var enemies: Array = _export_enemies(constants)
	# After the rows exist, because resolving a scene to an enemy needs the list
	# of enemy_ids that were actually exported - a scene whose name matches no
	# real enemy must resolve to nothing rather than to a guess.
	_annotate_placement(enemies)
	var classes: Array = _export_classes()
	var shops: Array = _export_shops(items)
	# THE SERVER KEEPS THE BOOKS ON EVERY MONSTER (0.10.0, E3_SCOPE.md option C,
	# step 1): where each area's monsters stand when it loads and how soon they
	# come back, and the numbers that bound how hard a character can hit.
	var areas: Dictionary = _export_areas()
	var combat: Dictionary = _export_combat(items)
	# THE ENDLESS'S SCHEDULE (0.93.4): after _annotate_placement(), which maps
	# every enemy scene to its enemy_id.
	var endless: Dictionary = _export_endless()
	var forge: Dictionary = _export_forge()

	if items.is_empty():
		_fail("found no items under %s — refusing to write an empty catalogue." % ITEMS_PATH)
		return {}
	if enemies.is_empty():
		_fail("found no enemy profiles under %s — refusing to write an empty roster." % ENEMIES_PATH)
		return {}
	if classes.is_empty():
		_fail("found no class curves under %s — refusing to write. The server would fall back to trusting the client's max_hp." % CLASSES_PATH)
		return {}
	if not _validate(constants, items, enemies, classes):
		return {}

	return {
		"schema": SCHEMA_VERSION,
		"generated_at": int(Time.get_unix_time_from_system()),
		"constants": constants,
		"items": items,
		"enemies": enemies,
		"classes": classes,
		"shops": shops,
		"areas": areas,
		"combat": combat,
		"endless": endless,
		"forge": forge,
	}


func verdicts() -> Array[String]:
	"""What the last build() found wrong, or worth a look."""
	return _verdicts


func run(api_path: String = "") -> bool:
	"""The export: works everything out, says what changed, and writes it here
	and to `api_path` (the API's copy; "" leaves that alone). False when
	anything stopped it - and then nothing is written."""
	var payload: Dictionary = build()
	if payload.is_empty():
		print("exportgamedata: REFUSED TO WRITE — %d error(s), %d warning(s):" % [_errors, _warnings])
		_print_verdicts()
		print("exportgamedata: nothing written. Fix the errors above and run again.")
		return false

	_print_report(payload)
	var text: String = FileAccess.get_file_as_string(OUTPUT_PATH)
	var changed: Array[String] = differences(text, payload)
	print("")
	if changed.is_empty():
		print("exportgamedata: nothing changed — %s is up to date, and was left alone." % OUTPUT_PATH)
	else:
		text = to_text(payload)
		if not _write(OUTPUT_PATH, text):
			return false
		print("exportgamedata: wrote %s — %d change(s):" % [OUTPUT_PATH, changed.size()])
		for line in changed.slice(0, CHANGES_SHOWN):
			print("    " + line)
		if changed.size() > CHANGES_SHOWN:
			print("    ... and %d more (git diff has them all)" % (changed.size() - CHANGES_SHOWN))
	if api_path == "":
		return true
	# THE API'S COPY IS THE SAME TEXT, the time it was made included: its
	# test_catalogue.py reads that to tell a stale copy.
	if FileAccess.get_file_as_string(api_path).strip_edges() == text.strip_edges():
		print("exportgamedata: the API's copy is the same, and was left alone.")
		return true
	if not _write(api_path, text):
		return false
	print("exportgamedata: copied it to %s" % api_path)
	return true


func _write(path: String, text: String) -> bool:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		print("exportgamedata: could not open %s for writing: %s" % [path, error_string(FileAccess.get_open_error())])
		return false
	file.store_string(text)
	file.close()
	return true


# =============================================================================
# WHAT CHANGED
# =============================================================================

# How many changes a run lists before it says "and N more".
const CHANGES_SHOWN := 40

# What names a row, in the lists that hold rows: a change says which sword.
const ROW_IDS := ["item_id", "enemy_id", "class_id", "shop_id"]


static func to_text(payload: Dictionary) -> String:
	"""gamedata.json as it is written: sorted keys and an indent, so it diffs
	cleanly in git. Without them a new export looks like a total rewrite in
	every commit and nobody can see what actually changed."""
	return JSON.stringify(payload, "\t", true) + "\n"


static func differences(text: String, payload: Dictionary) -> Array[String]:
	"""How the file holding `text` differs from `payload`, a line a value:
	"items / ironsword / value: 400 -> 420". When it was made is not a
	difference. Empty means the file is, letter for letter, what an export of
	`payload` would write."""
	var out: Array[String] = []
	var parsed: Variant = JSON.parse_string(text) if text.strip_edges() != "" else null
	if not parsed is Dictionary:
		out.append("there is no readable file")
		return out
	var made_then: Dictionary = payload.duplicate()
	made_then["generated_at"] = int((parsed as Dictionary).get("generated_at", 0))
	if text.replace("\r", "").strip_edges() == to_text(made_then).strip_edges():
		return out
	_compare("", parsed, JSON.parse_string(to_text(made_then)), out)
	if out.is_empty():
		# The server's JSON does tell 8 from 8.0, and a list's order is data.
		out.append("the same values, written differently (a key's place, or 8 for 8.0)")
	return out


static func _compare(at: String, old: Variant, new: Variant, out: Array[String]) -> void:
	if old is Dictionary and new is Dictionary:
		for key in new:
			var here: String = str(key) if at == "" else "%s / %s" % [at, key]
			if not (old as Dictionary).has(key):
				out.append("%s: new, %s" % [here, _short(new[key])])
			else:
				_compare(here, old[key], new[key], out)
		for key in old:
			if not (new as Dictionary).has(key):
				out.append("%s: gone (was %s)" % [str(key) if at == "" else "%s / %s" % [at, key], _short(old[key])])
		return
	if old is Array and new is Array:
		var old_rows: Dictionary = _rows_by_id(old)
		var new_rows: Dictionary = _rows_by_id(new)
		if not old_rows.is_empty() and not new_rows.is_empty():
			_compare(at, old_rows, new_rows, out)
			if out.is_empty() and old_rows.keys() != new_rows.keys():
				out.append("%s: the same rows in another order" % at)
			return
		if (old as Array).size() == (new as Array).size():
			for i in (new as Array).size():
				_compare("%s / %d" % [at, i], old[i], new[i], out)
			return
	if old != new:
		out.append("%s: %s -> %s" % [at, _short(old), _short(new)])


static func _rows_by_id(list: Array) -> Dictionary:
	"""`list`'s rows by what names each (ROW_IDS); {} when they have no name."""
	var by_id: Dictionary = {}
	for row in list:
		if not row is Dictionary:
			return {}
		var id: String = ""
		for key in ROW_IDS:
			if (row as Dictionary).has(key):
				id = str(row[key])
				break
		if id == "" or by_id.has(id):
			return {}
		by_id[id] = row
	return by_id


static func _short(value: Variant) -> String:
	# Read back from JSON, every number is a float: 400, not 400.0.
	var said: String = str(int(value)) if value is float and value == floorf(value) else JSON.stringify(value)
	return said if said.length() <= 80 else said.left(77) + "..."


# =============================================================================
# THE REPORT
# =============================================================================

func _print_report(payload: Dictionary) -> void:
	var items: Array = payload["items"]
	var enemies: Array = payload["enemies"]
	var classes: Array = payload["classes"]
	print("exportgamedata: %d items, %d enemies, %d classes" % [items.size(), enemies.size(), classes.size()])

	# Printed so the numbers can be eyeballed against the scenes before any of
	# this reaches the server: an enemy showing 0 xp and 0.0 drop chance means
	# the read did not resolve and the server would silently grant nothing for
	# that kill.
	for cls in classes:
		print("    %-10s hp %d/+%-2d   mana %d/+%-2d   stam %d/+%d" % [
			cls["class_id"], cls["hp_base"], cls["hp_per_lvl"],
			cls["mana_base"], cls["mana_per_lvl"],
			cls["stam_base"], cls["stam_per_lvl"],
		])

	for enemy in enemies:
		if not enemy["grants_rewards"]:
			print("    %-18s hp %-5d (awards nothing — never killed)" % [
				enemy["enemy_id"], enemy["max_hp"],
			])
			continue
		# An empty pet_drop_id printed as-is is just trailing whitespace, which
		# looks identical to a pet whose name happens to be off the end of the
		# line. Say it.
		var pet_label: String = String(enemy["pet_drop_id"])
		var pet_odds: int = int(enemy["pet_odds"])
		if pet_odds <= 0:
			pet_label = "(drops no pet)"
		elif pet_label == "":
			pet_label = "(no pet — odds unused)"
		elif String(enemy["rare_pet_drop_id"]) != "":
			pet_label += " / %s @ %.0f%%" % [
				enemy["rare_pet_drop_id"], enemy["rare_pet_chance"] * 100.0,
			]

		# The mythic roll, as "1 in N", or never.
		var mythic: int = int(enemy.get("mythic_odds", 0))
		var mythic_label: String = ("1/%d" % mythic) if mythic > 0 else "never"

		var pet_odds_label: String = ("1/%d" % pet_odds) if pet_odds > 0 else "never"
		print("    %-18s hp %-5d xp %-5d bag %.0f%%  tier %d  mythic %-9s pet %-7s %s" % [
			enemy["enemy_id"], enemy["max_hp"], enemy["xp_reward"],
			enemy["bag_drop_chance"] * 100.0, enemy["max_loot_tier"],
			mythic_label, pet_odds_label, pet_label,
		])

	# A headcount rather than a verdict: it reports on data that just passed.
	_report_reachability(items, enemies)
	_report_unplaced_enemies()
	_report_iconless()

	# Errors cannot be non-zero here - build() would have come back empty - so
	# this is about the warnings, which stop nothing and so get missed.
	if _warnings == 0:
		print("    validation: clean.")
	else:
		print("    validation: %d warning(s) — each one below." % _warnings)
		_print_verdicts()


# =============================================================================
# VALIDATION
# =============================================================================

func _validate(constants: Dictionary, items: Array, enemies: Array, classes: Array) -> bool:
	# EVERY ITEM ID AN ENEMY NAMES MUST ACTUALLY EXIST.
	#
	# This is here because the failure it catches is completely silent at
	# runtime. _roll_pet() checks ItemRegistry.has_item(pet_drop_id) and returns
	# false if the item is missing, so a typo'd or renamed pet id does not throw,
	# does not warn, and does not drop — it just quietly makes that pet
	# unobtainable forever. "petpoisonslimesmall" against "petpoisonsmall" is
	# five characters and an entire companion nobody can ever get.
	#
	# An export is the right place to catch it: this runs once, deliberately,
	# and can refuse to write rather than shipping a roster the server will
	# happily serve and never pay out on.
	var known: Dictionary = {}
	for item in items:
		known[item["item_id"]] = true

	# Collected across the loop and reported as ONE line — see the note at the
	# emit site below for why this is not seven.
	#
	# PackedStringArray rather than Array[String] because String.join() takes a
	# PackedStringArray, and an Array[String] is not one.
	var odds_without_pet := PackedStringArray()

	for enemy in enemies:
		# Odds that do not add up to one are not a tuning choice, they are a
		# typo: short of one and the last step silently soaks up the rest,
		# over one and the later steps can never be reached.
		var odds: Array = enemy.get("tier_odds", [])
		var total: float = 0.0
		var negative: bool = false
		for p in odds:
			total += float(p)
			negative = negative or float(p) < 0.0
		if odds.is_empty() or negative or absf(total - 1.0) > 0.001:
			_fail("enemy '%s' has tier_odds %s — they must be non-negative and add up to 1." % [enemy["enemy_id"], str(odds)])
		# A SPLITTER AND WHAT IT SPLITS INTO. The smalls must exist, must pay
		# (everything the large is worth leaves as them), must be the large's own
		# element (a wind slime bursts into wind archers), and the large itself
		# must pay nothing or one encounter would be paid for twice.
		var into: String = String(enemy.get("split_into", ""))
		if into != "":
			var small: Dictionary = {}
			for other in enemies:
				if String(other.get("enemy_id", "")) == into:
					small = other
			if small.is_empty():
				_fail("enemy '%s' splits into '%s', which is not an exported enemy." % [enemy["enemy_id"], into])
			else:
				if not bool(small.get("grants_rewards", true)):
					_fail("enemy '%s' splits into '%s', which grants no rewards - the whole encounter would pay nothing." % [enemy["enemy_id"], into])
				if int(small.get("element", -1)) != int(enemy.get("element", -2)):
					_fail("enemy '%s' (element %d) splits into '%s' (element %d). The smalls must be the large's element." % [
						enemy["enemy_id"], int(enemy.get("element", -1)), into, int(small.get("element", -1))])
			if bool(enemy.get("grants_rewards", true)):
				_fail("enemy '%s' splits into '%s' but also grants rewards itself - set grants_rewards off on the large." % [enemy["enemy_id"], into])

		for field in ["pet_drop_id", "rare_pet_drop_id"]:
			var item_id: String = String(enemy.get(field, ""))
			if item_id == "":
				continue          # no pet is a normal, valid state
			if not known.has(item_id):
				_fail("enemy '%s' has %s = '%s', but no item with that item_id exists. That pet can never drop." % [enemy["enemy_id"], field, item_id])

		# ODDS WITH NOTHING BEHIND THEM. roll_pet() reads pet_drop_id FIRST and
		# returns false on an empty one, before it ever looks at pet_odds — so an
		# enemy that grants rewards, carries a pet rate, and names no pet has a
		# roll that cannot pay out. Nothing is broken; the number is simply
		# decorative, and the export line reads "pet 1/216" as though it were not.
		#
		# A WARNING RATHER THAN AN ERROR because "no pet authored yet" is a real
		# and temporary state — it is exactly where the boss sits today, and
		# refusing to export over it would block the game on an item that has not
		# been drawn. The moment the .tres exists this goes quiet on its own.
		#
		# Skipped for an enemy that grants no rewards at all: the large slime
		# splits rather than dying, so none of its reward fields mean anything and
		# saying so every export would be noise.
		if bool(enemy.get("grants_rewards", false)) \
				and int(enemy.get("pet_odds", 0)) > 0 \
				and String(enemy.get("pet_drop_id", "")) == "":
			odds_without_pet.append(String(enemy["enemy_id"]))

	# ONE LINE FOR ALL OF THEM, NOT ONE EACH, and the count is the reason.
	#
	# Every boss in the game is in this state — seven of them — so emitted per
	# enemy this check produced seven of the run's eight warnings. A tally that
	# is seven-eighths one known, accepted, already-reported fact trains you to
	# ignore the tally, which is precisely how the FIRST instance of this went
	# unread. A check that drowns out the other checks is not doing its job
	# either.
	#
	# Already-reported is meant literally: the enemy table printed above each
	# run ends "(no pet — odds unused)" on exactly these rows, so the detail is
	# on screen already and this line only needs to say how many and which.
	if not odds_without_pet.is_empty():
		_warn("%d enemies carry pet odds with no pet_drop_id, so roll_pet() returns before it reads the rate and the odds are decorative: %s. Harmless while the pets are unauthored; each goes quiet when its .tres exists." % [
			odds_without_pet.size(), ", ".join(odds_without_pet),
		])

	# THE MYTHIC ROLL. A negative override is a typo, not a tuning choice:
	# mythic_odds() would ignore it and use the table, so the number on the .tres
	# would say one thing while the game did another. And odds with nothing to
	# pay out are decorative, like the pet odds above, so that is said once.
	var mythic_tier: int = int(constants.get("mythic_tier", 6))
	var mythic_gear: int = 0
	for item in items:
		if int(item.get("tier", 0)) == mythic_tier and bool(item.get("droppable", true)) \
				and String(item.get("equip_slot_name", "NONE")) != "NONE":
			mythic_gear += 1
	var mythic_rollers: int = 0
	for enemy in enemies:
		if int(enemy.get("mythic_odds_override", 0)) < 0:
			_fail("enemy '%s' has mythic_odds_override %d. Use 0 for the table, or a positive \"one in N\"." % [
				enemy["enemy_id"], int(enemy.get("mythic_odds_override", 0))])
		if int(enemy.get("mythic_odds", 0)) > 0:
			mythic_rollers += 1
	if mythic_rollers > 0 and mythic_gear == 0:
		_warn("%d enemies roll for a mythic, but no droppable weapon or armour is tier %d, so the roll can never pay out." % [
			mythic_rollers, mythic_tier])

	# Gold is appended to every bag by id, through the same has_item() gate. A
	# missing one does not break the drop — it silently removes gold from every
	# loot bag in the game.
	for key in ["gold_small_id", "gold_large_id"]:
		var gold_id: String = String(constants.get(key, ""))
		if gold_id == "" or not known.has(gold_id):
			_fail("constants.%s = '%s' names no existing item. Loot bags would contain no gold." % [key, gold_id])

	_validate_recipes(items, known)
	_validate_meals(items, known)
	_validate_material_drops(enemies, known)
	_validate_smith(constants, items, known)
	_validate_skill_curves(constants)
	_validate_quality(constants)
	_validate_equipment(items, classes)

	# Every check above reports through _fail(), including the restore checks
	# run back in _export_items(). One counter, one verdict.
	return _errors == 0


func _validate_equipment(items: Array, classes: Array) -> void:
	# THE GEAR CHECKS EXIST BECAUSE EVERY ONE OF THEM FAILS WITHOUT A SOUND.
	#
	# Equipment is a slot name pointing at a bag item. Nothing about that throws:
	# a weapon with no damage equips, a piece gated on a class that does not
	# exist can never be worn by anybody, and a helmet filed under CHEST simply
	# occupies the wrong square. The player's only symptom is that their gear
	# does nothing, or that a slot they can see refuses everything they own.
	#
	# The one that actually happened: the whole cloth line — hood, robe,
	# trousers, slippers, five tiers each — was authored one slot too high, so a
	# mage's hood was a chest piece, their robe was leg armour and their
	# slippers were a shield. Twenty files, no error anywhere, and it would have
	# surfaced as "mages cannot wear helmets" long after anyone remembered why.
	var class_ids: Dictionary = {}
	for cls in classes:
		class_ids[String(cls.get("class_id", ""))] = true

	for item in items:
		var item_id: String = String(item.get("item_id", ""))
		var slot: String = String(item.get("equip_slot_name", "NONE"))
		var type_name: String = String(item.get("type_name", ""))

		# A CLASS GATE NAMING NO CLASS locks the item away from everyone. There
		# is no fallback reading — an empty list already means "anyone", so a
		# non-empty one that matches nobody cannot have been intended.
		for class_id in item.get("required_classes", []):
			if not class_ids.has(String(class_id)):
				_fail("'%s' requires class '%s', which no .tres under %s defines. Nobody can ever equip it." % [
					item_id, String(class_id), CLASSES_PATH,
				])

		# WORN BONUSES: never negative, never on something that cannot be worn,
		# and a damage percent that stays a percent. The server adds the first
		# two into a character's maximum, so a stray -500 would be a character
		# who dies on login, and a bonus on a potion would be a number nothing
		# can ever collect.
		for field in ["bonus_max_hp", "bonus_max_mana", "bonus_damage_percent"]:
			var amount: int = int(item.get(field, 0))
			if amount < 0:
				_fail("'%s' has %s = %d. Bonuses add to the character; a negative one is a curse nobody asked for." % [
					item_id, field, amount,
				])
			elif amount > 0 and slot == "NONE":
				_fail("'%s' has %s = %d but no equip_slot, so nothing can ever wear it to collect it." % [
					item_id, field, amount,
				])
		if int(item.get("bonus_damage_percent", 0)) > 100:
			_fail("'%s' has bonus_damage_percent = %d. That doubles every hit on its own; if it is meant, raise this limit on purpose." % [
				item_id, int(item.get("bonus_damage_percent", 0)),
			])

		if slot == "NONE":
			# TYPED AS GEAR, WEARABLE NOWHERE. Warned rather than failed: a
			# trophy filed as ARMOR to keep it out of the loot tables is a real
			# thing to want, and bushamulet is exactly that today.
			if type_name in ["WEAPON", "ARMOR"]:
				_warn("'%s' is a %s with no equip_slot — it can be owned and sold, never worn." % [item_id, type_name])
			continue

		# A WEAPON THAT HITS FOR NOTHING. Once combat reads the equipped
		# weapon's damage, a zero here is indistinguishable from being unarmed,
		# and the player has just paid for it.
		if slot == "WEAPON":
			if int(item.get("damage", 0)) <= 0:
				_fail("'%s' occupies the WEAPON slot with damage = %d — equipping it would be the same as holding nothing." % [
					item_id, int(item.get("damage", 0)),
				])
		elif int(item.get("armor_value", 0)) <= 0 \
				and int(item.get("bonus_max_hp", 0)) <= 0 \
				and int(item.get("bonus_max_mana", 0)) <= 0 \
				and int(item.get("bonus_damage_percent", 0)) <= 0:
			# The defensive half of the same mistake. A warning, because a
			# cosmetic or utility piece with no armour is a legitimate design
			# and this is the door it would come through. A Vitality amulet has
			# no armour and is not this: its health bonus is what wearing it does.
			_warn("'%s' occupies the %s slot but has no armour and no bonus — wearing it changes nothing." % [item_id, slot])

		# GEAR THAT IS NOT TYPED AS GEAR. type drives the loot filters and the
		# consume handler; a slotted item typed MATERIAL would be equippable and
		# also a crafting ingredient, which is not a combination anything here
		# is built to survive.
		if not (type_name in ["WEAPON", "ARMOR"]):
			_fail("'%s' occupies the %s slot but is type %s — only WEAPON and ARMOR are equipment." % [
				item_id, slot, type_name,
			])


func _validate_recipes(items: Array, known: Dictionary) -> void:
	# THE COOKING RECIPES, CHECKED THE SAME WAY THE PET IDS ARE, because they
	# fail the same way: /api/cooking/cook looks cooks_into up in ITEMS and
	# answers "that cannot be cooked" when it is missing. The fish is still
	# catchable, still sits in the bag, and simply has no use — with nothing
	# anywhere saying why. Five characters in an item_id is an entire branch of
	# the fishing skill nobody can finish.

	var by_id: Dictionary = {}
	for item in items:
		by_id[item["item_id"]] = item

	for item in items:
		var recipe: String = String(item.get("cooks_into", ""))
		var is_fish: bool = String(item.get("type_name", "")) == "FISH"

		if recipe == "":
			# Not cookable. Fine for everything that is not a fish; for a fish
			# it is probably an oversight, but a deliberately useless catch is a
			# legitimate design so this warns rather than refusing.
			if is_fish:
				_warn("FISH '%s' has no cooks_into — it can be caught but never cooked." % item["item_id"])
			continue

		if not known.has(recipe):
			_fail("'%s' cooks into '%s', but no item with that item_id exists. That fish can never be cooked." % [item["item_id"], recipe])
			continue

		# WHAT IT COOKS INTO HAS TO BE EDIBLE. The whole point of the raw/cooked
		# split is that the cooked one is a Type.CONSUMABLE the use-handler can
		# route by restore_target. Cooking a fish into another FISH, or into a
		# MATERIAL, produces something that goes in the bag and does nothing.
		var output: Dictionary = by_id[recipe]
		if String(output.get("type_name", "")) != "CONSUMABLE":
			_fail("'%s' cooks into '%s', which is %s rather than CONSUMABLE. The result would be inedible." % [item["item_id"], recipe, output.get("type_name", "?")])

		# A COOKED FISH MUST NOT BE MOB LOOT. The FISH type keeps the raw ones
		# out of the drop tables, but a cooked fish is a CONSUMABLE exactly like
		# a potion and the type filter cannot see it — that is what droppable is
		# for. Left true, every fish worth catching also falls out of the nearest
		# slime and the skill has no point. See ItemData.droppable.
		if bool(output.get("droppable", true)):
			_warn("'%s' is a cooking output but still droppable — mobs will drop it, which undercuts fishing. Set droppable = false on it." % recipe)

		# BURN CHANCE SLIDES FROM cook_level TO cook_mastery_level. Inverted, the
		# span is negative and burn_chance() answers 0.0 for every level, so the
		# fish silently never burns and the cooking skill stops mattering for it.
		var floor_level: int = int(item.get("cook_level", 1))
		var mastery: int = int(item.get("cook_mastery_level", 1))
		if mastery < floor_level:
			_fail("'%s' has cook_mastery_level %d below cook_level %d. It would never burn." % [item["item_id"], mastery, floor_level])

		if is_fish and int(item.get("fishing_xp", 0)) <= 0:
			_fail("FISH '%s' awards no fishing_xp. It can be caught but trains nothing." % item["item_id"])


func _validate_meals(items: Array, known: Dictionary) -> void:
	# THE MEALS (0.74.0), checked for the same reason the fish recipes above
	# are: /api/cooking/recipe takes the ingredients by id, and an id that names
	# nothing does not throw - it answers "You are missing <Name>" for an item
	# nobody can ever carry, and the meal can never be cooked.

	# THE BUFF NAMES AND THE ENUM, member by member. The server stores the
	# NAME; a kind appended to ItemData.BuffKind and not to
	# GameConstants.BUFF_KINDS would export as UNKNOWN_5.
	var names: Array = _game_constant("BUFF_KINDS", [])
	if names.size() != ItemData.BuffKind.size():
		_fail("GameConstants.BUFF_KINDS has %d names for ItemData.BuffKind's %d members." % [names.size(), ItemData.BuffKind.size()])
	for key in ItemData.BuffKind:
		var index: int = int(ItemData.BuffKind[key])
		if index < 0 or index >= names.size() or String(names[index]) != String(key):
			_fail("ItemData.BuffKind.%s is %d, but GameConstants.BUFF_KINDS does not name it there." % [key, index])

	var by_id: Dictionary = {}
	for item in items:
		by_id[String(item["item_id"])] = item

	for item in items:
		var item_id: String = String(item["item_id"])
		var kind: int = int(item.get("buff_kind", 0))
		var amount: int = int(item.get("buff_amount", 0))
		var seconds: int = int(item.get("buff_seconds", 0))
		var type_name: String = String(item.get("type_name", ""))

		# A BUFF IS HALF-SET OR WHOLE. A kind with no amount or no time does
		# nothing and says it does; an amount with no kind is a buff of nothing.
		if kind != 0 and (amount <= 0 or seconds <= 0):
			_fail("'%s' has buff %s but amount %d for %d s - eating it would buff nothing." % [item_id, item.get("buff_kind_name", "?"), amount, seconds])
		if kind == 0 and (amount != 0 or seconds != 0):
			_fail("'%s' has a buff amount or time but buff_kind NONE." % item_id)
		if kind != 0 and type_name != "CONSUMABLE":
			_fail("'%s' carries a buff but is %s - only something eaten can give one." % [item_id, type_name])

		if int(item.get("bait_rolls", 0)) < 0:
			_fail("'%s' has bait_rolls %d. 0 is not bait; a bait rolls at least once." % [item_id, int(item.get("bait_rolls", 0))])

		var recipe: Dictionary = item.get("recipe", {})
		if recipe.is_empty():
			continue

		# A MEAL IS FOOD, and the owner's whole ask was that it heals more.
		if type_name != "CONSUMABLE":
			_fail("meal '%s' is %s rather than CONSUMABLE - it could be cooked and never eaten." % [item_id, type_name])
		if String(item.get("restore_target_name", "")) != "HP" or int(item.get("restore_amount", 0)) <= 0:
			_fail("meal '%s' heals nothing (restore %s %d)." % [item_id, item.get("restore_target_name", "?"), int(item.get("restore_amount", 0))])
		if bool(item.get("droppable", true)):
			_warn("meal '%s' is still droppable - mobs would drop it, which undercuts cooking. Set droppable = false on it." % item_id)

		var ingredients: Array = recipe.get("ingredients", [])
		if ingredients.is_empty():
			_fail("meal '%s' has a recipe with no ingredients." % item_id)
		for row in ingredients:
			var ingredient: String = String(row.get("item_id", ""))
			if not known.has(ingredient):
				_fail("meal '%s' needs '%s', but no item with that item_id exists. It can never be cooked." % [item_id, ingredient])
			if int(row.get("quantity", 0)) < 1:
				_fail("meal '%s' needs %d of '%s' - every ingredient is at least one." % [item_id, int(row.get("quantity", 0)), ingredient])

		# THE SAME BURN CURVE AS A FISH, so the same inversion is the same bug:
		# mastery below the level and the meal silently never burns.
		var floor_level: int = int(recipe.get("level", 1))
		if floor_level < 1:
			_fail("meal '%s' has recipe level %d - cooking levels start at 1." % [item_id, floor_level])
		if int(recipe.get("mastery_level", 1)) < floor_level:
			_fail("meal '%s' has mastery level %d below its level %d. It would never burn." % [item_id, int(recipe.get("mastery_level", 1)), floor_level])
		if int(recipe.get("xp", 0)) <= 0:
			_fail("meal '%s' grants no cooking XP. It can be cooked but trains nothing." % item_id)

	# NO RECIPE MAY NEED ITSELF, through any number of meals in between. A meal
	# may take another (Shadowcap Soup takes Bone Broth), so the recipes are a
	# graph, and a loop in it is a meal nobody can ever make first. Walked depth
	# first; a meal met again while it is still on the path is the loop.
	var state: Dictionary = {}   # item_id -> 1 on the current path, 2 finished
	for item in items:
		if not (item.get("recipe", {}) as Dictionary).is_empty():
			_walk_recipe(String(item["item_id"]), by_id, state, [])


func _walk_recipe(item_id: String, by_id: Dictionary, state: Dictionary, path: Array) -> void:
	if int(state.get(item_id, 0)) == 2:
		return
	if int(state.get(item_id, 0)) == 1:
		var loop: Array = path.slice(path.find(item_id)) + [item_id]
		_fail("recipes go round in a circle: %s. None of them can ever be cooked first." % " -> ".join(PackedStringArray(loop)))
		return
	var row: Dictionary = by_id.get(item_id, {})
	var recipe: Dictionary = row.get("recipe", {})
	state[item_id] = 1
	for ingredient in recipe.get("ingredients", []):
		var next_id: String = String(ingredient.get("item_id", ""))
		if by_id.has(next_id):
			_walk_recipe(next_id, by_id, state, path + [item_id])
	state[item_id] = 2


func _validate_material_drops(enemies: Array, known: Dictionary) -> void:
	# WHAT A MONSTER DROPS BESIDES ITS BAG (0.74.0). Every way one of these
	# goes wrong is silent on the server: a typo'd id rolls and grants nothing,
	# a chance of 0 never rolls, a chance above 1 is clamped and hides that it
	# was meant to be something else, and a min above max is a quantity the
	# roll cannot draw. So each one refuses the export.
	for enemy in enemies:
		var enemy_id: String = String(enemy.get("enemy_id", ""))
		var seen: Dictionary = {}
		var drops: Array = enemy.get("material_drops", [])
		for row in drops:
			var item_id: String = String(row.get("item_id", ""))
			var chance: float = float(row.get("chance", 0.0))
			var low: int = int(row.get("min", 0))
			var high: int = int(row.get("max", 0))
			if not known.has(item_id):
				_fail("enemy '%s' drops '%s', but no item with that item_id exists." % [enemy_id, item_id])
			if chance <= 0.0 or chance > 1.0:
				_fail("enemy '%s' drops '%s' at chance %s - it must be above 0 and at most 1." % [enemy_id, item_id, chance])
			if low < 1 or high < low:
				_fail("enemy '%s' drops %d-%d of '%s' - it must be at least 1, and min no more than max." % [enemy_id, low, high, item_id])
			# Two rows for one item are two independent rolls, which is a
			# different chance from either number written down.
			if seen.has(item_id):
				_fail("enemy '%s' lists '%s' twice in material_drops - make it one row." % [enemy_id, item_id])
			seen[item_id] = true
		# An enemy that pays nothing is never claimed, so its drops never roll.
		# REFUSED, NOT WARNED (0.74.0, at the merge): the six large slimes were
		# given 60% ore as the plan was written, and the only sign it could
		# never pay was a warning on every export. The ore is on the smalls
		# they split into, which are the kills that pay.
		if not drops.is_empty() and not bool(enemy.get("grants_rewards", true)):
			_fail("enemy '%s' grants no rewards, so its material_drops can never roll - put them on what it splits into." % enemy_id)


func _validate_smith(constants: Dictionary, items: Array, known: Dictionary) -> void:
	# THE SMITH AND THE CROWN'S CERTIFICATES (0.74.0). The server takes these
	# materials out of a bag by id, so an id that names nothing is a temper or
	# a certificate nobody can ever pay for - refused here rather than found by
	# the first player to save up for it.
	if int(constants.get("temper_step", 0)) < 1:
		_fail("constants.temper_step must be at least 1 - a temper that raises nothing still takes the gold.")
	var cap: int = int(constants.get("temper_cap", 0))
	var perfect: int = int(constants.get("quality_perfect", 0))
	if cap <= 100 or cap >= perfect:
		_fail("constants.temper_cap is %d - it must be above 100 and below quality_perfect (%d): tempering never makes a Perfect." % [cap, perfect])
	if float(constants.get("temper_gold_rate", 0.0)) <= 0.0:
		_fail("constants.temper_gold_rate must be above 0. A free temper is a gold sink switched off.")

	var certs: Array = constants.get("certifications", [])
	var last_max_tier: int = 0
	for i in certs.size():
		var cert: Dictionary = certs[i]
		var rank: int = int(cert.get("rank", -1))
		# EARNED IN ORDER, one rank after another, so the list is the ladder.
		if rank != i + 1:
			_fail("constants.certifications[%d] is rank %d - the ranks run 1, 2, 3... in order." % [i, rank])
		if String(cert.get("name", "")) == "":
			_fail("certification rank %d has no name." % rank)
		if int(cert.get("level", 0)) < 1 or int(cert.get("gold", 0)) < 1:
			_fail("certification rank %d needs level %d and %d gold - both must be at least 1." % [rank, int(cert.get("level", 0)), int(cert.get("gold", 0))])
		if int(cert.get("max_tier", 0)) <= last_max_tier:
			_fail("certification rank %d lets a smith temper up to tier %d, no higher than the rank below it." % [rank, int(cert.get("max_tier", 0))])
		last_max_tier = int(cert.get("max_tier", 0))
		_validate_material_list("certification rank %d" % rank, cert.get("materials", []), known)

	var costs: Array = constants.get("temper_costs", [])
	var tiers: Dictionary = {}
	for cost in costs:
		var tier: int = int(cost.get("tier", 0))
		var needs: int = int(cost.get("certification", -1))
		if tier < 1 or tiers.has(tier):
			_fail("constants.temper_costs has tier %d %s." % [tier, "twice" if tiers.has(tier) else "- tiers start at 1"])
		tiers[tier] = true
		_validate_material_list("tempering tier %d" % tier, cost.get("materials", []), known)
		if needs < 0 or needs > certs.size():
			_fail("tempering tier %d needs certification %d, which is not a rank (0 to %d)." % [tier, needs, certs.size()])
			continue
		# THE TWO TABLES SAY ONE THING TWICE: the rank a tier needs, and the
		# highest tier a rank allows. They must agree, or the status the smith
		# shows ("Journeyman: up to cobalt") and the temper it refuses differ.
		if needs > 0 and int(certs[needs - 1].get("max_tier", 0)) < tier:
			_fail("tempering tier %d needs rank %d, but that rank only reaches tier %d." % [tier, needs, int(certs[needs - 1].get("max_tier", 0))])
		if needs > 1 and int(certs[needs - 2].get("max_tier", 0)) >= tier:
			_fail("tempering tier %d needs rank %d, but rank %d already reaches it." % [tier, needs, needs - 1])

	# EVERY PIECE THAT ROLLS CAN BE TEMPERED: gear of a tier with no row would
	# be refused with nothing to say why. A warning, because content can run
	# ahead of the smith and still be worth exporting.
	var untemperable: Dictionary = {}
	for item in items:
		var slot: String = String(item.get("equip_slot_name", "NONE"))
		if slot != "NONE" and not tiers.has(int(item.get("tier", 0))):
			untemperable[int(item.get("tier", 0))] = true
	if not untemperable.is_empty():
		_warn("gear of tier(s) %s has no row in constants.temper_costs, so the smith cannot temper it." % str(untemperable.keys()))

	# THE PATRONS' TITLES, lowest first, each further than the last; the
	# smallest gift no bigger than the first title, or a title could be had
	# with one donation that is not allowed.
	var titles: Array = constants.get("patron_titles", [])
	if titles.is_empty():
		_fail("constants.patron_titles is empty - donating would earn nothing to show.")
	var last_at: int = 0
	for row in titles:
		if String(row.get("title", "")) == "" or int(row.get("at", 0)) <= last_at:
			_fail("constants.patron_titles holds %s - each has a title and a threshold above the one before." % str(row))
		last_at = int(row.get("at", 0))
	var minimum: int = int(constants.get("donation_minimum", 0))
	if minimum < 1 or (not titles.is_empty() and minimum > int(titles[0].get("at", 0))):
		_fail("constants.donation_minimum is %d - it must be at least 1 and no more than the first title's threshold." % minimum)


func _validate_material_list(what: String, materials: Array, known: Dictionary) -> void:
	if materials.is_empty():
		_fail("%s takes no materials." % what)
	for row in materials:
		var item_id: String = String(row.get("item_id", ""))
		if not known.has(item_id):
			_fail("%s takes '%s', but no item with that item_id exists." % [what, item_id])
		if int(row.get("quantity", 0)) < 1:
			_fail("%s takes %d of '%s' - every material is at least one." % [what, int(row.get("quantity", 0)), item_id])


func _validate_skill_curves(constants: Dictionary) -> void:
	# THE SERVER LEVELS THESE TWO NOW, off this table. A missing entry does not
	# throw — gamedata.py falls back to 1.18 — so the skill quietly climbs on a
	# curve nobody chose, and the client's own bar disagrees with the level the
	# server hands back.
	var growth: Dictionary = constants.get("skill_xp_growth", {})

	for skill in ["fishing", "cooking"]:
		if not growth.has(skill):
			_fail("constants.skill_xp_growth has no '%s'. The server would level it on a fallback curve." % skill)

	# A factor at or below 1 makes each level cost the same or LESS than the
	# last, so one grant can cascade through dozens of levels. apply_xp() caps
	# the loop at 200 to stop the worker spinning, which turns a data mistake
	# into a player at level 200 rather than an error.
	for skill in growth.keys():
		if float(growth[skill]) <= 1.0:
			_fail("skill_xp_growth['%s'] is %s. A factor at or below 1.0 makes levels cheaper as you climb." % [skill, growth[skill]])

	if int(constants.get("skill_xp_base", 0)) <= 0:
		_fail("constants.skill_xp_base must be positive.")

	var burn: float = float(constants.get("cook_burn_max", -1.0))
	if burn < 0.0 or burn > 1.0:
		_fail("constants.cook_burn_max is %s — it is a probability and must be 0..1." % burn)

	if int(constants.get("fishing_tier_per_level", 0)) < 1:
		_fail("constants.fishing_tier_per_level must be at least 1.")

	# A RATE OF ZERO IS NOT A VALID TUNING, IT IS A DISABLED SINK. There would
	# then be nothing in the game destroying gold, and supply would climb
	# without bound with nothing in the export to say it had stopped. If the tax
	# is ever meant to be switched off that should be a deliberate edit here,
	# not a 0.0 that reads like any other number.
	var tax: float = float(constants.get("kingdom_tax_rate", -1.0))
	if tax <= 0.0 or tax >= 1.0:
		_fail("constants.kingdom_tax_rate is %s — it is a fraction and must be above 0 and below 1." % tax)

	if int(constants.get("kingdom_tax_minimum", 0)) < 1:
		_fail("constants.kingdom_tax_minimum must be at least 1, or small trades are untaxed and splitting a big one avoids the sink entirely.")


func _validate_quality(constants: Dictionary) -> void:
	# THE ROLL RANGE MUST HOLD 100, or a roll could never land on the piece's
	# own number and the triangle the server draws from has no peak. The
	# Perfect sits above the range, so a Perfect is never an ordinary roll.
	var low: int = int(constants.get("quality_low", 0))
	var high: int = int(constants.get("quality_high", 0))
	var perfect: int = int(constants.get("quality_perfect", 0))
	if low < 10 or low > 100 or high < 100 or high > 999:
		_fail("constants.quality_low/high are %d/%d - the range must run from 10-100 to 100-999." % [low, high])
	if perfect <= high or perfect > 999:
		_fail("constants.quality_perfect is %d - it must be above quality_high (%d) and at most 999." % [perfect, high])
	if int(constants.get("quality_perfect_odds", 0)) < 1:
		_fail("constants.quality_perfect_odds must be at least 1 (one Perfect in N drops).")

	# EVERY LETTER IS ONE STAT, ONCE, AND A REAL ONE. A rolled id is spelled
	# with these, so a letter used twice would read one stat's roll as
	# another's, and NEVER CHANGE ONE once a piece has dropped: every roll
	# already stored is spelled with the old letter, and would stop being an
	# item at all.
	var fields: Array = constants.get("quality_fields", [])
	var letters: Dictionary = {}
	var probe := ItemData.new()
	if fields.is_empty():
		_fail("constants.quality_fields is empty - no stat could roll.")
	for pair in fields:
		if not (pair is Array) or pair.size() != 2:
			_fail("constants.quality_fields holds %s - each entry is [letter, field]." % str(pair))
			continue
		var letter: String = String(pair[0])
		var field: String = String(pair[1])
		if letter.length() != 1 or letter < "a" or letter > "z":
			_fail("quality_fields letter '%s' must be one lowercase letter." % letter)
		if letters.has(letter):
			_fail("quality_fields uses '%s' for both %s and %s." % [letter, letters[letter], field])
		letters[letter] = field
		if not (field in probe) or typeof(probe.get(field)) != TYPE_INT:
			_fail("quality_fields names '%s', which is not a whole-number ItemData stat." % field)

	# THE RESISTANCE'S LETTER IS ITS OWN, and its numbers fit its spelling: one
	# digit of element, two of percent.
	var resist_letter: String = String(constants.get("resist_letter", ""))
	if resist_letter.length() != 1 or resist_letter < "a" or resist_letter > "z" or letters.has(resist_letter):
		_fail("constants.resist_letter '%s' must be one lowercase letter no stat uses." % resist_letter)
	for element in constants.get("resist_elements", []):
		if int(element) < 1 or int(element) > 9:
			_fail("constants.resist_elements holds %s - an element is spelled with one digit, 1-9." % str(element))
	for row in constants.get("resist_ranges", []):
		if not (row is Array) or row.size() != 2 or int(row[0]) > int(row[1]) or int(row[1]) > 99 or int(row[0]) < 0:
			_fail("constants.resist_ranges holds %s - each is [low, high], 0-99." % str(row))
	if int(constants.get("resist_cap", 0)) < 1 or int(constants.get("resist_cap", 0)) > 90:
		_fail("constants.resist_cap must be 1-90: a resistance never makes an element harmless.")


func _report_iconless() -> void:
	if _iconless.is_empty():
		return
	_iconless.sort()
	var shown := PackedStringArray()
	for item_id in _iconless.slice(0, 8):
		shown.append(String(item_id))
	var line: String = "      " + ", ".join(shown)
	if _iconless.size() > shown.size():
		line += ", ..."
	print("    %d item(s) have no icon and will render as an empty cell:" % _iconless.size())
	print(line)


func _annotate_placement(enemies: Array) -> void:
	# Write placed_count onto every exported enemy row.
	#
	# WHAT THE SERVER DOES WITH IT. /api/combat/kill cannot see the fight, so the
	# only honest question left is whether this many kills could physically have
	# happened: an enemy that exists three times, on a respawner, cannot be
	# killed more than three times per respawn however loudly a client insists.
	# That ceiling is the world's, not a number somebody picked, and only Godot
	# can see the world - which is why it is computed here and shipped rather
	# than guessed at server-side.
	#
	# AN UNDERCOUNT REFUSES HONEST PLAYERS; an overcount only loosens the
	# ceiling. Every fallback below therefore errs towards counting MORE, and
	# anything that cannot be resolved at all is left at zero, which the server
	# reads as "do not judge this one" rather than as "impossible".
	#
	# TWO WAYS TO NAME AN ENEMY SCENE, because this project has two shapes of
	# them. The thin elemental variants (fireboss.tscn and its thirty-odd
	# siblings) name their EnemyData directly, which is exact. The five original
	# full scenes - bushmage, bushsniper, electricsprite, firesprite, poisonslime
	# - name a SCRIPT and no resource at all, which is what the note on
	# _report_unplaced_enemies() means by nothing connecting a scene to its data.
	# For those the filename is used, and only when it matches an enemy_id that
	# was actually exported, so a typo resolves to nothing instead of to the
	# wrong enemy.
	#
	# Validated against this project before it was written: the two paths
	# together resolve 40 of 42 enemy scenes and find 35 placed instances, which
	# is exactly the number of enemy nodes in field.tscn counted independently.
	# The two that do not resolve are bossenemy.tscn, a base other scenes inherit
	# from and nothing places directly, and poisonslime.tscn, whose enemy_id is
	# poisonslimelarge - and that one awards nothing, so its count is never read.
	var known: Dictionary = {}
	for row in enemies:
		known[String(row.get("enemy_id", ""))] = true

	var enemy_scenes: Array = _find_files("res://scene/enemy/", ".tscn")
	var scene_to_enemy: Dictionary = _scene_to_enemy
	var unresolved: Array = []

	for scene_path in enemy_scenes:
		var file := FileAccess.open(scene_path, FileAccess.READ)
		if file == null:
			continue
		var text: String = file.get_as_text()
		file.close()

		var enemy_id: String = ""

		# 1. The EnemyData the scene names, when it names one.
		var marker: String = "res://data/enemies/"
		var at: int = text.find(marker)
		if at != -1:
			var tres_at: int = text.find(".tres", at)
			if tres_at != -1:
				enemy_id = text.substr(at + marker.length(), tres_at - at - marker.length())

		# 2. Otherwise the SCRIPT's ENEMY_DATA constant, which is how the five
		#    original full scenes name their data - bossenemy.gd line 38 is
		#    `const ENEMY_DATA := preload("res://data/enemies/boss.tres")`, and
		#    BaseEnemy falls back to it when the scene leaves enemy_data null.
		#
		#    THE CONSTANT, NOT THE FIRST PATH IN THE FILE. poisonslime.gd
		#    preloads SMALL_DATA and LARGE_DATA, in that order, so "the first
		#    res://data/enemies/ in the script" would resolve the LARGE slime's
		#    scene to the SMALL slime's id and put the ceiling on the wrong
		#    enemy. Anchoring to ENEMY_DATA leaves that scene unresolved, which
		#    is the correct answer for it.
		#
		#    This is what the filename alone got wrong: bossenemy.tscn holds
		#    the enemy whose id is "boss", so the base boss - 700 xp, the
		#    highest in the field set - was counted as placed nowhere and
		#    therefore exempted from the ceiling entirely.
		if not known.has(enemy_id):
			enemy_id = _enemy_id_from_scripts(text, known)

		# 3. Otherwise the filename, and only if it names a real enemy.
		if not known.has(enemy_id):
			var stem: String = String(scene_path).get_file().get_basename()
			enemy_id = stem if known.has(stem) else ""

		if enemy_id == "":
			unresolved.append(String(scene_path).get_file())
			var splitter: String = _splitter_from_scripts(text, known)
			if splitter != "":
				_splitter_scene_to_enemy[scene_path] = splitter
		else:
			scene_to_enemy[scene_path] = enemy_id

	# Every .tscn that is not itself an enemy, counted for instances of each.
	var counts: Dictionary = {}
	for world_path in _find_files("res://scene/", ".tscn"):
		if world_path.begins_with("res://scene/enemy/"):
			continue
		var world := FileAccess.open(world_path, FileAccess.READ)
		if world == null:
			continue
		var world_text: String = world.get_as_text()
		world.close()

		for scene_path in scene_to_enemy.keys():
			var n: int = _count_instances(world_text, String(scene_path))
			if n > 0:
				var eid: String = String(scene_to_enemy[scene_path])
				counts[eid] = int(counts.get(eid, 0)) + n

	# A SPLITTER PUTS MORE INTO THE WORLD THAN ITSELF. One placed large slime
	# duplicates once and each large bursts into small_count smalls, so every
	# respawn of it releases (1 + 1) x small_count of the enemy it splits into.
	# Crediting only the placements in the scene files would put a ceiling of 0
	# on the smalls - which the server reads as "do not judge" - or, once the
	# small is also placed somewhere, a ceiling eight times too low that refuses
	# honest players. The yield is read off the large's own scene, so a variant
	# that changes small_count is counted as it plays.
	var by_id: Dictionary = {}
	for row in enemies:
		by_id[String(row.get("enemy_id", ""))] = row
	var split_yield: Dictionary = {}
	for scene_path in scene_to_enemy.keys():
		var large_id: String = String(scene_to_enemy[scene_path])
		if split_yield.has(large_id) or String(by_id.get(large_id, {}).get("split_into", "")) == "":
			continue
		split_yield[large_id] = _split_yield(String(scene_path))
	for large_id in split_yield.keys():
		var into: String = String(by_id[large_id]["split_into"])
		counts[into] = int(counts.get(into, 0)) + int(counts.get(large_id, 0)) * int(split_yield[large_id])

	for row in enemies:
		row["placed_count"] = int(counts.get(String(row.get("enemy_id", "")), 0))
		# HOW A SPLITTER SPLITS, for presence.py's books (0.10.0): a monster
		# with no authored spot is one of these, and only as many as its
		# large ones can have made.
		row["split_count"] = 0
		row["twins"] = false
		row["splits_into"] = String(row.get("split_into", ""))
	var splitters: Dictionary = _splitter_scene_to_enemy.duplicate()
	for scene_path in scene_to_enemy.keys():
		if split_yield.has(String(scene_to_enemy[scene_path])):
			splitters[scene_path] = scene_to_enemy[scene_path]
	for scene_path in splitters.keys():
		var splitter_id: String = String(splitters[scene_path])
		if not by_id.has(splitter_id):
			continue
		# WHAT IT SPLITS INTO: its EnemyData's split_into, or - for the
		# poison slime, whose script holds both forms - its SMALL_DATA.
		if String(by_id[splitter_id]["splits_into"]) == "":
			by_id[splitter_id]["splits_into"] = _small_from_scripts(String(scene_path), known)
		if String(by_id[splitter_id]["splits_into"]) == "":
			continue
		var packed: PackedScene = load(String(scene_path)) as PackedScene
		if packed == null:
			continue
		var node: Node = packed.instantiate()
		by_id[splitter_id]["split_count"] = int(node.get("small_count")) if "small_count" in node else 0
		by_id[splitter_id]["twins"] = "duplicate_range" in node and float(node.get("duplicate_range")) > 0.0
		node.free()

	var total: int = 0
	for eid in counts.keys():
		total += int(counts[eid])
	print("    placement: %d enemy instances across %d types (the server's kill ceiling)"
		% [total, counts.size()])
	if not unresolved.is_empty():
		unresolved.sort()
		var names := PackedStringArray()
		for scene_name in unresolved:
			names.append(String(scene_name))
		# Not a warning: both known cases are benign and saying so every export
		# would train you to skip the line. It is printed because an entry here
		# that is NOT one of those two is an enemy the ceiling cannot protect.
		print("      (%d scene(s) map to no enemy_id, so they are left uncounted: %s)"
			% [unresolved.size(), ", ".join(names)])


func _small_from_scripts(scene_path: String, known: Dictionary) -> String:
	# The enemy_id a scene's script names as SMALL_DATA, or "".
	var scene_text: String = FileAccess.get_file_as_string(scene_path)
	var at: int = scene_text.find("res://src/")
	while at != -1:
		var end: int = scene_text.find(".gd", at)
		if end == -1:
			break
		var code: String = FileAccess.get_file_as_string(scene_text.substr(at, end - at + 3))
		var const_at: int = code.find("const SMALL_DATA")
		if const_at != -1:
			var marker: String = "res://data/enemies/"
			var path_at: int = code.find(marker, const_at)
			var tres_at: int = code.find(".tres", path_at) if path_at != -1 else -1
			if tres_at != -1:
				var candidate: String = code.substr(path_at + marker.length(), tres_at - path_at - marker.length())
				if known.has(candidate):
					return candidate
		at = scene_text.find("res://src/", end)
	return ""


func _splitter_from_scripts(scene_text: String, known: Dictionary) -> String:
	# The enemy_id a scene's script names as LARGE_DATA - the large form of a
	# monster that holds both of its forms in one scene - or "".
	var at: int = scene_text.find("res://src/")
	while at != -1:
		var end: int = scene_text.find(".gd", at)
		if end == -1:
			break
		var file := FileAccess.open(scene_text.substr(at, end - at + 3), FileAccess.READ)
		if file != null:
			var code: String = file.get_as_text()
			file.close()
			var const_at: int = code.find("const LARGE_DATA")
			if const_at != -1:
				var marker: String = "res://data/enemies/"
				var path_at: int = code.find(marker, const_at)
				var tres_at: int = code.find(".tres", path_at) if path_at != -1 else -1
				if tres_at != -1:
					var candidate: String = code.substr(path_at + marker.length(), tres_at - path_at - marker.length())
					if known.has(candidate):
						return candidate
		at = scene_text.find("res://src/", end)
	return ""


func _enemy_id_from_scripts(scene_text: String, known: Dictionary) -> String:
	# The enemy_id named by the ENEMY_DATA constant of any script this scene
	# attaches, or "" when there is not exactly one answer.
	#
	# Reads the .gd as TEXT rather than loading it. Loading would run the class
	# through the parser during an export, and a script that does not currently
	# compile would take the whole export down with it - which is the opposite
	# of what a tool that exists to REPORT problems should do.
	var marker: String = "res://data/enemies/"
	var found: String = ""

	var search_from: int = 0
	while true:
		var at: int = scene_text.find("res://src/", search_from)
		if at == -1:
			break
		var end: int = scene_text.find(".gd", at)
		search_from = at + 10
		if end == -1:
			continue
		var script_path: String = scene_text.substr(at, end - at + 3)

		var file := FileAccess.open(script_path, FileAccess.READ)
		if file == null:
			continue
		var code: String = file.get_as_text()
		file.close()

		var const_at: int = code.find("ENEMY_DATA")
		if const_at == -1:
			continue
		var path_at: int = code.find(marker, const_at)
		if path_at == -1:
			continue
		var tres_at: int = code.find(".tres", path_at)
		if tres_at == -1:
			continue
		var candidate: String = code.substr(
			path_at + marker.length(), tres_at - path_at - marker.length())
		if not known.has(candidate):
			continue

		# TWO DIFFERENT ANSWERS IS NOT AN ANSWER. A scene attaching two scripts
		# that each name a different enemy is ambiguous, and guessing would put
		# the ceiling on the wrong one - which under-counts the other and
		# exempts it. Returning "" leaves both alone.
		if found != "" and found != candidate:
			return ""
		found = candidate

	return found


func _count_instances(world_text: String, scene_path: String) -> int:
	# How many nodes in this world are instances of that scene.
	#
	# A .tscn names each external resource once, with an id, and every node instanced
	# from it repeats that id - so the id is found once and its instance lines
	# counted. Bounded to the ext_resource's own line, because the path also
	# appears in other places and only that line carries the id.
	var at: int = world_text.find(scene_path)
	if at == -1:
		return 0
	var line_end: int = world_text.find("\n", at)
	if line_end == -1:
		line_end = world_text.length()
	var id_at: int = world_text.find("id=\"", at)
	if id_at == -1 or id_at > line_end:
		return 0
	id_at += 4
	var id_end: int = world_text.find("\"", id_at)
	if id_end == -1:
		return 0

	var needle: String = "instance=ExtResource(\"%s\")" % world_text.substr(id_at, id_end - id_at)
	var count: int = 0
	var search_from: int = 0
	while true:
		var hit: int = world_text.find(needle, search_from)
		if hit == -1:
			break
		count += 1
		search_from = hit + needle.length()
	return count


func _report_unplaced_enemies() -> void:
	# AN ENEMY NOBODY CAN MEET IS A PET NOBODY CAN GET.
	#
	# _report_reachability() above counts items shelved above every drop ceiling.
	# This is the other half of the same question, one step further back: an item
	# can be perfectly reachable in the loot table and still unobtainable because
	# the ENEMY that carries it is not placed in any scene. The pets are the case
	# that matters - each one is carried by exactly one enemy, so an unplaced
	# enemy silently removes a collectable from the game with nothing anywhere
	# reporting it.
	#
	# BY SCENE PATH, NOT BY enemy_id, and that is deliberate. Nothing connects an
	# enemy .tscn to its EnemyData as data - the scene names a script, the script
	# knows the resource - so mapping one to the other would mean a hand-written
	# table here, which is the same duplicated-decision antipattern this file
	# exists to prevent. Comparing paths needs no map and cannot drift.
	#
	# A WARNING, NEVER AN ERROR. An enemy spawned from GDScript at runtime is
	# invisible to this check: it only reads scenes. The poison slime duplicates
	# itself through a path in its own script, and a future spawner could place
	# anything. So this reports a suspicion for a human to confirm, not a verdict.
	var enemy_scenes: Array = _find_files("res://scene/enemy/", ".tscn")
	if enemy_scenes.is_empty():
		return

	# Every .tscn in the project EXCEPT the enemy scenes themselves. An enemy
	# referenced only by another enemy is still worth flagging - a boss summoning
	# a stalker is real, but so is a leftover reference in a scene nothing loads.
	var referenced: Dictionary = {}
	for scene_path in _find_files("res://scene/", ".tscn"):
		if scene_path.begins_with("res://scene/enemy/"):
			continue
		var file := FileAccess.open(scene_path, FileAccess.READ)
		if file == null:
			continue
		var text: String = file.get_as_text()
		file.close()
		for enemy_scene in enemy_scenes:
			if text.find(enemy_scene) != -1:
				referenced[enemy_scene] = true

	# SPAWNED BY SPLITTING IS PLACED. A large slime's EnemyData names the small
	# it bursts into (split_into), so windslime.tscn standing in no scene is
	# not a lost enemy - every placed windslimelarge makes eight of them. Any
	# EnemyData named by another's split_into is reachable that way.
	var split_targets: Dictionary = {}
	for data_path in _find_files("res://data/enemies/", ".tres"):
		var data_text: String = FileAccess.get_file_as_string(data_path)
		if data_text.find("\nsplit_into = ") == -1:
			continue
		for other_path in _find_files("res://data/enemies/", ".tres"):
			if other_path != data_path and data_text.find('path="%s"' % other_path) != -1:
				split_targets[other_path] = true

	var unplaced: Array = []
	for enemy_scene in enemy_scenes:
		if referenced.has(enemy_scene):
			continue
		var scene_text: String = FileAccess.get_file_as_string(enemy_scene)
		var spawned: bool = false
		for target in split_targets.keys():
			if scene_text.find(String(target)) != -1:
				spawned = true
		if not spawned:
			unplaced.append(String(enemy_scene).get_file())

	if unplaced.is_empty():
		return

	unplaced.sort()
	var names := PackedStringArray()
	for scene_name in unplaced:
		names.append(String(scene_name))
	print("    %d enemy scene(s) are placed in no world scene: %s"
		% [unplaced.size(), ", ".join(names)])
	print("      Anything they alone drop - pets especially - cannot be obtained.")
	print("      Runtime spawning from GDScript is invisible here; confirm before acting.")


func _report_reachability(items: Array, enemies: Array) -> void:
	# NOT A FAILURE — A HEADCOUNT. Shelving content by putting it above every
	# enemy's ceiling is a deliberate move here (the jade rod and the large
	# potions are waiting on a boss that does not exist yet), so this cannot
	# refuse. But "finished and unreachable" and "finished and forgotten" look
	# identical in the data, and printing the number once an export is the
	# cheapest way to tell them apart.
	var ceiling: int = 0
	for enemy in enemies:
		ceiling = maxi(ceiling, int(enemy.get("max_loot_tier", 1)))

	var excluded := ["PET", "QUEST", "CURRENCY", "FISH"]
	var shelved: Array = []
	for item in items:
		if not bool(item.get("droppable", true)):
			continue
		if String(item.get("type_name", "")) in excluded:
			continue
		if int(item.get("tier", 1)) > ceiling:
			shelved.append(item["item_id"])

	if shelved.is_empty():
		return

	shelved.sort()

	# PackedStringArray explicitly: String.join() takes one, and handing it a
	# plain Array leans on an implicit conversion to do the right thing with
	# Variants. Not worth finding out mid-export.
	var sample := PackedStringArray()
	for item_id in shelved.slice(0, 8):
		sample.append(String(item_id))
	var line: String = "      " + ", ".join(sample)
	if shelved.size() > sample.size():
		line += ", ..."

	print("    %d droppable items sit above every enemy ceiling (tier %d) and cannot drop:"
		% [shelved.size(), ceiling])
	print(line)


# =============================================================================
# ITEMS
# =============================================================================

func _export_items() -> Array:
	var out: Array = []
	var seen: Dictionary = {}

	for path in _find_files(ITEMS_PATH, ".tres"):
		var res: Resource = ResourceLoader.load(path)
		if res == null or not (res is ItemData):
			# Not an error — data/items/ may hold other resources later. The
			# count printed at the end is the check that matters.
			continue

		var item: ItemData = res

		if item.item_id == "":
			_warn("%s has an empty item_id — skipped." % path)
			continue

		# A duplicate item_id is a real defect, not a cosmetic one: the server
		# would index by id and one of the two would simply vanish from every
		# loot table with no error anywhere.
		if seen.has(item.item_id):
			_fail("duplicate item_id '%s' in %s and %s" % [item.item_id, seen[item.item_id], path])
			continue
		seen[item.item_id] = path
		_check_restores(item, path)
		_check_icon(item)

		# COPIED OUT ELEMENT BY ELEMENT rather than handed over as-is.
		# ItemData.required_classes is an Array[String] belonging to a Resource
		# that stays loaded; putting it straight in the row would export a
		# reference to the live array and hand a TYPED array to the JSON
		# writer. A plain Array of plain Strings is what the file should
		# contain and what _validate_equipment() below reads back.
		var required_classes: Array = []
		for class_id in item.required_classes:
			required_classes.append(String(class_id))

		out.append({
			"item_id": item.item_id,
			"display_name": item.display_name,
			"tier": item.tier,
			"type": int(item.type),
			"type_name": _type_name(int(item.type)),
			"value": item.value,
			"stackable": item.stackable,
			"max_stack": item.max_stack,
			"required_level": item.required_level,

			# THE SKILL GATE, exported even though nothing on the server reads
			# it yet. It is the half of the requirement that cannot be a
			# character level — see itemdata.gd's comment on required_skill —
			# and the trade endpoint is where it has to be enforced, so it has
			# to reach the JSON before that endpoint can be written. Same
			# uniform row shape as the cooking fields below: exported for every
			# item, with "" meaning no requirement, so the Python side never has
			# to ask what type it is holding first.
			"required_skill": item.required_skill,
			"required_skill_level": item.required_skill_level,

			# WHAT DRINKING IT ACTUALLY DOES. Exported because the server now
			# has two reasons to know, and neither existed when these fields
			# were client-only.
			#
			# /api/character/consume destroys the item, so it ought to be able
			# to say what it authorised rather than only that something
			# happened. And _report_unexplained_heals() compares a rise in hp
			# against what regeneration plus authorised potions could account
			# for - without an amount, ANY potion inside the window explains
			# ANY rise, which is a check with a hole the width of one cheap
			# potion.
			#
			# EXPORTED FOR EVERY ITEM, with target 0 (NONE) and amount 0 for
			# things that restore nothing, so the Python side never has to ask
			# what type it is holding before reading the fields.
			#
			# The NAME sits beside the integer for the same reason type_name
			# does: ItemData.RestoreTarget is an ordered enum, and inserting a
			# value at the top would renumber every one below it while a server
			# filtering on `== 1` carried on silently doing the wrong thing.
			"restore_target": int(item.restore_target),
			"restore_target_name": _restore_target_name(int(item.restore_target)),
			"restore_amount": item.restore_amount,

			# Whether an enemy may roll it at all, independent of its tier.
			# gamedata.loot_pool() has to skip a false here or a cooked fish
			# drops off a slime — see the field's own comment in itemdata.gd.
			"droppable": item.droppable,

			# WHAT WEARING IT MEANS. The save endpoint stores a character's
			# equipment as {slot_name: item_id}, and until these shipped it
			# could check only that the id named SOME item — so
			# {"helm": "embersword"} was a legal save and the player wore a
			# sword on their head with the server's blessing.
			#
			# required_classes is here for the same reason and is the sharper
			# one: it is the only gate stopping a warrior wearing a mage's robe
			# for its armour, and a gate the client alone enforces is a
			# suggestion.
			#
			# EXPORTED FOR EVERY ITEM — slot NONE, no classes, zero damage,
			# zero armour on a health potion — so the server reads the fields
			# without first asking what type it is holding. Same uniform row
			# shape as the cooking and restore blocks above.
			"equip_slot": int(item.equip_slot),
			"equip_slot_name": _equip_slot_name(int(item.equip_slot)),
			"required_classes": required_classes,

			# The numbers combat reads. `damage` is the MIDDLE of a band rather
			# than a fixed hit - damage_spread is how far either side of it a
			# roll can land, so an iron sword at 20 with a spread of 0.25 hits
			# for somewhere in 15-25.
			#
			# THE SPREAD IS EXPORTED EVEN THOUGH NOTHING ON THE SERVER ROLLS
			# ANYTHING. It is the only thing that can answer "could that hit
			# have come from that weapon", and the day the server starts
			# checking damage - or a second player watches the numbers pop off
			# an enemy - the band is what makes the question answerable.
			#
			# Authored per class, not per tier alone: a scepter fires ten times
			# a second and a sword swings once, so equal numbers would not be
			# equal weapons. See mage.gd and healer.gd on why the ladders differ.
			"damage": item.damage,
			"damage_spread": item.damage_spread,
			"armor_value": item.armor_value,

			# WHAT WEARING IT ADDS. gamedata.max_stats_for() sums the first two
			# into the character's maxima, because the status route clamps hp to
			# the server's maximum and a bonus it could not see would be clamped
			# away on every save. The damage percent is exported for the same
			# single source of truth, though only the client applies it today.
			"bonus_max_hp": item.bonus_max_hp,
			"bonus_max_mana": item.bonus_max_mana,
			"bonus_damage_percent": item.bonus_damage_percent,

			# THE COOKING RECIPE, because /api/cooking/cook is the thing that
			# decides what a raw fish becomes and it cannot be trusted to the
			# client - see docs/inventoryauthority.md. Exported for every item
			# rather than only for FISH: a uniform row shape means the Python
			# side reads item["cooks_into"] without first asking what type it is
			# holding, and "" is a perfectly good "not cookable".
			"cooks_into": item.cooks_into,
			"cook_level": item.cook_level,
			"cook_xp": item.cook_xp,
			"cook_mastery_level": item.cook_mastery_level,

			# What landing this fish is worth, read by /api/fishing/catch.
			"fishing_xp": item.fishing_xp,

			# BAIT (0.74.0): how many times a cast with it rolls the catch,
			# keeping the best fish. 0 is "not bait", which is every item but
			# three; /api/fishing/catch picks the carried bait with the most.
			"bait_rolls": item.bait_rolls,

			# THE MEAL'S BUFF AND RECIPE (0.74.0), exported for every item like
			# the cooking block above: kind 0 / "NONE" and an empty recipe on
			# anything that is not a meal, so the Python side reads the fields
			# without first asking what it is holding. The NAME beside the
			# integer for the reason type_name is there: the server stores and
			# compares the name, and an enum reordered here must not silently
			# re-point every buff it has recorded.
			"buff_kind": int(item.buff_kind),
			"buff_kind_name": _buff_kind_name(int(item.buff_kind)),
			"buff_amount": item.buff_amount,
			"buff_seconds": item.buff_seconds,
			"recipe": _recipe_row(item),
		})

	out.sort_custom(func(a, b): return a["item_id"] < b["item_id"])
	return out


func _check_icon(item: ItemData) -> void:
	# AN ITEM WITH NO ICON IS AN EMPTY-LOOKING CELL.
	#
	# ItemData.icon is a Texture2D, and a .tres pointing at art that is not
	# there loads with it null rather than failing - so the item exists, drops,
	# stacks and is worth gold, and renders as nothing. In a grid of slots that
	# are ALSO empty, the difference between "no item" and "an item with no
	# picture" is invisible.
	#
	# CHECKED HERE RATHER THAN OVER THE EXPORTED ROWS because the icon is not in
	# them - the server has no use for a texture. This is the only pass with the
	# resource open, the same reason _check_restores() lives beside it.
	#
	# A WARNING, NOT AN ERROR. Art arrives in batches and a placeholder-less item
	# is a normal state mid-pipeline; refusing to export would block the server
	# on a missing PNG it does not read.
	if item.icon == null:
		_iconless.append(item.item_id)


func _check_restores(item: ItemData, path: String) -> void:
	# A POTION THAT RESTORES NOTHING IS THE QUIETEST BUG IN THE CATALOGUE. The
	# use-handler routes by restore_target and applies restore_amount; if either
	# half is missing it takes the item, plays the sound, restores zero and says
	# nothing. The player reads that as the potion "not working" and there is no
	# error anywhere to disagree with them.
	#
	# The two halves fail differently, so they are reported differently:

	# AMOUNT WITH NO TARGET is always a mistake. There is no reading of
	# "restores 140 of nothing" that anyone intended.
	if item.restore_amount > 0 and item.restore_target == ItemData.RestoreTarget.NONE:
		_fail("'%s' restores %d but has restore_target = NONE — the restore goes nowhere. (%s)" % [item.item_id, item.restore_amount, path])
		return

	# TARGET WITH NO AMOUNT is the same mistake wearing the other shoe.
	if item.restore_target != ItemData.RestoreTarget.NONE and item.restore_amount <= 0:
		_fail("'%s' has a restore_target set but restore_amount = %d — using it does nothing. (%s)" % [item.item_id, item.restore_amount, path])
		return

	# NEITHER HALF SET, on a CONSUMABLE, is only PROBABLY wrong. RestoreTarget's
	# own comment reserves NONE for "food that does something else", and nothing
	# does something else yet — so this warns and lets the export through rather
	# than blocking the first item that uses the door the enum deliberately left
	# open.
	if item.type == ItemData.Type.CONSUMABLE and item.restore_target == ItemData.RestoreTarget.NONE:
		_warn("CONSUMABLE '%s' restores nothing — using it will consume it with no effect." % item.item_id)


func _type_name(type_index: int) -> String:
	if type_index < 0 or type_index >= TYPE_NAMES.size():
		# An enum value with no name means ItemData.Type gained an entry that
		# TYPE_NAMES above did not. Say so loudly — a silent "UNKNOWN" would
		# end up in a loot filter on the server.
		_fail("ItemData.Type value %d has no name in TYPE_NAMES — update this script." % type_index)
		return "UNKNOWN_%d" % type_index
	return TYPE_NAMES[type_index]


func _restore_target_name(target_index: int) -> String:
	if target_index < 0 or target_index >= RESTORE_TARGET_NAMES.size():
		# Same reasoning as _type_name() above. A silent "UNKNOWN" here would
		# reach the server's healing reconciler, match no stat, and turn every
		# potion of that kind into an unexplained heal in the log.
		_fail("ItemData.RestoreTarget value %d has no name in RESTORE_TARGET_NAMES — update this script." % target_index)
		return "UNKNOWN_%d" % target_index
	return RESTORE_TARGET_NAMES[target_index]


func _buff_kind_name(kind_index: int) -> String:
	# Named from GameConstants.BUFF_KINDS, the list that also travels in
	# constants.buff_kinds. _validate_meals() holds that list to ItemData.BuffKind
	# member by member, so a kind added to one and not the other refuses the
	# export rather than reaching the server as a name it cannot match.
	#
	# Read off the script, not the GameConstants autoload, like every constant
	# in _export_constants().
	var names: Array = _game_constant("BUFF_KINDS", [])
	if kind_index < 0 or kind_index >= names.size():
		_fail("ItemData.BuffKind value %d has no name in GameConstants.BUFF_KINDS - update that list." % kind_index)
		return "UNKNOWN_%d" % kind_index
	return String(names[kind_index])


func _recipe_row(item: ItemData) -> Dictionary:
	# {} for anything that is not a meal; otherwise its ingredients as a list
	# sorted by item_id, so the file diffs cleanly and the server reads the same
	# order every export, and the three numbers that mean what cook_level,
	# cook_xp and cook_mastery_level mean on a fish.
	#
	# COPIED OUT ELEMENT BY ELEMENT, for the reason required_classes is: the
	# Dictionary belongs to a Resource that stays loaded. The counts go through
	# int() because a hand-edited .tres can say 2.0 and JSON would carry it.
	if not item.is_meal():
		return {}
	var ingredients: Array = []
	for ingredient_id in item.recipe_ingredients:
		ingredients.append({
			"item_id": String(ingredient_id),
			"quantity": int(item.recipe_ingredients[ingredient_id]),
		})
	ingredients.sort_custom(func(a, b): return String(a["item_id"]) < String(b["item_id"]))
	return {
		"ingredients": ingredients,
		"level": item.recipe_level,
		"xp": item.recipe_xp,
		"mastery_level": item.recipe_mastery_level,
	}


func _equip_slot_name(slot_index: int) -> String:
	if slot_index < 0 or slot_index >= EQUIP_SLOT_NAMES.size():
		# Same reasoning as the two above, with a worse landing. The server
		# validates a save's equipment against this vocabulary, so an
		# "UNKNOWN_9" would name a slot no client can send and every attempt to
		# wear the new piece would come back 400 with nothing to say why.
		_fail("ItemData.EquipSlot value %d has no name in EQUIP_SLOT_NAMES — update this script." % slot_index)
		return "UNKNOWN_%d" % slot_index
	return EQUIP_SLOT_NAMES[slot_index]


# =============================================================================
# ENEMIES
# =============================================================================

func _export_enemies(constants: Dictionary) -> Array:
	# Reads data/enemies/*.tres — no scene instantiation, no _ready().
	# Structurally identical to _export_items()
	# above, which is the point: an enemy's rewards are data now, in the same
	# sense an item's tier always was.
	var out: Array = []
	var seen: Dictionary = {}

	for path in _find_files(ENEMIES_PATH, ".tres"):
		var res: Resource = ResourceLoader.load(path)
		if res == null or not (res is EnemyData):
			continue

		var enemy: EnemyData = res

		if enemy.enemy_id == "":
			_warn("%s has an empty enemy_id — skipped." % path)
			continue

		# A duplicate id is a hard error for the same reason it is with items:
		# the server indexes by id, so one of the two would simply vanish from
		# the roster with nothing anywhere to say it had.
		if seen.has(enemy.enemy_id):
			_fail("duplicate enemy_id '%s' in %s and %s" % [enemy.enemy_id, seen[enemy.enemy_id], path])
			continue
		seen[enemy.enemy_id] = path

		# "Drops no pet" and a named pet cannot both be meant: one of them is
		# a leftover, and either reading would hide a decision.
		if enemy.drops_no_pet and (enemy.pet_drop_id != "" or enemy.rare_pet_drop_id != ""):
			_fail("enemy '%s' says drops_no_pet but names a pet in %s" % [enemy.enemy_id, path])

		out.append({
			"enemy_id":          enemy.enemy_id,
			"display_name":      enemy.display_name,
			"resource":          path,
			"grants_rewards":    enemy.grants_rewards,
			# The server does not use this YET. It is here because elemental
			# damage is a design commitment rather than a maybe, and the moment
			# the server resolves a resistance it needs to know what hit the
			# player — at which point a field that has been in the contract all
			# along costs nothing, and one that has not means every deployed
			# client is sending kills the server cannot price.
			#
			# body_tint and projectile_damage are deliberately NOT here. A
			# colour is how the player recognises an element and a projectile's
			# damage is client simulation; neither helps the server decide what
			# a kill is worth, which is the line this file draws.
			"element":           enemy.element,
			"max_hp":            enemy.max_hp,
			"xp_reward":         enemy.xp_reward,
			"attack_xp_reward":  enemy.attack_xp_reward,
			"bag_drop_chance":   enemy.bag_drop_chance,
			"max_loot_tier":     enemy.max_loot_tier,
			"max_item_slots":    enemy.max_item_slots,
			"slot_fill_chance":  enemy.slot_fill_chance,
			# Rounded because a PackedFloat32Array holds 0.15 as
			# 0.15000000596, and the server compares these as odds.
			"tier_odds":         _rounded_odds(enemy.tier_odds),
			"tier_up_chance":    snappedf(enemy.tier_up_chance, 0.0001),
			"slots_are_gear":    enemy.slots_are_gear,
			"bonus_potion_chance": snappedf(enemy.bonus_potion_chance, 0.0001),
			"pet_drop_id":       enemy.pet_drop_id,
			"rare_pet_drop_id":  enemy.rare_pet_drop_id,
			"rare_pet_chance":   enemy.rare_pet_chance,
			"pet_odds_override": enemy.pet_odds_override,
			# 0 for an enemy that drops no pet on purpose (EnemyData.drops_no_pet).
			"pet_odds":          0 if enemy.drops_no_pet else _resolve_pet_odds(enemy.pet_odds_override, enemy.max_loot_tier, constants),
			# THE MYTHIC ROLL, "one in N", 0 for never. Worked out by
			# EnemyData.mythic_odds() from GameConstants' tables and the
			# override, so the server reads one number and restates no rule.
			"mythic_odds_override": enemy.mythic_odds_override,
			"mythic_odds":       enemy.mythic_odds(),
			# What a large slime bursts into. The server reads nothing here yet -
			# the smalls' kill ceiling arrives through their placed_count, below -
			# but the pairing is checked in _validate() and the suites read it.
			"split_into":        enemy.split_into.enemy_id if enemy.split_into != null else "",
			# WHAT IT DROPS BESIDES ITS BAG (0.74.0), each rolled on its own by
			# gamedata.roll_kill_rewards(). [] for an enemy with none, never
			# missing, so the server reads the list without asking first.
			"material_drops":    _material_drop_rows(enemy),
		})

	out.sort_custom(func(a, b): return a["enemy_id"] < b["enemy_id"])
	return out


func _material_drop_rows(enemy: EnemyData) -> Array:
	# Copied into plain rows with plain types: the chance snapped like the other
	# odds (a hand-typed 0.2 should not reach the server as 0.2000000003), the
	# quantities as whole numbers. A row missing a key is exported with the
	# missing value as "" or 0, which _validate_material_drops() then refuses -
	# a drop with no chance is a typo, not a drop that never happens.
	var rows: Array = []
	for entry in enemy.material_drops:
		rows.append({
			"item_id": String(entry.get("item_id", "")),
			"chance":  snappedf(float(entry.get("chance", 0.0)), 0.0001),
			"min":     int(entry.get("min", 0)),
			"max":     int(entry.get("max", 0)),
		})
	return rows


func _split_yield(scene_path: String) -> int:
	# How many smalls one placed large puts into the world: itself plus the one
	# twin it makes when a player comes near (only if duplicate_range is on),
	# each bursting into small_count. Read from an instance of the scene so a
	# variant's overrides count; freed without entering the tree.
	var packed: PackedScene = load(scene_path) as PackedScene
	if packed == null:
		return 0
	var node: Node = packed.instantiate()
	var smalls: int = int(node.get("small_count")) if "small_count" in node else 0
	var larges: int = 2 if ("duplicate_range" in node and float(node.get("duplicate_range")) > 0.0) else 1
	node.free()
	return larges * smalls


# =============================================================================
# THE BOOKS ON EVERY MONSTER (0.10.0)
# =============================================================================
# presence.py keeps its own count of every monster's health (E3_SCOPE.md, option
# C, step 1). To know a monster the area's leader says it spawned is one the map
# holds, it needs each area's monsters as authored: the string the game names
# each by (monstersync.gd _tag_origins(): the path from the scene's root), what
# it is, where it stands, how far it chases, whether it waits behind a gate -
# and how soon a dead one may come back (the area's respawner).

const AREA_REGISTRY := "res://src/systems/arearegistry.gd"
const RESPAWNER_SCRIPT := "res://src/world/enemyrespawner.gd"
# A pad that moves the player to another spot in the SAME area (teleporter.gd,
# its child "destinationpoint"). Where it lands is written as the area's
# "arrivals" (0.157.0): presence.py's HELD TO A WALK lets a step land there
# free, since a pad is a jump an honest game makes.
const TELEPORTER_SCRIPT := "res://src/world/teleporter.gd"
# A lever (lever.gd) by its path in the area's scene - the name a pull goes
# by on the wire (Presence.lever_name()) - and where it stands, written as the
# area's "levers" (0.158.0): presence.py takes a pull only from a player who
# stands near that lever.
const LEVER_SCRIPT := "res://src/world/lever.gd"
const ENEMY_SCENES := "res://scene/enemy/"
# THE WAYSTONES ARE PADS TOO (0.161.3). A waystone trip (waystones.gd) puts
# the player in front of a stone in the Big Field - from inside the Big
# Field too, a jump within the area like a pad's - and killwatch.py --moves
# found 20 of them written down as jumps. So each stone's landing is one of
# its area's "arrivals", read from waystones.gd's own STONES and ARRIVE: move
# a stone and the next export moves its landing.
const WAYSTONES_SCRIPT := "res://src/world/waystones.gd"


# =============================================================================
# THE ENDLESS'S SCHEDULE (0.93.4)
# =============================================================================
# The server pays an Endless elite's or boss's loot into the killer's chest
# (POST /api/minigames/kill), and holds the kills reported since the account's
# Go to what a run could have sent by then. This is that run, from
# endlessrun.gd's own schedule(): every stage's wave gap and size at the biggest
# party, the most elites alive, a boss every so many stages, and which monsters
# it sends - scene names turned into enemy ids here, as the placement count
# turns them. A scene that maps to no enemy fails the export: a monster the
# server does not know the run sends is a kill it would refuse.

const EndlessRunScript := preload("res://src/world/endless/endlessrun.gd")


func _export_endless() -> Dictionary:
	var made: Dictionary = EndlessRunScript.schedule()
	var ids: Dictionary = {"elites": [], "bosses": []}
	for pair in [["elite_scenes", "elites"], ["boss_scenes", "bosses"]]:
		for scene_name in made.get(pair[0], []):
			var path: String = "%s%s.tscn" % [ENEMY_SCENES, scene_name]
			var enemy_id: String = String(_scene_to_enemy.get(path, ""))
			if enemy_id == "":
				_fail("the Endless sends %s, which maps to no enemy_id - the server would refuse its kills." % path)
				continue
			if not (ids[pair[1]] as Array).has(enemy_id):
				(ids[pair[1]] as Array).append(enemy_id)
		(ids[pair[1]] as Array).sort()
	print("    endless: %d elites, %d bosses, %d stages written for the server's ceiling"
		% [(ids["elites"] as Array).size(), (ids["bosses"] as Array).size(), (made.get("stages", []) as Array).size()])
	return {
		"stage_seconds": int(made.get("stage_seconds", 60)),
		"boss_every": int(made.get("boss_every", 5)),
		"alive_most": int(made.get("alive_most", 0)),
		"stages": made.get("stages", []),
		"elites": ids["elites"],
		"bosses": ids["bosses"],
	}


# THE FORGE'S SCHEDULE (0.120.0): forgerun.gd's schedule(), its sprite scene
# turned into its enemy id, for the server's ceiling on the Forge's chest.
const ForgeRunScript := preload("res://src/world/forge/forgerun.gd")


func _export_forge() -> Dictionary:
	var made: Dictionary = ForgeRunScript.schedule()
	var sprites: Array = []
	for scene_name in made.get("sprite_scenes", []):
		var path: String = "%s%s.tscn" % [ENEMY_SCENES, scene_name]
		var enemy_id: String = String(_scene_to_enemy.get(path, ""))
		if enemy_id == "":
			_fail("the Forge sends %s, which maps to no enemy_id - the server would refuse its kills." % path)
			continue
		if not sprites.has(enemy_id):
			sprites.append(enemy_id)
	sprites.sort()
	print("    forge: %s, %d phases written for the server's ceiling" % [", ".join(PackedStringArray(sprites)),
		(made.get("phases", []) as Array).size()])
	return {
		"sprites": sprites,
		"phases": made.get("phases", []),
		"volcano": made.get("volcano", {}),
		"volcano_believed": int(made.get("volcano_believed", 0)),
		"alive_most": int(made.get("alive_most", 0)),
	}


func _export_areas() -> Dictionary:
	var out: Dictionary = {}
	var registry: GDScript = load(AREA_REGISTRY) as GDScript
	var area_map: Dictionary = registry.get_script_constant_map().get("AREAS", {}) if registry != null else {}
	for area_id in area_map.keys():
		var packed: PackedScene = load(String(area_map[area_id])) as PackedScene
		if packed == null:
			_fail("area '%s': cannot load %s" % [area_id, area_map[area_id]])
			continue
		var root: Node = packed.instantiate()
		var spawns: Array = []
		var respawn: Dictionary = {}
		_collect_spawns(root, root, spawns, respawn)
		spawns.sort_custom(func(a, b): return String(a["o"]) < String(b["o"]))
		var arrivals: Array = []
		_collect_arrivals(root, root, arrivals)
		arrivals.append_array(waystone_arrivals(String(area_id)))
		var levers: Dictionary = {}
		_collect_levers(root, root, levers)
		arrivals.sort()
		out[area_id] = {
			"scene": String(area_map[area_id]),
			# No respawner: nothing that dies there comes back while the area
			# is loaded (the town, the easter egg - they hold no monsters).
			"respawn_seconds": float(respawn.get("seconds", 0.0)),
			"respawn_jitter": float(respawn.get("jitter", 0.0)),
			"spawns": spawns,
			# Where an in-area teleport pad puts the player (0.157.0).
			"arrivals": arrivals,
			"levers": levers,
		}
		root.free()
	return out


func _collect_arrivals(root: Node, node: Node, arrivals: Array) -> void:
	for child in node.get_children():
		var script: Script = child.get_script() as Script
		if script != null and script.resource_path == TELEPORTER_SCRIPT and child.has_node("destinationpoint"):
			var at: Vector2 = _authored_position(root, child.get_node("destinationpoint"))
			arrivals.append([snappedf(at.x, 0.1), snappedf(at.y, 0.1)])
		if not child.scene_file_path.begins_with(ENEMY_SCENES):
			_collect_arrivals(root, child, arrivals)


static func waystone_arrivals(area_id: String) -> Array:
	"""Where each waystone puts a player, for the area the stones stand in
	(waystones.gd AREA), else none - as [x, y] like a pad's."""
	var script: GDScript = load(WAYSTONES_SCRIPT) as GDScript
	if script == null:
		return []
	var consts: Dictionary = script.get_script_constant_map()
	if String(consts.get("AREA", "")) != area_id:
		return []
	var arrive: Vector2 = consts.get("ARRIVE", Vector2.ZERO)
	var out: Array = []
	for stone in consts.get("STONES", []):
		var at: Vector2 = (stone as Dictionary).get("at", Vector2.ZERO) + arrive
		out.append([snappedf(at.x, 0.1), snappedf(at.y, 0.1)])
	return out


func _collect_levers(root: Node, node: Node, levers: Dictionary) -> void:
	for child in node.get_children():
		var script: Script = child.get_script() as Script
		if script != null and script.resource_path == LEVER_SCRIPT:
			var at: Vector2 = _authored_position(root, child)
			levers[String(root.get_path_to(child))] = [snappedf(at.x, 0.1), snappedf(at.y, 0.1)]
		if not child.scene_file_path.begins_with(ENEMY_SCENES):
			_collect_levers(root, child, levers)


func _collect_spawns(root: Node, node: Node, spawns: Array, respawn: Dictionary) -> void:
	for child in node.get_children():
		var script: Script = child.get_script() as Script
		if script != null and script.resource_path == RESPAWNER_SCRIPT:
			respawn["seconds"] = float(child.get("respawn_seconds"))
			respawn["jitter"] = float(child.get("respawn_jitter"))
		if child.scene_file_path.begins_with(ENEMY_SCENES):
			var at: Vector2 = _authored_position(root, child)
			spawns.append({
				"o": str(root.get_path_to(child)),
				"e": String(_scene_to_enemy.get(child.scene_file_path,
					_splitter_scene_to_enemy.get(child.scene_file_path, ""))),
				"x": snappedf(at.x, 0.1),
				"y": snappedf(at.y, 0.1),
				# Through BaseEnemy.authored_leash(), not child.get() (0.69.2):
				# the placement's own leash, or else its class's.
				"leash": BaseEnemy.authored_leash(child),
				"gated": bool(child.get("gated")) if "gated" in child else false,
			})
			# An enemy scene's own children are its parts, not more monsters.
			continue
		_collect_spawns(root, child, spawns, respawn)


static func _authored_position(root: Node, node: Node) -> Vector2:
	# Where the monster stands when the area loads, without putting the area in
	# a tree: every Node2D's transform from the scene's root down to it.
	var chain: Array = []
	var at: Node = node
	while at != null:
		chain.push_front(at)
		if at == root:
			break
		at = at.get_parent()
	var xform := Transform2D.IDENTITY
	for piece in chain:
		if piece is Node2D:
			xform = xform * (piece as Node2D).transform
	return xform.origin


# The four classes' scenes. Their numbers are @export vars, read off an
# instance like _split_yield() does, so a value tuned in the inspector is the
# value exported. presence.py turns them into the most one character can hit
# for and how often (gamedata.py, "COMBAT BOUNDS").
const CLASS_SCENES := {
	"warrior": "res://scene/characters/warrior.tscn",
	"mage": "res://scene/characters/mage.tscn",
	"healer": "res://scene/characters/healer.tscn",
	"tank": "res://scene/characters/tank.tscn",
}


func _export_combat(_items: Array) -> Dictionary:
	var classes: Dictionary = {}
	var sprint: float = 0.0
	for class_id in CLASS_SCENES.keys():
		var packed: PackedScene = load(String(CLASS_SCENES[class_id])) as PackedScene
		if packed == null:
			_fail("combat: cannot load %s" % CLASS_SCENES[class_id])
			continue
		var node: Node = packed.instantiate()
		var row: Dictionary = {}
		# How fast it walks, before agility and sprinting: the class script's
		# CLASS_SPEED (its _ready() sets speed from it, so an instance read
		# here would still say player.gd's default).
		var script: Script = node.get_script() as Script
		row["speed"] = int(script.get_script_constant_map().get("CLASS_SPEED", 0)) if script != null else 0
		if sprint <= 0.0:
			sprint = float(node.get("sprint_speed_multiplier"))
		match String(class_id):
			"warrior":
				row["base"] = int(node.get("base_melee_damage"))
				row["wave_ratio"] = float(node.get("wave_damage_ratio"))
				row["cooldown"] = float(node.get("attack_lock_duration"))
				# THE SWING IS THE ANIMATION, NOT attack_lock_duration: the lock
				# is released when the clip ends (player.gd connects
				# animation_finished), so the real swing is frames / fps /
				# attack_animation_speed - 0.4 s against the 1.0 the lock says.
				row["swing_seconds"] = _shortest_clip(node, "attack", float(node.get("attack_animation_speed")))
				# The Double Axe left spinning climbs to this many times a swing's
				# damage a second (spinningaxe.gd, SPIN UP, 0.11.9). Read off the
				# script by path, like CLASS_SPEED above.
				var axe_script: Script = load("res://src/projectiles/spinningaxe.gd") as Script
				row["axe_spin_max_rate"] = float(axe_script.get_script_constant_map().get("SPIN_MAX_RATE", 1.0)) \
					if axe_script != null else 1.0
				# And every cut leaves a wound that bites a share of a swing every
				# so often, one wound per enemy at a time (bleed.gd, 0.14.0).
				var bleed_script: Script = load("res://src/projectiles/bleed.gd") as Script
				var bleed_consts: Dictionary = bleed_script.get_script_constant_map() if bleed_script != null else {}
				row["axe_bleed_share"] = float(bleed_consts.get("BLEED_SHARE", 0.0))
				row["axe_bleed_every"] = float(bleed_consts.get("BLEED_EVERY", 1.0))
				# Every finisher_every-th swing's wave hits finisher_mult as hard
				# (warrior.gd, THE FINISHER, 0.38.0).
				var warrior_consts: Dictionary = script.get_script_constant_map() if script != null else {}
				row["finisher_every"] = int(warrior_consts.get("FINISHER_EVERY", 0))
				row["finisher_mult"] = float(warrior_consts.get("FINISHER_MULT", 1.0))
				# And the crypt's orbs (bladeorb.gd, 0.39.0): every sword swing
				# flings sword_fan_orbs, each for sword_fan_share of a swing; a
				# finisher's wave flies with finisher_fan_orbs beside it and
				# bursts into finisher_burst_orbs (slashwave.gd, THE BURST), each
				# for finisher_orb_share of the wave.
				var wave_script: Script = load("res://src/projectiles/slashwave.gd") as Script
				var wave_consts: Dictionary = wave_script.get_script_constant_map() if wave_script != null else {}
				row["sword_fan_orbs"] = int(warrior_consts.get("SWORD_FAN_ORBS", 0))
				row["sword_fan_share"] = float(warrior_consts.get("SWORD_FAN_SHARE", 0.0))
				row["finisher_fan_orbs"] = int(warrior_consts.get("FINISHER_FAN_ORBS", 0))
				row["finisher_burst_orbs"] = int(wave_consts.get("BURST_ORBS", 0))
				row["finisher_orb_share"] = float(warrior_consts.get("FINISHER_ORB_SHARE", 0.0))
			"mage":
				row["base"] = int(node.get("damage_per_magic"))
				row["cooldown"] = float(node.get("spell_cooldown"))
				# THE CRITICAL SPIKE (mage.gd, 0.71.0): one cast in crit_chance
				# hits crit_mult times as hard. Its three spikes are one hit a
				# monster a cast, so they add nothing here.
				var mage_consts: Dictionary = script.get_script_constant_map() if script != null else {}
				row["crit_chance"] = float(mage_consts.get("CRIT_CHANCE", 0.0))
				row["crit_mult"] = float(mage_consts.get("CRIT_MULT", 1.0))
				# THE ICE SHARDS (frostring.gd, 0.71.1): shard_hits_each of them
				# a monster a cast after the spike, each shard_share of it.
				var shard_consts: Dictionary = (load("res://src/projectiles/frostring.gd") as Script).get_script_constant_map()
				row["shard_hits_each"] = int(shard_consts.get("SHARD_HITS_EACH", 0))
				row["shard_share"] = float(shard_consts.get("SHARD_SHARE", 0.0))
				# The Meteorite's crater burns a share of the hit every so often,
				# one fire per enemy at a time (burningcrater.gd, 0.12.0).
				var crater_script: Script = load("res://src/projectiles/burningcrater.gd") as Script
				var crater_consts: Dictionary = crater_script.get_script_constant_map() if crater_script != null else {}
				row["meteor_burn_share"] = float(crater_consts.get("BURN_SHARE", 0.0))
				row["meteor_burn_every"] = float(crater_consts.get("BURN_EVERY", 1.0))
				# THE MAGE'S KIT (mage.gd, 0.181.0): circle lasers, laser_rings
				# rings a cast after a charge of charge_full; the chain on
				# right-click every chain_cooldown, chain_first of a cast on the
				# first; with the Meteorite the rain's rain_first and the giant
				# meteor's giant_mult, and the lightning meteor's charged ground,
				# zap_share of a hit every zap_every (chargedground.gd).
				var lasers_consts: Dictionary = (load("res://src/projectiles/circlelasers.gd") as Script).get_script_constant_map()
				var ground_consts: Dictionary = (load("res://src/projectiles/chargedground.gd") as Script).get_script_constant_map()
				row["laser_rings"] = int(lasers_consts.get("RINGS", 0))
				row["charge_full"] = float(mage_consts.get("CHARGE_FULL", 0.0))
				row["chain_cooldown"] = float(mage_consts.get("CHAIN_COOLDOWN", 0.0))
				row["chain_first"] = float(mage_consts.get("CHAIN_FIRST", 0.0))
				row["rain_first"] = float(mage_consts.get("RAIN_FIRST", 0.0))
				row["giant_mult"] = float(mage_consts.get("GIANT_MULT", 0.0))
				row["zap_share"] = float(ground_consts.get("ZAP_SHARE", 0.0))
				row["zap_every"] = float(ground_consts.get("ZAP_EVERY", 1.0))
			"healer":
				row["base"] = int(node.get("damage_per_magic"))
				row["cooldown"] = float(node.get("shot_cooldown"))
				# Every fan_every-th shot throws fan_orbs more beside it, each
				# for fan_share of the shot (healer.gd, THE FAN, 0.36.0).
				var healer_consts: Dictionary = script.get_script_constant_map() if script != null else {}
				row["fan_every"] = int(healer_consts.get("FAN_EVERY", 0))
				row["fan_orbs"] = int(healer_consts.get("FAN_ORBS", 0))
				row["fan_share"] = float(healer_consts.get("FAN_SHARE", 0.0))
				# And a main orb in five hits double (healer.gd, THE DOUBLE, 0.37.0).
				row["double_chance"] = float(healer_consts.get("DOUBLE_HIT_CHANCE", 0.0))
				row["double_hit"] = float(healer_consts.get("DOUBLE_HIT", 1))
				# And THE AURA (healer.gd, healaura.gd, 0.40.0): every aura_cooldown
				# at most, aura_ticks ticks, each burning every monster in it for
				# aura_damage_share of an orb, and healing whoever stands in it -
				# all the ticks together aura_heal_share of their maximum - inside
				# aura_radius of its middle, and the blobs it sends the same to
				# players outside it within aura_reach. The books take the burn;
				# the presence server writes the heals down for the healing check.
				var aura_script: Script = load("res://src/projectiles/healaura.gd") as Script
				var aura_consts: Dictionary = aura_script.get_script_constant_map() if aura_script != null else {}
				row["aura_cooldown"] = float(healer_consts.get("AURA_COOLDOWN", 0.0))
				row["aura_damage_share"] = float(healer_consts.get("AURA_DAMAGE_SHARE", 0.0))
				row["aura_ticks"] = (aura_consts.get("TICK_FRAMES", []) as Array).size()
				row["aura_heal_share"] = float(aura_consts.get("HEAL_SHARE", 0.0))
				var radii: Vector2 = aura_consts.get("RADII", Vector2.ZERO)
				row["aura_radius"] = maxf(radii.x, radii.y) + float(aura_consts.get("REACH_PAD", 0.0))
				row["aura_range"] = float(healer_consts.get("AURA_RANGE", 0.0))
				row["aura_reach"] = float(aura_consts.get("SEEK_RANGE", 0.0))
			"tank":
				row["base"] = int(node.get("aura_damage"))
				row["cooldown"] = float(node.get("aura_tick"))
				row["dynamite_cooldown"] = float(node.get("dynamite_cooldown"))
				# What a stick is worth in ring ticks (tank.gd, DYNAMITE SETTINGS,
				# 0.14.0), and the roll every throw makes (THE ROLL, 0.18.0): a
				# bundle of so many sticks at one chance, a barrage of so many at
				# another. The books allow a throw the most of them.
				row["dynamite_stick_ticks"] = float(node.get("dynamite_stick_ticks"))
				var tank_consts: Dictionary = script.get_script_constant_map() if script != null else {}
				row["dynamite_bundle_chance"] = float(tank_consts.get("DYNAMITE_BUNDLE_CHANCE", 0.0))
				row["dynamite_bundle_sticks"] = int(tank_consts.get("DYNAMITE_BUNDLE_STICKS", 1))
				row["dynamite_barrage_chance"] = float(tank_consts.get("DYNAMITE_BARRAGE_CHANCE", 0.0))
				row["dynamite_barrage_sticks"] = int(tank_consts.get("DYNAMITE_BARRAGE_STICKS", 1))
				# A stick set off by another's blast hits this much harder
				# (dynamite.gd, CHAIN REACTION, 0.12.0).
				var stick_script: Script = load("res://src/projectiles/dynamite.gd") as Script
				row["dynamite_chain_bonus"] = float(stick_script.get_script_constant_map().get("CHAIN_BONUS", 0.0)) \
					if stick_script != null else 0.0
				# Each blast's smoulder bites a share of the stick's hit every so
				# often, one smoulder per enemy at a time (0.13.0).
				var stick_consts: Dictionary = stick_script.get_script_constant_map() if stick_script != null else {}
				row["dynamite_field_share"] = float(stick_consts.get("FIELD_SHARE", 0.0))
				row["dynamite_field_every"] = float(stick_consts.get("FIELD_EVERY", 1.0))
				# THE FIRE DOME (0.182.0, firedome.gd): right-click, any weapon,
				# once a dome_cooldown. Its edge bites a ring tick every
				# dome_edge_every for dome_seconds, up to dome_edge_most times
				# as hard; its burst is dome_burst_ticks ring ticks up to
				# dome_burst_most times; with Dynamite the Inferno lasts
				# dome_inferno_size times as long and adds what it took, up to
				# dome_absorb_most of the burst again, and the 10% throws
				# dome_sticks sticks round it.
				var dome_script: Script = load("res://src/projectiles/firedome.gd") as Script
				var dome_consts: Dictionary = dome_script.get_script_constant_map() if dome_script != null else {}
				row["dome_cooldown"] = float(tank_consts.get("DOME_COOLDOWN", 0.0))
				row["dome_sticks"] = int(tank_consts.get("DOME_STICKS", 0))
				row["dome_seconds"] = float(dome_consts.get("SECONDS", 0.0))
				row["dome_edge_every"] = float(dome_consts.get("EDGE_EVERY", 1.0))
				row["dome_edge_most"] = float(dome_consts.get("EDGE_MOST", 1.0))
				row["dome_burst_ticks"] = float(dome_consts.get("BURST_TICKS", 0.0))
				row["dome_burst_most"] = float(dome_consts.get("BURST_MOST", 1.0))
				row["dome_absorb_most"] = float(dome_consts.get("ABSORB_MOST", 0.0))
				row["dome_inferno_size"] = float(dome_consts.get("INFERNO_SIZE", 1.0))
		classes[class_id] = row
		node.free()

	var pets: Dictionary = {}
	# The weapons that bring their own attack (ItemData.weapon_attack): the
	# meteor casts twice one time in ten, the dynamite throws sticks with the
	# ring lit, the axe spins. By name, like every enum that crosses.
	var weapon_attacks: Dictionary = {}
	for path in _find_files(ITEMS_PATH, ".tres"):
		var res: Resource = ResourceLoader.load(path)
		if res == null or not (res is ItemData):
			continue
		var item: ItemData = res
		if int(item.weapon_attack) != ItemData.WeaponAttack.NONE:
			weapon_attacks[item.item_id] = String(ItemData.WeaponAttack.keys()[int(item.weapon_attack)])
		if item.pet_scene == null:
			continue
		var pet: Node = item.pet_scene.instantiate()
		pets[item.item_id] = {
			"damage": int(pet.get("projectile_damage")) if "projectile_damage" in pet else 0,
			"cooldown": float(pet.get("attack_cooldown")) if "attack_cooldown" in pet else 2.0,
		}
		pet.free()

	return {
		"classes": classes,
		"pets": pets,
		"weapon_attacks": weapon_attacks,
		"sprint": sprint,                # player.gd sprint_speed_multiplier
		# Code, not data - each named where it is written, and held to these
		# by _test_combat_bounds_match_the_game in the suite.
		"skill_step": 0.01,            # playerstats.gd: +1% a level of attack and of magic
		"agility_step": 0.01,          # playerstats.gd hasten(): +1% speed a level of agility
		"agility_cap": 2.0,            # ...never more than twice as fast
		"pet_share": 0.5,              # pet.gd: a pet hits for half the character's multiplier
		"pet_speed_share": 0.5,        # pet.gd _attack_speed_factor(): half the agility bonus
		"double_chance": 0.10,         # player.gd WEAPON_DOUBLE_CHANCE: a second meteor
		"puddle_damage": 5,            # petbossprojectile.gd: the boss pet's poison puddle tick
		"physics_ticks": 80,           # project.godot: a healer cannot fire between ticks
		"agility_speed": PlayerStats.AGILITY_SPEED_PER_LEVEL,  # player.gd and tank.gd: speed + (agility - 1) * it
	}


static func _shortest_clip(node: Node, prefix: String, speed: float) -> float:
	var sprite: Node = node.get_node_or_null("animatedsprite2d")
	if sprite == null or speed <= 0.0:
		return 0.0
	var frames: SpriteFrames = sprite.get("sprite_frames") as SpriteFrames
	if frames == null:
		return 0.0
	var best: float = 0.0
	for anim in frames.get_animation_names():
		if not String(anim).begins_with(prefix):
			continue
		var fps: float = frames.get_animation_speed(anim)
		if fps <= 0.0:
			continue
		var units: float = 0.0
		for i in frames.get_frame_count(anim):
			units += frames.get_frame_duration(anim, i)
		var seconds: float = units / fps / speed
		if best == 0.0 or seconds < best:
			best = seconds
	return snappedf(best, 0.0001)


func _rounded_odds(odds: PackedFloat32Array) -> Array:
	var out: Array = []
	for p in odds:
		out.append(snappedf(p, 0.0001))
	return out


func _export_shops(items: Array) -> Array:
	# Reads data/shops/*.tres. Structurally the same as _export_items() above.
	#
	# WHY SHOPS ARE EXPORTED AT ALL. The buy happens on the server, so the
	# server has to know what each vendor stocks — otherwise the client would
	# send "I bought this" and be believed, which is the one thing
	# ShopData.gd's header exists to prevent. The catalogue is authored in
	# Godot because that is where the items are; it crosses to Python the same
	# way everything else does.
	#
	# NOT FATAL WHEN EMPTY, unlike items and enemies. A project with no shops
	# yet is a valid project, and refusing to write the whole catalogue over a
	# missing vendor would be a worse failure than the one it prevents.
	var out: Array = []
	var seen: Dictionary = {}

	# Built once rather than per stock row: every id is checked against it, and
	# a linear scan of the catalogue per row would be quadratic on a big shop.
	var known: Dictionary = {}
	for row in items:
		known[String(row.get("item_id", ""))] = true

	for path in _find_files(SHOPS_PATH, ".tres"):
		var res: Resource = ResourceLoader.load(path)
		if res == null or not (res is ShopData):
			continue

		var shop: ShopData = res

		if shop.shop_id == "":
			_warn("%s has an empty shop_id — skipped." % path)
			continue

		if seen.has(shop.shop_id):
			_fail("duplicate shop_id '%s' in %s and %s" % [shop.shop_id, seen[shop.shop_id], path])
			continue
		seen[shop.shop_id] = path

		# A stock id naming no item is a row the player can click and not
		# receive. Hard error for the same reason a bad gold_small_id is: the
		# failure is silent and only shows up as a vendor that takes money and
		# hands over nothing.
		var stock: Array = []
		for entry in shop.stock:
			var item_id: String = String(entry)
			if item_id == "":
				continue
			if not known.has(item_id):
				_fail("shop '%s' stocks '%s', which names no item." % [shop.shop_id, item_id])
				continue
			if stock.has(item_id):
				_warn("shop '%s' lists '%s' twice — kept once." % [shop.shop_id, item_id])
				continue
			stock.append(item_id)

		# WHAT IT GIVES AWAY (0.69.0), held to the stock's rules and one more:
		# an id both free and for sale has two prices, and the till would have
		# to guess which one the owner meant.
		var free: Array = []
		for entry in shop.free:
			var item_id: String = String(entry)
			if item_id == "":
				continue
			if not known.has(item_id):
				_fail("shop '%s' gives away '%s', which names no item." % [shop.shop_id, item_id])
				continue
			if stock.has(item_id):
				_fail("shop '%s' both sells and gives away '%s' — pick one." % [shop.shop_id, item_id])
				continue
			if free.has(item_id):
				_warn("shop '%s' gives away '%s' twice — kept once." % [shop.shop_id, item_id])
				continue
			free.append(item_id)

		if stock.is_empty() and free.is_empty():
			_warn("shop '%s' stocks nothing — it will open empty." % shop.shop_id)

		out.append({
			"shop_id":          shop.shop_id,
			"display_name":     shop.display_name,
			"stock":            stock,
			"free":             free,
			"price_multiplier": float(shop.price_multiplier),
			"sell_multiplier":  float(shop.sell_multiplier),
			"restock_seconds":  float(shop.restock_seconds),
		})

	return out


func _export_classes() -> Array:
	# Same shape as _export_items(). A class's curve is the last thing the client
	# gets to assert about a character: the server knows your level and your
	# class, and until this existed it still could not work out your maximum
	# health, because hp_base and hp_per_lvl were literals inside
	# warrior.gd's _set_stat_curve().
	var out: Array = []
	var seen: Dictionary = {}

	for path in _find_files(CLASSES_PATH, ".tres"):
		var res: Resource = ResourceLoader.load(path)
		if res == null or not (res is ClassData):
			continue

		var cls: ClassData = res
		if cls.class_id == "":
			_warn("%s has an empty class_id — skipped." % path)
			continue
		if seen.has(cls.class_id):
			_fail("duplicate class_id '%s' in %s and %s" % [cls.class_id, seen[cls.class_id], path])
			continue
		seen[cls.class_id] = path

		out.append({
			"class_id":     cls.class_id,
			"display_name": cls.display_name,
			"hp_base":      cls.hp_base,
			"hp_per_lvl":   cls.hp_per_lvl,
			"mana_base":    cls.mana_base,
			"mana_per_lvl": cls.mana_per_lvl,
			"stam_base":    cls.stam_base,
			"stam_per_lvl": cls.stam_per_lvl,
		})

	out.sort_custom(func(a, b): return a["class_id"] < b["class_id"])
	return out


func _resolve_pet_odds(override: int, max_loot_tier: int, constants: Dictionary) -> int:
	# MIRRORS BaseEnemy.get_pet_odds(). If you change the rule there, change it
	# here — this is the one piece of logic in this file that is restated rather
	# than read: the rows come from the .tres files, with no enemy to ask.
	#
	# The tier TABLE is still the real one, read out of BaseEnemy's constants a
	# few lines up, so only the two-line branch is duplicated and the numbers
	# themselves cannot drift.
	if override > 0:
		return override

	var table: Dictionary = constants.get("pet_odds_by_tier", {})
	var fallback: int = int(constants.get("pet_odds_fallback", 1296))
	return int(table.get(max_loot_tier, fallback))


# =============================================================================
# CONSTANTS
# =============================================================================

func _export_constants() -> Dictionary:
	# Read off the classes that DEFINE these so they can never disagree with
	# them. Hard-coding 100 here and changing LARGE_GOLD_THRESHOLD there is the
	# same drift this whole file exists to prevent.
	var enemy_consts: Dictionary = (load("res://src/enemies/baseenemy.gd") as GDScript).get_script_constant_map()
	var game_consts: Dictionary = (load("res://src/systems/gameconstants.gd") as GDScript).get_script_constant_map()
	var char_consts: Dictionary = (load("res://src/systems/characterdata.gd") as GDScript).get_script_constant_map()

	# playerstats.gd, for the regen rates. Read from the script that DEFINES
	# them rather than from the player scene, because they are constants there
	# now precisely so this line can exist - see the note above
	# PlayerStats.REGEN_PERCENT_PER_SECOND.
	var stat_consts: Dictionary = (load("res://src/characters/playerstats.gd") as GDScript).get_script_constant_map()

	return {
		"large_gold_threshold": int(enemy_consts.get("LARGE_GOLD_THRESHOLD", 100)),
		"gold_small_id":        String(enemy_consts.get("GOLD_SMALL_ID", "smallamountofgold")),
		"gold_large_id":        String(enemy_consts.get("GOLD_LARGE_ID", "largeamountofgold")),
		# THE COIN LADDER, so the server makes change out of the same list the
		# game does. Exported as ids only - each coin's value travels with the
		# item record, where it belongs.
		"gold_denomination_ids": enemy_consts.get("GOLD_DENOMINATION_IDS", []),
		# THE JACKPOT DICE. Exported so the server rolls the same odds the
		# game declares - two tables that disagree is a payout nobody can
		# reason about.
		"gold_jackpot_dice":  int(enemy_consts.get("GOLD_JACKPOT_DICE", 0)),
		"gold_jackpot_min_tier": int(enemy_consts.get("GOLD_JACKPOT_MIN_TIER", 0)),
		"gold_jackpot_faces": int(enemy_consts.get("GOLD_JACKPOT_FACES", 6)),
		"gold_jackpot_multipliers": enemy_consts.get("GOLD_JACKPOT_MULTIPLIERS", []),

		# THE GOLD CURVE. Read off baseenemy.gd for the same reason the three
		# lines above are: the server rolls the gold, the constant lives with the
		# enemy, and a second copy of 2.6 in Python is a number that drifts.
		"gold_tier_ratio":      float(enemy_consts.get("GOLD_TIER_RATIO", 2.6)),
		"gold_base_unit":       float(enemy_consts.get("GOLD_BASE_UNIT", 1.0)),
		"gold_spread":          int(enemy_consts.get("GOLD_SPREAD", 25)),
		"pet_odds_fallback":    int(enemy_consts.get("PET_ODDS_FALLBACK", 1296)),
		"pet_odds_by_tier":     enemy_consts.get("PET_ODDS_BY_TIER", {}),

		# THE XP CURVE, and the most important two numbers in this file.
		#
		# gameconstants.gd exists because this formula previously lived in two
		# places, they drifted, and the sanitizer started overwriting honest
		# saves with garbage — 1,636 XP became 52 million at level 20. The
		# server is about to become a THIRD place that needs this curve, so it
		# reads the same two numbers rather than restating the formula in
		# Python with a comment hoping someone keeps them in step.
		"xp_base":              float(game_consts.get("XP_BASE", 100.0)),
		"xp_growth":            float(game_consts.get("XP_GROWTH", 1.15)),
		"dupe_pet_lusions":     int(game_consts.get("DUPE_PET_LUSIONS", 20)),
		"revive_cost":          int(game_consts.get("REVIVE_COST", 20)),
		# WHAT ONE LUSION IS WORTH IN GOLD. Only needed where two currencies
		# are added into one number - the score - and stated once so the day
		# it is tuned it moves everywhere at once.
		"lusion_gold_value":    int(game_consts.get("LUSION_GOLD_VALUE", 1000)),
		# THE MYTHIC TIER. Each enemy's odds travel on its own row as
		# mythic_odds. This says which tier those odds pay out from.
		"mythic_tier":          int(game_consts.get("MYTHIC_TIER", 6)),
		# QUALITY ROLLS. The server rolls a dropped piece's stats and reads a
		# rolled id back; the range, the Perfect and the letter for each stat
		# are the game's, like every other balance number here.
		"quality_low":          int(game_consts.get("QUALITY_LOW", 85)),
		"quality_high":         int(game_consts.get("QUALITY_HIGH", 115)),
		"quality_perfect":      int(game_consts.get("QUALITY_PERFECT", 120)),
		"quality_perfect_odds": int(game_consts.get("QUALITY_PERFECT_ODDS", 100)),
		"quality_fields":       game_consts.get("QUALITY_FIELDS", []),
		# ELEMENT RESISTANCE (0.11.0): armour rolls one of these elements and a
		# percent from its tier's row, as the last part of a rolled id.
		"resist_letter":        String(game_consts.get("RESIST_LETTER", "")),
		"resist_elements":      game_consts.get("RESIST_ELEMENTS", []),
		"resist_ranges":        game_consts.get("RESIST_RANGES", []),
		"resist_cap":           int(game_consts.get("RESIST_CAP", 0)),

		# The gold alternative to that lusion price. A share rather than a
		# figure, so the server computes it against a balance it owns rather
		# than being told what the revive should cost.
		"revive_gold_rate":     float(game_consts.get("REVIVE_GOLD_RATE", 0.80)),
		"revive_gold_minimum":  int(game_consts.get("REVIVE_GOLD_MINIMUM", 100)),

		# HOW FAST A CHARACTER RECOVERS ON ITS OWN, which the server needs in
		# order to tell an honest rise in health from an invented one. Without
		# these it was measuring against two numbers retyped into app.py, and
		# a copied constant in this project has form: the XP formula lived in
		# two places, drifted, and the sanitiser began rewriting honest saves.
		#
		# The idle threshold goes across even though the server cannot act on
		# it - it has no idea whether you stood still, so it allows regen for
		# the whole window. It is here for the day presence exists, and so the
		# number is not discovered twice.
		"regen_percent_per_second": float(stat_consts.get("REGEN_PERCENT_PER_SECOND", 0.0167)),
		"regen_minimum_per_second": float(stat_consts.get("REGEN_MINIMUM_PER_SECOND", 1.0)),
		"regen_idle_threshold":     float(stat_consts.get("REGEN_IDLE_THRESHOLD", 1.0)),

		# WHAT ARMOUR TAKES OFF, as the armour value at which incoming damage
		# is halved. Nothing on the server reads it: damage to the PLAYER is
		# applied client-side, which is the one direction the server has never
		# needed to police, because a client that lies about how much it was
		# hurt is only cheating itself out of a death.
		#
		# Exported anyway, for the same reason regen_idle_threshold is. The day
		# a second player can see your health bar, this is the number that says
		# whether what they are seeing is possible, and it should not have to
		# be discovered twice.
		"armour_half_point":    float(stat_consts.get("ARMOUR_HALF_POINT", 200.0)),
		"cook_burn_max":        float(game_consts.get("COOK_BURN_MAX", 0.40)),
		"fishing_tier_per_level": int(game_consts.get("FISHING_TIER_PER_LEVEL", 20)),
		"skill_xp_base":        int(game_consts.get("SKILL_XP_BASE", 100)),
		"skill_xp_growth":      game_consts.get("SKILL_XP_GROWTH", {}),

		# THE KINGDOM TAX. The server is the only thing that may charge it -
		# a client that computed its own tax would be a client that charged
		# itself nothing - but the RATE is a balance decision and belongs with
		# the rest of them, here, where somebody tuning the economy will look.
		# The trade panel shows the player the same number the server takes.
		"kingdom_tax_rate":     float(game_consts.get("KINGDOM_TAX_RATE", 0.05)),
		"kingdom_tax_minimum":  int(game_consts.get("KINGDOM_TAX_MINIMUM", 1)),

		# The bank's size. Exported because the server has to agree with it:
		# it stores the bank as a positional array and rejects one that is
		# longer than capacity, so a mismatch here is a refused save rather
		# than a cosmetic difference.
		"bank_capacity":        int(char_consts.get("BANK_MAX_SLOTS", 50)),

		# THE SMITH, THE CROWN'S CERTIFICATES AND THE PATRONS (0.74.0). The
		# server burns the gold and takes the materials, so it reads every
		# number here rather than restating one. The shapes are the contract
		# the API was written against: temper_costs and certifications as
		# lists of rows with their materials as {item_id, quantity}, and the
		# titles lowest first. _validate_smith() refuses a row naming an item
		# that does not exist - a certificate nobody could ever pay for.
		#
		# DUPLICATED, because a const Array out of a script is read-only and
		# this dictionary is the payload's own.
		"temper_step":          int(game_consts.get("TEMPER_STEP", 0)),
		"temper_cap":           int(game_consts.get("TEMPER_CAP", 0)),
		"temper_gold_rate":     float(game_consts.get("TEMPER_GOLD_RATE", 0.0)),
		"temper_costs":         (game_consts.get("TEMPER_COSTS", []) as Array).duplicate(true),
		"certifications":       (game_consts.get("CERTIFICATIONS", []) as Array).duplicate(true),
		"patron_titles":        (game_consts.get("PATRON_TITLES", []) as Array).duplicate(true),
		"donation_minimum":     int(game_consts.get("DONATION_MINIMUM", 0)),
		# What the server calls each ItemData.BuffKind, in the enum's order.
		"buff_kinds":           (game_consts.get("BUFF_KINDS", []) as Array).duplicate(true),
	}


# =============================================================================
# HELPERS
# =============================================================================

func _game_constant(key: String, fallback: Variant) -> Variant:
	# One constant of gameconstants.gd, read off the script rather than the
	# autoload - see _export_constants() for why.
	var consts: Dictionary = (load("res://src/systems/gameconstants.gd") as GDScript).get_script_constant_map()
	return consts.get(key, fallback)


func _find_files(root: String, extension: String) -> Array:
	# Recursive directory walk. Exported .pck builds do not ship .tres source
	# files, so this only ever works on the project itself.
	var found: Array = []
	var dir := DirAccess.open(root)
	if dir == null:
		_fail("cannot open %s" % root)
		return found

	dir.list_dir_begin()
	var entry: String = dir.get_next()
	while entry != "":
		if entry.begins_with("."):
			entry = dir.get_next()
			continue

		var full: String = root.path_join(entry)
		if dir.current_is_dir():
			found.append_array(_find_files(full, extension))
		elif entry.ends_with(extension):
			found.append(full)

		entry = dir.get_next()
	dir.list_dir_end()

	return found
