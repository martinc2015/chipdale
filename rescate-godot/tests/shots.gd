# Quick visual capture (no gameplay checks):  godot --headless --audio-driver Dummy --path . -s tests/shots.gd -- <dir> [level numbers...]
# Saves three spots of every level (or only the listed levels) as PNG.
extends SceneTree

var m

func _initialize() -> void:
	m = load("res://main.tscn").instantiate()
	m.save_path = "user://shots_save.json"
	m.manual = true
	m.story_enabled = false
	root.add_child(m)
	call_deferred("go")

func frames(n: int) -> void:
	for i in n:
		m.tick()

func go() -> void:
	var args := OS.get_cmdline_user_args()
	var dir: String = args[0] if args.size() > 0 else "user://shots"
	var only: Array = args.slice(1)
	DirAccess.make_dir_recursive_absolute(dir)
	frames(5)
	for lv in GameData.LEVELS.size():
		if only.size() > 0 and not str(lv + 1) in only:
			continue
		m.num_players = 1
		m.start_level(lv, false)
		var n := 0
		while m.state != "playing" and n < 400:
			frames(1); n += 1
		var g = m.game
		var p = g.players[0]
		for spot in [0.12, 0.45, 0.78]:
			p.lives = 5; p.invuln = 0.0
			p.x = int(g.level["width"] * spot) * 16; p.y = 20; p.vy = 0
			for e in g.enemies:
				if abs(e.x - p.x) < 40:
					e.x += 120
			frames(45)
			p.invuln = 0.0
			frames(1)
			m.fb.save_png(dir.path_join("L%02d-%d.png" % [lv + 1, int(spot * 100)]))
		# the guardian, just after taking a hit (shows the health bar trail)
		if g.boss != null:
			p.invuln = 999.0
			p.x = g.boss.x - 110; p.y = 20; p.vy = 0
			frames(70)
			g.boss.hp = maxi(1, g.boss.hp - 2)
			frames(8)
			m.fb.save_png(dir.path_join("L%02d-boss.png" % (lv + 1)))
	quit()
