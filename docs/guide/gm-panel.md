# Guide: gm panel

Covers the owner and staff tools, damage meter, fight log, moving props.
Search this file for a heading; do not read it whole.

<!-- The sections below are moved word for word from CLAUDE.md (0.194.5). -->

### Teleport: the server spaces the group, the client keeps it out of the walls

`POST /api/staff/teleport` existed and `characterhud.gd` had always known how to
*receive* one. **Nothing ever issued one** — the feature was built from both ends
and never joined in the middle. The owner panel has the three buttons now:
**Bring here**, **Go to**, **Bring everyone** - and since 0.7.4 a list of who is
online under them (see "Move Players" below).

Two separate rules, and mixing them up is how somebody ends up in the scenery.

**Nobody stacks — and the server already handles that.** `teleport_offset()`
packs a group into hexagonal rings at `TELEPORT_SPACING` (48px) and hands each
client its own final coordinates, with a comment saying the client must not
repeat the arithmetic. Correct, and untouched. The one gap: `teleport_offset(0)`
is `(0, 0)`, dead on the destination — and the destination is wherever the person
who pressed the button is standing. So the panel asks `SafeSpot.find(..., 1)` for
a spot **beside** itself, never its own.

**Nobody lands in a wall — and the server cannot help.** It has no collision
data. Fifty people in the town square puts the outer ring 192px out, which in a
tight room is inside the scenery. The client holds the shapes, so the nudge lives
in the **receive** path, where *every* teleported player goes through it rather
than only the one issued from this panel.

`SafeSpot` tests **both**, because neither is enough alone:

- **Navigation** answers *"off the map"* — a point past the edge of the world is
  clear of every collider precisely because there is nothing there. But only
  `field.tscn` and `bossarena.tscn` carry a `NavigationRegion2D`; `elusion.tscn`
  does not, so a navigation-only test silently passes everything in town.
  `map_get_closest_point()` always returns *something*, so the **distance back**
  is the answer, not the call succeeding.
- **Physics** answers *"in a wall"*, works everywhere, uses the body's own
  `collision_mask` rather than a number typed in the helper, and excludes the
  body's own RID — a character collides with its own position, so without that
  exclusion nowhere ever reads as clear.

**It refuses rather than inventing.** Nothing clear within three rings returns
`Vector2.INF` and the caller says so. Landing a player outside the map is worse
than not moving them: *"it did nothing and told me"* is a bug report, *"it put me
in the void"* is a lost character. The one exception is an **arriving** teleport,
which goes anyway to the spot it was given — refusing would strand somebody being
moved *out* of a bad place, and that is the single case where the server knows
something the client does not.

**"Go to" sends no request, and lands beside them.** Position is
client-written, so moving yourself is a local act; asking permission would be
theatre - and `/api/staff/teleport` runs through `can_act_on()`, which is
strictly-greater and so refuses acting on yourself anyway. The server knows
only the AREA a character is in (`/api/players/online`), so the panel travels
there with `AreaRegistry.go_to()` - but it asks `Presence.meet(name)` FIRST,
because the change of area frees the panel. The presence link draws everyone in
your area where they stand; once their picture appears, `meet()` puts you beside
it with `SafeSpot.find(me, them, 1)`, and gives up after `MEET_SECONDS` (10)
with a notice over your head rather than moving you later. No presence server,
or they are not drawn: you arrive at the area's entrance, as before 0.7.4.

**"Bring everyone" is armed-then-confirmed**, like a ban. It moves everyone
online and posts a broadcast; it is the widest button on the panel.

**A teleport waits two minutes, for somebody online (0.93.4).** The owner: "i
teleported player then another player logged in and they were ported". A
waiting move never expired and "everyone" queued one for every account, so
whoever signed in next, days later, was moved on arrival. The server now moves
only players online, refuses Bring here on somebody away with a 409 the panel
shows in the server's words, and forgets a move not collected in two minutes
(the API's CLAUDE.md, "A teleport waits two minutes").
`_button_for()` has an `"everyone"` entry so `_disarm()` can put the label back —
without it the button reads `Confirm?` for ever after a timeout, which is the
trap `ARM_SECONDS` exists to prevent.

### Move Players: a name box, the list of who is online, and Go to beside them

The owner, 6 Oct (0.7.4): "pick who from a list", "go to lands next to them",
"its own name box", and Bring everyone stays the whole game. The row read the
name box at the top of the Account tab ("MOVE PLAYERS - USES THE NAME ABOVE")
and "Go to area" left you at the room's entrance.

- **Its own name box** (`%movenameinput`), Enter brings them, beside **Bring
  here** and **Go to**. The head row says how many are online and holds
  **Refresh** and **Bring everyone**.
- **The list** (`%onlinelist`): `GET /api/players/online` - account,
  character, level and area, you left out - each row with its own Bring and Go
  to; clicking a name puts it in both name boxes. Asked on every open and on
  Refresh, never polled, so it does not reorder under the mouse. It is the only
  thing in the panel that scrolls (the window test allows exactly that one), and
  the tabs now grow with the window, so a taller panel shows more of it.
- **Go to lands beside them** through `Presence.meet()` - section above.
- **And the server hears your area when you arrive** (`CharacterData.note_area()`,
  from `AreaRegistry._on_scene_changed()`). It used to ride along with the next
  save, so somebody who arrived and stood still stayed, on the server, in the
  area they had left: the Players list showed the wrong room and Go to went
  there and found nobody. Found playing two games. The arrival save sends
  `WorldMap.to_save()`, not the slot's own copy of the map: that came back from
  the server as JSON, every number a float, and the save route refuses sizes
  that are not whole numbers - the first version of this saved 400 on every
  retry.

`_test_move_players_from_the_list()` drives the list, the name box, Enter,
Bring everyone's confirm, Go to's refusals, `meet()` (beside, not on top; waits;
gives up) and `note_area()`.

### Give item and Save history: a player's bag, and their character as it was

The owner, 6 Oct (0.7.5), after asking for a "secure game control panel":
"we can skip read me but roll back and give player item might be useful". So
no exploit-demo scene; these two, both owner only, both on the server
(`require_owner`, a bare 404 to everyone else - the API's CLAUDE.md, "Save
history, rollback, and giving a player an item", and `test_rollback.py`).

- **Two buttons beside View account** on the Account tab (`%givebutton`,
  `%historybutton`, in View account's row, so the tab is no taller), both about
  the name in `%usernameinput`. They open windows the HUD owns, through
  `open_window` (a Callable the suite swaps): `open_item_spawner_for(name)` and
  `open_save_history(name)` on the HUD, owner-gated there as a courtesy.
- **Give item is the item catalogue with a Give to box** (`%givetoinput`).
  Empty, or your own name in any case, is your own bag exactly as before. A
  name sends `username` and no slot - the server puts it in the character they
  are PLAYING, which only it knows - and nothing is adopted or put on here:
  "put gear on" is about your own character. The line says who got what and
  whether their game is told now or at their next sign-in (`gift_line()`).
- **Their game is told by the server**, on the broadcast poll it already runs:
  the bag arrives as a trade's does (`trade_resync`), with `gifts` - who gave
  what - and the HUD says one line per gift, "boss gave you 2 × Large Health
  Potion." (`characterhud.gd::gift_line()`, in `_on_carry_adopted()`). A game
  from before 0.7.5 says its old "Your backpack was updated by the server".
- **Save history** (`src/ui/owner/savehistory.gd`, the twentieth window - in the
  HUD's `_escape_windows()` and `WINDOW_PANELS`): the name, which of their
  characters (starting on the one they are playing), the character as it is
  now, and its snapshots newest first - when, level, gold, cells carried, and
  "before a gift" or "before a rollback" when it was not an ordinary save. The
  server keeps the last 20, taken when the game saves (at most every ten
  minutes, and only if something changed), before a gift and before a
  rollback.
- **Restore asks twice**: the first press makes that row's button "Sure?" for
  `ARM_SECONDS` (4), the second sends `POST /api/staff/rollback`. Another row,
  a reload, the x or Escape disarms. A timer, not `_process`.
- **What a rollback does to them**: level, XP, gold (through the ledger), gear,
  the pet if still held, the whole bag and every skill go back; the bank,
  lusions, area and map do not; hp and mana only come down. Every session of
  theirs ends, so their game goes to the login screen ("You were signed out by
  the server.") and loads the restored character at sign-in - nothing less
  replaces the game's own copy of level, gold and gear. Rolling back your own
  character signs you out too, and the line says so. The window's answer says
  what changed, and the list's new top line ("before a rollback") undoes it.
- **The honest limit** is written under the buttons: an item they have traded
  away since comes back as a second copy.

`_test_give_and_save_history()` holds the catalogue's Give to, the GM panel's
buttons, the window (rows, characters, arming, the request, the reload, the
refusals) and the HUD's gift lines. Played with two games against the local
server: the owner gave caster's mage two Large Health Potions, caster's game
said "boss gave you 2 × Large Health Potion." within a poll, the owner restored
the "before a gift" snapshot, caster's game went to the login screen, and
signing back in showed the bag without them.

### Immune to effects: the switch beside God mode (0.133.0)

The owner: "i need a immune to effects option in gm panel". `%immunebutton`
in God mode's row on the Testing tab writes `GameState.immune_effects`
(transient, as `god_mode` is). `StatusEffects.immune()` - the flag and
`Api.GOD_MODE_MIN_ROLE`, the rank asked every time - makes `apply()` and
`pull()` start nothing on this game's player (chill, freeze, burn, soaked,
shove, root, dazzle, wither, pull), and `take_damage()` counts no Descent
element stack (`DescentBoons.note_element()` skipped, so no bursts). Switched
on, it clears what is on you (`clear_all()`). Damage still lands - that is
God mode. `_test_immune_to_effects()` (testrunner_10).

### A neater GM panel, step 1 (the same 0.133.0)

The owner: "can you make gm panel look better upgrade it", from an agreed
plan (side tabs, sections, a two-column switch grid with hints, an "active"
strip, a better results log; step 1 is the Testing tab, the strip and the
log, pictured in gm_before_after_0133.png). Built in code from the scene's
own nodes, so every %name and path still finds them:
- **The ON strip** (`active_strip`, an HFlowContainer under the title):
  `active_now()` - God mode, Immune, Readout, Meter, Stress Nx, 10% / 1%
  rolls - as gold chips, repainted by `_process()` every `ACTIVE_EVERY`
  (0.25 s) while open and only when it changes; hidden with nothing on.
- **The Testing tab in sections** (`_dress_testing()`): a SWITCHES head and
  `switchgrid` (two columns), each switch moved into a cell with a hint under
  it (`SWITCH_HINTS`), shorter names in the grid (`SWITCH_NAMES`: Immune,
  Readout, Roll 10%, Roll 1%) so two columns fit the panel's 370; a STRESS
  TEST head over its row ("Big Field monsters").
- **Results stamped**: `_say()` writes the time before each result
  (`_write(..., true)`); an account view's lines are one answer, unstamped.
Next steps, if he likes it: tabs down the side, the other tabs in sections.

### God mode is the owner's switch, and the ordering is the whole feature

The God mode switch on the owner panel's Testing tab turns damage off so the
game can be tested without dying a hundred times.
`GameState.god_mode` holds it — transient, survives a scene change, cannot
survive a restart, which is exactly the contract that file states.

**The risk in it is one ordering decision.** `take_damage()` ends by calling
`gain_defense_xp()`, which reports the **raw** amount to `/api/skill/train`, and
the server *grants and stores* that XP. So the obvious implementation — let the
hit land, then heal back to full — would train defense continuously at no risk,
and **E-2's rate cap would not catch it**: that cap bounds XP per second, and an
invincible character parked in a pile of enemies sits at the honest ceiling all
day. It would be a god mode that farms.

So the guard returns **before** the hp change, before the floating number, before
the death and before the XP. The hit never happened; it was not healed.
`_test_god_mode_earns_nothing()` checks that by **position** — guard index before
the `hp = clamp(...)` index and before the `gain_defense_xp(` index — because
position is the only thing that actually matters here. Sabotage-tested with the
heal version, which fails both.

**The owner's, since 0.7.1.** The threshold is `Api.GOD_MODE_MIN_ROLE`: one
statement of the policy, which the suite asserts instead of a second copy. It
was `"dev"` while Ctrl+G was a dev's way in; the debug keys went in 0.7.1 (see
"There are no debug keys" below), and the switch is the only way in now, so the rank says what
is true. **The owner panel opens for `Api.is_owner` only** and must stay that
way - it also holds the maintenance switch and the gold grant. The switch
re-reads `GameState.god_mode` on every open with `set_pressed_no_signal()`, and
re-checks the rank in its handler too: a disabled button is a look, not a
permission. `take_damage()` re-reads the rank on every hit as well, so the flag
alone is never the authority.

`/api/staff/powers` lists it under the owner, marked client-side (it was under
`dev` until 0.7.1).

**It gives an attacker nothing.** `hp` is client-written and only clamped
server-side (E-9), so a modified client could always refuse to die. The gate
keeps an *honest* build honest, which is all a client-side gate can buy.

### There are no debug keys; the owner panel does their work

The owner, 6 Oct (0.7.1): "remove debug keys i have a full menu to debug".
F1-F7 and Ctrl+P O I U Y T B R K M granted items, pets, lusions, a fishing kit
and cooked fish, and drained mana, in a debug build; Ctrl+G switched god mode;
backslash showed the performance readout ("add to menu instead and remove
backslash"). All of it is on the owner panel (backquote) now:

- **Items, pets, the fishing kit, cooked fish:** Give item, or the Item
  catalogue. The same `POST /api/staff/grant` the keys called, which the
  server answers for the owner alone.
- **Level and skills:** Set level, Set skill.
- **God mode:** the switch on the Testing tab (section above).
- **The performance readout:** the Performance readout switch, through
  `PerfOverlay.set_shown()`. It works in an exported build too now - the panel
  is the gate, so it no longer needs a debug build to keep it from players.
  **Since 0.63.0 it reads a crowd too** (the owner, stress testing the Big
  Field: "i need to upgrade the performance read out"): `hitches` - frames
  over 25 ms since it was switched on, out of how many; `physics` - the tick
  against its 12.5 ms budget (80 ticks a second), and its worst; `process` -
  the rest of the frame, **scripts and drawing** (Godot's TIME_PROCESS is
  measured round the whole idle step, the draw included - 0.63.0 called it
  the scripts alone, which was wrong), and its worst; `monsters` - how many are in the
  area, awake and asleep (enemysleeper.gd). Switching it on starts every
  worst and count again. `_test_the_readout_counts_a_crowd()` holds it.
  **Since 0.69.2 it says when the game is held** (the owner's 8x screenshot:
  fps 15, frame 66.67 ms, 64% of frames hitching - and physics 0.75 ms a tick,
  process 9.5 ms; the window was in the background or the screen resting, so
  `Settings.BACKGROUND_FPS` held it). The fps row reads "held at 15: the game
  is in the background - click it" or "the screen is resting - press a key"
  (`Settings.held_reason()`); held frames count in no worst and no hitch;
  `busy` is the frame's own work (process plus the physics ticks it ran)
  and `gpu` the graphics card's (the viewport's measured render time, "not
  measured" where the renderer cannot say), both true while held. And the
  screen does not rest while the readout is up: it is for watching hands off.
- **The stress test (0.65.0):** "Stress test: Big Field monsters" on the
  Testing tab - Off, 2x, 3x, 4x, and since 0.65.1 6x and 8x (the owner, 21
  Oct: "first we need to stress test the game with 2x the enemies in big
  field"; he chose this over putting them in the scene for everybody; after
  4x, "we can add even more i think"). `src/world/stresscrowd.gd`,
  added to every area by AreaRegistry like the sleeper, acts only in the
  Big Field: beside each authored monster, (n - 1) copies of its own scene
  and leash, on the floor 20 to 56 px away, none within 400 px of the
  arrival. **Built by the clock** (0.65.1): each frame builds or frees
  copies until `BUILD_MS` (3 ms) is spent - it was 24 a frame, and the
  owner's 4x run opened with 111 hitches and a 66 ms frame from the building
  alone. 8x takes several seconds to fill in. **Born asleep** when further
  than the sleeper's SLEEP_DISTANCE from every player, so a thousand new
  monsters are not all awake for the sleeper's first quarter second.
  **A copy is this game's alone and worth nothing**: `get_enemy_id()` is
  "" for it (no kill report - no XP, no bag, nothing for the kill ceilings
  or killwatch.py), monstersync.gd never numbers it (no other game and not
  the server's books hear of it), the respawner's census skips it (it
  brings its own back after its monster's wait), and a big slime's copy
  splits into copies. Survives walking between areas; off after a restart.
  `_test_the_owner_stress_crowd()` holds it.
- **What the stress test found, and what was done (0.66.0)** - the owner,
  after a 4x run: "incredible lets refine so it runs smooth as butter".
  Measured in the container on a bench (the Big Field at 4x, 1,470 monsters,
  about 790 awake round one god-mode warrior holding attack):
  - **Threat rings worked themselves out every frame**: 5.7 of 9 ms of
    scripts. Now `ThreatRing.REFRESH_SECONDS` (0.05) while the monster is
    after somebody and `IDLE_REFRESH_SECONDS` (0.25) while not, each ring at
    its own moment, and at once when `BaseEnemy.engaged` changes (its setter
    calls `look_now()`). Scripts went to about 5.8 ms.
  - **Nothing could be drawn together**: every ring, aim ring and recoloured
    monster had a material of its own (863 draw calls at 4x). Now one
    unshaded material for every ring (`RangeRing.unshaded()`), one recolour
    per profile and element (`BaseEnemy.element_material()` caches them -
    nothing writes to them after), aim rings drawn as `draw_multiline` like
    range rings, and a monster's rings on the floor at `ThreatRing.FLOOR_Z`
    (-1), its ball still at z 1. **A boss's rings stay at z 0** - the crypt
    arena's dais is on `grounddecals` at z 0 and would cover them. 605 draws.
  - **A parked monster slid every frame.** Every monster move goes through
    `BaseEnemy._slide()`: with no velocity it slides every
    `STILL_SLIDE_SECONDS` (0.2) instead - still enough to ease out of an
    overlap. Physics about 12 ms -> 9.6.
  - **Sleepers are hidden too** (enemysleeper.gd `put_to_sleep()`): at
    1,100 px they are never on screen (the widest view is 640 x 360), and the
    renderer stopped sorting 1,100 of them. Woken, shown as they were. When
    the player jumps more than `JUMP_DISTANCE` (150 px) in a frame the
    sleeper checks at once, so nobody walks out of a door into hidden
    monsters.
  - **Awake is not busy: the near ones doze.** Of 790 awake monsters at 4x,
    about 700 stood at home with nobody in reach, and their brains were 2.7
    ms of the 9 ms tick (measured by switching them off). Each sleeper pass
    sets `BaseEnemy.dozing` on a monster at home, not after anybody, with
    nobody within `notice_reach() + DOZE_MARGIN` (150 px - more than a
    player covers between passes), and `_dozes()`, first thing in its brain
    (BushMage's own too), skips the tick. Being hit, walking home or moving
    at all rouses it that tick. Physics at 4x about 8.3 -> 6.9 ms.
  - **What is left is the fight itself.** With every monster's brain
    switched off, physics at 4x is 1.4 to 2.3 ms - the 5,600 collision
    pairs are cheap. The rest is the brains of the monsters fighting:
    steering, separation and sight queries (about 1 ms each; changing them
    changes how a pack moves) and slides through a crowd. Left alone, as are
    health bars (about 300 draws; batching them means drawing them over
    walls, or showing fewer - the owner's call).
  - **8x is still over budget** in the container: 2,944 monsters, 1,580
    awake, physics 21 to 24 ms a tick against 12.5, so Godot runs several
    ticks a frame to catch up. 4x is comfortably inside it.
  `_test_a_big_fight_is_cheap()` holds all of it.
- **A crowd thinks in turns (0.67.0)** - the owner: "we can make it even
  faster but i need ideas it can almost handle x8", choosing the changes
  nobody can see, and "All of these try to keep the feel first, before
  changing fight rules". Timed piece by piece at 8x, the ~200 monsters
  fighting were 13 ms of the tick: slides 4.7, crowd work 3.5, sight 2.4.
  - **Sight remembered** (`_has_line_of_sight()`): one query object, moved,
    and the last two answers kept for `SIGHT_REUSE_TICKS` (8, 0.1 s) while
    both ends stay within `SIGHT_REUSE_PX` (4). 2.4 -> 0.7 ms.
  - **Crowd work on a stride, in distance bands** (`think_stride()`,
    `_due()`): who is near (`_find_neighbours()`, the shape query) and a
    slot's correction off the walls are redone every tick within
    `NEAR_BAND` (80 px) of the target, every 2nd tick within `MID_BAND`
    (200), every 4th further out, each monster on its own `_phase`. In
    between it reads the same neighbours where they stand now. Movement,
    decisions and timers still run every tick. At 8x most fighters stand
    120 to 200 px out. `clamp_to_navigation()` asks the map for its regions
    once a tick (`_map_has_regions()`), not once a call.
  - **Two slides a tick** (`MAX_SLIDES`), not Godot's four: slides 4.7 ->
    3.4 ms at 8x. The player keeps four.
  - **A dozer off screen stops** (enemysleeper.gd `view_rect()`): outside
    this game's view plus `VIEW_MARGIN` (96 px) it is `PROCESS_MODE_DISABLED`
    but still drawn, so nothing of it runs. Anything that rouses it (a hit
    through the `engaged` setter, somebody in reach, the sleeper switched
    off) restores it at once; never a shared monster another game runs.
  - **A disabled monster has no body in the physics world** - Godot's
    `disable_mode` default is `DISABLE_MODE_REMOVE`. The sleeper's notes said
    a sleeper kept its collision; measured in 0.67.0, it never did. Stopped
    dozers are the same, which took the 8x collision pairs from 20,000 to
    4,000.
  - **Measured** (container, 3 runs each, holding attack, noisy +-3 ms):
    8x physics 29.7 -> 21.1 ms a tick, frames 184 -> 125 ms, worst 254 ->
    178 ms; 4x physics 11-13 -> 7-10 ms, worst 41-52 -> 18-29 ms, hitches
    2-9 -> 0-1. **Thinking at 40 Hz** (fighters deciding every other tick,
    sliding every tick), tried on the bench only: 21.1 -> 19.4 ms more.
    **Attack turns are the next step only if 8x still needs it on the
    owner's PC** - his numbers first.
  `_test_a_crowd_thinks_in_turns()` holds it.
- **The crypt crowd (0.68.0)** - the owner's 8x video of 0.67.0: 60 fps in
  the open, 8 fps among the crypt's skeletons. Physics 13 to 18 ms a tick
  on his PC against 12.5, and once a tick runs over Godot runs extra ticks
  to catch up (up to 8 a frame), so frames reached 125 ms. On the bench at
  the hall door (1000, 180) the tick was 71 ms, and most of it was not the
  crowd:
  - **The place search** (`_ensure_slot_claimed()`): 160 skeletons without
    a place in the 40-place ring searched every tick (18.6 ms). A monster
    with no place now looks every `SLOT_RETRY_SECONDS` (0.1, jittered);
    giving one up (`_release_slot()`) means looking again at once.
  - **Places inside walls** - round a player in a corridor that is half the
    ring, and those places never fill, so every searcher asked the navmesh
    about them. `_slot_in_wall()` asks once a tick per place, per player
    position (to the pixel) and navigation map, for everybody.
  - **Routes** (`_heading_vector_to()`): `NavigationAgent2D` plans a whole
    new path every time `target_position` is SET, even to the same point.
    Behind walls every skeleton did that every tick (9 ms). Now only when
    the target has moved more than `REROUTE_PX` (8, the agent's own arrival
    distance).
  - **Measured** (container, 3 runs each): the hall at 8x 63 -> 34 ms a
    tick, frames 385 -> 210 ms; the open field unchanged (about 23 ms -
    there the cost is the fighting itself). Tried and not worth it: hurtbox
    monitoring off, monsters' physics interpolation off.
  `_test_the_crypt_crowd_is_cheap()` holds it.
- **A crowd waits its turn (0.73.0)** - the owner, of the 8x stress test:
  "my pc fires up a bit and some lag is going on ... you would think on
  regular absolutely nothing would lag", and "im open to real solutions".
  Timed function by function at the hall door (1000, 180), 8x: of the
  monsters' 14 ms a tick, 10 was the ~150 with no place in the ring, and
  most with a place stood more than 48 px from it - a jam in the doorway,
  every one still steering round its neighbours and sliding into their backs
  every tick (about 80 us each) to move nowhere. Measured and not worth it:
  hurtbox monitoring off, navigation agents off, dozers' brains off,
  physics interpolation off - all inside the bench's noise.
  - **In a jam, it waits** (`baseenemy.gd`, IN A JAM, IT WAITS ITS TURN):
    `_note_headway()` adds up how far each chase step went *toward* where
    the monster is going; under a quarter of what its speed would cover
    over `QUEUE_AFTER_SECONDS` (0.25), with another monster pressed round it
    (`_crowded()`, the neighbours it last looked for), it stands still facing
    that way for `QUEUE_SECONDS` (0.45, jittered), about 5 us a tick instead
    of 80. Shoved sideways round a crowd counts as no headway; chasing a
    player who runs counts in full; a wall with nobody near is left to the
    old escalation in `_record_nav_movement_result()`. Every `QUEUE_TRIES`-th
    (3rd) wait in a row it also gives its place up (`_release_slot()`), so
    a jam still breaks. Attacks come first in the brain, so a monster in
    reach never waits.
  - **A place in one pass** (`_ensure_slot_claimed()`): no dictionary per
    free place and no sort - the lowest score that clears the margin, the
    wall asked only for a place that would win. `Formation.ring_list()` and
    `bearing_list()` hold every place's ring and bearing. The same answer as
    the sort, held by a 60-crowd comparison in the test.
  - **Seven rings were tried and were slower** (181 places for the 8x crowd's
    200): the outer places lay behind the jam and in the crypt's walls, and
    their holders walked at them. `RING_COUNT` stays 3.
  - **Measured** (container, headless, holding attack, 2 runs each): the
    hall at 8x, frames 145 and 132 ms -> 7.5 and 7.4, hitches every frame ->
    6 of 1,334 and 3 of 1,347, physics 25 to 35 ms a tick -> 11 to 13; the
    open field at 8x, frames 18 and 14 ms -> 9.0 and 9.5, hitches 137 of 558
    and 109 of 741 -> 32 of 1,108 and 42 of 1,055; the hall at 4x, physics
    8.1 -> 5.1 ms; 1x unchanged (frames held at 6.9 ms either way).
  `_test_a_crowd_waits_its_turn()` holds it.

`player.gd` reads no keys of its own any more (it has no `_unhandled_input()`),
and `perfoverlay.gd` none either. **A new testing power goes on the panel, not
on a key** - `_test_no_debug_keys_the_panel_does_it()` fails on a function key,
backslash or a debug-key helper in any script, and on a key handler back in
`player.gd`.

### The staff desk had no door

The Staff panel was built, drawn, tested — and **nothing opened it.**
`characterhud.tscn` carried a hidden Staff button, `_add_owner_button()` hid the
whole row from everybody except the owner, and no line anywhere instanced
`staffpanel.tscn`. A mod had no way in. Found while adding the moderation log,
which would have been a second room behind the same missing door.

`_add_owner_button()` now shows the row to `is_staff()` — mod and up — with the
Staff button on it; Owner and Powers stay owner-only. `_test_the_staff_desk()`
builds the real HUD and asks the row who it is for and what the button is
connected to. **Every check before that one was about the panel in isolation,
and every one of them passed.** Same shape as `unauthorized_seen` and the
teleport route: a finished half with nothing joined to it.

What the desk is now, and the rules in it that are not obvious:

- **Players** is a page from the server, not the server. `GET /api/staff/users`
  searches, filters and orders; the panel holds what it was sent and asks for
  more after the server's cursor (`next_after`). It used to fetch every account
  every ten seconds and search them locally — fine at forty players, the heaviest
  request in the game at forty thousand, sent by exactly the people trying to keep
  order while it is busy.
- **Generations, not a busy flag.** A search typed while the last one is in
  flight must win, so each request takes a number and an answer holding an old
  one is dropped. A flag that refused the second request would show results for
  what was typed a keystroke ago.
- **A null cursor is not a string.** The last page's `next_after` arrives as
  `null`, and `str(null)` is `"<null>"` — a name to page after. `read_page()`
  turns every page into what it must be, and "no cursor" also means "no more",
  whatever `more` said.
- **The picked player survives a page that does not carry them.** A new search
  can leave them off the list; the buttons stay aimed at them rather than quietly
  unpicking.
- **Record** is `GET /api/staff/actions?player=&action=moderation` — every
  sanction, note and warning about them, with a tally over the whole record
  on the tab. Item grants and teleports are behind "Show everything" at the
  top of the tab. A note or a
  warning is **staff-only in the strict sense**: the server reads them under
  `can_act_on()`, so a mod never sees what a dev wrote about another mod, and the
  panel never has them to hide. "Log a warning" records that one was given; the
  game sends the player nothing, and the confirmation line says so.
- **Log** is the whole moderation log, filterable by player, staff and kind. The
  kinds come from the server's `kinds`, not a list typed here. A line about an
  account opens that account. **It opens on Moderation** (the server's
  `groups`), with Everything next to it, so the owner's testing - grants,
  teleports, the PvP and maintenance switches - is not what a mod scrolls
  through. **The same thing done again and again is one line**: `fold_runs()`
  folds entries in a row with the same person, action and target, each within
  `FOLD_GAP_SECONDS` of the next, into "boss granted themselves items ×12",
  opened with a click. A server that does not know `moderation` answers 400,
  and the panel asks for everything instead (`_group_refused()`).

The suite hands the real panel answers in the server's shape through the same
function a real answer lands in — `_apply_list_page()`, `_apply_record_page()`,
`_apply_log_page()` — and reads what it drew and what it would ask next
(`_list_params()` and its siblings). The three `Api.get_json` lines are the only
part checked as text, bounded to the function they belong in.

### The GM panel, tidied, live and one tab more (0.112.1)

The owner: "can you update all of my tabs in gm panel" - and, asked what
update meant, all four: tidy and dedupe, a new look, live data, what was
missing. Steps 1-3 of four (the HUD bar is step 4; GM_AND_HUD_PLAN.txt in
the commit folder). `_test_the_gm_panel_tidied_and_live()` (testrunner_9)
holds it; the live parts were watched failing when broken.

- **Every tab a button** (ownerpanel.gd `_build_tab_buttons()`): the tab
  container's own bar showed four of seven with arrows; it is hidden
  (`tabs_visible` false) and a grid of `TAB_COLUMNS` (4) toggle buttons above
  `%tabsscroll` picks the tab and lights with it (`_light_tab_button()` on
  `tab_changed`). TAB_TITLES still names them; the tests read titles as before.
- **One text size**: a Theme with `default_font_size` `TEXT_SIZE` (13) on
  `%ownertabs` - the code-built tabs drew at the staff theme's 16. One heading
  style: `EventsTab.heading()` (11, gold, capitals), on World ("THE STIRRING
  LANDS"), Events ("SCHEDULE AN EVENT", "ON NOW AND COMING"), Health's pages
  (`_head()`) and Guilds. Economy's strip at 13; "Gold flow" is "Flow".
- **Each control in one place**: PvP and Trading moved from Testing ("your
  own character only") to the Server tab under WHAT PLAYERS MAY DO
  (`playrow`); "Kills need the server's count" is the Health tab's alone -
  `receipts_button` is that switch, held to be shown (it throws through
  `toggle_receipts`, so it is never connected twice); the Testing tab's
  item-id row and `_on_item_pressed()` went (the Item catalogue gives, and
  Account's Give item for a player); Gifts ledger is Economy's "Gifts" (made
  in `economy_tab.strip`), Player stats the Health tab's, beside Refresh
  (`health_tab.read_row`; its "as of" line gives way with "...").
- **The height held**: the button grid is two rows where the bar was one, and
  the panel cannot grow (its bottom must clear the menu bar, 644), so the
  Results box's least is 46 (it was 72; it still takes what is left).
- **Live** (step 2): the tab shown is read again when it is picked if its last
  read is over `STALE_SECONDS` (10) old (`_on_tab_picked()`, `read_at`), and
  every `LIVE_SECONDS` (30) while the panel is open (`_live_timer`, started by
  `_on_visibility_changed()`, stopped on close) - `refresh_tab(index)`, one
  read at a time, quietly. Never over what was typed and not sent: the World
  tab keeps edited settings (`WorldTab.edited`, set by its controls, cleared
  by Save or Refresh by hand); the Economy tab's clock is `refresh_live()`
  (the flow and the canary, never `refresh_rules()`, which rebuilds the boxes);
  the Events tab keeps the event picked to call off. Health keeps its own
  clock.
- **Guilds** (step 3, `src/ui/owner/guildstab.gd`, no class_name -
  `GuildsTabScript`, the eighth tab in the grid's empty eighth place): every
  guild (GET /api/guild/list, sorted: name, members, leader; what the one
  picked is), and Rename (new name, the server's rule: 3-12, letters, numbers,
  spaces, ' and -) or Disband (asks twice, `ARM_SECONDS`) with a reason, through
  POST /api/staff/guild. The server had both since guilds came; the game asked
  neither.
- **Not added: an Economy "Supply" page.** GET /api/economy/supply ("is
  every coin accounted for") is what the Canary page's checks already answer.

### The owner's item catalogue, and the owner's level

Day 2: "i need these items as hot keys so i can test - can you create a menu in
hud that allows me to select and spawn items registered in the game that only
owner can use". It was an **Items** button on the HUD's staff row until 5 Oct,
when the owner asked for the testing tools in one place ("set level should be
in gm panel under testing", "the whole items tab should be in gm panel maybe").
The GM panel's **Testing** tab has an **Item catalogue...** button now, and the
catalogue stays a window of its own (`src/ui/owner/itemspawner.gd`), because a
grid of pictures needs more room than the panel has. The button calls the
HUD's `toggle_item_spawner()` through the `hud` group, so the HUD still owns
the window: it is in the HUD's `_escape_windows()` list, so Escape closes
it, and it is the nineteenth window. Since 0.7.5 it also gives to a player
(Give to; see "Give item and Save history").

- **Every item `ItemRegistry` loaded**, so a new .tres is in the menu at the
  next launch. Kinds come from `ItemSpawner.category_of()` - type and equip
  slot, never a list of ids - then tier, then name. The search reads the name
  and the id, any case, every word. Frames are the rarity colour.
- **A click is `/api/staff/grant`**, the same route as the GM panel's Give item,
  with the quantity clamped to the item's stack. How many is read
  through `typed_quantity()` (see the SpinBox trap below). The bag that comes
  back goes through `CharacterData.adopt_granted_bag()`: the same adoption as a
  trade's, without `carry_adopted`, which would announce "Your backpack was
  updated by the server" to the person who pressed the button.
- **"Put gear on"** equips a weapon or armour piece from the cell the grant
  wrote (`carry_positions`), through the ordinary `/api/character/equip`, so
  the class and level gates still refuse and say why.
- **Set level** is in the Testing tab, a `LineEdit` beside the gold and item
  rows: `POST /api/staff/level`, owner only, the caller's own character, XP
  from zero, the maxima the curve gives, full pools recorded as a level-up
  grant, and a `level` line in the staff log. The box takes two digits and the
  panel refuses anything but a whole number 1-99 before asking. The player
  copies the answer with `apply_server_level()` - the server's pools, not a
  refill, so `_fill_all_resources()` keeps its one caller.
- **Set skill** is the row under it (6 Oct, the owner: "full control of my
  stats"): a picker with All skills and the six skills, a two-digit box and the
  button. `POST /api/staff/skill`, owner only, the caller's own character, the
  level with no XP into it, a `skill` line in the staff log. The player copies
  the answer with `apply_server_skills()`, which sets only the six names in
  `GameConstants.SKILL_XP_GROWTH` and pops nothing - a set is not a level-up.
  Damage, the defense tier and attack speed read the skill vars live, so they
  change at once.

`_test_the_item_menu` holds the catalogue, `_test_the_gm_panel_sets_a_level`
the level and the button, and `_test_the_gm_panel_sets_skills` the skill row,
through the panels' own doors - `post_request`, `adopt_bag`, `equip_request`,
`apply_level` and `apply_skills` are Callables the suite swaps for stubs. The
API's `test_ownership.py` O-7 and O-8 hold the two routes. Played as
the owner: level 1 to 22, then a Double Axe spawned and worn in two clicks.

### Every gift the owner makes is counted, and what it came to (0.20.0)

The owner, 10 Oct, after giving the first other player 10,990 Piles of Gold
(274,750,000 gold) by accident, and keeping it: "do not roll back but make a
ledger for anthing i give to players so its accounted for if i ever ask how
much did i inflate my server".

- **The server keeps the ledger** (THE GIFTS LEDGER in the API's app.py,
  `owner_gifts`): every give to a player, every grant to yourself, every gold
  put in from the Testing tab, with what it was worth that day. The gifts
  from before were read back out of the staff log and the gold ledger the
  first time the server started with it, so the 274,750,000 is in it.
- **A gift says what it came to.** `/api/staff/grant` answers `worth`, and
  `ItemSpawner.money_text()` says the money in it: the catalogue's lines are
  "Gave 999 × Pile of Gold (24,975,000 gold) to allmind's tank." and "Added 3 ×
  Gold Coin to your bag (3,000 gold).", and the Testing tab's Give item the
  same. A sword is not money: its line is as it was, and its price is in the
  ledger. A server from before sends no `worth`, and the lines are as before.
- **"What I've given"**, in the GM panel's Testing tab under the item
  catalogue, asks `GET /api/staff/gifts` and prints it into the results box
  (`gift_report_lines()`, a static so the suite can read it): since when it
  counts, everything, to players and to yourself apart, the gold in purses and
  banks now and what share of it the gifts are, by player, and the newest ten
  by the item's name. Piles given and not used yet count as given and are in
  nobody's purse, so when the gifts are more than all the gold there is, it
  says that instead of a percentage in the thousands. A 404 is a server from
  before the ledger: update the API.
- **On the server, without the game:** `giftwatch.py` in the API folder prints
  the same, read only: `sudo -u elusion python3 giftwatch.py --db
  /var/lib/elusion/elusion.db` (add `--player <name>` for one account).
- Tests: `_test_gifts_are_counted` here (the lines with and without `worth`,
  the button, the report in words, more than all of it, nothing yet, an old
  server, anyone but the owner); `test_gifts.py` in the API.

### A co-owner, let in by the owner's switch, and a player's level (0.21.0)

The owner, 10 Oct: "i would promote allmind to owner but there can only be 1
however thats why i want to build another gate that allows him to enter", then
"maybe a switch in my gm panel that gives him access as long as i leave it on
... people want to try the new weapons and i dont mind for first time players
so i also need the ability to set a players level so they can try out the
game".

- **Two keys, both the owner's.** The server's `.env` names who may be a
  co-owner (`ELUSION_CO_OWNERS=AllMind`, beside `ELUSION_OWNER`; no request can
  write it), and the **Co-owners in** switch on the GM panel's Server tab says
  whether they are in now. Only THE owner moves it (`Api.is_the_owner()`); a
  co-owner sees it on, disabled. The line under it is one short sentence on
  purpose - an autowrapped label in a hidden tab measures as a column of single
  words and stretched the panel past the menu bar.
- **On, a co-owner has everything the owner has, except over the owner.** The
  server answers his login and heartbeat `role: "coowner"`, `is_owner: true`:
  `Api.is_owner` means "has the owner's powers" now, so every door on it - the
  Owner and Powers buttons, the GM panel, the catalogue - opens for him, and
  `Api.own_rank()` says which of the two he is. He wears **CO-OWNER** in the
  owner's gold (`Nametag.BADGES`); the crown is the owner's alone. God mode and
  the always-roll switches are his (`GOD_MODE_MIN_ROLE` is `"coowner"`). The
  rank lists - chat, the staff desk, the GM panel - read `Api.RANK_ORDER`, and
  the rank picker offers only `Api.GRANTABLE_RANKS`. The desk offers the owner
  a kick on him, not a demotion that would not move him.
- **The doors follow the switch while he plays.** The HUD listens to
  `Api.identity_changed`: switched on, the Owner and Powers buttons appear on
  his next heartbeat; off, they go, with the GM panel and the catalogue if open
  (`_on_rank_changed`). The server refused him the moment it moved.
- **Set level beside Give to**, in the item catalogue: a name, a level, Set
  level, then the weapon. `POST /api/staff/level {username, level}` sets the
  character they are playing, takes a snapshot first (Save history can put it
  back - "before a level change"), puts a line on their record, and signs their
  game out so it loads the level. Not on the GM panel's Account tab: one more
  row there pushed the panel past the menu bar. Your own level is still the
  Testing tab's.
- **The gifts ledger** button is "Gifts ledger" now (it was "What I've given"),
  because it is a co-owner's gifts too: with more than one giver it says who
  gave what, and "(by AllMind)" on each of the newest lines.
- Tests: `_test_coowners_and_their_levels` (the rank, the badge, the switch for
  the owner and for him, nobody named, an old server, the rank picker, the
  doors following the switch, Set level, the ledger by giver);
  `test_coowner.py` in the API.
- **0.21.1: the Credits byline is "a game by Robert and AllMind".** The owner,
  of AllMind: "he built my inventory and helped me with ui a bit" - there when
  the game began, and back as co-owner. The website's About page says the
  same (the team chapter and a credits card).

### Player stats on the GM panel (0.47.0)

The owner, after "they log in noone is here it is pretty discouraging": "build
this and add it in my gm menu as a button somewhere". The question it answers
is why new players leave, from rows the server already keeps (the API's
`playerstats/` package and its CLAUDE.md, "Player stats").

- **The way in**: a **Player stats** button at the top of the GM panel's
  Server tab (`OwnerPanel.stats_button`, made in `_ready()` like the World
  tab), which asks the HUD (`open_player_stats()`) - the save history's
  route. Out of the game it says so in Results.
- **The window** (`StatsWindow`, src/ui/owner/statswindow.gd and
  scene/ui/owner/statswindow.tscn): read on opening and by Refresh, with a
  picker for how far back a player signed up to count as new (7, 30, 90
  days). It sends `offset` from `LocalTime.bias_minutes_at()`, so the owner's
  days start at their midnight.
- **In words** (`report_lines()`, static, what the suite reads): the
  players, the new players' road (signed up, made a character, killed a
  monster, level 5, level 10, came back, still around a week later, minutes
  to the first kill), **the biggest drop** worked out here - the step that
  lost the most new players, the one to look at first - where the ones who
  stopped stopped (how long, how far, which area), day by day, the monsters
  most and least hunted, and the classes. add_text only: an area's name is
  the server's word.
- **A window the HUD owns**, so it is on `_escape_windows()` and freed with
  the rest; the suite's window lists have it (twenty-four windows then).
- `_test_player_stats_window`; `test_stats.py` on the server.

## The Health tab: the live server on the GM panel (0.78.0)

The owner, 24 Oct, of four next steps after the swarm (send each game only
the players near it, watch the live server, test on the real machine, let the
server referee every kill): "work on this or if you have a even better idea
lets hear it". The better idea: measure first. The droplet's plan includes
1,000 GiB of outgoing data a month, and 128 in one area send about 13 MB/s -
some 32 TiB a month held - so the trigger for sending only what is near is
the bill, and nobody could see it. Now the GM panel can.

`src/ui/owner/healthtab.gd` (`HealthTab`), the seventh tab, after Economy;
built like the Economy tab - made in code, pages that take turns,
nothing scrolls, every page no taller than the other tabs. It reads
`GET /api/server/health` (the API's serverhealth/; its CLAUDE.md, "The
server's health") when the panel opens, on Refresh (the kill receipts read
fresh, `?fresh=1`, and what it read said in Results) and every
`REFRESH_SECONDS` (30) while it is on screen (`is_visible_in_tree()`).

- **Players**: online, in an area, the biggest crowd; the most today and this
  week; the tick (steady is ten a second with no late beat).
- **Data**: data going out a second - the machine's own network and the
  game's sockets' share; the month at this week's rate against the 1,000
  GiB, and what past it would cost (green, then amber at half, red past it);
  the data guard (0.79.0, below); whether one area needs sending only what is
  near yet (the server's verdict).
- **Machine**: the load, memory, disk and database size, the three slowest
  routes by p99 (one gunicorn worker's view, as /api/metrics).
- **Receipts**: "Kills need the server's count" - the week's kills put to
  the server's own count (killwatch.py's), a verdict in a sentence (ready,
  or what it waits for: a week of books, 200 kills, 98% backed, no monster
  the books never see), the monsters never seen by name, and the switch.
  **One switch, two places**: the Health tab's throws it through the
  Testing tab's own `_on_receipts_toggled()` (owner only, the password asked
  again), and `_show_receipts()` sets both from whatever the server says.
  While the oldest build allowed in is below `Combat.RECEIPT_BUILD` it says
  to raise Old versions must update first.

A server from before 0.78.0 answers 404 and the tab says to update it; a
server whose presence.py is still the old process says it has not written a
minute. `_test_the_gm_panel_health_tab`; the tab titles in
`_test_the_gm_panel_is_a_window`.

**THE DATA GUARD (0.79.0).** The owner: "i do not have that kind of budget i
need to keep under specifications because i will go bankrupt fast". The
server holds the month's data under the droplet's plan itself (the API's
CLAUDE.md, "The data guard"): full, then other players' steps at half rate,
then at most 16 players seeing each other in one area (the rest in a second
room of it, "field#2", with monsters of their own), then everyone alone.
Nothing changes in the game for it: a player moved between rooms is sent the
"leave"s, "join"s and "lead" a game already handles, and its game takes the
monsters over where they stand when it is alone. The tab now has four pages
- Players (and the tick), **Data** (data out, the month, the guard's level,
the month counted and what it can still send, nearby-only sending), Machine,
Receipts - with Refresh under the page buttons (`guard_text()`).

## The damage meter (0.81.0)

GM panel > Testing > **Damage meter** (a CheckButton made in code under
Performance, `ownerpanel.gd` `_add_meter_button()`). It opens
`src/ui/owner/damagemeter.gd`: a CanvasLayer built in code, on the root so it
stays open across areas (`shared()`), preloaded rather than a class_name.

- **The server's count, not this game's**: `Presence.watch_damage(on)` sends
  `{"t": "dm", "on": ...}` (said again on every welcome); presence.py answers
  once a second with the room's hits the books counted and who dealt them
  (api/CLAUDE.md, "The damage meter"). `Presence.damage_meter` hands each report on.
- **Rows**: DPS over the last `RECENT_SECONDS` (5) and over the fight since
  Reset (first report to last, plus the second the first covered), total,
  biggest hit, and the server's allowed DPS for that character. A hit the books
  held down to the character's bounds counts as booked, and the rest shows as
  "held" in red. Filters: Everyone / Just me; All monsters / Bosses only.
- **0.81.1, the owner: "make this even better"**: solid (0.97 - at 0.88 the
  windows behind showed through in patches); a fight line (length, everyone's
  total, group DPS); a bar under each row as long as its share of the top
  total, in its class's colour (`CLASS_COLOURS`, drawn on the grid after it
  sorts); Share; Limit as the fight's DPS against what the server allows,
  green under 90%, yellow to 100%, red past it or "held"; a tooltip on every
  heading; **Copy** puts the table on the clipboard as text; the window
  remembers where it was dragged (`last_position`) while the game runs.
- **Static and tested**: `fresh_state()`, `add_hits()`, `rows()`, `summary()`,
  `limit_share()`, `clock()`, `as_text()`, `number()`; `_test_the_damage_meter()`.

## The fight log (0.82.0)

The owner, 25 Oct: "i need to document the progression of battles to fine tune
my system ... the main point is statistics that i can improve upon". The damage
meter's **Fights** page (`src/ui/owner/fightlog.gd`, pure statics plus the
`Chart` inner class; damagemeter.gd holds the state and the page).

- **A fight starts with the first hit the meter hears and ends after
  `QUIET_SECONDS` (10) with none**, or on Reset, or when the meter shuts (the
  server stops reporting to a shut meter, so only fights fought with it open
  are logged).
- **The record** (`finish()`): when, where, length; a row a player - total,
  DPS, best `PEAK_SECONDS` (5), hits, average and biggest hit, held, limit used;
  every kill timed from its first hit to its death (the server's "m" and "k",
  api/CLAUDE.md "The damage meter"), bosses first, at the health they died
  with (scaled); and each player's damage each second.
- **Kept**: the last `KEEP` (10) in `user://fights/log.json`, and each as a CSV
  beside it (`csv()`, `save_csv()`) - not on the web build, where Folder is
  hidden and Copy is the way out. The meter's `log_path` / `csv_folder` are
  settable so the test runner never writes into the owner's own log.
- **Compared**: tick up to `COMPARE_MOST` (3); a chart each (DPS over time,
  the top four players, smoothed over five seconds, in class colours), then
  `compare_rows()` side by side. The page scrolls past 70% of the screen.
- **How it looks** (the owner: "needs to visually appealing for me and more
  refined", then "its too big"): ONE VIEW AT A TIME under three buttons -
  **List**, **Chart**, **Table** (`show_view()`, `fights_view`) - under a status
  line (a red dot while recording) with Copy and Folder. Picked fights are
  shown OLDEST FIRST as **A, B, C**, each in its own colour (`SLOT_COLOURS`)
  wherever it appears. List: a row a fight, clicked to pick. Chart: one
  `FightLog.GroupChart`, the group's DPS through each picked fight
  (`group_line()`, smoothed over 5 s) on one clock, a dashed line in its colour
  where its boss fell, and a legend. Table: `compare_cells()` - every number
  after A with its change from A, green where better and red where worse
  (`BETTER`: group DPS, best 5 s, boss kill time, held), the best of a row on a
  green ground; `KEY_ROWS` until **More rows**.
- **What else a fight keeps** (the owner chose all three of: steadiness and
  uptime, damage by element, event markers): a player's **Uptime**
  (`uptime_of()`: the seconds it dealt damage over its own first-to-last hit -
  low is dodging, walking, waiting; a projectile in flight still counts) and
  **Steadiness** (`steadiness_of()`: 1 / (1 + spread / average) over the seconds
  it dealt any - low is burst or luck); its damage **by element** (the sixth of
  a hit, the element the game sent, after the target's resistance; -1 unknown);
  and the fight's **events** (`event_text()`: a boss grew or shrank as players
  joined or left it, a player joined, left or fell - presence.py METER_EVENTS).
  The table gains Uptime and Steadiness (group means); a fourth view,
  **Players**, shows one picked fight a row a player; **Events** on the Chart
  view marks each on the timeline (^ v + - x, in the fight's colour) and lists
  the first `EVENTS_LISTED`. CSV and Copy carry all of it.
- **One player on the Chart**: click a name in the Players view (`focus()`)
  and the Chart shows only that player's damage (`player_line()`) through each
  picked fight, matched by user id; the title reads "Damage meter: <name>",
  the legend gives their class, DPS, best 5 s and uptime in each fight (or
  "not in this fight"), and **x Group** beside Events brings the group back.
- **A fight's id is its start in milliseconds**, and close_fight() moves one
  that matches a kept fight on by one: Reset can end a fight and start the next
  inside a second, and two fights with one id were picked and drawn as one.
- Tested: `_test_the_fight_log()`.

## The enemy meter, phase 1: damage TAKEN (0.83.0)

The owner's agreed plan: what the monsters do to the players, beside what the
players do to them. The `"hp"` a state carried was a whole percent, for name
plates - too coarse - so each game sends **running totals**, and the server
turns them into each second's share (api/CLAUDE.md, "The damage meter").

- **Counted where the health moves**, into `Presence` (an autoload, so a
  revive's new player does not start the totals again): `take_damage()` counts
  `reduced_amount` (after armour and resistance) once `hp` has moved -
  `Presence.note_taken(amount, element)`, which also keeps the biggest hit since
  the last state and a total by element number; god mode returns first and
  counts nothing. `heal()` counts `actual_heal` (Withered applied, only what was
  missing) - potions, healblob, healaura all land there; `_tick_regen()` counts
  its own **regen**. NOT counted: the level-up refill, loading a save, max-health
  clamps, the owner level tool, a respawn.
- **Sent in every state** (`state_for()` / `send_tick()`): `dt` taken, `dh`
  healed, `dr` regen, `hpa`/`hpm` real health and most; and, off the
  comparison like the clock, `dx` the biggest hit since the last state (once)
  and `dte` the by-element totals only when they moved. A new link sends every
  element again (`_sent_by_element` cleared). A total past `METER_TOTAL_MOST`
  starts again; the server takes that as a new baseline.
- **The fight log** (`add()`, the report's `"tk"`): a player who took damage
  joins the fight (named from `"who"`); one in it has every second kept, so
  their health runs through it. Being hit starts and keeps a fight going like
  hitting does; a heal alone does neither (`took_any()`). A record's row gains
  `taken`, `taken_ps`, `biggest_taken`, `healed`, `regen`, `lowest` (-1 none
  heard), `danger` (seconds under `DANGER_SHARE`, 25%), `deaths` (its "fell"
  events) and `took` (by element); the record gains `taken_timeline`,
  `heal_timeline` and `health_timeline` (lowest health each second, 0-1,
  carried over quiet seconds - `health_line()`). CSV and Copy carry it; a
  fight from before 0.83.0 shows "-".
- **Players** gains a second table under the first (one row of fourteen ran
  off the screen): Taken/s, Biggest, Healed, Regen, Lowest, Danger, Deaths,
  Took (`TAKEN_COLUMNS`).
- **Chart: Taken** - the group's taken dashed in each fight's colour; with one
  player focused their taken dashed, their healing dotted (`taken_line()`,
  `heal_line()`, smoothed like the rest), and a strip of their health under the
  chart, a row a fight, red under 25% (`GroupChart.set_taken()`). Heal and
  damage are two lines, never netted.
- **Phase 2, with the element kits**: "what hit me" - which monster and which
  attack, for a per-attack breakdown.
- Tested: `_test_damage_taken()`.

## The enemy meter, phase 2: what hit me (0.85.0)

Every hit on a player says where it came from, "<monster>:<attack>"
(`src/shared/hitsource.gd`): the monster is its profile's file name (the
catalogue's id), the attack the volley's kind (frost, helix, ring, pincer...),
the shot's scene name without its element word (arrow, orb), "swing",
"spike", "pool", "burn". Without a new argument on `take_damage()`:

- **A shot** carries it as the meta `HitSource.HIT_META`, set by
  `BaseEnemy.spawn_projectile_node()` (and by hand for the vine, the boss's
  spikes and burning floor, a slime ball's pool), and calls `blame_node()`
  the line before `take_damage()`.
- **An orb** is stamped as it spawns (`BulletField._source`, from
  `HitSource.stamp`, which each `fire_volley()` and the kits set) and
  BulletZone blames it as it lands. Later beats keep their volley's stamp
  (`HitSource.later()`: the boss's `_on_beat()`, the kits' `_later()`); a lob
  and a wake carry theirs (`source`).
- **A swing, a gate, a burn** blame directly.
- `Player.take_damage()` takes the blame first (`take()`), so a hit that
  lands nothing leaves none for the next; nothing blamed is "unknown:hit".
- `Presence.note_taken(amount, element, source)` keeps [hits, damage] a source
  (at most `SOURCES_MOST`, then "other:other"), sent as `dts` only when it
  moved. The server's report row gains it eighth, and `"sn"` names the
  monsters. The fight log keeps `hit_by` a player ([source, hits, damage],
  most first) and `names`; the Players view gains a third table (each
  player's top `HIT_ROWS`), and CSV and Copy carry it all.
- Tested: `_test_what_hit_me()`.

### Spawn: any monster round the owner, in any area (0.151.0)

The owner: "i need a gm tool to spawn enemies into the map or skip time",
then, of the stress test (Big Field only): "stress test douse not work on
minigame ... i could test certain mobs like archers only or slimes or bosses
or elites and i can measure out better".

- **GM panel > Testing, the row under the stress test** (ownerpanel.gd
  `_add_spawner()`, `spawnrow`): a picker of every monster scene
  (`spawnpick`, by kind then name, a separator between kinds), how many
  (`spawncount`, 1 to `GmSpawner.MOST`, 200 a press), **Spawn** and
  **Clear**. The ON strip says "Spawned N" while any stand.
- **The panel is at its height limit**: its scene's 629 px must hold its
  tallest tab and clear the menu bar on a 720 screen (testrunner_5, "its
  default size holds its tallest tab"). So STRESS TEST's head is on its own
  row now, and the spawn row has no head (its tooltip says what it is) -
  626 tall, 358 wide. A new Testing row has to give room back somewhere.
- **src/world/gmspawner.gd** (no class_name): `catalogue()` reads
  scene/enemy/ with `ResourceLoader.list_directory()` (an exported build
  too) and names each from its file - an element and a kind (`label_of()`:
  "windbushsniper" is "Wind archer", "bossenemy" "Dark boss"). `spawn()`
  puts them `NEAR` to `FAR` (120-320 px) round the owner - on the
  navigation where the area has one, on the Endless's floor in the Endless
  (endlessrun.gd `on_floor()`) - in ysortworld/enemies, after the owner
  (`notice_range` and `leash_range` `NOTICE`, 900). `clear()` frees them.
- **Test copies, worth nothing**: the stress test's mark (stresscrowd.gd
  `META`), so `get_enemy_id()` is "" (no kill report: no XP, no bag, nothing
  for the kill ceilings or the Endless's chest), never shared by
  monstersync.gd, never counted by the respawner. In the group `gm_spawned`;
  gone at Clear or with the area.
- Skipping time (an Endless stage jump) is not built: his call, later.
- `_test_the_gm_spawner()` (testrunner_11).

### Props added and taken away: Copy, Delete and the props box (0.188.0)

The owner: "having the power to add props to any scene would benefit me a
lot if adding monsters or something i will do here because its a huge
server change but simple things like props should be managable", then "yes
please improve and upgrade on it as needed", and of the box's pictures:
"some of the props are off screen etc make symetrical". Move things
(movetool.gd) now adds and takes away, still only from Godot (F5).
- **Copy** (bar button: one tile off, chosen; **Ctrl+D**: the thing under
  the mouse, carried until a click). **Delete** (button or Del): out of the
  tree, kept for Undo. A server sign is copied and deleted in its own
  editor. New names: the base name plus the next number free among the
  children, the file and the taken-away (`free_name()`).
- **Props** opens the box (src/ui/owner/propbox.gd, right side): "Here
  already" - one of each kind in the area (`kind_key()`: its scene, or its
  picture), placed as a copy - then every prop scene of scene/crypt,
  scene/plants, scene/walls and scene/interactables, placed as a new
  instance. SKIP: building parts, lever, loot bag, spike door, teleports,
  the anvil (one each in town and Forge) and sign.tscn (signs are the
  server's). A search keeps the names holding its words. Pick one: it is
  in the hand see-through (CARRIED_ALPHA), lands on the tile grid, and each
  click places another until right-click or Esc.
- **Pictures**: each prop stood in a 192 px cell of one SubViewport (shrunk
  only to fit, physics interpolation off on its holder - otherwise it is
  drawn where it was added, not where it was put), scripts, sounds, lights
  and particles taken out; one frame drawn; each cell cut to
  `get_used_rect()`, scaled to 56 px (up to 4x) and centred in 64
  (`picture_of()`). None in a headless run.
- **Save** (src/ui/owner/scenetext.gd, the file read as sections and
  joined back byte for byte): copies first (`copy()`: the node and all
  under it, its [editable] lines and connections, new unique_ids read
  digit by digit - `to_int()` on the rest of a header line takes the
  ExtResource id's digits too), box props (`add_instance()`: the scene's
  [ext_resource] reused or added as "move_N", the node as the parent's last
  child), moves (`set_position()`), deletions (`remove()`: the subtree, its
  connections and [editable] lines, and any resource only they used). Says
  "Saved 2 moved, 3 added, 1 taken away". After a Save, Undo starts again.
- Undo kinds: move, add, delete. Done with changes asks once, then puts
  moves back, frees the new and re-adds the taken away.
- `_test_props_added_and_taken_away()` (testrunner_14): the text edits,
  Godot loading the written file, copy, the box's hand, delete, undo, save,
  Done, the box's entries and search. The existing member-shadowing scan
  caught a local `box` in rect_of() hiding the new member.

### Move things' Save, without a warning (0.187.2)

The owner's Errors tab, running from Godot: "GDScript::reload: The local
variable "done" is shadowing an already-declared function at line 530".
movetool.gd's save() kept retext()'s answer in a local called `done`, the
name of the Done button's function; it is `written` now. Only a warning -
nothing behaved wrongly - but the editor shows it on every run. The headless
suite never sees GDScript warnings (they go to the editor's debugger), and
`--check-only` cannot compile a script that names an autoload, so a name a
script already uses is worth a second look by hand.

### Move things: the owner drags the world, and Save writes the scene (0.187.0)

The owner: "i was wondering if i could have the power to move objects like
houses signs chest or firepit in the game and being able to save after I
move stuff instead of having to move in in godot just drag and drop with my
mouse ... like the sims". GM panel > World > **Move things**
(src/ui/owner/movetool.gd, a CanvasLayer at 70 added to the area).
- **Only in a game run from Godot (F5)**: Save writes the area's .tscn
  through res://, which an exported game cannot. `refusal()` says why not
  (not the owner, not from Godot, nothing here); the World tab's two lines
  beside the button say it too (MOVE_HINT). Its row is where the Events
  line was; that line (TO_EVENTS) moved beside the heading - a row more made
  the panel a pixel taller than allowed.
- **What moves** (`things_in()`, `movable()`): the children of
  ysortworld/props and ysortworld/interactables, and the server's signs
  (signboard children with `sign_id`), which go to the server as they land
  (PUT /api/world/signs/<id>, as the sign editor's Move here). Not levers or
  arrival markers (gamedata.json keeps their spots) and not doors (a
  `destination_scene`, `destination_scene_path` or `target_spawn_id`).
- **Picking** (`thing_at()`): a drawn pixel (Sprite2D.is_pixel_opaque) beats
  an empty corner of a rectangle; between two drawn, the one in front (higher
  y); between two corners, the smaller. `rect_of()`: the sprites, else the
  shapes, else 16 px around the spot.
- **Dragging**: whole ground tiles from where it was picked up (`grid_of()`,
  the area's ground tile set: 16 in town, 32 in the forge), Shift to the
  pixel. Ctrl+Z undo, Esc or right-click mid-drag puts it back, Ctrl+S
  saves, Esc otherwise is Done. A full-screen sheet takes every click, so
  picking up never attacks (player.gd reads only clicks no window took).
  Moved and unsaved: a green edge; the hovered or dragged thing: a gold box
  with its name (and spot while dragged). Done with unsaved moves asks once,
  then puts them back.
- **Save** (`retext()`): finds each moved thing's [node] header by name AND
  parent, rewrites its `position =` line or adds one after the Node and
  CanvasItem properties (BEFORE_POSITION), keeps CRLF if the file has it,
  writes numbers as Godot does. Nothing else changes. Then the game's cached
  copy is read again (`ResourceLoader.load(..., CACHE_MODE_REPLACE)`, which
  refreshes the PackedScene AreaRegistry holds, in place - 17 ms in the
  sandbox), so coming back shows the new spots. **In Godot: Reload, and do
  not save the open scene over it.** An area with a NavigationRegion2D (the
  fields, the forge): the status line says to bake it again.
- `_test_move_things()` (testrunner_14): the file edits line for line,
  CRLF, numbers, what moves in the real town, picking, tiles and Shift, Esc,
  Undo, Save into a user:// copy, a sign's PUT, Done twice, the forge's
  32 px tile, and the World tab's row.
- Sandbox lesson: a probe run with `--script` (a SceneTree) has no autoloads,
  so a script naming Api fails to compile, and the probe then never quits -
  run such probes as a scene in the project instead.

### The sign pen, dressed (0.186.1)

The owner, with a picture of the first pen: "double check if i change these
the server keeps it", and "upgrade the ui for me". The server keeps them:
`world_signs` rows in the database, which an update backs up and never
resets, and the starting signs are put in once only (`world_signs_seeded`),
so his words are never written over (the API's test_signs.py SG-1: a second
boot adds none, a sign taken away stays away).
- **The pen** (signeditor.gd, THE PEN, DRESSED): a header like the GM
  panel's - "Sign 5" or "A new sign" in its gold, "Elusion - everyone sees
  it" under it, a × (Esc) in place of Close; **WHAT PLAYERS SEE**, the
  words in a sign's own box (the theme's panel, white at PREVIEW_SIZE) on
  a dark ground, live as they are typed; WORDS; "Ctrl+Enter saves" beside
  the count, amber from NEAR (90%) of a limit and red past it; Save in
  gold, Move here and Copy, Delete in red at the far end; what the server
  said; "Everyone sees a change within about 10 seconds."
- **Held by the right edge** (anchors 1, `offset_right` -EDGE, growing
  left): placed by `size` it was placed before its layout had its width and
  ran off the screen.
- Tests: `_test_the_world_signs()` gained the header, the live preview, the
  amber count, the right edge, Ctrl+Enter and the ×.

### Infinite mana: the switch in the GM panel (the same 0.180.0)

The owner: "i also need a infinite mana option in my gm panel". `%manabutton`
("Infinite mana", "Mana never runs out.") in the Testing tab's switch grid,
the last cell; `GameState.infinite_mana`, transient as `god_mode` is, on the
ACTIVE strip as "Mana".

- **Player's `mana` is a setter**: while the switch is on, with the rank
  (`Api.GOD_MODE_MIN_ROLE`) asked every write, any write is `max_mana`. So
  every class's every cost - spells, the aura, the axe barrier, Dynamite, the
  tank's drain - is put straight back where it is spent, and a cost check
  later in the same tick still passes. No spender was touched.
- **Cooldowns still hold.** Mana is the client's alone (the server keeps
  none), so nothing changes on the server.

`_test_infinite_mana()` (testrunner_14).

### The GM panel's tabs as rows (0.168.13)

The owner, of five GM panel tabs in turn: "need to fix this screen"
(Health), "we need to improve ui on this" (Guilds), "upgrade this screen"
(Account), "upgrade this 1 also" (Events, then Economy). One look for
all: a name at the left, its value at the right, colour only where it
means something (green fine, amber watch, red act), headings at 11.

- **The rows helper** is `HealthTab.fill_rows(grid, rows, sentence)`:
  each row `[name, value, colour?]`, the value right-aligned and wrapping
  at 150 min; the sentence is the grid's tooltip. `HealthTab.row_value()`
  and `row_colour()` read them back (the suite does). Guilds, Events and
  Economy use it too.
- **Health** (healthtab.gd): each page is grids (`players_grid`,
  `tick_grid`, `data_grid`, `guard_grid`, `machine_grid`, `routes_grid`,
  `receipt_grid`) built by static `*_rows()`; the month has a bar
  (`month_bar`, `month_fill`, `share_colour`); presence gone quiet is
  `players_note`, red, above the last rows. The old sentence functions stay
  (tooltips, Results). "Read 20:20 · every 30 s" beside Refresh.
- **Guilds** (guildstab.gd): the picker says "The Can (5)"
  (`pick_text`); `about_grid` rows Leader, Members, Founded (date and
  ago), Founded by. `name_check()` holds the server's GUILD_NAME_PATTERN
  as it is typed (`name_check_label`; Rename waits for one that fits).
  Disband has its own red part with `disband_note`; its second-press
  line is "Press again to disband NAME."
- **Account** (ownerpanel.tscn/.gd): ONE name box again -
  `%movenameinput` is gone; Bring here and Go to (`moverow`) sit under
  View account and read `%usernameinput` (`_move_name()`); Enter no
  longer brings. Ban and Unban have no filled boxes (SB_safe is gone;
  SB_danger stays for maintenance), their words red and green.
  "blank days = for good" (`%sanctionhint`) beside the heading.
  `%rankhint` says what the rank picked can do (`RANK_SAYS`,
  `_on_rank_picked`). "ONLINE - N"; Bring everyone under the list, red.
  The separators are 2 px gaps; `onlinescroll` 48 min, so the tab fits.
- **Events** (eventstab.gd): Refresh and Report on the top row with the
  count; the form is a grid with What, Whose, Starts, and "At" (the hour
  and minute, `time_row`, shown only once a day is picked - beside the day
  they made the panel too wide), Lasts with the name. `plan_label` says
  what Schedule would set (`plan_text()`). On and coming is `on_grid`
  (`list_rows()`, on in green); the last that ended is `ended_label`.
  `cancel_pick.fit_to_longest_item = false` (a long name widened the
  panel).
- **Economy, Canary page** (economytab.gd): `canary_when_grid` ("Last
  hourly check", amber when stale or never); `canary_when` is only the
  note (`canary_note_text()`); `canary_checks` is a VBox of rows from
  `check_rows()`: `check_name()` in plain words ("Gold adds up"), holds or
  BROKEN, the numbers under it through `with_commas()`. A broken verdict
  names the checks: "BROKEN: 1 check failed - Gold adds up."
- **Everything fits 370 x its tallest tab**: each page measured busy as
  well as quiet (the fit test only reads the busy Health state - the first
  rows version was 385 wide there).

Tests: `_test_the_gm_panel_health_tab()` (testrunner_4), the Guilds part
of `_test_the_gm_panel_tidied_and_live()` (testrunner_9),
`_test_move_players_from_the_list()` (testrunner_6), `_test_world_events()`
(testrunner_3), the canary in `_test_the_gm_panel_economy_tab()`
(testrunner_4).

