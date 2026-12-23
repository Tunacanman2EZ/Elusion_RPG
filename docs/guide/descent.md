# Guide: descent

Covers the Descent: the class roguelike.
Search this file for a heading; do not read it whole.

<!-- The sections below are moved word for word from CLAUDE.md (0.194.5). -->

### After the first Descent: aim, the pick, the map, the arrow, houses, one stir (0.112.1)

The owner, playing 0.112.0, six things. `_test_after_the_first_descent()`
(testrunner_9) holds them; each was watched failing when broken.

- **"having directional errors in the minigame"** - zoomed out. The Descent
  holds the camera to its room (640 x 408); at 2x and below the view is as
  wide as the room or wider and Godot puts the camera in the MIDDLE of the
  limits, but `_as_this_tick()` (player.gd) assumed it was on the player, so
  the cursor's world point - every aimed swing - was up to 287 px off
  (zz/aimcheck). `camera_centre()` is Godot's rule (clamp, or the middle where
  the limits are no wider than the view; `limit_enabled` off is no hold) and
  `_tick_shift()` uses it; `screen_point_of()` is `world_point_at()` the
  other way round. 0 px at 3x, 2x and 1x.
- **"we need a confirm button for upgrades"** (a stray swing's click took a
  card): descenthud.gd - a card clicked is only `chosen` (a gold ring); Take
  it (`take_button`, dimmed until then, "Take Bloodletter") takes it.
- **"map is lagging when walking and open"**: every step that uncovered
  ground rebuilt the whole map picture - `display_image()` (a GDScript loop
  over every tile), blown up six times, mipmaps, a 2232 x 1860 upload - 56 ms
  a step in the Big Field (zz/mapbench, zz/mapbench2). Now the terrain is
  built once an area (`_built_for`) and the fog is its own layer over it
  (worldmap.gd `terrain_image()`, `fog_image()`, `paint_fog()`; mapscreen.gd
  "fog", drawn crisp by `FOG_SHADER`), and a step repaints the fog in
  `WorldMap.last_reveal` alone: 0.35 ms. The picture is the same (2 pixels of
  921,600 differ by more than 30). `refresh(area)` takes an area for the suite.
- **"the arrow pointing to the first enemy jitters"**: guide.gd placed the »
  from `get_global_transform_with_canvas()` - the drawn (interpolated) camera
  times the TICK place. It keeps the last two ticks' places of the character
  and the target (`_physics_process()`, `process_physics_priority` 1000, after
  the movers), blends them by `Engine.get_physics_interpolation_fraction()`
  (`_drawn()`), and maps them through the camera at the drawn place
  (`_on_screen()`). Walking right in the Field the shake went 3.6 -> 0.3 px a
  frame, worst 9.4 -> 1.7 (zz/newacct guide). It also keeps its monster unless
  another is `STICKY` (1.3) times nearer, and stays over a near one out to
  `NEAR_OUT` (1.15) times NEAR.
- **"when a player goes into a house i can see them still"**: only this
  game's body opens the shop (the trigger's mask is the player's layer; a
  remote player is a picture). shop.gd hides a picture whose feet are in the
  trigger's box (`covers()`) while you are outside and shows it while you are
  in (remoteplayer.gd `set_hidden_indoors()`, its pet too), and shows again
  only what it hid (`_hid`, and all of it on `_exit_tree()`).
- **"in events we can stir the world and in world we have stir also"**: the
  owner kept Events. The World tab's stir row is gone (worldtab.gd, STIRRING
  BY HAND IS THE EVENTS TAB'S), the Lands window points to Events too.
- **Not reproduced: "did not start with starter potions on a new acc."** A
  new account against the API's own code (zz/newacct, a local server on a
  fresh database) got 5 Tiny Health on key 1 and 5 Tiny Mana on key 2,
  playing at once or after waiting on the select screen. The owner's steps
  are the next thing to ask.

### The Descent, kinder: a ward, softer hits, smaller rooms, waves (0.115.0)

The owner: "time to improve the decent feels pretty boring and chars die
fast", then "we can also use mythic weapon here some how" and "sounds good".
Step 1 of the commit folder's DESCENT_PLAN_2.txt (steps 2 and 3: more to
choose, mythic upgrades and Axe Fury; rooms that differ). Pictured:
descent_ward_0115.png. Why it killed: no heal between up to 21 fights (the
server takes back a heal it cannot explain), the open world's monsters (20 to
60 a shot) and, by floor 3, 13 of them at once.

- **The ward** (descentboons.gd): `WARD_SHARE` (0.4) of your most health,
  `fill_ward()` at the run's start and at every room cleared
  (descentrun.gd `fill_ward()`, in `_room_cleared()` before the pay and the
  pick). `absorb()` takes a hit first: Player.take_damage() calls it after
  `damage_taken()` (armour, the land, the half) and before the health write,
  and the floating number still says the whole hit. Health never goes up, so
  nothing for the server's heal check. Shown as a bar on the plate
  (descenthud.gd `ward_row`, `_draw_ward()`) and a gold ring at your feet
  (descentrun.gd `_ward_ring`, a child of the player at `WARD_RING_AT`,
  drawn as an arc as full as the ward; dropped at the run's end and when the
  area goes). `clear()` empties it.
- **Softer hits**: FLOORS' `"taken"` (0.5, 0.7, 0.9), set as `floor_taken`
  on each room entered, in `taken_factor()`; 1 off a run, and 1 in a
  keeper's room since 0.123.0 (`taken_for()`) - then, with the seven
  floors, the floor's `"keeper_taken"`, and the packs' ladder 0.5 to 1.2.
- **Smaller rooms**: `pack_size()` is `PACK_FIRST` (2) + room + 2 a floor,
  never over `PACK_MOST` (10): 3 to begin (it was 4), 10 at the bottom (it
  was 13).
- **Waves** (`_spawn_pack()` plans them, `waves_for()`: up to 4 in one, up
  to 7 in two, else three; the elite in the last): each monster's spot, at
  the room's back wall or sides clear of you (`_edge_spot()`), is a ring on
  the floor (`_marks`, "wavemarks", violet, the elite's orange) that closes
  over `MARK_SECONDS` (0.7) before it steps out (`_step_waves()`). The next
  wave when `WAVE_NEXT_AT` (1) or fewer are left, or after `WAVE_SECONDS`
  (9). The room is clear only with every wave down. The keeper comes alone,
  at once, as before.

`_test_the_descent_is_kinder()` (testrunner_9); `_test_the_descent()` waits
out the marks and its first room is 3.

**And more to choose (step 2's first half, the same 0.115.0).** Pictured:
descent_more_0115.png.

- **Rarities** (descentboons.gd): every BOONS entry has `"rarity"` -
  common, rare or epic (`RARITIES`); `offers(rng, count, at_least)` draws by
  `RARITY_WEIGHTS` (60/30/10) without repeats, `at_least` "rare" for a
  Shrine, a Challenge won and a keeper. The card's name is in
  `RARITY_COLOURS`, its rim too, the rarity written under
  (descenthud.gd `rarity_colour()`). One-only upgrades say "Only one".
- **Five more**: Bulwark (common, to 3: `ward_share()` +15% a level),
  Thorns (rare, to 3: `thorns()` from Player.take_damage() after the hit,
  half a swing a level - `attack_damage_range()`'s middle - to every
  monster within `THORNS_REACH` 56, at most every 300 ms), Execute (rare:
  `executed()` in BaseEnemy.take_damage(), before the shared monster hears
  the hit - under `EXECUTE_BELOW` 15% any hit takes all it has), Momentum
  (rare: `note_kill()` from the run, +4% damage and speed a kill this room,
  to 10, `room_kills` reset on each room), Second Wind (epic:
  `second_wind()` in descentrun.gd `knock_out()` - stand where you are, 1
  health, ward full, once a floor; `new_floor()` gives it back).
- **A kill counts as it falls**: `living()` calls `_note_fallen()` for
  each monster down (a meta, so once), as does `_on_monster_gone()`.
- **Four more doors** (`KINDS`, `KIND_WEIGHTS` 30/22/18/8/8/8/6; the
  medallions the pack's own icons, descentdoor.gd `ICONS`, rims in `RIMS`):
  Shrine (a fight, then a rare-or-better pick, and `shrine_taken` x1.15 in
  `taken_factor()` for the rest of the floor), Treasure (half a pack,
  `ceili()`, then `TREASURE_GOLD` 3 rooms' gold, no pick), Challenge
  (`challenge_seconds()` = 15 + 2 a monster from the pack's coming, on the
  plate as "Clear it: N s"; beaten, a rare-or-better pick; too slow, none),
  Rest (no fight: `fill_ward(REST_OVER)` 1.5 on arriving, a fire -
  `_light_fire()`, the crypt's candle cluster - in the middle, the doors
  opened as the fade ends, not in `_arrive()`, or the screen stays black).

`_test_the_descent_has_more_to_choose()` (testrunner_9, with
`_descent_room_for_test()`, `_descent_enter()` and `_descent_kill_all()`).

**And the Double Axe (step 2's second half, the same 0.115.0).** The owner:
"we can also use mythic weapon here some how". Pictured: descent_axe_0115.png.

- **Mythic upgrades** (descentboons.gd, rarity "mythic", orange, weight 12):
  offered only when `offers()` is told `axe` (descentrun.gd `wears_axe()`:
  `equipped_weapon_attack()` is SPINNING_AXE), and a keeper's pick always
  holds one (`one_mythic`). Storm (to 3, `axe_reach_scale()` in
  spinningaxe.gd `base_reach()`: +25% a level), Harvester (to 3,
  `harvester_scale()` in `_cut_what_it_passes()` while RETURNING: +50% a
  level), Magnet (`_pull_in()` while SPINNING: BaseEnemy `pull_toward()` on
  everything within `MAGNET_REACH` (2.5) of its reach, `MAGNET_SPEED` 55
  px/s), Ricochet (`_ricochet()` as it lands, once a throw: on to the nearest
  monster past its reach within `RICOCHET_REACH` 140, not when a wall
  stopped it), Twin Axes (warrior.gd `throw_axe()`: `_twin`, thrown
  `TWIN_TURN` 0.45 rad off the aim, recalled with the first; a twin's catch
  is `_on_twin_caught()`, so the first's `_axe` is never cleared by it).
- **Axe Fury**: `note_kill()` fills `fury` to `FURY_NEEDS` (15); its bar
  under the ward's (descenthud.gd `fury_row`, "Q!" when full) only while
  the Double Axe is on. Q (KEY_Q, bound to nothing else; descentrun.gd
  `_unhandled_input()`) in a FIGHT with it full: `unleash_fury()` - a
  `GiantAxe` (an inner class: the axe scene's own spin frames, x3.5, an
  orange ring) spiralling in round the room's middle (`FURY_RADII` of the
  floor, `FURY_LAPS` 2, in to a quarter) for `FURY_SECONDS` (2.4), cutting
  what is within `FURY_REACH` (56) for `FURY_SWINGS` (3) of your swings, a
  monster at most every `FURY_HIT_GAP` (0.5 s). Its `step()` is what the
  suite drives.

`_test_the_double_axe_in_the_descent()` - in **testrunner_10.gd**, new: part
9 passed 250 KB. testrunner.gd extends testrunner_10.gd, which extends
testrunner_9.gd.

**And a reroll (0.116.0).** The owner: "we still need the reroll option also
we can add gold to if needed". Pictured: descent_reroll_0116.png.

- descentrun.gd `reroll()`: three new cards for the pick on the table, drawn
  by the rule it was drawn by (`_offer_at_least`, the keeper's mythic) with
  the ones it replaces left out while there are enough others
  (descentboons.gd `offers()`' `not_these`; a keeper's reroll falls back to
  the whole list for its mythic). `REROLL_FREE` (1) a floor (`rerolls_free`,
  set at the start and on going down), then the run's gold:
  `reroll_cost()` = `REROLL_GOLD` (20) x (paid rerolls this floor + 1).
- descenthud.gd: `reroll_button` beside Take ("Reroll (free)" / "Reroll -
  40 gold", grey with "Not enough gold" when the run cannot pay).

`_test_the_descent_reroll()` (testrunner_10).

### The Descent goes deeper: seven floors, elites in every fight (0.123.0)

The owner: "we need more enemies in the descent and we need more then 3
levels we also make sure all bosses are hitting", then "we need more elites
this needs to be super hard and even better with a party" (the party is the
next step, not built). Pictured: descent_deeper_0123.png (the Drowned
Halls, the Deep Roots, the Dark Keeper calling help).

- **Seven floors, one a land** (descentrun.gd `FLOORS`, each with its
  `land`): the Crypt (skeletons, the Fire Keeper), the Frozen Halls (ice),
  the Drowned Halls (water), the Windworn Halls (wind), the Shining Vault
  (light), the Deep Roots (earth), the Dark Below (dark, the Dark Keeper).
  Each land's sprite, slime and bush mage, its fire sprite and bush sniper
  the elites (earth's mage is `bushmage`); every keeper one of the seven
  bosses. `ROOMS` 4 and the keeper a floor: 35 fights (it was 21). A floor
  below the Crypt is washed in its land's colour (`_wash_floor()`, a
  ColorRect "floorwash" over `room_rect`, added, `FLOOR_WASH` 0.1, z -9).
- **Harder down the floors**: `"health"` 1.0, 1.6, 2.6, 4.0, 5.5, 3.4, 2.4
  (the lands' own monsters differ - a dark sprite has 1,155, a light one
  214); `"taken"` 0.5, 0.65, 0.8, 0.9, 1.0, 1.1, 1.2.
- **More monsters**: `PACK_FIRST` 4, `PACK_MOST` 20 (5 in the first room, 20
  at the bottom), waves of up to `WAVE_MOST` (5), at most `WAVES_MOST` (4),
  the next at `WAVE_NEXT_AT` (2) left.
- **Elites in every fight** (`elites_for()`): 1, one more every
  `ELITES_FLOORS` (2) floors - 1, 1, 2, 2, 3, 3, 4 - an elite room
  `ELITE_ROOM_MORE` (2) more, a Treasure, a Rest and the keeper's room
  none; the last wave's first, then the one before. A Challenge counts an
  elite as two monsters.
- **Every keeper hits, and climbs** (`"keeper_taken"`, through
  `taken_for()`): the seven measured alone at full on a 180-health warrior
  with no armour differed eight times over (wind 15 a second, water 19, ice
  24, light 32, fire 48, earth 55, dark 116 with an 81 spike). 1.1, 2.9,
  4.1, 6.5, 2.5, 2.1, 0.7 put them at roughly 30-50, 45, 65, 45-75, 60-90,
  70-100 and 85-130 a second (6.5 s samples; the bosses' patterns make any
  one sample swing by half). The adds in a keeper's room hit at it too.
- **A keeper calls its floor** (`_step_keeper()`): `KEEPER_CALL_FIRST` (8)
  seconds in, then every `KEEPER_CALL_SECONDS` (18), `KEEPER_CALL_SIZE` (2)
  + the floor's number of its monsters and `keeper_call_elites()` (1, two
  from floor 4, three on floor 7) elites, marked like a wave, with "<name>
  calls for help!"; none while `KEEPER_ADDS_MOST` (12) stand. When it
  falls they are freed and the room is clear.

`_test_the_descent_goes_deeper()` (testrunner_10); the older Descent checks
carry the new numbers (`_descent_kill_all()` drops the waves still to come).

### The lands shine: hazards, double keepers, Impossible rooms, the Deep (0.124.0)

The owner: "double bosses impossible rooms we need effects added also lets
make those elements shine here to", "everyone has to die at some point",
"it has to be challenging we can add lasers", "fields should use the bosses
elemental hazards in this minigame so the wind pushing the player tunnel
vision etc", "basically prism attack is the same concept". Step 1 of the
commit folder's DESCENT_PLAN_3.txt (step 2 the party and every class's
bonuses, step 3 the horde). Pictured: descent_step1_0124.png.

- **The keeper's hazards in its rooms** (src/world/descent/descentlands.gd,
  the run's `_lands`, a Node2D "descentlands" beside the run, z -1): from
  the second room of a floor (not a Rest, not the keeper's own) the
  floor's keeper, HIDDEN - a CASTER, its own scene (`_make_caster()`): not
  drawn, out of "enemies", "bosses" and "unpushable", process and physics
  off, timers stopped, no collision, `stress_copy` and `descent_caster`
  metas, never in `monsters` - throws turn about its signature volley
  (`fire_volley()`, its `_pick_volley(phase)`) and its stalagmite shapes
  (`_cast_stalagmites_from_cast()` with `player` set to you; only at a
  CharacterBody2D) every `gap()` (`GAP_FIRST` 7.5 less `GAP_STEP` 0.6 a
  floor, never under `GAP_LEAST` 3), the first `FIRST` (2.5) after the pack.
  A volley is marked first (`_warns`, a ring of its element's colour
  closing over `WARN` 0.7 s) where it starts - `_edge_spot()` for a fan or a
  wall of orbs, open floor `RING_NEAR`-`RING_FAR` from you for a ring
  (`RINGS`: prism, vortex) - and aimed again as it fires. The kits'
  phase is `phase_for()`: 0 on floors 1-3, 1 on 4-6, 2 from 7. The PRISM
  is the laser (the Shining Vault; the Light and Dark Keepers). `end()`
  at every room cleared and in `_clear_monsters()`.
- **The orbs' effects stronger**: the bullet zone's `effect_strength` is
  `effect_for()` (0.7, +0.05 a floor, 1 at most; the fields' 0.5,
  `Field.FIELD_EFFECTS`, put back at the run's end) - `_dress_land()`.
- **Weather** (`set_weather()`, `weather_for()`): one CPUParticles2D
  "weather" over `room_rect`, added, a speck drawn in code (`_speck()`:
  dot, ring, streak) - snow, bubbles, gusts, motes, grit, embers (the
  Crypt, its keeper's), wisps. `FLOOR_WASH` 0.16, and the floor's `"felt"`
  line in room 1's banner.
- **Double keepers** (`keepers_for()`): from floor 4 (`DOUBLE_FROM` 3) the
  keeper and an ECHO - the last floor's keeper before floor 7, then one of
  the others at random - at `KEEPER_ECHO_HEALTH` (0.6) of its floor's
  health, its hits `_scale_hits()` to its own floor's `keeper_taken` over
  this room's, times `ECHO_HIT` (0.6): its OWN copy of its EnemyData
  (duplicated before `add_child()`) and attack/melee power - the shared
  .tres is never touched. `_keepers`; `keepers_standing()` holds the room
  and the calls until the last falls; the title says "and an echo".
- **Impossible rooms**: "impossible" in `KINDS` at weight 0; from floor 3
  (`IMPOSSIBLE_FROM` 2) `_open_doors()` makes the second door one at
  `IMPOSSIBLE_CHANCE` (0.2), once a floor (`_impossible_floor`), its rim
  blood red, the skull. Inside: `IMPOSSIBLE_PACK` (3) packs in up to
  `IMPOSSIBLE_WAVES` (8) waves (`waves_in()`), an elite in every wave, a
  keeper of another land in the middle (0.6 health, its hits held like an
  echo's), hazards at phase 2 twice as often. Lived: `IMPOSSIBLE_GOLD` (5)
  rooms' gold and an epic or better pick.
- **The Deep**: no bottom. `floor_info()` takes FLOORS round again
  (`deep_round()`), named "the Deep N: ..."; each round health x(1 +
  `DEEP_HEALTH_STEP` 0.6), hits x(1 + `DEEP_TAKEN_STEP` 0.25), elites +
  `DEEP_ELITES` (2), the pack's most + `DEEP_PACK` (4), every room two lands'
  hazards (`hazard_keepers()`). A run ends only in a fall; `best` is the
  deepest (`deepest`, floor x 10 + room).
- **Measured** (container, headless, a 180-health warrior kept alive):
  physics 1-2 ms a tick in a hazard room, 1.5-1.8 ms (worst 6.3) in an
  Impossible room on floor 7 and in the Deep.

`_test_the_lands_shine_in_the_descent()` (testrunner_10).

**One floor's weather at a time (0.127.0; written as 0.126.1, never shipped
alone).** The owner, with a picture of the
Frozen Halls: "so there is blue and red is it mixing fields?" - the Crypt's
embers still falling with the snow. `set_weather()` never kept the node it
made (`_weather`), so it never freed it, and each floor's weather piled on the
last. It keeps it now, and takes the old one out of the tree before it frees
it, so the new one is named "weather". Held in the same test.

### The floor itself fights: sparks, hail, bubbles, gusts, flares, rocks, wisps, gas (0.127.0)

The owner, of the piled-up weather: "looks amazing ... i was thinking that
might be ok to just do random on rooms we could add enviromental damage
effects on the field", "when i think of enviromental damage i mean bubbles or
sparks that can catch a player on fire poison gas etc", "start building them".
Pictured: descent_floor_hazards_0127.png.

- **A room's lands** (descentrun.gd `lands_for_room()`, `room_lands`, rolled
  in `_arrive()`): the floor's own (`floor_land()`, the Crypt's fire), and
  from `MIX_FROM` (floor 3) a second of `ALL_LANDS` at `MIX_CHANCE` +
  `MIX_STEP` a floor - always in the Deep. Its weather (descentlands.gd
  `set_weathers()`: one CPUParticles2D a land, "weather", "weather2", each at
  `MIX_THIN` when two) and its hazards both. A party's line carries the
  second land (its thirteenth number); a game following takes it.
- **The floor's own hazards** (descentlands.gd `begin_env()`, from
  `_begin_hazards()` with the keeper's - room 2 on, not a Rest or the
  keeper's room; `_step_env()` in `step()`): every `env_gap()` (4 s on floor
  1, `ENV_GAP_STEP` less a floor, never under `ENV_GAP_LEAST`), `env_count()`
  of the room's lands' kinds (`KIND_FOR`), and from `GAS_FROM` (floor 3) poison
  gas at `GAS_CHANCE` - each `spawn_env()`ed for this game's own player, a
  Dictionary in `hazards`, drawn in code (on the floor by the node,
  `_draw_floor_hazards()`; airborne by its child "air", `AIR_Z`, over the
  weather): spark (falls from the top, burn), bubble (rises from the bottom,
  soaked), wisp (drifts after you at 32 + 3 a floor, wither), hail (a shadow
  0.9 s, then chill), rock (1.1 s, twice the hit, root), flare (1 s, 60 px of
  dazzle), gust (a lane 40 high, 1 s, then a shove along it), gas (1.2 s, then
  6 s drifting, poison every `GAS_TICK` while inside, at half the hit). Each
  hits for `env_hit()` (8, +4 a floor - then the floor's "taken" and every
  hit's half) through Player.take_damage() and StatusEffects.apply_to(), at
  most every `TOUCH_GAP` (0.6). Each game's own, never sent.

`_test_the_floor_itself_fights()` (testrunner_10).

### The mixes react: puddles, explosions, steam, shocks, ice, the wind (0.128.0)

The owner: "ok resume", after "Next would be the mixes reacting to each
other: sparks setting off gas, puddles carrying lightning, ice freezing
puddles, wind blowing everything around". Pictured:
descent_mixes_0128.png. All in descentlands.gd; each game's own, never sent.

- **New hazards made by others** (`_patch()`, joined after the step through
  `_born`; `reactions` counts each kind made): a **puddle** (`PUDDLE_R` 18,
  `PUDDLE_WARN` 0.5 s, `PUDDLE_LIFE` 4 s; soaked at half the hit while you
  stand in it), **ice** (`ICE_LIFE` 5 s; chill at half the hit), a
  **blast** (0.4 s, drawn) and **steam** (0.5 s, drawn).
- **What reacts** (`_react()`, after every hazard has stepped; a hazard
  sets `just` the step it lands or fires):
  - a bubble popped on you leaves a puddle where it popped;
  - a spark in a gas cloud past its warning: both go, a blast the cloud's
    size plus `BLAST_PAST` (12), and you inside it take fire at twice the
    hit with burn - whatever `TOUCH_GAP` says;
  - a spark through hail not yet landed melts it to a puddle;
  - a spark into a bubble or a puddle goes out in steam;
  - a flare landing shocks every puddle within its reach x `SHOCK_REACH`
    (1.5): one you stand in hits for light at half again the hit, with
    dazzle, whatever `TOUCH_GAP` says; the puddle flashes yellow (`shock`);
  - hail landing within `FREEZE_REACH` (24) of a puddle's edge freezes it;
  - a gust firing (`fired`, now apart from hitting you, `landed`) blows
    every spark, bubble, wisp and gas cloud in its lane `GUST_PUSH` (70) px
    its way, held in the room.
- **The air glows**: the "air" child draws with `RangeRing.unshaded()`, so
  sparks, flares, wisps, bubbles, steam and blasts are not darkened by the
  room's CanvasModulate (an explosion in the Dark Below read as a grey
  disc). What lies on the floor still darkens with the room.

`_test_the_mixes_react()` (testrunner_10): each reaction staged and stepped;
sabotaged by taking `_react()` out (five checks red).

### A party is hit harder in the Descent (0.128.0)

The owner: "how is player survivability with a team of 4 measure it out for
me if its too high we make the game even harder". Measured with
`zz/descparty4.gd` (sandbox only): the real run at the party's scale, real
class scenes at level 22 in the ember set (the owner's own warrior), each
walking to the fight and holding attack, the tank's aura kept lit, skills
every 1.5 s - players who stand and fight, never dodge. Nobody falls: each
is held at 60% health, so every point lost is a hit taken and every point
gained a heal. The healer's ring heals each player in it (in a party each
game heals its own; in one process the bench does it for the other three).

- **Before**: the crowd is split four ways, so each player took about what
  a player alone takes, and the healer's ring gave most of it back. Over
  floor 4 a warrior alone lost a full health and ward (582 + 40%) in 78 s;
  in a party of four, in 437 s - the mage 133 s, the healer 387 s, and the
  tank was healed more than it took on every floor to 4. Floor 7 (the Dark
  Below) still killed everyone standing still within seconds but the tank
  (104 s). Rooms took a party 1.4 to 2.5 times a warrior's time alone, and
  the elite rooms (three elites at 1.6 health) stalled past 150 s.
- **PARTY_HIT** (descentrun.gd, by party size: 1, 1, 1.25, 1.5, 1.75)
  multiplies `taken_for()`, so every hit on a player in a party - monsters,
  keepers, hazards - lands harder. After, floor 4: the party's warrior 76 s
  (alone 78), the tank 114 s, the healer 48 s, the mage 17 s. A follower
  takes the party's size from the leader's line, so its hits match.
- The run of a bench varies a good deal (which rooms stall, the healer's
  mana in a long fight): read two runs before tuning on one.

`_test_the_descent_together()` (testrunner_10) holds the table for two;
sabotaged by taking the factor out.

### The Descent bites: piercing, stacks, lasers, a louder floor (0.129.0)

The owner, after the party measure: "i still think its too easy more
elemental damage more stacking more difficulty far too easy solo with
warrior", "bulward is whats making it so easy so maybe we need piercing
shots", "i didnt really see lasers or much going on we need to amplify
effects and eviromental damages". Pictured: descent_bites_0129.png.

- **Piercing** (descentboons.gd `absorb(amount, source, whole)`,
  `pierce_share()`; descentrun.gd `pierce_for()`, set as a room is entered):
  `PIERCE_FIRST` (0.3) of every hit skips the ward on floor 1,
  `PIERCE_STEP` (0.05) more a floor, at most `PIERCE_MOST` (0.8); all of it
  in the keeper's room, and all of an elite's or a keeper's hit (by its
  HitSource: a monster whose name has "elite" or "boss" - hitsource.gd `of()`
  adds "elite" to a monster with the `descent_elite` meta), and all of the
  floor's own (`exact_once`). Bulwark's +15% a level (up to 85% of health,
  refilled each room) was what carried a run. The ring cracks red for
  `CRACK_MSEC` when a hit goes through (`pierced_at`).
- **The floor's own hits are exact** (`Boons.exact_once`, set by
  descentlands.gd `_env_hit()`, the gas and a burst, spent by
  Player.take_damage() `take_exact()`): `env_amount()`, a share of your most
  health - `ENV_SHARE_FIRST` (6%), `ENV_SHARE_STEP` (1%) a floor, at most
  `ENV_SHARE_MOST` (20%) - past armour, the defence tier, every hit's half
  and the ward. A floor-1 spark was 8 x 0.5 (floor) x 0.5 (every hit), then
  armour: 1 or 2 against a warrior's 582. Times: rock 1.5, puddle and ice
  0.5, a breath of gas `GAS_TIMES` (0.35), an explosion 2, a shock 1.5.
- **Elements stack** (descentboons.gd `note_element()`, from
  Player.take_damage() after the ward; `stack_scale()` through
  `minigame_hit_scale()`): every hit of a land's element (`STACKING`; not
  poison, not plain) adds a stack, at most one an element every `STACK_GAP`
  (0.75 s of fight - `_stack_clock`, moved by `fade_stacks()`; every hit
  stacking burst one a second in a crowd); each makes that element hit
  `STACK_STEP` (10%) harder; one goes every `STACK_FADE` (3 s) without
  another; at `STACK_MOST` (5) it bursts (descentrun.gd `_burst()`,
  `BURSTS`): fire 10% and burn "Ignited!", ice 6% and frozen, water 6% and
  soaked, wind 8% and shove, light 6% and dazzle, earth 10% and root, dark
  8% and wither - exact, said over you, a flash in its colour
  (descentlands.gd `burst_at()`). Pips under the ward ring, a row an element
  in its colour. Stacks clear as a room is entered. Each game its own.
- **Lasers** (descentlands.gd, kind "laser"): each gap at `laser_chance()`
  (45% on floor 1, 8% more a floor, every gap from floor 8): a beam through
  a spot near you at 0, 90 or 45 degrees, wall to wall (`beam_ends()`), in
  one of the room's lands' colours, a thin flickering line for `LASER_WARN`
  (1 s), then `LASER_FIRE` (0.5 s) of beam - from `LASER_SPIN_FROM` (floor
  4) turning `LASER_SPIN` a second for `LASER_FIRE_SPIN` (1.3 s), from
  `LASER_TWO_FROM` (floor 5) two crossing. One hit a beam, `LASER_HIT` (1.5)
  of a hazard, with its land's effect (`EFFECT_FOR`).
- **Louder**: hazards from `ENV_FIRST` (2 s) into a room, every
  `ENV_GAP_FIRST` (3 s) less 0.25 a floor (at least 1.2), `env_count()` one
  more every two floors (two from floor 3); every radius about 1.4 times
  (spark 10, bubble 13, hail and rock 28, flare 80, gust lane 56, gas 58,
  puddle 24); the floor's hazards draw unshaded too (they glow in the
  dark); a spark or bubble leaving the room is gone (they fell on over the
  front wall).
- **Harder floors** (descentrun.gd `taken_for()`): `FLOOR_HARDER` (1.5)
  times FLOORS' "taken", `KEEPER_HARDER` (1.25) times "keeper_taken" - the
  tables stay as they were, the factors on top.
- **Measured** (zz/descparty4.gd, a level 22 warrior in ember who never
  dodges, alone): floor 1 rooms took 3.8, 6.6, 9.0 and 5.8 a second
  before, 5.0, 18.0, 33.3 and 24.6 after, the keeper 55 -> 94; floor 4
  rooms 3.5, 8.7 and 14.9 a second before; about 12, 80 and 86 after (two
  runs). Most of it is what a player who never moves walks into - every
  laser comes through a spot near you after a second's warning. The
  first try stacked every hit (a burst every second): floor 1 43 to 65 a
  second - hence STACK_GAP. And a turning beam hit a player stood in it
  twice - hence one hit a beam.

`_test_the_descent_bites()` (testrunner_10): piercing (the room's share, an
elite's, a keeper's, the floor's), the elite's source, the share by floor,
the harder factors, stacks (the gap, the scale, the burst, poison and plain,
the fade), a player's damage_taken() with stacks, take_damage()'s order, a
burst on a room's stand-in, a laser (wall to wall, the warning, the hit,
60 px off nothing, the turn, the chance). Sabotaged: piercing off and
stacks at 1 - three red. `_test_armour_resistance()` and the Descent tests
that pinned the old "taken" and the ward's arithmetic now read the factors.

### Every class in the Descent, each its own upgrades (0.125.0)

The owner: "any class can join but we have to set up bonuses for all 4
chars". The first half of DESCENT_PLAN_3.txt's step 2 (the party is the
second). Pictured: class_picks_0125.png.

- **Any class goes down**: minigamescard.gd's Descent row has no class gate
  (the "ANY CLASS" tag; `DESCENT_CLASS` kept as the row's portrait's class);
  the warrior's story is told to a warrior only (descentrun.gd
  `tells_story()`).
- **Each class's own** (descentboons.gd, `"class"` and a mythic's
  `"weapon"` in `BOONS`; `fits()`, `class_now`, `weapon_now`, reset by
  `clear()` to the warrior with the axe): the warrior's nine as before; the
  MAGE's Arcane Edge (+`CRIT_STEP` crit a level, mage.gd `rolls_critical()`),
  Spike Storm (`triple_every()`), Deep Crits (`crit_mult()`, x3), and the
  Meteorite's Meteor Shower (two more, `call_meteor()`), Comet (meteor.gd
  `fall_seconds` halved) and Long Burn (burningcrater.gd `_build()`, the
  crater not the smoulder); the TANK's Searing Aura (`aura_scale()` in
  `_deal_aura_damage()`), Bastion (tank.gd `take_damage()` x0.8 while the
  aura burns) and the Dynamite's Cluster (`bundle_chance()`), Barrage
  (`barrage_chance()`) and Short Fuse (dynamite.gd `fuse` halved); the
  HEALER's Quick Hands (`shot_rate()` in `attack_period()`), Twin Orbs
  (`fan_every()`) and Warding Light (healaura.gd `tick()`: your ward fills
  as your aura heals you - never your health, which the server checks). The
  healer has no mythic weapon, so no mythics. Each preloads DescentBoons,
  and every number is 1 off a run.
- **Who is playing** (descentrun.gd `_note_class()`, before each pick and
  reroll): the class is the player's own script's name, the weapon its
  `equipped_weapon_attack()` (`weapon_for()`); mythics come only with one.

`_test_every_class_has_its_own_upgrades()` (testrunner_10).

### The Descent together: a party's own Descent, one run (0.126.0)

The owner: "lets set up party", "everyone has to die at some point even
with a party of 4", "start building it". The second half of
DESCENT_PLAN_3.txt's step 2. **Server first**: presence.py seats "descent"
a room per party and says "dr" in its welcome (the API's CLAUDE.md, "The
Descent together"); against an older server the Descent plays alone.

- **descentparty.gd** (the run's `party`, made in its `_ready()`), built
  like endlessparty.gd: `shares()` (the server's "dr", Presence
  `descent_rooms()`), `active()` (and somebody else here), `leads()`,
  `members()`, `all_out(key)` and `all_picked(key)` (a player not heard
  from holds nothing up), `flush()` every `TICK_SECONDS` (0.2): the
  leader's line ("r", descentrun.gd `line()`, twelve numbers - the run's
  key, state, floor, room and kind, both doors and whether they are open,
  `travel_seq`, the countdown in tenths, `players`, gold; WHILE TRAVELLING
  the destination, so a game following arrives where the leader will
  whatever the fades) and each game's own ("me", `my_line()`: key, down,
  picked, the door walked into), "go" from a door before the run.
- **The leader runs it**: `_bring()` marks every monster `PARTY_MARK`
  ("party_copy") wherever the server seats the Descent - monstersync.gd
  shares one (`(not stress_copy or party_copy)`), BaseEnemy's `net_props()`
  carries "pc" (and "de" for an elite's size) so every mirror is worth
  nothing too. Scaled by `players` (fixed at the start, `members()`):
  `PARTY_CROWD`, `PARTY_HEALTH`, `PARTY_BOSS` (the Endless's table) and an
  elite more a player.
- **The others follow** (`following()`, `follow_line()`): no monsters of
  their own (`_spawn_pack()` begins only their own hazards, at their own
  player), the leader's floor, room and kind in `_arrive()`, their own
  `_room_cleared()` (pick, pay, ward) when the leader's line leaves FIGHT, the
  doors as the line says (`_line_doors()`). A game whose first line is past
  room 1 joins DOWN.
- **The countdown**: a door before the run - the leader's, or anybody's
  "go" - is `party_go()`: State.COUNTDOWN (appended to the enum),
  `COUNTDOWN_SECONDS` (5), then `start_run()`.
- **Doors**: the first through one chooses (a follower's "me" door ->
  `party_me()` -> `_go()`); the leader's doors (`_show_doors()`) stay shut
  until `all_picked()` or `PICK_WAIT` (20).
- **Down, not out**: in a party `knock_out()` sets `DescentBoons.out` (the
  player a ghost, `OUT_ALPHA`, at the front; Player.take_damage() returns at
  once, after god mode - nothing lands, nothing trains); `_stand_up()` at
  every room clear, on half a ward; the leader ends the run when it and
  everybody else are down.
- **Handover**: the new leader's `take_over()` adopts the room's shared
  monsters (the waves still to come are lost) and the doors' promises.

`_test_the_descent_together()` (testrunner_10): two runs on stand-in links
(`_descent_link_script()`) - the countdown from the follower's door, room 1
together, the leader's scaled shared pack and none on the other, both
picks awaited, the follower's door taken by both, down until both are and
the end on both, standing again. DescentBoons is shared by both runs in one
process, so a real two-game play is still the check of the whole.

### The Descent: the warrior's roguelike run down a crypt (0.112.0)

The owner: "im thinking about that roguelike" (a minigame in Elusion),
"lets see some pics on what your visioning", and of the mock-up
(roguelike_mockup.png, zz/rlmock.gd): "that looks so cool incredible
simply the best lets try it out", then "this will be the warriors
decent" - the warrior's minigame, as the Healer's Run is the healer's
and the Stand the mage's. Step 1 of DESCENT_PLAN.txt (commit folder),
the owner's alone (`Api.is_owner`), played as your own warrior.

- **Its own area, one room** (`scene/descent.tscn`, written by
  `src/tools/builddescent.gd` - rebuilding it loses hand changes): the
  underground floor, the crypt's walls laid end to end from their pieces
  (the mock-up's numbers: sides at 12.5 and 627.5, the back wall's foot at
  84, the front's at 360 - every run exact, `push_error` otherwise), two
  doors in the back wall (x 217 and 424), one shut in the front (320),
  candelabras, the arrival `descent_entrance`. In `AreaRegistry` and
  `data/gamedata.json` (no monsters placed; the server takes any area name,
  and one it has no map of is no booked area - copy gamedata.json to the API
  with the next export, nothing needs it sooner).
- **Doors** (`src/world/descent/descentdoor.gd`): the crypt door's three
  pieces (as `magestand.gd`'s gate), built in `_ready()` - posts always
  solid, planks solid while shut (`set_open()`). The body (`make_body()`:
  the posts and "shut") is saved in the scene by builddescent.gd, because
  `_test_every_area_can_be_walked()` walks the scene as saved, and a body
  made only in `_ready()` read as a gap off the map; `_ready()` uses the
  saved one, or makes its own for a door built in code. A medallion saying what
  waits behind (`set_reward()`: upgrade, gold, elite, keeper, begin, down;
  drawn brighter than white so the crypt's dark leaves it lit), and a trigger
  in the gap that says `walked_in` for a body in "player". The front door is
  `entrance`: shut, no reward, no trigger.
- **The run** (`descentrun.gd`, group "descent_run"): WAITING (doors open,
  "begin") -> through a door, TRAVEL (the HUD fades, `_arrive()` clears the
  room, dresses it anew from `DECOR`, puts you at `entry_spot`) -> FIGHT
  (after `FIGHT_DELAY`, `pack_size()` = 3 + room + 2 a floor of the floor's
  `FLOORS` monsters, `health_scale()`; an elite room adds one of its elites,
  `ELITE_HEALTH` and `ELITE_SIZE`, with a ring) -> clear: PICK (three of
  `DescentBoons.offers()`, `pick()`) if the room promised an upgrade (or was
  an elite's or a keeper's), gold for gold and elite rooms -> CLEAR (doors
  open, two different promises from `KINDS`; after room `ROOMS` both
  "keeper"; after a keeper both "down"). Three floors; the third keeper is
  the bottom (`_end_run(true)`).
- **Monsters carry the stress test's mark** (`stress_copy`): no kill report,
  never shared or numbered, never respawned, pay nothing. Notice and leash
  `NOTICE` (the room).
- **A fall is not a death**: `Player._endless_catches_fall()` asks the
  "endless_run" and the "descent_run" group; `knock_out()` - 1 health,
  effects cleared, at the front, the run over.
- **The camera held to the room** (`CAMERA_LIMITS` on the player's
  "camera2d"): the room is bigger than the view (about 427 x 240 at the
  game's zoom), so it follows you, never past the walls.
- **Upgrades** (`descentboons.gd`, static, no class_name): Might, Iron Skin,
  Swift, Fortune (to 5), Berserk (once). Three hooks in player.gd -
  `get_damage_multiplier()` x `damage_factor()`, `effects_damage_scale()` x
  `taken_factor()`, `effects_speed_scale()` x `speed_factor()` - all 1 unless
  `active`; `clear()` at a run's end, a fall, and the run leaving the tree.
  No heals (the server takes back a heal it cannot explain).
- **The warrior's own** (the owner then: "start building"): Whirlwind
  (once - `_deal_melee_damage()` cuts with all four ways' boxes, each enemy
  once), Bloodletter (to 3 - `_try_damage()` opens a `Bleed` of
  `bleed_swings()` swings), Quick Finisher (once - `finisher_on()` every
  `QUICK_FINISHER`), Long Wave (to 3 - `_spawn_slashwave()` grows
  `hitbox_scale` and the wave's new `size_scale`, which `slashwave.gd`
  `_dress()` draws). All asked through `DescentBoons`, nothing off a run.
- **HUD** (`descenthud.gd`, layer 4 as the Endless's): a plate at the top
  (floor, its name, the room, gold), a dot a room with the keeper red, the
  upgrades taken, a banner each room, a toast for gold, the pick (three
  card buttons - clicks, no number keys: those are the hotbar's), the
  fade, the result. The keeper's health is its own bar, as every boss's.
- **The card** (`minigamescard.gd`): a Descent row for the owner
  (`shows_descent`): Go, playing a warrior (`class_now`,
  `CharacterData.active_class_id()`, `DESCENT_CLASS`), travels to
  "descent" / "descent_entrance" - another class reads `FOR_WARRIORS`;
  inside, Leave to town.

`_test_the_descent()` (testrunner_9). Each hook was watched failing when
broken: no Might on the character, no fall caught, the door's promise
ignored.

**And the whole suite hung, silent** (found running it for this): the
Google sign-in section's login menu prefetches the town
(`AreaRegistry.prefetch("elusion")`), and since 0.110.2 the section no
longer waits on the real server, so it ended mid-load - and the next
section's plain `load()` of every area met the town still loading in the
background: Godot's deadlock (arearegistry.gd). The section now waits
for the registry's loads to settle, and `_test_combat_bounds_match_the_game()`
asks `AreaRegistry.scene_for()`, which waits for a load in flight. Reproduced
with the two sections alone, fixed with the same. A test that leaves a
background load running must settle it before it ends.

### A tidier Descent plate, and waystones that explain themselves (0.134.3)

- **The Descent's plate** (descenthud.gd, A LIGHTER, TIDIER PLATE). The
  owner: "we need to upgrade this box and make more transparent and
  organized". See-through (PLATE_ALPHA 0.42, a thin soft gold edge), in rows
  PLATE_WIDTH wide: the title, floor and land, gold on the right
  (`gold_text`); the rooms' dots with `room_text`; a challenge's clock on its
  own line (`clock_text`); Ward and Fury side by side; the upgrades as chips
  in their rarity's colour (`boon_line` is an HFlowContainer now,
  `boon_chip()`, rebuilt only when they change). Pictured in the commit
  folder (hud_before_after.png).
- **Waystones** (waystones.gd PLAYERS DID NOT KNOW). The owner, of the map's
  row: "players have no idea how to teleport". A found stone's label says
  "Travel here from the Map" under its name (TRAVEL_LINE); finding one tells
  the player over their head (FOUND_NOTICE); the map's row is "Travel by
  waystone:" with cyan buttons for the found and dim outlines for the rest
  (mapscreen.gd `_waystone_look()`), and a line under it saying how
  (`waystone_hint`, WAYSTONE_HINT). `_test_the_waystones()` holds all three.
- **Wind slides you** (the same 0.134.3). The owner: "wind is still not
  sliding a player when hit". 0.134.2's 2.5 times a shove was 100 px in
  0.2 s, a jolt over before it was seen. Three things:
  - `StatusEffects.slide(body, times, seconds)`: a shove just started goes
    `times` as fast and slows to nothing over `seconds` (`shove_seconds`,
    which every ordinary shove sets back to SHOVE_SECONDS - still 40 px).
    The lands' gust and wind laser call `_wind_slide()`: GUST_SHOVE 1.4,
    WIND_SLIDE_SECONDS 0.6, 168 px against your walking.
  - A gust crossing you inside the touch gap (TOUCH_GAP 0.6, after any other
    hazard's hit) used to pass straight through - no hurt and no shove. It
    still cannot hurt you then, but it blows you along.
  - Standing still to attack (the mage's cast, the tank's, the healer's -
    `attack_locks_movement`) held you against a shove too: velocity zero,
    no push. `move_by_push_only()` (player.gd, and tank.gd's own loop) stops
    your walking and keeps the push. Still skipped: the one frame an attack
    starts on.
  `_test_the_lasers_bend()` measures the slide (172 px over 0.61 s), a plain
  shove (40 px), the gust inside the gap, and the two loops.
- **The readout tells a load from a spike** (the same 0.134.3; perfoverlay.gd
  LOADS ARE NOT HITCHES). The owner's screenshot after a fight: process worst
  241 ms, physics worst 22.5, frame worst 31.25, and "we need a way to
  increase my budget". The budget is a limit, not an allowance (12.5 ms is
  80 ticks a second; a bigger one is fewer ticks); the averages were 5% of
  it. What he could not tell was where the worst came from:
  - Every frame is a sample (`push_sample()`: length, fps, process, the
    physics ticks it ran and the last one's time, nodes made less freed,
    area, when), held back LOAD_BEFORE (4) frames. When the current scene
    changes (`mark_load()`), those and the next LOAD_AFTER (4) are a load:
    the "loads" row (how many, the last one's longest frame, the area it
    loaded), in no worst and no hitch; fps stays out of its worst for
    FPS_SETTLE_MSEC after one (the monitor averages a second).
  - Every hitch is kept, the newest SPIKES_SHOWN (5) under the readout
    (`spike_text()`): how long, when, where, which part took most of it -
    physics (ticks, the last tick's time), scripts + drawing, or outside the
    scripts (the graphics card, or a file loading) - and "+N nodes".
  - The frame row's worst is the longest real frame (`_worst_frame_ms`);
    it was the worst fps turned back into ms, and fps is averaged over a
    second. Labels are 10 wide ("after younobody"), and memory says "not
    measured in this build" rather than 0.0 MB (Godot counts it in a debug
    build only), with the graphics memory where the renderer says.
  `_test_the_readout_finds_its_spikes()` (testrunner_10). Pictured:
  readout_0134_3.png in the commit folder.

### A won room stays won (0.134.4)

The owner, in the boss arena with the way home open: "was chilling afk and
the bosses respawned also while the portal in the middle was open". Both
boss rooms have an enemyrespawner at 120 s, so a boss came back two minutes
after it died, round a winner standing by the teleporter - and in the arena,
a wave 1 boss came back during wave 3, a boss the gauntlet did not count.

- **The arena is one run a visit**: its respawner is `enabled = false`
  (bossarena.tscn). Leave by the teleporter and walk back in for another
  fight; the room is built fresh.
- **Once a victory teleporter opens, nothing comes back**
  (victoryteleporter.gd `keep_the_room_won()`, from `_appear()`): every
  respawner (enemyrespawner.gd joins `enemy_respawners` in `_init()`) is
  switched off, and a clock already running finds it off when it ends. The
  Crowned's room too.
- `_test_a_won_room_stays_won()` (testrunner_10): the arena's scene, the
  group, and a teleporter opening on a stand-in respawner.

**And the readout times each frame by the clock** (the same 0.134.4;
perfoverlay.gd TIMED BY THE CLOCK). His next screenshot: four Boss Arena
spikes, 98 and 100 ms among them, all "outside the scripts", and process
worst 267.6 ms with no frame that long. The numbers were wrong, not the game:
a frame's delta stops at 100 ms (at most 8 physics ticks a frame at 80 a
second, and the clock advances only as far as they go), and TIME_PROCESS /
TIME_PHYSICS_PROCESS are the worst of the last second, set once a second, so
a spike's own cost was never in its sample. Now `clocked_frame()` stamps
`Time.get_ticks_usec()` at this node's first `_physics_process` of a frame
(an autoload, early in the tick), its `_process`, and RenderingServer's
`frame_pre_draw` and `frame_post_draw`: PHYSICS (ticks, the worst one),
SCRIPTS, DRAWING (where a new effect's shader is built the first time it is
drawn), and WAITING, the rest. Checked in a rendered run: a 250 ms stall in a
`_process` read "262 ms - scripts 250.7 ms", one in `_physics_process`
"physics 180.3 ms, 1 tick", and the window's first frames "drawing 45.3 ms".
The physics and process worsts are the clock's too (loads left out).

### The Descent's ward ring at each class's feet (0.194.2)

- **The owner, on his mage in the Descent: "why douse character look like
  its floating?"** The ward's gold ring (`descentrun.gd` `_place_ward_ring()`)
  sat at one spot for everyone, `WARD_RING_AT` = 12 px under the origin -
  the warrior's feet (12.5) only. Mage and healer feet are at -1: they stood
  13 px over their ring. The tank's soles are about 18 px ABOVE its origin:
  its ring sat about 30 px under them.
- **The fix.** `DescentRun.ward_ring_at(player)` returns the class's own
  `aim_ring_feet()` - the spot each class already gives its aim ring
  (warrior 0,12.5; mage 0,-1; healer -1,-1; tank its orange ring's middle,
  about -0.5,-18). `WARD_RING_AT` is kept only as the fallback for a body
  that says nothing. The stack pips under the ring move with it.
- Test: `_test_the_ward_ring_at_each_class_feet()` (testrunner_14). The
  Descent's own ward tests (`_test_the_descent_is_kinder`,
  `_test_the_descent_together`) still pass.

