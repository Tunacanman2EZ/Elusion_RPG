# swarm.gd - the endless run's horde: thousands of small slimes, cheap (0.93.0).
#
# The owner: an endless map whose monsters get harder as time goes on, "for 4
# players and maybe 3000 enemies". A real monster is a whole creature - its
# own node, navigation, collision, threat rings, attacks and a health bar -
# and the 16x stress test showed his PC holds about 6,000 of those standing
# about, not 3,000 all chasing at once. So the horde is not made of monsters.
# Each swarmling is a row in a few packed arrays:
#
#   - NO NODE. Where it stands, which way it is going, its health and its
#     state are numbers here (px, py, hp, state...). Nothing of it is in the
#     scene tree, the physics world or the navigation map.
#   - ONE DRAW. Every swarmling is an instance of one MultiMesh, drawn with
#     swarm.gdshader from the small slime's own sheet, recoloured to the run's
#     element. The shader picks the frame and facing, and draws the walk
#     between this step and the last, so the crowd moves smoothly while it
#     thinks only STEPS_PER_SECOND (20) times a second.
#   - NO PATHFINDING. Each one heads for the player and is pushed off where
#     the crowd is thick (a grid of how many stand in each CELL), and kept in
#     the arena and out of the corridor by rectangles.
#
# IT IS HIT BY EVERY ATTACK THE GAME HAS, through a few stand-ins. Every
# player attack - a sword's swing, a wave, a spike, an orb, a pet's arrow -
# finds what it hits by touching a hurtbox whose parent is in the "enemies"
# group and has take_damage(). PROXIES (96) such stand-ins (swarmproxy.gd)
# are moved each physics tick onto the swarmlings nearest the player, and a
# blow on one is a blow on the swarmling it stands on.
#
# AND WHERE THE PLAYER'S ATTACKS LAND (0.94.1). The owner: "i tossed down my
# mythic weapon as warrior would hit enemies then later it stopped hitting
# enemies". The Double Axe spins up to 170 px away; once a stage's crowd was
# past PROXIES, every stand-in held a slime round the player, and the axe
# spun among slimes with none. So anything a player's attack leaves out on
# the floor - the axe, a dynamite, a meteor, a burning crater, a spike
# circle - joins FOCUS_GROUP with swarm_reach(), and FOCUS_PROXIES more
# stand-ins take the slimes within that reach (and FOCUS_MARGIN, for one in
# flight) of any of them. One slime, one stand-in, whichever pool holds it:
# two on one would take every blow twice.
#
# IT HITS BACK BY TOUCH: every TOUCH_SECONDS the player takes one hit,
# touch_damage for each swarmling within BITE of them up to TOUCH_MOST, through
# Player.take_damage() - armour, resistance, god mode and the defence XP as
# for any hit.
#
# ONE SWARM FOR A PARTY (0.93.3). Every game in a party's arena moves its own
# copy of the swarm, and the copies are kept the same by what changes them,
# never by where 3,000 slimes stand (endlessparty.gd passes it):
#   - BORN IN THE SAME SLOTS, AT THE SAME SPOTS. The game leading the run picks
#     the slots (take_slots()) and a seed; spawn_batch() places every slime
#     from that seed alone, so every copy draws the same slime in the same
#     slot. Each slot remembers the batch it was born in (gen).
#   - HIT BY NUMBER. A blow landed here is told as [slot, batch, damage]
#     (struck); one landed elsewhere is applied by hurt_remote(), and only to
#     the slime of that batch - a slot dead and born again since takes
#     nothing. Every copy takes every hit, so every copy's count is the same
#     and each slime dies on every screen.
#   - EACH GOES FOR THE NEAREST. `others` holds where the party's other
#     players stand (drawn by presence); a slime heads for whichever of them,
#     or this game's player, is nearest. Only this game's player is hurt here:
#     each player is hurt by the slimes on their own screen.
# A game that walks in mid-run is sent every slime as it stands
# (export_alive(), import_alive()). The copies drift a few px apart, as each
# game sees the others a tenth of a second late; a slime is its number, and a
# death is a death wherever it is drawn. Alone, none of this is used, and the
# swarm runs as it did. Nothing it does is worth anything to the server yet.
extends Node2D

signal killed(at: Vector2)
## A blow this game landed (not one told by another game): which slot, the
## batch it was born in, the whole damage, and whether it died of it.
signal struck(slot: int, batch: int, damage: int, died: bool)

const SwarmProxy := preload("res://src/world/endless/swarmproxy.gd")
const LagTests := preload("res://src/systems/lagtests.gd")
const MeshRing := preload("res://src/shared/meshring.gd")
const StatusEffects := preload("res://src/characters/statuseffects.gd")
const SHADER := preload("res://src/world/endless/swarm.gdshader")
const SHEET := preload("res://art/enemy/slime.png")

# 5,000 SINCE 0.148.0 (the owner: "4 players attacking with 5000 slimes i
# think that would be a massive showcase"). A phone, and any party with one in
# it, is held at endlessrun.gd PHONE_CROWD (1,000) as before.
#
# ROOM FOR 10,000 (0.175.0). The owner, in the Testing Ground: "we were able
# to spawn 5k slimes no frame loss lets try 10,000". MOST is how many the
# swarm can hold - the Testing Ground's biggest horde - and RUN_MOST how many
# an Endless run ever brings (endlessrun.gd stage_crowd(), crowd_for()), as
# before: runs, parties and phones are as they were.
const MOST := 10000
const RUN_MOST := 5000
const STEPS_PER_SECOND := 20.0
const STEP := 1.0 / STEPS_PER_SECOND
# HALF AS MANY ON A PHONE (0.155.1). The owner's phone, 1,000 slimes round
# him: the crowd 7.1 ms of a 33 ms frame. endlessrun.gd sets step_seconds to
# this on a phone (on_phone()): the step's work halves, and the walk between
# steps is still drawn every frame (blend), so they move as smoothly - only
# turning toward you a tenth of a second at a time, not a twentieth. Every
# per-step number is scaled by step_seconds, and STEER is the same turn a
# second (_st_steer). A computer keeps STEPS_PER_SECOND.
const PHONE_STEPS_PER_SECOND := 10.0
# The step's length in seconds: STEP, or a phone's.
var step_seconds: float = STEP
# THE STEP IN PARTS (0.148.0). At 5,000, with four players spread over the
# arena so that nearly every slime is near one, a step - the whole crowd's
# move - was 21 ms in one frame in the container (zz/party4bench.gd), the
# worst frame of every game. Now the frame that starts a step counts the crowd
# (_begin_step()) and moves a part of it, the next frames move the rest
# (_move_some()), up to CHUNKS_MOST parts - as many as fit in one STEP at this
# frame rate, so a phone at 30 a second still moves it all in one frame and
# the crowd never slows. The picture is written once every part has moved,
# and the walk between steps is drawn from that write (_since_write), so it
# looks as before, a frame or two later.
# Five since 0.150.0: a computer drawing 100 a second moves a fifth a frame
# (60 a second is still three, 30 one).
#
# EVEN PARTS (0.174.3). The owner, swinging at a 5,000 horde: "getting
# stutters with warriors projectile"; his readout's spikes were 26 to 30 ms
# frames, 16 to 19 ms of them the crowd. A frame that fell behind finished
# the step at once - what was left of it, the picture's write and the next
# step's start and first part, all in one frame - and every attack's frames
# made it fall behind. Now what is left is shared again every frame over the
# frames before the next step is due (frames_before_due()), so it is done a
# frame early and written there; due and not done, one more part, and the
# step runs late (on time again from the next, which starts one frame on -
# never in the frame that wrote). The crowd is a step behind for that
# moment instead. At 30 a second a frame is still a whole step.
const CHUNKS_MOST := 5
# How far the frames' usual length moves toward each frame's (_frame_avg).
const FRAME_EASE := 0.1
# The grid the crowd is counted on, in px.
# TWO-THIRDS THE SIZE SINCE 0.148.0 (DRAW_SCALE): the owner, "it would be
# more realistic if we made the slimes a bit smaller", and of two-thirds, "it
# will look absolutely insane seeing them all on the screen". Every spacing
# below shrank with the picture (16 was 24, ROOM 10 was 15, and so on), so the
# crowd is as many slimes deep, packed into less floor.
const CELL := 16.0
# How hard a thick cell pushes, in px a second for each swarmling more than
# its neighbour has.
const PUSH := 14.0
# HOW QUICKLY ONE TURNS: each step it moves this much of the way from how it
# was going to how it wants to go. The crowd's counts jump from step to step,
# and a swarmling that obeyed them at once shook on the spot (the owner: "the
# enemies are kind of wobbly"); carried, the jumps even out into a walk.
const STEER := 0.25
# Its own sideways wander, a fraction of its stride, and how slowly it sways.
const WANDER := 0.12
const WANDER_RATE := 0.0011
# Which way it faces changes only once the other way leads by this much, so
# one going diagonally does not flip between rows every step.
const FACE_LEAD := 1.35
# ROOM OF ITS OWN (0.93.3): in a cell with others, each is eased away from
# the middle of them, this many px a second for each other one there. The
# neighbour cells' counts move a crowd; this keeps slimes in one cell from
# standing on each other - the owner's video showed them stacked in columns,
# a hop drawn through the one above it.
const SPREAD := 22.0
# How many slimes a cell holds before those in it stop pressing on toward
# the player (16 px is about two slimes' room).
const CROWD_ROOM := 2
# AND EACH ITS OWN ROOM, NEAR THE PLAYER (0.93.3): within ROOM_REACH of the
# player - the crowd on screen - every slime keeps ROOM px from every other,
# eased apart up to ROOM_PUSH px a second when two stand on one spot. Found
# through a hash of ROOM-sized cells built each step for those near alone:
# all three thousand, pair by pair, would cost a frame's work in GDScript.
const ROOM := 10.0
const ROOM_PUSH := 80.0
const ROOM_REACH := 260.0
# How close one comes to the player before it stops: it is touching them.
const TOUCH := 10.0
# How near the arena's edge a slime may stand.
const EDGE := 4.0
# NOT BEHIND THE WALLS (0.96.0). The owner: "slimes are going behind walls".
# A slime's picture is wider than its feet - 17 px to the left of them, 15 to
# the right - and the side walls and the corridor's are y-sorted props drawn
# over the crowd, so one held EDGE from a side wall had half its body under
# the wall. Held SIDE_EDGE from the side walls and HELD_OUT_SIDES further out
# of the corridor, every body stays clear of them; the crowd still touches a
# player against them (floor_point()).
const SIDE_EDGE := 12.0
const HELD_OUT_SIDES := 11.0
# And the back wall: a picture reaches PICTURE_TOP above the feet (a hop all
# of it), so the slimes within that of the wall's foot are drawn by a second
# MultiMesh sorted just in front of the wall (draw_in_front_of()) - over the
# wall they stand before, as y-sorting would draw them.
const PICTURE_TOP := 28.0
# A PLAYER AGAINST THE BACK WALL IS STILL ON THE FLOOR (0.94.2). The owner:
# "enemies stop moving on top side of map in minigame". A player's origin is
# 13 px over its feet, so against the back wall it stands at y 22 - over the
# swarm's floor, which starts at 34, clear of the wall - and a crowd with
# nobody on its floor chased nobody: it stood still and touched nobody. Now a
# player within FLOOR_SLACK of the floor is on it (on_floor()), and the crowd
# goes for, and touches, the nearest point of the floor to them
# (floor_point()).
const FLOOR_SLACK := 16.0
const TOUCH_SECONDS := 0.5
# A CROWD ROUND YOU IS DEADLY (0.96.0). The owner: "make sure more then 3
# slimes are attacking the player when surrounded stopping in a crowd should
# be deadly". Only the front rank bit - those within TOUCH, 4 or 5 round a
# still player, at most 5 counted. Now every one within BITE bites: both
# ranks, about 15 to 18 round a still player in a crowd of 300 (zz/crowdcount
# measured 15, 17 and 18 at speeds 60, 110 and 175), at most TOUCH_MOST. One
# who keeps moving leaves most of the crowd behind them.
const BITE := 17.0
const TOUCH_MOST := 16
# THE LAND'S EFFECT RIDES THE TOUCH (0.93.3, the owner: "we need to really
# feel each elements effect"): a touch that hurts you also puts `touch_effect`
# on you (statuseffects.gd), at most once every EFFECT_GAP seconds - a crowd
# touches you twice a second, and the ice stages would hold you frozen.
const EFFECT_GAP := 1.5
# How long it takes to die (the death row's five frames), and to flash.
const DYING_SECONDS := 0.45
const FLASH_SECONDS := 0.12
# The stand-ins that take the hits, and how far from the player they reach.
const PROXIES := 96
# How far past this game's view a slime is still drawn (its picture stands up
# to PICTURE_TOP over its feet, and it may step a stride between writes).
const CULL_MARGIN := 64.0
# FAR ONES MOVE IN TURNS (0.133.0): past FAR_REACH from every player a slime
# moves one step in FAR_EVERY, that many strides at once - off every screen,
# at the same pace, for a share of the work. Only with a camera (the game);
# the suite's bare swarm steps every one, as before.
const FAR_REACH := 420.0
const FAR_EVERY := 3
const PROXY_REACH := 420.0
# AND WHERE ITS ATTACKS LAND (0.94.1): a second pool for the nodes in
# FOCUS_GROUP, each reaching its swarm_reach() (FOCUS_REACH without one) plus
# FOCUS_MARGIN - a flying axe covers 16 px between two steps.
const FOCUS_GROUP := &"swarm_focus"
# 160 since 0.96.0: a warrior's waves and orbs are in it too.
const FOCUS_PROXIES := 160
const FOCUS_REACH := 44.0
const FOCUS_MARGIN := 24.0
# Two-thirds the Field's small slimes (0.148.0): at the game's 3x zoom an art
# pixel is two screen pixels, still whole.
const DRAW_SCALE := 2.0 / 3.0
# UNDER EVERYTHING STANDING: the player, the monsters and the walls draw over
# the crowd (z 0), the floor under it (-10). One MultiMesh cannot be y-sorted
# among them, and a horde over the player hides the one thing to watch.
const DRAW_Z := -1
# Where a new one may appear: never this near the player.
const SPAWN_CLEAR := 260.0
# The stand-ins near the player are chosen nearest first, in this many bands
# of PROXY_REACH (_place_proxies()).
const BANDS := 6
# A mark in _seen, _taken or _share_seen is a sort's, a step's or a search's
# number; past this they start again from 1, the arrays cleared once.
const MARK_WRAP := 1 << 30
# SLIMES MERGE (0.177.0). The owner, of the Endless: "slimes merge ... leave
# a crowd alone and it merges into bigger slimes", "x amount of x6 increases
# to the next one", "a total of 5000 that merge into 1 then the merge will
# stop", and "it only get smaller as players are attacking" (pictured first:
# slime_merge_mockup.mp4, slime_ladder_mockup.mp4,
# slimes_5000_boss_mockup.mp4). With `merging` on, two rested slimes in one
# CELL become one: the bigger keeps its place, `held` is how many slimes
# are inside, and its health is all of theirs. Its size comes from that
# (MERGE_TIERS, MERGE_SIZES - whole sizes, so the pixels stay sharp), and
# every merged slime (`_bigs`, since 0.179.0 - it was three sizes up) takes
# in the rested slimes touching it and pulls the others in (THE MAGNET,
# below). A merged slime is ONE on the map (`alive` counts bodies), so the
# crowd fills again behind it: what costs a frame is bodies, and merging
# keeps them down while the slimes inside climb past RUN_MOST.
#   - A newborn rests MERGE_FIRST before it can merge, and every merge rests
#     MERGE_REST, so a crowd builds up over seconds, not at once. A merged
#     slime takes in what touches it whether it rests or not; only what it
#     takes must have rested (or be wet - THE TIDE).
#   - Nothing holds more than MERGE_MOST: the boss.
#   - A hit on one is worth its size (hurt()): a blow that kills a small
#     slime knocks a 12x's worth of twelve off it (the owner chose "hit x
#     size"). Its health is counted in slimes (`unit`, one slime's full
#     health), so as it falls it sheds what it has lost (_shed()) - each
#     counted slain - and shrinks through the sizes, throwing up to
#     SHED_POPS small dying slimes beside it.
#   - It bites harder (BIG_TOUCH) and from further (its size).
#   - IN A PARTY TOO (0.190.0, SLIMES MERGE IN A PARTY below): the leader's
#     copy decides every merge and the others make the same ones. Before,
#     a party's swarm never merged. The Crowned's horde and the Testing
#     Ground leave it off.
const MERGE_TIERS := [1, 3, 9, 27, 81, 243, 729, 2187, 5000]
const MERGE_SIZES := [1, 2, 3, 4, 6, 8, 12, 16, 20]
const MERGE_MOST := 5000
const MERGE_FIRST := 1.0
const MERGE_REST := 0.5
# Merges found in one step at the most (pairs in a cell), and taken in by one
# big slime in one step at the most (as many as its size).
const MERGE_A_STEP := 64
# MARBLED SLIMES (0.184.0). The owner, of the colours mock-up: marbled, "it
# also declutters slimes". A merged slime keeps how many of each land are
# inside it (`_mix`, LANDS a slime; `mixed` says whether it holds more than
# one): merging adds the counts, shedding takes from each by its share
# (_shed()). It is drawn in swirls of each land's colour, each the size of
# its share (swarm.gdshader), the MIX_SHOWN (4) lands it holds most of. Only
# the look: it bites as the stage's land, as before. What the shader is told
# is _mix_b and _mix_w (encode_mix()), each a whole number a half float
# holds exactly - the web build's renderer keeps a MultiMesh's colour and
# custom data as halves.
const LANDS := [Element.Type.DARK, Element.Type.LIGHT, Element.Type.ICE, Element.Type.WIND,
	Element.Type.EARTH, Element.Type.FIRE, Element.Type.WATER]
const MIX_SHOWN := 4
# Shares are told in sixteenths.
const MIX_PARTS := 16
# SLIMES MEET (0.183.0). The owner: "slimes need to merge faster", "i find
# that alot of them hop around and are unable to merge". Measured
# (zz/gatherbench.gd, stage 8, alone): 865 of the 1,100 on the map were
# newborns still resting MERGE_FIRST (6 s then); with that cut, about 450
# rested ones hopped in, each about 28 px from the nearest - past the CELL
# that pairs them. So two rested slimes in one MEET_CELL square merge too,
# the second into the first.
const MEET_CELL := 32.0
# A big slime's bite: one more touch for each BIG_TOUCH of a size over 1
# (a 12x bites as 6.5 slimes would).
const BIG_TOUCH := 0.5
# How far a size's picture reaches from its middle, px a size (a small slime
# is about 10 px wide at DRAW_SCALE).
const BIG_REACH := 5.0
# Small dying slimes thrown up beside a big one as it sheds, at most a blow.
const SHED_POPS := 3
# A big one over this game's player is drawn see-through, this much of it:
# the player stands behind a 12x's picture (12 x 28 px tall) whenever it is
# south of them. Over them means within its body - BODY_HALF either side,
# BODY_TOP up and BODY_FOOT down, px a size - not its whole 48 px cell.
const SEE_THROUGH := 0.45
const BODY_HALF := 10.0
const BODY_TOP := 22.0
const BODY_FOOT := 2.0
# THE MAGNET (0.179.0). The owner: "slimes to converge no matter what size it
# only grows when it hits the number slimes should have a slight magnet pull
# that pulls other slimes into it the biggest slimes have the biggest pull".
# Every merged slime (two or more inside) pulls the slimes round it that hold
# fewer, within PULL_REACH_BASE + PULL_REACH a size, by PULL_BASE + PULL_GROW
# a size of a stride (PULL_MOST at most): a slight nudge from a small one,
# nearly a whole step from a 20x. And every merged slime takes in the rested
# slimes touching its body, whatever their size (not only 27 and up). Found on
# a coarse map (_build_pull(): PULL_CELL squares, each holding the biggest
# magnet that reaches it), built once a step; each slime reads its own square.
const PULL_CELL := 48.0
const PULL_REACH_BASE := 24.0
const PULL_REACH := 12.0
const PULL_BASE := 0.25
const PULL_GROW := 0.045
const PULL_MOST := 1.0
# THE TIDE PUSHES THE SLIMES (0.179.0). The owner: "water is not pushing
# enemies". The Water boss's tide (waterarena.gd, TIDE_GROUP): while it comes
# in, every slime it reaches is carried to its front, packed within TIDE_PACK
# inland of it - never left inside the wall of water; while it stands, one in
# it wades at WADE of its step; one born in it floats up to its front
# (_float_up()). A wet slime (alone, merging) may merge at once - so a tide
# leaves bigger slimes behind, as in the owner's tide mock-up.
const TIDE_GROUP := &"water_arena"
const TIDE_PACK := 14.0
const WADE := 0.55
# THE LAVA PUSHES THE SLIMES (0.183.0). The owner: "we might want to push
# enemies with the lava also". The Fire boss's lava (firearena.gd, LAVA_GROUP)
# rises from the room's edges to leave only its middle dry (dry()): a slime it
# reaches is carried to the dry ground's edge, packed within LAVA_PACK of it -
# never left in the lava, rising or risen - and one born in it comes up there
# too. Not where the Earth boss's box holds it back (its in_lava()), and, as
# with the tide, elites and bosses walk on.
const LAVA_GROUP := &"fire_arena"
const LAVA_PACK := 12.0
# THE BIG ONES ARE HEAVY (0.183.0). The owner: "large slimes were wondering
# around". A big one was shoved by the little ones round it as hard as they
# shove each other - a cell's crowd and the room near the player, several
# strides a step in a crush - so it drifted where they pushed it. Each of
# those shoves is now divided by its size: a 20x is moved a twentieth as much.

# Floor it may stand on, and rectangles it must stay out of (the corridor).
var arena: Rect2 = Rect2(0, 0, 1024, 768)
var keep_out: Array[Rect2] = []
# AGAINST THE DOOR FROM INSIDE (0.189.2; the owner: "lets fix the arena").
# The corridor's rect starts at its walls' top, in front of the run's door, so
# a player pushed up against the shut door from inside stood in it: off the
# crowd's floor, chased by nothing and bitten by nothing. A player short of
# this line (the door's foot, endlessrun.gd door_foot()) is on the floor;
# -INF, as the suite's swarms have it, and the corridor is all off it.
var door_line: float = -INF

# What the run sets as it goes (endlessrun.gd).
var element: int = Element.Type.LIGHT
var max_hp: float = 30.0
var speed: float = 60.0
var touch_damage: int = 6
# The land's effect on a touch, set at each stage (endlessrun.gd
# touch_effect_for()); &"" for none.
var touch_effect: StringName = &""

var px := PackedFloat32Array()
var py := PackedFloat32Array()
var bx := PackedFloat32Array()      # where it stood a step ago
var by := PackedFloat32Array()
var vx := PackedFloat32Array()      # how it is going, px a step
var vy := PackedFloat32Array()
var hp := PackedFloat32Array()
var timer := PackedFloat32Array()   # dying: seconds into it
var flash := PackedFloat32Array()
var phase := PackedFloat32Array()
var facing := PackedByteArray()
var state := PackedByteArray()      # 0 nobody, 1 alive, 2 dying
var hue := PackedFloat32Array()     # each one keeps the colour it was born
var gen := PackedInt32Array()       # the batch it was born in (0.93.3)
var elem := PackedByteArray()       # and its land, for a game walking in

# ONE SWARM FOR A PARTY: where the party's other players stand - each slime
# goes for the nearest of them and this game's player. Set each frame by
# endlessparty.gd; empty alone.
var others := PackedVector2Array()

var alive: int = 0
# How many were written to be drawn at the last write (only those on screen).
var drawn: int = 0
# Steps taken, for whose turn a far one's is (FAR ONES MOVE IN TURNS).
var _step_n: int = 0
var slain: int = 0
# Of `slain`, the ones this game's own blows finished.
var my_slain: int = 0
# The batch the next spawn() is (alone; a party's leader numbers its own).
var batch: int = 0
var _high: int = 0                  # one past the highest cell ever used
var _free: PackedInt32Array = PackedInt32Array()
var _step_left: float = 0.0
var _touch_left: float = 0.0
var _touching: int = 0
# The step under way (THE STEP IN PARTS): the next slot to move (-1: none),
# where it ends, how many a part, and what every part of it shares.
var _chunk_at: int = -1
var _chunk_end: int = 0
var _chunk_size: int = 0
# The frames' usual length, eased toward each one's (EVEN PARTS).
var _frame_avg: float = 0.0
var _st_target: Vector2 = Vector2.ZERO
var _st_chasing: bool = false
var _st_in_turns: bool = false
var _st_sway: float = 0.0
var _st_touching: int = 0
# STEER for this step's length: the same share of a turn a second, however
# long the step (1 - (1 - STEER) ^ (step_seconds / STEP)).
var _st_steer: float = STEER
var _kx0: float = INF
var _kx1: float = -INF
var _ky0: float = INF
var _ky1: float = -INF
# Seconds since the picture was last written: the walk between steps.
var _since_write: float = 0.0
var _effect_left: float = 0.0
var _grid := PackedInt32Array()
# Where the swarmlings in each cell stand, added up (for the middle of them).
var _sum_x := PackedFloat32Array()
var _sum_y := PackedFloat32Array()
# THE ORDER THEY ARE DRAWN IN, back to front (0.93.3): every swarmling not
# gone, by where its feet stand, so one nearer the bottom of the screen is
# drawn over the one behind it, as y-sorting draws everything standing. A
# MultiMesh draws its instances in buffer order; drawn by slot, a slime
# hopping up was drawn under or over its neighbours by chance - "the slimes
# are glitching when they jump". Kept from step to step and put right by an
# insertion sort, which is quick on an order that has barely changed.
var _order := PackedInt32Array()
# The room each near slime is being given this step (_rx, _ry, unit-ish), who
# was near (to clear them next step), and the hash they were found through.
var _rx := PackedFloat32Array()
var _ry := PackedFloat32Array()
var _near := PackedInt32Array()
var _room_head := PackedInt32Array()
var _room_next := PackedInt32Array()
# ROOM IN PARTS TOO (0.150.0). The owner's readout at stage 15: scripts 18.7
# ms on a few frames, and every lag test left them. _make_room() was the
# step's opening pass: with the crowd pressed round a still player 3,263 of
# 3,672 slimes are near (two-thirds the size since 0.148.0, so more of them
# fit in ROOM_REACH), and in the container it was 11.5 ms a step, 19 at worst
# - in one frame, whatever the parts. Now each near slime's room is worked
# out just before its own move (_move_some() calls _make_room(to)), from
# where the near ones stood when the step began (_snap_x, _snap_y): the same
# numbers as all at once, spread over the step's parts.
var _snap_x := PackedFloat32Array()
var _snap_y := PackedFloat32Array()
var _room_hx: float = 0.0
var _room_hy: float = 0.0
var _room_side: int = 1
# How far down the near list (_near, in slot order) the room is worked out.
var _room_done: int = 0
var _gw: int = 1
var _gh: int = 1
# The free slimes by CELL square, for the stand-ins round attacks
# (_focus_find()): the first in each square, and the next after each.
var _focus_head := PackedInt32Array()
var _focus_next := PackedInt32Array()
# NOTHING A STEP NEEDS IS MADE IN THE STEP (0.117.0). A step of 3,000 was
# 8.3 ms in the container, twenty times a second, and part of it was making
# arrays and dictionaries to throw away. These are made once (_init()) and
# written over: each slime's CELL this step (the count's, read again by the
# move), how many of _near are this step's, the corridor's rects grown by
# HELD_OUT_SIDES, the sort's marks and keys, the stand-ins' marks, the bands'
# lists, the attacks out on the floor (x, y, reach) and what _focus_find()
# found. The suite holds the step to the one before, to the bit, and to
# making nothing (_test_the_swarm_steps_the_same_for_less()).
var _cell := PackedInt32Array()
var _near_n: int = 0
var _kept_rects: Array[Rect2] = []
var _seen := PackedInt32Array()
var _seen_mark: int = 0
var _sort_keys := PackedVector2Array()
var _sort_seq := PackedInt32Array()
var _taken := PackedInt32Array()
var _taken_mark: int = 0
var _band_head := PackedInt32Array()
var _band_tail := PackedInt32Array()
var _band_next := PackedInt32Array()
var _foci := PackedFloat32Array()
var _share := PackedFloat64Array()
var _share_seen := PackedInt32Array()
var _share_mark: int = 0
var _share_list := PackedInt32Array()
var _mesh: MultiMeshInstance2D = null
var _material: ShaderMaterial = null
var _buffer := PackedFloat32Array()
# IN FRONT OF THE BACK WALL (draw_in_front_of()): slimes whose feet are above
# front_line are drawn by _front, which y-sorts at _front_y.
var front_line: float = -INF
var _front_y: float = 0.0
var _front: MultiMeshInstance2D = null
var _front_buffer := PackedFloat32Array()
# SENT WITHOUT WAITING (0.173.2, meshring.gd): each write goes to the next
# MultiMesh round, never the one on screen, holding only the slimes drawn. It
# sent all MOST slots twenty times a second into the MultiMesh being drawn -
# in the owner's browser, the horde's slow frames.
var _mesh_ring: MeshRing = null
var _front_ring: MeshRing = null
var _proxies: Array = []
# The swarmlings the stand-ins stand on (_place_proxies()): the first PROXIES
# the player's, the rest the attacks'.
var _held := PackedInt32Array()
# The swarmling each stand-in was last put on, -1 parked (_move_proxies()):
# the swarm's own note, so a tick need not touch a parked stand-in. A blow
# that kills its slime parks it (swarmproxy.gd take_damage()); the note is
# put right on the next tick, and a stand-in is never put on a slime here
# without asking it (its `slot`).
var _shown := PackedInt32Array()
# A stand-in on the slime it stood on is moved only when its slime is drawn
# more than this far from it (px; 0 is every tick). PHONE_STAND_SLACK on a
# phone (endlessrun.gd), so a crowd standing round the player is left still.
var stand_slack: float = 0.0
# STAND-INS A FEW AT A TIME (0.176.0): 0 makes all PROXIES + FOCUS_PROXIES as
# the swarm enters the tree; more, that many then, and that many more each
# physics tick until all are made. The Crowned's Trap: 256 stand-ins made in
# one frame were most of its worst frame (21.9 ms in the container) - its
# horde comes in at 60 a second, so a few a tick are always enough.
var proxies_a_tick: int = 0
const PHONE_STAND_SLACK := 3.0
var _rng := RandomNumberGenerator.new()
# SLIMES MERGE (0.177.0): on for a run alone, and (0.190.0) for a party
# whose every game merges as one (endlessrun.gd).
var merging: bool = false
# SLIMES MERGE IN A PARTY (0.190.0; the owner, of the marbled slimes in party
# runs: "lets get it all done improve and upgrade as needed"). Each game in a
# party moves its own copy of the crowd, so a merge cannot be each copy's
# own: it is the LEADER's. Its copy finds them (`merge_decides`) and logs
# each (take_merge_log()) for the party to send ("mg", endlessparty.gd);
# every other copy makes the same merge, the leader's keeper keeping
# (apply_merges()). A hit on its way for a slime already merged away goes on
# to the one that took it in (`_went_into`, for FORWARD_SECONDS). A hit and
# a merge can still cross on the wire - a blow that kills a small slime on
# one copy just before the merge reaches it - so now and then the leader
# says what each merged slime holds (big_truths(), "bg") and the others take
# it (apply_truths()); unless this game's own player struck it within
# TRUTH_HOLD, when an older word would make it grow back for a moment.
const FORWARD_SECONDS := 3.0
const TRUTH_HOLD := 0.6
# Struck by nobody yet: long before any clock (a new copy's starts at 0).
const NEVER_STRUCK := 1.0e9
# A blow as the party passes it: the presence server's MAX_HIT.
const HIT_MOST := 100000
# A big slime's word on the wire: slot, batch, held, health, one's health,
# land, how many lands - then a land (LANDS' place) and its count for each.
const TRUTH_HEAD := 7
var shared_merges: bool = false
var merge_decides: bool = true
var _merge_log := PackedInt32Array()
var _went_into: Dictionary = {}     # batch x MOST + slot -> [keeper, its batch, until]
var _told: Dictionary = {}          # (leader) slot -> [batch, held, health] last said
var _hit_at := PackedFloat32Array() # when this game's own player last struck it
var held := PackedInt32Array()      # slimes inside; 1 for a plain one
var unit := PackedFloat32Array()    # one slime's full health, inside it
var rest := PackedFloat32Array()    # it may merge again from this clock
var size_x := PackedFloat32Array()  # its size, times a slime (MERGE_SIZES); 1 plain
var mixed := PackedByteArray()      # MARBLED: 1 when it holds more than one land
var _mix := PackedInt32Array()      # how many of each of LANDS inside, LANDS.size() a slime
var _mix_b := PackedFloat32Array()  # what the shader is told: COLOR.b, 0 unmixed
var _mix_w := PackedFloat32Array()  # and CUSTOM.w in place of the hue
var _clock: float = 0.0
var _m_stamp := PackedInt32Array()  # a cell's step number, when it has an owner
var _m_owner := PackedInt32Array()  # the first rested slime in the cell this step
var _meet_stamp := PackedInt32Array()  # the same in MEET_CELL squares
var _meet_owner := PackedInt32Array()
var _mw: int = 1
var _mh: int = 1
var _pairs := PackedInt32Array()
var _bigs := PackedInt32Array()
# Ever a big one in this node's life: from then on every write sends sizes.
var _had_big: bool = false
# THE MAGNET: the coarse map, its size, and this step's merged slimes.
var _pull_owner := PackedInt32Array()
var _pull_held := PackedInt32Array()
var _pull_stamp := PackedInt32Array()
var _pw: int = 1
var _ph: int = 1
# THE TIDE: each water this step - where it is, its side, and whether it is
# coming in (carrying) or standing.
var _tide_rects: Array[Rect2] = []
var _tide_sides := PackedInt32Array()
var _tide_coming := PackedByteArray()
# THE LAVA this step: each fire arena's room and what it leaves dry, and the
# arena (for its in_lava(), asked only of a slime in it).
var _lava_rooms: Array[Rect2] = []
var _lava_dry: Array[Rect2] = []
var _lava_arenas: Array[Node] = []
# The party's other players this step, those on the arena's floor (`others`).
var _others_now := PackedVector2Array()


func _init() -> void:
	name = "swarm"
	# One by one: a packed array in a list is a copy, so resizing it there
	# would resize nothing here.
	px.resize(MOST)
	py.resize(MOST)
	bx.resize(MOST)
	by.resize(MOST)
	vx.resize(MOST)
	vy.resize(MOST)
	_rx.resize(MOST)
	_ry.resize(MOST)
	_room_next.resize(MOST)
	_snap_x.resize(MOST)
	_snap_y.resize(MOST)
	hp.resize(MOST)
	timer.resize(MOST)
	flash.resize(MOST)
	phase.resize(MOST)
	hue.resize(MOST)
	gen.resize(MOST)
	elem.resize(MOST)
	facing.resize(MOST)
	state.resize(MOST)
	_cell.resize(MOST)
	_near.resize(MOST)
	_seen.resize(MOST)
	_taken.resize(MOST)
	_band_head.resize(BANDS)
	_band_tail.resize(BANDS)
	_band_next.resize(MOST)
	_focus_next.resize(MOST)
	_share.resize(MOST)
	_share_seen.resize(MOST)
	_share_list.resize(MOST)
	held.resize(MOST)
	unit.resize(MOST)
	rest.resize(MOST)
	size_x.resize(MOST)
	mixed.resize(MOST)
	_mix.resize(MOST * LANDS.size())
	_mix_b.resize(MOST)
	_mix_w.resize(MOST)
	_hit_at.resize(MOST)
	_hit_at.fill(-NEVER_STRUCK)
	_buffer = still_parts(MOST)


func _ready() -> void:
	_rng.randomize()
	_build_mesh()
	if front_line > -INF:
		_build_front()
	_add_proxies(PROXIES + FOCUS_PROXIES if proxies_a_tick <= 0 else proxies_a_tick)
	set_arena(arena)
	# The GM panel's "Slimes" lag test (lagtests.gd, 0.150.0).
	add_to_group(LagTests.GROUP)
	show_tests()


func show_tests() -> void:
	"""Drawn or not as the GM panel's lag tests say: only drawing - the
	slimes still move, bite and die."""
	if _mesh != null:
		_mesh.visible = not LagTests.hide_slimes
	if _front != null:
		_front.visible = not LagTests.hide_slimes


func _build_mesh() -> void:
	_mesh = _make_mesh("drawn")
	_mesh.z_index = DRAW_Z
	add_child(_mesh)
	_mesh_ring = MeshRing.new()
	_mesh_ring.wear(_mesh, 16)
	_mesh_ring.warm_sizes()


func draw_in_front_of(wall_foot: float) -> void:
	"""A wall along the arena's top with its foot at `wall_foot`: the slimes
	whose pictures reach over it are drawn in front of it (PICTURE_TOP)."""
	front_line = wall_foot + PICTURE_TOP
	_front_y = wall_foot + 1.0
	if _mesh != null and _front == null:
		_build_front()


func _build_front() -> void:
	# SORTED WITH THE WORLD: this node y-sorts its children with the y-sorted
	# world it is in, so _front, placed a pixel past the wall's foot, is drawn
	# after the wall and before anybody standing south of it. _mesh is z -1,
	# under all of it, as ever.
	y_sort_enabled = true
	_front_buffer = still_parts(MOST)
	_front = _make_mesh("drawnfront")
	_front.position = Vector2(0.0, _front_y)
	add_child(_front)
	_front_ring = MeshRing.new()
	_front_ring.wear(_front, 16)
	_front_ring.warm_sizes()
	_front.visible = not LagTests.hide_slimes
	set_arena(arena)


func _make_mesh(mesh_name: String) -> MultiMeshInstance2D:
	# A quad the size of one cell of the sheet, its feet at the origin - the
	# Field's slime draws its cell 18 px above its feet.
	var half: float = 24.0 * DRAW_SCALE
	var top: float = -42.0 * DRAW_SCALE
	var bottom: float = 6.0 * DRAW_SCALE
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = PackedVector2Array([Vector2(-half, top), Vector2(half, top),
		Vector2(half, bottom), Vector2(-half, bottom)])
	arrays[Mesh.ARRAY_TEX_UV] = PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)])
	arrays[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2, 0, 2, 3])
	var quad := ArrayMesh.new()
	quad.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_2D
	multi.use_colors = true
	multi.use_custom_data = true
	multi.mesh = quad
	# None yet: the ring sizes each to the slimes drawn (meshring.gd).
	multi.instance_count = 0
	multi.visible_instance_count = 0
	if _material == null:
		_material = ShaderMaterial.new()
		_material.shader = SHADER
		_material.set_shader_parameter("land_hues", land_hues())
	var made := MultiMeshInstance2D.new()
	made.name = mesh_name
	made.multimesh = multi
	made.texture = SHEET
	made.material = _material
	made.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	# NOT PHYSICS-INTERPOLATED (0.93.5). The owner, with a video: "they are
	# litterally zipping accross the field", "when they jump their graphics
	# split accross the screen". The project interpolates physics, and Godot
	# then draws a MultiMesh's instance k between where instance k was in the
	# last buffer and where it is in this one - by INDEX. Since 0.93.3 each
	# write is sorted by the feet (_sort_order()), so instance k is a
	# different slime from one write to the next, and every slain or new one
	# shifts all behind it: each step about two in three drawn slimes slid
	# from another slime's spot, half of them over 200 px, for a physics tick
	# (zz/swarmzip, 400 slimes in a fight). The walk between steps is the
	# shader's own (`blend`, from bx/by), so there is nothing for the engine
	# to blend: off on the node and on the MultiMesh, as bulletfield.gd's
	# orbs (12 Oct).
	made.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	RenderingServer.multimesh_set_physics_interpolated(multi.get_rid(), false)
	return made


func set_arena(rect: Rect2) -> void:
	arena = rect
	# DRAWN WHEREVER THE ARENA IS ON SCREEN. A MultiMesh filled through its
	# buffer keeps the bounds it had, so up close the crowd was culled away
	# while the wide view still drew it; its bounds are the arena's, always.
	if _mesh_ring != null:
		_mesh_ring.set_bounds(AABB(Vector3(rect.position.x - 64.0, rect.position.y - 64.0, -1.0),
			Vector3(rect.size.x + 128.0, rect.size.y + 128.0, 2.0)))
	if _front_ring != null:
		_front_ring.set_bounds(AABB(Vector3(rect.position.x - 64.0, rect.position.y - 64.0 - _front_y, -1.0),
			Vector3(rect.size.x + 128.0, front_line - rect.position.y + 128.0, 2.0)))
	_gw = maxi(1, int(ceil(rect.size.x / CELL)))
	_gh = maxi(1, int(ceil(rect.size.y / CELL)))
	_grid.resize(_gw * _gh)
	_sum_x.resize(_gw * _gh)
	_sum_y.resize(_gw * _gh)
	_m_stamp.resize(_gw * _gh)
	_m_stamp.fill(0)
	_m_owner.resize(_gw * _gh)
	_mw = maxi(1, int(ceil(rect.size.x / MEET_CELL)))
	_mh = maxi(1, int(ceil(rect.size.y / MEET_CELL)))
	_meet_stamp.resize(_mw * _mh)
	_meet_stamp.fill(0)
	_meet_owner.resize(_mw * _mh)
	_pw = maxi(1, int(ceil(rect.size.x / PULL_CELL)))
	_ph = maxi(1, int(ceil(rect.size.y / PULL_CELL)))
	_pull_owner.resize(_pw * _ph)
	_pull_held.resize(_pw * _ph)
	_pull_stamp.resize(_pw * _ph)
	_pull_stamp.fill(0)


func clear() -> void:
	"""Every swarmling gone at once - the run is over."""
	for i in _high:
		state[i] = 0
	alive = 0
	_high = 0
	_free = PackedInt32Array()
	_merge_log = PackedInt32Array()
	_went_into.clear()
	_told.clear()
	_order = PackedInt32Array()
	_write_buffer()
	_park_proxies()


# =============================================================================
# BORN AND DYING
# =============================================================================

func spawn(count: int, avoid: Vector2) -> int:
	"""Up to `count` new swarmlings on the arena's edges, none within
	SPAWN_CLEAR of `avoid` (the player). Returns how many came. Alone: a
	party's leader uses take_slots() and spawn_batch(), which every copy can
	repeat."""
	var made: int = 0
	batch += 1
	for n in count:
		if alive >= MOST:
			break
		var spot: Vector2 = _edge_spot(avoid)
		if spot == Vector2.INF:
			break
		var slots: PackedInt32Array = take_slots(1)
		if slots.is_empty():
			break
		_place(slots[0], spot, _rng.randf(), batch, max_hp, element)
		made += 1
	return made


func take_slots(count: int) -> PackedInt32Array:
	"""(The run's leader.) Up to `count` empty slots, taken: the freed first,
	then new ones. A slot not used after all goes back by give_back()."""
	var out := PackedInt32Array()
	while out.size() < count and alive + out.size() < MOST:
		if not _free.is_empty():
			var i: int = _free[_free.size() - 1]
			_free.resize(_free.size() - 1)
			if state[i] != 0 or out.has(i):
				continue
			out.append(i)
		elif _high < MOST:
			out.append(_high)
			_high += 1
		else:
			break
	return out


func give_back(slots: PackedInt32Array) -> void:
	for i in slots:
		if i >= 0 and i < _high and state[i] == 0:
			_free.append(i)


func rebuild_free() -> void:
	"""Every empty slot below the highest used, free: a game that has only
	followed another's slots knows none of its own (it leads now)."""
	_free = PackedInt32Array()
	for i in _high:
		if state[i] == 0:
			_free.append(i)


func spawn_batch(number: int, seed_value: int, slots: PackedInt32Array, avoid: PackedVector2Array,
		health: float, land: int) -> PackedInt32Array:
	"""ONE SWARM FOR A PARTY: slimes into exactly these slots, each at a spot
	drawn from `seed_value` alone, clear of every point in `avoid` - so every
	game given the same batch makes the same slimes. A slot whose spot could
	not be found stays empty, on every copy alike. Returns the slots used."""
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var used := PackedInt32Array()
	for i in slots:
		if i < 0 or i >= MOST:
			continue
		var spot: Vector2 = _edge_spot_from(rng, avoid)
		var sway: float = rng.randf()
		if spot == Vector2.INF:
			continue
		if i >= _high:
			for k in range(_high, i):
				_free.append(k)
			_high = i + 1
		_place(i, spot, sway, number, health, land)
		used.append(i)
	batch = maxi(batch, number)
	return used


func _place(i: int, spot: Vector2, sway: float, number: int, health: float, land: int) -> void:
	if state[i] == 1:
		alive -= 1
	px[i] = spot.x
	py[i] = spot.y
	bx[i] = spot.x
	by[i] = spot.y
	vx[i] = 0.0
	vy[i] = 0.0
	_order.append(i)
	hp[i] = health
	timer[i] = 0.0
	flash[i] = 0.0
	phase[i] = sway
	facing[i] = 2
	state[i] = 1
	hue[i] = Element.hue_for(land)
	gen[i] = number
	elem[i] = land
	held[i] = 1
	unit[i] = health
	rest[i] = _clock + MERGE_FIRST
	size_x[i] = 1.0
	mixed[i] = 0
	_mix_b[i] = 0.0
	_hit_at[i] = -NEVER_STRUCK
	if not _tide_rects.is_empty():
		_float_up(i)
	if not _lava_rooms.is_empty():
		var out: Vector2 = out_of_lava(Vector2(px[i], py[i]), phase[i])
		px[i] = out.x
		py[i] = out.y
		bx[i] = out.x
		by[i] = out.y
	alive += 1


func _edge_spot(avoid: Vector2) -> Vector2:
	return _edge_spot_from(_rng, PackedVector2Array([avoid]))


func _edge_spot_from(rng: RandomNumberGenerator, avoid: PackedVector2Array) -> Vector2:
	var inner: Rect2 = arena.grow(-12.0)
	for attempt in 8:
		var side: int = rng.randi_range(0, 3)
		var spot: Vector2
		match side:
			0: spot = Vector2(rng.randf_range(inner.position.x, inner.end.x), inner.position.y)
			1: spot = Vector2(rng.randf_range(inner.position.x, inner.end.x), inner.end.y)
			2: spot = Vector2(inner.position.x, rng.randf_range(inner.position.y, inner.end.y))
			_: spot = Vector2(inner.end.x, rng.randf_range(inner.position.y, inner.end.y))
		if _kept_out(spot):
			continue
		var is_clear: bool = true
		for point in avoid:
			if spot.distance_to(point) < SPAWN_CLEAR:
				is_clear = false
				break
		if is_clear:
			return spot
	return Vector2.INF


func _kept_out(spot: Vector2) -> bool:
	for rect in keep_out:
		if rect.has_point(spot):
			return true
	return false


func hurt(i: int, amount: float) -> void:
	"""A blow on swarmling `i` (through a stand-in), landed by this game: told
	(struck) so a party's other copies take it too. Whole points, at least
	one, so every copy subtracts the same."""
	if i < 0 or i >= _high or state[i] != 1:
		return
	var dealt: int = maxi(1, roundi(amount))
	# Worth its size on a merged one (SLIMES MERGE); 1 on any other, and on
	# every slime once merging is off - a party's copies all take a blow as
	# it was dealt, so a big one left from before somebody joined dies on
	# every copy at once.
	# WHAT IS TOLD IS WHAT WAS TAKEN (0.190.0): the blow times its worth, so
	# every copy of a party's swarm takes the same whole blow (hurt_remote()).
	var inside: int = held[i]
	var worth: int = int(size_x[i]) if merging else 1
	var total: int = dealt * maxi(1, worth)
	if shared_merges:
		total = mini(total, HIT_MOST)
	var died: bool = _take(i, float(total))
	_hit_at[i] = _clock
	if died:
		my_slain += inside
	elif held[i] < inside:
		my_slain += inside - held[i]
	struck.emit(i, gen[i], total, died)


func hurt_remote(i: int, number: int, amount: int) -> bool:
	"""A blow another game in the party landed on the slime of batch `number`
	in slot `i`. Nothing if that slime is gone (dead, or the slot born again
	since) - unless it was merged away just now, when it goes on to the one
	that took it in (SLIMES MERGE IN A PARTY). Returns whether it died of it."""
	if amount < 1:
		return false
	var at: int = alive_as(i, number)
	if at < 0:
		return false
	return _take(at, float(amount))


func alive_as(i: int, number: int) -> int:
	"""The slot the slime of batch `number` first born in slot `i` lives in
	now: `i`, the one it was merged into (and so on, a few deep), or -1."""
	for hop in 4:
		if i >= 0 and i < _high and state[i] == 1 and gen[i] == number:
			return i
		var went: Variant = _went_into.get(number * MOST + i)
		if not (went is Array) or float(went[2]) < _clock:
			return -1
		i = int(went[0])
		number = int(went[1])
	return -1


func take_merge_log(most: int) -> PackedInt32Array:
	"""(A party's leader.) The merges made since the last ask, four numbers
	each - keeper, its batch, taken, its batch - at most `most` numbers; the
	rest wait for the next."""
	var count: int = mini(_merge_log.size(), most - most % 4)
	var out: PackedInt32Array = _merge_log.slice(0, count)
	_merge_log = _merge_log.slice(count)
	_forget_old_ways()
	return out


func apply_merges(numbers: PackedInt32Array) -> int:
	"""(Not leading.) The leader's merges, made here: the same keeper takes
	the same slime in. One already gone here goes quietly (it was merged on
	the leader's copy), and a hit still on its way finds the keeper.
	Returns how many merged."""
	var made: int = 0
	for k in range(0, numbers.size() - 3, 4):
		var a: int = numbers[k]
		var ga: int = numbers[k + 1]
		var b: int = numbers[k + 2]
		var gb: int = numbers[k + 3]
		var a_here: bool = a >= 0 and a < _high and state[a] == 1 and gen[a] == ga
		var b_here: bool = b >= 0 and b < _high and state[b] == 1 and gen[b] == gb
		if a_here and b_here:
			if merge_slimes(a, b, true):
				made += 1
			continue
		if b_here:
			_gone_quietly(b)
		_went_into[gb * MOST + b] = [a, ga, _clock + FORWARD_SECONDS]
	_forget_old_ways()
	return made


func _gone_quietly(i: int) -> void:
	"""A slime that is no longer one of the crowd, not slain: taken into
	another on the leader's copy."""
	state[i] = 0
	mixed[i] = 0
	_mix_b[i] = 0.0
	_free.append(i)
	alive -= 1


func _forget_old_ways() -> void:
	if _went_into.size() < 2048:
		return
	for key in _went_into.keys():
		if float((_went_into[key] as Array)[2]) < _clock:
			_went_into.erase(key)


func big_truths(most: int) -> PackedInt32Array:
	"""(A party's leader.) What its merged slimes hold that it has not yet
	said, TRUTH_HEAD numbers and two a land each - held 0 for one gone, and
	a big one shrunk to one said once more - at most `most` numbers; the
	rest wait for the next. forget_truths() has it say them all again."""
	var out := PackedInt32Array()
	var now_big := {}
	# The merged ones of the last step (_bigs): one merged since is said with
	# the next.
	for i in _bigs:
		if state[i] != 1 or held[i] < 2 or now_big.has(i):
			continue
		now_big[i] = true
		var health: int = maxi(1, ceili(hp[i]))
		var said: Variant = _told.get(i)
		if said is Array and int(said[0]) == gen[i] and int(said[1]) == held[i] and int(said[2]) == health:
			continue
		var record: PackedInt32Array = _truth_of(i, health)
		if out.size() + record.size() > most:
			return out
		out.append_array(record)
		_told[i] = [gen[i], held[i], health]
	for i in _told.keys():
		if now_big.has(i):
			continue
		var said: Array = _told[i]
		var record: PackedInt32Array
		if i < _high and state[i] == 1 and gen[i] == int(said[0]):
			record = _truth_of(i, maxi(1, ceili(hp[i])))
		else:
			record = PackedInt32Array([i, int(said[0]), 0, 0, 0, 0, 0])
		if out.size() + record.size() > most:
			return out
		out.append_array(record)
		_told.erase(i)
	return out


func _truth_of(i: int, health: int) -> PackedInt32Array:
	var record := PackedInt32Array([i, gen[i], held[i], health, maxi(1, roundi(unit[i])), maxi(0, elem[i]), 0])
	if mixed[i] == 1:
		var base: int = i * LANDS.size()
		var lands: int = 0
		for k in LANDS.size():
			if _mix[base + k] > 0:
				record.append(k)
				record.append(_mix[base + k])
				lands += 1
		record[6] = lands
	return record


func forget_truths() -> void:
	"""(A party's leader.) Say every merged slime again with the next
	big_truths() - a game walked in, or it is time to."""
	_told.clear()


func apply_truths(numbers: PackedInt32Array) -> int:
	"""(Not leading.) The leader's word on its merged slimes: each one this
	copy holds as the same slime takes what the leader's holds - its count,
	health and lands - or dies, held 0. Not one this game's player struck
	within TRUTH_HOLD, if the word would make it bigger or healthier: that
	blow is on its way to the leader and the next word will have it. A slime
	this copy no longer has is not brought back. Returns how many it took."""
	var taken: int = 0
	var k: int = 0
	while k + TRUTH_HEAD <= numbers.size():
		var lands: int = numbers[k + 6]
		var end: int = k + TRUTH_HEAD + 2 * lands
		if lands < 0 or lands > LANDS.size() or end > numbers.size():
			break
		var i: int = numbers[k]
		var count: int = numbers[k + 2]
		var health: float = float(numbers[k + 3])
		if i >= 0 and i < _high and state[i] == 1 and gen[i] == numbers[k + 1]:
			var struck_now: bool = _clock - _hit_at[i] < TRUTH_HOLD
			if count <= 0:
				_take(i, hp[i] + 1.0)
				taken += 1
			elif not (struck_now and (count > held[i] or health > hp[i])):
				held[i] = count
				hp[i] = health
				unit[i] = float(maxi(1, numbers[k + 4]))
				size_x[i] = size_for(count)
				if size_x[i] > 1.0:
					_had_big = true
				_set_mix(i, numbers[k + 5], numbers.slice(k + TRUTH_HEAD, end))
				taken += 1
		k = end
	return taken


func _set_mix(i: int, land: int, pairs: PackedInt32Array) -> void:
	"""MARBLED: slime `i`'s lands as the leader's copy has them - two or
	more, marbled; one, plain in it; none, plain in `land`."""
	var n: int = LANDS.size()
	var base: int = i * n
	for k in n:
		_mix[base + k] = 0
	var lands: int = 0
	var last: int = -1
	for p in range(0, pairs.size() - 1, 2):
		var k: int = pairs[p]
		if k >= 0 and k < n and pairs[p + 1] > 0:
			_mix[base + k] = pairs[p + 1]
			lands += 1
			last = k
	if lands >= 2:
		mixed[i] = 1
		_encode(i)
		return
	mixed[i] = 0
	_mix_b[i] = 0.0
	elem[i] = LANDS[last] if lands == 1 else land
	hue[i] = Element.hue_for(elem[i])


func _take(i: int, amount: float) -> bool:
	hp[i] -= amount
	flash[i] = FLASH_SECONDS
	if hp[i] > 0.0:
		if held[i] > 1:
			_shed(i)
		return false
	state[i] = 2
	timer[i] = 0.0
	alive -= 1
	slain += held[i]
	killed.emit(Vector2(px[i], py[i]))
	return true


func _shed(i: int) -> void:
	"""A merged slime that has lost health keeps as many slimes as it has
	health for (one `unit` each, a part of one counting whole): the rest are
	slain, it shrinks to its new size, and up to SHED_POPS small dying
	slimes are thrown up beside it (SLIMES MERGE)."""
	var left: int = clampi(ceili(hp[i] / maxf(unit[i], 0.001)), 1, held[i])
	var lost: int = held[i] - left
	if lost <= 0:
		return
	var pops_of: PackedInt32Array = _mix_out(i, left) if mixed[i] == 1 else PackedInt32Array()
	held[i] = left
	slain += lost
	size_x[i] = size_for(left)
	var reach: float = BIG_REACH * size_x[i] + 6.0
	for n in mini(lost, SHED_POPS):
		var slots: PackedInt32Array = take_slots(1)
		if slots.is_empty():
			break
		var j: int = slots[0]
		var way: float = _rng.randf() * TAU
		var spot := Vector2(px[i] + cos(way) * reach, py[i] + sin(way) * reach * 0.6)
		# A marbled one's pops are the lands it lost, most lost first.
		var pop_land: int = elem[i] if pops_of.is_empty() else pops_of[n % pops_of.size()]
		_place(j, spot.clamp(arena.position, arena.end), _rng.randf(), gen[i], unit[i], pop_land)
		if pops_of.is_empty():
			hue[j] = hue[i]
		state[j] = 2
		timer[j] = 0.0
		alive -= 1


static func size_for(inside: int) -> float:
	"""The size a slime of `inside` slimes is drawn at (MERGE_TIERS)."""
	var size: int = 1
	for k in MERGE_TIERS.size():
		if inside >= int(MERGE_TIERS[k]):
			size = int(MERGE_SIZES[k])
	return float(size)


# Each slime a game walking in is sent: slot, batch, health, x, y, land.
const RECORD := 6


func export_alive() -> PackedInt32Array:
	"""Every living slime as whole numbers, RECORD to a slime, for a game that
	walked into the arena mid-run."""
	var out := PackedInt32Array()
	for i in _high:
		if state[i] == 1:
			out.append_array(PackedInt32Array([i, gen[i], maxi(1, ceili(hp[i])),
				roundi(px[i]), roundi(py[i]), elem[i]]))
	return out


func import_alive(records: PackedInt32Array) -> int:
	"""(A game that walked in.) The swarm as the leader's game has it: every
	slime it is sent, in its slot, and nothing else. Returns how many."""
	clear()
	var n: int = 0
	for k in range(0, records.size() - RECORD + 1, RECORD):
		var i: int = records[k]
		if i < 0 or i >= MOST:
			continue
		if i >= _high:
			_high = i + 1
		_place(i, Vector2(records[k + 3], records[k + 4]), fposmod(float(i) * 0.618034, 1.0),
			records[k + 1], float(records[k + 2]), records[k + 5])
		batch = maxi(batch, records[k + 1])
		n += 1
	rebuild_free()
	return n


func is_alive(i: int) -> bool:
	return i >= 0 and i < _high and state[i] == 1


# =============================================================================
# EACH FRAME
# =============================================================================

func _process(delta: float) -> void:
	# WHO SPENT IT (perfoverlay.gd, 0.151.1): timed for the readout.
	var spent_from: int = Time.get_ticks_usec()
	_timed_process(delta)
	PerfOverlay.spend(&"crowd", Time.get_ticks_usec() - spent_from)


func _timed_process(delta: float) -> void:
	var player: Node2D = get_tree().get_first_node_in_group(&"player") as Node2D
	var at: Vector2 = player.global_position if player != null else arena.get_center()
	var chasing: bool = player != null and player.get("is_dying") != true and on_floor(at)
	var target: Vector2 = floor_point(at)
	_others_now.clear()
	for point in others:
		if on_floor(point):
			_others_now.append(floor_point(point))
	_step_left -= delta
	_since_write += delta
	var wrote: bool = false
	# The parts are planned on the frames' usual length, not this one's: a
	# slow frame's catch-up is then shared over the frames left, not crammed
	# into the next because this one was long.
	_frame_avg = delta if _frame_avg <= 0.0 else lerpf(_frame_avg, delta, FRAME_EASE)
	var frame: float = maxf(_frame_avg, 0.001)
	if _chunk_at >= 0:
		var left: int = _chunk_end - _chunk_at
		if _step_left > 0.0:
			# A step under way goes on: what is left, shared over the frames
			# before the next is due - planned again every frame (EVEN PARTS).
			_move_some(ceili(float(left) / float(frames_before_due(frame))))
		else:
			# Due and not done: one more part, and this step runs late.
			_move_some(mini(left, maxi(_chunk_size, 1)))
		if _chunk_at >= _chunk_end:
			_end_step()
			wrote = true
	# Never the frame that wrote: one step's end and the next's start apart.
	if _chunk_at < 0 and _step_left <= 0.0 and not wrote:
		# On time, the clock is kept; more than a frame late, it starts again
		# from now - the crowd a step behind for that moment, not a long frame.
		_step_left = maxf(_step_left + step_seconds, step_seconds - maxf(delta, 0.001))
		_begin_step(target, chasing)
		_chunk_size = ceili(float(_chunk_end) / float(frames_before_due(frame)))
		_move_some(_chunk_size)
		if _chunk_at >= _chunk_end:
			_end_step()
			wrote = true
	if _step_left < -step_seconds:
		_step_left = 0.0
	if wrote:
		_write_buffer()
		_place_proxies()
		_since_write = 0.0
	_material.set_shader_parameter("blend", clampf(_since_write / step_seconds, 0.0, 1.0))
	# THE TOUCH, counted at each step and dealt on its own clock.
	_touch_left -= delta
	_effect_left = maxf(0.0, _effect_left - delta)
	if _touch_left <= 0.0:
		_touch_left = TOUCH_SECONDS
		if chasing and _touching > 0 and player.has_method("take_damage"):
			var hit: int = touch_damage * mini(_touching, TOUCH_MOST)
			player.call("take_damage", hit, element)
			touch_effect_on(player, hit)


func frames_before_due(frame: float) -> int:
	"""How many frames of `frame` seconds (the usual, _frame_avg), this one
	counted, are left before the next step is due - the parts what is left of
	a step is shared over (EVEN PARTS), CHUNKS_MOST at the most, 1 at the
	least."""
	return clampi(ceili(_step_left / frame - 0.01), 1, CHUNKS_MOST)


func on_floor(at: Vector2) -> bool:
	"""Whether a player standing at `at` is on the crowd's floor: within
	FLOOR_SLACK of the arena, and not in the corridor - or in it, short of
	the door (door_line)."""
	return arena.grow(FLOOR_SLACK).has_point(at) and (at.y < door_line or not _kept_out(at))


func floor_point(at: Vector2) -> Vector2:
	"""The nearest point to `at` that a slime may stand on: what the crowd
	goes for, and touches. A player against the door from inside (door_line)
	stands in the corridor's rect: the point is in front of it, where a
	slime may stand."""
	var point := Vector2(clampf(at.x, arena.position.x + SIDE_EDGE, arena.end.x - SIDE_EDGE),
		clampf(at.y, arena.position.y + EDGE, arena.end.y - EDGE))
	if point.y < door_line:
		for rect in keep_out:
			if rect.has_point(point):
				point.y = minf(point.y, rect.position.y - EDGE)
	return point


func touch_effect_on(player: Node, hit: int) -> bool:
	"""The land's effect, on a touch that hurt (see EFFECT_GAP). True when it
	went on."""
	if touch_effect == &"" or _effect_left > 0.0 or player == null or not is_instance_valid(player):
		return false
	_effect_left = EFFECT_GAP
	return StatusEffects.apply_to(player, touch_effect, hit)


func _physics_process(_delta: float) -> void:
	if _proxies.size() < PROXIES + FOCUS_PROXIES:
		_add_proxies(proxies_a_tick)
	_move_proxies()


func _add_proxies(count: int) -> void:
	"""`count` more stand-ins, up to PROXIES + FOCUS_PROXIES - the player's
	pool first, then the attacks'."""
	var made: int = mini(maxi(count, 0), PROXIES + FOCUS_PROXIES - _proxies.size())
	for _k in made:
		var proxy: Node2D = SwarmProxy.new()
		proxy.set("swarm", self)
		add_child(proxy)
		_proxies.append(proxy)
		_shown.append(-1)


func _sway_msec() -> int:
	"""The clock the crowd's sway follows (WANDER_RATE), read once a step
	(0.117.0). It was read once a slime, so the last of a step swayed by a
	clock a few ms on from the first's - well under 0.01 px. A seam too: the
	suite stops it to hold the step to the one it replaced
	(_test_the_swarm_steps_the_same_for_less())."""
	return Time.get_ticks_msec()


func _step(target: Vector2, chasing: bool) -> void:
	"""One step of the whole crowd: count the grid, then move each one toward
	the player and off where it is thick - all of it at once (the suite, the
	benches; the game's _process() moves it in parts)."""
	_begin_step(target, chasing)
	_move_some(_high)
	_end_step()


func _begin_step(target: Vector2, chasing: bool) -> void:
	"""A step's start: the grid and the near ones counted, once, for every
	part of the move that follows (_move_some())."""
	_step_n += 1
	_clock += step_seconds
	_st_steer = 1.0 - pow(1.0 - STEER, step_seconds / STEP)
	_st_in_turns = is_inside_tree() and get_viewport().get_camera_2d() != null
	_st_target = target
	_st_chasing = chasing
	_st_sway = float(_sway_msec()) * WANDER_RATE
	_st_touching = 0
	_chunk_at = 0
	_chunk_end = _high
	_grid.fill(0)
	_sum_x.fill(0.0)
	_sum_y.fill(0.0)
	var ox: float = arena.position.x
	var oy: float = arena.position.y
	var gw: int = _gw
	var gh: int = _gh
	var gw1: int = gw - 1
	var gh1: int = gh - 1
	var mw: int = _mw
	var mw1: int = _mw - 1
	var mh1: int = _mh - 1
	var tx: float = target.x
	var ty: float = target.y
	# The near ones' hash: ROOM-sized cells over the square round the player.
	for k in _near_n:
		var was: int = _near[k]
		_rx[was] = 0.0
		_ry[was] = 0.0
	var near_n: int = 0
	var side: int = int(ceil(2.0 * ROOM_REACH / ROOM)) + 1
	var side1: int = side - 1
	_room_head.resize(side * side)
	_room_head.fill(-1)
	var hx: float = tx - ROOM_REACH
	var hy: float = ty - ROOM_REACH
	var reach2: float = ROOM_REACH * ROOM_REACH
	var merge_on: bool = merging
	# A party's follower finds none: the leader's are told (apply_merges()).
	var finding: bool = merge_decides
	var now: float = _clock
	var stamp: int = _step_n
	_pairs.clear()
	_bigs.clear()
	for i in _high:
		if state[i] == 1:
			var x: float = px[i]
			var y: float = py[i]
			# Its cell, kept for the move below (where it still stands there).
			var c: int = clampi(int((y - oy) / CELL), 0, gh1) * gw + clampi(int((x - ox) / CELL), 0, gw1)
			_cell[i] = c
			_grid[c] += 1
			_sum_x[c] += x
			_sum_y[c] += y
			# SLIMES MERGE: the first rested slime in a cell owns it this step;
			# the next rested one there merges with it.
			if merge_on:
				if finding and rest[i] <= now:
					if _m_stamp[c] != stamp:
						_m_stamp[c] = stamp
						_m_owner[c] = i
						# SLIMES MEET: alone in its cell, it looks a square wider.
						var m: int = clampi(int((y - oy) / MEET_CELL), 0, mh1) * mw + clampi(int((x - ox) / MEET_CELL), 0, mw1)
						if _meet_stamp[m] != stamp:
							_meet_stamp[m] = stamp
							_meet_owner[m] = i
						elif _pairs.size() < MERGE_A_STEP * 2:
							_pairs.append(_meet_owner[m])
							_pairs.append(i)
					elif _pairs.size() < MERGE_A_STEP * 2:
						_pairs.append(_m_owner[c])
						_pairs.append(i)
				# THE MAGNET: every merged slime takes in and pulls.
				if held[i] >= 2:
					_bigs.append(i)
			var nx0: float = x - tx
			var ny0: float = y - ty
			if nx0 * nx0 + ny0 * ny0 <= reach2:
				var room_at: int = clampi(int((y - hy) / ROOM), 0, side1) * side + clampi(int((x - hx) / ROOM), 0, side1)
				_room_next[i] = _room_head[room_at]
				_room_head[room_at] = i
				_near[near_n] = i
				_snap_x[i] = x
				_snap_y[i] = y
				near_n += 1
	_near_n = near_n
	# Worked out a part at a time, as each one moves (ROOM IN PARTS TOO).
	_room_hx = hx
	_room_hy = hy
	_room_side = side
	_room_done = 0
	# The corridor's rects, grown by HELD_OUT_SIDES once a step and not once a
	# slime, and a box round them all a pixel wider (has_point() rounds the
	# point to 32 bits): one outside the box is in none of them.
	var kept_n: int = keep_out.size()
	if _kept_rects.size() != kept_n:
		_kept_rects.resize(kept_n)
	_kx0 = INF
	_kx1 = -INF
	_ky0 = INF
	_ky1 = -INF
	for k in kept_n:
		var grown: Rect2 = keep_out[k].grow_individual(HELD_OUT_SIDES, 0.0, HELD_OUT_SIDES, 0.0)
		_kept_rects[k] = grown
		_kx0 = minf(_kx0, grown.position.x - 1.0)
		_kx1 = maxf(_kx1, grown.end.x + 1.0)
		_ky0 = minf(_ky0, grown.position.y - 1.0)
		_ky1 = maxf(_ky1, grown.end.y + 1.0)
	if merge_on:
		if merge_decides:
			_merge_found(stamp)
		_build_pull(stamp)
	_find_tides()
	_find_lava()


func _merge_found(stamp: int) -> void:
	"""The merges _begin_step() found: each pair in a cell, then each big
	slime taking in the rested owners of the cells round it, as many as its
	size (SLIMES MERGE)."""
	for k in range(0, _pairs.size(), 2):
		merge_slimes(_pairs[k], _pairs[k + 1])
	var gw: int = _gw
	var gh: int = _gh
	var ox: float = arena.position.x
	var oy: float = arena.position.y
	for b in _bigs:
		if state[b] != 1:
			continue
		var reach: float = BIG_REACH * size_x[b] + 4.0
		var cells: int = int(ceil(reach / CELL))
		var cx: int = clampi(int((px[b] - ox) / CELL), 0, gw - 1)
		var cy: int = clampi(int((py[b] - oy) / CELL), 0, gh - 1)
		var took: int = 0
		var most: int = int(size_x[b])
		for row in range(maxi(0, cy - cells), mini(gh, cy + cells + 1)):
			for col in range(maxi(0, cx - cells), mini(gw, cx + cells + 1)):
				var c: int = row * gw + col
				if _m_stamp[c] != stamp or took >= most:
					continue
				var j: int = _m_owner[c]
				if j == b or state[j] != 1:
					continue
				var dx: float = px[j] - px[b]
				var dy: float = py[j] - py[b]
				if dx * dx + dy * dy <= reach * reach and merge_slimes(b, j):
					took += 1


func _build_pull(stamp: int) -> void:
	"""THE MAGNET's coarse map for this step: each PULL_CELL square holds the
	merged slime with the most inside whose pull reaches it."""
	var ox: float = arena.position.x
	var oy: float = arena.position.y
	var pw: int = _pw
	var ph: int = _ph
	for b in _bigs:
		if state[b] != 1:
			continue
		var reach: float = PULL_REACH_BASE + PULL_REACH * size_x[b]
		var x0: int = clampi(int((px[b] - reach - ox) / PULL_CELL), 0, pw - 1)
		var x1: int = clampi(int((px[b] + reach - ox) / PULL_CELL), 0, pw - 1)
		var y0: int = clampi(int((py[b] - reach - oy) / PULL_CELL), 0, ph - 1)
		var y1: int = clampi(int((py[b] + reach - oy) / PULL_CELL), 0, ph - 1)
		var inside: int = held[b]
		for row in range(y0, y1 + 1):
			for col in range(x0, x1 + 1):
				var c: int = row * pw + col
				if _pull_stamp[c] != stamp or inside > _pull_held[c]:
					_pull_stamp[c] = stamp
					_pull_owner[c] = b
					_pull_held[c] = inside


func _find_tides() -> void:
	"""THE TIDE: every Water boss's water in this step, as waterarena.gd has
	it on this screen."""
	_tide_rects.clear()
	_tide_sides.clear()
	_tide_coming.clear()
	if not is_inside_tree():
		return
	for water in get_tree().get_nodes_in_group(TIDE_GROUP):
		if not water.has_method("flood"):
			continue
		var r: Rect2 = water.call("flood")
		if not r.has_area():
			continue
		_tide_rects.append(r)
		_tide_sides.append(int(water.get("side")))
		_tide_coming.append(1 if bool(water.call("coming_in")) else 0)


func _find_lava() -> void:
	"""THE LAVA: every Fire boss's risen lava in this step, as firearena.gd
	has it on this screen."""
	_lava_rooms.clear()
	_lava_dry.clear()
	_lava_arenas.clear()
	if not is_inside_tree():
		return
	for fire in get_tree().get_nodes_in_group(LAVA_GROUP):
		if float(fire.get("lava")) <= 0.0 or not fire.has_method("dry"):
			continue
		var room: Rect2 = fire.get("_room")
		if not room.has_area():
			continue
		_lava_rooms.append(room)
		_lava_dry.append(fire.call("dry"))
		_lava_arenas.append(fire)


static func lava_shore(at: Vector2, dry: Rect2, pack: float) -> Vector2:
	"""The nearest point of the dry ground `dry`, `pack` px in from its edge
	(at most half of it), for a point in the lava."""
	var inset: Vector2 = Vector2(minf(pack, dry.size.x * 0.5), minf(pack, dry.size.y * 0.5))
	return Vector2(clampf(at.x, dry.position.x + inset.x, dry.end.x - inset.x),
		clampf(at.y, dry.position.y + inset.y, dry.end.y - inset.y))


func out_of_lava(at: Vector2, packed: float = 0.0) -> Vector2:
	"""Where a slime at `at` stands once the lava has had it: on the dry
	ground's edge, 1 + `packed` x LAVA_PACK px in, if it was in the lava;
	where it was if not."""
	for k in _lava_rooms.size():
		var room: Rect2 = _lava_rooms[k]
		var dry: Rect2 = _lava_dry[k]
		if not room.has_point(at) or dry.has_point(at):
			continue
		var fire: Node = _lava_arenas[k]
		if is_instance_valid(fire) and fire.has_method("in_lava") and not bool(fire.call("in_lava", at)):
			continue
		return lava_shore(at, dry, 1.0 + packed * LAVA_PACK)
	return at


static func tide_front(r: Rect2, from_side: int, pack: float) -> Vector2:
	"""Just past the front of water `r` come from `from_side` (0 left, 1 right,
	2 top, 3 bottom): `pack` px inland of it, as a point on its axis - x for a
	side tide, y for a top or bottom one (the other is left as NAN)."""
	match from_side:
		0:
			return Vector2(r.end.x + pack, NAN)
		1:
			return Vector2(r.position.x - pack, NAN)
		2:
			return Vector2(NAN, r.end.y + pack)
	return Vector2(NAN, r.position.y - pack)


func _float_up(i: int) -> void:
	"""A slime born in the water comes up at its front."""
	for t in _tide_rects.size():
		var r: Rect2 = _tide_rects[t]
		if r.has_point(Vector2(px[i], py[i])):
			var front: Vector2 = tide_front(r, _tide_sides[t], 1.0 + phase[i] * TIDE_PACK)
			if is_nan(front.y):
				px[i] = clampf(front.x, arena.position.x + SIDE_EDGE, arena.end.x - SIDE_EDGE)
				bx[i] = px[i]
			else:
				py[i] = clampf(front.y, arena.position.y + EDGE, arena.end.y - EDGE)
				by[i] = py[i]
			return


func merge_slimes(a: int, b: int, as_told: bool = false) -> bool:
	"""Slimes `a` and `b` become one: the one with more inside keeps its
	place, colour and number, and takes the other's slimes and health. Both
	rest MERGE_REST. False when either is gone or the two would hold more
	than MERGE_MOST. `as_told` (a party's merge, apply_merges()): `a` keeps,
	as on the leader's copy, whatever this copy holds."""
	if a == b or a < 0 or b < 0 or a >= _high or b >= _high or state[a] != 1 or state[b] != 1:
		return false
	if held[a] + held[b] > MERGE_MOST and not as_told:
		return false
	if held[b] > held[a] and not as_told:
		var swap: int = a
		a = b
		b = swap
	if shared_merges:
		if merge_decides and not as_told:
			_merge_log.append_array(PackedInt32Array([a, gen[a], b, gen[b]]))
		_went_into[gen[b] * MOST + b] = [a, gen[a], _clock + FORWARD_SECONDS]
	var ca: int = held[a]
	var cb: int = held[b]
	var size_was: float = size_x[a]
	_mix_in(a, b)
	unit[a] = (unit[a] * float(ca) + unit[b] * float(cb)) / float(ca + cb)
	held[a] = ca + cb
	hp[a] += hp[b]
	size_x[a] = size_for(ca + cb)
	rest[a] = _clock + MERGE_REST
	if size_x[a] > size_was:
		flash[a] = FLASH_SECONDS
	if size_x[a] > 1.0:
		_had_big = true
	state[b] = 0
	_free.append(b)
	alive -= 1
	return true


static func land_index(land: int) -> int:
	"""Where `land` is in LANDS; -1 for an element that is no land."""
	return LANDS.find(land)


static func land_hues() -> PackedFloat32Array:
	"""Each of LANDS' hue, 0-1, for the shader's `land_hues`."""
	var out := PackedFloat32Array()
	for land in LANDS:
		out.append(Element.hue_for(land))
	return out


func mix_of(i: int) -> Dictionary:
	"""MARBLED: what slime `i` is made of, {land: how many}."""
	var out := {}
	if mixed[i] != 1:
		out[elem[i]] = held[i]
		return out
	var base: int = i * LANDS.size()
	for k in LANDS.size():
		if _mix[base + k] > 0:
			out[LANDS[k]] = _mix[base + k]
	return out


func _mix_in(a: int, b: int) -> void:
	"""MARBLED: `b`'s lands into `a`'s counts as they merge. Two of one land
	stay one land (nothing kept); an element that is no land is left as it
	was, `a`'s colour (as before 0.184.0)."""
	if mixed[a] != 1 and mixed[b] != 1 and elem[a] == elem[b]:
		return
	var ka: int = land_index(elem[a])
	var kb: int = land_index(elem[b])
	if (mixed[a] != 1 and ka < 0) or (mixed[b] != 1 and kb < 0):
		return
	var n: int = LANDS.size()
	var base: int = a * n
	if mixed[a] != 1:
		for k in n:
			_mix[base + k] = 0
		_mix[base + ka] = held[a]
		mixed[a] = 1
	if mixed[b] == 1:
		var from: int = b * n
		for k in n:
			_mix[base + k] += _mix[from + k]
	else:
		_mix[base + kb] += held[b]
	mixed[b] = 0
	_mix_b[b] = 0.0
	_encode(a)


func _mix_out(i: int, left: int) -> PackedInt32Array:
	"""MARBLED: slime `i` keeps `left` of what it holds, each land keeping
	its share (the largest parts left over made whole first). Returns the
	lands it lost, most lost first, for the pops. With one land left it is
	plain again, that land's colour."""
	var n: int = LANDS.size()
	var base: int = i * n
	var was: int = 0
	for k in n:
		was += _mix[base + k]
	if was <= 0:
		mixed[i] = 0
		_mix_b[i] = 0.0
		return PackedInt32Array()
	var kept := PackedInt32Array()
	kept.resize(n)
	var given: int = 0
	var parts: Array = []
	for k in n:
		var exact: float = float(_mix[base + k]) * float(left) / float(was)
		kept[k] = int(floor(exact))
		given += kept[k]
		parts.append([exact - floor(exact), k])
	parts.sort_custom(func(p: Array, q: Array) -> bool: return p[0] > q[0])
	var at: int = 0
	while given < left and at < parts.size():
		kept[parts[at][1]] += 1
		given += 1
		at += 1
	var lost: Array = []
	var lands_left: int = 0
	var last: int = 0
	for k in n:
		var gone: int = _mix[base + k] - kept[k]
		if gone > 0:
			lost.append([gone, k])
		_mix[base + k] = kept[k]
		if kept[k] > 0:
			lands_left += 1
			last = k
	lost.sort_custom(func(p: Array, q: Array) -> bool: return p[0] > q[0])
	var out := PackedInt32Array()
	for entry in lost:
		out.append(LANDS[entry[1]])
	if lands_left <= 1:
		mixed[i] = 0
		_mix_b[i] = 0.0
		elem[i] = LANDS[last]
		hue[i] = Element.hue_for(LANDS[last])
	else:
		_encode(i)
	return out


func _encode(i: int) -> void:
	var counts := PackedInt32Array()
	var base: int = i * LANDS.size()
	for k in LANDS.size():
		counts.append(_mix[base + k])
	var code: Vector2 = encode_mix(counts)
	_mix_b[i] = code.x
	_mix_w[i] = code.y


static func encode_mix(counts: PackedInt32Array) -> Vector2:
	"""MARBLED: how many of each of LANDS are inside, as the two numbers the
	shader is told. The MIX_SHOWN lands with the most (ties to the first),
	each a share of MIX_PARTS (at least one). x (COLOR.b): 1 + which lands
	(a bit each, LANDS' order) x 16 + the first cut; y (CUSTOM.w): -(1 +
	the second cut x 16 + the third). A cut is where the next land starts,
	in sixteenths, in LANDS' order. 0, 0 for one land or none. Every number
	is whole and under 2,049, which a half float holds exactly."""
	var top: Array = []
	for k in counts.size():
		if counts[k] > 0:
			top.append([counts[k], k])
	top.sort_custom(func(p: Array, q: Array) -> bool: return p[0] > q[0] or (p[0] == q[0] and p[1] < q[1]))
	if top.size() > MIX_SHOWN:
		top.resize(MIX_SHOWN)
	if top.size() < 2:
		return Vector2.ZERO
	var mask: int = 0
	var total: int = 0
	for entry in top:
		mask |= 1 << int(entry[1])
		total += int(entry[0])
	var cuts := PackedInt32Array()
	var sum: int = 0
	var shown: int = 0
	for k in counts.size():
		if mask & (1 << k) == 0:
			continue
		shown += 1
		if shown == top.size():
			break
		sum += counts[k]
		var cut: int = roundi(float(sum) * MIX_PARTS / float(total))
		var low: int = (cuts[cuts.size() - 1] if not cuts.is_empty() else 0) + 1
		var high: int = MIX_PARTS - (top.size() - shown)
		cuts.append(clampi(cut, low, high))
	while cuts.size() < 3:
		cuts.append(0)
	return Vector2(float(1 + mask * 16 + cuts[0]), -float(1 + cuts[1] * 16 + cuts[2]))


static func decode_mix(b: float, w: float) -> Array:
	"""What the shader reads from encode_mix()'s two numbers, for the suite:
	[[land, from sixteenth, to sixteenth], ...] in LANDS' order."""
	var out: Array = []
	if b < 0.5:
		return out
	var code: int = roundi(b) - 1
	var mask: int = code >> 4
	var rest_code: int = roundi(-w) - 1
	var cuts := [code & 15, rest_code >> 4, rest_code & 15]
	var from: int = 0
	var shown: int = 0
	var count: int = 0
	for k in LANDS.size():
		if mask & (1 << k) != 0:
			count += 1
	for k in LANDS.size():
		if mask & (1 << k) == 0:
			continue
		var to: int = MIX_PARTS if shown == count - 1 else int(cuts[shown])
		out.append([LANDS[k], from, to])
		from = to
		shown += 1
	return out


func _move_some(count: int) -> void:
	"""Move the next `count` slots of the step under way (_begin_step()) -
	THE STEP IN PARTS (0.148.0): the game moves a third of the crowd a frame,
	so 5,000 is never one frame's whole work."""
	if _chunk_at < 0:
		return
	var from: int = _chunk_at
	var to: int = mini(_chunk_end, from + maxi(count, 0))
	_chunk_at = to
	_make_room(to)
	var gw: int = _gw
	var gh1: int = _gh - 1
	var gw1: int = gw - 1
	var tx: float = _st_target.x
	var ty: float = _st_target.y
	var chasing: bool = _st_chasing
	var in_turns: bool = _st_in_turns
	var kx0: float = _kx0
	var kx1: float = _kx1
	var ky0: float = _ky0
	var ky1: float = _ky1
	var left: float = arena.position.x + SIDE_EDGE
	var right: float = arena.end.x - SIDE_EDGE
	var top: float = arena.position.y + EDGE
	var bottom: float = arena.end.y - EDGE
	var step: float = step_seconds
	var stride: float = speed * step
	var push: float = PUSH * step
	var spread: float = SPREAD * step
	var turn: float = _st_steer
	var touching: int = _st_touching
	var others_now: PackedVector2Array = _others_now
	var n_others: int = others_now.size()
	var sway: float = _st_sway
	var last_row: int = gh1 * gw
	var had_big: bool = _had_big
	var merge_on: bool = merging
	var now: float = _clock
	var stamp: int = _step_n
	var pulling: bool = merge_on and not _bigs.is_empty()
	var pw: int = _pw
	var pw1: int = _pw - 1
	var ph1: int = _ph - 1
	var aox: float = arena.position.x
	var aoy: float = arena.position.y
	var n_tides: int = _tide_rects.size()
	var n_lava: int = _lava_rooms.size()
	for i in range(from, to):
		var s: int = state[i]
		if s == 0:
			continue
		var glow: float = flash[i]
		if glow > 0.0:
			flash[i] = maxf(0.0, glow - step)
		if s == 2:
			timer[i] += step
			bx[i] = px[i]
			by[i] = py[i]
			if timer[i] >= DYING_SECONDS:
				state[i] = 0
				_free.append(i)
			continue
		var x: float = px[i]
		var y: float = py[i]
		bx[i] = x
		by[i] = y
		# THE NEAREST PLAYER: this game's, or one of the party's others.
		var dx: float = tx - x
		var dy: float = ty - y
		var best: float = dx * dx + dy * dy if chasing else INF
		var mine: bool = chasing
		if n_others > 0:
			for o in n_others:
				var other: Vector2 = others_now[o]
				var odx: float = other.x - x
				var ody: float = other.y - y
				var od2: float = odx * odx + ody * ody
				if od2 < best:
					best = od2
					dx = odx
					dy = ody
					mine = false
		var d: float = sqrt(best) if best < INF else 0.0
		# FAR ONES MOVE IN TURNS: still on the others' steps (bx, by are
		# where they stand), FAR_EVERY strides on their own.
		var turns: float = 1.0
		if in_turns and d > FAR_REACH:
			if (i + _step_n) % FAR_EVERY != 0:
				continue
			turns = float(FAR_EVERY)
		var mx: float = 0.0
		var my: float = 0.0
		var c: int = _cell[i]
		var here: int = _grid[c]
		var against: bool = false
		if best < INF:
			# A big one (SLIMES MERGE) reaches further, and bites as more.
			var big: float = size_x[i] - 1.0 if had_big else 0.0
			var further: float = big * BIG_REACH
			# Only this game's player is hurt here (each by their own copy):
			# by every slime within BITE of them, the second rank too.
			if mine and d <= BITE + further:
				touching += 1 + int(big * BIG_TOUCH)
			if d <= TOUCH + further:
				against = true
			elif d > 0.001:
				# A little sideways wander, its own and slow, so a crowd does
				# not march in ruled lines.
				var wobble: float = sin(phase[i] * 40.0 + sway) * WANDER
				var nx: float = dx / d
				var ny: float = dy / d
				# IN A CROWD IT WAITS: past CROWD_ROOM in its cell it presses
				# on less, and not at all from CROWD_ROOM + 2 - so a horde
				# stands in ranks round the player instead of all of it
				# squeezing onto the same few px.
				var press: float = clampf(float(CROWD_ROOM + 2 - here) / 2.0, 0.0, 1.0)
				mx = (nx - ny * wobble) * stride * press
				my = (ny + nx * wobble) * stride * press
		if here > 1:
			var gx2: int = c % gw
			var l: int = _grid[c - 1] if gx2 > 0 else here
			var r: int = _grid[c + 1] if gx2 < gw1 else here
			var u: int = _grid[c - gw] if c >= gw else here
			var dn: int = _grid[c + gw] if c < last_row else here
			# Against the player it is shoved half as hard: the ring round
			# them settles instead of churning.
			# THE BIG ONES ARE HEAVY: every crowd's shove divided by its size.
			var heavy: float = 1.0 / size_x[i] if had_big else 1.0
			var shove: float = push * (0.5 if against else 1.0) * heavy
			mx += float(l - r) * shove
			my += float(u - dn) * shove
			# Away from the middle of the others in its cell; one standing on
			# that very spot goes its own way, the same way every step.
			var many: float = float(here)
			var ax: float = x - _sum_x[c] / many
			var ay: float = y - _sum_y[c] / many
			var apart: float = sqrt(ax * ax + ay * ay)
			if apart < 0.05:
				ax = cos(phase[i] * TAU)
				ay = sin(phase[i] * TAU)
				apart = 1.0
			var others_in: float = float(here - 1) * heavy
			mx += ax / apart * spread * others_in
			my += ay / apart * spread * others_in
		# Its own room, if it is near (_make_room()) - a big one heavy too.
		var weight: float = 1.0 / size_x[i] if had_big else 1.0
		mx += _rx[i] * ROOM_PUSH * step * weight
		my += _ry[i] * ROOM_PUSH * step * weight
		# THE MAGNET: toward the merged slime with the most inside that
		# reaches its square, if it holds more than this one.
		if pulling:
			var pc: int = clampi(int((y - aoy) / PULL_CELL), 0, ph1) * pw + clampi(int((x - aox) / PULL_CELL), 0, pw1)
			if _pull_stamp[pc] == stamp:
				var o: int = _pull_owner[pc]
				if o != i and state[o] == 1 and held[o] > held[i]:
					var gx: float = px[o] - x
					var gy: float = py[o] - y
					var gd: float = sqrt(gx * gx + gy * gy)
					var g: float = size_x[o]
					if gd > 0.5 and gd <= PULL_REACH_BASE + PULL_REACH * g:
						var pull: float = stride * minf(PULL_MOST, PULL_BASE + PULL_GROW * g)
						mx += gx / gd * pull
						my += gy / gd * pull
		# Carried from the last step, never a full turn at once - but at the
		# player it stops: carried on at a late stage's stride (up to 8.75 px a
		# step, endlessrun.gd stage_speed()) it slid through them and back.
		var steer: float = 1.0 if against else turn
		mx = lerpf(vx[i], mx, steer)
		my = lerpf(vy[i], my, steer)
		vx[i] = mx
		vy[i] = my
		x = clampf(x + mx * turns, left, right)
		y = clampf(y + my * turns, top, bottom)
		# THE TIDE: carried to the front while it comes in; wading in it while
		# it stands; wet, so ready to merge.
		if n_tides > 0:
			for t in n_tides:
				var r: Rect2 = _tide_rects[t]
				if not r.has_point(Vector2(x, y)):
					continue
				# Rested at once: 0, not the clock - a float32 copy of the clock
				# can be a hair past it and miss the next step.
				if merge_on and rest[i] > now:
					rest[i] = 0.0
				if _tide_coming[t] == 1:
					var front: Vector2 = tide_front(r, _tide_sides[t], 1.0 + phase[i] * TIDE_PACK)
					if is_nan(front.y):
						x = clampf(front.x, left, right)
					else:
						y = clampf(front.y, top, bottom)
				else:
					x = bx[i] + (x - bx[i]) * WADE
					y = by[i] + (y - by[i]) * WADE
				break
		# THE LAVA: out to the dry ground's edge.
		if n_lava > 0:
			var shore: Vector2 = out_of_lava(Vector2(x, y), phase[i])
			x = clampf(shore.x, left, right)
			y = clampf(shore.y, top, bottom)
		if y >= ky0 and y <= ky1 and x >= kx0 and x <= kx1:
			for rect in _kept_rects:
				# Its walls' width further out at the sides (HELD_OUT_SIDES).
				if rect.has_point(Vector2(x, y)):
					# Out the nearest side.
					# Never out a side that leaves the floor: a corridor walled
					# into the arena's foot has only three.
					var to_left: float = x - rect.position.x if rect.position.x - 0.5 >= left else INF
					var to_right: float = rect.end.x - x if rect.end.x + 0.5 <= right else INF
					var to_top: float = y - rect.position.y if rect.position.y - 0.5 >= top else INF
					var to_bottom: float = rect.end.y - y if rect.end.y + 0.5 <= bottom else INF
					var least: float = minf(minf(to_left, to_right), minf(to_top, to_bottom))
					if least == to_top:
						y = rect.position.y - 0.5
					elif least == to_left:
						x = rect.position.x - 0.5
					elif least == to_right:
						x = rect.end.x + 0.5
					else:
						y = rect.end.y + 0.5
		var amx: float = absf(mx)
		var amy: float = absf(my)
		if amx > 0.2 or amy > 0.2:
			var sideways: bool = facing[i] <= 1
			if sideways and amy > amx * FACE_LEAD:
				sideways = false
			elif not sideways and amx > amy * FACE_LEAD:
				sideways = true
			if sideways:
				facing[i] = 0 if mx > 0.0 else 1
			else:
				facing[i] = 2 if my > 0.0 else 3
		px[i] = x
		py[i] = y
	_st_touching = touching


func _end_step() -> void:
	"""The step done: what it counted becomes the crowd's (the touch)."""
	_touching = _st_touching
	_chunk_at = -1


func _make_room(upto: int) -> void:
	"""For each near slime below slot `upto` not yet done, the way out of the
	others within ROOM of it, each weighed by how far inside ROOM it is (0 at
	the edge, 1 on the same spot) - two on one spot part along their own
	phases, the same way each step, so nothing shakes. Read from where they
	stood when the step began (ROOM IN PARTS TOO), so it is the same whichever
	part it is worked out in."""
	var room2: float = ROOM * ROOM
	var hx: float = _room_hx
	var hy: float = _room_hy
	var side: int = _room_side
	var side1: int = side - 1
	while _room_done < _near_n and _near[_room_done] < upto:
		var i: int = _near[_room_done]
		_room_done += 1
		var x: float = _snap_x[i]
		var y: float = _snap_y[i]
		var cx: int = clampi(int((x - hx) / ROOM), 0, side1)
		var cy: int = clampi(int((y - hy) / ROOM), 0, side1)
		var sx: float = 0.0
		var sy: float = 0.0
		var col0: int = maxi(0, cx - 1)
		var col1: int = mini(side, cx + 2)
		for row in range(maxi(0, cy - 1), mini(side, cy + 2)):
			var row_at: int = row * side
			for col in range(col0, col1):
				var j: int = _room_head[row_at + col]
				while j >= 0:
					if j != i:
						var dx: float = x - _snap_x[j]
						var dy: float = y - _snap_y[j]
						var d2: float = dx * dx + dy * dy
						if d2 < room2:
							var d: float = sqrt(d2)
							if d < 0.01:
								var way: float = (phase[i] - phase[j]) * TAU
								dx = cos(way)
								dy = sin(way)
								d = 1.0
							var inside: float = (ROOM - minf(d, ROOM)) / ROOM
							sx += dx / d * inside
							sy += dy / d * inside
					j = _room_next[j]
		_rx[i] = clampf(sx, -1.5, 1.5)
		_ry[i] = clampf(sy, -1.5, 1.5)


func _write_buffer() -> void:
	"""Every swarmling not gone, back to front (_sort_order()), into the
	MultiMesh in one go: the transform (where it stands now), the colour
	(flash, dying, shown) and the custom data (the step back, facing and
	phase, hue). The rest of each instance never changes and was written once
	(still_parts())."""
	_sort_order()
	var order: PackedInt32Array = _order
	var n: int = order.size()
	# Back to front, so the ones in front of the back wall (above front_line)
	# are the first of the order: those go to _front, a pixel past the wall's
	# foot, and from the first that is not, the rest go to _mesh.
	var to_front: bool = _front != null
	var line: float = front_line
	var buf: PackedFloat32Array = _front_buffer if to_front else _buffer
	var lift: float = _front_y if to_front else 0.0
	var in_front: int = 0
	var at: int = 0
	# ONLY WHAT IS ON SCREEN (0.133.0): with a camera, a slime outside this
	# game's view (and CULL_MARGIN round it) is not written or drawn - on a
	# phone the crowd's buffer and its 3,000 pictures were most of a frame.
	# No camera (the suite), every one, as before.
	var cull: bool = false
	var view := Rect2()
	if is_inside_tree() and get_viewport().get_camera_2d() != null:
		cull = true
		view = (get_global_transform().affine_inverse() * get_viewport().get_canvas_transform().affine_inverse()
			* get_viewport().get_visible_rect()).grow(CULL_MARGIN)
	var vx0: float = view.position.x
	var vy0: float = view.position.y
	var vx1: float = view.end.x
	var vy1: float = view.end.y
	var written: int = 0
	# SLIMES MERGE: once there has been a big one, every write sends each
	# instance's size (an instance draws a different slime from write to
	# write), and the step back is in its own size's pixels.
	var sized: bool = _had_big
	var see: Vector2 = _st_target
	var seeing: bool = _st_chasing
	for k in n:
		var i: int = order[k]
		var y: float = py[i]
		var x: float = px[i]
		if cull and (x < vx0 or x > vx1 or y < vy0 or y > vy1):
			if not sized or size_x[i] <= 1.0:
				continue
		if to_front and not (y < line):
			to_front = false
			in_front = written
			buf = _buffer
			lift = 0.0
			at = 0
		buf[at + 3] = x
		buf[at + 7] = y - lift
		if state[i] == 1:
			buf[at + 8] = flash[i] / FLASH_SECONDS
			buf[at + 9] = 0.0
		else:
			buf[at + 8] = 0.0
			buf[at + 9] = clampf(timer[i] / DYING_SECONDS, 0.01, 1.0)
		if sized:
			var g: float = size_x[i]
			buf[at] = g
			buf[at + 5] = g
			buf[at + 12] = (bx[i] - x) / g
			buf[at + 13] = (by[i] - y) / g
			var shown: float = 1.0
			if g > 1.0 and seeing and absf(see.x - x) < BODY_HALF * g \
					and see.y > y - BODY_TOP * g and see.y < y + BODY_FOOT * g:
				shown = SEE_THROUGH
			buf[at + 11] = shown
		else:
			buf[at + 12] = bx[i] - x
			buf[at + 13] = by[i] - y
		buf[at + 14] = float(facing[i]) + phase[i] * 0.99
		# MARBLED: COLOR.b says which lands and the first cut, CUSTOM.w the
		# rest in place of the hue; 0 and the hue for one land.
		var mb: float = _mix_b[i]
		buf[at + 10] = mb
		buf[at + 15] = hue[i] if mb == 0.0 else _mix_w[i]
		at += 16
		written += 1
	if to_front:
		in_front = written
	drawn = written
	_send(_buffer, written - in_front, _front_buffer, in_front)


func _send(back: PackedFloat32Array, shown: int, front: PackedFloat32Array, in_front: int) -> void:
	"""The first `shown` of `back` drawn behind, the first `in_front` of `front`
	in front of the back wall - each only the slots used, to a MultiMesh the
	card is not drawing (meshring.gd). Past them the buffers hold old cells,
	and nothing draws them. The front layer is sent only while it has, or
	had, slimes to draw."""
	_mesh_ring.send(back, shown)
	if _front_ring != null and (in_front > 0 or _front_ring.shown > 0):
		_front_ring.send(front, in_front)


static func still_parts(count: int) -> PackedFloat32Array:
	"""`count` instances' worth of what never changes in one, whichever slime
	it draws: the transform's turn and scale (1, 0 / 0, 1) and the colour's
	alpha (1), the rest 0. Made by doubling one instance - the engine copies
	(0.176.0): a loop of MOST in GDScript, twice, was a millisecond and more
	of a swarm's first frame."""
	var buf := PackedFloat32Array([1.0, 0.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 0.0])
	var want: int = maxi(count, 1) * 16
	while buf.size() < want:
		buf.append_array(buf)
	buf.resize(want)
	return buf


func _sort_order() -> void:
	"""_order without the gone, back to front by where each stands - and,
	where two stand level, in the order they were in. Each one's feet and its
	place in the order make a Vector2 key, and the engine sorts the keys
	(0.117.0). It was an insertion sort in GDScript: quick on an order a step
	old while nobody passes anybody, but a moving crowd passes, and each
	newcomer was walked back from the end - 2.1 of the write's 3 ms for 2,500.
	Level ones keep their order, as that sort kept them, so it is the same
	order, slime for slime."""
	var order: PackedInt32Array = _order
	var n: int = order.size()
	# Once each: a slot freed and born again between two writes is in the
	# order twice. Marked in _seen by this sort's number, not a new array.
	_seen_mark += 1
	if _seen_mark >= MARK_WRAP:
		_seen.fill(0)
		_seen_mark = 1
	var mark: int = _seen_mark
	if _sort_keys.size() < n:
		_sort_keys.resize(n)
	if _sort_seq.size() < n:
		_sort_seq.resize(n)
	var kept: int = 0
	for k in n:
		var i: int = order[k]
		if state[i] == 0 or _seen[i] == mark:
			continue
		_seen[i] = mark
		_sort_seq[kept] = i
		# A float32 holds the feet exactly (py is float32) and the place too.
		_sort_keys[kept] = Vector2(py[i], kept)
		kept += 1
	if _sort_keys.size() != kept:
		_sort_keys.resize(kept)
	_sort_keys.sort()
	for k in kept:
		order[k] = _sort_seq[int(_sort_keys[k].y)]
	if kept != n:
		order.resize(kept)


# =============================================================================
# THE STAND-INS
# =============================================================================

func _place_proxies() -> void:
	"""Which swarmlings the stand-ins stand on, once a step. A STAND-IN KEEPS
	ITS SWARMLING while it lives and is within PROXY_REACH (an attack's: within
	that attack's reach, focus_points()): what was put on
	one - a bleed biting it - belongs to that swarmling, and a stand-in moved
	to the nearest each step carried a wound from slime to slime (the owner:
	"bleed damage is spreading"). Only a free one takes the nearest not held,
	by distance bands, not a sort - a sort of three thousand is the cost this
	file exists to avoid. _move_proxies() keeps each on its swarmling every
	physics tick."""
	var player: Node2D = get_tree().get_first_node_in_group(&"player") as Node2D
	if player == null or alive == 0:
		_park_proxies()
		return
	var at: Vector2 = player.global_position
	var reach2: float = PROXY_REACH * PROXY_REACH
	var held_n: int = _proxies.size()
	if _held.size() != held_n:
		_held.resize(held_n)
		_held.fill(-1)
	var foci_n: int = _gather_foci()
	# Who is held this step: marked in _taken by this step's number.
	_taken_mark += 1
	if _taken_mark >= MARK_WRAP:
		_taken.fill(0)
		_taken_mark = 1
	var mark: int = _taken_mark
	var empty: int = 0
	var empty_focus: int = 0
	for p in held_n:
		var i: int = _held[p]
		if i >= 0 and state[i] == 1 and _taken[i] != mark:
			if p < PROXIES:
				var hx: float = px[i] - at.x
				var hy: float = py[i] - at.y
				if hx * hx + hy * hy <= reach2:
					_taken[i] = mark
					continue
			elif _near_focus(i, foci_n) <= 1.0:
				_taken[i] = mark
				continue
		_held[p] = -1
		if p < PROXIES:
			empty += 1
		else:
			empty_focus += 1
	if empty > 0:
		# Nearest first, by BANDS of PROXY_REACH, each band in slot order: a
		# list a band through _band_next, made in one pass.
		_band_head.fill(-1)
		_band_tail.fill(-1)
		var band_size: float = PROXY_REACH / float(BANDS)
		for i in _high:
			if state[i] != 1 or _taken[i] == mark:
				continue
			var dx: float = px[i] - at.x
			var dy: float = py[i] - at.y
			var d2: float = dx * dx + dy * dy
			if d2 > reach2:
				continue
			# Onto the end of its band's list, so each band keeps slot order.
			# A big one (SLIMES MERGE) is in the first band: its body may be
			# on the player while its middle is further than the small ones'.
			var band: int = 0 if size_x[i] > 1.0 else mini(BANDS - 1, int(sqrt(d2) / band_size))
			_band_next[i] = -1
			var last: int = _band_tail[band]
			if last < 0:
				_band_head[band] = i
			else:
				_band_next[last] = i
			_band_tail[band] = i
		var p: int = 0
		# While the stand-ins are still being made (proxies_a_tick), only
		# those made so far.
		var pool: int = mini(PROXIES, held_n)
		for band in BANDS:
			var i: int = _band_head[band]
			while i >= 0:
				while p < pool and _held[p] >= 0:
					p += 1
				if p >= pool:
					break
				_held[p] = i
				_taken[i] = mark
				i = _band_next[i]
			if p >= pool:
				break
	if empty_focus > 0 and foci_n > 0:
		# Nearest the middle of an attack first, by thirds of its reach - found
		# through the cells round each attack (_focus_find()), not by asking
		# every slime about every attack: a warrior's waves and orbs are
		# dozens of attacks at once (0.96.0). Each third in the order found.
		var found: int = _focus_find(foci_n, mark)
		_band_head.fill(-1)
		_band_tail.fill(-1)
		for k in found:
			var i: int = _share_list[k]
			var third: int = mini(2, int(_share[i] * 3.0))
			_band_next[i] = -1
			var last: int = _band_tail[third]
			if last < 0:
				_band_head[third] = i
			else:
				_band_next[last] = i
			_band_tail[third] = i
		var q: int = PROXIES
		for band in 3:
			var i: int = _band_head[band]
			while i >= 0:
				while q < held_n and _held[q] >= 0:
					q += 1
				if q >= held_n:
					break
				_held[q] = i
				i = _band_next[i]
			if q >= held_n:
				break
	_move_proxies()


func _focus_find(foci_n: int, mark: int) -> int:
	"""Every free swarmling (not marked `mark` in _taken) within an attack's
	reach, into _share_list in the order first found, with how far it stands
	from the nearest one's middle as a share of that reach in _share
	(_near_focus()'s answer): the slimes are put in CELL squares once, and
	each attack looks only in the squares it covers. Returns how many."""
	var cells: int = _gw * _gh
	if _focus_head.size() != cells:
		_focus_head.resize(cells)
	_focus_head.fill(-1)
	var ox: float = arena.position.x
	var oy: float = arena.position.y
	for i in _high:
		if state[i] != 1 or _taken[i] == mark:
			continue
		var c: int = clampi(int((py[i] - oy) / CELL), 0, _gh - 1) * _gw + clampi(int((px[i] - ox) / CELL), 0, _gw - 1)
		_focus_next[i] = _focus_head[c]
		_focus_head[c] = i
	_share_mark += 1
	if _share_mark >= MARK_WRAP:
		_share_seen.fill(0)
		_share_mark = 1
	var seen: int = _share_mark
	var found: int = 0
	for f in foci_n:
		var fx: float = _foci[f * 3]
		var fy: float = _foci[f * 3 + 1]
		var reach: float = maxf(1.0, _foci[f * 3 + 2])
		var x0: int = clampi(int(floorf((fx - reach - ox) / CELL)), 0, _gw - 1)
		var x1: int = clampi(int(floorf((fx + reach - ox) / CELL)), 0, _gw - 1)
		var y0: int = clampi(int(floorf((fy - reach - oy) / CELL)), 0, _gh - 1)
		var y1: int = clampi(int(floorf((fy + reach - oy) / CELL)), 0, _gh - 1)
		for cy in range(y0, y1 + 1):
			for cx in range(x0, x1 + 1):
				var i: int = _focus_head[cy * _gw + cx]
				while i >= 0:
					var dx: float = px[i] - fx
					var dy: float = py[i] - fy
					var d2: float = dx * dx + dy * dy
					if d2 <= reach * reach:
						var share: float = sqrt(d2) / reach
						if _share_seen[i] != seen:
							_share_seen[i] = seen
							_share[i] = share
							_share_list[found] = i
							found += 1
						elif share < _share[i]:
							_share[i] = share
					i = _focus_next[i]
	return found


func focus_points() -> Array:
	"""Where the player's attacks are out on the floor (FOCUS_GROUP): each
	[x, y, reach] with FOCUS_MARGIN in the reach."""
	var out: Array = []
	var n: int = _gather_foci()
	for f in n:
		out.append(PackedFloat32Array([_foci[f * 3], _foci[f * 3 + 1], _foci[f * 3 + 2]]))
	return out


func _gather_foci() -> int:
	"""focus_points() into _foci, three numbers to an attack (x, y, reach),
	with no array made for each - and none at all with no attack out.
	Returns how many."""
	if not is_inside_tree():
		return 0
	var tree: SceneTree = get_tree()
	if tree.get_node_count_in_group(FOCUS_GROUP) == 0:
		return 0
	var n: int = 0
	for node in tree.get_nodes_in_group(FOCUS_GROUP):
		if not (node is Node2D) or not (node as Node2D).is_inside_tree() or (node as Node).is_queued_for_deletion():
			continue
		# Another player's attack drawn here hits nothing here (remoteattacks.gd).
		if node.get("cosmetic") == true:
			continue
		var reach: float = float(node.call("swarm_reach")) if node.has_method("swarm_reach") else FOCUS_REACH
		var spot: Vector2 = (node as Node2D).global_position
		if _foci.size() < n * 3 + 3:
			_foci.resize(n * 3 + 3)
		_foci[n * 3] = spot.x
		_foci[n * 3 + 1] = spot.y
		_foci[n * 3 + 2] = reach + FOCUS_MARGIN
		n += 1
	return n


func _near_focus(i: int, foci_n: int) -> float:
	"""How far swarmling `i` stands from the nearest attack (_foci), as a share
	of its reach: 1 or under is within it. INF with none."""
	var best: float = INF
	var x: float = px[i]
	var y: float = py[i]
	for f in foci_n:
		var dx: float = x - _foci[f * 3]
		var dy: float = y - _foci[f * 3 + 1]
		var reach: float = maxf(1.0, _foci[f * 3 + 2])
		var d2: float = dx * dx + dy * dy
		if d2 <= reach * reach:
			best = minf(best, sqrt(d2) / reach)
	return best


func _move_proxies() -> void:
	"""Each stand-in onto its swarmling, where it is drawn this frame; the
	rest out of the way. The walk is drawn from the last write (THE STEP IN
	PARTS), and the stand-ins go where it is drawn.

	ONLY WHAT CHANGED (0.156.0). Every tick called stand_on() on all 256
	stand-ins by name, the parked ones too: 0.37 ms of a 0.6 ms tick in the
	container with no slime in the arena (zz/fightbench.gd), about 2 ms of
	the owner's phone's 9.1. A parked one is left alone, and one on the
	slime it stood on last tick is only moved there; stand_on() is for a
	change of slime. Which are parked is read from `_shown`, here, not from
	the 256 nodes: touching each one was most of the cost."""
	var blend: float = clampf(_since_write / step_seconds, 0.0, 1.0)
	var held_n: int = _held.size()
	var top: float = max_hp
	var slack2: float = stand_slack * stand_slack
	var sized: bool = _had_big
	for p in _proxies.size():
		var i: int = _held[p] if p < held_n else -1
		if i >= 0 and state[i] == 1:
			var proxy: SwarmProxy = _proxies[p]
			var at := Vector2(lerpf(bx[i], px[i], blend), lerpf(by[i], py[i], blend))
			if _shown[p] == i and proxy.slot == i:
				if slack2 <= 0.0 or proxy.global_position.distance_squared_to(at) > slack2:
					proxy.global_position = at
				proxy.hp = hp[i]
				proxy.max_hp = top
			else:
				proxy.stand_on(i, at)
			if sized and proxy.size_now != size_x[i]:
				proxy.set_size(size_x[i])
			_shown[p] = i
		elif _shown[p] != -1:
			(_proxies[p] as SwarmProxy).stand_on(-1, Vector2.ZERO)
			_shown[p] = -1


func _park_proxies() -> void:
	_held.resize(_proxies.size())
	_held.fill(-1)
	for p in _proxies.size():
		if _shown[p] != -1:
			(_proxies[p] as SwarmProxy).stand_on(-1, Vector2.ZERO)
			_shown[p] = -1
