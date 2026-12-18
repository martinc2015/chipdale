# Headless test run:  godot --headless --path . -s tests/run_tests.gd [-- shots_dir]
# Drives the real game loop with simulated keys, checks gameplay rules and saves screenshots.
extends SceneTree

var m
var results: Array = []
var fails := 0
var shots_dir := ""
const TEST_SAVE := "user://test_save.json"

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		shots_dir = args[0]
		DirAccess.make_dir_recursive_absolute(shots_dir)
	# start from a clean save of our own: the player's user://save.json is never touched
	if FileAccess.file_exists(TEST_SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SAVE))
	m = load("res://main.tscn").instantiate()
	m.save_path = TEST_SAVE
	m.manual = true
	m.story_enabled = false   # gameplay checks first; the story has its own checks at the end
	root.add_child(m)
	call_deferred("run")

func check(name: String, ok: bool, info := "") -> void:
	if not ok:
		fails += 1
	results.append(("OK   " if ok else "FAIL ") + name + " " + info)

func frames(n: int) -> void:
	for i in n:
		m.tick()

func down(k) -> void: m.set_key(k, true)
func up(k) -> void: m.set_key(k, false)
func tap(k) -> void:
	down(k); frames(2); up(k); frames(1)
func hold(k, n: int) -> void:
	down(k); frames(n); up(k)

func shot(name: String) -> void:
	if shots_dir != "":
		m.fb.save_png(shots_dir.path_join(name + ".png"))

func start(players: int, level := 0) -> void:
	m.num_players = players
	m.start_level(level, false)
	wait_playing()

func wait_playing() -> void:
	var n := 0
	while m.state != "playing" and n < 400:
		frames(1); n += 1

func check_pause_checkerboard() -> void:
	for dimensions: Vector2i in [Vector2i(1, 1), Vector2i(3, 5), Vector2i(384, 224), Vector2i(412, 687)]:
		var expected := Art.new_img(dimensions.x, dimensions.y)
		for y in dimensions.y:
			for x in range(y & 1, dimensions.x, 2):
				expected.set_pixel(x, y, Color.BLACK)
		var actual := Art.make_pause_dither(dimensions.x, dimensions.y)
		check("pause checkerboard matches every pixel at %s" % dimensions, expected.get_data() == actual.get_data())


func check_score_popups() -> void:
	var ink := Color("#ffd966")
	for value in ["+50", "+100", "+300"]:
		var desktop := PixelFont.score_image(value, ink, 1)
		var phone := PixelFont.score_image(value, ink, 1.5)
		check("arcade digits on touch are between original and previous sizes (%s)" % value,
			desktop.get_height() == 11 and phone.get_height() == 15
			and phone.get_width() - 4 == roundi((desktop.get_width() - 4) * 1.5))
		check("score sprite has a dark border and solid fill (%s)" % value,
			phone.get_pixel(4, 4) == Color("#1c1227") and phone.get_pixel(5, 6) == ink)
		check("score sprite is reused (%s)" % value, PixelFont.score_image(value, ink, 1.5) == phone)
	var zero := PixelFont.score_image("+100", ink, 1.5)
	check("score zero stays open without a diagonal",
		zero.get_pixel(24, 7).a == 0.0)
	var pause_label: String = m.PAUSE_ITEMS[1]
	for frame in [224, 272, 384, 500]:
		var width: int = mini(256, frame - 16) - 16
		var fit: float = m.phone_text_scale(pause_label, width, 2.0)
		check("full pause option fits inside the mobile panel at width %d" % frame,
			roundi((PixelFont.width(pause_label) + 1) * fit) <= width and fit >= 1.25)
	check("short phone options keep the large font", m.phone_text_scale("JUGAR", 192, 2.0) == 2.0)
	var effect := FX.knockout(0)
	check("knockout uses cached frames and expands into sparse pixels",
		effect == FX.knockout(0) and effect.get_pixel(16, 16).a > 0.0
		and FX.knockout(3).get_pixel(16, 16).a == 0.0)
	start(1)
	var g = m.game
	var p = g.players[0]
	var nut = g.items.filter(func(item): return item.type == "nut")[0]
	p.x = nut.x; p.y = nut.y
	m.update_items(g, 0.0)
	check("acorn still awards 50 and draws a numeric popup",
		p.score == 50 and g.texts[0]["text"] == "+50" and g.texts[0]["score"])
	var e = g.enemies.filter(func(enemy): return enemy.type == "slime")[0]
	m.kill_enemy(g, e, p)
	m.kill_enemy(g, e, p)
	check("KO still awards 100 once and adds one flash",
		p.score == 150 and g.texts[1]["text"] == "+100" and g.texts[1]["score"]
		and g.particles.filter(func(fx): return fx.get("shape") == "knockout").size() == 1)
	m.float_text(g, p.x, p.y, "+1 ENERGÍA", "#ff8aa0")
	check("energy popup keeps the original text style", not g.texts[-1]["score"])
	m.update_particles(g, 0.25)
	check("knockout flushes before the score vanishes",
		g.particles.all(func(fx): return fx.get("shape") != "knockout") and g.texts.size() == 3)
	m.update_particles(g, 0.8)
	check("score popups use their original lifetime", g.texts.is_empty())
	m.game = null
	m.state = "menu"


func check_stomp_reward() -> void:
	start(1)
	var g = m.game
	var p = g.players[0]
	var EnemyClass = load("res://scripts/main.gd").Enemy
	var ItemClass = load("res://scripts/main.gd").Item
	g.items.clear()
	g.enemies.clear()
	var seed_with_drop := 0
	for candidate in range(64):
		seed(candidate)
		if randf() < 0.25:
			seed_with_drop = candidate
			break
	p.x = 48; p.y = 54; p.vy = 200
	var enemy = EnemyClass.new(48, 64, "slime")
	g.enemies.append(enemy)
	seed(seed_with_drop)
	m.update_enemies(g, 0.0)
	m.update_items(g, 0.0) # Same ordering as a real playing frame; the stomp still overlaps the enemy.
	check("a stomp that used to roll a drop awards and shows a single +100",
		not enemy.alive and p.vy < 0 and p.score == 100 and p.nuts == 0
		and g.items.is_empty() and g.texts.size() == 1 and g.texts[0]["text"] == "+100",
		"score=%d, acorns=%d, popups=%s" % [p.score, p.nuts, str(g.texts.map(func(t): return t["text"]))])
	var next = EnemyClass.new(48, 64, "slime")
	g.enemies = [next]
	p.vy = 200
	seed(seed_with_drop)
	m.update_enemies(g, 0.0)
	m.update_items(g, 0.0)
	check("the next stomp keeps the combo bonus as a single +200",
		not next.alive and p.combo == 2 and p.score == 300 and g.texts.size() == 2
		and g.texts[-1]["text"] == "+200" and p.nuts == 0)
	# A non-stomp defeat still rolls the original drop, and a map pickup still pays separately.
	var ranged = EnemyClass.new(160, 64, "beetle")
	seed(seed_with_drop)
	var items_before: int = g.items.size()
	m.kill_enemy(g, ranged, p)
	check("the standard non-stomp defeat can still drop an acorn",
		p.score == 450 and g.items.size() == items_before + 1 and g.items[-1].type == "nut")
	g.items.append(ItemClass.new(p.x, p.y, "nut"))
	m.update_items(g, 0.0)
	check("a separately collected map acorn still gives +50",
		p.score == 500 and p.nuts == 1 and g.texts[-1]["text"] == "+50")
	randomize()
	m.game = null
	m.state = "menu"


func check_boss_life_reward() -> void:
	for remaining in [5, 2]:
		start(2)
		var g = m.game
		var attacker = g.players[0]
		var picker = g.players[1]
		var b = g.boss
		# Isolate each reward here; crate-obstructed drops have their own checks.
		g.crates.clear()
		picker.attempts = remaining
		picker.lives = 2
		var before: int = g.items.size()
		m.damage_boss(g, b, b.hp, attacker)
		m.damage_boss(g, b, 1, attacker)
		var drops: Array = g.items.slice(before)
		check("boss defeat adds exactly one green life diamond and one heart", drops.size() == 2 and drops[0].type == "life_gem" and drops[1].type == "heart")
		check("defeat alone doesn't grant the life", picker.attempts == remaining and attacker.attempts == 5)
		if drops.size() == 2:
			var diamond = drops[0]
			picker.x = diamond.x; picker.y = diamond.base_y
			m.update_items(g, 0.0)
			check("green diamond cannot be caught in the air", not diamond.dead and picker.attempts == remaining)
			for j in 90:
				m.update_items(g, m.DT)
			check("green diamond waits on the ground while occupied", not diamond.dead and is_equal_approx(diamond.y, diamond.drop_to_y) and not diamond.pickup_ready)
			picker.x = diamond.x + 80.0
			m.update_items(g, m.DT)
			picker.x = diamond.x; picker.y = diamond.y
			m.update_items(g, m.DT)
			check("green diamond adds one attempt to its picker (%d→%d)" % [remaining, remaining + 1],
				diamond.dead and not drops[1].dead and picker.attempts == remaining + 1 and picker.lives == 2 and picker.score == 250 and picker.nuts == 5 and attacker.attempts == 5)
			m.on_level_complete()
			wait_playing()
			check("earned attempt stays when advancing", m.game.players[1].attempts == remaining + 1)
	start(1, 9)
	var final_game = m.game
	var final_boss = final_game.boss
	var drops_before: int = final_game.items.size()
	check("Baron opening is a normal one-shot form", final_boss.phase == 1 and final_boss.shots_per_burst == 1)
	m.damage_boss(final_game, final_boss, final_boss.hp, final_game.players[0])
	check("Baron transforms once at 8 HP and a two-shot attack",
		final_boss.alive and final_boss.phase == 2 and final_boss.hp == 8 and final_boss.angry and final_boss.shots_per_burst == 2 and final_boss.state == "transform")
	check("transformation doesn't drop a diamond or open the exit", final_game.items.size() == drops_before and final_game.exit == null)
	var normal_sprite: Image = m.S["bb_baron1"]
	var crimson_sprite: Image = m.S["bb_baron_crimson1"]
	var red_pixels := 0
	for x in crimson_sprite.get_width():
		for y in crimson_sprite.get_height():
			var px := crimson_sprite.get_pixel(x, y)
			if px.a > 0.9 and px.r > 0.70 and px.g < 0.42 and px.b < 0.40 and normal_sprite.get_pixel(x, y) != px:
				red_pixels += 1
	check("Baron's new visible form has vivid red fur and both directions",
		red_pixels >= 70 and m.S.has("bb_baron_crimson1l") and m.S.has("bb_baron_crimson2l"))
	frames(ceili(m.BARON_TRANSFORM_TIME / m.DT) + 12)
	final_boss.invuln = 0
	m.damage_boss(final_game, final_boss, final_boss.hp, final_game.players[0])
	var diamond_count: int = final_game.items.filter(func(it): return it.type == "life_gem").size()
	check("second Baron defeat is final, opens the door and drops one green diamond", diamond_count == 1 and not final_boss.alive and final_boss.phase == 2 and final_game.exit != null)
	var landing_game = m.load_level(5)
	var airborne_boss = landing_game.boss
	airborne_boss.y = 48.0
	var y_before := 38.0
	m.damage_boss(landing_game, airborne_boss, airborne_boss.hp, landing_game.players[0])
	var airborne_drop = landing_game.items.filter(func(it): return it.type == "life_gem")[0]
	check("airborne boss diamond starts falling at the defeat location", is_equal_approx(airborne_drop.base_y, y_before))
	for j in 90:
		m.update_items(landing_game, m.DT)
	check("airborne boss diamond lands within normal reach", airborne_drop.base_y > y_before + 60 and is_equal_approx(airborne_drop.base_y, airborne_drop.drop_to_y))
	check("airborne diamond stays at the boss location and rests still", is_equal_approx(airborne_drop.x, airborne_boss.x) and is_equal_approx(airborne_drop.y, airborne_drop.drop_to_y) and airborne_drop.pickup_ready and not airborne_drop.dead)
	var art: Image = m.S["life_gem"]
	var facet: Color = art.get_pixel(5, 4)
	check("life diamond sprite is green and distinct from blue gems", facet.g > facet.r and facet.g > facet.b and art.get_data() != m.S["gem"].get_data())
	check("green diamond sprite matches the blue and pink pickup dimensions",
		art.get_size() == m.S["gem"].get_size() and art.get_size() == m.S["heart"].get_size() and art.get_size() == Vector2i(12, 12))
	check("green and blue diamond silhouettes match", art.get_used_rect() == m.S["gem"].get_used_rect())

func boss_gem_crate_checks() -> void:
	for fixture in [[5, 2306.833, 130.0, 162.0, [2305.0]], [7, 2392.833, 138.0, 178.0, [2374.617, 2390.117, 2400.45, 2401.0]]]:
		var g = m.load_level(fixture[0])
		var b = g.boss
		b.x = fixture[1]
		b.y = fixture[2]
		g.crates.clear()
		var clean = m.drop_boss_life_gem(g, b)
		check("level %d clear floor keeps the original drop" % (g.index + 1),
			is_equal_approx(clean.x, b.x) and is_equal_approx(clean.drop_to_y, fixture[3]))
		for left in fixture[4]:
			g.crates.append(m.Crate.new(left - 1.0, fixture[3] - 1.0))
		var shifted = m.drop_boss_life_gem(g, b)
		check("level %d gem clears every crate on the same floor" % (g.index + 1),
			absf(shifted.x - clean.x) > 0.0 and absf(shifted.x - clean.x) <= 48.0
			and is_equal_approx(shifted.drop_to_y, clean.drop_to_y)
			and g.crates.all(func(c): return not c.box().intersects(Rect2(shifted.x, shifted.drop_to_y, 12, 12))))
		var p = g.players[0]
		var hearts: int = p.lives
		g.items = [shifted]
		for j in 90:
			m.update_items(g, m.DT)
		check("level %d gem stays put after landing" % (g.index + 1),
			not shifted.dead and shifted.pickup_ready and shifted.y == shifted.drop_to_y and p.attempts == 5)
		p.x = shifted.x
		p.y = shifted.y
		m.update_items(g, m.DT)
		check("level %d picking up the gem grants just one extra attempt" % (g.index + 1),
			shifted.dead and p.attempts == 6 and p.lives == hearts)

	var tower = m.load_level(7)
	var boss = tower.boss
	boss.x = 2392.833; boss.y = 138.0
	tower.crates.clear()
	var drop = m.drop_boss_life_gem(tower, boss)
	var above = m.Crate.new(drop.x - 1.0, drop.drop_to_y - 36.0)
	above.vy = 120.0
	tower.crates.append(above)
	tower.items = [drop]
	for j in 90:
		m.update_items(tower, m.DT)
	check("a falling crate entering the landing spot is avoided once before pickup",
		drop.landing_checked and drop.pickup_ready and absf(drop.x - boss.x) >= 12.0
		and is_equal_approx(drop.y, drop.drop_to_y))

func baron_camera_checks() -> void:
	var original_width: int = m.frame_width
	var original_height: int = m.frame_height
	var g = m.load_level(9)
	var b = g.boss
	var player_view := Vector2(2100.0, 0.0)
	var good := true
	for screen in [Vector2i(384, 224), Vector2i(224, 310)]:
		m.frame_width = screen.x
		m.frame_height = screen.y
		var max_x := float(g.level["width"] * m.TILE - m.frame_width)
		var max_y := float(g.level["height"] * m.TILE - m.frame_height)
		b.state = "transform"
		b.state_t = m.BARON_TRANSFORM_TIME
		good = good and m.baron_transform_camera(g, player_view, max_x, max_y).is_equal_approx(player_view)
		b.state_t = m.BARON_TRANSFORM_TIME * 0.45
		var hero_shot: Vector2 = m.baron_transform_camera(g, player_view, max_x, max_y)
		var center: Vector2 = b.box().get_center()
		good = good and hero_shot.x > player_view.x and is_equal_approx(hero_shot.x, clampf(center.x - m.frame_width * 0.5, 0.0, max_x))
		b.state_t = m.BARON_TRANSFORM_TIME * 0.12
		var coming_back: Vector2 = m.baron_transform_camera(g, player_view, max_x, max_y)
		good = good and coming_back.x > player_view.x and coming_back.x < hero_shot.x
		b.state = "idle"
		good = good and m.baron_transform_camera(g, player_view, max_x, max_y).is_equal_approx(player_view)
	m.frame_width = original_width
	m.frame_height = original_height
	check("Baron camera pans, holds and returns to the player on desktop and phone", good)

func baron_transform_checks() -> void:
	start(1, 9)
	var g = m.game
	var p = g.players[0]
	var b = g.boss
	g.boss_active = true
	b.state = "throw"; b.state_t = 0.0
	m.update_boss(g, m.DT)
	var gray: Color = m.S["baron_gray_rock"].get_pixel(5, 5)
	check("normal Baron fires a single gray rock", g.projectiles.size() == 1 and g.projectiles[0].get("sprite", "rock") == "baron_gray_rock" and b.shots_per_burst == 1
		and is_equal_approx(gray.r, gray.g) and is_equal_approx(gray.g, gray.b) and gray.a > 0.9 and m.S["baron_gray_rock"].get_data() != m.S["rock"].get_data())
	check("normal Baron's first shot travels 15 percent farther with the original arc and hitbox", g.projectiles.size() == 1
		and is_equal_approx(absf(g.projectiles[0]["vx"]), 184.0) and g.projectiles[0]["vy"] == -260.0
		and g.projectiles[0]["w"] == 10 and g.projectiles[0]["h"] == 10)
	p.x = b.x; p.y = b.y; p.invuln = 0.0
	var hearts: int = p.lives
	var position := Vector2(p.x, p.y)
	m.damage_boss(g, b, b.hp, p)
	check("first defeat begins a three-second crimson transition", is_equal_approx(m.BARON_TRANSFORM_TIME, 3.0) and b.state == "transform" and is_equal_approx(b.state_t, m.BARON_TRANSFORM_TIME) and b.name == "Barón Mapache" and b.hp == 8 and b.shots_per_burst == 2 and g.projectiles.is_empty())
	var cue: AudioStreamWAV = m.synth.music["crimson_shift"]
	check("crimson score starts on transformation and loops only its combat section", m.synth.current_music == "crimson_shift" and cue.loop_mode == AudioStreamWAV.LOOP_FORWARD and absf(float(cue.loop_begin) / cue.mix_rate - m.BARON_TRANSFORM_TIME) < 0.02 and cue.get_length() > 8.0)
	var hp_before: int = b.hp
	m.damage_boss(g, b, 999, p)
	frames(25)
	check("transition freezes the fight and blocks damage both ways", b.state == "transform" and b.hp == hp_before and p.lives == hearts and Vector2(p.x, p.y) == position and g.projectiles.is_empty())
	check("Baron keeps his normal name before the visual change", b.name == "Barón Mapache")
	var before_pause: float = b.state_t
	m.toggle_pause()
	frames(25)
	check("pause freezes the transformation clock", m.state == "paused" and is_equal_approx(b.state_t, before_pause))
	m.toggle_pause()
	check("resume restores the transformation cue rather than the fight music", m.synth.current_music == "crimson_shift")
	var reveal_remaining: float = m.BARON_TRANSFORM_TIME * (1.0 - m.BARON_REVEAL_PROGRESS)
	frames(ceili((b.state_t - reveal_remaining) / m.DT) + 2)
	check("crimson name appears around the silhouette change", b.state == "transform" and b.name == "Barón Carmesí" and PixelFont.width(b.name.to_upper()) <= 170)
	p.x = b.x - 100; p.y = b.y
	frames(ceili(b.state_t / m.DT) + 3)
	check("crimson combat resumes while the original score continues", m.state == "playing" and b.state != "transform" and b.alive and b.hp == 8 and m.synth.current_music == "crimson_shift" and m.synth.music_player.stream == cue)
	m.toggle_pause()
	m.toggle_pause()
	check("unpausing the transformed fight keeps the new music", m.synth.current_music == "crimson_shift" and m.synth.music_player.stream == cue)
	b.invuln = 0.0; b.state = "throw"; b.state_t = 0.0
	g.projectiles.clear()
	m.update_boss(g, m.DT)
	for i in 18:
		m.update_boss(g, m.DT)
	var crimson_shots: Array = g.projectiles.duplicate()
	var red_art: Image = m.S["crimson_rock"]
	var red_core: Color = red_art.get_pixel(5, 5)
	check("crimson Baron fires two red rocks with the old hitbox and flight", crimson_shots.size() == 2 and crimson_shots.all(func(pr): return pr.get("sprite") == "crimson_rock" and pr["w"] == 10 and pr["h"] == 10 and pr["vy"] == -260.0 and absf(pr["vx"]) == 200.0))
	check("crimson rocks are visibly red and distinct from normal rocks", red_core.r > red_core.g * 1.5 and red_core.r > red_core.b * 1.3 and red_art.get_data() != m.S["rock"].get_data())
	b.invuln = 0.0
	m.damage_boss(g, b, b.hp, p)
	check("final Baron defeat still clears shots and drops one green diamond", not b.alive and g.projectiles.is_empty() and g.items.filter(func(it): return it.type == "life_gem").size() == 1 and g.exit != null)
	start(1, 9)
	g = m.game; b = g.boss; p = g.players[0]
	m.damage_boss(g, b, b.hp, p)
	m.toggle_pause()
	tap(KEY_DOWN)
	check("pause offers only Continue and Main Menu during the transformation",
		m.menu_sel == 1 and m.state == "paused" and m.PAUSE_ITEMS == ["CONTINUAR", "VOLVER AL MENÚ PRINCIPAL"])
	tap(KEY_UP)
	tap(KEY_ENTER)
	wait_playing()
	check("Continue resumes the same transformation without resetting it", m.game == g and b.phase == 2 and b.hp == 8 and b.state == "transform")

func alley_meteor_checks() -> void:
	m.meteor_rng.seed = 20261212
	var times := {}
	var places := {}
	var reached := true
	for trial in 12:
		var g = m.load_level(1)
		g.time = g.meteor.due
		times[g.time] = true
		m.update_meteor(g, m.DT)
		reached = reached and g.meteor.phase == "warning"
		places[g.meteor.target] = true
	check("Callejón always schedules one visible meteor, with variable timing and location",
		reached and times.size() > 4 and places.size() > 3 and m.load_level(0).meteor == null and m.load_level(3).meteor == null,
		"(warned=%s, times=%d, places=%s)" % [reached, times.size(), places.keys()])
	var g = m.load_level(1)
	m.game = g
	m.state = "playing"
	g.time = g.meteor.due
	m.update_meteor(g, m.DT)
	var meteor = g.meteor
	var target: Vector2 = meteor.target
	var warned: float = meteor.remaining
	var p = g.players[0]
	var hearts: int = p.lives
	var lives: int = p.attempts
	p.x = target.x - 8.0
	p.y = target.y - 16.0
	m.state = "paused"
	for i in 70:
		m.tick(false)
	check("meteor warning freezes during pause", meteor.phase == "warning" and meteor.remaining == warned and p.lives == hearts)
	m.state = "playing"
	for i in 45:
		m.update_meteor(g, m.DT)
	check("meteor locks its warning marker and gives the player time to dodge",
		meteor.phase == "warning" and meteor.target == target and p.lives == hearts)
	for i in 210:
		m.update_meteor(g, m.DT)
	check("meteor hits once for one heart and then stops",
		meteor.phase == "done" and meteor.touched.size() == 1 and p.lives == hearts - 1 and p.attempts == lives)
	var dodge = m.load_level(1)
	dodge.time = dodge.meteor.due
	m.update_meteor(dodge, m.DT)
	var runner = dodge.players[0]
	var before: int = runner.lives
	runner.x = dodge.meteor.target.x + 38.0
	runner.y = dodge.meteor.target.y - 16.0
	for i in 110:
		m.update_meteor(dodge, m.DT)
	check("stepping clear of the warning avoids damage", dodge.meteor.phase == "done" and runner.lives == before)
	var workshop = m.load_level(2)
	var impacts: Array[Vector2] = []
	var impact_times: Array[float] = []
	var last_phase := "waiting"
	for i in 60 * 22:
		workshop.time += m.DT
		m.update_meteor(workshop, m.DT)
		if workshop.meteor.phase == "impact" and last_phase != "impact":
			impacts.append(workshop.meteor.target)
			impact_times.append(workshop.time)
		last_phase = workshop.meteor.phase
	check("Taller schedules exactly two separated impacts and prefers distinct locations",
		impacts.size() == 2 and impacts[0] != impacts[1] and impact_times[1] - impact_times[0] >= 3.0 and workshop.meteor.phase == "done",
		str(impacts) + " at " + str(impact_times))

	for index in [1, 2]:
		meteor_view_checks(index)

func meteor_view_checks(index: int) -> void:
	var covered := true
	var dodge = m.load_level(index)
	var runner = dodge.players[0]
	var original_view := Vector2i(m.frame_width, m.frame_height)
	var original_phone: bool = m.phone_view_active
	for size in [Vector2i(384, 224), Vector2i(224, 184), Vector2i(184, 224)]:
		m.phone_view_active = size.x != 384
		m.frame_width = size.x
		m.frame_height = size.y
		for tx in range(1, int(dodge.boss.x / m.TILE) - 4):
			for ty in range(2, dodge.level["height"]):
				var floor_tile: String = m.tile_at(dodge.level, tx, ty)
				if (not m.is_solid(floor_tile) and floor_tile not in ["P", "-"]) or m.is_solid(m.tile_at(dodge.level, tx, ty - 1)):
					continue
				runner.x = tx * m.TILE
				runner.y = ty * m.TILE - 16
				for facing in [-1, 1]:
					runner.dir = facing
					m.update_camera(dodge, 1.0)
					covered = covered and m.choose_meteor_target(dodge, dodge.meteor, dodge.players) != Vector2.INF
	m.phone_view_active = original_phone
	m.frame_width = original_view.x
	m.frame_height = original_view.y
	check("level %d standing cameras have a visible meteor target on desktop and mobile" % (index + 1), covered)

func platform_drop_checks() -> void:
	for kind in ["plank", "h", "v"]:
		start(1)
		var g = m.game
		var player = g.players[0]
		g.platforms.clear()
		g.crates.clear()
		g.enemies.clear()
		g.items.clear()
		g.boss = null
		for tx in range(10, 19):
			for row in range(2, 13):
				m.set_tile(g.level, tx, row, ".")
			m.set_tile(g.level, tx, 9, "P")
			m.set_tile(g.level, tx, 12, "#")
			if kind == "plank":
				m.set_tile(g.level, tx, 6, "P")
		if kind != "plank":
			g.platforms.append(m.make_platform(13 * 16, 6 * 16 + 3, kind, 18, 35))
		player.x = 14 * 16.0
		player.y = 70.0
		player.vy = 0.0
		player.on_ground = false
		for n in range(20):
			m.tick(false)
		var top: float = 96.0 if kind == "plank" else g.platforms[0]["y"]
		check("player starts supported for down test " + kind, player.on_ground and is_equal_approx(player.box().end.y, top))
		down(KEY_DOWN if kind != "v" else "TouchDown")
		m.tick(false)
		check("down immediately leaves support " + kind, not player.on_ground and player.vy > 0.0)
		for n in range(28):
			m.tick(false)
		check("holding down lands on the next plank " + kind, player.on_ground and is_equal_approx(player.box().end.y, 144.0))
		up(KEY_DOWN if kind != "v" else "TouchDown")
		m.tick(false)
		down(KEY_DOWN)
		up(KEY_DOWN)
		for n in range(28):
			m.tick(false)
		check("second tap reaches solid floor " + kind, player.on_ground and is_equal_approx(player.box().end.y, 192.0))
		down(KEY_DOWN)
		m.tick(false)
		up(KEY_DOWN)
		check("down on solid floor still crouches " + kind, player.crouching and player.on_ground
			and is_equal_approx(player.box().end.y, 192.0) and player.lives == player.max_lives)
	m.go_menu()


func run() -> void:
	check_pause_checkerboard()
	m.meteor_rng.seed = 20261212
	frames(5)
	shot("00-menu")
	check("menu shows", m.state == "menu")
	# The release footer sticks to the actual canvas bottom, not the menu panel.
	m.build_version = "1.019"
	m.build_published = "11/12/2026 - 20:10 hs"
	m.build_author = "martinc2015"
	for width in [224, 384, 480]:
		m.frame_width = width
		var footer: Array[String] = m.main_menu_footer_lines()
		check("title footer fits width %d with date and author" % width,
			footer.size() >= 2 and footer[0].contains("1.019") and " ".join(footer).contains("@martinc2015")
			and " ".join(footer).contains("20:10") and footer.all(func(line): return PixelFont.width(line) + 1 <= width - 12))
		check("title reserves footer room below the characters at width %d" % width,
			m.title_ground_y() == m.frame_height - m.main_menu_footer_height())
	m.frame_width = m.W
	m.build_version = ""
	m.build_published = ""
	m.build_author = ""
	var missing_vest: Array = []
	for sprite in m.S:
		if not sprite.begins_with("hero_") and not sprite.begins_with("hero2_"):
			continue
		var img: Image = m.S[sprite]
		var cloth := "2b2d36"
		var has_vest := false
		for yy in img.get_height():
			for xx in img.get_width():
				if img.get_pixel(xx, yy).to_html(false) == cloth:
					has_vest = true
		if not has_vest:
			missing_vest.append(sprite)
	check("both mice wear the black vest in all frames and directions", missing_vest.is_empty(), str(missing_vest))
	var nico_idle: Image = m.S["hero_idle_r"]
	var lila_idle: Image = m.S["hero2_idle_r"]
	check("biker vests leave the arms bare", nico_idle.get_pixel(15, 16).to_html(false) == "70708c" and lila_idle.get_pixel(15, 16).to_html(false) == "ac8448")
	check("menu starts on JUGAR", m.menu_sel == 0 and m.menu_items()[0] == "JUGAR")
	# Desktop clicks use the visible rows; hover does not change keyboard selection.
	m.menu_sel = 1
	var mm := InputEventMouseMotion.new()
	mm.position = Vector2(192, 85)
	m._input(mm)
	check("mouse hover does not change the selection", m.menu_sel == 1 and m.state == "menu")
	var mb := InputEventMouseButton.new()
	mb.button_index = MOUSE_BUTTON_LEFT
	mb.pressed = true
	mb.position = Vector2(192, 97)
	m._input(mb)
	check("desktop click on NIVELES opens the selector", m.state == "levelselect")
	m.draw_level_select()
	mb.position = m.level_pointer_cards[8].get_center()
	m._input(mb)
	check("click on a locked level does not start a game", m.state == "levelselect" and m.menu_sel == 8)
	mb.position = m.level_pointer_cards[0].get_center()
	m._input(mb)
	check("click on an unlocked level starts that level", m.state == "intro" and m.level_index == 0)
	m.go_menu()
	mb.position = Vector2(192, 85)
	m.web_touch_enabled = true
	m._input(mb)
	check("touch layouts still use the virtual controls to start", m.state == "menu")
	m.web_touch_enabled = false
	m._input(mb)
	check("desktop click on JUGAR starts a fresh game", m.state == "intro" and m.level_index == 0)
	m.go_menu()
	check("mouse cursor remains visible", Input.mouse_mode == Input.MOUSE_MODE_VISIBLE)
	mb.position = Vector2(192, 111)
	var muted_before: bool = m.synth.muted
	m._input(mb)
	check("desktop click on SONIDO toggles sound without leaving the menu", m.state == "menu" and m.synth.muted != muted_before)
	m._input(mb)
	m.synth.stop_music()
	var mb_out := InputEventMouseButton.new()
	mb_out.button_index = MOUSE_BUTTON_LEFT
	mb_out.pressed = true
	mb_out.position = Vector2(30, 30)
	m._input(mb_out)
	check("click outside panel starts menu music", m.synth.current_music == "menu" and m.synth.music_player.playing, "(track %s playing %s)" % [m.synth.current_music, str(m.synth.music_player.playing)])
	m.menu_sel = 0

	# every level theme from the original soundtrack must render and be audible
	var missing := []
	var seen := {}
	for def in GameData.LEVELS:
		var nm: String = def["music"]
		if seen.has(nm):
			continue
		seen[nm] = true
		var st = m.synth._get_music(nm)
		if st == null or st.data.size() < 2000:
			missing.append(nm)
	check("all level themes render", missing.is_empty(), str(missing))

	# ---------------- single player
	start(1)
	check("level starts its own music", m.synth.current_music == "level1" and m.synth.music_player.playing, "(music %s)" % m.synth.current_music)
	var g = m.game
	var p = g.players[0]
	check("1P loads", m.state == "playing" and g.players.size() == 1)
	shot("01-L1-start")
	frames(30)
	var y0: float = p.y
	var min_y := y0
	down(KEY_Z)
	for i in 60:
		frames(1); min_y = min(min_y, p.y)
	up(KEY_Z); frames(40)
	check("full jump ~3.5 tiles", y0 - min_y > 50 and y0 - min_y < 70, "(%.1f px)" % (y0 - min_y))
	var y1: float = p.y
	min_y = y1
	down(KEY_Z); frames(4); up(KEY_Z)
	for i in 50:
		frames(1); min_y = min(min_y, p.y)
	check("short hop is lower", y1 - min_y < 40, "(%.1f px)" % (y1 - min_y))
	frames(30)
	var x0: float = p.x
	hold(KEY_RIGHT, 60)
	check("runs right", p.x - x0 > 90, "(%d px/s)" % int(p.x - x0))
	frames(30)
	var c = g.crates.filter(func(c): return not c.dead)[0]
	c.x = p.x + 14; c.y = p.y; c.vy = 0
	frames(10)
	p.dir = 1
	tap(KEY_X)
	check("picks up crate", p.carrying != null)
	shot("02-carrying")
	down(KEY_DOWN); frames(5)
	check("hides in crate", p.hiding)
	shot("03-hiding")
	var e = g.enemies.filter(func(e): return e.alive and e.type == "slime")[0]
	e.x = p.x + 4; e.y = p.y
	var lives: int = p.lives
	frames(20)
	check("hidden player is not hurt", p.lives == lives)
	up(KEY_DOWN); frames(2)
	p.invuln = 0
	e.x = p.x + 70; e.y = p.y; e.stun = 3; p.dir = 1
	tap(KEY_X); frames(30)
	check("thrown crate kills enemy", not e.alive, "(score %d)" % p.score)
	frames(60)
	var rest = g.crates.filter(func(c): return not c.dead and not c.carried and c.on_ground)
	if rest.size() > 0:
		var c3 = rest[0]
		p.x = c3.x; p.y = c3.y - 30; p.vy = 0
		frames(40)
		check("can stand on crate", p.on_ground and p.y < c3.y - 10)
	var e2 = g.enemies.filter(func(e): return e.alive and e.type == "slime")[0]
	p.invuln = 0; e2.speed = 0; p.x = e2.x; p.y = e2.y - 22; p.vy = 200
	frames(5)
	check("stomp kills and bounces", not e2.alive and p.vy < 0)
	# pit: respawn near, not at the start
	var pit := -1
	for tx in range(30, g.level["width"] - 30):
		var solid := false
		for ty in g.level["height"]:
			if m.is_solid(m.tile_at(g.level, tx, ty)):
				solid = true
		if not solid:
			pit = tx
			break
	if pit > 0:
		p.x = (pit - 6) * 16; p.y = 120; p.vy = 0; p.invuln = 0
		frames(60)
		var lb: int = p.lives
		p.x = pit * 16 + 2; p.vx = 0
		frames(90)
		check("pit costs a life, respawn nearby", p.lives == lb - 1 and abs(p.x - pit * 16) < 120, "(x %d vs pit %d)" % [int(p.x / 16), pit])
	var sp = g.items.filter(func(i): return i.type == "spring")[0]
	p.invuln = 0; p.x = sp.x; p.y = sp.y - 20; p.vy = 50
	var top: float = p.y
	for i in 60:
		frames(1); top = min(top, p.y)
	check("spring reaches high route", top / 16.0 < sp.y / 16.0 - 7 and top > -4, "(top row %.1f)" % (top / 16.0))
	shot("04-high-route")
	var b = g.boss
	p.invuln = 99; p.x = b.x - 170; p.y = b.y; frames(30)
	check("boss activates", g.boss_active, "(%s / %s)" % [b.name, b.kind])
	var hp: int = b.hp
	b.invuln = 0
	var c4 = g.crates.filter(func(c): return not c.dead and not c.carried)[0]
	c4.x = b.x + 8; c4.y = b.y - 8; c4.vy = 0; c4.thrown = true; c4.vx = 200
	frames(5)
	check("crate damages boss", b.hp == hp - 1)
	shot("05-boss")
	m._input(_key_event(KEY_ESCAPE, true)); m._input(_key_event(KEY_ESCAPE, false)); frames(1)
	check("pause", m.state == "paused")
	shot("06-pause")
	m._input(_key_event(KEY_ESCAPE, true)); m._input(_key_event(KEY_ESCAPE, false)); frames(1)
	check("resume", m.state == "playing")

	# ---------------- every level: beat the boss, take the exit
	for lv in 10:
		g = m.game
		p = g.players[0]
		p.lives = 5; p.invuln = 999
		var n := "%02d" % (lv + 1)
		p.x = int(g.level["width"] * 0.4) * 16; p.y = 20; p.vy = 0
		frames(40)
		shot("L%s-a-mid" % n)
		b = g.boss
		p.x = b.x - 170; p.y = 20; p.vy = 0
		frames(30)
		var k := 0
		while b.alive and k < 80:
			b.invuln = 0
			var cs = g.crates.filter(func(c): return not c.dead and not c.carried)
			if cs.is_empty():
				break
			var cc = cs[0]
			cc.x = b.x + 8; cc.y = b.y - 8; cc.vy = 0; cc.thrown = true; cc.vx = 200
			frames(6)
			if k == 0:
				shot("L%s-b-boss" % n)
			k += 1
		p.x = g.exit["x"]; p.y = g.exit["y"] + 16; p.vy = 0
		frames(10)
		hold(KEY_UP, 5)
		frames(100)
		var ok: bool = not b.alive and (m.state == "victory" or (m.game.index == lv + 1))
		check("level %d playable" % (lv + 1), ok, "(%s / %s, routes %d)" % [b.name, b.kind, g.items.filter(func(i): return i.type == "spring").size()])
		if not ok:
			break
		wait_playing()
	check("final -> victory", m.state == "victory", "(%s)" % m.state)
	shot("07-victory")
	var save := FileAccess.get_file_as_string(TEST_SAVE)
	check("progress saved", save.contains("\"unlocked\":10"), save)

	# ---------------- co-op
	m.go_menu()
	start(2)
	g = m.game
	check("2P loads two players", g.players.size() == 2 and g.players[1].skin == "hero2")
	var a = g.players[0]
	var b2 = g.players[1]
	frames(20)
	var ax: float = a.x
	var bx: float = b2.x
	hold(KEY_D, 30); hold(KEY_RIGHT, 30)
	check("J1 WASD / J2 arrows", a.x > ax + 20 and b2.x > bx + 20)
	shot("08-coop")
	a.x = 100; b2.x = 700; frames(3)
	check("players kept within one screen", abs(b2.x - a.x) <= 345, "(gap %d)" % int(b2.x - a.x))
	a.x = 200; a.y = 100; frames(60)
	b2.x = a.x; b2.y = a.y - 30; b2.vy = 0; frames(30)
	check("J2 can stand on J1", b2.on_ground and b2.y < a.y - 10)
	shot("09-coop-stack")
	b2.lives = 1; b2.attempts = 1; b2.invuln = 0; m.hurt_player(g, b2); frames(120)
	check("J2 out, game continues", b2.out and m.state == "playing")
	a.lives = 1; a.attempts = 1; a.invuln = 0; m.hurt_player(g, a); frames(120)
	check("both out -> game over", m.state == "gameover")
	shot("10-gameover")
	life_reserve_checks()
	pause_exit_checks()
	pit_invulnerability_checks()
	thrown_crate_and_input_checks()
	web_progress_checks()
	regressions()
	story_checks()
	player_count_checks()
	backdrop_prop_checks()
	audit_fix_checks()
	platform_drop_checks()
	door_key_checks()
	boss_gate_checks(0)
	boss_gate_checks(1)
	fortress_route_checks()
	volcano_checks()
	key1_box_checks()
	laboratory_checks()
	audit_regression_checks()

	alley_meteor_checks()
	print("\n".join(results))
	print("RESULT: %d failed of %d" % [fails, results.size()])
	quit(1 if fails > 0 else 0)

func laboratory_checks() -> void:
	var lab = m.load_level(8)
	var workshop = m.load_level(2)
	check("Laboratory has a distinct map and the Workshop stays an outdoor factory",
		lab.level["theme"] == "lab" and workshop.level["theme"] == "factory" and lab.level["map"] != workshop.level["map"])
	check("Laboratory has energized floors, multiple elevator directions and its own platforms",
		m.tile_at(lab.level, 13, 11) == "S" and m.tile_at(lab.level, 45, 13) == "S"
		and lab.platforms.map(func(platform): return platform["axis"]) == ["h", "v", "v"]
		and m.T["lab_plat"].get_data() != m.T["factory_plat"].get_data())
	var lab_scene := Art.new_img(384, 224)
	var workshop_scene := Art.new_img(384, 224)
	Art.draw_parallax(lab_scene, "lab", 97.0, 0.25)
	Art.draw_parallax(workshop_scene, "factory", 97.0, 0.25)
	check("Laboratory renders indoors with its own parallax art", lab_scene.get_data() != workshop_scene.get_data())
	start(1, 8)
	var player = m.game.players[0]
	for tick in 210:
		m.tick(false)
	check("first 3.5 seconds in the Laboratory are safe at idle without spawn invulnerability",
		m.state == "playing" and player.lives == player.max_lives and not player.dead
		and player.invuln <= 0.0 and m.game.enemies.filter(func(e): return e.type == "beetle").size()
			== lab.enemies.filter(func(e): return e.type == "beetle").size())


func life_reserve_checks() -> void:
	start(1)
	var g = m.game
	g.enemies.clear()
	var p = g.players[0]
	check("new run starts with five hearts and five attempts", p.lives == 5 and p.attempts == 5)
	m.hurt_player(g, p)
	check("nonfatal hit loses a heart, not an attempt", p.lives == 4 and p.attempts == 5 and not p.dead)
	check("damage creates one floating minus-heart without affecting score",
		g.texts.size() == 1 and g.texts[0].get("heart_loss", false) and p.score == 0
		and is_equal_approx(g.texts[0]["x"], p.x + 2.0))
	var popup_y: float = g.texts[0]["y"]
	m.update_particles(g, 0.25)
	check("heart rises at the same rate as score", is_equal_approx(g.texts[0]["y"], popup_y - 5.0))
	m.update_particles(g, 0.75)
	check("heart expires like the score popups", g.texts.is_empty())
	var desktop: Image = m.S["ui_heart_loss"]
	var mobile: Image = m.S["ui_heart_loss_touch"]
	var red := Color("#ff3333")
	check("desktop and touch minus stays transparent around a thicker red stroke",
		desktop.get_size() == Vector2i(20, 13) and mobile.get_size() == Vector2i(28, 18)
		and desktop.get_pixel(7, 7) == red and mobile.get_pixel(10, 10) == red
		and desktop.get_pixel(2, 6) == red and mobile.get_pixel(2, 8) == red
		and desktop.get_pixel(3, 5).a == 0.0 and mobile.get_pixel(3, 7).a == 0.0
		and desktop.get_pixel(3, 8).a == 0.0 and mobile.get_pixel(3, 11).a == 0.0)
	check("floating heart itself uses the saturated loss red without changing the HUD",
		desktop.get_pixel(11, 6) == red and mobile.get_pixel(16, 8) == red
		and (m.S["ui_heart"] as Image).get_pixel(2, 4) == Color("#ff5a7a"))
	for stamp: Image in [desktop, mobile]:
		var soft_pixels := 0
		var dark_pixels := 0
		for y in stamp.get_height():
			for x in stamp.get_width():
				var pixel := stamp.get_pixel(x, y)
				if pixel.a > 0.0 and pixel.a < 1.0:
					soft_pixels += 1
				elif pixel.a == 1.0 and pixel.r < 0.5:
					dark_pixels += 1
		check("heart edge is soft without any opaque dark border", soft_pixels > 0 and dark_pixels == 0)
	p.lives = 2
	p.nuts = 49
	g.items = [m.Item.new(p.x, p.y, "nut"), m.Item.new(p.x, p.y, "heart")]
	m.update_items(g, 0.0)
	check("heart and acorn rewards heal without granting attempts", p.lives == 4 and p.attempts == 5)
	check("heart and acorn healing report energy, not extra lives", g.texts.filter(func(t): return t.get("text") == "+1 ENERGÍA").size() == 2)
	p.lives = p.max_lives
	g.texts.clear()
	g.items = [m.Item.new(p.x, p.y, "life_gem"), m.Item.new(p.x, p.y, "heart")]
	m.update_items(g, 0.0)
	check("green diamond reports a life, full-health heart reports points only",
		p.lives == p.max_lives and p.attempts == 6 and g.texts.map(func(t): return t["text"]) == ["+1 VIDA", "+100"])
	p.attempts = 5
	var spawn := Vector2(p.x, p.y)
	var elapsed_deaths := 0
	var schedule_ok := true
	for remaining in [4, 3, 2, 1, 0]:
		var old_game = g
		p.x = spawn.x + 60
		p.safe_x = p.x
		p.score = 700
		p.nuts = 14
		g.boss.hp = 1
		p.lives = 1
		p.invuln = 0
		if remaining == 4:
			p.fell_out = true
			g.hit_stop = 0
			m.tick()
			check("fatal pit consumes one attempt", p.dead and p.lives == 0 and p.attempts == 4)
		else:
			m.hurt_player(g, p)
		m.hurt_player(g, p)
		schedule_ok = schedule_ok and p.dead and p.attempts == remaining
		elapsed_deaths += 1
		frames(90)
		if remaining > 0:
			wait_playing()
			g = m.game
			p = g.players[0]
			schedule_ok = schedule_ok and g != old_game and m.level_index == 0 and p.attempts == remaining
			schedule_ok = schedule_ok and Vector2(p.x, p.y).distance_to(spawn) < 1.0
			schedule_ok = schedule_ok and not p.dead and not p.out and p.lives == 5 and p.invuln > 0
			schedule_ok = schedule_ok and p.score == 700 and p.nuts == 14 and g.boss.hp == g.boss.max_hp
			g.enemies.clear()
		else:
			schedule_ok = schedule_ok and g == m.game and p.out and p.attempts == 0 and m.state == "gameover"
	check("first four full deaths reload the level from its initial spawn, fifth shows Game Over", schedule_ok and elapsed_deaths == 5)
	frames(50)
	check("Game Over stays visible until a button is pressed", m.state == "gameover")
	tap(KEY_ENTER)
	check("Game Over confirmation returns to the main menu", m.state == "menu" and m.game == null)
	tap(KEY_ENTER)
	wait_playing()
	g = m.game
	p = g.players[0]
	check("a new run from the main menu resets both counters", m.level_index == 0 and p.attempts == 5 and p.lives == 5)
	p.attempts = 3
	p.lives = 2
	m.on_level_complete()
	wait_playing()
	p = m.game.players[0]
	check("level transition preserves health and attempt reserve", m.level_index == 1 and p.attempts == 3 and p.lives == 2)
	g = m.game
	m.toggle_pause()
	tap(KEY_DOWN)
	check("Down selects Main Menu without leaving the paused game", m.menu_sel == 1 and m.state == "paused" and m.game == g)
	tap(KEY_UP)
	check("Up returns the selection to Continue", m.menu_sel == 0 and m.state == "paused")
	tap(KEY_ENTER)
	wait_playing()
	p = m.game.players[0]
	check("Continuar leaves hearts, attempts and current level intact", m.game == g and m.level_index == 1 and p.attempts == 3 and p.lives == 2)

func pause_exit_checks() -> void:
	var original_path: String = m.save_path
	var original_unlock: int = m.unlocked
	m.save_path = "user://test_pause_exit.json"
	if FileAccess.file_exists(m.save_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(m.save_path))
	start(1, 2)
	m.unlocked = 3
	m.write_save()
	var g = m.game
	m.show_msg("Mensaje del nivel")
	m.toggle_pause()
	tap(KEY_DOWN)
	tap(KEY_ENTER)
	check("keyboard returns to the main menu and discards only the current run",
		m.state == "menu" and m.game == null and m.menu_sel == 0 and m.synth.current_music == "menu"
		and m.msg_text.is_empty() and m.unlocked == 3 and m.read_save_file(m.save_path).get("unlocked") == 3)
	tap(KEY_DOWN)
	tap(KEY_ENTER)
	check("the unlocked level remains selectable after leaving the run", m.state == "levelselect" and m.menu_sel == 2)
	tap(KEY_ENTER)
	wait_playing()
	check("starting again loads a fresh attempt", m.level_index == 2 and m.game != g and m.game.players[0].attempts == 5)
	m._on_web_touch(["pause", true])
	m._on_web_touch(["down", true])
	frames(1)
	m._on_web_touch(["down", false])
	m._on_web_touch(["jump", true])
	frames(1)
	m._on_web_touch(["jump", false])
	check("touch controls also return to the main menu", m.state == "menu" and m.game == null and m.unlocked == 3)
	m.save_path = original_path
	m.unlocked = original_unlock

func thrown_crate_and_input_checks() -> void:
	for level in [5, 6]:
		var g = m.load_level(level)
		var raft: Dictionary = g.platforms.filter(func(mp): return mp.base_x == (976.0 if level == 5 else 1248.0))[0]
		for thrown in [false, true]:
			var player = g.players[0]
			player.x = raft.x + 8; player.y = raft.y - 44; player.dir = 1
			var crate = m.Crate.new(player.x, player.y - 20)
			g.crates = [crate]
			player.carrying = crate
			crate.carried = true
			if thrown:
				m.throw_crate(g, player, false, true)
			else:
				m.drop_carried(g, player)
			var landed := false
			for i in 95:
				m.update_platforms(g, m.DT)
				m.update_crates(g, m.DT)
				landed = landed or (crate.on_ground and absf(crate.box().end.y - raft.y) < 1.0)
			check("level %d moving platform catches %s crate" % [level + 1, "a thrown" if thrown else "a dropped"], landed and not crate.dead)
	for explicit_jump in [false, true]:
		start(1)
		frames(30) # Let Nico land from the elevated level spawn first.
		var g = m.game
		var player = g.players[0]
		var crate = m.Crate.new(player.x, player.y)
		g.crates.append(crate)
		player.carrying = crate; crate.carried = true
		down(KEY_UP); down(KEY_X)
		if explicit_jump: down(KEY_SPACE)
		frames(1)
		up(KEY_UP); up(KEY_X); up(KEY_SPACE)
		check("throw upward preserves exactly the separate jump input (%s)" % explicit_jump,
			crate.thrown and crate.vy < 0.0 and (player.vy < 0.0) == explicit_jump)

func pit_invulnerability_checks() -> void:
	start(1)
	var g = m.game
	g.enemies.clear()
	var p = g.players[0]
	p.invuln = 1.6
	m.hurt_player(g, p)
	check("enemy damage still respects blinking protection", p.lives == 5 and p.attempts == 5 and g.texts.is_empty())
	p.safe_x = 64
	p.safe_y = 160
	p.fell_out = true
	p.hit_hazard = true
	m.tick()
	check("a pit costs exactly one heart during blinking, even with a simultaneous hazard", p.lives == 4 and p.attempts == 5 and not p.dead)
	check("a nonlethal protected fall returns to the safe point and keeps protection", absf(p.x - 64.0) < 1.0 and p.invuln > 0)
	check("simultaneous pit and hazard show one heart by the safe landing", g.texts.size() == 1
		and g.texts[0].get("heart_loss", false) and is_equal_approx(g.texts[0]["x"], p.x + 2.0))
	g.texts.clear()
	p.lives = 1
	p.fell_out = true
	g.hit_stop = 0
	m.tick()
	check("a pit on the last heart consumes one full life even while blinking", p.dead and p.lives == 0 and p.attempts == 4)
	check("fatal pit still shows a single heart at the last safe location", g.texts.size() == 1
		and g.texts[0].get("heart_loss", false) and is_equal_approx(g.texts[0]["x"], p.safe_x + 2.0)
		and is_equal_approx(g.texts[0]["y"], p.safe_y - 8.0 - 20.0 / 60.0))
	frames(90)
	wait_playing()
	p = m.game.players[0]
	check("the fatal protected fall restarts at full health without refilling lives", m.game != g and p.lives == 5 and p.attempts == 4)

func web_progress_checks() -> void:
	var old_unlocked: int = m.unlocked
	m.unlocked = 1
	for raw in ["", "invalid", "999", "1", "2.5", null]:
		m.apply_web_progress_value(raw)
	check("missing or invalid browser progress does not unlock new levels", m.unlocked == 1)
	m.go_menu()
	m.menu_sel = 1
	m.menu_activate()
	check("fresh selector starts on level 1", m.state == "levelselect" and m.menu_sel == 0)
	m.apply_web_progress_value("2")
	m.go_menu()
	m.menu_sel = 1
	m.menu_activate()
	check("selector opens with stored level 2 highlighted", m.unlocked == 2 and m.state == "levelselect" and m.menu_sel == 1)
	tap(KEY_LEFT)
	tap(KEY_ENTER)
	check("earlier levels remain playable and do not reset progress", m.level_index == 0 and m.unlocked == 2 and m.state == "intro")
	m.apply_web_progress_value("5")
	m.apply_web_progress_value("2")
	check("browser progress keeps the highest available level", m.unlocked == 5)
	m.unlocked = old_unlocked
	m.go_menu()

func fortress_route_checks() -> void:
	var level = m.load_level(9)
	var pits_ok := true
	for x in [60, 61, 62, 63, 86, 87, 88, 89]:
		pits_ok = pits_ok and m.tile_at(level.level, x, 12) == "." and m.tile_at(level.level, x, 13) == "."
	for x in [59, 64, 85, 90]:
		pits_ok = pits_ok and m.is_solid(m.tile_at(level.level, x, 12))
	check("Fortaleza has two four-tile pits with solid approaches and landings", pits_ok)
	var horizontal := false
	var vertical := false
	for platform in level.platforms:
		horizontal = horizontal or (platform.base_x == 60 * 16 and platform.base_y == 9 * 16 and platform.axis == "h")
		vertical = vertical or (platform.base_x == 86 * 16 and platform.base_y == 9 * 16 and platform.axis == "v")
	check("Fortaleza pits have horizontal and vertical moving platforms", horizontal and vertical)
	var sentries := {}
	for enemy in level.enemies:
		sentries[Vector2i(int(enemy.x / 16), int(enemy.y / 16))] = enemy.type
	check("Fortaleza has all four new sentries", sentries.get(Vector2i(51, 10)) == "beetle"
		and sentries.get(Vector2i(74, 6)) == "bat" and sentries.get(Vector2i(109, 9)) == "mole"
		and sentries.get(Vector2i(119, 10)) == "jumper")
	var nearby_spring = level.items.filter(func(it): return it.type == "spring" and is_equal_approx(it.x, 101.0 * m.TILE))[0]
	var mole = level.enemies.filter(func(e): return e.type == "mole")[0]
	var launch_zone := Rect2(nearby_spring.x - 5, nearby_spring.y - 28, 26, 44)
	var spring_clear := true
	level.players[0].x = nearby_spring.x
	level.players[0].y = nearby_spring.y
	for j in 180:
		m.update_enemies(level, m.DT)
		spring_clear = spring_clear and not launch_zone.intersects(mole.box())
	check("Fortaleza's mole no longer obstructs the second trampoline", spring_clear and sentries.get(Vector2i(102, 9), "") != "mole")
	check("Fortaleza keeps the Baron's 8 opening HP and exactly two forms",
		level.boss.kind == "baron" and level.boss.phases == 2 and level.boss.hp == 8)

func volcano_checks() -> void:
	var story_before: bool = m.story_enabled
	m.story_enabled = false
	var forest = m.load_level(0)
	var level = m.load_level(5)
	check("Vulcano chapter names its mountains", Story.CHAPTERS["vulcano"][0] == "LAS MONTAÑAS DE VULCANO" and Story.CHAPTERS["vulcano"][1].contains("montañas de fuego") and not Story.CHAPTERS["vulcano"][1].contains("bosque"))
	check("Vulcano chapter title fits desktop and phone cards", PixelFont.width(Story.CHAPTERS["vulcano"][0], 2) <= 340 and PixelFont.width(Story.CHAPTERS["vulcano"][0], 1) <= 224)
	check("Vulcano is level 6 and level 1 remains the forest", m.level_select_label(5) == "Vulcano" and m.level_select_label(0) == "Jardín" and level.level["theme"] == "volcano" and forest.level["theme"] == "forest" and level.level["map"] != forest.level["map"])
	var lava_ok := true
	for first in [28, 59, 91, 122]:
		for x in range(first, first + 4):
			lava_ok = lava_ok and m.tile_at(level.level, x, 11) == "." and m.tile_at(level.level, x, 12) == "S"
		lava_ok = lava_ok and m.tile_at(level.level, first - 1, 11) == "#" and m.tile_at(level.level, first + 4, 11) == "#"
	check("Vulcano has four distinct lava crossings with solid approaches", lava_ok)
	check("Vulcano keeps its own eight-HP guardian and level 10 keeps the Baron", level.boss.name == "Guardián de la Caldera" and level.boss.hp == 8 and level.boss.kind == "caldera" and m.load_level(9).boss.kind == "baron")
	check("Vulcano art includes separate lava and fireball sprites", m.S.has("lava") and m.S.has("fireball"))
	var red_pixels := 0
	var old_red_pixels := 0
	for y in 40:
		for x in 40:
			var hot: Color = m.S["bb_caldera1"].get_pixel(x, y)
			var old: Color = m.S["bb_owl1"].get_pixel(x, y)
			if hot.a > 0 and hot.r > hot.g * 1.5 and hot.r > hot.b * 1.2:
				red_pixels += 1
			if old.a > 0 and old.r > old.g * 1.5 and old.r > old.b * 1.2:
				old_red_pixels += 1
	check("caldera guardian has a red body, distinct from the old owl", red_pixels > old_red_pixels * 2, "(%d versus %d red pixels)" % [red_pixels, old_red_pixels])
	var added_enemies := true
	for tx in [35, 53, 73, 101, 143]:
		added_enemies = added_enemies and GameData.LEVELS[5]["map"][10].substr(tx, 1) in ["B", "E", "J"] and m.tile_at(level.level, tx, 11) == "#"
	check("Vulcano adds five spaced enemies on solid footing", added_enemies and level.enemies.size() == 11, "(%d enemies)" % level.enemies.size())
	check("Vulcano adds low stone obstacles and narrower ledges", m.tile_at(level.level, 38, 10) == "#" and m.tile_at(level.level, 112, 10) == "#" and m.tile_at(level.level, 24, 9) == "." and m.tile_at(level.level, 25, 9) == "P")
	start(1, 5)
	var cadence_game = m.game
	var guardian = cadence_game.boss
	cadence_game.boss_active = true
	guardian.state = "throw"; guardian.state_t = m.VOLCANO_FIRE_WINDUP
	var warning_ticks := 0
	while cadence_game.projectiles.is_empty() and warning_ticks < 100:
		m.update_boss(cadence_game, m.DT)
		warning_ticks += 1
	check("Vulcano fire warning stays legible", warning_ticks * m.DT >= 0.68 and warning_ticks * m.DT <= 0.72)
	var cycle_ticks := 0
	cadence_game.projectiles.clear()
	guardian.state = "throw"; guardian.state_t = m.VOLCANO_FIRE_WINDUP + m.VOLCANO_FIRE_RECOVERY
	while cadence_game.projectiles.is_empty() and cycle_ticks < 200:
		m.update_boss(cadence_game, m.DT)
		cycle_ticks += 1
	var old_ticks := 0
	cadence_game.projectiles.clear()
	guardian.kind = "owl"; guardian.state = "throw"; guardian.state_t = 0.9 + 1.35
	while cadence_game.projectiles.is_empty() and old_ticks < 200:
		m.update_boss(cadence_game, m.DT)
		old_ticks += 1
	check("Vulcano's equivalent volley cycle is 30 percent faster", cycle_ticks > 0 and absf(float(old_ticks) / cycle_ticks - 1.3) < 0.03, "(%d versus %d ticks)" % [cycle_ticks, old_ticks])

	m.start_level(5, false)
	frames(12)
	check("Vulcano chapter renders at level entry", m.state == "intro" and m.level_index == 5)
	m.web_phone_view = true
	m.render()
	m.web_phone_view = false
	m.render()

	start(1, 5)
	var g = m.game
	var p = g.players[0]
	var lives: int = p.lives
	var attempts: int = p.attempts
	var jump_left := 0
	var reached := false
	down(KEY_RIGHT)
	for step in 1700:
		if m.game != g or m.state != "playing":
			break
		if p.x >= g.boss.x - 270:
			reached = true
			break
		if jump_left == 0 and p.on_ground:
			var tx := int(p.x / 16.0)
			var gap_soon := false
			for ahead in range(tx + 2, tx + 5):
				gap_soon = gap_soon or m.tile_at(g.level, ahead, 11) == "."
			var enemy_soon := false
			for foe in g.enemies:
				if foe.alive and foe.x > p.x and foe.x < p.x + 60 and absf(foe.y - p.y) < 35:
					enemy_soon = true
			if gap_soon or enemy_soon:
				jump_left = 22
				down(KEY_Z)
		frames(1)
		if jump_left > 0:
			jump_left -= 1
			if jump_left == 0:
				up(KEY_Z)
	up(KEY_Z)
	up(KEY_RIGHT)
	check("Vulcano route reaches the guardian by walking and jumping", reached and p.lives > 0 and p.attempts == attempts, "(x %.1f, hearts %d/%d, lives %d/%d, state %s)" % [p.x, p.lives, lives, p.attempts, attempts, m.state])
	m.story_enabled = story_before

# Bugs found by tests/fuzz.gd; each check keeps one of them fixed.
func box_in_wall(lvl: Dictionary, r: Rect2) -> bool:
	for t in m.tiles_overlapping(lvl, r.grow(-2)):
		if m.is_solid(t[2]):
			return true
	return false

func regressions() -> void:
	m.go_menu()
	var bad := []
	for lv in 10:
		m.num_players = 1
		var g0 = m.load_level(lv)
		if box_in_wall(g0.level, g0.boss.box()):
			bad.append(lv + 1)
	check("no boss spawns inside a wall", bad.is_empty(), str(bad))

	start(1, 0)
	var g = m.game
	var p = g.players[0]
	p.invuln = 99
	g.enemies.clear()
	frames(30)
	hold(KEY_RIGHT, 40)
	down(KEY_RIGHT); down(KEY_Z)
	var x0: float = p.x
	frames(1)
	var air := 0
	while air < 120:
		frames(1); air += 1
		if p.on_ground:
			break
	up(KEY_RIGHT); up(KEY_Z)
	check("running jump clears a 5-tile gap", p.x - x0 >= 70, "(%.1f px)" % (p.x - x0))

	var b = g.boss
	g.boss_active = true
	b.x = b.home_x; b.y = g.level["height"] * 16 + 200; b.vy = 100
	frames(3)
	check("boss that falls out comes back", b.y < g.level["height"] * 16 and b.alive, "(y %d)" % b.y)

	var c = g.crates.filter(func(c): return not c.dead and not c.carried)[0]
	# build a one-tile wall on flat ground and slide a crate into it
	var wall := -1
	var wy := -1
	for tx in range(6, 60):
		var gr: int = m.ground_row(g.level, tx)
		if gr > 2 and gr == m.ground_row(g.level, tx + 1) and gr == m.ground_row(g.level, tx + 2) and m.tile_at(g.level, tx, gr - 1) == ".":
			wall = tx + 2; wy = gr - 1
			m.set_tile(g.level, wall, wy, "#")
			break
	check("found a spot for the wall test", wall > 0)
	if wall > 0:
		c.thrown = false; c.x = (wall - 1) * 16 + 1; c.y = wy * 16 + 1; c.vx = 160; c.vy = 0
		frames(30)
		check("sliding crate stops at walls", not box_in_wall(g.level, c.box()), "(tile %d,%d)" % [int(c.x / 16), int(c.y / 16)])

	# level 3 boss arena has a diagonal brick wall: bodies used to slip in and climb inside it
	start(1, 2)
	var g3 = m.game
	var p3 = g3.players[0]
	p3.invuln = 999; g3.enemies.clear(); g3.boss.alive = false
	var stuck := []
	for row in range(4, 12):
		for vx in [140.0, -140.0]:
			p3.x = (157 if vx > 0 else 162) * 16 - (20 if vx > 0 else -20); p3.y = row * 16; p3.vy = 0
			var cr = g3.crates.filter(func(c): return not c.dead and not c.carried)[0]
			cr.x = p3.x; cr.y = p3.y - 20; cr.vx = vx * 2.5; cr.vy = 120; cr.thrown = true
			for f in 40:
				down(KEY_RIGHT if vx > 0 else KEY_LEFT)
				if f % 9 == 0: tap(KEY_Z)
				frames(1)
				if box_in_wall(g3.level, p3.box()) or box_in_wall(g3.level, cr.box()):
					stuck.append("row %d dir %d" % [row, sign(vx)])
					break
			up(KEY_RIGHT); up(KEY_LEFT)
	check("nothing gets inside the diagonal wall", stuck.is_empty(), str(stuck))

	var mp = g.platforms[0] if g.platforms.size() > 0 else null
	if mp == null:
		start(1, 6)   # mountain has moving platforms
		g = m.game; p = g.players[0]; p.invuln = 99; g.enemies.clear()
		mp = g.platforms[0]
	p.x = mp["x"] + 16; p.y = mp["y"] - 120; p.vy = 600
	frames(20)
	check("fast fall lands on moving platform", p.on_ground and abs(p.y + p.by + p.h - mp["y"]) < 4, "(feet %.1f vs %.1f)" % [p.y + p.by + p.h, mp["y"]])

	g.completed = true
	g.complete_timer = 99
	p.invuln = 0
	var lv0: int = p.lives
	m.hurt_player(g, p)
	check("no damage after level complete", p.lives == lv0)
	p.lives = 0
	p.dead = true
	p.attempts = 3
	m.start_level(m.level_index, true)
	check("advance during a nonfinal death restores hearts without restoring attempts", m.game.players[0].lives == 5 and m.game.players[0].attempts == 3)

	# web: key events may arrive with only the key code (physical code 0)
	start(1, 0)
	var pw = m.game.players[0]
	pw.invuln = 99; m.game.enemies.clear()
	frames(30)
	var yw: float = pw.y
	var topw: float = pw.y
	var ev := InputEventKey.new()
	ev.keycode = KEY_Z; ev.physical_keycode = 0; ev.pressed = true
	m._input(ev)
	for i in 30:
		frames(1); topw = min(topw, pw.y)
	var ev2 := InputEventKey.new()
	ev2.keycode = KEY_Z; ev2.physical_keycode = 0; ev2.pressed = false
	m._input(ev2)
	frames(40)
	check("jump works with key code only (web)", yw - topw > 50, "(%.1f px)" % (yw - topw))
	var sp := InputEventKey.new()
	sp.keycode = KEY_SPACE; sp.physical_keycode = KEY_SPACE; sp.pressed = true
	m._input(sp)
	topw = pw.y
	for i in 30:
		frames(1); topw = min(topw, pw.y)
	sp = InputEventKey.new()
	sp.keycode = KEY_SPACE; sp.physical_keycode = KEY_SPACE; sp.pressed = false
	m._input(sp)
	frames(40)
	check("space jumps through the input event path", yw - topw > 50, "(%.1f px)" % (yw - topw))

	m.show_game_over()
	down(KEY_Z); frames(1); up(KEY_Z); frames(1)
	check("game over ignores mashed jump", m.state == "gameover")
	frames(50)
	tap(KEY_ENTER)
	check("game over menu still works", m.state == "menu" and m.game == null)
	start(1)
	m.show_game_over()
	frames(50)
	m._on_web_touch(["jump", true])
	frames(2)
	m._on_web_touch(["jump", false])
	check("touch A returns from Game Over to the main menu", m.state == "menu" and m.game == null)
	start(1)
	m.show_game_over()
	frames(50)
	tap(KEY_ESCAPE)
	check("Escape returns from Game Over to the main menu", m.state == "menu" and m.game == null)

func story_checks() -> void:
	m.story_enabled = true
	m.go_menu()
	frames(2)
	m.num_players = 1
	m.menu_sel = 0
	tap(KEY_ENTER)
	check("JUGAR opens the intro story", m.state == "story", m.state)
	var seen := {}
	var n := 0
	while m.state == "story" and n < 40:
		var bg: String = m.story[m.story_i]["bg"]
		if not seen.has(bg):
			frames(200)
			shot("11-story-" + bg)
			seen[bg] = true
		tap(KEY_Z); tap(KEY_Z)
		n += 1
	check("intro story shows night, storm and dawn", seen.has("night") and seen.has("storm") and seen.has("dawn"), str(seen.keys()))
	check("intro story leads to the chapter card", m.state == "intro", m.state)
	frames(40)
	shot("12-chapter-card")
	wait_playing()
	check("chapter card then the level", m.state == "playing" and m.level_index == 0)
	var g = m.game
	var p = g.players[0]
	p.invuln = 999
	p.x = g.boss.x - 170; p.y = 20; p.vy = 0
	frames(30)
	check("guardian talks before the fight", m.state == "story" and m.story[0]["who"] == "mole", m.state)
	check("1P: Lila never answers a guardian", m.story.all(func(s): return s["who"] != "lila"), str(m.story))
	var solo_ok := true
	for i in 10:
		for s in Story.boss_panels(i, true):
			if s["who"] == "lila":
				solo_ok = false
	check("1P speeches for every guardian use Nico", solo_ok)
	check("2P speeches keep Lila", Story.boss_panels(1, false).any(func(s): return s["who"] == "lila"))
	frames(150)
	shot("13-boss-talk")
	tap(KEY_ESCAPE)
	check("ESC skips to the fight with the alarm", m.state == "playing" and m.danger_t > 0, m.state)
	frames(6)
	shot("14-danger")
	m.start_level(0, false)
	wait_playing()
	g = m.game
	g.players[0].invuln = 999
	g.players[0].x = g.boss.x - 170; g.players[0].y = 20
	frames(30)
	check("guardian does not repeat the speech on retry", m.state == "playing" and g.boss_active, m.state)
	m.level_index = 9
	m.on_level_complete()
	check("last level plays the ending", m.state == "story" and m.story[0]["bg"] == "throne", m.state)
	frames(120)
	shot("15-ending-throne")
	n = 0
	while m.state == "story" and m.story[m.story_i]["bg"] != "ending" and n < 10:
		tap(KEY_Z); tap(KEY_Z); n += 1
	frames(200)
	shot("16-ending")
	tap(KEY_ESCAPE)
	check("ending leads to the victory screen", m.state == "victory", m.state)
	m.go_menu()
	frames(30)
	shot("17-title")

func _key_event(code: int, pressed: bool) -> InputEventKey:
	var ev := InputEventKey.new()
	ev.physical_keycode = code
	ev.pressed = pressed
	return ev

# The game starts with one player; player count is not stored in the save.
func player_count_checks() -> void:
	var f := FileAccess.open(TEST_SAVE, FileAccess.WRITE)
	f.store_string('{"unlocked": 3, "players": 2, "muted": false}')
	f.close()
	m.num_players = 1
	m.load_save()
	check("an old save with 2 players still opens in 1 player", m.num_players == 1, str(m.num_players))
	m.go_menu()
	frames(2)
	check("title menu omits the cooperative option", m.menu_items() == ["JUGAR", "NIVELES", "SONIDO: ON", "CONTROLES", "SALIR DEL JUEGO"], str(m.menu_items()))
	m.menu_sel = 0
	tap(KEY_DOWN)
	check("keyboard skips directly from JUGAR to NIVELES", m.menu_sel == 1 and m.menu_items()[m.menu_sel] == "NIVELES", str(m.menu_items()))
	tap(KEY_ENTER)
	check("NIVELES opens without changing player count", m.state == "levelselect" and m.num_players == 1, "state %s, players %d" % [m.state, m.num_players])
	m.go_menu()
	tap(KEY_DOWN)
	tap(KEY_DOWN)
	tap(KEY_RIGHT)
	check("SONIDO stays selectable and toggles sound", m.menu_sel == 2 and m.synth.muted, str(m.menu_items()))
	tap(KEY_RIGHT)
	tap(KEY_DOWN)
	tap(KEY_ENTER)
	check("CONTROLES opens from the main menu", m.state == "controls", m.state)
	check("keyboard help matches the primary move, jump and crate controls",
		m.controls_rows()[0][1].contains("A/D") and m.controls_rows()[1][1].contains("ESPACIO")
		and m.controls_rows()[2][1].contains("X"))
	tap(KEY_ESCAPE)
	check("Escape returns from help with CONTROLES selected", m.state == "menu" and m.menu_sel == m.CONTROLS_MENU_ROW)
	m.web_touch_enabled = true
	m.set_key("TouchJump", true)
	frames(1)
	m.set_key("TouchJump", false)
	check("touch help exposes A for jump and B for crates",
		m.state == "controls" and ["A", "SALTAR"] in m.controls_rows() and ["B", "AGARRAR O TIRAR CAJAS"] in m.controls_rows())
	m.set_key("TouchBox", true)
	frames(1)
	m.set_key("TouchBox", false)
	check("B returns from touch help", m.state == "menu" and m.menu_sel == m.CONTROLS_MENU_ROW)
	m.web_touch_enabled = false
	m.num_players = 2
	m.write_save()
	m.num_players = 1
	check("2 players is not written to the save", not FileAccess.get_file_as_string(TEST_SAVE).contains("players"), FileAccess.get_file_as_string(TEST_SAVE))
	check("the player's own save file is not touched by tests", m.save_path == TEST_SAVE)

# The giant background props (pot, daisy, mushroom...) used to swap places
# every 320 px of scrolling. Each one must slide smoothly and only wrap
# around while it is completely off-screen.
func backdrop_prop_checks() -> void:
	var bad := []
	var seen_visible := 0
	for th in ["forest", "city", "factory", "mountain", "fortress"]:
		var ext := {}
		for v in 3:
			var lo := 99999
			var hi := -99999
			var pc: Array = Scenery._prop_static(th, v)
			if not pc.is_empty():
				lo = int(pc[1])
				hi = int(pc[1]) + (pc[0] as Image).get_width()
			for t in [0.0, 1.3, 2.7]:
				var tmp := Art.new_img(Scenery.W + 400, Scenery.H)
				Scenery._pass = 2
				Scenery._draw_prop(tmp, th, v, 200.0, Scenery.H - 16.0, t)
				Scenery._pass = 0
				var u := tmp.get_used_rect()
				if u.size.x > 0:
					lo = mini(lo, u.position.x - 200)
					hi = maxi(hi, u.end.x - 200)
			ext[v] = [lo, hi]
		var prev: Array = Scenery.prop_slots(0.0)
		for cam in range(1, 4000):
			var cur: Array = Scenery.prop_slots(-cam * 0.5)
			for k in cur.size():
				var v: int = cur[k][1]
				var x0: float = prev[k][0]
				var x1: float = cur[k][0]
				var e: Array = ext[v]
				var vis0: bool = x0 + e[1] > 0 and x0 + e[0] < Scenery.W
				var vis1: bool = x1 + e[1] > 0 and x1 + e[0] < Scenery.W
				if vis1:
					seen_visible += 1
				if absf(x1 - x0) > 1.0 and (vis0 or vis1) and bad.size() < 5:
					bad.append("%s prop %d jumps %d -> %d at cam %d" % [th, v, x0, x1, cam])
			prev = cur
	check("giant background props never jump or swap while on screen", bad.is_empty() and seen_visible > 0, str(bad))


# The final door opens with Up and also with the jump keys (Enter, 0, Z...).
func door_key_checks() -> void:
	for key in [KEY_ENTER, KEY_0, KEY_Z, KEY_SPACE, KEY_UP]:
		m.go_menu()
		start(1, 0)
		var g2 = m.game
		var b = g2.boss
		var p = g2.players[0]
		p.invuln = 999
		while b.alive:
			b.invuln = 0
			m.damage_boss(g2, b, 999, p)
			frames(2)
		frames(4)
		p.x = g2.exit["x"]; p.y = g2.exit["y"] + 16; p.vy = 0
		frames(3)
		var floor_before: float = p.y + 16.0
		down(key); frames(3); up(key)
		check("final door opens directly without a hop with %s" % OS.get_keycode_string(key),
			g2.completed and is_equal_approx(g2.exit_from.y, floor_before) and is_zero_approx(p.vy),
			"(state %s)" % m.state)
		frames(120)
		wait_playing()


	# Use the real web input callback; it routes the phone's jump button to the same exit.
	start(1, 0)
	var g = m.game
	var hero = g.players[0]
	hero.invuln = 999
	hero.attempts = 6
	m.damage_boss(g, g.boss, g.boss.hp, hero)
	frames(5)
	hero.x = g.exit["x"] - 5
	hero.y = g.exit["y"] + 16
	hero.vy = 0
	var sill: float = hero.y + 16.0
	var before_score: int = hero.score
	m._on_web_touch(["jump", true])
	frames(1)
	m._on_web_touch(["jump", false])
	check("touch jump starts exit without hopping or skipping the level",
		g.completed and m.game == g and g.exiting_player == hero and m.exit_gap(g) == 0
		and is_equal_approx(g.exit_from.y, sill) and is_zero_approx(hero.vy))
	frames(24)
	var closed_art: Image = m.S["door"]
	var open_art: Image = m.S["door_15"]
	var open_px := open_art.get_pixel(16, 14)
	check("the exit opens to reveal a dark doorway", m.game == g and m.exit_gap(g) == 15
		and closed_art.get_pixel(16, 14) != open_px and open_px == Art.C("#100d22"))
	frames(52)
	check("after the character enters, the door closes before the level changes",
		m.game == g and m.exit_gap(g) > 0 and m.exit_gap(g) < 15 and hero.score == before_score + 500)
	frames(17)
	check("the next level loads once and keeps the earned life", m.game != g and m.game.index == 1
		and m.game.players[0].attempts == 6 and m.game.players[0].score == hero.score)


# Checks for the 6 confirmed bugs from the static audit (fixed in main.gd).
func audit_fix_checks() -> void:
	# Bug 1: moving platforms - player must ride platform with current-frame delta (no 1-frame desync)
	start(1, 6) # mountain has moving platforms
	var g = m.game
	var p = g.players[0]
	p.invuln = 999
	g.enemies.clear()
	var mp = g.platforms[0]
	# place player on platform and let settle
	mp["x"] = mp["base_x"]
	mp["y"] = mp["base_y"]
	mp["prev_x"] = mp["x"]
	mp["prev_y"] = mp["y"]
	p.x = mp["x"] + 16
	p.y = mp["y"] - 30
	p.vx = 0
	p.vy = 200
	frames(30)
	var on_ok: bool = p.on_ground
	var rel0: float = p.x - mp["x"]
	var drift := 0.0
	for i in 120:
		frames(1)
		drift = maxf(drift, absf((p.x - mp["x"]) - rel0))
		if not p.on_ground:
			on_ok = false
	check("moving platform carries player without 1-frame drift", on_ok and drift <= 2.0, "(drift %.2f on_ground=%s)" % [drift, str(on_ok)])

	# Bug 2: pause/unpause keeps final-boss music for Baron (level 10)
	start(1, 9)
	g = m.game
	p = g.players[0]
	p.invuln = 999
	g.enemies.clear()
	p.x = g.boss.x - 170; p.y = 20; p.vy = 0
	frames(40) # activate boss / story skip context
	# If story was shown (it shouldn't, story_enabled false in tests), force state
	if m.state == "story":
		m.end_story()
		wait_playing()
	frames(10)
	if g.boss.alive:
		g.boss_active = true
		m.synth.play_music("final")
		m.toggle_pause()
		m.toggle_pause()
		check("unpause keeps Baron final music", m.synth.current_music == "final", "(music %s)" % m.synth.current_music)
	else:
		check("unpause keeps Baron final music", false, "boss not active/alive")

	# Bug 3: throw_crate must not leave crate embedded when no free spot exists
	start(1, 0)
	g = m.game
	p = g.players[0]
	p.invuln = 999
	g.enemies.clear()
	# carve a tight pocket surrounded by solids except player spot
	for yy in range(5, 12):
		for xx in range(10, 16):
			m.set_tile(g.level, xx, yy, "#")
	# hollow player cell (11,10) and carrying/throw area blocked
	m.set_tile(g.level, 11, 10, ".")
	m.set_tile(g.level, 11, 9, ".")
	# block destination to the right and all fallback spots around (p.x-1,p.y-6) area by filling
	for yy in range(5, 12):
		for xx in range(10, 16):
			m.set_tile(g.level, xx, yy, "#")
	m.set_tile(g.level, 11, 10, ".")
	p.x = 11 * 16
	p.y = 10 * 16 - p.h
	p.vx = 0; p.vy = 0
	# place a carried crate
	var c = g.crates.filter(func(c): return not c.dead and not c.carried)[0]
	p.carrying = c
	c.carried = true
	p.dir = 1
	m.throw_crate(g, p, false, false)
	var embedded: bool = (not c.dead) and box_in_wall(g.level, c.box())
	check("blocked throw does not embed crate", not embedded, "(dead=%s embedded=%s)" % [str(c.dead), str(embedded)])

	# Bug 4: boss death clears active projectiles
	start(1, 0)
	g = m.game
	p = g.players[0]
	p.invuln = 999
	g.enemies.clear()
	var b = g.boss
	g.boss_active = true
	g.projectiles.append({"x": b.x - 20, "y": b.y, "vx": -100.0, "vy": -50.0, "w": 10, "h": 10, "dead": false})
	b.hp = 1
	b.invuln = 0
	m.damage_boss(g, b, 1, p)
	check("boss death clears projectiles", g.projectiles.is_empty() and not b.alive, "(projectiles=%d alive=%s)" % [g.projectiles.size(), str(b.alive)])

	# Ordinary rocks are unchanged; the robot launches a simultaneous nut fan.
	for level in range(10):
		start(1, level)
		g = m.game
		p = g.players[0]
		b = g.boss
		g.boss_active = true
		b.state = "throw"; b.state_t = 0.0
		if level == 3:
			m.update_boss(g, m.DT)
			check("level 4 never throws even if given a throw state", g.projectiles.is_empty() and b.state == "chase")
			continue
		if level == 2:
			m.update_boss(g, m.DT)
			var fan: Array = g.projectiles.duplicate()
			check("Robot throws three steel nuts on the same step", fan.size() == 3 and fan.all(func(shot): return shot.get("sprite") == "steel_nut") and b.state == "idle")
			var angles: Dictionary = {}
			for shot in fan:
				angles[shot["vy"] / absf(shot["vx"])] = true
			check("Robot nuts fly in three distinct forward directions", angles.size() == 3 and fan.all(func(shot): return signf(shot["vx"]) == b.dir))
			var previous_speed := [166.0, 148.0, 130.0]
			var same_arc := [-112.0, -190.0, -268.0]
			var range_ok: bool = fan.size() == 3
			for i in fan.size():
				range_ok = range_ok and is_equal_approx(absf(fan[i]["vx"]), previous_speed[i] * 1.25) and is_equal_approx(fan[i]["vy"], same_arc[i])
			check("Robot nuts travel 25 percent farther in the same flight time", range_ok)
			var rest: bool = b.state_t >= 1.3
			for j in 25:
				m.update_boss(g, m.DT)
			check("Robot recovers instead of sending delayed shots", rest and b.state == "idle" and g.projectiles.size() == 3)
			m.damage_boss(g, b, b.hp, p)
			check("Robot defeat removes the whole fan and opens the exit", not b.alive and g.projectiles.is_empty() and g.exit != null and not g.exit["locked"])
			continue
		m.update_boss(g, m.DT)
		if level == 5:
			var fan: Array = g.projectiles.duplicate()
			var directions := {}
			var arcs := {}
			for fire in fan:
				directions[signf(fire["vx"])] = true
				arcs[fire["vy"]] = true
			check("Vulcano guardian throws five fireballs together", fan.size() == 5 and fan.all(func(fire): return fire.get("sprite") == "fireball") and directions.size() == 3 and arcs.size() == 3 and b.state == "idle" and is_equal_approx(b.state_t, m.VOLCANO_FIRE_RECOVERY))
			check("Vulcano fires 30 percent faster without changing other action timers", is_equal_approx((0.9 + 1.35) / (m.VOLCANO_FIRE_WINDUP + b.state_t), 1.3) and m.VOLCANO_FIRE_WINDUP >= 0.65)
			m.damage_boss(g, b, b.hp, p)
			check("Vulcano guardian defeat removes its fireballs and opens the exit", not b.alive and g.projectiles.is_empty() and g.exit != null and not g.exit["locked"])
			continue
		if level == 6:
			var volley: Array = g.projectiles.duplicate()
			var angles := {}
			for snow in volley:
				angles[snow["vy"] / absf(snow["vx"])] = true
			check("Yeti releases exactly four white snowballs together", volley.size() == 4 and volley.all(func(snow): return snow.get("sprite") == "snowball") and m.S["snowball"].get_pixel(5, 5).is_equal_approx(Color.WHITE))
			check("Yeti fan takes four different forward trajectories", angles.size() == 4 and volley.all(func(snow): return signf(snow["vx"]) == b.dir))
			for j in 30:
				m.update_boss(g, m.DT)
			check("Yeti recovers without delayed extra shots", b.state == "idle" and g.projectiles.size() == 4)
			g.projectiles.clear()
			p.x = b.x + 100
			b.state = "throw"; b.state_t = m.YETI_SNOW_WINDUP
			m.update_boss(g, m.DT)
			check("Yeti gives a readable snowball windup", b.state == "throw" and b.state_t > 0.7 and g.projectiles.is_empty())
			for j in 48:
				m.update_boss(g, m.DT)
			check("Yeti can throw a mirrored volley to his right", g.projectiles.size() == 4 and g.projectiles.all(func(snow): return snow["vx"] > 0))
			m.damage_boss(g, b, b.hp, p)
			check("Yeti defeat clears all the snowballs", not b.alive and g.projectiles.is_empty())
			continue
		if level == 8:
			check("Scientist starts with seven HP", b.hp == 7 and b.max_hp == 7)
			var fan: Array = g.projectiles.duplicate()
			var left := fan.filter(func(shot): return shot["vx"] < 0.0)
			var right := fan.filter(func(shot): return shot["vx"] > 0.0)
			var green: Color = m.S["lab_orb"].get_pixel(4, 4)
			check("Scientist throws six green orbs in one fan", left.size() == 3 and right.size() == 3 and fan.all(func(shot): return shot.get("sprite") == "lab_orb") and green.g > green.r and green.g > green.b)
			check("Scientist throws faster than his old generic shot", b.state == "idle" and b.state_t < 0.8 and m.LAB_ORB_WINDUP + b.state_t < 1.3 and m.LAB_ORB_WINDUP >= 0.4)
			check("Scientist orbs have three arcs on each side", left.map(func(shot): return shot["vy"]) == [-168.0, -285.0, -345.0] and right.map(func(shot): return shot["vy"]) == [-345.0, -285.0, -168.0])
			m.damage_boss(g, b, b.hp, p)
			check("Scientist still opens the gate and drops a green life gem", not b.alive and g.projectiles.is_empty() and not g.exit["locked"] and g.items.any(func(it): return it.type == "life_gem"))
			continue
		var expected: int = 2 if level == 1 else 1
		var correct_burst: bool = g.projectiles.size() == 1
		var dino_gap: float = b.state_t if level == 1 else 0.0
		for shot_count in range(2, expected + 1):
			for j in 16:
				m.update_boss(g, m.DT)
			correct_burst = correct_burst and g.projectiles.size() == shot_count - 1 and b.state == "throw_followup"
			m.update_boss(g, m.DT)
			correct_burst = correct_burst and g.projectiles.size() == shot_count
		check("level %d throws %d projectile(s) per attack" % [level + 1, expected], correct_burst and b.state == "idle" and b.state_t > 0.75)
		if level == 0:
			var rock: Image = m.S["mole_yellow_rock"]
			var gold: Color = rock.get_pixel(5, 5)
			check("first guardian throws a yellow rock on the original arc",
				g.projectiles.size() == 1 and g.projectiles[0].get("sprite") == "mole_yellow_rock"
				and rock.get_size() == Vector2i(10, 10) and gold.r > 0.85 and gold.g > 0.65 and gold.b < 0.3
				and absf(g.projectiles[0]["vx"]) == 160.0 and g.projectiles[0]["vy"] == -260.0)
		if level == 1:
			var spit: Image = m.S["dino_spit"]
			var green: Color = spit.get_pixel(5, 5)
			var outline := 0
			for yy in spit.get_height():
				for xx in spit.get_width():
					if spit.get_pixel(xx, yy) == Art.C(ItemArt.OUT):
						outline += 1
			check("both Dino shots are bright green with a dark outline, unlike the life diamond", g.projectiles.size() == 2 and g.projectiles.all(func(shot): return shot.get("sprite") == "dino_spit") and green.g > green.r * 1.25 and green.g > green.b * 1.25 and outline >= 8 and spit.get_size() == Vector2i(10, 10) and spit.get_data() != m.S["life_gem"].get_data())
			check("Dino burst keeps its 0.28-second gap and original flight", is_equal_approx(dino_gap, m.BOSS_BURST_GAP) and g.projectiles.all(func(shot): return shot["w"] == 10 and shot["h"] == 10 and absf(shot["vx"]) == 160.0 and shot["vy"] == -260.0))
			g.projectiles.clear()
			b.state = "throw"; b.state_t = 0.0
			m.update_boss(g, m.DT)
			m.damage_boss(g, b, 1, p)
			for j in 20:
				m.update_boss(g, m.DT)
			check("hitting level %d boss interrupts the last shot" % (level + 1), g.projectiles.size() == expected - 1 and b.state == "stunned")
			# Defeat during a fresh burst cancels pending and in-flight shots.
			b.invuln = 0; b.hp = 1
			b.state = "throw"; b.state_t = 0.0
			m.update_boss(g, m.DT)
			m.damage_boss(g, b, 1, p)
			m.update_boss(g, m.DT)
			check("level %d boss defeat removes shots and unlocks the exit" % (level + 1), not b.alive and g.projectiles.is_empty() and g.exit != null and not g.exit["locked"] and (g.gate_tx < 0 or g.gate_open))

	check_score_popups()
	check_stomp_reward()
	check_boss_life_reward()
	boss_gem_crate_checks()
	baron_transform_checks()
	baron_camera_checks()

	# The crow pursues through turns and hops rather than using projectiles.
	start(1, 3)
	g = m.game
	p = g.players[0]
	b = g.boss
	g.boss_active = true
	p.invuln = 99.0
	b.x = 2410.0; b.y = 160.0; b.on_ground = true
	p.x = b.x + 64.0; p.y = 160.0
	m.choose_boss_action(b, p)
	var chase_ok: bool = b.state == "chase" and b.state_t > 1.5
	for j in 7:
		m.update_boss(g, m.DT)
	chase_ok = chase_ok and b.vx >= m.CROW_CHASE_SPEED * 0.9
	p.x = b.x - 58.0
	for j in 15:
		m.update_boss(g, m.DT)
	check("level 4 keeps chasing and reverses after the player passes", chase_ok and b.dir == -1 and b.vx < -25)
	check("Nico can outrun the crow even while carrying a crate", m.CROW_CHASE_SPEED < p.speed * 0.9 and m.CROW_CHASE_ANGRY_SPEED < p.speed * 0.9)
	# Choose every attack over a spread of positions and both health phases.
	var always_chase := true
	for hp in [7, 4]:
		b.hp = hp
		for j in 90:
			p.x = b.x + (j - 45) * 4.0
			m.choose_boss_action(b, p)
			always_chase = always_chase and b.state == "chase"
	check("level 4 uses chase in both health phases, not ordinary attacks", always_chase and b.angry)
	b.x = 2410.0; b.y = 162.0; b.vx = 0.0; b.vy = 0.0; b.on_ground = true
	p.x = b.x + 64.0; p.y = 123.0; p.on_ground = true
	m.update_boss(g, m.DT)
	check("level 4 hops toward a player on a higher rooftop", b.vy < -300.0 and b.state == "chase")
	b.x = 2410.0; b.y = 162.0; b.vx = 0.0; b.vy = 0.0; b.on_ground = true; b.state_t = 0.0
	m.update_boss(g, m.DT)
	check("level 4 allows a brief pause between pursuits", b.state == "idle" and b.state_t >= 0.35 and b.vx == 0)
	m.damage_boss(g, b, 1, p)
	check("level 4 is interruptible with a hit", b.state == "stunned" and b.hp == 3 and g.projectiles.is_empty())

	# Bug 5: respawn (pit fall) resets stale action/movement timers
	start(1, 0)
	g = m.game
	p = g.players[0]
	p.invuln = 0
	p.lives = 2
	g.items = g.items.filter(func(i): return i.type != "spring")
	p.coyote = 0.9
	p.jump_buffer = 0.9
	p.jump_cut = true
	p.crouching = true
	p.hiding = true
	p.throw_anim = 0.5
	p.throw_cd = 0.5
	p.on_ground = true
	p.on_wall = true
	# force a pit fall (non-lethal): hurt_player + place_at_safe_spot path
	p.fell_out = true
	p.safe_x = 64
	p.safe_y = 100
	# run one tick; update_player processes fell_out and respawns in-place
	m.tick()
	var reset_ok: bool = (p.jump_buffer == 0.0 and not p.jump_cut and not p.crouching and not p.hiding and p.throw_anim <= 0.0 and p.throw_cd <= 0.0 and not p.on_wall)
	check("respawn resets stale timers/state", reset_ok and not p.dead and not p.out and p.lives == 1, "(jb=%.2f cut=%s crouch=%s hide=%s throw=%.2f cd=%.2f ow=%s coyote=%.2f og=%s dead=%s out=%s lives=%d)" % [p.jump_buffer, str(p.jump_cut), str(p.crouching), str(p.hiding), p.throw_anim, p.throw_cd, str(p.on_wall), p.coyote, str(p.on_ground), str(p.dead), str(p.out), p.lives])

	# Bug 6: stomping invulnerable boss gives no damage and no bounce
	start(1, 0)
	g = m.game
	p = g.players[0]
	p.invuln = 0
	g.enemies.clear()
	b = g.boss
	g.boss_active = true
	b.hp = 8
	b.invuln = 1.0
	b.state = "idle"
	b.state_t = 99.0
	b.vx = 0
	b.vy = 0
	# force exact stomp overlap: player falling onto boss top while boss invulnerable
	p.x = b.x
	p.y = b.y - 2
	p.vy = 120
	var hp0: int = b.hp
	m.update_boss(g, m.DT)
	check("invulnerable boss stomp gives no damage/bounce", b.hp == hp0 and p.vy != -360.0, "(hp %d->%d vy %.1f)" % [hp0, b.hp, p.vy])

func boss_gate_checks(level_index: int) -> void:
	start(1, level_index)
	var g = m.game
	var p = g.players[0]
	p.invuln = 999
	g.enemies.clear()
	g.boss_active = true
	var gx: int = g.gate_tx * 16
	var label := "level %d boss gate" % (level_index + 1)
	check(label + " exists", g.gate_tx > 0 and m.tile_at(g.level, g.gate_tx, 5) == "!", "(tx %d)" % g.gate_tx)
	var floor_y: int = m.floor_top(g.level, g.gate_tx - 1) * 16
	p.x = gx - 24
	p.y = floor_y - p.h
	p.vx = 0; p.vy = 0
	frames(6)
	down(KEY_RIGHT); frames(90); up(KEY_RIGHT)
	check(label + " blocks the exit until the boss dies", is_equal_approx(p.box().end.x, float(gx)) and g.exit == null, "(x %.1f gate %d)" % [p.x, gx])
	if level_index == 1:
		# The top of the staircase is high enough to jump above the map.
		p.x = 162 * 16 + 7
		p.y = 3 * 16 - p.h - p.by
		p.vx = p.speed
		p.vy = 0
		p.on_ground = true
		down(KEY_RIGHT); down(KEY_Z); frames(45); up(KEY_Z); up(KEY_RIGHT)
		check(label + " blocks jumps above the map", p.box().end.x <= gx)
	var b = g.boss
	while b.alive:
		b.invuln = 0
		m.damage_boss(g, b, 999, p)
		frames(2)
	frames(4)
	check(label + " opens when the boss dies", m.tile_at(g.level, g.gate_tx, 5) == "." and g.gate_open and g.exit != null)
	p.x = gx - 24
	p.y = floor_y - p.h
	p.vx = 0; p.vy = 0
	frames(6)
	down(KEY_RIGHT); frames(45); up(KEY_RIGHT)
	check(label + " lets the player pass after defeating the boss", p.x > gx + 8, "(x %.1f gate %d)" % [p.x, gx])

func key1_box_checks() -> void:
	# Key "1" (and numpad 1) also grab/throw crates, same as X in 1P and G for J1 in 2P.
	start(1, 0)
	var g = m.game
	var p = g.players[0]
	p.invuln = 999
	g.enemies.clear()
	frames(10)
	var c = g.crates.filter(func(c): return not c.dead)[0]
	c.x = p.x + 14; c.y = p.y; c.vy = 0
	frames(10)
	p.dir = 1
	tap(KEY_1)
	check("key 1 picks up crate (1P)", p.carrying != null)
	frames(10)
	tap(KEY_1); frames(3)
	check("key 1 throws crate (1P)", p.carrying == null and c.thrown, "(carrying %s thrown %s)" % [str(p.carrying), str(c.thrown)])
	# the period key does the same grab/throw action
	c.x = p.x + 14; c.y = p.y; c.vx = 0; c.vy = 0; c.thrown = false
	frames(10)
	p.dir = 1
	tap(KEY_PERIOD)
	check("period key picks up crate (1P)", p.carrying != null)
	frames(10)
	tap(KEY_PERIOD); frames(3)
	check("period key throws crate (1P)", p.carrying == null and c.thrown, "(carrying %s thrown %s)" % [str(p.carrying), str(c.thrown)])
	# 2 players: J1 uses 1 too
	start(2, 0)
	g = m.game
	p = g.players[0]
	p.invuln = 999
	g.enemies.clear()
	frames(10)
	c = g.crates.filter(func(c): return not c.dead)[0]
	c.x = p.x + 14; c.y = p.y; c.vy = 0
	frames(10)
	p.dir = 1
	tap(KEY_1)
	check("key 1 picks up crate (2P J1)", p.carrying != null)

func collect_returned_crate_refs() -> Array[WeakRef]:
	start(1)
	var g = m.game
	var p = g.players[0]
	var c = m.Crate.new(p.x + 11.0, p.y - 3.0)
	g.crates = [c]
	m.try_pickup(g, p)
	m.throw_crate(g, p, false, false)
	check("a thrown crate credits its owner", c.owner == p)
	m.try_pickup(g, p)
	check("picking up the same crate clears the throw owner", p.carrying == c and c.owner == null)
	return [weakref(p), weakref(c)]

func audit_regression_checks() -> void:
	var refs := collect_returned_crate_refs()
	m.go_menu()
	check("unloading the level frees the player and the recovered crate", refs[0].get_ref() == null and refs[1].get_ref() == null)

	for explicit_jump in [false, true]:
		start(1)
		var g = m.game
		var p = g.players[0]
		frames(40)
		var c = m.Crate.new(p.x, p.y - 20.0)
		c.carried = true
		p.carrying = c
		p.throw_cd = m.DT * 0.5
		g.crates = [c]
		down(KEY_UP); down(KEY_X)
		if explicit_jump:
			down(KEY_SPACE)
		frames(1)
		up(KEY_UP); up(KEY_X); up(KEY_SPACE)
		check("last cooldown frame throws upward with explicit jump=%s" % explicit_jump,
			c.thrown and c.vy < 0.0 and (p.vy < -100.0) == explicit_jump)

	m.pad_devices[0] = 8
	m.pad_devices[1] = 9
	m.pad_start_prev[0] = true
	down("Pad0Right"); down("Pad0Act"); down("Pad1Left")
	m.on_joy_connection_changed(8, false)
	check("disconnect clears held controls, press edges and Start for that device",
		not m.held(["Pad0Right"]) and not m.pressed(["Pad0Act"]) and not m.pad_start_prev[0] and m.held(["Pad1Left"]))
	m.poll_gamepads()
	check("poll with zero devices clears stale controls for remaining slots", not m.held(["Pad1Left"]))

	start(1)
	var g = m.game
	var boss = g.boss
	var p = g.players[0]
	seed(1)
	m.choose_boss_action(boss, p)
	var expected: String = boss.state
	seed(1)
	g.shake = 1.0
	m.render()
	m.spawn_burst(g, 16, 16, "#ffffff")
	var _cosmetic = m.Item.new(16, 16, "heart")
	m.synth._render([[0, 0, 0.05, "noise", 0.08, 0.0]])
	m.choose_boss_action(boss, p)
	check("render, particles, item animation and audio leave boss RNG unchanged", boss.state == expected)

	for level in [5, 6]:
		var stage = m.load_level(level)
		var player = stage.players[0]
		var mp: Dictionary = stage.platforms.filter(func(platform): return platform["axis"] == "v")[0]
		var top: float = mp["y"]
		stage.platforms = [mp]
		stage.enemies.clear()
		var contacts := []
		for delta in [-0.5, 0.5]:
			mp["y"] = top + delta
			mp["prev_y"] = top
			player.x = mp["x"] + 12.0; player.y = top - player.by - player.bh - 2.0
			player.vy = 300.0
			m.update_player(stage, player, m.read_input(m.CONTROLS_1P), m.DT)
			contacts.append(player.on_ground and is_equal_approx(player.box().end.y, float(mp["y"])))
			for thrown in [false, true]:
				var c = m.Crate.new(mp["x"] + 12.0, top - 17.0)
				c.thrown = thrown
				c.vy = 300.0
				stage.crates = [c]
				m.update_crates(stage, m.DT)
				contacts.append(c.on_ground and not c.thrown and is_equal_approx(c.box().end.y, float(mp["y"])))
			stage.crates.clear()
		check("level %d elevator consistently supports player, resting and thrown crate" % (level + 1), not contacts.has(false), str(contacts))

	var old_path: String = m.save_path
	m.save_path = "user://audit_regression_save.json"
	m.unlocked = 1
	var file := FileAccess.open(m.save_path, FileAccess.WRITE)
	file.store_string('{"unlocked": [], "muted": true}')
	file.close()
	m.load_save()
	check("invalid level does not prevent valid sound setting from loading", m.unlocked == 1 and m.synth.muted)
	file = FileAccess.open(m.save_path, FileAccess.WRITE)
	file.store_string('{"unlocked": 7, "muted": "false"}')
	file.close()
	m.load_save()
	check("valid level is preserved while invalid sound value is ignored", m.unlocked == 7 and m.synth.muted)
	m.unlocked = 5
	m.synth.set_muted(false)
	m.write_save()
	var saved = JSON.parse_string(FileAccess.get_file_as_string(m.save_path))
	check("stale session setting change preserves higher saved progress", saved is Dictionary and saved.get("unlocked") == 7 and saved.get("muted") == false)
	check("the replacement leaves no pending save behind", not Array(DirAccess.get_files_at("user://")).any(func(name): return name.begins_with("audit_regression_save.json.")))
	DirAccess.remove_absolute(m.save_path)
	m.save_path = old_path

	var baked := load(Synth.BAKED_MUSIC_PATH)
	var audio_differences := []
	for track in Synth.EPIC:
		var expected_stream: AudioStreamWAV = m.synth._render_epic(Synth.EPIC[track])
		var actual: AudioStreamWAV = baked.get_meta(track) if baked.has_meta(track) else null
		if actual == null or actual.data != expected_stream.data or actual.loop_begin != expected_stream.loop_begin or actual.loop_end != expected_stream.loop_end:
			audio_differences.append(track)
	check("all mobile tracks match generated PCM and loop points", audio_differences.is_empty(), str(audio_differences))
	check("Crimson track loops after its intro", baked.has_meta("crimson_shift") and baked.get_meta("crimson_shift").loop_begin == roundi(m.BARON_TRANSFORM_TIME * Synth.RATE))

	var expected_ids := ["garden", "alley", "workshop", "rooftops", "sewer", "vulcano", "mountain", "clocktower", "laboratory", "fortress"]
	var catalog_errors := []
	for def in GameData.LEVELS:
		var rows: Array = def.get("map", [])
		var id: String = def.get("id", "")
		var kind: String = def.get("boss", "")
		var rectangular: bool = not rows.is_empty() and not rows[0].is_empty() and rows.all(func(row): return row.length() == rows[0].length())
		if not rectangular or not Story.CHAPTERS.has(id) or not Story.BOSS_TALK.has(kind) or not m.BOSS_SPECS.has(kind):
			catalog_errors.append(id)
		if not Synth.EPIC.has(def.get("music", "")) or def.get("short_name", "").is_empty():
			catalog_errors.append(id + ": music or name")
	check("level IDs preserve progression and each level has map, chapter, guardian and music",
		catalog_errors.is_empty() and GameData.LEVELS.map(func(def): return def["id"]) == expected_ids and Story.CHAPTERS.size() == expected_ids.size(), str(catalog_errors))
