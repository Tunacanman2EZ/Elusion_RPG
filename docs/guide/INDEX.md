# Every section, by file

## how-to-work.md

- Working on Elusion RPG (the original opening)
- How to work in here
- Before you trust a check

## traps-godot.md

- Traps
- JSON has no integer type
- A freed object fails before your guard runs
- Never await on something about to be freed
- reset_physics_interpolation() goes after the position
- Object.get() takes one argument
- The editor runs a placeholder, not your script
- Some resources point at their script by path, with no uid
- GDScript paths in string literals break silently too
- A brand-new `class_name` is invisible until the editor rescans
- Moving a script leaves Godot's caches lying about where it is
- Keep helper .ps1 files pure ASCII
- Shadowing a base class property
- Shadowing a member of the same script (0.64.0)
- An invalid property assignment aborts the whole function
- add_child() runs _ready(), so configure the node before you add it
- The .ps1 entry points are held to pure ASCII
- A Material is a Resource, so one instance is shared by everybody
- CPUParticles2D and ParticleProcessMaterial take different resource types
- A helper that copies part of a shared function stops inheriting its fixes
- Scale the sprite, size the shape — never scale a collision node
- Two .tscn facts that changed in Godot 4.6
- Enum values are written into .tres as bare integers
- A load() of an area loading in the background never returns
- A SpinBox's typed number is not its value until Enter
- A scene on its way out hears nothing (0.40.1)
- Mixed tabs and spaces inside one indent is a parse error

## testing.md

- A text check here is searching a haystack made of needles
- `load()` does NOT return null for a script that will not compile
- A compile error is diagnosed by the first check, not the eighth
- But the suite cannot report that the suite is broken
- A runtime error inside a section aborts it and still reports 0 failed
- Work that vanishes past an await is checked now too
- The suite on the owner's PC, and GitHub's, green again (0.110.2)
- Godot's warnings don't reach the headless suite, so one is checked by text
- The editor's debugger lists GDScript warnings, and the game has none
- The suite passes on the PC as it does here (0.56.1)
- The suite plays in a world of its own (0.57.1)
- GitHub's run green again (0.145.2)
- The editor's warnings, cleared (the same 0.184.0)

## conventions.md

- Things that look uncalled and are not
- The four-direction rule lives in one place now
- Deleting inert code is how you find out what it was for
- Small wires, joined (the sweep)
- Things that look wrong but are deliberate
- Conventions
- Decided, not built: PvP and the world boss
- Known gaps

## layout.md

- Layout

## release-and-art.md

- Adding an art folder is a licensing decision, and the suite treats it as one
- A public clone has no art/pack, and the suite says so instead of failing
- Deleting art a TileSet still uses degrades the scene instead of erroring
- "Is this tile art used?" is a command, not a judgement call
- The download leaves out Claude's pictures (0.108.1)
- The version: MAJOR.MINOR.PATCH, and who moves it
- The browser build
- The Windows build
- Old versions must update, from the Server tab (0.11.8)
- The game data has one way out: `.\export_gamedata.ps1` (after 0.194.5)
- The web deploy sends only what changed (after 0.168.1)

## server.md

- Other players are drawn from the presence socket
- Shared monsters: one game runs them, everyone fights them
- The server's books: it watches every fight (0.10.0)
- Attack XP is the server's, and the bar copies it
- A push that failed after it was accepted is retried
- Shown skill XP rounds like the server
- A part the server left out is kept (0.134.6)
- Seeing each other's attacks, one gate for everyone, and an even walk (0.19.0)
- A monster born since the leader's last tick is numbered by its first hit (0.21.2)
- Other players: sorted as their own scene, and a switch for their attacks (0.40.1)
- Other players: their aim ring and their health (0.41.0)
- A kill waits for the server's receipt (0.57.0)
- A kill answered after a portal still pays (0.194.6)
- Gear changed just before a portal, and whose answer it is (0.194.7)
- An answer for somebody who left (0.194.8)
- Traps on the server side
- Two requests sent together used to read the same old number
- CREATE TABLE IF NOT EXISTS does nothing to an existing table
- Routes below app.run() never register
- init_db() runs at import time
- Use SystemRandom for anything a player benefits from predicting
- One rule, two validators
- The server owns the monsters' health (0.87.0)
- Security fixes: a day's minigame gold, a rollback that holds back (0.157.0)
- Each game is sent only the players near it (0.89.0)
- The game tells the server what broke (0.88.0)

## accounts-and-saves.md

- The death screen has two exits and only one was migrated
- The fatal hit is the one that never saved
- Signing in with Google (0.101.0)
- The login screen does not wait for the world
- Leaving waits for the save
- Characters: a load that did not arrive, and a way out of character select
- Characters: a line about each class, and deleting one
- Signing in, the way players will on day 1
- Staff logins take a code from the email
- Saving and reconnecting on day 1
- Token lifecycle: which copy of the game, the password again (0.44.0)
- Deleting your own account (0.90.0)
- Time played, and the day the account was made (0.189.0)
- Staff says why; a browser starts windowed (the same 0.169.0)

## combat.md

- Every hit on a player lands at half (0.93.6)
- Quicker: on the move, held attack, gold underfoot, smoother crowds (0.117.0)
- Enemies aim at the body, not the origin
- The Electric Sprite pet's orb flew 80 px (0.11.5)
- Monsters with no death of their own break into pixels (0.16.0)
- The Field is the bullet-hell zone (0.22.0)
- How fast a character moves (0.25.1)
- The healer aims from the middle of its body, and shows it (0.26.0)
- Every monster shows who it is after: a red ring and dot (0.28.0)
- How far things reach: the warrior's reach, a monster's detection (0.29.0)
- Monsters notice you close and chase you far (0.30.0)
- Monsters walk in between attacks, and the rings have switches (0.31.0)
- The mage's off hand: tomes, wands and grimoires (0.32.0)
- The tank's aura burns on the ground (0.34.0)
- The mage's spell, with effects (0.35.0)
- The mage's spike finds its mark, and the third cast drops three (0.70.0)
- The mage's kit: a heavy spike, a critical one, and ice shards (0.71.0)
- Bullets that fly true (0.72.0)
- The healer's orbs, mixed with the crypt's (0.36.0)
- Longer glowing trails and the golden double (0.37.0)
- The warrior's blows, seen and felt (0.38.0)
- The warrior's crypt orbs, and no trails (0.39.0)
- The healer's aura, and every attack on left-click (0.40.0)
- The healer lost its own attack in 0.40.0 (0.40.1)
- An attack with no cursor aims where you face (0.41.0)
- The finisher, uncluttered (0.41.0)
- The aim held still while walking (0.46.1)
- Every hit flashes the artist's white (0.58.0)
- Dynamite costs a fifth of the tank's bar (0.59.0)
- The Field's elements do something (0.86.0)
- The element kits for monsters (0.84.0)
- Every element's pattern, everywhere (0.93.0)
- The element system
- The dome's shockwave (the same 0.183.0)
- The tank's fire dome, and his aura centred (0.182.0)
- The mage's kit (0.181.0)
- The Gold Staff's rolls: the healer's aura (the same 0.180.0)
- The axe barrier: the warrior's right-click (the same 0.179.0)
- Which file owns which number
- What each element means
- The floor coverage budget
- Adding to it
- Attacks stop at walls, and nothing flies out over the black (0.69.1)
- Every bullet vanishes over the black (0.72.1)

## bosses.md

- The elements mix: one phase three, the mixes, a tide you feel, the mirrors' shield (0.144.0)
- When bosses fight together: one gate at a time, turns, the floor, one hit (0.143.0)
- The Fire boss's arena: lava vents, embers, the rising lava (0.143.0)
- The Earth boss's arena: fault lines, falling rock, the quake (0.143.0)
- The Ice boss's arena: frost, walls of ice, hail, the blizzard (0.142.0)
- The Water boss's arena: the tide, bubbles, the whirlpool (0.141.0)
- The Wind boss's arena: crosswind, windbreaks, gusts, the tornado (0.140.0)
- The Light Keeper's arena: mirrors, flares and the eclipse (0.139.0)
- Bosses hit for their band
- The Crowned, remade: step 1 - the room, the Seven Crowns, the decoy eyes (0.134.0)
- The spikes read the player late (0.134.1)
- The lasers bend, and each land fires its own (the same 0.134.1)
- The Crowned, remade: step 2 - the rift, the lying room, phases 2 to 4 (the same 0.134.1)
- The Crowned's room draws lighter (0.134.5)
- The Sealing's meteors come as a storm (0.134.7)
- The Crowned's hunting wheel, not an X (the same 0.134.7)
- The Crowned's room, a quarter smaller (the same 0.134.7)
- The Crowned's fight, cooler on a phone (0.134.8)
- The Crowned Beholder, by name (0.11.6)
- The finale ends in town, and a pet says how to summon it (0.11.7)
- The boss rooms' floor was over everything that lies on it (0.34.1)
- Seven bosses, seven fights (0.77.0)
- Bosses that scale (0.80.0)

## items-and-economy.md

- to_save_array() is fixed-length, and an empty one is normal
- The hotbar's keys are the backpack's cells 20-29
- A quicker game: regen, the curve, gold (0.118.0)
- Rarity is a tier's name and colour, and it is drawn everywhere
- Amulets add to the character, and the server has to count it
- The pace: element bands, the level curve, slimes and the finale
- Every tier from jade up carries a bonus, and legendary is rare
- The store sells iron to amethyst; ember is found
- Dropped gear rolls its stats, and the roll is in the id
- Armour resists an element, and the roll is in the id too (0.11.0)
- Gear bonuses are shown
- Mythic weapons worth the wait, and the axe spins up (0.11.9)
- The Meteorite burns and Dynamite chains (0.12.0)
- Dynamite's scorch smoulders (0.13.0)
- Bigger Dynamite, a bleeding axe and the meteor's vortex (0.14.0)
- Inventory, bank and shop on day 1
- The bag is the server's
- Fishing and cooking on day 1
- Mythic weapons: a weapon that brings its own attack
- Mythic drops: anything can drop one, the tougher the better
- The Meteorite pulls monsters in before it lands (0.17.0; one in a hundred since 0.17.2)
- The mythics' rolls: one in ten, one in a hundred (0.18.0)
- The larder, the smith and the crown's ledger (0.74.0)
- An item without its picture is still an item (0.194.5)
- Gold per kill, bag colours, no stuck bag, landing by the portal (0.191.0)

## world.md

- The Big Field is built from a plan, walled piece by piece (0.94.0)
- The Big Field is a microchip (0.134.9)
- The Field is built from a plan too (0.94.2)
- The camera zooms out to 1x, from the world (0.95.0)
- The map shows the whole area, zooms and drags (0.96.0)
- The Swell: a stirring land's monsters, more of them, real ones (0.97.1)
- The stories: the mages' sealing, the smith, the warrior (0.123.0)
- The boss gates in the Field: a lever on each side
- Grey in the gaps, black past the map
- Moving between areas: arrive clear of the doors, on a floor with walls
- The first five minutes, played as a new player
- The Big Field, and enemies that sleep when nobody is near
- The stirring lands (0.46.0)
- World events (0.48.0)
- Events measured, and guarded (0.49.0)
- The Lands window, and the next stir offered (0.50.0)
- One event line for what pays, and an open tab told of a new build (0.50.1)
- The Events tab's calendar (0.51.0)
- The whole calendar, a year ahead, days in hotbar boxes (0.52.0)
- The alcove skeletons (0.60.0)
- The Big Field, dressed and walled all round (0.61.0, 0.62.0)
- The crypt over the Big Field (0.63.0)
- The way to the first fight (0.92.0)
- The welcome card says the town as it is (0.194.4)
- The town's big tree, black behind its crown (0.194.1)
- The difficulty countdown, and the back corners drawn in order (0.194.0)
- The Big Field trimmed, one land an area, on the map (0.193.0)
- The difficulty dials: more of each placed monster, and tougher (0.192.0)
- The fire in the furnace, smoke from the chimney (0.187.1)
- A flag that starts the hero talking (0.186.2)
- Signs the owner writes in the game, and a first fight of three (0.186.0)
- The town rebuilt: a first fight on the way in, and signs that say what you type (0.185.0)

## gm-panel.md

- Teleport: the server spaces the group, the client keeps it out of the walls
- Move Players: a name box, the list of who is online, and Go to beside them
- Give item and Save history: a player's bag, and their character as it was
- Immune to effects: the switch beside God mode (0.133.0)
- A neater GM panel, step 1 (the same 0.133.0)
- God mode is the owner's switch, and the ordering is the whole feature
- There are no debug keys; the owner panel does their work
- The staff desk had no door
- The GM panel, tidied, live and one tab more (0.112.1)
- The owner's item catalogue, and the owner's level
- Every gift the owner makes is counted, and what it came to (0.20.0)
- A co-owner, let in by the owner's switch, and a player's level (0.21.0)
- Player stats on the GM panel (0.47.0)
- The Health tab: the live server on the GM panel (0.78.0)
- The damage meter (0.81.0)
- The fight log (0.82.0)
- The enemy meter, phase 1: damage TAKEN (0.83.0)
- The enemy meter, phase 2: what hit me (0.85.0)
- Spawn: any monster round the owner, in any area (0.151.0)
- Props added and taken away: Copy, Delete and the props box (0.188.0)
- Move things' Save, without a warning (0.187.2)
- Move things: the owner drags the world, and Save writes the scene (0.187.0)
- The sign pen, dressed (0.186.1)
- Infinite mana: the switch in the GM panel (the same 0.180.0)
- The GM panel's tabs as rows (0.168.13)

## endless.md

- The Endless's swarm runs lighter (the same 0.133.0)
- The Endless: a corridor, a door, and a horde of thousands (0.93.0)
- The Endless for a party: one countdown, one clock, one swarm (0.93.3)
- Feel each land, and more elites (0.93.3)
- The Endless's chest: elites and bosses pay into it, loot only (0.93.4)
- The Endless keeps your loot, and far attacks hit the swarm (0.94.1)
- The horde reaches a player at the back wall (0.94.2)
- The swarm keeps off the walls, and the wave cuts it all (0.96.0)
- Faster each stage, and a crowd round you is deadly (0.96.0)
- Four players and 5,000 slimes, two-thirds the size (0.148.0)
- Under budget, and still the horde: see-through spikes, a busy computer holds the crowd (0.149.0)
- The Endless's lag tests: slimes, health, numbers, spikes (0.150.0)
- The crowd's room, in parts too (0.150.1)
- The Endless's chest waits for the server's count (0.159.0)
- Slimes merge in a party, marbles and all (0.190.0)
- The slimes come to the door too (0.189.2)
- The Endless door is the line; Repair mends every wall; the Descent asks once and says its bars; no landing in the black (0.189.1)
- Marbled slimes (0.184.0)
- Slimes meet, the lava pushes them, the big ones are heavy (0.183.0)
- The crowd waiting shows nothing (0.180.0)
- Waiters walk in (the same 0.179.0)
- The magnet, and the tide pushes the slimes (0.179.0)
- Slimes merge in the Endless, alone (0.177.0)

## descent.md

- After the first Descent: aim, the pick, the map, the arrow, houses, one stir (0.112.1)
- The Descent, kinder: a ward, softer hits, smaller rooms, waves (0.115.0)
- The Descent goes deeper: seven floors, elites in every fight (0.123.0)
- The lands shine: hazards, double keepers, Impossible rooms, the Deep (0.124.0)
- The floor itself fights: sparks, hail, bubbles, gusts, flares, rocks, wisps, gas (0.127.0)
- The mixes react: puddles, explosions, steam, shocks, ice, the wind (0.128.0)
- A party is hit harder in the Descent (0.128.0)
- The Descent bites: piercing, stacks, lasers, a louder floor (0.129.0)
- Every class in the Descent, each its own upgrades (0.125.0)
- The Descent together: a party's own Descent, one run (0.126.0)
- The Descent: the warrior's roguelike run down a crypt (0.112.0)
- A tidier Descent plate, and waystones that explain themselves (0.134.3)
- A won room stays won (0.134.4)
- The Descent's ward ring at each class's feet (0.194.2)

## crownfall.md

- Crownfall: a brick breaker through the monster kingdoms (0.162.0)
- Crownfall: the Kingdom of Wind (0.163.0)
- Crownfall: the Kingdom of Water (0.164.0)
- Crownfall's frame, made over (0.165.0)
- Crownfall: five more bonuses (the same 0.165.0)
- Crownfall: the Kingdom of Ice (the same 0.165.0)
- Crownfall: the Kingdom of Earth (the same 0.165.0)
- Crownfall: the Kingdom of Fire (the same 0.165.0)
- Crownfall: the Kingdom of Dark, the last (the same 0.165.0)
- Crownfall on a phone: a slider and a tap (0.166.0)
- Crownfall draws less (0.166.1)
- Crownfall can always be cleared (0.166.2)
- Crownfall's slider never sticks (0.166.3)
- Each finger moves by its own step (0.166.4)
- The final fireball (the same 0.166.4)
- A Crownfall boss is the field (0.166.5)
- Crownfall's tile has a picture (0.168.0)
- More power in Crownfall, the paddle under the mouse, a table without a freeze (the same 0.186.1)
- Crownfall's map screen, neater (0.168.6)
- Crownfall lighter still; leaving never traps (0.168.8)
- The Sprite throws fairer (0.168.9)
- Crownfall: no smoothing (0.168.11)

## pinball.md

- The Beholder's Table: pinball, step 1 (0.167.0)
- The Beholder's Table pays, and plays on a phone (0.168.0)
- A rattled ball freezes the bumpers, then they thaw (0.176.6)
- The camera keeps up with a falling ball; the launch is seen (0.168.2)
- The kickbacks moved up the side walls; the table opens quicker (0.168.2)
- The table loads behind a cover; the catchers higher; the wind an updraft (0.168.3)
- Prongs, a cooler phone, a ball lighter than water, a wider view (0.168.4)
- The camera leans toward a wall; shorter prongs (0.168.5)
- Pinball draws less each frame (0.168.7)

## minigames.md

- Minigames: a button on the bar, the Endless once a day, a door one way in (0.93.3)
- The Healer's Run: a shooter with the healer as the ship (0.98.0)
- The Forge: the tank's world, an island that floods slice by slice (0.119.0)
- A run's end takes what the monsters fired (0.119.2)
- The Dynamite held, and a tenth of the mana in the Forge (the same 0.119.2)
- The Forge pays: once a day, a chest by the arrival, the best time kept (0.120.0)
- The Forge's gear, its eruption, and rarer pets (0.121.0)
- Cut the Cloth, step 2: lands, saws, elites, the Plague Mother, pickups, gold (0.131.0)
- Cut the Cloth: the old map cut away from the slimes (0.130.0, step 1)
- The island is wiped: the volcano's heart (0.122.0)
- The giant meteor: a star a wave drops, claimed, called down (0.111.0)
- Tap the screen to drop a meteor (0.110.3)
- The minigames' stick is mounted and read as it lies; the mage keeps her side (0.110.2)
- The minigames on a phone: a stick of their own (0.110.1)
- The Mage's Stand: the wall breaks anywhere, and bombers (0.110.0)
- The Mage's Stand: upgrades every 3 waves, evolutions, a tidy screen (0.109.0)
- The Mage's Stand (0.108.0, step 2: the owner's alone)
- Every minigame open, and where the teleport pads land (0.158.0)
- The Forge's sprites are booked too (0.160.0)
- The Forge together (0.160.0)
- The Mage's Stand together (0.161.0)
- Every minigame's start panel, and Ready first (0.161.0)
- Cut the Cloth together (0.161.0)
- Down in a Forge party, and the dome's heat on every screen (the same 0.186.0)
- The Minigames card is a grid (0.168.1)
- Cut the Cloth a picture (0.168.10)
- Highscores: every minigame's top ten (0.169.0)

## ui.md

- A Label that shares a row gives way
- A colour that cannot change is a state that cannot be told apart
- Events scroll away, states must not
- Fewer clicks (0.93.3)
- The HUD bar: its keys, what is open, the shop, a run ready (0.113.0)
- Sharp pixels: every art pixel the same size (0.114.0)
- No right-click menu on a text box (0.119.1)
- The login screen and the Minigames card, updated (the same 0.119.1)
- One look for the whole game: the hotbar's frames (the same 0.120.0)
- A game key takes the keyboard back from a clicked menu
- Escape closes every window, from one list
- A window is never made bigger than the screen
- Three screens at three refresh rates: window mode, monitor, Match screen
- Text size and the style fonts
- Keys you can change
- The kill record: every monster, with its picture
- Options explains itself: the help bubble (0.64.0)
- The Credits: Options > Credits (0.11.1)
- Pets, the map, the kingdom board, Options and the owner panel on day 1
- The first sound: the teleport, and a tone nobody can hear
- A held direction is let go when the keyboard goes elsewhere (0.19.1)
- Windows snap to their text (0.75.0)
- The window sweep (0.88.0)
- A loading screen from Play until the town is ready (0.178.0)
- A wide screen fills (0.168.12)
- The bag matches the HUD; on the way in (0.168.13)

## phone-and-browser.md

- A font with no glyphs of its own draws on Windows and not in a browser
- A phone on its side fills its screen (the same 0.134.7)
- Phones move the world 60 times a second (the same 0.134.6)
- On a phone: the touch pad (0.53.0)
- The pad in the game's own art; a phone's battery (0.54.0, 0.54.1)
- A finger held is the right-click; a phone kept cool (0.55.0)
- What you did is saved, a phone can do what a mouse can (0.56.0)
- The three left over from 0.56.0 (0.56.2)
- The phone's screen is the game's (0.91.0)
- A tap on the left strikes; the map pinches; Attack where the thumb is (0.145.0, 0.145.1)
- Thirty on a phone; the readout judges the cap (0.146.0)
- A phone left alone draws less; physics catches up 2 ticks (0.147.0)
- No auto-aim on a touch screen (0.155.1)
- Lighter on a phone: the crowd's steps, the readout as a picture (0.155.1)

## performance.md

- The map's key, and sleepers off the engine's frame lists (0.135.0)
- The readout's lag points, markers and verdicts, and the lag tests (0.138.0)
- A boss's spikes drawn together: rings, sparks and pools (0.137.5)
- The town's floor and water in chunks (0.137.3)
- The boss areas: the Arena's floor in chunks, the Crowned's room left whole (0.137.4)
- Copies killed together come back by the clock (0.137.3)
- The GM panel built with the area, and a key's work named (0.137.3)
- The readout back from another window (0.137.2)
- A crowd goes in turns, and the copies live in holders (0.137.1)
- Uncap: the readout's switch for the game's top speed (0.137.0)
- The readout remade as a panel (0.136.0)
- The map's monsters, gathered over frames (0.135.8)
- No warnings as the game loads (0.135.7)
- The walls measured; a cheaper node hook; the map key scrolls (0.135.6)
- The Big Field's floor in chunks (the same 0.135.5)
- A monster's health number built as its bar first shows (0.135.5)
- A quicker Big Field load (0.135.4)
- Copies freed a few a frame, none left behind; wider copies; a lighter readout (0.135.3)
- A monster is placed before it is added (0.135.2)
- Splits over frames, numbers reused (0.135.1)
- Speed on day 1
- The new-content performance sweep (0.15.1)
- What a frame's draws are (0.168.7)
- A crowd sixteen times over, and other players' attacks in the tick (0.76.0)
- Who spent it: a hitch names the script that took it (0.151.1)
- The Testing Ground: the Endless's map with no run, for measuring (0.151.1)
- Find the limit: the Testing Ground sweeps a monster to the budget (0.152.0)
- The minigames measured, and their waves in parts (the same 0.152.0)
- Out of the way, what a sweep leaves, and the healer's orbs (0.153.0)
- Every shot, every effect, and a spawner that keeps its scenes (0.154.0)
- Health bars drawn together, the orb in layers, a phone at 40 (0.155.0)
- The bar along the bottom drawn once (the same 0.155.0)
- Every look drawn once, the stand-ins lighter, the readout's draws honest (0.156.0)
- Every batch size warmed on arrival, and a knock-out mid-volley (0.194.3)

## social.md

- A timestamp made on receipt measures when the reader turned up
- A feed that can only grow cannot be moderated
- Colour is yours, rank is a badge
- A trade changes two bags and only one of them asked
- A trade is made from the bag (0.93.0)
- Trading can be switched off, and a fresh find waits
- Chat, the way players will use it on day 1
- Chat safety: ignore, report, mute, the filter, new messages below
- Friends, guilds and trades on day 1
- Walk and talk: Enter opens chat, and chat stays up while you walk (0.18.3)
- Parties: a Party window, party chat, and the map (0.42.0)
- Party voice, and a name clicked anywhere (0.43.0)
- Voice settings (0.45.0)
- Chat you walk with (0.93.0)
- A name's menu on a right click, Town on the bar, three games opened (the same 0.186.0)
- The players menu, and a switch for combat that does not exist
