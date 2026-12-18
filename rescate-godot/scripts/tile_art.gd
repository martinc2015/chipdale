# Polished level tiles: every cell picks a variant, darkens with depth, gets an outline and a
# rim light where it meets open air, and surfaces get lips (grass, snow) and small decorations.
# Built once per level into per-column draw lists, so a frame only blits what was prepared.
extends RefCounted
class_name TileArt

const OUT := Color("#1c1424")
const TILE := 16
# deeper cells fade toward a hue-shifted shadow, not plain black
const SHADE := {"forest": "#2a1a2e", "city": "#1e1432", "factory": "#181c2a", "mountain": "#3a4468", "fortress": "#12081a", "volcano": "#231922", "clocktower": "#182735", "lab": "#211732"}
const DEPTH := [0.0, 0.16, 0.3, 0.42]

static var _cache := {}

static func solid(ch: String) -> bool:
	return ch == "#" or ch == "="

static func _at(lvl: Dictionary, x: int, y: int) -> String:
	var w: int = lvl["width"]
	var h: int = lvl["height"]
	x = clampi(x, 0, w - 1)   # the level continues past its side borders
	if y < 0:
		return "."
	if y >= h:
		return "#" if solid(lvl["map"][h - 1][x]) else "."
	return lvl["map"][y][x]

# ------------------------------------------------------------------ cells
static func _variant(T: Dictionary, th: String, kind: String, v: int) -> Image:
	var key := "v|%s|%s|%d" % [th, kind, v]
	if _cache.has(key):
		return _cache[key]
	var img: Image = T[th + "_" + kind].duplicate()
	if v == 1 and th != "factory":
		img.flip_x()
	elif v == 2:
		_detail(img, th, kind)
	_cache[key] = img
	return img

# a few extra marks so repeated cells don't look stamped
static func _detail(img: Image, th: String, kind: String) -> void:
	var y0 := 8 if kind == "top" else 2
	match th:
		"forest":
			_px(img, [[3, y0 + 2], [4, y0 + 2], [3, y0 + 3]], "#9a9488")
			_px(img, [[3, y0 + 1], [4, y0 + 1]], "#c8c0b0")
			_px(img, [[11, y0 + 5], [12, y0 + 5]], "#4a2c14")
		"mountain":
			_px(img, [[5, y0 + 3], [6, y0 + 3], [7, y0 + 3]], "#3e4a5c")
			_px(img, [[5, y0 + 2], [6, y0 + 2], [7, y0 + 2]], "#8a9ab0")
		"factory":
			if kind != "brick":
				_px(img, [[6, 7], [7, 7], [8, 7], [9, 7]], "#2e343c")
				_px(img, [[6, 8], [7, 8], [8, 8], [9, 8]], "#7a8694")
		"city":
			_px(img, [[10, y0 + 3], [11, y0 + 3]], "#d07058")
		_:
			_px(img, [[12, y0 + 4], [13, y0 + 4], [12, y0 + 5]], "#4a7a3a")

static func _px(img: Image, pts: Array, col: String) -> void:
	var c := Color(col)
	for p in pts:
		if p[0] >= 0 and p[0] < img.get_width() and p[1] >= 0 and p[1] < img.get_height():
			img.set_pixel(p[0], p[1], c)

# Paint the material, never the hitbox. Kept on the cached tile images;
# the render loop still uses the same number of blits.
static func _material(img: Image, visuals: String) -> void:
	var tint := Color("#bf7f7b") if visuals == "rooftops" else Color("#5da5a0")
	var amount := 0.30 if visuals == "rooftops" else 0.40
	for y in img.get_height():
		for x in img.get_width():
			var c := img.get_pixel(x, y)
			if c.a > 0.0:
				var grade := c.lerp(tint, amount * (0.22 + c.get_luminance() * 0.9))
				img.set_pixel(x, y, Color(grade.r, grade.g, grade.b, c.a))


# Rolled zinc roofs and grating share the same collision tiles as the brick street.
static func _zinc(img: Image, kind: String, variant: int) -> void:
	var walkway := kind == "walkway"
	var soft := Color("#62777c") if walkway else Color("#52616f")
	var seam := Color("#293d47")
	var rim := Color("#9eafb1")
	var steel := Color("#75898d")
	for y in img.get_height():
		for x in img.get_width():
			if img.get_pixel(x, y).a <= 0.0:
				continue
			var color := soft
			if y == 0 or (y == 1 and kind in ["top", "walkway"]):
				color = rim
			elif y == img.get_height() - 1 or x == 15:
				color = seam
			elif walkway:
				color = steel if (x + 1) % 4 < 2 else seam
			else:
				if (x + variant * 2) % 8 == 1:
					color = steel
				elif (x + variant * 2) % 8 == 2:
					color = seam
				elif y == 12 and x in [4, 12]:
					color = rim
			img.set_pixel(x, y, color)


static func _surface_highlight(img: Image, v: int, accent: String) -> void:
	var tint := Color(accent)
	for i in range(1, 15):
		var c := img.get_pixel(i, 1)
		if c.a > 0.0:
			var weight := 0.43 if (i + v * 3) % 11 < 5 else 0.16
			img.set_pixel(i, 1, c.lerp(tint, weight))


# flags: 1 = open on the left, 2 = open on the right, 4 = open below
static func cell(T: Dictionary, th: String, kind: String, v: int, depth: int, flags: int, visual_theme := "") -> Image:
	var visuals := th if visual_theme.is_empty() else visual_theme
	var key := "c|%s|%s|%d|%d|%d|%s" % [th, kind, v, depth, flags, visuals]
	if _cache.has(key):
		return _cache[key]
	var img: Image = _variant(T, th, kind, v).duplicate()
	if visuals == "rooftops":
		_zinc(img, kind, v)
	elif visuals != th:
		_material(img, visuals)
	if depth == 0 and kind in ["top", "brick"]:
		_surface_highlight(img, v, Art.scene_accent(visuals))
	var shade := Color(SHADE.get(th, "#1c1424"))
	var t: float = DEPTH[clampi(depth, 0, 3)]
	if t > 0.0:
		for y in TILE:
			for x in TILE:
				var c := img.get_pixel(x, y)
				if c.a > 0.0:
					img.set_pixel(x, y, c.lerp(shade, t))
	for y in TILE:
		if flags & 1:
			_edge(img, 0, y, 0.78)
			_lit(img, 1, y, 0.18)
		if flags & 2:
			_edge(img, 15, y, 0.78)
			_lit(img, 14, y, -0.22)
	if flags & 4:
		for x in TILE:
			_edge(img, x, 15, 0.78)
			_lit(img, x, 14, -0.25)
	if kind == "top":
		# rounded top corners where the surface ends
		if flags & 1:
			img.set_pixel(0, 0, Color(0, 0, 0, 0)); img.set_pixel(1, 0, OUT); img.set_pixel(0, 1, OUT)
		if flags & 2:
			img.set_pixel(15, 0, Color(0, 0, 0, 0)); img.set_pixel(14, 0, OUT); img.set_pixel(15, 1, OUT)
	_cache[key] = img
	return img

static func _edge(img: Image, x: int, y: int, t: float) -> void:
	var c := img.get_pixel(x, y)
	if c.a > 0.0:
		img.set_pixel(x, y, c.lerp(OUT, t))

static func _lit(img: Image, x: int, y: int, amount: float) -> void:
	var c := img.get_pixel(x, y)
	if c.a <= 0.0:
		return
	img.set_pixel(x, y, c.lightened(amount) if amount > 0 else c.darkened(-amount))

# ------------------------------------------------------------------ surface lips
# drawn over the top edge of a surface cell (20 wide: 2px spill on each side)
static func lip(th: String, flags: int, v: int) -> Image:
	var key := "l|%s|%d|%d" % [th, flags, v]
	if _cache.has(key):
		return _cache[key]
	var img := Art.new_img(20, 8)
	var x0 := 2 if not (flags & 1) else 1
	var x1 := 18 if not (flags & 2) else 19
	match th:
		"forest":
			var dark := Color("#2e8a30"); var mid := Color("#58bc48"); var hi := Color("#a0e880")
			for x in range(x0, x1):
				var hh := 1 + (Art.spatial_hash(x + v * 20, 3, 5) % 3)
				for k in hh:
					img.set_pixel(x, 4 - k, mid if k < hh - 1 else hi)
				if img.get_pixel(x, 4 - hh).a == 0.0:
					img.set_pixel(x, 4 - hh, OUT)
			# grass hangs over open sides
			for side in [[1, 1], [2, 18]]:
				if flags & side[0]:
					var sx: int = side[1]
					for y in range(4, 8):
						img.set_pixel(sx, y, mid if y < 6 else dark)
					img.set_pixel(sx, 8 - 1, dark)
					img.set_pixel(sx + (-1 if sx < 10 else 1), 5, OUT)
					img.set_pixel(sx + (-1 if sx < 10 else 1), 6, OUT)
		"mountain":
			var snow := Color("#f4fbff"); var sh := Color("#c8dcf0")
			for x in range(x0, x1):
				var hh := 1 + (Art.spatial_hash(x / 3 + v * 7, 9, 2) % 2)
				for k in hh:
					img.set_pixel(x, 4 - k, snow)
				img.set_pixel(x, 4 - hh, OUT)
			for side in [[1, 1], [2, 18]]:
				if flags & side[0]:
					var sx: int = side[1]
					for y in range(4, 8):
						img.set_pixel(sx, y, snow if y < 7 else sh)
					img.set_pixel(sx + (-1 if sx < 10 else 1), 5, OUT)
					img.set_pixel(sx + (-1 if sx < 10 else 1), 6, OUT)
		_:
			for x in range(x0 + (1 if flags & 1 else 0), x1 - (1 if flags & 2 else 0)):
				img.set_pixel(x, 3, OUT)
			if th == "fortress" and v == 2:
				for p in [[6, 3], [7, 2], [8, 3], [7, 3]]:
					img.set_pixel(p[0], p[1], Color("#4a7a3a"))
				img.set_pixel(7, 1, OUT); img.set_pixel(6, 2, OUT); img.set_pixel(8, 2, OUT)
	_cache[key] = img
	return img

# ------------------------------------------------------------------ small decorations
static func _spr(w: int, h: int, g: Dictionary, pal: Dictionary) -> Image:
	Art._outline(g)
	var img := Art.new_img(w, h)
	for p in g:
		if p.x >= 0 and p.x < w and p.y >= 0 and p.y < h:
			img.set_pixel(p.x, p.y, OUT if g[p] == "o" else Color(pal[g[p]]))
	return img

static func _put(g: Dictionary, pts: Array, key: String) -> void:
	for p in pts:
		g[Vector2i(p[0], p[1])] = key

static func decos(th: String) -> Array:
	var key := "d|" + th
	if _cache.has(key):
		return _cache[key]
	var out := []
	match th:
		"forest":
			for petal in ["#ff6a8a", "#ffd85a", "#f8f8f8"]:
				var g := {}
				Art._rect(g, 4, 4, 1, 5, "s")
				_put(g, [[4, 2], [3, 3], [5, 3], [4, 4]], "p")
				_put(g, [[5, 6], [6, 5]], "s")
				_put(g, [[4, 3]], "c")
				out.append(_spr(10, 10, g, {"s": "#3a9a3a", "p": petal, "c": "#ffb030" if petal != "#ffd85a" else "#c86020"}))
			var m := {}
			Art._disc(m, 4.5, 4.0, 3.6, 2.4, "r", "R")
			Art._rect(m, 3, 5, 3, 4, "w")
			_put(m, [[3, 3], [6, 3]], "d")
			out.append(_spr(10, 10, m, {"r": "#e04838", "R": "#a02818", "w": "#f0e0c8", "d": "#ffffff"}))
			var pb := {}
			Art._disc(pb, 4.5, 7.0, 3.2, 1.8, "g", "G")
			_put(pb, [[3, 6]], "l")
			out.append(_spr(10, 10, pb, {"g": "#9a9488", "G": "#6a6458", "l": "#d0c8b8"}))
		"mountain":
			var r := {}
			Art._disc(r, 4.5, 7.0, 3.6, 2.2, "g", "G")
			Art._rect(r, 2, 5, 5, 1, "s")
			out.append(_spr(10, 10, r, {"g": "#6a7a90", "G": "#4a566c", "s": "#f4fbff"}))
			var ic := {}
			_put(ic, [[4, 3], [3, 4], [4, 4], [5, 4], [3, 5], [4, 5], [5, 5], [3, 6], [4, 6], [5, 6], [4, 7], [4, 8]], "c")
			_put(ic, [[3, 5], [3, 6]], "l")
			out.append(_spr(10, 10, ic, {"c": "#7ad0f0", "l": "#e0f8ff"}))
			var pine := {}
			for k in 3:
				Art._rect(pine, 4 - k, 3 + k * 2, 1 + k * 2, 2, "p")
			Art._rect(pine, 4, 9, 1, 1, "t")
			_put(pine, [[4, 3], [3, 5], [5, 7]], "s")
			out.append(_spr(10, 10, pine, {"p": "#2e6a50", "t": "#6a4424", "s": "#f4fbff"}))
		"city":
			var cap := {}
			Art._disc(cap, 4.5, 7.5, 3.0, 1.6, "r", "R")
			_put(cap, [[3, 7]], "w")
			out.append(_spr(10, 10, cap, {"r": "#d83a30", "R": "#8a1c18", "w": "#f8f0e0"}))
			var pap := {}
			Art._disc(pap, 4.5, 7.0, 3.0, 2.0, "w", "W")
			_put(pap, [[4, 6], [5, 7]], "W")
			out.append(_spr(10, 10, pap, {"w": "#e8e4d8", "W": "#a8a498"}))
			var lf := {}
			_put(lf, [[3, 7], [4, 7], [5, 6], [4, 8]], "y")
			_put(lf, [[2, 8], [6, 6], [3, 8], [5, 7]], "Y")
			out.append(_spr(10, 10, lf, {"y": "#f0a040", "Y": "#b86020"}))
		"clocktower":
			var cog := {}
			Art._disc(cog, 4.5, 6.0, 3.1, 2.9, "b", "B")
			_put(cog, [[4, 2], [1, 5], [7, 4], [5, 8]], "b")
			_put(cog, [[4, 6], [5, 6]], "d")
			out.append(_spr(10, 10, cog, {"b": "#be8e57", "B": "#644947", "d": "#333c44"}))
		"factory":
			var bolt := {}
			Art._disc(bolt, 4.5, 7.0, 3.0, 2.0, "m", "M")
			_put(bolt, [[4, 6], [5, 6]], "d")
			out.append(_spr(10, 10, bolt, {"m": "#a8b4c0", "M": "#5a646e", "d": "#2e343c"}))
			var sp := {}
			for k in 3:
				Art._rect(sp, 3, 4 + k * 2, 4, 1, "s")
			_put(sp, [[3, 5], [6, 7], [3, 9]], "S")
			out.append(_spr(10, 11, sp, {"s": "#c8c8d0", "S": "#7a7a88"}))
			var oil := {}
			Art._disc(oil, 4.5, 8.0, 3.8, 1.2, "k")
			out.append(_spr(10, 10, oil, {"k": "#2a2a36"}))
		_:
			var rb := {}
			Art._disc(rb, 3.0, 7.5, 2.4, 1.6, "g", "G")
			Art._disc(rb, 6.5, 8.0, 2.0, 1.2, "g", "G")
			out.append(_spr(10, 10, rb, {"g": "#7a6a86", "G": "#4a3e5a"}))
			var mush := {}
			Art._disc(mush, 4.5, 5.0, 3.0, 2.0, "p", "P")
			Art._rect(mush, 4, 6, 1, 3, "w")
			_put(mush, [[3, 4]], "l")
			out.append(_spr(10, 10, mush, {"p": "#a050c8", "P": "#6a2a8a", "w": "#d8c8e0", "l": "#e0a0ff"}))
	_cache[key] = out
	return out

# ------------------------------------------------------------------ platforms
# l / r: this cell ends the platform on that side (gets an outlined, rounded cap)
static func plat(T: Dictionary, th: String, l: bool, r: bool, visual_theme := "") -> Image:
	var visuals := th if visual_theme.is_empty() else visual_theme
	var key := "p|%s|%s|%s|%s" % [th, l, r, visuals]
	if _cache.has(key):
		return _cache[key]
	var img: Image = T[th + "_plat"].duplicate()
	if visuals == "rooftops":
		_zinc(img, "walkway", 0)
	elif visuals != th:
		_material(img, visuals)
	if img.get_height() > 1:
		_surface_highlight(img, 1, Art.scene_accent(visuals))
	var w := img.get_width()
	var h := img.get_height()
	if l:
		for y in h:
			img.set_pixel(0, y, Color(0, 0, 0, 0))
	if r:
		for y in h:
			img.set_pixel(w - 1, y, Color(0, 0, 0, 0))
	# outline every transparent pixel touching the plank; the sides tile seamlessly unless capped
	var add := []
	for y in h:
		for x in w:
			if img.get_pixel(x, y).a > 0.0:
				continue
			var n := false
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var q: Vector2i = Vector2i(x, y) + d
				if q.x < 0 or q.x >= w or q.y < 0 or q.y >= h:
					continue
				if img.get_pixel(q.x, q.y).a > 0.0 and img.get_pixel(q.x, q.y) != OUT:
					n = true
			if n:
				add.append(Vector2i(x, y))
	for p in add:
		img.set_pixel(p.x, p.y, OUT)
	# round the capped corners
	for side in [[l, 0, 1], [r, w - 1, -1]]:
		if not side[0]:
			continue
		var cx: int = side[1]
		var top := -1
		var bot := -1
		for y in h:
			if img.get_pixel(cx, y) == OUT:
				if top < 0:
					top = y
				bot = y
		if top >= 0:
			img.set_pixel(cx, top, Color(0, 0, 0, 0))
			img.set_pixel(cx, bot, Color(0, 0, 0, 0))
			img.set_pixel(cx + side[2], top, OUT)
			img.set_pixel(cx + side[2], bot, OUT)
	_cache[key] = img
	return img

# ------------------------------------------------------------------ special tiles
static func special(ch: String) -> Image:
	var key := "s|" + ch
	if _cache.has(key):
		return _cache[key]
	var g := {}
	var img: Image
	match ch:
		"&":
			# leafy bush, 22x18, drawn at (x - 3, y - 2)
			Art._disc(g, 6.0, 12.0, 5.5, 5.0, "g", "G")
			Art._disc(g, 15.0, 12.0, 6.0, 5.0, "g", "G")
			Art._disc(g, 10.5, 8.0, 6.0, 5.5, "g", "G")
			Art._rect(g, 2, 13, 18, 4, "G")
			_put(g, [[8, 5], [9, 4], [10, 4], [11, 4], [4, 9], [5, 8], [14, 9], [15, 8], [16, 8]], "l")
			_put(g, [[7, 11], [12, 13], [17, 12], [4, 14]], "d")
			img = _spr(22, 18, g, {"g": "#3ea04a", "G": "#24763a", "l": "#7ad86a", "d": "#1c5a2c"})
		"*":
			# tall flower, 10x18, drawn at (x + 3, y - 2)
			Art._rect(g, 4, 8, 1, 10, "s")
			_put(g, [[5, 12], [6, 11], [3, 14], [2, 13]], "s")
			Art._disc(g, 4.5, 5.0, 3.5, 3.5, "p", "P")
			Art._disc(g, 4.5, 5.0, 1.4, 1.4, "c")
			_put(g, [[3, 3]], "l")
			img = _spr(10, 18, g, {"s": "#2a8a3a", "p": "#ff6a8a", "P": "#c83a60", "c": "#ffd85a", "l": "#ffd0dc"})
		_:
			# grass tuft, 16x10, drawn at (x, y + 6)
			# blades [x, height, lean]: the tips bend outward
			for b in [[2, 4, -1], [5, 7, -1], [8, 5, 0], [11, 8, 1], [13, 4, 1]]:
				for k in b[1]:
					var bx: int = b[0] + (b[2] if k >= b[1] - 2 else 0)
					g[Vector2i(bx, 9 - k)] = "g" if k < b[1] - 2 else "l"
			img = _spr(16, 10, g, {"g": "#3aa84a", "l": "#7ad86a"})
	_cache[key] = img
	return img

# fully opaque images can be copied instead of blended (about 20x cheaper)
static var _opaque := {}

static func opaque(img: Image) -> bool:
	var id := img.get_instance_id()
	if _opaque.has(id):
		return _opaque[id]
	var ok := true
	for y in img.get_height():
		for x in img.get_width():
			if img.get_pixel(x, y).a < 1.0:
				ok = false
				break
		if not ok:
			break
	_opaque[id] = ok
	return ok

# ------------------------------------------------------------------ per-level draw lists
# Returns {"cells": [[img, x, y], ...] per column, "over": [...] per column}
static func build_level(lvl: Dictionary, T: Dictionary, S: Dictionary) -> Dictionary:
	var th: String = lvl["theme"]
	var visuals := Art.scene_theme(lvl)
	var w: int = lvl["width"]
	var h: int = lvl["height"]
	var cells := []
	var over := []
	var ds: Array = decos(th)
	for tx in w:
		var col := []
		var ov := []
		for ty in range(0, h + 3):
			var ch := _at(lvl, tx, ty)
			var x := tx * TILE
			var y := ty * TILE
			if solid(ch):
				var kind := "brick" if ch == "=" and th != "city" else "fill"
				var depth := 0
				while depth < 3 and solid(_at(lvl, tx, ty - depth - 1)):
					depth += 1
				if depth == 0:
					kind = "top" if (ch == "#" or th == "city") else kind
				var flags := 0
				if not solid(_at(lvl, tx - 1, ty)):
					flags |= 1
				if not solid(_at(lvl, tx + 1, ty)):
					flags |= 2
				if not solid(_at(lvl, tx, ty + 1)):
					flags |= 4
				var v := Art.spatial_hash(tx, ty, 1) % 3
				var ci := cell(T, th, kind, v, mini(depth, 3) if kind != "top" else 0, flags, visuals)
				col.append([ci, x, y, opaque(ci)])
				if depth == 0:
					ov.append([lip(th, flags & 3, Art.spatial_hash(tx, ty, 2) % 3), x - 2, y - 4])
					var r := Art.spatial_hash(tx, ty, 3)
					if r < 260 and flags & 3 == 0 and ty > 0 and not "SNGHCEBAMJXFLV&*^".contains(_at(lvl, tx, ty - 1)):
						ov.append([ds[Art.spatial_hash(tx, ty, 4) % ds.size()], x + 1 + (r % 6), y - 9])
			else:
				match ch:
					"P", "-":
						var l := not (_at(lvl, tx - 1, ty) in ["P", "-"])
						var rr := not (_at(lvl, tx + 1, ty) in ["P", "-"])
						if tx == 0:
							l = false
						if tx == w - 1:
							rr = false
						col.append([plat(T, th, l, rr, visuals), x, y - 4, false])
					"S":
						var hazard := "lava" if th == "volcano" else ("lab_arc" if th == "lab" else "spike")
						col.append([S[hazard], x, y, false])
					"&": ov.append([special("&"), x - 3, y - 2])
					"*": ov.append([special("*"), x + 3, y - 2])
					"^": ov.append([special("^"), x, y + 6])
		cells.append(col)
		over.append(ov)
	return {"cells": cells, "over": over}
