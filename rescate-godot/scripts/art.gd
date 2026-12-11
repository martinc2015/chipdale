# Pixel art: sprite sheets built from GameData maps, procedural objects/tiles, and the
# parallax backgrounds with giant everyday props. Everything paints into Images.
extends RefCounted
class_name Art

const W := 384
const H := 224

static var _cc := {}

static func C(s: String) -> Color:
	var c = _cc.get(s)
	if c == null:
		c = Color(s)
		_cc[s] = c
	return c

static func R(img: Image, x: float, y: float, w: float, h: float, col: String) -> void:
	if w <= 0 or h <= 0:
		return
	img.fill_rect(Rect2i(int(round(x)), int(round(y)), int(round(w)), int(round(h))), C(col))

static func PX(img: Image, x: int, y: int, col: String) -> void:
	img.set_pixel(x, y, C(col))

static func new_img(w: int, h: int) -> Image:
	var img := Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	return img

static func dithered_gradient(size: Vector2i, colors: Array) -> Image:
	const BAYER := [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]
	var stripe := Image.create_empty(4, size.y, false, Image.FORMAT_RGBA8)
	var palette := colors.map(C)
	var steps := palette.size() - 1
	for y in size.y:
		var position := float(y) / size.y * steps
		var index := mini(int(position), steps - 1)
		var blend := position - index
		for x in 4:
			var threshold: float = (BAYER[(y % 4) * 4 + x] + 0.5) / 16.0
			stripe.set_pixel(x, y, palette[index + 1] if blend > threshold else palette[index])
	var img := Image.create_empty(size.x, size.y, false, Image.FORMAT_RGBA8)
	var stripe_rect := Rect2i(0, 0, 4, size.y)
	for x in range(0, size.x, 4):
		img.blit_rect(stripe, stripe_rect, Vector2i(x, 0))
	return img

static func flipped(img: Image) -> Image:
	var f := img.duplicate()
	f.flip_x()
	return f

# ------------------------------------------------------------------ sprites
static func make_pause_dither(width: int, height: int) -> Image:
	var dith := new_img(width, height)
	for y in height:
		var x := y & 1
		while x < width:
			dith.set_pixel(x, y, Color(0, 0, 0, 1))
			x += 2
	return dith

static func build_sprites() -> Dictionary:
	var S := {}
	build_heroes(S)
	EnemyArt.build(S)
	BossArt.build(S)
	ItemArt.build(S)
	return S

static func build_tiles() -> Dictionary:
	var T := {}
	Scenery.build_tiles(T)
	return T

# ------------------------------------------------------------------ backgrounds
static func draw_parallax(img: Image, theme: String, cam_x: float, t: float) -> void:
	Backdrop.draw_back(img, theme, cam_x, t)
	Scenery.props(img, theme, -cam_x * 0.5, t)
	Backdrop.draw_front(img, theme, cam_x, t)

static func route_sign(img: Image, x: int, y: int) -> void:
	R(img, x + 7, y + 4, 2, 12, "#6a3a14")
	R(img, x, y - 6, 16, 11, "#c88848")
	R(img, x, y + 4, 16, 1, "#8a5028")
	R(img, x + 7, y - 4, 2, 7, "#f8f8f8"); R(img, x + 5, y - 2, 6, 1, "#f8f8f8"); R(img, x + 6, y - 3, 4, 1, "#f8f8f8")

# ------------------------------------------------------------------ big heroes (24x24)
# Two original field mice drawn from parts (head, ears, body, scarf, tail, feet, arms),
# so every animation frame stays consistent. Facing right; flipped for left.
const HERO_PALS := {
	"hero": {"o": "#1c1424", "f": "#a8a8c0", "F": "#70708c", "b": "#f0e8e0", "i": "#f4a0b8", "s": "#f88c30", "S": "#b85418",
		"k": "#101018", "w": "#ffffff", "n": "#e8607a", "h": "#7a3c24", "t": "#d890a4", "c": "#f8c8c8",
		"v": "#437bc8", "V": "#28467c", "u": "#81b3ec", "j": "#e8be72"},
	"hero2": {"o": "#1c1424", "f": "#e0b878", "F": "#ac8448", "b": "#fff4e0", "i": "#f4a0b8", "s": "#30c8b8", "S": "#168c80",
		"k": "#101018", "w": "#ffffff", "n": "#e8607a", "h": "#5c3c90", "t": "#e8a8a0", "c": "#f8c8c0",
		"v": "#a268b5", "V": "#5d3a76", "u": "#d7a8e1", "j": "#e8be72"},
}

static func _disc(g: Dictionary, cx: float, cy: float, rx: float, ry: float, key: String, shade := "") -> void:
	for y in range(int(floor(cy - ry)) - 1, int(ceil(cy + ry)) + 1):
		for x in range(int(floor(cx - rx)) - 1, int(ceil(cx + rx)) + 1):
			var dx := (x + 0.5 - cx) / rx
			var dy := (y + 0.5 - cy) / ry
			if dx * dx + dy * dy <= 1.0:
				g[Vector2i(x, y)] = shade if shade != "" and (dy > 0.5 or dx < -0.6) else key

static func _rect(g: Dictionary, x: int, y: int, w: int, h: int, key: String) -> void:
	for yy in range(y, y + h):
		for xx in range(x, x + w):
			g[Vector2i(xx, yy)] = key

static func _outline(g: Dictionary) -> void:
	var add := {}
	for p in g:
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var q: Vector2i = p + d
			if not g.has(q):
				add[q] = true
	for q in add:
		g[q] = "o"

# Paint the jacket body only on torso pixels, before the sleeves and scarf are layered in.
static func _jacket_torso(g: Dictionary, top: int, bottom: int) -> void:
	for y in range(top, bottom):
		for x in range(7, 17):
			var p := Vector2i(x, y)
			var torso: String = g.get(p, "")
			if torso not in ["f", "F", "b"] or (torso == "b" and x in [13, 14]):
				continue
			if y == bottom - 1 or x <= 8 or torso == "F":
				g[p] = "V"
			elif x == 12 and y < bottom - 2:
				g[p] = "u"
			else:
				g[p] = "v"
	var button := Vector2i(11, bottom - 3)
	if g.get(button) == "v":
		g[button] = "j"

# pose: legs [front dx, front dy, back dx, back dy], body bob, crouch, arms, eyes, scarf, tail phase
static func _mouse(pal: Dictionary, legs: Array, bob: int, crouch: bool, arms: String, eyes: String, scarf: String, tail: int) -> Image:
	var g := {}
	var dy := bob + (4 if crouch else 0)
	# back foot and leg
	_rect(g, 7 + legs[2], 20 + legs[3], 2, 2, "F")
	_rect(g, 6 + legs[2], 21 + legs[3], 4, 2, "h")
	if arms == "up":
		_rect(g, 6, dy, 2, 2, "F")
		_rect(g, 6, 2 + dy, 2, 3, "V")
	if arms == "out":
		_rect(g, 3, 12 + dy, 1, 2, "F")
		_rect(g, 4, 12 + dy, 3, 2, "V")
	# body
	if crouch:
		_disc(g, 11.5, 17.5 + bob, 5.5, 3.8, "f", "F")
	else:
		_disc(g, 11.5, 15.5 + dy, 4.6, 4.8, "f", "F")
	_disc(g, 13.2, 16.5 + dy - (1 if crouch else 0), 2.4, 3.0 if not crouch else 2.2, "b")
	_jacket_torso(g, 15 + bob if crouch else 12 + dy, 21 + bob if crouch else 20 + dy)
	# front foot and leg
	_rect(g, 12 + legs[0], 20 + legs[1], 2, 2, "f")
	_rect(g, 12 + legs[0], 21 + legs[1], 5, 2, "h")
	# ears
	var ey := 3.0 + dy + (1.0 if crouch else 0.0)
	_disc(g, 9.6, ey, 2.9, 2.9, "F")
	_disc(g, 9.8, ey + 0.2, 1.5, 1.5, "i")
	# head and snout
	_disc(g, 13.8, 7.6 + dy, 5.0, 4.4, "f", "F")
	_disc(g, 18.6, 8.6 + dy, 2.8, 2.0, "f")
	_disc(g, 14.8, ey - 0.4, 3.1, 3.1, "f")
	_disc(g, 15.0, ey - 0.2, 1.7, 1.7, "i")
	# scarf band
	_rect(g, 9, 11 + dy, 9, 1, "s")
	_rect(g, 9, 12 + dy, 8, 1, "S")
	# Front sleeves follow the existing poses and leave the paws exposed.
	if arms == "side":
		_rect(g, 15, 14 + dy, 2, 2, "V")
		_rect(g, 15, 16 + dy, 2, 1, "u")
		_rect(g, 15, 17 + dy, 2, 1, "b")
	elif arms == "up":
		_rect(g, 18, dy, 2, 2, "b")
		_rect(g, 18, 2 + dy, 2, 1, "u")
		_rect(g, 18, 3 + dy, 2, 2, "v")
	elif arms == "throw":
		_rect(g, 15, 13 + dy, 4, 2, "v")
		_rect(g, 19, 13 + dy, 1, 2, "u")
		_rect(g, 20, 13 + dy, 2, 2, "b")
	elif arms == "out":
		_rect(g, 16, 12 + dy, 2, 2, "v")
		_rect(g, 18, 12 + dy, 1, 2, "u")
		_rect(g, 19, 12 + dy, 1, 2, "f")
	# scarf end trailing behind, drawn before the outline so it gets one
	match scarf:
		"wave0":
			_rect(g, 5, 11 + dy, 4, 2, "s"); _rect(g, 2, 12 + dy, 3, 2, "S")
		"wave1":
			_rect(g, 5, 12 + dy, 4, 2, "s"); _rect(g, 2, 11 + dy, 3, 2, "S")
		"up":
			_rect(g, 6, 9 + dy, 3, 2, "s"); _rect(g, 4, 7 + dy, 3, 2, "S")
		_:
			_rect(g, 7, 13 + dy, 2, 4, "S")
	_outline(g)
	# details without outline: eye, nose, cheek, mouth
	if eyes == "x":
		for p in [Vector2i(15, 5), Vector2i(17, 5), Vector2i(16, 6), Vector2i(15, 7), Vector2i(17, 7)]:
			g[p + Vector2i(0, dy)] = "k"
	elif eyes == "shut":
		_rect(g, 15, 6 + dy, 3, 1, "k")
	else:
		_rect(g, 15, 5 + dy, 2, 3, "k")
		g[Vector2i(16, 5 + dy)] = "w"
	_rect(g, 21, 7 + dy, 1, 2, "n")
	g[Vector2i(20, 7 + dy)] = "n"
	g[Vector2i(16, 10 + dy)] = "c"
	g[Vector2i(17, 10 + dy)] = "c"
	g[Vector2i(19, 10 + dy)] = "o"
	# tail: thin curl behind, no outline
	var tails := [
		[Vector2i(6, 19), Vector2i(5, 19), Vector2i(4, 20), Vector2i(3, 20), Vector2i(2, 19), Vector2i(1, 18), Vector2i(1, 17), Vector2i(2, 16)],
		[Vector2i(6, 19), Vector2i(5, 20), Vector2i(4, 20), Vector2i(3, 21), Vector2i(2, 21), Vector2i(1, 20), Vector2i(0, 19), Vector2i(0, 18)],
		[Vector2i(6, 18), Vector2i(5, 18), Vector2i(4, 17), Vector2i(3, 16), Vector2i(2, 15), Vector2i(2, 14), Vector2i(3, 13), Vector2i(4, 13)],
	]
	for p in tails[tail]:
		var q: Vector2i = p + Vector2i(0, bob)
		if not g.has(q):
			g[q] = "t"
	var img := new_img(24, 24)
	for p in g:
		if p.x >= 0 and p.x < 24 and p.y >= 0 and p.y < 24:
			img.set_pixel(p.x, p.y, C(pal[g[p]]))
	return img

static func build_heroes(S: Dictionary) -> void:
	var stand := [0, 0, 0, 0]
	var runs := [[3, -1, -3, 0], [1, 0, -1, -2], [-2, 0, 2, -1], [0, -2, 0, 0]]
	for skin in HERO_PALS:
		var pal: Dictionary = HERO_PALS[skin]
		var frames := {}
		for hold in [false, true]:
			var pre := "hold" if hold else ""
			var arms := "up" if hold else "side"
			frames[pre + "idle"] = _mouse(pal, stand, 0, false, arms, "open", "hang", 0)
			frames[pre + "idle2"] = _mouse(pal, stand, 1, false, arms, "open", "hang", 1)
			for i in 4:
				frames[pre + "run%d" % (i + 1)] = _mouse(pal, runs[i], -1 if i % 2 == 1 else 0, false, arms, "open", "wave%d" % (i % 2), i % 2)
			frames[pre + "jump"] = _mouse(pal, [2, -3, -1, -2], 0, false, "up" if hold else "throw", "open", "wave0", 2)
			frames[pre + "fall"] = _mouse(pal, [2, 0, -2, 0], 0, false, "up" if hold else "out", "open", "up", 2)
			frames[pre + "crouch"] = _mouse(pal, stand, 0, true, arms if hold else "side", "open", "hang", 1)
		frames["blink"] = _mouse(pal, stand, 0, false, "side", "shut", "hang", 0)
		frames["hurt"] = _mouse(pal, [2, -2, -2, -2], 0, false, "out", "x", "up", 2)
		frames["throw"] = _mouse(pal, stand, 0, false, "throw", "open", "wave0", 0)
		for f in frames:
			S["%s_%s_r" % [skin, f]] = frames[f]
			S["%s_%s_l" % [skin, f]] = flipped(frames[f])
