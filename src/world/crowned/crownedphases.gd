# crownedphases.gd - THE CROWNED, REMADE, step 2 (0.134.1): its last three
# phases and the lying room, from the commit folder's CROWNED_PLAN.txt. The
# owner, of the plan: "sounds good".
#
# A child of crownedfight.gd, which steps it while the fight is on with the
# boss's share of health left. Every game runs its own, for its own player,
# as the floor's hazards are (descentlands.gd): nothing new on the wire.
#
#   2. THE SEALING (below SEALING_FROM, the mage's chapter): meteors fall in
#      storms across the floor and at you (descentlands.gd "meteor": a warning
#      circle, a fireball, a scorch; A STORM, NOT A FEW, below, since
#      0.134.7); and the lava creeps in from the walls - the
#      floor taken away ring by ring (LAVA_TILE, the town's own bubbling lava
#      under it), to LAVA_MOST rings and back (lava_depth_at()), its front
#      glowing before it comes. Lava burns (LAVA_TIMES of a hazard). It came
#      5 rings in; the owner: "that is actually pretty cool for the lave to
#      get closer to the middle" - 7, then "bring the lava even closer to the
#      middle": 9 - and then "we want player be be forced into a box
#      basically": it closes in from every side at once to a square box,
#      BOX_CELLS lava cells (256 px) a side round the middle - faster from the
#      long sides (dry_rect()), LAVA_MOST steps of LAVA_RISE. And the rift's
#      volcano windows show only while it floods (crownedrift.gd `flood`).
#   3. THE TRAP (below TRAP_FROM, the warrior's): it calls a horde - the
#      Endless's swarm (swarm.gd), HORDE_CROWD slimes (HORDE_PHONE on a
#      phone, endlessrun.gd on_phone()), of every land - while lasers come
#      every TRAP_LASER_GAP in one of LASER_SHAPES, in turn: the Crowned's
#      own hunting wheel (here, below), then descentlands.gd's sweep wall
#      to wall, cage closing on you and beam that pulses to a beat.
#   4. THE TEAR (below TEAR_FROM, the cloth's): pieces of the floor
#      (TEAR_PIECE square) crack (TEAR_WARN) and fall into the rift beneath
#      (crownedrift.gd shows through), and knit back after TEAR_OPEN. Every
#      TEAR_GAP a pattern is cut across the whole map (cut_pattern(): a row
#      or a column with gaps, a ring round the middle, or a scatter kept
#      apart), TEAR_PATTERNS of them at once - and always the piece under
#      you. The owner, playing it: "there need to be more map cutting i think
#      patterns need to be spread out more", then "more squares", and "if
#      we doubles the size of the squares might be cooler" (128 px). Fall in:
#      TEAR_TIMES of a hazard, and you climb out on the nearest solid floor.
#      The Crowned flickers through all seven lands (FLICKER_SECONDS): its
#      kit and its colour change each time.
#
# THE LYING ROOM, phases 2 to 4: LIE_SHARE of what warns before it falls is an
# illusion (descentlands.gd false_share - the circle shimmers); and every
# LIE_GAP or so the walls shimmer and fade a moment, or the floor washes in
# the wrong land's colour.
#
# When the fight ends (the boss falls or turns away), end() puts the room
# back: the floor whole, the lava gone, the horde gone, the walls solid.
#
# No class_name: preload it by path.
extends Node2D

const RiftScript := preload("res://src/world/crowned/crownedrift.gd")
const StatusEffects := preload("res://src/characters/statuseffects.gd")
const SwarmScript := preload("res://src/world/endless/swarm.gd")
const EndlessRunScript := preload("res://src/world/endless/endlessrun.gd")
const LandsScript := preload("res://src/world/descent/descentlands.gd")
const QuadBatch := preload("res://src/enemies/quadbatch.gd")

const SEALING_FROM := 0.75
const TRAP_FROM := 0.5
const TEAR_FROM := 0.25
const NAMES := {2: "The Sealing", 3: "The Trap", 4: "The Tear"}

# A STORM, NOT A FEW (0.134.7). The owner: "i want it to flood meteors in
# the map instead of dropping a few remember with 4 people the game balance
# is rough". It was one meteor at your feet every two seconds, sometimes two.
# Now, every STORM_GAP_LEAST to STORM_GAP_MOST seconds (random, so it cannot
# be counted), a storm of STORM_SECONDS: meteors fall at STORM_RATE a second
# across the floor the lava has left (dry_rect()), STORM_AIMED of them at
# you - each with its warning circle, as before. The rate grows by
# STORM_PARTY_SHARE for every other player fighting the Crowned
# (bossenemy.gd fight_targets()), up to STORM_PARTY_MOST: a boss whose
# health already grows with its party now hits like it too. Each game drops
# its own storm for its own player, as every lands hazard is (nothing is
# sent), so four players each dodge a storm two and a half times as thick.
const STORM_FIRST := 2.0
const STORM_GAP_LEAST := 6.5
const STORM_GAP_MOST := 9.5
const STORM_SECONDS := 3.5
const STORM_RATE := 7.0
const STORM_PARTY_SHARE := 0.5
const STORM_PARTY_MOST := 4
const STORM_AIMED := 0.3
# ON THE LAND, NOT THE LAVA (the same 0.134.7; the owner, of the clip:
# "lets keep them on the land not the lava"). A meteor's whole warning
# circle is on dry floor - STORM_MARGIN is its radius and a little - and
# dry where the lava will be when it lands (a meteor waits METEOR_WARN, and
# the lava may rise in that time), the ones aimed at you included.
const STORM_MARGIN := 42.0
const LAVA_TILE := 32
const LAVA_CELL := Vector2i(0, 5)
const LAVA_MOST := 12
const LAVA_RISE := 0.9
const BOX_CELLS := 8
const LAVA_HOLD := 4.0
const LAVA_FALL := 0.5
const LAVA_REST := 3.0
const LAVA_TIMES := 0.8
const LAVA_WARN := 1.0

const HORDE_CROWD := 300
const HORDE_PHONE := 150
const HORDE_RATE := 60.0
const HORDE_HP := 90.0
const HORDE_SPEED := 85.0
const HORDE_TOUCH := 9
const HORDE_RECOLOUR := 4.0
const HORDE_STAND_INS_A_TICK := 24
const TRAP_LASER_GAP := 5.0
const TRAP_LASER_FIRST := 2.0
const LASER_SHAPES := ["wheel", "sweep", "cage", "pulse"]
# THE HUNTING WHEEL (0.134.7), in the place of the X and of the lands' thin
# pinwheel. The owner, of the X: "i do not really like it"; of the gaze
# that first took its place: "a pinwheel laser might be even cooler", and
# he chose one that hunts you, with "5 beams". WHEEL_ARMS thick beams from
# the Crowned's eye to the walls, turning together:
#   - opened with you in the middle of a gap, WHEEL_WARN of threads first;
#   - the arm coming round at you sets the pace - WHEEL_SLOW where you
#     stand while it is a whole gap away, rising to WHEEL_FAST as it closes
#     (a walk is 90, player.gd speed): it creeps, then lunges. Close in to
#     the eye it is held to WHEEL_TURN_MOST, but a gap there is short;
#   - it turns one way, then the other, every WHEEL_FLIP_LEAST to
#     WHEEL_FLIP_MOST at random, easing through a stop (WHEEL_EASE) - the
#     stop is the tell;
#   - an arm on you hits WHEEL_TIMES as the Crowned's land every WHEEL_TICK
#     (the lands' TOUCH_GAP), through the lands' `_env_hit()`.
# So you live in a gap and move with it. Drawn by this script
# (`_wheel_view`). Each game turns its own wheel at its own player, as
# every other shape is cast at its own player.
#
# FOUR SHAPES (0.194.0). The owner: "my bosses beams are to much like darza
# we need to make them wide spiral's that curve inward", "we want the lasers
# to bend"; a spiral first ("amazing but tighter spiral"), then "give me some
# odd shapes" - and of a sheet of eight, "i like efgh". Each wheel now takes
# the next of WHEEL_SHAPES, in turn, turning and hunting as before:
#   lightning  five zigzag bolts, BOLT_WIDE either side of their line, a
#              corner every BOLT_STEP, the same size out to the walls;
#   petals     five loops out of the eye and back into it (a rose), out to
#              PETAL_REACH, breathing in to PETAL_LEAST of it and out again
#              (PETAL_BREATH) so past the tips is not safe for long;
#   antlers    five beams that fork at ANTLER_FORK, the forks spreading to
#              ANTLER_SPREAD and meeting their neighbours' - a web of cells
#              that moves, so it turns slower (WHEEL_PACE);
#   star       a pentagram round the eye, its points STAR_REACH out,
#              breathing in to STAR_LEAST (STAR_BREATH) so the safe middle
#              shrinks to under its eye.
# Every shape is beams (wheel_lines(): lines of points, cut where they meet
# the room's edge), worked out once a frame and kept - the burn, the hunt
# and the drawing read the same ones. What burns is what is drawn
# (wheel_touches()). THE PACE IS A CEILING: the wheel turns at the hunting
# speed over your distance from the eye, so no beam crosses where you stand
# faster than that - WHEEL_FAST times the shape's pace, and a breath adds at
# most ~25 px a second (a walk is 90). It speeds up as a beam nears you
# (WHEEL_NEAR). It opens at the angle that puts you furthest from every beam.
# CHEAPER (the owner: "lets reduce ms if we can also"): the spiral was 375
# points of strip a frame built four times over; these are 10 to 130, built
# once into arrays sized ahead (_draw_strips()) - measured in a bench of the
# wheel turning, 1.05 ms a frame drawing and 0.1 hitting before.
const WHEEL_ARMS := 5
const WHEEL_WARN := 1.0
const WHEEL_SECONDS := 6.0
const WHEEL_SLOW := 40.0
const WHEEL_FAST := 80.0
const WHEEL_TURN_MOST := 1.4
const WHEEL_EASE := 1.6
const WHEEL_FLIP_LEAST := 1.5
const WHEEL_FLIP_MOST := 3.0
const WHEEL_HALF := 13.0
const WHEEL_SHAPES := ["lightning", "petals", "antlers", "star"]
const WHEEL_PACE := {"lightning": 1.0, "petals": 0.75, "antlers": 0.7, "star": 0.75}
const WHEEL_NEAR := 120.0
const WHEEL_REACH_LEAST := 60.0
const WHEEL_REACH_MOST := 1400.0
const WHEEL_OPENINGS := 24
const BOLT_FIRST := 40.0
const BOLT_STEP := 60.0
const BOLT_WIDE := 24.0
const PETAL_REACH := 380.0
const PETAL_LEAST := 0.6
const PETAL_BREATH := 0.3
const PETAL_POINTS := 24
const ANTLER_FORK := 150.0
const ANTLER_SPREAD := 0.55
const ANTLER_OPEN := 120.0
const ANTLER_FAN := 0.0015
const ANTLER_STEP := 36.0
const STAR_REACH := 340.0
const STAR_LEAST := 0.4
const STAR_BREATH := 0.25
const WHEEL_SLACK := 6.0
const WHEEL_TICK := 0.6
const WHEEL_TIMES := 0.8
const WHEEL_EYE := Vector2(0, -6)
const WHEEL_FADE := 0.3
const BACK_WALL_GAP := 6.0

const TEAR_PIECE := 128
# Lava cells along a tear piece's side, and floor cells along a lava cell's.
const TEAR_PER := 4
const FLOOR_PER := 2
const TEAR_GAP := 1.8
const TEAR_PATTERNS := 2
const TEAR_SCATTER := 6
const TEAR_SCATTER_APART := 2
const TEAR_MOST := 20
const PATTERNS := ["row", "column", "ring", "scatter"]
const TEAR_WARN := 1.4
const TEAR_OPEN := 7.0
const TEAR_DROP := 0.5
const TEAR_TIMES := 2.0
const FLICKER_SECONDS := 1.6

const LIE_SHARE := 0.25
const LIE_GAP_LEAST := 2.5
const LIE_GAP_MOST := 5.0
const LIE_WALLS := 3

const LANDS := [Element.Type.LIGHT, Element.Type.WIND, Element.Type.WATER, Element.Type.ICE,
	Element.Type.EARTH, Element.Type.FIRE, Element.Type.DARK]

# Set by crownedfight.gd.
var fight: Node2D = null
var lands: Node2D = null
var room: Rect2 = Rect2()
var ground: TileMapLayer = null

var phase: int = 0
var phase_clock: float = 0.0
var lava: TileMapLayer = null
var lava_depth: int = 0
# Ground cells taken away, and what they held: Vector2i -> [source, atlas, alternative].
var _taken: Dictionary = {}
var _flooded: Dictionary = {}
var swarm: Node2D = null
# The Tear's shapes, drawn in one call (_draw()).
var _tear_batch: QuadBatch = null
# Tear pieces: Vector2i -> {"t": seconds, "open": bool}.
var tears: Dictionary = {}
var falls: int = 0
var lies: int = 0
var _storm_wait: float = 0.0
var _storm_left: float = 0.0
var _storm_carry: float = 0.0
var _storm_rate: float = 0.0
# How many storms have begun, and meteors dropped by them (the suite).
var storms: int = 0
var storm_meteors: int = 0
var _laser_left: float = 0.0
var lasers_cast: int = 0
# The wheel: how long it has turned (below 0: not), where its first arm
# points, how fast it turns now (signed), which way it means to, when it
# next turns back, its land, and how many there have been (the suite).
var wheel_t: float = -1.0
var wheel_angle: float = 0.0
var wheel_spin: float = 0.0
var wheel_dir: float = 1.0
# Which of WHEEL_SHAPES this wheel is (FOUR SHAPES).
var wheel_shape: String = "lightning"
# Its beams this frame, and what they were worked out for.
var _lines: Array = []
var _boxes: Array = []
var _lines_for: Array = []
var wheel_land: int = Element.Type.DARK
var wheels: int = 0
var _wheel_flip_left: float = 0.0
var _wheel_hit_left: float = 0.0
var _wheel_view: Node2D = null
var _horde_owed: float = 0.0
var _recolour_left: float = 0.0
var _tear_left: float = 0.0
var _flicker_left: float = 0.0
var _lie_left: float = LIE_GAP_LEAST
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()


static func phase_for(share: float) -> int:
	"""Which phase a boss with `share` of its health left is in."""
	if share > SEALING_FROM:
		return 1
	if share > TRAP_FROM:
		return 2
	if share > TEAR_FROM:
		return 3
	return 4


func step(delta: float, share: float) -> void:
	var want: int = phase_for(share)
	if want != phase:
		enter(want)
	phase_clock += delta
	var me: Node2D = fight.call("_player") as Node2D if fight != null else null
	match phase:
		2:
			_step_sealing(delta, me)
		3:
			_step_trap(delta, me)
		4:
			_step_tear(delta, me)
	# Stepped whatever the phase, so a wheel the Trap left fades out (0.134.9:
	# stepped only in the Trap, it stood frozen through the Tear until the
	# Crowned died - the owner's screenshot, "pinwheelbeam just froze there").
	_step_wheel(delta, me)
	if phase >= 2:
		_step_lies(delta)
	var rift: Node = fight.get("rift") if fight != null else null
	if rift != null:
		rift.set("solid", solid_floor())
	redraw_floor()


func redraw_floor() -> void:
	"""Drawn again - the Tear's pieces every FLOOR_EVERY frames: they lie on
	the floor, as the arenas' floors do (quadbatch.gd turn(); 0.176.0: up to
	twenty pieces were about a millisecond a frame in the container, every
	frame)."""
	if phase != 4 or tears.is_empty() or QuadBatch.turn(self, QuadBatch.FLOOR_EVERY):
		queue_redraw()


func solid_floor() -> Rect2:
	"""Where the floor is whole for certain - the lava's dry floor, unless
	the Tear has a hole open in it: the rift is not worked out under it
	(crownedrift.gd `solid`, riftvoid.gdshader SOLID; 0.134.7, "my phone
	started getting hot")."""
	if ground == null:
		return Rect2()
	for piece in tears:
		if bool((tears[piece] as Dictionary).get("open", false)):
			return Rect2()
	return dry_rect(lava_depth).grow(-2.0)


func enter(next: int) -> void:
	"""Into phase `next`: what the last one left is cleared, the new one set."""
	var last: int = phase
	phase = next
	phase_clock = 0.0
	if last == 2:
		set_lava_depth(0)
		_tell_rift_flood(0.0)
	if last == 3:
		_clear_horde()
		_wheel_out()
	if last == 4:
		knit_all()
	if lands != null:
		lands.set("false_share", LIE_SHARE if next >= 2 else 0.0)
		lands.set("env_floor", maxi(int(lands.get("env_floor")), 4))
	var boss: Node2D = fight.get("boss") if fight != null else null
	match next:
		2:
			_storm_wait = STORM_FIRST
			_storm_left = 0.0
			_mood(Element.Type.FIRE, boss)
		3:
			_laser_left = TRAP_LASER_FIRST
			_horde_owed = 0.0
			_recolour_left = 0.0
			_mood(Element.Type.DARK, boss)
		4:
			_tear_left = 1.0
			_flicker_left = 0.0
			_mood(Element.Type.DARK, boss)
	if fight != null and NAMES.has(next):
		fight.call("say", str(NAMES[next]))
	# The realm cracks faster as the fight goes on (crownedrift.gd).
	var rift: Node = fight.get("rift") if fight != null else null
	if rift != null:
		rift.set("intensity", 1.0 + 0.6 * float(maxi(0, next - 1)))


func _mood(land: int, boss: Node2D) -> void:
	"""The boss in `land`, the floor washed and the weather falling in it."""
	if boss != null and is_instance_valid(boss):
		boss.set("crown_land", land)
		fight.call("_tint_boss", land)
	fight.call("mood", land)


func end() -> void:
	"""The fight over: the room put back."""
	wheel_t = -1.0
	if _wheel_view != null:
		_wheel_view.queue_redraw()
	set_lava_depth(0)
	knit_all()
	_clear_horde()
	if lands != null:
		lands.set("false_share", 0.0)
	for wall in _walls():
		(wall as CanvasItem).modulate = Color(1, 1, 1, 1)
	var rift: Node = fight.get("rift") if fight != null else null
	if rift != null:
		rift.set("intensity", 1.0)
	_tell_rift_flood(0.0)
	phase = 0
	queue_redraw()


# =============================================================================
# THE SEALING
# =============================================================================

func _step_sealing(delta: float, me: Node2D) -> void:
	if me != null and lands != null:
		_step_storm(delta, me)
	set_lava_depth(lava_depth_at(phase_clock))
	_lava_swallows()
	_tell_rift_flood(float(lava_depth) / float(LAVA_MOST))
	if me != null and in_lava(_feet(me)) and lands != null:
		lands.call("_env_hit", me, LAVA_TIMES, Element.Type.FIRE, StatusEffects.BURN, _feet(me))


func _tell_rift_flood(share: float) -> void:
	var rift: Node = fight.get("rift") if fight != null else null
	if rift != null:
		rift.set("flood", share)


static func lava_depth_at(seconds: float) -> int:
	"""How many rings of the floor the lava holds `seconds` into the Sealing:
	rising a ring every LAVA_RISE to LAVA_MOST, held LAVA_HOLD, falling a ring
	every LAVA_FALL, gone for LAVA_REST, and again."""
	var rise: float = LAVA_RISE * LAVA_MOST
	var fall: float = LAVA_FALL * LAVA_MOST
	var t: float = fmod(maxf(0.0, seconds), rise + LAVA_HOLD + fall + LAVA_REST)
	if t < rise:
		return int(floor(t / LAVA_RISE))
	if t < rise + LAVA_HOLD:
		return LAVA_MOST
	if t < rise + LAVA_HOLD + fall:
		return LAVA_MOST - int(floor((t - rise - LAVA_HOLD) / LAVA_FALL)) - 1
	return 0


func _lava_span() -> Rect2i:
	"""The lava cells (LAVA_TILE, from the ground's corner) whose middles are
	on the room's floor."""
	var origin: Vector2 = ground.global_position if ground != null else Vector2.ZERO
	var x0: int = ceili((room.position.x - origin.x - LAVA_TILE / 2.0) / LAVA_TILE)
	var y0: int = ceili((room.position.y - origin.y - LAVA_TILE / 2.0) / LAVA_TILE)
	var x1: int = floori((room.end.x - origin.x - LAVA_TILE / 2.0) / LAVA_TILE)
	var y1: int = floori((room.end.y - origin.y - LAVA_TILE / 2.0) / LAVA_TILE)
	return Rect2i(x0, y0, x1 - x0 + 1, y1 - y0 + 1)


func _closing(depth: int) -> Vector2i:
	"""How many cells in from each side the lava holds at `depth` - the two
	sides meeting the BOX_CELLS square together at LAVA_MOST."""
	var span: Rect2i = _lava_span()
	var share: float = clampf(float(depth) / float(LAVA_MOST), 0.0, 1.0)
	return Vector2i(roundi(share * floorf(float(span.size.x - BOX_CELLS) / 2.0)),
		roundi(share * floorf(float(span.size.y - BOX_CELLS) / 2.0)))


func dry_at(cell: Vector2i, depth: int) -> bool:
	"""Whether lava cell `cell` is still floor at `depth`."""
	var span: Rect2i = _lava_span()
	var closing: Vector2i = _closing(depth)
	return mini(cell.x - span.position.x, span.end.x - 1 - cell.x) >= closing.x \
		and mini(cell.y - span.position.y, span.end.y - 1 - cell.y) >= closing.y


func _step_storm(delta: float, me: Node2D) -> void:
	if _storm_left > 0.0:
		_storm_left -= delta
		_storm_carry += _storm_rate * delta
		while _storm_carry >= 1.0:
			_storm_carry -= 1.0
			_drop_storm_meteor(me)
		if _storm_left <= 0.0:
			_storm_wait = _rng.randf_range(STORM_GAP_LEAST, STORM_GAP_MOST)
		return
	_storm_wait -= delta
	if _storm_wait <= 0.0:
		begin_storm()


func begin_storm() -> void:
	"""A storm starts: STORM_SECONDS of meteors at the rate this fight's
	size asks for."""
	var boss: Node2D = fight.get("boss") if fight != null else null
	var fighters: int = (boss.call("fight_targets") as Array).size() \
		if boss != null and is_instance_valid(boss) and boss.has_method("fight_targets") else 1
	_storm_rate = storm_rate_for(fighters)
	_storm_left = STORM_SECONDS
	_storm_carry = 0.0
	storms += 1


static func storm_rate_for(fighters: int) -> float:
	"""Meteors a second in a storm for `fighters` players (1 to
	STORM_PARTY_MOST counted)."""
	return STORM_RATE * (1.0 + STORM_PARTY_SHARE * float(clampi(fighters, 1, STORM_PARTY_MOST) - 1))


func _lava_swallows() -> void:
	"""A scorch the lava has risen over is gone - a meteor that landed on
	the land does not go on burning in the lava (ON THE LAND, NOT THE LAVA)."""
	if lands == null or lava_depth <= 0:
		return
	var dry: Rect2 = dry_rect(lava_depth)
	for hz in lands.get("hazards"):
		if str(hz.get("k", "")) == "scorch" and not dry.has_point(hz["p"]):
			hz["done"] = true


func storm_floor() -> Rect2:
	"""Where a storm's meteors fall: the floor the lava leaves until they
	land - now, or METEOR_WARN from now if it will be deeper then - kept
	STORM_MARGIN in from its edge, so no circle reaches the lava."""
	var landing: int = maxi(lava_depth, lava_depth_at(phase_clock + LandsScript.METEOR_WARN))
	var dry: Rect2 = dry_rect(landing)
	if dry.size.x <= STORM_MARGIN * 2.0 or dry.size.y <= STORM_MARGIN * 2.0:
		return dry
	return dry.grow(-STORM_MARGIN)


func _drop_storm_meteor(me: Node2D) -> void:
	var hz: Dictionary = lands.call("spawn_env", "meteor", me)
	storm_meteors += 1
	if hz.is_empty():
		return
	var floor_rect: Rect2 = storm_floor()
	if _rng.randf() < STORM_AIMED:
		# At you - but pulled onto the land if you stand at its edge.
		var at: Vector2 = hz["p"]
		hz["p"] = Vector2(clampf(at.x, floor_rect.position.x, floor_rect.end.x),
			clampf(at.y, floor_rect.position.y, floor_rect.end.y))
		return
	hz["p"] = Vector2(_rng.randf_range(floor_rect.position.x, floor_rect.end.x),
		_rng.randf_range(floor_rect.position.y, floor_rect.end.y))


func dry_rect(depth: int) -> Rect2:
	"""The floor the lava leaves at `depth`, in the world."""
	var span: Rect2i = _lava_span()
	var closing: Vector2i = _closing(depth)
	var origin: Vector2 = ground.global_position if ground != null else Vector2.ZERO
	return Rect2(origin + Vector2((span.position + closing) * LAVA_TILE), Vector2((span.size - closing * 2) * LAVA_TILE))


func ring_of(cell: Vector2i) -> int:
	"""How many rings in from the walls a lava cell is (0: against them)."""
	var span: Rect2i = _lava_span()
	return mini(mini(cell.x - span.position.x, span.end.x - 1 - cell.x),
		mini(cell.y - span.position.y, span.end.y - 1 - cell.y))


func lava_cell_at(at: Vector2) -> Vector2i:
	var origin: Vector2 = ground.global_position if ground != null else Vector2.ZERO
	return Vector2i(floori((at.x - origin.x) / LAVA_TILE), floori((at.y - origin.y) / LAVA_TILE))


func in_lava(at: Vector2) -> bool:
	return _flooded.has(lava_cell_at(at))


func set_lava_depth(depth: int) -> void:
	"""The lava holding `depth` rings of the floor: the floor taken from the
	cells it reaches, given back to those it leaves."""
	if depth == lava_depth:
		return
	lava_depth = depth
	if depth > 0 and lava == null:
		_make_lava()
	var span: Rect2i = _lava_span()
	var want: Dictionary = {}
	if depth > 0:
		for y in range(span.position.y, span.end.y):
			for x in range(span.position.x, span.end.x):
				var cell := Vector2i(x, y)
				if not dry_at(cell, depth):
					want[cell] = true
	for cell in _flooded.keys():
		if not want.has(cell):
			_flooded.erase(cell)
			if lava != null:
				lava.erase_cell(cell)
			if not _torn_at(cell):
				_give_back(_ground_cells(cell))
	for cell in want.keys():
		if not _flooded.has(cell):
			_flooded[cell] = true
			lava.set_cell(cell, 0, LAVA_CELL)
			_take(_ground_cells(cell))


func _make_lava() -> void:
	lava = TileMapLayer.new()
	lava.name = "crownlava"
	lava.tile_set = RiftScript.lava_tiles()
	lava.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	lava.z_index = (ground.z_index - 1) if ground != null else -11
	lava.position = ground.position if ground != null else Vector2.ZERO
	var holder: Node = ground.get_parent() if ground != null else self
	holder.add_child(lava)


func _ground_cells(lava_cell: Vector2i) -> Array:
	"""The four floor cells under one lava cell."""
	var cells: Array = []
	for dy in FLOOR_PER:
		for dx in FLOOR_PER:
			cells.append(Vector2i(lava_cell.x * FLOOR_PER + dx, lava_cell.y * FLOOR_PER + dy))
	return cells


func _take(cells: Array) -> void:
	if ground == null:
		return
	for cell in cells:
		if _taken.has(cell):
			continue
		var source: int = ground.get_cell_source_id(cell)
		if source < 0:
			continue
		_taken[cell] = [source, ground.get_cell_atlas_coords(cell), ground.get_cell_alternative_tile(cell)]
		ground.erase_cell(cell)


func _give_back(cells: Array) -> void:
	if ground == null:
		return
	for cell in cells:
		if not _taken.has(cell):
			continue
		var held: Array = _taken[cell]
		ground.set_cell(cell, int(held[0]), held[1], int(held[2]))
		_taken.erase(cell)


# =============================================================================
# THE TRAP
# =============================================================================

func horde_size() -> int:
	return HORDE_PHONE if EndlessRunScript.on_phone() else HORDE_CROWD


func _step_trap(delta: float, me: Node2D) -> void:
	if swarm == null:
		_make_horde()
	_recolour_left -= delta
	if _recolour_left <= 0.0:
		_recolour_left = HORDE_RECOLOUR
		swarm.set("element", int(LANDS[_rng.randi() % LANDS.size()]))
	var short: int = horde_size() - int(swarm.get("alive"))
	if short > 0:
		_horde_owed += HORDE_RATE * delta
		var count: int = mini(short, int(_horde_owed))
		if count > 0:
			_horde_owed -= float(count)
			swarm.call("spawn", count, me.global_position if me != null else room.get_center())
	_laser_left -= delta
	if _laser_left <= 0.0 and me != null and lands != null:
		_laser_left = TRAP_LASER_GAP
		cast_lasers(str(LASER_SHAPES[lasers_cast % LASER_SHAPES.size()]), me)
		lasers_cast += 1


func cast_lasers(shape: String, me: Node2D) -> void:
	"""One of the Trap's laser shapes, in a random land."""
	var land: int = int(LANDS[_rng.randi() % LANDS.size()])
	match shape:
		"sweep":
			lands.call("sweep", me, land)
		"cage":
			lands.call("cage", me, land)
		"pulse":
			lands.call("pulse_beam", me, land)
		_:
			begin_wheel(me)


func wheel_eye() -> Vector2:
	"""Where the Crowned looks from."""
	var boss: Node2D = fight.get("boss") if fight != null else null
	return (boss.global_position if boss != null and is_instance_valid(boss) else room.get_center()) + WHEEL_EYE


func wheel_gap() -> float:
	"""The angle between two arms."""
	return TAU / float(WHEEL_ARMS)


func begin_wheel(me: Node2D) -> void:
	"""The wheel opens: you in the middle of a gap, turning either way."""
	wheel_dir = 1.0 if _rng.randf() < 0.5 else -1.0
	wheel_shape = str(WHEEL_SHAPES[wheels % WHEEL_SHAPES.size()])
	wheel_t = 0.0
	wheel_angle = _opening_for(me.global_position) if me != null else 0.0
	wheel_spin = 0.0
	_wheel_flip_left = _rng.randf_range(WHEEL_FLIP_LEAST, WHEEL_FLIP_MOST)
	var boss: Node2D = fight.get("boss") if fight != null else null
	var land: int = int(boss.get("crown_land")) if boss != null and is_instance_valid(boss) and boss.get("crown_land") != null else 0
	wheel_land = land if land in LANDS else Element.Type.DARK
	_wheel_hit_left = 0.0
	wheels += 1
	if _wheel_view == null:
		_wheel_view = Node2D.new()
		_wheel_view.name = "wheel"
		_wheel_view.top_level = true
		_wheel_view.z_index = LandsScript.AIR_Z
		_wheel_view.draw.connect(_draw_wheel)
		add_child(_wheel_view)


func _wheel_out() -> void:
	"""The Trap over: a wheel still warning is gone, one turning fades now."""
	if wheel_t < 0.0:
		return
	if wheel_t < WHEEL_WARN:
		wheel_t = -1.0
		if _wheel_view != null:
			_wheel_view.queue_redraw()
		return
	wheel_t = maxf(wheel_t, WHEEL_WARN + WHEEL_SECONDS - WHEEL_FADE)


func _opening_for(at: Vector2) -> float:
	"""The angle, of WHEEL_OPENINGS tried across a gap, that puts `at` furthest
	from every beam."""
	var from: float = (at - wheel_eye()).angle()
	var best: float = from
	var far: float = -1.0
	for k in WHEEL_OPENINGS:
		wheel_angle = from + wheel_gap() * float(k) / float(WHEEL_OPENINGS)
		var d: float = wheel_distance(at)
		if d > far:
			far = d
			best = wheel_angle
	return best


func wheel_breath(least: float, rate: float) -> float:
	"""A breathing shape's size now, its whole at the first: 1 down to
	`least` and back, `rate` radians a second."""
	return least + (1.0 - least) * (0.5 + 0.5 * cos(maxf(wheel_t, 0.0) * rate))


func wheel_lines() -> Array:
	"""This wheel's beams now: lines of points, cut where they meet the room's
	edge. Worked out once for each angle, time and eye, and kept."""
	var eye: Vector2 = wheel_eye()
	var key: Array = [wheel_angle, wheel_t, eye, wheel_shape, room]
	if key == _lines_for:
		return _lines
	_lines_for = key
	_lines = []
	_boxes = []
	var far: float = minf(WHEEL_REACH_MOST, _farthest(eye) + BOLT_WIDE + WHEEL_HALF)
	for arm in WHEEL_ARMS:
		var base: float = wheel_angle + wheel_gap() * float(arm)
		var dir := Vector2.from_angle(base)
		match wheel_shape:
			"petals":
				var reach: float = PETAL_REACH * wheel_breath(PETAL_LEAST, PETAL_BREATH)
				var loop := PackedVector2Array()
				for i in PETAL_POINTS + 1:
					var phi: float = (PI / float(WHEEL_ARMS)) * float(i) / float(PETAL_POINTS)
					loop.append(eye + Vector2.from_angle(base + phi - PI / float(WHEEL_ARMS * 2))
						* reach * sin(float(WHEEL_ARMS) * phi))
				_cut_into(loop)
			"antlers":
				var fork: Vector2 = eye + dir * ANTLER_FORK
				_out_to_edge(PackedVector2Array([eye, fork]))
				for side in [-1.0, 1.0]:
					var branch := PackedVector2Array([fork])
					var reach: float = ANTLER_FORK
					while reach < far:
						reach += ANTLER_STEP
						var out: float = reach - ANTLER_FORK
						var at: Vector2 = eye + Vector2.from_angle(base + side * (ANTLER_SPREAD * minf(1.0, out / ANTLER_OPEN)
							+ ANTLER_FAN * out)) * reach
						branch.append(at)
						if not room.has_point(at):
							break
					_out_to_edge(branch)
			"star":
				var size: float = STAR_REACH * wheel_breath(STAR_LEAST, STAR_BREATH)
				var tip: Vector2 = eye + dir * size
				var across: Vector2 = eye + Vector2.from_angle(base + wheel_gap() * 2.0) * size
				_cut_into(PackedVector2Array([tip, across]))
			_:
				var bolt := PackedVector2Array([eye])
				var side: float = 1.0
				var reach: float = BOLT_FIRST
				var normal: Vector2 = dir.orthogonal()
				while reach < far + BOLT_STEP:
					var at: Vector2 = eye + dir * reach + normal * BOLT_WIDE * side
					bolt.append(at)
					if not room.has_point(at):
						break
					side = -side
					reach += BOLT_STEP
				_out_to_edge(bolt)
	return _lines


func _farthest(from: Vector2) -> float:
	"""The furthest of the room's corners from `from`."""
	var most: float = 0.0
	for corner in [room.position, Vector2(room.end.x, room.position.y), room.end, Vector2(room.position.x, room.end.y)]:
		most = maxf(most, from.distance_to(corner))
	return most


func _out_to_edge(line: PackedVector2Array) -> void:
	"""A beam going out from the eye: kept up to where it first meets the
	room's edge (most of it is beyond, unasked)."""
	for i in line.size():
		if room.has_point(line[i]):
			continue
		if i == 0:
			return
		var span: Vector2 = _inside(line[i - 1], line[i])
		var kept: PackedVector2Array = line.slice(0, i)
		if span.x >= 0.0:
			kept.append(line[i - 1].lerp(line[i], span.y))
		_keep_run(kept)
		return
	_keep_run(line)


func _cut_into(line: PackedVector2Array) -> void:
	"""`line`'s runs inside the room into _lines (each with its box in
	_boxes): cut where it leaves, begun again where it comes back."""
	var whole: bool = true
	for at in line:
		if not room.has_point(at):
			whole = false
			break
	if whole:
		_keep_run(line)
		return
	var run := PackedVector2Array()
	for i in line.size() - 1:
		var span: Vector2 = _inside(line[i], line[i + 1])
		if span.x < 0.0:
			_keep_run(run)
			run = PackedVector2Array()
			continue
		var a: Vector2 = line[i].lerp(line[i + 1], span.x)
		var b: Vector2 = line[i].lerp(line[i + 1], span.y)
		if run.is_empty() or span.x > 0.0:
			_keep_run(run)
			run = PackedVector2Array([a])
		run.append(b)
		if span.y < 1.0:
			_keep_run(run)
			run = PackedVector2Array()
	_keep_run(run)


func _keep_run(run: PackedVector2Array) -> void:
	if run.size() < 2:
		return
	var box := Rect2(run[0], Vector2.ZERO)
	for at in run:
		box = box.expand(at)
	_lines.append(run)
	_boxes.append(box.grow(WHEEL_HALF + WHEEL_SLACK))


func _inside(a: Vector2, b: Vector2) -> Vector2:
	"""The share of the step a -> b inside the room, as (from, to) along it,
	or (-1, -1) for none (Liang-Barsky)."""
	var t0: float = 0.0
	var t1: float = 1.0
	var d: Vector2 = b - a
	for axis in 2:
		var lo: float = room.position[axis]
		var hi: float = room.end[axis]
		if absf(d[axis]) < 0.000001:
			if a[axis] < lo or a[axis] > hi:
				return Vector2(-1.0, -1.0)
			continue
		var ta: float = (lo - a[axis]) / d[axis]
		var tb: float = (hi - a[axis]) / d[axis]
		t0 = maxf(t0, minf(ta, tb))
		t1 = minf(t1, maxf(ta, tb))
	return Vector2(t0, t1) if t0 <= t1 else Vector2(-1.0, -1.0)


func wheel_end(line: int) -> Vector2:
	"""Where a beam ends (at the room's edge, for one that reaches it)."""
	var lines: Array = wheel_lines()
	var l: PackedVector2Array = lines[clampi(line, 0, lines.size() - 1)]
	return l[l.size() - 1]


func wheel_near(at: Vector2, line: int) -> Vector2:
	"""The point of a beam nearest `at`."""
	var l: PackedVector2Array = wheel_lines()[line]
	var best: Vector2 = l[0]
	for i in l.size() - 1:
		var near: Vector2 = Geometry2D.get_closest_point_to_segment(at, l[i], l[i + 1])
		if at.distance_squared_to(near) < at.distance_squared_to(best):
			best = near
	return best


func wheel_distance(at: Vector2, most: float = INF) -> float:
	"""How far `at` is from the nearest beam - or `most`, when none is nearer
	(a beam whose box is further off than that is not looked along)."""
	var lines: Array = wheel_lines()
	var best: float = most * most if most != INF else INF
	var slack: float = WHEEL_HALF + WHEEL_SLACK
	for line in lines.size():
		if most != INF and not (_boxes[line] as Rect2).grow(most - slack).has_point(at):
			continue
		var l: PackedVector2Array = lines[line]
		for i in l.size() - 1:
			best = minf(best, at.distance_squared_to(Geometry2D.get_closest_point_to_segment(at, l[i], l[i + 1])))
	return sqrt(best) if best != INF else INF


func wheel_touches(at: Vector2) -> int:
	"""Which beam a body at `at` stands in, or -1 (its box first: most are
	nowhere near)."""
	var lines: Array = wheel_lines()
	var reach: float = WHEEL_HALF + WHEEL_SLACK
	for line in lines.size():
		if not (_boxes[line] as Rect2).has_point(at):
			continue
		var l: PackedVector2Array = lines[line]
		for i in l.size() - 1:
			if at.distance_squared_to(Geometry2D.get_closest_point_to_segment(at, l[i], l[i + 1])) <= reach * reach:
				return line
	return -1


func wheel_target(at: Vector2) -> float:
	"""How fast the wheel means to turn, signed, hunting a body at `at`: its
	beams crossing where it stands at WHEEL_SLOW while none is near,
	rising to WHEEL_FAST as one comes within WHEEL_NEAR - each times the
	shape's pace - and held to WHEEL_TURN_MOST."""
	var reach: float = maxf(WHEEL_REACH_LEAST, at.distance_to(wheel_eye()))
	var closeness: float = 1.0 - clampf(wheel_distance(at, WHEEL_NEAR) / WHEEL_NEAR, 0.0, 1.0)
	var sweep: float = lerpf(WHEEL_SLOW, WHEEL_FAST, closeness) * float(WHEEL_PACE.get(wheel_shape, 1.0))
	return wheel_dir * minf(WHEEL_TURN_MOST, sweep / reach)


func wheel_pace(at: Vector2) -> float:
	"""How fast, px a second, the wheel's turn moves its beams where a body at
	`at` stands - the most a beam can cross it."""
	return absf(wheel_spin) * at.distance_to(wheel_eye())


func _step_wheel(delta: float, me: Node2D) -> void:
	if wheel_t < 0.0:
		return
	wheel_t += delta
	if wheel_t >= WHEEL_WARN + WHEEL_SECONDS:
		wheel_t = -1.0
		if _wheel_view != null:
			_wheel_view.queue_redraw()
		return
	if wheel_t >= WHEEL_WARN:
		_wheel_flip_left -= delta
		if _wheel_flip_left <= 0.0:
			_wheel_flip_left = _rng.randf_range(WHEEL_FLIP_LEAST, WHEEL_FLIP_MOST)
			wheel_dir = -wheel_dir
		var want: float = wheel_target(me.global_position) if me != null else wheel_dir * WHEEL_SLOW / 200.0
		wheel_spin = move_toward(wheel_spin, want, WHEEL_EASE * delta)
		wheel_angle = wrapf(wheel_angle + wheel_spin * delta, -PI, PI)
		# It burns only in the Trap; fading out after it, it is only light.
		if me != null and lands != null and phase == 3:
			_wheel_hit_left -= delta
			var arm: int = wheel_touches(me.global_position) if _wheel_hit_left <= 0.0 else -1
			if arm >= 0:
				# Held off while another hazard's touch is still running
				# (the lands' TOUCH_GAP): tried again next frame, not lost.
				var before: int = int(lands.get("env_hits"))
				var near: Vector2 = wheel_near(me.global_position, arm)
				lands.call("_env_hit", me, WHEEL_TIMES, wheel_land,
					LandsScript.EFFECT_FOR.get(wheel_land, StatusEffects.DAZZLE), near)
				if int(lands.get("env_hits")) > before:
					_wheel_hit_left = WHEEL_TICK
	if _wheel_view != null:
		_wheel_view.queue_redraw()


func _draw_wheel() -> void:
	if wheel_t < 0.0 or _wheel_view == null:
		return
	var eye: Vector2 = wheel_eye()
	var colour: Color = Element.colour_for(wheel_land)
	var v: Node2D = _wheel_view
	var lines: Array = wheel_lines()
	if wheel_t < WHEEL_WARN:
		# The eye gathering, and where each beam will burn.
		var share: float = wheel_t / WHEEL_WARN
		var tell: Color = colour.lightened(0.5)
		_draw_strips(v, lines, [[WHEEL_HALF * 2.0, Color(colour, 0.06 + 0.1 * share)],
			[1.5 + 2.0 * share, Color(tell, 0.45 + 0.45 * share)]])
		v.draw_circle(eye, 4.0 + 12.0 * share, Color(colour, 0.25 + 0.35 * share))
		v.draw_circle(eye, 2.0 + 5.0 * share, Color(1.0, 1.0, 1.0, 0.5 + 0.4 * share))
		return
	var left: float = WHEEL_WARN + WHEEL_SECONDS - wheel_t
	var fade: float = clampf(left / WHEEL_FADE, 0.0, 1.0) * clampf((wheel_t - WHEEL_WARN) / 0.12, 0.0, 1.0)
	var flicker: float = 0.88 + 0.12 * sin(wheel_t * 41.0)
	var body := Color(colour.lightened(0.15), 0.55 * fade * flicker)
	var core := Color(colour.lightened(0.5), 0.9 * fade)
	# Every beam's four layers in one draw, layer by layer across the beams
	# so each lies where it did (0.134.7: it was nine draws an arm, and a
	# phone was getting hot).
	_draw_strips(v, lines, [[WHEEL_HALF * 3.2, Color(colour, 0.16 * fade)], [WHEEL_HALF * 2.0, body],
		[WHEEL_HALF * 0.9, core], [3.0, Color(1.0, 1.0, 1.0, 0.95 * fade)]])
	var pulse := Color(1.0, 1.0, 1.0, 0.35 * fade)
	var glow := Color(colour, 0.45 * fade)
	for line in lines:
		var l: PackedVector2Array = line
		# A pulse running along it, so it reads as pouring from the eye.
		var length: float = _line_length(l)
		v.draw_arc(_along(l, fmod(wheel_t * 420.0, maxf(length, 1.0))), WHEEL_HALF * 0.75, 0.0, TAU, 10, pulse, 1.5)
		v.draw_circle(l[l.size() - 1], WHEEL_HALF * 0.9, glow)
	if wheel_shape == "antlers":
		# Where each forks, so the joint reads as one beam splitting.
		for arm in WHEEL_ARMS:
			v.draw_circle(eye + Vector2.from_angle(wheel_angle + wheel_gap() * float(arm)) * ANTLER_FORK,
				WHEEL_HALF * 0.7, core)
	v.draw_circle(eye, WHEEL_HALF * (1.3 + 0.15 * sin(wheel_t * 18.0)), Color(colour, 0.6 * fade))
	v.draw_circle(eye, WHEEL_HALF * 0.6, Color(1.0, 1.0, 1.0, 0.9 * fade))


static func _draw_strips(v: Node2D, lines: Array, layers: Array) -> void:
	"""Each layer [width, colour] along every line, layer by layer, as one
	draw: two corners a point, pushed out along the line's own turn there
	(mitred, so a zigzag's corner keeps its width), two triangles a step.
	The corners are written into arrays sized once; each layer's colour is
	filled in one go, and which corners make each triangle is kept for as
	long as the lines keep their lengths (_strip_order())."""
	var points: int = 0
	var sizes := PackedInt32Array()
	var sides: Array = []
	for line in lines:
		var l: PackedVector2Array = line
		var n: int = l.size()
		points += n
		sizes.append(n)
		var side := PackedVector2Array()
		side.resize(n)
		var before: Vector2 = (l[1] - l[0]).normalized()
		for i in n:
			var after: Vector2 = (l[i + 1] - l[i]).normalized() if i < n - 1 else before
			var turn: Vector2 = (before + after).normalized()
			var normal: Vector2 = (turn if turn != Vector2.ZERO else after).orthogonal()
			side[i] = normal / maxf(0.4, absf(normal.dot(after.orthogonal())))
			before = after
		sides.append(side)
	var corners := PackedVector2Array()
	corners.resize(points * 2 * layers.size())
	var colours := PackedColorArray()
	var c: int = 0
	for layer in layers:
		var half: float = float(layer[0]) / 2.0
		for k in lines.size():
			var l: PackedVector2Array = lines[k]
			var side: PackedVector2Array = sides[k]
			for i in l.size():
				var out: Vector2 = side[i] * half
				corners[c] = l[i] + out
				corners[c + 1] = l[i] - out
				c += 2
		var paint := PackedColorArray()
		paint.resize(points * 2)
		paint.fill(layer[1])
		colours.append_array(paint)
	var order: PackedInt32Array = _strip_order(sizes, layers.size())
	if not order.is_empty():
		RenderingServer.canvas_item_add_triangle_array(v.get_canvas_item(), order, corners, colours)


# The last strip order made, and for what (_strip_order()).
static var _order_for := PackedInt32Array()
static var _order := PackedInt32Array()


static func _strip_order(sizes: PackedInt32Array, layers: int) -> PackedInt32Array:
	"""Which corners make each triangle of _draw_strips(), for lines of these
	sizes drawn `layers` times - kept while they stay the same."""
	var key := PackedInt32Array(sizes)
	key.append(layers)
	if key == _order_for:
		return _order
	var steps: int = 0
	for n in sizes:
		steps += n - 1
	var order := PackedInt32Array()
	order.resize(steps * 6 * layers)
	var c: int = 0
	var o: int = 0
	for layer in layers:
		for n in sizes:
			for i in n - 1:
				var at: int = c + i * 2
				order[o] = at
				order[o + 1] = at + 2
				order[o + 2] = at + 3
				order[o + 3] = at
				order[o + 4] = at + 3
				order[o + 5] = at + 1
				o += 6
			c += n * 2
	_order_for = key
	_order = order
	return order


static func _line_length(line: PackedVector2Array) -> float:
	var length: float = 0.0
	for i in line.size() - 1:
		length += line[i].distance_to(line[i + 1])
	return length


static func _along(line: PackedVector2Array, at: float) -> Vector2:
	"""The point `at` px along a line from its start."""
	var left: float = at
	for i in line.size() - 1:
		var step: float = line[i].distance_to(line[i + 1])
		if left <= step:
			return line[i].lerp(line[i + 1], left / maxf(step, 0.0001))
		left -= step
	return line[line.size() - 1]


func _make_horde() -> void:
	swarm = SwarmScript.new()
	swarm.name = "crownhorde"
	swarm.set("arena", room)
	swarm.set("max_hp", HORDE_HP)
	swarm.set("speed", HORDE_SPEED)
	swarm.set("touch_damage", HORDE_TOUCH)
	swarm.set("element", Element.Type.DARK)
	swarm.call("draw_in_front_of", room.position.y - BACK_WALL_GAP)
	# Its stand-ins a few a tick (0.176.0, swarm.gd proxies_a_tick): all 256
	# made as the Trap began were most of the fight's worst frame.
	swarm.set("proxies_a_tick", HORDE_STAND_INS_A_TICK)
	var holder: Node = null
	if fight != null and fight.get_parent() != null:
		holder = fight.get_parent().get_node_or_null("ysortworld/groundeffects")
	(holder if holder != null else self).add_child(swarm)


func _clear_horde() -> void:
	if swarm != null and is_instance_valid(swarm):
		swarm.call("clear")
		swarm.queue_free()
	swarm = null


# =============================================================================
# THE TEAR
# =============================================================================

func _step_tear(delta: float, me: Node2D) -> void:
	for piece in tears.keys():
		var held: Dictionary = tears[piece]
		held["t"] = float(held["t"]) + delta
		if not bool(held["open"]) and float(held["t"]) >= TEAR_WARN:
			held["open"] = true
			for cell in _piece_lava_cells(piece):
				if _flooded.has(cell):
					continue
				_take(_ground_cells(cell))
		elif bool(held["open"]) and float(held["t"]) >= TEAR_WARN + TEAR_OPEN:
			_knit(piece)
	_tear_left -= delta
	if _tear_left <= 0.0:
		_tear_left = TEAR_GAP
		if me != null:
			cut(piece_at(_feet(me)))
		var shapes: Array = PATTERNS.duplicate()
		shapes.shuffle()
		for k in TEAR_PATTERNS:
			cut_pattern(str(shapes[k % shapes.size()]))
	if me != null and fell_in(_feet(me)):
		_climb_out(me)
	_flicker_left -= delta
	if _flicker_left <= 0.0:
		_flicker_left = FLICKER_SECONDS
		var boss: Node2D = fight.get("boss") if fight != null else null
		if boss != null and is_instance_valid(boss):
			var now: int = int(boss.get("crown_land"))
			var land: int = now
			while land == now:
				land = int(LANDS[_rng.randi() % LANDS.size()])
			_mood(land, boss)


func _piece_span() -> Rect2i:
	"""The tear pieces over the room's floor (each TEAR_PIECE square, in lava
	cells from the lava's own span)."""
	var span: Rect2i = _lava_span()
	return Rect2i(0, 0, floori(float(span.size.x) / TEAR_PER), floori(float(span.size.y) / TEAR_PER))


func _piece_lava_cells(piece: Vector2i) -> Array:
	var span: Rect2i = _lava_span()
	var cells: Array = []
	for dy in TEAR_PER:
		for dx in TEAR_PER:
			cells.append(Vector2i(span.position.x + piece.x * TEAR_PER + dx, span.position.y + piece.y * TEAR_PER + dy))
	return cells


func piece_rect(piece: Vector2i) -> Rect2:
	var cells: Array = _piece_lava_cells(piece)
	var origin: Vector2 = ground.global_position if ground != null else Vector2.ZERO
	var first: Vector2i = cells[0]
	return Rect2(origin + Vector2(first * LAVA_TILE), Vector2(TEAR_PIECE, TEAR_PIECE))


func piece_at(at: Vector2) -> Vector2i:
	var span: Rect2i = _lava_span()
	var cell: Vector2i = lava_cell_at(at)
	return Vector2i(floori(float(cell.x - span.position.x) / TEAR_PER), floori(float(cell.y - span.position.y) / TEAR_PER))


func cut(piece: Vector2i) -> bool:
	"""Piece `piece` starts to crack, if it is on the floor, whole, and fewer
	than TEAR_MOST are cut."""
	if tears.has(piece) or tears.size() >= TEAR_MOST or not _piece_span().has_point(piece):
		return false
	tears[piece] = {"t": 0.0, "open": false, "seed": _rng.randi()}
	return true


func cut_pattern(shape: String) -> int:
	"""Cut `shape` across the whole floor; how many pieces began to crack."""
	var span: Rect2i = _piece_span()
	var pieces: Array = []
	match shape:
		"row":
			# Every other piece, so there is a way across; on an odd span the
			# ends too, so a short floor still cracks three (the room is a
			# quarter smaller since 0.134.7: six pieces by five).
			var y: int = _rng.randi_range(1, span.size.y - 2)
			var odd: int = 0 if span.size.x % 2 == 1 else _rng.randi() % 2
			for x in span.size.x:
				if x % 2 == odd:
					pieces.append(Vector2i(x, y))
		"column":
			var x: int = _rng.randi_range(1, span.size.x - 2)
			var odd: int = 0 if span.size.y % 2 == 1 else _rng.randi() % 2
			for y in span.size.y:
				if y % 2 == odd:
					pieces.append(Vector2i(x, y))
		"ring":
			var middle := Vector2(span.size) / 2.0 - Vector2(0.5, 0.5)
			var reach: float = _rng.randf_range(1.5, maxf(1.6, minf(middle.x, middle.y)))
			var count: int = int(TAU * reach / 2.0)
			var turn: float = _rng.randf() * TAU
			for k in count:
				var at: Vector2 = middle + Vector2.from_angle(turn + TAU * float(k) / float(count)) * reach
				pieces.append(Vector2i(roundi(at.x), roundi(at.y)))
		_:
			for tries in 60:
				if pieces.size() >= TEAR_SCATTER:
					break
				var piece := Vector2i(_rng.randi_range(0, span.size.x - 1), _rng.randi_range(0, span.size.y - 1))
				var clear: bool = true
				for other in pieces:
					clear = clear and maxi(absi(piece.x - (other as Vector2i).x), absi(piece.y - (other as Vector2i).y)) >= TEAR_SCATTER_APART
				if clear:
					pieces.append(piece)
	var made: int = 0
	for piece in pieces:
		if cut(piece):
			made += 1
	return made


func _torn_at(lava_cell: Vector2i) -> bool:
	for piece in tears.keys():
		if bool(tears[piece]["open"]) and lava_cell in _piece_lava_cells(piece):
			return true
	return false


func fell_in(at: Vector2) -> bool:
	var piece: Vector2i = piece_at(at)
	return tears.has(piece) and bool(tears[piece]["open"]) and piece_rect(piece).has_point(at)


func _climb_out(me: Node2D) -> void:
	"""Fallen through: hurt, and up again on the nearest solid floor."""
	var at: Vector2 = _feet(me)
	falls += 1
	if lands != null:
		lands.set("_touch_left", 0.0)
		lands.call("_env_hit", me, TEAR_TIMES, Element.Type.DARK, StatusEffects.WITHER, at)
	var best: Vector2 = room.get_center()
	var best_d: float = INF
	var hole: Rect2 = piece_rect(piece_at(at))
	for reach in [0.75, 1.25, 1.75, 2.5, 3.5]:
		for k in 16:
			var out: Vector2 = hole.get_center() + Vector2.from_angle(TAU * float(k) / 16.0) * (TEAR_PIECE * float(reach) + 10.0)
			if not room.grow(-12.0).has_point(out) or fell_in(out) or in_lava(out):
				continue
			var d: float = out.distance_squared_to(at)
			if d < best_d:
				best_d = d
				best = out
		if best_d < INF:
			break
	me.global_position = best - (_feet(me) - me.global_position)
	me.reset_physics_interpolation()


func _knit(piece: Vector2i) -> void:
	tears.erase(piece)
	for cell in _piece_lava_cells(piece):
		if not _flooded.has(cell):
			_give_back(_ground_cells(cell))


func knit_all() -> void:
	for piece in tears.keys():
		_knit(piece)
	tears = {}


# =============================================================================
# THE LYING ROOM
# =============================================================================

func _step_lies(delta: float) -> void:
	_lie_left -= delta
	if _lie_left > 0.0:
		return
	_lie_left = _rng.randf_range(LIE_GAP_LEAST, LIE_GAP_MOST)
	lies += 1
	if _rng.randf() < 0.5:
		var walls: Array = _walls()
		for k in mini(LIE_WALLS, walls.size()):
			var wall: CanvasItem = walls[_rng.randi() % walls.size()]
			var shimmer: Tween = wall.create_tween()
			shimmer.tween_property(wall, "modulate", Color(0.75, 0.55, 1.0, 0.3), 0.12)
			shimmer.tween_property(wall, "modulate", Color(1, 1, 1, 1), 0.5)
	elif fight != null:
		fight.call("flash_wash", int(LANDS[_rng.randi() % LANDS.size()]))


func _walls() -> Array:
	var found: Array = []
	if fight == null or fight.get_parent() == null:
		return found
	var props: Node = fight.get_parent().get_node_or_null("ysortworld/props")
	if props == null:
		return found
	for child in props.get_children():
		var from: String = (child as Node).scene_file_path
		if child is CanvasItem and ("/wall" in from or "/pillar" in from):
			found.append(child)
	return found


static func _feet(body: Node2D) -> Vector2:
	return body.global_position + Vector2(0, 10)


# =============================================================================
# DRAWN: the lava's front, the cracks, the falling pieces
# =============================================================================

func _draw() -> void:
	if phase == 2 and ground != null:
		var next_depth: int = lava_depth_at(phase_clock + LAVA_WARN)
		var pulse: float = 0.5 + 0.5 * sin(phase_clock * 8.0)
		for ring_depth in [lava_depth, next_depth]:
			var warn: bool = ring_depth != lava_depth
			if ring_depth <= 0 or (warn and ring_depth < lava_depth):
				continue
			var inner: Rect2 = dry_rect(ring_depth)
			draw_rect(inner, Color(1.0, 0.45, 0.1, (0.35 + 0.4 * pulse) if warn else 0.5), false, 4.0 if warn else 3.0)
	if tears.is_empty():
		return
	# THE TEAR IN ONE CALL (0.176.0, quadbatch.gd): every crack, rim and
	# star of every piece - each was a draw of its own, up to twelve a piece
	# and twenty pieces, the fight's most draws (214 in the container's
	# measure, zz/crownedmeasure). The same shapes, in one triangle list.
	if _tear_batch == null:
		_tear_batch = QuadBatch.new()
	var batch: QuadBatch = _tear_batch
	batch.begin()
	for piece in tears.keys():
		var held: Dictionary = tears[piece]
		var area: Rect2 = piece_rect(piece)
		var t: float = float(held["t"])
		if not bool(held["open"]):
			var k: float = clampf(t / TEAR_WARN, 0.0, 1.0)
			var shake := Vector2(sin(t * 40.0), cos(t * 37.0)) * 1.5 * k
			var pulse: float = 0.5 + 0.5 * sin(t * 14.0)
			var shaken := Rect2(area.position + shake, area.size)
			_fill(batch, shaken, Color(0.6, 0.3, 1.0, 0.1 + 0.15 * k))
			_outline(batch, shaken, Color(0.75, 0.5, 1.0, 0.3 + 0.5 * k * pulse), 2.0)
			_paint_rng_cracks(batch, area, int(held["seed"]), k, shake)
		else:
			var drop: float = clampf((t - TEAR_WARN) / TEAR_DROP, 0.0, 1.0)
			if drop < 1.0:
				var shrink: float = 1.0 - drop
				_fill(batch, Rect2(area.get_center() - area.size * shrink / 2.0, area.size * shrink),
					Color(0.16, 0.13, 0.2, 1.0 - drop * 0.8))
			# The rift's light at the rim, and its stars inside.
			for ring in 4:
				_outline(batch, area.grow(-2.0 - 3.0 * float(ring)), Color(0.7, 0.45, 1.0, 0.4 - 0.09 * float(ring)), 3.0)
			_outline(batch, area, Color(0.9, 0.75, 1.0, 0.95), 2.0)
			var seed_value: int = int(held["seed"])
			for k in 6:
				var spot := Vector2(fmod(float((seed_value >> k) % 61) + t * (6.0 + float(k)), area.size.x - 8.0) + 4.0,
					fmod(float((seed_value >> (k + 3)) % 59) + float(k) * 9.0, area.size.y - 8.0) + 4.0)
				batch.oval(area.position + spot, 1.4, 1.4, Color(1.0, 0.9, 1.0, 0.5 + 0.5 * sin(t * 5.0 + float(k))))
	batch.end(self)


static func _fill(batch: QuadBatch, area: Rect2, colour: Color) -> void:
	"""draw_rect(area, colour), into `batch`."""
	batch.quad(area.position, Vector2(area.end.x, area.position.y), area.end, Vector2(area.position.x, area.end.y), colour)


static func _outline(batch: QuadBatch, area: Rect2, colour: Color, width: float) -> void:
	"""draw_rect(area, colour, false, width) into `batch`: four bands on the
	edges, `width` wide across them, the corners covered once."""
	var h: float = width * 0.5
	var outer: Rect2 = area.grow(h)
	var inner: Rect2 = area.grow(-h)
	_fill(batch, Rect2(outer.position, Vector2(outer.size.x, width)), colour)
	_fill(batch, Rect2(Vector2(outer.position.x, inner.end.y), Vector2(outer.size.x, width)), colour)
	_fill(batch, Rect2(Vector2(outer.position.x, inner.position.y), Vector2(width, inner.size.y)), colour)
	_fill(batch, Rect2(Vector2(inner.end.x, inner.position.y), Vector2(width, inner.size.y)), colour)


static func _line(batch: QuadBatch, from: Vector2, to: Vector2, colour: Color, width: float) -> void:
	"""draw_line(from, to, colour, width) into `batch`."""
	var along: Vector2 = to - from
	if along.length_squared() < 0.0001:
		return
	var side: Vector2 = along.normalized().orthogonal() * (width * 0.5)
	batch.quad(from + side, to + side, to - side, from - side, colour)


func _paint_rng_cracks(batch: QuadBatch, area: Rect2, seed_value: int, k: float, shake: Vector2) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var middle: Vector2 = area.get_center() + shake
	for arm in 5:
		var heading: float = rng.randf() * TAU
		var line := PackedVector2Array([middle])
		var reach: float = (area.size.x * 0.55) * k
		var steps: int = 4
		for q in steps:
			heading += rng.randf_range(-0.6, 0.6)
			line.append(line[q] + Vector2.from_angle(heading) * reach / float(steps))
		for q in steps:
			_line(batch, line[q], line[q + 1], Color(0.05, 0.02, 0.08, 0.9), 3.0)
		for q in steps:
			_line(batch, line[q], line[q + 1], Color(0.85, 0.6, 1.0, 0.85 * k), 1.5)
