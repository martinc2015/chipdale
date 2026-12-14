# Full-screen story scenes in an epic retro style: dithered skies, silhouettes, the glowing
# Amber Acorn, lightning, sunrise. Original art drawn with code.
extends RefCounted
class_name StoryArt

const W := 384
const H := 224

static var _grad := {}
static var _grad_size := Vector2i.ZERO
static var _big := {}
static var visual_rng := RandomNumberGenerator.new()

static func R(img: Image, x: float, y: float, w: float, h: float, col: String) -> void:
	Art.R(img, x, y, w, h, col)

static func gradient(img: Image, key: String, cols: Array, stars: int) -> void:
	var width := img.get_width()
	var height := img.get_height()
	if _grad_size != img.get_size():
		_grad_size = img.get_size()
		_grad.clear()
	if not _grad.has(key):
		var g := Art.dithered_gradient(img.get_size(), cols)
		for k in ceili(stars * float(width * height) / (W * H)):
			var sx: int = (k * 7919 + 13) % width
			var sy: int = (k * 104729 + 7) % (height / 2)
			g.set_pixel(sx, sy, Color("#f8f0d0") if k % 3 else Color("#a8b0f0"))
		_grad[key] = g
	img.blit_rect(_grad[key], Rect2i(0, 0, width, height), Vector2i.ZERO)

# scaled copy of a sprite (nearest neighbour), optionally as a flat silhouette
static func big(S: Dictionary, key: String, k: int, silhouette := "") -> Image:
	var ck := "%s@%d%s" % [key, k, silhouette]
	if not _big.has(ck):
		var src: Image = S[key]
		var img := src.duplicate()
		img.resize(src.get_width() * k, src.get_height() * k, Image.INTERPOLATE_NEAREST)
		if silhouette != "":
			var col := Color(silhouette)
			for y in img.get_height():
				for x in img.get_width():
					if img.get_pixel(x, y).a > 0.0:
						img.set_pixel(x, y, col)
		_big[ck] = img
	return _big[ck]

static func put(img: Image, sprite: Image, x: float, y: float) -> void:
	img.blend_rect(sprite, Rect2i(Vector2i.ZERO, sprite.get_size()), Vector2i(int(x), int(y)))

static func hills(img: Image, base: float, amp: float, period: float, phase: float, col: String) -> void:
	var x := 0
	while x < img.get_width():
		var hh := amp * (0.6 + 0.4 * sin((x + phase) / period)) + amp * 0.3 * sin((x + phase) / (period * 0.37))
		R(img, x, base - hh, 4, hh + img.get_height(), col)
		x += 4

# the Amber Acorn with a pulsing glow
static func acorn(img: Image, cx: float, cy: float, t: float, scale := 1.0) -> void:
	var p := 0.5 + 0.5 * sin(t * 3.0)
	for ring in [[34, "#5a2a10"], [26, "#8a4a14"], [19, "#c07818"], [13, "#f0a830"]]:
		var r: float = ring[0] * scale * (0.9 + 0.15 * p)
		Scenery.ell(img, cx, cy, r, r, ring[1])
	Scenery.ball(img, cx, cy + 3 * scale, 7 * scale, 8 * scale, "#f8b830", "#fff0a0", "#c87810")
	Scenery.ball(img, cx, cy - 5 * scale, 8.5 * scale, 4 * scale, "#8a5a2a", "#b8844a", "#5a3414")
	R(img, cx - 1, cy - 12 * scale, 2, 4 * scale, "#5a3414")

static func oak(img: Image, x: float, base: float, col: String, leaf: String) -> void:
	R(img, x - 14, base - 120, 28, 120, col)
	R(img, x - 26, base - 20, 52, 20, col)
	R(img, x - 40, base - 96, 26, 8, col); R(img, x + 14, base - 86, 30, 8, col)
	for b in [[0, -150, 70, 40], [-50, -120, 46, 30], [52, -118, 44, 30], [-20, -175, 46, 26], [28, -170, 40, 24]]:
		Scenery.ell(img, x + b[0], base + b[1], b[2], b[3], leaf)

static func draw_scene(img: Image, scene: String, t: float, S: Dictionary) -> void:
	var width := img.get_width()
	var height := img.get_height()
	var center := width / 2.0
	var right_offset := mini(0, width - W)
	match scene:
		"night", "title":
			var ox := 120.0 if scene == "night" else 44.0
			var bottom_offset := height - H if scene == "title" else 0
			if scene == "title":
				gradient(img, "amber_title", ["#091025", "#131e3a", "#243052", "#3a426a", "#4e4b6d", "#212837"], 76)
				put(img, Backdrop.glow(38, "#bdcedf", 0.17), width - 104, 8)
				hills(img, 153 + bottom_offset, 19, 66, 28, "#2d3856")
				hills(img, 172 + bottom_offset, 24, 46, 70, "#223145")
			else:
				gradient(img, "night", ["#06061a", "#0e1238", "#1a2058", "#2a2a6a", "#3a2a5a", "#1a1030"], 90)
			Scenery.ball(img, width - 66, 46, 22, 22, "#f8f0c8", "#ffffff", "#c8c0a0")
			Scenery.ell(img, width - 74, 40, 4, 3, "#d8d0a8"); Scenery.ell(img, width - 58, 54, 5, 3, "#d8d0a8")
			hills(img, 174 + bottom_offset, 25, 52, t * 2, "#152739" if scene == "title" else "#161a3c")
			oak(img, ox, 196 + bottom_offset, "#0a0c20", "#0c1028")
			hills(img, 200 + bottom_offset, 14, 30, 40, "#080f19" if scene == "title" else "#080a18")
			if scene == "title":
				put(img, Backdrop.glow(31, "#ffad48", 0.24), ox - 31, bottom_offset - 1)
				for k in ceili(width / 27.0):
					var gx := float(k * 27 + (k * 23) % 13)
					var gy := height - 18.0 - (k * 5) % 9
					R(img, gx - 2, gy + 1, 5, 1, "#263f3c")
					R(img, gx, gy - 2, 1, 3, "#30534a")
					R(img, gx - 1, gy - 3, 2, 1, "#597361")
			acorn(img, ox, 30 + bottom_offset, t, 1.0 if scene == "night" else 0.8)
			for k in ceili(12.0 * width / W):
				var fx := fmod(k * 53.0 + t * (8 + k), width)
				var fy := 140 + bottom_offset + sin(t * 2 + k) * 20 + k * 3
				if int(t * 4 + k) % 3 != 0:
					R(img, fx, fy, 2, 2, "#f8e070")
		"storm":
			var flash := fmod(t, 2.6) < 0.07 or (fmod(t, 2.6) > 0.16 and fmod(t, 2.6) < 0.2)
			gradient(img, "storm", ["#0e0206", "#2a060c", "#5a1014", "#82200e", "#4a0c0a", "#140406"], 0)
			if flash:
				R(img, 0, 0, width, height, "#e8d8f0")
				var x := 90.0
				var y := 0.0
				while y < 120:
					var nx := x + visual_rng.randf_range(-12, 12)
					R(img, minf(x, nx), y, absf(nx - x) + 2, 12, "#ffffff")
					x = nx; y += 12
			# rain
			for k in 60:
				var rx := fmod(k * 37.0 + t * 260.0, width + 40) - 20
				var ry := fmod(k * 71.0 + t * 420.0, height)
				R(img, rx, ry, 1, 6, "#c86068" if not flash else "#8a7a90")
			hills(img, 190, 24, 40, 0, "#1a0408" if not flash else "#3a2a40")
			# the cliff and the Baron holding the acorn, as a silhouette
			var cl := "#0a0204" if not flash else "#2a1a30"
			R(img, 220 + right_offset, 150, width - 220 - right_offset, height - 150, cl)
			R(img, 240 + right_offset, 138, 140, 14, cl); R(img, 262 + right_offset, 128, 100, 12, cl)
			put(img, big(S, "bb_baron1", 2, "#050102" if not flash else "#1a0a20"), 266 + right_offset, 48)
			acorn(img, 344 + right_offset, 64, t * 2.0, 0.7)
		"dawn":
			gradient(img, "dawn", ["#24184a", "#5a2a5e", "#b0444c", "#ec7c44", "#f8b85a", "#f8e098"], 25)
			Scenery.ell(img, 280 + right_offset, 176, 46, 46, "#f8e8a0")
			Scenery.ell(img, 280 + right_offset, 176, 40, 40, "#fff8d0")
			hills(img, 172, 26, 45, 10, "#7a3a4e")
			hills(img, 188, 18, 30, 80, "#4a2440")
			R(img, 0, 170, width, height - 170, "#2a1430")
			Scenery.ell(img, 110, 190, 140, 40, "#1e1028")
			# the heroes on the hill, scarves in the wind
			var f := int(t * 3) % 2
			put(img, big(S, "hero2_idle%s_r" % ("2" if f else ""), 3), 44, 82)
			put(img, big(S, "hero_idle%s_r" % ("" if f else "2"), 3), 110, 82)
		"throne":
			gradient(img, "throne", ["#120818", "#22102c", "#3a1840", "#5a2448", "#3a1430", "#140810"], 20)
			for cx in [40, 120, 264, 344]:
				Scenery.slab(img, cx * minf(1, float(width) / W) - 12, 40, 24, 160, "#4a3e5a", "#6a5a7e", "#2a2236")
			R(img, 0, 154, width, height - 154, "#2a2236"); R(img, 0, 154, width, 2, "#6a5a7e")
			var shake := sin(t * 40) * 2.0 if fmod(t, 1.5) < 0.4 else 0.0
			put(img, big(S, "bb_baron2l", 2), 220 + right_offset + shake, 76)
			acorn(img, 140 + right_offset / 2.0, 108 + sin(t * 2) * 4, t, 0.8)
		"ending":
			gradient(img, "ending", ["#3c78e0", "#5ca0f8", "#8cc8ff", "#f8e0a0", "#f8c070", "#f8a860"], 0)
			for k in 10:
				var a := k * TAU / 10.0 + t * 0.1
				var ex := center + cos(a) * 300
				var ey := 40 + sin(a) * 300
				for s in 18:
					var u := s / 18.0
					R(img, lerpf(center, ex, u), lerpf(40, ey, u), 3, 3, "#fff4c0")
			hills(img, 178, 26, 48, 0, "#5aa84a")
			oak(img, center, 200, "#6a4424", "#3e9a3a")
			Scenery.ell(img, 160, 40, 30, 16, "#58bc48"); Scenery.ell(img, 226, 46, 26, 14, "#58bc48")
			acorn(img, center, 34, t, 1.1)
			hills(img, 206, 14, 26, 50, "#3a8a3a")
			R(img, 0, 152, width, height - 152, "#2e7a30"); R(img, 0, 152, width, 2, "#7ad86a")
			var f2 := int(t * 6) % 4 + 1
			var run := fmod(t * 40, width + 120) - 90
			put(img, big(S, "hero_run%d_r" % f2, 2), run + 40, 106)
			put(img, big(S, "hero2_run%d_r" % f2, 2), run, 106)
