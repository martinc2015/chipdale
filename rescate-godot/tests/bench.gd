# Micro-benchmarks for the drawing pieces:  godot --headless --audio-driver Dummy --path . -s tests/bench.gd
extends SceneTree

func t(name: String, n: int, f: Callable) -> void:
	var t0 := Time.get_ticks_usec()
	for i in n:
		f.call()
	print("BENCH %-26s %.3f ms" % [name, (Time.get_ticks_usec() - t0) / 1000.0 / n])

func _initialize() -> void:
	var fb := Image.create_empty(384, 224, false, Image.FORMAT_RGBA8)
	var opaque := Image.create_empty(384, 224, false, Image.FORMAT_RGBA8)
	opaque.fill(Color(0.5, 0.5, 0.5, 1))
	var clear := Art.new_img(384, 224)
	var vig := FX.vignette("forest")
	t("blit_rect full", 50, func(): fb.blit_rect(opaque, Rect2i(0, 0, 384, 224), Vector2i.ZERO))
	t("blend_rect opaque full", 50, func(): fb.blend_rect(opaque, Rect2i(0, 0, 384, 224), Vector2i.ZERO))
	t("blend_rect transparent", 50, func(): fb.blend_rect(clear, Rect2i(0, 0, 384, 224), Vector2i.ZERO))
	t("blend_rect vignette", 50, func(): fb.blend_rect(vig, Rect2i(0, 0, 384, 224), Vector2i.ZERO))
	for th in ["forest", "city", "factory", "mountain", "fortress"]:
		Backdrop.draw_back(fb, th, 0, 0)
		t("draw_back " + th, 30, func(): Backdrop.draw_back(fb, th, 123, 1.5))
		t("props " + th, 30, func(): Scenery.props(fb, th, -60, 1.5))
		t("draw_front " + th, 30, func(): Backdrop.draw_front(fb, th, 123, 1.5))
		t("ambient " + th, 30, func(): Backdrop.ambient(fb, th, 123, 1.5))
	var tile := Art.new_img(16, 16)
	tile.fill(Color(1, 0, 0, 1))
	t("400 tile blends", 30, func():
		for i in 400:
			fb.blend_rect(tile, Rect2i(0, 0, 16, 16), Vector2i((i * 16) % 384, (i / 24) * 16)))
	t("400 tile blits", 30, func():
		for i in 400:
			fb.blit_rect(tile, Rect2i(0, 0, 16, 16), Vector2i((i * 16) % 384, (i / 24) * 16)))
	quit()
