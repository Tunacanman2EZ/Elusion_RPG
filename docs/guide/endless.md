# Guide: endless

Covers the Endless: the horde, slimes, chests, parties.
Search this file for a heading; do not read it whole.

<!-- The sections below are moved word for word from CLAUDE.md (0.194.5). -->

### The Endless's swarm runs lighter (the same 0.133.0)

The owner's phone (browser), stage 14, 2,930 slimes: 6-7 fps - physics 20 ms
a tick, scripts and drawing 111 ms a frame, about ten times the container.
With a camera (the game; the suite has none, so its swarm is as before):
- **Only what is on screen is drawn** (swarm.gd `_write_buffer()`): a slime
  outside this game's view and `CULL_MARGIN` (64) is not written; `drawn`
  says how many were.
- **Far ones move in turns** (`_step()`): past `FAR_REACH` (420) from every
  player a slime moves one step in `FAR_EVERY` (3), that many times its
  velocity at once (it is off every screen).
Measured in the container at 2,930: a step 4.1-5.0 -> 2.3-2.4 ms, the write
1.2 -> 0.8 ms.
- **Phones hold the crowd** (endlessrun.gd `crowd_now()`): the owner, "even
  if it was 1000 and 4 players were playing with elites and bosses i think
  that would still be better then vampire survivors". On a phone
  (`on_phone()`: web_android, web_ios, android, ios; `pretend_phone` for the
  suite) the crowd fills to `PHONE_CROWD` (1,000); in a party, the whole
  party's when anybody says they are on one - each game's "me" carries a
  third number, 1 on a phone (endlessparty.gd `any_phone()`; the server
  already passes up to eight). Every game makes the same slimes, so they
  cannot differ. Elites and bosses are not held.
`_test_the_swarm_runs_lighter()` (testrunner_10). Still the owner's call:
fewer physics ticks on phones (the tick was 20 ms there).

### The Endless: a corridor, a door, and a horde of thousands (0.93.0)

The owner: "a endless type map where monsters increase difficulty as time
progresses but i need to account for 4 players and maybe 3000 enemies", "a
corridor with a door as the first area then when walking through the door the
spawn begins with a timer pumping out monsters and elites and occasionally 1
of the elemental bosses", and "if player dies they can walk to the chest and
collect". This is the first step: the run in one game. Sharing the horde in a
party and the server's chest are the next two.

- **The map** (`scene/endless.tscn`, area `endless`, "The Endless") is
  written by `src/tools/buildendless.gd` - the Big Field's underground floor
  (its tileset saved once as `scene/world/underground.tres`), the crypt's
  walls, door, candelabras and bones (scene/crypt/), a ladder. No new art.
  A 1,536 x 1,408 arena with the corridor walled into its foot; the
  corridor's crypt door opens on the arena and its ladder goes up to town.
  The way down is the bar's **Minigames** (0.93.3, section below); the town
  square's ladder (`endlessladder`, at 330, 880) is gone. Root script field.gd with
  `bullet_zone` on and `tells_story` off (the opening story is the fields').
  Rebuilding the map from the tool loses anything changed by hand.
- **Walled all round, symmetrical, nothing overlapping (0.93.2)** - the
  owner: "we need walls around the whole map now", then "please make
  symmetrical no overlapping". The plateau ended in a lip of tile collision
  and black; the floor is now plain edge to edge (its last row bare, under
  the front wall) and `_outer_walls()` lays the crypt's back wall (foot at
  `WALL_BACK` 28, its top on the map's edge), side walls flush with the
  map's sides (`SIDE_LEFT` 4.5, `SIDE_RIGHT` 1,531.5), the front wall (foot
  `WALL_FRONT` 1,406) and the four corners, as the Big Field's chambers lay
  them. **Every piece is laid end to end from a list of widths**
  (`WALL_HALF`, mirrored by `wall_widths()`; 101, 51, 26 the runs, 17 a
  pillar): the back wall's middle is 26-51-26 and the front's 51-51,
  because the back right corner is drawn a pixel narrower than the left.
  The sides are 22 tall pieces and one short (1,312 px); the numbers were
  chosen so they come out exact, and `_wall_run()` / `_wall_side()` push
  an error rather than lay a piece over another. The corridor moved to fit:
  its door at `DOOR_Y` 1,030 and six tall side pieces each side down to the
  front wall (they stopped 18 px short - a gap round the door), its sides
  under its two pillars (694.5 and 841.5). `arena_rect` and the navigation
  stop at the walls' faces, the top 6 px clear of the back wall so a slime
  pressed to it is not hidden under it. The suite reads the scene: 812
  probes round the walls and down the corridor all in a wall
  (`_endless_wall_rects()`), no two wall pictures overlapping
  (`_endless_wall_pictures()`), and every piece with its mirror twin
  across x = 768 (within a pixel, for the back wall).
- **The run** (`src/world/endless/endlessrun.gd`): WAITING in the corridor;
  stepping through the door into `start_rect` starts the clock and locks the
  door (`cryptdoor.gd` `lock()` - the interact key does nothing, and an open
  door shuts once the gap is clear). Every `STAGE_SECONDS` (60) a stage, in
  the bands' order of lands (light, wind, water, ice, earth, fire, dark, round
  again): the crowd fills toward `stage_crowd()` (60, growing, held at 3,000)
  at a rate, each new swarmling at `stage_health()` (24, a fifth more each
  stage - what keeps climbing once the crowd stops), `stage_speed()` and
  `stage_touch()`. Every `elite_gap()` (0.93.3; it was 30 s) from stage 2, `elites_at()` real
  monsters of the land; every `BOSS_EVERY` (5) stages, its boss. All of them
  wear the stress-copy mark: no kill report, never shared, never counted.
- **A fall is not a death.** `Player.take_damage()` asks
  `_endless_catches_fall()` before it starts dying; inside a run
  `knock_out()` leaves 1 health and puts the player at `wake_spot` in the
  corridor, keeping everything. Nothing is healed - regeneration brings it
  back, which the server's heal check allows. The arena empties two seconds
  later and the door unlocks. `endlesshud.gd` says the stage, land, clock,
  slain and how many are in the arena, a banner each stage, and "You lasted
  ... best ..." after.
- **The swarm** (`swarm.gd`) is not made of monsters. A swarmling is a row in
  packed arrays - where it stands and stood, health, state, facing, hue -
  stepped `STEPS_PER_SECOND` (20) times a second: each heads for the player,
  pushed off where its 24 px cell is thick, held in the arena and out of the
  corridor (`keep_out`, never pushed out a side that leaves the floor). One
  `MultiMeshInstance2D` draws them all (`swarm.gdshader`) from the small
  slime's own sheet, recoloured like `element_recolour.gdshader`, the walk
  drawn between steps (`blend`), at z `DRAW_Z` (-1) under everything
  standing, with the arena as its bounds (`custom_aabb` - a buffer-filled
  MultiMesh keeps stale bounds and was culled up close). It hits by touch,
  through `Player.take_damage()`, every `TOUCH_SECONDS`.
- **Every attack hits it through stand-ins** (`swarmproxy.gd`): `PROXIES`
  (96) Node2Ds in "enemies" with a hurtbox on layer 8, chosen once a step as
  the swarmlings nearest the player (by distance bands, not a sort) and moved
  onto them every physics tick. A blow on one is a blow on its swarmling.
  They carry the stress-copy mark, so nothing that numbers, counts or
  respawns monsters sees them; aiming may pick them, which is how a spike, a
  pet or the touch aim lands on the swarm.
- **A stand-in keeps its swarmling (0.93.1)** while it lives and is within
  `PROXY_REACH`; only a free one takes the nearest not held. The owner:
  "bleed damage is spreading" - a bleed (`bleed.gd`) is a child of what it
  bites, and a stand-in moved to whichever slimes were nearest each step
  carried the wound from slime to slime. And a stand-in that lets go drops
  whatever was put on it (`_drop_wounds()`).
- **It walks, it does not shake (0.93.1).** The owner: "the enemies are
  kind of wobbly". Each step a swarmling moves only `STEER` (0.25) of the
  way from how it was going (`vx`, `vy`) to how the crowd's counts say;
  its sway is `WANDER` (0.12 of a stride, slow); its facing changes only
  when the other axis leads by `FACE_LEAD` (1.35); against the player it is
  shoved half as hard; and the "crowded" nudge of its own is gone. Its walk
  plays at the small slime's 5 frames a second (it was 9). Round a still
  player the average turn a step went 0.65 rad -> 0.16, facing flips about
  4,200 -> 1,100 over 20 steps of 600.
- **Every blast, ring and spike reads hurtboxes too (0.93.1).** The owner:
  "tanks aura is doing no damage to these mobs". The swarm is hurtboxes
  alone, and the tank's ring, dynamite, the meteor, the spike circle, the
  burning crater, the pet vine and the pet boss's spike read
  `get_overlapping_bodies()` alone. They all ask `Targets.touching(area)`
  now: bodies and hurtboxes' owners in the group, one entry each, so a
  monster with both is still hit once (the warrior's swing and the axe
  already read both). A new area weapon goes through it too; the check in
  testrunner_7 names the files.
- **Drawn back to front, each with room of its own (0.93.3).** The owner,
  with a video: "seems like the slimes are glitching when they jump". A
  MultiMesh draws in buffer order, and the buffer was in slot order, so a
  slime's hop was drawn over or under its neighbours by chance; and with
  the "crowded" nudge gone (0.93.1) they stood on each other in columns.
  - `_order` holds every swarmling not gone, sorted by its feet each write
    (`_sort_order()`: an insertion sort, about one pass on an order a step
    old - 0.6 ms for 3,000 here), and `_write_buffer()` writes in that
    order, so the nearer is drawn over the one behind, as y-sorting does.
    Each once: a slot freed and born again between two writes is listed
    twice, and the sort drops the second.
  - In a cell with others each is eased from their middle (`SPREAD`, from
    `_sum_x`/`_sum_y`), and past `CROWD_ROOM` (2) in its cell it stops
    pressing on toward the player.
  - Within `ROOM_REACH` (260) of the player - the crowd on screen - every
    slime keeps `ROOM` (15) px from every other (`_make_room()`, a hash of
    15 px cells built each step for the near ones alone; all 3,000 pair by
    pair would cost a frame in GDScript). Two on one spot part along their
    phases, the same way each step. 160 round a still player: 147 within
    6 px of another before, about 16 after, and 4 still touching the
    player (the touch counts at most 5).
- **Never blended by the engine (0.93.5).** The owner, with a video: "they
  are litterally zipping accross the field", "when they jump their graphics
  split accross the screen". With physics interpolation on (the project's
  setting) Godot draws a MultiMesh's instance k, for a tick after each
  write, between where instance k was in the last buffer and where it is
  now - by INDEX. The 0.93.3 sort makes instance k a different slime from
  write to write, and each one slain or born shifts all behind it: in a
  400-slime fight about two in three drawn slimes slid from another's spot
  each step, half over 200 px, the worst 1,491 (zz/swarmzip). Rendered at
  144 fps, 55 of 143 frames had slimes where none had been, up to 54,000
  pixels; after, only slimes walking in at the screen's edge.
  `_build_mesh()` turns it off on the node and on the MultiMesh, as
  bulletfield.gd did for its orbs on 12 Oct; the walk between steps was
  always the shader's (`blend`). A stand-in moved to another swarmling
  resets its interpolation (swarmproxy.gd `stand_on()`). **A MultiMesh
  whose buffer is rewritten in another order must not be interpolated** -
  the suite fails on any `MultiMeshInstance2D.new()` in src/ without both
  switches.
- **What it costs** (measured in the container, a slower machine than the
  owner's): a step of 3,000 about 3.7 ms, the buffer 1.3 ms, choosing the
  stand-ins 0.7 ms - 20 times a second. The drawing is the GPU's. **Cheaper
  with nothing changed (0.117.0)** - see "Quicker" below: a step of 3,000
  8.2 -> 6.8 ms on that container's later bench.

`_test_the_endless_run()`. The map's area is in `data/gamedata.json` (no
monsters placed); copy it to the API with the next export.

### The Endless for a party: one countdown, one clock, one swarm (0.93.3)

The owner: "we need a 4 player party plan but can play solo duo or 3 or 4",
then "lets do it start upgrade as needed". The plan is the Docs page "The
Endless: party plan"; this is what was built. Alone, nothing changes.

- **An arena per party, chosen by the server.** The game says "endless" as
  ever; presence.py seats a party in a room of its own (`endless#p<id>`,
  `endless#u<id>` with no party) and never tells the game which - the plan
  had the game name its room, and a game could have named somebody else's.
  Joining or leaving a party moves you within a sweep (5 s).
- **"en" carries the run** (`Presence.send_run()`, `run_received`), said in
  the hello and the welcome. `src/world/endless/endlessparty.gd` - a child
  of the run, made in its `_ready()` - is the whole conversation; its header
  has the wire. `active()` is true with somebody else in the arena: then
  the game that leads the arena (Presence.leader_for, the earliest in) runs
  the run and the others follow its line (`endlessrun.gd line()`,
  `follow_line()`), every `TICK_SECONDS`.
- **One countdown** (`State.COUNTDOWN`, appended so the wire's numbers hold):
  the first through the door - anybody's, a follower's says `go` - starts
  `COUNTDOWN_SECONDS` (5) on every screen, and the door is held open
  (`cryptdoor.gd hold()`: open, no shutting itself, nobody's pull shuts
  it). At zero the clock starts; nobody through, no run.
- **One swarm, never its positions.** The leader picks the slots
  (`swarm.take_slots()`) and a seed; `spawn_batch()` places each slime from
  the seed alone, so every copy makes the same slime in the same slot. Each
  slot remembers its batch (`gen`). A blow here is `struck` and told as
  `[slot, batch, damage]`; one from elsewhere is `hurt_remote()`, only on
  that batch's slime. Every copy takes every hit, so each slime dies on
  every screen; `my_slain` is the ones your blows finished. Damage is whole
  points (`hurt()` rounds, at least 1) so every copy subtracts the same.
- **Each slime goes for the nearest player** (`swarm.others`, the party as
  presence draws them, on the arena's floor). Only this game's player is
  hurt here - by the slimes on its own screen.
- **A game walking in mid-run** asks `need`; the leader sends `full`: its
  line and every slime (`export_alive()`, six numbers each, in parts of
  `PART_SLIMES`), and it `import_alive()`s them. It waits in the corridor
  for the run to end.
- **No way back in (0.97.1).** The owner: "no reentry the have to wait for
  other person to die but they should spawn by the chest". Until then the
  door was held open `DOOR_OPEN_SECONDS` (3) at each new stage for the late
  and the fallen; a friend who fell missed it and was teleported in. Now the
  door shuts at the start and stays shut until the run is over (the
  countdown's hold is unchanged).
- **A fall** wakes you by the chest (`wake_for()`), and the run goes on while
  anybody says they are in (`me`). The corridor heals nobody - a heal the
  game gives itself is what the server's healing check takes back. The HUD
  says "out - waiting by the chest while N fight on" (`party_text()`).
- **Over when nobody is in**: "The party lasted ... · N yours" on every
  screen. `START_GRACE` (2 s) after a start or a change of leader, before
  anybody has had time to say they are in.
- **A new leader** (the old one left) takes the run where it stands
  (`take_over()`, from the run's own frame, before anything is judged):
  `rebuild_free()` and on.
- **Elites and bosses are shared** (`RUN_MARK`, `run_extra`): numbered and
  sent by monstersync.gd like any monster, `get_enemy_id()` "" so no
  ordinary kill (since 0.93.4 they pay into the chest - "The Endless's
  chest"), `net_props()` carries the mark (and a notice the size of the
  arena) to every copy. **Nothing in a party's arena is booked** - its lead
  says `"b": 0`, and `Presence.books()` and `server_health()` are false
  there, so the leader's game counts their health as before 0.87.0.
- **Scaling** (`party_crowd()` x1.5/2/2.5, `party_health()` x1.2/1.4/1.6,
  `party_elites()` +1/2/3, `party_boss()` x1.75/2.5/3.25 for 2/3/4 - the
  plan's table, to tune by playing). `players` is fixed at the start and
  only grows. Touch damage does not scale.
- **What it adds on the wire**: one "en" a game every `TICK_SECONDS` (0.2):
  a game already sends ten states, ten attack pictures and ten monster
  messages a second, against the server's 40.

`_test_the_party_run()`: three games in one tree, each on a stand-in link
that passes "en" as the server does (JSON and back). Played with two games
against the local server (zz/partyrun.gd).

### Feel each land, and more elites (0.93.3)

The owner, 28 Oct: "we need to spawn more elites in as time progresses also
we need to really feel each elements effect", then "soaked needs to change to
defense reduction, freeze needs to actually freeze player with an effect like
players color simulates being frozen i think dark should be healing halved
and 2x damage", and for wind "a 3 animation of earth spike however each one of
those ticks should push player back and damage so player gets hit 3 times if
stuck in the pathway". Part 1 of the Docs page "The Endless: loot, elites,
elements and the record"; the loot and the record are parts 2 and 3.

- **The effects changed** (`statuseffects.gd`, so the bosses' too): soaked is
  `defence_scale()` 0.5 on the defence tier's share and the armour's
  (`player.gd damage_taken()`), and no longer stops a sprint; frozen is
  `FROZEN_SECONDS` 1.0, `can_attack()` false (`_poll_attack_pressed()` and the
  healer's held beam ask `effects_let_attack()`), the sprite stopped on its
  frame (`effects_still_sprite()`, in both walks) and tinted `TINTS[FROZEN]`,
  past white in blue; wither is `WITHER_SECONDS` 2.0 with `damage_scale()` 2
  on every hit. The clearable rules otherwise hold (40% slow floor, nothing
  holds twice in a row, nothing over 3 s).
- **The swarm's touch carries the land's effect** (`swarm.gd touch_effect`,
  set each stage from `endlessrun.gd touch_effect_for()`), on a touch that
  hurts, at most once every `EFFECT_GAP` (1.5 s). None in wind.
- **Wind's spike paths** (`src/world/endless/spikepath.gd`, built in code, the
  spike door's own three pictures from art/doors): in a wind stage, one near
  this game's player every `SPIKE_GAP` (3.5 s; the first `SPIKE_FIRST` in),
  `raise_spikes()`: up to `SPIKE_COUNT` spikes at a random angle, from
  `SPIKE_LEAD` behind the player, passing within `SPIKE_MISS`, cut at the
  arena's edge. A faint warning (`WARN_SECONDS`), then down, half and up, each
  a tick that shoves along the path (the effects' SHOVE) and hits for
  `stage_touch()` x `SPIKE_HIT` as wind - stay in it and all three land. Each
  game raises its own for its own player; nothing is sent.
- **The land shows**: an added wash of its colour over the arena
  (`floor_wash`, a ColorRect at `WASH_Z` -9, `FLOOR_WASH` 0.12, eased in and
  out) - the underground floor is too dark for a multiplied tint - and the
  stage banner's second line (`endlesshud.gd banner_line`, `LAND_FELT`).
- **More elites**: a wave every `elite_gap()` (32 - 2 x stage s, never under
  15) of `elites_at()` (1 + stage/2) plus the party's; never more than
  `elites_alive_cap()` alive (40, +10 each other player), a wave waiting while
  the arena is full. About 24 a minute at stage 10 alone, 8 before.

`_test_feel_each_land()`; testrunner_7's effect checks hold the changed three.

### The Endless's chest: elites and bosses pay into it, loot only (0.93.4)

The owner, 28 Oct: "the goal is to acquire gold so every elite and boss has
chance for drops from the table", and of XP: "Loot only". Part 2 of the Docs
page "The Endless: loot, elites, elements and the record".

- **A run's elite or boss reports to the chest, not the kill route.**
  `BaseEnemy._die()`: a monster with `run_extra` (endlessrun.gd `RUN_MARK`)
  still says "" to `get_enemy_id()`, so no ordinary kill, and calls
  `Combat.report_endless_kill(enemy_data.enemy_id, ...)`: `POST
  /api/minigames/kill` through the same `kill_post` seam. The server rolls
  the monster's own table - gold, gear, materials, its pet and mythic odds,
  no XP - into this character's chest. The answer's `used` goes to every node
  in `endless_chest` (`note_win()`); a mythic is `celebrate_mythic()`, a pet
  and a full chest are said. In a party, the game whose player hit it reports
  (`_should_report_kill()`), as in the Field.
- **The chest** (`src/world/endless/endlesschest.gd`, made by the run's
  `_ready()` at `chest_spot`, in the corridor beside the ladder) is the bank
  chest's picture (its frames borrowed from bankchest.tscn) with how many
  cells hold something over the lid. Interact asks `GET /api/loot/chest` and
  opens the loot window on it; again is Take all. It answers the window as a
  bag does (`get_bag_id()` "chest:endless:<slot>", `get_contents()` by
  position, `set_contents()`, `notify_panel_closed()`, `despawn_now()` - here
  the lid shuts) plus `panel_cells`, `panel_columns`, `panel_title`.
- **The loot window sizes itself** (lootbaginventory.gd `_cells`,
  `_columns`, `resize_grid()`): a chest is 36 cells, six wide, "Your chest";
  a bag is nine, three wide, "Loot Bag". Takes go to `/api/loot/take` with
  the chest's id, which the server reads as the chest.
- **Kept until your next Go** (the server empties it then). Leave on the
  Minigames card with loot in the chest asks twice (`_leave_armed`,
  `chest_count` seam): "Your chest holds N. Leave it and your next Go empties
  it."
- **The server holds kills to the run's schedule**: `EndlessRun.schedule()`
  - each stage's wave gap and size at `PARTY_MOST` players, the most elites
  alive, the bosses' rhythm, which scenes it sends - written into
  gamedata.json's `"endless"` by exportgamedata.gd (`_export_endless()`,
  scene names to enemy ids, the dark boss is `boss`). **Change a wave, the
  gap, the cap alive or a land's monsters: re-export and copy gamedata.json
  to the API**, or the server holds kills to the old run.

`_test_endless_chest()`: gamedata.json against `schedule()`, a run's elite
posting to the chest route (and an ordinary one not), the chest's read and
count, the window on it, Take all by its id, a bag after it, an empty chest,
Leave asking twice, and the run placing it.

### The Endless keeps your loot, and far attacks hit the swarm (0.94.1)

The owner, 28 Oct: "i tossed down my mythic weapon as warrior would hit
enemies then later it stopped hitting enemies also i died wen back into the
minigame to find no loot need to make sure it pots player by chest after
death and has an arrow saying grab loot from chest".

- **Stand-ins where an attack lands** (swarm.gd). The swarm's `PROXIES` (96)
  stood on the slimes nearest the player, so once a stage's crowd passed 96
  the Double Axe spinning 170 px out cut nothing. Anything a player's attack
  leaves on the floor joins `FOCUS_GROUP` ("swarm_focus") with
  `swarm_reach()` - spinningaxe.gd, dynamite.gd, meteor.gd,
  burningcrater.gd, spelltargetcircle.gd - and `FOCUS_PROXIES` (96; 160 since 0.96.0) more
  stand-ins take the slimes within that reach plus `FOCUS_MARGIN` (24, for
  one in flight). One slime never has two stand-ins (a blow would land
  twice); another player's picture of an attack (`cosmetic`) is no focus.
  **A new weapon that lands away from the player joins the group too.**
- **The axe remembers a slime, not a stand-in** (swarmproxy.gd
  `pass_key()`): a stand-in moves on to another slime, and by its own id the
  next one went uncut on that pass.
- **Nothing in the Endless kills** (endlessrun.gd `knock_out()`). Only a blow
  in a run was caught, and a fall left a burn on: once the run was over its
  next tick on 1 health was a real death - to town, and the next Go empties
  the chest. Now a lethal blow anywhere on the map, in any state, wakes you
  on 1 health, and every effect is cleared (`clear_all()`).
- **You wake by the chest**: `wake_spot` is where Go brings you (768, 1290),
  in the chest's reach; a party's fallen at `WAKE_SPOTS` round it.
- **"Grab your loot"** (endlesschest.gd `beckon`): with loot in it, its lid
  shut and you in the corridor (`corridor`, set by the run), a gold arrow
  bobs over the chest, drawn as the map's arrow is.
- **The ladder asks once** (ladder.gd `held_back()`, the "ladder_guard"
  group): with loot in the chest, the first step says so and stays; the
  next goes. More loot, and it asks again. **Since 0.176.4 it asks every
  time, on a card** - the owner walked up it by accident at stage 18 with
  his loot still in the chest: "lets just add the confirmation to the
  ladder so player cant leave on accident". Every step holds the player
  and puts up "Leave the Endless?" (`src/ui/minigames/leaveprompt.gd`,
  just over the bar - the top holds the Endless's line and the middle the
  Start panel, up again after every run), with "Your chest holds N - your
  next Go empties it." when it does. Only its Leave button makes the trip
  (`ladder.gd leave()`); Stay, or stepping off the ladder, takes it down.
  Its buttons take no keys, so the interact key pressed at the chest
  beside the ladder can never say Leave. `_test_the_ladder_asks_first()`
  (testrunner_14).

`_test_far_attacks_hit_the_swarm()` and `_test_a_fall_wakes_you_by_the_chest()`,
in testrunner_9.gd (part 8 passed 250 KB).

### The horde reaches a player at the back wall (0.94.2)

The owner, 28 Oct: "enemies stop moving on top side of map in minigame". A
player's origin is 13 px over its feet, so against the Endless's back wall a
warrior stands at y 22 - over the swarm's floor (`arena_rect` starts at 34,
6 px clear of the wall's foot). The swarm chased only a player inside its
floor, so there the whole crowd stood still and touched nobody, the run did
not count the player in (a party's run could end), and new slimes were born
beside them. Measured in the map: slimes 0.3 px in 4 s, none touching;
after, they came 65 px and three touched.

- **swarm.gd**: `on_floor()` - within `FLOOR_SLACK` (16) of the floor and
  not in the corridor - says whether a player is chased, and the crowd goes
  for, and touches, `floor_point()`, the nearest point a slime may stand on
  (`EDGE`, 6 px in). The party's others the same.
- **endlessrun.gd**: `on_floor()` for `my_in` and the spawn's avoid points;
  `in_arena()` (the floor itself) still places wind's spikes.

`_test_the_horde_reaches_the_back_wall()` (testrunner_9).

### The swarm keeps off the walls, and the wave cuts it all (0.96.0)

The owner, 28 Oct: "in minigame slimes are going behind walls and warriors
projectile is not slicing through all enemies". Pictured before and after
(the commit folder's endless_walls_before_after.png).

- **A slime's picture is wider than its feet** - 17 px left of them, 15
  right, and up to 42 px above (a hop). The swarm is drawn at `DRAW_Z` -1,
  under every wall, so held `EDGE` (6) from a side wall half its body was
  under the wall, and beside the corridor the same; and since 0.94.2 the
  crowd presses to the back wall, where its top row was under the wall's
  face (and showed through its gaps).
- **Sides and corridor: held clear.** `SIDE_EDGE` (18) from the side walls
  in the step and in `floor_point()`, and the `keep_out` rects grown by
  `HELD_OUT_SIDES` (16) at their sides when a slime is pushed out of them.
  A player against those walls is still the crowd's: it chases and touches
  `floor_point()`.
- **The back wall: drawn in front of it.** `draw_in_front_of(wall_foot)`
  (endlessrun.gd, `arena_rect.position.y - BACK_WALL_GAP`) makes a second
  MultiMesh, `_front`, at a pixel past the wall's foot, z 0, and turns on
  the swarm node's `y_sort_enabled` so it sorts with the world: after the
  wall, before anybody standing south of it. `_write_buffer()` sends the
  slimes whose feet are within `PICTURE_TOP` (42) of the wall's foot - the
  first of the back-to-front order - to `_front` (`_front_buffer`, y less
  `_front_y`), the rest to `_mesh` as before. Both meshes come from
  `_make_mesh()`, interpolation off on both.
- **The wave cut nothing past the crowd round the player.** The swarm's
  `PROXIES` (96) stand on the slimes nearest the player; a slash wave flying
  past them met slimes with no stand-in. It joins `swarm_focus` now with a
  `swarm_reach()` to its box's far corner, as the axe does; so does every
  orb (bladeorb.gd, `RADIUS`). `FOCUS_PROXIES` is 160, and the slimes round
  the attacks are found through CELL squares (`_focus_shares()`) instead of
  asking every slime about every attack - a warrior's waves and orbs are
  dozens at once.
- **Once each, by the slime.** The wave and the orbs remembered what they
  struck by instance id, and a stand-in moves on to another slime: the next
  one it stood on went uncut. `Targets.hit_key()` is the slime's
  `pass_key()` for a stand-in and the instance id for a monster - the wave's
  `_hit_targets`, an orb's `_ignore_id` and `cast_hits`, a finisher's
  burst. And the wave cuts what is in its box every tick
  (`get_overlapping_areas()`), not only what comes in: a stand-in moved
  onto a new slime inside the box never comes in again.

`_test_the_swarm_keeps_off_the_walls()` (testrunner_9): with the wave's
`swarm_focus` taken out it cut 0 of 30 slimes past the crowd; with it, 30.

### Faster each stage, and a crowd round you is deadly (0.96.0)

The owner: "slimes need a speed buff as things progress", then "make sure
more then 3 slimes are attacking the player when surrounded stopping in a
crowd should be deadly".

- **`stage_speed()`** (endlessrun.gd) is `SPEED_START` 50 + `SPEED_STEP` 6
  a stage, held at `SPEED_MOST` 175 from stage 21: 56 at the first, 110 at
  the tenth. It was 50 + 3, held at 95 - slower than any class walks (140
  to 200), so a player could always walk off. Now past the healer's walk
  from stage 16, the tank's from 19, the mage's from 20; never the
  warrior's walk, nor any sprint (x1.5).
- **At the player a slime stops** (swarm.gd, the step): within `TOUCH` its
  steering is not carried over (`steer` 1, not `STEER`). At a late stage's
  stride (8.75 px a step) the carried velocity slid it through the player
  and back - to 2.4 px in the test, with the fix 11.
- **Every slime within `BITE` (26 px) bites** - both ranks round you - up
  to `TOUCH_MOST` (16; it was 5, and only those within `TOUCH`, 14 px,
  counted). Measured round a still player in a crowd of 300 (zz/crowdcount):
  4 or 5 bit before; 17 at speed 110, 18 at 175 now. Walking a circle at
  150 px/s, 0 to 2. Each bite is `stage_touch()`, the whole halved as every
  hit on a player is (`HIT_TAKEN`): at stage 1, 16 biting is 40 a half
  second before armour. `_touching` is still the count's name.

`_test_slimes_speed_up()` (testrunner_9).

### Four players and 5,000 slimes, two-thirds the size (0.148.0)

The owner: "we have to update the entire minigame make it faster and capable
of having 4 players attacking with 5000 slimes i think that would be a massive
showcase", then "i was thinking it would be more realistic if we made the
slimes a bit smaller also", and of the sizes pictured, "two thirds". The plan
is the Docs page "The Endless: 4 players vs 5,000 slimes".

- **5,000 on a computer** (swarm.gd `MOST`, was 3,000): a game alone reaches
  it at stage 18 (3,000 was stage 14), a party sooner. A phone, and any
  party with one, still holds `PHONE_CROWD` (1,000).
- **Two-thirds the size** (`DRAW_SCALE` 2/3: at the game's 3x zoom an art
  pixel is two screen pixels, still whole), and every spacing with it:
  `CELL` 16, `ROOM` 10, `TOUCH` 10, `EDGE` 4, `SIDE_EDGE` 12,
  `HELD_OUT_SIDES` 11, `PICTURE_TOP` 28, `BITE` 17, and a stand-in's
  `HURT_RADIUS` 7 (swarmproxy.gd). The suite's spacing checks scale by
  `DRAW_SCALE` where they named pixels.
- **THE STEP IN PARTS.** With four players spread over the arena nearly
  every slime is near one, and a step of 5,000 was 21 ms in one frame - the
  worst frame of every game. `_begin_step()` counts the crowd (the grid, the
  near hash, `_make_room()`, the corridor's rects), `_move_some()` moves a
  part a frame, `_end_step()` closes it, and the buffer is written once at
  the end. Parts: `floori(STEP / delta)`, at most `CHUNKS_MOST` (3) - so 60
  a second is three parts and 30 a second (a phone) the whole step in one,
  and the crowd never slows. A frame that falls behind finishes the step at
  once. The walk is drawn from the last write (`_since_write`), not from
  `_step_left`. `_step()` is still the whole step at once, for the suite and
  the benches. **Parts and whole are the same to the bit** - checked with
  the sway clock stopped (`_SWARM_CLOCK`), since the sway reads real time.
- **A hit's key** (swarmproxy.gd `pass_key()`): `KEY_SLOTS` 8,192 a batch,
  more than `MOST`. At 4,096, slot 4,100 of one batch and slot 4 of the next
  had one key, and a swing cut only one of them.
- **The server first.** presence.py dropped a hit on any slot from 4,096
  up (`RUN_SLOTS`); it is 8,192 (the API's CLAUDE.md). A 0.148.0 game
  against an older server loses every hit past slot 4,095, and those
  slimes live on in the other games.
- **Measured** (zz/party4bench.gd: four games in one tree, a party of four
  circling and swinging at 5,000, container, headless): 5.2-5.4 ms a frame
  each, worst 12-14 ms (it was 26-35 with the step in one frame); the
  leader sends 5.2 KB/s and each other game 1.8 KB/s; 392 slain a second;
  at most 25 hits waiting to go; about 53 slots alive on one screen and not
  another at any moment, hits in flight. Sending hits packed was planned and
  left: the wire is not the cost.
- `_test_five_thousand_smaller_slimes()` (testrunner_11).

### Under budget, and still the horde: see-through spikes, a busy computer holds the crowd (0.149.0)

The owner, playing 0.148.0: "character is behind wall" - a boss's spikes
standing round his warrior at stage 17 (4,572 slimes, 47 fps, drawing 13.2
ms and scripts 8.3 ms a frame) - then "lets do what we can to keep my game
under budget and still have this devastating power". Outside boss fights 5,000
held 86-100 fps on his PC.

- **Spikes in front of you are see-through** (spikefx.gd, SEE-THROUGH IN
  FRONT OF YOU). A spike lower on the screen than the player's feet is drawn
  over them, so a carpet of them was a wall. A spike that erupts is stood
  (`stand()`, from bossprojectile.gd `_erupt()`), and the container, once a
  frame for all of them, eases one that covers this game's player
  (`covers()`: in front of `PLAYER_FEET`, its 40 x 44 px picture over
  `PLAYER_BOX`) to `SEE_THROUGH` (0.35) at `FADE_RATE`, and back to whole
  when clear. Only the picture; the hit is unchanged. A spike still has no
  `_process`. `see_for` is the suite's player.
- **hearth_warm.gdshader keeps a fade.** It set COLOR from the texture alone,
  so the spikes' modulate did nothing - the first try faded on paper and not
  on screen. It multiplies the incoming alpha now; the colour of modulate is
  still ignored (the firepit's reason for the shader). The firepit and the
  cooking screen's fire share it; neither fades on purpose.
- **A busy computer holds the crowd** (endlessrun.gd, A BUSY COMPUTER HOLDS
  THE CROWD). Each game times its own frames by the clock (`note_frame()` -
  not the frame's delta, which a test steps in pretend seconds), eased by
  `FRAME_EASE`, each at most `FRAME_MOST`. Over `PerfOverlay.budget_ms()`
  (16.7 ms on a computer, the cap's under 60 on a phone) by `BUSY_OVER`
  (1.1) for `BUSY_AFTER` (2 s) it is `busy`; within `CALM_OVER` (1.05) for
  `CALM_AFTER` (3 s), not. While `held_for_busy()` the crowd is not refilled:
  slimes slain are not replaced, none is taken away, and it fills again when
  the frames are back. So it settles where the computer draws on time; a fast
  one still reaches 5,000. In a party, the fourth number of "me" (any_busy(),
  endlessparty.gd) holds everybody's, as the phone's third does; a game from
  before says three. Not counted while `Settings.held_reason()` is set (the
  background, rest, idle). Elites and bosses are not held. The HUD adds
  "crowd held (slow frames)" while it holds back slimes the stage would bring.
- **Not done, measured:** making 51 spikes is about 2 ms in the container
  (zz/spikebench), so a reserve of spikes would save little; the 20 ms frames
  he saw when they appear are drawing. Most of his ~21 ms "nothing marked"
  hitches looked like V-Sync doubling a frame that ran a little over 10 ms at
  ~100 Hz - Options > V-Sync > Adaptive is the test, his to run.
- `_test_see_through_spikes_and_a_busy_computer()` (testrunner_11).

### The Endless's lag tests: slimes, health, numbers, spikes (0.150.0)

The owner, after 0.149.0: "test and fix what you need to". His boss fight
drew 13 ms a frame, and the readout cannot time the graphics card (the
Compatibility renderer), so the next fix is chosen by his PC, not guessed.
Four more of the GM panel's lag tests (lagtests.gd), on a second row under
the first (`laggridtwo`, a spacer the head's width, `LAG_TESTS_TWO`; the
panel is 366 of its 370):

- **Slimes** (`hide_slimes`): swarm.gd joins `LagTests.GROUP` and
  `show_tests()` hides `_mesh` and `_front`.
- **Health** (`hide_health`): `BaseEnemy._paint_bar_shown()` shows no bar
  (its numbers are on it); `apply()` repaints every monster in "enemies".
- **Numbers** (`hide_numbers`): `FloatingLabel.show_number()` hides the
  number it starts; `show_text()` (a level-up) is unchanged.
- **Spikes** (`hide_spikes`): bossprojectile.gd `_erupt()` leaves the
  sprite hidden; spikefx.gd `show_tests()` sets the standing ones.

Drawing only, as the others: everything still moves, hits and dies. The
strip and the readout's title name them ("slimes off"). How to use it: a
boss fight in the Endless with the readout up, one at a time, and watch
"drawing" and the hitches. `_test_the_endless_lag_tests()` (testrunner_11).

**And the Descent's "flaky" fall check, found** (testrunner_9,
`_test_the_descent()`): it picks the first boon offered, which is random,
and when that was Second Wind the fall rightly left the player standing
(`knock_out()`), so the check failed now and then since 0.146.0. It spends
Second Wind first (`Boons.wind_used`); Second Wind has its own check.

### The crowd's room, in parts too (0.150.1)

The owner's lag tests (0.150.0) settled the drawing: health bars and damage
numbers about 1 ms together, the spikes and the 5,000 slimes almost nothing
(drawing 4.1-4.7 ms whichever was hidden). What was left was scripts: hitches
of 18-24 ms, several in a row at stage 15-16 with the crowd pressed round
him. zz/packbench.gd found it - swarm.gd `_make_room()`, the step's opening
pass, done in one frame whatever the parts: 3,263 of 3,672 slimes within
`ROOM_REACH` of a still player (two-thirds the size since 0.148.0, so more
fit), 11.5 ms a step and 19 at worst in the container.

- **ROOM IN PARTS TOO** (swarm.gd): `_begin_step()` keeps where each near one
  stands (`_snap_x`, `_snap_y`), and `_move_some()` calls `_make_room(to)`,
  which works out the room of the near ones below slot `to` not yet done
  (`_room_done`, down `_near`, which is in slot order) - from the kept
  places, so the numbers are the same as all at once (the suite's
  same-to-the-bit checks hold it). The opening frame: 11.5 -> 1.6 ms; the
  work is the same, spread over the parts.
- **`CHUNKS_MOST` is 5** (was 3): at 100 a second a step is five parts, at
  60 three, at 30 one - as many as fit in one STEP, never slower.
- `_test_five_thousand_smaller_slimes()`: the room is worked out a part at a
  time (84 of 261 after the first of three).

### The Endless's chest waits for the server's count (0.159.0)

The owner chose to close most of E-22 (the API's SECURITY_NOTES): the server
books the Endless now, as it books the Field, and with its
`ELUSION_ENDLESS_RECEIPTS` on, a chest kill is paid only against its own
count of that fight.

- **What the game sees**: the Endless's lead says `"b": 1` now, so
  `Presence.books()` and `server_health()` are true there - the leader sends
  its world even alone, its own hits inside, and in a party every game draws
  the server's count of the elites and bosses, exactly as in the Field.
  Their record already carried the run's mark (`"rx": 1`, net_props()),
  which is how the server accounts for monsters no map holds.
- **The chest waits** (combat.gd `report_endless_kill()`): a 202 is "not
  yet", posted again as `report_kill()` does (RECEIPT_WAIT_SECONDS); given
  up on, said at most once a minute (`CHEST_UNSEEN_SAY_MSEC`) - elites fall
  by the dozen. Nothing changes with the setting off: the server never
  answers 202 then.
- **Build 8** (`Api.BUILD`, `Combat.ENDLESS_RECEIPT_BUILD`): a build-7 game
  is told to update once the setting is on. The owner sets "Old versions
  must update" to 8 first (the API's DEPLOY.md, "The Endless's receipts").
- `_test_the_chest_waits_for_its_receipt()` (testrunner_12; sabotage-caught:
  the wait taken out).

### Slimes merge in a party, marbles and all (0.190.0)

The owner, of the marbled slimes in party runs: "lets get it all done
improve and upgrade as needed". Until now a party's swarm never merged (the
games' copies could not agree on one), so marbling showed alone. **Server
first**: the API's presence.py passes the new keys ("rm" in its welcome).
- **The leader decides** (swarm.gd SLIMES MERGE IN A PARTY): its copy finds
  merges as alone (`merge_decides`) and logs each - keeper, its batch,
  taken, its batch (`take_merge_log()`). The party sends them each tick as
  "mg" (endlessparty.gd, at most MERGES_MOST numbers, 256 merges; in the
  first message, before the batches, since a merge frees a slot a batch may
  fill). The others never find merges: `apply_merges()` makes the leader's,
  its keeper keeping whatever this copy holds (`merge_slimes(a, b, true)`);
  one already gone here goes quietly (`_gone_quietly()`).
- **What is told is what was taken**: `hurt()` takes and tells the blow
  times its worth (`int(size_x)`), capped at HIT_MOST in a party; before, it
  told the bare blow and the other copies took less off a big slime.
- **A blow on its way for a slime merged away** goes on to its keeper
  (`_went_into`, FORWARD_SECONDS 3, `alive_as()`), on every copy.
- **The leader's word on its big slimes** ("bg", `big_truths()` /
  `apply_truths()`): every BIG_EVERY (0.5 s) those changed, all every
  BIG_ALL_EVERY (3 s) and after a "need" - slot, batch, held, health, one's
  health, land, and each land's count (TRUTH_HEAD 7, then pairs). A hit and
  a merge can cross on the wire (a blow killing a small one on one copy
  just before the merge reaches it), and this brings any copy back. Not
  taken for a slime this game's player struck within TRUTH_HOLD (0.6 s) if
  it would grow or heal it - that blow has not reached the leader yet.
  `_hit_at` starts at -NEVER_STRUCK: a new copy's clock starts at 0, and a
  late arrival took every word as "just struck" and refused it. A slime a
  copy no longer has is not brought back.
- **Who merges as one** (endlessparty.gd `shares_merges()`): a server that
  says "rm" (Presence.run_merges()) and every other game here saying it
  does - the sixth number of its "me". One from before, or not heard from
  yet, and nobody merges (endlessrun.gd `_merge_as_party()`, each frame of a
  run; a big one already made stays). start() turns merging on for a party
  that merges as one.
- **A late arrival** gets every slime plain in "full" (six numbers, as
  before), then the big ones' word, all of them.
- Measured in the sandbox: 3,000 slimes born at once made 2,238 merges in
  their first second, 440 in the next, then few; a run's crowd comes in at
  a rate.
- Tests: `_test_slimes_merge_in_a_party()` (testrunner_14: two games, then a
  third, on stand-in links - the merges, a blow on a big one, a blow and a
  merge crossing, the word bringing a copy back and held off after its own
  blow, a late arrival's marbles, an old game or server stopping it;
  sabotage-caught: no forwarding, the bare blow told). `_test_slimes_merge()`
  now checks the party rule instead of "never in a party".

### The slimes come to the door too (0.189.2)

The owner: "lets fix the arena". Since 0.189.1 a player pushed up against
the Endless's shut door from inside counts as in the run - but the swarm
kept its own rule: the corridor's rect (from its walls' top, in front of the
door) was off its floor, so in that strip nothing chased or bit them.
- swarm.gd `door_line` (the run sets it to `door_foot()`, endlessrun.gd
  _ready()): `on_floor()` counts a player in the corridor's rect but short
  of the door as on the floor, and `floor_point()` puts their point in front
  of the rect (its top - EDGE), where a slime may stand - within BITE of
  the front rank. A swarm with no door_line (-INF, the suite's) keeps the
  old rule.
- Checked in `_test_the_endless_door_is_the_line()` (testrunner_14).

### The Endless door is the line; Repair mends every wall; the Descent asks once and says its bars; no landing in the black (0.189.1)

The owner: "team mate died in slimes and while i was still in it he walked
through the door and the map reset" (with a video), then "yes lets fix
those", and "instead of repair lowest wall in mages stand i need to make it
repair all walls".
- **What happened**: his partner had fallen; he stood pressed to the shut
  door from inside. corridor_rect starts at the corridor walls' top (y 998,
  for the swarm's keep_out) but the door's slab is at y 1014-1030 and a
  player's origin is its feet, 8 px under its body - so pressed to it he
  stood at about y 1022, "in the corridor". The leader counted nobody in and
  ended the run at once; his partner then walked through and the new
  countdown cleared the arena.
- **The door is the line** (endlessrun.gd `on_floor()`, `door_foot()`): a
  player is out only past the run door's origin (y 1030). corridor_rect is
  unchanged for the swarm and the chest's arrow.
- **A wait before the end** (`over_for_nobody()`, NOBODY_IN_SECONDS 2.0): a
  party run ends only after nobody has been in for 2 s; anybody in puts the
  wait back. The leader's own fall with nobody else in (knock_out()) still
  ends it at once.
- **A late joiner's door shuts** (follow_line(), RUNNING): a game that came
  in part-way never saw the countdown's "held" go 1 to 0, so its door stayed
  open. Now `_set_door(false)` locks it: one who walks in late waits for the
  next run (0.97.1).
- **Noticed, fixed in 0.189.2**: the slimes ignored that strip by the door.
- **Mage's Stand Repair** (magestand.gd `_repair()`): the gate and every
  stretch short of its most mended PATCH_SHARE (30%) each, every breach
  rebuilt (it was only the weakest). Card: "Mends every wall 30%".
- Tests: `_test_repair_mends_every_wall()`,
  `_test_the_endless_door_is_the_line()` (testrunner_14);
  `_test_the_party_run()` (testrunner_8) now checks the run is still on
  0.5 s after the last fall and over after NOBODY_IN_SECONDS.
- **The Descent asks Ready on the way in only** (descentrun.gd _lobby(),
  _end_run()); the owner: "at the end of the decent party menu popped up".
  The Endless (0.176.4) and the Forge (0.176.6) were fixed before; the
  Descent still put gate_open back to false after every run.
- **Ward and Fury explained** (the owner: "we need a explanation for fury and
  ward my player friend had no idea about it"): descentboons.gd WARD_WORDS
  and FURY_WORDS, two new rows on the Ready panel (READY_KEYS "Ward",
  "Fury"; it still fits 1280 x 720), and the same line under the bars while
  the mouse is on one (descenthud.gd bar_help, bar_help_for()). Not a
  tooltip: a control that shows one takes the click, and a click there is
  an attack - the rows stay MOUSE_FILTER_IGNORE and the mouse's place is
  read each paint().
- `_test_the_descent_asks_once_and_says_its_bars()` (testrunner_14).
- **No landing in the black** (safespot.gd `_on_ground_tiles()`); the
  owner: "i teleported to player and i ended up in the black". Town has no
  navmesh, so SafeSpot asked only the walls - and past the map's edge there
  are none. With no navmesh, a spot must now be on the area's "ground"
  layer and not its "water" one (the area: the body's nearest ancestor with
  a "ground" TileMapLayer), as gmspawner.gd on_floor() since 0.173.1. Town's
  spawn, bank, teleporter, smithy and shop all stand on ground, none on
  water. Covers Go to (Presence._try_meet()), Bring here and every arriving
  teleport.
- characterhud.gd's arriving teleport runs SafeSpot only when it lands in
  this area: the body stands in the area it is leaving, so another area's
  spot was judged by this one's map. Another area's spot is taken as given.
- `_test_no_landing_in_the_black()` (testrunner_14, its own SubViewport so
  no other test's navigation or walls are in it).

### Marbled slimes (0.184.0)

The owner, of the colours mock-up (scratchpad mergevid/colors.py, the
"Marbled mixes" he chose): "lets just add the look it also declutters
slimes". Only the look - a slime still bites as the stage's land (he chose
not to have old slimes keep their land's touch: "cost went up a lot
already").

- **A merged slime counts its lands** (swarm.gd, MARBLED SLIMES): `_mix`
  holds how many of each of `LANDS` (the seven, Element's order) are inside
  each slot, and `mixed` says it holds more than one. `merge_slimes()` calls
  `_mix_in()` - two of one land stay plain (nothing kept); an element that is
  no land leaves the old rule, the bigger one's colour. `_shed()` calls
  `_mix_out()`: each land keeps its share of what is left (the largest
  parts left over made whole first), the pops thrown off are the lands
  lost, and a slime down to one land is plain again in that colour.
  `_place()` makes every newborn plain.
- **What the shader is told**: `encode_mix()` - the `MIX_SHOWN` (4) lands
  it holds most of (ties to the first in LANDS), each at least a sixteenth -
  as two whole numbers: COLOR.b, 1 + a bit a land x 16 + the first cut;
  CUSTOM.w, -(1 + the second cut x 16 + the third), in place of the hue.
  Both are under 2,049 because **the web build's renderer keeps a
  MultiMesh's colour and custom data as half floats** - checked by drawing
  in the container with opengl3: every slime showed only its own lands.
  `_write_buffer()` writes COLOR.b for every slime every write (0 for a
  plain one), since an instance draws a different slime each write.
  `decode_mix()` reads the numbers back the way the shader does, for the suite.
- **The shader** (swarm.gdshader `marble_hue()`): smooth noise on the art's
  own pixels (`NOISE_CELL` 2.33 px across, swaying `SWAY`), offset by the
  slime's phase, and `NOISE_Q` - where that noise's values fall in
  sixteenths, measured - so a land's share of the noise is its share of the
  body; each pixel takes its land's hue from `land_hues` (set by swarm.gd
  from Element's hues). A plain slime takes the old path. In a party slimes
  do not merge yet, so marbling shows alone.

`_test_marbled_slimes()` (testrunner_14; sabotage-caught: the buffer not
clearing COLOR.b for a plain slime, lands not counted on a merge). Film:
outputs marble184/ (stages 7-9, dark, light and wind).

### Slimes meet, the lava pushes them, the big ones are heavy (0.183.0)

The owner: "slimes need to merge faster", "i find that alot of them hop
around and are unable to merge", "large slimes were wondering around", and
"we might want to push enemies with the lava also". swarm.gd's constants
say each rule.

- **Why they did not merge** (zz/gatherbench.gd, stage 8, alone): 865 of
  the 1,100 on the map were newborns still resting `MERGE_FIRST` (6 s); with
  that cut, about 450 rested ones hopped about, each some 28 px from the
  nearest - past the CELL (24 px) that pairs them.
- **Rest less**: `MERGE_FIRST` 6 -> 1 s, `MERGE_REST` 1.5 -> 0.5 s.
- **They meet** (`_begin_step()`): a rested slime that owns its CELL also
  looks at its `MEET_CELL` (32 px) square (`_meet_stamp`, `_meet_owner`,
  sized `_mw` x `_mh` with the arena) - an owner already there makes a
  pair, else it becomes the owner.
- **A stronger magnet**: `PULL_REACH_BASE` 8 -> 24 px, `PULL_BASE` 0.1 ->
  0.25 of a stride.
- Measured at 16 s (stage 8): singles 1,028 -> 323, bodies
  on the map 1,142 -> 542.
- **The big ones are heavy**: a big one was shoved by the little ones round
  it as hard as they shove each other (a cell's crowd, its spread and the
  room near the player), so in a crush it went where they pushed it. Each
  of those is divided by its size (`heavy`, `weight`): a 20x moves a
  twentieth as much. Walked round in a circle, the big ones' heading at the
  player went from below zero to 0.82-1.0.
- **The lava pushes them** (as the tide does): the Fire boss's lava
  (firearena.gd, `LAVA_GROUP`; `_find_lava()` each step reads every arena's
  `lava`, room and `dry()`) carries a slime it reaches to the dry ground's
  edge, within `LAVA_PACK` (12 px) of it (`lava_shore()`, `out_of_lava()`,
  in `_move_some()` after the tide); one born in it comes up there. Not
  where the Earth boss's box holds it back (`in_lava()`). Elites and bosses
  walk on.

`_test_slimes_meet_and_the_lava()` (testrunner_14; sabotage-caught: no
meeting, lava pushing nothing, the big ones not heavy) and the magnet test's
new numbers.

### The crowd waiting shows nothing (0.180.0)

The owner: "when i spawn enemies from gm panel they all have health bars
etc", and "the goal is optmize if i add enemies into an area there should be
[no] change in the way monsters function everything is made for cost so a
lot can happen at once". A GM spawn notices from 900 px, so every one is
after him at once; only `FIGHT_SEATS` (64) fight and the rest wait their turn
(WAITERS WALK IN, 0.179.0) - and every waiter wore a full health bar, a red
aim ring and a dashed detection circle.

- **A waiter at full health shows no bar** (baseenemy.gd
  `_paint_bar_shown()`: `hp < max_hp or (engaged and not waiting_turn)`),
  and **no waiter shows either ring** (threatring.gd `refresh()`).
- **`waiting_turn` is a setter now** (THE CROWD WAITING SHOWS NOTHING): it
  repaints the bar and has the ring look again the tick it changes, so a seat
  or a wound brings them back at once.
- **Only what is drawn changes**; the brains are as they were. Normal play
  never has more than 64 after one player, so only GM spawns and the stress
  test look different.
- **Measured** (zz/waitbench.gd under xvfb, software drawing, the Testing
  Ground, 450 poison slimes spawned round a god-mode warrior holding attack -
  814 after their splits, 64 fighting): bars shown 814 -> 78 (the fighters
  and the hurt), rings 814 -> 65; draw calls 1,517 -> 742 median (p95 1,851
  -> 1,070); the frame 467 -> 308 ms median in software drawing; physics
  unchanged (13.6 -> 13.5 ms). Pictured in waiters_before_after.png.

`_test_the_waiting_crowd_shows_nothing()` (testrunner_14).

### Waiters walk in (the same 0.179.0)

The owner, spawning hundreds into the Testing Ground from the GM panel: "if i
spawn in more enemies through testing they just stand there" - his readout,
446 monsters, 68 fighting, 370 waiting their turn. Since 0.76.0 (SEATS) only
`FIGHT_SEATS` (64) fight a player at once and the rest waited WHERE THEY
APPEARED, so a spawn round you left a ring of statues with a gap before the
fight.

- **A waiter walks to a place of its own** (baseenemy.gd `_wait_turn()`,
  WAITERS WALK IN): on its own side of its target, `WAIT_RING_IN` (20) past
  the fighters' outer ring plus up to `WAIT_RING_DEEP` (140) by its id
  (`wait_place()`, `_wait_share()`), so the crowd stands round the fight, not
  in a pile. `WAIT_WALK` (0.8) of its speed, a plain step a tick
  (`_wait_drift()` between its think beats, in baseenemy.gd's brain and
  bushmage.gd's) - no steering, no sliding - kept on the floor by
  `clamp_to_navigation()` on its beat. Only ever in: one nearer than its
  place stands. Seats are as before; the nearest take the free ones.
- **No resting slide while it waits.** With it, hundreds standing close
  doubled the physics (zz/waitbench.gd, the Testing Ground, 450 poison
  slimes, the warrior still: 8.7 ms a tick before, 16.7 walked in with the
  slide, 8.3 without). Holding attack it is about 5 ms more a tick in the
  container (11.7 -> 16.8): the warrior's blows now reach far more of them.

`_test_waiters_walk_in()` (testrunner_14); the 0.76.0 seat tests still pass.

### The magnet, and the tide pushes the slimes (0.179.0)

The owner, 4 Dec, after trying 0.177.0: "i also want slimes to converge no
matter what size it only grows when it hits the number slimes should have a
slight magnet pull that pulls other slimes into it the biggest slimes have
the biggest pull", and "water is not pushing enemies also". Alone only, as
merging is (swarm.gd `merging`).

- **Every merged slime pulls** (swarm.gd THE MAGNET): the slimes round it
  holding fewer, within `PULL_REACH_BASE` + `PULL_REACH` (8 + 12 px a size;
  24 + 12 since 0.183.0), by `PULL_BASE` + `PULL_GROW` (0.1 + 0.045 of a
  stride a size; 0.25 + 0.045), at most
  `PULL_MOST` (1): a slight nudge from a small one, nearly a whole step from
  a 20x 248 px off. `_build_pull()` makes a coarse map once a step
  (`PULL_CELL` 48 px squares, each the merged slime with the most inside
  that reaches it); `_move_some()` reads each slime's square.
- **Every merged slime takes in what touches it** (`_bigs` is every slime
  with 2 or more inside - it was 27 and up), whether it rests or not; what
  it takes must have rested, or be wet. The size still steps up only at
  the numbers (`size_for()`).
- **The tide** (the Water boss's, waterarena.gd, found by its group
  `TIDE_GROUP` each step, `_find_tides()`): coming in, every slime it
  reaches is carried to its front, within `TIDE_PACK` (14 px) past it
  (`tide_front()`) - never left in the wall of water; standing, a slime in
  it wades at `WADE` (0.55) of its step; one born in it floats up to its
  front (`_float_up()`, from `_place()`). A wet slime rests no longer, so a
  tide leaves bigger slimes behind. Elites and bosses are not carried.
- **Faster again**: the crowd gathers into fewer bodies (zz/endless4bench.gd,
  alone, frame medians): stage 15 4.6 -> 3.9 ms (1,588 bodies, the biggest
  3,919 after 20 s), stage 25 6.5 -> 5.6 ms (p99 10.8 -> 8.5; a 5,000 formed
  within the 20 s). In play: a boss forms fast at late stages - the pull is
  the knob.

`_test_the_magnet_and_the_tide()` (testrunner_14).

### Slimes merge in the Endless, alone (0.177.0)

The owner, 3 Dec, after the mock-up videos (scratchpad mergevid/): "slimes
merge into bigger ones", "x amount of x6 increases to the next one", "a
total of 5000 that merge into 1 then the merge will stop", "big ones will
count as 1 slime on the map so we can keep going", and of hits "it only get
smaller as players are attacking". Step 1 of the Endless deathmatch plan;
then party sync, leftovers keeping their land and marbling, the tide forcing
merges, the 5,000 boss, variations, hazards.

- **Two rested slimes in one CELL become one** (swarm.gd `_begin_step()`
  finds them - the first rested slime in a cell owns it this step
  (`_m_stamp`, `_m_owner`), the next is a pair, at most `MERGE_A_STEP` (64)
  pairs; `_merge_found()` then `merge_slimes()`). The one with more inside
  keeps its place, colour and batch; `held` (slimes inside) and `hp` add,
  `unit` (one slime's full health) is their average. A newborn rests
  `MERGE_FIRST` (6 s; 1 s since 0.183.0), every merge `MERGE_REST` (1.5 s;
  0.5). Nothing holds more
  than `MERGE_MOST` (5,000).
- **A big one takes in** (`_bigs`, `held` >= `BIG_TAKES` 27): rested owners of
  the cells within `BIG_REACH` (5 px) a size, as many a step as its size.
- **Sizes are whole** (`size_for()`, `MERGE_TIERS` / `MERGE_SIZES`): 3, 9, 27,
  81, 243, 729, 2,187 and 5,000 inside are 2, 3, 4, 6, 8, 12, 16 and 20 times
  a slime. `size_x` holds each one's. Drawn by the instance's scale in
  `_write_buffer()` (the step back divided by it - the shader adds it before
  the instance transform); a big one is never culled; once there has been one
  (`_had_big`) every write sends sizes, because an instance draws a
  different slime each write. **See-through over the player**: a big one
  whose body (`BODY_HALF`, `BODY_TOP`, `BODY_FOOT` a size) holds the player's
  point is drawn at `SEE_THROUGH` (0.45). The swarm is under every standing
  thing (z -1), so the player is never hidden - the slimes at their feet were.
- **Hit for its size** (`hurt()`): a blow is worth `size_x` times what was
  dealt **while merging is on**. Health is counted in slimes: `_shed()` keeps
  `ceil(hp / unit)`, the rest slain (and `my_slain` for your blow), the size
  drops with the count, and up to `SHED_POPS` (3) small dying slimes are
  thrown up beside it. Its death is every slime still in it.
- **It bites harder and further** (`_move_some()`): within `BITE` plus
  (size - 1) x `BIG_REACH` it counts 1 + (size - 1) x `BIG_TOUCH` (0.5)
  touches (still capped at `TOUCH_MOST`), and stops pressing that much
  further out. Its stand-in is chosen first (band 0 in `_place_proxies()`)
  and its hurtbox grows with it (swarmproxy.gd `set_size()`).
- **Alone only.** endlessrun.gd `start()` sets `swarm.merging = not
  shared()`, and `_timed_process()` turns it off when somebody comes in. A
  party's copies each move their own crowd, so a merge must be the leader's
  and told - the next step. With merging off a blow on a big one left from
  before is worth what was dealt, on every copy alike, so it dies on every
  screen at once. The Crowned's horde and the Testing Ground never merge.
- **Faster, not slower** - fewer bodies (zz/endless4bench.gd, container,
  headless, a warrior holding attack, frame medians): alone, stage 15 10.1 ->
  4.6 ms (3,672 on the map -> 1,849 holding 7,551), stage 25 12.8 -> 6.5 ms
  (5,000 -> 2,933 holding 18,704, the biggest 2,895); four players with it
  off, 12.8 ms as before. The run's spawn rate (`SPAWN_RATE` +
  `SPAWN_RATE_STEP` a stage) is now the pace of the whole horde: the crowd
  never fills while it merges, so it spawns all the time.
- **To watch in play**: late stages are tanky - a slime keeps every slime's
  health (stage 25, 2,837 each: a 2,895 holds about 8 million), and big ones
  chase onto the player and pile up there.

`_test_slimes_merge()` (testrunner_14).

