# Guide: social

Covers chat, friends, guilds, parties, voice, trades, moderation.
Search this file for a heading; do not read it whole.

<!-- The sections below are moved word for word from CLAUDE.md (0.194.5). -->

### A timestamp made on receipt measures when the reader turned up

The sibling of the rule above, and the same mistake one step further on. Events
were finally scrolling and states were finally staying put — and every server
notice on screen was still lying about **when**.

`GET /api/server/broadcasts` has returned an `at` per message since the table was
created. `characterhud.gd` read `body` and `kind` out of each entry and dropped
the rest. So a notice was stamped, once system lines were stamped at all, with
the moment *this client happened to receive it*.

That is correct for exactly one player: the one who was already logged in when it
went out. **And the first poll after login asks `since=0`, which the server
answers with the tail of the table — up to a week of notices, delivered in one
second.** So the player who most needs the time is handed a week of history with
every line claiming to be now. It does not fail to inform. It misinforms.

Three things came out of fixing it, all worth keeping:

- **`push_system_line()` takes the server's `at`**, and 0 — meaning "now" — is
  right for exactly one kind of caller: a notice this client invented about
  itself ("Lost connection."), which has no server row behind it because the
  server was never involved.
- **A bare clock is only unambiguous for today.** `LocalTime.stamp()` grows the
  date only as far as it has to: `14:32` today, `Sat 14:32` inside six days,
  `Sep 21 14:32` beyond. Six and not seven, because at seven "Sat" means either
  of two Saturdays, which is the exact ambiguity the date is there to remove. The
  full date on every line would spend a third of a chat row repeating the same
  eight characters down the whole log.
- **The record is written whether or not anybody is looking.** `_push_message()`
  used to send a notice to the chat log *or* the fading message box, never both —
  so a player with chat closed got a few seconds of "Tunacan has gone hostile."
  and no trace of it afterwards. The box is an announcement and should fade; the
  log is a record and should not. They are different things and the old code
  treated them as two outputs for one message.
- **"Should fade" was a sentence, not a feature.** Nothing faded the box: a line
  left only when a newer one pushed it off the top, so the last five notices sat
  above the menu bar all session. `_age_messages()` fades each line on its own
  clock now (`MESSAGE_SHOW_SECONDS`, then `MESSAGE_FADE_SECONDS`). And the first
  poll's catch-up — the week-long tail — is written to the log without popping
  the box; only what arrives after it is news. "The log always gets it" had a
  hole too: chat is built on first open, so before that there was no log at all.
  Notices wait in `_unlogged_lines` until it exists.

**And one conversion, in one place.** `unix seconds + system bias, then
decompose` was written four times in this project — `chatpanel.gd`,
`loginmenu.gd`, `staffpanel.gd`, `ownerpanel.gd` — and the fourth copy had lost
the bias, so every date in the owner panel was UTC under no label: seven hours
out in Denver, thirteen in Sydney, and wrong in the way that looks like right.
It is `src/shared/localtime.gd` now, and the suite fails if any of those four
files grows its own `Time.get_time_zone_from_system()` again.

The honest limit, stated rather than hidden: that call reports the offset in
force **now**, DST included. **Since 0.11.2 a browser does better**: the web
build asks JavaScript for the offset in force *at each timestamp*
(`LocalTime.bias_minutes_at()`, kept by the quarter hour), so a notice from
before the clocks changed reads the hour it was. **A desktop still cannot** -
there is no timezone database to ask - so there a stamp from the other side of
a change is an hour out, a week-old broadcast twice a year. The system offset
is re-read once a minute (`BIAS_REREAD_MSEC`): it used to be read once and
kept, so a game left running across the change showed the old hour until it
was closed.

**Leap years and the calendar** (the owner, 7 Oct: "lets make sure my game
accounts for leap year etc"). Nothing in the game or the server counts days in
a month or in a year:

- **Every time is unix seconds**, stored and sent, and **every duration is
  seconds** - a ban of N days is N x 86400 seconds, a trade hold 48 hours, a
  trusted computer 30 days, "3 days ago" - which no leap year changes. SQLite
  is never asked a date question. The server writes a date into text in one
  place a player could see - a rollback's line in the staff log, labelled UTC -
  and its scripts (killwatch, deathwatch, the backup names) print the server's
  own clock, which on the droplet is UTC.
- **The calendar appears only where a time is shown, and that is LocalTime**,
  which takes every day, month and weekday from Godot's `Time`.
  `_test_the_calendar()` holds Godot's calendar against Howard Hinnant's
  days-to-civil for every day of 1970-2199, both directions and the weekday,
  then LocalTime on Feb 29 2028 (a Tuesday), the day after Feb 28 2100 (Mar 1:
  not a leap year), New Year's Eve, a stamp seven days after Feb 29, and both
  of Denver's changes of clocks with a stand-in for the browser.
- **The kill record's "counted since" is the player's date** now; it read the
  UTC date, so a record begun on the evening of the 6th in Denver said the 7th.
- The website's visitor counter keys its days by UTC (`toISOString()`), so it
  has neither problem.

### A feed that can only grow cannot be moderated

`chatpanel.gd` was append-only, and nobody noticed because appending is all a chat
log ever looks like it needs to do. `_poll()` asks `/api/chat?since=<cursor>` and
calls `_add_line()`; the only way a line ever left was `pop_front()` at
`LINES_KEPT`. So when a mod deleted a message the server row went, the line stopped
reaching anybody who had not read it yet — and **stayed on every screen that
already had it** until a hundred more lines pushed it off or the player closed the
game. That is exactly the set of players the deletion was for.

Pictures were worse. The server now drops the image row when the last message
showing it goes, so the bytes 404 — but a client that already decoded one holds the
frames in `_pictures`, and again that is the people who saw it.

`_remove_lines(channel, ids)` closes it, off the `removed` list the poll now
carries. Three things in it are the actual lesson:

- **The open viewer is the case that makes it worth doing properly.**
  `_sweep_pictures()` deliberately *spares* `_viewing` — correctly, for its own job
  — so sweeping first keeps the picture alive and leaves the overlay up in front of
  the one player most needing it gone. `close_viewer()` runs **before** the sweep.
  After that the existing sweep needs no changes at all: it rebuilds the live set
  from whatever the feeds still hold, so it drops the picture without knowing
  anything about deletions.
- **Removals run after additions.** A line posted and deleted inside one
  three-second poll arrives in the same response as its own removal. Process the
  removal first and the line survives for ever.
- **An id of `0` must match nothing.** A system notice — a maintenance banner, a
  kick message — is a line this client invented and has no server id, so
  `line.get("id", 0)` returns `0` for it. A removal list that treats `0` as an id
  quietly deletes every one of them.

All three sabotage-tested, and `_test_chat_deletions_reach_the_client()` is a
**behavioural** check rather than a text one: `_remove_lines()` is pure logic over
`_feeds`, so the suite instantiates the script bare, fills `_feeds` itself (which is
all `_ready()` would have done that the function reads), and asks. Only the two
wiring facts — that the poll reads `removed`, and that it does so after the
additions — are checked as text, because no bare instance can prove them.

### Colour is yours, rank is a badge

Names used to be painted by rank — owner gold, dev blue, mod green, everyone
else parchment — and the colour a player picked in Options was drawn over their
own head and nowhere else. For staff the slider did nothing at all, because a
staff name was locked to its rank colour. It was reported as "name colours did
not update", which was exactly right.

The rule now:

- **The colour is the player's.** The server stores the hue (`users.name_hue`,
  `PUT /api/account/name-colour`) and sends it with every name: chat lines,
  friends, the players menu, the guild roster. Chat keeps it as a snapshot per
  line, like the guild tag. `null` means "never chose" and draws Settings'
  default — the default lives in one place, `settings.gd`.
- **Rank is a badge a player cannot choose.** The owner's crown, and `MOD` /
  `DEV` in the rank colour (`Api.RANK_COLOURS` colour the badge now, not the
  name). Once colours are free a colour proves nothing — a player can pick the
  owner's gold — so the badge, drawn from the server's `role`, is the part that
  has to be true.
- **One function draws a name in every list:** `src/shared/nametag.gd`,
  preloaded (no `class_name`, so a fresh checkout does not need an editor
  rescan). Chat, friends, players and guild all go through it; the suite fails
  if any of them paints a name with `colour_for_role()` again.
- **`Api` keeps the setting and the server in step.** The login's hue is written
  into Settings (a second machine draws the first one's choice); moving the
  slider pushes the new hue once it stops (`NAME_HUE_PUSH_DELAY`); a colour
  picked before the server kept one is uploaded rather than lost.

**The first live run found the trap `_line_from_server()` warns about.** Every
name in chat came out in the default gold while the friends list beside it had
the real colours: the server sent `name_hue`, and chat's line copy did not carry
it. The suite now hands that function a real server message and reads the line
it draws, instead of checking for the key by text.

### A trade changes two bags and only one of them asked

Found by driving a trade between two real accounts, with the game client as one
of them. Four defects, each invisible from the side that was doing the testing:

- **Whoever accepts FIRST was told nothing.** The second accept's request runs
  the trade and gets the result; the first player's window just emptied, their
  bag went on showing what it had, and their next ordinary save - a whole-bag
  `PUT /api/character/inventory` - **deleted the item they had just received.**
  Now the server flags both characters and refuses that stale save with the bag
  it holds (409); the trade poll and the HUD's broadcast poll deliver the same
  result. (Saves carry no bag now - "The bag is the server's" - so the two
  polls, and a move refused as stale, are what deliver it.) All of them hand it
  to `CharacterData.apply_server_carry()`,
  which adopts it (the live character AND the cached slot, so switching back
  cannot resurrect the old copy) and emits `carry_adopted`; the HUD announces
  it once, in the same sentence the history uses (`TradePanel.result_line`).
- **The person asked was never told.** The window polled the trade only while
  open, and nothing made them open it. The broadcast poll now carries a one-line
  `trade` summary; `_read_trade()` lights the strip and the Trade button (a
  dot) and toasts once per trade.
- **A typed name went to the other player's first character.** The window sent
  `to_slot` 0. It now sends no slot, the poll tells the server which character
  this is (`_broadcast_path()`, and one poll on arrival rather than ten seconds
  later), and the server decides.
- **Accept agreed to whatever was standing when it landed.** It now sends the
  revision the window drew; a 409 redraws the offer and says it changed, and a
  change the poll brings in is pointed out and flashed, never slipped in.

**Guild chat was the same bug, reported the same week.** The server had guild
chat from the day guilds landed - send, read, the "are you in one" check - and
the chat window refused it in four places without asking: opening the tab, the
poll, Say and the picture button, all saying "Guilds are not in the game yet."
Now `_local_refusal()` is the one gate (only a whisper to nobody is refused
locally), `_poll_path()` asks for guild chat like any other room, and
`_apply_read()` shows the server's own `notice` when `available` is false and
takes exactly that notice down when the room opens. The server words "no guild"
once (`GUILD_CHAT_NO_GUILD`) for both reading and writing.

**Staff can read a trade now.** The desk's third tab under a player, Trades,
pages `GET /api/staff/trades` by its pair cursor (`trade_cursor()`), says each
trade in the player's own words (`TradePanel.exchange_text`), carries the trade
id the ledger names in the tooltip, and opens the other person on a click.
Loaded when the tab is opened and when a new pick is made with it open.

**The Friends header is the guild header's shape** - a title over a line in
words ("2 of 4 friends online", "nobody on your list yet") and requests
waiting called out beside it, one flat ×, and no R: the list re-reads itself.

**The HUD's poll handler is `_apply_broadcast(data)`, split from the request.**
Every reader is called from there, so a reader written and tested but never
called from the poll - this project's most repeated bug - fails a check that
drives `_apply_broadcast()` with a server-shaped answer. The two old checks on
the cursor, which read the source, became checks on what it does.

### A trade is made from the bag (0.93.0)

The owner: "i find trade screen pretty annoying also we need to upgrade the
way it works", and all four of: too many steps, the window in the way, the
deal hard to see, starting a trade. Your side listed every item you held,
each with a number box, in a 580 by 500 window in the middle of the screen,
and the one asked saw only a dot on the Trade button. Nothing changed on the
server; tradepanel.gd's header has the list.

- **The one asked gets a card** (`src/ui/trade/tradeprompt.gd`, made by the
  HUD's `_ready()` with `TradePrompt.attach(self)`): "bob wants to trade with
  you." with **See offer** (`toggle_trade()`) and **No thanks** (the
  window's Decline, `POST /api/trade/cancel`; a 404 means it had already
  gone). `_read_trade()` puts it up while they asked and you have not
  answered, and with it up the strip stays quiet - one place says it. A trade
  answered No is not put back by a poll already in flight. The Trade button
  keeps its dot.
- **Beside the bag.** A new trade on screen (and the window opened on one)
  opens the bag and stands left of it, level with its top - right of it when
  the left has no room (`docked_at()`, `_bring_the_bag()`). Only then: once up,
  either window may be moved. The window is 440 wide, the lists 132 high.
- **Your side is what you give.** An item goes on by a double-click in the
  bag or a hotbar key (a finger held, on a phone) or by dragging it onto your
  side (`set_drag_forwarding` on the column, `_can_drop_offer()` - never from
  the bank or a loot bag); a stack has - and +, everything an x
  (`_offer`, `add_from_bag()`, `_step_quantity()`, `remove_from_offer()`).
  The double-click is the bank's rule exactly (`_wire_bag()`): wired only
  while a trade is on screen, `held_is_double_click` with it, and left alone
  if the bank already holds the bag.
- **You give / You get**, each with its worth and "· accepted"
  (`column_header()`); names give way with "…" so the columns stay even.

`_test_a_trade_is_made_from_the_bag()`. Played with two accounts against the
local server (the second a script): the card, See offer, the window beside the
bag, their potions arriving, two of ours given from the bag.

### Trading can be switched off, and a fresh find waits

6 Oct (E3_SCOPE.md, option B, with the owner's "allow trade to finish"). The
kill is still the game's word, so a cheated drop is real loot and a trade is
the only road between accounts; the gates are on the server (api/CLAUDE.md,
"Trade gates") and the game only says so.

- **The GM panel's Testing tab** has "Trading", a CheckButton beside the
  other world switch, PvP (on the Server tab it made that tab the tallest, and
  its wrapping status line then changed the window's height between tabs),
  showing `/api/status`'s `trade` and posting `/api/server/trade`
  (`_refresh_trade()`, `_on_trade_toggled()`, with `status_request` and
  `post_request` as the suite's seams). Off says how many open trades may
  still finish. Owner only, here and on the server.
- **The trade window asks when it opens on the start page**
  (`_check_trading_open()`): off, it says so and disables Open trade before
  anybody types a name. No answer leaves the button alone - the server's own
  503 says it anyway, in the same words (`TRADING_OFF_TEXT`).
- **A held piece** (a mythic or a Perfect found in the last 48 hours) is
  refused by the server when it is offered; the window shows the server's
  sentence, which says when it can go. Nothing here knows about holds.
- The staff log words it "changed trade switch", and names the owner's level
  and skill tools.

`_test_the_trade_switch_reaches_the_game`; the rules are `test_tradegates.py`.

### Chat, the way players will use it on day 1

A sweep of chat with the real game against the real server found these. Each is
held by a suite section.

**One message is one line** (`_test_chat_is_one_line_per_message`). The server
stored whatever was typed. Some real damage:

- One message of 150 newlines was 150 blank lines on every screen, which wiped
  the window.
- A newline let a player print "12:00 [SERVER] Server restarting" on a line of
  its own.
- A bidi override printed a message backwards.
- A message of nothing but zero-width spaces was a blank line under a name.

The server now cleans all of this (`clean_player_text()`, see the API's
CLAUDE.md). `ChatPanel.one_line()` does the same as a line is drawn, for lines
stored before the rule. ZWJ stays, since emoji are built with it.

**A new line is added, not the log rebuilt** (`_test_chat_keeps_your_place`).
Every arriving line used to call `_render()`, which destroyed and rebuilt the
whole log and scrolled to the end. Measured with fifty lines:

- A line cost 35 ms, so a busy world chat stuttered the game while it was open.
- A player who scrolled up to read was pulled back down whenever anybody spoke.

Now `_append_to_log()` adds the one line (about 1 ms) and drops the oldest past
`LINES_KEPT`.

- The log follows only a player already reading the newest lines, or one who just
  sent a line (`_stick_to_bottom`).
- A reader further up keeps their place, including when staff remove a line
  (`_render(true)`).
- A poll's lines decide once, as a batch, because the layout does not catch up
  between them.
- Two things keep a tab switch correct:
  - A feed reset moves `_feed_generation`, and a poll answer that left before the
    reset is dropped. Otherwise `/r` showed the reply and none of the
    conversation it answered.
  - The first read after a reset replaces the screen in one render
    (`_redraw_on_next_read`), instead of landing under the old lines.

**Whispers reach you** (`_test_whispers_reach_you`). The chat window reads only
its open tab, while it is open, and the Whisper tab shows only a conversation with
a name you already typed. So a whisper sent to a player reached nobody. That was
measured: two whispers, chat shut, then open on World, and nothing anywhere.

- The broadcast poll now carries `chat_news`: the newest whisper to you (who,
  what, when), and the newest guild and friends lines by somebody else.
- `_read_chat_news()` pops "X whispers: ..." and lights the Chat button with a
  dot.
- The chat window opens on that conversation.
- Open on another tab, the Whisper tab lights and the notice says
  "X whispered you. /r to answer."
- `/r` answers whoever whispered last.
- The first poll is where "new" starts. A whisper from within
  `WHISPER_CATCH_UP_SECONDS` before logging in is still said.
- This state is static on the HUD, per login. Every area has its own HUD, and
  kept per HUD, the same whisper was said again in every area walked into.

### Chat safety: ignore, report, mute, the filter, new messages below

Asked for after the chat sweep, for day 1. `_test_chat_filter`,
`_test_chat_safety_menu` and `_test_staff_reports_and_mutes` hold the client;
the server's rules are in the API's CLAUDE.md, "Chat: ignore, report, mute".

- **Click a name in chat** for a menu: Whisper, Ignore, Report (five reasons),
  and for staff above that player, Mute 10 minutes / 1 hour / 1 day and
  Unmute. Not on your own name; Ignore is greyed on staff, which the server
  refuses. The name is a `[url]` in the line's RichTextLabel
  (`_clickable_name`, `_wire_name_click`), and the menu is one PopupMenu built
  on first use.
- **Commands**: `/help`, `/ignore`, `/unignore`, `/ignored`, and for staff
  `/mute name minutes reason`, `/unmute`. Anything starting `/` and a letter
  is a command and is never sent - a typo'd command said out loud in world is
  worse than it not working.
- **Ignoring takes their lines off the screen at once** (`forget_author`),
  every tab, rather than waiting for the next poll to leave them out.
- **A muted player's box says so before they type** (`_set_muted`, from the
  read's `muted`), and a send refused for it says how long and why.
- **The language filter** (`src/ui/chat/chatfilter.gd`, the `chat_filter`
  setting, on by default, in Options). Whole words and their endings only -
  "class", "assess" and Scunthorpe are left alone - with look-alike symbols
  and stretched letters caught. Display only: the server keeps what was said.
  `ChatPanel.shown_text()` is the one door, used by the log, captions and the
  HUD's whisper pop-up. The list is ROT13 in the source.
- **"New messages below"** under the log when a line arrives while the player
  is reading further up. It goes when they reach the bottom or click it.
- **Staff**: a Reports tab, mute buttons and the mute's state in a player's
  Actions tab, mutes on the record, and the Staff button counts open reports
  from the poll (`_mark_open_reports`).
- **The Reports tab is a card per reported player** (day 1: one spammer's
  twenty lines were twenty rows). A card says how many lines, how many
  people, why and when, shows their newest lines (each with a Delete while
  it is still in chat) and has one Open, Mute 1 hour and Dismiss all
  (`_make_player_card()`); a card about your own rank only opens the player.
  Mute is one request: the server closes the player's reports itself when
  they are muted, kicked or banned, from anywhere. The tab and the Staff
  button count players, not lines. A server from before the cards (no
  `players` in the answer) still gets the old per-line rows.
- **Fixed while here**: a 429 in chat showed "one picture every few seconds"
  for every kind, so typing fast was reported as a picture problem.

### Friends, guilds and trades on day 1

A sweep with two real accounts: the game on one, a scripted second player on
the other, against the real server.

- **Founding a guild did not show what it cost.** The server took 5,000 (1,000
  carried, 4,000 from the bank) and the game went on showing 1,000 and 4,500
  until a relog, so the shop offered what the server then refused. The
  founding answer carries `carried_gold` and `bank_gold` now, and the guild
  panel's `_act()` hands any answer to `CharacterData.adopt_server_gold()`,
  which copies whichever of the two it finds. The owner's gold grant had the
  same half-copy (the purse, never the bank) and uses it too.
  `_test_founding_a_guild_shows_what_it_cost` holds it, through the panel's
  `post_request` door.
- **A friend request or a guild invitation reached nobody.** Both are answered
  from a panel, and nothing told the player to open it. The broadcast poll
  carries `asks` now: how many of each are waiting, and the newest. The HUD
  lights "Friends •" and "Guild •" while anything waits and says the newest
  once ("caster asked to be your friend. Open Friends to answer."). The state
  is static per login, like the chat dot, so a door neither repeats the toast
  nor darkens the button. `_test_a_request_waiting_on_you_lights_its_button`
  holds it; the asker's notice says so now instead of "They will see it next
  time they look".
- Worked as they should: asking, refusing yourself, a name that does not exist,
  accepting, online and "1 min ago" presence, removing; founding (a bad name
  refused before anything is sent, the cost paid from both piles), inviting,
  joining, guild chat with the tag over the name, promoting, demoting,
  removing, the two-press disband; a trade of two potions for 100 gold, taxed,
  with both bags right on the server and on screen.

### Walk and talk: Enter opens chat, and chat stays up while you walk (0.18.3)

The owner, after his first game with somebody else: "i cant see chat while i
walk stopping to chat is a hassle i was thinking enter would open chat and we
could keep it a transparent box on hudscreen", and, pointing at the HUD's
floating notice box, "maybe we could see chat here or something like this".

Two things made chat a place you stopped at. Opening it put the keyboard in
the box and nothing ever gave it back - a send called `entry.grab_focus()`
again - so `player.gd`'s `_typing_in_ui()` held the character still until the
box was clicked away from. And a solid window that size, over the world, is a
window you close.

- **Enter opens chat with the keyboard in the box** (`characterhud.gd`
  `_chat_key()`, `is_chat_key()`, `open_chat_to_type()`): shut, it opens
  (`open()` focuses the box); open, `ChatPanel.focus_entry()`. Read in the
  HUD's `_input`, first, before the GUI, so a button a click left holding the
  focus cannot take the press. A text box that has the keyboard keeps Enter -
  it is that box's (the chat box sends). `keybinds.gd` had reserved Enter and
  the keypad's Enter for chat all along, and nothing listened for them.
- **Enter sends and hands the keyboard back** (`hand_back_keyboard()`, in
  `_send()`'s success where the `grab_focus()` was). Enter on an empty box
  just hands it back - unless a picture is waiting, when the empty line is its
  caption and it sends. Walking and attacking work the moment the line is
  said; Enter again to say the next.
- **Up and not typing, the window is see-through** (`_refresh_look()`): the
  frame (`IDLE_FRAME_ALPHA`), the title bar, the tabs and the entry row
  (`IDLE_CHROME_ALPHA`) go, and the lines stay on the log's backing at
  `IDLE_LOG_ALPHA` - `self_modulate`, so the backing fades and the lines do
  not. Typing in either box (the message box or the whisper name box), or the
  mouse over the window, draws it whole again. The mouse is read from motion
  events in `_input` (`mouse_at()`), taken into the frame's own coordinates;
  nothing polls it, as the window rule in `_test_panels_are_windows`
  asks. Shut, the window forgets the mouse, so it never opens awake.
- **Nothing new is fetched.** It is the same window, polling every
  `POLL_SECONDS` while open as it always did; a player who never opens chat
  still never starts the timer. The floating notice box still stands down
  while chat is up.
- Tests: `_test_chat_walk_and_talk` (Enter and the keypad's from the game and
  from a clicked button, not from a text box, only the press; the HUD wiring;
  open to type, Enter on an empty box out, the see-through look and the whole
  one, the whisper box, the mouse over and off by real motion events, a window
  shut under the mouse; a send hands back).

### Parties: a Party window, party chat, and the map (0.42.0)

The owner: "we need to be able to start parties so we need a tab for parties",
and of what a party should do, "Party tab + members", "Party chat", "Party on
the map" - and "monsters on map also by element color". (Shared XP was offered
and not chosen.)

- **The server keeps the party** (app.py, PARTIES; test_parties.py). Two to
  `MAX_PARTY_MEMBERS` (4). Anybody with no party may ask somebody; the party
  is made when they accept, the one who asked leading it. The leader asks,
  removes and hands it on; anybody leaves; a leader leaving hands it to the
  longest there; down to one, it is gone. An invitation waits
  `PARTY_INVITE_SECONDS` (120) and is asked, never imposed. Routes:
  `GET /api/party`, `POST /api/party/invite`, `respond`, `leave`, `kick`,
  `lead` - each answers with the whole party again.
- **Party** (src/systems/party.gd, class_name): the party you are in - id,
  leader, members - from the broadcast poll's `party` (`_own_party()`) and from
  every Party window answer. Static and per login (`kept_for`): a new login
  never sees the last account's party. `revision` moves on each change, so a
  name drawn from it knows to repaint.
- **The Party window** (Social > Party; partypanel.gd, a PanelWindow): each
  member's class, level and area (or "away"), a LEADER mark, and a health bar -
  yours from your own character, a member in your area from their picture
  (0.41.0's health in the state), anybody else from their last save - read
  again every `REFRESH_SECONDS` (3) while open. Join and No for an invitation;
  Lead and Remove for the leader; an invite box while there is room and you
  may ask; Leave. **Invite to party** is on the players list's right-click
  too. An invitation lights Social > Party with "pamy invited you to their
  party. Open Party to answer." (`_read_asks`, kind "party").
- **Party chat**: the chat window's Party tab. The server's `party` channel is
  stamped with the party's id like guild chat, so a line said in one party
  never shows in another, nor to somebody who left; the poll's `chat_news`
  lights the Chat button for it.
- **Their names in the party's colour** (`Party.COLOUR`), over their heads
  (remoteplayer.gd `_paint_plate()`, repainted on `Party.revision`).
- **The map** (mapscreen.gd, MONSTERS AND YOUR PARTY): every monster still
  alive on ground you have explored, as a dot in its element's colour
  (`Element.colour_for`; a boss bigger) - not through the fog, which would
  draw the map you have not found - and everyone in your party standing in
  this area as a ring in the party's colour with their name. Only this area:
  the presence server tells a game about its own area, and the Party window
  says where the rest are.
- `_test_parties`, and the window lists that hold every window, the Social
  dropdown, the players menu and the chat channels.

### Party voice, and a name clicked anywhere (0.43.0)

The owner: "I really really want the option for voice chat in game for
parties ... could even be a flappable switch", and "clicking over a person
should have add friend inv to guild or party and report button that syncs to
our mod/dev/owner same thing in chat if i hover over some ones name". Asked
how voice should be built, he chose "Browser voice + Cloudflare TURN".

- **Why the browser.** Godot's WebRTC carries data, not sound, and has no echo
  cancellation. The browser's calling has the microphone, Opus, a jitter
  buffer, echo cancellation, noise suppression and gain. So on the web the
  game hands the call to it: `VoiceBridge.SOURCE` (src/systems/voicebridge.gd)
  is JavaScript put into the page once as `window.elusionVoice`; the bridge
  calls it. **No backslash in that JavaScript** - it sits in a GDScript string
  (the suite checks), and **no method named like an Object method** (`call`,
  `connect`, `set`, `get`): `dial`, `hear`, `status`. Off the web there is no
  bridge, and the switch says voice is in the browser version.
- **A mesh through a relay.** One call per other member (a party is at most
  four), every one through the TURN relay the server names, with
  `iceTransportPolicy: "relay"` - nobody sees anybody's address. The server
  hands out short-lived relay credentials (`GET /api/party/voice`, only to a
  party member) made from its own TURN key; only `ELUSION_VOICE_DIRECT=on`, for
  a test on one computer, says "all".
- **Who calls whom** (presence.py, PARTY VOICE): a game in voice says so
  (`{"t": "vs", "on": true}`); it is told who is already in (`"in"`) and calls
  each (`dial`); they are told it came (`"join"`) and wait for its call. So of
  any two, exactly one calls. A call's setup goes over the presence socket
  (`"vc"`), which passes it only between two in voice in the same party.
  **Every meeting is a new call**: somebody already known saying they joined
  again (their link dropped) is hung up first and calls anew.
- **Voice** (src/systems/voice.gd, an autoload after Presence): the switch,
  the relay, the microphone (`MODE_OPEN`, or `MODE_PUSH` on **Push to talk**,
  V), **Mute my microphone** (B) - both rebindable on the Controls card - each
  other voice's volume, who is speaking (`speaking()`, the page's loudness
  over `SPEAKING_LEVEL`). Mode, mute and volumes are kept in
  `user://voice.cfg` (`Voice.path`). Off by itself when the party goes, when
  the server says so (`"off"`), or the browser refuses the microphone; the
  window losing focus lets go of push-to-talk.
- **The Party window**: Voice switch, Open mic / Push to talk (with its key),
  Mute, a line saying why voice is off or how to talk, and Voice settings
  (below); for each member in voice a speaker that lights while they talk.
  **Over their heads**, a lit speaker beside the name while they talk
  (remoteplayer.gd `TalkMark`).
- **A name, clicked** (src/ui/players/playermenu.gd, `PlayerMenu`): the name
  over a player in the world is a button now (the plate takes the click, so it
  never swings) and opens the HUD's player menu (group `player_menu_host`,
  `open_player_menu()`); the Players window and a chat name show the same
  items - Whisper, Add friend, Trade, Invite to party (not for somebody in
  yours), Invite to guild, and Report with a reason. Chat keeps "Report this
  message" for a line; a hovered chat name is underlined under a pointing hand.
  Each item goes where it already went (`CharacterHUD.player_action()`).
- **Report a player** (`POST /api/report/player`): a `chat_reports` row with
  channel `player` and a negative `message_id`, so it sits on that player's
  card on the staff Reports tab, counts in the badge and closes with the same
  buttons; the staff card says "the player" and does not quote it.
- `_test_names_open_the_player_menu`, `_test_party_voice`. The browser side was
  run for real: two exported game clients in Chromium with fake microphones,
  logged in, in one party - both in voice, the call connected, sound both
  ways, the mute key silencing one, and the party ending turning voice off.

### Voice settings (0.45.0)

The owner, on the Party window: "add a settings for it in that menu so players
can adjust voice volume". He chose all four: voice volume, microphone volume
with a level bar, open-mic sensitivity, and the noise and echo switches.

- **Where.** Voice settings, under the switch, swaps the member list for the
  settings (`show_settings()`, `settingsscroll`) and Back to the party swaps it
  back; out of a party it goes back by itself. Everything can be set with voice
  off. Each member's volume moved here from their row, so a member's volume can
  be set before they join voice (`volume_<name>` sliders under EACH PLAYER).
- **Voice's numbers** (voice.gd, all in `voice.cfg`): `voices_volume` and each
  `volume_of()` to `MOST_VOLUME` (200%); a call plays at `heard_volume()`, the
  two multiplied and held to 200%. `mic_volume` to 200%. `sensitivity` 0..1 of
  `GATE_TOP` (0.3 loudness), which is also the level bar's width, so the line
  on the bar IS the slider; `gate_level()` is 0 for push to talk. `echo_cancel`
  and `noise_suppress`, on unless the file says false. A file with junk in it
  reads as the defaults (`_number()`, `_switched_on()`).
- **Given to the page before `start()`**, so the first word is already at the
  right volume, through the right gate, with the right cleaning.
- **The page** (VoiceBridge.SOURCE, version "2"): the microphone goes through
  the page's own audio - its gain, then the gate - into a track every call
  sends (`buildMic()`); the noise and echo switches open a new microphone and
  put it in at the start of that chain, so no call is renegotiated. A voice at
  or under 100% is the call itself, at that volume; **over 100% it is made
  louder in the page, through a limiter, and played through a call to itself**
  (`loopback()`), because Chrome's echo cancellation only hears audio a call
  plays (issue 687574) - boosted straight to the speakers, a voice would come
  back to its owner as an echo. Each call also plays into a muted element
  (`sink`): Chrome gives the page's audio nothing from a call no element is
  playing, and the speaking light and the boost read it. The gate looks every
  20 ms, stays open 350 ms after the last loud moment, and opens fully while
  the page is hidden (timers slow down there). `levels()` adds `mic` (the
  level whether or not it goes out), `gate`, and what the browser actually
  gave for `ec` and `ns`.
- **Run for real in Chromium**: two pages, a speech-like test tone as the
  microphone, the code taken straight from voicebridge.gd: the call connects
  through the chain; mic at 0 is silence and at 200% louder; a sensitivity
  over the voice sends nothing and under it everything; 50% plays the call at
  half, 150% through the call to itself and louder (limited), and back under
  100% the call to itself is closed; noise and echo off gives a microphone
  without them and the call carries on; mute still mutes; a boosted call hung
  up leaves no element behind. 19 of 19, and again under the normal autoplay
  rules (after a click, as the Voice switch is).
- `_test_voice_settings` (28 checks), and `_test_party_voice` updated.

## Chat you walk with (0.93.0)

The owner: "my chat is not free like it use to be ... how i had global chat
still visable and you could walk around ... it actually stays open cannot
walk and douse not fade ... this was on godot not mobile".

- **The Chat button opens the log you walk with** (chatpanel.gd
  `open(to_type)`): see-through, the keyboard left on the game. It put the
  keyboard in the box, so WASD typed and the window stayed solid until
  Enter or a click away. **Enter opens it to type** (characterhud.gd
  `open_chat_to_type()` -> `toggle_chat(true)`), and a send hands the
  keyboard back as before (WALK AND TALK, 0.18.3). A whisper aims and types.
- **A phone's chat rests by itself** `TOUCH_REST_SECONDS` (3) after the last
  touch on it, unless its box has the keyboard (`_rest_soon()`,
  `_on_rest_timer()`). It was awake until a thumb touched the game, and it
  lies over the stick's half: with the pad's buttons no longer drawn there,
  nothing outside it was touched and it never rested.
- **The thumbs still walk and attack while a box has the keyboard**
  (`TouchControls.holds()`): `_typing_in_ui()` is about keys, so "wade"
  typed walks nobody, but the stick and Attack are not keys.
- `_test_chat_you_walk_with()`; the button taking the keyboard back was
  caught by name.

### A name's menu on a right click, Town on the bar, three games opened (the same 0.186.0)

The owner: "when i click on a friend the menu kept popping up when i left
clicked lets make right click second that menu looks ai we need to make it
look more realistic", "i need to release the beholders table and i need to
release crownfall", "it would be cool if testing ground was a public solo
player area", and "i also need a button on screen to return to town for all
players because they dont know how to get back".
- **The name over a player opens its menu on a RIGHT click only**
  (remoteplayer.gd `_on_plate_input()`): the plate is MOUSE_FILTER_PASS now,
  so a left click it does not take reaches the attack (player.gd hears
  clicks no control took); STOP kept every click. It sends `{"lvl", "cls"}`
  with the name.
- **The menu's look** (playermenu.gd): `dress()` puts the game's theme on
  every menu (the HUD's had none - Godot's grey box) and `transparent_bg`;
  `head()` the name at NAME_SIZE in gold and "Level 4 Mage" under it (not a
  pick, ABOUT); `fill()` ends with ONE "Report <name>" opening a submenu of
  the reasons (REPORT_MENU, `reasons_of()`), whose picks are re-emitted as
  the menu's own `id_pressed`, so the HUD, the Players window and chat work
  as before. The Players window passes each row's level (`_about()`).
- **Crownfall and the Beholder's Table are everyone's** (minigamescard.gd):
  `_shows_crownfall()` and `shows_pinball` true, both tagged 3 A DAY, no
  TESTING. The server never asked for the owner. The site's two "In
  testing" tags are gone and guide.html says so.
- **The Testing Ground is everyone's, alone**: the tile (SOLO) for all,
  refused in a party as before (the arena is the party's room on the
  server). testingground.gd `owner_tools` (Api.is_owner on arrival): a
  player gets PLAYER_HORDES (Off, 1,000, 3,000) and Clear all; the work
  readout, its bar, Find the limit and the 5,000/10,000 hordes stay the
  owner's. **Nothing trains there** (player.gd `_xp_is_earned()`:
  "Testing Ground - no skill XP", once) - it pays nothing already.
- **Town on the bar** (characterhud.tscn `townbutton`, after Map; in the
  phone's menu after Minigames): pressed, the player stands still
  TOWN_SECONDS (3) while it counts "Town 3, 2, 1", then goes home as a death
  does (`_go_to_town()`: AreaRegistry.go_to("elusion"), the town's spawn). A
  step past TOWN_SLACK, a hit (health down), dying or Town again calls it
  off. Grey in town and in a run (TOWN_RUNS - each has its own way out).
  Seams: `area_now`, `town_travel`.
- Tests: `_test_back_to_town_and_the_games_opened()` (testrunner_14), the
  name menu tests (testrunner_3, _5), the bar (testrunner_5, _8), the
  Testing Ground's run as the owner (testrunner_11), the card (_12).
  Broken on purpose - the step, the 3,000, the training, Crownfall, the left
  click - and watched go red.
- **Lord**: a co-owner by the server's settings only (ELUSION_CO_OWNERS, a
  comma list) on the same Co-owners switch as AllMind.

## The players menu, and a switch for combat that does not exist

**Who is playing** is a nav-bar button anyone can press. It lists every online
player, their character, level and area, grouped into *"In Elusion with you"* and
*"Elsewhere"* — and the heading is built from the server's own `precision` field
rather than the word "area", so when real positions arrive the wording follows
instead of going on promising a distance nobody measured.

**Right-click a name for Whisper, Add friend or Trade** (day 1). There is no menu
on your own row. The panel only asks: it emits `whisper_asked`, `friend_asked`
or `trade_asked`, and the HUD (`_build_players_panel()`) sends each to the window
that already does it. Those are `chat_panel.start_whisper()` (the chat log's name
menu uses it too), `friends_panel.ask_from_elsewhere()` (the same `ask()` as the
Ask box, so the two cannot check a name differently) and `trade_panel.offer_to()`
(the typed-name offer, with no slot). Trade works with anyone online, not only
people in your area, because the server allows that. `_test_players_right_click_menu`
holds it. It was also checked live with real clicks against a second account:
the friend was asked and accepted, the whisper arrived, and the trade opened.

**Online means the heartbeat, and the token.** Both. `last_seen_at` within
`ONLINE_WINDOW_SECONDS` says a client was there in the last 45 seconds;
`expires_at > now` says the session is still allowed to be. Either alone is wrong
in a different direction, and both mistakes were made here in one afternoon:

- `/api/players/nearby` had filtered on **`expires_at` only** — a token lasts
  thirty days and survives the game being closed, so the trade panel's *"in this
  area with you"* had been listing everyone who logged in since last month.
  `ONLINE_WINDOW_SECONDS` warns about exactly this, in these words: *"NOT 'has a
  live session'… a kick list sorted by it put last week's visitors at the top."*
- The fix then used **`last_seen_at` only**, which let a revoked or expired
  session stay listed for its last 45 seconds. `test_economy.py`'s *"an offline
  player is not listed as nearby"* caught it on the next run.

**The PvP switch is real and the combat is not, and every place it speaks says
so.** It is a row in `server_settings` like the maintenance switch, set by
`POST /api/server/pvp` (owner, 404 to anyone else), announced through the same
broadcast path the shutdown notice uses — *"Tunacan has gone hostile."* /
*"Tunacan has cooled off - no longer hostile."* — and carried on `/api/status`,
which needs no token, so even the login screen can read it.

It does **not** make anybody damageable, because nothing in this game can damage
another player. The button's tooltip, the panel's banner and the route's own
`damage_implemented: false` all say that, and `_test_players_menu_and_pvp_are_honest()`
holds them to it. **A switch labelled "PvP" that implied combat would be the
`unauthorized_seen` bug with a nicer font** — a control describing a wire nobody
ran — which is the one failure this project has spent the most time removing.

**Why build the switch before the combat, rather than with it.** Because of where
it lives. "May other players hurt me" has to be answered by the **server**; a flag
in a client is a flag an attacker sets. Putting the authority in the right place
first means the damage path has something to ask when it exists, instead of
growing an answer in a hurry beside the thing that needed one.

