# Guide: traps godot

Covers GDScript, scene and engine traps, PowerShell encoding.
Search this file for a heading; do not read it whole.

<!-- The sections below are moved word for word from CLAUDE.md (0.194.5). -->

## Traps

### JSON has no integer type

Godot parses every JSON number as a float. `88` on the wire arrives as `88.0`,
Godot's comparisons are type-strict, so `88.0 != 88` and a Dictionary keyed on
one will not match the other.

This caused a save-rewrite loop that cost a full day: the sanitiser cast to
`int`, compared against the parsed float, decided all 112 fields had changed and
rewrote the save on every single load. Every integer crossing the wire goes
through a coercion — `ServerStorage._int()`, `Combat._int()`. There is no safe
shortcut.

### A freed object fails before your guard runs

GDScript checks argument types at the **call boundary**, not inside the
function. So this does not work:

```gdscript
func _notify(who: Node) -> void:
    if is_instance_valid(who):   # never reached
        ...
```

A freed object passed to a typed `Node` parameter errors before the body starts.
`null` is legal for a typed `Node`; a freed object is not. Collapse the
reference at the caller, once, after every `await`:

```gdscript
var target: Node = killer if is_instance_valid(killer) else null
```

This bites hardest after a network call, because a failed request waits out the
full timeout and several seconds is long enough to die, teleport, or return to
character select.

### Never await on something about to be freed

Godot silently drops a coroutine whose object has been freed. An `await` in
`_die()` — with `queue_free()` two lines below — resolves only if the node
happens to survive long enough, which is a coin flip that looks like a bug.

This is why `combat.gd` is an autoload rather than code inside `BaseEnemy`. An
autoload is always in the tree and can wait as long as the network takes. The
same trap ate every small poison slime's loot bag once already, because smalls
await their death animation and larges do not.

Measured on 4.6.1 rather than assumed, for a node suspended on
`await get_tree().create_timer(...).timeout`:

| what happens during the await | resumes? | `is_instance_valid(self)` | `is_inside_tree()` |
|---|---|---|---|
| `queue_free()`, or `change_scene_*` replaces its scene | **no — dropped silently** | not reached | not reached |
| `remove_child()`, not freed | yes | `true` | **`false`** |
| reparented, still in the tree | yes | `true` | `true` |

Two things follow, and the second one is the trap inside the trap:

- There is no error message. A dropped coroutine and a successful one look
  identical in the log, which is why the slime bug lived for months.
- In the standard guard `if not is_instance_valid(self) or not is_inside_tree()`
  the **validity half can never fire** — if `self` were freed, the line would
  not be running. The `is_inside_tree()` half is the whole guard. Keep both
  (the check is free and states the intent) but do not let the first one talk
  you out of the second.

Five files used to explain this the other way round — that the coroutine resumes
and errors on a freed node. `combat.gd` now carries the canonical version and
they point at it.

### reset_physics_interpolation() goes after the position

The project runs with physics interpolation on, so the renderer blends every
node between its previous and current transforms. A node that is placed rather
than moved has to be told, or it is drawn once at the origin and streaks across
the map over one frame. Call it **after** setting `global_position`, and after
anything that sets rotation.

**`_test_placed_nodes_are_not_drawn_from_the_origin()` holds every script to
it (0.72.2):** a node given to `add_child()` and then a `global_position` or
`global_transform` in the same function must be reset after the last of them.
It was written after the owner's video of a Big Field fight showed white discs
out in the black past the walls, one frame each, somewhere new each time - what
he had been reporting as "white bullet projectiles from warrior fling in the
black of the map ... spraying across the map" and "projectiles are still flying
through walls". They were the sword's strike flash (`strikefx.gd`): placed at
the blow and never reset, so its one bright frame was drawn part way along the
line from the area's origin, which in the Big Field is up and left of every
fight. The healer orb's splash, a blast's scorch, crater or frost mark and the
boss's stalker did the same. A test cannot see a drawn frame; the scan is what
keeps the next one out.

### Object.get() takes one argument

Unlike `Dictionary.get()`, it has no default parameter and returns `null` for a
missing property. `node.get("hp", 100)` is a parse error, not a fallback.

### The editor runs a placeholder, not your script

For a script without `@tool`, the Godot editor builds a
`PlaceholderScriptInstance`. Exported properties hold their real values, but
**method calls fail** with "Attempt to call a method on a placeholder
instance." Editor tooling (an `EditorScript`, like `src/tools/chunkfloor.gd`)
must read exported values directly and never call methods on the scenes it
inspects. The exporter was one until 0.194.5 and is not now - see "The game
data has one way out".

### Some resources point at their script by path, with no uid

A `.tscn` or `.tres` saved by the Godot editor references its script twice —
`uid="uid://..."` and `path="res://..."` — and Godot resolves the uid first, so
moving the script (together with its `.gd.uid`) is safe.

A **hand-authored** one has only the path. Move the script and it breaks with no
error at all: the resource loads, the script is simply absent, and the object
falls back to its base class. Every class quietly running on Player's 20 hp
default is what that looks like from the outside.

**The suite now checks this, so it is no longer something to remember.**
`_test_script_references()` walks every `.tscn` and `.tres`, finds the
references carrying no uid, and asserts the file each one names still exists.
Move a path-only script and the run goes red naming every scene affected,
instead of the game quietly running on base-class defaults.

Which files are which is still not guessable, so to see the list yourself:

```
rg -o 'type="Script"[^]]*' --glob '*.tscn' --glob '*.tres' | rg -v 'uid='
```

At the time of writing: **339 script references, 301 with a uid, 38 path-only
across 22 distinct scripts.** The two clusters are `projectiles/acidpuddle.gd`
(11 files) and `world/lightflicker.gd` (7); the rest are one apiece, mostly UI
scenes.

This section used to name `data/enemies/*.tres` and `data/classes/*.tres` as
two of three path-only groups. **Both carry uids now** — they were re-saved by
the editor at some point, which is exactly how this set drifts and why a check
beats a written list. `data/items/*.tres` were always editor-saved, which is
why this cannot be reasoned about from the folder name.

### GDScript paths in string literals break silently too

`preload("res://src/...")` is a string. Nothing checks it until it runs. There
are three in the project, all in `src/tools/exportgamedata.gd`, pointing at
`baseenemy.gd`, `gameconstants.gd` and `characterdata.gd`. Move any of those
three files and the exporter dies, and a dead exporter means the server keeps
serving yesterday's numbers — which the test suite will catch and nothing else
will.

Scenes are worse: there are 25 `preload("res://scene/...")` paths. That is the
reason `src/` was reorganised to mirror `scene/` and not the other way round.

### A brand-new `class_name` is invisible until the editor rescans

Same cache as the next entry, different direction, and it costs the same
afternoon. `src/shared/safespot.gd` was added with `class_name SafeSpot` and the
next headless run reported **`characterhud.gd will not compile`** — because
`.godot/global_script_class_cache.cfg` had never heard of `SafeSpot`, and a
headless run only *reads* that file.

So after adding any file with a new `class_name`, **open the project in the Godot
editor once before running the suite.** That is the whole fix — the editor's
filesystem scan writes the cache.

**Not `godot --headless --editor --quit`.** That command is correct and it is
what CI would run, and on this machine `godot` is not on the PATH — the engine is
a loose `.exe` on the Desktop, which is the entire reason `run_tests.ps1` hunts
for the binary itself and why `atlasaudit.ps1` exists rather than a documented
`godot` command. This file said to run it anyway for about twenty minutes, which
is the same mistake the atlas audit already taught once. If you want it from a
shell, give it the path `run_tests.ps1` would find, or set `$env:GODOT` first.

Confirmed on 4.6.1: `SafeSpot NOT in the class cache` → rescan → 740 passed.

**The suite reaches a new class by path, so it does not wait on the rescan.**
On day 2 the owner's checkout had last been scanned before `itemspawner.gd`
arrived, and `testrunner.gd` naming `ItemSpawner` made the whole suite fail to
compile: a hang with no output, the trap described further down. The game ran
fine, because nothing else names the class. `_test_the_item_menu` now does
`const Spawner := preload("res://src/ui/owner/itemspawner.gd")`, which resolves
by path whatever the cache says. Do the same in the suite for any class newer
than the last editor scan.

The compile check catches it immediately and names the file, which is the whole
reason that check runs first — the failure otherwise arrives as "every teleport
test failed" and sends you looking at teleports.

### Moving a script leaves Godot's caches lying about where it is

`.godot/global_script_class_cache.cfg` maps every `class_name` to the path it
was last seen at, and `.godot/uid_cache.bin` maps every uid to a path. **Neither
is updated when a file moves**, whether you moved it with `git mv` or anything
else outside the editor.

What you get is a wall of errors that looks like the move destroyed the project:

```
Parse Error: Could not parse global class "ItemData" from "res://src/systems/itemdata.gd"
Failed to instantiate an autoload, script ... does not inherit from 'Node'
Attempt to open script 'res://src/core/scenetransition.gd' ... 'File not found'
```

Every one of those paths is the OLD path. The files are fine. Delete the two
cache files and reopen:

```
Remove-Item ".godot\global_script_class_cache.cfg", ".godot\uid_cache.bin"
```

They are rebuilt by the **editor's** filesystem scan, so open the editor before
running anything headless -- a headless run only reads them, and starting one
with them missing is no better than starting one with them stale. Deleting all
of `.godot/` works too and costs a full reimport of every texture.

### Keep helper .ps1 files pure ASCII

Windows PowerShell 5.1 reads a `.ps1` with no BOM as CP1252, not UTF-8. A UTF-8
em dash is `E2 80 94`, and CP1252 decodes `0x94` as a right double quotation
mark, which PowerShell accepts as a string delimiter. One em dash inside a
double-quoted string closes it early, the rest of the line reparses as code, and
the error you get is `Missing closing '}'` pointing at a brace forty lines away
that is perfectly fine.

Nothing warns you, and the file looks correct in every editor. Write helper
scripts in ASCII, or save them as UTF-8 **with** a BOM.

### Shadowing a base class property

`Control` and `Node2D` both have `position`. Naming a local variable or
parameter `position` shadows it and Godot warns at parse time. In a grid, the
word you want is `cell` — it is also more accurate.

### Shadowing a member of the same script (0.64.0)

The same warning one step closer: a local, `for` or parameter with the name
of a `var`, `static var` or `const` the script itself declares. The owner's
editor showed four at once - "The local function parameter "path" is
shadowing an already-declared variable at line 55" - settings.gd's own
`static var path` (where the options file is kept) hidden by locals called
`path` in four functions. Renamed (`file_path`, `script_path`,
`override_file`); the scan that found them found two more, a parameter in
optionsscreen.gd hiding its `frame_cap` picker and a `var skipped` in the
suite hiding its own count. Editor warnings never reach a headless run, so
`_test_nothing_shadows_its_own_members()` scans for them.

### An invalid property assignment aborts the whole function

GDScript does not skip a bad assignment and carry on. It raises, and everything
below that line in the function never runs.

`bossenemy._spawn_one_eruption()` set `leaves_puddle` on a script that did not
have it. The error appeared on every pillar of every cast, and the three
statements *below* it — the radius scale, the per-spike telegraph, and the
interpolation reset — silently never executed. For months every spike used the
default 0.9s telegraph, the staggered patterns never rolled outward, and each
one slid in from the corner of the map on its first frame. None of that looked
like a missing property.

Guard an assignment onto anything whose script you do not control:

```gdscript
if "leaves_puddle" in eruption:
    eruption.leaves_puddle = true
```

### add_child() runs _ready(), so configure the node before you add it

Anything a node computes in `_ready()` from its own exported values is computed
at `add_child()`. Set those values afterwards and `_ready()` has already run on
the defaults — typically multiplying a profile against numbers that were not
there yet.

Both `bossenemy._spawn_one_eruption()` and `poisonslime._spawn_slime()` set
every property first and add last, on purpose. Keep that order.

**The suite checks this now, and it found a live one.**
`_test_spawn_ordering()` reads every `add_child()` in `enemies`, `projectiles`
and `pets` and fails if `element`, `element_override`, `damage`,
`telegraph_seconds` or `is_small` is assigned afterwards.

`bossstalker._drop_pillar()` was doing exactly that. `_apply_element_profile()`
**multiplies** — `telegraph_seconds *= p`, `damage *= p`, `scale *= size` — so
running it before the caller's values were set meant it scaled the scene
defaults, and the assignments below then flattened the result. Every pillar in
a stalker's trail telegraphed in 0.50s and hit for 22 whether it was lightning
or earth, while the boss's own cast pillars varied 0.25s–0.68s and 19–28. Fixed;
the trail is elemental now, and the plain pillar is unchanged at 22 / 0.50 / 0.80.

`bushmage.gd` set `vine.damage` after the call too. That one was genuinely
harmless — `vine.gd::_ready()` only connects signals — but it was moved up
anyway. A rule with one documented exception is a rule nobody can apply without
reading the exception first, and the comment justifying it said "today" twice.

It is a text check on the source rather than a runtime assertion, deliberately:
the failure has no symptom to assert against, which is why it survived. That
paid off in a way worth knowing: while a compile error was deliberately planted
in `baseenemy.gd`, this check and its sibling below still reported correctly,
because a text check does not need the project to build.

### The .ps1 entry points are held to pure ASCII

`_test_helper_scripts_ascii()` reads `run_tests.ps1` and `split_art.ps1` byte by
byte and fails on any byte above 127.

Windows PowerShell 5.1 — the shell on a stock Windows install — reads a `.ps1`
with no BOM as CP1252, one byte per character, so a UTF-8 em-dash becomes three
garbage characters. Harmless in a comment; not harmless in a string, a path or a
regex. Every `.md` file here uses em-dashes and these headers get copy-edited
alongside the docs, so that is the realistic way one gets in. Held as ASCII
rather than fixed with a BOM, because a BOM makes 5.1 read the file correctly and
makes some other tooling read the BOM itself as content.

The two files are named explicitly rather than discovered by scanning, so
renaming a documented entry point fails the check instead of quietly leaving it
with nothing to look at.

### A Material is a Resource, so one instance is shared by everybody

`sprite.material = mat` does not copy anything. Hand the same `ShaderMaterial`
to two nodes and the second one to set a parameter decides the colour of both —
so the last slime to spawn repaints every slime already on screen.

The two correct answers, and which one applies is the whole design decision:

- **Authored in a scene.** Every instance of `icearrow.tscn` shares one
  material, and that is right, because every ice arrow is the same colour. Zero
  allocation per shot. This is what the 48 elemental scenes are for.
- **Built at runtime.** Only when instances of the *same* scene must differ.
  Costs a Resource per node, which in a bullet-hell is a cost in the wrong place.

The runtime path is still in `BaseEnemy._recolour_projectile()` and
`AcidPuddle._apply_element_recolour()` as a fallback, and both now return early
if the sprite already carries a material, so an authored scene always wins.

### CPUParticles2D and ParticleProcessMaterial take different resource types

Same-named properties, incompatible types, and the error only appears when the
scene is opened:

| node | colour ramp | scale curve |
|---|---|---|
| `CPUParticles2D` | `Gradient` | `Curve` |
| `ParticleProcessMaterial` (GPU) | `GradientTexture1D` | `CurveTexture` |

Handing a `GradientTexture1D` to a `CPUParticles2D` is a parse error, not a
warning. It shipped twice in `cookingscreen.tscn` and would have failed the
moment anyone opened a firepit.

### A helper that copies part of a shared function stops inheriting its fixes

`electricsprite.gd` had a private `_parent_to_projectiles_container()`. It
looked like a local copy of `BaseEnemy.spawn_projectile_node()`. It was a copy
of about a quarter of it, and the missing three quarters were the element stamp,
`EnemyData.projectile_damage`, and the interpolation reset. So that one family
fired orbs with the wrong damage type, ignored its own tier's damage, and still
streaked in from the world origin — a bug whose fix carries a long comment
saying it was applied "in the one place every enemy projectile passes through."
That family did not pass through it.

Nothing errored. Nothing logged. It was invisible for as long as nobody compared
two enemies side by side.

**If a shot, a spawn or a hazard needs to reach the world, route it through the
shared function.** If the shared function does not fit, change it — do not grow
a second one beside it. Check `bushmage.gd` and `bossstalker.gd` first when
something elemental behaves oddly; both reach the world by a different door for
real reasons, and both needed their element stamped by hand because of it.

**The tank is the same lesson on the player side.** `tank.gd` replaces
`player.gd`'s `_physics_process()` with an eased walk of its own, and that copy
had fallen behind (day 1, "tank not getting stamina xp"). It never noted a key
press, so the tank went "away" three minutes after launch and earned no defence
or agility XP. It paid no agility for sprinting or for ground covered, never
uncovered the map, and walked and toggled its aura while chat was being typed.
Each step is now one `player.gd` function — `_stamp_input()`,
`_read_move_direction()`, `_sprint_tick()`, `_stop_sprint()`,
`_accrue_agility_from_travel()`, `_tick_regen()` — and both loops call every one.
`_test_the_tank_loop_takes_every_step` fails if either loop drops one, or if the
tank grows its own key poll or stamina drain again. A new step in the base loop
goes into that list too.

### Scale the sprite, size the shape — never scale a collision node

Two separate pieces of documented guidance, and between them they rule out both
of the obvious approaches:

> Be careful to never scale your collision shapes in the editor. The "Scale"
> property in the Inspector should remain `(1, 1)`. [...] Scaling a shape can
> result in unexpected collision behavior.

> [...] avoid translating, rotating, or scaling CollisionShapes to benefit from
> the physics engine's internal optimizations.

A `CollisionShape2D` inherits its parent's transform, so scaling the `Area2D`
root is scaling the shape — the warning applies to both. The second quote is the
one that matters at bullet-hell volumes: an untransformed shape lets the broad
phase discard cheaply, and a scaled one gives that up on every projectile in
flight.

**The obvious fix is the other trap.** Resizing `CircleShape2D.radius` on an
instance looks right and is worse: a shape declared as a sub-resource is shared
by every instance of that scene, so resizing one pool resizes every pool on the
floor. Same shape as the Material trap above. `bossenemy.gd`'s "SCALED, NOT
RESIZED" comment is about exactly this and was correct for the case it was
written for.

**What actually works, when the scene is its own file:**

1. Put the visual scale on the **sprite** — a `CanvasItem`, no physics involved.
2. Put the size in the **shape resource**, in that scene's own copy of it.
3. Leave `scale` at `(1, 1)` on the `Area2D` and on the `CollisionShape2D`.

That is what all 48 elemental projectiles and all 9 puddles do. It only works
because each is a full copy owning its own sub-resources — nothing is shared
with the base scene, so writing `radius = 11.25` into `icepuddle.tscn` affects
ice and nothing else.

**Still outstanding, at runtime:** `bossenemy._spawn_one_eruption()` and
`bossstalker._drop_pillar()` both set `eruption.scale` at runtime, because the
per-pattern spike radius is not known until the pattern is chosen. Fixing those
properly means `resource_local_to_scene = true` on the spike's shape, or a
`duplicate()` per spike, and both change how a load-bearing fight behaves. It is
written down here rather than done.

**Still outstanding, authored into scenes: 15 physics nodes carry a non-unit
scale.** Counted, rather than estimated:

- all seven pets — six at `0.666667`, `petboss` at `1.333333`
- `turretprojectile` at 2.0, `petbossprojectile` at 0.35, `petvine` at 0.5
- `fieldteleport` at 1.5, and `teleports.tscn`, which has a non-uniform
  `0.93, 0.14` on the Area2D and a **negative** `0.53, -2.54` on the shape
  itself — that one is an editor drag, not a decision
- two `collisionshape2d` in `elusion.tscn` at `1, 0.99999994`, which is float
  noise rather than intent

`petpoisonpuddle.tscn` used to be a sixteenth. It was fixed because it was the
odd one out among eleven sibling puddles that all follow the rule, and because
the fix was provably geometry-neutral: radius 9.0 → 4.5, shape offset
`(1,1)` → `(0.5,0.5)`, the 0.5 moved onto the sprite. Same picture, same
hitbox, `Area2D` and `CollisionShape2D` both back at `(1,1)`.

The other fifteen are the same one-line-each change, but they are pets and
projectiles whose feel is tuned, so each wants verifying in play rather than
in arithmetic. Written down here rather than done, same as above.

### Two .tscn facts that changed in Godot 4.6

- **`load_steps` is deprecated.** "This attribute is now deprecated and should be
  ignored if present." Do not add it to a generated scene.
- **`unique_id` on a `[node]` is optional.** It is "only present in scenes saved
  with Godot 4.6 or later [...] not guaranteed to be present", it is per-scene-file,
  and the engine regenerates it on save. A scene written from outside the editor
  can leave it out. Copying a scene, do **strip** it rather than duplicating the
  original's — names stay primary and the ids are only a refactoring fallback,
  but two files claiming the same id is a question nobody should have to answer.

### Enum values are written into .tres as bare integers

`element = 3` in a resource file is ICE only because ICE is fourth in
`Element.Type`. Insert a value anywhere but the end and every `.tres`, every
`.tscn` and every saved game silently means something else.

`Element.Type` is **append only**. `LIGHTNING` and `POISON` are at the bottom
for exactly this reason, even though the tidy place for them was in the middle.

**The suite enforces this now.** `_test_element_enum_order()` pins all ten
names to the integers already baked into the data — written out by hand rather
than derived from the enum, because deriving it would make the check agree with
whatever the enum currently says, which is the thing under test.

Appending stays green; inserting goes red and names every element that moved
and what it now contradicts (*"EARTH is now 6, but every .tres that says 5
means EARTH"*). 102 files carry an element integer and every value 0-9 is in
use, so an insertion silently rewrites the meaning of 101 of them.

### A load() of an area loading in the background never returns

Godot 4.6.1, reproduced in the sandbox: `load_threaded_request()` an area, then
`load()` the same path on the main thread, and the main thread waits forever.
It happens with `boss.tscn` and `bossarena.tscn`, not with a small scene and not
with any of their dependencies. It was found because a sabotage of `scene_for()`
made the suite **hang** instead of fail — and then reproduced in the running game:
the old `ladder.gd`, walked into while the arena was still loading, froze the
game with no error.

So **an area's path is only ever resolved through `AreaRegistry`**:
`scene_for(area_id)`, or `scene_at(path)` for the doors that name their
destination by file (`ladder.gd`, `victoryteleporter.gd`, `gameover.gd`).
Both collect a background load with `load_threaded_get()`, the one call that is
safe while it runs. `change_scene_to_file()` on an area path is a `load()` too.
The suite scans `src/` for any `load(`, `preload(`, `change_scene_to_file(` or
`load_threaded_request(` given an area's path or one of the two exported path
variables — a hang cannot be a FAIL line, so the rule is held by reading the code.

### A SpinBox's typed number is not its value until Enter

5 Oct, on play.elusionrpg.com: the owner typed 99 into the Items window's level
box, pressed Set level, and was told "Level 29, from 29". A `SpinBox` keeps
what is typed in its `LineEdit` and parses it into `value` only on Enter or
when the box loses focus, and the button had `focus_mode = 0` so a click would
not take focus from the game. Focus never moved, and `value` was still the 29
the box had been filled with. How many, beside it, had the same bug: type 7,
click a potion, get the 5 the box held before.

- **The level is a `LineEdit` now**, read as text when the button is pressed.
- **How many stays a SpinBox and is read through `typed_quantity()`**, which
  calls `SpinBox.apply()` first - the Enter the player did not press.
- **`apply()` reads the text, and the text catches up with a `value` set from
  code one frame late.** Set `value` and read in the same frame, and `apply()`
  puts the old number back. The suite awaits a frame after setting one; a
  player cannot click that fast.
- **A button that takes no focus and reads a SpinBox must apply it first.** The
  trade panel's SpinBoxes are fine: they are read through `value_changed` and
  its buttons take focus, so the click itself ends the typing.

### A scene on its way out hears nothing (0.40.1)

The owner's log: "Cannot call method 'create_timer' on a null value" at
enemyrespawner.gd `_respawn_after()`, from `resume_authority()`, from
monstersync.gd `_respawner_resume()` / `_become()` / `_on_lead()`, from
presence.gd `_lose_lead()` / `stop()` / `_process()`.

- **What happened.** Changing area takes the old scene out of the tree a
  moment before it is freed, and its player with it. Presence's `_process()`,
  finding no player, calls `stop()`, which says nobody leads any more
  (`lead_changed` with -1). The old scene's MonsterSync was still connected,
  heard it, took its monsters back (`_become(LEAD)`), and asked its
  respawners to start a clock for every dead spawn point - with no tree to
  time them.
- **The fix, twice.** MonsterSync is on the link only while it is in the
  tree: `_listen(true)` in `_enter_tree()` and `_ready()`, `_listen(false)` in
  `_exit_tree()` - each of the four signals connected once, whichever way. And
  EnemyRespawner starts no clock out of the tree: `resume_authority()` and
  `_respawn_after()` return first.
- `_test_shared_monsters_pieces` takes a follower's area out of the tree,
  tells it nobody leads, and checks the sync stayed a follower and off the
  link, the respawner started nothing even when asked, and that back in the
  tree it is on the link once and takes the area over. Each half was broken
  on purpose to see it fail; the code as it was gave the owner's error word
  for word ("Parameter \"data.tree\" is null", then the create_timer one).

### Mixed tabs and spaces inside one indent is a parse error

Godot's parser rejects a line indented with tabs and then padded with spaces —
including alignment spaces inside a `const` table, which is where it is hardest
to see. This project is tabs only. Alignment *after* the first non-space
character is fine; leading whitespace must be tabs and nothing else.

