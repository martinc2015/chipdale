# Indoor machinery for the Laboratory: parallax incubation chambers and electric relays.
extends RefCounted
class_name LabArt

static func back(width: int) -> Dictionary:
	var far := Art.new_img(width, 224)
	var tanks := Art.new_img(width, 132)
	var front := Art.new_img(width, 19)
	var coils := []
	for i in range(0, width - 95, 112):
		Art.R(far, i, 0, 8, 224, "#17162a")
		Art.R(far, i + 1, 0, 2, 224, "#3a3154")
		Art.R(far, i + 13, 26, 94, 4, "#231f39")
		Art.R(far, i + 17, 31, 86, 2, "#363255")
		Art.R(far, i + 17, 76, 86, 2, "#363255")
		Art.R(far, i + 38, 14, 42, 5, "#174653")
		Art.R(far, i + 41, 15, 36, 2, "#71caca")
		Art.R(far, i + 12, 112, 96, 4, "#302749")
	for i in range(12, width - 78, 99):
		var z := 14 + posmod(i / 7, 14)
		# Glass tanks with dark silhouette, bright liquid level, bottle cap and bubble specks.
		Art.R(tanks, i + 15, z - 7, 32, 11, "#211b34")
		Art.R(tanks, i + 16, z - 6, 30, 2, "#71629d")
		Art.R(tanks, i + 9, z, 44, 90, "#15192c")
		Art.R(tanks, i + 12, z + 4, 38, 76, "#23506a")
		Art.R(tanks, i + 13, z + 31, 36, 47, "#21686c")
		Art.R(tanks, i + 13, z + 31, 36, 2, "#7be6c5")
		Art.R(tanks, i + 15, z + 7, 2, 65, "#95f3ed")
		Art.R(tanks, i + 45, z + 7, 2, 66, "#2d8590")
		for j in 5:
			var bx := i + 21 + posmod(i + 13 * j, 23)
			var by := z + 38 + posmod(i + j * 19, 35)
			Art.R(tanks, bx, by, 3, 3, "#4cb69b")
			Art.R(tanks, bx, by, 1, 1, "#92f4d4")
		Art.R(tanks, i + 4, z + 80, 54, 11, "#382e59")
		Art.R(tanks, i + 4, z + 80, 54, 2, "#7669a0")
		Art.R(tanks, i + 58, z + 46, 21, 4, "#493c63")
		Art.R(tanks, i + 74, z + 38, 5, 46, "#493c63")
		for j in 3:
			Art.R(tanks, i + 68, z + 44 + j * 10, 17, 4, "#786593")
			Art.R(tanks, i + 69, z + 44 + j * 10, 15, 1, "#b28ccc")
		_art_coil_cap(tanks, i + 76, z + 34)
		coils.append([i + 76, z + 34, "lab_coil"])
	for i in range(0, width - 47, 62):
		Art.R(front, i, 9, 56, 10, "#120f25")
		Art.R(front, i + 4, 5, 48, 4, "#2c2548")
		Art.R(front, i + 12, 3, 32, 2, "#4a4170")
	return {"sky_body": [], "layers": [
		{"img": far, "f": 0.13, "y": 0},
		{"img": tanks, "f": 0.47, "y": 52, "lights": coils},
	], "near": {"img": front, "f": 0.77, "y": 205}}

static func _art_coil_cap(img: Image, x: int, y: int) -> void:
	Art.R(img, x - 5, y - 2, 11, 5, "#b788dc")
	Art.R(img, x - 3, y - 3, 7, 2, "#ddbcf0")

static func tile(kind: String) -> Image:
	var im := Art.new_img(16, 16)
	Art.R(im, 0, 0, 16, 16, "#2e284c")
	Art.R(im, 0, 1, 16, 1, "#4a3f68")
	Art.R(im, 1, 4, 14, 8, "#40355e")
	Art.R(im, 2, 5, 12, 1, "#5c4e79")
	Art.R(im, 2, 10, 12, 1, "#211d39")
	Art.R(im, 2, 7, 2, 2, "#74638d")
	Art.R(im, 12, 7, 2, 2, "#74638d")
	if kind != "fill":
		Art.R(im, 0, 0, 16, 2, "#70d6be")
		Art.R(im, 0, 2, 16, 1, "#396d7c")
	return im

static func platform() -> Image:
	var im := Art.new_img(16, 16)
	Art.R(im, 0, 4, 16, 8, "#45395f")
	Art.R(im, 0, 4, 16, 2, "#a4f8d7")
	Art.R(im, 0, 10, 16, 2, "#26203a")
	for x in [2, 6, 10, 14]:
		Art.R(im, x, 7, 2, 2, "#6a5890")
	return im

static func electric_plate() -> Image:
	var im := Art.new_img(16, 16)
	Art.R(im, 0, 12, 16, 4, "#372c4f")
	Art.R(im, 0, 12, 16, 1, "#d1a0e9")
	for x in [0, 12]:
		Art.R(im, x, 8, 4, 5, "#9972bb")
		Art.R(im, x + 1, 6, 2, 3, "#e0adf1")
	var py := [8, 7, 6, 8, 10, 9, 7, 6, 7, 8, 9, 7, 6, 8]
	for x in py.size():
		Art.R(im, x + 1, py[x] - 2, 1, 4, "#a369da")
		Art.R(im, x + 1, py[x], 1, 2, "#f8e4ff")
	return im

static func orb() -> Image:
	var im := Art.new_img(10, 10)
	Scenery.ell(im, 4.5, 5.5, 4.2, 3.7, "#174329")
	Scenery.ell(im, 4.4, 5.2, 3.2, 2.9, "#61e266")
	Scenery.ell(im, 4.0, 4.3, 1.7, 1.4, "#d1ffb2")
	Art.R(im, 6, 6, 1, 1, "#226341")
	Art.R(im, 4, 7, 1, 1, "#358450")
	Art.R(im, 8, 1, 1, 1, "#91f085")
	Art.R(im, 2, 0, 1, 1, "#55c462")
	return im
