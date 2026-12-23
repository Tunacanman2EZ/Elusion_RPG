# Guide: combat

Covers elements, classes and their attacks, aim, monsters' behaviour, damage.
Search this file for a heading; do not read it whole.

<!-- The sections below are moved word for word from CLAUDE.md (0.194.5). -->

### Every hit on a player lands at half (0.93.6)

The owner, 28 Oct: "player needs to absorb more damage", "like take more
hits", and "players should absorb bullets and damage". `PlayerStats.HIT_TAKEN`
(0.5) multiplies every hit in `Player.damage_taken()`, beside the land's and
the effects' scales and before the defence tier, the armour and the
resistance take their shares - so twice the hits to fall, everywhere: bullets,
the swarm's touch, spikes, burns, another player's blow. Every hit on a
player goes through `damage_taken()` (nothing else writes a player's hp
down), so this is the one place. Health is the client's (E-9) and the server
is not asked; defence XP still trains on the hit as sent. Tune it there. The
checks that pin `damage_taken()`'s arithmetic (testrunner_3) carry the factor,
and one more holds it applied.

### Quicker: on the move, held attack, gold underfoot, smoother crowds (0.117.0)

The owner: "we need to speed up the game even more look into what we can
advance" - both smoother running and a faster pace - and "if runescape was
perfect 25 years ago out engine is not good enough yet". Measured first
(zz/perfbench.gd and friends): GDScript was cheap; the costs were the Big
Field's props, the Endless swarm's step, the Big Field's first entry, and
health bars. The pace: walking reset regeneration, the opening story played
at every sign-in, a sprint drained 15 a second, every swing was a click, and
a bag of coins was walk up, interact, interact.

- **Regeneration on the move** (player.gd): walking no longer calls
  `_set_active()`, so the idle wait runs while you walk to the next fight;
  attacking, casting and being hit still reset it. Stamina still waits while
  `_is_sprinting`. The server's heal check allows it: regeneration is what it
  allows for. **Not the tank, until 0.176.5** - the owner: "warrior seems to
  be the only char that regends while moving". tank.gd's own loop
  (`_handle_moving()`) still called `_set_active()` on every step, and the
  check here read player.gd's loop only. Walked through each class's real
  `_physics_process` for three seconds: warrior, mage and healer came back,
  the tank did not. Fixed; `_test_every_class_regenerates_walking()`
  (testrunner_14) walks all four.
- **Sprint drains 8 a second** (`sprint_stamina_drain_per_sec`, was 15).
- **Hold to attack on a desktop** (`_poll_attack_pressed()`): the attack
  action or the left button held swings again whenever the swing is ready,
  through the same `touch_attack_repeats()` / `touch_attack_ready()` a held
  finger uses, and `effects_let_attack()` still decides (frozen holds it).
- **The bar only while it matters** (baseenemy.gd `_paint_bar_shown()`, from
  the `engaged` setter, `_wire_healthbar()` and `_refresh_health_display()`):
  a monster at full health and after nobody draws no bar. The bars were 42 of
  186 draw calls in the Big Field at 1x, 179 of 433 at 4x.
- **The opening story once a character** (field.gd `story_key()` - the
  account and the character's name - `story_seen()`, `mark_story_seen()`, in
  ControlsPanel's seen file under `[story]`, read then written so the welcome
  survives). It played at every sign-in. And it says "Press any key to skip"
  (storyscene.gd `SKIP_HINT`, `_build_skip_hint()`).
- **Gold is taken by walking over it** (lootbag.gd
  `_take_coins_walked_over()`, `only_coins()`): a bag holding only coins - no
  item, no pet - is opened and taken by the nearest player after the spawn
  grace, once a bag (`_auto_tried`, so a refused take is not tried every
  frame), never while the loot window shows another, and through
  `_try_open()`'s gate, so only the killer's. Anything else in it waits for
  the interact key as before.

`_test_a_quicker_pace()` (testrunner_10); testrunner_2's welcome test holds
the story's once-a-character guard and the skip line.

**And smoother (the same 0.117.0).** Done by two helpers on copies, merged and
run together; neither changes what anybody sees or how anything behaves.

- **The Big Field draws only what is near the view.** buildbigfield.gd puts
  each wall and prop in a chunk of its group (crypt/walls/c3_2,
  crypt/decor/c3_2): a y-sorted Node2D at the origin, in the group
  "propchunk", for the 1,024 px square its foot stands in, with meta
  "reach" = all it can draw (`PropChunks.reach_of()`: pictures, lights at
  their brightest). Doors stay in crypt/doors - a door's path is its name on
  the wire. `src/world/propchunks.gd`, added by AreaRegistry like the
  sleeper, shows a chunk while its reach is within `SHOW_MARGIN` (128) of
  the view and hides it past `HIDE_MARGIN` (512), at most `HIDES_PER_LOOK`
  (4) a look; checked every frame and on `frame_pre_draw`, so a jump,
  arrival or zoom is seen before the frame is drawn. Hidden is only not
  drawn - walls still block. Measured: render CPU 1.1-2.5 ms a frame less;
  8 spots at 1x and 3x drawn before and after, 0 pixels differ. The
  regenerated scene has every other node, and every piece, as before.
- **The backdrop's cover is baked** on the Big Field's root
  (`MapBackdrop.BUILT_COVER`): its first visit 120-145 ms -> about 4 ms.
  Repaint the ground: rebuild. The Field is not chunked or baked
  (buildfield.gd `chunk_size` 0, `bake_backdrop` false) - switch both on,
  rebuild and measure when it needs them. Tests reach a group's pieces
  through `_crypt_pieces()` (the base).
- **The Endless's swarm step, the same to the bit for less.** A step of
  3,000 8.2 -> 6.8 ms (`_step` 5.0 -> 4.6, `_write_buffer` 2.5 -> 1.5,
  stand-ins 0.72 -> 0.66), of 1,500 4.1 -> 3.0. Most of the write was the
  insertion sort - slow on a crowd that passes itself and on every
  newcomer - so `_sort_order()` keys each slime by its feet and its place in
  the order (a Vector2) and the engine sorts: level ones keep their order.
  Nothing is made in a step (marks in arrays made once, not new arrays or
  dictionaries), a slime's cell is counted once, the clock read once
  (`_sway_msec()`), the buffer's still parts written once
  (`_write_still_parts()`). **Not done, the owner's call**: far slimes
  every other step (`_step` 4.6 -> about 2.8 ms) changes how they move.
- **Not done, and why**: dropping the Big Field's ground under the walls
  (at most 4.7% of cells, and the world map paints from them); baking the
  black past the map (460 KB of scene for 3-6 ms once).

`_test_the_big_field_draws_only_near_the_view()` and
`_test_the_swarm_steps_the_same_for_less()` (testrunner_10) - the second
steps the old code (`_SWARM_WAS`, kept as text) beside the new and compares
to the bit: **change the step on purpose and change `_SWARM_WAS` with it.**

**And the suite on Windows (0.117.1, 0.117.2).** The owner's first full run
of 0.117.0: 6,233 passed, 3 failed, none of them in code 0.117.0 touched,
and all three passing in the container in the same order. **A request to
the suite's address (127.0.0.1:5000, where no server runs) fails at once on
Linux; on Windows it holds its connection until its 10 s (`Api.TIMEOUT`) run
out**, and the pool has six (`ConnectionPool.MAX_LINES`):

- `_test_the_gm_panel_tidied_and_live()`: the panel's clock starts only once
  the open's dozen reads are done. 0.117.1 waited up to 60 s for them and
  still failed on Windows; since 0.117.2 the open's reads go to an address
  the game cannot use (`"suite-no-server"`, no http://), which the pool
  answers on the next frame everywhere, and the old address is put back
  once the clock is checked. 195 ms with every connection held.
- `_test_a_big_fight_is_cheap()`: the sleeper's round is every node in
  "enemies" in the tree, and ten from an earlier section were still there
  (8 of 40 slept in the first quarter). They are set aside for the round
  check and put back, and the run prints how many - **which section leaves
  them is still to find**, from that line (the 0.117.1 run left none).
- `_test_connections_are_kept_open()`: "three at once" read 3 answered,
  1 connection, all "true 200" - five connections still held by earlier
  sections' requests, so the three went in turn on the one left. Since
  0.117.2 it lets the pool empty first (up to 15 s). Reproduced in the
  container with five requests on a server that takes them and never
  answers: the old check failed exactly so, the new one passes.

### Enemies aim at the body, not the origin

The owner, 6 Oct (0.7.2): "walking up to the wall enemies dont attack". Every
enemy asked "can I see you" with a ray to the player's **node origin**, and
aimed its shots there too. The origin is not where the body is: the warrior's
`bodyshape` is 13 px below it, the tank's 16 px above, the mage's and healer's
a few px above. A warrior walked up into a north wall has its body touching the
wall and its origin 6 px *inside* it (a tank against a south wall, 8 px), so
the ray to it hit masonry, `_has_line_of_sight()` said no, and the whole pack
stood around holding fire.

**`BaseEnemy.target_point()`** is the body - `Targets.body_point()`, the
`bodyshape` node, or the origin for anything without one (a RemotePlayer
carries a `bodyshape` marker). Every sight check against the player and every
shot aimed at one uses it; the boss's `_aim_point()` and the stalker always
did. Distances, formation slots and facing still measure from the origin, as
they were tuned. `_test_enemies_see_a_player_against_a_wall()` builds a wall on
layer 1, presses each class's real body offset against it from both sides, and
fails if any enemy cannot see or will not shoot; it also fails on
`player.global_position` written into a sight line or a shot anywhere under
`src/enemies/`.

### The Electric Sprite pet's orb flew 80 px (0.11.5)

Found measuring every pet against a boss for the website's Boss Sim: from
90 px the Electric Sprite pet put nothing into the Crowned, every other pet
put its full rate. `petmagicprojectile.tscn` set `speed = 20` where every
other pet's shot flies at 300 (the script's default), and the orb lives 4 s,
so it went about 80 px. The pet picks a target up to `aggro_range` (280) away
and keeps it to 322 (`TARGET_KEEP_SLACK`), so from anywhere but beside its
target the orb faded out on the way, for as long as the pet existed. Nothing
logged; the pet just seemed to keep missing - the fire pet's mask
(`_test_collision_contract`) again, one number over.

- **The scene no longer sets it**: 300, the same as the rest. Measured after:
  the pet lands its shot every 2 s from 90 px, as the fire pet does.
- **`_test_pet_shots_reach()`** asks every pet scene whose shot flies (it has
  a speed and a lifetime - five of the seven; the vine and the Crowned's
  rupture are put down on the target) whether `speed x lifetime` covers
  `aggro_range x TARGET_KEEP_SLACK`. With the 20 back it fails naming the
  scene and the numbers.

Also in 0.11.5: **writing override.cfg logged an engine error per key.**
`Settings.write_display_override_to()` asked `cfg.get_value("display", key,
null)`, and a default of null is the same call as no default - so every key
the file did not have yet (all of them, the first time a player picks a
screen) printed "Couldn't find the given section ... and no default was
given" before the write went ahead. It asks `has_section_key()` first now.
The suite's display section attaches an `EngineErrorCounter` (a `Logger`
that hears every engine error, not only script errors) around the write and
fails if it hears one.

### Monsters with no death of their own break into pixels (0.16.0)

Only the Crowned (and the element bosses, which are instances of
`bossenemy.tscn`) has `death*` frames, and only the small poison slime has
`smalldeath*`. Every sprite, bush mage and bush sniper - 28 of the 48 enemy
scenes - was simply freed on the frame it died. The owner wanted the
website's arena to show each creature's death, facing down, and a creature
with no death cannot be shown dying; so the game got one first, and the
website plays it, recorded from the game.

- **`DeathBurst` (`src/enemies/deathburst.gd`)** is a picture, not the
  monster. `BaseEnemy._die()` and `net_vanish()` spawn it in the `elif` after
  the death-animation branch, then `queue_free()` exactly as before - the kill
  report, the respawner's clock, a gauntlet wave and the slot release do not
  wait on it. It copies the frame the sprite was showing (texture, offset,
  flip, the sprite's own material so an element's recolour is kept, the
  enemy's `body_tint`) into the enemy's parent at the enemy's transform, so it
  y-sorts where the monster stood. No group, no collision. `net_remove()`
  (taken away, not killed) leaves none.
- **What it shows:** `FLASH_SECONDS` of the frame overexposed by
  `BaseEnemy.HIT_FLASH_COLOR` (the killing hit's flash, which the old instant
  free never let anyone see), `WHITE_SECONDS` of a pure white shape, then
  `CRUMBLE_SECONDS` of that shape breaking into 2x2 squares of its own pixels,
  top first, lifting `LIFT` px, while single pixels are thrown up out of the
  hurtbox, white cooling to `Element.colour_for()` the monster's element. It
  frees itself when the last pixel lands: `DeathBurst.seconds()`, about
  0.95 s.
- **The white shape is a shader (`src/shared/death_crumble.gdshader`) on the
  copy, never on a monster's sprite.** baseenemy.gd's hit-flash note is why: a
  shader left on an enemy, with a state that can stick, was a mistake once.
  The copy is gone in a second.
- **`_bursts_on_death()`** says whether a monster bursts; `poisonslime.gd`
  says no for both forms (the small shows `smalldeath*` before handing to
  `BaseEnemy._die()`, the large splits).
- **Cost:** forty made at once 1.5-2.5 ms of CPU, a frame of forty running
  about 0.2 ms (measured with the container driver's `burstcost`;
  `_test_monsters_go_out_in_a_burst` holds them to a quarter and a tenth of
  the 33.3 ms frame). The test also kills a fire sprite and walks the
  burst through its timeline, checks the slime and the Crowned keep their own
  deaths, a mirror bursts on `net_vanish()` and not on `net_remove()`, and
  every bursting scene has a sprite and a hurtbox.

### The Field is the bullet-hell zone (0.22.0)

The owner, 11 Oct: the goal is "top down bullet hell hardcore survival", and
"set up field monsters to fire more projectiles small patterns and leave
large field as it is ... keeping rpg and bullet hell both well tuned" - the
existing Field, not a copy. Step 1 is the Bush Snipers.

- **The pieces.** `src/shared/bulletfield.gd` (BulletField): enemy bullets as
  packed arrays and ONE MultiMesh draw, no physics - an enemy bullet only has
  to hit this game's player. `src/world/bulletzone.gd` (BulletZone): one per
  area, the field plus the area's walls plus the player it hurts.
  `field.gd`'s `@export var bullet_zone` turns it on: true in field.tscn,
  false (absent) in bigfield.tscn, which shares the script.
- **A monster supports both with one branch.** `BulletZone.find(self)` is
  null everywhere but the Field, so the monster fires its ordinary projectile
  there. `BushSniper.fire_projectile()`: in the zone, `fire_volley()` - three
  orbs over 0.5 rad at 150 px/s, each 60% of the arrow (`FAN_SHARE`, the
  owner's "lower dps on projectiles") - and otherwise the arrow, untouched.
- **Shared as where and which way, never how hard.** The leader's sniper
  adds `{k: "b", id, x, y, a}` to its world (`MonsterSync.leader_bullets`);
  a follower's copy of that monster fires its own volley (`fire_volley`) with
  its own damage and element. Anything else in the message is ignored, like
  `safe_spike()`. The books (combatbook.py) read only spawn/die/gone, so the
  API needs nothing.
- **Unshaded, or invisible.** The Field sits under a CanvasModulate of
  (0.28, 0.3, 0.4). An orb drawn like everything else measured (71, 77, 102)
  at its white core; `render_mode unshaded` measured (255, 255, 255).
- **Not physics-interpolated (0.23.1).** The project interpolates physics,
  and on the desktop renderer an interpolated MultiMesh blends between
  buffers set on physics ticks; the orbs' buffer is set every frame from
  `_process`, which logged "MultiMesh interpolation is being triggered from
  outside physics process" in the editor. Off on the drawing node and on the
  MultiMesh (`RenderingServer.multimesh_set_physics_interpolated`). The
  browser build's renderer never showed it, nor did the suite.
- **And told where it is.** A MultiMeshInstance2D is culled by its mesh's
  box, which left alone sat around the world origin: the preview (an arena
  centred on 0) drew every orb and the real Field, 900 px from 0, drew none.
  `bounds` sets `custom_aabb`. Both of these only showed up by looking at a
  frame of the real Field - the suite passed either way until it checked.
- **The hitbox is the body**, `Targets.body_point()` with a 6 px radius (3
  until 0.25.3, when an orb could cross the middle of a sprite and miss),
  where every monster aims and what the walls stop - not the hurtbox, which
  the warrior carries 10 px higher. Damage goes through `take_damage()`, so
  armour, resistance, numbers and defense XP are what any hit gets.
- **Every orb that reaches you lands (0.25.3).** Until then, after one
  landed the rest passed through for `CHIP_MERCY` (0.2 s, then 0.1 s at
  0.23.1), and of several touching in one frame only the strongest landed.
  The owner, the third time: "i still want more projectiles to hit
  player". `CHIP_MERCY` is 0 and kept as the knob; above 0 it only passes
  through the frames after a hit. Each orb is its own `take_damage()`, so
  each is armoured, resisted and numbered. A dying player is not hit.
  Measured in the Field, a warrior among two snipers, a fire sprite, an
  electric sprite, a large slime and a mage for 25 s: standing still, 148
  hits became 294 (3,998 damage to 7,555); walking up and down, 43 became
  80.
- **Walls** are 8 px cells, solid where a point query on layer 1 finds a
  body (what the game's arrows stop on), built 12 rows a frame after loading
  (the whole Field is 200 x 164 cells, about 20 ms if done at once), and
  rescanned around a spike door when it rises or lowers.
- **The preview stays a preview.** `scene/prototype/bullethellpreview.tscn`
  (F6) uses the same BulletField and the pattern library in
  `src/prototype/bulletpattern.gd`; nothing in the game loads either.
- Tests: `_test_the_bullet_zone` (the Field is the zone and the Big Field is
  not, unshaded, the culling box, the element colour, flight, hits, mercy,
  catch-up along a curve, walls and a door, the sniper's fan in and out of
  a zone) and `_test_the_bullet_zone_is_shared` (the leader's "b", a
  follower's own damage, "r" and "v", nothing from an id it does not have).

**0.23.0: every monster in the Field fires its own shape.** The owner: "lets
do it", to the list of the other four.

| monster | in the Field | each orb |
|---|---|---|
| Bush Sniper | a fan of 3 | 60% of the arrow |
| Bush Mage | its vine as before, and a ring of 10 at 70 px/s with a GAP toward the player | 35% of the vine |
| Fire Sprite | a pincer: 4 orbs leave 0.45 and 0.9 rad wide and curve back to meet where the player stood | 50% of the fire orb |
| Electric Sprite | a chain: 5 down one line at 110 to 170 px/s, leaving together and stringing out | 50% of the electric orb |
| Poison Slime | small: a twin; large: a spray of 5 big orbs; and a ring of 12 as it splits | 60% / 45% / 35% |

- **One contract.** Every one has `fire_volley(zone, origin, aim, volley,
  reach)`, and `BulletZone` has the shapes (`fire_fan`, `fire_ring`,
  `fire_chain`, `fire_pincer`) and `base_damage()` / `share_of()`:
  `projectile_damage` when the .tres has one, else the shot scene's own
  `damage`, read once.
- **The wire grew two optional keys.** `"v"`, which volley (the slime's
  `"split"`; anything a monster does not have fires nothing), and `"r"`, how
  far (the pincer's meeting point, held on every screen to the sprite's own
  `PINCER_REACH_MIN..MAX`). Capped at `MAX_VOLLEY_NAME` / `MAX_VOLLEY_REACH`.
- **The pincer closes together.** The first version flew all four at one
  speed, and the wide ones, with the longer arcs, arrived later - a stream,
  not a pincer, and the test that waited for all four in one place never saw
  it. The widest flies at `PINCER_SPEED` and the others are slowed to take as
  long (`fire_pincer`'s docstring has the arc).
- **The split ring goes out before the large's death.** `_begin_split()`
  fires it ahead of `died.emit()`: the leader's "die" is what takes the large
  out of every follower's list, and a "b" behind it found no slime to fire.
- **The mage's ring has its gap toward you.** The vine already punishes
  standing where you are; the ring punishes the panicked sidestep.
- **Recorded in the real Field**, the player among the five dark monsters:
  about 190 orbs on screen at once, every element its own colour.
- Tests: `_test_the_field_volleys` (each monster's shape, count, share and
  element; the mage's vine still raised; the pincer leaving wide and all four
  meeting; the chain's speeds on one line; the slime's three; the leader's
  "r", and its "b:split" ahead of "die").

**0.24.0: the artist's shots fly again, and the orbs ride with them.** The
owner, watching the sprites and slimes fire only orbs: "for slime and sprites
i want the projectiles to be their art we are not taking away from my artists
art but adding to it". And of the sniper: "i want the orbs to spin in a circle
around the arrows", then, of the helix that came of it, "if only the arrow
hits its pointless howabout the vortex stays but it sprays bullet like a < if
the arrow fired left".

| monster | the artist's shot | and the orbs |
|---|---|---|
| Bush Sniper | its arrow, slowed to 160 px/s | a helix of 2 winding 12 px either side (35%), and a wake: a pair every 0.08 s flying back and out, a < behind an arrow going left (20%) |
| Fire Sprite | its fire orb, down the middle at reach / the pincer's time | the pincer, closing round it as it lands |
| Electric Sprite | its electric orb at 170 px/s | the chain behind it |
| Poison Slime | small: its arrow at 140; large: its acid ball at 90 (150 since 0.25.0) | between the twin; in the middle of the spray |

- **The shot hits for its full damage, as it always did;** the orbs are the
  shares above. The mage's vine and the slime's split were already the art.
- **Sent once.** The shot is part of the volley, so
  `spawn_projectile_node(shot, at, false)` does not also send it as a "p":
  each game's own `fire_volley` fires it, from the one "b".
- **The sway** (`BulletField.spawn_swaying`, `_sway_side` / `_sway_along`):
  a bullet drawn weaving about the point it is flying, a function of age so
  every screen agrees. Side alone is the helix; side and along equal would
  be an orbit. `position_of()` is where it is drawn and hits;
  `anchor_of()` the point it weaves about.
- **The wake** (`src/world/bulletwake.gd`) is a child of the arrow, so it
  sheds only while that arrow flies and stops where it stops - a wall, a
  body, its lifetime. Each game's own arrow sheds its own.
- Tests: the sniper's arrow, helix and wake and its plain arrow outside a
  zone; the leader's arrow not sent as a "p"; the follower's arrow and helix;
  each sprite's and slime's own shot with its volley.

**0.25.0: the large slime controls the floor.** The owner: "slimes are not
dangerous enough ideas?", and of the list, "2 and 3" - the mortar and the
settling acid. Every slime shot had been aimed where you were, so a sidestep
beat all of them.

| the large slime's | what it does | each orb |
|---|---|---|
| spray (turn 1) | its acid ball at 150 px/s, and 5 big orbs leaving at 150 that slow evenly to a stop where you stood (`SPRAY_REACH_MIN..MAX`) and lie there 3 s as mines | 45% |
| mortar (turn 2) | its acid ball LOBBED over everything onto your spot, marked on the floor as it flies; 1 s later: the full acid ball on the spot, a ring of 8 settling 40 px out, and the acid puddle | 100% on the spot, 35% the ring |

- **Settling** (`BulletField.spawn_settling`, `_brake`): a bullet slows evenly
  from v to rest over d px - a brake of v²/2d, taking 2d/v - and lies there
  until its life is up, fading over the last `FADE_SECONDS` (0.75, the
  puddle's own fade). The step is exact however the frames fall: the frame's
  average speed times its length, or v²/2·brake in the frame it stops.
  `fire_fan` and `fire_ring` take `stop_at` for it; `SETTLE_LINGER` is 3 s.
- **The lob** (`src/world/bulletlob.gd`, `BulletZone.fire_mortar`) carries the
  artist's acid ball sprite - taken off the element's ball scene by
  `poisonslime.gd`'s `_lob_art`, tinted and recoloured as a shot of that
  slime's is - along a parabola, drawn up to twice its size at the top, with a
  shadow under it. Nothing touches it in the air. The crater's edge is drawn on
  the floor from the moment it leaves and fills in as it falls.
- **The puddle is the one the ball always left** on a hit
  (`Puddles.scene_for`), so a mortar leaves the same acid, in the same
  element, that the straight ball does.
- **The two shots take turns** (`_mortar_next`, the leader's), the spray first.
  The mortar is `"v": "mortar"` on the wire, and both carry `"r"`, held on
  every screen to `MORTAR_REACH_MAX` / `SPRAY_REACH_MIN..MAX`.
- **The ring leaves from 12 px out** (`BulletLob.RING_STARTS_OUT`), past the
  impact's reach on a player at the spot. Since 0.25.3 every orb that
  reaches you lands, and a ring born on the spot added eight hits to the
  acid ball (watched: 55 and eight 19s). The spot is the ball's; the
  crater is for whoever was near it.
- **Recorded in the real Field** with two large slimes: the sprays settle in a
  wall across the player's spot, and each mortar leaves a ring of mines round
  a puddle.
- Tests: settling exact under uneven frames, three quarters of the way at
  half its time, lying 3 s and fading, spent on contact; the spray settling
  where the player stood; the mortar's art, its spot, its arc, its landing
  (impact + 8), the crater at 40 px, the puddle in its element, the hit on a
  player who stayed, the turns; the leader's "r" and "v": "mortar"; the
  follower's lob and its range, and its spray settling at the leader's "r".

### How fast a character moves (0.25.1)

A walk is `speed + (agility - 1) * PlayerStats.AGILITY_SPEED_PER_LEVEL`
(player.gd, and tank.gd's own copy), where `speed` is the class's
`CLASS_SPEED` (warrior 200, mage 165, tank 160, healer 140); sprinting
multiplies it by `sprint_speed_multiplier`.

- **1 a level and 1.5x since 0.25.1; 10 and 2x before.** The owner: "at level
  99 max speed chars are way too fast especially with the option to run". A
  level-99 warrior walked 1,180 px/s and sprinted 2,360, past every orb in the
  Field; now 298 and 447. Every class at 99 is about half again its agility-1
  speed.
- **Both numbers are the server's too.** `"agility_speed"` and `"sprint"` in
  gamedata.json are what the presence server's combat book judges a walk
  against (gamedata.py `combat_bounds()`), so a change goes through the
  exporter and the API's copy of gamedata.json. A server still holding the old
  numbers only judges more loosely, never wrongly.
- Agility XP for ground covered is per 1,000 px, so a slower walk trains it a
  little slower at high levels; the sprint's per-second XP is unchanged.
- Tests: the export agrees with the code in both places a walk is worked out,
  and a level-99 warrior walks 298 and runs 447.

### The healer aims from the middle of its body, and shows it (0.26.0)

The owner: auto fire "is broken between flipping from left auto fire to top
left and right to top right where as bottom directionals are fine", and the
fix the owner proposed: "a small circle under the character with a ball in
it ... the ball would move when player clicks on the screen to show the
accuracy of aim" - "the same thing as games that show directional movement
with the circle around the character".

- **The stream left from the feet.** healer.gd aimed and spawned from the
  node's origin, which is the healer's feet; the picture is drawn 15 px above
  them. A cursor level with the chest was 10 to 20 degrees up from the feet,
  and a stream aimed up and across left the feet and crossed the healer's own
  body on its way out - the upper diagonals - while one aimed down left from
  below the body and looked right. `AIM_FROM` (0, -16), the hurtbox's height,
  is now where a shot is aimed from (`aim_origin()`, `aim_direction_to()`),
  where the orb is placed, and where the others' picture of it starts.
- **The aim ring** (`src/characters/aimring.gd`, `AimRing`): an ellipse on the
  floor round the feet (18 x 8 px), the healer's first child so it draws under
  the sprite, with a ball at the aim's angle that reads the same
  `aim_direction_to()` the shot does. The ball is drawn on a child at
  z_index 1, because aiming up puts it on the far side, behind the legs. Both
  are unshaded (the Field's CanvasModulate turned the first one grey), and
  brighten for a moment as each shot leaves. Hidden when the healer dies.
- Not in the tree in the suite (player.gd's _ready() is the camera, the pets
  and the save): `_test_the_healer_aims_from_its_middle` positions a healer
  instance, calls `_add_aim_ring()`, and reads the spawn from the source. With
  `AIM_FROM` back at the feet, two of its checks fail.
- **The warrior has one too (0.27.0)** - the owner: "add to warrior also".
  The ring's helpers moved to player.gd (`_add_aim_ring()`, `aim_ring_feet()`,
  `_point_aim_ring()`, `_aim_ring_fired()`), and a class that aims at the
  cursor calls them. The warrior's origin is already the middle of its
  picture (sprite 3 px above it, feet 13 below), so it aims from there as it
  always did - now through `aim_direction_to()`, which the swing and the ring
  both read; its ring sits at (0, 12.5), a hair above the sprite in its
  y-sorted body so the ring draws first. It brightens on every swing. Mage and
  tank had none until 0.33.0 (below).
- **The mage and the tank (0.33.0)** - the owner: "meant mage and tank just aim
  ring". Both attack a POINT (the spell at the cursor; the stick where it
  lands, `tank.dynamite_landing()`, up to 150 px toward the cursor), so they
  point it with `_point_aim_ring_at(point)`: the ball on the line from the
  middle of the ring to that point. The tank's body is y-sorted with the
  picture placed well above the feet, so a ring at the feet would draw over
  it: `aim_ring_placed_at()` puts it a hair above the picture (drawn first)
  and `AimRing.drawn_at` draws it down at the feet. **The mage's body is not
  y-sorted since 0.68.1** - its picture sat 19 px above its feet, and a
  y-sorted body sorts every picture by the picture's own height against the
  whole world, so a mage walked up to a wall sorted 9 px behind the wall's
  foot and the bricks were drawn over it (the owner's screenshot: "big error
  on walls"). Unsorted, the mage sorts at its origin (its feet), and its ring
  at (0, -1) is simply its first child, drawn under the robe by tree order.
  `_test_every_class_stands_in_front_of_a_wall()` works out every class's
  sort height walked up to a wall from its own scene. The tank already wears an orange ring at its feet (tank.tscn's
  `ring`, smalltankring.png - not the aura's fire ring), so its ball rides
  that one: `aim_ring_radii()` is its size, measured off the art
  (`OWN_RING_HALF` 31.5 x 16.5 frame px round `OWN_RING_FROM_FRAME_MIDDLE`,
  times the node's 0.9), and `aim_ring_has_line()` is false. It flashes on a
  cast, a throw and the aura switched on. `_test_the_mage_and_tank_aim_rings`
  measures the orange ellipse off the PNG, so redrawn art fails a check.

### Every monster shows who it is after: a red ring and dot (0.28.0)

The owner: "i want the same ring for enemies but with a red dot and we will us
detection to make the dot aim to the player".

- **`ThreatRing`** (`src/enemies/threatring.gd`) extends `AimRing`, whose size
  and colours became instance vars (`radii`, `ring_colour`, `ball_colour`) for
  it. `BaseEnemy._ready()` puts one on every monster, bosses included
  (`ThreatRing.on(self)`, first child so it draws under the monster), and
  `_trigger_attack()` makes it flash. Sized from the monster's own shapes:
  centred 4 px below `bodyshape`, as wide as the larger of that and the
  hurtbox (1.8 x / 0.8 x the radius, at least 8).
- **The detection is the monster's own.** The ball points at `player`, the
  body BaseEnemy chases and shoots at (its `bodyshape`, `Targets.body_point`),
  so in a group it shows which of you it picked. It shows only while that
  target is within `leash_range`, measured as BaseEnemy measures it (origin to
  origin) - past it the monster walks home - and not while gated, frozen
  (`is_physics_processing()`, the welcome story) or dead. Dim (45%) while it
  only chases; full red once you are inside its `attack_range`. A bush mage's
  leash is 1,500, so its ring is up from far off: that is how far it chases.
- **A follower's copy** (`net_mirror`) has no target of its own; its ring
  points at the nearest player (`Targets.nearest`).
- `_test_monsters_show_who_they_are_after` runs a darkbushsniper out of the
  tree with a ZoneDummy target **in** the tree - out of it the dummy's body
  position is cached after the first read and never moves. The sniper's `hp`
  is set by hand, since its `_ready()` never ran. Dropping the ring from
  `_ready()`, the leash check, the frozen check or the dimming each fails a
  check.

### How far things reach: the warrior's reach, a monster's detection (0.29.0)

The owner: "now we need one for range on warrior like distance for attack and
enemies so i can see their detection range so a much bigger circle"; asked
when a monster's should show, "Always, faint".

- **`RangeRing`** (`src/shared/rangering.gd`): a dashed line on the floor at
  a distance. Dashed where the aim rings are solid - an aim ring says which
  way, a range ring how far. **Not squashed**: the game measures distance the
  same every way (`distance_to`), so the line is a world-space circle. It
  takes four reaches (left, right, up, down) and blends between them
  (cos^2 / sin^2), exact straight out each way; a circle is the four the
  same. Unshaded; `fired()` flashes it.
- **A monster's detection** (`ThreatRing.sense`, node "detectionring", the
  monster's second child after the red ring): a circle round its origin, where
  BaseEnemy measures from. Shown whenever it could notice anyone (not gated,
  frozen or dead). In 0.29.0 it was the `leash_range`, faint, brighter once
  the monster was after someone - 400 to 500 px, wider than the screen at the
  default zoom (427 x 240 world px), and the owner's next word was "now fix
  monster leash and radius". Since 0.30.0 it is two lines - see below.
- **The warrior's reach** (`warrior.gd`, node "reachring", round its origin):
  **a mythic's only (0.29.1).** With the Double Axe, `mythic_reach()` gives
  `SpinningAxe.MAX_THROW + HIT_RADIUS` (190); with anything else it is 0 and
  the ring is hidden. 0.29.0 also drew the sword's reach, read off its four
  hitboxes (31 left, 32 right, 25 up, 28 down - about the warrior's own
  width), and the owner: "that small circle for warrir for range with that
  weapon is not needed". Refitted in `_on_gear_changed()` (through
  `_show_reach_for()`, which the suite calls without equipping), flashed by
  every throw, hidden while dying. **The slash wave has no line**: it flies
  until it hits a wall or leaves the screen (slashwave.gd's
  VisibleOnScreenNotifier2D), so its range is the camera's.
- `_test_how_far_they_reach`. Taking out the warrior's ring, showing it for
  the sword, squashing the circle, dropping the detection circle, its
  brightening or its hiding each fails a check.

### Monsters notice you close and chase you far (0.30.0)

The owner: "now fix monster leash and radius"; asked, "Notice close, chase
far". Until now one number, `leash_range`, was both how close you could come
before a monster came for you and how far it followed - so it noticed you from
off the screen (400 to 500 in the Field, 1,500 for a bush mage).

- **`notice_range`** (BaseEnemy, 250 by default): it comes after you once you
  are this close, origin to origin. **`leash_range`** is unchanged: once after
  you it keeps on until you are further than that, then walks home and has to
  notice you again. **Being hit** notices too (`take_damage()` sets it), so a
  shot from outside 250 is answered. `notice_reach()` is the smaller of the
  two, so the Big Field's 250 leashes keep their 250.
- **`engaged`** holds it; `keep_after(dist)` is the one rule (notice inside
  `notice_reach()`, let go past `leash_range`). BaseEnemy's
  `_physics_process()` calls it and, while not after its target, looks for a
  nearer one on the retarget clock - so with several players it notices
  whoever walks up first. bushmage.gd (its own AI) calls it the same way.
- **Bosses notice as far as they chase** - `BossEnemy.notice_reach()` returns
  the leash, as before.
- **A slime's twin and its smalls** inherit `engaged` (`_spawn_slime()`): a
  large splits because it was hit, and four smalls that had to notice the
  shooter afresh would stand about.
- **Followers' copies** run no AI; threatring.gd applies `keep_after()` to the
  player nearest a copy, and a hit on it sets `engaged`, so its ring and
  circle follow the same rule. Nothing new is sent between games:
  `notice_range` is the class's own, the same in every game.
- **The circle** (threatring.gd `_sense()`): not after anyone, `notice_reach()`
  and faint - cross it and it comes for you; after someone, `leash_range` and
  brighter - get past it and it lets you go.
- `_test_monsters_notice_close_and_chase_far` runs a real darkbushsniper's AI
  in the tree with a stand-in player at 320 (not noticed), 240 (noticed), 470
  (still after you), 700 (let go) and 380 then hit (noticed).
  `_test_how_far_they_reach` checks the circle's two lines. Putting the notice
  back to the leash, dropping the hit, never letting go, or drawing the circle
  at the leash each fails a check.

### Monsters walk in between attacks, and the rings have switches (0.31.0)

The owner: "i want enemies to actually chase the player closer while attacking
and add the option in options to enable veiw of the circles or disable".

- **Pressing in** (BaseEnemy `_handle_combat()`, `press_reach()`): a monster
  used to stop the moment you were inside `attack_range` (200 to 280 px) and
  shoot from there for the whole fight. Now, between attacks
  (`attack_ready` false), out past `press_reach()` it keeps walking toward its
  slot (`_chase_slot()`, the chase it always had); inside it, it holds as
  before. It still attacks the moment it is ready, from wherever it stands.
  `press_reach()` is `PRESS_SHARE` (0.5) of the attack range, but never inside
  where it would turn and flee - `flee_range * FLEE_RELEASE_FACTOR +
  PRESS_CLEAR` - or a kiting archer would walk in, flee, and walk in again:
  sniper 110, sprite 140, fire sprite and large slime 120. **Bosses hold their
  spacing** (`BossEnemy.press_reach()` is the attack range; melee_range
  decides swing or cast). The bush mage runs its own AI from a 36 px ring and
  was already close.
- **Two switches in Options, under RINGS** in the right-hand column (the left
  was already the taller, and the panel is drawn at 600 px - the suite checks
  it still opens at that): `aim_rings` (your aim ring, player.gd
  `_point_aim_ring()`, and each monster's red ring, threatring.gd) and
  `range_circles` (each monster's detection circle, threatring.gd `_sense()`,
  and the warrior's mythic reach, warrior.gd `_reach_ring_shown()`). Both on
  by default; read where each ring decides whether to show, every frame, so a
  change shows at once. What each covers is in the rows' tooltips.
- `_test_monsters_walk_in_between_attacks` runs a darkbushsniper's AI in the
  tree: between attacks at 190 of its 200 it walks in, and inside its 110 it
  holds. `_test_the_rings_have_switches` turns each off and on. No pressing,
  or a ring that ignores its switch, each fails a check.

### The mage's off hand: tomes, wands and grimoires (0.32.0)

The owner: "i noticed mage hass no offhand can we check clockworks art for
something of the sort", then, shown what the pack held, "tombs grimoires and
off hand wands i can make them special later but give them some stats".

- **The art is Caio's** (Clockwork Raven), from the owner's copy of
  **Premium - Raven Fantasy Icons** on his desktop - the pack every item icon
  already came from. Its full 16 px sheet (`Full Spritesheet/16x16.png`, 16
  across, 516 rows) is where each icon was cut: tomes from the magic set
  (row, column) iron (105,2), jade (108,12), cobalt (105,3), amethyst (109,5),
  ember (108,3); wands from each tier's own weapon block, the short wand beside
  the staff - (281,1), (301,1), (291,1), (296,1), (286,1); the grimoires from
  `New updates/Epic Weapons 3` (row 1, columns 6-8). In `art/pack/armour/`,
  the private submodule, like every other item icon.
- **Thirteen items in the shield square, mage and healer** (`data/items/armour/`):
  `<tier>tome` (armour + mana), `<tier>wand` (damage % + mana), each on its
  tier's shield rung - same tier, level and price - and `arcanegrimoire`
  (damage), `verdantgrimoire` (health) and `sapphiregrimoire` (mana), tier 5,
  level 22, 22,800 gold, a little past the ember pair. Tomes 2/4/6/9/13 armour
  and 5/10/16/24/34 mana; wands 1/2/3/4/6 % and 3/6/10/14/20 mana.
- **The store** sells iron to amethyst, beside each shield; the ember pair and
  the grimoires drop, like all ember gear. Drops need nothing new: the server
  picks a tier's gear evenly from gamedata.json, so these join their tiers'
  pools once the API has the new catalogue.
- **The server must have the new gamedata.json before anyone can be given
  one** - equip, shop and loot all read it. The API's `test_equipment.py` and
  `test_economy.py` check the mage wears them and nobody else does, the
  grimoire's level, the shelf and the drop pools.
- **The healer wears them too (0.32.1)** - the owner: "and the healer?". It
  had no off hand either, and cloth (robes, hoods) was already shared by the
  two, so `required_classes` is `["mage", "healer"]` on all thirteen rather
  than a second set. Warrior and tank keep their shields.
- `_test_the_mage_has_an_off_hand` reads the .tres as text (so a clone checks
  the numbers too), the store, gamedata.json, and with the pack the icons
  (16 px) and the registry. A flat wand tier or a tome a third class can wear
  each fails a check.

### The tank's aura burns on the ground (0.34.0)

The owner, with a picture of the lit aura: "i want us to elavate the animation
by adding effects and born on the ground", and, asked how the ground should
burn, "Both" - the floor inside the ring glowing with small flames while it is
lit, and the ground it passes over left scorched, with dying embers, for a few
seconds.

- **`AuraBurn`** (`src/characters/auraburn.gd`), put on by `tank._ready()`
  (`AuraBurn.on(self)`), follows the `firering` sprite's visibility - no new
  calls in tank.gd's aura code. Lit, it fades in over 0.3 s and out over 0.6:
  the ring made unshaded (fire in the dark) with a small pulse; a pixel-banded
  additive glow on the floor inside it (brightest by the flames, spilling a
  little past); a flickering `PointLight2D` in a dark area only (an area with
  a CanvasModulate), switched with `enabled` so Settings' "simple" lighting
  still hides it by `visible`; flames (a 3 x 7 spark like the ring's own) off
  the floor inside, and embers off the ring's line (`CPUParticles2D`, unshaded).
- **Placed above the fire ring's own sort point** (its frame is placed by the
  top-left corner, 131 px up) so the y-sorted tank draws it first: the glow
  under the ring's line (added on top, it turned the line white in the first
  recording) and under any monster standing inside the ring.
- **Measured off the art**: the fire ring's line runs 51 x 30 frame px round
  (64, 83) of its 128 px frames, times the node's scale - about 75 x 43 round
  (-0.9, -12), which is the aura's own capsule within 2 px.
- **`ScorchMarks`** (`src/world/scorchmarks.gd`): one per area, a child of the
  area's `ground` layer, so it draws with the floor in every scene (field,
  bigfield and elusion have the ground at z -10, boss and bossarena at 0 in
  tree order). Patches are 8 seeded pixel blots, 16 to 30 px, dark for 1.4 s
  and gone by 4.5, each with 2 to 4 embers that cool within 2.6 s; at most 140.
  The burn lays 4 a second standing and one per 7 px the ring moves (a jump
  past 64 px is not a walk), anywhere on the floor inside the ring, and none
  where the ground has no tile - water showed through there in town.
- **Remote tanks too**: `remoteplayer.gd`'s `_build_body()` puts one on the
  copy's `firering` and rebuilds it with the body.
- `_test_the_tank_aura_burns` uses the real tank scene with its script taken
  off (no player _ready()), measures the ring off the PNG, and checks the
  glow, light, particles, scorch rates, fade, cap and the no-floor rule. Each
  was broken on purpose to see it fail.

### The mage's spell, with effects (0.35.0)

The owner: "time to give the mages attack some effects", and of the four
offered for the ice stalagmite, all four.

- **Motes off the staff** (`src/characters/castsparkle.gd`, `CastSparkle`):
  a one-shot burst round the staff's gem and a streak toward where the spell
  goes, whole-pixel and unshaded, frost for the stalagmite and embers for the
  Meteorite's meteor. The gem's place per facing (`CastSparkle.GEM`, from the
  middle of the picture) was measured off the first frame of each attack
  animation in mage.png - the suite measures it again. mage.gd's
  `_cast_stalagmite_drop()` throws one on every cast; remoteattacks.gd throws
  one for a picture of somebody else's mage (`facing_of()` reads the facing
  off the picture's animation; a double meteor's second throws none).
- **The frost ring and the shadow** (spelltargetcircle.gd): the red
  antialiased 2 px circle became a 1 px ice-blue ring with a faint band inside
  and six glints, frosting in as the spike falls, and the meteor's pixel shadow
  (`Blast.shadow_texture()`) growing under it - both timed off the animation
  (`fall_progress()`, `after_progress()`), fading after the impact. Still
  exactly the hit (`circle_radius` 18, the collision shape's).
- **The shatter and the frost** (blast.gd, a third kind, `&"stalagmite"`):
  spawned on IMPACT_FRAME beside the spell, a cold flash, a ring of air, mist,
  ice shards and glints, the smallest camera shake (0.6 px, 0.1 s - a mage
  casts every half second; none for a picture), and `frost_texture()` left at
  z -2 that glints (unshaded twinkles) and melts - it fades and draws in to 70%
  over the last 40% of MARK_SECONDS.
- **`Blast.disc_texture()` caches by colour too.** The key was the size alone,
  so two discs of one size in different colours were whichever was made first
  - a smoulder's glow could come out a crater's, and the cold flash a hot one.
- `_test_the_mage_spell_effects` measures the gem off the art and checks the
  burst, the palettes, both casters, the ring's timing, the shatter's parts,
  the cold flash, the shake, the frost and its melt, and the cache key. Each
  was broken on purpose to see it fail.

### The mage's spike finds its mark, and the third cast drops three (0.70.0)

The owner: "mage is the weakest of all my chars ... a single ice spike is
kinda lame". The spike lands a third of a second after the cast
(`IMPACT_FRAME` 4 at 12 frames a second) on an 18 px circle, so a monster
walking at 60 px/s was 20 px on by then and most casts at anything moving
missed - the class's designed dps (20/s against the warrior's 24/s) was a
ceiling it rarely reached.

- **The spike finds its mark.** `Mage.spike_marks()`: the nearest monster
  within `SPIKE_SEEK_RADIUS` (48 px) of the aim that the mage can see
  (`can_hit()`) and that can be aimed at. The spike starts on its feet and
  follows them down (`spelltargetcircle.gd` `target`, `follow()`), letting
  go at the strike, or when the mark dies, sleeps or goes behind a wall.
  Nothing near the aim: it lands where it was aimed, as before.
- **The third cast drops three** (`TRIPLE_EVERY` 3, `TRIPLE_SPIKES` 3): the
  mark first, then the next nearest monsters within `TRIPLE_REACH` (110 px)
  of it, or round it `TRIPLE_SPREAD` (44 px) out when there are none.
- **One spike a monster a cast.** The spikes of a cast share `struck`, so a
  monster under two of them takes one. One monster takes no more than it did,
  and the server's bound on a mage (`gamedata.combat_bounds()`, a hit a cast)
  still holds with no server change. The damage is rolled once a cast.
- `_test_the_mage_spike_finds_its_mark()`.

### The mage's kit: a heavy spike, a critical one, and ice shards (0.71.0)

The owner: "mage needs to be strong enough to kill enemies at level 1", and of
how: "consumes more mana deals more damage i was thinking more projectiles
maybe a critical projectile also maybe some ice bullets that spin in a circle
around the ring". A level 1 mage's whole bar of 250 was 144 damage (15 mana
for 9), short of one Wind Sprite (233); the healer got five times as much out
of a point of mana.

- **The heavy spike.** `spell_mana_cost` 20, `damage_per_magic` 30,
  `spell_cooldown` 1.0 (it was 15, 9 and 0.45): a bar is 360 damage, a sprite
  about eight casts. 30/s is a quarter above the warrior's swing alone and
  under its swing and wave. Every staff and the Meteorite scale with it
  (THE LADDER in the API's `test_equipment.py`: a staff adds what the sword
  adds, times 30/24): 25 / 40 / 60 / 88 / 125, Meteorite 175.
- **The critical spike** (`CRIT_CHANCE` 0.2, `CRIT_MULT` 2): one cast in five
  hits twice as hard, drops the third cast's three spikes too and shatters
  `CRIT_SHATTER` (1.6x) wider. Rolled once a cast (`rolls_critical()`); the
  owner panel's "Always roll the 10%" makes every cast one. `crit_chance` on
  the mage is the roll a test pins. Others see it too
  (`RemoteAttacks.FLAG_CRITICAL`, 128).
- **Gold, as every class's big roll is.** The owner: "we need that critical to
  be gold like the other chars" - "well the spike gold". The spike's art is
  turned gold by `element_recolour.gdshader` (hue `CRIT_HUE`, its shades
  lifted by the shader's `value_lift`, 0 for every monster, so it is not
  brown); its ring and glints are gold, its shatter tinted `CRIT_TINT`, its
  shards the warrior's gold orbs (`BladeOrb.GOLD`), and its numbers big and
  gold (`BaseEnemy.take_critical_damage()`, `FloatingLabel.Type.CRITICAL`,
  appended, in the healer's double's gold, at 0.85 scale).
- **The ice shards** (`src/projectiles/frostring.gd`, preloaded, no
  class_name): as a spike strikes, `SHARDS` (6) ice blade orbs appear
  `ORBIT_PAD` (6 px) outside its frost ring, spin round it for
  `ORBIT_SECONDS` (0.5), then fly out `SHARD_REACH` (70 px) at
  `SHARD_SPEED`, each for `SHARD_SHARE` (0.2 since 0.71.1; 0.4 before) of
  the spike's hit. They break on walls, none starts past one, a picture of
  somebody else's cuts nothing, and the ring is gone by `MAX_SECONDS` (3).
- **Every shard hits what it touches, and is spent on it (0.71.1).** The
  owner: "the spinning balls are not hitting the enemies, really we need to
  increase the amount of times a enemy can be damaged and make sure bullets
  are absorbed by impacts". In 0.71.0 the shards shared the spike's "one hit
  a monster a cast", so they spun through the spike's own mark untouched. Now
  a shard hits any monster it touches and pops there; a monster takes
  `SHARD_HITS_EACH` (2) shards a cast after the spike, counted across the
  cast (`BladeOrb.cast_hits` / `cast_hits_each`, the spike's `shard_hits`),
  and one past that is still absorbed, for nothing. A monster takes up to
  three hits a cast, 1.4 spikes' worth.
- **One caster's count.** `struck` and `shard_hits` are one mage's cast:
  four players on one monster each land every hit (the owner: "if 4 people
  are attacking 1 monster i do not want only 1 persons attack to register";
  monstersync.gd sends each follower's hits to the leader, and each helper
  reports their own kill).
- **The server's bound** (`gamedata.combat_bounds()`) takes every cast
  critical and every monster two shards: `crit_chance`, `crit_mult`,
  `shard_hits_each` and `shard_share` are exported with the class. **Deploy
  the API with the game**, or the bound is short.
- `_test_the_mage_kit()`.

### Bullets that fly true (0.72.0)

The owner: "we need to upgrade bullets to be way more refined darza managed
this ability nicely" (Darza's Dominion, a co-op bullet hell), and of what was
offered: shape and flight, hitboxes and rules, and the monsters' bullets too.
His own art only - nothing new is drawn; what flies is turned and drawn
longer.

- **They face where they fly.** The healer's orb streams its flame behind it,
  the art's tip back along its path, turning with the weave and the homing
  (`turretprojectile.gd` `_face_flight()`; it never turned before). Blade
  orbs - the warrior's fans and burst, the mage's ice shards - are drawn
  `BladeOrb.STRETCH` (1.25 x 0.85) along their flight and round when still
  (`face()`; a carried shard along its ring, `stretched_still`). The Field's
  bullets are drawn `STRETCH_LONG` x `STRETCH_SHORT` along their velocity,
  curving ones turning with it (`BulletField._shape()`, `shape_of()`); one
  slower than `STRETCH_SPEED` is round and square, because a round orb turned
  a little is only its pixels made ragged. Arrows and the fire, electric and
  acid orbs already turned to their heading.
- **Hitboxes match the art.** Electric orbs (all seven and the pet's): the
  circle was 60% of the 13-15 px orb, now its size (6.5 for the plain one,
  every variant by its own scale). Arrows: the capsule is the 3 px shaft (it
  was 2). The healer's orb: `hit_pad` 6, half its flame's drawn width (it was
  14 - an orb passing 20 px from a slime hit it). The Field's bullets keep
  `SMALL_RADIUS` / `BIG_RADIUS`, their bright body, as the blade orbs keep
  `RADIUS`.
- **Rules.** Every bullet is used up on what it hits (the survey found them
  all so, the warrior's burst passing over the monster it bursts from on
  purpose). The electric orb ends at `RANGE` (360 px) on every screen - it
  ended where it left THIS player's camera, so one shot flew a different
  distance on each. A pet's arrow born inside a bush and a monster at once
  looked at the bush only and flew through the monster; it looks at all.
- `_test_bullets_fly_true()`.

### The healer's orbs, mixed with the crypt's (0.36.0)

The owner, of the healer's attack: he paid for its orb, so keep it, "mixing
with the bullets from crypt and adding a effect also" - and, offered how,
"Patterns too". (The healing animation he showed is an AoE effect still to
come; nothing here heals.)

- **The paid orb, dressed** (turretprojectile.gd, THE ORB, DRESSED): a 2 x 2
  white-hot core on its ball and a faint green glow behind (added, unshaded) -
  the crypt bullet's look; green wisps behind it that outlive it by their own
  0.35 s (`_let_go_of_trail()` hands them to the parent); and where it hits,
  `splash()` - eight green sparks and a small `Blast.BlastRing`, z 5. The root
  is drawn at 2x, so what is added in world pixels is scaled by half. The
  first glow (radius 5, alpha 0.35) made every orb a blob twice its size; it
  is 4 and 0.25.
- **THE FAN** (healer.gd): every `FAN_EVERY` (5th) shot also throws
  `FAN_ORBS` (2) orbs `FAN_SPREAD_DEGREES` (16) either side, each for
  `FAN_SHARE` (half) of the shot's damage, no mana of its own. A fan orb is
  turretprojectile with `fan` set BEFORE add_child (its _ready() reads it):
  the paid sprite hidden, the crypt bullet's 8 x 8 orb (bulletfield.gd's,
  coloured: white core, `ORB_GREEN` body, darker rim) in its place, straight -
  no homing, no weave. Smaller and greener than a monster's bullet, and
  trailing wisps, so it does not read as one.
- **At most a fifth more on one monster** (all three hitting it). The exporter
  writes `fan_every`, `fan_orbs` and `fan_share` into gamedata.json, and the
  API's `gamedata.combat_bounds()` multiplies the healer's rate by
  `1 + fan_orbs * fan_share / fan_every`. Inside `SLACK` (1.5) even on a
  server not yet updated. The stats window's dps stays the single stream.
- **Motes off each shot**: `CastSparkle.muzzle()`, five green motes at
  `AIM_FROM`, no streak (ten a second).
- **Others see it**: the "orb" attack carries `RemoteAttacks.FLAG_FAN` (8) on a
  shot that fanned - presence.py passes any flags up to 255 - and the picture
  throws the fan too (`fan_ways()` asks healer.gd), with the motes.
- `_test_the_healer_orbs` checks the rhythm, the angles, the share, the order
  `fan` is set in, the dressing, the splash, the wisps left behind, the fan
  orb's look and flight, the picture's fan and the export. Each was broken on
  purpose to see it fail.

### Longer glowing trails and the golden double (0.37.0)

The owner: "make the glowing trails longer and add a 20% chance to deal dbl
damage on 1 main projectile" - and "can make a diff color if needed".

- **The trails** (turretprojectile.gd): `TRAIL_SECONDS` 0.8 (was 0.35),
  `TRAIL_WISPS` 24 / `FAN_TRAIL_WISPS` 16 (were 10 / 8), added (they glow),
  drifting up less (-5, was -14) so each orb draws a line behind it.
- **THE DOUBLE** (healer.gd): every main orb rolls `DOUBLE_HIT_CHANCE` (0.2)
  - `rolls_double_hit()`, `double_hit_chance` a var for the tests, forced by
  the owner panel's "Always roll the 10%" like every class's common roll - to
  hit `DOUBLE_HIT` (2) times as hard. Rolled before add_child() (`doubled`
  dresses the orb in _ready()); the fan is figured from the shot before it
  doubles, so a fan orb never does.
- **Gold**, the healer's halo's colour: the flame `self_modulate`d by
  `DOUBLE_TINT` (2.0, 0.95, 0.5 - over 1, so the green flame comes out gold; the
  first try, 1.9 / 1.15 / 0.45, came out lemon), a gold glow and core, gold
  wisps (`gold_colours()`), and `splash(..., big)`: 16 gold sparks and a 15 px
  ring. Others see it: `RemoteAttacks.FLAG_DOUBLE` (16) on the "orb" attack.
- **The server's books**: the exporter writes `double_chance` and `double_hit`,
  and the API's healer bound takes the worst, as it does for every roll: its
  biggest hit is a doubled orb and its rate every orb doubled plus the fan
  (`unit * (double_hit + fan) / cooldown`). The server has to be updated
  before players get 0.37.0 - a doubled hit is past the old biggest hit
  times SLACK, and would be capped and flagged `hit_too_big`.
- `_test_the_healer_orbs` adds the roll, the order (the roll before the add,
  the fan before the double), the gold, the bigger splash, the longer glowing
  trail, the picture's gold and the export. Each was broken on purpose.

### The warrior's blows, seen and felt (0.38.0)

The owner: "the final character warrioe how can we make him better also" -
and of the four offered, all four: "Swing arc + sparks", "Dressed slash
wave", "Heavier hits", "Third-swing finisher". The arc and the dressing of a
plain wave did not last: see 0.39.0 below.

- **src/shared/strikefx.gd**, preloaded as `Strike` by warrior.gd and
  slashwave.gd (no class_name). `sparks()`: a small flash and 8 steel sparks
  at z 5 where the sword or the wave lands (`hit_point()`, the middle of the
  hurtbox), and where a wave breaks on a wall. (Its `arc()` - a white Line2D
  swept round every swing - went in 0.39.0.)
- **THE HIT-STOP** (warrior.gd): the first time a swing connects, the
  monster's picture and the warrior's hold still `HITSTOP_SECONDS` (0.06) and
  the camera shakes a little - pictures only, the fight is not paused. The
  swing lock ends on the attack animation's `animation_finished`
  (player.gd), so a held picture would have made every next swing that much
  later - about 13% fewer swings for a warrior that hits with every one. So
  the warrior's picture plays the rest of the swing faster after the hold
  (`swing_time_left()`) and the swing ends when it would have; so near the
  end that the rest would have to rush, it is not held at all.
- **THE FINISHER**: every `FINISHER_EVERY` (3rd) sword swing - not the Double
  Axe's, whose swing is the throw - throws a gold wave `FINISHER_SCALE`
  (1.35) as big, its hitbox too, for `FINISHER_MULT` (1.5x) the wave's
  damage: unshaded, with a gold glow behind it (a larger copy, added), gold
  sparks and a longer stop (0.09). Set before `shoot_vector()`, which dresses
  the wave. Others see it: `RemoteAttacks.FLAG_FINISHER` (32) on the "slash"
  attack.
- **The server's books**: the exporter writes `finisher_every` and
  `finisher_mult`, and the API's warrior bound takes the worst - every wave a
  finisher's - for its biggest hit and its rate.

### The warrior's crypt orbs, and no trails (0.39.0)

The owner, of 0.38.0: "its horrible not the kind of effects i was thinking of
and i have a projectile faintly spawning across screen like huh? the trails
are bad i would say maybe the gold one is cool but no trails we can use
projectiles from crypt to elavate". The faint thing across the screen was the
wave, now unshaded and glowing, flying off with its afterimages. Offered four
ways to use the crypt's orbs, he took all four.

- **Out**: the swing arc (strikefx.gd's `arc()`), the afterimages, and a plain
  wave's glow and unshading - it looks as it did in 0.37.0. The gold finisher
  keeps its gold, size and glow, with no trail.
- **BladeOrb** (src/projectiles/bladeorb.gd, class_name): the Field's bullet
  for the player's side. An enemy bullet only has to find one player, so it is
  a packed-array slot (bulletfield.gd); these have to find monsters, so each is
  a small Area2D on the slash wave's layers (32, mask 11). The crypt orb's
  8 x 8 pixels - white core, steel (0.62, 0.82, 1.0) or the crypt's gold body,
  darker rim - unshaded, no trail, no glow. Hits the first monster it touches
  (`take_damage()`), pops on a wall or at `reach`, passes the player and the
  monster `ignore_id` names; a `cosmetic` one touches nothing. No magic XP.
  `fan_ways()` and `ring_ways()` are the shapes.
- **THE SWORD FAN** (warrior.gd): on the first contact frame of every sword
  swing (where the arc was cut), `fling_sword_fan()`: `SWORD_FAN_ORBS` (3)
  steel orbs 18 degrees apart off the blade, 70 px out, each for
  `SWORD_FAN_SHARE` (0.1) of a swing - gold on the finisher.
- **THE FINISHER'S FAN**: `FINISHER_FAN_ORBS` (4) gold orbs 12 and 24 degrees
  either side of the finisher's wave - none down it - as fast, 300 px out,
  each for `FINISHER_ORB_SHARE` (0.15) of the wave (`wave.burst_damage`).
- **THE BURST** (slashwave.gd): a finisher bursts once into `BURST_ORBS` (8)
  gold orbs, 80 px out, each for `burst_damage`: from the first monster it
  cuts (passing over it), or else where it breaks on a wall - not off the
  edge of the screen. The orbs are added at the end of the frame
  (`call_deferred`): the cut is a physics callback, where a new Area2D may not
  join.
- **THE WEAVE** (slashwave.gd): two orbs crossing over every wave,
  `WEAVE_ACROSS` (7) either side of its line and `WEAVE_ALONG` (3) along it,
  half a turn apart at `WEAVE_RATE` (16 rad/s), over the crescent on the near
  half of the turn and under it on the far (`weave_point()`, `weave_near()`).
  Steel, gold on a finisher. A picture: no damage.
- **Others see them**: `RemoteAttacks.FLAG_SWORD_FAN` (64) on the "slash"
  attack draws their sword's fan from where the wave left; a finisher's fan
  comes with `FLAG_FINISHER`; their wave weaves and bursts by itself. All
  cosmetic. A game from before sends no `FLAG_SWORD_FAN`, so its swings fling
  nothing here. The orb numbers are read off warrior.gd by path
  (`WARRIOR_PATH`), as the healer's fan is.
- **The server's books**: the exporter writes `sword_fan_orbs`,
  `sword_fan_share`, `finisher_fan_orbs`, `finisher_burst_orbs` (slashwave.gd)
  and `finisher_orb_share`, and the API's warrior rate adds every orb on one
  monster - the sword's every swing, the finisher's twelve once in three, as
  the healer's fan is counted. A swing's worth goes from 2.125 to 3.1 (every
  orb landing on one monster), past `SLACK` of the 0.37.0 bound, so the
  server is updated before players get 0.39.0. No orb is bigger than a swing:
  the biggest hit is unchanged.
- `_test_the_warrior_blows` adds: no arc and no trails, the orb's pixels, its
  flight, hit, pass-over, picture and reach, the fans' shapes, the sword's fan,
  the plain wave's look, the weave and its turn, the burst (once, not into
  its own monster, deferred, on a wall, not off-screen), the finisher's fan,
  the pictures and the export. Each was broken on purpose to see it fail; a
  material check that threw on a missing material, and one that indexed a
  filtered list, were made to fail instead of ending the section.

### The healer's aura, and every attack on left-click (0.40.0)

The owner sent the art for the healer's heal (his "healer ff": 25 frames of
64 x 64 at 70 ms - a green pillar slamming down, a ring on the ground with
sparks rising, white motes as it fades) - "the character will not be there but
will turn into an aoe" - chose "Heal players + hurt monsters", and: "energy
beam crashes down around the circle green orbs spawn around the circle and
each blob travels to players outside of the circle giving them hp". Then,
trying it: "i can tell the image was streched keep it original size" (it had
been drawn at 2x, the pillar's top row carried on up the screen), and "i right
click and hold takes like 5 seconds should just be right click if we are using
that approach and change all attacks to left click".

- **The art**: art/maincharacter/healaura.png, the 25 frames in one strip
  (1600 x 64), beside the paid orb, and drawn at its own size - every pixel
  his, nothing stretched, nothing tinted. Its .import is the orb's settings.
- **Every class attacks on left-click** (and Space). player.gd's ATTACK INPUT
  catches the click in `_unhandled_input` - only a click no window took - and
  holds it until the button comes up (`left_click_attack_held()`);
  `_poll_attack_pressed()` edge-detects it for warrior, mage and tank, and the
  healer streams orbs while it is held. The right button is the healer's aura
  and nothing for the others; `right_click_held()` also needs a click no
  window took. The Controls card, the README and the healer's line on
  character select (64 characters at most) say so.
- **The HUD took every click.** characterhud.tscn laid its bars out in a
  `barcontainer` over the whole screen, a Control left at the default STOP:
  harmless while attacks read the mouse button straight off the hardware, but
  with the click caught where no window took it, the first recording of a
  right-click dropped nothing. It is `mouse_filter = 2` (ignore) now, and the
  suite holds that nothing the HUD lays over the whole screen takes the mouse.
- **player.gd has an input handler again** - the mouse buttons' - and the
  security check that it "reads no keys of its own" (SECURITY.md, "There are
  no debug keys") now reads its body: no key, no keycode, no action.
- **THE AURA** (healer.gd): a right-click drops it at once, at the cursor, no
  further than `AURA_RANGE` (160): `AURA_MANA_COST` (25) mana, `AURA_COOLDOWN`
  (8 s), one a click - holding it on does nothing more. A click before it is
  ready drops nothing and says why over the healer (`aura_refusal()`: "Aura
  ready in Ns", "Not enough mana"). It was first a hold of 0.3 s, which waited
  out the cooldown or the mana while held and then dropped it with nothing to
  say why - the owner's "takes like 5 seconds". Told to the area as "heal".
- **HealAura** (src/projectiles/healaura.gd, class_name): the ring's middle on
  the node (`RING_FROM_MIDDLE`, measured off the art, to the whole pixel; the
  ring 45 x 19, `RADII` 22 x 9), unshaded. While the pillar falls (frames 0-3)
  it is over everyone (z 5); from `LANDS_ON` (frame 4) it is on the floor
  (z -1).
- **The beam, dressed.** The owner: "is there any way we can make the beam
  look better?" - and of four ways offered, "Fade the top", "Glow + light" and
  "Falling sparkles". Each is its own node beside his frames (`_dress_up()`,
  `_dress(frame)`); his frames are untouched. **The shaft**: `SHAFT_HEIGHT`
  (96) px standing on the frame's top edge while the pillar falls, its own
  texture (`shaft_texture()`): each column the colour of the pillar's top row
  there, its foot exactly that row (no seam), fading to nothing going up in
  whole quarters of his alpha with a 4 x 4 dither - so the beam comes out of
  the sky instead of ending in a lid. **The glow**: a halo added round the
  shaft and pillar, `GLOW_SPREAD` past each side, fading in at the top as the
  shaft does, shown down to where his pillar's sides end in each frame
  (`PILLAR_FOOT`, measured off the art) through `region_rect` - never scaled;
  then a glow round the ring once it lands, fading over `RING_GLOW_FRAMES`.
  **The light**: in a dark area only (`AuraBurn.scene_is_dark()`, read as it
  is made), a green PointLight2D rising as the beam falls and out by
  `LIGHT_OUT_ON` (`light_energy()`), switched with `enabled` - Settings'
  simple lighting hides lights with `visible`. **The sparkles**: white-to-lime
  pixels streaming down the shaft and pillar while it falls, gone with it as
  it lands.
- **Who is healed**, decided as it lands: a player inside the ring gets
  `heal_each()` on each of `TICK_FRAMES` (4, 6, 8, 10) while still in it -
  `HEAL_SHARE` (a quarter) of their own maximum in all. `BLOBS` (8) green
  crypt orbs lift off the ring (healblob.gd, `BladeOrb.HEAL`) and fly to the
  players outside it within `SEEK_RANGE` (200), shared out in turn, the ones a
  player gets healing `HEAL_SHARE` between them; with nobody out there they
  lift and fade. Nobody dying is healed.
- **Every game heals its own player, and draws everyone else's.** A picture of
  somebody else's aura (remoteattacks.gd, "heal") heals you if you are in it,
  or sends you blobs, as your own does, and sends blobs to the pictures of the
  others for you to see. The presence server writes each heal down for the
  API's healing check (presence.py, THE AURA'S HEALS): a `__spellheal__`
  consume grant of the share for every player in the area within the reach
  (with slack), from a healer, at most once a cooldown. **The server has to be
  updated first**: an older one refuses a batch with "heal" in it whole, the
  healer's orb pictures with it.
- **The burn**: each tick, every monster in the ring takes `AURA_DAMAGE_SHARE`
  (2) orbs of damage - the healer's own aura only - through take_damage(), so a
  monster another game runs is hit where it is run. The exporter writes the
  aura's numbers (`aura_*` on the healer's row), and the API's healer bound
  adds the burn (`unit * ticks * share / cooldown`, one orb a second).
- `_test_the_healer_aura` checks the art and where the ring sits in it, that
  it is drawn as he drew it with the dressing as its own nodes, the dressing
  (the shaft's seam and fade, the pillar measured off the art, the halo's foot
  frame by frame and never scaled, the light only in the dark and only by
  `enabled`, the sparkles, all gone as it lands, the ring's glow fading), the
  landing, the ring's ticks and its edge, the
  blobs (on the ring, to whom, how much, arriving, not twice, not past the
  reach, shared between two), nobody dying, the burn and a picture's, the
  click (the range, at once, one a click, why not), every class on the left
  button, the right button needing a click no window took, the HUD letting
  clicks through, a picture of somebody else's, and the export. Each was
  broken on purpose to see it fail; one blob check compared ring_point() with
  itself and was made to measure the ellipse instead, and the dressing was
  broken twelve ways in three runs, every one caught.

### The healer lost its own attack in 0.40.0 (0.40.1)

The owner's log after 0.40.0: "player.gd:1545 @ attack_action(): Player:
missing animation 'attackright' - attack canceled ... like 16 errors for
that", from healer.gd's `_physics_process()`.

- **The aura's second rewrite of healer.gd took the ATTACK ACTION OVERRIDE
  block with it**: `base_attack_damage()`, `attack_period()` and the no-op
  `attack_action()`. So every left-click and Space ran player.gd's base swing
  - a sword's swoosh and that warning - and the equipment panel read a healer
  with no attack (damage 0, no dps). The orbs themselves were never touched,
  and the exporter reads the healer's numbers off its properties, so
  gamedata.json and the server's bounds were right all along (re-exported to
  check: the same).
- The block is back, word for word. `_test_every_class_answers_its_own_attack`
  holds all four classes to their own three, and a bare healer's
  `attack_action()` to starting nothing.
- **Every 0.40.0 script was compared with its last earlier copy for any
  function that went missing**: only `right_click_attack_held`, renamed on
  purpose to `right_click_held`.

### An attack with no cursor aims where you face (0.41.0)

Gary, playing in Chrome: "he can only attack left also with warrior", and the
owner: "he was using chrome so we need to think to the max to solve the
problem".

- **Reproduced in Chromium.** Every attack aims at the cursor - Space too - and
  a game that has never seen the mouse over it has the cursor at (0, 0), the
  screen's top-left corner. Playing from the keyboard with the mouse off the
  page, every swing went up and left, and the warrior's swing favours left and
  right on a diagonal (`swing_horizontal_bias`): `attackleft`, every time,
  whichever way he walked. The browser's own mapping was fine: a web export
  driven in Chromium at 100%, 125%, 150% and 200% scaling and windows from
  900x1000 to 2560x1305 aimed every click and Space exactly at the mouse.
- **The fix** (player.gd, THE CURSOR, WHEN THERE IS ONE): an attack aims at the
  cursor only while there is one on the game - it moved over the window or
  clicked it since it last left (`get_window().mouse_exited`) - and otherwise
  `KEYBOARD_AIM_REACH` (64 px) ahead the way the character faces. `aim_point()`
  is what every class asks: the warrior's swing, axe and ring, the mage's
  stalagmite, meteor, sparkle and ring, the tank's sticks and ring, the
  healer's orbs, aura and ring. `pointer_on_game` is static, so a new area's
  character does not forget a mouse still over the game. A still cursor is not
  news (`_watch_pointer()` compares frames); a click always is. Measured after,
  in Chromium: walk right, down, left, up, Space - `attackright`, `attackdown`,
  `attackleft`, `attackup`; the mouse on the game wins; the mouse leaving the
  page hands it back to the keyboard.
- **The web build on the site was 0.21.2** (`builds\web`, exported 11 Oct), so
  a browser player was nineteen releases behind everyone else. Hence build 5
  (below): set the minimum once 0.41.0 is uploaded.
- `_test_attacks_aim_with_no_cursor`.

### The finisher, uncluttered (0.41.0)

The owner: "warriors critical attack is overlapped it looks bad". On the third
swing the gold wave, its fan riding over it from its middle, the sword's fan
off the blade, the weave and the burst all landed in one place.

- The finisher flings **no sword fan** (`_on_frame_changed()`: its fan is its
  wave's), its wave **weaves nothing** (slashwave.gd), its **fan leaves from
  the crescent's tips** - `finisher_fan()`: each orb `FINISHER_FAN_TIP` (28 px,
  past the crescent's half-width) out on the side it flies to - and **the burst
  starts at the monster's edge** (`SlashWave.BURST_FROM`, 10 px), not its
  middle. Somebody else's finisher is drawn the same, whatever an older game
  flags. The numbers are unchanged; the server's bound counted a sword fan on
  the finisher and still does, which only leaves it higher than it needs.
- **One crescent, no glow behind it (0.45.1).** The owner, after all that:
  "still double layerd". The glow behind the gold wave was a copy of it 1.15
  times as big, added, grown from the middle of its 64-pixel picture - and the
  crescent sits 15 to 24 pixels off that middle, so the copy landed about 6
  pixels ahead of it as a second, paler crescent. It is gone (slashwave.gd,
  `_dress()`): gold, 1.35 times as big, unshaded, and nothing else is drawn
  with it. The suite asks for exactly one picture on a finisher's wave. **A
  glow made by scaling a copy only works on art centred in its picture.**

### The aim held still while walking (0.46.1)

The owner: "when moving left and right that ball wobbles ... if my mouse is
not moving and the ball is wobbling means there is a tiny issue". It was:

- **Two clocks.** `get_global_mouse_position()` maps the cursor through the
  canvas transform of the last DRAWN frame - with physics interpolation on,
  the camera part-way between two ticks - and every aim is worked out on a
  tick, from this tick's `global_position`. 60 frames to 80 ticks is a
  four-tick beat: walking right with the cursor still, the ball's angle went
  -135.58, -135.47, -135.36, -135.69 and round again.
- **`Player.steady_mouse_position()`** keeps the cursor's place on the screen
  and puts the screen where the camera is THIS tick: the camera node's own
  `global_position` (it rides the player), held to its limits. Measured
  after: -135.0 every tick. `aim_point()` reads it, so every class's attack,
  aim ring and aura agree with it.
- **Not `Camera2D.get_screen_center_position()`**: on 4.6.1 it answers with
  the drawn, in-between centre too. Measured, not guessed.
- `_test_aim_holds_still_while_walking` makes the drawn frame lag on purpose
  and checks the cursor still lands on one point.

### Every hit flashes the artist's white (0.58.0)

The owner: "every enemy and player has hitflash made for the animations why
did we not use them?" - and of the fix, "im hoping will not cause issue with
the frames". The four classes, the boss and the poison slime were drawn with a
hitflash: the pose, the same pose as a solid white shape (93-99% the pose's
own outline for the classes, measured), the pose again. Played as an
animation it REPLACED whatever was running - the boss's cast cut off and the
boss frozen for good - so since then the game doubled the sprite's colour
instead, which leaves the outline and every dark pixel dark. Only the tank
still played its frames, cutting short whatever it was showing.

- **`src/shared/hitflash.gd` draws the artist's white on top of the frame on
  screen**: a Sprite2D child of the AnimatedSprite2D, its texture the
  sprite's current frame, drawn by `hitflash.gdshader` (every opaque pixel
  white; the alpha the frame's times the sprite's fade). It follows the
  sprite's `frame_changed`, `animation_changed` and every frame's
  `_process`, so mid-swing it is the swing, white. `HitFlash.flash(sprite,
  seconds)` starts or restarts it - one per sprite - and it frees itself,
  renamed out of the way first.
- **It never writes the sprite**: not its animation, frame, speed, modulate
  or material. So nothing keyed to a frame or to `animation_finished` moves,
  a placed tint is never lost, and nothing can be left half white.
- **Who flashes**: every monster (`BaseEnemy.play_hit_flash()`,
  `hit_flash_duration` 0.08), every class (`player.gd _play_hit_flash()`,
  0.15 scaled down by defence as before), and other players seen here when
  their health drops (`remoteplayer.gd set_bearing()`, 0.15) - every class,
  where only the tank's ever showed, as a body animation. The tank no longer
  plays its frames. The large poison slime's hitflash is its split, not a
  hit, and stays. `HIT_FLASH_COLOR` stays as the first beat of a death
  (DeathBurst).
- **The sheets**: only the classes, the boss and the poison slime have
  hitflash rows in the project. The bush archer, bush mage, fire sprite and
  electric sprite sheets have none (every row is idle, walk, attack or a
  projectile); they flash the same white, drawn from their own frames.
- `_test_a_hit_flashes_the_artists_white()`: the sprite untouched through a
  hit, the white following frame, animation and turn, one flash per sprite,
  gone after; the boss hit on every frame of its cast still casts to its end;
  all four classes; nothing plays a hitflash animation over a body; and
  others seen here. Rendered once under a real renderer: standing, the white
  matches the artist's own white frame.

### Dynamite costs a fifth of the tank's bar (0.59.0)

The owner: "not enough mana burn we need to account for level on equipping
and what stats are manageable at that level ... if players wanna spam they
can waste magic potions", and of the throws a full bar should give, "much
less then 10 ... if even 3 people have these weps could break the game if it
is too easy". At 3 mana a throw a level-22 tank (410 mana) had 137 throws in
a full bar, about a hundred seconds of throwing without a pause.

- **A throw costs the level's bar over `DYNAMITE_THROWS_PER_BAR` (5)**,
  rounded up (tank.gd `dynamite_mana_cost`, a getter over
  `dynamite_mana_cost_at()`): `PlayerStats.max_for()` of the class's mana at
  its level, before gear. 82 at level 22 (the Dynamite's own), 102 at 32, 132
  at 47; five throws a full bar at every level. Mana gear is not charged for:
  what it adds is spare, toward one more throw.
- **Then a potion.** Potions restore a fixed amount, so a Greater (260) is
  three throws at level 22 and two at 32. That is the trade the owner asked
  for, and it means a level up makes each potion worth fewer throws; the
  website's Boss Sim test holds it as its one known exception.
- **The ring a throw lights still burns nothing of its own**, and still goes
  out `DYNAMITE_RING_LINGER` (3 s) after the last throw. The aura key's ring
  without Dynamite is unchanged (2 every 0.5 s).
- The website's Boss Sim prices it the same way (`bosssim.js`
  `dynamiteCost()`), and its test reads `DYNAMITE_THROWS_PER_BAR` and the
  formula off tank.gd - ship the site with the game.
- `_test_the_mythic_weapons()`: 82 at level 22, five throws a bar at levels
  1, 22, 32, 47 and 99, the price climbing with the level, not with gear.

## The Field's elements do something (0.86.0)

The boss rooms' orbs have carried their element's effect since 0.77.0 (ice
chills, fire burns, water soaks, wind shoves, earth roots, light dazzles, dark
withers - statuseffects.gd). Now the Field's do too, at `field.gd
FIELD_EFFECTS` (0.5) of their strength: `BulletZone.effect_strength`, passed
through `StatusEffects.apply_to(..., strength)` to `apply()`. Under 1 every
effect lasts that share as long, a burn bites and a shove pushes that share as
hard, and nothing takes the controls away: chill is one stack at most (a
fifth slower) and never freezes, earth never roots. At 1 (a boss room)
nothing changed. Only orbs carry effects; a monster's own shot does not.
Tested: `_test_field_effects()`.

## The element kits for monsters (0.84.0)

The 42 element variants only changed colour and health: in the Field's bullet
zone a water archer and an ice archer fired the same helix. Now each fires its
element's orbs (`src/enemies/elementkit.gd`, small versions of the bosses'
volleys - bossenemy.gd, THE KITS): light a prism ring and a second turned
half a step; wind two swept gale fans; water a slow tide wall with a door,
never on the middle orb where the shot flies (`tide_door()`); ice a frost
fan that settles as mines where you stood; earth the element's stalagmite
lobbed onto your spot, bursting into a crater (`boulder_art()`, the boss's
pillar art at 0.4; a large slime throws its own acid ball); fire the pincer;
dark one of the six per shot.

- **Each family keeps** how it moves and fights and the artist's own shot,
  which flies at the speed the kit gives (`BaseEnemy.fire_kit()`); a boulder
  carries it as the lob; the bush mage's vine is placed apart as before. The
  orbs keep the family's own share of the shot (`HELIX_SHARE`, `RING_SHARE`,
  `CHAIN_SHARE`, `PINCER_SHARE`, `SPRAY_SHARE`), so a band hits as it did.
- **Unchanged**: lightning, poison and physical (no kit); the fire sprite,
  whose pincer IS fire's (`kit_volley(&"pincer")` sends none); the small
  slime's twin and the split ring; and everywhere with no bullet zone - the
  Big Field, as the owner chose, and the crypt.
- **On the wire**: the leader sends the volley name `kit:<n>` (`kit_volley()`,
  n from 0 to `ROLL_MOST`), which picks dark's kind, the tide's door and the
  gale's swing, and the reach; every game fires the same pattern from it with
  its own damage and element (monstersync.gd "b", 16 characters at most). A
  game from before 0.84.0 fires its family volley for it (a slime, nothing).
- **Element effects stay off in the Field** (`BulletZone.element_effects`),
  so an ice orb there chills nobody; a switch for later if wanted.
- Tested: `_test_monsters_fire_their_element()`.

## Every element's pattern, everywhere (0.93.0)

The owner: "i want each element to have different patterns". They had them
since 0.84.0 (elementkit.gd), but only in the Field's bullet zone; the Big
Field and its crypt fired every family's plain shot, his 0.22.0 call ("leave
large field as it is"). Asked where now, he chose "Everywhere, full
strength", over a gentler Big Field and over the Field alone.

- **One line**: `bullet_zone = true` on bigfield.tscn's root (field.gd adds the
  BulletZone, with the Field's element effects at `FIELD_EFFECTS`). Every
  monster that fires a volley there now fires its element's kit - light a
  prism ring, wind gale fans, water a tide wall with a door, ice frost mines,
  earth the lobbed boulder, fire the pincer, dark one of the six - with the
  artist's own shot still flying. Skeletons have no volley and fight as they
  did. The bosses' rooms keep their own.
- **A new player meets it at once**: the Big Field is where the town's
  portal lands, light and wind first. That is his call, made knowing it.
- **Cost**: the orbs are one multimesh (BulletField), and its `capacity`
  drops new orbs past the ceiling, so a stress crowd cannot flood it. In
  the sandbox the Big Field with the zone drew 3 more draw calls (171 to
  174). The frame numbers there are software drawing; the owner's readout
  is the real measure.
- `_test_the_bullet_zone` holds that the Big Field is a zone now.

## The element system

One artist's sheet becomes seven creatures. What stops that reading as seven
coats of paint is that **an element changes how a thing behaves, not just what
colour it is** — and the numbers for that live in three separate places, on
purpose, because they answer three different questions.

### The dome's shockwave (the same 0.183.0)

The owner: "need a shockwave after bubble pops". When the dome bursts
(firedome.gd) a ring runs out from its edge to `SHOCK_REACH` (2.4) times its
radius in `SHOCK_SECONDS` (0.6), fast then slowing: a band `SHOCK_BAND` (14
px) wide that bends the floor behind it outward (`SHOCK_SHADER`, reading the
screen - in shaderwarm.gd), three thin arcs in the heat's colour over it
(`_draw_shock()`), and a white flash for `FLASH_SECONDS` (0.12). The
Inferno's runs twice as far, being twice as big. Looks only: the burst's
damage is as before. The dome is freed when the wave ends. Held in
`_test_the_tanks_fire_dome()`.

### The tank's fire dome, and his aura centred (0.182.0)

The owner: "so the tank has pure fire resistance and mythic dynamite, dome is
pretty cool idea", "stored heat changes the color of dome and increases fire
damage by a lot", "anything that touches the dome heats it up and deals
damage", and of its look, "maybe we should just do a fire laser that spins
around the aura kind of like warrior that changes color as it heats up" and
"we can use that to make a transparent dome appear above the laser".
firedome.gd's header has the rules.

- **Right-click** (the touch pad's "Dome", any weapon; tank.gd
  `_dome_click()`, `plant_dome()`): a dome on his feet
  (`aim_ring_feet()`) for `SECONDS` (3), `DOME_MANA` (40), `DOME_COOLDOWN`
  (10 s, hastened). It stays where it was planted.
- **Bullets that touch it burn up** - the zone's orbs (bulletfield.gd's
  domes: `add_dome()`, `take_dome()`, `drop_dome()`, `in_dome()`; nothing
  extra a step with none up, `if _domes > 0`) and any monster's own shot in
  the projectiles (HitSource's tag) - so whoever stands in it is safe.
  **Monsters that touch it burn**: a ring tick of fire every `EDGE_EVERY`
  (0.5 s), one shape query. Each bullet (`HEAT_PER_BULLET`) and each touch
  (`HEAT_PER_TOUCH`) heats it.
- **Heat** (0 to 1) is its colour - the fire ring's own orange, red, white,
  blue (`HEAT_COLOURS`) - its edge up to `EDGE_MOST` (3x), and its burst at
  the end, `BURST_TICKS` (6) ring ticks up to `BURST_MOST` (5x), on all
  within `BURST_REACH` of its edge.
- **With Dynamite**: 10% (`dome_sticks_chance`, the GM panel's Roll 10%)
  `DOME_STICKS` (6) sticks round its floor ring, timed to go off with the
  burst (`dome_stick_delay()`); 1% (`dome_inferno_chance`, Roll 1%) **THE
  INFERNO** - twice as big and as long, at full heat from the start, and
  bullets bounce off it white and harmless (damage -1, which no hit counts),
  what they would have hit for added to its burst up to `ABSORB_MOST` of it.
- **The look, from his art**: the fire ring itself on the floor
  (art/maincharacter/largeringonly.png, the aura's frames and size,
  `HEAT_SHADER` recolouring it once hot - unshaded, and the node's colour
  kept from vertex(): in fragment() COLOR already holds the texture, and
  multiplying by it again turned the blue green); `LASERS` (3) fire lasers
  running round it, added light, faster as it heats; a glass dome over them
  in the heat's colour, rising as it is planted. The far side is drawn with
  the floor (`FLOOR_Z`), the near side and the glass over everybody
  (`FRONT_Z`). Its outline - half an ellipse `HEIGHT` (0.8) of its width
  tall over the floor ring - is what bullets and monsters meet.
- **On the wire**: "dome" (remoteattacks.gd, the last kind; flags
  `FLAG_INFERNO`, `FLAG_STICKS`). A picture burns up the bullets this game
  draws, so their dome keeps whoever stands in it safe on every screen, and
  hurts nothing. presence.py takes "dome" (server first).
- **The books** (gamedata.py's tank row, exported): `dome_cooldown`,
  `dome_seconds`, `dome_edge_every`, `dome_edge_most`, `dome_burst_ticks`,
  `dome_burst_most`, `dome_absorb_most`, `dome_inferno_size`, `dome_sticks`.
  The bound takes every dome the worst: full heat, an Inferno with its
  bullets when Dynamite is in hand, every stick on one monster.
- **THE AURA, CENTRED** (the owner: "tanks aura is not symetrical"): the fire
  ring was drawn 6 px below his feet and stretched more across than up
  (1.4625 by 1.4375), the small ring 2.5 px low and 1 px aside. Both rings
  and the aura's reach now have their middle on his feet - his soles, 18 px
  over his origin, (-0.5, -18) - and the fire ring is scaled 1.45 both ways.
  forgerun.gd's `AURA_OFFSET` says the same.

`_test_the_tanks_fire_dome()` (testrunner_14; sabotage-caught: no domes in
the field, bounced bullets harmful, a picture's edge hurting, the dome off his
feet, the old aura) and the books' numbers in
`_test_combat_bounds_match_the_game()`.

Measured (the bullet field alone, 600 steps, bullets streaming at the tank):
3,000 bullets, a step 1.33 ms with no dome, 1.49 with one, 1.46 with an
Inferno, 2.19 with four 200 px apart (a party of tanks); 8,000 bullets, 3.5
and 3.8 ms. The first version asked every bullet about every dome slot and
doubled the step (2.7 ms at 3,000); the box round the domes is what fixed it.
The dome's own tick 0.03 ms (p95 0.08). Frames could not be measured in the
container: it draws in software, and the Testing Ground with the tank drew a
frame in about half a second before any dome was planted.

### The mage's kit (0.181.0)

The owner: "mage is the weakest character", then, of the plan, "i think we
should still keep chance for double meteor on 10% also sounds good lets build
it all and see what happens member to optimize ms also". mage.gd's
constants and each new script's header have the rules.

- **THE CHARGED STALAGMITE** (mage.gd): with any staff but the Meteorite the
  attack pressed starts a charge (`charging`, `charge_held`) that fills while
  held and no cast cools down, drawn as a bar under the mage (`chargebar`,
  drawn in code, from `CHARGE_SHOWN_AFTER`); let go (`_charge_tick()`):
  under `CHARGE_LANCE` (0.45 s) the spike as before, from it **THE ICE LANCE**
  (`cast_lance()`, `lance_marks()`: `LANCE_SPIKES` (6) spikes in a line toward
  the aim, `LANCE_STEP` apart in time - spelltargetcircle.gd's new `delay` -
  one spike a monster), at `CHARGE_FULL` (1 s) **CIRCLE LASERS**
  (`cast_lasers()`, circlelasers.gd: `RINGS` (3) rings out of the monster
  nearest the aim to `REACH` (150), each a cast's hit on what it passes).
  Mana 20 / `LANCE_MANA` 30 / `LASERS_MANA` 45, falling back to what the mana
  pays for; both times hastened; the crit rolls for each. The touch pad's
  Attack held repeats only with the Meteorite now (`touch_attack_repeats()`).
- **THE CHAIN** (right-click, the touch pad's "Chain", every staff;
  chainlightning.gd): from the staff to the monster nearest the aim within
  `SEEK`, then on `JUMPS` (4) times within `JUMP`, each once -
  `CHAIN_FIRST` (1.5) of a cast, `CHAIN_FALLOFF` (0.8) less a jump, as
  lightning; `CHAIN_COOLDOWN` (3 s, hastened), `CHAIN_MANA` (30). Nothing
  near the aim: nothing spent, "Nothing to strike". **With the Meteorite** a
  right-click rolls `GIANT_CHANCE` (1%, the GM panel's Roll 1%) **THE GIANT
  METEOR** (meteor.gd `giant`: three times the size, `GIANT_MULT` (8) casts,
  its hit going out over `GIANT_WAVE`, a big shake and a white flash, its
  crater an ordinary one scaled), else `RAIN_CHANCE` (10%, Roll 10%) **THE
  RAIN** (`rain_targets()`: `RAIN_FIRST` (2) on the first monster, `RAIN_EACH`
  (1) on the nearest in each of eight directions within `RAIN_REACH`).
- **THE THREE METEORS** (meteor.gd `element`, rolled a third each in
  `_drop_meteor()`; the 10% double and the 1% pull kept): FIRE - its crater
  `FIRE_REACH` (1.4x) wide and `FIRE_LASTS` (1.6x) long; ICE - frost-blue as
  it falls, and on impact everything in the hit FROZEN `ICE_FREEZE` (1 s,
  `freeze_round()`), frost on the floor, no fire; SHOCK - violet, the ground
  charged (chargedground.gd: `ZAPS` (3) nearest zapped every `ZAP_EVERY` for
  `ZAP_SHARE` of the hit, one zap a monster at a time across patches, for
  `SECONDS`). Each drawn in its own colours (`PALETTES`, `element_ramp()`),
  and lands in its own blast (blast.gd's `frostmeteor` - mist, ice, frost on
  the floor - and `shockmeteor` - violet sparks).
- **FROZEN** (baseenemy.gd `freeze()`, `is_frozen()`, `_frozen_tick()`,
  bushmage.gd's brain too): no move, think or attack, the picture stopped and
  frosted over (a copy of its frame in `FROZEN_TINT`, the `frost` child, drawn
  as the hit flash is - an element's recolour shader drops a sprite's own
  modulate); bosses (`unpushable`) hold. **Each game freezes the
  monsters it runs** - an ice meteor's picture too (`freeze_round()` asks the
  physics, not its quiet Area2D) - so nothing new is on the wire. The
  Endless's swarm slimes are not BaseEnemies and are not frozen.
- **On the wire** (remoteattacks.gd): "chain" is a new kind (last), flag
  `FLAG_RAIN`; each game finds the chain again from the first monster on its
  own copies. "stalag" carries `FLAG_LANCE` / `FLAG_LASERS`, "meteor"
  `FLAG_GIANT`, `FLAG_ICE`, `FLAG_SHOCK` (`meteor_flags()`). **Server first**:
  presence.py refuses a batch holding a kind it does not know.
- **The server's bound** (gamedata.combat_bounds(), the API's CLAUDE.md):
  the exporter writes the mage's `laser_rings`, `charge_full`,
  `chain_cooldown`, `chain_first`, `rain_first`, `giant_mult`, `zap_share`,
  `zap_every`; the lasers, the chain (every click a giant with the Meteorite)
  and the zaps are on top. gamedata.json was edited by hand in both copies,
  as the exporter would write it.
- **Found by the physics** (the owner: "optimize ms"): the chain, the rain,
  the rings, the zaps, the freeze and now **the spike's aim** (`spike_marks()`
  - it read every monster in the area, 1.9 ms a cast at 3,000 slimes and 200
  others) each ask one shape query (`ChainLightning.monsters_near()`). The
  chain asks a small one round each link (`LINK_QUERY_MOST`); the rings
  measure each monster once a tick for all three; the giant's hit is a wave
  and its blast and crater are ordinary ones scaled (`Blast.spawn_grown()`) -
  a crater three times the size drawn a pixel at a time cost about 50 ms the
  first time.
- **Measured** (zz/kitbench.gd, headless, the Testing Ground: 3,000 slimes
  and 200 GM fire sprites round a god-mode mage): frames median 6.8 ms and
  p95 10.5 casting nothing; 6.9 / 11.6 casting the kit at its rates (lasers
  every 2 s, the lance every 1.45 s, the chain every 3 s); 6.9 / 9.7 with
  the Meteorite (a meteor a second, the rain, a giant); no frame over 25 ms
  in any. Each call: the chain 0.7-1.1 ms, the rain 1.8-2.6, the lasers
  0.8, the lance 0.4, a meteor 0.5-1.0; a ring's tick 0.3-0.9, a zap 0.2-0.5.
  **What is left is the poison slimes' split**: lasers over 200 large poison
  slimes killed dozens a ring, and their splits (a volley each, four smalls
  each) put 61 of 600 frames over 25 ms - lasers that killed nothing, 0.
  Any attack that kills a crowd of them at once does the same.

`_test_the_mages_new_kit()` (testrunner_14), sabotage-checked (the lance's
shared hits, the one-zap-at-a-time, a boss frozen); the mythic weapons' crater
checks read the fire meteor's wider, longer burn.

**Three of the suite's checks were red since 0.179.0 / 0.180.0, found by the
whole run, and mended here:** the GM panel's seventh switch (Infinite mana)
made a fourth row and the panel needed 665 of its 629 (past the menu bar) -
it sits on the SWITCHES head row now (ownerpanel.gd `HEAD_SWITCH`, its hint
in its tooltip; the grid's rows 4 px apart, not 5); the Gold Staff's gold shader was not warmed
(shaderwarm.gd `SHADER_CODE`, with the frost's); and the stir check counted
four `* stir_speed()` where the waiters' walk (0.179.0) is a fifth.

### The Gold Staff's rolls: the healer's aura (the same 0.180.0)

The owner: "healers staff 10% chance for double heal 1% chance to heal every
allie in the party". The Gold Staff's beam heals nothing, so the rolls are on
the aura (right-click), with the staff in hand (healer.gd `aura_rolls()`):

- **`GOLD_DOUBLE_CHANCE` (1 in 10): doubled.** The ring's ticks and the blobs
  heal twice the share (`HealAura.DOUBLED`; `heal_each(max_hp, scale)`), and it
  comes down gold - his art through `gold_material()` (a shader: green to gold,
  as the doubled orb is gold), the glow, the light, the sparkles and the blobs gold.
- **`GOLD_PARTY_CHANCE` (1 in 100): the whole party.** As it lands it also
  comes down on every party member this game draws, however far
  (`reach_the_party()`): a copy at each one's feet that follows them
  (`for_only`), heals only them and only in their own game, sends no blobs and
  burns nothing. Not on anybody the ring or its blobs already reach, so each is
  healed the share once. A picture's party roll reaches you only when its
  healer is in your party (`reaches_my_party()`, `Party.is_member()`). Same
  area only: a member in another area is in no room the aura reaches.
- **The GM panel's Roll 10% and Roll 1%** make them every aura
  (`common_forced()`, `rare_forced()`).
- **On the wire**: the "heal" picture's flags, `HealAura.ROLL_DOUBLE` (16,
  `RemoteAttacks.FLAG_DOUBLE`) and `ROLL_PARTY` (1, `RemoteAttacks.FLAG_PARTY` -
  each kind reads its own flags, so it shares the meteor pull's bit).
- **The server writes the heals down** (presence.py THE GOLD STAFF'S ROLLS):
  a doubled aura owes twice the share, a party one owes the share to every
  member of the healer's party in the room too - only for a healer whose
  ticket's gear holds a Gold Staff she may wear (`holds_heal_rolls()`). Any
  other healer's flags grant a plain aura, so a modified game's heal is
  clamped. A server without this grants the rolls' extra nothing and the
  healing check takes it back: **server first.**

`_test_the_gold_staff_rolls()` (testrunner_14); the API's test_presence.py
P-10.

### The axe barrier: the warrior's right-click (the same 0.179.0)

The owner, 4 Dec: "lets add warriors right click attack i want 5 mythic axes
to spawn around character and spin in a circle around the character like a
barrior", "right click only works when the axe is equipped", and "add some
lightning effects so the weapon looks more attractable make sure to measure
ms and optimize". Right-click was free for the warrior (Space and left-click
attack; the healer's aura is the only right-click).

- **`src/projectiles/axebarrier.gd`**, a child of the warrior (first, so the
  far axes are behind its picture; the near ones `z_index` 1): `AXES` (5)
  axes, the thrown axe's own frames (`axe_frames()`, read from
  spinningaxe.tscn's SceneState without making it), `RADIUS` (46) round the
  body (`MIDDLE`), a turn every `TURN_SECONDS` (1). Lightning from each axe
  to the next (`_draw_bolts()` on one child, `RangeRing.unshaded()` so the
  dark does not eat it): two strands, glow under core, a branch, a flicker,
  the zigzag new every `BOLT_EVERY`; a spark where it cuts.
- **What it cuts**: each monster within `RADIUS` + `AXE_REACH` that an axe
  is sweeping past (`SWEEP` of its angle), once a pass (`CUT_GAP`):
  `CUT_SHARE` (a quarter) of a swing and the axe's bleed, not through a wall.
  5 cuts a turn on one monster - 1.25 swings a second, under the thrown
  axe spinning at its slowest, so the server's books for the Double Axe
  (gamedata.py `combat_bounds()`) need nothing new.
- **The throw and the barrier take turns** (warrior.gd THE AXE BARRIER):
  right-click (or the touch pad's "Axes", `touch_skill_name()`) the frame it
  goes down raises it with the Double Axe in hand (`raise_barrier()`, the
  thrown axe called home) and lowers it (`lower_barrier()`); a throw
  (`attack_action()`), the axe taken off, a death, the Descent's room change
  and running out of mana lower it.
- **Mana**: `MANA_SHARE` (5%) of the mana a second; it will not go up with
  less than a second's worth ("Not enough mana").
- **The roll applies** (the owner: "1% and 10% still apply to that attack"):
  each raise rolls as each throw does, apart, with the same chances and the
  GM panel's Roll switches (`common_forced()`, `rare_forced()`): WIDE (1 in
  10) puts the ring `SpinningAxe.WIDE_REACH` times as far out (`radius()`) -
  more is cut, nothing harder; BLOODY (1 in 100) flings blood off the ring
  and spatters round it (the thrown axe's particles), its lightning red.
  Both ride the "ring" word's flags (`FLAG_WIDE`, `FLAG_BLOODY`), so others
  see the roll.
- **Everyone else sees it**: `Presence.tell_attack("ring", ...)`, flag 1 up -
  again every `RESEND` (2 s) while up - and 0 away; remoteattacks.gd
  `_ring()` puts a picture (`cosmetic`, no reach, no mana) round their body
  that goes on its own `HOLD_SECONDS` after the last word. **"ring" is new to
  the server** (presence.py `ATTACK_KINDS`, last, so the numbers before it
  hold) and a server without it refuses the whole batch of attack pictures
  it is in: **server first.**
- **Measured** (zz/barrierbench.gd, the Testing Ground, 3,000 slimes and 200
  poison slimes round a god-mode warrior, the barrier up against not):
  frames 11.1 -> 11.3-11.5 ms median; physics 4.1 -> 5.6-6.1 ms - the
  monsters it cuts (3,900 cuts in 10 s: wounds, deaths, splits), not the
  barrier: one check of 85-94 monsters is 0.04-0.14 ms, every third tick. It
  asks the physics once a check (one shape query, `_enemies_touching()`)
  instead of keeping an Area2D, which the physics updates every tick.

- **Each axe its whirlwind (0.180.0)** - the owner, with a picture of a
  bloody thrown axe: "each axe on right click for warrior needs this circle
  around the axes and speed up the spin around the character for when 1%
  happens", and "all of them get white and [then] red on 1%". Round every
  axe the thrown axe's wind at the top of its spin: two rings of
  `WHIRL_ARCS` streaks, `WHIRL_RADIUS` (the thrown axe's `HIT_RADIUS`) and
  `WHIRL_INNER` of it, white, red on a bloody one. Drawn by the bolts' node
  in the same pass (`_draw_whirls()`), each ring's streaks made once
  (`whirl_shape()`) and turned into place with `draw_set_transform()`:
  0.009 ms a frame in the container, where an arc a streak was 0.068
  (zz/whirlbench.gd).
- **The 1% turns twice as fast** (`BLOODY_TURN`, `turn_seconds()`,
  `cut_gap()` with it): 10 cuts a second on one monster, 2.5 swings - under
  a third of the Double Axe's server bound (8.5), so the books need nothing.
  Frames unchanged with the rolls forced (zz/barrierbench.gd --rolled: 8.7
  and 7.9 ms median before, 8.7 and 7.2 after; the extra physics is the
  extra cuts). **An axe cuts what it came past since the last check**
  (`_swept()`, `_turn_checked`), not only what it is on now, so no turn is
  too fast to skip a monster between two checks.
- **One cut a crossing** (the same 0.180.0) - the owner: "verify that
  sweeping between the axe's previous and current angle still respects
  per-monster hit cooldowns so a single monster sitting near the edge of
  the orbit doesn't get double-counted". 0.179.0's cooldown in time
  (`CUT_GAP`) never cut twice, but on the bloody turn it held one pass in
  five back. Now every crossing (an axe over a monster's angle) has a number
  in `_spun` (the turn, unwrapped); each monster keeps, per axe, the crossing
  that axe last cut it on (`_last_cut`), and that axe cuts it again only
  `LAP_APART` (half a turn) later. Per axe, not per monster: one number a
  monster let a moving monster's crossing creep on. `_barrier_sim()` runs
  real clocks (20/60/144 fps, 80 ticks) and matches every cut to a real
  crossing worked out from the geometry: 0 doubled, 0 missed of about 13,000;
  `_barrier_movers()` holds orbiting monsters to their true crossings (plain
  3.4 cuts a second orbiting with the turn, 6.6 against; the old cooldown
  flattened both to 5). The most on one monster, however it moves, is
  `AXES` a half turn: 20 cuts a second bloody, 5 swings - still under the
  server's 8.5.
- **The 1%'s gleam** (the owner: "adding a faint red gleam ... will make the
  double-speed rotation feel even faster"): a faint red halo behind each axe
  (the barrier's own `_draw()`, under its axes, unshaded), and the axes spin
  on themselves twice as fast. The blades stay white, so their reach still
  reads. Not flecks trailing behind: the warrior has no trails.

`_test_the_axe_barrier()` (testrunner_14); the API's test_presence.py checks
"ring".

### Which file owns which number

| question | lives in | example |
|---|---|---|
| How hard does it hit, how much HP? | `data/enemies/<el><family>.tres` | `icebushsniper.tres`: 14 damage, 208 hp |
| How does its shot move and look? | `scene/projectiles/<el><base>.tscn` | `icearrow.tscn`: speed 320, scale 1.25 |
| What does its ground hazard do? | `scene/projectiles/<el>puddle.tscn` | `icepuddle.tscn`: 5.0s, 2 tick, scale 1.25 |
| What does the boss's spike do? | `ELEMENT_PROFILE` in `bossprojectile.gd` | ice: 1.35 telegraph, 1.25 size |

**The `.tres` is a difficulty ladder, not a personality.** Dark is the hardest
tier and light the easiest, and damage and HP both rank the same way in every
family — that is tier, and it is deliberately orthogonal to element character.
Do not encode "ice feels slow" as lower damage; encode it as lower speed.

**Do not write `damage` into a variant scene.** `spawn_projectile_node()`
overwrites it with `EnemyData.projectile_damage` whenever that is above zero,
and every variant sets it. A `damage` line in `icearrow.tscn` is a knob that
lies.

### What each element means

Consistent across every family, which is what makes it learnable — ICE means
the same thing whether it is an arrow, a vine or a boss pillar.

| element | speed | scale | reach | reads as |
|---|---|---|---|---|
| light | 1.35 | 1.00 | 0.85 | fastest thing in the game, short |
| wind | 1.30 | 0.80 | 0.80 | fast, small, gone quickly |
| dark | 1.00 | 1.00 | 1.00 | normal, and hard to track |
| fire | 1.00 | 1.00 | 1.10 | normal, leaves the ground burning |
| water | 0.90 | 1.05 | 1.25 | slow-ish, long, spreads |
| ice | 0.80 | 1.25 | 1.30 | slow, big, reaches furthest |
| earth | 0.80 | 1.35 | 0.85 | slow, biggest, short |

`lifetime` is derived, not chosen: `reach / speed`. Reach is what a player
feels; a lifetime typed in directly will contradict the speed sitting above it.

Two levers are family-specific because the others are not real there:

- **The vine is stationary**, so its lever is `impact_frame` — which of six
  animation frames lands the hit. Light 2, wind 3, dark/fire/water 4, ice 5.
  Five is the last frame and is as late as it goes.
- **Arrows and orbs are screen-bounded.** Their `lifetime` is a failsafe, not a
  range. Leave it alone; tune speed and scale.

Dark's low-visibility signature is `self_modulate` alpha `0.78` on the sprite,
and it is deliberately **not** applied to puddles. A bullet you half-see is a
reaction test; a floor hazard you cannot see is just unfair, and dark is already
the hardest tier. If dark feels cheap in playtest, that alpha is the first knob
to back off — six files, one value.

### The floor coverage budget

Read `PUDDLE_CHANCE` in `bossenemy.gd` before changing any puddle number. A
65-pillar cast every 2.16s with a 2.5s pool would cover 44% of the room in
standing hazard; the constant exists to hold the real figure near 15%.

Every element currently lands between 0% and 23%. **Area goes as the square of
scale**, which is what makes this easy to get wrong — two multipliers in that
table are compensation rather than character, and both say so in their comment:

- **water 0.5**, because `extra: 2` means three pools per roll. At 1.4 it was 54%.
- **ice 0.8**, because scale 1.25 is 1.56x the area. At 1.2 it was 35%.

`bossprojectile.gd`'s `puddle_life_scale` (0.6) is what keeps a carpet from
turning ice's five seconds into a floor with no floor left.

### Adding to it

- **A new elemental variant of an existing family** — copy the `.tres`, the
  enemy `.tscn`, and the six-per-family projectile scenes, then add the scene to
  `Projectiles.BY_BASE` and to `ENEMY_PROJECTILE_SCENES` in `testrunner.gd`.
  Drag the enemy scene into the level; the respawner takes a census of what is
  already placed, so it repopulates on its own.
- **A new element** — append to `Element.Type`, add a hue to `HUES` and a colour
  to `COLOURS` (measure it off the art if the art exists first), add a row to
  `ELEMENT_PROFILE`, then build its scenes. An element with no scene falls back
  to the base and is recoloured at runtime, so it degrades rather than breaking.
- **Two registries map base scene to variant**: `src/shared/projectiles.gd` and
  `src/shared/puddles.gd`. Both key on the base scene's `resource_path`, so an
  `@export` pointed at something custom is not in the table and passes through
  untouched. Neither can preload a scene whose script it is attached to — that
  is why they are separate files and not constants on the projectile scripts.

### Attacks stop at walls, and nothing flies out over the black (0.69.1)

The owner, in the Big Field: "players can attack enemies through doors/walls"
and "i saw a projectile floating in the black". Every way a player hurts a
monster found it by overlap or by distance, and nothing asked whether a wall
stood between. Monsters already asked (`_has_line_of_sight()`); now players'
attacks ask the same question.

- **The rule is `Targets.clear_between()`** (`src/shared/targets.gd`): a ray
  on `BLOCKERS`, layer 1 (every TileMap, wall piece, crypt door and solid
  prop, the layer monster sight masks) and layer 2 (boss-gate bars). Areas
  never block. `can_reach()` asks it of a target's body; `short_of_wall()`
  stops a point `WALL_MARGIN` this side of the first wall. On a player,
  `can_hit()` and `reach_short_of_wall()` ask from `Targets.body_point()`,
  never the origin.
- **Why from the body.** The warrior's origin is 13 px above its feet, so a
  warrior pressed against a crypt door has its origin inside the door, and
  against a Big Field north wall (collision strips about 2 px thick) already
  past it, over the black. A ray that starts inside or past a wall does not
  see it. That is how a Double Axe thrown from there flew out into the black
  and spun.
- **What asks.** The sword (`_try_damage()`), the wave and the fan (not
  thrown when their start is past a wall; a wave's box asks from its middle),
  blade orbs, the spinning axe's every cut (thrown from this side of the wall
  too), the stalagmite, the meteor and its crater, the tank's ring, dynamite
  (landing, blast and chain), the healer's orb (a ray along each step; it
  homes only on what it can see), its aura (dropped and ticking), pets
  (nearest visible target; their shots stop at walls) and, until 0.155.1,
  the touch screen's auto-aim. A spell, throw or aura aimed past a wall lands this side of it.
  The meteor's pull does not ask: it hurts nothing, and a monster behind a
  wall slides along it as it would walking.
- **Small solid props count.** A pot, crate or pillar between you and a
  monster blocks a blow, as it already blocked the monster's shots at you.
- **The bush mage had four always-on 108 px boxes on the monsters' layer**
  (`attackbox*`, used by nothing). Any attack reading areas hit the mage
  anywhere in a 150 px square round it, through walls. They are gone.
- **A finisher's burst and fan start this side of a wall (0.70.0).** The
  owner: "warriors bullet projectile is spilling outside the map and is
  scattering in the black kind of like teleporting". The burst left from the
  middle of the monster's hurtbox, which stands taller than the wall its feet
  are behind - over a Big Field north wall, already in the black. It leaves
  from as far toward it as the wave can see, and an orb whose start is past a
  wall is not fired; so for the finisher's fan, and for another warrior's
  pictures, which a game from before 0.69.1 sent from its origin.
- **Nothing is left over the black.** A slash wave lives `MAX_SECONDS` (3) at
  most - one fired off this screen by another warrior never left it. An axe
  taken off while out tells everyone else's copy to come home, and a recall
  reaches a copy even with Options > "Other players' attacks" switched off.
- `_test_attacks_stop_at_walls()` builds a crypt door, a 2 px Big Field wall
  and boss-gate bars, and drives every class's attack on both sides; a code
  check fails any of the attacks above that stops asking.

### Every bullet vanishes over the black (0.72.1)

The owner: "white bullet projectiles from warrior fling in the black of the
map ... spraying across the map instead of vanishing". Walls stop bullets,
but the town, the Field and the boss arena have edges with no wall: water
or a cliff that stops a player's feet (a thick collision body, or none at
all past the last tile) while a bullet flies on over the unpainted black.
A probe walking a real warrior to every edge found 64 such leaks in the
town, 11 in the Field and 4 in the boss arena; the Big Field had none.

- **`MapBackdrop.black_at(node, world_pos)`** (`src/world/mapbackdrop.gd`)
  is the rule: true when the spot is not on any painted tile of the area the
  node is in. The backdrop builds a byte grid of 8 px cells (`BLACK_CELL`)
  from its `rects`, once per scene (cached in `_grids`, like `_covers`).
  A cell a painted rect touches is painted, so a bullet skimming the edge of
  the last tile is not cut early.
- **Only inside the area.** `black_at()` is false for anything outside the
  area the current backdrop belongs to, and false with no backdrop - a test
  arena, built without one, behaves as before.
- **Who asks, every tick.** Blade orbs (freed, no spark), slash waves and
  finishers (broken quietly: no burst out over the black), the monsters'
  arrows, fire, magic and poison shots, the healer's orb and every pet shot.
  The Double Axe takes the map's edge for a wall: it stops there and spins.
- `_test_bullets_vanish_over_the_black()` builds an area with a backdrop
  and checks each of those, the grid against `cover()` for the town, and
  that a node outside the area is never black.

