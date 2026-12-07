extends Node2D
# firedome.gd - THE TANK'S RIGHT-CLICK (0.182.0): the fire dome.
#
# The owner: "dome is pretty cool idea", "stored heat changes the color of dome
# and increases fire damage by a lot", "anything that touches the dome heats it
# up and deals damage", and of its look, "we reall need to use the same graphics
# to make the dome" - "so a fire dome". tank.gd plants one on the tank's feet;
# for SECONDS it is a dome of fire as wide as his fire ring:
#   - A MONSTER'S BULLET THAT TOUCHES IT BURNS UP - the zone's orbs
#     (BulletField's domes) and any shot a monster made (HitSource's tag) in
#     the projectiles - so whoever stands inside is safe from bullets. Each
#     heats it HEAT_PER_BULLET.
#   - A MONSTER THAT TOUCHES IT BURNS: every EDGE_EVERY each monster inside or
#     on its edge takes a ring tick of fire times the heat's edge (1 cold,
#     EDGE_MOST at full heat), and heats it HEAT_PER_TOUCH.
#   - THE HEAT (0..1) is its colour: the fire ring's own orange cold, then
#     red, white and blue at full (HEAT_COLOURS, HEAT_SHADER). It turns faster
#     the hotter it is.
#   - IT ENDS IN A BURST: fire on every monster within BURST_REACH of its
#     edge, BURST_TICKS ring ticks times 1 cold to BURST_MOST at full heat.
# THE INFERNO (`inferno`, the Dynamite's 1%, tank.gd): INFERNO_SIZE times as
# big and as long, at full heat from the start, and bullets bounce off it -
# thrown back white and harmless - rather than burning up. What they would
# have hit for goes into its burst, up to the burst's own worth again
# (ABSORB_MOST).
#
# THE LOOK. The owner: "maybe we should just do a fire laser that spins
# around the aura kind of like warrior that changes color as it heats up", and
# "we can use that to make a transparent dome appear above the laser". So:
#   - HIS FIRE RING on the floor (art/maincharacter/largeringonly.png, the six
#     frames tank.tscn's "firering" plays), at the aura's size, in the heat's
#     colour (HEAT_SHADER: as drawn while cold).
#   - LASERS fire lasers running round it, as the warrior's axes go round him
#     (axebarrier.gd), each an arc of LASER_ARC with its tail fading, a turn
#     every TURN_SECONDS cold and HOT_TURN_SECONDS at full heat - in the
#     heat's colour round a white heart.
#   - A TRANSPARENT DOME over them, rising out of the ring as it is planted:
#     glass of the heat's colour, its rim and a gleam.
# What lies behind the middle of the floor ring (the lasers' far side) is
# drawn under everybody, with the floor (FLOOR_Z); the near side and the dome
# over everybody (FRONT_Z), so whoever stands in it stands inside it. Its
# outline - half an ellipse HEIGHT of its width tall over the floor ring - is
# what bullets and monsters meet.
#
# A PICTURE OF SOMEBODY ELSE'S (`cosmetic`, remoteattacks.gd "dome") burns up
# the bullets this game draws too - their dome keeps whoever stands in it safe
# on every screen - and hurts nothing.
#
# ONE HEAT ON EVERY SCREEN (0.186.0). The owner, in a Forge party: "dome not
# changing color". A picture heated only by what touched it on this screen,
# and this screen keeps slimes to touch only round its own player - so a
# friend's dome across the island stayed orange. Now the tank's game tells
# its dome's heat ("heat", remoteattacks.gd) every TELL_EVERY while it has
# risen TELL_STEP, and once more at the burst; a picture takes only that
# (hear_heat()) and never heats itself.
#
# DOWN IN A FORGE PARTY (0.186.0): a dome whose tank has fallen
# (Player.down_in_run) burns and bursts on, and hurts nothing (_hurts()).
#
# FOUND BY THE PHYSICS, NOT BY READING EVERY MONSTER (the owner: "optimize
# ms"): one shape query an EDGE_EVERY (ChainLightning.monsters_near()); the
# bullets are measured by the field's own step, a sum each.
#
# No class_name: preload it by path.

const Targets := preload("res://src/shared/targets.gd")
const HitSource := preload("res://src/shared/hitsource.gd")
const ChainLightning := preload("res://src/projectiles/chainlightning.gd")

# THE FIRE RING'S ART: 128 px frames along the top of the sheet, played from
# the sixth back to the first at the aura's 3.5 a second; the ring's middle
# RING_MIDDLE into a frame and its half-width and half-height RING_HALF
# (auraburn.gd measures it the same).
const RING_ART := preload("res://art/maincharacter/largeringonly.png")
const FRAME := 128.0
const RING_FRAMES := 6
const RING_FPS := 3.5
const RING_MIDDLE := Vector2(64.0, 83.0)
const RING_HALF := Vector2(52.0, 30.5)
# tank.tscn's "firering" scale: the dome is the aura's size.
const AURA_SCALE := 1.45
const RADIUS := RING_HALF.x * AURA_SCALE
# How tall it stands over the floor ring, as a share of its half-width: a
# half-sphere seen from where the floor ring says the camera is.
const HEIGHT := 0.8
const LASERS := 3
const LASER_ARC := 1.5
const LASER_STEPS := 18
const TURN_SECONDS := 1.0
const HOT_TURN_SECONDS := 0.35
# The lasers' layers, outside in: [width, alpha], the last white. Added to
# what is under them (one look for every dome, _adding()), so they shine.
const LASER_LAYERS := [[14.0, 0.22], [8.0, 0.45], [4.0, 0.9], [1.6, 1.0]]
# The glass: how clear, cold and at full heat, and its rim.
const GLASS_COLD := 0.10
const GLASS_HOT := 0.2
const RIM := 0.75
const FLOOR_Z := -1
const FRONT_Z := 4
const RISE_SECONDS := 0.2

const SECONDS := 3.0
const EDGE_EVERY := 0.5
const EDGE_BAND := 8.0
const EDGE_MOST := 3.0
const BURST_TICKS := 6.0
const BURST_MOST := 5.0
const BURST_REACH := 24.0
const BURST_SECONDS := 0.35
# THE SHOCKWAVE (0.183.0) - the owner: "need a shockwave after bubble pops".
# As it bursts a wave runs out across the floor from its edge to SHOCK_REACH
# times its width over SHOCK_SECONDS, fast and then slowing: the floor under
# it bent outward (SHOCK_SHADER pushes what is drawn behind it SHOCK_BEND px)
# and a rim of the heat's colour along its front, thinning and fading, with a
# white flash as it pops (FLASH_SECONDS). Drawn on the floor, under everybody.
const SHOCK_SECONDS := 0.6
const SHOCK_REACH := 2.4
const SHOCK_BAND := 14.0
const SHOCK_BEND := 6.0
const FLASH_SECONDS := 0.12
const ABSORB_MOST := 1.0
const HEAT_PER_BULLET := 0.04
const HEAT_PER_TOUCH := 0.02
const INFERNO_SIZE := 2.0
# ONE HEAT ON EVERY SCREEN (0.186.0): how often the tank's game may tell its
# dome's heat, and by how much it must have risen; sent as 0 to 255.
const TELL_EVERY := 0.25
const TELL_STEP := 8.0 / 255.0
# The presence server's reach for an attack picture (presence.py
# ATTACK_REACH, 1000): a tank further from its dome than this tells nothing.
const TELL_REACH := 990.0
const GROUP := &"firedomes"
# How often the monsters' own shots (arrows, fire orbs) are looked for.
const SHOTS_EVERY := 0.1
# The fire ring's own orange, red, white, then blue: what the heat is, at 0,
# 1/3, 2/3 and 1.
const HEAT_COLOURS := [Color(1.0, 0.55, 0.15), Color(1.0, 0.2, 0.08), Color(1.0, 0.95, 0.85), Color(0.45, 0.75, 1.0)]
const SPARKS_MOST := 24
const SPARK_SECONDS := 0.3
const BLAST_RADIUS := 44.0

# The art in the heat's colour: as drawn while cold (`amount` 0), the heat's
# colour by the art's brightness once hot, its white cores kept white. Unshaded:
# fire gives light. The node's own colour is kept from vertex() (`tint`): in
# fragment() COLOR already holds the art, and multiplying by it again turned
# the blue green.
const HEAT_SHADER := """shader_type canvas_item;
render_mode unshaded;
uniform vec4 heat : source_color = vec4(1.0, 0.55, 0.15, 1.0);
uniform float amount = 0.0;
varying vec4 tint;
void vertex() {
	tint = COLOR;
}
void fragment() {
	vec4 art = texture(TEXTURE, UV);
	float lit = max(art.r, max(art.g, art.b));
	float core = smoothstep(0.55, 0.95, min(art.g, art.b));
	vec3 hot = mix(heat.rgb * (0.6 + 0.6 * lit), vec3(1.0), core * 0.8);
	COLOR = vec4(mix(art.rgb, hot, amount), art.a) * tint;
}
"""

# What lies behind the wave, bent: only its front is drawn (the rest
# discarded), the screen there sampled `bend` (in screen UV) further in.
const SHOCK_SHADER := """shader_type canvas_item;
render_mode unshaded;
uniform sampler2D seen : hint_screen_texture, filter_linear;
uniform float wave = 0.5;
uniform float band = 0.05;
uniform vec2 bend = vec2(0.0);
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float d = length(p);
	float on = 1.0 - smoothstep(0.0, band, abs(d - wave));
	if (on <= 0.0) {
		discard;
	}
	vec2 out_way = p / max(d, 0.0001);
	COLOR = vec4(texture(seen, SCREEN_UV - out_way * bend * on).rgb, 1.0);
}
"""

var damage: int = 0
var inferno: bool = false
var cosmetic: bool = false
var caster: Node = null
var heat: float = 0.0
# (The tank's own.) The heat last told, and when it may tell again.
var _told: float = 0.0
var _tell_left: float = 0.0
var radius: float = RADIUS
var lasts: float = SECONDS
var bullets_burnt: int = 0
var absorbed: int = 0
var touches: int = 0
var burst_hits: int = 0
var burst_hit: int = 0
var _age: float = 0.0
var _edge_left: float = 0.0
var _shots_left: float = 0.0
var _field: BulletField = null
var _slot: int = -1
var _burst_age: float = -1.0
var _look: ShaderMaterial = null
var _back: Node2D = null
var _floor: Sprite2D = null
# How far round the lasers have gone, in radians.
var _turned: float = 0.0
var _near: Node2D = null
var _far: Node2D = null
var _bend: ColorRect = null
var _rim: Node2D = null
static var _glow: CanvasItemMaterial = null
# Recent burns, [point, age], drawn as sparks.
var _sparks: Array = []


static func spawn(parent: Node, at: Vector2, hit: int, is_inferno: bool, is_cosmetic: bool, by: Node) -> Node2D:
	"""A dome planted at `at` (the floor ring's middle), hurting for `hit` a
	ring tick (none when cosmetic). Frees itself."""
	var dome: Node2D = (load("res://src/projectiles/firedome.gd") as GDScript).new()
	dome.set("damage", hit)
	dome.set("inferno", is_inferno)
	dome.set("cosmetic", is_cosmetic)
	dome.set("caster", by)
	parent.add_child(dome)
	dome.global_position = at
	dome.reset_physics_interpolation()
	dome.call("_hold_the_bullets")
	return dome


func _ready() -> void:
	name = "firedome"
	z_as_relative = false
	z_index = FRONT_Z
	if inferno:
		radius = RADIUS * INFERNO_SIZE
		lasts = SECONDS * INFERNO_SIZE
		heat = 1.0
	_told = heat
	add_to_group(&"swarm_focus")
	add_to_group(GROUP)
	_build()
	_show(0.0)


func swarm_reach() -> float:
	return radius + BURST_REACH


func size() -> Vector3:
	"""Its outline: half-width, height over the middle, depth under it."""
	return Vector3(radius, radius * HEIGHT, radius * RING_HALF.y / RING_HALF.x)


func holds(point: Vector2, grow: float = 0.0) -> bool:
	"""Whether a point is inside its outline, grown `grow` px all round."""
	var outline: Vector3 = size() + Vector3(grow, grow, grow)
	return BulletField.in_dome(point - global_position, outline)


func _hold_the_bullets() -> void:
	"""Tells the area's bullets where it stands (BulletField's domes)."""
	var zone: BulletZone = BulletZone.find(self)
	_field = zone.field if zone != null else null
	if _field != null:
		var outline: Vector3 = size()
		_slot = _field.add_dome(global_position, outline.x, outline.y, outline.z, inferno)


func _let_go_of_the_bullets() -> void:
	if _field != null and is_instance_valid(_field) and _slot >= 0:
		_take_burnt()
		_field.drop_dome(_slot)
	_slot = -1


func _exit_tree() -> void:
	_let_go_of_the_bullets()


func _physics_process(delta: float) -> void:
	advance(delta)


func advance(delta: float, pool: Variant = null) -> void:
	"""One tick: the bullets it burnt, its edge, its heat, and at the end its
	burst. The suite passes its own `pool` of monsters."""
	for spark in _sparks:
		spark[1] = float(spark[1]) + delta
	while not _sparks.is_empty() and float(_sparks[0][1]) > SPARK_SECONDS:
		_sparks.pop_front()
	queue_redraw()
	if _burst_age >= 0.0:
		_burst_age += delta
		_show(delta)
		if _burst_age >= SHOCK_SECONDS:
			queue_free()
		return
	_age += delta
	_take_burnt()
	_tell_left -= delta
	if _tell_left <= 0.0 and heat - _told >= TELL_STEP:
		_tell_heat()
	_shots_left -= delta
	if _shots_left <= 0.0:
		_shots_left = SHOTS_EVERY
		_burn_shots()
	_edge_left -= delta
	if _edge_left <= 0.0 and _age < lasts:
		_edge_left = EDGE_EVERY
		_edge(pool if pool is Array else ChainLightning.monsters_near(self, global_position, radius + EDGE_BAND))
	if _age >= lasts:
		burst(pool if pool is Array else ChainLightning.monsters_near(self, global_position, radius + BURST_REACH))
	_show(delta)


func _take_burnt() -> void:
	if _field == null or not is_instance_valid(_field) or _slot < 0:
		return
	for at in _field.take_dome(_slot):
		_burnt_one(at)
	absorbed = _field.dome_damage(_slot)


func _burnt_one(at: Vector2) -> void:
	bullets_burnt += 1
	if not cosmetic:
		heat = minf(1.0, heat + HEAT_PER_BULLET)
	if _sparks.size() >= SPARKS_MOST:
		_sparks.pop_front()
	_sparks.append([at - global_position, 0.0])


func _burn_shots() -> void:
	"""The monsters' own shots in reach - an arrow, a fire orb, a vine -
	burn up on it as the zone's orbs do."""
	if not is_inside_tree():
		return
	var holder: Node = get_tree().get_first_node_in_group(&"projectiles")
	if holder == null:
		return
	for shot in holder.get_children():
		if not (shot is Node2D) or not shot.has_meta(HitSource.HIT_META) or shot.is_queued_for_deletion():
			continue
		if not holds((shot as Node2D).global_position):
			continue
		_burnt_one((shot as Node2D).global_position)
		shot.queue_free()


func edge_multiplier() -> float:
	return lerpf(1.0, EDGE_MOST, heat)


func burst_multiplier() -> float:
	return lerpf(1.0, BURST_MOST, heat)


func _edge(pool: Array) -> void:
	"""Every monster inside or on the edge: burnt, and the dome heats."""
	var hit: int = maxi(1, roundi(float(damage) * edge_multiplier()))
	for m in pool:
		if not is_instance_valid(m) or not (m as Node).is_inside_tree():
			continue
		if not holds(Targets.body_point(m), EDGE_BAND):
			continue
		touches += 1
		if cosmetic:
			continue
		heat = minf(1.0, heat + HEAT_PER_TOUCH)
		if not _hurts() or not m.has_method("take_damage") or not Targets.can_reach(self, global_position, m):
			continue
		m.call("take_damage", hit, Element.Type.FIRE)


func burst_damage() -> int:
	"""What the burst hits for now: BURST_TICKS ring ticks by the heat, and
	the Inferno's bullets on top, up to as much again."""
	var hit: int = maxi(1, roundi(float(damage) * BURST_TICKS * burst_multiplier()))
	if inferno:
		hit += mini(absorbed, roundi(float(hit) * ABSORB_MOST))
	return hit


func burst(pool: Array) -> int:
	"""THE BURST: fire on every monster within BURST_REACH of the edge, as
	hard as the heat says. Returns how many, for the tests."""
	if _burst_age >= 0.0:
		return burst_hits
	_take_burnt()
	_let_go_of_the_bullets()
	_burst_age = 0.0
	burst_hit = burst_damage()
	if heat > _told:
		_tell_heat()
	var parent: Node = get_parent()
	if parent != null and is_inside_tree():
		Blast.spawn_grown(parent, global_position, &"dynamite", BLAST_RADIUS, not cosmetic,
			radius * 0.8 / BLAST_RADIUS)
	if cosmetic:
		return 0
	Audio.play("explosion")
	if not _hurts():
		return 0
	for m in pool:
		if not is_instance_valid(m) or not (m as Node).is_inside_tree() or not m.has_method("take_damage"):
			continue
		if not holds(Targets.body_point(m), BURST_REACH):
			continue
		if not Targets.can_reach(self, global_position, m):
			continue
		m.call("take_damage", burst_hit, Element.Type.FIRE)
		burst_hits += 1
	return burst_hits


func _hurts() -> bool:
	"""Ours, and our tank still standing (not down in a Forge party)."""
	return not cosmetic and not (is_instance_valid(caster) and caster.get("down_in_run") == true)


func _tell_heat() -> void:
	"""ONE HEAT ON EVERY SCREEN: the tank's own dome tells how hot it is."""
	_told = heat
	_tell_left = TELL_EVERY
	if cosmetic or not is_instance_valid(caster) or not (caster is Node2D) or not is_inside_tree():
		return
	var from: Vector2 = (caster as Node2D).global_position
	if from.distance_to(global_position) > TELL_REACH:
		return
	Presence.tell_attack("heat", from, global_position, 0.0, roundi(clampf(heat, 0.0, 1.0) * 255.0))


func hear_heat(told: float) -> void:
	"""(A picture.) The tank's game says how hot its dome is: never cooler
	than it was, whatever order the words come in."""
	heat = maxf(heat, clampf(told, 0.0, 1.0))


func heat_colour() -> Color:
	"""Orange, red, white, blue - by the heat."""
	var at: float = clampf(heat, 0.0, 1.0) * float(HEAT_COLOURS.size() - 1)
	var k: int = mini(int(floor(at)), HEAT_COLOURS.size() - 2)
	return (HEAT_COLOURS[k] as Color).lerp(HEAT_COLOURS[k + 1], at - float(k))


# =============================================================================
# THE LOOK: HIS FIRE RING, LASERS ROUND IT, A GLASS DOME OVER THEM
# =============================================================================

func _build() -> void:
	var shader := Shader.new()
	shader.code = HEAT_SHADER
	_look = ShaderMaterial.new()
	_look.shader = shader
	# Behind: the floor ring and the lasers' far side, under everybody.
	_back = Node2D.new()
	_back.name = "behind"
	_back.z_as_relative = false
	_back.z_index = FLOOR_Z
	add_child(_back)
	_floor = Sprite2D.new()
	_floor.texture = RING_ART
	_floor.centered = false
	_floor.region_enabled = true
	_floor.offset = -RING_MIDDLE
	_floor.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_floor.material = _look
	_back.add_child(_floor)
	_far = Node2D.new()
	_far.name = "farlasers"
	_far.material = _adding()
	_back.add_child(_far)
	_far.draw.connect(_draw_lasers.bind(_far, false))
	# The shockwave, on the floor over the ring: the floor bent, its rim
	# lit over that. Nothing until it bursts.
	var bending := Shader.new()
	bending.code = SHOCK_SHADER
	var bent := ShaderMaterial.new()
	bent.shader = bending
	_bend = ColorRect.new()
	_bend.name = "shockbend"
	_bend.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bend.material = bent
	_bend.visible = false
	_back.add_child(_bend)
	_rim = Node2D.new()
	_rim.name = "shockrim"
	_rim.material = _adding()
	_back.add_child(_rim)
	_rim.draw.connect(_draw_shock)
	# In front: the lasers' near side, over everybody (the glass is this node's
	# own drawing, under them).
	_near = Node2D.new()
	_near.name = "nearlasers"
	_near.material = _adding()
	add_child(_near)
	_near.draw.connect(_draw_lasers.bind(_near, true))


static func _adding() -> CanvasItemMaterial:
	if _glow == null:
		_glow = CanvasItemMaterial.new()
		_glow.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		_glow.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	return _glow


func _show(delta: float) -> void:
	_look.set_shader_parameter(&"heat", heat_colour())
	_look.set_shader_parameter(&"amount", clampf(heat * 3.0, 0.0, 1.0))
	var frame: int = int(_age * RING_FPS) % RING_FRAMES
	_floor.region_rect = Rect2(float(RING_FRAMES - 1 - frame) * FRAME, 0.0, FRAME, FRAME)
	var art_scale: float = radius / RING_HALF.x
	if _burst_age >= 0.0:
		# The burst: the floor ring thrown out past the edge, fading.
		var t: float = clampf(_burst_age / BURST_SECONDS, 0.0, 1.0)
		art_scale *= lerpf(1.0, (radius + BURST_REACH * 1.5) / radius, t)
		_floor.modulate.a = 1.0 - t
	_floor.scale = Vector2(art_scale, art_scale)
	_turned += TAU * delta / lerpf(TURN_SECONDS, HOT_TURN_SECONDS, heat)
	_far.queue_redraw()
	_near.queue_redraw()
	_show_shock()


func shock_reach() -> float:
	"""How far the shockwave runs out, at its widest."""
	return radius * SHOCK_REACH


func shock_front() -> float:
	"""Where the shockwave's front is now, from the middle (across: the floor
	ring's squash takes it down the screen), or -1 before it pops."""
	if _burst_age < 0.0:
		return -1.0
	var t: float = clampf(_burst_age / SHOCK_SECONDS, 0.0, 1.0)
	return lerpf(radius, shock_reach(), 1.0 - pow(1.0 - t, 2.5))


func _show_shock() -> void:
	var front: float = shock_front()
	_bend.visible = front >= 0.0 and _burst_age < SHOCK_SECONDS
	_rim.queue_redraw()
	if not _bend.visible:
		return
	var reach: float = shock_reach() + SHOCK_BAND
	var squash: float = RING_HALF.y / RING_HALF.x
	_bend.position = -Vector2(reach, reach * squash)
	_bend.size = Vector2(reach, reach * squash) * 2.0
	var fade: float = 1.0 - clampf(_burst_age / SHOCK_SECONDS, 0.0, 1.0)
	var bent: ShaderMaterial = _bend.material as ShaderMaterial
	bent.set_shader_parameter(&"wave", front / reach)
	bent.set_shader_parameter(&"band", SHOCK_BAND / reach)
	# SHOCK_BEND world px, in the screen's UV: the camera's zoom over the
	# screen's size.
	var screen: Vector2 = get_viewport_rect().size if is_inside_tree() else Vector2.ONE
	var zoom: Vector2 = get_global_transform_with_canvas().get_scale().abs() if is_inside_tree() else Vector2.ONE
	bent.set_shader_parameter(&"bend", zoom * SHOCK_BEND * fade / screen.max(Vector2.ONE))


func _draw_shock() -> void:
	"""The shockwave's rim: an ellipse on the floor at its front, the heat's
	colour round a white heart, thinner and dimmer the further it has gone."""
	var front: float = shock_front()
	if front < 0.0 or _burst_age >= SHOCK_SECONDS:
		return
	var t: float = clampf(_burst_age / SHOCK_SECONDS, 0.0, 1.0)
	var fade: float = pow(1.0 - t, 1.2)
	var hot: Color = heat_colour()
	var squash: float = RING_HALF.y / RING_HALF.x
	_rim.draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, squash))
	var thin: float = lerpf(1.0, 0.4, t)
	_rim.draw_arc(Vector2.ZERO, front, 0.0, TAU, 96, Color(hot.r, hot.g, hot.b, 0.25 * fade), 16.0 * thin)
	_rim.draw_arc(Vector2.ZERO, front, 0.0, TAU, 96, Color(hot.lightened(0.2).r, hot.lightened(0.2).g,
		hot.lightened(0.2).b, 0.7 * fade), 6.0 * thin)
	_rim.draw_arc(Vector2.ZERO, front, 0.0, TAU, 96, Color(1.0, 1.0, 1.0, fade), 2.0 * thin)
	_rim.draw_set_transform(Vector2.ZERO)


func _ring_point(turn: float, out: float = 1.0) -> Vector2:
	"""A point on the floor ring's ellipse, `turn` radians round from its
	right, `out` times as far out."""
	return Vector2(cos(turn) * radius, sin(turn) * size().z) * out


func _draw_lasers(canvas: CanvasItem, near: bool) -> void:
	"""The lasers' arcs on one side of the ring: the near side (in front of the
	middle) or the far one. Each arc its head bright and its tail fading."""
	if _burst_age >= 0.0:
		return
	var rise: float = clampf(_age / RISE_SECONDS, 0.0, 1.0)
	var hot: Color = heat_colour()
	for k in LASERS:
		var head: float = _turned + TAU * float(k) / float(LASERS)
		for n in LASER_STEPS:
			var a: float = head - LASER_ARC * float(n) / float(LASER_STEPS)
			var b: float = head - LASER_ARC * float(n + 1) / float(LASER_STEPS)
			var middle: float = (a + b) * 0.5
			if (sin(middle) > 0.0) != near:
				continue
			var fade: float = (1.0 - float(n) / float(LASER_STEPS)) * rise
			var from: Vector2 = _ring_point(a)
			var to: Vector2 = _ring_point(b)
			for layer in LASER_LAYERS.size():
				var width: float = float(LASER_LAYERS[layer][0]) * lerpf(0.6, 1.0, fade)
				var alpha: float = float(LASER_LAYERS[layer][1]) * fade
				var colour: Color = Color(1.0, 1.0, 1.0) if layer == LASER_LAYERS.size() - 1 \
					else hot.lightened(0.15 * float(layer))
				canvas.draw_line(from, to, Color(colour.r, colour.g, colour.b, alpha), width)
		# A flare at each head.
		var at: Vector2 = _ring_point(head)
		if (sin(head) > 0.0) == near:
			canvas.draw_circle(at, 6.0 * rise, Color(hot.r, hot.g, hot.b, 0.35 * rise))
			canvas.draw_circle(at, 2.5 * rise, Color(1.0, 1.0, 1.0, rise))


func _draw() -> void:
	var hot: Color = heat_colour()
	if _burst_age >= 0.0:
		# The dome thrown out and gone, with a white flash as it pops.
		var t: float = clampf(_burst_age / BURST_SECONDS, 0.0, 1.0)
		_draw_glass(hot, lerpf(1.0, (radius + BURST_REACH * 1.5) / radius, t), 1.0 - t)
		if _burst_age < FLASH_SECONDS:
			var flash: float = 1.0 - _burst_age / FLASH_SECONDS
			draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, RING_HALF.y / RING_HALF.x))
			draw_circle(Vector2.ZERO, radius * lerpf(0.9, 1.3, 1.0 - flash), Color(1.0, 1.0, 1.0, 0.55 * flash))
			draw_set_transform(Vector2.ZERO)
	else:
		_draw_glass(hot, 1.0, 1.0)
	# Sparks where bullets burnt up.
	for spark in _sparks:
		var st: float = float(spark[1]) / SPARK_SECONDS
		var sat: Vector2 = spark[0]
		var spark_size: float = lerpf(4.0, 1.0, st)
		draw_circle(sat, spark_size * 2.2, Color(hot.r, hot.g, hot.b, 0.4 * (1.0 - st)))
		draw_circle(sat, spark_size, Color(1.0, 0.97, 0.85, 1.0 - st))


func _draw_glass(hot: Color, out: float, fade: float) -> void:
	"""THE TRANSPARENT DOME: rising out of the ring over RISE_SECONDS, glass
	of the heat's colour, clearer cold, its rim and a gleam."""
	var outline: Vector3 = size() * out
	var rise: float = clampf(_age / RISE_SECONDS, 0.0, 1.0)
	var tall: float = outline.y * rise
	if tall < 1.0:
		return
	var glass := PackedVector2Array()
	var rim := PackedVector2Array()
	for n in 33:
		var a: float = PI + PI * float(n) / 32.0
		var p := Vector2(cos(a) * outline.x, sin(a) * tall)
		glass.append(p)
		rim.append(p)
	for n in range(1, 32):
		var a: float = PI * float(n) / 32.0
		glass.append(Vector2(cos(a) * outline.x, sin(a) * outline.z))
	var clear: float = lerpf(GLASS_COLD, GLASS_HOT, heat) * fade
	draw_colored_polygon(glass, Color(hot.r, hot.g, hot.b, clear))
	draw_polyline(rim, Color(hot.r, hot.g, hot.b, RIM * 0.35 * fade), 5.0)
	draw_polyline(rim, Color(hot.lightened(0.3).r, hot.lightened(0.3).g, hot.lightened(0.3).b, RIM * fade), 1.5)
	# A gleam up its left shoulder.
	var gleam := PackedVector2Array()
	for n in 9:
		var a: float = PI * 1.12 + PI * 0.3 * float(n) / 8.0
		gleam.append(Vector2(cos(a) * outline.x * 0.82, sin(a) * tall * 0.82))
	draw_polyline(gleam, Color(1.0, 1.0, 1.0, 0.45 * fade), 2.0)
