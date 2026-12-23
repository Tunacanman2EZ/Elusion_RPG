# Guide: layout

Covers which folder holds what.
Search this file for a heading; do not read it whole.

<!-- The sections below are moved word for word from CLAUDE.md (0.194.5). -->

## Layout

```
src/characters/     player.gd, playerstats.gd, and warrior/mage/tank/healer;
                    remoteplayer.gd draws another player
src/enemies/        BaseEnemy and the enemies built on it, the bosses, and
                    their arenas
src/pets/           the companion system
src/projectiles/    arrows, acid, vines, slash waves, ground hazards
src/prototype/      a preview of boss bullet patterns, not wired into the
                    game; bullethellpreview.tscn runs it
src/systems/        the autoloads — api, audio, characterdata, combat,
                    gameconstants, gamestate, itemregistry, presence,
                    scenetransition —
                    plus the save/load storage layer
src/types/          ClassData, EnemyData, ItemData, ItemStack. The Resource TYPE
                    definitions only; data/ at the project root holds the .tres
                    instances authored from them.
src/ui/             characterhud, hotbar, statsscreen, floatinglabel, storyscene
src/ui/bank/        src/ui/inventory/   src/ui/lootbag/   src/ui/menus/
src/ui/owner/       owner-only tooling, gated on Api.is_owner
src/world/          levels (elusion, field), interactables, lootbag, roofswap,
                    mapbackdrop (grey under the tiles, black past the map),
                    enemysleeper (far enemies stop thinking)
src/world/<game>/   the minigames, each a run (the game) and a screen (its
                    window), most a party (playing together): descent (the
                    warrior's crypt), forge (the tank's island), magestand
                    (the Mage's Stand), healerrun (the Healer's Run), cloth
                    (Cut the Cloth), crownfall (the brick breaker), pinball
                    (the Beholder's Table), endless (the Endless and the
                    Testing Ground); crowned is the Crowned's room
src/ui/minigames/   the Minigames card (the grid), the start and Ready panels
src/shared/         pure helpers used across characters, enemies and pets —
                    facing, formation, homing, safespot, marks (the dots and
                    arrows drawn as pixels), and localtime, which
                    is the ONLY place unix seconds become a wall clock
src/tools/          the gamedata exporter, the test runner and the atlas
                    audit — none of them ship
scene/tests/        tests.tscn, the headless entry point for the test runner;
                    exportgamedata.tscn, the exporter's (export_gamedata.ps1)
data/items/         ItemData      data/enemies/  EnemyData
data/classes/       ClassData     data/gamedata.json  the exported contract
docs/apicontract.md   what the client and server promise each other
docs/audio.md         the 37 sound ids, where each fires, what the suite
                      does about a registry that is half filled in, and
                      where every recorded file came from. One entry in
                      Audio.SOUNDS is filled (teleport); the rest are empty
                      on purpose, and the boot log counts them at every launch.
web/shell.html        the browser build's loader page (export_presets.cfg)
web/serve.py          serves an export at localhost:8060, /api/ passed through
```

**`src/` mirrors `scene/` folder for folder.** A script lives beside where its
scene lives, so `scene/ui/menus/loginmenu.tscn` is driven by
`src/ui/menus/loginmenu.gd`. Keep it that way when you add things.

When the two disagreed, `src/` was the half that moved, and that was not a
preference: 25 `preload()` calls name a path under `scene/`, against 3 that name
one under `src/`. Reorganising the other direction would have meant editing
twenty-five string literals that nothing checks until they run.

`src/enemies/baseenemy.gd` and `src/systems/characterdata.gd` carry most of the
complexity and are the best places to start reading.

