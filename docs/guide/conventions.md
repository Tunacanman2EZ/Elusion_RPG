# Guide: conventions

Covers things that look wrong on purpose, conventions, decided but not built, known gaps.
Search this file for a heading; do not read it whole.

<!-- The sections below are moved word for word from CLAUDE.md (0.194.5). -->

### Things that look uncalled and are not

Before deleting a function because nothing seems to call it, check all three:

- **String call sites.** `call_deferred("_change_to_game_over")` and
  `connect("pressed", Callable(self, "_on_x_pressed"))` are real calls. A search
  that ignores string literals will report both as dead. This produced 19 false
  positives out of 52 in one sweep.
- **Scene connections.** `.tscn` files carry `method="_on_body_entered"`
  entries with no corresponding code.
- **Engine virtuals.** `_ready`, `_process`, `_drop_data`,
  `_get_drag_data`, and EditorScript's `_run` are called by Godot.

### The four-direction rule lives in one place now

`Facing` (in `src/shared/`) owns the rule that turns a Vector2 into "up",
"down", "left" or "right". This section used to say seven copies were still out
there, in `player.gd`, `warrior.gd`, `mage.gd`, `tank.gd`, `healer.gd` and
`pet.gd`. **They are all converted.** Those six now carry zero copies between
them and call `Facing`.

The drift that motivated it is worth keeping, because it is why `Facing` has
two entry points rather than one winner. The enemy version returned `""` for
`Vector2.ZERO`; the player and class versions fell through to their `else` and
returned `"up"`. A still enemy faced nowhere, a still character faced up, and
nobody chose that.

- `from_vec()` — `NONE` when there is no direction. Navigation needs "no
  heading" to be a real answer rather than a coerced `"down"`.
- `from_vec_total()` — always a direction, `UP` on an exactly zero vector.
  There is no "no animation" to play, so a still sprite has to idle facing
  somewhere. The `UP` default is not a preference: every old copy resolved zero
  to up because they all ended `else "up"` and `0 > 0` is false.

**Two literal copies remain and both are correct.** `slashwave.gd` was the last
straggler and now delegates. What is left:

- `testrunner.gd::_legacy_walk_animation()` — deliberately the old body,
  character for character, as an independent oracle. It checks `Facing` against
  what `Facing` replaced on a grid of vectors, and the moment it delegates to
  the thing it is testing it tests nothing. Its own comment says so. Leave it.
- Nothing else. If a grep turns up a third, it is new and it is a mistake.

### Deleting inert code is how you find out what it was for

E-2 closed by making all six skills server-granted, which left machinery behind
that *looks* dead and is not the same kind of dead:

- **`PUT /api/character/skills` writes nothing.** `VALID_SKILLS` and
  `SERVER_OWNED_SKILLS` are the same six, so the drop filter empties the parsed
  rows every time. The route validates a body thoroughly and discards it.
- The route's **skill-level clamp**, its **DELETE** and its **INSERT** therefore
  all run on rows that never land.

The instinct is to delete all of it. **Don't.** There are two different things
here and only one is rot:

**Rot is a comment that is false.** That block said *"skills have no server-side
grant path yet"* and *"fine for the four skills the client still grants"* — there
are none, and there has been a grant path since E-2 closed. A false comment is
worse than no comment because it is trusted. Those are corrected.

**Inert is generic code with nothing to do today.** The clamp is the thing
standing between a modified client and a level of 2³¹ *the day a seventh skill is
the client's to grant* — which is exactly when the drop filter stops catching
everything. It is not wrong, not a duplicate, not stale. It has no work right
now. Deleting a guardrail because it currently has nothing to guard is how you
find out what it was for.

The distinction that decides it: **does this code state something false, or is it
simply not on today's path?** The first gets fixed, the second gets a comment
saying why it stays.

The ceiling that *is* load-bearing today is in `_grant_skill_xp()`, which caps
every server grant — the path everything actually takes.

**What was genuinely worth removing is on the client.** `serverstorage.gd` pushed
all six skills through `_put_if_changed()` on every save. Since the SERVER moves
those levels on almost every kill, the fingerprint changed constantly — so nearly
every save bought a round trip whose entire effect was to be validated and thrown
away. The push and `_skills_body()` are gone; `SKILL_IDS` stays, because the read
side still unpacks what the server sends down.

That asymmetry is the shape of the whole thing: **the useless work was the
request, not the code that received it.**

### Small wires, joined (the sweep)

Each of these existed, looked finished, and was connected to nothing:

- **Gate spikes hit at full height.** `bossprojectile.gd` had `const
  IMPACT_FRAME := 1`; `secondbossprojectile.tscn` and its six copies set
  `impact_frame = 2`, which Godot dropped without a word. It is an export now.
- **Bosses are not shoved.** `player.gd` skips the `"unpushable"` group; the
  boss joins it in `_ready()`.
- **M opens the map** (`minimap_toggle`), beside I, C and G in the HUD.
- **The electric orb animates.** `magicprojectile.gd` looked for
  `animatedsprite2d` and played `projectile`; the scenes say `AnimatedSprite2D`
  and `default`.
- **An update is announced.** `Api.build_notice()` reads the two build numbers
  `refresh_build_info()` always fetched; the login screen shows it ("Refresh
  the page to update" in a browser).
- **One password rule.** `Api.clean_password()` trims, everywhere: login,
  Options and recovery. Only the login screen used to, so a password set in
  Options with a trailing space could never be typed in again.
- **The revive price is read** from `GameConstants.REVIVE_COST`, not copied.
- `PlayerStats.attack_damage_bonus()` / `magic_damage_bonus()` are **not
  applied** and now say so; `damage_multiplier()` superseded them.

And the words: `LocalTime.ago()` is the one "5 min ago / 1 day ago",
`GameConstants.counted()` the one "1 day / 3 days", `AreaRegistry.display_name()`
the one area name (no "Bossarena"), `Api.no_answer_text()` the one "no answer"
(a player never reads "Is it running?"). The restore line on a potion is said
once, from the data; rods no longer claim level requirements they do not have;
every close button is ×. `_test_the_sweep_wiring` and `_test_the_sweep_words`
hold all of it. The owner's Powers window is built in code rather than a scene,
so that check could not see it, and it had no × until day 1
(`_close_powers_panel()`, `_test_the_powers_panel_closes`).

**The three staff windows wear one look** (day 1). Owner, Staff and Powers had
three (navy, brown, navy). All three now wear `assets/themes/staff_ui_theme.tres`:
navy, with the inventory's gold frame, a gold header box (`PanelHeader`), gold
boxes (`PanelSub`) and gold-boxed tabs. It is set on the Owner root, on the Staff
window's `mainpanel` (its root keeps `rpg_ui_theme.tres` as the fallback) and on
the Powers frame. Nothing inside keeps a style of its own except the red and
green action buttons (Ban, Unban, Close server): a per-node override beats the
theme, so one left behind keeps an old colour whatever the theme says. Both
themes also style `PopupMenu`, so dropdowns and right-click menus get the gold
frame instead of Godot's grey. `_test_the_staff_windows_share_one_look` holds it.

**The Powers window reads in words** (5 Oct, the owner: "update powers tab").
Every route arrives from `/api/staff/powers` with `what`, the first line of its
docstring, and the window printed only the method and path - a column of
`POST /api/staff/ban` that only someone who had read app.py could use.
`_render_powers()` shows the sentence and puts the route on the line's tooltip,
with `mouse_filter` set to PASS, because a Label ignores the mouse by default
and a control that ignores the mouse never shows a tooltip. `power_words()`
falls back to the route when there is no sentence, and drops "(owner only)" and
"(staff only)" under a heading that already says it. The notes under each rank
are the server's, so correcting one is a server update, not a game export.
`_test_the_powers_read_in_words`.

**The Character Stats window is two columns** (day 1): the level badge,
experience and the three pools on the left, the six skills on the right, with
no separator lines between boxes. Health, stamina and mana are red, gold and
blue bars with the numbers inside; under the XP bar, "1% · 998K to level 30".
Big numbers are short (`GameConstants.short_number()`: "9,391", "12K", "1M",
"1.2M", rounded down) with the exact figure in the tooltip. Its window key is
`charstats`, so a rectangle saved for the old narrow window is not reused.
The level sits in a hotbar slot (`levelbadge` wears the theme's `PanelSocket`,
the same socket as the hotbar and every grid cell). `_test_the_stats_window_reads_cleanly`
holds it.

## Things that look wrong but are deliberate

Do not "fix" these.

- **`SOUNDS` in `audio.gd` is 36 empty strings and one path** (`teleport`).
  An unassigned id is a silent no-op by design. That is what lets the call
  sites exist now and the audio arrive later, one file at a time. The suite
  skips the registry until it is full and prints what is still empty.
- **Seven signals are emitted with nothing connected, and that is the
  convention, not an oversight.** `took_damage` and `xp_gained_signal`
  (player.gd), `damaged` (baseenemy.gd), `wave_started` (bossgauntlet.gd),
  `cook_requested` (firepit.gd), `cast_failed` (fishingspot.gd),
  `raised_changed` (spikedoor.gd).

  Each sits **alongside** a direct call that already does the work — the
  "signal as well as the direct call" shape `fishingspot.gd` documents at
  `_notify()`. The signal is an extension point so a quest or a tutorial can
  hear an event without the emitting script knowing about it; it is never the
  only thing that happens, which is the failure that made `cast_failed` worth
  writing about in the first place.

  **`unauthorized_seen` (api.gd) was the eighth and is now connected**, because
  it was the one entry on this list that did *not* have a direct call doing the
  work. api.gd's comment on it said "characterhud.gd answers it with an
  immediate heartbeat()", and nothing did — the sentence described a wire nobody
  had run. The cost was measurable: `/api/staff/ban` deletes the account's
  session rows in the same transaction that sets the ban, so the server revokes
  instantly, while the client only noticed on the broadcast poll. A banned player
  kept playing for up to `BROADCAST_POLL_SECONDS` (10s).

  `characterhud.gd::_on_unauthorized_seen()` now answers it, and the shape is
  worth keeping: **a 401 is a prompt to ask, not a verdict.** Changing a password
  answers 401 for a mistyped *current* password, so a client that signs people
  out on any 401 signs them out for typos. The handler calls `Api.heartbeat()`,
  `heartbeat_verdict()` decides, and only `"revoked"` acts. It is debounced,
  because chat, friends and the guild list can each 401 in the same moment, and
  `_request()` excludes `/api/auth/session` from the signal so the probe's own
  401 cannot call it back. `_test_unauthorized_is_answered()` holds all of that.

  This is **not** the `gamestate.gd` case, and the difference is the whole
  rule. Those thirteen were the sole mechanism, heard by nothing, and
  `player_moved` cost 180 emissions a second. These fire when a cast fails or
  a wave starts. A rarely-emitted signal nobody hears costs nothing; a
  per-frame one costs CPU and reads as working code.
- **Server-owned stats are ignored, not refused.** `PUT /api/player/status`
  drops `level`, `xp` and the maxima and names them in an `ignored` array. A 400
  would break every honest client, because the client sends its whole status
  block and cannot know which fields the server has taken ownership of.
- **Item ids are not whitelisted on the server.** Validating them against a list
  would mean every new item needs a matching server deploy. Unknown ids are
  bounded by `QUANTITY_CEILING` instead.
- **`_set_stat_curve()` is `pass` in `player.gd`.** All four classes override it.
- **`savestorage.gd` has one implementation.** `is_authoritative` is read by
  `characterdata.gd` to skip the anti-tamper passes, so the base class is
  load-bearing even though `LocalStorage` is gone.
- **`set_bus_volume()`, `get_bus_volume()` and `play_music()` are uncalled on
  purpose.** They are the Options screen, built ahead of its consumer.
- **`firepit.cook()`, `player.gain_cooking_xp()` and `player.gain_fishing_xp()`
  are gone.** They were all client-side versions of something the server now
  owns: `POST /api/cooking/cook` and `POST /api/fishing/catch` decide what was
  cooked or caught and grant the XP, and `PUT /api/character/skills` drops the
  cooking and fishing rows from anything the client sends. A client-side grant
  could only ever be overwritten on the next sync, so there was nothing to wire
  them to. If a display needs either number, read it back from the server.
- **The owner panel is bound to backquote, not a function key.** F1-F7 were
  `player.gd`'s debug keys when it was chosen (gone since 0.7.1) and F8 is
  Godot's own stop-the-project shortcut, which closed the game. It was Shift+A before that, which collided
  with normal play - `interact` is Shift and `move_left` is A, so interacting
  while walking left toggled it.
- **`Api.is_admin` is a compatibility alias, not a rank.** There is no admin
  rank; the ranks are owner > dev > mod > player. The server still sends that
  key, meaning "dev or above", because existing client code reads it. New code
  should read `Api.role` and call `Api.role_at_least()`.

## Conventions

**Comments explain why, or warn about a trap.** Anything the code already says
plainly gets no comment. Reserve the long treatment for the genuine landmines
above — when every comment is an essay with a capitalised headline, emphasis
stops meaning anything and the real warnings get scrolled past.

**Game data lives in `.tres` resources**, not in literals inside scripts.
`ItemData` in `data/items/`, `EnemyData` in `data/enemies/`, `ClassData` in
`data/classes/`. `src/tools/exportgamedata.gd` writes them to
`data/gamedata.json`, which the Flask service reads — that is what lets the
server know your class's HP curve without a second copy of it.

If you change a `.tres`, run `.\export_gamedata.ps1` or the server keeps the
old values. Never edit `gamedata.json` by hand, here or in the API.

**The client asks, it does not tell.** Anything the player benefits from lying
about goes through an endpoint. Taking an item out of a loot bag is a request;
gold and lusion balances come back as totals rather than deltas so a missed
response is corrected by the next one instead of compounding.

**Rank and ownership come from the server, every time.** `Api.role` and
`Api.is_owner` are set from the login and session responses and held in memory
only - never written to `session.cfg`, unlike `Api.is_admin`, which
`CharacterData` mirrors into `account_data` and therefore into the save. A
permission that lives in a file is a permission that can be edited.

They are still only good for hiding buttons. `require_role()` and
`require_owner()` in `app.py` are what actually refuse. The owner panel reads
`Api.is_owner` directly for that reason.

**No local fallback when the server is unreachable.** A kill that could not be
reported is a kill that did not pay, and the player is told so. Rolling loot
locally when a request fails hands the whole exploit back — a client that can
produce its own loot only has to make the request fail.

## Decided, not built: PvP and the world boss

**Where this stands, 19 Oct.** This was written before presence, and two of
the four steps below are done since. Players see each other: presence (0.7.0)
draws every body, name, attack and pet in an area, and the area's monsters
are shared. And where everyone stands is recorded: presence.py writes a sample
of each character every 15 seconds it moved (`position_samples`, api/CLAUDE.md
"WHERE EVERYONE STANDS"), its own table, not a column on `saves`, and nothing
reads it yet. What is left is step 3, damage the server decides - server-owned
hp and server-run monsters, E3_SCOPE.md's step 3 - and then the switch. The
rest of this section is as it was written, for the reasoning.

**The goal:** the owner flips a switch, becomes a world boss, and players can hit
him. It is a good goal. It is also **not a switch**, and the reason is worth
writing down before anybody tries.

`/api/players/nearby` already says it, in its own words:

> *There is no position on the server and no heartbeat carrying one, so "nearby"
> here means "in the same area and online" — which is the honest maximum today
> and is genuinely what a trade panel needs, because **you cannot see another
> player at all yet**.*

That is the whole answer. Players are not rendered in each other's worlds; there
are no remote bodies, no hurtboxes, nothing for a sword to overlap. A PvP toggle
today would be a control wired to nothing — the `unauthorized_seen` bug with a
button on it.

**The ladder, in the order it has to happen:**

1. **Positions on the server** *(done 19 Oct, as presence's samples - see the
   top of this section)*. When written: there were none at all. Not stale ones: none.
   `saves` holds `class_id`, `name`, `level`, `area` and the vitals, and **no
   coordinates**. This was got wrong here once already: a pass added `x, y` to
   the `SELECT` in `/api/staff/user` so the owner panel could stand beside
   somebody, and broke that route outright — `no such column: x`, caught by
   `test_security.py` on the next run. The `x`/`y` that do exist are on
   `pending_teleports`, which is where a teleport is **going**, not where a
   player **is**.

   So this step is a new column pair *and* a heartbeat carrying them — the first
   thing in this project that costs real requests per player per second, which is
   why it waits for the droplet's numbers. The owner panel's **Go to** lands
   beside somebody since 0.7.4 without it: the presence link draws everyone in
   your area where they stand, so the position is your own game's, not the
   server's (`Presence.meet()`).
2. **Remote players rendered** *(done: presence, 0.7.0)*. A body, a nameplate, interpolation between
   updates, and a decision about how many are drawn before it stops being
   affordable. `/api/players/nearby` is the seam and its own comment says so:
   *"the query gains a distance test and the response gains a position, and the
   client does not change shape."*
3. **Damage that the server decides.** This is the one that matters. If an
   attacking client says *"I hit the boss for 40"*, that is E-3 with the stakes
   raised — one modified client deletes the world boss from across the map.
   A PvP hit has to be a server event like a kill: the server holds both
   characters' stats, checks the range against positions it owns, and applies
   the damage itself. Note this needs **server-owned hp**, which today is
   client-written and only clamped (E-9).
4. **Then the switch.** Owner-only, mutually exclusive with god mode, because one
   says "nothing may hurt me" and the other says "everyone may".

**Worth knowing before starting:** step 3 is the same work that would close E-9,
and step 1 is the same work that makes E-3 closable. A world boss is not a
feature bolted onto this architecture — it is what the architecture looks like
once the two oldest open findings are shut. That is an argument for doing it, not
against it, but it is a season rather than an afternoon.

**One thing to decide early, not late:** if players can hit the owner, the
owner's `take_damage()` runs, and that grants defense XP through
`/api/skill/train`. A world boss farming defense off fifty attackers would sit at
the rate cap all day. Whatever step 3 becomes has to answer it — the same
question god mode answered by returning before the XP.

## Known gaps

- ~~The backpack ledger is still whatever the client pushes on save.~~ Closed:
  the bag and the bank are the server's, every drag, bin and pile a request of
  its own, and a save carries neither. See "The bag is the server's".
- ~~`has_active_revive` in `player.gd` is never set true.~~ Closed — the flag
  and its unreachable branch are gone. The real revive is `gameover.gd`'s,
  after the server has been paid. The ordering the dead branch needed is
  recorded where it was, in case a token-style revive is ever added.
- **A paid revive lands in town**, at its usual spawn, as every login does.
  Decided by the owner on day 1. `GameState.reviving` was set "so the world
  can put the player back at `death_position`" and nothing ever read it; it is
  gone, so nobody builds on the promise.
- ~~`gamestate.gd` declares eleven signals that are never emitted or connected.~~
  Closed. There were thirteen, not eleven, which is its own small lesson about
  counts written down by hand. All removed — `gamestate.gd` is now the four
  transient values something actually reads. The signals are in git if
  multiplayer wants a starting point, though one designed around a real
  listener will fit better than one designed around none.
- ~~The boss scene has no script.~~ Closed — `bossarena.tscn` runs `boss.gd`,
  and the arena's portal runs `fieldportal.gd`.
- 37 sound ids, 32 wired to call sites, 2 audio files (`audio/ambience/firepit.ogg`,
  and `audio/sfx/teleport.ogg`, the first id filled). The audio is authored
  in-house, so the slots exist and fill one at a time.
- `ItemRegistry.FALLBACK_ITEM_ID` is `"error_item"` and no `error_item.tres`
  exists, so an unknown id returns `null` rather than a visible placeholder.
  Not a bug — but adding that resource changes what `ItemStack.from_dict()`
  returns for a bad id, so the test that covers it asserts "never that item"
  rather than "null" on purpose.
- The test suite covers agreement and arithmetic, nothing that moves.
  `player.gd`, `baseenemy.gd` and the whole UI layer are still boot-and-read.
  `baseenemy.gd` is 116KB, `player.gd` 110KB and `characterdata.gd` 65KB —
  each roughly double what this line said when it was written, which is the
  argument for the seams below rather than against measuring. The
  pure stat maths came out into `PlayerStats` and the pet mechanics into
  `PetController`; the floating-label feedback is the next seam. `player.gd`
  still owns `active_pet_id`, because CharacterData persists it per slot and
  ServerStorage puts it on the wire — moving it would mean changing the save
  format to tidy a file.
- **`ObjectDB instances leaked at exit` on every test run is expected** and has
  not been chased. The suite quits a whole project from a bare scene while the
  autoloads are mid-flight. It is noise, not a failure — but it is noise on a
  green run, which is exactly the kind of thing that trains you to skim.
