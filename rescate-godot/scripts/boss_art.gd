# Boss sprites (40x40, original designs). Built from shapes with an automatic outline.
# Two walking frames each; facing right, "l" keys are mirrored.
extends RefCounted
class_name BossArt

const OUT := "#1c1424"
const SZ := 40

static func _img(g: Dictionary, pal: Dictionary) -> Image:
	var img := Art.new_img(SZ, SZ)
	var rims := Art.rim_palette(pal, OUT)
	for p in g:
		if p.x >= 0 and p.x < SZ and p.y >= 0 and p.y < SZ:
			var key: String = g[p]
			var rim: bool = key != "o" and p.x < 20 and g.get(p + Vector2i.UP) == "o"
			img.set_pixel(p.x, p.y, rims[key] if rim else Art.C(OUT if key == "o" else pal[key]))
	return img

static func _px(g: Dictionary, pts: Array, key: String) -> void:
	for p in pts:
		g[Vector2i(p[0], p[1])] = key

static func _d(g: Dictionary, cx: float, cy: float, rx: float, ry: float, k: String, sh := "") -> void:
	Art._disc(g, cx, cy, rx, ry, k, sh)

static func _r(g: Dictionary, x: int, y: int, w: int, h: int, k: String) -> void:
	Art._rect(g, x, y, w, h, k)

# two feet that step in turn
static func _feet(g: Dictionary, f: int, xb: int, xf: int, w: int, k: String, leg := "", top := 33) -> void:
	var a := 1 if f == 0 else 0
	var b := 1 - a
	if leg != "":
		_r(g, xb + 1, top, w - 2, 36 - top - a, leg)
		_r(g, xf + 1, top, w - 2, 36 - top - b, leg)
	_r(g, xb - 1, 36 - a, w + 1, 3, k)
	_r(g, xf, 36 - b, w + 2, 3, k)

static func _eye(g: Dictionary, x: int, y: int, angry := true) -> void:
	_r(g, x, y, 3, 3, "w")
	_r(g, x + 1, y + 1, 2, 2, "k")
	if angry:
		_px(g, [[x - 1, y - 2], [x, y - 1], [x + 1, y - 1], [x + 2, y - 1], [x + 3, y]], "k")

# ------------------------------------------------------------------ the ten bosses
static func mole(f: int) -> Image:
	var pal := {"f": "#4a4058", "F": "#2e2838", "p": "#f4a0a8", "P": "#c06878", "y": "#f8c828", "Y": "#c08a10", "l": "#fff8c0",
		"w": "#ffffff", "k": "#101018", "n": "#e05070", "c": "#f8f0e0"}
	var g := {}
	_feet(g, f, 9, 22, 7, "P")
	_d(g, 19, 24, 14, 12, "f", "F")
	_d(g, 27, 26, 4, 3, "p", "P")                        # snout
	_d(g, 9 + f, 27, 5, 4, "p", "P"); _d(g, 31 - f, 30, 5, 4, "p", "P")   # big digging claws
	_d(g, 19, 10, 11, 6, "y", "Y")                       # miner helmet
	_r(g, 8, 14, 23, 2, "Y")
	_d(g, 29, 9, 3, 3, "l")                               # lamp
	Art._outline(g)
	_eye(g, 21, 18); _eye(g, 27, 18)
	_px(g, [[30, 24], [31, 24]], "n")
	for cx in [5, 7, 9, 28, 30, 32]:
		_px(g, [[cx, 31 if cx < 20 else 34]], "c")
	_px(g, [[33, 8], [34, 8], [35, 7], [36, 7], [33, 10], [35, 11]], "l")
	return _img(g, pal)

static func lizard(f: int) -> Image:
	var pal := {"g": "#68c858", "G": "#2e8a3a", "w": "#ffffff", "k": "#101018",
		"h": "#b8f0a0", "b": "#a6d875"}
	var g := {}
	# tail sweeping behind
	for i in 9:
		_d(g, 9 - i, 29 - (i * i) / 10.0 + f, 3.2 - i * 0.25, 3.0 - i * 0.22, "g", "G")
	_feet(g, f, 12, 24, 6, "G", "G", 31)
	_d(g, 20, 25, 11, 8, "g", "G")
	_d(g, 30, 17, 7, 6, "g", "G")                         # head
	_r(g, 30, 20, 8, 3, "g")                              # jaw
	_d(g, 24, 27, 6, 5, "b")                              # belly
	_d(g, 26, 24 + f, 4, 2, "G")                          # short forearm
	_d(g, 28, 24 + f, 2, 1, "g")
	Art._outline(g)
	_eye(g, 31, 14)
	_px(g, [[36, 21], [37, 21]], "k")
	_px(g, [[34, 23], [35, 23], [36, 23]], "w")
	_px(g, [[22, 30], [25, 32], [12, 23]], "h")
	return _img(g, pal)

static func robot(f: int) -> Image:
	var pal := {"m": "#a8b8d0", "M": "#607088", "d": "#384458", "s": "#1a2a3a", "c": "#78f0f8", "r": "#e04040", "y": "#f8d040", "w": "#ffffff", "k": "#101018"}
	var g := {}
	# spring legs
	for i in 4:
		_r(g, 12 + (i % 2) * 2, 27 + i * 2 + f, 6, 1, "M")
		_r(g, 24 - (i % 2) * 2, 27 + i * 2 + (1 - f), 6, 1, "M")
	_r(g, 10, 36, 10, 3, "d"); _r(g, 22, 36, 10, 3, "d")
	_r(g, 8, 12, 26, 15, "m")                             # body box
	_r(g, 8, 24, 26, 3, "M")
	_r(g, 11, 3, 20, 10, "m")                             # head box
	_r(g, 20, 0, 2, 3, "M")
	_r(g, 3, 15, 5, 3, "M"); _r(g, 34, 15 - f, 5, 3, "M")  # arms
	Art._outline(g)
	_r(g, 13, 5, 16, 6, "s")                              # screen face
	_r(g, 15, 6, 3, 3, "c"); _r(g, 24, 6, 3, 3, "c")
	_px(g, [[14, 5], [17, 6], [25, 6], [28, 5]], "c")
	_r(g, 18, 9, 6, 1, "c")
	_r(g, 12, 15, 8, 6, "d"); _px(g, [[14, 17], [16, 17], [14, 19]], "r"); _px(g, [[17, 19]], "y")
	_px(g, [[20, 0], [21, 0]], "r" if f == 0 else "y")
	return _img(g, pal)

static func crow(f: int) -> Image:
	var pal := {"b": "#485878", "B": "#202838", "a": "#f8b030", "A": "#c07010", "m": "#f8f8f8", "s": "#c8a060", "S": "#8a6a30",
		"w": "#ffffff", "k": "#101018"}
	var g := {}
	_r(g, 15, 30, 2, 6, "A"); _r(g, 23, 30, 2, 6, "A")
	_r(g, 12 - f, 36, 7, 2, "A"); _r(g, 21 + f, 36, 7, 2, "A")
	_d(g, 7, 24, 8, 7, "s", "S")                          # loot sack on the back
	_r(g, 5, 15, 4, 3, "S")
	_d(g, 19, 23, 11, 10, "b", "B")
	_d(g, 22, 11, 8, 7, "b", "B")
	_d(g, 14 - f, 21 - f * 3, 6, 9, "B")                  # wing
	_r(g, 30, 10, 7, 3, "a"); _r(g, 30, 13, 5, 2, "A")   # beak
	_r(g, 2, 20 - f, 6, 3, "B")                           # tail feathers
	Art._outline(g)
	_r(g, 18, 8, 12, 4, "k")                              # thief mask
	_r(g, 24, 8, 3, 3, "w"); _px(g, [[25, 9], [26, 9]], "k")
	_px(g, [[18, 7], [17, 6], [16, 6]], "k")
	_px(g, [[6, 25], [8, 27], [9, 23]], "S")
	_px(g, [[7, 22]], "a")
	return _img(g, pal)

static func rat(f: int) -> Image:
	var pal := {"r": "#a89880", "R": "#685848", "p": "#e88898", "P": "#b05868", "b": "#d83a30", "B": "#982018", "m": "#a8b0c0", "M": "#5a6478",
		"w": "#ffffff", "k": "#101018", "t": "#f8d0c8"}
	var g := {}
	_feet(g, f, 11, 23, 6, "P")
	_d(g, 18, 25, 12, 10, "r", "R")
	_d(g, 28, 14, 7, 6, "r", "R")
	_d(g, 35, 16, 3, 2, "r")                             # long snout
	_d(g, 23, 6, 4, 4, "r", "R"); _d(g, 30, 6, 3.5, 3.5, "r", "R")   # ears
	_r(g, 22, 9, 12, 3, "b")                              # bandana
	_r(g, 18, 10, 4, 5, "B")
	# wrench held up
	_r(g, 34, 3 + f, 3, 18, "m"); _d(g, 35.5, 3 + f, 4, 3, "m", "M")
	_d(g, 33, 22, 3, 3, "r", "R")
	Art._outline(g)
	_d(g, 23, 6, 2, 2, "p"); _d(g, 30, 6, 1.6, 1.6, "p")
	_eye(g, 29, 13)
	_px(g, [[38, 16]], "k")
	_px(g, [[34, 18], [35, 18]], "w")
	_px(g, [[35, 1 + f], [36, 1 + f]], "o")
	# pink tail curling behind
	var tail := [[7, 30], [5, 30], [4, 29], [3, 28], [2, 26], [2, 24], [3, 22], [4, 21], [6, 21]]
	for p in tail:
		var q := Vector2i(p[0], p[1] - f)
		if not g.has(q):
			g[q] = "t"
	return _img(g, pal)

static func owl(f: int, caldera := false) -> Image:
	var pal := {"u": "#c89058", "U": "#8a5830", "c": "#f0d8a8", "m": "#b8c0d0", "M": "#6a7488", "r": "#d83a30", "y": "#f8d040",
		"w": "#ffffff", "k": "#101018", "b": "#f8a030"}
	if caldera:
		pal["u"] = "#d93632"; pal["U"] = "#8f2429"; pal["c"] = "#ff8352"
		pal["m"] = "#bd3438"; pal["M"] = "#70242e"; pal["r"] = "#ff643a"
	var g := {}
	_r(g, 13, 34, 6, 4, "b"); _r(g, 22, 34, 6, 4, "b")
	_d(g, 20, 24, 14, 12, "u", "U")
	_d(g, 20, 27, 8, 8, "c")
	_d(g, 7 + f, 23, 5, 9, "U"); _d(g, 33 - f, 23, 5, 9, "U")   # wings
	_d(g, 20, 11, 13, 9, "m", "M")                       # armour helmet
	_r(g, 18, 0, 4, 4, "r"); _r(g, 16 - f, 1, 3, 3, "r")  # plume
	_r(g, 8, 3, 3, 5, "M"); _r(g, 29, 3, 3, 5, "M")      # helmet horns
	Art._outline(g)
	_r(g, 10, 9, 20, 6, "k")                              # visor slit
	_d(g, 15, 12, 3.5, 3.5, "y"); _d(g, 25, 12, 3.5, 3.5, "y")
	_r(g, 15, 11, 2, 3, "k"); _r(g, 25, 11, 2, 3, "k")
	_r(g, 19, 15, 3, 3, "b")
	for p in [[16, 25], [20, 24], [24, 25], [18, 29], [22, 29], [20, 32]]:
		_px(g, [p, [p[0] + 1, p[1] + 1]], "U")
	return _img(g, pal)

static func yeti(f: int) -> Image:
	var pal := {"y": "#eef4fc", "Y": "#a8bcd8", "f": "#6aa0e8", "F": "#3a68b0", "s": "#e04848", "S": "#a02828", "h": "#f8f8f8",
		"w": "#ffffff", "k": "#101018", "t": "#f8f0c0"}
	var g := {}
	_feet(g, f, 9, 23, 8, "F")
	_d(g, 20, 23, 15, 13, "y", "Y")
	_d(g, 5 + f, 24, 5, 10, "y", "Y"); _d(g, 35 - f, 24, 5, 10, "y", "Y")   # long arms
	_d(g, 20, 10, 10, 9, "y", "Y")
	_r(g, 11, 2, 3, 4, "t"); _r(g, 27, 2, 3, 4, "t")     # little horns
	_r(g, 10, 17, 21, 4, "s"); _r(g, 26, 20, 5, 9, "S")  # scarf
	Art._outline(g)
	_d(g, 21, 11, 7, 5, "f", "F")                         # face
	_eye(g, 16, 9); _eye(g, 23, 9)
	_r(g, 18, 14, 7, 2, "k"); _px(g, [[19, 14], [23, 14]], "w")
	for x in [12, 18, 24, 29]:
		_px(g, [[x, 26], [x + 1, 27]], "Y")
	return _img(g, pal)

static func clock(f: int) -> Image:
	var pal := {"b": "#d8b050", "B": "#987028", "c": "#f8f0c0", "d": "#584018", "t": "#40a0c0", "T": "#206880", "r": "#d83a30",
		"w": "#ffffff", "k": "#101018"}
	var g := {}
	_feet(g, f, 11, 23, 7, "B", "B", 30)
	_r(g, 9, 13, 24, 18, "b"); _r(g, 9, 28, 24, 3, "B")
	_d(g, 21, 8, 8, 7, "b", "B")
	_r(g, 18, 0, 6, 3, "B")                               # knob on top
	_r(g, 3, 14 + f, 6, 12, "B"); _r(g, 33, 14 + (1 - f), 6, 12, "B")
	_d(g, 4, 13, 4, 4, "t", "T")                          # gear shoulder
	Art._outline(g)
	_d(g, 21, 21, 7, 7, "c")                              # clock face on the chest
	for a in 12:
		var ang := a * TAU / 12.0
		_px(g, [[int(21 + cos(ang) * 6), int(21 + sin(ang) * 6)]], "d")
	var hand := f * 1.6 + 0.4
	for i in 6:
		_px(g, [[int(21 + cos(hand) * i), int(21 + sin(hand) * i)]], "k")
	_px(g, [[21, 21], [21, 20], [21, 19], [21, 18]], "r")
	_r(g, 16, 6, 3, 2, "t"); _r(g, 23, 6, 3, 2, "t")      # glowing eyes
	_r(g, 17, 11, 8, 1, "d")
	return _img(g, pal)

static func scientist(f: int) -> Image:
	var pal := {"h": "#e8b070", "H": "#a8783a", "c": "#f4f4f8", "C": "#b0b8c8", "g": "#78f878", "G": "#30a040", "q": "#a8d8f8",
		"l": "#384458", "w": "#ffffff", "k": "#101018", "p": "#f4a0a8", "e": "#a040c0"}
	var g := {}
	_feet(g, f, 11, 23, 6, "l")
	_r(g, 10, 17, 22, 18, "c"); _r(g, 10, 32, 22, 3, "C")    # lab coat
	_d(g, 21, 10, 11, 9, "h", "H")                      # round hamster head
	_d(g, 12, 3, 3, 3, "h", "H"); _d(g, 29, 3, 3, 3, "h", "H")
	_r(g, 4, 19, 6, 4, "c")                              # arm
	# bubbling flask
	_r(g, 33, 9 - f, 3, 5, "q"); _d(g, 34.5, 18 - f, 5, 5, "g", "G")
	_r(g, 30, 20, 4, 3, "c")
	Art._outline(g)
	_d(g, 21, 13, 7, 4, "w")                             # cheeks
	_r(g, 12, 7, 18, 4, "l")                              # goggles strap and lenses
	_d(g, 17, 8, 3, 3, "q"); _d(g, 25, 8, 3, 3, "q")
	_px(g, [[17, 8], [25, 8]], "k")
	_px(g, [[21, 12], [22, 12]], "p")
	_px(g, [[20, 15], [21, 16], [22, 15]], "k")
	_r(g, 20, 18, 2, 14, "C")
	_px(g, [[33, 3 - f], [36, 1 - f], [34, 0]], "g")
	_px(g, [[14, 22], [15, 22], [14, 23]], "e")
	return _img(g, pal)

static func baron(f: int, crimson := false) -> Image:
	var pal := {"r": "#8a8a98", "R": "#4a4a58", "d": "#1a1a22", "c": "#b02030", "C": "#701018", "y": "#f8d040", "Y": "#b08a10",
		"m": "#e8e8f0", "w": "#ffffff", "k": "#101018", "h": "#2a2030"}
	if crimson:
		pal.merge({"r": "#ec5348", "R": "#9e2939", "d": "#41152a", "c": "#c62836", "C": "#741b32",
			"y": "#ffb758", "Y": "#ba5435", "m": "#ff9571", "h": "#2d1426"}, true)
	var g := {}
	_feet(g, f, 11, 23, 7, "d")
	_d(g, 12, 26, 11, 10, "c", "C")                      # cape behind
	_d(g, 21, 25, 11, 10, "r", "R")
	_d(g, 21, 28, 6, 6, "m")
	_d(g, 23, 13, 9, 7, "r", "R")
	_d(g, 31, 15, 3, 2, "m")                             # snout
	_d(g, 15, 7, 3, 3, "R"); _d(g, 29, 7, 3, 3, "R")     # ears
	if crimson:
		# Jagged crown and pointed shoulder armor replace his gentleman's top hat.
		_r(g, 14, 4, 17, 5, "R")
		_px(g, [[14, 3], [14, 2], [15, 4], [21, 2], [22, 1], [23, 2], [29, 4], [30, 3], [30, 2]], "y")
		_r(g, 11, 19, 5, 6, "C"); _r(g, 28, 19, 5, 6, "C")
		_px(g, [[10, 18], [11, 19], [12, 20], [33, 18], [32, 19], [31, 20]], "r")
	else:
		_r(g, 15, 0, 15, 6, "h"); _r(g, 12, 5, 21, 2, "h")    # top hat
		_r(g, 15, 3, 15, 1, "c")
	_r(g, 34, 14 + f, 2, 22 - f, "Y"); _d(g, 35, 13 + f, 2.5, 2.5, "y", "Y")   # cane
	_d(g, 33, 24, 3, 3, "r", "R")
	# striped tail
	for i in 5:
		_d(g, 6 - i, 31 - i * 2 - f, 3, 2.4, "R" if i % 2 else "r")
	Art._outline(g)
	_r(g, 17, 11, 13, 4, "d")                            # raccoon mask
	_eye(g, 20, 11, false); _eye(g, 26, 11, false)
	_d(g, 27.5, 12.5, 3, 3, "y")                         # monocle rim
	_r(g, 27, 12, 2, 2, "k")
	_px(g, [[30, 15], [30, 16], [29, 17]], "Y")
	_px(g, [[34, 15]], "k")
	_px(g, [[19, 22], [19, 25], [19, 28]], "y")
	if crimson:
		_px(g, [[18, 11], [19, 12], [20, 12], [21, 12], [25, 12], [26, 12], [27, 11]], "y")
		_r(g, 27, 16, 6, 2, "d")
		_px(g, [[28, 16], [31, 16]], "w")
	return _img(g, pal)

static func make(kind: String, f: int) -> Image:
	match kind:
		"mole": return mole(f)
		"lizard": return lizard(f)
		"robot": return robot(f)
		"crow": return crow(f)
		"rat": return rat(f)
		"owl": return owl(f)
		"caldera": return owl(f, true)
		"yeti": return yeti(f)
		"clock": return clock(f)
		"mad": return scientist(f)
		"baron_crimson": return baron(f, true)
	return baron(f)

static func build(S: Dictionary) -> void:
	for kind in ["mole", "lizard", "robot", "crow", "rat", "owl", "caldera", "yeti", "clock", "mad", "baron", "baron_crimson"]:
		for f in 2:
			var img := make(kind, f)
			S["bb_%s%d" % [kind, f + 1]] = img
			S["bb_%s%dl" % [kind, f + 1]] = Art.flipped(img)
