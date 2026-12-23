# Guide: minigames

Covers the Minigames card, highscores, Healer's Run, Mage's Stand, Forge, Cut the Cloth.
Search this file for a heading; do not read it whole.

<!-- The sections below are moved word for word from CLAUDE.md (0.194.5). -->

### Minigames: a button on the bar, the Endless once a day, a door one way in (0.93.3)

The owner: "we need to get rid of ladder and make this a button in hud that
says minigames this dungeon will have a 1 day wait timer for players"; the
day starts when you press Go; and "the door needs to be 1 way entry also".

- **The town square's ladder down is gone** (`endlessladder` and its
  ladderdown.tscn instance out of elusion.tscn). `_test_the_endless_run()`
  fails on anything in town that leads to endless.tscn.
- **Minigames is the bar's eighth button of nine**, between Social and Menu
  (`%minigamesbutton`; `NAV_BUTTON_NAMES`; the touch grid's `ITEMS` after
  the bar's own). It opens a card above it, right edges lined up
  (`src/ui/minigames/minigamescard.gd`, made by the HUD's `_ready()` with
  `MinigamesCard.attach(self)`; no class_name): the Endless, its line, and
  Ready / "Back in 13h 20m" / "Could not reach the server - try again." beside
  Go. It shuts and is shut like the dropdowns (`close_nav_menus()`,
  `_click_outside_nav_menus()`, `_on_minigames_pressed()`).
- **The day is the server's** (the API's `minigames/`): opening asks GET
  /api/minigames, Go asks POST /api/minigames/enter and only then travels
  (`GameState.next_spawn_id` "endless_entrance", `AreaRegistry.go_to`); a
  409 shows the server's `ready_in`, counted down while the card is open.
  The listing failing leaves Go pressable - the server decides at Go. Per
  account; the owner skips it. Seams for the suite: `list_request`,
  `enter_request`, `travel`, `area_now`.
- **Inside the Endless the button is Leave**, to town with no request - the
  door no longer lets anybody back to the corridor's ladder.
- **The door is one way** (`cryptdoor.gd one_way()`, switched on by
  endlessrun.gd `_one_way_door()`, deferred from `_ready()`): a StaticBody2D
  "oneway" with the gap's shape and Godot's `one_way_collision`, solid only
  to a body moving down onto it - in from the corridor, never back out of
  the arena, open or shut. Half way through and back is allowed. Layer 5
  (`ONE_WAY_LAYER` 16), which only a player's body looks for (mask 19), so
  shots and monsters pass as before. **It says so (0.176.4)** - the owner:
  "door opens still when inside the minigame i need it to say the door is
  locked is a 1 way thing". It lifted its planks for a player in the arena
  who then could not walk through, and locked it said nothing. Now from the
  arena (`far_side()`, by the feet - the body's own collision shape, since
  the origin is 13 px over them) it never opens and says "The door is
  locked - it only opens one way."; locked from the corridor it says "The
  door is locked."

`_test_minigames()`: the bar and the grid, the card on stand-in seams (Ready,
the wait, a dropdown and a click shutting it, Go's request and travel, a 409,
no answer, Leave), and a physics probe of the door (a 7 px circle up through
it, stopped coming back, half way and back allowed, a monster's body through).

### The Healer's Run: a shooter with the healer as the ship (0.98.0)

The owner, 31 Oct: "healer is constantly walking forward in a loop basically
add some upgrades drop some enemies and healer trys to avoid running into
enemies but can also kill them i was thinking power up like those old space
games", "players goal is to kill everything as quick as possible", "first
power up 2 bullets then 4 then 6 the 8", "make the path wider". The whole plan
is the commit folder's HEALER_RUN_PLAN.txt; this began as step 1 - the run, to
play and tune, the owner's alone and paying nothing. Since 0.99.0 it is
everyone's, three runs a day, and pays gold at Leave (below); the High scores
tab is still to come.

- **Its own world, over the screen.** `src/world/healerrun/healerrunscreen.gd`
  (a CanvasLayer at 90, opened by the card's second Go, **in town only** -
  elsewhere the card says "Play it from town.") holds a SubViewport of 640 x
  360 with a `World2D` of its own, drawn at whole multiples. The character
  waits in town, `PROCESS_MODE_DISABLED` until Leave. Keys are kept from the
  game behind it (`_input()`), Escape is Leave - twice while a run is on.
  Nothing reaches the area, its physics, the server or presence.
- **`healerrun.gd` is the run.** The monsters are pictures of the game's own
  (`look_of_scene()`: an instance never added, its frames and its land's
  recolour, `BaseEnemy.element_material`) moved by the script - not
  BaseEnemy, so no brains and no kill reports. Their bullets are the shared
  `BulletField`; her shots are packed arrays and one MultiMesh (both
  interpolation switches off, as the rule says).
- **The scene moves, not her.** Everything that fights is in screen space;
  only `terrain` scrolls, laid ahead and taken up behind (`_lay_terrain()`):
  the underground floor, the crypt's side walls every 58 px, and a section
  each `SECTION_LENGTH` (300) - a hall, a row of pillars, a colonnade, a
  crossing with one way through. A pillar's foot stops her
  (`_pushed_out()`); pushed off the bottom she loses a life. The path is
  480 of the 640 wide (`PATH_HALF` 240); beyond the walls is drawn black
  over everything, so monsters come in from behind them.
- **The run**: 5 stretches of 5 waves, each stretch a land (shuffled), then the
  last land's boss at the gate, then the goal marker ("GOAL - 1000 gold",
  two pillars and the gold arrow) - walking to it wins. (Since 0.100.0: 3
  tiers of 8, a boss each, up to 5000 - below.) A wave comes when the
  last is dead (`WAVE_GAP`) or when `wave_time()` is up, on top of what is
  left. Waves: a V, a sweep, mages (fans), slimes, arcs, snipers.
- **Her shots**: always firing, 1 then 2, 4, 6, 8 (`SHOT_STEPS`,
  `shot_offsets()`). **Lives**: 3, a potion one more to 5; one hit is one
  life, `BLINK_SECONDS` (2) untouchable, a shot step lost, the screen's
  bullets cleared. **Drops** from kills (`KINDS`' odds; the 25th kill with
  no power-up drops one, `POWER_PITY`).
- **The hidden rank** (`rank()`): the stretch plus her shot step less one a
  life lost, 0 to 10 - tougher monsters, faster bullets, more shots, bigger
  and quicker waves, a faster scroll. The screen shows it as "Danger".

**Tuned after the first play (0.98.1).** The owner: "phase 1 is good need more
power ups more enemies maybe a fire from behind the ground needs to move faster
as time progresses just a little at a time", and "when the mini game starts we
want the healer to be standing on a platform not walking in from the black".

- **She starts standing on a landing** (`_lay_landing()`): the floor laid to
  below the screen's bottom from the start (it began at the middle, so the
  bottom half was the dark), the crypt's wall behind her across the path
  (`LANDING_WIDTHS`, wallrun pieces and two pillars) and a candelabra either
  side; `idleup` until the run starts, and the path still until then.
- **The ground speeds up a little all the time**: `SCROLL_PER_SECOND` (0.1,
  so 6 px/s a minute) from `SCROLL_START` (28), plus rank, never past
  `SCROLL_MOST` (95). It was a step at each stretch.
- **More power-ups**: `KINDS`' odds about half again (a mage 45%), and
  `POWER_PITY` 12. **At eight shots a power-up is overcharge**: twice the
  rate of fire for `OVERCHARGE_SECONDS` (6); the screen says "Shots 8 -
  overcharge".
- **More monsters**: a V is 7 (to 11), a sweep 8, slimes 6, arcs 8, mages 3;
  and from the second stretch a wave may bring a second, half-size wave of
  another kind alongside (`BOTH_CHANCE` 0.3, +0.12 a stretch;
  `spawn_wave(kind, share)`, `_sized()`).
- **The fire behind her** (`_burn()`): from `FIRE_AFTER` (20 s) a wall of fire
  rises from the bottom of the screen at `FIRE_RISE` (0.25 px/s) to
  `FIRE_MOST` (64). Her hitbox in it costs a life and puts her above it. Drawn
  as an unshaded gradient glow (a `GradientTexture2D`, as the Endless washes
  its floor) and embers - a second BulletField that hits nothing. No new art.

**Gold, three runs a day, a laser, a meteor, a tutorial (0.99.0)** - and now
everyone's. The owner: "the enemies on the left and right do not sway far
enough into the map", "gold should be rewarded on the screen then moved to char
when hitting leave this minigame can be played 3 times a day", "we also need
more enemy formations i was thinking a tutorial screen also before char walks
and we can loot a meteor for a special weapon for the bosses", "just press
space to fire meteor will auto lock", "when hitting overcharge nothing happens
after lets add a laser". The server's half is the API's CLAUDE.md, "The
Healer's Run: three runs a day, its gold at Leave".

- **Three runs a day, from the card** (minigamescard.gd): Go asks the server
  (`POST /api/minigames/enter` with the slot) and opens the run with its id
  and what it pays (`open_run.call(run_id, pays)`); the listing says "Ready -
  N of 3 runs left today", or "Back in 2h" with no Go.
- **Gold on screen, paid at Leave** (healerrunscreen.gd): "Gold N" counts up
  (`run.gold_now()`, by the server's `pays`; `DEFAULT_PAYS` until then):
  each wave passed, the boss, the goal. Leave - or Again - finishes the run on
  the server (`_pay()`, `POST /api/minigames/finish` with waves, boss, goal),
  the run held still while it does; the purse in the answer is the
  character's (`set_gold()` on the waiting character) and the HUD says it.
  Not reached, the screen stays: "Your gold is waiting: Leave again to take
  it." Again pays, then asks for the day's next run (a 409 says when).
- **The tutorial**: the first run of a session opens on it, the healer standing
  on her landing behind it, the run not stepping (`set_process(false)`) until
  Start or Space (`begin()`).
- **The laser** replaces overcharge: at eight shots a power-up is
  `LASER_SECONDS` (6) of a beam straight up from her (`Beam`, drawn, added and
  unshaded), `LASER_DPS` (34) to everything within `LASER_HALF` of it
  (`_shine()`).
- **The meteor**: a mage or sniper drops one now and then (`METEOR_DROP` 5%),
  and one falls ahead of her at the gate. Space calls it (`fire_meteor()`):
  the meteor's own rock (art/maincharacter/meteor.png) falls on
  `meteor_target()` - the boss, or before the gate the toughest monster on
  screen - for `METEOR_BOSS_SHARE` (15%) of a boss or `METEOR_HIT` (30) round
  it. Up to `METEORS_MOST` (3) held; the screen says "Meteors N - Space".
- **The laser grows** (the owner: "now we need to add layers to the lasers
  add some color more upgrades should make you stronger"): every power-up past
  eight shots is a laser level, to `LASER_LEVELS` (5), kept for the run. Each
  adds a layer of colour (`LASER_COLOURS`: green, teal, blue, violet, gold;
  drawn mixed, not added - added, a strong laser's layers all came out
  white), width (`laser_half()`), damage (`laser_dps()`: x3 at five) and time
  (`laser_seconds()`); side beams from level 3, two pairs at 5
  (`side_beams()`, half the damage). A hit takes a laser level before a shot
  step, and the rank counts the levels.
- **Bullets over the laser** (the owner: "we need to make sure bullets are a
  layer to the lasers also we can add some red in the middle of the best
  laser"): the beam is drawn at `BEAM_Z` (10), under her shots (`SHOTS_Z`
  20) and the monsters' bullets (`BULLETS_Z` 21) - at 30 it hid every bullet
  in its column - and her shots keep firing beside it. At level 5 its middle
  is red (`LASER_HEART`). **Her shots never overlap it** (the owner: "bullets
  need to be an addition to laser the do not overlap"): while it is on, each
  shot starts past the beam's outer edge on its own side (`laser_edge()`,
  side beams included), so the eight streams run either side of it.
- **More of them, and a finish that fights back (0.99.1)** - the owner:
  "incredible we need more enemies finishing should be pretty challenging".
  Every wave brings a monster more each stretch on top of the rank's
  (`crowd()`); a second half-size wave comes alongside more often
  (`BOTH_CHANCE` 0.45, +0.15 a stretch), from stretch 4 sometimes a third
  (`THIRD_CHANCE`), and from stretch 4 four mages and four snipers; waves come
  sooner (`wave_time()`: 12 s less 0.6 a rank, never under 6). **The keeper
  has 2400 health before rank** (it was 260 - a full laser melted it in two
  seconds); every `BOSS_ADDS_SECONDS` (7) it calls a half-size wave
  (`BOSS_ADDS`), and under `ENRAGE_AT` (half) it is enraged: casts
  `ENRAGE_PACE` (0.65) as far apart, thicker rings, wider fans, adds sooner.
- **The laser balanced, drops caught from any side (0.99.2)** - the owner: "we
  need to balance out the lasers now also noticed when moving backwerds could
  not pick up the drop". `LASER_DPS` 24 rising `LASER_PER_LEVEL` (40%) a
  level, side beams `SIDE_BEAM_SHARE` (a third), `LASER_SECONDS` 5 plus one a
  level: a full laser and its side beams about 150 a second (it was about
  300). A drop within `MAGNET_REACH` (56) of her middle is drawn to her at
  `MAGNET_SPEED` (260) from whichever side, and picked up within
  `PICKUP_REACH` (20): one that had fallen past her could only be reached at
  the bottom of the screen, where she cannot go and the fire is.
- **Three tiers, a boss for each land, hits you can feel (0.100.0)** - the
  owner: "lets progress tiers after round 8 to the next difficulty diff boss
  and effects when hit" (a boss every 8 waves), then "up to 5000 gold for
  passing phase 2 the fire at the bottom gets a bit taller and upgrades push
  it back down". `TIERS` (3) of `WAVES_PER_TIER` (8), each in its land
  (`lands[tier]`) and ending with that land's boss (`_next_wave()` ->
  `_start_boss()`, `BOSS_HEALTH` 700 / 1300 / 2400 before rank). Beaten
  (`_boss_down()`), it bursts with everything on screen (counted, no drops),
  leaves a power-up and a potion, and the next tier starts in the next land;
  the third opens the way to the goal. `heat()` (two a tier, one more half
  way through) replaced the stretch in the rank, the crowd, the second and
  third waves and the potion odds, so a tier starts hotter than the last
  ended. The earlier bosses call their waves less often (`adds_gap()`).
  - **Each land's boss fights its own way**: every other cast, the first
    first, is its land's (`SIGNATURES`, `_signature()`, named in the
    banner): Fire rain (fireballs from above and an ember that lies
    burning), Frost volley (fans of freezing shots: `FREEZE_MARK` in a
    bullet's damage; one reaching her freezes her for `FREEZE_SECONDS` -
    no moving, no shooting, no laser, tinted `ICE_TINT` - instead of taking
    a life, then `FROST_PROOF` so it never chains; `_take_hits()`), Gale (a
    gust shoving her `GUST_PUSH` px/s sideways under crosswinds), Tide (rows
    of weaving drops, a gap in each), Rockfall (rocks marked on the floor,
    the first where she stands, landing in a ring of shards; `_rocks`),
    Pillars of light (columns marked, then burning; one on her; `_pillars`),
    Dark coils (orbs curling as they fly, BulletField's `turn`). The marks,
    the pillars and the wind's streaks are drawn by the inner class
    `Hazards`, unshaded, under her shots.
  - **Hits felt**, all code-drawn (`Burst`, a ring and sparks, added light
    under the bullets): every kill bursts in its land's colour, a struck
    boss sparks and shakes the screen a little (`BOSS_SHAKE`, at most every
    `BOSS_SHAKE_GAP`), harder for a meteor, a rock, a hit on her
    (`HURT_SHAKE`) and a boss down; a power-up, potion or meteor rings out
    from her and she shines. The shake moves the run's node about `_home`
    (where the screen put it), so nothing the run measures moves.
  - **The fire** rises `FIRE_RISE` a second plus `FIRE_RISE_PER_TIER` a
    tier, to `FIRE_MOST` (96; it was 64 and rose with the clock alone), and
    every power-up pushes it down `FIRE_PUSH`, eased (`_fire_push`).
  - **Gold** by the server's tiers table (the API's `healer_tier_pays()`,
    handed over as `pays.tiers` at Go; `RunScript.pays_from()`): 10 / 25 /
    100 a wave by tier, the bosses 120 / 300 / 1500, the goal 2000 - up to
    5000 a run, 700 of it by the second boss. Leave sends `bosses` (how many
    fell) instead of `boss`; **the server goes first**, as it pays an old
    game by the old table.
  - **God mode, the owner's** ("i need a godmode switch that only i can see
    on the screen for this mini game so i can test"): a switch under the
    gold (`god_switch`), shown only past `Api.GOD_MODE_MIN_ROLE` - the GM
    panel's own gate - and asked again when pressed (`may_be_god`, a seam).
    It is `GameState.god_mode` itself, so on here is on in the world too.
    With `run.god` on, `hurt()` takes nothing (a freezing shot still
    freezes); `god_used` marks the run, the gold line says it pays nothing,
    and Leave closes it on the server with nothing reached.
  `_test_each_keeper_fights_its_own_way()` (testrunner_9) drives every
  land's cast, the freeze and its thaw, the gust, the rocks and pillars
  costing a life, the order of casts, every effect, and god mode.
- **Arcs swing deep**: in at `ARC_IN` (165) turning at `ARC_TURN` (75), about
  165 px into the path (it was 43). **New formations**: a snake weaving down,
  a pincer from both top corners, a ring turning as it comes, a wall of
  slimes with one way through (`WAVE_KINDS`, ten).

- **Wilder, and 20,000 for the whole run (0.104.0)** - the owner: "fire needs
  to rise faster on part 3 of mini game and it keeps getting higher if no
  upgrades are taken", "we need more randomness in the game also i want elites
  to pop in also with their hit effects", "t3 needs to reward up to 20,000
  gold high stakes hi rewards".
  - **The last tier's fire** (`fire_rise()`, `fire_ceiling()`): twice as fast
    (`FIRE_LAST_PACE`), and the longer no power-up is taken (`_starved`) the
    faster (`FIRE_HUNGER`) and the higher it may climb (`FIRE_CLIMB` a second
    from `FIRE_MOST` to `FIRE_HIGHEST`, half the screen). A power-up pushes
    it `FIRE_LAST_PUSH` and starts both again; it only rises to its ceiling,
    so a lowered ceiling holds it. Its glow reaches at most 36 px above it.
  - **Elites** (`_elites_step()`, `mark_elite()`, `pop_elite()`): from the
    second tier, every `ELITE_GAP` (random; `ELITE_GAP_LAST` in the last) a
    ring closes on a spot up the path (`Hazards.marks`) and a mage or sniper
    of the land pops in with a flash and a jolt: `ELITE_SIZE` bigger,
    `ELITE_HEALTH` times the health, a glow and its health drawn by `Foe`
    itself, `wave` -1 so it never holds a wave. `_elite_move()`: it sways
    and casts its own attack, then a volley of its land's keeper cast
    (`_signature(..., fired)`), leaving after `ELITE_STAY`. Struck it sparks
    (`_strike()`, as a boss); down it bursts, jolts and always drops a
    power-up (a potion or meteor sometimes).
  - **Random events** (`start_event()`, `_events_step()`): from the third
    wave `EVENT_CHANCE` of the waves bring one of `EVENTS`, never two waves
    running - a meteor shower (rocks marked on the path, `SHOWER_GAP`), a
    power-up rain (three and a potion), a swarm (`spawn_wave("swarm")`), a
    treasure (kind "treasure": gold, zigzagging down, harmless; caught it
    spills `TREASURE_DROPS` power-ups) and darkness (a shader ColorRect at
    `DARK_Z`, under the hazards' marks, her shots and every bullet: only
    `DARK_REACH` round her is lit, for `DARK_SECONDS`).
  - **Mixed up**: never the same formation twice running (`_last_kind`), and
    every wave a random pace (0.85 to 1.2) and half the time mirrored
    (`_vary()`).
  - **Gold**: the server's table is 10 / 25 / 500 a wave by tier, bosses 120
    / 300 / 6000, the goal 9300 - 20,000 in all (`DEFAULT_PAYS` says the
    same until Go answers). The owner: "i doubt even 4 people will pass to
    the end it would take major focus".
  `_test_the_healers_run_gets_wilder()` (testrunner_9).

- **With the party (0.105.0)** - the owner: "make it to where you can join
  with your party", and of the gold: "each player". The plan is the commit
  folder's HEALER_RUN_PARTY_PLAN.txt.
  - **Where**: in a party (`Party.members`), with a server whose welcome says
    `"hr"` (`Presence.healer_rooms()`), the screen gives the run a party
    node (`healerparty.gd`) and hands presence over: `Presence.state_override`
    (`run.presence_state()`: area "healerrun", where her healer is) and
    `Presence.world_override` (`run.others`, where the party's characters
    are drawn, as RemotePlayers). The server seats "healerrun" a room per
    party, like the Endless. Closing gives presence back
    (`_let_presence_go()`); while overridden presence hears none of the
    world's monster messages.
  - **Ready, then a count of three** (the owner: "we need a ready for all
    players then a countdown and still have the option to leave incase some
    one goes afk", "noone starts ahead everyone starts at the same time"):
    the start panel lists who is in the room and who is ready (`roster()`);
    Start (and Space) is Ready / Not ready (`set_ready()`, said in "me").
    Everyone ready, the leader (the earliest in) counts `COUNTDOWN_SECONDS`
    in its line (started `COUNTING`, the tenths left); every screen counts
    from what it heard and begins at nought (`start_now`) - two games on one
    machine began 71 ms apart. Somebody not ready or new stops the count
    (`counting_stopped`) unless under `CANCEL_LATE` is left; the button is
    still while counting. A game that hears a run begun without having said
    Ready plays its own (`ALONE`), as one that comes late: joining half way
    would be paid for others' work. Alone in the room it is Start alone.
  - **The run of the day at the count**: with the party the card's Go opens
    the start panel without asking (`healer_party`, `open_lobby`; the screen's
    `enter_at_start`), and the screen asks `POST /api/minigames/enter` when
    the count begins (`counting_began`) or at Start alone (`_have_a_run()`).
    A no takes Ready back and is said on the panel; Leave before the count
    spends nothing; Again pays and goes back to the panel.
  - **One run on every screen**: the leader's decisions go through
    `_decide()` - alone they are made at once as before; with the party they
    are numbered events (`party.announce()`) that every game makes from the
    same seed, rank, tier, land and players (`apply_event()`). Each monster
    is named by (batch, slot) (`Foe.batch`, `Foe.slot`; batch = key x 2000 +
    event), every hit is sent (`tell_hit()`, whole points) and taken on
    every screen (`strike_remote()`), so monsters die everywhere. Followers
    follow the leader's line (`line()` / `follow_line()`): lands, waves
    passed, bosses, the fire (their power-ups push it, `pushes`); a keeper
    the leader felled falls here too. Bullets, drops and hazards are each
    screen's own; monsters aim at this screen's healer.
  - **Tougher for more**: `party_share()` - health +12% a player, keepers
    +35%, waves `PARTY_CROWD` (1) bigger a player (the owner: "monsters are
    already pretty tough need to lower the health increases"; it was 30%,
    75% and 2). An elite's health is reckoned when it is marked, from the
    event, so every screen's is the same (it was reckoned at the pop, from
    each screen's own rank).
  - **The board**: each "me" is [key, flags (`READY`, `DONE`, `OUT`),
    power-ups, lives, kills, gold], everyone's to everyone (presence.py's
    `RUN_ME_MOST` 8); the screen's `board` (top left, during and after)
    lists each player - lives, out or through, kills (`party.kills`, this
    player's killing blows), gold - and the party's gold added up
    (`party_gold()`).
  - **Inside the walls** (the owner: "make everything symetrical so nothing
    breaks out of the walls"): the side walls draw at `WALL_Z` (13), over
    monsters, the party and the beam, under the dark, hazards and shots; the
    V's middle is held so the whole V fits, the mages close up to fit, the
    wall of slimes is laid even with its way through between two and never
    at a wall, a swarm's drift never reaches a wall, pillar rows are even
    about the middle; every monster not `crossing` (sweep, arcs, pincer) is
    held `radius + 4` inside, and a crossing one shoots only inside
    `WALL_ROOM`.
  - **The owner's tuning** ("change those vales live in the game for fine
    tuning maybe under god mode"): Tuning under the screen's god switch (the
    same gate) opens sliders for `TUNE_ORDER` - health a player more, keeper
    health a player more, monsters a wave a player more, monster health, fire
    speed, time between elites, event chance - kept in
    `user://healerrun_tuning.cfg` (`tune_path`; the suite's is its own) and
    read by every run he plays alone or leads (`tuned()`). The four that make
    monsters ride in each event's head (`EVENT_HEAD` 13), the line's last
    number says the leader's are tuned; a tuned run (`tune_used`) pays
    nothing, like god mode. Mouse only: every key is the run's.
  - **Out of lives** with the party in: she watches (`ghost`); the leader
    ends the run when nobody is in (`everyone_out()`), and every screen
    with it. Each player pays their own run at Leave, by the party's waves
    and bosses; the goal only for those who walk to it.
  - Played with two games against a scratch server (zz/hrparty.gd): the
    same wave on both, each drawn on the other's screen.
  `_test_the_healers_run_with_a_party()` (testrunner_9): two games on
  stand-in links - the key and lands, Ready and the count (stopped, then
  both beginning together), the same wave, hits and kills across, the fire
  pushed, the waves counted, the keeper, watching, the board, the end, a
  latecomer alone, presence's override, the start panel.
  `_test_the_healers_run_is_fair()`: every wave inside the walls all the way
  down, the even formations, the walls' z, the tuning carried to another
  screen and paying nothing, Start alone and the count asking for the run,
  Again and Leave on the panel, the sliders, and the card's Go.
- **The critical beam and the meteor shield (0.106.0)** - the owner, with a
  picture of laser 5: "i want the two outer beams slightly outward towards
  the corners the red beam should be our critical beam also we should have a
  meteor shield ... preventing 1 hit of damage the next upgrade should
  increase the size of the red beam and get rid of some white beams", then
  "fade the white beams a tiny bit also and keep red strong".
  - **Seven laser levels** (`LASER_LEVELS`; the beam's layers stop at
    `BEAM_LAYERS` 5). From `CRIT_LEVEL` (5) the beam's middle is red and
    what stands in it takes `crit_mult()` times the beam (1.5, 2, 2.6),
    sparking red every `CRIT_SPARK_GAP`; `crit_heart()` is the red's share
    of the beam's half width (0.3, 0.55, 0.8), handed to the Beam as `red`
    (an inner class cannot call the run's statics).
  - **Side beams are [x, tilt]** (`side_beams()`): 3-4 the inner pair; 5 the
    inner pair and the outer pair leaning out `OUTER_TILT` (0.2 rad) toward
    the far corners; 6 the leaning pair only; 7 none. A leaning beam is hit
    by distance across it (`beam_across()`), drawn with
    `draw_set_transform()`. The white is drawn at `WHITE_FADE` (0.78); the
    red at full.
  - **The meteor shield**: a drop ("shield", an `Orbit` of three small
    meteors) from a mage or sniper (`SHIELD_DROP` 5%) or an elite
    (`ELITE_SHIELD` after its potion and meteor rolls). Picked up, three
    meteors circle her (`shield_orbit`, z `SHIELD_Z`); the next `hurt()`
    breaks it instead - no life, laser level or shot step - and she blinks
    `SHIELD_BLINK`. One at a time ("Shield up already").
  `_test_the_critical_beam_and_the_shield()` (testrunner_9): the lean (hit
  on it, not straight above), the crit in the red and the beam's own beside
  it, the levels past 5, the fade, the shield's pickup, hit and after.
- **The shield round her, and meteors on hand (0.107.0)** - the owner, with a
  picture of the shield round her head: "we need that shield to actually be
  around the character make it 5 meteors in that shield next we need to show
  3 meteors at the bottom right meteor can increase if looted but it should
  have a recharge so players can use it to knock down the bosses bit more".
  - **The shield**: `SHIELD_METEORS` 5 on a true circle ("i need that
    circle perfectly symetrical to the char": `SHIELD_SQUASH` 1,
    `SHIELD_REACH` 22) about the middle of her picture, `SHIELD_AT` (-1, -3)
    from where she stands - measured from her frames: halo, head and legs
    even about x -1 (the staff in her right hand is not), y -22 to 16
    (HITBOX_AT (0, -10) is her head). The ring is drawn where the meteors
    ride. Each meteor is drawn at an absolute z: 0 at the back of the ring
    (after the floor and monsters, before her - the orbit is made just
    before her), `SHIELD_Z` at the front. The suite reads the middle from
    her own frame, so a new picture of her that moves fails it.
  - **Meteors on hand**: a run starts with `METEORS_BASE` (3); a spent one
    comes back after `METEOR_RECHARGE` (30 s), one at a time, up to the
    base, while the run is on (`_recharge_meteors()`, `meteor_charge`); a
    looted one adds one, to `METEORS_MOST` (5). With a party a meteor takes
    `METEOR_BOSS_SHARE / players` of a keeper, so the party's together do
    what one player's do alone.
  - **The bottom right** (the screen's `meteor_box`, `paint_meteors()`): a
    meteor picture each (twice size, made from art/maincharacter/meteor.png
    in code), a `TextureProgressBar` filling clockwise as it recharges, dark
    when spent, over "Meteors - Space"; five when looted. The old top-left
    line says nothing now.

### The Forge: the tank's world, an island that floods slice by slice (0.119.0)

The owner, building a minigame for the tank ("the tank is a creator of
armor and lives in the depths of fire where he forges equipment"), then of
the mock-ups: "make the map like a disc make it bigger", "animated lava
should only be here the rest stale ... the lava is graphics heavy so i
need to use it wisely", "lava should fill like slices of pie preventing
lava from spilling into that tiny circle" (the tank's light), "enemies
spawn close and closer", "i need players to catch on fire and tanks gear
just turns a little red", "everyone dies but time can be added to set a
highscore", "open to any class but the tank benefits the most", then
"lets build it then decide more" and, of the tank's aura, "push back lava
only where he is standing to create safe walkways for the team". Step 1 of
the commit folder's FORGE_PLAN.txt: the owner's alone (`Api.is_owner`),
solo, pays nothing, no server change. Pictured (forge_0119.png).

- **Its own area** (`scene/forge.tscn`, written by `src/tools/buildforge.gd`
  - rebuilding it loses hand changes): the underground floor in a disc of
  `RADIUS` (960) round `CENTRE`, a lake `BAND` (192) wide round it, the anvil
  in the middle, its glow (`forgeglow`), the arrival `forge_entrance` just
  south, five lava falls (lavafall.png, group "forge_falls") pouring out of
  the dark into the lake's north edge, and a ring of solid quads past the
  lake (`lakewall`). In `AreaRegistry` and `data/gamedata.json` (no monsters
  placed; the API's copy can wait for the next export).
- **The island's numbers are the run's** (forgerun.gd THE MAP), and the
  builder preloads them - never the other way: src/tools/ is left out of
  every export.
- **The lake** (`lava`, z -11, its own TileSet): the town's lava tile
  (propsandterrain.png cell (0,5), nine frames at three a second, random
  starts) as source `BUBBLING`, its first frame still as `STILL`. It lies
  under the whole island too, so a slice floods by taking its floor away.
  `bubbles()` is the one rule, for the builder and every repaint: a cell
  bubbles when it can be seen and floor lies within `BUBBLE_REACH`. Built,
  348 of 4,060 cells bubble.
- **The run** (`forgerun.gd`, group "forge_run"): WAITING - stand at the
  anvil (`START_REACH`) for `START_HOLD`; COUNTDOWN; RUNNING - heat fills in
  `fill_seconds()` (40 s, a tenth quicker each flood, never under 18); from
  `WARN_AT` the next slice glows (`Marks`) and the falls pour twice as fast;
  full, the slice floods from the rim to the light over `FLOOD_SECONDS`
  (its floor cells furthest first, the front's lava repainted every
  `FRONT_REPAINT`). `ORDER` is opposite slices in turn. All eight gone is THE
  VOLCANO: everyone burns, harder each tick, until they fall.
- **The light the lava never enters**: `SAFE_TANK` (294 - playerlight.tscn's
  256 px glow at 2.3, halved) for a tank, `SAFE_OTHER` (210) for any other
  class; the anvil's glow is sized to it.
- **Fire**: in the lava anyone but the tank takes `LAVA_BURN` of their health
  a tick as fire through `take_damage()`, plus the effects' burn (its tint),
  and `Flames` are drawn on them while it lasts. The tank's sprite turns
  `TANK_RED` instead (`redness()`, more in the lava and with the heat). In the
  volcano the tank burns too.
- **The tank's walkways**: while his aura is on, the lava inside its ellipse
  (`aura_ellipse()`, read off the tank's own aura capsule) is island again -
  the floor's tiles laid back (`_cool()`) - for `WALK_LINGER` (3 s) after the
  ring moves on, then melts. `in_lava()` is false on one and no fire sprite
  steps out of one. The aura's mana is the cost.
- **Fire sprites** step out of the lava's edges (`edges()` /
  `edge_spot()`: an open slice's rim, a flooded slice's light rim, the sides
  where they meet, by length), so each flood brings them closer; more often
  and more of them each flood (`spawn_gap()`, `alive_cap()`,
  `spawn_count()`, `health_scale()`). The stress test's mark: no kill report,
  never shared, pay nothing.
- **Ice essence** (art/pack/materials/iceessence.png): one at a time, in an
  open slice that is not the next to flood, at least half the radius out;
  walked over, the heat drops `ESSENCE_COOL`. Lost if its slice floods.
- **A fall is not a death**: `Player._endless_catches_fall()` asks
  "forge_run" too; `knock_out()` - 1 health, effects cleared, beside the
  anvil, "The forge held 4:12 ..." and the island whole again (`_reset_map()`).
- **HUD** (`forgehud.gd`, layer 4): the plate (clock, slices, slain), the
  heat bar ("The volcano" at the end), banners, the essence's toast, the
  result and the run's best.
- **The card** (`minigamescard.gd`): a Forge row for the owner
  (`shows_forge`), any class: Go travels to "forge" / "forge_entrance";
  inside, Leave to town.
- **Open**: at the default zoom (3) the view is about 427 x 240, so from the
  anvil the light's rim (294 out) and the lava past it are off screen; zoom 1
  shows them. Whether the Forge sets the camera is the owner's call.

`_test_the_forge()` (testrunner_10). Watched fail with every cell bubbling,
the tank burning in the lava, the fall hook gone and the walkways off.

### A run's end takes what the monsters fired (0.119.2)

The owner: "issue when minigame ends bullets fly randomly". A run's end
freed its monsters at once and left everything they had in the air flying
on from nobody - measured in the Forge, 20 orbs and 5 shots at the end,
still about a quarter second later, and able to land on a player just woken
on 1 health. `BulletZone.clear_enemy_shots(from)` takes the zone's orbs
(`field.clear()`) and lobs (BulletLob children), and every node in the
projectiles and ground effects holding a monster's `HitSource` tag (an
arrow, a fire orb, a vine, a burning pool); a player's or a pet's shot has
no tag and stays. Called beside freeing the monsters: the Forge's
`end_run()`, the Endless's `_end_run()` (which now frees the elites and
bosses at once too, `_free_extras()` - the swarm still stands
`CLEAR_AFTER`) and `_clear_arena()`, and the Descent's `_clear_monsters()`
(every room's end as well). The Healer's Run already cleared its own field.
**A new minigame's end calls it too.** `_test_a_runs_end_takes_its_shots()`
(testrunner_10).

### The Dynamite held, and a tenth of the mana in the Forge (the same 0.119.2)

The owner: "need major reduction on dynamite cost on mp and click to hold i
think limiting the attack was a bad idea click to hold spam fire would be
nice for this mini game".

- **Held, it keeps throwing, everywhere** (tank.gd `touch_attack_repeats()`,
  true with the Dynamite out; `touch_attack_ready()`, the cooldown over and
  the mana for a throw, so a held button on an empty bar is quiet). 0.117.0
  left the tank out because attack is its aura's switch - that still never
  repeats. The pace is the cooldown's and each throw costs what it did, so
  nothing else changes.
- **In the Forge a throw costs `FORGE_DYNAMITE_SHARE` (a tenth)**, rounded
  up: 9 mana at level 22 where it is 82 - less than the bar refills between
  throws at the usual pace, so held it does not run dry. `in_the_forge()` asks
  for the run's group ("forge_run"), the whole island. The Forge pays nothing,
  so the cheaper throw is only felt there; the server's books bound the
  Dynamite by its cooldown, not its mana.

`_test_the_dynamite_held_and_cheap_in_the_forge()` (testrunner_10); the touch
pad's check (testrunner_3) holds the Dynamite repeating and the aura not.

### The Forge pays: once a day, a chest by the arrival, the best time kept (0.120.0)

The owner, 4 Nov, choosing all four of the Forge's next steps (FORGE_PLAN.txt
in the commit folder) - this is the first, "Rewards + daily wait". The
server's half is the API's CLAUDE.md, "The Forge: once a day ...".

- **Go asks the server** (minigamescard.gd `_on_forge_go()`, POST
  /api/minigames/enter `{game: "forge"}`): once a day, as the Endless; a 409
  is the wait ("Back in 13h 20m"), no answer is UNREACHABLE. The status says
  the best the server keeps ("Ready  ·  best 4:30", `best_text()`), from the
  listing's `best`. The tile is DAILY. Inside, Leave asks twice while the
  chest holds loot ("Leave anyway") - the next Go empties it. The row's dot
  (`note_wait()`) only for somebody the card shows the Forge to.
- **Every fire sprite slain pays its own loot into the chest**, no XP:
  forgerun.gd `_bring()` gives it `CHEST_META` ("chest_game" = "forge")
  beside the stress test's MARK, which still keeps it off every ordinary road
  (no /api/combat/kill, never shared or numbered). BaseEnemy._die() sends a
  monster with that meta to `Combat.report_endless_kill(id, killer, game)`
  (`game` new, "endless" by default).
- **The chest is the Endless's** (endlesschest.gd, its `game` and
  `empty_words` new), made by the run at `CHEST_SPOT`, beside the arrival in
  the light, and out of the anvil's START_REACH. Its "Grab your loot" arrow
  is for a player within `CHEST_BECKON` of the anvil while no run is on
  (`_process_chest()`). It asks the server nothing while signed out.
- **The schedule the server holds a kill to** is `forgerun.gd schedule()`,
  written into gamedata.json's `"forge"` by exportgamedata.gd
  (`_export_forge()`): a phase a flood at its fastest (the heat's fill with
  no essence, the spawn gap and count), the volcano believed
  `VOLCANO_BELIEVED` (60 s), 50 alive. **Change the spawns, the heat or the
  cap alive: re-export and copy gamedata.json to the API.**
- **A run's time goes to the server** at its end (`_send_time()`, POST
  /api/minigames/best, `best_post` the suite's seam; not under a second),
  which keeps the best; a new best is toasted, `server_best` kept.

`_test_the_forge_pays()` (testrunner_10): gamedata.json against schedule(),
the chest and its arrow, a sprite's marks and its report (watched fail with
the report taken out), the time sent, the card's Go, wait, best and Leave.
The old Forge card check now answers Go's request.

### The Forge's gear, its eruption, and rarer pets (0.121.0)

The owner's rules for the tank's world: "He wades lava longest. Every class
burns in lava, but each forged piece buys the tank about twice as much wading
time as anyone else", "He forges fastest. Anyone can work the anvil, but the
tank's swings count fully and other classes' count for less", "Fire bites him
less" (and "His light is the safe circle" - SAFE_TANK, there since 0.119.0;
the party half waits for party play). Then: "lets add the gear to make the
minigame funner no point in the fire damage at the end we need the screen to
start shaking and we can use the giant meteor impact to simulate the volcano
erupting", and of a pet out of the Forge, "one could farm lusions in these
events ... lets fix pets and mythics". forgerun.gd's header has all of it.

- **The hammer** (`_step_anvil()`): standing still (`STILL_SPEED`) within
  `FORGE_REACH` of the anvil holding the interact key (`hammer_override` is the
  suite's hand) forges the next of `PIECES` in `piece_seconds()` - 6 s for the
  tank, 12 for anyone else - a spark every `HAMMER_EVERY` (`Sparks`), a ring
  filling round the anvil (`Marks`). In-run only; cleared by `end_run()`.
- **Wading** (`_step_wading()`): each piece is `wade_each()` seconds in the
  lava - `WADE_TANK` 8, `WADE_OTHER` 4 - draining while you stand in it,
  back `WADE_REFILL` a second on the floor. Spent, **every class burns**,
  the tank too (he never did before); his aura's walkways still make floor.
- **Fire bites him less**: `hit_scale()`, asked by
  `Player.minigame_hit_scale()` inside `damage_taken()` - a tank's fire hits
  on the island land at `TANK_FIRE` (0.6); 1 for anything else, anywhere else.
- **The volcano erupts** (`_step_eruption()`): the old burn on everyone is
  gone. Rocks - the mage's meteor scene, cosmetic, `ERUPT_SCALE` (1.8) times
  as big, its delay set so it lands on time - each on a glowing circle
  (`Marks`) `ERUPT_WARN` (1.2 s) before it lands; `ERUPT_RADIUS` (79) is the
  meteor's own `HIT_RADIUS` at that scale, so what glows is what hits. A hit
  is `erupt_hit()` of your health as fire (0.5, +0.02 a rock fallen, then the
  game's half and your armour); half aimed at you (`ERUPT_AIMED`); the gap
  shrinks to `ERUPT_FASTEST` and a volley grows a rock every
  `ERUPT_MORE_EVERY` (15 s) - everyone falls. A fire blast where each lands.
- **The screen shakes**: `Player.shake_camera()` - a rumble every
  `RUMBLE_EVERY` from the last flood (`rumbling()`, `rumble_px()` growing to
  `RUMBLE_MOST`), and a jolt for an impact within `IMPACT_NEAR`.
- **The HUD's gear line** (forgehud.gd `gear_text()`): the key to hold, the
  piece being forged, or the armour and the wading time left.
- **Rarer pets and mythics** are the server's (the API's CLAUDE.md, the
  Forge's section): ten times rarer in the Forge, one pet a Go.

`_test_the_forge_gear_and_eruption()` (testrunner_10); `_test_the_forge()`'s
lava and volcano checks changed with the rules.

### Cut the Cloth, step 2: lands, saws, elites, the Plague Mother, pickups, gold (0.131.0)

The owner, of step 1's video: "looks good add the other stuff now" - the
list agreed before it was built. All in `clothrun.gd` (its header has the
whole of it) and `clothscreen.gd`; the numbers are constants at the top.

- **A land a round** (`land_of()`: light, wind, water, ice, earth, fire,
  dark, round again), each its parchment (`LOOKS`, and `_draw_land_rim()`:
  ice frost-bitten, fire burnt - the owner's "weathered, burnt parchment for
  volcanic areas, frost-bitten edges for tundra regions") and ONE effect
  (`LAND_RULES`, `_land_effects()`): light's flares dazzle slimes still
  (`FLARE_*`, a helping one); wind's gusts shove them, streaks first
  (`GUST_*`); water's wet patches halve the cut (`wet`, `WET_SLOW`); ice
  slides the shot - once cutting, let go and it goes on (`_last_step`);
  earth's rocks are cut-away cells (`rock`), counted as taken, and the slimes
  bounce off them; fire's fuse burns back along a line the shot has stood
  still on for `FUSE_AFTER` (`fuse`) and costs a life when it reaches the
  shot; dark leaves only a pool of light round the shot (`_dark`, a big soft
  hole moved with it) and the slimes' eyes.
- **The shot moves over everything cut away**, by the shortest way
  (`_astar`, an AStarGrid2D of the OWN cells, `_sync_astar()` on every
  close): step 1 rode the edge alone, so once the cloth split into islands
  it could not reach the others.
- **Slimes move by their colour** (`MOVES`): water bounces, ice glides
  faster, wind zigzags, earth hops, fire hunts the open line, light darts,
  dark fades. Fire is the water slime in fire's colours
  (`BaseEnemy.element_material`).
- **Edge saws** (`saws_for()`: 1 from round 2, 2 from 5, 3 from 8, 4 from
  14) ride the cut edge, started on the border's (never round a rock), and
  cost a life touching the shot while it is not cutting.
- **Elites** (`elites_for()`: from round 3, none on a boss's round), the
  slime 1.25 times the size: the hunter turns toward the open line or the
  shot; the splitter splits in two when a close takes `SPLIT_SHARE` of the
  cloth; the gnawer chews cut-away cells back into cloth where it bounces
  (`_gnaw()`: never the border, a rock, near the shot or mid-cut).
- **The Plague Mother** every `BOSS_EVERY` (5) rounds: 2.1 times the size,
  slow, spits a slime every `BROOD_SECONDS`; the round is cleared by sealing
  her into a piece of no more than `SEAL_SHARE` (20%) of the cloth
  (`boss_share`, the bar shows her piece).
- **Endless after round 10** ("Endless N"): 4% faster a round to 2x.
- **Pickups cut free** (`PICKUPS`): Swift (a faster cut), Ward (the next hit
  taken for you), Slow (slimes and saws at half speed), Life (rarely, to
  `LIVES_MOST` 5) - had when the cloth under one is cut away or the line
  crosses it. A hit leaves `GRACE_SECONDS` before the next. Nothing lasts
  past the run.
- **Gold and three runs a day** (the API's `cloth` game, its CLAUDE.md):
  the card's Go asks the server (POST /api/minigames/enter, game "cloth")
  and opens the screen on the run and its table (`pays`); the gold counts on
  screen (`gold_now()`, `gold_for_round()`: 100 ... 1,500 by round 10, 800
  an Endless round, 1,600 its bosses); Leave or Again finishes it (POST
  /api/minigames/finish with `rounds`). A run with no id is practice and
  says so. Still the owner's alone (`shows_cloth`); to open it to everyone,
  `_shows_cloth()` returns true and the TESTING tag goes.
- **The screen**: the round and land with its rule, the bar (her piece on a
  boss's round), the gold, up to five hearts, chips for Swift, Slow and Ward,
  a banner for each round and what happens.

`_test_cut_the_cloth_rounds()` (testrunner_10) holds the numbers, a saw on
the edge, each elite's trick, sealing the Mother, every land's effect, a
hop, every pickup and the Ward's grace, and the screen paying on the server
(the API's MG-15 the server's half; with the time check taken out it went
red twice).

### Cut the Cloth: the old map cut away from the slimes (0.130.0, step 1)

The owner, 5 Nov, of the old Qix/Xonix game he missed: "a simple slice the
map game", "cut an area smaller and if a enemy touches your line while
cutting you lose a life", "x amount of map gone is required to win", "no
characters", "no fruit ninja stuff this game is awesome because its simple
and a good time sink"; its story his own: "the town's first map maker drew
the world on enchanted parchment; a long time ago the slime plague was
stopped by cutting the land out from under it. The seal is failing and
someone has to cut the cloth." Then "build it". The sixth minigame, the
owner's alone while it is built (`shows_cloth`), played over the screen
from town like the Mage's Stand; it pays nothing and asks nothing of the
server.

- **The run** (`src/world/cloth/clothrun.gd`, no class_name) is a grid of
  COLS x ROWS (156 x 81) cells of 4 px: OPEN cloth, OWN cut away, LINE the
  cut in progress, a BORDER of OWN round it. The shot rides the EDGE (OWN
  cells touching cloth; `_mark_edges()`, `_edges`) at SAFE_SPEED; held, it
  leaves the edge and burns a LINE at CUT_SPEED; back on OWN the cut closes
  (`_close()`): the line and every piece of cloth no slime is on (a flood
  from each slime) are cut away. Let go mid-cut and the shot waits on its
  line. A slime on the open line, or on the shot while it cuts, costs a
  life (`lose_life()`: the line back to cloth, the shot back at `cut_from`).
  A slime that finds itself on cut-away cloth dissolves.
- **Rounds**: `target_for()` (75%, a point more a round, at most 85%),
  `slimes_for()` (3, more every couple of rounds, at most 7, cycling the
  six element slimes), `speed_for()` (5% faster a round, at most 1.6x).
  LIVES 3 for the run. `best` this run, `best_ever` this session.
- **The look**, all drawn in code but the slimes and the shot (the owner
  accepted the code-drawn cloth, "if its code lets do it ... make it look
  way more current"): linen with a weave, an old map's faded ink and a
  vignette; the dark under it with specks where it is cut, frayed hems
  with loose threads and the cloth's shadow; the open cut as the healer's
  dotted glowing trail ("i meant the trails"); the shot is the healer's
  own (turretprojectile.gd's pieces, its wisps); a cut piece dissolves cell
  by cell into green motes. The board is drawn again only when it changes,
  and a dissolve redraws it in steps (`DISSOLVE_STEP` 0.1 s), not every
  frame - a redraw is a pass over every cell.
- **The screen** (`clothscreen.gd`): the run's own World2D in a 640 x 360
  SubViewport, the character held still behind it, the words drawn in
  rounded pills (`_draw_hud()`, laid out for 1280 x 720 and scaled): the
  name, round and best; how much is cut against the round's mark; hearts.
  A start panel with the story and how to play; at the end how far you got
  with Again and Leave; Leave or Escape twice while a run is on.
- **The controls** (the owner: "on pc it should react like the ring around
  characters it just drags the belluet to the spot you mouse is", and a
  joystick on a phone): the mouse leads the shot (`aim`; it rides the edge
  to the edge cell nearest it, and cutting heads for it in a stair of cells)
  and its left button cuts; the move keys steer (`steer`) and Space cuts - a
  key takes over until the mouse moves again; on a phone the minigame stick
  steers and a finger held on SLICE cuts (`_slice_finger`, read in
  `_input`, so stick and SLICE are two touches). The click or Space that
  started the run is not a cut (`_wait_release`), and nor is a cut held
  through a lost life - let go and press again, or the shot, back on the
  edge, burns straight back in.
- **The card's tile** (minigamescard.gd `_paint_cloth()`): TESTING, ANY
  CLASS, Go from town (elsewhere "Play it from town."); its portrait is the
  healer's shot - `portrait_of()` takes a sprite's first animation when it
  has no facings.
- **Next steps, agreed**: built in 0.131.0 (the section above).

`_test_cut_the_cloth()` (testrunner_10): the rounds' numbers, a fresh
cloth, a cut that closes and takes the slime-free half (sabotaged: with the
flood ignoring slimes it took 100%), a slime on each side, waiting
mid-cut, a life lost on the line and on the shot, the run over, the mouse
riding the edge and cutting toward it, a round cleared and the next, the
screen's start, keys, mouse, results, Again and Leave, and the card's tile.

### The island is wiped: the volcano's heart (0.122.0)

The owner, of 0.121.0's rain: "amaing we need the giant impact to wipe the
field at the end the meteors were awesome", and "you know the field wipe on
mages minigame" - the Stand's star. The volcano now has an end of its own;
the rain's ramp still takes the unlucky sooner. forgerun.gd's header, THE
ISLAND IS WIPED.

- **`FINALE_AT` (45 s) into the volcano** - `FINALE_FALL` (3 s) before it -
  `_call_finale()`: "The volcano throws its heart!", `finale` "falling". The
  rain and the fire sprites stop (`RAIN_STOPS` before; `_step_spawns()`
  returns once `finale` is set); the rumble climbs to `FINALE_RUMBLE`.
- **Its shadow** grows out from the anvil (`finale_shadow()`, from
  `FINALE_SHADOW_FROM` to `FINALE_SHADOW` as `finale_done()` squared) - the
  island is wider than any view, so a shadow spread from its edge would only
  have darkened the screen.
- **The heart is drawn on the screen**, not in the world (forgehud.gd
  `heart`, `heart_at()`): the meteor's stone `HEART_SCALE` (7) times over and
  a trail of fire, from over the screen's top edge (`HEART_FROM`) onto the
  anvil where the camera has it. In the world it was out of view at the
  game's zoom for all but its last second.
- **Landing** (`_finale_lands()`): blasts on the anvil and on every fire
  sprite, which go with it paying nothing (`_clear_monsters()`), a white flash
  (`flash()`), the hardest jolt (`FINALE_SHAKE`), "The island is wiped!", and
  white rings racing out over an orange afterglow (`Wipe`, `Marks`).
- **`FINALE_HOLD` (1.6 s) later** `_finale_ends()`: `knock_out()` for the
  player still standing (god mode or not), the result "The volcano took the
  island at ...". `VOLCANO_BELIEVED` (60 s, the server's) still covers it.

`_test_the_forge_gear_and_eruption()` (testrunner_10), THE ISLAND IS WIPED.

### The giant meteor: a star a wave drops, claimed, called down (0.111.0)

The owner: "we need 1 giant meteor to wipe the whole field but i need to
think carefully about how it can be used because with 4 people might be
too op" (the plan's section 13, giant_meteor.png), then "i did not see
giant meteor pop up as i was playing is it rare?" - it had only been
planned - and "lets build it". Pictured (the commit folder's
star_0111.png). All in magestand.gd's THE STAR section.

- **Dropped by the wave, not by kills**: from `STAR_FROM` (4) each wave
  rolls `star_comes()` - `STAR_CHANCE` (1 in 4), and surely once
  `STAR_SURE` - 1 waves in a row dropped none. Never while one is about
  (dropping, lying, held or falling). Its own RNG (`_star_rng`, the seed
  plus 7919), so a seeded run's waves come as they did before it.
- **It falls `STAR_DROP_AFTER` (5 s) into the wave** onto a random spot
  of the field (`_drop_star()`), and lies there `STAR_LIFE` (10 s),
  glowing, blinking its last 3 s - the meteor art at 2.5 times, a gold
  glow under it and a ring over it: a mark for each hit it needs, lit as
  they land, and a thin ring closing on its time.
- **Claimed by meteors landed on it** (`_land()` -> `_strike_star()`,
  within the blast's reach plus `STAR_RADIUS`): `claim_hits(players)` -
  3 alone, 5, 6, 8 for four, so a party claims no faster than one alone.
  Unclaimed, it fades and its hits go.
- **Held, one for the party**, and called with `call_star()`: Q, or the
  screen's **Giant meteor** button (`star_button`, bottom right of the
  picture in the dark beside the field, glowing; "Giant meteor" on a
  phone), only in a wave. Its shadow spreads over the field `STAR_FALL`
  (2 s) round `STAR_CENTRE` while the stone comes down from the top
  right (`star_sky_at()`), then it lands (`_star_lands()`).
- **What it hits** is what was on the field at the call (`star_marked`):
  `star_hit()` - all of an ordinary monster, `STAR_ELITE_SHARE` (half)
  of an elite's health, `STAR_KEEPER_SHARE` (a fifth) of a keeper's
  (`Monster.rank`, "" until step 3 brings them). Inside the gate too.
  What walks in after the call lives. Bombers slain go up as ever.
- After: a scorched field, flames and the stone in its crater for
  `STAR_AFTERGLOW`, a white ring and a flash; "The field is wiped!".
- The plan's "its kills pay half embers" waits for embers (step 4).
- The start panel's sixth line tells of it (the keys' and a phone's).

`_test_the_giant_meteor()` (testrunner_9). Each rule was watched failing
when broken: 15 waves in a row without one, a meteor beside it claiming
it, the late one slain, an elite slain.

### Tap the screen to drop a meteor (0.110.3)

The owner, on a phone: "tap the screen to drop meteor". The Healer's
Run's meteors were Space, or a tap on their pictures bottom right.

- **A finger anywhere on the run** drops one on `meteor_target()`, as
  Space does: the screen's black `back` (under everything, full size, at
  the origin - so its touch is in the screen's units) hears it,
  `_on_field_touched()`. Not in the stick's dark left (`stick_zone()`,
  while the stick shows), not while the tutorial or results are up, and
  only a touch - a mouse click on the field does nothing. Buttons, the
  stick and the meteors take their own touches first.
- **One tap on the meteors was two meteors.** Godot makes a first
  finger's tap a mouse click as well (`DEVICE_ID_EMULATION`), and
  `_on_meteors_touched()` fired on both. It ignores the made click now.
- The phone tutorial says "Tap the screen to drop a meteor on the boss".

`_test_the_mages_stand()` (its Healer's Run part) holds it: watched
failing without it (no meteor from the field; 3 -> 1 from one tap on the
meteors).

### The minigames' stick is mounted and read as it lies; the mage keeps her side (0.110.2)

The owner, on a phone: "having rough time moving left and right with
healer on mobil", "need that analog stick more mounted also dragging it
out of a fixed are is not a good idea", and "i need to make sure mage
cannot walk across the bridge 2 people on left 2 on the right is the idea
assuming 4 person party". Pictured (the commit folder's
phone_0110_2.png).

- **Pushing harder went slower.** The stick's edge presses `sprint`
  (a run, in town - touchcontrols.gd `_latch_move()`), and in the
  Healer's Run sprint is focus (`FOCUS_SPEED` 70 against 150). Now
  `healerrun.gd _read_focus()` takes no sprint while a thumb holds the
  stick; on a phone a gentle push is the focus.
- **Read as it lies.** A thumb on a minigame's stick is read through
  `TouchControls.analog_move()`: nothing inside `STICK_DEAD`, then the
  further out the faster, all the way at `FULL_AT` (0.85) - not the
  8-way keys. `_read_steer()` in healerrun.gd and magestand.gd (its x)
  ask it while `TouchControls.stick_held`; keys as before otherwise.
- **Mounted** (touchpad.gd `Stick.mounted`, set by `minigame_stick()`):
  drawn always, where `lay_minigame_stick()` puts it -
  `mounted_at(zone, f)`: as big as the HUD's while it fits
  (`MOUNT_SHARE` of the zone's width), in the middle across,
  `MOUNT_LIFT` radii over the zone's foot; a thumb grabs it within
  `MOUNT_GRAB` radii, never outside the zone. A thumb moves the knob from
  where the stick stands and never the stick; past the rim the knob
  waits at the rim. No run tint, no tap on a name. The HUD's own stick
  is unchanged (lands under the thumb, follows it).
- **Off the field.** The Healer's Run's zone is `stick_zone()`: the dark
  left of the run, from the window's edge to the path's wall, under the
  words (`STICK_TOP`). It sat on the field's left before. Opposite the
  meteors, bottom right.
- **Words for a phone.** The run's tutorial (`TOUCH_LINES`: the stick, a
  gentle push, tap a meteor) and the Stand's (`HOW_TO_TOUCH`), Start
  without "(Space)" (`key_hint()`), "Tap one" under the Stand's cards -
  re-worded when touch turns on or off (`_word_for_touch()`).
- **Her side of the gate** (magestand.gd): she walked the whole top,
  over the gate's gap where there are no caps. `her_side` (-1, alone)
  and `walk_span()`: from the wall's end to `SIDE_INNER` (the pillar by
  the gate). `side_for(seat)` gives a party's seats their sides in turn
  - one each for two, two each for four - for when the party is built.

`_test_the_mages_stand()` holds it; each new check was watched failing
with the old code (focus at the edge 7 px against 15, the knob dragging
the stick, the mage crossing to 306).

### The minigames on a phone: a stick of their own (0.110.1)

The owner, on a phone: "no joystick on mobil believe we only need left
joystick", then "mobile minigames". A minigame's screen is a CanvasLayer
over the HUD with a black back that stops every touch, so the HUD's pad
never heard a thumb: nothing walked, and the Healer's Run's meteors were
Space alone.

- **touchpad.gd** `minigame_stick()` makes a `Stick` (the HUD's own, the
  coin knob), and `lay_minigame_stick(stick, on, zone, window, view)`
  shows it while touch is on, sized for a thumb as the pad's is
  (`thumb_scale()`); off, it lets go. It writes `TouchControls.stick`,
  which TouchControls turns into the move keys each physics tick - the
  keys both minigames already read. `drawn_rect(picture, view)` is where a
  minigame's picture is drawn (the Stand's `drawn_rect()` asks it).
- **The Mage's Stand**: the stick's zone is the dark left of the field,
  under the strip (`stick_zone()`), so a thumb never covers the field. A
  finger anywhere else on the field aims and casts while down
  (`_aim_finger`, `_aim_screen`, in `_input`, not consumed) - not on the
  stick, a button or a panel (`_on_controls()`). The mouse is not read
  while touch is on: one finger is a mouse to Godot, and the stick's own
  thumb would cast.
- **The Healer's Run**: the stick in the left share of the picture under
  its top fifth (`_lay_stick()`, the pad's own `STICK_ZONE_*`), and the
  meteors at the bottom right are tapped (`_on_meteors_touched()`; a click
  too), "Meteors - tap" while touch is on.
- `_test_the_mages_stand()`: the Stand's stick, aiming and casting with a
  finger, a thumb on the stick casting nothing, the stick walking her; the
  Healer's Run's stick and tappable meteors. Watched fail: every touch
  aiming, the meteors not tappable.

### The Mage's Stand: the wall breaks anywhere, and bombers (0.110.0)

The owner, after playing 0.109.0: "its not super fun enemies just run in a
line when door is broken focus fire at gate easy could survive days"; of
the wall breaking anywhere: "2 sounds great bombers sound cool too". Still
the owner's alone. (0.111.0 is to be elemental elites: wind leaps, dark
teleports, earth tough, water heals, light shields, ice unburnable, fire
hastens.)

- **The wall in stretches** (magestand.gd, THE WALL IN STRETCHES): either
  side of the gate, three - `STRETCH_EDGES` (39, 140, 241, 334.5 out),
  matching the face pieces exactly, each `WALL_MOST` (300).
  `stretches[i]` = {side, from, to, health, broken, pieces, rubble}, left
  0-2 from the gate out, right 3-5. `choose_target()`: the gate for
  `GATE_SHARE` (0.35), never for a bomber; else the stretch nearest where
  it came in, give or take 120 px. `send_to(m, target)` sets `m.target`
  and where along it it stops. Up to `WALL_HITTERS` (8) hit a stretch at
  once, at the gate's rate.
- **A breach** (`_breach()`): a stretch at nought - its face pieces
  hidden, two rubble piles (scene/crypt/rubble4) in the gap, the caps
  left over it for her to walk - and what goes for it runs through
  (`target_open()`, `_in_opening()`) for the portal. A bar on each struck
  stretch (`WallBars`, red under `GATE_LOW`).
- **Repair** (the patch card, renamed): mends the weakest of the gate and
  the stretches (`weakest()`, `_repair()`), rebuilding a breach
  (`_rebuild()`); offered while anything is short, always while anything
  is broken. "A breach to mend" / "Wall 40% now" / "Gate 70% now".
- **Bombers** (`KINDS["bomber"]`, the land's slime, a red ring and a lit
  fuse - `Fuse` - pulsing): `bomber_chance()` of each group from wave
  `BOMBERS_FROM` (4), 5% rising 1% a wave to 12%. At the wall
  (`_bomb_the_wall()`) it blows `BOMB_HIT` (120) off its stretch and is
  gone, no kill; slain on the way it blows up where it stands
  (`_blow_up()`), `BOMB_DAMAGE` to everything within `BOMB_REACH` -
  other bombers too.
- **Craters do not stack** (`_burn()`): a monster burns from one crater
  at a time - stacked on the gate they melted everything.
- `_test_the_mages_stand()`: craters do not stack; six stretches, the
  horde aimed at the gate and both sides, a bomber never the gate; a
  breach (faces down, rubble, attackers through to the portal, the gate
  untouched); Repair offered and rebuilding it; a bomber at the wall and
  one slain; when bombers come. Watched fail: craters stacking, everyone
  at the gate, a breach that leaves the face up.

### The Mage's Stand: upgrades every 3 waves, evolutions, a tidy screen (0.109.0)

The owner, of a mockup of an upgrade to pick between waves: "looks good
but we need to clean up ui and fix the missing squares by the gate", "we
also do not need godmode on this mode", "get rid of number 1 2 3 we only
want to see how many times been upgraded", "every 3 levels passed should
pull up upgrade menu", "gate should not auto recharge every round", and
from a list of ideas: evolutions, a reroll, warnings, calling a wave early.
Still the owner's alone.

- **The pick** (magestand.gd, THE PICK): after every `PICK_EVERY` (3)th
  wave held (`picks_due()`) the run waits in `State.PICK` (appended, so the
  other numbers hold) - the clock stopped, no casting - on `offers`: up to
  `PICK_COUNT` (3) different cards (`roll_offers()`): an evolution that is
  ready, and the patch while the gate is broken, always among them; the
  rest at random from the upgrades short of `UPGRADE_MOST` (5) (the patch
  while the gate is short). `pick(i)` raises `levels[id]`; other waves
  say "Wave 1 held - an upgrade after wave 3". Every number reads the
  levels: `cast_gap()`, `blast_reach()`, `blast_damage()`,
  `burn_seconds()`, `crit_chance()`, `double_chance()` (a second meteor
  within `DOUBLE_SPREAD`), `pull_chance()` (`_pull()`). They replace the
  plan's pickups.
- **Evolutions** (`EVOLUTIONS`, each `UPGRADES[id]["evolves"]` two ids):
  both at their most and the card is always offered until taken -
  Firestorm (blast + burn: `burn_reach()` and `burn_dps()` doubled),
  Meteor shower (crit + double: a critical drops `SHOWER_PIECES` small
  meteors, `drop_meteor(at, true)`, half as hard and wide), Comet (cast +
  power: every `COMET_EVERY`th cast `COMET_REACH` wide and `COMET_HIT`
  hard). Named in `EVOLVE_COLOUR` on the card, "Evolution" under it.
- **A reroll** (`rerolls`, `REROLLS_FIRST` 1 a run; `reroll()`), a button
  on the pick. **Calling early** (`can_call_early()`, `call_early()`):
  once a wave has all come in and some is still about, the next starts on
  top of it and brings a reroll; the picks due for every wave held in the
  batch still come, one after another (`picks_left`, "2 picks" on the
  title). The leaderboards' bonus for it comes with step 4.
- **The gate is not mended after a wave**: only the Gate patch
  (`_mend_gate(PATCH_SHARE)`), which rebuilds a broken one. Struck it
  shakes and flashes (`gate_struck`, `_shake_gate()`); under `GATE_LOW`
  (a quarter) its bar pulses red. An arrow over the top shows where the
  next group comes in (`next_x`, rolled ahead; `arrow_showing()`).
- **The screen** (magestandscreen.gd): the words were placed on the
  window, so a wide one left the slain, Best, Leave and the god switch out
  in the black beside the field. Now `frame` follows the drawn picture
  (`drawn_rect()`, `_fit_frame()`): one strip across the top - wave and
  land left, the gate's and portal's bars with their words inside, the
  clock and "Slain N   Best: N waves" right - Leave under it, and "Call
  wave N early" under the bars when it may be. The pick's cards show the
  name, what it does and "Upgraded 1 of 5" (or the gate now), no key
  numbers; a click (1, 2 and 3 still pick, unshown); Reroll beside "Click
  one".
- **The caps run to the gate's posts** (`GATE_HALF`, not 18 px further
  out): the crypt pillars either side are lower than the two cap rows, so
  from the pillars out left a notch above each.
- **No god mode** in the Stand: no switch, no `god`; Best counts every run.
- `_test_the_mages_stand()`: the caps from the posts; no pick at wave 1,
  one at wave 3; the wait and the clock; each card's numbers; nothing past
  its most; the gate left alone after a wave, the patch always offered
  when it is broken and rebuilding it; the shake and the low gate;
  evolutions, the shower and the comet; the reroll, calling early and two
  picks owed; the arrow; no god; the words inside the picture; the cards
  on screen and the 2 key. Watched fail: a pick every wave, the gate
  mended after a wave, the gate never struck.

### The Mage's Stand (0.108.0, step 2: the owner's alone)

The owner: "mage would use mythic weapon stand on a wall and protect the
portal from enemies going in", "we can use the door as the gate enemies
break it then run through to the portal enemies should flood in in waves
progressivly getting harder", "no gold in this one", "make field of view
longer", "there will be no limit on meteors the goal will be to spam them",
"the door need to be slightly transparent". The plan, the steps and the
mockups are the commit folder's MAGES_STAND_PLAN.txt. Step 2 is the playable
core, on the Minigames card for the owner only (`shows_mage_stand`,
`Api.is_owner`); it pays nothing and asks the server nothing.

- **Two scripts, no class_name**: `src/world/magestand/magestand.gd` (the
  stand: a Node2D the suite steps with `step()`) and `magestandscreen.gd`
  (the overlay, `open(tree, hud)`, the Healer's Run's shape: a SubViewport
  drawn over everything, the character held still in town, keys kept from
  the game behind, Escape is Leave - twice while it is on).
- **Further out**: `VIEW` 960 x 540, half as far again each way as the
  Healer's Run's 640 x 360 - crisp at 1080p, soft at 720p.
- **The place**: the wall across low (`FOOT`), its face the crypt's wall
  runs laid from the gate out to each side wall (the last piece runs on
  under it - laid left to right, the right end stopped 13 px short, the
  owner: "there is a gap on the right side of the wall"), its top two rows
  of the crypt's caps (the side walls' column, turned), the crypt door as the
  gate between two pillars, built from cryptdoor.png's three pieces (not the
  door scene, whose script is the world's) and drawn at `DOOR_SEE`. Monsters,
  the face, the gate and the portal share one y-sorted layer (`world`), so a
  monster at the gate is drawn behind it and seen through it. The portal is
  art/teleport's frames, twice size, with a glow that dims as it drains.
- **Her**: the mage's sheet on the caps (`WALK_Y`, `HER_Z` over them),
  walking to `WALK_HALF` with the move keys (`steer`). The screen turns the
  mouse into the stand's space (`world_from_screen()`, through how the
  picture is fitted) as `aim`, and the left button as `casting`.
- **Meteors, no limit**: one every `CAST_GAP` while held. Each falls
  `FALL_SECONDS` from `SKY` (shadow and ring on the ground, trail in the sky
  - `Marks`, one node each, drawn from the lists), blasts `BLAST_REACH` for
  `BLAST_DAMAGE` (`CRIT_CHANCE` x `CRIT_MULT`), and leaves a crater burning
  `BURN_DPS` for `BURN_SECONDS`. The stone is art/maincharacter/meteor.png;
  the rest is drawn.
- **The gate and the portal**: each monster heads for a place at the gate
  (`stop_x`, queued back `stop_y`) and hits it there - at most
  `GATE_HITTERS` at once, `DOOR_HIT` a second, more each wave (`wave_hit()`).
  At nought the planks fall and they run through for the portal; each in
  drains it by its kind's `drain`; nought there is the end (`finished`). A
  held wave mends the gate `DOOR_MEND` of its most, a broken one put back.
- **Waves**: `wave_count()` (24, then 10 more each), `wave_speed()` (to
  twice), `wave_health()`, the land changing every `LAND_WAVES`, flooding in
  groups (`GROUP_FIRST` + the wave, every `GROUP_GAP`) from the top; no last
  wave. The best is kept for the session (`magestandscreen.gd best`) until
  step 4's leaderboard.
- **God mode**: the owner's switch on the screen, as the Healer's Run's: the
  gate and the portal take nothing, and the end says it was on.
- `_test_the_mages_stand()` (testrunner_9): the place (no gap to either side
  wall, caps to the side walls, the gate in the sorted layer, see-through,
  the view), her walk, the rain (no limit), the crit share, the burn, the
  gate's hits and break and the portal's drain, the end, the waves, the
  mend, the screen (the mouse, Leave, Again) and the card.

`_test_the_healers_run()` (testrunner_9): the shots, the rank's numbers, every
land's monsters existing, a run from Ready through a wave, the floor laid and
taken up, a volley, a kill, a hit, the blink, a potion, a pillar's push, the
gate, the goal, a loss; the screen (its own world, the character held and let
go, Escape twice); the card (town only, owner only).

### Every minigame open, and where the teleport pads land (0.158.0)

The owner, of the site calling four of the minigames "coming soon": "they
are not coming soon they are already out" - and, told they still showed to
him alone, chose to open them for everyone.

- **All six on everybody's card** (minigamescard.gd): `_shows_mage_stand()`,
  `_shows_descent()`, `_shows_forge()` and `_shows_cloth()` answer true, as
  `_shows_healer_run()` has since 0.99.0 - the seams stay, so the suite can
  still hide a tile. No tile wears TESTING; `TAG_TESTING` is kept for the
  next game built, whose `shows_*` is the owner's while it is. Nothing on the
  server changed: the minigames routes never asked for the owner (the Forge
  once a day and Cut the Cloth three times, as before, under the day's gold
  allowance); the Stand and the Descent ask the server nothing. The
  Testing Ground stays the owner's.
- **Where each area's teleport pads land** (exportgamedata.gd
  `_collect_arrivals()`): every area in gamedata.json carries `"arrivals"`,
  the authored spot of each teleporter.gd's `destinationpoint`, so the
  server's walk check lets a step onto one through (the town's pad was 90 of
  115 jumps in `killwatch.py --moves`). **Move a pad, or add one: re-export
  and copy gamedata.json to the API.**
- **The waystones are pads too (0.161.3)**: a trip lands in front of a
  stone (`waystones.gd` STONES + ARRIVE), from inside the Big Field too, and
  `killwatch.py --moves` wrote 20 of them down as jumps there. The export
  (`waystone_arrivals()`) adds each landing to the stones' area's
  `"arrivals"`, so with HELD TO A WALK on a trip is still a clean jump on
  other screens. The pad check in `_test_a_days_minigame_gold_and_a_rollback_held_back()`
  holds the file to every stone. **Move or add a stone: re-export and copy
  gamedata.json to the API.**
- **Where each lever stands** (exportgamedata.gd `_collect_levers()`): every
  area in gamedata.json carries `"levers"`, the lever's path in its scene
  (`Presence.lever_name()`, the name a pull goes by) to its spot, and
  presence.py takes a pull only from a player within 160 px of that lever
  (the API's CLAUDE.md, "Levers only from near"). Only the Field has levers
  today. **Move, rename or add a lever: re-export and copy gamedata.json to
  the API**, or every honest pull of it is refused -
  `_test_levers_written_where_they_stand()` builds each area's scene and
  holds the file to it.
`_test_every_minigame_is_open()` (testrunner_12; sabotage-caught: the Forge
the owner's again).

### The Forge's sprites are booked too (0.160.0)

The same for the Forge: its fire sprites carried the stress test's mark
(`stress_copy`), which monstersync.gd never numbers, so no server ever saw
one, and a Forge chest kill could only be the game's word.

- **The run's mark** (forgerun.gd `MARK` is `&"run_extra"`, the Endless's
  `RUN_MARK`): numbered and sent to the server's books, `"rx": 1` in
  net_props(); still no ordinary kill (`get_enemy_id()` ""), no respawn, no
  swell. Their raised health (HEALTH_PER_FLOOD, 2.2 times at the eighth
  flood) goes in the spawn record, which the server takes up to three times.
- **The Forge's chest first** (baseenemy.gd `_die()`): `chest_game` is asked
  before `run_extra`, or a sprite would fill the Endless's chest.
- **A party's Forge together** (next section): the server seats a party's
  games that say "fp" in one room, and a game from before in a room of its
  own.
- **Build 9** (`Api.BUILD`, `Combat.FORGE_RECEIPT_BUILD`): the server's
  `ELUSION_FORGE_RECEIPTS` waits on the minimum being 9 (the API's
  DEPLOY.md, "The Forge's receipts").
- `_test_the_forge_pays()` (testrunner_10; sabotage-caught: the old order in
  `_die()` sent the sprite to the Endless).

### The Forge together (0.160.0)

The owner: "the forge should be 4 player mages stand also but the cloth 1
player" - step 3 of FORGE_PLAN.txt, on the Descent's party code
(`src/world/forge/forgeparty.gd`, made by the run's `_ready()`).

- **Seated together**: the hello says `"fp": FORGE_PARTY` (presence.gd), the
  server answers `"fr"` (`Presence.forge_rooms()`) and seats a party's Forge
  as one room; a game from before (0.159.0) keeps a Forge of its own.
- **The leader runs it** (the earliest in): the heat, the floods, the ice
  essence and the fire sprites (shared by monstersync.gd, booked by the
  server). Its line ("r", `forgerun.gd line()`, LINE_LENGTH 14 whole
  numbers): key, state, clock, heat, floods, the slice flooding and its
  front, countdown, players, the light, the volcano's clock, the essence's
  spot, the party's kills. The others `follow_line()`: the same island
  sinking the same way (`_catch_up_floods()` for a game walking in
  part-way), the same essence, their own fire, wading, forging and rocks.
- **Anybody lights it**: a follower's hold at the anvil sends "go".
- **The essence**: walked over on a follower's island, its "me" ([key, down,
  essences]) counts one and the leader takes it (`party_me()`), once.
- **Down, not out**: a fall in a party is `_go_down()` - by the anvil,
  `OUT_ALPHA`, `Player.down_in_run` (take_damage returns, no attack), and a
  kill its blows had a share in pays nothing (baseenemy.gd `_die()`). The
  leader ends the run when everyone is down (`all_down()`).
- **The light is a tank's** when the party has one (`party_safe()`), and
  every tank's lit ring lays walkways on every island (`_step_walkways()`,
  read off its picture: `class_id`, `effects`).
- **A copy pays the Forge**: net_props() carries `"cg"` (the chest), so a
  follower's kill on a mirrored sprite fills the Forge's chest
  (`CHEST_GAMES` bounds what a copy may name).
- **Scaled** by how many started (`PARTY_CROWD`, `PARTY_HEALTH`, the
  Endless's table); `schedule()` and gamedata.json's `"forge"` are for a
  party of four (125 alive).
- **The leader leaving**: the next one `take_over()`s its mirrored sprites.
- Build 9. `_test_the_forge_together()` (testrunner_12; sabotage-caught:
  the follower spawning, the fall ending the run).

### The Mage's Stand together (0.161.0)

The owner: "the forge should be 4 player mages stand also but the cloth 1
player" - step 5 of MAGES_STAND_PLAN.txt ("2 players can be on left 2 can be
on right"), on the Healer's Run's party code
(`src/world/magestand/magestandparty.gd`, made by the screen's `start()`).
Alone, nothing changes.

- **Seated together**: the server's welcome says `"ms"`
  (`Presence.stand_rooms()`); in a party (`Party.members`) the screen makes
  the party node, and the presence says "magestand" and where her mage walks
  (`Presence.state_override` = `magestand.gd presence_state()`, no aim or
  health of the town's), the party drawn on the wall (`world_override` =
  the run's `others`) and every one of them as the mage
  (`Presence.class_override`, read by `_join()`). `_let_presence_go()` on
  Leave. A game from before never says "magestand": no build.
- **Ready, a count of three** (the Healer's Run's): Start is Ready. With
  nobody here yet: "Your party joins when they press Go too", Start alone.
- **The start panel, upgraded** (the owner, of the first lobby: "clean this
  up ... well upgrade"): a line under the title (`SUBTITLE`), HOW TO PLAY as
  a grid with a gold word a line (`HOW_TO_KEYS`; the lines are still
  `HOW_TO`), and YOUR PARTY as seats along the wall where they will stand
  (`SEAT_SLOTS`: outer left, inner left, the gate, inner right, outer
  right) - each READY, not ready, on the way or Open - with "N of M ready",
  what it waits for (`lobby_text()`: "Waiting for dan to arrive.",
  `names_said()`) and her side (`side_text()`). The seats are repainted
  only when they change (`_paint_seats()`). Alone, no party part at all.
  His polish after: her own seat warmer with a thicker gold edge
  (`MINE_BACK`), the Crits line "1 in 5 meteors hits critically, and every
  one leaves the ground burning." (every crater burns, not only a crit's),
  and the button gold when it goes - Start, Start alone, Ready - and plain
  for Not ready (`_paint_go()`).
- **Two each side**: seats by account id, kept from the start
  (`party.seats()`, `side_for()`, `start_x()`).
- **The leader runs it** (the earliest in): the waves, the gate, the wall,
  the portal and the star. Its line (`line()`, 16 whole numbers): key,
  state, wave, waves held, gate (tenths), portal, the wall's sides (three
  stretches packed in `WALL_BASE`), star (`STAR_CODES`) and its hits,
  players, started, countdown, clock, the next group's x, the wait for
  picks. Its decisions are events (`apply_event()`): a group (`EVENT_GROUP`,
  made on every screen from its seed, `_make_group()` - each monster keeps
  its `batch`, `slot` and `group`), the star dropped and called (the call
  falls on the groups in at the call, alike everywhere).
- **Every hit on every screen**: `hurt()` tells this player's meteor and burn
  damage (`tell_hit()`, whole points); `strike_remote()` lands the others'.
  A bomber's blast and the star are not told - every screen does its own.
  `my_kills` is the board's. **Their meteors fall here too**: a hit with a
  batch under `BATCH_SPAN` is a picture (`tell_picture()`, `show_picture()`:
  a cosmetic fall and crater, `"burns": false`), and the pull drags the same
  pack everywhere (`PULL_PICTURE` + reach).
- **The others follow**: `follow_line()` - the gate, the wall, the portal
  (their monsters strike nothing, `_bomb_the_wall()`/`_into_portal()`), the
  waves (`_follow_wave()`; a wave come while hers is about was called early:
  a reroll), the waves held (`_follow_held()`: her own picks), the star
  claimed or faded. No calling early but the leader.
- **Each picks her own**: the leader's next wave waits until everyone has
  (`_held_for_picks()`, `all_picked()`, at most `PICK_WAIT_MOST` 25 s, only
  when a pick was due). A follower's Repair, meteor on the lying star and
  star call go in her "me" and the leader does them (`party_repair()`,
  `party_star_hit()`, `party_call_star()`); every game keeps the counts
  heard, so a new leader does none twice.
- **Scaled**: `PARTY_CROWD_STEP` 0.6 more monsters a player more (waves and
  groups), `PARTY_HEALTH_STEP` 0.1 more health; the star claimed by
  `claim_hits(players)` as before.
- **Late, or the leader leaving**: a game that hears a run begun plays its
  own (`ALONE`; the last run's end is waited past); the next leader
  `take_over()`s. The board under the strip: each mage's slain, who is
  picking.
- **Drawn where she stands**: her presence says where the mage's scene's
  origin would be (`body_lift()`, its sprite's 19 px - the party's pictures
  stood that much high), and `others` says `plate_zoom` 1 (remoteplayer.gd
  `_camera_zoom()`: with no camera the names were a third of their size).
- **shop.gd hides only pictures in its own viewport**: the party drawn in a
  minigame over the town stood in town houses by number.
- `_test_the_stand_together()` (testrunner_12; sabotage-caught: the group
  made from the follower's own dice, hits not told, the pick not waited
  for, the house hiding the Stand's mages); the server's P-29.

### Every minigame's start panel, and Ready first (0.161.0)

The owner, of the Stand's new panel: "fantastic lets fix the other minigames
with the same idea", then "we need healers run tanks and warriors and arena"
- and for the three that start in the world he chose the full Ready panel:
"the door or anvil opens only once all are ready".

- **One look** (`src/ui/minigames/startpanel.gd`, static, preloaded as
  `StartPanel` - never `Panel`, Godot's own class): `words()`, `rule()`,
  `head()`, `how_grid()` (a gold word a line; the lines' labels go back to
  the screen for its phone words), `party_part()` (rule, YOUR PARTY, "N of M
  ready", a row of `seat_card()`s with a `gate_slot()` where a slot is -1,
  what it waits for, a quieter line), `seat_said()` / `paint_seats()` (READY,
  not ready, on the way..., here, Open; her own warmer with a thicker gold
  edge), `waiting_text()`, `names_said()`, `go_button()` / `paint_go()` (gold
  going, plain for Not ready). The Stand, the Healer's Run (`TUTORIAL_KEYS`,
  four seats in roster order, the run's answer - "3 times today", "No runs
  left." - under them, alone too) and Cut the Cloth (`HOW_TO_KEYS`, no party)
  are built from it.
- **The Ready panel for a walk-in game** (`src/ui/minigames/readypanel.gd`,
  a CanvasLayer at `LAYER` 5 made by the run while it waits): title, line,
  HOW TO PLAY, and with the party here its seats and what it waits for;
  Start (Space) alone (`go_pressed`), Ready / Not ready with the party
  (`said_ready`). `all_ready()`: this player and everyone here (the link's
  remotes) said Ready - `ready_of(id)` from the run's party: 1, 0, or -1
  not heard yet.
- **The gate** (`gate_open`, `gate_is_open()`, `open_gate()`, `_lobby()`
  in each run): waiting, the panel up and the way in shut - the Endless's
  door `lock()`ed, the Forge's anvil not lit (`_hold` kept at 0), the
  Descent's doors shut (`_set_doors(false, ...)`, a walk-in ignored). Start
  alone, or all ready: the panel goes and the way in is as it was - the
  first through the door, or lighting the anvil, starts the count. Out of
  waiting, the gate and Ready reset, so after a run it asks again.
  **Not the Endless since 0.176.4**: there it asked again back in the
  corridor after every run, and covered the player, the chest and its
  "Grab your loot" arrow just when they mattered (the owner: "this popped
  up after i died", "i think should only see upon entry"). Its gate stays
  open once opened; to go again, walk through the door. **The Forge too since
  0.176.6** (the owner: "fix forge panel") - to go again, stand at the anvil.
  The Descent still asks after a run.
- **Ready on the wire**: the Endless's "me" fifth number, the Forge's
  fourth, the Descent's fifth (the server already passes eight). A game
  from before 0.161.0 sends none: its party's `_members` line gets 1 there,
  so it never holds the party up.
- `asks_ready` (true) is the suite's switch: `_party_game()`,
  `_forge_island_for_test()` and `_descent_room_for_test()` play as before
  unless asked. Not in the Testing Ground.
- `_test_ready_first()` (testrunner_12): the panel alone and with the party,
  a game from before, the Endless's door with two games, the Forge's anvil,
  the Descent's doors.

### Cut the Cloth together (0.161.0)

The owner: "i was thinking of making cut the cloth 4 player and if players
lines crash into each other they also die", and of who loses a life, "only
the player that crashed into it". One cloth for up to four cutters, each
with a shot and lives of their own. `src/world/cloth/clothparty.gd` is the
wire (its header has every number); clothrun.gd's header has the rules.

- **Where**: with the party (`Party.members` over one) and a server that
  says "cc" (`Presence.cloth_rooms()`), the screen gives the run a party
  node, this player's presence says it stands in "cloth" where its shot
  rides (`presence_state()`), and the party's steps are kept in the run's
  `others` - hidden, never drawn as bodies: `others_shots()` reads where
  their shots are from them. Start alone with nobody here and the run is
  this player's own (`ALONE`, presence back to town).
- **Lobby**: the start panel's four seats (`StartPanel.party_part()`), Ready
  / Not ready, a count of three - the Stand's. Seats by account id: bottom,
  top, left, right (`SEAT_STARTS`, each with a `SEAT_COLOURS`).
- **One cloth**: the leader begins each round from a seed (`EV_ROUND`, the
  players with it) - rocks, wet, slimes, saws alike on every screen; the
  saws far from every start in play (`_far_from_starts()`).
- **Each cut**: every game tells its own cut cell by cell ("h" ADD, then
  DROP or CLOSE) under a stamp of the key and the round, so another run's
  or round's never lands. The others' are `OTHER` on its cloth
  (`other_cut()`, `_other_owner`), drawn dotted in their seat's colour with
  their shot and name over it (`_draw_others()`) - since 0.161.1 every dot
  solid on a dark shadow and the shot in a dark ring (`OTHER_EDGE`), so the
  gold and orange seats show on tan parchment (the owner's suggestion; a
  full dark edge round each dot swamped the gold).
- **HOW TO PLAY with the party here** (0.161.1; `HOW_TO_PARTY`,
  `_word_for_touch()`):
  "Close it" says pieces with no slime and no open cut are cut away, and
  "Danger" names the crash; alone, the lines are as before.
- **A crash** (`_crash()`, from `_step_to()` - `_may_enter()` lets a cut
  into `OTHER`): the crasher's life (the Ward takes it), "You crashed into
  bob's cut!"; the other's cut stands. Slimes on another's cut hurt nobody
  here - each game judges only its own shot and cut.
- **Pieces**: a closed cut is OWN on every screen at once; the leader cuts
  away what no slime is on and no open cut runs through (`_cut_away()`,
  which seeds its flood from every open cut too - alone, exactly as
  before) and sends it as row spans (`EV_CUT`, `_announce_cut()`, split to
  fit 700 numbers). A follower never cuts a piece itself, and a span over
  its own open cut leaves the cut (it closes on its next step).
- **The leader runs** the slimes, saws, flares, gusts, gnawers (`EV_OPEN`),
  brood and splits, and sends them ten times a second (`snapshot()`:
  id, place, way and a code each); a follower moves its copies between and
  eases them to it (`apply_snapshot()`, `SNAP_EASE`), dissolving what the
  leader no longer has. Pickups through the leader (`EV_PICKUP`,
  `EV_GONE`; a follower crossing one asks, TAKE): Swift, Ward and Life the
  taker's, Slow everybody's.
- **Out** (`out`): no shot, watching ("Out of lives - watching the party cut
  on"); the rounds the party clears after do not count for that player's
  gold. All out (`all_out()`), the leader ends it (`EV_OVER`). The corner of
  the HUD shows each other cutter's lives, or out (`_draw_party()`).
- **The leader goes**: the next takes the run where its copies stand
  (`take_over()`, seen by the run itself), the round's seed too if it never
  came.
- **A dropped link** (0.161.2; the owner, asked what a drop does: "yes" to
  finishing alone): a game whose link goes down mid-run finishes it alone
  (`key` `ALONE`, in clothparty.gd `_timed_process()`) and never rejoins,
  even when the link comes back - its cloth went its own way while it was
  cut off. The others drop a player no longer here from `_members`, so a
  game back in the room on its own run is neither drawn nor waited for in
  `all_out()`. Losing the party either way, the run says "Your party is
  gone - the rest of this run is yours alone".
- Gold is each player's own run, paid at Leave as ever; the server's time
  floor (15 s a round, `cloth_believed()`) is unchanged.
- `_test_the_cloth_together()` (testrunner_12): two games on stand-in
  links - one cloth from the seed, a cut on the other's cloth, a crash the
  crasher's alone, a piece kept for a cut running through it then cut
  away (both grids equal), a pickup through the leader, the slimes, a round
  cleared and the next, an old round's cut ignored, out and over, the
  lobby's seats. Two sabotages caught (no flood seed from open cuts; no
  crash). The server's half is the API's P-30.

### Down in a Forge party, and the dome's heat on every screen (the same 0.186.0)

The owner, in a public Forge with a friend (a tank): "when player is dead
his hits still land and on my screen he is not transparent", and before it
"dome not changing color either".
- **A fallen player's blows land nowhere** (Player.down_in_run, forgerun.gd
  `_go_down()`): the tank's ring goes out (tank.gd `_tick_aura()` - lit
  when he fell it burnt on, and the attack key that puts it out is the one
  a fall takes away); a dome he planted standing burns and bursts on and
  hurts nothing (firedome.gd `_hurts()`); a warrior's axe barrier comes down
  (warrior.gd `_barrier_click()`); a healer drops no aura (`_aura_click()`);
  a pet follows and picks no target (pet.gd, `_current_target`).
- **See-through on every screen**: a game down sends `"down"` among its
  state's effects (Presence.DOWN_EFFECT, `state_for()`), and remoteplayer.gd
  `set_motion()` draws it at DOWN_ALPHA (0.4, ForgeRun.OUT_ALPHA). The
  server's EFFECTS takes "down" - it refuses a whole state with an effect it
  does not know, so **server first**.
- **One heat on every screen**: a picture of a friend's dome heated only
  from what touched it on this screen, and this screen keeps slimes to touch
  only round its own player - so across the island it stayed orange. Now the
  tank's own dome tells its heat (`_tell_heat()`: a "heat" attack picture
  from him to it, 0 to 255 in the flags, every TELL_EVERY 0.25 s while it
  has risen TELL_STEP 8/255, and at the burst; not past TELL_REACH, the
  server's ATTACK_REACH). remoteattacks.gd `_heat()` finds their picture
  within HEAT_SLACK of the spot and `hear_heat()` sets it, never cooler. A
  picture never heats itself now. "heat" is the last of KINDS on both
  sides; a game without it drops it (remoteplayer.gd keeps only its KINDS),
  and it is no aim-ring flash.
- testrunner_14.gd `_test_down_in_the_forge_and_the_domes_heat()`; each fix
  broken in turn and watched go red. The API: test_presence.py.
- Not done, his choice: **slimes merging in a party** (the Endless merges
  alone only, 0.177.0: each game moves its own crowd, so the leader would
  pick the merges and tell them).

### The Minigames card is a grid (0.168.1)

The owner: "we have to remake the minigames hud because I cannot see the
new minigame". Nine tiles in one column stood 680 of the screen's 720
high, the Beholder's Table eighth of them - under the bar wherever the
room above it was any shorter. He chose a grid from three layouts (a
grid, a list with details, the same list scrolling).

- **Two columns** (minigamescard.gd `grid`, a GridContainer of `COLUMNS`
  2, in `scroller`): each game a card `TILE_W` (396) wide - its picture,
  its name, its tags on a line under it, its line and its status wrapped
  at `TEXT_W`, Go on the right. Nine games: 574 high, under the 680.
  396, not more: the card's right edge stays on the Minigames button's
  (`_test_minigames()`), 833 from the screen's left.
- **Never taller than the room above the bar** (`_place()`): when it
  would be, the list scrolls, at least `SCROLL_LEAST` (160) of it shown.
- **A tap anywhere on a game's card is its Go** (`_on_tile_input()`, off
  its Go, unless the finger moved more than `TAP_SLOP` - 12 px, a drag of
  the scroll - or Go is off); its rim lights under the mouse (`_hover()`).
- `_test_the_minigames_grid()` (testrunner_13): two columns, every game
  on the card on the screen above the bar, the scroll when the bar is
  high, a tap and a drag. Sabotaged (one column, no cap, no slop): red.

### Cut the Cloth a picture (0.168.10)

The owner: "lets fix performance", then "everything feels ok but if any
new features we added needs it feel free to measure while i watch anime".
Measured on the Mobile renderer (all draws a frame, `zz/mgdraws.gd`, a
simple bot; script times there are not his - software Vulkan shares the
processor): the Healer's Run 40, the Mage's Stand 163, **Cut the Cloth
about 1,000-1,300** (19,000-25,000 objects). The cloth (`_draw_board()`)
is a line every 2 px each way for the weave (about 470), the map's ink,
the vignette, the frayed rim, the cut edges - drawn again only when the
board changes, but a canvas is sent again every frame.

- **The cloth is a picture** (clothrun.gd `board_cache`, `board_pic`):
  `_board` lives in a SubViewport the view's size (640 x 360, the screen's
  own), opaque (the board fills it first), nearest, its own `world_2d`
  (without one it never painted again - the brick picture's recipe), and
  `board_pic` shows it where `_board` was, under the rest. Every redraw
  goes through `_redraw_board()`: `queue_redraw()` and `UPDATE_ONCE`.
- **971 -> 35 draws a frame** (objects 19,226 -> 109) on the same drive.
  The cloth alone, old against new on a set seed stepped by hand
  (`zz/clothsame.gd`, `BOARD_ONLY=1`), a cut and its dissolve: the same
  pixels at every step. The whole picture differs only by its particles
  (they run on the clock), as two old runs do.
- A probe that steps a run by hand must take it before `begin()`'s first
  frames: physics steps run in them, as many as each slow frame allows,
  and the runs part ways.

`_test_cut_the_cloth_a_picture()` (testrunner_13): the picture's place,
size, filter and order, painted once a change, every redraw through the
helper.

### Highscores: every minigame's top ten (0.169.0)

The owner: "i want a global highscore option here for all minigames top 10
on each" (the Stats dropdown), and "this will help me see if anyone plays my
minigames".

- **Stats > Highscores**, under Kingdom (`%highscoresbutton` in
  characterhud.tscn's `statsitems`; `_on_highscores_pressed()`,
  `toggle_highscores()`, `highscores_panel`, in `NAV_BUTTON_NAMES`,
  `NAV_LIT_BY`, `_escape_windows()`, both free lists) and on a phone's grid
  (touchmenu.gd `ITEMS`, after Kills).
- **The window** (`scene/ui/highscores/highscores.tscn`,
  `src/ui/highscores/highscores.gd`, no class_name, PanelWindow key
  "highscores"): a button a minigame (three a row, built from the server's
  boards - `KNOWN` until it answers; the one showing in gold), the line
  saying what the board ranks and how many players are on it
  (`summary()`: "Best score - 23 players."), Refresh, then the board: place
  (1st to 3rd gold, silver, bronze), name, value (`value_text()`: m:ss or
  h:mm:ss, "24 waves, 3 bosses", "12 rounds", "5 maps", a score with
  commas). Your row is green with "(you)"; off the ten, a "..." and your
  own place under it. Nothing yet: "Nobody has a score here yet - be the
  first." A 404 says the server does not keep highscores yet. Read on every
  open and on Refresh (`fetch` is the suite's seam), never polled; the
  board picked is kept.
- **The server** (the API's CLAUDE.md, "Every minigame's top ten"): `GET
  /api/minigames/top`, every board in one answer, names are accounts'; a
  player banned now is on no board.
- **The Endless keeps a time now**: `endlessrun.gd _send_time(elapsed)` from
  `_end_run()` posts `{"game": "endless", "seconds"}` to
  `/api/minigames/best`, as the Forge does (`best_post` is the suite's
  seam); nothing under a second, nothing on the Testing Ground. A party's
  run is the party's time, for each player who went in. Its board is empty
  until runs end on a 0.169.0 game against the new server.
- **Deploy the server first.**

`_test_the_highscores()` (testrunner_13); the Stats menu in
`_test_the_first_five_minutes()` (testrunner_5); the window in
`_test_escape_closes_every_window()` (testrunner_6).

