# testrunner_8.gd - part 8 of the suite (testrunner.gd says how it is
# split): 11 tests, _test_the_meteor_pulls to _test_the_field_volleys.
extends "res://src/tools/testrunner_7.gd"


# THE METEOR'S PULL (0.17.0). The owner: "on the spin up of meteor can we pull
# enemies closer to the center?", "like before the meteor falls". While the
# stone comes down, monsters within PULL_RADIUS are drawn toward where it
# lands, through the physics engine, and stop PULL_STOP from the middle. One
# meteor in ten at 0.17.1, one in a hundred since 0.17.2: "1% chance instead
# of 10".
func _test_the_meteor_pulls() -> void:
	section("THE METEOR'S PULL - the vortex draws a pack in before the stone lands")
	var arena := Node2D.new()
	add_child(arena)
	var o := Vector2(-71000, -71000)
	var foe_at := func(path: String, offset: Vector2) -> BaseEnemy:
		var e: BaseEnemy = (load(path) as PackedScene).instantiate()
		e.position = o + offset
		arena.add_child(e)
		e.set_physics_process(false)
		return e
	var near: BaseEnemy = foe_at.call("res://scene/enemy/firesprite.tscn", Vector2(70, 0))
	var close: BaseEnemy = foe_at.call("res://scene/enemy/firesprite.tscn", Vector2(0, 8))
	var far: BaseEnemy = foe_at.call("res://scene/enemy/firesprite.tscn", Vector2(0, -(Meteor.PULL_RADIUS + 25.0)))
	var boss: BaseEnemy = foe_at.call("res://scene/enemy/bossenemy.tscn", Vector2(-60, 0))
	var mirror: BaseEnemy = foe_at.call("res://scene/enemy/firesprite.tscn", Vector2(0, 60))
	mirror.net_mirror = true
	var walled: BaseEnemy = foe_at.call("res://scene/enemy/firesprite.tscn", Vector2(50, 70))
	# A wall between that one and the middle, on the walls layer.
	var wall := StaticBody2D.new()
	wall.collision_layer = 2
	var wall_shape := CollisionShape2D.new()
	var wall_rect := RectangleShape2D.new()
	wall_rect.size = Vector2(80, 6)
	wall_shape.shape = wall_rect
	wall.add_child(wall_shape)
	arena.add_child(wall)
	wall.global_position = o + Vector2(50, 55)
	for i in 3:
		await get_tree().physics_frame
	var near_from: float = near.global_position.distance_to(o)
	var near_hp: int = near.hp
	var boss_at: Vector2 = boss.global_position
	var mirror_at: Vector2 = mirror.global_position
	var far_at: Vector2 = far.global_position
	var walled_from: float = walled.global_position.distance_to(o)

	var met: Meteor = (load("res://scene/projectiles/meteor.tscn") as PackedScene).instantiate()
	met.explosion_damage = 50
	met.delay = 0.2
	met.pulls = true
	arena.add_child(met)
	met.global_position = o
	met.set_physics_process(false)
	for i in 3:
		await get_tree().physics_frame
	met.advance(0.15)
	check("nothing is pulled before the stone starts to fall (a double cast's second waits)",
		met.pulled_count() == 0 and is_equal_approx(near.global_position.distance_to(o), near_from))
	met.advance(0.05)
	var steps: int = 0
	while not met.landed and steps < 200:
		met.advance(1.0 / 60.0)
		steps += 1
		await get_tree().physics_frame
	var near_to: float = near.global_position.distance_to(o) if is_instance_valid(near) else -1.0
	check("a monster inside the pull and outside the hit is drawn in, and is hit",
		near_from > Meteor.HIT_RADIUS and near_to < Meteor.HIT_RADIUS and near.hp < near_hp,
		[near_from, near_to, near.hp])
	check("  not past PULL_STOP from the middle - gathered, not piled on one pixel",
		near_to >= Meteor.PULL_STOP - 0.5 and close.global_position.distance_to(o) >= 8.0 - 0.01,
		[near_to, close.global_position.distance_to(o)])
	check("one beyond the pull stays where it was", far.global_position == far_at, far.global_position - far_at)
	check("a boss holds its ground", boss.global_position == boss_at and not boss.can_be_pulled(),
		boss.global_position - boss_at)
	check("a monster another game runs is not moved here - its own game says where it is",
		mirror.global_position == mirror_at and not mirror.can_be_pulled())
	check("a wall stops the pull the way it stops a monster walking",
		walled.global_position.y > wall.global_position.y and walled.global_position.distance_to(o) < walled_from,
		[walled.global_position - o, walled_from])
	check("  it counts what it drew in: the near one and the walled one",
		met.pulled_count() == 2, met.pulled_count())
	var landed_at: Vector2 = near.global_position
	met.advance(0.3)
	await get_tree().physics_frame
	check("once it has landed it pulls no more", near.global_position == landed_at)
	check("a pulling meteor's ring of fire starts at the pull's edge, so the ring is the pull",
		is_equal_approx(Meteor.HIT_RADIUS * Meteor.PULL_SWIRL_FROM, Meteor.PULL_RADIUS)
		and is_equal_approx(met.swirl_from(), Meteor.PULL_SWIRL_FROM))
	check("the pull reaches twice the hit, and is quick enough to beat a walk (90 a second)",
		is_equal_approx(Meteor.PULL_RADIUS, Meteor.HIT_RADIUS * 2.0)
		and Meteor.PULL_SPEED * lerpf(Meteor.PULL_START, 1.0, 0.5) > 90.0)

	# ---- one in a hundred (0.17.2) -------------------------------------------
	var plain_foe: BaseEnemy = foe_at.call("res://scene/enemy/firesprite.tscn", Vector2(400 + 70, 0))
	for i in 3:
		await get_tree().physics_frame
	var plain_from: Vector2 = plain_foe.global_position
	var plain: Meteor = (load("res://scene/projectiles/meteor.tscn") as PackedScene).instantiate()
	plain.explosion_damage = 50
	arena.add_child(plain)
	plain.global_position = o + Vector2(400, 0)
	plain.set_physics_process(false)
	await get_tree().physics_frame
	steps = 0
	while not plain.landed and steps < 200:
		plain.advance(1.0 / 60.0)
		steps += 1
		await get_tree().physics_frame
	check("a meteor that did not roll the pull draws nothing in",
		plain.pulled_count() == 0 and plain_foe.global_position == plain_from, plain_foe.global_position - plain_from)
	check("  and its ring of fire is the ordinary one, so a player can tell them apart",
		is_equal_approx(plain.swirl_from(), Meteor.SWIRL_FROM) and Meteor.SWIRL_FROM < Meteor.PULL_SWIRL_FROM)
	var rolled: int = 0
	for i in 100000:
		if Meteor.rolls_pull(randf()):
			rolled += 1
	check("one meteor in a hundred pulls", is_equal_approx(Meteor.PULL_CHANCE, 0.01)
		and Meteor.rolls_pull(0.0099) and not Meteor.rolls_pull(0.01)
		and rolled > 850 and rolled < 1150, rolled)
	var drop: String = _func_body(_code_src("res://src/characters/mage.gd"), "func _drop_meteor(")
	check("  rolled by the mage for each meteor it calls, before the meteor is built",
		drop.contains("Meteor.rolls_pull(randf())") and drop.contains("meteor.pulls =")
		and drop.find("meteor.pulls =") < drop.find("add_child(meteor)"))
	arena.free()


# THE DOUBLE AXE'S ROLL (0.18.0). The owner: "warrior 10% chance to expand
# area of attack / 1% chance to cause blood to spray we can just use particles
# to make the axe spin blood everywhere". Rolled apart for each throw.
func _test_the_axe_rolls() -> void:
	section("THE DOUBLE AXE'S ROLL - one throw in ten wide, one in a hundred bloody")
	var arena := Node2D.new()
	add_child(arena)
	var o := Vector2(-81000, -81000)
	var hand: Node2D = _weapon_hand(arena, o)
	var axe_at := func(at: Vector2, is_wide: bool, is_bloody: bool) -> SpinningAxe:
		var a: SpinningAxe = (load("res://scene/projectiles/spinningaxe.tscn") as PackedScene).instantiate()
		a.caster = hand
		a.wounds = false
		a.wide = is_wide
		a.bloody = is_bloody
		arena.add_child(a)
		a.set_physics_process(false)
		a.throw_to(at, at)
		a.advance(0.001)
		return a

	# WIDE: further, from the throw to the catch; no harder.
	check("one throw in ten is wide, reaching half as far again",
		is_equal_approx(SpinningAxe.WIDE_CHANCE, 0.10) and is_equal_approx(SpinningAxe.WIDE_REACH, 1.5)
		and SpinningAxe.rolls(0.0999, 0.10) and not SpinningAxe.rolls(0.10, 0.10))
	# Both inside LEASH of the hand, so neither comes home on its own.
	var plain_spot := o + Vector2(-60, 150)
	var wide_spot := o + Vector2(60, 150)
	var plain_axe: SpinningAxe = axe_at.call(plain_spot, false, false)
	var wide_axe: SpinningAxe = axe_at.call(wide_spot, true, false)
	# 30 px out: past a plain axe's 20 (and the dummy's 5), inside a wide one's.
	var by_plain: CharacterBody2D = _weapon_dummy(arena, plain_spot + Vector2(30, 0))
	var by_wide: CharacterBody2D = _weapon_dummy(arena, wide_spot + Vector2(30, 0))
	for i in 4:
		await get_tree().physics_frame
	plain_axe.advance(SpinningAxe.TICK_SECONDS)
	wide_axe.advance(SpinningAxe.TICK_SECONDS)
	check("  what stands just past a plain axe's reach is cut by a wide one",
		by_plain.taken.is_empty() and by_wide.taken.size() == 1, [by_plain.taken, by_wide.taken])
	check("  on its own circle, as wide as it reaches, and it grows with the spin from there",
		is_equal_approx(wide_axe.base_reach(), SpinningAxe.HIT_RADIUS * SpinningAxe.WIDE_REACH)
		and is_equal_approx((wide_axe.get_node("hitshape").shape as CircleShape2D).radius, wide_axe.reach())
		and is_equal_approx(plain_axe.base_reach(), SpinningAxe.HIT_RADIUS))
	var near_plain: CharacterBody2D = _weapon_dummy(arena, plain_spot + Vector2(0, 10))
	var near_wide: CharacterBody2D = _weapon_dummy(arena, wide_spot + Vector2(0, 10))
	for i in 4:
		await get_tree().physics_frame
	plain_axe.advance(SpinningAxe.TICK_SECONDS)
	wide_axe.advance(SpinningAxe.TICK_SECONDS)
	check("  and cuts no harder - the area is the roll, so the books are unchanged",
		near_plain.taken.size() == 1 and near_wide.taken == near_plain.taken, [near_plain.taken, near_wide.taken])
	wide_axe.recall()
	check("  still wide flying home", is_equal_approx(wide_axe.reach(), SpinningAxe.HIT_RADIUS * SpinningAxe.WIDE_REACH))

	# BLOODY: picture only.
	check("one throw in a hundred is bloody", is_equal_approx(SpinningAxe.BLOOD_CHANCE, 0.01)
		and SpinningAxe.rolls(0.0099, 0.01) and not SpinningAxe.rolls(0.01, 0.01))
	var red: SpinningAxe = axe_at.call(o + Vector2(0, -150), false, true)
	var blood: CPUParticles2D = red.get_node_or_null("blood")
	var spatter: CPUParticles2D = red.get_node_or_null("spatter")
	check("  a bloody axe flings blood as it spins, and spatters the ground round it",
		blood != null and spatter != null and blood.emitting and spatter.emitting
		and not blood.local_coords and not spatter.local_coords and spatter.z_index < 0)
	check("  a plain one has no blood at all", plain_axe.get_node_or_null("blood") == null
		and plain_axe.get_node_or_null("spatter") == null)
	check("  its wind runs red", (red.get_node("whirl") as CPUParticles2D).color_ramp.colors[1].r
		> (red.get_node("whirl") as CPUParticles2D).color_ramp.colors[1].g * 3.0)
	check("  and it is picture only: the cuts never ask whether it is bloody",
		not _func_body(_code_src("res://src/projectiles/spinningaxe.gd"), "func _cut(").contains("bloody")
		and not _func_body(_code_src("res://src/projectiles/spinningaxe.gd"), "func _cut_everything_near(").contains("bloody"))
	red.recall()
	check("  called back, the blood stops", blood != null and not blood.emitting and not spatter.emitting)

	# THE WARRIOR ROLLS BOTH, apart, for each throw.
	var rolled_wide: int = 0
	var rolled_blood: int = 0
	for i in 100000:
		if SpinningAxe.rolls(randf(), SpinningAxe.WIDE_CHANCE):
			rolled_wide += 1
		if SpinningAxe.rolls(randf(), SpinningAxe.BLOOD_CHANCE):
			rolled_blood += 1
	check("the dice agree: about 10,000 wide and 1,000 bloody in 100,000 throws",
		rolled_wide > 9400 and rolled_wide < 10600 and rolled_blood > 850 and rolled_blood < 1150,
		[rolled_wide, rolled_blood])
	var warrior: Node = (load("res://src/characters/warrior.gd") as GDScript).new()
	warrior._set_stat_curve()
	warrior.spawn_parent_override = arena
	warrior.equipped = {"weapon": "doubleaxe"}
	warrior.position = o + Vector2(0, 600)
	warrior.axe_wide_chance = 1.0
	warrior.axe_blood_chance = 1.0
	var both: SpinningAxe = warrior.throw_axe(warrior.position + Vector2(80, 0))
	check("the warrior rolls them for the throw, and one throw can be both",
		both != null and both.wide and both.bloody and both.get_node_or_null("blood") != null)
	var throw_src: String = _func_body(_code_src("res://src/characters/warrior.gd"), "func throw_axe(")
	check("  rolled before the axe is built, so its circle and its blood are made to match",
		throw_src.find("_axe.wide =") < throw_src.find("add_child(_axe)")
		and throw_src.find("_axe.bloody =") < throw_src.find("add_child(_axe)"))
	both.queue_free()
	warrior.free()
	arena.free()


# ALWAYS ROLL THE 1% (0.18.1) AND THE 10% (0.18.2). Owner switches on the
# Testing tab. The 1%: every meteor pulls, every axe throw is bloody, every
# Dynamite throw is five sticks - the owner, after not seeing two of them: "yes
# that sounds amazing". The 10%: every cast is two meteors, every axe throw is
# wide, every Dynamite throw is three - "do another switch for 10% casts".
func _test_the_rare_roll_switch() -> void:
	section("ALWAYS ROLL THE 1% AND THE 10% - the owner's switches for seeing the rolls")
	var was_role: String = Api.role
	var was_rare: bool = GameState.force_rare_rolls
	var was_common: bool = GameState.force_common_rolls
	var gm: Control = (load("res://scene/ui/owner/ownerpanel.tscn") as PackedScene).instantiate() as Control
	add_child(gm)
	await get_tree().process_frame
	var rare: CheckButton = gm.get_node_or_null("%rarebutton") as CheckButton
	var common: CheckButton = gm.get_node_or_null("%commonbutton") as CheckButton
	var testing_tab: Node = gm.get_node_or_null("frame/margin/rows/tabsscroll/ownertabs/testing")
	check("the Testing tab has an \"Always roll the 1%\" switch and an \"Always roll the 10%\" one",
		rare != null and common != null and testing_tab != null and testing_tab.is_ancestor_of(rare)
		and testing_tab.is_ancestor_of(common) and rare.text.contains("1%") and common.text.contains("10%"))
	if rare == null or common == null:
		gm.queue_free()
		return

	var arena := Node2D.new()
	add_child(arena)
	var o := Vector2(-91000, -91000)
	var mage: Node = (load("res://src/characters/mage.gd") as GDScript).new()
	mage.spawn_parent_override = arena
	mage.equipped = {"weapon": "meteorite"}
	mage.double_cast_chance = 0.0
	mage.position = o
	var warrior: Node = (load("res://src/characters/warrior.gd") as GDScript).new()
	warrior._set_stat_curve()
	warrior.spawn_parent_override = arena
	warrior.equipped = {"weapon": "doubleaxe"}
	warrior.position = o + Vector2(0, 300)
	warrior.axe_blood_chance = 0.0
	warrior.axe_wide_chance = 0.0
	var tank: Node = (load("res://src/characters/tank.gd") as GDScript).new()
	tank._set_stat_curve()
	tank.level = 22
	tank.spawn_parent_override = arena
	tank.equipped = {"weapon": "dynamite"}
	tank.refresh_gear_stats()
	tank.position = o + Vector2(0, 600)
	tank.dynamite_bundle_chance = 0.0
	tank.dynamite_barrage_chance = 0.0
	# Every chance is zero, so whatever rolls, a switch made it.
	# ALL BUT ONE. The meteor's pull is Meteor.PULL_CHANCE, a constant, not a
	# var on the mage, so it cannot be set to zero like the rest - and one cast
	# in a hundred pulled on its own and failed a "nothing rolls" check about
	# one run in thirty (seen 11 Oct, in a run without the art pack). So the
	# dice are seeded before every roll here: none of the first forty draws of
	# pull_seed is under 0.01, so no pull happens unless a switch forces it.
	# randomize() puts the dice back at the end of the section.
	var pull_seed: int = 20261011
	var roll_all := func() -> Dictionary:
		seed(pull_seed)
		var met: Array = mage.call_meteor(o + Vector2(40, 0))
		var axe: SpinningAxe = warrior.throw_axe(warrior.position + Vector2(60, 0))
		tank.mana = 100
		tank._dynamite_cooldown_left = 0.0
		var sticks: Array = tank.throw_dynamite(tank.position + Vector2(0, 80))
		var rolled: Dictionary = {
			"meteors": met.size(),
			"pull": not met.is_empty() and met.all(func(m) -> bool: return (m as Meteor).pulls),
			"wide": axe != null and axe.wide,
			"blood": axe != null and axe.bloody,
			"sticks": sticks.size(),
		}
		for m in met:
			(m as Node).queue_free()
		if axe != null:
			axe.queue_free()
			warrior._axe = null
		for st in sticks:
			(st as Node).queue_free()
		return rolled
	var plain := {"meteors": 1, "pull": false, "wide": false, "blood": false, "sticks": 1}

	Api.role = "owner"
	GameState.force_rare_rolls = false
	GameState.force_common_rolls = false
	gm._sync_rare_button()
	var got: Dictionary = roll_all.call()
	check("  both off, with every chance at zero, nothing rolls", got == plain, got)
	rare.button_pressed = true
	got = roll_all.call()
	check("the 1% on: the meteor pulls, the axe bleeds, five sticks - and nothing of the 10%",
		GameState.force_rare_rolls and got == {"meteors": 1, "pull": true, "wide": false, "blood": true,
		"sticks": tank.DYNAMITE_BARRAGE_STICKS}, got)
	check("  and the panel says what it does", gm.results.get_parsed_text().contains("rare rolls ON"),
		gm.results.get_parsed_text())
	rare.button_pressed = false
	common.button_pressed = true
	got = roll_all.call()
	check("the 10% on: two meteors, a wide axe, three sticks - and nothing of the 1%",
		GameState.force_common_rolls and got == {"meteors": 2, "pull": false, "wide": true, "blood": false,
		"sticks": tank.DYNAMITE_BUNDLE_STICKS}, got)
	check("  and the panel says what it does", gm.results.get_parsed_text().contains("10% rolls ON"),
		gm.results.get_parsed_text())
	rare.button_pressed = true
	got = roll_all.call()
	check("both on: two meteors that both pull, a wide bloody axe, and the five - the rare one wins a throw",
		got == {"meteors": 2, "pull": true, "wide": true, "blood": true, "sticks": tank.DYNAMITE_BARRAGE_STICKS}, got)
	Api.role = "dev"
	got = roll_all.call()
	check("flags left on do nothing for anyone below the owner - the rank is read every roll", got == plain, got)
	gm._sync_rare_button()
	check("  and their switches are disabled", rare.disabled and common.disabled)
	rare.button_pressed = false
	common.button_pressed = false
	check("  turning them off from there is refused too - only the owner flips them",
		GameState.force_rare_rolls and GameState.force_common_rolls and rare.button_pressed and common.button_pressed)
	Api.role = "owner"
	gm._sync_rare_button()
	rare.button_pressed = false
	common.button_pressed = false
	got = roll_all.call()
	check("off again, back to the dice", not GameState.force_rare_rolls and not GameState.force_common_rolls
		and got == plain, got)
	var gs: String = FileAccess.get_file_as_string("res://src/systems/gamestate.gd")
	check("the flags live on GameState, which never survives a restart",
		gs.contains("var force_rare_rolls: bool = false") and gs.contains("var force_common_rolls: bool = false"))

	GameState.force_rare_rolls = was_rare
	GameState.force_common_rolls = was_common
	Api.role = was_role
	randomize()
	mage.free()
	warrior.free()
	tank.free()
	arena.queue_free()
	gm.queue_free()
	await get_tree().process_frame


func _test_the_mythic_weapons() -> void:
	section("MYTHIC WEAPONS - the meteor, the double axe and the dynamite")

	# --- THE ITEMS -----------------------------------------------------------
	check("the attacks are appended, never renumbered: NONE 0, METEOR 1, SPINNING_AXE 2, DYNAMITE 3, LASER 4",
		ItemData.WeaponAttack.NONE == 0 and ItemData.WeaponAttack.METEOR == 1
		and ItemData.WeaponAttack.SPINNING_AXE == 2 and ItemData.WeaponAttack.DYNAMITE == 3
		and ItemData.WeaponAttack.LASER == 4)
	var gamedata: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/gamedata.json"))
	var exported: Dictionary = {}
	for row in gamedata.get("items", []):
		exported[str(row.get("item_id", ""))] = row
	for id in MYTHIC_WEAPONS:
		var want: Dictionary = MYTHIC_WEAPONS[id]
		var item: ItemData = ItemRegistry.get_item(id)
		check("%s is in the catalogue" % id, item != null)
		if item == null:
			continue
		# Ember read from the export, not the registry: ember's icons are in
		# the private pack, and a clone without it does not load those items.
		var ember: Dictionary = exported.get(want["ember"], {})
		# WORN FROM LEVEL 1 since 0.69.0 (it was 22): the general store gives
		# each class its own - see _test_the_shop_gives_the_mythics_away().
		check("  a tier 6 %s weapon from level 1, attack %d" % [want["class"], want["attack"]],
			item.tier == 6 and item.required_level == 1 and item.type == ItemData.Type.WEAPON
			and item.equip_slot == ItemData.EquipSlot.WEAPON and item.required_classes == [want["class"]]
			and int(item.weapon_attack) == int(want["attack"]),
			[item.tier, item.required_level, item.required_classes, item.weapon_attack])
		check("  a little above ember: more damage and a bigger bonus than %s" % want["ember"],
			not ember.is_empty() and item.damage > int(ember.get("damage", 0))
			and item.bonus_damage_percent > int(ember.get("bonus_damage_percent", 0)),
			[item.damage, ember.get("damage", -1)])
		check("  its icon is drawn %dx%d, whole pixels in the slot" % [want["icon"], want["icon"]],
			item.icon != null and item.icon.get_width() == want["icon"] and item.icon.get_height() == want["icon"])
		check("  its description says what attack does", item.description.contains("Your attack"), item.description)
		var row: Dictionary = exported.get(id, {})
		check("  and the server's catalogue agrees, so it can be worn",
			int(row.get("tier", 0)) == 6 and int(row.get("required_level", 0)) == 1
			and Array(row.get("required_classes", [])) == [want["class"]]
			and str(row.get("equip_slot_name", "")) == "WEAPON", row)

	# Not sold for gold, and no enemy's tier ladder reaches them. A mythic is a
	# roll of its own at every kill - see _test_mythic_drops(). The general
	# store GIVES them away (ShopData.free, 0.69.0), which is not the stock.
	var sold: Array = []
	var shops := DirAccess.open("res://data/shops")
	for file in shops.get_files():
		if file.ends_with(".tres"):
			var shop: Resource = load("res://data/shops/" + file)
			for id in MYTHIC_WEAPONS:
				if Array(shop.get("stock")).has(id):
					sold.append("%s sells %s" % [file, id])
	check("no shop sells them for gold", sold.is_empty(), sold)
	var droppers: Array = []
	var enemies_dir := DirAccess.open("res://data/enemies")
	for file in enemies_dir.get_files():
		if not file.ends_with(".tres"):
			continue
		var enemy: EnemyData = load("res://data/enemies/" + file) as EnemyData
		if enemy == null:
			continue
		var odds: PackedFloat32Array = enemy.tier_odds
		var top_share: float = odds[0] if odds.size() > 0 else 0.15
		if (enemy.max_loot_tier >= 6 and top_share > 0.0) or (enemy.max_loot_tier >= 5 and enemy.tier_up_chance > 0.0):
			droppers.append(enemy.enemy_id)
	check("and no enemy's tier ladder can roll tier 6 - a mythic is its own roll", droppers.is_empty(), droppers)
	for id in ["meteor_impact", "axe_throw", "axe_catch", "dynamite_throw", "explosion"]:
		check("the %s sound has a slot waiting for its file" % id, Audio.SOUNDS.has(id))

	# Which attack each weapon gives, asked of a character built outside the tree.
	var mage: Node = (load("res://src/characters/mage.gd") as GDScript).new()
	var asked: Array = []
	for pair in [["", 0], ["emberstaff", 0], ["meteorite", 1], ["doubleaxe", 2], ["dynamite", 3], ["goldstaff", 4]]:
		mage.equipped = {} if pair[0] == "" else {"weapon": pair[0]}
		asked.append(mage.equipped_weapon_attack() == pair[1])
	check("bare hands and ember keep the class attack; each mythic weapon brings its own",
		not asked.has(false), asked)

	var arena := Node2D.new()
	add_child(arena)
	var o := Vector2(9000, 9000)

	# --- THE METEOR ----------------------------------------------------------
	var inside: CharacterBody2D = _weapon_dummy(arena, o + Vector2(12, 0))
	# Past the fire meteor's crater too (FIRE_REACH, 0.181.0), so outside is
	# outside the hit and the burn alike.
	var outside: CharacterBody2D = _weapon_dummy(arena, o + Vector2(Meteor.HIT_RADIUS * Meteor.FIRE_REACH + 12.0, 0))
	# Records the element too, for the fire the crater leaves.
	var fire_log := GDScript.new()
	fire_log.source_code = "extends CharacterBody2D\nvar taken: Array = []\n" \
		+ "func take_damage(amount: int, element: int = 0) -> void:\n\ttaken.append([amount, element])\n"
	fire_log.reload()
	var in_fire := CharacterBody2D.new()
	in_fire.set_script(fire_log)
	in_fire.collision_layer = 8
	in_fire.collision_mask = 0
	var in_fire_shape := CollisionShape2D.new()
	var in_fire_circle := CircleShape2D.new()
	in_fire_circle.radius = 5.0
	in_fire_shape.shape = in_fire_circle
	in_fire.add_child(in_fire_shape)
	in_fire.add_to_group("enemies")
	arena.add_child(in_fire)
	in_fire.global_position = o + Vector2(0, 20)
	var caster: Node2D = _weapon_hand(arena, o + Vector2(-100, 0))
	var meteor: Meteor = (load("res://scene/projectiles/meteor.tscn") as PackedScene).instantiate()
	meteor.explosion_damage = 50
	meteor.caster = caster
	arena.add_child(meteor)
	meteor.global_position = o
	meteor.set_physics_process(false)
	# FOUR FRAMES, NOT TWO. An Area2D added in the same frame as the body it
	# should see reports nothing for its first couple of physics steps -
	# measured here, where the first area of a fresh arena saw nobody after
	# two. In the game the meteor falls for forty-four frames first.
	for i in 4:
		await get_tree().physics_frame
	meteor.advance(Meteor.FALL_SECONDS * 0.5)
	check("halfway down the meteor is in the sky, up and to one side of where it lands",
		not meteor.landed and meteor.rock.visible and meteor.rock.position.y < -20.0 and meteor.rock.position.x < 0.0,
		meteor.rock.position)
	check("  its shadow is already on the ground, and nobody has been hit",
		meteor.shadow.visible and inside.taken.is_empty())
	# THE FIRE VORTEX (0.14.0). The owner: "can you add a fire vortex around the
	# meteo when it falls to really draw out that final fantasy effect".
	var swirl: _FxEmitterCode = meteor.get_node_or_null("swirl") as _FxEmitterCode
	var whirl: _FxEmitterCode = meteor.get_node_or_null("whirl") as _FxEmitterCode
	# The sparks go down with the stone on the card (0.174.4): gliding from
	# the sky to the landing spot as the stone does, t*t over the fall.
	check("  wrapped in its fire vortex: ribbons round its path, sparks round the stone, fire swirling on a glowing ground",
		meteor.vortex_burning() and meteor.get_node_or_null("vortex") is Node2D
		and whirl != null and whirl.gliding() and whirl.glide_from == Meteor.START_OFFSET
		and is_equal_approx(whirl.glide_seconds, meteor.fall_seconds) and is_equal_approx(whirl.glide_power, 2.0)
		and whirl.position == Vector2.ZERO and meteor.trail.gliding() and meteor.smoke_trail.gliding()
		and meteor.get_node_or_null("floorglow") is Sprite2D and (meteor.get_node("floorglow") as Sprite2D).visible)
	check("  the ground's ring of fire swirling in from past the hit toward the landing spot",
		swirl != null and swirl.emission_sphere_radius < Meteor.HIT_RADIUS * Meteor.SWIRL_FROM
		and swirl.emission_sphere_radius > Meteor.HIT_RADIUS * Meteor.SWIRL_TO, swirl.emission_sphere_radius if swirl else -1.0)
	check("  the ribbons in the sky with the stone, over everything",
		(meteor.get_node("vortex") as Node2D).z_index == meteor.rock.z_index)
	meteor.advance(Meteor.FALL_SECONDS * 0.6)
	check("it lands, and the enemy inside its ring takes the hit once", meteor.landed and inside.taken == [50], inside.taken)
	check("  and the vortex goes out as it does - the blast takes over", not meteor.vortex_burning()
		and not (meteor.get_node("floorglow") as Sprite2D).visible)
	check("  the one outside the ring is not touched", outside.taken.is_empty(), outside.taken)
	check("  the caster is paid the stalagmite's magic XP for each enemy it hit (two are inside)",
		meteor.hit_count() == 2 and caster.magic_xp == Meteor.MAGIC_XP_ON_HIT * 2, [meteor.hit_count(), caster.magic_xp])
	check("  and the crater is where it landed, not where the world begins",
		_marks_at(arena, o) == 1 and get_tree().get_nodes_in_group("blastmarks").size() == 1)
	check("the stone stays in its crater, on the floor", meteor.rock.visible and meteor.rock.z_index == -1)
	check("the meteor is twice as wide as it was (0.12.0), and its shape matches its ring",
		is_equal_approx(Meteor.HIT_RADIUS, 44.0)
		and is_equal_approx((meteor.get_node("hitshape").shape as CircleShape2D).radius, Meteor.HIT_RADIUS))

	# THE BURNING CRATER (0.12.0). The owner: "leave burning crator with fire
	# damage", "fire effects on the ground where meteor hits", and no knockback.
	var craters: Array = arena.get_children().filter(func(n: Node) -> bool: return n is BurningCrater)
	# A fire meteor's (THE THREE METEORS, 0.181.0 - a meteor is fire unless
	# mage.gd rolled it otherwise): wider than the hit and longer.
	check("where it lands, the crater burns, FIRE_REACH times as wide as the hit and FIRE_LASTS as long", craters.size() == 1
		and (craters[0] as BurningCrater).global_position.distance_to(o) < 0.5
		and is_equal_approx((craters[0] as BurningCrater).radius, Meteor.HIT_RADIUS * Meteor.FIRE_REACH)
		and is_equal_approx((craters[0] as BurningCrater).lasts, BurningCrater.BURN_SECONDS * Meteor.FIRE_LASTS)
		and (craters[0] as BurningCrater).burning(), craters.size())
	if craters.size() == 1:
		var fire: BurningCrater = craters[0]
		fire.set_physics_process(false)
		for i in 4:
			await get_tree().physics_frame
		check("  with flames rising out of it and the ground glowing",
			fire.get_node_or_null("flames") is _FxEmitterCode and (fire.get_node("flames") as _FxEmitterCode).emitting
			and fire.get_node_or_null("glow") is Sprite2D and (fire.get_node("glow") as Sprite2D).visible)
		var stood_at: Vector2 = inside.global_position
		fire.advance(BurningCrater.BURN_EVERY)
		check("every half second it burns what stands in it for a fifth of the meteor's hit",
			inside.taken == [50, 10] and fire.burn_damage() == 10, inside.taken)
		check("  as fire", in_fire.taken.size() == 2 and in_fire.taken[1] == [10, Element.Type.FIRE], in_fire.taken)
		check("  not what stands outside it", outside.taken.is_empty(), outside.taken)
		check("  and nobody is pushed", inside.global_position == stood_at)
		var second: BurningCrater = BurningCrater.spawn(arena, o + Vector2(6, 0), 50, Meteor.HIT_RADIUS, caster)
		second.set_physics_process(false)
		for i in 4:
			await get_tree().physics_frame
		fire.advance(BurningCrater.BURN_EVERY)
		second.advance(BurningCrater.BURN_EVERY)
		check("two craters on one enemy burn it once a bite, not twice", inside.taken == [50, 10, 10], inside.taken)
		fire.advance(fire.lasts)
		var bites: int = roundi(fire.lasts / BurningCrater.BURN_EVERY)
		check("it burns as long as it lasts - a bite every BURN_EVERY - then goes out",
			inside.taken.count(10) == bites and not fire.burning()
			and not (fire.get_node("flames") as _FxEmitterCode).emitting, inside.taken)
		second.advance(BurningCrater.BURN_EVERY)
		check("  and the other crater takes over the burn once it has", inside.taken.count(10) == bites + 1, inside.taken)
		second.advance(BurningCrater.BURN_SECONDS)
		check("  until that one goes out too", inside.taken.count(10) == bites + 1 + 3 and not second.burning(), inside.taken)
		second.queue_free()
		fire.queue_free()
	in_fire.queue_free()
	meteor.advance(Meteor.COOL_SECONDS + Meteor.FADE_SECONDS + 0.05)
	check("  then cools and is gone", meteor.is_queued_for_deletion())

	mage.spawn_parent_override = arena
	mage.equipped = {"weapon": "meteorite"}
	mage.double_cast_chance = 0.0
	var aim: Vector2 = o + Vector2(0, 200)
	var one: Array = mage.call_meteor(aim)
	check("a cast with the double-cast roll missed calls one meteor, where it was aimed",
		one.size() == 1 and one[0].global_position == aim and one[0].delay == 0.0 and one[0].caster == mage)
	check("  hitting for the staff formula with the Meteorite's damage in it",
		one.size() == 1 and one[0].explosion_damage > roundi(mage.damage_per_magic * mage.get_damage_multiplier()),
		one[0].explosion_damage if one.size() == 1 else -1)
	mage.double_cast_chance = 1.0
	var two: Array = mage.call_meteor(aim)
	var apart: float = two[1].global_position.distance_to(aim) if two.size() == 2 else -1.0
	check("a double cast calls two, the second beside the first rather than on it",
		two.size() == 2 and two[0].global_position == aim
		and apart >= mage.METEOR_SPREAD_MIN - 0.01 and apart <= mage.METEOR_SPREAD_MAX + 0.01, apart)
	check("  and a moment later, so they land one after the other",
		two.size() == 2 and is_equal_approx(two[1].delay, mage.METEOR_SECOND_DELAY))
	two[1].set_physics_process(false)
	two[1].advance(mage.METEOR_SECOND_DELAY * 0.5)
	check("  the second is not even in the sky until then", not two[1].rock.visible)
	var cast_body: String = _func_body(_code_src("res://src/characters/mage.gd"), "func _cast_stalagmite_drop(")
	check("the mage's cast calls the meteor in place of the stalagmite when one is worn",
		cast_body.contains("var meteor: bool = equipped_weapon_attack() == ItemData.WeaponAttack.METEOR\n\tif meteor:\n\t\tpower = CAST_TAP")
		and cast_body.contains("\tif meteor:\n\t\tcall_meteor("))

	# --- THE DOUBLE AXE ------------------------------------------------------
	var row_y := o + Vector2(0, 500)
	var hand: Node2D = _weapon_hand(arena, row_y)
	var passed_by: CharacterBody2D = _weapon_dummy(arena, row_y + Vector2(60, 0))
	var at_spot: CharacterBody2D = _weapon_dummy(arena, row_y + Vector2(160, 0))
	var axe: SpinningAxe = (load("res://scene/projectiles/spinningaxe.tscn") as PackedScene).instantiate()
	axe.caster = hand
	# The cuts alone here; the wounds they leave are counted below (BLEED).
	axe.wounds = false
	arena.add_child(axe)
	axe.set_physics_process(false)
	axe.throw_to(hand.global_position, hand.global_position + Vector2(150, 0))
	var steps := 0
	while axe.state == SpinningAxe.State.OUT and steps < 200:
		await get_tree().physics_frame
		axe.advance(1.0 / 80.0)
		steps += 1
	check("thrown, the axe flies to the spot and starts spinning there",
		axe.state == SpinningAxe.State.SPINNING and axe.global_position.distance_to(row_y + Vector2(150, 0)) < 1.0,
		[axe.state, axe.global_position - row_y])
	check("  cutting what it passed on the way out, once, for a swing", passed_by.taken == [40], passed_by.taken)
	for i in 4:
		await get_tree().physics_frame
		axe.advance(SpinningAxe.TICK_SECONDS)
	check("spinning, it cuts what is near it every tick, for a tick's share of a swing",
		at_spot.taken == [40, 10, 10, 10, 10], at_spot.taken)
	check("  and nothing further away", passed_by.taken == [40], passed_by.taken)
	axe.recall()
	steps = 0
	while is_instance_valid(axe) and not axe.is_queued_for_deletion() and steps < 200:
		await get_tree().physics_frame
		axe.advance(1.0 / 80.0)
		steps += 1
	check("called back, it cuts what it passes on the way home too", passed_by.taken == [40, 40], passed_by.taken)
	check("  and the warrior catches it", hand.caught == 1 and (not is_instance_valid(axe) or axe.is_queued_for_deletion()))

	# SPIN UP (0.11.9). The owner: "double axe needs to speed up when left
	# deployed". Left spinning it climbs from 1x to SPIN_MAX_RATE over
	# SPIN_RAMP_SECONDS; each tick is still a tick's share of a swing, so it is
	# the number of cuts a second that climbs.
	var ramp_spot: CharacterBody2D = _weapon_dummy(arena, row_y + Vector2(100, -60))
	var ramp: SpinningAxe = (load("res://scene/projectiles/spinningaxe.tscn") as PackedScene).instantiate()
	ramp.caster = hand
	ramp.wounds = false
	arena.add_child(ramp)
	ramp.set_physics_process(false)
	ramp.throw_to(hand.global_position, ramp_spot.global_position)
	steps = 0
	while ramp.state == SpinningAxe.State.OUT and steps < 200:
		await get_tree().physics_frame
		ramp.advance(1.0 / 80.0)
		steps += 1
	await get_tree().physics_frame
	ramp_spot.taken.clear()
	check("it lands spinning at 1x", ramp.state == SpinningAxe.State.SPINNING
		and is_equal_approx(ramp.spin_rate(), 1.0), ramp.spin_rate())
	for i in 80:
		ramp.advance(1.0 / 80.0)
	var first_second: int = ramp_spot.taken.size()
	var climbing: float = ramp.spin_rate()
	for i in roundi((SpinningAxe.SPIN_RAMP_SECONDS - 1.0) * 80.0):
		ramp.advance(1.0 / 80.0)
	ramp_spot.taken.clear()
	for i in 80:
		ramp.advance(1.0 / 80.0)
	var top_second: int = ramp_spot.taken.size()
	check("its first second cuts about four times, as before", first_second >= 4 and first_second <= 5, first_second)
	check("  and it is climbing by the end of it", climbing > 1.0 and climbing < SpinningAxe.SPIN_MAX_RATE, climbing)
	check("after SPIN_RAMP_SECONDS it spins at SPIN_MAX_RATE, and holds there",
		is_equal_approx(ramp.spin_rate(), SpinningAxe.SPIN_MAX_RATE) and SpinningAxe.SPIN_MAX_RATE > 1.0,
		ramp.spin_rate())
	check("  cutting SPIN_MAX_RATE times as often", top_second == roundi(4.0 * SpinningAxe.SPIN_MAX_RATE),
		[top_second, first_second])
	check("  each cut still a tick's share of a swing", ramp_spot.taken.all(func(d) -> bool: return d == 10),
		ramp_spot.taken)
	check("  and the picture spins that much faster", is_equal_approx(ramp.spin.speed_scale, SpinningAxe.SPIN_MAX_RATE),
		ramp.spin.speed_scale)
	ramp.recall()
	check("called back, the picture slows to its own speed", is_equal_approx(ramp.spin.speed_scale, 1.0))
	ramp.throw_to(hand.global_position, ramp_spot.global_position + Vector2(10, 0))
	ramp.state = SpinningAxe.State.SPINNING
	check("  and a new throw starts again at 1x", is_equal_approx(ramp.spin_rate(), 1.0), ramp.spin_rate())
	ramp.queue_free()
	ramp_spot.queue_free()

	# THE WHIRLWIND (0.14.0). The owner: "we need to add a effect to double axe
	# also to give it that feel". Its reach grows with the spin, on its own
	# copy of the circle, and the wind is drawn.
	var gust_at: Vector2 = row_y + Vector2(0, 150)
	var rim: CharacterBody2D = _weapon_dummy(arena, gust_at + Vector2(SpinningAxe.HIT_RADIUS + 8.0, 0))
	var gust: SpinningAxe = (load("res://scene/projectiles/spinningaxe.tscn") as PackedScene).instantiate()
	gust.caster = hand
	gust.wounds = false
	arena.add_child(gust)
	gust.set_physics_process(false)
	var circle: CircleShape2D = (gust.get_node("hitshape") as CollisionShape2D).shape
	var shared: CircleShape2D = ((load("res://scene/projectiles/spinningaxe.tscn") as PackedScene).instantiate().get_node("hitshape") as CollisionShape2D).shape
	check("each axe cuts with its own circle, not the one the scene shares", circle != shared
		and is_equal_approx(circle.radius, SpinningAxe.HIT_RADIUS) and is_equal_approx(shared.radius, SpinningAxe.HIT_RADIUS),
		[circle.radius, shared.radius])
	gust.throw_to(gust_at, gust_at)
	gust.advance(0.001)
	for i in 4:
		await get_tree().physics_frame
	check("it lands with its own reach, and the wind is up", gust.state == SpinningAxe.State.SPINNING
		and is_equal_approx(gust.reach(), SpinningAxe.HIT_RADIUS) and (gust.get_node("whirl") as CPUParticles2D).emitting,
		gust.reach())
	for i in 4:
		gust.advance(SpinningAxe.TICK_SECONDS * 0.99)
	check("  what stands just past that reach is not cut at 1x", rim.taken.is_empty(), rim.taken)
	for i in roundi(SpinningAxe.SPIN_RAMP_SECONDS * 20.0):
		gust.advance(0.05)
	for i in 4:
		await get_tree().physics_frame
	rim.taken.clear()
	gust.advance(SpinningAxe.TICK_SECONDS)
	check("at the top of the spin its reach is REACH_AT_TOP times as far, on its circle",
		is_equal_approx(gust.reach(), SpinningAxe.HIT_RADIUS * SpinningAxe.REACH_AT_TOP) and SpinningAxe.REACH_AT_TOP > 1.0
		and is_equal_approx(circle.radius, gust.reach()), [gust.reach(), circle.radius])
	check("  and cuts what stands there", not rim.taken.is_empty(), rim.taken)
	check("  the scene's own circle is untouched", is_equal_approx(shared.radius, SpinningAxe.HIT_RADIUS), shared.radius)
	check("  the dust is swept round the rim, faster with the spin",
		is_equal_approx((gust.get_node("whirl") as CPUParticles2D).emission_sphere_radius, gust.reach())
		and (gust.get_node("whirl") as CPUParticles2D).orbit_velocity_min >= 0.7 * SpinningAxe.SPIN_MAX_RATE - 0.01)
	check("  and the streaks are drawn by the axe itself, while it spins",
		_func_body(_code_src("res://src/projectiles/spinningaxe.gd"), "func _draw(").contains("draw_arc("))
	gust.recall()
	check("called back, it is back to its own reach and the wind drops",
		is_equal_approx(gust.reach(), SpinningAxe.HIT_RADIUS) and is_equal_approx(circle.radius, SpinningAxe.HIT_RADIUS)
		and not (gust.get_node("whirl") as CPUParticles2D).emitting, [gust.reach(), circle.radius])
	gust.queue_free()
	rim.queue_free()

	# THE BLEED (0.14.0). Every cut opens a wound: BLEED_SHARE of a swing every
	# BLEED_EVERY for BLEED_SECONDS after the last cut, one wound per enemy.
	var cut_at: Vector2 = row_y + Vector2(0, 300)
	var bled: CharacterBody2D = _weapon_dummy(arena, cut_at)
	var slicer: SpinningAxe = (load("res://scene/projectiles/spinningaxe.tscn") as PackedScene).instantiate()
	slicer.caster = hand
	arena.add_child(slicer)
	slicer.set_physics_process(false)
	slicer.throw_to(cut_at, cut_at)
	slicer.advance(0.001)
	for i in 4:
		await get_tree().physics_frame
	slicer.advance(SpinningAxe.TICK_SECONDS)
	var wounds: Array = bled.get_children().filter(func(n: Node) -> bool: return n is Bleed)
	for w in wounds:
		(w as Bleed).set_physics_process(false)
	check("a cut opens a wound on what it cut, a quarter of the swing it was part of",
		wounds.size() == 1 and (wounds[0] as Bleed).bite == roundi(40 * Bleed.BLEED_SHARE)
		and (wounds[0] as Bleed).bleeding(), [wounds.size(), bled.taken])
	check("  with red drops falling from it", wounds.size() == 1
		and (wounds[0] as Bleed).get_node_or_null("drops") is CPUParticles2D
		and ((wounds[0] as Bleed).get_node("drops") as CPUParticles2D).emitting)
	slicer.advance(SpinningAxe.TICK_SECONDS)
	slicer.advance(SpinningAxe.TICK_SECONDS)
	var still: Array = bled.get_children().filter(func(n: Node) -> bool: return n is Bleed)
	check("  more cuts keep the one wound open rather than opening another", still.size() == 1, still.size())
	if wounds.size() == 1:
		var wound: Bleed = wounds[0]
		slicer.queue_free()
		var cuts: int = bled.taken.size()
		wound.advance(Bleed.BLEED_EVERY)
		check("every BLEED_EVERY seconds it bleeds the enemy for its bite",
			bled.taken.size() == cuts + 1 and bled.taken[-1] == wound.bite, bled.taken)
		wound.advance(Bleed.BLEED_SECONDS * 3.0)
		check("  for BLEED_SECONDS after the last cut, then it closes",
			not wound.bleeding() and wound.bites_dealt == roundi(Bleed.BLEED_SECONDS / Bleed.BLEED_EVERY),
			[wound.bites_dealt, bled.taken])
		check("  and the drops stop", not (wound.get_node("drops") as CPUParticles2D).emitting)
		var reopened: Bleed = Bleed.open(bled, 40, hand)
		check("a cut after it has closed opens a new one", reopened != null and reopened != wound and reopened.bleeding())
		if reopened != null:
			reopened.set_physics_process(false)
			reopened.queue_free()
	bled.queue_free()

	var far_throw: SpinningAxe = (load("res://scene/projectiles/spinningaxe.tscn") as PackedScene).instantiate()
	far_throw.caster = hand
	arena.add_child(far_throw)
	far_throw.set_physics_process(false)
	far_throw.throw_to(hand.global_position, hand.global_position + Vector2(0, 1000))
	check("a spot too far is taken as a direction: it goes as far as a throw goes",
		is_equal_approx(far_throw.target.distance_to(hand.global_position), SpinningAxe.MAX_THROW))
	far_throw.state = SpinningAxe.State.SPINNING
	hand.global_position = far_throw.global_position + Vector2(SpinningAxe.LEASH + 5.0, 0)
	far_throw.advance(0.01)
	check("walk off past the leash and it comes home on its own", far_throw.state == SpinningAxe.State.RETURNING)
	far_throw.state = SpinningAxe.State.SPINNING
	hand.global_position = far_throw.global_position + Vector2(20, 0)
	hand.afk = true
	far_throw.advance(0.01)
	check("go away from the keyboard and it comes home - no axe left grinding a spawn",
		far_throw.state == SpinningAxe.State.RETURNING)
	hand.afk = false
	hand.is_dying = true
	far_throw.advance(0.01)
	check("die and it is simply gone", far_throw.is_queued_for_deletion())
	hand.is_dying = false

	var wall := StaticBody2D.new()
	wall.collision_layer = 2
	var wall_shape := CollisionShape2D.new()
	var wall_rect := RectangleShape2D.new()
	wall_rect.size = Vector2(8, 200)
	wall_shape.shape = wall_rect
	wall.add_child(wall_shape)
	arena.add_child(wall)
	wall.global_position = hand.global_position + Vector2(80, 0)
	var stopped: SpinningAxe = (load("res://scene/projectiles/spinningaxe.tscn") as PackedScene).instantiate()
	stopped.caster = hand
	arena.add_child(stopped)
	stopped.set_physics_process(false)
	stopped.throw_to(hand.global_position, hand.global_position + Vector2(150, 0))
	steps = 0
	while stopped.state == SpinningAxe.State.OUT and steps < 200:
		await get_tree().physics_frame
		stopped.advance(1.0 / 80.0)
		steps += 1
	check("thrown at a wall, it stops at the wall and spins there rather than passing through",
		stopped.state == SpinningAxe.State.SPINNING and stopped.global_position.x < wall.global_position.x,
		stopped.global_position - hand.global_position)
	stopped.queue_free()

	var warrior: Node = (load("res://src/characters/warrior.gd") as GDScript).new()
	warrior._set_stat_curve()
	warrior.spawn_parent_override = arena
	warrior.equipped = {"weapon": "doubleaxe"}
	warrior.position = o + Vector2(0, 800)
	warrior.axe_wide_chance = 0.0
	warrior.axe_blood_chance = 0.0
	var thrown: SpinningAxe = warrior.throw_axe(warrior.position + Vector2(100, 0))
	check("the warrior throws one axe, at the spot", thrown != null and warrior.axe_is_out()
		and thrown.caster == warrior and thrown.target == warrior.position + Vector2(100, 0))
	check("  and only one: asking again while it is out hands back the same axe",
		warrior.throw_axe(warrior.position + Vector2(0, 100)) == thrown)
	warrior.attack_action()
	check("attack while it is out calls it back", thrown.state == SpinningAxe.State.RETURNING)
	var attack_src: String = _func_body(_code_src("res://src/characters/warrior.gd"), "func attack_action(")
	check("  and the swing that throws it carries no hitbox and no slash wave",
		attack_src.contains("_swing_hitbox = null") and attack_src.contains("_wave_spawned_this_swing = true")
		and attack_src.contains("throw_axe("))
	warrior.equipped = {}
	warrior.refresh_gear_stats()
	check("taking the axe off while it is out takes it out of the world",
		not warrior.axe_is_out() and thrown.is_queued_for_deletion())

	# --- THE DYNAMITE --------------------------------------------------------
	var land := o + Vector2(0, 1100)
	var near_blast: CharacterBody2D = _weapon_dummy(arena, land + Vector2(15, 0))
	var past_blast: CharacterBody2D = _weapon_dummy(arena, land + Vector2(Dynamite.HIT_RADIUS + 10.0, 0))
	var stick: Dynamite = (load("res://scene/projectiles/dynamite.tscn") as PackedScene).instantiate()
	stick.explosion_damage = 30
	arena.add_child(stick)
	stick.set_physics_process(false)
	stick.throw_from(land + Vector2(-120, 0), land)
	stick.advance(Dynamite.FLIGHT_SECONDS * 0.5)
	check("halfway there the stick is in the air above its shadow, partway along",
		stick.state == Dynamite.State.FLYING and stick.stick.position.y < -15.0
		and stick.global_position.x > land.x - 120.0 and stick.global_position.x < land.x,
		[stick.stick.position, stick.global_position - land])
	stick.advance(Dynamite.FLIGHT_SECONDS * 0.5 + 0.01)
	check("it lands where it was thrown and lies there, fuse lit",
		stick.state == Dynamite.State.FUSE and stick.global_position == land and stick.stick.position.y > -5.0)
	for i in 4:
		await get_tree().physics_frame
	stick.advance(0.5)
	check("  the fuse burns - half a second on, nothing has been hit yet", not stick.exploded and near_blast.taken.is_empty())
	stick.advance(Dynamite.FUSE_SECONDS)
	check("then it goes off: the enemy inside the blast is hit once", stick.exploded and near_blast.taken == [30], near_blast.taken)
	check("  the one outside it is not", past_blast.taken.is_empty(), past_blast.taken)
	check("  and the scorch is where it went off", _marks_at(arena, land) == 1)
	check("the blast is the meteor's size since 0.14.0, and its shape matches its ring",
		is_equal_approx(Dynamite.HIT_RADIUS, Meteor.HIT_RADIUS) and Dynamite.CHAIN_RADIUS >= Dynamite.HIT_RADIUS * 1.5 - 0.01
		and is_equal_approx(((load("res://scene/projectiles/dynamite.tscn") as PackedScene).instantiate().get_node("hitshape").shape as CircleShape2D).radius,
			Dynamite.HIT_RADIUS))

	# THE SMOULDER (0.13.0). The owner: "we need some sort of bonus damage for
	# tnt like a field effect". The scorch keeps biting for FIELD_SECONDS.
	var smoulders: Array = arena.get_children().filter(func(n: Node) -> bool:
		return n is BurningCrater and (n as BurningCrater).smoulder)
	check("the blast leaves its scorch smouldering, as wide as the blast", smoulders.size() == 1
		and (smoulders[0] as BurningCrater).global_position == land
		and is_equal_approx((smoulders[0] as BurningCrater).radius, Dynamite.HIT_RADIUS)
		and (smoulders[0] as BurningCrater).burning(), smoulders.size())
	if smoulders.size() == 1:
		var smoke: BurningCrater = smoulders[0]
		smoke.set_physics_process(false)
		for i in 4:
			await get_tree().physics_frame
		check("  smoke and sparks rising from it, not the meteor's flames",
			smoke.get_node_or_null("flames") is _FxEmitterCode and smoke.get_node_or_null("embers") is _FxEmitterCode
			and smoke.name == "smoulder")
		smoke.advance(Dynamite.FIELD_EVERY)
		check("every half second it bites what stands in it for FIELD_SHARE of the stick's hit",
			near_blast.taken == [30, roundi(30 * Dynamite.FIELD_SHARE)] and smoke.burn_damage() == roundi(30 * Dynamite.FIELD_SHARE),
			near_blast.taken)
		check("  not what stands outside it", past_blast.taken.is_empty(), past_blast.taken)
		check("  and it keeps its own mark, apart from a meteor's crater - two players' fires",
			smoke.owner_meta != &"burning_by" and near_blast.has_meta(smoke.owner_meta))
		smoke.advance(Dynamite.FIELD_SECONDS)
		check("  FIELD_SECONDS of bites, then it goes out",
			near_blast.taken.size() == 1 + roundi(Dynamite.FIELD_SECONDS / Dynamite.FIELD_EVERY) and not smoke.burning(),
			near_blast.taken)
		smoke.queue_free()

	# CHAIN REACTION (0.12.0). The owner: "chain reaction sounds cool". A blast
	# sets off every lit stick within CHAIN_RADIUS, CHAIN_DELAY later and
	# CHAIN_BONUS harder; one further away, or still in the air, is not.
	var chain_at := o + Vector2(0, 1250)
	var lay := func(spot: Vector2) -> Dynamite:
		var d: Dynamite = (load("res://scene/projectiles/dynamite.tscn") as PackedScene).instantiate()
		d.explosion_damage = 40
		arena.add_child(d)
		d.set_physics_process(false)
		d.throw_from(spot - Vector2(0, 60), spot)
		d.advance(Dynamite.FLIGHT_SECONDS + 0.01)
		return d
	var first: Dynamite = lay.call(chain_at)
	var chained_stick: Dynamite = lay.call(chain_at + Vector2(Dynamite.CHAIN_RADIUS - 2.0, 0))
	var far_one: Dynamite = lay.call(chain_at + Vector2(Dynamite.CHAIN_RADIUS * 2.0 + 10.0, 0))
	var by_first: CharacterBody2D = _weapon_dummy(arena, chain_at + Vector2(-15, 0))
	var by_second: CharacterBody2D = _weapon_dummy(arena, chained_stick.global_position + Vector2(15, 0))
	var by_far: CharacterBody2D = _weapon_dummy(arena, far_one.global_position + Vector2(15, 0))
	var in_air: Dynamite = (load("res://scene/projectiles/dynamite.tscn") as PackedScene).instantiate()
	in_air.explosion_damage = 40
	arena.add_child(in_air)
	in_air.set_physics_process(false)
	in_air.throw_from(chain_at + Vector2(0, 90), chain_at + Vector2(0, 10))
	in_air.advance(Dynamite.FLIGHT_SECONDS * 0.5)
	for i in 4:
		await get_tree().physics_frame
	check("three sticks lie lit, a fourth is in the air",
		[first, chained_stick, far_one].all(func(d: Dynamite) -> bool: return d.state == Dynamite.State.FUSE)
		and in_air.state == Dynamite.State.FLYING)
	first.explode()
	check("one goes off and hits what it reaches, as ever", first.exploded and by_first.taken == [40], by_first.taken)
	check("  and sets off the lit stick beside it - not at once, a beat later",
		chained_stick.chained and not chained_stick.exploded and by_second.taken.is_empty())
	check("  but not the stick further away", not far_one.chained, far_one.global_position - chain_at)
	check("  nor the one still in the air", not in_air.chained)
	chained_stick.advance(Dynamite.CHAIN_DELAY + 0.01)
	check("the chained stick goes off, CHAIN_BONUS harder",
		chained_stick.exploded and by_second.taken == [roundi(40 * (1.0 + Dynamite.CHAIN_BONUS))], by_second.taken)
	check("  and what is beyond its reach is still untouched", not far_one.exploded and by_far.taken.is_empty(), by_far.taken)
	chained_stick.set_off()
	check("a stick already gone cannot be set off again", by_second.taken.size() == 1)
	var tank_scene: Node = (load("res://scene/characters/tank.tscn") as PackedScene).instantiate()
	check("the fuse outlasts a throw, so the next stick at one spot lands while the last still burns",
		Dynamite.FUSE_SECONDS > float(tank_scene.get("dynamite_cooldown")), tank_scene.get("dynamite_cooldown"))
	tank_scene.free()
	far_one.queue_free()
	in_air.queue_free()
	by_first.queue_free()
	by_second.queue_free()
	by_far.queue_free()

	var tank: Node = (load("res://src/characters/tank.gd") as GDScript).new()
	tank._set_stat_curve()
	tank.level = 22
	tank.spawn_parent_override = arena
	tank.equipped = {"weapon": "dynamite"}
	tank.refresh_gear_stats()
	tank.mana = 100
	tank.position = o + Vector2(0, 1400)
	tank.dynamite_bundle_chance = 0.0
	tank.dynamite_barrage_chance = 0.0
	check("the ring is out until the first throw", not tank.aura_active)
	var sticks: Array = tank.throw_dynamite(tank.position + Vector2(1000, 0))
	check("the tank throws one stick, as far as a throw goes, for its mana",
		sticks.size() == 1 and sticks[0].landing_spot() == tank.position + Vector2(tank.DYNAMITE_MAX_THROW, 0)
		and tank.mana == 100 - tank.dynamite_mana_cost,
		[sticks.size(), tank.mana])
	check("  worth dynamite_stick_ticks ring ticks, with the Dynamite's damage in them - more than one tick",
		sticks.size() == 1 and tank.dynamite_stick_ticks > 1.0
		and sticks[0].explosion_damage >= roundi(tank.aura_damage * tank.get_damage_multiplier() * tank.dynamite_stick_ticks),
		sticks[0].explosion_damage if sticks.size() == 1 else -1)
	check("  and not again until the cooldown is over",
		tank.throw_dynamite(tank.position + Vector2(50, 0)).is_empty() and tank.mana == 100 - tank.dynamite_mana_cost)
	check("faster than a throw a second (0.14.0)", tank.dynamite_cooldown < 1.0, tank.dynamite_cooldown)

	# DYNAMITE'S MANA, A SHARE OF THE BAR (0.59.0). The owner: "if players
	# wanna spam they can waste magic potions", and of the throws a full bar
	# gives, "much less then 10 ... if even 3 people have these weps could
	# break the game". 3 a throw was 137 throws on a level-22 bar.
	var bar_22: int = PlayerStats.max_for(tank.mana_base, tank.mana_per_lvl, 22)
	check("a throw costs a fifth of the mana the tank has at its level - 82 at level 22, the Dynamite's own",
		tank.DYNAMITE_THROWS_PER_BAR == 5 and bar_22 == 410 and tank.dynamite_mana_cost == 82,
		[tank.dynamite_mana_cost, bar_22])
	var per_level: Array = []
	for lv in [1, 22, 32, 47, 99]:
		var bar: int = PlayerStats.max_for(tank.mana_base, tank.mana_per_lvl, lv)
		var cost: int = tank.dynamite_mana_cost_at(tank.mana_base, tank.mana_per_lvl, lv)
		per_level.append([lv, bar, cost, floori(float(bar) / float(cost))])
	check("  so a full bar is DYNAMITE_THROWS_PER_BAR throws at every level, the price climbing with it",
		per_level.all(func(row: Array) -> bool: return row[3] == tank.DYNAMITE_THROWS_PER_BAR)
		and per_level[1][2] < per_level[2][2] and per_level[2][2] < per_level[3][2], per_level)
	var cost_before_gear: int = tank.dynamite_mana_cost
	tank.max_mana += 80
	check("  priced on the level's bar, not the gear's: mana gear is spare, never a dearer throw",
		tank.dynamite_mana_cost == cost_before_gear, [tank.dynamite_mana_cost, cost_before_gear])
	tank.max_mana -= 80
	check("  and a throw the bar cannot pay for is refused at that price, spending nothing - a potion buys it back",
		_func_body(_code_src("res://src/characters/tank.gd"), "func throw_dynamite(").contains("if mana < dynamite_mana_cost:"))

	# THE RING (0.14.0). The owner: "use tank ring". A throw lights it; it
	# burns no mana of its own, and goes out DYNAMITE_RING_LINGER after the
	# last throw.
	check("the throw lit the ring, the Dynamite's way", tank.aura_active and tank.ring_by_dynamite)
	var mana_lit: int = tank.mana
	tank._tick_aura(tank.DYNAMITE_RING_LINGER * 0.5)
	check("  it burns no mana of its own - the throws pay for it",
		tank.aura_active and tank.mana == mana_lit, tank.mana)
	tank._dynamite_cooldown_left = 0.0
	tank.mana = 100
	tank.throw_dynamite(tank.position + Vector2(60, 0))
	tank._tick_aura(tank.DYNAMITE_RING_LINGER * 0.75)
	check("  each throw keeps it lit", tank.aura_active and tank.ring_by_dynamite)
	tank._tick_aura(tank.DYNAMITE_RING_LINGER * 0.5)
	check("  and it goes out a little after the last one", not tank.aura_active and not tank.ring_by_dynamite)

	# THE ROLL (0.18.0). The owner: "10% chance to toss 3 dynamite / 1% chance
	# to toss 5 sticks". One roll a throw; the every-fifth bundle and the double
	# are gone.
	check("one throw in ten is a bundle of three, one in a hundred a barrage of five, the rest one stick",
		is_equal_approx(tank.DYNAMITE_BUNDLE_CHANCE, 0.10) and is_equal_approx(tank.DYNAMITE_BARRAGE_CHANCE, 0.01)
		and tank.DYNAMITE_BUNDLE_STICKS == 3 and tank.DYNAMITE_BARRAGE_STICKS == 5
		and tank.sticks_for(0.0099, 0.01, 0.10) == 5 and tank.sticks_for(0.01, 0.01, 0.10) == 3
		and tank.sticks_for(0.1099, 0.01, 0.10) == 3 and tank.sticks_for(0.11, 0.01, 0.10) == 1)
	var roll_counts: Dictionary = {1: 0, 3: 0, 5: 0}
	for i in 100000:
		var n: int = tank.sticks_for(randf(), tank.DYNAMITE_BARRAGE_CHANCE, tank.DYNAMITE_BUNDLE_CHANCE)
		roll_counts[n] = int(roll_counts.get(n, 0)) + 1
	check("  and the dice agree: about 10,000 bundles and 1,000 barrages in 100,000 throws",
		roll_counts[3] > 9400 and roll_counts[3] < 10600 and roll_counts[5] > 850 and roll_counts[5] < 1150
		and roll_counts.size() == 3, roll_counts)
	check("  no double any more - the throw does not ask for one",
		not _func_body(_code_src("res://src/characters/tank.gd"), "func throw_dynamite(").contains("rolls_double"))

	# THE BUNDLE: three sticks in a triangle, close enough that the first sets
	# off the rest.
	tank._dynamite_cooldown_left = 0.0
	tank.mana = 100
	tank.dynamite_bundle_chance = 1.0
	var bundle_aim: Vector2 = tank.position + Vector2(0, 120)
	var bundle: Array = tank.throw_dynamite(bundle_aim)
	for d in bundle:
		(d as Dynamite).set_physics_process(false)
	var bundle_spots: Array = bundle.map(func(d): return (d as Dynamite).landing_spot())
	check("a bundle is DYNAMITE_BUNDLE_STICKS sticks round the aim",
		bundle.size() == tank.DYNAMITE_BUNDLE_STICKS
		and bundle_spots.all(func(p: Vector2) -> bool: return absf(p.distance_to(bundle_aim) - tank.DYNAMITE_BUNDLE_SPREAD) < 0.01),
		bundle_spots)
	check("  each a beat behind the last, for one throw's mana",
		bundle.size() == 3 and bundle[0].delay == 0.0 and is_equal_approx(bundle[1].delay, tank.DYNAMITE_SECOND_DELAY)
		and is_equal_approx(bundle[2].delay, tank.DYNAMITE_SECOND_DELAY * 2.0) and tank.mana == 100 - tank.dynamite_mana_cost)
	var middle: CharacterBody2D = _weapon_dummy(arena, bundle_aim)
	for d in bundle:
		(d as Dynamite).advance((d as Dynamite).delay + Dynamite.FLIGHT_SECONDS + 0.01)
	for i in 4:
		await get_tree().physics_frame
	check("  all three land lit", bundle.all(func(d) -> bool: return (d as Dynamite).state == Dynamite.State.FUSE))
	(bundle[0] as Dynamite).explode()
	for d in bundle.slice(1):
		(d as Dynamite).advance(Dynamite.CHAIN_DELAY + 0.01)
	var expected_bites: Array = [bundle[0].explosion_damage,
		roundi(bundle[1].explosion_damage * (1.0 + Dynamite.CHAIN_BONUS)), roundi(bundle[2].explosion_damage * (1.0 + Dynamite.CHAIN_BONUS))]
	check("  the first sets off the other two, and what stands in the middle is hit by all three, two of them chained",
		middle.taken == expected_bites, [middle.taken, expected_bites])
	middle.queue_free()

	# THE BARRAGE: five, in a wider ring, still going up as one.
	tank._dynamite_cooldown_left = 0.0
	tank.mana = 100
	tank.dynamite_bundle_chance = 0.0
	tank.dynamite_barrage_chance = 1.0
	var barrage_aim: Vector2 = tank.position + Vector2(0, -120)
	var barrage: Array = tank.throw_dynamite(barrage_aim)
	for d in barrage:
		(d as Dynamite).set_physics_process(false)
	var barrage_spots: Array = barrage.map(func(d): return (d as Dynamite).landing_spot())
	check("a barrage is DYNAMITE_BARRAGE_STICKS sticks in a wider ring round the aim, for one throw's mana",
		barrage.size() == tank.DYNAMITE_BARRAGE_STICKS and tank.DYNAMITE_BARRAGE_SPREAD > tank.DYNAMITE_BUNDLE_SPREAD
		and barrage_spots.all(func(p: Vector2) -> bool: return absf(p.distance_to(barrage_aim) - tank.DYNAMITE_BARRAGE_SPREAD) < 0.01)
		and tank.mana == 100 - tank.dynamite_mana_cost, barrage_spots)
	var nearest_apart: float = INF
	for a in barrage_spots:
		for b in barrage_spots:
			if a != b:
				nearest_apart = minf(nearest_apart, (a as Vector2).distance_to(b))
	check("  each within CHAIN_RADIUS of its neighbours, so the first sets off the ring",
		nearest_apart <= Dynamite.CHAIN_RADIUS, nearest_apart)
	for d in barrage:
		(d as Dynamite).queue_free()
	tank.dynamite_barrage_chance = 0.0

	# THE GEAR AND THE RING.
	tank._deactivate_aura()
	tank.equipped = {}
	tank.refresh_gear_stats()
	tank._activate_aura()
	check("without Dynamite the aura key lights the ring as ever, paid by the second",
		tank.aura_active and not tank.ring_by_dynamite)
	tank.equipped = {"weapon": "dynamite"}
	tank.refresh_gear_stats()
	check("Dynamite put on while that ring burns puts it out - attack no longer reaches it", not tank.aura_active)
	tank._dynamite_cooldown_left = 0.0
	tank.mana = 100
	tank.throw_dynamite(tank.position + Vector2(40, 0))
	check("  the next throw lights it the Dynamite's way", tank.aura_active and tank.ring_by_dynamite)
	tank.equipped = {}
	tank.refresh_gear_stats()
	check("taken off, the ring its throws lit goes out - nothing would be paying for it",
		not tank.aura_active and not tank.ring_by_dynamite)
	check("attack throws dynamite instead of toggling the aura when it is worn",
		_func_body(_code_src("res://src/characters/tank.gd"), "func attack_action(").contains(
			"if equipped_weapon_attack() == ItemData.WeaponAttack.DYNAMITE:\n\t\tthrow_dynamite("))
	check("  and the cooldown runs down in the tank's own loop",
		_func_body(_code_src("res://src/characters/tank.gd"), "func _physics_process(").contains("_dynamite_cooldown_left"))

	arena.queue_free()
	await get_tree().process_frame
	mage.free()
	warrior.free()
	tank.free()
	print("  mythic weapons: three items, the meteor, the axe out and home, the dynamite, double casts")


# =============================================================================
# THE OWNER'S ITEM MENU - every item, one click, and the level to wear it
# =============================================================================
# Day 2: "i need these items as hot keys so i can test - can you create a menu
# in hud that allows me to select and spawn items registered in the game that
# only owner can use". And, because the weapons it was for need level 22, the
# owner's own level, set on the server. Driven here through the panel's own
# doors: post_request, adopt_bag, equip_request and apply_level are Callables
# the suite swaps for stubs that write down what they were asked.

func _test_mythic_drops() -> void:
	section("MYTHIC DROPS - any enemy, the tougher the better, and a moment when one lands")

	# --- THE ODDS --------------------------------------------------------------
	# Day 2, the owner: regular mobs and bosses both drop the mythic weapons,
	# "mixed rarity but it should be super rewarding getting 1". The server
	# rolls (gamedata.roll_mythic); the game authors the odds and exports them.
	check("the mythic tier is 6", GameConstants.MYTHIC_TIER == 6
		and GameConstants.rarity_name(GameConstants.MYTHIC_TIER) == "Mythic")
	var boss_table: Dictionary = GameConstants.MYTHIC_ODDS_BOSS_BY_TIER
	var table: Dictionary = GameConstants.MYTHIC_ODDS_BY_TIER
	check("every boss rate beats every regular rate",
		boss_table.values().max() < table.values().min(), [boss_table, table])
	var tiers: Array = table.keys()
	tiers.sort()
	var ordered: bool = tiers == [1, 2, 3, 4, 5]
	for i in range(1, tiers.size()):
		ordered = ordered and int(table[tiers[i]]) < int(table[tiers[i - 1]])
	check("every band has a rate, and a higher band always has the better odds", ordered, table)
	check("a mythic bag stays longer than any other, and inside the server's 600 seconds",
		GameConstants.MYTHIC_BAG_DESPAWN_SECONDS > GameConstants.LOOT_BAG_DESPAWN_SECONDS
		and GameConstants.MYTHIC_BAG_DESPAWN_SECONDS < 600.0, GameConstants.MYTHIC_BAG_DESPAWN_SECONDS)

	var rule := EnemyData.new()
	rule.max_loot_tier = 3
	var normal_odds: int = rule.mythic_odds()
	rule.slots_are_gear = true
	rule.max_loot_tier = 5
	var boss_odds: int = rule.mythic_odds()
	rule.mythic_odds_override = 150
	var override_odds: int = rule.mythic_odds()
	rule.grants_rewards = false
	var unpaid_odds: int = rule.mythic_odds()
	var beyond := EnemyData.new()
	beyond.max_loot_tier = 9
	check("EnemyData.mythic_odds(): the regular table by tier", normal_odds == int(table[3]), normal_odds)
	check("  the boss table for a boss", boss_odds == int(boss_table[5]), boss_odds)
	check("  the override over either", override_odds == 150, override_odds)
	check("  never for an enemy that pays nothing", unpaid_odds == 0, unpaid_odds)
	check("  and never for a tier the tables do not name", beyond.mythic_odds() == 0, beyond.mythic_odds())

	# The authored enemies, against the export the server reads.
	var gamedata: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/gamedata.json"))
	var rows: Dictionary = {}
	for row in gamedata.get("enemies", []):
		rows[str(row.get("enemy_id", ""))] = row
	var stale: Array = []
	var unpaid: Array = []
	var best_id: String = ""
	var best: int = 0
	var enemies_dir := DirAccess.open("res://data/enemies")
	for file in enemies_dir.get_files():
		if not file.ends_with(".tres"):
			continue
		var enemy: EnemyData = load("res://data/enemies/" + file) as EnemyData
		if enemy == null:
			continue
		var odds: int = enemy.mythic_odds()
		if int(rows.get(enemy.enemy_id, {}).get("mythic_odds", -1)) != odds:
			stale.append("%s: %d here, %s exported" % [enemy.enemy_id, odds, rows.get(enemy.enemy_id, {}).get("mythic_odds", "none")])
		if enemy.grants_rewards and odds <= 0:
			unpaid.append(enemy.enemy_id)
		if odds > 0 and (best == 0 or odds < best):
			best = odds
			best_id = enemy.enemy_id
	check("the export the server reads has every enemy's mythic odds, and they are current", stale.is_empty(), stale)
	check("every enemy that pays rewards can drop one", unpaid.is_empty(), unpaid)
	check("the Crowned is the best hunt in the game", best_id == "boss", [best_id, best])
	check("and the export names the tier they pay from",
		int(gamedata.get("constants", {}).get("mythic_tier", 0)) == GameConstants.MYTHIC_TIER)

	# --- THE BAG -------------------------------------------------------------
	var bag_scene: PackedScene = load("res://scene/interactables/lootbag.tscn") as PackedScene
	var plain: Node = bag_scene.instantiate()
	add_child(plain)
	var bag: Node = bag_scene.instantiate()
	add_child(bag)
	await get_tree().process_frame
	check("an ordinary bag stays %d seconds" % int(GameConstants.LOOT_BAG_DESPAWN_SECONDS),
		is_equal_approx(plain.despawn_timer.wait_time, GameConstants.LOOT_BAG_DESPAWN_SECONDS)
		and not plain.is_mythic(), plain.despawn_timer.wait_time)
	plain.free()
	bag.set_contents([{"item_id": "meteorite", "quantity": 1}])
	bag.despawn_timer.paused = true
	bag.set_mythic(true)
	check("a mythic bag stays five minutes", is_equal_approx(bag.despawn_timer.wait_time,
		GameConstants.MYTHIC_BAG_DESPAWN_SECONDS) and not bag.despawn_timer.is_stopped(), bag.despawn_timer.wait_time)
	check("  and a pause the open panel put on it holds", bag.despawn_timer.paused)
	check("  it glows mythic red", bag.glow_tier() == GameConstants.MYTHIC_TIER, bag.glow_tier())
	var pillar: Sprite2D = bag.get_node_or_null("rareglow/pillar") as Sprite2D
	check("  with the pillar raised high above the sack", pillar != null and pillar.scale == bag.MYTHIC_GLOW_SCALE
		and pillar.position.y < -bag.GLOW_PILLAR_HEIGHT, ("%s at %s" % [pillar.scale, pillar.position]) if pillar != null else "no pillar")
	check("  and a burst of sparks as it lands", bag.get_node_or_null("mythicsparks") is CPUParticles2D)
	bag.set_contents([null])
	check("taking the mythic out ends the show", not bag.is_mythic() and bag.glow_tier() == 0)
	bag.free()

	# --- THE FINDER'S MOMENT -------------------------------------------------
	# Combat._spawn_loot_bag() with the answer a mythic kill gets. A HUD and a
	# player stand in as stubs that remember what they were asked.
	for old in get_tree().get_nodes_in_group(&"lootbags"):
		old.free()
	var stub_script := GDScript.new()
	stub_script.source_code = "extends Node2D\nvar banners: Array = []\nvar shakes: Array = []\n" \
		+ "func show_mythic_banner(title: String, line: String, flash: bool = false) -> void:\n" \
		+ "\tbanners.append([title, line, flash])\n" \
		+ "func shake_camera(strength: float, seconds: float) -> void:\n" \
		+ "\tshakes.append([strength, seconds])\n"
	stub_script.reload()
	var hud_stub := Node2D.new()
	hud_stub.set_script(stub_script)
	add_child(hud_stub)
	hud_stub.add_to_group("hud")
	var finder := Node2D.new()
	finder.set_script(stub_script)
	add_child(finder)
	var hud_first: bool = get_tree().get_first_node_in_group("hud") == hud_stub
	check("(the stub is the HUD Combat finds)", hud_first)
	Combat._spawn_loot_bag({"bag_id": "mythictest", "mythic": "meteorite",
		"contents": [{"position": 0, "item_id": "meteorite", "quantity": 1}]}, finder, Vector2(40, 40))
	var spawned: Node = null
	for node in get_tree().get_nodes_in_group(&"lootbags"):
		if node.has_method("get_bag_id") and node.get_bag_id() == "mythictest":
			spawned = node
	check("a mythic kill's bag is a mythic bag", spawned != null and spawned.is_mythic())
	check("the finder gets the MYTHIC DROP banner, naming the piece, with the flash",
		hud_first and hud_stub.banners == [["MYTHIC DROP!", "Meteorite", true]], hud_stub.banners)
	check("  and a camera shake harder than any weapon's",
		finder.shakes == [[Combat.MYTHIC_SHAKE_STRENGTH, Combat.MYTHIC_SHAKE_SECONDS]]
		and Combat.MYTHIC_SHAKE_STRENGTH > 3.0, finder.shakes)
	var combat_src: String = FileAccess.get_file_as_string("res://src/systems/combat.gd")
	check("  and the mythic_drop sound", _first_code_index(combat_src, "Audio.play(\"mythic_drop\")", 0) != -1
		and Audio.SOUNDS.has("mythic_drop"))
	if spawned != null:
		spawned.free()
	Combat._spawn_loot_bag({"bag_id": "plaintest",
		"contents": [{"position": 0, "item_id": "meteorite", "quantity": 1}]}, finder, Vector2(40, 40))
	var ordinary: Node = null
	for node in get_tree().get_nodes_in_group(&"lootbags"):
		if node.has_method("get_bag_id") and node.get_bag_id() == "plaintest":
			ordinary = node
	check("a kill the server did not name a mythic gets no show",
		ordinary != null and not ordinary.is_mythic() and hud_stub.banners.size() == 1, hud_stub.banners)
	if ordinary != null:
		ordinary.free()
	hud_stub.free()
	finder.free()

	# --- EVERYONE ELSE -------------------------------------------------------
	var was_name: String = Api.username
	Api.username = "watcher"
	var hud: Node = (load("res://scene/ui/characterhud.tscn") as PackedScene).instantiate()
	hud._build_message_box()
	var red: Color = GameConstants.rarity_colour(GameConstants.MYTHIC_TIER)
	var said: String = "Tunacan found the Meteorite on The Crowned Beholder!"
	hud._read_broadcast_messages([{"kind": "mythic", "body": said, "by": "Tunacan", "at": 1700000000}], true)
	var banner: Control = hud.mythic_banner
	check("a find by somebody else puts the red banner up for everyone online",
		banner != null and (banner.get_node("rows/title") as Label).text == "MYTHIC FOUND"
		and (banner.get_node("rows/line") as Label).text == said, banner)
	check("  with no flash - that is the finder's", banner != null and banner.get_node_or_null("flash") == null)
	var last: Variant = hud._unlogged_lines.back() if not hud._unlogged_lines.is_empty() else null
	check("  and writes it into chat in the mythic red",
		last is Dictionary and last["text"] == said and last["color"] == red and int(last["at"]) == 1700000000, last)
	check("  without a second box popping under the banner", hud.message_rows.get_child_count() == 0,
		hud.message_rows.get_child_count())
	banner.free()
	hud.mythic_banner = null
	hud._read_broadcast_messages([{"kind": "mythic", "body": "watcher found the Dynamite on a Light Slime!",
		"by": "watcher", "at": 1700000001}], true)
	check("your own find is only written into chat - your game already celebrated",
		hud.mythic_banner == null and hud._unlogged_lines.back()["color"] == red)
	hud._read_broadcast_messages([{"kind": "mythic", "body": said, "by": "Tunacan", "at": 1600000000}], false)
	check("an old find a first poll catches up on is not announced", hud.mythic_banner == null)
	hud._read_broadcast_messages([{"kind": "system", "body": "Server restarting soon.", "by": "boss", "at": 1700000002}], true)
	check("an ordinary notice is still gold, with no banner",
		hud.mythic_banner == null and hud._unlogged_lines.back()["color"] == Color(1.0, 0.82, 0.42))
	hud.free()
	Api.username = was_name


func _test_the_item_menu() -> void:
	section("THE ITEM MENU - the owner's whole catalogue, spawned and worn")

	# BY PATH, NOT BY class_name. A class_name is known to a headless run only
	# after the editor has rescanned (see "A brand-new class_name is invisible
	# until the editor rescans" in CLAUDE.md), and this file naming ItemSpawner
	# made the whole suite fail to compile on a checkout the editor had not
	# opened since the menu arrived. A preload resolves by path either way.
	const Spawner := preload("res://src/ui/owner/itemspawner.gd")

	var packed: PackedScene = load("res://scene/ui/owner/itemspawner.tscn") as PackedScene
	check("itemspawner.tscn loads", packed != null and packed.can_instantiate())
	if packed == null or not packed.can_instantiate():
		return
	var was_owner: bool = Api.is_owner
	var was_role: String = Api.role
	Api.is_owner = true
	Api.role = "owner"
	var menu: Control = packed.instantiate() as Control
	add_child(menu)
	await get_tree().process_frame
	check("it is a window of its own", menu.get("_window") != null)

	# --- WHERE EVERYTHING IS LISTED ---
	var T := ItemData.Type
	var S := ItemData.EquipSlot
	var kinds: Array = [
		[_menu_item("w", T.WEAPON, S.WEAPON), "Weapons"],
		[_menu_item("h", T.ARMOR, S.HELM), "Armour"],
		[_menu_item("s", T.ARMOR, S.SHIELD), "Armour"],
		[_menu_item("a", T.ARMOR, S.AMULET), "Jewellery"],
		[_menu_item("r", T.ARMOR, S.RING), "Jewellery"],
		[_menu_item("p", T.CONSUMABLE, S.NONE, 99), "Potions and food"],
		[_menu_item("pet", T.PET), "Pets"],
		[_menu_item("fish", T.FISH), "Fishing"],
		[_menu_item("ironfishingrod", T.MATERIAL), "Fishing"],
		[_menu_item("fishingworm", T.MATERIAL, S.NONE, 99), "Fishing"],
		[_menu_item("coin", T.CURRENCY), "Currency"],
		[_menu_item("trophy", T.ARMOR, S.NONE), "Other"],
	]
	var wrong: Array = []
	for pair in kinds:
		if Spawner.category_of(pair[0]) != pair[1]:
			wrong.append("%s -> %s" % [pair[0].item_id, Spawner.category_of(pair[0])])
	check("every item is listed under what it is", wrong.is_empty(), wrong)
	check("  and every kind it can be is one of the menu's",
		kinds.all(func(pair): return Spawner.CATEGORIES.has(pair[1])))

	menu.search.text = ""
	menu.category.select(0)
	menu.refresh()
	var everything: int = ItemRegistry.get_all_items().size()
	check("All lists every item the registry loaded", menu.listed().size() == everything
		and menu.grid.get_child_count() == everything, [menu.listed().size(), everything])
	menu.search.text = "METEOR"
	menu.refresh()
	var found: Array = menu.listed().map(func(i): return i.item_id)
	check("the search reads names and ids, any case", found.has("meteorite"), found)
	menu.search.text = "double axe"
	menu.refresh()
	found = menu.listed().map(func(i): return i.item_id)
	check("  and every word of it", found == ["doubleaxe"], found)
	menu.search.text = "doubleaxe"
	menu.refresh()
	found = menu.listed().map(func(i): return i.item_id)
	check("  and the id the server and the logs call it by", found == ["doubleaxe"], found)
	menu.search.text = ""
	menu.category.select(Spawner.CATEGORIES.find("Weapons"))
	menu.refresh()
	check("a kind lists that kind and nothing else",
		not menu.listed().is_empty() and menu.listed().all(func(i): return i.type == ItemData.Type.WEAPON))
	var tiers: Array = menu.listed().map(func(i): return i.tier)
	var sorted_tiers: Array = tiers.duplicate()
	sorted_tiers.sort()
	check("  cheapest first, the mythic weapons last", tiers == sorted_tiers, tiers)
	var axe_cell: Button = menu.grid.get_node_or_null("doubleaxe") as Button
	check("a cell shows the item's picture and says what it is",
		axe_cell != null and axe_cell.icon != null and axe_cell.tooltip_text.contains("Double Axe")
		and axe_cell.tooltip_text.contains("Needs warrior") and axe_cell.tooltip_text.contains("id: doubleaxe"),
		axe_cell.tooltip_text if axe_cell != null else "")
	check("one click spawns it", axe_cell != null and axe_cell.pressed.get_connections().size() > 0)

	check("a sword comes one at a time, however many are asked for",
		Spawner.quantity_for(_menu_item("w", T.WEAPON, S.WEAPON), 40) == 1)
	check("  and potions up to their stack, never past it",
		Spawner.quantity_for(_menu_item("p", T.CONSUMABLE, S.NONE, 99), 40) == 40
		and Spawner.quantity_for(_menu_item("p", T.CONSUMABLE, S.NONE, 99), 500) == 99)

	# --- SPAWNING, through the stubs ---
	var asked: Array = []
	var adopted: Array = []
	var equipped: Array = []
	var answer: Array = [{"ok": true, "data": {"inventory": [null, {"item_id": "doubleaxe", "quantity": 1}],
		"carry_positions": [1]}}]
	menu.post_request = func(path: String, body: Dictionary) -> Dictionary:
		asked.append([path, body])
		await get_tree().process_frame
		return answer[0]
	menu.adopt_bag = func(slot_index: int, bag_cells: Array) -> void:
		adopted.append([slot_index, bag_cells])
	menu.equip_request = func(id: String, cell: int) -> bool:
		equipped.append([id, cell])
		return true

	menu.quantity.value = 5
	# A frame, as a player's next click is: the box's text follows its value a
	# frame late, and typed_quantity() reads the text.
	await get_tree().process_frame
	menu.wear_toggle.button_pressed = true
	await menu.spawn("doubleaxe")
	check("a click asks the server for it: the grant route, this character, one axe",
		asked.size() == 1 and asked[0][0] == "/api/staff/grant" and asked[0][1].get("item_id") == "doubleaxe"
		and asked[0][1].get("quantity") == 1 and asked[0][1].get("slot") == CharacterData.active_character_index,
		asked)
	check("  the bag the server sends back is adopted", adopted.size() == 1 and adopted[0][1].size() == 2)
	check("  and the axe is put on from the cell it landed in", equipped == [["doubleaxe", 1]], equipped)
	check("  and the menu says so", menu.status.text == "Added Double Axe and put it on.", menu.status.text)

	menu.wear_toggle.button_pressed = false
	await menu.spawn("doubleaxe")
	check("with \"put gear on\" off, it only goes in the bag",
		equipped.size() == 1 and menu.status.text == "Added 1 × Double Axe to your bag.", menu.status.text)
	# A potion of the suite's own, registered for the moment: the real ones'
	# pictures are in the private art pack, and a clone without it does not
	# load them.
	var potion: ItemData = _menu_item("menutest_potion", T.CONSUMABLE, S.NONE, 99)
	ItemRegistry._items[potion.item_id] = potion
	menu.wear_toggle.button_pressed = true
	await menu.spawn("menutest_potion")
	ItemRegistry._items.erase(potion.item_id)
	check("something that is not gear is never put on, and comes as many as asked",
		equipped.size() == 1 and asked[-1][1].get("item_id") == "menutest_potion"
		and asked[-1][1].get("quantity") == 5, [equipped, asked[-1]])

	# A NUMBER TYPED AND NOT ENTERED STILL COUNTS. A SpinBox keeps typed text
	# in its LineEdit until Enter or the box loses focus, and the cells take no
	# focus - so "7" typed and a potion clicked asked for whatever the box held
	# before. The same thing sent the owner's typed level 99 as the 29 already
	# in the box (5 Oct, on play.elusionrpg.com).
	ItemRegistry._items[potion.item_id] = potion
	menu.quantity.get_line_edit().text = "7"
	await menu.spawn("menutest_potion")
	ItemRegistry._items.erase(potion.item_id)
	check("a number typed into How many and not entered is the number asked for",
		asked[-1][1].get("quantity") == 7, asked[-1])

	answer[0] = {"ok": false, "status": 409, "error": "Your backpack is full."}
	var adopted_before: int = adopted.size()
	await menu.spawn("meteorite")
	check("a refusal is said in the server's words, and nothing is adopted",
		menu.status.text == "Your backpack is full." and adopted.size() == adopted_before, menu.status.text)

	Api.is_owner = false
	var asked_before: int = asked.size()
	await menu.spawn("meteorite")
	check("anyone but the owner is told it is the owner's, and nothing is asked",
		asked.size() == asked_before and menu.status.text.contains("owner"), menu.status.text)
	Api.is_owner = true

	# THE LEVEL LIVES IN THE GM PANEL'S TESTING TAB NOW, with the other things
	# the owner does to their own character (_test_the_gm_panel_sets_a_level).
	check("the level is not set from here any more - it is the GM panel's",
		menu.get_node_or_null("%levelbox") == null and not menu.has_method("set_level"))

	# --- THE CHARACTER'S HALF ---
	var warrior: Node = (load("res://scene/characters/warrior.tscn") as PackedScene).instantiate()
	warrior._set_stat_curve()
	warrior.equipped = {}
	warrior.level = 3
	warrior.hp = 5
	warrior.apply_server_level({"level": 22, "xp": 0, "xp_to_next": 777, "hp": 9999, "mana": 3, "stamina": 40})
	check("a character copies a level the server set: level, XP and the next step",
		warrior.level == 22 and warrior.xp == 0 and warrior.xp_next == 777)
	check("  the maxima follow the level, and the pools are the server's, never over the maxima",
		warrior.max_hp == PlayerStats.max_for(warrior.hp_base, warrior.hp_per_lvl, 22)
		and warrior.hp == warrior.max_hp and warrior.mana == 3 and warrior.stamina == 40, [warrior.hp, warrior.max_hp])
	warrior.free()

	var said: Array = []
	var listener := func(r): said.append(r)
	CharacterData.carry_adopted.connect(listener)
	var saved_slots = CharacterData.character_slots.duplicate(true)
	var saved_index: int = CharacterData.active_character_index
	CharacterData.character_slots = [{"character": "warrior", "inventory": []}, null, null, null]
	CharacterData.active_character_index = 0
	var cells: Array = [{"item_id": "doubleaxe", "quantity": 1}, null]
	var landed: bool = CharacterData.adopt_granted_bag(0, cells, null)
	var bag = CharacterData.character_slots[0].get("inventory", [])
	CharacterData.carry_adopted.disconnect(listener)
	CharacterData.character_slots = saved_slots
	CharacterData.active_character_index = saved_index
	check("the granted bag lands on the character", landed and bag is Array and bag.size() == 2
		and bag[0] is Dictionary and bag[0].get("item_id") == "doubleaxe")
	check("  without \"your backpack was updated by the server\" - you asked", said.is_empty(), said)

	# --- THE DOOR, on the real HUD built out of the tree ---
	var hud: Node = (load("res://scene/ui/characterhud.tscn") as PackedScene).instantiate()
	var row: Control = hud.get_node_or_null("%staffrow") as Control
	Api.role = "mod"
	Api.is_owner = false
	hud._add_owner_button()
	check("a mod has no Items button", row != null and not row.has_node("itemsbutton"))
	Api.role = "owner"
	Api.is_owner = true
	hud._add_owner_button()
	check("and nor does the owner any more - it opens from the GM panel's Testing tab",
		row != null and row.has_node("ownerbutton") and not row.has_node("itemsbutton"))
	check("  where a button opens it, through the HUD that owns it",
		FileAccess.get_file_as_string("res://scene/ui/owner/ownerpanel.tscn").contains("[node name=\"cataloguebutton\"")
		and _code_only(FileAccess.get_file_as_string("res://src/ui/owner/ownerpanel.gd")).contains("hud.toggle_item_spawner()"))
	hud.item_spawner = menu
	menu.visible = true
	check("Escape counts the menu as open", hud.is_panel_open())
	hud.hide_panel()
	check("  and closes it", not menu.visible)
	hud.item_spawner = null
	hud.free()

	menu.queue_free()
	Api.is_owner = was_owner
	Api.role = was_role
	await get_tree().process_frame
	print("  item menu: every item, searchable, spawned and worn, as many as typed; owner only")


# =============================================================================
# THE GM PANEL SETS YOUR LEVEL
# =============================================================================
# 5 Oct, on play.elusionrpg.com: the owner typed 99 into the Items window's
# level box, pressed Set level, and was told "Level 29, from 29". A SpinBox
# keeps typed text in its LineEdit until Enter or until it loses focus, and the
# button took no focus, so the request carried the 29 already in the box. The
# owner's call, the same day: the level belongs in the GM panel, under Testing,
# beside the gold and the item rows - which are plain LineEdits, read as typed
# at the moment the button is pressed.

func _test_the_gm_panel_sets_a_level() -> void:
	section("GM PANEL - Testing sets your level, as typed")

	var packed: PackedScene = load("res://scene/ui/owner/ownerpanel.tscn") as PackedScene
	var panel: Control = packed.instantiate() as Control
	add_child(panel)
	await get_tree().process_frame

	var box: LineEdit = panel.get_node_or_null("%levelinput") as LineEdit
	var button: Button = panel.get_node_or_null("%levelbutton") as Button
	var testing: Node = panel.get_node_or_null("frame/margin/rows/tabsscroll/ownertabs/testing")
	check("the Testing tab has a level box and a Set level button",
		box != null and button != null and testing != null
		and testing.is_ancestor_of(box) and testing.is_ancestor_of(button))
	if box == null or button == null:
		panel.queue_free()
		return
	check("  the button sends it, and so does Enter in the box",
		button.pressed.get_connections().size() > 0 and box.text_submitted.get_connections().size() > 0)

	var asked: Array = []
	var applied: Array = []
	var answer: Array = [{"ok": true, "data": {"level": 99, "was": 29, "xp": 0, "xp_to_next": 12,
		"hp": 900, "mana": 800, "stamina": 300}}]
	panel.post_request = func(path: String, body: Dictionary) -> Dictionary:
		asked.append([path, body])
		await get_tree().process_frame
		return answer[0]
	panel.apply_level = func(data: Dictionary) -> void:
		applied.append(data)
	var was_owner: bool = Api.is_owner
	Api.is_owner = true

	# THE CATALOGUE BUTTON opens the HUD's item window. A stand-in HUD in the
	# group, so the press can be counted without building the real one.
	var catalogue: Button = panel.get_node_or_null("%cataloguebutton") as Button
	check("the Testing tab opens the item catalogue",
		catalogue != null and testing.is_ancestor_of(catalogue)
		and catalogue.pressed.get_connections().size() > 0)
	var hud_shape := GDScript.new()
	hud_shape.source_code = "extends Node\nvar opened: int = 0\nfunc toggle_item_spawner() -> void:\n\topened += 1\n"
	hud_shape.reload()
	var stand_in := Node.new()
	stand_in.set_script(hud_shape)
	add_child(stand_in)
	stand_in.add_to_group("hud")
	if catalogue != null:
		catalogue.pressed.emit()
	check("  pressing it asks the HUD to open it", stand_in.get("opened") == 1, stand_in.get("opened"))
	stand_in.queue_free()

	# TYPED, NOT ENTERED, THEN PRESSED - exactly what failed.
	box.text = "99"
	await panel._on_level_pressed()
	check("a level typed and not entered is the level asked for: the owner's route, this character",
		asked.size() == 1 and asked[0][0] == "/api/staff/level" and asked[0][1].get("level") == 99
		and asked[0][1].get("slot") == CharacterData.active_character_index, asked)
	check("  the character takes the server's answer", applied.size() == 1 and applied[0].get("level") == 99)
	check("  and the panel says what changed",
		panel.results != null and panel.results.get_parsed_text().contains("Level 99, from 29"),
		panel.results.get_parsed_text() if panel.results != null else "")

	for bad in ["", "abc", "0", "-5", "2.5"]:
		box.text = bad
		await panel._on_level_pressed()
	check("an empty box, words, 0, a minus and a fraction are refused here, and nothing is asked",
		asked.size() == 1, asked.size())
	check("  and the box holds two digits, so 100 cannot be typed (the server's top is %d)" % panel.LEVEL_MAX,
		box.max_length == 2 and panel.LEVEL_MAX == 99)

	answer[0] = {"ok": false, "status": 400, "error": "level must be 1-99"}
	box.text = "50"
	await panel._on_level_pressed()
	check("a refusal is said in the server's words, and nothing is applied",
		applied.size() == 1 and panel.results.get_parsed_text().contains("level must be 1-99"))

	Api.is_owner = false
	box.text = "50"
	var asked_before: int = asked.size()
	await panel._on_level_pressed()
	check("anyone but the owner is told it is the owner's, and nothing is asked",
		asked.size() == asked_before and panel.results.get_parsed_text().contains("owner's"))
	Api.is_owner = was_owner

	panel.queue_free()
	await get_tree().process_frame
	print("  the GM panel's Testing tab sets your level, read as typed, owner only")


func _test_the_gm_panel_sets_skills() -> void:
	section("GM PANEL - Testing sets your skill levels, one or all six")

	# The owner, 6 Oct: "i want full control of my stats in admin panel so i can
	# do more testing". The level row's twin, for the six skills.
	var packed: PackedScene = load("res://scene/ui/owner/ownerpanel.tscn") as PackedScene
	var panel: Control = packed.instantiate() as Control
	add_child(panel)
	await get_tree().process_frame

	var pick: OptionButton = panel.get_node_or_null("%skillpick") as OptionButton
	var box: LineEdit = panel.get_node_or_null("%skillinput") as LineEdit
	var button: Button = panel.get_node_or_null("%skillbutton") as Button
	var testing: Node = panel.get_node_or_null("frame/margin/rows/tabsscroll/ownertabs/testing")
	check("the Testing tab has a skill picker, a level box and a Set skill button",
		pick != null and box != null and button != null and testing != null
		and testing.is_ancestor_of(pick) and testing.is_ancestor_of(box) and testing.is_ancestor_of(button))
	if pick == null or box == null or button == null:
		panel.queue_free()
		return
	check("  the button sends it, and so does Enter in the box",
		button.pressed.get_connections().size() > 0 and box.text_submitted.get_connections().size() > 0)

	var ids: Array = []
	for i in pick.item_count:
		ids.append(str(pick.get_item_metadata(i)))
	var six: Array = GameConstants.SKILL_XP_GROWTH.keys()
	var named: Array = ids.slice(1)
	named.sort()
	six.sort()
	check("  it offers all six skills by the names the game and the server use, and \"all\" first",
		ids.size() == 7 and ids[0] == "all" and named == six, ids)
	check("  and opens on all of them", panel.chosen_skill() == "all", panel.chosen_skill())

	var asked: Array = []
	var applied: Array = []
	var answer: Array = [{"ok": true, "data": {"slot": 0, "level": 40,
		"skills": {"agility": {"level": 40, "xp": 0, "xp_next": 900, "was": 7}}}}]
	panel.post_request = func(path: String, body: Dictionary) -> Dictionary:
		asked.append([path, body])
		await get_tree().process_frame
		return answer[0]
	panel.apply_skills = func(data: Dictionary) -> void:
		applied.append(data)
	var was_owner: bool = Api.is_owner
	Api.is_owner = true

	pick.select(ids.find("agility"))
	box.text = "40"
	await panel._on_skill_pressed()
	check("the skill picked and the level typed are what is asked: the owner's route, this character",
		asked.size() == 1 and asked[0][0] == "/api/staff/skill" and asked[0][1].get("skill") == "agility"
		and asked[0][1].get("level") == 40 and asked[0][1].get("slot") == CharacterData.active_character_index,
		asked)
	check("  the character takes the server's answer", applied.size() == 1
		and applied[0].get("skills", {}).has("agility"))
	check("  and the panel says what changed",
		panel.results != null and panel.results.get_parsed_text().contains("Agility 40, from 7"),
		panel.results.get_parsed_text() if panel.results != null else "")

	answer[0] = {"ok": true, "data": {"slot": 0, "level": 99, "skills": {}}}
	pick.select(0)
	box.text = "99"
	await panel._on_skill_pressed()
	check("\"all\" asks for every skill at once, and says so",
		asked.size() == 2 and asked[1][1].get("skill") == "all"
		and panel.results.get_parsed_text().contains("Every skill is level 99"), asked)

	for bad in ["", "abc", "0", "-5", "2.5"]:
		box.text = bad
		await panel._on_skill_pressed()
	check("an empty box, words, 0, a minus and a fraction are refused here, and nothing is asked",
		asked.size() == 2, asked.size())
	check("  and the box holds two digits, so 100 cannot be typed (the server's top is %d)" % panel.SKILL_MAX,
		box.max_length == 2 and panel.SKILL_MAX == 99)

	answer[0] = {"ok": false, "status": 400, "error": "level must be 1-99"}
	box.text = "50"
	await panel._on_skill_pressed()
	check("a refusal is said in the server's words, and nothing is applied",
		applied.size() == 2 and panel.results.get_parsed_text().contains("level must be 1-99"))

	Api.is_owner = false
	box.text = "50"
	var asked_before: int = asked.size()
	await panel._on_skill_pressed()
	check("anyone but the owner is told it is the owner's, and nothing is asked",
		asked.size() == asked_before and panel.results.get_parsed_text().contains("owner's"))
	Api.is_owner = was_owner
	panel.queue_free()

	# --- THE CHARACTER'S HALF ---
	var warrior: Node = (load("res://scene/characters/warrior.tscn") as PackedScene).instantiate()
	warrior.attack = 2
	warrior.attack_xp = 55
	warrior.cooking = 4
	warrior.apply_server_skills({"skills": {
		"attack": {"level": 60, "xp": 0, "xp_next": 1234, "was": 2},
		"agility": {"level": 99, "xp": 0, "xp_next": 0, "was": 1},
		"defense": {"level": 99, "xp": 0, "xp_next": 77, "was": 1},
		"strength": {"level": 50, "xp": 0, "xp_next": 10, "was": 1},
	}})
	check("a character copies the skills the server set: level, no XP into it, the next step",
		warrior.attack == 60 and warrior.attack_xp == 0 and warrior.attack_xp_next == 1234,
		[warrior.attack, warrior.attack_xp, warrior.attack_xp_next])
	check("  a missing next step is worked out from the skill's own curve",
		warrior.agility == 99 and warrior.agility_xp_next == warrior.xp_needed_for_skill_id("agility", 99),
		[warrior.agility, warrior.agility_xp_next])
	check("  a skill it did not name is left where it was", warrior.cooking == 4, warrior.cooking)
	check("  and a name that is not a skill sets nothing", warrior.get("strength") == null)
	check("  the new levels are what the fight reads: attack speed and the defense tier",
		is_equal_approx(warrior.get_attack_speed_multiplier(), PlayerStats.attack_speed_multiplier(99))
		and warrior._get_defense_tier()["name"] == PlayerStats.defense_tier(99)["name"],
		[warrior.get_attack_speed_multiplier(), warrior._get_defense_tier()])
	warrior.free()
	await get_tree().process_frame
	print("  the GM panel's Testing tab sets your skills, one or all, owner only")


# =============================================================================
# THE BULLET-HELL ZONE (0.22.0)
# =============================================================================

func _test_the_bullet_zone() -> void:
	section("THE BULLET-HELL ZONE (0.22.0) - the Field's orbs: one draw, your hits only, stopped by walls")
	const Targets := preload("res://src/shared/targets.gd")
	# THE FAMILIES' OWN VOLLEYS: since 0.84.0 an element monster fires its
	# element's kit (elementkit.gd, _test_monsters_fire_their_element); these
	# checks are of the volley each family fires without one.
	const Kit := preload("res://src/enemies/elementkit.gd")
	Kit.family_only = true

	check("the Field is the bullet-hell zone", _root_property("res://scene/field.tscn", &"bullet_zone") == true)
	# EVERY ELEMENT ITS OWN PATTERN, EVERYWHERE (0.93.0). The owner: "i want each
	# element to have different patterns", and asked where, "Everywhere, full
	# strength" - so the Big Field and its crypt are a bullet zone too.
	check("  and so is the Big Field, crypt and all, since 0.93.0",
		_root_property("res://scene/bigfield.tscn", &"bullet_zone") == true)
	check("orbs are drawn unshaded, so the crypt's CanvasModulate cannot swallow them",
		BulletField.SHADER_CODE.contains("render_mode unshaded"))
	var drawn := BulletField.new()
	add_child(drawn)
	var drawer: MultiMeshInstance2D = drawn.get_node_or_null(^"bullets") as MultiMeshInstance2D
	check("orbs are not physics-interpolated: they move every frame, and the editor warned (0.23.1)",
		drawer != null and drawer.physics_interpolation_mode == Node.PHYSICS_INTERPOLATION_MODE_OFF
		and not drawer.is_physics_interpolated())
	drawn.queue_free()
	check("no orb passes through after a hit any more, and the hitbox is 6 px - the owner's \"more projectiles to hit player\" (0.25.3)",
		is_zero_approx(BulletZone.CHIP_MERCY) and is_equal_approx(BulletZone.HITBOX_RADIUS, 6.0),
		[BulletZone.CHIP_MERCY, BulletZone.HITBOX_RADIUS])
	var culled := BulletField.new()
	add_child(culled)
	culled.bounds = Rect2(-64, 600, 1600, 700)
	var box: AABB = culled._multimesh.custom_aabb
	check("the renderer is told the bullets are on the floor, wherever the floor is (the Field drew no orbs without it)",
		box.has_point(Vector3(1500, 1250, 0)) and box.has_point(Vector3(-60, 610, 0)), box)
	culled.queue_free()
	check("an orb wears its element's colour, lifted toward white",
		BulletZone.shot_colour(Element.Type.ICE).is_equal_approx(
			Element.colour_for(Element.Type.ICE).lerp(Color.WHITE, 0.2)))

	# --- the field on its own -------------------------------------------------
	var far := Vector2(9999, 9999)
	var f := BulletField.new()
	add_child(f)
	f.bounds = Rect2(-500, -500, 1000, 1000)
	f.spawn(Vector2.ZERO, 0.0, 100.0, Color.RED, false, 0.0, 0.0, 10.0, 7, Element.Type.FIRE)
	f.step(0.5, far, 3.0, 0.0, false)
	check("an orb flies its own line at its own speed",
		f.count == 1 and f.position_of(0).distance_to(Vector2(50, 0)) < 0.01, f.position_of(0))
	var result: Vector2i = f.step(0.5, Vector2(100, 0), 3.0, 0.0, false)
	check("one that reaches the hitbox is a hit, carrying its damage and element, and is spent",
		result.x == 1 and f.hits == [Vector2i(7, Element.Type.FIRE)] and f.count == 0, [result, f.hits, f.count])
	f.spawn(Vector2.ZERO, 0.0, 100.0, Color.RED, false, 0.0, 0.0, 10.0, 7, 0)
	f.step(1.0, Vector2(100, 0), 3.0, 0.0, true)
	check("  while untouchable it passes through and flies on", f.count == 1 and f.hits.is_empty())
	f.step(5.0, far, 3.0, 0.0, false)
	check("  and the floor's edge ends it", f.count == 0)

	for k in 3:
		f.spawn(Vector2(0, k * 50), 0.0, 10.0, Color.RED, false, 0.0, 0.0, 10.0, k + 1, k)
	f.step(0.1, Vector2(1, 50), 3.0, 0.0, false)
	var left: Array = []
	for i in f.count:
		left.append([f.damage_of(i), f.element_of(i), roundi(f.position_of(i).y)])
	left.sort()
	check("taking one out of the middle leaves the others their own damage, element and place",
		f.count == 2 and left == [[1, 0, 0], [3, 2, 100]], left)
	f.clear()

	var on_time := BulletField.new()
	var late := BulletField.new()
	add_child(on_time)
	add_child(late)
	on_time.bounds = f.bounds
	late.bounds = f.bounds
	# A curving one, the hard case: on time and stepped in uneven frames, or
	# fired 0.25 s late and caught up in one go.
	on_time.spawn(Vector2.ZERO, 0.3, 80.0, Color.WHITE, false, 0.6)
	for frame in [0.016, 0.05, 0.034, 0.1, 0.05]:
		on_time.step(frame, far, 3.0, 0.0, false)
	late.spawn(Vector2.ZERO, 0.3, 80.0, Color.WHITE, false, 0.6, 0.25)
	late.step(0.0, far, 3.0, 0.0, false)
	check("a shot fired 0.25 s late is caught up to where one fired on time is - every screen draws the same orb",
		on_time.position_of(0).distance_to(late.position_of(0)) < 0.05,
		[on_time.position_of(0), late.position_of(0)])
	on_time.queue_free()
	late.queue_free()

	# 0.25.0: an orb that settles - slows evenly to a stop and lies there.
	var even := BulletField.new()
	var chopped := BulletField.new()
	add_child(even)
	add_child(chopped)
	even.bounds = f.bounds
	chopped.bounds = f.bounds
	even.spawn_settling(Vector2.ZERO, 0.0, 150.0, Color.GREEN, 120.0, 3.0, 4, 0, true)
	chopped.spawn_settling(Vector2.ZERO, 0.0, 150.0, Color.GREEN, 120.0, 3.0, 4, 0, true)
	even.step(2.0, far, 3.0, 0.0, false)
	for frame in [0.016, 0.05, 0.3, 0.034, 0.1, 0.3, 0.5, 0.4]:
		chopped.step(frame, far, 3.0, 0.0, false)
	check("a settling orb slows to a stop exactly where it was told, however the time is cut into frames (0.25.0)",
		even.position_of(0).distance_to(Vector2(120, 0)) < 0.01 and chopped.position_of(0).distance_to(Vector2(120, 0)) < 0.01
		and even.velocity_of(0) == Vector2.ZERO and chopped.velocity_of(0) == Vector2.ZERO,
		[even.position_of(0), chopped.position_of(0)])
	var half := BulletField.new()
	add_child(half)
	half.bounds = f.bounds
	half.spawn_settling(Vector2.ZERO, 0.0, 150.0, Color.GREEN, 120.0, 3.0)
	half.step(0.8, far, 3.0, 0.0, false)
	check("  slowing evenly on the way: halfway through its time it has gone three quarters of the way",
		absf(half.position_of(0).x - 90.0) < 0.01 and absf(half.velocity_of(0).length() - 75.0) < 0.01, half.position_of(0))
	half.queue_free()
	var solid: float = even._buffer[11]
	even.step(2.3, far, 3.0, 0.0, false)
	var fading: float = even._buffer[11]
	check("  it lies there for its 3 s, and fades over the last %.2f s of them" % BulletField.FADE_SECONDS,
		even.count == 1 and even.position_of(0).distance_to(Vector2(120, 0)) < 0.01
		and is_equal_approx(solid, 1.0) and fading > 0.0 and fading < 0.5, [even.count, solid, fading])
	even.step(0.5, far, 3.0, 0.0, false)
	check("  then it is gone", even.count == 0, even.count)
	var mine: Vector2 = chopped.position_of(0)
	var mine_hit: Vector2i = chopped.step(0.1, mine, 3.0, 0.0, false)
	check("  and a player who walks onto it is hit, and it is spent", mine_hit.x == 1 and chopped.count == 0, mine_hit)
	even.queue_free()
	chopped.queue_free()

	var cells := PackedByteArray()
	cells.resize(100)
	cells[5 * 10 + 6] = 1
	f.set_walls(cells, Vector2.ZERO, 8.0, Vector2i(10, 10))
	f.spawn(Vector2(4, 44), 0.0, 100.0, Color.RED)
	f.spawn(Vector2(4, 36), 0.0, 100.0, Color.RED)
	f.step(0.3, far, 3.0, 0.0, false)
	check("orbs fly on until a wall", f.count == 2)
	f.step(0.2, far, 3.0, 0.0, false)
	check("  the one that flies into a wall cell is gone, and the one beside it is not",
		f.count == 1 and roundi(f.position_of(0).y) == 36, [f.count, f.position_of(0)])
	f.queue_free()

	# --- the zone, and the player it hurts -----------------------------------
	var others: Array = get_tree().get_nodes_in_group(&"player")
	for o in others:
		o.remove_from_group(&"player")
	var world := Node2D.new()
	add_child(world)
	var zone := BulletZone.new()
	world.add_child(zone)
	zone.set_process(false)
	var dummy := ZoneDummy.new()
	dummy.position = Vector2(-30000, -30000)
	dummy.add_to_group(&"player")
	world.add_child(dummy)
	check("the zone is found from anything in its area", BulletZone.find(dummy) == zone)

	var body: Vector2 = Targets.body_point(dummy)
	zone.field.spawn(body + Vector2(-2, 0), 0.0, 1.0, Color.RED, false, 0.0, 0.0, 6.0, 9, Element.Type.ICE)
	zone.field.spawn(body + Vector2(2, 0), 0.0, 1.0, Color.RED, false, 0.0, 0.0, 6.0, 4, Element.Type.ICE)
	zone._process(0.01)
	check("orbs that reach the body hurt through take_damage, with the element: every one of a frame lands (0.25.3)",
		dummy.taken == [[9, Element.Type.ICE], [4, Element.Type.ICE]], dummy.taken)
	check("  and every orb that touched is spent", zone.field.count == 0)
	zone.field.spawn(body, 0.0, 1.0, Color.RED, false, 0.0, 0.0, 6.0, 9, Element.Type.ICE)
	zone._process(0.01)
	check("the next orb lands at once - nothing passes through after a hit",
		dummy.taken.size() == 3 and zone.field.count == 0, [dummy.taken, zone.field.count])
	zone.field.spawn(body + Vector2(7, 0), 0.0, 0.0, Color.RED, false, 0.0, 0.0, 6.0, 2, 0)
	zone.field.spawn(body + Vector2(0, -11), 0.0, 0.0, Color.RED, false, 0.0, 0.0, 6.0, 1, 0)
	zone._process(0.01)
	check("an orb across the middle of the body lands (7 px off; 3 px of hitbox let it by), one 11 px off does not",
		dummy.taken.size() == 4 and int(dummy.taken[3][0]) == 2 and zone.field.count == 1,
		[dummy.taken, zone.field.count])
	zone.field.clear()
	dummy.is_dying = true
	zone.field.spawn(body, 0.0, 1.0, Color.RED, false, 0.0, 0.0, 6.0, 9, 0)
	zone._process(0.01)
	check("a dying player is not hit again", dummy.taken.size() == 4)
	dummy.is_dying = false
	zone.field.clear()

	zone.fire_fan(Vector2(100, 0), PI, 3, 0.5, 150.0, 5, Element.Type.DARK)
	var angles: Array = []
	for i in zone.field.count:
		angles.append(snappedf((zone.field.position_of(i) - Vector2(100, 0)).angle(), 0.01))
	check("a fan is its orbs spread evenly about the aim",
		zone.field.count == 3 and zone.field.damage_of(0) == 5 and zone.field.element_of(0) == Element.Type.DARK
		and zone.field.colour_of(0).is_equal_approx(BulletZone.shot_colour(Element.Type.DARK)), angles)
	zone.field.clear()

	# --- walls from the physics world, and a door that opens -------------------
	var wall := StaticBody2D.new()
	wall.collision_layer = 1
	var wall_shape := CollisionShape2D.new()
	var wall_rect := RectangleShape2D.new()
	wall_rect.size = Vector2(16, 64)
	wall_shape.shape = wall_rect
	wall.add_child(wall_shape)
	wall.position = Vector2(-29900, -30000)
	world.add_child(wall)
	zone.field.bounds = Rect2(-30200, -30200, 400, 400)
	zone._start_walls()
	await get_tree().physics_frame
	await get_tree().physics_frame
	zone.build_all_walls()
	check("the wall grid is solid where a body on layer 1 stands, and open beside it",
		zone.walls_ready() and zone.field.is_wall(Vector2(-29900, -30000))
		and not zone.field.is_wall(Vector2(-29950, -30000)))
	zone.field.spawn(Vector2(-29960, -30000), 0.0, 120.0, Color.RED)
	for frame in 60:
		zone.field.step(1.0 / 60.0, far, 3.0, 0.0, false)
	check("  so an orb fired at it stops there", zone.field.count == 0)

	var door: Node2D = (load("res://scene/interactables/spikedoor.tscn") as PackedScene).instantiate()
	door.position = Vector2(-30100, -30100)
	world.add_child(door)
	door.raised_changed.connect(zone._on_door_changed.bind(door))
	for i in 3:
		await get_tree().physics_frame
	zone._start_walls()
	zone.build_all_walls()
	var closed: bool = zone.field.is_wall(Vector2(-30100, -30100))
	door.call("set_raised", false)
	await get_tree().create_timer(float(door.get("travel_seconds")) + 0.15).timeout
	check("a raised spike door is a wall, and once lowered it is not",
		closed and not zone.field.is_wall(Vector2(-30100, -30100)), closed)

	# --- the Bush Sniper -------------------------------------------------------
	var shots := Node2D.new()
	shots.add_to_group(&"projectiles")
	world.add_child(shots)
	var sn: BaseEnemy = (load("res://scene/enemy/darkbushsniper.tscn") as PackedScene).instantiate()
	sn.position = Vector2(-30100, -30000)
	world.add_child(sn)
	await get_tree().process_frame
	sn.player = dummy
	sn.attack_direction = "right"
	zone.field.clear()
	sn.call("fire_projectile")
	await get_tree().process_frame
	var dark_arrow: int = (sn.enemy_data as EnemyData).projectile_damage
	var helix_hit: int = roundi(dark_arrow * 0.35)
	var helix: Array[int] = []
	for i in zone.field.count:
		if zone.field.damage_of(i) == helix_hit:
			helix.append(i)
	var arrow: Node = shots.get_child(0) if shots.get_child_count() == 1 else null
	check("a sniper in the zone looses its own arrow, slowed to 160 px/s, with a helix of 2 orbs (0.24.0)",
		arrow != null and is_equal_approx(float(arrow.get("speed")), 160.0) and helix.size() == 2,
		[shots.get_child_count(), helix.size()])
	check("  the orbs in its element, each 35%% of its arrow (%d -> %d)" % [dark_arrow, helix_hit],
		helix.size() == 2 and zone.field.element_of(helix[0]) == Element.Type.DARK)
	var nearest_aim: float = INF
	for i in helix:
		var to_body: float = (Targets.body_point(dummy) - zone.field.anchor_of(i)).angle()
		nearest_aim = minf(nearest_aim, absf(angle_difference(zone.field.velocity_of(i).angle(), to_body)))
	check("  winding round the arrow's line, which aims at the player's body", nearest_aim < 0.05, nearest_aim)
	zone.field.step(0.15, Vector2(99999, 99999), 3.0, 0.0, false)
	var sides: Array[float] = []
	for i in helix:
		var off: Vector2 = zone.field.position_of(i) - zone.field.anchor_of(i)
		sides.append(off.dot(zone.field.velocity_of(i).normalized().orthogonal()))
	check("  weaving up to 12 px either side of it, on opposite sides",
		sides.size() == 2 and absf(sides[0]) > 8.0 and absf(sides[0]) <= 12.01 and sides[0] * sides[1] < 0.0, sides)
	var wake: BulletWake = arrow.get_node_or_null(^"wake") as BulletWake if arrow != null else null
	var shed_from: int = zone.field.count
	if wake != null:
		wake.shed_once(Vector2(-30000, -30000), Vector2.LEFT)
	var backs: Array = []
	for i in range(shed_from, zone.field.count):
		backs.append(snappedf(zone.field.velocity_of(i).angle(), 0.01))
	backs.sort()
	check("the arrow sheds a wake: pairs flying back and out, a < behind an arrow flying left",
		wake != null and backs.size() == 2 and is_equal_approx(backs[0], -0.55) and is_equal_approx(backs[1], 0.55)
		and zone.field.damage_of(shed_from) == roundi(dark_arrow * 0.2), backs)
	zone.queue_free()
	await get_tree().process_frame
	zone = null
	var before_shots: int = shots.get_child_count()
	sn.call("fire_projectile")
	await get_tree().process_frame
	var plain: Node = shots.get_child(shots.get_child_count() - 1) if shots.get_child_count() > before_shots else null
	check("the same sniper with no zone in its area fires its plain arrow, as everywhere but the Field",
		plain != null and is_equal_approx(float(plain.get("speed")), 400.0) and plain.get_node_or_null(^"wake") == null,
		shots.get_child_count() - before_shots)
	Kit.family_only = false
	world.queue_free()
	for o in others:
		if is_instance_valid(o):
			o.add_to_group(&"player")
	await get_tree().process_frame


func _test_the_bullet_zone_is_shared() -> void:
	section("THE BULLET-HELL ZONE - a volley is shared as where and which way, never how hard")
	var others: Array = get_tree().get_nodes_in_group(&"player")
	for o in others:
		o.remove_from_group(&"player")

	# The leader: its sniper's volley goes out in the next tick.
	var world: Node2D = _sm_world()
	var zone := BulletZone.new()
	world.add_child(zone)
	zone.set_process(false)
	var sn: BaseEnemy = world.get_node("enemies/sn1")
	var dummy := ZoneDummy.new()
	dummy.position = Vector2(-19950, -20000)
	dummy.add_to_group(&"player")
	world.add_child(dummy)
	var link := FakeLink.new()
	link.area = SM_AREA
	link.leader = 1
	add_child(link)
	var sync: Node = _sm_sync(link)
	world.add_child(sync)
	await get_tree().process_frame
	sn.player = dummy
	sn.attack_direction = "right"
	link.sent_world.clear()
	sn.call("fire_projectile")
	sync.tick_lead()
	var volley: Dictionary = {}
	for event in _sm_last_world(link).get("ev", []):
		if str(event.get("k", "")) == "b":
			volley = event
	var shots_sent: int = 0
	for event in _sm_last_world(link).get("ev", []):
		if str(event.get("k", "")) == "p" and int(event.get("id", -1)) == sn.net_id:
			shots_sent += 1
	check("the leader's volley goes to the others as {k: b, id, x, y, a}",
		int(volley.get("id", -1)) == sn.net_id and volley.has("a") and volley.has("x")
		and not volley.has("d") and zone.field.count >= 2, volley)
	check("  and its arrow is not sent again as a shot: the volley brings it (0.24.0)", shots_sent == 0, shots_sent)
	world.queue_free()
	link.queue_free()
	await get_tree().process_frame

	# A follower: the volley is fired by its own copy of the monster.
	var world2: Node2D = _sm_world()
	var zone2 := BulletZone.new()
	world2.add_child(zone2)
	zone2.set_process(false)
	var sn2: BaseEnemy = world2.get_node("enemies/sn1")
	var fs2: BaseEnemy = world2.get_node("enemies/fs1")
	var link2 := FakeLink.new()
	link2.me = 2
	add_child(link2)
	var sync2: Node = _sm_sync(link2)
	world2.add_child(sync2)
	await get_tree().process_frame
	link2.lead_changed.emit(SM_AREA, 1, 1)
	sync2._enemies[7] = sn2
	sync2._enemies[8] = fs2
	var shots2: Node = world2.get_node("shots")
	var shots2_before: int = shots2.get_child_count()
	sync2.apply_world({"ev": [{"k": "b", "id": 7, "x": -20090.0, "y": -20000.0, "a": 0.25, "d": 9999}]})
	await get_tree().process_frame
	var helix2: int = 0
	for i in zone2.field.count:
		if zone2.field.damage_of(i) == int(sn2.call("orb_damage")) \
				and zone2.field.anchor_of(i).distance_to(Vector2(-20090, -20000)) < 6.0:
			helix2 += 1
	check("a follower fires the leader's volley from where it left, which way it went - its arrow and helix",
		helix2 == 2 and shots2.get_child_count() == shots2_before + 1,
		[helix2, shots2.get_child_count() - shots2_before])
	check("  with its own copy's damage: anything the leader adds is ignored",
		zone2.field.damage_of(0) == int(sn2.call("orb_damage")) and zone2.field.damage_of(0) < 9999,
		zone2.field.damage_of(0))
	var before: int = zone2.field.count
	sync2.apply_world({"ev": [{"k": "b", "id": 99, "x": 0.0, "y": 0.0, "a": 0.0}]})
	check("  one this game does not have fires nothing", zone2.field.count == before, zone2.field.count)

	# 0.23.0: "r", how far - the fire sprite's pincer closes where the leader's
	# did, held to the sprite's own range on this screen.
	zone2.field.clear()
	sync2.apply_world({"ev": [{"k": "b", "id": 8, "x": -20000.0, "y": -20000.0, "a": 0.0, "r": 120.0}]})
	var meet := Vector2(-20000.0 + 120.0, -20000.0)
	for frame in 120:
		zone2.field.step(1.0 / 60.0, Vector2(9999, 9999), 3.0, 0.0, false)
		var close: int = 0
		for i in zone2.field.count:
			if zone2.field.position_of(i).distance_to(meet) < 4.0:
				close += 1
		if close == 4:
			break
	var gathered: int = 0
	for i in zone2.field.count:
		if zone2.field.position_of(i).distance_to(meet) < 4.0:
			gathered += 1
	check("a follower's fire sprite closes its pincer where the leader's reach says (\"r\")",
		gathered == 4, gathered)
	zone2.field.clear()
	sync2.apply_world({"ev": [{"k": "b", "id": 8, "x": -20000.0, "y": -20000.0, "a": 0.0, "r": 99999.0}]})
	var far_meet := Vector2(-20000.0 + float(fs2.get("PINCER_REACH_MAX")), -20000.0)
	var closed: bool = false
	for frame in 240:
		zone2.field.step(1.0 / 60.0, Vector2(9999, 9999), 3.0, 0.0, false)
		var close2: int = 0
		for i in zone2.field.count:
			if zone2.field.position_of(i).distance_to(far_meet) < 4.0:
				close2 += 1
		if close2 == 4:
			closed = true
			break
	check("  and a reach past the sprite's own is held to it", closed)

	# 0.23.0: "v", which volley - a large slime's split ring, and only that.
	var slime: BaseEnemy = (load("res://scene/enemy/darkslimelarge.tscn") as PackedScene).instantiate()
	slime.position = Vector2(-20200, -20000)
	world2.get_node("enemies").add_child(slime)
	await get_tree().process_frame
	sync2._enemies[9] = slime
	zone2.field.clear()
	sync2.apply_world({"ev": [{"k": "b", "id": 9, "x": -20200.0, "y": -20000.0, "a": 0.0, "v": "split"}]})
	check("a follower's large slime fires the split ring when the volley says \"split\"",
		zone2.field.count == int(slime.get("SPLIT_ORBS")), zone2.field.count)
	zone2.field.clear()
	sync2.apply_world({"ev": [{"k": "b", "id": 9, "x": -20200.0, "y": -20000.0, "a": 0.0, "v": "everything"}]})
	check("  a volley it does not have fires nothing", zone2.field.count == 0, zone2.field.count)
	sync2.apply_world({"ev": [{"k": "b", "id": 9, "x": -20200.0, "y": -20000.0, "a": PI / 2.0, "v": "mortar", "r": 150.0}]})
	var lobs2: Array = []
	for child in zone2.get_children():
		if child is BulletLob:
			lobs2.append(child)
	check("a follower's large slime lobs the mortar where the leader's landed (0.25.0)",
		lobs2.size() == 1 and (lobs2[0] as BulletLob).to.distance_to(Vector2(-20200, -19850)) < 0.5,
		[lobs2.size(), str((lobs2[0] as BulletLob).to) if lobs2.size() > 0 else "none"])
	for l in lobs2:
		l.free()
	sync2.apply_world({"ev": [{"k": "b", "id": 9, "x": -20200.0, "y": -20000.0, "a": 0.0, "v": "mortar", "r": 99999.0}]})
	var far_lob: BulletLob = null
	for child in zone2.get_children():
		if child is BulletLob:
			far_lob = child
	check("  no further than its own range, whatever the reach says",
		far_lob != null and is_equal_approx(far_lob.to.x - (-20200.0), float(slime.get("MORTAR_REACH_MAX"))),
		str(far_lob.to) if far_lob != null else "none")
	if far_lob != null:
		far_lob.free()
	zone2.field.clear()
	sync2.apply_world({"ev": [{"k": "b", "id": 9, "x": -20200.0, "y": -20000.0, "a": 0.0, "r": 100.0}]})
	for frame in 120:
		zone2.field.step(1.0 / 60.0, Vector2(9999, 9999), 3.0, 0.0, false)
	var settled2: bool = zone2.field.count == 5
	for i in zone2.field.count:
		settled2 = settled2 and absf(zone2.field.anchor_of(i).distance_to(Vector2(-20200, -20000)) - 100.0) < 0.5
	check("  and settles its spray as far off as the leader's (\"r\")", settled2, zone2.field.count)
	zone2.field.clear()
	world2.queue_free()
	link2.queue_free()
	for o in others:
		if is_instance_valid(o):
			o.add_to_group(&"player")
	await get_tree().process_frame


func _test_the_field_volleys() -> void:
	section("THE FIELD'S VOLLEYS (0.23.0) - every monster there fires its own shape, a share of its shot")
	# The families' own volleys: the element kits off while these run (see
	# _test_the_bullet_zone).
	const Kit := preload("res://src/enemies/elementkit.gd")
	Kit.family_only = true
	const Targets := preload("res://src/shared/targets.gd")
	var others: Array = get_tree().get_nodes_in_group(&"player")
	for o in others:
		o.remove_from_group(&"player")
	var world := Node2D.new()
	add_child(world)
	var zone := BulletZone.new()
	world.add_child(zone)
	zone.set_process(false)
	var shots := Node2D.new()
	shots.add_to_group(&"projectiles")
	world.add_child(shots)
	var ground := Node2D.new()
	ground.add_to_group(&"groundeffects")
	world.add_child(ground)
	var dummy := ZoneDummy.new()
	dummy.position = Vector2(-40000, -40000)
	dummy.add_to_group(&"player")
	world.add_child(dummy)
	var body: Vector2 = Targets.body_point(dummy)

	# --- the Bush Mage: the vine, and a ring with its gap toward you -----------
	var mage: BaseEnemy = (load("res://scene/enemy/darkbushmage.tscn") as PackedScene).instantiate()
	mage.position = body + Vector2(-36, 0)
	world.add_child(mage)
	await get_tree().process_frame
	mage.player = dummy
	mage.attack_direction = "right"
	mage.call("_spawn_vine")
	var orbs: int = zone.field.count
	var to_you: float = (body - (mage as Node2D).global_position).angle()
	var nearest: float = INF
	for i in zone.field.count:
		nearest = minf(nearest, absf(angle_difference(zone.field.velocity_of(i).angle(), to_you)))
	var mage_hit: int = (mage.enemy_data as EnemyData).projectile_damage
	check("a Bush Mage in the zone still raises its vine", ground.get_child_count() == 1, ground.get_child_count())
	check("  and sends a ring of %d orbs, %d each (35%% of the vine's %d)" % [orbs, roundi(mage_hit * 0.35), mage_hit],
		orbs == 10 and zone.field.damage_of(0) == roundi(mage_hit * 0.35)
		and zone.field.element_of(0) == Element.Type.DARK, [orbs, zone.field.damage_of(0)])
	check("  with a gap, not an orb, toward the player", absf(nearest - PI / 10.0) < 0.02, nearest)
	zone.field.clear()

	# --- the Fire Sprite: a pincer that closes where you stood -----------------
	var fire: BaseEnemy = (load("res://scene/enemy/darkfiresprite.tscn") as PackedScene).instantiate()
	fire.position = body + Vector2(-150, 0)
	world.add_child(fire)
	await get_tree().process_frame
	fire.player = dummy
	fire.attack_direction = "right"
	fire.call("fire_projectile")
	var fire_hit: int = (fire.enemy_data as EnemyData).projectile_damage
	check("a Fire Sprite looses a pincer of 4 orbs, %d each (half its %d)" % [roundi(fire_hit * 0.5), fire_hit],
		zone.field.count == 4 and zone.field.damage_of(0) == roundi(fire_hit * 0.5), [zone.field.count, zone.field.damage_of(0)])
	await get_tree().process_frame
	var fire_orb: Node = shots.get_child(0) if shots.get_child_count() == 1 else null
	var fire_meet: float = (body - (fire.get_node("projectileright") as Node2D).global_position).length()
	check("  and its own fire orb flies down the middle, timed to arrive as the pincer closes (0.24.0)",
		fire_orb != null and absf(float(fire_orb.get("speed"))
			- fire_meet / BulletZone.pincer_time(fire_meet, fire.get("PINCER_OFFSETS"), 150.0)) < 0.5,
		[shots.get_child_count(), fire_orb.get("speed") if fire_orb != null else 0])
	for s in shots.get_children():
		s.free()
	var started_wide: bool = true
	for i in zone.field.count:
		var off: float = absf(angle_difference(zone.field.velocity_of(i).angle(),
			(body - zone.field.position_of(i)).angle()))
		started_wide = started_wide and off > 0.4
	var met: bool = false
	for frame in 180:
		zone.field.step(1.0 / 60.0, Vector2(99999, 99999), 3.0, 0.0, false)
		var close: int = 0
		for i in zone.field.count:
			if zone.field.position_of(i).distance_to(body) < 4.0:
				close += 1
		if close == 4:
			met = true
			break
	check("  the orbs leave wide of the player and all four meet where the player stood",
		started_wide and met, [started_wide, met])
	zone.field.clear()

	# --- the Electric Sprite: a chain that strings out --------------------------
	var spark: BaseEnemy = (load("res://scene/enemy/darksprite.tscn") as PackedScene).instantiate()
	spark.position = body + Vector2(-150, 0)
	world.add_child(spark)
	await get_tree().process_frame
	spark.player = dummy
	spark.attack_direction = "right"
	spark.call("fire_projectile")
	var speeds: Array = []
	var line: bool = true
	var aim: float = zone.field.velocity_of(0).angle() if zone.field.count > 0 else 0.0
	for i in zone.field.count:
		speeds.append(roundi(zone.field.velocity_of(i).length()))
		line = line and absf(angle_difference(zone.field.velocity_of(i).angle(), aim)) < 0.001
	speeds.sort()
	var spark_hit: int = (spark.enemy_data as EnemyData).projectile_damage
	check("an Electric Sprite looses a chain of 5 down one line, 110 to 170 px/s, %d each" % roundi(spark_hit * 0.5),
		zone.field.count == 5 and line and speeds == [110, 125, 140, 155, 170]
		and zone.field.damage_of(0) == roundi(spark_hit * 0.5), [speeds, line])
	await get_tree().process_frame
	var spark_orb: Node = shots.get_child(0) if shots.get_child_count() == 1 else null
	check("  its own electric orb at the head of the chain, at 170 px/s (0.24.0)",
		spark_orb != null and is_equal_approx(float(spark_orb.get("speed")), 170.0), shots.get_child_count())
	for s in shots.get_children():
		s.free()
	zone.field.clear()

	# --- the Poison Slime: twin, spray, and the ring as it splits ---------------
	var small: BaseEnemy = (load("res://scene/enemy/poisonslime.tscn") as PackedScene).instantiate()
	small.set("is_small", true)
	small.position = body + Vector2(-100, 0)
	world.add_child(small)
	await get_tree().process_frame
	small.player = dummy
	small.attack_direction = "right"
	small.call("fire_projectile")
	await get_tree().process_frame
	check("a small slime looses a twin, its own arrow between them (0.24.0)",
		zone.field.count == 2 and shots.get_child_count() == 1 and zone.field.radius_of(0) < 3.0,
		[zone.field.count, shots.get_child_count()])
	for s in shots.get_children():
		s.free()
	zone.field.clear()
	var large: BaseEnemy = (load("res://scene/enemy/darkslimelarge.tscn") as PackedScene).instantiate()
	large.position = body + Vector2(-120, 0)
	world.add_child(large)
	await get_tree().process_frame
	large.player = dummy
	large.attack_direction = "right"
	large.call("fire_projectile")
	var large_hit: int = (large.enemy_data as EnemyData).projectile_damage
	check("a large slime sprays 5 big orbs, %d each (45%% of its %d)" % [roundi(large_hit * 0.45), large_hit],
		zone.field.count == 5 and zone.field.radius_of(0) > 5.0
		and zone.field.damage_of(0) == roundi(large_hit * 0.45), [zone.field.count, zone.field.damage_of(0)])
	var stood: float = ((large.get_node("projectileright") as Node2D).global_position).distance_to(body)
	var spray_from: Vector2 = (large.get_node("projectileright") as Node2D).global_position
	for frame in 150:
		zone.field.step(1.0 / 60.0, Vector2(99999, 99999), 3.0, 0.0, false)
	var settled: Array = []
	for i in zone.field.count:
		settled.append(roundi(zone.field.position_of(i).distance_to(spray_from)))
	check("  that leave at 150 px/s and settle where the player stood, %d px off (0.25.0)" % roundi(stood),
		zone.field.count == 5 and settled.all(func(d: int) -> bool: return absi(d - roundi(stood)) <= 1)
		and zone.field.velocity_of(0) == Vector2.ZERO, settled)
	await get_tree().process_frame
	check("  its own acid ball in the middle of the spray (0.24.0)", shots.get_child_count() == 1,
		shots.get_child_count())
	for s in shots.get_children():
		s.free()
	zone.field.clear()

	# 0.25.0: and every other shot, the mortar.
	large.call("fire_projectile")
	var lob: BulletLob = null
	for child in zone.get_children():
		if child is BulletLob:
			lob = child
	if lob != null:
		lob.set_process(false)
	await get_tree().process_frame
	check("its next shot is the mortar: nothing flies straight, a lob goes up (0.25.0)",
		lob != null and zone.field.count == 0 and shots.get_child_count() == 0,
		[lob, zone.field.count, shots.get_child_count()])
	if lob != null:
		var lob_art: AnimatedSprite2D = lob.art as AnimatedSprite2D
		var ball: Node = Projectiles.variant_of(load("res://scene/projectiles/poisonball.tscn"),
			Element.Type.DARK).instantiate()
		var ball_frames: SpriteFrames = (ball.get_node("animatedsprite2d") as AnimatedSprite2D).sprite_frames
		ball.free()
		check("  what it lobs is the artist's acid ball - its own sprite, in its element",
			lob_art != null and lob_art.get_parent() == lob and lob_art.sprite_frames == ball_frames, lob_art)
		check("  onto the spot the player stood on, marked on the floor from the start",
			lob.to.distance_to(body) < 0.5 and is_equal_approx(lob.crater, 40.0), [lob.to, body])
		lob.advance(0.5)
		check("  up over everything on the way: at the top of its arc and drawn twice its size",
			lob.height() > 20.0 and is_equal_approx(lob_art.scale.x, 2.0) and zone.field.count == 0,
			[lob.height(), lob_art.scale])
		lob.advance(0.51)
		check("  it lands after 1 s: one big orb on the spot and a ring of 8 around it",
			zone.field.count == 9 and lob.is_queued_for_deletion(), zone.field.count)
		var impact: int = -1
		var ring_share: int = roundi(large_hit * 0.35)
		var ring_count: int = 0
		for i in zone.field.count:
			if zone.field.damage_of(i) == large_hit and zone.field.radius_of(i) > 5.0:
				impact = i
			elif zone.field.damage_of(i) == ring_share:
				ring_count += 1
		check("  the one on the spot is the whole acid ball (%d); the ring %d each" % [large_hit, ring_share],
			impact >= 0 and ring_count == 8, [impact, ring_count])
		for frame in 60:
			zone.field.step(1.0 / 60.0, Vector2(99999, 99999), 3.0, 0.0, false)
		var crater: Array = []
		for i in zone.field.count:
			crater.append(roundi(zone.field.position_of(i).distance_to(body)))
		check("  the ring settles into a crater 40 px out, and the spot itself is clear again",
			zone.field.count == 8 and crater.all(func(d: int) -> bool: return d == 40), crater)
		await get_tree().process_frame
		var pool: Node = ground.get_child(ground.get_child_count() - 1) if ground.get_child_count() > 0 else null
		check("  and it leaves the acid puddle the ball leaves on a hit, in its element, on the spot",
			pool is AcidPuddle and int(pool.get("element")) == Element.Type.DARK
			and (pool as Node2D).global_position.distance_to(body) < 0.5
			and pool.scene_file_path == Puddles.scene_for(Element.Type.DARK).resource_path, pool)
		if pool != null:
			pool.free()
	zone.field.clear()
	var from_marker: Vector2 = (large.get_node("projectileright") as Node2D).global_position
	large.call("fire_volley", zone, from_marker, (body - from_marker).angle(), "mortar", from_marker.distance_to(body))
	var lob2: BulletLob = null
	for child in zone.get_children():
		if child is BulletLob and not child.is_queued_for_deletion():
			lob2 = child
	if lob2 != null:
		lob2.set_process(false)
		lob2.advance(1.0)
	zone._mercy_until_ms = 0
	dummy.taken.clear()
	zone._process(0.01)
	check("  a player still standing there when it lands takes the acid ball",
		dummy.taken.size() == 1 and int(dummy.taken[0][0]) == large_hit and int(dummy.taken[0][1]) == Element.Type.DARK,
		dummy.taken)
	zone.field.clear()
	await get_tree().process_frame
	for child in ground.get_children():
		child.free()
	large.call("fire_projectile")
	var turns: int = zone.field.count
	for child in zone.get_children():
		if child is BulletLob:
			turns = -1
	check("  and the shot after that is the spray again: they take turns", turns == 5, turns)
	await get_tree().process_frame
	for s in shots.get_children():
		s.free()
	zone.field.clear()
	large.call("_begin_split")
	check("  and bursts into a ring of 12 as it splits, %d each" % roundi(large_hit * 0.35),
		zone.field.count == 12 and zone.field.damage_of(0) == roundi(large_hit * 0.35), zone.field.count)
	zone.field.clear()
	world.queue_free()
	await get_tree().process_frame

	# --- the leader: a split's ring goes out ahead of the large's death --------
	var lead_world: Node2D = _sm_world()
	var lead_zone := BulletZone.new()
	lead_world.add_child(lead_zone)
	lead_zone.set_process(false)
	var big: BaseEnemy = (load("res://scene/enemy/darkslimelarge.tscn") as PackedScene).instantiate()
	big.name = "sl1"
	big.position = Vector2(-20200, -20000)
	lead_world.get_node("enemies").add_child(big)
	var lead_fire: BaseEnemy = lead_world.get_node("enemies/fs1")
	var lead_dummy := ZoneDummy.new()
	lead_dummy.position = Vector2(-19950, -20000)
	lead_dummy.add_to_group(&"player")
	lead_world.add_child(lead_dummy)
	var link := FakeLink.new()
	link.area = SM_AREA
	link.leader = 1
	add_child(link)
	var sync: Node = _sm_sync(link)
	lead_world.add_child(sync)
	await get_tree().process_frame
	link.sent_world.clear()
	lead_fire.player = lead_dummy
	lead_fire.attack_direction = "right"
	lead_fire.call("fire_projectile")
	big.call("_begin_split")
	sync.tick_lead()
	var kinds: Array = []
	var pincer: Dictionary = {}
	for event in _sm_last_world(link).get("ev", []):
		if int(event.get("id", -1)) == big.net_id:
			kinds.append(str(event.get("k", "")) + ":" + str(event.get("v", "")))
		if int(event.get("id", -1)) == lead_fire.net_id and str(event.get("k", "")) == "b":
			pincer = event
	check("the leader's fire sprite sends its reach with its volley (\"r\")",
		float(pincer.get("r", 0.0)) > 0.0 and not pincer.has("v"), pincer)
	check("the leader's large slime sends its split ring, then its death",
		kinds == ["b:split", "die:"], kinds)

	# 0.25.0: the large's two shots, spray then mortar, each with its reach.
	var big2: BaseEnemy = (load("res://scene/enemy/darkslimelarge.tscn") as PackedScene).instantiate()
	big2.position = Vector2(-20200, -20100)
	lead_world.get_node("enemies").add_child(big2)
	await get_tree().process_frame
	sync.tick_lead()
	big2.player = lead_dummy
	big2.attack_direction = "right"
	link.sent_world.clear()
	big2.call("fire_projectile")
	sync.tick_lead()
	big2.call("fire_projectile")
	sync.tick_lead()
	var big2_volleys: Array = []
	for sent in link.sent_world:
		for event in ((sent as Array)[0] as Dictionary).get("ev", []):
			if int(event.get("id", -1)) == big2.net_id and str(event.get("k", "")) == "b":
				big2_volleys.append(event)
	check("the leader's large slime sends its spray with its reach, then its mortar (\"v\": \"mortar\") (0.25.0)",
		big2_volleys.size() == 2 and not big2_volleys[0].has("v") and float(big2_volleys[0].get("r", 0.0)) > 100.0
		and str(big2_volleys[1].get("v", "")) == "mortar" and float(big2_volleys[1].get("r", 0.0)) > 100.0, big2_volleys)
	lead_world.queue_free()
	link.queue_free()
	for o in others:
		if is_instance_valid(o):
			o.add_to_group(&"player")
	await get_tree().process_frame
	Kit.family_only = false


func _test_field_effects() -> void:
	section("THE FIELD'S ELEMENTS DO SOMETHING (0.86.0) - its orbs carry their effect, at half a boss room's strength")
	var FX: GDScript = load("res://src/characters/statuseffects.gd") as GDScript
	var field_src: String = _code_src("res://src/world/field.gd")
	check("the Field's zone carries its orbs' effects, at FIELD_EFFECTS (0.5)",
		field_src.contains("zone.element_effects = true") and field_src.contains("zone.effect_strength = FIELD_EFFECTS")
		and is_equal_approx(float((load("res://src/world/field.gd") as GDScript).get_script_constant_map().get("FIELD_EFFECTS", 0.0)), 0.5))
	check("  and the zone hands that strength to every effect it puts on",
		_code_src("res://src/world/bulletzone.gd").contains("false, effect_strength)")
		and is_equal_approx(BulletZone.new().effect_strength, 1.0))
	var host := Node2D.new()
	var soft: Node = FX.new()
	soft.host = host
	for k in 5:
		soft.apply(FX.CHILL, 10, Vector2.INF, false, 0.5)
	check("soft: chill is one stack at most, half as long, and never freezes",
		int(soft.chill_stacks) == 1 and float(soft.frozen_left) == 0.0
		and is_equal_approx(float(soft.chill_left), FX.CHILL_SECONDS * 0.5), [soft.chill_stacks, soft.frozen_left, soft.chill_left])
	check("  earth never roots", not soft.apply(FX.ROOT, 10, Vector2.INF, false, 0.5) and float(soft.root_left) == 0.0)
	soft.apply(FX.BURN, 100, Vector2.INF, false, 0.5)
	check("  a burn bites half as hard for half as long",
		int(soft.burn_damage) == maxi(1, roundi(100 * FX.BURN_SHARE * 0.5))
		and is_equal_approx(float(soft.burn_left), FX.BURN_SECONDS * 0.5), [soft.burn_damage, soft.burn_left])
	host.position = Vector2(10, 0)
	soft.apply(FX.SHOVE, 10, Vector2.ZERO, false, 0.5)
	check("  a shove pushes half as hard", is_equal_approx((soft.shove_velocity as Vector2).length(), FX.SHOVE_SPEED * 0.5),
		soft.shove_velocity)
	soft.apply(FX.SOAKED, 10, Vector2.INF, false, 0.5)
	soft.apply(FX.WITHER, 10, Vector2.INF, false, 0.5)
	check("  soaked and withered for half as long",
		is_equal_approx(float(soft.soaked_left), FX.SOAKED_SECONDS * 0.5)
		and is_equal_approx(float(soft.wither_left), FX.WITHER_SECONDS * 0.5))
	var full: Node = FX.new()
	full.host = host
	for k in FX.CHILL_TO_FREEZE:
		full.apply(FX.CHILL, 10)
	check("a boss room's are as they were: chilled to frozen", float(full.frozen_left) > 0.0, full.frozen_left)
	soft.free()
	full.free()
	host.free()
	print("  field effects checked")


# =============================================================================
# THE SERVER OWNS THEIR HEALTH (0.87.0)
# =============================================================================
# The owner, of the leader still being trusted with the monsters: "fix this".
# A server that says "sh" sends its own count of every monster's health each
# tick, and the monsters it brought to zero. A mirror shows that count and
# never the leader's; the leader's own monsters come down to it and never up;
# and a death the count makes is a death on every screen, reported once.

func _test_the_server_owns_monster_health() -> void:
	section("THE SERVER OWNS THEIR HEALTH - every game draws the server's count, and its deaths are deaths")
	var world: Node2D = _sm_world()
	var fs: BaseEnemy = world.get_node("enemies/fs1")
	var link := HealthLink.new()
	link.me = 2
	add_child(link)
	var sync: Node = _sm_sync(link)
	var kills: Array = []
	sync.report_kill = func(enemy_id: String, at: Vector2, _who: Node) -> void: kills.append([enemy_id, at])
	world.add_child(sync)
	await get_tree().process_frame
	link.lead_changed.emit(SM_AREA, 1, 1)
	var origin_fs: String = str(fs.get_meta(&"net_origin", ""))
	link.world_received.emit(JSON.parse_string(JSON.stringify({"full": true, "reset": false, "part": 0,
		"parts": 1, "wave": -1, "spawn": [{"id": 4, "o": origin_fs, "s": "res://scene/enemy/firesprite.tscn",
			"pp": "smworld/enemies", "x": -19950.0, "y": -20000.0, "a": "idledown", "hp": 300,
			"mh": fs.max_hp, "p": fs.net_props()}]})))
	await get_tree().process_frame
	check("a follower draws the leader's monster as before", sync.monsters().get(4) == fs and fs.hp == 300,
		[sync.monsters().keys(), fs.hp])

	sync.apply_world({"snap": [[4, -19950.0, -20000.0, "idledown", 9999]]})
	check("the leader's word on a mirror's health is passed over", fs.hp == 300, fs.hp)
	link.deliver_health([[4, 210, fs.max_hp]])
	check("  the server's count is what it shows", fs.hp == 210, fs.hp)
	link.deliver_health([[4, 260, fs.max_hp]])
	check("  up or down: a mirror shows the count as it is", fs.hp == 260, fs.hp)

	fs.take_damage(12)
	check("your hit on it still goes to the leader, and changes nothing here", fs.hp == 260)
	var fs_id: String = fs.get_enemy_id()
	link.deliver_health([], [4])
	check("a death the server's count made is a death here", fs._death_resolved, fs._death_resolved)
	check("  and your kill, since you hit it - reported once", kills.size() == 1 and kills[0][0] == fs_id, kills)
	sync.apply_world({"ev": [{"k": "die", "id": 4, "x": 0.0, "y": 0.0}]})
	check("  the leader's own word on that death, coming second, reports nothing more", kills.size() == 1, kills)
	world.free()
	link.free()
	await get_tree().process_frame

	# The leader: its monsters come down to the count, never up, and die at its word.
	world = _sm_world()
	fs = world.get_node("enemies/fs1")
	var sn: BaseEnemy = world.get_node("enemies/sn1")
	link = HealthLink.new()
	link.area = SM_AREA
	link.leader = 1
	link.n = 1
	add_child(link)
	sync = _sm_sync(link)
	world.add_child(sync)
	await get_tree().process_frame
	check("the leader runs its own", sync.has_authority() and not fs.net_mirror)
	var top: int = fs.max_hp
	link.deliver_health([[fs.net_id, top - 50, top]])
	check("a hit the server counted that never reached the leader still lands there", fs.hp == top - 50, fs.hp)
	link.deliver_health([[fs.net_id, top, top]])
	check("  but the server never heals what the leader's game has hurt", fs.hp == top - 50, fs.hp)
	link.sent_world.clear()
	var sn_id: int = sn.net_id
	sn._net_remote_hit = true          # somebody else's kill: nothing to report from here
	link.deliver_health([], [sn_id])
	check("a monster the count brought to zero dies on the leader's game too, as from a blow",
		sn._death_resolved and sn.hp == 0, [sn._death_resolved, sn.hp])
	sync.tick_lead()
	var died: bool = false
	for ev in _sm_last_world(link).get("ev", []):
		if ev.get("k", "") == "die" and int(ev.get("id", -1)) == sn_id:
			died = true
	check("  and the leader says so, as for any death", died, _sm_last_world(link))

	link.sent_world.clear()
	link.n = 0
	sync.leader_event(fs, {"k": "mh", "mh": top + 100, "hp": top + 50})
	sync.tick_lead()
	var raised: bool = false
	for ev in _sm_last_world(link).get("ev", []):
		if ev.get("k", "") == "mh" and int(ev.get("id", -1)) == fs.net_id:
			raised = true
	check("a change to a monster's health is told even alone, for the server's count", raised, _sm_last_world(link))
	check("raise_for_stir() tells the area's sync when this game runs the monster",
		_code_src("res://src/enemies/baseenemy.gd").contains('_net_sync.leader_event(self, {"k": "mh", "mh": max_hp, "hp": hp})'))

	var plain := FakeLink.new()
	add_child(plain)
	var sync2: Node = _sm_sync(plain)
	check("a link from before the server owned health is still listened to (no health signal needed)",
		not plain.has_signal(&"health_received") and not sync2._server_health())
	sync2.free()
	plain.free()
	world.free()
	link.free()
	await get_tree().process_frame
	print("  the server's count of monster health checked")



func _layout_cuts(window: Control) -> Array:
	"""What a window draws short: a one-line Label narrower than its own text,
	and a button past the window's left or right edge. Measured, not read from
	the scene - the window sweep (0.88.0) found both kinds by filling every
	window with the longest names the server allows."""
	var cuts: Array = []
	var edge: Rect2 = window.get_global_rect()
	for node in window.find_children("*", "Control", true, false):
		var c := node as Control
		if not c.is_visible_in_tree():
			continue
		var at: Rect2 = c.get_global_rect()
		if c is Label:
			var label := c as Label
			if label.text.strip_edges() == "" or label.autowrap_mode != TextServer.AUTOWRAP_OFF:
				continue
			var font: Font = label.get_theme_font("font")
			var wants: float = font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1,
				label.get_theme_font_size("font_size")).x
			if wants > at.size.x + 1.0:
				cuts.append("%s \"%s\" wants %d, has %d" % [window.get_path_to(c), label.text, wants, at.size.x])
		elif c is BaseButton and (at.position.x < edge.position.x - 1.0 or at.end.x > edge.end.x + 1.0):
			cuts.append("%s past the window's edge" % window.get_path_to(c))
	return cuts


func _test_long_names_fit_their_windows() -> void:
	section("THE WINDOW SWEEP - the longest names the server allows, drawn whole (0.88.0)")
	# The server allows twenty letters (USERNAME_PATTERN) and a twelve-letter
	# guild tag (MAX_GUILD_NAME); W is the widest letter there is.
	var kept_name: String = Api.username
	Api.username = "Tunacan"
	var layer := CanvasLayer.new()
	add_child(layer)

	# ---- the party: name, then what they play on a line of its own ----
	var party: PartyPanel = (load("res://scene/ui/party/partypanel.tscn") as PackedScene).instantiate() as PartyPanel
	layer.add_child(party)
	var members: Array = [
		{"username": "Tunacan", "leader": true, "online": true, "class_id": "warrior", "level": 23, "area": "elusion", "hp": 444, "max_hp": 444}]
	for who in ["Wanderingswordsman20", "WWWWWWWWWWWWWWWWWWWW", "Mmmmmmmmmmmmmmmmmmmm"]:
		members.append({"username": who, "leader": false, "online": false, "class_id": "healer",
			"level": 27, "area": "elusion", "hp": 300, "max_hp": 322})
	var answer: Dictionary = {"ok": true, "data": {"capacity": 4, "invites": [], "party": {
		"id": 1, "leader": "Tunacan", "size": 4, "capacity": 4, "members": members}}}
	party.fetch = func(_path: String) -> Dictionary: return answer
	party.send = func(_path: String, _body: Dictionary) -> Dictionary: return answer
	await party.open()
	for i in 3:
		await get_tree().process_frame
	var party_cuts: Array = _layout_cuts(party)
	var detail: Label = party.list.get_node(^"member_WWWWWWWWWWWWWWWWWWWW").find_child("detail", true, false) as Label
	check("a party of twenty-letter names is drawn whole: every name, every \"Lv 27 Healer - away\", every button",
		party_cuts.is_empty() and detail != null and detail.text.ends_with("away"), party_cuts)
	party.queue_free()

	# ---- the kingdom board: the tag under the name, never beside it ----
	var board: Control = (load("res://scene/ui/kingdom/kingdomboard.tscn") as PackedScene).instantiate() as Control
	layer.add_child(board)
	await get_tree().process_frame
	var top: Array = []
	for i in 3:
		top.append({"username": ["Tunacan", "WWWWWWWWWWWWWWWWWWWW", "bob"][i], "contributed": 9000 - i,
			"lusions": 0, "deaths": 0, "lost": 0, "rank": i + 1, "title": "",
			"guild": "Wwwwwwwwwwww", "guild_tag": "WWWWWWWWWWWW"})
	board.visible = true
	board.call("_render", {"total": 27000, "contributors": 3, "top": top, "by_reason": {"donation": 27000},
		"you": top[0].duplicate(), "guilds": [], "your_guild": null})
	var settling := 0.0
	while not (board.get("_rows_pending") as Array).is_empty() and settling < 2.0:
		await get_tree().process_frame
		settling += get_process_delta_time()
	for i in 2:
		await get_tree().process_frame
	# A twenty-W name is wider than the name column itself (the four figure
	# columns take most of the board) and is clipped, with the whole name on
	# its hover; anything else cut is the bug.
	var board_cuts: Array = _layout_cuts(board).filter(func(cut: String) -> bool:
		return cut.contains("boardlist") and not cut.contains("\"WWWWWWWWWWWWWWWWWWWW\""))
	var first: Node = (board.get("board_list") as Node).get_child(0)
	var widest: Label = (board.get("board_list") as Node).get_child(1).get_node("names/who") as Label
	check("the kingdom board draws a name whole beside a twelve-letter guild tag, the tag on the line under it",
		board_cuts.is_empty() and widest.tooltip_text == "WWWWWWWWWWWWWWWWWWWW"
		and (first.get_node("names/who") as Label).text == "Tunacan"
		and (first.get_node("names/sub") as Control).visible,
		[board_cuts, (first.get_node("names/who") as Label).text, (first.get_node("names/sub") as Control).visible,
		(first.get_node("names/sub/guild") as Label).text])
	board.queue_free()

	# ---- who is playing, and the count in a cell's corner ----
	var Players: Script = load("res://src/ui/players/playerspanel.gd")
	check("who is playing names the character only when it is called something else",
		Players.row_name("Tunacan", "Tunacan") == "Tunacan" and Players.row_name("Tunacan", "tunacan") == "Tunacan"
		and Players.row_name("Tunacan", "") == "Tunacan" and Players.row_name("Ahvassa", "mage") == "Ahvassa  (mage)")
	var Slot: Script = load("res://src/ui/inventory/inventoryslot.gd")
	var counts: Array = [2, 99, 999, 1000, 1099, 1100, 1999, 9999, 10000, 12345].map(
		func(n: int) -> String: return Slot.count_text(n))
	check("a cell's count is thousands from a thousand, rounded down so it never claims more than it holds",
		counts == ["2", "99", "999", "1k", "1k", "1.1k", "1.9k", "9.9k", "10k", "12k"], counts)

	layer.queue_free()
	Api.username = kept_name
	print("  long names fit their windows")


func _test_the_game_reports_its_errors() -> void:
	section("WHAT BROKE IN THE GAME - every SCRIPT ERROR told to the server, and listed for the owner (0.88.0)")
	const Reporter := preload("res://src/systems/errorreporter.gd")

	# ---- not in the editor, so not in this suite ----
	var live: Node = Api.get("error_reporter")
	check("Api has the reporter as a child; in the editor (and so this suite) it catches nothing",
		live != null and live.get_parent() == Api and not Reporter.wanted() and live.call("catcher") == null)

	# ---- the catcher: script errors only, each one counted ----
	var reporter: Node = Reporter.new()
	add_child(reporter)
	reporter.call("start")
	var catcher: Logger = reporter.call("catcher")
	# Stopped from the engine at once: this suite counts any real SCRIPT ERROR
	# as a failure, so the catcher is fed by hand from here on.
	OS.remove_logger(catcher)
	var noop: Array[ScriptBacktrace] = []
	catcher._log_error("f", "res://src/ui/party/partypanel.gd", 312, "", "Invalid get index 'detail'.", false,
		Logger.ERROR_TYPE_SCRIPT, noop)
	catcher._log_error("f", "res://src/ui/party/partypanel.gd", 312, "", "Invalid get index 'detail'.", false,
		Logger.ERROR_TYPE_SCRIPT, noop)
	catcher._log_error("f", "res://src/a.gd", 1, "", "a push_error the game said on purpose", false,
		Logger.ERROR_TYPE_ERROR, noop)
	catcher._log_error("f", "res://src/a.gd", 2, "", "a warning", false, Logger.ERROR_TYPE_WARNING, noop)
	check("a SCRIPT ERROR is caught, the same one twice counted twice; push_error and warnings are not",
		catcher.call("waiting") == 1 and (catcher.get("held") as Dictionary).values()[0] == [
			"res://src/ui/party/partypanel.gd:312", "Invalid get index 'detail'.", 2], catcher.get("held"))
	check("  a file off the game is never its path (it could carry the player's name); none is <engine>",
		Reporter.Catcher.place("C:/Users/robert/game/x.gd", 3) == "<x>"
		and Reporter.Catcher.place("", 0) == "<engine>"
		and Reporter.Catcher.place("res://src/b.gd", 0) == "res://src/b.gd")
	for i in Reporter.ERRORS_HELD + 5:
		catcher.call("note", "res://src/flood.gd:%d" % i, "loop")
	check("  at most ERRORS_HELD different errors held between reports; the rest counted as lost",
		catcher.call("waiting") == Reporter.ERRORS_HELD and int(catcher.get("lost")) == 6,
		[catcher.call("waiting"), catcher.get("lost")])

	# ---- the report ----
	var sent: Array = []
	var answer: Array = [{"ok": true, "status": 200, "data": {"kept": 20, "dropped": 0}}]
	reporter.set("send", func(path: String, body: Dictionary) -> Dictionary:
		sent.append([path, body])
		await get_tree().process_frame
		return answer[0])
	reporter.set("can_send", func() -> bool: return false)
	var went: bool = await reporter.call("report_now")
	check("signed out, nothing is sent and nothing is lost",
		not went and sent.is_empty() and catcher.call("waiting") == Reporter.ERRORS_HELD)
	reporter.set("can_send", func() -> bool: return true)
	went = await reporter.call("report_now")
	var body: Dictionary = sent[0][1] if not sent.is_empty() else {}
	var first: Dictionary = (body.get("errors", [{}]) as Array)[0] if body.has("errors") else {}
	check("signed in, the oldest ERRORS_PER_REPORT go: the version, the area, where, what and how many",
		went and sent.size() == 1 and sent[0][0] == "/api/client/errors" and body.get("version") == Api.DISPLAY_VERSION
		and (body.get("errors") as Array).size() == Reporter.ERRORS_PER_REPORT
		and first == {"where": "res://src/ui/party/partypanel.gd:312", "what": "Invalid get index 'detail'.", "count": 2}
		and catcher.call("waiting") == Reporter.ERRORS_HELD - Reporter.ERRORS_PER_REPORT, [body.get("version"), first])
	answer[0] = {"ok": false, "status": 0, "data": {}}
	went = await reporter.call("report_now")
	check("  a report the server never heard is kept for the next one, ahead of what is newer",
		not went and catcher.call("waiting") == Reporter.ERRORS_HELD - Reporter.ERRORS_PER_REPORT
		and (catcher.call("take", 1) as Array)[0]["where"] == (sent[1][1]["errors"] as Array)[0]["where"])
	var before_refusal: int = catcher.call("waiting")
	answer[0] = {"ok": false, "status": 400, "data": {}}
	await reporter.call("report_now")
	check("  one the server refused (400) is not kept, to be refused again",
		catcher.call("waiting") == before_refusal - Reporter.ERRORS_PER_REPORT)
	answer[0] = {"ok": false, "status": 404, "data": {}}
	await reporter.call("report_now")
	check("  nor one a server from before 0.88.0 has no route for (404)",
		catcher.call("waiting") == before_refusal - 2 * Reporter.ERRORS_PER_REPORT)
	reporter.call("stop")
	reporter.queue_free()

	# ---- the owner's list, on the Health tab ----
	var errors_view: Dictionary = {"now": 1, "hours": 24, "players": 3, "times": 1041, "more": 2, "errors": [
		{"where": "res://src/ui/party/partypanel.gd:312", "what": "Invalid get index 'detail' (on base: 'Nil').",
			"players": 3, "times": 1000, "versions": ["0.88.1", "0.88.0"], "areas": ["field"]},
		{"where": "<engine>", "what": "x", "players": 1, "times": 41, "versions": ["0.88.0"], "areas": []}]}
	var text: String = HealthTab.errors_text(errors_view)
	check("the Health tab says it worst first: how many players, how many times, the script and line, the versions",
		text.begins_with("3 players hit 4 errors, 1,041 times in the last 24 hours.\n3 players, 1,000 times - party/partypanel.gd:312, 0.88.1, 0.88.0\n    Invalid get index 'detail'")
		and text.contains("1 player, 41 times - <engine>, 0.88.0"), text)
	check("  and nothing to say is said as good news",
		HealthTab.errors_text({"hours": 24, "errors": []}) == "No player's game reported an error in the last 24 hours.")

	var was_owner: bool = Api.is_owner
	Api.is_owner = true
	var gm: Control = (load("res://scene/ui/owner/ownerpanel.tscn") as PackedScene).instantiate() as Control
	add_child(gm)
	await get_tree().process_frame
	var tab: HealthTab = gm.get("health_tab") as HealthTab
	var tabs: TabContainer = gm.get_node_or_null("%ownertabs") as TabContainer
	tab.timer.stop()
	tabs.current_tab = tab.get_index()
	var replies: Dictionary = {"/api/server/health": {"ok": true, "status": 200, "data": {"now": 1}},
		"/api/server/client-errors": {"ok": true, "status": 200, "data": errors_view}}
	tab.fetch = func(path: String) -> Dictionary:
		await get_tree().process_frame
		return replies.get(path, {"ok": false, "status": 0})
	await tab.refresh()
	tab.show_page("errors")
	await get_tree().process_frame
	await get_tree().process_frame
	var cuts: Array = _layout_cuts(gm).filter(func(cut: String) -> bool: return cut.contains("health"))
	check("the Errors page: the button turns amber and its hover counts them, the list is on it, and the page buttons fit the panel",
		tab.page_buttons["errors"].get_theme_color("font_color") == HealthTab.SAY_WARN
		and tab.page_buttons["errors"].tooltip_text.begins_with("4 errors") and tab.errors_label.text == text and cuts.is_empty()
		and PanelWindow.content_minimum(gm).x <= 370.0, [tab.page_buttons["errors"].tooltip_text, cuts,
		PanelWindow.content_minimum(gm).x])
	replies["/api/server/client-errors"] = {"ok": false, "status": 404, "data": {}}
	await tab.refresh()
	check("  a server from before 0.88.0 is said on that page, and the rest of the tab reads as ever",
		tab.errors_label.text.begins_with("This server does not take the games' error reports yet (404)")
		and not tab.say_label.text.begins_with("This server"), tab.errors_label.text)
	gm.queue_free()
	Api.is_owner = was_owner
	print("  the game reports what broke, and the owner reads it")


# =============================================================================
# DELETING THE ACCOUNT (0.90.0)
# =============================================================================
# The owner, of a database diagram with no way to remove an account: "lets fix
# all of those". Options > Account has Delete account...: the account's name
# typed, the password, and a second press of Delete forever; the server's
# accountdelete/ does the rest (the API's test_accountdelete.py).

func _test_an_account_can_be_deleted() -> void:
	section("DELETING THE ACCOUNT - Options asks for the name, the password and a second press")
	const OptionsScript := preload("res://src/ui/menus/optionsscreen.gd")
	check("ready only with the account's name typed (any case) and a password",
		OptionsScript.delete_ready(" TunaCan ", "tunacan", "pw") and not OptionsScript.delete_ready("tuna", "tunacan", "pw")
		and not OptionsScript.delete_ready("tunacan", "tunacan", "") and not OptionsScript.delete_ready("", "", "pw"))
	check("  the warning says what goes, and that it cannot be undone",
		OptionsScript.delete_warning_text().contains("cannot be undone")
		and OptionsScript.delete_warning_text().contains("every character")
		and OptionsScript.HELP.has("accountdeletebutton"))
	var was_name: String = Api.username
	Api.username = "deltester"
	var screen: Control = (load("res://scene/ui/menus/optionsscreen.tscn") as PackedScene).instantiate() as Control
	add_child(screen)
	await get_tree().process_frame
	var button: Button = screen.get("account_delete_button")
	var form: Control = screen.get("account_delete_form")
	var go: Button = screen.get("account_delete_go")
	var password_form: Control = screen.get("account_password_form")
	check("Options has Delete account... under the password form, its form shut",
		button != null and form != null and not form.visible and password_form != null
		and button.get_parent() == password_form.get_parent() and button.get_index() == password_form.get_index() + 1
		and form.get_index() == button.get_index() + 1)
	screen.call("_on_account_delete_button")
	check("  opening it shows the form and shuts the others, Delete forever unpressable",
		form.visible and not password_form.visible and go.disabled
		and (screen.get("account_delete_name") as LineEdit).placeholder_text == "Type deltester")
	var asked: Array = []
	var answer: Array = [{"ok": false, "status": 401, "error": "That password is not correct."}]
	screen.set("delete_request", func(path: String, body: Dictionary) -> Dictionary:
		asked.append([path, body])
		await get_tree().process_frame
		return answer[0])
	var name_box: LineEdit = screen.get("account_delete_name")
	var pass_box: LineEdit = screen.get("account_delete_password")
	name_box.text = "deltestr"
	name_box.text_changed.emit(name_box.text)
	pass_box.text = "secret"
	pass_box.text_changed.emit(pass_box.text)
	check("  a misspelt name keeps it unpressable", go.disabled)
	name_box.text = "DelTester"
	name_box.text_changed.emit(name_box.text)
	check("  the name and a password make it pressable", not go.disabled)
	await screen.call("_on_account_delete_go")
	check("THE FIRST PRESS ONLY ARMS IT: nothing sent, and it says to press again",
		asked.is_empty() and go.text.begins_with("Sure?"))
	await screen.call("_on_account_delete_go")
	check("  the second sends the name and the password to /api/account/delete",
		asked.size() == 1 and asked[0][0] == "/api/account/delete"
		and asked[0][1] == {"confirm": "DelTester", "password": "secret"}, asked)
	check("  a wrong password is said, and nothing else happens",
		(screen.get("account_status") as Label).text == "That password is not correct." and screen.is_inside_tree())
	await screen.call("_on_account_delete_go")
	answer[0] = {"ok": true, "status": 200, "data": {"deleted": true}}
	await screen.call("_on_account_delete_go")
	check("  deleted: the password is cleared from its box", asked.size() == 2 and pass_box.text == "")
	name_box.text = "deltester"
	name_box.text_changed.emit(name_box.text)
	pass_box.text = "x"
	pass_box.text_changed.emit(pass_box.text)
	await screen.call("_on_account_delete_go")
	screen.call("_on_account_delete_button")
	check("  shutting the form disarms it", go.text == "Delete forever")
	screen.queue_free()
	Api.username = was_name
	print("  an account can be deleted, asked three times")


# =============================================================================
# THE PHONE'S SCREEN IS THE GAME'S (0.91.0)
# =============================================================================
# The owner, on a phone: "attack and stuff takes up a majority of the screen
# on mobile". Measured at 844x390: the stick's frame, Attack, Use and Run, ten
# hotbar keys and an eight-button bar covered most of the lower half, and the
# welcome card's text was about 7 CSS pixels. Each part below has its own
# check; PC is held by every older check, which still passes.

func _test_the_phone_screen_is_the_games() -> void:
	section("THE PHONE'S SCREEN IS THE GAME'S - a smaller, round pad, no stick at rest, five keys, one Menu, a welcome for thumbs (0.91.0)")
	var PadScript := preload("res://src/ui/touchpad.gd")
	var MenuScript := preload("res://src/ui/touchmenu.gd")
	# ---- the pad, a quarter smaller ------------------------------------------------
	var view := Vector2(1280, 720)
	var phone: float = 1.85
	var at: Dictionary = PadScript.layout(view, phone, 720.0 - 163.0 * phone, 720.0 - 48.0, false)
	var covered: float = 0.0
	for id in ["attack", "use", "run"]:
		if at.has(id):
			covered += (at[id] as Rect2).get_area()
	var share: float = covered / (view.x * view.y)
	check("the pad's buttons cover under 2%% of a phone's screen (they were 5.8%%): Attack %d, Use %d CSS pixels, and no Run (0.91.1)" % [int(PadScript.ATTACK_SIDE), int(PadScript.SMALL_SIDE)],
		share < 0.02 and not at.has("run") and PadScript.ATTACK_SIDE <= 52.0 and PadScript.SMALL_SIDE <= 40.0, share)
	check("  still a thumb's size: Attack at least 48 CSS pixels and Use 40",
		PadScript.ATTACK_SIDE >= 48.0 and PadScript.SMALL_SIDE >= 40.0)
	var bars := Rect2(979.0, 611.0, 148.0, 47.0)
	var beside: Dictionary = PadScript.layout(view, phone, 720.0 - 163.0 * phone, 720.0 - 48.0, false, bars)
	var use_box: Rect2 = beside["use"]
	check("Use stands just left of the health and mana bars, its middle on theirs (0.91.1)",
		use_box.end.x <= bars.position.x and use_box.end.x >= bars.position.x - PadScript.GAP * phone - 0.5
		and is_equal_approx(use_box.get_center().y, bars.get_center().y), [use_box, bars])
	# ---- the stick's edge runs -----------------------------------------------------
	var was_active: bool = TouchControls.active
	TouchControls.set_active(true)
	TouchControls.sprint_on = false
	TouchControls.stick_held = true
	TouchControls.stick = Vector2(0.6, 0.0)
	TouchControls._physics_process(0.0)
	var walking: bool = Input.is_action_pressed("move_right") and not Input.is_action_pressed("sprint")
	TouchControls.stick = Vector2(1.0, 0.0)
	TouchControls._physics_process(0.0)
	var at_edge: bool = Input.is_action_pressed("sprint")
	TouchControls.stick = Vector2(0.7, 0.0)
	TouchControls._physics_process(0.0)
	var eased: bool = not Input.is_action_pressed("sprint")
	TouchControls.stick = Vector2.ZERO
	TouchControls.stick_held = false
	TouchControls._physics_process(0.0)
	check("the stick pushed to its edge runs, and eased back it walks - no Run button (0.91.1)",
		walking and at_edge and eased, [walking, at_edge, eased])
	# ---- the buttons only when touched ---------------------------------------------
	var probe: Control = PadScript.new()
	probe.call("_fade", 1.0)
	var finger := InputEventScreenTouch.new()
	finger.pressed = true
	probe.call("_input", finger)
	probe.call("_fade", PadScript.FADE_SECONDS)
	var up_on_touch: bool = is_equal_approx((probe.get("skill") as Control).modulate.a, 1.0)
	probe.call("_fade", PadScript.SHOW_SECONDS + PadScript.FADE_SECONDS)
	var gone_after: bool = is_zero_approx((probe.get("skill") as Control).modulate.a)
	var use_stays: bool = is_equal_approx((probe.get("use") as Control).modulate.a, 1.0)
	check("the Aura shows only once the screen is touched and fades %d seconds after; Use is always there (0.91.3)" % int(PadScript.SHOW_SECONDS),
		gone_after and up_on_touch and use_stays, [up_on_touch, gone_after, use_stays])
	# ---- Attack under the right thumb ----------------------------------------------
	var right_zone: Rect2 = at["attack_zone"]
	check("Attack's part of the screen is the middle right, clear of the stick's: from half way across, above the hotbar",
		is_equal_approx(right_zone.position.x, view.x * PadScript.ATTACK_ZONE_LEFT)
		and right_zone.position.x >= view.x * PadScript.STICK_ZONE_WIDTH and right_zone.end.y <= 720.0 - 163.0 * phone,
		right_zone)
	var floater: Control = probe.get("attack")
	floater.call("place_floating", right_zone, at["attack"], PadScript.ATTACK_ART, 3.0, 1.0)
	var ring_node: Control = floater.get("ring")
	var unseen: bool = not ring_node.visible and floater.size.is_equal_approx(right_zone.size.round())
	var downs: Array = []
	floater.connect("went_down", func(): downs.append(true))
	var thumb := InputEventScreenTouch.new()
	thumb.index = 3
	thumb.pressed = true
	thumb.position = Vector2(200, 150)
	floater.call("_gui_input", thumb)
	var drawn_box: Rect2 = floater.get("box")
	var under: bool = ring_node.visible and drawn_box.get_center().distance_to(thumb.position) < 1.0 and downs.size() == 1
	thumb.pressed = false
	floater.call("_gui_input", thumb)
	var gone: bool = not ring_node.visible
	check("  no Attack drawn until a thumb lands there; then it is drawn under the thumb and attacks, and goes when it lifts",
		unseen and under and gone, [unseen, under, gone, drawn_box])
	check("  and they are see-through: the socket at most 60% and the icon 75% at rest",
		PadScript.TINT_IDLE.a <= 0.601 and _code_src("res://src/ui/touchpad.gd").contains("1.0 if down or lit else 0.75"))
	check("  the stick is dimmed too: its ring at most 40% and its coin 60%, running at most 70%",
		PadScript.STICK_RING.a <= 0.401 and PadScript.STICK_COIN.a <= 0.601 and PadScript.STICK_RUNNING.a <= 0.701)
	probe.free()
	TouchControls.set_active(was_active)
	var pad_src: String = _code_src("res://src/ui/touchpad.gd")
	var stick_src: String = pad_src.substr(pad_src.find("class Stick"))
	var stick_draw: String = stick_src.substr(stick_src.find("	func _draw("))
	# A MINIGAME'S STICK IS MOUNTED (0.110.2, touchpad.gd minigame_stick()):
	# drawn always, where it stands. The HUD's is not, and still returns.
	var rest_return: int = stick_draw.find("if not held and not mounted:")
	var socket_at: int = stick_draw.find("Art.draw_socket(")
	var game_stick: Node = PadScript.minigame_stick()
	var hud_stick: Node = PadScript.Stick.new()
	check("the HUD's stick is drawn only under a thumb: _draw() returns at rest before it draws a thing - a minigame's (mounted) always",
		rest_return != -1 and socket_at != -1 and rest_return < socket_at
		and stick_draw.substr(rest_return, 50).contains("return") and not bool(hud_stick.get("mounted"))
		and bool(game_stick.get("mounted")))
	hud_stick.free()
	game_stick.free()

	# ---- round sockets (0.91.1): the slot bent, no new pixels -------------------------
	var shader_code: String = PadScript.ROUND_SHADER
	var ring_src: String = pad_src.substr(pad_src.find("class RoundSocket"))
	ring_src = ring_src.substr(0, ring_src.find("class PadButton"))
	check("the sockets are the hotbar slot bent round: the shader reads only the slot's own pixels (texelFetch of TEXTURE, no other picture), and the ring draws SOCKET",
		shader_code.contains("texelFetch(TEXTURE,") and not shader_code.contains("uniform sampler")
		and not shader_code.contains("texture(") and ring_src.contains("draw_texture_rect(SOCKET,")
		and Shader.new() != null)
	var pad_probe: Control = PadScript.new()
	var attack_ring: Control = (pad_probe.get("attack") as Control).get("ring")
	check("  every button and the stick carry one, drawn behind the icon",
		attack_ring != null and attack_ring.show_behind_parent and (pad_probe.get("stick") as Control).get("ring") != null
		and (attack_ring.material as ShaderMaterial).shader.code == shader_code)
	check("  a square icon's corners stay inside the round frame", PadScript.ICON_FILL * sqrt(2.0) <= 1.0 + 0.001, PadScript.ICON_FILL)
	pad_probe.free()

	# ---- the bar folds into Menu ---------------------------------------------------
	var was_touch: bool = TouchControls.active
	TouchControls.set_active(false)
	var hud: Node = (load("res://scene/ui/characterhud.tscn") as PackedScene).instantiate()
	add_child(hud)
	await get_tree().process_frame
	var menu: Control = hud.get("touch_menu")
	var nav: Control = hud.get_node("%navframe")
	var row: Control = hud.get_node("%navbuttons")
	var bar_rect: Rect2 = nav.get_global_rect()
	var on_bar: Array = row.get_children().filter(func(c: Node) -> bool: return (c as Control).visible).map(func(c: Node) -> String: return String(c.name))
	check("the HUD makes the touch menu, folded off with a mouse: the bar's buttons all there",
		menu != null and not bool(menu.call("is_folded")) and on_bar.size() == 10 and is_equal_approx(nav.scale.x, 1.0), on_bar)
	MenuScript.pixel_ratio_for_test = 2.0
	TouchControls.set_active(true)
	await get_tree().process_frame
	var left: Array = row.get_children().filter(func(c: Node) -> bool: return (c as Control).visible).map(func(c: Node) -> String: return String(c.name))
	var folded_rect: Rect2 = nav.get_global_rect()
	check("on a touch screen only Menu is on the bar, at the pad's scale, from its bottom left corner",
		bool(menu.call("is_folded")) and left == ["menubutton"] and nav.scale.x > 1.2
		and folded_rect.size.x < bar_rect.size.x * 0.3 and is_equal_approx(folded_rect.end.y, bar_rect.end.y)
		and is_equal_approx(folded_rect.position.x, MenuScript.FOLDED_LEFT), [left, nav.scale, folded_rect, bar_rect])
	var menu_button: Button = hud.get_node("%menubutton")
	menu_button.pressed.emit()
	var system: Control = hud.get_node("%systemmenu")
	var grid_ids: Array = []
	for b in (menu.get("grid") as Control).get_children():
		if (b as Control).visible:
			grid_ids.append(String(b.name))
	check("  Menu opens the grid of everything, not its dropdown: the bar's, Social's and Menu's own",
		menu.visible and not system.visible and grid_ids == Array(MenuScript.ITEMS), grid_ids)
	var drawn: Rect2 = Rect2(menu.global_position, menu.size * menu.scale.x)
	check("  above the bar and on the screen", drawn.end.y <= folded_rect.position.y + 0.5 and drawn.position.x >= 0.0
		and drawn.end.x <= 1280.0 and drawn.position.y >= 0.0, [drawn, folded_rect])
	var opened: Array = []
	var stats: Button = hud.get_node("%characterbutton")
	stats.pressed.connect(func(): opened.append("stats"))
	(menu.get("grid").get_node("characterbutton") as Button).pressed.emit()
	check("  a button there presses the bar's own, and the grid shuts", opened == ["stats"] and not menu.visible, opened)
	# THE OWNER'S ROW (0.91.3): Staff, Owner and Powers are wider than Menu, and
	# the folded bar grew both ways, off the left of his phone.
	var wide := Button.new()
	wide.text = "A very wide staff button"
	wide.custom_minimum_size = Vector2(240, 24)
	hud.get_node("%staffrow").add_child(wide)
	hud.get_node("%staffrow").visible = true
	await get_tree().process_frame
	var with_row: Rect2 = nav.get_global_rect()
	check("  a staff row wider than Menu grows the folded bar to the right, never off the left edge, and the bar sits in from the edge",
		is_equal_approx(with_row.position.x, MenuScript.FOLDED_LEFT) and with_row.position.x > 8.0, with_row)
	wide.queue_free()
	hud.get_node("%staffrow").visible = false
	await get_tree().process_frame
	hud.call("_mark_chat_button", true)
	check("  Menu wears Chat's dot while the bar is folded, as it is the whole bar", menu_button.text == "Menu •", menu_button.text)
	menu.call("open")
	check("  and the grid's Chat says it too", (menu.get("grid").get_node("chatbutton") as Button).text == "Chat •")
	hud.call("close_nav_menus")
	check("  closing the bar's menus shuts the grid", not menu.visible)
	hud.call("_mark_chat_button", false)
	TouchControls.set_active(false)
	await get_tree().process_frame
	var back: Array = row.get_children().filter(func(c: Node) -> bool: return (c as Control).visible).map(func(c: Node) -> String: return String(c.name))
	check("a key back: the bar as the scene made it, all nine buttons, Menu its own words",
		back == on_bar and nav.get_global_rect().is_equal_approx(bar_rect) and is_equal_approx(nav.scale.x, 1.0)
		and menu_button.text == "Menu", [back, nav.get_global_rect(), menu_button.text])
	menu_button.pressed.emit()
	check("  and Menu opens its own dropdown again", system.visible and not menu.visible)
	hud.call("close_nav_menus")
	MenuScript.pixel_ratio_for_test = 0.0
	hud.queue_free()
	await get_tree().process_frame

	# ---- the welcome for thumbs ----------------------------------------------------
	var was_seen_path: String = ControlsPanel.seen_path
	ControlsPanel.seen_path = "user://_suite_seen_phone.cfg"
	var card: ControlsPanel = (load("res://scene/ui/controls/controlspanel.tscn") as PackedScene).instantiate() as ControlsPanel
	add_child(card)
	await get_tree().process_frame
	card.open_welcome()
	await get_tree().process_frame
	var key_size: int = card.header_label.get_theme_font_size(&"font_size")
	var key_rows: int = card.key_grid.get_child_count() / 2
	TouchControls.set_active(true)
	await get_tree().process_frame
	var touch_size: int = card.header_label.get_theme_font_size(&"font_size")
	var touch_rows: int = card.key_grid.get_child_count() / 2
	var first_how: String = (card.key_grid.get_child(1) as Label).text if card.key_grid.get_child_count() > 1 else ""
	check("the welcome under a thumb: the six things a thumb does, in text half as big again, said again the moment the thumbs take over",
		touch_rows == ControlsPanel.TOUCH_WELCOME_ROWS.size() and touch_rows < key_rows
		and touch_size == int(round(key_size * ControlsPanel.TOUCH_TEXT)) and first_how == String(ControlsPanel.TOUCH_WELCOME_ROWS[0][1]),
		[touch_rows, key_rows, touch_size, key_size, first_how])
	await get_tree().process_frame
	check("  and it fits the screen", card.size.x <= 1280.0 and card.size.y <= 720.0 and card.position.y >= 0.0, card.size)
	check("  four lines: the way, Options in Menu, the potions and the free weapon (0.92.0)", ControlsPanel.welcome_words(true).split("\n").size() == 4
		and ControlsPanel.welcome_words(true).contains("free mythic weapon") and ControlsPanel.welcome_words(false).contains("free mythic")
		and ControlsPanel.welcome_words(true).contains("Options is in Menu"))
	card.open_controls()
	check("  Menu, then Controls still shows the whole list for thumbs", card.key_grid.get_child_count() / 2 == ControlsPanel.TOUCH_ROWS.size())
	TouchControls.set_active(false)
	card.open_welcome()
	check("  and a keyboard's welcome at its own size", card.header_label.get_theme_font_size(&"font_size") == key_size
		and card.key_grid.get_child_count() / 2 == key_rows)
	card.queue_free()
	ControlsPanel.seen_path = was_seen_path
	TouchControls.set_active(was_touch)
	await get_tree().process_frame
	print("  the phone's screen is the game's")


# =============================================================================
# THE WAY TO THE FIRST FIGHT (0.92.0)
# =============================================================================

func _test_the_way_to_the_first_fight() -> void:
	section("THE WAY TO THE FIRST FIGHT - a pointer to the first enemy, in town or a field, until the first kill (0.92.0; the town's own fight 0.185.0)")
	var GuideScript := preload("res://src/ui/guide.gd")
	check("shown for a new character, gone after the first kill (level 1 with no XP; any XP or level means a kill)",
		GuideScript.wanted(1, 0) and not GuideScript.wanted(1, 5) and not GuideScript.wanted(2, 0))
	# THE TOWN'S FIRST FIGHT (0.185.0): read from elusion.tscn as it is built,
	# so a change in the editor is what this checks against.
	var town: Node = (load("res://scene/elusion.tscn") as PackedScene).instantiate()
	add_child(town)
	await get_tree().process_frame
	var field: Node2D = GuideScript._portal(town, GuideScript.TownPortalField)
	var spawn: Node2D = town.get_node_or_null("playerspawn") as Node2D
	var ground: TileMapLayer = town.get_node_or_null("ground") as TileMapLayer
	check("the town has the Big Field's portal, by name, with its picture", field != null
		and field.name == GuideScript.PORTAL_PICTURE)
	check("  the first portal is gone (the owner: \"need to remove portal 1\"): the Big Field's is the town's only one",
		town.find_child("teleportnextarea", true, false) == null and town.find_children("teleporter", "", true, false).size() == 1)
	var on_floor: bool = spawn != null and ground != null and ground.get_cell_source_id(
		ground.local_to_map(ground.to_local(spawn.global_position))) != -1
	var far_from_field: bool = spawn != null and field != null and spawn.global_position.distance_to(field.global_position) > 600.0
	check("  a character appears on the floor, in the room the first portal stood in, far from the Big Field's portal",
		on_floor and far_from_field, [spawn.global_position if spawn != null else null, on_floor])
	var monsters: Array = []
	var enemies: Node = town.get_node_or_null("ysortworld/enemies")
	if enemies != null:
		for child in enemies.get_children():
			if child.is_in_group(&"enemies") or child.has_method("take_damage"):
				monsters.append(child)
	check("  its first fight: a monster in ysortworld/enemies (sorted with the player), and a respawner to bring it back",
		not monsters.is_empty() and town.get_node_or_null("enemyrespawner") != null, monsters)
	var find_src: String = _func_body(_code_src("res://src/ui/guide.gd"), "func _find_target(")
	check("  in town the » points at the nearest monster, and at the Big Field's portal while none stands",
		find_src.contains("area == \"elusion\" or area == \"bigfield\"") and find_src.contains("target = _portal(scene, TownPortalField)"))
	# THE WELCOME'S WORDS AGAINST THE TOWN (0.194.4). The town was rebuilt in
	# 0.185.0 and the card went on sending new players to a portal that was
	# gone. So its directions are held to where the scene has each thing.
	var shop_house: Node2D = town.find_child("shophouse", true, false) as Node2D
	var placed: bool = spawn != null and field != null and shop_house != null and not monsters.is_empty()
	var first: Vector2 = (monsters[0] as Node2D).global_position if not monsters.is_empty() else Vector2.ZERO
	check("the welcome's way is the town's: the first fight north and east of the spawn, the shop and the portal west of it, the portal north of the shop",
		placed and first.y < spawn.global_position.y - 200.0 and first.x > spawn.global_position.x + 200.0
		and field.global_position.x < first.x - 1000.0 and shop_house.global_position.x < field.global_position.x
		and field.global_position.y < shop_house.global_position.y - 100.0,
		[spawn.global_position, first, field.global_position, shop_house.global_position] if placed else [])
	var free_for: Dictionary = {}
	for free_id in (load("res://data/shops/generalstore.tres") as Resource).get("free"):
		# The file's own words, not the item: a clone has no item art to load it with.
		var item_text: String = FileAccess.get_file_as_string("res://data/items/weapons/%s.tres" % str(free_id))
		for class_id in ["warrior", "mage", "tank", "healer"]:
			if item_text.contains("required_classes = Array[String]([\"%s\"])" % class_id):
				free_for[class_id] = true
	for touch in [false, true]:
		var words: String = ControlsPanel.welcome_words(touch).to_lower()
		check("  and the card says it (%s): north, east, west, south, in that order, and one portal - the town has one" % ("a phone" if touch else "a keyboard"),
			words.find("north") >= 0 and words.find("north") < words.find("east") and words.find("east") < words.find("west")
			and words.find("west") < words.find("south") and words.count("portal") == 1 and not words.contains("walk south"), words)
		check("  and a free weapon for every class, which the shop has", words.contains("every class") and free_for.size() == 4, free_for)
	var skills: Array = []
	for hero in ["warrior", "mage", "tank", "healer"]:
		if _code_src("res://src/characters/%s.gd" % hero).contains("func touch_skill_name("):
			skills.append(hero)
	check("  and right-click as every class's skill, which all four have", skills.size() == 4
		and ControlsPanel.ROWS.any(func(row: Array) -> bool: return String(row[0]).begins_with("Your class skill")), skills)
	town.queue_free()
	await get_tree().process_frame
	var far: Dictionary = GuideScript.place(Vector2(100, 100), Vector2(600, 100))
	var near: Dictionary = GuideScript.place(Vector2(100, 100), Vector2(150, 100))
	check("the » circles the character turned toward a far target, and stands over a near one pointing down at it",
		(far["at"] as Vector2).is_equal_approx(Vector2(100 + GuideScript.RING, 100)) and is_zero_approx(float(far["angle"]))
		and bool(near["over"]) and is_equal_approx(float(near["angle"]), PI / 2.0)
		and (near["at"] as Vector2).is_equal_approx(Vector2(150, 100 - GuideScript.OVER)))
	var word_box := Vector2(180, 20)
	var up_words: Vector2 = GuideScript.words_at(GuideScript.place(Vector2(300, 300), Vector2(300, 0)), Vector2(20, 30), word_box)
	var down_words: Vector2 = GuideScript.words_at(GuideScript.place(Vector2(300, 300), Vector2(300, 700)), Vector2(20, 30), word_box)
	check("  its words sit on the far side of it from the character - above when it points up, below when down",
		up_words.y + word_box.y <= 300.0 - GuideScript.RING and down_words.y >= 300.0 + GuideScript.RING, [up_words, down_words])
	var answer := {"slot": 0, "updated_at": 1, "inventory": []}
	check("  a new character's save answered with its bag is adopted (starter potions, 0.92.0)",
		_func_body(_code_src("res://src/systems/serverstorage.gd"), "func heard_save(").contains("CharacterData.adopt_granted_bag(")
		and answer.get("inventory") is Array)
	check("  the » is a letter of the font, not a picture", ThemeDB.fallback_font.has_char("»".unicode_at(0))
		and not _code_src("res://src/ui/guide.gd").contains("draw_"))
	var hud_src: String = _func_body(_code_src("res://src/ui/characterhud.gd"), "func _ready(")
	check("  the HUD makes it, just after the pad, under every window",
		hud_src.contains("guide = GuideScript.new()") and hud_src.contains("move_child(guide, 1)"))
	print("  the way to the first fight is pointed at")


# =============================================================================
# CHAT YOU WALK WITH (0.93.1)
# =============================================================================

func _test_chat_you_walk_with() -> void:
	section("CHAT YOU WALK WITH - the Chat button opens the log you walk with; Enter types; a phone's chat rests and the thumbs still walk (0.93.1)")
	var was_touch: bool = TouchControls.active
	TouchControls.set_active(false)
	var chat: Control = (load("res://scene/ui/chat/chatpanel.tscn") as PackedScene).instantiate() as Control
	add_child(chat)
	await get_tree().process_frame
	chat.call("open")
	await get_tree().process_frame
	var from_button_typing: bool = bool(chat.call("is_typing"))
	var from_button_awake: bool = bool(chat.call("is_awake"))
	chat.call("close")
	chat.call("open", true)
	await get_tree().process_frame
	var to_type: bool = bool(chat.call("is_typing"))
	check("from the Chat button chat opens see-through with the keyboard on the game; opened to type, the box has it",
		not from_button_typing and not from_button_awake and to_type, [from_button_typing, from_button_awake, to_type])
	chat.call("close")
	var hud_src: String = _code_src("res://src/ui/characterhud.gd")
	check("  Enter opens it to type (toggle_chat(true)); the button's handler opens it to walk (toggle_chat())",
		_func_body(hud_src, "func open_chat_to_type(").contains("toggle_chat(true)")
		and _func_body(hud_src, "func _on_chat_pressed(").contains("toggle_chat()"))

	# ---- a phone: the window rests by itself ----
	TouchControls.set_active(true)
	chat.call("open")
	await get_tree().process_frame
	var awake_at_open: bool = bool(chat.call("is_awake"))
	chat.call("_on_rest_timer")
	var rested: bool = not bool(chat.call("is_awake")) and bool(chat.call("is_passing"))
	chat.call("wake_for_touch")
	var entry: LineEdit = chat.get("entry")
	entry.grab_focus()
	chat.call("_on_rest_timer")
	var stays_typing: bool = bool(chat.call("is_awake"))
	entry.release_focus()
	check("on a phone it opens awake and rests by itself %d s later, touches passing through to the stick; not while its box is typed in" % int(chat.get("TOUCH_REST_SECONDS")),
		awake_at_open and rested and stays_typing, [awake_at_open, rested, stays_typing])
	chat.queue_free()

	# ---- the thumbs walk while a box has the keyboard ----
	TouchControls.stick = Vector2(1, 0)
	TouchControls.stick_held = true
	TouchControls._physics_process(0.0)
	var held: bool = TouchControls.holds(&"move_right")
	TouchControls.stick = Vector2.ZERO
	TouchControls.stick_held = false
	TouchControls._physics_process(0.0)
	var let_go: bool = not TouchControls.holds(&"move_right")
	var player_src: String = _code_src("res://src/characters/player.gd")
	check("the stick's keys are the thumbs' (TouchControls.holds), and the character walks on them while a box has the keyboard",
		held and let_go and _func_body(player_src, "func _read_move_direction(").contains("TouchControls.holds(&\"move_right\")"),
		[held, let_go])
	check("  and attacks on the thumbs' Attack while typing - never on a key",
		player_src.contains("_typing_in_ui() and not TouchControls.holds(&\"attack\")")
		and _code_src("res://src/characters/tank.gd").contains("_typing_in_ui() and not TouchControls.holds(&\"attack\")"))
	TouchControls.set_active(was_touch)
	await get_tree().process_frame
	print("  chat walks with you")


func _test_a_trade_is_made_from_the_bag() -> void:
	section("A TRADE IS MADE FROM THE BAG - the card, beside the bag, give by a double-click or a drop, You give / You get (0.93.0)")
	var TradePanel: Script = load("res://src/ui/trade/tradepanel.gd") as Script
	var Prompt: Script = load("res://src/ui/trade/tradeprompt.gd") as Script
	var packed: PackedScene = load("res://scene/ui/trade/tradepanel.tscn") as PackedScene
	check("the trade window and its card load", TradePanel != null and Prompt != null and packed != null)
	if TradePanel == null or Prompt == null or packed == null:
		return
	# A clone without the art pack has none of these (PACK_STAND_INS).
	var stand_ins: Array = _stand_ins_for(["tinyhealthpotion", "ironsword"])

	# ---- beside the bag ----
	var screen := Vector2(1280, 720)
	var bag := Rect2(Vector2(997, 3), Vector2(274, 412))
	var left: Vector2 = TradePanel.docked_at(Vector2(440, 404), bag, screen)
	var right: Vector2 = TradePanel.docked_at(Vector2(440, 404), Rect2(Vector2(20, 40), Vector2(274, 412)), screen)
	var squeezed: Vector2 = TradePanel.docked_at(Vector2(440, 404), Rect2(Vector2(300, 400), Vector2(800, 412)), screen)
	check("the window stands left of the bag, level with its top; right of it when the left has no room; on the screen always",
		left == Vector2(549, 3) and right == Vector2(302, 40)
		and squeezed.x >= 0.0 and squeezed.x + 440.0 <= screen.x and squeezed.y + 404.0 <= screen.y,
		[left, right, squeezed])
	var trade_src: String = _code_src("res://src/ui/trade/tradepanel.gd")
	check("  a new trade on screen brings the bag and docks there (_render, open_panel -> _bring_the_bag -> show_inventory)",
		_func_body(trade_src, "func _render(").contains("_bring_the_bag.call_deferred()")
		and _func_body(trade_src, "func open_panel(").contains("_bring_the_bag()")
		and _func_body(trade_src, "func _bring_the_bag(").contains("show_inventory"))
	var scene_text: String = FileAccess.get_file_as_string("res://scene/ui/trade/tradepanel.tscn")
	check("  and it is smaller: 440 wide where it was 580 by 500",
		scene_text.contains("custom_minimum_size = Vector2(440, 0)") and not scene_text.contains("Vector2(580, 500)"))

	# ---- the columns ----
	check("the columns say You give and You get, and who has accepted",
		TradePanel.column_header("You get", false) == "You get"
		and TradePanel.column_header("You give", true) == "You give  · accepted")

	# ---- our side is what we give, from the bag ----
	var was_name: String = Api.username
	Api.username = "tester"
	var grid := InventoryContainer.new()
	grid.is_carry = true
	add_child(grid)
	grid.load_save_array([{"item_id": "tinyhealthpotion", "quantity": 5}, {"item_id": "ironsword", "quantity": 1}])
	var panel: Control = packed.instantiate() as Control
	add_child(panel)
	panel.set("bag_override", grid)
	panel.visible = true
	await get_tree().process_frame
	panel._apply_poll({"trade": _trade_payload(3, [{"item_id": "tinymanapotion", "quantity": 3}]), "resync": null})
	await get_tree().process_frame
	var hint: String = " ".join(_guild_texts_any(panel.you_list))
	check("an empty side says how to give: a double-click or a drag", hint.contains("Double-click") and hint.contains("drag"), hint)
	check("  and nothing of the bag is listed until it is given", panel.you_list.get_node_or_null("item_tinyhealthpotion") == null)
	panel.set("_busy", true)
	panel._wire_bag(true)
	check("a trade on screen takes the bag's double-click (and a finger held - held_is_double_click)",
		grid.held_is_double_click and grid.slot_double_clicked.is_connected(panel._on_bag_double_clicked))
	grid.slot_double_clicked.emit(grid.slots[0])
	await get_tree().process_frame
	var row: Node = panel.you_list.get_node_or_null("item_tinyhealthpotion")
	var count: Label = row.get_node_or_null("quantity") as Label if row != null else null
	check("  a double-click gives the cell's whole stack: a row, x5, with - + and x",
		count != null and count.text == "x5" and row.get_node_or_null("less") != null
		and row.get_node_or_null("more") != null and row.get_node_or_null("remove") != null,
		count.text if count else "no row")
	check("  and goes to the server as the offer (sent once the window is free)",
		panel._collect_offer() == [{"item_id": "tinyhealthpotion", "quantity": 5}] and bool(panel.get("_offer_dirty")),
		panel._collect_offer())
	await panel._step_quantity("tinyhealthpotion", 1)
	var capped: int = int(panel.get("_offer")["tinyhealthpotion"])
	await panel._step_quantity("tinyhealthpotion", -1)
	check("  + stops at what you hold, - takes one off", capped == 5 and int(panel.get("_offer")["tinyhealthpotion"]) == 4,
		[capped, panel.get("_offer")])
	var sword_drag := {"stack": grid.slots[1].stack.duplicate_stack(), "source_slot": grid.slots[1], "source_type": "inventory"}
	var bank_drag := {"stack": grid.slots[1].stack.duplicate_stack(), "source_slot": grid.slots[1], "source_type": "bank"}
	check("a cell dragged from the bag drops on your side; one from the bank or a loot bag does not",
		panel._can_drop_offer(Vector2.ZERO, sword_drag) and not panel._can_drop_offer(Vector2.ZERO, bank_drag)
		and not panel._can_drop_offer(Vector2.ZERO, {"stack": null, "source_type": "lootbag"}))
	await panel._drop_offer(Vector2.ZERO, sword_drag)
	var sword_row: Node = panel.you_list.get_node_or_null("item_ironsword")
	check("  dropped, it is given - one of a kind has no - or +",
		sword_row != null and sword_row.get_node_or_null("less") == null
		and (sword_row.get_node("quantity") as Label).text == "x1")
	await panel.remove_from_offer("tinyhealthpotion")
	check("the x takes it off", panel._collect_offer() == [{"item_id": "ironsword", "quantity": 1}], panel._collect_offer())
	await panel.add_from_bag("tinyhealthpotion", 99)
	check("  and nothing is given past what you hold", int(panel.get("_offer")["tinyhealthpotion"]) == 5)
	panel._apply_poll({"trade": null, "resync": null, "last": {"trade_id": "t-one", "state": "cancelled"}})
	check("the trade gone, a double-click in the bag means nothing again",
		not grid.held_is_double_click and not grid.slot_double_clicked.is_connected(panel._on_bag_double_clicked)
		and (panel.get("_offer") as Dictionary).is_empty())
	grid.held_is_double_click = true
	panel._apply_poll({"trade": _trade_payload(4, []), "resync": null})
	panel._wire_bag(true)
	check("  and the bank, holding the bag, keeps it", not grid.slot_double_clicked.is_connected(panel._on_bag_double_clicked))
	grid.held_is_double_click = false
	panel.queue_free()
	grid.queue_free()
	Api.username = was_name

	# ---- the card ----
	var hud: Node = (load("res://scene/ui/characterhud.tscn") as PackedScene).instantiate()
	hud._build_message_box()
	hud._build_status_strip()
	var card: Control = Prompt.attach(hud)
	hud.set("trade_prompt", card)
	var asked: Dictionary = {"trade_id": "t-20", "with": "bob", "from_them": true,
		"they_accepted": false, "you_accepted": false}
	hud._read_trade(asked)
	var words: String = (card.get("words") as Label).text
	var trade_button: Button = hud.get_node_or_null("%tradebutton") as Button
	check("a trade opened with you puts up a card - who, See offer, No thanks - and the Trade button's dot",
		card.visible and words == "bob wants to trade with you." and card.get("see_button") is Button
		and card.get("no_button") is Button and trade_button != null and trade_button.text == "Trade •", words)
	check("  the card says it, so the strip does not say it twice", not hud.status_strip.visible, hud.status_label.text)
	var sent: Array = []
	card.set("cancel_request", func(path: String, body: Dictionary, _t: float) -> Dictionary:
		sent.append([path, body])
		return {"ok": true, "status": 200, "data": {}})
	await card.call("_on_no")
	check("No thanks is the window's Decline: POST /api/trade/cancel, and the card goes",
		sent == [["/api/trade/cancel", {}]] and not card.visible, sent)
	hud._read_trade(asked)
	check("  a poll already in flight with that trade does not bring it back", not card.visible)
	hud._read_trade({"trade_id": "t-21", "with": "cara", "from_them": true, "they_accepted": false, "you_accepted": false})
	check("  a new one does", card.visible)
	hud._read_trade(null)
	check("  and when the trade has gone, so has the card", not card.visible)
	var hud_src: String = _code_src("res://src/ui/characterhud.gd")
	check("the HUD makes the card (TradePrompt.attach) and See offer opens the trade (toggle_trade)",
		_func_body(hud_src, "func _ready(").contains("TradePrompt.attach(self)")
		and _func_body(_code_src("res://src/ui/trade/tradeprompt.gd"), "func _on_see(").contains("toggle_trade"))
	hud.free()
	_drop_stand_ins(stand_ins)
	await get_tree().process_frame
	print("  a trade is made from the bag")


func _test_the_endless_run() -> void:
	section("THE ENDLESS - a corridor, a door, a horde of thousands drawn in one batch, a fall that is not a death (0.93.0)")
	var Run: GDScript = load("res://src/world/endless/endlessrun.gd") as GDScript
	var SwarmScript: GDScript = load("res://src/world/endless/swarm.gd") as GDScript
	check("the run, the swarm and its stand-ins load", Run != null and Run.can_instantiate()
		and SwarmScript != null and SwarmScript.can_instantiate())
	if Run == null or SwarmScript == null:
		return

	# ---- the curve ----
	var crowd_rises: bool = true
	var health_rises: bool = true
	for s in range(1, 30):
		if Run.stage_crowd(s + 1) < Run.stage_crowd(s) or Run.stage_health(s + 1) <= Run.stage_health(s):
			crowd_rises = false
			health_rises = false
	check("a stage is a minute; the crowd starts at 60, grows every stage and never passes 5,000 (3,000 before 0.148.0)",
		is_equal_approx(Run.STAGE_SECONDS, 60.0) and Run.stage_crowd(1) == 60 and crowd_rises
		and Run.stage_crowd(40) == SwarmScript.RUN_MOST and SwarmScript.RUN_MOST == 5000, [Run.stage_crowd(1), Run.stage_crowd(18)])
	check("  and every swarmling is tougher than the stage before's, past the cap too", health_rises
		and Run.stage_health(1) == 24.0 and Run.stage_health(40) > Run.stage_health(30))
	check("the lands come in the bands' order, light first and dark last, then round again",
		Run.land_of(1) == Element.Type.LIGHT and Run.land_of(2) == Element.Type.WIND
		and Run.land_of(7) == Element.Type.DARK and Run.land_of(8) == Element.Type.LIGHT)
	var scenes_exist: bool = true
	for land in Run.STAGE_LANDS:
		for kind in Run.ELITES[land]:
			if not ResourceLoader.exists("res://scene/enemy/%s.tscn" % kind):
				scenes_exist = false
		if not ResourceLoader.exists("res://scene/enemy/%s.tscn" % Run.BOSSES[land]):
			scenes_exist = false
	check("elites from stage 2, more as it goes; every land has elites and a boss whose scenes exist",
		Run.elites_at(1) == 0 and Run.elites_at(2) >= 1 and Run.elites_at(9) > Run.elites_at(2) and scenes_exist)

	# ---- the map ----
	check("the Endless is an area, named for players", AreaRegistry.has_area("endless")
		and AreaRegistry.display_name("endless") == "The Endless")
	var packed: PackedScene = load(str(AreaRegistry.AREAS.get("endless", ""))) as PackedScene
	var area: Node = packed.instantiate() if packed != null else null
	check("endless.tscn loads", area != null)
	if area == null:
		return
	var run_node: Node = area.get_node_or_null("endlessrun")
	var door: Node = area.get_node_or_null("ysortworld/props/rundoor")
	var ladder: Node = area.get_node_or_null("ysortworld/interactables/ladderup")
	check("it has its run, its door, the way up to town and the arrival from it",
		run_node != null and run_node.get_script() == Run and door != null and door.has_method("lock")
		and ladder != null and str(ladder.get("destination_scene_path")) == str(AreaRegistry.AREAS["elusion"])
		and _endless_arrival(area))
	check("  it tells no opening story, and its elites fight in the bullet zone",
		area.get("tells_story") == false and area.get("bullet_zone") == true)
	var arena: Rect2 = run_node.get("arena_rect")
	var corridor: Rect2 = run_node.get("corridor_rect")
	var start: Rect2 = run_node.get("start_rect")
	check("  the corridor stands in the arena, the start line is outside it past the door, and you wake inside it",
		arena.encloses(Rect2(corridor.position, Vector2(corridor.size.x, arena.end.y - corridor.position.y)))
		and not corridor.intersects(start) and arena.encloses(start) and corridor.has_point(run_node.get("wake_spot"))
		and corridor.has_point((door as Node2D).position + Vector2(0, 10)))
	# WALLED ALL ROUND (0.93.1; the owner: "we need walls around the whole
	# map now"). Every point along the four walls, and down both sides of
	# the corridor to the front wall, stands in a wall's collision.
	const Build := preload("res://src/tools/buildendless.gd")
	var walls: Array = _endless_wall_rects(area)
	var gaps: Array = []
	var probes: Array = []
	var x: float = Build.SIDE_LEFT + 9.0
	while x <= Build.SIDE_RIGHT - 9.0:
		probes.append(Vector2(x, Build.WALL_BACK - 10.0))
		probes.append(Vector2(x, Build.WALL_FRONT - 10.0))
		x += 8.0
	var y: float = Build.WALL_BACK + 4.0
	while y <= Build.WALL_FRONT - 4.0:
		probes.append(Vector2(Build.SIDE_LEFT, y))
		probes.append(Vector2(Build.SIDE_RIGHT, y))
		y += 8.0
	y = Build.DOOR_Y + 4.0
	while y <= Build.WALL_FRONT - 20.0:
		probes.append(Vector2(Build.CORRIDOR_LEFT, y))
		probes.append(Vector2(Build.CORRIDOR_RIGHT, y))
		y += 8.0
	for probe in probes:
		var held: bool = false
		for wall in walls:
			if (wall as Rect2).grow(0.01).has_point(probe):
				held = true
				break
		if not held:
			gaps.append(probe)
	check("  it is walled all round, and the corridor's sides run down to the front wall: %d points, no gap" % probes.size(),
		probes.size() > 700 and gaps.is_empty(), gaps.slice(0, 6))
	check("  and the swarm's floor stops at the walls' faces",
		arena.position.x >= Build.SIDE_LEFT + 4.5 and arena.end.x <= Build.SIDE_RIGHT - 4.5
		and arena.position.y >= Build.WALL_BACK and arena.end.y <= Build.WALL_FRONT - 28.0)
	# The owner: "please make symmetrical no overlapping". No wall piece's
	# picture lies over another's, and every piece has its mirror twin across
	# the middle (the back wall's within a pixel - its right corner is drawn a
	# pixel narrower than its left).
	var pictures: Array = _endless_wall_pictures(area)
	var overlaps: Array = []
	for i in pictures.size():
		for j in range(i + 1, pictures.size()):
			var both: Rect2 = (pictures[i][1] as Rect2).intersection(pictures[j][1] as Rect2)
			if both.get_area() > 0.01:
				overlaps.append("%s / %s" % [pictures[i][0], pictures[j][0]])
	check("  and its %d wall pieces are laid end to end: none drawn over another" % pictures.size(),
		pictures.size() > 100 and overlaps.is_empty(), overlaps.slice(0, 4))
	var unmatched: Array = []
	var mirror_of := {"wallcornerbackleft": "wallcornerbackright", "wallcornerbackright": "wallcornerbackleft",
		"wallcornerfrontleft": "wallcornerfrontright", "wallcornerfrontright": "wallcornerfrontleft"}
	for piece in _endless_walls(area):
		var kind: String = (piece as Node).scene_file_path.get_file().get_basename()
		var twin_kind: String = mirror_of.get(kind, kind)
		var at: Vector2 = (piece as Node2D).position
		var found: bool = false
		for other in _endless_walls(area):
			var other_at: Vector2 = (other as Node2D).position
			if (other as Node).scene_file_path.get_file().get_basename() == twin_kind \
					and absf(other_at.y - at.y) < 0.01 and absf(other_at.x + at.x - 1536.0) <= 1.01:
				found = true
				break
		if not found:
			unmatched.append("%s %s" % [kind, at])
	check("  and the walls are symmetrical: every piece has its mirror twin across the middle",
		unmatched.is_empty(), unmatched.slice(0, 4))
	area.free()
	var town: Node = (load(AreaRegistry.AREAS["elusion"]) as PackedScene).instantiate()
	# THE WAY IN IS THE BAR'S MINIGAMES (0.93.3, _test_minigames()): the owner,
	# "we need to get rid of ladder".
	var down: Array = []
	for n in town.find_children("*", "", true, false):
		if "destination_scene_path" in n and str(n.get("destination_scene_path")) == str(AreaRegistry.AREAS["endless"]):
			down.append(String(n.name))
	check("no ladder in the town square goes down to it: the way in is the bar's Minigames",
		down.is_empty() and town.get_node_or_null("ysortworld/interactables/endlessladder") == null, down)
	town.free()

	# ---- the swarm ----
	var swarm: Node2D = SwarmScript.new()
	swarm.set("arena", Rect2(0, 0, 800, 600))
	(swarm.get("keep_out") as Array).append(Rect2(350, 450, 100, 150))
	add_child(swarm)
	await get_tree().process_frame
	var made: int = int(swarm.call("spawn", 500, Vector2(400, 300)))
	var px: PackedFloat32Array = swarm.get("px")
	var py: PackedFloat32Array = swarm.get("py")
	var clear_of_you: bool = true
	for i in made:
		if Vector2(px[i], py[i]).distance_to(Vector2(400, 300)) < SwarmScript.SPAWN_CLEAR:
			clear_of_you = false
	check("the swarm comes in at the arena's edges, none near you", made == 500 and clear_of_you
		and int(swarm.get("alive")) == 500)
	for k in 60:
		swarm.call("_step", Vector2(400, 560), true)
	px = swarm.get("px")
	py = swarm.get("py")
	var in_corridor: int = 0
	var outside: int = 0
	for i in made:
		if Rect2(350, 450, 100, 150).has_point(Vector2(px[i], py[i])):
			in_corridor += 1
		if not Rect2(0, 0, 800, 600).has_point(Vector2(px[i], py[i])):
			outside += 1
	check("  it never walks into the corridor or off the floor, even after someone standing at the corridor's door",
		in_corridor == 0 and outside == 0, [in_corridor, outside])
	# The owner: "the enemies are kind of wobbly". Round a still player, how
	# far each one turns from one step to the next (radians, on average): 0.65
	# when each step obeyed the crowd's counts at once, about 0.17 carried.
	var calm: Node2D = SwarmScript.new()
	calm.set("arena", Rect2(0, 0, 800, 600))
	add_child(calm)
	await get_tree().process_frame
	calm.set("speed", 70.0)
	var crowd: int = int(calm.call("spawn", 600, Vector2(400, 300)))
	for k in 80:
		calm.call("_step", Vector2(400, 300), true)
	var turned: float = 0.0
	var turns: int = 0
	var was := PackedVector2Array()
	was.resize(crowd)
	for k in 12:
		var ox: PackedFloat32Array = (calm.get("px") as PackedFloat32Array).duplicate()
		var oy: PackedFloat32Array = (calm.get("py") as PackedFloat32Array).duplicate()
		calm.call("_step", Vector2(400, 300), true)
		var nx: PackedFloat32Array = calm.get("px")
		var ny: PackedFloat32Array = calm.get("py")
		for i in crowd:
			var moved := Vector2(nx[i] - ox[i], ny[i] - oy[i])
			if k > 0 and moved.length() > 0.5 and was[i].length() > 0.5:
				turned += absf(moved.angle_to(was[i]))
				turns += 1
			was[i] = moved
	var mean_turn: float = turned / maxf(1.0, float(turns))
	check("  it walks, it does not shake: round a still player one turns %.2f rad a step on average (under 0.3)" % mean_turn,
		turns > 1000 and mean_turn < 0.3)
	# The owner, of his video: "seems like the slimes are glitching when they
	# jump" (0.93.3). Drawn back to front: the buffer's feet, in order, never
	# go back up the screen.
	calm.call("_write_buffer")
	var drawn: PackedFloat32Array = calm.get("_buffer")
	var drawn_count: int = (calm.get("_order") as PackedInt32Array).size()
	var back_to_front: bool = drawn_count == int(calm.get("alive"))
	for k in range(1, drawn_count):
		if drawn[k * 16 + 7] < drawn[(k - 1) * 16 + 7]:
			back_to_front = false
			break
	check("  it is drawn back to front, every one once (%d), as y-sorting draws everything standing" % drawn_count,
		drawn_count > 500 and back_to_front)
	# And they stand apart: a crowd of 160 round a still player. Not the same
	# every run - the sway follows the clock (swarm.gd, WANDER_RATE) - so the
	# bar is under 40, against 147 before: 8 to 26 were seen over a dozen runs,
	# and under 24 failed one full run in 0.93.3.
	var ranks: Node2D = SwarmScript.new()
	ranks.set("arena", Rect2(0, 0, 1400, 1000))
	add_child(ranks)
	await get_tree().process_frame
	ranks.process_mode = Node.PROCESS_MODE_DISABLED
	ranks.set("speed", 70.0)
	ranks.call("spawn", 160, Vector2(700, 500))
	for k in 300:
		ranks.call("_step", Vector2(700, 500), true)
	var rx: PackedFloat32Array = ranks.get("px")
	var ry: PackedFloat32Array = ranks.get("py")
	var on_top: int = 0
	for i in 160:
		var closest: float = INF
		for j in 160:
			if i != j:
				closest = minf(closest, Vector2(rx[i], ry[i]).distance_to(Vector2(rx[j], ry[j])))
		# 6 px at the slimes' old size; two-thirds of it since 0.148.0.
		if closest < 6.0 * SwarmScript.DRAW_SCALE:
			on_top += 1
	check("  160 round a still player stand apart: %d of them within 6 px (at their size) of another (147 before 0.93.3), and %d still touch the player" % [on_top, int(ranks.get("_touching"))],
		on_top < 40 and int(ranks.get("_touching")) >= 3)
	ranks.queue_free()
	# The owner: "bleed damage is spreading". A stand-in keeps its swarmling.
	var keeper := Node2D.new()
	keeper.add_to_group(&"player")
	add_child(keeper)
	keeper.global_position = Vector2(400, 300)
	calm.call("_place_proxies")
	var held_before: PackedInt32Array = (calm.get("_held") as PackedInt32Array).duplicate()
	for k in 6:
		calm.call("_step", Vector2(400, 300), true)
		calm.call("_place_proxies")
	var held_after: PackedInt32Array = calm.get("_held")
	var kept: int = 0
	var could: int = 0
	var cstate: PackedByteArray = calm.get("state")
	for p in held_before.size():
		if held_before[p] >= 0 and cstate[held_before[p]] == 1:
			could += 1
			if held_after[p] == held_before[p]:
				kept += 1
	check("a stand-in keeps its swarmling from step to step while it lives and is near (%d of %d)" % [kept, could],
		could > 50 and kept == could)
	var stand_in: Node = null
	for child in calm.get_children():
		if child.is_in_group(&"enemies") and int(child.get("slot")) >= 0:
			stand_in = child
			break
	var wound := Node2D.new()
	stand_in.add_child(wound)
	stand_in.set_meta(&"bleed_wound", wound.get_instance_id())
	var first_slot: int = int(stand_in.get("slot"))
	stand_in.call("stand_on", first_slot, Vector2(5, 5))
	var stays: bool = not wound.is_queued_for_deletion()
	stand_in.call("stand_on", -1, Vector2.ZERO)
	var sheet_src: String = FileAccess.get_file_as_string("res://src/world/endless/swarm.gdshader")
	check("  and it walks at the Field's small slime's pace, 5 frames a second, not faster",
		sheet_src.contains("uniform float walk_speed = 5.0;"))
	check("  and a wound on it ends when it lets go, so it never bites the next slime",
		stays and wound.is_queued_for_deletion() and not stand_in.has_meta(&"bleed_wound")
		and stand_in.get_node_or_null("hurtbox") != null)
	keeper.queue_free()
	calm.queue_free()
	await get_tree().process_frame
	var proxies: Array = []
	var proxies_right: bool = true
	for child in swarm.get_children():
		if child.is_in_group(&"enemies"):
			proxies.append(child)
			if not child.has_meta(&"stress_copy") or not child.has_method("take_damage") \
					or (child.get_node("hurtbox") as Area2D).collision_layer != 8:
				proxies_right = false
	check("  %d stand-ins take its hits: in \"enemies\", marked as the owner's copies (never shared, counted or paid), a hurtbox on the monsters' layer" % proxies.size(),
		proxies.size() == SwarmScript.PROXIES + SwarmScript.FOCUS_PROXIES and proxies_right)
	swarm.set("max_hp", 30.0)
	swarm.call("spawn", 1, Vector2(-9999, -9999))
	var last: int = int(swarm.get("_high")) - 1
	var proxy: Node = proxies[0]
	proxy.call("stand_on", last, Vector2(10, 10))
	proxy.call("take_damage", 20)
	var hp_after: float = (swarm.get("hp") as PackedFloat32Array)[last]
	var slain_before: int = int(swarm.get("slain"))
	proxy.call("take_damage", 20)
	check("a blow on a stand-in is a blow on its swarmling; the one that kills it counts, and the stand-in lets go",
		is_equal_approx(hp_after, 10.0) and int(swarm.get("slain")) == slain_before + 1
		and not bool(swarm.call("is_alive", last)) and int(proxy.get("slot")) == -1)
	swarm.call("clear")
	check("  and the run's end empties it", int(swarm.get("alive")) == 0 and int(swarm.get("_high")) == 0)
	# NEVER BLENDED BY THE ENGINE (0.93.5; the owner: "they are litterally
	# zipping accross the field", "when they jump their graphics split accross
	# the screen"). With physics interpolation the renderer draws instance k
	# between its last buffer and this one, and the swarm's buffer is in a new
	# order every write, so slimes were drawn sliding from other slimes' spots.
	var swarm_mesh: MultiMeshInstance2D = swarm.get("_mesh") as MultiMeshInstance2D
	check("  drawn where they stand, never blended by the engine between two buffers in different orders",
		swarm_mesh != null and swarm_mesh.physics_interpolation_mode == Node.PHYSICS_INTERPOLATION_MODE_OFF
		and not swarm_mesh.is_physics_interpolated_and_enabled())
	var blended: Array = []
	for script_path in _all_gd_under("res://src"):
		if _is_suite_script(script_path):
			continue
		var code: String = _code_src(script_path)
		if code.contains("MultiMeshInstance2D.new()") and not (code.contains("PHYSICS_INTERPOLATION_MODE_OFF")
				and code.contains("multimesh_set_physics_interpolated(")):
			blended.append(script_path.get_file())
	check("  every MultiMesh the game builds is drawn as written, off on the node and on the MultiMesh", blended.is_empty(), blended)
	var proxy_code: String = _code_src("res://src/world/endless/swarmproxy.gd")
	var stand_at: int = proxy_code.find("func stand_on(")
	var stand_end: int = proxy_code.find("\nfunc ", stand_at + 1)
	check("  a stand-in moved to another swarmling is placed, not slid there",
		stand_at >= 0 and proxy_code.substr(stand_at, stand_end - stand_at).contains("reset_physics_interpolation()"))
	swarm.queue_free()
	check("one MultiMesh draws them, under everything standing, from the small slime's own sheet",
		_code_src("res://src/world/endless/swarm.gd").contains("MultiMeshInstance2D.new()")
		and SwarmScript.DRAW_Z < 0 and SwarmScript.SHEET.resource_path == "res://art/enemy/slime.png")

	# ---- a fall ----
	var run: Node = Run.new()
	add_child(run)
	await get_tree().process_frame
	var body := Node2D.new()
	body.set_script(_endless_body_script())
	add_child(body)
	body.global_position = Vector2(5000, 5000)
	check("off the Endless's floor a fall is an ordinary death", run.call("knock_out", body) == false)
	body.global_position = Vector2(800, 400)
	run.set("state", 1)
	var caught: bool = bool(run.call("knock_out", body))
	check("inside one it is caught: 1 health, back in the corridor, and the run over",
		caught and int(body.get("hp")) == 1 and body.global_position == run.get("wake_spot")
		and int(run.get("state")) == 2 and str(run.call("result_line")).begins_with("You lasted"))
	var player_src: String = _code_src("res://src/characters/player.gd")
	var take: String = _func_body(player_src, "func take_damage(")
	check("  Player.take_damage() asks the run before it starts dying, and heals nothing",
		take.find("_endless_catches_fall()") != -1 and take.find("_endless_catches_fall()") < take.find("_start_death_sequence()"))
	body.queue_free()
	if is_instance_valid(run.get("swarm")):
		(run.get("swarm") as Node).queue_free()
	run.queue_free()

	# ---- the door ----
	var crypt_door: Node = (load("res://scene/crypt/door.tscn") as PackedScene).instantiate()
	add_child(crypt_door)
	await get_tree().process_frame
	crypt_door.call("lock", true)
	crypt_door.call("work")
	var stayed_shut: bool = not bool(crypt_door.call("is_open"))
	crypt_door.call("lock", false)
	crypt_door.call("work")
	check("the run's door locks: the interact key does nothing until it is unlocked, then opens it",
		stayed_shut and bool(crypt_door.call("is_open")))
	crypt_door.queue_free()
	await get_tree().process_frame
	print("  the endless runs")


func _endless_wall_rects(area: Node) -> Array:
	"""Every wall's and pillar's collision in the Endless's props, as a
	rectangle in the area: the piece's place, its body's and its shape's
	(none of them turned or scaled). Read out of the tree, so no global_."""
	var rects: Array = []
	var props: Node = area.get_node_or_null("ysortworld/props")
	if props == null:
		return rects
	for piece in props.get_children():
		if not (piece is Node2D):
			continue
		for body in piece.get_children():
			if not (body is StaticBody2D):
				continue
			for shape_node in body.get_children():
				if not (shape_node is CollisionShape2D) or not ((shape_node as CollisionShape2D).shape is RectangleShape2D):
					continue
				var size: Vector2 = ((shape_node as CollisionShape2D).shape as RectangleShape2D).size
				var middle: Vector2 = (piece as Node2D).position + (body as Node2D).position + (shape_node as Node2D).position
				rects.append(Rect2(middle - size / 2.0, size))
	return rects


func _endless_walls(area: Node) -> Array:
	"""The Endless's wall pieces and pillars (the crypt's wall*.tscn and
	pillar.tscn) - not its door, candles or bones."""
	var found: Array = []
	var props: Node = area.get_node_or_null("ysortworld/props")
	if props == null:
		return found
	for piece in props.get_children():
		var file: String = (piece as Node).scene_file_path.get_file()
		if file.begins_with("wall") or file == "pillar.tscn":
			found.append(piece)
	return found


func _endless_wall_pictures(area: Node) -> Array:
	"""[name, rectangle] for every picture of a wall piece, a pillar and the
	door, in the area: the piece's place, the sprite's, its offset and its
	region, scaled (the door's are drawn twice size)."""
	var found: Array = []
	var pieces: Array = _endless_walls(area)
	var door: Node = area.get_node_or_null("ysortworld/props/rundoor")
	if door != null:
		pieces.append(door)
	for piece in pieces:
		for sprite in (piece as Node).get_children():
			if not (sprite is Sprite2D) or not ((sprite as Sprite2D).texture is AtlasTexture):
				continue
			var picture := sprite as Sprite2D
			var size: Vector2 = (picture.texture as AtlasTexture).region.size * picture.scale
			var middle: Vector2 = (piece as Node2D).position + picture.position + picture.offset * picture.scale
			found.append(["%s %s" % [(piece as Node).name, (piece as Node2D).position], Rect2(middle - size / 2.0, size)])
	return found


func _endless_arrival(area: Node) -> bool:
	for node in area.find_children("*", "", true, false):
		if str(node.get("portal_id")) == "endless_entrance":
			return true
	return false


func _endless_body_script() -> GDScript:
	var script := GDScript.new()
	script.source_code = "extends Node2D\nvar hp: int = 0\n"
	script.reload()
	return script


# =============================================================================
# THE PARTY'S RUN (0.93.3)
# =============================================================================
# The owner: "we need a 4 player party plan but can play solo duo or 3 or 4",
# then "lets do it". Three games' runs in one tree, each with a stand-in
# presence link that passes "en" to the others as the server does (JSON and
# back, "go" and "need" to the leader alone, "to" to one).

func _party_link_script() -> GDScript:
	var script := GDScript.new()
	script.source_code = """extends Node
signal run_received(from_id: int, data: Dictionary)
signal lead_changed(area: String, leader_id: int, sharers: int)
var me: int = 1
var leader: int = 1
var others: int = 1
var bodies: Dictionary = {}
var peers: Array = []
var sent: Array = []
var open: bool = true
func runs() -> bool:
	return open
func my_id() -> int:
	return me
func leader_for(_area: String) -> int:
	return leader
func sharers() -> int:
	return others
func remotes() -> Dictionary:
	return bodies
func send_run(data: Dictionary, to: int = -1) -> void:
	sent.append([data.duplicate(true), to])
	var wire: Variant = JSON.parse_string(JSON.stringify(data))
	for peer in peers:
		if to >= 0 and peer.me != to:
			continue
		if to < 0 and (data.has("go") or data.has("need")) and peer.me != leader:
			continue
		peer.run_received.emit(me, (wire as Dictionary).duplicate(true))
"""
	script.reload()
	return script


func _party_game(Run: GDScript, link: Node, at: Vector2, asks_ready: bool = false) -> Array:
	"""One game: an area holder with the run's door, the run, its party on
	`link`, and its player standing at `at`. [holder, run, party, player]."""
	const PartyScript := preload("res://src/world/endless/endlessparty.gd")
	var holder := Node2D.new()
	var props := Node2D.new()
	props.name = "props"
	var ysort := Node2D.new()
	ysort.name = "ysortworld"
	holder.add_child(ysort)
	ysort.add_child(props)
	var door: Node = (load("res://scene/crypt/door.tscn") as PackedScene).instantiate()
	door.name = "rundoor"
	props.add_child(door)
	var run: Node = Run.new()
	run.name = "endlessrun"
	run.set("arena_rect", Rect2(9, 34, 1518, 1344))
	run.set("corridor_rect", Rect2(694, 1030, 148, 376))
	run.set("start_rect", Rect2(729, 975, 78, 52))
	run.set("wake_spot", Vector2(768, 1240))
	# Through the door as before 0.161.0, unless asked: the Ready panel has
	# its own test (_test_ready_first()).
	run.set("asks_ready", asks_ready)
	var party: Node = PartyScript.new()
	party.name = "party"
	party.set("link", link)
	party.set("run", run)
	run.set("party", party)
	run.add_child(party)
	var player := Node2D.new()
	player.set_script(_endless_body_script())
	holder.add_child(player)
	player.global_position = at
	run.set("player_override", player)
	holder.add_child(run)
	holder.process_mode = Node.PROCESS_MODE_DISABLED
	add_child(holder)
	return [holder, run, party, player]


func _party_frames(games: Array, seconds: float, step: float = 0.05) -> void:
	"""Every game's run and party, frame by frame, as one tree would."""
	var t: float = 0.0
	while t < seconds:
		for g in games:
			(g[1] as Node).call("_process", step)
			(g[2] as Node).call("_process", step)
		t += step


func _same_swarm(a: Node, b: Node) -> Array:
	"""Where two copies of the swarm differ: slots alive in one and not the
	other, or alive in both with another batch, spot or health."""
	var out: Array = []
	var high: int = maxi(int(a.get("_high")), int(b.get("_high")))
	var sa: PackedByteArray = a.get("state")
	var sb: PackedByteArray = b.get("state")
	for i in high:
		var la: bool = sa[i] == 1
		var lb: bool = sb[i] == 1
		if la != lb:
			out.append("slot %d alive %s / %s" % [i, la, lb])
		elif la and ((a.get("gen") as PackedInt32Array)[i] != (b.get("gen") as PackedInt32Array)[i]
				or not is_equal_approx((a.get("px") as PackedFloat32Array)[i], (b.get("px") as PackedFloat32Array)[i])
				or not is_equal_approx((a.get("py") as PackedFloat32Array)[i], (b.get("py") as PackedFloat32Array)[i])
				or not is_equal_approx((a.get("hp") as PackedFloat32Array)[i], (b.get("hp") as PackedFloat32Array)[i])):
			out.append("slot %d differs" % i)
		if out.size() > 4:
			break
	return out


func _test_the_party_run() -> void:
	section("THE PARTY'S RUN - one countdown, one clock, one swarm, the door at each stage, a fall, a late arrival, a new leader (0.93.3)")
	var Run: GDScript = load("res://src/world/endless/endlessrun.gd") as GDScript
	const SwarmScript := preload("res://src/world/endless/swarm.gd")
	check("a party's scaling: more slimes, a little tougher, more elites, much tougher bosses - alone, as ever",
		Run.party_crowd(1) == 1.0 and Run.party_crowd(4) == 2.5 and is_equal_approx(Run.party_health(2), 1.2)
		and Run.party_elites(1) == 0 and Run.party_elites(4) == 3 and is_equal_approx(Run.party_boss(4), 3.25)
		and Run.crowd_for(1, 1) == Run.stage_crowd(1) and Run.crowd_for(1, 2) == 90
		and Run.crowd_for(30, 4) == SwarmScript.RUN_MOST)

	var LinkScript: GDScript = _party_link_script()
	var la: Node = LinkScript.new()
	var lb: Node = LinkScript.new()
	la.set("me", 1)
	lb.set("me", 2)
	for l in [la, lb]:
		l.set("leader", 1)
		l.set("others", 1)
		add_child(l)
	la.set("peers", [lb])
	lb.set("peers", [la])
	var a: Array = _party_game(Run, la, Vector2(760, 1200))
	var b: Array = _party_game(Run, lb, Vector2(780, 1200))
	await get_tree().process_frame
	await get_tree().process_frame
	la.set("bodies", {2: b[3]})
	lb.set("bodies", {1: a[3]})
	var run_a: Node = a[1]
	var run_b: Node = b[1]
	var swarm_a: Node = run_a.get("swarm")
	var swarm_b: Node = run_b.get("swarm")
	check("two games in a party's arena share the run: the first in leads, the other follows",
		bool(run_a.call("shared")) and bool(run_a.call("leading")) and bool(run_b.call("shared"))
		and not bool(run_b.call("leading")))

	# ---- through the door: one countdown, the door held ----
	(b[3] as Node2D).global_position = Vector2(768, 1000)
	_party_frames([a, b], 0.3)
	var door_a: Node = (a[0] as Node).get_node("ysortworld/props/rundoor")
	var door_b: Node = (b[0] as Node).get_node("ysortworld/props/rundoor")
	check("the follower steps through first: the leader starts the countdown, and both games count",
		int(run_a.get("state")) == 3 and int(run_b.get("state")) == 3
		and float(run_b.get("countdown_left")) > 4.0, [run_a.get("state"), run_b.get("state")])
	check("  the door is held open on both screens while it counts", bool(door_a.get("held"))
		and bool(door_b.get("held")) and bool(door_a.call("is_open")) and bool(door_b.call("is_open")))
	(a[3] as Node2D).global_position = Vector2(700, 800)
	(b[3] as Node2D).global_position = Vector2(840, 800)
	_party_frames([a, b], 5.0)
	check("at zero the clock starts on both, the door shuts, and the run is scaled for two",
		int(run_a.get("state")) == 1 and int(run_b.get("state")) == 1 and int(run_a.get("players")) == 2
		and int(run_b.get("players")) == 2 and not bool(door_a.get("held")) and bool(door_a.get("locked"))
		and bool(door_b.get("locked")), [run_a.get("state"), run_b.get("state"), run_a.get("players")])

	# ---- one swarm ----
	_party_frames([a, b], 2.0)
	var alive_a: int = int(swarm_a.get("alive"))
	var differ: Array = _same_swarm(swarm_a, swarm_b)
	check("the leader's slimes are born on both screens: the same slots, batches, spots and health (%d)" % alive_a,
		alive_a > 40 and int(swarm_b.get("alive")) == alive_a and differ.is_empty(), differ)
	check("  only the leader made them: the follower spawned none of its own, and its batches came by the wire",
		int(swarm_b.get("batch")) == int(swarm_a.get("batch")) and int(swarm_a.get("batch")) > 1)
	var target: int = -1
	var sb: PackedByteArray = swarm_b.get("state")
	for i in int(swarm_b.get("_high")):
		if sb[i] == 1:
			target = i
			break
	var number: int = (swarm_b.get("gen") as PackedInt32Array)[target]
	swarm_b.call("hurt", target, 5.0)
	_party_frames([a, b], 0.3)
	var hp_a: float = (swarm_a.get("hp") as PackedFloat32Array)[target]
	var hp_b: float = (swarm_b.get("hp") as PackedFloat32Array)[target]
	check("a hit landed on one screen is taken on the other: the same slime, the same health",
		is_equal_approx(hp_a, hp_b) and hp_a < float(run_a.call("stage_health", 1)) * 1.2 - 4.0, [hp_a, hp_b])
	swarm_b.call("hurt", target, 10000.0)
	_party_frames([a, b], 0.3)
	check("  and the blow that kills it kills it on both, yours on the screen that struck it",
		not bool(swarm_a.call("is_alive", target)) and not bool(swarm_b.call("is_alive", target))
		and int(swarm_b.get("my_slain")) == 1 and int(swarm_a.get("my_slain")) == 0
		and int(swarm_a.get("slain")) == 1)
	var other: int = -1
	var sa: PackedByteArray = swarm_a.get("state")
	for i in int(swarm_a.get("_high")):
		if sa[i] == 1:
			other = i
			break
	var other_hp: float = (swarm_a.get("hp") as PackedFloat32Array)[other]
	var other_gen: int = (swarm_a.get("gen") as PackedInt32Array)[other]
	check("  a hit meant for a slime of another batch - its slot born again since - takes nothing",
		not bool(swarm_a.call("hurt_remote", target, number, 5))
		and not bool(swarm_a.call("hurt_remote", other, other_gen + 1000, 5))
		and is_equal_approx((swarm_a.get("hp") as PackedFloat32Array)[other], other_hp))
	check("  the other players are where this game's slimes look for the nearest",
		(swarm_a.get("others") as PackedVector2Array).size() == 1
		and (swarm_a.get("others") as PackedVector2Array)[0] == (b[3] as Node2D).global_position)

	# ---- a fall, then a new stage ----
	# 0.97.1, the owner: "no reentry the have to wait for other person to die
	# but they should spawn by the chest". The door opened 3 s at each stage.
	var caught: bool = bool(run_b.call("knock_out", b[3]))
	_party_frames([a, b], 0.3)
	check("one falls: they wake by the chest, a step apart from where another would, and the run goes on for the party",
		caught and (b[3] as Node2D).global_position == run_b.call("wake_for")
		and run_b.call("wake_for") != run_a.call("wake_for")
		and (run_b.get("corridor_rect") as Rect2).has_point(run_b.call("wake_for")) and int(run_a.get("state")) == 1
		and int(run_b.get("state")) == 1 and not bool(run_b.get("my_in")))
	run_a.set("elapsed", 60.2)
	_party_frames([a, b], 3.5)
	check("  a new stage keeps the door shut on every screen: no way back in until the run is over",
		int(run_a.get("stage")) == 2 and int(run_b.get("stage")) == 2 and not bool(door_a.get("held"))
		and not bool(door_b.get("held")) and not bool(run_a.get("door_open")) and not bool(run_b.get("door_open"))
		and not bool(run_b.get("my_in")),
		[run_a.get("stage"), run_b.get("stage"), door_a.get("held"), door_b.get("held")])

	# ---- somebody walks in mid-run ----
	var lc: Node = LinkScript.new()
	lc.set("me", 3)
	lc.set("leader", 1)
	lc.set("others", 2)
	add_child(lc)
	la.set("others", 2)
	lb.set("others", 2)
	la.set("peers", [lb, lc])
	lb.set("peers", [la, lc])
	lc.set("peers", [la, lb])
	var c: Array = _party_game(Run, lc, Vector2(768, 1200))
	await get_tree().process_frame
	await get_tree().process_frame
	lc.set("bodies", {1: a[3], 2: b[3]})
	_party_frames([a, b, c], 0.3)
	var swarm_c: Node = (c[1] as Node).get("swarm")
	var differ_c: Array = _same_swarm(swarm_a, swarm_c)
	check("a game that walks in mid-run is sent everything: the clock, the stage and every slime as it stands (%d)"
		% int(swarm_c.get("alive")), int((c[1] as Node).get("state")) == 1 and int((c[1] as Node).get("stage")) == 2
		and int(swarm_c.get("alive")) == int(swarm_a.get("alive")) and int(swarm_c.get("alive")) > 40, differ_c)

	# ---- the leader goes ----
	for l in [lb, lc]:
		l.set("leader", 2)
		l.set("others", 1)
	lb.set("peers", [lc])
	lc.set("peers", [lb])
	lb.set("bodies", {3: c[3]})
	lc.set("bodies", {2: b[3]})
	(c[3] as Node2D).global_position = Vector2(700, 700)
	var batch_before: int = int(swarm_b.get("batch"))
	# A stage on, so the crowd is short and the new leader has slimes to make.
	run_b.set("elapsed", 120.3)
	_party_frames([b, c], 2.0)
	check("the leader leaves: the next in line runs the run from where it stands, and its slimes reach the other",
		bool(run_b.call("leading")) and int(run_b.get("state")) == 1 and int(swarm_b.get("batch")) > batch_before
		and int(swarm_c.get("batch")) == int(swarm_b.get("batch")), [batch_before, swarm_b.get("batch"), swarm_c.get("batch")])

	# ---- nobody in: over ----
	var c_fell: bool = bool((c[1] as Node).call("knock_out", c[3]))
	_party_frames([b, c], 0.5)
	# NOT IN ONE FRAME (0.189.1, endlessrun.gd NOBODY_IN_SECONDS): nobody in
	# for a moment is not over yet.
	var still_on: bool = int(run_b.get("state")) == 1
	_party_frames([b, c], preload("res://src/world/endless/endlessrun.gd").NOBODY_IN_SECONDS + 0.8)
	check("when nobody is in the run is over - after NOBODY_IN_SECONDS, not at once - one result for the party and your own kills",
		c_fell and still_on and int(run_b.get("state")) == 2 and int((c[1] as Node).get("state")) == 2
		and str(run_b.call("result_line")).begins_with("The party lasted")
		and str(run_b.call("result_line")).contains("yours"), [still_on, run_b.get("state"), run_b.call("result_line")])

	# ---- the wire, and the elites ----
	var wire: Array = (load("res://src/world/endless/endlessparty.gd") as GDScript).batch_wire(7, 99, 30, 2,
		PackedVector2Array([Vector2(10, 20)]), PackedInt32Array([4, 5]))
	check("a batch on the wire is whole numbers: number, seed, health, land, the points kept clear of, the slots",
		wire == [7, 99, 30, 2, 1, 10, 20, 4, 5])
	var run_src: String = _code_src("res://src/world/endless/endlessrun.gd")
	var base_src: String = _code_src("res://src/enemies/baseenemy.gd")
	var id_body: String = _func_body(base_src, "func get_enemy_id(")
	check("a run's elites and bosses carry the run's mark (shared, never paid), not the owner's stress mark",
		_func_body(run_src, "func _bring(").contains("set_meta(RUN_MARK, true)") and not run_src.contains("STRESS_MARK")
		and id_body.contains("&\"run_extra\"") and _func_body(base_src, "func net_props(").contains("\"rx\"")
		and _func_body(base_src, "func net_apply_props(").contains("set_meta(&\"run_extra\", true)"))
	var presence_src: String = _code_src("res://src/systems/presence.gd")
	check("the presence link says it speaks the run, and counts health itself where nothing is booked",
		presence_src.contains("\"en\": RUN_VERSION") and _func_body(presence_src, "func books(").contains("_lead_books")
		and _func_body(presence_src, "func server_health(").contains("_lead_books"))
	for g in [a, b, c]:
		(g[0] as Node).queue_free()
	for l in [la, lb, lc]:
		l.queue_free()
	await get_tree().process_frame
	print("  the party runs together")


# =============================================================================
# FEWER CLICKS (0.93.3)
# =============================================================================
# The owner: "making the UI more easy to navigate (less clicks to get done
# what the user wants to get done)". Measured first: selling took the Sell
# tab, the row and Sell; a loot bag, interact and then the mouse to Take
# all; banking the day's gold, typing the number; and nothing but a pet's
# tooltip said a right-click uses an item.

func _test_fewer_clicks() -> void:
	section("FEWER CLICKS - sell from the bag, interact takes all, Deposit all, every item says how it is used (0.93.3)")

	# ---- the shop buys by a double-click in the bag ----
	const T := ItemData.Type
	var potion: ItemData = _menu_item("zz_quick_potion", T.CONSUMABLE, 0, 20)
	potion.tier = 1
	var chest: ItemData = _menu_item("zz_quick_chest", T.ARMOR, ItemData.EquipSlot.CHEST)
	chest.tier = 5
	var coin: ItemData = _menu_item("zz_quick_coin", T.CURRENCY, 0, 99)
	for item in [potion, chest, coin]:
		ItemRegistry._items[item.item_id] = item
	var bag := InventoryContainer.new()
	bag.is_carry = true
	add_child(bag)
	bag.load_save_array([{"item_id": "zz_quick_potion", "quantity": 6}, {"item_id": "zz_quick_chest", "quantity": 1},
		{"item_id": "zz_quick_coin", "quantity": 40}])
	var panel: Node = (load("res://scene/ui/shop/shopinventory.tscn") as PackedScene).instantiate()
	add_child(panel)
	panel.inventory_override = bag
	panel.shop_id = "generalstore"
	var sent: Array = []
	var answer: Array = [{"ok": true, "status": 200, "data": {"item_id": "zz_quick_potion", "quantity": 1,
		"total_received": 10, "gold": 510, "inventory": [{"item_id": "zz_quick_potion", "quantity": 5},
		{"item_id": "zz_quick_chest", "quantity": 1}, {"item_id": "zz_quick_coin", "quantity": 40}]}}]
	panel.post_request = func(path: String, body: Dictionary) -> Dictionary:
		sent.append([path, body])
		return answer[0]
	panel.show_catalogue({"display_name": "Kingdom Supplies", "sell_multiplier": 0.05, "stock": [],
		"sell_prices": {"zz_quick_potion": 10, "zz_quick_chest": 1464}})
	panel.visible = true
	panel.call("_wire_bag", true)
	check("with the shop open, the bag's double-click (and a finger held) is the shop's",
		bag.held_is_double_click and bag.slot_double_clicked.is_connected(Callable(panel, "_on_bag_double_clicked")))
	var shop_src: String = _code_src("res://src/ui/shop/shopinventory.gd")
	check("  wired when it opens and let go when it closes, or is hidden any other way",
		_func_body(shop_src, "func open_for_shop(").contains("_wire_bag(true)")
		and _func_body(shop_src, "func close_shop(").contains("_wire_bag(false)")
		and _func_body(shop_src, "func _notification(").contains("_wire_bag(false)"))
	bag.slot_double_clicked.emit(bag.slots[0])
	await get_tree().process_frame
	check("a double-click on a stack sells one of it, by its cell",
		sent.size() == 1 and sent[0][0] == "/api/shop/sell" and sent[0][1].get("position") == 0
		and sent[0][1].get("item_id") == "zz_quick_potion" and sent[0][1].get("quantity") == 1, sent)
	check("  and the panel says what was sold", str(panel.notice_label.text).begins_with("Sold"), panel.notice_label.text)
	bag.slot_double_clicked.emit(bag.slots[1])
	await get_tree().process_frame
	check("a legendary piece asks again first, and nothing is sent",
		sent.size() == 1 and str(panel.notice_label.text).begins_with("Double-click it again"), panel.notice_label.text)
	answer[0] = {"ok": true, "status": 200, "data": {"item_id": "zz_quick_chest", "quantity": 1,
		"total_received": 1464, "gold": 1974, "inventory": [{"item_id": "zz_quick_potion", "quantity": 5}, null,
		{"item_id": "zz_quick_coin", "quantity": 40}]}}
	bag.slot_double_clicked.emit(bag.slots[1])
	await get_tree().process_frame
	check("  and the second double-click sells it", sent.size() == 2 and sent[1][1].get("item_id") == "zz_quick_chest")
	bag.slot_double_clicked.emit(bag.slots[2])
	await get_tree().process_frame
	check("what the shop does not buy is said, not sent",
		sent.size() == 2 and str(panel.notice_label.text).contains("does not buy"), panel.notice_label.text)
	panel.visible = false
	check("hidden, the bag's double-click means nothing again",
		not bag.held_is_double_click and not bag.slot_double_clicked.is_connected(Callable(panel, "_on_bag_double_clicked")))
	bag.held_is_double_click = true
	panel.visible = true
	panel.call("_wire_bag", true)
	check("  and if the bank already holds the bag, the shop leaves it alone",
		not bag.slot_double_clicked.is_connected(Callable(panel, "_on_bag_double_clicked")))
	bag.held_is_double_click = false
	panel.queue_free()
	bag.queue_free()
	for item in [potion, chest, coin]:
		ItemRegistry._items.erase(item.item_id)

	# ---- a loot bag: interact again takes all ----
	var bag_src: String = _code_src("res://src/world/lootbag.gd")
	var process: String = _func_body(bag_src, "func _process(")
	check("a second press of interact on an open loot bag takes all - after the nearest-bag gate, before opening",
		process.find("_is_nearest_candidate()") != -1
		and process.find("_is_nearest_candidate()") < process.find("_take_all_open()")
		and process.find("_take_all_open()") < process.find("_try_open()")
		and _func_body(bag_src, "func _take_all_open(").contains("\"take_all\""))
	var loot: Node = (load("res://scene/ui/lootbag/lootbaginventory.tscn") as PackedScene).instantiate()
	add_child(loot)
	var here := Node2D.new()
	var there := Node2D.new()
	loot.set("_world_bag", here)
	loot.visible = true
	check("  and only on that bag's own panel", loot.call("showing", here) and not loot.call("showing", there))
	check("  and Take all says the key does it too",
		str(loot.call("take_all_hint")).begins_with("Or press ") and str(loot.call("take_all_hint")).ends_with(" again"))
	loot.set("_world_bag", null)
	loot.queue_free()
	here.free()
	there.free()

	# ---- the bank: Deposit with nothing typed banks it all ----
	var bank: Node = (load("res://scene/ui/bank/bankinventory.tscn") as PackedScene).instantiate()
	add_child(bank)
	var deposit: Button = bank.get_node("%depositbuttons")
	var amount: LineEdit = bank.get_node("%goldinput")
	var empty_text: String = deposit.text
	amount.text = "250"
	amount.text_changed.emit("250")
	var typed_text: String = deposit.text
	check("the bank's Deposit says \"Deposit all\" with nothing typed, \"Deposit\" with an amount",
		empty_text == "Deposit all" and typed_text == "Deposit", [empty_text, typed_text])
	var bank_src: String = _code_src("res://src/ui/bank/bankinventory.gd")
	var deposit_body: String = _func_body(bank_src, "func _on_deposit_pressed(")
	var withdraw_body: String = _func_body(bank_src, "func _on_withdraw_pressed(")
	check("  and with nothing typed it banks all the gold carried; Withdraw still takes a number",
		deposit_body.contains("amount = int(p.gold)") and not withdraw_body.contains("get_bank_gold()\n\tif amount <= 0")
		and not withdraw_body.contains("amount = CharacterData.get_bank_gold()"))
	bank.queue_free()

	# ---- every item says how it is used ----
	var sword: ItemData = _menu_item("zz_quick_sword", T.WEAPON, ItemData.EquipSlot.WEAPON)
	var pet_item: ItemData = _menu_item("zz_quick_pet", T.PET)
	check("every kind of item with a use says how, in its tooltip",
		ItemTooltip.use_line(sword) == ItemTooltip.GEAR_USE_LINE
		and ItemTooltip.use_line(chest) == ItemTooltip.GEAR_USE_LINE
		and ItemTooltip.use_line(potion) == ItemTooltip.CONSUMABLE_USE_LINE
		and ItemTooltip.use_line(coin) == ItemTooltip.CURRENCY_USE_LINE
		and ItemTooltip.use_line(pet_item) == ItemTooltip.PET_USE_LINE,
		[ItemTooltip.use_line(sword), ItemTooltip.use_line(potion), ItemTooltip.use_line(coin)])
	check("  on a touch screen, hold; on the doll, it comes off",
		ItemTooltip.use_line(sword, true).begins_with("Hold") and ItemTooltip.use_line(potion, true).begins_with("Hold")
		and ItemTooltip.use_line(sword, false, true) == ItemTooltip.WORN_USE_LINE)
	var tip: Control = (load("res://scene/ui/inventory/itemtooltip.tscn") as PackedScene).instantiate()
	add_child(tip)
	await get_tree().process_frame
	ItemRegistry._items[sword.item_id] = sword
	tip.show_for_stack(ItemStack.new(sword, 1), null)
	var in_bag: String = tip.description_label.text
	var square := EquipmentSlot.new()
	tip.show_for_stack(ItemStack.new(sword, 1), square)
	var on_doll: String = tip.description_label.text
	check("  the tooltip over a sword in the bag says put it on; over the same sword worn, take it off",
		in_bag.contains(ItemTooltip.GEAR_USE_LINE) and on_doll.contains(ItemTooltip.WORN_USE_LINE)
		and not on_doll.contains(ItemTooltip.GEAR_USE_LINE), [in_bag, on_doll])
	ItemRegistry._items.erase(sword.item_id)
	square.free()
	tip.queue_free()
	await get_tree().process_frame
	print("  fewer clicks: selling, looting, banking and using")


func _test_minigames() -> void:
	section("MINIGAMES - the bar's button, the Endless once a day by the server's clock, a door one way in (0.93.3)")
	var Card: GDScript = load("res://src/ui/minigames/minigamescard.gd") as GDScript
	check("the Minigames card loads", Card != null and Card.can_instantiate())
	if Card == null:
		return
	check("it says a wait as the server does", Card.wait_text(48000) == "Back in 13h 20m" and Card.wait_text(3600) == "Back in 1h"
		and Card.wait_text(2700) == "Back in 45m" and Card.wait_text(59) == "Back in under a minute",
		[Card.wait_text(48000), Card.wait_text(3600), Card.wait_text(2700), Card.wait_text(59)])

	# ---- the bar ----
	var was_touch: bool = TouchControls.active
	TouchControls.set_active(false)
	# Nothing ready known yet, so the button wears no dot (0.113.0).
	Card.call("forget_news")
	var hud: Node = (load("res://scene/ui/characterhud.tscn") as PackedScene).instantiate()
	add_child(hud)
	await get_tree().process_frame
	var row: Array = hud.get_node("%navbuttons").get_children().map(func(c: Node) -> String: return String(c.name))
	var button: Button = hud.get_node("%minigamesbutton")
	check("Minigames is on the bar, between Social and Menu, in the bar's own size",
		row.slice(-3) == ["socialbutton", "minigamesbutton", "menubutton"] and button.text == "Minigames"
		and button.focus_mode == Control.FOCUS_NONE, row)
	check("  and in the touch screen's grid, after the bar's own",
		Array(preload("res://src/ui/touchmenu.gd").ITEMS).find("minigamesbutton") == 6)
	var card: Node = hud.get("minigames_card")
	check("the HUD makes its card, shut", card != null and not (card as Control).visible)
	if card == null:
		hud.queue_free()
		TouchControls.set_active(was_touch)
		return
	var asked: Array = []
	var sent: Array = []
	var went: Array = []
	var area: Array = ["elusion"]
	var listing: Array = [{"ok": true, "status": 200, "data": {"games": [{"id": "endless", "name": "The Endless",
		"wait_seconds": 86400, "entered_at": 0, "ready_in": 0}], "skips_wait": false}}]
	var entering: Array = [{"ok": true, "status": 200, "data": {"ok": true, "game": "endless", "entered_at": 1, "ready_in": 86400}}]
	card.list_request = func(path: String, _timeout: float) -> Dictionary:
		asked.append(path)
		return listing[0]
	card.enter_request = func(path: String, body: Dictionary, _timeout: float) -> Dictionary:
		sent.append([path, body])
		return entering[0]
	card.travel = func(area_id: String, spawn_id: String) -> void:
		went.append([area_id, spawn_id])
	card.area_now = func() -> String:
		return area[0]
	# Its tiles are made the first time it is opened (0.176.1).
	var unmade: bool = card.get("status") == null and not bool(card.get("built"))
	button.pressed.emit()
	await get_tree().process_frame
	var status: Label = card.get("status")
	var go: Button = card.get("go_button")
	check("  its tiles made as it first opens, not with the HUD", unmade and status != null and go != null)
	var drawn: Rect2 = (card as Control).get_global_rect()
	var under: Rect2 = button.get_global_rect()
	check("the button opens it, asks the server, and it says Ready beside Go",
		(card as Control).visible and asked == ["/api/minigames"] and status.text == "Ready" and go.text == "Go"
		and not go.disabled, [asked, status.text, go.text, go.disabled])
	check("  above the button, its right edge on the button's", drawn.end.y <= under.position.y
		and absf(drawn.end.x - under.end.x) <= 1.0, [drawn, under])
	button.pressed.emit()
	check("  pressed again it shuts", not (card as Control).visible)

	# ---- the day ----
	listing[0]["data"]["games"][0]["ready_in"] = 48000
	button.pressed.emit()
	await get_tree().process_frame
	check("within the day it says how long is left, and Go waits", status.text == "Back in 13h 20m" and go.disabled,
		[status.text, go.disabled])
	hud.call("toggle_nav_menu", "socialbutton")
	check("  a dropdown opened shuts it, as the bar's menus shut each other",
		not (card as Control).visible and (hud.get_node("%socialmenu") as Control).visible)
	button.pressed.emit()
	check("  and opening it shuts the dropdown", (card as Control).visible
		and not (hud.get_node("%socialmenu") as Control).visible)
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = Vector2(4, 4)
	hud.call("_click_outside_nav_menus", click)
	check("  a click elsewhere shuts it", not (card as Control).visible)

	# ---- Go ----
	listing[0]["data"]["games"][0]["ready_in"] = 0
	button.pressed.emit()
	await get_tree().process_frame
	go.pressed.emit()
	await get_tree().process_frame
	check("Go asks the server first, then takes you to the Endless's corridor, and the card shuts",
		sent == [["/api/minigames/enter", {"game": "endless"}]] and went == [["endless", "endless_entrance"]]
		and not (card as Control).visible, [sent, went])
	entering[0] = {"ok": false, "status": 409, "data": {"error": "Conflict", "ready_in": 7200,
		"message": "The Endless opens for you again in 2h."}}
	button.pressed.emit()
	await get_tree().process_frame
	go.pressed.emit()
	await get_tree().process_frame
	check("  the server's day says no: nowhere to go, how long is left, and Go waits",
		went.size() == 1 and (card as Control).visible and status.text == "Back in 2h" and go.disabled,
		[went, status.text, go.disabled])
	entering[0] = {"ok": false, "status": 0, "data": {}}
	(card as Control).call("take_listing", listing[0])
	go.pressed.emit()
	await get_tree().process_frame
	check("  no answer at all: it says so and Go can be pressed again",
		went.size() == 1 and status.text == "Could not reach the server - try again." and not go.disabled,
		[went, status.text, go.disabled])
	(card as Control).call("take_listing", {"ok": false, "status": 0})
	await get_tree().process_frame
	check("  and so it says when the card could not ask, with Go there - the server decides at Go",
		status.text == "Could not reach the server - try again." and not go.disabled, [status.text, go.disabled])
	hud.call("close_nav_menus")

	# ---- Leave ----
	area[0] = "endless"
	var asked_before: int = asked.size()
	button.pressed.emit()
	await get_tree().process_frame
	check("in the Endless it asks nothing and says Leave", asked.size() == asked_before
		and status.text == "You are in the Endless." and go.text == "Leave" and not go.disabled, [status.text, go.text])
	go.pressed.emit()
	check("  Leave goes up to town, the server not asked, and the card shuts",
		went.back() == ["elusion", ""] and sent.size() == 3 and not (card as Control).visible, [went, sent.size()])
	hud.queue_free()
	TouchControls.set_active(was_touch)
	await get_tree().process_frame

	# ---- the door, one way in ----
	var door: Node2D = (load("res://scene/crypt/door.tscn") as PackedScene).instantiate()
	door.position = Vector2(-4000, -4000)
	add_child(door)
	await get_tree().process_frame
	door.call("_show", true, false)
	door.call("one_way", true)
	door.call("one_way", true)
	var walker := CharacterBody2D.new()
	walker.motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	var round_shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 7.0
	round_shape.shape = circle
	walker.add_child(round_shape)
	walker.collision_layer = 4
	walker.collision_mask = 19
	add_child(walker)
	walker.global_position = door.global_position + Vector2(0, 30)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var up: KinematicCollision2D = walker.move_and_collide(Vector2(0, -70))
	var above: float = walker.global_position.y - door.global_position.y
	var down_hit: KinematicCollision2D = walker.move_and_collide(Vector2(0, 70))
	var after: float = walker.global_position.y - door.global_position.y
	check("the Endless's door, open, lets a player in from below and not back out from above",
		up == null and above <= -39.0 and down_hit != null and after <= -16.0, [up != null, above, after])
	walker.global_position = door.global_position + Vector2(0, 30)
	walker.move_and_collide(Vector2(0, -12))
	var half_back: KinematicCollision2D = walker.move_and_collide(Vector2(0, 30))
	check("  half way through and back is allowed: you are not in till you are past it", half_back == null,
		walker.global_position.y - door.global_position.y)
	walker.collision_layer = 8
	walker.collision_mask = 3
	walker.global_position = door.global_position + Vector2(0, -40)
	var monster_hit: KinematicCollision2D = walker.move_and_collide(Vector2(0, 80))
	check("  only a player: a monster's body goes through it as before", monster_hit == null)
	var edges: int = door.find_children("oneway", "StaticBody2D", true, false).size()
	check("  one edge, however often it is asked for, and it comes off", edges == 1)
	door.call("one_way", false)
	await get_tree().process_frame
	check("  ...when switched off", door.find_children("oneway", "StaticBody2D", true, false).is_empty())
	walker.queue_free()
	door.queue_free()
	var run_src: String = _code_only(FileAccess.get_file_as_string("res://src/world/endless/endlessrun.gd"))
	check("the run makes its door one way when it starts",
		run_src.contains("_one_way_door.call_deferred()") and run_src.contains("door.call(\"one_way\", true)"))
	await get_tree().process_frame
	Card.call("forget_news")
	print("  minigames: a button, a day, a door one way")


# =============================================================================
# FEEL EACH LAND, AND MORE ELITES (0.93.3)
# =============================================================================
# The owner: "we need to spawn more elites in as time progresses also we need
# to really feel each elements effect", then soaked a defence cut, freeze a
# real freeze, dark double damage, and wind's shove a path of spikes that hits
# three times. The effects' own checks are in testrunner_7's boss section.

func _land_body_script() -> GDScript:
	var script := GDScript.new()
	script.source_code = "extends Node2D\nvar hp: int = 100\nvar taken: Array = []\n" \
		+ "func take_damage(amount: int, element: int = 0) -> void:\n\ttaken.append([amount, element])\n"
	script.reload()
	return script


func _test_feel_each_land() -> void:
	section("FEEL EACH LAND - the swarm's touch carries the land's effect, wind's spike paths, the floor's tint, more elites (0.93.3)")
	var Run: GDScript = load("res://src/world/endless/endlessrun.gd") as GDScript
	var SpikePath: GDScript = load("res://src/world/endless/spikepath.gd") as GDScript
	var SwarmScript: GDScript = load("res://src/world/endless/swarm.gd") as GDScript
	const FX := preload("res://src/characters/statuseffects.gd")
	check("the run, the swarm and the spike path load", Run != null and SpikePath != null and SwarmScript != null
		and SpikePath.can_instantiate())
	if Run == null or SpikePath == null or SwarmScript == null:
		return

	# ---- what each land does ----
	var felt: Dictionary = {}
	for land in Run.STAGE_LANDS:
		felt[Element.name_for(land)] = Run.touch_effect_for(land)
	check("the touch carries each land's effect - none in wind, whose spikes shove", felt == {
		Element.name_for(Element.Type.LIGHT): FX.DAZZLE, Element.name_for(Element.Type.WIND): &"",
		Element.name_for(Element.Type.WATER): FX.SOAKED, Element.name_for(Element.Type.ICE): FX.CHILL,
		Element.name_for(Element.Type.EARTH): FX.ROOT, Element.name_for(Element.Type.FIRE): FX.BURN,
		Element.name_for(Element.Type.DARK): FX.WITHER}, felt)
	var said: bool = true
	var tinted: bool = true
	for land in Run.STAGE_LANDS:
		said = said and str(Run.LAND_FELT.get(land, "")) != ""
		tinted = tinted and Run.floor_tint_for(land).a > 0.0
	check("  each land says what it does, and tints the floor", said and tinted)

	# ---- the touch ----
	var victim := Node2D.new()
	victim.set_script(_land_body_script())
	add_child(victim)
	victim.global_position = Vector2(-3000, -3000)
	victim.reset_physics_interpolation()
	var fx: Node = FX.attach(victim)
	fx.set_physics_process(false)
	var swarm: Node2D = SwarmScript.new()
	swarm.set("touch_effect", FX.CHILL)
	var first: bool = bool(swarm.call("touch_effect_on", victim, 10))
	var again: bool = bool(swarm.call("touch_effect_on", victim, 10))
	swarm.set("_effect_left", 0.0)
	var later: bool = bool(swarm.call("touch_effect_on", victim, 10))
	check("a touch that hurts puts the land's effect on you, at most once every %.1f s" % SwarmScript.EFFECT_GAP,
		first and not again and later and fx.started.count(FX.CHILL) == 1 and int(fx.chill_stacks) == 2,
		[first, again, later, fx.chill_stacks])
	swarm.set("touch_effect", &"")
	swarm.set("_effect_left", 0.0)
	check("  and none where the land has none", not bool(swarm.call("touch_effect_on", victim, 10)))
	swarm.free()
	fx.call("clear_all")

	# ---- wind's spike paths ----
	var path: Node2D = SpikePath.new()
	path.set("direction", Vector2.RIGHT)
	path.set("count", 6)
	path.set("damage", 9)
	path.set("target", victim)
	add_child(path)
	path.global_position = victim.global_position + Vector2(-60, 4)
	path.reset_physics_interpolation()
	path.set_physics_process(false)
	var spikes: Array = path.get("spikes")
	path.call("advance", SpikePath.WARN_SECONDS - 0.05)
	var warned: bool = int(path.get("hits")) == 0 and is_equal_approx((spikes[0] as Sprite2D).modulate.a, SpikePath.WARN_ALPHA) \
		and (spikes[0] as Sprite2D).texture == SpikePath.FRAMES[0]
	path.call("advance", 0.1)
	var after_one: int = (victim.get("taken") as Array).size()
	path.call("advance", SpikePath.TICK_SECONDS)
	path.call("advance", SpikePath.TICK_SECONDS)
	check("a spike path warns first (the down picture, faint), then rises down, half, up, the spike door's own pictures",
		warned and after_one == 1 and (spikes[0] as Sprite2D).texture == SpikePath.FRAMES[2]
		and spikes.size() == 6 and SpikePath.FRAMES[1].resource_path == "res://art/doors/spikeshalf.png")
	check("  stuck in the path, all three ticks hit and push you along it",
		int(path.get("hits")) == 3 and victim.get("taken") == [[9, Element.Type.WIND], [9, Element.Type.WIND], [9, Element.Type.WIND]]
		and fx.started.count(FX.SHOVE) == 3 and float(fx.shove_velocity.x) > 0.0 and is_zero_approx(float(fx.shove_velocity.y)),
		[path.get("hits"), victim.get("taken"), fx.shove_velocity])
	path.call("advance", SpikePath.TICK_SECONDS + SpikePath.SINK_SECONDS + 0.05)
	await get_tree().process_frame
	check("  then it sinks and is gone", not is_instance_valid(path))
	var aside: Node2D = SpikePath.new()
	aside.set("direction", Vector2.RIGHT)
	aside.set("count", 6)
	aside.set("target", victim)
	add_child(aside)
	aside.global_position = victim.global_position + Vector2(-60, 40)
	aside.reset_physics_interpolation()
	aside.set_physics_process(false)
	aside.call("advance", SpikePath.WARN_SECONDS + SpikePath.TICK_SECONDS * 3.0)
	check("  stepped out of it on the warning, none land", int(aside.get("hits")) == 0)
	aside.queue_free()

	# ---- the run ----
	var run: Node = Run.new()
	run.set("arena_rect", Rect2(9, 34, 1518, 1344))
	run.set("corridor_rect", Rect2(694, 1030, 148, 376))
	add_child(run)
	await get_tree().process_frame
	run.set("state", 1)
	run.call("_enter_stage", 4)
	var hud: Node = run.get("_hud")
	check("a stage of ice: the swarm's touch chills, the banner says the cold freezes you",
		(run.get("swarm") as Node).get("touch_effect") == FX.CHILL
		and str((hud.get("banner_line") as Label).text) == "The cold freezes you"
		and (hud.get("banner_line") as Label).visible, (hud.get("banner_line") as Label).text)
	run.call("_ease_floor", 10.0)
	var wash: ColorRect = run.get("floor_wash")
	check("  and a wash of ice's colour comes over the floor, added, under the swarm",
		wash.is_inside_tree() and wash.color.is_equal_approx(Run.floor_tint_for(Element.Type.ICE))
		and (wash.material as CanvasItemMaterial).blend_mode == CanvasItemMaterial.BLEND_MODE_ADD
		and wash.z_index < SwarmScript.DRAW_Z, wash.color)
	run.call("_enter_stage", 2)
	check("a stage of wind: no touch effect - its spikes shove", (run.get("swarm") as Node).get("touch_effect") == &"")
	victim.global_position = Vector2(768, 600)
	victim.reset_physics_interpolation()
	var raised: Node2D = run.call("raise_spikes", victim)
	var on_floor: bool = raised != null
	var near: bool = false
	if raised != null:
		for spike in raised.get("spikes"):
			on_floor = on_floor and bool(run.call("in_arena", (spike as Sprite2D).global_position))
		var local: Vector2 = victim.global_position - raised.global_position
		var dir: Vector2 = raised.get("direction")
		near = absf(local.dot(dir.orthogonal())) <= Run.SPIKE_MISS + 0.01 and local.dot(dir) >= 0.0
		raised.queue_free()
	check("  each one near you, starting behind you, every spike on the arena's floor",
		on_floor and near and int(raised.get("count")) >= 3 if raised != null else false)
	run.set("state", 2)
	run.call("_ease_floor", 10.0)
	check("  and the floor is plain again once the run is over", is_zero_approx(wash.color.a))

	# ---- more elites ----
	var per_minute: float = 60.0 / Run.elite_gap(10) * float(Run.elites_at(10))
	check("elite waves come faster and bigger: about %.0f a minute at stage 10 (8 before)" % per_minute,
		is_equal_approx(Run.elite_gap(2), 28.0) and is_equal_approx(Run.elite_gap(10), Run.ELITE_GAP_MIN)
		and Run.elites_at(1) == 0 and Run.elites_at(10) == 6 and per_minute >= 20.0, per_minute)
	var standing := Node2D.new()
	var falling := Node2D.new()
	var dying_script := GDScript.new()
	dying_script.source_code = "extends Node2D\nvar is_dying: bool = true\n"
	dying_script.reload()
	falling.set_script(dying_script)
	var gone := Node2D.new()
	add_child(standing)
	add_child(falling)
	run.set("_extras", [standing, falling, gone])
	gone.free()
	check("  never more than %d alive (+%d for each other player), counting only those standing"
		% [Run.ELITES_ALIVE, Run.ELITES_ALIVE_EACH],
		Run.elites_alive_cap(1) == 40 and Run.elites_alive_cap(4) == 70 and int(run.call("elites_alive")) == 1,
		run.call("elites_alive"))
	var run_src: String = _code_src("res://src/world/endless/endlessrun.gd")
	check("  a wave waits while the arena is full", run_src.contains("for i in mini(wave, room):")
		and run_src.contains("if wave > 0 and room <= 0:"))
	run.set("_extras", [])
	standing.queue_free()
	falling.queue_free()
	if is_instance_valid(run.get("swarm")):
		(run.get("swarm") as Node).queue_free()
	run.queue_free()
	await get_tree().process_frame
	check("  the wash goes with the run", not is_instance_valid(wash))

	# ---- frozen, you ----
	var me: Node2D = (load("res://scene/characters/warrior.tscn") as PackedScene).instantiate()
	me.set_physics_process(false)
	add_child(me)
	var mine: Node = FX.of(me)
	for k in FX.CHILL_TO_FREEZE:
		mine.apply(FX.CHILL)
	var sprite: AnimatedSprite2D = me.get_node("animatedsprite2d")
	sprite.speed_scale = 1.0
	var still: bool = bool(me.call("effects_still_sprite", sprite))
	check("frozen, your character cannot attack and its animation stops on its frame",
		not me.effects_let_attack() and still and is_zero_approx(sprite.speed_scale))
	mine.advance(FX.FROZEN_SECONDS + 0.01)
	check("  and thawed, both come back", me.effects_let_attack() and not bool(me.call("effects_still_sprite", sprite)))
	var healer_src: String = _code_src("res://src/characters/healer.gd")
	check("  the healer's held beam asks too", _func_body(healer_src, "func _is_attack_input_held(").contains("effects_let_attack()"))
	me.queue_free()
	victim.queue_free()
	await get_tree().process_frame
	print("  each land felt, wind's spikes, more elites")



# =============================================================================
# THE ENDLESS'S CHEST (0.93.4)
# =============================================================================

func _test_endless_chest() -> void:
	section("THE ENDLESS'S CHEST - elites and bosses pay into it, loot only, held to the run's schedule (0.93.4)")
	var Run: GDScript = load("res://src/world/endless/endlessrun.gd") as GDScript
	var Chest: GDScript = load("res://src/world/endless/endlesschest.gd") as GDScript
	var Card: GDScript = load("res://src/ui/minigames/minigamescard.gd") as GDScript
	check("the chest loads", Chest != null and Chest.can_instantiate())
	if Chest == null or Run == null or Card == null:
		return
	# A clone without the art pack has none of these (PACK_STAND_INS).
	var stand_ins: Array = _stand_ins_for(["coppercoin", "ironsword"])

	# ---- the schedule the server holds a kill to ----
	var enemy_id_of := func(scene_name: String) -> String:
		var node: Node = (load("res://scene/enemy/%s.tscn" % scene_name) as PackedScene).instantiate()
		var data: Variant = node.get("enemy_data")
		if data == null and node.get_script() != null:
			data = (node.get_script() as Script).get_script_constant_map().get("ENEMY_DATA")
		node.free()
		return str(data.enemy_id) if data != null else ""
	var made: Dictionary = Run.schedule()
	var ids: Dictionary = {"elite_scenes": [], "boss_scenes": []}
	for key in ids.keys():
		for scene_name in made[key]:
			var eid: String = enemy_id_of.call(String(scene_name))
			if not (ids[key] as Array).has(eid):
				(ids[key] as Array).append(eid)
		(ids[key] as Array).sort()
	var file := FileAccess.open("res://data/gamedata.json", FileAccess.READ)
	var parsed: Variant = JSON.parse_string(file.get_as_text()) if file != null else null
	var exported: Dictionary = (parsed as Dictionary).get("endless", {}) if parsed is Dictionary else {}
	var stages: Array = made["stages"]
	var written: Array = exported.get("stages", [])
	var same: bool = written.size() == stages.size()
	for i in mini(written.size(), stages.size()):
		same = same and int(written[i].get("gap", -1)) == int(stages[i]["gap"]) \
			and int(written[i].get("wave", -1)) == int(stages[i]["wave"])
	var listed := func(key: String) -> Array:
		var out: Array = []
		for each in exported.get(key, []):
			out.append(str(each))
		return out
	check("gamedata.json carries the run's schedule as endlessrun.gd makes it (change a wave: re-export, copy to the API)",
		same and int(exported.get("alive_most", -1)) == int(made["alive_most"])
		and int(exported.get("boss_every", -1)) == Run.BOSS_EVERY
		and int(exported.get("stage_seconds", -1)) == int(Run.STAGE_SECONDS)
		and listed.call("elites") == ids["elite_scenes"] and listed.call("bosses") == ids["boss_scenes"],
		[written.size(), stages.size(), exported.get("alive_most"), listed.call("bosses"), ids["boss_scenes"]])
	check("  every monster it sends is a known enemy - the dark boss is 'boss' - at the biggest party's waves",
		not (ids["elite_scenes"] as Array).has("") and (ids["boss_scenes"] as Array).has("boss")
		and int(stages[0]["wave"]) == 0 and int(stages[1]["wave"]) == 1 + 1 + 3 and int(stages[9]["wave"]) == 1 + 5 + 3
		and int(stages[9]["gap"]) == 15 and int(made["alive_most"]) == 70, [stages[1], stages[9]])

	# ---- a run's elite pays into the chest, not the kill route ----
	var stand := GDScript.new()
	stand.source_code = "extends Node2D\nvar notices: Array = []\n" \
		+ "func show_notice(message: String) -> void:\n\tnotices.append(message)\n"
	stand.reload()
	var player: Node2D = Node2D.new()
	player.set_script(stand)
	player.add_to_group("player")
	add_child(player)
	var chest: Node2D = Chest.new()
	var reads: Array = []
	var answer: Array = [{"ok": true, "status": 200, "data": {"bag_id": "chest:endless:0", "cells": 36, "columns": 6,
		"contents": [{"position": 0, "item_id": "coppercoin", "quantity": 40},
			{"position": 7, "item_id": "ironsword", "quantity": 1}]}}]
	chest.chest_request = func(game: String, slot: int) -> Dictionary:
		reads.append([game, slot])
		await get_tree().process_frame
		return answer[0]
	chest.slot_now = func() -> int:
		return 0
	add_child(chest)
	await get_tree().process_frame
	await get_tree().process_frame
	await get_tree().process_frame
	var contents: Array = chest.get_contents()
	check("the chest asks the server what is in it, and lays the cells out by position, its count over the lid",
		reads == [["endless", 0]] and int(chest.get("used")) == 2 and chest.cells_text() == "×2"
		and contents.size() == 36 and contents[7] is Dictionary and str(contents[7]["item_id"]) == "ironsword"
		and contents[1] == null, [reads, chest.get("used"), chest.cells_text()])

	var kept_post: Callable = Combat.kill_post
	var kept_token: String = Api.token
	var kept_known: bool = Api.reachability_known
	var kept_online: bool = Api.server_online
	Api.token = "test-not-a-real-token"
	Api.reachability_known = true
	Api.server_online = true
	var posts: Array = []
	Combat.kill_post = func(path: String, body: Dictionary, _timeout: float) -> Dictionary:
		posts.append([path, body.duplicate()])
		await get_tree().process_frame
		return {"ok": true, "status": 200, "data": {"used": 3, "added": [{"item_id": "petmage", "quantity": 1}],
			"cut": [], "mythic": "", "pet_won": true, "chest_id": "chest:endless:0"}}
	var elite: Node = (load("res://scene/enemy/lightsprite.tscn") as PackedScene).instantiate()
	elite.set_meta(&"run_extra", true)
	add_child(elite)
	await get_tree().process_frame
	# AS IF THE SERVER HAD ANSWERED, right before the kill: a request the suite
	# makes elsewhere, to no server, can mark it known offline meanwhile.
	Api.reachability_known = true
	Api.server_online = true
	elite.call("_die")
	for i in 6:
		await get_tree().process_frame
	check("a run's elite reports to /api/minigames/kill with its own id - never /api/combat/kill",
		posts.size() == 1 and str(posts[0][0]) == "/api/minigames/kill"
		and posts[0][1].get("enemy_id") == "lightsprite" and posts[0][1].get("game") == "endless", posts)
	check("  the chest's count follows the answer, and a pet is said",
		int(chest.get("used")) == 3 and (player.get("notices") as Array).has("A pet - it is in your chest."),
		[chest.get("used"), player.get("notices")])
	posts.clear()
	var plain: Node = (load("res://scene/enemy/lightsprite.tscn") as PackedScene).instantiate()
	add_child(plain)
	await get_tree().process_frame
	check("  an ordinary monster never reports to the chest", plain.call("get_enemy_id") == "lightsprite")
	plain.queue_free()
	Combat.kill_post = kept_post
	Api.token = kept_token
	Api.reachability_known = kept_known
	Api.server_online = kept_online

	# ---- the loot window on the chest ----
	var hud_script := GDScript.new()
	hud_script.source_code = "extends Node\nvar lootbag_panel: Node = null\n" \
		+ "func open_lootbag(bag: Node, who: Node) -> void:\n" \
		+ "\tif lootbag_panel == null:\n" \
		+ "\t\tlootbag_panel = (load(\"res://scene/ui/lootbag/lootbaginventory.tscn\") as PackedScene).instantiate()\n" \
		+ "\t\tadd_child(lootbag_panel)\n" \
		+ "\tlootbag_panel.open_for_bag(bag, who)\n"
	hud_script.reload()
	var stand_hud: Node = Node.new()
	stand_hud.set_script(hud_script)
	stand_hud.add_to_group("hud")
	add_child(stand_hud)
	chest.set("player_nearby", player)
	chest.call("press")
	for i in 3:
		await get_tree().process_frame
	var panel: Node = stand_hud.get("lootbag_panel")
	var grid: Node = panel.get_node_or_null("%lootcontainer") if panel != null else null
	var header: Label = panel.get_node_or_null("mainpanel/margincontainer/vboxcontainer/headerpanel/hboxcontainer/headerlabel") \
		if panel != null else null
	var shown: int = 0
	if grid != null:
		for cell in grid.get_children():
			shown += 1 if (cell as Control).visible else 0
	check("interact opens the loot window on the chest: 'Your chest', six wide, 36 cells, the rows its items reach",
		panel != null and (panel as Control).visible and header != null and header.text == "Your chest"
		and int(grid.get("capacity")) == 36 and int(grid.get("columns")) == 6 and shown == 12
		and grid.call("get_stack_at", 7) != null and bool(panel.call("showing", chest)) and bool(chest.get("is_open")),
		[header.text if header != null else "", grid.get("capacity") if grid != null else -1, shown])
	var takes: Array = []
	panel.set("take_request", func(bag_id: String, cell: int) -> Dictionary:
		takes.append([bag_id, cell])
		return {"ok": false, "status": 503, "error": "Service Unavailable", "data": {}})
	chest.call("press")
	for i in 3:
		await get_tree().process_frame
	check("  interact again is Take all, taken from the chest by its id", takes.size() >= 1
		and takes[0] == ["chest:endless:0", 0], takes)
	panel.call("close_panel")
	check("  closing the window shuts the lid", not bool(chest.get("is_open")))
	var bag_script := GDScript.new()
	bag_script.source_code = "extends Node2D\nfunc get_bag_id() -> String:\n\treturn \"abc\"\n" \
		+ "func get_contents() -> Array:\n\treturn [{\"item_id\": \"coppercoin\", \"quantity\": 3}]\n"
	bag_script.reload()
	var bag: Node2D = Node2D.new()
	bag.set_script(bag_script)
	add_child(bag)
	panel.call("open_for_bag", bag, player)
	check("  a loot bag after it is a bag again: 'Loot Bag', nine cells, three wide",
		header.text == "Loot Bag" and int(grid.get("capacity")) == 9 and int(grid.get("columns")) == 3,
		[header.text, grid.get("capacity")])
	panel.call("close_panel")
	answer[0] = {"ok": true, "status": 200, "data": {"bag_id": "chest:endless:0", "cells": 36, "columns": 6, "contents": []}}
	(player.get("notices") as Array).clear()
	chest.call("press")
	for i in 3:
		await get_tree().process_frame
	check("  an empty chest says so, opens nothing, and shuts its lid",
		not (panel as Control).visible and not bool(chest.get("is_open")) and chest.cells_text() == ""
		and (player.get("notices") as Array).size() == 1 and str(player.get("notices")[0]).begins_with("Your chest is empty"),
		player.get("notices"))

	# ---- Leave with loot in it asks twice ----
	var card_host: Control = Control.new()
	add_child(card_host)
	var card: Node = Card.attach(card_host)
	var went: Array = []
	var held: Array = [3]
	card.list_request = func(_path: String, _timeout: float) -> Dictionary:
		return {"ok": true, "status": 200, "data": {"games": [], "skips_wait": false}}
	card.travel = func(area_id: String, spawn_id: String) -> void:
		went.append([area_id, spawn_id])
	card.area_now = func() -> String:
		return "endless"
	card.chest_count = func() -> int:
		return held[0]
	card.call("open")
	await get_tree().process_frame
	var status: Label = card.get("status")
	var go: Button = card.get("go_button")
	var said: String = status.text
	card.call("_on_go")
	var armed: String = go.text
	var stayed: bool = went.is_empty()
	card.call("_on_go")
	check("Leave with loot in the chest says what is lost, asks again, and goes on the second press",
		said.begins_with("Your chest holds 3") and armed == "Leave anyway" and stayed and went == [["elusion", ""]],
		[said, armed, went])
	went.clear()
	held[0] = 0
	card.call("open")
	await get_tree().process_frame
	card.call("_on_go")
	check("  with the chest empty, Leave goes at once", went == [["elusion", ""]] and go.text == "Leave", went)

	# ---- the arena makes its chest ----
	# The map read, not played (its field and guide want a world); the run
	# itself made under a stand-in with the arena's props.
	var area: Node = (load("res://scene/endless.tscn") as PackedScene).instantiate()
	var scene_run: Node = area.get_node_or_null("endlessrun")
	var corridor: Rect2 = scene_run.get("corridor_rect") if scene_run != null else Rect2()
	var spot: Vector2 = scene_run.get("chest_spot") if scene_run != null else Vector2.INF
	var ladder: Node2D = area.get_node_or_null("ysortworld/interactables/ladderup") as Node2D
	var clear: bool = true
	for wall in _endless_wall_rects(area):
		clear = clear and not (wall as Rect2).intersects(Rect2(spot - Vector2(12, 6), Vector2(24, 18)))
	var place: Node2D = Node2D.new()
	var ysort: Node2D = Node2D.new()
	ysort.name = "ysortworld"
	var props: Node2D = Node2D.new()
	props.name = "interactables"
	ysort.add_child(props)
	place.add_child(ysort)
	var run_node: Node = Run.new()
	place.add_child(run_node)
	add_child(place)
	for i in 3:
		await get_tree().process_frame
	var made_chest: Node2D = props.get_node_or_null("endlesschest") as Node2D
	check("the run puts its chest in the corridor, clear of its walls, beside the ladder up",
		made_chest != null and made_chest.position == spot and corridor.has_point(spot) and clear
		and made_chest.is_in_group(&"endless_chest") and ladder != null and spot.distance_to(ladder.position) < 80.0,
		[spot, corridor, clear, ladder.position if ladder != null else null])
	area.free()

	for node in [place, card_host, bag, stand_hud, chest, player]:
		if is_instance_valid(node):
			node.queue_free()
	_drop_stand_ins(stand_ins)
	await get_tree().process_frame
	print("  the chest: the schedule, a run's kill, the window, Leave and the corridor")
