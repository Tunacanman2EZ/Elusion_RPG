# Guide: crownfall

Covers Crownfall, the brick breaker.
Search this file for a heading; do not read it whole.

<!-- The sections below are moved word for word from CLAUDE.md (0.194.5). -->

### Crownfall: a brick breaker through the monster kingdoms (0.162.0)

The owner: "draw out a brick breaker let me see a video", then "improve the
game ui majorly and make the bricks more structural brick breaker games were
known for bonuses and complex maps", "needs a story to go with the game and
a diff game name we need a ton of new maps", and the story's seed, "damage
plagued the lands when the mysterious portals opened the monsters built
kingdoms and castles". Phase 1, "sounds good": the Light kingdom. Phase 2 is
the other six kingdoms, Phase 3 the Beholder's keep, a party version and an
endless rift. Two sandbox sketches came first (zz/brickpic.gd, brickpic2.gd).
The owner's alone while it is built (`shows_crownfall`, TESTING).

- **The world** (`src/world/crownfall/crownfallmaps.gd`, data only): seven
  kingdoms of plague-stone, gentlest to deepest, each ruler wearing one of
  the Crowned Beholder's seven crowns; only `made` ones are played (Light).
  A map is rows of letters, a brick a letter - the legend is in the header.
  Most maps are `COLS` (32) by up to `ROWS_MOST` (18); a big map is
  `BIG_COLS` (48) by up to `BIG_ROWS_MOST` (28) (the owner: "make the maps
  bigger", "we can even make the map bigger in some"). A kingdom is
  `MAPS_A_KINGDOM` (25) maps in `STRETCHES` (5) of five, every fifth a boss
  in Boss.KINDS's order (`BOSS_SLOTS` names the ones not made yet), the last
  crowned. A map may carry `short`, its name on the side rail (the owner:
  "The Spire", "The Throne"). The story (`STORY`) is told once a character.
- **Drafting maps** (the owner: "dense maps with designs in the bricks"):
  the 25 were drawn by sandbox Python helpers (a grid with rect, frame, disc,
  ring, mirror) and written into MAPS; nothing in the game depends on them.
  **No two share a shape** (the owner: "we need more variety in maps we
  cannot reuse any"): twelve that were a full wall of bricks, or towers
  either side of a hall, were redrawn - a slime mound, three trees, a great
  key, a stone circle, a turtle, four market stalls, one tower with drifting
  platforms, a round vault door, a bell under storm clouds, a hall in a
  thicket's heart, three steaming baths, a diamond maze. Guards (`D`) were
  placed by rule: at a core's corners, beside each key, in each gold hoard,
  at the corners under a boss's hall, and beside a map's prizes.
- **The play** (`crownfallrun.gd`, a Node2D drawn in code at 1280 x 720 in
  the screen's SubViewport): stone, iron, TNT, bonus and land bricks, six
  bonuses (BONUS_ORDER, a capsule every `BONUS_EVERY` (30) bricks, at most
  `CAPS_MOST` (3) falling), tracers, the HUD, the side panels, plus:
  **mirrors** never break and bend the ball `MIRROR_BEND` (22) degrees, one
  way on even cells and the other on odd (drawn a deeper blue, the owner's
  "pop immediately"); **blight** grows back every `BLIGHT_EVERY` (9 s) into
  an empty cell the map once held (`footprint`), and with no room corrupts a
  land brick beside it into **plague**-stone (`CORRUPT_CHANCE`, two hits);
  the **core** is one brick over every H cell, and shattered sends a
  shockwave - a hit on every brick within `CORE_BLAST` (130 px) - and a
  bonus always falls (the owner: "a high-value weak point when
  breached"); no ball runs flat (`steady()`). Big maps set `cols`, `cw`, `ch` and `gap` per map (48
  across: 20 by 10 px) and draw each brick scaled from the 30 x 15 drawing
  (`draw_set_transform`). The ball finds bricks by cell (`cells`,
  `_bricks_near()` - the nine round it), never the whole map.
- **The elements mixed** (the owner: "we can mix elements in bricks"): the
  ball carries the land it last broke (`b["el"]`, drawn on the ball and in
  "THE BALL" panel); breaking another land sets the two off
  (`reaction_of()`, `REACTIONS`): fire+ice **steam** (two hits round it),
  fire+wind **firestorm** (`FIRESTORM_REACH` (5) cells each way along the
  row burn), ice+water **glacier**
  (round it frozen: a frozen brick breaks at a touch and its frozen
  neighbours shatter after), water+wind **storm** (`STORM_JUMPS` bolts),
  earth+fire **magma** (drips down the column), ice+wind **blizzard**
  (shards up it), light+dark **eclipse** (the `ECLIPSE_MOST` (16) bricks
  of the land most left nearest it take a hit); any other two clash (a
  spark). A **mixed brick** (`1`-`7`) is two lands already and goes off when
  the ball or a reaction breaks it - never a burn, a drip, a shatter or TNT
  - `REACT_DEPTH` (2) deep at most. Fire spreads to the fire touching it
  `FIRE_SPREAD` (3) steps from where it caught (`spark`). Words at most
  every `REACT_WORD_GAP`.
- **Measured before it was tamed** (zz/crownbench.gd, the video's bot
  playing each map headless, lives endless): a firestorm burning the whole
  row, every brick it burnt going off, a 48-wide band of fire burning down
  whole and an eclipse on every brick of a land took 90% of The Mixing Well
  in under six seconds and The Last Wall in nine. After: the Well in about
  1.5 to 3 minutes. A plain 32 x 18 map takes the bot 3 to 7 minutes.
- **The side lanes** (the owner: "a small gap on the left and right of the
  maps use unbreakable brick"): `SIDE_GAP` (32 px) of open floor between
  each wall and the bricks - the field is `FIELD_X`, `FIELD_W` (896), every
  map a touch narrower, so no design loses a column - and an iron rail
  (`rails`, in `bricks` but off the grid, found by `_bricks_near()`) down
  the field's side from the arena's top to the foot of its rows, open at
  two gates `GATE_H` tall (`_make_rails()`, `gates()`). A ball in a lane
  comes back down unless it goes through a gate.
- **The Guard** (`D`; the owner: "bricks that protect for defense"): two
  hits; while it stands, the eight bricks touching it take no harm - any
  blow, reaction, shockwave or burn glances off (`_guarded()`, `warded`
  flash) - and a soft blue frame marks them. A Guard is never guarded. The
  last bricks' pull counts only bricks that can be hurt now.
- **Bricks that change** (the owner: "changing brick types has to be
  hard"): **crystal** splits the ball; **bumper** kicks it `BUMPER_KICK`
  faster, never breaks; **portals** pair in reading order and send the ball
  out of the other; **keys** open every **lock** when the last breaks;
  **gold** pays score; **runes** break only while lit (`RUNE_LIT` of every
  `RUNE_CYCLE`); a **shell** hardens into stone instead of breaking; a
  **prism** turns through the lands every `PRISM_EVERY`; a **mimic** becomes
  what broke beside it; **drifters** (`<`) slide along their row into the
  room beside them (`movers`, off the grid). The last `PULL_BELOW` (6)
  bricks of a map with no boss call a rising ball, `PULL_TURN` degrees a
  second, and glow.
- **The bosses** (`crownfallboss.gd`, a RefCounted the run makes on a map
  with `boss`, drawn in the run's `_draw()`; the owner: "more bosses for
  other maps"): the kingdom's own monster from its art (`sprite_of()`,
  recoloured by EnemyPortraits' gates; no crown drawn over it - "no need for
  crown above slime"), in its hall (the R cells). **Its health is its
  field** since 0.166.5 ("A Crownfall boss is the field", below; it was an
  `HP` table, made tough when the owner said "bosses die to fast we really
  need to buff up bosses", "hitting with a ball does a bit more damage"): a
  ball strikes for `BALL_HIT` (3), a laser for 1; splits count damage
  (`SPLIT_EVERY` 15, `RULER_SPLIT_EVERY` 18). A ball touching a boss counts
  once a `BOSS_HIT_GAP` (0.2 s) and goes off it the way it came: before, a
  ball landing on a boss's head was sent down into it and struck every
  sub-step, which is why bosses fell in seconds. **The
  Slime King** walks and throws (a hit stuns the paddle `STUN_SECONDS`),
  splits every `SPLIT_EVERY` hits, his young planting blight. **The
  Sprite** darts about the hall, blinks every `BLINK_EVERY`, throws sparks
  in pairs. **The Sniper** marks the paddle's column, `AIM_SECONDS`, then a
  beam stuns a paddle still under it. **The Bush Mage** keeps `WARDS` (4)
  orbiting wards that throw the ball back and grow back in `WARD_BACK`, and
  rebuilds the `REBUILD_COUNT` broken cells nearest his hall in stone every
  `REBUILD_EVERY`. **The Dawn Warden** (crowned, 50) splits under two
  thirds and snipes under one. Down: "<NAME> IS DEFEATED!" or "THE CROWN
  FALLS!", and the walls crumble from the hall outward (no score).
- **Words never land on words** (the owner, of the sketch: "SHIELD and
  3 BALLS! stack right on top of each other"): `_say()` keeps a word inside
  the arena and moves it up past every word it would touch.
- **The kingdom map** (`State.KINGDOMS`): the seven crests on an arc, each
  glowing its land; the picked kingdom's 25 maps in five rows of five, a
  boss's node horned and the citadel's crowned; any map up to the next to
  clear may be started (`can_start_at()`). Under it the map's line, the
  kingdom's trick and `map_hint` ("Enter / Space: enter Sundial · Esc:
  leave"). In play the right rail is the stretch's five, the boss's always
  shown (the owner: "adding the 5th node").
- **The screen** (`crownfallscreen.gd`): Leave in the top bar, Start on the
  kingdom map, the results with Again and Leave. Mouse, keys and a finger
  as the sketch; Escape asks to leave (twice in a run).
- **Gold, three runs a day, how far you got** (the API's minigames/,
  `CROWNFALL_MAP_GOLD`: 250 rising 15 a map, the bosses 1,000, 1,200,
  1,500, 1,800 and the crown's 4,000 - 17,950 a kingdom): Go asks for a run
  and is handed `pays` and `progress` (maps cleared in order, kept in
  minigame_bests); Leave or Again finishes it with `from` and `cleared`,
  held to 40 s a map since the Go. The server never lets a run start past
  the next map to clear.
- **Two engine traps found by the suite (M3)**: a drifter's rect was set
  through a cast (`(k["rect"] as Rect2).position.x = ...`), which writes a
  copy - drifters never moved; and `_load()`'s letter was a local `ch`,
  hiding the member brick height.
- `_test_crownfall()` (testrunner_12): the maps' letters and sizes, the
  bosses' order, every map built (inside the arena, portals paired, boss and
  hall), a big map's bricks found by the ball, the kingdom map, a map built
  from its rows, a mirror's bend, stone and earth and TNT, the blight
  growing back and corrupting, the core and its shockwave, every reaction
  and its reach, a mixed brick, fire's spread, the new bricks, drifters, the
  pull, the lanes and their gates, the Guard, a boss's toughness, a life, a
  map cleared and the next, the last life, each boss, three words at once
  by the right wall, the screen and the card. Twenty-three sabotages
  caught, one a check each. `_test_every_minigame_is_open()` counts only
  the TESTING tags a player can see. The server's half is the API's MG-17.

### Crownfall: the Kingdom of Wind (0.163.0)

The owner: "im pretty sure we can make the next set of maps bigger bosses
can do different things maybe whirlwind throws balls diff directions", then
"ok resume" to the plan. Wind is `made` in KINGDOMS and is maps 26-50 of MAPS
(the run carries on from Light's citadel into it); each kingdom's five
bosses are `Boss.KINDS_OF[kingdom]`.

- **25 maps, none a Light map's shape**, ten big (48 x 28), the last
  stretch all big: a windmill, kites, cloud islands, a weathervane, a nest,
  a whirlpool, a sky bridge, feathers, balloons, a storm's eye, a glider, a
  dandelion, chimes, a ship, a crow's nest, a tornado, an aerie, lanterns,
  pinwheels, a mage's spire, a thunderhead, a rainbow gate, an airship, a
  storm's rings and a crescent citadel (sandbox maps5.py). The Whirlpool and
  the Eye of the Storm keep a slot straight up the middle to their core and
  its Guards (the owner: "clear sightlines so players don't have to rely
  purely on random rebounds").
- **Gusts**: a map's `"gusts"` ([first row, last row, way]) are bands that
  push a ball in them sideways, `GUST_PUSH` a second, its speed kept
  (`_gusts()`); drawn as a faint band of streaks and chevrons.
- **Whirls** (`W`): never break; throw the ball off any way at all
  (`fling()`, also the vortices').
- **Kites** (`k`): wind bricks bobbing up and down into the room above and
  below, `KITE_REACH` cells (`_make_kites()`, movers with `kite`), a tail of
  bows under each.
- **The kingdom map**: a click on a made kingdom's crest picks its next map
  to clear, or its last once cleared (`kingdom_at()`, `open_map_in()`);
  left and right step along the crests (screen `step_kingdom()`). A crest's
  "crown taken" reads the kingdom's own last map.
- **Wind's bosses** (crownfallboss.gd, from wind art): the **Gale King**
  (220; splits, and his stamp every `GALE_EVERY` knocks every ball within
  `GALE_REACH` sideways - the run's `gale_from()`), the **Whirlwind** (200;
  darts and blinks, and every `WHIRL_EVERY` a vortex wanders the open floor:
  a ball it touches is caught, spun `SPIN_SECONDS` and flung any way -
  `work_balls()`, called from the run's `_boss_step()`), the **Gust Sniper**
  (240; a fan of three shots, five under half health), the **Storm Mage**
  (250; wards and rebuilding, and a wind wall under his hall `WALL_ON` in
  every `WALL_EVERY` that blows a rising ball back down), and the
  **Tempest** (380, crowned; a tornado that never fades, splits under two
  thirds, a second tornado under one third).
- **Gold**: the server's table runs on (Wind a quarter more, 22,475; the
  API's CLAUDE.md, "Crownfall").
- `_test_crownfall_wind()` (testrunner_12): a gust, a whirl's six throws,
  a kite's bob, the crests, and each Wind boss. Nine sabotages caught - the
  first whirl check passed a plain bounce and was made to read six throws.

### Crownfall: the Kingdom of Water (0.164.0)

The owner, of the plan ("A tide that rebuilds what you leave too long"):
"sounds interesting send video" - the first four maps were filmed with the
bot (the tide brought in early) before the rest. Water is `made`, maps
51-75 of MAPS; the run carries on into it from the Tempest's citadel.

- **25 maps, none a Light or Wind map's shape**, ten big: a harbour, an
  anchor, a coral reef, tidepools, a grotto, kelp, jellyfish, a sea
  serpent, a waterfall, a spring, a trident, starfish, a whale, a pearl
  clam, a harpooner's rock, a kraken, seahorses, a dam, a fountain, an
  atoll, a lily pond, a crab, a sunken city, a river delta and a deep
  trench (sandbox maps6.py). Sand is light bricks, so the floor of a map
  breaks at one hit (the first film: a 2-hit seabed and the bot broke
  nothing in twelve seconds).
- **The tide** (`"tide"`: the row it reaches): every `TIDE_EVERY` (30 s)
  it rises from the foot of the rows (`TIDE_RISE`), stands (`TIDE_HIGH`)
  and falls. As it stands, `tide_rebuild()` brings back every cell under
  the mark broken more than `TIDE_WAIT` (20 s) ago as a one-hit water brick
  (`"tide"`, foam on its top), the oldest first, `TIDE_MOST` (12) at most,
  never by a ball, never a core's, Guard's, key's, lock's or bonus's cell
  (`placed`, the kind the map put there; `gone_at`, when it broke). Its
  mark shows in both lanes always; the water tints the bricks it covers.
- **Buoys** (`u`): water bricks that float up into the hole above them, a
  cell each `BUOY_RISE`, only into cells the map held (`_waters()`).
- **Bubbles** (`o`): broken, a bubble rises up the column at
  `BUBBLE_SPEED` and breaks the first brick it meets.
- **Clams** (`Q`): open `CLAM_OPEN` of every `CLAM_CYCLE`; shut, nothing
  hurts them (`_shut()`, which runes share now); open, one hit, and the
  pearl always drops a bonus.
- **Water's bosses** (crownfallboss.gd, from water art; `hittable()` is
  whether a ball or laser can strike the body now): the **Tide King**
  (240; splits, his young turn to water bricks where they land - the run's
  `plant_water()` - and he calls the tide in early every
  `TIDE_CALL_EVERY`), the **Undine** (220; darts, and every `DIVE_EVERY`
  dives where nothing can hit it, then comes up in a splash that throws
  every ball within `SPLASH_REACH` away - `splash_from()`), the
  **Harpooner** (260; a line to the paddle for `AIM_SECONDS`, then the
  harpoon: a paddle still there is hooked - `tug_paddle()`, slowed and
  pulled - and the rope is a wall for `ROPE_SECONDS`), the **Tide Mage**
  (275; a bubble of `BUBBLE_HITS` round him, open `BUBBLE_DOWN` once it
  pops, and he raises bubble bricks - `rebuild_near(..., "bubble")`), and
  the **Leviathan** (420, crowned; a tidal wave every `WAVE_EVERY` that
  warns, crosses the field carrying the balls its way and leaves at most
  `WAVE_BRICKS` water bricks - `wave_brick()`; splits under two thirds,
  dives once at half health).
- **Gold**: Water a quarter more again, 28,060 (the API's CLAUDE.md,
  "Crownfall").
- `_test_crownfall_water()` (testrunner_12): the tide's rules and its
  call, a buoy, a bubble, a clam, the way on from the Tempest, and each
  Water boss. Seventeen sabotages caught - the tide ignoring its wait
  passed at first (its cap was full of older cells), so a second tide is
  checked too.

### Crownfall's frame, made over (0.165.0)

The owner: "can you make the ui look even better like the area outside like
score and all the other stuff", then "yes it looks great" to the before and
after pictures (sandbox zz/crownui). Drawing only - nothing about play:

- **Every panel** (`_panel(r, tint)`): a shadow, a body lit from above, the
  bronze edge, a fine inner line in the kingdom's colour and gold diamonds at
  its corners like the arena's; headings sit on a fading rule with a gem
  (`_divider()`).
- **The top bar** (`_draw_hud()`): the kingdom's crest (`_crest()`) and its
  colour washing along the bar; the map's name, and "A guardian / The
  citadel  ·  Map n of 25  ·  kingdom" under it; the score in gold, rolling up
  to the real one (`shown_score`) with the last gain popping off it
  (`score_pops`, one at a time); the coin bouncing when the run's gold rises
  (`_gold_bounce`); the combo as five flame segments to the next step of the
  multiplier, a flicker over the last lit; the multiplier in a hexagon badge
  that pulses as it rises (`_mult_pop`); the lives as hearts, one cracking in
  two when lost (`_heart_crack`). All of it is moved by `_frame_life()`, from
  `_effects()`.
- **The left panel**: each bonus on is a card with its time a ring round its
  icon and the seconds under its name, blinking in its last two; THE BALL is
  an orb in the land it carries and lists what it would set off next (+ wind
  STORM, + ice GLACIER - `reaction_of()`, so the list is the reactions' own);
  CAN FALL as tiles.
- **The right panel**: the ring in the kingdom's colour (red with the boss's
  name and health on a boss's map), ticks, a glow and a bright head; the
  ladder's path lit gold between maps cleared, the one now pulsing, the
  citadel's node crowned; the best combo in a box of its own.
- **The kingdom's air** (`_draw_air()`, behind the bricks): motes rising in
  Light, streaks in Wind, small bubbles in Water - faint and small, so none
  is taken for a ball.

### Crownfall: five more bonuses (the same 0.165.0)

The owner: "we also need more kinds of power ups magnet was always a good
one split balls elemental balls", and of the plan, on the Elemental
capsules: "giving each capsule a crisp elemental icon + color tint (matching
your THE BALL orb colors and brick runes)". In `BONUS` and the turn
(`BONUS_ORDER`, the Elemental Ball twice in it); `CAN_FALL` is each kind once
for the panel (a grid four wide now).

- **Magnet** (12 s): a ball landing on the paddle sticks where it landed
  (`stuck`, its offset), rides the paddle and goes at a click or Space - the
  screen now calls `launch()` in PLAY too, which lets held balls go
  (`_unstick()`) - or by itself after `MAGNET_HOLD`, off that spot as a
  bounce would. A purple field shows on the paddle.
- **Split** (10 s): every brick a ball breaks splits it in two,
  `SPLIT_TURN` apart, `MOST_BALLS` at most (`_ball_breaks()`).
- **Big Ball** (8 s): `ball_r()` is `BIG_SIZE` times `BALL_R` - `_move()`
  and the drawing read it - and the bricks round what it strikes take a hit.
- **Extra Life**: every `LIFE_EVERY`-th bonus in place of the turn's, up to
  `LIVES_MOST`; the bar draws a heart for each.
- **Elemental Ball** (12 s): the capsule falls in one land (`land`, the
  seven in turn), in that land's colour with that land's brick mark
  (`_draw_land_mark()`) - "Fire Orb", "Ice Orb"... once taken
  (`bonus_name()`), so it is never confused with the Fireball. While it
  lasts the ball keeps its land (`element()`, `ball_land`; `_charge()`), so
  every other land's brick sets off their reaction, and the land's own
  way: fire sets the bricks beside what it breaks burning, water splashes
  them, ice freezes what it hits (the next touch breaks it), wind curves
  the ball toward the nearest brick (`_wind_ball()`, `WIND_TURN`), earth
  hits twice as hard (bosses too), light goes through Guards' shields and
  finds runes lit and clams open, dark doubles the score (`_multiplier()`).
- The bonus cards shrink when many are on, so they always fit above THE
  BALL.
- `_test_crownfall_powerups()` (testrunner_12): each of them, each land.
  Fifteen sabotages caught - two only after the checks were sharpened
  (a fire burn hidden by the steam's own blast; a fresh ball from x3
  Balls, carrying nothing, still taking the Orb's land).

### Crownfall: the Kingdom of Ice (the same 0.165.0)

The owner: "looks good lets do then build the new maps make them bigger and
have bricks that take more then 1 hit". Ice is `made`, maps 76-100; the run
carries on into it from the Leviathan's deep.

- **25 maps, every one big** (48 x 28), most bricks more than one hit: a
  snowflake, igloos, a frozen lake, pines, the Frost King's hollow, a
  mammoth, penguins, a snow globe, crystal spires, an icefall, the aurora, a
  polar bear, a sled run, a narwhal, a ridge, a snowman, a glacier, ice
  fishing, an owl, a sanctum, a snow fort, a yeti, a peak, an ice palace and
  the Glacier Throne (sandbox maps7.py).
- **Frost** (`F`, a map's `"frost"` rows, the Frost King's young, the Frost
  Mage): a coat on a brick (`frost`) that one hit knocks off before the brick
  can be hurt (`_damage()`); a blow of 99 (fire, a frozen brick's touch) goes
  through it.
- **Packed ice** (`P`): three hits, cracking. **Snowdrifts** (`s`): two hits,
  and a ball that strikes one keeps `DRIFT_KEEP` of its speed a moment.
- **Icicles** (`V`): hung under a brick; when that brick breaks
  (`drop_icicle()`) they fall at `ICICLE_SPEED` and strike the first brick
  below for `ICICLE_HIT`, or stun the paddle (`_icicles()`).
- **Slick ice** (a map's `"slick"` rows): a ball in them runs `SLICK_SPEED`
  times as fast (`on_slick()`).
- **Ice's bosses**: the **Frost King** (260; splits, his young frost-coat
  the bricks they land on - `frost_at()` - and his breath every
  `BREATH_EVERY` slows the balls near him, `chill_from()`), the **Snow
  Sprite** (240; darts, and every `ICICLE_EVERY` hangs an icicle under a
  brick near it - `hang_icicle()`, the lowest brick with room under it -
  which falls after `ICICLE_HANG`), the **Ice Sniper** (280; marks the
  paddle like the Sniper, and his lance ices it - `ice_paddle()`: it slides,
  slow to start and slow to stop), the **Frost Mage** (300; wards, rebuilds
  in frost - `rebuild_near(..., "frost")` - and raises packed ice under his
  gate every `ICE_WALL_EVERY`, `ice_wall()`), and the **Glacier Lord** (460,
  crowned; an avalanche every `AVALANCHE_EVERY` pours snowdrifts down a band
  of columns - `avalanche()` - and he splits under two thirds).
- The bar draws at most `LIVES_MOST` hearts (a picture scene's 99 lives drew
  99).
- **Gold**: Ice a quarter more again, 35,060 - a whole run from the first map
  is past the day's allowance now (the API's CLAUDE.md, "Crownfall").
- `_test_crownfall_ice()` (testrunner_12). Seventeen sabotages caught -
  four only after the checks were sharpened (a fire blow 99 to 98 broke the
  brick all the same; a wall on a row narrower than its cap; the breath
  aimed at the wrong file; the young's frost checked through the hook, not
  their landing).

### Crownfall: the Kingdom of Earth (the same 0.165.0)

The owner: "next area", then "sounds good" to the plan. Earth is `made`,
maps 101-125; the run carries on into it from the Glacier Throne. Its
trick: "Break a pillar's foot and all above it falls."

- **25 maps, every one big** (48 x 28): a canyon of hoodoos, a quarry,
  Stonehenge, a mine, the Stone King's hollow, hoodoos, dunes, cliff
  dwellings, a geode, the badlands, terraces, a pyramid, a colossus, a
  sinkhole, a mesa, a fossil bed, temple ruins, mole tunnels, a boulder
  field, a grotto, an aqueduct, a great wall, a gold seam, a mountain pass
  and the Mountain Throne (sandbox maps8.py). The map writer keeps `A`, `E`
  and `b` out of the Guards (`KEEP`): a Guard in a pillar or half a boulder
  would break the shape.
- **Pillars**: a **foot** (`A`, two hits, red clay with a mark; the first hit
  cracks it and the crack glows) under **pillar stone** (`E`, two hits).
  Break the foot (`_damage()` -> `topple()`) and every brick stacked on it
  up to the first gap lets go (`_let_go()`): off the grid, counted broken,
  `TOPPLE_SCORE` a block, and falling as **rubble** at `RUBBLE_SPEED` that
  strikes the first brick below for `RUBBLE_HIT` (`_earth()`). A core, a
  key, a lock or a Guard stops the topple (`TOPPLE_KEEP`), as iron does.
- **Boulders** (`b`): two `b` side by side are one brick over both cells
  (`cells`, its rect the two merged), four hits, cracking; drawn at its own
  size, not scaled from the standard brick. A lone `b` is a one-cell boulder.
- **Ore** (`g`): three hits, `SCORE["ore"]` (500) and a shower of gold - score,
  not gold: the run's gold is the server's table, a map at a time.
- **Sand** (`n`): one hit; every `SAND_STEP` a sand brick with an empty cell
  under it (on the map's rows, not the hall, no ball there) drops into it,
  the lowest first (`_settle()`). It does not mark the footprint as it falls
  (a trail of backdrop down the column was what that drew).
- **Tremors**: on an earth map (`tremors`, from the kingdom's land) every
  `TREMOR_EVERY` (30 s, playing) the ground rumbles for `TREMOR_WARN` (the
  arena shakes, "THE GROUND RUMBLES..."), then `tremor_now(false)`: every
  pillar on a cracked foot falls and every ball is turned up to
  `TREMOR_TURN` degrees, its speed kept.
- **Earth's bosses**: the **Stone King** (280; splits, his young pile sand
  where they land on nothing - `pile_sand()` - and every `STOMP_EVERY` he
  stomps: `tremor_now(false)`), the **Dust Sprite** (260; darts, and every
  `DUST_EVERY` kicks up `DUST_MOST` sand into the broken cells nearest it -
  `rebuild_near(..., "sand")`), the **Rock Sniper** (300; marks the paddle
  like the Sniper, and his shot weighs it down - `weigh_paddle()`: `heavy`,
  the paddle at `HEAVY_SHARE` of its pace, rocks drawn on it), the **Earth
  Mage** (the bush mage's own art - there is no earth bush mage; 325; wards,
  rebuilds in stone, and every `PILLAR_EVERY` raises a pillar in a column
  under his hall - `raise_pillar()`: a foot on the lowest empty cell with
  something under it, stones above, `PILLAR_TALL` at most), and the
  **Mountain Lord** (500, crowned; every `QUAKE_EVERY` a quake -
  `tremor_now(true)`, every pillar down - and boulders, three hits, dropped
  into the empty pairs of cells the map held in a band of `ROCKFALL_WIDE`
  columns, `rockfall()`, `ROCKFALL_MOST` at most; he splits under two
  thirds, quakes faster under one).
- **Gold**: Earth a quarter more again, 43,885; a whole run from the first
  map is 147,430, past the day's allowance (the API's CLAUDE.md,
  "Crownfall").
- `_test_crownfall_earth()` (testrunner_12). Twenty-five sabotages caught -
  one only after the check was sharpened (the topple's own score taken out
  was hidden by the blocks' scores; it is now pinned to the point).

### Crownfall: the Kingdom of Fire (the same 0.165.0)

The owner: "awesome onto the next area", then "sounds good" to the plan.
Fire is `made`, maps 126-150; the run carries on into it from the Mountain
Throne. Its trick: "TNT that chains, and fire that spreads."

- **25 maps, every one big**: an ember gate, a forge, kilns, a powder mill,
  the Fire King's hearth, a lava lake, a burning wood, a phoenix, a dragon's
  hoard, a brazier, a volcano, a fire temple, fireworks, a magma hall, the
  crags, a bonfire, a salamander, lava falls, ash wastes, a crucible, siege
  works, a fire dragon, an obsidian spire, a caldera and the Inferno Throne
  (sandbox maps9.py; `z` and `J` kept out of the Guards too). Pools are
  mostly fire bricks with lava in streaks (`lava_pool()`'s `molten`): a lake
  all of lava would cool into a wall of basalt.
- **Wood** (`h`): two hits from a ball. Fire catches it - a blast
  (`_explode()`), a Fireball or a fire Elemental Ball (`_damage()`), wood or
  a fuse burnt out beside it, lava broken beside it - and it burns
  `WOOD_BURN`, then breaks and lights what touches it (`_catch_round()`:
  wood, fuses, TNT, kegs - `CATCHES`).
- **`_burns()` takes only what was burning as the tick began**: what
  catches in a tick burns from the next, so a chain goes a link at a time
  whatever the order of `bricks` (it could run a whole frame of wood at once
  before).
- **Fuses** (`z`): a blow under 99 lights one rather than breaks it
  (`FUSE_STEP`); burnt out, it lights what touches it - the spark runs down
  the line to the TNT or keg at its end.
- **Powder kegs** (`J`): two hits; `_explode(mid, KEG_BLAST)` - 150 px, the
  TNT and kegs in it set off, wood caught, the rest two hits.
- **Obsidian** (`q`): four hits. **Lava** (`r`): one hit while hot; while
  playing its `cool` runs down `LAVA_COOL` (20 s) and it turns to **basalt**
  (three hits). Drawn molten under a crust, greying as it cools.
- **Eruptions**: on a fire map (`eruptions`) every `ERUPT_EVERY` (30 s,
  playing) "THE VOLCANO RUMBLES..." for `ERUPT_WARN`, then `erupt_now()`:
  `ERUPT_BOMBS` lava bombs across the field from the arena's top
  (`lava_bomb()`). A bomb that meets a brick sets as lava in the cell it
  came from (`_set_lava()`: empty, on the grid, not the hall, no ball);
  past the bricks, one on the paddle stuns it `BOMB_STUN`.
- **Fire's bosses**: the **Fire King** (300; the earth slime's art in
  fire's colour - `tint`, through `sprite_of(..., recolour_to)`, the element
  recolour every monster variant wears: the game has no fire slime or fire
  bush sniper; splits, his young leave lava where they land on nothing and
  set wood and fuses alight - `lava_at()` - and every `ERUPT_CALL_EVERY` he
  calls an eruption of `ERUPT_CALL_BOMBS`), the **Flame Sprite** (280; darts,
  and every `PATCH_EVERY` sets fire on the floor where the paddle is -
  `fire_patch()`: embers `PATCH_WARN`, then flames `PATCH_LIFE` that stun the
  paddle in them once; drawn over the paddle), the **Fire Sniper** (320, the
  earth sniper in fire's colour; his shot scorches the paddle -
  `scorch_paddle()`: `SCORCH_SHARE` of its width, charred), the **Fire
  Mage** (350; wards, rebuilds in obsidian, and every `METEOR_EVERY` throws
  `METEORS` lava bombs from under his hall), and the **Inferno** (540,
  crowned; an eruption of `INFERNO_BOMBS` every `INFERNO_EVERY`, splits
  under two thirds, faster under one).
- **Gold**: Fire a quarter more again, 54,840; a whole run from the first map
  is 202,270, past the day's allowance (the API's CLAUDE.md, "Crownfall").
- `_test_crownfall_fire()` (testrunner_12). Thirty sabotages caught - one
  only after the check was sharpened (a blast that no longer set off kegs:
  nothing checked a keg set off by another's blast).

### Crownfall: the Kingdom of Dark, the last (the same 0.165.0)

The owner: "awesome next area", then "sounds good" to the plan. Dark is
`made`, maps 151-175; the run carries on into it from the Inferno Throne,
and with it all seven kingdoms are made. Its trick: "Bricks unseen until
your light finds them."

- **25 maps, every one big**: the dark gate, a graveyard, a manor, a bat
  cave, the Shadow King's crypt, a black wood, the night sky, a spider's
  web, the abyss, the Wisp's marsh, a raven, an eclipse, a labyrinth, a
  witch's hut, a bell tower, a ghost ship, a black cat, a mirror hall, a
  chapel, the Void Mage's rift, a nightmare, starfall, a portal ring, the
  black road and the Beholder's citadel (sandbox maps10.py; `t` and `v`
  kept out of the Guards).
- **The dark** (`dark`, from the kingdom's land): `_dark()` gives every
  brick a `seen` (0..1): up quickly where light falls on it, down over
  `SEEN_FADE` where none does. The light is `light_sources()` - each ball
  `LIGHT_BALL` (x`DIM_SHARE` while the Wisp has it, x1.6 for a light
  Elemental Ball) and the paddle `LIGHT_PADDLE` (none in the Beholder's
  eclipse), all x`NIGHT_SHARE` at nightfall - and the lanterns, kept on each
  brick as `lamp` (the distance to the nearest one lit, worked out once and
  forgotten when a lantern is lit or snuffed - `_relamp()`), within
  `lamp_reach()`. Drawn: the arena dimmed (`_draw_dark()`), a glow round each
  light, and over each brick a shroud for what is not seen, leaving a
  `GHOST` of it; a Guard's glow shows only as much as its Guard.
- **Lanterns** (`t`): one hit; broken, `light_lantern()` - its light for good
  (`lanterns`). **Shadow bricks** (`m`): two hits; one hurt heals a hit every
  `SHADOW_HEAL` it is unseen (playing). **Void wells** (`v`): three hits; a
  ball within `VOID_REACH` turns toward one, `VOID_TURN` degrees a second, its
  speed kept (`_voids()`, the `voids` list).
- **Nightfall**: on a dark map every `NIGHT_EVERY` (playing) "THE DARK
  DEEPENS..." for `NIGHT_WARN`, then every light at `NIGHT_SHARE` for
  `NIGHT_SECONDS`.
- **Dark's bosses**: the **Shadow King** (320; splits, his young turn the
  bricks they land on to shadow - `shade_at()`, never a core, Guard, key,
  lock, lantern or void, `DARK_KEEP` - and every `SNUFF_EVERY` he snuffs the
  last lantern lit, `snuff()`), the **Wisp** (300; darts, and every
  `DIM_EVERY` steals the balls' light, `dim_balls()` -> `light_stolen`), the
  **Shade Sniper** (340; his shot hexes the paddle - `hex_paddle()`: it goes
  to the other side of the arena from where it is sent), the **Void Mage**
  (375; wards, rebuilds in shadow, and every `VOID_EVERY` opens a void well
  in the broken cell nearest the field below his hall, `open_void()`), and
  the **Crowned Beholder** (640, the "boss" art, the seventh crown; his
  **gaze** every `GAZE_EVERY` - a line `GAZE_WARN` from where he stands,
  then a beam that follows the paddle at `GAZE_SPEED` for `GAZE_SECONDS`,
  stunning it once; under two thirds he splits, under one an **eclipse**
  every `ECLIPSE_EVERY`, `eclipse_now()` -> `blackout`: only the balls give
  light).
- **The end**: `final_map()` - the last map of all with every kingdom made.
  His fall says "THE LAST CROWN FALLS!" and "Every land is healed.", the run
  is over, and the screen's result reads "The seventh crown is yours - every
  land is healed" (crownfallscreen.gd `_show_results()`).
- **Gold**: Dark a quarter more again, 68,540; a whole run from the first map
  is 270,810, past the day's allowance (the API's CLAUDE.md, "Crownfall").
- `_test_crownfall_dark()` (testrunner_12). Twenty-nine sabotages caught,
  every one the first time.

### Crownfall on a phone: a slider and a tap (0.166.0)

The owner: "for mobile i was thinking about using a slider to control the
movement maybe just tap on the screen to fire bullets or magnet", "we can
put on the left of the screen", and of the aim's tracer "it sways left and
right to fast" and "the tracer is too fast also". Pictured before building.

- **The slider** (crownfallscreen.gd `_finger_input()`): in a run a finger
  that lands left of the field (the left panel, or the dark edge past it) is
  `_slider_finger`, and moves the paddle `SLIDER_GAIN` (3) times as far as
  it slides, wherever it goes after, held to the arena. A second thumb there
  takes nothing while it is held. Before and after a run the old rule
  stands: the first finger, lifted without moving `TAP_SLACK`, is a tap.
- **Drawn at the left panel's foot** where CAN FALL is on a computer
  (crownfallrun.gd `_draw_slider()`, while `touch_slider`, which the
  screen's `paint()` sets from `on_touch`): MOVE, a sunken pad with gold
  corners, a ruler, the paddle in small riding it where the paddle is (the
  ball on it while it waits), arrows each side, and "TAP THE FIELD /
  launch · fire · let go" under it.
- **Any other finger is a tap there and then** (`run.tap()`): a launch, a
  ball the Magnet holds let go, and once the ball is flying the Laser's
  volley (`_fire_lasers()`) at most one every `LASER_EVERY`. On a phone the
  Laser never fires by itself (`_lasers()`); on a computer it does, as
  before. A finger on the field moves nothing. The waiting ball says "Tap
  the field to launch".
- **Slower**: `AIM_SWAY_SPEED` 1.6 -> 0.8; a tracer's streaks run at
  `TRACER_SPEED` (500 px a second; they were 1,500), one every
  `TRACER_SPACING` (170).
- `_test_crownfall_on_a_phone()` (testrunner_12). Fourteen sabotages
  caught, one (the launching tap firing too) after a check was added.

### Crownfall draws less (0.166.1)

The owner: "fireball and multiball make the map lag and the last few bricks
are hard to destroy", "the layer of effects made it lag", and "had a brick
travel up all the steel wall". Measured first (zz/crownlag.gd, every
kingdom): every brick was drawn again every frame - 4 to 13 ms of a 16.7 ms
frame in the container, the frost, ice and dark coats inside that loop; the
floor's layers were 1 to 2 ms; a Fireball with six balls held the sparks at
their 900 cap (about 4 ms to draw) and doubled the step.

- **The bricks draw once** (crownfallrun.gd, THE BRICKS DRAW ONCE). Each
  brick is a Node2D of its own in `brick_layer`, made by `sync_bricks()`
  (every `_process()`), drawn by `_paint_brick()` and drawn again only when
  `_brick_look()` - one number from its hp, most, land, frozen, frost, the
  dark's `seen` - changes, or at once when struck (`flash`). -1 is "draw
  every time it is looked at": burning, warded, glowing, and every kind not
  in `STILL_KINDS` (their pictures move with `t`). Half the bricks are
  looked at each frame (`half`), so the moving kinds draw at 30 a second;
  drifters, kites and buoys are put in place every frame. Broken ones are
  hidden; a new map's pictures replace the old.
- **The floor is its own layer** (`floor_layer`, `_paint_floor()`, every
  frame): the backdrop, the arena, the building, the tide, the ice, the
  gusts, the rails, the dark. Both layers have `show_behind_parent`, floor
  first, so the run's own `_draw()` is everything from the guards up, as
  before. The helpers both draw with (the floor's, `_draw_brick_in()`,
  `_draw_frozen()`, `_draw_frost_coat()`, `_draw_half_shell()`, `_text()`)
  call `_cv.draw_*`: `_cv` is the picture being drawn, the run itself
  otherwise. **A new helper used in those pictures draws on `_cv` too.**
- **The shake** (`_jolt`) is worked out in `_process()` from its own
  `_jolt_rng` (it took the game's `rng` in `_draw()`), and moves
  `brick_layer` rather than redrawing it.
- **Sparks**: `PARTS_MOST` (350) kept, the oldest let go once a frame in
  `_effects()` (it was 900, cut on every burst); with the air half full a
  burst throws a third as many.
- **Measured after**, the whole drawing a frame (own + floor + bricks +
  sync), container: map 17 (1,344 bricks) 18.6 -> 5.6 ms, water 55 13.1 ->
  4.0, ice 95 19.4 -> 4.2, fire 145 11.8 -> 5.1, dark 155 21.1 -> 6.2; six
  balls on fire 21.7 -> about 10 (step and drawing). Pictures of ten maps
  before and after: the same, pixel for pixel (two pixels apart on one).
- **The last few** (`last_few()`, `seeking()`): `LAST_FEW` (5) or fewer
  left on a map (not a boss's), they glow gold and "THE LAST FEW" says so
  once; every ball bends toward the nearest, `LAST_TURN` (50) degrees a
  second, through the Wind orb's `_wind_ball()`. With none broken for
  `STUCK_SECONDS` (12, `_since_break`) the balls bend too.
- **A buoy floats `BUOY_MOST` (2) cells at most** (`risen`): one beside an
  iron column climbed it all.
- **Not changed**: the ball's speed (the owner was asked whether "faster"
  meant the ball too; no answer yet).
- `_test_crownfall_draws_less()` (testrunner_12); the brick look sabotaged
  (always redraw) fails two checks.

### Crownfall can always be cleared (0.166.2)

The owner, of Gilded Gate: "i have no way to break this", "the final ball
keeps bouncing into the ice and shield so we need to rethink the logic",
and "my computer is running a little hard playing this i can tell because
my fan kicks up". Gilded Gate's four Guards each stand in the middle of
their own nine: every side a brick they shield, so no ball could hit them
and no blow could hurt their bricks - only a light ball got through.

- **A Guard shut in** (crownfallrun.gd, A GUARD SHUT IN): which cells a
  ball can get to is a flood from under the rows through the empty cells,
  the band above the rows, the lanes and their gates (`_refresh_reach()`,
  `_open`, worked out again only when the grid changes - `_grid_ver` is
  bumped wherever a brick is set or moves). `_guarded()` counts only a
  Guard a ball can get to (`_open_guard()`); a blow on a brick shielded
  only by shut-in Guards goes through to the Guard (`_shut_guard()`), a
  blue zap from the brick to it.
- **The shield cracks** (`GUARD_GLANCES`, 3): every third blow that
  glances off a Guard a ball can reach deals the Guard a hit of its own.
- **The balls aim at what breaks** (`_seek_targets()`, `_can_hit()`): the
  last few's glow, their pull and the stuck balls' search aim only at
  bricks a ball can get to and a blow can break now - Guards first, never
  a shielded brick, a dark rune, a shut clam or iron.
- **The walls crumble** (`_walls_crumble()`): while the balls seek and not
  one brick left can be reached and hurt (looked at every `CRUMBLE_LOOK`),
  after `CRUMBLE_AFTER` (2 s) every brick left that counts breaks.
- **Drawn lighter**: the still bricks are one picture (`brick_cache`, a
  SubViewport shown by `brick_pic` with premultiplied alpha), drawn again
  only on a frame one of them changes; a brick drawn every look (struck,
  burning, shielded, glowing, a moving kind, every brick on a dark map)
  shows its twin in `brick_live` over it. The stone the bricks are set in
  and the arena's frame are `building_layer`, drawn once a map
  (`_building_key`) and moved with the shake; the tide, ice, gusts, rails
  and dark are `floor_top`, every frame. The Guards' list is kept, not
  filtered every frame. And the town is not drawn under Crownfall's screen
  (crownfallscreen.gd `cover()` / `uncover()`); it goes on running.
- **Measured** (container, script work a frame avg / worst, draw calls,
  0.166.1 -> 0.166.2): Gilded Gate one ball 4.9 / 42.5 ms, 1,528 draws ->
  3.8 / 7.2, 484; six balls on fire 7.6 / 33.7, 1,364 -> 6.2 / 15.4, 984;
  Plague Garden (1,342 bricks) six on fire 13.4 / 31.0, 2,213 -> 10.4 /
  22.7, 1,802; Coral Reef's tide 8.1 / 16.9, 2,297 -> 6.6 / 14.1, 1,053;
  the Tide King's Grotto 10.3 / 25.4, 1,783 -> 7.8 / 16.8, 1,294; the last
  few seeking 5.2 / 49.2 -> 4.5 / 15.8. Pictures of eleven maps before and
  after: a handful of pixels apart.
- `_test_crownfall_never_locked()` (testrunner_12); the ring Guard test
  now leaves its ring open below.

### Crownfall's slider never sticks (0.166.3)

The owner, on his phone: "the move slider is not working out on mobile
... it is working but it is easy for it to stop working". The slider let
go of its thumb only on that thumb's own lift; a lift that never came (the
thumb off the screen's edge, a notification, a system swipe) held it dead,
and every new thumb took nothing. And only a thumb that landed left of the
field moved the paddle: one put down a little to the right was a tap. He
chose both fixes (crownfallscreen.gd, THE CONTROLS):

- **The newest thumb takes the slider**: a finger landing left of the
  field is the slider's whatever was recorded before.
- **Fingers are forgotten** (`_forget_fingers()`): when a run starts
  (`begin()`, `start()`) or ends (`_process()` sees `playing()` turn
  over), on `NOTIFICATION_APPLICATION_FOCUS_OUT`, `..._WM_WINDOW_FOCUS_OUT`
  and `..._APPLICATION_PAUSED`, and when the screen hides.
- **Drag anywhere** (`_field_fingers`): a finger on the field slides the
  paddle `SLIDER_GAIN` times as far, as the slider does. Its tap
  (`run.tap()`): while a ball waits on the paddle (`_ball_waits()`: aiming,
  or held by the Magnet) on its lift, and only if it moved under
  `TAP_SLACK` - sliding to place the paddle never launches; while a ball
  flies at its press, at once (the Laser's volley), and the same finger may
  slide. One thumb slides while another taps.
- `_test_crownfall_slider_never_sticks()` (testrunner_12); the phone test's
  field finger now launches on its lift.

### Each finger moves by its own step (0.166.4)

The owner, on his phone in the browser: "slider is fine but when i tap to
fire on phone slider stops working and forces slider left". The slider
and a field finger moved the paddle by `InputEventScreenDrag.relative`,
and the web build works a drag's relative out against the touch in the
same place of the browser's event, not the same finger: with a second
finger down (a tap to fire), the thumb's step could be the leap from that
finger to the thumb, hundreds of px to the left, and the paddle slammed
against the left wall (crownfallscreen.gd, THE CONTROLS):

- **Its own step**: `_finger_at` keeps every finger's last place on the
  window (set on its press, moved on each drag, gone on its lift and in
  `_forget_fingers()`); a drag moves by its position less that finger's
  own last one. `drag.relative` is never read, and the suite fails if
  `drag.relative.x` is back in the screen.
- **No leaps**: one step past `_most_step()` (a quarter of the field, in
  px on the picture) moves nothing; the place is still kept, so the next
  real step moves from it.
- **The browser's own mouse**: for `TOUCH_QUIET_MS` (800) after a finger
  a mouse move or click is not believed (a browser may send its own click
  after a tap), and the frame's mouse and key-rest branches ask
  `_touching()` - the touch controls on, a finger down, or one just lifted
  - so nothing but a thumb moves the paddle while one is in use.
- The test helper `_cf_slide()` sends a position as a phone does; the
  phone test reaches the left wall in real steps. Checked in
  `_test_crownfall_slider_never_sticks()`, each fix sabotaged in turn.

### The final fireball (the same 0.166.4)

The owner, with a picture of the last gold brick boxed in mirrors: "the
ball is not locking on sharp enough and it becomes to hard to hit that 1
square maybe the final tiles we make the ball turn into a fireball"
(crownfallrun.gd, THE FINAL FIREBALL):

- **In the last few** (`last_few()`: LAST_FEW or fewer left - since
  0.166.5 on a boss's map too, of its health)
  `final_fire` is on, set each step and cleared in `_clear_map()`. Every
  ball in flight goes through every brick - iron, mirrors, bumpers,
  portals, whirls, shut and shielded ones - without bouncing, and breaks
  at a touch whatever can break (`_damage(k, 99, b)`; a final fireball
  passes a Guard's shield and a shut brick as a light ball does, sets no
  wood alight and hardens no shell). Walls, the top and the paddle still
  turn it; a ball lost is a life lost. It is drawn as the Fireball, and
  "FINAL FIREBALL" is said once, where "THE LAST FEW" was. It is its own
  flag, not an entry in `active`: the Fireball's timer and the HUD's
  powers never see it.
- **It locks on**: `_wind_ball()` turns LAST_TURN (220) degrees a second
  in the last few, LAST_TURN_ONE (360) with one or two left, and while
  `final_fire` never a wider turn than half the way to its brick (up to
  LAST_TURN_MOST, 1440) - so it homes in and does not circle, and is
  still seen to travel. Its targets (`_seek_targets()`) are then every
  brick left that breaks, behind mirrors or not. Balls stuck
  STUCK_SECONDS bend STUCK_TURN (50), as before.
- **The walls still crumble, later**: while `final_fire` is on they wait
  FINAL_WAITS (4) times CRUMBLE_AFTER - the fireball should get there
  first; the crumble stays the last resort.
- `_test_crownfall_final_fireball()`: the owner's picture (one brick boxed
  in mirrors and iron, off to one side) breaks inside CRUMBLE_AFTER; a
  final fireball passes a mirror; outside the last few a ball still
  bounces off one; the flag is on only in the last few and off on a new
  map; close by it turns harder than LAST_TURN_ONE. Each sabotaged in turn.

### A Crownfall boss is the field (0.166.5)

The owner: "bosses are too hard to kill we need to think of a solution for
that for crowned", then "how about boss hp is based on number of bricks on
the field instead so when all bricks break boss is dead but hitting the
boss reduces what it takes to win" (crownfallrun.gd, THE BOSS IS THE
FIELD; crownfallboss.gd, HOW MUCH IT TAKES):

- **Its health is the bricks left to break** (`boss_left()`): what counts
  to clear a map (`breakable` less `broken` - not iron, mirrors, bumpers,
  locks, portals or whirls), less what hits on it have taken
  (`boss_struck`): a ball's `BALL_HIT` (3, twice that for earth's), a
  laser's 1. A brick broken takes one. At nought it falls by the old
  defeat (`_boss_falls()`: the words, the rings, its walls crumble,
  5,000), whether the last of it went to a brick or a hit. The `HP` table
  is gone; `boss.most` is the most it has been, and the bar over its hall
  and the side panel's "N to go" read `boss.hp`.
- **Kept with every change**: `breakable` and `broken` have setters that
  call `_boss_field()` (`boss.field()`), so the health is the field's
  whatever broke or built a brick; `_fighting` is on from the map's build
  to `_clear_map()`, so clearing a map never fells a boss.
- **It heals by building**: a brick a boss or its young put down - a
  mage's stone, the Tide Mage's bubbles, ice, sand, water, blight - gives
  it one back, **up to `BOSS_HEALS`** (a quarter) of its start; past that
  what it builds is only in the way (breaking it still takes one), so a
  fight always ends. The Leviathan built 553 bricks in one bot fight.
- **Splits come from hits alone** (`boss.hit()`); the phases (a half, two
  thirds, a third) read this health, so a ruler can pass two thirds by
  bricks alone and split at its next hit.
- **Its last few** (`last_few()`, `to_win()`: LAST_FEW or fewer left to
  win): every ball is a final fireball, and the boss is among what they
  lock on to when it is the nearest. **Cornered** (`boss.cornered`, set
  each step with `final_fire`; `_cornered()`): a dive ends and none
  starts (the Undine's, the Leviathan's), the Tide Mage's bubble pops and
  stays down, and a final fireball breaks a ward without bouncing. The
  walls' crumble still never runs on a boss's map: while it lives a brick
  is left (its health is never more than the bricks), and in its last few
  nothing keeps a fireball off it.
- **Measured** (the container, an auto-paddle, 15 minutes at most, two
  seeds each, zz/crownfield.gd): before, not one of ten fights was won
  (the Slime King ended on 9 and 33 of 180); now the Slime King falls in
  128 and 444 s, the Leviathan in 234 and 566 s, the Dawn Warden in 713 s
  (and stood on 44 of 450 at 15 minutes), the Beholder stood on 55 and
  114 of 697 (142 of 640 before); the Mountain Lord's quakes and boulders
  cost the bot its lives either way.
- `_test_crownfall_boss_is_the_field()` (testrunner_12): every boss
  begins as its field; a brick, a ball's hit and a laser's; healing and
  its cap; splits from hits alone; every brick broken fells it with the
  last; hits and bricks at exactly nought, either taking the last; a
  boss's last few; the Undine and the Tide Mage cornered. Each sabotaged
  in turn. The bosses' own checks read their health off the field.

### Crownfall's tile has a picture (0.168.0)

The owner: "we need a image for crownfall". Its tile on the Minigames card
had always been empty, and so had the Testing Ground's: both point at
inherited scenes (the large light slime on poisonslime.tscn, the skeleton
elite on skeleton.tscn), and `portrait_of()` read the sprite only from the
scene itself, never the one it inherits.

- **`portrait_of()` follows `get_base_scene_state()`** until it finds a
  sprite, so the Testing Ground shows its skeleton.
- **Crownfall's is drawn in code** (he chose it from two pictures,
  crownfall_tile_options.png): `bricks_picture()`, a 44 px wall of the
  seven lands' bricks, light at the top and dark at the foot, three broken
  out, the ball, its trail and the paddle. `PORTRAITS["crownfall"]` holds
  `BRICKS`, which `portrait_of()` answers with it. The colours are
  `LAND_COLOURS`, a copy of crownfallrun.gd's `COLOURS` (not preloaded:
  the card is built when the HUD is), held equal by the suite. No art file.
- `_test_every_minigame_has_a_picture()` (testrunner_13): every tile's
  portrait draws something, Crownfall's is the bricks at the portrait's
  size, its colours are Crownfall's, light at the top and dark at the
  foot. Sabotaged: the base-scene step taken out (the Testing Ground goes
  blank) and a land's colour changed, both red.

### More power in Crownfall, the paddle under the mouse, a table without a freeze (the same 0.186.1)

Lord (a co-owner), after his first games: "For brick breaker u should try to
allow multiple powers simultaneously even doing one level is a chore. And
the pad speed is slow while playing with mouse. For pinball when we first
play it freezes for a bit after we launch the ball and before it enters But
after a few freezes it becomes smooth".
- **MORE POWER, TOGETHER** (crownfallrun.gd): powers could always run
  together (`active`) and seldom did. BONUS_EVERY 15 (was 30); every BONUS
  half as long again (Wide 13, Laser 9, Shield 12, Fireball 9, Slow 9,
  Magnet 18, Split 15, Big Ball 12, the Elemental Ball 18); and one caught
  while it runs ADDS its time, to STACK_MOST (2) times its own (`_take()`).
- **THE PADDLE UNDER THE MOUSE**: crownfallscreen.gd sets the run's
  `by_mouse` (the mouse has it, no key, no finger), and `step()` puts the
  paddle where the mouse is; keys and fingers keep PADDLE_SPEED, and iced,
  heavy and tugged still slow it (hexed still turns it round).
- **A FIRST LAUNCH WITHOUT A FREEZE** (pinballrun.gd): the cover drew the
  table twice from the plunger - its foot only - so the browser readied
  the rest the first time each part came into view. Now
  pinballscreen.gd draws `warm_looks()` (13) looks behind the cover:
  `warm_look(i)` sets the camera WARM_STEP (300) further up the table each,
  pulled back WARM_PULL, with every hidden Node3D shown on the first (73 on
  the table; lights and cameras aside); `warm_done()` hides them again and
  puts the camera on the ball.
- Tests: `_test_more_power_and_a_table_without_a_freeze()` (testrunner_14):
  the stacking, the numbers, the paddle three ways, and a real table built
  in its own world - 13 looks, the camera climbing, every hidden part
  shown, all as it was after. Each broken on purpose and watched go red.

### Crownfall's map screen, neater (0.168.6)

The owner, with a picture of the kingdom map: "we need to improve this
screen"; he chose the whole plan over only fixing what was broken.

- **What was wrong**: the map's words sat in small type under the panel and
  the last line ("Enter / Space ...", at y 714) ran off the foot of the
  screen; Start sat alone in the corner; the seven kingdoms all looked
  alike - none showed which was shown, which were locked, or how far you
  were; the next map to clear barely stood out; the sides were empty.
- **Now** (crownfallrun.gd `_draw_kingdoms()`): the kingdom shown is lifted
  (a wider glow, a ring that breathes); a kingdom not reached
  (`kingdom_locked()`: its first map past the next to clear) is dim with a
  padlock over its gate and "locked"; one in play says "8 / 25"
  (`kingdom_cleared()`); names 18, the line under them 13. The panel
  (`MAP_PANEL` 150, 368, 600 x 286) lost the rows' "1 - 5" and centred its
  grid (`NODE_GAP` 100 x 47); each boss says BOSS (the citadel's CROWN) to
  its right; the next map to clear (`furthest`) has a pulsing gold frame
  and NEXT on its foot. **Each map is a picture of itself** (the owner, the
  same day: "we need to add icons on them of the maps"): a `TILE` (64 x 36)
  with the map drawn a pixel a brick in the bricks' own colours
  (`map_picture()`, `_colour_of()`, kept in `_pictures`), its number - a
  tick once cleared - in a badge at the corner, dimmed until it can be
  played. The letters come from `THUMB_KIND` (what each letter makes, as
  `_load()` reads them), not from `_load()` itself: loading a kingdom's 25
  maps took 593 ms in the container. The suite fails on any letter a map
  uses that `THUMB_KIND` does not know - add a new brick's letter there. A
  tap anywhere on a tile picks it (`pick_at()`).
- **Each crest shows its ruler** ("we need to add icons here now maybe of
  the bosses"): the kingdom's crowned citadel boss (`ruler_of()`: the Dawn
  Warden, the Tempest, the Leviathan, the Glacier Lord, the Mountain Lord,
  the Inferno, the Crowned Beholder) from its own art -
  `EnemyPortraits.picture()`, its element's recolour, the Inferno in fire
  as in its fight - on a Sprite2D over the crest (`crest_art`; a recolour
  is a material, and only a node carries one), at most `CREST_FIT` (50) px,
  a whole multiple of the art where it fits. One looked up a frame
  (`_dress_crests()`, an enemy's scene each). A kingdom not reached shows
  its ruler as a black shadow, its recolour off (the shader paints over a
  tint), under the padlock (`crest_top`, `_padlock()`); a crest with a
  ruler is darker inside so a light one shows on a gold crest. Six of the
  seven share one design, recoloured by land; the Crowned Beholder is its
  own. A build without the art keeps the castle (`ruled_here()`).
- **The picked map's card**: it has a card
  (`MAP_CARD` 780, 368, 350 x 286; `_draw_map_card()`): MAP 9 OF 25 (and
  BOSS), the name at 22, "Pays N gold", its line and the kingdom's trick
  wrapped (`_wrapped()`), and the screen's Start at its foot
  (crownfallscreen.gd `START_BOX` 800, 592, 310 x 48). A map that cannot be
  started says "Clear map N first". The hint line is at y 688, size 14.
- **Opens faster**: crownfallscreen.gd preloaded healerrunscreen.gd for one
  line of words, as the pinball table did (0.168.2); `paid_line()` is its
  own now. The screen's script loaded in 1.27-1.32 s in the container,
  now 1.03-1.13 - the rest is Crownfall's own scripts (crownfallrun.gd,
  its maps, field.gd for the story).

`_test_the_crownfall_map_is_neater()` (testrunner_13: the panel and card on
the screen and apart, Start in the card, every tile and its NEXT in the
panel, the kingdoms' words above it; 8 cleared reads 8 of 25 and the Wind
locked; a map's tile its picture, every letter known; a tap on a tile's
corner; the rulers on the crests, the Wind's a shadow (needs the pack); no
Healer's Run and the same paid line); sabotaged red (Start back in the
corner, the preload back, a letter taken out, a locked ruler's recolour
left on). The Crownfall suite (141 checks with the
standard ones) passes unchanged: its taps go through `kingdom_spot()`,
`map_spot()` and `slot_spot()`, never fixed numbers.

### Crownfall lighter still; leaving never traps (0.168.8)

The owner, stuck on Crownfall's results with "Could not reach the server.
Your gold is waiting: Leave again to take it.": "issue trying to leave the
game"; then, with a readout of Crownfall: "lets make it perfect because my
pc is running hard here too".

**Leaving never traps** (`src/ui/minigames/payanswer.gd`, new; the Healer's
Run, Cut the Cloth, Crownfall and the Beholder's Table's screens). Each
screen called any answer to `/api/minigames/finish` but a payment "Could not
reach the server", and Leave only asked again - so a no that would always
be no (signed out, a run the server will not pay: a 400, 401, 403 or 404)
kept the screen up for good. The server was up when he hit it (/api/status
answered); what it said is not known. Now:
- `PayAnswer.why_not(res)` says what happened: no answer (status 0), signed
  out (401), busy (408, 429), the server's problem (5xx), or "The server
  would not pay this run: <its message>".
- `PayAnswer.refused(res)` - a 4xx but 408 and 429 - is a no for good: the
  screen says "Leave again to go without its gold." After a second failed
  try of any kind the same (`_pay_fails`). Then `_go_without`: `_pay()`
  answers true without asking, Leave goes, and the HUD is told
  `PayAnswer.not_paid_line()` ("Crownfall: this run's gold was not paid.
  ..."). Again goes on too, the run unpaid.
- A run worth nothing (`gold_now()` 0) leaves at once when the pay fails -
  nothing to lose.

**Crownfall's frame**, measured on the Mobile renderer (the sandbox can now:
CLAUDE.md "What a frame's draws are"), Keys of the Keep played by a bot:
**523 draws a frame**, of them the top bar and the side panels 254, the
floor 102 (70 of them the backdrop's twinkling stars), the floor over the
building 27, the run's own drawing in the arena the rest.
- **The bars are a picture** (crownfallrun.gd `panel_cache`, `panel_node`,
  `panel_pic`, `_paint_panels()`): painted at most `PANEL_HZ` (20) a second
  by the clock (`_paint_pictures()`, `_panels_at`), shown as one sprite
  over the run's own drawing - the last child, not behind it, as the bars
  were drawn last in `_draw()`, with the premultiplied material the brick
  picture uses. Their pulses and glints move at that pace. Their words are
  held and written together (`_hold_words`, `_write_held_words()`,
  `_word_kinds()`, pinball's way): 254 draws a painting -> 214. For it the
  bars and their helpers draw through `_cv` (`_draw_hud`,
  `_draw_left_panel`, `_draw_slider`, `_draw_right_panel`, `_panel`,
  `_diamond`, `_divider`, `_heart`, `_half_heart`, `_crest`, `_draw_icon`,
  `_draw_land_mark`) - every draw entry sets `_cv` first.
- **The stars are a picture** (`stars_cache`, `stars_pic`, the first child,
  behind the floor): the backdrop painted at most `STARS_HZ` (10) a second;
  `_paint_floor()` draws only the arena now.
- So **about 280 draws a frame at 60 fps** (199, the bars' 214 a third of
  the frames, the stars' 71 a sixth). Pictures before and after match pixel
  for pixel but for a few on the current map's pulsing ring (a transparent
  picture's rounding).
- **A map's bricks are painted a few at a time** (`FIRST_PAINTS` 100 a frame,
  `_unpainted`, `_map_painting`): a brick's node is made at once (so
  `k["node"]` is there), its draw connected when its turn comes; the still
  picture is hidden and not drawn until all are in, then drawn once (the
  biggest map, 1,344 bricks, 14 frames). A brick added in play is painted
  that frame, the picture kept on screen. Measured, a map's start costs
  less than feared here (about 10 ms with or without); the spikes in his
  readout were not reproduced.
- **A popping word is a scale** (`_draw()`'s words): drawn at its own size
  through `draw_set_transform(... Vector2(pop, pop))`, not at
  `int(size * pop)` - each new size has its letters drawn anew, a hitch the
  first time and graphics memory kept for good (14 sizes x the pop, 40-odd
  font sizes). A burst of new words: worst frame 18.5 ms -> 7.1 here. The
  pop's 0.12 s are drawn scaled with the run's nearest filter.
- His readout said "drawing" spikes, 15-65 ms, every few seconds, and the
  graphics memory growing (185 -> 225 MB) - the letters at new sizes are
  the likeliest cause found; his next readout will say.
- **Going through is named beside a spike**: then "i think the spikes were
  going through the teleportar". In the sandbox a portal costs nothing
  seen (software Vulkan draws 50 ms every frame, hiding a spike), so the
  readout says it instead: `PerfOverlay.mark(&"teleport")` in
  `src/world/teleporter.gd` (after its sound), `&"portal"` in
  crownfallrun.gd's portal branch, `&"map opens"` at the top of
  `_clear_map()`; `MARK_LETTERS` gives them `@`, `%` and `#`. A spike line
  then says e.g. "portal x1" - what to fix next.

`_test_leaving_never_traps()` and `_test_crownfall_lighter_still()`
(testrunner_13): the words for each answer and which are a no for good; a
refusal on Crownfall said in the server's words, Leave again going without
(asked once, the HUD told); no answer on the pinball table tried once more,
then going; a run worth nothing out at once; all four screens the same; the
bars and stars pictures, their order and their pace; a map painted 100 a
frame, shown whole once all are in, drawn then and not before; a brick added
in play painted at once; the pop a scale. Each sabotaged red (no refusal, no
worth-nothing exit, the bars every frame, the picture shown half painted,
the pop by size). Older checks moved with it: the pinball table's "not
reached" now "No answer from the server." with a score worth gold; the
Healer's Run's with waves done; Crownfall's DRAWN LIGHTER paints all the
bricks before it looks.

### The Sprite throws fairer (0.168.9)

The owner, on the Sprite's map (light, map 10) with "+0 gold": "this boss
is firing shots to fast haha suggestions?". It threw a pair of sparks
every `SPARK_EVERY` 1.6 s (1.2 under half), at 330 against other bosses'
one shot every 2.3 s at 250; a spark falls about 500 px, so 2-3 pairs
were always on their way, each a 0.8 s stun. Of four fixes offered (fewer
throws, slower sparks, a glow before a throw, a pause after a blink) he
chose fewer throws and the pause, "and add a few more projectiles".

crownfallboss.gd `_dart()` (every boss that darts: the Sprite, the
Whirlwind, the Undine, the Snow, Dust and Flame Sprites, the Wisp):
- A throw is a fan, `SPARK_FAN` [-33, -12, 12, 33] degrees about the
  paddle. At the hall's drop (488-510 px) the middle lane is +-104 px
  around where the paddle stood and the side lanes 213 px wide; a paddle
  needs 152 (a hit is within half its width + 6) - a paddle standing still
  is never hit. The old pair was +-12 too; the wide paddle (230) fits no
  lane, as before.
- `SPARK_EVERY` 3.0 s (2.25 under half, the same 0.75).
- `BLINK_QUIET` 0.8 s: a blink sets `throw_t` to at least that.
- Measured (`zz/spritesim.gd`, sandbox): a bot chasing the lowest ball, 90
  s on each of 8 seeds, stuns counted - the old pairs 99, a fan of four
  every 2.4 s 97 (his 2.4 with four sparks was no easier), every 2.8 s 72,
  every 3.0 s 64.

`_test_crownfall()` (testrunner_12), the Sprite: three blinks, then
nothing thrown for `BLINK_QUIET`, four sparks in the air, a still paddle
never stunned.

### Crownfall: no smoothing (0.168.11)

The owner: "bricks are randomly outlining them selfs when i break a brick
sometimes", then "its like when i hit a brick with the ball random brick
flicker for a split second you can see them vanish in spots".

- **Not the brick picture.** `zz/cfstale.gd` (the cache read, every still
  brick drawn again, read again, every 10 frames; 9 maps thinned to their
  last bricks, cleared) found it never out of date. The gold and blue
  outlines are meant (the pull, `PULL_BELOW`; a Guard's ward).
- **The screen, frame by frame** (`zz/cfflicker.gd`, Mobile renderer:
  three points of every standing still brick read off each frame, a brick
  whose three all change and come back is a flicker, the frames saved):
  a brick drawn whole a little up and left of a place, one frame, every
  time `brick_live` gained a child. The project smooths what moves between
  physics ticks (`physics/common/physics_interpolation`); a twin made for a
  brick's first blow is added at (0, 0) and then placed, in `_process`, so
  its first frame was drawn part way from the corner.
- **The fix**: crownfallrun.gd `_ready()` sets
  `physics_interpolation_mode = PHYSICS_INTERPOLATION_MODE_OFF`, as
  pinballrun.gd does - the run moves everything in `_process`, so smoothing
  never helped it (the shake, `brick_pic`/`brick_live.position = _jolt`, was
  smoothed too). The same seed, 1,000 frames: 4 flickers before, 0 after.
- Anything else made then placed in `_process` under smoothing has the
  same one frame: `reset_physics_interpolation()` after placing it, or the
  mode off (the warrior's trail rule, Never).

`_test_crownfall_no_smoothing()` (testrunner_13): a plain node is smoothed,
the run, its picture, its twin layer and a twin added under it are not.

