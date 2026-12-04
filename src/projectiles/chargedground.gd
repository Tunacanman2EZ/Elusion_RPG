extends Node2D
# chargedground.gd - THE LIGHTNING METEOR'S GROUND (0.181.0).
#
# The owner, of the Meteorite: "what else a meteor could do maybe staticly
# charge the ground with electricity that douse chain lightning". A lightning
# meteor (meteor.gd, THE THREE METEORS) leaves the ground charged for SECONDS:
# a crackle on the floor, and every ZAP_EVERY a bolt to each of the ZAPS
# nearest monsters within RADIUS, each for `damage` (ZAP_SHARE of the
# meteor's hit, set by the meteor).
#
# ONE ZAP A MONSTER AT A TIME, from any number of patches (`_zapped`, by
# instance id): a monster zapped is not zapped again for ZAP_EVERY, so
# patches laid on top of each other add reach, not damage on one monster - the
# server's bound on a mage (gamedata.combat_bounds()) counts one patch's
# worth, as it counts one fire for the crater.
#
# FOUND BY THE PHYSICS, once a zap (ChainLightning.monsters_near()); the
# bolts are ChainLightning's. A picture (`cosmetic`) crackles and throws its
# bolts and strikes nothing.
#
# No class_name: preload it by path.

const Targets := preload("res://src/shared/targets.gd")
const RangeRing := preload("res://src/shared/rangering.gd")
const ChainLightning := preload("res://src/projectiles/chainlightning.gd")

const SECONDS := 2.5
const ZAP_EVERY := 0.5
const ZAPS := 3
const ZAP_SHARE := 0.2
const RADIUS := 66.0
const MAGIC_XP_ON_HIT := 2
const SPARKS := 10
const CRACKLE := Color(0.75, 0.85, 1.0, 0.85)
const FLOOR := Color(0.45, 0.6, 1.0, 0.16)

static var _zapped: Dictionary = {}

var damage: int = 0
var cosmetic: bool = false
var caster: Node = null
var zaps_made: int = 0
var _age: float = 0.0
var _zap_left: float = 0.0
var _flicker_left: float = 0.0
var _sparks := PackedVector2Array()


static func spawn(parent: Node, at: Vector2, hit: int, is_cosmetic: bool, by: Node) -> Node2D:
	var ground: Node2D = (load("res://src/projectiles/chargedground.gd") as GDScript).new()
	ground.set("damage", maxi(1, roundi(float(hit) * ZAP_SHARE)))
	ground.set("cosmetic", is_cosmetic)
	ground.set("caster", by)
	parent.add_child(ground)
	ground.global_position = at
	ground.reset_physics_interpolation()
	return ground


func _ready() -> void:
	name = "chargedground"
	z_as_relative = false
	z_index = -1
	material = RangeRing.unshaded()
	add_to_group(&"swarm_focus")
	_new_sparks()


func swarm_reach() -> float:
	return RADIUS


func _physics_process(delta: float) -> void:
	advance(delta)


func advance(delta: float, pool: Variant = null) -> void:
	"""One tick: the crackle, and a zap every ZAP_EVERY. The suite passes its
	own `pool`."""
	_age += delta
	_zap_left -= delta
	_flicker_left -= delta
	if _flicker_left <= 0.0:
		_flicker_left = 0.06
		_new_sparks()
	if _zap_left <= 0.0 and _age < SECONDS:
		_zap_left = ZAP_EVERY
		_zap(pool if pool is Array else ChainLightning.monsters_near(self, global_position, RADIUS))
	queue_redraw()
	if _age >= SECONDS:
		queue_free()


func _zap(pool: Array) -> void:
	var now: int = Time.get_ticks_msec()
	var near: Array = []
	for m in pool:
		if not is_instance_valid(m):
			continue
		var d: float = Targets.body_point(m).distance_to(global_position)
		if d > RADIUS:
			continue
		var id: int = (m as Object).get_instance_id()
		if not cosmetic and now - int(_zapped.get(id, -100000)) < int(ZAP_EVERY * 1000.0) - 5:
			continue
		near.append([d, m])
	near.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	var points: Array = []
	for entry in near:
		if points.size() >= ZAPS:
			break
		var m: Node2D = entry[1]
		if not Targets.can_reach(self, global_position, m):
			continue
		points.append(Targets.body_point(m))
		if not cosmetic:
			_zapped[(m as Object).get_instance_id()] = now
			m.call("take_damage", damage, Element.Type.LIGHTNING)
			zaps_made += 1
			if caster != null and is_instance_valid(caster) and caster.has_method("gain_magic_xp"):
				caster.call("gain_magic_xp", MAGIC_XP_ON_HIT)
	if _zapped.size() > 1024:
		for id in _zapped.keys():
			if now - int(_zapped[id]) > 2000:
				_zapped.erase(id)
	if not points.is_empty() and get_parent() != null:
		ChainLightning.burst(get_parent(), global_position, points)


func _new_sparks() -> void:
	_sparks.clear()
	for k in SPARKS:
		var a: float = randf() * TAU
		var r: float = sqrt(randf()) * RADIUS * 0.9
		_sparks.append(Vector2(cos(a), sin(a) * 0.6) * r)


func _draw() -> void:
	var fade: float = clampf((SECONDS - _age) / 0.4, 0.0, 1.0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.6))
	draw_circle(Vector2.ZERO, RADIUS, Color(FLOOR.r, FLOOR.g, FLOOR.b, FLOOR.a * fade))
	draw_arc(Vector2.ZERO, RADIUS, 0.0, TAU, 40, Color(CRACKLE.r, CRACKLE.g, CRACKLE.b, 0.35 * fade), 1.0)
	draw_set_transform(Vector2.ZERO)
	var c := Color(CRACKLE.r, CRACKLE.g, CRACKLE.b, CRACKLE.a * fade)
	for k in range(0, _sparks.size() - 1, 2):
		var a: Vector2 = _sparks[k]
		var b: Vector2 = a + (_sparks[k + 1] - a).limit_length(9.0)
		var mid: Vector2 = a.lerp(b, 0.5) + (b - a).orthogonal().normalized() * 2.5
		draw_polyline(PackedVector2Array([a, mid, b]), c, 1.0)
