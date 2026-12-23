# Guide: release and art

Covers version numbers, exports, web deploy, game data export, art licences, deleting art.
Search this file for a heading; do not read it whole.

<!-- The sections below are moved word for word from CLAUDE.md (0.194.5). -->

### Adding an art folder is a licensing decision, and the suite treats it as one

`_test_art_folders_are_licensed()` holds a hardcoded map of every top-level
folder under `art/` and `assets/` to an owner — `elusion`, `clockwork-raven`, or
`unconfirmed` — and fails when a folder exists that nobody has classified, or
when a classified folder has disappeared. `art/pack` is exempt from the second
half, because it is the private submodule and legitimately absent from any clone
without access to it.

**It exists because this has gone wrong twice, both times the same way.**

`LICENSE` used to claim that "all original artwork, music, and paid/commissioned
assets in this repository are the exclusive property of Robert Ashley Clear."
That was **true when it was written** — one artist, commissioned, rights
assigned. It became false the day the Clockwork Raven pack arrived, and nothing
went back to reread it. Adding art does not feel like touching licensing, so
nobody does, and the sentence quietly grew to cover another artist's copyright.

The second instance was found while fixing the first: `art/thirdparty/` held
tilesets `split_art.ps1` itself calls "of unconfirmed origin", and the catch-all
in `assetlicense.md` — everything under `/art` except the item art — was
claiming them.

**That folder is gone now, and this paragraph spent a while saying otherwise.**
It read: *"One of those files, `houses read to use.png`, **is drawn by**
`scene/walls/shop.tscn`, **so it ships**"* — present tense, and by then neither
file existed. The picture was reachable only from `shop.tscn`, and `shop.tscn`
was the OLD shop, which nothing instanced by path or by uid. The shop the game
actually builds is `scene/walls/shophouse.tscn`, on `art/shophouses/`. So it was
a file kept alive by a scene that nothing could reach, and both were deleted.

Which is the whole lesson in miniature, twice over. Art gets replaced by editing
the scenes that use it; a scene that stops being used stops being edited, so it
keeps its old references for ever and keeps the files behind them alive with it.
And then the note explaining that is written in the present tense and outlives
the thing it describes. **A comment cannot fail** — and this one was a licensing
claim, which is the most expensive kind in this repository to leave wrong.

A licence file is a claim about a *set of files*, and the set changes without the
claim changing. Pinning it to names means the next new source of art fails a test
run instead of being noticed by a stranger reading the repo.

Deliberately a hardcoded list rather than parsed out of `assetlicense.md`: a
parser would keep passing while the prose rotted around it. Somebody has to type
the folder name in two places and think once.

**A folder with no art in it does not count, and that is a correctness rule
rather than a convenience.** Git cannot represent an empty directory, so a folder
left behind on one machine after its files moved elsewhere exists for that
developer and for nobody who clones — and counting it would make the check FAIL
locally and PASS in CI on the same commit. That is the one kind of failure that
teaches people to ignore a suite.

It was found the honest way: the check's first version went red on the author's
machine and green in a clean clone. `split_art.ps1` had moved the purchased art
into `art/pack/` and left seven empty folders behind — `amulets`, `armour`,
`consumables`, `currency`, `icons`, `lootbag`, `weapons`. They are safe to delete
and git will never notice either way. An empty folder is also not a licensing
risk, which is the check's actual subject: nobody can misattribute art that is
not there.

### A public clone has no art/pack, and the suite says so instead of failing

`art/pack/` is a private submodule of purchased Clockwork Raven art. A clone of
the **public** repo cannot have it — by design and by licence. Measured with the
pack removed, the suite used to report **16 failures**, and every one was the
licence boundary working correctly.

Two different problems were hiding in that number, and they needed opposite fixes.

**One was a real defect.** `kingdomboard.gd` did

```gdscript
const GOLD_ICON := preload("res://art/pack/currency/goldpile.png")
```

`preload()` resolves at **compile time**, so without the pack that script did not
compile. Not "the board lost its coin icons" — `KingdomBoard` did not exist. One
missing decoration took out a whole screen. Now the paths are constants and the
textures `load()` lazily at the call site, with `_header_icon()` returning a
full-width empty box on null so the columns still line up under their headings.
The reasons the original comment gave for `preload` were all correct; the
compile-time coupling was the part nobody had priced.

**The rest genuinely cannot be known without the art**, so they skip.
`check_needs_pack()` reports those as skips and lists them with a reason. Crucially
it stays a real check on any machine that *has* the pack, so a renamed icon still
fails loudly for the people who can see it — a skip that could hide a defect from
the author would be worse than a confusing report.

| pack | result | exit |
|---|---|---|
| present | 7,978 passed, 0 failed, 1 skipped | 0 |
| absent | 7,968 passed, 0 failed, 11 skipped | **0** |

The exit code is the point: `run_tests.ps1` gates a commit on it, and CI gates a
merge on it, so a public clone passes rather than looking abandoned.

**Ten checks need the art, and only those** (after 0.194.5): a picture that is
there, its size, its pixels. An ITEM is not one - every item loads in a clone
with no picture ("An item without its picture is still an item") - so a test
may put any real item in a bag, a trade or a chest, and asks for no stand-in.

**A skip that is not needed fails.** Until 0.194.5 a clone had 11 of the 230
items, so prices, recipes, the shop's stock and gear bonuses were marked as
needing the art too, and the tests that fill a bag registered stand-in items.
The fix made all of that untrue and nothing said so: GitHub went on skipping
46 checks it could run, the prices the server pays by among them. So
`check_needs_pack()` in a clone now FAILS a check that is true without the
art ("NEEDS NO ART"). Make it a `check()`; or, when it is true only because
there was nothing to look at, count what it looked at, as the shared-picture
and touch pad ones do. The PC has the pack and cannot see this: **run the
suite once without `art/pack` before a ship that adds or changes one.**

### Deleting art a TileSet still uses degrades the scene instead of erroring

`.godot/` is gitignored, so anything inside it exists on the machine that built
it and in no clone, ever. `_test_no_import_cache_references()` fails on any
`.tscn` or `.tres` naming a path under `res://.godot/`.

**Nobody types such a path — Godot writes it for you.** Delete a texture a
TileSet is still painted with and Godot does not refuse and does not warn. It
*degrades* the reference. This:

```
[ext_resource type="Texture2D" uid="uid://cee7dyl4prmn0" path="res://art/tiles/c92.png" id="4_e1pj8"]
```

becomes, on the next save:

```
[sub_resource type="CompressedTexture2D" id="CompressedTexture2D_8xafn"]
load_path = "res://.godot/imported/c92.png-1dc1c53689dab26c05060ecf286a8bcc.ctex"
```

which keeps drawing from the baked copy until the cache is cleaned, then stops.
That is exactly what happened when `c92.png` was deleted: **112 cells in the
`ground` layer of `elusion.tscn` lost their texture**, and the only trace was one
line ninety lines into an 85KB scene file. The `.ctex` was already cleaned by the
time it was found; only the `.md5` remained.

**How to count usage properly, because it was got wrong twice here.**

One texture can back MORE THAN ONE atlas source, in DIFFERENT TileSets, at
DIFFERENT source ids. `c92.png` backs two:

| atlas source | TileSet | source id | painted cells |
|---|---|---|---|
| `TileSetAtlasSource_hv532` | `TileSet_xyqp5` (water) | 2 | 0 |
| `TileSetAtlasSource_urc6g` | `TileSet_mtdc6` (ground) | 15 | **112** |

Checking only the first one says the file is unused. It is not.

Two separate traps, both hit:

- The `N:M/0 = 0` lines in an atlas block are tile **definitions** — which
  regions of the sheet are carved into tiles. They are not placements. Painted
  cells live in `tile_map_data`, a base64 `PackedByteArray` of 12-byte records
  (`int16` x, y, source_id, atlas x, y, alt) after a 2-byte header. Decode the
  bytes.
- Source ids are **per TileSet**. `ground`'s source 2 and `water`'s source 2 are
  unrelated atlases. Resolve each layer's `tile_set` first, then map its ids.

So the honest procedure before deleting any texture: find every
`TileSetAtlasSource` whose `texture` resolves to it, note which TileSet holds
each and at which id, then decode every layer's `tile_map_data` and count cells
against those ids. Anything less answers a different question.

This is also why a plain orphan sweep cannot settle it: searching scene text for
`c92.png` finds the `ext_resource` and calls the file used, which is true but
says nothing about whether a single tile is placed.

A text check on purpose. A runtime check passes on the machine whose cache still
holds the file — which is the one machine where the bug is invisible.

**The general lesson, since this came out of a batch of renames and deletions:**
renaming inside Godot is safe, because Godot rewrites every reference. Deleting
is safe only for a file nothing uses, and Godot will not tell you which is which.
Check first — an unreferenced file is free to delete, a referenced one takes the
scene with it, quietly.

### "Is this tile art used?" is a command, not a judgement call

```
.\atlasaudit.ps1
```

`src/tools/atlasaudit.gd` prints painted cell counts per texture across every
scene. It reads and prints; it writes nothing.

**It exists because that question was answered wrong three times about one file.**
`c92.png` looked unused and was deleted. Then: "13 tiles are painted from it" —
wrong, those were tile *definitions* in the atlas. Then "nothing is painted from
it, deleting was correct" — also wrong, from finding its atlas in the water
TileSet, counting zero and stopping. The truth was **112 cells in the ground
layer**, through a *second* atlas source in a different TileSet.

Three traps, and a filename grep walks into all of them:

- Tile **definitions** (`N:M/0 = 0` lines) are which rectangles of the sheet are
  carved into tiles. They are not placements.
- One texture can back **several atlas sources**, in different TileSets.
- Source ids are **per TileSet** — `ground`'s source 2 and `water`'s source 2 are
  unrelated atlases.

So the tool asks Godot rather than parsing text. `PackedScene.get_state()` reads
node types and properties **without instantiating** (reading `elusion.tscn`
should not build the world), and `TileSet.get_source(id)` returns the real
`TileSetAtlasSource` and its real texture, so the id-to-texture mapping is the
engine's own. Only `tile_map_data` is hand-decoded, because there is no API for
it: a 2-byte header then 12 bytes per cell, with the source id at offset 4. A
floor kept once (the Big Field's, 0.176.2, groundchunks.gd) holds its cells in
`metadata/chunk_cells` instead, in the same bytes, and the audit counts both.

That choice paid immediately — a text-parsing version of the same audit reported
zero painted cells for `barrels.png`, `redflower.png` and `bush.png`. All three
have four.

**Its output has one honest limit, printed at the bottom of every run.** "Not
painted anywhere" means no tile is placed from that texture in any TileSet. It
does *not* mean the file is unused — the same texture can be a `Sprite2D`, an
animation frame, a button icon or a shader parameter. The tool answers one
question well. Deleting on it alone is how art disappears.

Which is why it prints a **second** report: reachability. That one walks
`ResourceLoader.get_dependencies()` transitively from every scene and resource,
plus literal `res://art...` strings in scripts, and lists art nothing reaches at
all. *That* is the list you can delete from.

**A filename is not a file, and this is the case that proves it.** Two folders
can hold the same name, so searching scene text for `bushmagevines.png` finds
the copy that is used and clears the copy that is not:

| file | uid | used by |
|---|---|---|
| `art/enemy/bushmagevines.png` | `dxgqyacytahx1` | 8 vine scenes |
| `art/tiles/bushmagevines.png` | `1tkm12y77aw4` | **nothing** |
| `art/maincharacter/smalltankring.png` | `cl86sjmxy2fsc` | `tank.tscn` |
| `art/tiles/smalltankring.png` | `d34clhu42p5x4` | **nothing** |

Byte-identical pairs, left behind when the art folders were reorganised. A
filename sweep called all four used; the dependency graph separates them by
path. Both `art/tiles/` copies are safe to delete.

Its own blind spot, also printed: a path assembled at runtime,
`load("res://art/images/hotbar%d.png" % i)`. Nothing in this project does that —
checked — but if that changes, the files behind it will look deletable here and
will not be.

**The reachability report splits `art/pack/` out, and that split is the whole
difference between a useful report and a harmful one.**

`art/pack/` is a purchased library, not project art. 646 files came in the
Clockwork Raven pack and the game places 134. The other ~512 being unreferenced
is not a finding — it is what buying an asset pack looks like, and they sit in a
private submodule where keeping them costs nothing.

The first version of this report did not distinguish them. It printed one list of
218 files under the heading *"safe to delete"*, and roughly 200 of those were art
that had been paid for. Every individual line was true — Godot genuinely does not
reach them — and the report was still wrong, because **a true statement filed
under the wrong heading is advice.** There would have been no reason to doubt it.

So the rule for anything in this project that reports findings: the categories
carry as much weight as the measurements, and they need checking just as hard. A
number that is correct and a heading that is wrong reads exactly like a number
that is correct.

### The download leaves out Claude's pictures (0.108.1)

The owner: "anything we can make even faster in elusion?". 0.108.0's
browser build was 19.2 MB of data (index.pck) beside 39.5 MB of engine
(index.wasm), and 7.8 MB of the data was `Claude outputs/` - 133 preview
pictures and three test sounds from Claude's sessions, used by nothing.
Git ignores that folder; an export does not: `export_filter="all_resources"`
takes every file in the project that no filter leaves out. Both presets'
`exclude_filter` now name `Claude outputs/*`, and on the owner's PC the
folder holds a `.gdignore`, so the editor no longer imports it either.

- **What it saves** (gzip, as Caddy's `encode` sends it): a first visit
  was 26.2 MB - the wasm 10.3, the pck 15.9, its pictures barely
  compressing - and is about 18.5. Every ship changes the pck, so every
  player downloads it again after an update: 15.9 MB, now about 8.2.
- **Proved** by exporting a pack in the sandbox with a picture in the
  folder: left out with the filter, stored without it.
- `_test_the_browser_build()` fails on any preset whose filter does not
  name the folder (watched fail, naming the Windows preset). **A new
  working folder in the project goes in the filter too**, or gets a
  `.gdignore`.
- **Not done**: the engine is about 10 MB of the download; a custom
  engine build without 3D could roughly halve it - a big job, the owner's
  call.

### The version: MAJOR.MINOR.PATCH, and who moves it

6 Oct, the owner on numbering releases. The game's version is
`Api.DISPLAY_VERSION` in `src/systems/api.gd` and nowhere else - it was there
from the first build as "0.1.0" and never shown. `GameConstants.game_version()`
and `version_text()` read it, the login screen shows it in its bottom-right
corner and the Menu dropdown at its foot, and the Windows export's file and
product versions are it with `.0` after (Windows wants four numbers).
`_test_the_game_says_its_version` fails when they disagree.

- **0.x until launch; 1.0.0 is launch.** MINOR for a new chunk of the game,
  PATCH for fixes and balance. Counted from what had shipped: 0.1 the
  single-player run, 0.2 accounts and the server owning saves, 0.3 trading,
  guilds and chat, 0.4 the browser (4 Oct), 0.5 seeing each other (6 Oct).
  0.5.1 is the dots drawn instead of letters, 0.6.0 the trade switch and
  the hold on fresh finds, 0.6.1 the owner-only item grant and the wider
  loot bag reach, 0.7.0 shared monsters, 0.7.1 no debug keys (the owner panel
  does their work, the performance readout included), 0.7.2 enemies see and
  shoot a player pressed against a wall, 0.7.3 Escape closes every window, 0.7.4
  Move Players: a list of who is online, its own name box, Go to beside them,
  0.7.5 Give item to a player and the Save history (rollback), 0.7.6 window
  mode (exclusive fullscreen), the monitor picker, where the window was, and
  Match screen, 0.8.0 text size, five style fonts and keys you can change,
  0.9.0 the kill record (Social > Kills, or K), 0.10.0 the server's books on
  every fight (it watches; nothing in play changes), 0.11.0 armour resists an
  element, 0.11.1 the Credits window (Options > Credits), 0.11.2 each time shown
  at the offset in force when it happened (a browser), and the calendar tested,
  0.11.3 the Credits' Support tab sends a name through the PayPal note,
  0.11.4 and asks for nothing but the hot cocoa, 0.11.5 the Electric Sprite
  pet's orb reaches what it is aimed at, 0.11.6 the seven bosses are Crowned
  Beholders by name, 0.11.7 beating the Crowned opens a teleporter home to
  town, and a pet's tooltip says a right-click summons it, 0.11.8 the GM
  panel's Server tab can make old versions update, 0.11.9 the mythic weapons
  hit 1.4 times ember and the Double Axe spins up when left, 0.12.0 the
  Meteorite lands twice as wide and leaves a burning crater, and Dynamite
  chains, 0.13.0 a Dynamite blast leaves its scorch smouldering, 0.14.0
  Dynamite blasts as wide as a meteor, throws faster with the ring lit and
  bundles every fifth throw, the Double Axe whirls wider and its cuts bleed,
  and the Meteorite falls in a fire vortex, 0.15.0 the town's portal leads
  to the Big Field and its ladder down to the Field, 0.15.1 an arrival
  portal closes as you walk away from it, 0.16.0 a monster with no death of
  its own flashes white and breaks into pixels when it dies, 0.17.0 the
  Meteorite's fire vortex pulls monsters in before the stone lands, 0.17.1
  one meteor in ten does, 0.17.2 one in a hundred, 0.18.0 every mythic has a
  10% roll and a 1% one (the Double Axe wide or bloody, Dynamite three
  sticks or five), 0.18.1 the owner panel can make every one the 1%, 0.18.2
  and every one the 10%.
- **Raise it with every delivered change to the game**, in the same batch:
  the PATCH for a fix, the MINOR (PATCH back to 0) for a feature. Both
  `DISPLAY_VERSION` and export_presets.cfg - and read export_presets.cfg off
  the PC first: the editor rewrites it when it exports, so a copy from here is
  stale.
- **The website is not versioned with the game.** The owner, at 0.16.0: "do
  not update website with 0.16.0 we should have one for the game and one for
  the website". A game release is the game's commit; a website change is its
  own commit with its own message, and does not add the game's version to the
  site unless the owner asks for it.
- **And close Godot before export_presets.cfg is replaced.** The editor holds
  the presets in memory from when it opened and writes them back on every
  export. On 7 Oct the 0.10.0 web export wrote a copy from before 0.7.2:
  file version 0.7.1.0 and no `include_filter`, so that build went out
  without the fonts' OFL.txt. `_test_the_game_says_its_version` and "every
  licence text goes out in every export" both catch it - on the PC, where
  the file is.
- **Not `Api.BUILD`.** That counter tells the server which games are too old
  to talk to it, and moves only when the game and the API must change
  together. The version is for people and moves every release.

### The browser build

**Export:** Project > Export > **Web** (`export_presets.cfg`). The preset builds
without threads, uses Elusion's own loader (`web/shell.html`), has no service
worker, leaves `src/tools/` and `scene/tests/` out, and writes to `builds/web/`.
`builds/` is gitignored and must stay that way: an export contains the private
art pack. The site serves those files to players; git must never hold them.

**Try it at home:** start Flask, then `python web/serve.py` and open
`http://localhost:8060`. It serves the export and passes `/api/` to the API, as
the real site does. The Caddy and nginx blocks for the real site, both tested
against this export in the sandbox, are in the API repo's `DEPLOY.md`.

**One address.** A browser build calls the address it was loaded from
(`WebPage.origin()`, step 0 of `Api._resolve_base_url()`). The API sends no
cross-site headers, so the browser refuses any other address. Measured: a page on
:8061 calling :5000 had every request blocked. So the site serves the game and
`/api/` from one host.

**No threads, so nothing loads ahead.** In a no-threads build,
`load_threaded_request()` does the whole load inside the call. Asking for the town
as the login screen opened held that screen 2.2 s longer: the box appeared at
4.35 s instead of 2.1-2.25 s. `AreaRegistry.loads_in_background()` is false when
the build has the `nothreads` feature, and then `prefetch()` asks for nothing.

The town loads when a character is picked, under "Loading the world...".
Character select waits **two** frames before that load, because the first one
resumes inside the click's own frame, before it is drawn. With one frame, the
label never reached the screen in Chromium. A thread-support export was tried and
dropped: it took 40 s from the pick to the town in the same browser, and it needs
isolation headers.

**A closing tab still saves.** A hidden page draws no frames, and
HTTPRequest starts its fetch on the next frame. So a save queued as a tab closed
was lost, as was a push that was still in flight. `CharacterData._on_page_leaving()`
runs on visibilitychange and pagehide (`WebPage.watch_leaving()`). It sends every
section the server has not confirmed as a keepalive fetch, which the browser
finishes after the page is gone (`Api.send_before_leaving()`,
`ServerStorage.requests_before_leaving()`).

- The browser holds at most 64 KB of keepalive in flight, and the explored map
  can fill that alone. So the save goes last and without the map. `/api/save`
  keeps a map the body does not mention.
- Measured: a potion moved, then the tab closed 0.2 s later, and the server had
  it. With the watch removed, the server kept the old bag.
- A hidden tab saved within 0.5 s, against a 2 s debounce.

**An export lists every `.tres` as `.tres.remap`.** `ItemRegistry` walked
`data/items/` with DirAccess looking for `.tres`, so **every exported build ran
with an empty registry**. That included a Windows export: no item could be named,
drawn or validated. It was found in the browser ("ItemRegistry not populated
yet" at every login). It now uses `ResourceLoader.list_directory()`, and the
suite fails if anything that ships walks `res://` with DirAccess.

**An arrival draws the right map from its first frame.** The class cameras run
on the physics clock, so an area's first frame was often drawn before the first
tick, with no camera: the map from its corner, unzoomed. This was measured on the
desktop too: canvas origin (0, 0) on the first frame of each arrival. Now
`Player.snap_camera()` runs:

- in `_ready()`
- in `AreaRegistry.place_player()`, after `reset_physics_interpolation()`
- at the field's arrival portal
- in the teleporter

A frame with no scene in it yet is black, not grey. The black is set at runtime by
`AreaRegistry`, not in project.godot; see "Grey in the gaps, black past the map".

**A proxy's 502 or 504 is the server not answering.** In a browser the game
reaches the API through the site, so with app.py down the page still gets an
HTTP answer from the proxy. `Api._read_answer()` took any HTTP status as proof
the server was up, so on day 1, with the API stopped, the login screen said
"Connected to the Elusion server." and a login showed serve.py's own text
("The API at http://127.0.0.1:5000 did not answer: <urlopen error ...>"). A 502
or 504 is now status 0 and offline, the same as no answer at all; app.py never
sends either, and its 503 (maintenance) is still an answer.
`_test_a_gateway_saying_no_answer_is_no_answer` hands `_read_answer()` each
status with no network.

**The login screen asks without a login.** Its five-second probe asked
`/api/auth/session`, which answers 401 to nobody signed in, and opening the
game with nothing remembered asked it once more. In a browser every 401 is a
red "Failed to load resource" line in the console, twelve a minute. Both ask
`/api/status` now (the opening reuses the answer `refresh_build_info()` already
has). `_test_the_login_screen_asks_without_a_login`.

**In a browser, Options hides window size, V-Sync, the renderer, the graphics
API and the monitor picker, and greys out exclusive fullscreen.** The browser owns the window and paces the frames, and Compatibility is
the only renderer there. The readout says "paced by the browser". The login
screen has no Exit, since a page cannot close its own tab.

**Measured** in headless Chromium through Caddy and nginx, with SwiftShader
software GL (a real GPU draws much faster):

- The export is 46.2 MB, or 15.7 MB with gzip, since the emoji font ships at
  chat size (see "Speed on day 1"); it was 51.8 MB and 21.4 MB, and on 40 Mbps
  the login screen was up at 7.3 s at that size.
- From picking the warrior to standing in the town takes 3.2-3.5 s.
- A return visit gets 304s and downloads nothing.
- After an upload, the next visit runs the new build.

**Pictures in chat.** In a browser Godot's FileDialog shows the engine's virtual
disk, a folder of nothing. There, + asks the page's own file picker
(`WebPage.pick_file()`), writes the file to `/tmp` in the page's memory and
attaches it as a dropped one. Dropping a file on the game works as it is. A page
gets text from the clipboard, never a picture, so the chat box there says
"drop a picture" rather than "Ctrl+V".

Tested in Chromium:

- + opened the picker, and the chosen file arrived byte for byte.
- A dropped picture was attached, sent through `/api/`, and drawn in chat.
- **Remember me survives a reload**: `user://` lives in the browser's
  IndexedDB.
- **The tab keeps the game's name.** The engine renames it after the project
  ("ElusionRPG") as it starts, and the loader puts "Elusion RPG" back.

**A ticked box under the pointer** was found in the browser, and it is true on
the desktop too. The theme had no `hover_pressed` button style, so a toggled
button under the mouse fell back to the engine's own: no border, the text pushed
right, and "Remember me" read "Remember m". `Button/styles/hover_pressed` is the
pressed style now, with its font colour.

`_test_the_browser_build` holds every wire a desktop run can see.

**Still open:**

- The tab icon is Godot's, because the project sets no `config/icon`.
- Audio in the browser is untested. The teleport is the only sound so far.

### The Windows build

**Export:** Project > Export > **Windows** (day 1: "we need that pc export"; the
project only had the Web preset). It writes one file,
`builds/windows/ElusionRPG.exe`, with the game packed inside it (`embed_pck`).
It is 64-bit, named Elusion RPG by Elusion Studios, and leaves `src/tools/` and
`scene/tests/` out like the Web preset. Its version, 0.1.0.0, follows
`Api.DISPLAY_VERSION`; bump both together, or `_test_the_windows_build` fails.
Godot's export templates must be installed once (Editor > Manage Export
Templates > Download). Godot 4.6 writes the name and version into the .exe
itself, without rcedit.

**Which server it talks to.** A desktop build has no page address, so
`Api._resolve_base_url()` tries `--server=`, then `ELUSION_SERVER`, then
`user://server.cfg`, then falls back to `http://127.0.0.1:5000`. Until the
server moves, the .exe only finds one on a PC running the API. When it moves,
point `DEFAULT_BASE_URL` at the real address before exporting. Since 0.44.0
an override must be `https://`, or `http://` to this computer only
(`is_this_computer()`); any other `http://` is ignored, with a `[BOOT]` line.

Measured in the sandbox: a 113 MB .exe, 104.6 MB of it the engine. Booted from
its own pack, it loaded every item (146 of 146) and every area, and nothing from
`src/tools/` or `scene/tests/` was stored.

### Old versions must update, from the Server tab (0.11.8)

The owner, 8 Oct: "how to raise client build". The server has had the gate
since the build header went in - `POST /api/server/minbuild`, owner only,
`min_client_build` on `/api/status` - and nothing in the game could set it,
so the answer was a request carrying his token by hand.

- **GM panel > Server, under WHO MAY LOG IN: "Old versions must update"**
  (`ownerpanel.gd` `_on_minbuild_toggled`). On asks for `Api.BUILD`, the
  build of the game the owner is holding; off asks for 0. Never a typed
  number: the server already refuses a minimum newer than any game it knows,
  and this makes the switch unable to lock out the person throwing it.
- It shows the server's minimum when the panel opens (`_refresh_minbuild`,
  with PvP and trading), and a line under it says where it stands. A refusal
  puts it back. The server logs who set it (staff log, "minbuild").
- **When to throw it:** after a version with a new `Api.BUILD` is out on the
  web and the download. Build 4 is every 0.11.x game; anything before 0.11.0
  is build 3 and cannot read the resist ids the server now rolls.
- **A word-wrapped label in a hidden tab measures as a column of letters.**
  Adding the switch made the GM panel 22 px taller on Account and Testing than
  on Server ("the window is the same height on every tab" failed: 642, 642,
  620). The Server tab is the shortest when it shows (172 px) and measured 424
  while hidden: `maintenancestatus` wrapped with `AUTOWRAP_WORD_SMART`, which
  may break inside a word, and a tab never shown has width 0, so "Server is
  OPEN" stood fourteen lines tall in the hidden-tab minimum. It wraps at words
  now (`AUTOWRAP_WORD`): three lines while hidden, and the tabs measure 620 on
  all three. The new status line does not wrap at all.
- `_test_old_versions_must_update`.

### The game data has one way out: `.\export_gamedata.ps1` (after 0.194.5)

The owner asked for a read-only audit of the layered workarounds in the repo,
and picked this one first. The server pays loot, XP and prices out of
`data/gamedata.json`, and the exporter that writes it was an `EditorScript`:
it ran from an open Godot editor and nowhere else. So a release made without
one typed its numbers into the JSON by hand (0.118.0, 0.181.0, 0.185.0, 0.186.0
at least), and checks were added beside each to catch the typing.

- **The cause was one line.** Nothing in the exporter used the editor.
  `exportgamedata.gd` is a plain script now: `build()` works everything out and
  writes nothing, `run()` says what changed and writes. The first run matched
  the hand-edited file letter for letter but for its time.
- **One command**, from the game folder: `.\export_gamedata.ps1`. It writes the
  game's file and the API's copy (`-ApiRepo` for another folder), lists each
  change ("items / ironsword / value: 400 -> 420"), writes nothing when nothing
  changed, and refuses, exit 1, when the validation finds an error. A few
  seconds; Godot open or closed; no art pack needed. Ctrl+Shift+X in the
  editor no longer does it, on purpose: two ways is how the last one began.
- **One check for the whole file**: `_test_gamedata_is_what_the_exporter_writes()`
  (testrunner_15) builds it again and compares every value, so a hand edit, or
  an export forgotten, fails by name - on GitHub too. The older checks of
  parts of the file stay for now.
- **`tools\find_godot.ps1`** finds the engine for it. `run_tests.ps1`,
  `atlasaudit.ps1` and `deploy_web.ps1` still carry their own copies of that
  search.
- Nothing a player sees changed, so no version: only comments moved in
  `baseenemy.gd` and `bushmage.gd`.

### The web deploy sends only what changed (after 0.168.1)

The owner, at midnight, his upload at 40 KB/s: "index wasm is taking way
too long we need to speed it up". tools\deploy_web.ps1 sent the whole build
every time - the 38 MB engine too, whose bytes change only with Godot - and
one dropped line (scp's "Connection reset", exit 255) threw it all away.
Its step 3 (ONLY WHAT CHANGED) now:

- asks the server for the sha256 of every live file
  (`sha256sum -- *` in /srv/elusion-web) and copies the matching ones
  across on the server; only the rest go up, usually index.pck and
  index.html;
- compresses what goes up (`scp -C`) and sends again on a dropped line,
  `$UPLOAD_TRIES` (3) times;
- sends SHA256SUMS with them, and the server checks every file of the new
  folder against it (`sha256sum -c`) before the swap - a file copied wrong
  or cut short stops the deploy, the live build untouched;
- `-Full` sends everything, as before (and a build with folders in it).

The server's side was tried in the sandbox (no PowerShell there): the
listing parsed, matching files copied, a cut-short index.pck refused, no
live folder meaning everything is sent.

