# settings.gd — the player's own preferences: volume, window, performance,
# damage numbers.
# Autoloaded as `Settings`.
#
# =============================================================================
# THESE ARE NOT SAVE DATA, AND THAT IS THE WHOLE REASON THIS FILE EXISTS
# =============================================================================
# Everything else the player owns — level, gold, what is in the bag, what is
# worn — lives on the server, because the server is the authority and a file
# the player can edit is not. None of that reasoning applies here.
#
# A volume slider belongs to the MACHINE, not the account. Turning the music
# down on a laptop should not turn it down on a desktop, an account with four
# characters has one set of speakers between them, and there is nothing to
# cheat: a player who edits this file to give themselves 200% volume has
# achieved loud.
#
# So it is a ConfigFile in user://, which is the one place in this project
# where "the client owns it" is the correct answer rather than a hole.
#
# =============================================================================
# EVERY SETTING IS DECLARED ONCE, IN DEFAULTS
# =============================================================================
# The dictionary below is the whole schema: a key's default IS its type, its
# presence in the file is optional, and an unknown key in the file is ignored.
# Adding a setting is one line there and one control in optionsscreen.tscn —
# nothing here has to learn about it, because _apply() dispatches on the key.
#
# A KEY THAT IS NOT IN DEFAULTS CANNOT BE SET. get_value() and set_value()
# both refuse it loudly. The alternative is a typo'd key that stores fine,
# reads back as null, and turns into "why is my music setting not saving".
extends Node


# =============================================================================
# SIGNALS
# =============================================================================

# Emitted after a value has been stored AND applied. The options screen does
# not listen to it — it is the one doing the setting — but anything else that
# wants to react to a preference change reads it here rather than polling.
signal changed(key: String, value: Variant)


# =============================================================================
# THE SCHEMA
# =============================================================================

const CONFIG_PATH := "user://options.cfg"
const SECTION := "options"
# WHERE THEY ARE KEPT: CONFIG_PATH, except under the suite, which points this
# at a file of its own before it begins (testrunner.gd, THE SUITE PLAYS IN A
# WORLD OF ITS OWN) - a player's options must never be a test's input, and a
# run must never write them.
static var path: String = CONFIG_PATH

# =============================================================================
# THE TWO BUSES THE VOLUME SLIDERS MOVE — AND WHY THEY DID NOT EXIST
# =============================================================================
# audio.gd::_ready() has always set `p.bus = "SFX"` on twenty sound players and
# `_music_player.bus = "Music"`, and set_bus_volume() has always carried a
# warning for the case where those names resolve to nothing:
#
#     "Audio: no bus named '%s' — check default_bus_layout.tres"
#
# There was no default_bus_layout.tres, and project.godot did not name one. So
# every sound in the game played on Master, and the one function written for
# this screen — its header says so, "Audio.set_bus_volume("SFX", 0.7)  # for
# the Options sliders" — warned once per call and did nothing.
#
# Nothing was broken loudly enough to notice, because audio on the wrong bus
# still plays. It would have been noticed the first time someone dragged a
# slider and heard no difference.
#
# The file now exists with Master, Music and SFX, and project.godot's
# [audio] buses/default_bus_layout points at it. A layout that is present but
# unreferenced is a file, not a layout. MUSIC AND SFX BOTH SEND TO MASTER,
# which is why the master slider needs no special wiring: it moves the bus the
# other two feed into.

const DEFAULTS := {
	# --- audio, linear 0.0 - 1.0 ---
	# Linear rather than decibels because that is what a slider is. Audio's
	# set_bus_volume() does the logarithmic conversion, and mutes outright at
	# zero — linear_to_db(0.0) is -inf, which is not a number a mixer enjoys.
	"volume_master": 1.0,
	"volume_music": 0.7,
	"volume_sfx": 1.0,

	# --- display ---
	# WHICH SCREEN THE GAME PLAYS ON, as Godot numbers them (not Windows'
	# "Display 1/2/3" - the two orders need not agree, which is why Options
	# names a screen by its size and refresh rate). -1 IS "WHEREVER IT OPENS",
	# and the default: nothing moves a window the player never placed. Set by
	# the Monitor picker, and by dragging the window to another screen - see
	# MONITORS AND WINDOW MODES below. BEFORE window_mode: load applies keys in
	# this order, and the window has to be on its screen before it fills it.
	"screen": -1,

	# WINDOWED, BORDERLESS OR EXCLUSIVE - see MONITORS AND WINDOW MODES. It was
	# a `fullscreen` bool, which meant borderless; an options.cfg from before
	# carries that and load_settings() reads it as this.
	"window_mode": "windowed",

	# WHERE THE WINDOW WAS ON THAT SCREEN: its top-left, counted from the
	# screen's own top-left, so it is never negative - a screen to the left of
	# the main one has negative desktop coordinates, which an absolute -1 could
	# not tell apart from "nowhere". -1 is "nowhere yet". Written by the window
	# watch, not a control, and used for the next launch: the exported game
	# starts there (override.cfg), so nothing moves.
	"window_x": -1,
	"window_y": -1,

	# V-SYNC IS A MODE NOW, NOT A SWITCH, and it is the whole frame-pacing
	# story - read the FRAME PACING section below before touching either of
	# these two. "on" is the default because it is the only setting that can
	# make tearing impossible; the others exist for a driver that overrides it.
	#   off       no sync, no cap unless frame_cap says so; tears
	#   on        FIFO - waits for the screen; the classic, tear-free
	#   adaptive  syncs when the game is faster than the screen, tears when
	#             it is slower, so a slow frame never becomes a doubled one
	#   fast      mailbox - tear-free AND uncapped, lowest latency; the driver
	#             shows the newest frame each refresh and discards the rest
	"vsync": "on",

	# 0 IS "NO CAP" AND IS THE DEFAULT. With vsync on, the screen paces the
	# game and any cap is redundant or harmful (a cap BELOW the refresh rate
	# drops a frame every second - a visible hitch). With vsync off, an
	# uncapped game tears in slices too thin to see; it is a cap NEAR the
	# refresh rate that makes tearing visible. See FRAME PACING.
	"frame_cap": 0,

	# Windowed size, ignored while fullscreen. 1280x720 is the project's own
	# viewport size, so the default is "no scaling at all".
	"window_width": 1280,
	"window_height": 720,

	# --- performance ---
	# See the PERFORMANCE section below for what each of these costs, measured.
	#
	# RENDER RESOLUTION. "screen" draws the 2D canvas at the window's own
	# resolution - the project's canvas_items stretch, sharpest text. "low"
	# draws it at the project's 1280x720 and scales the finished frame up -
	# viewport stretch. The world is pixel art at 3x zoom either way, so the
	# world looks the same; text and UI edges are what get blockier.
	"render_resolution": "screen",

	# "full" is every Light2D and the crypt's darkness as authored. "simple"
	# turns the lights off and lifts the darkness so nothing becomes unplayably
	# dim - the single biggest cost in any lit area.
	"lighting": "full",

	# PHYSICS (0.134.6). "smooth" moves the world 80 times a second, as it
	# always has (a feel decision: CLAUDE.md "Speed on day 1"); "light" 60 -
	# a quarter less physics work - and catches up at most LIGHT_CATCH_UP
	# ticks after a slow frame instead of 8, so a slow phone's frame does not
	# make the next one slower still. The owner's phone in the Endless: 20 ms
	# a physics tick. Phones got "light" (PHONE_STEPS); anyone may choose.
	# "lightest" 40 (0.155.0) - half of Smooth - is a phone's now.
	"physics_rate": "smooth",

	# Drop to BACKGROUND_FPS while the game is not the focused window. On by
	# default: nobody is watching those frames, and a laptop on battery or a
	# second monitor running a video should not pay for them.
	"background_fps_limit": true,

	# BATTERY SAVER (0.54.0). The owner: "reduce charge on battery". Off by
	# default; on, the game draws at most SAVER_FPS frames a second - half of
	# what a phone draws - which is half the work for the processor and the
	# graphics both. Movement is a little less smooth; nothing else changes.
	"battery_saver": false,

	# BRIGHTNESS (0.54.0), 1.0 the game as drawn, down to BRIGHTNESS_MIN. A
	# web page cannot turn the phone's own backlight down, so this lays a
	# dark veil over everything the game draws (_apply_brightness()). On an
	# OLED screen - most phones now - darker pixels draw less power; on any
	# screen it is easier on the eyes in the dark.
	"brightness": 1.0,

	# PROJECTILE BRIGHTNESS (0.55.0). The owner: "we need a slider for bullet
	# projectile brightness". Every arrow, orb, spike and bullet is drawn
	# unshaded - white-hot whatever the room's darkness, so a bullet in the
	# crypt can always be seen (bulletfield.gd says why) - and so they are the
	# brightest things on the screen. 1.0 is as drawn, down to PROJECTILE_MIN.
	"projectile_brightness": 1.0,

	# SCREEN REST (0.55.0). The owner: "major things i want to avoid phone over
	# heating and a image burned on the screen". On by default - see REST_AFTER.
	"screen_rest": true,

	# --- game ---
	# The numbers that fly off things when they are hit. On by default, because
	# they are how the game tells you what a weapon is doing — and optional,
	# because a screen full of them is a real complaint.
	"damage_numbers": true,

	# THE CHAT LANGUAGE FILTER. On by default: a new player's first minute in
	# world chat should not be the worst of it, and anyone who wants it raw
	# can say so. Display only - see src/ui/chat/chatfilter.gd.
	"chat_filter": true,

	# THE RINGS ON THE FLOOR (0.31.0). The owner: "add the option in options to
	# enable veiw of the circles or disable". Two switches, for the two kinds:
	#   aim_rings      the ring under you with a ball where your attack goes
	#                  (aimring.gd), and each monster's red ring with its dot on
	#                  whoever it is after (threatring.gd)
	#   range_circles  the dashed circles: how close a monster notices you, and
	#                  once it is after you how far it chases (threatring.gd's
	#                  `sense`), and the reach of the warrior's mythic
	#                  (warrior.gd)
	# Both on by default, so nobody who never opens this sees a change. Read
	# where each ring decides whether to show, every frame - nothing to apply.
	"aim_rings": true,
	"range_circles": true,

	# OTHER PLAYERS' ATTACKS (0.40.1). The owner: "we need a switch to allow the
	# sight of player attacks that are not their own". On by default, as they
	# have been drawn since 0.19.0. Off: no picture of anybody else's waves,
	# axes, spells, dynamite or orbs, and no aura lit on them - a healer's aura
	# still heals you, unseen. Read where each is drawn (remoteattacks.gd
	# shown(); remoteplayer.gd re-lights its auras on `changed`).
	"others_attacks": true,

	# HOW CLOSE THE CAMERA SITS. 3.0 is what all four class scenes were built
	# with and is the default, so nobody who never opens this sees a change.
	# Lower numbers pull back and show more of the world.
	#
	# 3.0 IS THE CEILING, not a suggestion. The art is 64x64 (128 for the
	# tank), and past 3x the game stops being pixel art and starts being big
	# rectangles - there is nothing above it worth offering.
	#
	# 1.0 IS THE FLOOR AGAIN (0.95.0). It started at 1.0, was raised to 2.0
	# because at 1x the faces go, and is back: the owner, of the Big Field and
	# the new Field, "map is soo big we need to be able to zoom out", "all the
	# way out". At 1x the view is the whole 1280 x 720 of the world. Below it
	# the sleeper's hidden monsters would be on screen (enemysleeper.gd,
	# WAKE_DISTANCE) - the suite holds the far corner inside it.
	"camera_zoom": 3.0,

	# SHARP PIXELS (0.114.0). The owner: "is there a way we can increase
	# sharpness for a better picture?" On a 1080p screen the 1280 x 720 canvas
	# is drawn 1.5x, so at zoom 3 an art pixel is 4.5 screen pixels: drawn 4
	# wide and 5 wide by turns - rough edges that shimmer as you walk. On, the
	# camera goes to the nearest zoom that makes it a whole number (5 there,
	# ties go closer), and every art pixel is the same size. See SHARP PIXELS.
	"sharp_pixels": true,

	# THE COLOUR OF YOUR OWN NAME, as a hue in degrees. A hue and nothing else:
	# saturation and value are fixed at NAME_SATURATION and NAME_VALUE below,
	# because those are the two that decide whether a name is READABLE over
	# grass, stone and water, and they are not a choice worth letting somebody
	# make badly. One slider, and every position on it works.
	#
	# 45 is the default because at the fixed saturation it comes out as almost
	# exactly the parchment colour ordinary names already had, so nobody who
	# never opens this sees a change.
	"name_hue": 45.0,

	# --- interface (0.8.0) ---
	# HOW BIG THE WRITING IS, as a multiple of what every scene and script
	# authored: 1.0 is the game exactly as built. See TEXT SIZE AND FONT.
	"text_size": 1.0,

	# THE TYPEFACE, one of FONT_STYLES. "standard" is Godot's own font, which
	# is what the game has always used.
	"font": "standard",
}


# The range the slider offers and the value is clamped to. Read by the options
# screen so the two cannot disagree about what is allowed. A step is one notch
# of the mouse wheel or one press of a zoom key too (step_camera_zoom()).
const CAMERA_ZOOM_MIN := 1.0
const CAMERA_ZOOM_MAX := 3.0
const CAMERA_ZOOM_STEP := 0.25

# The hue wheel, and the two numbers that are not on the slider.
#
# HALF SATURATION, FULL VALUE. A fully saturated name is a thin bright line
# that vibrates against the grass; half of it gives a pastel that the black
# outline can hold. Full value because the world is dark and every name has to
# win against it.
const NAME_HUE_MIN := 0.0
const NAME_HUE_MAX := 359.0
const NAME_HUE_STEP := 5.0
const NAME_SATURATION := 0.5
const NAME_VALUE := 1.0

# EVERY 16:9 SIZE WORTH OFFERING, which it did not used to be.
#
# THIS LIST USED TO BE 1x, 2x, 3x AND NOTHING ELSE, and the comment here
# explained why at length: project.godot set stretch/scale_mode="integer", so
# the canvas was only ever drawn at a whole multiple and the remainder became a
# border. At 1600x900 the game rendered at 1x - pixel for pixel identical to
# 1280x720 - inside a window with 160px of black down each side, so offering
# that size would have been offering the same picture with more letterbox.
#
# 1920x1080 WAS THE ONE THAT HURT. It is the most common monitor there is and
# it is 1.5x of 1280x720, so under integer scaling FULLSCREEN on a 1080p screen
# drew the game at 1x in the middle of the display with a thick black frame
# around it. That is not fullscreen working; that is fullscreen refusing.
#
# project.godot now sets scale_mode="fractional", so the canvas is drawn at
# whatever multiple fits and 1.5x is a real scale. aspect="keep" is pinned
# alongside it, which is what keeps the viewport exactly 1280x720 in game units
# at every window size - so every offset in every .tscn still lands where it
# was placed, and a wider monitor gets bars rather than a stretched picture.
#
# The cost is that at a fractional scale the pixel grid is uneven: at 1.5x some
# source pixels land on two screen pixels and some on one. On a 16:9 screen the
# alternative was a black border, so this is the better trade - and anyone who
# wants the perfect grid can pick 1280x720 or 2560x1440, which are whole
# multiples and have no unevenness at all.
const WINDOW_SIZES := [
	Vector2i(1280, 720),    # 1.0x - exact
	Vector2i(1600, 900),    # 1.25x
	Vector2i(1920, 1080),   # 1.5x  - the common monitor
	Vector2i(2560, 1440),   # 2.0x  - exact
	Vector2i(3840, 2160),   # 3.0x  - exact
]


# A WINDOW BIGGER THAN THE SCREEN IS SHRUNK TO THE BIGGEST SIZE THAT FITS.
#
# Found on day 1 by the owner: Options offered 2560x1440 and 3840x2160 on a
# smaller monitor, and picking one left a window hanging off the screen with
# its title bar out of reach - Options and the window's own controls with it.
# The way back was editing options.cfg by hand. Now a size that does not fit
# is greyed out in the picker, and one that arrives anyway - from the file,
# or from a session on a bigger monitor - is brought down when it is read
# (_normalise), so the window is never made bigger than the screen.
#
# Per side, against the list: on a 1920x1080 screen with a taskbar and a title
# bar, 2560 becomes 1600 and 1440 becomes 900. Every size on the list is 16:9,
# so the two sides land on the same entry. Nothing fits below 1280x720, which
# is also the smallest window the game allows, so that is the floor.
static func fit_window_side(value: int, room: int, side: int) -> int:
	if room <= 0 or value <= room:
		return value
	var best: int = WINDOW_SIZES[0][side]
	for option in WINDOW_SIZES:
		if option[side] <= room:
			best = maxi(best, option[side])
	return best


static func window_fits(want: Vector2i, room: Vector2i) -> bool:
	if room.x <= 0 or room.y <= 0:
		return true
	return want.x <= room.x and want.y <= room.y


func window_room() -> Vector2i:
	"""The biggest window this screen has room for: the usable part of the
	screen the window is on (the taskbar is not usable), less the window's own
	title bar and borders. ZERO when the platform cannot say - headless, or a
	browser - and then nothing is shrunk or greyed out."""
	if DisplayServer.get_name() == "headless" or OS.has_feature("web"):
		return Vector2i.ZERO
	var usable: Vector2i = DisplayServer.screen_get_usable_rect(
		DisplayServer.window_get_current_screen()).size
	if usable.x <= 0 or usable.y <= 0:
		return Vector2i.ZERO
	var frame: Vector2i = DisplayServer.window_get_size_with_decorations() \
		- DisplayServer.window_get_size()
	return usable - Vector2i(maxi(frame.x, 0), maxi(frame.y, 0))


# =============================================================================
# STATE
# =============================================================================

var _values: Dictionary = {}

# Whether the game window has focus. Starts true: a game that just launched is
# the thing the player is looking at, and the first FOCUS_OUT says otherwise.
var _focused: bool = true
# The brightness veil (_apply_brightness()), once there is one.
var _dimmer: ColorRect = null
# How many of PHONE_STEPS this device has taken: each is given once.
var _phone_steps: int = 0

# SCREEN REST (REST_AFTER): when a person last touched anything, whether the
# screen is resting now, and the words shown while it is.
var _last_input_msec: int = 0
var _last_rest_check_msec: int = 0
var _resting: bool = false
# A phone left alone (IDLE_AFTER, 0.147.0): held at BACKGROUND_FPS, no veil.
var _idle: bool = false
# For the suite: check_rest() treats this game as a phone's for the idle hold.
var pretend_idle_phone: bool = false
var _rest_timer: Timer = null
var _rest_words: Label = null
var _rest_moved_msec: int = 0
var _veil_tween: Tween = null

# PROJECTILE BRIGHTNESS: whether anything has ever been dimmed, so at the
# default nothing is touched at all; and every material set, to reset them.
var _projectiles_touched: bool = false
# The slider below 1, as _apply_projectile_brightness() last heard it.
var _projectile_dim: bool = false
var _projectile_materials: Dictionary = {}

# True while load() is applying the file, so the whole startup does not emit
# eight `changed` signals at anything that happens to be listening.
var _loading: bool = false

# The keys the player chose. Its own file and its own object - see keybinds.gd.
var keys: Keybinds = Keybinds.new()

# Whether this is a browser that opens its own menu on Shift+right-click
# (Keybinds.opens_its_own_menu(): Firefox). Read once at launch; the suite sets
# it by hand.
var native_menu_on_shift_click: bool = false


# =============================================================================
# LIFECYCLE
# =============================================================================

func _ready() -> void:
	# ALWAYS, EVEN WHEN PAUSED. Nothing here runs per frame, but a settings
	# autoload that stops processing when the tree pauses cannot apply a change
	# made from a pause menu — which is exactly where options screens live in
	# most games, and where this one may end up.
	process_mode = Node.PROCESS_MODE_ALWAYS
	_enforce_minimum_window()
	# BEFORE load_settings(), and before any world scene exists: every Light2D
	# and CanvasModulate that ever enters the tree passes through here, so a
	# candle in a scene loaded an hour from now obeys the lighting setting
	# without that scene, or the candle, knowing it exists.
	get_tree().node_added.connect(_on_node_added)
	# THE KEYS (0.8.0), before any scene asks the InputMap for one.
	keys.setup()
	load_settings()
	get_tree().root.content_scale_aspect = aspect_for(on_phone())
	# AFTER the file: the screen and the mode are applied, so the remembered
	# spot is on the right screen. Then the watch, which notices drags.
	_place_window_at_launch()
	_start_window_watch()
	# A NEW WINDOW SIZE IS A NEW CANVAS SCALE, and the sharp zoom with it.
	get_tree().root.size_changed.connect(_on_root_resized)
	_start_rest_watch()
	# THE KEYBOARD GOES ELSEWHERE (0.19.1, below).
	if OS.has_feature("web"):
		native_menu_on_shift_click = Keybinds.opens_its_own_menu(
			str(JavaScriptBridge.eval("navigator.userAgent", true)))
	get_viewport().gui_focus_changed.connect(_on_gui_focus_changed)


func _notification(what: int) -> void:
	# The background limit. See "background_fps_limit" in DEFAULTS.
	match what:
		NOTIFICATION_APPLICATION_FOCUS_OUT:
			_focused = false
			_apply_fps_cap()
			Keybinds.let_go(true)
		NOTIFICATION_APPLICATION_FOCUS_IN:
			_focused = true
			# Back from another app: a person, and the time away was not idle.
			note_input()
			_apply_fps_cap()
		NOTIFICATION_WM_WINDOW_FOCUS_OUT:
			Keybinds.let_go(true)


# =============================================================================
# THE KEYBOARD GOES ELSEWHERE (0.19.1)
# =============================================================================
# A key held down when the keyboard goes somewhere the game cannot hear it
# stays down in the game: its key-up goes elsewhere, and the character walks
# that way until the key is pressed again. First other player to play, in
# Firefox, did exactly that and died (keybinds.gd, LETTING GO, has his words).
# Three ways it goes, and each lets go of the held keys:
#   - THE WINDOW LOSES FOCUS: another window, another tab, a browser prompt.
#   - A TEXT BOX TAKES IT (chat, a search box): nobody walks while typing, and
#     in a browser with a touch screen the box is a page element of its own.
#   - SHIFT+RIGHT-CLICK IN FIREFOX: the sprinting attack, which Firefox
#     answers with its own menu, whatever the page says. The keys go at once;
#     the mouse button two physics frames later, so the click still attacks
#     (the player's poll runs after the first physics_frame signal of a step).

func _input(event: InputEvent) -> void:
	# A person is heard by _on_window_input() (0.176.6), not here: an autoload
	# is the last to get _input, after any screen that swallows its keys.
	var click := event as InputEventMouseButton
	if click == null or not click.pressed or click.button_index != MOUSE_BUTTON_RIGHT:
		return
	if click.shift_pressed and native_menu_on_shift_click:
		_let_go_for_the_menu()


func _let_go_for_the_menu() -> void:
	Keybinds.let_go()
	if not is_inside_tree():
		return
	await get_tree().physics_frame
	await get_tree().physics_frame
	if is_inside_tree():
		Keybinds.let_go(true)


func _on_gui_focus_changed(control: Control) -> void:
	if control is LineEdit and (control as LineEdit).editable \
			or control is TextEdit and (control as TextEdit).editable:
		Keybinds.let_go()


# =============================================================================
# FRAME PACING - WHAT THE "BAND OF STATIC" ACTUALLY IS, AND WHAT IS NOT A FIX
# =============================================================================
# A monitor draws top to bottom, sixty times a second. If the game swaps in a
# new frame while a draw is in progress, the top of the screen shows the old
# frame and the bottom shows the new one, with a horizontal shear line where
# they meet. That is a tear. When the picture is moving - walking - the two
# halves are offset by however far things moved between those frames, and the
# line is visible.
#
# WHERE THE LINE SITS depends on when in the scan the swap lands, and HOW FAST
# IT MOVES is the difference between the game's frame rate and the screen's:
#
#     game fps    screen Hz    difference    the line sweeps the screen every
#     60          59.94        0.06 /s       16.7 s   - a slow crawling band
#     59          60.00        1.00 /s       1.0 s    - a wave, once a second
#     2000        60.00        ~33 tears per refresh, each a fraction of a pixel
#
# THE PREVIOUS VERSION OF THIS FILE HAD THE LAST TWO ROWS THE WRONG WAY ROUND.
# It capped the game at ceil(Hz) - 1, on the reasoning that a seam sweeping
# once a second moves "too fast to read as an object". It does not. A shear
# line rolling down the screen once a second during every walk is exactly the
# "waves of static" that got reported. The cap was the regression: before it,
# project.godot's flat 60 gave the slow crawl; after it, the wave.
#
# WHAT IS ACTUALLY TRUE about the third row: at 2000 fps the frame changes 33
# times per scan, and consecutive frames differ by 90 px/s / 2000 = 0.05 px.
# The shear at each tear is smaller than a pixel. Uncapped with vsync off does
# not LOOK torn - it is the setting competitive players run. It is a cap close
# to the refresh rate that makes tearing worst, because it makes each tear a
# whole frame of motion wide and moves it slowly enough to follow.
#
# THE ONLY CURE IS VSYNC. A cap of any value changes the seam's speed, never
# its existence. V-sync "on" holds the swap until the scan finishes, and then
# there is no seam to have a speed. So:
#
#   - the default is vsync on, cap 0, and the screen paces the game
#   - no code here ever sets a cap by itself any more. The cap is the
#     player's, and is 0 unless they say otherwise
#   - the options screen shows what the ENGINE is doing right now - screen Hz,
#     frames actually drawn, vsync mode in effect - because the one thing that
#     can still defeat this is a graphics driver overriding vsync from outside
#     the game, and the only way to see that is to compare the number the game
#     asked for with the number it is getting
#
# THAT OVERRIDE IS NOT HYPOTHETICAL. On the machine this was found on, with
# vsync requested, removing the cap produced 2625 fps on a 60 Hz screen. Vsync
# was being asked for and not delivered - which is a driver control panel
# setting (AMD: "Wait for Vertical Refresh", "Enhanced Sync"), not anything a
# game can fix. pacing_report() below is how the options screen says so.

# The four modes, in the order the options screen lists them.
const VSYNC_MODES := ["off", "on", "adaptive", "fast"]

# Caps the options screen offers. 0 first because it is the default and the
# right answer whenever vsync is working. The rest are common panel rates; a
# cap is worth offering at all because an uncapped game with vsync off draws
# thousands of frames a second and turns the GPU into a heater.
#
# 30 IS FOR THE WEAKEST MACHINES: one that manages 40-50 fps looks smoother
# held at a steady 30 than wandering, and runs cooler doing it. On a 60 Hz
# screen it is exactly every other refresh, so it does not hitch the way a
# cap just under the refresh rate does.
#
# -1 IS "MATCH SCREEN": the refresh rate of the screen the window is on,
# rounded - 60 on a 59.94 Hz television, 100 on a 100 Hz ultrawide - and it
# follows the window to another screen. It is for the case MONITORS AND WINDOW
# MODES describes: a window on one screen being paced by another. Second in
# the list, after Unlimited, because it is the one worth trying first.
const FRAME_CAP_MATCH := -1
const FRAME_CAPS := [0, FRAME_CAP_MATCH, 30, 60, 120, 144, 165, 240, 360]


# `mode_name`, not `name`: Node.name exists, and a parameter by that name
# shadows it - Godot warns, and testrunner.gd already says so in its harness.
static func vsync_mode_for(mode_name: String) -> int:
	match mode_name:
		"off":      return DisplayServer.VSYNC_DISABLED
		"adaptive": return DisplayServer.VSYNC_ADAPTIVE
		"fast":     return DisplayServer.VSYNC_MAILBOX
		_:          return DisplayServer.VSYNC_ENABLED


static func vsync_name_for(mode: int) -> String:
	match mode:
		DisplayServer.VSYNC_DISABLED: return "off"
		DisplayServer.VSYNC_ADAPTIVE: return "adaptive"
		DisplayServer.VSYNC_MAILBOX:  return "fast"
		_:                            return "on"


static func normalise_vsync(value: Variant) -> String:
	# THE OLD FILE STORED A BOOL. Every options.cfg written before this change
	# has `vsync=true` or `vsync=false`, and ConfigFile hands those back as
	# bools. They mean "on" and "off"; anything else unrecognised means the
	# default, because the alternative is a stored value the apply step does
	# not understand silently becoming whatever the match falls through to.
	if typeof(value) == TYPE_BOOL:
		return "on" if value else "off"
	var s: String = str(value).to_lower()
	if s == "true":  return "on"
	if s == "false": return "off"
	return s if s in VSYNC_MODES else "on"


static func normalise_frame_cap(value: Variant) -> int:
	# FRAME_CAP_MATCH is the one negative with a meaning; any other means
	# nothing, and 0 is the honest spelling of "no cap".
	var cap: int = int(value)
	return cap if cap == FRAME_CAP_MATCH else maxi(0, cap)


func pacing_report() -> Dictionary:
	# WHAT THE ENGINE IS DOING, NOT WHAT IT WAS ASKED TO DO. Both are read live.
	# `overridden` is the one line the whole section exists for: vsync was
	# requested, nothing is capping, and the game is drawing far more frames
	# than the screen can show. A driver is ignoring the request. Nothing in
	# this file can change that; the options screen can at least say it.
	#
	# `timed_by` IS THE OTHER ANSWER TO "MORE FRAMES THAN THE SCREEN SHOWS"
	# (0.7.6): the frames match ANOTHER screen's rate, so the driver is not
	# ignoring V-Sync - Windows is pacing this window by a different monitor.
	# See timed_by_screen(). When it says so, `overridden` does not, because
	# the cure is different.
	var screen: int = DisplayServer.window_get_current_screen()
	var refresh: float = _known_rate(DisplayServer.screen_get_refresh_rate(screen))
	var fps: float = Engine.get_frames_per_second()
	var mode: String = vsync_name_for(DisplayServer.window_get_vsync_mode())
	var cap: int = Engine.max_fps
	var others: Array = []
	for entry in screens():
		if int(entry["index"]) != screen:
			others.append(float(entry["hz"]))
	var timed_by: float = timed_by_screen(refresh, fps, mode, cap, others)
	var overridden: bool = (timed_by <= 0.0 and mode != "off" and mode != "fast" and cap == 0
		and refresh > 0.0 and fps > refresh * 1.5)
	return {
		"refresh": refresh, "fps": fps, "vsync": mode, "cap": cap,
		"overridden": overridden, "timed_by": timed_by,
	}


# =============================================================================
# MONITORS AND WINDOW MODES - ONE WINDOW, THREE SCREENS, THREE CLOCKS
# =============================================================================
# The owner, 7 Oct: "the game runs really rough on my screen but only this
# screen not my other 2". His desk: a 180 Hz LG UltraGear (FreeSync), a 100 Hz
# LG UltraWide and a 59.94 Hz Samsung - three refresh rates, and the game was
# rough only on the slowest.
#
# A WINDOW IS COMPOSITED. In a window, or borderless fullscreen (which on
# Windows is still a window), the game hands its frames to the desktop
# compositor, and V-Sync waits on a vertical blank - which, with screens at
# different rates, need not be the blank of the screen the window is on. A
# game paced at 100 frames a second shown on a 59.94 Hz screen gets one frame
# on some refreshes and two on others: movement that walks, stops, walks.
# Godot's own guide to stutter says to use exclusive fullscreen on Windows for
# exactly this, and a Godot forum report (4.5, two screens at 144 and 60 Hz)
# found borderless fullscreen running at another screen's rate.
#
# SO THERE ARE THREE THINGS TO CHOOSE, AND OPTIONS HAS ALL THREE:
#   - Window mode: windowed, borderless (the old "Fullscreen" switch), or
#     EXCLUSIVE - the game takes that one screen over, presents to it
#     directly, and V-Sync is that screen's. Alt-tab is slower and the
#     screen may blink on the way in; that is its whole cost.
#   - Monitor: which screen, by size and refresh rate.
#   - Frame cap: Match screen - the game draws as many frames as this screen
#     shows, whoever is pacing it.
# And the pacing readout says which screen is timing the game when it is not
# this one (timed_by_screen()).
#
# WHERE IT WAS IS REMEMBERED, and the next launch STARTS there rather than
# opening on the main screen and jumping: the exported game writes the screen,
# the mode and the window's spot into override.cfg, the file Godot reads
# before it makes the window (display_override()). Nothing is written when the
# player never placed the window anywhere, and nothing at all in the editor -
# whose override.cfg is the project's own, and whose game may be embedded.
#
# A SCREEN THAT IS GONE IS NOT FOLLOWED. A remembered screen past the number
# there are now, or a spot no screen contains, is ignored, and a window that
# opens off every screen is brought back to the middle of the main one
# (_rescue_offscreen_window()).

const WINDOW_MODES := ["windowed", "borderless", "exclusive"]

# How often the window watch looks at where the window is. Nothing tells a
# program it was dragged to another screen; once a second is quicker than a
# player can look for the change.
const WINDOW_WATCH_SECONDS := 1.0

# THE override.cfg KEYS THIS FILE OWNS, and only these: display_override()
# writes them and erases the ones it does not want, and leaves every other key
# - the renderer, the graphics API - alone.
const DISPLAY_OVERRIDE_KEYS := [
	"window/size/mode", "window/size/initial_screen",
	"window/size/initial_position_type", "window/size/initial_position",
]


static func window_mode_for(mode_name: String) -> int:
	match mode_name:
		"borderless": return DisplayServer.WINDOW_MODE_FULLSCREEN
		"exclusive":  return DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN
		_:            return DisplayServer.WINDOW_MODE_WINDOWED


# A BROWSER STARTS IN ITS PAGE (0.169.0). The owner: "i have to flip from
# borderless to windowed back to borderless", and "it should be defaulted
# windowed". A browser lets a page go fullscreen only from a click or a key,
# so a game that starts in one cannot: it opened in the page while Options
# said Borderless, and picking Borderless - already picked - did nothing.
# So in a browser every launch is windowed (and says so), and picking
# Borderless is the click that goes fullscreen. A desktop game starts as it
# was left (override.cfg).
static func launch_window_mode(stored: Variant, web: bool) -> String:
	return "windowed" if web else normalise_window_mode(stored)


# AND A BROWSER CAN LEAVE FULLSCREEN BY ITSELF - Esc - without the game
# choosing it: the watch (_watch_browser_window()) sees the page go back to a
# window and Options says Windowed again, and the other way. Only a change
# the browser made counts: the mode the setting asks for and the window being
# in it a moment later is the browser doing as it was told.
static func browser_window_mode(setting: String, was_mode: int, now_mode: int) -> String:
	if was_mode == now_mode:
		return setting
	if now_mode == DisplayServer.WINDOW_MODE_WINDOWED:
		return "windowed"
	if now_mode == DisplayServer.WINDOW_MODE_FULLSCREEN or now_mode == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN:
		return "borderless"
	return setting


static func normalise_window_mode(value: Variant) -> String:
	# THE OLD FILE STORED `fullscreen` AS A BOOL, which was borderless. A bool
	# that reaches here means that; anything unknown is windowed.
	if typeof(value) == TYPE_BOOL:
		return "borderless" if value else "windowed"
	return normalise_choice(value, WINDOW_MODES, "windowed")


static func timed_by_screen(refresh: float, fps: float, vsync: String, cap: int,
		others: Array) -> float:
	"""The refresh rate of ANOTHER screen this game's frames are keeping time
	with, or 0.0. True when V-Sync is meant to be pacing (on or adaptive), the
	game draws clearly more frames than this screen shows, nothing caps it
	below that, and the number of frames is within a few of another screen's
	rate. 100 fps on a 59.94 Hz screen beside a 100 Hz one is that; 2400 fps
	is a driver ignoring V-Sync, which pacing_report() calls `overridden`."""
	if vsync == "off" or vsync == "fast" or refresh <= 0.0:
		return 0.0
	if fps <= refresh * 1.2 or (cap > 0 and float(cap) <= refresh * 1.2):
		return 0.0
	for hz in others:
		var other: float = float(hz)
		if other > refresh * 1.2 and absf(fps - other) <= maxf(3.0, other * 0.08):
			return other
	return 0.0


func screens() -> Array:
	"""Every screen there is: {index, size, position, hz, primary}. Empty when
	the platform has no screens to choose between - headless, a browser."""
	var out: Array = []
	if DisplayServer.get_name() == "headless" or OS.has_feature("web"):
		return out
	var primary: int = DisplayServer.get_primary_screen()
	for i in DisplayServer.get_screen_count():
		out.append({
			"index": i,
			"size": DisplayServer.screen_get_size(i),
			"position": DisplayServer.screen_get_position(i),
			"hz": _known_rate(DisplayServer.screen_get_refresh_rate(i)),
			"primary": i == primary,
		})
	return out


static func screen_label(entry: Dictionary) -> String:
	"""How Options names a screen: "1920 x 1080, 60 Hz (main)". By size and
	rate, never by number - Godot's order is not Windows' Display 1/2/3."""
	var dims: Vector2i = entry.get("size", Vector2i.ZERO)
	var hz: float = float(entry.get("hz", -1.0))
	var text: String = "%d x %d" % [dims.x, dims.y]
	if hz > 0.0:
		text += ", %d Hz" % roundi(hz)
	if bool(entry.get("primary", false)):
		text += " (main)"
	return text


func current_screen_hz() -> float:
	if DisplayServer.get_name() == "headless":
		return -1.0
	return _known_rate(DisplayServer.screen_get_refresh_rate(DisplayServer.window_get_current_screen()))


static func _known_rate(hz: float) -> float:
	# A SCREEN THAT CANNOT SAY ITS RATE answers -1 - or, on a virtual X
	# display, NaN, which compares false with everything and slips past a
	# "> 0" test in the wrong direction. Both mean "unknown" here.
	return -1.0 if is_nan(hz) or hz <= 0.0 else hz


static func display_override(mode_name: String, screen: int, spot: Vector2i,
		origin: Vector2i, screen_count: int) -> Dictionary:
	"""The override.cfg [display] keys for the next launch: {key: value}, with
	null for a key to erase. Nothing (every key erased) when the player never
	chose a screen or the remembered one is gone. Windowed with a remembered
	spot (relative to the screen, whose desktop origin is `origin`) starts AT
	that spot; anything else is centred on the screen."""
	var out: Dictionary = {}
	for key in DISPLAY_OVERRIDE_KEYS:
		out[key] = null
	if screen < 0 or screen >= screen_count:
		return out
	out["window/size/mode"] = window_mode_for(mode_name)
	out["window/size/initial_screen"] = screen
	if mode_name == "windowed" and spot.x >= 0 and spot.y >= 0:
		out["window/size/initial_position_type"] = 0   # Absolute
		out["window/size/initial_position"] = origin + spot
	else:
		out["window/size/initial_position_type"] = 3   # Center of Other Screen
	return out


func _writes_display_override() -> bool:
	# An exported desktop game only. See MONITORS AND WINDOW MODES.
	return not OS.has_feature("editor") and not OS.has_feature("web") \
		and DisplayServer.get_name() != "headless"


func _write_display_override() -> void:
	if not _writes_display_override():
		return
	var screen: int = int(get_value("screen"))
	var count: int = DisplayServer.get_screen_count()
	var origin: Vector2i = DisplayServer.screen_get_position(screen) \
		if screen >= 0 and screen < count else Vector2i.ZERO
	write_display_override_to(_override_path(), display_override(str(get_value("window_mode")),
		screen, Vector2i(int(get_value("window_x")), int(get_value("window_y"))), origin, count))


static func write_display_override_to(file_path: String, want: Dictionary) -> void:
	"""Write display_override()'s keys into the override.cfg at `file_path`: set
	the ones with a value, erase the ones that are null, and leave every other
	key in the file - the renderer, the graphics API - as it is. Nothing is
	written when nothing would change. Static, with the path handed in, so the
	suite can run it against a file of its own."""
	var cfg := ConfigFile.new()
	cfg.load(file_path)   # a missing file is fine; it starts empty
	var changed_any: bool = false
	for key in want:
		var value: Variant = want[key]
		if value == null:
			if cfg.has_section_key("display", key):
				cfg.erase_section_key("display", key)
				changed_any = true
		# HAS IT, THEN READ IT. get_value() with a default of null is the
		# same call as no default at all, so a key the file does not have
		# yet - every key, the first time a player picks a screen - was an
		# engine ERROR in the log, one per key, before the write went ahead.
		elif not cfg.has_section_key("display", key) or cfg.get_value("display", key) != value:
			cfg.set_value("display", key, value)
			changed_any = true
	if not changed_any:
		return
	var err: int = cfg.save(file_path)
	if err != OK:
		push_warning("Settings: could not write %s (error %d)." % [file_path, err])


func _apply_screen() -> void:
	# MOVES THE WINDOW ONLY WHEN IT IS NOT ALREADY THERE, and never for -1 or
	# a screen that is not plugged in any more.
	if DisplayServer.get_name() == "headless" or OS.has_feature("web"):
		return
	var want: int = int(get_value("screen"))
	if want < 0 or want >= DisplayServer.get_screen_count():
		return
	if DisplayServer.window_get_current_screen() == want:
		return
	# OUT OF FULLSCREEN TO MOVE, AND BACK IN THERE. An exclusive window owns
	# its screen; moving it as it is asks the driver for two transitions at
	# once.
	var mode: int = DisplayServer.window_get_mode()
	if mode != DisplayServer.WINDOW_MODE_WINDOWED:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_current_screen(want)
	_window_watch_screen = want
	if mode == DisplayServer.WINDOW_MODE_WINDOWED:
		# A size chosen on a bigger screen may not fit this one, and Godot
		# moves a window by its corner: shrink to fit, then centre.
		set_value("window_width", int(get_value("window_width")))
		set_value("window_height", int(get_value("window_height")))
		_center_window()
	else:
		DisplayServer.window_set_mode(mode)
	_apply_fps_cap()


func _center_window() -> void:
	var screen: int = DisplayServer.window_get_current_screen()
	var usable: Rect2i = DisplayServer.screen_get_usable_rect(screen)
	var size: Vector2i = Vector2i(int(get_value("window_width")), int(get_value("window_height")))
	if DisplayServer.window_get_size() != size:
		DisplayServer.window_set_size(size)
	# Whole pixels, and an odd leftover puts the window one pixel left of
	# centre - see _apply_window_size().
	@warning_ignore("integer_division")
	DisplayServer.window_set_position(usable.position + (usable.size - size) / 2)


func _place_window_at_launch() -> void:
	# THE EDITOR'S HALF OF "WHERE IT WAS". An export starts there from
	# override.cfg and finds itself already in place; a game run from the
	# editor is moved once, here, after load_settings() put it on its screen.
	if DisplayServer.get_name() == "headless" or OS.has_feature("web"):
		return
	_rescue_offscreen_window()
	if str(get_value("window_mode")) != "windowed":
		return
	var spot := Vector2i(int(get_value("window_x")), int(get_value("window_y")))
	var screen: int = int(get_value("screen"))
	# A SCREEN THAT HAS GONE: the override.cfg written while it was plugged in
	# still names it, and Godot then opens the window in the main screen's top
	# corner. Centred instead; the watch records the screen it is on now.
	if screen >= DisplayServer.get_screen_count():
		_center_window()
		return
	if spot.x < 0 or spot.y < 0 or screen < 0 or screen >= DisplayServer.get_screen_count():
		return
	var at: Vector2i = DisplayServer.screen_get_position(screen) + spot
	if DisplayServer.window_get_position() == at:
		return
	var usable: Rect2i = DisplayServer.screen_get_usable_rect(screen)
	if usable.has_point(at):
		DisplayServer.window_set_position(at)


func _rescue_offscreen_window() -> void:
	# A WINDOW NO SCREEN CONTAINS is brought to the middle of the main one: a
	# remembered spot on a screen that has since been unplugged, or moved.
	if DisplayServer.window_get_mode() != DisplayServer.WINDOW_MODE_WINDOWED:
		return
	# Half a window, in whole pixels: a centre one pixel off is still inside.
	@warning_ignore("integer_division")
	var centre: Vector2i = DisplayServer.window_get_position() + DisplayServer.window_get_size() / 2
	for i in DisplayServer.get_screen_count():
		if Rect2i(DisplayServer.screen_get_position(i), DisplayServer.screen_get_size(i)).has_point(centre):
			return
	DisplayServer.window_set_current_screen(DisplayServer.get_primary_screen())
	_center_window()


# The window watch's last look: which screen, and where. A move is recorded
# once it has held still for one look, so a drag across the desk is one write.
var _window_watch_screen: int = -1
var _window_watch_at: Vector2i = Vector2i(-1, -1)


# The browser's window, as the watch last saw it (_watch_browser_window()).
var _browser_mode_seen: int = DisplayServer.WINDOW_MODE_WINDOWED


func _start_window_watch() -> void:
	if OS.has_feature("web"):
		# IN A BROWSER, ONLY THE MODE: where a page sits is the browser's.
		_browser_mode_seen = DisplayServer.window_get_mode()
		var browser := Timer.new()
		browser.name = "browserwatch"
		browser.wait_time = WINDOW_WATCH_SECONDS
		browser.autostart = true
		browser.process_mode = Node.PROCESS_MODE_ALWAYS
		browser.timeout.connect(_watch_browser_window)
		add_child(browser)
		return
	if DisplayServer.get_name() == "headless":
		return
	_window_watch_screen = DisplayServer.window_get_current_screen()
	var timer := Timer.new()
	timer.name = "windowwatch"
	timer.wait_time = WINDOW_WATCH_SECONDS
	timer.autostart = true
	timer.process_mode = Node.PROCESS_MODE_ALWAYS
	timer.timeout.connect(_watch_window)
	add_child(timer)


func _watch_browser_window() -> void:
	"""Once a second in a browser: Esc out of fullscreen says Windowed in
	Options again (browser_window_mode())."""
	var now_mode: int = DisplayServer.window_get_mode()
	var want: String = browser_window_mode(str(get_value("window_mode")), _browser_mode_seen, now_mode)
	_browser_mode_seen = now_mode
	if want != str(get_value("window_mode")):
		set_value("window_mode", want)


func _watch_window() -> void:
	"""Once a second: which screen the window is on, and where.

	ANOTHER SCREEN re-works Match screen's cap - the 100 Hz screen's 100 is the
	wrong number on the 60 Hz one - and becomes the screen to start on.
	A WINDOW THAT HAS STOPPED MOVING somewhere new is remembered, for the next
	launch. A minimised or maximised window is not a place."""
	var here: int = DisplayServer.window_get_current_screen()
	if here != _window_watch_screen:
		_window_watch_screen = here
		_apply_fps_cap()
	var mode: int = DisplayServer.window_get_mode()
	if mode == DisplayServer.WINDOW_MODE_MINIMIZED or mode == DisplayServer.WINDOW_MODE_MAXIMIZED:
		return
	note_window_place(here, DisplayServer.window_get_position() - DisplayServer.screen_get_position(here),
		mode == DisplayServer.WINDOW_MODE_WINDOWED)


func note_window_place(screen: int, spot: Vector2i, windowed: bool) -> void:
	"""Remember where the window is - its screen, and its top-left counted from
	that screen's - once it has held still for one look. Public so the suite
	can walk it through a drag without a desktop. A spot hanging off the
	screen's left or top edge is not remembered; the next launch centres it."""
	var settled: bool = spot == _window_watch_at
	_window_watch_at = spot
	if not settled:
		return
	if screen != int(get_value("screen")):
		set_value("screen", screen)
	if not windowed:
		return
	var keep: Vector2i = spot if spot.x >= 0 and spot.y >= 0 else Vector2i(-1, -1)
	if keep.x != int(get_value("window_x")) or keep.y != int(get_value("window_y")):
		set_value("window_x", keep.x)
		set_value("window_y", keep.y)


# =============================================================================
# PERFORMANCE - "ANYONE CAN RUN THIS GAME", MEASURED
# =============================================================================
# Every option here was measured before it was added, on the worst machine
# available: Godot 4.6.1, Compatibility renderer, Mesa llvmpipe - a graphics
# card simulated on two CPU cores, slower than any real GPU. Frame time, mean
# over a camera walk through the real scenes:
#
#                                   lights on    lights off
#     town        1280x720           18.9 ms      (no lights there)
#     boss arena  1280x720           37.4 ms      20.6 ms
#     field       1280x720           45.6 ms      22.3 ms
#     field       2560x1440 screen  166.6 ms      77.4 ms
#     field       2560x1440 low      55.7 ms      32.0 ms
#     field       3840x2160 screen  359.8 ms     172.2 ms
#     field       3840x2160 low      71.9 ms      45.8 ms
#
# Two things carry almost all of it. The twelve candle and lantern lights
# double the cost of any area they are in. And "screen" resolution means a
# 1440p or 4K window really does draw 4x or 9x the pixels of 720p - for a
# world that is 3x-zoomed pixel art and gains nothing from them. Those are
# the two options. Nothing else measured was worth a control.
#
# A real graphics card is far faster than that simulation, so the absolute
# numbers are not a prediction. The ratios are the point: on the weakest
# laptop a player might have, these two are the difference.

const RENDER_RESOLUTIONS := ["screen", "low"]
const LIGHTING_MODES := ["full", "simple"]
# LIGHTEST, 40 A SECOND, ON A PHONE (0.155.0). The owner, of the limits
# sheet's phone column: "we need to optimize now" and "lets do it the phone
# also". At 30 frames a second a phone on Light ran two ticks a frame; on
# Lightest it runs one and a third, a third less physics, and physics
# interpolation still draws every body smoothly between ticks. Nothing in
# the game counts ticks as time (0.134.6's check). A shot moves twice as far
# a tick as on Smooth - 10 px at 400 px a second - still under a player's
# or a monster's width, so it still lands.
const PHYSICS_RATES := ["smooth", "light", "lightest"]
const PHYSICS_TICKS := {"smooth": 80, "light": 60, "lightest": 40}
# How many physics ticks one frame may run to catch up after a slow one -
# Godot's default 8 for smooth. At 4, a frame slower than 4 ticks lets the
# game's clock slip a little instead of spending the next frame catching up.
#
# TWO ON LIGHT (0.147.0, was 4). The owner's phone at the 16x stress test:
# 17 fps, physics 9.8 ms a tick run 3.2 times a frame - a slow frame owed
# more ticks, which made the next slower, and the phone ran hot within 30
# seconds. At 2 a frame that falls behind slips the game's clock a little
# instead (at 30 a second a frame is 2 ticks, so a phone on time loses
# nothing). "Darza can manage no overheating in mobile play".
const PHYSICS_CATCH_UP := {"smooth": 8, "light": 2, "lightest": 2}

# While the window is in the background. Low enough to cost almost nothing,
# high enough that nothing time-driven stutters when you look back.
const BACKGROUND_FPS := 15

# ON A PHONE (0.54.0). The owner: "make sure the game runs smooth on any
# phone". A phone's browser paces the game by its screen, and a 90 or 120 Hz
# phone draws every frame twice as often as one is needed - so "no cap" is
# PHONE_FPS there. Battery saver is SAVER_FPS anywhere.
#
# THIRTY ON A PHONE (0.146.0). The owner: "we are optimizing for 30fps now",
# and "lets fix phone because within 30 seconds my phone is hot". A phone with
# the saver switched off drew 60 a second; now no cap is 30 there too - half
# the frames drawn, half the heat for them. A cap the player picks is still
# theirs. The readout judges a frame against the cap in force
# (PerfOverlay.target_fps()), so 30 a second on time reads as on time.
const PHONE_FPS := 30
const SAVER_FPS := 30
# WHAT A PHONE STARTS WITH, once (load_settings(), PHONE_TUNED_KEY): the two
# measured above, on a phone. Its screen packs 2-3 pixels into each one a
# laptop has, and "screen" resolution draws them all - for 3x-zoomed pixel
# art on a six-inch screen; "low" draws the game's own 1280x720 and lets the
# screen scale it. And the candles and lanterns double what any lit area
# costs to draw; "simple" lifts the dark instead. Measured in Chromium as a
# phone (844x390 at 3x), in town, on the same software graphics: 3.1 frames
# a second drawn as a laptop draws it, 6.6 at "low" with web/shell.html's two
# pixels to one (the town has no lights to lift). A player who sets either
# back keeps their choice.
#
# IN STEPS, ONE PER BUILD THAT GAVE A PHONE A NEW DEFAULT, and a phone takes
# each step once (PHONE_TUNED_KEY counts them; 0.54.0 wrote `true`, which is
# one). The second is 0.55.0's: the battery saver, on. The owner: "major
# things i want to avoid phone over heating" - half the frames is half the
# heat, and a phone tuned by 0.54.0 gets only this step. A player who turns
# either back keeps it. PHONE_DEFAULTS is every step, for Reset.
const PHONE_STEPS := [
	{"render_resolution": "low", "lighting": "simple"},
	{"battery_saver": true},
	{"physics_rate": "light"},
	{"physics_rate": "lightest"},
]
const PHONE_DEFAULTS := {"render_resolution": "low", "lighting": "simple", "battery_saver": true,
	"physics_rate": "lightest"}
const PHONE_TUNED_SECTION := "device"
const PHONE_TUNED_KEY := "phone_tuned"

# PROJECTILE BRIGHTNESS's range. 30% still reads against the crypt's dark.
const PROJECTILE_MIN := 0.3
const PROJECTILE_STEP := 0.05
# What counts as a projectile: every script in this folder (the bullets, the
# arrows, the boss's spikes, the pets' shots, the players' own and each
# other's) and the large slime's lob. The bullet field draws its own and reads
# the setting itself (bulletfield.gd).
const PROJECTILE_SCRIPTS := "res://src/projectiles/"
const PROJECTILE_ALSO := ["res://src/world/bulletlob.gd"]
# The shaders projectiles are drawn with. Each writes COLOR without the
# modulate a node is given, so a modulate does nothing to them - each has a
# `brightness` uniform instead, 1.0 unless this sets it.
const PROJECTILE_SHADERS := [
	preload("res://src/shared/element_recolour.gdshader"),
	preload("res://src/shared/hearth_warm.gdshader"),
]
const PROJECTILE_GROUP := &"_settings_dimmed_projectiles"
const _META_PROJECTILE := &"_settings_projectile_brightness"

# SCREEN REST (0.55.0). A phone left on a table with the game open draws the
# same HUD at full brightness sixty times a second for as long as it is left:
# the frames are the heat, and the bars and buttons that never move are what
# an OLED screen burns in. After REST_AFTER seconds with no key, click, touch
# or stick, the screen dims to REST_DIM and the game draws BACKGROUND_FPS
# frames a second; the next input of any kind wakes it at once. The game goes
# on underneath - a resting player can still be hit, as an idle one always
# could, which is why it dims rather than pauses.
const REST_AFTER := 120.0
const REST_DIM := 0.82
const REST_FADE := 2.0
# The words while resting move every REST_WORDS_MOVE seconds: words that
# never move are the one thing on a dark screen that could burn in.
const REST_WORDS_MOVE := 20.0
const REST_WORDS := "Resting the screen. Touch it or press a key."
# A gap this long between two checks a second apart is the app put away (a
# phone's browser in the background stops the game), not a person idle.
const REST_ASLEEP_GAP_MSEC := 5000

# The brightness slider's range. 40% is as dark as the game stays readable.
const BRIGHTNESS_MIN := 0.4
const BRIGHTNESS_MAX := 1.0
const BRIGHTNESS_STEP := 0.05
# Over every other layer the game draws, the scene fades (100) included; the
# owner's performance readout (128) stays readable over it.
const DIMMER_LAYER := 120

# How far "simple" lighting lifts a CanvasModulate toward white. The crypt's
# darkness is Color(0.28, 0.3, 0.4) and is only playable because candles
# light it; with the candles off, this is what keeps it readable.
const SIMPLE_AMBIENT_LIFT := 0.4

const _META_VISIBLE := &"_settings_authored_visible"
const _META_COLOUR := &"_settings_authored_colour"


static func normalise_choice(value: Variant, allowed: Array, fallback: String) -> String:
	# Case-folded, and anything unrecognised becomes the default rather than a
	# value the apply step does not know.
	var s: String = str(value).to_lower()
	return s if s in allowed else fallback


static func content_scale_mode_for(render_resolution: String) -> Window.ContentScaleMode:
	return (Window.CONTENT_SCALE_MODE_VIEWPORT if render_resolution == "low"
		else Window.CONTENT_SCALE_MODE_CANVAS_ITEMS)


static func fps_cap_for(frame_cap: int, focused: bool, background_limit: bool,
		screen_hz: float = 0.0, saver: bool = false, phone: bool = false, resting: bool = false) -> int:
	# THE ONE PLACE THE CAP IS WORKED OUT. The player's cap in the foreground;
	# in the background, BACKGROUND_FPS or the player's cap, whichever is lower
	# - a player who capped at 10 does not get raised to 15 by alt-tabbing.
	# Match screen is the window's screen's rate, rounded; a screen that cannot
	# say its rate (headless, a browser) gets no cap rather than a guess.
	# On a phone no cap is PHONE_FPS; with the battery saver, never past
	# SAVER_FPS (ON A PHONE, above).
	var cap: int = maxi(0, frame_cap)
	if frame_cap == FRAME_CAP_MATCH:
		cap = roundi(screen_hz) if screen_hz > 0.0 else 0
	if phone and cap == 0:
		cap = PHONE_FPS
	if saver:
		cap = SAVER_FPS if cap == 0 else mini(cap, SAVER_FPS)
	# A resting screen (REST_AFTER) draws what a window in the background does.
	if not resting and (focused or not background_limit):
		return cap
	return BACKGROUND_FPS if cap == 0 else mini(cap, BACKGROUND_FPS)


static func phone_changes(phone: bool, steps_taken: int) -> Dictionary:
	"""What a phone that has taken `steps_taken` of PHONE_STEPS changes now:
	every step it has not taken, or nothing on a laptop."""
	var out: Dictionary = {}
	if not phone:
		return out
	for i in range(clampi(steps_taken, 0, PHONE_STEPS.size()), PHONE_STEPS.size()):
		out.merge(PHONE_STEPS[i], true)
	return out


static func phone_steps_stored(value: Variant) -> int:
	"""PHONE_TUNED_KEY as a count of steps: 0.54.0 wrote `true`, its one."""
	if value is bool:
		return 1 if value else 0
	return maxi(0, int(value)) if value is int or value is float else 0


static func on_phone() -> bool:
	"""A phone or a tablet: the browser build on Android or iOS (Godot's
	web_android and web_ios), or a mobile build."""
	return OS.has_feature("web_android") or OS.has_feature("web_ios") or OS.has_feature("mobile")


# A PHONE ON ITS SIDE FILLS ITS SCREEN (0.134.7). The owner: "mobile also
# doesnt fill screen when i tilt". project.godot keeps the aspect (above,
# WINDOW_SIZES), so a phone on its side - 19.5:9, 20:9, wider than the game's
# 16:9 - had black bars down both sides. On a phone the HEIGHT is kept
# instead: the game is still 720 units tall, every .tscn offset still lands
# top to bottom, and a wider screen is a wider view of the world. What sits
# on the right is anchored to the right (the bars, the hotbar, the touch
# pad), what sits in the middle to the middle. Held upright, a phone is
# narrower than 16:9 and keep_height draws it as before, with bars above and
# below.
# A WIDE SCREEN FILLS TOO (0.168.12, the owner's 3440 x 1440 at 21:9, black
# bars a quarter of it): a computer keeps the height as well. At 16:9 that
# is exactly the old picture; a 16:10 or 4:3 screen keeps its bars above and
# below as before; only a screen wider than 16:9 changes, and it now shows
# more world. `phone` is kept for the callers and the test.
static func aspect_for(_phone: bool) -> Window.ContentScaleAspect:
	return Window.CONTENT_SCALE_ASPECT_KEEP_HEIGHT


static func apply_physics_rate(rate: String) -> void:
	"""The world's ticks a second and how many one frame may catch up
	(PHYSICS_TICKS, PHYSICS_CATCH_UP). Physics interpolation is on, so a
	body is still drawn smoothly between ticks either way."""
	var known: String = rate if rate in PHYSICS_RATES else "smooth"
	Engine.physics_ticks_per_second = int(PHYSICS_TICKS[known])
	Engine.max_physics_steps_per_frame = int(PHYSICS_CATCH_UP[known])


static func dimmer_alpha(brightness: float) -> float:
	"""How dark the veil over the game is at `brightness`: none at full."""
	return clampf(1.0 - brightness, 0.0, 1.0 - BRIGHTNESS_MIN)


static func veil_alpha(brightness: float, resting: bool) -> float:
	"""How dark the veil is: the brightness asked for, or REST_DIM while the
	screen rests if that is darker."""
	return maxf(dimmer_alpha(brightness), REST_DIM if resting else 0.0)


func _apply_brightness(_brightness: float = 1.0) -> void:
	"""BRIGHTNESS: a black veil over everything, as dark as asked - and darker
	while the screen rests. Built the first time it is needed, and hidden at
	full so it costs nothing."""
	_paint_veil(false)


func _paint_veil(fade: bool) -> void:
	var alpha: float = veil_alpha(float(get_value("brightness")), _resting)
	if _dimmer == null:
		if alpha <= 0.0:
			return
		var layer := CanvasLayer.new()
		layer.name = "brightness"
		layer.layer = DIMMER_LAYER
		var veil := ColorRect.new()
		veil.name = "veil"
		veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
		veil.set_anchors_preset(Control.PRESET_FULL_RECT)
		veil.color = Color(0, 0, 0, 0)
		layer.add_child(veil)
		var words := Label.new()
		words.name = "restwords"
		words.text = REST_WORDS
		words.mouse_filter = Control.MOUSE_FILTER_IGNORE
		words.add_theme_color_override("font_color", Color(0.55, 0.55, 0.6, 1))
		words.add_theme_font_size_override("font_size", 14)
		words.visible = false
		layer.add_child(words)
		add_child(layer)
		_dimmer = veil
		_rest_words = words
	if _veil_tween != null and _veil_tween.is_valid():
		_veil_tween.kill()
	var layer_of: CanvasLayer = _dimmer.get_parent() as CanvasLayer
	if alpha > 0.0:
		layer_of.visible = true
	if fade and is_inside_tree():
		_veil_tween = create_tween()
		_veil_tween.tween_property(_dimmer, "color:a", alpha, REST_FADE)
	else:
		_dimmer.color = Color(0, 0, 0, alpha)
		layer_of.visible = alpha > 0.0
	if _rest_words != null:
		_rest_words.visible = _resting
		if _resting:
			_move_rest_words()


# =============================================================================
# SCREEN REST (0.55.0) - see REST_AFTER
# =============================================================================

static func is_a_person(event: InputEvent) -> bool:
	"""A key, a button, a touch, a mouse that moved or a stick pushed: anything
	only a person makes. Not an event with nothing in it."""
	if event is InputEventKey or event is InputEventMouseButton or event is InputEventJoypadButton:
		return true
	if event is InputEventScreenTouch or event is InputEventScreenDrag:
		return true
	if event is InputEventMouseMotion:
		return (event as InputEventMouseMotion).relative != Vector2.ZERO
	if event is InputEventJoypadMotion:
		return absf((event as InputEventJoypadMotion).axis_value) > 0.3
	return false


static func rest_due(idle_seconds: float, on: bool) -> bool:
	return on and idle_seconds >= REST_AFTER


# A PHONE LEFT ALONE DRAWS LESS (0.147.0). The owner: "within 30 seconds my
# phone is hot", and of standing still for a few seconds dropping to 15 frames
# a second until the next touch, "lets built them". On a phone, IDLE_AFTER
# seconds with no touch and no finger down - a thumb held on the stick or on
# Attack is playing, and makes no events while it rests - hold the game at
# BACKGROUND_FPS, with no veil and no words; the next touch brings it back
# (note_input()). Not while the performance readout is up, as the rest.
const IDLE_AFTER := 8.0


static func idle_due(idle_seconds: float, phone: bool, touching: bool) -> bool:
	return phone and not touching and idle_seconds >= IDLE_AFTER


static func fingers_down() -> bool:
	"""Whether a finger is on the touch pad or the world now (TouchControls)."""
	var pad: Object = Engine.get_main_loop().root.get_node_or_null(^"TouchControls") \
		if Engine.get_main_loop() is SceneTree else null
	if pad == null:
		return false
	return bool(pad.get("stick_held")) or bool(pad.get("attack_held")) or bool(pad.get("skill_held")) \
		or bool(pad.get("use_held")) or int(pad.call("world_finger")) >= 0


func is_idle() -> bool:
	return _idle


static func power_hint() -> String:
	"""Under the Battery saver and Rest the screen in Options: what each does."""
	return "Battery saver draws %d frames a second. Rest the screen dims it after %d minutes untouched." \
		% [SAVER_FPS, roundi(REST_AFTER / 60.0)]


func is_resting() -> bool:
	return _resting


func held_reason() -> String:
	"""Why the game is drawing only BACKGROUND_FPS frames a second, or "" when
	it is not: "resting" (REST_AFTER untouched) or "background" (the window
	is not the focused one, and the background limit is on). The performance
	readout says so (0.69.2): the owner read 15 fps held this way as the
	8x crowd costing a 66 ms frame."""
	if _resting:
		return "resting"
	if _idle:
		return "idle"
	if not _focused and bool(get_value("background_fps_limit")):
		return "background"
	return ""


func _readout_watching() -> bool:
	"""Whether the owner's performance readout is on screen (PerfOverlay)."""
	var readout: Node = get_node_or_null(^"/root/PerfOverlay") if is_inside_tree() else null
	return readout != null and readout.has_method("is_shown") and bool(readout.call("is_shown"))


func note_input() -> void:
	"""A person is here: the idle clock starts again, and a resting screen wakes."""
	_last_input_msec = Time.get_ticks_msec()
	if _resting:
		_set_resting(false)
	if _idle:
		_set_idle(false)


func _set_idle(on: bool) -> void:
	_idle = on
	_apply_fps_cap()


func _start_rest_watch() -> void:
	_last_input_msec = Time.get_ticks_msec()
	_last_rest_check_msec = _last_input_msec
	_rest_timer = Timer.new()
	_rest_timer.name = "restwatch"
	_rest_timer.wait_time = 1.0
	add_child(_rest_timer)
	_rest_timer.timeout.connect(check_rest)
	_rest_timer.start()
	# EVERY KEY, EVEN ONE A SCREEN SWALLOWS (0.176.6). The owner, playing
	# pinball on the keys: "the game went into sleep mode while playing". A
	# minigame screen takes its keys in _input and marks them handled
	# (pinballscreen.gd, crownfallscreen.gd, clothscreen.gd, magestandscreen.gd,
	# healerrunscreen.gd), and this autoload, first among the root's children,
	# gets _input last - so it heard none of them, and two minutes of flippers
	# rested the screen. The window's own window_input is emitted before any
	# node sees the event, handled or not (measured on 4.7.2: 6 of 6 heard,
	# against 0 of 6 by an _input after a node that swallowed them).
	var window: Window = get_tree().root if is_inside_tree() else null
	if window != null and not window.window_input.is_connected(_on_window_input):
		window.window_input.connect(_on_window_input)


func _on_window_input(event: InputEvent) -> void:
	if is_a_person(event):
		note_input()


func check_rest() -> void:
	var now: int = Time.get_ticks_msec()
	if now - _last_rest_check_msec > REST_ASLEEP_GAP_MSEC:
		_last_input_msec = now
	_last_rest_check_msec = now
	if _resting:
		if float(now - _rest_moved_msec) / 1000.0 >= REST_WORDS_MOVE:
			_move_rest_words()
		return
	# NOT WHILE THE PERFORMANCE READOUT IS UP (0.69.2). It is for watching a
	# stress test, hands off, for minutes - and two minutes in, the screen
	# rested and held the game at BACKGROUND_FPS, which the readout then
	# showed as the crowd's cost. Watching it is being here.
	if _readout_watching():
		_last_input_msec = now
		return
	var idle_seconds: float = float(now - _last_input_msec) / 1000.0
	var fingers: bool = fingers_down()
	if fingers:
		# A held thumb is a person here, for the rest too.
		_last_input_msec = now
		idle_seconds = 0.0
	if not _idle and idle_due(idle_seconds, on_phone() or pretend_idle_phone, fingers):
		_set_idle(true)
	if rest_due(idle_seconds, bool(get_value("screen_rest"))):
		_set_resting(true)


func _set_resting(on: bool) -> void:
	_resting = on
	_apply_fps_cap()
	_paint_veil(on)


func _move_rest_words() -> void:
	if _rest_words == null:
		return
	_rest_moved_msec = Time.get_ticks_msec()
	var room: Vector2 = get_viewport().get_visible_rect().size if is_inside_tree() else Vector2(1280, 720)
	var need: Vector2 = _rest_words.get_combined_minimum_size()
	_rest_words.size = need
	_rest_words.position = Vector2(randf_range(16.0, maxf(16.0, room.x - need.x - 16.0)),
		randf_range(16.0, maxf(16.0, room.y - need.y - 16.0))).floor()


# =============================================================================
# PROJECTILE BRIGHTNESS (0.55.0) - see "projectile_brightness" in DEFAULTS
# =============================================================================

static func is_projectile(node: Node) -> bool:
	var script: Script = node.get_script() as Script
	if script == null:
		return false
	var script_path: String = script.resource_path
	return script_path.begins_with(PROJECTILE_SCRIPTS) or script_path in PROJECTILE_ALSO


func _dim_projectile_by_id(id: int) -> void:
	"""_dim_projectile(), DEFERRED from _on_node_added() so it comes after the
	projectile's _ready() and after whatever its spawner set on it once it was
	in - a remote player's orb is tinted then.

	BY ITS ID, NOT THE NODE (0.56.1). A shot that hits on the frame it was
	made is freed before a deferred call comes, and a freed node handed to a
	Node argument is no null: the call never runs, and the engine logs
	"Cannot convert argument 1 from Object to Object" for every one. An id
	asks again when the call comes, and instance_from_id() is null for a
	shot already gone."""
	var node := instance_from_id(id) as Node
	if node != null:
		_dim_projectile(node)


func _dim_projectile(node: Node) -> void:
	"""One projectile at the setting: its own modulate, which every plain
	sprite under it inherits, and the brightness of any material under it
	drawn with one of PROJECTILE_SHADERS."""
	var item := node as CanvasItem
	if item == null or not is_instance_valid(item) or not item.is_inside_tree():
		return
	var want: float = float(get_value("projectile_brightness"))
	var had: float = float(item.get_meta(_META_PROJECTILE, 1.0))
	if not is_equal_approx(had, want):
		var k: float = want / maxf(had, 0.001)
		var c: Color = item.modulate
		item.modulate = Color(c.r * k, c.g * k, c.b * k, c.a)
		item.set_meta(_META_PROJECTILE, want)
	if not item.is_in_group(PROJECTILE_GROUP):
		item.add_to_group(PROJECTILE_GROUP)
	_dim_materials_under(item, want)


func _dim_materials_under(node: Node, want: float) -> void:
	var item := node as CanvasItem
	if item != null:
		var mat := item.material as ShaderMaterial
		if mat != null and mat.shader in PROJECTILE_SHADERS:
			var now: Variant = mat.get_shader_parameter("brightness")
			if now == null or not is_equal_approx(float(now), want):
				mat.set_shader_parameter("brightness", want)
			_projectile_materials[mat.get_instance_id()] = mat
	for child in node.get_children():
		_dim_materials_under(child, want)


func _apply_projectile_brightness(want: float) -> void:
	"""The slider moved: every projectile flying now, and every material one
	has been drawn with, at the new brightness."""
	_projectile_dim = want < 1.0
	if want < 1.0:
		_projectiles_touched = true
	if not _projectiles_touched or not is_inside_tree():
		return
	for node in get_tree().get_nodes_in_group(PROJECTILE_GROUP):
		_dim_projectile(node)
	for id in _projectile_materials:
		var mat: ShaderMaterial = _projectile_materials[id]
		if mat != null:
			mat.set_shader_parameter("brightness", want)


static func simple_ambient(authored: Color) -> Color:
	var lifted: Color = authored.lerp(Color.WHITE, SIMPLE_AMBIENT_LIFT)
	lifted.a = authored.a
	return lifted


func _apply_fps_cap() -> void:
	# THE ONLY PLACE max_fps IS WRITTEN - see "frame_cap" in _apply().
	var want: int = fps_cap_for(int(get_value("frame_cap")), _focused,
		bool(get_value("background_fps_limit")), current_screen_hz(),
		bool(get_value("battery_saver")), on_phone(), _resting or _idle)
	# Uncapped for the readout (set_uncapped()): no cap of the player's, the
	# battery saver's or a phone's - but the background and rest holds stand.
	if uncapped:
		want = fps_cap_for(0, _focused, bool(get_value("background_fps_limit")), current_screen_hz(),
			false, false, _resting or _idle)
	if Engine.max_fps != want:
		Engine.max_fps = want


func playing_cap() -> int:
	"""The cap while the game is played - in front, not resting - as
	_apply_fps_cap() works it out (0 is none). The readout judges a frame
	against it (PerfOverlay.target_fps(), 0.146.0): the background and rest
	holds are not what a player sees."""
	if uncapped:
		return fps_cap_for(0, true, bool(get_value("background_fps_limit")), current_screen_hz())
	return fps_cap_for(int(get_value("frame_cap")), true, bool(get_value("background_fps_limit")),
		current_screen_hz(), bool(get_value("battery_saver")), on_phone(), false)


# UNCAPPED FOR THE READOUT (0.137.0). The owner, of the readout: a switch to
# see the game's top speed without going to Options. Under V-Sync the frame
# rate stops at the screen's (60), so fps can never say how much room is
# left. While `uncapped`, V-Sync is off and nothing caps the frame rate -
# never saved, never written to the options file, put back as it was when
# switched off; the readout switches it off as it closes (PerfOverlay
# set_shown()). The background and rest holds still stand, so a game left
# uncapped behind another window does not run the computer flat out. In a
# browser the page sets the pace, so the readout does not offer it there.
var uncapped: bool = false


func set_uncapped(on: bool) -> void:
	if on == uncapped:
		return
	uncapped = on
	var want_vsync: int = DisplayServer.VSYNC_DISABLED if on else vsync_mode_for(str(get_value("vsync")))
	if DisplayServer.window_get_vsync_mode() != want_vsync:
		DisplayServer.window_set_vsync_mode(want_vsync)
	_apply_fps_cap()


# =============================================================================
# TEXT SIZE AND FONT (0.8.0)
# =============================================================================
# The owner, 7 Oct: "UI and text size and font" - for a big screen or one
# across the room, like his Samsung - and for the font, "what we need is style
# fonts": typefaces that suit a pixel-art fantasy game, not accessibility ones.
#
# TEXT SIZE SCALES EVERY FONT SIZE IN THE GAME, NOT THE BOXES. Nearly every
# label, button and box in the game names its own size (12, 13, 18...) in its
# .tscn or its script, so a theme-wide size would change nothing. Instead each
# text control is scaled as it enters the tree (_on_node_added()): the size it
# was authored with is remembered on the node (_META_FONT_SIZES) and the size
# drawn is that times text_factor(). Containers grow with their text, and a
# window grows to fit what it holds (PanelWindow's _on_content_resized()). At
# 1.0 with the standard font NOTHING is touched - not one override, not one
# meta - so the game is exactly as built until somebody asks.
#
# CODE THAT SETS A SIZE LATER is caught too: a scaled node is watched through
# its `theme_changed` signal, and a size that is not the one this file set is
# the new authored size, scaled at once (_on_text_theme_changed()).
#
# WHAT IT DOES NOT DO: the bars, the hotbar and the bottom bar are pinned to
# places on a 1280x720 layout, and their boxes keep their size - only their
# writing grows. Writing in the WORLD - names over heads, damage numbers, an
# enemy's health readout, a sign - is the world's and the text size leaves it
# alone (is_world_text()): it is drawn under the camera's zoom, which Camera
# view already sets. It takes the font's own size scale, so it looks the same
# size in any font.
#
# THE FONT is the default theme's default font, swapped in place
# (_apply_font_style()). Every control that does not name a font of its own
# reads it from there, so one assignment changes them all - measured on 4.6.1:
# existing labels relayout, new ones are born with it. Each style keeps the
# standard font as a fallback, so a character it lacks is drawn rather than a
# box. Chat keeps its own system font, for its emoji.
#
# EACH STYLE CARRIES A SIZE SCALE, which multiplies the text size, so 12 in
# any font looks about as big as 12 in the standard one (Open Sans SemiBold,
# Godot's own). Matched on the height of a small "x" - 0.541 of the size in
# Open Sans, 0.46 in Pixelify, Fell and Grenze - and pulled back where that
# made a font much wider (Pixelify) or its tall capitals loud (Fell); then
# checked by eye on the Options window. Measured with fontTools on the files.

const TEXT_SIZES := [1.0, 1.15, 1.3, 1.5]

# id: [what Options calls it, the file, its size scale]. Every file is the
# family's own release from google/fonts, UNMODIFIED - two of them reserve
# their names (MedievalSharp, IM FELL English Roman), which binds a changed
# copy, not this one - each in a folder of its own with its own OFL.txt,
# under the SIL Open Font License 1.1. See assetlicense.md.
const FONT_STYLES := {
	"standard": ["Standard", "", 1.0],
	"pixelify": ["Pixelify Sans", "res://assets/stylefonts/pixelifysans/PixelifySans.ttf", 1.1],
	"tiny5": ["Tiny5", "res://assets/stylefonts/tiny5/Tiny5-Regular.ttf", 1.1],
	"medieval": ["MedievalSharp", "res://assets/stylefonts/medievalsharp/MedievalSharp.ttf", 1.0],
	"fell": ["IM Fell English", "res://assets/stylefonts/imfellenglish/IMFeENrm28P.ttf", 1.1],
	"gothic": ["Grenze Gotisch", "res://assets/stylefonts/grenzegotisch/GrenzeGotisch.ttf", 1.15],
}
const FONT_STYLE_ORDER := ["standard", "pixelify", "tiny5", "medieval", "fell", "gothic"]

# A RichTextLabel has five sizes; everything else that draws text has one.
const RICH_TEXT_SIZES := ["normal_font_size", "bold_font_size", "italics_font_size",
	"bold_italics_font_size", "mono_font_size"]

const _META_FONT_SIZES := &"_settings_authored_font_sizes"
const _META_FONT_SET := &"_settings_font_sizes_set"

# The standard font and the default theme's rich-text variations' own bases,
# kept the first time a style is applied so "Standard" is exactly what it was.
var _standard_font: Font = null
var _standard_variation_bases: Dictionary = {}
# True while this file is writing sizes, so its own writes are not mistaken for
# a script's.
var _scaling_text: bool = false


static func normalise_text_size(value: Variant) -> float:
	# THE NEAREST SIZE ON THE LIST: a hand-edited 1.2 is Large, 9 is Largest.
	var want: float = float(value)
	var best: float = TEXT_SIZES[0]
	for size in TEXT_SIZES:
		if absf(float(size) - want) < absf(best - want):
			best = float(size)
	return best


static func scaled_font_size(authored: int, factor: float) -> int:
	return maxi(1, roundi(float(authored) * factor))


static func font_style_scale(style: String) -> float:
	return float(FONT_STYLES.get(style, FONT_STYLES["standard"])[2])


func text_factor() -> float:
	return float(get_value("text_size")) * font_style_scale(str(get_value("font")))


static func text_size_items(node: Node) -> Array:
	"""Which font sizes `node` draws with: the five of a RichTextLabel, the one
	of anything else that has text, or none."""
	if node is RichTextLabel:
		return RICH_TEXT_SIZES
	if (node is Control and (node as Control).has_theme_font_size("font_size")) \
			or (node is Window and (node as Window).has_theme_font_size("font_size")):
		return ["font_size"]
	return []


static func is_world_text(node: Node) -> bool:
	"""True for writing that belongs to the WORLD rather than the interface: a
	name over a head, a damage number, a health readout inside an enemy's bar.
	Those are drawn under the camera's zoom, inside boxes sized for them, so
	the text size leaves them alone (the font's own scale still applies).
	Decided by what the control hangs from: a Node2D
	before any CanvasLayer or Window is the world."""
	var at: Node = node.get_parent()
	while at != null:
		if at is CanvasLayer or at is Window:
			return false
		if at is Node2D:
			return true
		at = at.get_parent()
	return false


func _scale_text_of(node: Node, factor: float) -> void:
	var items: Array = text_size_items(node)
	if items.is_empty():
		return
	var authored: Dictionary = node.get_meta(_META_FONT_SIZES, {})
	# NEVER TOUCHED AND NOTHING TO DO: the game as built.
	if authored.is_empty() and is_equal_approx(factor, 1.0):
		return
	# THE WORLD'S WRITING takes the font's own scale and not the text size, so
	# a name over a head is as big in Tiny5 as in the standard font, and no
	# bigger at Largest.
	if is_world_text(node):
		factor = font_style_scale(str(get_value("font")))
		if authored.is_empty() and is_equal_approx(factor, 1.0):
			return
	var ours: Dictionary = node.get_meta(_META_FONT_SET, {})
	var writes: Array = []
	for item in items:
		if not authored.has(item):
			authored[item] = [node.get_theme_font_size(item), node.has_theme_font_size_override(item)]
		var base: int = int(authored[item][0])
		if is_equal_approx(factor, 1.0):
			ours.erase(item)
			writes.append([item, base if bool(authored[item][1]) else -1])
		else:
			var want: int = scaled_font_size(base, factor)
			ours[item] = want
			writes.append([item, want])
	# THE BOOKKEEPING FIRST, then the writes: a write fires theme_changed at
	# once, and the watcher must already know the size is this file's.
	node.set_meta(_META_FONT_SIZES, authored)
	node.set_meta(_META_FONT_SET, ours)
	_scaling_text = true
	for write in writes:
		if int(write[1]) < 0:
			node.remove_theme_font_size_override(write[0])
		elif node.get_theme_font_size(write[0]) != int(write[1]) \
				or not node.has_theme_font_size_override(write[0]):
			node.add_theme_font_size_override(write[0], int(write[1]))
	_scaling_text = false
	# AN EMPTY LABEL IS NOT MEASURED AGAIN (0.75.0). Godot 4.7.2 keeps the
	# height an empty Label had at its old size: at 12, then 18, then 12 again
	# it still asks for 26 px, not 17 - so every window with an empty notice
	# line stood a line too tall after the text was made smaller. Measured in
	# the sandbox; giving it a text and taking it away is what makes it look
	# again.
	if node is Label and (node as Label).text == "":
		(node as Label).text = " "
		(node as Label).text = ""
	if not node.theme_changed.is_connected(_on_text_theme_changed):
		node.theme_changed.connect(_on_text_theme_changed.bind(node))


func _on_text_theme_changed(node: Node) -> void:
	# A SIZE THIS FILE DID NOT WRITE is a script setting a new one: that is the
	# authored size now, and it is scaled like the rest.
	if _scaling_text or not is_instance_valid(node) or not node.has_meta(_META_FONT_SIZES):
		return
	var authored: Dictionary = node.get_meta(_META_FONT_SIZES)
	var ours: Dictionary = node.get_meta(_META_FONT_SET, {})
	var moved: bool = false
	for item in authored:
		if not node.has_theme_font_size_override(item):
			continue
		# What this file left there: its scaled size, or - back at 1.0 - the
		# authored override, or nothing at all.
		var expected: int = int(ours.get(item,
			int(authored[item][0]) if bool(authored[item][1]) else -1))
		var now: int = node.get_theme_font_size(item)
		if now != expected:
			authored[item] = [now, true]
			moved = true
	if moved:
		node.set_meta(_META_FONT_SIZES, authored)
		_scale_text_of(node, text_factor())


func _apply_text_everywhere() -> void:
	if not is_inside_tree():
		return
	var factor: float = text_factor()
	var stack: Array = [get_tree().root]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		_scale_text_of(node, factor)
		# INTERNAL CHILDREN TOO: an OptionButton's list is one.
		stack.append_array(node.get_children(true))


func style_font(style: String) -> Font:
	"""The Font a style draws with, its fallback the standard font; the
	standard font itself for "standard" or a file that will not load."""
	if _standard_font == null:
		_standard_font = ThemeDB.get_default_theme().default_font
	var entry: Array = FONT_STYLES.get(style, FONT_STYLES["standard"])
	if str(entry[1]) == "":
		return _standard_font
	var loaded: FontFile = load(str(entry[1])) as FontFile
	if loaded == null:
		push_warning("Settings: could not load the font %s - using the standard one." % entry[1])
		return _standard_font
	if not loaded.fallbacks.has(_standard_font):
		loaded.fallbacks = [_standard_font]
	return loaded


func _apply_font_style(style: String) -> void:
	var theme: Theme = ThemeDB.get_default_theme()
	if _standard_font == null:
		_standard_font = theme.default_font
	var font: Font = style_font(style)
	# THE BOLD AND ITALIC RICH TEXT are variations of the standard font in the
	# default theme; their base follows the style, and goes back after.
	for item in ["bold_font", "italics_font", "bold_italics_font"]:
		var variation: FontVariation = theme.get_font(item, "RichTextLabel") as FontVariation
		if variation == null:
			continue
		if not _standard_variation_bases.has(item):
			_standard_variation_bases[item] = variation.base_font
		variation.base_font = _standard_variation_bases[item] if font == _standard_font else font
	if theme.default_font != font:
		theme.default_font = font
	# A FontVariation WITH NO BASE (the HUD bars' bold readout) draws with the
	# fallback font.
	ThemeDB.fallback_font = font
	# The style's own size scale.
	_apply_text_everywhere()


func _on_node_added(node: Node) -> void:
	# Cheap for everything else: a few type checks. This fires for every node
	# that enters the tree, and nearly all of them are none of these.
	#
	# THE WORLD'S NODES FIRST, AND NO LOOKUP BY NAME (0.135.6). The Big Field
	# adds 27,811 nodes as you arrive, nearly all Node2D - walls, props,
	# monsters - and each asked get_value("projectile_brightness"): three
	# lookups by a string, 23 ms over the field in the container. Now a Node2D
	# is sorted out first, and the slider's state is _projectile_dim, kept by
	# _apply_projectile_brightness().
	if node is Node2D:
		if node is Light2D or node is CanvasModulate:
			_apply_lighting_to(node, str(get_value("lighting")))
		elif node is Camera2D:
			# A CAMERA THAT ARRIVES AFTER THE SETTING DID. Every scene change
			# builds a new player with a new camera carrying the 3.0 its .tscn
			# was saved with, so without this the zoom would reset itself at
			# every doorway. And kept, for the next change of zoom (_cameras).
			_note_camera(node as Camera2D)
			_apply_camera_zoom_to(node as Camera2D, float(get_value("camera_zoom")))
		elif (_projectiles_touched or _projectile_dim) and is_projectile(node):
			# A PROJECTILE, dimmed once it is ready (_dim_projectile()).
			# Nothing at all happens here until the slider has been moved.
			_projectiles_touched = true
			_dim_projectile_by_id.call_deferred(node.get_instance_id())
		return
	if node is Control or node is PopupMenu:
		# TEXT THAT ARRIVES AFTER THE SETTING DID: every window, every line of
		# chat, every tooltip built after the player chose a size.
		_scale_text_of(node, text_factor())
		if node is LineEdit or node is TextEdit:
			_no_text_menu(node)


static func _no_text_menu(node: Node) -> void:
	"""NO RIGHT-CLICK MENU ON A TEXT BOX (0.119.1). The owner, of the login
	screen's: "this douse nothing" - Godot's own menu (Cut, Copy, Paste, Undo,
	Text Writing Direction, Insert Control Character...). In a browser its
	Paste cannot reach the computer's clipboard, and the rest means nothing
	to a player. Ctrl+C, Ctrl+V, Ctrl+A and the rest still work - they are
	the box's shortcut keys, not its menu. A RichTextLabel's menu (Copy, on
	the owner panel's results) is a different thing and is kept."""
	if node is LineEdit:
		(node as LineEdit).context_menu_enabled = false
	elif node is TextEdit:
		(node as TextEdit).context_menu_enabled = false


func _apply_lighting_to(node: Node, mode: String) -> void:
	# AUTHORED VALUES ARE REMEMBERED ON THE NODE the first time it is touched,
	# so "full" restores exactly what the scene said rather than assuming every
	# light was visible and every ambience was one colour.
	#
	# VISIBLE, NOT ENABLED. player.gd switches its carried light's `enabled` on
	# and off depending on whether the scene is dark; writing `enabled` here
	# would fight it. Hiding the node turns the light off underneath whatever
	# player.gd decides.
	var simple: bool = mode == "simple"
	if node is Light2D:
		var light := node as Light2D
		if not light.has_meta(_META_VISIBLE):
			light.set_meta(_META_VISIBLE, light.visible)
		light.visible = false if simple else bool(light.get_meta(_META_VISIBLE))
	elif node is CanvasModulate:
		var ambience := node as CanvasModulate
		if not ambience.has_meta(_META_COLOUR):
			ambience.set_meta(_META_COLOUR, ambience.color)
		var authored: Color = ambience.get_meta(_META_COLOUR)
		ambience.color = simple_ambient(authored) if simple else authored


func name_colour(hue_degrees: float = -1.0) -> Color:
	"""
	The colour a player's own name is drawn in.

	Takes a hue so the options screen can preview one the player has not
	committed to yet; called with nothing, it answers for the saved setting.
	"""
	var hue: float = hue_degrees if hue_degrees >= 0.0 else float(get_value("name_hue"))
	# wrapf, not clamp: a hue is a wheel, and 360 is 0 rather than an error.
	return Color.from_hsv(wrapf(hue, 0.0, 360.0) / 360.0, NAME_SATURATION, NAME_VALUE)


func _apply_camera_zoom_to(camera: Camera2D, zoom: float) -> void:
	# ABSOLUTE, NOT A MULTIPLIER OF WHAT THE SCENE SAID. All four class scenes
	# are authored at 3.0, so an absolute value is the same thing here and is
	# the one a player can reason about: the number on the slider IS the zoom.
	# With Sharp pixels on, the nearest zoom that draws every art pixel the
	# same size (sharp_zoom()) - the slider's number is what was asked for.
	var want: float = clampf(zoom, CAMERA_ZOOM_MIN, CAMERA_ZOOM_MAX)
	if bool(get_value("sharp_pixels")):
		want = sharp_zoom(want, canvas_scale())
	if not is_equal_approx(camera.zoom.x, want):
		camera.zoom = Vector2(want, want)


# =============================================================================
# SHARP PIXELS (0.114.0)
# =============================================================================
# The world is pixel art drawn with no smoothing, so it is never blurred - but
# an art pixel is (camera zoom) x (how big the canvas is drawn) screen pixels,
# and a screen cannot draw half a pixel. At 4.5 the art's pixels come out 4
# and 5 wide by turns; measured on the town at 1080p, every colour edge fell
# on one of two places in each 9 screen pixels, and at 5 on one in each 5.
# Pictured in the commit folder's sharp_closeup.png.

# The suite's stand-in for how big the canvas is drawn; 0 asks the window.
var canvas_scale_for_test: float = 0.0


static func sharp_zoom(zoom: float, scale: float) -> float:
	"""The zoom nearest `zoom` at which an art pixel is a whole number of
	screen pixels, the canvas being drawn `scale` times; a tie goes closer.
	Never further out than CAMERA_ZOOM_MIN - past 1x the sleeper's hidden
	monsters would be on screen - so there the next whole number in."""
	if scale <= 0.0:
		return zoom
	var fewest: float = maxf(1.0, ceilf(CAMERA_ZOOM_MIN * scale - 0.0001))
	return maxf(fewest, floorf(zoom * scale + 0.5)) / scale


func canvas_scale() -> float:
	"""How many screen pixels the 1280 x 720 canvas draws each of its own at.
	Low render resolution draws the world at 1280 x 720 and scales the finished
	frame: the camera's pixels are the canvas's there, so 1."""
	if canvas_scale_for_test > 0.0:
		return canvas_scale_for_test
	var tree := get_tree()
	if tree == null or tree.root == null:
		return 1.0
	if tree.root.content_scale_mode == Window.CONTENT_SCALE_MODE_VIEWPORT:
		return 1.0
	# NO SCREEN, NO PIXELS: a headless run's window is a token size, and its
	# scale would put every camera at 20x.
	if DisplayServer.get_name() == "headless":
		return 1.0
	return maxf(absf(tree.root.get_final_transform().get_scale().x), 0.01)


func reapply_camera_zoom() -> void:
	"""The window changed size, or Sharp pixels or the render resolution
	changed: the cameras again, and anyone placing things by the zoom (the
	player's name plate) told."""
	_apply_camera_zoom_everywhere(float(get_value("camera_zoom")))
	if not _loading:
		changed.emit("camera_zoom", get_value("camera_zoom"))


func _on_root_resized() -> void:
	if bool(get_value("sharp_pixels")):
		reapply_camera_zoom.call_deferred()


# THE CAMERAS, KNOWN AS THEY ARRIVE (0.176.3). The owner: "zooming in and out
# takes a large cost". Every notch of the wheel walked the whole tree for its
# cameras (find_children) - 10-17 ms of the notch in the Big Field's 16,700
# nodes, to find one camera (zz/zoomcost.gd, sandbox only). _on_node_added()
# sees every camera arrive, from before the first scene: each is kept here by
# its id, and a zoom goes to those still alive and in the tree.
var _cameras: Dictionary = {}


func _note_camera(camera: Camera2D) -> void:
	if _cameras.size() >= 16:
		_forget_freed_cameras()
	_cameras[camera.get_instance_id()] = true


func _forget_freed_cameras() -> void:
	for id: int in _cameras.keys():
		if not (instance_from_id(id) is Camera2D):
			_cameras.erase(id)


func cameras() -> Array[Camera2D]:
	"""Every camera in the tree (_cameras): what a change of zoom reaches."""
	_forget_freed_cameras()
	var out: Array[Camera2D] = []
	for id: int in _cameras:
		var camera: Camera2D = instance_from_id(id) as Camera2D
		if camera != null and camera.is_inside_tree():
			out.append(camera)
	return out


func _apply_camera_zoom_everywhere(zoom: float) -> void:
	for camera in cameras():
		_apply_camera_zoom_to(camera, zoom)


func step_camera_zoom(steps: int) -> float:
	"""ZOOM FROM THE WORLD (0.95.0): the mouse wheel and the two zoom keys
	(characterhud.gd) move the Camera view setting by `steps` of
	CAMERA_ZOOM_STEP - negative is out - on the slider's own grid, saved like
	the slider. Answers the zoom now."""
	var now: float = float(get_value("camera_zoom"))
	var want: float = clampf(snappedf(now + float(steps) * CAMERA_ZOOM_STEP, CAMERA_ZOOM_STEP),
		CAMERA_ZOOM_MIN, CAMERA_ZOOM_MAX)
	# WITH SHARP PIXELS a notch that would draw the same picture takes the
	# next one too, so every notch moves the camera while it can move.
	if bool(get_value("sharp_pixels")) and steps != 0:
		var scale: float = canvas_scale()
		var on: float = float(signi(steps)) * CAMERA_ZOOM_STEP
		while is_equal_approx(sharp_zoom(want, scale), sharp_zoom(now, scale)) \
				and not is_equal_approx(want, clampf(want + on, CAMERA_ZOOM_MIN, CAMERA_ZOOM_MAX)):
			want = clampf(want + on, CAMERA_ZOOM_MIN, CAMERA_ZOOM_MAX)
	set_value("camera_zoom", want)
	return float(get_value("camera_zoom"))


func _apply_lighting_everywhere(mode: String) -> void:
	var tree := get_tree()
	if tree == null or tree.root == null:
		return
	for node in tree.root.find_children("*", "Light2D", true, false):
		_apply_lighting_to(node, mode)
	for node in tree.root.find_children("*", "CanvasModulate", true, false):
		_apply_lighting_to(node, mode)


# =============================================================================
# THE RENDERER - Standard or Compatibility, restart required
# =============================================================================
# Same home as the graphics API below, for the same reason: the renderer is
# chosen before any script runs, so it lives in override.cfg, not options.cfg.
#
#   mobile            "Standard". Vulkan or Direct3D 12. What project.godot
#                     names.
#   gl_compatibility  OpenGL 3.3. Runs on graphics hardware too old for
#                     Vulkan, and is often the faster of the two on weak
#                     integrated graphics - it is the renderer Godot itself
#                     recommends for low-end machines and for 2D.
#
# A MACHINE WITH NO VULKAN ALREADY GETS COMPATIBILITY. Measured: with the
# project's own "mobile" setting, on a machine without Vulkan, Godot 4.6.1
# prints "switching to OpenGL 3" and boots Compatibility. So this option is
# not what lets old hardware start the game - it is for hardware whose Vulkan
# exists but runs badly, and for comparing the two.
#
# Forward+ is deliberately not offered: it is Godot's high-end 3D renderer,
# the heaviest of the three, and gives a 2D game nothing.
#
# NOT TOUCHED BY reset(), like the API: silently switching a restart-required
# renderer under "Reset to defaults" is a surprise waiting for a laptop.

const RENDERERS := ["mobile", "gl_compatibility"]
const RENDERER_SETTING := "rendering/renderer/rendering_method"


func renderer_in_effect() -> String:
	# What is actually drawing, which after a fallback is not what was asked.
	return RenderingServer.get_current_rendering_method()


func renderer_booted_with() -> String:
	# What project.godot plus override.cfg asked for at launch.
	return str(ProjectSettings.get_setting(RENDERER_SETTING, "mobile"))


func renderer_requested() -> String:
	# What override.cfg says now, which becomes true on the next launch.
	var cfg := ConfigFile.new()
	if cfg.load(_override_path()) != OK:
		return renderer_booted_with()
	return str(cfg.get_value("rendering", "renderer/rendering_method",
		renderer_booted_with()))


func set_renderer(method: String) -> void:
	if method not in RENDERERS:
		push_error("Settings: unknown renderer '%s'" % method)
		return
	var override_file: String = _override_path()
	var cfg := ConfigFile.new()
	cfg.load(override_file)   # a missing file is fine; it starts empty
	cfg.set_value("rendering", "renderer/rendering_method", method)
	var err: int = cfg.save(override_file)
	if err != OK:
		push_warning("Settings: could not write %s (error %d)." % [override_file, err])


# =============================================================================
# THE GRAPHICS API - THE ONE SETTING THAT IS NOT IN DEFAULTS, ON PURPOSE
# =============================================================================
# Vulkan or Direct3D 12, Windows only, restart required. It is not in DEFAULTS
# because the engine has to read it BEFORE any script runs - the renderer is
# built before autoloads exist - so it cannot live in options.cfg. It lives in
# override.cfg beside the project (or the executable, in an export), which is
# a file Godot reads on top of project.godot at boot.
#
# WHY IT IS OFFERED AT ALL: when a driver overrides vsync on one API, it does
# not always override it on the other. D3D12 presents through DXGI and the
# desktop compositor, which on Windows 11 is a different path from Vulkan's
# swapchain, and the one more likely to be left alone. It is a thing to TRY,
# reported honestly as a restart-required experiment, not a promise.
#
# NOT TOUCHED BY reset(). Silently changing a restart-required renderer
# setting under "Reset to defaults" is a surprise waiting for a laptop.

const GRAPHICS_APIS := ["vulkan", "d3d12"]
const GRAPHICS_API_SETTING := "rendering/rendering_device/driver.windows"


func graphics_api_in_effect() -> String:
	# What the engine booted with, which is the only truthful answer until the
	# next restart.
	return str(ProjectSettings.get_setting(GRAPHICS_API_SETTING, "vulkan"))


func graphics_api_requested() -> String:
	# What override.cfg says, which becomes true on the next launch.
	var cfg := ConfigFile.new()
	if cfg.load(_override_path()) != OK:
		return graphics_api_in_effect()
	return str(cfg.get_value("rendering", "rendering_device/driver.windows",
		graphics_api_in_effect()))


func set_graphics_api(api: String) -> void:
	if api not in GRAPHICS_APIS:
		push_error("Settings: unknown graphics api '%s'" % api)
		return
	var override_file: String = _override_path()
	var cfg := ConfigFile.new()
	cfg.load(override_file)   # a missing file is fine; it starts empty
	cfg.set_value("rendering", "rendering_device/driver.windows", api)
	var err: int = cfg.save(override_file)
	if err != OK:
		push_warning("Settings: could not write %s (error %d)." % [override_file, err])


func _override_path() -> String:
	# Beside project.godot in the editor, beside the executable in an export.
	# Godot reads override.cfg from exactly those two places, and nowhere else.
	if OS.has_feature("editor"):
		return "res://override.cfg"
	return OS.get_executable_path().get_base_dir().path_join("override.cfg")


func _enforce_minimum_window() -> void:
	# THE WINDOW MAY NEVER BE SMALLER THAN THE CANVAS IT DRAWS.
	#
	# project.godot runs stretch/scale_mode="integer", which only ever draws at
	# 1x, 2x, 3x — there is no 0.9x. So in a window below 1280x720 the canvas
	# is still rendered at full size and simply does not fit: the picture is
	# cropped and the HUD, which is anchored to the bottom right, goes off the
	# edge of the window entirely.
	#
	# That is not a hypothetical. The editor's embedded Game view sizes itself
	# to whatever space the panel has — 1159x652 in one case — and produced
	# exactly that: a cropped world and no hotbar or health bars.
	#
	# A minimum size makes the window physically unable to enter that state.
	# It does NOT cover the editor's embedded view, which the editor sizes
	# itself and which this cannot reach; running un-embedded is the answer
	# there, and it is the better way to look at the game anyway.
	var minimum := Vector2i(
		int(ProjectSettings.get_setting("display/window/size/viewport_width", 1280)),
		int(ProjectSettings.get_setting("display/window/size/viewport_height", 720)))
	if minimum.x <= 0 or minimum.y <= 0:
		return

	DisplayServer.window_set_min_size(minimum)

	# And grow it if it is already too small, because a minimum applies to what
	# the user drags next, not to the size the window happens to start at.
	var current: Vector2i = DisplayServer.window_get_size()
	if current.x < minimum.x or current.y < minimum.y:
		DisplayServer.window_set_size(Vector2i(
			maxi(current.x, minimum.x), maxi(current.y, minimum.y)))


# =============================================================================
# READING AND WRITING
# =============================================================================

func get_value(key: String) -> Variant:
	if not DEFAULTS.has(key):
		push_error("Settings: no such setting '%s' — add it to DEFAULTS." % key)
		return null
	return _values.get(key, DEFAULTS[key])


func set_value(key: String, value: Variant) -> void:
	if not DEFAULTS.has(key):
		push_error("Settings: no such setting '%s' — add it to DEFAULTS." % key)
		return

	# COERCED TO THE DEFAULT'S TYPE, not stored as handed over. A ConfigFile
	# round-trips 1.0 as a float and 1 as an int, and a slider that happens to
	# land exactly on 1 would otherwise store an int where a float is expected
	# and read back as one on the next launch. The default is the type.
	var typed: Variant = _normalise(key, _coerce(value, DEFAULTS[key]))
	if _values.get(key, null) == typed and not _loading:
		return

	_values[key] = typed
	_apply(key, typed)

	if not _loading:
		save_settings()
		changed.emit(key, typed)


func reset() -> void:
	# Back to DEFAULTS, applied and saved. Every key, not just the ones that
	# have been touched — a file half-written by an older version should come
	# out of this completely current.
	# A phone's own defaults are its defaults (PHONE_DEFAULTS).
	var phone: bool = on_phone()
	for key in DEFAULTS:
		set_value(key, PHONE_DEFAULTS.get(key, DEFAULTS[key]) if phone else DEFAULTS[key])


func _coerce(value: Variant, like: Variant) -> Variant:
	match typeof(like):
		TYPE_BOOL:
			return bool(value)
		TYPE_INT:
			return int(value)
		TYPE_FLOAT:
			return float(value)
		TYPE_STRING:
			return str(value)
		_:
			return value


func _normalise(key: String, typed: Variant) -> Variant:
	# COERCION PINS THE TYPE; THIS PINS THE MEANING. A string is the right type
	# for vsync and still says nothing about whether "true" or "Adaptive" or
	# "banana" is a mode the apply step knows. Each key that has a vocabulary
	# gets one line here, and an unknown value becomes the default rather than
	# something the match statement silently falls through.
	match key:
		"vsync":
			return normalise_vsync(typed)
		"frame_cap":
			return normalise_frame_cap(typed)
		"render_resolution":
			return normalise_choice(typed, RENDER_RESOLUTIONS, "screen")
		"lighting":
			return normalise_choice(typed, LIGHTING_MODES, "full")
		"physics_rate":
			return normalise_choice(typed, PHYSICS_RATES, "smooth")
		"brightness":
			return clampf(float(typed), BRIGHTNESS_MIN, BRIGHTNESS_MAX)
		"projectile_brightness":
			return clampf(float(typed), PROJECTILE_MIN, 1.0)
		"camera_zoom":
			# CLAMPED, NOT REFUSED. options.cfg is a text file a player can
			# edit, and a 40 in it should become the ceiling rather than a
			# camera so far in that the game is four tiles across.
			return clampf(float(typed), CAMERA_ZOOM_MIN, CAMERA_ZOOM_MAX)
		"name_hue":
			# WRAPPED, because the thing it names is a circle. 400 is 40 and
			# -20 is 340; neither is a mistake worth refusing.
			return wrapf(float(typed), 0.0, 360.0)
		"text_size":
			return normalise_text_size(typed)
		"font":
			return normalise_choice(typed, FONT_STYLE_ORDER, "standard")
		"window_mode":
			return normalise_window_mode(typed)
		"screen", "window_x", "window_y":
			# -1 is "none", and nothing below it means anything else.
			return maxi(-1, int(typed))
		"window_width":
			# SHRUNK TO FIT THE SCREEN. See fit_window_side().
			return fit_window_side(int(typed), window_room().x, 0)
		"window_height":
			return fit_window_side(int(typed), window_room().y, 1)
		_:
			return typed


# =============================================================================
# THE FILE
# =============================================================================

func load_settings() -> void:
	_loading = true

	var config := ConfigFile.new()
	var err: int = config.load(path)

	# ERR_FILE_NOT_FOUND IS THE NORMAL CASE, not a failure: it is every first
	# launch. Anything else is a file that exists and could not be read, which
	# is worth a line in the log — the player is about to silently lose their
	# preferences and would otherwise have no idea why.
	if err != OK and err != ERR_FILE_NOT_FOUND:
		push_warning("Settings: could not read %s (error %d) — using defaults." % [path, err])

	for key in DEFAULTS:
		var stored: Variant = stored_value(config, key)
		if key == "window_mode":
			stored = launch_window_mode(stored, OS.has_feature("web"))
		set_value(key, stored)

	# A PHONE'S OWN DEFAULTS, ONCE (PHONE_DEFAULTS): over what the file says
	# the first time this build runs on a phone - an options.cfg from before
	# 0.54.0 holds "screen", written as everybody's default - and never again,
	# so a phone player who sets it back keeps it.
	_phone_steps = phone_steps_stored(config.get_value(PHONE_TUNED_SECTION, PHONE_TUNED_KEY, 0))
	var tuning: Dictionary = phone_changes(on_phone(), _phone_steps)
	for key in tuning:
		set_value(key, tuning[key])
	if on_phone():
		_phone_steps = PHONE_STEPS.size()

	_loading = false

	# Written back once at the end rather than on every key above, so a first
	# launch leaves a complete file and an upgraded one gains the new keys.
	save_settings()


static func stored_value(config: ConfigFile, key: String) -> Variant:
	"""What the file says for `key`, or its default.

	THE OLD `fullscreen` SWITCH is read once as the window mode it meant -
	borderless - and is then gone: save_settings() writes only DEFAULTS' keys.
	Normalised here, because set_value() would first coerce the bool to the
	string "true", which is no mode at all."""
	if key == "window_mode" and not config.has_section_key(SECTION, key) \
			and config.has_section_key(SECTION, "fullscreen"):
		return normalise_window_mode(bool(config.get_value(SECTION, "fullscreen")))
	return config.get_value(SECTION, key, DEFAULTS[key])


func save_settings() -> void:
	var config := ConfigFile.new()
	for key in _values:
		config.set_value(SECTION, key, _values[key])
	if _phone_steps > 0:
		config.set_value(PHONE_TUNED_SECTION, PHONE_TUNED_KEY, _phone_steps)

	var err: int = config.save(path)
	if err != OK:
		push_warning("Settings: could not write %s (error %d)." % [path, err])


# =============================================================================
# APPLYING
# =============================================================================

func _apply(key: String, value: Variant) -> void:
	# DISPATCHED ON THE KEY, one branch each, rather than an apply_all() that
	# reapplies nine things whenever one changes. Setting the window mode has
	# a visible cost — the window flickers — and doing it because the SFX
	# slider moved is the kind of thing that reads as a bug.
	match key:
		"volume_master":
			Audio.set_bus_volume("Master", float(value))
		"volume_music":
			Audio.set_bus_volume("Music", float(value))
		"volume_sfx":
			Audio.set_bus_volume("SFX", float(value))
		"screen":
			_apply_screen()
			if not _loading:
				_write_display_override()
		"window_mode":
			_apply_window_mode()
			if not _loading:
				_write_display_override()
		"window_x", "window_y":
			# Nothing to do to the window - it is already there; this is where
			# the next launch starts. See note_window_place().
			if not _loading:
				_write_display_override()
		"window_width", "window_height":
			_apply_window_size()
		"vsync":
			# ONLY IF IT IS ACTUALLY DIFFERENT. Changing the vsync mode makes
			# the renderer rebuild its swapchain, and doing that once per
			# launch to set it to the value it already had is a real change to
			# how the first frames are presented in exchange for nothing.
			var want_vsync: int = DisplayServer.VSYNC_DISABLED if uncapped else vsync_mode_for(str(value))
			if DisplayServer.window_get_vsync_mode() != want_vsync:
				DisplayServer.window_set_vsync_mode(want_vsync)
		"frame_cap":
			# max_fps IS WRITTEN IN ONE PLACE, _apply_fps_cap(). It used to be
			# written by a once-a-second poll that chose ceil(refresh) - 1 on its own, which
			# is the regression the FRAME PACING section describes. Now the cap
			# is the player's number or nothing - or, in the background, the
			# background limit. fps_cap_for() works out which.
			_apply_fps_cap()
		"background_fps_limit", "battery_saver":
			_apply_fps_cap()
		"brightness":
			_apply_brightness(float(value))
		"projectile_brightness":
			_apply_projectile_brightness(float(value))
		"screen_rest":
			# Switched off while resting, it wakes; either way the clock
			# starts again from now.
			note_input()
		"render_resolution":
			var want_scale: Window.ContentScaleMode = content_scale_mode_for(str(value))
			if get_tree().root.content_scale_mode != want_scale:
				get_tree().root.content_scale_mode = want_scale
				# A different canvas: the sharp zoom with it.
				reapply_camera_zoom.call_deferred()
		"lighting":
			_apply_lighting_everywhere(str(value))
		"physics_rate":
			apply_physics_rate(str(value))
		"camera_zoom":
			_apply_camera_zoom_everywhere(float(value))
		"sharp_pixels":
			reapply_camera_zoom()
		"name_hue":
			# Nothing pushed anywhere. player.gd listens on `changed` and
			# repaints its own plate - the colour belongs to the character,
			# not to a list this autoload would have to keep.
			pass
		"text_size":
			_apply_text_everywhere()
		"font":
			_apply_font_style(str(value))
		"damage_numbers":
			# Read where the labels are spawned rather than pushed anywhere —
			# see player.gd and baseenemy.gd. Nothing to apply.
			pass
		"chat_filter":
			# The chat window listens on `changed` and redraws its log.
			pass
		"aim_rings", "range_circles", "others_attacks":
			# Read by the rings themselves each frame (player.gd,
			# threatring.gd, warrior.gd). Nothing to apply.
			pass


func _apply_window_mode() -> void:
	# THREE MODES NOW (0.7.6) - see MONITORS AND WINDOW MODES.
	#
	#   windowed     a window, at the stored size
	#   borderless   WINDOW_MODE_FULLSCREEN: no decorations, the size of the
	#                screen, still composited by the desktop like any window.
	#                What the old "Fullscreen" switch did; it alt-tabs at once.
	#   exclusive    WINDOW_MODE_EXCLUSIVE_FULLSCREEN: the game takes that one
	#                screen over and presents to it directly, so V-Sync is that
	#                screen's own. Godot's stutter guide recommends it on
	#                Windows.
	#
	# Exclusive was tried here once, alone, on the theory that it would settle
	# the tearing band in FRAME PACING; it did not, and was dropped. That was a
	# driver ignoring V-Sync. A window on a 60 Hz screen paced by a 180 Hz one
	# is a different problem, and this is what it wants.
	#
	# A BROWSER HAS ONE FULLSCREEN, so exclusive is borderless there.
	var mode_name: String = str(get_value("window_mode"))
	var want_mode: int = window_mode_for(mode_name)
	if OS.has_feature("web") and want_mode == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN:
		want_mode = DisplayServer.WINDOW_MODE_FULLSCREEN

	# NOTHING HAPPENS IF THE WINDOW IS ALREADY LIKE THIS — see the note in
	# _apply_window_size() for why that matters more than it looks.
	var now: int = DisplayServer.window_get_mode()
	if now != want_mode:
		# FROM ONE FULLSCREEN TO THE OTHER BY WAY OF A WINDOW: each is a
		# different kind of window to the driver, and a straight swap is two
		# transitions asked for at once.
		if now != DisplayServer.WINDOW_MODE_WINDOWED and want_mode != DisplayServer.WINDOW_MODE_WINDOWED:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		DisplayServer.window_set_mode(want_mode)

	# The stored size is reapplied on the way OUT of fullscreen, because
	# leaving fullscreen restores whatever size the window had before it — not
	# necessarily the one the player chose.
	if mode_name == "windowed":
		_apply_window_size()


func _apply_window_size() -> void:
	# IGNORED WHILE FULLSCREEN, and not stored any differently. A player who
	# picks 1600x900 while fullscreen has expressed a preference about their
	# window; it takes effect when there is a window again.
	if str(get_value("window_mode")) != "windowed":
		return

	var size := Vector2i(int(get_value("window_width")), int(get_value("window_height")))
	if size.x <= 0 or size.y <= 0:
		return

	# THE WINDOW IS LEFT ALONE WHEN IT IS ALREADY THE RIGHT SIZE, and on a
	# default launch it always is — the default here is 1280x720, which is the
	# project's own viewport, which is the size Godot just made the window.
	#
	# This matters more than a saved resize call. Before this autoload existed,
	# a launch created the window once and never touched it again. With it, every
	# launch resized and repositioned the window a frame or two in, whether or
	# not anything differed. On Windows that is enough to change how the window
	# is presented — moving it between the compositor's composed and direct
	# paths — which is invisible in a screen recording, because a recorder
	# captures the frames the game submits rather than what the desktop does
	# with them afterwards.
	#
	# So: apply a preference when it IS one, and otherwise leave startup exactly
	# as it was before this file existed.
	if DisplayServer.window_get_size() == size:
		return

	DisplayServer.window_set_size(size)

	# CENTRED AFTER A RESIZE, because Godot grows the window from its top-left
	# corner. Going from 1280x720 to 2560x1440 on a 1080p screen otherwise puts
	# most of the window, and the whole HUD, off the bottom right of the
	# display with no way to drag it back.
	var screen: int = DisplayServer.window_get_current_screen()
	var usable: Rect2i = DisplayServer.screen_get_usable_rect(screen)

	# INTEGER DIVISION IS THE ANSWER HERE, not a rounding accident. Everything
	# on this line is a Vector2i — window_set_position() takes whole pixels,
	# and there is no such thing as half a pixel of window origin. An odd
	# leftover puts the window one pixel left of centre, which is the correct
	# amount of wrong.
	@warning_ignore("integer_division")
	DisplayServer.window_set_position(
		usable.position + (usable.size - size) / 2)
