# Guide: world

Covers town, the Field and Big Field, areas, map, events, signs, difficulty dials.
Search this file for a heading; do not read it whole.

<!-- The sections below are moved word for word from CLAUDE.md (0.194.5). -->

### The Big Field is built from a plan, walled piece by piece (0.94.0)

The owner, 28 Oct: "we need to mix the maps from earlier with these ones to
make it more complex", then "we have to add the walls all around the map
nice and perfectly the doors all of it and i need to make sure my stress
test works on everything also". The plans and pictures are in the commit
folder's MAPS_PLAN.txt; this is what was built.

- **Three steps, none by hand.** `tools/maps/bigfield.py` (Python: numpy,
  scipy, Pillow) lays out the map and works out every wall piece, and writes
  `tools/maps/bigfield_build.json` (seed 22) and pictures;
  `src/tools/buildbigfield.gd`'s `build()` writes `scene/bigfield.tscn` from
  it; then the Big Field's spawns go into `data/gamedata.json` (the export)
  and the API's copy. Changing the scene in the editor is lost the next
  build - change the plan. `tools/maps/` has a `.gdignore`: Godot never
  imports or exports it.
- **The plan** (until 0.134.9; now the microchip, below). THE CROSSROADS (52
  x 34 cells, you arrive in its middle) and a wing a tier off it: the courts
  (light, wind; pillared halls) west; the chasm (water, ice, the electric
  and poison oddities) north, two long halls either side of a rift crossed
  by three bridges; the caverns (earth, its arena and Champion pack)
  north-east; the fortress (fire) south-east, a gatehouse and a grid; the
  descent (dark) east, two rings of halls and the ladder at its heart; the
  crypt (skeletons) south-west. 385 x 322 cells, four times the old map; 282
  monsters in 89 packs, one land a room, none within 400 px of the arrival.
- **Walls that fit (`tools/maps/walls.py`).** Every edge between floor and
  dark gets its crypt piece: the back wall on a top edge, the front wall on
  a bottom, a 9 px column on each side, the four corners where two meet. The
  pieces come in a few sizes (runs 101/51/26 and the 17 px pillar; columns
  58/36/35), so each wall line may sit a few px off its cell line, where the
  floor tile under it is hidden by the wall itself - a column within 9 px,
  a back or front wall within 28. `solve()` picks every line so every run
  and column is whole pieces, end to end, nothing over anything; shapes and
  corridors are only ones it can wall (rooms of rectangles, every step wide
  enough for a piece, rock between any two places for both their walls).
- **A wall pillar is plugged.** A pillar's body is the bottom 12 px of it, a
  run's the whole 28: beside a door or at a wall's end a player squeezed in
  over one and out into the dark. `ysortworld/props/pillarplugs` fills the
  18 px over every wall pillar. A pillar is 30 tall to a run's 28, so one at
  the end of a back wall a column comes down onto stands 2 px lower.
- **The rift is tiles.** The north hall's south edge is the plateau's own
  cliff (two rows), the south hall's north edge its rim, the bridges' sides
  rims, the joins the tileset's inner corners - collision and all, on the
  walls' layer, so shots stop at its edge. No crypt wall there.
- **Doors and gates.** A crypt door (`scene/crypt/door.tscn`, shut until
  opened) across each way into the chasm, the caverns, the fortress and the
  crypt, and the two passages down the descent: a pillar, the door and a
  pillar across a 6-cell corridor, each pillar up to 4 px off its column so
  the door fits whatever the columns' lines. Three shortcuts back to the hub
  (the courts', the chasm's, the caverns'), each a row of spike doors on the
  root with a lever in its wing's far room, as the Field's boss gates are.
  With every gate up, every monster can still be walked to.
- **What the old map's tests asked, the new one's ask** (testrunner_1
  `_test_the_big_field_is_dressed`, testrunner_2 `_test_the_big_field`):
  every edge walled (9,776), no two wall pictures over each other, nothing
  solid on a monster's spawn, 6 doors, 3 gates, each land in its wing, the
  courts nearest and the descent furthest, the crypt skeletons only. The
  walk test holds the walls.
- **The stress test, in sight (`stresscrowd.gd`).** `AREAS` is the Big Field
  and the Field. A copy's spot must be on the floor's navigation AND in a
  straight line from its monster with no wall between (`_in_sight()`, layer
  1): navigation joins rooms round corners, so a spot 40 px away could be in
  the next room or over the rift. Benched headless at the thickest pack, 4x:
  physics 2.4 ms a frame, the old map 4.0; 8x 4.9 against 8.1 - packs behind
  walls are far fewer awake (132 of 2,300 against 486 of 2,928).
- **The backdrop stacks its runs (`mapbackdrop.gd` `_stacked()`).** Rows of
  runs, one above another with the same ends, are one rectangle: the new
  map was 2,667 rectangles in rows, a few hundred stacked.

### The Big Field is a microchip (0.134.9)

The owner, 9 Nov: "more land we need this map to be 2x larger so we can
have more enemies and tides actually matter", then "get rid of long walk
ways anc connect all the areas", "build it like a microchip design", "make
sure walkways are symetrical" and "we do not need so many walkways". The
approved picture is the commit folder's bigfield_microchip.png. Folded into
0.134.9, which had not shipped. The three steps above are unchanged.

- **The chip.** 540 x 450 cells, twice the old floor. The die (the
  Crossroads, an octagon; you arrive in it) in the middle, six wing blocks
  round it in a 3 x 2 grid - the courts north-west, the chasm north, the
  caverns north-east (its arena beside the die), the crypt south-west, the
  fortress south, the descent south-east (its rings and the ladder). Every
  block is a grid of rooms linked comb-style: a spine and short links, no
  long walkways, left and right halves mirrored. A ring of 66 pads runs
  round the edge (`RING`, `PADS_X`, `PADS_Y`), each pad its nearest wing's,
  every other one holding a pack; bond wires join it to the blocks.
- **Ways in.** The die's pins up and down (`PIN_X`) are the 4 crypt doors,
  to the chasm and the fortress; left and right (`PIN_Y`) are open. No spike
  gates: every wing is a short walk off the die, and with the doors shut
  nothing is closed off.
- **Monsters.** 536 in 152 packs (was 282 in 89): a pack to a room, two to
  one of 900 cells or more, three to an arena, two to a chasm bank. The
  chasm's four smallest rooms open with its Sparks and Ooze; the crypt's
  Elite is in its furthest room of its own (never a pad). 92 Skeleton
  Soldiers and 7 Elites in all.
- **Waystones.** The Crossroads' by the arrival, each wing's in its heart
  (a trip by stone saves the walk in): the courts' and the caverns' mirrored,
  the crypt's and the descent's (by the ladder), the chasm's and the
  fortress's on the middle line. `WAYSTONE_CELLS` in bigfield.py, written to
  the build file's `"waystones"`; `src/world/waystones.gd` `STONES` carries
  the same pixels by hand. No pack within `WAYSTONE_CLEAR` (18 cells).
- **Lands.WINGS** says where: the caverns east, the fortress south, the
  descent south-east.
- **gamedata.json.** Only the Big Field's spawns and the `placed_count`
  they change were rewritten (the sandbox has no editor for the export);
  the export in the editor gives the same.
- **Your map starts again.** The area is a new size, so WorldMap drops the
  Big Field's saved fog on load (its different-size rule).
- **What the tests ask now.** Not "the further, the harder" (the chasm and
  the fortress sit nearest, in the middle column): every wing under 4,000 px
  from the arrival on average, the courts nearer than the descent. The
  swell's monsters are checked by the room they stand in (pads lie outside
  a wing's box). The zoomed-out chunk check counts chunks that touch the
  view, not chunks shown (a chunk between SHOW_MARGIN and HIDE_MARGIN keeps
  what it was). The waystone check reads the arrival from the build file.
- **Also:** the Crowned room's victory teleporter now hears a player step
  off it too (`body_exited`, buildcrowned.gd and boss.tscn).

### The Field is built from a plan too (0.94.2)

The owner, 28 Oct: "work on the next map field", then candidate B ("sounds
good resume"). MAPS_PLAN.txt, THE FIELD CANDIDATES and BUILT, has the plan;
this is what was built. Folded into 0.94.2, which had not shipped.

- **The same three steps as the Big Field.** `tools/maps/field.py` (it
  shares bigfield.py's rooms, routes and `walls.py`) writes
  `tools/maps/field_build.json` (seed 38; the candidates were 33, 38 and
  40); `src/tools/buildfield.gd`'s `build_field()` writes
  `scene/field.tscn`; then the Field's spawns go into `data/gamedata.json`
  and the API's copy. Change the plan, never the scene.
- **buildfield.gd extends buildbigfield.gd** (by path, no class_name) and
  overrides three things: `_ladder()` (ladderdown to bossarena.tscn,
  `boss_entrance`, and the `boss_ladder` portal 27 px below it),
  `_gates()` (the three spike doors `spikedoor`, `spikedoor2`, `spikedoor3`
  on the root, the levers `levergatesout` and `levergatesin` aiming at
  `../../../spikedoorN` - the names the suite and the server's lever
  memory already knew) and `_monsters()` (a leash only when the plan gives
  one: the Field's keep their own, a bush mage's 1,500). The Big Field's
  builder gained `root_name` and nothing else; its build is unchanged.
- **The map.** 150 x 108 tiles (2,400 x 1,728 px), about twice the old
  Field. You arrive top left (`field_entrance`); a fire route (tier 4:
  Coven, Elite, Swarm, Coven) over the top and down the right, a dark
  route (tier 5: Splitters, Hunters, Nest, Coven) down the left and along
  the bottom, round a solid middle nothing is dug through; both end in the
  exit hall, where a plain Elite pack (a skeleton elite and two soldiers)
  stands by the outer lever, the passage down has the spike gate across
  it, and the ladder's room is below with the inner lever. 27 monsters in
  9 packs, none within 400 px of the arrival; 3 crypt doors (below the
  landing, between the last two fire rooms, into the exit hall).
- **A door is solved first (`walls.py`).** The old solver could not fit a
  door when both its columns' allowed lines were sparse. A door's band is
  now given before solving (`e["door"]`), `_door_cost()` in `solve()`'s
  `allowed()` keeps a line the door fits, and `pieces()` splits the column
  round it. The Big Field's plan rebuilds to the same file byte for byte.
- **Both maps' dressing is one check** (testrunner_1
  `_check_dressed_map(scene_path, title, want)`: pieces, edges walled,
  doors, levers, spikes, gate words, each land, what is behind the gate).
  testrunner_9's `_test_the_field_is_dressed()` and `_test_the_field()`
  hold the counts, the arrival, the guard nearest the outer lever, the
  leashes, the spawns in gamedata.json against the scene, the ladder and
  the road, and the builder's overrides. testrunner_7's slime check reads
  both fields (the Field places dark smalls in its Splitters pack now).
- **`placed_count` was stale since 0.94.0, and is counted again.** It is
  every enemy scene's instances across every world scene, a small slime's
  being eight a placed large plus the smalls a map places itself; the
  0.94.0 Big Field went out with the old map's counts. Harmless - the
  server's kill ceiling is eleven times the count per five minutes, and a
  player is in one area - but copy gamedata.json whenever a map changes.
  The API's test_pacing.py now counts the placed smalls, and
  test_combatbook.py's two spawn fixtures use kinds the Field still has.

### The camera zooms out to 1x, from the world (0.95.0)

The owner, of the Big Field and the new Field: "map is soo big we need to be
able to zoom out", then "all the way out i need players to be able to see the
whole map".

- **Options' Camera view goes from 3x to 1x** (`Settings.CAMERA_ZOOM_MIN`
  1.0; it was raised to 2.0 once, because at 1x the faces go). At 1x a
  player sees 1280 x 720 of the world, three times the width at 3x. The
  slider (optionsscreen.tscn, 9 ticks) and its number follow a zoom made
  from the world (`_on_zoom_from_the_world()`).
- **The mouse wheel over the world, and two keys** (`zoom_out` minus,
  `zoom_in` equals; Keybinds `MADE_HERE`, rebindable, on the Controls
  card). The HUD's `_unhandled_input()` asks `zoom_steps_for(event)`, so a
  turn of the wheel over a window scrolls that window as ever; a key held
  repeats; a trackpad's small turns add up to whole steps. Each step is
  `Settings.step_camera_zoom()`: a quarter, on the slider's grid, saved like
  the slider. On a phone it is the Options slider (the touch card says so).
- **Below 1x is not offered, on purpose.** The sleeper hides and stops every
  monster further than `WAKE_DISTANCE` (900 px) from every player; the
  camera sits on the player (no offset, no smoothing, no limits), so at 1x
  the screen's far corner is 734 px away and nothing hidden is ever on it.
  Further out, monsters would vanish and freeze at the screen's edge.
  testrunner_2's sleeper check measures the far corner (half the view's
  diagonal; it measured the whole diagonal, which at 1x is past 900).
- **Seeing the whole map is the map's job (M).** At 1x the Big Field
  (6,160 x 5,152) is about a fifth of its width on screen, the Field about
  half.
- **What it costs to draw** (the container, one Big Field pack, the sleeper
  on): draw calls 68 at 3x, 79 at 2x, 104 at 1.5x, 122 at 1x; objects drawn
  4,735 to 7,525. No more monsters are awake - that is the sleeper's 900 px,
  whatever the zoom.
- **A respawn can be seen at the edge of a wide view**, as it could at 2x:
  the respawner holds one back only within 250 px of a player. Holding it
  while on this game's screen was tried and left out - in the boss arena,
  zoomed out, the whole room is on screen and nothing would come back while
  anybody stood in it.

`_test_the_camera_zooms_out()` (testrunner_9).

### The map shows the whole area, zooms and drags (0.96.0)

The same request, answered where it was meant: "i need players to be able to
see the whole map", then "i meant the map not the player ... i meant map in
hud" - the map (M) is what had to zoom out. The camera's 1x (0.95.0) stays,
a setting.

- **The window is drawn 1160 x 640** (mapscreen.tscn; it was 520 x 480) and
  still drags and resizes. `%mapview` fills its frame and clips;
  `%mapground`, under `%mapmarkers`, draws the picture where `_layout()`
  says. The picture no longer sizes the window, so a window made smaller by
  hand is not held open by it.
- **It opens on the whole area, every time.** `_zoom` is a multiple of the
  whole-area fit (`fit_for()`): 1 is all of it, at most a tile
  `MAX_TILE_PX` (24) interface pixels across. `_centre` is the map pixel at
  the view's middle, kept so the map never leaves more of the view empty
  than it must. The wheel over the map zooms about the pointer
  (`WHEEL_STEP` 1.25 a notch; a trackpad's pinch too), a held button drags
  it (`pan_by()`), and the footer's -, + (`BUTTON_STEP` 1.6) and Whole map
  do the same for a finger. `_on_view_input()` accepts all of it, so the
  camera's wheel zoom never happens under the map.
- **Crisp at any scale.** It was floored to a whole number, which put the
  Big Field (385 x 322) at 1x in any window. Now the picture is blown up
  `MAX_SHARPEN` (6) times, nearest (`sharpen()`, at most `MAX_TEXTURE` 4096
  a side), with mipmaps, and drawn from there: smoothly while smaller than
  that on screen, pixel for pixel past it.
- **Where things are drawn is worked out, not read off a size.** `_fit`
  and `_offset` from `_layout()`; `_on_map()` is `_offset + pixel * _fit`
  for the arrow, monsters and party; a pin keeps its map pixel and is drawn
  at `_pin_at()`.
- **Ground not walked yet is drawn, darker.** `WorldMap.display_image(area,
  true)`: seen ground as it is, the rest of the painted ground `UNSEEN_DIM`
  (0.62) of the way to the fog, bare cells clear. The footer says "N%
  explored - the darker ground is still to explore". Without `whole` the fog
  is as before.
- **Every landmark has its pin, walked or not** - the ladder is what a big
  map is opened for. Monsters still show only on ground you have seen.

`_test_the_whole_map()` (testrunner_9).

### The Swell: a stirring land's monsters, more of them, real ones (0.97.1)

The owner, 30 Oct: "lets make the tests into a real feature that changes
with the land we can customize it more in hud" - the stress test (above,
"The stress test (0.65.0)") made real. Stage 1 of the commit folder's
STIR_PLAN.txt. The server's half is in the API's CLAUDE.md, "The Swell".

- **What it is.** While a land stirs, each of its monsters in the Big Field
  stands `swell` times over (2 to 4; the GM panel's World tab, the Swell row,
  on at 2x by default). The same size for every land. Shared with everyone in
  the area and paying like any monster.
- **`src/world/swell.gd`**, added to every area by AreaRegistry beside the
  stress test, acts in `res://scene/bigfield.tscn` alone. It takes a census
  of the area's monsters once (their scene, leash and the respawner's kept
  settings, their land, their respawn wait), then each `CHECK_SECONDS` (1)
  and on `Lands.changed` it builds the missing ones by the clock
  (`BUILD_MS` 3 a frame), at a spot on the floor 20 to 56 px from the one it
  swells, in sight of it, never within 400 px of the arrival. Born asleep
  past the sleeper's distance from every player, as the stress test's are.
- **Only the game running the area builds** (`_has_authority()`: the
  monstersync leader, or alone). A game that takes the area over adopts the
  swell standing by its origin (`_adopt()`) and builds no second one.
- **Real, not copies.** No `stress_copy` mark: `get_enemy_id()` is the
  monster's own, so a kill is reported and paid, and monstersync.gd numbers
  and shares it like any monster. **Its origin is
  `"<the authored origin>#swell<n>"`** (n 1 to size - 1) - not the authored
  origin, which a follower would match to the authored monster; the server's
  books read the mark (`_judge_swell`). `is_swell()` is the `swell_copy` meta
  or that mark; enemyrespawner.gd and stresscrowd.gd leave both out of their
  census.
- **Killed: back after its monster's respawn wait** (`_back_at`), at a new
  spot, and never within `PLAYER_CLEAR` (250) of a player.
- **The stir ends, moves on, or the size comes down: the extras go once out
  of a fight** (not `engaged`, not dying) - nobody's target vanishes under
  them.
- **A follower draws up to 640 monsters** (monstersync.gd `MAX_MONSTERS`, was
  400): the Big Field's 282 plus dark's 66 at 4x is 480.
- **The HUD's line names the place**: `Lands.line()` is "The Fire lands stir
  in the Fortress, south-east - 2h 14m left" (`Lands.WINGS`, `place_text()`;
  bigfield_build.json's wings), and the chip is 460 px wide (±230). Lands
  reads `swell` from the poll's world (1 from an older server, held to 4);
  `Lands.swell_size()` is 1 with nothing stirring.
- **The World tab's Swell row** sends a whole number (a step of 1 is, like a
  percent).

`_test_the_swell()` (testrunner_9): the poll's size and the line, every
land's Big Field monsters inside the wing the line names, then a stand-in
area (a water and a fire monster on a floor) - 3x builds two of the water
one only, real and beside it; killed, back after its wait; no authority,
none; 4x three; the stir moving on takes the water ones but not one in a
fight, and swells the fire one; nothing stirring, none; a fresh swell adopts.
Pictured in the commit folder (swell_before_after.png): a fire pack in the
fortress, three monsters, then nine.

### The stories: the mages' sealing, the smith, the warrior (0.123.0)

The owner: "after the mages minigame there is a story where the mages were
trying to stop a volcano from erupting by sealing it with meteors all in
attempt to save the land; the volcano erupted the moment the final meteor hit
devastating everything for miles on end; the enemies triumphed. This is
because something larger then the monsters was being conjured a being that is
irregular large beings that break the rules in a string of fate in parallel
dimensions", then "sounds good did you already get the tanks lore?" - the
smith's, from FORGE_PLAN.txt. Both are told in the game's story screen
(StoryScreen, storyscene.gd: black, a line at a time, any key skips), once a
character, remembered with the opening story's `field.gd story_seen()` /
`mark_story_seen()` under their own keys.

- **The sealing** (magestandscreen.gd `STORY`, five lines): the stand's
  `finished` (the portal fell) is wired to `_on_stand_over()`, which waits
  `STORY_AFTER` (2.5 s, the fall's words first) and calls `tell_story()`.
  While `story` plays, `_input()` leaves every key to it - the screen
  otherwise takes every key, and the story skips on an unhandled one.
- **The smith** (forgerun.gd `STORY`, four lines): `_tell_story()`, deferred
  from `_ready()`, the first time a character arrives on the island -
  `tells_story()` is false on a suite's stand-in (a `player_override`, or a
  parent that is not the current scene).
- **The warrior** (descentrun.gd `STORY`, five lines; the owner: "the
  warrior was battle tested his whole life monsters were always a threat;
  dungeons were progressive trials for acquiring power ... this dungeon was
  different it was a trap ... The warrior did not have unlimited stamina or
  magic"): `_tell_story()`, deferred from `_ready()`, the first time a
  character enters the crypt - the Forge's rule for when (`tells_story()`).
- **On the site**: the Lore page's chapters IX "The Sealing", X "The
  Smith" and XI "The Trap" (Into the Deep and Your Part in It are XII and
  XIII now).

`_test_the_stories_of_the_stand_and_the_forge()` (testrunner_10).

**The guardian, the healer's story (0.132.0).** The owner: "a guardian of
light; in search of her mythic weapon; the rumor has it that it is not
supposed to exist in this dimension ... she only cares to carve a path with
her laser". healerrunscreen.gd `STORY` (five lines), told by `tell_story()`
from `_ready()` the first time a character opens the Healer's Run (key
`#guardian`) - only with a HUD (`hud`, which the card always hands it), so a
suite's bare screen never tells it. While it plays the run waits on its
tutorial (`start()` asks `story_playing()`), any key or a tap skips it
(Escape too, not Leave), and `_go()` ends it so no run starts under it. Not
by class: everyone plays the Healer's Run as the healer, as the Stand and the
Forge tell theirs to all. The Lore page's chapter XII "The Guardian" (Into
the Deep and Your Part in It are XIII and XIV). `_test_the_guardians_story()`
(testrunner_10).

**The shopkeeper talks (the same 0.132.0).** The owner: "the thing im missing
is background scenes so my alternative is to use chat bubbles", then the
shopkeeper's lines, and "we can make multiple chat bubbles for when a player
walks in again". `src/shared/speechbubble.gd` (no class_name; preload it):
`say(over, lines, at)` puts a bubble on a character, its tail's tip at `at`,
each line typed out, held, then the next, and the last fades and frees it -
world pixels at `SCALE` 0.4, `Z` 60 over the room; the paper is sized from
the label's own rows. `times_said()` / `note_said()` count greetings per
character in the seen file (section "talk"). shopkeeperanim.gd `greet()`, on
each arrival with the wave: `GREETINGS[0]` (the owner's four lines) the first
time a character meets him, then the rest in turn, round again
(`greeting_for()`); never while one is being said or within
`REGREET_SECONDS` (45). Any character can talk the same way.
`_test_the_shopkeeper_talks()` (testrunner_10).

**And a keeper hits at full (the same 0.123.0).** The owner: "fire boss in
warriors run was doing 0 damage to warrior". Measured on a 180-health warrior
in the sandbox: on the first floor's half (FLOORS' `"taken"`), on top of
every hit's half and the defence tier, the Fire Keeper's burns came to 1 each,
its pincer orbs to 4 and its spikes to 13 - about 20 a second - and the ward
(72) soaked the first several seconds, so health never moved in a quick
fight. Now descentrun.gd `taken_for(kind)` is 1 in a keeper's room on every
floor and the floor's share in every other (`_arrive()` sets `floor_taken`
from it): burns 2, orbs 8, spikes 27, about 45 a second. (With the seven
floors, below, a keeper's room is its floor's `"keeper_taken"` instead.) The packs keep
their softer hits. Held in `_test_the_descent_is_kinder()` (testrunner_9).

**And the axe comes back to hand in each room (the same 0.123.0).** The
owner: "axe stays there every round no respawn lol". Every room of a run is
the same floor dressed again and the warrior is moved to its entrance, inside
the axe's `LEASH`, so an axe left spinning went on cutting the next room's
pack. `_arrive()` calls warrior.gd `put_axes_away()`: the axe and its twin
are called home (`recall()`, so other screens' pictures come home too) and
freed at once, and the next throw is the warrior's. Held in
`_test_the_double_axe_in_the_descent()` (testrunner_10).

### The boss gates in the Field: a lever on each side

The Field's three spike gates (`spikedoor`, `spikedoor2`, `spikedoor3`, at
the scene's root) stand between the field and the ladder down to the bosses,
and climbing back up lands you inside them. The owner, 5 Oct: "set up that
lever to release the 3 gates by boss exit". So there are two levers under
`ysortworld/interactables`: `levergatesout` on the field side, and
`levergatesin` beside the ladder, where you come back up. Both drive all
three gates and toggle them; the Field loads with the gates up.

- **On means open.** `lever.gd`'s settings always said so ("a lever that
  starts thrown holds its door OPEN"), but the sum said the opposite - and no
  scene had wired a lever to anything until these, so nothing caught it. Wired,
  the gates fell as the Field loaded and the first pull closed them.
  `doors_raised()` is the one place it is decided now.
- **Levers on the same doors move together.** A throw tells every other lever
  that drives any of the same doors where they went (`follow_doors()`), so the
  lever by the ladder never reads "off" over gates the outside one opened.
  Linked by the doors themselves - nothing to name or keep in step.
- **The inner lever stays out of the ladder's reach.** The ladder is a
  walk-in (`ladder.gd` fires on `body_entered`), so a lever whose zone touched
  it could drop a player into the boss arena on the way to pulling it.
- **Each player's own.** A lever and its gates are the client's, like the
  rest of the Field: another player does not see your gates open, and leaving
  the Field closes them again.

`_test_the_boss_gates_lever`.

**An arrow over every lever while its doors are shut (0.97.0).** The owner:
"we also need to put arrows above levers in the game so players can see". A
lever is a small thing on a wall. Each makes a gold arrow in `_ready()`
(`src/shared/beckonarrow.gd`, preloaded: the chest's "Grab your loot" arrow
alone, tip at `ARROW_AT`, bobbing a whole pixel at a time, z 3, unshaded like
the aim rings - the Field's darkness turned it olive). `points()` says
whether it shows: the doors the lever drives are shut (`doors_raised()`), or
with no doors it has not been pulled, and never on a spent one-shot.
`_show_state()` sets it - the one place every throw, `follow_pull()` and a
partner's `follow_doors()` end - so the lever on the far side of the same
gates loses its arrow too. Every lever in the Field and the Big Field has one
(they are all lever.tscn). `_test_levers_have_arrows()` (testrunner_9).

### Grey in the gaps, black past the map

Many floor tiles have transparent gaps: the town's cobblestones are a third
transparent pixels. A gap shows whatever is behind the tiles, and the art was
painted over the engine's grey, so the gaps read as mortar. The browser round set
`default_clear_color` to black in project.godot. The editor draws a scene over
that colour too, so every gap in every scene turned black, in the editor and in
the game. It was reported as "my graphics trip out". The field's `Black` layer was
painted by hand to make its outside black before that.

The two jobs are separate now:

- **project.godot keeps the engine's grey** (no `default_clear_color` line), so the
  editor shows a scene the way the game does.
- **`AreaRegistry` makes the screen black at runtime**
  (`RenderingServer.set_default_clear_color`). Outside the map is black, and so
  is a frame with no scene in it yet.
- **Every area gets a `MapBackdrop`** (`src/world/mapbackdrop.gd`) when it opens,
  through `SceneTree.scene_changed`. It is grey (`GAPS`, the engine's colour)
  under every tile any visible `TileMapLayer` draws, and nothing past the edge.
  There is no layer to paint and nothing to keep in step. A new or repainted
  area is covered as soon as it is saved.

Three details that matter:

- **It covers the tile as drawn, not the cell.** The town's water is 32x32 tiles
  on a 16x16 grid, drawn centred on their cell. Covering cells left three
  quarters of each water tile bare, and rounding to whole cells put a grey band
  past the map's edge.
- **Runs, not tiles.** Tiles in a band that touch are merged, so the field is
  108 rectangles instead of about 18,000 draw commands a frame.
- **Once per area per session.** The cover is cached by scene path. The field's
  takes tens of milliseconds to work out.

`_test_black_past_the_map` holds all of it, and checks every real area.

### Moving between areas: arrive clear of the doors, on a floor with walls

From the day-1 sweep, walking the real game from the town gate to the Crowned
and back up the ladder.

- **The boss room could not be reached.** Its arrival marker (`boss_entrance`)
  had never been moved off (0, 0), which is where its ladder up stands, so the
  arena's victory door put the winner on the exit and the ladder sent them
  back to the field. The marker is at the room's own default spot now, the
  west end of the corridor.
- **The boss room had no walls.** Its TileSet uses `underground.png`, the same
  sheet as the arena, and the arena's copy carries the wall shapes; the boss
  room's copy had none, so a player walked off the corridor into the black.
  Its atlas now has the arena's 48 polygons, tile for tile. A TileSet is a
  sub-resource of each scene, so **the same sheet in two scenes is two sets of
  collision** - painting a room from a sheet another room already uses does
  not bring its walls along.
- **The field's welcome played on every arrival**: from the town gate, the
  boss room's ladder, a revive and a staff teleport. It plays once a login now
  (`GameState.opening_story_told`, reset by `clear_current_user()`). Its last
  page carried the credits until 0.11.1; they are in Options > Credits now.
- `_test_every_area_can_be_walked` copies each area's tiles and static bodies
  into the tree and floods it with the warrior's own feet: every arrival must
  land clear of every door, nothing reachable may be off the map, and every
  door must be reachable from where players arrive. It found both boss room
  bugs, and it reads the doors, markers and walls off the scenes, so a new
  room is checked the day it is saved. A hole a single tile high can still hide
  between its steps; one two tiles high cannot.
- Not changed, noted: the field has no way back to town but dying or Switch.
  `leavetown.gd` says that is on purpose ("life is a gamble"). `easteregg` is
  in `AreaRegistry.AREAS` and is an empty scene with no script, so "Go to"
  to it arrives nowhere.

### The first five minutes, played as a new player

A fresh account, a new warrior, the town and the Field, the way a tester from
outside would meet them. What was rough, and what changed:

- **The bar was fourteen small buttons.** It is eight now: Inventory, Gear,
  Stats, Shop, Map, Chat, **Social** (Friends, Players, Guild, Trade, Kingdom)
  and **Menu** (Controls, Options, Switch character, Log out). The dropdowns are
  `%socialmenu` and `%systemmenu` in characterhud.tscn; they open above their
  button with the right edges lined up (`nav_menu_position()`, so Menu's stays
  off the health bars), and shut on a choice, on any bar button, on Escape
  (before any window) and on a click anywhere else. **Every bar button is found
  by its unique name** (`_nav_button("tradebutton")`), never through
  `%navbuttons`: nine of them are not on that row any more. The dots still
  light the button inside a dropdown, and `_paint_group_dots()` puts the same
  dot on Social, with "Waiting for you: Trade" as its hint. Each window's key is
  added to its button's hint from the input map. (Since 0.113.0 Stats is a
  third dropdown, `%statsmenu`, holding Stats, Kills and Kingdom - see "The HUD
  bar: its keys, what is open, the shop, a run ready".)
- **Nothing said what any key did.** H, or Menu > Controls, opens the Controls
  card (`src/ui/controls/controlspanel.gd`), and **every key on it is read from
  the input map**: `help_toggle` is a new action for H. The suite fails if a key
  the game binds has no line on the card, or a line names an action that does
  not exist.
- **Nothing said where to go.** The first time a character stands in town on a
  computer, the card opens as a welcome: the way out of town (south to the
  portal into the square, then north up the road to the Field's portal, walked
  and checked), the keys, and "Got it". It is marked seen in `user://seen.cfg`
  the moment it shows, never in options.cfg (every key in Settings' DEFAULTS
  must have a control). `offer_welcome()` shows it in town only, which also
  keeps a suite run from marking it seen.
- **The login button said "Enter Elysium".** It says Enter Elusion.
- **Two windows were out of line.** The Gear window's title is EQUIPMENT,
  centred, at INVENTORY's size; Character Stats spreads its left column from
  top to bottom (three expanding gaps) instead of floating it in the middle.
- The login screen's server address is shown in debug builds only already
  (`Api.describe_online()`); a player's build says "Connected to the Elusion
  server."

`_test_the_first_five_minutes` holds all of it (35 checks). Sixteen deliberate
breaks, each caught. Left for the owner: the Field puts its strongest enemies
(the dark element, 1,155 to 2,800 health) within 250 px of the entrance and its
weakest farthest away, so a new level 1 character dies in about two seconds.

### The Big Field, and enemies that sleep when nobody is near

Day 2, the owner: the Field is too small, "needs to be 2x the size more
corridors", with enemies in fields of one element "because if you group up
enemies they are easier to kill in groups". `scene/bigfield.tscn` is the
blueprint he approved, built beside the Field. **The Field itself is
untouched**, and its layout stays his to adjust.

- **One road from the arrival to the ladder**, ten fields off it, five each
  side, in band order: Light/Wind, Water/Ice, Earth and the oddities
  (electric, poison, the plain bush mage and sniper), Fire twice, Dark twice.
  12 to 14 enemies a field, 128 in all, with nothing within 400 px of where
  players land - doubled to 256 in 0.63.0, each monster given a twin of its
  own kind in its own field. The five alcoves that held a skeleton each in
  0.60.0 are gone: the crypt over the top fields took their place (0.63.0,
  below).
- **Painted in the Field's own crypt tiles**: the same `underground.png`
  atlas block, walls with the same collision, 196 x 128 cells, and a
  navigation polygon cut from the floor. Generated by a script from the
  blueprint; its walls and props came in 0.61.0 and 0.62.0 (below).
- **The first stop out of town since 0.15.0.** The owner: "keep both big
  field -> small field -> gauntlet -> main boss -> teleport back to town".
  The town's portal (`elusion.tscn` leavetown) lands players at the Big
  Field's `field_entrance`; the Big Field's ladder at the far end goes down to
  the Field's `field_entrance` (it went to the boss arena); the Field's
  ladder goes to the arena as before, the arena's victory door to the
  Crowned, and the Crowned's to town. The boss room's ladder up still leads to
  the Field, for leaving without the win. `_test_the_road_through_the_game`
  reads every door and looks for its landing spot in the scene it leads to.
- **Its doors were never connected.** bigfield.tscn was generated without the
  `[connection]` lines that hand an Area2D's `body_entered` / `body_exited`
  to the door's script, so its ladder did nothing and its arrival portal
  never faded - unnoticed while only `/goto` went there, found walking a
  character onto the ladder. The four lines are in, and the road test checks
  every door in every area is wired both ways.
- **The arrival portal closes by your steps (0.15.1).** The owner: "portal
  took way to long to vanish in big field". It waited for `body_exited`, but
  the player lands clear of its trigger (the marker is 12 px below the
  portal's middle, the feet circle 13 px below that, the trigger 25 px
  across), so it never saw them arrive and closed only when walked over -
  in both fields. `leavetown.gd` now has an arrival portal watch the player:
  first seen within `LANDED_WITHIN` (48) it landed there, and `LEAVE_DISTANCE`
  (20) from that spot it closes, fading in `FADE_SECONDS` (0.6, was 1.0).
  Measured: closed 0.13 s into the walk, gone at 0.73 s.
  `_test_the_arrival_portal_closes_behind_you`.

### The stirring lands (0.46.0)

The owner: "lets build it in my game if you think it will elavate it" - a
world that changes on its own - and of its effects, "just make those switches
in my gm panel under a new tab that can be adjusted". Every 3 hours (the
owner's setting) one of the seven lands, an element from DARK to WATER, stirs.
The server's side is in the API's CLAUDE.md, "The stirring lands".

- **Who does what.** The server picks the land, announces it (broadcast kind
  `world`) and pays the more-loot and more-XP itself at the kill. The game
  applies the rest: a hit of the stirring land lands harder, and resistance
  to it counts for more - in `Player.damage_taken()`, still held to
  `RESIST_CAP`; its monsters have more health and move faster (BaseEnemy).
  Defense XP is still trained on the hit as sent. Players' own damage never
  changes.
- **It has to be felt.** The owner's first try: "i did not notice dps change
  on enemies or anything" - only one land's monsters in seven change, and
  +25% on a hit of 12 is 15. So the stirring land's monsters stand in a
  pulsing glow of its colour (`StirGlow`, src/enemies/stirglow.gd, the
  monster's first child), have +50% health and move +15% faster, a hit they
  made harder is drawn 1.4x bigger (`Player.STIRRED_NUMBER_SCALE`), and
  switching the lands off gets its own banner ("THE LANDS GROW STILL").
- **Health: raised once, never lowered.** A monster born while its land
  stirs is born with it (`BaseEnemy._ready()`, `Lands.raised_max_hp()`); one
  already standing when the stir begins gets the extra added to its maximum
  and to what it has left (`raise_for_stir()`, on `Lands.changed`). Never
  taken back: the combat books count a death at the health the leader's game
  sent, and a monster lowered under that would die before they agreed. A
  follower's copy told of more health than it knew takes the leader's word
  (`net_apply_state()`).
- **Speed** is `stir_speed()`, multiplied into every velocity BaseEnemy and
  BushMage set from `get_move_speed()` or `get_flee_speed()` - the overrides
  stay what each monster is.
- **`Lands`** (src/systems/lands.gd, an autoload) holds what the broadcast
  poll's `"world"` said (`characterhud.gd`, `_read_world()`), every number held
  to its range, and answers `hit_scale()` and `resist_scale()` - 1.0 for every
  other element, and for everything when nothing stirs. **A stir 60 seconds
  past its end is over** (`STALE_SECONDS`), whatever was last heard: a server
  that cannot be reached never makes the game harder. The countdown runs on
  the server's clock (`now` in the payload).
- **On the HUD**: a line under the top of the screen ("The Fire lands stir -
  2h 14m left") in the land's colour, under the status strip when that is up;
  a new stir while playing gets the mythic banner in that colour, saying what
  it does - but not on the first poll, which is history. The world is read
  before the poll's messages so its announcement is coloured too.
- **The GM panel's World tab** (`WorldTab`, src/ui/owner/worldtab.gd; owner
  only, after Server): the master switch, hours per stir, each of the six
  effects' switch and amount (one to a row: two to a row needed amount boxes
  too narrow to show "1.75 x"), Save, what stirs now, the last stirs
  (and who stirred one by hand), and each land's hunting. Saving asks for the
  password again (step-up). **Stirring by hand is the Events tab's** (0.112.1;
  the owner: "in events we can stir the world and in world we have stir
  also", and kept Events - now or later, 1-72 hours, a dry run, a report):
  the World tab's "Stir it now" is gone and a line says so (`TO_EVENTS`);
  POST /api/server/world/stir is still on the server, unused by the game. **What each button did goes in the
  panel's Results box too** (`report`, set to `OwnerPanel._say`; 0.46.1, the
  owner: "i want refresh to say it in the results"): Refresh writes what
  stirs now and every setting (`settings_text()`), Save the settings the
  server now holds, and every refusal; "Saving..." stays on the tab
  (`_say_here()`), and opening the panel reads quietly. **Save waits until
  the server has been read**, and again after a read fails: unread, the
  controls hold their lowest values, and Save would send those. A 404 there
  means the server is from before 0.46.0, and it says so. Built narrow: the GM panel draws 370
  wide, and a wrapping label with no width set measures one word per line,
  which once made the panel 720 tall.
- `_test_stirring_lands` (54 checks); `test_world.py` (67) on the server.

### World events (0.48.0)

The owner: "Treat events (double XP, double loot, forced stir, etc.) as their
own feature area with a clean public contract, not just 'some extra flags in
config.'" The server holds and pays them (the API's `events/` package and its
CLAUDE.md, "The world's events"); the game shows them and lets the owner set
them, with no build.

- **WorldEvents** (src/systems/worldevents.gd, an autoload beside Lands):
  the poll's `"events"` - `{events: on now, next: coming, now}` - read
  through `read_event()`, which drops anything that is not an event and
  holds what is to what the server allows (3x at most, a name of 40, a land
  of 7). `apply()` hands back the events that began since the last poll;
  `lines()` is the HUD's: "Double XP - 2h 14m left", "Next: Double Loot in
  1d 2h", by the server's clock, so an event is off the screen at its end
  before the next poll says so. **The multipliers are words**: XP and loot
  are paid by the server at `/api/combat/kill`, whatever this game believes.
- **The HUD** (`_read_events()`, called from `_apply_broadcast()` right
  after `_read_world()`): an `eventchip` under the stirring land's line (or
  where it would be), in `EVENT_COLOUR`; a banner for an xp or loot event
  that begins - not on the first poll, and not for a stir event, whose
  banner is its land's; broadcast kind `"event"` in chat in the same green.
- **The GM panel's Events tab** (`EventsTab`, src/ui/owner/eventstab.gd,
  added in `_ready()` like the World tab, read on every open): what (more
  XP, more loot, a land stirs), how much, whose monsters, when (Now, or a
  day and an hour and minute on this computer's clock - `start_time()`),
  how many hours, a name; the list of what is on and coming and the last
  that ended; Call off. Reports to Results with `[EVENTS]`. **Picker values
  are item metadata, not ids**: an OptionButton reads an id of -1 as "use
  the index", so the stirring land's -1 came back as 1, the dark lands. The
  day picker is one width all year (`DAY_WIDTH`, every weekday and month
  measured by the suite) and the hour and minute boxes hold two digits, so
  the tab fits the panel's 370. A calendar beside them since 0.51.0 (below).
- **Staff log**: kind `event`, the server's detail as the sentence.
- `_test_world_events`; `test_events.py` on the server.

### Events measured, and guarded (0.49.0)

The owner's two asks on top of world events: "dashboards that show, for each
event: XP/hour and gold/hour before/during/after; player count online vs time;
which events actually move the needle on 'empty world'", and "guardrails on
your event DSL ... or a dry-run page". The server holds all of it (the API's
CLAUDE.md, "Guardrails, the dry run and the event report"); the game asks and
shows.

- **The guardrails are the server's.** No kill is paid past 3x XP, 3x loot or
  6x the two together, events and the stirring land's own counted in, and an
  event that could pass them is refused when set - a 409 whose message the
  Events tab shows as it is. Nothing here works it out.
- **Dry run** (Events tab, beside Schedule; `EventsTab.dry_run()`): what the
  controls hold, plus `players` 20, to POST /api/world/events/preview. The
  tab says "Dry run: allowed - see Results"; Results gets the sentences
  (`dry_run_lines()`, static): allowed or why not, the most at once
  (`worst_text()` - "for every monster" when every land is the same, else the
  worst land's), warnings, and what 20 players might earn as usual and with
  it, from how many player-hours, and the most online at once in two weeks.
  Numbers short (`GameConstants.short_number()`). A schedule's `warnings` go
  to Results too.
- **Report** (beside the tab's status line): opens the **Event report**
  window through the HUD (`open_event_report()`, owner only; on
  `_escape_windows()` and freed with the rest - twenty-five windows now):
  `EventReportWindow`, src/ui/owner/eventreport.gd and
  scene/ui/owner/eventreport.tscn, read on opening and by Refresh.
  `report_lines()` (static) is the words: what moves the needle (each kind's
  average lift, finished events only), then each event - its verdict, and
  online, XP and gold an hour, who played and who signed up before, during
  and after. "-" is not known (before the counting began, or past the
  14-day kill log), never 0; "not yet after" for one still on.
- **The chart** (`OnlineChart`, src/ui/owner/onlinechart.gd, drawn in
  `_draw()`): players and everyone over the last 7 days from the report's
  `online` rows (`fill()`: a five minutes with no row is 0), events as pale
  bands, whole-number ticks (`ticks()`), the days at this computer's
  midnights, a legend, an end dot and number per line (`value_at()` - the
  number the line ends at), and a hover that snaps to the bucket the line is
  drawn at (`bucket_under()`) and says the time, both counts and the events on.
  Drawn the data-viz skill's way: one axis, hairline grid, 2px lines, text in
  text colours; blue #3987e5 and orange #d95926 checked for colour-blind
  separation and contrast on the #12161d surface.
- `_test_event_report`; `test_events.py` E-5 to E-7 on the server.

### The Lands window, and the next stir offered (0.50.0)

From a "Behavior Insights" idea the owner brought: per land, players, kills,
time since its last event, whether it is overfarmed, ignored or healthy; a
suggested next stir with a reason, weighing new players against veterans and
when lands are busy; accept or override on the GM panel. The server holds it
(the API's insights/ package and its CLAUDE.md, "The land insights").

- **The world's own pick changed on the server**: still the least hunted
  land, never the one that just stirred - but never one where a player under
  level 10 has a kill in the last two hours, while another will do. Nothing
  in the game decides it.
- **The World tab** says the next stir and why where the land's kills were
  (`WorldTab.next_text()`, from the world answer's `next`). (It also offered
  that land for the tab's "Stir it now" until 0.112.1, when stirring by hand
  went to the Events tab.) From a server before 0.50.0, the kills line as
  before.
  A **Lands** button beside Refresh opens the Lands window
  (`open_lands`, set by the panel, through the HUD).
- **The Lands window** (`LandReportWindow`, src/ui/owner/landreport.gd and
  scene/ui/owner/landreport.tscn; owner only, on `_escape_windows()` -
  twenty-six windows now): reads GET /api/server/insights on opening and by
  Refresh. NEXT TO STIR (`next_lines()`); EVERY LAND, THIS WEEK as a
  RichTextLabel table (`row_cells()`: today, week, players, new now, stirred,
  event - `ago()` - busiest hour in this computer's clock, status - busy,
  healthy, quiet, ignored); the notes (`note_lines()`, a rough read under 30
  kills); and the hours.
- **The hours** (`HoursChart`, src/ui/owner/hourschart.gd): players online by
  hour of the day, turned from UTC to this computer's hours (`to_local()`,
  `local_hour()` - half-hour zones too), as 24 bars with a hover, the axis
  topped at a whole player (`top_of()`), the busiest three said
  (`busiest()`, `LandReportWindow.hours_text()`), and "still counting" under
  three days. The data-viz way, like the online chart.
- `_test_land_report`; `test_insights.py` on the server.

### One event line for what pays, and an open tab told of a new build (0.50.1)

The owner's screenshot: "Double XP - 2h 59m left" twice on the HUD, two
events set in the same minute - "only 1 should display otherwise breaks the
logic". And after a web deploy: "can we build something to avoid the ctrl
f5".

- **The HUD shows the event that pays** (`WorldEvents.shown()`, which
  `lines()` and `apply()` use). The server pays the bigger of each kind, never
  the product (`kill_scales()`), so an event another of its kind outdoes is
  not shown (`outdoes()`): the other covers every monster it does (every
  monster, or the same land) and pays more; or the same and covers more; or
  the same of both and ends later; or ends together and was set first. Two
  stir events: the one that began last, as `forced_stir()` stirs it. One it
  hid comes up if it outlasts the one that hid it. A new event that only
  matches one already on (`pays_as_much()`) is no news - no banner for an
  event made to run on. The GM panel's Events tab still lists every one, to
  call off.
- **The server says so when one is set** (`warnings()`, on the 201 and in
  the dry run): "It overlaps Double XP: while both are on, a kill gets the
  bigger XP, never both, and the game shows only that one." Said, not
  refused - a second, longer one is how an event is run on.
- **Ctrl+F5 was never needed**: Caddy sends every file of the web build with
  `Cache-Control: no-cache` (checked on the live site, 16 Oct), so a refresh
  or a new visit asks about each file and gets the new build. What a deploy
  did not reach is a tab left open. **web/shell.html now tells it**
  (`watchForNewBuild()`): it notes the Last-Modified of index.pck and
  index.wasm as the engine starts fetching them, asks again (HEAD,
  `cache: 'no-store'`) every five minutes and when the tab comes back into
  view or back from the browser's back-forward cache, and when they differ
  shows `#update` - "A new version of Elusion is out." - with Reload and
  Later (quiet for half an hour). The date, not the ETag: Caddy puts the
  encoding in the ETag. A reload unloads the page, which is the leave-save's
  cue (`WebPage.watch_leaving()`), so it is as safe as closing the tab.
  `window.elusionCheckForUpdate()` asks at once. Nothing in GDScript is
  involved, and a build from before 0.50.1 has no watcher: its tab needs
  the one refresh.
- `_test_world_events` and the loader checks in the export suite;
  `test_events.py` on the server. Tried in Chromium against a real export
  served the way Caddy serves it.

### The Events tab's calendar (0.51.0)

The owner: "i want to set a calendar in schedule that i can use to set
events for specific days". Nothing changed on the server: it already took
an event up to 60 days ahead (`FURTHEST`, `limits.days_ahead`), and the
day picker offered three weeks.

- **The day picker runs as far as the server takes one**
  (`EventsTab.days_ahead()`: the answer's `limits.days_ahead`,
  `DAYS_AHEAD` = 60 until it is read), and each day is counted from today's
  date (`EventCalendar.date_of()`), not in 86400s from now - a clock change
  in the weeks ahead used to be able to move a name onto the wrong day.
- **The calendar button** sits after the minute: a picture, because the word
  would have made the GM panel wider than 370 - that row is the tab's widest.
  Since 0.54.2 the picture is the Clockwork pack's book with the red bookmark
  (`EventCalendar.ICON_PATH`, the Magic stat icon) - it was a calendar drawn
  in code, and the owner wants his art only. Loaded, never preloaded; a clone
  with no pack shows "Cal" (`ICON_WORD`), which still fits. It opens a
  **PopupPanel** under itself (so the panel keeps its size, and Escape or a
  click outside closes it) holding `EventCalendar`
  (src/ui/owner/eventcalendar.gd): one month, Sunday first (`month_cells()`,
  `days_in_month()` - 2000 and 2028 leap, 2100 not), < and > from this
  month to the one with the last day offered; days before today or past
  the last disabled; **today a warm fill, a day with an event a green edge
  and green letters**, its tooltip each event with its hours that day
  (`marks()`: "Double XP 14:00-17:00", 00:00 and 24:00 across midnight,
  "all day"). Pressing a day picks it in the day picker
  (`_on_calendar_picked()`), closes, and says "Day picked: ..."; the hour
  and minute are still the owner's. Reopened, it shows the picked day's
  month with that day pressed in.
- **Style a cell once it is in the grid** (`_edge()`): before that,
  `get_theme_stylebox()` answers with the engine's default button - no
  border - not the GM panel's, and the copy drew a cell with no edge at all.
- In `_test_world_events`, the Events tab part.

### The whole calendar, a year ahead, days in hotbar boxes (0.52.0)

The owner, of the first one: "can we make it a real calendar that updates
with the years etc?" - it went from this month to the one holding the
sixtieth day, and never reached a new year - and "also i want to use
hotbar boxs for the outline on those days".

- **Any month of any year** (`EventCalendar.month_after()`, held to 1970 and
  2199): << and >> a year, < and > a month, **Today** back to this month
  (disabled on it). The month and year come from the date, so December
  2026 is followed by January 2027. Past months are there to read, none of
  their days offered.
- **A year ahead, on the server** (`FURTHEST` = 366 days, so the same date
  next year is always in; `limits.days_ahead` says so and the game follows
  it, `DAYS_AHEAD` = 366 until it is read). `MOST_WAITING` is still 20 on
  or coming at once.
- **The day picker still lists sixty days** (`DAYS_LISTED`); a day pressed
  on the calendar past them joins it as one more item with its year,
  "Nov 11 2027" (`far_name()`, `far_day`, kept through every refill) -
  measured, like the weekday names, to fit the picker's one width.
- **Events marked are the schedule answer's** (`EventsTab.on_calendar()`):
  on, coming, and over in the last 30 days - "(over)" in the tooltip, the
  box dimmed on a past day - never one called off.
- **Hotbar boxes**: a day with an event is drawn in the theme's
  `ButtonSocket` (the hotbar's art/images/hotbarslot.png, nine-sliced at
  7 px, lit on hover, darker pressed, dim disabled; `socket_style()`), its
  content margins brought in for a number and drawn 4 px past the cell at
  the sides and 2 at the top and bottom - the art's clear rim, which the
  hotbar hides by overlapping its slots - so the box is the cell's size.
  The GM panel's theme (staff_ui_theme) has no ButtonSocket, so the styles
  are taken from rpg_ui_theme.tres itself. Event days have green numbers;
  **today's number is gold** whatever is on, on a warm fill when nothing is.

### The alcove skeletons (0.60.0)

**0.63.0 replaced the five profiles and the alcoves** with two kinds in the
crypt - the Skeleton Soldier and the Skeleton Elite (see "The crypt over the
Big Field" below). The sheet, the swing, the reach, no pet and the respawn
here all still hold; the Guard..Lord profiles and their numbers do not.

The owner, 19 Oct: "lets add skeletons" - Ahvassa's sheet - in "the 5 elite
alcoves", fighting by "chase and sword swing". One body
(`scene/enemy/skeleton.tscn`, `src/enemies/skeleton.gd`) and five profiles,
one per alcove: Guard, Warden, Knight, Champion, Lord, bands 1 to 5. Each
variant scene carries its profile, because a respawn rebuilds from the scene
file. `_test_the_crypt_skeletons()` (it was
`_test_the_skeletons_guard_the_alcoves()`) holds all of it.

- **The sheet** (`art/enemy/skeleton.png`, 64 px): groups of four rows -
  idle 8, walk 6, attack 8, one blank - facing right, left, down, up, top to
  bottom. Read off the skull (its eyes are on the side it faces); a sheet's
  order is the artist's, and the firesprite's is down, right, left, up. No death and no
  hitflash rows: it breaks up in a DeathBurst and flashes with hitflash.gd
  like any monster without them.
- **The swing lands on frame 6** (`SWING_FRAME`), the frame the sword is
  drawn widest in every direction, 0.6 s into the swing, against wherever the
  player is then - stepping back during the wind-up works. One blow a swing,
  `projectile_damage` of the profile. Shared monsters: the leader's blow goes
  out as "m", and a mirror's swing is only a picture.
- **Reach is measured to the player's BODY** (`Targets.body_point()`), not
  the origin: the tank's body is 8 to 46 px above its origin, and a skeleton
  south of a tank swung at nothing. It stands at `fighting_distance()` (reach
  less 8) of the body, keeping its formation slot's bearing - an outer-ring
  slot (44 or 64 px) is past a sword, so it is brought in.
- **Only a player's hurtbox counts among its Area2Ds.** The tank's `aura` is
  an Area2D on the players' layer, about 150 px wide, there whether lit or
  not. **The boss's `_land_swing()` still counts it**, so a boss swing hits a
  tank from about 100 px off to its side - not fixed here.
- **The bag is a find, not a jackpot**: always one, its one slot always
  filled (gear about 85% of the time), a potion half the time - and the slot
  rolls its tier exactly as the band's own monsters do (`tier_odds`), never a
  tier up. The first cut (60% its own tier, a 35% tier-up) made the Lord a
  legendary every other kill, every three minutes, where a dark-band player
  finds about one an hour, and gave the fire band legendaries; the API's
  `test_rewards.py` caught it. Now the Lord is a legendary about one kill in
  40, at most about half one more an hour for a player camping it.
- **Not `slots_are_gear`**: the server tells a boss by a gear-only bag
  (killwatch.py `is_boss()`, the API's "seven bosses"), and a skeleton must
  not be one to the books.
- **No pet**: `EnemyData.drops_no_pet` (new) exports `pet_odds` 0. Without it
  the tier table gave them pet odds with nothing to drop, which the suite
  fails on. The exporter refuses `drops_no_pet` with a pet named.
- **Back after three minutes**: `EnemyData.respawn_seconds` (new, 0 = the
  area's), read by the respawner's census (`respawn_time_for()`), never
  sooner than the area's. Ship the API's gamedata.json with it and update the
  server: the books only pay for monsters in the export.

### The Big Field, dressed and walled all round (0.61.0, 0.62.0)

The owner, 20 Oct: "go ahead and place because i cannot get the right sizes
for them to do it" - the walls and props of `art/floordecoration/floorwalls.png`,
in "the alcoves and edges", the walls and big pieces solid - and then "i
need walls around the whole map".

- **The sheet is not a grid.** Its pieces are every size (a wall run 101 x
  28, a pillar 17 x 30, a cage 27 x 49), so a TileSet source cuts them into
  16 px squares that match nothing - which is what the owner hit, and the
  half-made source (`sources/0`) is gone from the Big Field's tileset.
  **`scene/crypt/` already has every piece at its size**, its origin at its
  feet and its collision at its base; the Field and the boss arena use them.
- **To place more: drag a `scene/crypt/*.tscn` into
  `ysortworld/props/crypt/<group>`** (or any y-sorted node). Nothing to size.
- **Walls round the whole map (0.62.0), 502 pieces**, in the `walls_*`
  groups, laid from the ground layer's own edges: a cell with the void above
  is a north edge, the void beside it a west or east edge, a ledge row (atlas
  y 4) a south edge. North: wall runs, their foot on the floor's first open
  row - exactly where the navigation polygon starts, so monsters do not path
  into them - rising over the void behind. South: runs over the ledge,
  replacing its brown face. West and east: the 9 px side strips, inside the
  edge column (outside the navigation). Outside corners take the four corner
  pieces (`wallcornerback*` at the top, `wallcornerfront*` at the bottom);
  inside corners are closed by running the strip on to meet the run. Long
  north runs have a pillar every two, and each top alcove's doorway a pillar
  either side.
- **The furniture** (181 pieces): each alcove two candelabras, two cages, a
  skull pile, bones, skull poles outside its door; every field's corners
  stores, pots, graves, rocks or bones; the road lanterns in front of its
  walls and candelabras by the ladder.
- **It is dark like the Field**: `cryptambience` under `ground`, so the 35
  candles and lanterns light it and the player's own light comes on
  (player.gd turns it on in any scene with a CanvasModulate). Delete that one
  node to have the Big Field lit again.
- **Kept out of the fights**: solid pieces at least 14 px from every
  monster's spawn (18 from a skeleton's), never across an alcove's doorway.
  The furniture's solids sit in corners and against walls, inside the
  navigation, so a monster walks round one by its usual detour.
- `_test_the_big_field_is_dressed()` holds all of it: every edge tile has its
  wall, a walk over the floor from the arrival to every monster round every
  blocker, a light budget of 40 for a browser's frame.
- **0.63.0 laid it again for the crypt**: 1126 props - 866 wall pieces, 15
  doors, 245 pieces of furniture, 35 lights. The alcoves' furniture moved
  into the halls and chambers; the rules above are the same.

### The crypt over the Big Field (0.63.0)

The owner, 20 Oct: "skeleton rooms need to be much bigger lets double the
enemies in big field skeletons need a solid tier ... normal skeletons and
elite skeletons ... make the door bigger", the skeletons "on north" and the
south "for a new enemy i have not added yet". He chose Option B, "make sure
it is mathmatically measured out", saw the pictures before it was committed,
and asked for the elites' rooms bigger and more elites in them (3, then 6 a
chamber), and for a door to "close after player leaves proximity".

- **Measured on the 16 px grid, square over the fields.** Rows below are
  tile rows (row 0 is the old top edge; the crypt goes up to row -28 - there
  are no camera limits, so negative rows are fine):
  - **Five crypt halls**, each exactly over its top field's columns (14-41,
    48-75, 82-109, 116-143, 150-181): 28 x 19 tiles (hall 5 is 32 x 19,
    as field 5 is wider), rows -8 to 10 - top edge, 16 open, a 2-row ledge -
    with one void row between a hall and its field.
  - **Five elite chambers**, one over each hall's middle: 20 x 19 tiles (18
    x 16 open), rows -28 to -10.
  - **Four archways** join the halls across the 6-column gaps: 6 x 7, rows
    -3 to 3. No doors - the door art is front view only.
  - **The south wing**, under the bottom fields, the whole width: 168 x 17
    tiles, rows 117 to 133. **Empty on purpose**: the owner's next enemy
    goes there.
  - A 5-column passage through every wall that has a door, on the field's
    centre line.
- **15 doors** (`scene/crypt/door.tscn`, `src/world/cryptdoor.gd`, the
  owner's `art/floordecoration/cryptdoor.png` at 2x, 78 x 56 px): field to
  hall, hall to chamber, field to wing, in `ysortworld/props/crypt/doors`.
  **Press interact beside one** (its `reach`, 110 x 120 px) and the planks
  lift away and the gap opens; press again and it shuts. **It shuts itself
  half a second (`CLOSE_AFTER`) after the player walks out of its reach** -
  not if they step back in first, and never on a body: while a player or a
  monster stands in the gap (`gap_taken()`, layers 3 and 4) neither the key
  nor the timer shuts it, and it looks again every 0.25 s. Each is a lever to
  presence.gd (`levers` group, `Presence.tell_lever()`, `follow_pull()`), so
  everyone in the area sees the same door; the server already relays and
  remembers levers. All start shut, and monsters never open one.
- **Two skeleton kinds, one tier each**, on the 0.60.0 body:
  - **Skeleton Soldier** (`skeletonsoldier`): tier 3, 700 HP, 30 a blow,
    260 XP; an ordinary monster's bag. 16 in each hall, 80 in all.
  - **Skeleton Elite** (`skeletonelite`): tier 4, 1.25x the size (and its
    reach with it, `melee_range` 45), 3460 HP, 60 a blow, 1284 XP; always a
    bag, its slot always filled, a potion half the time, back after three
    minutes. 6 in each chamber, two rows of three, 30 in all.
  - Both roll loot exactly as the tier's own monsters do, no pet, and
    neither is a boss to the server. **The old five profiles' files are
    deleted** (`data/enemies/` and `scene/enemy/` `skeleton{guard,warden,
    knight,champion,lord}`).
- **Navigation**: the Big Field's polygon was baked again from every open
  floor cell, rooms and passages included. The doors are props, not holes
  in it: a monster follows a player through an open door (as far as its
  250 leash) and pushes against a shut one.
- **How it was made**: generated outside the repo from the ground layer's
  own tiles (the same tile rule the map was painted with), then checked by a
  walk over the floor. **To change it by hand**, paint the floor in the
  editor and move walls from `ysortworld/props/crypt/walls_*` - then ask
  for the navigation polygon to be generated again. **Do not press Bake
  NavigationPolygon** on `ground/navigationregion2d`: the polygon keeps no
  outline of its own to bake from, and it would come out empty.
- **Tests**: `_test_the_big_field` (366 monsters, the field bands),
  `_test_the_big_field_is_dressed` (with the doors shut the crypt cannot be
  walked into and the fields can; open, everything can; 15 doors; each hall
  and chamber furnished), `_test_the_crypt_doors` (the 2x size, the key in
  reach and out of it, the lever, a body stopped shut and through open, the
  shut behind a player who leaves, a step back in, a monster in the gap) and
  `_test_the_crypt_skeletons` (the two profiles and their tiers, where they
  stand, the fight, the Elite's respawn). The API's `test_rewards.py` holds
  the loot: a Soldier rolls as tier 3, an Elite as tier 4, neither a boss,
  an Elite never a legendary.
- **The owner's stress test, 20 Oct** (two videos, the warrior through field
  1, hall 1, chamber 1, hall 2 and chamber 2, 69 to 114 monsters awake):
  with V-Sync on, locked at 60 fps and not one hitch in 1,261 frames; with
  V-Sync off and no frame cap, 320 to 692 fps (its slowest second 3.13 ms a
  frame, a fifth of the 16.67 budget), not one hitch in 10,133 frames,
  physics at most 4.29 ms a tick of its 12.5, process at most 8.71 ms. The
  366 monsters fit with room to spare on his machine.
- **The crowd costs more than its size (measured 21 Oct, headless in the
  container, the stress switch, a stand-in player in hall 3):** 1x, 220
  awake, physics 1.3 to 1.5 ms a tick and 554 collision pairs; 2x, 435
  awake, 5.7 to 9.2 ms and about 2,000 pairs; 4x, 870 awake, 14 to 40 ms.
  Twice the monsters is four to six times the physics - something in a
  crowd is paid per pair, not per monster, and the pairs are the clue.
  First thing to look at when speeding the game up.
- **The owner's 4x run, 21 Oct** (1,464 monsters, about 340 to 430 awake,
  the warrior through field 3, hall 3 and chamber 3, killed by 24 elites):
  42 to 61 fps; in the biggest field fight 28 of about 150 frames hitched
  (25 ms or more); physics 4 to 10 ms a tick, worst 13.3 (over its 12.5);
  process (scripts + drawing) 8 to 20 ms, worst 20.3 - over the 16.67 frame
  on its own, so **at 4x the drawing and scripts run out first, not the
  physics**. Draw calls went from about 130 at rest to 1,118 in that
  fight, with the screen covered in the monsters' dashed range circles:
  every RangeRing (src/shared/rangering.gd) makes its own
  CanvasItemMaterial in `_init()`, so none of them batch - the lead for
  the speed-up. Nodes 30,900 (11,300 at 1x), memory 326 MB (199 at 1x).
  Container, headless, 8x (2,931 monsters, 1,780 awake in a hall):
  physics 17 to 36 ms a tick, process 23 to 32 ms.
- **Still open**: the boss's swing counts a tank's `aura` (see the 0.60.0
  note above), and the south wing waits for its enemy.

## The way to the first fight (0.92.0)

The owner's first five minutes, walked: a new character stood in town with the
welcome read once and gone, no sign of which way the portal was, and nothing
to drink. Asked "what is next", he chose this ("yes absolutely improve as
needed"). Three parts:

- **A pointer, until the first kill** (src/ui/guide.gd, made by the HUD just
  after the pad, under every window). A gold » - a letter of the theme font,
  not a picture - circles the character's middle (`RING`, `BODY_MIDDLE`),
  turned toward the next step, with its name on the far side of it from the
  character (`words_at()`); near a target it stands over it pointing down.
  Shown while `wanted(level, xp)`: level 1 with no XP, which the first kill
  ends - nothing new is stored.
  - **The town is one area with a wall across it.** Both portals stand on one
    north-south road: the square's (`teleportnextarea`) south of the spawn,
    the Big Field's (`leavetown`) south of that, the wall between. So the
    nearer is not the next: `town_step()` takes the side of the line halfway
    between them. Found by name each look (every `LOOK_SECONDS`), as each
    one's `teleporter` sprite, so moving a portal in the editor moves it.
  - **A field**: the nearest living monster, "Your first enemy".
  - Bigger under a thumb, at the touch menu's scale, held to 1.6.
- **Starter potions** - the server's (the API's CLAUDE.md, "A new
  character's starter potions"): 5 Tiny Health Potions on key 1, and 5 Tiny
  Mana Potions on key 2 for the mage and the healer, for a slot's first
  character only. The save that made it is answered with its bag, which
  `ServerStorage.heard_save()` adopts (`CharacterData.adopt_granted_bag()`):
  the game made the character with an empty bag of its own, and the potions
  did not show until the next sign-in.
- **The welcome says so**: the potions on key 1, and the shop's free mythic
  weapon on its Free shelf ("for most classes": the healer has none yet).
  And it names the Big Field, where the square's portal has led since 0.15.0
  ("to the Field" was a release out of date).

`_test_the_way_to_the_first_fight()` (testrunner_8) reads both portals from
elusion.tscn and holds the side rule at the spawn, on the road, where the
portal lands and at the Big Field's portal; the placing and the words; the
font letter; the HUD's wiring; the bag adopted. Flipping the side failed two
checks by name. The welcome checks hold the new lines.

### The welcome card says the town as it is (0.194.4)

The owner: "but the welcome card gives wrong directions" (the diagnostic of
22 Dec). The town was rebuilt in 0.185.0 - portal 1 gone, a new spawn, a first
fight on the way in - and the card went on saying "Walk south down the road.
The portal there takes you to the town square".
- **The way, walked** (zz/townwalk.gd, sandbox only: a 7 px circle on a 16 px
  grid from `playerspawn` over elusion.tscn's own collision): north out of the
  small room, east along the road, north to the slimes; the corridor west, the
  road south, west into the square. The shop is at its west end, the Big
  Field's portal on its north side (its picture is at about (-1, 495); the
  Area2D's root is 391 px above it). `WELCOME_LINES` says it in three numbered
  steps, `TOUCH_WELCOME_LINES` in two lines of its four.
- **"for every class"**: the shop's free mythics cover all four since the
  healer's Gold Staff. The card still said "most".
- **Right-click is every class's skill**: the card named the healer's aura
  alone. The Aura, the Chain, the Dome, and the warrior's Axes with the Double
  Axe in hand (each class's `touch_skill_name()`). README's table too.
- **Held to the scene.** `_test_the_way_to_the_first_fight()` (testrunner_8)
  reads the spawn, the first monster, the shop and the portal out of
  elusion.tscn and holds the card's words to them, on a keyboard and a phone:
  north, east, west, south in that order, one portal, a free weapon for each
  class in `ShopData.free`. The old first line put back failed it. **Move the
  town about and this test says the card is out of date.**
- The site's Guide had two old lines as well (eight hours to level 22, and no
  mythic for the healer); both corrected.

### The town's big tree, black behind its crown (0.194.1)

- **The owner: "this is bugging me add the 2 black tiles there"** - a grey
  box behind the top of the big tree behind the portal, where its crown
  stands past the water into the black.
- **Why.** `largetree.tscn` is a TileMapLayer (2 x 4 cells, scale 1.5 inside
  a 1.5 instance), and `MapBackdrop.cover()` puts the engine grey under every
  cell any visible layer draws. Its top two cells sit past the water's edge,
  so their grey showed.
- **The fix.** The tree's layer carries `metadata/not_floor = true`, and
  `cover()` skips any layer with `MapBackdrop.NOT_FLOOR`. The floor under the
  rest of the tree is the floor's own cells, so the trunk and grass look the
  same; only the box in the black is gone. The tree keeps its tiles and its
  collision. Over the crown past the edge, `black_at()` now says black, so a
  shot flying there ends like any shot past the map.
- Bushes are TileMapLayers too but sit inside the grass: not marked, nothing
  to see. Mark any prop drawn in tiles that reaches past a floor's edge.
- Test: `_test_the_town_tree_has_black_behind_it()` (testrunner_14).

### The difficulty countdown, and the back corners drawn in order (0.194.0)

The owner: "need a countdown global for enemy change in difficulty", and,
with a picture of his warrior hidden behind a Big Field corner but for his
feet, "also all the corner pieces are messed up". Server first.
- **The countdown.** A dial change now waits a MINUTE (the server's
  DIAL_SETTLE_SECONDS, 60; it was 15, and a game hears the server every 10 s
  so some saw only 5). The poll's dials say when it lands ("lands") and,
  while it counts, what stands until then ("from": {more, tougher}); an
  area turned back down to 1x/0% is still told until it lands. Lands keeps
  [more, tougher, since, lands, from more, from tougher] an area: more_for()
  and tougher_for() give "from" until "lands" (before, an area went plain
  while it waited - its swell's extras left and came back); countdowns()
  lists the running ones, soonest first; dial_way(), dial_words(),
  countdown_line(), landed_banner() word them. A server that says no
  "lands": since + 60, plain until then.
- **On every screen** (characterhud.gd _paint_dial_countdown(), on the HUD's
  once-a-second clock): Lands.check_dials() lands a run-out countdown on the
  second (Lands.changed - the swell builds, standing monsters toughen), the
  soonest running one is on the status strip, key "dials", LAST in
  STATUS_PRIORITY ("Big Field gets harder in 0:42 - x4 monsters, 150%
  tougher"; amber harder, green easier, pale both), and one that landed
  since the last second gets the banner ("BIG FIELD GROWS HARDER" / "Now:
  ..."). One the owner put back as it was stops with no banner. The GM
  tab's ARRIVES says "a one-minute countdown".
- **The back corners.** wallcornerbackleft/right are placed 8 px below their
  wall's foot (their column reaches down that far) and were drawn by that
  point, so a player pressed against the back wall at a corner (his sprite
  sorts at his feet, 13 px under his middle) was drawn behind the corner.
  The scenes' roots are y_sort_enabled now, the picture at (0, -8) with
  offset (0, -10): drawn where it was, sorted at the wall's foot.
  Everywhere they stand as scenes (Field, Endless, Descent, Boss rooms,
  the Crowned) this is all; the Big Field flattens its walls into pictures,
  so its 150 back corners were moved in scene/bigfield.tscn (only those
  lines - identical to a fresh build but for the nodes' unique ids).
- **Every area, in the Testing Ground** (the owner: "if you wanna check the
  rest of the game can always add new things into the test area also"; the
  button first, then the boss rooms). Find the limit's picker has "Every
  area (5)" (limitsweep.gd EVERY_AREA): not a sweep - PlaceMeasure.tour()
  (placemeasure.gd, a child of the PerfOverlay autoload, so it lives across
  areas) goes to each of TOUR_AREAS (town, Field, Big Field, Boss Arena, the
  final boss room - no minigame rooms), waits up to TOUR_ARRIVE_MOST to get
  there (an area that does not come is passed by), settles and measures as
  Measure does, keeps "Every area - <place label>", then AGAIN IN THE DARK:
  every Light2D of the area off (_lights_out()), TOUR_DARK_SETTLE, measured
  as "Every area, lights off - ...", the lights put back (_lights_back()).
  Home after: GameState.testing_ground, TOUR_HOME_SPAWN. God mode on the
  whole way, put back. The readout's Measure button says "Area 2 of 5"
  (", dark") and stops it; closing the readout too (cancel()). Seams:
  go_to, area_now, arrived, lights_now.
  WHY THE DARK ROWS - what the sandbox found of the boss rooms: their
  scripts are cheap (each script's own _process and _physics_process timed:
  0.3-0.4 ms a frame all told, the player's own the most); the difference
  is drawing, and with every 2D light off it fell by about half (the final
  boss room 81 -> 39 ms, the Boss Arena 46 -> 26, the Big Field 29 -> 21, the
  town nothing - all software drawing, no graphics card, so only the
  shares mean anything), and in the Boss Arena with a fight on the draw
  calls went 268 -> 39 with its 7 lights off (24 with none fighting). Nothing
  was cut for it yet: the owner's PC and phone, run through Every area, say
  what the lights really cost; then decide (fewer, smaller, or the fight's
  effects unlit).
- **The final boss's wheel: four shapes, and cheaper** (crownedphases.gd
  FOUR SHAPES; the owner: "my bosses beams are to much like darza we need
  to make them wide spiral's that curve inward", "we want the lasers to
  bend"; a spiral first, then "give me some odd shapes" - of a sheet of
  eight, "i like efgh" - and "lets reduce ms if we can also"). Each wheel
  takes the next of WHEEL_SHAPES (by `wheels`): lightning (zigzag bolts,
  BOLT_WIDE either side, a corner every BOLT_STEP), petals (a rose: five
  loops out of the eye and back, PETAL_REACH, breathing to PETAL_LEAST at
  PETAL_BREATH), antlers (forking at ANTLER_FORK into a moving web) and
  star (a pentagram round the eye, STAR_REACH, breathing to STAR_LEAST).
  wheel_lines() makes the beams once for each angle, time, eye and shape and
  keeps them (_lines, with a box each in _boxes): radial beams are built
  out only to where they meet the room (_out_to_edge()), loops and chords
  cut by _cut_into()/_inside() (Liang-Barsky). wheel_touches() looks
  along a beam only when the body is in its box; wheel_near(),
  wheel_distance(at, most) (boxes past `most` skipped). The hunt:
  wheel_target() turns at lerp(WHEEL_SLOW, WHEEL_FAST, how near a beam is
  within WHEEL_NEAR) x WHEEL_PACE[shape] over your distance - a ceiling on
  how fast any beam crosses you (wheel_pace()); a breath adds at most ~26,
  and the test holds turn plus breath under a walk. begin_wheel() opens at
  the angle of WHEEL_OPENINGS that leaves you furthest from every beam
  (_opening_for()). The spiral's wheel_bend()/wheel_curl are gone.
  _draw_strips(): two corners a point (mitred, so a zigzag keeps its
  width), the triangle order kept while the lines keep their lengths
  (_strip_order()), each layer's colour filled at once. Measured in a bench
  of the wheel turning (sandbox): the spiral 1.05 ms drawing + 0.1 hitting
  a frame; now lightning 0.15 + 0.10, petals 0.16 + 0.10, antlers 0.24 +
  0.12, star 0.08 + 0.05. Tests: testrunner_10 `_test_the_crowned_falls_apart()`
  (the hunt read with the lightning; the four in turn, each burning where
  drawn, the breaths, at most 200 points, turn plus breath under a walk;
  `_wheel_angle_for()` lays a beam on or away from a body).
  Every area's tests: `_test_measure_every_area()` (testrunner_14); the
  picker's count in `_test_find_the_limit()` (testrunner_11).
- **The Big Field's floor dressed** (the owner: "i need some floor decor in
  big field", and of a first mock-up "less clutter"; this amount he called
  "good"). tools/maps/bigfield.py THE FLOOR'S DECOR, on its own random
  numbers (floor_rng) so the rest of the plan is byte for byte as it was:
  "floordecor" [piece, x, y, flipped] - 2,007, one for FLOOR_EVERY (35)
  clear floor cells, FLOOR_APART between them - from FLOOR_SETS by the
  cell's room's land (bones in the Crypt and the Arena, rocks, rubble and
  dirt in Earth, rubble and planks in Fire, a light mix elsewhere, the hub
  and corridors too), and "dirt" [x, y, w, h] - 183 patches, 2-6 by 2-4
  cells. None within FLOOR_CLEAR (2) cells of a wall, on or by the rift's
  tiles, at a corridor's mouth, or near the arrival, a waystone, the
  ladder (6 cells), a door, a gate or a standing prop. buildbigfield.gd:
  the pieces flattened (_flat_wall(), no boxes - none has a body or a
  light) into "floordecor", z FLOOR_DECOR_Z (-9) over the ground's -10, NOT
  y-sorted (drawn flat under everyone), in prop chunks that are not
  y-sorted either (_chunk_of(..., false)), so PropChunks culls them; the
  dirt painted into the ground (_dirt(), dirt_cell(): the tileset's 6 x 6
  patch from DIRT_ATLAS (0, 8), its ring of stone included). The world
  map's picture paints them as floor. The scene was rebuilt whole (the
  nodes' unique ids change). The enemy-on-floor check (testrunner_2) counts
  a dirt cell as floor.
- **The Big Field's arrival says nothing** (the owner: "warrior was only
  supposed to say that upon entering town i had not made story for big
  field yet"; he chose to drop the line). data/story/arrive_bigfield/
  warrior.txt keeps only notes. Its "I am so hungry..." came from 0.171.0,
  his "warrior goes through portal and another chat come up saying I am so
  hungry" - the town's portal leads to the Big Field. A warrior who already
  heard it has the Big Field's part 1 counted said: when its story is
  written, he starts at part 2 (Replay story, on the GM panel's Testing tab,
  forgets the owner's).
- Tests: `_test_the_difficulty_countdown()`,
  `_test_the_back_corners_draw_in_order()` (testrunner_14);
  `_test_a_hero_speaks_on_arriving()` (testrunner_13) the Big Field none;
  `_test_the_big_field_floor_dressed()` (testrunner_14).

### The Big Field trimmed, one land an area, on the map (0.193.0)

The owner: "first i need to trim the large field by getting rid of all the
small boxs around the map", then "now we need to apply elements to each of
those land and keep elemental monsters in those areas color mark it on the
map or label them as areas", and "earth dousnt need two areas" - the arena
to "More Crypt skeletons". Server first (its gamedata.json, below).
- **The plan** (tools/maps/bigfield.py, seed 22): PAD_RING False - the 66
  pads round the edge, their ways and the four bond wires in are gone (60
  rooms, 2,959 wall pieces where there were 4,555). land_for() gives every
  room its area's land: the courts' plazas (y < COURTS_SPLIT_Y) light and
  its halls wind, the chasm's north bank (y < CHASM_SPLIT_Y) ice and its
  south bank water, caverns earth, fortress fire, descent dark, the crypt
  and the arena "plain" (skeletons: an Elite and two Warbands in the
  arena). No Sparks or Ooze; earth's Patrol and fire's Elite left their
  recipes. 445 monsters (84 soldiers, 2 elites); every room, door,
  waystone, the arrival and the ladder where they were. The decorations
  are placed afresh (one random run), and 11 monsters moved a little.
- **The scene** rebuilt from it (buildbigfield.gd build(); the scene had no
  hand edits - a fresh build of the old plan was identical). It keeps the
  lands for the map: WorldMap.MAP_LANDS, [{name, element, rects, label}]
  (WorldMap.lands_meta(), from the plan's "lands" - map_lands(), each name
  at its area's top, clear of a waystone's or the ladder's pin by
  LABEL_CLEAR cells).
- **The map screen** (mapscreen.gd _collect_lands(), _draw_lands()) tints
  every room in its land's colour (LAND_TINT; LAND_TINT_PLAIN for the
  skeletons' pale steel) and writes each area's name, under the pins. The
  key says where: Lands.WINGS gained a third entry, the area ("the Courts'
  plazas", "the Chasm's north bank"), which place_text() and key_where()
  use - so a stir's line is "The Ice lands stir in the Chasm's north bank,
  north". KEY_WHERE: the skeletons in "the Crypt and the Arena".
- **gamedata.json** (data/ and the API's copy): the Big Field's spawns and
  every enemy's placed_count, recomputed by exportgamedata.gd's own
  _export_areas() and _annotate_placement() and spliced into the file (the
  sandbox has no art pack, so a whole export there would be wrong) - every
  other area the same.
- Tests: `_test_the_lands_on_the_map()` (testrunner_14); BIG_FIELD_MONSTERS
  445, SOLDIERS 84, ELITES 2, BIG_FIELD_LANDS without electric and poison and
  BIG_FIELD_ALSO (the skeletons' arena) in testrunner_base; the map key
  reads a land's area; the swell's line its new words.

### The difficulty dials: more of each placed monster, and tougher (0.192.0)

The owner: "i dont think they are tests anymore i think i should be able to
increase difficulty freely and make the tests into real enemies so i do not
have to place many enemies i could place 1 and get the same result by upping
to desired difficulty". Server first (API CLAUDE.md "The difficulty dials").
- **GM panel > Difficulty** (dialtab.gd, the ninth tab; the tab grid is five
  to a row, h_separation 3, so the panel stays 368 wide): for each area with
  placed monsters, More (1x to the area's top) and Tougher (0% to 300%),
  Save sends each area changed to POST /api/server/world/dials. The top is
  what a game draws (640 // placed, 16 at most): the Field and the town fight
  go to 16x, the Big Field (536 placed) cannot go up - its More is locked,
  Tougher still works. Bosses are never multiplied.
- **Lands** (lands.gd) reads "dials" and "now" from the poll's world
  whatever stirs: more_for(area), tougher_for(area), tougher_here(),
  dial_waiting(). A dial is acted on DIAL_SETTLE_SECONDS (15) after it
  changed ("since"), so the server's books have heard it first; the poll
  that finds one settled emits `changed` (acting_dials()).
- **More** (swell.gd): the Swell now runs in every area. want_for() is the
  bigger of a stir's swell (Big Field, the stirring land) and the dial (any
  placed monster but a boss - the census marks bosses). Same "#swell<n>"
  mark, so the books judge them as a swell's. With no navigation (town) a
  spot must be on a ground tile, not water (SafeSpot._on_ground_tiles()).
- **Tougher** (baseenemy.gd): born with tougher_here() times its health
  (after a stir's raise; `tough_times`), raised - never lowered - when the
  area is turned up while it stands (raise_for_tougher(), "mh" to the books,
  a boss's _unscaled_max too). Player.damage_taken() multiplies a hit by
  Lands.tougher_here().
- `_test_the_difficulty_dials()` (testrunner_14): the poll's dials and the
  settle wait, 3x in a stand-in Field (none of the boss), back to 1x,
  100% then 200% tougher on a standing sprite, the tab's rows and Save. The
  GM panel tests now expect nine tabs, five to a row.

### The fire in the furnace, smoke from the chimney (0.187.1)

The owner: "i want to put my fire pit inside of the furnace and add smoke
effects at the top of the chimney", with pictures of the smithy's chimney
and its furnace (scene/walls/smithhouse.tscn, Ahvassa's art).
- **The town's one fire pit** is now `interiorfurniture/firepit` in the
  smith's house (an instance of scene/interactables/firepit.tscn, editable
  children): its root at (0, -72), just in front of the furnace sprite in
  the y-sort; its picture at (0, -24), scale 0.85, so it burns in the
  furnace's arch; its own block (`body/collision`) off - the furnace's block
  stands there. Its reach (radius 27) still takes in a player at the
  furnace's front, so lighting and cooking are as before. Hidden from the
  street with the rest of the inside (shop.gd). The square's fire pit is
  gone from elusion.tscn.
- **Smoke**: two CPUParticles2D sharing `Curve_smokegrow` and
  `Gradient_smoke` - `smithexterior/roofsmoke` at (0, -190), the roof's
  chimney, and `interiorfurniture/furnacesmoke` at (0, -150), the furnace's
  own chimney, each shown with its half of the house. Squares drawn in code
  (no texture), 16 at a time, 3.5 s each, preprocessed so smoke is rising on
  arrival, z_index 2 over the roof, drifting a little right.
- **The owner's first moves with Move things** (elusion.tscn, shipped
  here): the smithy to (372, 780), the bank chest to (-26, 918).
- Tests: `_test_the_fire_in_the_furnace()` (testrunner_14). The anvil's
  "by the shop" distance is gone (the owner places the smithy where he
  likes now); the cook test leaves out the skill trainer's 20-second flush,
  which began landing in its window as the suite's timing moved.

### A flag that starts the hero talking (0.186.2)

The owner: "when we deleted the teleporter we got rid of dialog for
characters i want those dialog to pop up soon as the enter town", with a
picture of the road's end where it meets the town square - "this should be
the flag for it to start this spot" - and "so we have dialog at the spawn
and right there". The town's arrival lines (data/story/arrive_elusion/,
parts between ---) were said 1.2 s after the town loaded, in the tutorial
room now, and signing in says only the first part ever.
- **talkflag** (elusion.tscn, an Area2D at 532, 943 with a 40 x 80 box
  across the road's end; mask 4, the player's layer; src/world/talkflag.gd):
  walked onto by the player, it starts the NEXT part of the area's arrival
  scene (`scene` to name another) FLAG_DELAY (0.3 s) after - the spawn still
  says its part as before. Spent once a visit; a talk already going leaves
  it unspent for the next time. **Move or size it in the editor.**
- Written now: the mage's, tank's and healer's second parts. The warrior has
  one part only, so says nothing at the flag until a --- part is added to
  data/story/arrive_elusion/warrior.txt.
- `_test_the_talk_flag()` (testrunner_14). A lesson from it: speechbubble.gd
  has no class_name - a test naming `Bubble` failed to compile, and a suite
  whose runner cannot compile never quits (it looked like a hang).

### Signs the owner writes in the game, and a first fight of three (0.186.0)

The owner: "if i could edit the signs freely as gm that would be even cooler
because then i could copy sign place and edit in game". The town's signs now
live on the server (the API's `world_signs`; its CLAUDE.md, "Signs the owner
writes in the game"), and the owner and co-owners change them in the game:
- **The board** (src/world/signboard.gd): AreaRegistry puts one in every
  area (`SignBoard.add_to()`, under `ysortworld`, y-sorted). It asks
  `GET /api/world/signs?area=` once on arrival and draws each sign with
  sign.tscn, matched by id (meta `sign_id`, name `sign_<id>`): a sign that
  moved or changed words is the same node, one taken away is freed. The
  broadcast poll carries a number, part `"signs"`; characterhud.gd
  `_read_signs()` hands it to `heard_version()`, which asks again only when
  it moved - so a change reaches everyone in about 10 s.
- **The pen** (src/ui/owner/signeditor.gd, a CanvasLayer at 60, top right
  so it never covers the sign's own words above the owner's head): the
  owner walks to a board's sign and presses E (sign.gd `_process`, only
  while somebody stands there, not while typing in a box). **Save** (new
  words), **Move here** (to the owner's feet), **Copy** (a new sign with
  these words at the owner's feet), **Delete** (asks "Sure?" for 4 s),
  **Close** / Escape. A new sign: GM panel > World > **New sign**
  (worldtab.gd, beside Refresh and Lands: a row of its own made the
  panel too tall), which opens the pen empty with Save and Close only. The
  pen refuses before sending what the server would (empty, over 200
  letters, over 5 lines) and letters the font cannot draw; a refusal from
  the server is shown in its own words. Every change is in the staff log.
- **The starting signs** are the server's, put in once: the shrine (1590,
  770), "Something stirs ahead" (2250, 515), the loot bag (2060, 60), the
  square (470, 880) and the tax board (330, 640) - "By order of the Crown:
  today's tax is 7%." The tax board is an ordinary sign: change the number
  with the pen. The scene's own sign (1677, 514, the goal) stays in the
  scene; it is not the server's, so the pen does not open on it.
- **A sign's box grows up**: sign.gd sets `grow_vertical` to BEGIN and
  never calls `reset_size()` (that pins the top and the box grew down over
  the post). The scene's box is the smallest one.
- **The first fight is three earth slimes** (`earthslime2` 2205, 125 and
  `earthslime3` 2335, 125 beside his), back after 15 s, not 30
  (`enemyrespawner.respawn_seconds`). gamedata.json by hand again (the
  exporter hangs headless): three spawns, `respawn_seconds` 15.0,
  earthslime `placed_count` 173; copied to the API.
- testrunner_14.gd `_test_the_world_signs()`: the board (asked once, drawn
  by id, the box grows up, the same version asks nothing, a new one
  matches by id), the pen through its seam (each button's request, each
  refusal, Delete twice, a server's refusal, Escape), the World tab's
  button, and the wiring. Sabotaged (the version check, Delete's arming,
  `reset_size()`) and watched go red.

### The town rebuilt: a first fight on the way in, and signs that say what you type (0.185.0)

The owner rebuilt the town in the editor: the island a character woke on,
its water and its portal to the square gone; new floor east of the square -
a corridor, a big room, a path down to a small room. "this is the tutorial
area killing the first monster players came from the local town shrine",
"need to remove portal 1", and "i wanted to add a message players could
read on the map". Set up round what he made:
- **Players appear in the small room** (`playerspawn` 1691, 800 - it was
  0, 0, now in the black). Portal 1 (`teleportnextarea`, its collision,
  landing spot and signals) is gone; the Big Field's (`leavetown`) is the
  town's only portal.
- **The first fight**: his earth slime moved from the scene's root into
  `ysortworld/enemies` (it did not sort with the player), `leash_range`
  250 as the Big Field's earth slimes, and an `enemyrespawner` (30 s, 6 s
  jitter) brings it back. **A monster in town is shared** like any other:
  killed, the next new player waits for it, and the arrow points at the Big
  Field's portal meanwhile.
- **The server knows it**: gamedata.json's "elusion" written by hand as the
  exporter would (no pad, so no arrivals; the slime's spawn; the respawner)
  and earthslime's `placed_count` 170 -> 171 - the kill ceiling counts every
  placed one. Copied to the API (server first), whose test_presence.py no
  longer expects the town's pad. **Re-run the exporter in the editor
  after placing more monsters in town.**
- **The floor and water re-chunked** on the file's own bytes (the same as
  chunkfloor.gd): the same cells, in chunk order.
- **The guide** (guide.gd): in town it points at the nearest monster ("Your
  first enemy"), and at the Big Field's portal while none stands; the two
  halves (`town_step()`) are gone.
- **His pillars** (scene/crypt/pillar.tscn in `ysortworld/props`) kept as
  he placed them.
- **A sign says what you type** (sign.gd `message`, the Inspector's Message
  box; empty keeps its label's words): copy a sign (Ctrl+D), move it, type.
  `_test_every_ui_character_is_in_the_font()` checks the words.
- Tests changed with the town: the guide's (testrunner_8), the map's pins
  (no "teleport" in town), the pads' arrivals (testrunner_12), a corner of
  the town's floor (testrunner_13: the top row's first cell - the floor is
  no rectangle now), and the walk (testrunner_base: the "player" container
  is a start only where the area has no playerspawn - the town always uses
  its spawn).

