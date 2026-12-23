# Guide: phone and browser

Covers touch controls, small screens, browser quirks.
Search this file for a heading; do not read it whole.

<!-- The sections below are moved word for word from CLAUDE.md (0.194.5). -->

### A font with no glyphs of its own draws on Windows and not in a browser

The town sign said "Goal: slay the Crowned" in the desktop game and showed a
row of boxes with hex numbers in them on play.elusionrpg.com - 47 6F 61 6C, the
letters' own codes. Its label pointed at a `FontFile` embedded in `sign.tscn`
with no font data at all (the inspector's "New FontFile", never loaded). On a
desktop Godot borrows a system font for every glyph a font lacks, so nobody
saw it; a browser has no system fonts to borrow. The label now inherits the
theme's font. `_test_every_font_draws_without_the_os()` fails on any empty
`FontFile` in a scene or resource, and checks every letter on the sign is in
the font it resolves to. A `SystemFont` (the chat's) is fine: Godot documents
that it falls back to the default theme font where there are no system fonts.

**A letter the font does not have is the same bug, one character at a time.**
6 Oct: a box with a code in it before every name in the Staff window on the
web. The online dot was the letter ●, and the game's font - Godot's built-in
Open Sans, with no theme or project font set - has no ●, nor ○, ▸, ▾, ♛, ◆, ✓
or →. They were in the Staff, Friends, Guild and Trade windows. They are
drawn now, by `src/shared/marks.gd` (a few rows of pixels each, cached per
colour, `make()` for a TextureRect, `texture()` for a Button's icon), and
`_test_every_ui_character_is_in_the_font()` reads every double-quoted string
in `src/` and `scene/` - comments and docstrings left out, `src/tools/` too -
and fails on any character `ThemeDB.fallback_font` cannot draw. Before using a
symbol in a string, ask the font: `ThemeDB.fallback_font.has_char(ord)`. The
ones it has include • · — – … × » « › ‹ °.

### A phone on its side fills its screen (the same 0.134.7)

The owner: "mobile also doesnt fill screen when i tilt". project.godot keeps
the aspect (16:9, every .tscn offset placed against 1280 x 720), so a phone
on its side - 19.5:9, 20:9 - had black bars down both sides.

- **A phone keeps the height** (settings.gd `aspect_for()`, set in `_ready()`
  from `on_phone()`): the game is still 720 tall and a wider screen is a
  wider view. Upright, keep_height letterboxes as before. A computer keeps
  the aspect: nothing there moves.
- **The bars are pinned to the bottom right**, as the hotbar is
  (characterhud.tscn: health, mana and stamina anchored to the corner, the
  same spots at 16:9). They sat at fixed offsets from the left, so a wider
  screen pulled the hotbar away from them. The food chip copies the stamina
  bar's anchors and goes with it. testrunner_5's "clear of the health and
  magic bars" reads the anchor now.
- **Checked at phone width** (1688 x 780, the low render resolution, touch
  on): login, character select, the world, inventory, equipment, stats, map,
  chat, friends, players, party, guild, kills, kingdom, controls, options,
  bank, the touch menu, the Healer's Run and the Mage's Stand. Windows sit
  by their own anchors (centred, or by the edge they belong to); the
  minigames keep their pictures' shape, centred, their counters at the
  screen's edges.
- `_test_a_phone_on_its_side_fills_it()`: the aspect for a phone and a
  computer, set at start, the bars pinned with the hotbar, where they were at
  16:9, and the same distance from the hotbar at 20:9 and 21.6:9.

### Phones move the world 60 times a second (the same 0.134.6)

The owner: "physics are costing me when pcs and phones can easily handle what
im doing", then "lets focus deep on this". His readouts: on his PC physics
is 0.4 to 1.6 ms a tick of 12.5 - drawing was the cost there - and on his
phone in the Endless 20 ms a tick. 80 ticks a second is a feel decision
("Speed on day 1"), so a PC keeps it:

- **`physics_rate`** (settings.gd PHYSICS): "smooth", 80 a second and
  Godot's 8 ticks of catch-up after a slow frame; "light", 60 and at most
  `PHYSICS_CATCH_UP` 4 - a quarter fewer ticks, and a slow frame on a phone
  lets the game's clock slip a little instead of spending the next frame
  catching up, which made that one slower still. `apply_physics_rate()`
  writes `Engine.physics_ticks_per_second` and
  `max_physics_steps_per_frame`; physics interpolation keeps bodies drawn
  smoothly between ticks either way.
- **Phones are put on Light once**: a third `PHONE_STEPS` step, so a phone
  tuned by 0.55.0 gets only this and a player who sets Smooth back keeps it.
- **Options > Performance > Physics** (`%physicsrate`, Smooth (80/s) / Light
  (60/s)) - every setting has a control. The window is 712 tall now (702),
  inside 720, nothing scrolls.
- **Nothing counts ticks as time**: every `get_physics_frames()` use is a
  same-tick cache or a stride (baseenemy.gd's seats, waits and sight;
  touchcontrols' aim), presence sends by the clock (`SEND_SECONDS`), and the
  readout's physics budget reads the rate.
- **Measured** (zz/endlessbench.gd, the Endless at 2,960 slimes, a warrior
  attacking, headless): Smooth 80 ticks/s, physics 69 ms of every second;
  Light 60 ticks/s, 55 ms - a fifth less, frames the same.
- `_test_phones_move_the_world_lighter()` (testrunner_10); the phone steps
  check in `_test_a_phone_saves_its_battery()`.
- **His call still**: try Light on the PC (Options > Physics); if it feels
  the same, the default can be Light everywhere.

### On a phone: the touch pad (0.53.0)

The owner: "make the game mobile", and of the ways to, "Phone browsers
(Recommended)". Phase 1 is "playable on a phone"; the windows by touch and
text sized for a phone are the next two.

- **Everything is played through input actions** (move_*, sprint, attack,
  interact), so a phone presses the same ones. **TouchControls**
  (src/systems/touchcontrols.gd, an autoload) holds what the thumbs are doing
  and, once a physics frame and before any other node's
  (`process_physics_priority` -1000), turns it into `Input.action_press()` /
  `action_release()`. The player, the shops, the bank, the fire, the fishing
  spot, loot bags and levers read the actions and cannot tell.
- **On at the first finger, off at a key** (`_input`): a key typed into a
  text box does not count (a phone's own keyboard sends keys), nor does the
  first finger's copied click (`InputEvent.DEVICE_ID_EMULATION`); a click
  from a real mouse does. Off lets go of every action it pressed.
- **The pad** (src/ui/touchpad.gd) goes on every HUD as its **first child**
  (`TouchControls.attach()` from `characterhud._ready()`), so every bar,
  button and window there is over it and takes a touch first. A floating
  move stick in the left 42% of the screen (it lands exactly where the
  thumb does and follows it past its rim; eight ways, `move_way()`), and
  round Attack above the hotbar: Use, Run (on for this run - ends as the
  thumb leaves the stick) and the healer's Aura (`touch_skill_name()`).
  Buttons answer by finger, so two thumbs are two presses. **Thumb-sized**:
  the sizes are CSS pixels (`thumb_scale()`: devicePixelRatio over the
  stretch, 1 on a laptop, about 1.85 on a phone held sideways, at most 2.4).
- **The first finger is a mouse too** (Godot's emulate_mouse_from_touch):
  that is what presses the HUD's buttons. The player takes no copied click
  (`_unhandled_input`), so a thumb on the stick is not a swing; **a finger on
  the world** - on nothing else - is an attack in TouchControls instead,
  whichever finger, aimed where it touched (`world_point_at()`, the cursor's
  rule), and a tap quicker than a frame still lands once and aims there.
- **The aim** (`aim_for()`, asked first by `aim_point()` while the pad is
  on): a finger on the world; the Aura or Attack button dragged; else the
  facing. The aim ring shows it. (Until 0.155.1 the nearest monster within
  AUTO_AIM_RANGE came before the facing; see "No auto-aim on a touch
  screen".)
- **Held, Attack keeps attacking** only where a second press is another of
  the same (`touch_attack_repeats()`: the warrior, but not with the Double
  Axe out; the mage), pressed again when the class is ready
  (`touch_attack_ready()`), so a held thumb walks no slower than clicking.
  The tank's (its aura's switch) is held like a key, and the healer streams.
- **Aura** drops as the thumb lets go: a tap at the healer's feet, a drag
  the way and as far as it went (`skill_point()`, `touch_skill_reach()`);
  the healer takes `skill_fired` as a right-click for that one frame.
- **A tap on a hotbar key uses it** (hotbar.gd, `_on_slot_touched()`: down
  and up on the key without the slide that drags it). **The Controls card**
  says what the thumbs do while the pad is on (`TOUCH_ROWS`).
- **The page** (web/shell.html): `#turn` asks for the phone sideways while
  it is upright (CSS, `(orientation: portrait) and (pointer: coarse)`), with
  "Play this way" for a tablet and, on an iPhone, Add to Home Screen;
  `#fullscreen` where the browser has a full screen to give, locking it
  sideways there; pull-to-refresh and the long-press menu kept off the game.
  `html/experimental_virtual_keyboard=true`: the phone's keyboard comes up
  for the login and the chat.
- `_test_a_touch_screen_plays_the_game()`, and the hotbar's and the
  healer's sections. Tried in Chromium as a phone (844x390 at 3x, touch)
  against a real export: login typed on the phone's keyboard, the stick,
  Run, Attack held, a finger on the world, Aura, the Controls card.

### The pad in the game's own art; a phone's battery (0.54.0, 0.54.1)

The owner, of the first pad: "i do not like the circles how can we elavte
those controls to be visually appealing", and "i also need to add a
brightness setting in options to reduce charge on battery also need to make
sure the game runs smooth on any phone".

- **The pad is the game's own art and the Clockwork pack's, nothing drawn in
  code** (touchpad.gd, 0.54.1). 0.54.0 shipped pixel icons and a stick ring
  drawn in code here; the owner: "i would prefer we do not use your art
  specifically we need to use my art only there is no shortcuts we can look
  at potential stuff from clockwork". So: each button is the hotbar's socket
  - art/images/hotbarslot.png nine-sliced at 7, as rpg_ui_theme.tres slices
  it, drawn 4 past the box for its clear rim - tinted with the theme's own
  ButtonSocket pressed and hover colours; the icons are the pack's stat icons
  (`ICON_PATHS`: attackiconcharacterstats, agility for Run, hp for Aura,
  inventorygold for Use); the stick is the same socket, as big as the stick,
  with the pack's gold coin for the knob (`KNOB_PATH`). **No art is made in
  this file** - the suite looks for Image.create, set_pixel and the draw_*
  shapes in it. **The pack is loaded, never preloaded** (`Art.picture()`): a
  clone has none, and a button there says its word in its socket. Squares in
  a block: Attack over the hotbar, Use to its left, Run over Use, the skill
  over Attack (`layout()`). **Whole screen pixels**: a socket's pixel
  (`art_pixel()`) and an icon's (`Art.texel_size()`) are each a whole number
  of screen pixels, so the edges stay as crisp as the hotbar's.
- **Brightness** (Options, `brightness`, 40-100%): a web page cannot turn a
  phone's backlight down, so Settings lays a black veil over everything
  (`_apply_brightness()`, layer 120: over the scene fades, under the owner's
  performance readout; it never takes a touch). On an OLED screen darker
  pixels draw less power. Gone at 100%.
- **Battery saver** (`battery_saver`): at most `SAVER_FPS` (30) a second -
  half the work. And **on a phone, no cap is `PHONE_FPS` (60)** - a 90 or
  120 Hz phone does not draw every frame twice. Both are `fps_cap_for()`'s
  (`saver`, `phone`). `Engine.max_fps` was measured working in a web build:
  60 holds 59.7-59.9 on a 60 Hz browser, 30 and 20 hold.
- **A phone's own defaults, once** (`PHONE_DEFAULTS`, `phone_changes()`): the
  first launch of this build on a phone sets Render resolution to 1280x720
  and Lighting to Simple - the two the PERFORMANCE section measured - and
  writes `[device] phone_tuned` beside the settings so it never does again;
  a player who sets either back keeps it. A phone is Godot's `web_android`
  or `web_ios` (`on_phone()`).
- **web/shell.html draws a phone at most two pixels to a CSS pixel**: before
  the engine loads, on a touch-first device, `devicePixelRatio` reads at most
  2 (`window.elusionPixels` says both). A phone's is 3 or more. Measured in
  Chromium as a phone (844x390 at 3x), in town, on software graphics: 3.1
  frames a second drawn as a laptop draws it, 6.6 at 1280x720 with the cap.
  Software graphics are far slower than a phone's; the ratio is the point.
- **Options grew to 681 tall**: Brightness and the Battery saver sit in the
  right column, which is the taller one on a computer.
- `_test_a_phone_saves_its_battery()`, the pad's own-art checks in
  `_test_a_touch_screen_plays_the_game()`.

### A finger held is the right-click; a phone kept cool (0.55.0)

The owner, on a phone: "looted a mage pet but is not deploying", "hotbar
icons are a bit small", and "major things i want to avoid phone over heating
and a image burned on the screen we need a slider for bullet projectile
brightness and make the game super user friendly on the tutorial screen i
think we should mention to players it would be a good idea to adjust
options".

- **Everything in a bag was used by a right-click, which a phone cannot
  make.** A pet, a potion, a sword, a piece taken off the doll - none of it
  worked on a touch screen. Now **a finger held still on a cell for
  `HOLD_SEC` (0.45) is that click** (inventoryslot.gd `_watch_hold()`): a
  tap is still the tooltip, a finger that slides past `HOLD_SLIDE` is still
  the drag, and a drag that began anyway (`gui_is_dragging()`) wins. In a
  loot bag or the bank, where the mouse takes an item with a double-click,
  the hold is the double-click. **Not on a hotbar key** - a tap uses one
  already (`holds_to_use = false` in hotbarslot.gd), and held it would be
  used twice. The pet's tooltip says "Hold it in your bag" on a touch screen
  (`ItemTooltip.use_line(data, touch)`), and the Controls card's touch rows
  say hold for the bag, Gear and a loot bag.
- **The hotbar is drawn at the pad's scale while the touch screen is in
  use** (hotbar.gd `fit_to_thumbs()`, `touch_scale()`): a key is the size it
  is on a laptop, grown up and left from its pinned bottom-right corner,
  never past `TOUCH_MOST_SCALE` (1.85 - its left end then still clears the
  stick's 42% of the screen). The pad lays out against the grown top the
  frame it appears (touchpad.gd `_process()`).
- **Projectile brightness** (Options, `projectile_brightness`, 30-100%).
  Every projectile is drawn unshaded, so in the dark they are the brightest
  things on the screen. A projectile is anything a script in
  `res://src/projectiles/` drives, and the large slime's lob
  (`Settings.is_projectile()`). Settings dims one **after its `_ready()`**
  (`_dim_projectile()`, deferred from `_on_node_added()` by the shot's id,
  so a remote player's orb is tinted first): its own modulate, which plain
  sprites under it take. **element_recolour and hearth_warm write COLOR
  without the modulate** - measured, a 0.3 modulate drew them at full - so
  each has a `brightness` uniform, set on the materials under a projectile
  and 1.0 for everything else drawn with them. The bullet field sets its own
  (bulletfield.gd `_shading`). Moving the slider redraws everything in the
  air (`_apply_projectile_brightness()`). At 100% and never moved, nothing is
  touched at all.
- **Screen rest** (`screen_rest`, on by default): after `REST_AFTER` (120 s)
  with no key, click, touch, mouse movement or stick, the veil drops to
  `REST_DIM` (0.82) and the game draws `BACKGROUND_FPS`; the next input wakes
  it at once (`Settings._on_window_input()` -> `note_input()`). **Heard on the
  root window's `window_input`, not in `_input` (0.176.6)** - the owner,
  playing pinball on the keys: "the game went into sleep mode while playing".
  A minigame screen takes its keys in `_input` and marks them handled
  (pinball, crownfall, cloth, the Mage's Stand, the Healer's Run), and an
  autoload gets `_input` last, so Settings heard none and two minutes of
  flippers rested the screen. `window_input` is emitted before any node sees
  the event (measured on 4.7.2: 6 of 6, against 0 of 6 for an `_input` after a
  node that swallowed them). `_test_a_swallowed_key_still_counts()`
  (testrunner_14). The game goes on
  underneath - it dims, never pauses. The words on it move every
  `REST_WORDS_MOVE` seconds so they cannot burn in. A gap of more than 5 s
  between two of the one-second checks is the browser stopping the game, not
  a person idle. **The suite stops the rest watch** in its `_ready()`.
  Measured on the phone build: the water read 72 awake and 13 resting.
- **A phone's defaults come in steps** (`PHONE_STEPS`): 0.54.0's drawing,
  then 0.55.0's **Battery saver on**. `[device] phone_tuned` counts the steps
  taken (0.54.0's `true` is one), so a phone from 0.54 gets only the saver.
- **The welcome says to visit Options first**, with an **Open Options**
  button beside Got it (controlspanel.gd `options_requested`, the HUD's
  `open_options()`). Its lines are broken by hand like the directions: the
  card is as wide as its longest line.
- **Options is 713 tall**: Rest the screen in the right column, Projectile
  brightness in the left. With the password form open the left column is 614
  of the 616 a 720-high window leaves it - there is no room left in either
  column at this width. (Measured without Windows' Graphics API row: 702
  since 0.56.1, below.)
- **The page's Full screen button is a square** (web/shell.html): with its
  words it reached over the Bag's close button.
- `_test_a_finger_held_uses_an_item()`, `_test_the_hotbar_grows_for_thumbs()`,
  `_test_a_phone_stays_cool_and_unburnt()`.

### What you did is saved, a phone can do what a mouse can (0.56.0)

A bug hunt through saves, the touch screen, items and fights. The owner's
"looted a mage pet but is not deploying" was the start of it: 0.55.0 let a
finger summon the pet, and the summon was never saved.

- **A summon or a dismiss saves at once** (player.gd `summon_pet()` and
  `dismiss_pet()`). Before this, the pet was only saved along with the next XP
  gain, hit or step, so a pet summoned and then a door, or a closed tab, came
  back without it.
- **Every door saves the player as they stand** (scenetransition.gd
  `_capture_player()`, before the fade). The next area loads its player from
  the save slot, so HP regenerated, fog walked or a pet summoned since the
  last save was undone on the far side. **A closed tab does the same**
  (characterdata.gd `_on_page_leaving()` captures the live player first, as
  the desktop's close already did).
- **A pet the server refuses is put away** (serverstorage.gd `heard_save()`,
  `pet_refused()`, then `CharacterData.pet_not_held()`). The server clears a
  pet whose item is gone (sold, binned, traded, or lost with the bag) and
  names it in `ignored`. That answer used to be thrown away, so the pet stayed
  out until the next login. **A true death takes the pet with the bag** unless
  the bank holds its item (gameover.gd, `CharacterData.bank_holds()`).
- **A save belongs to the account that made it** (serverstorage.gd
  `_push_token`, `session_moved()`). A slow push still going when the next
  account signed in wrote the old character into the new account's slot.
- **Skill XP goes to the slot it was earned on** (skilltrainer.gd
  `_pending_user`, `_pending_slot`, `_set_aside`, `_claim()`). It was sent
  with whichever slot was playing at flush time, so the last twenty seconds of
  a warrior's defense went to the mage picked after Switch character. A batch
  that failed before a logout was sent by whoever signed in next; now another
  account's XP is forgotten.
- **No answer is not a refusal** (`CharacterData.got_no_answer()`,
  `resync_carry()`). A request that timed out may have gone through all the
  same: a purchase charged, gold banked, an item moved. The client showed the
  state from before it, so the player pressed again and bought twice. The bag,
  the shop, the bank and the bank's gold now ask the server again when a
  request gets no answer.
- **Items:**
  - Gear goes on from the bag only (equipmentslot.gd `is_carried()`). A sword
    dragged straight from the bank sent the bank's cell number.
  - The trash asks again when a stack grew while its dialog was up
    (trashslot.gd `changed_since_asked()`). A catch landing on the stack
    turned "Destroy x3" into four binned.
  - A trade box edited while a poll was out is sent when the window is free
    (tradepanel.gd `_offer_dirty`). Before, the box said 1, the server had 9,
    and Accept traded 9.
  - Cooking at a firepit you walked away from still updates the bag and the
    skill.
  - A potion dragged off its key while it was being drunk still heals.
- **A phone:**
  - **A thumb on the game gives the keyboard back** (touchcontrols.gd `played`
    and `played_now()`). The pad, the stick and a tap on the world end typing,
    so the phone's keyboard goes away.
  - **A quick tap on a player's name opens their menu** (`tap_name_at()`, from
    the stick's touchpad.gd as well). The Players list opens a row's menu with
    a tap on a touch screen.
  - **A finger held still and lifted shows the tooltip** of what is under it
    (`show_tip_at()`) in a box of its own, until the next touch or
    `TIP_SECONDS`. Godot's tooltips need a mouse resting on a control. A mouse
    move made in code is not enough: measured in the web build, the tooltip
    never came.
  - **Chat on a phone opens without the keyboard.** It stays awake until a
    thumb goes back to the game, then goes quiet. **Quiet, it passes touches
    through** (chatpanel.gd `_pass_touches()`), so the stick under it works.
    Chat on the bar wakes a quiet window, and a swipe scrolls the log (lines
    are PASS with selection off, `_suit_touch()`). The Friends and Players
    rows are PASS too, so a swipe scrolls those lists.
  - **Push to talk needs a key**, so a touch screen uses open mic
    (partypanel.gd `PUSH_ON_TOUCH`).
  - The Controls card's touch rows gained "See what something is: Hold it,
    then let go".
- **Fights:**
  - **A click down and up inside one frame is still a click** (player.gd
    `_left_click_came`). Every tap of a trackpad was missed, and so was any
    quick click at the battery saver's 30 frames a second.
  - **Pets and the healer's orbs skip what cannot be hit** (pet.gd
    `can_shoot_at()`, turretprojectile.gd `_enemy_in_reach()`): a boss still
    behind its gate, a slime splitting or dying (poisonslime.gd
    `can_be_aimed_at()`). A pet shot a caged boss for the whole fight.
  - **The healer's orb looks for its target on its first frame**
    (turretprojectile.gd `_seek_pending`). `_ready()` runs before the spawner
    sets the position, so the search started from the world's origin.
  - **The tank's aura charges a tick's mana when it goes on** (tank.gd
    `_activate_aura()`) and refuses with less. Toggling it every 0.45 s burned
    enemies for nothing.
  - **Pet orbs hit what they are already touching** when they start hitting
    (petelectricprojectile.gd, petfireprojectile.gd
    `_enable_hitting_after()`).
  - **The mage's shot has a lifetime** (magicprojectile.gd `lifetime`, 10 s).
    A shot aimed off screen flew until a wall stopped it.
  - **A loot bag from a kill answered in another area drops at your feet**
    (combat.gd `killed_in`), not at the old area's coordinates inside a wall.
  - A warrior killed mid-swing died at normal speed.
- `_test_what_you_do_is_saved_before_you_leave()`,
  `_test_a_phone_can_do_what_a_mouse_can()`,
  `_test_items_agree_with_the_server()`,
  `_test_fights_hit_what_they_aim_at()`, and the SkillTrainer and Players menu
  tests.
- **Not fixed yet:** holding a bag cell at the bank uses the item rather than
  depositing it (a drag deposits). Close buttons and window grips are small
  under a thumb. The server does not clear `active_pet_id` on a respawn (the
  client does). (All three fixed in 0.56.2, below.)

### The three left over from 0.56.0 (0.56.2)

The "not fixed yet" list above, fixed.

- **A finger held on the bag deposits while the bank is open**
  (`InventoryContainer.held_is_double_click`, set by bankinventory.gd
  `_wire_carry_container()` for exactly as long as the bank's own
  double-click is wired). A double-click there is the deposit, a phone cannot
  make one, and the hold was the right-click - the potion was drunk on its way
  into the bank. With the bank shut a hold is the right-click again.
- **A window's × and edges answer a thumb** while the touch screen is in use
  (panelwindow.gd, UNDER A THUMB). A × was 14 CSS pixels on a phone held
  sideways and a grip 3. The × answers an invisible `THUMB_CLOSE` (40) CSS
  pixel square over it (`close_pad_rect()`): never below the header, never over
  another header button, reaching above and right of the window for what it
  cannot have there. The left, right and bottom grips and the bottom corners
  reach `THUMB_GRIP` (16) CSS pixels out past the edge and no further in; the
  top keeps a mouse's, and the right edge starts below the header. A mouse's
  sizes come back at the first key or real click. The × is found by name
  (`find_close_in()`: a button in the header whose name says close), and every
  window in `WINDOW_PANELS` is checked to have one. A window whose root clips
  (the chat's) keeps only the inside half of each.
- **The server's respawn puts the pet away** unless the bank holds one
  (death/routes.py, with carry/'s `owns_item()` handed in), in the same
  transaction as the bag, and answers `pet_lost` and the `active_pet_id` left.
  gameover.gd takes that answer; a server from before says nothing, and the
  game's own rule is kept for it. Before, a game closed before its next save
  came back with the pet out and no item to put it away with.
- `_test_a_finger_held_uses_an_item()`, `_test_windows_fit_a_thumb()`,
  `_test_what_you_do_is_saved_before_you_leave()`; on the API, test_packages
  and test_economy.

## The phone's screen is the game's (0.91.0)

The owner, on a phone: "attack and stuff takes up a majority of the screen on
mobile we are going to have to figure that out". Measured at 844x390 (a phone
held sideways): the stick's resting frame, Attack, Use and Run, ten hotbar
keys at the thumbs' scale (731 of 1280 units across) and an eight-button bar
covered most of the lower half, and the welcome card was fourteen rows at
about 7 CSS pixels. Five changes, all only while `TouchControls.active` - with
a keyboard and mouse nothing moved (pictured, and every older check passes):

- **The pad a quarter smaller** (touchpad.gd): Attack 72 CSS pixels (was 92),
  Use and Run 46 (60), the stick 50 (62), the gaps with them. Still past a
  thumb's 9 mm. Under 4.5% of the screen where it was 5.8%.
- **Round sockets (0.91.1)**: the owner, "we can use the same gold ring just bend the
  shape so its round thats not ai art thats customization". The hotbar slot
  is drawn through `ROUND_SHADER` (touchpad.gd) on a `RoundSocket` behind
  each button and under the stick: each point of the circle reads one of the
  slot's own pixels (`texelFetch`), found by stretching its ray onto the
  square after the same nine-slice, so each square ring of the slot is a
  circle and the gold frame stays 3 pixels thick. `ICON_FILL` is 0.7 so a
  square icon's corners stay inside. The suite checks the shader reads only
  TEXTURE.
- **Smaller, see-through, only when touched (0.91.1)**: the owner, "we do
  not need a attack button really we could make it much smaller and only
  appear when player touches screen ... we could also make them more
  transparent". A tap or a hold on the world already attacks there, so
  Attack is a spare: 52 CSS pixels, Use and the Aura 40. They fade in at any
  touch (`_input()`) and out `SHOW_SECONDS` (3) after the last (`_fade()`),
  and answer a press while faded. Sockets at 60%, icons at 75% at rest.
- **Attack under the right thumb (0.91.2)**: "attack button only needs to
  appear when player taps screen should not be visable and anywhere on the
  middle right screen it can appear", "left side of screen is joystick".
  Attack is a floating `PadButton` (`place_floating()`): the control is the
  whole of `layout()`'s `attack_zone` - from `ATTACK_ZONE_LEFT` (half) across
  to the right edge, the stick's top down to the hotbar - and its ring is
  drawn where the thumb lands (`_land()`), only while it is down. Held, it
  attacks the nearest; dragged, it aims, as the button did. A quick tap on a
  player's name there opens their menu instead (`tap_name_at()` at the
  press). A tap on the world outside the zone still strikes where it lands.
  Not faded with Use: it is never drawn without a thumb.
- **Use always there, and Menu in from the edge (0.91.3)**: "do not make
  the use button invisable next move over the menu more it is cut off on my
  phone because of gm panel". Use is not faded (only the Aura is). The
  owner's Staff, Owner and Powers row is wider than Menu, and the folded bar
  grew both ways (the scene's `grow_horizontal` 2), so it began 18 units off
  the left of the screen. Folded, it grows right only and sits at
  `FOLDED_LEFT` (24) from the edge; the grid opens there too. Unfolded, the
  scene's 8 and both ways are put back.
- **No Run button (0.91.1)**: "if player drags the coin all the way over run
  is initiated". The stick past `TouchControls.RUN_EDGE` (0.92 of its reach)
  sprints, eased back it walks, and its ring and coin light while it runs.
  The Run button is kept, hidden and out of `layout()`, for anything still
  calling `toggle_sprint()`.
- **Use beside the health and mana (0.91.1)**: "the use button we can put
  right next to hp and mana". `layout()` takes the bars' box (`bars`) and
  stands Use just left of it, its middle on theirs.
- **The stick only under a thumb**: `Stick._draw()` returns at rest. The zone
  still takes a touch anywhere on the left; the welcome says so.
- **Five hotbar keys** (hotbar.gd, `TOUCH_KEYS`): 1 to 5 shown, the bar
  narrowed from its pinned right edge (`_show_touch_keys()`, which keeps the
  ten-key width and puts it back). 6 to 0 keep what is on them.
- **One Menu button** (src/ui/touchmenu.gd, made by the HUD as `touch_menu`):
  the bar keeps only Menu, at the pad's scale from its bottom left corner, and
  Menu opens a grid of every button the bar has - its own, Social's and
  Menu's (`ITEMS`). **Nothing is moved**: a grid button presses the bar's own
  button, so the windows, the dropdowns' wiring and the dots stay the bar's,
  and the grid copies each button's words (dot included) as it opens. Menu
  wears Chat's and Social's dot while folded (`paint_touch_menu_dot()`).
  `toggle_nav_menu("menubutton")` opens the grid while folded;
  `close_nav_menus()` and a tap outside shut it.
- **A welcome for thumbs** (controlspanel.gd): three lines of directions
  (`TOUCH_WELCOME_LINES`), the six things a thumb does
  (`TOUCH_WELCOME_ROWS`), in text `TOUCH_TEXT` (1.5) times its size
  (`fit_text_to_thumbs()`, each label's own size kept in a meta, so it never
  grows twice). **Bigger text, not a scaled card**: PanelWindow sizes and
  places every window from what it holds, and a scaled one was measured at
  its unscaled size and ran off the bottom of the screen. The card redraws
  when the thumbs or the keys take over with it open. Menu, then Controls
  still shows the whole touch list.

Two fixes found on the way, both in touchpad.gd: an icon was snapped to whole
screen pixels on a window with fewer pixels than units (20-unit steps, so it
left its frame), and `Art.texel_size()` grew a picture past its room when the
room was under a screen pixel a texel. Both now only snap where there are
more pixels than units, as `art_pixel()` already did.

`_test_the_phone_screen_is_the_games()` (testrunner_8) holds the sizes, the
stick at rest, the fold and back, the grid's buttons and dots, and the
welcome; testrunner_3's hotbar check holds the five keys. Four sabotages
caught: the stick drawn at rest, the bar not folded, ten keys, the long
welcome list.

**Speed at 1x, measured for the same request ("making it even faster")**:
with every script's physics switched off, town's tick costs the same, so at
1x the scripts are not the cost; the sandbox's software drawing cannot say
what a phone's GPU does. Two levers left, both the owner's call: physics at
60 ticks instead of 80 (a quarter of the physics work; interpolated, so it
looks the same, but every count in ticks would change in seconds - "a feel
decision", Speed on day 1), and a smaller engine for the web (index.wasm is
39.5 MB of a 58 MB first visit, about 16 MB compressed; a Godot build without
3D is a custom export template, built from source).

### A tap on the left strikes; the map pinches; Attack where the thumb is (0.145.0, 0.145.1)

The owner, on a phone: "left and right jooystick is not great for phone
because i have to tap left of character to attack and it hits joystick
instead", then "we also need zoom in and out of map with a pinch". The stick
takes every touch on the left `STICK_ZONE_WIDTH` (42%) of the screen and the
character stands in the middle, so a tap at a monster to its left landed on
the stick. He chose this over shrinking the stick to the bottom left corner.

- **A quick tap there that walked nobody strikes** (touchpad.gd
  `Stick._tapped()`, TouchControls `strike_at()`): lifted within
  `STRIKE_TAP_MSEC` (250) with the knob never past the stick's dead middle
  (`_went` under `STICK_DEAD` of its reach) - one attack aimed where it
  landed, as a tap on the world quicker than a frame (`_world_aim_ticks`). A
  name under it still opens the player's menu first (0.56.0). Held or slid,
  the stick as ever; the stick lands under the thumb, so a still tap never
  walked. The attack goes as the finger lifts - about a tenth of a second
  later than a tap on the world. Never on a minigame's mounted stick.
- **A second finger there while a thumb holds the stick is on the world**
  (`Stick.second`, TouchControls `world_down()` / `world_moved()` /
  `world_up()`, which `_unhandled_input()` now goes through too): an attack
  there, held and aimed where it slides. It was eaten. `let_go()` lets go of
  both; `_lift()` is the stick's thumb alone.
- **Two fingers on the map pinch** (mapscreen.gd `_on_touch()`,
  `pinch_by()`): zoomed about the point between them, then moved with it -
  zoom first, because at the whole area there is no room to move. One finger
  drags by its own `InputEventScreenDrag`; the first finger's copied mouse
  motion (`DEVICE_ID_EMULATION`) moves nothing now, or a drag moved it twice.
  Its copied press and release still click a pin; a pinch sets
  `_press_travel` past `CLICK_SLACK`, so it never does. `_fingers` is
  cleared on open and close. The game view's zoom stays on Options' Camera
  view: two thumbs fighting look like a pinch.

`_test_a_tap_on_the_left_strikes()`, `_test_a_pinch_zooms_the_map()`
(testrunner_11); testrunner_4's played-now check reads `world_down()` and
`strike_at()`.

**And the right side's Attack aims where the thumb is (0.145.1).** The owner,
playing 0.145.0: "now attack is not moving to right side of screen ... the
analog and attacking left works fine". The floating Attack aimed at the
nearest monster or the facing - after a strike to the left, the left again.
Now it says where its thumb is as it lands and slides (`PadButton.touched_at`,
floating only) and TouchControls aims there (`aim_attack_at()`,
`attack_screen`, `attack_aimed`; in `aim_for()` after the Aura's drag, before
the old drag rule); a press quicker than a frame aims there through
`_world_aim_ticks` as a world tap does. Held, it keeps attacking toward the
thumb. The auto-aim at the nearest was left for an Attack held with no point
of its own - until 0.155.1, which took it out. The Controls card: "Tap where to strike; hold to keep on".
`_test_attack_goes_where_the_thumb_is()` (testrunner_11).

### Thirty on a phone; the readout judges the cap (0.146.0)

The owner: "a 16x test on my phone puts everything in red we are optimizing
for 30fps now", then "lets fix phone because within 30 seconds my phone is
hot". The phone was capped at 30 (the battery saver, on there by default), and
the readout judged every frame against 60: a 33 ms frame is past the 25 ms
hitch, so the smoothest 30 read as every frame a hitch.

- **No cap is 30 on a phone** (settings.gd `PHONE_FPS`, was 60): with the
  saver off it drew 60 - twice the frames, twice their heat. A cap the
  player picks in Options is still theirs.
- **The readout's budget is the cap in force** (perfoverlay.gd
  `target_fps()`, `budget_ms()`, `hitch_ms()`, `HITCH_TIMES`; settings.gd
  `playing_cap()` - the cap while played, not the background or rest
  hold): under 60 it is the cap's (33.3 ms at 30, a hitch past 50), else 60
  as before. The frame and hitches rows, "on time", the scripts verdict and
  the panel's colours and lines (`panel_data()` "budget", "hitch_ms") all
  read it. The physics row keeps its own per tick.
- `_test_thirty_on_a_phone()` (testrunner_11).
- **A flaky check, noted**: `_test_the_descent()`'s "a fall off the Descent
  is an ordinary death" failed once in a whole clean-clone run and passed
  the next (and always alone); it now prints which part was wrong.
- **Next, his phone's numbers**: the readout panel at 16x on the phone - which
  of physics, scripts, drawing and the graphics card is over 33 ms.

### A phone left alone draws less; physics catches up 2 ticks (0.147.0)

His phone's readout at the 16x stress test (6,845 monsters, 211 awake): 17
fps, 55.6 ms a frame - physics 9.8 ms a tick run 3.2 times a frame (31 ms),
scripts 7.8, drawing 9.4, the graphics card 7.9. A frame that ran late owed
more ticks, the next ran later, and the phone was hot within 30 seconds. In
the sandbox at a phone's settings (zz/phonebench.gd, headless): town is about
1 ms of the game's own work a frame and 0.5 ms a physics tick, and a 1x Big
Field fight held 30 a second with 5 of 571 monsters awake - normal play asks
little of a phone's processor. He chose the two below, "lets built them",
and: "darza can manage no overheating in mobil play".

- **Light catches up 2 ticks a frame** (settings.gd `PHYSICS_CATCH_UP`, was
  4; 3.2 never reached it). At 30 a second a frame is 2 ticks, so a phone on
  time loses nothing; one behind slips the game's clock instead of spiralling.
- **A phone left alone draws 15 a second** (`IDLE_AFTER` 8 s, `idle_due()`,
  `_idle`, `pretend_idle_phone` for the suite): no touch and no finger down
  (`fingers_down()` - a thumb held on the stick or Attack makes no events,
  and is playing) holds it at `BACKGROUND_FPS`, no veil, no words; the next
  touch (`note_input()`) brings it back. `held_reason()` "idle", and the
  readout says "held at 15 - the phone is left alone". Not while the readout
  is up. **A held finger now counts as a person for the screen rest too**:
  `check_rest()` restarts the idle clock while one is down (holding Attack
  for two minutes no longer rests the screen mid-fight).
- `_test_a_phone_left_alone()` (testrunner_11); testrunner_10's 0.134.6
  checks read 2. Whole suite on a clean clone: 6,755 passed, 0 failed.
- **Why a browser runs hotter than Darza** (native): WebGL through the
  browser, WebAssembly, one thread ([threading] is off). A native Android
  export would be the big step, if he wants it.

### No auto-aim on a touch screen (0.155.1)

The owner, of the aim ring's ball following the crowd: "get rid of that
feature for mobile we fixed with new analog setup". With no thumb aiming,
`TouchControls.aim_for()` aimed at the nearest monster within
`AUTO_AIM_RANGE` (260); now it returns null and the attack goes the way the
character faces, as a keyboard's does. A finger on the world, the Attack
button dragged (its analog) or where an Attack thumb lands still aim.
`aim_target()`, `nearest_monster()` and `target_point()` went with it, and
testrunner_7's wall check on them. testrunner_3's
`_test_a_touch_screen_plays_the_game()` holds it: a monster close by is not
aimed at.

### Lighter on a phone: the crowd's steps, the readout as a picture (0.155.1)

The owner's phone, 1,000 horde slimes round him in the Testing Ground: 30
fps, busy 31.2 ms of each 33.3 (physics 6.6 ms a tick at 40, scripts and
drawing 22.4), the crowd 7.1 ms of a frame, 284 draw calls. "lets
improve", then of the plan: "sounds good".

- **A phone's crowd steps 10 times a second** (swarm.gd
  `PHONE_STEPS_PER_SECOND`, `step_seconds`, set by endlessrun.gd's
  `_ready()` when `on_phone()`; a computer keeps 20). Every per-step number
  is scaled by `step_seconds`, and the turn (`STEER`) is kept a second
  (`_st_steer` = 1 - (1 - STEER) ^ (step_seconds / STEP)); the walk between
  steps is still drawn every frame (`blend`). A computer's arithmetic is
  unchanged to the bit. Measured (zz/hordebench.gd, headless, 1,000): the
  crowd 3.3 -> 2.0 ms a frame at 30 fps.
- **The readout and the Testing Ground's panel are pictures**
  (hudpicture.gd `picture_parts()`, which `attach()` now calls for the
  HUD's bar too): the readout's panel was about 210 draw calls every frame
  (text, boxes and the graph in turn) though it changes five times a
  second - most of the phone's 284. Measured (xvfb + opengl3, 1,000
  slimes): 267 draw calls with the readout up -> 27, the panel's 29 -> 1.
  **Reach the readout's panel by `PerfOverlay._panel`**: it sits in the
  picture's layer ("readoutpanel") now, not at "panel".
- **Not a layer's own custom_viewport.** Setting `custom_viewport` on a
  CanvasLayer already in the tree makes Godot print "Attempt to disconnect
  a nonexistent connection ... child_order_changed" when it leaves (it
  joins its parent's signal to the viewport it entered with and leaves it
  from the one it draws in) - why the parts move into a new layer given
  its viewport before it enters.
- **The swarm's stand-ins are not monsters** (perfoverlay.gd `STAND_IN`,
  set in swarmproxy.gd `_init()`): the Endless keeps 256, always in
  "enemies", and the readout counted them - "monsters 277 here" with 21
  out. Measure's label (placemeasure.gd) already left them out.

`_test_lighter_on_a_phone()` (testrunner_11), and a check in
`_test_the_testing_ground()`.

