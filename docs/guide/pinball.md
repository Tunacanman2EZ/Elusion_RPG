# Guide: pinball

Covers the Beholder's Table.
Search this file for a heading; do not read it whole.

<!-- The sections below are moved word for word from CLAUDE.md (0.194.5). -->

### The Beholder's Table: pinball, step 1 (0.167.0)

The owner, of the sandbox's films: "the pinball looks amazing but we need
mor obstacle's and ramps every great pinball game had awesome mechanics",
"we also needs to speed up the entire game" ("in terms off ms"); then a
photograph of Stern's Venom: "usually a guide on bottom left and right of
board switches and levers i do not want the layout to be too easy"; and
"looks a little wobbly start building the minigame". It was grown in the
sandbox (zz/pinball5..11, never in this repo) and moved in whole.

- **A tile on the Minigames card** (minigamescard.gd, before the Testing
  Ground): "The Beholder's Table", TESTING and ANY CLASS, the owner's
  alone while it is built (`shows_pinball`, `Api.is_owner`). Go from town
  only (`_on_pinball_go()`), and it is **practice**: no request, no day,
  it pays nothing - so nothing is in gamedata.json or the API yet.
- **The screen** (`src/world/pinball/pinballscreen.gd`, no class_name,
  `open(tree, hud)`): a CanvasLayer at `LAYER` 90 with the table in a
  SubViewport of its own world (1280 x 720, keep-aspect), the character
  held where it stood and the town not drawn under it (`cover()`, as
  Crownfall). Leave asks twice during a game ("Sure?"; Escape twice);
  the end shows the score, the best of this sitting (`static var best`,
  never saved) and Again / Leave.
- **Controls**: Z, A, Left Shift or the left arrow are every left
  flipper on every floor, M, L, Right Shift or the right arrow the right
  ones; Space, Enter, S or the down arrow held pulls the plunger and the
  ball goes as hard as it was pulled (`PULL_SECONDS` 0.9, `LAUNCH_LEAST`
  1,250 to `LAUNCH_MOST` 2,150). A mouse: left button left, right button
  right. A phone: a finger on either half holds that side; with a ball on
  the plunger any finger pulls it. The browser's mouse echo of a touch is
  ignored for `TOUCH_QUIET_MS` (800), and losing focus or pausing lets go
  of everything (`_hold(side, down, who)` keeps who holds what).
- **The table** (`src/world/pinball/pinballrun.gd`, `extends Node`,
  `signal game_over`): three floors - the Town (the Tower orbit, the
  Portal ramp, the Bone Wall, the Crowned's keep and its Siege, the
  climb, the Caged Spirit ramp, the right orbit to the Well, L-V-L), the
  Big Field from 1,200,000 (the two eyes, the ramps, R-U-N, the high
  wire) and the Lair from 5,000,000 (the eyestalk banks, the Beholder,
  the Spiral). Inlanes, outlanes and guides at each foot, one-way orbit
  gates, kickbacks lit at each new ball, a ball save of `SAVE_SECONDS`
  (8). `BALLS` 3 and any extra ball won; the last one lost sets `over`
  and emits `game_over`. `attract` plays it by itself (the films).
- **A frame**: the table steps at `FPS` 60, `STEPS` 8 a step, from an
  accumulator (at most 4 steps a frame), whatever the screen's rate. The
  camera only slides up and down (x fixed at `CX`), with slack round the
  ball (170 px above, 110 below) and eased (`1 - exp(-dt * 3.2)`); the
  node's physics interpolation is off, because it moves in `_process`.
- **Drawing** (pinball9 on the sandbox's bench): the still floor painted
  once (UPDATE_ONCE), what moves on a floor painted only while that
  floor is on screen (screen-corner rays onto its plane; `get_frustum`
  was unreliable), still meshes joined by material, two shadow splits,
  sprites casting none - 1,631 draws a frame to 730, scripts about 5.9
  to 3.2 ms.
- **Art**: his own (art/tiles, art/enemy, art/maincharacter, art/doors)
  and whole Clockwork Raven cells from art/pack (essences, eyes, coins,
  potions, the loot bag), credited on the game-over picture; the rest is
  drawn by code. Without art/pack those pictures are simply missing.
- **Next** (his call): score and gold through the server (server first),
  phones and speed, then his own sounds into the table's cue slots.
- `_test_the_beholders_table()` (testrunner_13.gd, which testrunner.gd
  now extends): the plunger (waits, pulls, a short pull softer), every
  left flipper on the left button, the lit lane moving once a press, the
  third ball ending the game and an extra ball playing on, the camera
  (never sideways, slack, follows past it), the screen's keys, touches,
  mouse, focus-out and Leave twice.

### The Beholder's Table pays, and plays on a phone (0.168.0)

The owner, 17 Nov: "resume pinball", then, to the plan (three games a day,
a gold every 2,000 points, at most 3,000 a game), "make it mobile also";
18 Nov, playing 0.167.0: "screen got stuck here" (a ball held in the
Field's right orbit, under the panel - below) and the gale. The server's
half is the API's CLAUDE.md, "The Beholder's Table" (MG-18): it ships
first. 0.167.1 (Crownfall's tile, above) never shipped and went out in
this one.

- **Three paid games a day** (minigamescard.gd `_on_pinball_go()`): Go asks
  POST /api/minigames/enter `{"game": "pinball", "slot": n}` and opens the
  table on the run with its `pays` and the account's `best_score`. A 409,
  or none left by the list (`pin_left`, `pin_wait`), opens it as practice
  at once (run 0). The tile says "Ready - 2 of 3 games left today · best
  1,234,567", or "Practice - paid games back in 13h 20m".
- **The gold on the panel** (pinballscreen.gd `gold_now()`,
  `purse_words()`; pinballrun.gd `purse_text`, drawn on the title row under
  Leave): "617 GOLD", "3,000 GOLD · MOST", or "PRACTICE".
- **Paid once** (`_pay()`): Game Over, Again or Leave sends POST
  /api/minigames/finish `{"run": id, "score": n}` with the table still
  (`paused`), the answer's gold, held back and best on the results ("617
  gold into your purse", "A new best!  1,234,567"), the HUD's line
  (`HealerScreen.paid_line()`) and the purse (`set_gold`). Not reached:
  "Could not reach the server", and Again or Leave tries again - Leave
  never closes on an unpaid game. Again asks for the day's next game, and
  with none left plays practice.
- **On a phone** (pinballrun.gd PHONES, `on_phone()`: web_android,
  web_ios, android, ios; `pretend_phone` for the suite): no shadows, no
  glow, the fill lights out (ambient `PHONE_AMBIENT` 0.95 for them), the
  3D at `PHONE_3D_SCALE` (0.75, bilinear; the panel stays sharp), each
  floor's moving layer and each eye painted at `PHONE_PAINT` (0.5). The
  table plays the same. Measured in the container (software drawing, so
  the ratio is the point): a frame 310 -> 145 ms.
- **On a touch screen** (pinballscreen.gd): Leave at `TOUCH_LEAVE_BOX`
  (120 x 54), each new game says "‹ HOLD: LEFT FLIPPERS" and "RIGHT
  FLIPPERS: HOLD ›" for `HINT_SECONDS` (5, fading), and "HOLD ANYWHERE TO
  PULL · LET GO TO LAUNCH" while a ball waits on the plunger.
- **The camera stops at the floor's foot** (`CAM_FOOT` 290): a ball on the
  plunger put half the view off the table, into the stars.
- **The gale is fair** (the owner: "when wind is blowing its a instant
  loss because ball travels here and thats it over", with a picture of
  the Town's left side): it pushed at 620 px/s a second everywhere, the
  flippers and outlanes too. Now `GALE_PUSH` 310, and still air below
  `GALE_CALM` (380 px over each floor's foot): it bends shots up the
  table, never a ball into an outlane. (A plain player in the sandbox -
  0.1 s late, one flip in six missed, no aim - drained no more in the old
  gale than in calm, so his ball may have been one already headed down
  the left side: the far left funnels into the left outlane.)
- **No ball kept for ever** - the table's own bot, 60 games of ten
  minutes (zz/pinstall.gd), found three: the Field's right-orbit guide
  ended 22 px from its gate (a ball needs 26) and held a ball between them
  - it ends 40 px higher now; a ball slow on the level top of XL2 stopped
  on its ride - a level stretch crawls at `RIDE_CRAWL` (90 px/s); and the
  nudge read speed, so a ball rattling in a corner was never nudged, and a
  ball cradled on a held flipper was. Now a ball within `STILL_REACH` (24
  px) of one spot for `STILL_SECONDS` (1.5) is nudged, up to `NUDGE_UP`,
  never one on a flipper held up (`_cradled()`). After: no stall in 60
  games.
- testrunner_13.gd: `_test_the_table_never_traps_a_ball()`,
  `_test_the_table_pays()` (the panel's gold, the finish once, Again,
  practice, Leave unreached and again, the card's Go, a 409 and practice
  with no request), `_test_the_table_on_a_phone()`,
  `_test_the_gale_is_fair()`, and the camera's foot in
  `_test_the_beholders_table()`. Each sabotaged and watched go red.

### A rattled ball freezes the bumpers, then they thaw (0.176.6)

The owner, 2 Dec, with a video: "bumpers in pinball need to stop bumping
after 3 taps to prevent ball from getting stuck on bumpers", then "perhaps
they can freeze after 3 hits then defrost". Measured first: of 132 balls
dropped round the 11 bumpers (seeded, 10 s each), the worst rattled 11 kicks
in a row, 8 drops 5 or more - bumper to bumper across a cluster, so one
bumper alone was hit about once a second. Counting each bumper's own hits
(the first try) stopped almost none: still 11.

- **The ball counts its taps** (pinballrun.gd `_count_rattle()`): every kick
  is a tap, scored or not; each within `BUMPER_RATTLE` (0.75 s) of the
  ball's last bumper is the same rattle (`ball["rattle"]`,
  `ball["since_bump"]`, timed in the ball's step). Its `FREEZE_AFTER`-th
  (3rd) ices the bumper it kicked off (`_freeze()`), and while the rattle
  lasts any other bumper it touches ices **before** it can kick - no fourth.
- **Frozen** (`frozen()`, `b["frozen"]` counting down `FREEZE_SECONDS`, 2):
  no kick, nothing scored, the ball comes off at `FROZEN_BOUNCE` (0.45) of
  its speed, so gravity takes it out; "FROZEN" and an ice burst once.
- **The look** (`ice_share()`): body, light and floor ring lerp to `ICE_LOOK`
  and the gem on top swaps to the ice land's (`pack["ess_ice"]`) while more
  than half iced; it thaws over the last `THAW_SHARE` (0.4) of its time.
- After: the same 132 drops, worst 4 in a row, none 5 or more.
  `_test_a_rattled_bumper_freezes()` (testrunner_14) replays the probe's
  five worst drops exactly (same seeded draws), with freezing off (11) and
  on (at most 4). `stats["frozen"]` counts them.

### The camera keeps up with a falling ball; the launch is seen (0.168.2)

The owner: "when the ball is falling fast the camera dousnt track it very
well and it flies past my flippers before i can see". A still camera shows
the table from about 900 px above its line to 240 below (the ball on its
line at row 469 of 720); eased at 3.2 a second, a ball falling at 2,000
px/s ran 600 px past it - measured, as low as row 1,088, the flippers off
the screen too. pinballrun.gd `_follow()` now:

- **looks ahead**: it aims `CAM_LEAD` (0.15 s) along the ball's way, at most
  `LEAD_MOST` (1,800) px/s of it;
- **follows a falling ball faster**: its rate rises by up to `CAM_FAST` (6)
  a second, all of it at `FALL_FAST` (1,500) px/s;
- **never lets it out of sight**: the ball no more than `CAM_DOWN` (170)
  below the camera's line or `CAM_UP` (650) above - past that the camera
  moves with it that frame. The floor's foot (`CAM_FOOT`) still holds it.
  Measured after: the ball no lower than row 633, and the flippers on
  screen (row ~690) by the time it is 120 px over them.

**The launch, seen** (`_paint_launch()`, `LAUNCH_BOX`): the plunger's lane
is under the panel and below the view's foot - "i could not tell if it was
charging up" (his first report on 18 Nov). While a ball waits on it, a bar
left of the panel fills with `pull`, gold to fire, a mark each quarter,
MAX when full.

`_test_the_beholders_table()` gained the fast fall: a ball dropped at
2,000 px/s stays on the screen and the flippers are in view as it reaches
them (sabotaged - no window, no lead - it went to row 950: red).

### The kickbacks moved up the side walls; the table opens quicker (0.168.2)

The owner: "ball hits bumpers on right then just falls down to the lose a
ball area the bounce backs are too low on the board and it takes almost 6
seconds to launch the minigame".

- **The bounce-backs** (pinballrun.gd `_base()`, `BOUNCE_*`): on the Town
  floor (the only one with outlanes) each side wall slid straight into its
  outlane's 93 px mouth, so a ball down a side was gone - off the right
  bumpers with no flips, 45 of 80 drained that way. The wall's foot, from
  `BOUNCE_FROM` to the outlane's outer wall at `BOUNCE_TO_Y`, is a kicker
  now, and **it is that side's kickback, higher up the board**: while the
  side's KICK is lit, a ball coming down it is thrown back up the table
  (`BOUNCE_KICK` 1,150 px/s, keeping `BOUNCE_KEEP` of its slide) and the
  light is spent, with the KICKBACK banner and count the low one gives;
  dark, it is a plain wall and the ball rolls in. The low kickback in the
  outlane shares the light. The wall burns in the kickback's orange while
  lit (`KICK_CREAM` dark).
- **Always on was far too easy.** zz/pinhuman.gd plays like a plain player
  (reacts 0.1 s late, misses one flip in six). Always on, its games went
  from about 130 s to 400 s, calm drains from 1.3-1.6 a minute to 0.54, the
  median score from about 10M to 77M. Lit only, on
  the same 24 seeds as the old table: 135 -> 228 s a game, calm drains
  1.42 -> 0.89 a minute, the right outlane 33 drains -> 18, the median
  9.8M -> 29M (the old median already reached the day's gold cap). The owner does not want
  the table too easy: **play the plain player before making a save
  stronger**, on the same seeds as the old table.
- **The table opens quicker** (pinballscreen.gd): it preloaded
  healerrunscreen.gd for one line of words, `paid_line()`, and that pulled
  in the Healer's Run, its party and the field script - 561 of the 792 ms
  the screen's script took to load in the sandbox. The line is the
  screen's own now (the suite holds the words equal); loading and building
  the table 922 -> 201 ms in the sandbox. And the card
  (minigamescard.gd `_open_table()`) says `OPENING` ("Opening the
  table...") on the tile and draws it before the table loads, Go held
  meanwhile: the load is one long frame, longer in a browser.

`_test_the_table_opens_and_bounces_back()` (testrunner_13): the paid line,
a lit bounce-back (back up, the light spent) and a dark one (rolls in),
and OPENING drawn before the table opens.

### The table loads behind a cover; the catchers higher; the wind an updraft (0.168.3)

The owner, on his phone after 0.168.2: "on phone it still takes to long to
start the game up if needed we can improvise with a loading screen or a
countdown also the wind i think need to change it keep blowing the ball
into the gutter and the gutter catchers are still to low to actually bounce
the ball back into the game".

- **The loading cover** (pinballscreen.gd `_open_steps()`): the screen no
  longer preloads pinballrun.gd (190 KB of script). `RunScript` is a static
  var the cover loads (`RUN_PATH`), so the screen is up at once: the crowned
  beholder's eye (art/pack; no picture in a clone without the pack), the
  name, a bar and a line of words. Each step is a frame of its own
  (`_shown()`: two process frames, so the cover is drawn as it stands): the
  script, the run (`build_later` and paused, so `_ready()` builds no 3D),
  its 3D board (`build_world_now()`, which also places the camera and the
  world as the first frame shows them), then two draws behind the cover -
  a phone readies its shaders on the first. Then 3, 2, 1 (`COUNT_STEP`)
  over the table as the cover fades (`COVER_FADE`, its words gone at once),
  GO! (`GO_SECONDS`) and the run unpaused. **The count runs by the wall
  clock** (`_count_ms`): the engine cuts a slow frame's delta to 0.1 s (8
  physics steps at 80 a second), which dragged it out threefold in the
  container. Keys, touches and Leave wait while the cover builds (Leave is
  hidden); Again builds a new table the same way ("A new table..."). The
  suite's screens (`headless_run`) still open at once. Measured in the
  container (software GL, about 330 ms a frame): the cover up 0.08 s after
  Go, the board's build and first draw one 1.1 s frame behind it, the count
  at 2.9 s, GO at 4.5 s. The card's "Opening the table..." stays.
- **The catchers higher** (pinballrun.gd `_base()`): measured on 150 loose
  balls, the low kickback threw straight up its own lane and 9 of 29 came
  back down the same wall and drained. The bounce-back is the side wall's
  whole lower part now (`BOUNCE_FROM` 100, 486 over the foot; it was 190,
  404). While lit any touch kicks - a roll down it pressed too lightly for
  a slingshot's 110 px/s - and every kick is aimed: the bounce-back at
  `BOUNCE_AIM` (270 toward the middle, 1,120 up), the low kickback at
  `LOW_KICK_AIM` (80 in, 1,900 up). On 300 loose balls: 205 caught high (84
  of 150 before), 84% of them still in play 5 s on; the low one fired 24
  times, 71% in play. 360 in was tried and was worse (81%).
- **The wind is an updraft** (`_feel()`, `UPDRAFT_*`): the gale blew
  sideways, and even halved and stilled over the flippers (0.168.0) a gale
  toward a side sent 22 of 150 balls down that side's outlane, against 4 in
  still air. He chose an updraft over gusts that swing or a wind to the
  middle: lift of `UPDRAFT_LIFT` (0.45) of gravity, and a fall faster than
  `UPDRAFT_FALL` (700 px/s) eased toward it, `UPDRAFT_EASE` (3) of the way a
  second; never sideways. Its banner is "UPDRAFT - THE BALL HANGS", its
  streaks rise up the floor, and `wind_dir` is gone.
- **Difficulty**, the plain player (zz/pinhuman.gd) on the same 24 seeds:
  0.168.1 135 s a game, 1.42 calm drains a minute, median 9.8M; 0.168.2
  228 s, 0.89, 29M; 0.168.3 169 s, 1.25, 21M. In the wind 1.46, 1.03,
  1.03 a minute, and in 0.168.3 none down an outlane on its own (six of the
  seven down the middle). Higher, it catches more often, so its light is
  spent sooner.

`_test_the_table_loads_behind_a_cover()` (the cover at once, keys held, a
step a frame, the board built and held, 3 2 1 GO, Again),
`_test_the_wind_is_an_updraft()` (it was `_test_the_gale_is_fair()`), and
`_test_the_table_opens_and_bounces_back()` now catches above the outlane's
mouth and a gentle roll; the cover's checks and the gentle roll sabotaged
red (built at once; the old 110 px/s rule).

### Prongs, a cooler phone, a ball lighter than water, a wider view (0.168.4)

The owner, with a picture of the corner where a catcher meets its outlane's
outer wall: "we need to add prongs on both of these corners its to easy for
the ball to fall down", and "also phone started to overheat on minigame".
(He then asked for the catcher to be a bumper too, and took it back - "they
both are i see it just has a timer": it kicks while its KICK is lit.)

- **The prongs** (pinballrun.gd `_base()`, `PRONG_TIP`): from that corner a
  rail sticks in over the outlane's mouth to a post at (300, 378 over the
  foot), mirrored. The mouth was 65 px from the corner to the inlane's post,
  three balls wide; past the tip it is 35, a ball and a half. The plain
  player on the same 24 seeds, no prong / tips at 290, 297, 300, 304: calm
  drains 1.25 / 0.69 / 0.78 / 0.74 / 0.60 a minute, games 169 / 303 / 291 /
  274 / 359 s, median 21M / 50M / 49M / 40M / 57M, outlane drains 36 / 31 /
  18 / 22 / 18. **Any prong about halves the drains**, outlane and middle
  both (a ball off a prong goes to an inlane and a flipper). Ten games at
  300 mapped for a ball at rest 3 s or a loop: none. If it plays too soft,
  make it harder elsewhere rather than take the prongs out.
- **Cooler on a phone** (light mode; the PC is unchanged): the owner's phone
  was already held to 30 fps (`Settings.PHONE_FPS`), so the work per frame
  was cut. A phone's browser draws with the Compatibility renderer, where
  every light a mesh is in draws it again, so `_light_at()` makes every
  table light hidden there (bumpers, eyes, Beholder, portal, tower; the
  fills already were). The panel is its own node (`panel_node`,
  `_paint_panel_layer()`, under the HUD node so the game over's dimming
  still covers it) and, with each floor's moving layer and each eye
  (`_paint_layer()`), is painted every `PHONE_EVERY` (2) frames; those
  layers' pictures are drawn then and only then (`UPDATE_ONCE`, left
  disabled between). Sparks, popups, the hero cards and the LAUNCH bar stay
  every frame. pinballscreen.gd `cover()` also hides every visible
  CanvasLayer under its own (the HUD, the touch buttons), which went on
  being drawn beneath the opaque screen; `uncover()` - also on
  `_exit_tree()` - shows them again. **Not measured on a phone**: the
  container renders in software, where the pieces off were 9 ms (lights),
  12 (panel) and 12 (moving layers) of a 158 ms frame. If it still runs
  hot, the 3D at under `PHONE_3D_SCALE` (0.75) is the next step.

- **Lighter than water** (`_feel()`, `TIDE_*`, `_surface_at()`): the
  owner, "with the water i want to pretend the ball is lighter then water".
  High tide lifted the ball by 0.55 of gravity and slowed it, so it sank
  slowly. Now the water lifts it by `TIDE_BUOY` (1.6) times gravity, by the
  share of it under the surface (`_surface_at()`, the drawn waves -
  `WAVE_HIGH`, `WAVE_EVERY`, `WAVE_SPEED` - which the picture now draws
  from), and takes `TIDE_DRAG` (4; 2 left it bobbing 22 px for seconds) of
  its speed a second while under. It rises to the surface, rides the waves,
  and comes down with the water as the tide goes out; one falling in at
  1,500 px/s dives to about 3,400 (the flippers are at 3,460) and comes back
  up. A ball afloat (`_afloat()`) is never nudged as stuck.
- **A wider view** (`CAM_FOV` 56, `CAM_SIDE` 2.1; they were 52 and 1.55):
  "i cannot see all of the right side of the map we need to zoom out on the
  board just a little bit". The right wall and the plunger's lane sat under
  the LAUNCH bar; now the right outlane, its KICK and the wall are clear of
  it and the left side is still in. Pictured at 52, 56 and 59, and at 56
  with the view moved over 1.85 and 2.1.

`_test_the_table_on_a_phone()` (no lights on a phone, the moving layer
painted every other frame, the panel apart, a PC's table unchanged, the
layers under the screen hidden and shown again), the prongs in
`_test_the_table_opens_and_bounces_back()`, and
`_test_the_ball_floats_on_the_tide()` (rises and rides the surface, bobs
unnudged, comes down with the tide, a dive comes back up); all sabotaged
red (the float with the old tide).

### The camera leans toward a wall; shorter prongs (0.168.5)

The owner: "viewpoint still needs to be a little wider i need to see the
ball on the right side", and of the prong's post, "reduce the size of this
a bit i need the ball to still have a chance to enter that area".

- **Why widening alone could not do it**: the table's foot is the part
  nearest the camera, so the widest on the screen - about 1,180 px of it
  at 56 degrees, against the 818 clear of the LAUNCH bar and the panel. A
  ball on the plunger was drawn at x 1,080, under the panel, and the left
  wall at -132. Fitting it all would take a table about half as small
  again.
- **So** (pinballrun.gd `_follow()`): `CAM_FOV` 60 (56), and the camera
  eases sideways toward a ball near a wall - `cam_x`, still within
  `PAN_FREE` (250) of the middle, past it following the rest, at most
  `PAN_RIGHT` (330) and `PAN_LEFT` (100; the left was nearly all in, and
  150 left 104 px of stars), `PAN_EASE` (2.5) of the way a second. It
  follows the middle of the balls on its floor, as the height does.
  Measured: a ball on the plunger at x 702 and the right wall at 727-743
  (the LAUNCH bar is at 818); one at the left wall at 112; a ball about the
  middle moves it not at all. The old check "the camera never slides
  sideways" became "not after a ball about the middle". The docstring's
  "never sideways" was the owner's "a little wobbly" about a camera that
  chased every move: this one has slack and eases.
- **Shorter prongs**: `PRONG_TIP` (290, 377); it was (300, 378). The gap
  beside the inlane post is 1.87 balls (1.45). The plain player at 290
  (0.168.4's table, 24 seeds): 0.69 calm drains a minute, 31 outlane
  drains (no prong 36; 300 22).

`_test_the_camera_leans_toward_a_wall()` (the plunger's ball clear of the
LAUNCH bar, the left wall's in, the middle unmoved, eased not jumped;
sabotaged red with no pan); the prong's check now reads 1.87.

### Pinball draws less each frame (0.168.7)

The owner: "pinball is running a little heavy on my machine can we optimize
even more?", and his readout on his PC (i9-14900K, RX 6800 XT, a 100 Hz
screen): fps 100 capped by vsync, frame 10.00 ms, busy 10.24 ms, process
9.10 ms, "draws 14 (+974 redrawing a picture)". Not a runaway frame rate:
the main thread full every frame, and most of it handing the graphics card
the table's draws (the game's code measured about 2 ms of it, the table
playing itself headless).

- **Where the draws were** (the sandbox, a frame, by view): the table's 3D
  267, the canvas over it 218 - of which **the side panel 195** - each
  floor's moving layer 164 and 73 (two on screen), each eye 22. A canvas
  is drawn again every frame even when nothing in it changed:
  queue_redraw() less often saves the painting, not the draws. (The floor
  picture, UPDATE_ONCE, reads 86 a frame from its own info, but switching
  it off changes nothing - it is a stale number.)
- **The panel is a picture of its own** (pinballrun.gd `panel_vp`,
  `PANEL_BOX` 856, 0, 424 x 720, transparent): `panel_node` paints into it,
  drawn once each time it is painted - at most `PANEL_HZ` (15) a second -
  and shown over the table as one Sprite2D ("panel"), under the HUD node as
  before (the game over's dimming covers it). It looks the same, pictured
  side by side.
- **The floors' moving layers and the eyes**: painted and drawn once each
  time they are due, at most `PAINT_HZ` (50) a second, by the clock
  (`_layers_at`); left as they are between (`_paint_layer()`). Half the
  frames at 100 Hz; a phone keeps every `PHONE_EVERY` frames.
- **Round meshes as fine as the camera shows** (`_put()`): Godot's
  defaults drew a sphere of 4,224 triangles (64 x 32), a post of 512 (64
  round, 4 rings), a ring 64 x 32. Now at most 32 x 16, 28 round with no
  rings, 40 x 12: 209,600 triangles a frame -> 74,300.
- **What it should come to at 100 fps**: about 460 draws a frame here
  against 785 (the panel about one frame in seven, the layers every other),
  so roughly 560 for his 974, before the 3D below. Not measured on his PC;
  his readout will say. Not touched: the town's physics under the table
  (1.9 ms a tick in his readout).

**More, the same version** ("lets do it i have to optimize to max
efficiency"). The sandbox now runs Godot's Mobile renderer, his, on
software Vulkan (`apt-get install mesa-vulkan-drivers`, then
`--rendering-driver vulkan --rendering-method mobile` under xvfb), which
counts shadow draws; the OpenGL renderer counted none and drew every mesh
twice (a second pass for the shadowed sun).

- **The 3D was a draw for every mesh in view and another for its shadow**:
  four fixed views (zz/pin3d.gd, zz/pinshot3d.gd), draws + shadow draws,
  274 / 295 / 265 / 154. Now **178 / 185 / 155 / 90**, the pictures side
  by side the same.
- **Joined by look, not by material** (`_merge_still()`, `_look_of()`): 111
  materials were 53 looks (each `_mat()` call a new one). A material
  something changes in play stays itself (`stripe_mats`, `ball_mats`,
  `floor_mats`, the glow rails, `lock_mat`, `spinner_mat`, `magnet_mat`,
  `spirit_mat`, `gate_mat`, and any a kept node wears). A look is joined a
  floor at a time, not in 400 px squares.
- **But a mesh is lit by 8 omni lights at most** (`LIGHTS_EACH`, both the
  Mobile and Compatibility renderers): the first try, a floor a mesh, lost
  the bumpers' glow on their rims and a warm lamp on the right rail. So
  `_lit_parts()` grows each join piece by piece (rows of 400 px, then
  across) and starts a new one before it would reach a ninth lamp -
  counted as the renderer pairs them, the lamp's CUBE of reach, not its
  ball (`_lamps_on()`; the ball still lost one). The old squares reached
  9 or 10 in places and dropped one: a few hundred pixels are a touch
  brighter now, where a lamp was lost before. A phone's lamps are out, so
  there a look is one mesh a floor (48 joined meshes on a PC, 24 on a
  phone).
- **The shadows apart**: a shadow needs only the shape, so every plain
  piece's (solid, no billboard, not grown - `_plain_shadow()`) goes into a
  few `SHADOWS_ONLY` meshes, one a floor, cull mode and kind of mesh
  (`shadow_meshes`, 6), with a plain material; the joined meshes cast
  none. None on a phone (no shadows). Shadow draws 84-159 -> 41-74.
- **A flipper's three ivory parts are one mesh** under its pivot.
- The table's meshes 222 -> 168 (6 of them shadow only).
- **The words together** (`_text()`, `_hold_words`, `_write_held_words()`,
  `_word_kinds()`): a canvas batches alike draws in a row, and a word
  between two shapes broke it twice. The moving layers and the panel now
  hold their words and write them together, each kind (font, size,
  outline) in the order its first was asked for, outlines then letters, so
  where two kinds cross the later is still on top. The panel's dot screen
  lines go over its words, so they are written before them
  (`_words_between()`); the ramps' shadows still go over the floor's
  words. Ground floor's moving picture 168 -> 132 draws, the next 73 ->
  59, the panel 207 -> 121; the pictures pixel for pixel the same at three
  moments of a seeded game (zz/pinlayers.gd).
- Left: kept pieces (bumpers, targets, kick walls, gates), the sprites,
  the town under the table. The draws left that cost most are the moving
  layers' shapes - each polygon, arc or circle is a draw of its own.

`_test_the_table_on_a_phone()` (testrunner_13) holds a PC's layers to
`PAINT_HZ` and the panel to its picture and `PANEL_HZ`, and no sphere or
post over 32 round; sabotaged red (both at 1000, a 64-round post). It also
holds the joins (over 600 pieces in 20 to 120 meshes, none reaching more
than `LIGHTS_EACH` lamps, fewer on a phone), the shadow meshes (1 to 12,
shadow only, no joined plain mesh casting, none on a phone) and the held
words (waiting while held, kinds in first-asked order); each sabotaged red
(no lamp limit, no shadow meshes, no holding).

