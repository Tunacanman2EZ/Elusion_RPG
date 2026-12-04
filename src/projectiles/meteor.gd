# meteor.gd - the mage's attack while a Meteorite is equipped.
#
# Spawned by mage.gd where the mage aims, in place of the stalagmite. The art is
# Ahvassa's: one cratered stone. Everything around it is here, because the owner
# asked for it to "look a little realistic in terms of the meteor crashing into
# the ground":
#
#   1. It comes in from high up and off to one side, not straight down, and it
#      speeds up as it falls. Its shadow on the ground grows and darkens under
#      it, so the landing spot is readable before anything lands.
#   2. It trails fire and smoke on the way down and turns as it comes.
#   3. On impact (Blast): a flash, a ring of air, earth and rock thrown up,
#      dust, a short camera shake, and a crater left behind.
#   4. The stone itself stays in its crater, glowing, cools to grey, and fades.
#   5. The crater burns (0.12.0, BurningCrater): flames and a glow on the
#      ground, and fire damage to whatever stands in it for a few seconds.
#   6. THE FIRE VORTEX (0.14.0). The owner: "can you add a fire vortex around
#      the meteo when it falls to really draw out that final fantasy effect".
#      Three ribbons of fire corkscrew round its path behind it and sparks
#      whirl round the stone itself (_sky, drawn in the sky with the stone);
#      and on the ground a ring of fire swirls in toward the landing spot over
#      a growing glow, flames twisting up off it, tighter and brighter as the
#      stone comes down. All of it goes out on impact, where the blast takes over.
#   7. THE PULL (0.17.0). The owner: "on the spin up of meteor can we pull
#      enemies closer to the center?", "like before the meteor falls". While
#      the stone comes down, every monster within PULL_RADIUS of where it
#      will land is drawn in toward it - slowly at first, fastest as it lands
#      - and stops PULL_STOP from the middle, so a scattered pack is gathered
#      into the hit rather than piled on one pixel. The ring of fire on the
#      ground starts at PULL_RADIUS and swirls in with them: what stands inside
#      the ring is what is pulled. A monster walking away still gets out if it
#      is quick, because its own steps are not cancelled, only added to.
#      Bosses hold their ground, and a monster another game runs is pulled on
#      that game's screen or not at all (BaseEnemy, DRAWN IN).
#      ONE METEOR IN A HUNDRED (0.17.2; one in ten at 0.17.1). The owner:
#      "meteor has 10% chance to pull enemies i think sounds better", then
#      "1% chance instead of 10". mage.gd rolls PULL_CHANCE for each
#      meteor it calls - a double cast's two roll apart - and only a meteor
#      that rolled it (`pulls`) draws anything in. You can tell which is which
#      before it lands: a pulling meteor's ring of fire starts out at the
#      pull's edge, twice as wide as an ordinary one's.
#   8. THE THREE METEORS (0.181.0). The owner: "think about what else a meteor
#      could do maybe staticly charge the ground with electricity that douse
#      chain lightning we could freeze the ground before one hits in freeze all
#      enemies near by we could catch the land on fire a bit", then "lets build
#      it all". mage.gd rolls each meteor's `element`, a third each:
#      FIRE - the crater wider (FIRE_REACH) and burning longer (FIRE_LASTS);
#      ICE - frost-blue as it falls, the warning, and on impact every monster
#      in the hit this game runs is FROZEN for ICE_FREEZE (BaseEnemy.freeze()),
#      a picture's too - each game freezes its own - with frost left on the
#      floor and no fire;
#      SHOCK - violet, and the ground left charged (chargedground.gd), zapping
#      the nearest monsters in it.
#      Each is drawn in its own colours (PALETTES): the halo, the floor's
#      glow, the ring swirling in, the ribbons and the trail.
#   9. THE GIANT METEOR (0.181.0, `giant`): the Meteorite's right-click, one in
#      a hundred (mage.gd). This stone GIANT_SCALE times the size - the hit,
#      the ring, the stone and its fire all scaled with the node - falling
#      GIANT_FALL, a fire meteor; the blast, a burst of fire, a big shake and
#      a flash of white over the screen. Its crater burns from `crater_hit`
#      (an ordinary cast), not from its own enormous hit.
#
# Damage happens once, on impact, to every enemy inside HIT_RADIUS, and pays the
# caster magic XP per enemy the way the stalagmite does. Then the fire.
#
# TWICE AS WIDE SINCE 0.12.0. The owner: "dynamite douse not feel that special
# or meteor", then "i want the meteor to be bigger yes". Its hit was 22 across
# the stalagmite's 18 - a spell with a better picture. At 44 it lands on a
# group. Nothing is knocked back: the owner, "knock back is a bad idea". The
# pull (7.) draws in before the stone lands; nothing is ever thrown out.
#
# THE TIMELINE IS ADVANCED BY advance(), which _physics_process calls with the
# frame's delta. A test calls it directly with whatever time it wants to pass,
# so the fall and the impact can be checked without waiting for them.
#
# LAYERS, the same split spelltargetcircle.gd makes: the root (which draws the
# aim ring) and the shadow lie on the floor under every enemy, and the falling
# stone draws above everything, because it is in the sky.
class_name Meteor
extends Area2D

# Whether a wall stands between this and what it would hit (0.69.1,
# src/shared/targets.gd).
const Targets := preload("res://src/shared/targets.gd")
const DescentBoons := preload("res://src/world/descent/descentboons.gd")
# Its clouds drawn with every other (fxparticles.gd, 0.174.4).
const FxEmitter := preload("res://src/shared/fxemitter.gd")
# THE THREE METEORS' ice and lightning (0.181.0).
const ChainLightning := preload("res://src/projectiles/chainlightning.gd")
const ChargedGround := preload("res://src/projectiles/chargedground.gd")

# THE THREE METEORS: what each is, its fire's reach and length, and the freeze.
const FIRE := 0
const ICE := 1
const SHOCK := 2
const KINDS := 3
const FIRE_REACH := 1.4
const FIRE_LASTS := 1.6
const ICE_FREEZE := 1.0
# Each one's colours: the halo behind the falling stone (glow), the floor
# lighting up (floor), the flames (ramp), the ring swirling in (arc, inner),
# the aim ring (aim), the stone as it falls (rock) and hot in its crater
# (hot), and the ribbons' band and core, from the stone back (band, core).
const PALETTES := {
	FIRE: {
		"glow": [Color(1.0, 0.85, 0.45), Color(1.0, 0.4, 0.1)],
		"floor": [Color(1.0, 0.6, 0.2), Color(0.7, 0.15, 0.04)],
		"ramp": [Color(1.0, 0.95, 0.6), Color(1.0, 0.65, 0.18), Color(0.85, 0.25, 0.06, 0.8), Color(0.3, 0.1, 0.05, 0.0)],
		"arc": Color(1.0, 0.55, 0.15), "inner": Color(1.0, 0.85, 0.4), "aim": Color(1.0, 0.35, 0.15, 0.45),
		"rock": Color(1.3, 1.05, 0.9), "hot": Color(1.75, 0.95, 0.6),
		"band": [Color(1.0, 0.6, 0.15), Color(1.0, 0.2, 0.03)], "core": [Color(1.0, 0.98, 0.75), Color(1.0, 0.6, 0.2)],
	},
	ICE: {
		"glow": [Color(0.85, 0.97, 1.0), Color(0.35, 0.65, 1.0)],
		"floor": [Color(0.6, 0.85, 1.0), Color(0.12, 0.35, 0.8)],
		"ramp": [Color(0.95, 1.0, 1.0), Color(0.65, 0.88, 1.0), Color(0.3, 0.6, 1.0, 0.8), Color(0.1, 0.2, 0.45, 0.0)],
		"arc": Color(0.55, 0.85, 1.0), "inner": Color(0.9, 0.97, 1.0), "aim": Color(0.55, 0.85, 1.0, 0.5),
		"rock": Color(0.85, 1.05, 1.45), "hot": Color(0.8, 1.1, 1.7),
		"band": [Color(0.6, 0.85, 1.0), Color(0.2, 0.4, 1.0)], "core": [Color(0.95, 1.0, 1.0), Color(0.55, 0.8, 1.0)],
	},
	SHOCK: {
		"glow": [Color(1.0, 1.0, 0.85), Color(0.6, 0.5, 1.0)],
		"floor": [Color(0.75, 0.7, 1.0), Color(0.3, 0.2, 0.85)],
		"ramp": [Color(1.0, 1.0, 0.9), Color(0.8, 0.75, 1.0), Color(0.5, 0.4, 1.0, 0.8), Color(0.15, 0.1, 0.35, 0.0)],
		"arc": Color(0.75, 0.65, 1.0), "inner": Color(1.0, 1.0, 0.8), "aim": Color(0.75, 0.65, 1.0, 0.5),
		"rock": Color(1.15, 1.1, 1.45), "hot": Color(1.3, 1.2, 1.7),
		"band": [Color(0.8, 0.7, 1.0), Color(0.4, 0.25, 1.0)], "core": [Color(1.0, 1.0, 0.9), Color(0.75, 0.65, 1.0)],
	},
}

# THE GIANT METEOR: how much bigger, how long it falls, where in the sky it
# starts (a share of START_OFFSET, so the stone, three times as big, is on
# screen for more of its fall), the shake and the flash.
const GIANT_SCALE := 3.0
const GIANT_FALL := 1.15
const GIANT_START := 0.55
const GIANT_SHAKE := 7.0
const GIANT_SHAKE_SECONDS := 0.6
const GIANT_FLASH := 0.55
# Its hit goes out from the middle over GIANT_WAVE, nearest first - a shock
# wave to see, and a crowd of a hundred and more struck over a dozen ticks
# rather than in one (zz kitbench: a 49 ms frame at 3,000 slimes in one).
const GIANT_WAVE := 0.15
static var _ramps: Dictionary = {}


# How long the fall takes, from entering the screen to hitting the ground.
const FALL_SECONDS := 0.55

# Where the stone starts, relative to where it lands: up and to the left, so it
# comes in at an angle. Not straight above, which reads as a dropped rock rather
# than a meteor.
const START_OFFSET := Vector2(-60.0, -150.0)

# The hit. MATCHED to the CollisionShape2D in meteor.tscn and to the crater: a
# ring that under- or over-sold the area would be the stalagmite's old mistake
# (see circle_radius there). The stalagmite's is 18; the meteor's is the size
# of its own crater, and of the fire it leaves.
const HIT_RADIUS := 44.0

# After impact: how long the stone glows in its crater, then how long it takes
# to fade.
const COOL_SECONDS := 1.2
const FADE_SECONDS := 0.8

# Magic XP per enemy hit - the stalagmite's number, so changing weapon does not
# change how magic trains.
const MAGIC_XP_ON_HIT := 5

# THE FIRE VORTEX: how far the ribbons swing out from the stone's path, how
# far back up the path they reach, how many there are and how many points each
# is drawn through, and how fast the whole thing turns.
const VORTEX_RADIUS := 14.0
const VORTEX_LENGTH := 64.0
const VORTEX_STRANDS := 3
const VORTEX_POINTS := 24
const VORTEX_TURNS_PER_SECOND := 3.0
# The ground's ring of fire starts this far out (times HIT_RADIUS) and has
# swirled in to the inner figure by the time the stone lands. A meteor that
# pulls starts its ring at the pull's edge, PULL_SWIRL_FROM, so the ring is the
# pull and a player can see which meteor it is.
const SWIRL_FROM := 1.25
const PULL_SWIRL_FROM := 2.0
const SWIRL_TO := 0.55
# How many times the ring of fire narrows and quickens on the way down.
const SWIRL_STEPS := 16.0

# THE PULL: the chance a meteor has it (rolled by mage.gd as each is called),
# how far out it reaches (twice the hit), how close to the middle it
# brings a monster, and how fast, in world pixels a second - PULL_START of
# PULL_SPEED at the top of the fall, all of it as the stone lands. Over the
# 0.55 s fall that is about 60 px for a monster standing still: one at the
# edge of the pull ends up well inside the hit.
const PULL_CHANCE := 0.01
const PULL_RADIUS := 88.0
const PULL_STOP := 14.0
const PULL_SPEED := 150.0
const PULL_START := 0.4
# The most monsters one meteor looks at in a tick.
const PULL_MAX := 64
# How often it pulls: sixty times a second, not on every physics tick (180).
# Moving a packed crowd through the physics engine is the costly part - about
# 25 us a monster - and a step a third as often, three times as long, looks the
# same with the movement smoothed between ticks.
const PULL_EVERY := 1.0 / 60.0

# Set by mage.gd before the meteor enters the tree.
# A PICTURE OF SOMEBODY ELSE'S (0.19.0). With `cosmetic` set, this is a copy of
# an attack another player made, drawn on this screen from the presence
# server's word (remoteattacks.gd): it flies, spins, falls and burns exactly as
# theirs does, and it touches nothing - no hit, no XP, no camera shake, and
# nothing set off or pulled. The monsters are the area's leader's and every
# hit still travels as a hit; this is only what the owner asked to see: "i
# could not see their attacks but they could see mine".
var cosmetic: bool = false
# How long it falls: FALL_SECONDS, halved by a Descent run's Comet (0.124.0) -
# read as it is made, so a run's end leaves one already falling as it was.
var fall_seconds: float = FALL_SECONDS * DescentBoons.meteor_fall_scale()
var explosion_damage: int = 0
var caster: Node = null
# Whether this one pulls (PULL_CHANCE, rolled by mage.gd). Read when the vortex
# is built, so it is set before the meteor enters the tree.
var pulls: bool = false
# THE THREE METEORS: FIRE, ICE or SHOCK, and THE GIANT METEOR - both set
# before the meteor enters the tree, which builds it in their colours and size.
var element: int = FIRE
var giant: bool = false
# The hit its crater burns from (and the charged ground zaps from); 0 is its
# own hit. The giant's is an ordinary cast's.
var crater_hit: int = 0
# Where the stone starts, from where it lands (START_OFFSET, or the giant's).
var _start: Vector2 = START_OFFSET
# THE GIANT METEOR's hit still going out: [distance, monster], nearest first.
var _wave: Array = []
var _wave_age: float = 0.0

# The second meteor of a double cast waits this long before it starts to fall,
# so the two land one after the other instead of as one bigger bang.
var delay: float = 0.0

var landed: bool = false
var _age: float = 0.0
var _hits: int = 0
# Every monster the vortex has drawn in, by instance id, for the tests.
var _pulled: Dictionary = {}
var _pull_query: PhysicsShapeQueryParameters2D = null
var _pull_owed: float = 0.0
# How far down the fall is (0 at the top, 1 landed), for the vortex.
var _fallen: float = 0.0

# THE FIRE VORTEX's pieces, built in code like BurningCrater's: the ribbons in
# the sky with the stone, the sparks whirling round it, and the flames
# twisting up off the ring on the ground.
var _sky: Node2D = null
var _whirl: FxEmitter = null
var _swirl: FxEmitter = null
var _floor_glow: Sprite2D = null
var _gliding: bool = false
var _swirl_step: float = -1.0

@onready var rock: Sprite2D = $rock
@onready var shadow: Sprite2D = $shadow
@onready var glow: Sprite2D = $glow
# The trails are the rock's siblings, not its children: the rock turns as it
# falls, and an emitter riding on it would spray in a spiral.
@onready var trail: FxEmitter = $trail
@onready var smoke_trail: FxEmitter = $smoketrail


func _ready() -> void:
	z_as_relative = false
	z_index = -1
	if giant:
		element = FIRE
		pulls = false
		scale = Vector2.ONE * GIANT_SCALE
		fall_seconds = GIANT_FALL * DescentBoons.meteor_fall_scale()
		_start = START_OFFSET * GIANT_START
	rock.z_as_relative = false
	rock.z_index = 6
	rock.position = _start
	# At the landing spot, gliding down to it from the sky once the fall
	# starts (_start_glides()).
	for emitter in [trail, smoke_trail]:
		emitter.z_as_relative = false
		emitter.z_index = 5
		emitter.relayer()
	rock.visible = false
	shadow.visible = false
	glow.visible = false
	glow.z_as_relative = false
	glow.z_index = 5
	glow.position = _start
	var colours: Dictionary = palette()
	glow.texture = Blast.disc_texture(14, colours["glow"][0], colours["glow"][1])
	trail.emitting = false
	smoke_trail.emitting = false
	# Ice's and lightning's trail in their own colours; fire's is the scene's.
	if element != FIRE:
		trail.color_ramp = element_ramp(element)
	_build_vortex()
	if cosmetic:
		RemoteAttacks.go_quiet(self)
	# The Endless's swarm puts stand-ins where it falls (swarm.gd, 0.94.1).
	add_to_group(&"swarm_focus")
	queue_redraw()


func swarm_reach() -> float:
	return hit_reach()


func hit_reach() -> float:
	"""How far the hit reaches in the world: HIT_RADIUS, the giant's scaled."""
	return HIT_RADIUS * (GIANT_SCALE if giant else 1.0)


func palette() -> Dictionary:
	"""This meteor's colours (PALETTES)."""
	return PALETTES.get(element, PALETTES[FIRE])


static func element_ramp(kind: int) -> Gradient:
	"""A meteor's flames, one Gradient for every meteor of its kind - a cloud
	with a ramp of its own is a row of its own on the card (fxparticles.gd)."""
	if not _ramps.has(kind):
		var ramp := Gradient.new()
		ramp.offsets = PackedFloat32Array([0.0, 0.3, 0.7, 1.0])
		ramp.colors = PackedColorArray((PALETTES.get(kind, PALETTES[FIRE]) as Dictionary)["ramp"])
		_ramps[kind] = ramp
	return _ramps[kind]


func _build_vortex() -> void:
	# The ribbons: a bare Node2D in the sky layer that draws through _draw_sky().
	_sky = Node2D.new()
	_sky.name = "vortex"
	_sky.z_as_relative = false
	_sky.z_index = 6
	_sky.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_sky.visible = false
	_sky.draw.connect(_draw_sky)
	add_child(_sky)
	# Sparks whirling round the stone, carried down with it.
	_whirl = _fire_emitter("whirl", 36, 0.35, VORTEX_RADIUS, 2.5, 3.5, Vector2.ZERO, 6)
	_whirl.local_coords = true
	_whirl.scale_amount_min = 2.0
	_whirl.scale_amount_max = 3.0
	# The ground lighting up where it will land, under the ring of fire.
	_floor_glow = Sprite2D.new()
	_floor_glow.name = "floorglow"
	var colours: Dictionary = palette()
	_floor_glow.texture = Blast.disc_texture(int(HIT_RADIUS * 0.9), colours["floor"][0], colours["floor"][1])
	_floor_glow.scale = Vector2(1.0, 0.7)
	_floor_glow.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var light := CanvasItemMaterial.new()
	light.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_floor_glow.material = light
	_floor_glow.modulate.a = 0.0
	_floor_glow.visible = false
	add_child(_floor_glow)
	# Flames twisting up off the ring of fire on the ground.
	_swirl = _fire_emitter("swirl", 64 if pulls else 48, 0.5, HIT_RADIUS * swirl_from(), 1.2, 1.8, Vector2(0, -60), 4)
	_swirl.local_coords = true
	_swirl.scale = Vector2(1.0, 0.7)
	_swirl.scale_amount_min = 1.5
	_swirl.scale_amount_max = 2.5


func _fire_emitter(id: String, amount: int, lifetime: float, radius: float, orbit_min: float, orbit_max: float,
		pull: Vector2, z: int) -> FxEmitter:
	# Squares of fire on a circle, turning round its middle: the crater's fire
	# colours (burningcrater.gd), whole pixels.
	var p := FxEmitter.new()
	p.name = id
	p.amount = amount
	p.lifetime = lifetime
	p.emitting = false
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE_SURFACE
	p.emission_sphere_radius = radius
	p.direction = Vector2(0, -1)
	p.spread = 180.0
	p.gravity = pull
	p.initial_velocity_min = 0.0
	p.initial_velocity_max = 6.0
	p.orbit_velocity_min = orbit_min
	p.orbit_velocity_max = orbit_max
	p.scale_amount_min = 1.0
	p.scale_amount_max = 2.0
	# The fire's colours (burningcrater.gd), or ice's or lightning's.
	p.color_ramp = element_ramp(element)
	p.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	p.z_as_relative = false
	p.z_index = z
	add_child(p)
	return p


func _physics_process(delta: float) -> void:
	advance(delta)


func advance(delta: float) -> void:
	_age += delta
	var falling: float = _age - delay
	if falling < 0.0:
		return

	if not landed:
		_fall(clampf(falling / fall_seconds, 0.0, 1.0), delta)
		if falling >= fall_seconds:
			_impact()
		return

	if not _wave.is_empty():
		_roll_wave(delta)
	_cool(falling - fall_seconds)


func _fall(t: float, delta: float) -> void:
	rock.visible = true
	shadow.visible = true
	trail.emitting = true
	smoke_trail.emitting = true
	if not _gliding:
		_start_glides(t * fall_seconds)
	# t*t: slow at the top of the screen, fastest as it lands.
	rock.position = _start.lerp(Vector2.ZERO, t * t).round()
	rock.rotation += delta * 4.0
	rock.scale = Vector2.ONE * lerpf(0.8, 1.0, t)
	# Warm while it falls, with a burning halo behind it; _cool() brings it
	# back to the stone's own grey.
	rock.modulate = palette()["rock"]
	glow.visible = true
	glow.position = rock.position
	glow.modulate.a = 0.55 + 0.25 * sin(_age * 40.0)
	# The shadow grows a whole pixel at a time - see Blast.shadow_texture().
	var rx: int = int(lerpf(3.0, 10.0, t))
	shadow.texture = Blast.shadow_texture(rx, maxi(1, int(rx * 0.55)))
	shadow.modulate.a = lerpf(0.35, 1.0, t)
	# THE FIRE VORTEX: round the stone, and swirling in on the ground.
	_fallen = t
	if _sky != null:
		_sky.visible = true
		_sky.queue_redraw()
	if _whirl != null:
		_whirl.emitting = true
	if _swirl != null:
		_swirl.emitting = true
		# In SWIRL_STEPS, not every tick: a cloud's numbers changed are a new
		# row on the card (fxparticles.gd), and every meteor shares these.
		var step: float = floorf(t * SWIRL_STEPS) / SWIRL_STEPS
		if step != _swirl_step:
			_swirl_step = step
			_swirl.emission_sphere_radius = HIT_RADIUS * lerpf(swirl_from(), SWIRL_TO, step)
			_swirl.orbit_velocity_min = lerpf(1.2, 2.4, step)
			_swirl.orbit_velocity_max = lerpf(1.8, 3.2, step)
	if _floor_glow != null:
		_floor_glow.visible = true
		_floor_glow.modulate.a = lerpf(0.08, 0.5, t)
	# A picture pulls nothing: its ring of fire is drawn at the pull's size
	# (swirl_from()), and the monsters are left where they are.
	if pulls and not cosmetic:
		_pull(t, delta)
	queue_redraw()


func _start_glides(already: float) -> void:
	"""THE TRAILS AND THE SPARKS GO DOWN WITH THE STONE, worked out on the card
	(0.174.4): from the sky to the landing spot over the fall, t*t as the
	stone does - so the fire left behind lies exactly along its path, and
	nothing is written while it falls."""
	_gliding = true
	for emitter in [trail, smoke_trail, _whirl]:
		if emitter != null:
			emitter.position = Vector2.ZERO
			emitter.glide(_start, fall_seconds, 2.0, already)


func _pull(t: float, delta: float) -> void:
	# THE PULL: everything inside PULL_RADIUS, a step toward the landing spot.
	# Found by a physics query on the enemies layer (the hit's own mask), so a
	# meteor looks only at what is near it, however full the area is.
	if not is_inside_tree():
		return
	_pull_owed += delta
	if _pull_owed < PULL_EVERY - 0.0001:
		return
	var owed: float = _pull_owed
	_pull_owed = 0.0
	if _pull_query == null:
		var reach := CircleShape2D.new()
		reach.radius = PULL_RADIUS
		_pull_query = PhysicsShapeQueryParameters2D.new()
		_pull_query.shape = reach
		_pull_query.collision_mask = collision_mask
		_pull_query.collide_with_bodies = true
		# Not areas: the bodies are the monsters, one each. (The bush mage's
		# stray attack boxes on the enemies layer, the reason this said so,
		# are gone since 0.69.1.)
		_pull_query.collide_with_areas = false
	_pull_query.transform = Transform2D(0.0, global_position)
	var step: float = PULL_SPEED * lerpf(PULL_START, 1.0, t) * owed
	for found in get_world_2d().direct_space_state.intersect_shape(_pull_query, PULL_MAX):
		var body: Object = found.get("collider")
		if not (body is Node2D) or not (body as Node).is_in_group("enemies") or not body.has_method("pull_toward"):
			continue
		if not body.call("can_be_pulled"):
			continue
		# A WALL BETWEEN IS NOT ASKED ABOUT HERE (0.69.1): the pull hurts
		# nothing, and a monster behind a wall slides along it as it would
		# walking. Only the hit asks (_apply_damage(), Targets).
		var far: float = (body as Node2D).global_position.distance_to(global_position)
		if far <= PULL_STOP or far > PULL_RADIUS:
			continue
		body.call("pull_toward", global_position, minf(step, far - PULL_STOP))
		_pulled[body.get_instance_id()] = true


static func rolls_pull(roll: float) -> bool:
	"""Whether a roll of randf() gives a meteor the pull: PULL_CHANCE of them."""
	return roll < PULL_CHANCE


func swirl_from() -> float:
	"""Where this meteor's ring of fire starts, times HIT_RADIUS: the pull's
	edge for one that pulls, the ordinary ring for one that does not."""
	return PULL_SWIRL_FROM if pulls else SWIRL_FROM


func pulled_count() -> int:
	"""How many monsters the vortex has drawn in, for the tests."""
	return _pulled.size()


func _impact() -> void:
	landed = true
	rock.position = Vector2.ZERO
	rock.rotation = 0.0
	rock.scale = Vector2.ONE * 0.85
	# Into its crater: on the floor now, under anyone who walks over it.
	rock.z_index = -1
	shadow.visible = false
	glow.visible = false
	trail.emitting = false
	smoke_trail.emitting = false
	_vortex_out()
	queue_redraw()
	if cosmetic:
		Audio.play_at("meteor_impact", global_position)
	else:
		Audio.play("meteor_impact")
		if giant:
			_start_wave()
		else:
			_hits = _apply_damage()
	var parent: Node = get_parent()
	# Its own blast: fire, or ice and mist (frost left on the floor), or
	# violet sparks (blast.gd).
	var blown: StringName = &"meteor"
	if not giant and element == ICE:
		blown = &"frostmeteor"
	elif not giant and element == SHOCK:
		blown = &"shockmeteor"
	Blast.spawn_grown(parent, global_position, blown, HIT_RADIUS, not cosmetic, GIANT_SCALE if giant else 1.0)
	var burns_from: int = crater_hit if crater_hit > 0 else explosion_damage
	if giant:
		_giant_impact()
	elif element == ICE:
		# THE ICE METEOR: everything in the hit frozen, by whichever game
		# runs it.
		freeze_round()
		return
	elif element == SHOCK:
		# THE LIGHTNING METEOR: the ground left charged.
		ChargedGround.spawn(parent, global_position, burns_from, cosmetic, caster)
		return
	# The fire, beside the meteor rather than under it: the stone fades in two
	# seconds and the crater burns a little longer. A fire meteor's wider and
	# longer (THE THREE METEORS); the giant's as wide as its hit.
	var crater: BurningCrater = BurningCrater.spawn(parent, global_position, burns_from,
		HIT_RADIUS if giant else HIT_RADIUS * FIRE_REACH, caster)
	crater.cosmetic = cosmetic
	if giant:
		# An ordinary crater, scaled: its glow is the one already drawn, not
		# one three times the size drawn a pixel at a time as it lands.
		crater.scale = Vector2.ONE * GIANT_SCALE
		crater.reset_physics_interpolation()
	else:
		crater.lasts *= FIRE_LASTS


func freeze_round() -> int:
	"""THE ICE METEOR's freeze: every monster in the hit, not past a wall,
	FROZEN for ICE_FREEZE - asked of the physics, so a picture freezes the
	monsters its own game runs too. Returns how many, for the tests."""
	var frozen: int = 0
	for monster in ChainLightning.monsters_near(self, global_position, hit_reach()):
		if not monster.has_method("freeze") or not Targets.can_reach(self, global_position, monster):
			continue
		monster.call("freeze", ICE_FREEZE)
		frozen += 1
	return frozen


func _giant_impact() -> void:
	"""THE GIANT METEOR lands: a burst of fire over the blast, and for the
	mage who called it a big shake and the screen flashing white."""
	Blast.spawn_grown(get_parent(), global_position, &"dynamite", HIT_RADIUS * 0.6, false, GIANT_SCALE)
	if cosmetic or caster == null or not is_instance_valid(caster):
		return
	if caster.has_method("shake_camera"):
		caster.call("shake_camera", GIANT_SHAKE, GIANT_SHAKE_SECONDS)
	var layer := CanvasLayer.new()
	layer.name = "giantflash"
	layer.layer = 40
	var white := ColorRect.new()
	white.color = Color(1.0, 0.97, 0.9, GIANT_FLASH)
	white.mouse_filter = Control.MOUSE_FILTER_IGNORE
	white.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(white)
	get_parent().add_child(layer)
	var fade := white.create_tween()
	fade.tween_property(white, "color:a", 0.0, 0.4)
	fade.tween_callback(layer.queue_free)


func _apply_damage() -> int:
	# Every enemy inside the hit, once. Returns how many, for the tests.
	var hit := 0
	for body in _in_the_hit():
		_strike(body)
		hit += 1
	return hit


func _in_the_hit() -> Array:
	"""Every enemy inside the hit that can be struck, once each."""
	var found: Array = []
	for body in Targets.touching(self):  # bodies and hurtboxes, once (0.93.1)
		if not body.is_in_group("enemies") or not body.has_method("take_damage"):
			continue
		# Not past a wall from where it came down (0.69.1, Targets).
		if not Targets.can_reach(self, global_position, body):
			continue
		found.append(body)
	return found


func _strike(body: Node) -> void:
	body.take_damage(explosion_damage)
	if caster != null and is_instance_valid(caster) and caster.has_method("gain_magic_xp"):
		caster.gain_magic_xp(MAGIC_XP_ON_HIT)


func _start_wave() -> void:
	"""THE GIANT METEOR's hit, set going: everything in it, nearest first."""
	_wave.clear()
	_wave_age = 0.0
	for body in _in_the_hit():
		_wave.append([Targets.body_point(body as Node2D).distance_to(global_position), body])
	_wave.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	_roll_wave(0.0)


func _roll_wave(delta: float) -> void:
	"""One tick of the wave: everything it has reached by now, struck."""
	_wave_age += delta
	var reach: float = hit_reach() * clampf(_wave_age / GIANT_WAVE, 0.0, 1.0)
	while not _wave.is_empty() and float(_wave[0][0]) <= reach:
		var body: Variant = _wave.pop_front()[1]
		if is_instance_valid(body) and (body as Node).is_inside_tree():
			_strike(body as Node)
			_hits += 1


func _cool(since: float) -> void:
	# Glowing, then grey, then gone.
	var heat: float = clampf(1.0 - since / COOL_SECONDS, 0.0, 1.0)
	var glowing: Color = Color.WHITE.lerp(palette()["hot"], heat)
	glowing.a = 1.0 - clampf((since - COOL_SECONDS) / FADE_SECONDS, 0.0, 1.0)
	rock.modulate = glowing
	if since >= COOL_SECONDS + FADE_SECONDS:
		queue_free()


func hit_count() -> int:
	return _hits


func vortex_burning() -> bool:
	"""TRUE while the fire vortex is up: from the start of the fall to the
	impact. For the tests."""
	return _sky != null and _sky.visible and _whirl != null and _whirl.emitting and _swirl != null and _swirl.emitting \
		and _floor_glow != null and _floor_glow.visible


func _vortex_out() -> void:
	if _sky != null:
		_sky.visible = false
	if _whirl != null:
		_whirl.emitting = false
	if _swirl != null:
		_swirl.emitting = false
	if _floor_glow != null:
		_floor_glow.visible = false


func _draw() -> void:
	# The aim ring, the stalagmite's colour but fainter: the shadow already
	# says where it will land, and this says how far the hit reaches. Gone on
	# impact, when the crater says it instead.
	if landed:
		return
	var colours: Dictionary = palette()
	draw_arc(Vector2.ZERO, HIT_RADIUS, 0.0, TAU, 40, colours["aim"], 1.0, false)
	if _age - delay < 0.0:
		return
	# THE RING OF FIRE on the ground: three arcs turning round the landing
	# spot and swirling in toward it, longer and brighter as the stone comes.
	# Squashed to the floor, as the crater's glow is.
	var t: float = _fallen
	var r: float = HIT_RADIUS * lerpf(swirl_from(), SWIRL_TO, t)
	var turn: float = _age * TAU * VORTEX_TURNS_PER_SECOND * lerpf(0.6, 1.4, t)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.7))
	for i in 3:
		var from: float = turn + TAU * i / 3.0
		var span: float = lerpf(0.6, 1.5, t)
		draw_arc(Vector2.ZERO, r, from, from + span, 14, Color(colours["arc"], lerpf(0.3, 0.85, t)), 3.0, false)
		draw_arc(Vector2.ZERO, r * 0.7, from + 0.9, from + 0.9 + span * 0.8, 12,
			Color(colours["inner"], lerpf(0.2, 0.7, t)), 1.0, false)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_sky() -> void:
	# THE RIBBONS: VORTEX_STRANDS strands of fire corkscrewing round the
	# stone's path, from the stone back up the way it came - white-hot at the
	# stone, red and thinning behind it - each a broad orange band with a
	# bright core. Drawn on _sky, which is in the sky layer with the stone, so
	# it is over everything the way the stone is.
	if landed or rock == null:
		return
	var at: Vector2 = rock.position
	var back: Vector2 = (_start - Vector2.ZERO).normalized()
	var colours: Dictionary = palette()
	var band_from: Color = colours["band"][0]
	var band_to: Color = colours["band"][1]
	var core_from: Color = colours["core"][0]
	var core_to: Color = colours["core"][1]
	var side: Vector2 = back.orthogonal()
	var spin: float = _age * TAU * VORTEX_TURNS_PER_SECOND
	for strand in VORTEX_STRANDS:
		var points := PackedVector2Array()
		var band := PackedColorArray()
		var core := PackedColorArray()
		for k in VORTEX_POINTS:
			var f: float = float(k) / float(VORTEX_POINTS - 1)
			var phase: float = spin + f * TAU * 1.5 + TAU * strand / VORTEX_STRANDS
			# Wide at the stone, closing behind it, like a funnel.
			var swing: float = VORTEX_RADIUS * lerpf(1.0, 0.3, f)
			var p: Vector2 = at + back * (f * VORTEX_LENGTH) + side * sin(phase) * swing
			points.append(p.round())
			band.append(Color(band_from.lerp(band_to, f), lerpf(0.85, 0.0, f)))
			core.append(Color(core_from.lerp(core_to, f), lerpf(1.0, 0.0, f)))
		_sky.draw_polyline_colors(points, band, 3.0, false)
		_sky.draw_polyline_colors(points, core, 1.0, false)
