# Guide: accounts and saves

Covers sign-in, staff codes, tokens, characters, saves, deaths, reconnecting.
Search this file for a heading; do not read it whole.

<!-- The sections below are moved word for word from CLAUDE.md (0.194.5). -->

### The death screen has two exits and only one was migrated

`_pay_and_revive()` in `gameover.gd` carries a long comment beginning **"THE
SERVER DOES ALL THREE THINGS THAT USED TO HAPPEN HERE"**. The button beside it —
*return to character select*, the one that pays nothing — went on doing all of
them locally:

```gdscript
slot_data["hp"] = int(slot_data.get("max_hp", 100))   # in two places
slot_data["gold"] = 0
```

Both lines were wrong, in opposite directions, which is why neither was noticed.

**The heal was a client decision.** The next status push reached the server as a
rise from hp 0 to hp 504 with nothing authorising it, and `_reconcile_heals()`
clamped it to what a few seconds of regeneration could produce:

```
unexplained heal: hp +504 vs regen 53 + granted 0
heal clamped: hp 504 -> 52
```

Full bars on this screen, a corpse on 52 hp after a relog. **The reconciler was
not the bug** — it was the only part of the system telling the truth, and
`granted 0` in that line named the missing piece exactly: no route had
authorised anything.

**The penalty was also a client decision, and it did nothing.** `gold` is in the
server's `SERVER_OWNED_STATS`, so the zero never arrived — the carry gold came
back in full on the next login. The empty inventory *did* stick, because losing
items is a loss and only gains are reconciled. True death took the items,
refunded the gold, and left the character unplayable.

`POST /api/character/respawn` is the other half now, and
`_clear_carry_on_death()` writes no hp at all. What is left in it is a **mirror**
of decisions the server has already committed, so the UI does not show stale
numbers for a frame.

**A failed request must not fall back to the local restore**, and the suite
checks that specifically — falling back puts the character back exactly where
the clamp will find it. Better to leave the player on the death screen with a
reason on it.

**The general lesson is about forks.** When a decision moves to the server, the
thing to search for is not the function that moved — it is every other branch
that reached the same state. Two buttons on one screen both ended with a
character alive at full health.

**A full death takes what is worn too** (day 2, the owner: "gear is not
dropping on full death"). It never had: the respawn took the bag and the purse
and left every worn piece on. His call: worn gear goes with the bag, and
nothing is exempt, mythic weapons included. A paid revive keeps everything; the
bank is the one thing a full death cannot reach.

- The server empties `saves.equipment` in the same transaction, refills to the
  **bare** maxima (a Vitality amulet's ceiling goes with the amulet), and
  answers `gear_lost`. `/api/save` already ignored client equipment, so a save
  built before the death cannot dress the character again.
- `_clear_carry_on_death()` mirrors it: no equipment. (It also used to set the
  bag's `based_on` base, for the "inventory:0 rejected" warning the owner
  found; saves carry no bag now, so there is no base to set - see "The bag is
  the server's".)
- The return button's tooltip says what it costs.

`_test_death_reaches_the_server` holds the client half; the API's
`test_gearbonus.py` ("ACCEPTING DEATH TAKES EVERYTHING WORN") the server's.
Played: a level 22 warrior in five ember and mythic pieces died in the field,
accepted it, and came back in town wearing nothing, on 432 of 432 health, with
no warning in the log.

### The fatal hit is the one that never saved

Deaths on the kingdom board were never going up, and the server was not the
problem. `PUT /api/player/status` counts a death on the **transition** — stored
`hp` above zero, arriving `hp` at or below it — and `test_economy.py` covers it
three ways: *"a death is counted"*, *"staying dead is not five more deaths"*,
*"healing up does not count as anything"*. All correct, all passing.

**The zero never arrived.** `take_damage()` ends by calling `gain_defense_xp()`,
which is the only call on that path that reaches
`CharacterData.save_character_state()` — and on the fatal hit it returns two
lines earlier, at `if hp <= 0`. So the one hit that mattered was the one hit that
never saved. By the time anything else did, the player had either revived (hp
restored) or gone back to character select, and the server saw a healthy number
both times.

`_start_death_sequence()` now saves, and three details are load-bearing:

- **Flushed, not queued.** `save_data()` marks the save pending and `_process()`
  writes it on a later frame — and there is no later frame, because
  `_change_to_game_over()` replaces the scene. A queued save here is a save that
  never happens.
- **Not awaited.** This node is about to be freed, and Godot silently **drops** a
  coroutine whose object is gone (see the measured table under *"Never await on
  something about to be freed"*). `flush_save()` is called on `CharacterData`, an
  autoload, so the waiting is done by something that survives the scene change —
  the same reason `combat.gd` is an autoload rather than code inside `BaseEnemy`.
- **Before the scene change**, which the check verifies by index rather than by
  reading it.

**The general shape, which is most of this project's bugs:** a server half that
was right *and tested*, and a client half nobody had wired to it. `unauthorized_seen`,
the chat deletions, the teleport route with nothing issuing one, and this.

### Signing in with Google (0.101.0)

A player: "Google account to play or I am not registering". The owner: "lets
do it because i agree i can still use my key for admin stuff". The server's
half is the API's googlesignin/ (its CLAUDE.md, "Signing in with Google"); the
plan is the commit folder's GOOGLE_SIGNIN_PLAN.txt.

- **`src/systems/googlesignin.gd`** (preloaded, a Node made by whoever shows
  it) is the whole road: `begin()` asks the server for a code
  (`START_PATH`, or `LINK_PATH` for an account already signed in) and opens
  its page in the web browser (`OS.shell_open`, the browser build too);
  `wait_for_page()` asks `POLL_PATH` every `poll_every` seconds - through up
  to `NO_ANSWER_TRIES` requests with no answer - until it is done: a sign-in
  (the login's own answer), `needs_name`, `linked`, or a refusal; `register()`
  sends the name picked; `cancel()` stops a wait. Seams for the suite:
  `post_request`, `opener`, `wait_between`.
- **The login screen** (loginmenu.gd, SIGNING IN WITH GOOGLE): "Sign in with
  Google" just under the sign-in button. Pressed, a form of its own takes the
  login form's place (`google_form`): the check code the page shows too,
  "Open the page again", Cancel; then for a new Google account a name box and
  "Start playing". Signed in, `Api.adopt_login()` takes the answer as
  `login()` would and it goes straight to the characters - no recovery
  address to ask for (Google is the way back in). A ban is said as the
  password login says it (`describe_login_refusal()`); anything else in the
  server's own words (`GoogleScript.refusal_text()`).
- **Options > Account** has a Google row under the recovery email
  (`_build_google_row()`): "Link Google" (the server asks for the password
  first through the step-up, as Api does for any route), "linked - t***@..."
  and Unlink, hidden for staff and while the server has no Client ID. An
  account made with Google keeps it (no Unlink).
- **Staff never sign in with Google**: the server refuses it and the screen
  says why. Remember me works as for a password login.
- **An account already there (0.102.0)** - the owner: "also need to look for
  existing accounts". When Google's verified email is an account's CONFIRMED
  recovery address, the poll's `needs_name` carries `found` (names, four at
  most; `GoogleScript.found_in()`), and the form offers "Sign in as NAME" for
  each (`google_found`, `_google_offer()`) with "Make a new account" under
  them (`GOOGLE_MAKE_NEW`, which goes to the name box, `_google_ask_name()`).
  A press is `claim()` (`CLAIM_PATH`): the server links it and answers as a
  login. A name taken at "Start playing" now says to sign in with the
  password and link Google in Options (the server's words).
- **Staff with Google (0.103.0)** - the owner: "add sync to google on
  settings hub in game so when i click sign in with google it just signs me
  in no password needed". Options shows the Google row to staff when the
  server says `staff_may_link` (`google_row_shown()`), with a tooltip saying
  the rules (`GOOGLE_STAFF_NOTE`). Every poll sends this computer's
  trusted-computer tokens (`device_tokens`, `Api.all_device_tokens()`, five
  at most from `user://devices.cfg`): the server signs staff in only on a
  computer proved with the password and emailed code, and that session is
  not confirmed, so the GM tools ask the password first (Api's step-up, as
  after a resume). Elsewhere the login screen shows the server's words.
- **The name box says who it is for (0.102.1)** - the owner, signed in with
  Google as the GM and asked for a name: "it should know anyone with a
  account already not go to add name unless a new player". The server can
  only know an account by a confirmed recovery email, so the name box says
  "Already play? Press Cancel, sign in with your password, then link Google
  in Options" (`GOOGLE_NEW_PLAYER`), and an email only a staff account has
  is refused with the staff words instead of asking a name (the server).
- **The page goes back to the game (0.102.0)** - the owner: "need a go back
  button or redirection". Done, it shows "Back to the game" and closes itself
  when the game's own tab opened it (the browser build); a tab the computer
  opened cannot be closed by a page, so it says "close this tab".

`_test_google_sign_in()` (testrunner_9): the road on stand-in requests, the
login screen's form (the check code, the name, a name taken, Cancel, not set
up, a ban, an account found and claimed), and the Options row.

### The login screen does not wait for the world

`characterselect.gd` used to `preload("res://scene/elusion.tscn")`, and
`loginmenu.tscn` exports `characterselect.tscn` — so the login screen's first
frame waited on the town, the field it exports, the HUD, every panel and about
sixty scripts compiling. Measured cold in the sandbox: a login box at **2.6 s**,
1.8 s of it the world. `gameover.tscn`, which pulls none of it, loads in 25 ms.

Now `loginmenu.gd` calls `AreaRegistry.prefetch("elusion")` as it opens, the town
loads on a worker thread while the player types, and character select takes it
with `AreaRegistry.scene_for()` — waiting by the frame, with "Loading the
world..." on the slot, only if the player beat the loader. The login box is up
at **0.95 s**; picking a character after three seconds of typing reaches the town
in the same ~150 ms it always did. Once in the world, `prefetch_all()` loads the
other areas one at a time (0.3–0.4 s in all), which halved the hop down the
ladder to the boss (210 ms to 95 ms).

**Never `preload()` an area scene.** A preload is invisible to
`ResourceLoader.get_dependencies()`, which is how this chain went unnoticed:
nothing in any scene file named the town. `_test_the_world_loads_in_the_background()`
walks the login screen's whole load, script preloads included, and fails naming
the chain if any area turns up in it.

### Leaving waits for the save

`flush_save()` only **starts** a push. On the desktop, the window's X ran it and
the engine quit in the same frame, before the first request left. Measured
against the real server: a bag changed and the window closed at once, and the
server kept the old bag.

The X now waits:

- `CharacterData` turns off the engine's own quit (`set_auto_accept_quit(false)`).
- `_quit_after_saving()` takes the live character's state and sends
  SkillTrainer's batch.
- `finish_saving()` then waits until the server has everything, for at most
  `QUIT_SAVE_SECONDS` (3), and quits.

Measured: the bag went, and the game closed 0.2 s after the X.

A logout now waits too, with `await CharacterData.finish_saving()` before
`clear_current_user()` and `Api.logout()`. Before, the revoke raced the push's
PUTs, which go one after another. On localhost the push won five times out of
five, but the order should be settled by the code, not by the network.
`_test_leaving_waits_for_the_save` covers both.

### Characters: a load that did not arrive, and a way out of character select

From the day-1 sweep of creating and picking a character.

- **A failed load is not an empty account** (`_test_a_failed_load_is_not_an_empty_account`).
  `ServerStorage.load()` returned `{}` when the character list, a character or
  the account did not arrive, and `{}` reads as a fresh install. Reproduced
  live: the list timed out after the login, character select showed four
  empty slots, and Create over the warrior pushed an empty backpack over the
  real one - the bag was gone. Now any part failing returns `LOAD_FAILED`,
  `CharacterData.load_failed` is set, `save_data()` and `_write_save_now()`
  refuse, and the login screen stays put: "Your characters did not load...
  Press Enter Elusion to try again", which retries the LOAD (not the login -
  that would send a staff member another code).
- **Character select has a Log out button** (`_test_character_select_has_a_way_out`).
  With Remember me on, reopening the game lands there, and the only way to the
  login screen was to enter the world first. It saves, clears, signs out and
  leaves, in the HUD's order.
- An occupied slot says "Level 12" rather than "warrior | level: 12" under a
  WARRIOR heading.
- Not changed, noted: logging in always starts in town (`WORLD_AREA`); the
  saved `area` is where other players see you, not where you appear.

### Characters: a line about each class, and deleting one

Asked for on day 1: four fixed slots, one per class, and no way to start a
class again; and nothing on the screen said what a class is.
`_test_a_character_can_be_deleted` holds the client; the API's
`test_chardelete.py` holds the route.

- **A line under each class's name** comes from its ClassData's `description`
  (`data/classes/*.tres`). Not in gamedata.json: the server has no use for it.
  The label wraps inside the panel's width, so the four panels stay the size
  they were.
- **Delete takes Create's place** on an occupied slot. A third button would
  widen all four panels past the window.
- **It asks, and wants the name typed.** "Delete your Mage?", what goes (bag,
  gold, skills) and what stays (bank, lusions), and "Delete forever" only arms
  when the typed name matches. The server checks the same name again
  (`POST /api/character/delete`), so a stray call cannot take a character.
  It refuses while a trade names the character; the box shows the reason.
- **`CharacterData.delete_character()` saves first** (`finish_saving()`), so a
  push still on its way cannot land after the delete and write the character
  back, and it empties the slot only once the server says yes.
  `ServerStorage.forget_slot()` then forgets what was last pushed for the
  slot: a level 1 warrior deleted and made again sends the same save body, and
  without this the push would be skipped as already stored.
- **A new character starts on its class's full pools**
  (`CharacterData.new_character()`). It was pushed with SAVEABLE_STATS' flat
  100s, the server (which had given it full pools) took that as damage, and
  the full bars the game then drew were clamped as an unexplained heal: a new
  warrior came back from a relog on 107 of 180 hp, and every new character
  wrote the warning that is there to catch cheats. Found by deleting and
  making a warrior live.

### Signing in, the way players will on day 1

A sweep of the login screen with the real game against the real server found
these. Each is held by a suite section.

- **Signing in never makes an account** (`_test_signing_in_never_makes_an_account`).
  The button used to register the name on a 401, so a typo in your own name
  made a new, empty account, asked for its recovery email, and every
  character was "gone". A 401 now says "Wrong name or password", and
  "Create an account" (built in code, like the staff code box) turns the form
  into sign-up with the password asked twice. It is the one `Api.register()`
  call on the screen, so its 409 simply means the name is taken.
- **Remember me means it** (`_test_remember_me_means_it`). `Api.keep_signed_in`
  comes from the box. Off, the token is never written to `session.cfg`, and
  closing the game signs you out. It used to be written either way, so on a
  shared computer the next person walked into your account. A remembered login
  that still owes a recovery address now goes in; the prompt comes back at the
  next typed sign-in.
- **One game per account** (`_test_one_game_per_account`). The server ends an
  account's other sessions on every login, and a remembered login is reopened
  through `POST /api/auth/resume`, which swaps the token, so a second copy of
  the game cannot share one either. Two games on one account lost items. The
  game left behind reads `signed_in_elsewhere` off the 401 (heartbeat or
  broadcast poll; `Api.signout_notice_for()`) and says "This account signed in
  somewhere else" instead of "signed out by the server".
- **The recovery email can wait** (`_test_email_prompt_can_wait`). The prompt
  had only Exit if a code never came. "Not now" goes into the game, and the
  prompt returns at the next typed sign-in. A server with no mail set up does
  not ask at all.
- **Smaller things.** The attempt that locks an account says so, in minutes
  (it used to be one more "incorrect password"). "Can't reach the server"
  under the button clears when the banner turns green again.

### Staff logins take a code from the email

Staff names are public (the crown, the MOD and DEV badges), so theirs are the
passwords worth guessing. For a mod, dev or the owner with a confirmed recovery
address, the server answers a correct password with **202** and emails a
six-digit code. Only the same login sent again with the code gets a token. The
server's side is STAFF LOGIN CODES in app.py and the API's CLAUDE.md.

- **`Api.login(user, password, code)` never adopts a 202.** It is a 2xx with no
  token, and adopting it would save an empty session and walk into the game
  signed in as nobody. `Api.needs_login_code(res)` is the test, for the 202
  and for a wrong code (400).
- **The login screen checks for the code step before `res.ok` and before the
  401 branch.** A wrong code is a 400 on purpose: a 401 reads as "Wrong name
  or password", and the password was right.
- **The code box is built in `loginmenu.gd`, not the scene**, right under the
  password, hidden until a 202. The same button sends the login again with the
  code. Spaces are fine ("183 774", as copied from the mail). Changing the
  username puts the box away, since a code is for one account. An empty box
  asks for a new code (the server sends at most one a minute).
- **A staff login that needed no code is told once** (`staff_unprotected`,
  `Api.take_staff_unprotected_notice()`, `_warn_unprotected_staff()` in the HUD):
  the account has no confirmed address, or the server cannot send mail.

Measured live against the real server with its mail printed to the log: the
password alone showed the box and "we emailed a code to b\*\*s@example.test"
with one mail sent. A wrong code kept the box and said so in red. The right
code, typed with a space, reached character select. `_test_staff_logins_take_a_code`
holds the client side.

**Once per computer, not once per login.** A code on every staff login was the
owner's own complaint the first day he had it. A login that gets in with a
code is answered with a `device_token`; `Api.login()` keeps it per account in
`user://devices.cfg` (`_remember_device()`) and sends it as `device` with the
next login (`device_token_for()`), and the server lets a live one through with
no code. Its own file, not session.cfg: the session goes with Log out and
with "Remember me" off, and a mod who never ticks the box would otherwise be
asked every time. The server's rules - thirty days, a new code after any rank
change, forgotten on a password change, a reset or log-out-everywhere - are
TRUSTED DEVICES in app.py. Measured live: the first login asked and the
second went straight to character select; after a promotion it asked once
more. `_test_one_code_per_computer` holds the client side.

**One install id per computer, sent on every way in.** `Api.install_id()` makes
a random 64-hex id the first time the game runs, keeps it in
`user://install.cfg` and sends it as `install` with `login()`, `register()` and
the resume in `probe_and_resume()`. The server refuses a new account from a
computer a live-banned account has used, whatever the address (INSTALL IDS in
app.py) - the half of ban evasion a VPN does not change. Its own file for the
same reason as devices.cfg: Log out must not reset it. It is not a secret and
not a credential; the server keeps only its hash. The staff view's linked
accounts say "same computer" through `linked_how()` in ownerpanel.gd.
`_test_install_id_is_kept_and_sent` holds the client side.

### Saving and reconnecting on day 1

Measured against the real server, on the desktop build and in Chromium:

- **The server gone 15 s, a bag change made meanwhile.** The change reached the
  server once it was back, with no relog. The strip showed "Connection lost"
  for 12 s after the restart, because the next poll was up to ten seconds
  away. While the strip is up the poll now runs every `OFFLINE_POLL_SECONDS`
  (5) and goes back to ten on the first answer; a 30 s outage then cleared
  within 10 s of the restart. `_test_a_lost_server_is_asked_for_more_often`.
- **Gone 100 s.** The countdown ran from 1:05, and at 0:00 the game went to the
  login screen with "Lost connection to the server. Anything since your last
  save is not saved." Signing back in worked, and the change made while the
  server was down was gone, as the line says.
- **A kill with the server down** paid nothing on either side ("Server offline
  — no reward."). The next kill after it came back levelled the character, and
  the game and server agreed.
- **The game killed outright** 2.5 s after a bag change kept it; 0.3 s after,
  it lost it, inside the two-second save debounce. Gold, loot and trades are
  server routes and are never in that window.
- **Log out and back in** kept the bag, the gear, the level, the purse and the
  pools. It starts in town, not where you left (noted at the login sweep).
- **Browser:** a bag change with the tab closed 0.2 s later reached the server;
  the API down and back mid-game showed the countdown and cleared it.

Fixed: the two browser findings in "The browser build" above.

### Token lifecycle: which copy of the game, the password again (0.44.0)

Students reviewing the project named one missing defence: "token-lifecycle
hardening through rotation, short lifetime, binding, revocation, and secure
storage". The server does the work (TOKEN LIFECYCLE in app.py, the API's
CLAUDE.md and `test_tokens.py`); this is the game's half, held by
`_test_token_lifecycle()`.

- **Build 6 sends `X-Elusion-Install`** - `install_id()`, the random id in
  `user://install.cfg` - on every request, from all four header builders
  (`_request_once`, `post_bytes`, `get_bytes`, `send_before_leaving`). A login
  from build 6 is bound to it: the same token without it, or with another
  copy's, is theft, and the server ends every session on the account. **A new
  header builder stamps both headers**, or every request through it signs the
  player out as stolen. The suite counts them.
- **Step-up.** `_request()` wraps `_request_once()`: a 403 with
  `confirm_password` calls `Api.confirm_handler` with the server's words,
  sends what was typed to `POST /api/auth/confirm`, and sends the request again
  once. Cancel ("") sends nothing more and the 403 is the answer; a wrong
  password is the confirm's own 403 ("That is not your password."), and the
  request is not resent. Never for the confirm itself, and never for a 403
  without the flag. `post_bytes` and `get_bytes` do not step up - no step-up
  route is reached through them.
- **The HUD is the handler** (`characterhud.gd` `_ready()`:
  `Api.confirm_handler = Callable(self, "ask_password")`). `ask_password()`
  puts a `PasswordPrompt` (src/ui/passwordprompt.gd) up as the HUD's last
  child, one at a time, and returns what was typed. At the login screen there
  is no HUD, the Callable is invalid, and the 403 is the answer.
- **What an ended session says** (`signout_notice_for()`): `token_stolen` -
  sign in again, change the password if it was not you; `staff_session_ended`
  - 12 hours, half an hour away; `old_login` - the game was updated. A
  remembered login refused on reopening says the first and last of those on
  the login screen too (`probe_and_resume()`'s `notice`).
- **Plain `http://` only to this computer.** `_clean_base_url()` ignores an
  `http://` override that is not `is_this_computer()` - exactly `localhost`,
  `127.x.x.x` or `[::1]`, never a name that begins like one, a login part
  (`localhost:80@evil.example`) or `name.localhost` (a desktop game asks DNS).
  A browser page keeps its own origin, http or not (`web_base_url()`): it came
  over that connection.
- **It switches on with the minimum build.** Until the owner sets it to 6 on
  the Server tab, a build-5 game plays as before. At 6, every login made
  before is ended once (everyone types the password again).

## Deleting your own account (0.90.0)

The owner, of a database diagram that showed no way to remove an account:
"lets fix all of those". Options > Account > **Delete account...**, built in
code under the password form (`_build_delete_account()`, like character
select's delete), so `optionsscreen.tscn` is untouched:

- A red warning that says what goes and that it cannot be undone
  (`delete_warning_text()`), a box for the account's name ("Type <name>"), the
  password, and **Delete forever**, pressable only when `delete_ready()` (the
  name in any case, and a password).
- **The first press only arms it** ("Sure? Press again to delete") for
  `DELETE_ARM_MSEC` (4 s); typing, or shutting the form, disarms it.
- The second sends POST /api/account/delete (the API's accountdelete/); a 401
  says the password is wrong and changes nothing. Deleted:
  `Api.forget_session()` with "Your account is deleted. Thank you for playing
  Elusion.", `CharacterData.clear_current_user()`, and the login screen. The
  server already ended every session, so there is nobody to tell.
- Hidden when nobody is signed in. `delete_request` is the suite's door.

`_test_an_account_can_be_deleted()` (testrunner_8); one sabotage (no arming)
caught.

### Time played, and the day the account was made (0.189.0)

The owner: "what if players want to know when they created their acc how long
they have been playing also". The server counts it (API playtime/, GET
/api/account/time: created_at, played, heroes by slot, now) from the
heartbeat the HUD already sends every 15 s with the slot played - so it is the
same on every device, and nobody can talk it into more. Nothing before this
version could be counted; the account's day is exact for everyone.
- **Stats window** (statsscreen.gd): a TIME box under the two columns -
  "Account made Oct 2, 2026, 66 days ago" and "Played 46 h 10 m  -  this hero
  3 h 5 m" (`made_words()`, `played_words()`). Asked each time it opens
  (`refresh_time()`, seam `fetch_time`); out of reach, it says so. The window
  is 44 px taller.
- **Hero select** (characterselect.gd): under each hero's level, "3 h 5 m
  played" (`read_play_time()`, `show_play_times()`, seam `fetch_time`). An
  empty slot or a hero not played yet keeps a blank line (" ") so every
  card's header is the same height.
- `LocalTime.span(seconds)`: "under a minute", "40 m", "3 h 5 m", "3 h";
  hours past a day stay hours.
- `_test_time_played_shows()` (testrunner_14). Server: test_playtime.py.
- **Server first**: the game asks a route the old server does not have
  (it would only show "could not be reached" - nothing breaks).

### Staff says why; a browser starts windowed (the same 0.169.0)

**A kick, a ban and a rollback say so.** The owner: "when rolling back a
account i want it to let the player know by counting down on their screen
or a loading screen that says your account was rolled back", "same with
being kicked staff kicked you", "add one for ban and perm ban". All three
deleted the sessions and the game said "You were signed out by the server."
- The server remembers why (the API's CLAUDE.md, "A kick, a ban and a
  rollback say so"): the 401 carries `kicked`, `rolled_back`, or `banned`
  with `ban` (permanent, expires_at, reason) as the sign-in's 403 does.
- `Api.signout_notice_for()` gives the sign-in screen's line
  (`KICKED_NOTICE`, `ROLLED_BACK_NOTICE`, `ban_line()`);
  `Api.signout_card_for()` the card's title and line, {} for every other
  sign-out (those go straight to sign in, as before). `ban_left_words()`:
  "1 day, 4 hours"; the card says "for 3 days, until Mon 21:32"
  (`LocalTime.stamp()`), the sign-in line keeps "until <full> (x left)".
- `src/ui/signoutcard.gd` (no class_name): a CanvasLayer at 120,
  PROCESS_MODE_ALWAYS, a dim that stops clicks, the title, the line,
  "Back to sign in in 5..." (`SECONDS`, `count_down()`; `step_seconds` is
  the suite's). `_exit_tree()` never leaves the game paused.
- `characterhud.gd _forced_signout()`: once (`_signing_out` - the poll and
  the heartbeat both hear the 401), the session dropped as before, then for
  a card: `SignoutCard.new()`, `get_tree().paused = true`, `count_down()`,
  unpaused, the sign-in screen. Within about 10 s of the staff action (the
  broadcast poll).
- The GM panel's kick line and Save history's rollback line say what the
  player sees.

**A browser starts windowed.** The owner: "i have to flip from borderless to
windowed back to borderless", "it should be defaulted windowed". A browser
goes fullscreen only from a click or a key, so a game saved as Borderless
opened in the page while Options said Borderless, and picking it again did
nothing. `Settings.launch_window_mode()`: in a browser every launch is
windowed (load_settings() reads the file through it); picking Borderless is
the click that goes fullscreen. And Esc out of the browser's fullscreen:
`_watch_browser_window()` (the "browserwatch" timer, a second) puts Options
back to Windowed (`browser_window_mode()`: only a change the browser made
counts). A desktop game starts as it was left (override.cfg), as before.

`_test_staff_says_why_you_were_signed_out()`,
`_test_a_browser_starts_windowed()` (testrunner_13).

