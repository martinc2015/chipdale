# Frame cost check:  godot --headless --audio-driver Dummy --path . -s tests/perf.gd
# Plays each theme's first level for a few seconds and prints the average and worst tick time.
extends SceneTree

var m

func _initialize() -> void:
	m = load("res://main.tscn").instantiate()
	m.save_path = "user://perf_save.json"
	m.manual = true
	m.story_enabled = false
	root.add_child(m)
	call_deferred("go")

func go() -> void:
	for lv in [0, 1, 2, 6, 9]:
		m.num_players = 1
		m.start_level(lv, false)
		var n := 0
		while m.state != "playing" and n < 400:
			m.tick(); n += 1
		var g = m.game
		g.players[0].invuln = 999.0
		m.set_key(KEY_RIGHT, true)
		var total := 0
		var worst := 0
		for i in 300:
			var t0 := Time.get_ticks_usec()
			m.tick()
			var dt := Time.get_ticks_usec() - t0
			total += dt
			worst = maxi(worst, dt)
		m.set_key(KEY_RIGHT, false)
		print("PERF L%d avg %.2f ms  worst %.2f ms" % [lv + 1, total / 300.0 / 1000.0, worst / 1000.0])
	quit()
