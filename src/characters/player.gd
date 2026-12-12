# player.gd base player class — inherited by warrior, mage, healer, and tank.
# handles movement, animation, combat, leveling, currency, the death/revive
# sequence including hit flash and game over transition, universal regen,
# AND universal sprint.
#
# stat recompute architecture:
# - max HP / mana / stamina are PURE FUNCTIONS of level via _recompute_max_stats()
# - each subclass sets its six stat constants in _set_stat_curve() before super._ready()
# - on load AND level-up: recompute maxes, then refill current to max
# - skill stats accumulate from skill XP + level-up bonuses (not recomputed)
#
# level-up feedback (NEW):
# - character level-up spawns a big gold "LEVEL UP!\n{level}" floating popup
# - each skill level-up spawns a smaller cyan "{Skill} {level}" popup
# - defense displays as "Defence" (c) per design; code stays "defense" (s)
#
# currency / regen / sprint / feedback architecture: see inline sections.
extends CharacterBody2D

const HitSource := preload("res://src/shared/hitsource.gd")


# =============================================================================
# CONSTANTS
# =============================================================================

const FLOATING_LABEL_SCENE := preload("res://scene/ui/floatinglabel.tscn")

# The soft light the player carries in dark scenes. One scene, tuned in one
# place, instanced onto every class rather than copied into four .tscn files.
const PLAYER_LIGHT_SCENE := preload("res://scene/characters/playerlight.tscn")

# How a name and its rank mark are drawn - the colour from a hue, the badge from
# a rank. Preloaded rather than a class_name; nametag.gd says why.
const NameTag := preload("res://src/shared/nametag.gd")
# A hit's flash: the frame on screen, drawn pure white over itself (0.58.0).
const HitFlash := preload("res://src/shared/hitflash.gd")
# Whether a wall stands between an attack and what it would hit (can_hit()).
const Targets := preload("res://src/shared/targets.gd")
# What a boss's element does to you besides the damage (0.77.0): chilled,
# frozen, burning, soaked, shoved, pulled, rooted, dazzled, withered. By path,
# not class_name - see the top of that file.
const StatusEffects := preload("res://src/characters/statuseffects.gd")
# THE DESCENT'S UPGRADES (0.112.0): a run's damage, damage taken and speed -
# all 1 off a run (descentboons.gd).
const DescentBoons := preload("res://src/world/descent/descentboons.gd")
var _carried_light: PointLight2D = null

# The name that floats over this character's head. Built in code for the same
# reason the light above is: four class scenes would be four copies of one
# decision. See _setup_nameplate().
var _nameplate: Label = null

# The crown beside the owner's name. Built alongside the plate and shown to
# exactly one account - see _setup_nameplate().
var _nameplate_crown: TextureRect = null

# MOD or DEV, worn where the owner wears the crown. The colour of the name is
# the player's own choice now, so rank is shown by something they cannot
# choose - see src/shared/nametag.gd.
var _nameplate_badge: Label = null

# The guild tag last drawn, so a repaint for some other reason - a new colour
# picked in Options, a rank change - keeps it instead of dropping it until the
# next broadcast poll puts it back.
var _nameplate_tag: String = ""

# FloatingLabel.Type.NOTICE.
#
# This used to be a bare int with a comment explaining that floatinglabel.gd
# had no class_name, so its enum could not be reached by name from here. It
# has one now — see the note beside it — so the constant is written as what it
# means. The literal 0/1/2/3 in the popup calls further down this file are the
# same workaround and can go the same way as each is next touched.
const NOTICE_LABEL_TYPE: FloatingLabel.Type = FloatingLabel.Type.NOTICE

# how long an IDENTICAL notice is suppressed for, in milliseconds.
const NOTICE_REPEAT_COOLDOWN_MS: int = 750

const SKILL_DISPLAY_NAMES := {
	"attack":  "Attack",
	"defense": "Defence",
	"agility": "Agility",
	"magic":   "Magic",
	"fishing": "Fishing",
	"cooking": "Cooking",
}


# =============================================================================
# IDENTITY
# =============================================================================

var character_name := "player"


# =============================================================================
# LEVEL AND XP
# =============================================================================

# Setter so max_hp/mana/stamina recompute whenever level changes by ANY means —
# not just the natural level_up() flow below, but also typing a new value
# straight into the Remote Inspector while the game is running (e.g. testing
# "what does level 50 feel like against this boss"). Without it, max stats only
# recomputed at _ready() and inside level_up(), so editing level any other way
# left the three maxima stale at whatever they were before, not matching the new
# level at all. It fires during the class's own initial declaration too, before
# _set_stat_curve() has set this class's real hp_base/hp_per_lvl — harmless,
# since _ready() calls it again afterwards in the correct order.
#
# IT USED TO CALL _fill_all_resources() HERE TOO, AND THAT WAS A LOADED GUN.
#
# _fill_all_resources() sets hp = max_hp, mana = max_mana, stamina = max_stamina
# unconditionally. CharacterData.load_character_state() assigns every key of
# SAVEABLE_STATS in turn, and `level` is the FIRST key in that dictionary — so
# every single load fired a full refill of all three pools.
#
# It was invisible because hp, max_hp, mana, max_mana, stamina and max_stamina
# all sit further down the same dictionary and overwrote it a few iterations
# later. Which means the whole "what was full stays full, what was hurt stays
# hurt" rule below — the death penalty, the server's healing reconciler, the
# point of not refilling on a loading screen — was resting on the INSERTION
# ORDER OF A CONST DICTIONARY IN ANOTHER FILE. Move `hp` above `level`, or add
# a key before it, and every login silently becomes a free full heal again.
#
# Nothing could have caught that. There is no symptom until the order changes,
# and then the symptom is "the game feels generous". So the refill is gone from
# here and lives only where it is actually meant: level_up(). The Inspector case
# this setter exists for wants the MAXIMA to follow the level, not the pools to
# top themselves up.
#
# _test_only_levelling_up_refills() holds it.
var level: int = 1:
	set(value):
		level = value
		_recompute_max_stats()
var xp: int = 0
var xp_next: int = int(GameConstants.XP_BASE)


# =============================================================================
# STAT CURVE CONSTANTS
# =============================================================================

var hp_base:    int = 20
var hp_per_lvl: int = 0

var mana_base:    int = 0
var mana_per_lvl: int = 0

var stam_base:    int = 100
var stam_per_lvl: int = 0


# =============================================================================
# CORE STATS
# =============================================================================

var max_hp: int = 20
var hp: int = 20

var max_mana: int = 0
# INFINITE MANA (0.180.0, GameState.infinite_mana): while the owner's switch
# is on, any write is full - a spend is undone where it happens, so a cost
# check later the same tick still passes. Rank asked every write.
var mana: int = 0:
	set(value):
		mana = max_mana if GameState.infinite_mana and Api.role_at_least(Api.GOD_MODE_MIN_ROLE) \
			else value

var max_stamina: int = 100
var stamina: int = 100


# =============================================================================
# CURRENCY
# =============================================================================

var gold: int = 0

var lusions: int:
	get:
		return CharacterData.get_account_lusions()
	set(value):
		CharacterData.set_account_lusions(value)


# =============================================================================
# SKILLS
# =============================================================================

var attack: int = 1;   var attack_xp: int = 0;   var attack_xp_next: int = 100
var defense: int = 1;  var defense_xp: int = 0;  var defense_xp_next: int = 100
var agility: int = 1;  var agility_xp: int = 0;  var agility_xp_next: int = 100
var magic: int = 1;    var magic_xp: int = 0;    var magic_xp_next: int = 100
var fishing: int = 1;  var fishing_xp: int = 0;  var fishing_xp_next: int = 100
var cooking: int = 1;  var cooking_xp: int = 0;  var cooking_xp_next: int = 100


# =============================================================================
# MOVEMENT
# =============================================================================

# WAS 75, WHICH WAS SLOWER THAN SIX OF THE SEVEN ENEMIES.
#
# Enemy move speeds run 45 (large poison slime) to 90 (electric sprite), with
# most between 75 and 85. At 75 the player could never break contact with
# anything but the large slime, so every fight was stand-and-trade or spend
# stamina — no repositioning, no kiting, no backing off to heal. For a game
# with a 110 HP mage that is not a difficulty choice, it is a missing verb.
#
# 90 is parity with the fastest thing in the game and above the other six. The
# electric sprite keeps its identity as the one enemy that can run you down;
# everything else can be walked away from.
#
# The real speed is this plus (agility - 1) * PlayerStats.AGILITY_SPEED_PER_LEVEL
# (1 a level since 0.25.1, 10 before - playerstats.gd says why). That term used
# to be decorative — see the agility block in _handle_movement() for why.
# Each class sets its own (CLASS_SPEED, 140-200) in _ready().
@export var speed := 90
var last_direction := Vector2.DOWN
var is_attacking := false

# NEW: whether entering is_attacking freezes movement. defaults to true so
# mage/tank/healer keep their existing behavior untouched. warrior sets this
# to false in its own _ready() so it can keep walking during its swing —
# melee classes with cursor-aim attacks don't need the WASD-lock that made
# sense for the old fixed-4-direction swing.
@export var attack_locks_movement: bool = true

# WADING THROUGH ENEMIES.
#
# The player is NOT solid to enemies and enemies are NOT solid to the player -
# no mask on either side names the other's layer. You walk through them. What
# stops that feeling like walking through fog is the two knobs below: being
# inside a body slows you down, and bodies you walk into get displaced.
#
# THIS REPLACED A SHOVE THAT CAUSED THE THING IT WAS MEANT TO PREVENT.
# Enemies used to be solid to the player one-way, so an enemy could stand in
# your space while you could not move through it, and _shove_blocking_enemies()
# compensated by pushing it at 1.6x ITS OWN CHASE SPEED - explicitly tuned to
# always win the race. Walking into an enemy therefore shoved it clear, freed
# the space, let you advance, and shoved again: that stop-start loop was the
# "latching", and riding a body being moved faster than you walk was the free
# speed. The arms race only existed because a losing push meant being pinned.
# Nothing here can pin you, so nothing here has to win.

# HOW MUCH SPEED THE FIRST BODY COSTS YOU, as a fraction. This is the weight.
@export var enemy_wade_drag: float = 0.30

# ...and each additional body you are standing inside on top of that. A poison
# slime splits into eight, and walking into all eight should feel like walking
# into all eight.
@export var enemy_wade_drag_per_extra: float = 0.10

# The floor, so a crowd slows you rather than trapping you. Pinning is the one
# failure mode this whole approach exists to rule out.
@export var enemy_wade_min_speed: float = 0.45

# HOW FAST A BODY YOU ARE INSIDE GETS PUSHED ASIDE, as a fraction of YOUR
# current speed - never of the enemy's, which is the mistake the old shove made.
# Below 1.0 means you always out-pace what you displace, so there is nothing to
# ride. It can afford to lose to an enemy walking back in, because losing just
# means you wade past it instead of being stopped by it.
@export var enemy_wade_push_ratio: float = 0.6

# A trickle of push while you are standing still, so a pack converging on you
# settles into a ring instead of stacking eight sprites on one pixel.
@export var enemy_wade_idle_push: float = 18.0

# How much of the push goes sideways rather than straight away, so bodies part
# around your shoulders instead of being bulldozed along in front of you.
@export var enemy_wade_sidestep: float = 0.5

# How wide the "inside a body" test is, in pixels, measured from your origin.
@export var enemy_wade_radius: float = 14.0


# =============================================================================
# SPRINT
# =============================================================================

# 1.5 since 0.25.1; 2.0 doubled a level-99 walk into 2,360 px/s (see
# PlayerStats.AGILITY_SPEED_PER_LEVEL).
@export var sprint_speed_multiplier: float = 1.5
# 8 since 0.117.0 (it was 15): a warrior's 80 stamina is 10 seconds of
# sprint, not 5.3 - the owner, "speed up the game even more".
@export var sprint_stamina_drain_per_sec: float = 8.0
# NEW: agility XP granted per second of actual sprinting. universal here
# (not warrior-specific) since sprinting itself is shared base-class
# movement, not tied to any one class's kit.
@export var sprint_agility_xp_per_sec: float = 1.0

# AGILITY XP FOR ORDINARY MOVEMENT, per 1000 pixels travelled.
#
# Sprinting was the ONLY source of agility XP in the whole codebase, and
# agility 2 costs 100 XP at 1 XP/sec. With a warrior's 80 stamina draining at
# 15/sec, one full bar buys 5.3 seconds of sprint — so a single agility level
# was about nineteen complete stamina bars of pure running, and a mage's 40
# stamina made it thirty-eight. Nobody was ever going to do that.
#
# Which meant (agility - 1) * 10 was permanently zero and the player's real
# speed was the base, forever. The stat existed, was displayed, was saved, and
# did nothing.
#
# At 90 px/sec this is roughly one point every eleven seconds of walking —
# slow enough to still be a reward, fast enough to actually arrive. Sprinting
# earns this AND the per-second rate above, which is the right shape: running
# hard should train running.
@export var agility_xp_per_1000_px: int = 3

var _sprint_drain_accumulator: float = 0.0
var _sprint_agility_xp_accumulator: float = 0.0

# Banked in pixels, spent in thousands. Batched rather than awarded per frame:
# gain_agility_xp() saves the character (once a frame since 0.174.4, _save_soon())
# and reports to the server every time.
var _agility_distance_accumulator: float = 0.0
var _is_sprinting: bool = false


# =============================================================================
# REGEN
# =============================================================================

# CHANGED: regen is a PERCENTAGE of each stat's own maximum per second, not a
# flat points-per-second.
#
# WHY: regen_rate was a flat 1.0 while mana_per_lvl adds 16 every level. At
# level 22 the mage had 586 max mana and recovered one point a second — nine
# minutes and forty-six seconds for a full bar, and worse every single level
# after. The pool kept growing; the tap never widened. A flat rate means the
# game gets slower the longer you play it, which is the opposite of what
# levelling is supposed to feel like.
#
# As a percentage, time-to-full is CONSTANT at every level: a level 1 mage and
# a level 50 mage both fill in the same wall-clock time.
#
# 0.0333 ≈ 1/30, so empty to full is about half a minute (a minute until 0.118.0).
#
# THE DEFAULTS COME FROM PlayerStats NOW, and are no longer literals here. The
# server reconciles healing against these rates (see _report_unexplained_heals
# in app.py), exportgamedata.gd carries them across, and a second copy of
# 0.0167 in this file would be exactly the drift gameconstants.gd was created
# to stop — the XP formula lived in two places, they disagreed, and the
# sanitiser started rewriting honest saves.
#
# Still exports, so a scene can still tune them. Nothing does today, and
# anything that did would be tuning away from the number the server checks
# against — which is worth knowing before you do it.
@export var regen_percent_per_second: float = PlayerStats.REGEN_PERCENT_PER_SECOND

# Floor for small pools (PlayerStats.REGEN_MINIMUM_PER_SECOND, 2 a second since
# 0.118.0).
@export var regen_minimum_per_second: float = PlayerStats.REGEN_MINIMUM_PER_SECOND

@export var idle_threshold: float = PlayerStats.REGEN_IDLE_THRESHOLD

var _idle_timer: float = 0.0

# One accumulator PER STAT, because they have different maximums and therefore
# different rates. A single shared counter can only ever hand the same number
# of points to a 586-mana pool and a 100-stamina pool, which is precisely the
# flat-rate problem in miniature.
#
# They exist because regen is fractional per frame: at 9.8/sec and 80 ticks a
# second each tick earns 0.12 of a point. Accumulating and spending whole
# points keeps hp/mana/stamina as integers without rounding the regen away.
var _regen_hp_accumulator: float = 0.0
var _regen_mana_accumulator: float = 0.0
var _regen_stamina_accumulator: float = 0.0


# =============================================================================
# DEATH AND REVIVE
# =============================================================================

var is_dying: bool = false
# DOWN IN A FORGE PARTY (0.160.0, forgerun.gd _go_down()): waiting by the
# anvil while the party holds on - nothing lands, nothing trains, no attack,
# and a kill your blows had a share in pays nothing (BaseEnemy._die()).
var down_in_run: bool = false

# This character's effects node (statuseffects.gd), made in _ready(). Null on
# a body that never entered the tree; every effects_*() below answers "none"
# then.
var status_effects: Node = null

@export var hit_flash_duration: float = 0.15


# =============================================================================
# INVENTORY
# =============================================================================

var inventory_data: Array = []

# NEW: which pet (an item_id, e.g. "petsniper") is currently active, if
# any. "" means no active pet. a String, not a node reference — nodes
# don't survive scene changes, this does, since it's handled specially in
# CharacterData.gd's save/load (outside the int-only SAVEABLE_STATS loop).
var active_pet_id: String = ""

# WHAT THIS CHARACTER IS WEARING: {slot_name: item_id}, e.g.
# {"weapon": "ironsword", "helm": "ironhelm"}. An absent key is an empty slot;
# there is no "" placeholder, because a dictionary already has a word for that.
#
# A SLOT POINTS AT A BAG ITEM. IT DOES NOT HOLD ONE.
#
# The alternative — moving the item out of the backpack into an equipment
# container — was considered and rejected, and the reason is that it creates a
# second place an item can be. Every path that touches the bag then has to
# remember the other one: selling, banking, dropping, trading, the death
# penalty, the save. Miss one and the item is in both places or neither, which
# is the duplication bug this genre ships at least once.
#
# Holding only the id means there is nothing to keep in step. Your sword is in
# your bag whether or not you are swinging it. Equipping is one assignment,
# unequipping is one erase, and swapping moves nothing at all.
#
# THE PRICE, PAID IN ONE PLACE. A slot can name an item you no longer have —
# you sold the sword you were holding. CharacterData is where that is
# reconciled, in save_character_state() and in the sanitizer, because those are
# the two moments the bag is actually known: player.inventory_data is assigned
# once at load and never updated, since the live bag lives in the HUD's
# inventory container. A prune written here would read a stale list.
#
# Persisted per character slot by CharacterData, and forwarded to the server's
# saves.equipment column by ServerStorage — the same treatment active_pet_id
# gets above, for the same reason: it is a String map, not an int stat, so it
# falls outside the SAVEABLE_STATS loop and has to be handled explicitly.
var equipped: Dictionary = {}


# =============================================================================
# UI REFERENCES
# =============================================================================

var gold_label: Label = null
var lusions_label: Label = null


# =============================================================================
# SIGNALS
# =============================================================================

signal took_damage(amount: int, type: String)
signal died()
signal xp_gained_signal(amount: int)
signal gold_changed_signal(amount: int)
signal lusions_changed_signal(amount: int)
signal moved(position: Vector2, direction: String)


# =============================================================================
# LIFECYCLE
# =============================================================================

func _ready() -> void:
	add_to_group("player")
	# THE EFFECTS NODE (0.77.0), before anything can hit you. Every hazard
	# reaches it through StatusEffects.apply_to(), which finds it by name.
	status_effects = StatusEffects.attach(self)
	# The mouse leaving the game window: aim where the character faces until it
	# is back (THE CURSOR, WHEN THERE IS ONE).
	if not get_window().mouse_exited.is_connected(_on_pointer_left_window):
		get_window().mouse_exited.connect(_on_pointer_left_window)
	# A MEAL'S BUFF BEGINNING OR ENDING MOVES THE MAXIMA (0.74.0). FoodBuff is
	# an autoload and outlives this node; the connection goes with the node
	# when a door frees it.
	if not FoodBuff.changed.is_connected(refresh_food_stats):
		FoodBuff.changed.connect(refresh_food_stats)

	_set_stat_curve()
	_set_skill_proficiency()
	CharacterData.load_character_state(self)

	# WHAT THIS USED TO BE, AND WHY IT WAS WRONG:
	#
	#     CharacterData.load_character_state(self)
	#     _recompute_max_stats()
	#     _fill_all_resources()          # hp = max_hp, unconditionally
	#
	# The load read your saved health and the next line but one threw it away.
	# _ready() runs on every scene load, so walking from town to the field at
	# 1 hp put you in the field at full — and characterdata.gd's own comment
	# had already noticed, in passing, that the saved values have "zero live
	# effect". It was an ordering accident, not a design.
	#
	# It made three other things meaningless at once: potions, because a door
	# heals better; the death penalty, because dying is only expensive if
	# damage persists; and the server's stored hp, which /api/player/status now
	# reconciles against regeneration and authorised potions — a check that
	# cannot mean anything while the client refills on a loading screen.
	#
	# THE RULE THAT REPLACES IT: what was full stays full, what was hurt stays
	# hurt.
	#
	# It has to be "was it full", not "is there a save", because a brand new
	# character is not a blank slot — characterdata.gd seeds one from
	# SAVEABLE_STATS with hp 100 and max_hp 100, and _recompute_max_stats()
	# below is about to raise that ceiling to whatever the class curve says.
	# Testing for a saved value would start every new warrior on 100 of 180.
	# Testing for fullness gets them to 180, keeps a wounded character's exact
	# number, and survives a levelled-up or rebalanced maximum for free.
	var was_full_hp: bool = hp >= max_hp
	var was_full_mana: bool = mana >= max_mana
	var was_full_stamina: bool = stamina >= max_stamina

	_recompute_max_stats()

	# ZERO MEANS DEAD, AND IT SURVIVES A LOGOUT NOW.
	#
	# WHAT THIS USED TO BE:
	#
	#     hp = max_hp if (was_full_hp or hp <= 0) else clampi(hp, 0, max_hp)
	#
	# A character stored at 0 stood up at full, on the reasoning that the
	# alternative is spawning a corpse that dies again on its first frame. The
	# reasoning was right about the symptom and wrong about the cure, and it
	# cost the whole death penalty.
	#
	# BECAUSE DYING WAS A SCREEN, NOT A STATE. gameover.gd applies the penalty
	# — carry gold cleared, carry items cleared — only when you press "return to
	# character select". Logging out never reached it. So: die, quit, log back
	# in, and _ready() handed the character back alive and whole with every item
	# still in the bag. Confirmed by doing it.
	#
	# It also made the server's healing reconciler fire on an honest player: a
	# zero-to-full refill with no kill, no revive and no consume behind it looks
	# exactly like a client inventing health, because from the server's side
	# that is all it is. See E-9.
	#
	# THE SERVER ALREADY KNEW. Stored hp is 0 and has been all along — nothing
	# new has to be recorded or trusted. The client simply has to stop papering
	# over it, which is what the line below does.
	#
	# _died_before_load is acted on one frame later, by the deferred call at the
	# end of _ready() below - not by the world scene, which is what this note
	# used to claim and no longer does. The deferral is the point either way:
	# changing scenes from inside _ready() is how you get "Parent node is busy
	# setting up children". The game over screen is the only way out of hp 0,
	# whether you got there by dying just now or by logging back in afterwards.
	_died_before_load = hp <= 0
	hp = max_hp if was_full_hp else clampi(hp, 0, max_hp)
	mana = max_mana if (was_full_mana or mana < 0) else clampi(mana, 0, max_mana)
	stamina = max_stamina if (was_full_stamina or stamina < 0) else clampi(stamina, 0, max_stamina)

	# NEW: re-spawn the active pet (if any) on every scene load — this is
	# what actually makes a pet survive a scene transition, since the old
	# pet node itself gets freed along with the rest of the old scene.
	# active_pet_id is just a string (an item_id), not a node reference,
	# which is exactly why it CAN survive — see CharacterData.gd's
	# save_character_state()/load_character_state() for where it persists.
	_restore_active_pet()

	# THE MAP FILLS IN AS YOU WALK. Deferred because current_scene is not
	# necessarily set while a child's _ready() is running, and WorldMap reads
	# it to work out which area this is.
	_prepare_world_map.call_deferred()

	if has_node("animatedsprite2d"):
		$animatedsprite2d.play("idledown")
		if not $animatedsprite2d.animation_finished.is_connected(_on_animatedsprite2d_animation_finished):
			$animatedsprite2d.animation_finished.connect(_on_animatedsprite2d_animation_finished)

	_setup_carried_light()
	_setup_nameplate()
	snap_camera()


# =============================================================================
# CARRIED LIGHT  (a torch that follows the player through dark scenes)
# =============================================================================
#
# ATTACHED IN CODE, NOT IN THE FOUR CLASS SCENES, on purpose. warrior, mage,
# tank and healer are separate .tscn files; a light placed in each is four
# copies of one decision, and the first tuning pass would drift three of them.
# Here it is instanced once and every class inherits it.
#
# ON ONLY IN DARK SCENES, decided automatically. A scene that wants to be dark
# darkens itself with a CanvasModulate (the crypt's cryptambience, and now the
# field). If the current scene has one, the player lights their surroundings;
# if it does not, the light stays off so a fully-lit town is not washed out by
# an additive light nobody asked for. No per-scene wiring, nothing to keep in
# sync - add a CanvasModulate to a new dark room and the player is lit there too.

	# ALREADY DEAD WHEN LOADED -> STRAIGHT TO THE SCREEN.
	#
	# DEFERRED, because changing scenes from inside _ready() gives you "Parent
	# node is busy setting up children" - the tree is mid-build and cannot be
	# torn down from within it.
	#
	# is_dying IS SET TOO, and it is doing real work rather than decorating: it
	# is one frame from here to the deferred call, and a character sitting at 0
	# hp for a frame is a character _physics_process() will happily regenerate,
	# move, or run take_damage() on. The flag is what every one of those already
	# checks.
	if _died_before_load:
		is_dying = true
		if OS.is_debug_build():
			print("[PLR]  loaded at 0 hp - dead before this session, to game over")
		call_deferred("_change_to_game_over")

func snap_camera() -> void:
	"""Puts the camera on the player now rather than at its next physics tick.

	The class scenes run their Camera2D on the physics clock (process_callback
	0), which is right for interpolation and wrong for an arrival: the first
	frame of an area is often drawn before the first tick, and it was drawn
	with no camera at all - the map from its corner, unzoomed. Measured on
	4.6.1 with a real renderer: canvas origin (0, 0) on the first frame of
	every arrival, (640, 360) from the next. A flash on the desktop; a tenth of
	a second of the wrong map in a browser, where it was first seen."""
	var camera: Camera2D = get_node_or_null("camera2d") as Camera2D
	if camera == null or not camera.is_inside_tree():
		return
	camera.reset_smoothing()
	camera.force_update_scroll()


func _setup_carried_light() -> void:
	if not is_instance_valid(_carried_light):
		_carried_light = PLAYER_LIGHT_SCENE.instantiate()
		add_child(_carried_light)
	_carried_light.enabled = false
	# The scene's CanvasModulate may not be in the tree the same frame this
	# player is added to it, so decide one idle frame later, once the world
	# scene is fully built. Each world scene spawns a fresh player, so this
	# re-runs on every scene change - which is exactly what re-checks the dark.
	_update_carried_light.call_deferred()


func set_carried_light(on: bool) -> void:
	# Public override for anything that should force the light regardless of the
	# scene - a torch item, a scripted beat. Leave it unused and scenes decide.
	if is_instance_valid(_carried_light):
		_carried_light.enabled = on


func _update_carried_light() -> void:
	if is_instance_valid(_carried_light):
		_carried_light.enabled = _scene_is_dark()


func _scene_is_dark() -> bool:
	var scene: Node = get_tree().current_scene
	return scene != null and _first_canvas_modulate(scene) != null


func _first_canvas_modulate(node: Node) -> CanvasModulate:
	if node is CanvasModulate:
		return node
	for child in node.get_children():
		var found: CanvasModulate = _first_canvas_modulate(child)
		if found != null:
			return found
	return null


func _physics_process(_delta):
	# WAS ANYONE THERE THIS FRAME. Stamped before every early return, for the
	# same reason the attack poll below is: a question about the player, not
	# about the character, and dying or being locked out does not make someone
	# leave the keyboard.
	_stamp_input()
	_watch_pointer()

	# Sampled FIRST, before any early return below, because the left-click
	# edge detector has to see every frame. If it only ran when the player was
	# alive and idle, a click held through a death or an attack lockout would
	# look like a fresh press the instant that block lifted. Every class used
	# to carry its own copy of this comment and its own copy of the tracker.
	var attack_pressed: bool = _poll_attack_pressed()

	# AND NOT WHILE TYPING EITHER. "attack" is bound to SPACE, and this is a
	# poll - a focused text box consumes key EVENTS but a poll reads the
	# keyboard directly, so every space in a chat message swung the weapon.
	#
	# DISCARDED AFTER THE POLL, NEVER INSTEAD OF IT. _poll_attack_pressed()
	# holds the left-click edge detector and its own comment says it must run
	# exactly once per physics frame; skipping the call would make a held
	# button fire twice the moment the box lost focus.
	if attack_pressed and _typing_in_ui() and not TouchControls.holds(&"attack"):
		attack_pressed = false
	# Nor under the loading screen (0.178.0): the world is not shown yet.
	if GameState.loading_screen:
		attack_pressed = false

	if is_dying:
		velocity = Vector2.ZERO
		move_and_slide()
		return

	# CHANGED: only freeze movement during an attack if this class opts into
	# it (attack_locks_movement). warrior sets this false so it can walk
	# while swinging; mage/tank/healer keep the old frozen behavior.
	if is_attacking and attack_locks_movement:
		move_by_push_only()
		_set_active()
		return

	if attack_pressed:
		attack_action()
		return

	var direction: Vector2 = _read_move_direction()

	# WALKING NO LONGER STOPS REGENERATION (0.117.0). The owner: "we need to
	# speed up the game even more". Every step used to call _set_active(),
	# so health, mana and stamina came back only standing still - about a
	# minute a bar between fights. Attacking, casting and being hit still
	# stop it (_set_active() in each); sprinting stops stamina's
	# (_tick_regen()). The server already allows regeneration over the whole
	# elapsed time (PlayerStats.REGEN_IDLE_THRESHOLD's note).
	if direction != Vector2.ZERO:
		var wants_sprint: bool = Input.is_action_pressed("sprint") and stamina > 0 \
			and effects_let_sprint()
		_is_sprinting = wants_sprint

		var base_speed: float = speed + (agility - 1) * PlayerStats.AGILITY_SPEED_PER_LEVEL
		var actual_speed: float = base_speed * sprint_speed_multiplier if _is_sprinting else base_speed
		velocity = direction.normalized() * actual_speed * effects_speed_scale()

		if _is_sprinting:
			_sprint_tick(_delta)

		# CHANGED: guard against stomping an in-progress attack animation,
		# same as the idle guard below. previously this fired every physics
		# frame while a movement key was held, which would immediately
		# overwrite the warrior's swing animation with the walk animation
		# since warrior no longer freezes movement during attacks. because
		# looping animations never fire animation_finished, that left
		# is_attacking permanently stuck true — locking out all future
		# attacks and leaving the sprite stuck on a looping walk/idle frame.
		# now: movement (velocity/position) still happens every frame, but
		# the ANIMATION stays on the attack swing until it finishes, then
		# reverts to reflecting walk/idle normally.
		if has_node("animatedsprite2d") and not is_attacking \
				and not effects_still_sprite($animatedsprite2d):
			$animatedsprite2d.play(get_walk_animation(direction))
			$animatedsprite2d.speed_scale = sprint_speed_multiplier if _is_sprinting else 1.0
		last_direction = direction
		take_step()
		moved.emit(global_position, str(last_direction))
	else:
		velocity = Vector2.ZERO
		_stop_sprint()
		if has_node("animatedsprite2d") and not is_attacking \
				and not effects_still_sprite($animatedsprite2d):
			$animatedsprite2d.play(get_idle_animation())
			$animatedsprite2d.speed_scale = 1.0

	# WHO AM I STANDING INSIDE. Sampled once and reused for both halves of the
	# wade, so the bodies that slow you down are exactly the bodies you displace.
	var wading: Array[CharacterBody2D] = _enemies_overlapping()
	if not wading.is_empty():
		velocity *= _wade_drag_factor(wading.size())

	# Captured BEFORE the move so agility can be paid on ground actually
	# covered — see _accrue_agility_from_travel() below.
	var position_before: Vector2 = global_position

	# A SHOVE OR A PULL rides on this move and comes off after it (0.77.0).
	var push: Vector2 = effects_push()
	velocity += push
	move_and_slide()
	velocity -= push
	_displace_wading_enemies(wading, _delta)

	_accrue_agility_from_travel(global_position.distance_to(position_before))

	_tick_regen(_delta)


# =============================================================================
# THE STEPS EVERY CLASS'S LOOP TAKES
# =============================================================================
#
# Tank replaces _physics_process() with its own (a heavier, eased walk), so
# anything written inline in the loop above is a rule the tank silently does
# without. It did, on day 1: its copy never noted a key press, so three minutes
# after launch the tank counted as away and earned no defence or agility XP at
# all; it never paid agility for sprinting or for ground covered, never
# uncovered the map, and walked and toggled its aura while chat was being
# typed in. Each step lives here once, and both loops call it.

func _watch_pointer() -> void:
	"""THE CURSOR, WHEN THERE IS ONE: it is on the game once it moves there.
	Not on a touch screen: the cursor there is the first finger, copied, and
	stays where it last lifted (touchcontrols.gd) - so a key pressed after it
	aims the way the character faces until a real mouse moves."""
	if not is_inside_tree():
		return
	var now: Vector2 = get_viewport().get_mouse_position()
	if TouchControls.active:
		pointer_on_game = false
	elif _pointer_was.x >= 0.0 and now != _pointer_was:
		pointer_on_game = true
	_pointer_was = now


func _on_pointer_left_window() -> void:
	pointer_on_game = false


func aim_point() -> Vector2:
	"""Where an attack made now aims, in the world: the cursor while there is
	one on the game, or KEYBOARD_AIM_REACH ahead the way the character faces
	(THE CURSOR, WHEN THERE IS ONE). On a touch screen, a finger on the world,
	a dragged button or the nearest monster first (touchcontrols.gd, THE
	AIM), and the facing when there is none of those."""
	if TouchControls.active:
		var touched: Variant = TouchControls.aim_for(self)
		if touched != null:
			return touched
	elif pointer_on_game:
		return steady_mouse_position()
	var facing: Vector2 = last_direction if last_direction.length_squared() > 0.0001 else Vector2.DOWN
	return global_position + facing.normalized() * KEYBOARD_AIM_REACH


# =============================================================================
# NOT THROUGH WALLS (0.69.1)
# =============================================================================
# The owner, in the Big Field: "players can attack enemies through doors/
# walls". Every attack found what it hit by overlap or by distance, so a
# swing's box, a spike, an aura or a blast reached through masonry and closed
# crypt doors. Every one now asks can_hit() before it hurts anything, and a
# spell or a throw aimed past a wall lands this side of it
# (reach_short_of_wall()). Targets.clear_between() holds the rule.

func can_hit(target: Node, from: Variant = null) -> bool:
	"""May an attack of this character's touch `target`? Made from its body,
	or from `from` - the middle of the spell, blast or blade doing the
	hitting. The line to the target's body must be clear of walls, doors and
	solid props. Never from the node origin, which can be inside the wall
	this character is pressed against (Targets.body_point())."""
	var start: Vector2 = Targets.body_point(self) if from == null else from
	return Targets.can_reach(self, start, target)


func reach_short_of_wall(point: Vector2) -> Vector2:
	"""`point`, or as far toward it from this character's body as it can go
	before a wall: where a spell or a throw aimed past one lands."""
	return Targets.short_of_wall(self, Targets.body_point(self), point)


func steady_mouse_position() -> Vector2:
	"""THE CURSOR IN THE WORLD AS IT IS THIS TICK - not as the last drawn frame
	had it.

	The owner: "when moving left and right that ball wobbles ... if my mouse is
	not moving and the ball is wobbling means there is a tiny issue". It was.
	get_global_mouse_position() maps the cursor through the canvas transform
	the last DRAWN frame used, and with physics interpolation on that is the
	camera part-way between two ticks; the aim is worked out on a tick, from
	this tick's global_position. Walking, the two are apart by a share of a
	step that changes every frame - 60 frames to 80 ticks is a four-tick beat -
	so the direction to a cursor that never moved swung back and forth: 0.44
	degrees with the cursor across the screen, several with it beside you.

	So the cursor's place on the screen is kept, and the screen is put where
	the camera is THIS tick: the camera's own node, which rides this body
	(Camera2D.get_screen_center_position() will not do - it answers with the
	drawn, in-between centre too, measured on 4.6.1), held to its limits as
	the camera holds itself. Standing still, or with no camera of ours, it is
	the plain mouse position."""
	return _as_this_tick(get_global_mouse_position())


func world_point_at(screen: Vector2) -> Vector2:
	"""A point on the screen - a finger's, on a touch screen - in the world as
	it is this tick, by steady_mouse_position()'s rule."""
	return _as_this_tick(get_canvas_transform().affine_inverse() * screen)


func _as_this_tick(raw: Vector2) -> Vector2:
	"""A point mapped through the last drawn frame's canvas, moved to where the
	camera is this tick (steady_mouse_position())."""
	return raw + _tick_shift()


func _tick_shift() -> Vector2:
	"""How far the camera is this tick from where the last drawn frame had it:
	added to a point read through the drawn canvas, it is where it is now."""
	var camera: Camera2D = get_node_or_null("camera2d") as Camera2D
	if camera == null or not camera.is_inside_tree() or not camera.is_current():
		return Vector2.ZERO
	var view: Rect2 = get_viewport().get_visible_rect()
	var drawn_centre: Vector2 = get_canvas_transform().affine_inverse() * view.get_center()
	return camera_centre(camera, camera.global_position + camera.offset, view.size) - drawn_centre


static func camera_centre(camera: Camera2D, wanted: Vector2, view_size: Vector2) -> Vector2:
	"""Where `camera` puts the middle of the screen when it would put it at
	`wanted`: held to its limits as Godot holds it - inside them, and IN THE
	MIDDLE OF THEM on an axis where they are no wider than the view.

	THE MIDDLE (0.112.1). The owner: "having directional errors in the
	minigame". The Descent holds the camera to its room, 640 x 408, and the
	owner plays zoomed out: at 2x and below the view is as wide as the room or
	wider, Godot centres the room, and this said the camera was on the player
	- every swing aimed at the cursor went off by up to 287 px of the world
	(zz/aimcheck). A view no wider than the room was always right."""
	var centre: Vector2 = wanted
	if "limit_enabled" in camera and not bool(camera.get("limit_enabled")):
		return centre
	var half: Vector2 = view_size / camera.zoom / 2.0
	var lows := Vector2(camera.limit_left, camera.limit_top)
	var highs := Vector2(camera.limit_right, camera.limit_bottom)
	for axis in 2:
		if highs[axis] - lows[axis] > half[axis] * 2.0:
			centre[axis] = clampf(centre[axis], lows[axis] + half[axis], highs[axis] - half[axis])
		else:
			centre[axis] = (lows[axis] + highs[axis]) / 2.0
	return centre


func screen_point_of(world_point: Vector2) -> Vector2:
	"""A point in the world on the screen as it is this tick - world_point_at()
	the other way round."""
	return get_canvas_transform() * (world_point - _tick_shift())


func _stamp_input() -> void:
	"""Somebody is at the keyboard this frame. is_afk() reads it, and every
	gain_*_xp() asks is_afk() through _xp_is_earned()."""
	if Input.is_anything_pressed():
		_last_input_ms = Time.get_ticks_msec()


func _read_move_direction() -> Vector2:
	"""WASD as a direction, or none while a text box has the keyboard.

	NOT WHILE TYPING. Movement is polled, and a poll does not know that a text
	box has the keyboard - so typing "wade" into a search field walked the
	character up, left, right and away. Key EVENTS were already safe: a focused
	LineEdit consumes them before _unhandled_input sees them. Only the poll
	leaked."""
	var direction := Vector2.ZERO
	# NOT UNDER THE LOADING SCREEN (0.178.0, loadingscreen.gd): a key held
	# through the load would walk a player nobody can see yet.
	if GameState.loading_screen:
		return direction
	if _typing_in_ui():
		# THE THUMBS STILL WALK (0.93.1): only the keys a text box is taking
		# are ignored; the stick's are TouchControls.holds().
		if TouchControls.holds(&"move_right"): direction.x += 1
		if TouchControls.holds(&"move_left"):  direction.x -= 1
		if TouchControls.holds(&"move_down"):  direction.y += 1
		if TouchControls.holds(&"move_up"):    direction.y -= 1
		return direction
	if Input.is_action_pressed("move_right"): direction.x += 1
	if Input.is_action_pressed("move_left"):  direction.x -= 1
	if Input.is_action_pressed("move_down"):  direction.y += 1
	if Input.is_action_pressed("move_up"):    direction.y -= 1
	return direction


func _sprint_tick(delta: float) -> void:
	"""One frame of sprinting: stamina out, agility XP in.

	Both fractional and banked in whole points, because the drain and the XP
	are a few points a second and gain_agility_xp() takes an int. Only called
	while actually sprinting - moving, with stamina left - so standing still
	holding the key grants nothing."""
	_sprint_drain_accumulator += sprint_stamina_drain_per_sec * delta
	if _sprint_drain_accumulator >= 1.0:
		var drain_amount: int = int(_sprint_drain_accumulator)
		_sprint_drain_accumulator -= drain_amount
		stamina = max(0, stamina - drain_amount)

	_sprint_agility_xp_accumulator += sprint_agility_xp_per_sec * delta
	if _sprint_agility_xp_accumulator >= 1.0:
		var xp_amount: int = int(_sprint_agility_xp_accumulator)
		_sprint_agility_xp_accumulator -= xp_amount
		gain_agility_xp(xp_amount)


func _stop_sprint() -> void:
	_is_sprinting = false
	_sprint_drain_accumulator = 0.0
	_sprint_agility_xp_accumulator = 0.0


# =============================================================================
# AGILITY FROM COVERING GROUND
# =============================================================================

func _accrue_agility_from_travel(distance: float) -> void:
	# MEASURED FROM THE POSITION DELTA, not from velocity * delta.
	#
	# Those are the same number right up until something is in the way, and
	# then they are not: holding a key against a wall sets a velocity every
	# frame and moves you nowhere. Paying on intent rather than travel would
	# make standing in a corner the fastest way to train agility in the game.
	#
	# It also means a shove you are losing pays less, which is correct — you
	# did not get anywhere.
	if agility_xp_per_1000_px <= 0 or distance <= 0.0:
		return

	_agility_distance_accumulator += distance
	if _agility_distance_accumulator < 1000.0:
		return

	# Batched. gain_agility_xp() reports to the server and saves the
	# character (once a frame, _save_soon()) on every call, so awarding per
	# frame would be a report and a save per frame.
	var thousands: int = int(_agility_distance_accumulator / 1000.0)
	_agility_distance_accumulator -= float(thousands) * 1000.0
	gain_agility_xp(thousands * agility_xp_per_1000_px)


# =============================================================================
# WADING THROUGH ENEMIES
# =============================================================================
#
# Neither side is solid to the other: the player's mask does not name the
# enemies layer and no enemy's mask names the player layer. You walk through
# them, and none of the weight below comes from the physics response, because
# there is no collision to respond to.
#
# THAT IS WHY THIS IS A QUERY AND NOT A COLLISION CALLBACK. The function this
# replaced looped over get_slide_collision(), which reports nothing once the
# masks stopped overlapping - so it had quietly become a no-op that still ran
# every frame. Enemies felt like fog, and the code responsible for their weight
# was present, called, and doing nothing. A no-op is harder to notice than a
# crash.
#
# Anything that should not be shoved - the boss, a scripted encounter - goes in
# the "unpushable" group and is skipped.

# Physics layer 4, "enemies" in Project Settings. Layers are 1-indexed in the
# inspector and 0-indexed as bits, so layer 4 is bit 3 is value 8.
const ENEMY_PHYSICS_LAYER := 8

# Built once and mutated. A CircleShape2D is a Resource with a shape on the
# physics server behind it; allocating one per physics frame is 80 a second.
var _wade_shape: CircleShape2D = null
var _wade_query: PhysicsShapeQueryParameters2D = null


func _enemies_overlapping() -> Array[CharacterBody2D]:
	var found: Array[CharacterBody2D] = []
	if enemy_wade_radius <= 0.0:
		return found

	if _wade_query == null:
		_wade_shape = CircleShape2D.new()
		_wade_query = PhysicsShapeQueryParameters2D.new()
		_wade_query.shape = _wade_shape
		_wade_query.collision_mask = ENEMY_PHYSICS_LAYER
		_wade_query.collide_with_bodies = true
		_wade_query.collide_with_areas = false
		# Typed so the assignment does not go through a Variant conversion -
		# exclude is Array[RID] and an untyped literal warns.
		var excluded: Array[RID] = [get_rid()]
		_wade_query.exclude = excluded

	# Only written when it actually changes, so the export stays live-tunable
	# in the remote inspector without a server round trip every frame.
	if not is_equal_approx(_wade_shape.radius, enemy_wade_radius):
		_wade_shape.radius = enemy_wade_radius
	_wade_query.transform = Transform2D(0.0, global_position)

	# THE GROUP CHECK IS NOT REDUNDANT WITH THE MASK. Anything sharing the
	# enemies layer comes back from this query, including a pet that ends up on
	# the wrong layer, and only things actually in the "enemies" group should
	# weigh you down or be pushed aside.
	for hit in get_world_2d().direct_space_state.intersect_shape(_wade_query, 16):
		var body := hit.get("collider") as CharacterBody2D
		if body == null or not is_instance_valid(body):
			continue
		if not body.is_in_group("enemies"):
			continue
		if body.is_in_group("unpushable"):
			continue
		found.append(body)
	return found


func _wade_drag_factor(body_count: int) -> float:
	var drag: float = enemy_wade_drag + enemy_wade_drag_per_extra * float(body_count - 1)
	return clampf(1.0 - drag, enemy_wade_min_speed, 1.0)


func _displace_wading_enemies(bodies: Array[CharacterBody2D], delta: float) -> void:
	# FROM YOUR SPEED, NOT THEIRS - see enemy_wade_push_ratio. A ratio below 1.0
	# means you always out-pace what you displace, so there is nothing to ride,
	# and it can afford to lose to an enemy walking back in because losing means
	# wading past it rather than being stopped by it.
	var push_speed: float = maxf(velocity.length() * enemy_wade_push_ratio, enemy_wade_idle_push)
	if push_speed <= 0.0:
		return

	var travel: Vector2 = velocity.normalized()

	for body in bodies:
		# move_and_slide() ran between the query and here, and queue_free() is
		# deferred, so something killed this frame is still in this array and
		# still passes is_instance_valid() until the frame ends.
		if not is_instance_valid(body):
			continue
		# NOT A MIRROR (shared monsters): another game runs it and says where
		# it stands ten times a second, so a shove here would only be undone
		# there. It still slows you - you are wading through it either way.
		if bool(body.get("net_mirror")):
			continue

		var away: Vector2 = body.global_position - global_position

		# Dead centre, which happens constantly with a pack converging on one
		# point. Choosing a direction per frame would flip-flop and cancel
		# itself out, so it is pinned to the instance id - arbitrary, and stable
		# for as long as that body lives.
		if away.length_squared() < 0.0001:
			var angle: float = float(int(body.get_instance_id()) % 360) * (PI / 180.0)
			away = Vector2.RIGHT.rotated(angle)
		away = away.normalized()

		# PART AROUND THE SHOULDERS, DO NOT BULLDOZE. Straight-away push from a
		# head-on walk points along your own travel direction, which shoves the
		# body ahead of you and keeps it in front the whole way. The sideways
		# component sends it to whichever side it is already leaning toward.
		var tangent := Vector2.ZERO
		if travel != Vector2.ZERO:
			tangent = travel.orthogonal()
			if tangent.dot(away) < 0.0:
				tangent = -tangent

		# move_and_collide() rather than assigning global_position, so a pushed
		# body still respects walls - it cannot be shoved through geometry, it
		# just stops once it is pinned against something solid.
		var push: Vector2 = (away + tangent * enemy_wade_sidestep).normalized()
		body.move_and_collide(push * push_speed * delta)


# =============================================================================
# STAT CURVE — RECOMPUTE FROM LEVEL
# =============================================================================

func _set_stat_curve() -> void:
	pass


# =============================================================================
# SKILL PROFICIENCY  (NEW)
# =============================================================================
# every class trains every skill from the same triggers (attack XP at the
# kill; defense XP from taking damage, in take_damage(); magic XP from any
# spell) — but each class climbs its OWN specialty faster. base class = 1.0
# for all six skills; subclasses override _set_skill_proficiency() to boost
# their specialty: warrior -> attack, tank -> defense, mage/healer -> magic.
#
# THE SERVER'S TABLE IS THE ONE THAT COUNTS (app.py SKILL_PROFICIENCY, the same
# numbers). gain_defense_xp() and gain_magic_xp() scale their on-screen copy by
# this so the bar moves at the rate the server will bank; attack is not scaled
# here at all, because the kill's answer already carries the banked amount and
# apply_server_attack() copies it.
var skill_proficiency: Dictionary = {
	"attack":  1.0,
	"defense": 1.0,
	"agility": 1.0,
	"magic":   1.0,
	"fishing": 1.0,
	"cooking": 1.0,
}

func _set_skill_proficiency() -> void:
	# base implementation: no class bias. subclasses override to boost
	# their specialty — see warrior/tank/mage/healer for actual values.
	pass


# =============================================================================
# DEFENSE TIERS
# =============================================================================
# The tier table and the lookup live in PlayerStats. A `const DEFENSE_TIERS`
# alias used to sit here so `Player.DEFENSE_TIERS` would resolve for outside
# readers; the comment claimed the stats screen was one, and it is not —
# statsscreen.gd computes its own combat rows and never touched it. Nothing
# read the alias, so it is gone. Read PlayerStats.DEFENSE_TIERS directly.
func _get_defense_tier() -> Dictionary:
	return PlayerStats.defense_tier(defense)


func _apply_class_data(data: ClassData) -> void:
	# Copies a class's curve onto this player. Called from each subclass's
	# _set_stat_curve(), which runs before _recompute_max_stats() below.
	#
	# The fields stay as plain vars rather than being read through `data`
	# everywhere, so every existing reference keeps working — this changes where
	# the numbers COME FROM, not how they are used. Same shape as
	# BaseEnemy._apply_enemy_data().
	if data == null:
		# Loud, because the failure is otherwise invisible: the character works,
		# it fights, and it quietly has 20 hp and no mana at every level.
		push_warning("%s: no ClassData — falling back to Player defaults (20 hp, no mana)." % character_name)
		return

	hp_base      = data.hp_base
	hp_per_lvl   = data.hp_per_lvl
	mana_base    = data.mana_base
	mana_per_lvl = data.mana_per_lvl
	stam_base    = data.stam_base
	stam_per_lvl = data.stam_per_lvl


func _recompute_max_stats() -> void:
	# The class curve at this level, plus what is worn. gamedata.max_stats_for()
	# on the server is the same sum over the same fields; if the two ever
	# disagree, the status route clamps this character's hp to the server's
	# figure on its next save.
	#
	# AND WHAT A MEAL ADDS WHILE IT LASTS (0.74.0): a VIGOUR meal's max health,
	# a WISDOM meal's max mana (FoodBuff, the server's copy of the buff in
	# force). The server's bounds add the same buff - see foodbuff.gd.
	max_hp      = PlayerStats.max_for(hp_base,   hp_per_lvl,   level) + equipped_bonus("bonus_max_hp") \
		+ FoodBuff.max_hp()
	max_mana    = PlayerStats.max_for(mana_base, mana_per_lvl, level) + equipped_bonus("bonus_max_mana") \
		+ FoodBuff.max_mana()
	max_stamina = PlayerStats.max_for(stam_base, stam_per_lvl, level)


func refresh_gear_stats() -> void:
	# SOMETHING WAS PUT ON OR TAKEN OFF: move the maxima, and bring the pools
	# down if they now sit above them. Never up - putting on a Vitality amulet
	# raises the ceiling, not the health, the same as a level-up does before its
	# refill. Taking one off at full health leaves you at the lower full.
	#
	# Not folded into _recompute_max_stats(), because that one runs in the
	# middle of CharacterData.load_character_state() through the level setter,
	# before hp has been loaded - clamping there would clamp the wrong number.
	_recompute_max_stats()
	hp = clampi(hp, 0, max_hp)
	mana = clampi(mana, 0, max_mana)
	_on_gear_changed()


func refresh_food_stats() -> void:
	# A MEAL'S BUFF BEGAN, CHANGED OR ENDED (0.74.0) - FoodBuff.changed. The
	# same rule as a gear change: the maxima move, and the pools come down only
	# if they now sit above them. Never up: a VIGOUR meal lifts the ceiling, and
	# the meal's own heal (a separate number, restore_amount) is what fills it.
	# And never to nothing: a buff ending at 230 of 230 leaves 180 of 180, and
	# 40 of 230 stays 40. A character at 0 is dead already and stays so.
	_recompute_max_stats()
	hp = clampi(hp, 0, max_hp)
	mana = clampi(mana, 0, max_mana)


func _on_gear_changed() -> void:
	# FOR THE CLASSES WHOSE WEAPON CAN BE OUT IN THE WORLD. Nothing here; the
	# warrior calls a thrown axe home when it is taken off, and the tank drops
	# its aura when dynamite goes on. Called from refresh_gear_stats(), which
	# is the one place both equip() and unequip() pass through.
	pass


func equipped_bonus(field: String) -> int:
	# One bonus field summed over everything worn: "bonus_max_hp",
	# "bonus_max_mana" or "bonus_damage_percent". Same walk as
	# equipped_armor_value(), and a missing or unknown id adds nothing.
	var total: int = 0
	for slot_name in equipped:
		var data: ItemData = ItemRegistry.get_item(str(equipped[slot_name]))
		if data != null and field in data:
			total += int(data.get(field))
	return total


func _fill_all_resources() -> void:
	hp      = max_hp
	mana    = max_mana
	stamina = max_stamina


# =============================================================================
# REGEN HELPERS
# =============================================================================

func _set_active() -> void:
	# Any action — attacking, casting, taking a hit — restarts the idle wait
	# AND discards part-earned points. Regen is a between-fights mechanic;
	# potions are what recover you during one. Walking is not an action here
	# since 0.117.0: you regenerate on your way to the next fight.
	_idle_timer = 0.0
	_regen_hp_accumulator = 0.0
	_regen_mana_accumulator = 0.0
	_regen_stamina_accumulator = 0.0


# THE single regen implementation. tank.gd used to carry its own copy of this
# loop, because it fully overrides _physics_process and so never ran player's
# — its comment literally read "DUPLICATED FROM PLAYER.GD". It now calls this
# instead, so a change here reaches every class instead of three of the four.
func _tick_regen(delta: float) -> void:
	_idle_timer += delta
	if _idle_timer < idle_threshold:
		return

	if hp < max_hp:
		_regen_hp_accumulator += _regen_rate_for(max_hp) * delta * effects_heal_scale()
		var points: int = int(_regen_hp_accumulator)
		if points > 0:
			_regen_hp_accumulator -= points
			var before: int = hp
			hp = min(max_hp, hp + points)
			# THE ENEMY METER (0.83.0): regen kept apart from heals.
			Presence.note_regen(hp - before)

	if mana < max_mana:
		_regen_mana_accumulator += _regen_rate_for(max_mana) * delta
		var points: int = int(_regen_mana_accumulator)
		if points > 0:
			_regen_mana_accumulator -= points
			mana = min(max_mana, mana + points)

	# Not while sprinting: the sprint is what spends it (0.117.0).
	if stamina < max_stamina and not _is_sprinting:
		_regen_stamina_accumulator += _regen_rate_for(max_stamina) * delta
		var points: int = int(_regen_stamina_accumulator)
		if points > 0:
			_regen_stamina_accumulator -= points
			stamina = min(max_stamina, stamina + points)


func _regen_rate_for(stat_max: int) -> float:
	return PlayerStats.regen_rate_for(stat_max, regen_percent_per_second, regen_minimum_per_second)


# =============================================================================
# FLOATING LABEL FEEDBACK
# =============================================================================

# Where damage/heal/level-up popups get parented.
#
# BaseEnemy._spawn_floating_label() already looked for a node in the
# "floatinglabels" group — a dedicated, high-z_index, non-y-sorted layer so
# numbers always draw over the world instead of being sorted behind a tree or
# an enemy. The player's popups never used it and went straight to the scene
# root, so the two halves of the same feedback system behaved differently.
# This makes both take the same path.
func _label_container() -> Node:
	var container: Node = get_tree().get_first_node_in_group("floatinglabels")
	if container != null:
		return container
	return get_tree().current_scene


# =============================================================================
# THE MAP
# =============================================================================

# The last tile the map was told about. reveal_around() walks a 15x15 block,
# and `moved` fires every physics frame while a key is held — so it is only
# worth calling when the character has actually crossed into a new tile, which
# at walking pace is a few times a second rather than sixty.
#
# Deliberately a coordinate no world contains, so the first step after a load
# always counts as a change.
var _map_last_tile: Vector2i = Vector2i(-2147483648, -2147483648)


func _prepare_world_map() -> void:
	if not WorldMap.ensure_built():
		return

	# REVEALED WHERE YOU ARE STANDING, before taking a step. Otherwise a player
	# who logs in and opens the map immediately sees a black rectangle and
	# concludes it is broken.
	WorldMap.reveal_around(global_position)
	_map_last_tile = WorldMap.tile_at(WorldMap.area_id(), global_position)

	# `moved` was declared, emitted every frame of movement, and connected to
	# nothing at all — tools/audit.py lists it under signals nothing connects.
	# This is its first listener.
	if not moved.is_connected(_on_moved_for_map):
		moved.connect(_on_moved_for_map)


func _on_moved_for_map(at: Vector2, _direction: String) -> void:
	var area: String = WorldMap.area_id()
	if area == "":
		return
	var tile: Vector2i = WorldMap.tile_at(area, at)
	if tile == _map_last_tile:
		return
	_map_last_tile = tile
	WorldMap.reveal_around(at, area)


# How much bigger the number of a hit the stirring lands made harder is drawn.
const STIRRED_NUMBER_SCALE := 1.4


func _spawn_floating_label(amount: int, type: int, element: int = Element.Type.NONE) -> void:
	# DAMAGE NUMBERS ONLY, and only the damage ones.
	#
	# A player who turns these off is asking not to see a screen full of red
	# numbers while being hit by six things. They are not asking to stop being
	# told they levelled up, or that a potion healed them for 140 — those come
	# through this same function as LEVELUP, SKILLUP, HEAL and NOTICE, and
	# silencing them with the same switch would turn a preference into a
	# feature being taken away.
	if type == FloatingLabel.Type.DAMAGE and not Settings.get_value("damage_numbers"):
		return

	if FLOATING_LABEL_SCENE == null:
		push_warning("Player: FLOATING_LABEL_SCENE not loaded")
		return

	var lbl = FloatingLabel.take(_label_container())
	lbl.global_position = global_position + Vector2(0, -30)
	# Without this the label is drawn once at the world origin and streaks
	# into place — see BaseEnemy.spawn_projectile_node() for the mechanism.
	lbl.reset_physics_interpolation()
	# Tint before showing, so the first rendered frame is already the right
	# colour rather than flicking from white on the second.
	if element != Element.Type.NONE and lbl is CanvasItem:
		(lbl as CanvasItem).modulate = Element.colour_for(element)

	if lbl.has_method("show_number"):
		# A HIT THE STIRRING LANDS MADE HARDER is drawn bigger, in the land's
		# colour it already wears: the owner could not tell a stirred hit from
		# any other (0.46.0).
		var stirred: bool = type == FloatingLabel.Type.DAMAGE and Lands.hit_scale(element) > 1.0
		lbl.show_number(amount, type, STIRRED_NUMBER_SCALE if stirred else 1.0)


# de-duplication state for show_notice(). Kept next to its only user rather
# than up with the stat block, because it is bookkeeping for one function and
# means nothing outside it.
var _last_notice_text: String = ""
var _last_notice_at_ms: int = 0


# PUBLIC. The single way to tell the player "you can't do that right now".
#
# WHY THIS EXISTS: refusals like "health is already full", "not enough mana"
# and "inventory full" were written as print() calls. From the player's side
# that is no feedback at all — the click just does nothing and no reason is
# given. They were console messages wearing the costume of a feature.
#
# Callers are inventoryscreen.gd, lootbaginventory.gd, tank.gd and mage.gd.
# The UI scripts reach it through their player reference; the character
# classes extend this file and call it on self.
func show_notice(message: String) -> void:
	if message == "":
		return

	# DE-DUPLICATION IS THE LOAD-BEARING PART.
	#
	# Every caller is a click or key handler, and those fire far faster than
	# anyone can read. Refusing to cast with no mana while the attack button
	# is held would otherwise stack a fresh label every frame — the same
	# mistake as emitting player_moved 180 times a second, except this one
	# is visible and covers the screen.
	#
	# Only an IDENTICAL message is suppressed, so two different refusals in
	# quick succession both still appear.
	var now_ms: int = Time.get_ticks_msec()
	if message == _last_notice_text:
		if now_ms - _last_notice_at_ms < NOTICE_REPEAT_COOLDOWN_MS:
			return
	_last_notice_text = message
	_last_notice_at_ms = now_ms

	if FLOATING_LABEL_SCENE == null:
		push_warning("Player: FLOATING_LABEL_SCENE not loaded")
		return

	# higher than damage numbers (-30) and the level-up popup (-40) so a
	# refusal never lands on top of a number that appeared the same frame.
	var lbl = FloatingLabel.take(_label_container())
	lbl.global_position = global_position + Vector2(0, -52)
	# Without this the label is drawn once at the world origin and streaks
	# into place — see BaseEnemy.spawn_projectile_node() for the mechanism.
	lbl.reset_physics_interpolation()
	if lbl.has_method("show_text"):
		lbl.show_text(message, NOTICE_LABEL_TYPE, 1.2, 0.9)


func _spawn_levelup_popup() -> void:
	if FLOATING_LABEL_SCENE == null:
		return
	var lbl = FloatingLabel.take(_label_container())
	lbl.global_position = global_position + Vector2(0, -40)
	# Without this the label is drawn once at the world origin and streaks
	# into place — see BaseEnemy.spawn_projectile_node() for the mechanism.
	lbl.reset_physics_interpolation()
	if lbl.has_method("show_text"):
		lbl.show_text("LEVEL UP!\n%d" % level, FloatingLabel.Type.LEVELUP, 2.0, 1.5)


func _spawn_defense_tier_popup(tier_name: String) -> void:
	# NEW: crossing a defense tier gets the same visual weight as a
	# character level-up (same color type, size, duration) — it's a bigger
	# moment than a routine skill-up, worth treating that way.
	if FLOATING_LABEL_SCENE == null:
		return
	var lbl = FloatingLabel.take(_label_container())
	lbl.global_position = global_position + Vector2(0, -45)
	# Without this the label is drawn once at the world origin and streaks
	# into place — see BaseEnemy.spawn_projectile_node() for the mechanism.
	lbl.reset_physics_interpolation()
	if lbl.has_method("show_text"):
		lbl.show_text("DEFENCE TIER\n%s" % tier_name, FloatingLabel.Type.LEVELUP, 2.0, 1.5)


func _spawn_skillup_popup(skill_code: String, new_level: int) -> void:
	# ABOVE the early return. The skill level went up whether or not there is a
	# label scene to announce it with, and a missing scene should not silence
	# the event as well as hiding it.
	Audio.play("skill_up")

	if FLOATING_LABEL_SCENE == null:
		return
	var display: String = SKILL_DISPLAY_NAMES.get(skill_code, skill_code.capitalize())
	var lbl = FloatingLabel.take(_label_container())
	lbl.global_position = global_position + Vector2(0, -35)
	# Without this the label is drawn once at the world origin and streaks
	# into place — see BaseEnemy.spawn_projectile_node() for the mechanism.
	lbl.reset_physics_interpolation()
	if lbl.has_method("show_text"):
		lbl.show_text("%s %d" % [display, new_level], FloatingLabel.Type.SKILLUP, 1.2, 0.9)


# =============================================================================
# ANIMATION HELPERS
# =============================================================================

# An animation name is a prefix plus one of Facing's four words: "walk" + "left"
# is "walkleft", which is what every SpriteFrames in the project is named. The
# axis rule that picks the word lives in Facing now - it was written out
# thirteen times across this file, the four class scripts, pet.gd and
# baseenemy.gd, and the copies had already stopped agreeing.
#
# from_vec_total, not from_vec: there is no "no animation" to play, so a zero
# vector still has to resolve to something. It resolves to UP, because that is
# what the code these replaced returned.
func get_walk_animation(dir: Vector2) -> String:
	return "walk" + Facing.from_vec_total(dir)


func get_idle_animation() -> String:
	return "idle" + Facing.from_vec_total(last_direction)


func get_attack_animation(dir: Vector2) -> String:
	return "attack" + Facing.from_vec_total(dir)


func _on_animatedsprite2d_animation_finished() -> void:
	if not has_node("animatedsprite2d"):
		return
	var anim_name: String = $animatedsprite2d.animation

	if anim_name.begins_with("attack"):
		is_attacking = false
		$animatedsprite2d.play(get_idle_animation())
		return

	if anim_name.begins_with("death"):
		call_deferred("_change_to_game_over")
		return


# =============================================================================
# ATTACK INPUT — SPACE + LEFT CLICK
# =============================================================================
# Attack fires on the "attack" action (spacebar) OR the mouse, for every
# class. Right-click used to be polled privately by warrior, mage and tank,
# each with its own held-tracker and its own edge detection, because binding
# a mouse button onto the shared action would have collided with mage's
# separate right-click cast. That collision no longer exists — mage's
# attack_action() already IS the stalagmite cast — so the four copies are
# gone and this is the one place the attack's mouse button is read.
#
# THE LEFT BUTTON SINCE 0.40.0. The owner, with the healer's aura on
# right-click: "change all attacks to left click". The right button is the
# healer's aura now (healer.gd, THE AURA) and nothing for the other three.
#
# ONLY A CLICK NO WINDOW TOOK. Every button, slot and window in the game is
# clicked with the left button, and Input.is_mouse_button_pressed() reads the
# hardware - a click on the bag is "pressed" as far as a poll can tell. So the
# click is caught where Godot hands on what no Control used, _unhandled_input,
# and held from there until the button physically comes back up.

# Left-click: down from a click no window took, and as it was last physics
# frame, for edge detection. Right-click: down from a click no window took.
var _left_click_down: bool = false
# A left press seen since the last physics frame asked (_poll_attack_pressed()).
var _left_click_came: bool = false
var _left_click_was_held: bool = false
var _right_click_down: bool = false


# =============================================================================
# THE CURSOR, WHEN THERE IS ONE (0.41.0)
# =============================================================================
# Gary, playing in Chrome: "he can only attack left also with warrior". Every
# attack aims at the cursor - Space too - and a game that has never seen the
# mouse over it has its cursor at (0, 0), the screen's top-left corner. Played
# from the keyboard, with the mouse resting off the page, every swing went up
# and to the left, and the warrior's swing favours left and right on a
# diagonal (warrior.gd, swing_horizontal_bias): left, every time. Reproduced in
# Chromium: walk any way, press Space, attackleft.
#
# So an attack aims at the cursor only while there is one ON THE GAME - it has
# moved over the window, or clicked it, since it last left - and otherwise
# where the character faces: KEYBOARD_AIM_REACH ahead along last_direction,
# the way WASD last walked it (aim_point()). A click always has a cursor.
# Shared by every player node, so a new area's character does not forget a
# mouse that is still over the game.
static var pointer_on_game: bool = false
# How far ahead a keyboard aim puts the point a spell or a stick lands on.
const KEYBOARD_AIM_REACH := 64.0
# Where the cursor was last frame, to see it move; x < 0 until the first look.
var _pointer_was: Vector2 = Vector2(-1.0, -1.0)


# =============================================================================
# THE AIM RING (aimring.gd, 0.26.0)
# =============================================================================
# A ring on the floor round the feet with a ball where the next attack goes -
# the owner's idea, for the healer first and then "add to warrior also", and
# since 0.33.0 every class ("meant mage and tank just aim ring"). Each calls
# _add_aim_ring() once it is set up, says where its feet are (aim_ring_feet()),
# and points it every frame:
#   healer, warrior   _point_aim_ring(): the direction its shot or swing will
#                     go, from where it leaves the body
#   mage, tank        _point_aim_ring_at(): the POINT its attack lands on - the
#                     spell at the cursor, the stick where it falls - seen
#                     from the middle of the ring
var _aim_ring: AimRing = null

# How far above the picture a y-sorted body's ring is placed, so that it is
# drawn first (aimring.gd, PLACED AT ONE HEIGHT, DRAWN AT ANOTHER).
const AIM_RING_ABOVE_PICTURE := 0.5
# A point this close to the middle of the ring (squared) has no direction:
# the ball keeps the facing.
const AIM_RING_DEAD_SQUARED := 1.0


func aim_ring_feet() -> Vector2:
	"""Where this class's feet are drawn, relative to its origin - the middle
	of the ring. Each class that carries one says."""
	return Vector2.ZERO


func aim_ring_radii() -> Vector2:
	"""The ring's half-width and half-height. The tank's is its orange
	ring's."""
	return AimRing.RADII


func aim_ring_has_line() -> bool:
	"""Whether the ring draws a line of its own - not the tank's, whose ball
	rides the orange ring it already wears."""
	return true


func aim_ring_placed_at(feet: Vector2) -> float:
	"""The height the ring is placed at, for feet at `feet`. A y-sorted body
	draws its children in order of height, so a ring lower than the picture
	would be drawn over it: there it goes a hair above the picture, and is
	drawn down at the feet. Anywhere else, at the feet."""
	var picture: Node2D = get_node_or_null(^"animatedsprite2d") as Node2D
	if not y_sort_enabled or picture == null:
		return feet.y
	return minf(feet.y, picture.position.y - AIM_RING_ABOVE_PICTURE)


func _add_aim_ring() -> void:
	"""The ring, as the first child so it draws under the sprite. Once."""
	if _aim_ring != null:
		return
	var feet: Vector2 = aim_ring_feet()
	var placed: float = aim_ring_placed_at(feet)
	_aim_ring = AimRing.new()
	_aim_ring.name = "aimring"
	_aim_ring.position = Vector2(feet.x, placed)
	_aim_ring.drawn_at = Vector2(0.0, feet.y - placed)
	_aim_ring.radii = aim_ring_radii()
	_aim_ring.line = aim_ring_has_line()
	add_child(_aim_ring)
	move_child(_aim_ring, 0)


func _point_aim_ring(direction: Vector2) -> void:
	"""Where the ball sits this frame - and no ring on a body that is dying, or
	with Aim rings switched off in Options (0.31.0)."""
	if _aim_ring == null:
		return
	_aim_ring.visible = not is_dying and bool(Settings.get_value("aim_rings"))
	_aim_ring.point_at(direction)


func _point_aim_ring_at(point: Vector2) -> void:
	"""For a class whose attack lands ON a point: the ball on the line from
	the middle of the ring to it, so that line runs through where the spell
	or the stick comes down. A point on the middle keeps the facing."""
	if _aim_ring == null:
		return
	var to_point: Vector2 = point - _aim_ring.centre()
	_point_aim_ring(to_point if to_point.length_squared() > AIM_RING_DEAD_SQUARED else last_direction)


func _aim_ring_fired() -> void:
	if _aim_ring != null:
		_aim_ring.fired()


func _unhandled_input(event: InputEvent) -> void:
	# A click reaches here only when no window took it (see ATTACK INPUT).
	var click := event as InputEventMouseButton
	# NOT ONE COPIED FROM A FINGER. On a touch screen the first finger is also
	# a mouse, so that it can press the HUD's buttons - and a copy of a thumb
	# on the move stick would swing from here. A finger on the world is an
	# attack in touchcontrols.gd instead, whichever finger it is.
	if click != null and click.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if click != null and click.pressed:
		# A click is a cursor on the game (THE CURSOR, WHEN THERE IS ONE).
		pointer_on_game = true
		if click.button_index == MOUSE_BUTTON_LEFT:
			_left_click_down = true
			_left_click_came = true
		elif click.button_index == MOUSE_BUTTON_RIGHT:
			_right_click_down = true


# =============================================================================
# ON A TOUCH SCREEN (touchcontrols.gd, 0.53.0)
# =============================================================================
# What the touch pad asks a class. Each answers for itself where the answer is
# not the one below.

func touch_attack_repeats() -> bool:
	"""Whether the Attack button held keeps attacking: only where a second
	press means another of the same. Not the tank's aura (attack switches it
	off again; its Dynamite repeats) and not the healer's (attack held
	already streams)."""
	return false


func touch_attack_ready() -> bool:
	"""Whether a held Attack button should press again now: when the last one
	is over, so a held thumb costs no more frames of walking than clicking."""
	return not is_attacking


func touch_skill_name() -> String:
	"""The word on the touch pad's skill button, or "" for a class with no skill
	there - the healer's aura is right-click on a mouse."""
	return ""


func touch_skill_reach() -> float:
	"""How far from the feet the skill can be dragged."""
	return 0.0


func left_click_attack_held() -> bool:
	"""Left mouse as an ATTACK input: held, and started by a click no window
	took. Public because healer polls it for continuous fire. Let go anywhere
	and it is up."""
	if not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		_left_click_down = false
	return _left_click_down


func right_click_held() -> bool:
	# Right mouse: held, and NOT part of a click the UI already consumed. The
	# healer's aura since 0.40.0 (healer.gd); every class's attack before.
	#
	# Input.is_mouse_button_pressed() reads the hardware, not the scene tree,
	# so a click a Control already handled with accept_event() is still
	# "pressed" as far as this loop is concerned. That is why right-clicking
	# an item in the inventory to drink a potion ALSO swung the weapon.
	# inventoryslot.gd raises GameState.ui_absorbed_right_click when it takes
	# a click; this clears it the moment the button physically comes back up,
	# so the suppression covers exactly that one click and no longer.
	#
	# AND ONLY A CLICK NO WINDOW TOOK, since 0.40.0, as the left button is
	# (_unhandled_input): a right-click on a name in the players panel or a
	# hotbar key must not drop the healer's aura either.
	if not Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
		GameState.ui_absorbed_right_click = false
		_right_click_down = false
		return false
	return _right_click_down and not GameState.ui_absorbed_right_click


func _poll_attack_pressed() -> bool:
	# One frame's worth of attack input, edge-detected so a held left button
	# fires once rather than every frame. MUST be called exactly once per
	# physics frame, unconditionally — see the call site in _physics_process.
	var left_now: bool = left_click_attack_held()
	# A CLICK DOWN AND UP INSIDE ONE FRAME IS STILL A CLICK (0.56.0): the button
	# was up again by the time this asked, so it never attacked - every tap of
	# a trackpad, and any click at 30 frames a second with the battery saver,
	# or 15 while the screen rests.
	var left_edge: bool = (left_now and not _left_click_was_held) or _left_click_came
	_left_click_came = false
	_left_click_was_held = left_now
	# HELD, IT KEEPS GOING (0.117.0): with a mouse and keyboard too, as the
	# touch pad's Attack always has - the warrior swing after swing, the
	# mage cast after cast, each the moment the last is over
	# (touch_attack_repeats(), touch_attack_ready()). Not the tank's aura
	# (attack switches it off again - its Dynamite does repeat, 0.119.2), not
	# the healer's (held already streams), not the Double Axe's (the next
	# press calls it home).
	var held_on: bool = (Input.is_action_pressed("attack") or left_now) \
		and touch_attack_repeats() and touch_attack_ready()
	# FROZEN, NO ATTACK (0.93.3) - after the edges above are taken, so a
	# press while frozen is used up, not saved for the thaw.
	return (Input.is_action_just_pressed("attack") or left_edge or held_on) and effects_let_attack()


# =============================================================================
# COMBAT
# =============================================================================

func attack_action() -> void:
	if is_attacking:
		return
	_set_active()
	is_attacking = true

	# The base swing. Every class overrides attack_action() and none of them
	# call super(), so this fires only for a class that has not replaced it —
	# which is why warrior, mage, tank and healer each carry their own call.
	Audio.play("attack_swing")

	var anim := get_attack_animation(last_direction)
	if has_node("animatedsprite2d"):
		var sprite: AnimatedSprite2D = $animatedsprite2d
		if sprite.sprite_frames.has_animation(anim):
			sprite.play(anim)
		else:
			push_warning("Player: missing animation '%s' — attack canceled" % anim)
			is_attacking = false


func take_step() -> void:
	pass


func take_damage(amount: int, element: int = Element.Type.NONE) -> void:
	# WHAT HIT ME (0.85.0): whoever blamed this hit (hitsource.gd), taken
	# first, so a hit that lands nothing - dying, god mode - leaves no blame
	# for the next.
	var source: String = HitSource.take()
	if is_dying:
		return

	# GOD MODE: THE HIT NEVER HAPPENED.
	#
	# Before everything, and that ordering is the entire feature. The obvious
	# version - take the damage, then heal back to full - leaves the bottom of
	# this function running, and the bottom of this function calls
	# gain_defense_xp(), which reports the RAW amount to /api/skill/train, which
	# grants and stores real defense XP on the server. An invincible character
	# parked in a pile of enemies would train defense continuously at no risk,
	# and E-2's rate cap would not catch it - that cap bounds XP per second and
	# this would simply sit at the honest ceiling all day.
	#
	# So: no hp change, no floating number, no hit flash, no death, and no XP.
	# Returning here is the only version that earns nothing.
	#
	# The rank is re-read per hit rather than trusted from the toggle, so the
	# flag alone is never the authority. Api.GOD_MODE_MIN_ROLE is the single
	# statement of which rank that is.
	if GameState.god_mode and Api.role_at_least(Api.GOD_MODE_MIN_ROLE):
		return
	# DOWN IN A DESCENT PARTY (0.126.0, descentboons.gd `out`): a fallen
	# player watches until the room is clear - nothing lands, nothing trains.
	if DescentBoons.out or down_in_run:
		return

	_set_active()

	# NEW: tiered defense reduction — see PlayerStats.DEFENSE_TIERS. XP gain
	# further down still uses the RAW incoming amount, not the reduced
	# one, so higher defense doesn't also slow down future defense XP —
	# that would create a self-limiting feedback loop nobody asked for.
	# maxi(1, ...) guarantees chip damage always gets through — even at
	# the 50% cap, a hit can never be reduced to zero.
	# NEW: ARMOUR, ON TOP OF THE DEFENSE TIER AND MULTIPLIED WITH IT.
	#
	# Two percentages that ADD reach 100% and a character stops taking damage.
	# Two that MULTIPLY each remove a share of what is left, so an ember-plated
	# warrior at Trained defense takes 0.80 x 0.55 = 44% of an incoming hit and
	# no amount of gear ever reaches zero. The maxi(1, ...) below is still the
	# last guarantee underneath both.
	#
	# The defense tier is what you EARN by being hit; armour is what you BUY or
	# find. Keeping them as separate factors is what lets either be tuned
	# without silently retuning the other — see PlayerStats.ARMOUR_HALF_POINT
	# for the scale, and note that enemy damage was deliberately NOT raised to
	# compensate: a geared player taking less is the entire point of armour.
	#
	# AND WHAT THE ARMOUR RESISTS (0.11.0), a third factor - damage_taken().
	# THE DESCENT'S FLOOR HITS AS IT SAYS (0.129.0, descentboons.gd
	# take_exact()): a hazard's share of your health, past armour and the ward.
	var exact: bool = DescentBoons.take_exact()
	var reduced_amount: int = amount if exact else damage_taken(amount, element)
	# THE DESCENT'S WARD (0.115.0, descentboons.gd): a shield over the health,
	# taken first - PIERCING (0.129.0) the share that skips it. The number
	# below still says the whole hit.
	var warded: int = DescentBoons.absorb(reduced_amount, source, exact)
	reduced_amount -= warded
	# AND ITS ELEMENTS STACK (0.129.0) - not on the GM panel's Immune to
	# effects (0.133.0).
	if not StatusEffects.immune():
		DescentBoons.note_element(element)

	hp = clamp(hp - reduced_amount, 0, max_hp)
	took_damage.emit(reduced_amount, Element.name_for(element))
	# THE ENEMY METER (0.83.0): what got through, after armour and resistance.
	Presence.note_taken(reduced_amount, element, source)

	# THE NUMBER WEARS THE ELEMENT THAT CAUSED IT, which is the whole point of
	# carrying one this far. A player standing in a field of six recoloured
	# slimes needs to know which of them is actually hurting, and a white "12"
	# tells them nothing that a blue "12" does not tell them instantly.
	#
	# Physical stays the label's own default colour — an unremarkable hit
	# should look unremarkable.
	_spawn_floating_label(reduced_amount + warded, 0, element)

	_play_hit_flash()
	# A DESCENT RUN'S THORNS (0.115.0): the hit cuts every monster near you.
	DescentBoons.thorns(self)

	# THE ENDLESS RUN CATCHES A FALL (0.93.0): inside a run the blow that
	# would kill leaves 1 health and wakes the player in its corridor
	# (endlessrun.gd, knock_out()). No death, nothing lost, nothing healed.
	if hp <= 0 and _endless_catches_fall():
		return

	if hp <= 0:
		died.emit()
		_start_death_sequence()
		return

	# Survival only — the death sound belongs to _start_death_sequence(), which
	# is the one that knows whether a revive token is about to cancel the death.
	Audio.play("player_hurt")

	# integer division on purpose — defense XP is half the damage taken,
	# rounded down, and maxi() guarantees a 1-damage hit still trains it.
	# spelled with @warning_ignore so the intent is on the record rather
	# than the editor flagging it as a possible accident every reload.
	@warning_ignore("integer_division")
	gain_defense_xp(maxi(1, amount / 2))


func _play_hit_flash() -> void:
	if not has_node("animatedsprite2d"):
		return
	var sprite: AnimatedSprite2D = $animatedsprite2d
	# NEW: flash duration scales down with the same reduction percentage
	# already driving damage tiers (PlayerStats.DEFENSE_TIERS) — a Novice takes
	# the full flash, an Unbreakable character's is noticeably briefer. this is
	# what "poise" actually became once real knockback turned out to need new
	# art this project doesn't have: not a gameplay-affecting resistance, just
	# defense having a real, felt difference in how a hit LOOKS.
	# maxf floor keeps it from ever going imperceptibly short.
	#
	# THE ARTIST'S WHITE (0.58.0): the frame on screen as a solid white shape,
	# on top of the sprite and following it - every class was drawn with that
	# flash, and playing it as an animation would cut off whatever the body was
	# doing. It never writes the sprite (hitflash.gd), so a swing keeps
	# swinging and nothing is left half white. It used to double the sprite's
	# colour, which left the outline and every dark pixel dark.
	var reduction: float = _get_defense_tier()["reduction"]
	var scaled_duration: float = maxf(0.05, hit_flash_duration * (1.0 - reduction))
	HitFlash.flash(sprite, scaled_duration)


func heal(amount: int) -> void:
	# WITHERED (0.77.0): the Crowned's dark halves every heal for a moment -
	# potions, the healer's ring, all of it - so it is scaled here, where they
	# all arrive.
	amount = maxi(1, roundi(amount * effects_heal_scale())) if amount > 0 else amount
	var actual_heal: int = min(amount, max_hp - hp)
	if actual_heal <= 0:
		return
	hp = min(max_hp, hp + amount)
	# THE ENEMY METER (0.83.0): what it gave back, never more than was missing.
	Presence.note_healed(actual_heal)
	_spawn_floating_label(actual_heal, 1)


# =============================================================================
# WHAT THE BOSSES' ELEMENTS DO TO YOU (0.77.0)
# =============================================================================
# Asked by both movement loops - this one and tank.gd's, which replaces it and
# so has to ask on its own (the note at the top of the shared steps below).

func effects_speed_scale() -> float:
	"""Chilled is slower, frozen and rooted are still: what your walk is
	multiplied by - and a Descent run's Swift (0.112.0)."""
	return (float(status_effects.call(&"speed_scale")) if status_effects != null else 1.0) * DescentBoons.speed_factor()


func effects_let_sprint() -> bool:
	"""Frozen or rooted, you cannot sprint."""
	return bool(status_effects.call(&"can_sprint")) if status_effects != null else true


func effects_let_attack() -> bool:
	"""Frozen, you cannot attack (0.93.3) - nor down in a Forge party (0.160.0)."""
	if down_in_run:
		return false
	return bool(status_effects.call(&"can_attack")) if status_effects != null else true


func effects_still_sprite(sprite: AnimatedSprite2D) -> bool:
	"""FROZEN (0.93.3): the sprite stops on the frame it was on - no walk, no
	turn - until the ice lets go. True while it is held so; the walk and idle
	code leave the sprite alone then."""
	if status_effects == null or not bool(status_effects.call(&"is_frozen")):
		return false
	if sprite != null:
		sprite.speed_scale = 0.0
	return true


func effects_defence_scale() -> float:
	"""Soaked, your defence counts for half (0.93.3)."""
	return float(status_effects.call(&"defence_scale")) if status_effects != null else 1.0


func effects_damage_scale() -> float:
	"""Withered, the damage you take is doubled (0.93.3); a Descent run's Iron
	Skin and Berserk (0.112.0) weigh in too."""
	return (float(status_effects.call(&"damage_scale")) if status_effects != null else 1.0) * DescentBoons.taken_factor()


func effects_push() -> Vector2:
	"""A shove or a pull, on top of your own movement this frame."""
	return status_effects.call(&"push_velocity") if status_effects != null else Vector2.ZERO


func move_by_push_only() -> void:
	"""STOOD STILL TO ATTACK, STILL BLOWN ALONG (0.134.3). The mage's cast,
	the tank's and the healer's attacks hold you still; that used to hold you
	against a shove too, so a mage casting in the wind was never moved (the
	owner: "wind is still not sliding a player when hit"). Your own walking
	stops; a shove or a pull still carries you."""
	velocity = effects_push()
	move_and_slide()
	velocity = Vector2.ZERO


func effects_heal_scale() -> float:
	"""Withered, your healing is halved."""
	return float(status_effects.call(&"heal_scale")) if status_effects != null else 1.0


func show_status_word(word: String, element: int) -> void:
	"""The word over your head as an effect starts - \"Chilled\", \"Frozen\" -
	in the element's colour, through the same floating text as a notice."""
	if word == "" or FLOATING_LABEL_SCENE == null:
		return
	var lbl = FloatingLabel.take(_label_container())
	# Between the damage number (-30) and a notice (-52).
	lbl.global_position = global_position + Vector2(0, -42)
	lbl.reset_physics_interpolation()
	if element != Element.Type.NONE and lbl is CanvasItem:
		(lbl as CanvasItem).modulate = Element.colour_for(element)
	if lbl.has_method("show_text"):
		lbl.show_text(word, NOTICE_LABEL_TYPE, 1.0, 0.8)


func restore_mana(amount: int) -> void:
	var actual_restore: int = min(amount, max_mana - mana)
	if actual_restore <= 0:
		return
	mana = clamp(mana + amount, 0, max_mana)
	_spawn_floating_label(actual_restore, 2)


# =============================================================================
# DEATH SEQUENCE
# =============================================================================

# TRUE WHEN THIS CHARACTER LOADED ALREADY DEAD, which is a different thing
# from dying while you are playing. is_dying drives the death animation; this
# drives skipping straight to the screen, because the death already happened
# and its animation played in a session that has ended.
var _died_before_load: bool = false


func _endless_catches_fall() -> bool:
	# The Endless's and, since 0.112.0, the Descent's, and the Forge's: a fall
	# in any of them wakes you where the run says, and is no death.
	if not is_inside_tree():
		return false
	for group in [&"endless_run", &"descent_run", &"forge_run"]:
		var run: Node = get_tree().get_first_node_in_group(group)
		if run != null and bool(run.call("knock_out", self)):
			return true
	return false


func _start_death_sequence() -> void:
	is_dying = true
	velocity = Vector2.ZERO

	# THE DEATH HAS TO REACH THE SERVER, AND THIS IS THE ONLY MOMENT IT CAN.
	#
	# The kingdom board counts deaths, and they were never going up. The server
	# counts one the right way - PUT /api/player/status compares the STORED hp
	# against the one arriving and counts a death when it crosses from above
	# zero to at or below it. Its own comment explains why a transition rather
	# than a state: a dead client keeps reporting hp 0 while the death screen is
	# open, and counting that would let anybody run their total to a million by
	# leaving the screen up.
	#
	# That logic is right and untouched. THE ZERO SIMPLY NEVER ARRIVED.
	#
	# take_damage() ends by calling gain_defense_xp(), which is the call that
	# reaches CharacterData.save_character_state() - and on the fatal hit it
	# returns two lines earlier, at `if hp <= 0`. So the one hit that matters is
	# the one hit that never saved. By the time anything else did, the player had
	# either revived (hp restored) or gone back to character select, and the
	# server saw a healthy number both times.
	#
	# FLUSHED, NOT QUEUED. save_data() marks the save pending and _process()
	# writes it on a later frame - and there is no later frame here, because
	# _change_to_game_over() replaces the scene. A queued save would be a save
	# that never happened.
	#
	# NOT AWAITED, and that is the trap this project already has a table for.
	# This node is about to be freed by the scene change, and Godot silently
	# DROPS a coroutine whose object is gone - see the measured table in
	# combat.gd. flush_save() is called on CharacterData, an autoload, so the
	# waiting is done by something that survives the scene change. The same
	# reason combat.gd is an autoload rather than code inside BaseEnemy.
	CharacterData.save_character_state(self)
	CharacterData.flush_save()

	# THERE WAS A REVIVE-TOKEN BRANCH HERE and it could never run: nothing in
	# the project ever set has_active_revive true, so the flag, the branch and
	# the early return were all unreachable. The revive that exists is
	# gameover.gd's, after the server has been paid, and it lands in town.
	#
	# If a token-style revive is ever added, the ordering it needed is worth
	# keeping: check it BEFORE the line below. A consumed token is not a death,
	# and playing the death sound first would fire the most dramatic sound in
	# the game for something that did not happen.
	Audio.play("player_death")

	var death_anim: String = _get_death_animation()
	if has_node("animatedsprite2d"):
		var sprite: AnimatedSprite2D = $animatedsprite2d
		if sprite.sprite_frames.has_animation(death_anim):
			# AT ITS OWN SPEED (0.56.0): a warrior killed mid-swing kept the
			# swing's speed - 3.5x, or 0 in a hit-stop - and died in half a
			# second, or not at all.
			sprite.speed_scale = 1.0
			sprite.play(death_anim)
			return

	call_deferred("_change_to_game_over")


func _get_death_animation() -> String:
	return "death" + Facing.from_vec_total(last_direction)


func _change_to_game_over() -> void:
	GameState.death_state = {
		"character_name": character_name,
		"death_position": global_position,
		"max_hp": max_hp,
	}
	get_tree().change_scene_to_file("res://scene/ui/menus/gameover.tscn")


# =============================================================================
# LEVELING
# =============================================================================

func level_up() -> void:
	level += 1
	Audio.play("level_up")
	_recompute_max_stats()
	_fill_all_resources()
	_apply_level_up_skill_bonus()
	_spawn_levelup_popup()
	# the player already sees this — _spawn_levelup_popup() just put it on
	# screen. The print is only for reading the progression curve in a log.
	if OS.is_debug_build():
		print("[PLR]  %s reached level %d" % [character_name, level])


func _apply_level_up_skill_bonus() -> void:
	pass


func gain_xp(amount: int) -> void:
	# THE ONE THAT MATTERS MOST for the AFK guard, and the easiest to miss:
	# combat.gd grants character XP and attack XP from the same kill, in two
	# lines, and gating only the skill one would have left levelling wide open.
	# See _xp_is_earned() for what this is protecting against.
	if not _xp_is_earned():
		return

	# CHANGED: xp_next used to be `xp_next *= 2` — a raw doubling
	# accumulator that overflows a 64-bit int somewhere around level 58
	# (2^57 alone is already past int64's range). the sanity-check side of
	# this got a safety clamp earlier, but that only stopped CharacterData's
	# anti-tamper pass from producing garbage — it never fixed this, the
	# ACTUAL formula every real level-up runs through. now recomputed fresh
	# from the current level each time, same deterministic pattern already
	# used for skill XP (xp_needed_for_skill below) — 1.15 is the same
	# growth factor already proven safe there. at level 99 this needs
	# ~240M total XP for that single level, well within int64's range with
	# enormous headroom, instead of overflowing entirely.
	xp += amount
	xp_gained_signal.emit(amount)
	while xp >= xp_next:
		level_up()
		xp -= xp_next
		xp_next = GameConstants.xp_needed_for_level(level)
	CharacterData.save_character_state(self)


func apply_server_level(answer: Dictionary) -> void:
	# THE OWNER'S LEVEL TOOL: /api/staff/level set the level, and this copies
	# the server's answer - level, XP and the pools it stored. The pools are the
	# server's numbers (full, recorded as a level-up grant), copied rather than
	# refilled here, so _fill_all_resources() keeps its one caller, level_up().
	# The level setter moves the maxima first, so the pools fit under them.
	level = maxi(1, int(answer.get("level", level)))
	xp = maxi(0, int(answer.get("xp", 0)))
	xp_next = maxi(1, int(answer.get("xp_to_next", GameConstants.xp_needed_for_level(level))))
	hp = clampi(int(answer.get("hp", hp)), 0, max_hp)
	mana = clampi(int(answer.get("mana", mana)), 0, max_mana)
	stamina = clampi(int(answer.get("stamina", stamina)), 0, max_stamina)
	CharacterData.save_character_state(self)


func apply_server_skills(answer: Dictionary) -> void:
	# THE OWNER'S SKILL TOOL: /api/staff/skill set one skill or all six, and
	# this copies the server's answer - the level, no XP into it and the next
	# threshold - so the bars, the damage, the defense tier and the attack
	# speed all read the new level at once. No popup and no sound: a set is
	# not a level-up. Only the six names the game knows are copied; anything
	# else in the answer is left alone rather than set as a stray property.
	var skills: Variant = answer.get("skills", {})
	if not (skills is Dictionary):
		return
	for skill_id in skills:
		var entry: Variant = skills[skill_id]
		if not (entry is Dictionary) or not GameConstants.SKILL_XP_GROWTH.has(str(skill_id)):
			continue
		var id: String = str(skill_id)
		var new_level: int = clampi(int(entry.get("level", 1)), 1, 99)
		set(id, new_level)
		set(id + "_xp", maxi(0, int(entry.get("xp", 0))))
		var next: int = int(entry.get("xp_next", 0))
		set(id + "_xp_next", next if next > 0 else xp_needed_for_skill_id(id, new_level))
	CharacterData.save_character_state(self)


func xp_needed_for_skill(skill_level: int, base := 100, factor := 1.18) -> int:
	# Defaults repeated here rather than referencing PlayerStats.SKILL_XP_BASE,
	# because a default argument is part of this method's public signature and
	# several callers pass their own. PlayerStats holds the same two numbers.
	return PlayerStats.xp_needed_for_skill(skill_level, base, factor)


func xp_needed_for_skill_id(skill_id: String, skill_level: int) -> int:
	# THE FACTOR COMES FROM THE TABLE, NOT FROM THE CALL SITE.
	#
	# Each gain_*_xp() below used to pass its own literal - 1.25 for attack,
	# 1.12 for fishing, and so on - while GameConstants.SKILL_XP_GROWTH held the
	# same six numbers and was the copy exported to the server. Two hand-kept
	# copies of one pacing decision, with nothing checking they agreed.
	#
	# That is the exact shape of the bug this project has already paid for once:
	# gameconstants.gd's own header records the character XP formula living in
	# two places, drifting, and the sanitizer rewriting honest saves - 1,636 XP
	# became 52 million at level 20. The skill curves had quietly grown the same
	# problem, and it got worse the moment the server started granting attack,
	# fishing and cooking: a literal drifting here would make the bar the player
	# watches disagree with the level the server actually stores.
	#
	# The fallback is PlayerStats.SKILL_XP_FACTOR, which is also what
	# gamedata.py falls back to for an unlisted skill, so an id missing from the
	# table is paced identically on both sides rather than two different ways.
	return PlayerStats.xp_needed_for_skill(
		skill_level,
		GameConstants.SKILL_XP_BASE,
		float(GameConstants.SKILL_XP_GROWTH.get(skill_id, PlayerStats.SKILL_XP_FACTOR)))


# =============================================================================
# UNIVERSAL DAMAGE SCALING
# =============================================================================
# Aliases. The formulas and the reasoning behind both of these — including why
# the attack-speed multiplier is capped — are in PlayerStats.
const ATTACK_DAMAGE_PERCENT_PER_LEVEL := PlayerStats.ATTACK_DAMAGE_PERCENT_PER_LEVEL
const MAGIC_DAMAGE_PERCENT_PER_LEVEL  := PlayerStats.MAGIC_DAMAGE_PERCENT_PER_LEVEL

func get_damage_multiplier() -> float:
	# Skills, then whatever is worn. Every class's hit and the pet's shot come
	# through here, so a Fury amulet reaches all of them without a line in any
	# class file.
	#
	# THEN A MIGHT MEAL (0.74.0), multiplied in the same way and for the same
	# reason as the amulet: "+5% damage" is a twentieth of whatever this
	# character already hits for. The server raises its bound on the hit by the
	# same percent (combat_bounds()), so a buffed kill is never refused.
	#
	# AND A DESCENT RUN'S MIGHT AND BERSERK (0.112.0), 1 off a run. The
	# Descent is no booked area and its monsters pay nothing, so the server
	# holds no hit there to a bound.
	return PlayerStats.damage_multiplier(attack, magic) \
		* PlayerStats.gear_damage_factor(equipped_bonus("bonus_damage_percent")) \
		* FoodBuff.damage_factor() * DescentBoons.damage_factor()


const AGILITY_ATTACK_SPEED_PERCENT_PER_LEVEL := PlayerStats.AGILITY_ATTACK_SPEED_PERCENT_PER_LEVEL
const MAX_ATTACK_SPEED_MULTIPLIER := PlayerStats.MAX_ATTACK_SPEED_MULTIPLIER


func get_attack_speed_multiplier() -> float:
	# How much faster than base this character attacks. 1.0 at agility 1.
	# DIVIDE a cooldown by this; don't multiply a rate by it and forget the cap.
	return PlayerStats.attack_speed_multiplier(agility)


func hasten(seconds: float) -> float:
	# A COOLDOWN, SHORTENED BY AGILITY — and the only place that division
	# happens, which is the whole reason it exists.
	#
	# get_attack_speed_multiplier() was defined, unit tested, and called by
	# nothing on the player. pet.gd found it and used it, so agility made your
	# PET attack faster while you attacked at exactly the base rate. The stat
	# sold one thing and delivered it to somebody else.
	#
	# Four classes gate their attacks on four different exported values —
	# attack_lock_duration, spell_cooldown, shot_cooldown, aura_tick — so the
	# obvious fix is four divisions in four files, which is four chances to
	# forget one and no way to notice which. They all come through here.
	#
	# GUARDED AGAINST A ZERO MULTIPLIER. It cannot be zero today, because
	# attack_speed_multiplier() clamps to at least 1.0 — but dividing by a stat
	# is not the place to depend on someone else's clamp holding forever.
	var multiplier: float = get_attack_speed_multiplier()
	if multiplier <= 0.0:
		return seconds
	return seconds / multiplier


# =============================================================================
# SKILL XP
# =============================================================================

# =============================================================================
# THE AFK GUARD
# =============================================================================
# WHAT THIS CLOSES. Summon a pet, walk into a corner of the navmesh where
# enemies can reach you but cannot surround you, and leave. The pet keeps
# killing; combat.gd grants the kill's attack XP to its owner; the enemies
# keep hitting you and take_damage() grants defense XP for each hit; and
# percentage-based regen refills the chip damage between swings. Nothing about
# that loop needs a person in the chair, and it runs until the client is
# closed.
#
# THE REGEN IS NOT THE BUG, which is worth saying because it looks like it.
# take_damage() calls _set_active(), so being hit already stops regen dead and
# discards part-earned points — regen is strictly a between-fights mechanic and
# it behaves like one. It just happens that an enemy landing a hit every couple
# of seconds leaves gaps longer than the one-second idle threshold, and a
# character with several hundred max HP refills faster in those gaps than a
# low-level enemy empties it. Tightening that would make ordinary combat harsher
# for everyone in order to punish something only the AFK case does.
#
# So the guard is on the REWARD, not on the survival. Skill XP stops accruing
# once nobody has touched an input for a while. It changes nothing for anyone
# playing — three minutes without a single keypress is not a lull in a fight,
# it is an empty chair — and the pet still fights, the loot still drops, and
# the character still survives. You simply stop levelling for being absent.
#
# HONEST ABOUT WHAT IT DOES NOT STOP: a weight on a key, or an autoclicker,
# still reads as input. That is a much higher bar than walking away, and the
# real answer for it is server-side kill validation, which this client cannot
# do alone — see the note about unverified kill events in the server work.
const AFK_XP_CUTOFF_SECONDS: float = 180.0

var _last_input_ms: int = 0
var _afk_notified: bool = false


func seconds_since_input() -> float:
	# Time.get_ticks_msec() starts at 0, and so does _last_input_ms, so a
	# character who has genuinely never pressed anything reads as idle from
	# the moment the game has been open longer than the cutoff. That is the
	# correct answer rather than an edge case to paper over.
	return float(Time.get_ticks_msec() - _last_input_ms) / 1000.0


func is_afk() -> bool:
	return seconds_since_input() >= AFK_XP_CUTOFF_SECONDS


var _testing_notified: bool = false


func _xp_is_earned() -> bool:
	# Called by all three gain_*_xp() functions. Says so once and then stays
	# quiet: a notice every time an enemy hit an absent player would be its own
	# kind of spam, and the one line is for the person who comes back and
	# wonders why nothing moved.
	# THE TESTING GROUND TRAINS NOTHING (0.186.0, testingground.gd EVERYONE'S,
	# ALONE): open to everybody now, and a horde to stand in is no place to
	# farm Defence.
	if GameState.testing_ground:
		if not _testing_notified:
			_testing_notified = true
			show_notice("Testing Ground - no skill XP")
		return false
	_testing_notified = false
	if not is_afk():
		_afk_notified = false
		return true

	if not _afk_notified:
		_afk_notified = true
		show_notice("Away — no skill XP")
	return false


# ATTACK IS THE SERVER'S, AND IT IS SET, NOT ADDED UP.
#
# Attack trains only at the kill: /api/combat/kill rolls the enemy's attack XP,
# applies the class specialty (a warrior's 1.5) and banks it. This used to be an
# optimistic local copy - every swing, aura tick, stalagmite and turret shot
# added its own 2-5 XP here, and the kill's amount was scaled again by
# skill_proficiency - none of which the server ever saw. A healer watched attack
# climb tens of XP a second, a warrior half again as fast as it was recorded,
# and both lost it at the next login, levels and the damage they carry included.
#
# So the kill's answer is copied onto the bar: the level, the XP inside it and
# the next threshold, exactly as banked. A level-up still pops.
func apply_server_attack(new_level: int, new_xp: int, new_xp_next: int) -> void:
	var before: int = attack
	attack = maxi(new_level, 1)
	attack_xp = maxi(new_xp, 0)
	attack_xp_next = new_xp_next if new_xp_next > 0 else xp_needed_for_skill_id("attack", attack)
	if attack > before:
		_spawn_skillup_popup("attack", attack)
	CharacterData.save_character_state(self)


# The fallback for an answer that carries only the amount (a server older than
# apply_server_attack()). The amount is already what the server banked, so it
# is added as it is - no proficiency, no AFK gate; both were the server's call.
func gain_attack_xp(amount: int) -> void:
	if amount <= 0:
		return
	attack_xp += amount
	while attack_xp >= attack_xp_next:
		attack += 1
		attack_xp -= attack_xp_next
		attack_xp_next = xp_needed_for_skill_id("attack", attack)
		_spawn_skillup_popup("attack", attack)
	_save_soon()


func gain_defense_xp(amount: int) -> void:
	if not _xp_is_earned():
		return
	# SERVER-OWNED (E-2): the RAW amount goes to the server, which applies the
	# class specialty (a tank's 1.5) and stores the record. The bar here is
	# optimistic, and SkillTrainer says how much of it to show: the server's
	# rounding, so the two agree. See SkillTrainer.report().
	var scaled_amount: int = SkillTrainer.report("defense", amount,
		float(skill_proficiency.get("defense", 1.0)))
	var tier_before: String = _get_defense_tier()["name"]
	defense_xp += scaled_amount
	while defense_xp >= defense_xp_next:
		defense += 1
		defense_xp -= defense_xp_next
		defense_xp_next = xp_needed_for_skill_id("defense", defense)
		_spawn_skillup_popup("defense", defense)
	# NEW: a tier crossing (Novice -> Trained -> ... -> Unbreakable) is a
	# bigger moment than an ordinary skill level-up, so it gets its own,
	# more prominent popup on top of the normal one above.
	var tier_after: String = _get_defense_tier()["name"]
	if tier_after != tier_before:
		_spawn_defense_tier_popup(tier_after)
	_save_soon()


func gain_agility_xp(amount: int) -> void:
	# Gated like the rest, for consistency rather than because this one is
	# exploitable: agility XP comes from sprinting, which means holding a key,
	# which is already the thing is_afk() measures. Left ungated it would be
	# the one skill that still climbed while away, which is the kind of
	# inconsistency that later reads as an oversight rather than a decision.
	if not _xp_is_earned():
		return
	# SERVER-OWNED (E-2): reported raw; agility has no class specialty, so what
	# is shown is what was earned.
	var shown: int = SkillTrainer.report("agility", amount)
	agility_xp += shown
	while agility_xp >= agility_xp_next:
		agility += 1
		agility_xp -= agility_xp_next
		agility_xp_next = xp_needed_for_skill_id("agility", agility)
		_spawn_skillup_popup("agility", agility)
	_save_soon()


# A SAVE A FRAME, NOT A HIT (0.174.4). The owner, a warrior swinging at a
# 5,000 horde: "getting stutters with warriors projectile". Every slime a
# wave cut gave magic XP, and every gain saved the whole character - its
# stats, its bag, its map, its gear - about 300 times a second; a wave into
# a thick crowd cuts dozens in one physics tick. Timed in the container, the
# save was most of a cut's cost. The XP is added up and reported to the
# server on every gain as before (SkillTrainer); the character is saved at
# the end of the frame, once, however many gains asked.
var _save_soon_queued: bool = false


func _save_soon() -> void:
	"""CharacterData.save_character_state(self), once, at the end of this
	frame."""
	if _save_soon_queued:
		return
	_save_soon_queued = true
	_save_now.call_deferred()


func _save_now() -> void:
	_save_soon_queued = false
	if is_inside_tree():
		CharacterData.save_character_state(self)


func gain_magic_xp(amount: int) -> void:
	if not _xp_is_earned():
		return
	# SERVER-OWNED (E-2): reported raw; the server applies mage and healer's 1.5
	# and stores the record. SkillTrainer answers with the server's rounding.
	var scaled_amount: int = SkillTrainer.report("magic", amount,
		float(skill_proficiency.get("magic", 1.0)))
	magic_xp += scaled_amount
	while magic_xp >= magic_xp_next:
		magic += 1
		magic_xp -= magic_xp_next
		magic_xp_next = xp_needed_for_skill_id("magic", magic)
		_spawn_skillup_popup("magic", magic)
	_save_soon()


# =============================================================================
# CURRENCY
# =============================================================================

func add_gold(amount: int) -> void:
	gold += amount
	gold_changed_signal.emit(gold)
	update_gold_label()
	CharacterData.save_character_state(self)


func set_gold(total: int) -> void:
	# THE SERVER'S NUMBER, NOT A DELTA.
	#
	# /api/loot/take credits gold against its own row and hands the BALANCE back.
	# Adding the amount here instead would mean this client is keeping its own
	# running total, and it still pushes `gold` on every save — so one response
	# lost to a timeout would overwrite the server's figure with a stale one on
	# the very next save, and the loss would look like nothing at all.
	#
	# Landing on the total means a missed response is corrected by the next one
	# that arrives rather than compounding.
	gold = maxi(total, 0)
	gold_changed_signal.emit(gold)
	update_gold_label()
	CharacterData.save_character_state(self)


func update_gold_label() -> void:
	if gold_label:
		gold_label.text = "gold: " + GameConstants.commas(gold)


func add_lusions(amount: int) -> void:
	CharacterData.add_account_lusions(amount)
	lusions_changed_signal.emit(CharacterData.get_account_lusions())
	update_lusions_label()


func set_lusions(total: int) -> void:
	# Same reasoning as set_gold() above: the loot endpoint hands back the
	# balance it landed on, and applying that rather than the amount means a
	# response this client never saw is corrected by the next one it does.
	#
	# Goes through CharacterData because lusions are account-shared — the
	# `lusions` property on this class is a view of that pool, not a field.
	CharacterData.set_account_lusions(maxi(total, 0))
	lusions_changed_signal.emit(CharacterData.get_account_lusions())
	update_lusions_label()


func update_lusions_label() -> void:
	if lusions_label:
		lusions_label.text = "lusions: " + str(lusions)


# =============================================================================
# NAMEPLATE  (who this is, over their head)
# =============================================================================
#
# ATTACHED IN CODE for the same reason the carried light is - see the comment
# over _setup_carried_light(). Four class scenes would be four copies of one
# decision and the first tuning pass would drift three of them.
#
# WRITTEN FOR A SECOND PLAYER THAT DOES NOT EXIST YET. Nothing in this build
# draws anybody else: there is no world sync, so the only body on screen is
# yours. set_nameplate() takes the name and the rank as ARGUMENTS rather than
# reading Api directly, so the day a remote player is spawned it gets a plate
# by being told who it is - which is the difference between this being reused
# and being rewritten.

# WHERE THE TOP OF EACH CLASS'S HEAD ACTUALLY IS, in the character's own
# space. Measured off the art rather than chosen: for each class, the first row
# of non-transparent pixels in its idledown frame, placed through that scene's
# own animatedsprite2d position and offset.
#
# THIS USED TO BE ONE NUMBER, -42, borrowed from the damagelabel that sits
# unused in all four class scenes. One number cannot be right for four classes
# that do not sit in their frames the same way: the warrior's head is at -17,
# so -42 floated the plate twenty-five pixels of empty air above it - which at
# 3x zoom is seventy-five screen pixels. It happened to be nearly right for the
# mage, whose head is at -41, which is why it looked deliberate.
#
# If the art is redrawn, re-measure. A frame whose character moves within it
# changes these and nothing else will notice.
const NAMEPLATE_HEAD_Y := {
	"warrior": -17.0,
	"mage":    -41.0,
	"healer":  -37.0,
	"tank":    -58.0,
}

# How far above the head the bottom of the text sits. Small on purpose: the
# plate belongs to the character, and a gap wide enough to fit another name in
# is a gap somebody else's name will end up in.
const NAMEPLATE_GAP := 3.0

# THE CROWNED'S OWN CROWN. Not drawn for this - cut out of the boss sheet the
# game already ships, so the thing over the owner's head is the same crown the
# player fights their way to the bottom of the crypt to take off something
# else. 26x15 with its outline, which stands a little taller than the 12px
# name and is meant to.
const NAMEPLATE_CROWN_PATH := "res://art/enemy/behemothcrown.png"

# WORN, NOT CARRIED. The crown sits ON TOP of the name rather than beside it,
# which is the difference between a badge and a hat. Beside the name it also
# widened the whole label by 26px, and the wider a nameplate is the sooner it
# runs into somebody else's - which is the thing this plate is supposed to be
# getting out of the way of.
#
# The gap is the air between the bottom of the crown and the top of the
# letters. One pixel: the two are meant to be touching.
const NAMEPLATE_CROWN_GAP := 1.0

# WHO WEARS IT. One account, named in the server's environment, and it is not a
# rank that can be handed out - see is_owner() in app.py. A badge that more than
# one person can be wearing is not a badge.
const NAMEPLATE_CROWN_RANK := "owner"

# The MOD / DEV badge, worn where the crown is. Smaller than the name: it is a
# mark about the name, and at the name's size it would read as a second name.
const NAMEPLATE_BADGE_FONT_SIZE := 9

# For a class this table has never heard of. The frame's own top edge, worked
# out from the sprite, is closer than any fixed number would be.
const NAMEPLATE_FALLBACK_HEAD_Y := -40.0

# THE CAMERA IS NOT FIXED ANY MORE. Every class scene carries a Camera2D
# authored at zoom = (3, 3), but the "Camera view" setting now drives it
# between 1.0 and 3.0 - so a plate that divided by a hard 3.0 would double in
# apparent size the moment somebody pulled the camera back to 1.5.
#
# The label lives in world space, so the camera magnifies it: a font built at
# 12 and scaled by 1/zoom lands back at an apparent 12px at EVERY zoom. Built
# at 12 rather than at 4 and left alone, because a font asked to render at 4
# has no glyphs left to render with.
#
# The constant below is only the answer for a player with no camera at all,
# which is a character sitting in a scene run straight from the editor.
const NAMEPLATE_FALLBACK_ZOOM := 3.0
const NAMEPLATE_FONT_SIZE := 12

# Above the sprite, which y-sorts. Without this the plate sorts BEHIND the
# character it belongs to, because it sits at a negative y.
const NAMEPLATE_Z := 60


func _setup_nameplate() -> void:
	if _nameplate != null:
		return

	var label := Label.new()
	label.name = "nameplate"
	# NEAREST, like every other pixel in the game. A Label left on the default
	# filter is the one blurry thing on a screen of crisp art.
	label.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.z_index = NAMEPLATE_Z
	label.add_theme_font_size_override("font_size", NAMEPLATE_FONT_SIZE)
	# Outlined, not shadowed. The plate is read against grass, stone, water and
	# whatever an enemy is standing on, and only an outline survives all four.
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 1))
	label.add_theme_constant_override("outline_size", 5)
	label.top_level = false
	add_child(label)
	_nameplate = label

	# LOADED, NOT PRELOADED. preload() resolves when the script is compiled,
	# so a missing or not-yet-imported texture would stop player.gd loading at
	# all rather than costing one crown.
	var crown_texture: Texture2D = load(NAMEPLATE_CROWN_PATH) as Texture2D
	if crown_texture != null:
		var crown := TextureRect.new()
		crown.name = "nameplatecrown"
		crown.texture = crown_texture
		crown.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		crown.mouse_filter = Control.MOUSE_FILTER_IGNORE
		# SIZED TO THE ART, once. A TextureRect outside a container keeps
		# whatever size it is given, and _place_nameplate() measures this to
		# work out where the name starts.
		crown.size = crown_texture.get_size()
		crown.z_index = NAMEPLATE_Z
		crown.visible = false
		add_child(crown)
		_nameplate_crown = crown

	# THE BADGE, built like the plate: outlined, unfiltered, above the sprite.
	# Coloured by rank - the rank colours still mean rank, they are just worn on
	# the badge now rather than painted over the name.
	var badge := Label.new()
	badge.name = "nameplatebadge"
	badge.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	badge.z_index = NAMEPLATE_Z
	badge.add_theme_font_size_override("font_size", NAMEPLATE_BADGE_FONT_SIZE)
	badge.add_theme_color_override("font_outline_color", Color(0, 0, 0, 1))
	badge.add_theme_constant_override("outline_size", 4)
	badge.visible = false
	add_child(badge)
	_nameplate_badge = badge

	set_nameplate(Api.username, Api.role)

	# RANK CAN CHANGE MID-SESSION. api.gd re-reads it on every heartbeat, so a
	# promotion lands without a relog - and the plate has to repaint when it
	# does. Connecting beats checking a string that almost never changes on a
	# timer of its own, forever.
	if not Api.identity_changed.is_connected(_on_identity_changed):
		Api.identity_changed.connect(_on_identity_changed)

	# AND WHEN THE CAMERA MOVES. Settings applies the new zoom to the camera
	# before it emits, so by the time this runs the camera already holds the
	# number _place_nameplate() is about to read.
	if not Settings.changed.is_connected(_on_setting_changed):
		Settings.changed.connect(_on_setting_changed)


func set_nameplate(display_name: String, rank: String, guild_tag: String = "",
		hue: Variant = null) -> void:
	"""Who this body is. Public so a remote player can be told.

	THE GUILD IS A DEFAULTED THIRD ARGUMENT, not a fourth thing to remember.
	Every existing caller keeps working and gets no tag, which is correct: the
	two that pass no guild are the login path and the rank-change path, and
	both are immediately followed by a broadcast poll that does pass one.

	AND IT IS AN ARGUMENT RATHER THAN A READ OF Api, for exactly the reason
	stated over _setup_nameplate(): the day a remote player is spawned, its
	plate is built by being TOLD who it is. A guild read out of Api here would
	put the local player's guild over everybody's head."""
	if _nameplate == null:
		return

	var text: String = display_name.strip_edges()
	_nameplate_tag = guild_tag
	# THE TAG SITS ABOVE THE NAME, on its own line, and that is the only place
	# it fits. Beside the name it widens the plate by the length of a guild
	# name - and the comment on NAMEPLATE_CROWN_GAP already explains why a wide
	# plate is the thing this design is trying to avoid: "the wider a nameplate
	# is the sooner it runs into somebody else's".
	#
	# Which puts it under the crown and over the name, so an owner in a guild
	# reads crown, guild, name, top to bottom - largest claim to smallest.
	var tag: String = Api.guild_tag_text(guild_tag)
	if text != "" and tag != "":
		text = "%s\n%s" % [tag, text]

	# AFTER THE TAG IS FOLDED IN, NOT BEFORE. Writing the label first and then
	# building the two-line string would put the name on screen and leave the
	# guild in a local variable.
	#
	# THIS LINE WAS ONCE DELETED BY ACCIDENT while the tag was being added, and
	# the entire 823-check suite still passed - because the nameplate is
	# verified by reading this file rather than by running it, which is the
	# limit CLAUDE.md states in the words "most of it checks agreement, not
	# correctness". Every plate in the game would have been blank. It was
	# caught by diffing against the working copy, and there is now a check
	# below asserting this assignment exists and comes after the tag.
	_nameplate.text = text
	# NOTHING TO SAY, NOTHING ON SCREEN. A game run straight from the editor
	# has no login and so no name, and an empty plate is an outline box
	# hovering over the character for no reason.
	_nameplate.visible = text != ""
	# THE WHOLE PLATE TAKES THE NAME'S COLOUR, including the tag line above the
	# name. Colouring the tag separately needs BBCode, which means a
	# RichTextLabel, which means this plate stops being one Label whose width
	# _place_nameplate() can measure - and a two-pixel gain in prettiness is
	# not worth making the positioning arithmetic guess.
	_nameplate.add_theme_color_override("font_color", _nameplate_colour(hue))
	if _nameplate_crown != null:
		_nameplate_crown.visible = (text != "" and rank == NAMEPLATE_CROWN_RANK)
	if _nameplate_badge != null:
		var word: String = NameTag.badge(rank)
		_nameplate_badge.text = word
		_nameplate_badge.visible = text != "" and word != ""
		if word != "":
			_nameplate_badge.add_theme_color_override("font_color", NameTag.badge_colour(rank))
	_place_nameplate()


func _nameplate_colour(hue: Variant = null) -> Color:
	"""
	What colour this name is drawn in: the one its player chose.

	A PLAYER PICKS THEIRS, AND SO DOES STAFF. Names overlap the moment two
	people stand together, and two names in the same parchment colour are one
	smear - so the hue slider in Options exists to pull them apart.

	THIS USED TO REFUSE STAFF. Rank is the one thing a nameplate says that has
	to be true, and while rank was a colour, letting the owner pick blue meant
	letting a player pick gold. So staff names were locked to their rank colour
	and the slider silently did nothing for them. Rank is worn above the name
	now - the crown, or MOD / DEV - and a player cannot pick either, so the
	colour is free for everybody.

	NULL MEANS THIS CLIENT'S OWN PLAYER, whose colour is the local setting and
	changes the instant the slider moves. A body told about somebody else is
	given their hue, off the wire, so it is never painted in the local
	player's colour by mistake.
	"""
	if hue == null:
		return Settings.name_colour()
	return NameTag.colour(hue)


func _nameplate_zoom() -> float:
	# READ OFF THE CAMERA, not off the setting. Same answer almost always, but
	# the camera is the thing actually doing the magnifying - and reading it
	# means a scene with its own camera, or one the setting has not reached
	# yet, still gets a correctly sized plate.
	var camera: Camera2D = get_node_or_null("camera2d") as Camera2D
	if camera != null and absf(camera.zoom.x) > 0.01:
		return absf(camera.zoom.x)
	return NAMEPLATE_FALLBACK_ZOOM


func _nameplate_head_y() -> float:
	if NAMEPLATE_HEAD_Y.has(character_name):
		return float(NAMEPLATE_HEAD_Y[character_name])

	# An unlisted class. The top of the sprite's FRAME is not the top of the
	# character - there is empty space above it in every one of these sheets -
	# but it is derived from the art rather than invented, so it is the better
	# guess than a constant.
	var sprite: AnimatedSprite2D = get_node_or_null("animatedsprite2d") as AnimatedSprite2D
	if sprite != null and sprite.sprite_frames != null:
		var frames: SpriteFrames = sprite.sprite_frames
		if frames.has_animation(sprite.animation) and frames.get_frame_count(sprite.animation) > 0:
			var texture: Texture2D = frames.get_frame_texture(sprite.animation, 0)
			if texture != null and texture.get_height() > 0:
				return sprite.position.y + sprite.offset.y - texture.get_height() * 0.5
	return NAMEPLATE_FALLBACK_HEAD_Y


func talk_at() -> Vector2:
	"""Where a speech bubble over this character points (talk.gd, 0.171.0):
	just over the name, and over the crown when one is worn."""
	var top: float = _nameplate_head_y() - NAMEPLATE_GAP
	for part in [_nameplate, _nameplate_crown]:
		if part != null and is_instance_valid(part) and (part as Control).visible:
			top = minf(top, (part as Control).position.y)
	return Vector2(0, top - 1.0)


func _place_nameplate() -> void:
	if _nameplate == null:
		return

	var plate_scale: Vector2 = Vector2.ONE / _nameplate_zoom()
	_nameplate.scale = plate_scale

	# PLACED BY ITS BOTTOM EDGE, not its top. A Label is anchored at its
	# top-left and grows downwards, so positioning by the top would move the
	# text every time the font size or the camera zoom changed. What has to
	# stay put is the gap between the text and the head.
	_nameplate.size = Vector2.ZERO
	var wanted: Vector2 = _nameplate.get_combined_minimum_size()
	var text_w: float = wanted.x * plate_scale.x
	var text_h: float = wanted.y * plate_scale.y

	# THE NAME IS PLACED FIRST AND THE CROWN GOES ABOVE IT. Doing it the other
	# way - sizing the pair and then splitting the height - would move the name
	# itself depending on whether a crown was being worn, and the name is the
	# part that has to sit in the same place for everybody.
	var bottom: float = _nameplate_head_y() - NAMEPLATE_GAP
	_nameplate.position = Vector2(-text_w * 0.5, bottom - text_h)

	# Physics interpolation is on in this project, and a node positioned after
	# it has already been drawn once streaks in from the origin. Same call, and
	# the same reason, as the floating damage labels.
	_nameplate.reset_physics_interpolation()

	if _nameplate_crown != null and _nameplate_crown.visible:
		_nameplate_crown.scale = plate_scale
		var crown_w: float = _nameplate_crown.size.x * plate_scale.x
		var crown_h: float = _nameplate_crown.size.y * plate_scale.y
		# CENTRED ON THE CHARACTER, not on the text. The two agree today
		# because the name is centred too, but a long name and a short one
		# would otherwise wear the crown at different angles.
		var crown_bottom: float = (bottom - text_h) - NAMEPLATE_CROWN_GAP * plate_scale.y
		_nameplate_crown.position = Vector2(-crown_w * 0.5, crown_bottom - crown_h)
		_nameplate_crown.reset_physics_interpolation()

	# THE BADGE IS WORN LIKE THE CROWN: centred, just above the letters. Same
	# arithmetic and the same reason - the name is placed first and does not
	# move whether or not anything is worn above it.
	if _nameplate_badge != null and _nameplate_badge.visible:
		_nameplate_badge.scale = plate_scale
		_nameplate_badge.size = Vector2.ZERO
		var badge_size: Vector2 = _nameplate_badge.get_combined_minimum_size() * plate_scale
		var badge_bottom: float = (bottom - text_h) - NAMEPLATE_CROWN_GAP * plate_scale.y
		_nameplate_badge.position = Vector2(-badge_size.x * 0.5, badge_bottom - badge_size.y)
		_nameplate_badge.reset_physics_interpolation()


func _on_identity_changed(new_username: String, new_role: String) -> void:
	set_nameplate(new_username, new_role, _nameplate_tag)


func _on_setting_changed(key: String, _value: Variant) -> void:
	if key == "camera_zoom":
		_place_nameplate()
	elif key == "name_hue":
		# Repainted through set_nameplate() rather than by writing the colour
		# here, so the staff rule above stays in ONE place - a second copy of
		# it is a second chance to let a player paint themselves gold.
		set_nameplate(Api.username, Api.role, _nameplate_tag)


func _typing_in_ui() -> bool:
	# A text field that is visible and can be typed into holds the keyboard.
	# Read-only fields do not count - nothing is being typed into them.
	var focused: Control = get_viewport().gui_get_focus_owner()
	if focused == null or not focused.is_visible_in_tree():
		return false
	if focused is LineEdit:
		return (focused as LineEdit).editable
	if focused is TextEdit:
		return (focused as TextEdit).editable
	return false


# =============================================================================
# DEBUG KEYS (REMOVED, 0.7.1)
# =============================================================================
# F1-F7 and Ctrl+letter used to grant items, pets, lusions and a fishing kit
# and drain mana, and Ctrl+G switched god mode. The owner, 6 Oct: "remove debug
# keys i have a full menu to debug". The owner panel (backquote) does all of it
# through the same server routes - Give item and the Item catalogue for
# anything, Set level and Set skill, the God mode switch - so the keys were a
# second way in to what the panel already does. This script reads no keys of
# its own now; a new testing power goes on the panel, not on a key.


# =============================================================================
# PETS
# =============================================================================
# The mechanics live in PetController. What stays here is the state and the
# decisions: active_pet_id is persisted per character slot by CharacterData, so
# it belongs to the character rather than to the system that spawns things.

func _restore_active_pet() -> void:
	# Re-spawns the active pet on scene load. See active_pet_id's comment for
	# why a String survives a scene change when a node reference cannot.
	#
	# No despawn first, deliberately: the previous pet was freed along with the
	# previous scene, so there is nothing left to remove.
	if active_pet_id == "":
		return

	var scene: PackedScene = PetController.pet_scene_for(active_pet_id)
	if scene == null:
		# The warning naming the reason already came from pet_scene_for().
		# Clearing matters: left set, this would warn on every scene load for
		# the rest of the character's life.
		active_pet_id = ""
		return

	PetController.attach(self, scene.instantiate(), PetController.SUMMON_OFFSET)
	if OS.is_debug_build():
		print("[PET]  restored '%s'" % active_pet_id)


func summon_pet(item_id: String) -> bool:
	# Called when a PET item is used from the inventory.
	#
	# RETURNS FALSE WITHOUT CHANGING ANYTHING if the item cannot be summoned,
	# so the caller can leave it sitting in the inventory rather than consuming
	# it for nothing. That is the whole reason this returns a bool.
	var scene: PackedScene = PetController.pet_scene_for(item_id)
	if scene == null:
		return false

	# One pet at a time, matching the single active_pet_id model - summoning a
	# second REPLACES the first rather than stacking companions.
	PetController.despawn_all(get_tree())
	PetController.attach(self, scene.instantiate(), PetController.SUMMON_OFFSET)

	# Set LAST, and only once everything above succeeded. _restore_active_pet()
	# trusts this string to name a pet that resolves, and CharacterData persists
	# it, so a bad value here would follow the save around.
	active_pet_id = item_id
	# SAVED NOW (0.56.0). It rode along with whatever saved next - an XP gain,
	# a hit, a walk - so a pet summoned and then a door, or a closed tab, came
	# back without it. The owner, on a phone: "looted a mage pet but is not
	# deploying".
	CharacterData.save_character_state(self)

	# Success path only. A summon sound for a pet that never appeared is worse
	# than silence.
	Audio.play("pet_summon")

	if OS.is_debug_build():
		print("[PET]  summoned '%s'" % active_pet_id)
	return true


func dismiss_pet() -> void:
	# Despawn AND forget. The despawn on its own is what summon_pet() does when
	# replacing a pet, where active_pet_id is about to be overwritten anyway.
	# This is for genuinely putting the pet away, so it has to clear the id too
	# or the pet reappears on the next scene load.
	PetController.despawn_all(get_tree())
	active_pet_id = ""
	CharacterData.save_character_state(self)


# =============================================================================
# EQUIPMENT
# =============================================================================
# THE SLOT NAMES ARE NOT WRITTEN OUT HERE. ItemData.slot_name() derives them
# from ItemData.EquipSlot itself, which is the only place on the client that
# knows what a slot is called — see the long note beside that function for why
# a second copy is a bug waiting rather than a convenience.

static func slot_name_for_item(item_id: String) -> String:
	# Which slot an item is worn in, or "" if it is not equipment at all.
	var data: ItemData = ItemRegistry.get_item(item_id)
	if data == null:
		return ""
	return ItemData.slot_name(int(data.equip_slot))


func equipped_id(slot_name: String) -> String:
	return str(equipped.get(slot_name, ""))


func equip_check(item_id: String) -> Dictionary:
	# MAY THIS CHARACTER WEAR THIS? The same three questions gamedata.py's
	# equip_check() asks, in the same order, returning the same shape:
	#
	#     {"ok": false, "reason": "unknown"}                  no such item
	#     {"ok": false, "reason": "notgear"}                  not equipment
	#     {"ok": false, "reason": "class", "allowed": [...]}  wrong class
	#     {"ok": false, "reason": "level", "needs": N}        too low
	#     {"ok": true,  "slot": "helm"}
	#
	# TWO COPIES OF ONE RULE, DELIBERATELY, and the same arrangement
	# inventoryscreen.gd already uses for consumables: the client refusing is a
	# courtesy — it greys the slot out and says why — and the server refusing
	# is the rule. If these two ever disagree the server wins, and the symptom
	# is a save that comes back 400 rather than a stat nobody earned.
	#
	# THE SLOT ITSELF IS NOT A QUESTION HERE. The server checks that a sword
	# was not sent for the helm slot because it receives both halves and has to
	# assume neither. This function derives the slot FROM the item, so there is
	# nothing to disagree with.
	var data: ItemData = ItemRegistry.get_item(item_id)
	if data == null:
		return {"ok": false, "reason": "unknown"}

	var slot_name: String = ItemData.slot_name(int(data.equip_slot))
	if slot_name == "":
		return {"ok": false, "reason": "notgear"}

	# AN EMPTY required_classes MEANS ANYONE. Rings and amulets are shared by
	# every class, so emptiness is tested before membership — reading an empty
	# list as "nobody" would take all the jewellery away from everybody.
	if not data.required_classes.is_empty():
		var class_id: String = CharacterData.active_class_id()
		if not data.required_classes.has(class_id):
			return {"ok": false, "reason": "class", "allowed": data.required_classes}

	if level < data.required_level:
		return {"ok": false, "reason": "level", "needs": data.required_level}

	return {"ok": true, "slot": slot_name}


func equip(item_id: String) -> bool:
	# Wearing something is one assignment. WHAT WAS THERE IS NOT PUT ANYWHERE,
	# because it never left the bag to begin with: a slot holds an item_id, not
	# the item, so swapping a sword for a better sword moves nothing and the
	# old one is still sitting where it was.
	#
	# That is the whole reason the "slots point at a bag item" shape was chosen
	# over moving items into an equipment container. There is no second place
	# for an item to be, so there is no way for one to be in both or neither —
	# which is the bug every inventory system in this genre ships at least once.
	var verdict: Dictionary = equip_check(item_id)
	if not verdict["ok"]:
		return false
	equipped[str(verdict["slot"])] = item_id
	refresh_gear_stats()
	return true


func unequip(slot_name: String) -> String:
	# Returns what came off, or "" if the slot was already empty. Nothing is
	# given back because nothing was taken.
	var was: String = equipped_id(slot_name)
	if was != "":
		equipped.erase(slot_name)
		refresh_gear_stats()
	return was


func equipped_weapon_damage() -> int:
	# THE MIDDLE OF THE BAND, not a hit. For tooltips and for anything that
	# wants to compare two weapons without rolling dice at them.
	var data: ItemData = ItemRegistry.get_item(equipped_id("weapon"))
	if data == null:
		return 0
	return data.damage


func equipped_weapon_range() -> Vector2i:
	# What a tooltip should print: "15 - 25", the band a hit actually lands in.
	var data: ItemData = ItemRegistry.get_item(equipped_id("weapon"))
	if data == null:
		return Vector2i.ZERO
	return PlayerStats.weapon_damage_range(data.damage, data.damage_spread)


func equipped_weapon_attack() -> int:
	# WHAT PRESSING ATTACK DOES, as an ItemData.WeaponAttack member: NONE for
	# bare hands and for every weapon below mythic, which leaves the class's
	# own attack alone. See the enum's note in itemdata.gd.
	#
	# The empty slot is answered before the registry is asked, for the reason
	# weapon_damage_roll() gives below - get_item("") warns, and this is read
	# on every press of attack.
	var worn: String = equipped_id("weapon")
	if worn == "":
		return ItemData.WeaponAttack.NONE
	var data: ItemData = ItemRegistry.get_item(worn)
	if data == null:
		return ItemData.WeaponAttack.NONE
	return int(data.weapon_attack)


# ONE CAST IN TEN COMES TWICE. The owner's number for the meteor: "10% chance
# meteor double casts ... we need to spread out the double cast". The mana is
# paid once; the second meteor is the luck. (Dynamite rolled it too until
# 0.18.0, when its one in ten became a bundle of three - tank.gd, THE ROLL.)
#
# A var rather than the const alone so a test can make the roll certain either
# way instead of casting until the dice agree.
const WEAPON_DOUBLE_CHANCE: float = 0.10
var double_cast_chance: float = WEAPON_DOUBLE_CHANCE


func rolls_double() -> bool:
	# The owner panel's "Always roll the 10%" (common_forced()) makes it every cast.
	return common_forced() or randf() < double_cast_chance


func rare_forced() -> bool:
	"""TRUE while the owner panel's "Always roll the 1%" switch is on
	(GameState.force_rare_rolls), and only for the rank god mode needs: every
	mythic attack then takes its rare roll - the pull, the blood, the five."""
	return GameState.force_rare_rolls and Api.role_at_least(Api.GOD_MODE_MIN_ROLE)


func common_forced() -> bool:
	"""TRUE while the owner panel's "Always roll the 10%" switch is on
	(GameState.force_common_rolls), for god mode's rank: every mythic attack
	takes its common roll - the second meteor, the wide axe, the three sticks."""
	return GameState.force_common_rolls and Api.role_at_least(Api.GOD_MODE_MIN_ROLE)


# WHERE A WEAPON'S ATTACK GOES. Thrown things (the axe, a stick of dynamite) go
# in the area's y-sorted "projectiles" container with everything else in the
# air; a meteor goes on the scene root, like the stalagmite, because it draws
# its own layers. spawn_parent_override is for the tests: a character built
# outside the tree - the way the suite builds them, so that player.gd's
# _ready() does not load a save - can still throw into an arena.
var spawn_parent_override: Node = null


func spawn_parent(in_the_air: bool = true) -> Node:
	if spawn_parent_override != null:
		return spawn_parent_override
	if in_the_air:
		var container: Node = get_tree().get_first_node_in_group("projectiles")
		if container != null:
			return container
	return get_tree().current_scene


# A SHORT SHAKE, for the two weapons that hit the ground hard. Small on purpose:
# a mage can bring a meteor down twice a second, and a camera that moved more
# than a couple of pixels for each would be a reason to stop playing. A new
# shake replaces one in progress rather than stacking on it, for the same
# reason. The offset is the camera's own, so the world shakes and the HUD,
# which is on a CanvasLayer, does not.
var _shake_tween: Tween = null


func shake_camera(strength: float, seconds: float) -> void:
	if strength <= 0.0 or seconds <= 0.0 or not is_inside_tree():
		return
	var camera: Camera2D = get_node_or_null("camera2d") as Camera2D
	if camera == null:
		return
	if _shake_tween != null and _shake_tween.is_valid():
		_shake_tween.kill()
	_shake_tween = camera.create_tween()
	var steps: int = maxi(2, int(seconds / 0.03))
	for i in steps:
		var fade: float = 1.0 - float(i) / float(steps)
		var nudge := Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * strength * fade
		_shake_tween.tween_property(camera, "offset", nudge.round(), seconds / float(steps))
	_shake_tween.tween_property(camera, "offset", Vector2.ZERO, 0.03)


func weapon_damage_roll() -> int:
	# ONE HIT'S WORTH OF WEAPON, rolled fresh. 0 when nothing is equipped,
	# which is what makes the class's own base damage a real floor rather than
	# a formality — see PlayerStats.roll_weapon_damage().
	#
	# ADDED TO THE CLASS BASE BY ITS CALLER, never substituted for it. All four
	# classes read this the same way:
	#
	#     roundi((own_base + weapon_damage_roll()) * get_damage_multiplier())
	#
	# WHY ADDING RATHER THAN REPLACING, since warrior.gd's own comment used to
	# ask for a replacement: replacing means an unarmed character deals nothing,
	# which turns the first weapon into a power switch rather than an upgrade.
	# It also has no sensible answer for the tank, whose damage is an aura
	# ticking four times a second, or the healer, who fires ten shots a second
	# — a weapon's damage is one number and those are not one kind of hit.
	# ASKED ONLY WHEN THERE IS SOMETHING TO ASK ABOUT. An empty weapon slot is
	# the normal state of a character who has not found a sword yet, not a
	# lookup failure — but ItemRegistry.get_item("") cannot tell those apart
	# and warns about an unknown item_id, once per swing. At one swing a
	# second that is a warning per second, through a push_warning that carries
	# a full stack trace, for a character doing nothing wrong.
	var worn: String = equipped_id("weapon")
	if worn == "":
		return 0

	var data: ItemData = ItemRegistry.get_item(worn)
	if data == null:
		return 0
	return PlayerStats.roll_weapon_damage(data.damage, data.damage_spread)


func base_attack_damage() -> int:
	# WHAT THIS CLASS HITS FOR WITH ITS HANDS EMPTY. Overridden by all four;
	# the base answers 0, which reads as "this class has no attack".
	#
	# It exists so that nothing outside the class scripts has to know whether
	# the number is called base_melee_damage, damage_per_magic or aura_damage.
	# The equipment panel wants to print what the character actually hits for,
	# and asking it that question directly is better than teaching a UI panel
	# three different field names and which class uses which.
	return 0


func attack_damage_range() -> Vector2i:
	# WHAT ONE HIT ACTUALLY LANDS FOR, low and high, weapon and skills folded
	# in — the same arithmetic the four classes do at the moment they swing:
	#
	#     roundi((own_base + weapon_damage_roll()) * get_damage_multiplier())
	#
	# with the roll's two extremes in place of the roll. So the pair of numbers
	# the equipment panel prints are the pair a player will actually see pop
	# off an enemy, rather than a separate estimate that drifts the first time
	# one of the four is tuned.
	var low: int = base_attack_damage()
	var high: int = low

	var data: ItemData = ItemRegistry.get_item(equipped_id("weapon"))
	if data != null and data.damage > 0:
		var band: Vector2i = PlayerStats.weapon_damage_range(data.damage, data.damage_spread)
		low += band.x
		high += band.y

	var mult: float = get_damage_multiplier()
	return Vector2i(roundi(float(low) * mult), roundi(float(high) * mult))


func attack_period() -> float:
	# SECONDS BETWEEN ONE HIT AND THE NEXT, for this class. Overridden by all
	# four; the base answers 0.0, which every caller reads as "do not know".
	#
	# IT EXISTS FOR THE TOOLTIP, and for the reason the tooltip needs it: an
	# ember scepter carries 13 damage and an ember sword carries 100, for
	# almost the same gold, because one fires ten times a second and the other
	# swings once. Per-hit numbers make that pair look like a swindle and a
	# bargain. Damage per second makes them look like what they are, and this
	# is the number the division needs.
	#
	# ASKED OF THE LIVE CHARACTER rather than read from a table, so there is no
	# copy of the four cooldowns to drift out of step with the four @exports
	# that actually govern them.
	#
	# AGILITY IS FOLDED IN, because it is now actually delivered. Each override
	# returns hasten(its own cooldown), so the dps this feeds is the rate the
	# character really attacks at rather than the rate it would attack at with
	# no agility.
	#
	# This comment used to say the opposite, and said so accurately: the
	# multiplier existed, was tested, and nothing called it. The tooltip
	# deliberately under-promised rather than advertise a speed the game did
	# not deliver. Both halves are fixed together — see Player.hasten().
	return 0.0


func damage_taken(amount: int, element: int = Element.Type.NONE) -> int:
	# WHAT A HIT OF THIS SIZE AND ELEMENT LEAVES, the arithmetic take_damage()
	# applies, kept apart so it can be asked without the hit landing. Three
	# shares, each taken off what the one before left: the defense tier, the
	# armour, and the resistance to this element (equipped_resistance(), 0 for
	# a physical hit) - a fire sprite's shot against fire-resistant plate.
	# Multiplied, never added, so nothing reaches zero; maxi(1, ...) is the
	# floor under all three.
	#
	# THE STIRRING LANDS (0.46.0, lands.gd): a hit of the land that is stirring
	# lands harder, and resistance to it counts for more - still held to
	# RESIST_CAP. Both 1 for every other element, and for every hit when
	# nothing stirs.
	#
	# SOAKED AND WITHERED (0.93.3, statuseffects.gd): soaked, the defence
	# tier's share and the armour's count for half; withered, the hit lands
	# twice as big. Both 1 with no effect on.
	var defence: float = effects_defence_scale()
	var reduction: float = _get_defense_tier()["reduction"] * defence
	var armour: float = PlayerStats.armour_reduction(armour_total()) * defence
	var resist_percent: float = minf(float(equipped_resistance(element)) * Lands.resist_scale(element),
		float(GameConstants.RESIST_CAP))
	var resisted: float = resist_percent / 100.0
	# EVERY HIT AT HALF (0.93.6, PlayerStats.HIT_TAKEN): the owner's "take
	# more hits". And THE FORGE'S FIRE (0.121.0, minigame_hit_scale()). And
	# THE DIFFICULTY DIALS (0.192.0): an area the owner made tougher hits that
	# much harder (Lands.tougher_here(), 1 for none).
	var landing: float = float(amount) * Lands.hit_scale(element) * effects_damage_scale() * PlayerStats.HIT_TAKEN \
		* minigame_hit_scale(element) * Lands.tougher_here()
	return maxi(1, int(landing * (1.0 - reduction) * (1.0 - armour) * (1.0 - resisted)))


func minigame_hit_scale(element: int) -> float:
	# THE FORGE'S FIRE (0.121.0, forgerun.gd hit_scale()): the owner, "His
	# armour repels fire, so fire sprites and lava splash do less to him" - a
	# tank's fire hits on the island land at its TANK_FIRE. 1 for anything
	# else, and everywhere but the Forge.
	# THE DESCENT'S STACKS (0.129.0, descentboons.gd stack_scale()): an
	# element hits harder for each stack of it on you. 1 off a run.
	var stacked: float = DescentBoons.stack_scale(element)
	if element != Element.Type.FIRE or not is_inside_tree():
		return stacked
	var run: Node = get_tree().get_first_node_in_group(&"forge_run")
	if run == null or not run.has_method("hit_scale"):
		return stacked
	return float(run.call("hit_scale", self, element)) * stacked


func equipped_resistance(element: int) -> int:
	# HOW MANY PERCENT OF A HIT OF THIS ELEMENT what is worn takes off: every
	# piece that rolled a resistance to it, added up, never past RESIST_CAP. A
	# physical hit (NONE) is armour's business alone.
	if element == Element.Type.NONE:
		return 0
	var total: int = 0
	for slot_name in equipped:
		var data: ItemData = ItemRegistry.get_item(str(equipped[slot_name]))
		if data != null and int(data.resist_element) == element:
			total += int(data.resist_percent)
	return mini(total, GameConstants.RESIST_CAP)


func resistances() -> Array:
	# [[element, percent], ...] for every element something worn resists,
	# strongest first - each already held to RESIST_CAP. For the Gear window.
	var out: Array = []
	for element in GameConstants.RESIST_ELEMENTS:
		var percent: int = equipped_resistance(int(element))
		if percent > 0:
			out.append([int(element), percent])
	out.sort_custom(func(a, b): return int(a[1]) > int(b[1]) or (int(a[1]) == int(b[1]) and int(a[0]) < int(b[0])))
	return out


func equipped_armor_value() -> int:
	# The defensive half, summed across every worn piece — read by take_damage()
	# through PlayerStats.armour_reduction(). A weapon contributes 0 and is
	# summed anyway rather than skipped: the day a sword carries armour, this
	# should not be the line that has to remember.
	var total: int = 0
	for slot_name in equipped:
		var data: ItemData = ItemRegistry.get_item(str(equipped[slot_name]))
		if data != null:
			total += data.armor_value
	return total


func armour_total() -> int:
	# THE ARMOUR A HIT MEETS: what is worn, and a GUARD meal's on top while it
	# lasts (0.74.0, FoodBuff). Kept apart from equipped_armor_value(), which
	# is what the gear adds and says so in its name; this is the one
	# damage_taken() takes a share off by, and the Gear window's Armour row.
	return equipped_armor_value() + FoodBuff.armour()
