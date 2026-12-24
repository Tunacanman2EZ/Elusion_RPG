# Guide: server

Covers server traps, shared monsters, kill receipts, other players, what the server owns.
Search this file for a heading; do not read it whole.

<!-- The sections below are moved word for word from CLAUDE.md (0.194.5). -->

### Other players are drawn from the presence socket

The owner, 5 Oct: "i want to make other players see each other" - their body
walking and idling the right way round, the name over the head, their attacks
and their pet following. The `Presence` autoload (`src/systems/presence.gd`)
keeps a WebSocket to the API's `presence.py` while a character is in the world
and the game is logged in, and draws everybody in the same area as a
`remoteplayer.gd` node in the local player's own parent (the y-sort world).

- **A ticket, never the login.** It asks `POST /api/presence/ticket` and hands
  the socket the ticket; the API's answer says where the socket is
  (`socket_url`), so the browser build reaches it on its own address. Renewed
  every minute, which is how a level-up or a new guild reaches other screens.
- **The game says where, never who.** `state_for()` sends the area, the
  position (global, to a tenth of a pixel, so standing still sends nothing),
  the body's animation, the lit aura and the pet out - at most ten times a
  second and only on a change. Name, rank, colour, guild, class and the pets
  allowed come from the server. Positions arrive as world positions and are
  turned into the world node's space (`_local()`).
- **A remote player is a picture, not a player**: no body to collide with, no
  hurtbox, and never in the "player" group - everything that asks for "the
  player" still means you. Its sprite, auras and nameplate are copied from the
  class scene and from player.gd's own constants (`class_parts()`,
  `plate_constant()`), so it cannot look different from the real thing. A
  class without an animation it was sent (a healer has no attack) stands
  facing the same way. An attack replays until the next state arrives,
  because the game sends "attacking" once.
- **The pet is a sibling** in the world, so it sorts by where it stands, and
  goes when its owner does.
- **A new scene is a new world.** A change of scene, even a revive in the same
  area, clears every remote and asks the server who is here (`sync`), sent
  after the new state so the answer is about the new area.
- **Nothing here is essential.** No server, a refused ticket or a dropped
  socket: the game plays as before, nobody is drawn, and it tries again after
  2, 5, 10, then 30 seconds. It never tells the player.
- **And, since 0.7.0, the monsters** - see "Shared monsters" below.
- **And, since 0.19.0, their attacks, the levers they pull, and a playback
  instead of a chase** - see "Seeing each other's attacks" below.

`_test_other_players_are_drawn`; the server's rules are `test_presence.py` in
the API repo.

### Shared monsters: one game runs them, everyone fights them

The owner, 6 Oct: "shared monsters separate loot bags". Until 0.7.0 two
friends in the Field saw each other but swung at different copies of every
monster. Now everyone in an area fights the same ones.

- **One game runs them: the area's LEADER.** The presence server names it -
  the game that has been in the area longest - and sends `lead`. Its monsters
  are THE monsters: they think, chase, cast and respawn exactly as a lone
  player's always have. `src/world/monstersync.gd` (added to every area by
  AreaRegistry, like the sleeper) says ten times a second what changed:
  `[id, x, y, animation, hp]` for each monster that moved, and an ordered list
  of what happened - a spawn, a death, a shot, a vine, a boss spike or swing,
  a stalker pillar - plus the gauntlet's wave. A game walking in is sent
  everything at once (`need` -> a full world, in parts of 60 records).
- **Everyone else FOLLOWS: their monsters are mirrors.** `BaseEnemy` has a
  SHARED MONSTERS section: `net_set_mirror()` turns a monster into one where it
  stands (no AI, every Timer child paused - the boss's spike and stalker
  clocks run beside the AI, not in it), `_net_follow()` eases it toward where
  the leader says, `net_apply_state()` plays what the leader says and shows the
  health it says. Every frame-triggered attack (the shooters' release frames,
  the vine, the boss's cast and swing frames) returns for a mirror, and so does
  `PoisonSlime._check_duplicate()` - a mirror never makes anything.
- **Your hits are decided on the leader.** `take_damage()` on a mirror shows
  your number, flash and sound at once and hands the hit to monstersync, which
  sends it (batched, `[[id, damage, element]]`) for the leader's game to apply
  with `net_take_remote_hit()`. Nothing on a follower changes a mirror's hp.
- **Separate loot bags.** A monster that dies is reported by every game whose
  player or pet hit it - each gets its own XP and its own bag from the server's
  own roll, and nobody sees anyone else's. The leader reports only if its own
  player helped (`_should_report_kill()`: hit locally, or hit by nobody else,
  which is every kill a lone player has ever made). A follower reports from
  the death event, if it ever sent a hit for that monster.
- **You are hurt only by what you see.** A monster's shot, vine, spike or swing
  happens on the leader and is replayed on each follower - shots through the
  mirror's own `spawn_projectile_node()` with the leader's aim, spikes through
  `_spawn_one_eruption()` with the same telegraph and a shared `puddle_seed`
  (so the acid lands in the same places), swings through `_land_swing()`
  around the mirror. Each copy can only touch its own game's player. Your
  health is still your game's, as it always was.
- **Monsters chase anybody sharing them.** `src/shared/targets.gd`: the local
  player and every RemotePlayer whose game shares monsters (presence "v" 2) and
  is not playing its death. `BaseEnemy._resolve_player()`, the sleeper, the
  respawner's distance check and the twin all ask it. A RemotePlayer carries a
  `bodyshape` marker at its class's body circle and a `velocity` worked out from
  its positions, so a boss aims at and leads it like the local player. A
  monster whose target is out of leash range looks for a nearer one every
  half second instead of walking home past someone. `player` on an enemy is a
  Node2D now, for that reason.
- **Handing over keeps the fight.** When the leader leaves, the server names
  the next in line and its mirrors turn back into monsters where they stand,
  at their health, keeping their numbers; a monster it hit as a follower is
  one it helped kill. Its respawner starts a fresh clock for every dead spawn
  point (`resume_authority()`). A dropped link does the same: the follower
  fights its own, as before 0.7.0.
- **Matched by where they were authored.** Every placed monster carries
  `net_origin` - its path from the scene root, the same string on every
  machine - and the respawner keys its census by it. A follower binds the
  leader's monsters to its own by number, then by origin (so the boss
  gauntlet's gates keep the bosses they hold), and only then builds one from
  the leader's record; anything left over goes silently (`net_remove()`, no
  `died`). The leader's world may only name scenes under `scene/enemy/` and
  `scene/projectiles/`, profiles under `data/enemies/`, and containers this
  scene already keeps monsters in.
- **A leader cannot make the floor hit harder.** Shots, swings and spikes are
  built from the follower's own copy of the monster, so their damage is the
  follower's own. The three numbers that are not - a spike's telegraph and
  size, a stalker pillar's damage, telegraph and size - are held to what the
  follower's own boss could do (`safe_spike()`, `safe_pillar_damage()`,
  bossstalker.gd `PILLAR_*`), and a follower draws at most `MAX_MONSTERS`
  (400; Big Field has 128). A cheating leader can still set the game's own
  monsters on you; it cannot invent a harder one.
- **Waiting, briefly.** A game that knows a presence server is there holds its
  monsters still until it hears who leads (at most 2 s, then it runs them
  itself). No server, an old one, or no other player: everything is exactly
  as it was.
- **The boss gauntlet agrees by itself**: every game advances it from its own
  bosses dying, and a mirror's death is the leader's. `net_jump_to()` catches
  a game that walked in mid-fight up to the leader's wave.
- **Small fixes on the way.** A respawned monster used to believe its home was
  the world origin (BaseEnemy._ready() records `spawn_position` before the
  respawner set the position) and walked off to the top-left when leashed; the
  respawner sets it again now. And presence's `_remove()` no longer raises a
  SCRIPT ERROR when the world was freed first (a death).

Tests: `_test_presence_carries_the_monsters`, `_test_shared_monsters_lead`,
`_follow`, `_handover`, `_targets`, `_pieces` (respawner, gauntlet, acid) and
`_hold_the_leaders_numbers`, against a stand-in link; `test_presence.py` P-7 for the server. Played with
two real games against the real API and presence server: both hitting one
monster each got the kill and a bag of their own, a follower was hurt by the
leader's shots, a boss arena advanced to wave 2 on both screens, and the
follower took the arena over when the leader left.

**Not shared, and said so:** loot (by design). Levers and spike gates were
each game's own until 0.19.0 - see "Seeing each other's attacks" below. The leader is trusted with the monsters exactly as every
game is trusted with its own kills (E-3): a cheating leader can do no more to
the monsters than a cheating game always could, and the caps above keep an
invented number from reaching anybody's health. **Since 0.87.0 it is not
trusted with their health either** - see "The server owns the monsters'
health" below.

### The server's books: it watches every fight (0.10.0)

The owner, 7 Oct: "Moving combat onto the server ... The first step only
watches: the server checks every hit against what that character could really
do, but changes nothing in play." E3_SCOPE.md (api repo), option C, step 1.
The presence server now keeps its own count of every monster's health
(api `combatbook.py`, api CLAUDE.md "The books on every monster"). The game's
part is small, and **nothing a player sees changes**:

- **A leader tells the server even alone.** A server whose welcome says
  `"books": true` (`Presence.books()`) hears the leader's world whether or not
  anybody else shares the area: monstersync's `_sending()` is `_sharing()` or
  `_books()`. Spawns, deaths and what moved go out; shots, vines and swings
  still only go to games that draw them.
- **With its own hits inside it.** `BaseEnemy.take_damage()` hands every hit
  this game's player or pet lands on a monster it runs to `own_hit()`, BEFORE
  the hp moves, and the next world carries them as `"hits"` - read by the
  server ahead of the deaths they caused. A remote hit was counted on its way
  through the server and is not sent again. At most `MAX_HITS_PER_MESSAGE` a
  world; the rest go in the next.
- **A scene loads before its socket does.** Every change of area opens a new
  presence link, so the monsters start running with nobody told. When the
  link opens and names this game leader of monsters it already runs,
  `_on_lead()` sends everything, as a new scene's (`_told_books`); again after
  the link drops and comes back. The server answers a world about monsters it
  never saw with `need` for game 0, which `_on_need()` answers like any other.
- **Dead is dead while it still stands.** A large slime says it died as its
  split begins and flashes a moment before its smalls appear; it used to be
  numbered again in that moment (`_register_all()`), a second monster at its
  spot on every follower's screen. `_on_died()` marks it `net_dead` now.
- **A fresh ticket after an equip** (`Presence.renew_soon()`, from
  `CharacterData._apply_equip_result()`): the server holds every hit to what
  the ticket says is in hand, and tickets are otherwise renewed once a minute.
- **The numbers the server bounds hits by are the game's**, exported:
  each class's base damage, cooldown, swing length and walking speed
  (`CLASS_SPEED`, a constant now so the exporter can read it), the pets', the
  skill and agility steps, which weapons bring their own attack - and every
  area's spawn points and respawn time (`areas`). Re-run the exporter and copy
  gamedata.json across when any of them changes; the suite says so if not.
- Hello says wire `3` (`SHARED_VERSION`); a server on 2 still shares
  (`SHARED_MINIMUM`). An area led by a game from before 0.10.0 is not judged by
  the server at all.

Tests: `_test_presence_carries_the_books`, `_test_shared_monsters_keep_the_books`,
`_test_combat_bounds_match_the_game`; the server's half is `test_combatbook.py`
and `test_presence.py` P-8. Played with two real games against the real API
and presence server: a warrior leading and a mage following killed monsters
together, each AGREED with their own damage and character, a warrior alone
split a large slime and its twin and smalls were all accounted for, and the
only flags were the test harness's own teleports.

### Attack XP is the server's, and the bar copies it

Attack trains **only at the kill**, on the server. The client used to add its
own on top: 5 per enemy per warrior swing, 2 per enemy per tank aura tick, 5
per stalagmite and turret hit - and it scaled the kill's amount by its own
`skill_proficiency` as well. None of that was ever reported, so the attack bar
climbed on screen, and the level and the damage it carries fell back at the
next login.

- **`Player.apply_server_attack(level, xp, xp_next)`** copies the kill's answer
  (`attack_level`, `attack_xp`, `attack_xp_to_next`) onto the bar;
  `combat._apply_xp()` calls it. `gain_attack_xp()` is only the fallback for an
  answer without those fields, and adds what it is given, unscaled.
- **The warrior's 1.5 is applied by the server now** (`proficient_amount()` in
  app.py, the same rule `/api/skill/train` uses). It sat in `SKILL_PROFICIENCY`
  and nothing honoured it for attack.
- No swing, tick, spell or shot calls `gain_attack_xp()`; the suite fails if
  one does. Defense and magic still show an optimistic copy and report the raw
  amount (`SkillTrainer`), because those do train per hit. What they show is
  rounded the way the server rounds it; see "Shown skill XP rounds like the
  server".

### A push that failed after it was accepted is retried

`save()` returns "taken", not "stored". `ServerStorage` pushes after it has
returned true, and a refused or unanswered section stayed dirty - but only the
**next** save retried it, so a player who changed nothing more before quitting
lost it. `has_unpushed()` existed on `SaveStorage`, said exactly this, returned
false, and nothing called it.

- `ServerStorage._record_push()` keeps `_failed_keys`; `has_unpushed()` reports
  them. A section whose current body the server already holds clears its mark.
- `CharacterData.flush_save()` writes when anything is unpushed, not only when
  a save is queued, and `_process()` retries every `UNPUSHED_RETRY_SECONDS`
  (10) with nobody changing anything.

### Shown skill XP rounds like the server

The server grants `int(raw x specialty)` for each batch SkillTrainer sends
(`proficient_amount()`). Defence and magic rounded each hit instead, with a
floor of 1. A tank's 1-point hits showed 1 each against the server's 1.5, so the
bar ran a third behind and jumped at the next login. A hit worth nothing showed
1.

`SkillTrainer.report(skill, raw, factor)` now returns what to show: the batch's
`int(raw x factor)` less what the batch has already shown. It starts again at
each flush, as the server does. The bar and the record now agree to the point.
`_test_skill_xp_rounds_like_the_server` holds it.

### A part the server left out is kept (0.134.6)

The owner, after a lesson on gateways ("one request built from many services
gives up a part, not the answer"): "if its needed lets build it". It was:
the broadcast poll is one answer built from a dozen parts - the lands,
events, teleport, guild, party, trade, trade sync, chat news, asks, reports -
and it is also the heartbeat, so one part raising on the server answered 500
and every game counted toward OFFLINE_SIGNOUT_SECONDS. A bug in whisper
notices would have signed out everybody online at 90 s.

- **The server** (the API's CLAUDE.md, "A poll that always answers") builds
  each part on its own, leaves out one that fails and names it in
  `"missing"`; the poll still answers 200. The beat, the messages, their
  cursor and maintenance stay vital.
- **The game** (characterhud.gd `_apply_broadcast()`, A PART THE SERVER LEFT
  OUT IS NOT "NONE") does not read a part named in `missing`: read as empty,
  a missing trade would shut bob's card and a missing guild take the tag off
  your head. What is on screen stays until a poll brings it. A part simply
  absent, with no `missing`, is read as before (an older server).
- `_test_a_part_left_out_is_kept()` (testrunner_10); the server's
  test_poll_parts.py.
- **Deploy order: either.** An older game ignores `missing` and reads the
  left-out part as empty - as before, but it is no longer signed out; this
  game against an older server never sees a `missing`.

### Seeing each other's attacks, one gate for everyone, and an even walk (0.19.0)

The owner, after his first game with somebody else (a student): "i could not
see their attacks but they could see mine the had to lower the gate to boss
even though i did some" and "as i was running past them i noticed some lag
wobble". Three gaps in the presence link, each found in the code before
anything was changed:

- **Their attacks were never sent.** A remote player was its body, its auras
  and its pet. A sword swing is the body's own animation, so his warrior's
  swings were seen; a meteor, a thrown axe, a stick of dynamite, a slash wave
  or a healer's orb is a thing in the world, and nothing carried those.
- **Levers were each game's own** ("Not shared, and said so", above).
- **The walk was chased, not played.** remoteplayer.gd eased toward the newest
  step - fast just after one arrived, slowing as it closed in - and steps come
  unevenly (the game's ten a second, the server's ten ticks and the network
  are three clocks). Measured between two games against the local server, on
  a steady walk of 120 a second, the old picture moved at anything from 4 to
  198 a second, surging and stalling from one frame to the next.

What changed:

- **Attack pictures.** The class scripts call `Presence.tell_attack(kind,
  from, to, delay, flags)` where they spawn an attack: warrior.gd `throw_axe()`
  ("axe", the rolls as flags) and `_spawn_slashwave()` ("slash"), mage.gd
  `_spawn_stalagmite()` ("stalag") and `_drop_meteor()` ("meteor", the pull as
  a flag, a double cast's second with its delay), tank.gd `_throw_stick()`
  ("dyn", one per stick), healer.gd `_spawn_projectile()` ("orb"), and
  spinningaxe.gd `recall()` ("recall", for a real axe called home for any
  reason). Presence sends them after the next state (`send_tick()`), each with
  the game's clock, at most `MAX_ATTACKS_PER_SEND`, and only to a server whose
  welcome says `"x"`. Another game hands them to that player's picture
  (`hear_attacks()`), which spawns each (`RemoteAttacks.fire()`,
  `src/characters/remoteattacks.gd`) when its playback reaches the moment it
  was made - so the meteor falls as their body finishes the cast.
- **A picture touches nothing.** It is the class's own scene with `cosmetic`
  set: spinningaxe, meteor, burningcrater, slashwave, dynamite,
  spelltargetcircle and turretprojectile each say under "A PICTURE OF SOMEBODY
  ELSE'S" what that leaves out - no hit, no XP, no wound, no pull, no camera
  shake (`Blast.spawn(..., shake)`), and a picture's stick sets off only other
  pictures. The monsters are the leader's and the attacker's real hits still go
  as hits; a picture that hit too would hit twice. `RemoteAttacks.go_quiet()`
  turns a picture's Area2D off; the slash wave keeps looking (walls stop it, a
  monster makes it swell) and is never seen. A thrown axe's picture flies home
  to the remote body (`axe`, `_on_axe_caught()`); spinningaxe.gd asks a caster
  `is_dying()` as a method when it has one, because `get("is_dying")` on a
  picture is a Callable and comparing that with true is a SCRIPT ERROR.
- **Levers.** A pull at the lever (`_process()`, not `throw()`, which a
  cutscene may call) goes out as `Presence.tell_lever()`, named by its path in
  the scene (`lever_name()`, which every game that loaded the scene has the
  same; the Field's are `ysortworld/interactables/levergatesout` and `...in`).
  Another game pulls its own (`follow_pull()`: the doors, the partner levers,
  the sound at the lever, told to nobody). The server remembers each area's
  pulls in order and tells a game that walks in (`levers`), and forgets them
  when the area empties, as a fresh scene has every lever as built.
- **Played back, not chased.** Every state carries the game's clock (`ts`,
  `clock_ms()`, kept out of the "did it change" comparison so standing still
  still sends nothing), and the send beat no longer drifts late
  (`_send_clock` keeps its remainder). remoteplayer.gd keeps every step with
  its time on their clock and draws the body `PLAYBACK_DELAY` (0.2 s) behind
  the newest, between the steps either side of that moment; the animation,
  aura and pet change when the playback reaches the step that says so. The
  link between their clock and ours is the quickest any reading took to
  arrive over `CLOCK_WINDOW`, followed at `CLOCK_SLEW` only when it moves by
  more than `CLOCK_DEADBAND` (following every few-millisecond wander made the
  walk surge by a tenth), and taken at once past `CLOCK_SNAP` (a join from
  somebody who stood still for a minute carries a clock a minute old). A
  pause longer than `PAUSE_SECONDS` was a stop: the walk starts a step before
  the next step, not across the pause. A clock going back a second is their
  game restarting. A game from before sends no clock and is played back by
  when its steps arrived. The same two games, the same walk: drawn at 118 to
  122 a second.
- **The server** (api `presence.py`, "ATTACKS AND LEVERS") checks every
  attack's shape and passes it to the rest of the area, never back; relays
  every step of a tick, not only the newest (`moves` entries carry `ts`); and
  allows 40 messages a second, burst 80, where it was 30 and 60 - a follower
  healer's ten orbs a second go out as ten more messages. **The API goes out
  first**: this game sends `x` and `l` only to a server that says it takes
  them, so a game ahead of its server plays exactly as 0.18.
- Not drawn yet: pets' shots (a remote pet follows its owner, as before).
  PvP is still "Decided, not built" below - the switch is real and nothing in
  the game can hurt another player.
- Tests: `_test_other_players_move_evenly` (uneven arrivals walked evenly, the
  delay, a stop, a start after a pause, a restart, a quicker road caught up
  without a skip, a wandering one ignored, a stale join, a game with no
  clock), `_test_other_players_attacks_are_pictures` (the class scenes, each
  kind against real monsters touching nothing, the axe home, when, routing),
  `_test_presence_sends_attacks` (only to a server that takes them, the shape,
  the cap, the beat and its clock, a new world, every class's call),
  `_test_levers_are_shared` (the name, telling, following, partners, the
  order, the wiring), and `_test_other_players_are_drawn` played back on a
  hand clock (`RemotePlayer.clock_override`).

### A monster born since the leader's last tick is numbered by its first hit (0.21.2)

The server's books' first live week (8 to 11 Oct, 1,182 deaths): 1,141
AGREED, 41 SHORT - and every SHORT was a small slime, alive about half a
second, in the Field or the Big Field. No hit too big, too fast or too far for
anyone, so the bounds were right; the books were missing hits.

- **Why.** A monster gets its number (`net_id`) and its `_net_sync` from
  `_register_all()`, on the leader's tick, every `TICK_SECONDS` (0.1). A small
  slime out of a split, or a respawn, born into a fire ring, a burning crater
  or a smoulder field is hit inside that tenth of a second - and
  `take_damage()` only reported a hit through `_net_sync`, which was still
  null. The game took the health; the server never heard; the death read
  SHORT.
- **Now.** `take_damage()` asks the area's sync when the monster has none
  (`_unbound_sync()`: the sync whose parent holds this monster), and
  `own_hit()` numbers a monster it has not numbered yet on the spot
  (`_number()`, the body `_register_all()` uses), so its "spawn" and the hit go
  in the same world. Not a mirror, not dead, in the tree - the same rules as
  the tick.
- **The server's half** (API, combatbook.py `world()`): a hit on a monster the
  books do not know yet waits for that monster's spawn in the same message,
  and lands as it is read - before a "die" for it later on. Spawns are not
  simply read first: a split's "die" has to come before its smalls' "spawn",
  or the books do not owe them.
- **Deploy the API first.** A 0.21.2 game against an older server sends the
  hit ahead of the spawn and loses it, as before; nothing worse.
- Tests: `_test_shared_monsters_keep_the_books` ("a monster hit before the
  leader's tick reached it is numbered by the hit, and the hit is sent", its
  spawn in the same world, numbered once); the API's `test_combatbook.py`
  CB-14.

### Other players: sorted as their own scene, and a switch for their attacks (0.40.1)

The owner: "on my screen garys ring is over the character and i cannot see
his attacks we need a switch to allow the sight of player attacks that are not
their own".

- **The ring.** The tank's scene y-sorts its pictures: its fire ring (its
  top-left corner 131 px up) and its small ring draw under the tank and under
  everyone standing in the fire. remoteplayer.gd built its picture from the
  same parts but never sorted, so both rings were drawn last - over the tank,
  and over every player south of it, hiding them and what they did. It sorts
  as the class scene does now (`class_sorted()`, read from the scene's root:
  warrior, mage and tank yes, healer no).
- **The switch**: Options, under the rings (the heading is ON SCREEN now),
  "Other players' attacks" - `others_attacks`, on by default. Off,
  `RemoteAttacks.fire()` draws nothing but a heal, and remoteplayer.gd lights
  no aura (it re-lights them at once on `Settings.changed`). **A healer's aura
  still heals you**: its picture is spawned `unseen` - HealAura hidden, its
  blobs too - and ticks and flies as ever.
- **Seeing his attacks.** Recorded with a picture of a warrior swinging and a
  tank burning: every wave, finisher and crypt orb was drawn; what hid things
  was the tank's ring over everyone. The server passes every attack on the
  same way in every direction (presence.py `clean_attacks()`: an origin within
  400 px of the player's last state, a target within 1000 of it); all 51 API
  suites pass (4,977).
- **Gary's "only attack left".** A real warrior, clicked and Spaced at the
  cursor in all eight directions in the Field, swung that way with that side's
  hitbox and hit a monster placed there every time. The swing follows the
  cursor - by Space too - so a cursor resting to one side swings that way.
- `_test_other_players_attacks_switch`: the tank's picture sorting with its
  rings above its body; every class's sorting; the switch in Options, on by
  default; on, a wave and the rings; off, no slash, axe, stalagmite, meteor,
  stick or orb, the rings out at once and staying out; an unseen aura healing
  inside and by unseen blobs outside; on again, the rings back at once. The
  older picture test sets the switch on for itself and puts it back. Each was
  broken on purpose to see it fail.

### Other players: their aim ring and their health (0.41.0)

The owner: "i need to be able to see other players directional bar etc ... i
want players to see everything i see and everything i see players also see".

- **The state carries** `aim` (where the aim ring's ball points, whole
  degrees, stepped to `Presence.AIM_STEP_DEGREES`, 8, so a drifting mouse is
  not a new state ten times a second) and `hp` (health, whole percent). The
  presence server checks both and passes them on in every step and join
  (presence.py, THEIR AIM AND THEIR HEALTH) - **update the server first**; an
  older one simply drops them.
- **remoteplayer.gd draws** their aim ring - placed by asking their class's own
  scene (`class_ring()`: the same feet, size and line their game uses), under
  their body, under the same Aim rings switch, hidden while they die - with the
  ball swinging round to each new aim (`AIM_FOLLOW_RATE`) and brightening as
  they attack; and their health as a bar in the gap under their name, green,
  amber under half, red under a quarter. Taken as they arrive, not played back.
- **Build 5** (`Api.BUILD`, app.py `CURRENT_CLIENT_BUILD`): a build-4 game
  plays on but draws none of it. The owner panel's minimum makes everyone in an
  area draw the same.
- `_test_other_players_aim_and_health`.

### A kill waits for the server's receipt (0.57.0)

SECURITY_NOTES E-3, step 2 (E3_SCOPE.md option C). The server has counted
every fight itself since 0.10.0 - its books (presence.py, combatbook.py) -
and still paid every kill on the game's word. With the owner's new switch on,
it pays a kill only when its own count agrees the monster died.

- **A 202 is "not yet", not "no"** (combat.gd `report_kill()`). The books
  hold a death a second for late hits and write it a quarter of a second
  later, about 1.3 s, and the game reports the kill the instant the monster
  falls. So `/api/combat/kill` answers 202 `{"pending": true,
  "retry_after_ms": 400}` until the receipt is there, and the game posts the
  same body again after that pause (`receipt_pause_ms()`, held to 100..2000
  ms) until a real answer or `RECEIPT_WAIT_SECONDS` (8) have gone. Then the
  player is told: "No live link to the server" when Presence is not open,
  otherwise "The server did not see that fight" (`receipt_gave_up_text()`).
  With the switch off the server never answers 202 and nothing changed.
- **Build 7** (`Api.BUILD`, `Combat.RECEIPT_BUILD`). A build-6 game reads a
  202 as a kill that paid nothing, so the server refuses it a kill the count
  has not backed (409) instead. Switch the receipts on together with Old
  versions must update at 7.
- **The switch is on the GM panel's Testing tab**, "Kills need the server's
  count" (ownerpanel.gd `_refresh_receipts()`, `_on_receipts_toggled()`):
  POST /api/server/receipts, owner only, the password asked again, not
  announced; `/api/status` says `kill_receipts`. Switching it on says to raise
  the minimum build while it is below 7.
- **Read the numbers first.** killwatch.py's receipts line says how many of
  the paid kills of the last days the books backed. If honest play is not
  nearly all of them, the switch stays off.
- **Seams**: `Combat.kill_post` (Api.post in the game) and
  `Combat.receipt_wait_seconds`. `_test_a_kill_waits_for_the_servers_receipt()`.

### A kill answered after a portal still pays (0.194.6)

`Combat.report_kill()` waits for the server, and a scene change frees the player
while it does. A freed object handed to a typed parameter stops the function on
that line, before the called function's own `is_instance_valid()` can run - and
`_reward_target(killer)` was handed the raw killer right after the wait. So a
kill answered after a portal (or after leaving the Endless or the Forge) was
dropped on this side: the XP was saved but not shown, and the loot bag was never
made, so 0.56.0's "at your feet in another area" could not happen.

It was right on 13 September (`killer if is_instance_valid(killer) else null`),
and the 19 September change that added `_reward_target()` took that out and left
the comment that promised it. Both callers collapse the reference first again.
**A helper that checks for a freed object cannot be the first to receive one:
collapse at the call.** `_test_a_kill_answered_after_a_portal()` frees the player
during the wait; every older kill test keeps its player alive.

Found by reading, not by play: the owner's own local AI, asked for proof of every
line it reported.

### Gear changed just before a portal, and whose answer it is (0.194.7)

The same trap as 0.194.6 in the other place that outlives an area. CharacterData
is an autoload, so `equip_item()` and `unequip_slot()` carry on after a portal
has freed the player, and handed the freed player to `_apply_equip_result()`.
The server had moved the item; the next area drew the old gear and the old bag.
`_player_now(asked_for, slot)` answers it once the wait is over: the player who
asked, or the one the next area made of the same character, or null. Its
`asked_for` has no type on purpose.

**The slot is half of it.** Falling back to "the player in the world" is right
after a portal and wrong after character select: 0.194.6 would have shown a
kill's XP on a different character picked during the wait. `report_kill()` and
`report_endless_kill()` check the slot now too.

**Windows are not in this.** The shop, bank and trade windows are children of the
HUD, which is in the area with the player and goes with it: their guard on
`self` returns first. Only an autoload needs this. A search found eight places
that wait and then pass a player on, and the owner's local AI read all eight:
two were real.
`_test_gear_changed_just_before_a_portal()`.

### An answer for somebody who left (0.194.8)

The slot was not enough. Log out, and somebody else on the same PC plays their
own character in the same slot before the answer lands (four seconds for a
kill, six for the bank, ten for gear): the slot check of 0.194.6 and 0.194.7
let it through, and they were shown the first one's XP, gear or bank. Api knows
which token a request went out with, and hands a late answer to its caller all
the same.

- **`CharacterData.login_number`** goes up in `clear_current_user()`, so at
  every logout and every login. `still_playing(slot, login)` is the question to
  ask after a wait, with both as they were before it. `report_kill()`,
  `report_endless_kill()`, `equip_item()`, `unequip_slot()`,
  `_move_bank_gold()` and `resync_carry()` ask it. The bank belongs to the
  account, so there only the login matters.
- **Bank gold follows a portal.** `_move_bank_gold()` used only the player who
  asked, so gold banked just before a portal left the old purse in the next
  area. It uses `_player_now()`, and with no player there yet it writes the
  purse on the character the next one is made from.

**A new wait in an autoload that shows its answer to a player asks
`still_playing()` first.** The owner's local AI found the account gap, reading
every function that waits. `_test_an_answer_for_somebody_who_left()`.

## Traps on the server side

### Two requests sent together used to read the same old number

A warrior's slash wave that kills two enemies sends two kill reports at once.
The server read the character's XP for each before either wrote it back, so
one kill's XP was lost - six sent together banked 99 of 676. The game had
added up all 676 itself (combat.gd re-runs `gain_xp()` with each answer),
levelled up before the server did, refilled its mana, and the server's healing
check clamped that as a cheat. The same shape let a loot cell pay twice and a
purse be deposited twice. Every write route now takes the database's write
lock before its first read - THE WRITE LOCK in app.py, held by
`test_concurrency.py` - so nothing changes on this side: the game was right to
send them together.

### CREATE TABLE IF NOT EXISTS does nothing to an existing table

Adding a column to the schema block changes nothing for a database that already
has that table. A real schema change needs a migration that rebuilds it — see
`_migrate_bank_to_account()`.

This is worse than it sounds because **151 tests passed while the live server
was broken**, since the suite builds a fresh database every run and the fresh
one got the new schema. If you change a table, add a migration test that starts
from the old shape.

### Routes below app.run() never register

`app.run()` blocks. Anything defined after it is parsed and then never reached.
The entry point lives at the very end of `app.py` with a comment saying so.

### init_db() runs at import time

Helpers defined further down the file do not exist yet when it runs. Table
creation belongs in the schema block, not in a function called from it.

### Use SystemRandom for anything a player benefits from predicting

Python's default RNG is a Mersenne Twister, and its internal state is
reconstructible from 624 observed outputs. Loot rolls use
`random.SystemRandom()` for that reason.

### One rule, two validators

A rule added to one of two duplicated validators applies to one of them. The
stack ceiling was added to `_parse_positional_items()` and the backpack route
kept accepting a billion potions, because that route had its own copy of the
same twenty lines. There is now one validator and a test asserting the bank and
the backpack are bound by the same rule.

## The server owns the monsters' health (0.87.0)

The owner, of the leader still being trusted with the monsters: "fix this",
choosing the smaller of two sizes - the server owns every monster's health,
deaths and respawns; the leader's game still moves them. (The bigger, the
server running the monsters itself, is weeks and more CPU.) The server half is
the API's presence.py and combatbook.py; this half is `monstersync.gd`,
`BaseEnemy` and `presence.gd`.

- **The hello says `"sh": 1`** and a server whose welcome says the same sends
  `{"t": "hp", "p": [[id, health, maximum], ...], "d": [id, ...]}` each tick
  in a room of two or more: its own count of every monster it moved, and the
  ones it brought to zero (`Presence.health_received`, `server_health()`).
- **A mirror shows the server's count**, never the leader's: the snap's
  health is passed over and `BaseEnemy.net_server_health()` sets it, flashing
  for a drop it did not cause as before.
- **The leader's own monsters come DOWN to the count, never up**: a hit the
  server counted that never reached this game still lands, and the server
  never heals what this game has hurt.
- **A count at zero is dead on every screen.** A mirror dies as at a leader's
  "die" (`_mirror_died()`: the kill reported if this game helped); the
  leader's own dies as from a blow (`net_server_kill()` -> `_die()`, its
  respawner and the gauntlet hearing `died` as ever). Whichever of the
  server's word and the leader's "die" comes second finds nothing to do, so a
  kill is reported once. The server judges such a death AGREED at once.
- **A stir raising a monster while it stands is said** (`raise_for_stir()`
  sends "mh", which `leader_event()` now lets go even alone): the count rises
  with it instead of reaching zero a third early.
- **What stays the leader's**: where monsters stand, how they move, what they
  throw, and when they come back. A dodge is still decided on your screen.
- **A leader that lies loses the area** (presence.py, LEAD STRIKES): three
  deaths in ten minutes the count did not back, monsters back sooner than
  their respawn, or moving one the count killed, and the next game in line
  leads; the struck one may not lead there for ten minutes. Alone, it keeps
  it - there is nobody to hand it to, and it only affects its own screen.
- **Old on either side plays as before**: a game without `sh` is sent no
  `hp` and shows the leader's health; a server without it sends none.
  Deploy the server first.

Tested: `_test_the_server_owns_monster_health()` (a stand-in link,
`HealthLink`), and the API's test_presence.py P-19 and P-19b (a real socket:
a follower's hits bring the count to zero, both games hear it, and the death
is AGREED with no word from the leader).

### Security fixes: a day's minigame gold, a rollback that holds back (0.157.0)

The owner, 14 Nov: "lets fix issues in security", all four on the plan. Most
of it is the server's (the API's CLAUDE.md: "A day's minigame gold", "Save
history ... No second copies", "Deleting your own account ... A restored
backup", "Held to a walk"). What the game says:

- **The Leave line is the server's gold** (healerrunscreen.gd `paid_line()`,
  which Cut the Cloth's screen uses too): an account's minigames now pay one
  allowance a day (100,000 unless the server is told otherwise), so a run
  past it is paid what is left. `_pay()` keeps the answer's `gold` and
  `held_back`, and the line says "1,000 gold into your purse - 750 held back,
  today's minigame gold is full", or that the day is full, or the gold as
  before. It used to say what the screen counted.
- **The chest says once** (combat.gd `report_endless_kill()`,
  `DAY_FULL_WORDS`, at most every `DAY_FULL_SAY_MSEC`): past the allowance a
  chest kill rolls its gear and no coins.
- **The Save history** (savehistory.gd `restored_line()`): a restore now puts
  back nothing that went to the bank, another character or another player
  since; the line names what was held back (the server's `held_back_words`),
  or says an older snapshot could not tell. The window's own words say so
  (savehistory.tscn), not "comes back as a second copy".
`_test_a_days_minigame_gold_and_a_rollback_held_back()` (testrunner_12).

## Each game is sent only the players near it (0.89.0)

The owner, rating the server's cost 8 of 10 ("the weak spot is data, which
grows fast when players crowd one area"): "upgrade this". The work is the
API's (presence.py, ONLY WHAT IS NEAR; the API CLAUDE.md has the rules and
the measurements) - **the game needed no change to take it**: the server
draws a player on this game's screen with the "join" it always sent, and
takes it off with "leave", so every version since presence began gets it.

What that means here, if something looks wrong:

- **A player more than about half a screen off the edge is not drawn**
  (`presence.gd` `_remotes` holds only the near ones). They come back with a
  "join" as they walk up, placed where they stand. Nothing in the game may
  assume `_remotes` or the `remoteplayers` group is the whole area.
- **What still sees everyone, by the server's rule**: the area's leader (its
  game runs the monsters, which chase anybody - `targets.gd`), staff (Go to,
  `Presence.meet()`), and party members of each other (the party window's
  health, `partypanel.gd`, and the map's party rings, `mapscreen.gd`).
- **The healer's aura blobs** go to the remote players drawn; one too far off
  to be drawn is too far for a blob. The heal itself is the server's
  (THE AURA'S HEALS), by distance, as before.
- The Health tab's nearby line says "on" (`HealthTab.nearby_text()`, verdict
  `"on"` from the server); a server from before still sends the old verdicts.

## The game tells the server what broke (0.88.0)

The owner rated stability 8 of 10 - "rare live breakages, and fixes go out
fast" - and asked for the 9. A SCRIPT ERROR in a player's game printed to a
console nobody reads and the game played on half broken; he heard of it only
if the player said so.

- **`src/systems/errorreporter.gd`**, a child of the Api autoload
  (`Api.error_reporter`), adds a Godot `Logger` (`Catcher`) that keeps every
  `ERROR_TYPE_SCRIPT` error - not `push_error()`, not warnings, not engine
  errors - as where (`res://...gd:line`; a file off the game is only its name
  in angle brackets, never a path that could hold the player's name), what it
  said, and how many times. Once a minute (`REPORT_SECONDS`), signed in, the
  oldest `ERRORS_PER_REPORT` (20) go to `POST /api/client/errors` with
  `Api.DISPLAY_VERSION` and the area. Not heard (server down, signed out):
  kept for the next. Refused (400) or a server from before 0.88.0 (404):
  dropped. At most `ERRORS_HELD` (200) different errors wait; the rest are
  counted in `lost`. A Logger is called from any thread, so the counts sit
  behind a Mutex.
- **Not in the editor** (`wanted()`): the owner sees his own errors there, and
  the suite runs with the editor's binary - a test that provokes an error must
  never post it. The suite starts one by hand with a stand-in `send`.
- **The GM panel's Health tab has an Errors page**: `GET
  /api/server/client-errors` (the API's clienterrors/), read with the health,
  worst first - how many players, how many times, the script and line, the
  versions, the message. Never who. The page button turns amber, its hover
  counts them. Five page buttons at 13 points, 2 apart, fill the panel's 370.
- `_test_the_game_reports_its_errors()` (testrunner_8) feeds the catcher by
  hand (the suite fails any real SCRIPT ERROR) and drives the report, the
  give-back and the Errors page. Played: a real null call in a running game
  was caught, sent to a local server and listed on the page.

