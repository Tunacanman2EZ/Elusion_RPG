# forgerun.gd - THE FORGE (step 1; everyone's since 0.158.0): the
# tank's minigame, as the Healer's Run is the healer's, the Stand the mage's
# and the Descent the warrior's - but open to every class, the tank getting
# the most from it. A volcano; the lava always wins; the score is how long.
#
# THE OWNER'S STORY: "the tank lived generations making armor but eventually
# fate decided the lava would rise and the master smith fell with his own
# creations in a rough life cycle where life is temporary one day his armor
# will be a lagacy for the next person". And the rules he set: "lava should
# fill like slices of pie preventing lava from spilling into that tiny circle"
# (the tank's light, standing on the anvil), "enemies spawn close and closer",
# "i need players to catch on fire and tanks gear just turns a little red",
# "everyone dies but time can be added to set a highscore", "as the map gets
# smaller enemies flood", and "open to any class but the tank benefits the
# most do to the armor he wears this is his world".
#
# THE ISLAND (scene/forge.tscn, written by buildforge.gd from the MAP
# numbers below): a disc of floor in a ring of lava, the anvil in the middle.
# The lava lies under the whole island too, so a slice floods by its floor
# being taken away. Only lava that meets floor bubbles (BUBBLING, the town's
# animated tile); the rest is its first frame, still (STILL) - the owner:
# "the lava is graphics heavy so i need to use it wisely".
#
#   WAITING    stand at the anvil (START_REACH) for START_HOLD to light it.
#   COUNTDOWN  COUNTDOWN_SECONDS, then the clock starts.
#   RUNNING    heat fills (fill_seconds(), quicker each flood); from WARN_AT
#              the next slice glows and the falls pour twice as fast; full,
#              the slice floods (FLOOD_SECONDS, rim to the light), and heat
#              starts again. ORDER is opposite slices in turn. Once all
#              SLICES are gone, THE VOLCANO ERUPTS (below): rocks on
#              glowing circles, faster and more, until they fall.
#
# THE LIGHT THE LAVA NEVER ENTERS: SAFE_TANK (294 px - the tank's own light,
# playerlight.tscn's 256 px glow at texture_scale 2.3, round the anvil) when
# the player is a tank, SAFE_OTHER (210 px, the anvil's own glow) otherwise.
# The anvil's glow is sized to it.
#
# FIRE (0.121.0: every class): out of wading time (THE ANVIL'S GEAR, below),
# anyone in the lava catches fire - LAVA_BURN of their health a tick through
# Player.take_damage() as fire, and the effects' burn, drawn as flames on them
# (Flames). The tank burns too now, but fire bites him less: in the Forge his
# fire hits land at TANK_FIRE (hit_scale(), asked by Player.damage_taken()) -
# the owner: "His armour repels fire, so fire sprites and lava splash do less
# to him". His gear still turns red (TANK_RED, more in the lava and as the
# heat climbs).
#
# THE ANVIL'S GEAR (0.121.0). The owner's rules: "He wades lava longest. Every
# class burns in lava, but each forged piece buys the tank about twice as much
# wading time as anyone else", "He forges fastest. Anyone can work the anvil,
# but the tank's swings count fully and other classes' count for less", then
# "lets add the gear to make the minigame funner". Stand still at the anvil
# (FORGE_REACH) holding the interact key and the hammer swings (a spark every
# HAMMER_EVERY): piece_seconds() - PIECE_TANK for the tank, PIECE_OTHER for
# anyone else - forges the next of PIECES, in-run only. Each piece is
# WADE_TANK (tank) or WADE_OTHER seconds in the lava before the fire starts:
# wade_left drains while you stand in it and comes back WADE_REFILL a second
# on the floor. The hammer cannot fight - the sprites keep coming.
#
# THE VOLCANO ERUPTS (0.121.0). The owner: "no point in the fire damage at
# the end we need the screen to start shaking and we can use the giant meteor
# impact to simulate the volcano erupting". With every slice gone the light is
# the only floor; the volcano throws rocks - the mage's meteor, ERUPT_SCALE
# times as big, a picture that hits nothing itself - each onto a glowing
# circle ERUPT_WARN before it lands. Landing within ERUPT_RADIUS is
# erupt_hit() of your health as fire, more with every rock fallen; half are
# thrown at where you stand (ERUPT_AIMED); a volley grows by a rock every
# ERUPT_MORE_EVERY seconds and the gap shortens to ERUPT_FASTEST, so
# everyone falls in the end. The screen rumbles from the last flood
# (RUMBLE_*) and jolts at each impact near you (IMPACT_SHAKE). Wading time is
# how you step out of the light to dodge.
#
# THE ISLAND IS WIPED (0.122.0). The owner, of the rain: "amaing we need the
# giant impact to wipe the field at the end the meteors were awesome", "you
# know the field wipe on mages minigame" - the Stand's star. FINALE_AT into
# the volcano it throws its heart: FINALE_FALL before, a shadow spreads out
# from the anvil over the whole island (Marks, finale_shadow()), a giant rock
# comes down out of the sky onto the anvil - drawn on the screen itself by
# forgehud.gd (heart_at()), so it is seen at any zoom - the rain and the fire
# sprites stop (RAIN_STOPS), and the ground shakes harder; on landing a fire blast on the anvil and on every fire sprite
# (gone with it, paying nothing), a white flash (forgehud.gd flash()) and the
# hardest jolt (FINALE_SHAKE); FINALE_HOLD later the run is over for everyone
# still standing - knock_out(), "The volcano took the island at ...". The
# rain's ramp still takes the unlucky sooner; the heart takes the rest.
#
# THE FIRE SPRITES step out of the lava's edges (edge_spot(): the rim of an
# open slice, the light's rim of a flooded one, the sides where the two meet,
# by length) - so each flood brings them closer to the anvil - more often and
# more at once with every flood (spawn_gap(), alive_cap()). They carry the
# run's MARK (0.160.0): no ordinary kill, never respawned, numbered and
# shared with the server's books, so each one's loot into a chest is backed
# by the server's own count of the fight.
#
# THE TANK'S WALKWAYS (the owner: "what if the tanks aura can push back lava
# only where he is standing to create safe walkways for the team"): while a
# tank's aura is on, the lava inside its ring (the aura's own ellipse,
# aura_ellipse()) is island again - the floor's own tiles laid back - and
# stays so WALK_LINGER after the ring has moved on, then melts. A walkway is
# no lava for anyone (in_lava()), and no fire sprite steps out of one. The
# aura's mana is what it costs.
#
# ICE ESSENCE (the art pack's iceessence.png): one at a time, out in an open
# slice, never in the one about to flood; walk over it and the heat drops by
# ESSENCE_COOL of a fill - time added.
#
# A FALL IS NOT A DEATH (as in the Endless and the Descent):
# Player.take_damage() asks knock_out() first - you wake beside the anvil on
# 1 health, every effect cleared, and the run is over: "The forge held 4:12".
#
# THE FORGE TOGETHER (0.160.0, forgeparty.gd, `party`): a party has an island
# of its own, and one run on it. The game leading the room runs the heat, the
# floods, the ice essence and the fire sprites (shared by monstersync.gd);
# the others follow its line (follow_line()) - the same island sinking the
# same way, the same essence, the same volcano clock - with their own fire,
# wading, forging and rocks, aimed at their own player. Anybody lights the
# forge ("go"). A fall in a party is DOWN, not over: you wait by the anvil,
# see-through, nothing lands on you and your blows pay nothing
# (Player.down_in_run), and the run goes on while anybody stands; the
# leader ends it when everyone is down. The light round the anvil is a
# tank's when the party has a tank (party_safe()), and every tank's aura
# lays walkways on every screen. Scaled by how many started (PARTY_CROWD,
# PARTY_HEALTH, the Endless's table); the server holds the kills to
# schedule() at PARTY_MOST.
#
# THE SMITH'S STORY (0.123.0): the owner's, above, told in the game's story
# screen (StoryScreen) the first time a character arrives on the island
# (field.gd story_seen(), key STORY_KEY) - only in the real area, never on a
# suite's stand-in island (player_override, not the current scene).
#
# WHAT IT PAYS: since 0.120.0, every fire sprite's loot into your chest (the
# server's pets and mythics ten times rarer here since 0.121.0). The legacy
# armour and the high-score board are the next steps.
extends Node

const StatusEffects := preload("res://src/characters/statuseffects.gd")
const SceneWarmer := preload("res://src/systems/scenewarmer.gd")
const SpawnBudget := preload("res://src/systems/spawnbudget.gd")
# The island and its lava in chunks (0.176.0, groundchunks.gd): every edit to
# them goes through its put() and erase().
const GroundChunks := preload("res://src/world/groundchunks.gd")
# THE SLICES SORTED AHEAD (0.152.0): cells a frame while the floor is
# sorted into its slices (_step_scan()).
const SCAN_A_FRAME := 1500
# furthest_first()'s keys: a distance in millionths of a pixel (2^20), then
# a slice's place for each of up to INDEX_SPAN entries.
const KEY_SCALE := 1048576.0
const INDEX_SPAN := 65536

enum State { WAITING, COUNTDOWN, RUNNING }

# ---- THE MAP (buildforge.gd writes the island from these) --------------------
const CENTRE := Vector2(1280, 1280)
# The anvil's face over its feet, where the hammer's sparks fly from: Ahvassa's
# anvil on its stump (0.175.1, the owner: "replace anvil in tanks run with this
# new 1") stands 33 px tall, its face at the top.
const ANVIL_FACE := Vector2(0, -27)
const RADIUS := 960.0
const BAND := 192.0
const TILE := 16
const LAVA_TILE := 32
const LAVA_CELL := Vector2i(0, 5)
const BUBBLING := 0
const STILL := 1
# How near floor a lava cell's middle may be and still bubble.
const BUBBLE_REACH := 40.0

# ---- THE PIE ------------------------------------------------------------------
const SLICES := 8
# Slice k is centred on k eighths of a turn clockwise from north.
const SLICE_NAMES := ["north", "north-east", "east", "south-east", "south", "south-west", "west", "north-west"]
# Opposite slices in turn: lanes on every side, the harder way.
const ORDER := [0, 4, 2, 6, 1, 5, 3, 7]
const SAFE_TANK := 294.0
const SAFE_OTHER := 210.0
const TANK_CLASS := "tank"

# ---- STARTING -----------------------------------------------------------------
const START_REACH := 56.0
const START_HOLD := 1.0
# READY FIRST (0.161.0, readypanel.gd; the owner: "lets fix the other
# minigames with the same idea", the full Ready panel - "the door or anvil
# opens only once all are ready"). Waiting, the panel is up and the anvil
# will not light; Start alone, or everyone here Ready (forgeparty.gd
# ready_of(), the fourth number of each "me"), opens the gate (gate_open):
# the panel goes and the anvil lights as it did. ONLY ON THE WAY IN
# (0.176.6): it asked again after every run, and covered the island just as
# the run ended - the owner, "fix forge panel", as the Endless's was fixed in
# 0.176.4. The gate stays open; to go again, stand at the anvil.
# `asks_ready` false is the suite's way to play as before.
const READY_SUBTITLE := "The lava always wins. Hold the island as long as you can."
const READY_KEYS := ["Heat", "Lava", "Gear", "Sprites", "The light", "The end", "Start"]
const READY_LINES := [
	"The heat fills, then a slice of the island floods - quicker each time.",
	"Out of wading time, anyone in the lava catches fire.",
	"Hold interact at the anvil to forge armour: each piece buys wading time.",
	"Fire sprites keep coming - every one you slay pays into your chest.",
	"The lava never takes the light round the anvil - the tank's is wider.",
	"With every slice gone the volcano erupts. The score is how long you last.",
	"Then stand at the anvil a moment to light the forge.",
]
const COUNTDOWN_SECONDS := 3.0

# ---- THE HEAT -----------------------------------------------------------------
const HEAT_SECONDS := 40.0
const HEAT_QUICKER := 0.9
const HEAT_FASTEST := 18.0
const WARN_AT := 0.8
const FLOOD_SECONDS := 2.5
# A repaint of the bubbling cells at the front every this much, not every frame.
const FRONT_REPAINT := 0.1
const FALLS_PER_FLOOD := 0.12
const FALLS_WARNING := 2.0

# ---- FIRE ---------------------------------------------------------------------
const BURN_TICK := 0.5
const LAVA_BURN := 0.12
const TANK_RED := Color(1.0, 0.5, 0.42)

# ---- THE FIRE SPRITES ---------------------------------------------------------
# THE RUN'S MARK (0.160.0; it was the stress test's): numbered and shared
# with the server's books like the Endless's elites (endlessrun.gd RUN_MARK) -
# still no ordinary kill (BaseEnemy.get_enemy_id()), no respawn, no swell -
# so the server counts every fight and can back a chest kill with it
# (ELUSION_FORGE_RECEIPTS). The server seats the Forge a room per account.
const MARK := &"run_extra"
const SPRITE := "firesprite"
const NOTICE := 2600.0
const SPAWN_EVERY := 3.0
const SPAWN_QUICKER := 0.8
const SPAWN_FASTEST := 0.5
const ALIVE_FIRST := 10
const ALIVE_PER_FLOOD := 5
const HEALTH_PER_FLOOD := 0.15
const SPAWN_CLEAR := 110.0
# How far into the lava past an edge a sprite steps out.
const EDGE_IN := 22.0

# ---- WHAT IT PAYS (0.120.0) ---------------------------------------------------
# The owner, 4 Nov: "Rewards + daily wait". Go asks the server, once a day as
# the Endless (minigamescard.gd). Every fire sprite slain pays its own loot -
# no XP - into this character's chest by the arrival (the Endless's chest,
# endlesschest.gd, for CHEST_GAME): it carries CHEST_META, so BaseEnemy._die()
# sends it to Combat.report_endless_kill() and POST /api/minigames/kill, and
# the server holds the kills to schedule(). It carries the run's MARK (0.160.0,
# the stress test's until then): no ordinary kill, numbered for the server's
# books, so a kill can be held to the books' own count. And each run's time goes
# to POST /api/minigames/best (best_post), which keeps the best.
const CHEST_GAME := "forge"
const CHEST_META := &"chest_game"
const ChestScript := preload("res://src/world/endless/endlesschest.gd")
# ---- THE FORGE TOGETHER (0.160.0) ---------------------------------------------
const PartyScript := preload("res://src/world/forge/forgeparty.gd")
const ReadyPanel := preload("res://src/ui/minigames/readypanel.gd")
const PARTY_MOST := 4
# By how many started the run, 0 to 4 (the Endless's party_crowd() and
# party_health()): more sprites alive and at once, and each stronger.
const PARTY_CROWD := [1.0, 1.0, 1.5, 2.0, 2.5]
const PARTY_HEALTH := [1.0, 1.0, 1.2, 1.4, 1.6]
# A player down in a party run: see-through, waiting by the anvil.
const OUT_ALPHA := 0.4
# The leader's line: fourteen whole numbers (line()).
const LINE_LENGTH := 14
# Beside the arrival, in the light.
const CHEST_SPOT := CENTRE + Vector2(72, 124)
# The volcano as the server believes it: this long, and everybody has fallen.
const VOLCANO_BELIEVED := 60
# The chest's arrow shows to a player this near the anvil while no run is on.
const CHEST_BECKON := Rect2(CENTRE - Vector2(320, 320), Vector2(640, 640))

# ---- THE TANK'S WALKWAYS ------------------------------------------------------
const WALK_LINGER := 3.0
const WALK_REPAINT := 0.1
# The aura's ellipse when it cannot be read off the tank (tank.tscn: a capsule
# 42.3 round and 147.6 long, laid on its side, centred on his feet - his
# soles, 18 px over his origin - since 0.182.0).
const AURA_HALF := Vector2(73.8, 42.3)
const AURA_OFFSET := Vector2(-0.5, -18.0)

# ---- THE SMITH'S STORY (0.123.0) ----------------------------------------------
const Field := preload("res://src/world/field.gd")
const STORY_KEY := "#smith"
const STORY := [
	"For generations the tank lived in the depths of fire, a master smith forging armour at his anvil.",
	"But fate decided the lava would rise.",
	"The master smith fell with his own creations - a rough cycle, where life is temporary.",
	"One day his armour will be a legacy for the next smith. Hold the forge as long as you can.",
]

# ---- THE ANVIL'S GEAR (0.121.0) ----------------------------------------------
const FORGE_REACH := 56.0
const PIECES := ["helm", "chestplate", "gauntlets", "greaves", "boots"]
const PIECE_TANK := 6.0
const PIECE_OTHER := 12.0
const HAMMER_EVERY := 0.4
# Faster than this (px/s) is walking, not hammering.
const STILL_SPEED := 12.0
const WADE_TANK := 8.0
const WADE_OTHER := 4.0
const WADE_REFILL := 2.0
# The tank's fire hits in the Forge.
const TANK_FIRE := 0.6

# ---- THE VOLCANO ERUPTS (0.121.0) ---------------------------------------------
const MeteorScene := preload("res://scene/projectiles/meteor.tscn")
const ERUPT_FIRST := 1.0
const ERUPT_GAP := 1.6
const ERUPT_QUICKER := 0.94
const ERUPT_FASTEST := 0.35
const ERUPT_WARN := 1.2
# The danger circle is the giant meteor's own hit: meteor.gd's HIT_RADIUS (44)
# at ERUPT_SCALE - its ring of fire is drawn that size, so what glows is what
# hits.
const ERUPT_SCALE := 1.8
const ERUPT_RADIUS := 79.0
const ERUPT_HIT := 0.5
const ERUPT_HIT_STEP := 0.02
const ERUPT_AIMED := 0.5
const ERUPT_AIM_SPREAD := 40.0
const ERUPT_MORE_EVERY := 15.0
# Rocks fall on the light and this far past it, over the lava.
const ERUPT_PAST := 60.0
const RUMBLE_EVERY := 0.2
const RUMBLE_PX := 1.0
const RUMBLE_GROW := 0.05
const RUMBLE_MOST := 3.0
const IMPACT_NEAR := 220.0
const IMPACT_SHAKE := Vector2(7.0, 0.45)

# ---- THE ISLAND IS WIPED (0.122.0) --------------------------------------------
const FINALE_AT := 45.0
const FINALE_FALL := 3.0
const FINALE_HOLD := 1.6
const RAIN_STOPS := 1.0
# Where the heart lands, over the anvil (forgehud.gd draws its fall).
const FINALE_LAND := Vector2(0.0, -20.0)
# Its shadow on the island, growing from FINALE_SHADOW_FROM, and the afterglow.
const FINALE_SHADOW_FROM := 80.0
const FINALE_SHADOW := 900.0
const FINALE_AFTERGLOW := 1.6
const FINALE_RUMBLE := 6.0
const FINALE_SHAKE := Vector2(14.0, 1.2)
const FINALE_BLAST := 180.0
const SKY_Z := 30

# ---- ICE ESSENCE --------------------------------------------------------------
const ESSENCE_ART := "res://art/pack/materials/iceessence.png"
const ESSENCE_FIRST := 10.0
const ESSENCE_EVERY := 16.0
const ESSENCE_LIFE := 14.0
const ESSENCE_COOL := 0.3
const ESSENCE_REACH := 26.0
# Never nearer the anvil than this share of the radius.
const ESSENCE_NEAR := 0.5
# (Following, 0.160.0.) The leader's essence lies until its line says it is gone.
const ESSENCE_FOLLOWED := 9999.0

@export var entry_spot: Vector2 = CENTRE + Vector2(0, 110)

var state: int = State.WAITING
var elapsed: float = 0.0
var heat: float = 0.0
var floods: int = 0
var flooded: Dictionary = {}
var flooding: int = -1
var front: float = RADIUS
var safe: float = SAFE_OTHER
var slain: int = 0
var essences: int = 0
var best: float = 0.0
var last_result: String = ""
var monsters: Array = []
var hud: Node = null
# THE SUITE'S SEAMS: the player and the class, standing in for the real ones.
var player_override: Node2D = null
var class_override: String = ""
# The chest (0.120.0), and where a run's time is sent - Api.post in the game,
# a stand-in in the suite.
var chest: Node2D = null
var best_post: Callable = Callable()
# The server's word on the best, after the last run's time was sent.
var server_best: int = 0

var _rng := RandomNumberGenerator.new()
var _hold: float = 0.0
var _count: float = 0.0
var _burn_clock: float = 0.0
var _spawn_clock: float = 0.0
var _essence: Node2D = null
var _essence_clock: float = 0.0
var _ground: TileMapLayer = null
var _lava: TileMapLayer = null
var _ground_saved: Dictionary = {}
var _flood_floor: Array = []
var _flood_lava: Array = []
# THE SLICES SORTED AHEAD (0.152.0). A slice's flood began by going through
# every floor and lava cell of the island (15,000) and sorting its own - in
# one frame, 17 ms in the container (zz/mgbench). Now the island is gone
# through once, SCAN_A_FRAME cells a frame from the start, into each slice's
# floor ([distance, cell], furthest first) and lava; a flood takes its
# slice's lists, as they stand (a cell already gone is passed over). Before
# that is done a flood goes through the island itself, as it always did.
# The scan also keeps each floor cell as built (`_ground_saved`, for the
# reset) - that copy was 9 ms of the arrival frame in _ready() - and sorts
# its slices with Godot's own sort (furthest_first(), 0.176.0): its last
# frame was 25 ms.
var _scan_cells: Array = []
var _scan_lava: Array = []
var _scan_at: int = 0
var _slice_floor: Array = []
var _slice_lava: Array = []
var scanned: bool = false
# Fire sprites still to come from this group, a few a frame (spawnbudget.gd).
var _spawns_owed: int = 0
var _front_clock: float = 0.0
var _marks: Node2D = null
var _reddened: CanvasItem = null
var _falls_speed: float = -1.0
# Walkway cells (16 px floor cells) and the run time each melts at.
var _cooled: Dictionary = {}
var _walk_clock: float = 0.0
# THE ANVIL'S GEAR: pieces forged this run, the hammer's progress on the next
# (seconds), and the wading time left.
var pieces: int = 0
var forging: float = 0.0
var wade_left: float = 0.0
# -1 reads the interact key; 0 or 1 is a test's hand on it.
var hammer_override: int = -1
var _hammering: bool = false
var _hammer_clock: float = 0.0
var _sparks: Node2D = null
# THE ERUPTION: how long the volcano has thrown, the rocks in the air
# ({"at", "left", "meteor"}), the next volley's clock, rocks landed.
var volcano_seconds: float = 0.0
var rocks: Array = []
var rocks_fallen: int = 0
var _erupt_clock: float = 0.0
var _rumble_clock: float = 0.0
var _jolt_left: float = 0.0
# THE ISLAND IS WIPED: "" until the heart is thrown, "falling", "landed".
var finale: String = ""
var finale_afterglow: float = 0.0
var _wiped: bool = false
var _sky: Node2D = null

# ---- THE FORGE TOGETHER (0.160.0) ---------------------------------------------
var party: Node = null
# READY FIRST (0.161.0): the panel, whether the gate is open, the suite's
# switch.
var ready_panel: CanvasLayer = null
var gate_open: bool = false
var asks_ready: bool = true
# This run's key, the leader's: lines and "me"s from another run are passed over.
var run_key: int = 0
# How many the run is scaled for: fixed when it starts.
var players: int = 1
# This game's player is down in a party run.
var down: bool = false
# Essences this game's player has walked over this run (its "me").
var took: int = 0
# (Leader.) The others' essences counted so far: id -> took.
var _took_seen: Dictionary = {}
# (Following.) The leader's last line, and where the essence this game took lay.
var _line: Array = []
var _taken_spot: Vector2 = Vector2.INF


func _ready() -> void:
	# MEASURE HERE (0.152.0): the readout's Measure names this minigame.
	add_to_group(&"minigame_run")
	add_to_group(&"forge_run")
	_rng.randomize()
	var area: Node = get_parent()
	if area != null:
		_ground = area.get_node_or_null("ground") as TileMapLayer
		_lava = area.get_node_or_null("lava") as TileMapLayer
	# The island as built is kept as the scan goes through it (_step_scan()),
	# not here: 11,304 cells read in one go were 9-11 ms of the arrival frame.
	_begin_scan()
	# READY BEFORE THEY COME (0.152.0, scenewarmer.gd): the fire sprite,
	# loaded before the forge is lit.
	var warmer: Node = SceneWarmer.add_to(self)
	warmer.set("calm", func() -> bool: return state != State.RUNNING)
	warmer.call("warm", ["res://scene/enemy/%s.tscn" % SPRITE])
	_marks = Marks.new()
	_marks.run = self
	_sparks = Sparks.new()
	_sky = Wipe.new()
	_sky.set("run", self)
	if area != null:
		area.add_child.call_deferred(_marks)
		area.add_child.call_deferred(_sparks)
		area.add_child.call_deferred(_sky)
	hud = (load("res://src/world/forge/forgehud.gd") as GDScript).new()
	hud.set("run", self)
	add_child(hud)
	_size_light()
	# THE CHEST (0.120.0): what the fire sprites paid, kept on the server.
	chest = ChestScript.new()
	chest.name = "forgechest"
	chest.set("game", CHEST_GAME)
	chest.set("empty_words", "Your chest is empty - every fire sprite you slay pays into it.")
	chest.position = CHEST_SPOT
	chest.set("corridor", CHEST_BECKON)
	var props: Node = area.get_node_or_null("ysortworld/interactables") if area != null else null
	if props != null or area != null:
		(props if props != null else area).add_child.call_deferred(chest)
	# ITS ANVIL WORKS, IT DOES NOT CRAFT (0.176.5). The owner: "holding e on
	# anvil opens craft menu". The middle of the island is the town smith's
	# anvil scene (buildforge.gd), and its first press opened the smith window
	# over the forge. Here holding interact is the forge's: lighting it, and
	# the hammer (_step_anvil()).
	var forge_anvil: Node = area.get_node_or_null("ysortworld/props/anvil") if area != null else null
	if forge_anvil != null and "crafts" in forge_anvil:
		forge_anvil.set("crafts", false)
	party = PartyScript.new()
	party.name = "forgeparty"
	party.set("run", self)
	add_child(party)
	if asks_ready:
		ready_panel = ReadyPanel.new()
		ready_panel.name = "readypanel"
		ready_panel.set("title", "The Forge")
		ready_panel.set("subtitle", READY_SUBTITLE)
		ready_panel.set("keys", READY_KEYS)
		ready_panel.set("lines", READY_LINES)
		ready_panel.set("party", party)
		ready_panel.set("ready_of", Callable(party, "ready_of"))
		ready_panel.connect("go_pressed", open_gate)
		add_child(ready_panel)
	_tell_story.call_deferred()


func tells_story() -> bool:
	"""The smith's story is told on the real island only, once a character."""
	if player_override != null or not is_inside_tree() or get_tree().current_scene != get_parent():
		return false
	return not Field.story_seen(Field.story_key() + STORY_KEY)


func _tell_story() -> void:
	if not tells_story():
		return
	Field.mark_story_seen(Field.story_key() + STORY_KEY)
	var screen := StoryScreen.new()
	get_parent().add_child(screen)
	screen.play(STORY, true)


func _exit_tree() -> void:
	_unredden()
	_stand_up()


func _player() -> Node2D:
	if player_override != null:
		return player_override if is_instance_valid(player_override) else null
	return get_tree().get_first_node_in_group(&"player") as Node2D if is_inside_tree() else null


func is_tank() -> bool:
	if class_override != "":
		return class_override == TANK_CLASS
	return str(CharacterData.active_class_id()) == TANK_CLASS


func running() -> bool:
	return state == State.RUNNING


func countdown_left() -> float:
	return _count if state == State.COUNTDOWN else 0.0


func hold_share() -> float:
	return clampf(_hold / START_HOLD, 0.0, 1.0)


func _size_light() -> void:
	safe = party_safe()
	var glow: PointLight2D = get_parent().get_node_or_null("forgeglow") as PointLight2D if get_parent() != null else null
	if glow != null:
		# The glow's texture is 256 px across: its reach is half that, scaled.
		glow.texture_scale = safe / 128.0


# =============================================================================
# THE GEOMETRY
# =============================================================================

static func at_angle(angle: float, r: float) -> Vector2:
	"""A point `r` from the centre, `angle` clockwise from north."""
	return CENTRE + Vector2(sin(angle), -cos(angle)) * r


static func slice_of(at: Vector2) -> int:
	var v: Vector2 = at - CENTRE
	return int(fposmod(atan2(v.x, -v.y) + PI / SLICES, TAU) / (TAU / SLICES)) % SLICES


static func slice_middle(k: int) -> float:
	return k * TAU / SLICES


static func floor_cell_mid(cell: Vector2i) -> Vector2:
	return Vector2(cell.x * TILE + TILE / 2.0, cell.y * TILE + TILE / 2.0)


static func lava_cell_mid(cell: Vector2i) -> Vector2:
	return Vector2(cell.x * LAVA_TILE + LAVA_TILE / 2.0, cell.y * LAVA_TILE + LAVA_TILE / 2.0)


static func lake_cells() -> Array:
	"""Every lava cell: under the whole island and the ring round it."""
	var out: Array = []
	var outer: float = RADIUS + BAND
	var reach: int = int(ceil(outer / LAVA_TILE)) + 1
	var middle := Vector2i(floori(CENTRE.x / LAVA_TILE), floori(CENTRE.y / LAVA_TILE))
	for y in range(-reach, reach + 1):
		for x in range(-reach, reach + 1):
			var cell := middle + Vector2i(x, y)
			if lava_cell_mid(cell).distance_to(CENTRE) <= outer:
				out.append(cell)
	return out


static func floor_at(at: Vector2, gone: Dictionary, light: float, going: int = -1, going_to: float = RADIUS) -> bool:
	"""Is there island under `at`, with the slices in `gone` flooded to the
	light and slice `going` flooded down to `going_to`?"""
	var d: float = at.distance_to(CENTRE)
	if d > RADIUS:
		return false
	if d <= light:
		return true
	var k: int = slice_of(at)
	if gone.has(k):
		return false
	if k == going:
		return d <= going_to
	return true


static func bubbles(cell: Vector2i, gone: Dictionary, light: float, going: int = -1, going_to: float = RADIUS) -> bool:
	"""A lava cell bubbles when it can be seen (not every corner under island)
	and island lies within BUBBLE_REACH of it."""
	var mid: Vector2 = lava_cell_mid(cell)
	var h: float = LAVA_TILE / 2.0 - 1.0
	var covered: bool = true
	for corner in [Vector2(-h, -h), Vector2(h, -h), Vector2(-h, h), Vector2(h, h)]:
		if not floor_at(mid + corner, gone, light, going, going_to):
			covered = false
			break
	if covered:
		return false
	var r: float = BUBBLE_REACH
	var s: float = BUBBLE_REACH * 0.7
	for o in [Vector2.ZERO, Vector2(r, 0), Vector2(-r, 0), Vector2(0, r), Vector2(0, -r),
			Vector2(s, s), Vector2(-s, s), Vector2(s, -s), Vector2(-s, -s)]:
		if floor_at(mid + o, gone, light, going, going_to):
			return true
	return false


func in_lava(at: Vector2) -> bool:
	return at.distance_to(CENTRE) <= RADIUS + BAND + 64.0 \
		and not floor_at(at, flooded, safe, flooding, front) and not walkway_at(at)


func walkway_at(at: Vector2) -> bool:
	return _cooled.has(Vector2i(floori(at.x / TILE), floori(at.y / TILE)))


func next_slice() -> int:
	return int(ORDER[floods]) if floods < SLICES else -1


func warning() -> bool:
	"""The next slice glows and the falls race: heat past WARN_AT, or a flood
	under way."""
	return running() and (flooding >= 0 or (floods < SLICES and heat >= WARN_AT))


func volcano() -> bool:
	"""Every slice gone: the volcano erupts."""
	return running() and floods >= SLICES and flooding < 0


func fill_seconds() -> float:
	return maxf(HEAT_FASTEST, HEAT_SECONDS * pow(HEAT_QUICKER, floods))


func spawn_gap() -> float:
	return maxf(SPAWN_FASTEST, SPAWN_EVERY * pow(SPAWN_QUICKER, floods))


func alive_cap() -> int:
	return roundi((ALIVE_FIRST + ALIVE_PER_FLOOD * floods) * party_scale(PARTY_CROWD, players))


func spawn_count() -> int:
	@warning_ignore("integer_division")
	return ceili((1 + floods / 3) * party_scale(PARTY_CROWD, players))


func health_scale() -> float:
	return (1.0 + HEALTH_PER_FLOOD * floods) * party_scale(PARTY_HEALTH, players)


static func party_scale(table: Array, count: int) -> float:
	return float(table[clampi(count, 0, table.size() - 1)])


# THE SCHEDULE THE SERVER HOLDS A KILL TO (0.120.0). The server cannot see a
# run, so it holds the fire sprites reported since the Go to what this could
# have sent by then (minigames/services.py forge_ceiling()) - AT ITS FASTEST:
# each phase is a flood's heat filling with no ice essence cooling it, and the
# flood itself left out, so the next phase's quicker spawns start sooner than
# they can. Written into gamedata.json by exportgamedata.gd (the scene's name
# turned into its enemy id), so after changing the spawns, the heat or the cap
# alive, re-export and copy the file to the API. _test_the_forge_pays()
# fails when gamedata.json no longer says what this does.
# AT A PARTY OF FOUR (0.160.0), as the Endless's is: the most a run sends.
static func schedule() -> Dictionary:
	var crowd: float = party_scale(PARTY_CROWD, PARTY_MOST)
	var phases: Array = []
	for k in SLICES:
		@warning_ignore("integer_division")
		phases.append({
			"seconds": snappedf(maxf(HEAT_FASTEST, HEAT_SECONDS * pow(HEAT_QUICKER, k)), 0.01),
			"gap": snappedf(maxf(SPAWN_FASTEST, SPAWN_EVERY * pow(SPAWN_QUICKER, k)), 0.001),
			"count": ceili((1 + k / 3) * crowd),
		})
	@warning_ignore("integer_division")
	return {
		"sprite_scenes": [SPRITE],
		"phases": phases,
		"volcano": {"gap": snappedf(maxf(SPAWN_FASTEST, SPAWN_EVERY * pow(SPAWN_QUICKER, SLICES)), 0.001),
			"count": ceili((1 + SLICES / 3) * crowd)},
		"volcano_believed": VOLCANO_BELIEVED,
		"alive_most": roundi((ALIVE_FIRST + ALIVE_PER_FLOOD * SLICES) * crowd),
	}


# =============================================================================
# THE RUN
# =============================================================================

# WHO SPENT IT (0.152.0): this minigame's own frame, timed, so a slow
# frame on the readout names it (PerfOverlay.spend()).
func _process(delta: float) -> void:
	var spent_from: int = Time.get_ticks_usec()
	_timed_process(delta)
	PerfOverlay.spend(&"forge", Time.get_ticks_usec() - spent_from)


func _timed_process(delta: float) -> void:
	_step_scan()
	_lobby()
	match state:
		State.WAITING:
			var player: Node2D = _player()
			if not gate_is_open():
				_hold = 0.0
			elif player != null and player.global_position.distance_to(CENTRE) <= START_REACH:
				_hold += delta
				if _hold >= START_HOLD:
					# A follower's player lights it for the party: the leader
					# starts the countdown, and its line brings it here.
					if following():
						_hold = 0.0
						party.call("ask_go")
					else:
						begin_countdown()
			else:
				_hold = 0.0
		State.COUNTDOWN:
			_count -= delta
			if _count <= 0.0 and not following():
				start_run()
		State.RUNNING:
			var leading: bool = not following()
			elapsed += delta
			if leading:
				_step_heat(delta)
			_step_flood(delta)
			_step_walkways(delta)
			_step_anvil(delta)
			_step_wading(delta)
			_step_fire(delta)
			if leading:
				_step_spawns(delta)
				_step_spawns_owed()
			_step_essence(delta)
			_step_eruption(delta)
			_step_rumble(delta)
			# DOWN, NOT OUT (0.160.0): the leader ends a party's run when
			# everybody is down - or, the party gone, when it is.
			if state == State.RUNNING and leading and down \
					and (not party_on() or bool(party.call("all_down", run_key))):
				end_run()
	_paint_falls()
	_paint_tank()
	_process_chest()
	if _marks != null and is_instance_valid(_marks):
		_marks.queue_redraw()


func begin_countdown() -> void:
	_size_light()
	state = State.COUNTDOWN
	_count = COUNTDOWN_SECONDS
	_hold = 0.0
	run_key = randi_range(1, 1 << 30)
	if party_on():
		party.call("line_now")
	if hud != null:
		hud.call("announce", "The forge is lit", "The lava rises in %d..." % int(COUNTDOWN_SECONDS))


func start_run() -> void:
	players = int(party.call("members")) if party_on() else 1
	if run_key == 0:
		run_key = randi_range(1, 1 << 30)
	_stand_up()
	took = 0
	_took_seen = {}
	_taken_spot = Vector2.INF
	_size_light()
	state = State.RUNNING
	elapsed = 0.0
	heat = 0.0
	floods = 0
	flooded = {}
	flooding = -1
	front = RADIUS
	slain = 0
	essences = 0
	_burn_clock = BURN_TICK
	_spawn_clock = 1.0
	_spawns_owed = 0
	_essence_clock = ESSENCE_FIRST
	pieces = 0
	forging = 0.0
	wade_left = 0.0
	_hammering = false
	volcano_seconds = 0.0
	rocks_fallen = 0
	_erupt_clock = ERUPT_FIRST
	_rumble_clock = 0.0
	_jolt_left = 0.0
	_clear_rocks()
	finale = ""
	finale_afterglow = 0.0
	_wiped = false
	if hud != null:
		hud.call("announce", "Hold the forge", "Hold %s at the anvil to forge armour - it buys time in the lava"
			% ControlsPanel.action_key("interact"))


func _step_heat(delta: float) -> void:
	if floods >= SLICES or flooding >= 0:
		return
	heat = minf(1.0, heat + delta / fill_seconds())
	if heat >= 1.0:
		_flood_next()


func _begin_scan() -> void:
	_scan_cells = _ground.get_used_cells() if _ground != null else []
	_scan_lava = _lava.get_used_cells() if _lava != null else []
	_scan_at = 0
	_slice_floor = []
	_slice_lava = []
	for i in SLICES:
		_slice_floor.append([])
		_slice_lava.append([])
	scanned = false


func _step_scan() -> void:
	"""SCAN_A_FRAME more of the island into its slices (THE SLICES SORTED
	AHEAD)."""
	if scanned:
		return
	var total: int = _scan_cells.size() + _scan_lava.size()
	var stop: int = mini(total, _scan_at + SCAN_A_FRAME)
	var h: float = LAVA_TILE / 2.0
	while _scan_at < stop:
		if _scan_at < _scan_cells.size():
			var cell: Vector2i = _scan_cells[_scan_at]
			_ground_saved[cell] = [_ground.get_cell_source_id(cell), _ground.get_cell_atlas_coords(cell)]
			var mid: Vector2 = floor_cell_mid(cell)
			(_slice_floor[slice_of(mid)] as Array).append([mid.distance_to(CENTRE), cell])
		else:
			var lava_cell: Vector2i = _scan_lava[_scan_at - _scan_cells.size()]
			var lava_mid: Vector2 = lava_cell_mid(lava_cell)
			var touched: Array = [slice_of(lava_mid)]
			for corner in [Vector2(-h, -h), Vector2(h, -h), Vector2(-h, h), Vector2(h, h)]:
				var other: int = slice_of(lava_mid + corner)
				if not touched.has(other):
					touched.append(other)
			for slice in touched:
				(_slice_lava[slice] as Array).append([lava_mid.distance_to(CENTRE), lava_cell])
		_scan_at += 1
	if _scan_at >= total:
		for i in _slice_floor.size():
			_slice_floor[i] = furthest_first(_slice_floor[i])
		_scan_cells = []
		_scan_lava = []
		scanned = true


static func furthest_first(entries: Array) -> Array:
	"""`entries` ([distance, cell]) furthest first, by whole-number keys
	Godot sorts itself: a millionth of a pixel of the distance, then the
	entry's place. A sort_custom of the island's 11,304 cells, a GDScript
	call for each comparison, was a 25 ms frame as the scan ended."""
	var n: int = entries.size()
	if n >= INDEX_SPAN:
		var slow: Array = entries.duplicate()
		slow.sort_custom(func(a, b): return float(a[0]) > float(b[0]))
		return slow
	var keys := PackedInt64Array()
	keys.resize(n)
	for i in n:
		keys[i] = int(float(entries[i][0]) * KEY_SCALE) * INDEX_SPAN + i
	keys.sort()
	var out: Array = []
	out.resize(n)
	for k in n:
		out[n - 1 - k] = entries[keys[k] % INDEX_SPAN]
	return out


func _finish_scan() -> void:
	"""The scan done now, if it is not (the island as built is wanted)."""
	while not scanned:
		_step_scan()


func _flood_next() -> void:
	flooding = next_slice()
	front = RADIUS
	_front_clock = 0.0
	if scanned:
		_flood_floor = []
		for entry in _slice_floor[flooding]:
			if float(entry[0]) > safe and _ground != null and _ground.get_cell_source_id(entry[1]) != -1:
				_flood_floor.append(entry)
		_flood_lava = (_slice_lava[flooding] as Array).duplicate()
		if hud != null:
			hud.call("announce", "The lava rises", "from the %s" % str(SLICE_NAMES[flooding]))
		return
	# The slice's floor, furthest first, taken as the front passes it.
	_flood_floor = []
	if _ground != null:
		for cell in _ground.get_used_cells():
			var mid: Vector2 = floor_cell_mid(cell)
			if slice_of(mid) == flooding and mid.distance_to(CENTRE) > safe:
				_flood_floor.append([mid.distance_to(CENTRE), cell])
	_flood_floor.sort_custom(func(a, b): return float(a[0]) > float(b[0]))
	# The lava cells whose bubbling can change: the slice's own and those
	# straddling its sides.
	_flood_lava = []
	if _lava != null:
		var h: float = LAVA_TILE / 2.0
		for cell in _lava.get_used_cells():
			var mid: Vector2 = lava_cell_mid(cell)
			var touches: bool = slice_of(mid) == flooding
			if not touches:
				for corner in [Vector2(-h, -h), Vector2(h, -h), Vector2(-h, h), Vector2(h, h)]:
					if slice_of(mid + corner) == flooding:
						touches = true
						break
			if touches:
				_flood_lava.append([mid.distance_to(CENTRE), cell])
	if hud != null:
		hud.call("announce", "The lava rises", "from the %s" % str(SLICE_NAMES[flooding]))


func _step_flood(delta: float) -> void:
	if flooding < 0:
		return
	front = maxf(safe, front - (RADIUS - safe) / FLOOD_SECONDS * delta)
	while not _flood_floor.is_empty() and float(_flood_floor[0][0]) > front:
		var entry: Array = _flood_floor.pop_front()
		GroundChunks.erase(_ground, entry[1])
	_front_clock -= delta
	if _front_clock <= 0.0:
		_front_clock = FRONT_REPAINT
		_repaint(_flood_lava, front - 64.0, front + 140.0)
	if front <= safe:
		for entry in _flood_floor:
			GroundChunks.erase(_ground, entry[1])
		_flood_floor = []
		flooded[flooding] = true
		var done: int = flooding
		flooding = -1
		floods += 1
		heat = 0.0
		_repaint(_flood_lava)
		_flood_lava = []
		# An essence lying in the slice is lost to it.
		if _essence != null and is_instance_valid(_essence) and slice_of(_essence.global_position) == done \
				and _essence.global_position.distance_to(CENTRE) > safe:
			_drop_essence()
		if hud != null and floods >= SLICES:
			hud.call("announce", "The volcano erupts", "Watch the glowing circles - the rocks fall faster and faster")


func _repaint(entries: Array, from_d: float = -INF, to_d: float = INF) -> void:
	"""Bubbling or still, as the island now lies, for the cells listed
	([distance, cell]) between from_d and to_d."""
	if _lava == null:
		return
	for entry in entries:
		var d: float = float(entry[0])
		if d < from_d or d > to_d:
			continue
		var cell: Vector2i = entry[1]
		var want: int = BUBBLING if bubbles(cell, flooded, safe, flooding, front) else STILL
		if _lava.get_cell_source_id(cell) != want:
			GroundChunks.put(_lava, cell, want, LAVA_CELL)


func _reset_map() -> void:
	"""The island back as built, and its lava with it."""
	_finish_scan()
	if _ground != null:
		for cell in _cooled:
			if not _ground_saved.has(cell):
				GroundChunks.erase(_ground, cell)
	_cooled = {}
	if _ground != null:
		for cell in _ground_saved:
			if _ground.get_cell_source_id(cell) == -1:
				var saved: Array = _ground_saved[cell]
				GroundChunks.put(_ground, cell, int(saved[0]), saved[1])
	flooded = {}
	flooding = -1
	front = RADIUS
	if _lava != null:
		var all: Array = []
		for cell in _lava.get_used_cells():
			var mid: Vector2 = lava_cell_mid(cell)
			var d: float = mid.distance_to(CENTRE)
			# Only cells near the shore or inside it can have changed.
			if d <= RADIUS + BUBBLE_REACH + LAVA_TILE:
				all.append([d, cell])
		_repaint(all)


# =============================================================================
# THE TANK'S WALKWAYS
# =============================================================================

func aura_ellipse(player: Node2D) -> Array:
	"""[centre, half-width, half-height] of the tank's aura on the floor, read
	off its own shape (a capsule on its side), or AURA_HALF."""
	var half: Vector2 = AURA_HALF
	var offset: Vector2 = AURA_OFFSET
	var shape_node: CollisionShape2D = player.get_node_or_null(^"aura/collisionshape2d") as CollisionShape2D
	if shape_node != null and shape_node.shape is CapsuleShape2D:
		var capsule := shape_node.shape as CapsuleShape2D
		var lying: bool = absf(sin(shape_node.rotation)) > 0.7
		half = Vector2(capsule.height / 2.0, capsule.radius) if lying else Vector2(capsule.radius, capsule.height / 2.0)
		offset = (shape_node.get_parent() as Node2D).position + shape_node.position
	return [player.global_position + offset, half.x, half.y]


func _step_walkways(delta: float) -> void:
	_walk_clock -= delta
	if _walk_clock > 0.0:
		return
	_walk_clock = WALK_REPAINT
	var player: Node2D = _player()
	if player != null and is_tank() and player.get("aura_active") == true:
		_cool(aura_ellipse(player))
	# EVERY TANK'S, ON EVERY SCREEN (0.160.0): a party's tank lit up lays the
	# same walkway here, read off its picture (its class and its ring).
	if party_on():
		for other in party.call("others"):
			if other is Node2D and str(other.get("class_id")) == TANK_CLASS \
					and (other.get("effects") as Array).has("ring"):
				_cool([(other as Node2D).global_position + AURA_OFFSET, AURA_HALF.x, AURA_HALF.y])
	# Melt what the ring has left behind long enough.
	var melted: Array = []
	for cell in _cooled:
		if float(_cooled[cell]) <= elapsed:
			melted.append(cell)
	for cell in melted:
		_cooled.erase(cell)
		if _ground != null and not floor_at(floor_cell_mid(cell), flooded, safe, flooding, front):
			GroundChunks.erase(_ground, cell)


func _cool(ellipse: Array) -> void:
	"""The lava inside the ring laid back as island, for WALK_LINGER more."""
	var mid: Vector2 = ellipse[0]
	var a: float = float(ellipse[1])
	var b: float = float(ellipse[2])
	var lo := Vector2i(floori((mid.x - a) / TILE), floori((mid.y - b) / TILE))
	var hi := Vector2i(floori((mid.x + a) / TILE), floori((mid.y + b) / TILE))
	for y in range(lo.y, hi.y + 1):
		for x in range(lo.x, hi.x + 1):
			var cell := Vector2i(x, y)
			var at: Vector2 = floor_cell_mid(cell)
			var d: Vector2 = at - mid
			if (d.x * d.x) / (a * a) + (d.y * d.y) / (b * b) > 1.0:
				continue
			if at.distance_to(CENTRE) > RADIUS + BAND - 24.0:
				continue
			if floor_at(at, flooded, safe, flooding, front):
				continue
			if not _cooled.has(cell) and _ground != null:
				var tile: Array = _ground_saved.get(cell, [1, Vector2i(1 + posmod(x * 7 + y * 3, 4), 1 + posmod(x * 5 + y * 11, 3))])
				GroundChunks.put(_ground, cell, int(tile[0]), tile[1])
			_cooled[cell] = elapsed + WALK_LINGER


func walkway_cells() -> int:
	return _cooled.size()


# =============================================================================
# FIRE
# =============================================================================

func _step_fire(delta: float) -> void:
	_burn_clock -= delta
	if _burn_clock > 0.0:
		return
	_burn_clock = BURN_TICK
	var player: Node2D = _player()
	if player == null or player.get("is_dying") == true or down:
		return
	var most: float = float(player.get("max_hp")) if player.get("max_hp") != null else 100.0
	# Every class, once its wading time is spent (0.121.0); the volcano's end
	# is its rocks now (THE VOLCANO ERUPTS), not a burn on everyone.
	if in_lava(player.global_position) and wade_left <= 0.0:
		_burn(player, maxi(1, roundi(most * LAVA_BURN)))


func _burn(player: Node2D, amount: int) -> void:
	"""On fire: the blow as fire, the effects' burn on top (its tint), and
	flames drawn on them."""
	Flames.on(player)
	StatusEffects.apply_to(player, StatusEffects.BURN, amount)
	if player.has_method("take_damage"):
		player.call("take_damage", amount, Element.Type.FIRE)


func redness() -> float:
	"""How red the tank's gear is now: with the heat, more in the lava."""
	if not running() or not is_tank():
		return 0.0
	var player: Node2D = _player()
	var wading: bool = player != null and in_lava(player.global_position)
	return clampf(0.25 * heat + 0.05 * floods + (0.45 if wading else 0.0) + (0.4 if volcano() else 0.0), 0.0, 1.0)


func _paint_tank() -> void:
	var red: float = redness()
	if red <= 0.0:
		_unredden()
		return
	var player: Node2D = _player()
	var sprite: CanvasItem = player.get_node_or_null(^"animatedsprite2d") as CanvasItem if player != null else null
	if sprite == null:
		return
	_reddened = sprite
	sprite.modulate = Color.WHITE.lerp(TANK_RED, red)


func _unredden() -> void:
	if _reddened != null and is_instance_valid(_reddened):
		_reddened.modulate = Color.WHITE
	_reddened = null


func _paint_falls() -> void:
	var want: float = (1.0 + FALLS_PER_FLOOD * floods) * (FALLS_WARNING if warning() else 1.0)
	if is_equal_approx(want, _falls_speed) or not is_inside_tree():
		return
	_falls_speed = want
	for fall in get_tree().get_nodes_in_group(&"forge_falls"):
		(fall as AnimatedSprite2D).speed_scale = want


# =============================================================================
# THE FIRE SPRITES
# =============================================================================

# =============================================================================
# THE ANVIL'S GEAR (0.121.0)
# =============================================================================

func piece_seconds() -> float:
	"""How long the hammer takes over a piece: the tank's swings count fully."""
	return PIECE_TANK if is_tank() else PIECE_OTHER


func wade_each() -> float:
	"""The wading time one piece buys: the tank's, about twice anyone else's."""
	return WADE_TANK if is_tank() else WADE_OTHER


func wade_most() -> float:
	return wade_each() * pieces


func forging_share() -> float:
	"""How far the hammer is through the next piece, 0 to 1."""
	return clampf(forging / piece_seconds(), 0.0, 1.0)


func hammering() -> bool:
	return _hammering


func next_piece() -> String:
	return str(PIECES[pieces]) if pieces < PIECES.size() else ""


func _hand_on_the_hammer() -> bool:
	if hammer_override >= 0:
		return hammer_override == 1
	return Input.is_action_pressed("interact")


func _step_anvil(delta: float) -> void:
	"""Standing still at the anvil holding the interact key: the hammer."""
	var player: Node2D = _player()
	var was: bool = _hammering
	_hammering = false
	if player == null or player.get("is_dying") == true or pieces >= PIECES.size() or down:
		return
	if player.global_position.distance_to(CENTRE) > FORGE_REACH or not _hand_on_the_hammer():
		return
	var moving: Variant = player.get("velocity")
	if moving is Vector2 and (moving as Vector2).length() > STILL_SPEED:
		return
	_hammering = true
	if not was:
		_hammer_clock = 0.0
	_hammer_clock -= delta
	if _hammer_clock <= 0.0:
		_hammer_clock = HAMMER_EVERY
		if _sparks != null and is_instance_valid(_sparks):
			_sparks.call("strike", CENTRE + ANVIL_FACE, _rng)
		if is_inside_tree():
			Audio.play_at("attack_hit", CENTRE)
	forging += delta
	if forging >= piece_seconds():
		forging = 0.0
		var made: String = next_piece()
		pieces += 1
		wade_left = wade_most()
		if is_inside_tree():
			Audio.play("skill_up")
		if hud != null:
			hud.call("toast", "Forged: the %s  -  %d of %d, %d s in the lava" % [made, pieces, PIECES.size(), roundi(wade_most())])


func _step_wading(delta: float) -> void:
	"""Wading time drains in the lava and comes back on the floor."""
	var player: Node2D = _player()
	if player == null:
		return
	if in_lava(player.global_position):
		wade_left = maxf(0.0, wade_left - delta)
	else:
		wade_left = minf(wade_most(), wade_left + WADE_REFILL * delta)


func hit_scale(player: Node, element: int) -> float:
	"""Player.damage_taken() asks: the tank's fire hits on the island land at
	TANK_FIRE - "His armour repels fire". 1 for anything else."""
	if element != Element.Type.FIRE or not is_tank() or not (player is Node2D) or player != _player():
		return 1.0
	if (player as Node2D).global_position.distance_to(CENTRE) > RADIUS + BAND + 200.0:
		return 1.0
	return TANK_FIRE


# =============================================================================
# THE VOLCANO ERUPTS (0.121.0)
# =============================================================================

func erupt_gap() -> float:
	return maxf(ERUPT_FASTEST, ERUPT_GAP * pow(ERUPT_QUICKER, rocks_fallen))


func volley_size() -> int:
	return 1 + int(volcano_seconds / ERUPT_MORE_EVERY)


func erupt_hit() -> float:
	"""A rock's share of your health (before your armour and the game's half),
	more with every rock fallen."""
	return ERUPT_HIT + ERUPT_HIT_STEP * rocks_fallen


func rock_spot(aimed: bool) -> Vector2:
	"""Where a rock comes down: by the player (aimed), or anywhere on the
	light and a little past it."""
	var player: Node2D = _player()
	if aimed and player != null:
		var near: Vector2 = player.global_position + Vector2(_rng.randf_range(-1.0, 1.0), _rng.randf_range(-1.0, 1.0)) * ERUPT_AIM_SPREAD
		var off: Vector2 = near - CENTRE
		if off.length() > safe + ERUPT_PAST:
			near = CENTRE + off.normalized() * (safe + ERUPT_PAST)
		return near
	return CENTRE + Vector2.from_angle(_rng.randf() * TAU) * sqrt(_rng.randf()) * (safe + ERUPT_PAST)


func _step_eruption(delta: float) -> void:
	finale_afterglow = maxf(0.0, finale_afterglow - delta)
	if volcano():
		volcano_seconds += delta
		_erupt_clock -= delta
		if _erupt_clock <= 0.0:
			_erupt_clock = erupt_gap()
			if volcano_seconds < FINALE_AT - RAIN_STOPS:
				for i in volley_size():
					throw_rock(rock_spot(_rng.randf() < ERUPT_AIMED))
		if finale == "" and volcano_seconds >= FINALE_AT - FINALE_FALL:
			_call_finale()
		if finale == "falling" and volcano_seconds >= FINALE_AT:
			_finale_lands()
		if finale == "landed" and volcano_seconds >= FINALE_AT + FINALE_HOLD:
			_finale_ends()
			return
	var landed: Array = []
	for rock in rocks:
		rock["left"] = float(rock["left"]) - delta
		if float(rock["left"]) <= 0.0:
			landed.append(rock)
	for rock in landed:
		rocks.erase(rock)
		_rock_lands(rock["at"])


func throw_rock(at: Vector2) -> void:
	"""A rock on its way: a glowing circle now (Marks), the giant meteor's fall
	timed to land on it ERUPT_WARN from now."""
	var rock: Dictionary = {"at": at, "left": ERUPT_WARN, "meteor": null}
	var area: Node = get_parent()
	if area != null and is_inside_tree():
		var meteor: Node2D = MeteorScene.instantiate() as Node2D
		meteor.set("cosmetic", true)
		meteor.set("delay", maxf(0.0, ERUPT_WARN - Meteor.FALL_SECONDS))
		meteor.scale = Vector2.ONE * ERUPT_SCALE
		area.add_child(meteor)
		meteor.global_position = at
		meteor.reset_physics_interpolation()
		rock["meteor"] = meteor
	rocks.append(rock)


func finale_done() -> float:
	"""How far down the heart is: 0 thrown, 1 landed."""
	return clampf((volcano_seconds - (FINALE_AT - FINALE_FALL)) / FINALE_FALL, 0.0, 1.0)


func finale_shadow() -> float:
	"""The heart's shadow on the island now: from the anvil out over it all."""
	var done: float = finale_done()
	return lerpf(FINALE_SHADOW_FROM, FINALE_SHADOW, done * done)


func _call_finale() -> void:
	"""THE HEART THROWN: its shadow spreads, and FINALE_FALL later it lands."""
	finale = "falling"
	if hud != null:
		hud.call("announce", "The volcano throws its heart!", "Nowhere on the island is safe")


func _finale_lands() -> void:
	"""Every fire sprite gone in a blast, the anvil's own blast, a flash, the
	hardest jolt."""
	finale = "landed"
	finale_afterglow = FINALE_AFTERGLOW
	_clear_rocks()
	var area: Node = get_parent()
	if area != null and is_inside_tree():
		Blast.spawn(area, CENTRE, &"dynamite", FINALE_BLAST, false)
		Blast.spawn(area, CENTRE, &"meteor", FINALE_BLAST * 0.6, false)
		for m in monsters:
			if is_instance_valid(m) and m is Node2D:
				Blast.spawn(area, (m as Node2D).global_position, &"dynamite", 28.0, false)
		Audio.play("meteor_impact")
		Audio.play("explosion")
	_clear_monsters()
	var player: Node2D = _player()
	if player != null and player.has_method("shake_camera"):
		player.call("shake_camera", FINALE_SHAKE.x, FINALE_SHAKE.y)
		_jolt_left = FINALE_SHAKE.y
	if hud != null:
		hud.call("announce", "The island is wiped!", "The volcano took everything")
		if hud.has_method("flash"):
			hud.call("flash")


func _finale_ends() -> void:
	"""The run is over for everyone still standing."""
	_wiped = true
	var player: Node2D = _player()
	if player == null or not bool(knock_out(player)):
		end_run()


func _rock_lands(at: Vector2) -> void:
	rocks_fallen += 1
	var area: Node = get_parent()
	if area != null and is_inside_tree():
		Blast.spawn(area, at, &"dynamite", ERUPT_RADIUS, false)
	var player: Node2D = _player()
	if player == null:
		return
	var near: float = player.global_position.distance_to(at)
	if near <= IMPACT_NEAR and player.has_method("shake_camera"):
		var strength: float = IMPACT_SHAKE.x * (1.0 - 0.6 * near / IMPACT_NEAR)
		player.call("shake_camera", strength, IMPACT_SHAKE.y)
		_jolt_left = IMPACT_SHAKE.y
	if near <= ERUPT_RADIUS and player.get("is_dying") != true and player.has_method("take_damage"):
		var most: float = float(player.get("max_hp")) if player.get("max_hp") != null else 100.0
		player.call("take_damage", maxi(1, roundi(most * erupt_hit())), Element.Type.FIRE)


func rumbling() -> bool:
	"""The ground shakes from the last flood on."""
	return running() and (volcano() or (floods == SLICES - 1 and flooding >= 0))


func rumble_px() -> float:
	if finale == "falling":
		return lerpf(RUMBLE_MOST, FINALE_RUMBLE, finale_done())
	return minf(RUMBLE_MOST, RUMBLE_PX + RUMBLE_GROW * volcano_seconds) if volcano() else RUMBLE_PX * 0.5


func _step_rumble(delta: float) -> void:
	_jolt_left = maxf(0.0, _jolt_left - delta)
	if not rumbling() or _jolt_left > 0.0:
		return
	_rumble_clock -= delta
	if _rumble_clock > 0.0:
		return
	_rumble_clock = RUMBLE_EVERY
	var player: Node2D = _player()
	if player != null and player.has_method("shake_camera"):
		player.call("shake_camera", rumble_px(), RUMBLE_EVERY + 0.05)


func _clear_rocks() -> void:
	for rock in rocks:
		var meteor: Variant = rock.get("meteor")
		if meteor is Node and is_instance_valid(meteor):
			(meteor as Node).queue_free()
	rocks = []


func _step_spawns(delta: float) -> void:
	if finale != "":
		_spawns_owed = 0
		return
	_spawn_clock -= delta
	if _spawn_clock > 0.0:
		return
	_spawn_clock = spawn_gap()
	_spawns_owed = spawn_count()


func _step_spawns_owed() -> void:
	"""A WAVE IN PARTS (0.152.0, spawnbudget.gd): the group a few a frame;
	at the cap alive, the rest of it never comes, as before."""
	while _spawns_owed > 0 and SpawnBudget.may_bring():
		if living() >= alive_cap():
			_spawns_owed = 0
			return
		var from: int = Time.get_ticks_usec()
		_bring(SPRITE, edge_spot(), health_scale())
		SpawnBudget.spent(Time.get_ticks_usec() - from)
		_spawns_owed -= 1


func edges() -> Array:
	"""Every edge where lava meets island, with its length:
	["rim", slice], ["light", slice], ["side", spoke, flooded side]."""
	var out: Array = []
	for k in SLICES:
		if k == flooding:
			continue
		if flooded.has(k):
			out.append(["light", k, safe * TAU / SLICES])
		else:
			out.append(["rim", k, RADIUS * TAU / SLICES])
	for k in SLICES:
		var before: int = (k + SLICES - 1) % SLICES
		var a: bool = flooded.has(before)
		var b: bool = flooded.has(k)
		if a != b:
			out.append(["side", k, RADIUS - safe, -1.0 if a else 1.0])
	return out


func edge_spot() -> Vector2:
	"""Just inside the lava past an edge, by its length, clear of the player."""
	var all: Array = edges()
	var total: float = 0.0
	for e in all:
		total += float(e[2])
	var player: Node2D = _player()
	var mine: Vector2 = player.global_position if player != null else entry_spot
	var at: Vector2 = at_angle(0.0, RADIUS + EDGE_IN)
	for attempt in 16:
		var pick: float = _rng.randf() * total
		var chosen: Array = all[0] if not all.is_empty() else ["rim", 0, 1.0]
		for e in all:
			pick -= float(e[2])
			if pick <= 0.0:
				chosen = e
				break
		var half: float = TAU / SLICES / 2.0
		match str(chosen[0]):
			"rim":
				at = at_angle(slice_middle(int(chosen[1])) + _rng.randf_range(-half, half), RADIUS + EDGE_IN)
			"light":
				at = at_angle(slice_middle(int(chosen[1])) + _rng.randf_range(-half * 0.9, half * 0.9), safe + EDGE_IN)
			_:
				var r: float = _rng.randf_range(safe + 40.0, RADIUS - 20.0)
				var spoke: float = slice_middle(int(chosen[1])) - half
				# Into the flooded side: -1 when it is the slice before.
				at = at_angle(spoke + float(chosen[3]) * EDGE_IN / r, r)
		if at.distance_to(mine) >= SPAWN_CLEAR and in_lava(at):
			return at
	return at


func living() -> int:
	var still: Array = []
	var count: int = 0
	for m in monsters:
		if not is_instance_valid(m):
			continue
		if int(m.get("hp")) > 0 and not bool(m.get("_death_resolved")):
			count += 1
		else:
			_note_fallen(m)
		still.append(m)
	monsters = still
	return count


func _bring(enemy_id: String, at: Vector2, health: float) -> Node2D:
	var path: String = "res://scene/enemy/%s.tscn" % enemy_id
	var packed: PackedScene = load(path) as PackedScene if ResourceLoader.exists(path) else null
	var container: Node = get_parent().get_node_or_null("ysortworld/enemies") if get_parent() != null else null
	if packed == null or container == null:
		return null
	var monster := packed.instantiate() as Node2D
	monster.set_meta(MARK, true)
	monster.set_meta(CHEST_META, CHEST_GAME)
	if "notice_range" in monster:
		monster.set("notice_range", NOTICE)
	if "leash_range" in monster:
		monster.set("leash_range", NOTICE)
	# Before add_child(): BaseEnemy._ready() reads its spot as home.
	monster.position = at
	container.add_child(monster)
	monster.global_position = at
	monster.reset_physics_interpolation()
	if "spawn_position" in monster:
		monster.set("spawn_position", at)
	if health > 1.0 and "max_hp" in monster:
		var most: int = roundi(float(monster.get("max_hp")) * health)
		monster.set("max_hp", most)
		monster.set("hp", most)
		if monster.has_method("_refresh_health_display"):
			monster.call("_refresh_health_display")
	monster.tree_exiting.connect(_on_monster_gone.bind(monster))
	monsters.append(monster)
	return monster


func _on_monster_gone(monster: Node) -> void:
	if int(monster.get("hp")) <= 0:
		_note_fallen(monster)


func _note_fallen(monster: Node) -> void:
	if not running() or monster.has_meta(&"forge_fallen"):
		return
	monster.set_meta(&"forge_fallen", true)
	slain += 1


func _clear_monsters() -> void:
	for m in monsters:
		if is_instance_valid(m):
			(m as Node).tree_exiting.disconnect(_on_monster_gone)
			(m as Node).queue_free()
	monsters.clear()


# =============================================================================
# ICE ESSENCE
# =============================================================================

func _step_essence(delta: float) -> void:
	# FOLLOWING (0.160.0): the leader's essence, where its line says; walked
	# over here, it is said in this game's own line and the leader takes it.
	if following():
		var me: Node2D = _player()
		if _essence != null and is_instance_valid(_essence) and me != null and not down \
				and me.global_position.distance_to(_essence.global_position) <= ESSENCE_REACH:
			_taken_spot = _essence.global_position
			_drop_essence()
			took += 1
			party.call("me_now")
			if hud != null:
				hud.call("toast", "Ice essence - the forge cools")
		return
	if _essence != null and is_instance_valid(_essence):
		var left: float = float(_essence.get("left")) - delta
		_essence.set("left", left)
		var player: Node2D = _player()
		if player != null and not down and player.global_position.distance_to(_essence.global_position) <= ESSENCE_REACH:
			took += 1
			take_essence()
		elif left <= 0.0:
			_drop_essence()
		return
	_essence_clock -= delta
	if _essence_clock <= 0.0:
		_essence_clock = ESSENCE_EVERY
		_lay_essence()


func essence_spot() -> Vector2:
	"""Out in an open slice - never the one about to flood - far from the
	anvil; INF when there is none."""
	var open: Array = []
	for k in SLICES:
		if not flooded.has(k) and k != flooding and k != next_slice():
			open.append(k)
	if open.is_empty():
		return Vector2.INF
	var k: int = open[_rng.randi_range(0, open.size() - 1)]
	var half: float = TAU / SLICES / 2.0
	return at_angle(slice_middle(k) + _rng.randf_range(-half * 0.8, half * 0.8),
		_rng.randf_range(RADIUS * ESSENCE_NEAR, RADIUS - 70.0))


func _lay_essence(at: Vector2 = Vector2.INF, life: float = ESSENCE_LIFE) -> void:
	if at == Vector2.INF:
		at = essence_spot()
	var props: Node = get_parent().get_node_or_null("ysortworld/props") if get_parent() != null else null
	if at == Vector2.INF or props == null:
		return
	_essence = Essence.new()
	_essence.set("left", life)
	_essence.position = at
	props.add_child(_essence)
	_essence.reset_physics_interpolation()
	if hud != null:
		hud.call("toast", "Ice essence to the %s" % str(SLICE_NAMES[slice_of(at)]))


func take_essence() -> void:
	heat = maxf(0.0, heat - ESSENCE_COOL)
	essences += 1
	_drop_essence()
	if hud != null:
		hud.call("toast", "Ice essence - the forge cools")


func _drop_essence() -> void:
	if _essence != null and is_instance_valid(_essence):
		_essence.queue_free()
	_essence = null


# =============================================================================
# THE FORGE TOGETHER (0.160.0, forgeparty.gd)
# =============================================================================

func party_on() -> bool:
	"""On an island with somebody else (forgeparty.gd active())."""
	return party != null and is_instance_valid(party) and bool(party.call("active"))


func following() -> bool:
	"""This game follows the room's leader: no heat, floods, essence or fire
	sprites of its own - the leader's, as its line says."""
	return party_on() and not bool(party.call("leads"))


func party_safe() -> float:
	"""The light round the anvil: a tank's when this player or anybody else on
	the island is one - and the leader's word, for a game following it."""
	if following() and _line.size() >= LINE_LENGTH:
		return float(_line[9])
	if is_tank():
		return SAFE_TANK
	if party_on():
		for other in party.call("others"):
			if str(other.get("class_id")) == TANK_CLASS:
				return SAFE_TANK
	return SAFE_OTHER


func line() -> Array:
	"""(Leader.) The run as the party follows it: [key, state, the clock in
	tenths, the heat in thousandths, floods, the slice flooding or -1, its
	front, the countdown in tenths, players, the light, the volcano's clock in
	tenths, the essence's x and y (-1 for none), the party's kills] - whole
	numbers, LINE_LENGTH of them."""
	var at: Vector2 = _essence.position if _essence != null and is_instance_valid(_essence) else Vector2(-1, -1)
	return [run_key, state, roundi(elapsed * 10.0), roundi(heat * 1000.0), floods, flooding, roundi(front),
		roundi(countdown_left() * 10.0), players, roundi(safe), roundi(volcano_seconds * 10.0),
		roundi(at.x), roundi(at.y), slain]


func my_line() -> Array:
	"""This game's own: [key, down, essences walked over, Ready (0.161.0)]."""
	return [run_key, 1 if down else 0, took, 1 if said_ready() else 0]


func gate_is_open() -> bool:
	"""Whether the anvil may be lit: no Ready panel, or it said go."""
	return ready_panel == null or gate_open


func said_ready() -> bool:
	return ready_panel != null and bool(ready_panel.get("said_ready"))


func open_gate() -> void:
	"""Start alone, or the whole party Ready: the panel goes and the anvil
	may be lit."""
	gate_open = true
	if ready_panel != null:
		ready_panel.visible = false
	if party != null:
		party.call("me_now")


func _lobby() -> void:
	"""Waiting: the panel up until the gate opens. Once open it stays open
	(0.176.6): a run, and the wait after it, never put the panel back - only
	arriving does."""
	if ready_panel == null:
		return
	if state != State.WAITING:
		ready_panel.set("said_ready", false)
		ready_panel.visible = false
		return
	if not gate_open and bool(ready_panel.call("all_ready")):
		open_gate()
	ready_panel.visible = not gate_open


func party_go() -> void:
	"""(Leader.) Somebody else lit the forge before the run: the countdown."""
	if state == State.WAITING:
		begin_countdown()


func party_me(from_id: int, me: Array) -> void:
	"""(Leader.) Another player's line: an essence they walked over cools the
	forge here, once."""
	if me.size() < 3 or int(me[0]) != run_key or not running():
		return
	if int(me[2]) > int(_took_seen.get(from_id, 0)):
		_took_seen[from_id] = int(me[2])
		if _essence != null and is_instance_valid(_essence):
			take_essence()


func follow_line(wire: Array) -> void:
	"""(Following.) The leader's line: the countdown, the run and its end,
	and the island as it sinks."""
	if wire.size() < LINE_LENGTH:
		return
	_line = wire.duplicate()
	var key: int = int(wire[0])
	var their_state: int = int(wire[1])
	if their_state == State.WAITING:
		if running():
			end_run()
		elif state == State.COUNTDOWN:
			state = State.WAITING
		run_key = 0
		return
	if their_state == State.COUNTDOWN:
		if running():
			end_run()
		if state != State.COUNTDOWN:
			state = State.COUNTDOWN
			_hold = 0.0
			_size_light()
			if hud != null:
				hud.call("announce", "The forge is lit", "The party holds it together")
		run_key = key
		_count = float(wire[7]) / 10.0
		return
	# A RUN ON: this game in it from now, standing - from its start, or
	# walking in part-way, the island sunk as far as the leader's.
	if key != run_key or not running():
		if running():
			end_run()
		run_key = key
		start_run()
	players = int(wire[8])
	var clock: float = float(wire[2]) / 10.0
	if absf(elapsed - clock) > 0.5:
		elapsed = clock
	_catch_up_floods(int(wire[4]), int(wire[5]), float(wire[6]))
	heat = float(wire[3]) / 1000.0
	var volcano_clock: float = float(wire[10]) / 10.0
	if absf(volcano_seconds - volcano_clock) > 0.5:
		volcano_seconds = volcano_clock
	_follow_essence(Vector2(float(wire[11]), float(wire[12])))
	slain = int(wire[13])


func _catch_up_floods(to_floods: int, to_flooding: int, to_front: float) -> void:
	"""(Following.) Any flood this island has not had yet, all at once (a game
	walking in part-way, a line lost), then the one under way, its front no
	further out than the leader's. This island's own front moves on between
	lines as the leader's does (_step_flood())."""
	var guard: int = 0
	while floods < to_floods and floods < SLICES and guard < SLICES:
		guard += 1
		if flooding < 0:
			_flood_next()
		front = safe
		_step_flood(0.0)
	if floods == to_floods and to_flooding >= 0 and flooding < 0 and next_slice() == to_flooding:
		_flood_next()
	if flooding >= 0 and flooding == to_flooding:
		front = minf(front, maxf(safe, to_front))


func _follow_essence(at: Vector2) -> void:
	"""(Following.) The leader's essence where its line says - not again the
	one taken here, before the leader has heard."""
	if at.x < 0.0:
		_taken_spot = Vector2.INF
		_drop_essence()
		return
	if _taken_spot != Vector2.INF and at.distance_to(_taken_spot) < 1.0:
		return
	if _essence != null and is_instance_valid(_essence):
		if _essence.position.distance_to(at) < 1.0:
			return
		_drop_essence()
	_lay_essence(at, ESSENCE_FOLLOWED)


func take_over() -> void:
	"""(Now leading.) The old leader left: its fire sprites, mirrored here,
	are this game's now (monstersync hands them over), and the run carries on
	from this island as it stands."""
	if not running():
		return
	var container: Node = get_parent().get_node_or_null("ysortworld/enemies") if get_parent() != null else null
	if container != null:
		for m in container.get_children():
			if m is Node2D and m.has_meta(MARK) and not monsters.has(m):
				if not m.has_meta(CHEST_META):
					m.set_meta(CHEST_META, CHEST_GAME)
				if not (m as Node).tree_exiting.is_connected(_on_monster_gone):
					(m as Node).tree_exiting.connect(_on_monster_gone.bind(m))
				monsters.append(m)
	_spawn_clock = minf(_spawn_clock, 1.0)
	if _essence != null and is_instance_valid(_essence):
		_essence.set("left", ESSENCE_LIFE)
	party.call("line_now")


func _go_down(body: Node2D) -> void:
	"""DOWN, NOT OUT: by the anvil, see-through; nothing lands on you and your
	blows pay nothing (Player.down_in_run) while the party holds on."""
	if down:
		return
	down = true
	_hammering = false
	body.modulate.a = OUT_ALPHA
	body.set("down_in_run", true)
	if hud != null:
		hud.call("announce", "You are down", "Wait by the anvil while the party holds the forge")
	party.call("me_now")


func _stand_up() -> void:
	"""Back on your feet: a run starting, one ending, leaving the island."""
	if not down:
		return
	down = false
	var player: Node2D = _player() if is_inside_tree() or player_override != null else null
	if player != null:
		player.modulate.a = 1.0
		player.set("down_in_run", false)


func party_text() -> String:
	"""The party as the HUD says it, or "" alone."""
	if not party_on():
		return ""
	var n: int = int(party.call("members"))
	if not running():
		return "%d of you on the island" % n
	if down:
		return "Down - waiting by the anvil while the party holds the forge"
	return "%d of you hold the forge" % n

# =============================================================================
# THE END
# =============================================================================

func knock_out(player: Node) -> bool:
	"""Player.take_damage(), on the blow that would kill: here you wake beside
	the anvil on 1 health, every effect cleared, and the run is over. Off the
	island, false - the ordinary death goes ahead."""
	if player == null or not (player is Node2D) or not is_inside_tree():
		return false
	var body := player as Node2D
	if body.global_position.distance_to(CENTRE) > RADIUS + BAND + 200.0:
		return false
	player.set("hp", 1)
	var effects: Node = StatusEffects.of(player)
	if effects != null and effects.has_method("clear_all"):
		effects.call("clear_all")
	body.global_position = entry_spot
	body.reset_physics_interpolation()
	if body.has_method("snap_camera"):
		body.call("snap_camera")
	# DOWN, NOT OUT (0.160.0): in a party the run goes on while anybody stands.
	if running() and party_on():
		_go_down(body)
		return true
	if state != State.WAITING:
		end_run()
	return true


static func clock_text(seconds: float) -> String:
	var s: int = int(seconds)
	@warning_ignore("integer_division")
	return "%d:%02d" % [s / 60, s % 60]


func end_run() -> void:
	var held: float = elapsed
	var words: String = "The forge held %s  -  %d of %d slices flooded  -  %d slain" % [clock_text(held), floods, SLICES, slain]
	if _wiped:
		words = "The volcano took the island at %s  -  %d slain" % [clock_text(held), slain]
	if essences > 0:
		words += "  -  %d ice essence" % essences
	if pieces > 0:
		words += "  -  %d of %d armour forged" % [pieces, PIECES.size()]
	last_result = words
	best = maxf(best, held)
	_send_time(held)
	_clear_monsters()
	BulletZone.clear_enemy_shots(self)
	_drop_essence()
	_clear_rocks()
	state = State.WAITING
	heat = 0.0
	floods = 0
	pieces = 0
	forging = 0.0
	wade_left = 0.0
	_hammering = false
	volcano_seconds = 0.0
	finale = ""
	_wiped = false
	_flood_floor = []
	_flood_lava = []
	_reset_map()
	_unredden()
	_stand_up()
	took = 0
	_took_seen = {}
	run_key = 0
	if party != null and is_instance_valid(party) and party_on() and not following():
		party.call("line_now")
	if hud != null:
		hud.call("show_result", words)


func _send_time(held: float) -> void:
	"""The run's time to the server, which keeps the best (0.120.0). Not
	awaited by end_run(): the result is said now, the server's best when it
	answers."""
	if held < 1.0:
		return
	if not best_post.is_valid() and not Api.is_logged_in():
		return
	var body: Dictionary = {"game": CHEST_GAME, "seconds": int(held)}
	var res: Dictionary
	if best_post.is_valid():
		res = await best_post.call("/api/minigames/best", body)
	else:
		res = await Api.post("/api/minigames/best", body, 6.0)
	if not is_instance_valid(self) or not is_inside_tree() or not res.get("ok", false):
		return
	var data: Dictionary = res.get("data", {}) if res.get("data") is Dictionary else {}
	server_best = maxi(server_best, int(data.get("best", 0)))
	best = maxf(best, float(server_best))
	if bool(data.get("new_best", false)) and hud != null and hud.has_method("toast"):
		hud.call("toast", "A new best: %s" % clock_text(float(server_best)))


func _process_chest() -> void:
	"""The chest's arrow is for a player near the anvil while no run is on."""
	if chest != null and is_instance_valid(chest):
		chest.set("corridor", Rect2() if state != State.WAITING else CHEST_BECKON)


# =============================================================================
# WHAT IS DRAWN
# =============================================================================

class Marks extends Node2D:
	## The light's rim on the floor, and the next slice glowing as it warms.
	var run: Node = null

	func _init() -> void:
		name = "forgemarks"
		z_as_relative = false
		z_index = -9

	func _draw() -> void:
		if run == null:
			return
		var light: float = float(run.get("safe"))
		draw_arc(CENTRE, light, 0.0, TAU, 96, Color(1.0, 0.82, 0.5, 0.35), 2.0)
		# THE HAMMER (0.121.0): a ring round the anvil filling as a piece is
		# forged.
		var share: float = float(run.call("forging_share"))
		if share > 0.0:
			draw_arc(CENTRE, 30.0, -PI / 2.0, -PI / 2.0 + TAU * share, 48, Color(1.0, 0.8, 0.35, 0.9), 3.0)
		# THE ISLAND IS WIPED (0.122.0): the heart's shadow spreading over the
		# island, then the blast's afterglow - the Stand's star's way.
		var heart: String = str(run.get("finale"))
		if heart == "falling":
			var done: float = float(run.call("finale_done"))
			draw_set_transform(CENTRE, 0.0, Vector2(1.0, 0.75))
			var r: float = float(run.call("finale_shadow"))
			draw_circle(Vector2.ZERO, r, Color(0.0, 0.0, 0.0, 0.15 + 0.25 * done))
			draw_circle(Vector2.ZERO, r * 0.6, Color(0.0, 0.0, 0.0, 0.1 + 0.2 * done))
			draw_arc(Vector2.ZERO, r, 0.0, TAU, 128, Color(1.0, 0.45, 0.15, 0.5 + 0.4 * done), 6.0)
			draw_arc(Vector2.ZERO, r * 0.95, 0.0, TAU, 128, Color(1.0, 0.75, 0.3, 0.3 + 0.3 * done), 3.0)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		var after: float = float(run.get("finale_afterglow")) / FINALE_AFTERGLOW
		if after > 0.0:
			draw_set_transform(CENTRE, 0.0, Vector2(1.0, 0.75))
			draw_circle(Vector2.ZERO, FINALE_SHADOW, Color(1.0, 0.45, 0.1, 0.25 * after))
			draw_circle(Vector2.ZERO, FINALE_SHADOW * 0.6, Color(1.0, 0.6, 0.2, 0.3 * after))
			draw_circle(Vector2.ZERO, 120.0, Color(0.15, 0.08, 0.06, 0.85 * after))
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		# THE ERUPTION (0.121.0): where each rock will land, brighter as it
		# comes.
		for rock in run.get("rocks"):
			var come: float = 1.0 - clampf(float(rock["left"]) / ERUPT_WARN, 0.0, 1.0)
			var at: Vector2 = rock["at"]
			draw_circle(at, ERUPT_RADIUS, Color(1.0, 0.3, 0.05, 0.12 + 0.28 * come))
			draw_arc(at, ERUPT_RADIUS, 0.0, TAU, 40, Color(1.0, 0.65, 0.2, 0.55 + 0.4 * come), 2.0)
			draw_arc(at, ERUPT_RADIUS * (1.0 - come), 0.0, TAU, 40, Color(1.0, 0.9, 0.5, 0.7), 1.5)
		if not bool(run.call("warning")):
			return
		var k: int = int(run.get("flooding"))
		if k < 0:
			k = int(run.call("next_slice"))
		if k < 0:
			return
		var pulse: float = 0.5 + 0.5 * sin(Time.get_ticks_msec() / 160.0)
		var half: float = TAU / SLICES / 2.0
		var mid: float = k * TAU / SLICES
		var outer: float = float(run.get("front")) if int(run.get("flooding")) == k else RADIUS
		var points := PackedVector2Array()
		for i in 25:
			var a: float = mid - half + 2.0 * half * i / 24.0
			points.append(CENTRE + Vector2(sin(a), -cos(a)) * light)
		for i in 25:
			var a: float = mid + half - 2.0 * half * i / 24.0
			points.append(CENTRE + Vector2(sin(a), -cos(a)) * outer)
		draw_colored_polygon(points, Color(1.0, 0.35, 0.1, 0.08 + 0.14 * pulse))


class Wipe extends Node2D:
	## The heart's landing in the world (0.122.0), over everything: white
	## rings racing out across the island as the afterglow fades.
	var run: Node = null
	var _shown: bool = false

	func _init() -> void:
		name = "forgewipe"
		z_as_relative = false
		z_index = SKY_Z

	func _process(_delta: float) -> void:
		if run == null or not is_instance_valid(run):
			return
		if float(run.get("finale_afterglow")) > 0.0:
			queue_redraw()
			_shown = true
		elif _shown:
			queue_redraw()
			_shown = false

	func _draw() -> void:
		if run == null or not is_instance_valid(run):
			return
		var after: float = float(run.get("finale_afterglow")) / FINALE_AFTERGLOW
		if after <= 0.0:
			return
		var grown: float = 1.0 - after
		draw_set_transform(CENTRE, 0.0, Vector2(1.0, 0.75))
		draw_arc(Vector2.ZERO, FINALE_SHADOW * (0.3 + 0.9 * grown), 0.0, TAU, 128, Color(1.0, 0.95, 0.8, 0.9 * after), 10.0)
		draw_arc(Vector2.ZERO, FINALE_SHADOW * (0.4 + 1.0 * grown), 0.0, TAU, 128, Color(1.0, 0.7, 0.4, 0.5 * after), 5.0)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


class Sparks extends Node2D:
	## The hammer's sparks over the anvil (0.121.0): a handful of hot squares
	## thrown up at each swing, falling and fading.
	var bits: Array = []

	func _init() -> void:
		name = "forgesparks"
		z_as_relative = false
		z_index = 5

	func strike(at: Vector2, rng: RandomNumberGenerator) -> void:
		for i in 7:
			bits.append({"at": at, "v": Vector2(rng.randf_range(-70.0, 70.0), rng.randf_range(-130.0, -50.0)),
				"life": rng.randf_range(0.3, 0.55)})

	func _process(delta: float) -> void:
		if bits.is_empty():
			return
		var kept: Array = []
		for bit in bits:
			bit["life"] = float(bit["life"]) - delta
			if float(bit["life"]) <= 0.0:
				continue
			bit["v"] = (bit["v"] as Vector2) + Vector2(0, 260.0) * delta
			bit["at"] = (bit["at"] as Vector2) + (bit["v"] as Vector2) * delta
			kept.append(bit)
		bits = kept
		queue_redraw()

	func _draw() -> void:
		for bit in bits:
			var hot: float = clampf(float(bit["life"]) / 0.4, 0.0, 1.0)
			draw_rect(Rect2((bit["at"] as Vector2).round(), Vector2(2, 2)), Color(1.0, 0.75 + 0.25 * hot, 0.3 + 0.5 * hot, hot))


class Essence extends Node2D:
	## The ice essence lying on the island: the art pack's icon, a cold ring
	## that breathes, blinking its last three seconds.
	var left: float = 14.0

	func _ready() -> void:
		var art := Sprite2D.new()
		art.name = "art"
		art.texture = load(ESSENCE_ART) as Texture2D
		art.scale = Vector2(1.5, 1.5)
		art.position = Vector2(0, -12)
		art.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		add_child(art)

	func _process(_delta: float) -> void:
		@warning_ignore("integer_division")
		visible = left > 3.0 or int(Time.get_ticks_msec() / 150) % 2 == 0
		queue_redraw()

	func _draw() -> void:
		var pulse: float = 0.5 + 0.5 * sin(Time.get_ticks_msec() / 200.0)
		draw_arc(Vector2.ZERO, 14.0 + 4.0 * pulse, 0.0, TAU, 32, Color(0.55, 0.9, 1.0, 0.75), 2.0)


class Flames extends Node2D:
	## Flames on a player who is burning: drawn while the effects' burn lasts.
	const NODE := &"forgeflames"
	var host: Node2D = null

	static func on(body: Node2D) -> void:
		if body.get_node_or_null(NodePath(String(NODE))) != null:
			return
		var made := Flames.new()
		made.name = String(NODE)
		made.host = body
		body.add_child(made)

	func _init() -> void:
		z_index = 2

	func _process(_delta: float) -> void:
		queue_redraw()

	func _draw() -> void:
		var fx: Node = StatusEffects.of(host)
		if fx == null or float(fx.get("burn_left")) <= 0.0:
			return
		var t: float = Time.get_ticks_msec() / 1000.0
		for i in 5:
			var x: float = -10.0 + 5.0 * i
			var lift: float = 14.0 + 6.0 * sin(t * 9.0 + i * 1.7)
			var base_y: float = -6.0 - 4.0 * absf(2.0 - i)
			var sway: float = 2.0 * sin(t * 7.0 + i)
			draw_colored_polygon(PackedVector2Array([Vector2(x - 3.5, base_y), Vector2(x + 3.5, base_y),
				Vector2(x + sway, base_y - lift)]), Color(1.0, 0.45, 0.1, 0.85))
			draw_colored_polygon(PackedVector2Array([Vector2(x - 1.8, base_y), Vector2(x + 1.8, base_y),
				Vector2(x + sway * 0.6, base_y - lift * 0.6)]), Color(1.0, 0.9, 0.35, 0.9))


func measure_label() -> String:
	"""Where this minigame stands, for the readout's Measure (placemeasure.gd)."""
	return "The Forge - %d:%02d in" % [floori(elapsed / 60.0), floori(fmod(elapsed, 60.0))]
