# Guide: bosses

Covers boss fights and arenas, the Crowned, scaling.
Search this file for a heading; do not read it whole.

<!-- The sections below are moved word for word from CLAUDE.md (0.194.5). -->

### The elements mix: one phase three, the mixes, a tide you feel, the mirrors' shield (0.144.0)

After playing 0.143.0 the owner: "there is a lot going on with 3 bosses
makes me worried i took a bad approach"; then "when player walks into lava
they catch fire when water floods the land feels like nothing happens
mirrors feel like they have no objective other then reflecting particles",
"spike wall need to be more like a box that traps players in", "the main
thing we need is elements to mix also", and "lets build them all". The rule
that came out of it: **a hazard works when you feel it the moment it touches
you, and where two arenas' hazards meet they turn into one new thing instead
of both happening** - fewer things on the floor, each easier to read. Parts B
and C of the Docs plan's "When bosses fight together", built together.

- **One boss in phase three** (lightarena.gd `arena_phase()`, every arena's
  phase goes through it): with partners loose, the first arena of the room
  whose boss reaches phase three holds it (`_ultimate`, by room); the others
  play phase two until it falls or ends. Alone, as ever. Each game decides
  from its own bosses' health (the server's), so two crossing within one
  tick could disagree for that tick.
- **The mixes** (`react()` floats the word up there in the element's colour,
  once within `REACT_SPACE` 90 px in `REACT_GAP` 2 s - one mix in one place;
  readout `+`, "elements mix"). Arenas find each other with
  `LightArena.partner(arena, group)` (same room, not ending), by group name,
  so none preloads another:
  - **Thaw** (icearena.gd `_age()`): frost on the Fire boss's lava or by a
    burning pool (`in_pool()`) melts - the patch's fourth field; drawn as
    rippling water (`PUDDLE`); in it you are soaked every `CHILL_GAP`, no
    skid, no chill (`in_puddle()`; `on_frost()` passes it over).
  - **Steam** (icearena.gd `_land()`): hail on the lava or a pool is a cloud
    (`add_steam()`, `STEAM_RADIUS` 64, `STEAM_LIFE` 3 s, drawn over everyone
    on the air layer) and hurts nobody; more hail there swells the same
    cloud.
  - **Pocket** (firearena.gd `in_lava()` asks eartharena.gd `holds_back()`;
    `lava_covers()` is the lava regardless): a risen box keeps the lava out,
    drawn as `CRUST` over the lava it covers (`pockets()`), and says so as it
    rises in the lava.
  - **Shatter** (eartharena.gd `_land()`): a rock within `ROCK_RADIUS` of a
    standing ice wall (icearena.gd `wall_near()`) breaks it, on every screen
    from the same rock and wall (no lever message).
  - **Upwind** (waterarena.gd `_lead()`): with the Wind boss here the leader
    sends the tide from the side the wind comes from (`upwind_side()` of
    `angle_to`), `UPWIND_DEPTH` (1.3) as far (held to `TIDE_DEEPEST` 0.6),
    `"d"` with the tide; and in the water the wind carries you `WET_DRIFT`
    (1.5) as hard (windarena.gd `_carry()`), the water's own current standing
    aside.
  - **Rain** (waterarena.gd `_lead_rain()`): the leader sees the tornado
    (windarena.gd `twister`) over the standing water and sends `h: "rain"`:
    `RAIN_SECONDS` (3) of rain - a MultiMesh of `RAIN_DROPS` streaks placed
    by `RAIN_SHADER`, half on a phone - everyone in the room soaked, and the
    water goes out at once.
  - **Spray** (windarena.gd `_blow()`, `gust_wet()`): a gust whose lane
    crosses the water (sampled every `SPRAY_LOOK` px) throws drops down it
    (the gust's fifth field) and soaks as well as hits.
- **The box** (eartharena.gd, see the Earth section): the fault line became
  a square round a player; trapped in a risen one, phase two's rock comes
  down on you (`boxed()`).
- **A tide you feel** (waterarena.gd, A TIDE YOU FEEL): its soak and slow
  were real and silent. Now **the crest** - coming in, a band of foam
  `CREST_DEPTH` (22) deep at its front; caught by it, `CREST_SHARE` (4%),
  soaked and thrown inland (`inland()`), once a tide - **the current**
  (`CURRENT` 34 px/s along the water, its way from the tide's seed, a drift),
  "Soaked" over your head as you step in (the soak used to be quiet),
  splashes round every feet in the water (`_splashers`, looked up every
  `SPLASH_LOOK`), and wading at `WADE_SCALE` 0.55 (it was 0.7).
- **The mirrors shield the boss** (lightarena.gd, THE MIRRORS SHIELD THE
  BOSS; he chose it over turning them to aim the light): each standing mirror
  beams to the Light Keeper (`_draw_beams()`, `BEAM_Z` 16, a bead running to
  the boss) and takes `MIRROR_SHIELD` (20%) off every hit it takes -
  `shield()`, all four 80%. bossenemy.gd `take_damage()` cuts this game's own
  hits where they are made (`_net_applying_remote` passes another game's,
  already cut there), so the leader and the server hear the cut hit.
- **Pictures**: mixes_built.png (zz/mix/shots.gd, MODE wave3 / wave2 /
  mirrors).

`_test_the_elements_mix()`, `_test_the_tide_and_the_wind()`,
`_test_the_mirrors_shield()` (testrunner_11), and the Earth test rewritten
for the box. Not yet played, in a party or alone.

### When bosses fight together: one gate at a time, turns, the floor, one hit (0.143.0)

The owner, once all six arenas were built: "we need to make sure that 3
bosses do not break the game also"; asked whether to release them one gate
at a time, then "i need your best advice unknown area for me", and of the
advice, "sounds good". Part A of the Docs plan's "When bosses fight
together" - the reactions between arenas are parts B (wave two) and C (wave
three). Folded into 0.143.0, whose SHIP file was still waiting.

What two or three loose bosses broke, found in the code before building: the
tornado's and the whirlpool's pulls replaced each other every frame, so one
did nothing; Fire's lava ("Deeper") leaves a quarter of the floor and nothing
kept Earth's pits or Ice's frost and walls out of it; the bosses' attacks
took turns (`_pace()`, WAVES TAKE TURNS) but their arenas did not; and
nobody had measured three at once.

- **One gate at a time** (bossgauntlet.gd, ONE GATE AT A TIME): a wave's
  gates open in `RELEASE_ORDER` - Water then Wind; Ice, Earth, then Fire (the
  arena easiest to read first, the one that takes the most floor last, so
  Fire's lava comes when the others are falling). The first at once; each
  next when the boss let out last reaches its phase two (`NEXT_AT_PHASE`),
  after `RELEASE_SECONDS` (30) of it IN A FIGHT (nobody near, the clock
  stops), or as soon as it falls (`WARN_ON_FALL`, 1.5 s). The gate warns
  `WARN_SECONDS` (3) first - bossgate.gd `warn()`: a quickening glow toward
  white, a crack (`WARN_CRACK` of its dissolve, which open() then shatters
  from) and a shake - and a banner (layer 40, as the Crowned's) says "Wave 2:
  Water" or "Wind joins the fight". `ordered()`, `released()`, `waiting()`,
  `banner_text()`.
- **Walking out** (bossenemy.gd `WALK_OUT_SECONDS`, 2): a boss whose gate
  has just opened makes no attack on either clock (`walking_out()`, checked
  in `_trigger_attack()` and `_on_spike_timer()`); its arena starts in phase
  one. Never the Endless's bosses, which were never caged. `in_fight()` is
  untouched - it drives the party scaling.
- **A party**: the leader decides; a follower's bosses are mirrors, so its
  gauntlet never lets the next one out (`_decides()`). The leader's world
  message carries `"rel": [wave, let out]` when it changes and in every full
  (monstersync.gd `_rel()`, `rel_for()`); a follower warns and opens what it
  is told (`net_release_to()`), and one walking in opens them at once
  (`net_jump_to(n, rel)`; `rel` -1, a leader from before, opens the whole
  wave as it used to). presence.py passes "w" as sent and the books read
  only their own keys: no server change.
- **The arenas take turns** (lightarena.gd `paced()`): every leader's hazard
  clock - Light's flares, Wind's gusts, the rest between Water's tides, Ice's
  frost, walls and hail, Earth's faults, rocks and pits, Fire's sweeps and
  embers - is its gap times the boss's `wave_pace()` (`_pace()`: x1.35 with
  one partner fighting, x1.7 with two). How often standing in a hazard hurts
  is not paced.
- **The floor book** (lightarena.gd, WHEN BOSSES FIGHT TOGETHER): every arena
  is in `FLOOR_GROUP` with `takes_floor(at)` - Fire's lava and pools, Ice's
  frost (forming too) and standing walls, Earth's pits (cracking too), the
  tide and its shine; none for Light or Wind. With `partners()` (other bosses
  loose in the room), the leader's frost, ice walls and pits ask `may_take()`
  first: never on another arena's floor, and never leaving under
  `SAFE_FLOOR` (40%) of the room free (`floor_left()`, a `FLOOR_CELLS` 16 x
  16 grid). `TRIES` (4) spots, then that one waits. Alone, nothing is asked.
- **Lava with partners** (firearena.gd `LAVA_KEEP_SHARED`, 0.7 x 0.72): while
  another boss is loose, the lava leaves half the room, easing to it and
  back to `LAVA_KEEP` (the dirt square) over `LAVA_RISE` (`keep`).
- **One hit** (lightarena.gd `may_hit()`): an arena's hit within `HIT_GAP`
  (0.25 s) of ANOTHER arena's (still standing) is passed over, effect and
  all; one arena's own hits keep their own clocks, so a fight alone is
  unchanged. Every arena damage site asks.
- **Two pulls** (statuseffects.gd TWO PULLS AT ONCE): `pull()` takes a
  `source`; the tornado and the whirlpool name theirs, and a second source
  keeps a second slot (`pull_to_b`, ...) beside the first. Together they are
  held under `PULL_SPEED_MAX`. A pull naming none (an attack's) is the first
  slot's as ever, so one source renewed many times a frame is one pull.
- **Measured** (zz/wave3/bench.gd: the Boss Arena, Ice, Earth and Fire loose
  and held in phase three, four players; the container's software
  renderer at 1280 x 720, 8 s a run, two or three runs each): the three
  arenas add 13 to 17 draw calls (159-164 -> 176-177) and about 1 ms to the
  physics tick (1.9-2.4 -> 2.8-4.3 ms of its 12.5); the frame went 23-25 ->
  31-35 ms here, about half of it the drawing (the Arena lag test, which
  hides them: 29 ms). The bar is still the owner's: 60 fps in the browser
  with the readout saying GREAT.

- **The refinement** (the owner, after those numbers: "our goal is to still
  have room for more phsics so we need a lot of refinement"). Profiled per
  arena on the same bench (zz/wave3/bench.gd, PROFILE=1: each arena's frame
  and each draw callback timed, triangles counted). The physics tick was
  never the arenas' - the three bosses' own scripts are about 0.2 ms of it
  and the rest is the room - so the cut is in their frames: about 0.74 ms of
  scripts a frame (0.23 thinking, 0.51 drawing, ~800 triangles) down to about
  0.42 (0.21 and 0.21, ~420 triangles), container numbers:
  - **One call a layer** (src/enemies/quadbatch.gd, no class_name): every
    arena's quads go into a batch filled in place and handed to the engine
    in one `canvas_item_add_triangle_array()`; ovals and rims are fans from
    a corner table made once (`corners()`), small ones (`SMALL`, 14 px) with
    half the corners. Each layer's draw is `_quads.paint.bind(layer, draw)`.
  - **Floors every other frame** (`QuadBatch.turn(self, FLOOR_EVERY)`, each
    arena on its own frame): frost, cracks, pits, pools and the lava change
    slowly; the air (embers, streaks) every frame. Wind and Water have one
    layer each and still draw every frame.
  - **The snow on the card** (icearena.gd SNOW_SHADER): one MultiMesh of
    `SNOW` flakes, each placed by its shader from its number and TIME; a
    phone shows half (`visible_instance_count`). Nothing for the processor.
  - **Who is in the fight four times a second** (Ice and Earth
    `_fighters()`, `LOOK_SECONDS`): their leaders asked the boss every frame.
  - Fire's lava glints 40 -> `GLINTS` 24; the fog's amount set only when it
    changes.
  - **The fog under the HUD** (icearena.gd, FOG_Z 30): the blizzard's fog
    was a CanvasLayer at 39 and washed out the health bars and hotbar. It is
    a rect in the world now, `FOG_REACH` past the room, over everything there
    and under every CanvasLayer; the shader still reads the screen.
  The frame in the container's software renderer is mostly filling pixels
  and did not move; the card is the owner's to judge in the browser.

Not yet played in a party, nor with a game from before 0.143.0 in one (it
would open the whole wave at once).

`_test_bosses_share_the_arena()` (testrunner_11).

### The Fire boss's arena: lava vents, embers, the rising lava (0.143.0)

The owner: "next boss" - the last of the six, folded into 0.143.0 with the
Earth boss's (its SHIP file was still waiting); built, pictured from the real
code (fire_built.png); of the lava, "Deeper". `src/enemies/firearena.gd` (no
class_name), kit `"arena": &"fire"`. Every elemental boss has its arena now;
the Crowned keeps its own room.

- **Lava vents** (phase one on): `VENTS` (8) cracks on a ring `RING` of the
  way to the room's edges. Every `SWEEP_GAP` (7 / 6 / 5 s) the leader starts
  a sweep (`h: "sweep"`: start, way, count) - `SWEEP_LENGTH` vents round one
  way, `VENT_STEP` apart, so it never doubles back. Each glows `VENT_WARN`
  (0.8 s), erupts in a column of fire (within `VENT_RADIUS`, `VENT_SHARE` 7%
  and burning) and leaves a pool for `POOL_LIFE` that burns you every
  `POOL_GAP` while you stand in it (`POOL_SHARE`, as ground).
- **Embers** (phase two on): over each player every `EMBER_GAP`
  (`h: "ember"`), `EMBER_HIGH` above, falling `EMBER_FALL` px/s and swaying
  (where it is at any age is worked out from where it started - `ember_at()`
  - so every screen agrees). One that touches you: `EMBER_SHARE` and
  burning.
- **The lava rises** (phase three): from the room's edges over `LAVA_RISE`,
  leaving `LAVA_KEEP` of it dry in the middle (0.45 across, 0.5 down - the
  Boss Arena's dirt square: "Deeper"); in it `LAVA_SHARE` every `LAVA_GAP`,
  burning. It ebbs if the boss is healed back past the phase.
- **Drawn**: vents, pools and lava on the floor (sorted first), columns and
  embers at z 17, quads only.
- **Readout**: N (vents erupt), ~ (lava burns) - the alphabet ran out: every
  letter is some mark's now. The Arena lag test hides it.

Not yet played in a party.

`_test_the_fire_arena()` (testrunner_11).

### The Earth boss's arena: fault lines, falling rock, the quake (0.143.0)

The owner: "ok next boss" - the fifth of the Docs plan; built, pictured from
the real code before it went to his PC (earth_built.png); of the fault
walls, "Walking only". `src/enemies/eartharena.gd` (no class_name), kit
`"arena": &"earth"`.

- **Fault lines** (phase one on) - **a box since 0.144.0** (the owner:
  "spike wall need to be more like a box that traps players in"; see "The
  elements mix"): every `FAULT_GAP` (8 / 7 / 6 s) the leader cracks a square
  of dust round a player (`h: "box"`), `BOX_HALF` (52) each way, kept inside
  the room; after `FAULT_WARN` (1.6 s) stalagmites rise on its four sides
  for `FAULT_LIFE` (3.5 s), each side in `PIECE`-long Ridge pieces - solid to
  walking, never to an orb. Inside, you are trapped with the boss's orbs; on
  a side as it rises, `FAULT_SHARE` and thrown to the side most of you was
  on. (Until 0.144.0 it was one line across the room between the boss and a
  player.)
- **Falling rock** (phase two on): a shadow of grit near each player every
  `ROCK_GAP` (`h: "rock"`); after `ROCK_WARN` it lands - within
  `ROCK_RADIUS`, `ROCK_SHARE` (6%) as earth, and rooted.
- **The quake** (phase three): every `PIT_GAP` a piece of floor near a player
  cracks (`PIT_WARN`, cracks running out) and drops away for `PIT_LIFE`
  (`h: "pit"`): in it you fall - `PIT_SHARE` (8%), at most every
  `PIT_GAP_HIT` - and are thrown out over its edge.
- **Drawn**: cracks, shadows and pits on the floor (sorted first), the
  stalagmites as quads among everyone. One draw call over none in phase one.
- **Readout**: J (faults crack), Y (rocks fall), Z (floor drops). The Arena
  lag test hides the cracks and pits.
- **Found on the way** (the test's, not the game's): a hazard made in a frame
  is aged by that whole frame, so a test stepping seconds at once must make
  it with a short step first; and a shove from exactly where you stand has
  no direction, so it does nothing.

Not yet played in a party.

`_test_the_earth_arena()` (testrunner_11).

### The Ice boss's arena: frost, walls of ice, hail, the blizzard (0.142.0)

The owner: "next boss" - the fourth of the Docs plan; built, then pictured
from the real code before it went to his PC (ice_built.png); of the
blizzard's fog, "As pictured". `src/enemies/icearena.gd` (no class_name),
kit `"arena": &"ice"`.

- **Frost** (phase one on): the leader lays a patch near a player every
  `FROST_GAP` (5 / 4 / 2.5 s by phase; `h: "frost"`), radius `FROST_RADIUS`,
  forming over `FROST_FORM`, lying `FROST_LIFE` (12 s), `FROST_MOST` (6) at
  once. On it you SKID: your walk comes round slowly (`_glide` eases to your
  own velocity at `GRIP` a second) and the difference carries you - a drift
  (`StatusEffects.drift()` now takes its cap; `SKID_MOST` 160 here) - and
  you are chilled every `CHILL_GAP`, as ground (never to freezing).
- **Walls of ice** (phase one on): every `WALL_GAP` (6 / 5 / 4 s) the leader
  raises one `WALL_BEHIND` (45 px) behind a player, across the line from the
  boss, so backing away meets ice (`h: "wall"`, with its number). A line of
  frost warns `WALL_WARN`, it rises `WALL_RISE`, stands `WALL_LIFE` (6 s).
  Solid to walking (layer 2) and to orbs: `BulletZone.paint_solid()` (new)
  paints cells `BulletField.SOLID_FIRST` (16) under a key and opens exactly
  those again; the step and `is_wall()` read them as walls, and the scans
  skip them as they do mirrors. Risen on this game's player, it shoves you
  out to your side. `WALL_HITS` (3) blows of yours break it - a door - told
  to the other games as a lever pull; walls are named `wall<n mod
  WALL_NAMES>` (10), because the server's lever book holds 32 names an area.
- **Hail** (phase two on): a shadow near each player every `HAIL_GAP`
  (`h: "hail"`); after `HAIL_WARN` it lands: within `HAIL_RADIUS`,
  `HAIL_SHARE` (5%) as ice and chilled.
- **The blizzard** (phase three): over `BLIZZARD_IN`, snow across the room
  (z 17, half on a phone; a MultiMesh placed on the card since the 0.143.0
  refinement) and a white fog closing in from the screen's edges - clear to
  `FOG_CLEAR` of the screen's height from its middle, `FOG_THICK` (0.72) at
  `FOG_EDGE`; a CanvasLayer at 39 until the 0.143.0 refinement put it in the
  world under the HUD (`FOG_Z`, "When bosses fight together"). The frost
  comes faster.
- **Drawn**: the frost, warnings and shadows on the floor (sorted first, as
  the tide), the walls among everyone, quads only. Phase one is one draw
  call over none in the Boss Arena.
- **Readout**: S (frost forms), I (ice walls rise), U (hail lands). The Arena
  lag test hides the frost, snow and fog (the walls stand, the frost skids).
- **Gone with its boss**: the walls shatter (the bullets' grid as it was),
  the frost goes, the fog lifts.

Not yet played in a party.

`_test_the_ice_arena()` (testrunner_11).

### The Water boss's arena: the tide, bubbles, the whirlpool (0.141.0)

The owner: "next boss" - the third of the Docs plan, pictured first
(water_arena_plan.png); of the water's look, "Drawn band" (not the town's
water tiles). `src/enemies/waterarena.gd` (no class_name), kit `"arena":
&"water"`, made like the others.

- **The tide**: the leader sends one from a side (left, right, top, bottom;
  never the same twice running) with a seed (`"la"` `h: "tide"`, `s`,
  `n`); every game plays it on its own clock (`start_tide()`): the side
  SHINES wet `TIDE_WARN` (1.5 s), the water comes in over `TIDE_IN` to
  `TIDE_DEPTH` of the room (a third; half in phase three), stands
  `TIDE_HOLD` (4.5 s), goes out over `TIDE_OUT`; the next `TIDE_REST`
  after. In it: soaked (renewed every `SOAK_GAP`, as ground - a renewal
  never says "Soaked" again) and wading - `StatusEffects.wade()` (new):
  your walk times `WADE_SCALE` (0.7) in `speed_scale()`, renewed every frame,
  refused while immune, cleared with the rest.
- **Phase two, bubbles**: one every `BUBBLE_GAP` while the water stands, at
  points rolled from the tide's seed - the same bubbles on every screen.
  Touched, one pops: `BUBBLE_SHARE` (5%) as water, and soaked.
- **Phase three, the whirlpool**: in the middle of the water while there is
  any: in the water it pulls you (a pull - walking beats it); its core
  drags you under (`WHIRL_SHARE` 6%, at most every `WHIRL_GAP`).
- **On the floor**: its layer sits at spikefx.gd's `SORT_Y` less one in the
  effects container, so it sorts before everything there - over the floor's
  tiles, under the spikes' rings and everyone standing in it. Quads only;
  in the Boss Arena it costs no draw call at all (21 either way).
- **The room an arena fills** (`lightarena.gd room_of()` / `in_room()`, for
  all three now): the Endless's arena floor (its run's `arena_rect`), never
  its corridor - the fallen wait by the chest there, and no wind, tide or
  flare reaches them. Elsewhere the bullets' floor, 16 px in. The Light
  Keeper's mirrors and the Wind boss's windbreaks stand round its middle.
- **Readout**: Q (tide comes), O (bubbles pop). The Arena lag test hides the
  water (it still soaks and slows).
- **Not done from the plan**: the tide volley's gap kept to the dry side.
  Its door already walks; tying it to the flood is a later tuning.

Not yet played in a party.

`_test_the_water_arena()` (testrunner_11).

### The Wind boss's arena: crosswind, windbreaks, gusts, the tornado (0.140.0)

The owner: "great lets build the next" - the second boss of the Docs plan,
pictured first (wind_arena_plan.png); of the windbreaks, "Wind only": they
stop the wind and walking, never an orb. `src/enemies/windarena.gd` (no
class_name), made the way the Light Keeper's is.

- **Arenas by kind** (bossenemy.gd): a kit's `"arena"` is now a name,
  `&"light"` or `&"wind"`, and `ARENAS` maps it to its script; each has a
  static `make()`. `lightarena.gd wanted()` (and its `everywhere`) decides
  for both.
- **Phase one, the crosswind**: the leader turns it every `WIND_TURN`
  (10 s) to one of eight ways, never the same, sent as `"la"` `h: "wind"`;
  every game eases round over `WIND_SWING`. It carries this game's player
  out in it (`StatusEffects.drift()`, new: a push renewed every frame,
  under `PULL_SPEED_MAX` so walking beats it, added in `push_velocity()`,
  cleared with the rest, refused while immune) at `WIND_DRIFT` by phase
  (26/32/38), and bends every orb in flight (`BulletField.wind`,
  `ORB_BEND` 40 px/s each second; a braking mine is left alone).
- **Two windbreaks**: pairs of the crypt's pillars (`scene/crypt/pillar.tscn`,
  his art) at `BREAK_SPOTS` from the room's middle, their bodies moved to
  layer 2 (the gate bars' layer), so the bullets' walls (layer 1) never see
  them - wind and walking only. Placed when their spots are clear (no
  wall, no body - nobody is built into a pillar), looked at again every
  `PILLAR_LOOK`. Calm behind each (`sheltered()`: `LEE_LONG` down the wind,
  `LEE_HALF` across, narrowing): no streaks, no drift.
- **Phase two, gust lanes**: the leader lays one through each player in the
  fight every `GUST_GAP` (4 s; 3 in phase three), along the wind (`h:
  "gust"`). It thickens `GUST_WARN` (0.9 s), then blows: in it, `GUST_SHARE`
  (5%) of your health as wind and a shove made a slide along it.
- **Phase three, the tornado**: forms in the room's middle; the leader sends
  it near a player every `TWISTER_RETARGET` (`h: "twister"`), it goes at
  `TWISTER_SPEED`. Within `TWISTER_REACH` it pulls you (a pull, so walking
  beats it); in its core it flings you out (`TWISTER_SHARE` 6%, a slide, at
  most every `TWISTER_GAP`). It turns the orbs round it
  (`BulletField.swirl_*`).
- **Drawn in quads only** on one layer at z 17: streaks (half on a phone),
  the arrow over the boss, the lanes (cut to the room), the funnel. The
  whole arena is one more draw call in the Boss Arena (21 -> 22,
  zz/wind/realshot.gd BENCH=1).
- **Gone with its boss**: the bullets' wind and swirl drop (and on
  `_exit_tree`), the windbreaks crumble, it goes.
- **Readout**: W (wind turns), L (gusts blow), T (tornado forms). The Arena
  lag test hides its drawing.
- **Found on the way**: a test that adds a body and asks the physics world
  about it in the same frame gets nothing - `_test_the_wind_arena` waits two
  physics frames before rescanning the bullets' walls, or its "never stops
  an orb" check passed with the pillars on the walls' layer (sabotaged and
  seen red).

Not yet played in a party, as with the Light Keeper's.

`_test_the_wind_arena()` (testrunner_11).

### The Light Keeper's arena: mirrors, flares and the eclipse (0.139.0)

The owner, of the Docs plan "Boss fights: arenas that fight back" (each of the
six elemental bosses gets an arena that fights back, built one boss at a
time, pictures first): "lets build it", and of the mirrors, "Yes, players
break them". Pictured before building (light_arena_plan.png), then as built.
`src/enemies/lightarena.gd` (no class_name), made by the boss.

- **Made by its kit** (bossenemy.gd): `KITS[LIGHT]["arena"]`, and
  `_keep_arena()` from `_physics_process` on every game, leader and
  follower, every `ARENA_LOOK_SECONDS` (0.5) until there is one: loose (not
  gated, not dying), its own element (never a boss wearing another land's
  crown), in `ARENA_AREAS` (bossarena, endless; `everywhere` for the suite
  and benches), with a bullet zone, never a Descent caster
  (`descent_caster`). In the area's effects container as
  `lightarena<net_id>`, y-sorted, so its panes sort with everyone.
- **Phase one: four mirrors** (`Pane`, an inner class) round the room's
  middle (the bullets' floor, `BulletField.bounds` - the Boss Arena's
  (0, 0)): `PANE_SPOTS`, each angled so a spoke from the middle goes along
  the room's side (`PANE_SENDS`). Skipped where its foot would be in a wall
  or on something solid (the gauntlet's gate bars are layer 2 - the first
  try put the top two in wave two's gates).
- **The bounce costs an orb nothing**: a mirror is painted into the bullet
  walls grid (`BulletZone.paint_mirror()`, value `MIRROR_FIRST` + k, never
  over a wall; the scans skip those cells). `BulletField.step()` reads one
  cell per orb as before (`wall_cell()`, `is_wall()` is now "== 1"); in a
  mirror's cell, heading into its face from the side it is on, the orb's
  velocity is reflected (`set_mirror()` gives the face), its curve turned
  the other way, it stays where it was, it is reshaped once and drawn
  `BOUNCED_COLOUR` (white). `bounces` lists the mirrors hit that step (the
  panes glow).
- **Breaking one**: `PANE_HITS` (4) blows of yours (any attack: the pane is
  in "enemies" with a hurtbox on layer 8 and the stress-copy mark, as the
  Endless's stand-ins; `can_be_aimed_at()` is false, so no aim picks it).
  Broken: its cells open, its body (layer 2, solid while it stands) and
  hurtbox go, LIGHT sparks burst (spikefx), `mirrors break` marked. Every
  mirror grows back at the next phase (`_to_phase()`).
- **The same on every screen**: the panes stand where the room says and the
  phase is the boss's health. A break goes to the other games through the
  LEVERS (`Presence.tell_lever()`; the pane is in "levers" with
  `follow_pull()`), so the server needed nothing: the pane's name carries
  the phase (`pane2p1`), so a pull from a phase gone by finds no pane.
  Each game counts its own player's blows.
- **Phase two: flares**: the leader's arena throws one near each player in
  the fight every `FLARE_GAP` (3.0 s; 2.2 in phase three) and sends it as a
  world event `"la"` (`arena_event()`; monstersync.gd `_apply_event` ->
  `net_arena()` -> `hear()`, only near its boss). It swells
  `FLARE_SWELL` (1.1 s, a ring showing its reach), then flashes: within
  `FLARE_RADIUS` (52) a game's own player takes `FLARE_SHARE` (8%) of its
  health as light, blamed "flare", and is dazzled. `flares flash` marked.
- **Phase three: the eclipse**: a dark (`ECLIPSE_DARK` 0.86) falls over
  `ECLIPSE_IN` (1.5 s) at z 15, lit round the boss, each standing mirror
  and each player (a shader with up to 12 lights; **unshaded**, or the
  room's own lights - the boss's glow - light the dark grey). Orbs (z 20),
  flares (z 17) and the spikes' warning rings stay above it (spikefx.gd
  `lift_rings()`, z 16 while it is dark): nothing that hurts is hidden.
  A broken mirror's light goes out too. `eclipse falls` marked.
- **Gone with its boss**: dying, freed or caged again, every pane
  shatters, the dark lifts and it frees itself (`END_SECONDS`).
- **Cheap**: the panes are drawn in quads only (`draw_primitive`) - Godot
  draws a run of them in one call: four panes were 20 draw calls drawn with
  lines, polygons and a circle, 1 in quads (zz/light/drawbench). In the
  Boss Arena: 19 -> 28 draws in phase one, 25 -> 31 in phase three
  (zz/light/realshot.gd BENCH=1); the bullet step unchanged.
- **The readout and the lag tests**: letters F (flares flash), X (mirrors
  break), E (eclipse falls); GM panel > Testing > LAG TESTS has a fifth
  switch, Arena (`LagTests.hide_arena`): its mirrors, flares and dark not
  drawn (they still bounce orbs and burn).
- **And the readout's long lines fit** (from the owner's 0.138.0 readout):
  the frame legend's label gives way before its number, the physics line
  is a size smaller and says "physics tick", and a spike's cause is cut to
  what its node count leaves (`_fit()`).

Not yet played in a party: the breaks and flares are held by the suite, not
by two games.

`_test_the_light_arena()` (testrunner_11).

### Bosses hit for their band

All seven bosses run `bossenemy.gd`, and all seven used to hit for its
`attack_power` 34, `melee_power` 45 and the stalker's 22, whatever their .tres
said. The six elemental ones had a `projectile_damage` nothing read (the spike
is placed by `_spawn_one_eruption()`, not `spawn_projectile_node()`), so once
the normals were banded the Crowned's spike (37 after dark's profile) hit softer
than a dark bush mage (55) and the light boss nearly three times its band.

- **The spike is the .tres's `projectile_damage`**, 1.5x its band's normal hit:
  light and wind 21, water and ice 30, earth 42, fire 60, the Crowned 83.
- **The swing and the trail are shares of it** (`MELEE_SHARE` 45/34,
  `TRAIL_SHARE` 22/34, the ratios the fight was tuned at), through
  `spike_damage()`, `melee_damage()` and `trail_damage()`. The stalker is
  handed its number in `setup()`. The exports are only the fallback now.
- **The element profile still scales the spike and the trail**, so a real
  spike lands for 24 / 19 / 26 / 27 / 53 / 60 / 91 (light to the Crowned) and
  a trail pillar for 16 / 13 / 16 / 17 / 34 / 39 / 59.
  Relative to the class health pools, the Crowned at level 22 is about as
  dangerous as the original 34/45 fight was at level 1; the early bosses are
  gentler than that, as their bands are.
- **The stalker stamps the boss's element on its pillars** (`setup()`'s last
  argument). The variant scene alone was not enough: there is no dark pillar
  scene, so the Crowned's trail used to be plain - 54 and a full-strength
  ring - while its spikes were dark. It is dark now: 59, ring alpha 0.22.
- `_damage_data()` answers with `ENEMY_DATA` while `enemy_data` is still null,
  as `_ready()` does, so a bare `bossenemy.tscn` reports the Crowned's numbers.

`_test_bosses_hit_for_their_band` spawns a real spike and a real stalker
pillar for each of the seven.

### The Crowned, remade: step 1 - the room, the Seven Crowns, the decoy eyes (0.134.0)

The owner, 5-6 Nov: "we remake the last boss and the area in the final boss
room and we change the boss to be something that utilizes a bit of
everything", "a beholder is a master of illusions", and of the commit
folder's CROWNED_PLAN.txt, "lets try it out and see what happens". Steps 2
(phases 2-4: the Sealing, the Trap, the Tear; false warnings, the lying room)
and 3 (the ending, tuning) are still to come.

- **The room** (`scene/boss.tscn`) is written by `src/tools/buildcrowned.gd`
  now, as the Endless is: the underground floor, the crypt's walls laid end
  to end all round (1,048 x 826; the half `[101, 101, 101]`, middles 391 at
  the back and 390 at the front, twelve tall side pieces and one short -
  846 x 768 since 0.134.7, "The Crowned's room, a quarter smaller"),
  candelabras, lanterns and bones, the ladder up to the Field and its
  arrival, the victory teleporter. Built round the Crowned: `ORIGIN` puts
  `ysortworld/enemies/bossenemy` at (-400, 100), where gamedata.json has it,
  so the server needs nothing. Rebuilding it loses changes made by hand.
- **The Seven Crowns** (`src/world/crowned/crownedfight.gd`, the room's
  `crownedfight` node; every game runs its own): from the moment the Crowned
  turns on somebody (`engaged`), while above `CROWNS_UNTIL` (0.75) of its
  health, a crown every `CROWN_SECONDS` (12) in the bands' order
  (`CROWN_ORDER`, `crown_at()`): the boss wears it (bossenemy.gd
  `crown_land`, `crown_or_element()` - its kit, volleys, pillars and
  stalkers' trails are that land's; its health scale and melee stay dark),
  recoloured by `BaseEnemy.element_material()` (its shader ignores
  modulate); the floor washes in the land's colour; its weather falls; its
  light of the seven (`light_spots`, PointLight2Ds and a drawn crown) burns
  while the rest are dim; the floor fights - the Descent's land hazards,
  `descentlands.gd`, at `HAZARD_FLOOR` (4), this node their host
  (`room_rect`, `_player()`, `_edge_spot()`): the crown's land and the last
  one's, so two react; a banner says "The Crown of Fire". Under 0.75 the old
  Crowned fights on, its own dark (step 2 replaces this). When it falls every
  light burns ("The crowns are free"); when it turns away, quiet and dark.
- **The decoy eyes** (`crowneddecoy.gd`): from `DECOY_FIRST` (10 s), every
  `DECOY_EVERY` (22 s), `DECOY_COUNT` (2) for `DECOY_SECONDS` (9), 140-240 px
  round the Crowned in the room, wearing its pictures, recolour and health
  bar and moving as it moves; in "enemies" with a hurtbox, the stress-copy
  mark so nothing counts or reports them; any blow breaks one. The real one
  is the one that casts. Each game makes its own.
- **Party**: each game counts its crowns from when it saw the fight begin,
  so two screens may differ by a moment (step 3, if it shows).

`_test_the_crowned_remade()` (testrunner_10); the finale's and the walk's
checks hold the room's ladder, arrival and teleporter. Pictured and filmed in
the commit folder (crowned_room_0134.png, crowned_0134.mp4).

### The spikes read the player late (0.134.1)

The owner, fighting the remade Crowned: "those spikes from the ground are
deadly accurate and they predict the player well i think we need to improve
the logic on that first". `_lead_pattern()` slid every spike by this tick's
velocity x its telegraph x `AIM_LEAD` (0.9), so a turn was known the instant
it was made. Now (bossenemy.gd, all seven bosses):
- **A reaction**: `_player_velocity()` is `seen_velocity()` - the heading the
  boss has seen, eased toward the real one over `AIM_REACTION` (0.4 s) by
  `watch_runners()` each physics tick for everybody in `fight_targets()`
  (`_seen_heading`, by instance id; not on a `net_mirror`). A tenth of a
  second after a turn it still reads the old way; about a second on it has
  caught up. The ladder's lead (`LADDER_LEAD`) reads it too.
- **Less lead**: `AIM_LEAD` 0.75 - a straight runner is still caught, a
  little behind centre.
- **A little doubt**: a moving player's whole pattern lands up to
  `AIM_SCATTER` (16 px) off the guess, the shape kept.
- A player who has stood still a moment gets no lead and no doubt; one who
  has just stopped is still read as running (stopping short dodges too).
`_test_spikes_read_the_player_late()` (testrunner_10). The three numbers are
the ones to tune by playing.

### The lasers bend, and each land fires its own (the same 0.134.1)

The owner, of the lands' crossing lasers (descentlands.gd, the Descent and
the Crowned): "the x lasers are cool but i need them to bend and carry
effects with them", choosing "curve and whip"; then, of a sheet of designs
(beam_designs.png in the commit folder), "amazing". The header's THEY BEND
AND CARRY THEIR LAND has it all:
- **An arc** (`beam_points()`, every `LASER_STEP`): through its spot, its
  ends up to `LASER_BEND` (0.25) of its half-length off its straight line
  (`beam_curve()`), swaying side to side every `LASER_WHIP_SECONDS` (2.2);
  an X's two sway opposite ways (`ph` + PI). It hits where it is drawn
  (`closest_on_beam()`); `beam_ends()` are where the arc meets the walls,
  `chord_ends()` the straight line's.
- **Its land rides along it while it warns** (`motes()`, `_draw_mote()`).
- **Each land's own beam when it fires** (`_draw_design()`, code-drawn):
  forked lightning (redrawn every `LIGHTNING_FLICKER`), a braided flame, a
  cracked crystal, a rolling wave, gale threads, a fault line throwing up
  rocks, a void tendril with eyes.
- **It leaves its land where it burned** (`_leave_trail()`, `TRAIL_FOR`,
  `trail_patch()`), within `LASER_TRAIL_REACH` (150) of its spot as it fades:
  scorch (burns while stood in), ice, puddle, flare, rubble (roots once),
  shade (withers once); wind blows what floats along it (`_blow_along()`)
  and its hit carries you along it. Each grows in over `LASER_TRAIL_WARN`.
  A scorch reacts as a spark does (steam over a puddle, gas explodes).
- **An X flashes in both lands** where it crosses (`_cross_flash()`).
`_test_the_lasers_bend()` (testrunner_10). Tracers (bright streaks along a
faint line) were the other idea; the owner keeps them for a brick breaker
minigame.

### The Crowned, remade: step 2 - the rift, the lying room, phases 2 to 4 (the same 0.134.1)

The owner, of the plan (step 2 of CROWNED_PLAN.txt): "sounds good". Below
CROWNS_UNTIL (0.75) crownedfight.gd steps `crownedphases.gd` with the boss's
share of health; each game runs its own, for its own player, as the floor's
hazards are - nothing new on the wire. Its header has the numbers.
- **The rift** (`crownedrift.gd`): in a CanvasLayer at layer -1 following
  the camera, so it shows wherever the room draws nothing - past the walls,
  and through the floor where the Tear opens it - out of the room's
  CanvasModulate. A void with clouds in the lands' colours, stars, pulsing
  tears, and four GLIMPSES fading in and out: the volcano (the town's lava
  tile, the Forge's falls), the forge (underground floor lit orange, lava at
  its foot), the crypt (underground floor in violet) - his tiles, clipped to
  ellipses with `clip_children`.
- **2, the Sealing (to 50%)**: the boss in fire; meteors where you stand
  (descentlands.gd "meteor": METEOR_WARN circle, a fireball, METEOR_TIMES as
  fire with a burn, a scorch left); the lava creeps in ring by ring
  (`lava_depth_at()`: a ring every LAVA_RISE to LAVA_MOST 5, held, back, a
  rest) - the room's floor cells taken (`_take()`, kept in `_taken`) over a
  lava TileMapLayer, its front glowing a second before it comes; lava burns.
- **3, the Trap (to 25%)**: the Endless's swarm in the room (HORDE_CROWD 300,
  HORDE_PHONE 150 on a phone, recoloured to a new land every few seconds),
  and an X of lasers every TRAP_LASER_GAP (descentlands.gd `cross_lasers()`;
  since 0.134.7 the Crowned's hunting wheel instead - "The Crowned's hunting
  wheel, not an X").
  Each game has its own horde.
- **4, the Tear**: TEAR_COUNT pieces (64 px) crack every TEAR_GAP - one under
  you - and fall into the rift for TEAR_OPEN; fall through and you are hurt
  (TEAR_TIMES, dark) and climb out on the nearest solid floor
  (`_climb_out()`). The boss flickers to another land every FLICKER_SECONDS.
- **The lying room (2 to 4)**: descentlands.gd `false_share` (LIE_SHARE) of
  hail, rock, flare and meteor are illusions - their circle shimmers, they
  hit nobody and start no reaction; and every few seconds the walls shimmer
  and fade or the floor washes in the wrong land (`flash_wash()`).
- **The end**: `end()` puts the room back - the floor whole, no lava, tears,
  horde or illusions.
- **After his first play (0.134.2)** ("the fire balls look upside down there need to
  be more map cutting i think patterns need to be spread out more illusions
  are not great ig players know exactly where the boss is"):
  - the meteor's tail streams back up the way it came (it was drawn ahead
    of it); and descentlands.gd makes its air layer on the first hazard
    spawned (`_ensure_air()`), so meteors and lasers draw in a fight joined
    below three quarters, where no crown ever called `begin_env()`;
  - the Tear cuts TEAR_PATTERNS (2) patterns across the whole map every
    TEAR_GAP (1.8 s) - `cut_pattern()`: a row or a column with gaps, a ring,
    or a scatter of TEAR_SCATTER (12) kept TEAR_SCATTER_APART - and always
    the piece under you ("more squares"); then twice the size ("if we
    doubles the size of the squares might be cooler"): TEAR_PIECE 128, a
    scatter of 6, TEAR_MOST 20;
  - the eyes shuffle (crownedfight.gd `shuffle()`): three copies now, and as
    they appear and every DECOY_SHUFFLE (3 s) all of them blink out in a
    dark flash and come back in each other's places, the Crowned in any of
    them (moved only by the game running it).
  - then, watching the whole fight: "wind needs a stronger push at wind
    drifts and it needs to fire at a separate time then the lasers the
    thing is sequences" (descentlands.gd, WIND PUSHES HARDER, AND THINGS
    COME IN TURN): a gust or a wind laser shoves GUST_SHOVE (2.5) times as
    hard (`StatusEffects.push_harder()` - `strength` stops at 1; a slide
    since 0.134.3, "Wind slides you" below), floaters
    are blown GUST_PUSH (120); and a wave's hazards come one at a time,
    ENV_STAGGER (0.3 s) apart (`_queue`, `_send_queued()`), its laser
    LASER_LATER (half) of the gap after, firing between the waves. This is
    the Descent's floor too.
  - then, of a list of laser ideas, "lets check it out" (descentlands.gd
    NEW SHAPES OF LASER): `pinwheel()` (PINWHEEL_ARMS beams through one
    spot, turning together), `sweep()` (a straight beam wall to wall at
    SWEEP_SPEED), `cage()` (four beams closing on you from CAGE_REACH,
    held in the room, stopping CAGE_STOP short), `pulse_beam()` (on
    PULSE_ON, off PULSE_OFF, PULSES times - `beam_on()`), an X that bursts
    where it crosses (X_BLAST_R), and GHOSTS faint lines of where a turning
    or moving beam will sweep while it warns (`ghost_lines()`). The Trap
    casts them in turn (crownedphases.gd `cast_lasers()`, LASER_SHAPES) -
    since 0.134.7 its own hunting wheel in place of the X and the
    pinwheel, which the Descent keeps.
    Not built from that list yet: the healer's beam clashing with a boss
    laser, light bouncing off walls or ice, his own laser sounds.
  - then, of a rift tear: "we need it to zip accross the screen ... looks
    like the realm is breaking" (crownedrift.gd THE REALM BREAKING): every
    ZIP_GAP_LEAST to ZIP_GAP_MOST seconds, divided by `intensity` (raised
    by crownedphases.gd `enter()`: 1 + 0.6 a phase past the first), a crack
    races across the void at ZIP_SPEED, forking, over the glimpses too, and
    fades over ZIP_FADE (`make_zip()`, `_draw_cracks()` on its own node
    above them). Seen through the Tear's holes as well.
  - then: "that is actually pretty cool for the lave to get closer to the
    middle", and "the lava only appears there when the map is flooding":
    the Sealing's lava comes LAVA_MOST rings in (5, then 7, then "bring the
    lava even closer to the middle": 9; then "we want player be be forced
    into a box basically": it closes from every side to a square of
    BOX_CELLS (8 lava cells, 256 px) round the middle, faster from the long
    sides - `dry_at()`, `dry_rect()`, LAVA_MOST 12 steps of LAVA_RISE 0.9 s), and the
    rift's volcano windows show only while it floods - crownedphases.gd
    tells crownedrift.gd `flood` (rings held / LAVA_MOST), and they fade in
    and float from where they rest to NEAR_WALL past the walls as it rises
    (eased over FLOOD_EASE). The forge and crypt windows keep their clocks.
`_test_the_crowned_falls_apart()` (testrunner_10). Step 3 (the ending, the
portal line, tuning) is next.

### The Crowned's room draws lighter (0.134.5)

The owner, after his readout in the Crown of Wind: frame worst 6,080 ms,
draws 514, and spikes of 30 ms drawing - "i have a billion ideas for the
boss but the accumulation of these effects makes the boss feel real".
Measured on the sandbox (zz/crownprofile.gd, a god-mode warrior through the
phases, the readout's clock): hiding the rift took the room's 532 draws to
266.

- **The rift's void in one draw** (crownedrift.gd IN ONE DRAW,
  riftvoid.gdshader): the rect, the 14 clouds' 56 discs and the 260 stars
  were drawn one by one; now one ColorRect (`_void`) works the same picture
  out per pixel. The clouds are moved in GDScript each frame
  (`_move_clouds()`, `cloud_at()` - the old drift exactly), so a pixel only
  measures a distance; the four discs of a cloud are one mix,
  1 - 0.965^rings. Stars are one in some of each 160 px square
  (`star_share` 0.49 - the old density), glimmering at the old speeds. The
  tears moved to a child drawn above it (`_veins`), and the generator still
  draws the stars' 520 numbers first, so they stay where they were. A
  glimpse out of sight is hidden, not drawn at alpha 0.
  Rift alone: 337 draws -> 21-30; on the software renderer here the drawing
  time came out level or better (26 -> 20-27 ms), so a real graphics card
  gains the draws. Pictured: rift_before_after_0134_5.png (0.1% of pixels
  differ - the stars).
- **The worst spike keeps a row** on the readout (perfoverlay.gd THE WORST
  STAYS): his 6,080 ms had scrolled off the five newest.
- `_test_the_rift_draws_once()` and the readout test (testrunner_10).
- **Warming the fight's effects came in 0.156.0** (shaderwarm.gd, "Every
  look drawn once" below): the 6 s frame was never explained, and the
  readout now marks "first draws" so the next one can be.

### The Sealing's meteors come as a storm (0.134.7)

The owner: "i want it to flood meteors in the map instead of dropping a few
remember with 4 people the game balance is rough". It was one meteor at your
feet every two seconds, sometimes two (METEOR_GAP, METEOR_SECOND - gone).
crownedphases.gd A STORM, NOT A FEW:

- Every `STORM_GAP_LEAST` 6.5 to `STORM_GAP_MOST` 9.5 s (random, so it
  cannot be counted; the first `STORM_FIRST` 2 s into the Sealing), a storm
  of `STORM_SECONDS` 3.5: meteors at `STORM_RATE` 7 a second, each the
  lands' meteor as before (warning circle, fireball, scorch).
  `STORM_AIMED` 0.3 of them at you, the rest anywhere on `storm_floor()` -
  the floor the lava has left (`dry_rect()`), `STORM_MARGIN` in.
- **Heavier with a party**: `storm_rate_for()` adds `STORM_PARTY_SHARE` 0.5
  for each other player fighting the Crowned (bossenemy.gd
  `fight_targets()`, counted when the storm begins), up to
  `STORM_PARTY_MOST` 4: 7, 10.5, 14, 17.5 a second. The boss's health
  already grew with its party; now its hazards do. Each game drops its own
  storm for its own player (no wire), so four players each dodge one two
  and a half times as thick.
- `storms` and `storm_meteors` count them; `_test_the_crowned_falls_apart()`
  holds a storm's first second, the party rate, the dry floor and the gap.
  Filmed: meteor_storm_0134_7.mp4 in the commit folder.
- **On the land, not the lava** (the owner, of the first clip: "lets keep
  them on the land not the lava"). `STORM_MARGIN` 42 is a warning circle's
  radius (METEOR_R 38) and a little, so no circle reaches the lava;
  `storm_floor()` is the floor dry when the meteor LANDS - the deeper of the
  lava now and `lava_depth_at(phase_clock + METEOR_WARN)`; the ones aimed
  at you are pulled onto it when you stand at its edge; and the lava
  swallows a scorch it rises over (`_lava_swallows()`). The suite checks
  40 meteors aimed at a player in the corner, all on the land.
- **When the Crowned's acts are sequenced** (the plan agreed next: one act
  at a time, in a random order), a storm is one act.

### The Crowned's hunting wheel, not an X (the same 0.134.7)

The owner, of the Trap's X of lasers: "i do not really like it". He chose
"The Crowned's gaze" (one thick beam from its eye, turning after you
slower than a walk) and saw it filmed, then: "a pinwheel laser might be
even cooler", and of three pinwheels the one that hunts you - "5 beams".
The gaze was never shipped; the wheel took its place. crownedphases.gd THE
HUNTING WHEEL; LASER_SHAPES is `["wheel", "sweep", "cage", "pulse"]` - the
wheel first in every Trap, and the lands' thin pinwheel left out (a weaker
copy of it five seconds later). The Descent keeps its X and its pinwheel
(descentlands.gd `cross_lasers()`, `pinwheel()`).

- **`WHEEL_ARMS` 5 thick beams** from the eye (`wheel_eye()`: the boss plus
  `WHEEL_EYE`), each to the room's wall (`wheel_end(arm)`), `wheel_gap()`
  apart, turning together. `begin_wheel()` opens it with you in the middle
  of a gap, in the Crowned's land (`crown_land`, dark in the Trap).
- **`WHEEL_WARN` 1 s still**: a bright thread and a faint band as wide as
  the beam on every arm, the eye gathering. Then `WHEEL_SECONDS` 6 of fire.
- **It hunts.** `wheel_coming()` is how far the arm coming round at you
  still has to turn; `wheel_target()` sets the pace from it: `WHEEL_SLOW`
  40 px a second where you stand while that arm is a whole gap away,
  rising to `WHEEL_FAST` 80 as it closes - it creeps, then lunges - held to
  `WHEEL_TURN_MOST` 1.4 rad a second close in. Both are under a walk (90),
  so a player who moves with their gap is never caught; one who stands
  still is crossed by every arm.
- **It turns back** every `WHEEL_FLIP_LEAST` 1.5 to `WHEEL_FLIP_MOST` 3 s at
  random, easing through a stop (`WHEEL_EASE` 1.6 rad a second each
  second): the slowing is the tell, and no two wheels run alike.
- **An arm on you** (`wheel_touches()`, `WHEEL_HALF` 13 + `WHEEL_SLACK` 6)
  hits `WHEEL_TIMES` 0.8 of a hazard's hit (the lands' `_env_hit()`, the
  dark land's effect) every `WHEEL_TICK` 0.6 (the lands' TOUCH_GAP); a hit
  another hazard's touch held off is tried again next frame, not lost.
- Drawn by its own top-level `_wheel_view` at the lands' AIR_Z, all in code
  (glow, body, core, rings running out of the eye, a flare at the eye and
  each wall, 0.3 s fade). `end()` puts it out. Each game turns its own
  wheel at its own player, as every other shape is cast at its own player.
- **It ends with the Trap** (0.134.9). It was stepped only in the Trap, so a
  wheel turning when the Crowned fell under a quarter stood frozen through
  the Tear until it died - the owner's screenshot: "pinwheelbeam just froze
  there until boss died". `_step_wheel()` now runs whatever the phase and
  burns only in the Trap; leaving it, `_wheel_out()` fades a turning wheel
  (WHEEL_FADE, 0.3 s) and drops one still warning.
- **And no X anywhere in the room** (the same 0.134.9). The owner, after:
  "i thought we got rid of x laser" - "final boss room". The floor's own
  waves cross every laser into an X from LASER_TWO_FROM (descentlands.gd
  `_send_queued()`), and the Crowned's lands run at env_floor 4. The lands'
  `crosses` (true: the Descent) is set off by crownedfight.gd, so a laser
  there comes alone. `_test_the_crowned_falls_apart()`: one beam in the
  room, two crossed in the Descent.
- `wheels` counts them. `_test_the_crowned_falls_apart()`: the Trap's first
  laser is the wheel, five arms, you mid-gap; still and harmless through
  the warning; creeps at SLOW and lunges at FAST where you stand; eases;
  turns back; burns in an arm every tick, misses in a gap; every arm
  reaches the wall; ends. Filmed: crowned_wheel_0134_7.mp4 in the commit
  folder.

### The Crowned's room, a quarter smaller (the same 0.134.7)

The owner: "lets reduce the size of the map a bit i think that would help a
tiny bit", and when the plan was offered again, yes. buildcrowned.gd SMALLER:
one 101 run off each half of the back and front walls (`WALL_HALF`
`[101, 101]`) and one tall piece off each side wall (eleven and one short):
846 x 768 walls where they were 1,048 x 826, a floor (`FLOOR`, the fight's
`room_rect`) of 818 x 704 where it was 1,020 x 762 - a quarter less floor,
near enough the same shape. `ORIGIN` (-823, -284) keeps the Crowned at
(-400, 100), so gamedata.json and the server are unchanged. The ladder, the
arrival and the front candelabras, lanterns and bones keep their distance
from the front wall, the lights theirs from the sides (`LIGHT_SPOTS`), the
victory teleporter its from the back. Rebuilt with the builder, so every
piece is still his crypt art; the node ids were carried over from the old
scene by name.

- Everything in the fight reads the room: the lava's rings, the Tear's
  pieces (now six by five), the storm's dry floor, the wheel's beams to the
  walls, the decoys, the edge spots - nothing else changed for it.
- **A row or a column of the Tear on an odd span takes the ends too**
  (crownedphases.gd `cut_pattern()`): every other piece, but on five pieces
  the three with a gap between, not the two - a short floor still cracks
  across.
- Tests: `_test_the_crowned_remade()` holds 53 wall pieces and the 818 x 704
  floor; `_test_the_crowned_falls_apart()` the 53 walls the lying room
  shimmers, and its storm check now measures where thirty meteors fall (a
  second's six was too few to say, in a smaller room).

### The Crowned's fight, cooler on a phone (0.134.8)

The owner, on 0.134.7 in a browser on his phone: "my phone started getting
hot still too much going on", "it was fllooding with stuff", and "1500
frames over budget". zz/stormbench (sandbox only): the Crowned's room with a
storm kept going, phone lighting, the lands' and phases' step clocked, draw
calls counted, the render timed.

| a storm going on | lands, a step | draws a frame |
|---|---|---|
| alone, before | 0.36 ms | 216 |
| alone, after | 0.13 ms | 140 |
| four players, before | 2.35 ms | 491 |
| four players, after | 0.24 ms | 293 |

- **Only what can be set off is looked at** (descentlands.gd `_react()`,
  `FIRE_ACTS_ON`). Every live spark and lit scorch walked every hazard each
  step for the four kinds fire acts on (gas, hail, bubble, puddle) - a
  storm's seventy circles walking each other, the cost growing with the
  square of the storm. The kinds are found once a step; a storm has none.
  The Descent's mixes react exactly as before (`_test_the_mixes_react()`).
- **Fewer draws a circle**: a falling meteor's tail is one fading polygon,
  not six circles (nine draws to four); a scorch's three flames one triangle
  list, not three polygons (five to three); the hunting wheel's four layers
  of five arms one triangle list, layer by layer across the arms, and two
  rings an arm (47 draws to 18). The Godot 4 canvas draws each circle, arc
  and polygon on its own; `RenderingServer.canvas_item_add_triangle_array()`
  on the same canvas item keeps its place among them.
- **The rift is not worked out under the floor** (riftvoid.gdshader
  `solid`, crownedrift.gd `solid`, crownedphases.gd `solid_floor()`, set
  each step): the void lies behind the whole room, so every pixel ran its
  fourteen clouds and its stars under floor tiles that hide it. Over the
  dry floor (the lava's `dry_rect()`, 2 px in) it is now plain indigo; with
  a Tear hole open it is worked out everywhere again. In the sandbox the
  room's render fell from about 25 to 18 ms a frame - and a phone on its
  side, wider since 0.134.7, has more of it.
- Nothing about the fight changed: the same storm, the same wheel, the same
  look (meteor_storm frames compared before and after).
  `_test_the_crowned_falls_apart()`: "lighter on a phone" and "with a hole
  open the rift is worked out everywhere again".

### The Crowned Beholder, by name (0.11.6)

The owner, 8 Oct: "this is a crowned beholder". The seven bosses were "The
Crowned" and "Light The Crowned" to "Fire The Crowned"; they are "The Crowned
Beholder" and "Light The Crowned Beholder" and so on now
(`data/enemies/*boss*.tres` `display_name`), and the Crowned pet's
`pet_source_name` says the same. The names reach players in the Kills window
and the mythic banner, whose sentence the server writes from gamedata.json -
so it is re-exported, and **the API's copy has to follow** or a find off a
boss is still announced under the old name.

- **The town sign is the owner's**: he set it to the seven of them; 0.11.6
  only takes the apostrophe out of "Beholders".
- `_test_the_sweep_words()` (the sign check) used to keep "Beholder" OFF
  the sign, because no monster was called one; it holds the opposite now, and
  checks all seven bosses' names.
- Seven elements, seven bosses: the Crowned itself is Dark (`boss.tres`
  element 1), so there is one crown for every element.

**export_presets.cfg was written back as 0.11.0.0 on 8 Oct**, the trap under
"The version" again: the editor had been open since before 0.11.5 and saved
its old presets on export. 0.11.6 is set over the copy read off the PC.

### The finale ends in town, and a pet says how to summon it (0.11.7)

The owner, 8 Oct: "final teleport does not return to town". The way through
is field ladder -> arena (six bosses) -> the arena's victory teleporter ->
the Crowned's room (`boss.tscn`). That room's only exit was its ladder up to
the field, so beating the last boss in the game put you back in the Field.
The container's `finale` run walked it and said so.

- **The Crowned's room has a victory teleporter now**, at (-464, -8) in the
  north half of the room, clear of the corridor along its south side that
  leads to the ladder. Hidden and unsteppable until the Crowned dies, then
  it appears and goes to the town (its default destination), where the town
  puts you at `playerspawn` as a login does. The ladder stays, for leaving
  without the win. Move the node in the editor if you want it elsewhere; the
  walk test checks it can be reached.
- **`victoryteleporter.gd` has `boss_path`**. Set, it waits for that boss's
  `died` instead of the arena's `gauntlet_cleared`. It also watches every node
  of the same scene that enters the boss's container, because **the boss that
  dies may not be the node the scene placed**: the respawner brings a boss back
  as a new node, and with shared monsters a player who walks in after someone
  else's kill has their copy removed without a death (`net_remove`, no
  `died`) and fights a mirror built fresh. A second kill while it is open or
  opening does nothing (`_revealing`).
- **A pet's tooltip says "Right-click in your bag to summon it, and again to
  put it away"** (`ItemTooltip.use_line()`). Reported as "issues with pet
  spawning when clicked on from inventory"; walked in the container with real
  mouse events, a left click and a double click leave the pet in the bag (a
  left click selects the cell; a double click is the bank's transfer), and a
  right-click summons it - which only Options > Controls said.
- Tests: `_test_the_finale_sends_you_home` (the room's wiring, and the node
  with stand-in bosses: not fooled by another monster, opened by the boss,
  opened by a replacement boss) and `_test_a_pet_says_how_to_summon_it`.

**export_presets.cfg came back as 0.11.0.0 again** an hour after 0.11.6 set
it: the editor was still open from before 0.11.5 and exported. 0.11.7 is set
over the copy read off the PC. Close Godot and open it again after pulling a
version change, before exporting.

### The boss rooms' floor was over everything that lies on it (0.34.1)

Found while the tank's scorch went in. Whatever lies on the floor pins an
absolute z under the entities' 0: blast marks -2 (blast.gd); a crater's glow,
a lit stick of Dynamite, a meteor's shadow, the mage's target circle and the
Double Axe's spatter -1; the boss gate's far pane -5. The field, the big field
and the town put `ground` at z -10 and `water` at -20, but boss.tscn and
bossarena.tscn left both at 0 - so in the boss room and the gauntlet all of
those were drawn under the floor tiles and never seen (a red square at -2 was
hidden there and plain in the field). Both scenes now match the others. The
gates in the arena show their back pane for the first time, as bossgate.gd
always meant ("far" behind the boss, "near" in front).
`_test_every_area_floor_is_under_its_floor_effects` reads every area's .tscn
and fails on a ground at -5 or above, or water not below the ground.

## Seven bosses, seven fights (0.77.0)

The owner, 23 Oct: "bosses currently are stale do to only locking on 1 player
... the idea was cool but bosses are too complicated in a sense but also to
easy not that we have bullets we can customize each boss to do different
things instead of each boss being a repeat we can add real elements and
effects slow on ice etc i want to keep the stalagmites but each boss needs to
be a challenge but also clearable".

**What it was.** All seven bosses ran `bossenemy.gd` with one vocabulary:
three pillar shapes on the cast, eleven spike shapes on a second clock,
stalkers from phase two, the swing. The element changed timings, sizes and
puddles and nothing else, and every attack was a ring at the feet of whoever
was nearest when the gate opened, for the whole fight (`_resolve_player()`
never looks again while its target is valid).

**What it is** - `bossenemy.gd`, THE KITS, has the table and the reasons:

| Boss | Stalagmites | Signature volley | Effect |
|---|---|---|---|
| Light | lance, ring, arc | PRISM: spokes that turn as they leave | dazzle |
| Wind | arc, snare, sweep | GALE: fans that shove; VORTEX in phase three | shove, pull |
| Water | cage, snare, ladder | TIDE: walls of orbs, one moving gap each | soaked |
| Ice | ladder, cage, checker | FROST: shards that stop as mines across your spot | chill, frozen |
| Earth | gate, triwall, rake | BOULDER: its stalagmite thrown where you stood | root |
| Fire | cross, spiral, carpet | PINCER: orbs that shut on your spot and burn it | burn |
| Crowned | ring, cage, gate + stalkers | the other six's, more each phase | wither |

Since 0.93.3 three of those effects are harder (the owner, for the Endless,
and the bosses carry the same ones): soaked halves your defence instead of
stopping a sprint, frozen is a real freeze (1 s, no attacking, the sprite
stopped and ice-blue), and wither doubles the damage you take as well as
halving healing, for 2 s. "Feel each land" has it.

- **One stalagmite clock** (`_on_spike_timer` / `_cast_spike_pattern`) raises
  the kit's shapes: the first two from the start, the third from phase two
  (`stalagmite_pool()`). Ring, cage and gate wear the pillar art, the rest the
  spike art, as before (`PILLAR_SHAPES`). One clock means the pairings the two
  tracks were split to keep apart can never meet. `_build_pattern()` is gone.
- **The cast throws the volley** (`_cast_signature()`, on `cast_frame`) into
  the room's BulletZone - `boss.gd` gives both boss rooms one, with
  `element_effects` on. No zone (a test world) and it raises a stalagmite
  shape instead. Every game fires its own copy: `fire_volley(zone, origin,
  aim, volley, reach)` is monstersync's "b" contract; the name carries the
  phase and a number ("tide2:17"), and a name not in `VOLLEYS` fires nothing.
  Multi-beat volleys run on tweens of the boss's own (`_on_beat()`), so a
  freed boss takes its volley with it.
- **Nobody is locked on.** `next_target()`: whoever in the fight
  (`fight_targets()`, inside the leash, not dying) has gone longest without
  being attacked, never the one just attacked while anyone else is there. Each
  clock takes its own turns; after a cast the boss walks to the next one it
  can see; BOULDER and PINCER go at up to `SPLIT_MAX` players at once
  (`split_targets()`). `_aim_body()` is who a shape is laid out for.
- **Waves take turns**: `_pace()` slows a boss's clocks by `WAVE_PACE` for
  each partner `in_fight()` - x1.35 beside one, x1.7 beside two.
- **Each phase is harder**: `PHASE_TEMPO` on the stalagmite clock, more in
  every volley (the per-phase arrays), `VOLLEY_REST` shorter, and from phase
  two a run of `SWINGS_BEFORE_CAST` swings ends in a cast at point blank.
- **Only the Crowned keeps the stalkers** (`"stalkers"` in its kit).

**The effects** (`src/characters/statuseffects.gd`, no class_name - preload it
by path). One node per character, named `statuseffects`, made in player.gd's
`_ready()`; hazards reach it with `StatusEffects.apply_to()`, which does
nothing to a body without one. `FOR_ELEMENT` is the one table of which element
carries which effect; spikes get theirs in `_spawn_one_eruption()` (on every
game that draws them), orbs through `BulletZone.element_effects` and
`BulletField.hit_from` (a shove goes along the orb's flight, or away from a
mine), puddles through `AcidPuddle.status` - only the ones in `GROUND`, and a
puddle can chill but never freeze. Your own player only; nothing is sent.
The caps that keep a fight clearable: nothing slows more than 40%
(`SLOW_FLOOR`), after frozen or rooted neither can happen for `HOLD_IMMUNITY`,
nothing lasts more than 3 s, a pull is slower than walking, and you can always
attack. Shown with no new art: a tint on your sprite (`self_modulate`), a word
over your head (`show_status_word()`), and dazzle's darkening drawn by a
shader on a CanvasLayer.

player.gd asks `effects_speed_scale()`, `effects_let_sprint()`,
`effects_push()` (added for the move and taken off after it) and
`effects_heal_scale()` (in `heal()` and the regen); tank.gd's own loop asks the
same four - it replaces the base loop, so anything added there has to be
repeated in it.

**Measured** (the website's `tools/bossmeasure.gd`, which now has a dodging
stand-in as well as the two that stand, and carries the effects), raw damage
a second, before armour, 2026-10-23:

| Boss | In reach (phase 1 / 2 / 3) | At range | At range, dodging |
|---|---|---|---|
| Light | 33 / 33 / 41 | 18 / 24 / 33 | 10 / 12 / 17 |
| Wind | 32 / 29 / 32 | 15 / 22 / 25 | 9 / 8 / 10 |
| Water | 43 / 46 / 58 | 33 / 44 / 55 | 7 / 7 / 8 |
| Ice | 42 / 53 / 88 | 19 / 25 / 54 | 8 / 15 / 18 |
| Earth | 101 / 114 / 158 | 84 / 119 / 144 | 24 / 31 / 36 |
| Fire | 127 / 130 / 186 | 80 / 113 / 183 | 20 / 24 / 28 |
| Crowned | 122 / 201 / 284 | 78 / 164 / 238 | 46 / 40 / 57 |

Against the one shared set the bosses had before, measured the same way with the
same dodging stand-in: the first four are gentler on a player who stands still in
phases 2 and 3 and the last three harder by phase 3, and a player who dodges takes
about the same or less. **What makes the bosses easy is not their attacks but
their health**: the website's Boss Sim has a level-22 warrior in Ember, alone,
killing Light in under 10 s and the Crowned in about 25. That is the next lever,
not more attacks.

`_test_the_bosses_are_seven_fights` holds the kits, every effect and its cap,
the hazards carrying them, every volley's count on its beat, the turns, the
pace, and both movement loops asking.

## Bosses that scale (0.80.0)

The owner, after a rating of the game: "we need to think outside the box ...
lets fix it up". Measured on 0.77.0, a level-22 warrior in ember killed the
Light boss in under ten seconds and the Crowned in about twenty-five. A boss's
health is now set by who is fighting it, on the game that runs it
(`bossenemy.gd`, BOSSES THAT SCALE): `scale_for()` - each fighter counts
`min(LEVEL_MOST 5, 1 + LEVEL_SHARE 0.2 x levels above BAND_TOP)` (the band
table under "The pace"), the mean of them, times `1 + PARTY_SHARE 0.6` per
extra fighter (`PARTY_MOST` 16, the highest levels), times `HEALTH_BASE` (the
Crowned 2.5). Looked at every `SCALE_SECONDS` while it fights: raised as
fighters join, the damage done kept (`raise_for_scale()`), never lowered in a
fight; back home, out of it and whole, itself again (`unscale()`). Every
screen and the server's books are told with a world event `"mh"`
(`net_rescale()` on a mirror; the API's combatbook.py `rescaled()`,
`BOSS_RAISED_MOST`). **Deploy the server first**: an older one flags a raised
boss "max_hp_differs". `_test_bosses_scale_to_their_fight`; the API's
test_combatbook.py CB-12.

**A copy knows how far its fight raised it (0.96.1).** The owner: "i was
playing with a friend we both were killing the bosses he died and boss
recharged full hp". The friend's game ran the boss; when it fell, the
owner's took it over - but a mirror is only told the new maximum
(`net_rescale()`, or a record's `"mh"` in `_apply_record()`), and kept
`health_scale` 1.0. So its first `raise_for_scale()` took the RAISED maximum
for the plain one, raised it again and added the difference as health:
measured, two level-22s at 30% left on the Light boss went to 85% of four
and a half times the health, and home it stayed that big. Now both paths
call `note_told_max()` first: the copy keeps `_unscaled_max` (its own
health before any raise) and `health_scale` (the told maximum over it), so
taking over carries on from the fight's scale - raised only if a stronger
fight joins, never lowered, and `unscale()` brings it home. A new way a
mirror learns a boss's maximum goes through it too.
`_test_a_boss_keeps_its_health_when_the_lead_moves()` (testrunner_9): on the
old code a copy took 10,104 of 33,679 to 131,348 of 154,923.

