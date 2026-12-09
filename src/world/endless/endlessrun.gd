# endlessrun.gd - the endless run: a corridor, a door, and a horde that grows
# until you fall (0.93.0).
#
# The owner: "a endless type map where monsters increase difficulty as time
# progresses", "a corridor with a door as the first area then when walking
# through the door the spawn begins with a timer pumping out monsters and
# elites and occasionally 1 of the elemental bosses", and of dying: "if player
# dies they can walk to the chest and collect". This is the first step of it,
# in this game alone (the party's shared horde and the server's chest come
# next):
#
#   WAITING   the player stands in the corridor. The crypt door at its end
#             opens with the interact key, as every crypt door does.
#   RUNNING   the moment the player steps through it into the arena
#             (start_rect), the clock starts and the door shuts and stays
#             shut (cryptdoor.gd's lock()). Every STAGE_SECONDS is a stage:
#             the swarm (swarm.gd) grows toward stage_crowd(), each new
#             swarmling tougher, faster and harder-hitting (stage_health(),
#             stage_speed(), stage_touch()), in the next land's colour
#             (STAGE_LANDS: light and wind first, dark last, round again).
#             Every elite_gap() from stage 2, real monsters of that land
#             join it (ELITES); every BOSS_EVERY stages, that land's boss.
#   OVER      the player falls: they wake in the corridor (knock_out()), the
#             run ends, the arena empties and the door unlocks.
#
# A FALL HERE IS NOT A DEATH. Player.take_damage() asks knock_out() before it
# starts dying; inside a run the player is left on 1 health and put back in the
# corridor, keeping everything they carry and wear. Nothing is healed - health
# comes back the ordinary way, by regeneration, so the server's healing check
# (which allows regeneration and nothing it cannot explain) has nothing to
# clamp.
#
# THE ELITES AND BOSSES PAY INTO YOUR CHEST (0.93.4): they carry RUN_MARK, so
# they report no ordinary kill and are never respawned, and are shared with a
# party like any monster (monstersync.gd, 0.93.3). Their death is reported to
# POST /api/minigames/kill instead (BaseEnemy._die(), Combat.report_endless_kill()):
# the server rolls the monster's own loot - no XP, the owner's "Loot only" - into
# this character's chest in the corridor (endlesschest.gd, made here at
# chest_spot), held to what schedule() says a run could have sent since the Go.
#
# A PARTY (0.93.3). The owner: "we need a 4 player party plan but can play
# solo duo or 3 or 4". With others in the arena (the party's own -
# endlessparty.gd says who leads and passes the rest):
#   COUNTDOWN  the first through the door starts COUNTDOWN_SECONDS on every
#              screen; the door is held open (cryptdoor.gd hold()) so the
#              party comes through together. At zero the clock starts.
#   RUNNING    the leader's game spawns and brings the elites; the others
#              follow its line. The door stays shut until the run is over
#              (0.97.1, the owner: "no reentry the have to wait for other
#              person to die but they should spawn by the chest"): one who
#              walks in late waits for the next run.
#   A FALL     wakes the player by the chest, and the run goes on while
#              anybody is in. No way back in: they wait there for the party.
#              The corridor heals nobody (the server's healing check would
#              take a heal back).
#   OVER       when nobody is in. One result for the party, and your own kills.
# The party is scaled (party_crowd(), party_health(), party_elites(),
# party_boss()): more slimes, a little tougher, more elites, much tougher
# bosses - never harder-hitting slimes, since each player is hurt only by the
# slimes on their own screen.
extends Node

const SwarmScript := preload("res://src/world/endless/swarm.gd")
const ChestScript := preload("res://src/world/endless/endlesschest.gd")
const PartyScript := preload("res://src/world/endless/endlessparty.gd")
# READY FIRST (0.161.0, readypanel.gd; the owner: "lets fix the other
# minigames with the same idea", the full Ready panel - "the door or anvil
# opens only once all are ready"). Waiting in the corridor, the panel is up
# and the door shut (lock()); Start alone, or everyone here Ready
# (endlessparty.gd ready_of(), the fifth number of each "me"), opens the
# gate (gate_open): the panel goes, the door is the door again, and the run
# starts as it did - through it. ONLY ON THE WAY IN (0.176.4): it asked again
# back in the corridor after every run, and there it covered the player, the
# chest and its "Grab your loot" arrow just when they mattered - the owner,
# after a fall: "this popped up after i died", "i think should only see upon
# entry". Now the gate stays open after a run; to go again, walk through the
# door. Not in the Testing Ground; `asks_ready` false is the suite's way to
# play as before.
const ReadyPanel := preload("res://src/ui/minigames/readypanel.gd")
const READY_SUBTITLE := "Hold the arena against a horde that never ends."
const READY_KEYS := ["Fight", "Stages", "Elites", "Lands", "Loot", "A fall", "Start"]
const READY_LINES := [
	"Your own character and gear - the horde comes in thousands.",
	"Every minute a new stage: a new land, more slimes, faster and tougher.",
	"Elites come in waves, and a land's boss every fifth stage.",
	"Each land puts its effect on you - soaked, frozen, wind's spikes, wither.",
	"Elites and bosses drop into your chest by the ladder - loot only, no XP.",
	"A fall is not a death: you wake by the chest while the party fights on.",
	"Then walk through the door. Once in, there is no way back.",
]
const SpikePath := preload("res://src/world/endless/spikepath.gd")
const StatusEffects := preload("res://src/characters/statuseffects.gd")
const Targets := preload("res://src/shared/targets.gd")
const SceneWarmer := preload("res://src/systems/scenewarmer.gd")
const SpawnBudget := preload("res://src/systems/spawnbudget.gd")

const STAGE_SECONDS := 60.0
# The lands in order, then round again: the bands' own order.
const STAGE_LANDS := [Element.Type.LIGHT, Element.Type.WIND, Element.Type.WATER,
	Element.Type.ICE, Element.Type.EARTH, Element.Type.FIRE, Element.Type.DARK]
# THE ELITE WAVES (0.93.3, the owner: "we need to spawn more elites in as time
# progresses"): a wave every elite_gap() seconds - ELITE_GAP_START less
# ELITE_GAP_STEP a stage, never under ELITE_GAP_MIN - of elites_at() (1 +
# stage/2, from stage 2) and the party's extra (party_elites()); never more
# than elites_alive_cap() alive at once - each is a full monster, so the cap
# keeps the frame steady - and a wave waits while the arena is full. About 24
# a minute at stage 10 alone, against 8 before.
const ELITE_GAP_START := 32.0
const ELITE_GAP_STEP := 2.0
const ELITE_GAP_MIN := 15.0
const ELITES_ALIVE := 40
const ELITES_ALIVE_EACH := 10
# FEEL EACH LAND (0.93.3, the owner: "we need to really feel each elements
# effect"). The swarm's touch puts the land's effect on you (swarm.gd
# touch_effect, at most one every EFFECT_GAP), but wind's shove comes from its
# spike paths (spikepath.gd): one near you every SPIKE_GAP seconds, the first
# SPIKE_FIRST into the stage, a line of up to SPIKE_COUNT spikes at a random
# angle starting SPIKE_LEAD behind you and passing within SPIKE_MISS of you,
# each tick hitting for stage_touch() x SPIKE_HIT. The floor takes the land's
# colour - a wash of it added over the arena (`floor_wash`, FLOOR_WASH strong,
# eased in over FLOOR_TINT_SECONDS; the floor is too dark for a multiplied
# tint to show) - and the stage's banner says what the land does (LAND_FELT).
const SPIKE_GAP := 3.5
const SPIKE_FIRST := 2.0
const SPIKE_COUNT := 10
const SPIKE_LEAD := 140.0
const SPIKE_MISS := 24.0
const SPIKE_HIT := 2
const FLOOR_WASH := 0.12
const FLOOR_TINT_SECONDS := 2.0
# Over the floor (-10), under the swarm (-1) and everything standing.
const WASH_Z := -9
const LAND_FELT := {
	Element.Type.LIGHT: "The light dazzles you",
	Element.Type.WIND: "Spikes rise and throw you back",
	Element.Type.WATER: "Soaked, your defence is halved",
	Element.Type.ICE: "The cold freezes you",
	Element.Type.EARTH: "The earth roots you",
	Element.Type.FIRE: "The fire burns you",
	Element.Type.DARK: "The dark doubles every hit",
}
const BOSS_EVERY := 5
# How many stages schedule() writes for the server (gamedata.json "endless").
# The server believes fewer (minigames/services.py STAGES_BELIEVED).
const SCHEDULE_STAGES := 60
# The biggest party, which the server's ceiling assumes.
const PARTY_MOST := 4
# How many swarmlings a second may come in, at stage 1 and for each stage more.
const SPAWN_RATE := 25.0
const SPAWN_RATE_STEP := 15.0
# How long the arena stays as it was once the run is over, before it empties.
const CLEAR_AFTER := 2.0
# A run's elites and bosses (BaseEnemy.get_enemy_id(), monstersync.gd).
const RUN_MARK := &"run_extra"
# A party: how long the door waits for it.
const COUNTDOWN_SECONDS := 5.0
# A party run is not over while somebody says they are in; for this long after
# it starts (or changes hands) nobody has had time to say so.
const START_GRACE := 2.0
# And once going, it is over only when nobody has been in for this long - a
# step, or a "me" a beat late, never ends it in one frame (0.189.1).
const NOBODY_IN_SECONDS := 2.0
# WHERE A FALL WAKES YOU: BY THE CHEST (0.94.1). The owner: "need to make sure
# it pots player by chest after death and has an arrow saying grab loot from
# chest". wake_spot is where Go brings you, in the chest's reach (its 42 px
# circle round the feet); a party's fallen wake at these steps from it, each
# still in reach, clear of the chest and of each other (wake_for()).
const WAKE_SPOTS := [Vector2(0, 0), Vector2(0, -24), Vector2(24, -26), Vector2(50, -26)]

# Each land's monsters that come as elites, and its boss.
const ELITES := {
	Element.Type.LIGHT: ["lightsprite", "lightbushmage", "lightfiresprite", "lightbushsniper"],
	Element.Type.WIND: ["windsprite", "windbushmage", "windfiresprite", "windbushsniper"],
	Element.Type.WATER: ["watersprite", "waterbushmage", "waterfiresprite", "waterbushsniper"],
	Element.Type.ICE: ["icesprite", "icebushmage", "icefiresprite", "icebushsniper"],
	Element.Type.EARTH: ["earthsprite", "bushmage", "earthfiresprite", "earthbushsniper"],
	Element.Type.FIRE: ["firesprite", "firebushmage"],
	Element.Type.DARK: ["darksprite", "darkbushmage", "darkfiresprite", "darkbushsniper"],
}
const BOSSES := {
	Element.Type.LIGHT: "lightboss", Element.Type.WIND: "windboss",
	Element.Type.WATER: "waterboss", Element.Type.ICE: "iceboss",
	Element.Type.EARTH: "earthboss", Element.Type.FIRE: "fireboss",
	Element.Type.DARK: "bossenemy",
}
const LAND_NAMES := {
	Element.Type.LIGHT: "Light", Element.Type.WIND: "Wind", Element.Type.WATER: "Water",
	Element.Type.ICE: "Ice", Element.Type.EARTH: "Earth", Element.Type.FIRE: "Fire",
	Element.Type.DARK: "Dark",
}

# In this order: the wire (endlessparty.gd's line) carries the number.
enum State { WAITING, RUNNING, OVER, COUNTDOWN }

# Set by the scene (src/tools/buildendless.gd writes them).
@export var arena_rect: Rect2 = Rect2(24, 24, 1488, 1344)
# How far the floor's top is below the back wall's foot (buildendless.gd
# SWARM_BACK_GAP): the swarm draws the slimes before that wall in front of it.
const BACK_WALL_GAP := 6.0
@export var corridor_rect: Rect2 = Rect2(690, 980, 160, 420)
@export var start_rect: Rect2 = Rect2(729, 930, 78, 52)
@export var wake_spot: Vector2 = Vector2(768, 1290)
# The chest (0.93.4), in the corridor beside the ladder up.
@export var chest_spot: Vector2 = Vector2(804, 1300)
@export var door_path: NodePath = NodePath("../ysortworld/props/rundoor")

var state: int = State.WAITING
var elapsed: float = 0.0
var stage: int = 0
var best: float = 0.0
# THE TOP TEN (0.169.0, the owner: "a global highscore option ... for all
# minigames"): each run's time goes to POST /api/minigames/best, as the
# Forge's does, and the server keeps the account's best for the Highscores
# window. Api.post in the game, a stand-in in the suite.
const BEST_GAME := "endless"
var best_post: Callable = Callable()
var swarm: Node2D = null
var _spawn_owed: float = 0.0
var _elite_left: float = ELITE_GAP_START
var _spike_left: float = SPIKE_FIRST
var _spike_rng := RandomNumberGenerator.new()
# The wash of the land's colour over the arena's floor, and what it eases
# toward (floor_tint_for()); clear outside a run.
var floor_wash: ColorRect = null
var chest: Node2D = null
var floor_goal: Color = Color(0, 0, 0, 0)
var _extras: Array = []
# An elite wave still to come, a few a frame (A WAVE IN PARTS).
var _elite_queue: Array = []
var _hud: Node = null
var _clear_left: float = -1.0
var _last_result: String = ""
# A PARTY (0.93.3).
var party: Node = null
# How many players this run is scaled for (1 alone).
var players: int = 1
# This game's player is in the run: past the door, on the arena's floor.
var my_in: bool = false
var countdown_left: float = 0.0
var door_open: bool = false
# The party's line, as the leader last said it (followers) or says it.
var party_slain: int = 0
var party_in: int = 0
var _grace_left: float = 0.0
# Whether this game ran the run last frame (take_over()).
var _led: bool = true
# The Testing Ground (GameState.testing_ground at _ready()): no run here.
var testing: bool = false


func _ready() -> void:
	add_to_group(&"endless_run")
	# Its elites drawn once as the Endless arrives (examplewarm.gd).
	add_to_group(&"warm_examples")
	_spike_rng.randomize()
	floor_wash = ColorRect.new()
	floor_wash.name = "landwash"
	floor_wash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	floor_wash.position = arena_rect.position
	floor_wash.size = arena_rect.size
	floor_wash.z_index = WASH_Z
	floor_wash.color = Color(0, 0, 0, 0)
	var adding := CanvasItemMaterial.new()
	adding.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	floor_wash.material = adding
	get_parent().add_child.call_deferred(floor_wash)
	swarm = SwarmScript.new()
	swarm.set("arena", arena_rect)
	# HALF THE STEPS ON A PHONE (0.155.1, swarm.gd PHONE_STEPS_PER_SECOND),
	# and a stand-in left where it is until its slime is drawn a few pixels
	# off (0.156.0, PHONE_STAND_SLACK).
	if on_phone():
		swarm.set("step_seconds", 1.0 / SwarmScript.PHONE_STEPS_PER_SECOND)
		swarm.set("stand_slack", SwarmScript.PHONE_STAND_SLACK)
	(swarm.get("keep_out") as Array).append(corridor_rect)
	# And a player against the door from inside is on its floor (0.189.2).
	swarm.set("door_line", door_foot())
	# Drawn in front of the back wall they stand before (0.96.0, swarm.gd
	# PICTURE_TOP): its foot is BACK_WALL_GAP over the floor's top.
	swarm.call("draw_in_front_of", arena_rect.position.y - BACK_WALL_GAP)
	var ground: Node = get_parent().get_node_or_null("ysortworld/groundeffects")
	(ground if ground != null else get_parent()).add_child.call_deferred(swarm)
	_hud = (load("res://src/world/endless/endlesshud.gd") as GDScript).new()
	_hud.set("run", self)
	add_child(_hud)
	if party == null:
		party = PartyScript.new()
		party.name = "party"
		party.set("run", self)
		add_child(party)
	# THE CHEST (0.93.4): what the elites and bosses paid, kept on the server.
	chest = ChestScript.new()
	chest.name = "endlesschest"
	chest.position = chest_spot
	# Its arrow shows to a player in the corridor (0.94.1).
	chest.set("corridor", corridor_rect)
	var props: Node = get_parent().get_node_or_null("ysortworld/interactables")
	(props if props != null else get_parent()).add_child.call_deferred(chest)
	# ONE WAY IN (0.93.3): the owner, "the door needs to be 1 way entry also".
	# The way out is the Minigames card's Leave (minigamescard.gd), or the
	# corridor's ladder for anybody who never went through.
	_one_way_door.call_deferred()
	# THE TESTING GROUND (0.151.1): no run - testingground.gd brings what is
	# asked for, and nothing else comes.
	testing = bool(GameState.testing_ground)
	if testing:
		_hud.visible = false
		var ground_tools: Node = (load("res://src/world/endless/testingground.gd") as GDScript).new()
		ground_tools.name = "testingground"
		ground_tools.set("run", self)
		add_child(ground_tools)
	else:
		# READY BEFORE THEY COME (0.152.0, scenewarmer.gd): every elite and
		# boss the run may bring, loaded in the corridor and the countdown.
		var warmer: Node = SceneWarmer.add_to(self)
		warmer.set("calm", _calm_for_loading)
		warmer.call("warm", scenes_to_warm())
		if asks_ready:
			ready_panel = ReadyPanel.new()
			ready_panel.name = "readypanel"
			ready_panel.set("title", "The Endless")
			ready_panel.set("subtitle", READY_SUBTITLE)
			ready_panel.set("keys", READY_KEYS)
			ready_panel.set("lines", READY_LINES)
			ready_panel.set("party", party)
			ready_panel.set("ready_of", Callable(party, "ready_of"))
			ready_panel.connect("go_pressed", open_gate)
			add_child(ready_panel)


func scenes_to_warm() -> Array:
	"""Every scene the run may bring, in the order it will want them: each
	stage's elites, and its boss every BOSS_EVERY stages, round every land."""
	var out: Array = []
	for stage_number in range(1, STAGE_LANDS.size() * BOSS_EVERY + 1):
		for nth in (ELITES.get(land_of(stage_number), []) as Array).size():
			var path: String = _elite_scene(stage_number, nth)
			if not out.has(path):
				out.append(path)
		if stage_number % BOSS_EVERY == 0 and not out.has(_boss_scene(stage_number)):
			out.append(_boss_scene(stage_number))
	return out


func _calm_for_loading() -> bool:
	"""In the corridor or the countdown: a load that holds a frame (the
	browser's) stalls nobody's fight."""
	return state == State.WAITING or state == State.COUNTDOWN


func _one_way_door() -> void:
	var door: Node = get_node_or_null(door_path)
	if door != null and door.has_method("one_way"):
		door.call("one_way", true)


# =============================================================================
# THE NUMBERS - static, so the suite can read the curve without a run
# =============================================================================

static func land_of(stage_number: int) -> int:
	return int(STAGE_LANDS[(maxi(1, stage_number) - 1) % STAGE_LANDS.size()])


static func stage_crowd(stage_number: int) -> int:
	"""How many swarmlings the arena fills to at this stage: 60 at the first,
	then more each stage, never past the swarm's RUN_MOST (5,000 since
	0.148.0; stage 18 alone, as 3,000 was stage 14). The swarm holds more
	(MOST, 10,000 since 0.175.0) only for the Testing Ground's horde."""
	var s: int = maxi(1, stage_number) - 1
	return mini(SwarmScript.RUN_MOST, 60 + 90 * s + 12 * s * s)


static func stage_health(stage_number: int) -> float:
	"""A new swarmling's health: 24 at the first stage, a fifth more each one
	after - the crowd stops growing at 5,000 (3,000 before 0.148.0), so this
	is what keeps climbing."""
	return 24.0 * pow(1.22, maxi(1, stage_number) - 1)


# FASTER AS IT GOES (0.96.0). The owner: "slimes need a speed buff as things
# progress". It was 50 + 3 a stage, held at 95 - slower than any class walks
# (140 to 200), so from the first stage to the last a player could always
# walk off. Now SPEED_STEP a stage up to SPEED_MOST at stage 21: past the
# healer's walk from stage 16, the tank's from 19, the mage's from 20; never
# the warrior's walk, nor anybody's sprint (x1.5).
const SPEED_START := 50.0
const SPEED_STEP := 6.0
const SPEED_MOST := 175.0


static func stage_speed(stage_number: int) -> float:
	return minf(SPEED_MOST, SPEED_START + SPEED_STEP * float(maxi(1, stage_number)))


static func stage_touch(stage_number: int) -> int:
	return 3 + 2 * maxi(1, stage_number)


static func elites_at(stage_number: int) -> int:
	@warning_ignore("integer_division")
	return 0 if stage_number < 2 else 1 + stage_number / 2


static func elite_gap(stage_number: int) -> float:
	return maxf(ELITE_GAP_MIN, ELITE_GAP_START - ELITE_GAP_STEP * float(maxi(1, stage_number)))


static func elites_alive_cap(count: int) -> int:
	return ELITES_ALIVE + ELITES_ALIVE_EACH * (clampi(count, 1, 4) - 1)


static func touch_effect_for(land: int) -> StringName:
	"""What the swarm's touch puts on you in this land: the land's own effect
	(statuseffects.gd), but none in wind - its spike paths shove instead."""
	if land == Element.Type.WIND:
		return &""
	return StatusEffects.for_element(land)


static func floor_tint_for(land: int) -> Color:
	var colour: Color = Element.colour_for(land)
	return Color(colour.r, colour.g, colour.b, FLOOR_WASH)


# A PARTY'S SCALING (0.93.3), for 1 to 4 players: the plan's table, to be tuned
# by playing. The crowd still stops at the swarm's RUN_MOST.
static func party_crowd(count: int) -> float:
	return 1.0 + 0.5 * float(clampi(count, 1, 4) - 1)


static func party_health(count: int) -> float:
	return 1.0 + 0.2 * float(clampi(count, 1, 4) - 1)


static func party_elites(count: int) -> int:
	return clampi(count, 1, 4) - 1


static func party_boss(count: int) -> float:
	return 1.0 + 0.75 * float(clampi(count, 1, 4) - 1)


# THE SCHEDULE THE SERVER HOLDS A KILL TO (0.93.4). The server cannot see a run,
# so it holds the kills reported since the Go to what this schedule could have
# sent by then, at the biggest party (minigames/services.py). It is written into
# gamedata.json by exportgamedata.gd, which turns the scene names into enemy
# ids - so after changing the waves, the gap, the cap alive or which monsters a
# land sends, re-export and copy the file to the API. _test_endless_chest()
# fails when gamedata.json no longer says what this does.
static func schedule(stages: int = SCHEDULE_STAGES) -> Dictionary:
	var rows: Array = []
	for stage_number in range(1, maxi(1, stages) + 1):
		var wave: int = elites_at(stage_number) + (party_elites(PARTY_MOST) if stage_number >= 2 else 0)
		rows.append({"gap": int(ceilf(elite_gap(stage_number))), "wave": wave})
	var elite_scenes: Array = []
	for land in ELITES.keys():
		for scene_name in ELITES[land]:
			if not elite_scenes.has(scene_name):
				elite_scenes.append(scene_name)
	elite_scenes.sort()
	var boss_scenes: Array = BOSSES.values()
	boss_scenes.sort()
	return {
		"stage_seconds": int(STAGE_SECONDS),
		"boss_every": BOSS_EVERY,
		"alive_most": elites_alive_cap(PARTY_MOST),
		"stages": rows,
		"elite_scenes": elite_scenes,
		"boss_scenes": boss_scenes,
	}


static func crowd_for(stage_number: int, count: int) -> int:
	return mini(SwarmScript.RUN_MOST, roundi(float(stage_crowd(stage_number)) * party_crowd(count)))


# PHONES HOLD THE CROWD (0.133.0) - the owner, of a phone at stage 14's 2,930
# slimes and 6-7 fps: "even if it was 1000 and 4 players were playing with
# elites and bosses i think that would still be better then vampire
# survivors". On a phone the crowd is held at PHONE_CROWD; in a party the
# whole party's, when anybody in it is on one (endlessparty.gd any_phone()) -
# every game makes the same slimes, so they cannot differ. Elites and bosses
# are not held.
const PHONE_CROWD := 1000
# The suite's phone (and a way to try it on a computer).
static var pretend_phone: bool = false


static func on_phone() -> bool:
	return pretend_phone or OS.has_feature("web_android") or OS.has_feature("web_ios") \
		or OS.has_feature("android") or OS.has_feature("ios")


func held_for_phones() -> bool:
	if on_phone():
		return true
	return party != null and is_instance_valid(party) and shared() and bool(party.call("any_phone"))


# A BUSY COMPUTER HOLDS THE CROWD (0.149.0). The owner, of 4,572 slimes and a
# boss's spikes at 47 fps: "lets do what we can to keep my game under budget
# and still have this devastating power". Each game watches its own frames
# (note_frame()): over its budget (PerfOverlay.budget_ms() - 16.7 ms on a
# computer, the cap's under 60 on a phone) by BUSY_OVER for BUSY_AFTER seconds,
# it is busy, and the crowd stops filling - slimes slain are not replaced -
# until its frames are back within CALM_OVER of the budget for CALM_AFTER. So
# the crowd settles where this computer draws it on time; a fast one still
# reaches 5,000. In a party it is the whole party's when any game says it is
# busy ("me", the fourth number, endlessparty.gd any_busy()) - every game makes
# the same slimes. Elites and bosses are not held, as for phones. Not counted
# while the game is held in the background or resting
# (Settings.held_reason()): those frames are slow on purpose.
const BUSY_OVER := 1.1
const BUSY_AFTER := 2.0
const CALM_OVER := 1.05
const CALM_AFTER := 3.0
# Each frame's share of the average it is judged by.
const FRAME_EASE := 0.1
# One frame counts as at most this long (s): a load or a pause is not a crowd.
const FRAME_MOST := 0.25
var busy: bool = false
var _frame_ms: float = 0.0
# By the clock, not the frame's delta: the time the player waited for the
# frame, which a test stepping the run in pretend seconds does not wait.
var _last_frame_usec: int = 0
var _busy_for: float = 0.0
var _calm_for: float = 0.0


func note_frame(delta: float, budget_ms: float) -> void:
	"""One frame of `delta` seconds against a budget of `budget_ms`: busy
	after BUSY_AFTER seconds over it, not busy after CALM_AFTER within it."""
	var ms: float = delta * 1000.0
	_frame_ms = ms if _frame_ms <= 0.0 else lerpf(_frame_ms, ms, FRAME_EASE)
	if _frame_ms > budget_ms * BUSY_OVER:
		_busy_for += delta
		_calm_for = 0.0
		if _busy_for >= BUSY_AFTER:
			busy = true
	elif _frame_ms <= budget_ms * CALM_OVER:
		_calm_for += delta
		_busy_for = 0.0
		if _calm_for >= CALM_AFTER:
			busy = false


func held_for_busy() -> bool:
	"""Whether the crowd is held because this game, or anybody in its party,
	is drawing slower than its budget."""
	if busy:
		return true
	return party != null and is_instance_valid(party) and shared() and bool(party.call("any_busy"))


func _frame_budget_ms() -> float:
	return float(PerfOverlay.call("budget_ms")) if PerfOverlay.has_method("budget_ms") else 1000.0 / 60.0


func _slow_on_purpose() -> bool:
	return Settings.has_method("held_reason") and str(Settings.call("held_reason")) != ""


func crowd_now() -> int:
	"""The crowd this stage fills toward: crowd_for(), held at PHONE_CROWD
	when this game or anybody in its party is on a phone."""
	var most: int = crowd_for(stage, players)
	if held_for_phones():
		most = mini(most, PHONE_CROWD)
	return most


static func clock_text(seconds: float) -> String:
	var s: int = int(seconds)
	@warning_ignore("integer_division")
	return "%02d:%02d" % [s / 60, s % 60]


# =============================================================================
# EACH FRAME
# =============================================================================

func shared() -> bool:
	"""A party run: somebody else is in the arena (endlessparty.gd)."""
	return party != null and party.call("active")


func leading() -> bool:
	"""This game runs the run: alone, or the party's leader."""
	return party == null or party.call("leads")


func in_arena(at: Vector2) -> bool:
	"""On the arena's floor, past the door - not in the corridor."""
	return arena_rect.has_point(at) and not corridor_rect.has_point(at)


func on_floor(at: Vector2) -> bool:
	"""A PLAYER on the arena's floor: in_arena(), or against the back wall,
	where a player's origin stands over the floor's edge (swarm.gd
	FLOOR_SLACK, 0.94.2) - in the run, and not to have slimes born beside it.

	THE DOOR IS THE LINE (0.189.1; the owner: "team mate died in slimes and
	while i was still in it he walked through the door and the map reset").
	corridor_rect starts at the corridor walls' top, 32 px in front of the
	door, for the swarm; but a player's origin is its feet, 8 px under its
	body, so one pushed up against the shut door from inside stands at about
	y 1022 - in that rect. With his fallen partner already out, the leader
	counted nobody in and ended the run, and the next one through the door
	cleared the arena. A player is out only past the door's foot."""
	if not arena_rect.grow(SwarmScript.FLOOR_SLACK).has_point(at):
		return false
	return not corridor_rect.has_point(at) or at.y < door_foot()


func over_for_nobody(delta: float, anybody_in: bool) -> bool:
	"""(A party's leader, each frame of a run.) Whether it is over: nobody in
	for NOBODY_IN_SECONDS, and past the START_GRACE after it began or changed
	hands. Somebody in puts the wait back to its full length."""
	_grace_left -= delta
	if anybody_in:
		_grace_left = maxf(_grace_left, NOBODY_IN_SECONDS)
		return false
	return _grace_left <= 0.0


func door_foot() -> float:
	"""The run door's foot (its origin): a player past it is in the corridor."""
	var door := get_node_or_null(door_path) as Node2D
	return door.global_position.y if door != null else corridor_rect.position.y


func _process(delta: float) -> void:
	# WHO SPENT IT (perfoverlay.gd, 0.151.1): timed for the readout.
	var spent_from: int = Time.get_ticks_usec()
	_timed_process(delta)
	PerfOverlay.spend(&"the run", Time.get_ticks_usec() - spent_from)


func _timed_process(delta: float) -> void:
	var player: Node2D = _player()
	my_in = (state == State.RUNNING or state == State.COUNTDOWN) and player != null \
		and player.get("is_dying") != true and on_floor(player.global_position)
	_ease_floor(delta)
	_lobby()
	if state == State.WAITING:
		if not gate_is_open():
			return
		if player != null and start_rect.has_point(player.global_position):
			if not shared():
				start()
			elif leading():
				begin_countdown()
			else:
				party.call("ask_go")
		return
	if state == State.COUNTDOWN:
		countdown_left = maxf(0.0, countdown_left - delta)
		if leading() and countdown_left <= 0.0:
			start()
		return
	if state == State.OVER:
		if _clear_left >= 0.0:
			_clear_left -= delta
			if _clear_left < 0.0:
				_clear_arena()
		return
	elapsed += delta
	_merge_as_party()
	# Every game, leader or not: a follower's is told in its "me".
	var frame_usec: int = Time.get_ticks_usec()
	if _last_frame_usec > 0 and not _slow_on_purpose():
		note_frame(minf(float(frame_usec - _last_frame_usec) / 1000000.0, FRAME_MOST), _frame_budget_ms())
	_last_frame_usec = frame_usec
	var now: int = 1 + int(elapsed / STAGE_SECONDS)
	if now != stage:
		_enter_stage(now)
	# Wind's spike paths: every game raises its own, for its own player.
	_tick_spikes(delta, player)
	var lead_now: bool = leading()
	if lead_now and not _led:
		# THE LEADER LEFT and this game is next in line - or the link went and
		# it is alone: the run is ours now, from where it stands, before
		# anything is judged by who has said they are in.
		take_over()
	_led = lead_now
	if not lead_now:
		return
	# A PARTY RUN IS OVER WHEN NOBODY IS IN: each game says whether its player
	# is (endlessparty.gd "me") - and has not been for NOBODY_IN_SECONDS.
	if shared() and over_for_nobody(delta, my_in or int(party.call("others_in")) > 0):
		_end_run()
		return
	# THE CROWD FILLS AT A RATE, not all at once - a thousand at a stage's
	# turn would arrive as a wall.
	var short: int = crowd_now() - int(swarm.get("alive"))
	if short > 0 and not held_for_busy():
		_spawn_owed += (SPAWN_RATE + SPAWN_RATE_STEP * float(stage)) * party_crowd(players) * delta
		var now_count: int = mini(short, int(_spawn_owed))
		if now_count > 0:
			_spawn_owed -= float(now_count)
			if shared():
				party.call("spawn", now_count, _avoid_points(), roundi(stage_health(stage) * party_health(players)),
					land_of(stage))
			else:
				swarm.call("spawn", now_count, player.global_position if player != null else arena_rect.get_center())
	else:
		_spawn_owed = 0.0
	_elite_left -= delta
	if _elite_left <= 0.0:
		var wave: int = elites_at(stage) + (party_elites(players) if stage >= 2 else 0)
		var room: int = elites_alive_cap(players) - elites_alive() - _elite_queue.size()
		if wave > 0 and room <= 0:
			# THE ARENA IS FULL: the wave waits for room, and comes with it.
			_elite_left = 0.0
		else:
			_elite_left = elite_gap(stage)
			for i in mini(wave, room):
				_elite_queue.append(_elite_scene(stage, i))
	# A WAVE IN PARTS (0.152.0, spawnbudget.gd): a few a frame, not all of it
	# in one.
	while not _elite_queue.is_empty() and SpawnBudget.may_bring():
		var from: int = Time.get_ticks_usec()
		_bring(str(_elite_queue.pop_front()))
		SpawnBudget.spent(Time.get_ticks_usec() - from)


func elites_alive() -> int:
	"""This run's elites and bosses still standing (the leader's count)."""
	var alive: int = 0
	for monster in _extras:
		if is_instance_valid(monster) and monster.get("is_dying") != true:
			alive += 1
	return alive


func _tick_spikes(delta: float, player: Node2D) -> void:
	if land_of(stage) != Element.Type.WIND or player == null or not my_in:
		_spike_left = SPIKE_FIRST
		return
	_spike_left -= delta
	if _spike_left <= 0.0:
		_spike_left = SPIKE_GAP
		raise_spikes(player)


func raise_spikes(near: Node2D) -> Node2D:
	"""A spike path across the floor near `near` (spikepath.gd): a line at a
	random angle, starting SPIKE_LEAD behind them and passing within
	SPIKE_MISS of them, cut where it would leave the arena's floor. Null when
	too little of it would be on the floor."""
	if near == null:
		return null
	var direction: Vector2 = Vector2.RIGHT.rotated(_spike_rng.randf() * TAU)
	var start_at: Vector2 = Targets.body_point(near) - direction * SPIKE_LEAD \
		+ direction.orthogonal() * _spike_rng.randf_range(-SPIKE_MISS, SPIKE_MISS)
	var first: int = -1
	var count: int = 0
	for i in SPIKE_COUNT:
		if in_arena(start_at + direction * SpikePath.SPACING * i):
			if first < 0:
				first = i
			count += 1
		elif first >= 0:
			break
	if count < 3:
		return null
	var container: Node = get_parent().get_node_or_null("ysortworld/groundeffects")
	if container == null:
		container = get_parent()
	var path: Node2D = SpikePath.new()
	path.name = "spikepath"
	path.set("direction", direction)
	path.set("count", count)
	path.set("damage", stage_touch(stage) * SPIKE_HIT)
	path.set("target", near)
	container.add_child(path)
	path.global_position = start_at + direction * SpikePath.SPACING * first
	path.reset_physics_interpolation()
	return path


func _exit_tree() -> void:
	# Leaving the Testing Ground: the next visit to this map is a run again.
	if testing:
		GameState.testing_ground = false
	# The wash is the area's child, not the run's: it goes with the run.
	if floor_wash != null and is_instance_valid(floor_wash):
		floor_wash.queue_free()


func _ease_floor(delta: float) -> void:
	"""The floor's wash eases toward floor_goal while a run is on, and away
	once it is over, over about FLOOR_TINT_SECONDS."""
	if floor_wash == null or not is_instance_valid(floor_wash):
		return
	var goal: Color = floor_goal if state == State.RUNNING else Color(floor_goal.r, floor_goal.g, floor_goal.b, 0.0)
	var now: Color = floor_wash.color
	if now == goal:
		return
	var to: Color = now.lerp(goal, clampf(3.0 * delta / FLOOR_TINT_SECONDS, 0.0, 1.0))
	if absf(to.r - goal.r) + absf(to.g - goal.g) + absf(to.b - goal.b) + absf(to.a - goal.a) < 0.004:
		to = goal
	floor_wash.color = to


func _avoid_points() -> PackedVector2Array:
	"""Where new slimes keep clear of: every player of the party on the
	floor (this one's, and the others as drawn here)."""
	var points := PackedVector2Array()
	var player: Node2D = _player()
	if player != null and on_floor(player.global_position):
		points.append(player.global_position)
	if party != null:
		for at in party.call("other_positions"):
			if on_floor(at):
				points.append(at)
	if points.is_empty():
		points.append(arena_rect.get_center())
	return points


func begin_countdown() -> void:
	"""(A party's leader.) Somebody stepped through the door: the run starts in
	COUNTDOWN_SECONDS, and the door is held open until then."""
	if state != State.WAITING or testing:
		return
	_clear_arena()
	state = State.COUNTDOWN
	countdown_left = COUNTDOWN_SECONDS
	_set_door(true)
	party.call("line_now")


func party_go() -> void:
	"""(A party's leader.) Another player stepped through the door first."""
	if state == State.WAITING:
		begin_countdown()


func gate_is_open() -> bool:
	"""Whether the way in is open: no Ready panel, or it said go."""
	return ready_panel == null or gate_open


func said_ready() -> bool:
	"""This player's Ready, for the fifth number of its "me"."""
	return ready_panel != null and bool(ready_panel.get("said_ready"))


func open_gate() -> void:
	"""Start alone, or the whole party Ready: the panel goes and the door is
	the door again."""
	gate_open = true
	if ready_panel != null:
		ready_panel.visible = false
	var door: Node = get_node_or_null(door_path)
	if door != null and door.has_method("lock") and state == State.WAITING:
		door.call("lock", false)
	if party != null:
		party.call("me_now")


func _lobby() -> void:
	"""Waiting in the corridor: the panel up and the door shut until the gate
	opens. Once open it stays open (0.176.4): a run, and the corridor after
	it, never put the panel back - only arriving does."""
	if ready_panel == null:
		return
	if state != State.WAITING:
		ready_panel.set("said_ready", false)
		ready_panel.visible = false
		return
	if not gate_open and bool(ready_panel.call("all_ready")):
		open_gate()
	ready_panel.visible = not gate_open
	if gate_open:
		return
	var door: Node = get_node_or_null(door_path)
	if door != null and door.has_method("lock") and not bool(door.get("locked")):
		door.call("lock", true)


func _set_door(open: bool) -> void:
	door_open = open
	var door: Node = get_node_or_null(door_path)
	if door == null:
		return
	if open:
		if door.has_method("hold"):
			door.call("hold", true)
	elif door.has_method("lock"):
		door.call("lock", state == State.RUNNING)
	if leading() and party != null:
		party.call("line_now")


func start() -> void:
	"""The player has stepped through the door (alone), or the party's
	countdown is over: the clock starts and the door shuts behind them."""
	if state == State.RUNNING or testing:
		return
	var counted: bool = state == State.COUNTDOWN
	if not counted:
		_clear_arena()
	# NOBODY CAME THROUGH: the countdown ran out with the party all back in the
	# corridor. No run.
	if counted and shared() and not my_in and int(party.call("others_in")) == 0:
		state = State.WAITING
		_set_door(false)
		return
	state = State.RUNNING
	elapsed = 0.0
	stage = 0
	_spawn_owed = 0.0
	busy = false
	_frame_ms = 0.0
	_busy_for = 0.0
	_calm_for = 0.0
	_last_frame_usec = 0
	_elite_left = elite_gap(1)
	_grace_left = START_GRACE
	players = int(party.call("members")) if party != null and shared() else 1
	swarm.set("slain", 0)
	swarm.set("my_slain", 0)
	# SLIMES MERGE (0.177.0): a run alone, and (0.190.0) a party that merges
	# as one (_merge_as_party()).
	swarm.set("merging", not shared() or bool(party.call("shares_merges")))
	_merge_as_party()
	_set_door(false)
	_enter_stage(1)
	Audio.play("teleport")


func _merge_as_party() -> void:
	"""SLIMES MERGE IN A PARTY (0.190.0, swarm.gd): alone, the swarm merges
	as it always has. In a party it merges only while every game here makes
	the leader's merges (endlessparty.gd shares_merges()) - and only the
	leader's copy decides them; the others make what it tells. Somebody from
	before comes in, and nobody merges until they go, as before 0.190.0 (a
	big one already made stays, and falls as it is hit)."""
	if swarm == null:
		return
	if not shared():
		swarm.set("shared_merges", false)
		swarm.set("merge_decides", true)
		return
	var as_one: bool = bool(party.call("shares_merges"))
	if bool(swarm.get("merging")) != as_one:
		swarm.set("merging", as_one)
	swarm.set("shared_merges", as_one)
	swarm.set("merge_decides", leading())


func take_over() -> void:
	"""The party's leader left and this game is next in line: the run carries
	on from where it stands, run from here now."""
	(swarm as Node).call("rebuild_free")
	_grace_left = START_GRACE
	_spawn_owed = 0.0
	_elite_left = minf(_elite_left, elite_gap(stage))


func _enter_stage(number: int) -> void:
	stage = number
	var land: int = land_of(stage)
	if leading() and shared():
		# The party as it is now: one who came in late counts from here.
		players = maxi(players, int(party.call("members")))
	swarm.set("element", land)
	swarm.set("max_hp", stage_health(stage) * party_health(players))
	swarm.set("speed", stage_speed(stage))
	swarm.set("touch_damage", stage_touch(stage))
	swarm.set("touch_effect", touch_effect_for(land))
	floor_goal = floor_tint_for(land)
	_spike_left = SPIKE_FIRST
	if _hud != null:
		_hud.call("announce", "Stage %d  ·  %s" % [stage, LAND_NAMES.get(land, "?")], str(LAND_FELT.get(land, "")))
	if not leading():
		return
	if stage % BOSS_EVERY == 0:
		_bring(_boss_scene(stage), party_boss(players))
	# NO DOOR AT A NEW STAGE (0.97.1): it opened DOOR_OPEN_SECONDS (3) at each
	# one so the late and the fallen could walk back in. The owner: no way
	# back - the fallen wait by the chest for the party to fall.


func warm_examples() -> PackedStringArray:
	"""Every land's elites, for examplewarm.gd: each drawn once as the Endless
	arrives, so a wave's first elite of a kind builds nothing mid-fight. The
	horde is a MultiMesh (shaderwarm.gd); bosses are left out there."""
	var out := PackedStringArray()
	for land in ELITES:
		for scene_name in ELITES[land]:
			var path: String = "res://scene/enemy/%s.tscn" % scene_name
			if not out.has(path):
				out.append(path)
	return out


func _elite_scene(stage_number: int, nth: int) -> String:
	var kinds: Array = ELITES.get(land_of(stage_number), ["lightsprite"])
	return "res://scene/enemy/%s.tscn" % kinds[(stage_number + nth) % kinds.size()]


func _boss_scene(stage_number: int) -> String:
	return "res://scene/enemy/%s.tscn" % BOSSES.get(land_of(stage_number), "lightboss")


func _bring(path: String, health_scale: float = 1.0) -> void:
	"""A real monster into the arena, at an edge away from the players, after
	them from the start (its notice and leash are the arena's size). In a
	party it is shared like any monster (monstersync.gd); a boss's health is
	`health_scale` times its own."""
	var packed: PackedScene = load(path) as PackedScene
	var container: Node = get_parent().get_node_or_null("ysortworld/enemies")
	if packed == null or container == null:
		return
	var avoid: PackedVector2Array = _avoid_points()
	var spot: Vector2 = Vector2.INF
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	spot = swarm.call("_edge_spot_from", rng, avoid)
	if spot == Vector2.INF:
		return
	var monster := packed.instantiate() as Node2D
	monster.set_meta(RUN_MARK, true)
	var far: float = arena_rect.size.length()
	if "notice_range" in monster:
		monster.set("notice_range", far)
	if "leash_range" in monster:
		monster.set("leash_range", far)
	# Before add_child(): BaseEnemy._ready() reads its spot as home.
	monster.position = spot
	container.add_child(monster)
	monster.global_position = spot
	monster.reset_physics_interpolation()
	if "spawn_position" in monster:
		monster.set("spawn_position", spot)
	if health_scale > 1.0 and "max_hp" in monster:
		var most: int = roundi(float(monster.get("max_hp")) * health_scale)
		monster.set("max_hp", most)
		monster.set("hp", most)
		if monster.has_method("_refresh_health_display"):
			monster.call("_refresh_health_display")
	_extras.append(monster)


# =============================================================================
# A FALL
# =============================================================================

func knock_out(player: Node) -> bool:
	"""Player.take_damage(), on the blow that would kill: in the Endless, the
	player wakes in the corridor by the chest on 1 health, and in a run the
	run is over. Off the map, false - the ordinary death goes ahead.

	IN EVERY STATE, AND THE EFFECTS GO (0.94.1). The owner: "i died wen back
	into the minigame to find no loot". Only a blow in a run was caught, and
	a fall left a burn on (statuseffects.gd: three seconds, a tick every
	half): once the run was over its next tick on 1 health was a death - to
	town, and the next Go empties the chest. Now nothing in the Endless
	kills, and a fall clears every effect."""
	if player == null or not (player is Node2D):
		return false
	var body := player as Node2D
	if not arena_rect.grow(32.0).has_point(body.global_position):
		return false
	player.set("hp", 1)
	var effects: Node = StatusEffects.of(player)
	if effects != null and effects.has_method("clear_all"):
		effects.call("clear_all")
	body.global_position = wake_for()
	body.reset_physics_interpolation()
	if body.has_method("snap_camera"):
		body.call("snap_camera")
	if state != State.RUNNING:
		return true
	my_in = false
	if shared():
		# A PARTY GOES ON while anybody is in: back through the door at the
		# next stage.
		if _hud != null:
			_hud.call("announce", "You fell")
		if leading() and int(party.call("others_in")) == 0:
			_end_run()
		return true
	_end_run()
	return true


func wake_for() -> Vector2:
	"""Where this game's player wakes from a fall, by the chest: wake_spot
	alone; in a party, one of WAKE_SPOTS by its account, so two who fell are
	not drawn on top of each other."""
	if not shared():
		return wake_spot
	var me: int = int(party.get("link").call("my_id")) if party.get("link") != null else 0
	return wake_spot + (WAKE_SPOTS[posmod(me, WAKE_SPOTS.size())] as Vector2)


func _end_run() -> void:
	var was_party: bool = shared()
	state = State.OVER
	best = maxf(best, elapsed)
	door_open = false
	if was_party:
		_last_result = "The party lasted %s  ·  stage %d  ·  %s slain  ·  %s yours" % [clock_text(elapsed), stage,
			GameConstants.commas(int(swarm.get("slain"))), GameConstants.commas(int(swarm.get("my_slain")))]
	else:
		_last_result = "You lasted %s  ·  stage %d  ·  %s slain" % [clock_text(elapsed), stage,
			GameConstants.commas(int(swarm.get("slain")))]
	if _hud != null:
		_hud.call("show_result", _last_result, clock_text(best))
	_send_time(elapsed)
	# The shooters and what they fired go now (0.119.2, "when minigame ends
	# bullets fly randomly"): the swarm stays as it was for CLEAR_AFTER, but
	# an elite left standing went on firing at nobody.
	_free_extras()
	BulletZone.clear_enemy_shots(self)
	_clear_left = CLEAR_AFTER
	if was_party and leading():
		party.call("line_now")


func _send_time(held: float) -> void:
	"""The run's time to the server, which keeps the best (0.169.0). Not
	awaited by _end_run(): nothing waits on the answer. A party's run is the
	party's time, each player's own Go."""
	if held < 1.0 or testing:
		return
	if not best_post.is_valid() and not Api.is_logged_in():
		return
	var body: Dictionary = {"game": BEST_GAME, "seconds": int(held)}
	if best_post.is_valid():
		await best_post.call("/api/minigames/best", body)
	else:
		await Api.post("/api/minigames/best", body, 6.0)


func _free_extras() -> void:
	for monster in _extras:
		if is_instance_valid(monster):
			(monster as Node).queue_free()
	_extras.clear()
	_elite_queue.clear()


func _clear_arena() -> void:
	_clear_left = -1.0
	swarm.call("clear")
	_free_extras()
	BulletZone.clear_enemy_shots(self)
	var door: Node = get_node_or_null(door_path)
	if door != null and door.has_method("lock"):
		door.call("lock", false)
	door_open = false
	if state == State.OVER:
		state = State.WAITING
		if leading() and party != null:
			party.call("line_now")


# =============================================================================
# THE PARTY'S LINE (endlessparty.gd)
# =============================================================================

func line() -> Array:
	"""(Leader.) The run as one line of whole numbers: state, clock (ms),
	stage, countdown (ms), door held open, players it is scaled for, the
	party's kills, how many are in."""
	var in_now: int = (1 if my_in else 0) + (int(party.call("others_in")) if party != null else 0)
	return [state, roundi(elapsed * 1000.0), stage, roundi(countdown_left * 1000.0), 1 if door_open else 0,
		players, int(swarm.get("slain")), in_now]


func follow_line(numbers: Array) -> void:
	"""(Not leading.) The leader's line: this game's run follows it."""
	if numbers.size() < 8:
		return
	var said: int = int(numbers[0])
	var clock: float = float(numbers[1]) / 1000.0
	players = maxi(1, int(numbers[5]))
	party_slain = int(numbers[6])
	party_in = int(numbers[7])
	match said:
		State.WAITING:
			if state == State.OVER or state == State.COUNTDOWN or state == State.RUNNING:
				_clear_arena()
				state = State.WAITING
		State.COUNTDOWN:
			if state != State.COUNTDOWN:
				if state != State.WAITING:
					_clear_arena()
				state = State.COUNTDOWN
			countdown_left = float(numbers[3]) / 1000.0
		State.RUNNING:
			if state != State.RUNNING:
				if state == State.OVER:
					_clear_arena()
				state = State.RUNNING
				stage = 0
				swarm.set("slain", 0)
				swarm.set("my_slain", 0)
				elapsed = clock
				Audio.play("teleport")
				# JOINED PART-WAY (this game missed the start, or thought the
				# run over): the slimes born so far are the leader's to send.
				if clock > 1.0 and party != null:
					party.call("ask_everything")
				# AND THE DOOR SHUTS (0.189.1): one who walks in late waits
				# for the next run (0.97.1). Only a countdown seen here locked
				# it - the line's "held" goes 1 to 0 - so a game that came in
				# part-way kept its door open.
				_set_door(false)
			if absf(elapsed - clock) > 0.5:
				elapsed = clock
			if int(numbers[2]) != stage and int(numbers[2]) >= 1:
				_enter_stage(int(numbers[2]))
		State.OVER:
			if state == State.RUNNING:
				elapsed = clock
				_end_run()
	var held: bool = int(numbers[4]) == 1
	if held != door_open:
		_set_door(held)


func follow_everything(numbers: Array, slimes: PackedInt32Array) -> void:
	"""(A game that walked in.) The leader's line and every slime as they
	stand."""
	follow_line(numbers)
	if state == State.RUNNING or state == State.COUNTDOWN:
		swarm.call("import_alive", slimes)


# The suite's seam: the player this run is about, instead of the "player"
# group's (two runs in one tree, each its own game).
var player_override: Node2D = null
# READY FIRST (0.161.0): the panel, whether the gate is open, and the suite's
# switch.
var ready_panel: CanvasLayer = null
var gate_open: bool = false
var asks_ready: bool = true


func _player() -> Node2D:
	if player_override != null:
		return player_override if is_instance_valid(player_override) else null
	return get_tree().get_first_node_in_group(&"player") as Node2D if is_inside_tree() else null


func result_line() -> String:
	return _last_result
