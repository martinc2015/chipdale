# Detailed parallax backgrounds. Each theme's layers are painted once into looping strips
# (dithered shading, rim light, atmospheric haze) and then only blitted every frame.
# Animated bits (smoke, torches, blinking lights) and ambient particles are drawn on top.
extends RefCounted
class_name Backdrop

const W := 384
const H := 224
const LW := 768   # every layer loops after this many pixels
const BAYER := [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]

static var _sets := {}
static var _glows := {}

static func C(s: String) -> Color:
	return Art.C(s)

static func _hash(x: int, s: int) -> int:
	var v := (x * 73856093) ^ (s * 19349663) ^ 0x5bd1e995
	return absi(v) % 1000

static func _bay(x: int, y: int) -> float:
	return (BAYER[(posmod(y, 4)) * 4 + posmod(x, 4)] + 0.5) / 16.0

static func _rect(img: Image, x: float, y: float, w: float, h: float, col: Color) -> void:
	if w <= 0 or h <= 0:
		return
	img.fill_rect(Rect2i(int(floor(x)), int(floor(y)), int(ceil(w)), int(ceil(h))), col)

static func _px(img: Image, x: int, y: int, col: Color) -> void:
	if x >= 0 and y >= 0 and x < img.get_width() and y < img.get_height():
		img.set_pixel(x, y, col)

# copies of x so a shape that crosses the loop seam is drawn on both ends
static func _xs(x: float, w: float) -> Array:
	var out := [x]
	if x + w > LW:
		out.append(x - LW)
	if x < 0:
		out.append(x + LW)
	return out

static func _ell(img: Image, cx: float, cy: float, rx: float, ry: float, col: Color) -> void:
	for ox in _xs(cx - rx, rx * 2):
		var c: float = ox + rx
		var y0 := int(floor(cy - ry))
		for y in range(y0, int(ceil(cy + ry)) + 1):
			var dy := (y + 0.5 - cy) / ry
			if absf(dy) > 1.0:
				continue
			var hw := rx * sqrt(1.0 - dy * dy)
			var a: float = round(c - hw)
			_rect(img, a, y, round(c + hw) - a, 1, col)

# ------------------------------------------------------------------ painters
# A hill/mountain line. hs: top y per column (float). pal: deep, shade, base, lit, hi.
# The top band is shaded by slope (light from the upper left), the rest fades to deep.
# light_hs: optional smoother outline used only for the shading (so small bumps don't stripe)
static func _ridge(img: Image, hs: PackedFloat32Array, pal: Array, band: int, fade_at: int, light_hs := PackedFloat32Array()) -> void:
	var lh := img.get_height()
	var lhs := light_hs if light_hs.size() == LW else hs
	for x in LW:
		var top := int(hs[x])
		if top >= lh:
			continue
		var slope: float = lhs[(x + 2) % LW] - lhs[posmod(x - 2, LW)]
		var light := clampf(0.62 - slope * 0.3, 0.0, 1.0)
		_px(img, x, top, pal[4] if light > 0.45 else pal[3])
		var yb := mini(top + band, lh)
		for y in range(top + 1, yb):
			var l := light - float(y - top) / band * 0.55
			var i := clampi(int(l * 2.0 + _bay(x, y)), 0, 2)
			img.set_pixel(x, y, pal[1 + i])
		# below the band: shade, then a dithered fade to deep
		var f0 := maxi(yb, top + fade_at)
		if f0 > yb:
			_rect(img, x, yb, 1, f0 - yb, pal[1])
		for y in range(f0, mini(f0 + 6, lh)):
			img.set_pixel(x, y, pal[0] if float(y - f0) / 6.0 > _bay(x, y) else pal[1])
		if f0 + 6 < lh:
			_rect(img, x, f0 + 6, 1, lh - f0 - 6, pal[0])

static func _wave(x: int, terms: Array) -> float:
	var v := 0.0
	for t in terms:
		v += t[0] * sin(TAU * x * t[1] / LW + t[2])
	return v

# round tree: trunk + layered crown with leaf texture
static func _tree(img: Image, x: float, base: float, s: float, pal: Dictionary) -> void:
	var tw := maxf(2.0, 3.0 * s)
	_rect(img, x - tw / 2.0, base - 16 * s, tw, 16 * s + 4, pal["trunk"])
	_rect(img, x - tw / 2.0, base - 16 * s, 1, 16 * s + 4, pal["trunk_l"])
	var rx := 11.0 * s
	var ry := 10.0 * s
	var cy := base - 16 * s - ry * 0.6
	_ell(img, x + 1, cy + 2, rx + 1, ry + 1, pal["dark"])
	_ell(img, x - 6 * s, cy + 3, rx * 0.6, ry * 0.6, pal["dark"])
	_ell(img, x + 7 * s, cy + 3, rx * 0.62, ry * 0.6, pal["dark"])
	_ell(img, x - 1, cy - 1, rx * 0.92, ry * 0.88, pal["base"])
	_ell(img, x - 6 * s, cy + 1, rx * 0.5, ry * 0.5, pal["base"])
	_ell(img, x - 3 * s, cy - 4 * s, rx * 0.5, ry * 0.42, pal["lit"])
	for k in int(14 * s):
		var hx := _hash(int(x) + k * 7, 11) % int(rx * 2) - int(rx)
		var hy := _hash(int(x) + k * 13, 12) % int(ry * 2) - int(ry)
		var px := int(x) + hx
		var py := int(cy) + hy
		if hx + hy < -2:
			_px(img, posmod(px, LW), py, pal["hi"])
		elif hx + hy > 4:
			_px(img, posmod(px, LW), py, pal["dark"])

# snowy pine: stacked tiers with snow on the upper-left of each
static func _pine(img: Image, x: float, base: float, h: float, pal: Dictionary) -> void:
	_rect(img, x - 1, base - 5, 3, 6, pal["trunk"])
	var tiers := 4
	for k in tiers:
		var ty := base - 4 - (k + 1) * h / tiers
		var tw := (tiers - k) * h / tiers * 0.55 + 3
		for r in int(h / tiers) + 3:
			var half := tw * (float(r) / (h / tiers + 3))
			var yy := ty + r
			_rect(img, x - half, yy, half * 2 + 1, 1, pal["base"])
			_rect(img, x + half * 0.2, yy, half * 0.8 + 1, 1, pal["dark"])
			if r < 3:
				_rect(img, x - half, yy, half + 1, 1, pal["snow"])
	_px(img, posmod(int(x), LW), int(base - 4 - h) - 1, pal["snow"])

# building with lit windows. win: [lit color, lit top, dark, reflection], chance 0..1000
static func _building(img: Image, x: float, w: float, top: float, bottom: float, pal: Dictionary, win: Array, chance: int, seed: int) -> void:
	for ox in _xs(x, w):
		_rect(img, ox, top, w, bottom - top, pal["body"])
		_rect(img, ox, top, 1, bottom - top, pal["lit"])
		_rect(img, ox + w - 3, top, 3, bottom - top, pal["shade"])
		_rect(img, ox - 1, top - 2, w + 2, 2, pal["roof"])
		var wy := top + 6
		var row := 0
		while wy < bottom - 8:
			var wx: float = ox + 4
			var col := 0
			while wx < ox + w - 7:
				var hsh := _hash(seed * 97 + row * 31 + col, 5)
				if hsh < chance:
					_rect(img, wx, wy, 3, 4, win[0]); _rect(img, wx, wy, 3, 1, win[1])
				else:
					_rect(img, wx, wy, 3, 4, win[2]); _px(img, posmod(int(wx), LW), int(wy), win[3])
				wx += 7
				col += 1
			wy += 9
			row += 1

# fluffy cloud from overlapping puffs: shade underneath, light on top
static func _cloud(img: Image, x: float, y: float, s: float, pal: Array) -> void:
	var puffs := [[0, 0, 14, 8], [14, -5, 13, 10], [28, 0, 13, 8], [-12, 3, 9, 6], [38, 4, 8, 5]]
	for p in puffs:
		_ell(img, x + p[0] * s, y + p[1] * s + 3, p[2] * s, p[3] * s, pal[0])
	for p in puffs:
		_ell(img, x + p[0] * s - 1, y + p[1] * s, p[2] * s, p[3] * s * 0.9, pal[1])
	for p in puffs:
		_ell(img, x + p[0] * s - 3, y + p[1] * s - 3 * s, p[2] * s * 0.6, p[3] * s * 0.45, pal[2])
	_rect(img, x - 14 * s, y + 6 * s, 66 * s, 3, pal[0])

static func _line(img: Image, x0: float, y0: float, x1: float, y1: float, col: Color) -> void:
	var n := int(maxf(absf(x1 - x0), absf(y1 - y0)))
	for i in n + 1:
		var t := float(i) / maxf(1.0, n)
		_px(img, posmod(int(lerpf(x0, x1, t)), LW), int(lerpf(y0, y1, t)), col)

# ------------------------------------------------------------------ cached light images
# banded radial glow: a few soft rings, cheap to blend
static func glow(r: int, col: String, strength := 0.35) -> Image:
	var key := "%d|%s|%.2f" % [r, col, strength]
	if _glows.has(key):
		return _glows[key]
	var img := Art.new_img(r * 2 + 1, r * 2 + 1)
	var c := C(col)
	for y in r * 2 + 1:
		for x in r * 2 + 1:
			var d := Vector2(x - r, y - r).length() / r
			if d < 1.0:
				var band: float = ceil((1.0 - d) * 4.0) / 4.0
				img.set_pixel(x, y, Color(c.r, c.g, c.b, strength * band * band))
	_glows[key] = img
	return img

static func _disc_img(r: int, col: String, alpha: float) -> Image:
	var key := "disc|%d|%s|%.2f" % [r, col, alpha]
	if _glows.has(key):
		return _glows[key]
	var img := Art.new_img(r * 2 + 1, r * 2 + 1)
	var c := C(col)
	for y in r * 2 + 1:
		for x in r * 2 + 1:
			if Vector2(x - r, y - r).length() <= r + 0.2:
				img.set_pixel(x, y, Color(c.r, c.g, c.b, alpha))
	_glows[key] = img
	return img

static func put(dst: Image, src: Image, x: float, y: float) -> void:
	dst.blend_rect(src, Rect2i(Vector2i.ZERO, src.get_size()), Vector2i(int(round(x)), int(round(y))))

static func put_center(dst: Image, src: Image, x: float, y: float) -> void:
	put(dst, src, x - src.get_width() / 2.0, y - src.get_height() / 2.0)

# ------------------------------------------------------------------ sets per theme
static func _layer(h: int) -> Image:
	return Art.new_img(LW, h)

static func _haze(col: String, h: int, alpha: float) -> Image:
	var img := Art.new_img(W, h)
	var c := C(col)
	for y in h:
		var a := alpha * float(y) / h
		img.fill_rect(Rect2i(0, y, W, 1), Color(c.r, c.g, c.b, a))
	return img

static func _theme_set(theme: String) -> Dictionary:
	if not _sets.has(theme):
		var set: Dictionary
		match theme:
			"forest": set = _forest()
			"city": set = _city()
			"rooftops": set = _rooftops()
			"sewer": set = _sewer()
			"lab": set = LabArt.back(LW)
			"factory": set = _factory()
			"mountain": set = _mountain()
			"volcano": set = _volcano()
			"clocktower": set = _clocktower()
			_: set = _fortress()
		_prepare(set, theme)
		_sets[theme] = set
	return _sets[theme]

# Speed-ups done once: bake the haze into the sky and the layers behind it, and split every
# layer into a blended outline band plus a solid part that is simply copied.
static func _prepare(set: Dictionary, theme: String) -> void:
	var sky: Image = Scenery._make_sky(theme)
	var done := []
	var draw := []
	for L in set["layers"]:
		if L.has("haze"):
			var hz: Image = L["haze"]
			var hy: int = L["y"]
			_bake_haze(sky, 0, hz, hy)
			for P in done:
				_bake_haze(P["img"], P["y"], hz, hy)
			continue
		done.append(L)
		draw.append(L)
	set["sky"] = sky
	for L in draw:
		_split(L)
	_split(set["near"])
	set["layers"] = draw

static func _bake_haze(img: Image, y0: int, hz: Image, hy: int) -> void:
	for r in img.get_height():
		var sy := y0 + r
		if sy < hy or sy >= hy + hz.get_height():
			continue
		var hc := hz.get_pixel(0, sy - hy)
		if hc.a <= 0.0:
			continue
		var target := Color(hc.r, hc.g, hc.b, 1.0)
		for x in img.get_width():
			var c := img.get_pixel(x, r)
			if c.a > 0.0:
				var m := c.lerp(target, hc.a)
				img.set_pixel(x, r, Color(m.r, m.g, m.b, c.a))

static func _split(L: Dictionary) -> void:
	var img: Image = L["img"]
	var w := img.get_width()
	var h := img.get_height()
	var data := img.get_data()
	var r0 := h
	while r0 > 0:
		var row := (r0 - 1) * w * 4
		var full := true
		for x in w:
			if data[row + x * 4 + 3] != 255:
				full = false
				break
		if not full:
			break
		r0 -= 1
	var used := img.get_used_rect()
	var top := used.position.y if used.size.y > 0 else r0
	L["band"] = img.get_region(Rect2i(0, top, w, maxi(1, r0 - top))) if r0 > top else null
	L["band_y"] = top
	L["solid"] = img.get_region(Rect2i(0, r0, w, h - r0)) if r0 < h else null
	L["solid_y"] = r0

static func _clouds(pal: Array, n: int, s: float, seed: int) -> Image:
	var img := _layer(90)
	for k in n:
		var x := float(k * LW / n + _hash(k, seed) % 60)
		var y := 22.0 + _hash(k, seed + 1) % 34
		_cloud(img, x, y, s * (0.8 + (_hash(k, seed + 2) % 40) / 100.0), pal)
	return img

static func _forest() -> Dictionary:
	var far := _layer(150)
	var hs := PackedFloat32Array()
	var smooth := PackedFloat32Array()
	hs.resize(LW)
	smooth.resize(LW)
	for x in LW:
		# a distant tree line: rounded crowns on top of the hills
		var cell := 12
		var c := x % cell
		var bump := -sqrt(maxf(0.0, 1.0 - pow((c - cell / 2.0) / (cell / 2.0), 2))) * (2.0 + _hash(x / cell, 4) % 3)
		smooth[x] = 52.0 + _wave(x, [[12, 2, 0.0], [7, 5, 1.3], [3, 11, 2.0]])
		hs[x] = smooth[x] + bump
	_ridge(far, hs, [C("#98c8b4"), C("#90c0ac"), C("#9cccb4"), C("#acd8c0"), C("#c4e8d2")], 8, 22, smooth)
	var mid := _layer(130)
	var hm := PackedFloat32Array()
	hm.resize(LW)
	for x in LW:
		hm[x] = 64.0 + _wave(x, [[10, 3, 0.5], [6, 7, 2.2], [2, 17, 0.7]])
	_ridge(mid, hm, [C("#2a6a3a"), C("#357c42"), C("#46984e"), C("#5cb45a"), C("#88d47a")], 12, 30)
	var tp := {"trunk": C("#6a4424"), "trunk_l": C("#8a5a30"), "dark": C("#1e6a32"), "base": C("#2e8a3e"), "lit": C("#4cae4a"), "hi": C("#8ad878")}
	for k in 13:
		var x := float(k * LW / 13 + _hash(k, 21) % 30)
		var s := 0.85 + (_hash(k, 22) % 50) / 100.0
		_tree(mid, x, hm[int(x) % LW] + 6, s, tp)
	var near := _layer(60)
	var bp := [C("#1c5a2c"), C("#267a36"), C("#3a9444"), C("#5ab452")]
	for k in 22:
		var x := float(k * LW / 22 + _hash(k, 31) % 20)
		var r := 8.0 + _hash(k, 32) % 9
		_ell(near, x, 44, r + 1, r * 0.8 + 1, bp[0])
		_ell(near, x - 1, 43, r, r * 0.8, bp[1])
		_ell(near, x - r * 0.35, 40 - r * 0.25, r * 0.5, r * 0.4, bp[2])
		_px(near, posmod(int(x - r * 0.4), LW), int(37 - r * 0.3), bp[3])
	_rect(near, 0, 48, LW, 12, bp[0])
	for k in 40:
		var gx := (k * 19 + _hash(k, 33) % 13) % LW
		var gh := 5 + _hash(k, 34) % 7
		_rect(near, gx, 48 - gh, 1, gh, bp[1])
		_px(near, gx, 48 - gh, bp[3])
	for k in 9:
		var fx := (k * 83 + 40) % LW
		var fc: Color = [C("#ff6a8a"), C("#ffd85a"), C("#f8f8f8")][k % 3]
		_rect(near, fx, 38, 1, 8, bp[1])
		_rect(near, fx - 1, 36, 3, 2, fc); _px(near, fx, 35, fc); _px(near, fx, 37, C("#ffb030"))
	return {
		"sky_body": ["sun", 306, 38],
		"layers": [
			{"img": _clouds([C("#b8d0ec"), C("#e8f2fc"), C("#ffffff")], 6, 1.0, 40), "f": 0.06, "y": 6, "drift": 5.0},
			{"img": far, "f": 0.14, "y": 74},
			{"haze": _haze("#dcf4f0", 60, 0.75), "y": 128},
			{"img": mid, "f": 0.32, "y": 100},
		],
		"near": {"img": near, "f": 0.68, "y": H - 60},
		"shafts": true,
	}

static func _city() -> Dictionary:
	# Street-level loading bays, shutters and painted signs.
	var walls := _layer(170)
	var near := _layer(66)
	for k in range(0, LW, 128):
		var bay := floori(k / 128.0)
		var wall: Color = [C("#484048"), C("#364650"), C("#504042")][bay % 3]
		var trim: Color = [C("#78564b"), C("#4f6872"), C("#805f52")][bay % 3]
		var ink: Color = [C("#c78a59"), C("#70aaa0"), C("#ad9860")][bay % 3]
		var top := 19 + _hash(k, 205) % 27
		_rect(walls, k + 1, top, 124, 170 - top, wall)
		_rect(walls, k + 1, top, 124, 3, trim)
		for row in range(top + 10, 158, 10):
			_rect(walls, k + 4, row, 118, 1, C("#2d3039"))
			for joint in range(8 + floori(row / 10.0) % 2 * 10, 116, 20):
				_rect(walls, k + joint, row - 3, 1, 3, C("#32333b"))
		_rect(walls, k + 109, top + 4, 4, 152 - top, C("#282b34"))
		_rect(walls, k + 109, top + 4, 1, 152 - top, trim)
		_rect(walls, k + 13, 70, 79, 48, C("#22262f"))
		_rect(walls, k + 17, 74, 70, 40, C("#454a50"))
		for y in range(75, 114, 4):
			_rect(walls, k + 18, y, 68, 1, C("#616368"))
		_rect(walls, k + 14, 115, 75, 3, trim)
		_rect(walls, k + 26, 59, 50, 10, C("#27262e"))
		_rect(walls, k + 29, 61, 44, 6, ink.darkened(0.45))
		for z in [32, 40, 49, 62, 67]:
			_rect(walls, k + z, 62, 3, 3, ink)
		if bay % 2 == 0:
			_rect(walls, k + 95, 92, 10, 25, C("#262730"))
			_rect(walls, k + 97, 97, 6, 1, trim)
		else:
			for y in [92, 97, 102]:
				_rect(walls, k + 94, y, 12, 2, trim)
		put_center(near, glow(17, "#e6bc80", 0.25), k + 13, 13)
		_rect(near, k + 8, 9, 10, 3, C("#25262d"))
		_rect(near, k + 10, 12, 6, 2, C("#d6ad7d"))
		if bay % 3 != 1:
			for z in [17, 25, 33]:
				_rect(near, k + z, 48, 2, 10, C("#2c3036"))
				_rect(near, k + z, 48, 2, 2, C("#a28a58"))
	_rect(near, 0, 58, LW, 8, C("#292a32"))
	_rect(near, 0, 58, LW, 1, C("#5b5150"))
	return {
		"sky_body": [],
		"layers": [{"img": walls, "f": 0.46, "y": 42, "tall_anchor": 0.73}],
		"near": {"img": near, "f": 0.72, "y": H - 66},
	}

static func _rooftops() -> Dictionary:
	# Daylight above cloud banks; tanks and antennas stand in for street facades.
	var far := _layer(116)
	var pal := {"body": C("#405a76"), "lit": C("#54728a"), "shade": C("#344a64"), "roof": C("#687e90")}
	var x := 0.0
	var i := 0
	while x < LW:
		var w := 16.0 + _hash(i, 202) % 25
		var top := 30.0 + _hash(i, 203) % 53
		_building(far, x, w, top, 116, pal, [C("#a5a688"), C("#b0b6a6"), C("#435b70"), C("#60788b")], 95, i + 310)
		x += w + 5
		i += 1
	_rect(far, 0, 98, LW, 18, C("#405a76"))
	var roofs := _layer(130)
	var dark := C("#293648")
	var shadow := C("#3b4a5e")
	var edge := C("#64807c")
	for k in range(0, LW, 128):
		var variant := floori(k / 128.0) % 3
		var t := 18 + _hash(k, 208) % 22
		var bx := k + 33
		match variant:
			0:
				_rect(roofs, bx, t + 31, 3, 78 - t, dark)
				_rect(roofs, bx + 40, t + 31, 3, 78 - t, dark)
				for d in 34:
					_rect(roofs, bx + 4 + d, t + 35 + d * 0.72, 2, 2, shadow)
					_rect(roofs, bx + 4 + d, t + 60 - d * 0.72, 2, 2, shadow)
				_ell(roofs, bx + 21, t + 32, 24, 7, dark)
				_rect(roofs, bx - 3, t + 7, 48, 25, shadow)
				for z in range(0, 46, 6):
					_rect(roofs, bx - 2 + z, t + 8, 1, 22, C("#455869"))
				for y in [13, 25]:
					_rect(roofs, bx - 4, t + y, 50, 2, dark)
				_ell(roofs, bx + 21, t + 7, 24, 7, edge)
				_rect(roofs, bx + 17, t - 1, 9, 4, shadow)
			1:
				_rect(roofs, bx + 13, t - 12, 2, 119 - t, dark)
				for a in [0, 9, 22]:
					_rect(roofs, bx - 1, t + a, 31, 1, shadow)
					_rect(roofs, bx + a, t + a - 5, 1, 8, dark)
				_rect(roofs, bx + 14, t - 13, 2, 2, C("#c48970"))
				_rect(roofs, bx + 25, 91, 32, 14, shadow)
				for f in range(29, 53, 4):
					_rect(roofs, bx + f, 96, 2, 6, edge.darkened(0.25))
			_:
				_rect(roofs, bx + 6, 72, 29, 33, shadow)
				_rect(roofs, bx + 6, 72, 29, 2, edge)
				_rect(roofs, bx + 21, 59, 8, 15, dark)
				_rect(roofs, bx + 17, 58, 16, 3, shadow)
				_rect(roofs, bx - 14, 79, 19, 26, dark)
				_rect(roofs, bx - 15, 79, 21, 2, edge)
		_rect(roofs, k + 9, 104, 109, 3, dark)
		_rect(roofs, k + 13, 104, 102, 1, edge)
	var near := _layer(18)
	_rect(near, 0, 16, LW, 2, dark)
	for k in range(0, LW, 24):
		_rect(near, k, 10, 1, 8, dark)
		_rect(near, k, 10, 24, 1, shadow)
	return {
		"sky_body": [],
		"layers": [
			{"img": far, "f": 0.11, "y": 108, "tall_anchor": 0.71},
			{"haze": _haze("#a9bdc0", 51, 0.42), "y": 134},
			{"img": _clouds([C("#8ca5af"), C("#b3c5c5"), C("#cbd4c9")], 7, 1.6, 181), "f": 0.16, "y": 109, "tall_anchor": 0.63},
			{"img": roofs, "f": 0.43, "y": 83, "tall_anchor": 0.82},
		],
		"near": {"img": near, "f": 0.67, "y": H - 18},
	}


static func _sewer() -> Dictionary:
	# Damp brick vaults, waterline reflections and service grates.
	var far := _layer(168)
	_rect(far, 0, 0, LW, 168, C("#203343"))
	for row in range(0, 130, 9):
		var offset := int(row / 9) % 2 * 13
		for x in range(-26, LW, 26):
			var col := "#263c48" if _hash(x + row, 220) < 390 else "#213643"
			_rect(far, x + offset, row + 1, 25, 8, C(col))
			_rect(far, x + offset + 1, row + 1, 23, 1, C("#304952"))
	for k in range(0, LW, 128):
		var x := k + 64
		if floori(k / 128.0) % 3 == 1:
			_rect(far, k + 12, 24, 104, 112, C("#344b52"))
			_rect(far, k + 17, 29, 94, 107, C("#213741"))
			_rect(far, k + 19, 35, 91, 3, C("#526862"))
			for q in [38, 76]:
				_rect(far, k + q, 55, 13, 80, C("#2d474d"))
				_rect(far, k + q + 2, 55, 3, 80, C("#57716a"))
				_rect(far, k + q - 2, 91, 17, 4, C("#647f72"))
			_ell(far, x, 75, 13, 12, C("#57716a"))
			_ell(far, x, 75, 9, 8, C("#23383e"))
			_rect(far, x - 9, 74, 18, 2, C("#57716a"))
			_rect(far, x - 1, 66, 2, 18, C("#57716a"))
			continue
		# Nested half-vaults: crown, brick face, recessed passage.
		for y in range(8, 143):
			var dy := minf(0.0, (y - 66.0) / 58.0)
			var half := sqrt(maxf(0.0, 1.0 - dy * dy))
			_rect(far, x - half * 52.0, y, half * 104.0, 1, C("#3b555a"))
			_rect(far, x - half * 46.0, y, half * 92.0, 1, C("#263c47"))
			_rect(far, x - half * 41.0, y, half * 82.0, 1, C("#142433"))
		_rect(far, x - 30, 74, 60, 1, C("#344d56"))
		for bar in range(-28, 29, 7):
			_rect(far, x + bar, 74, 1, 55, C("#223842"))
		_rect(far, x - 35, 124, 70, 2, C("#314b50"))
		_rect(far, x - 3, 51, 7, 5, C("#203742"))
		put_center(far, glow(12, "#6db8aa", 0.32), x, 54)
		_rect(far, x - 2, 53, 4, 2, C("#7eb8ad"))
	_rect(far, 0, 132, LW, 36, C("#162a37"))
	for i in 120:
		var yy := 136 + _hash(i, 221) % 29
		var xx := _hash(i, 222) * LW / 1000
		_rect(far, xx, yy, 4 + _hash(i, 223) % 14, 1, C("#2d5359" if i % 6 == 0 else "#223e49"))
	var near := _layer(71)
	_rect(near, 0, 47, LW, 11, C("#29454b"))
	_rect(near, 0, 48, LW, 2, C("#476766"))
	_rect(near, 0, 54, LW, 4, C("#192e37"))
	for x in range(12, LW, 128):
		_rect(near, x, 10, 9, 39, C("#213741"))
		_rect(near, x + 2, 12, 2, 34, C("#406060"))
		_rect(near, x - 2, 39, 13, 4, C("#365459"))
		_rect(near, x - 1, 39, 9, 1, C("#65847b"))
		_rect(near, x + 1, 46, 3, 12, C("#172936"))
	return {
		"sky_body": [],
		"layers": [{"img": far, "f": 0.20, "y": 56, "tall_anchor": 0.62}],
		"near": {"img": near, "f": 0.61, "y": H - 71},
	}


static func _factory() -> Dictionary:
	var far := _layer(160)
	var fc := C("#5c6470")
	var lights := []
	var x := 0.0
	var k := 0
	while x < LW:
		var w := 60.0 + _hash(k, 61) % 50
		var top := 70.0 + _hash(k, 62) % 30
		_rect(far, x, top, w, 160 - top, fc)
		# saw-tooth roof
		var tx := x
		while tx < x + w - 10:
			for r in 10:
				_rect(far, tx + r, top - r, 12 - r, 1, fc)
			tx += 14
		for wy in [top + 12, top + 26]:
			var wx := x + 5
			while wx < x + w - 8:
				_rect(far, wx, wy, 6, 3, C("#c89058") if _hash(int(wx), int(wy)) < 450 else C("#4a525c"))
				wx += 11
		if _hash(k, 63) < 700:
			var cx := x + w * 0.7
			var chh := 50.0 + _hash(k, 64) % 30
			_rect(far, cx, top - chh, 9, chh, C("#545a66")); _rect(far, cx, top - chh, 2, chh, C("#6a7280"))
			_rect(far, cx - 1, top - chh, 11, 3, C("#c84a3a")); _rect(far, cx - 1, top - chh + 6, 11, 2, C("#e8e0d8"))
			lights.append([cx + 4, top - chh - 2, "smoke", 0.12])
		x += w + 8 + _hash(k, 65) % 20
		k += 1
	_rect(far, 0, 126, LW, 34, fc)
	var mid := _layer(130)
	var mp := [C("#3e4650"), C("#5a646e"), C("#7a8694"), C("#98a4b0")]
	x = 20.0
	k = 0
	while x < LW - 60:
		var w := 36 + _hash(k, 71) % 18
		var hh := 44 + _hash(k, 72) % 26
		var top := 120.0 - hh
		# tank: shaded from the lit left to the dark right, with a dome top
		for c in w:
			var l := 1.0 - float(c) / w
			for y in range(int(top), 120):
				var i := clampi(int(l * 3.0 + _bay(c, y) * 0.999), 0, 3)
				mid.set_pixel(int(x) + c, y, mp[i])
		_ell(mid, x + w / 2.0, top, w / 2.0, 5, mp[2])
		_ell(mid, x + w / 2.0 - 4, top - 1, w / 3.0, 3, mp[3])
		for ry in range(int(top) + 8, 118, 12):
			for rx in range(int(x) + 3, int(x) + w - 2, 5):
				_px(mid, rx, ry, mp[0])
		_rect(mid, x + w - 8, top + 4, 1, 120 - top, C("#2e343c")); _rect(mid, x + w - 5, top + 4, 1, 120 - top, C("#2e343c"))
		for ly in range(int(top) + 6, 120, 4):
			_rect(mid, x + w - 8, ly, 4, 1, C("#2e343c"))
		# pipe to the next tank
		var py := 96.0 - _hash(k, 73) % 20
		_rect(mid, x + w, py, 40, 6, mp[2]); _rect(mid, x + w, py, 40, 1, mp[3]); _rect(mid, x + w, py + 5, 40, 1, mp[0])
		_rect(mid, x + w + 18, py - 1, 3, 8, mp[1])
		# girder
		var gx := x + w + 6
		_rect(mid, gx, 106, 30, 2, C("#8a6a4a")); _rect(mid, gx, 118, 30, 2, C("#6a4a30"))
		for d in range(0, 30, 10):
			_line(mid, gx + d, 107, gx + d + 10, 118, C("#7a5a3a")); _line(mid, gx + d + 10, 107, gx + d, 118, C("#5a4028"))
		x += w + 46 + _hash(k, 74) % 30
		k += 1
	_rect(mid, 0, 120, LW, 10, mp[0])
	var near := _layer(50)
	_rect(near, 0, 18, LW, 14, C("#4a525c")); _rect(near, 0, 18, LW, 3, C("#7a8694")); _rect(near, 0, 30, LW, 2, C("#2e343c"))
	for i in range(0, LW, 64):
		_rect(near, i, 15, 6, 20, C("#5a646e")); _rect(near, i, 15, 6, 2, C("#98a4b0"))
	for i in range(30, LW, 192):
		_rect(near, i + 3, 6, 2, 12, C("#2e343c"))
		_ell(near, i + 4, 6, 6, 3, C("#a83028")); _ell(near, i + 4, 5, 4, 1.5, C("#e05848"))
	_rect(near, 0, 32, LW, 18, C("#2e343c"))
	return {
		"sky_body": ["haze_sun", 92, 70],
		"layers": [
			{"img": far, "f": 0.12, "y": 64, "lights": lights},
			{"haze": _haze("#b0a080", 70, 0.65), "y": 130},
			{"img": mid, "f": 0.3, "y": 94},
		],
		"near": {"img": near, "f": 0.66, "y": H - 50},
	}

static func _mountain() -> Dictionary:
	var far := _layer(170)
	var hs := PackedFloat32Array()
	hs.resize(LW)
	for x in LW:
		var v := 0.0
		for p in [[192.0, 46.0, 0.0], [128.0, 26.0, 40.0], [64.0, 9.0, 13.0]]:
			var f: float = fposmod(x + p[2], p[0]) / p[0]
			v += (absf(f - 0.5) * 2.0) * p[1]
		hs[x] = 18.0 + v
	var ridge_pal := [C("#7088b0"), C("#7890b8"), C("#8ea8cc"), C("#a8c0e0"), C("#c8daf0")]
	_ridge(far, hs, ridge_pal, 18, 40)
	# snow caps above the snow line, jagged at the bottom
	for x in LW:
		var top := int(hs[x])
		var line := 58 + _hash(x / 3, 81) % 7
		if top < line:
			var slope: float = hs[(x + 2) % LW] - hs[posmod(x - 2, LW)]
			var sc := C("#f4fbff") if slope < 0.2 else C("#c4d6ee")
			_rect(far, x, top, 1, line - top, sc)
			if slope < 0.2:
				_px(far, x, top, C("#ffffff"))
	var mid := _layer(130)
	var hm := PackedFloat32Array()
	hm.resize(LW)
	for x in LW:
		hm[x] = 62.0 + _wave(x, [[9, 3, 1.0], [5, 8, 0.3]])
	_ridge(mid, hm, [C("#a8bcd8"), C("#c0d0e8"), C("#d8e6f6"), C("#f0f8ff"), C("#ffffff")], 14, 34)
	var pp := {"trunk": C("#5a3a24"), "base": C("#2e5a48"), "dark": C("#1e4034"), "snow": C("#f4fbff")}
	for k in 20:
		var x := float(k * LW / 20 + _hash(k, 91) % 25)
		_pine(mid, x, hm[int(x) % LW] + 8, 26.0 + _hash(k, 92) % 16, pp)
	var near := _layer(40)
	for k in 14:
		var x := float(k * LW / 14 + _hash(k, 93) % 30)
		var r := 16.0 + _hash(k, 94) % 14
		_ell(near, x, 34, r, 10, C("#c8dcf0"))
		_ell(near, x - 2, 32, r - 2, 8, C("#f4fbff"))
		_ell(near, x - r * 0.4, 28, r * 0.35, 2, C("#ffffff"))
	_rect(near, 0, 34, LW, 6, C("#c8dcf0"))
	return {
		"sky_body": ["sun", 300, 34],
		"layers": [
			{"img": _clouds([C("#b8cce8"), C("#e8f2fc"), C("#ffffff")], 5, 0.95, 80), "f": 0.05, "y": 4, "drift": 7.0},
			{"img": far, "f": 0.1, "y": 54},
			{"haze": _haze("#f4fbff", 70, 0.7), "y": 124},
			{"img": mid, "f": 0.3, "y": 94},
		],
		"near": {"img": near, "f": 0.66, "y": H - 40},
	}

static func _volcano() -> Dictionary:
	var far := _layer(150)
	var ridge := PackedFloat32Array()
	ridge.resize(LW)
	for x in LW:
		ridge[x] = 68.0 + _wave(x, [[31, 3, 0.2], [15, 9, 1.4], [5, 23, 2.3]])
	_ridge(far, ridge, [C("#321826"), C("#49212a"), C("#692a2b"), C("#85332a"), C("#ae4930")], 8, 15)
	for k in 3:
		var cx := 100.0 + k * 260
		for step in 7:
			var width := 124 - step * 16
			_rect(far, cx - width / 2.0, 145 - step * 12, width, 14, C("#271924"))
		_rect(far, cx - 28, 69, 56, 3, C("#e36532"))
		_rect(far, cx - 17, 72, 5, 53, C("#ab3929"))
		_rect(far, cx + 8, 72, 4, 46, C("#c14a2b"))
	var mid := _layer(100)
	_rect(mid, 0, 75, LW, 25, C("#271a25"))
	_rect(mid, 0, 75, LW, 3, C("#d4532c"))
	for x in range(0, LW, 30):
		_rect(mid, x, 79, 15, 2, C("#f9aa4b"))
		_rect(mid, x + 8, 87, 10, 2, C("#a83a29"))
	var near := _layer(42)
	_rect(near, 0, 31, LW, 11, C("#1c1722"))
	for x in range(0, LW, 48):
		_rect(near, x, 15, 8, 20, C("#201924"))
		_rect(near, x + 3, 9, 3, 8, C("#2c2029"))
	return {
		"sky_body": ["blood_moon", 300, 48],
		"layers": [
			{"img": _clouds([C("#46202c"), C("#652b30"), C("#873932")], 5, 1.0, 100), "f": 0.05, "y": 8, "drift": 3.0},
			{"img": far, "f": 0.14, "y": 48, "lights": []},
			{"haze": _haze("#d65a2d", 52, 0.35), "y": 145},
			{"img": mid, "f": 0.35, "y": 104, "lights": []},
		],
		"near": {"img": near, "f": 0.7, "y": H - 42},
	}

# The old clockworks: copper dials and brass gears behind the walkable galleries.
static func _clocktower() -> Dictionary:
	var far := _layer(208)
	for x in range(0, LW, 96):
		_rect(far, x + 5, 24, 14, 184, C("#243644"))
		_rect(far, x + 7, 24, 2, 184, C("#344957"))
		_rect(far, x + 82, 34, 5, 174, C("#344957"))
	for y in [107, 158, 199]:
		_rect(far, 0, y, LW, 4, C("#213a45"))
		_rect(far, 0, y, LW, 1, C("#364f54"))
	var mid := _layer(195)
	var dials := []
	for x in [164]:
		var cy := 81
		_rect(mid, x - 1, cy + 35, 3, 79, C("#795e47"))
		_ell(mid, x, cy + 111, 7, 9, C("#9c7448"))
		_ell(mid, x, cy, 42, 42, C("#162731"))
		_ell(mid, x, cy, 38, 38, C("#98704c"))
		_ell(mid, x, cy, 34, 34, C("#463d38"))
		_ell(mid, x, cy, 31, 31, C("#d6ae73"))
		_ell(mid, x, cy + 2, 27, 28, C("#b4885b"))
		for tick_i in 12:
			var a := tick_i * TAU / 12.0
			var mark := Vector2(x, cy) + Vector2(sin(a), -cos(a)) * 25.0
			var w := 3 if tick_i % 3 == 0 else 2
			_rect(mid, mark.x - 1, mark.y - 1, w, w, C("#5d4b3c"))
		dials.append([x, cy, "clock_hands"])
	for gear in [[73, 140, 22], [260, 148, 28], [450, 151, 25], [645, 142, 25]]:
		var x: float = gear[0]
		var y: float = gear[1]
		var r: float = gear[2]
		for tooth in 12:
			var a := tooth * TAU / 12.0
			_rect(mid, x + cos(a) * r - 4, y + sin(a) * r - 4, 8, 8, C("#5c5150"))
		_ell(mid, x, y, r, r, C("#806d56"))
		_ell(mid, x, y, r - 5, r - 5, C("#3f434a"))
		_rect(mid, x - r + 4, y - 3, r * 2 - 8, 6, C("#665a4e"))
		_rect(mid, x - 3, y - r + 4, 6, r * 2 - 8, C("#665a4e"))
		_ell(mid, x, y, 5, 5, C("#be955f"))
	# The entrance hoist and the later counterweights break up the corridor.
	for beam in [[22, 32, 38, 88], [480, 56, 148, 122]]:
		var bx: int = beam[0]
		var by: int = beam[1]
		var bw: int = beam[2]
		var bottom: int = beam[3]
		_rect(mid, bx, by, bw, 6, C("#465452"))
		_rect(mid, bx, by, bw, 1, C("#767260"))
		_rect(mid, bx + 2, by + 6, 4, bottom - by, C("#2d4347"))
		_rect(mid, bx + bw - 6, by + 6, 4, bottom - by, C("#2d4347"))
	for weight in [[39, 45, 58], [510, 69, 99], [550, 69, 83], [590, 69, 109]]:
		var wx: int = weight[0]
		var wy: int = weight[1]
		var row: int = weight[2]
		_rect(mid, wx - 1, wy, 3, row - wy, C("#586160"))
		_rect(mid, wx - 7, row, 15, 24, C("#504840"))
		_rect(mid, wx - 6, row + 2, 12, 3, C("#8e7856"))
		_rect(mid, wx - 5, row + 8, 2, 13, C("#6d5a4b"))
	var near := _layer(24)
	_rect(near, 0, 22, LW, 2, C("#172b38"))
	return {
		"sky_body": [],
		"layers": [
			{"img": far, "f": 0.12, "y": 16, "lights": []},
			{"img": mid, "f": 0.42, "y": 5, "lights": dials},
		],
		"near": {"img": near, "f": 0.70, "y": H - 24},
	}

# Static, low-contrast bolts and rain, baked into the parallax strip once.
static func _fortress_storm() -> Image:
	var storm := _layer(132)
	var clouds := _clouds([C("#152137"), C("#23324c"), C("#3f506a")], 8, 1.55, 640)
	storm.blit_rect(clouds, Rect2i(Vector2i.ZERO, clouds.get_size()), Vector2i.ZERO)
	for i in 190:
		var x := _hash(i, 641) % LW
		var y := 20 + _hash(i, 642) % 102
		var length := 4 + _hash(i, 643) % 6
		var rain := Color(0.48, 0.65, 0.78, 0.26 if i % 3 else 0.44)
		_line(storm, x, y, x - 3, y + length, rain)
	for x in [175, 615]:
		var shift := 7 if x > 300 else 0
		var ink := C("#92b8d7")
		_line(storm, x + 7, 26 + shift, x - 4, 50 + shift, ink)
		_line(storm, x - 4, 50 + shift, x + 8, 49 + shift, ink)
		_line(storm, x + 8, 49 + shift, x - 6, 78 + shift, ink)
		_line(storm, x + 1, 60 + shift, x - 14, 63 + shift, C("#678dac"))
	return storm


static func _fortress() -> Dictionary:
	var far := _layer(170)
	var hs := PackedFloat32Array()
	hs.resize(LW)
	for x in LW:
		hs[x] = 70.0 + _wave(x, [[14, 2, 0.0], [8, 5, 1.0], [3, 13, 2.2]])
	_ridge(far, hs, [C("#111f36"), C("#192941"), C("#22354e"), C("#2c405b"), C("#394f68")], 8, 20)
	var lights := []
	# distant castle towers
	for k in 4:
		var cx := 60.0 + k * LW / 4.0 + _hash(k, 101) % 60
		var base := hs[int(cx) % LW] + 4
		for t in [[-26, 50, 12], [0, 74, 16], [26, 56, 12]]:
			var tx: float = cx + t[0] - t[2] / 2.0
			var top: float = base - t[1]
			_rect(far, tx, top, t[2], base - top, C("#1b273d"))
			_rect(far, tx, top, 1, base - top, C("#2a3a52"))
			for r in 10:
				_rect(far, tx - 2 + r * 0.5, top - 10 + r, t[2] + 4 - r, 1, C("#141f32"))
			_rect(far, tx + t[2] / 2.0, top - 18, 1, 8, C("#141f32"))
			_rect(far, tx + t[2] / 2.0 + 1, top - 18, 5, 3, C("#a02030"))
			_rect(far, tx + t[2] / 2.0 - 1, top + 14, 3, 4, C("#f0a040"))
	var mid := _layer(130)
	var wb := C("#26344d")
	var top := 70.0
	_rect(mid, 0, top, LW, 130 - top, wb)
	_rect(mid, 0, top, LW, 2, C("#4a5a74"))
	for x in range(0, LW, 12):
		_rect(mid, x, top - 7, 7, 7, wb); _rect(mid, x, top - 7, 7, 1, C("#4a5a74")); _rect(mid, x + 6, top - 7, 1, 7, C("#131d2e"))
	for y in range(int(top) + 8, 130, 8):
		var off := 0 if (y / 8) % 2 == 0 else 8
		_rect(mid, 0, y, LW, 1, C("#1c293f"))
		for x in range(off, LW, 16):
			_rect(mid, x, y - 7, 1, 7, C("#1c293f"))
	for k in 4:
		var tx := 30.0 + k * LW / 4.0
		_rect(mid, tx, 20, 40, 110, C("#303e58")); _rect(mid, tx, 20, 2, 110, C("#53647d")); _rect(mid, tx + 36, 20, 4, 110, C("#1b293d"))
		for x in range(int(tx) - 2, int(tx) + 42, 8):
			_rect(mid, x, 13, 5, 7, C("#303e58")); _rect(mid, x, 13, 5, 1, C("#53647d"))
		_ell(mid, tx + 20, 50, 6, 8, C("#1a0a14")); _rect(mid, tx + 14, 50, 12, 14, C("#1a0a14"))
		_ell(mid, tx + 20, 51, 4, 6, C("#ff9a48")); _rect(mid, tx + 16, 51, 8, 12, C("#ff9a48")); _rect(mid, tx + 16, 57, 8, 1, C("#c86030"))
		# banner
		var bx := tx + 64
		_rect(mid, bx, 80, 16, 30, C("#a02030")); _rect(mid, bx, 80, 2, 30, C("#c83a48")); _rect(mid, bx + 14, 80, 2, 30, C("#701420"))
		for r in 6:
			_rect(mid, bx + r, 110 + r, 16 - r * 2, 1, C("#a02030"))
		_rect(mid, bx + 6, 88, 4, 4, C("#f0c040")); _rect(mid, bx + 7, 92, 2, 6, C("#f0c040"))
		_rect(mid, bx - 2, 78, 20, 2, C("#c8a040"))
		lights.append([tx + 106, 78, "torch", 0.3])
		_rect(mid, tx + 104, 82, 4, 8, C("#3a2a2a"))
	var near := _layer(60)
	_rect(near, 0, 30, LW, 2, C("#111724")); _rect(near, 0, 50, LW, 10, C("#111724"))
	for x in range(0, LW, 9):
		_rect(near, x, 22, 2, 30, C("#111724"))
		_rect(near, x - 1, 22, 4, 2, C("#111724")); _px(near, x, 20, C("#111724")); _px(near, x + 1, 21, C("#111724"))
	return {
		"sky_body": [],
		"layers": [
			{"img": _fortress_storm(), "f": 0.08, "y": 4, "drift": 2.0},
			{"img": far, "f": 0.12, "y": 54, "lights": []},
			{"haze": _haze("#44677e", 60, 0.32), "y": 140},
			{"img": mid, "f": 0.3, "y": 94, "lights": lights},
		],
		"near": {"img": near, "f": 0.68, "y": H - 60},
	}

# ------------------------------------------------------------------ drawing
static func _blit_loop(dst: Image, src: Image, off: float, y: int, copy := false) -> void:
	var x := -int(fposmod(off, LW))
	var size := src.get_size()
	while x < dst.get_width():
		if x + LW > 0:
			if copy:
				dst.blit_rect(src, Rect2i(Vector2i.ZERO, size), Vector2i(x, y))
			else:
				dst.blend_rect(src, Rect2i(Vector2i.ZERO, size), Vector2i(x, y))
		x += LW

static func _draw_layer(dst: Image, L: Dictionary, off: float, offset_y: int) -> void:
	if L["band"] != null:
		_blit_loop(dst, L["band"], off, offset_y + L["y"] + L["band_y"])
	if L["solid"] != null:
		_blit_loop(dst, L["solid"], off, offset_y + L["y"] + L["solid_y"], true)

static func _sky_body(img: Image, b: Array, cam_x: float, t: float) -> void:
	if b.is_empty():
		return
	var x: float = float(b[1]) * minf(1.0, float(img.get_width()) / W) - cam_x * 0.02
	var y: float = b[2]
	match b[0]:
		"sun":
			put_center(img, glow(40, "#fff4b0", 0.4), x, y)
			put_center(img, _disc_img(12, "#fff8d8", 1.0), x, y)
			put_center(img, _disc_img(9, "#ffffff", 1.0), x - 1, y - 1)
		"moon":
			put_center(img, glow(34, "#c8c8f0", 0.28), x, y)
			put_center(img, _disc_img(11, "#f0ecd0", 1.0), x, y)
			put_center(img, _disc_img(3, "#d0ccb0", 1.0), x - 3, y - 2)
			put_center(img, _disc_img(2, "#d0ccb0", 1.0), x + 4, y + 3)
			put_center(img, _disc_img(1, "#d8d4b8", 1.0), x + 2, y - 5)
		"haze_sun":
			put_center(img, glow(46, "#f0c890", 0.35), x, y)
			put_center(img, _disc_img(16, "#f0d0a0", 0.55), x, y)
		_:
			put_center(img, glow(48, "#f08060", 0.35), x, y)
			put_center(img, _disc_img(17, "#f8c8a0", 1.0), x, y)
			put_center(img, _disc_img(5, "#e0a888", 1.0), x - 5, y + 2)
			put_center(img, _disc_img(3, "#e0a888", 1.0), x + 6, y - 6)

static func _lights(img: Image, L: Dictionary, off: float, t: float, offset_y: int) -> void:
	if not L.has("lights"):
		return
	for li in L["lights"]:
		var x: float = li[0] - fposmod(off, LW)
		if x < -40:
			x += LW
		if x > img.get_width() + 40:
			continue
		var y: float = L["y"] + li[1] + offset_y
		match li[2]:
			"clock_hands":
				for hand in [[t * 0.105 + 0.4, 23], [t * 0.008 - 0.9, 16]]:
					var ray := Vector2(sin(hand[0]), -cos(hand[0]))
					for k in int(hand[1]):
						Art.R(img, x + ray.x * k, y + ray.y * k, 2, 2, "#4b3733")
				Art.R(img, x - 2, y - 2, 4, 4, "#735335")
			"lab_coil":
				if int(t * 7 + li[0]) % 7 < 3:
					put_center(img, glow(10, "#a57ddb", 0.45), x, y - 3)
					Art.R(img, x, y - 8, 1, 4, "#d9c2ff")
					Art.R(img, x - 2, y - 9, 3, 1, "#f5f2ff")
			"blink":
				if int(t * 1.5 + li[0]) % 2 == 0:
					put_center(img, glow(4, "#ff4040", 0.5), x, y)
					Art.R(img, x, y, 1, 1, "#ff6060")
			"smoke":
				for k in 5:
					var ph := fposmod(t * 0.22 + k / 5.0, 1.0)
					var r := int(3 + ph * 9)
					var a := 0.45 * (1.0 - ph)
					put_center(img, _disc_img(r, "#8a8a90", snappedf(a, 0.05)), x + ph * 16 + sin(t + k) * 2, y - ph * 46)
			"torch":
				var fl := int(t * 10 + li[0]) % 3
				put_center(img, glow(16 + fl, "#ffa040", 0.32), x, y)
				Art.R(img, x - 2, y - 1, 5, 4, "#f06020")
				Art.R(img, x - 1, y - 4 + (fl % 2), 3, 4, "#ffb040")
				Art.R(img, x, y - 6 + fl % 2, 1, 3, "#fff0a0")

static func draw_back(img: Image, theme: String, cam_x: float, t: float) -> void:
	var set := _theme_set(theme)
	var height := img.get_height()
	var extra_height := height - H
	var sky: Image = set["sky"]
	if extra_height > 0:
		if set.get("tall_sky_height", 0) != height:
			set["tall_sky"] = Scenery._make_sky(theme, height)
			set["tall_sky_height"] = height
		sky = set["tall_sky"]
	for x in range(0, img.get_width(), W):
		img.blit_rect(sky, Rect2i(0, 0, W, height), Vector2i(x, 0))
	_sky_body(img, set["sky_body"], cam_x, t)
	for L in set["layers"]:
		var off: float = cam_x * L["f"] + t * L.get("drift", 0.0)
		# Keep clouds high in the sky and anchor the scenery to the ground.
		var offset_y := extra_height / 4 if L.has("drift") else roundi(extra_height * float(L.get("tall_anchor", 1.0)))
		_draw_layer(img, L, off, offset_y)
		_lights(img, L, off, t, offset_y)

static func draw_front(img: Image, theme: String, cam_x: float, t: float) -> void:
	var set := _theme_set(theme)
	var N: Dictionary = set["near"]
	_draw_layer(img, N, cam_x * N["f"], img.get_height() - H)
	if set.get("shafts", false):
		put(img, _shafts(), -fposmod(cam_x * 0.08, 180.0), 0)

# soft diagonal light shafts for the sunny forest
static func _shafts() -> Image:
	if _glows.has("shafts"):
		return _glows["shafts"]
	var img := Art.new_img(W + 180, 120)
	for y in 120:
		var a := 0.1 * (1.0 - float(y) / 120.0)
		for x in W + 180:
			var u := posmod(x + int(y * 0.7), 180)
			if u < 22:
				img.set_pixel(x, y, Color(1.0, 0.97, 0.8, a if u > 4 and u < 18 else a * 0.5))
	_glows["shafts"] = img
	return img

# ambient particles in front of everything (screen space, no state)
static func ambient(img: Image, theme: String, cam_x: float, t: float) -> void:
	var width := img.get_width()
	var height := img.get_height()
	match theme:
		"clocktower":
			for k in 9:
				var x := fposmod(k * 61.0 - cam_x * 0.62 + sin(t + k) * 9.0, width)
				var y := fposmod(k * 43.0 + t * 5.0, height)
				Art.R(img, x, y, 1, 1, "#b59566" if k % 3 else "#d1ad76")
		"volcano":
			for k in 14:
				var x := fposmod(k * 67.0 - cam_x * 0.8 + sin(t + k) * 8, width)
				var y := height - fposmod(t * (12 + k % 5) + k * 23, height + 12)
				Art.R(img, x, y, 2, 2, "#ffbd62" if k % 3 else "#e86635")
		"forest":
			for k in 10:
				var x := fposmod(k * 97.0 + t * (10 + k % 4 * 4) - cam_x * 0.9 + sin(t * 1.3 + k) * 12, width + 20) - 10
				var y := fposmod(k * 53.0 + t * (16 + k % 3 * 5), height + 20) - 10
				var col: String = ["#7ad86a", "#c8d850", "#f0a040"][k % 3]
				if int(t * 3 + k) % 2 == 0:
					Art.R(img, x, y, 2, 1, col)
				else:
					Art.R(img, x, y, 1, 2, col)
		"city":
			for k in 8:
				var x := fposmod(k * 131.0 + t * 6 - cam_x * 0.8, width)
				var y := fposmod(k * 71.0 - t * 4 + sin(t + k) * 6, height)
				Art.R(img, x, y, 1, 1, "#a8b0e0")
		"factory":
			for k in 10:
				var life := fposmod(t * 0.5 + k * 0.137, 1.0)
				var x := fposmod(k * 113.0 - cam_x * 0.95 + sin(t * 2 + k) * 6, width)
				var y := height - 20 - life * 150
				if int(t * 12 + k) % 3 != 0:
					Art.R(img, x, y, 1, 1, "#ffb040" if k % 2 else "#ffe080")
		"mountain":
			for k in 36:
				var sp := 18.0 + (k % 3) * 10
				var x := fposmod(k * 59.0 + t * (8 + k % 5) - cam_x * (0.7 + (k % 3) * 0.15) + sin(t * 1.5 + k) * 8, width + 10) - 5
				var y := fposmod(k * 37.0 + t * sp, height + 10) - 5
				var s := 2 if k % 3 == 2 else 1
				Art.R(img, x, y, s, s, "#ffffff")
		_:
			for k in 14:
				var life := fposmod(t * 0.3 + k * 0.071, 1.0)
				var x := fposmod(k * 89.0 - cam_x * 0.9 + sin(t * 1.7 + k) * 10, width)
				var y := height - 10 - life * 210
				if int(t * 8 + k) % 4 != 0:
					Art.R(img, x, y, 1, 1, "#ff8040" if k % 3 else "#ffd060")
