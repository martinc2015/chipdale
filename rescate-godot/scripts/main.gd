# Rescate en el Bosque - Godot port.
# Frames are painted into a low-resolution Image and displayed with nearest-neighbour scaling.
# The web framebuffer grows to fit the browser around the original 384x224 composition.
extends Node2D

const W := 384
const H := 224
const PHONE_PLAY_SIZE := Vector2i(224, 184)
const PHONE_GROUND_PADDING := 40
const TILE := 16
const GRAVITY := 1500.0
const MAX_FALL := 620.0
const DT := 1.0 / 60.0
const BOSS_BURST_GAP := 0.28
const ROBOT_NUT_FAN := [Vector2(166, -112), Vector2(148, -190), Vector2(130, -268)]
const ROBOT_NUT_RANGE_SCALE := 1.25
const ROBOT_FAN_RECOVERY := 1.36
const YETI_SNOW_FAN := [Vector2(82, -226), Vector2(124, -247), Vector2(165, -269), Vector2(208, -291)]
const YETI_SNOW_WINDUP := 0.78
const YETI_SNOW_RECOVERY := 1.15
const CROW_CHASE_SPEED := 92.0
const CROW_CHASE_ANGRY_SPEED := 102.0
const CROW_CHASE_REST := 0.48
const EXIT_SEQUENCE := 1.5
const EXIT_OPEN_TIME := 0.36
const EXIT_ENTER_END := 1.12
const METEOR_WARNING := 0.9
const METEOR_FALL := 0.36
const METEOR_FLASH := 0.24
const METEOR_RADIUS := 14.0
const METEOR_MIN_BREAK := 1.4
const SAVE_PATH := "user://save.json"
var save_path := SAVE_PATH   # tests point this at their own file so they never touch the player's save

# ------------------------------------------------------------------ entities
class Body:
	var x := 0.0
	var y := 0.0
	var w := 16
	var h := 16
	var vx := 0.0
	var vy := 0.0
	var dead := false
	var on_ground := false
	var on_wall := false
	var prev_y := 0.0
	var fell_out := false
	var hit_hazard := false
	var bx := 0
	var by := 0
	var bw := 16
	var bh := 16
	func box() -> Rect2:
		return Rect2(x + bx, y + by, bw, bh)

class Player extends Body:
	var idx := 0
	var skin := "hero"
	var dir := 1
	var speed := 130.0
	var jump_vel := -425.0
	var lives := 5
	var max_lives := 5
	var attempts := 5 # Full deaths remaining, independent of the hearts above.
	var score := 0
	var nuts := 0
	var invuln := 0.0
	var carrying = null
	var anim_t := 0.0
	var dead_timer := 0.0
	var safe_x := 0.0
	var safe_y := 0.0
	var ground_t := 0.0
	var throw_cd := 0.0
	var throw_anim := 0.0
	var crouching := false
	var hiding := false
	var coyote := 0.0
	var jump_buffer := 0.0
	var jump_cut := false
	var combo := 0
	var out := false
	var dust_t := 0.0
	var drop_row := -1
	var drop_moving := {}
	func _init(px: float, py: float, i: int) -> void:
		x = px; y = py; idx = i; skin = "hero" if i == 0 else "hero2"
		w = 12; h = 15; bx = 2; by = 1; bw = 12; bh = 15
		safe_x = px; safe_y = py

class Crate extends Body:
	var carried := false
	var thrown := false
	var age := 0.0
	var owner = null
	func _init(px: float, py: float) -> void:
		x = px; y = py; w = 14; h = 14; bx = 1; by = 1; bw = 14; bh = 14

class Enemy extends Body:
	var type := "slime"
	var dir := -1
	var speed := 28.0
	var alive := true
	var anim_t := 0.0
	var stun := 0.0
	var base_y := 0.0
	var phase := 0.0
	var pop_t := 0.0
	var hidden := false
	var jump_t := 1.2
	func _init(px: float, py: float, t: String) -> void:
		x = px; y = py; type = t; base_y = py; w = 14; h = 14
		phase = randf() * TAU
		speed = 55.0 if t == "beetle" else (0.0 if t == "mole" else 28.0)
		if t == "bat":
			h = 12; speed = 40.0
		if t == "mole":
			pop_t = randi_range(1, 2)
		if t == "jumper":
			speed = 22.0
		bx = 1; by = 1; bw = w - 2; bh = h - 1

class Boss extends Body:
	var name := "Jefe"
	var kind := "generic"
	var dir := -1
	var hp := 10
	var max_hp := 10
	var alive := true
	var anim_t := 0.0
	var state := "idle"
	var state_t := 1.0
	var invuln := 0.0
	var angry := false
	var phases := 1
	var phase := 1
	var shots_per_burst := 1
	var shots_left := 0
	var crate_timer := 0.0
	var home_x := 0.0
	var home_y := 0.0
	func _init(px: float, py: float) -> void:
		x = px; y = py; w = 28; h = 30; bx = 2; by = 2; bw = 24; bh = 28

class Item:
	static var visual_rng := RandomNumberGenerator.new()
	var x := 0.0
	var y := 0.0
	var type := "nut"
	var dead := false
	var base_y := 0.0
	var drop_to_y := -1.0
	var pickup_ready := true
	var landing_checked := false
	var t := 0.0
	var power := -620.0
	var squash := 0.0
	func _init(px: float, py: float, tp: String) -> void:
		x = px; y = py; type = tp; base_y = py; t = visual_rng.randf() * TAU
	func box() -> Rect2:
		if type == "spring":
			return Rect2(x + 1, y + 6, 14, 10)
		return Rect2(x, y, 12, 12)

class Meteor:
	var due := 0.0
	var queued: Array[float] = []
	var phase := "waiting"
	var remaining := 0.0
	var sites := PackedVector2Array()
	var target := Vector2.ZERO
	var previous_target := Vector2.INF
	var from_y := 0.0
	var y := 0.0
	var touched := {}

class Game:
	var index := 0
	var level := {}
	var players: Array = []
	var enemies: Array = []
	var crates: Array = []
	var items: Array = []
	var particles: Array = []
	var texts: Array = []
	var platforms: Array = []
	var projectiles: Array = []
	var meteor: Meteor = null
	var cam_x := 0.0
	var cam_y := 0.0
	var shake := 0.0
	var time := 0.0
	var completed := false
	var complete_timer := 0.0
	var exiting_player: Player = null
	var exit_from := Vector2.ZERO
	var boss = null
	var boss_active := false
	var exit = null
	var pending_exit = null
	var gate_tx := -1
	var gate_open := false
	var gate_msg_cd := 0.0
	var hit_stop := 0.0
	var tiles = null   # TileArt draw lists, built on the first frame

# ------------------------------------------------------------------ state
var fb: Image
var tex: ImageTexture
var view: Sprite2D
var frame_width := W
var frame_height := H
var layout_offset := Vector2i.ZERO
var pause_dither: Image
var S := {}
var T := {}
var synth: Synth

var state := "menu"   # menu, levelselect, intro, playing, paused, gameover, victory
var game: Game = null
var level_index := 0
var unlocked := 1
const WEB_PROGRESS_KEY := "chipdale.highestUnlockedLevel.v1"
var num_players := 1
var menu_sel := 0
var title_menu_hit := Rect2()
var title_controls_hit := Rect2()
var title_options_top := 0.0
var controls_back_hit := Rect2()
var level_pointer_cards: Array[Rect2] = []
var intro_t := 0.0
# story scenes: a list of panels shown with typed text; story_done runs when they end
var story_enabled := true
var story: Array = []
var story_i := 0
var story_chars := 0.0
var story_t := 0.0
var story_done: Callable
var seen_boss := {}
var danger_t := 0.0
var end_t := 0.0
var msg_text := ""
var msg_t := 0.0
var clock := 0.0
var fxr := RandomNumberGenerator.new()   # effects only: keeps gameplay randomness untouched
var meteor_rng := RandomNumberGenerator.new()
var manual := false    # tests drive the loop themselves

var keys := {}
var just := {}
var web_touch_enabled := false
var web_phone_view := false
var menu_text_cache: Dictionary = {}
var build_version := ""
var build_published := ""
var build_author := ""
var phone_view_active := false
var web_touch_callback: JavaScriptObject
var render_pending := false
var title_background: Image
var title_background_frame := -1
var mobile_backdrop: Image
var mobile_backdrop_theme := ""

const WEB_TOUCH_KEYS := {
	"left": "TouchLeft", "right": "TouchRight", "up": "TouchUp", "down": "TouchDown",
	"jump": "TouchJump", "box": "TouchBox",
}

# Physical keys (Godot keycodes) and gamepad virtual keys.
var CONTROLS_1P := {
	"left": [KEY_LEFT, KEY_A, "TouchLeft", "Pad0Left"], "right": [KEY_RIGHT, KEY_D, "TouchRight", "Pad0Right"],
	"up": [KEY_UP, KEY_W, "TouchUp", "Pad0Up"], "down": [KEY_DOWN, KEY_S, "TouchDown", "Pad0Down"],
	"jump": [KEY_Z, KEY_SPACE, KEY_K, KEY_UP, KEY_0, KEY_KP_0, KEY_ENTER, KEY_KP_ENTER, "TouchJump", "Pad0Jump"], "act": [KEY_X, KEY_1, KEY_KP_1, KEY_PERIOD, KEY_KP_PERIOD, KEY_J, KEY_L, "TouchBox", "Pad0Act"],
}
var CONTROLS_2P := [
	{"left": [KEY_A, "TouchLeft", "Pad0Left"], "right": [KEY_D, "TouchRight", "Pad0Right"], "up": [KEY_W, "TouchUp", "Pad0Up"], "down": [KEY_S, "TouchDown", "Pad0Down"],
	 "jump": [KEY_F, KEY_0, KEY_ENTER, "TouchJump", "Pad0Jump"], "act": [KEY_G, KEY_1, KEY_KP_1, KEY_PERIOD, KEY_KP_PERIOD, "TouchBox", "Pad0Act"]},
	{"left": [KEY_LEFT, "Pad1Left"], "right": [KEY_RIGHT, "Pad1Right"], "up": [KEY_UP, "Pad1Up"], "down": [KEY_DOWN, "Pad1Down"],
	 "jump": [KEY_K, KEY_UP, KEY_KP_0, KEY_KP_ENTER, "Pad1Jump"], "act": [KEY_L, "Pad1Act"]},
]
const MENU_UP := [KEY_UP, KEY_W, "TouchUp", "Pad0Up", "Pad1Up"]
const MENU_DOWN := [KEY_DOWN, KEY_S, "TouchDown", "Pad0Down", "Pad1Down"]
const MENU_LEFT := [KEY_LEFT, KEY_A, "TouchLeft", "Pad0Left", "Pad1Left"]
const MENU_RIGHT := [KEY_RIGHT, KEY_D, "TouchRight", "Pad0Right", "Pad1Right"]
const MENU_OK := [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_Z, KEY_F, KEY_K, "TouchJump", "Pad0Jump", "Pad1Jump"]
const MENU_BACK := [KEY_ESCAPE, KEY_X, KEY_BACKSPACE, "TouchBox", "Pad0Act", "Pad1Act"]

const BOSS_SPECS := {
	"mole": {"name": "Topo Gruñón", "hp": 5, "phase": 1},
	"lizard": {"name": "Dino del Callejón", "hp": 6, "phase": 1, "shots": 2},
	"robot": {"name": "Robot Saltarín", "hp": 6, "phase": 1},
	"crow": {"name": "Cuervo Ladrón", "hp": 7, "phase": 1},
	"rat": {"name": "Rata de Tubería", "hp": 7, "phase": 1},
	"caldera": {"name": "Guardián de la Caldera", "hp": 8, "phase": 1},
	"yeti": {"name": "Yeti de Nieve", "hp": 8, "phase": 1},
	"clock": {"name": "Autómata Guardián", "hp": 9, "phase": 1},
	"mad": {"name": "Científico Loco", "hp": 7, "phase": 1},
	"baron": {"name": "Barón Mapache", "hp": 8, "phase": 2},
}
const BARON_CRIMSON_HP := 8
const BARON_GRAY_RANGE_SCALE := 1.15
const BARON_CRIMSON_WINDUP := 0.65
const BARON_TRANSFORM_TIME := 3.0
const BARON_REVEAL_PROGRESS := 0.58
const VOLCANO_FIRE_FAN := [
	Vector2(-210, -245), Vector2(-115, -330), Vector2(0, -385),
	Vector2(115, -330), Vector2(210, -245),
]
const VOLCANO_ATTACK_RATE := 1.3
const VOLCANO_FIRE_WINDUP := 0.90 / VOLCANO_ATTACK_RATE
const VOLCANO_FIRE_RECOVERY := 1.35 / VOLCANO_ATTACK_RATE
const LAB_ORB_FAN := [
	Vector2(-245, -168), Vector2(-145, -285), Vector2(-55, -345),
	Vector2(55, -345), Vector2(145, -285), Vector2(245, -168),
]
const LAB_ORB_WINDUP := 0.44
const LAB_ORB_RECOVERY := 0.68

func _ready() -> void:
	# Pointer input is limited to menu actions; gameplay keeps its existing controls.
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Input.joy_connection_changed.connect(on_joy_connection_changed)
	fxr.randomize()
	meteor_rng.randomize()
	# desktop always runs fullscreen; the web build keeps its own canvas sizing
	if not OS.has_feature("web"):
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	else:
		get_window().content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	menu_sel = 0
	# set on the OS window directly (Window.title adds " (DEBUG)" when run with the Godot binary),
	# after the root window has applied its own title
	_fix_title.call_deferred()
	get_tree().create_timer(0.5).timeout.connect(_fix_title)
	fb = Image.create_empty(W, H, false, Image.FORMAT_RGBA8)
	tex = ImageTexture.create_from_image(fb)
	view = Sprite2D.new()
	view.centered = false
	view.texture = tex
	view.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(view)
	pause_dither = Art.make_pause_dither(W, H)
	var browser: JavaScriptObject
	if OS.has_feature("web"):
		browser = JavaScriptBridge.get_interface("window")
		var stamped_version = browser.chipdaleBuildVersion
		if stamped_version is String:
			build_version = stamped_version
		var published = browser.chipdalePublishedText
		if published is String:
			build_published = published
		var author = browser.chipdaleCommitLogin
		if author is String:
			build_author = author
		web_touch_enabled = browser.chipdaleTouchEnabled == true
		web_phone_view = browser.chipdalePhoneView == true
		phone_view_active = web_phone_view
		get_window().size_changed.connect(resize_web_frame)
		resize_web_frame()
	S = Art.build_sprites()
	T = Art.build_tiles()
	synth = Synth.new()
	synth.use_baked_music = OS.has_feature("web")
	add_child(synth)
	load_save()
	load_web_progress()
	save_web_progress(unlocked) # Migrate valid progress from the existing web save.
	synth.play_music("menu")
	if browser != null:
		web_touch_callback = JavaScriptBridge.create_callback(_on_web_touch)
		browser.chipdaleTouchInput = web_touch_callback

func _on_web_touch(args: Array) -> void:
	var control: String = args[0]
	var down: bool = args[1]
	if control == "mode":
		web_touch_enabled = down
		return
	if control == "phone":
		web_phone_view = down
		return
	if control == "audio":
		synth.unlock_music()
		return
	if down and state == "menu":
		synth.unlock_music("menu")
	if control == "pause":
		if down:
			if state == "story":
				end_story()
			elif state in ["playing", "paused"]:
				toggle_pause()
		return
	if WEB_TOUCH_KEYS.has(control):
		set_key(WEB_TOUCH_KEYS[control], down)

func resize_web_frame() -> void:
	var size := Vector2(get_window().size)
	var base_size := PHONE_PLAY_SIZE if phone_view_active else Vector2i(W, H)
	var zoom := minf(size.x / base_size.x, size.y / base_size.y)
	if zoom <= 0.0:
		return
	view.scale = Vector2(zoom, zoom)
	var dimensions := Vector2i((size / zoom).ceil()).max(base_size)
	if dimensions == fb.get_size():
		return
	frame_width = dimensions.x
	frame_height = dimensions.y
	layout_offset = (dimensions - Vector2i(W, H)) / 2
	fb = Image.create_empty(frame_width, frame_height, false, Image.FORMAT_RGBA8)
	tex.set_image(fb)
	pause_dither = Art.make_pause_dither(frame_width, frame_height)
	if phone_view_active and game != null:
		update_camera(game, 1.0)

func _fix_title() -> void:
	DisplayServer.window_set_title("Rescate en el Bosque")

# ------------------------------------------------------------------ input
func _input(event: InputEvent) -> void:
	if event is InputEventKey and not event.echo:
		# browsers do not always fill in the physical code: fall back to the key code
		var code: int = event.physical_keycode
		if code == 0:
			code = event.keycode
		set_key(code, event.pressed)
		if event.keycode != 0 and event.keycode != code:
			set_key(event.keycode, event.pressed)
		if event.pressed:
			if code == KEY_M:
				toggle_mute()
			if (code == KEY_ESCAPE or code == KEY_P) and (state == "playing" or state == "paused"):
				toggle_pause()
				just[code] = false
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var pointer := view.to_local(event.position)
		var title_row := title_pointer_row(pointer) if state == "menu" and not web_touch_enabled else -1
		if title_row in [0, 1, 2]:
			synth.unlock_music("menu")
			menu_sel = title_row
			synth.play("select")
			menu_activate()
			get_viewport().set_input_as_handled()
		elif state == "menu" and title_controls_hit.has_point(pointer):
			synth.unlock_music("menu")
			synth.play("select")
			open_controls()
			get_viewport().set_input_as_handled()
		elif state == "levelselect" and not web_touch_enabled:
			for i in level_pointer_cards.size():
				if level_pointer_cards[i].has_point(pointer):
					menu_sel = i
					activate_selected_level()
					get_viewport().set_input_as_handled()
					break
		elif state == "controls" and controls_back_hit.has_point(pointer):
			close_controls()
			get_viewport().set_input_as_handled()
		elif state == "menu" and not title_menu_hit.has_point(pointer):
			# A click outside the menu still unlocks music without selecting an action.
			synth.unlock_music("menu")

func set_key(code, down: bool) -> void:
	if down and not keys.get(code, false):
		just[code] = true
	keys[code] = down

func held(list: Array) -> bool:
	for c in list:
		if keys.get(c, false):
			return true
	return false

func pressed(list: Array) -> bool:
	var v := false
	for c in list:
		if just.get(c, false):
			just[c] = false
			v = true
	return v

func read_input(ctrl: Dictionary) -> Dictionary:
	var up := held(ctrl["up"])
	var act := pressed(ctrl["act"])
	var arrow_jump: bool = ctrl["jump"].has(KEY_UP) and pressed([KEY_UP])
	var other_jump := pressed(ctrl["jump"])
	return {
		"left": held(ctrl["left"]), "right": held(ctrl["right"]), "up": up, "down": held(ctrl["down"]),
		"jump_held": held(ctrl["jump"]), "jump": other_jump, "arrow_jump": arrow_jump, "act": act,
		"drop": pressed(ctrl["down"]),
	}

const PAD_BUTTONS := ["Left", "Right", "Up", "Down", "Jump", "Act"]
var pad_start_prev := [false, false]
var pad_devices := [-1, -1]

func clear_pad_slot(slot: int) -> void:
	var prefix := "Pad%d" % slot
	for button in PAD_BUTTONS:
		var key: String = prefix + button
		keys.erase(key)
		just.erase(key)
	pad_start_prev[slot] = false
	pad_devices[slot] = -1

func on_joy_connection_changed(device: int, connected: bool) -> void:
	if not connected:
		var slot := pad_devices.find(device)
		if slot >= 0:
			clear_pad_slot(slot)

func poll_gamepads() -> void:
	var pads := Input.get_connected_joypads()
	var previous_devices := pad_devices.duplicate()
	for slot in pad_devices.size():
		var d: int = pads[slot] if slot < pads.size() else -1
		if d < 0 or pad_devices[slot] != d:
			clear_pad_slot(slot)
		if d < 0:
			continue
		pad_devices[slot] = d
		var pre := "Pad%d" % slot
		var ax := Input.get_joy_axis(d, JOY_AXIS_LEFT_X)
		var ay := Input.get_joy_axis(d, JOY_AXIS_LEFT_Y)
		set_key(pre + "Left", Input.is_joy_button_pressed(d, JOY_BUTTON_DPAD_LEFT) or ax < -0.4)
		set_key(pre + "Right", Input.is_joy_button_pressed(d, JOY_BUTTON_DPAD_RIGHT) or ax > 0.4)
		set_key(pre + "Up", Input.is_joy_button_pressed(d, JOY_BUTTON_DPAD_UP) or ay < -0.5)
		set_key(pre + "Down", Input.is_joy_button_pressed(d, JOY_BUTTON_DPAD_DOWN) or ay > 0.5)
		set_key(pre + "Jump", Input.is_joy_button_pressed(d, JOY_BUTTON_A))
		set_key(pre + "Act", Input.is_joy_button_pressed(d, JOY_BUTTON_B) or Input.is_joy_button_pressed(d, JOY_BUTTON_X))
		var st := Input.is_joy_button_pressed(d, JOY_BUTTON_START)
		var reassigned: bool = previous_devices.has(d) and previous_devices[slot] != d
		if st and not pad_start_prev[slot] and not reassigned and (state == "playing" or state == "paused"):
			toggle_pause()
		elif st and not pad_start_prev[slot] and not reassigned and state == "story":
			end_story()
		pad_start_prev[slot] = st

# ------------------------------------------------------------------ main loop
func _physics_process(_delta: float) -> void:
	if manual:
		return
	poll_gamepads()
	poll_keyboard()
	tick(not web_touch_enabled)
	if web_touch_enabled:
		render_pending = true

func _process(_delta: float) -> void:
	# When physics catches up on a slow phone, only draw the newest completed step.
	if render_pending:
		render_pending = false
		render()

# Keyboard state is also polled every step, so a key that is held always counts as held
# even if the browser delivered its event in an unusual way.
var polled_keys: Array = []
func poll_keyboard() -> void:
	if polled_keys.is_empty():
		var all := {}
		for list in CONTROLS_1P.values() + CONTROLS_2P[0].values() + CONTROLS_2P[1].values() + [MENU_OK, MENU_BACK, MENU_UP, MENU_DOWN, MENU_LEFT, MENU_RIGHT]:
			for k in list:
				if k is int:
					all[k] = true
		polled_keys = all.keys()
	for k in polled_keys:
		var down := Input.is_physical_key_pressed(k) or Input.is_key_pressed(k)
		if down != keys.get(k, false):
			set_key(k, down)

# Fixed simulation step. Tests can also render synchronously after each step.
func tick(draw_frame := true) -> void:
	clock += DT
	if msg_t > 0:
		msg_t -= DT
	match state:
		"menu": update_menu()
		"controls": update_controls()
		"levelselect": update_level_select()
		"story": update_story()
		"intro":
			intro_t -= DT
			if intro_t <= 0:
				state = "playing"
				synth.play_music(game.level["music"])
		"playing": update_game(game, DT)
		"paused": update_pause_menu()
		"gameover", "victory": update_end_menu()
	if draw_frame:
		render()
	just.clear()

# ------------------------------------------------------------------ level loading
func tile_at(lvl: Dictionary, tx: int, ty: int) -> String:
	if tx < 0 or tx >= lvl["width"]:
		return "."
	if ty < 0 or ty >= lvl["height"]:
		# A closed gate still blocks players who jump above the map.
		return "!" if lvl["map"][0][tx] == "!" else "."
	return lvl["map"][ty][tx]

func is_solid(ch: String) -> bool:
	return ch == "#" or ch == "=" or ch == "!"   # "!" is the boss gate: solid until the guardian falls

func set_tile(lvl: Dictionary, x: int, y: int, ch: String) -> void:
	var row: String = lvl["map"][y]
	lvl["map"][y] = row.substr(0, x) + ch + row.substr(x + 1)

func load_level(index: int) -> Game:
	var def: Dictionary = GameData.LEVELS[index]
	var g := Game.new()
	g.index = index
	var rows: Array = []
	for r in def["map"]:
		rows.append(r)
	g.level = {"id": def["id"], "map": rows, "width": rows[0].length(), "height": rows.size(), "theme": def["theme"],
		"hint": def["hint"], "music": def["music"], "gate": int(def.get("gate", 0)), "index": index}
	var lvl: Dictionary = g.level
	var spawn := Vector2(32, 32)
	var found := false
	for y in lvl["height"]:
		for x in lvl["width"]:
			var ch := tile_at(lvl, x, y)
			var px: int = x * TILE
			var py: int = y * TILE
			match ch:
				"N": g.items.append(Item.new(px + 2, py + 2, "nut")); set_tile(lvl, x, y, ".")
				"G": g.items.append(Item.new(px + 2, py + 2, "gem")); set_tile(lvl, x, y, ".")
				"H": g.items.append(Item.new(px + 2, py + 2, "heart")); set_tile(lvl, x, y, ".")
				"C": g.crates.append(Crate.new(px + 1, py + 2)); set_tile(lvl, x, y, ".")
				"E": g.enemies.append(Enemy.new(px, py, "slime")); set_tile(lvl, x, y, ".")
				"B": g.enemies.append(Enemy.new(px, py, "beetle")); set_tile(lvl, x, y, ".")
				"A": g.enemies.append(Enemy.new(px, py, "bat")); set_tile(lvl, x, y, ".")
				"M": g.enemies.append(Enemy.new(px, py, "mole")); set_tile(lvl, x, y, ".")
				"J": g.enemies.append(Enemy.new(px, py, "jumper")); set_tile(lvl, x, y, ".")
				"X", "F": set_tile(lvl, x, y, ".")
				"L": g.platforms.append(make_platform(px, py, "h", 64, 35)); set_tile(lvl, x, y, ".")
				"V": g.platforms.append(make_platform(px, py, "v", 64, 35)); set_tile(lvl, x, y, ".")
				"T":
					var sp := Item.new(px, py, "spring")
					g.items.append(sp); set_tile(lvl, x, y, ".")
				"@", "Q":
					if not found:
						spawn = Vector2(px, py - 8); found = true
					set_tile(lvl, x, y, ".")
	if not found:
		for x in range(1, lvl["width"]):
			for y in lvl["height"] - 1:
				if tile_at(lvl, x, y) == "." and is_solid(tile_at(lvl, x, y + 1)):
					spawn = Vector2(x * TILE, y * TILE - 16); found = true
					break
			if found:
				break
	enrich_level(g)
	for i in num_players:
		var p := Player.new(spawn.x + i * 18, spawn.y, i)
		g.players.append(p)
	var windows: Array = def.get("meteor_windows", [])
	if not windows.is_empty():
		g.meteor = Meteor.new()
		var first: Vector2 = windows[0]
		g.meteor.due = meteor_rng.randf_range(first.x, first.y)
		for i in range(1, windows.size()):
			var later: Vector2 = windows[i]
			g.meteor.queued.append(meteor_rng.randf_range(later.x, later.y))
		g.meteor.sites = meteor_sites(lvl)
	return g

func make_platform(x: float, y: float, axis: String, rng: float, spd: float) -> Dictionary:
	return {"x": x, "y": y, "w": 48, "h": 10, "axis": axis, "dir": 1, "speed": spd, "base_x": x, "base_y": y, "range": rng, "prev_x": x, "prev_y": y}

func enrich_level(g: Game) -> void:
	var lvl: Dictionary = g.level
	var th: String = lvl["theme"]
	var plats := []
	if th == "mountain":
		plats = [[28, 9, "h", 48, 30], [78, 8, "v", 40, 28], [128, 7, "h", 56, 35], [168, 8, "v", 48, 30]]
		for e in [[40, 5], [95, 4], [150, 5]]:
			g.enemies.append(Enemy.new(e[0] * TILE, e[1] * TILE, "bat"))
		g.items.append(Item.new(29 * TILE + 2, 7 * TILE, "gem")); g.items.append(Item.new(79 * TILE + 2, 6 * TILE, "gem"))
	elif th == "factory" and lvl["id"] != "sewer":
		plats = [[35, 9, "h", 64, 45], [85, 8, "v", 40, 35], [140, 8, "h", 72, 50]]
		for e in [50, 110, 160]:
			g.enemies.append(Enemy.new(e * TILE, 10 * TILE, "beetle"))
		g.items.append(Item.new(36 * TILE + 2, 7 * TILE, "gem")); g.items.append(Item.new(141 * TILE + 2, 6 * TILE, "gem"))
	elif th == "forest":
		g.enemies.append(Enemy.new(55 * TILE, 10 * TILE, "slime")); g.enemies.append(Enemy.new(120 * TILE, 10 * TILE, "beetle"))
		g.enemies.append(Enemy.new(150 * TILE, 10 * TILE, "slime"))
		g.items.append(Item.new(60 * TILE + 2, 5 * TILE, "gem")); g.items.append(Item.new(140 * TILE + 2, 6 * TILE, "gem"))
	elif th == "fortress":
		plats = [[45, 8, "h", 64, 45], [95, 7, "v", 48, 35], [145, 8, "h", 56, 45]]
		for e in [[35, "beetle"], [70, "jumper"], [110, "beetle"], [130, "jumper"]]:
			g.enemies.append(Enemy.new(e[0] * TILE, 10 * TILE, e[1]))
		g.enemies.append(Enemy.new(160 * TILE, 6 * TILE, "bat"))
	for p in plats:
		g.platforms.append(make_platform(p[0] * TILE, p[1] * TILE, p[2], p[3], p[4]))

	# a boss on every level (the last one transforms once)
	var spec: Dictionary = BOSS_SPECS[GameData.LEVELS[g.index]["boss"]]
	var bxp: float = (lvl["width"] - 22) * TILE
	# stand on the highest ground under any of the columns the boss covers
	var byp := 6.0 * TILE
	var top := 999
	for tx in range(int(bxp / TILE), int((bxp + 30) / TILE) + 1):
		var gr := ground_row(lvl, tx)
		if gr >= 0:
			top = min(top, gr)
	if top < 999:
		byp = top * TILE - 32
	var b := Boss.new(bxp, byp)
	b.home_x = bxp; b.home_y = byp
	b.name = spec["name"]; b.kind = GameData.LEVELS[g.index]["boss"]; b.hp = spec["hp"]; b.max_hp = spec["hp"]; b.phases = spec["phase"]
	b.shots_per_burst = spec.get("shots", 1)
	g.boss = b
	for c in [[6, 9], [10, 9], [14, 9], [4, 7], [20, 9]]:
		g.crates.append(Crate.new(bxp - c[0] * TILE, c[1] * TILE))
	if spec["phase"] >= 2:
		g.crates.append(Crate.new(bxp - 18 * TILE, 7 * TILE))

	# exit door, snapped to the floor so it is always reachable
	# Se guarda como pendiente y solo aparece al derrotar al jefe,
	# para evitar que el jugador quede atrapado en la plataforma final.
	var ex_x: int = lvl["width"] - 6
	var ex_y := 10 * TILE - 32
	for d in 12:
		var tx := ex_x - d
		var f0 := floor_top(lvl, tx)
		if f0 > 0 and f0 == floor_top(lvl, tx + 1):
			ex_x = tx; ex_y = f0 * TILE - 32
			break
	g.pending_exit = {"x": ex_x * TILE, "y": ex_y, "w": 24, "h": 32, "locked": false, "tx": ex_x, "ty": int(ex_y / TILE)}
	# Boss gate: a solid wall before the exit that only opens when the guardian falls.
	# The offset comes from the level data so other maps can adopt it later.
	var gate_back: int = int(g.level.get("gate", 0))
	if gate_back > 0:
		g.gate_tx = ex_x - gate_back
		for ty in lvl["height"]:
			if not is_solid(tile_at(lvl, g.gate_tx, ty)):
				set_tile(lvl, g.gate_tx, ty, "!")
	add_high_routes(g)
	g.items.append(Item.new(80 * TILE + 2, 6 * TILE, "heart"))
	g.items.append(Item.new(min((lvl["width"] - 30) * TILE, 150 * TILE) + 2, 5 * TILE, "heart"))

func floor_top(lvl: Dictionary, tx: int) -> int:
	var ty: int = lvl["height"] - 1
	if not is_solid(tile_at(lvl, tx, ty)):
		return -1
	# the boss gate is solid but not ground: look through it
	while ty > 0 and is_solid(tile_at(lvl, tx, ty - 1)) and tile_at(lvl, tx, ty - 1) != "!":
		ty -= 1
	return ty

func ground_row(lvl: Dictionary, tx: int) -> int:
	for ty in lvl["height"]:
		if is_solid(tile_at(lvl, tx, ty)):
			return ty
	return -1

# Optional upper route: a spring launches you to a long high path with nuts and a gem.
# Optional routes are chapter-specific: urban levels, Lab and Sewer author their own rewards.
func add_high_routes(g: Game) -> void:
	var lvl: Dictionary = g.level
	var id: String = lvl["id"]
	if id not in ["garden", "workshop", "mountain", "fortress"]:
		return
	for route in 2:
		var x0 := int(lvl["width"] * (0.27 if route == 0 else 0.57))
		var gy := -1
		for tries in 16:
			var floor := ground_row(lvl, x0)
			if floor > 4 and floor == ground_row(lvl, x0 + 1) and tile_at(lvl, x0, floor - 1) == "." and tile_at(lvl, x0 + 1, floor - 1) == ".":
				gy = floor
				break
			x0 += 1
		if gy < 10:
			continue
		var pr := gy - 8
		# Each segment: start, end, and vertical offset from the first landing shelf.
		var sections: Array[Vector3i] = []
		match id:
			"garden":
				if route == 0:
					sections = [Vector3i(2, 26, 0)]
				else:
					sections = [Vector3i(2, 7, 0), Vector3i(10, 14, 1), Vector3i(18, 22, 0)]
			"workshop":
				# Short service decks step down, with a reward on the far maintenance platform.
				if route == 0:
					sections = [Vector3i(2, 6, 0), Vector3i(8, 12, 1), Vector3i(15, 19, 2)]
				else:
					sections = [Vector3i(2, 8, 0), Vector3i(12, 16, 1)]
			"mountain":
				# Sparse snow shelves, with room to stop before the next gap.
				if route == 0:
					sections = [Vector3i(2, 5, 0), Vector3i(9, 12, 1), Vector3i(16, 19, 0)]
				else:
					sections = [Vector3i(2, 6, 0), Vector3i(11, 14, 1)]
			"fortress":
				# A short lookout at each established trampoline, not a bypass to the boss.
				if route == 0:
					sections = [Vector3i(2, 5, 0), Vector3i(9, 12, 2)]
				else:
					sections = [Vector3i(2, 5, 0)]
		for ledge in sections:
			var end := mini(int(lvl["width"]) - 30, x0 + ledge.y)
			var row := pr + ledge.z
			for tx in range(x0 + ledge.x, end + 1):
				var ch := tile_at(lvl, tx, row)
				if ch == "." or ch == "P":
					set_tile(lvl, tx, row, "P")
				if (tx - x0 - ledge.x) % 2 == 1 and tx < end - 1:
					g.items.append(Item.new(tx * TILE + 2, (row - 1) * TILE + 2, "nut"))
		var last: Vector3i = sections.back()
		var reward_x := x0 + int((last.x + last.y) / 2.0)
		var reward_y := pr + last.z - 1
		if id == "garden" and route == 0:
			reward_y -= 1
		g.items.append(Item.new(reward_x * TILE + 2, reward_y * TILE, "gem"))
		var sp := Item.new(x0 * TILE, (gy - 1) * TILE, "spring")
		sp.power = -650.0
		g.items.append(sp)
		g.items.append(Item.new((x0 - 2) * TILE, (gy - 1) * TILE, "sign"))

# ------------------------------------------------------------------ physics helpers
func move_and_collide(e, lvl: Dictionary, dt: float, ignored_plank_row := -1) -> void:
	var start_x: float = e.x
	var start_y: float = e.y
	var was_free := box_free(lvl, e.box())
	e.on_ground = false
	e.on_wall = false
	e.x += e.vx * dt
	var b: Rect2 = e.box()
	var hb := Rect2(b.position.x, b.position.y + 2, b.size.x, b.size.y - 4)
	for t in tiles_overlapping(lvl, hb):
		if not is_solid(t[2]):
			continue
		if e.vx > 0:
			e.x = t[0] * TILE - b.size.x - e.bx
		elif e.vx < 0:
			e.x = t[0] * TILE + TILE - e.bx
		e.vx = 0.0
		e.on_wall = true
		b = e.box()
		hb = Rect2(b.position.x, b.position.y + 2, b.size.x, b.size.y - 4)
	e.y += e.vy * dt
	b = e.box()
	for t in tiles_overlapping(lvl, b):
		var ty: int = t[1]
		if is_solid(t[2]):
			if e.vy > 0:
				e.y = ty * TILE - b.size.y - e.by
				e.on_ground = true
			elif e.vy < 0:
				e.y = ty * TILE + TILE - e.by
			e.vy = 0.0
			b = e.box()
		elif t[2] == "P" and ty != ignored_plank_row:
			var prev_bottom: float = e.prev_y + e.by + b.size.y
			if e.vy > 0 and prev_bottom <= ty * TILE + 6:
				e.y = ty * TILE - b.size.y - e.by
				e.vy = 0.0
				e.on_ground = true
				b = e.box()
	b = e.box()
	for t in tiles_overlapping(lvl, b):
		if t[2] == "S":
			e.hit_hazard = true
	if e.x < 0:
		e.x = 0; e.vx = 0.0; e.on_wall = true
	var max_x: float = lvl["width"] * TILE - b.size.x
	if e.x > max_x:
		e.x = max_x; e.vx = 0.0; e.on_wall = true
	if e.y > lvl["height"] * TILE + 100:
		e.fell_out = true
	# corners of diagonal walls can let a box slip in; never end a step inside a wall
	if was_free and not box_free(lvl, e.box()):
		e.x = start_x; e.y = start_y
		e.vx = 0.0
		e.on_wall = true

func box_free(lvl: Dictionary, r: Rect2) -> bool:
	for t in tiles_overlapping(lvl, r):
		if is_solid(t[2]):
			return false
	return true

func tiles_overlapping(lvl: Dictionary, r: Rect2) -> Array:
	var out := []
	var x0 := int(floor(r.position.x / TILE))
	var x1 := int(floor((r.position.x + r.size.x - 0.001) / TILE))
	var y0 := int(floor(r.position.y / TILE))
	var y1 := int(floor((r.position.y + r.size.y - 0.001) / TILE))
	for ty in range(y0, y1 + 1):
		for tx in range(x0, x1 + 1):
			out.append([tx, ty, tile_at(lvl, tx, ty)])
	return out

func live_players(g: Game) -> Array:
	return g.players.filter(func(p): return not p.out and not p.dead)

func nearest_player(g: Game, x: float, y = null) -> Player:
	var best: Player = null
	var bd := INF
	for p in live_players(g):
		var d: float = abs(p.x - x) + (abs(p.y - y) * 0.5 if y != null else 0.0)
		if d < bd:
			bd = d; best = p
	return best if best != null else g.players[0]

func spawn_burst(g: Game, x: float, y: float, col: String, n := 8) -> void:
	for i in n:
		g.particles.append({"x": x, "y": y, "vx": fxr.randf_range(-120, 120), "vy": fxr.randf_range(-220, -40), "life": fxr.randf_range(0.3, 0.8), "col": col, "size": fxr.randi_range(1, 3), "grav": 700.0})

func spawn_dust(g: Game, x: float, y: float, n := 4) -> void:
	var col := FX.dust_color(g.level["theme"])
	for i in n:
		var side := -1.0 if i % 2 == 0 else 1.0
		var life := fxr.randf_range(0.25, 0.45)
		g.particles.append({"x": x + fxr.randf_range(-3, 3), "y": y - 1, "vx": side * fxr.randf_range(20, 60), "vy": fxr.randf_range(-30, -8),
			"life": life, "max": life, "col": col, "size": 2, "grav": 40.0, "shape": "puff", "r0": 1.0, "grow": fxr.randf_range(1.5, 3.0)})

func spawn_puff_ring(g: Game, x: float, y: float, col: String, n := 8) -> void:
	for i in n:
		var a := TAU * i / n
		var life := fxr.randf_range(0.3, 0.5)
		g.particles.append({"x": x, "y": y, "vx": cos(a) * 70, "vy": sin(a) * 70 - 20, "life": life, "max": life, "col": col, "size": 2,
			"grav": 0.0, "shape": "puff", "r0": 2.0, "grow": 2.0})

func spawn_sparkle(g: Game, x: float, y: float, col: String, n := 5) -> void:
	for i in n:
		var a := TAU * i / n + fxr.randf() * 0.6
		var life := fxr.randf_range(0.35, 0.6)
		g.particles.append({"x": x, "y": y, "vx": cos(a) * 50, "vy": sin(a) * 50 - 30, "life": life, "max": life, "col": col, "size": 1,
			"grav": 60.0, "shape": "star"})

func float_text(g: Game, x: float, y: float, text: String, col: String) -> void:
	g.texts.append({"x": x, "y": y, "text": text, "col": col, "life": 1.0,
		"score": text.begins_with("+") and text.substr(1).is_valid_int()})

func show_msg(t: String) -> void:
	msg_text = t
	msg_t = 1.8

# ------------------------------------------------------------------ update
func update_game(g: Game, dt: float) -> void:
	if g.completed:
		g.time += dt
		g.shake = maxf(0, g.shake - dt * 10)
		g.complete_timer = maxf(0.0, g.complete_timer - dt)
		update_particles(g, dt)
		update_camera(g, dt)
		if g.complete_timer <= 0.0:
			on_level_complete()
		return
	if g.hit_stop > 0:
		g.hit_stop -= dt
		return
	# Hold the whole fight while the Baron transforms. Pausing skips update_game,
	# and restarting replaces this Game, so neither can advance an old transition.
	if g.boss != null and g.boss.state == "transform":
		update_boss(g, dt)
		return
	g.time += dt
	if g.shake > 0:
		g.shake = max(0.0, g.shake - dt * 10)
	if g.gate_msg_cd > 0:
		g.gate_msg_cd = max(0.0, g.gate_msg_cd - dt)
	if danger_t > 0:
		danger_t -= dt
	update_platforms(g, dt)
	for p in g.players:
		var ctrl: Dictionary = CONTROLS_2P[p.idx] if g.players.size() > 1 else CONTROLS_1P
		update_player(g, p, read_input(ctrl), dt)
		if game != g or state != "playing":
			return
		if g.completed:
			# A reward already underfoot on the activation tick can still be picked up.
			update_items(g, dt)
			return
	limit_spread(g)
	update_crates(g, dt)
	update_enemies(g, dt)
	update_boss(g, dt)
	update_projectiles(g, dt)
	update_meteor(g, dt)
	update_items(g, dt)
	update_particles(g, dt)
	update_camera(g, dt)

func meteor_surface(lvl: Dictionary, tx: int) -> int:
	for ty in range(lvl["height"]):
		var ch := tile_at(lvl, tx, ty)
		if ch == "!" or ch in ["^", "~"]:
			return -1
		if is_solid(ch) or ch in ["P", "-"]:
			return ty
	return -1

func meteor_sites(lvl: Dictionary) -> PackedVector2Array:
	var sites := PackedVector2Array()
	for tx in range(2, lvl["width"] - 2):
		var ty := meteor_surface(lvl, tx)
		# Stop at the first exposed roof or platform, never in a pit or at the gate.
		if ty >= 3:
			sites.append(Vector2(tx * TILE + TILE / 2.0, ty * TILE))
	return sites

func choose_meteor_target(g: Game, event: Meteor, players: Array) -> Vector2:
	# Use the conservative logical camera even when desktop reveals extra scenery.
	var w := float(frame_width if phone_view_active else W)
	var h := float(frame_height if phone_view_active else H)
	var visible := PackedVector2Array()
	var fresh := PackedVector2Array()
	var near := PackedVector2Array()
	for site in event.sites:
		if site.x < g.cam_x + 20 or site.x > g.cam_x + w - 20 or site.y < g.cam_y + 10 or site.y > g.cam_y + h - 5:
			continue
		visible.append(site)
		if absf(site.x - event.previous_target.x) < 24:
			continue
		fresh.append(site)
		for p in players:
			var offset_x: float = (site.x - p.box().get_center().x) * p.dir
			if offset_x >= 24 and offset_x <= 120 and absf(site.y - p.box().end.y) <= 48:
				near.append(site)
				break
	# Prefer the route ahead, and a fresh spot for subsequent impacts.
	var choices := near if not near.is_empty() and meteor_rng.randf() < 0.8 else fresh
	if choices.is_empty():
		choices = visible
	return Vector2.INF if choices.is_empty() else choices[meteor_rng.randi_range(0, choices.size() - 1)]

func meteor_hit(g: Game, event: Meteor, area: Rect2) -> void:
	for p in live_players(g):
		if not event.touched.has(p.idx) and area.intersects(p.box()):
			event.touched[p.idx] = true
			hurt_player(g, p, event.target.x)

func update_meteor(g: Game, dt: float) -> void:
	var event := g.meteor
	if event == null or event.phase == "done" or g.completed:
		return
	if event.phase == "waiting":
		if g.time < event.due or g.boss_active:
			return
		var players := live_players(g)
		if players.is_empty():
			return
		event.target = choose_meteor_target(g, event, players)
		if event.target == Vector2.INF:
			return  # keep the event pending until there is a visible, safe landing strip
		event.phase = "warning"
		event.remaining = METEOR_WARNING
		synth.play("meteor_warn")
		return
	event.remaining = maxf(0.0, event.remaining - dt)
	match event.phase:
		"warning":
			if event.remaining <= 0.0:
				event.phase = "falling"
				event.remaining = METEOR_FALL
				event.from_y = minf(g.cam_y - 14.0, event.target.y - 110.0)
				event.y = event.from_y
		"falling":
			var prev_y := event.y
			var elapsed := 1.0 - event.remaining / METEOR_FALL
			event.y = lerpf(event.from_y, event.target.y - 7.0, elapsed * (0.6 + 0.4 * elapsed))
			meteor_hit(g, event, Rect2(event.target.x - 6, prev_y - 5, 12, event.y - prev_y + 10))
			if event.remaining <= 0.0:
				event.phase = "impact"
				event.remaining = METEOR_FLASH
				meteor_hit(g, event, Rect2(event.target.x - METEOR_RADIUS, event.target.y - 18, METEOR_RADIUS * 2, 18))
				synth.play("hit")
				spawn_burst(g, event.target.x, event.target.y - 3.0, "#ff9c38", 16)
				spawn_burst(g, event.target.x, event.target.y - 2.0, "#ffe485", 7)
		"impact":
			if event.remaining <= 0.0:
				if event.queued.is_empty():
					event.phase = "done"
				else:
					event.previous_target = event.target
					event.due = maxf(event.queued.pop_front(), g.time + METEOR_MIN_BREAK)
					event.touched.clear()
					event.phase = "waiting"

func approach(v: float, target: float, amount: float) -> float:
	return min(target, v + amount) if v < target else max(target, v - amount)

func hurt_player(g: Game, p: Player, from_x = null, ignore_invulnerability := false) -> Dictionary:
	if p.dead or p.out or g.completed or (p.invuln > 0 and not ignore_invulnerability):
		return {}
	p.lives -= 1
	var popup := {"x": p.x + 2.0, "y": p.y - 4.0, "life": 1.0, "heart_loss": true}
	g.texts.append(popup)
	p.invuln = 1.6
	p.vy = -280.0
	var away := -p.dir
	if from_x != null:
		away = -1 if p.x + 8 < from_x else 1
	p.vx = away * 160.0
	p.combo = 0
	if p.carrying != null:
		drop_carried(g, p)
	synth.play("hurt")
	spawn_burst(g, p.x + 8, p.y + 8, "#ff7b7b", 10)
	g.hit_stop = max(g.hit_stop, 0.06)
	if p.lives <= 0:
		p.attempts = maxi(0, p.attempts - 1)
		p.dead = true
		p.dead_timer = 1.2
		p.vy = -320.0
		if p.attempts <= 0 and g.players.all(func(q): return q.out or q.attempts <= 0):
			synth.stop_music()
	return popup

func drop_carried(g: Game, p: Player) -> void:
	var c: Crate = p.carrying
	if c == null:
		return
	c.carried = false; c.thrown = false; c.vx = 0; c.vy = 0
	p.carrying = null
	if not place_free(g, c, p.x, p.y - 8):
		c.dead = true

# put a crate at (x, y) or the nearest free spot around it; false if there is none
func place_free(g: Game, c: Crate, x: float, y: float) -> bool:
	for o in [Vector2(0, 0), Vector2(0, -8), Vector2(0, 8), Vector2(-8, 0), Vector2(8, 0), Vector2(0, -16), Vector2(-16, 0), Vector2(16, 0), Vector2(0, 16)]:
		if fits(g, c, x + o.x, y + o.y):
			c.x = x + o.x; c.y = y + o.y
			return true
	return false

# Down ignores only the one-way support underfoot, not the next platform or solid terrain.
func start_platform_drop(g: Game, p: Player) -> void:
	if not p.on_ground:
		return
	var box := p.box()
	var feet := box.end.y
	var row := roundi(feet / TILE)
	var on_plank := false
	if absf(feet - row * TILE) < 0.01:
		for tx in range(floori(box.position.x / TILE), floori((box.end.x - 0.001) / TILE) + 1):
			var tile := tile_at(g.level, tx, row)
			if is_solid(tile):
				return
			on_plank = on_plank or tile == "P"
	if on_plank:
		p.drop_row = row
	else:
		var support := {}
		for mp in g.platforms:
			# Platforms have already moved this tick; use their previous footprint.
			if absf(feet - mp["prev_y"]) < 0.01 and box.position.x < mp["prev_x"] + mp["w"] and box.end.x > mp["prev_x"]:
				support = mp
				break
		if support.is_empty():
			return
		p.drop_moving = support
	p.on_ground = false
	p.coyote = 0.0
	p.jump_buffer = 0.0
	p.vy = 65.0

func update_player(g: Game, p: Player, inp: Dictionary, dt: float) -> void:
	var lvl: Dictionary = g.level
	if p.out:
		return
	if p.dead:
		p.dead_timer -= dt
		p.vy += GRAVITY * dt
		p.y += p.vy * dt
		if p.dead_timer <= 0:
			if p.attempts <= 0:
				p.out = true
				p.dead = false
				if g.players.all(func(q): return q.out):
					show_game_over()
				else:
					show_msg("Jugador %d fuera." % (p.idx + 1))
			elif g.players.size() == 1:
				start_level(g.index, true)
				game.players[0].invuln = 2.0
			else:
				p.dead = false
				p.lives = p.max_lives
				p.hit_hazard = false
				p.fell_out = false
				drop_carried(g, p)
				place_at_safe_spot(g, p)
				p.invuln = 2.0
				p.coyote = 0.0
				p.jump_buffer = 0.0
				p.jump_cut = false
				p.crouching = false
				p.hiding = false
				p.throw_anim = 0.0
				p.throw_cd = 0.0
				p.on_ground = false
				p.on_wall = false
		return
	# Consume the exit action before buffering a jump. Away from the door it still jumps normally.
	if try_enter_exit(g, p, inp):
		return
	for k in ["invuln", "throw_cd", "throw_anim", "coyote", "jump_buffer"]:
		if p.get(k) > 0:
			p.set(k, p.get(k) - dt)

	var feet_before_move := p.box().end.y
	if p.drop_row >= 0 and feet_before_move > p.drop_row * TILE + 6.0:
		p.drop_row = -1
	if not p.drop_moving.is_empty() and feet_before_move > p.drop_moving["y"] + 6.0:
		p.drop_moving = {}
	if inp.get("drop", false) and not inp["act"]:
		start_platform_drop(g, p)

	var move := 0
	if inp["left"]:
		move -= 1
	if inp["right"]:
		move += 1
	var crouch_lock: bool = inp["down"] and p.on_ground
	var max_speed := p.speed * (0.9 if p.carrying != null else 1.0)
	if move != 0 and not crouch_lock:
		p.dir = move
		var turning: bool = sign(p.vx) != move and abs(p.vx) > 5
		var accel := (2600.0 if turning else 1500.0) if p.on_ground else 1100.0
		p.vx = approach(p.vx, move * max_speed, accel * dt)
	else:
		p.vx = approach(p.vx, 0.0, (1800.0 if p.on_ground else 500.0) * dt)

	var can_act: bool = inp["act"] and p.throw_cd <= 0.0
	var throwing_up: bool = inp["up"] and can_act and p.carrying != null
	if inp["jump"] or (inp.get("arrow_jump", false) and not throwing_up):
		p.jump_buffer = 0.12
	if p.on_ground:
		p.coyote = 0.11
	if p.jump_buffer > 0 and p.coyote > 0:
		p.vy = p.jump_vel
		p.on_ground = false
		p.coyote = 0; p.jump_buffer = 0; p.jump_cut = false
		synth.play("jump")
		spawn_dust(g, p.x + 8, p.y + 16, 5)
	if not inp["jump_held"] and p.vy < -170 and not p.jump_cut:
		p.vy = -170.0
		p.jump_cut = true
	p.vy += GRAVITY * (1.1 if p.vy > 0 else 1.0) * dt
	p.vy = min(p.vy, MAX_FALL)

	p.prev_y = p.y
	var was_on_ground := p.on_ground
	move_and_collide(p, lvl, dt, p.drop_row)
	var on_tiles := p.on_ground

	# stand on resting crates and on the partner's head
	if p.vy >= 0:
		var pb := p.box()
		var feet := pb.end.y
		var prev_feet := p.prev_y + p.by + pb.size.y
		var tops: Array = []
		for c in g.crates:
			if not c.dead and not c.carried and not c.thrown and c != p.carrying:
				tops.append(c.box())
		for q in g.players:
			if q != p and not q.dead and not q.out and not q.hiding:
				# the partner's head and ears stick out above the hitbox
				var qb: Rect2 = q.box()
				tops.append(Rect2(qb.position.x, qb.position.y - 6, qb.size.x, qb.size.y + 6))
		for t in tops:
			if pb.position.x < t.end.x - 1 and pb.end.x > t.position.x + 1 and prev_feet <= t.position.y + 2 and feet >= t.position.y:
				var ny: float = t.position.y - pb.size.y - 1
				if not box_free(lvl, Rect2(pb.position.x, ny + p.by, pb.size.x, pb.size.y)):
					continue
				p.y = ny
				p.vy = 0.0
				p.on_ground = true
				break

	if p.on_ground and not was_on_ground:
		synth.play("land")
		spawn_dust(g, p.x + 8, p.y + 16, 6 if p.prev_y < p.y - 3 else 4)
		p.combo = 0
	if p.on_ground and absf(p.vx) > 90:
		p.dust_t -= dt
		if p.dust_t <= 0:
			p.dust_t = 0.16
			var life := 0.3
			g.particles.append({"x": p.x + 8 - signf(p.vx) * 5, "y": p.y + 15, "vx": -signf(p.vx) * 20, "vy": -12.0, "life": life, "max": life,
				"col": FX.dust_color(g.level["theme"]), "size": 2, "grav": 0.0, "shape": "puff", "r0": 1.0, "grow": 1.5})

	var on_platform := land_on_moving_platform(g, p, 6.0, 2.0, p.drop_moving)
	if on_platform:
		p.coyote = 0.11

	if on_tiles and not on_platform and not p.hit_hazard:
		p.ground_t += dt
		if p.ground_t > 0.25:
			p.safe_x = p.x; p.safe_y = p.y
	else:
		p.ground_t = 0.0

	if p.fell_out:
		p.fell_out = false
		p.hit_hazard = false # A fall and a hazard on the same tick only cost one heart.
		var popup := hurt_player(g, p, null, true)
		# A pit hit happens offscreen. Show the loss by the safe landing spot.
		if p.dead:
			if not popup.is_empty():
				popup["x"] = p.safe_x + 2.0
				popup["y"] = p.safe_y - 8.0
			return
		place_at_safe_spot(g, p)
		if not popup.is_empty():
			popup["x"] = p.x + 2.0
			popup["y"] = p.y - 4.0
	elif p.hit_hazard:
		p.hit_hazard = false
		hurt_player(g, p)
		if not p.dead:
			p.y -= 8

	if can_act:
		if p.carrying != null:
			throw_crate(g, p, inp["up"], inp["down"])
		else:
			try_pickup(g, p)

	p.hiding = false
	p.crouching = false
	if inp["down"] and p.on_ground and abs(p.vx) < 30:
		p.crouching = true
		if p.carrying != null:
			p.hiding = true
			p.invuln = max(p.invuln, 0.05)
	if p.carrying != null:
		var c: Crate = p.carrying
		c.x = p.x - 1
		c.y = p.y + 1 if p.hiding else p.y - 22
		c.vx = 0; c.vy = 0; c.carried = true

	if g.gate_tx >= 0 and not g.gate_open and g.gate_msg_cd <= 0 and inp["right"]:
		var gx := g.gate_tx * TILE
		if p.x + p.w >= gx - 3 and p.x <= gx + TILE:
			show_msg("¡Derrota al jefe para abrir el paso!")
			g.gate_msg_cd = 2.5

	try_enter_exit(g, p, inp, true)
	p.anim_t += dt

func try_enter_exit(g: Game, p: Player, inp: Dictionary, show_locked := false) -> bool:
	if p.dead or g.exit == null or g.completed or not (inp["up"] or inp["jump_held"] or inp["jump"] or inp.get("arrow_jump", false)):
		return false
	var ex: Dictionary = g.exit
	var pb := p.box()
	var sill: float = ex["y"] + ex["h"]
	if pb.position.x >= ex["x"] + ex["w"] + 8 or pb.end.x <= ex["x"] - 8 or absf(p.y + 16.0 - sill) > 5.0:
		return false
	if ex["locked"] and g.boss != null and g.boss.alive:
		if show_locked:
			show_msg("¡Derrota al jefe primero!")
		return false
	complete_level(g, p)
	return true

func limit_spread(g: Game) -> void:
	var ps := live_players(g)
	if ps.size() < 2:
		return
	var a: Player = ps[0]
	var b: Player = ps[1]
	var gap := W - 40.0
	if a.x - b.x > gap:
		if a.vx >= b.vx:
			pull_to(g, a, b.x + gap); a.vx = min(0.0, a.vx)
		else:
			pull_to(g, b, a.x - gap); b.vx = max(0.0, b.vx)
	if b.x - a.x > gap:
		if b.vx >= a.vx:
			pull_to(g, b, a.x + gap); b.vx = min(0.0, b.vx)
		else:
			pull_to(g, a, b.x - gap); a.vx = max(0.0, a.vx)

# true when a body's box at (nx, ny) touches no solid tile
func fits(g: Game, e, nx: float, ny: float) -> bool:
	var r := Rect2(nx + e.bx, ny + e.by, e.bw, e.bh)
	for t in tiles_overlapping(g.level, r):
		if is_solid(t[2]):
			return false
	return true

# move a player sideways toward x without ever entering a wall
func pull_to(g: Game, p: Player, x: float) -> void:
	var step := 1.0 if x > p.x else -1.0
	while absf(x - p.x) >= 1.0 and fits(g, p, p.x + step, p.y):
		p.x += step
	if absf(x - p.x) < 1.0 and fits(g, p, x, p.y):
		p.x = x

func place_at_safe_spot(g: Game, p: Player) -> void:
	var partner = null
	for q in g.players:
		if q != p and not q.dead and not q.out and q.on_ground:
			partner = q
	if partner != null:
		p.x = partner.x
		p.y = partner.y - 24 if fits(g, p, partner.x, partner.y - 24) else partner.y
	else:
		p.x = p.safe_x; p.y = p.safe_y - 4
	p.drop_row = -1
	p.drop_moving = {}
	p.vx = 0; p.vy = 0
	p.invuln = max(p.invuln, 1.6)
	p.coyote = 0.0
	p.jump_buffer = 0.0
	p.jump_cut = false
	p.crouching = false
	p.hiding = false
	p.throw_anim = 0.0
	p.throw_cd = 0.0
	p.on_ground = false
	p.on_wall = false

func try_pickup(g: Game, p: Player) -> void:
	var best = null
	var best_d := 9999.0
	for c in g.crates:
		if c.dead or c.carried:
			continue
		var dx: float = (c.x + c.w / 2.0) - (p.x + p.w / 2.0)
		var dy: float = (c.y + c.h / 2.0) - (p.y + p.h / 2.0)
		var d: float = abs(dx) + abs(dy)
		var facing := (p.dir == 1 and dx > -10) or (p.dir == -1 and dx < 10)
		var below: bool = abs(dx) < 12 and dy > 6 and dy < 20
		if d < 30 and abs(dy) < 24 and (facing or below) and d < best_d:
			best = c; best_d = d
	if best != null:
		# Clear attribution while carried to avoid retaining the previous thrower.
		best.owner = null
		p.carrying = best
		best.carried = true; best.thrown = false; best.vx = 0; best.vy = 0
		p.throw_cd = 0.08
		synth.play("grab")

func throw_crate(g: Game, p: Player, up: bool, down: bool) -> void:
	var c: Crate = p.carrying
	c.carried = false; c.thrown = true; c.owner = p; c.age = 0
	p.throw_anim = 0.18
	var vx := p.dir * 310.0 + p.vx * 0.3
	var vy := -70.0
	if up:
		vx = p.dir * 50.0; vy = -500.0
	elif down and not p.on_ground:
		vx = p.dir * 40.0; vy = 320.0
	elif down:
		vx = p.dir * 90.0; vy = -80.0; c.thrown = false
	c.x = p.x + (10 if p.dir == 1 else -10)
	c.y = p.y - 6
	if not fits(g, c, c.x, c.y):
		if not place_free(g, c, p.x - 1, p.y - 6):
			c.dead = true
			p.carrying = null
			p.throw_cd = 0.2
			return
	c.vx = vx; c.vy = vy
	p.carrying = null
	p.throw_cd = 0.2
	synth.play("throw")

func update_crates(g: Game, dt: float) -> void:
	var lvl: Dictionary = g.level
	for c in g.crates:
		if c.dead or c.carried:
			continue
		c.age += dt
		c.prev_y = c.y
		if c.thrown:
			var sx: float = c.x
			var sy: float = c.y
			var was_free := box_free(lvl, c.box())
			c.vy = min(c.vy + GRAVITY * dt * (0.3 if c.age < 0.16 else 0.85), MAX_FALL)
			c.x += c.vx * dt
			var b: Rect2 = c.box()
			var hb := Rect2(b.position.x, b.position.y + 2, b.size.x, b.size.y - 4)
			for t in tiles_overlapping(lvl, hb):
				if not is_solid(t[2]):
					continue
				if c.vx > 0:
					c.x = t[0] * TILE - b.size.x - c.bx
				elif c.vx < 0:
					c.x = t[0] * TILE + TILE - c.bx
				c.vx *= -0.25
				c.thrown = false
				b = c.box()
				hb = Rect2(b.position.x, b.position.y + 2, b.size.x, b.size.y - 4)
				synth.play("bump")
			c.y += c.vy * dt
			b = c.box()
			c.on_ground = false
			var descending: bool = c.vy >= 0.0
			var prev_feet: float = c.prev_y + c.by + b.size.y
			for t in tiles_overlapping(lvl, b):
				var ty: int = t[1]
				if is_solid(t[2]):
					if c.vy > 0:
						c.y = ty * TILE - b.size.y - c.by; c.on_ground = true
					elif c.vy < 0:
						c.y = ty * TILE + TILE - c.by
					c.vy = 0
					if abs(c.vx) < 40:
						c.vx = 0; c.thrown = false
					else:
						c.vx *= 0.6
					b = c.box()
				elif t[2] == "P":
					if c.vy > 0 and prev_feet <= ty * TILE + 6:
						c.y = ty * TILE - b.size.y - c.by; c.on_ground = true; c.vy = 0; c.vx *= 0.6
						if abs(c.vx) < 40:
							c.vx = 0; c.thrown = false
						b = c.box()
			if descending and not c.on_ground and land_on_moving_platform(g, c, 2.0):
				c.vx *= 0.6
				if absf(c.vx) < 40.0:
					c.vx = 0.0
					c.thrown = false
			if c.on_ground:
				c.vx *= pow(0.02, dt)
				if abs(c.vx) < 10:
					c.vx = 0
			if was_free and not box_free(lvl, c.box()):
				c.x = sx; c.y = sy; c.vx = 0; c.thrown = false
			if c.y > lvl["height"] * TILE + 80 or c.x < -40 or c.x > lvl["width"] * TILE + 40:
				c.dead = true
		else:
			# resting / sliding crate: full tile collision (walls, ceilings, one-way platforms)
			c.vy = min(c.vy + GRAVITY * dt, MAX_FALL)
			c.vx = approach(c.vx, 0, 400 * dt)
			move_and_collide(c, lvl, dt)
			c.hit_hazard = false
			land_on_moving_platform(g, c, 6.0)
			if c.fell_out or c.y > lvl["height"] * TILE + 80:
				c.dead = true
	# thrown crates hit enemies and the boss
	for c in g.crates:
		if c.dead or c.carried:
			continue
		if not c.thrown and abs(c.vx) < 30:
			continue
		var cb: Rect2 = c.box()
		for e in g.enemies:
			if e.alive and cb.intersects(e.box()):
				kill_enemy(g, e, c.owner)
				c.vx *= 0.35; c.vy = -200; c.thrown = false
				synth.play("hit")
				g.shake = 0.2
				g.hit_stop = max(g.hit_stop, 0.05)
		var boss = g.boss
		if boss != null and boss.alive and boss.invuln <= 0 and cb.intersects(boss.box()):
			damage_boss(g, boss, 1, c.owner)
			c.vx *= -0.4; c.vy = -220; c.thrown = false
			g.hit_stop = max(g.hit_stop, 0.08)

func kill_enemy(g: Game, e: Enemy, by = null, bonus := 1, allow_drop := true) -> void:
	if not e.alive:
		return
	e.alive = false
	e.dead = true
	var who: Player = by if by != null else nearest_player(g, e.x, e.y)
	var base := 150 if e.type == "beetle" else (120 if e.type == "bat" else (140 if e.type == "jumper" else 100))
	var pts := base * bonus
	who.score += pts
	spawn_burst(g, e.x + e.w / 2.0, e.y + e.h / 2.0, "#ffd080", 6)
	spawn_puff_ring(g, e.x + e.w / 2.0, e.y + e.h / 2.0, "#f0e8e0", 8)
	spawn_sparkle(g, e.x + e.w / 2.0, e.y + e.h / 2.0 - 4, "#fff0a0", 4)
	# Visual only: the quick pixel burst uses no extra gameplay RNG.
	g.particles.append({"x": e.x + e.w / 2.0, "y": e.y + e.h / 2.0,
		"vx": 0.0, "vy": 0.0, "grav": 0.0, "life": 0.20, "shape": "knockout"})
	float_text(g, e.x, e.y - 6, "+%d" % pts, "#ffd966")
	synth.play("enemy_die")
	if allow_drop and randf() < 0.25:
		g.items.append(Item.new(e.x + 2, e.y, "nut"))

func update_enemies(g: Game, dt: float) -> void:
	var lvl: Dictionary = g.level
	for e in g.enemies:
		if not e.alive:
			continue
		var p := nearest_player(g, e.x, e.y)
		e.anim_t += dt
		if e.stun > 0:
			e.stun -= dt
			continue
		if e.type == "slime" or e.type == "beetle":
			e.vx = e.dir * e.speed
			e.vy = min(e.vy + GRAVITY * dt, MAX_FALL)
			e.prev_y = e.y
			var old_x: float = e.x
			move_and_collide(e, lvl, dt)
			if e.on_wall or abs(e.x - old_x) < 0.01:
				e.dir *= -1
			elif e.on_ground:
				var ahead: float = e.x + e.w + 2 if e.dir > 0 else e.x - 2
				var tx := int(floor(ahead / TILE))
				var ty := int(floor((e.y + e.h + 2) / TILE))
				var b1 := tile_at(lvl, tx, ty)
				var b2 := tile_at(lvl, tx, ty - 1)
				if not is_solid(b1) and b1 != "P" and not is_solid(b2) and b2 != "P":
					e.dir *= -1
		elif e.type == "bat":
			e.phase += dt * 2.2
			e.x += e.dir * e.speed * dt
			e.y = e.base_y + sin(e.phase) * 18
			var tx := int(floor((e.x + e.w + 2 if e.dir > 0 else e.x - 2) / TILE))
			var ty := int(floor((e.y + e.h / 2.0) / TILE))
			if is_solid(tile_at(lvl, tx, ty)) or e.x < 8 or e.x > lvl["width"] * TILE - 24:
				e.dir *= -1
		elif e.type == "mole":
			e.pop_t -= dt
			e.vy += GRAVITY * dt
			e.prev_y = e.y
			move_and_collide(e, lvl, dt)
			if e.pop_t <= 0:
				if e.hidden:
					e.hidden = false; e.y = e.base_y - 2; e.vy = -220; e.pop_t = 1.4
				else:
					e.hidden = true; e.pop_t = 1.2; e.y = e.base_y + 6
			if not e.hidden and abs(p.x - e.x) < 120:
				e.dir = -1 if p.x < e.x else 1
				e.x += e.dir * 18 * dt
		elif e.type == "jumper":
			e.vy = min(e.vy + GRAVITY * dt, MAX_FALL)
			e.prev_y = e.y
			e.vx = e.dir * e.speed
			move_and_collide(e, lvl, dt)
			if e.on_wall:
				e.dir *= -1
			if e.on_ground:
				e.jump_t -= dt
				e.vx = 0
				if e.jump_t <= 0:
					e.vy = -360
					e.dir = -1 if p.x < e.x else 1
					e.vx = e.dir * 70
					e.jump_t = 1.4 + randf() * 0.6
			else:
				e.vx = e.dir * 70
		if e.y > lvl["height"] * TILE + 100:
			e.alive = false
			e.dead = true
		for q in g.players:
			if q.dead or q.out or not e.alive:
				continue
			var pb: Rect2 = q.box()
			var eb: Rect2 = e.box()
			if not pb.intersects(eb):
				continue
			if q.hiding:
				e.dir = -1 if e.x < q.x else 1
				e.x += e.dir * 3
				continue
			if q.vy > 40 and pb.end.y - eb.position.y < 12 and not (e.type == "mole" and e.hidden):
				q.combo = min(q.combo + 1, 5)
				# A stomp awards its own points once. A nut spawned here would be
				# picked up at the same contact in update_items, before the bounce.
				kill_enemy(g, e, q, q.combo, false)
				var ctrl: Dictionary = CONTROLS_2P[q.idx] if g.players.size() > 1 else CONTROLS_1P
				var hj := held(ctrl["jump"])
				q.vy = -430.0 if hj else -260.0
				q.jump_cut = not hj
				q.on_ground = false
				g.hit_stop = max(g.hit_stop, 0.04)
			elif e.type == "mole" and e.hidden:
				pass
			elif q.invuln <= 0:
				hurt_player(g, q, e.x + e.w / 2.0)

func update_boss(g: Game, dt: float) -> void:
	var boss = g.boss
	if boss == null or not boss.alive:
		return
	if boss.state == "transform":
		boss.anim_t += dt
		boss.state_t = maxf(0.0, boss.state_t - dt)
		if boss.state_t <= BARON_TRANSFORM_TIME * (1.0 - BARON_REVEAL_PROGRESS) and boss.name != "Barón Carmesí":
			boss.name = "Barón Carmesí"
			show_msg("¡Barón Carmesí!")
		if boss.state_t <= 0.0:
			boss.state = "idle"
			boss.state_t = 0.45
			boss.invuln = 0.5
		return
	var p := nearest_player(g, boss.x, boss.y)
	var lvl: Dictionary = g.level
	boss.anim_t += dt
	if boss.invuln > 0:
		boss.invuln -= dt
	if not g.boss_active:
		if live_players(g).any(func(q): return abs(q.x - boss.x) < 260):
			g.boss_active = true
			boss.state = "idle"; boss.state_t = 0.8; boss.crate_timer = 0
			var on_fight := func():
				state = "playing"
				danger_t = 1.6
				synth.play("alarm")
				synth.play_music("final" if boss.kind == "baron" else "boss")
			if story_enabled and not seen_boss.has(g.index):
				seen_boss[g.index] = true
				synth.stop_music()
				start_story(Story.boss_panels(g.index, g.players.size() == 1), on_fight)
			else:
				on_fight.call()
		else:
			return
	boss.crate_timer -= dt
	if boss.crate_timer <= 0:
		var near := 0
		for c in g.crates:
			if not c.dead and abs((c.x + c.w / 2.0) - (boss.x + boss.w / 2.0)) < 260:
				near += 1
		if near < 2:
			for attempt in 8:
				var sx: float = boss.x - (80 + randf() * 100)
				var sy: float = boss.y - 60
				var nc := Crate.new(sx, sy)
				var clear := true
				for t in tiles_overlapping(lvl, nc.box()):
					if is_solid(t[2]):
						clear = false
				if clear and sx > 0:
					g.crates.append(nc)
					spawn_burst(g, sx + 8, sy + 8, "#e8c080", 6)
					break
		boss.crate_timer = 4.5
	boss.vy = min(boss.vy + GRAVITY * dt, MAX_FALL)
	boss.state_t -= dt
	if boss.kind == "crow" and boss.state in ["throw", "throw_followup"]:
		boss.state = "idle"; boss.state_t = 0
		boss.shots_left = 0
	var dist: float = (p.x + p.w / 2.0) - (boss.x + boss.w / 2.0)
	match boss.state:
		"idle":
			boss.vx = lerpf(boss.vx, 0.0, dt * 5)
			if boss.state_t <= 0:
				choose_boss_action(boss, p)
		"chase":
			if boss.state_t <= 0 and boss.on_ground:
				boss.state = "idle"; boss.state_t = CROW_CHASE_REST; boss.vx = 0
			else:
				if absf(dist) > 6.0:
					boss.dir = -1 if dist < 0 else 1
				var speed := CROW_CHASE_ANGRY_SPEED if boss.angry else CROW_CHASE_SPEED
				var target_vx: float = 0.0 if absf(dist) <= 6.0 else boss.dir * speed
				boss.vx = move_toward(boss.vx, target_vx, 950.0 * dt)
				if boss.on_ground and ((p.on_ground and p.y < boss.y - 28.0) or (boss.on_wall and absf(dist) > 18.0)):
					boss.vy = -355.0
					boss.on_ground = false
					synth.play("jump")
		"charge":
			boss.dir = -1 if dist < 0 else 1
			boss.vx = boss.dir * (170.0 if boss.angry else 130.0)
			if boss.state_t <= 0 or boss.on_wall:
				boss.state = "idle"; boss.state_t = 0.7; boss.vx = 0
		"jump":
			if boss.on_ground and boss.state_t < 1.1:
				boss.state = "idle"; boss.state_t = 0.6; boss.vx = 0
				g.shake = 0.25
				synth.play("hit")
				spawn_burst(g, boss.x + 14, boss.y + 28, "#d8c8a0", 8)
			else:
				boss.vx = boss.dir * 80
		"throw", "throw_followup":
			boss.vx = 0
			if boss.state_t <= 0:
				var d := -1 if dist < 0 else 1
				boss.dir = d
				if g.index == 5:
					for arc in VOLCANO_FIRE_FAN:
						g.projectiles.append({"x": boss.x + 10, "y": boss.y + 7, "vx": arc.x, "vy": arc.y, "w": 10, "h": 10, "dead": false, "sprite": "fireball"})
					boss.state = "idle"; boss.state_t = VOLCANO_FIRE_RECOVERY
				elif boss.kind == "yeti":
					for lane in YETI_SNOW_FAN:
						g.projectiles.append({"x": boss.x + 9, "y": boss.y + 8, "vx": d * lane.x, "vy": lane.y, "w": 10, "h": 10, "dead": false, "sprite": "snowball"})
					boss.state = "idle"; boss.state_t = YETI_SNOW_RECOVERY
				elif boss.kind == "robot":
					for lane in ROBOT_NUT_FAN:
						g.projectiles.append({"x": boss.x + 9, "y": boss.y + 8, "vx": d * lane.x * ROBOT_NUT_RANGE_SCALE, "vy": lane.y, "w": 10, "h": 10, "dead": false, "sprite": "steel_nut"})
					boss.state = "idle"; boss.state_t = ROBOT_FAN_RECOVERY
				elif boss.kind == "mad":
					for arc in LAB_ORB_FAN:
						g.projectiles.append({"x": boss.x + 10, "y": boss.y + 6, "vx": arc.x, "vy": arc.y, "w": 10, "h": 10, "dead": false, "sprite": "lab_orb"})
					boss.state = "idle"; boss.state_t = LAB_ORB_RECOVERY
				else:
					var shot := {"x": boss.x + 10, "y": boss.y + 8, "vx": d * (200.0 if boss.angry else 160.0), "vy": -260.0, "w": 10, "h": 10, "dead": false}
					if boss.kind == "mole":
						shot["sprite"] = "mole_yellow_rock"
					elif boss.kind == "lizard":
						shot["sprite"] = "dino_spit"
					elif boss.kind == "baron":
						if boss.phase == 1:
							shot["sprite"] = "baron_gray_rock"
							shot["vx"] *= BARON_GRAY_RANGE_SCALE
						else:
							shot["sprite"] = "crimson_rock"
					g.projectiles.append(shot)
					if boss.state == "throw":
						boss.shots_left = boss.shots_per_burst
					boss.shots_left -= 1
					if boss.shots_left > 0:
						boss.state = "throw_followup"; boss.state_t = BOSS_BURST_GAP
					else:
						boss.state = "idle"; boss.state_t = 0.8
				synth.play("throw")
		"stunned":
			boss.vx = 0
			if boss.state_t <= 0:
				boss.state = "idle"; boss.state_t = 0.4
	# Stop at ledges, except the crow can hop a rooftop gap while pursuing.
	if boss.on_ground and boss.vx != 0:
		var ahead: float = boss.x + boss.w + 4 if boss.vx > 0 else boss.x - 4
		var tx := int(floor(ahead / TILE))
		var feet := int(floor((boss.y + boss.h + 2) / TILE))
		var ground := false
		for ty in range(feet, feet + 3):
			if is_solid(tile_at(lvl, tx, ty)) or tile_at(lvl, tx, ty) == "P":
				ground = true
		if not ground:
			if boss.state == "chase" and absf(dist) > 24.0 and signf(dist) == signf(boss.vx):
				boss.vy = -375.0
				boss.on_ground = false
				synth.play("jump")
			else:
				boss.vx = 0
				if boss.state == "charge":
					boss.state = "idle"; boss.state_t = 0.5
	boss.prev_y = boss.y
	move_and_collide(boss, lvl, dt)
	if boss.fell_out or boss.y > lvl["height"] * TILE + 40:
		boss.fell_out = false
		boss.x = boss.home_x; boss.y = boss.home_y - 40; boss.vx = 0; boss.vy = 0
		boss.shots_left = 0
		boss.state = "idle"; boss.state_t = 0.8
		spawn_burst(g, boss.x + 14, boss.y + 14, "#d8c8a0", 10)
	for q in g.players:
		if q.dead or q.out or q.invuln > 0 or q.hiding:
			continue
		var pb: Rect2 = q.box()
		var bb: Rect2 = boss.box()
		if pb.intersects(bb):
			var player_bottom_prev: float = pb.end.y - q.vy * dt
			var stomp: bool = q.vy >= 0 and player_bottom_prev <= bb.position.y + 10.0
			if stomp:
				# solo un golpe efectivo desde arriba bota al jugador; si el jefe está
				# invulnerable, el contacto se resuelve como un choque normal.
				if boss.invuln <= 0:
					damage_boss(g, boss, 1, q)
					q.vy = -360
					q.y = bb.position.y - q.by - q.bh - 2.0
				else:
					hurt_player(g, q, boss.x + boss.w / 2.0)
			else:
				hurt_player(g, q, boss.x + boss.w / 2.0)

func choose_boss_action(boss: Boss, p: Player) -> void:
	var dist := p.x - boss.x
	boss.dir = -1 if dist < 0 else 1
	if boss.hp <= 4:
		boss.angry = true
	if boss.kind == "crow":
		boss.state = "chase"; boss.state_t = 1.95 if boss.angry else 1.65
		return
	var r := randf()
	if boss.kind == "mad":
		if r < 0.60:
			boss.state = "throw"; boss.state_t = LAB_ORB_WINDUP
			return
		r = (r - 0.60) / 0.40
	if abs(dist) > 120 and r < 0.35:
		boss.state = "charge"; boss.state_t = 1.2 if boss.angry else 0.9
	elif r < 0.55:
		boss.state = "jump"; boss.state_t = 1.4; boss.vy = -420; boss.vx = boss.dir * 90; boss.on_ground = false
		synth.play("jump")
	elif r < 0.85 and boss.kind != "mad":
		boss.state = "throw"
		match boss.kind:
			"yeti": boss.state_t = YETI_SNOW_WINDUP
			"caldera": boss.state_t = VOLCANO_FIRE_WINDUP
			"robot": boss.state_t = 0.62
			"baron": boss.state_t = BARON_CRIMSON_WINDUP if boss.phase == 2 else 0.5
			_: boss.state_t = 0.5
	else:
		boss.state = "charge"; boss.state_t = 0.8

func damage_boss(g: Game, boss: Boss, dmg: int, by = null) -> void:
	if boss.invuln > 0 or not boss.alive or boss.state == "transform":
		return
	var who: Player = by if by != null else nearest_player(g, boss.x, boss.y)
	boss.hp -= dmg
	boss.invuln = 0.8
	boss.state = "stunned"; boss.state_t = 0.35
	boss.shots_left = 0
	boss.vx = 80.0 if who.x < boss.x else -80.0
	boss.vy = -120
	g.shake = 0.3
	spawn_burst(g, boss.x + 14, boss.y + 14, "#ffb0b0", 12)
	synth.play("boss_hit")
	who.score += 200
	if boss.hp <= 0:
		if boss.phase < boss.phases:
			boss.phase += 1
			boss.max_hp = BARON_CRIMSON_HP if boss.kind == "baron" else 10 + boss.phase * 2
			if boss.kind == "baron":
				boss.shots_per_burst = 2
			boss.hp = boss.max_hp
			boss.angry = true
			if boss.kind == "baron":
				boss.state = "transform"; boss.state_t = BARON_TRANSFORM_TIME
				boss.invuln = 0.0; boss.vx = 0.0; boss.vy = 0.0
				g.projectiles.clear()
			else:
				boss.invuln = 1.2
				boss.state = "jump"; boss.state_t = 1.2; boss.vy = -420
			show_msg("¡El Barón cambia de forma!" if boss.kind == "baron" else "¡%s entra en fase %d!" % [boss.name, boss.phase])
			if boss.kind == "baron":
				synth.play_music("crimson_shift")
			else:
				synth.play("power")
				spawn_burst(g, boss.x + 16, boss.y + 16, "#ffd966", 20)
			g.crates.append(Crate.new(boss.x - 60, boss.y - 40))
			g.crates.append(Crate.new(boss.x - 90, boss.y - 40))
			return
		boss.alive = false
		boss.dead = true
		g.projectiles.clear()
		who.score += 2000
		spawn_burst(g, boss.x + 16, boss.y + 16, "#ffd966", 30)
		spawn_burst(g, boss.x + 16, boss.y + 16, "#ff8a8a", 20)
		synth.play("win")
		show_msg("¡%s derrotado! La salida está abierta." % boss.name)
		open_boss_gate(g)
		if g.pending_exit != null and g.exit == null:
			var exd: Dictionary = g.pending_exit
			g.exit = {"x": exd["x"], "y": exd["y"], "w": exd["w"], "h": exd["h"], "locked": false}
			var ex_tx: int = int(exd.get("tx", int(exd["x"] / TILE)))
			var ex_ty: int = int(exd.get("ty", int(exd["y"] / TILE)))
			for ty in range(ex_ty, ex_ty + 2):
				for tx in range(ex_tx, ex_tx + 2):
					if ty >= 0 and ty < g.level["height"] and is_solid(tile_at(g.level, tx, ty)):
						set_tile(g.level, tx, ty, ".")
			g.tiles = null
			g.pending_exit = null
		elif g.exit != null:
			g.exit["locked"] = false
		g.items.append(drop_boss_life_gem(g, boss))
		g.items.append(Item.new(boss.x + 20, boss.y - 10, "heart"))
		synth.play_music(g.level["music"])

func gem_landing_y(lvl: Dictionary, tx: int, start_y: float) -> float:
	# The first walkable surface below the drop wins, including one-way planks.
	# A hazard before that surface makes this column unsuitable.
	for ty in range(maxi(0, ceili((start_y + 12.0) / TILE)), lvl["height"]):
		var ch := tile_at(lvl, tx, ty)
		if ch == "S":
			return -1.0
		if ch == "P" or is_solid(ch):
			return ty * TILE - 14.0
	return -1.0

func gem_landing_blocked_by_crate(g: Game, x: float, y: float, check_falling := false) -> bool:
	var landing := Rect2(x, y, 12.0, 12.0)
	for crate in g.crates:
		if crate.dead or crate.carried:
			continue
		var box: Rect2 = crate.box()
		if landing.intersects(box):
			return true
		if check_falling and not crate.on_ground and crate.vy > 0.0 and box.end.y <= y and y - box.end.y <= TILE * 4:
			if landing.intersects(Rect2(box.position.x - 2, y, box.size.x + 4, box.size.y)):
				return true
	return false

func gem_landing_beside_crate(g: Game, x: float, y: float, start_y: float, check_falling := false) -> Vector2:
	var lvl: Dictionary = g.level
	var fallback := Vector2(x, y)
	for distance in range(1, TILE * 6 + 1):
		for direction in [-1, 1]:
			var candidate_x: float = x + distance * direction
			if candidate_x < 2.0 or candidate_x > lvl["width"] * TILE - 14.0:
				continue
			var candidate_y := gem_landing_y(lvl, floori((candidate_x + 6.0) / TILE), start_y)
			if candidate_y < 0.0:
				continue
			var space := Rect2(candidate_x, candidate_y, 12.0, 12.0)
			if not box_free(lvl, space) or gem_landing_blocked_by_crate(g, candidate_x, candidate_y, check_falling):
				continue
			if tiles_overlapping(lvl, space).any(func(tile): return tile[2] == "S"):
				continue
			if candidate_y == y:
				return Vector2(candidate_x, candidate_y)
			if fallback.x == x:
				fallback = Vector2(candidate_x, candidate_y)
	return fallback

func drop_boss_life_gem(g: Game, boss: Boss) -> Item:
	var lvl: Dictionary = g.level
	var death_x := clampf(boss.x, 2.0, lvl["width"] * TILE - 14.0)
	var start_y := boss.y - 10.0
	var column := floori((death_x + 6.0) / TILE)
	var x := death_x
	var target_y := gem_landing_y(lvl, column, start_y)
	if target_y < 0.0:
		# Over a pit, use the nearest safe edge to the death, never a player's spot.
		var best := INF
		for tx in int(lvl["width"]):
			var landing := gem_landing_y(lvl, tx, start_y)
			if landing < 0.0:
				continue
			var candidate_x: float = float(tx) * TILE + 2.0
			var distance := absf(candidate_x - death_x)
			if distance < best:
				best = distance
				x = candidate_x
				target_y = landing
	if target_y < 0.0:
		target_y = start_y
	if gem_landing_blocked_by_crate(g, x, target_y):
		var nearby := gem_landing_beside_crate(g, x, target_y, start_y)
		x = nearby.x
		target_y = nearby.y
	var gem := Item.new(x, minf(start_y, target_y), "life_gem")
	gem.drop_to_y = target_y
	gem.pickup_ready = false
	return gem

func open_boss_gate(g: Game) -> void:
	if g.gate_tx < 0 or g.gate_open:
		return
	g.gate_open = true
	for ty in g.level["height"]:
		if tile_at(g.level, g.gate_tx, ty) == "!":
			set_tile(g.level, g.gate_tx, ty, ".")
	g.tiles = null
	var gx := g.gate_tx * TILE + 8
	for k in 8:
		spawn_burst(g, gx, 12 + k * 20, "#ffd966", 3)
	synth.play("door")

func update_projectiles(g: Game, dt: float) -> void:
	var lvl: Dictionary = g.level
	for pr in g.projectiles:
		if pr["dead"]:
			continue
		pr["vy"] += GRAVITY * dt * 0.7
		pr["x"] += pr["vx"] * dt
		pr["y"] += pr["vy"] * dt
		var b := Rect2(pr["x"], pr["y"], pr["w"], pr["h"])
		var dust: String = {"snowball": "#e6f8ff", "lab_orb": "#81ed7f", "crimson_rock": "#e04450", "baron_gray_rock": "#aaaaaa", "dino_spit": "#55e044", "mole_yellow_rock": "#ffdc44"}.get(pr.get("sprite", ""), "#c8b090")
		for t in tiles_overlapping(lvl, b):
			if is_solid(t[2]):
				pr["dead"] = true
				spawn_burst(g, pr["x"] + 5, pr["y"] + 5, dust, 5)
				break
		if pr["y"] > lvl["height"] * TILE + 50:
			pr["dead"] = true
		for p in g.players:
			if pr["dead"] or p.dead or p.out or not b.intersects(p.box()):
				continue
			if p.hiding:
				pr["dead"] = true
				spawn_burst(g, pr["x"] + 5, pr["y"] + 5, dust, 5)
				synth.play("bump")
			elif p.invuln <= 0:
				hurt_player(g, p, pr["x"])
				pr["dead"] = true
	g.projectiles = g.projectiles.filter(func(pr): return not pr["dead"])

func update_items(g: Game, dt: float) -> void:
	for it in g.items:
		if it.dead:
			continue
		if it.type == "spring":
			for p in g.players:
				if p.dead or p.out:
					continue
				var pb: Rect2 = p.box()
				var sb: Rect2 = it.box()
				if p.vy > 0 and pb.intersects(sb) and pb.end.y - sb.position.y < 10:
					p.vy = it.power
					p.jump_cut = true
					p.on_ground = false
					it.squash = 0.15
					synth.play("jump")
					spawn_burst(g, it.x + 8, it.y + 4, "#ffaaaa", 6)
			if it.squash > 0:
				it.squash -= dt
			continue
		if it.type == "sign":
			continue
		it.t += dt * 3
		if it.drop_to_y >= 0.0:
			it.base_y = move_toward(it.base_y, it.drop_to_y, 240.0 * dt)
		it.y = it.base_y if it.type == "life_gem" and it.drop_to_y >= 0.0 else it.base_y + sin(it.t) * 2
		if it.type == "life_gem" and not it.pickup_ready:
			if is_equal_approx(it.base_y, it.drop_to_y):
				# A thrown crate may fall into the clear spot while the reward is dropping.
				if not it.landing_checked:
					it.landing_checked = true
					if gem_landing_blocked_by_crate(g, it.x, it.drop_to_y, true):
						var safe_spot := gem_landing_beside_crate(g, it.x, it.drop_to_y, it.drop_to_y, true)
						it.x = safe_spot.x
						it.drop_to_y = safe_spot.y
						if not is_equal_approx(it.base_y, it.drop_to_y):
							continue
				var occupied := g.players.any(func(p): return not p.dead and not p.out and p.box().intersects(it.box()))
				if not occupied:
					it.pickup_ready = true
			continue
		for p in g.players:
			if it.dead or p.dead or p.out or not p.box().intersects(it.box()):
				continue
			it.dead = true
			if it.type == "nut":
				p.score += 50; p.nuts += 1
				synth.play("pickup")
				float_text(g, it.x, it.y - 4, "+50", "#ffd966")
				spawn_burst(g, it.x + 6, it.y + 6, "#ffd966", 3)
				spawn_sparkle(g, it.x + 6, it.y + 6, "#ffe890", 5)
				if p.nuts % 50 == 0 and p.lives < p.max_lives:
					p.lives += 1
					float_text(g, it.x, it.y - 14, "+1 ENERGÍA", "#ff8aa0")
			elif it.type in ["gem", "life_gem"]:
				p.score += 250; p.nuts += 5
				synth.play("power")
				var tint := "#7af0ff"
				var shine := "#c8faff"
				var label := "+250"
				if it.type == "life_gem":
					p.attempts += 1
					tint = "#70ff91"
					shine = "#d8ffbd"
					label = "+1 VIDA"
				float_text(g, it.x, it.y - 4, label, tint)
				spawn_burst(g, it.x + 6, it.y + 6, tint, 5)
				spawn_sparkle(g, it.x + 6, it.y + 6, shine, 8)
			elif it.type == "heart":
				p.score += 100
				if p.lives < p.max_lives:
					p.lives += 1
					float_text(g, it.x, it.y - 4, "+1 ENERGÍA", "#ff8aa0")
				else:
					float_text(g, it.x, it.y - 4, "+100", "#ff8aa0")
				synth.play("power")
				spawn_burst(g, it.x + 6, it.y + 6, "#ff8aa0", 5)
				spawn_sparkle(g, it.x + 6, it.y + 6, "#ffd0dc", 7)

func update_particles(g: Game, dt: float) -> void:
	for p in g.particles:
		p["life"] -= dt
		p["vy"] += p["grav"] * dt
		p["x"] += p["vx"] * dt
		p["y"] += p["vy"] * dt
	g.particles = g.particles.filter(func(p): return p["life"] > 0)
	for t in g.texts:
		t["life"] -= dt
		t["y"] -= 20 * dt
	g.texts = g.texts.filter(func(t): return t["life"] > 0)

# Different bodies keep their original corner tolerances. Resolve every
# landing at the current top, because that already includes elevator motion.
func land_on_moving_platform(g: Game, body: Body, previous_slack: float, approach_slack := 0.0, ignored_platform := {}) -> bool:
	if body.vy < 0.0:
		return false
	var box := body.box()
	var previous_feet := body.prev_y + body.by + box.size.y
	for mp in g.platforms:
		if is_same(mp, ignored_platform):
			continue
		if box.position.x >= mp["x"] + mp["w"] or box.end.x <= mp["x"]:
			continue
		var previous_gap: float = previous_feet - mp["prev_y"]
		var current_gap: float = box.end.y - mp["y"]
		var already_supported := absf(previous_gap) < 0.01
		if previous_gap > previous_slack:
			continue
		if not already_supported and (current_gap < -approach_slack or current_gap < previous_gap):
			continue
		var x: float = body.x + mp["x"] - mp["prev_x"]
		var y: float = mp["y"] - body.by - box.size.y
		if not fits(g, body, x, y):
			x = body.x
			if not fits(g, body, x, y):
				continue
		body.x = x
		body.y = y
		body.vy = 0.0
		body.on_ground = true
		return true
	return false

func update_platforms(g: Game, dt: float) -> void:
	for mp in g.platforms:
		mp["prev_x"] = mp["x"]; mp["prev_y"] = mp["y"]
		var k := "x" if mp["axis"] == "h" else "y"
		var base: float = mp["base_x"] if k == "x" else mp["base_y"]
		mp[k] += mp["dir"] * mp["speed"] * dt
		if mp[k] > base + mp["range"]:
			mp[k] = base + mp["range"]; mp["dir"] = -1
		if mp[k] < base - mp["range"]:
			mp[k] = base - mp["range"]; mp["dir"] = 1

func update_camera(g: Game, dt: float) -> void:
	var lvl: Dictionary = g.level
	var ps := live_players(g)
	if ps.is_empty():
		ps = g.players.filter(func(p): return not p.out)
	if ps.is_empty():
		return
	var cx := 0.0
	var cy := 0.0
	for p in ps:
		cx += p.x + p.w / 2.0
		cy += p.y + p.h / 2.0
	cx /= ps.size()
	cy /= ps.size()
	if ps.size() == 1:
		cx += ps[0].dir * 24
	if phone_view_active:
		var phone_max_x := maxf(0, lvl["width"] * TILE - frame_width)
		var phone_max_y := phone_camera_bottom(lvl)
		var phone_min_y := minf(0, phone_max_y)
		var t := minf(1.0, dt * 6)
		var target_x := clampf(cx - frame_width / 2.0, 0, phone_max_x)
		var target_y := clampf(cy - frame_height * 0.66, phone_min_y, phone_max_y)
		g.cam_x = clampf(lerpf(g.cam_x, target_x, t), 0, phone_max_x)
		g.cam_y = clampf(lerpf(g.cam_y, target_y, t), phone_min_y, phone_max_y)
		return
	var max_x: float = max(0, lvl["width"] * TILE - W)
	var max_y: float = max(0, lvl["height"] * TILE - H)
	g.cam_x = clampf(lerpf(g.cam_x, clampf(cx - W / 2.0, 0, max_x), min(1.0, dt * 6)), 0, max_x)
	g.cam_y = clampf(lerpf(g.cam_y, clampf(cy - H / 2.0, 0, max_y), min(1.0, dt * 6)), 0, max_y)

func phone_camera_bottom(lvl: Dictionary) -> float:
	var padding := PHONE_GROUND_PADDING if frame_height > frame_width else 0
	return lvl["height"] * TILE - frame_height + padding

func complete_level(g: Game, entrant: Player) -> void:
	if g.completed:
		return
	g.completed = true
	g.complete_timer = EXIT_SEQUENCE
	g.exiting_player = entrant
	g.exit_from = Vector2(entrant.x + 8.0, g.exit["y"] + g.exit["h"])
	entrant.vx = 0.0
	entrant.vy = 0.0
	entrant.jump_buffer = 0.0
	if entrant.carrying != null:
		drop_carried(g, entrant)
	for p in g.players:
		if not p.out:
			p.score += 500
	synth.play("door")
	show_msg("¡Nivel completado!")

# ------------------------------------------------------------------ flow
func start_level(index: int, keep_stats := false) -> void:
	var prev: Array = game.players if game != null else []
	level_index = index
	game = load_level(index)
	if keep_stats:
		for p in game.players:
			if p.idx < prev.size():
				var old: Player = prev[p.idx]
				p.attempts = old.attempts
				p.out = old.out or p.attempts <= 0
				if p.out:
					p.lives = 0
				if not p.out and not old.dead and old.lives > 0:
					p.lives = old.lives
				p.score = old.score
				p.nuts = old.nuts
	if game.players.all(func(p): return p.out):
		show_game_over()
		return
	state = "intro"
	intro_t = 2.6
	synth.stop_music()
	update_camera(game, 1.0)

func on_level_complete() -> void:
	unlocked = min(GameData.LEVELS.size(), max(unlocked, level_index + 2))
	write_save()
	save_web_progress(unlocked)
	if level_index >= GameData.LEVELS.size() - 1:
		var to_victory := func():
			state = "victory"
			menu_sel = 0
			end_t = 0.7
			synth.play_music("ending")
			synth.play("win")
		synth.play_music("ending")
		start_story(Story.ENDING, to_victory)
	else:
		start_level(level_index + 1, true)

func show_game_over() -> void:
	state = "gameover"
	menu_sel = 0
	end_t = 0.7
	synth.stop_music()
	synth.play("lose")

func toggle_pause() -> void:
	if state == "playing":
		state = "paused"
		menu_sel = 0
		synth.play("pause")
		synth.stop_music()
	elif state == "paused":
		state = "playing"
		if game.boss_active and game.boss != null and game.boss.alive and game.boss.kind == "baron" and game.boss.phase == 2:
			var cue_offset := BARON_TRANSFORM_TIME
			if game.boss.state == "transform":
				cue_offset -= game.boss.state_t
			synth.play_music("crimson_shift", cue_offset)
		else:
			synth.play_music(game.level["music"] if not game.boss_active or not game.boss.alive else ("final" if game.boss.kind == "baron" else "boss"))

func go_menu() -> void:
	state = "menu"
	game = null
	menu_sel = 0
	msg_text = ""
	msg_t = 0.0
	synth.play_music("menu")

func toggle_mute() -> void:
	synth.set_muted(not synth.muted)
	write_save()

func total_score() -> int:
	var s := 0
	if game != null:
		for p in game.players:
			s += p.score
	return s

# ------------------------------------------------------------------ menus
# Main-menu rows: vertical position of the first option.
const MENU_OPTIONS_Y := 69.0
const DESKTOP_MENU_OPTION_STEP := 12
const CONTROLS_MENU_ROW := 3
const TITLE_CRATE_TOP_INSET := 50
const TITLE_GROUND_HEIGHT := 12
const MENU_FOOTER_LINE_GAP := 9

func menu_items() -> Array:
	var items := ["JUGAR", "NIVELES", "SONIDO: %s" % ("OFF" if synth.muted else "ON"), "CONTROLES"]
	# browsers have no window to quit from: the web build omits the exit row
	if not OS.has_feature("web"):
		items.append("SALIR DEL JUEGO")
	return items

func menu_nav(count: int) -> void:
	if pressed(MENU_UP):
		menu_sel = posmod(menu_sel - 1, count); synth.play("select")
	if pressed(MENU_DOWN):
		menu_sel = posmod(menu_sel + 1, count); synth.play("select")

func update_menu() -> void:
	var items := menu_items()
	menu_nav(items.size())
	var toggle_side := pressed(MENU_LEFT) or pressed(MENU_RIGHT)
	if pressed(MENU_OK) or (toggle_side and menu_sel == 2):
		synth.play("select")
		menu_activate()

func title_pointer_row(pointer: Vector2) -> int:
	if not title_menu_hit.has_point(pointer) or pointer.y < title_options_top:
		return -1
	var row := floori((pointer.y - title_options_top) / DESKTOP_MENU_OPTION_STEP)
	return row if row < menu_items().size() else -1

func menu_activate() -> void:
	match menu_sel:
		0:
			seen_boss.clear()
			synth.play_music("story")
			start_story(Story.INTRO, func(): start_level(0, false))
		1:
			state = "levelselect"
			menu_sel = maxi(0, unlocked - 1)
		2: toggle_mute()
		CONTROLS_MENU_ROW: open_controls()
		4: quit_game()

func open_controls() -> void:
	state = "controls"
	menu_sel = CONTROLS_MENU_ROW
	msg_t = 0.0


func close_controls() -> void:
	synth.play("select")
	state = "menu"
	menu_sel = CONTROLS_MENU_ROW


func update_controls() -> void:
	if pressed(MENU_BACK) or pressed(MENU_OK):
		close_controls()


func controls_rows() -> Array:
	if web_touch_enabled:
		return [
			["IZQ/DER", "MOVERSE"],
			["A", "SALTAR"],
			["B", "AGARRAR O TIRAR CAJAS"],
			["ABAJO", "AGACHARSE O CUBRIRSE"],
			["ABAJO", "BAJAR DE PLATAFORMA"],
			["ARRIBA + B", "TIRAR HACIA ARRIBA"],
			["ARRIBA O A", "ENTRAR POR LA PUERTA"],
			["II", "PAUSA"],
		]
	return [
		["MOVERSE", "FLECHAS IZQ./DER. O A/D"],
		["SALTAR", "Z, ESPACIO, ARRIBA, K, 0, ENTER"],
		["AGARRAR / TIRAR CAJA", "X, J, L, 1 O PUNTO"],
		["TIRAR CAJA HACIA ARRIBA", "ARRIBA O W + X"],
		["AGACHARSE / CUBRIRSE", "ABAJO O S EN EL PISO"],
		["BAJAR DE PLATAFORMA", "ABAJO O S"],
		["ENTRAR POR LA PUERTA", "ARRIBA, W O SALTAR"],
		["PAUSA", "ESC O P"],
		["SONIDO", "M"],
	]


func quit_game() -> void:
	get_tree().quit()

func update_level_select() -> void:
	var n: int = GameData.LEVELS.size()
	if pressed(MENU_LEFT):
		menu_sel = posmod(menu_sel - 1, n); synth.play("select")
	if pressed(MENU_RIGHT):
		menu_sel = posmod(menu_sel + 1, n); synth.play("select")
	if pressed(MENU_UP) or pressed(MENU_DOWN):
		menu_sel = posmod(menu_sel + 5, n); synth.play("select")
	if pressed(MENU_BACK):
		go_menu()
		return
	if pressed(MENU_OK):
		activate_selected_level()

func activate_selected_level() -> void:
	if menu_sel + 1 <= unlocked:
		synth.play("select")
		start_level(menu_sel, false)
	else:
		synth.play("bump")

const PAUSE_ITEMS := ["CONTINUAR", "VOLVER AL MENÚ PRINCIPAL"]

func update_pause_menu() -> void:
	menu_nav(PAUSE_ITEMS.size())
	if pressed(MENU_OK):
		synth.play("select")
		if menu_sel == 0:
			toggle_pause()
		else:
			go_menu()

func update_end_menu() -> void:
	if end_t > 0:
		end_t -= DT
		just.clear()
		return
	if pressed(MENU_OK) or (state == "gameover" and pressed(MENU_BACK)):
		synth.play("select")
		go_menu()

# ------------------------------------------------------------------ story scenes
func start_story(panels: Array, done: Callable) -> void:
	if not story_enabled or panels.is_empty():
		done.call()
		return
	story = panels
	story_i = 0
	story_chars = 0.0
	story_t = 0.0
	story_done = done
	state = "story"
	just.clear()

func end_story() -> void:
	story = []
	var d := story_done
	story_done = Callable()
	if d.is_valid():
		d.call()

const STORY_NEXT := [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_Z, KEY_X, KEY_F, KEY_G, KEY_K, KEY_L, "TouchJump", "TouchBox", "Pad0Jump", "Pad1Jump", "Pad0Act", "Pad1Act"]

func update_story() -> void:
	story_t += DT
	if story.is_empty():
		return
	var line: String = story[story_i]["text"]
	var full: int = line.length()
	var before := int(story_chars)
	story_chars = minf(full, story_chars + DT * 42.0)
	var now := int(story_chars)
	if now != before and now % 3 == 0 and line[now - 1] != " ":
		synth.play("blip")
	if pressed([KEY_ESCAPE, KEY_P, KEY_BACKSPACE]):
		end_story()
		return
	if pressed(STORY_NEXT):
		if story_chars < full:
			story_chars = full
		else:
			story_i += 1
			story_chars = 0.0
			synth.play("select")
			if story_i >= story.size():
				end_story()

func draw_story(over_level: bool) -> void:
	if story.is_empty():
		return
	var p: Dictionary = story[story_i]
	var who: String = p["who"]
	var tx := 16 if who.is_empty() else 70
	var text_top := 10 if who.is_empty() else 18
	var chars := 58 if who.is_empty() else 50
	if phone_view_active:
		chars = mini(chars, (frame_width - tx - 12) / 6)
	var lines := wrap_text(p["text"], chars)
	var box_height := maxi(58, text_top + lines.size() * 10 + 9) if phone_view_active else 58
	# On phones, keep the arena visible behind a compact boss dialogue.
	var cover_edges := not (web_phone_view and over_level)
	if cover_edges:
		Art.R(fb, 0, 0, frame_width, 18, "#000000")
	var by := frame_height - box_height - 6.0
	if cover_edges:
		Art.R(fb, 0, by - 4, frame_width, frame_height - by + 4, "#000000")
	Art.R(fb, 6, by, frame_width - 12, box_height, "#2a1c10"); Art.R(fb, 7, by + 1, frame_width - 14, box_height - 2, "#100c14")
	Art.R(fb, 6, by, frame_width - 12, 1, "#c89040"); Art.R(fb, 6, by + box_height - 1, frame_width - 12, 1, "#7a5420")
	if who != "":
		Art.R(fb, 12, by + 4, 50, 50, "#c89040"); Art.R(fb, 13, by + 5, 48, 48, "#1c1424")
		var key := ""
		var k := 1
		if who == "nico" or who == "lila":
			key = ("hero" if who == "nico" else "hero2") + ("_idle2_r" if int(story_t * 2) % 2 == 0 else "_idle_r")
			k = 2
		else:
			key = "bb_%s%d" % [who, int(story_t * 3) % 2 + 1]
		if S.has(key):
			var img := StoryArt.big(S, key, k)
			var src := Rect2i(Vector2i.ZERO, img.get_size())
			var py := by + 53 - img.get_height()
			if img.get_height() > 48:
				src = Rect2i(0, 0, img.get_width(), 48)
				py = by + 5
			var px := 37 - src.size.x / 2
			fb.blend_rect(img, src, Vector2i(int(px), int(py)))
		text(Story.speaker_name(who), 70, by + 6, "#f8c860", 1, 0)
	var left := int(story_chars)
	for i in lines.size():
		var ln: String = lines[i]
		var visible := clampi(left, 0, ln.length())
		text(ln.substr(0, visible), tx, by + text_top + i * 10, "#f8f0e0", 1, 0)
		left -= ln.length() + 1
	if story_chars >= p["text"].length() and int(story_t * 3) % 2 == 0:
		var arrow_y := by + box_height - 10
		Art.R(fb, frame_width - 20, arrow_y, 6, 2, "#f8c860"); Art.R(fb, frame_width - 19, arrow_y + 2, 4, 1, "#f8c860"); Art.R(fb, frame_width - 18, arrow_y + 3, 2, 1, "#f8c860")
	text("II saltar" if web_touch_enabled else "ESC saltar", frame_width - 8, 6, "#eeeafe" if web_touch_enabled else "#8a8aa0", 1, 2)

# ------------------------------------------------------------------ save
func read_save_file(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var data = JSON.parse_string(f.get_as_text())
	return data if data is Dictionary else {}

func valid_saved_level(value: Variant) -> bool:
	return (value is int or value is float) and value >= 1 and value <= GameData.LEVELS.size() and floorf(value) == value

func load_save() -> void:
	var data := read_save_file(save_path)
	var level = data.get("unlocked")
	if valid_saved_level(level):
		unlocked = maxi(unlocked, int(level))
	var muted = data.get("muted")
	if muted is bool:
		synth.set_muted(muted)

func load_web_progress() -> void:
	if not OS.has_feature("web"):
		return
	var script := """(() => {
		try { return window.localStorage.getItem('%s') || ''; }
		catch (error) { return ''; }
	})()""" % WEB_PROGRESS_KEY
	apply_web_progress_value(JavaScriptBridge.eval(script, true))

func apply_web_progress_value(raw) -> void:
	if not (raw is String) or not raw.is_valid_int():
		return
	var stored_level := int(raw)
	if stored_level >= 2 and stored_level <= GameData.LEVELS.size():
		unlocked = maxi(unlocked, stored_level)

func save_web_progress(highest_level: int) -> void:
	var level_count := GameData.LEVELS.size()
	if not OS.has_feature("web") or highest_level < 2 or highest_level > level_count:
		return
	# Keep the highest value even if another open tab unlocks a later level.
	var script := """(() => {
		try {
			const storage = window.localStorage;
			const key = '%s';
			const next = %d;
			const raw = storage.getItem(key);
			const saved = /^[0-9]+$/.test(raw || '') ? Number(raw) : 1;
			if (!Number.isInteger(saved) || saved < 2 || saved > %d || next > saved) {
				storage.setItem(key, String(next));
			}
		} catch (error) { /* The native save still works if available. */ }
	})();""" % [WEB_PROGRESS_KEY, highest_level, level_count]
	JavaScriptBridge.eval(script, true)

func write_save() -> void:
	var saved = read_save_file(save_path).get("unlocked")
	var highest := maxi(unlocked, int(saved)) if valid_saved_level(saved) else unlocked
	var temp_path := "%s.%d.%d.tmp" % [save_path, OS.get_process_id(), Time.get_ticks_usec()]
	var f := FileAccess.open(temp_path, FileAccess.WRITE)
	if f == null:
		push_warning("No se pudo preparar el guardado.")
		return
	f.store_string(JSON.stringify({"unlocked": highest, "muted": synth.muted}))
	f.flush()
	var write_error := f.get_error()
	f.close()
	# Keep the last valid save until its replacement is fully written.
	if write_error != OK or DirAccess.rename_absolute(temp_path, save_path) != OK:
		DirAccess.remove_absolute(temp_path)
		push_warning("No se pudo guardar el progreso.")

# ------------------------------------------------------------------ render
var ox := 0.0
var oy := 0.0

func WR(x: float, y: float, w: float, h: float, col: String) -> void:
	Art.R(fb, x - ox, y - oy, w, h, col)

func blit(img: Image, x: float, y: float) -> void:
	fb.blend_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), Vector2i(int(round(x - ox)), int(round(y - oy))))

func text(t: String, x: float, y: float, col: String, scale := 1, align := 0) -> void:
	PixelFont.draw(fb, t, int(x), int(y), Art.C(col), scale, align, Color(0, 0, 0, 1))

func draw_float_text(t: Dictionary) -> void:
	if t["life"] < 0.05:
		return
	var x: float = t["x"] - ox + 6
	var y: float = t["y"] - oy - 6
	var heart_loss: bool = t.get("heart_loss", false)
	if not heart_loss and not t["score"]:
		text(t["text"], x, y, t["col"], 1, 1)
		return
	if x < -6.0 or x > frame_width + 6.0 or y < -6.0 or y >= frame_height:
		return
	var scale := 1.5 if (web_touch_enabled or phone_view_active) else 1.0
	var img: Image
	if heart_loss:
		img = S["ui_heart_loss_touch" if scale == 1.5 else "ui_heart_loss"]
	else:
		img = PixelFont.score_image(t["text"], Art.C(t["col"]), scale)
	var pos := Vector2i(clampi(roundi(x - img.get_width() * 0.5), 1, maxi(1, frame_width - img.get_width() - 1)),
		maxi(0, roundi(y - (scale - 1) * 5 - 1)))
	fb.blend_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), pos)

func render() -> void:
	var story_bg: String = story[story_i]["bg"] if state == "story" and not story.is_empty() else ""
	var show_level := game != null and (story_bg == "game" or state in ["intro", "playing", "paused", "gameover", "victory"])
	# The camera scale belongs to the session, not to a chapter or boss overlay.
	var close_view := web_phone_view and (game == null or game.players.size() == 1)
	if close_view != phone_view_active:
		phone_view_active = close_view
		resize_web_frame()
		if not phone_view_active and game != null:
			update_camera(game, 1.0)
	ox = 0; oy = 0
	var message_y := 50
	if state == "story" and story_bg != "game":
		StoryArt.draw_scene(fb, story_bg, story_t, S)
	elif show_level:
		message_y = maxi(message_y, render_game(game) + 4)
	else:
		render_menu_background()
	ox = 0; oy = 0
	match state:
		"menu": draw_main_menu()
		"controls": draw_controls()
		"levelselect": draw_level_select()
		"intro": draw_intro()
		"story": draw_story(show_level)
		"playing":
			if danger_t > 0:
				draw_danger()
		"paused":
			fb.blend_rect(pause_dither, Rect2i(0, 0, frame_width, frame_height), Vector2i.ZERO)
			draw_panel_menu("PAUSA", PAUSE_ITEMS, [])
		"gameover":
			fb.blend_rect(pause_dither, Rect2i(0, 0, frame_width, frame_height), Vector2i.ZERO)
			draw_panel_menu("GAME OVER", ["VOLVER AL MENÚ"], ["Puntuación: %d" % total_score()])
		"victory":
			fb.blend_rect(pause_dither, Rect2i(0, 0, frame_width, frame_height), Vector2i.ZERO)
			draw_panel_menu("¡VICTORIA!", ["VOLVER AL MENÚ"], ["Has rescatado el bosque", "y derrotado al Barón Mapache.", "Puntuación total: %d" % total_score()])
	if msg_t > 0 and msg_text != "" and state != "story":
		var lines := wrap_text(msg_text, (frame_width - 16) / 6) if phone_view_active else [msg_text]
		var w := 0
		for line in lines:
			w = maxi(w, PixelFont.width(line) + 12)
		var h := 14 + (lines.size() - 1) * 9
		var x := (frame_width - w) / 2.0
		Art.R(fb, x, message_y, w, h, "#101018")
		Art.R(fb, x, message_y, w, 1, "#6a6c88"); Art.R(fb, x, message_y + h - 1, w, 1, "#6a6c88")
		for i in lines.size():
			text(lines[i], frame_width / 2.0, message_y + 4 + i * 9, "#f8f8f8", 1, 1)
	tex.update(fb)

func draw_level_backdrop(theme: String, cam_x: float, time: float) -> void:
	if not web_touch_enabled:
		Art.draw_parallax(fb, theme, cam_x, time)
		return
	# On phones, reuse the scenery while the terrain, actors and ambient effects animate every frame.
	var size := fb.get_size()
	if mobile_backdrop == null or mobile_backdrop_theme != theme or mobile_backdrop.get_size() != size:
		mobile_backdrop = Image.create_empty(size.x, size.y, false, Image.FORMAT_RGBA8)
		Art.draw_parallax(mobile_backdrop, theme, 0.0, 0.0)
		mobile_backdrop_theme = theme
	fb.blit_rect(mobile_backdrop, Rect2i(Vector2i.ZERO, size), Vector2i.ZERO)

func baron_transform_camera(g: Game, follow: Vector2, max_x: float, max_y: float) -> Vector2:
	if g.boss == null or g.boss.kind != "baron" or g.boss.state != "transform":
		return follow
	# Render-only pan: the gameplay camera stays with its original target.
	var progress := 1.0 - clampf(g.boss.state_t / BARON_TRANSFORM_TIME, 0.0, 1.0)
	var weight := smoothstep(0.0, 0.19, progress) * (1.0 - smoothstep(0.76, 1.0, progress))
	var boss_center: Vector2 = g.boss.box().get_center()
	var focus := Vector2(clampf(boss_center.x - frame_width * 0.5, 0.0, max_x),
		clampf(boss_center.y - frame_height * 0.5, minf(0.0, max_y), max_y))
	return follow.lerp(focus, weight)

func render_game(g: Game) -> int:
	var lvl: Dictionary = g.level
	# Follow the existing camera while revealing the extra area around it.
	var max_x := maxf(0, lvl["width"] * TILE - frame_width)
	var max_y: float = lvl["height"] * TILE - frame_height
	if phone_view_active:
		max_y = phone_camera_bottom(lvl)
	var offset := Vector2i.ZERO if phone_view_active else layout_offset
	var follow := Vector2(clampf(g.cam_x - offset.x, 0, max_x),
		clampf(g.cam_y - offset.y, minf(0, max_y), max_y))
	var camera := baron_transform_camera(g, follow, max_x, max_y)
	var cam_x := floorf(camera.x)
	var cam_y := floorf(camera.y)
	# Render-only art identity: terrain, hazards and physics keep the original theme.
	var visuals: String = Art.scene_theme(lvl)
	draw_level_backdrop(visuals, cam_x, g.time)
	var transforming: bool = g.boss != null and g.boss.state == "transform"
	var shake_view := g.shake > 0 and not web_phone_view and not transforming
	ox = cam_x - (fxr.randf_range(-2, 2) if shake_view else 0.0)
	oy = cam_y - (fxr.randf_range(-2, 2) if shake_view else 0.0)
	var x0 := int(cam_x / TILE) - 1
	var x1 := int((cam_x + frame_width) / TILE) + 2
	var y0 := int(cam_y / TILE) - 1
	var y1 := int((cam_y + frame_height) / TILE) + 2
	var th: String = lvl["theme"]
	var left_edge := cam_x - 40.0
	var right_edge := cam_x + frame_width + 40.0
	# pits read as deep dark holes instead of showing the bottom of the sky
	for tx in range(maxi(0, x0), mini(lvl["width"], x1 + 1)):
		if is_solid(tile_at(lvl, tx, lvl["height"] - 1)):
			continue
		var top := -1
		for d in range(1, 12):
			top = floor_top(lvl, tx - d)
			if top < 0:
				top = floor_top(lvl, tx + d)
			if top >= 0:
				break
		if top >= 0:
			var py := top * TILE + 8
			if visuals == "sewer":
				# Only dress the drop as flowing water; the collision and fall rules stay unchanged.
				var ripple := posmod(int(g.time * 14.0) + tx * 7, 12)
				WR(tx * TILE, py, TILE, 3, "#3b8a8e")
				WR(tx * TILE, py + 3, TILE, 7, "#24585d")
				WR(tx * TILE, py + 10, TILE, 400, "#102c35")
				WR(tx * TILE + ripple, py + 4, 4, 1, "#70b3aa")
			else:
				WR(tx * TILE, py, TILE, 4, "#ffb144" if th == "volcano" else "#4a3448")
				WR(tx * TILE, py + 4, TILE, 6, "#b73b25" if th == "volcano" else "#2e2030")
				WR(tx * TILE, py + 10, TILE, 400, "#421426" if th == "volcano" else "#160e1c")
	# tiles: prepared once per level (variants, edges, depth, lips, decorations)
	if g.tiles == null:
		g.tiles = TileArt.build_level(lvl, T, S)
	var cells: Array = g.tiles["cells"]
	var over: Array = g.tiles["over"]
	var c0 := maxi(0, x0)
	var c1 := mini(cells.size() - 1, x1)
	var sy0 := int(round(oy)) - 16
	for tx in range(c0, c1 + 1):
		for e in cells[tx]:
			var ey: int = e[2]
			if ey < sy0 or ey > sy0 + frame_height + 16:
				continue
			if e[3]:
				fb.blit_rect(e[0], Rect2i(0, 0, TILE, TILE), Vector2i(int(round(e[1] - ox)), int(round(ey - oy))))
			else:
				blit(e[0], e[1], ey)
	for tx in range(maxi(0, c0 - 1), mini(cells.size() - 1, c1 + 1) + 1):
		for e in over[tx]:
			blit(e[0], e[1], e[2])
	for mp in g.platforms:
		for k in 3:
			blit(TileArt.plat(T, th, k == 0, k == 2, visuals), mp["x"] + k * 16, mp["y"] - 4)
	draw_boss_gate(g)
	draw_shadows(g, cam_x)
	if g.exit != null:
		var ex: Dictionary = g.exit
		var near_exit: bool = live_players(g).any(func(p): return abs((p.x + p.w / 2.0) - (ex["x"] + 12)) < 28 and abs((p.y + p.h / 2.0) - (ex["y"] + 16)) < 40)
		if not ex["locked"]:
			blit_c(Backdrop.glow(26 + int(g.time * 4) % 3, "#7af0ff", 0.34), ex["x"] + 12, ex["y"] + 16)
		var gap := exit_gap(g)
		blit(S["door"] if gap == 0 else S["door_%d" % gap], ex["x"], ex["y"])
		if ex["locked"]:
			for yy in range(0, 32, 2):
				WR(ex["x"], ex["y"] + yy, 24, 1, "#2a1c2c")
			text("JEFE", ex["x"] - ox + 12, ex["y"] - oy - 9, "#ffd966", 1, 1)
		else:
			for k in 4:
				var a := g.time * 2.2 + k * TAU / 4.0
				WR(ex["x"] + 12 + cos(a) * 17, ex["y"] + 16 + sin(a) * 21, 1, 1, "#e0fcff")
				WR(ex["x"] + 12 + cos(a - 0.3) * 17, ex["y"] + 16 + sin(a - 0.3) * 21, 1, 1, "#7af0ff")
			if near_exit and not g.completed:
				# keep the hint fully on screen: the door sits close to the right edge
				var tip := "ENTRA A LA PUERTA CON SALTO"
				var tw := PixelFont.width(tip)
				text(tip, clampf(ex["x"] - ox + 12 - tw / 2.0, 6, frame_width - tw - 6), ex["y"] - oy - 10, "#f8f8f8", 1, 0)
	for it in g.items:
		if it.dead or it.x < left_edge or it.x > right_edge:
			continue
		match it.type:
			"spring": blit(S["spring"], it.x, it.y + (3 if it.squash > 0 else 0))
			"sign": Art.route_sign(fb, int(it.x - ox), int(it.y - oy))
			"life_gem": draw_life_gem(it, g.time)
			_:
				var bob := sin(g.time * 4 + it.t) * 2
				var gl: Array = ITEM_GLOW.get(it.type, [])
				if not gl.is_empty():
					blit_c(Backdrop.glow(gl[1] + int(g.time * 3 + it.t) % 2, gl[0], gl[2]), it.x + 6, it.y + 6 + bob)
				blit(S[it.type], it.x, it.y + bob)
				if fposmod(g.time * 0.7 + it.t, 1.4) < 0.18:
					var sx: float = it.x + (3 if it.type != "nut" else 4)
					var sy: float = it.y + bob + 3
					WR(sx - 1, sy, 3, 1, "#ffffff"); WR(sx, sy - 1, 1, 3, "#ffffff")
	for c in g.crates:
		if not c.dead and not c.carried and c.x >= left_edge and c.x <= right_edge:
			blit(S["crate"], c.x, c.y)
	for e in g.enemies:
		if e.alive and e.x >= left_edge and e.x <= right_edge:
			draw_enemy(e, g.time)
	if g.boss != null and g.boss.alive:
		draw_boss(g.boss, g.time)
	for p in g.players:
		if not p.out and p != g.exiting_player:
			draw_player(p, g.time)
	if g.exiting_player != null:
		draw_exit_entrant(g)
	if g.players.size() > 1:
		for p in g.players:
			if p.out or p.dead or p == g.exiting_player:
				continue
			var lift := 31 if (p.carrying != null and not p.hiding) else 17
			text("P%d" % (p.idx + 1), p.x - ox + 8, p.y - oy - lift, "#f8d858" if p.idx == 0 else "#78d8f8", 1, 1)
	for pr in g.projectiles:
		blit(S[pr.get("sprite", "rock")], pr["x"], pr["y"])
	draw_meteor(g)
	for p in g.particles:
		if p["life"] < 0.05 and p.get("shape") != "knockout":
			continue
		match p.get("shape", ""):
			"knockout":
				var phase := clampi(floori((0.20 - p["life"]) * 20.0), 0, 3)
				blit_c(FX.knockout(phase), p["x"], p["y"])
			"puff":
				var k: float = p["life"] / p["max"]
				blit_c(FX.puff(int(p["r0"] + (1.0 - k) * p["grow"]), p["col"], 0.75 * k + 0.1), p["x"], p["y"])
			"star":
				var sx: float = round(p["x"])
				var sy: float = round(p["y"])
				WR(sx - 1, sy, 3, 1, p["col"]); WR(sx, sy - 1, 1, 3, p["col"])
				if p["life"] > 0.3:
					WR(sx - 2, sy, 1, 1, p["col"]); WR(sx + 2, sy, 1, 1, p["col"]); WR(sx, sy - 2, 1, 1, p["col"]); WR(sx, sy + 2, 1, 1, p["col"])
				WR(sx, sy, 1, 1, "#ffffff")
			_:
				WR(round(p["x"]), round(p["y"]), p["size"], p["size"], p["col"])
	Backdrop.ambient(fb, th, cam_x, g.time)
	if not web_touch_enabled:
		for vp in FX.vignette_parts(th, fb.get_size()):
			var vi: Image = vp[0]
			fb.blend_rect(vi, Rect2i(Vector2i.ZERO, vi.get_size()), Vector2i(vp[1], vp[2]))
	for t in g.texts:
		draw_float_text(t)
	ox = 0; oy = 0
	var boss_bar_y := draw_hud(g)
	if g.boss != null and g.boss.alive and g.boss_active:
		draw_boss_bar(g.boss, boss_bar_y)
		return boss_bar_y + 22
	return boss_bar_y

const ITEM_GLOW := {"nut": ["#ffd060", 9, 0.26], "gem": ["#7af0ff", 12, 0.36], "heart": ["#ff7a9a", 11, 0.32]}

func draw_meteor(g: Game) -> void:
	var event := g.meteor
	if event == null or g.completed or event.phase not in ["warning", "falling", "impact"]:
		return
	var x := event.target.x
	var y := event.target.y
	if event.phase == "impact":
		var pulse := ceilf(event.remaining / METEOR_FLASH * 4.0) * 0.25
		blit_c(Backdrop.glow(16, "#ff9735", 0.65 * pulse), x, y - 4.0)
		WR(x - 9, y - 3, 18, 2, "#ffb54f")
		return
	var ink := "#ffe788" if fmod(event.remaining, 0.24) >= 0.12 else "#ff9d46"
	WR(x - METEOR_RADIUS, y - 2, METEOR_RADIUS * 2, 2, ink)
	WR(x - METEOR_RADIUS, y - 7, 2, 5, ink)
	WR(x + METEOR_RADIUS - 2, y - 7, 2, 5, ink)
	if event.phase == "warning":
		var badge_y := maxf(y - 23, oy + 2)
		WR(x - 4, badge_y, 8, 13, "#362335")
		WR(x - 1, badge_y + 2, 2, 5, ink)
		WR(x - 1, badge_y + 9, 2, 2, ink)
		return
	blit_c(Backdrop.glow(13, "#ff7433", 0.52), x, event.y - 5.0)
	WR(x - 3, event.y - 19, 5, 15, "#e55b36")
	WR(x - 1, event.y - 17, 3, 12, "#ffb248")
	WR(x + 4, event.y - 15, 2, 7, "#ffd47a")
	blit_c(S["alley_meteor"], x, event.y)

func draw_life_gem(it: Item, time: float) -> void:
	var bob := 0.0 if it.drop_to_y >= 0.0 else sin(time * 4 + it.t) * 2
	var x := it.x + 6.0
	var y := it.y + bob
	var beat := fposmod(time + it.t * 0.19, 1.6)
	var shine := beat < 0.22
	blit_c(Backdrop.glow(17 if shine else 15, "#78ffa0", 0.5 if shine else 0.4), x, y + 5)
	blit(S["life_gem"], it.x, y)
	if shine:
		# A short stepped cross, never a full-screen flash.
		var sx := x - 5
		var sy := y + 1
		var arm := 2 if beat >= 0.055 and beat < 0.16 else 1
		WR(sx - arm, sy, arm * 2 + 1, 1, "#cdffb2")
		WR(sx, sy - arm, 1, arm * 2 + 1, "#cdffb2")
		WR(sx, sy, 1, 1, "#ffffff")
		if arm == 2:
			WR(x + 7, y + 5, 1, 1, "#adff87")

func blit_c(img: Image, x: float, y: float) -> void:
	blit(img, x - img.get_width() / 2.0, y - img.get_height() / 2.0)

# the first surface under (cx, feet): tiles, one-way planks or moving platforms; INF if none near
func ground_below(g: Game, cx: float, feet: float) -> float:
	var lvl: Dictionary = g.level
	var tx := int(floor(cx / TILE))
	var best := INF
	var ty0 := int(floor((feet - 2) / TILE))
	for ty in range(maxi(ty0, 0), ty0 + 7):
		var ch := tile_at(lvl, tx, mini(ty, lvl["height"] - 1))
		if ty >= lvl["height"] and not is_solid(ch):
			break
		if is_solid(ch) or ch == "P" or ch == "-":
			var sy := float(ty * TILE)
			if sy >= feet - 2:
				best = sy
			break
	for mp in g.platforms:
		if cx >= mp["x"] and cx <= mp["x"] + mp["w"] and mp["y"] >= feet - 2 and mp["y"] < best:
			best = mp["y"]
	return best

# Barrier in front of the level exit. Solid ("!" tiles) while the boss lives;
# the tiles are cleared and the energy field disappears once the guardian dies.
func draw_boss_gate(g: Game) -> void:
	if g.gate_tx < 0:
		return
	var gx := float(g.gate_tx * TILE)
	var floor_y := float(g.level["height"] * TILE)
	for ty in g.level["height"]:
		var ch := tile_at(g.level, g.gate_tx, ty)
		if ch == "!":
			continue
		if is_solid(ch):
			floor_y = float(ty * TILE)
			break
	if g.gate_open:
		# stubs left behind so the opened passage still reads as a gate
		for side in [1.0, 12.0]:
			WR(gx + side, floor_y - 5, 3, 5, "#3a2444")
			WR(gx + side + 1, floor_y - 4, 1, 3, "#8a6a2a")
			WR(gx + side, floor_y - 6, 3, 1, "#ffd966")
		return
	# frame posts
	WR(gx + 1, 0, 2, floor_y, "#2e2030")
	WR(gx + 13, 0, 2, floor_y, "#2e2030")
	WR(gx + 2, 0, 1, floor_y, "#8a6a2a")
	WR(gx + 14, 0, 1, floor_y, "#8a6a2a")
	# dark energy panel between the posts
	WR(gx + 4, 0, 8, floor_y, "#3a2408")
	WR(gx + 5, 0, 1, floor_y, "#7a4a10")
	WR(gx + 10, 0, 1, floor_y, "#7a4a10")
	# energy bars drifting upward
	var y := floor_y - fposmod(g.time * 28.0, 16.0)
	while y > 0:
		WR(gx + 3, y, 10, 2, "#7a4a10")
		WR(gx + 4, y, 8, 1, "#ffd966")
		y -= 16.0
	# sparks running up the field
	for k in 3:
		var sy := floor_y - fposmod(g.time * 42.0 + k * 51.0, floor_y)
		WR(gx + 5, sy, 6, 7, "#fff2b0")
	# padlock at eye height
	var ly := floor_y - 42.0
	WR(gx + 4, ly, 8, 8, "#5a3a10")
	WR(gx + 5, ly + 1, 6, 5, "#ffd966")
	WR(gx + 7, ly + 2, 2, 2, "#7a4a10")
	WR(gx + 6, ly - 2, 4, 2, "#8a6a2a")
	WR(gx + 7, ly - 3, 2, 1, "#ffd966")

func draw_shadow(g: Game, cx: float, feet: float, w: int) -> void:
	var sy := ground_below(g, cx, feet)
	if sy == INF or sy - feet > 100:
		return
	var k := clampf(1.0 - (sy - feet) / 110.0, 0.25, 1.0)
	var sw := int(w * (0.55 + 0.45 * k))
	blit(FX.shadow(sw, k), round(cx - sw / 2.0), sy - 2)

func draw_shadows(g: Game, cam_x: float) -> void:
	var lo := cam_x - 40
	var hi := cam_x + frame_width + 40
	for it in g.items:
		if not it.dead and it.type in ["nut", "gem", "life_gem", "heart"] and it.x > lo and it.x < hi:
			draw_shadow(g, it.x + 6, it.base_y + 12, 8)
	for c in g.crates:
		if not c.dead and not c.carried and c.x > lo and c.x < hi:
			draw_shadow(g, c.x + 8, c.y + 16, 16)
	for e in g.enemies:
		if e.alive and not (e.type == "mole" and e.hidden) and e.x > lo and e.x < hi:
			draw_shadow(g, e.x + e.w / 2.0, e.y + e.h, 14)
	if g.boss != null and g.boss.alive:
		draw_shadow(g, g.boss.x + 14, g.boss.y + 30, 30)
	for p in g.players:
		if not p.out and not p.dead and p != g.exiting_player:
			draw_shadow(g, p.x + 8, p.y + 16, 12)

func exit_gap(g: Game) -> int:
	if not g.completed:
		return 0
	var elapsed := EXIT_SEQUENCE - g.complete_timer
	var open := minf(elapsed / EXIT_OPEN_TIME, (EXIT_SEQUENCE - elapsed) / (EXIT_SEQUENCE - EXIT_ENTER_END))
	return clampi(roundi(open * 15.0), 0, 15)

func draw_exit_entrant(g: Game) -> void:
	var elapsed := EXIT_SEQUENCE - g.complete_timer
	if elapsed >= EXIT_ENTER_END:
		return
	var p := g.exiting_player
	var ex: Dictionary = g.exit
	var threshold := Vector2(ex["x"] + 13, ex["y"] + ex["h"])
	var walk := clampf((elapsed - EXIT_OPEN_TIME) / (EXIT_ENTER_END - EXIT_OPEN_TIME), 0.0, 1.0)
	var dir := "r" if g.exit_from.x <= threshold.x else "l"
	var pose := "run%d" % (int(walk * 9) % 4 + 1) if walk > 0.0 else "idle"
	var pos := g.exit_from.lerp(threshold, minf(walk * 1.45, 1.0))
	var retreat := clampf((walk - 0.45) / 0.55, 0.0, 1.0)
	var sprite: Image = S["%s_%s_%s" % [p.skin, pose, dir]]
	if retreat > 0.0:
		var size := maxi(3, roundi(24.0 * (1.0 - retreat * 0.9)))
		sprite = sprite.duplicate()
		sprite.resize(size, size, Image.INTERPOLATE_NEAREST)
	blit(sprite, pos.x - sprite.get_width() / 2.0, pos.y - sprite.get_height())

func draw_player(p: Player, time: float) -> void:
	var blink := p.invuln > 0 and int(p.invuln * 12) % 2 == 0
	if p.dead and int(time * 10) % 2 == 0:
		return
	if p.hiding and p.carrying != null:
		var cx: float = round(p.x - 1)
		var cy: float = round(p.y)
		blit(S["crate"], cx, cy)
		WR(cx + 5, cy + 5, 2, 2, "#f8f8f8"); WR(cx + 9, cy + 5, 2, 2, "#f8f8f8")
		WR(cx + 6, cy + 6, 1, 1, "#1a1a1a"); WR(cx + 10, cy + 6, 1, 1, "#1a1a1a")
		return
	if blink and not p.dead:
		return
	var d := "r" if p.dir >= 0 else "l"
	var holding := p.carrying != null
	var pre := "hold" if holding else ""
	var f := pre + ("idle2" if int(time * 2.5 + p.idx) % 2 == 0 else "idle")
	if p.dead or (p.invuln > 0.8 and int(time * 18) % 2 == 0):
		f = "hurt"
	elif p.throw_anim > 0:
		f = "throw"
	elif not p.on_ground:
		f = pre + ("jump" if p.vy < 60 else "fall")
	elif p.crouching:
		f = pre + "crouch"
	elif abs(p.vx) > 10:
		f = pre + "run%d" % (int(p.anim_t * 12) % 4 + 1)
	elif not holding and int(time * 10 + p.idx * 7) % 37 == 0:
		f = "blink"
	# 24x24 sprite centred on the 12x15 hitbox, feet on the ground line
	blit(S["%s_%s_%s" % [p.skin, f, d]], round(p.x) - 4, round(p.y) - 8)
	if holding and not p.dead:
		var c: Crate = p.carrying
		blit(S["crate"], round(c.x), round(c.y))

func draw_enemy(e: Enemy, time: float) -> void:
	var t := int(time * 6 + e.phase) % 2 + 1
	var side := "_l" if e.dir < 0 else ""
	# 24x24 sprites: centred on the hitbox, feet on its bottom edge
	var sx: float = round(e.x) - 5
	var sy: float = round(e.y) - 9
	match e.type:
		"slime": blit(S["e_snail%d%s" % [t, side]], sx, sy)
		"beetle": blit(S["e_beetle%d%s" % [int(time * 10 + e.phase) % 2 + 1, side]], sx, sy)
		"bat": blit(S["e_wasp%d%s" % [int(time * 14 + e.phase) % 2 + 1, side]], sx, round(e.y) - 4)
		"mole":
			if e.hidden:
				blit(S["e_mole_hidden"], sx, round(e.base_y) - 9)
			else:
				blit(S["e_mole%d" % t], sx, sy)
		"jumper": blit(S["e_hop_%s%s" % ["ground" if e.on_ground else "air", side]], sx, sy)

func draw_boss(b: Boss, time: float) -> void:
	if b.state != "transform" and b.invuln > 0 and int(b.invuln * 10) % 2 == 0:
		return
	var t := int(time * (9 if b.state == "chase" else 4)) % 2 + 1
	var l := "l" if b.dir < 0 else ""
	var crimson_visible: bool = b.kind == "baron" and b.phase == 2 and (b.state != "transform" or b.state_t <= BARON_TRANSFORM_TIME * (1.0 - BARON_REVEAL_PROGRESS))
	var form := "baron_crimson" if crimson_visible else b.kind
	var key := "bb_%s%d%s" % [form, t, l]
	if not S.has(key):
		key = "bb_mole%d%s" % [t, l]
	if b.kind == "mole" and abs(b.vx) > 20 and b.on_ground:
		var dx: float = round(b.x + (22 if b.dir < 0 else 2))
		WR(dx, round(b.y + 24), 2, 2, "#8a5a32")
		WR(dx + (-4 if b.dir < 0 else 4), round(b.y + 26), 2, 2, "#8a5a32")
	var transform_lift := 0
	if b.state == "transform":
		var progress := clampf(1.0 - b.state_t / BARON_TRANSFORM_TIME, 0.0, 1.0)
		var rise := smoothstep(0.05, 0.46, progress)
		var fade := 1.0 - smoothstep(0.73, 1.0, progress)
		var crest := maxf(0.0, 1.0 - absf(progress - BARON_REVEAL_PROGRESS) * 6.0)
		# The normal silhouette charges slowly; a steady ring opens at the reveal.
		transform_lift = roundi(9.0 * rise * fade)
		var radius := 12 + roundi(14.0 * rise * fade + 9.0 * crest)
		var aura_y := b.y + 14.0 - transform_lift
		blit_c(Backdrop.glow(radius, "#ae294f" if not crimson_visible else "#dc3640", 0.11 + 0.13 * rise * fade + 0.14 * crest), b.x + 14, aura_y)
		for i in 8:
			var angle := TAU * i / 8.0 + b.anim_t * (2.0 + rise)
			var r := 15.0 + 13.0 * rise * fade + 9.0 * crest
			WR(b.x + 14 + cos(angle) * r, aura_y + sin(angle) * r * 0.76, 2, 3, "#9f385d" if not crimson_visible else "#e15a4a")
	# 40x40 sprite centred on the boss hitbox, feet on the ground
	blit(S[key], round(b.x) - 6, round(b.y) - 9 - transform_lift)
	if form == "baron_crimson" and b.state == "throw":
		var cane := b.x + (30.0 if b.dir > 0 else 0.0)
		blit_c(Backdrop.glow(9 + int(time * 12) % 3, "#ff442c", 0.50), cane, b.y + 4.0)
	if b.kind == "caldera" and b.state == "throw":
		var flame_x := b.x + (29 if b.dir > 0 else -2)
		WR(flame_x, b.y + 4, 5, 10, "#f05b25")
		WR(flame_x + 1, b.y + 6, 3, 6, "#ffd066")
	if b.kind == "yeti" and b.state == "throw":
		var snow_x := b.x + (29.0 if b.dir > 0 else -11.0)
		var snow_y := b.y + 1.0 + roundf(sin(time * 15.0) * 2.0)
		blit(S["snowball"], roundf(snow_x), roundf(snow_y))
		WR(snow_x + 4, snow_y - 4, 1, 3, "#e7f8ff")
		WR(snow_x + 3, snow_y - 3, 3, 1, "#e7f8ff")
	if b.kind == "robot" and b.state == "throw":
		var sx: float = b.x + (29 if b.dir > 0 else -4)
		var sy: float = b.y + 10
		WR(sx, sy, 3, 3, "#edac43")
		WR(sx + 1, sy + 1, 1, 1, "#fff3bb")
	if b.kind == "mad" and b.state == "throw":
		var gx := b.x + 14.0
		var gy := b.y - 11.0
		blit_c(Backdrop.glow(12 + int(time * 12) % 3, "#77ff87", 0.42), gx, gy)
		blit_c(S["lab_orb"], gx, gy)
		WR(gx - 6, gy - 4, 1, 2, "#b4ffa9")
		WR(gx + 5, gy - 4, 1, 2, "#b4ffa9")

func put_ui(img: Image, x: float, y: float) -> void:
	fb.blend_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), Vector2i(int(x), int(y)))

# floating cards: lives per player, acorns + score, chapter
func draw_hud(g: Game) -> int:
	var accent := Art.scene_accent(Art.scene_theme(g.level))
	var x := 3
	for p in g.players:
		var attempts := str(p.attempts)
		var mark_x := x + 4 + PixelFont.width(attempts)
		var face_x := mark_x + 9
		var hearts_x := face_x + 18
		var w: int = hearts_x - x + (31 if p.out else p.max_lives * 9) + 3
		put_ui(FX.panel(w, 17, accent), x, 3)
		text(attempts, x + 3, 8, "#f8d858")
		# A small x sits on the numeral's baseline, rather than using the full-height X glyph.
		for i in 5:
			Art.R(fb, mark_x + i, 10 + i, 1, 1, "#f8d858")
			Art.R(fb, mark_x + 4 - i, 10 + i, 1, 1, "#f8d858")
		var face: Image = S.get("ui_face_" + p.skin, null)
		if face != null:
			put_ui(face, face_x, 5)
		if p.out:
			text("FUERA", hearts_x, 8, "#a8a8b8")
		else:
			for i in p.max_lives:
				var icon: Image = S["ui_heart_empty"]
				if i < p.lives:
					icon = S["ui_heart"] if p.idx == 0 else S["ui_heart2"]
				put_ui(icon, hearts_x + i * 9, 7)
		x += w + 3
	var nuts := 0
	for p in g.players:
		nuts += p.nuts
	var cnt := "%d" % nuts
	var sc := "%05d" % total_score()
	var w2 := 16 + PixelFont.width(cnt) + 8 + PixelFont.width(sc) + 5
	var players_right := x
	var score_y := 22 if phone_view_active and x + w2 > frame_width - 3 else 3
	if score_y == 22:
		x = 3
	put_ui(FX.panel(w2, 17, accent), x, score_y)
	put_ui(S["nut"], x + 3, score_y + 2)
	text(cnt, x + 16, score_y + 5, "#f8d8a8")
	text(sc, x + w2 - 5, score_y + 5, "#f8d858", 1, 2)
	var chap := Story.roman(g.index)
	var name: String = GameData.LEVELS[g.index]["short_name"].to_upper()
	var w3 := 5 + PixelFont.width(chap) + 6 + PixelFont.width(name) + 5
	var x3 := frame_width - 3 - w3
	var first_row_right := x + w2 + 3 if score_y == 3 else players_right
	var y3 := 22 if phone_view_active and first_row_right > x3 else 3
	if y3 == score_y and y3 > 3 and x + w2 + 3 > x3:
		y3 += 19
	put_ui(FX.panel(w3, 17, accent), x3, y3)
	text(chap, x3 + 5, y3 + 5, "#f8d858")
	var nx := x3 + 5 + PixelFont.width(chap) + 6
	text(name, nx, y3 + 5, "#d8e8ff")
	return maxi(score_y, y3) + 21

var boss_trail := 1.0

# framed health bar: the lost part fades out slowly so every hit reads
func draw_boss_bar(b: Boss, by: float) -> void:
	var frac := clampf(float(b.hp) / b.max_hp, 0.0, 1.0)
	boss_trail = frac if boss_trail < frac else move_toward(boss_trail, frac, DT * 0.5)
	var bw := 170.0
	var bx := round((frame_width - bw) / 2.0)
	put_ui(FX.panel(int(bw) + 10, 22, "#c16b78"), bx - 5, by)
	text(b.name.to_upper(), frame_width / 2.0, by + 3, "#f8e0b0", 1, 1)
	var y := by + 12
	Art.R(fb, bx, y, bw, 6, "#3a0c14")
	Art.R(fb, bx, y, round(bw * boss_trail), 6, "#f8e8d0")
	var fw := round(bw * frac)
	Art.R(fb, bx, y, fw, 6, "#e03a3a")
	Art.R(fb, bx, y, fw, 2, "#ff8a7a")
	Art.R(fb, bx, y + 5, fw, 1, "#a01c24")
	if b.max_hp <= 24:
		for i in range(1, b.max_hp):
			Art.R(fb, bx + round(bw * i / b.max_hp), y, 1, 6, "#2a0810")

func draw_panel(x: float, y: float, w: float, h: float) -> void:
	Art.R(fb, x - 3, y - 3, w + 6, h + 7, "#0b0c18")
	Art.R(fb, x - 2, y - 2, w + 4, h + 4, "#775578")
	Art.R(fb, x, y, w, h, "#211e37")
	Art.R(fb, x, y - 1, w, 1, "#bc8a63")
	Art.R(fb, x + 1, y + h, w - 2, 1, "#543e61")
	for corner_x in [x, x + w - 2]:
		Art.R(fb, corner_x, y - 2, 2, 2, "#edba76")
		Art.R(fb, corner_x, y + h, 2, 1, "#9a6b64")

# Use the menu's own glyphs and shadow at intermediate sizes, with no blurred pixels.
func draw_menu_text(label: String, center: float, y: float, col: String, scale: float, shadow := true) -> void:
	var key := [label, col, scale, shadow]
	var sprite: Image = menu_text_cache.get(key)
	if sprite == null:
		sprite = Image.create_empty(PixelFont.width(label) + 1, 11, false, Image.FORMAT_RGBA8)
		PixelFont.draw(sprite, label, 0, 3, Art.C(col), 1, 0, Color.BLACK if shadow else Color.TRANSPARENT)
		sprite.resize(roundi(sprite.get_width() * scale), roundi(sprite.get_height() * scale), Image.INTERPOLATE_NEAREST)
		menu_text_cache[key] = sprite
	fb.blend_rect(sprite, Rect2i(Vector2i.ZERO, sprite.get_size()), Vector2i(roundi(center - sprite.get_width() / 2.0), roundi(y - 3.0 * scale)))

func draw_options(items: Array, y: float, sel: int, main_menu := false) -> void:
	for i in items.size():
		var col := "#f8d858" if i == sel else "#f8f8f8"
		var center := frame_width / 2.0
		var row := y + i * (DESKTOP_MENU_OPTION_STEP if main_menu else 14)
		if main_menu:
			if i == sel:
				draw_menu_selection(center, row - 1, title_menu_hit.size.x - 10, 11)
			draw_menu_text(items[i], center, row, col, 1.5)
		else:
			text(items[i], center, row, col, 1, 1)
		if i == sel:
			var w := PixelFont.width(items[i]) * (1.5 if main_menu else 1.0)
			text(">", center - w / 2.0 - 10, row + (2 if main_menu else 0), "#f8d858")

func draw_main_menu() -> void:
	if phone_view_active:
		draw_phone_main_menu()
		return
	# logo
	var top := layout_offset.y
	var lift := sin(clock * 2.0) * 2.0 + top
	for d in [[2, 2], [-1, 0], [1, 0], [0, -1], [0, 1]]:
		text("RESCATE EN EL", frame_width / 2.0 + d[0], 8 + d[1] + lift, "#1c0c08", 2, 1)
		text("BOSQUE", frame_width / 2.0 + d[0] * 2, 26 + d[1] * 2 + lift, "#1c0c08", 3, 1)
	text("RESCATE EN EL", frame_width / 2.0, 8 + lift, "#f8c860", 2, 1)
	text("BOSQUE", frame_width / 2.0, 26 + lift, "#f8a830", 3, 1)
	Art.R(fb, frame_width / 2.0 - 90, 52 + lift, 180, 1, "#c89040")
	text("LA BELLOTA DE ÁMBAR", frame_width / 2.0, 55 + lift, "#f8e8c0", 1, 1)
	var menu_y := top + 14
	var items := menu_items()
	title_menu_hit = Rect2(layout_offset.x + 112, menu_y + 67, W - 224, items.size() * DESKTOP_MENU_OPTION_STEP + 3)
	title_options_top = menu_y + MENU_OPTIONS_Y - 2
	title_controls_hit = Rect2(title_menu_hit.position.x, title_options_top + CONTROLS_MENU_ROW * DESKTOP_MENU_OPTION_STEP,
		title_menu_hit.size.x, DESKTOP_MENU_OPTION_STEP)
	draw_panel(title_menu_hit.position.x, title_menu_hit.position.y, title_menu_hit.size.x, title_menu_hit.size.y)
	draw_options(items, menu_y + MENU_OPTIONS_Y, menu_sel, true)
	draw_main_menu_footer()

func main_menu_footer_lines() -> Array[String]:
	return menu_version_lines(mini(360, frame_width - 12), 1.0)

func main_menu_footer_height() -> int:
	var lines := main_menu_footer_lines()
	return 0 if lines.is_empty() else lines.size() * MENU_FOOTER_LINE_GAP + 5

func title_ground_y() -> int:
	var footer_height := main_menu_footer_height() if state == "menu" else 0
	return frame_height - maxi(TITLE_GROUND_HEIGHT, footer_height)

func draw_main_menu_footer() -> void:
	var lines := main_menu_footer_lines()
	if not lines.is_empty():
		draw_menu_version(lines, frame_width / 2.0, frame_height - main_menu_footer_height() + 3, 1.0, MENU_FOOTER_LINE_GAP)

func menu_version_lines(available_width: int, scale: float) -> Array[String]:
	var lines: Array[String] = []
	if build_version.is_empty():
		return lines
	var label := "VER: " + build_version
	var author := "@" + build_author
	if build_author.is_empty():
		lines.append(label)
	elif (PixelFont.width(label + " · " + author) + 1) * scale <= available_width:
		lines.append(label + " · " + author)
	else:
		lines.append(label)
		var max_chars := maxi(1, floori(available_width / (6.0 * scale)))
		for start in range(0, author.length(), max_chars):
			lines.append(author.substr(start, max_chars))
	if not build_published.is_empty():
		var published := "Publicado: " + build_published + " (Córdoba AR)"
		if (PixelFont.width(published) + 1) * scale <= available_width:
			lines.append(published)
		else:
			var date_time := build_published.split(" - ", true, 1)
			lines.append("Publicado: " + date_time[0])
			if date_time.size() == 2:
				lines.append(date_time[1] + " · Córdoba AR")
	return lines

func draw_menu_version(lines: Array[String], center: float, y: float, scale: float, line_gap: int) -> void:
	for i in lines.size():
		draw_menu_text(lines[i], center, y + i * line_gap, "#f8f8f8", scale, false)

func draw_menu_selection(center: float, y: float, width: float, height: int) -> void:
	var x := center - width / 2.0
	Art.R(fb, x, y, width, height, "#503749")
	Art.R(fb, x + 1, y, width - 2, 1, "#9a6a54")
	Art.R(fb, x + 1, y + height - 1, width - 2, 1, "#382839")
	Art.R(fb, x, y + 2, 1, height - 4, "#e7b56b")
	Art.R(fb, x + width - 1, y + 2, 1, height - 4, "#e7b56b")


func draw_phone_options(items: Array, center: float, top: float, width: int, step := 22) -> void:
	for i in items.size():
		var y := top + i * step
		var label: String = items[i]
		var col := "#ffe090" if i == menu_sel else "#ffffff"
		if i == menu_sel:
			draw_menu_selection(center, y - (3 if step == 22 else 2), width - 10, step - 2)
		var preferred := 1.5 if step < 22 else 2.0
		fitted_phone_text(label, center, y, col, width - 16, preferred)

# Only use quarter-step sizes so the nearest-neighbor glyphs stay crisp and
# reusable. Allow long labels to use the whole row without crossing its rim.
func phone_text_scale(label: String, width: int, preferred: float) -> float:
	return maxf(0.75, minf(preferred, floorf(float(width) / (PixelFont.width(label) + 1) * 4.0) / 4.0))

func fitted_phone_text(label: String, center: float, y: float, col: String, width: int, preferred: float) -> void:
	var scale := phone_text_scale(label, width, preferred)
	if scale == 2.0:
		text(label, center, y, col, 2, 1)
	else:
		draw_menu_text(label, center, y + 1, col, scale)

func draw_phone_main_menu() -> void:
	var wide := frame_width >= 440 and frame_height < 226
	var width := mini(frame_width - 16, 256)
	if wide:
		width = mini(width, floori(frame_width * 0.52))
	var center := frame_width / 2.0
	var logo_x := frame_width * 0.24 if wide else center
	var panel_x := frame_width * 0.72 if wide else center
	var available_bottom := title_ground_y() - (TITLE_CRATE_TOP_INSET - TITLE_GROUND_HEIGHT) - 3
	var items := menu_items()
	var tall := frame_height >= 310
	var stacked_compact := not tall and not wide
	var option_step := 14 if stacked_compact else 22
	var panel_height := (4 if stacked_compact else 10) + items.size() * option_step
	var title_height := 77 if tall else 46
	var block_height := title_height + panel_height
	var top := maxf(2, (available_bottom - block_height) / 2.0)
	var panel_y := top + title_height
	var logo_y := top
	if wide:
		logo_y = maxf(3, (available_bottom - 53) / 2.0)
		panel_y = (available_bottom - panel_height) / 2.0
	text("RESCATE EN EL", logo_x, logo_y, "#f8c860", 2, 1)
	text("BOSQUE", logo_x, logo_y + (15 if stacked_compact else 19), "#f8a830", 2 if stacked_compact else 3, 1)
	if tall:
		text("LA BELLOTA", logo_x, logo_y + 46, "#f8e8c0", 2, 1)
		text("DE ÁMBAR", logo_x, logo_y + 61, "#f8e8c0", 2, 1)
	else:
		text("LA BELLOTA DE ÁMBAR", logo_x, logo_y + (32 if stacked_compact else 42), "#f8e8c0", 1, 1)
	panel_y += clampf(available_bottom - panel_y - panel_height - 4.0, 0.0, 9.0)
	var options_y := panel_y + (3 if stacked_compact else 8)
	title_menu_hit = Rect2(panel_x - width / 2.0, panel_y, width, panel_height)
	title_controls_hit = Rect2(title_menu_hit.position.x, options_y + CONTROLS_MENU_ROW * option_step - 2.0,
		title_menu_hit.size.x, option_step)
	draw_panel(title_menu_hit.position.x, title_menu_hit.position.y, title_menu_hit.size.x, title_menu_hit.size.y)
	draw_phone_options(items, panel_x, options_y, width, option_step)
	draw_main_menu_footer()


func draw_controls() -> void:
	var rows := controls_rows()
	var box_width := mini(frame_width - (12 if web_touch_enabled else 20), 360)
	var box_height := 64 + rows.size() * 13
	var center := frame_width / 2.0
	var left_edge := center - box_width / 2.0
	var top := (frame_height - box_height) / 2.0
	var column_two := left_edge + (76 if web_touch_enabled else 157)
	draw_panel(left_edge, top, box_width, box_height)
	text("CONTROLES", center, top + 7, "#f8d858", 2, 1)
	if web_touch_enabled:
		fitted_phone_text("MANDOS TÁCTILES", center, top + 24, "#f7f0ff", box_width - 16, 1.25)
	else:
		text("TECLADO WEB", center, top + 24, "#d8d8ee", 1, 1)
	for index in rows.size():
		var y := top + 39 + index * 13
		if index % 2 == 0:
			Art.R(fb, left_edge + 5, y - 2, box_width - 10, 12, "#363650")
		if web_touch_enabled:
			var key: String = rows[index][0]
			var action: String = rows[index][1]
			var action_scale := phone_text_scale(action, box_width - 85, 1.25)
			draw_menu_text(key, left_edge + 9 + (PixelFont.width(key) + 1) * 0.5, y, "#ffe49e", 1.0)
			draw_menu_text(action, column_two + (PixelFont.width(action) + 1) * action_scale * 0.5, y, "#ffffff", action_scale)
		else:
			text(rows[index][0], left_edge + 9, y, "#f8f8f8")
			text(rows[index][1], column_two, y, "#ffe090")
	controls_back_hit = Rect2(center - 38, top + box_height - 19, 76, 15)
	Art.R(fb, controls_back_hit.position.x, controls_back_hit.position.y, controls_back_hit.size.x, controls_back_hit.size.y, "#48326a")
	text("VOLVER", center, controls_back_hit.position.y + 4, "#ffe090", 1, 1)

func draw_level_select() -> void:
	var top := layout_offset.y
	var panel_width := mini(W - 48, frame_width - 24)
	var panel_x := (frame_width - panel_width) / 2
	var narrow := panel_width < W - 48
	var step := (panel_width - 16) / 5 if narrow else 60
	var cell_width := step - 6 if narrow else 48
	var first_x := panel_x + (panel_width - (4 * step + cell_width)) / 2
	draw_panel(panel_x, top + 24, panel_width, 160)
	text("NIVELES" if phone_view_active else "SELECCION DE NIVEL", frame_width / 2.0, top + 31 if phone_view_active else top + 34, "#f8d858", 2 if phone_view_active else 1, 1)
	level_pointer_cards.clear()
	for i in GameData.LEVELS.size():
		var cx := first_x + (i % 5) * step
		var center := cx + cell_width / 2
		var cy := top + 56 + int(i / 5) * 56
		var locked := i + 1 > unlocked
		level_pointer_cards.append(Rect2(cx - 2, cy - 2, cell_width + 4, 44))
		Art.R(fb, cx - 2, cy - 2, cell_width + 4, 44, "#f8d858" if i == menu_sel else "#8c78d0")
		Art.R(fb, cx, cy, cell_width, 40, "#2a2a3a" if locked else "#483080")
		text("%d" % (i + 1), center, cy + 6, "#a8a8b8" if locked else "#f8f8f8", 2, 1)
		var label: String = level_select_label(i).substr(0, 7)
		var color := "#a8a8b8" if locked else "#b8e2ff"
		if narrow:
			PixelFont.draw_mini(fb, label, center, cy + 28, Art.C(color), 1)
		else:
			text(label, center, cy + 28, color, 1, 1)
	var hint := "Cruceta elegir · A jugar · B volver" if web_touch_enabled else "Flechas elegir · Z jugar · X volver"
	if phone_view_active:
		fitted_phone_text(level_select_label(menu_sel), frame_width / 2.0, top + 154, "#ffe49e", panel_width - 12, 2.0)
		fitted_phone_text("CRUCETA · A JUGAR · B VOLVER", frame_width / 2.0, top + 172, "#ffffff", panel_width - 12, 1.25)
	else:
		text(hint, frame_width / 2.0, top + 170, "#d8d8e8", 1, 1)

func level_select_label(index: int) -> String:
	var def: Dictionary = GameData.LEVELS[index]
	return def.get("selector", def["short_name"])

func draw_intro() -> void:
	# epic chapter card: letterbox, roman numeral, title sliding in
	var k: float = clampf((2.6 - intro_t) / 0.5, 0.0, 1.0)
	var e := 1.0 - pow(1.0 - k, 3.0)
	var ch: Array = Story.CHAPTERS[GameData.LEVELS[level_index]["id"]]
	if phone_view_active:
		draw_phone_intro(ch, e)
		return
	fb.blend_rect(pause_dither, Rect2i(0, 0, frame_width, frame_height), Vector2i.ZERO)
	var bar := 70.0 * e
	var top := layout_offset.y
	Art.R(fb, 0, 0, frame_width, bar, "#000000")
	Art.R(fb, 0, frame_height - bar, frame_width, bar, "#000000")
	Art.R(fb, 0, top + 72, frame_width, 82, "#0a0610")
	Art.R(fb, 0, top + 72, frame_width, 1, "#c89040"); Art.R(fb, 0, top + 153, frame_width, 1, "#c89040")
	var cap := "CAPÍTULO " + Story.roman(level_index)
	var slide := (1.0 - e) * 260.0
	text(cap, frame_width / 2.0 - slide, top + 82, "#c89040", 1, 1)
	Art.R(fb, frame_width / 2.0 - 110 - slide, top + 85, 60, 1, "#7a5420"); Art.R(fb, frame_width / 2.0 + 50 - slide, top + 85, 60, 1, "#7a5420")
	var title: String = ch[0]
	var sc := 2 if PixelFont.width(title, 2) < frame_width - 16 else 1
	text(title, frame_width / 2.0 + slide, top + 98, "#f8e8c0", sc, 1)
	var lines := wrap_text(ch[1], 54)
	for i in lines.size():
		text(lines[i], frame_width / 2.0, top + 124 + i * 10, "#b8a8c8", 1, 1)
	var hint := wrap_text(game.level["hint"], 58)
	for i in hint.size():
		text(hint[i], frame_width / 2.0, top + H - 60 + i * 10, "#7a7a90", 1, 1)

func draw_phone_intro(ch: Array, progress: float) -> void:
	var width := mini(352, frame_width - 16)
	var center := frame_width / 2.0
	var chars := (width - 12) / 6
	var lines := wrap_text(ch[1], chars)
	var hint := wrap_text(game.level["hint"], chars)
	var height := 39 + (lines.size() + hint.size()) * 10
	var top := lerpf(-float(height), 46.0, progress)
	draw_panel(center - width / 2.0, top, width, height)
	text("CAPÍTULO " + Story.roman(level_index), center, top + 7, "#f8c860", 1, 1)
	var scale := 2 if PixelFont.width(ch[0], 2) <= width - 12 else 1
	text(ch[0], center, top + 17, "#f8e8c0", scale, 1)
	for i in lines.size():
		text(lines[i], center, top + 35 + i * 10, "#d8c8e0", 1, 1)
	for i in hint.size():
		text(hint[i], center, top + 35 + (lines.size() + i) * 10, "#a8a8b8", 1, 1)

func draw_danger() -> void:
	if web_phone_view:
		var width := PixelFont.width("¡PELIGRO!") + 20
		var x := frame_width / 2.0 - width / 2.0
		Art.R(fb, x, 68, width, 16, "#70232c")
		text("¡PELIGRO!", frame_width / 2.0, 72, "#fff1bd", 1, 1)
		return
	# flashing alarm band when a guardian appears
	var top := layout_offset.y
	var on := int(danger_t * 8) % 2 == 0
	Art.R(fb, 0, top + 90, frame_width, 46, "#000000")
	Art.R(fb, 0, top + 92, frame_width, 30, "#a01818" if on else "#600c10")
	var o := int(clock * 40) % 20
	for x in range(-30, frame_width + 30, 20):
		Art.R(fb, x + o, top + 92, 10, 3, "#f8d040"); Art.R(fb, x - o, top + 119, 10, 3, "#f8d040")
	text("¡PELIGRO!", frame_width / 2.0, top + 99, "#f8f8f8" if on else "#f8a0a0", 2, 1)
	if game != null and game.boss != null:
		text(game.boss.name.to_upper(), frame_width / 2.0, top + 126, "#f8d040", 1, 1)

func draw_panel_menu(title: String, items: Array, lines: Array) -> void:
	var row_height := 22 if phone_view_active else 14
	var h := 40 + lines.size() * 10 + items.size() * row_height
	var y := (frame_height - h) / 2.0
	var width := mini(W - 128, frame_width - 16)
	draw_panel((frame_width - width) / 2, y, width, h)
	text(title, frame_width / 2.0, y + 8, "#f8d858", 2, 1)
	for i in lines.size():
		if phone_view_active:
			fitted_phone_text(lines[i], frame_width / 2.0, y + 27 + i * 10, "#ffffff", width - 16, 1.25)
		else:
			text(lines[i], frame_width / 2.0, y + 28 + i * 10, "#f8f8f8", 1, 1)
	var options_y := y + 30 + lines.size() * 10
	if phone_view_active:
		draw_phone_options(items, frame_width / 2.0, options_y, width)
	else:
		draw_options(items, options_y, menu_sel)

func wrap_text(t: String, max_chars: int) -> Array:
	var out: Array = []
	var line := ""
	for word in t.split(" "):
		if line.length() + word.length() + 1 > max_chars and line != "":
			out.append(line)
			line = word
		else:
			line = word if line == "" else line + " " + word
	if line != "":
		out.append(line)
	return out

func render_menu_background() -> void:
	if web_touch_enabled:
		var frame := floori(clock * 12.0)
		if title_background == null or title_background.get_size() != fb.get_size():
			title_background = Image.create_empty(frame_width, frame_height, false, Image.FORMAT_RGBA8)
			title_background_frame = -1
		if frame != title_background_frame:
			StoryArt.draw_scene(title_background, "title", clock, S)
			title_background_frame = frame
		fb.blit_rect(title_background, Rect2i(Vector2i.ZERO, fb.get_size()), Vector2i.ZERO)
	else:
		StoryArt.draw_scene(fb, "title", clock, S)
	# the two heroes running along the bottom with a crate
	var hx := int(fmod(clock * 60, frame_width + 80)) - 50
	var f := int(clock * 12) % 4 + 1
	var ground := title_ground_y()
	Art.R(fb, 0, ground, frame_width, frame_height - ground, "#06040e")
	fb.blend_rect(S["hero_holdrun%d_r" % f], Rect2i(0, 0, 24, 24), Vector2i(hx + 26, ground - 24))
	fb.blend_rect(S["crate"], Rect2i(0, 0, 16, 16), Vector2i(hx + 30, ground - (TITLE_CRATE_TOP_INSET - TITLE_GROUND_HEIGHT)))
	fb.blend_rect(S["hero2_run%d_r" % f], Rect2i(0, 0, 24, 24), Vector2i(hx, ground - 24))
