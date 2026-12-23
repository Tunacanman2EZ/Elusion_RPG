# Guide: how to work

Covers the original opening rules: re-read before you edit, the two suites, checks that lied.
Search this file for a heading; do not read it whole.

<!-- The sections below are moved word for word from CLAUDE.md (0.194.5). -->

# Working on Elusion RPG

Read this before changing anything. Everything in it cost real hours to learn,
most of it twice.

Elusion RPG is a top-down 2.5D action RPG in Godot 4.7 / GDScript, backed by a
Flask service that lives in a separate repository (`game/api`). The server owns
level, XP, the derived stat maxima, every loot roll and the loot bags
themselves. The client owns HP, mana, stamina, gold, the backpack, the bank and
the skill table — see `docs/apicontract.md` for exactly which is which.

## How to work in here

**Re-read a file immediately before you edit it.** Not at the start of the
session — immediately before. Working from a copy read twenty minutes ago has
silently reverted finished work in this project more than once, and two of those
three reverts produced no error at all, just quietly missing fixes.

**If you are an agent working through a copy of this repo, re-fetch before you
write to a file — and before you conclude anything about one.** This is the same
rule and it is the single most expensive mistake available in this project, so it
gets its own paragraph.

**Reading counts.** The write half of this rule is easy to follow because a
write feels consequential. The read half is where it actually goes wrong: you
grep a copy pulled forty minutes ago, find something alarming, and report a bug
that was fixed before you looked. That has now happened twice in one session —
a licence file claiming ownership it had not claimed for weeks, and four scripts
"stranded" on a vocabulary they had already been migrated off. Both were
confident, both were specific, both were wrong, and a wrong bug report costs the
same attention as a real one.

A stale read is more dangerous than a stale write, because a stale write gets
caught by the modification-time guard and a stale read gets caught by nothing.
If you are about to tell someone their code is broken, re-fetch the file first
and read the current bytes. Every time.

Diff the *content*, not the byte count. A size comparison catches most drift and
quietly misses the rest: moving a `scale` line from one node to another and
editing a radius from `1.0` to `0.8` changed four scene files without changing
their length at all. Sizes are a cheap smoke test, not the check.

A copy pulled at the start of a session is a photograph, not a window. It goes
stale the moment anything is written — including by you, earlier in the same
session. Three separate near-misses in one afternoon: a 19,957-byte copy of
`fishingspot.gd` that would have deleted `_notify()` and four call sites, and
twice a copy from before an edit that had already landed. Every one was caught
by comparing byte counts, and byte counts are cheap.

The rule, in order:

0. Re-fetch before you draw a conclusion from a file, not only before you edit
   it. "I already read this" is not a reason to skip it; it is the reason to do
   it.
1. Re-fetch the file right before you edit it.
2. Diff it against whatever you were about to write. Every difference should be
   a change you recognise as yours. One you do not recognise is the user's work
   and you are about to destroy it.
3. Write back with the modification time you just fetched, so the write is
   refused rather than silently winning if the file moved underneath you.
4. If a write is refused for that reason, re-fetch and redo the edit. Never
   force it.

The failure mode is not an error message. It is a file that looks fine and is
quietly missing an afternoon's work.

**The API has a test suite. Run it before and after.** The API is a separate
repository — run this from *its* folder, not from this one:

```
.\venv\Scripts\python.exe test_api.py
```

506 checks at the time of writing, exits non-zero on any failure. It uses a throwaway database in your
temp folder and never touches `elusion.db`.

No relative path is given on purpose. The two repositories are separate
checkouts and where they sit next to each other is up to whoever cloned them —
the first draft of this file guessed at `..\game\api` and sent the first person
who read it to a folder that does not exist.

**The game has a test suite too. Run it from this folder:**

```
.\run_tests.ps1
```

It finds the Godot binary itself, waits for it to actually exit, and writes the
full transcript to `test_results.txt` as well as printing it - because on
Windows neither the editor's Output panel nor the terminal could be relied on to
show the results, for three different reasons in one afternoon.

Same shape as `test_api.py` on purpose — a line per check, non-zero exit on any
failure. 826 checks at the time of writing; if that number and the one the suite
prints disagree, this file is the stale one — trust the suite. It covers what can
be checked without playing: that every script under `src/` compiles, the XP
curve, the shared constants and class stat curves, `ItemStack`'s save round trip,
and the rank ordering.

**The suite is a chain of scripts (0.85.0).** `src/tools/testrunner.gd` holds
only `_ready()` and `_run_all()`; it extends `testrunner_8.gd`, which extends
`testrunner_7.gd`, and so on down to `testrunner_base.gd` (the counters,
`check()`, `section()`, every shared helper and constant). All of it is one
node, so every test sees every helper. A new test goes in the last part (or a
new `testrunner_9.gd` that `testrunner.gd` extends once a part passes about
250 KB); a test may call only a test in its own part or an earlier one, and a
helper goes in the base. A scan of the game's code leaves the suite out with
`_is_suite_script()`. It was one 2 MB file - slow to copy and costly to edit,
and running a few tests meant editing that file.

**Most of it checks agreement, not correctness.** `.tres` files,
`GameConstants` and `baseenemy.gd`'s drop constants are the source of truth;
`data/gamedata.json` is the copy Flask reads — and Flask is what actually rolls
the loot, so a pet rate edited without re-running the exporter means the server
pays out the old odds on a 1-in-1296 event nobody could notice by playing. Edit one, forget to run `.\export_gamedata.ps1`, and the two
sides quietly disagree about your max HP or the price of a revive — the suite
exists to make that loud: `_test_gamedata_is_what_the_exporter_writes()` works
the whole file out again and names every value that differs. Add a check here
whenever you add a number both sides need.

**It covers one thing that needs the scene tree**, and only one:
`PetController.despawn_all()`, which needs a tree and nothing else. The suite
builds a fake pet and a fake container, both in the `pets` group, and asserts
the pet is freed and the container is not.

**It deliberately does not cover** anything needing a player in a world, a
physics frame or a rendered scene — movement, collision, the enemy shove, the
loot bag UI. Those are still verified by booting the game and reading the log.
The boot prints are tagged `[BOOT]`, `[CHAR]`, `[HUD]`, `[WORLD]`, `[KILL]`,
`[LOOT]`, `[PET]`, `[PLR]`, `[DEATH]` so the console is greppable. Start Flask
first or the login screen will tell you it cannot reach the server.

**Kill the old Flask process before starting a new one.** Windows will let a
second process bind port 5000 without complaining. The symptom is a 404 on a
route that plainly exists in the file you are looking at, because the process
actually answering is running last week's code.

## Before you trust a check

Every check in `testrunner.gd` is here because something went wrong once. But
several of the checks *themselves* were wrong first, in ways that all looked like
passing. This is the short version; each has its own section below.

**A check you have not watched go red is not a check.** Sabotage it, see it fail
by name, put it back. Every check added in this project has been through that,
and it caught three that would otherwise have shipped green and blind.

Five ways one of these looked right and was not:

1. **`load(path) != null` does not prove a script compiles.** Godot returns a
   non-null `Script` for a file that will not parse, even with
   `CACHE_MODE_IGNORE`. The first compile check passed on a project that did not
   build. `can_instantiate()` is the probe that moves.
2. **An empty directory exists for you and for nobody who clones.** Git cannot
   represent one, so a check that counts directories fails locally and passes in
   CI on the same commit — the failure mode that teaches people to ignore a
   suite.
3. **A filename is not a file.** Two folders can hold the same name, so a text
   search finds the copy that is used and clears the copy that is not. Found
   exactly that: two byte-identical pairs.
4. **Definitions are not usages.** Tile *definitions* in an atlas say which
   rectangles are carved into tiles, not whether any is placed. Counting them
   overstated a texture's use and nearly cost a file that 112 cells depend on.
5. **A true measurement under the wrong heading is bad advice.** A reachability
   report listed ~200 files of purchased art as "safe to delete". Every line was
   true. The heading made it wrong, and nothing in the output would have made you
   doubt it.

The common thread: the measurement was almost always right and the *frame* around
it was wrong. When a check tells you something surprising about your own project,
your knowledge of the project is evidence too — twice here it was right and the
tool was not.

