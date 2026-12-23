# Guide: items and economy

Covers gear, drops, mythics, the bag and bank, shop, gold, levels, fishing, cooking.
Search this file for a heading; do not read it whole.

<!-- The sections below are moved word for word from CLAUDE.md (0.194.5). -->

### to_save_array() is fixed-length, and an empty one is normal

`InventoryContainer.to_save_array()` appends `null` for every empty cell so
positions stay stable across a save and load. Two consequences:

- `.size()` is the number of cells, never an item count. For the backpack that
  is **30**, not 20 — see the next entry.
- An empty array is a legitimate state, not a corrupt one. `gameover.gd`
  assigns `[]` outright when you decline a revive, and a fresh character starts
  the same way.

### The hotbar's keys are the backpack's cells 20-29

The keys hold items. Dragging a potion onto key 1 moves it out of the bag, the
way equipping moves a piece onto the character, and the server stores it as a
`carry_items` row at position 20. It used to be an item id pointing *into* the
bag, so the same potion was drawn twice; the gold "linked" tint, the "Linked
from inventory" tooltip, the drag that cleared a reference and the trash that
refused a key all existed to explain that, and all went with it.

The backpack's `InventoryContainer` owns the keys, which is what makes every
endpoint's answer land on them for free — but it means three things are not
what they look like:

- **`slots` is every cell, `capacity` is only the grid.** `slots` is the twenty
  grid cells then the ten keys, and `slots[i].slot_index == i` for all thirty.
  Anything meaning "the bag" — a drop in a gap, `set_slot_type()` — loops to
  `capacity`, not `slots.size()`.
- **A key's parent is not its container.** It is a child of the hotbar's row.
  Ask `slot.home_container` for "the container that saves this cell"; the trash
  does, and falling back to `get_parent()` there deletes the item from the
  screen without telling the save.
- **The keys can arrive before the hotbar does.** The HUD loads the bag, then
  attaches the hotbar. Cells past the grid wait in `_unattached_tail`, go out
  again on a save, and are handed over on `attach_remote_slots()` — which is
  all or nothing, because a missing key would shift every later one a cell left.

The server's half is two rules, both in `write_inventory()` and
`_add_to_backpack()`: an array replaces the bag always and a key only if it
reaches it, and nothing is ever *placed* on a key. `consume`, `equip` and
`bank/items` take the cell used as `position`, because with the keys in the
same rows "the highest cell holding it" is usually a key.

### A quicker game: regen, the curve, gold (0.118.0)

The owner: "we need to speed up the game even more look into what we can
advance", and of the plan, "they all sound good to me lets do it". The game
half of 0.117.0's plan was 0.117.0; these three are the numbers the server
reads, so they ship together, **the server first**.

- **Regeneration twice as fast** (`PlayerStats.REGEN_PERCENT_PER_SECOND`
  0.0167 -> 0.0333, an empty bar in about half a minute;
  `REGEN_MINIMUM_PER_SECOND` 1 -> 2). The server's heal check allows what
  gamedata.json says, so a game on these numbers against a server on the old
  ones has every honest heal past the old rate clamped.
  `_test_every_exported_constant()` now holds all three regen numbers in
  gamedata.json to the game's - "stats" was a source with no rows.
- **A gentler curve** (`GameConstants.XP_GROWTH` 1.27 -> 1.22): level 10 in
  about three quarters of an hour, 16 in about two, 22 in about four and a
  half (it was eight). The server derives each level's need from the level,
  so nothing stored changes. `_test_the_game_has_a_pace()` and the API's
  test_pacing.py hold the new hours.
- **Twice the gold** (`BaseEnemy.GOLD_BASE_UNIT` 1 -> 2): 26 a tier-1 bag on
  average, every tier doubling with it. Prices are unchanged, so each band
  is about half as long and its next set about half as many hours of it -
  the same gear at the same level as after the 5 Oct price pass
  (test_pacing.py: 2.5 to 4.5 hours a set).
- **gamedata.json was edited by hand** for the four numbers: the exporter is
  an EditorScript and does not run headless. The suite's agreement checks
  are what prove the file matches; the next export from the editor writes
  the same values.

**And waystones (the same 0.118.0).** The owner approved "waystones" with the
plan, then their design and picture: "yes looks good". Pictured:
waystones_0118.png. `src/world/waystones.gd` (preloaded, no class_name):

- **Seven in the Big Field** (`STONES`): the Crossroads (within the map's
  reveal, `WorldMap.SEEN_RADIUS`, of the arrival - lit as you arrive) and
  one where each wing begins: the furthest point along the walk from the
  Crossroads into the wing clear of walls and 250 px or more from every
  monster placed (worked out from tools/maps/bigfield_build.json). The
  teleport portal's art (art/teleport, his) at the arrival portal's 1.5x,
  standing on its foot so it y-sorts; added under ysortworld/props by
  `add_to()`, which AreaRegistry calls for every area (only the Big Field
  gets any) - not in the scene, so the built scene is unchanged.
- **Lit is the map's**: `is_lit()` / `Stone.found()` - the stone's map tile
  has been explored (`WorldMap.is_seen`). The explored map is already saved
  with the character on the server, so nothing new is stored. Unlit: dark
  (`UNLIT_TINT`), still, "Waystone"; lit: the portal plays, "Waystone - The
  Chasm" in cyan. A stone repaints on `WorldMap.explored`.
- **Travel** (`travel_to(tree, id, area)`): refused in words for a stone
  not found, or from an area not in `FROM` (town, the Field, the Big Field -
  never a minigame or boss room). Starts `Travel`, a child of the player:
  "Travelling to The Chasm" and a bar for `CHANNEL_SECONDS` (3); moving more
  than `MOVE_SLACK` (6 px), being hit (`took_damage`) or falling stops it
  and says why. Then `Travel.jump()`: the teleport sound and
  `AreaRegistry.go_to(AREA, at + ARRIVE)` - placed in the Big Field (camera
  snapped), or travelled there from elsewhere and landed on the spot.
  Position is the game's, so the server is not asked.
- **Inner classes see the script's constants, not its static functions**:
  the rules live in `Stone.found()` and `Travel.jump()`, and `is_lit()` /
  `land()` call them. `jump_with` is the suite's seam (a finished trip calls
  it instead of changing scenes).
- **The map** (mapscreen.gd): pins of kind "waystone" (the teleport's two
  rings), cyan when found and grey when not; a click on one (a press that
  dragged under `CLICK_SLACK`) is `_click_pin()` -> `travel_to_waystone()`,
  which shuts the map or says why on its footer. And `waystonerow`, above the
  footer: "Waystones:" and a button each, shown where they can be reached
  from, a stone not found greyed - so town, whose map has no Big Field
  pins, can still travel.

`_test_the_waystones()` (testrunner_10): the spots against the plan's floor
and the placed monsters, the Crossroads' reach of the arrival, unlit and lit,
the refusals, the stand-still stopped by a step and by a hit, the trip, the
map's row and buttons. Watched fail with every stone lit and with moving
ignored.

### Rarity is a tier's name and colour, and it is drawn everywhere

`GameConstants.RARITY_NAMES` and `RARITY_COLOURS` give every item tier a word
and a colour: Common (iron grey), Uncommon (jade), Rare (cobalt), Epic
(amethyst), Legendary (ember), Mythic past that. The colours are the gear
materials, so an ember piece, its name and its bag's glow are one orange.

- **Every slot** that inherits `InventorySlot` - backpack, bank, loot bag,
  shop, hotbar, equipment - frames uncommon and up in that colour. The frame
  is built in code (`_build_rarity_frame`) and sits under the stack count.
  Common draws no frame: outlining most of what a player owns marks nothing.
- **The tooltip** colours the name from uncommon up and adds a rarity line.
- **A loot bag on the ground glows** for epic or better, in the colour of its
  rarest item (`lootbag.gd`'s `rare_tier_of`; a pet counts as legendary, coins
  never count). It replaced `petbeam`, a flat Line2D that lit only for pets.
  **Ordinary blending, not additive**: added light went pale cyan over water.

The loot bag panel fits its items (`rows_needed`, no 200-pixel scroll area),
packs its cells like the inventory's, shows stack counts at a readable size and
has **Take all**, which walks the cells in order, skips a cell that will not
fit (409) or is already gone (404), and stops on anything else.
`take_request` is the suite's door into a take.

**Nine cells, and the server's `LOOT_BAG_CAPACITY` must match.** It was six,
coins came first, and a boss bag's coins, gear, potion and pet ran past it -
the server cut the tail, which was the pet. See the API's CLAUDE.md, "Loot".

### Amulets add to the character, and the server has to count it

Fifteen amulets in `data/items/amulets/`, four families, and **the family is
the colour**: green is Vitality (`bonus_max_hp`), blue is Arcana
(`bonus_max_mana`), crimson is Fury (`bonus_damage_percent`), purple is Ward
(plain `armor_value`). Lesser / plain / Greater / Exalted are tiers 2-5 at
levels 5/10/16/22 (Vitality starts at 3). The plainest pack icon of a colour
is the lowest tier. The five plain tier amulets (iron..ember) are unchanged.

- `ItemData` carries the three `bonus_*` fields; 0 means none, so they are
  absent from every other .tres. The exporter refuses a negative bonus, a bonus
  on something with no equip_slot, and a damage percent over 100.
- **`Player._recompute_max_stats()` adds worn health and mana; the server's
  `gamedata.max_stats_for()` adds the same.** They must agree: the status route
  clamps hp to the server's maximum, so a bonus the server could not see would
  be taken away on every save. That is why the bonuses are in gamedata.json.
- **`refresh_gear_stats()` is the only place a gear change clamps hp and
  mana**, and it never raises them: putting an amulet on lifts the ceiling, not
  the health. `_recompute_max_stats()` must never clamp, because it runs
  through the `level` setter in the middle of `load_character_state()`, before
  hp has been read. `equip()`, `unequip()` and `CharacterData._apply_equip_result()`
  call it.
- **Fury multiplies** the skill multiplier in `get_damage_multiplier()`, which
  every class's hit and the pet's shot go through. `PlayerStats.gear_damage_factor()`
  floors a negative percent so a hit can never heal.

`_test_amulets_carry_their_bonus` holds the fifteen files against gamedata.json
(re-run the exporter after changing one) and the maths on a warrior built
outside the tree; the API's `test_gearbonus.py` holds the server half.

### The pace: element bands, the level curve, slimes and the finale

**Eight hours to level 22** at about five kills a minute in the band that
matches your level. `GameConstants.XP_BASE` 1,250 and `XP_GROWTH` 1.27 (was
100 x 1.15); no level cap by design. `_test_the_game_has_a_pace` recomputes
the hours from the .tres files and fails if they drift.

| Band | Levels | Elements | Drops up to | Normal health | Normal hit |
|---|---|---|---|---|---|
| 1 | 1-4 | light, wind | iron | ~270 | ~14 |
| 2 | 5-9 | water, ice | jade | ~400 | ~20 |
| 3 | 10-15 | earth | cobalt | ~600 | ~28 |
| 4 | 16-21 | fire | amethyst | ~925 | ~40 |
| 5 | 22+ | dark | ember | ~1,400 | ~55 |

- Each element's normals were scaled together, so the families keep their
  spread and health still climbs light < wind < water < ice < earth < fire <
  dark. XP and attack XP scaled with health (about 0.37 XP a point), so skill
  XP per second of fighting did not change. The plain bush mage is earth and
  the plain fire sprite is fire; the bush sniper and electric sprite are
  specials outside the bands.
- **Normals' pet odds are held at 1 in 216 at best** (`pet_odds_override`) so
  a band-5 mob does not drop pets like a boss.
- **`bushmage.gd` now uses `projectile_damage`**; every mage used to hit for
  `attack_power` 8. So do the bosses now - see "Bosses hit for their band".
- **Slimes are placed as larges** (`<element>slimelarge.tscn`). A large
  copies itself once and each large bursts into four smalls at half health: two
  larges, then eight archers. `EnemyData.split_into` names the small, and
  `_spawn_slime()` gives a twin the large's data and a small the split_into
  data (it used to be poisonslimesmall for every element). Large = 2x the
  band's normal health, small = a third, arrow = three quarters of a hit. The
  large grants nothing; the exporter credits the small with 8 placements per
  placed large, which is its kill ceiling on the server.
- **A splitting large emits `died` before its hitflash await**, so the
  respawner brings it back (it never did) and the signal cannot be lost.
- **The Crowned is the finale**: 13,800 health, tier 6, and the arena's
  victory door now leads to its room (`boss_entrance`); that room's ladder goes
  up to the field. Fire boss 9,200.

### Every tier from jade up carries a bonus, and legendary is rare

Loot is rewarding past its armour or damage number. Iron is Common and plain;
from jade up every piece adds a bonus that grows with the tier (the
`bonus_*` fields from the amulets):

| Gear | Bonus | Jade | Cobalt | Amethyst | Ember |
|---|---|---|---|---|---|
| Plate set (helm, chest, legs, boots, shield) | health | +20 | +40 | +65 | +100 |
| Cloth set (hood, robe, trousers, slippers) | mana | +24 | +48 | +78 | +120 |
| Each weapon | damage | +2% | +3% | +5% | +8% |

Plain amulets and rings (iron to ember) add a little of all three plus their
armour, the all-rounders; a ring never gives more than the amulet of its tier,
and **each bonus family must still beat the plain amulet of its tier at its own
stat**, or the specialist becomes the vendor loot.

**Legendary (ember) is rare**, through `tier_odds`, which may carry zeros:
dark-band normals put ember on 3% of their item slots (about one an hour at
five kills a minute); the fire boss and the Crowned are `(0, 0.25, 0.75)` from
tier 6, so legendary 1 in 4; the other five bosses never drop ember (amethyst
35%, cobalt otherwise). Zeros keep `max_loot_tier` - and with it gold and pet
odds - where it was. `_test_better_loot_carries_more` and the API's
`test_rewards.py` hold both halves.

### The store sells iron to amethyst; ember is found

Decided by the owner on day 1, so a player farming one band can save up for
the next band's set. `generalstore.tres` stocks every potion, the fishing
worm and the iron to amethyst rods, and every weapon and armour piece from iron
(tier 1) to amethyst (tier 4), bonus amulets included, at its value
(`price_multiplier` 1.0). Ember, the ember rod and the boss trophies stay
drop-only.

- **Every potion since 0.25.4.** The store sold the tiny, small and medium
  ones (levels 1, 5, 10); the large (16) and greater (22) were drops only.
  The owner: "need to unlock all of the potions we set up". Asked the same
  day whether ember and the mythics should go on the shelf too, the owner
  kept them drops ("Only the potions"). The game's shop test and the API's
  `test_pacing.py` / `test_economy.py` hold all fifteen, at value.
- **The mythic weapons are free (0.69.0).** The owner: "add mythic weapons to
  the shop marked as free so new players can use free"; asked how, "Real ones,
  free, any level". `ShopData.free` lists the Meteorite, the Double Axe and
  Dynamite, and all three are worn from level 1 (`required_level` was 22).
  The server's rules (`/api/shop/buy`, `gamedata.is_free()`):
  - **One each per character**, counting what it carries and wears and what
    its account's bank holds. The panel shows them first under "Free", priced
    "Free", with Take instead of Buy.
  - **The plain catalogue piece, never rolled.** A dropped mythic always rolls
    (`meteorite~d104p96`), so the plain id is the free one: no vendor buys it,
    no trade takes it, and the Sell list leaves it out (`free_ids` in the
    catalogue answer). A drop still sells and trades as before. Throwing the
    free one away and taking it again re-rolls nothing. An owner grant of the
    plain id ("plain") is the free piece too.
  - **Lost on a full death like any worn gear**; the shop gives another.
  - The healer has no mythic, so there is none for it.
  The exporter refuses an id that is both free and in `stock`.
  `_test_the_shop_gives_the_mythics_away`; the API's `test_economy.py` holds
  the server half.

- **Anyone may buy any piece; it is worn at its level.** The row says "Lv 5"
  before you pay, and the server's equip check refuses it until then.
- **The next set is about six to eight hours away** (it was three to four
  until the 5 Oct price pass below). At five kills a minute in the band you
  are in, a jade plate set (9,168) is 7.5 hours of iron-band gold, cobalt
  (23,840) 6.5 hours of jade-band gold, amethyst (61,840) 6.1 hours of
  cobalt-band gold; each cloth set is within half an hour of its plate set.
  The API's `test_pacing.py` measures it through the real kill roll.
- **The 5 Oct price pass.** The owner: a few lucky kills or a good fishing
  trip made the old prices trivial, and a cooked fish cost about four times a
  potion for every point either healed. Every weapon, armour piece, amulet and
  rod doubled (`value` in its .tres); every potion quadrupled, which puts a
  potion within a fifth of the cooked fish of its tier per point healed, at
  every tier. Worms, fish, gold, lusions and pets did not change. Gold drops
  do not read item values (`GOLD_TIER_RATIO`), so prices are a pure sink, and
  the trade tax (5% of `value`) moved with them.
- **The shop buys** (5 Oct, the owner: "we should be able to sell items to
  the shop"). Every piece of a tier is the same piece, so a second jade sword
  was worth nothing to its finder. The panel has Buy and Sell under the purse;
  Sell lists the backpack cells the shop will take, at `sell_prices` from the
  catalogue answer, with Sell 1 and Sell all on a stack. A sale is
  `POST /api/shop/sell` with the cell and the item seen in it; the answer's
  purse and bag are drawn, and a `409` adopts the `resync` and redraws. Ember
  and mythic gear ask twice ("Sure?"). `ShopData.sell_multiplier` is 0.05:
  selling mints gold, gear drops are worth seven or eight times an hour's coin,
  and at 0.1 a player selling everything reached the next set in about four
  hours, undoing the price pass the same day. `_test_the_shop_buys`; the API's
  `test_economy.py` and `test_pacing.py` hold the server half.
- **A price edit is an export.** The store and the trade tax read
  gamedata.json, not the .tres, so an edited `value` that is not exported
  shows one price and charges another. `_test_the_export_carries_every_price`
  fails until the exporter runs, and holds the potion-to-fish rule.
- **One shelf per band.** `show_catalogue()` starts a heading whenever
  `shelf_of()` changes, so the stock is listed potions first, then fishing
  ("Fishing · rods and worms": a rod is any id ending `fishingrod` and the bait
  is `FISHING_BAIT_ID`, the same rules the pond uses), then tier by tier. A heading reads "Jade  ·  the Water and Ice lands  ·  level 5": the
  material (`GameConstants.TIER_MATERIALS`), the lands that drop it
  (`TIER_ELEMENTS`, through `tier_lands()`) and the level.
- **`TIER_ELEMENTS` must agree with the enemies.** If an element moves band,
  its normals' `max_loot_tier` and this table change together; the suite reads
  every normal enemy and fails on a mismatch.
- **A placed monster's leash is read through `BaseEnemy.authored_leash()`
  (0.69.2).** The exporter runs in the editor on placeholders that never ran
  `_init()`, and the bush mage's 1,500 is set there - so an editor export
  wrote the field mages as 400 and a running one 1,500. A class that sets its
  own leash names it `const CHASE_LEASH`; a placement's own number wins.
- **The server sells from `gamedata.json`, not from the .tres.** After
  changing the stock, re-export, copy the file to the API and restart Flask.
  Until then the suite fails "data/gamedata.json carries the same stock".

`_test_the_store_sells_the_next_set` holds the game side.

### Dropped gear rolls its stats, and the roll is in the id

The owner, 5 Oct: "random stats on all items because it gives loot a better
value if a rare max roll". Every stat a dropped piece of gear has - damage,
armour, max health, max mana, the damage bonus - rolls on its own when it
drops, 85 to 115% of the number in its .tres, most often near 100 (a
triangle peaked at 100: six stats in ten land within 5 of it, and 113% or
more is about one in seventy). One drop in a
hundred is **Perfect**: every stat at 120%, "Perfect" in front of its name.
Gear bought from the shop rolls the same way, at the till. The numbers are
`GameConstants.QUALITY_*`, exported; the server rolls (`gamedata.roll_quality`
at the bag, the mythic and `/api/shop/buy`).

- **The roll is part of the item id**: `jadechest~a104h96` is a Jade Cuirass
  with armour at 104% and health at 96%. `QUALITY_MARK`, then a letter from
  `QUALITY_FIELDS` and a percent for every stat the piece has, in that order.
  Every cell, bag entry, trade row, hotbar key and the equipment map already
  hold an id, so a rolled piece is moved, worn, banked, traded and sold by the
  paths that exist, and the server's "the item the game saw in that cell"
  check covers the roll too. **Never change a letter** once a piece has
  dropped: every stored roll is spelled with them.
- **`ItemRegistry.get_item()` reads it.** For a rolled id it hands back a COPY
  of the .tres (`rolled_item()`, cached, so one id is one object) with
  `item_id` the whole rolled id, every rolled stat already scaled, `base_id`
  and `rolls` filled in. So `player.gd`, the Gear window, the tooltip's
  comparison and everything else that reads `damage` or `bonus_max_hp` gets
  the rolled number without knowing a roll exists. `split_roll()` is as strict
  as the server's `split_variant()` - every stat once, in order, 85-115 or
  all 120 - and a malformed roll is an unknown id.
- **The rounding is integer and halves up, on both sides**
  (`ItemRegistry.scale_stat`, `gamedata.scale_stat`), because the server
  derives max health from the same rolled numbers; a float rounding one way
  here and another there is a point of health apart and a clamp on every save.
  Both suites hold one table of pairs; change one side and both go red.
- **Ask `catalogue_id()` for anything keyed by the catalogue.** A rolled
  piece's `item_id` is not a key of the shop's `sell_prices` or of anything
  else built from the .tres files; the Sell list reads the price by
  `catalogue_id()`. A roll changes what a piece does, not what it is worth:
  `value` is the .tres's, so the shop pays the same for any roll and the trade
  tax is the same.
- **Where a roll shows**: the tooltip puts each rolled stat's percent after it
  ("21 Damage (107%)") and the rarity line says "Quality 104%" (the rolls
  averaged); the trade window says the quality on the row and the stats in its
  tooltip. A Perfect piece is gold: its name, a frame a pixel wider on its slot
  at any tier, and the glow of the bag it drops in (unless that bag holds a
  mythic, whose red is the bigger news). Selling one asks twice.
- **On the shelf, "?"** (the owner, 5 Oct: "item stats say ? and are revealed
  upon buying in shop only"). The shop lists the catalogue piece at its
  price; `/api/shop/buy` hands over a roll of it, at that price whatever it
  rolls, so an average purchase is still the catalogue piece. Hovering a
  shelf row shows "? Damage" and the like and no comparison
  (`show_for_stack(..., on_the_shelf)`, `ItemTooltip.rolls_when_bought()`);
  the purchase line says what it rolled ("quality 104%", or a Perfect), in the
  shop and over the player. A Sell row is something you own, and shows its
  own numbers.
- **The owner's item menu** has "Gear stats": plain at 100% (the only way to
  have one now), rolled like a drop or a purchase, or Perfect (`quality` on
  `/api/staff/grant`: plain, roll or perfect; the server still reads the
  first build-3 game's "store" as plain).
- **Small numbers barely move.** 85% of a 1% damage bonus is still 1%, and an
  iron boot's 3 armour is 3 from 85 to 115; only a Perfect makes it 4. The
  roll matters from the middle tiers up, where the numbers are big enough.
- **Build 3.** A build-2 game reads a rolled id as the error item, so the
  wire build went up (`Api.BUILD`, the API's `CURRENT_CLIENT_BUILD`). Raise the
  server's minimum to 3 once the new game is out.

`_test_quality_rolls`; the API's `test_quality.py` holds the server half.

### Armour resists an element, and the roll is in the id too (0.11.0)

The owner, 7 Oct: "add resistance to armor with a ? random roll also in the
shop", "i want elements to do something". Every monster already deals its own
element; now every piece of **armour** - anything worn that is not a weapon,
helm to amulet - rolls one of the seven lands' elements and a percent, wherever
its stats roll (a drop, the till, the owner's "rolled" and "Perfect" grants).
The numbers are `GameConstants.RESIST_*`, exported; the server rolls.

- **Never a weapon, and nothing about a player's own damage.** The owner, the
  same day, on giving weapons an element: "the main goal should be to keep
  players damage consistent with attack level and gear". Elements defend; there
  is no matchup chart. Environmental hazards may come later, and would be one
  more source of elemental hits for this to cut.
- **The last part of the rolled id**: `jadechest~a104h96r605` resists fire
  (`Element.Type` 6) by 5%. `RESIST_LETTER`, one digit of element, two of
  percent, after every stat. **Never renumber `Element.Type`** or change the
  letter: every stored roll spells the element with that digit. A piece from
  before 0.11.0 has no `r` part and resists nothing; it is still read.
- **The ranges** are by tier (`RESIST_RANGES`): iron 2-5, jade 3-7, cobalt
  4-9, amethyst 5-11, ember 6-13, past the table its last row. Evenly across
  the range, the element evenly from `RESIST_ELEMENTS` (the seven lands; not
  lightning or poison). A Perfect piece resists at the top of its range.
- **Matching pieces add up, to `RESIST_CAP` (50%)**, and take that share off
  a hit of that element only. `Player.damage_taken()` is the arithmetic, and
  `take_damage()` lands what it says: the defense tier, the armour, then the
  resistance, each multiplied with what the one before left, `maxi(1, ...)`
  under all three. A physical hit is armour's alone. Seven ember pieces of one
  element at 13% are 91%, held to 50%, so a hit is at most halved by it.
- **`ItemRegistry.split_roll()` reads it** (`read_resist()`), as strictly as
  the server's `gamedata._parse_variant()`: armour only, an element from the
  list, inside the tier's range, two digits of percent, last, once, and the top
  of the range on a Perfect. Anything else is a malformed roll, the unknown id.
  `rolled_item()` sets `resist_element` and `resist_percent` on the copy;
  `resistance_text()` says "Resists fire 5%".
- **Where it shows**: its own line in the tooltip; on the shelf "Resists ? -
  one element, 3-7%", since the till rolls it with the stats; the purchase line
  ("quality 104%, resists fire 5%"); and the Gear window's **Resists** row,
  strongest first (`Player.resistances()`): the top two and a count, "Fire
  18%, Ice 5% +1", with the whole list as the row's hover text
  (`RESISTS_SHOWN`). Three ember elements at 13% made the window 6 pixels
  wider than the column it sits in.
- **The server only carries it.** Damage a player takes never reaches the
  server, so nothing there reads a resistance but the parser and the roll; a
  resistance changes no price, no maximum and no combat bound.
- **Build 4.** A build-3 game reads a resisting id as a malformed roll, the
  error item, exactly as build 2 read a quality roll - so `Api.BUILD` and the
  API's `CURRENT_CLIENT_BUILD` are 4. Raise the server's minimum to 4 once
  0.11.0 is out.
- **Found while here, 7 Oct**: `_roll_suffix` ended in `$`, which in PCRE also
  matches before a final newline, so `"ironsword~d107\n"` read as the 107 roll
  - a second spelling of one piece. It is `\z` now. The server had the same
  hole and Unicode digits through `\d`; both sides' malformed lists hold them.
  And `spikedoor.gd` passed `&"physical"` to `take_damage()`'s int element, a
  type error the first time a door is given contact damage (none is yet).

`_test_armour_resistance`; the API's `test_quality.py` Q-8 holds the server
half, and both name the same malformed spellings.

### Gear bonuses are shown

- **The Gear window sums them**: Health / Mana / Damage from gear, from the
  character's own `equipped_bonus()` - the sums its maxima and hits use - as
  "+150" in green, or a dash for none (not "+0").
- **A tooltip over gear compares it with what is worn in that slot**: a
  heading ("Compared with your Cobalt Cuirass:" or "Nothing worn there yet:")
  and one row per stat that would change, gains green and losses red, in the
  tooltip's `statscontainer` rows the scene always had and nothing filled.
  Not shown for the piece on the doll itself, for gear this class can never
  wear, or with nobody playing; a level requirement does not hide it.
- **The tooltip fits itself** (`reset_size()`) each time it is shown. It used
  to keep the size of the largest thing it had held and end every tooltip in
  a rule with an empty band under it.

`_test_gear_bonuses_are_shown` holds the panel, the arithmetic and each case.
Gear over an **empty** slot gets the heading alone ("Nothing is worn there yet -
all of it is a gain."): against nothing, every row is the stat line again.

### Mythic weapons worth the wait, and the axe spins up (0.11.9)

The owner, 8 Oct: "mythic weapons need a power buff they are pretty weak for a
super rare drop", and "double axe needs to speed up when left deployed".

- **Why they were weak.** A mythic rolls quality like any drop (85-115%, a
  Perfect 120%), and the Double Axe was 110 against the Ember Sword's 100,
  with 9% against 8%. An ember sword rolled 110% or better matched it, and a
  Perfect ember sword (120) beat it - for a drop of one in 20,000 from the
  dark band.
- **Now 1.4 times ember, and 15%.** `doubleaxe.tres` 140, `meteorite.tres` 53,
  `dynamite.tres` 23; `bonus_damage_percent` 15 on all three. The Meteorite
  and Dynamite are the axe's share of their class's dps, as the API's
  `test_equipment.py` requires (52.5 and 23.3). A warrior's hit with the axe
  ((24 + 140) x 1.15) is about 1.4 times an ember sword's ((24 + 100) x 1.08),
  and about 1.2 times a Perfect one's.
- **The axe spins up** (`spinningaxe.gd`, SPIN UP). Left spinning, its rate
  climbs evenly from 1x to `SPIN_MAX_RATE` (2) over `SPIN_RAMP_SECONDS` (4),
  and holds. Each tick is still a tick's share of a swing, so the cuts a
  second double, and `spin.speed_scale` follows so it looks faster. Recalling
  it puts the picture back to 1x; every throw starts at 1x. The first tick
  still lands `TICK_SECONDS` after it stops (the step's rate is the rate at
  its start), so the old tick check is unchanged.
- **The server's books allow for it.** The exporter writes `SPIN_MAX_RATE`
  as `combat.classes.warrior.axe_spin_max_rate`, and the API's
  `combat_bounds()` bounds a warrior with the axe at a pass plus
  `(1 + axe_spin_max_rate)` swings a second (it was 2 a swing). **The API's
  gamedata.json has to go out first**, or a warrior with the axe left
  spinning is written down as too fast. The books only watch, but it is a
  false line on an honest player.
- The Boss Sim on the site models it the same way (`AXE_SPIN_MAX`,
  `AXE_SPIN_RAMP`, a new target a new throw), and its test holds the numbers
  to this file.
- Tests: the mythic section's SPIN UP checks (lands at 1x, about four cuts in
  the first second, eight a second at the top, each still a tick's share, the
  picture's speed, a recall and a new throw back at 1x) and the books' check
  that the exported rate is the game's.

### The Meteorite burns and Dynamite chains (0.12.0)

The owner, 8 Oct: "dynamite douse not feel that special or meteor". Offered a
list: "i want the meteor to be bigger yes leave burning crator with fire damage
knock back is a bad idea chain reaction sounds cool", and "fire effects on the
ground where meteor hits". Nothing in this is knockback.

- **The meteor is twice as wide**: `Meteor.HIT_RADIUS` 44 (was 22, against
  the stalagmite's 18), and `meteor.tscn`'s shape with it. The crater mark,
  flash and ring are drawn from the radius, so they grew too.
- **The crater burns** (`src/projectiles/burningcrater.gd`, `BurningCrater`,
  built in code like Blast and spawned by `Meteor._impact()`): for
  `BURN_SECONDS` (2.5) flames rise out of it (Blast's puff, shrinking as it
  rises, and squares for sparks) over an additive orange glow on the floor;
  every `BURN_EVERY` (0.5) every enemy in it takes `BURN_SHARE` (a fifth) of
  the meteor's hit as `Element.Type.FIRE`. Five bites, so a meteor's hit
  again for whatever stays in the fire. The bites go by their own times
  (`_bites`), so a long step still bites as often as it should and never
  after the end.
- **One fire at a time per enemy.** Casts overlap at one spot; an enemy burns
  from the crater that burned it last (meta `&"burning_by"`, an instance id)
  until that one goes out. So the most fire any enemy takes is a fifth of a hit
  every half second, which is what the books allow.
- **Dynamite chains** (`dynamite.gd`, CHAIN REACTION). A blast sets off every
  LIT stick within `CHAIN_RADIUS` (42: the blast's reach and half again, so a
  double throw's two sticks, 40 apart, chain) `CHAIN_DELAY` (0.1) later - a
  ripple - and a stick set off that way hits `CHAIN_BONUS` (25%) harder with a
  bigger fireball; its blast sets off the next. Sticks in the air do not
  chain. **The fuse went from 0.9 to 1.2**, longer than the tank's
  `dynamite_cooldown` (1.0): at 0.9 a stick was gone before the next landed,
  and nothing could ever chain. Now every second stick thrown at one spot is
  set off by the first, and a quicker tank chains three.
- **The books allow for both**: the exporter writes `meteor_burn_share` and
  `meteor_burn_every` on the mage's combat row and `dynamite_chain_bonus` on
  the tank's; the API's `combat_bounds()` adds the burn to a Meteorite mage's
  rate and multiplies a Dynamite tank's biggest hit and rate by the bonus.
  **The API's gamedata.json goes out first.**
- Item descriptions say so; the Boss Sim on the site models the burn on the
  boss being hit and the chain as groups of `1 + floor(fuse / throw period)`.
- Tests: the meteor section (twice as wide and its shape matching, two
  enemies paid XP, the crater as wide as the hit, flames and glow, a fifth a
  bite as fire, nobody pushed, two craters biting once, five bites then out,
  the next crater taking over), the dynamite section (a blast sets off the lit
  stick beside it a beat later and 25% harder, not the far one, not one in
  the air, not one already gone; the fuse outlasts a throw; a double throw's
  sticks are in chain range) and the books' check of the exported numbers.

### Dynamite's scorch smoulders (0.13.0)

The owner, 8 Oct: "we need some sort of bonus damage for tnt like a field
effect".

- **Every blast leaves its scorch smouldering** for `Dynamite.FIELD_SECONDS`
  (1.5): smoke rolling up and white-hot sparks spitting out over a deep red
  glow, and every `FIELD_EVERY` (0.5) whatever stands in it takes
  `FIELD_SHARE` (15%) of the stick's plain hit (not a chained one's) as fire.
  Three bites, nearly half a stick again: about a quarter more damage a second
  on one target with the double throws and chains counted, and every enemy in
  the scorch takes it.
- **It is `BurningCrater`, configured**: `spawn_smoulder()` sets `bite_share`,
  `bite_every`, `lasts`, the look (`smoulder`, named "smoulder") and its own
  one-at-a-time mark, `&"smouldering_by"`, apart from the meteor's
  `&"burning_by"` - a mage's crater and a tank's scorch are two players'
  fires, and each is bounded on its own player. A chain's overlapping scorches
  do not stack. The meteor's crater keeps its constants as the defaults.
- **The books allow for it**: the tank's combat row carries
  `dynamite_field_share` and `dynamite_field_every`, and the API adds the
  smoulder to a Dynamite tank's rate. The API's gamedata.json goes out first.
- Tests: the scorch is left as wide as the blast, smoke and sparks, a bite of
  FIELD_SHARE, not outside it, its own mark, FIELD_SECONDS of bites then out;
  and the exported numbers.

### Bigger Dynamite, a bleeding axe and the meteor's vortex (0.14.0)

The owner, 8 Oct: "dynamite needs a bigger blast radios need to be able to
throw faster and use tank ring i feel like 1 by its self is not enough to be
impressive"; of all three, "each weapon is unique but i want them to be
powerful but balanced i mean the odds of getting one might aswell pay for";
"we need to add a effect to double axe also to give it that feel mind you
there will be much more difficult enemies later in the game so they may feel
over powered now but i expect them to prove their worth"; and "can you add a
fire vortex around the meteo when it falls to really draw out that final
fantasy effect".

- **Dynamite** (`tank.gd`, DYNAMITE SETTINGS, which has the before and after):
  the blast is the meteor's 44 (`Dynamite.HIT_RADIUS`, was 28, and
  `dynamite.tscn`'s shape), the chain reaches 66 (`CHAIN_RADIUS`, was 42) and
  the smoulder follows the blast. A throw every 0.75 s (`dynamite_cooldown`,
  was 1.0) for 3 mana (was 4): the ring's own 4 a second. **The ring burns
  while it throws**: a throw lights it (`_light_ring_by_dynamite()`,
  `ring_by_dynamite`), it drains no mana of its own, and it goes out
  `DYNAMITE_RING_LINGER` (3 s) after the last throw. Putting Dynamite on puts
  out a ring the aura key lit (attack cannot reach it to turn it off);
  taking Dynamite off puts out one its throws lit. A stick is
  `dynamite_stick_ticks` (1.5) ring ticks, where it was the cooldown's worth
  (4) - smaller, because there are more of them and the ring burns too.
  **Every fifth throw is a bundle**: `DYNAMITE_BUNDLE_STICKS` (3) sticks in a
  triangle `DYNAMITE_BUNDLE_SPREAD` (14) round the aim, each a beat behind the
  last; the first sets off the other two, so the middle takes all three, two
  chained. A bundle does not also roll a double. The double's spread went to
  28 for the bigger blast. (Both replaced at 0.18.0 by one roll a throw - see
  "The mythics' rolls".)
- **What it comes to**, one boss at level 22 in Ember gear by the Boss Sim's
  model: an Ember maul tank ~165 a second, Dynamite in 0.13.0 ~338, now ~440
  (2.7x), the ring about half of it and reaching every enemy round the tank.
- **The Double Axe** (`spinningaxe.gd`, WHIRLWIND AND BLEED): its reach grows
  with the spin, from `HIT_RADIUS` (20) to `REACH_AT_TOP` (1.6) times that at
  full speed, on **its own copy** of the scene's CircleShape2D (the scene's is
  shared by every axe); wind streaks are drawn round it (`_draw`) and dust is
  swept round the rim ("whirl", orbiting particles), both faster and brighter
  as it spins up, and gone when it is called back. **Every cut opens a wound**
  (`src/projectiles/bleed.gd`, `Bleed`, a child of the enemy): `BLEED_SHARE`
  (a quarter) of a swing every `BLEED_EVERY` (0.5) for `BLEED_SECONDS` (2)
  after the last cut, red drops falling, one wound per enemy (meta
  `&"bleed_wound"`; a fresh cut keeps it open at the new size, and it bites
  on its own clock). One boss at level 22: ~486 at 1x and ~829 at full spin
  against an Ember sword's ~428 (1.9x). `SpinningAxe.wounds` is the suite's
  switch for counting cuts alone.
- **The Meteorite** (`meteor.gd`, THE FIRE VORTEX): picture only. Two ribbons
  of fire corkscrew round the path behind the stone (`_sky`, a Node2D in the
  sky layer drawing through `_draw_sky()`), sparks orbit the stone ("whirl"),
  and on the ground a ring of fire swirls in from `SWIRL_FROM` to `SWIRL_TO`
  of the hit with flames twisting up off it ("swirl"), tighter and brighter as
  it falls; all of it goes out on impact. `vortex_burning()` is for the tests.
- **The books** (the API's `combat_bounds()`): the warrior's row carries
  `axe_bleed_share` / `axe_bleed_every`, added to the axe's rate; the tank's
  `dynamite_stick_ticks` and `dynamite_bundle_every` / `_sticks`, bounded at
  three sticks every throw on top of the ring. **The API's gamedata.json goes
  out first.** The Boss Sim models all of it and its test holds the numbers.
- Tests: the mythic section (the vortex up while it falls and out on impact;
  an axe's own circle, its reach at 1x and at the top, what stands past it
  cut only at the top, the wind, a recall; a wound a quarter of a swing, the
  drops, one wound however many cuts, its bites, closing, a new one after;
  the blast the meteor's size; the ring lit by a throw, no mana, kept lit,
  out after; the bundle round the aim, its delays and price, all three on
  the middle; the gear and the ring) and the books' checks.

### Inventory, bank and shop on day 1

A sweep of the backpack, the bank chest and the vendor, driven through the
real panels against the real server.

- **Banking gold did nothing on the server.** The panel's deposit and
  withdraw moved the purse and the bank on this machine, and nothing called
  `POST /api/bank/gold` - gold is server-owned, so the status push ignores the
  purse, and serverstorage.gd deliberately pushes no `bank_gold`. Banking 200
  of 257 showed 57 carried and 200 banked while the server held 257 and 0; a
  relog put it back in the purse, and a death would have burned it all.
  `CharacterData._move_bank_gold()` asks the server now and copies its two
  figures in; the panel sends one move at a time and says why a refusal was
  refused. `bank_gold_request` is the suite's door, so the test never moves
  real gold. `_test_banked_gold_goes_through_the_server` holds it.
- Worked as they should: moving, swapping and merging cells, a stack onto a
  hotbar key and drinking from the key, equip and unequip, items in and out
  of the bank, the bank shared by every character on the account, buying,
  "You cannot afford that", the server's own refusal, a full backpack (409,
  no gold taken), and all of it identical after a relog.
- Not changed, noted: vendors sell and never buy. The server says so on
  purpose ("the whole reason vendors sell rather than buy" - the shop is the
  gold sink), so loot a player does not wear is only worth a trade.
- **Deposit and Withdraw are drawn like hotbar slots** (day 1): the theme's
  `ButtonSocket` variation is a Button on the same `hotbarslot.png` socket the
  hotbar and every grid cell use, brighter under the pointer and darker when
  pressed. Any button can wear it with `theme_type_variation = &"ButtonSocket"`.
- **The gear squares are hotbar slots too** (day 1): `equipmentslot.tscn` wears
  `PanelSocket` itself, and the eight squares on the doll no longer override it
  with the flat `PanelSlot` (which friends, guild, chat and character select
  still use). `_test_slots_wear_the_hotbar_socket` names any square left flat.

### The bag is the server's

Found cooking on day 1: a stack of twelve raw fish made five cooked ones where
the cooking XP said six. The bag was saved whole (`PUT /api/character/inventory`)
on a two-second debounce while the cook, the catch, the loot take, the purchase
and the equip changed it on the server too, so a save built after one cook and
landing after the next deleted the fish the next cook made. `based_on` (the
save naming the bag it was built on) fixed that on day 1.

Then the save stopped carrying the bag at all, on the owner's call: the
backpack ledger being "still client-declared" was an honest limit worth
closing. Every change is a request now, and the grid is drawn from the answer.

- **A drag inside one grid** (bag, keys, or the bank) is drawn at once by
  `InventorySlot._drop_data()` - B1 move, B2 merge, B3 swap, the same three
  rules `_grid_move()` applies on the server - and sent by the grid as one
  `request_move()` (THE SERVER DOES IT in inventorycontainer.gd). A drop in a
  gap is a move onto the first empty cell.
- **One at a time, in order, and only the last answer is drawn.** Two quick
  drags are two requests and the second is built on the first; drawing the
  first answer would flick the second drag back.
- **A 409 carries the grid** when the cell held something else (a trade landed):
  the carry's goes through `apply_server_carry()`, silently for
  `reason: "stale_save"`; the bank's reloads the bank grid. No answer at all
  keeps what is drawn, and the next answer puts it right.
- **The bin** is `request_discard(cell, item_id)`; a cell holding something
  else by the time Destroy is pressed is left alone.
- **A pile of coins or lusions** is `POST /api/character/inventory/cash`. It
  used to add gold here, which the server has ignored since E-8, so the pile
  was destroyed and the gold was gone at the next login.
- **A potion's answer carries the bag**, and `_adopt_carry()` draws it unless a
  drag is still on its way.
- **A save carries neither the bag nor the bank** (`_slot_sections()`,
  `_account_sections()`), and `bag_base`, `bag_sent()`, `bag_saved()` and
  `_adopt_refusal()` went with them. `is_carry` / `is_bank` on the grid say
  which routes it uses.

Played against the real server (the `bagserver` harness mode): four quick
drags, a key, the bin, a coin pile and the bank, each matching the server with
no save, and the same after a relog. `_test_the_bag_is_the_servers` holds the
client half, `test_bagmoves.py` the server's.

### Fishing and cooking on day 1

Driven at the town pond and firepit against the real server: a cast, a strike
too early ("Too early", no worm spent), a catch every time the float went
under (one worm each, fishing XP from the server), lighting the fire, the
cooking screen, single cooks and a whole stack, burns, and the skill bars.
Everything but the loss above worked. Two gaps, both closed by the store on
the owner's call:

- **Only the iron rod could be had.** Jade to ember rods are not droppable and
  were not sold, so the deeper fish were out of reach (`fish_ceiling()` is rod
  tier plus fishing level / 20). Iron to amethyst rods are sold now; ember is
  still found only.
- **Worms came one at a time from loot**, about 1.6 an hour in the first two
  bands and none past the third, and every catch spends one. They are 24 gold
  each in the store. Measured after: twenty worms and a jade rod bought by a
  fresh character, and a marsh carp (tier 2) on the third cast.

**The cooking window, day 1.** It opened in the top left corner. Its root is a
plain Control, and `reset_size()` on one does nothing, so it sat at 0x0 in the
middle of the screen with the panel spilling out round it. Every drag, resize
and fit then measured a rectangle of nothing, and the owner's `panels.cfg`
held `cooking` at (58, 40). Now `_fit_and_centre()` sizes the window from its
content (`PanelWindow.content_minimum()`) and centres it on every open, since
the window belongs to the fire you are standing at. The fish are one row of
six, one cell per kind (`one_cell_per_kind()`; a cook asks for an item_id,
never a cell). A second row appears only past six kinds
(`InventoryContainer.resize_grid()`), and the window follows when a row comes
or goes. The fire, glow, sparks, icon, bar and labels stay centred however wide
the window is made (`_centre_fire_contents()`). The header reads COOKING like
BANK and INVENTORY; the level is a "Lv 1" badge on the left as wide as the ×
on the right, so the title sits in the middle (it read "Cooking  Cooking 1  ×").
`_test_bank_buttons_and_the_cooking_window` holds all of it.

**The fire shows the fish it is cooking (0.25.2).** The owner: "cooking meter
was not matching up and burned fish vanished to quickly". Recorded against a
stand-in server before the fix, four faults:

- **A burnt fish stayed charred through the next fish's bar.** The result
  tinted the icon, and nothing put the next fish on the fire as its own: it
  went on still burnt, and turned back only when ITS result came in, one fish
  late. `_show_fish()` now puts every fish on, in its own colours, as its bar
  starts.
- **A click on another fish showed it, and cooked the first kind.** The loop
  held the item_id it started with and cooked that to the end of its stack;
  `_update_controls()` redrew the fire from `_selected`. The loop reads
  `_selected` before every fish now, and a switch says "Next: ..." while the
  fish on the fire finishes.
- **The bar meant two things.** The cook, gold, and then for the 0.35 s
  between fish the burn chance, orange, at another length. The bar is the cook
  alone now - gold, or ash when the fish burnt - and the chance is words under
  the fish ("Raw Marsh Carp  ·  5% burn", `risk_text()`).
- **A burnt fish was gone in 0.35 s, and the last one at once.** Every result
  is held before the next fish (`_show_result()`): the cooked fish itself for
  `cook_interval`, a burnt one charred with "Burnt!" for `burnt_hold` (1.2 s),
  and the last fish of a run too, which then fades off (`_end_fire()`).

The fire is drawn by the run alone (`_show_fish`, `_show_result`,
`_end_fire`); `_update_controls()` only clears it when no run is on it. A run
has a number (`_run_id`), moved on by closing or opening the panel, so a loop
still waiting on a fish from before leaves without touching the new one.
`_test_the_fire_shows_the_fish_it_cooks` runs the panel against a stand-in
server (`CookingServer`) and a stand-in backpack, and each of its checks was
watched failing with its fault put back.

### Mythic weapons: a weapon that brings its own attack

Day 2. Ahvassa drew a meteor, a double axe and a lit stick of dynamite, and the
owner made them weapons - "an upgraded version of weapons because they have
their own attack animation". Tier 6 (Mythic), one per class, worn from level
1 since 0.69.0 (it was 22), when the general store started giving them away
("The mythic weapons are free", in the shop section); the healer's (a heal)
is a later commission.

| Item | Class | Attack while worn |
|---|---|---|
| Meteorite (`meteorite`) | mage | a meteor where you aim, in place of the stalagmite |
| Double Axe (`doubleaxe`) | warrior | thrown to a spot, spins there; attack again calls it back |
| Dynamite (`dynamite`) | tank | a lit stick where you aim, in place of the aura |

- **`ItemData.weapon_attack`** (`WeaponAttack`: NONE, METEOR, SPINNING_AXE,
  DYNAMITE - append only, the .tres files store the integer).
  `Player.equipped_weapon_attack()` answers it, and each class's attack branches
  on it: `mage._cast_stalagmite_drop()`, `warrior.attack_action()`,
  `tank.attack_action()`. Every weapon below mythic is NONE.
- **Double cast.** One meteor cast or dynamite throw in ten comes twice
  (`Player.rolls_double()`, `double_cast_chance`, 0.10), for one price, spread
  apart as the owner asked: the second meteor 30-40 px away in a random
  direction and 0.18 s later; the two sticks 20 px either side of the aim,
  across the line of the throw.
- **The axe** (`spinningaxe.gd`) cuts what it passes going out and coming back,
  once each, for a sword swing; spinning, it cuts everything within 20 px every
  0.25 s for a quarter of a swing, so it deals a swinging warrior's damage per
  second to everything near it. It comes home on its own past a 260 px leash or
  when the warrior is away (`is_afk()`, the three minutes that stop skill XP),
  and is gone if the warrior dies, leaves or takes it off (`_on_gear_changed()`,
  called from `refresh_gear_stats()`). Max throw 170 px.
- **Dynamite** (`dynamite.gd`) is priced against the aura it replaces: a throw a
  second for 4 mana, worth four aura ticks at once. Max throw 150 px, 0.9 s fuse
  with a ring that brightens. Putting it on puts the aura out.
- **The look** is built in code around Ahvassa's frames: the meteor comes in
  from up and to the left, speeding up, with a fire and smoke trail and a shadow
  that grows a pixel at a time; `blast.gd` is the impact for both (flash, ring of
  air, fireball and smoke puffs, thrown stones or sparks, a short camera shake,
  and a crater or scorch that fades). Particles are untextured squares or an
  8-px round puff, the textures small images drawn pixel by pixel, so it is the
  same size of dot as the art.
- **Balance.** Damage follows the ladder: the Double Axe is the tier's sword,
  and the Meteorite and Dynamite add the same share of their class's dps as it
  does - `test_equipment.py` holds it. Since 0.11.9 that sword is 140 (it was
  110, against ember's 100) and each adds 15% (was 9%): see "Mythic weapons
  worth the wait" below. Since 0.71.0 the Meteorite is 175, with every staff
  (25 / 40 / 60 / 88 / 125), for the mage's heavy spike (below). A meteor's hit is 22 px
  across (the stalagmite's is 18); a stick's is 28.
- **They drop from anything, on a roll of their own.** No `tier_odds` reaches
  tier 6. See "Mythic drops" below.
- **Sounds**: `meteor_impact`, `axe_throw`, `axe_catch`, `dynamite_throw`,
  `explosion` - registered, empty, live the moment a file is assigned.

Three traps, all found on the way:

- **A blast's ground mark landed at the world's origin.** `_ready()` runs inside
  `add_child()`, before the spawner moves the node, and the mark is placed by
  global position. Blast builds itself in `spawn()`, after the move.
- **An Area2D moved by hand never reported a wall.** The axe flew through a
  StaticBody2D in the suite. Walls are found with a ray along each frame's step
  (layers 1 and 2 - the field keeps its walls on 1), and the area only looks
  for enemies.
- **A fresh Area2D sees nothing for its first physics steps.** The first area in
  a new arena reported no bodies after two frames. Harmless in play (a meteor
  falls for 44 frames first), but the suite waits four.

`_test_the_mythic_weapons` holds it (71 checks), on stand-in enemies in an
arena; the three scenes join PLAYER_PROJECTILE_SCENES. Twenty deliberate
breaks, each caught. Played in the field with all three equipped through
`/api/character/equip`: the server paid the kills.

### Mythic drops: anything can drop one, the tougher the better

Day 2, the owner: regular mobs and bosses both drop the mythic weapons, "mixed
rarity but it should be super rewarding getting 1".

- **A roll of its own, on the server.** Every enemy that pays rewards carries
  "one in N" odds, `EnemyData.mythic_odds()`. That reads
  `GameConstants.MYTHIC_ODDS_BY_TIER` by `max_loot_tier`, or
  `MYTHIC_ODDS_BOSS_BY_TIER` for a boss (`slots_are_gear`), unless
  `mythic_odds_override` is set. The exporter writes it into gamedata.json as
  `mythic_odds`. `gamedata.roll_mythic()` rolls it at every kill, beside the
  bag.
- **What a win gives.** The killer's own class's piece. A healer, with none of
  their own yet, gets any of the three. A win makes a bag even when the bag
  roll said no, and comes first in it, after a pet.

| Who | One in | About |
|---|---|---|
| The Crowned (override) | 150 | 8 hours farming it, a kill every three minutes |
| Fire and Earth Crowned | 300 | |
| Ice, Water, Wind and Light Crowned | 600 | |
| Dark band | 20,000 | 65 hours at five kills a minute |
| Fire band | 50,000 | |
| Earth band | 100,000 | |
| Water and Ice band | 250,000 | |
| Light and Wind band | 500,000 | a lottery ticket |
| A small slime (override) | four times its band | one large releases eight |

- **The finder's moment.** The kill answer names the piece (`mythic`).
  `Combat.celebrate_mythic()` plays `mythic_drop`, shakes the camera harder
  than any weapon does, and the HUD's `show_mythic_banner()` says MYTHIC DROP!
  and the piece's name over a red flash. The bag (`lootbag.set_mythic()`)
  raises its pillar 2.4 times as high and brighter, throws a burst of sparks,
  and stays on the ground `MYTHIC_BAG_DESPAWN_SECONDS` (300) instead of 45. A
  boss fight can outlast 45 seconds, and the rarest drop in the game should
  not be lost to a timer. The show ends when the piece is taken out.
- **Everyone else online.** The server posts a broadcast of kind `mythic`,
  "Tunacan found the Meteorite on The Crowned!". The broadcast poll draws it
  as the same banner, without the flash, and writes it into chat in the mythic
  red. The finder's own game skips the banner, since it already celebrated, by
  matching `by` to `Api.username`. A first poll's backlog writes old finds into
  chat without a banner. The owner's announcement route takes only `system`
  and `shout`, so nobody can type a fake one.

`_test_mythic_drops` holds the game half (33 checks), and the API's
`test_loot.py` and `test_equipment.py` hold the roll, the rates, the kill and
the notice. Played end to end against a server with every rate at one in one:
a Light Slime killed in the field gave a mage the Meteorite. The bag, the
banner and the chat line all appeared, and the same broadcast, read as another
player, put up the red banner.

### The Meteorite pulls monsters in before it lands (0.17.0; one in a hundred since 0.17.2)

The owner: "on the spin up of meteor can we pull enemies closer to the
center?", then "like before the meteor falls". Then, at 0.17.1: "meteor has
10% chance to pull enemies i think sounds better", and at 0.17.2: "1% chance
instead of 10".

- **One meteor in a hundred pulls** (`Meteor.PULL_CHANCE`, 0.01; 0.10 at
  0.17.1). `mage.gd`'s
  `_drop_meteor()` rolls it for each meteor (`Meteor.rolls_pull(randf())`), so
  a double cast's two roll apart, and sets `pulls` BEFORE `add_child()`: the
  meteor builds its ring of fire at a size that says which kind it is. A
  meteor made anywhere else (a test, a tool) does not pull unless told to.

- **While the stone falls (`Meteor.FALL_SECONDS`, 0.55 s)** every monster
  within `PULL_RADIUS` (88, twice the hit) of the landing spot is drawn toward
  it at `PULL_SPEED` (150 px/s at the landing, `PULL_START` 0.4 of that at the
  top), and stops `PULL_STOP` (14) from the middle. A monster standing still
  moves about 60 px: one at the edge of the pull ends up inside the hit. Its
  own walking is not cancelled, only added to, so one running away can still
  get out. Nothing before the fall starts (a double cast's second meteor
  waits), nothing after the impact.
- **The ring of fire is the pull.** A pulling meteor's ring starts at
  `PULL_SWIRL_FROM` (2.0, so at `PULL_RADIUS`) and swirls in with the monsters,
  with 64 flames for the wider ring; an ordinary meteor's starts at
  `SWIRL_FROM` (1.25) with 48, as in 0.14.0. A player sees the wide ring and
  knows this one will gather the pack.
- **Through the physics engine.** `BaseEnemy.pull_toward()` moves with
  `move_and_collide()` and slides along what it meets: walls stop it the way
  they stop a monster walking, and a pack bunches rather than stacks. Found by
  a shape query on the hit's own mask, bodies only (a bush mage's attack boxes
  are areas on the enemies layer).
- **Who is not pulled** (`can_be_pulled()`): a boss (`BossEnemy` overrides it,
  so its rings and spikes stay placed from where it stands), a monster behind
  a boss gate, one already dying, and a mirror - a monster another game runs
  stands where that game says, so in a shared area only the leader's meteors
  pull, and the leader's world carries the result to everyone. Making a
  follower's meteor pull would need a new message through the presence server.
- **Sixty times a second, not every physics tick** (`PULL_EVERY`). Moving a
  packed crowd through the physics engine is about 25 us a monster; forty
  monsters in the pull cost about 1 ms a frame for the 0.55 s of the fall
  (container driver, `pullcost`). The impact itself, forty hit at once, is
  5-7 ms in that frame, as it was before the pull.
- **The server's books do not change**: the meteor hits each monster for what
  it always did, it just reaches more of them.
- `_test_the_meteor_pulls`.

### The mythics' rolls: one in ten, one in a hundred (0.18.0)

The owner set one rule for the three mythic weapons - a common roll and a rare
one - and named them:

| Weapon | 1 in 10 | 1 in 100 |
|---|---|---|
| Meteorite (mage) | a second meteor beside the first (`Player.WEAPON_DOUBLE_CHANCE`, since 0.11) | the pull (`Meteor.PULL_CHANCE`, 0.17.2) |
| Double Axe (warrior) | WIDE: reaches `WIDE_REACH` (1.5) times as far, flying, spinning and home | BLOODY: flings blood as it spins and spatters the ground; picture only |
| Dynamite (tank) | a bundle of `DYNAMITE_BUNDLE_STICKS` (3) in a triangle | a barrage of `DYNAMITE_BARRAGE_STICKS` (5) in a wider ring (`DYNAMITE_BARRAGE_SPREAD` 24) |

- **Each roll is made by the character as the attack is made**, and set on
  the projectile before `add_child()` so it builds itself to match: `mage.gd`
  `_drop_meteor()` (`Meteor.rolls_pull()`), `warrior.gd` `throw_axe()`
  (`SpinningAxe.rolls()`, the two apart, so a throw can be both), `tank.gd`
  `throw_dynamite()` (`sticks_for()`: one roll, the lowest
  `DYNAMITE_BARRAGE_CHANCE` five, the next `DYNAMITE_BUNDLE_CHANCE` three).
  The chances are vars on the characters (`axe_wide_chance`,
  `axe_blood_chance`, `dynamite_bundle_chance`, `dynamite_barrage_chance`) so
  the suite can make a roll certain, as `double_cast_chance` always was.
- **Dynamite lost the every-fifth-throw bundle and the one-in-ten double.**
  The owner: "dynamite is already getting a bonus from aoe of ring hmm". A
  throw is 1.24 sticks on average where it was 1.48: by the Boss Sim's model
  (level 22, Ember, skills 30) about 523 a second to about 486, 7%.
  `_dynamite_throws` and `is_bundle_next()` are gone with the count.
- **The books.** The exporter writes the tank's `dynamite_bundle_chance` /
  `_sticks` and `dynamite_barrage_chance` / `_sticks` (`dynamite_bundle_every`
  is gone), and the API's `combat_bounds()` allows a throw the most of them,
  five; a catalogue without the barrage keeps three. The axe's wide throw cuts
  more monsters, none harder, and the bloody one is a picture, so the
  warrior's bound is unchanged. **The API's gamedata.json goes out first.**
  The Boss Sim models the dynamite's average throw; neither axe roll moves
  one boss's numbers.
- **What a player sees.** A wide axe's dust and streaks ride its wider rim; a
  bloody axe's wind runs red and its blood stays where it fell, the spatter on
  the floor (z -1) for a couple of seconds. A barrage is five sticks in the
  air. Each weapon's tooltip names its rolls.
- **Always roll the 1% (0.18.1).** A switch on the owner panel's Testing
  tab (`%rarebutton`) sets `GameState.force_rare_rolls`, and
  `Player.rare_forced()` - the flag AND `Api.GOD_MODE_MIN_ROLE`, read on every
  roll - makes every meteor pull, every axe throw bloody and every Dynamite
  throw the barrage. The owner, who had seen the pull but neither of the
  others: "yes that sounds amazing". Off after every restart (GameState), and
  nothing it does is outside the books: they already take every throw as five.
  **And the 10% (0.18.2)**, the owner: "do another switch for 10% casts" -
  `%commonbutton`, `GameState.force_common_rolls`, `Player.common_forced()`:
  every Meteorite cast is two (`rolls_double()` asks it), every axe throw wide,
  every Dynamite throw three sticks. Both on: two meteors that both pull, a
  wide bloody axe, and Dynamite's five (one throw is one count; the rare one
  wins, as the dice take it first). `_test_the_rare_roll_switch` covers both.
- Tests: `_test_the_axe_rolls` (the wide reach cutting past a plain one's and
  no harder, home still wide; the blood while spinning and not after, none on
  a plain axe, the red wind, the cuts never reading it; the dice; the
  warrior's roll before the build) and the mythic section's roll checks (the
  odds, the dice over 100,000 throws, no double, the bundle's triangle and its
  chain, the barrage's ring and its spacing), and the books' check on the
  exported fields.

## The larder, the smith and the crown's ledger (0.74.0)

The owner, 22 Oct: "we have a whole lot of materials and ways to expand cooking
in clockwork lets get those done use 5 agents sync back up into 1"; on what the
materials are for, "Cooking + a smith"; "i want to make recipes people can make
with the food also"; and of five ideas for the economy, "we need to do these
tasks also max power". One release, built by five agents in parallel against
one written contract and merged into one tree. Every icon is a whole 16 px cell
of the owner's Clockwork Raven sheet (`art/pack/materials/`, `art/pack/food/`,
`art/pack/smith/anvil.png`, the two baits in `art/pack/fishing/`) - nothing
drawn. `assetlicense.md` lists the new folders.

**What is new, in one place:**

| piece | where | what it does |
|---|---|---|
| 67 items | `data/items/materials/`, `data/items/food/`, `data/items/fishing/` | 22 smith materials (five ores, Royal Gold, seven essences, Old Bone, Cursed Skull, seven Beholder Eyes), 14 produce, 10 shop staples, 2 baits, 19 meals |
| item fields | `src/types/itemdata.gd` | `BuffKind` (MIGHT % damage, GUARD armour, VIGOUR max health, WISDOM max mana), `buff_*`, `recipe_ingredients` / `recipe_level` / `recipe_xp` / `recipe_mastery_level`, `bait_rolls`, `is_meal()`, `buff_text()` |
| drops | `EnemyData.material_drops` | per kill, rolled on the server beside the bag |
| numbers | `GameConstants.TEMPER_*`, `CERTIFICATIONS`, `PATRON_TITLES`, `DONATION_MINIMUM` | the smith, the four ranks, the patron titles |
| recipes | `src/ui/cooking/cookingscreen.gd` | the Fish / Recipes tabs |
| buffs | `src/systems/foodbuff.gd` (autoload `FoodBuff`) | the one meal in force, on player.gd's numbers and the HUD |
| the smith | `src/world/anvil.gd`, `scene/interactables/anvil.tscn`, `src/ui/smith/smithscreen.gd` | the anvil right of the shop; Temper and Royal Certification. The Forge stands the same scene in its middle with `crafts` false (0.176.5, forgerun.gd `_ready()`): the owner, "holding e on anvil opens craft menu" - there interact is the forge's |
| patronage | `src/ui/kingdom/kingdomboard.gd` | Donate, titles on the board |
| live rules | `src/systems/economyrules.gd` (autoload `EconomyRules`) | the server's economy numbers, for the shop's prices |
| GM panel | `src/ui/owner/economytab.gd`, `goldflowchart.gd` | Gold flow, Rules, Canary |

**The server owns all of it.** The game shows; `/api/cooking/recipe`,
`/api/character/consume`, `/api/fishing/catch`, `/api/smith/*`,
`/api/kingdom/donate` and `/api/economy/rules` decide. See the API's CLAUDE.md
for the routes, the tables and the ledger reasons.

**Materials never enter the generic loot pool** (`droppable = false`). They
come only from `material_drops`, rolled per kill on the server; a kill whose
bag roll said no and whose materials said yes makes a bag of materials alone,
with no gold - a material must never be a reason for more gold to drop.
Plant monsters drop produce, slimes the ore of their land's tier, sprites
their land's essence, skeletons bones and ore, Beholders their eye and Royal
Gold.

**The large slimes drop nothing.** They never pay out a kill (they split into
the smalls, which do), so ore given to them could never roll. The plan gave
them 60% and it was found only as six warnings on every export; the exporter
now REFUSES material_drops on an enemy that grants no rewards.

**Meals.** A meal is a CONSUMABLE with no skill gate - anyone at its
character level may eat it, so a cook can sell them. One buff at a time; a new
meal replaces the last, a potion leaves it running. The buff is applied in
`player.gd`: `get_damage_multiplier()` (MIGHT, like a Fury amulet),
`_recompute_max_stats()` (VIGOUR, WISDOM), `armour_total()` (worn + GUARD,
what `damage_taken()` uses). Starting or ending a buff clamps health and mana
into the new maxima and never heals or kills (`refresh_food_stats()`, the rule
`refresh_gear_stats()` has). The consume answer's `food_buff` is adopted
BEFORE the heal, so a Vigour meal's heal fills the room it made. The buff is
read at login from the character payload, kept on the slot across Switch
Character, cleared on logout. **A new buff renews the presence ticket at
once** (`FoodBuff._take()` -> `Presence.renew_soon()`, as an equip does):
presence.py bounds every hit by the ticket, which otherwise renews once a
minute, and a Might meal eaten mid-fight would be read against the old one.

**Recipes.** The Recipes tab lists every `is_meal()` item by recipe level,
with have/need counted from the bag, a locked row below your cooking level,
Cook and Cook all (one request at a time, Stop to end a run). A meal may be an
ingredient of another (Shadowcap Soup takes Bone Broth; the Royal Banquet a
Sushi and a Tart). Burns follow the fish's curve from the recipe's level and
mastery; a burnt meal takes its ingredients anyway.

**Bait.** The server uses the best bait carried (most `bait_rolls`) and rolls
the catch that many times, keeping the best fish. `fishingspot.gd` counts every
bait before casting - it counted only worms, which would have refused a cast to
someone holding only a Lugworm.

**The smith.** Temper raises every rolled stat of a bag piece by
`TEMPER_STEP` (3) points up to `TEMPER_CAP` (115 = QUALITY_HIGH), never to a
Perfect; the resistance is unchanged; Perfect and fully tempered pieces are
refused. Tier 1-2 is anyone's; tier 3 needs a Journeyman, 4 an Artisan, 5 a
Master, 6 a Royal Smith. The ranks are earned in order, per character, with a
level, gold and materials; the Royal Smith asks for an eye from every one of
the seven Beholders. **Every essence is asked for somewhere** - the first rank
took only ice and water essence, so a Light or Wind Essence said "the smith's
certificates are paid in it" while none was; the first rank now takes the
first four lands' essences. The window's numbers are the server's quote.

**Patronage.** Gold given to the crown is burned (`donation`) and counts per
ACCOUNT over its lifetime toward Patron, Benefactor, Noble Patron and Royal
Patron, shown under the name on the board and with progress on the reader's
own line. Titles sit under the name, not beside it - the four figure columns
leave a name no room.

**The guild tag on the board finally shows.** It had `clip_text` and no width,
so it was given one pixel and every "[ABCD]" drew as a sliver - since the day it
was written. It takes its text's width now and the name clips first, which is
what its own comment always said.

**The economy's numbers live on the server** (`EconomyRules`, fetched after
login, falling back to the catalogue): the shop's buy and sell prices use them.
The owner changes them in the GM panel's Economy tab (co-owners read), beside
the gold flow (minted vs burned by reason, per UTC day) and the canary's last
hourly check with a Check now button.

**Tests**: `_test_the_larder_loads`, `_test_monsters_drop_what_fits_them`,
`_test_the_store_sells_the_larder`, `_test_the_export_carries_the_larder`
(data); `_test_the_cooking_window_cooks_meals`,
`_test_a_meal_buff_works_while_it_lasts`, `_test_the_catch_names_its_bait`,
`_test_a_tooltip_says_what_food_is_for` (cooking); `_test_the_anvil_stands_by_the_shop`,
`_test_the_anvil_opens_the_smith`, `_test_the_smith_tempers`,
`_test_the_smith_certifies`, `_test_the_board_takes_gifts` (smith);
`_test_economy_rules_on_the_client`, `_test_the_gm_panel_economy_tab`
(economy). Every check was watched failing with its fault put back. The
UI tests run against stand-in servers on a real socket, so they read JSON
floats where they sent ints, as from Flask.

**Things that bit while it was built:**

- `export472.sh` and `gfocus472.sh` copy g472's import cache, which has none of
  the new PNGs: every new item failed to load through them. A tree with new art
  must be `--import`ed and run on its own `.godot`.
- The standard warning scan misses scripts compiled before it raises the
  warning levels (ItemRegistry compiles ItemData at boot). A planted integer
  division in itemdata.gd passed it; setting the levels in a scratch copy's
  project.godot caught it.
- The wall-clock checks (the board's refresh inside a frame, the death
  bursts) failed under five agents' load on two CPUs and passed alone. Rerun
  before suspecting the code.
- **Play stuck on "Loading the world..." - a Godot deadlock (0.74.1, 0.74.2).**
  The owner's log stopped at the `[CHAR]` line: the town's background load
  (started at the login screen) never finished. 0.74.1 guessed at a stall
  that `load_threaded_get()` would clear, waited 3 s and took the town - and
  his next log said "still loading in the background after 3.0 s (19%) -
  taking it now", then nothing. That guess was wrong, and it is gone.
  **What it is:** Godot 4.7.2 deadlocks a background load when two worker
  threads load at once. Thread A compiles `elusion.gd` (the town's first
  file) holding the GDScript cache's lock; its
  `preload("res://scene/characters/warrior.tscn")` becomes a pool task; if
  thread B starts it first, A waits for B with the lock held while B waits
  for the lock to compile `warrior.gd`. 19% is inside the town's first file.
  Reproduced in the sandbox with one script preloading 300 small scenes: 4
  loading threads (Godot's default on 16) stuck 2 loads in 8, 14 threads 3 in
  6, ONE thread 0 in 28 and as fast; gdb on a stuck one showed one worker in
  the loader's sleep loop, one on a mutex, the rest idle. Nothing can finish
  such a load - every new script needs that lock.
  **The fix:** `project.godot` sets
  `threading/worker_pool/low_priority_thread_ratio=0.01`, so the game loads
  on one worker thread on any computer up to 100 threads (Godot gives loading
  the pool's size times that ratio, at least one). The editor's own pool is
  untouched (main.cpp gives it 0.75). `AreaRegistry.loads_in_background()`
  is false whenever more than one would load (`loader_threads()`), so if the
  setting is ever lost the game loads each area on the way in instead.
  Character select now waits by the frame while the load moves and, if it
  ever stops for `STUCK_SECONDS` (15), says "close the game and open it
  again" and logs it - never `load_threaded_get()` on a load that has
  stopped. A two-core sandbox always had one loading thread, so its suite
  never saw this; `_test_one_thread_loads_in_the_background` holds the rule
  as numbers. **Do not edit `[threading]` in the Project Settings.**
- `art/pack` is a submodule: `tools\ship.ps1` now ships it (`SHIP_pack.txt`)
  BEFORE the game, putting a detached pack back on main when that loses
  nothing, so the game's commit records a pack commit GitHub already has.

### An item without its picture is still an item (0.194.5)

GitHub's run had been red on every push since 0.191.0. The owner, of a patch
to the test that filled the gap: "i want to fix the root cause not a test
patch to get things passing".
- **219 of the 230 items were missing from a clone.** ItemRegistry `load()`ed
  each .tres, and by default Godot refuses a whole resource over one missing
  file it names - here an icon in `art/pack`. So a clone had no sword, potion
  or coin at all, not blank icons as README said. No build a player has ever
  had was affected: they are exported with the pack.
- **It did not say so.** A refused file is no ItemData, so it was passed over
  before `_item_files_seen` counted it: "scanned 11, loaded 11".
- **The fix** (itemregistry.gd `_ready()`):
  `ResourceLoader.set_abort_on_missing_resources(false)` round the scan, true
  again after it. The item loads with a null `icon`, which every slot already
  draws as blank, and one warning says how many have no picture.
- **The check that was blind** (`_test_the_larder_loads()`, testrunner_2) now
  counts the item files on disk as well. A picture missing on a machine that
  has the pack fails by name; it is a skip without it.
- **And the readout, a test's own leak.** `_test_measure_every_area()` starts
  a tour, which switches the performance readout on, and left it on for every
  section after it: the crowd's row read its cached count, and the screen
  never rests with the readout up. It puts the readout back now. In play a
  tour starts and ends in the Testing Ground, which has it on anyway.
- Run in halves with the pack and without: no failure in either.

### Gold per kill, bag colours, no stuck bag, landing by the portal (0.191.0)

Lord, a player, on Discord: gold per kill ("It feels like a chore to pick it
up everytime"), auto loot, bags that show what is in them, and where a
teleport lands; the owner said yes to all four, then "look deeper into e".
- **Gold per kill** (server first - API CLAUDE.md "Gold per kill"): a kill's
  gold goes straight into the purse; /api/combat/kill answers `"gold"` and
  `"purse"`, and the bag holds only items. combat.gd `_apply_gold()` sets the
  purse to the server's figure (set_gold, as a bag's coins are taken) and
  gathers a handful of kills for KILL_GOLD_GATHER_SEC (0.3) into one
  "+N gold" with one coin sound (`_say_gold()`). The same gold on average as
  the bags held; far fewer bags (about 30% of kills -> about 9%). Coins still
  in old bags are taken as before.
- **Bag colours** (lootbag.gd `_apply_glow()`): every bag with an uncommon
  piece or better (RARITY_FRAME_MIN_TIER, the slot frames' tiers) gets the
  pool of light on the ground in that rarity's colour; the pillar and motes
  stay for epic and up (RARE_GLOW_MIN_TIER). A pool with no pillar is drawn
  stronger (POOL_ALONE_BRIGHTNESS) - the first picture's jade on grass was
  nearly invisible. A common bag stays plain.
- **No stuck bag** (lootbaginventory.gd `open_for_bag()`): E by a second bag
  swapped the window straight over, so the first was never told - it stayed
  `_is_open` with its despawn timer paused, and E on it "took all" from a
  window showing the other bag: nothing happened, and it sat there for good
  (reproduced in the sandbox). Now the first bag is mirrored, told
  (`notify_panel_closed()`) and its timer runs again, as the X does.
- **Landing by the portal** (elusion.gd `arrival_spot()`, `is_brand_new()`):
  every arrival in town lands at "portalarrival" (-1, 556), on the path just
  under the field portal and clear of its doorway; a brand-new character
  (level 1, no XP) still starts at "playerspawn" (1691, 800). The area walk
  (testrunner_base `_walk_area()`) counts portalarrival as an arrival.
- Tests (testrunner_14): `_test_kill_gold_and_bags()` (the switch leaves the
  first bag closed and E opens it again; plain, jade pool, epic pillar; two
  kills set the purse and say one "+42 gold") and
  `_test_town_arrivals_land_by_the_portal()`. The bag and window checks and
  the doorway landing were each sabotaged and watched go red.

