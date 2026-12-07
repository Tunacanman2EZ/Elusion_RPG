# remoteattacks.gd - another player's attacks, drawn on this screen (0.19.0).
#
# The owner, after his first game with somebody else: "i could not see their
# attacks but they could see mine". A swing was always seen - it is the body's
# own animation, and the presence server has carried that since 0.5. But a
# meteor, a thrown axe, a stick of dynamite, a slash wave or a healer's orb is a
# thing out in the world, and nothing carried those: he saw the student's body
# go through the motions and nothing come of it.
#
# Now the game that makes one tells the presence server (Presence.tell_attack(),
# the wire in presence.py's header), and every other game in the area spawns a
# PICTURE of it here: the very scene the attacker's game spawned, with
# `cosmetic` set, so it flies, spins, falls, blows up and burns exactly as
# theirs does and touches nothing. Each projectile script says what that leaves
# out - the hit, the XP, the camera shake, a pull, a chain - under "A PICTURE OF
# SOMEBODY ELSE'S".
#
# WHY A PICTURE CANNOT HURT ANYTHING, and must not. The monsters belong to the
# area's leader (monstersync.gd). The attacker's game already sends its real
# hits as hits ("h") and its kills to the API, and is paid for them there. A
# copy that hit as well would hit twice - on the leader's screen it would be
# the leader's game doing the damage, with the attacker's numbers.
#
# WHEN. Each attack carries the attacker's clock, and remoteplayer.gd plays it
# when its picture of that player reaches the same moment - so the meteor falls
# as their body finishes the cast, not a fifth of a second before it.
#
# WHAT IT USES FROM THE CLASS. The scenes are the ones the class scripts load
# (the suite holds them to it); the healer's orb, its speed and its tint, and
# the mage's stalagmite, are read from the class scene's own settings, once.
class_name RemoteAttacks
extends RefCounted

# Whether a picture would start past a wall (0.70.0, src/shared/targets.gd).
const Targets := preload("res://src/shared/targets.gd")

# The kinds, as presence.py ATTACK_KINDS has them.
const KINDS: Array = ["slash", "axe", "recall", "stalag", "meteor", "dyn", "orb", "heal", "laser", "ring", "chain", "dome",
	"heat"]
# What `flags` carries.
const FLAG_PULL := 1      # a meteor that pulls (meteor.gd, THE PULL)
const FLAG_WIDE := 2      # a wide axe (spinningaxe.gd, THE ROLL)
const FLAG_BLOODY := 4    # a bloody one
const FLAG_FAN := 8       # a healer's orb with its fan beside it (healer.gd, THE FAN)
const FLAG_DOUBLE := 16   # a healer's orb that doubled - gold (healer.gd, THE DOUBLE)
const FLAG_FINISHER := 32 # a warrior's third-swing wave - gold and bigger (warrior.gd, THE FINISHER)
const FLAG_SWORD_FAN := 64 # a warrior's swing that flung its crypt orbs (warrior.gd, THE SWORD FAN, 0.39.0)
const FLAG_CRITICAL := 128 # a mage's critical spike - it shatters wider (mage.gd, THE CRITICAL SPIKE, 0.71.0)
# On a heal (0.180.0, healaura.gd THE GOLD STAFF'S ROLLS) FLAG_DOUBLE is a
# doubled aura, gold, and this one an aura that came down on the whole party.
# Each kind reads its own flags, so it shares the meteor's pull's bit.
const FLAG_PARTY := 1
# THE MAGE'S KIT (0.181.0, mage.gd), each kind reading its own the same way:
# on a "meteor", the giant (FLAG_GIANT) and the ice and lightning meteors
# (none of the two is fire); on a "stalag", the ice lance (its spikes from
# the mage toward the target) and the circle lasers (at the target); on a
# "chain", the Meteorite's rain.
const FLAG_GIANT := 2
const FLAG_ICE := 4
const FLAG_SHOCK := 8
const FLAG_LANCE := 1
const FLAG_LASERS := 2
const FLAG_RAIN := 1
# THE TANK'S FIRE DOME (0.182.0, tank.gd): on a "dome", the Inferno and the
# sticks round its edge (those arrive as "dyn" pictures of their own).
const FLAG_INFERNO := 1
const FLAG_STICKS := 2
# AND HOW HOT IT IS NOW (0.186.0, firedome.gd ONE HEAT ON EVERY SCREEN): a
# "heat" from the tank (origin) to its dome (target), 0 to 255 in the flags.
# The picture of theirs within HEAT_SLACK of the target takes it.
const HEAT_SLACK := 2.0
const DOME_PATH := "res://src/projectiles/firedome.gd"
const MAGE_PATH := "res://src/characters/mage.gd"
const LASERS_PATH := "res://src/projectiles/circlelasers.gd"
const CHAIN_PATH := "res://src/projectiles/chainlightning.gd"
# The scenes warrior.gd, mage.gd and tank.gd preload. Loaded when first needed
# rather than preloaded: the projectile scripts call go_quiet() below, and a
# preload here would make each scene part of the script that loads it.
const SLASHWAVE_PATH := "res://scene/projectiles/slashwave.tscn"
const SPINNING_AXE_PATH := "res://scene/projectiles/spinningaxe.tscn"
# Where a body with no `axe` of its own keeps the axe picture it has out.
const PICTURE_AXE := &"picture_axe"
const METEOR_PATH := "res://scene/projectiles/meteor.tscn"
const DYNAMITE_PATH := "res://scene/projectiles/dynamite.tscn"
# How far ahead of a slash wave or an orb its aim point is put on the wire:
# only the direction is read.
const AIM_AHEAD := 100.0

# The healer's script, for its fan's ways (THE FAN). Loaded, not preloaded,
# for the reason the scene paths above give.
const HEALER_PATH := "res://src/characters/healer.gd"
const LASER_PATH := "res://src/characters/healerlaser.gd"
# And the warrior's, for its crypt orbs (THE SWORD FAN, THE FINISHER).
const WARRIOR_PATH := "res://src/characters/warrior.gd"
# The warrior's axe barrier (0.179.0): "ring" with flag 1 up, 0 away.
const BARRIER_PATH := "res://src/projectiles/axebarrier.gd"
static var _scenes: Dictionary = {}
static var _class_settings: Dictionary = {}


static func shown() -> bool:
	"""OTHER PLAYERS' ATTACKS (0.40.1, Options, "Other players' attacks"). The
	owner: "we need a switch to allow the sight of player attacks that are not
	their own". On by default. Off, nothing here is drawn - no wave, axe,
	spell, stick or orb, and remoteplayer.gd lights no aura - but a healer's
	aura still heals you, unseen (_heal())."""
	return bool(Settings.get_value("others_attacks"))


static func go_quiet(area: Area2D) -> void:
	"""A picture's Area2D: it watches nothing and nothing sees it. Deferred, as
	this may run inside a physics callback; the picture's own guards keep the
	frame before it from doing anything."""
	area.set_deferred("monitoring", false)
	area.set_deferred("monitorable", false)
	area.set_deferred("collision_layer", 0)


static func flags_for_axe(wide: bool, bloody: bool) -> int:
	return (FLAG_WIDE if wide else 0) | (FLAG_BLOODY if bloody else 0)


static func meteor_flags(element: int, giant: bool) -> int:
	"""A meteor's kind on the wire (meteor.gd FIRE, ICE, SHOCK; the giant)."""
	return (FLAG_GIANT if giant else 0) | (FLAG_ICE if element == Meteor.ICE else 0) \
		| (FLAG_SHOCK if element == Meteor.SHOCK else 0)


static func meteor_element(flags: int) -> int:
	if flags & FLAG_ICE != 0:
		return Meteor.ICE
	if flags & FLAG_SHOCK != 0:
		return Meteor.SHOCK
	return Meteor.FIRE


static func fire(body: Node2D, attack: Array) -> Array:
	"""Spawns the picture of one attack - [kind, ts, ox, oy, tx, ty, delay ms,
	flags], as the presence server passes it on - for `body`, the picture of
	the player who made it. Returns what was spawned, for the tests."""
	if body == null or not body.is_inside_tree() or attack.size() < 8:
		return []
	var kind: String = str(attack[0])
	# Switched off: nothing - but a heal, which still heals, unseen, and an
	# axe's recall (0.69.1): a picture thrown while they were shown and called
	# home after they were switched off would otherwise spin for good.
	if not shown() and kind != "heal" and kind != "recall":
		return []
	var origin := Vector2(float(attack[2]), float(attack[3]))
	var target := Vector2(float(attack[4]), float(attack[5]))
	var delay: float = clampf(float(attack[6]) / 1000.0, 0.0, 3.0)
	var flags: int = int(attack[7])
	var made: Node = null
	match kind:
		"slash":
			made = _slash(body, origin, target, flags)
		"axe":
			made = _axe(body, origin, target, flags)
		"recall":
			var out: Variant = axe_of(body)
			if out is SpinningAxe and is_instance_valid(out):
				(out as SpinningAxe).recall()
		"stalag":
			made = _stalagmite(body, origin, target, flags)
		"meteor":
			made = _meteor(body, origin, target, delay, flags)
		"dyn":
			made = _stick(body, origin, target, delay)
		"orb":
			made = _orb(body, origin, target, flags)
		"heal":
			made = _heal(body, target, flags)
		"laser":
			made = _laser(body, origin, target)
		"ring":
			made = _ring(body, flags)
		"chain":
			made = _chain(body, origin, target, flags)
		"dome":
			made = _dome(body, target, flags)
		"heat":
			made = _heat(body, target, flags)
	return [made] if made != null else []


static func _ring(body: Node2D, flags: int) -> Node:
	"""A warrior's axe barrier (axebarrier.gd) round its picture: up, or kept up
	(flag 1, with FLAG_WIDE and FLAG_BLOODY for its roll), or away (0). A picture only: it cuts nothing and goes on its own
	HOLD_SECONDS after the last word, so a lost "away" never leaves it up."""
	var Barrier: GDScript = load(BARRIER_PATH) as GDScript
	var had: Node = body.get_node_or_null(str(Barrier.get("NODE_NAME")))
	if flags & 1 == 0:
		if had != null:
			had.queue_free()
		return null
	if had != null and not had.is_queued_for_deletion():
		had.call("keep_up")
		return null
	var ring: Node2D = Barrier.new()
	ring.set("cosmetic", true)
	ring.set("wide", flags & FLAG_WIDE != 0)
	ring.set("bloody", flags & FLAG_BLOODY != 0)
	body.add_child(ring)
	body.move_child(ring, 0)
	return ring


# =============================================================================
# EACH KIND - what the class script does when it attacks, less the numbers
# =============================================================================

static func _slash(body: Node2D, origin: Vector2, target: Vector2, flags: int = 0) -> Node:
	# NOT A PICTURE THAT STARTS PAST A WALL (0.70.0). A game from before 0.69.1
	# throws its wave from the warrior's origin, which against a Big Field
	# north wall is already in the black; its picture here flew off out there.
	# Their own game threw nothing that hit, so neither does this draw it.
	var aim_now: Vector2 = _aim(origin, target)
	if not Targets.clear_between(body, Targets.body_point(body), SlashWave.box_start(origin, aim_now)):
		return null
	var wave: SlashWave = _scene(SLASHWAVE_PATH).instantiate()
	wave.cosmetic = true
	wave.damage = 0
	# Their finisher, gold and bigger (0.38.0).
	if flags & FLAG_FINISHER != 0:
		wave.finisher = true
		wave.hitbox_scale = SlashWave.FINISHER_SCALE
	var parent: Node = _parent(body, true)
	parent.add_child(wave)
	wave.global_position = origin
	wave.reset_physics_interpolation()
	var aim: Vector2 = _aim(origin, target)
	wave.shoot_vector(aim)
	# Their crypt orbs (0.39.0): the sword's fan, from where the wave left -
	# within a couple of pixels of their blade - and a finisher's fan beside
	# its wave. Pictures: no damage. Their wave weaves and bursts by itself.
	var palette: StringName = BladeOrb.GOLD if wave.finisher else BladeOrb.STEEL
	var warrior: Dictionary = (load(WARRIOR_PATH) as GDScript).get_script_constant_map()
	# A finisher flings no sword fan (warrior.gd, THE FINISHER, UNCLUTTERED) -
	# whatever a game from before that says.
	if flags & FLAG_SWORD_FAN != 0 and not wave.finisher:
		for way in BladeOrb.fan_ways(aim, int(warrior["SWORD_FAN_ORBS"]), float(warrior["SWORD_FAN_SPREAD_DEGREES"]), false):
			BladeOrb.fire(parent, origin, way, float(warrior["SWORD_FAN_SPEED"]), float(warrior["SWORD_FAN_REACH"]),
				0, palette, true)
	if wave.finisher:
		for pair in (load(WARRIOR_PATH) as GDScript).call("finisher_fan", origin, aim):
			# Not from past a wall, as warrior.gd's own (0.70.0).
			if not Targets.clear_between(body, Targets.body_point(body), pair[0]):
				continue
			BladeOrb.fire(parent, pair[0], pair[1], wave.speed, float(warrior["FINISHER_FAN_REACH"]),
				0, palette, true)
	return wave


static func axe_of(body: Node) -> Variant:
	"""The axe picture `body` has out: its `axe` (remoteplayer.gd), or on a
	body with none - the Testing Ground's sweep fires party pictures on your
	own player, whose axe is warrior.gd's `_axe` - a meta (0.174.3). Every
	sweep axe used to stay out spinning: the old one was looked for as `axe`,
	never found, and twenty a second piled up into hundreds."""
	if body == null:
		return null
	if "axe" in body:
		return body.get("axe")
	# Asked first: get_meta() with no meta and a null default is an error.
	return body.get_meta(PICTURE_AXE) if body.has_meta(PICTURE_AXE) else null


static func _keep_axe(body: Node, axe: Node) -> void:
	if "axe" in body:
		body.set("axe", axe)
	else:
		body.set_meta(PICTURE_AXE, axe)


static func _axe(body: Node2D, origin: Vector2, target: Vector2, flags: int) -> Node:
	# One axe out per warrior, as warrior.gd has it: a new throw takes the
	# place of a picture that somehow never came home.
	var old: Variant = axe_of(body)
	if old is Node and is_instance_valid(old):
		(old as Node).queue_free()
	var axe: SpinningAxe = _scene(SPINNING_AXE_PATH).instantiate()
	axe.cosmetic = true
	axe.wounds = false
	# Home is their picture: it flies back to the body this screen draws.
	axe.caster = body
	axe.wide = flags & FLAG_WIDE != 0
	axe.bloody = flags & FLAG_BLOODY != 0
	_parent(body, true).add_child(axe)
	axe.throw_to(origin, target)
	_keep_axe(body, axe)
	Audio.play_at("axe_throw", origin)
	return axe


static func _stalagmite(body: Node2D, origin: Vector2, target: Vector2, flags: int = 0) -> Node:
	if flags & FLAG_LASERS != 0:
		return _lasers(body, origin, target, flags & FLAG_CRITICAL != 0)
	var scene: PackedScene = class_setting("mage", "target_circle_scene") as PackedScene
	if scene == null:
		return null
	# THE ICE LANCE (0.181.0): its spikes from the mage toward the target, as
	# mage.gd lays them, one after another.
	var marks: Array = [target]
	if flags & FLAG_LANCE != 0:
		marks = (load(MAGE_PATH) as GDScript).call("lance_marks", body, origin, target)
	var first: Node = null
	for k in marks.size():
		var spell: Node2D = scene.instantiate() as Node2D
		if "cosmetic" in spell:
			spell.set("cosmetic", true)
		if "critical" in spell:
			spell.set("critical", flags & FLAG_CRITICAL != 0)
		if k > 0 and "delay" in spell:
			spell.set("delay", float(k) * float((load(MAGE_PATH) as GDScript).get("LANCE_STEP")))
		body.get_tree().current_scene.add_child(spell)
		spell.global_position = marks[k]
		spell.reset_physics_interpolation()
		if first == null:
			first = spell
	Audio.play_at("spell_cast", origin)
	CastSparkle.burst(body, facing_of(body), target, CastSparkle.FROST)
	return first


static func _lasers(body: Node2D, origin: Vector2, target: Vector2, critical: bool) -> Node:
	"""CIRCLE LASERS (0.181.0): the rings, out of the target, touching nothing."""
	var lasers: Node2D = (load(LASERS_PATH) as GDScript).new()
	lasers.set("cosmetic", true)
	lasers.set("critical", critical)
	_parent(body, false).add_child(lasers)
	lasers.global_position = target
	lasers.reset_physics_interpolation()
	Audio.play_at("spell_cast", origin)
	CastSparkle.burst(body, facing_of(body), target, CastSparkle.FROST)
	return lasers


static func _dome(body: Node2D, target: Vector2, flags: int) -> Node:
	"""THE FIRE DOME (0.182.0) where they planted it: it burns up the bullets
	on this screen too - their dome keeps whoever stands in it safe here as
	well - and hurts nothing."""
	var Dome: GDScript = load(DOME_PATH) as GDScript
	return Dome.call("spawn", _parent(body, false), target, 0, flags & FLAG_INFERNO != 0, true, body)


static func _heat(body: Node2D, target: Vector2, flags: int) -> Node:
	"""THE DOME'S HEAT (0.186.0): their picture at `target` as hot as their
	game says. Returns the dome it reached, for the tests; makes nothing."""
	var Dome: GDScript = load(DOME_PATH) as GDScript
	var best: Node2D = null
	var best_d: float = HEAT_SLACK
	for dome in body.get_tree().get_nodes_in_group(Dome.get("GROUP")):
		if not (dome is Node2D) or dome.get("caster") != body or dome.get("cosmetic") != true \
				or (dome as Node).is_queued_for_deletion():
			continue
		var d: float = (dome as Node2D).global_position.distance_to(target)
		if d <= best_d:
			best = dome as Node2D
			best_d = d
	if best != null:
		best.call("hear_heat", float(clampi(flags, 0, 255)) / 255.0)
	return best


static func _chain(body: Node2D, origin: Vector2, target: Vector2, flags: int) -> Node:
	"""THE CHAIN (0.181.0): the same bolts, found again from the first monster
	on this game's copies - or the rain round it. Touches nothing."""
	var Chain: GDScript = load(CHAIN_PATH) as GDScript
	var parent: Node = _parent(body, false)
	var points: Array = []
	if flags & FLAG_RAIN != 0:
		var struck: Array = Chain.call("chain_targets", body, target, 0)
		if struck.is_empty():
			points = [target]
		else:
			points = [Targets.body_point(struck[0])]
			for m in Chain.call("rain_targets", body, struck[0]):
				points.append(Targets.body_point(m))
		Audio.play_at("meteor_impact", target)
		return Chain.call("bolt", parent, points, true)
	points = [origin + Vector2(0.0, -18.0)]
	var chain: Array = Chain.call("chain_targets", body, target)
	if chain.is_empty():
		points.append(target)
	for m in chain:
		points.append(Targets.body_point(m))
	Audio.play_at("spell_cast", origin)
	return Chain.call("bolt", parent, points, false)


static func _meteor(body: Node2D, origin: Vector2, target: Vector2, delay: float, flags: int) -> Node:
	var meteor: Meteor = _scene(METEOR_PATH).instantiate()
	meteor.cosmetic = true
	meteor.delay = delay
	meteor.pulls = flags & FLAG_PULL != 0
	# THE THREE METEORS and THE GIANT METEOR (0.181.0): an ice one freezes
	# the monsters this game runs, as theirs does on theirs.
	meteor.element = meteor_element(flags)
	meteor.giant = flags & FLAG_GIANT != 0
	_parent(body, false).add_child(meteor)
	meteor.global_position = target
	meteor.reset_physics_interpolation()
	if delay <= 0.0:
		Audio.play_at("spell_cast", origin)
		# The second of a double cast falls on its own; the staff threw once.
		CastSparkle.burst(body, facing_of(body), target, CastSparkle.EMBER)
	return meteor


static func _stick(body: Node2D, origin: Vector2, target: Vector2, delay: float) -> Node:
	var stick: Dynamite = _scene(DYNAMITE_PATH).instantiate()
	stick.cosmetic = true
	stick.delay = delay
	_parent(body, true).add_child(stick)
	stick.throw_from(origin, target)
	if delay <= 0.0:
		Audio.play_at("dynamite_throw", origin)
	return stick


static func _orb(body: Node2D, origin: Vector2, target: Vector2, flags: int = 0) -> Node:
	# Ten a second from a healer, so no sound: their own game plays it for them.
	var scene: PackedScene = class_setting("healer", "projectile_scene") as PackedScene
	if scene == null:
		return null
	var way: Vector2 = _aim(origin, target)
	var orb: Node2D = _one_orb(body, scene, origin, way, false, flags & FLAG_DOUBLE != 0)
	# And the fan beside it, as their game threw it (0.36.0).
	if flags & FLAG_FAN != 0:
		for side in fan_ways(way):
			_one_orb(body, scene, origin, side as Vector2, true)
	CastSparkle.muzzle(body, origin - body.global_position, target)
	return orb


static func _heal(body: Node2D, target: Vector2, flags: int = 0) -> Node:
	# A healer's aura (0.40.0): a picture - it burns nothing - but it heals
	# this game's own player if they stand in it, as the healer's own heals the
	# healer (healaura.gd). On the floor, so in the area, not the projectiles.
	# With the Gold Staff's rolls (0.180.0): doubled, gold; and the party.
	var rolls: int = (HealAura.ROLL_DOUBLE if flags & FLAG_DOUBLE != 0 else 0) \
		| (HealAura.ROLL_PARTY if flags & FLAG_PARTY != 0 else 0)
	var aura: HealAura = HealAura.drop(_parent(body, false), target, 0, true, rolls, body)
	if not shown():
		aura.unseen = true
	return aura


static func _laser(body: Node2D, origin: Vector2, target: Vector2) -> Node:
	# A healer's Gold Staff beam (0.175.1, healerlaser.gd): one picture each,
	# a child of their body, shown from where it started to where it ended
	# for a moment after each tick they tell - ten a second while they hold
	# it, so it shines unbroken. It hits nothing here. No sound: theirs.
	var beam: Node2D = body.get_node_or_null(^"laser") as Node2D
	if beam == null:
		beam = (load(LASER_PATH) as GDScript).call("make", true) as Node2D
		body.add_child(beam)
	beam.call("show_between", origin, target)
	return beam


static func fan_ways(way: Vector2) -> Array:
	"""The fan's orbs' ways beside a shot going `way`, as healer.gd throws
	them."""
	var healer: GDScript = load(HEALER_PATH) as GDScript
	return healer.call("fan_directions", way) if healer != null else []


static func _one_orb(body: Node2D, scene: PackedScene, origin: Vector2, way: Vector2, fan: bool,
		doubled: bool = false) -> Node2D:
	var orb: Node2D = scene.instantiate() as Node2D
	if "cosmetic" in orb:
		orb.set("cosmetic", true)
	if "fan" in orb:
		orb.set("fan", fan)
	if "doubled" in orb:
		orb.set("doubled", doubled)
	body.get_tree().current_scene.add_child(orb)
	orb.global_position = origin
	orb.reset_physics_interpolation()
	orb.modulate = class_setting("healer", "projectile_tint", Color.WHITE)
	if "direction" in orb:
		orb.set("direction", way)
	if "speed" in orb:
		orb.set("speed", float(class_setting("healer", "projectile_speed", 200.0)))
	if "damage" in orb:
		orb.set("damage", 0)
	return orb


# =============================================================================
# HELPERS
# =============================================================================

static func facing_of(body: Node2D) -> String:
	"""The way a picture faces, from the animation it plays ("attackleft" is
	"left") - for the motes off a mage's staff (castsparkle.gd)."""
	var playing: String = str(body.get("anim")) if "anim" in body else ""
	for facing in ["down", "up", "left", "right"]:
		if playing.ends_with(facing):
			return facing
	return "down"


static func _aim(origin: Vector2, target: Vector2) -> Vector2:
	var aim: Vector2 = target - origin
	return aim.normalized() if aim.length() > 0.01 else Vector2.DOWN


static func _parent(body: Node2D, in_the_air: bool) -> Node:
	# Where the attacker's own game puts it: player.gd's spawn_parent().
	var tree: SceneTree = body.get_tree()
	if in_the_air:
		var container: Node = tree.get_first_node_in_group("projectiles")
		if container != null:
			return container
	return tree.current_scene


static func _scene(path: String) -> PackedScene:
	if not _scenes.has(path):
		_scenes[path] = load(path)
	return _scenes[path]


static func class_setting(cls: String, property: String, fallback: Variant = null) -> Variant:
	"""A setting from a class scene - its projectile, how fast and what colour
	- read once from the scene itself, as remoteplayer.gd reads its sprites."""
	if not _class_settings.has(cls):
		var settings: Dictionary = {}
		var path: String = "res://scene/characters/%s.tscn" % cls
		var packed: PackedScene = load(path) as PackedScene if ResourceLoader.exists(path) else null
		var instance: Node = packed.instantiate() if packed != null else null
		if instance != null:
			for name in ["projectile_scene", "projectile_speed", "projectile_tint", "target_circle_scene"]:
				if name in instance:
					settings[name] = instance.get(name)
			instance.free()
		_class_settings[cls] = settings
	var found: Variant = (_class_settings[cls] as Dictionary).get(property)
	return found if found != null else fallback
