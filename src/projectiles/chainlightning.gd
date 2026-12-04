extends Node2D
# chainlightning.gd - THE MAGE'S RIGHT-CLICK (0.181.0): chain lightning.
#
# The owner: "so mage I think I want chain lightning 10% chance to rain
# lightning down that travels up to 8 enemies in different directions 1%
# chance to summon giant meteor from tanks run", then, of where the rolls go:
# "for the mythic weapon this is the fun part" - so every mage has the chain,
# and the Meteorite rolls the rain and the giant meteor (mage.gd).
#
# THE CHAIN (chain_targets()): from the staff to the monster nearest where it
# was aimed (within SEEK of it), then to the nearest monster not yet struck
# within JUMP of the last, JUMPS times - each monster once. Not through a wall
# (Targets.can_reach(), from the last link).
#
# THE RAIN (rain_targets()): bolts come down out of the sky onto the first
# monster, then race out from it to the nearest monster in each of RAIN_WAYS
# directions (a sector each, so they go "in different directions") within
# RAIN_REACH.
#
# FOUND BY THE PHYSICS, NOT BY READING EVERY MONSTER (the owner: "make sure we
# optimize the ms"): one shape query round where it was aimed, on the hurt
# layer (monsters_near()), as the axe barrier asks - an area at 16x has
# thousands of monsters asleep rooms away.
#
# DRAWN IN CODE (bolt()): each link a jagged bolt, glow under core, a branch,
# flickering and redrawn every FLICKER_EVERY, gone in BOLT_SECONDS; the rain's
# bolts drop from SKY_HEIGHT first. One node a cast. The damage is the
# caller's (mage.gd), so a picture (remoteattacks.gd "chain") draws the same
# bolts and touches nothing.
#
# No class_name: preload it by path.

const Targets := preload("res://src/shared/targets.gd")
const RangeRing := preload("res://src/shared/rangering.gd")

const SEEK := 70.0
const JUMP := 120.0
const JUMPS := 4
const RAIN_WAYS := 8
const RAIN_REACH := 220.0
const HURT_LAYER := 8
const QUERY_MOST := 256
# A link's query brings back at most this many shapes: any monster within
# JUMP will do for the next link, and in a crowd of thousands asking for every
# one round each link cost three times as much (zz kitbench: 2.2-3.5 ms a
# chain at 3,000 slimes, 0.8 at this).
const LINK_QUERY_MOST := 64
const BOLT_SECONDS := 0.4
const FLICKER_EVERY := 0.05
const BOLT_POINTS := 7
const BOLT_SWAY := 6.0
const SKY_HEIGHT := 180.0
# How long a link waits after the one before it, so the chain is seen to run.
const LINK_STEP := 0.035
const CORE := Color(0.95, 0.98, 1.0, 1.0)
const GLOW := Color(0.45, 0.75, 1.0, 0.5)
const RAIN_CORE := Color(1.0, 1.0, 0.92, 1.0)
const RAIN_GLOW := Color(0.75, 0.6, 1.0, 0.55)

# [from, to, delay] a link, in this node's space (it sits at the world origin).
var links: Array = []
# Strikes straight down out of the sky (the rain's first): [at, delay].
var strikes: Array = []
var rain: bool = false
var _age: float = 0.0
var _flicker_left: float = 0.0
var _sway := PackedFloat32Array()


static func monsters_near(any: Node2D, at: Vector2, radius: float, most: int = QUERY_MOST) -> Array:
	"""Every monster with a body or a hurtbox within `radius` of `at`, once
	each - one shape query, of at most `most` shapes."""
	var found: Array = []
	if any == null or not any.is_inside_tree():
		return found
	var query := PhysicsShapeQueryParameters2D.new()
	var circle := CircleShape2D.new()
	circle.radius = radius
	query.shape = circle
	query.transform = Transform2D(0.0, at)
	query.collision_mask = HURT_LAYER
	query.collide_with_areas = true
	query.collide_with_bodies = true
	var seen: Dictionary = {}
	for hit in any.get_world_2d().direct_space_state.intersect_shape(query, most):
		var thing: Object = hit.get("collider")
		var monster: Node = null
		if thing is Area2D:
			monster = (thing as Node).get_parent()
		elif thing is Node:
			monster = thing as Node
		if monster == null or not monster.is_in_group(&"enemies") or not (monster is Node2D) \
				or seen.has(monster.get_instance_id()) or not monster.has_method("take_damage"):
			continue
		if monster.has_method("can_be_aimed_at") and not monster.call("can_be_aimed_at"):
			continue
		seen[monster.get_instance_id()] = true
		found.append(monster)
	return found


static func chain_targets(any: Node2D, aimed: Vector2, jumps: int = JUMPS, seek: float = SEEK) -> Array:
	"""The chain from `aimed`: the monster nearest it within `seek`, then the
	nearest not yet struck within JUMP of the last, `jumps` times. Each a
	monster the last link can reach (not past a wall). A small query round
	each link (LINK_QUERY_MOST), not one round all of them: in a crowd of
	thousands one wide one came back full (QUERY_MOST) of monsters far from
	the aim and could leave out every one near it."""
	var chain: Array = []
	var struck: Dictionary = {}
	var from: Vector2 = aimed
	var reach: float = seek
	while chain.size() <= jumps:
		var next: Node2D = _nearest_reached(any, from, reach, struck)
		if next == null:
			break
		chain.append(next)
		struck[next.get_instance_id()] = true
		from = Targets.body_point(next)
		reach = JUMP
	return chain


static func _nearest_reached(any: Node2D, from: Vector2, reach: float, struck: Dictionary) -> Node2D:
	"""The monster nearest `from` within `reach`, not in `struck`, that a bolt
	from `from` can reach. The wall is asked only of one nearer than the best
	so far."""
	var best: Node2D = null
	var nearest: float = reach
	for m in monsters_near(any, from, reach, LINK_QUERY_MOST):
		if struck.has((m as Object).get_instance_id()):
			continue
		var d: float = Targets.body_point(m).distance_to(from)
		if d <= nearest and Targets.can_reach(any, from, m):
			nearest = d
			best = m
	return best


static func rain_targets(any: Node2D, centre: Node2D) -> Array:
	"""THE RAIN: the nearest monster in each of RAIN_WAYS directions round
	`centre`, within RAIN_REACH - not `centre` itself, not past a wall."""
	var out: Array = []
	if centre == null:
		return out
	var middle: Vector2 = Targets.body_point(centre)
	var best: Array = []
	best.resize(RAIN_WAYS)
	var best_d: Array = []
	best_d.resize(RAIN_WAYS)
	best_d.fill(INF)
	for m in monsters_near(any, middle, RAIN_REACH):
		if m == centre:
			continue
		var off: Vector2 = Targets.body_point(m) - middle
		var d: float = off.length()
		if d > RAIN_REACH or d < 1.0:
			continue
		var way: int = int(floor(fposmod(off.angle(), TAU) / TAU * float(RAIN_WAYS))) % RAIN_WAYS
		if d < float(best_d[way]) and Targets.can_reach(any, middle, m):
			best_d[way] = d
			best[way] = m
	for m in best:
		if m != null:
			out.append(m)
	return out


static func bolt(parent: Node, points: Array, is_rain: bool = false) -> Node2D:
	"""The bolts for a cast: a link between each two of `points` (world
	positions), one after another; with `is_rain`, the first comes down out of
	the sky and the rest race out from it. Frees itself."""
	var drawn: Node2D = (load("res://src/projectiles/chainlightning.gd") as GDScript).new()
	drawn.set("rain", is_rain)
	var its_links: Array = drawn.get("links")
	var its_strikes: Array = drawn.get("strikes")
	if is_rain and not points.is_empty():
		its_strikes.append([points[0], 0.0])
		for k in range(1, points.size()):
			its_links.append([points[0], points[k], LINK_STEP * 2.0])
	else:
		for k in range(1, points.size()):
			its_links.append([points[k - 1], points[k], LINK_STEP * float(k - 1)])
	parent.add_child(drawn)
	drawn.global_position = Vector2.ZERO
	drawn.reset_physics_interpolation()
	return drawn


static func burst(parent: Node, from: Vector2, points: Array) -> Node2D:
	"""Bolts from `from` to each of `points` at once (the charged ground's
	zaps): one node however many."""
	var drawn: Node2D = (load("res://src/projectiles/chainlightning.gd") as GDScript).new()
	var its_links: Array = drawn.get("links")
	for p in points:
		its_links.append([from, p, 0.0])
	parent.add_child(drawn)
	drawn.global_position = Vector2.ZERO
	drawn.reset_physics_interpolation()
	return drawn


func _ready() -> void:
	name = "chainlightning"
	z_as_relative = false
	z_index = 5
	material = RangeRing.unshaded()
	_sway.resize((links.size() + strikes.size()) * BOLT_POINTS)
	_new_sway()


func _process(delta: float) -> void:
	_age += delta
	_flicker_left -= delta
	if _flicker_left <= 0.0:
		_flicker_left = FLICKER_EVERY
		_new_sway()
	queue_redraw()
	if _age >= BOLT_SECONDS + _last_delay():
		queue_free()


func _last_delay() -> float:
	var most: float = 0.0
	for link in links:
		most = maxf(most, float(link[2]))
	return most


func _new_sway() -> void:
	for k in _sway.size():
		_sway[k] = randf_range(-BOLT_SWAY, BOLT_SWAY)


func _draw() -> void:
	var core_was: Color = RAIN_CORE if rain else CORE
	var glow_was: Color = RAIN_GLOW if rain else GLOW
	var k: int = 0
	for strike in strikes:
		var at: Vector2 = strike[0]
		_draw_one(at + Vector2(randf_range(-20, 20), -SKY_HEIGHT), at, float(strike[1]), k, core_was, glow_was, 3.0)
		k += 1
	for link in links:
		_draw_one(link[0], link[1], float(link[2]), k, core_was, glow_was, 1.0)
		k += 1


func _draw_one(from: Vector2, to: Vector2, delay: float, k: int, core_was: Color, glow_was: Color, thick: float) -> void:
	var shown: float = _age - delay
	if shown < 0.0 or shown > BOLT_SECONDS:
		return
	var fade: float = 1.0 - shown / BOLT_SECONDS
	var across: Vector2 = (to - from).orthogonal().normalized()
	var line := PackedVector2Array([from])
	for j in range(1, BOLT_POINTS - 1):
		var t: float = float(j) / float(BOLT_POINTS - 1)
		line.append(from.lerp(to, t) + across * _sway[k * BOLT_POINTS + j] * (1.0 + thick * 0.3))
	line.append(to)
	draw_polyline(line, Color(glow_was.r, glow_was.g, glow_was.b, glow_was.a * fade), 5.0 * thick)
	draw_polyline(line, Color(core_was.r, core_was.g, core_was.b, core_was.a * fade), 1.5 * thick)
	# A branch off the middle, and a spark where it strikes.
	var mid: Vector2 = line[int(BOLT_POINTS * 0.5)]
	var off: Vector2 = across.rotated(_sway[k * BOLT_POINTS] * 0.15) * 10.0
	draw_polyline(PackedVector2Array([mid, mid + off * 0.5 + (to - from).normalized() * 3.0, mid + off]),
		Color(core_was.r, core_was.g, core_was.b, fade), 1.0)
	draw_circle(to, 3.0 * thick, Color(core_was.r, core_was.g, core_was.b, 0.6 * fade))
