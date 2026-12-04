extends Node2D
# circlelasers.gd - THE CHARGED STALAGMITE'S FULL CHARGE (0.181.0): circle
# lasers.
#
# The owner, of the mage: "what if mage could kind of have an attack pattern
# like that light boss how he sends out waves that kills everything", then,
# with a picture of rings of light: "this 1" - and of the stalagmite, "6 with
# a bar that shows charge" (hold to charge, mage.gd). Held to the full,
# RINGS rings of light burst out of where it was aimed, RING_GAP apart, at
# RING_SPEED, out to REACH; each ring strikes every monster it passes, once
# (`_hit`, a ring each), for `damage` - gold and twice that on a critical
# cast, as the spike is.
#
# FOUND BY THE PHYSICS (the owner: "remember to optimize ms"): the monsters
# within REACH are asked of the physics once, and again every POOL_EVERY
# (ChainLightning.monsters_near()), not read from every monster in the area;
# each tick each of those is measured once, for all the rings together (a
# third of the work of a ring at a time). Not past a wall from the middle
# (Targets.can_reach()).
#
# DRAWN IN CODE: each ring a wide faint glow under a bright line, fading as it
# reaches its edge; one node a cast. A picture (`cosmetic`, remoteattacks.gd
# "stalag" with FLAG_LASERS) draws the same and strikes nothing. The Endless's
# swarm puts stand-ins on its slimes in reach (swarm_focus, swarm_reach()).
#
# No class_name: preload it by path.

const Targets := preload("res://src/shared/targets.gd")
const RangeRing := preload("res://src/shared/rangering.gd")
const ChainLightning := preload("res://src/projectiles/chainlightning.gd")

const RINGS := 3
const RING_GAP := 0.16
const RING_SPEED := 320.0
const REACH := 150.0
# How far either side of a ring's line it strikes (a monster is not a point).
const BAND := 10.0
const POOL_EVERY := 0.1
# The most shapes one asking may bring back: a crowd at 16x stands thicker
# than ChainLightning's QUERY_MOST round a ring this wide.
const POOL_MOST := 768
const FADE := 0.12
const MAGIC_XP_ON_HIT := 5
const LIGHT := Color(1.0, 0.97, 0.82, 1.0)
const LIGHT_GLOW := Color(1.0, 0.9, 0.55, 0.28)
const GOLD := Color(1.0, 0.82, 0.3, 1.0)
const GOLD_GLOW := Color(1.0, 0.65, 0.15, 0.35)

var damage: int = 0
var critical: bool = false
var cosmetic: bool = false
var caster: Node = null
var _age: float = 0.0
var _pool: Array = []
var _pool_left: float = 0.0
# A ring's monsters struck, by instance id.
var _hit: Array = []
var struck_count: int = 0


func _ready() -> void:
	name = "circlelasers"
	z_as_relative = false
	z_index = 4
	material = RangeRing.unshaded()
	for k in RINGS:
		_hit.append({})
	add_to_group(&"swarm_focus")


func swarm_reach() -> float:
	return REACH


func lifetime() -> float:
	return float(RINGS - 1) * RING_GAP + REACH / RING_SPEED + FADE


func ring_radius(k: int, at_age: float) -> float:
	return (at_age - float(k) * RING_GAP) * RING_SPEED


func _physics_process(delta: float) -> void:
	advance(delta)


func advance(delta: float, pool: Variant = null) -> void:
	"""One tick: each ring out by its speed, and what it passed struck. The
	suite passes its own `pool`."""
	var was: float = _age
	_age += delta
	if not cosmetic:
		_pool_left -= delta
		if pool is Array:
			_pool = pool
		elif _pool_left <= 0.0:
			_pool_left = POOL_EVERY
			_pool = ChainLightning.monsters_near(self, global_position, REACH + BAND, POOL_MOST)
		# Each ring's band this tick, from where it was to where it is.
		var bands := PackedFloat32Array()
		var any_ring: bool = false
		for k in RINGS:
			var r: float = ring_radius(k, _age)
			var before: float = ring_radius(k, was)
			if r <= 0.0 or before > REACH:
				bands.append_array([1.0, 0.0])
				continue
			any_ring = true
			bands.append_array([maxf(before, 0.0) - BAND, minf(r, REACH) + BAND])
		if any_ring:
			_strike(bands)
	queue_redraw()
	if _age >= lifetime():
		queue_free()


func _strike(bands: PackedFloat32Array) -> void:
	"""Every monster in the pool measured once, and struck by each ring whose
	band it is in and that has not struck it yet."""
	for m in _pool:
		if not is_instance_valid(m) or not (m as Node).is_inside_tree():
			continue
		var d: float = Targets.body_point(m).distance_to(global_position)
		var id: int = (m as Object).get_instance_id()
		for k in RINGS:
			if d < bands[k * 2] or d > bands[k * 2 + 1]:
				continue
			var hit: Dictionary = _hit[k]
			if hit.has(id):
				continue
			if not Targets.can_reach(self, global_position, m):
				break
			hit[id] = true
			struck_count += 1
			if critical and (m as Node).has_method("take_critical_damage"):
				m.call("take_critical_damage", damage, Element.Type.LIGHT)
			else:
				m.call("take_damage", damage, Element.Type.LIGHT)
			if caster != null and is_instance_valid(caster) and caster.has_method("gain_magic_xp"):
				caster.call("gain_magic_xp", MAGIC_XP_ON_HIT)
			if not is_instance_valid(m):
				break


func _draw() -> void:
	var line: Color = GOLD if critical else LIGHT
	var glow: Color = GOLD_GLOW if critical else LIGHT_GLOW
	for k in RINGS:
		var r: float = ring_radius(k, _age)
		if r <= 0.0:
			continue
		var past: float = clampf((r - REACH) / (RING_SPEED * FADE), 0.0, 1.0)
		r = minf(r, REACH)
		var fade: float = (1.0 - past) * (1.0 - 0.5 * r / REACH)
		if fade <= 0.0:
			continue
		var points: int = clampi(int(r * 0.5), 16, 64)
		draw_arc(Vector2.ZERO, r, 0.0, TAU, points, Color(glow.r, glow.g, glow.b, glow.a * fade), 7.0)
		draw_arc(Vector2.ZERO, r, 0.0, TAU, points, Color(line.r, line.g, line.b, line.a * fade), 2.0)
