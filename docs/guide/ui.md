# Guide: ui

Covers windows, HUD, options, text, keys, sound.
Search this file for a heading; do not read it whole.

<!-- The sections below are moved word for word from CLAUDE.md (0.194.5). -->

### A Label that shares a row gives way

A guild called "the first" was drawn as **"the"** in its own panel. The name
and a status line ("[THE FIRST] · Just you, so far. · founded …") shared one
`HBoxContainer`; the name could be trimmed and the status could not, so the
name was the thing cut to make room for a sentence about it. Nothing errors —
it just looks like the guild has a different name.

Two rules came out of it, both checked in `_test_the_guild_panel_reads_well()`
by measuring the text against the width it was given rather than by reading
the scene:

- **The thing a panel is about gets a row of its own.** The guild's name is on
  one line and everything said about it is on the line below.
- **A Label that clips or trims asks for almost no width.** Measured on 4.6:
  a twenty-character name wants 161px plain and **1px** with `clip_text` or an
  ellipsis overrun. That is how the name lost: it could trim, so its claim on
  the row was one pixel. Beside an expanding spacer such a Label is given
  nothing and vanishes. Clip or trim only a Label that is itself set to expand
  and has the row to itself.

### A colour that cannot change is a state that cannot be told apart

`%errorlabel` on the login screen carries everything this game says about an
account — progress, validation, a wrong password, a ban — and its colour was a
`theme_override` in `loginmenu.tscn`. One red, for all of it. So
`"Connecting..."` and `"Loading characters..."`, the two messages that mean it is
**working**, arrived in the same red as `"Incorrect password"`.

The tell that this was an oversight rather than a decision: the recovery form,
the email prompt and the connection banner **on the same screen** each already
take a colour per state — `_recover_say()`, `_email_say()`, `_set_status()`, all
three the same `(message, color)` shape. The main line was the only one that
could not change, because it was the only one whose colour lived in the scene
file instead of at the call site.

`_say(message, color)` is the fourth of those now, and there are four colours
because the server gives four kinds of answer, not because four is tidy.
Measured against `app.py`: `/login` answers 200/400/401/403/429 and `/register`
answers 201/400/403/409/429.

| colour | means | reached by |
|---|---|---|
| grey | a request is in flight | "Connecting…" |
| green | you are in | 200 login, 201 register → "Welcome, *name*" |
| red | what you typed is wrong | 401, 400, client-side validation, status 0 |
| amber | the door is shut anyway | 403 ban or blocked connection, 429, 503 |

**The last two are the split that earns its keep.** "What you typed is wrong"
asks the player to try again; a ban does not, and a ban in the typo colour asks
somebody to retype a password that was never the problem. `Api.signout_notice`
— the line a kicked or banned player reads on their way back to this screen —
was rendering in the typo red to exactly the one person who must not misread it.

**Status 0 is red, not amber, on purpose.** That is `api.gd`'s "no answer at
all", and the connection banner is already amber and already saying the server is
unreachable. Two amber lines saying the same thing is one of them repeating
itself.

**The 409 is the part most likely to be "fixed" by mistake.** A 409 means
"username already taken" everywhere else, and this screen must never say that.
`register()` is only ever called one line after a 401, so a 409 cannot mean a
free name was refused — it can only mean the account exists and the password was
wrong. Printing the server's own 409 message would send a player off to invent a
second username for an account that is already theirs. `_test_login_states_are_distinct()`
pins that reading, because it looks like a bug to anyone handling the status code
rather than the flow.

Worth knowing about the server side of it: `/login` is careful never to say
whether a username exists — one message for both failures and the same scrypt
cost on both paths — and `/register` answers that same question outright, because
a signup form has to say when a name is taken. `REGISTER_MAX_CONFLICTS` is what
stops the 409/201 split being an unlimited oracle. The client reconstructing
"wrong password" from 401-then-409 is not a leak; it is reading something the
server already publishes on purpose.

**The distinctness half of the check is not a text check.**
`get_script_constant_map()` hands back the real `Color` values, so "four
different colours" is measured. Two names pointing at one colour is this exact
bug wearing a new hat, and four different *spellings* would not catch it.

**And one of these checks caught its own explanation first.** A whole-file
search for `"already taken"` went red on the comment three lines above the
branch explaining why the phrase must not be used. What is forbidden is *saying*
it, so the check now reads only lines containing `_say(`. Same family as the
five entries under "Before you trust a check" — the measurement was right and
the frame around it was wrong.

### Events scroll away, states must not

The HUD had one surface for everything the world said, and it treated the two
kinds identically — four *"Tunacan has gone hostile"* lines sitting in the corner
for ever with no timestamps. `app.py` makes the same distinction about deaths and
gets it right: *"A death is a TRANSITION, NOT A STATE, and counting it as a state
is the bug worth not writing."*

- **The message box holds events.** They happened, they are history, chat keeps
  them. A hostile announcement, a level-up, loot.
- **The status strip holds states.** True right now, must not scroll away, and
  must vanish the moment they stop being true. Connection lost, server closing,
  PvP on.

Mixing them is not a tidiness problem: a connection warning arriving beside four
old announcements looks exactly like more old news.

**The one that mattered was already answered and thrown away.**
`heartbeat_verdict()` has returned three values all along — `ok`, `revoked`,
`offline` — and the broadcast poll ended with a bare `if verdict != "ok": return`.
So a client that could not reach the server went on playing with **nothing on
screen to say so**, and everything since the last successful save was lost
without a word. The fourth time that exact shape has turned up here: an answer
that existed and nothing acting on it.

Three numbers, each with a reason rather than a guess:

- `OFFLINE_GRACE_SECONDS` **25** — the broadcast poll is every 10s and the
  heartbeat every 15s, so one missed request is ordinary and announcing it would
  make the strip flicker. Two missed polls is not ordinary.
- `OFFLINE_SIGNOUT_SECONDS` **90** — a lid, a lift, a router reboot all fit
  inside it, and the countdown is visible for the last 65 so nobody is surprised.
  Past it the client stops pretending and sends the player back with the reason,
  because playing on into a dead session loses everything after the last save.
- Priority **connection > maintenance > pvp** — if the server cannot be reached,
  nothing else on the strip can be trusted to still be true.

**Recovery is as automatic as the warning.** `_note_server_contact()` runs on
every `ok` from *both* polls and clears the alarm; a strip that keeps its last
message is a strip that lies.

**The ban countdown deliberately does not tick.** A ticking clock earns its keep
at 90 seconds, where every one counts. A ban is measured in days, nobody watches
it, and redrawing the login screen each second would be work spent on a number
that changes meaningfully once an hour. `describe_ban_remaining()` is static and
pure, so the suite asks it directly: 0 and negatives say nothing (a ban the next
login will simply ignore), "1 day" is not "1 days", and forty seconds left never
reads as "0 minutes".

### Fewer clicks (0.93.3)

The owner: "making the UI more easy to navigate (less clicks to get done what
the user wants to get done)". Measured before changing anything; the rule
the bag already kept - with a window open beside it, a double-click in the
bag sends the item there (the bank deposits, a trade offers; a right-click
uses, on the doll takes off) - is now kept by every window it fits.

- **The shop buys by a double-click in the bag** (`shopinventory.gd`,
  `_wire_bag()` / `sell_from_bag()`): it was the Sell tab, the item's row,
  Sell. One from a stack at a time, so a double-click never sells a stack
  of potions (the list's Sell all still does); a legendary, mythic or
  Perfect piece asks twice ("Double-click it again..."). Wired only while
  the shop is on screen - unwired by `close_shop()` and by
  `_notification()` on any hide - and never over the bank's or a trade's
  hold on the bag. A finger held is the double-click there, so on a phone
  a hold in the bag with the shop open sells rather than uses. The sale is
  said on the panel too.
- **Interact again takes all** (`lootbag.gd` `_take_all_open()`, after the
  nearest-bag gate; `lootbaginventory.gd` `showing()`): the second press on
  an open loot bag is Take all, the same walk with the same skips and
  stops. Its tooltip names the key.
- **Deposit with nothing typed banks it all** (`bankinventory.gd`
  `_label_deposit()`): the button reads "Deposit all" with the box empty.
  Not Withdraw - a stray press would put the whole bank in the pocket a
  full death empties.
- **Every item with a use says how** (`ItemTooltip.use_line()`): gear "put
  it on", on the doll "take it off" (the tooltip knows its slot,
  `_shown_for`), consumables "use it, or drag it to a hotbar key",
  currency "cash it in", pets as before; "Hold" on a touch screen. Only a
  pet's said anything before.

`_test_fewer_clicks()`. Next, the owner's own UI animation scripts, for
feedback on these actions (equipping is silent and nothing moves).

### The HUD bar: its keys, what is open, the shop, a run ready (0.113.0)

The owner: "can you update my hudscreen buttons also" - step 4 of the commit
folder's GM_AND_HUD_PLAN.txt. Game only. Pictured before and after
(hudbar_0113.png). All in characterhud.gd unless named.

- **A key in the corner.** Every button with a key wears it, small and dim
  (`_paint_key_letter()`, a "keyletter" Label, `KEY_LETTER_SIZE` 10,
  `MOUSE_FILTER_IGNORE`): Inventory, Gear, Map and the bar's Stats; Stats,
  Kills and Controls in their dropdowns. `NAV_KEY_HINTS` gives the tooltip
  "(I)" and the letter; `NAV_KEY_LETTER_ONLY` the letter alone - the bar's
  Stats opens its dropdown, so its tooltip promises nothing C does not do.
  Read from the input map with the hints, so a rebound key shows; a name over
  `KEY_LETTER_MOST` (3) letters ("Space") is left to the tooltip
  (`key_letter_for()`). Folded on a touch screen the bar's buttons are hidden,
  letters with them.
- **Lit while open.** `NAV_LIT_BY`: a button -> the HUD variable holding the
  window it opens. `paint_lit_buttons()`, every frame from `_process()` (before
  the character guard), lights a button - the theme's pressed stylebox held as
  its normal and hover - and puts back only what changed. A dropdown's button
  is lit while the dropdown or anything in it is open; Menu while the touch
  grid is. A new window on the bar goes in `NAV_LIT_BY`; the test checks every
  entry names a real button and a HUD variable.
- **Shop grey away from a counter.** `paint_shop_button()`, every
  `SHOP_LOOK_SECONDS` (0.2): pressable when a vendor says
  `player_at_counter()` (vendor.gd, new; `can_open_for_player()` is it and not
  open) or the shop is open, with a tooltip saying which. Pressed with the shop
  open it shuts it. The touch grid copies `disabled` when it opens.
- **Stats is a dropdown** (`statsmenu`/`statsitems` in characterhud.tscn, in
  `NAV_GROUPS` first): Stats (`characterbutton`, the stats window), Kills,
  Kingdom - moved out of Social, which is now your people (Friends, Players,
  Guild, Party, Trade). C still opens the stats window at once. The touch
  grid's ITEMS has `characterbutton` where `statsbutton` was.
- **Minigames is green with a dot while you have a run to play**
  (minigamescard.gd, A RUN TO PLAY). Statics, per login like the chat dot:
  `_ready_at` (game -> the unix second it is ready). `note_wait()` from every
  answer the card reads (the listing, a 409; the Healer's Run counts as ready
  while it has runs left); `has_a_run()` is any game ready; going in -
  after the server says yes - `forget_wait()`s it, so the button goes out at
  once and the next area's card asks again. The card asks GET /api/minigames
  once a login when signed in (`_ask_for_news()`, never inside the Endless)
  and looks at the clock every `NEWS_SECONDS` (5); the HUD's
  `mark_minigames_button()` paints it, green, and folded Menu wears it.
  `forget_news()` is the suite's fresh login. **Opening the card does not put
  it out (0.113.1)** - the owner: "green vanished after i clicked on". In
  0.113.0 it meant "not looked at yet"; it means "yours to play" now. The
  server counts every entry per account; the owner skips every wait there,
  so his is lit whenever he is out of a run.
- **Stats stays C, not S** (the owner asked for S, like I, G and M): S walks
  down. The letter is whatever the key is, so a key changed in Controls
  shows.
- **Chat's dot was already there** (whisper, guild, friends, party since the
  chat news), and is unchanged.

`_test_the_hud_bar_says_keys_and_what_is_open()` (testrunner_9).

### Sharp pixels: every art pixel the same size (0.114.0)

The owner: "is there a way we can increase sharpness for a better picture?",
then, shown the pictures, "lets try it out i will let you know". The world is
pixel art drawn with no smoothing (default_texture_filter 0), so it is never
blurred - but an art pixel is (camera zoom) x (how big the 1280 x 720 canvas is
drawn) screen pixels. At 1080p the canvas is drawn 1.5x, so zoom 3 made it
4.5: the art's pixels came out 4 and 5 wide by turns (measured on the town:
every colour edge on one of two places in each 9 screen pixels), rough
outlines and seams that shimmer as you walk. Pictures: the commit folder's
sharp_closeup.png and sharp_views.png.

- **The setting** `sharp_pixels` (settings.gd, on by default; Options > Sharp
  pixels, under Camera view). On, `_apply_camera_zoom_to()` gives each camera
  `sharp_zoom(zoom, canvas_scale())`: the nearest zoom at which an art pixel
  is a whole number of screen pixels, a tie closer (1080p zoom 3 -> 5 pixels,
  zoom 3.333). Never further out than `CAMERA_ZOOM_MIN` (past 1x the
  sleeper's hidden monsters show), so there the next whole number in. The
  setting keeps the number asked for; only the cameras move.
- **`canvas_scale()`** is the root window's final transform; 1 with Low
  render resolution (the world is drawn at 1280 x 720 and the frame scaled),
  and 1 in a headless run (its token window would put every camera at 20x).
  `canvas_scale_for_test` is the suite's stand-in.
- **It follows the window**: `root.size_changed` -> `_on_root_resized()` ->
  `reapply_camera_zoom()` (deferred), which also emits `changed` for
  "camera_zoom" so the player's name plate is placed again; so do switching
  Sharp pixels and the render resolution. Measured in a real window: 1080p
  zoom 3 -> 5 pixels, 1600x900 -> 4, 720p -> 3, 1440p -> 6.
- **The wheel and the zoom keys** (`step_camera_zoom()`): with it on, a notch
  that would draw the same picture takes the next one too, so at 1080p from
  zoom 3 the notches go 5, 4, 3, 2 pixels.
- The two older zoom tests (testrunner_5's camera setting,
  `_test_the_camera_zooms_out()`) switch it off while they test quarter steps.

`_test_sharp_pixels()` (testrunner_9).

### No right-click menu on a text box (0.119.1)

The owner, of the login screen's right-click menu (Godot's own: Cut, Copy,
Paste, Undo, Text Writing Direction, Insert Control Character...): "this
douse nothing". In a browser its Paste cannot reach the computer's
clipboard, and the rest means nothing to a player. `Settings._on_node_added()`
now turns `context_menu_enabled` off on every LineEdit and TextEdit as it
enters the tree (`_no_text_menu()`) - one place, every box, the login
screen's eight and chat's and the panels'. Ctrl+C, Ctrl+V, Ctrl+A still work
(the box's shortcut keys, not its menu). A RichTextLabel's menu (Copy, on the
owner panel's results) is kept.

`_test_text_boxes_have_no_right_click_menu()` (testrunner_10). Watched fail
with the hook off.

### The login screen and the Minigames card, updated (the same 0.119.1)

The owner: "need image 1 upgraded" (the Minigames card, grown to five games
and 640 px tall), "we need to update this" (the login screen, which said
"Connected to the Elusion server." above "Lost connection to the server...",
the old sign-out reason), "need image 2 to confirm signed in with google
should be green when synced red when not", and of the mock-ups "lets add
those gold rims on it", "i meant my sytle boxs from hitbar", "looks great".
Pictured (login_0119_1.png, minigames_0119_1.png).

- **The Minigames card is a tile a game** (minigamescard.gd `_tile()`): a
  portrait (`PORTRAITS` - a scene whose sprite is the picture, its first
  frame facing down cropped to the figure by `portrait_of()`, read off the
  scene's state, never instanced, cached), the name with tags (`TAG_DAILY`,
  `TAG_THREE`, `TAG_TESTING`, the class) where sentences said it, one line
  (the BLURBs, shortened), the status and Go. 386 px tall. Every member the
  card paints (`healer_box`, `forge_go` ...) is the same node inside its tile;
  the boxes are PanelContainers now, and `endless_box` is new.
- **The login screen's boxes and solid buttons wear the hotbar's key frame**
  (`socket()`, art/images/hotbarslot.png as hotbar.tscn's
  StyleBoxTexture_socket; `_dress_in_sockets()`), not the tick box and not
  the flat links; Enter Elusion's tinted green (`ENTER_TINT` - "lets make
  enter elusion a green bar also"). The panel is centred on the whole height now, the gaps
  tighter (`COLUMN_GAP`, `FORM_GAP`), and an empty error line takes no room.
- **The server's status is a pill** in its colour (`_set_status()` /
  `_pill()`); one longer than `PILL_MOST` wraps across the panel.
- **A sign-out notice has its own amber box** under it (`_build_notice()`,
  `_show_notice()` - still SAY_BLOCKED), and the HUD's lost-connection
  reason is in the past: "You were signed out - the connection to the server
  was lost. Anything after your last save wasn't kept."
- **"or" between the two ways in** (`ordivider`), and "Forgot password?"
  and "Create an account" side by side (`linksrow`; the link's owner let go
  while it moves, so %recoverlinkbutton still finds it).
- **Google green or red** (`_paint_google_link()`, on every change of the
  name): green, and "Tunacan is linked to Google", when this computer heard
  the name is linked; red, and "... isn't linked to Google - link it in
  Options", when it heard it is not; plain when it never heard. The screen
  cannot ask the server about a name before sign-in - nobody may learn
  another's account from it - so googlesignin.gd remembers
  (`remember_link()`, `remembered_link()`, `links_path`
  user://google_links.cfg; the suite's own file in the run): a Google
  sign-in (linked), every sign-in's ask of GET /api/account/google
  (`learn_link()`, a static coroutine nobody awaits, from `_complete_login()`
  when the screen talks to a server), and Options' Google row.

`_test_the_login_and_minigames_look()` (testrunner_10). Watched fail with
Google never turning green. Two old checks moved with it: the Google button
is two under Enter Elusion ("or" between), and the sign-out reason's colour
is read in `_show_notice()`.

### One look for the whole game: the hotbar's frames (the same 0.120.0)

The owner, of the hero screen: "we need to clean this up add the styles and
maybe a picture of the characters on the top left of the boxs we are going to
update everything in the game to get these styles all the buttons everything
in them need to get rid of the dull brown and just make everything look pretty
and well conformed", then "keep going gotta update everything". "The styles"
are the hotbar's key frames (art/images/hotbarslot.png, his art), which the
login screen took in 0.119.1.

- **The game's theme** (assets/themes/rpg_ui_theme.tres, 32 windows): every
  Button, OptionButton, LineEdit and tab is the hotbar's frame
  (`StyleBoxTexture_button*`, `_socket_field*`, `_socket_tab_*`); headers
  (PanelHeader) and cards (PanelSlot) too; windows are near-black with a
  bright gold edge (`StyleBoxFlat_window`), inner boxes (PanelSub, the tab
  page) a flat dark box with a thin gold line (`StyleBoxFlat_box` - the
  frame's two-tone fill stretched over a big box showed as a line across its
  middle), sliders a gold fill on a dark track. The old brown flats are gone
  from the file. ButtonSocket and PanelSocket (bag cells, the bank's buttons)
  are as they were.
- **The frame without its empty edge.** hotbarslot.png has 4 transparent
  pixels round the rim - right between hotbar keys, wrong on a button, where
  the rim sat 4 px inside its box and text ran into it. The button, field,
  tab, header and card frames take `region_rect` Rect2(4, 4, 24, 24) and
  3 px texture margins, so the rim is the box's edge, as the flat border
  was; content margins 8 x 3 (buttons, fields), close to the old sizes.
- **The staff theme** (staff_ui_theme.tres - Owner, Staff, Powers and the
  owner's windows) is the same look now, not navy: the same window, box and
  menu colours, its buttons, fields, tabs and header the frame, each with
  the content margins it had (at least 8 x 3), so its dense windows keep
  their sizes. Ban, Unban and the maintenance switch keep their red and green.
- **Windows with their own boxes**: the bar at the bottom and its menus
  (characterhud.tscn `StyleBoxFlat_navbar`), the hotbar's frame, the touch
  pad's, the options pickers (its own small theme, now the frame), the
  owner panel's status and results boxes, the message box, the damage meter,
  the item catalogue's cells, the events tab, the story box, and the dull
  borders of the cooking well, the gear well, the chat log and the tooltip's
  line - each from brown or navy to the near-black and gold. The death screen
  had no theme at all (Godot's grey buttons) and has the game's now.
- **The hero screen** (characterselect.gd `_dress_cards()`): each class's
  picture in the top left of its card (its sprite facing down, cropped -
  minigamescard.gd `portrait_of()`) in a frame of the class's colour, its
  name and level beside it, its line under, Select green, Create gold,
  Delete red (the login screen's `_dress()`), the buttons at the card's foot,
  the window as tall as the cards. **The pictures load in the background**
  (`_ask_portrait()`, `_process()`): loading a class scene on this screen
  while the world loads ahead in a thread (begun on the login screen) stopped
  the game dead, and cost 150-240 ms a class when it did not.

- **The staff windows' words and charts** (the owner: "finish updating staff
  hud"): the cool blue-greys in every owner and staff window - the
  scripts' `PLAIN`, `DIM`, `SAY_NOTE` and `COLOUR_PLAIN`, the scenes' text,
  field and placeholder colours, the Powers window's lines
  (characterhud.gd `_powers_line` calls) - are the warm creams and greys of
  the game's text, and the staff theme gives a Label and a RichTextLabel the
  game's cream. The three charts (goldflowchart, onlinechart, hourschart)
  sit on a warm near-black with warm grid lines and hover boxes; their
  series colours (blue minted / players, orange burned / everyone) are the
  data's and stay. Colours that mean something stay too: good green, bad
  red, the staff desk's lavender notes, rarity edges, class colours.

The staff look's test (testrunner_5) checks the game's colours and the
frame instead of navy.

### A game key takes the keyboard back from a clicked menu

`project.godot` binds WASD and the arrows to `ui_left`/`ui_right`/`ui_up`/`ui_down`
as well as the `move_` actions, and Space to `ui_accept` as well as `attack`. A
click gives a Button or a slider the keyboard focus, and the GUI then read every
step as menu navigation. Measured in Options:

- After one click on Damage numbers, walking moved the focus from button to
  button, and Space swung the sword and flipped the setting too.
- After a click on the master volume, walking right turned the volume up.

`CharacterHUD._input()` runs before the GUI does. When a move key or attack is
pressed, it takes the focus off whatever has it (`release_for_world_key()`), so
the GUI never sees the key as navigation. Movement is polled, so the character
walks either way. An editable text box keeps the keyboard, since those keys are
letters in it: the same test as `player.gd`'s `_typing_in_ui()`. Enter, Tab and
E are not game keys, so a menu keeps them.

The `ui_` bindings are left as they are, so the login screen and character
select can still be walked with WASD. `_test_game_keys_are_not_menu_keys` builds
the bug first, then shows the hand-back stops it.

### Escape closes every window, from one list

The owner, 6 Oct (0.7.3): "every window needs to close with escape also".
Escape closed fourteen of the HUD's nineteen windows, from three lists kept by
hand in characterhud.gd - `hide_panel()` (close it), `is_panel_open()` (is
there anything to close) and `_any_panel_visible()` (is the screen busy, the
guard on Escape opening Options) - and they had drifted. The doll opened alone
with G, and the GM panel alone, were closed by one and not counted by the
next, so Escape did nothing; the players list was in none of them, so Escape
opened Options on top of it; the shop, the loot bag, the kingdom board and the
trade window were left out on purpose.

- **One list, `_escape_windows()`**: every window and the way its **own x**
  closes it (a method name on the window, or a HUD Callable for the bag, the
  doll and the stats). `hide_panel()` and `is_panel_open()` both read it, and
  `_any_panel_visible()` is gone: nothing open means Escape opens Options.
- **Escape does what the x does, nothing more.** That is what makes the trade
  window safe - its x has never cancelled a trade, only hidden the window, and
  the trade waits on the server. The loot bag gained a public `close_panel()`,
  like the cooking screen's, so the HUD does not call a private handler.
- **A new window goes in the list.** `_test_escape_closes_every_window()`
  opens each of the nineteen alone, presses Escape and checks it closed, and
  fails on any script under `src/ui/` built on `PanelWindow` that is not one
  of them.

Dialogs and menus inside a window (the bin's confirmation, a row's right-click
menu) are Godot's own, and close on Escape by themselves.

### A window is never made bigger than the screen

Options offered 2560x1440 and 3840x2160 whatever the monitor, and on day 1
the owner picked one on a smaller screen: the window's title bar went off the
top, Options with it, and the way back was editing `options.cfg` by hand
(`%APPDATA%\Godot\app_userdata\ElusionRPG`). Now:

- **The picker greys out a size that does not fit** and says "too big for
  this screen", asked on every open because the window may be on another
  monitor by now (`_mark_window_sizes()` in optionsscreen.gd).
- **A size that arrives anyway is brought down as it is read.**
  `Settings._normalise()` puts `window_width` / `window_height` through
  `fit_window_side()`, so a file saved too big, or saved on a bigger monitor,
  fixes itself at the next launch and the file is rewritten.
- **"Fits" is the usable screen less the window's own frame** -
  `Settings.window_room()`: the taskbar is not usable, and a title bar is not
  part of the window's size. On a 1080p screen that is about 1904x1001, so the
  biggest window is 1600x900; fullscreen is the way to fill it. Headless and
  the browser have no screen to measure, and nothing is shrunk there.

`_test_a_window_never_outgrows_the_screen()` holds it, sabotage-checked.

### Three screens at three refresh rates: window mode, monitor, Match screen

The owner, 7 Oct (0.7.6): "the game runs really rough on my screen but only
this screen not my other 2". His desk is a 180 Hz LG UltraGear (FreeSync), a
100 Hz LG UltraWide and a 59.94 Hz Samsung, and the game was rough only on the
Samsung. MONITORS AND WINDOW MODES in settings.gd is the whole story; in short:

- **A window, or borderless fullscreen, is composited**, and with screens at
  different rates V-Sync can keep time with a screen other than the one the
  window is on - 100 frames a second shown on a 59.94 Hz screen is one frame on
  some refreshes and two on others. Godot's own stutter guide recommends
  exclusive fullscreen on Windows; a Godot forum report (4.5, 144 Hz and 60 Hz)
  found borderless running at the other screen's rate.
- **Window mode** replaced the Fullscreen switch: Windowed, Borderless
  fullscreen (what the switch was) and **Exclusive fullscreen**, which takes
  that one screen over. An old `fullscreen=true` is read as borderless
  (`Settings.stored_value()`), once, and the key is gone from the file. A
  browser has one fullscreen: exclusive is greyed out there.
- **Monitor** lists every screen by size and rate - "1920 x 1080, 60 Hz",
  "(main)" on the primary - never by number, because Godot's order is not
  Windows' Display 1/2/3. Picking one moves the window (out of fullscreen to
  move, back in there; a window too big for the new screen is brought down).
  One screen, or a browser, hides the row. `screen` is -1 by default: nothing
  moves a window nobody placed.
- **Where it was is remembered.** A once-a-second window watch (a Timer on the
  Settings autoload, `_watch_window()`) records the screen and the window's
  spot on it - counted from that screen's corner, never negative, because a
  screen left of the main one has negative desktop coordinates - once the
  window has held still for a look (`note_window_place()`).
- **The next launch STARTS there instead of jumping.** The exported game writes
  `display/window/size/mode`, `initial_screen` and `initial_position_type` /
  `initial_position` into override.cfg beside the exe - the file Godot reads
  before it makes the window - through `write_display_override_to()`, which
  touches only those keys and leaves the renderer's alone. Never in the
  editor, whose override.cfg is the project's own. Checked on a virtual
  display: an override.cfg position is where the window opens, with nothing
  moving it afterwards. A screen that has gone, or a spot no screen contains,
  opens centred on the main screen (`_place_window_at_launch()`,
  `_rescue_offscreen_window()`).
- **Frame cap: Match screen** (-1, `FRAME_CAP_MATCH`, second on the list): the
  window's screen's rate, rounded - 60 on the Samsung - and it follows the
  window to another screen through the watch. Not the default: with V-Sync
  working, no cap is still right (FRAME PACING).
- **The readout says which screen is timing the game.** `timed_by_screen()`:
  V-Sync on or adaptive, clearly more frames than this screen shows, nothing
  capping below that, and within a few frames of another screen's rate. Then
  the hint names both ("This screen is 60 Hz, but the game is drawing about
  100 frames a second - the pace of your 100 Hz screen") and both cures, and
  does not blame the driver; 2400 fps is still the driver-override hint.
- **A virtual X display reports NaN for a refresh rate**, which compares false
  with everything and slips past a `> 0` test. `_known_rate()` makes it -1.

`_test_monitors_and_window_modes()` holds all of it, including a real
override.cfg written to a file of the suite's own. A headless run has no
desktop, so the parts that move windows are read rather than run; they were
run on a virtual display (modes, the remembered spot, the rescue, an
override.cfg start). Xvfb cannot make a second monitor, so moving between
screens was first seen on the owner's desk.

### Text size and the style fonts

The owner, 7 Oct (0.8.0), picking from a list of improvements: "UI and text
size and font" - and then, of the fonts: "what we need is style fonts", "we
dont need the brail etc". So typefaces that suit the game, not accessibility
faces. TEXT SIZE AND FONT in settings.gd is the whole story; in short:

- **Text size scales every font size, not the boxes.** Nearly every label in
  the game names its own size in its .tscn or script, so a theme-wide size
  would have changed nothing. `_on_node_added()` scales each text control as
  it enters the tree; the size it was authored with is kept in a meta, the
  size drawn is that times `text_factor()`, and a size a script sets later is
  caught through `theme_changed` and scaled too. Normal (100%), Large, Larger,
  Largest (150%). **At Normal in the standard font nothing is touched** - not
  one override, not one meta.
- **The world's writing keeps its size** (`is_world_text()`: a Node2D before
  any CanvasLayer): names over heads, damage numbers, an enemy's readout are
  under the camera's zoom and inside boxes sized for them. It takes the
  font's own scale, so it looks the same size in any font.
- **The font is the default theme's `default_font`, swapped in place.**
  `ThemeDB.fallback_font` alone changes NOTHING on screen (measured on
  4.6.1); the default theme's `default_font` relayouts every existing control
  and is what new ones are born with. Bold and italic rich text are
  FontVariations in the default theme and follow. Each style falls back to
  the standard font for a character it lacks (none of them has an arrow).
  Chat keeps its own system font for its emoji.
- **Each font has a size scale** so 12 in it looks like 12 in Open Sans
  (Godot's own font), matched on the height of a small "x" - Pixelify, Fell
  and Grenze have about 0.46 of the size against Open Sans' 0.54 - and pulled
  back where that made one much wider or loud; checked by eye on Options.
- **The five are the families' own releases from google/fonts, UNMODIFIED**,
  in `assets/stylefonts/<family>/` each with its own `OFL.txt`. Two reserve
  their names (MedievalSharp, IM FELL English Roman), which binds a modified
  copy - the fontsource web subsets first tried ARE modified copies, so they
  were not used. Subset or convert one of these and those two must be renamed
  inside the font. assetlicense.md has the table.
- **Every licence text ships in the build now.** A .txt is not a resource,
  so an export left out every OFL.txt - the emoji font's too, since it
  arrived - until export_presets.cfg's `include_filter` named them.
  `_test_third_party_licences()` checks each preset names each licence.

**A window taller than the screen scrolls, and only then.** At Largest,
Options and the GM panel need more than 720 - and `fit_to()`'s "the screen
beats the minimum" would have cut their bottoms off. Each wraps its body in a
ScrollContainer handed to `PanelWindow.keep_scroll_fitted()`: the scroll is
as tall as what it holds while the window fits, and the room left when it
does not. Stats (whose header promises nothing scrolls) and the Controls card
use it too; every other window was measured at Largest in every font and
fits. Two traps found doing it:

- **A hidden window is not laid out**, so a wrapping label in it - never given
  a width - asks for two thousand pixels. Measured then, Options opened at the
  full height of the screen. So a hidden window is never measured; it is a
  frame after it appears (`_on_shown()`), and `keep_scroll_fitted()` defers
  its first look, because a panel's `_ready()` goes on to hide it.
- **A ScrollContainer's minimum does not move with what it holds**, so what
  the scroll holds is watched itself; otherwise the password form opening in
  Options would scroll instead of making room.

`_test_text_size_and_font()` holds it: every size scaled and put back, the
world's writing, the font swap and back, the licences, the Options rows, and
every window found by what it calls, at Largest in the two tallest fonts.

### Keys you can change

The owner, 7 Oct (0.8.0): "Rebindable keys. The Controls page shows the keys,
but Options has no way to change them." `src/systems/keybinds.gd` is the
whole story:

- **One object, `Settings.keys`**, set up in Settings' `_ready()` before any
  scene asks the InputMap for a key, kept in `user://keys.cfg` - not in
  DEFAULTS, because a binding is two keys per action and every DEFAULTS key
  is one control in Options. The file holds only what differs.
- **What can be changed**: the four walks, sprint, attack, use, the six window
  keys (Kills joined them in 0.9.0) and the ten hotbar keys, two keys each (a first and a second, the way
  W and Up both walk). The suite fails if project.godot gains an action that
  is not on the list. **What cannot**: Escape (closes windows, cancels a key
  being set - bound away, nothing could be got out of), the backquote (the GM
  panel) and Enter (chat); trying says what they are kept for.
- **The defaults are project.godot's own**, read at launch, and put back
  exactly at Reset - the Map's binding is the printed letter M, not a
  physical key, and stays so. New bindings are physical keys, like the rest.
- **The hotbar's keys are actions now**, `hotbar_1`..`hotbar_10`, made at
  launch from `Hotbar.SLOT_KEYS`; `slot_for_key()` asks them, and each slot's
  number is the key on it (`refresh_key_labels()`). **A new key is made the
  same way** (`Keybinds.MADE_HERE`, where `kills_toggle` on K lives), never by
  editing project.godot from outside the editor: the editor keeps its own copy
  of that file and writes it back over an action added behind its back.
- **A key on two actions is moved, not doubled**, and the card says whose it
  was: "Bag is on E now. It was Use the shop...'s, which has no key now." An
  action left with no key is red on the card.
- **Changed on the Controls card**: Change keys (on the card, or on Options'
  footer) turns the list into buttons; click one, press the key. The press is
  taken in `_input()` and marked handled, so pressing I to put the Bag on I
  does not also open the bag. A button is repainted in place, never rebuilt:
  rebuilding the grid from inside a button's own signal frees the button
  mid-signal. The welcome has no Change keys - it is a new player's first
  minute.
- **Everything that names a key reads it live**: the Controls card, the bar's
  tooltips (repainted on `keys.changed`), the hotbar's numbers.

`_test_rebindable_keys()` holds it, with a scratch keys file
(`Keybinds.path`), never the machine's own.

### The kill record: every monster, with its picture

The owner, 7 Oct (0.9.0): "lets make a button in game that records all players
kills with icons of the enemies". Social > Kills, or K - in the Social
dropdown beside Kingdom, not on the bar, because the bar was cut to eight
buttons on day 1 for being crowded.

- **Two tabs.** You: this character's kills of each monster, most first, and
  when the last fell; then every monster it has not killed yet, greyed - the
  record is also the list of what is left to find. Everyone: each monster's
  total across every account, how many players, who has killed the most (an
  account, its characters added together) and your own share.
- **The server counts** (api CLAUDE.md, "The kill record"): `kill_tally`,
  paid kills only, kept for good. **It has a birthday** - the first boot
  counted what `kill_reports` still held (two weeks) - and the summary line
  says "counted since" that day rather than letting a young record pass for a
  lifetime one.
- **The pictures are the monsters' own art** (`EnemyPortraits`): the first
  frame of the idle pose from each one's scene, instantiated and freed without
  entering the tree, dressed as in the world - the element recolour its
  EnemyData asks for (`BaseEnemy.element_material()`, shared with the live
  monster now) and its body tint - and **cut to the creature**
  (`Image.get_used_rect()`): a cell of the sheet is mostly empty, and drawn
  whole a fire sprite was a speck. Three scenes are not named for their
  enemy_id (`boss` is bossenemy.tscn; both poison slimes are poisonslime.tscn,
  the small drawn from its "small" animations), and the suite checks every
  monster that pays finds a picture.
- **The roster is data/enemies/**, read with `ResourceLoader.list_directory()`
  as ItemRegistry reads items - DirAccess finds nothing in an export.
- **A game newer than its server** gets a 404 and says "This server does not
  keep a kill record yet."

`_test_the_kill_record()` holds the window and the pictures; the server's half
is test_killrecord.py.

### Options explains itself: the help bubble (0.64.0)

The owner, 20 Oct: "what if a player changes settings unknowingly maybe we
need a hud explaining i really want to think about all playes some people
may not even know what vulkan is", then "maybe a tool tip or something".

- **A bubble beside the setting, not Godot's tooltip.** Point at a setting
  - its control or its name beside it - tap it, or reach it with the
  keyboard, and a bubble opens at once under its row (over it, near the
  bottom, so it never covers the footer's buttons) saying in plain words
  what it does, what most players want, and when to change it. A tooltip
  shows only to a mouse, after a wait, and Godot's runs on in one line -
  half the players are on a phone. The controls in Options carry no
  tooltip of their own any more.
- **It takes no room.** Options is laid out to fit a 720-high screen with
  nothing scrolling ("Options opens at the size it was drawn at", 702 px);
  a strip along the bottom, tried first, broke that, so the bubble floats
  (`top_level`, ignores the mouse) and the title bar's line is clipped.
- **The words are `HELP` in optionsscreen.gd**, keyed by each control's
  unique name; `help_for()` fills in Settings' own numbers (15 pictures a
  second in the background, 30 on Battery saver, 2 minutes to rest).
  **A new setting needs its words there** - the suite fails on a picker,
  slider or switch without them. Keep each under 240 characters.
- **What is set oddly is marked** (`help_warnings()`): the master volume at
  0%, V-Sync Off, a frame cap under the screen's rate (with V-Sync on),
  Brightness under 70%. Each shows as a line in the title bar ("Heads up:
  V-Sync is Off - the picture can tear.", or how many when there are more)
  and that setting's name in orange; its bubble says why first, and that
  "Reset to defaults" puts it back. Changing one updates the marks at once.
  A mark taken off puts back the colour the scene drew the name in.
- **Only those four settings move the marks**: the window watch writes the
  window's place to Settings whenever it moves, and that must not shut a
  bubble being read.
- **Renderer and Graphics API are explained, not hidden**, and "Reset to
  defaults" still leaves them alone (they need a restart) - the reset
  button's own words say so.
- `_test_options_explain_themselves()` holds all of it.

### The Credits: Options > Credits (0.11.1)

The owner, 7 Oct: "as for credits i think we should make it a button in
settings that says credits we can separate artists audio and support there".
`creditsscreen.gd`, a window like the rest (`credits`), opened by the Credits
button in the Options footer (`credits_requested` -> the HUD's
`open_credits()`, in front of Options). Four tabs, each built once and then
only shown or hidden:

- **Art**: Ahvassa and Caio Carlos / Clockwork Raven Studios, linked, each
  with what they made; then every font the game ships with its copyright line
  (`FONTS`) under the OFL. The suite holds `FONTS` to `Settings.FONT_STYLES`
  and the emoji font, and every owner in `LICENSED_ART_FOLDERS` to a name in
  the credits (`CREDITED_OWNERS`) - **art from a new source is a new credit**,
  and the suite says whose name is missing.
- **Audio**: who recorded the sounds, and on what (docs/audio.md).
- **Support**: `SUPPORTERS`, **the one list the owner edits** - everyone who
  bought a hot cocoa on the website and put their name in the PayPal note.
  The only list of them: the site's supporters wall went on 7 Oct ("remove
  wall keep ledger i will put their names directly into the game"). Empty, it
  says how to get on it; the link is the site's Support page.
- **Engine**: Godot's licence, and FreeType's, ENet's and Mbed TLS's, each in
  full and read from the engine (`Engine.get_license_text()`,
  `get_copyright_info()`, `get_license_info()`), then every other part of
  Godot with its licence. **Not decoration**: MIT asks for its notice in every
  copy, and Godot's guide to complying names a credits screen and those three.
  FreeType's sentence is in the words its licence asks for. The texts come
  broken at 80 columns; `reflow()` makes them paragraphs.

They were the last page of the field's welcome (`field.gd`) until now, read
once a login on the way through the portal. The owner is rewriting that
welcome as story; the credits no longer depend on it. `_test_the_credits()`.

### Pets, the map, the kingdom board, Options and the owner panel on day 1

Driven in the game against the real server.

- **The map was blank at every login.** Two faults, each enough on its own:
  - `ServerStorage.load()` built each character from `/api/character`, which
    carries no map; the listing (`/api/save`) does. Every login started with
    none, and the first save after a walk wrote that session's tiles over
    everything the character had uncovered. `with_listing()` takes the map from
    the listing now.
  - The map rides `/api/save` only when WorldMap's revision moves, at most
    every `SAVE_REVISION_SECONDS` (45). A walk then a logout inside that window
    left the walk behind. `finish_saving()` calls `WorldMap.flush_pending()`
    first, so leaving counts it; 45 s is now a cost only a crash pays.

  Measured after: 6% of the field walked, a logout at once, and 6% back on the
  next login. `_test_the_map_comes_back`.
- **One character's map is not another's world (0.68.1).** The owner's log:
  "the stored map for 'bigfield' would not decompress to the size it
  claims". `WorldMap._terrain` outlives a character: after another character
  walked the Big Field (or after dying and picking another), the area is built
  at today's size, and `from_save()` kept the new character's bits - saved
  before the crypt made the field bigger (0.63.0) - beside it. The next save
  wrote today's width and height round the old bits. Now `from_save()` starts
  a map again when it does not fit the area as built (the same rule as
  `_build_terrain()`), replaces a stub left by another character's save, and
  `to_save()` never writes bits that do not fit their size. A character
  already saved broken shows the warning once more, then the map is right.
  `_test_one_characters_map_is_not_anothers_world()`.
- **...and the broken copy is replaced, not only skipped (0.73.1).** The
  owner's log, 22 Oct, the same warning on a healer: "seems like a bug we ran
  into a couple times already". "Once more, then right" above was only true
  if a save went out after it: `from_save()` dropped the map from WorldMap,
  but the slot and the server still held it, and the map rides a push only
  when the revision moves (45 s of walking) or something else changes. Log
  in, stand in town, log out - and the next login read the same broken map
  and warned again. Now `from_save()` names what it left out
  (`WorldMap.dropped_on_load()`) and counts it as a change, and
  `load_character_state()` puts the map as it now is into the slot, moves
  the revision and calls `save_data()` - so the first push replaces the
  server's copy and the warning is seen once per character.
  `_test_a_broken_map_is_mended_once()`.
- **Pets worked:** summoned from the bag, through a door, through a relog, and
  put away with a second use; the sniper followed and took 84 health off a dark
  sprite in eight seconds. The server stored whatever `active_pet_id` a save
  named, owned or not, so a modified client could walk out a pet it never
  won; on the owner's call it now keeps only a pet the carry or the bank holds
  (API `test_api.py`). The game needs no change: a pet is summoned from the
  bag, so it is always held.
- **The kingdom board** opened with the coffers, the death count, the player's
  own line and the ranking.
- **A staff teleport** (a dev sending the player to the field) reached the
  game within one poll and landed on the field's arrival dais.
- **Options** worked: the name colour reached the server and came back after a
  relog, the toggles and the camera zoom stuck, a wrong current password was
  refused without signing anyone out, the right one changed it and the game
  kept its session, a recovery address was confirmed with the mailed code (a
  wrong code refused first), and Reset put everything back.
- **The owner panel** worked: gold to the bank and to the purse (both shown at
  once now), an item grant, PvP on and off on the strip, and closing the
  server with a message and reopening it before the countdown ran out.

### The first sound: the teleport, and a tone nobody can hear

Day 2: the owner recorded the teleport himself, his Stylophone through the CPM
DS-2's AUX IN, and `teleport` is the first id in `Audio.SOUNDS` with a file
behind it (`audio/sfx/teleport.ogg`, 1.5 s, rising an octave). It plays at
both town portals (`teleporter.gd`, and `leavetown.gd` on the way to the
field), when the field's arrival portal closes behind you (`leavetown.gd`'s
`_vanish()`), and at both moments of the victory door. It carries across the
scene change because `Audio` is an autoload. docs/audio.md has how it was made.

- **His recordings carry a tone at about 21.6 kHz**, too high to hear and
  60% of the energy. Normalising to the peak normalises to that tone, so
  low-pass the next recording at 15 kHz before anything else.
- **`audio/sfx` is classified** in `LICENSED_ART_FOLDERS` as the owner's own,
  like `audio/ambience`. A new folder under `audio/` fails the suite until it
  is named there.
- **The registry check no longer fails a half-filled table.** It skips, counts,
  and prints every id still empty, because sounds now arrive one at a time and
  a suite red for weeks gets ignored. All filled is still a pass.
- **No sound effect may be imported looping** (`_test_audio_paths`). A one-shot
  with Loop ticked never stops; music is exempt.
- **Every portal makes a sound** (`_test_every_portal_makes_a_sound`). The
  owner found the town's way out and the field's arrival portal silent by
  walking through them. Every function under `src/world` that calls
  `SceneTransition.change_scene()` must call `Audio.play` first, and the
  arrival portal is driven for real: quiet when you land, one teleport sound
  when it closes. The sound goes after `leavetown.gd`'s arrival-only return,
  or every arrival in the field would play it a second time.
- **But not on top of the trip's own sound** (5 Oct, the owner: "a double
  sound going through second teleport"). The teleport sound is 1.5 s and the
  fade between areas about 0.3, so a player still holding the key stepped off
  the arrival portal while the departure sound rang, and the closing sound
  landed on it. `_vanish()` plays only when `Audio.is_playing("teleport")` is
  false: walk straight through and you hear one sound; stand on the portal
  first and you hear it close.
- **A closing portal fades its own picture, not what is parented to it.**
  `_vanish()` tweens the `visual` target's `self_modulate`, because `modulate`
  is inherited and field.tscn's portal sprite has 39 props under it (the
  ribcage, rubble, crates, pillars, lanterns, cages and the skeleton). They
  all faded away with the portal. With no `visual` set the trigger fades its
  own `modulate`, because there the art is its child.

### A held direction is let go when the keyboard goes elsewhere (0.19.1)

The owner, passing on what the first other player found: "you need to disable
the ability to shift rightclick to bring up the native context menu, it causes
the character to get locked in the direction of whatever movement state its in
at the time". He died like that, walking south.

- **Why.** Shift is sprint and right-click is attack, so a running attack is a
  Shift+right-click. Firefox opens its own right-click menu on one whatever
  the page says - the export's shell cancels the menu, which Chrome, Edge and
  Safari obey and Firefox, with Shift held, does not; no page can switch that
  off. The menu takes the keyboard, the key-up of the direction being held goes
  to the menu, and Godot's Input goes on holding that key: the character walks
  that way until it is pressed again. The same happens to any key held while
  the keyboard leaves - another window, a tab, a browser prompt.
- **What the game does: lets go.** `Keybinds.let_go()` sends the key-up of
  every key bound to `HELD_ACTIONS` (walking, sprint, attack) that is held, as
  if it had arrived, and releases the action at once; with `mouse_too`, the
  mouse buttons. The Settings autoload calls it (settings.gd, THE KEYBOARD
  GOES ELSEWHERE) when the app or the window loses focus, when an editable
  text box takes the keyboard (nobody walks while typing, and on a touch-screen
  browser the box is a page element of its own), and on a Shift+right-click in
  a browser that opens its own menu (`native_menu_on_shift_click`, from
  `Keybinds.opens_its_own_menu(navigator.userAgent)`: Firefox and its forks).
  There the keys go at once and the mouse button two physics frames later, so
  the click still attacks. In Chrome, Edge and Safari a sprinting attack lets
  go of nothing.
- What a player sees in Firefox: Shift+right-click still opens the browser's
  menu, and the character stops instead of walking off. The Windows build has
  no browser menu.
- Tests: `_test_held_keys_are_let_go` (the stuck key reproduced, letting go and
  of what, Firefox's menu and the click still attacking, a right-click without
  Shift, other browsers, the user agents, the window and the app losing focus,
  a text box and a button).

## Windows snap to their text (0.75.0)

The owner, 22 Oct, with a screenshot of the smith's Royal Certification tab
and a hand's breadth of nothing under its last row: "I need ui to snap into
correct sizing when someone adjusts font size, some people have a hard time
seeing. we need to adjust the sizes".

**A window grew and never shrank.** PanelWindow grew a window to fit what it
held and left it there, so whenever its content needed less - a smaller text
size, a shorter tab, a wrapping line that measured tall for one frame before
it had a width - the room stayed, empty. Measured on 0.74.2 with every
window opened at Largest and set back to Normal: 16 of 27 were left bigger
than they open at Normal (the smith 164 px, Controls 257 x 181, Equipment
79). And three opened taller than drawn for good - Players, Kills and Party
at the full 720 - from that one tall frame.

**Now a window is its natural size** (`PanelWindow.natural_size()`): as its
scene drew it (`_authored`, read at attach), or what it holds if that needs
more. It follows that both ways whenever what it holds changes, a frame
after it opens, and on `snap()`. The top left corner stays; `_fit()` keeps it
on the screen.

- **A window the player resized by hand keeps its size** (`hand_sized`, set
  when a grip is let go) and only grows. A text size or font change forgets
  it - that size was for the old text - and `panels.cfg` says so (`sized`).
- **A `panels.cfg` line from before 0.75.0 has no `sized`** and is taken as a
  place, not a size: those sizes were mostly the old rule's leftovers.
- **An empty Label keeps the height of its old text size** (Godot 4.7.2: at
  12, 18, then 12 it still asks for 26 px, not 17), so every window with an
  empty notice line stood a line too tall after the text shrank.
  `Settings._scale_text_of()` gives it a text and takes it away.
- **The smith widens with the text** (`VIEW_WIDTH` 372 times
  `text_factor()`): at 408 across, Largest wrapped every line and the
  Certification tab stood 947 tall on a 720 screen with its header and x off
  the top. Its ranks are in `rankscroll`, fitted by `keep_scroll_fitted()`:
  all shown while the window fits, scrolled when it cannot. `_fit_and_centre()`
  never puts the window above the top.
- **The cooking window's meals list** refits when its rows change size
  (`recipe_list.minimum_size_changed`): opened at Largest and set back, it
  kept five Largest rows of height, 92 px too tall.
- **The suite's every-window check was blind to content**: it opened each
  window bare, so the smith with no ranks loaded passed at Largest. The
  smith and the cooking window are now checked with their content.
- `_test_windows_snap_to_their_text` holds it: every window Largest and back
  is its natural size; the rule on a built window; hand sizes; the old
  `panels.cfg` lines; the smith at Largest on the screen and scrolling; the
  cooking window back to its size; an empty line. Seven sabotages, each
  caught.

Measured with a throwaway harness that opens all 27 windows under xvfb at
each text size, in the standard font and Grenze (the tallest), and prints
each one's rectangle against what it needs.

## The window sweep (0.88.0)

The owner, 26 Oct: the game "works and keeps improving, but its history is full
of 'found by playing' fixes: names cut off, wrong colours, windows nobody could
open". So every window in `WINDOW_PANELS` was opened in a real game, signed in
to a throwaway local server seeded with the longest names it allows (twenty
letters, W the widest; a twelve-letter guild tag), full friends, guild, party,
chat and a kingdom donation, a bag and a bank full of stacks up to 1,000, and
pictured at 1280 x 720. A layout check measured every Label against its text
and every button against its window's edges. What it found, and what changed:

- **The kingdom board drew only the guild tag.** The tag sat beside the name,
  took the width of its own text, and the name (set to clip) got one pixel:
  Tunacan's row read "[WWWWWWWWWWWW]". The tag now goes on the line under the
  name, with a patron's title (`names/sub/guild`, `names/sub/title`; the line
  shows only when it has something). A name wider than the name column itself
  (a twenty-W name; the four figure columns take most of the board) is still
  clipped, with the whole name on its hover.
- **The party lost what members play.** "Lv 27 Mage - away" shared the row
  with the name and the leader's buttons, set to clip: a long name cut it to
  "awa", a twenty-letter one to nothing. It is its own line under the name now.
- **Four-digit stacks covered the picture.** A cell's count is thousands from
  a thousand, rounded down so it never claims more than it holds
  (`InventorySlot.count_text()`: 1,999 is "1.9k", 12,345 is "12k"); the
  tooltip still says the exact count.
- **"Tunacan (Tunacan)".** Who is playing names the character only when it is
  called something else (`PlayersPanel.row_name()`).

**The owner's two rules from it (26 Oct):**

- **Windows stay 95% solid, on purpose.** The hotbar, the health bars and
  nameplates showing faintly through a window is a feature: "If a player opens
  their bank ... in a dangerous zone, they need to see if an aggressive mob
  wanders onto their screen." Do not make the brown panels opaque.
- **Brown is the player's, dark blue is the staff's.** "Brown is for the
  player experience; Dark Blue is exclusively for the admin cockpit." Options
  was the one player window in the dark blue; it takes `rpg_ui_theme.tres`
  now, with a small theme of its own on `margincontainer` that keeps its text
  at 12 (the brown theme sets no size, so it would be 16 and overflow), pads
  its drop-downs and draws its switches without a button's box. Its section
  headings, text, help bubble and name swatch are brown-palette colours. A
  new player window takes `rpg_ui_theme.tres`; a GM or staff window takes
  `staff_ui_theme.tres`.

`_test_long_names_fit_their_windows()` (testrunner_8) builds the party and the
board with those names, measures them with `_layout_cuts()`, and holds the two
small rules; it went red with the party's old row put back.

### A loading screen from Play until the town is ready (0.178.0)

The owner, 4 Dec: "when character loads in we want a loading screen to load
everything instead of stalling the player making the game look broken the
moment they log in". Measured first (zz/enterbench.gd, the container, drawn,
the town already loaded behind character select): the town is made in one
frame of about a quarter second, then the graphics warm-ups (shaderwarm.gd,
examplewarm.gd) hold one frame of about 0.7 s and a second of 35-60 ms
frames - all in front of a player standing in town.

- **Up the moment Play is pressed** (characterselect.gd `_enter_world()`,
  `LoadingScreen.put_up()`): `src/ui/menus/loadingscreen.gd`, a CanvasLayer
  on the tree's root (`LAYER` 110 - over the scene fade and the story, under
  the sign-out card), so it outlives the scene change. The character
  select's picture (art/menu/1920x1080.png, the owner's), "ELUSION RPG", a
  line saying what is happening and a bar.
- **Its steps** (`advance()`, everything it reads passed in so the suite can
  walk it): LOADING the town's file (the bar by the load's own progress),
  BUILDING (loaded, not yet arrived - arrived is another scene with a
  player in it), WARMING (`ARRIVE_FRAMES` in, while the `shaderwarm` or
  `examplewarm` node is in the scene), MEETING (until `Presence.my_id()`,
  at most `MEET_MOST` 3 s), SETTLING (`CALM_SECONDS` 0.4 of frames none
  over `CALM_FRAME` 0.1), then it fades over `FADE_SECONDS`.
- **Never stuck**: ready anyway `HOLD_MOST` (10 s) after arriving; gone
  after `ELSEWHERE_MOST` (2 s) in a scene with no player (logged out while
  it loaded) or `UP_MOST` (30 s) in all. Both of character select's
  failures (`STUCK_SECONDS`, a null scene) lift it at once (`lift_now()`),
  so their lines are seen.
- **Nothing happens under it**: `GameState.loading_screen` - player.gd
  neither walks (`_read_move_direction()`) nor swings (the attack poll still
  runs, its edge kept), and the hero's arrival line (talk.gd
  `_wait_to_arrive()`) waits for it to lift, then its own `ARRIVE_DELAY`.
- The warm-ups still draw under it: the 2D renderer draws what is covered.
- Measured with it (the container, no presence server, so MEETING waits
  its full 3 s): up 4.7 s drawn, 3.8 s headless; every slow frame under it.
- Login only. Doors keep SceneTransition's quick fade.

`_test_the_loading_screen()` (testrunner_14).

### A wide screen fills (0.168.12)

The owner's monitor is 3440 x 1440, 21:9 (his PassMark baseline). He said
"start that test", then "sure" to filling it. A computer kept the 16:9
(`KEEP`): a quarter of his screen was black bars.

- **settings.gd `aspect_for()`**: a computer keeps the height too, as a
  phone has since 0.134.7. At 16:9 the very same picture; a 16:10 or 4:3
  screen keeps its bars above and below; only a wider screen changes, and
  shows more world. The HUD's corners were pinned for phones already.
- Pictures at 1720 x 720 (`zz/widewin.gd`, the town and every HUD window,
  the minigames; `zz/loginwide.gd`, the menus at 21:9 and 16:9): the
  windows sit where they did (a few, laid out against 1280 - the
  Minigames card, Staff - a little left of the middle, whole); Crownfall,
  Cut the Cloth, the Healer's Run and the Mage's Stand stay centred on
  their own dark backgrounds.
- **The menus with art** (login, character choice, game over) stretched
  their picture to the width and cut its top and bottom (the warrior's
  head). `src/ui/menus/widefit.gd` (a ColorRect, added in each `_ready()`)
  lays the menu out at 1280 x 720 in the middle and fills the sides dark;
  at 16:9 or narrower nothing changes. Phones held sideways get it too.
- **Pinball** anchored Leave, the hints and the 3-2-1 as fractions of the
  screen, so on a wide one Leave went to the far edge. `_framed()`: an
  AspectRatioContainer (16:9, centred) whose child is the table's own rect
  - `frame` for those, and one on the loading cover for its words. Its
  ratio is `float(VIEW.x) / float(VIEW.y)`: VIEW is a Vector2i, and
  1280 / 720 in whole numbers is 1 (the first try was a square frame).
- The quit-while-loading "Parse Error: Failed. [bigfield.tscn:101]" in the
  menu pictures is the probe quitting during the town's background load -
  the same with the old login.

`_test_a_wide_screen_fills()` (testrunner_13): the aspect, a menu and its
backdrop in a 1720-wide SubViewport and a 1280-wide one, the three menus
adding it, pinball's frame at 220..1500. `_test_a_phone_on_its_side_fills_it`
expects a computer to keep the height now.

### The bag matches the HUD; on the way in (0.168.13)

**The bag.** The owner: "my inventory douse not feel centered out can we
remodel inventory to look even better?", then "the inventory is smaller the
the hudscreen". It was 274 wide beside a 396-wide hotbar, its grid left in
its window (a 22 px band on the right), the title centred beside the close
button (so left of the middle), and 42 px of empty band under the grid.

- inventory.tscn: the window is the hotbar's own `offset_left/right`
  (-400..-4) and exactly as tall as it holds (498: the panel's combined
  minimum); the grid `SHRINK_CENTER`; a `headerspacer` as wide as the close
  button, first in the header; the gold and lusion rows centred, 16 px, the
  lusion icon 32 like the coin; `%baglabel` ("Bag: 15 / 20") right of the
  trash words.
- **A grid's own slot size** (inventorycontainer.gd `slot_size`,
  `icon_size`, `count_font_size`, set in `_size_slot()`): the bag's are 72
  with the art at 48 - the 16 px item art at 3x, a whole multiple - and the
  quantity at 14. Still the one slot scene (a test holds every grid to it);
  the -4 overlap kept (the owner asked for the slots closer once).
- The count is read in `_process` while the window is open:
  `InventorySlot.set_stack()` announces nothing, so `inventory_changed`
  alone missed items landing.
- equipmentpanel.tscn moved left (-668..-408) to stay beside the bag. Its
  squares are still 48: matching them is open.

**On the way in.** The owner, of Google sign-in: "it might just be how it
slips to to character select a small loading screen or something to take
you directly there would be nice". loginmenu.gd:
- `_complete_login()` shows `entering_form` (built in
  `_build_entering_form()`) before the characters are asked for: "Welcome,
  NAME", "Loading your heroes...", a gold bar sliding to and fro (a looping
  tween); `_show_load_failed()` hides it and the form comes back.
- `_google_signed_in()` calls `come_forward()` first:
  `DisplayServer.window_move_to_foreground()` and
  `window_request_attention()` (the taskbar flash when Windows will not let
  a window take the front); nothing in the browser build or headless.
- `_go_to_character_select()` goes through `SceneTransition.change_scene()`:
  the door's 0.15 s fade each way, instead of a cut.

`_test_the_bag_matches_the_hud()` and `_test_on_the_way_in()`
(testrunner_13).

