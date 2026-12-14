# Cached effect images: vignette, contact shadows, round puffs. All blended with blend_rect,
# so a frame only pays for copying pixels that were prepared once.
extends RefCounted
class_name FX

const W := 384
const H := 224
const VIGNETTE := {"forest": 0.26, "city": 0.42, "factory": 0.38, "mountain": 0.2, "fortress": 0.48}

static var _cache := {}

static var _vignette_size := Vector2i.ZERO
static var _vignette_cache := {}

static func vignette(theme: String, size := Vector2i(W, H)) -> Image:
	if _vignette_size != size:
		_vignette_cache.clear()
		_vignette_size = size
	var width := size.x
	var height := size.y
	var key := "v|" + theme
	if _vignette_cache.has(key):
		return _vignette_cache[key]
	var img := Art.new_img(width, height)
	var strength: float = VIGNETTE.get(theme, 0.3)
	var c := Color("#140a1e")
	for y in height:
		for x in width:
			var dx := (x - width / 2.0) / (width * 0.62)
			var dy := (y - height / 2.0) / (height * 0.7)
			var d := sqrt(dx * dx + dy * dy)
			var a := strength * smoothstep(0.7, 1.2, d)
			if a > 0.004:
				img.set_pixel(x, y, Color(c.r, c.g, c.b, a))
	_vignette_cache[key] = img
	return img

# the vignette cut into strips that only cover pixels it darkens: [image, x, y]
static func vignette_parts(theme: String, size: Vector2i) -> Array:
	var v := vignette(theme, size)
	var width := size.x
	var height := size.y
	var key := "vp|" + theme
	if _vignette_cache.has(key):
		return _vignette_cache[key]
	var parts := []
	var band := 14
	for y0 in range(0, height, band):
		var bh := mini(band, height - y0)
		var left := 0
		var right := width
		for y in range(y0, y0 + bh):
			var x := 0
			while x < width / 2 and v.get_pixel(x, y).a > 0.0:
				x += 1
			left = maxi(left, x)
			x = width - 1
			while x >= width / 2 and v.get_pixel(x, y).a > 0.0:
				x -= 1
			right = mini(right, x + 1)
		if left >= width / 2 - 1:
			parts.append([v.get_region(Rect2i(0, y0, width, bh)), 0, y0])
			continue
		if left > 0:
			parts.append([v.get_region(Rect2i(0, y0, left, bh)), 0, y0])
		if right < width:
			parts.append([v.get_region(Rect2i(right, y0, width - right, bh)), right, y0])
	_vignette_cache[key] = parts
	return parts

# soft oval shadow, w pixels wide; k (0..1) fades it with height above the ground
static func shadow(w: int, k: float) -> Image:
	w = clampi(w, 4, 40)
	var lvl := clampi(int(round(k * 4.0)), 1, 4)
	var key := "s|%d|%d" % [w, lvl]
	if _cache.has(key):
		return _cache[key]
	var h := 4
	var img := Art.new_img(w, h)
	var a := 0.34 * lvl / 4.0
	for y in h:
		for x in w:
			var dx := (x + 0.5 - w / 2.0) / (w / 2.0)
			var dy := (y + 0.5 - h / 2.0) / (h / 2.0)
			var d := dx * dx + dy * dy
			if d <= 1.0:
				img.set_pixel(x, y, Color(0.08, 0.04, 0.12, a if d < 0.45 else a * 0.55))
	_cache[key] = img
	return img

# round, soft-edged particle
static func puff(r: int, col: String, alpha: float) -> Image:
	r = clampi(r, 1, 10)
	var al := snappedf(clampf(alpha, 0.05, 1.0), 0.1)
	var key := "p|%d|%s|%.1f" % [r, col, al]
	if _cache.has(key):
		return _cache[key]
	var img := Art.new_img(r * 2 + 1, r * 2 + 1)
	var c := Color(col)
	for y in r * 2 + 1:
		for x in r * 2 + 1:
			var d := Vector2(x - r, y - r).length() / (r + 0.3)
			if d <= 1.0:
				var lit := x - r + y - r < -r * 0.6
				var cc := c.lightened(0.25) if lit else c
				img.set_pixel(x, y, Color(cc.r, cc.g, cc.b, al if d < 0.75 else al * 0.5))
	_cache[key] = img
	return img

static func dust_color(theme: String) -> String:
	match theme:
		"forest": return "#e0d0b0"
		"city": return "#c8c8d8"
		"factory": return "#b8b8c0"
		"mountain": return "#ffffff"
		_: return "#b0a0bc"

# translucent HUD card with a dark rim, a faint top light and rounded corners
static func panel(w: int, h: int, accent := "#b1bbd8") -> Image:
	var key := "panel|%d|%d|%s" % [w, h, accent]
	if _cache.has(key):
		return _cache[key]
	var img := Art.new_img(w, h)
	img.fill_rect(Rect2i(1, 1, w - 2, h - 2), Color("#171625e8"))
	var rim := Color(0.03, 0.02, 0.05, 0.92)
	img.fill_rect(Rect2i(1, 0, w - 2, 1), rim); img.fill_rect(Rect2i(1, h - 1, w - 2, 1), rim)
	img.fill_rect(Rect2i(0, 1, 1, h - 2), rim); img.fill_rect(Rect2i(w - 1, 1, 1, h - 2), rim)
	var edge := Color(accent)
	img.fill_rect(Rect2i(2, 1, w - 4, 1), Color("#211b30").lerp(edge, 0.58))
	img.fill_rect(Rect2i(2, h - 2, w - 4, 1), Color("#211b30").lerp(edge, 0.16))
	img.set_pixel(1, 2, edge)
	img.set_pixel(w - 2, 2, edge)
	_cache[key] = img
	return img

# Four small, cached frames for a crisp enemy knockout. The flash opens into
# an angular ring, followed by dark-edged sparks rather than a bright screen flash.
static func knockout(phase: int) -> Image:
	var key := "knockout|%d" % phase
	if _cache.has(key):
		return _cache[key]
	var size := 33
	var center := size / 2
	var img := Art.new_img(size, size)
	var radius := 4 + phase * 3
	var rim := Color("#4a203b")
	var edge := Color(["#ffcc70", "#ffc05a", "#f08a51", "#a35859"][phase])
	var light := Color("#fff0b7")
	for y in size:
		for x in size:
			var dx := absi(x - center)
			var dy := absi(y - center)
			var distance := maxi(dx, dy) + mini(dx, dy) / 2
			if phase < 3 and absi(distance - radius) <= 1:
				img.set_pixel(x, y, edge if distance == radius else rim)
			if phase == 0 and dx + dy <= 3:
				img.set_pixel(x, y, light)
			if phase > 0 and ((dx == 0 and dy == radius + 2) or (dy == 0 and dx == radius + 2) or (dx == dy and dx == radius * 2 / 3)):
				img.set_pixel(x, y, light if phase < 3 else edge)
	_cache[key] = img
	return img
