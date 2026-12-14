# Enemy sprites (24x24, original designs) built from shapes with an automatic outline,
# like the heroes. Facing right; "_l" keys are mirrored.
extends RefCounted
class_name EnemyArt

const OUT := "#1c1424"

static func _img(g: Dictionary, pal: Dictionary) -> Image:
	var img := Art.new_img(24, 24)
	var rims := Art.rim_palette(pal, OUT)
	for p in g:
		if p.x >= 0 and p.x < 24 and p.y >= 0 and p.y < 24:
			var key: String = g[p]
			var rim: bool = key != "o" and p.x < 20 and g.get(p + Vector2i.UP) == "o"
			img.set_pixel(p.x, p.y, rims[key] if rim else Art.C(OUT if key == "o" else pal[key]))
	return img

static func _px(g: Dictionary, pts: Array, key: String) -> void:
	for p in pts:
		g[Vector2i(p[0], p[1])] = key

# keep only cells already filled with `inside`: used for stripes inside a body
static func _stripe(g: Dictionary, x: int, w: int, inside: String, key: String) -> void:
	for p in g.keys():
		if g[p] == inside and p.x >= x and p.x < x + w:
			g[p] = key

static func _snail(f: int) -> Image:
	var pal := {"g": "#c8d890", "G": "#8aa060", "a": "#e08a3a", "A": "#9a4a1a", "h": "#ffc890", "w": "#ffffff", "k": "#101018"}
	var g := {}
	var s := f   # body stretch
	# eye stalks
	Art._rect(g, 17 + s, 11 - f, 1, 6 + f, "g")
	Art._rect(g, 20 + s, 12, 1, 5, "g")
	# foot and head
	Art._rect(g, 3, 19, 16 + s, 3, "g")
	Art._rect(g, 3, 21, 16 + s, 1, "G")
	Art._disc(g, 18.5 + s, 18.5, 3.5, 3.2, "g", "G")
	# shell with a spiral
	Art._disc(g, 10.5, 13.5, 7.0, 6.5, "a", "A")
	Art._disc(g, 11.0, 13.5, 4.6, 4.3, "A")
	Art._disc(g, 10.6, 13.2, 3.4, 3.1, "a")
	Art._disc(g, 11.2, 13.8, 1.7, 1.6, "A")
	Art._outline(g)
	_px(g, [[7, 9], [8, 8], [9, 8]], "h")
	# eyes on the stalks
	_px(g, [[17 + s, 10 - f], [20 + s, 11]], "w")
	_px(g, [[17 + s, 11 - f], [20 + s, 12]], "k")
	_px(g, [[21 + s, 18]], "k")
	return _img(g, pal)

static func _beetle(f: int) -> Image:
	var pal := {"b": "#3a62e0", "B": "#20308a", "h": "#a8c4ff", "y": "#f8d040", "k": "#101018", "w": "#ffffff", "l": "#2a1c30"}
	var g := {}
	Art._disc(g, 11.0, 15.5, 8.0, 5.8, "b", "B")
	Art._disc(g, 19.5, 17.0, 3.2, 3.0, "B")
	Art._rect(g, 21, 13, 1, 3, "B")
	Art._rect(g, 22, 12, 1, 2, "B")
	Art._outline(g)
	# shine and spots
	Art._rect(g, 7, 11, 6, 1, "h"); Art._rect(g, 6, 12, 2, 1, "h")
	_px(g, [[10, 15], [14, 13], [6, 16]], "y")
	_px(g, [[20, 16]], "w")
	# walking legs, two poses
	var o := 1 if f == 1 else -1
	for lx in [7, 11, 15]:
		_px(g, [[lx, 21], [lx + o, 22]], "l")
		o = -o
	return _img(g, pal)

static func _wasp(f: int) -> Image:
	var pal := {"y": "#f8c828", "Y": "#c08a10", "d": "#2a2030", "e": "#d83a30", "l": "#d8f0ff", "L": "#9ac0e0", "w": "#ffffff", "k": "#101018"}
	var g := {}
	# wings behind the body
	if f == 0:
		Art._disc(g, 11.0, 5.5, 4.0, 3.0, "l", "L")
		Art._disc(g, 15.0, 6.5, 3.0, 2.2, "l", "L")
	else:
		Art._disc(g, 10.0, 9.5, 5.0, 1.8, "l", "L")
	Art._disc(g, 8.0, 13.5, 6.2, 4.6, "y", "Y")
	Art._disc(g, 14.5, 12.5, 2.8, 2.8, "d")
	Art._disc(g, 18.5, 12.5, 3.4, 3.4, "y", "Y")
	Art._rect(g, 1, 14, 2, 1, "d")
	Art._outline(g)
	_stripe(g, 5, 2, "y", "d"); _stripe(g, 5, 2, "Y", "d")
	_stripe(g, 9, 2, "y", "d"); _stripe(g, 9, 2, "Y", "d")
	Art._disc(g, 19.6, 11.6, 1.6, 1.9, "e")
	_px(g, [[19, 11]], "w")
	_px(g, [[20, 8], [21, 7], [18, 8]], "d")
	_px(g, [[13, 16], [12, 17], [15, 16], [15, 17]], "d")
	return _img(g, pal)

static func _hopper(air: bool) -> Image:
	var pal := {"g": "#68c848", "G": "#2e8a30", "h": "#b0f080", "W": "#3e9a3a", "k": "#101018", "w": "#ffffff", "l": "#1f5a22"}
	var g := {}
	Art._disc(g, 11.5, 15.0, 7.0, 3.4, "g", "G")
	Art._disc(g, 18.8, 13.6, 3.0, 3.5, "g", "G")
	if air:
		Art._rect(g, 1, 16, 8, 2, "G")
	else:
		Art._disc(g, 8.5, 12.0, 4.6, 2.4, "G")
	Art._outline(g)
	Art._disc(g, 10.0, 13.2, 4.5, 1.4, "W")
	Art._rect(g, 8, 12, 5, 1, "h")
	_px(g, [[19, 12], [20, 12]], "k")
	_px(g, [[20, 12]], "w")
	# antennae sweeping back
	_px(g, [[18, 9], [17, 8], [16, 7], [15, 6], [20, 9], [20, 8], [19, 7], [18, 6]], "l")
	if air:
		_px(g, [[0, 18], [1, 19]], "l")
		_px(g, [[16, 18], [17, 19], [14, 18], [14, 19]], "l")
	else:
		# folded jumping leg down to the ground
		_px(g, [[5, 14], [4, 15], [4, 16], [5, 17], [6, 18], [6, 19], [7, 20], [7, 21], [6, 22], [8, 22]], "l")
		_px(g, [[15, 18], [15, 19], [15, 20], [16, 21], [17, 21], [12, 18], [12, 19], [11, 20], [11, 21], [10, 22]], "l")
	return _img(g, pal)

static func _mole(f: int, hidden: bool) -> Image:
	var pal := {"m": "#9a6a3a", "M": "#6a4220", "c": "#c89058", "f": "#4a4058", "F": "#2e2838", "h": "#7a6e8a",
		"p": "#f4a0a8", "P": "#c06878", "n": "#e05070", "k": "#101018", "w": "#f8f8f8"}
	var g := {}
	if not hidden:
		var up := f
		Art._disc(g, 11.5, 14.5 - up, 6.4, 6.0, "f", "F")
		Art._disc(g, 11.5, 18.0 - up, 2.6, 2.0, "p", "P")
		Art._disc(g, 4.5, 18.5 - up * 2, 2.6, 2.2, "p", "P")
		Art._disc(g, 18.5, 18.5 - up * 2, 2.6, 2.2, "p", "P")
	Art._disc(g, 11.5, 22.5, 11.0, 3.6, "m", "M")
	Art._outline(g)
	_px(g, [[6, 20], [11, 20], [16, 21], [3, 22], [19, 22]], "c")
	if not hidden:
		var up2 := f
		_px(g, [[9, 13 - up2], [14, 13 - up2]], "k")
		_px(g, [[11, 16 - up2], [12, 16 - up2]], "n")
		_px(g, [[9, 9 - up2], [10, 9 - up2], [11, 9 - up2]], "h")
		for cx in [3, 5, 17, 19]:
			_px(g, [[cx, 16 - up2 * 2]], "w")
	return _img(g, pal)

static func build(S: Dictionary) -> void:
	var frames := {
		"e_snail1": _snail(0), "e_snail2": _snail(1),
		"e_beetle1": _beetle(0), "e_beetle2": _beetle(1),
		"e_wasp1": _wasp(0), "e_wasp2": _wasp(1),
		"e_hop_ground": _hopper(false), "e_hop_air": _hopper(true),
		"e_mole1": _mole(0, false), "e_mole2": _mole(1, false), "e_mole_hidden": _mole(0, true),
	}
	for k in frames:
		S[k] = frames[k]
		S[k + "_l"] = Art.flipped(frames[k])
