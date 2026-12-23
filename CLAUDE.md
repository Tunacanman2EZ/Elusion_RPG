# Working on Elusion RPG

A top-down 2.5D action RPG in Godot 4.7 / GDScript, with a Flask API in a
separate repository. These rules are for any AI working here, in any editor.

The full record of what this project learned is in `docs/guide/`. It is over a
megabyte: **search it, never read it whole.** The table at the end says where
to look. A code comment that says `CLAUDE.md, "Some heading"` means the section
of that name in `docs/guide/`.

## 1. Working with the owner

- He designs, directs and plays the game; the AI writes the code. Use plain
  words and short replies, with at most one question in each.
- Plan first. Build after he says yes. Work in small steps.
- Explain each piece so he can explain it back. Be honest, not flattering.
- **He commits and pushes. An AI never does.**
- Work lean: run the tests that cover the change, once. Ask before a full suite,
  unless the release is risky.
- The same approach failed twice? Stop. Say what you tried, what happened and
  what is unclear.

## 2. Before you change anything

1. **Re-read the file right before you edit it**, and before you report a bug
   in it. Old copies have silently undone finished work here more than once.
2. Search `docs/guide/` for the system you are touching.
3. Find every place that calls what you are changing. Search; never guess that
   a function, signal or file exists.
4. Follow the data from where it starts to where it ends, including what runs
   after your code.
5. List what you are assuming, and check each one.
6. Say the root cause in one sentence. If you can't, keep looking.

After an edit, compare the result with the version before it. Every changed
line must be yours. One you don't recognise is the owner's work: put it back.
Line numbers move after an edit, so look them up again before quoting them.

## 3. Saying what is true

- Mark each claim as **checked** (you ran it), **read** (you saw it in the
  code) or **a guess**. Only fix what is checked or read.
- The code beats its comments, the docs and your memory. When two sources
  disagree, quote both and say which one is wrong.
- Started is not finished. A command that ran without an error has not proved
  the behaviour is right: check the result itself.
- Fixed two cases out of three? Say so.
- Read the whole error before trying again.
- The owner's knowledge of his game is evidence too. When a tool surprises you,
  suspect the tool as well.

## 4. Making the change

- Fix the cause, not the symptom, in the file where the bug lives.
- One logical change at a time. Tidying up is a separate change.
- Match the style around it. Tabs only in GDScript.
- Finish it or say plainly that it is unfinished. No hidden placeholders.
- Connect new code to what uses it in the same change.
- Spot a good next step? Mention it; don't build it.
- **Don't delete code just because nothing calls it.** Some is unused on
  purpose. Check "Things that look wrong but are deliberate" in
  `docs/guide/conventions.md`, then ask.
- Comments say why, or warn about a trap. They never repeat the code.
- Never change `.github/workflows/tests.yml` or `[threading]` in the project
  settings.

## 5. Tests

- For a bug, write the test first and **see it fail**, then fix the bug. A
  check nobody has seen fail is not a check.
- Never delete, skip or loosen a test to make it pass, unless the owner says so.
- Game: `.\run_tests.ps1` from this folder. It always runs the whole suite, so
  ask first. Read `test_results.txt` afterwards for failures.
- API: `.\venv\Scripts\python.exe test_api.py` from the API's own folder. Each
  other `test_*.py` there runs the same way. Never test against the live server.
- Don't run the game's suite while a local API is running.
- A new test goes in the highest-numbered `src/tools/testrunner_*.gd` and is
  registered in `testrunner.gd`. Shared helpers go in `testrunner_base.gd`.
- The suite checks agreement and arithmetic. Movement, collisions and looks
  still need the game running; show the owner a picture of anything visual.
- After a build, confirm that the change is really in it.

## 6. Traps that bite everywhere

- **JSON numbers arrive as floats.** Turn whole numbers back with
  `ServerStorage._int()` or `Combat._int()`.
- **A freed object fails before your guard runs.** After every `await`, check
  `is_instance_valid()` at the caller, before passing the object on.
- **Never `await` on something about to be freed.** The rest never runs.
- **`add_child()` runs `_ready()`.** Set the values first, add last.
- **`reset_physics_interpolation()` goes after the position is set.**
- **`load()` is not null for a broken script.** Use `can_instantiate()`.
- **A new `class_name` is unknown until the editor rescans.** Use `preload()`.
- **Don't name a variable after a member** of the script or its base class
  (`position`, `name`).
- **Time that must be right** uses `Time.get_ticks_msec()`, not added-up delta.
- **Scale the sprite, size the shape.** Never scale a collision node.
- **Draws cost more than triangles.** A canvas is sent again every frame.
- **`.ps1` files are plain ASCII only.**
- **In the API, check for `None`** before using what a lookup returned.

## 7. The server decides

- Anything a player gains by lying about goes through the API: loot, XP, gold,
  the bag, the bank, ranks. The game asks; it does not tell.
- No local fallback when the server can't be reached. A kill that was not
  reported did not pay.
- `Api.role` and `Api.is_owner` only hide buttons. The server does the refusing.
- A changed table needs a migration, tested from the old shape.
- When the game needs a new server, the server ships first.

## 8. Data and releases

- Game data lives in `.tres` files. After changing one, run
  `.\export_gamedata.ps1`. Never edit `gamedata.json` by hand.
- Every delivered game change raises the version: PATCH for a fix, MINOR for a
  feature. Change `DISPLAY_VERSION` in `src/systems/api.gd` and
  `export_presets.cfg` together, with Godot closed. Docs alone don't raise it.
- Each release adds a section to the right file in `docs/guide/`, headed by its
  subject and version: `### The town's big tree, black behind its crown
  (0.194.1)`. Not to this file.

## 9. Never

- Never print, commit or copy passwords, keys, tokens, `.env` files or
  `elusion.db`.
- Never add AI-made art. Shapes drawn in code are fine. A new art folder is a
  licensing decision for the owner; a test enforces it.
- Never write the server's IP address anywhere. Use its domain name.
- Never aim `loadtest.py` or `swarm.py` at the live server.

## 10. The terminal

- Find out which shell you are in before you write a command: `echo $0` answers
  in bash, `$PSVersionTable.PSVersion` in PowerShell.
- From bash, run the project's scripts with
  `powershell.exe -NoProfile -ExecutionPolicy Bypass -File run_tests.ps1`.
- Send long output to a file and read the part you need.
- Put quotes around paths. Stop a program by its process ID, never by name.

## 11. Working on X? Search Y

All in `docs/guide/`. `INDEX.md` there lists every section.

| Working on | Search |
|---|---|
| The full opening rules, and why they exist | `how-to-work.md` |
| Godot, scenes, GDScript errors | `traps-godot.md` |
| Tests, warnings, GitHub runs | `testing.md` |
| Odd-looking code, conventions, known gaps | `conventions.md` |
| Finding a folder | `layout.md` |
| Versions, exports, deploys, art licences | `release-and-art.md` |
| Server, multiplayer, kill receipts | `server.md`, `docs/apicontract.md` |
| Sign-in, characters, saving | `accounts-and-saves.md` |
| Classes, attacks, elements, monsters | `combat.md` |
| Boss fights and arenas | `bosses.md` |
| Gear, drops, bag, shop, gold, levels | `items-and-economy.md` |
| Town, Field, map, events, signs | `world.md` |
| Owner and staff tools, damage meter | `gm-panel.md` |
| Windows, HUD, options, text | `ui.md` |
| Touch controls, phones, browsers | `phone-and-browser.md` |
| Frame rate, hitches, Testing Ground | `performance.md` |
| Chat, friends, guilds, trades, parties | `social.md` |
| The Endless | `endless.md` |
| The Descent | `descent.md` |
| Crownfall | `crownfall.md` |
| The Beholder's Table | `pinball.md` |
| Other minigames, the Minigames card | `minigames.md` |
