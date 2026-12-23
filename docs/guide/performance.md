# Guide: performance

Covers draws, hitches, the readout, the Testing Ground.
Search this file for a heading; do not read it whole.

<!-- The sections below are moved word for word from CLAUDE.md (0.194.5). -->

### The map's key, and sleepers off the engine's frame lists (0.135.0)

The owner: "still need the color chart for enemies on side of map", then a
screenshot of the readout in the chip's Big Field at 16x - 8,604 monsters,
8,462 asleep, 36 fps, "process 39 ms".

- **The key (mapscreen.gd, THE KEY).** `_build_key()` moves `%mapframe` into
  a row (`maprow`) with `mapkey` to its right, `KEY_WIDTH` wide. A row per
  element in `KEY_ORDER` (the Big Field's wings in order, physical last):
  its dot as the map draws it but bigger, its name, and how many of it you
  can see now - counted in `_draw_monsters()` as the dots are drawn, so
  only the alive on explored ground (`_count_key()`); none dims the row.
  In the Big Field each says its wing (`key_where()`: Lands.WINGS, and
  `KEY_WHERE` for lightning, poison and physical), the stirring one in
  gold. Then the boss, your party, you. Hidden where no monster is.
  `_test_the_map_key()` (testrunner_10).
- **Why 16x was slow.** PROCESS_MODE_DISABLED stops a sleeper's code, but
  Godot keeps every node whose process flags are on in its frame lists and
  steps over each one every frame and physics tick: about 20 nodes a
  monster. Benched in the container (zz/benchparts.gd, sandbox only), 8,668
  monsters at 16x: 22 to 62 ms a frame as it was, 6.9 ms with the
  sleepers' flags off - the same as taking them out of the tree. The
  sleeper's own round was 0.8 ms.
- **enemysleeper.gd, OFF THE ENGINE'S FRAME LISTS TOO.** `put_to_sleep()`
  switches off every process flag of the monster and its nodes and keeps
  the ones that were on (`FLAGS_META`); `_wake()` turns just those back on
  (`flags_on()`). Never the monster's own physics flag: that is the welcome
  story's switch (field.gd), kept separate as before. Born asleep (the
  stress copies, the swell: put to sleep before add_child), the flags go
  off once it is ready. `_test_far_enemies_sleep()` checks all three.

### The readout's lag points, markers and verdicts, and the lag tests (0.138.0)

The owner's 0.137.5 video of the Boss Arena in his browser: 60 fps, draw
calls steady at 300-345, and bursts of 31-40 ms frames, all in "drawing",
about every 5-10 s. Then: "can we upgrade the test to analyze the lag
points surely there is a method to doing this more efficiently", and of
the graph, "make markers showing what is great and what needs to be fixed".
Which part of a frame was slow does not say what happened in it, and a
browser cannot time the graphics card.

- **Marks** (perfoverlay.gd `mark(kind, count)`): the game says what it did
  in a frame, at each place that does a lot at once - `boss casts`
  (`_cast_stalagmites_from_cast()`), `boss volleys` (`fire_volley()`),
  `spikes appear` / `rise` / `go` (bossprojectile.gd), `pools land`
  (acidpuddle.gd), `monsters appear` / `die` (BaseEnemy `_ready()`,
  `_die()`), `loot bags` (lootbag.gd), `shaders warm` (shaderwarm.gd since 0.156.0; spikefx.gd before),
  `key or click` (the overlay's `_input`). `MARK_LETTERS` gives each a
  letter. Nothing while the readout is off. **A mark belongs to the frame it
  was made in**: the frame starts at its first physics tick, and the marks
  so far are set aside there (`_marks_ended`); a frame with no tick ends
  them at `clocked_frame()`. Input is handled before a frame's ticks, so a
  key's mark goes with the frame whose waiting it is counted in, as
  `pressed` always has.
- **Each frame** carries its marks and what it changed in what is drawn
  (`_note_drawn()`: draw calls, triangles, graphics memory - the renderer's
  numbers at the overlay's `_process` are the frame just ending).
- **Lag points** (`lag_rows()`, `lag_base()`): every kind, the frames with
  it and those that hitched, and which part the hitches were mostly in;
  beside them the frames with nothing marked. The likeliest cause first.
- **Verdicts** (`verdicts()`): GREAT - frames on time (95%+), scripts and
  physics well inside (under a quarter of the frame, under 40% of a tick);
  FIX - the kind that hitched in `FIX_RATE` (20%) of its frames and
  `FIX_TIMES` (5) times the unmarked rate, or, when none does and over 2%
  of frames hitch, the unmarked frames ("nothing marked" - the whole frame
  is slow, not an event); WATCH - the next at 5% and twice the rate.
- **The panel** (perfpanel.gd): a marker over each hitch in the graph - the
  letter of its likeliest mark ("?" for nothing marked), on its part's
  colour, a stem to its bar, two that would touch drawn as one; a key under
  the graph; GREAT / FIX / WATCH lines; a LAG POINTS section (the
  likeliest `LAG_SHOWN`, 3); each spike's second line its marks and
  changes ("spikes rise ×12 · draws +1"). `SPIKES_SHOWN` 3 now, so it all
  fits a 720 screen (700 px at most). Long lines are cut with "…"
  (`_fit()`). Copy has every lag point, the verdicts, and each spike's
  marks.
- **Lag tests** (lagtests.gd; GM panel > Testing, one row under the
  switches: LAG TESTS, Rings, Sparks, Pools, Lights): hide the spikes'
  rings, sparks or pools (spikefx.gd `show_tests()`), or put out every
  light in the area (Light2D.enabled, the old state kept and put back).
  Drawing only, transient, on the ON strip and in the readout's title
  ("test: rings off"). Kept through a change of area (spikefx.gd reads
  them; AreaRegistry puts the lights out again).
- **The Testing tab had three pixels to spare**: the window holds its
  tallest tab and must clear the menu bar, so the six switch hints went to
  one short line each (tooltips say the rest), short enough never to wrap
  even at the width a hint is first laid out at - a hint wrapping only on
  the first frame made the window test read two heights.
- **My bench reads the same**: zz/benchspikes.gd THREE with READOUT=1
  prints the readout's spikes, lag points and verdicts. In the container
  (software GL) every frame is slow, so it says "nothing marked" - true.
- **Found on the way**: `_test_no_debug_keys_the_panel_does_it` failed
  since 0.137.3 gave the overlay an `_input` (for presses); it now checks
  that `_input` reads no key.

`_test_the_lag_points()` (testrunner_11).

### A boss's spikes drawn together: rings, sparks and pools (0.137.5)

The owner: "the issue is when 16 spikes raise up leave poin clouds ... and
there is a huge measurement of speed going on", then "if i have 3 bosses
all doing that at once you see the issue". Measured with three bosses
casting together (zz/benchspikes.gd THREE, sandbox only, fixed patterns):
270 to 940 draw calls a frame. Each spike drew its own warning ring (a fill
and an outline, drawn again every frame it warned); each eruption made a
CPUParticles2D of its own (a draw each, 130 to 500 alive); dark, lightning
and poison spikes (no spike scene of their own) made a material each, so
none could be drawn together; and the pools sat in the y-sort between
them. A browser on a phone pays for every draw call.

- **spikefx.gd**, one in each effects container ("groundeffects"), made
  by `AreaRegistry._on_scene_changed()` (`SpikeFx.add_to()`) or by the
  first spike (`SpikeFx.of()`), first among the container's children:
  - **The rings: one MultiMesh** (spikerings.gdshader), an instance a
    spike while it warns - its transform, ring colour, start, length and
    radius, written when the warning starts. The shader grows the fill
    from `now`, so nothing is written while they warn. The warnings END
    there too: `_process()` calls the spike's `telegraph_over()`. A spike
    has no `_process` or `_draw` of its own; leaving the tree before it
    erupts takes its ring out (`_exit_tree()`).
  - **The sparks: one MultiMesh** (spikesparks.gdshader), an instance a
    BURST, each spark a quad of the mesh flown by the shader from the
    element's ELEMENT_SPARKS row (patch, spread, speed, size, gravity, the
    same ramp) - written once, when the spike erupts. z_index 1, as they
    were.
  - **Pools** go to a holder an element under the rings
    (`SpikeFx.pool_holder()`, from `_leave_puddle()`), so pools of one
    element are drawn together.
  - Both MultiMeshes are kept packed (one that ends is replaced by the
    last) and draw only what is alive; neither is physics-interpolated.
- **On the floor, under everything standing.** The node stands at
  `SORT_Y` (-100,000), so the world's y-sort draws it first: pools, then
  rings, then the spikes, players and boss. A ring used to be sorted by its
  middle - drawn over the feet of anybody in its upper half - and a pool
  over the spikes behind it. Pictured before and after: the same rings and
  sparks; a ring is now under a spike standing in it.
- **Half floats.** On the web (Compatibility) a MultiMesh's colour and
  custom data reach the GPU as 16-bit floats - measured (zz/ringbench/
  halfprobe.gd): a start of 3000.3 drew as 3000. So times there are on a
  clock that comes round every `WRAP` (16) seconds, and nothing lives that
  long. A burst's sparks are rolled from its own number (0-127, packed with
  its element), not its slot, so they do not jump when the buffer is packed.
- **One tint an element** (`_tints` in bossprojectile.gd) for the spikes
  with no scene of their own.
- **Warmed once a session** (`warm()`, deferred from `add_to()`): a pool
  of each pool shader, a tinted spike (in a CanvasLayer of their own, so
  the camera does not matter), a ring and a burst, at an alpha of 0.02 for
  three frames - the first cast compiled them (106 and 176 ms frames). With
  every cache emptied, the first cast's worst frames 172-213 -> 109-144 ms
  in the container; what is left is the container's software GL.
- **Measured** (three bosses, fixed patterns, drawn by the container's
  software GL): draw calls 270-940 -> 22-36 a frame. That renderer is not a
  phone's GPU - it is slow per vertex and quick per draw call - and its
  frame times were too noisy to rank the two (p95 30-80 ms from run to run
  of the same build); headless, the scripts cost the same. The draw calls
  are what a phone's browser pays for.

`_test_spikes_drawn_together()` (testrunner_11).

### The town's floor and water in chunks (0.137.3)

The owner: "time to refine town now", then "chunking its important
everything is fast so it works on low end phones etc i need my game to be
extremely fast and optimized to perfection". Measured first (zz/townprobe.gd,
zz/townarrive.gd, sandbox only): the town is light - 196 nodes, 2,812 floor
and 1,544 water cells, 18 props, no lights. Arriving there was 35-50 ms in
the container: the HUD's setup 17-30 (the same in every area), the floor
and water's build about 7, the rest under 10. Its props are too few to
chunk (propchunks.gd is for the Big Field's 12,000).

- **groundchunks.gd**: `LAYERS` (ground, water) - each root layer with
  ranges gets a helper of its own (`helper_name()`: groundchunks,
  groundchunks_water); `add_to()` returns the first. `CHUNK_CELLS_SMALL`
  (16): at 64 the whole town was two chunks.
- **Not the layer's modulate**: a chunk is a child of its layer and takes
  its tint from it; `COPIED` had `modulate`, which drew the town's floor
  (tinted 0.41) at 0.17. The Big Field's ground is untinted, so it never
  showed. Rendered before and after (xvfb, opengl3): every pixel the same
  but the water's animation frame.
- **scene/elusion.tscn**: ground (21 chunks) and water (44) set again chunk
  by chunk, with `metadata/chunk_size` and `metadata/chunk_ranges` - the
  same cells; only their order changed (done on the file's own bytes).
- **Painting the town afterwards**: the editor keeps the cells in the order
  set, so new ones go on the end and the ranges stop fitting. The floor
  then loads whole (the log says so) and
  `_test_the_town_floor_in_chunks()` fails, naming the fix:
  **src/tools/chunkfloor.gd** - open the scene, File > Run it in the script
  editor, save.
- **Measured**: the arrival frame a few ms less in the container (noisy;
  the floor and water were 7 ms of it), the rest spread over the next few
  frames at `BUDGET_MS`. Small here; on a slow phone several times that.
- `_test_the_town_floor_in_chunks()` (testrunner_11).

### The boss areas: the Arena's floor in chunks, the Crowned's room left whole (0.137.4)

The owner: "time to work on boss see if we can refine the area". Measured
(zz/areaprobe2.gd, zz/lightcost.gd, sandbox only), without the HUD: the
Crowned's room (boss.tscn) ~400 nodes, 2,544 floor cells, 71 props, 22
lights; the Boss Arena (bossarena.tscn) 1,232 floor cells, 55 props, 7
lights; arriving in either 13-17 ms in the container, like the town. The
lights (none with shadows) cost nothing measurable: the room drawn by a
software renderer at 42.8 ms a frame with them, 42.6 without.

- **bossarena.tscn**: its ground (8 chunks of 16) laid out as the town's
  is, on the file's own bytes; the same cells, the same picture (rendered
  before and after: only the lights' flicker differs, by 2 levels at most).
- **NOT THE CROWNED'S ROOM**: its lava phase erases floor cells and puts
  them back (crownedphases.gd `_take()`, `_give_back()`), and an edit to a
  ground in chunks reaches no chunk - the lava would have stayed under the
  floor. Caught by reading every `erase_cell`/`set_cell` before shipping;
  groundchunks.gd and chunkfloor.gd now say so, and the test checks the
  room's floor is whole while its lava edits it.
- `_test_the_town_floor_in_chunks()` checks the Arena's floor too.

### Copies killed together come back by the clock (0.137.3)

The owner's next 16x readout: 2 hitches in 52,659 frames - "27 ms, scripts
13.3 ms, +221 nodes" and a second later "32 ms, physics 23.1 ms (one tick),
+395 nodes". Copies killed together have the same wait, so they came back in
one frame (built in the timers, after the readout's own `_process` - so
"scripts", and their nodes counted in the next frame) and thought for the
first time in one tick. In the container (zz/benchrespawn.gd, sandbox only)
30 killed came back as one frame of +474 to +510 nodes, 27-33 ms against
7-10.

- **stresscrowd.gd, BACK BY THE CLOCK TOO**: `_on_copy_died()` puts the
  source on `_due`; `_bring_back()` builds them while this frame's
  `BUILD_MS` lasts (`_spent_frame`, `_spent_usec` - shared, since every
  copy's own wait ends in the same frame and the first attempt built one
  per wait, all of them in one frame), the rest on the next frames, each
  checked still wanted (`_alive_copies_of()`). `due_count()` for the
  suite.
- **Born asleep far away**: the rebuild passed no player spots, so every
  copy came back awake and thought until the sleeper's next pass. It
  passes `_player_spots()` now, as the first fill does.
- **Measured**: 30 back over 5-6 frames, the worst 14-19 ms (+50 to +150
  nodes a frame).
- `_test_the_owner_stress_crowd()`: forty killed together come back over
  several frames, never all in one.

### The GM panel built with the area, and a key's work named (0.137.3)

The owner's next readout (Big Field, 1x): one hitch in 72,901 frames - 44 ms,
"waiting 43.3 ms (... not the game's code)", +435 nodes - then "opened gm
panel". Measured (zz/gmopen.gd, zz/gmparts.gd, zz/gmshow.gd, sandbox only):
the GM panel is 432 nodes; built it was instantiate 4-8 ms, _ready 40-52
(its five tabs 34 of it), first frame 26-58 - the first open in each area,
since it goes with the HUD.

- **characterhud.gd `prepare_owner_panel()`**: the owner's HUD builds it,
  hidden, when AreaRegistry asks as the area arrives (`_on_scene_changed`,
  the "hudcontrol" node) - inside the load the readout sets apart, so the
  owner's loads are that much longer and nobody else's at all. Opening it
  is then `visible`: 1 ms and its frame drawn.
- **perfoverlay.gd, A KEY OR CLICK IN THE FRAME**: what a key or click does
  runs before a frame's clocked parts, so it was filed under waiting, "not
  the game's code" - it was the panel being built. `_input` notes each
  press (`is_press()`: a key or button going down, not a repeat or a move),
  each frame carries `pressed`, and a waiting spike with one says "with a
  key or click in it" (the panel row: "after a key or click").
- Tried and dropped: the tabs' theme set before building them - inside
  the noise (47-74 ms either way).
- `_test_the_gm_panel_comes_with_the_area()` (testrunner_11).

### The readout back from another window (0.137.2)

The owner's readout after 0.137.1: physics worst 7.79 ms (it was 22.9) -
and "158 ms 1 s ago - waiting 149.9 ms" with fps "worst 15", nothing
happening in the game; "lets figure it out and fix it". Not the Copy press
(the spike was in the text Copy took, so before it). 15 is
`Settings.BACKGROUND_FPS`: he had been in another window.

- **The cause**: `_process()` measures the frame that just ENDED
  (`clocked_frame()`), but judged it by `Settings.held_reason()` NOW. The
  focus comes back between frames, so the background's last frame - 66 ms
  at 15 fps, plus Windows' switch - was judged not held: a spike. And the
  fps monitor, redone once a second over the second before, kept reading
  15 after the game came back. Reproduced in the container
  (zz/backprobe.gd, sandbox only: focus out, then in on `process_frame`,
  as the OS does): a 67 ms spike and worst fps 40; after, neither.
- **perfoverlay.gd `held_for_frame(held_now, now_msec)`**: a frame is held
  if it is now or was when it began (`_held_before`); the hold's end
  (`_unheld_msec`) keeps the worst fps out for `HOLD_SETTLE_MSEC` (2100,
  two of the monitor's seconds), as `FPS_SETTLE_MSEC` does after a load.
  Both reset when the readout is switched on.
- `_test_the_readout_back_from_another_window()` (testrunner_11): a
  158 ms return frame and a monitor reading 15 count nothing; a real slow
  frame after still counts, and its fps.

### A crowd goes in turns, and the copies live in holders (0.137.1)

The owner's 16x readout after Uncap: a 22.9 ms worst physics tick against
12.5, "lets fix", then "lets fix" again for the rest. Timed in the
container (zz/benchdie.gd, zz/benchwave.gd, zz/benchwalk.gd, sandbox only):
a monster's going was 150 to 250 us - its DeathBurst 55 to 87, freeing it
about 100 more in the tick's delete queue, its damage number 40 to 55 - and
at 16x one blow kills thirty to fifty. And twice that among the 8,336
children of the Big Field's "enemies" node.

- **baseenemy.gd `_leave_world(burst)`**, the end of `_die()` and of
  `net_vanish()` (after a death animation too): the burst and the free
  now, while this tick's `LEAVE_BUDGET_MS` (2.0) lasts - a burst counted as
  timed, a free as `LEAVE_FREE_USEC` (100), since it is paid at the tick's
  end - else `_wait_to_leave()`: `_dying`, brain and attack timer stopped,
  out of "enemies" (every attack, aim and the sleeper ask the group), its
  bar hidden, its sprite paused on the frame the burst copies, queued. Its
  body stays in the world until it goes: nothing hits a monster out of
  "enemies", and taking the body out early would pay part of the free in
  this tick after all (the first version did, by `set_deferred` of
  `process_mode`). `_leave_out()` on the tree's
  `physics_frame` goes on through the queue, never fewer than one a tick.
  One death alone goes at once, as before.
- **Everything that matters is not waited on**: the kill report, `died`,
  the slot and the seat stay in `_die()` before it.
- **Kept in the shape the suite reads**: `elif _bursts_on_death():` in
  both deaths (testrunner_2's check).
- **stresscrowd.gd, IN HOLDERS OF A FEW HUNDRED**: a copy goes into a
  Node2D of `HOLDER_SIZE` (256) under its monster's parent
  (`_holder_in()`, meta `HOLDER_META`, at the parent's origin, y-sorted as
  the parent is - the scene already nests y-sorted nodes, ysortworld then
  enemies), not into the parent itself. `source_parent_of(copy)` finds
  the monster it copies; Off frees the holders after the copies. Why it
  matters was measured, not reasoned: fresh monsters killed among the
  8,336, 15.5 ms a tick; in a holder of a few hundred under the same node,
  8.7; outside it, 8.6. Burst, removal and free timed one by one were the
  same in both, so it is the engine's work around them.
- **Measured**: benchwave, 48 put round a still player on the 16x field and
  killed in one tick, 12 waves: 18.4 ms on average (15 to 27) -> 8.6.
  Benchwalk, the stand-in walking the waystone route for 38 s with
  everything within 140 px killed every half second (20 to 60 a time):
  27 ticks over 12.5 ms -> 0; a killing tick about 23-27 ms -> 13 at most.
- **A bench that times itself is a bench that lies.** benchwalk first
  scanned all 8,336 monsters inside the window it timed (every tenth tick
  and every slow one), which put 5 to 15 ms of "deferred calls" into
  exactly the ticks it reported, and made a walk with nothing killed look
  spiky (171 ticks over 10 ms). Measured cleanly it is 7 over 10 ms and 1
  over 12.5 in 38 s. Keep a bench's own work outside what it times.
- `_test_a_crowd_goes_in_turns()` (testrunner_11);
  `_test_the_owner_stress_crowd()` (testrunner_2) holds the holders.

### Uncap: the readout's switch for the game's top speed (0.137.0)

The owner asked whether the readout could switch low-processor mode; it
need not - the game never uses it (project.godot leaves it off, and no
script turns it on), so every frame is drawn. What holds the frame rate is
V-Sync (the screen's 60) and the frame cap; "explain", then "if you think
its a good idea lets go for it".

- **settings.gd `uncapped`, `set_uncapped()`:** V-Sync off and no cap - the
  player's, the battery saver's or a phone's - while it lasts. Never saved;
  switched off it puts V-Sync back from the setting and the cap through
  `_apply_fps_cap()` (the old line kept word for word - the suite reads it -
  and `if uncapped:` after it). The background and rest holds still stand.
  The "vsync" setting's apply honours it, so choosing V-Sync in Options
  meanwhile does not turn it back on.
- **perfpanel.gd:** an Uncap box left of Copy (`UNCAP_RECT`, amber
  "Uncapped" while on; hidden in a browser, where the page sets the pace);
  the title moved to a second line (`TITLE_LINE`), so both buttons fit.
- **perfoverlay.gd:** `set_shown(false)` always calls
  `Settings.set_uncapped(false)`; `_cap_short()` says "uncapped to test".
- `_test_the_readout_uncaps()` (testrunner_11).

### The readout remade as a panel (0.136.0)

The owner: "can we remake the entire screen for read out improve it";
pictured first (readout_mock.png and READOUT_PLAN.txt in the commit
folder), then "build it im not sure why it says outside of game etc".

- **src/systems/perfpanel.gd** (new, preloaded by perfoverlay.gd, no
  class_name): one Control, 392 px wide at (8, 8), drawn by its own
  `_draw()` from `show_data()` - perfoverlay.gd's `panel_data()`, five
  times a second. Title (area, the stress multiplier, `_cap_short()`) and
  Copy; fps and ms a frame big in `tone()` (green within the budget and 5%,
  amber to the 25 ms hitch, red past it), the worst; a graph of the last
  `GRAPH_FRAMES` (186) frames, 2 px each, dashed at the budget and the
  hitch; hitches and loads; WHERE THE FRAME GOES - one bar of physics,
  scripts, drawing and waiting (`PARTS`, `PART_COLOURS`) averaged since
  the last look (`split_now()`), a white mark at the budget when over;
  the physics tick and the graphics card; THE WORLD, eleven cells; SPIKES,
  the newest `SPIKES_SHOWN` (4) and the worst, each with its cause's
  colour (`spike_cause()`).
- **The text is kept.** `_label` is written as before but not shown:
  `readout()` (the suite's checks) and Copy read it. Copy is a box drawn by
  the panel over a plain Control (`copy`, the only thing that takes the
  mouse) - the game's theme makes a Button 30 px tall - and `copy_to`
  (DisplayServer.clipboard_set) is a seam.
- **The frame in ms is measured, not 1000/fps:** the fps monitor counts
  once a second and says 1 just after switching on.
- **"Waiting" said "the computer busy elsewhere".** It is the frame less
  the game's clocked work (physics, scripts, handing the picture over):
  mostly the wait for the screen's next refresh under vsync - about 7 ms
  of every 60 fps frame - and in a spike the driver or another program.
  `spike_text()` says so now; the panel's legend reads "waiting: screen,
  driver".
- `_test_the_readout_panel()` (testrunner_11).

### The map's monsters, gathered over frames (0.135.8)

The owner's readout with the map open over the Big Field at 16x: 17 fps,
frame 58.8 ms, scripts 52-57 ms EVERY frame, physics 0.4 ms. The map's
marker layer was drawn every frame while open, and `_draw_monsters()` in it
looked up and drew every one of 8,611 monsters each time (about 3 ms at
1x, so nobody saw it before the stress test).

- **mapscreen.gd:** the monsters have their own layer, `monster_layer`
  ("mapmonsters", under `%mapmarkers`), a grid of `MONSTER_REGIONS` x
  `MONSTER_REGIONS` (4 x 4) Controls. `_gather_monsters()` runs from
  `_process` a slice at a time until `MONSTER_PASS_MS` (1.5) is spent -
  the clock asked every 32 - a pass every `MONSTER_PASS_GAP` (0.1 s); at 1x
  a pass is one frame, at 16x about a quarter of a second.
  `_finish_pass()` hands each region its dots and redraws only the regions
  whose dots changed (`regions_redrawn`), so the sleeping crowd's stand
  still; `_layout()` (a pan or zoom) redraws them all. Opening the map
  gathers everything at once (`GATHER_ALL_MS`). The arrow, pins and party
  stay on the marker layer, every frame.
- **The same picture:** every dot as before, same colours and sizes, the
  same fog rule (`_gather_one()`); the map drawn both ways with the Big
  Field's monsters held still is the same to the pixel (zz/mapkeyshot.gd).
- **A trap met on the way:** a Packed array kept inside an Array is handed
  out as a copy - `(arr[i] as PackedVector2Array).append(x)` appends to the
  copy and is lost. The regions' lists are plain Arrays.
- **Measured** (container, headless, 8,576 monsters, all explored,
  zz/benchmapopen.gd): frames with the map open 75 ms -> the 6.9 ms floor,
  worst 8-13; opening the map 100-130 ms -> 145-190 (it gathers all and
  draws every region once).
- `_test_the_map_draws_monsters_when_they_move()` (testrunner_11); the two
  older text checks (testrunner_3 `_test_parties`, testrunner_9
  `_test_the_whole_map`) now read `_gather_one()`.

### No warnings as the game loads (0.135.7)

The owner, testing 0.135.6: "we have 41 errors in godot fix" - the
debugger's Errors tab, all yellow GDScript warnings from loading scripts.

- **How to list them, file and line.** A headless run and the suite never
  show these: GDScript prints its load warnings only with a debugger
  attached. Godot's local debugger does: load every script under `src/`
  from a small scene and run it as `yes c | godot --headless --path . -d
  <scene>` (the `c` answers the debugger if anything breaks). Each comes
  as `WARNING: ...` with `at: GDScript::reload (res://...:line)` under it.
- **Found 69 in the game's scripts, all fixed, none a bug:** integer
  division meant as such (minutes from seconds, every third wave) marked
  `@warning_ignore("integer_division")` before the statement, as the house
  style already did - before the whole statement, so for a line inside a
  multi-line dictionary or call, the line it starts on; locals or
  parameters named like a function, a member or a built-in property or
  signal renamed within their function (`is_clear`, `start_at`,
  `hit_rows`, `still_trading`, `font_px`, `wanted_at`, `redness`,
  `trail_gap`, `tip`, `now_hidden`, `grid_was_open`, `_socket`); plain
  numbers for an enum named (`FloatingLabel.Type.LEVELUP` / `SKILLUP`,
  `NOTICE_LABEL_TYPE` typed, `_held_mode: Node.ProcessMode` in the three
  minigame screens, `_wisps(shape: CPUParticles2D.EmissionShape)`); a
  `Vector2 if ... else null` written as an if; two class variables nothing
  used (healerrun's `_goal_paid`, magestand's `_rocks`) and one local
  removed.
- **Left: 36 in the suite's own scripts** (testrunner*.gd), which a game
  never loads.

### The walls measured; a cheaper node hook; the map key scrolls (0.135.6)

The owner: "lets get it done" (the walls, after the floor).

- **The walls, measured, not changed.** 4,500 pieces, 18,847 of the Big
  Field's 27,811 nodes (a Node2D, its Sprite2D, a StaticBody2D and its
  shape each). Without them the load frame is ~88 ms shorter in the
  container; their bodies about half of that, their pictures little.
  Flattened (each piece one Sprite2D, each chunk one body holding every
  piece's shapes - the same look and shapes, prototyped in
  zz/benchflat.gd) it was only ~30 ms of ~400, instantiation a little
  slower - not worth rebuilding the whole map. The bigger lever, walls
  coming in a chunk at a time as the floor does, would mean far walls
  missing for a second and the map file without them: the owner's call.
- **settings.gd `_on_node_added()`, THE WORLD'S NODES FIRST:** every node
  entering the tree asked `get_value("projectile_brightness")` - three
  lookups by a string - 23-30 ms over the Big Field's 27,811 in the
  container. A Node2D is sorted out first now, and the slider's state is
  `_projectile_dim`, kept by `_apply_projectile_brightness()` (which
  load_settings() runs for every key). 12-18 ms.
- **mapscreen.gd, THE KEY SCROLLS:** at Largest text in Fell or Tiny5 the
  0.135.0 key stood 754 px tall, past a 1280 x 720 screen - the suite's
  window check failed, but only after `_test_text_size_and_font` (as in the
  full run; alone it passed, the fonts not yet loaded). The key's rows are
  in a ScrollContainer (`keyscroll`) as tall as the map, with
  `KEY_BAR_GAP` (8) before the bar while it shows. Normal text: unchanged.

### The Big Field's floor in chunks (the same 0.135.5)

The owner, after the load profile: "build it". Most of the frame he walked
into the Big Field in was not scripts but the floor: the "ground"
TileMapLayer's 135,926 cells, built all at once at the end of that frame.

- **Measured** (container, zz/benchload.gd, sandbox only): the rest of the
  load frame 281 ms with the ground, 75 with it switched off; hidden only
  140; collision off or bigger quadrants, no change. Each cell is one of
  the twelve floor tiles at random (bigfield.py's hash), so no repeating
  picture could stand in.
- **src/world/groundchunks.gd** (new, preloaded, no class_name), added by
  AreaRegistry on scene_changed - which fires right after the area is
  added, before the ground's own deferred build: switches the ground off
  (`enabled = false`; its cells stay for the world map, BulletZone, the
  scorch marks and the tests, and the editor shows it whole), makes a
  TileMapLayer for each 64x64-cell chunk the arrival's view touches, then
  the rest nearest first, `BUDGET_MS` (2) a frame, never fewer than one;
  any chunk the view reaches first is made at once, in _process or on
  frame_pre_draw. Each is built with `update_internals()`, so it is drawn
  in the frame that asked and its cost lands in the budget. A chunk takes
  the ground's tile set and drawing settings (`COPIED`) and sits ahead of
  the ground's other children, so the scorch marks stay on top.
- **No copy of the data.** Godot keeps a layer's cells in the order they
  were set, through saving and loading; buildbigfield.gd now calls
  `GroundChunks.order_by_chunks(ground)` after `_paint()`, which sets the
  cells again chunk by chunk and keeps each chunk's byte range in
  `metadata/chunk_ranges` (x, y, start, end; `chunk_size` 64). The saved
  bigfield.tscn was reordered in place (the ground's data line and the two
  meta lines only). **clear() alone does not reset the order** - a cell
  set again keeps its old place until the layer updates - so it is
  clear() then update_internals(). A ground edited by hand since it was
  built fails `ranges_fit()` and is left as it was, with a warning:
  rebuild the map.
- **Measured after:** the load frame ~500-530 ms to ~295-320 in the
  container; 63 chunks, made over ~55 frames; no frame after the load
  worse than before. The floor drawn both ways (zz/floorshot.gd, opengl3)
  is the same to the pixel at four spots. mapbackdrop.gd skips chunk
  layers; worldmap.gd only reads the area's direct children already.
- `_test_the_floor_comes_in_chunks()` - in **testrunner_11.gd**, a new
  part (testrunner_10 passed 250 KB).
- **Left:** the 4,500 wall pieces, about 95 ms of the load in the
  container. (Flattened in 0.176.1: wallchunk.gd.)
- **Kept once (0.176.2)** - the owner: "fix floor". The ground's own
  copy of the cells, never drawn, was 27-33 ms of the load and 40-50 of
  leaving, and the world map's picture of it 21-24 ms of the arrival.
  buildbigfield.gd now bakes the map's picture onto the root (worldmap.gd
  `BUILT_MAP`, a PNG) and moves the cells into the ground's meta
  (`GroundChunks.keep_once()`: `chunk_cells`, `chunk_used`), so the ground
  holds none. What reads the floor asks groundchunks.gd - `source_at()`,
  `used_rect()`, `cells_of()`, `whole()` - not the layer: the scorch
  marks, the GM's spawns, BulletZone's edge, the map and backdrop when
  nothing was baked, the suite (`_whole_floor()`, and the walk). The
  ground wears floorpreview.gd so the editor still draws it; atlasaudit.gd
  counts the meta. Measured (container): instantiate 79-91 -> 51-59 ms,
  the dressing 23-31 -> 14, the first frame 117-148 -> 71-81, freeing on
  leaving 166-177 -> 93-127; the floor the same to the pixel at five
  spots, and the map. `_test_the_big_field_floor_kept_once()`
  (testrunner_14.gd, a new part).

### A monster's health number built as its bar first shows (0.135.5)

The owner's profiler after 0.135.4, the frame he walked into the Big Field:
BaseEnemy._ready 78 ms for 536 monsters, _wire_healthbar() 45 of it.

- **baseenemy.gd, THE NUMBER WITH THE BAR:** the readout (a Label, three
  theme overrides, laid out now and again deferred) was built in every
  monster's _ready(), though the bar is hidden at full health and after
  nobody (0.117.0). Now `_paint_bar_shown()` asks for it the first time the
  bar shows; `ensure_health_readout()` builds it. A monster's birth 216-250
  us to 147-165 (zz/benchborn.gd); the Big Field's load 45-90 ms less
  (zz/benchload.gd, sandbox only). The 0.135.1 attempt made the label
  cheaper and was lost in the noise; not making it at all is not.
- **ON A BUDGET:** built in tree a number costs more (70-150 us in the
  container), and 200 monsters engaged in one frame made a 24-50 ms frame
  against 6.5 (zz/benchengage.gd). One at a time is built at once while
  READOUT_BUDGET_MS (1.0) lasts this frame; past it they queue
  (`_readouts_due`, instance ids) and each process_frame builds until the
  budget is spent, never fewer than one. The bar shows at once either way.
  That frame is now 5-7 ms.
- **crowneddecoy.gd** calls `ensure_health_readout()` before duplicating
  the Crowned's bar, since it copies the label's text by child index.
- **Measured:** the rest of the load is the map, not scripts - the floor
  (now in chunks, section above) and the 4,500 wall pieces, about 95 ms.
  The settings node_added hook is about 1 us a node (3 ms at the load).

### A quicker Big Field load (0.135.4)

The owner's profiler, the frame he walked into the Big Field.

- **worldmap.gd `_build()`, BUILT FROM EACH LAYER'S USED RECT:** every one
  of 140,000 cells looked its source up, worked its span out and was kept as
  a small array, the bounds merged a cell at a time - 176 ms on his PC, 267
  in the container. Now spans are worked out once a source; a layer of 1x1
  sources takes its bounds from get_used_rect() and paints with no lookups;
  a layer with a wider source (elusion's water) still goes a cell at a time.
  267 ms to 19.6. Checked by building every area's picture both ways
  (zz/mapbuild.gd, sandbox only): the same to the pixel, the same origin,
  size and tile - so nobody's saved map resets.
- **monstersync.gd `_respawners()`:** walked every node in the scene (3,136
  calls); now the respawners' own group, `enemy_respawners`.
- **Not changed:** each monster's start-up at the load (BaseEnemy._ready 79
  ms for 536; its health number 45 of it). Measured before (0.135.1): the
  safe changes drew the same pixels but the gain was in the noise.

### Copies freed a few a frame, none left behind; wider copies; a lighter readout (0.135.3)

The owner: "lets do it" (the next speed-up), then a screenshot after
switching 16x off: one 301 ms frame, -76,338 nodes.

- **Why.** stresscrowd.gd `_free_by_the_clock()` timed `queue_free()`,
  which only marks a node (a microsecond); the freeing came at the end of
  the frame, all of it at once. Thousands fitted in BUILD_MS. Now each
  copy is `free()`d inside the clock (80-340 us a monster). swell.gd's
  check() had the same: every one of a land's extra monsters queued in one
  frame when a stir ended - a 30-33 ms hitch at 1x for every player, now
  7 ms; freed BUILD_MS a frame, as they are built.
- **Two leaks found on the way.** (1) A copy's twin and a copy's split's
  smalls are copies too (the stress_copy meta) but no list had them: Off
  left them standing for good (60 in the bench). `_remove_all()` now takes
  every copy in the area. (2) A switch while the last was still freeing
  dropped the rest of it. Now one list, `_going`, every switch adds to it,
  and one freeing runs at a time (`_freeing`).
- **Measured** (16x, switching Off): 344-438 ms worst frame and 60 copies
  left, before; one frame over 25 ms (37), every copy gone in 3.2 s, now.
- **What the physics of a 16x fight is.** Benched (zz/benchparts.gd): a
  tick 8-9 ms, the monsters' own code 2.5 of it (move_and_slide 0.6,
  neighbour queries 0.2, sight rays 0.04); with their brains off it drops
  to 1.5. Not the hurtboxes watching (no change), not the navigation
  agents (no change), not the 4,887 wall pieces (no change). It is the
  bodies: monsters collide with each other (layer 4 in their mask, so a
  pack lines up), and 16x stacks 16 copies within 20-56 px - about 1,500
  pairs. That is the stress test's density, not the game's; left as it is.
- **Tests.** `_test_the_owner_stress_crowd()`: Off frees the copies over
  several frames, none left queued, every copy node gone (not only the
  list's count). `_test_the_swell()`: a stir over leaves none queued.
- **The copies spread wider as the crowd grows** (stresscrowd.gd, WIDER AS
  THE CROWD GROWS): `spread_for(multiplier)` is SPREAD_MAX times the square
  root of multiplier / 2 - the same room per monster as at 2x - up to
  SPREAD_WIDEST (160): 56, 79, 112, 158 px at 2x, 4x, 8x, 16x; the spot even
  over the ring's area; a spot that will not fit tries closer, down to
  SPREAD_MAX by the last try. 16x fight pairs about 1,600 to 1,050.
- **The readout counts a slice a frame** (perfoverlay.gd, COUNTED A SLICE A
  FRAME): its monster rows counted all 8,700 monsters twice every time it
  wrote itself, five times a second - 8.7 ms of one frame in the container,
  the readout making the hitches it reported. Now `_count_some()` counts a
  round a share a frame (0.46 ms a frame at 60 fps) and the rows show the
  last whole round's; hidden or just switched on, they count at once.
- **Measured, not it:** the bullet field's step (0.45 ms for 1,000 bullets),
  the monsters' own `_process` (0.06 ms for 236 awake). The rest of a 16x
  frame's "process" wants the editor's profiler on the owner's PC.
- **Asked, not done:** monsters passing through each other (steering only,
  no bumping) - 16x physics about 20-25% less a tick, pairs 1,550 to 50 -
  waits on the owner's verdict from a clip (they line up in corridors
  today, by design).
- **Then the owner's profiler** (editor Debugger > Profiler, Self, a 35 ms
  spike frame at 16x: process 24.8 ms, scripts 30.4) named three:
  - **monstersync.gd, NEW ONES AS THEY ARRIVE:** `tick_lead()` ran
    `_register_all()` ten times a second, a walk of every monster for the
    few new ones (`_all_enemies` 5.9 ms). Now `node_added` puts each new
    monster in `_arrived` for the next tick (`_register_new()`), and a sweep
    looks at a slice of the area a tick (`SWEEP_TICKS`, 50: five seconds
    round) for any that came another way. `_shared()` is the old filter;
    `_register_one()` the old per-monster rule. 16x: 6.1 ms a tick to 0.22.
  - **stresscrowd.gd, EACH SOURCE'S OWN, FOR A DEATH:** a copy dying pruned
    and counted every copy (`_prune` 4.4 + `_on_copy_died` 2.2 ms). Now
    `_copies_of` (source -> its copies' ids) is kept with `_copies`
    (`_index()` after bulk changes); a death looks at its own few, and a
    full prune runs every `PRUNE_EVERY` (256) deaths.
  - **enemysleeper.gd, A SLOW FRAME DOES NOT MAKE THE NEXT ONE SLOWER:**
    `round_share()` counts the frame's delta at most `SHARE_DELTA` (1/60 s),
    so a 35 ms frame no longer looks at twice the monsters (3.1 ms). Under
    60 fps a round takes a little longer than CHECK_SECONDS. Also
    `_never_sleeps()` asks the group by StringName.

### A monster is placed before it is added (0.135.2)

The owner: "lets dig in then have to build it fast and strong".

- **What it was.** `_born()` (and before it the deferred add) added a new
  small slime to the world first and moved it to its spot after. Its body
  went into the physics world where the scene left it, (0, 0), and every
  one of a pile of splits stacked on that one spot: collision pairs 3,321
  at the peak for ten larges at once, against 98 placed first, and frames
  of 30 to 40 ms while the queue drained (zz/benchpairs.gd, sandbox only).
  Older than 0.135.1 - the deferred add did the same.
- **The fix, everywhere a monster body is added.** Its position is set
  (in its parent's space) before add_child: poisonslime.gd `_born()`,
  enemyrespawner.gd's respawn, monstersync.gd's mirror (a leader's split
  arrives on a follower as its smalls, all at once). descentrun,
  endlessrun, forgerun, stresscrowd and swell already did. Everything
  after the add is as it was (global_position, spawn_position, the
  interpolation reset). Shots were measured too - forty in a frame, no
  burst - and left alone.
- **Measured** (16x Big Field, ten larges splitting together, worst frame):
  122-152 ms before 0.135.1, 46-47 in 0.135.1, 20-22 now. What is left in
  those frames is forty new monsters awake in a 16x crowd.
- **Tests.** `_test_splits_come_out_over_frames()` and
  `_test_far_enemies_sleep()`'s respawn record where each monster is the
  moment it enters the tree (child_entered_tree): its spot, never the
  origin. The first fails on 0.135.1's slime (all 120 at the origin).

### Splits over frames, numbers reused (0.135.1)

The owner, after 0.135.0 took the 16x Big Field from 36 to 86 fps: "if we
can make the game even faster im about it", then "lets do it long as
everything is perfect". The plan, with what was measured, is the commit
folder's PERF_PLAN.txt.

- **Births spread over frames (poisonslime.gd, BIRTHS SPREAD OVER
  FRAMES).** Every slime birth (a split's smalls, a twin) goes into one
  static queue; the first batch comes out where the old deferred add did,
  then each frame adds them until `BIRTH_BUDGET_MS` (2 ms) is spent, never
  fewer than one. `_born()` adds it, then sets its spot, its home and
  resets its interpolation, as the deferred calls did. One whose parent
  went before its turn is freed. Benched in the 16x field, ten larges
  splitting together: the worst frame 122 to 152 ms before, 40 to 48 after.
  `_test_splits_come_out_over_frames()` (testrunner_10).
- **Damage numbers reused (floatinglabel.gd, REUSED, NOT MADE AGAIN).**
  `FloatingLabel.take(container)` hands out a spare (moved to the end of
  its container, so the newest is still the last child) or makes one; a
  number that has had its time is hidden, stopped and its text cleared
  into `_spare` (up to `SPARE_MAX`), not freed. Every spawn in player.gd
  and BaseEnemy goes through it. Made, shown and freed: 64 us; taken,
  shown and kept: 10. `_test_numbers_are_reused()` (testrunner_10).
- **Not done: a cheaper monster start.** A monster's own setup is about
  0.2 ms; its health number is 40% of that (`_wire_health_readout`: the
  label's add_child 40-60 us, its layout 25). Laying it out before adding
  it and skipping unchanged sizes drew the same pixels, but three bench
  rounds put the gain inside the container's noise, so it was left out.
- **Then (0.135.2):** in the frames right after a pile of splits the
  physics pairs jumped (to 3,321 for ten larges at once) while the adds
  themselves took 2 ms - see the next section.
- **speechbubble.gd:** a call after it had faded read past its last line
  (a SCRIPT ERROR in `_test_the_shopkeeper_talks`); it returns now.

### Speed on day 1

Measured in the sandbox (two slow cores, software GL), with the frame rate held
at 60 and the server put 50 ms away by a delaying proxy:

- The login box is up 0.85 s after launch; picking a character to standing in
  town is 0.1 s; every other area is loaded within 0.1 s of arriving.
- Panels open in under 30 ms the first time and under 7 ms after; game scripts
  cost about 0.4 ms a frame; the server answers a request in about 2 ms.
- The field's physics is 3.6 ms a tick at 80 ticks a second. Fine on a desktop;
  60 ticks would save a quarter of it, and is a feel decision, so it is left.
  Since day 2 enemies out of sight sleep (see "The Big Field"), which takes
  most of that away wherever the player stands.

Four things changed:

- **The desktop game keeps its connections to the server open**
  (`src/systems/connectionpool.gd`, owned by `Api` as `_pool`). HTTPRequest
  opened a new connection for every request: on the real site a TCP and a TLS
  handshake before the request. Measured: 133 ms a request before, 67 ms after;
  the login's four requests 0.70 s before, 0.40 s after. Against Flask's own
  server at home, 83 ms became 17 ms. The rules, each held by
  `_test_connections_are_kept_open` against a small HTTP server inside the
  suite (`FakeHttpServer`) and each watched failing when broken:
  - up to six connections, one request at a time each, a queue past that;
  - a connection unused for 20 s is closed by the game, before nginx (75 s),
    waitress (120 s) or Caddy (5 min) would close it, and every connection is
    checked just before use, so a request almost never goes out on a dead one;
  - **a GET lost on a reused connection is asked again once; nothing else ever
    is.** A purchase, a loot take or a kill report sent twice is the expensive
    mistake; one that fails says "no answer", as it always could;
  - "Connection: close" is obeyed (Flask's own server says it to everything,
    and HTTPClient still reads CONNECTED for a moment after the last byte);
  - an answer is complete when all its bytes are in, whatever the connection's
    state says: HTTPClient reports a connection error the moment a server that
    closes after answering has been read to the end;
  - gzip is unpacked, as HTTPRequest did.
  Pictures (`post_bytes`, `get_bytes`) and the whole browser build still use
  HTTPRequest: a browser keeps its own connections open. The site's proxy keeps
  connections to players open by default (Caddy and nginx both do); nothing in
  DEPLOY.md needs to change for it.
- **Doors fade 0.15 s each way** (`SceneTransition.fade_duration`, was 0.3).
  The fade was 0.6 s of every 0.65 s trip. The area is built while the screen
  is black either way. `_test_a_door_is_quick`.
- **The emoji font ships at chat size.** Google's Noto Color Emoji is 10.8 MB
  of 136x128 pictures, three quarters of the browser's game file, for emoji
  drawn at 10-16 px. `tools/shrink_emoji_font.py` scales the pictures to 32 ppem
  (every emoji kept, 4.6 MB); the browser download went from 21.4 MB to 15.7 MB
  compressed, and the game file from 14.2 MB to 8.2 MB, which is the part every
  player downloads again after every update. Checked side by side at 11, 16,
  24 and 32 px, and in the browser's chat. **Rebuild it from Google's release,
  never from this copy** (the script refuses a strike already that small). The
  licence notes are in assetlicense.md. `_test_the_emoji_font_is_chat_sized`
  fails if Google's full file is dropped back in.
- **Enemies keep their place on the ring.** Found while timing the field: each
  0.4 s review that found no better slot forgot the slot it held without
  releasing it, so within a second 37 of the 40 slots were owned by enemies not
  standing on them and none of 12 chasers held one. Every enemy ran at the
  player's own position and rescanned all forty slots every physics tick. Now
  9 to 12 of 12 hold a slot, and the lookup is 7 us instead of 24. **This
  changes how a fight looks**: enemies spread round the player as the formation
  was built to, instead of piling onto one spot.
  `_test_enemies_keep_their_place_in_the_ring`.

And one regression, found while testing the connections: **a bag changed while
the server was down was lost when it came back.** `bag_sent()` makes the bag on
its way the base for the next save (see "A bag save names the bag it was built
on"); when that save never landed, the retry claimed a base the server never
had, was refused as stale, and the server's older bag was adopted over the
change. `CharacterData.bag_unsent()` puts the old base back when a bag save
fails, unless a newer server bag has been noted since. Measured after: two cells
swapped during a 15 s outage reached the server, through Flask's own server and
through a kept-open one. `_test_a_bag_changed_offline_still_lands`.

Noted, not changed: during a fight the server logs "unexplained heal" for mana
(+13 against 9 of regeneration over two seconds) and clamps it, on the old
request code and the new alike. The game regenerates mana a little faster than
the server's model of it; worth a look on its own.

### The new-content performance sweep (0.15.1)

The owner: "we need to speed up the game again ... have not done in new
content sweep". Measured with the container driver (`_run.gd`, `newperf` and
`fieldprof`), headless for what the CPU spends and under xvfb for drawing.
The budget is the suite's: 30 fps, 33.3 ms a frame (`_test_frame_budget`).

- **What the CPU spends is small everywhere.** Process and physics a frame:
  town 0.5 + 0.2 ms; Field 0.4 + 1.6; Big Field standing 0.5 + 0.7 and its
  road end to end 0.6 + 0.9 (128 enemies, the sleeper on); a Meteorite
  barrage into a pack 0.9 + 1.4; Dynamite throwing 0.9 + 2.0; the Double Axe
  spinning 0.8 + 1.4. A browser runs the same work slower, still well inside
  33 ms.
- **Nothing leaks.** Eight seconds after each mythic stops, no meteor,
  crater, stick, blast, wound or axe is left, and the node count is back to
  where it was.
- **The heaviest thing on screen was the Field's `Black` layer**, and it is
  gone. 28,548 solid black tiles (`art/tiles/black tile.png`) in a
  rectangle under the whole Field at z -100, from before the screen past the
  map was made black (MapBackdrop): black drawn on black. The owner, shown
  it: "remove layer". The node, its TileSet and the texture's line in the
  scene went; the PNG stays, the town's ground uses it. In the container's
  renderer the Field's frame went from 74-76 ms to 37 (every frame over
  50 ms before, two in six seconds after), and field.tscn from 564 KB to
  107 KB, which is that much less to load. Screenshots before and after look
  the same at the arrival; anywhere a floor tile has see-through pixels now
  shows the grey mortar the town and the Big Field show.
  `_test_no_black_underlay` fails on any area with a layer of nothing but
  black tiles, and failed on the old Field.
  Before 0.15.0 no door led there and the owner used `/goto bigfield`
  (`chatpanel.gd`, owner only), which still works; `AreaRegistry.AREAS`
  holds it as `"bigfield"`, "Big Field".
- **Every enemy there chases from 250 px**, set on each instance, so a fight
  in one field does not pull the next (the default is 400, the fields sit 230
  to 300 px apart). Two things had to change for a per-placement leash to
  hold:
  - `enemyrespawner.gd` rebuilt an enemy from its scene file and lost
    anything set on the instance. `KEPT_PROPERTIES` names what a census keeps
    and a respawn puts back, before `add_child()`.
  - `bushmage.gd` set its 1,500 in `_ready()`, after the scene's values, so
    every mage ignored its placement. It is set in `_init()` now, the class's
    default, and `bushmage.tscn` stores no `leash_range` (a stored value would
    replace it). The Field's mages still chase from 1,500.

**Enemies far from the player sleep** (`src/world/enemysleeper.gd`). Every
enemy ran its whole brain every physics tick wherever the player was, and 128
of them would have cost more than the rest of the game together. Four times a
second, an enemy beyond `SLEEP_DISTANCE` (1,100 px) is set to
`PROCESS_MODE_DISABLED` and one inside `WAKE_DISTANCE` (900) is put back; the
gap stops an enemy at the edge flickering. `AreaRegistry` adds one to every
area as it opens, beside `MapBackdrop`.

- **The process mode, not `set_physics_process()`.** `field.gd` freezes
  enemies with that switch while the welcome story plays; sharing it would let
  the story's unfreeze wake the map and a wake undo the freeze.
- **A boss never sleeps** (`"unpushable"`): one frozen mid-pattern because
  the player stepped back is not worth finding out about later.
- Measured in the Big Field: 88 of 128 asleep where players arrive, and the
  physics time roughly halved with it on (0.5 ms a frame against 1.1). In the
  Field, 25 of 36 sleep at the arrival.

**The kill ceiling counts every scene.** The exporter's `placed_count` sums
the instances in every scene under `scene/`, so the Big Field raised most
ceilings: five light sprites where there was one. gamedata.json is re-exported
with it, and the API's copy must match or kills in the Big Field are refused
past the old ceiling. The API's `test_killwatch.py` read "15 kills breach a
ceiling of 11" and now works the burst out from gamedata.json.

`_test_the_big_field` holds the scene: the atlas, the arrival, the ladder,
366 enemies since 0.63.0 (the fields' 256, 80 Skeleton Soldiers, 30 Skeleton Elites), the safe landing, every enemy on open floor, the bands in
order, and the 250 both in the file and once each kind is in the world (the
check that found the mages). `_test_far_enemies_sleep` drives the sleeper and
a real respawn; the walk test walks the Big Field with every other area;
`_test_chat_safety_menu` holds `/goto`. Fifteen deliberate breaks, each
caught. Played as the owner through `/goto`: the sleeper attached, all 128
enemies chase from 250, and three light enemies killed paid through the
server.

### What a frame's draws are (0.168.7)

Learned on the pinball table; true of every screen. Most of a pinball frame
on the owner's PC was handing the graphics card its draws; the script was
about 2 ms of it.

- **A canvas is handed over again every frame**, all its draws, whether or
  not anything called `queue_redraw()`. Painting less often saves the
  script's time, not the draws. Only a SubViewport left at
  `UPDATE_DISABLED` between `UPDATE_ONCE`s, shown as a texture, saves them.
  A SubViewport's own render info after an `UPDATE_ONCE` is the last frame
  it drew - a stale number, not a cost.
- **Alike draws in a row are one.** The 2D batcher joins draws of one
  texture; a word between two shapes breaks it twice (each font size is a
  texture of its own), and every polygon, arc and circle is a draw of its
  own. Hold the words to the end (`_hold_words` in pinballrun.gd).
- **A mesh is lit by 8 omni lights at most** on the Mobile and
  Compatibility renderers, paired by the cube of each light's reach.
  Join meshes past that and a lamp is dropped from all of the join,
  silently - the bumpers' rims went dark.
- **A shadow is a draw again**, per mesh. A shadow needs only the shape,
  so `SHADOWS_ONLY` meshes can carry many pieces' shadows at once.
  Alpha-blended materials cast none at all. The Compatibility renderer
  draws every mesh twice while the sun casts shadows.
- **Every font size is its own set of letters.** Text drawn at a size it
  has not been drawn at before has its letters drawn then (the game's code)
  and put in a new texture (the graphics card), kept for good. A word that
  pops by font size (`int(size * pop)`) made a dozen sizes a word; scale it
  with `draw_set_transform` instead (Crownfall's words, 0.168.8).
- **Godot caps a frame's delta** (8 physics steps), so a slow frame
  stretches anything counted in delta - the table's 3-2-1 crawled in slow
  frames. What must keep time runs on `Time.get_ticks_msec()`.
- **Measure on his renderer.** His PC runs Mobile (Vulkan), the browser
  Compatibility. A sandbox can run Mobile on software Vulkan
  (`apt-get install mesa-vulkan-drivers`, then `--rendering-driver vulkan
  --rendering-method mobile` under xvfb); OpenGL counts no shadow draws.

## A crowd sixteen times over, and other players' attacks in the tick (0.76.0)

The owner, 22 Oct, on a 16x stress test that runs smooth: "i need absolute
masterclass help to get my server to accomplish this" - the game first, then
the server (the API's swarm.py and its CLAUDE.md).

**The game at 16x was 5 frames a second.** The Big Field at 16x is 5,888
monsters; a warrior holding attack had 390 of them after him, every one
chasing, steering round its neighbours, sliding into their backs and firing,
for 40 places round him. The physics tick took 28 to 32 ms against its 12.5,
and Godot ran up to eight ticks a frame to catch up: 161 to 200 ms frames.
Measured headless in the container (the owner's PC is about 1.7 times
faster), `_bench.gd`, the warrior holding attack:

| | before | after |
|---|---|---|
| 16x, open field | 161-200 ms a frame, every frame a hitch | 10.4-11.3 ms, 10-12% hitches |
| 16x, physics tick | 28-32 ms | 9.8-11.3 ms |
| 16x, against a wall | - | 9.2 ms, 16 hitches in 868 frames |
| 12x | - | 7.9 ms, 14 in 1,011 |
| 8x, in the hall | 107 ms, every frame a hitch | about 7 ms, 0-1 hitches |

With every brain switched off the same field costs 3.2 ms - that is the
engine's floor for that many bodies, and the hitches left at 16x are frames
that ran two ticks at about 11 ms each.

- **SEATS: 64 fight at once** (`BaseEnemy.FIGHT_SEATS`; baseenemy.gd, SEATS,
  has the whole rule). A monster after somebody fights only while it holds
  one of that target's seats; one without WAITS ITS TURN where it stands,
  facing them, idle, asking again every `SEAT_RETRY_TICKS`. A seat frees when
  its holder dies, gives up, turns on somebody else or stops asking
  (`SEAT_STALE_TICKS`). One `SEAT_SWAP_MARGIN` nearer than the furthest seated
  one takes its seat, and **being hit takes a seat at once** - nothing stands
  and lets itself be killed. A boss never waits. A heavy pull at 1x is a few
  dozen, so play is as it was; only a stress crowd ever waits.
- **A waiter thinks one tick in `WAIT_STRIDE`** (4), each on its own phase
  (`waits_this_tick()`); a hit is answered on the next tick regardless. The
  bush mage takes the same seat (`bushmage.gd`), and a waiter's threat ring
  refreshes at the idle pace (`threatring.gd`).
- **The sleeper's pass is spread over its quarter second**
  (`EnemySleeper.round_share()`): it looked at every monster in one frame,
  four times a second - 19 ms of one frame at 16x. Now a round is the area's
  monsters as they were when it began, and each frame looks at its share, so
  each is still looked at once a quarter second. A jump looks at everybody at
  once (`check_now()`).
- **The readout says who is fighting**: "after you" in the F3 overlay,
  `PerfOverlay.fight_counts()` - fighting, waiting their turn, and the seats.
- **The owner panel's stress crowd** has 1, 2, 3, 4, 6, 8, 12 and 16x
  (`StressCrowd.MULTIPLIERS`).

**THEIR ATTACKS RIDE THE TICK** (presence.gd, the header). The presence server
sent every attack picture to every other game in the area in a frame of its
own, as it came: players x players frames a second, and at 128 bots in one
area that was 16,000 frames a second and most of the server's time. The hello
now says `"xt": 1` (`TICK_ATTACKS`), and the server puts the attacks made
since its last tick inside that tick's `moves` (`"x": [[who, attacks], ...]`);
`_hear_attacks()` hands them out exactly as an `x` of their own. Nothing plays
later: attacks are played back on the maker's clock, `PLAYBACK_DELAY` behind,
like the steps in the same frame. Our own come back in it and are passed over.
Either side may be older: a server from before ignores `"xt"` and sends `x` as
it did, and this game reads both.

`_test_the_crowd_takes_seats` holds the seats (the first 64 seated, the swap,
a hit, a boss, leaving and retaking, the stride, the stale seat, a freed one);
the sleeper's jump test and "a pass is spread over its quarter second" hold
the round; `_test_other_players_attacks_are_pictures` and
`_test_presence_carries_the_monsters` hold the attacks in the tick and the
hello.

### Who spent it: a hitch names the script that took it (0.151.1)

The owner's browser kept showing scripts hitches of 22-27 ms, most on
"monsters die" (9 of 91 elite deaths). The sandbox could not make them:
zz/deathbench.gd timed an elite's death at 0.4-0.5 ms for the blow, the
same with the chest's report or without it, and the frames after it no
slower than frames with no death (the sandbox's own worst, 33 ms, is its
clock). A browser runs the game's code slower, and the readout could only
say "scripts". So the game's biggest script users time themselves:

- **perfoverlay.gd WHO SPENT IT**: `spend(part, usec)` adds up a frame's
  time per part while the readout is up (`_spent_now`, set aside at the
  frame's end exactly as the marks are, `_spent_ended`); each hitch keeps
  its frame's `spent`, and `marks_text()` puts the biggest first
  (`spent_text()`, 1 ms and up, two at most): "crowd 14.2 ms · spikes go
  ×2". The panel's rows and Copy both show it.
- **Six scripts time their frame**: `_process()` is a wrapper that times
  `_timed_process()` (the old body): swarm.gd "crowd", endlessrun.gd "the
  run", endlessparty.gd "party", monstersync.gd "shared monsters",
  presence.gd "network", enemysleeper.gd "sleeper". A new big per-frame
  script does the same. testrunner_10's no-arrays-in-a-step check reads
  `_timed_process(` too.
- Not timed: the HUD (a test reads its `_process` order) and the monsters
  (their brains are physics, which the readout already splits out).
- `_test_who_spent_it()` (testrunner_11).

### The Testing Ground: the Endless's map with no run, for measuring (0.151.1)

The owner: "maybe we should make a new minigame called testing ground since
minigame is designed to spawn slimes not test", "i want monsters to be
counted on the field so if i spawn 10 at a time i know where the limit is",
and "the goal is to make a spread sheet with all enemies then figure out the
mathmatical solutions for my server to run perfect". Step 1 of three (the
sweep, then the spreadsheet).

- **Minigames > Testing Ground** (minigamescard.gd `_paint_testing()`,
  `_on_testing_go()`): the owner's alone (`shows_testing`), refused in a
  party (`in_party`, Party.in_one() - a party shares its arena); Go sets
  `GameState.testing_ground` and travels to the Endless's corridor, the
  server not asked (no day spent). The Endless's own Go clears the flag.
- **The Endless's map, no run** (endlessrun.gd `testing`, read at
  `_ready()`): `start()` and `begin_countdown()` do nothing, the run's
  plate is hidden, and testingground.gd is made. `_exit_tree()` clears the
  flag. A fall still wakes you by the chest (`knock_out()`). Alone, the
  server already seats you in an arena of your own (`endless#u<id>`).
- **testingground.gd**: the readout switched on (it counts the work); the
  horde's slimes at stage 10's strength (`SLIME_STAGE`); a panel top right
  (the readout is top left): TESTING GROUND, the work - median and slow
  (95th percentile) of the last 60 frames against the budget, green under
  80%, amber to it, red past it (`work_colour()`) - what is alive by name,
  most first, with the total (`counts()`, the horde and gmspawner.gd's
  group, named by `GmSpawner.label_of()`), **Slime horde** Off / 1,000 /
  3,000 / 5,000 (`set_horde()`, topped up `FILL_A_FRAME` a frame; a smaller
  size clears and refills) and **Clear all**. Spawn is the GM panel's.
- **perfoverlay.gd keeps the work a frame** (`_keep_work()`, `WORK_KEPT`
  240, `work_stats()`, `forget_work()`): physics + scripts + drawing, not
  the frame, which V-Sync and a browser hold to the screen's refresh.
- `_test_the_testing_ground()` (testrunner_11). zz/tgshot pictures it.

### Find the limit: the Testing Ground sweeps a monster to the budget (0.152.0)

Step 2 of the three. The owner: "i will spawn until in red ... the goal is to
make a spread sheet with all enemies", and "lets build it" for a sweep per
monster: settle until they fight, the median and the slow frames over 120,
stop at 80% of the budget, ms each at 10/50/100/200 and how many fit.

- **FIND THE LIMIT** under the Testing Ground's panel (limitsweep.gd, a child
  of testingground.gd, `build()` into its rows): a picker - **Every kind**
  (one of each kind, the horde last), **Every monster** (all 51 and the
  horde), **Horde slimes**, then each monster - a step box (+10; a boss
  picked +1, the horde +250; in a list bosses go +1 and the horde +250 -
  `step_for()`), **Find the limit** (Stop while it runs), a status line, the
  last five results, **Copy results**.
- **A sweep** (`begin()`, `_process()`'s phases): the field cleared, you put
  in the middle of the arena (`centre()`) in God mode (as it was after), then
  over and over: `SETTLE_SECONDS` (3) for them to reach you, the readout's
  work over `MEASURE_FRAMES` (120) - `PerfOverlay.work_frames()` counted each
  frame, `work_stats()` once - a row [count, median, p95, fps, physics,
  scripts, drawing], then +step round the middle (`GmSpawner.spawn()`; the
  horde through `set_horde()`). The first row is the empty field: the base.
- **It stops** (`judge()`): the median at `LIMIT_AT` (80%) of the budget
  "limit", the slow ones (95th) past the budget "slow", `MOST` 600 (bosses
  30, the horde 5,000) "most", nothing more on the floor "no room"; the empty
  field already past the limit "base" (nothing to measure against).
- **The sums** (`summarise()`): ms each the least-squares line through every
  row (and each part's: physics, scripts, drawing), fits =
  (80% of budget - base) / each, each at `CHECKS` (10, 50, 100, 200; the
  horde's 250, 1,000, 2,500, 5,000) = (work - base) / count at the nearest
  row, and `grows_with()`: each at the last row 1.5 times each at the first
  row 0.5 ms clear of the base - a cost that grows with the crowd.
- **Kept** in `user://limitsweep.json` (`save_path`; the suite's is
  user://test_limitsweep.json, deleted after); **Copy** (`copy_text()`):
  tab-separated - a line a monster (device, version, budget, base, ms each
  and its parts, fits, stopped at, why, each at the four checks, grows,
  when), then every sweep's rows. Step 3's spreadsheet takes that paste.
- While it runs the horde's buttons and Clear all are held
  (`hold_controls()`), and the panel repaints every `SWEEP_REPAINT` (1 s):
  counting hundreds of monsters is work too (labels cached by scene).
- Measured alone: one player. What a party adds (the others' pictures, their
  attacks, the server) is step 3's, with bots.
- The container cannot measure it: it draws on its CPU (llvmpipe, 36 ms with
  nothing out, so "base"), and headless its process time is not the work.
  The numbers are the owner's machine's.
- `_test_find_the_limit()` (testrunner_11); one sabotage (the stop at 80%
  off) caught. zz/sweepshot pictures it with sample results.

**Measure here (the same 0.152.0)** - the owner: "you can do most of this for
me i only need to share the real results". An area's own cost and a party's
were readout copies to paste one by one; now the readout has **Measure**
(perfpanel.gd `MEASURE_RECT`, left of Uncap, in Uncap's place in a browser),
run by `src/systems/placemeasure.gd`, a child of PerfOverlay
(`place_measure`): `SETTLE_SECONDS` (3), then `FRAMES` (120) of
`work_stats()`, kept in `user://limitplaces.json` under `place_label()` -
the area, in the Endless the stage, the slimes and other monsters out (the
swarm's stand-ins, `pass_key()`, left out), a party and whether this game
leads it - the newest `KEPT_MOST` (60), one per label. The button says Wait
3 / Measuring / Saved. Closing the readout cancels it (`set_shown(false)`).
The Testing Ground's **Copy results** (limitsweep.gd `copy_text()`) adds a
Places section, so one paste carries the sweeps and every place.
`_test_measure_here()` (testrunner_11).

**A steadier slime check (the same 0.152.0).** testrunner_9's "one walking
at a still player stops at them" failed one full run in five: the swarm's
sway follows the clock (`_sway_msec()`), and how near the slime comes swings
with it, 2.4 to 5.6 px at two-thirds size - under the 4 x `DRAW_SCALE` it
asked for about a fifth of the time. It now runs on a swarm with the clock
stopped (as testrunner_10's `_SWARM_CLOCK` does) and asks for 3 x.

### The minigames measured, and their waves in parts (the same 0.152.0)

The owner: "further improve my project lets work on chunking the mini games
and measuring everything in those" (folded into 0.152.0, not yet shipped).
Benched in the container first (zz/mgbench: a frame recorder, a driver per
minigame, `loadcost.gd`): almost every spike was a monster's FIRST
appearance - load() of its scene, a wind sprite 95 ms, the earth boss 304
ms, a water slime 31 ms; making one after that is 0.3 to 0.8 ms. Then a
whole wave in one frame, and the Forge's flood scanning its island.

- **Every minigame times its own frame** (the WHO SPENT IT wrapper,
  `_process()` -> `_timed_process()`, `PerfOverlay.spend()`): "healer run",
  "healer run screen", "healer party", "mage's stand", "stand screen",
  "descent", "descent screen", "descent party", "forge", "forge screen",
  "cut the cloth" (clothrun.gd's `_physics_process()`), "cloth screen",
  "the Crowned", "the rift" - 14, `MINIGAME_TIMERS` in testrunner_11.
- **Measure says where in it you stand**: each run joins `minigame_run` in
  its `_ready()` and has `measure_label()` - "The Descent - floor 3, room 2
  (elite)", "The Healer's Run - tier 1, 4 waves done", "The Mage's Stand -
  wave 7", "The Forge - 1:40 in", "Cut the Cloth - round 3, ice", "The
  Crowned - crown 2" - and placemeasure.gd `place_label()` adds each.
- **READY BEFORE THEY COME** (`src/systems/scenewarmer.gd`): each run hands
  its warmer (`add_to(self)`, child "scenewarmer") every scene it may bring,
  in the order it wants them (`scenes_to_warm()` in endlessrun, descentrun,
  healerrun, magestand, clothrun; the Forge's fire sprite). On a desktop
  build (`AreaRegistry.loads_in_background()`) they load on a worker, one at
  a time; in the browser (no threads, a request IS a load) one a frame and
  only when its `calm` says so - the Endless's corridor and countdown, the
  Descent between fights, the Healer's Run at the start and between tiers,
  the Stand between waves, the Cloth before and between rounds, the Forge
  before it is lit. Loaded scenes are held (`held`) so the cache keeps them,
  and go with the run. Still cold when wanted, it loads then, as before.
  The readout: "warming" time and a "scenes warmed" mark. A Healer's Run
  follower warms again when the leader's lands arrive (`follow_line()`).
  **In a browser the first second or two in a corridor or on a start
  screen can stutter while they load** - that stall used to land in a fight.
- **A look read from the record** (healerrun.gd `look_from_state()`): the
  Run, the Stand and the Cloth draw monsters as looks; `look_of_scene()`
  read them from an instance made and freed, and now from the scene's
  SceneState (inherited scenes walked by `get_base_scene_state()`; paths
  are "./name"), with `look_from_instance()` kept as the fallback. The same
  answer for every monster scene (zz/mgbench/lookcheck: 51, no difference).
- **A WAVE IN PARTS** (`src/systems/spawnbudget.gd`): every place a
  minigame brings a wave asks `may_bring()` before each monster and says
  what it took (`spent()`); the first of a frame always comes, the rest
  while `BUDGET_USEC` (2 ms) lasts, one budget for every minigame. The
  Descent's due marks wait on the floor (`_step_waves()`), the Endless's
  elites wait in `_elite_queue` (counted against the room for more,
  cleared with `_free_extras()`), the Forge's group in `_spawns_owed`
  (`_step_spawns_owed()`; the island wiped, none owed). **The suite runs
  with `unlimited` on** (testrunner_base `_play_in_a_world_of_its_own()`):
  it steps minigames by hand, many frames in one; `_test_a_wave_in_parts()`
  switches it off to hold it.
- **THE SLICES SORTED AHEAD** (forgerun.gd `_begin_scan()`, `_step_scan()`):
  the island's 15,000 floor and lava cells are gone through once,
  `SCAN_A_FRAME` (1,500) a frame from the start, into each slice's floor
  (furthest first) and lava (a cell in every slice it touches);
  `_flood_next()` takes its slice's lists, passing over cells already gone,
  where it went through the whole island in one frame (17 ms). One change
  in what it does: a tank's walkway laid OUTSIDE the island in the slice
  that starts to flood stays until it melts; the full scan erased it at
  the flood's start.
- **Measured** (container, process phase, a minigame's own worst frame):
  the Descent's wave of five 25-28 -> 2.3 ms; the Healer's Run's first
  wave 62 -> 2.4 ms; the Stand's first group 99 -> 1.1 ms (its screen 2.3);
  the Forge's flood 17 -> 3.0 ms. The Cloth was already light (0.5 ms a
  frame; its spikes were the bench's bot). Maps' floors were measured too
  (the Endless's 17 ms of a 70 ms load frame, the Forge's 25) and left
  whole: endless.tscn is built by buildendless.gd and the Forge's floor is
  edited in play.

`_test_the_minigames_name_their_time()`, `_test_ready_before_they_come()`,
`_test_a_wave_in_parts()`, `_test_the_forge_sorts_its_slices_ahead()`
(testrunner_11).

### Out of the way, what a sweep leaves, and the healer's orbs (0.153.0)

The owner, on 0.152.0, with a readout of about a hundred bosses in the
Testing Ground: "the testing ground menues are blocking my viewpoint", and
"lets improve the way anything functions if needed".

- **Less, on the readout** (perfpanel.gd `SMALL_RECT`, `toggle_small()`,
  `static var small`): the title, the big numbers, the graph and the
  hitches; More brings WHERE THE FRAME GOES, THE WORLD, the lag points and
  the spikes back. Kept while the game runs, not saved. Copy still copies
  everything.
- **Less, on the Testing Ground's panel** (testingground.gd
  `toggle_folded()`, `static var folded`): folded to its title line - the
  name, the work and More - as narrow as that, held to the right edge.
- **A spawned large slime's twin and splits are test copies too**
  (poisonslime.gd `_spawn_slime()`: in `gm_spawned`, with its parent's
  notice and leash). A large slime makes a twin the first time anybody comes
  near, so Find the limit counted half the large slimes out, and Clear all
  left the rest: 272 after a 300-slime sweep, 7 ms a frame under the next
  sweep's empty field. Found by sweeping every monster with each class.
- **Clear all takes what they left** (`BulletZone.clear_enemy_shots()`):
  shots in the air and pools on the floor (115 pools outlived that sweep).
- **The healer's orbs share one list a tick** (turretprojectile.gd
  `targets_now()`): each orb went through every monster in the area every
  physics tick - and in the Endless the 256 swarm stand-ins are in
  "enemies" - 4.4 ms of physics a frame with nothing to hit (container;
  0.6 not shooting). The first orb of a tick lists what can be hit with its
  hurtbox centre and radius; an orb asks again (valid, aimable) only of one
  in reach. 4.4 -> 1.0 ms, damage unchanged. The trail's particles were
  measured and are not the cost.
- **His hundred bosses** (browser, PC): 34 fps, drawing 18.9 of 27.7 ms,
  "spikes rise" in 168 of 187 slow frames, 410 spikes gone in one frame. A
  boss's spikes are its cost - about 0.2 ms of drawing a boss on his PC -
  and a real fight has one to four; not changed (the spikes were batched in
  0.137.5).
- **The class sweeps** (zz/classsweep.gd, the container): Find the limit's
  rules with a class holding attack in god mode, the monsters at a million
  health so the crowd holds, headless (physics + scripts; the headless
  "drawing" is the frame cap's wait). Results go to the limits sheet.

`_test_less_in_the_way()`, `_test_what_a_sweep_leaves()`,
`_test_the_orbs_share_a_list()` (testrunner_11).

### Every shot, every effect, and a spawner that keeps its scenes (0.154.0)

The owner: "now that we have the spreadsheet it is time to do the math and
figure out exactly how many enemies i can have for phone and pc but we also
have not measured effects or projectile yet".

- **Every shot and Every effect in Find the limit**
  (`src/world/endless/stresskinds.gd`, preloaded, no class_name;
  limitsweep.gd `EVERY_SHOT`, `EVERY_EFFECT`): the same sweep over what is
  not a monster. A shot (`shots()`, 8: the archer's arrow, an element's
  arrow, both slime shots, both sprite orbs, the bullet field's orb and big
  orb) is held in the air round you - slow (`HELD_SPEED`), made to last
  (`HELD_LIFE`), flying away from you so none lands - `SHOT_STEP` (100)
  more a step, orbs `ORB_STEP` (500), checks at 100, 500, 1,000 and 2,000.
  An effect (`effects()`, 11: the seven party attacks as your screen draws
  another player's, a blow's sparks, a cast sparkle, a hit with its number,
  a death and a new monster) is fired `RATE_STEP` (10) more a second; a hit
  or a death is done to `CROWD` (40) archers already after you, a new one
  made `MADE_AWAY` from the crowd. A result says what it counted (`per`:
  out, in the air, a second) in its line and in a Counted column at the end
  of Copy results. Clear all takes every shot the sweep made
  (`StressKinds.clear()`, group `stress_shot`).
- **The Testing Ground's spawner holds its scenes** (gmspawner.gd
  `scene_for()`, `_held`): a monster made from a scene does not hold the
  scene, so with nothing else holding it Godot's cache let it go and the
  next `load()` read it from disk again - 3.8 ms for an archer in the
  container, on every spawn, 4.5 of a spawn's 5 ms; 0.8 ms now. A
  minigame's warmer (scenewarmer.gd) and the respawner already held theirs.
- **What the sandbox measured** (zz/projsweep.gd, zz/fxsweep.gd,
  zz/drawsweep.gd; the container - headless for physics and scripts, xvfb
  and opengl3 for what is drawn; the limits sheet's Shots and effects and
  Budget tabs):
  - a monster's shot in the air 0.004 ms, arrow, orb or ball alike; a bullet
    field orb 0.0008; making a shot 0.04 ms, a sprite's orb 0.43;
  - another player's attack on your screen, for each one a second: wave
    0.025 ms, axe 0.018, spike 0.064, meteor 0.12, dynamite 0.058, healer
    orb 0.068, heal 0.090 - a healer shooting ten a second is about 0.7 ms
    on every other screen in the party;
  - a hit with its number 0.003 ms for each one a second (0.0004 with
    numbers off), a blow's sparks 0.006, a cast sparkle 0.009;
  - a death and the monster made in its place 0.03 to 0.12 ms of the frame
    for each one a second, a boss's 0.4;
  - what is drawn (xvfb, opengl3): an area as it plays is 110 to 180 draw
    calls (the Testing Ground's panel and readout about 300 more); a
    monster 5 to 12 (a large slime 10 to 12); a shot in the air or an orb
    next to none, they are drawn together; another player's attacks, for
    each one a second: wave 3.5, axe 10, spike 18, meteor 28, dynamite 12,
    healer orb 9 - a healer's ten orbs a second are about 90 draw calls on
    every other screen. The container cannot time drawing (no graphics
    card): the Budget tab's cost a draw call is an estimate until the
    owner's PC and phone runs.

`_test_every_shot_and_effect()` (testrunner_11).

### Health bars drawn together, the orb in layers, a phone at 40 (0.155.0)

The owner, of the limits sheet: "we need to optimize now", then "lets do
it the phone also". Measured first (zz/drawparts.gd, xvfb and opengl3):
20 archers round you were 214 draw calls a frame, 107 with none of them -
a monster's bar and the number on it were 4.5 of its 5. The renderer draws
in one go what lies next to each other on one texture and material; a bar
is two textures (empty and full), its number a third (the font's), and
each came between one monster's sprite and the next's.

- **One sheet** (`src/shared/barsheet.gd`, preloaded, no class_name):
  the four bar pictures (`SOURCES`: a monster's and a boss's, empty and
  full) are copied at run time into one texture, `GAP` (1) transparent
  pixel apart, and each bar wears `AtlasTexture` cuts of it (`wear()`,
  `cut_of()`). The art files are untouched; the sheet is only in memory.
  Where a picture cannot be read back a bar keeps its own.
- **One layer**: a bar is at `BAR_Z` (20), not relative, and its number
  one above (baseenemy.gd `_wire_health_readout()`): every bar, then every
  number. So a bar shows over a wall or a monster standing in front, as a
  name does in most games (the owner chose it). Damage numbers are still
  above (the floatinglabels container, z 90); fog and sky layers over 20
  still cover bars.
- **Measured**: the layer alone saved 16 of the 107 (bars still alternated
  empty, full, number); the sheet and the layer 46 - 214 -> 168. An
  outlined number cannot be drawn with the letters (the outline is another
  glyph texture); a shadow can (119, tried in drawparts.gd TRY=3 and
  pictured, bars_compare.png). The numbers keep their outline - it was
  made thick for reading.
- **The healer orb in layers** (turretprojectile.gd `_dress()`): glow z
  -1, core z 1, wisps z 2, so every orb's glows are drawn together, then
  cores, then wisps - the order one orb drew them. A party healer's orb on
  another screen 9.35 draw calls a second each -> 3.85 (zz/projsweep.gd).
- **Lightest, 40 a second** (settings.gd `PHYSICS_RATES`,
  `PHYSICS_TICKS`, `PHYSICS_CATCH_UP` 2; Options "Lightest (40/s)"): half
  of Smooth's ticks, a third fewer than Light's. A phone takes it as a
  fourth `PHONE_STEPS` step - a phone already on Light is moved on once,
  a new one starts on it (`PHONE_DEFAULTS`), a laptop never. Physics
  interpolation draws between ticks, so movement stays smooth; the fastest
  shot (540 px/s) moves 13.5 px a tick, less than a hurtbox and a shot
  together.
- **Two editor warnings gone**: stresskinds.gd (0.154.0) preloaded
  `RemoteAttacks` and `CastSparkle` under their own global class names.

`_test_drawn_together()` (testrunner_11); testrunner_10's and
testrunner_3's phone checks expect Lightest.

### The bar along the bottom drawn once (the same 0.155.0)

The owner, of the HUD's draw calls: "lets do this The HUD", then "yes
upgrade and improve as needed". The HUD was 96 of an empty area's 107 draw
calls every frame (hotbar 51, nav bar 33, health, mana and stamina 12),
though most frames nothing on it changes.

- **`src/ui/hudpicture.gd`** (preloaded, no class_name; the HUD's
  `bar_picture`, made last in its `_ready()`): the nav bar and the hotbar
  (`PARTS`) move into `barpicture`, a CanvasLayer of the HUD's own layer
  number at the nav bar's old place, whose `custom_viewport` is a
  SubViewport. Its Controls stay in the main window's tree, so clicks,
  hovers, tooltips and drags to and from the bag reach them as before
  (zz/hudprobe: a click and a drag each way; zz/hudshot clicks Menu through
  the picture at 1 and 1.5 times). A Sprite2D (`barpictureshown`) puts the
  picture on the screen where the nav bar was: the dropdowns and every
  window are still over the bar. **Find the parts by `%navframe` and
  `%hotbar`**: `get_node("hotbar")` from the HUD finds nothing now.
- **Drawn only when asked** (`ask()`, UPDATE_ONCE, once a frame however many
  ask): anything in the parts redrawing (a value, words, an icon, a hover,
  a theme override), showing or hiding, moving or resizing, coming or
  going, the window resizing - and every `SAFETY_SECONDS` (0.5) for what
  changes without saying so. **A part that changes its look another way -
  a modulate tween, a shader on TIME - is drawn at most twice a second
  here**: mark it with `bar_picture.ask()` or keep it out of the bar.
- **Pixel for pixel**: the SubViewport is the strip the parts cover
  (`_fit()`), stretched as the window stretches the game
  (`size_2d_override`, so letters are drawn at the screen's size;
  `drawn_scale()` is the final transform's scale at Screen, 1 at Low) over
  whole game units that are whole pixels (`whole_step()`: 2 at 1.5 times,
  4 at 1.25); `shown` is a Sprite2D because a Control's place is rounded to
  a whole unit, half a pixel off at 1.5. The picture is premultiplied, so
  `shown` blends it so; it never interpolates. The same pixels as before at
  1280 x 720 and at Low; at 1.5 times or 1366 wide an edge here and there
  lands a pixel over.
- **Health, mana and stamina stay drawn every frame** - in a fight they
  change all the time, and a picture redrawn every frame costs more.
- **A drag icon goes on a layer of its own, over everything (0.155.1)**
  (inventoryslot.gd `lift_above_everything()`, right after
  `set_drag_preview()`; `DRAG_LAYER` 200, "dragicons" under the root).
  Godot parents a drag preview under the control the drag began on, and
  its z of 4096 orders it only within that CanvasLayer: a key's icon was
  drawn inside the bar's picture, and any window's stayed under the
  Testing Ground's panel (layer 5) and the readout (128). **And the
  Testing Ground's panel steps aside while anything is dragged**
  (testingground.gd `_notification()`, NOTIFICATION_DRAG_BEGIN / END):
  the bag opens under it, so a drop there landed on the panel and went
  nowhere. The owner, the first evening: "dragging item from hotbar to
  inventory dousnt work because the item goes behind the panel".
- The HUD hidden hides the bar's layer too (a CanvasLayer inside another is
  not hidden with it), so it takes no clicks. `HudPicture.enabled` false
  keeps a new HUD's bar live; `detach()` puts the parts back.
- **Measured** (zz/hudshot.gd, xvfb + opengl3): an empty Testing Ground 111
  draw calls a frame -> 28; 20 archers fighting you 166 -> 83, the picture
  drawn twice a second (the safety's); a phone's layout (five keys, Menu)
  66 -> 32.

`_test_the_bar_drawn_once()` (testrunner_11). touchpad.gd finds the parts
by their unique names, by their plain names in a HUD put together without
the scene.

### Every look drawn once, the stand-ins lighter, the readout's draws honest (0.156.0)

The owner's phone after 0.155.1, a boss fight with the horde in the
Testing Ground: 30 fps, 11 hitches of 6,952 - one of 3,243 ms, "waiting"
(the browser and the graphics card, not the game's code) with "spikes go
x3" in it; physics 9.1 ms a tick at 40; "draws 209" and a spike line's
"draws +243". Then: "WE NEED TO LOOK INTO EVERY CRACK SO IF WE CAN IMPROVE
IT WE WILL", and yes to: warm the fight's effects, lighter fighting
physics on a phone, the boss's spikes drawn together.

- **Every look drawn once, out of sight** (`src/systems/shaderwarm.gd`,
  from AreaRegistry `_on_scene_changed()` for the first area of a
  session). A graphics card draws with a program built from the shader and
  the way it is drawn - a sprite, a line, a shape, a crowd of copies (and
  lit or not) - and Godot builds each the first time it is drawn; in a
  phone's browser that can hold the screen. Measured with Mesa's capture
  (`MESA_SHADER_CAPTURE_PATH`, zz/firstdraw2.gd: every program built put on
  the fight's clock): 36 built before a fight and 4 to 7 in the middle of
  every one - the hit flash at the first blow, the death crumble and a
  CPUParticles2D's dust at the first death, a strike's sparks, the ice
  arena's fog and snow and the light arena's dazzle and eclipse at their
  phase. Now, two frames after the area arrives, every look in
  `SHADER_FILES`, `SHADER_CODE` (shaders written in code - Godot builds
  one program a code, so a copy warms them all) and `PLAIN_LOOKS`
  (CanvasItemMaterial blend and light), and no material, is drawn each way
  it is drawn (`Mode`) for `WARM_FRAMES` (3) frames - as the renderer's
  own items (RenderingServer canvas items: nothing thinks, collides,
  counts or plays), under everything (z CANVAS_ITEM_Z_MIN) and
  `WARM_ALPHA` (0.02) faint, at the view's middle; with lighting "full"
  again lit, by a light of its own (`GHOST_LIGHT`, a light layer nothing
  else uses). 58 programs before a fight (91 lit), **none during it**, for
  every class, every boss and lighting full. spikefx.gd's own warming
  (0.137.5) went with it. **A new look goes in those lists**:
  `_test_every_look_is_warmed()` fails on a .gdshader, a shader in code
  (`.code = X` where a `Shader.new()` is) or a CanvasItemMaterial combo
  left out (`NOT_WARMED` names the one drawn from the first frame).
- **"first draws" on the readout** (perfoverlay.gd FIRST DRAWS, letter
  `!`): while the readout is up, each node added is looked at as the frame
  goes to the renderer (`_look_at_new_items()`, from `_on_pre_draw()`), and
  a look that was not warmed (`ShaderWarm.look_key()`: its material's
  shader code or blend and light, and its mode) marks the frame, once a
  look a session. A freeze with one in it is a first draw; one without is
  not. Only while the readout is up (`_watch_new_items()`).
- **The stand-ins cost less a tick** (swarm.gd `_move_proxies()`, ONLY
  WHAT CHANGED). Timed piece by piece (zz/fightbench.gd, headless, a
  phone's 40 ticks): the empty arena 0.62 ms a tick, of it 0.3 the swarm
  calling `stand_on()` by name on all 256 stand-ins every tick, the parked
  ones too - not the calls but touching 256 nodes. Now the swarm notes each
  one's slime (`_shown`) and leaves a parked one alone (0.62 -> 0.33 ms),
  and one on the slime it stood on is only moved. **On a phone** it waits
  until its slime is drawn `PHONE_STAND_SLACK` (3 px, under its 7 px
  hurtbox) off (`stand_slack`, set by endlessrun.gd beside the steps), so a
  crowd standing round the player is left still: the fight's tick 1.62 ->
  about 1.45 ms here. A computer still follows to the pixel (the swarm's
  twin test holds it to the bit). **The fighters were not the cost**: the
  20 elites' brains were 0.25 ms of the 1.6 (switched off), the boss 0.1,
  the horde's stand-ins 0.4, the empty arena 0.6 - so their thinking was
  left as it is.
- **The spikes were drawn together already.** Hiding the risen spikes for
  two frames at a time and counting the world view's own draws
  (zz/spikedraws.gd): 0.2 to 0.4 draws a spike, with or without the horde
  and elites. Drawing them from bands of the floor (one draw a band) was
  built, measured (0.29 a spike) and taken out again: it bought nothing and
  put a spike's picture up to a band out of place.
- **The 243 was the readout** (perfoverlay.gd THE SCREEN'S DRAWS, NOT THE
  PICTURES'): the renderer's total counts a picture's redraw (0.155.0) in
  the frame it happens - about 210 calls when the readout's text changes,
  five times a second. `draws` is the screen's own now (`screen_draws()`,
  the root view's canvas), both rows say it (`draws_text()`, "+N redrawing
  a picture" beside it when one was), and a spike line says "a picture
  redrawn (N draws)" apart from the screen's change.

`_test_every_look_is_warmed()`, `_test_the_stand_ins_cost_less()` and
`_test_the_readout_counts_the_screen()` (testrunner_12 - part 11 is at
245 KB).

### Every batch size warmed on arrival, and a knock-out mid-volley (0.194.3)

- **The owner's readout, the warrior's Descent after floor 6:** 173 of
  14,778 frames over 25 ms, mostly "drawing" - five of 20-22 ms in one
  second as the keeper cast ("spikes appear x10", +14.9k triangles); boss
  casts 19% hitched, monsters dying 9%, spikes appearing 7%. No "first
  draws" on it, so no look went unwarmed.
- **Measured (zz/descentbench.gd, sandbox only):** floor 7's keeper room,
  the candles switched off and on every 90 frames: 104 draws a frame either
  way, the same triangles. **Not the candles** (the first guess, wrong).
  The triangle jumps are the spike rings' blank slots (MeshRing draws every
  slot: 72 rings -> 128 slots x 240 triangles) - harmless. What changed
  mid-fight was the slots: bullets 64 -> 128 -> 256, rings and sparks 64 ->
  128, each a number the browser had not drawn (meshring.gd THE COUNT DRAWN
  IS THE STALL, 0.174.2: about 20 ms each on his card). The best lead, not
  proven on his machine.
- **The fix.** `MeshRing.warm_sizes()`: for `WARM_FRAMES` (3) frames, one
  blank copy of the drawer at each of `WARM_SIZES` (64..1024) - its own mesh,
  material, texture, layout and light mask (RenderingServer items under the
  drawer's item, all-zero buffers, a huge custom AABB) - once a session per
  look (`look_of()`) per area. Called right after `wear()` by the drawers
  that come with an area: bulletfield.gd, spikefx.gd (rings, sparks),
  swarm.gd (both), healerrun.gd. NOT fxparticles.gd: a kind is made at its
  first use, mid-fight, where five sizes at once would be the stall.
  spikefx.gd's ring and spark buffers now grow in powers of two
  (`nearest_po2`), so no odd size (130, 144) is ever drawn unwarmed.
- **Knock-out mid-volley.** Solo in the Descent, the blow that would kill
  calls `knock_out()` -> `_end_run()` -> `clear_enemy_shots()` ->
  `field.clear()` INSIDE `take_damage()`, while BulletZone._process() was
  still looping the hits: "Out of bounds get index 2". The loop now stops
  when the list is shorter than its count.
- Gotchas met: `Mesh.surface_get_format()` is ArrayMesh's only (a QuadMesh
  has none: read `surface_get_arrays()`); a RefCounted at
  NOTIFICATION_PREDELETE cannot call its own functions (inline the frees);
  headless runs report a RenderingServer MultiMesh's count as 0 (the test
  allows it; under opengl3 it reads 64..1024).
- Tests: `_test_batches_warm_every_size()`, `_test_a_knock_out_mid_volley()`
  (testrunner_14; the second sabotaged and watched go red). To confirm on
  his PC: the Descent's floors 6-7 again, the readout pasted - the drawing
  hitches at "spikes appear" and "boss casts" should drop.

