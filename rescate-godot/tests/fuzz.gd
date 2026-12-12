# Random-play stress test:  godot --headless --path . -s tests/fuzz.gd [-- seed frames_per_level]
# A bot mashes inputs on every level (1 and 2 players) and checks invariants every frame.
extends SceneTree

var m
var problems := {}
var rng := RandomNumberGenerator.new()
var crate_prev := {}

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	rng.seed = int(args[0]) if args.size() > 0 else 1
	seed(rng.seed)
	m = load("res://main.tscn").instantiate()
	m.save_path = "user://fuzz_save.json"
	m.manual = true
	m.story_enabled = false
	root.add_child(m)
	call_deferred("run", int(args[1]) if args.size() > 1 else 2400)

func report(kind: String, info: String) -> void:
	if not problems.has(kind):
		problems[kind] = []
	if problems[kind].size() < 4:
		problems[kind].append(info)

func embedded(lvl: Dictionary, r: Rect2) -> bool:
	var inner := r.grow(-2)
	for t in m.tiles_overlapping(lvl, inner):
		if m.is_solid(t[2]):
			return true
	return false

func check_invariants(tag: String) -> void:
	if m.state != "playing" or m.game == null:
		return
	var g = m.game
	var lvl: Dictionary = g.level
	var wpx: float = lvl["width"] * 16
	for p in g.players:
		if p.out:
			continue
		if is_nan(p.x) or is_nan(p.y):
			report("player NaN", tag)
		if p.x < -1 or p.x > wpx:
			report("player out of bounds x", "%s x=%d" % [tag, p.x])
		if not p.dead and embedded(lvl, p.box()):
			report("player inside wall", "%s P%d tile (%d,%d) x%.1f y%.1f vx%.1f vy%.1f" % [tag, p.idx, int(p.x / 16), int(p.y / 16), p.x, p.y, p.vx, p.vy])
		if p.lives > p.max_lives or (p.lives < 0):
			report("bad lives", "%s lives=%d" % [tag, p.lives])
		if not p.dead and p.lives <= 0:
			report("alive with 0 lives", tag)
	for c in g.crates:
		var now := "x%.1f y%.1f vx%.1f vy%.1f thrown=%s carried=%s gnd=%s" % [c.x, c.y, c.vx, c.vy, c.thrown, c.carried, c.on_ground]
		if not c.dead and not c.carried and c.on_ground and embedded(lvl, c.box()):
			report("crate inside wall", "%s tile (%d,%d) now[%s] before[%s]" % [tag, int(c.x / 16), int(c.y / 16), now, crate_prev.get(c, "")])
		crate_prev[c] = now
	var b = g.boss
	if b != null and b.alive:
		if b.y > lvl["height"] * 16 + 40:
			report("boss fell out of the level", "%s y=%d" % [tag, b.y])
		if embedded(lvl, b.box()):
			report("boss inside wall", "%s tile (%d,%d)" % [tag, int(b.x / 16), int(b.y / 16)])
	for e in g.enemies:
		if e.alive and e.type != "bat" and e.type != "mole" and embedded(lvl, e.box()):
			report("enemy inside wall", "%s %s tile (%d,%d)" % [tag, e.type, int(e.x / 16), int(e.y / 16)])
	if g.cam_x < 0 or g.cam_x > max(0, wpx - 384):
		report("camera out of range", tag)

# bot input for one player
func bot(keys: Dictionary, t: int, style: int) -> void:
	for k in keys.values():
		m.set_key(k, false)
	var r := rng.randf()
	if style == 0:   # runner: mostly right, jumps a lot
		m.set_key(keys["right"], r < 0.85)
		m.set_key(keys["left"], r > 0.93)
	else:            # chaos
		m.set_key(keys["right"], rng.randf() < 0.55)
		m.set_key(keys["left"], rng.randf() < 0.35)
	m.set_key(keys["jump"], (t / 7) % 5 != 0 and rng.randf() < 0.7)
	m.set_key(keys["act"], rng.randf() < 0.08)
	m.set_key(keys["down"], rng.randf() < 0.06)
	m.set_key(keys["up"], rng.randf() < 0.1)

func run(frames_per_level: int) -> void:
	var K1 := {"left": KEY_LEFT, "right": KEY_RIGHT, "up": KEY_UP, "down": KEY_DOWN, "jump": KEY_Z, "act": KEY_X}
	var KA := {"left": KEY_A, "right": KEY_D, "up": KEY_W, "down": KEY_S, "jump": KEY_F, "act": KEY_G}
	var KB := {"left": KEY_LEFT, "right": KEY_RIGHT, "up": KEY_UP, "down": KEY_DOWN, "jump": KEY_K, "act": KEY_L}
	var stats := []
	for players in [1, 2]:
		for lv in 10:
			for style in 2:
				m.num_players = players
				m.start_level(lv, false)
				var w := 0
				while m.state != "playing" and w < 400:
					m.tick(); w += 1
				var g = m.game
				var maxx := 0.0
				var deaths := 0
				var reached_boss := false
				for t in frames_per_level:
					if m.state != "playing":
						break
					for p in g.players:
						p.lives = max(p.lives, 2)   # keep the bot alive, deaths still happen
					if players == 1:
						bot(K1, t, style)
					else:
						bot(KA, t, style); bot(KB, t + 3, style)
					var before: Array = g.players.map(func(p): return p.lives)
					m.tick()
					for i in g.players.size():
						if g.players[i].lives < before[i]:
							deaths += 1
					check_invariants("%dP L%d s%d f%d" % [players, lv + 1, style, t])
					for p in g.players:
						maxx = max(maxx, p.x)
					if g.boss_active:
						reached_boss = true
				stats.append("%dP L%2d style%d: reached %3d%% boss=%s hits=%d" % [players, lv + 1, style, int(100 * maxx / (g.level["width"] * 16)), reached_boss, deaths])
				for k in K1.values() + KA.values() + KB.values():
					m.set_key(k, false)
	# menus: random taps through every screen
	m.go_menu()
	m.story_enabled = true   # random taps also walk through the story scenes
	var menu_keys := [KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT, KEY_ENTER, KEY_ESCAPE, KEY_X, KEY_Z, KEY_P, KEY_M]
	var seen := {}
	for i in 6000:
		var k: int = menu_keys[rng.randi() % menu_keys.size()]
		if rng.randf() < 0.3:
			var ev := InputEventKey.new()
			ev.physical_keycode = k; ev.pressed = true
			m._input(ev)
			m.tick()
			ev = InputEventKey.new()
			ev.physical_keycode = k; ev.pressed = false
			m._input(ev)
		m.tick()
		seen[m.state] = true
		if m.state == "playing" and m.game != null:
			for p in m.game.players:
				p.invuln = 1.0
	print("\n".join(stats))
	print("menu states seen: ", seen.keys())
	for k in problems:
		print("PROBLEM ", k, ": ", problems[k])
	print("FUZZ DONE: %d problem kinds" % problems.size())
	quit(0 if problems.is_empty() else 1)
