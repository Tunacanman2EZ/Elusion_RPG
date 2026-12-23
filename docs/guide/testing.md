# Guide: testing

Covers the suite, compile checks, warnings, GitHub runs.
Search this file for a heading; do not read it whole.

<!-- The sections below are moved word for word from CLAUDE.md (0.194.5). -->

### A text check here is searching a haystack made of needles

Five times in one day a text check in this project matched **prose instead of
code**, or missed code because of how prose was laid out:

- a search for `"already taken"` went red on the comment explaining why that
  phrase must never be used
- a search for `"backpack ledger is still client-declared"` failed on a page that
  says exactly that, because markdown had wrapped the line between the two words
- `src.contains("const SKILL_IDS")` matched inside `const SKILL_IDS_UNUSED`
- a search for the first `gain_defense_xp(` after `func take_damage(` found it in
  the god-mode guard's own comment, three lines above the guard
- and the API's source scan reported five false alarms because Python
  concatenates adjacent string literals and it read them one at a time

**This is structural, not bad luck.** The house style is to explain a rule at
length beside the code implementing it, so *the comment explaining a rule
reliably contains the rule's own text*. Three rules follow, and all three are now
in the suite:

1. **Strip comments before searching for code.** `_first_code_index()` blanks
   comments in place — keeping line lengths, so indices still point into the
   original — the same job `code_only()` does in the API's `test_ownership.py`.
2. **Collapse whitespace before searching prose.** Markdown wraps wherever the
   column ran out; `"backpack\nledger"` does not contain `"backpack ledger"`.
3. **Match whole words, or match behaviour instead of names.** A consistent
   rename breaks nothing, so failing on one is noise — ask what the code *does*,
   not what it is called.
4. **A count is not evidence about a place.** `hud.count("_note_server_contact()") >= 2`
   was wrong twice in one line: `func _note_server_contact() -> void:` contains
   the string, so the *definition* counted as a call — and removing one of the
   two real calls still left the total at two. Assert each call site by the name
   of the function it must be in.
5. **Bound the search to the function you meant.** `_first_code_index()` answers
   *"in code rather than in a comment"*; it does not answer *"inside which
   function"*. Searching for something common — `save_character_state`,
   `if visible:`, `/api/staff/teleport` — finds it in a later function and reads
   as a pass. `_within(index, limit)` is the companion, and this was needed three
   separate times before it got a name — and twice more since, on
   `set_world_status("connection", "")`, which appears in the recovery path and
   in the give-up path and in the not-logged-in branch.

**And the check itself can be the thing that is wrong.**
`_test_no_unused_parameters()` split a signature on every comma, so
`colour: Color = Color(0.95, 0.45, 0.35)` became three parameters, the last of
them named `0.35)`, reported as unused. It would have fired on any `Vector2(x, y)`
default. `_split_params()` counts bracket depth now. A false alarm is how a check
gets switched off, and this file says so twice already.

The general form: **a check that has never been watched go red on the exact
mistake it is meant to catch is not a check.** Every one of those five was found
by sabotaging it, and four of them were wrong in a direction that *passed*.

### `load()` does NOT return null for a script that will not compile

This is the trap that made a first attempt at the compile check below report a
clean pass on a project that did not build. Measured on 4.6.1, breaking one file
three different ways (wrong-arity call, syntax error, type mismatch):

| probe | valid script | all three broken |
|---|---|---|
| `load(path) as Script` | object | **object** — never null |
| `load(..., CACHE_MODE_IGNORE)` | object | **object** — also never null |
| `can_instantiate()` | `true` | `false` |
| `reload()` | `0` (OK) | `43` (`ERR_PARSE_ERROR`) |
| `get_script_constant_map().size()` | 1 | 0 |
| `get_script_method_list().size()` | 1 | 0 |

So a null check proves the file exists, nothing more. `reload()` is accurate but
recompiles in place, which is not something to do to a live project from inside
its own test suite. `can_instantiate()` is the read-only probe that moves.

`_test_every_script_compiles()` uses it with two corroborating conditions —
no methods and no constants either — because `can_instantiate()` is also false
for a legitimately abstract script, and a false alarm is how a check gets
switched off.

### A compile error is diagnosed by the first check, not the eighth

`_test_every_script_compiles()` runs **first** in the suite, loads every `.gd`
under `src/` (112 of them) and names any that will not parse.

It exists because of what the alternative looked like. A one-argument call to
`Combat.report_kill()` — which takes three — was planted in `baseenemy.gd`. The
report came back with **eight failures, every one of them named `gold_*`**, and
not a single line mentioning `baseenemy.gd`: the class had stopped compiling, so
every check reading `BaseEnemy.GOLD_*` had nothing to read. The true state was
"one file does not build"; the report said "the gold constants disagree with the
contract". Now the first line names the file, and it names the subclasses that
went down with it, so the blast radius is visible too.

`require_script()` already solved this for sections that do an explicit
`load()`. Sections that reach a global class name directly (`BaseEnemy.X`) have
no `load()` call to guard, which is the gap this closes.

It also moves a fact inside the suite that used to live outside it: "all scripts
compile" was previously only provable by launching a separate scene by hand, so
`run_tests.ps1` — the thing a person who clones this repo actually runs, and the
thing CI runs — did not prove it.

### But the suite cannot report that the suite is broken

The section above is only true of the files the suite *reads*. It is not true of
the suite itself, and the difference shows up as a **hang with no output at
all**.

A parse error was planted in `testrunner.gd` — one call with two arguments where
the helper takes three. `_run_tests.tscn` loaded, the script failed to attach,
`_ready()` therefore never ran, and nothing ever called `get_tree().quit()`. So
`godot --headless` sat there with an empty main loop until it was killed. Not one
line of test output, no parse error on screen (the engine prints it, but the boot
log is hundreds of lines of `.tres` UID warnings and it scrolls past), and an
exit code that only ever says "timed out".

**A silent hang is what a broken test suite looks like from the outside.** Every
other failure mode in here announces itself; this one is indistinguishable from a
slow machine, and the first guess is always that the last test added is slow.

So when `run_tests.ps1` produces nothing and does not return:

```
godot --headless --path . --script-check src/tools/testrunner.gd
```

or load it from any other scene and print the result — `load()` returns a
GDScript whose `can_instantiate()` is **false** and whose method list is
**empty**, which is exactly what `_test_every_script_compiles()` looks for and
exactly what it cannot look for in itself. Two seconds, and it names the line.

### A runtime error inside a section aborts it and still reports 0 failed

The sibling of the one above, and the one that nearly shipped a section doing
half its job. A new check called `board._build_row()`; the real function is
`_make_row()`. GDScript raised, **unwound the rest of that test function**, and
the suite finished:

```
SCRIPT ERROR: Invalid call. Nonexistent function '_build_row' ...
...
  824 passed, 0 failed, 1 skipped
```

Five checks in that section had already run and passed. The two after the bad
line never existed, and nothing anywhere said so. **The count cannot see a check
that was never reached**, so a section that dies halfway is indistinguishable
from a section that is shorter than you thought.

`require_script()` covers the version of this where a whole section's dependency
is missing. It does not cover a typo in the middle of one: GDScript has no
exception to catch, so the section cannot carry on past the bad line.

**But the run can count it, and now it does.** Godot 4.5's `Logger`
hears every error the engine reports. `_watch_script_errors()` adds a
`ScriptErrorCounter` before the first section, and `_report()` turns any SCRIPT
ERROR in the run into the failed check "the run raised no SCRIPT ERROR", with
the first few `file:line` locations. A `push_error()` that a check provokes on
purpose is not a script error and does not count. It took a second miss to
build: on 4 Oct a trade test still called `_adopt_refusal()` after that
function was deleted, the summary read green, and the state it left behind put
five more SCRIPT ERRORs into later sections. That batch's "0 failed" was not
true, and nothing said so.

The convention below still stands, because the counter says THAT a section
died and the convention says WHICH checks went with it:

- **Every section ends with a `print()` line summarising it.** That line is not
  decoration. It is the marker that says the function reached its end, and a
  section header in the output with no closing line under it is a section that
  died.
- **Read the output when you add a check, not just the total.** The total went
  *up* on the run that lost two checks, because the section before it had
  gained some.
- **`SCRIPT ERROR` in a green run is a failure**, whatever the last line says.

### Work that vanishes past an await is checked now too

`_test_await_does_not_lose_work()` reads every `await` in `enemies`,
`projectiles` and `pets` and fails if anything below it reaches **outside** the
node — `Combat.`, `Api.`, `CharacterData.`, a signal emit, an `add_child()`.

Losing a write to your own member when your node is freed is harmless; the node
took the member with it. Losing a kill report is the small-poison-slime loot bug.
See the measured table under "Never await on something about to be freed" for
why nothing appears in the log when it happens.

### The suite on the owner's PC, and GitHub's, green again (0.110.2)

The owner: "i need to run tests because my email was blowing up", then,
of his own run, "my test froze here" and the Google sign-in failures. The
whole suite was run here as GitHub runs it (no art/pack, a fresh import):
5,940 passed, 3 failed; on his PC, two more things went wrong. Now 5,943
passed, 0 failed, 58 skipped (the pack's).

- **"Froze" at FONT**: `_string_characters()` (testrunner_base.gd) kept
  every character of every string, one at a time, and the Big Field's
  scene has a tile line 687,399 characters long inside quotes - 68 s here,
  minutes on his PC. Now a line with nothing past ASCII is passed over and
  only characters past 127 are kept: 0.2 s, and a planted U+25CF is still
  caught.
- **Google sign-in failed on his PC alone**: the test put the real login
  screen in the tree, whose `_ready()` probes the server and resumes a
  remembered session - so on his PC the probe was in flight when the test
  pressed the button (`_request_in_flight`), and everything after failed.
  loginmenu.gd `talks_to_server` (true; the test sets it false before
  adding the screen) skips the probe, the resume and the reconnect poll. A
  suite must never be able to sign in as the owner either.
- **FAR ENEMIES SLEEP counted 257**: `_test_a_fall_wakes_you_by_the_chest()`
  freed its Endless run, but the run puts its swarm and floor wash beside
  itself (its parent), and the swarm's 256 stand-ins stayed in "enemies"
  for the rest of the suite. The test frees both now.
- **GM panel "its default size holds its tallest tab"** (629 authored, 646
  needed): the Swell's row (0.97.1) made the World tab the tallest, and the
  panel cannot open taller without reaching the menu bar. The effects
  grid's rows are a pixel apart (`v_separation` 1).
- **"Too many pixels for image" building the Healer's Run's meteors** (his
  run, in the 0.110.1 phone check): `_build_meteors()` resized the meteor
  art's `get_image()` in place, and in a headless run that is the
  texture's own image - every screen made doubled it (24 px, 48, 96...),
  until a long run passed Godot's limit. Now a copy, made once
  (`_big_rock`); the Stand's test makes the screen twice and holds the
  art's size (watched fail: 24 to 96).
- **GitHub's own page** shows its last run on 28 Oct (0.93.6); the emails
  were runs failing since 0.93.0. Whether later pushes ran is not visible
  without signing in.

### Godot's warnings don't reach the headless suite, so one is checked by text

GDScript warns on a parameter that is never read and asks for a leading
underscore — `_source_slot` means "deliberately unused". That warning comes from
the **editor** parsing the script. It does **not** surface through
`ResourceLoader.load()` in a headless run; that was proven by planting an unused
variable and unreachable code and watching the suite stay silent.

Which makes it the one regression class this suite is structurally blind to, and
precisely the class an editing pass creates: delete the last line that read a
parameter and it is now dead, with nothing headless to say so.

It happened here. Removing a write-only `_current_slot` tracker from
`itemtooltip.gd` left `source_slot` with no reader. The suite was green; the
warning appeared only when the project was next opened in the editor. The
docstring above it also still promised a guarantee the file no longer made.

`_test_no_unused_parameters()` closes it by matching Godot's own rule rather
than inventing one — a parameter not starting with `_` that never appears in its
body — so anything it flags is something the editor already complains about, and
underscoring satisfies both.

Two details that make it a real check rather than a decorative one:

- **Whole-word matching.** Without it a parameter named `slot` counts itself as
  used because the body says `slot_index`, and the check quietly stops checking.
  Sabotage-tested with exactly that case.
- **Known limit:** it reads single-line `func` declarations, so a signature
  wrapped across lines is skipped rather than guessed at. 2,394 signatures parse
  this way (0.7.4). A missed one still shows in the editor, as it always did.

### The editor's debugger lists GDScript warnings, and the game has none

The editor shows script warnings in the Debugger's Errors tab when the game
runs. There were 26 in game code on 1 October, found and cleared at once:

- **A static function called through an autoload** (`Api.clean_password()`,
  `Api.no_answer_text()`...) is `STATIC_CALLED_ON_INSTANCE`: `Api` is the
  autoload's instance. The UI calls them on the script instead -
  `const ApiScript := preload("res://src/systems/api.gd")`, the same shape as
  the `WebPage` preload - so a static helper stays static.
- A parameter or local named after something already there (`position` on a
  Control, `level` and `xp` on the player, `hidden`, `is_open`), a ternary
  mixing `null` with a typed value, and one integer division in a tool
  (`@warning_ignore("integer_division")`, because it is meant).

The headless suite cannot see these (see "Godot's warnings don't reach the
headless suite"), so the count was taken from Godot's own language server,
which reports exactly what the editor shows. `testrunner.gd` carried 73 of
its own, which showed only when the suite was run from the editor; they were
cleared in 0.66.0 the same ways (its static calls go through
`_SettingsCode`, `_CombatCode`, `_AreaRegistryCode` and `ApiForTests`).

**How to count them (container, 4.7):** copy the project, set every
`gdscript/warnings/<name>` the project leaves at 1 to 2 in the copy's
`project.godot` `[debug]` section (setting them from a script at run time
does not take), and load every `.gd` under `res://src` and `res://scene`
with `ResourceLoader.CACHE_MODE_IGNORE` from a `--script` SceneTree. Each
warning is then a `Parse Error ... (Warning treated as error.)` with its file
and line. 0 in game code and 0 in `testrunner.gd` as of 0.66.0.

### The suite passes on the PC as it does here (0.56.1)

19 Oct: the owner's run on Windows failed four checks that a Linux run
passed. Each was the PC being measured differently, and each hid a real
fault.

- **Options fits a 720-high window on Windows.** The Graphics API row is
  Windows' alone (`rows_hidden_on()`), so the 713 measured on Linux was 746
  on the PC - past the 720, and Options scrolled at Normal. Both columns
  are 4 apart now, not 6, and Options is drawn 702 tall: the right column
  598 of the 616, the password form beside it, and the email form growing
  the window to 709. **The suite measures it with the API row shown**,
  whatever system runs it. A desk with more than one screen adds the
  Monitor row (628, a 12-pixel scroll at 720 high); a driver hint adds
  more. Both are past what two columns at this width can hold.
- **A presence socket that never opens is given up on** after
  `CONNECT_SECONDS` (presence.gd, 10 s), then tried again after
  `RETRY_SECONDS` like any failure. Nothing gave up before: Linux refuses a
  closed port at once, Windows knocks again for about two seconds, and a
  server that takes the knock and never speaks kept the game "connecting"
  for ever. The check uses exactly that - a `TCPServer` that listens and is
  never read - so it waits the same on every system.
- **A shot freed before its dimming came logs nothing** (settings.gd
  `_dim_projectile_by_id()`). The dimming is deferred, and a shot that hit on
  the frame it was made was handed over freed: "Cannot convert argument 1
  from Object to Object", 19 times in a Linux run. The id is looked up when
  the call comes, and `instance_from_id()` is null for one already gone.
- `_test_text_size_and_font()`, `_test_other_players_are_drawn()`,
  `_test_a_phone_stays_cool_and_unburnt()`.
- **The other lines in a run's log are the suite's own.** The unknown items
  (`nosuchthing`), the refused server overrides, `save_data()` with no user,
  the bank's "HTTP 0 no answer" and `attach_remote_slots()`'s missing entry
  are each a check provoking it on purpose and reading the answer. The
  leaked RIDs at exit are the ObjectDB line below.

### The suite plays in a world of its own (0.57.1)

19 Oct, from the owner's lesson on test configuration: tests run in their
own world. The suite ran in the game's own user:// folder, so on the owner's
PC it read his options - with the text size at 1.3 and the Pixelify font in
options.cfg, nine of the GM panel's layout checks failed for nothing in the
code. And it wrote to those files; every value came back, but nothing proved
it would.

- **Before the first section the suite moves every file of the player's it
  could touch to one of its own** (testrunner.gd
  `_play_in_a_world_of_its_own()`): `Settings.path`, `Voice.path`,
  `Keybinds.path`, `PanelWindow.layout_path`, `ControlsPanel.seen_path`, and
  the login files `Api.SESSION_PATH`, `Api.DEVICES_PATH`,
  `Api.INSTALL_PATH` and the login screen's `remembered_path` (loginmenu.gd
  has no class_name, so it is set through the script). Each becomes
  `user://_suite_*.cfg`, is removed, and starts from the defaults. They
  were fixed names; they are `static var`s now, and nothing in the game
  changes them. The install id matters most: every login on the PC is
  bound to it, and a run that lost it would end them all.
- **What the game read at boot is put back too.** The autoloads start
  before the suite does, so a remembered login was already in memory - the
  owner's real token, which the login screen resumes when its checks open
  it - and a `server.cfg` could already have moved the address. The suite
  starts signed out (`Api.token`, `keep_signed_in`, the identity) at
  `DEFAULT_BASE_URL`, as on a machine that never ran the game.
- **And it is checked, not trusted** (`_check_the_players_files_untouched()`,
  the last section). The MD5 of every file in user:// that is not the
  suite's own (`_suite*`, `suite_*`, `test_*`; the logs folder left out) is
  taken at the start and compared at the end, and a file changed, removed
  or made fails the run by name. Its first run caught `install.cfg made` -
  the login files were not moved yet.
- **A new file in user://** needs a path the suite can move (a `static
  var`) and a line in `_play_in_a_world_of_its_own()`; the last section
  names it otherwise.
- The same rule as the API's suites and `ELUSION_DB` (test_isolation.py
  there checks every suite sets it first).

### GitHub's run green again (0.145.2)

The owner: "tests.yml is failing my email is being blown up says node.js 20
is depreciated". The Node.js 20 line was a warning in the same email; the
failure was the suite itself (step "Run the suite", exit 1), on every push
since 0.132.0 (#159) - nobody had run the whole suite since, only the
targeted sections. Run on a clean clone of the public repo (no art/pack, as
GitHub has it): 11 failures, all fixed, then 6,743 passed, 0 failed:
- **The GM panel was 379 wide, past its 370** - eight checks on its tabs.
  The panel takes its widest tab (`use_hidden_tabs_for_min_size`), and
  0.139.0's fifth lag-test toggle (Arena) made the Testing tab's `laggrid`
  323. `LAG_GAP` (3, was 6) between the toggles: 308.
- **The rain was placed without a reset** (waterarena.gd `_make_rain()`,
  0.144.0): `reset_physics_interpolation()` after its position, for the
  placed-nodes scan, though its interpolation is off.
- **Two checks that read the whole suite's leftovers as misses**: the
  damage-number pool counted after a second take (earlier sections leave
  spares, rightly handed out), and 0.145.1's "lifted, it aims nowhere"
  wanted null where an earlier section's monster was still near.
- **The Node.js 20 warning is tests.yml's** (`actions/cache@v4`,
  `actions/upload-artifact@v4`): `actions/cache@v5` and
  `actions/upload-artifact@v6` run on Node 24. That file is the owner's to
  edit; the steps were given to him.

**Before a ship that touches a window or a test, run the whole suite once on
a clean clone** (`git clone` the public repo, `--import`, then the suite):
the targeted runs passed while this went red for thirteen versions.

### The editor's warnings, cleared (the same 0.184.0)

The owner's Output panel on opening the editor: ten "GDScript::reload"
warnings - integer division, "RangeRing" with a global class's name four
times, healaura.gd's `scale` and `reached` shadowing and two ternaries of
different types, and a variable called `load`. **A headless run never
prints the editor's warnings**, and the suite's shadow checks did not see
these kinds, so they were listed from Godot's own language server: the
editor started headless with `--lsp-port`, every script under src/ sent to
it (textDocument/didOpen) and its diagnostics read back (scratchpad
lspwarn.py). 100 in all; the 26 outside the suite's own scripts are gone:
- the four `const RangeRing := preload(...)` lines removed (axebarrier,
  chainlightning, chargedground, circlelasers) - RangeRing is a global class;
  clothrun.gd's `Party` (clothparty.gd, not the global Party) is
  `ClothParty`;
- healaura.gd: `heal_each(max_hp, times)`, `reach_the_party(me, covered)`,
  the gold material set by an `if` (a ShaderMaterial or a CanvasItemMaterial
  in one ternary);
- renamed locals: healthtab.gd `load_now`; crownfallrun.gd `spark`,
  `rime_gap`, `pick`, and an unused `taken` gone; pinballrun.gd
  `flipper_len`, `streak`, `shots_tried`, `floor_plane`; pinballscreen.gd
  `look_style`; arenabench.gd `land_name`;
- divisions meant whole marked `@warning_ignore("integer_division")`
  (meshring.gd, the pinball panel's rows) or written so (crownfall's
  `parts.size() * 2 > PARTS_MOST`, the same test; pinball's `floori(n /
  1000.0)`); pinball's shadow setting cast to its enum.
Nothing plays differently. 74 are left in the suite's own scripts (they
show only when the suite is opened).

