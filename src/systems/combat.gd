# combat.gd — reports kills to the server and applies whatever comes back.
#
# Registered as an autoload, and that is the whole reason this file exists
# rather than the code living in BaseEnemy._die().
#
# NEVER AWAIT ON THE CORPSE
# -------------------------
# _die() calls queue_free() on the next line. An await inside _die() would
# suspend on a node that is about to stop existing, and Godot silently drops a
# resumed coroutine whose object has been freed — so whether the player got
# their loot would come down to whether the enemy happened to survive until the
# response landed.
#
# That is not hypothetical. BaseEnemy._spawn_loot_bag() carries a long comment
# about the same trap: a deferred call onto the dying enemy worked for every
# enemy except the small poison slime, which awaits its death animation, and
# smalls never dropped a single bag. The fix then was to defer onto the
# container instead. The fix now is the same shape — an autoload is always in
# the tree, so it can wait as long as the network takes.
#
#
# WHAT GODOT 4.6.1 ACTUALLY DOES, MEASURED
# ----------------------------------------
# This is the canonical statement for the whole project, because five files
# elsewhere used to describe it the other way round and the other way round
# leads to the wrong guard. Measured directly, node with a suspended
# `await get_tree().create_timer(...).timeout`:
#
#   node queue_free()d, or its scene replaced by change_scene_*
#       -> the coroutine NEVER RESUMES. Nothing after the await runs. No error,
#          no warning, no output. Silent.
#   remove_child(), node NOT freed
#       -> the coroutine RESUMES, is_instance_valid(self) is TRUE and
#          is_inside_tree() is FALSE.
#   reparented, still in the tree
#       -> resumes, valid and inside the tree. Nothing to guard against.
#
# Two consequences, and the second is the one that bites:
#
# 1. There is no error message to look for. "It worked on my machine" and "the
#    coroutine was dropped" are indistinguishable in the log, which is exactly
#    why the small-slime loot bug survived for months.
#
# 2. In the standard guard
#
#        if not is_instance_valid(self) or not is_inside_tree():
#            return
#
#    the FIRST half can never fire — if self were freed the line would not be
#    running — and the SECOND half is the whole guard. Anyone who believes the
#    engine errors on a freed resume concludes that validity is the point and
#    drops the is_inside_tree() half, which is the half that works. Keep both:
#    the validity check costs nothing and states the intent, but do not mistake
#    it for the load-bearing one.
#
# WHAT MOVED HERE, AND WHY IT IS LESS CODE THAN IT REPLACED
# ---------------------------------------------------------
# BaseEnemy used to own _roll_pet(), _pick_pet_id(), _build_bag_contents() and
# _pick_weighted_item_id() — about 120 lines deciding, on the player's machine,
# what a kill was worth. All four are gone. The server rolls now, with entropy
# the client never sees, and this file only renders the answer.
extends Node


const LOOTBAG_SCENE := preload("res://scene/interactables/lootbag.tscn")

# Shorter than Api.TIMEOUT (10s), longer than Api.PROBE_TIMEOUT (3s).
#
# A kill report is a request the player made — they swung, something died, and
# they are waiting to see what they got — so it deserves more patience than a
# background probe. But ten seconds of "did I get anything?" per kill is not
# patience, it is a broken-feeling game. With the server down, every kill spent
# the full ten seconds before saying so, and each one held an HTTPRequest node
# open for the duration.
const KILL_TIMEOUT := 4.0

# A KILL WAITS FOR THE SERVER'S RECEIPT (0.57.0, SECURITY_NOTES E-3 step 2).
#
# THE SERVER COUNTS EVERY FIGHT ITSELF since 0.10.0 - its books (presence.py,
# combatbook.py) hold every monster's health from the leader's world and every
# hit any game sends - and with the owner's receipts switch on it PAYS A KILL
# ONLY WHEN ITS OWN COUNT AGREES the monster died. Until then a kill was paid
# on this game's word, which is the whole of E-3.
#
# THE COUNT LANDS A MOMENT AFTER THE DEATH. The books hold a death a second
# for late hits and write it down a quarter of a second after that - about
# 1.3 s - and this game reports the kill the instant the monster falls. So the
# first answer is often a 202: "not yet", NOT "no". The same body is posted
# again after the server's retry_after_ms (held to RECEIPT_RETRY_LEAST_MS ..
# RECEIPT_RETRY_MOST_MS, so a bad number can neither hammer the server nor stall
# the bag), until a real answer comes - paid, or refused - or RECEIPT_WAIT_SECONDS
# have gone, when the player is told the server did not see that fight.
#
# NOTHING CHANGES WITH THE SWITCH OFF: the server never answers 202 then, and
# one post is one answer, as it always was.
const RECEIPT_WAIT_SECONDS := 8.0
# The first build that waits for a receipt (Api.BUILD 7): what the minimum has
# to be, at least, while the switch is on.
const RECEIPT_BUILD := 7
const RECEIPT_RETRY_LEAST_MS := 100
const RECEIPT_RETRY_MOST_MS := 2000

# SEAMS FOR THE SUITE, like Presence.request_ticket: where a kill is posted, and
# how long a receipt is waited for. In the game: Api.post, and the constant.
var kill_post: Callable = Callable(Api, "post")
var receipt_wait_seconds: float = RECEIPT_WAIT_SECONDS

# THE FINDER'S MOMENT, when the kill answer names a mythic. A harder shake than
# any weapon's, and long enough to feel through the banner.
const MYTHIC_SHAKE_STRENGTH := 5.0
const MYTHIC_SHAKE_SECONDS := 0.6


# =============================================================================
# PUBLIC API
# =============================================================================

func report_kill(enemy_id: String, at_position: Vector2, killer: Node) -> void:
	# Called from BaseEnemy._die(). Deliberately returns nothing: the caller is
	# about to free itself and has no use for a result it cannot wait for.
	#
	# An empty enemy_id means this is not a payable enemy — the large poison
	# slime, which splits rather than dying and whose worth walks away as four
	# smalls. BaseEnemy.get_enemy_id() returns "" for it.
	if enemy_id == "":
		return

	# Collapsed here because this runs before any await, but the enemy can
	# already hold a freed player reference by the time it dies — and a freed
	# object cannot be passed to a typed Node parameter at all.
	var immediate: Node = _reward_target(killer)

	if not Api.is_logged_in():
		_notify(immediate, "Not connected — no reward.")
		return

	# ALREADY KNOWN TO BE DOWN — refuse now rather than in four seconds.
	#
	# Api tracks reachability from every request the game makes, so once one has
	# failed there is nothing to learn from making nine more and waiting out
	# each timeout. is_known_offline() is false until something has actually
	# asked, so this cannot refuse kills on a fresh boot that has not probed.
	#
	# It self-heals: any successful request flips the flag back, and the login
	# screen's connection banner is driven by the same signal.
	if Api.is_known_offline():
		_notify(immediate, "Server offline — no reward.")
		if OS.is_debug_build():
			print("[KILL] %s skipped — server known offline" % enemy_id)
		return

	var slot: int = CharacterData.active_character_index
	var login: int = CharacterData.login_number
	# WHERE THE KILL WAS (0.56.0): see the bag below.
	var killed_in: Node = get_tree().current_scene if is_inside_tree() else null

	var body: Dictionary = {"slot": slot, "enemy_id": enemy_id}
	var res: Dictionary = await kill_post.call("/api/combat/kill", body, KILL_TIMEOUT)

	# NOT YET IS NOT NO - see RECEIPT_WAIT_SECONDS. The same body again, after
	# the pause the server asked for, until a real answer or the wait runs out.
	var waited_ms: int = 0
	while _receipt_pending(res) and waited_ms < int(receipt_wait_seconds * 1000.0):
		var pause_ms: int = receipt_pause_ms(res)
		await get_tree().create_timer(pause_ms / 1000.0).timeout
		waited_ms += pause_ms
		res = await kill_post.call("/api/combat/kill", body.duplicate(), KILL_TIMEOUT)

	# THE PLAYER MAY HAVE BEEN FREED WHILE WE WAITED, and a freed object cannot
	# be passed to a typed Node parameter — not even to a function whose first
	# line checks is_instance_valid(). GDScript validates argument types AT THE
	# CALL BOUNDARY, before the body runs, so the guard never gets a turn:
	#
	#   Invalid type in function '_notify' in base 'Node (combat.gd)'.
	#   The Object-derived class of argument 1 (previously freed) is not a
	#   subclass of the expected argument class.
	#
	# null IS legal for a typed Node parameter. A freed object is not. So the
	# reference is collapsed to null HERE, once, and every call below is safe.
	#
	# Same fix and same reasoning as pet.gd's _consume_pending_target(). It bites
	# here because a failed request waits out the full timeout, and ten seconds
	# is long enough to die, teleport, or return to character select.
	#
	# BEFORE _reward_target(), NOT INSIDE IT: from 19 September to 0.194.5 the raw
	# killer was handed over here, and a kill answered after a portal lost its
	# XP on the bar and its loot bag (_test_a_kill_answered_after_a_portal).
	#
	# AND THE SAME CHARACTER (0.194.7) OF THE SAME ACCOUNT (0.194.8):
	# _reward_target() falls back to whoever is in the world now, and somebody who
	# picked another character, or logged in, would have been shown this reward.
	if not CharacterData.still_playing(slot, login):
		return
	var target: Node = _reward_target(killer if is_instance_valid(killer) else null)

	if _receipt_pending(res):
		# THE SERVER NEVER SAW THE FIGHT, or not in time: nothing was paid, and
		# the player is told which it most likely was.
		_notify(target, receipt_gave_up_text(Presence.phase()))
		if OS.is_debug_build():
			print("[KILL] %s unpaid - no receipt from the server's count in %.1f s"
				% [enemy_id, receipt_wait_seconds])
		return

	if not res.get("ok", false):
		# NO FALLBACK ROLL. Rolling locally when the server cannot be reached
		# would hand the entire exploit back: a client that can produce its own
		# loot only has to make the request fail. A kill the server did not
		# record is a kill that did not pay, and the player is told so.
		_notify(target, _refusal_text(res))
		if OS.is_debug_build():
			print("[KILL] %s refused — %s" % [enemy_id, res.get("error", "")])
		return

	var data: Dictionary = res.get("data", {}) if res.get("data", {}) is Dictionary else {}

	_apply_xp(target, data)
	_apply_gold(target, data)
	# AT YOUR FEET IN ANOTHER AREA (0.56.0). A portal taken before the answer
	# came put the field's bag in town at the field's coordinates - inside a
	# wall, or off the map. The server holds the bag and nothing finds it again
	# later, so it is dropped where the player now stands rather than lost.
	var drop_at: Vector2 = at_position
	if is_inside_tree() and get_tree().current_scene != killed_in:
		var here: Node2D = get_tree().get_first_node_in_group("player") as Node2D
		if here == null:
			return
		drop_at = here.global_position
	_spawn_loot_bag(data, target, drop_at)

	if OS.is_debug_build():
		print("[KILL] %s — %d xp, %d item(s)%s" % [
			enemy_id,
			_int(data.get("xp_gained", 0)),
			_array(data.get("contents", [])).size(),
			"  PET!" if data.get("pet_won", false) else "",
		])


# THE ENDLESS'S CHEST (0.93.4). An Endless run's elite or boss (endlessrun.gd's
# RUN_MARK) reports here from BaseEnemy._die(), not to /api/combat/kill: the
# server rolls the monster's own loot - gold, gear, materials, its pet and
# mythic odds, and no XP (the owner: "Loot only") - into this character's chest
# in the corridor (endlesschest.gd), held to what the run could have sent since
# the Go. Nothing drops on the floor; the chest's count goes up, a mythic is
# celebrated as one found in the Field is, and a pet is said.
#
# THE FORGE'S TOO (0.120.0): its fire sprites report here with `game` "forge"
# (forgerun.gd), into the chest by the island's arrival.
#
# THE ENDLESS'S RECEIPTS (0.159.0): the server books the Endless now, and with
# its ELUSION_ENDLESS_RECEIPTS on a chest kill is paid only against its own
# count of the fight - so a 202 here is "not yet", asked again exactly as an
# ordinary kill's is (RECEIPT_WAIT_SECONDS). Given up on, it is said at most
# once in CHEST_UNSEEN_SAY_MSEC: a run's elites fall by the dozen.
#
# AND THE FORGE'S (0.160.0): its sprites are numbered for the books now
# (forgerun.gd MARK), and ELUSION_FORGE_RECEIPTS holds its chest the same way.
const DAY_FULL_WORDS := "Today's minigame gold is full - no more coins into your chest today."
const DAY_FULL_SAY_MSEC := 10 * 60 * 1000
var _day_full_said_at: int = -DAY_FULL_SAY_MSEC
# The first build whose chest kill waits for a receipt (Api.BUILD 8), and the
# first whose Forge sprites the server books (Api.BUILD 9).
const ENDLESS_RECEIPT_BUILD := 8
const FORGE_RECEIPT_BUILD := 9
const CHEST_UNSEEN_SAY_MSEC := 60 * 1000
var _chest_unseen_said_at: int = -CHEST_UNSEEN_SAY_MSEC


func report_endless_kill(enemy_id: String, killer: Node, game: String = "endless") -> void:
	if enemy_id == "" or not Api.is_logged_in() or Api.is_known_offline():
		return
	var login: int = CharacterData.login_number
	var body: Dictionary = {"game": game, "slot": CharacterData.active_character_index, "enemy_id": enemy_id}
	var res: Dictionary = await kill_post.call("/api/minigames/kill", body, KILL_TIMEOUT)
	# NOT YET IS NOT NO, as report_kill() asks it.
	var waited_ms: int = 0
	while _receipt_pending(res) and waited_ms < int(receipt_wait_seconds * 1000.0):
		var pause_ms: int = receipt_pause_ms(res)
		await get_tree().create_timer(pause_ms / 1000.0).timeout
		waited_ms += pause_ms
		res = await kill_post.call("/api/minigames/kill", body.duplicate(), KILL_TIMEOUT)
	# The player may be gone by now, as in report_kill().
	if not CharacterData.still_playing(int(body["slot"]), login):
		return
	var target: Node = _reward_target(killer if is_instance_valid(killer) else null)
	if _receipt_pending(res):
		if Time.get_ticks_msec() - _chest_unseen_said_at >= CHEST_UNSEEN_SAY_MSEC:
			_chest_unseen_said_at = Time.get_ticks_msec()
			_notify(target, receipt_gave_up_text(Presence.phase()))
		if OS.is_debug_build():
			print("[KILL] %s %s unpaid - no receipt from the server's count in %.1f s"
				% [game, enemy_id, receipt_wait_seconds])
		return
	if not res.get("ok", false):
		if OS.is_debug_build():
			print("[KILL] %s %s unpaid (%d) - %s" % [game, enemy_id, int(res.get("status", 0)), res.get("error", "")])
		return
	var data: Dictionary = res.get("data", {}) if res.get("data", {}) is Dictionary else {}
	if is_inside_tree():
		get_tree().call_group(&"endless_chest", "note_win", data)
	var mythic: String = str(data.get("mythic", ""))
	if mythic != "":
		celebrate_mythic(mythic, target)
	elif bool(data.get("pet_won", false)):
		_notify(target, "A pet - it is in your chest.")
	if not (data.get("cut", []) as Array).is_empty():
		_notify(target, "Your chest is full - the least of it made room.")
	# A DAY'S MINIGAME GOLD (0.157.0): past the account's allowance a chest
	# rolls its gear and no coins. Said once in DAY_FULL_SAY_MSEC, not a kill.
	if _int(data.get("held_back", 0)) > 0 and Time.get_ticks_msec() - _day_full_said_at >= DAY_FULL_SAY_MSEC:
		_day_full_said_at = Time.get_ticks_msec()
		_notify(target, DAY_FULL_WORDS)
	if OS.is_debug_build():
		print("[KILL] %s %s - %d item(s) into the chest, %d cells held" % [
			game, enemy_id, _array(data.get("added", [])).size(), _int(data.get("used", 0))])


# =============================================================================
# REWARDS
# =============================================================================

# GOLD PER KILL (0.191.0; Lord, a player: "It feels like a chore to pick it up
# everytime", and the owner's yes). The server puts a kill's gold straight into
# the purse and answers "gold" and "purse"; the bag holds only items now.
#
# THE TOTAL, NOT THE DELTA, as a bag's coins are taken (lootbaginventory.gd
# _apply_grant()): the purse is set to the server's figure, so an answer lost
# on the way is put right by the next one. An older server answers no "purse"
# and no "gold", and its coins come in the bag as before.
#
# SAID ONCE FOR A HANDFUL. An area attack kills a dozen at once; their gold is
# gathered for KILL_GOLD_GATHER_SEC and said as one "+N gold" with one coin
# sound, rather than twelve labels on top of each other.
const KILL_GOLD_GATHER_SEC := 0.3
var _gold_to_say: int = 0
var _gold_say_waiting: bool = false


func _apply_gold(killer: Node, data: Dictionary) -> void:
	var gold: int = _int(data.get("gold", 0))
	if gold <= 0 or not is_instance_valid(killer):
		return
	if data.get("purse") != null and killer.has_method("set_gold"):
		killer.set_gold(_int(data["purse"]))
	elif killer.has_method("add_gold"):
		killer.add_gold(gold)
	_gold_to_say += gold
	if _gold_say_waiting or not is_inside_tree():
		return
	_gold_say_waiting = true
	get_tree().create_timer(KILL_GOLD_GATHER_SEC).timeout.connect(_say_gold)


func _say_gold() -> void:
	_gold_say_waiting = false
	var said: int = _gold_to_say
	_gold_to_say = 0
	if said <= 0 or not is_inside_tree():
		return
	Audio.play("coin")
	# The player standing here now - a portal taken since the kill freed the
	# one that killed.
	_notify(get_tree().get_first_node_in_group("player"), "+" + GameConstants.gold_text(said))


# killer must already be valid-or-null — see report_kill(). A freed object
# cannot reach this function's body at all.
func _apply_xp(killer: Node, data: Dictionary) -> void:
	# THE CLIENT RE-RUNS THE LEVEL-UP LOCALLY, AND THAT IS NOT A CONTRADICTION.
	#
	# The server has already granted the XP and committed the new level; its
	# row is the record. But the player needs the bar to move and the level-up
	# effect to fire NOW, not after the next login — so gain_xp() runs here too,
	# with the amount the server decided.
	#
	# Both sides compute from the same curve (GameConstants.xp_needed_for_level,
	# exported into gamedata.json and read by the server) on the same inputs, so
	# they land on the same number. If they ever disagree, the server's value is
	# what loads next time and the client quietly corrects itself.
	#
	# What the client no longer decides is HOW MUCH. That is the part that
	# mattered.
	if not is_instance_valid(killer):
		return

	var xp: int = _int(data.get("xp_gained", 0))
	if xp > 0 and killer.has_method("gain_xp"):
		killer.gain_xp(xp)

	# ATTACK IS COPIED, NOT RE-RUN. Unlike the level above there is no reason to
	# recompute it: the answer carries where the skill now stands, and setting
	# the bar to that is the only way the screen and the record cannot drift.
	# gain_attack_xp() is the fallback for an answer without those fields.
	if data.has("attack_level") and data.has("attack_xp") and killer.has_method("apply_server_attack"):
		killer.apply_server_attack(_int(data.get("attack_level", 1), 1),
			_int(data.get("attack_xp", 0)), _int(data.get("attack_xp_to_next", 0)))
	else:
		var attack_xp: int = _int(data.get("attack_xp_gained", 0))
		if attack_xp > 0 and killer.has_method("gain_attack_xp"):
			killer.gain_attack_xp(attack_xp)


func _spawn_loot_bag(data: Dictionary, killer: Node, at_position: Vector2) -> void:
	var contents: Array = _array(data.get("contents", []))
	if contents.is_empty():
		return

	# NO BAG ID, NO BAG. The node is a picture of rows the server owns, and
	# without the id there is nothing for the panel to ask against — so the bag
	# would sit on the ground refusing every take. Spawning nothing and saying
	# why in the log is the honest version of that.
	#
	# This should be unreachable: /api/combat/kill returns an id whenever it
	# returns contents. It is here because the alternative failure mode is a
	# player standing over loot they cannot pick up, with no explanation.
	var bag_id: String = str(data.get("bag_id", ""))
	if bag_id == "":
		push_warning("Combat: kill returned contents with no bag_id — nothing spawned")
		return

	# POSITION-ALIGNED, NOT PACKED. The server stamps a position on every entry
	# and that position is the only thing /api/loot/take accepts. Appending in
	# arrival order happens to agree with it today and would stop agreeing the
	# first time an entry was skipped — and it would stop agreeing as "the
	# player took a different item than the one they clicked", silently.
	#
	# Quantities arrive as JSON numbers, which Godot parses as floats — 5 comes
	# back as 5.0, and an item stack of 5.0 is not an item stack of 5. Coerced
	# here rather than trusting whatever the bag does with it.
	var cleaned: Array = []
	for entry in contents:
		if not (entry is Dictionary):
			continue
		var cell: int = _int(entry.get("position", -1), -1)
		if cell < 0:
			push_warning("Combat: a loot entry arrived with no position — skipped")
			continue
		if cell >= cleaned.size():
			cleaned.resize(cell + 1)
		cleaned[cell] = {
			"item_id":  str(entry.get("item_id", "")),
			"quantity": maxi(_int(entry.get("quantity", 1), 1), 1),
		}

	if cleaned.is_empty():
		return

	var bag: Node = LOOTBAG_SCENE.instantiate()
	bag.global_position = at_position

	var container: Node = _resolve_loot_container()
	if container == null:
		push_warning("Combat: no container for the loot bag — not spawned")
		bag.queue_free()
		return

	container.add_child(bag)

	# Positional: a bag landing across the field should not be as loud as one
	# at your feet. Fires whether or not the player ever walks over to it —
	# it is the sound of something hitting the ground, not of you collecting it.
	Audio.play_at("bag_drop", at_position)

	# AFTER the position is set, so there is nothing to blend from. Without it
	# the bag is drawn once at the world origin and streaks to the corpse — the
	# same physics-interpolation artifact as every projectile in the game.
	bag.reset_physics_interpolation()

	# BEFORE set_contents, deliberately. The id is what makes the contents mean
	# anything — a bag holding items with no id to ask against is the one state
	# the panel cannot do anything useful with.
	if bag.has_method("set_bag_id"):
		bag.set_bag_id(bag_id)
	if bag.has_method("set_contents"):
		bag.set_contents(cleaned)
	if bag.has_method("set_owner_player"):
		bag.set_owner_player(killer)
	if bag.has_method("set_has_pet"):
		bag.set_has_pet(bool(data.get("pet_won", false)))

	# A MYTHIC. The server names it on the answer, and it is in this bag, in
	# the first cell after any pet. The bag lights up for it and stays on the
	# ground for five minutes, and the finder gets the moment. Everyone else
	# hears about it from the broadcast poll; see characterhud.gd.
	var mythic: String = str(data.get("mythic", ""))
	if mythic != "":
		if bag.has_method("set_mythic"):
			bag.set_mythic(true)
		celebrate_mythic(mythic, killer)


func celebrate_mythic(item_id: String, killer: Node) -> void:
	"""The finder's moment: a sound, a hard camera shake, a red flash and the
	MYTHIC DROP banner naming the piece. killer must be valid-or-null, as
	everywhere in this file."""
	var data: ItemData = ItemRegistry.get_item(item_id)
	var item_name: String = data.display_name if data != null else item_id
	Audio.play("mythic_drop")
	if is_instance_valid(killer) and killer.has_method("shake_camera"):
		killer.shake_camera(MYTHIC_SHAKE_STRENGTH, MYTHIC_SHAKE_SECONDS)
	var hud: Node = get_tree().get_first_node_in_group("hud")
	if hud != null and hud.has_method("show_mythic_banner"):
		hud.show_mythic_banner("MYTHIC DROP!", item_name, true)
	if OS.is_debug_build():
		print("[KILL] MYTHIC — %s" % item_id)


func _resolve_loot_container() -> Node:
	# Y-sorted world first, so bags sort with characters.
	#
	# Safe to resolve at call time here, unlike in BaseEnemy where it had to
	# happen before the enemy left the tree — an autoload is always in the tree,
	# so get_tree() is always valid.
	var container: Node = get_tree().get_first_node_in_group("lootbags")
	if container == null:
		container = get_tree().get_first_node_in_group("projectiles")
	if container == null:
		container = get_tree().current_scene
	return container


# =============================================================================
# HELPERS
# =============================================================================

static func _receipt_pending(res: Dictionary) -> bool:
	"""A 202 that says the server's count has not caught up with this kill."""
	if not res.get("ok", false) or int(res.get("status", 200)) != 202:
		return false
	var data: Variant = res.get("data", {})
	return data is Dictionary and bool((data as Dictionary).get("pending", false))


static func receipt_pause_ms(res: Dictionary) -> int:
	"""How long to wait before asking again: what the server said, held to
	RECEIPT_RETRY_LEAST_MS .. RECEIPT_RETRY_MOST_MS."""
	var data: Variant = res.get("data", {})
	var asked: Variant = (data as Dictionary).get("retry_after_ms", 400) if data is Dictionary else 400
	var ms: int = int(asked) if typeof(asked) == TYPE_INT or typeof(asked) == TYPE_FLOAT else 400
	return clampi(ms, RECEIPT_RETRY_LEAST_MS, RECEIPT_RETRY_MOST_MS)


static func receipt_gave_up_text(presence_phase: String) -> String:
	"""What the player is told when no receipt came: the live link is what the
	server counts fights through, so with it down that is the likely reason."""
	if presence_phase != "open":
		return "No live link to the server — kills are not paid without it."
	return "The server did not see that fight — no reward."


func _refusal_text(res: Dictionary) -> String:
	# A 429 is the kill rate limit, which an honest player can hit on a lag
	# spike. Saying "too fast" to someone who was not going fast is worse than
	# saying nothing useful, so it gets its own wording.
	var status: int = _int(res.get("status", 0))
	if status == 429:
		# The server's kill bucket. A player should essentially never see this —
		# it holds fifty and refills five a second, which is well past any rate
		# a real fight produces. If it starts appearing during normal play the
		# bucket is mis-sized, not the player.
		return "Kill not registered — try again."

	# A REPLY IS NOT A CONNECTION FAILURE, and calling it one cost real time.
	#
	# Every non-429 refusal used to read "No connection — no reward.", including
	# the case where the server answered perfectly and said exactly what was
	# wrong. Thirty-six enemies existed as .tres files that gamedata.json had
	# never been regenerated for, so every kill came back
	#
	#     400  Unknown enemy_id 'darkslime'. Is gamedata.json current?
	#
	# which names its own fix — and this function threw it away and pointed at
	# the network instead. A status at all means we were heard.
	if status > 0:
		if OS.is_debug_build():
			# The server's own words, in a dev build. This is the one place that
			# sentence can reach whoever can act on it.
			var err: String = String(res.get("error", "")).strip_edges()
			if err != "":
				return "Kill refused (%d) — %s" % [status, err]
		return "Kill not registered — no reward."

	# Status 0 means the request never completed: no reply, nothing to report.
	return "No connection — no reward."


# WHO THIS KILL PAYS, when the corpse no longer knows.
#
# THE PROBLEM THIS SOLVES. Everything a kill is worth on the client hangs off
# one reference: BaseEnemy.player, handed to report_kill() by _die(). That
# field is the enemy's TARGET, resolved from the "player" group — it is not a
# record of who dealt the killing blow, and nothing sets it when a pet does the
# fighting. It is null on an enemy whose _ready() ran before the player joined
# the group, and it is null again for any frame where _resolve_player() found
# an empty group (a scene change, a death, a return to character select).
#
# WHY THAT WAS INVISIBLE AND EXPENSIVE. Every consumer of the reference fails
# SILENTLY and SEPARATELY: _apply_xp() returns early so the bar never moves,
# _notify() drops the message so nothing explains why, and _spawn_loot_bag()
# hands the bag a null owner. Meanwhile /api/combat/kill has ALREADY been
# posted and the server has ALREADY granted the XP — so the reward exists in
# the database and shows up after a relog, which reads as "pet kills pay
# nothing" rather than as a missing reference.
#
# THE RULE. There is exactly one player on this client, and a kill anywhere in
# their world is theirs however it landed — by their hand, by their pet, by a
# hazard the pet left on the floor. So when the passed reference is gone, the
# group is asked directly rather than the reward being dropped.
#
# This does NOT decide how much; the server already did. It only decides which
# node on this machine is shown the result.
func _reward_target(killer: Node) -> Node:
	# THIS GAME'S PLAYER, OR NOBODY. Since shared monsters a monster can be
	# chasing another player's picture (a RemotePlayer), and handing that the
	# XP bar to fill would be a call into a node that has no such thing.
	if is_instance_valid(killer) and killer.is_in_group("player"):
		return killer

	for candidate in get_tree().get_nodes_in_group("player"):
		if is_instance_valid(candidate):
			return candidate

	return null


func _notify(killer: Node, message: String) -> void:
	# The is_instance_valid() check here is NOT what protects this function —
	# by the time it runs, a freed argument has already failed the type check at
	# the call boundary. Callers must collapse a freed reference to null before
	# calling. This only handles the null they pass.
	if is_instance_valid(killer) and killer.has_method("show_notice"):
		killer.show_notice(message)


func _int(value: Variant, fallback: int = 0) -> int:
	# JSON has no integer type, so every number Godot parses is a float. See
	# serverstorage.gd's header for the day this cost.
	match typeof(value):
		TYPE_INT:
			return value
		TYPE_FLOAT:
			return int(value)
		_:
			return fallback


func _array(value: Variant) -> Array:
	return value if value is Array else []
