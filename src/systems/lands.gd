# lands.gd - THE STIRRING LANDS (0.46.0), the Lands autoload.
#
# The owner: "lets build it in my game if you think it will elavate it" - a
# world that changes on its own. Every few hours one of the seven lands (an
# element, Element.Type DARK to WATER) stirs. The SERVER picks it, and pays
# what it pays itself - more loot, more XP - at the kill (app.py, THE STIRRING
# LANDS). This file holds what the server says, from the broadcast poll every
# game already runs (characterhud.gd, _read_world()), and answers the two
# questions the game applies itself, both in Player.damage_taken():
#
#   hit_scale(element)     how much harder a hit of this element lands
#   resist_scale(element)  how much more resistance to it counts
#
# and, since the owner's "i did not notice dps change on enemies or anything",
# two more for the monsters themselves, in BaseEnemy - with the glow under
# their feet (stirglow.gd) that says which ones they are:
#
#   raised_max_hp(max, element)  the health a monster of this land has
#   speed_scale(element)         how much faster it moves
#
# All are 1.0 (or the health as it was) for any element that is not stirring -
# and for everything when
# nothing is, which is also what this says when the server cannot be heard:
# a stir whose end has passed by STALE_SECONDS is over, whatever was last
# heard. A world that cannot be reached never makes the game harder.
#
# Players' own damage never changes: "elements defend; they do not change what
# anybody hits for" (GameConstants, ELEMENT RESISTANCE).
extends Node


signal changed()

# Past the end of a stir by this much with no word from the server, it is over.
const STALE_SECONDS := 60

# What the server last said. element 0: nothing stirs.
var tick: int = 0
var element: int = 0
var started_at: int = 0
var ends_at: int = 0
# How much harder its monsters hit (0.25 is 25%), how much resistance to it
# counts (1.5 is half again), and - for the words only - the loot and XP the
# server pays (1.5 is half again as often; 0.25 is 25% more).
var hit: float = 0.0
# How much more health its monsters have (0.5 is 50%), and how much faster
# they move (0.15 is 15%).
var health: float = 0.0
var speed: float = 0.0
var resist: float = 1.0
var bags: float = 1.0
var xp: float = 0.0
# THE SWELL (0.97.1): how many of each of its monsters the Big Field holds
# while it stirs (1: none added), up to 4 - swell.gd builds the rest.
var swell: int = 1
# THE DIFFICULTY DIALS (0.192.0; the owner: "i should be able to increase
# difficulty freely ... i could place 1 and get the same result by upping to
# desired difficulty"): the owner's dials for each area, whatever stirs -
# {area id: [more, tougher percent, since]}. "more": how many of each placed
# monster stand at its place (swell.gd builds them, real and shared);
# "tougher": how much more health and harder hits every monster there has.
# A dial is acted on DIAL_SETTLE_SECONDS after it changed ("since", on the
# server's clock): the server's books hear it first, so nothing built or
# raised for it is a monster they cannot account for.
#
# THE COUNTDOWN (0.194.0; the owner: "need a countdown global for enemy
# change in difficulty"): a minute now, and the server says when it lands
# ("lands") and what stands until then ("from"): the monsters stay as they
# were for that minute (before, an area went plain while it waited), every
# player online sees it count down at the top of the screen wherever they
# are (characterhud.gd, countdowns()), and a banner when it lands. The HUD's
# clock asks check_dials() every second, so it lands on the second, not at
# the next poll. 60 here only for a server that does not say "lands".
const DIAL_SETTLE_SECONDS := 60
const MORE_MOST := 16
const TOUGHER_MOST := 300
# {area id: [more, tougher, since, lands, from more, from tougher]}.
var dials: Dictionary = {}
# What the monsters acted on at the last look (acting_dials()).
var _acting_was: Dictionary = {}
# The server's clock minus this one's, so a countdown is the server's.
var _clock_offset: int = 0


func apply(data: Variant) -> bool:
	"""What the poll's "world" says. True if a different stir began - a new
	land, or the same one again as a new tick - so the HUD can announce it."""
	var before := [tick, element]
	var was := [tick, element, ends_at, hit, health, speed, resist, bags, xp, swell, dials]
	var said: Dictionary = data if data is Dictionary else {}
	# The dials and the server's clock come whatever stirs (0.192.0).
	dials = _read_dials(said.get("dials"))
	if _number(said.get("now")):
		_clock_offset = int(said.get("now")) - int(Time.get_unix_time_from_system())
	var land: int = int(said.get("element", 0)) if _number(said.get("element")) else 0
	if land < Element.Type.DARK or land > Element.Type.WATER:
		_clear()
	else:
		element = land
		tick = maxi(0, int(said.get("tick", 0))) if _number(said.get("tick")) else 0
		started_at = int(said.get("started_at", 0)) if _number(said.get("started_at")) else 0
		ends_at = int(said.get("ends_at", 0)) if _number(said.get("ends_at")) else 0
		hit = clampf(float(said.get("hit", 0.0)), 0.0, 1.0) if _number(said.get("hit")) else 0.0
		health = clampf(float(said.get("health", 0.0)), 0.0, 2.0) if _number(said.get("health")) else 0.0
		speed = clampf(float(said.get("speed", 0.0)), 0.0, 0.5) if _number(said.get("speed")) else 0.0
		resist = clampf(float(said.get("resist", 1.0)), 1.0, 2.0) if _number(said.get("resist")) else 1.0
		bags = clampf(float(said.get("bags", 1.0)), 1.0, 3.0) if _number(said.get("bags")) else 1.0
		xp = clampf(float(said.get("xp", 0.0)), 0.0, 1.0) if _number(said.get("xp")) else 0.0
		swell = clampi(int(said.get("swell", 1)), 1, 4) if _number(said.get("swell")) else 1
	# A DIAL SETTLING IS A CHANGE TOO: the poll that finds one has waited its
	# DIAL_SETTLE_SECONDS says so - or, sooner, check_dials() on the HUD's
	# clock - and the monsters act on it then.
	var acting: Dictionary = acting_dials()
	var acted: Dictionary = _acting_was
	_acting_was = acting
	if [tick, element, ends_at, hit, health, speed, resist, bags, xp, swell, dials, acting] != was + [acted]:
		changed.emit()
	return element != 0 and [tick, element] != before


func clear() -> void:
	"""Nothing stirs, and no dial is set - logging out, or the suite."""
	var had: bool = element != 0 or not dials.is_empty()
	_clear()
	dials = {}
	_acting_was = {}
	if had:
		changed.emit()


func _clear() -> void:
	tick = 0
	element = 0
	started_at = 0
	ends_at = 0
	hit = 0.0
	health = 0.0
	speed = 0.0
	resist = 1.0
	bags = 1.0
	xp = 0.0
	swell = 1


static func _number(value: Variant) -> bool:
	return value is int or value is float


func check_dials() -> void:
	"""The HUD's clock, every second (0.194.0): a countdown that has run out
	is acted on now - Lands.changed, as a poll that found it would."""
	var acting: Dictionary = acting_dials()
	if acting != _acting_was:
		_acting_was = acting
		changed.emit()


static func _read_dials(value: Variant) -> Dictionary:
	"""{area id: [more, tougher, since, lands, from more, from tougher]} from
	the poll's "dials", each held to what it may be; {} for none or anything
	unreadable. No "lands" (a server before 0.194.0): DIAL_SETTLE_SECONDS
	after "since"; no "from": plain until then."""
	var out: Dictionary = {}
	if not (value is Dictionary):
		return out
	for area in value:
		var dial: Variant = value[area]
		if not (area is String) or not (dial is Dictionary):
			continue
		var more: int = clampi(int(dial.get("more", 1)), 1, MORE_MOST) if _number(dial.get("more")) else 1
		var tougher: int = clampi(int(dial.get("tougher", 0)), 0, TOUGHER_MOST) if _number(dial.get("tougher")) else 0
		var since: int = int(dial.get("since", 0)) if _number(dial.get("since")) else 0
		var lands: int = int(dial.get("lands")) if _number(dial.get("lands")) else since + DIAL_SETTLE_SECONDS
		var was: Dictionary = dial.get("from") if dial.get("from") is Dictionary else {}
		var from_more: int = clampi(int(was.get("more", 1)), 1, MORE_MOST) if _number(was.get("more")) else 1
		var from_tougher: int = clampi(int(was.get("tougher", 0)), 0, TOUGHER_MOST) if _number(was.get("tougher")) else 0
		if more > 1 or tougher > 0 or from_more > 1 or from_tougher > 0:
			out[area] = [more, tougher, since, lands, from_more, from_tougher]
	return out


func acting_dials() -> Dictionary:
	"""{area id: [more, tougher]} for each area not plain - what the monsters
	act on now: the dial once settled, what stood before it until then."""
	var out: Dictionary = {}
	for area in dials:
		var acting: Array = _acting(dials[area])
		if acting != [1, 0]:
			out[area] = acting
	return out


func _settled(dial: Array) -> bool:
	return now() >= int(dial[3])


func _acting(dial: Array) -> Array:
	"""[more, tougher] a dial has the monsters act on now; [1, 0] for none."""
	if dial.size() != 6:
		return [1, 0]
	return [int(dial[0]), int(dial[1])] if _settled(dial) else [int(dial[4]), int(dial[5])]


func more_for(area_id: String) -> int:
	"""How many of each placed monster stand at its place in this area: the
	owner's "more", once settled - what stood before it until then; 1 for
	none."""
	return int(_acting(dials.get(area_id, []))[0])


func tougher_for(area_id: String) -> float:
	"""How many times the health, and the hits, of every monster in this area:
	1 + the owner's "tougher" once settled - what stood before it until
	then; 1.0 for none."""
	return 1.0 + float(_acting(dials.get(area_id, []))[1]) / 100.0


func tougher_here() -> float:
	"""tougher_for() the area this game is in."""
	return tougher_for(AreaRegistry.current_area_id())


func dial_waiting(area_id: String) -> int:
	"""Seconds until a just-changed dial is acted on here; 0 when it is (or
	there is none)."""
	var dial: Array = dials.get(area_id, [])
	return maxi(0, int(dial[3]) - now()) if dial.size() == 6 else 0


func countdowns() -> Array[Dictionary]:
	"""Every dial counting down (0.194.0), the soonest first: {area, seconds,
	lands, more, tougher, from_more, from_tougher} - one changed to what
	stands already counts nothing."""
	var out: Array[Dictionary] = []
	for area in dials:
		var dial: Array = dials[area]
		if dial.size() != 6 or _settled(dial) or [dial[0], dial[1]] == [dial[4], dial[5]]:
			continue
		out.append({"area": String(area), "seconds": maxi(0, int(dial[3]) - now()), "lands": int(dial[3]),
			"more": int(dial[0]), "tougher": int(dial[1]), "from_more": int(dial[4]), "from_tougher": int(dial[5])})
	out.sort_custom(_soonest)
	return out


static func _soonest(a: Dictionary, b: Dictionary) -> bool:
	return int(a["seconds"]) < int(b["seconds"]) \
		or (int(a["seconds"]) == int(b["seconds"]) and String(a["area"]) < String(b["area"]))


static func dial_way(entry: Dictionary) -> int:
	"""+1 harder (nothing went down), -1 easier (nothing went up), 0 both."""
	var up: bool = int(entry["more"]) > int(entry["from_more"]) or int(entry["tougher"]) > int(entry["from_tougher"])
	var down: bool = int(entry["more"]) < int(entry["from_more"]) or int(entry["tougher"]) < int(entry["from_tougher"])
	return 0 if up and down else (1 if up else -1)


static func dial_words(more: int, tougher: int) -> String:
	"""What a dial makes of an area's monsters: "x4 monsters, 150% tougher",
	"x4 monsters", "150% tougher" - or "back to normal"."""
	var parts: PackedStringArray = []
	if more > 1:
		parts.append("x%d monsters" % more)
	if tougher > 0:
		parts.append("%d%% tougher" % tougher)
	return ", ".join(parts) if not parts.is_empty() else "back to normal"


static func countdown_line(entry: Dictionary, area_name: String) -> String:
	"""The top of the screen while it counts down: "Big Field gets harder in
	0:42 - x4 monsters, 150% tougher"."""
	var way: int = dial_way(entry)
	var seconds: int = maxi(0, int(entry["seconds"]))
	return "%s %s in %d:%02d - %s" % [area_name, "gets harder" if way > 0 else ("gets easier" if way < 0 else "changes"),
		floori(seconds / 60.0), seconds % 60, dial_words(int(entry["more"]), int(entry["tougher"]))]


static func landed_banner(entry: Dictionary, area_name: String) -> PackedStringArray:
	"""[title, subtitle] across the screen when it lands."""
	var way: int = dial_way(entry)
	var words: String = dial_words(int(entry["more"]), int(entry["tougher"]))
	return PackedStringArray(["%s %s" % [area_name.to_upper(), "GROWS HARDER" if way > 0 else ("GROWS EASIER" if way < 0 else "CHANGES")],
		"Its monsters are back to normal." if words == "back to normal" else "Now: %s." % words])


func now() -> int:
	"""The time on the server's clock, as near as this game knows it."""
	return int(Time.get_unix_time_from_system()) + _clock_offset


func stirring() -> int:
	"""The land stirring now, or 0. A stir long past its end is over."""
	if element == 0 or (ends_at > 0 and now() > ends_at + STALE_SECONDS):
		return 0
	return element


func hit_scale(of_element: int) -> float:
	"""A hit of this element is multiplied by this: 1 + hit for the stirring
	land, 1 for everything else."""
	return 1.0 + hit if of_element != Element.Type.NONE and of_element == stirring() else 1.0


func resist_scale(of_element: int) -> float:
	"""Resistance to this element counts this many times (still held to
	RESIST_CAP): `resist` for the stirring land, 1 for everything else."""
	return resist if of_element != Element.Type.NONE and of_element == stirring() else 1.0


func raised_max_hp(max_hp: int, of_element: int) -> int:
	"""The health a monster of this element with `max_hp` has: `health` more
	for the stirring land's, as it was for every other. The combat books
	(combatbook.py) take a stirred monster's word for a maximum above the
	catalogue's - never one below it."""
	if of_element == Element.Type.NONE or of_element != stirring() or health <= 0.0:
		return max_hp
	return max_hp + roundi(float(max_hp) * health)


func speed_scale(of_element: int) -> float:
	"""A monster of this element moves this many times as fast: 1 + speed for
	the stirring land's, 1 for every other."""
	return 1.0 + speed if of_element != Element.Type.NONE and of_element == stirring() else 1.0


func seconds_left() -> int:
	return maxi(0, ends_at - now()) if stirring() != 0 else 0


func time_text(seconds: int) -> String:
	"""'2h 14m', '14m', 'under a minute'."""
	if seconds < 60:
		return "under a minute"
	@warning_ignore("integer_division")
	var hours: int = seconds / 3600
	@warning_ignore("integer_division")
	var minutes: int = (seconds % 3600) / 60
	if hours == 0:
		return "%dm" % minutes
	return "%dh %02dm" % [hours, minutes]


func swell_size() -> int:
	"""How many of each of the stirring land's monsters the Big Field holds:
	the server's swell while a land stirs, 1 when none does."""
	return swell if stirring() != 0 else 1


# WHERE EACH LAND LIVES (0.97.1), for the HUD's line: the Big Field's wing,
# which way it lies from the Crossroads where you arrive, and (0.193.0, one
# land an area) the area itself - the courts' plazas light and its halls
# wind, the chasm's north bank ice and its south bank water (the plan's
# wings, tools/maps/bigfield.py land_for(); _test_the_swell() holds each
# land's monsters inside its wing's box in bigfield_build.json).
const WINGS := {
	Element.Type.LIGHT: ["the Courts", "west", "the Courts' plazas"],
	Element.Type.WIND: ["the Courts", "west", "the Courts' halls"],
	Element.Type.WATER: ["the Chasm", "north", "the Chasm's south bank"],
	Element.Type.ICE: ["the Chasm", "north", "the Chasm's north bank"],
	Element.Type.EARTH: ["the Caverns", "east", "the Caverns"],
	Element.Type.FIRE: ["the Fortress", "south", "the Fortress"],
	Element.Type.DARK: ["the Descent", "south-east", "the Descent"],
}


func place_text() -> String:
	"""Where the stirring land is: "the Chasm's north bank, north", or ''
	for none."""
	var wing: Array = WINGS.get(stirring(), [])
	return "%s, %s" % [wing[2], wing[1]] if wing.size() == 3 else ""


func land_name() -> String:
	return Element.name_for(stirring()).capitalize() if stirring() != 0 else ""


func line() -> String:
	"""The HUD's line: 'The Fire lands stir in the Fortress, south - 2h
	14m left', or '' for none. Where since 0.97.1: a stir is worth a trip."""
	if stirring() == 0:
		return ""
	var where: String = place_text()
	return "The %s lands stir%s - %s left" % [land_name(), (" in " + where) if where != "" else "",
		time_text(seconds_left())]


func effects_line() -> String:
	"""What it does, from the numbers the server sent: 'Fire monsters hit 25%
	harder, have 50% more health, move 15% faster and drop loot 1.5x as often;
	fire resistance counts 1.5x.'"""
	if stirring() == 0:
		return ""
	var land: String = land_name()
	var does: Array[String] = []
	if hit > 0.0:
		does.append("hit %d%% harder" % roundi(hit * 100.0))
	if health > 0.0:
		does.append("have %d%% more health" % roundi(health * 100.0))
	if speed > 0.0:
		does.append("move %d%% faster" % roundi(speed * 100.0))
	if bags > 1.0:
		does.append("drop loot %sx as often" % _times(bags))
	if xp > 0.0:
		does.append("give %d%% more XP" % roundi(xp * 100.0))
	var parts: Array[String] = []
	if not does.is_empty():
		var joined: String = does[0] if does.size() == 1 \
			else ", ".join(does.slice(0, does.size() - 1)) + " and " + does[does.size() - 1]
		parts.append("%s monsters %s" % [land, joined])
	if resist > 1.0:
		parts.append("%s resistance counts %sx" % [land.to_lower(), _times(resist)])
	return ("; ".join(parts) + ".") if not parts.is_empty() else "%s is stirring." % land


static func _times(value: float) -> String:
	"""1.5 -> '1.5', 2.0 -> '2', 1.25 -> '1.25'."""
	var text: String = "%.2f" % value
	while text.ends_with("0"):
		text = text.substr(0, text.length() - 1)
	return text.trim_suffix(".")
