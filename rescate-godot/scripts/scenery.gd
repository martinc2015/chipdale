# Scenery: per-theme tiles, dithered skies and giant everyday objects with outlines and shading.
# Everything is original pixel art drawn with code. Heavy pieces (skies) are cached as Images.
extends RefCounted
class_name Scenery

const W := 384
const H := 224
const OUT := "#1c1424"


static func R(img: Image, x: float, y: float, w: float, h: float, col: String) -> void:
	Art.R(img, x, y, w, h, col)

# ------------------------------------------------------------------ shapes
# filled ellipse drawn as horizontal spans
static func ell(img: Image, cx: float, cy: float, rx: float, ry: float, col: String) -> void:
	var y := -ry
	while y <= ry:
		var w: float = rx * sqrt(maxf(0.0, 1.0 - (y * y) / (ry * ry)))
		R(img, cx - w, cy + y, w * 2.0, 1, col)
		y += 1.0

# outlined ellipse with a light top-left and dark bottom-right
static func ball(img: Image, cx: float, cy: float, rx: float, ry: float, base: String, light: String, dark: String) -> void:
	ell(img, cx, cy, rx + 1, ry + 1, OUT)
	ell(img, cx, cy, rx, ry, dark)
	ell(img, cx - rx * 0.12, cy - ry * 0.12, rx * 0.86, ry * 0.86, base)
	ell(img, cx - rx * 0.35, cy - ry * 0.4, rx * 0.35, ry * 0.25, light)

# outlined block with a light left edge and dark right edge
static func slab(img: Image, x: float, y: float, w: float, h: float, base: String, light: String, dark: String) -> void:
	R(img, x - 1, y - 1, w + 2, h + 2, OUT)
	R(img, x, y, w, h, base)
	R(img, x, y, minf(3, w), h, light)
	R(img, x + w - minf(4, w), y, minf(4, w), h, dark)

# ------------------------------------------------------------------ skies
static func _make_sky(theme: String, height := H) -> Image:
	var cols: Array
	match theme:
		"forest": cols = ["#244f9e", "#3675ba", "#519dce", "#7ec3dc", "#b1e1e6", "#dcf4f0"]
		"city": cols = ["#121937", "#243058", "#3a4578", "#646797", "#9b81a5", "#d0a5ae"]
		"rooftops": cols = ["#24254d", "#4b3c70", "#815681", "#bc7487", "#e49a90", "#f4ba94"]
		"sewer": cols = ["#122332", "#182d3b", "#243d48", "#315057", "#3e5d5e"]
		"lab": cols = ["#12172a", "#1d1c37", "#292345", "#343052", "#3c425f", "#2d5b65"]
		"factory": cols = ["#252c3b", "#394657", "#556070", "#79737a", "#9e887d", "#c2a180"]
		"mountain": cols = ["#2c52a0", "#476eba", "#6c96d7", "#a1c7f2", "#d2e9fb", "#f4fbff"]
		"clocktower": cols = ["#141d2d", "#1b2f42", "#29454c", "#3d5651", "#586855", "#7d6748"]
		"volcano": cols = ["#1d1028", "#3b1a35", "#69273e", "#a43c3b", "#de653d", "#ffaf61"]
		_: cols = ["#170c25", "#27143a", "#48224f", "#673252", "#87405c", "#b7604a"]
	var img := Art.dithered_gradient(Vector2i(W, height), cols)
	if theme == "sewer":
		# Subtle overhead masonry continues behind the vaults in tall phone views.
		for y in range(0, height, 13):
			R(img, 0, y, W, 1, "#1b303b")
			for x in range((y / 13) % 2 * 19, W, 38):
				R(img, x, y + 1, 1, 12, "#1d343e")
	# stars for night skies
	if theme == "city" or theme == "fortress":
		for k in 70:
			var sx := Art.spatial_hash(k, 1, 7) * W / 1000
			var sy := Art.spatial_hash(k, 2, 7) * (height / 2) / 1000
			img.set_pixel(sx, sy, Color("#f8f0d0") if k % 3 else Color("#a8b0e0"))
	return img

# ------------------------------------------------------------------ tiles
# Each theme gets: top (walkable surface), fill (under the surface), brick ("=" blocks), platform.
static func build_tiles(T: Dictionary) -> void:
	for th in ["forest", "city", "factory", "mountain", "fortress", "volcano", "clocktower"]:
		T[th + "_top"] = _tile(th, "top")
		T[th + "_fill"] = _tile(th, "fill")
		T[th + "_brick"] = _tile(th, "brick")
		T[th + "_plat"] = _plat(th)
	for kind in ["top", "fill", "brick"]:
		T["lab_" + kind] = LabArt.tile(kind)
	T["lab_plat"] = LabArt.platform()

static func _noise_fill(g: Image, a: String, b: String, s: int, amount: int) -> void:
	for y in 16:
		for x in 16:
			if Art.spatial_hash(x, y, s) < amount:
				g.set_pixel(x, y, Color(b))
			else:
				g.set_pixel(x, y, Color(a))

static func _tile(th: String, kind: String) -> Image:
	var g := Art.new_img(16, 16)
	match th:
		"clocktower":
			_bricks(g, "#354653", "#405763", "#202e3c", "#526979", 0)
			if kind == "top":
				R(g, 0, 0, 16, 3, "#bb884b")
				R(g, 0, 0, 16, 1, "#efc17c")
				R(g, 1, 1, 1, 2, "#745639"); R(g, 14, 1, 1, 2, "#745639")
		"volcano":
			_noise_fill(g, "#302934", "#211d2b", 41, 460)
			R(g, 2, 10, 7, 1, "#5a4350"); R(g, 10, 5, 4, 1, "#60414a")
			if kind == "top":
				R(g, 0, 0, 16, 3, "#8a352c")
				R(g, 0, 0, 16, 1, "#ff9a42")
				R(g, 3, 3, 2, 3, "#d04c2e")
				R(g, 11, 3, 1, 5, "#e06432")
			elif kind == "brick":
				R(g, 0, 0, 16, 2, "#e86231")
				R(g, 1, 2, 2, 10, "#9c332d")
		"forest":
			if kind == "brick":
				_stone_blocks(g, "#7a8a70", "#a0b090", "#4e5a48", "#5aa040")
			else:
				_noise_fill(g, "#7a4a24", "#664020", 3, 380)
				for p in [[2, 9], [11, 6], [6, 13]]:
					R(g, p[0], p[1], 3, 2, "#9a9488"); R(g, p[0], p[1], 2, 1, "#c8c0b0"); R(g, p[0], p[1] + 2, 3, 1, "#4a2c14")
				for p in [[8, 10], [13, 12], [1, 14], [4, 6]]:
					g.set_pixel(p[0], p[1], Color("#a06a38"))
				if kind == "top":
					R(g, 0, 0, 16, 5, "#58bc48")
					R(g, 0, 5, 16, 1, "#2e8a30"); R(g, 0, 6, 16, 1, "#3e2410")
					for x in 16:
						var hh := Art.spatial_hash(x, 0, 11) % 3
						R(g, x, 3 + hh, 1, 2, "#3a9a3a")
						if x % 3 == 0:
							g.set_pixel(x, 0, Color("#a0e880"))
					R(g, 5, 7, 1, 4, "#4a2c14"); R(g, 6, 10, 2, 1, "#4a2c14")
		"city":
			if kind == "top":
				R(g, 0, 0, 16, 16, "#9a3c2c")
				_bricks(g, "#b04a36", "#8a3426", "#5a2018", "#d07058", 5)
				R(g, 0, 0, 16, 5, "#a8a8b4"); R(g, 0, 0, 16, 1, "#e0e0e8"); R(g, 0, 4, 16, 1, "#5a5a68")
				R(g, 7, 1, 1, 3, "#7a7a88"); R(g, 15, 1, 1, 3, "#7a7a88")
			elif kind == "fill":
				_bricks(g, "#b04a36", "#8a3426", "#5a2018", "#d07058", 0)
			else:
				_bricks(g, "#8a8a98", "#6a6a78", "#3a3a48", "#b0b0c0", 0)
		"factory":
			R(g, 0, 0, 16, 16, "#56606c")
			R(g, 0, 0, 16, 1, "#8a96a4"); R(g, 0, 0, 1, 16, "#7a8694"); R(g, 15, 0, 1, 16, "#2e343c"); R(g, 0, 15, 16, 1, "#2e343c")
			for p in [[2, 2], [13, 2], [2, 13], [13, 13]]:
				R(g, p[0], p[1], 2, 2, "#9aa6b4"); g.set_pixel(p[0] + 1, p[1] + 1, Color("#2e343c"))
			if kind == "top":
				for x in 16:
					var stripe := ((x + 0) / 3) % 2 == 0
					R(g, x, 0, 1, 4, "#f0c020" if stripe else "#202024")
				R(g, 0, 4, 16, 1, "#2e343c")
			elif kind == "fill":
				R(g, 4, 6, 8, 1, "#3e4650"); R(g, 4, 9, 8, 1, "#3e4650")
			else:
				R(g, 3, 3, 10, 10, "#6a7682"); R(g, 3, 3, 10, 1, "#9aa6b4")
				for i in 10:
					g.set_pixel(3 + i, 3 + i, Color("#3e4650")); g.set_pixel(12 - i, 3 + i, Color("#3e4650"))
		"mountain":
			if kind == "brick":
				R(g, 0, 0, 16, 16, "#a8dcf0"); R(g, 0, 0, 16, 1, "#f0ffff"); R(g, 0, 0, 1, 16, "#e0f8ff")
				R(g, 15, 0, 1, 16, "#6aa8c8"); R(g, 0, 15, 16, 1, "#6aa8c8")
				R(g, 3, 3, 4, 1, "#f0ffff"); R(g, 4, 4, 2, 4, "#d0f0ff"); R(g, 10, 9, 3, 1, "#f0ffff")
			else:
				_noise_fill(g, "#6a7a90", "#58667c", 5, 400)
				for p in [[3, 8, 5], [9, 11, 4], [1, 13, 3]]:
					R(g, p[0], p[1], p[2], 1, "#3e4a5c"); R(g, p[0], p[1] - 1, p[2], 1, "#8a9ab0")
				if kind == "top":
					R(g, 0, 0, 16, 5, "#f4fbff"); R(g, 0, 0, 16, 1, "#ffffff"); R(g, 0, 5, 16, 1, "#b8d4ec")
					for x in [2, 7, 12]:
						R(g, x, 6, 2, 2, "#d8ecff"); g.set_pixel(x, 8, Color("#d8ecff"))
		_:
			if kind == "brick":
				_bricks(g, "#7a2a34", "#5e1e28", "#2a0c14", "#a04450", 0)
			else:
				_stone_blocks(g, "#5a4a64", "#7a6a86", "#2e2438", "")
				if kind == "top":
					R(g, 0, 0, 16, 3, "#7a6a86"); R(g, 0, 0, 16, 1, "#a898b4"); R(g, 0, 3, 16, 1, "#2e2438")
					for x in [1, 9]:
						R(g, x, 4, 3, 2, "#4a7a3a")
	return g

static func _bricks(g: Image, a: String, b: String, mortar: String, hi: String, y0: int) -> void:
	R(g, 0, y0, 16, 16 - y0, mortar)
	var row := 0
	var y := y0
	while y < 16:
		var off := 0 if row % 2 == 0 else 4
		var x := -off
		while x < 16:
			var col := a if Art.spatial_hash(x + 20, y, 3) < 600 else b
			R(g, maxf(0, x), y, minf(7, 16 - maxf(0, x)) if x >= 0 else 7 + x, minf(3, 16 - y), col)
			if x >= 0:
				R(g, x, y, minf(3, 16 - x), 1, hi)
			x += 8
		y += 4
		row += 1

static func _stone_blocks(g: Image, base: String, light: String, dark: String, moss: String) -> void:
	R(g, 0, 0, 16, 16, dark)
	R(g, 0, 0, 9, 7, base); R(g, 10, 0, 6, 7, base); R(g, 0, 8, 4, 8, base); R(g, 5, 8, 11, 8, base)
	R(g, 0, 0, 9, 1, light); R(g, 10, 0, 6, 1, light); R(g, 0, 8, 4, 1, light); R(g, 5, 8, 11, 1, light)
	if moss != "":
		R(g, 1, 0, 4, 2, moss); R(g, 11, 8, 3, 2, moss)

static func _plat(th: String) -> Image:
	var g := Art.new_img(16, 16)
	match th:
		"clocktower":
			R(g, 0, 4, 16, 7, "#785439")
			R(g, 0, 4, 16, 2, "#d7a05e")
			R(g, 0, 10, 16, 1, "#332c3a")
			R(g, 2, 7, 2, 2, "#bd8753"); R(g, 12, 7, 2, 2, "#bd8753")
		"volcano":
			R(g, 0, 4, 16, 7, "#4d3540")
			R(g, 0, 4, 16, 2, "#d66737")
			R(g, 0, 10, 16, 1, "#201922")
			R(g, 4, 6, 2, 2, "#ffb459")
		"forest":
			# a cut branch
			R(g, 0, 4, 16, 8, "#8a5a30"); R(g, 0, 4, 16, 2, "#b07a44"); R(g, 0, 11, 16, 1, "#4a2c14")
			R(g, 0, 6, 16, 1, "#6e4424"); R(g, 3, 8, 6, 1, "#6e4424"); R(g, 10, 9, 4, 1, "#6e4424")
			R(g, 5, 3, 3, 1, "#58bc48"); R(g, 6, 2, 1, 1, "#58bc48")
		"city":
			# red steel girder
			R(g, 0, 4, 16, 2, "#e04838"); R(g, 0, 10, 16, 2, "#a02818"); R(g, 0, 6, 16, 4, "#b83424")
			R(g, 0, 4, 16, 1, "#ff8a70"); R(g, 0, 11, 16, 1, "#501008")
			for x in [2, 13]:
				R(g, x, 7, 2, 2, "#ffc0a0")
			for x in [5, 9]:
				R(g, x, 6, 1, 4, "#801c10")
		"factory":
			# metal grate
			R(g, 0, 4, 16, 8, "#3a424c"); R(g, 0, 4, 16, 1, "#a8b4c0"); R(g, 0, 11, 16, 1, "#1e2228")
			for x in range(1, 16, 3):
				R(g, x, 5, 2, 6, "#7a8694")
		"mountain":
			# plank with snow on top
			R(g, 0, 5, 16, 7, "#9a6a3a"); R(g, 0, 11, 16, 1, "#4a2c14"); R(g, 0, 8, 16, 1, "#7a4a24")
			R(g, 0, 3, 16, 3, "#f4fbff"); R(g, 0, 3, 16, 1, "#ffffff")
			R(g, 3, 6, 2, 2, "#d8ecff"); R(g, 11, 6, 1, 3, "#d8ecff")
		_:
			# stone ledge
			R(g, 0, 4, 16, 8, "#6a5a76"); R(g, 0, 4, 16, 1, "#a898b4"); R(g, 0, 11, 16, 1, "#2a2034")
			R(g, 7, 5, 1, 6, "#3e3048"); R(g, 2, 7, 3, 1, "#8a7a96")
	return g

# ------------------------------------------------------------------ giant props
# Everyday objects at mouse scale, drawn with outlines and shading. off scrolls them (parallax).
# 0: draw everything, 1: only the still parts (cached), 2: only the moving parts (every frame)
static var _pass := 0
static var _prop_cache := {}
static var _gear_cache := {}

# Where each giant prop sits for a scroll offset: [[x, variant], ...].
# Each prop keeps its own variant and slides continuously; it only wraps
# around (x = 640 -> -320) while it is fully off-screen.
static func prop_slots(off: float) -> Array:
	var span := 320.0
	var out := []
	for i in 3:
		out.append([floor(fposmod(i * span + off + span, span * 3)) - span, i])
	return out

static func props(img: Image, theme: String, off: float, t: float) -> void:
	if theme in ["rooftops", "sewer"]:
		return # These backgrounds already include their own foreground silhouette.
	var bottom_offset := img.get_height() - H
	var base := img.get_height() - 16.0
	for slot in prop_slots(off):
		var x: float = slot[0]
		var v: int = slot[1]
		var pc: Array = _prop_static(theme, v)
		if not pc.is_empty():
			var spr: Image = pc[0]
			var px: float = x + pc[1]
			if px < img.get_width() and px + spr.get_width() > 0:
				img.blend_rect(spr, Rect2i(Vector2i.ZERO, spr.get_size()), Vector2i(int(px), int(pc[2]) + bottom_offset))
		if x > -300 and x < img.get_width():
			_pass = 2
			_draw_prop(img, theme, v, x, base, t)
			_pass = 0

static func _draw_prop(img: Image, theme: String, v: int, x: float, base: float, t: float) -> void:
	match theme:
		"lab": pass # indoor scenery is in the Laboratory parallax layers
		"volcano": _volcano_prop(img, v, x, base, t)
		"clocktower": pass # Gears and dials are rendered inside the tower backdrop.
		"forest": _forest_prop(img, v, x, base, t)
		"city": _city_prop(img, v, x, base, t)
		"factory": _factory_prop(img, v, x, base, t)
		"mountain": _mountain_prop(img, v, x, base, t)
		_: _fortress_prop(img, v, x, base, t)

# [image cropped to its pixels, x offset from the prop origin, y]
static func _prop_static(theme: String, v: int) -> Array:
	var key := "%s|%d" % [theme, v]
	if _prop_cache.has(key):
		return _prop_cache[key]
	var tmp := Art.new_img(W + 400, H)
	_pass = 1
	_draw_prop(tmp, theme, v, 200.0, H - 16.0, 0.0)
	_pass = 0
	var used := tmp.get_used_rect()
	var out := []
	if used.size.x > 0:
		out = [tmp.get_region(used), used.position.x - 200, used.position.y]
	_prop_cache[key] = out
	return out

static func _volcano_prop(img: Image, v: int, x: float, base: float, t: float) -> void:
	if _pass == 1:
		var cx := x + 80 + v * 18
		for k in 7:
			var w := 76 - k * 10
			R(img, cx - w / 2.0, base - k * 16, w, 18, "#231a28" if k % 2 else "#30202e")
		R(img, cx - 27, base - 108, 54, 4, "#a13d2d")
		R(img, cx - 21, base - 108, 42, 2, "#ff8a36")
		for k in 3:
			R(img, cx - 22 + k * 17, base - 100 + k * 6, 3, 30, "#a6422c")
	elif _pass == 2:
		for k in 6:
			var px := x + 35 + k * 23
			var py := base - 65 - fposmod(t * (9 + k) + k * 19, 90.0)
			R(img, px, py, 2, 2, "#ffbd61" if k % 2 else "#ef7040")

static func _forest_prop(img: Image, v: int, x: float, base: float, t: float) -> void:
	if _pass == 2:
		return
	if v == 0:
		# giant daisy with leaves, swaying a little
		var sway := sin(t * 0.8) * 2.0
		slab(img, x + 58, base - 150, 6, 150, "#3a9a3a", "#6ad06a", "#257a2a")
		ball(img, x + 40, base - 70, 18, 6, "#3a9a3a", "#7ae07a", "#257a2a")
		ball(img, x + 82, base - 100, 16, 5, "#3a9a3a", "#7ae07a", "#257a2a")
		var cx := x + 61 + sway
		var cy := base - 170.0
		for k in 10:
			var a := k * TAU / 10.0
			ball(img, cx + cos(a) * 20, cy + sin(a) * 20, 9, 9, "#f8f8f8", "#ffffff", "#c8d0e0")
		ball(img, cx, cy, 13, 13, "#f8c030", "#ffe890", "#d08810")
	elif v == 1:
		# terracotta flowerpot with sprouts
		for s in [[40, 50], [70, 70], [100, 44]]:
			slab(img, x + s[0], base - 96 - s[1], 5, s[1], "#3a9a3a", "#6ad06a", "#257a2a")
			ball(img, x + s[0] + 2, base - 96 - s[1], 9, 5, "#58bc48", "#9ae880", "#2e8a30")
		slab(img, x + 22, base - 84, 104, 84, "#c05a2a", "#e08850", "#8a3818")
		R(img, x + 30, base - 76, 6, 70, "#d87040")
		slab(img, x + 12, base - 100, 124, 16, "#d0683a", "#f0a070", "#9a4020")
		R(img, x + 14, base - 98, 120, 2, "#f8b088")
	else:
		# red mushroom and tall grass blades
		slab(img, x + 52, base - 70, 26, 70, "#f0e8d8", "#ffffff", "#c8b8a0")
		ball(img, x + 65, base - 82, 44, 26, "#d83a30", "#ff8a70", "#9a2018")
		for s in [[45, 95, 7], [70, 100, 9], [88, 90, 6], [58, 88, 4]]:
			ball(img, x + s[0], base - s[1], s[2], s[2] * 0.7, "#ffffff", "#ffffff", "#e0d8d0")
		for k in 6:
			var hh := 70.0 + (k * 31) % 50
			slab(img, x + 120 + k * 9, base - hh, 4, hh, "#3a9a3a" if k % 2 else "#2e8a30", "#6ad06a", "#1f6a2a")

static func _city_prop(img: Image, v: int, x: float, base: float, t: float) -> void:
	if _pass == 2:
		return
	if v == 0:
		# soda can
		slab(img, x + 20, base - 140, 76, 140, "#d83a30", "#ff7a68", "#982018")
		slab(img, x + 22, base - 150, 72, 10, "#c8c8d4", "#f0f0f8", "#8a8a98")
		R(img, x + 20, base - 94, 76, 26, "#f8f8f8"); R(img, x + 20, base - 94, 3, 26, "#ffffff"); R(img, x + 92, base - 94, 4, 26, "#c8c8d0")
		R(img, x + 30, base - 86, 56, 10, "#2858b8"); R(img, x + 40, base - 84, 36, 2, "#78a8f8")
		R(img, x + 54, base - 156, 14, 6, OUT); R(img, x + 56, base - 155, 10, 4, "#b8b8c4")
		R(img, x + 30, base - 130, 4, 30, "#ffb0a0")
	elif v == 1:
		# matchbox with matches
		for k in 3:
			slab(img, x + 96 + k * 8, base - 120 + k * 6, 4, 70, "#f0d8a0", "#fff0c8", "#c8a868")
			ball(img, x + 98 + k * 8, base - 122 + k * 6, 4, 6, "#c83020", "#f87058", "#801808")
		slab(img, x + 4, base - 64, 140, 64, "#f0c030", "#f8e078", "#b88810")
		slab(img, x + 14, base - 52, 120, 40, "#d83a30", "#f87058", "#9a2018")
		ball(img, x + 74, base - 32, 14, 12, "#f8f8f8", "#ffffff", "#c8c8d0")
		ball(img, x + 74, base - 36, 6, 7, "#f8a030", "#f8e070", "#c86010")
	else:
		# pencil standing up and a paper clip
		slab(img, x + 100, base - 186, 18, 186, "#f8c030", "#f8e078", "#c89010")
		R(img, x + 106, base - 186, 2, 186, "#e0a818")
		slab(img, x + 100, base - 198, 18, 12, "#b8b8c8", "#e0e0e8", "#808090")
		slab(img, x + 100, base - 214, 18, 16, "#f0a0a8", "#ffd0d8", "#c07078")
		R(img, x + 10, base - 22, 64, 3, OUT); R(img, x + 10, base - 6, 64, 3, OUT)
		R(img, x + 10, base - 22, 3, 19, OUT); R(img, x + 72, base - 22, 3, 19, OUT)
		R(img, x + 11, base - 21, 62, 1, "#d0d8e8"); R(img, x + 11, base - 5, 62, 1, "#d0d8e8")
		R(img, x + 18, base - 16, 46, 3, OUT); R(img, x + 18, base - 15, 46, 1, "#d0d8e8")

static func _factory_prop(img: Image, v: int, x: float, base: float, t: float) -> void:
	if v == 0:
		big_gear(img, x + 80, base - 100, 58, "#6a7480", "#9aa6b4", "#46505a", t * 0.4)
		big_gear(img, x + 150, base - 40, 30, "#8a6a50", "#b89070", "#5a4030", -t * 0.75)
	elif v == 1:
		if _pass == 2:
			return
		# giant screw standing up
		slab(img, x + 40, base - 150, 26, 150, "#9aa6b4", "#d0dae4", "#5a6470")
		var yy := base - 146
		while yy < base:
			R(img, x + 39, yy, 28, 2, "#46505a"); R(img, x + 40, yy + 2, 26, 1, "#c0cad4")
			yy += 9
		slab(img, x + 24, base - 170, 58, 20, "#a8b4c0", "#e0e8f0", "#6a7480")
		R(img, x + 50, base - 168, 6, 16, "#46505a")
		# pipe with valve
		slab(img, x + 100, base - 60, 120, 18, "#5a8a6a", "#8ac09a", "#3a6a4a")
		slab(img, x + 150, base - 70, 16, 38, "#4a7a5a", "#7ab08a", "#2a5a3a")
		ball(img, x + 158, base - 80, 12, 4, "#d83a30", "#ff8a70", "#982018")
	else:
		if _pass != 2:
			# battery
			slab(img, x + 30, base - 110, 60, 110, "#2a2c34", "#4a4c58", "#16161c")
			R(img, x + 30, base - 110, 60, 36, "#e8a818"); R(img, x + 30, base - 110, 3, 36, "#f8d060"); R(img, x + 86, base - 110, 4, 36, "#b07808")
			slab(img, x + 50, base - 120, 20, 10, "#c8c8d4", "#f0f0f8", "#8a8a98")
			R(img, x + 54, base - 60, 12, 3, "#f8f8f8"); R(img, x + 58, base - 64, 3, 11, "#f8f8f8")
		big_gear(img, x + 140, base - 70, 34, "#6a7480", "#9aa6b4", "#46505a", -t * 0.6)

static func _mountain_prop(img: Image, v: int, x: float, base: float, t: float) -> void:
	if _pass == 2:
		return
	if v == 0:
		# spool of thread
		slab(img, x + 30, base - 20, 90, 20, "#b07a44", "#d8a068", "#7a4a24")
		slab(img, x + 30, base - 150, 90, 16, "#b07a44", "#d8a068", "#7a4a24")
		slab(img, x + 40, base - 134, 70, 114, "#3a78c8", "#78b0f0", "#2a5898")
		var yy := base - 130
		while yy < base - 22:
			R(img, x + 40, yy, 70, 1, "#2a5898")
			yy += 5
	elif v == 1:
		# wool beanie with a pompom
		ball(img, x + 75, base - 34, 62, 70, "#d83a30", "#ff7a68", "#982018")
		var k := 0
		while k < 6:
			R(img, x + 26 + k * 18, base - 96, 8, 60, "#b82a22")
			k += 1
		slab(img, x + 12, base - 40, 126, 40, "#f4f4f8", "#ffffff", "#c0c8d8")
		k = 0
		while k < 126:
			R(img, x + 14 + k, base - 38, 2, 36, "#d8dce8")
			k += 8
		ball(img, x + 75, base - 108, 18, 16, "#f4f4f8", "#ffffff", "#c0c8d8")
	else:
		# thermos and a pine cone
		slab(img, x + 30, base - 130, 50, 130, "#2a8a58", "#5ac088", "#1a5a38")
		slab(img, x + 26, base - 150, 58, 20, "#c8c8d4", "#f0f0f8", "#8a8a98")
		R(img, x + 30, base - 90, 50, 8, "#f4fbff")
		for row in 5:
			for c in 4 - absi(row - 2):
				ball(img, x + 130 + (c - (4 - absi(row - 2)) / 2.0) * 14, base - 20 - row * 14, 7, 6, "#9a6a3a", "#c89058", "#6a4020")

static func _fortress_prop(img: Image, v: int, x: float, base: float, t: float) -> void:
	if _pass == 2 and v != 1:
		return
	if v == 0:
		# The Baron's banner and stonework read as castle scenery, not a bookshelf.
		slab(img, x + 9, base - 103, 142, 103, "#33283f", "#53435e", "#221d31")
		for y in range(12, 101, 12):
			R(img, x + 10, base - y, 139, 1, "#211a30")
			for k in range(14, 137, 25):
				R(img, x + k + (6 if y % 24 else 0), base - y, 1, 10, "#302538")
		for k in 4:
			slab(img, x + 8 + k * 37, base - 122, 24, 24, "#45354e", "#675270", "#291f35")
		R(img, x + 40, base - 109, 76, 4, "#927255")
		R(img, x + 39, base - 110, 78, 1, "#c29666")
		for y in range(8, 85):
			var inset := maxi(0, y - 69)
			R(img, x + 47 + inset, base - 110 + y, 60 - inset * 2, 1, "#784051")
			R(img, x + 48 + inset, base - 110 + y, 2, 1, "#ba7e69")
			R(img, x + 104 - inset, base - 110 + y, 2, 1, "#ac705e")
		ball(img, x + 77, base - 64, 10, 11, "#ad735d", "#d8a178", "#713f55")
		R(img, x + 67, base - 72, 20, 4, "#c29068")
	elif v == 1:
		# candle with flame and wax drips (the flame is drawn live)
		if _pass != 2:
			slab(img, x + 60, base - 150, 32, 150, "#f0e0c0", "#fff8e8", "#c8b090")
			R(img, x + 64, base - 150, 6, 30, "#fff8e8"); R(img, x + 84, base - 150, 4, 46, "#e8d4b0")
			R(img, x + 75, base - 162, 2, 12, OUT)
			slab(img, x + 40, base - 12, 72, 12, "#a8a8b8", "#d0d0dc", "#6a6a78")
		if _pass != 1:
			var fl := sin(t * 9.0) * 2.0
			ball(img, x + 76, base - 176 + fl, 7, 12, "#f8a030", "#f8f070", "#e06010")
			ball(img, x + 76, base - 172 + fl, 3, 6, "#fff8c0", "#ffffff", "#f8e080")
	else:
		# chess rook
		slab(img, x + 40, base - 20, 80, 20, "#3a3048", "#5a4a6a", "#1e1828")
		slab(img, x + 52, base - 120, 56, 100, "#4a3e5a", "#6a5a7e", "#2a2236")
		slab(img, x + 44, base - 140, 72, 20, "#4a3e5a", "#6a5a7e", "#2a2236")
		for k in 3:
			slab(img, x + 44 + k * 27, base - 156, 18, 16, "#4a3e5a", "#6a5a7e", "#2a2236")
		R(img, x + 74, base - 100, 12, 18, OUT)

static func big_gear(img: Image, cx: float, cy: float, r: float, base: String, light: String, dark: String, ang: float) -> void:
	if _pass == 1:
		return
	for k in 10:
		var a := ang + k * TAU / 10.0
		var tx := cx + cos(a) * (r + 5)
		var ty := cy + sin(a) * (r + 5)
		R(img, tx - 8, ty - 8, 16, 16, OUT)
		R(img, tx - 7, ty - 7, 14, 14, base)
	var key := "%d|%s" % [int(r), base]
	if not _gear_cache.has(key):
		var bi := Art.new_img(int(r) * 2 + 5, int(r) * 2 + 5)
		var c := r + 2.0
		ball(bi, c, c, r, r, base, light, dark)
		ell(bi, c, c, r * 0.62, r * 0.62, dark)
		ell(bi, c, c, r * 0.55, r * 0.55, base)
		_gear_cache[key] = bi
	var body: Image = _gear_cache[key]
	img.blend_rect(body, Rect2i(Vector2i.ZERO, body.get_size()), Vector2i(int(round(cx - r - 2.0)), int(round(cy - r - 2.0))))
	for k in 4:
		var a := ang + k * TAU / 4.0 + 0.4
		ell(img, cx + cos(a) * r * 0.3, cy + sin(a) * r * 0.3, r * 0.12, r * 0.12, dark)
	ball(img, cx, cy, r * 0.16, r * 0.16, "#2a3038", "#5a6470", "#16161c")
