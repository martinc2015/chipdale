# Objects and pickups redrawn with outlines and shading (acorn, gem, heart, crate, door,
# spring, spikes) plus the HUD icons. Sprite dimensions are independent of gameplay boxes.
extends RefCounted
class_name ItemArt

const OUT := "#1c1424"
const HEART_LOSS_RED := "#ff3333"

static func _img(w: int, h: int, g: Dictionary, pal: Dictionary, outline := true) -> Image:
	if outline:
		Art._outline(g)
	var img := Art.new_img(w, h)
	for p in g:
		if p.x >= 0 and p.x < w and p.y >= 0 and p.y < h:
			img.set_pixel(p.x, p.y, Art.C(OUT if g[p] == "o" else pal[g[p]]))
	return img

static func _put(g: Dictionary, pts: Array, key: String) -> void:
	for p in pts:
		g[Vector2i(p[0], p[1])] = key

static func _acorn() -> Image:
	var g := {}
	Art._disc(g, 6.0, 7.6, 4.0, 3.6, "b")
	for p in g.keys():
		if p.x >= 6 or p.y >= 9:
			g[p] = "B"
	_put(g, [[5, 11], [6, 11]], "B")
	Art._disc(g, 6.0, 4.0, 5.0, 2.4, "c")
	for p in g.keys():
		if g[p] == "c" and (p.x + p.y) % 2 == 0:
			g[p] = "C"
	_put(g, [[3, 3], [4, 3], [4, 2]], "l")
	_put(g, [[6, 0], [6, 1], [7, 0]], "s")
	_put(g, [[3, 6], [3, 7], [4, 6]], "h")
	return _img(12, 12, g, {"b": "#e8a440", "B": "#b86a20", "c": "#8a5a2a", "C": "#6a4018", "l": "#c08a50", "s": "#4a2c14", "h": "#fff0b8"})

static func _gem(life := false) -> Image:
	var g := {}
	for row in [[2, 4, 7], [3, 3, 8], [4, 2, 9], [5, 2, 9], [6, 3, 8], [7, 4, 7], [8, 5, 6], [9, 5, 6]]:
		for x in range(row[1], row[2] + 1):
			g[Vector2i(x, row[0])] = "m"
	for p in g.keys():
		if p.y <= 3 or (life and p.x <= 3 and p.y <= 5):
			g[p] = "l"
		elif p.x >= 6 and p.y >= 5:
			g[p] = "d"
	_put(g, [[4, 2], [3, 4], [4, 4]], "w")
	_put(g, [[5, 5], [5, 6]], "l")
	if life:
		_put(g, [[5, 2], [5, 3], [5, 4]], "w")
		return _img(12, 12, g, {"m": "#4cee65", "l": "#adff87", "d": "#168345", "w": "#f8ffe4"})
	return _img(12, 12, g, {"m": "#3ab0f0", "l": "#9af0ff", "d": "#1f6ab8", "w": "#ffffff"})

static func _heart() -> Image:
	var g := {}
	Art._disc(g, 3.8, 4.4, 2.8, 2.6, "r")
	Art._disc(g, 8.2, 4.4, 2.8, 2.6, "r")
	for row in [[5, 1, 10], [6, 2, 9], [7, 3, 8], [8, 4, 7], [9, 5, 6]]:
		for x in range(row[1], row[2] + 1):
			g[Vector2i(x, row[0])] = "r"
	for p in g.keys():
		if p.x >= 7 and p.y >= 5:
			g[p] = "d"
	_put(g, [[3, 3], [2, 4], [3, 4]], "l")
	_put(g, [[3, 3]], "w")
	return _img(12, 12, g, {"r": "#ff5a7a", "d": "#c8304e", "l": "#ffa0b4", "w": "#ffffff"})

static func _fireball() -> Image:
	var g := {}
	Art._disc(g, 5.5, 6.0, 4.0, 3.5, "r")
	Art._disc(g, 5.5, 5.5, 2.5, 2.5, "y")
	Art._disc(g, 5.5, 5.5, 1.2, 1.2, "w")
	_put(g, [[2, 8], [1, 9], [3, 9], [7, 9], [8, 8], [5, 10]], "f")
	return _img(11, 11, g, {"r": "#e84720", "y": "#ffb638", "w": "#fff1ad", "f": "#ff782c"})

static func _crimson_rock() -> Image:
	var g := {}
	Art._disc(g, 5.0, 5.0, 4.7, 4.7, "o")
	Art._disc(g, 5.0, 5.0, 3.6, 3.6, "r")
	Art._disc(g, 4.4, 4.2, 2.0, 2.0, "h")
	_put(g, [[3, 2], [4, 2], [3, 3]], "w")
	return _img(10, 10, g, {"o": "#461323", "r": "#d92943", "h": "#ff6670", "w": "#ffd0bd"})

static func _alley_meteor() -> Image:
	var g := {}
	Art._disc(g, 6.5, 6.5, 5.6, 5.4, "m", "d")
	Art._disc(g, 5.5, 4.5, 3.2, 2.4, "l")
	_put(g, [[4, 3], [5, 3], [4, 4], [8, 7], [9, 8]], "w")
	_put(g, [[4, 7], [5, 8], [7, 10], [8, 10], [10, 5]], "d")
	return _img(14, 14, g, {"m": "#f17a39", "d": "#7e353c", "l": "#ffc060", "w": "#fff2a5"})

static func _snowball() -> Image:
	var g := {}
	Art._disc(g, 5.0, 5.0, 4.8, 4.8, "o")
	Art._disc(g, 5.0, 5.0, 3.7, 3.7, "b")
	Art._disc(g, 4.6, 4.5, 3.1, 2.9, "w")
	_put(g, [[3, 2], [2, 3], [4, 3], [3, 4]], "h")
	return _img(10, 10, g, {"o": "#304c76", "b": "#a6cee9", "w": "#ffffff", "h": "#edfaff"})

static func _lava() -> Image:
	var img := Art.new_img(16, 16)
	Art.R(img, 0, 0, 16, 16, "#9c2a25")
	Art.R(img, 0, 0, 16, 3, "#ffd05e")
	Art.R(img, 2, 3, 9, 3, "#f1782e")
	Art.R(img, 5, 7, 11, 2, "#e94f24")
	Art.R(img, 0, 11, 9, 3, "#ffad43")
	Art.R(img, 12, 5, 3, 2, "#ffe080")
	return img

static func _crate() -> Image:
	var img := Art.new_img(16, 16)
	Art.R(img, 0, 0, 16, 16, "#2a1408")
	Art.R(img, 1, 1, 14, 14, "#c87a36")
	for y in [1, 6, 11]:
		Art.R(img, 1, y, 14, 1, "#e8a058")
		Art.R(img, 1, y + 4, 14, 1, "#9a5424")
	for p in [[4, 3], [10, 8], [6, 13], [12, 3]]:
		Art.R(img, p[0], p[1], 2, 1, "#a8602a")
	# diagonal brace
	for i in 12:
		Art.PX(img, 2 + i, 13 - i, "#7a3e14")
		Art.PX(img, 2 + i, 12 - i, "#d89048")
	# metal corners and nails
	for c in [[1, 1, 1, 1], [12, 1, -1, 1], [1, 12, 1, -1], [12, 12, -1, -1]]:
		var cx: int = c[0] if c[2] > 0 else c[0] + 2
		var cy: int = c[1] if c[3] > 0 else c[1] + 2
		Art.R(img, c[0], c[1], 3, 3, "#a8a8b4")
		Art.PX(img, cx, cy, "#e0e0e8")
		Art.PX(img, c[0] + 1, c[1] + 1, "#5a5a68")
	Art.R(img, 0, 0, 16, 1, "#2a1408"); Art.R(img, 0, 15, 16, 1, "#2a1408")
	return img

static func _door(gap := 0) -> Image:
	var img := Art.new_img(24, 32)
	var g := {}
	# stone arch
	Art._disc(g, 12.0, 11.0, 11.5, 10.5, "a")
	Art._rect(g, 0, 11, 24, 21, "a")
	var stones := {}
	for p in g:
		stones[p] = "A" if (p.x / 4 + p.y / 4) % 2 == 0 else "a"
	g = stones
	# wooden door inside
	var d := {}
	Art._disc(d, 12.0, 12.0, 8.0, 8.0, "w")
	Art._rect(d, 4, 12, 16, 20, "w")
	for p in d:
		g[p] = "t" if p.y == 31 else ("b" if p.y >= 25 else "D")
		var key := "w"
		if p.x % 4 == 0:
			key = "W"
		elif p.x % 4 == 1:
			key = "h"
		d[p] = "i" if p.y in [14, 24] else key
	_put(d, [[16, 19], [17, 19], [16, 20], [17, 20]], "k")
	_put(d, [[16, 19]], "K")
	# As the leaf swings inward, its apparent width narrows toward the left hinge.
	for y in 32:
		for x in range(4, 20 - gap):
			var source := Vector2i(4 + int((x - 4) * 16.0 / (16 - gap)), y)
			var dest := Vector2i(x, y)
			if d.has(source) and (gap == 0 or d.has(dest)):
				g[dest] = d[source]
	img = _img(24, 32, g, {"a": "#8a7e98", "A": "#a49ab4", "w": "#8a5a30", "W": "#5a3618", "h": "#a8743e", "i": "#3a3440", "k": "#f0c040", "K": "#fff0a0", "D": "#100d22", "b": "#1f2e46", "t": "#597b92"}, false)
	# outline the arch only on its outside
	for y in 32:
		for x in 24:
			if img.get_pixel(x, y).a == 0.0:
				for n in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					var q: Vector2i = Vector2i(x, y) + n
					if q.x >= 0 and q.x < 24 and q.y >= 0 and q.y < 32 and img.get_pixel(q.x, q.y).a > 0.0 and img.get_pixel(q.x, q.y) != Art.C(OUT):
						img.set_pixel(x, y, Art.C(OUT))
						break
	return img

static func _spring() -> Image:
	var g := {}
	Art._rect(g, 2, 12, 12, 3, "m")
	for k in 4:
		var y := 4 + k * 2
		Art._rect(g, 4, y, 8, 1, "c" if k % 2 == 0 else "C")
		Art._rect(g, 4 + (0 if k % 2 == 0 else 7), y, 1, 2, "C")
	Art._rect(g, 2, 1, 12, 3, "r")
	Art._rect(g, 3, 1, 9, 1, "l")
	Art._rect(g, 2, 3, 12, 1, "R")
	Art._rect(g, 3, 12, 10, 1, "M")
	return _img(16, 16, g, {"m": "#6a6a78", "M": "#a8a8b8", "c": "#d8d8e0", "C": "#8a8a98", "r": "#e84848", "R": "#a02828", "l": "#ff9a9a"})

static func _spike() -> Image:
	var g := {}
	Art._rect(g, 0, 12, 16, 4, "b")
	Art._rect(g, 0, 12, 16, 1, "B")
	for i in 4:
		var x := i * 4
		for r in 9:
			var hw := int(r / 4.0)
			for dx in range(-hw, hw + 1):
				var px := x + 2 + dx
				if px >= 0 and px < 16:
					g[Vector2i(px, 3 + r)] = "s" if dx < 0 else ("S" if dx > 0 else "l")
	return _img(16, 16, g, {"b": "#6a6c7a", "B": "#a0a3b5", "s": "#e4e6f0", "S": "#7a7e94", "l": "#c8cad8"})

# ------------------------------------------------------------------ HUD icons
static func _ui_heart(col: String, dark: String, empty: bool, outline := true) -> Image:
	var g := {}
	Art._disc(g, 2.6, 2.6, 2.1, 2.1, "r")
	Art._disc(g, 6.4, 2.6, 2.1, 2.1, "r")
	for row in [[3, 1, 7], [4, 1, 7], [5, 2, 6], [6, 3, 5], [7, 4, 4]]:
		for x in range(row[1], row[2] + 1):
			g[Vector2i(x, row[0])] = "r"
	if empty:
		for p in g.keys():
			g[p] = "e"
	else:
		for p in g.keys():
			if p.x >= 5 and p.y >= 3:
				g[p] = "d"
		_put(g, [[2, 2]], "w")
	var img := _img(9, 9, g, {"r": col, "d": dark, "w": "#ffffff", "e": "#3a3448"}, outline)
	return img

static func _heart_loss(heart: Image, scale: float) -> Image:
	var glyph := Art.new_img(16, 9)
	glyph.blit_rect(heart, Rect2i(Vector2i.ZERO, heart.get_size()), Vector2i(7, 0))
	glyph.resize(roundi(glyph.get_width() * scale), roundi(glyph.get_height() * scale), Image.INTERPOLATE_NEAREST)
	var stamp := Art.new_img(glyph.get_width() + 4, glyph.get_height() + 4)
	# Only the heart has a soft, single-pixel edge. The minus has no backing.
	for y in glyph.get_height():
		for x in glyph.get_width():
			if glyph.get_pixel(x, y).a > 0.0:
				var center := Vector2i(x + 2, y + 2)
				for step in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
					stamp.set_pixelv(center + step, Color("#a823238c"))
	stamp.blit_rect_mask(glyph, glyph, Rect2i(Vector2i.ZERO, glyph.get_size()), Vector2i(2, 2))
	var minus_top := roundi(4 * scale)
	stamp.fill_rect(Rect2i(2, 2 + minus_top, roundi(6 * scale), roundi(6 * scale) - minus_top), Color(HEART_LOSS_RED))
	return stamp

static func _steel_nut() -> Image:
	var img := Art.new_img(10, 10)
	const PIXELS := [
		"..dddddd..",
		".dllhhhsd.",
		"dlhhhhsssd",
		"dlhh..sssd",
		"dlh....sdd",
		"dss....sdd",
		"dsss..ssdd",
		"dssssssddd",
		".dssddddd.",
		"..dddddd..",
	]
	const PAL := {"d":"#343940", "s":"#929aa3", "h":"#ccd1d7", "l":"#f0f2f4"}
	for y in 10:
		for x in 10:
			var ink: String = PIXELS[y][x]
			if ink != ".":
				Art.PX(img, x, y, PAL[ink])
	return img

static func _rock(palette := "normal") -> Image:
	var g := {}
	Art._disc(g, 5.0, 5.0, 4.0, 3.8, "r")
	for p in g.keys():
		if p.x + p.y >= 8:
			g[p] = "R"
	_put(g, [[3, 3], [4, 3], [3, 4]], "l")
	_put(g, [[6, 6]], "d")
	if palette == "gray":
		return _img(10, 10, g, {"r": "#bcbcbc", "R": "#888888", "l": "#eeeeee", "d": "#4b4b4b"})
	if palette == "yellow":
		return _img(10, 10, g, {"r": "#ffed5e", "R": "#ebbe29", "l": "#fff9bb", "d": "#967314"})
	return _img(10, 10, g, {"r": "#b8a090", "R": "#7a6252", "l": "#e0d0c0", "d": "#5a4636"})

static func _dino_spit() -> Image:
	var g := {}
	Art._disc(g, 5.0, 5.0, 4.0, 3.7, "g", "G")
	_put(g, [[1, 3], [2, 2], [8, 2], [9, 4], [2, 7]], "g")
	Art._disc(g, 4.5, 4.3, 2.1, 1.8, "h")
	_put(g, [[3, 3], [4, 3]], "l")
	return _img(10, 10, g, {"g": "#39db31", "G": "#178c32", "h": "#b8fa55", "l": "#efffc3"})

static func build(S: Dictionary) -> void:
	S["rock"] = _rock()
	S["baron_gray_rock"] = _rock("gray")
	S["mole_yellow_rock"] = _rock("yellow")
	S["dino_spit"] = _dino_spit()
	S["crimson_rock"] = _crimson_rock()
	S["fireball"] = _fireball()
	S["alley_meteor"] = _alley_meteor()
	S["snowball"] = _snowball()
	S["lava"] = _lava()
	S["lab_arc"] = LabArt.electric_plate()
	S["lab_orb"] = LabArt.orb()
	S["steel_nut"] = _steel_nut()
	S["nut"] = _acorn()
	S["gem"] = _gem()
	S["life_gem"] = _gem(true)
	S["heart"] = _heart()
	S["crate"] = _crate()
	S["door"] = _door()
	for gap in range(1, 16):
		S["door_%d" % gap] = _door(gap)
	S["spring"] = _spring()
	S["spike"] = _spike()
	S["ui_heart"] = _ui_heart("#ff5a7a", "#c8304e", false)
	S["ui_heart2"] = _ui_heart("#5ad0f8", "#2a88c0", false)
	S["ui_heart_empty"] = _ui_heart("", "", true)
	var heart_loss := _ui_heart(HEART_LOSS_RED, "#be1726", false, false)
	S["ui_heart_loss"] = _heart_loss(heart_loss, 1.0)
	S["ui_heart_loss_touch"] = _heart_loss(heart_loss, 1.5)
	# face icons cut from the idle frames (head and ears)
	for skin in ["hero", "hero2"]:
		if S.has(skin + "_idle_r"):
			S["ui_face_" + skin] = (S[skin + "_idle_r"] as Image).get_region(Rect2i(7, 0, 15, 13))
