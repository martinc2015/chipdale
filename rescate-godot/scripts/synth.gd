# Chiptune effects and procedural music. The browser uses a pre-rendered copy of the score.
extends Node
class_name Synth

const RATE := 22050
const MASTER := 0.5
const BAKED_MUSIC_PATH := "res://mobile_music.res"

var noise_rng := RandomNumberGenerator.new()
var sfx := {}
var music := {}
var pool: Array[AudioStreamPlayer] = []
var next_player := 0
var music_player: AudioStreamPlayer
var current_music := ""
var muted := false
var use_baked_music := false
var baked_music: Resource

# [freq, freq2, dur, wave, vol, when]; wave: "sq", "saw", "noise"
const SFX_DEFS := {
	"jump": [[280, 620, 0.12, "sq", 0.16, 0.0]],
	"land": [[0, 0, 0.05, "noise", 0.08, 0.0]],
	"pickup": [[660, 990, 0.08, "sq", 0.14, 0.0], [990, 1320, 0.1, "sq", 0.12, 0.07]],
	"grab": [[220, 330, 0.07, "sq", 0.12, 0.0]],
	"throw": [[420, 180, 0.1, "saw", 0.12, 0.0]],
	"hit": [[0, 0, 0.12, "noise", 0.2, 0.0], [120, 60, 0.12, "sq", 0.12, 0.0]],
	"meteor_warn": [[420, 600, 0.085, "tri", 0.16, 0.0], [600, 760, 0.11, "tri", 0.13, 0.15]],
	"enemy_die": [[300, 90, 0.18, "sq", 0.14, 0.0], [0, 0, 0.1, "noise", 0.1, 0.02]],
	"hurt": [[180, 70, 0.2, "saw", 0.18, 0.0], [0, 0, 0.15, "noise", 0.12, 0.0]],
	"boss_hit": [[90, 50, 0.15, "sq", 0.2, 0.0], [0, 0, 0.12, "noise", 0.18, 0.0]],
	"door": [[440, 880, 0.12, "sq", 0.12, 0.0], [660, 1320, 0.18, "sq", 0.1, 0.1]],
	"win": [[523, 523, 0.18, "sq", 0.13, 0.0], [659, 659, 0.18, "sq", 0.13, 0.12], [784, 784, 0.18, "sq", 0.13, 0.24], [1047, 1047, 0.18, "sq", 0.13, 0.36]],
	"lose": [[392, 392, 0.22, "sq", 0.13, 0.0], [330, 330, 0.22, "sq", 0.13, 0.15], [262, 262, 0.22, "sq", 0.13, 0.3], [196, 196, 0.22, "sq", 0.13, 0.45]],
	"pause": [[440, 330, 0.08, "sq", 0.1, 0.0]],
	"select": [[550, 770, 0.07, "sq", 0.1, 0.0]],
	"power": [[440, 440, 0.1, "sq", 0.1, 0.0], [554, 554, 0.1, "sq", 0.1, 0.06], [659, 659, 0.1, "sq", 0.1, 0.12], [880, 880, 0.1, "sq", 0.1, 0.18]],
	"bump": [[180, 120, 0.06, "sq", 0.1, 0.0]],
	"blip": [[1320, 1320, 0.025, "sq", 0.05, 0.0]],
	"alarm": [[880, 620, 0.16, "sq", 0.12, 0.0], [880, 620, 0.16, "sq", 0.12, 0.25], [880, 620, 0.16, "sq", 0.12, 0.5], [110, 80, 0.5, "saw", 0.1, 0.0]],
}

# Original epic themes. Each note is [frequency, length in eighth notes]; "bass" is optional.
const N := {"A2": 110, "C3": 131, "D3": 147, "E3": 165, "F3": 175, "G3": 196, "A3": 220, "B3": 247, "C4": 262, "D4": 294, "E4": 330,
	"F4": 349, "G4": 392, "A4": 440, "Bb4": 466, "B4": 494, "C5": 523, "D5": 587, "E5": 659, "F5": 698, "G5": 784, "A5": 880}
const EPIC := {
	"story": {"tempo": 96, "lead": "A4 2 C5 1 B4 1 A4 2 E4 2 F4 2 E4 1 D4 1 C4 4 D4 2 E4 1 F4 1 G4 2 F4 1 E4 1 D4 2 C4 1 B3 1 A3 4 A4 2 C5 1 D5 1 E5 3 D5 1 C5 2 B4 2 A4 4 - 2 E4 1 F4 1 G4 2 B4 2 A4 6 - 2",
		"bass": "A2 4 A2 4 F3 4 F3 4 C3 4 C3 4 G3 4 G3 4 D3 4 D3 4 A2 4 E3 4 A2 4 A2 4 F3 4 F3 4 C3 4 G3 4 A2 8"},
	"menu": {"tempo": 112, "lead": "D4 2 A4 2 G4 1 F4 1 E4 1 D4 1 C4 2 D4 2 A3 4 D4 2 A4 2 C5 2 D5 2 C5 1 A4 1 G4 1 A4 1 A4 4 F4 2 G4 2 A4 2 C5 2 Bb4 2 A4 1 G4 1 F4 2 G4 2 A4 6 - 2",
		"bass": "D3 4 D3 4 C3 4 C3 4 D3 4 D3 4 F3 4 F3 4 A2 4 A2 4 F3 4 C3 4 G3 4 G3 4 A2 8"},
	# Level themes ported from the original HTML game. Frequencies are raw Hz so every
	# note matches the old soundtrack; the bass doubles each lead note one octave down.
	"level1": {"tempo": 150,
		"lead": "262 1 330 1 392 1 523 1 392 1 330 1 262 2 294 1 349 1 440 1 587 1 440 1 349 1 294 2",
		"bass": "131 1 165 1 196 1 262 1 196 1 165 1 131 2 147 1 175 1 220 1 294 1 220 1 175 1 147 2"},
	"level2": {"tempo": 160,
		"lead": "220 1 262 1 330 1 262 1 220 1 196 1 220 2 247 1 294 1 370 1 294 1 247 1 220 1 196 2",
		"bass": "110 1 131 1 165 1 131 1 110 1 98 1 110 2 123 1 147 1 185 1 147 1 123 1 110 1 98 2"},
	"level3": {"tempo": 170,
		"lead": "196 1 196 1 247 1 294 1 196 1 196 1 311 1 294 1 196 1 196 1 247 1 294 1 330 1 294 1 247 2",
		"bass": "98 1 98 1 123 1 147 1 98 1 98 1 155.5 1 147 1 98 1 98 1 123 1 147 1 165 1 147 1 123 2"},
	"level4": {"tempo": 145,
		"lead": "175 1 220 1 262 1 349 2 330 1 262 1 220 2 196 1 247 1 294 1 392 2 349 1 294 1 247 2",
		"bass": "87.5 1 110 1 131 1 174.5 2 165 1 131 1 110 2 98 1 123 1 147 1 196 2 174.5 1 147 1 123 2"},
	"level5": {"tempo": 165,
		"lead": "165 1 165 1 208 1 247 1 165 1 165 1 262 1 247 1 147 1 147 1 185 1 220 1 147 1 147 1 233 1 220 1",
		"bass": "82.5 1 82.5 1 104 1 123 1 82.5 1 82.5 1 131 1 123 1 73.5 1 73.5 1 92.5 1 110 1 73.5 1 73.5 1 116.5 1 110 1"},
	"boss": {"tempo": 176, "lead": "E4 1 E4 1 G4 1 E4 1 A4 1 E4 1 G4 1 F4 1 E4 1 E4 1 B4 1 E4 1 C5 1 B4 1 A4 1 G4 1 A4 1 A4 1 C5 1 A4 1 D5 1 A4 1 C5 1 B4 1 A4 1 G4 1 F4 1 E4 1 D4 1 E4 1 F4 1 G4 1",
		"bass": "E3 1 E3 1 E3 1 E3 1 E3 1 E3 1 E3 1 E3 1 E3 1 E3 1 E3 1 E3 1 C3 1 C3 1 D3 1 D3 1 A2 1 A2 1 A2 1 A2 1 A2 1 A2 1 A2 1 A2 1 F3 1 F3 1 F3 1 F3 1 G3 1 G3 1 B3 1 B3 1"},
	"final": {"tempo": 184, "lead": "A3 1 C4 1 E4 1 A4 1 G4 2 E4 2 F4 1 A4 1 C5 1 F5 1 E5 2 C5 2 D5 1 C5 1 B4 1 A4 1 G4 1 A4 1 B4 1 C5 1 B4 2 G4 2 E4 4 A4 1 C5 1 E5 1 A5 1 G5 2 E5 2 F5 1 E5 1 D5 1 C5 1 B4 2 A4 6",
		"bass": "A2 2 A2 2 A2 2 A2 2 F3 2 F3 2 F3 2 F3 2 G3 2 G3 2 E3 2 E3 2 E3 2 E3 2 E3 2 E3 2 A2 2 A2 2 A2 2 A2 2 F3 2 F3 2 E3 2 E3 2 A2 4 A2 4"},
	# Original score: three-second chromatic buildup, then a looping combat section.
	"crimson_shift": {"tempo": 90, "loop_from": 3.0,
		"lead": "155.56 1 146.83 1 - 1 155.56 1 185 1 220 1 233.08 1 277.18 1 155.56 1 311.13 1 277.18 1 233.08 1 220 1 185 2 155.56 2 311.13 1 329.63 1 311.13 1 277.18 1 233.08 2 220 2 293.66 1 277.18 1 220 1 185 1 155.56 2 146.83 2",
		"bass": "77.78 2 73.42 1 77.78 2 110 2 77.78 2 77.78 2 77.78 2 73.42 2 73.42 2 77.78 2 77.78 2 110 2 110 2 73.42 2 73.42 2 77.78 4"},
	"ending": {"tempo": 104, "lead": "C5 2 E5 2 G5 2 E5 1 F5 1 G5 4 A5 2 G5 1 F5 1 E5 2 D5 2 C5 6 - 2 D5 2 E5 2 F5 2 G5 2 A5 2 G5 2 E5 2 D5 2 C5 8",
		"bass": "C3 4 C3 4 F3 4 C3 4 F3 4 G3 4 C3 4 C3 4 D3 4 G3 4 F3 4 G3 4 C3 8"},
}

func _ready() -> void:
	noise_rng.randomize()
	for i in 8:
		var p := AudioStreamPlayer.new()
		add_child(p)
		pool.append(p)
	music_player = AudioStreamPlayer.new()
	add_child(music_player)
	if not OS.has_feature("web"):
		for k in SFX_DEFS:
			sfx[k] = _render(SFX_DEFS[k])
	# In browsers, generate each effect only when first heard, not before the menu.

func _tone(buf: PackedFloat32Array, f1: float, f2: float, dur: float, wave: String, vol: float, when: float) -> void:
	var start := int(when * RATE)
	var n := int(dur * RATE)
	var phase := 0.0
	var lp := 0.0
	var attack := int(0.005 * RATE)
	for i in n:
		var t: float = float(i) / maxi(1, n)
		var env := (float(i) / attack) if i < attack else pow(0.0001, t)
		var s := 0.0
		if wave == "noise":
			var r := noise_rng.randf() * 2.0 - 1.0
			lp += (r - lp) * 0.5
			s = r - lp * 0.6
		else:
			var f := lerpf(f1, f2, t)
			phase = fmod(phase + f / RATE, 1.0)
			if wave == "sq":
				s = 1.0 if phase < 0.5 else -1.0
			elif wave == "saw":
				s = phase * 2.0 - 1.0
			else:
				s = 4.0 * absf(phase - 0.5) - 1.0
		var idx := start + i
		if idx < buf.size():
			buf[idx] += s * vol * env * MASTER

func _render(defs: Array) -> AudioStreamWAV:
	var total := 0.0
	for d in defs:
		total = max(total, d[2] + d[5])
	var buf := PackedFloat32Array()
	buf.resize(int((total + 0.03) * RATE))
	for d in defs:
		_tone(buf, d[0], d[1], d[2], d[3], d[4], d[5])
	return _to_wav(buf, false)

func _parse(line: String) -> Array:
	var out := []
	var parts := line.split(" ", false)
	for i in range(0, parts.size() - 1, 2):
		var f := 0.0
		if parts[i] != "-":
			f = float(parts[i]) if parts[i].is_valid_float() else float(N[parts[i]])
		out.append([f, int(parts[i + 1])])
	return out

func _get_music(name: String):
	if music.has(name):
		return music[name]
	if use_baked_music:
		if baked_music == null and ResourceLoader.exists(BAKED_MUSIC_PATH):
			baked_music = load(BAKED_MUSIC_PATH)
		if baked_music != null and baked_music.has_meta(name):
			music[name] = baked_music.get_meta(name)
			return music[name]
	var stream = null
	if EPIC.has(name):
		stream = _render_epic(EPIC[name])
	if stream != null:
		music[name] = stream
	return stream

func _render_epic(seq: Dictionary) -> AudioStreamWAV:
	var step := 60.0 / float(seq["tempo"]) / 2.0
	var lead := _parse(seq["lead"])
	var bass := _parse(seq.get("bass", ""))
	var total := 0.0
	for nt in lead:
		total += step * nt[1]
	var buf := PackedFloat32Array()
	buf.resize(int(total * RATE) + 1)
	var t := 0.0
	for nt in lead:
		var dur: float = step * nt[1]
		if nt[0] > 0:
			_tone(buf, nt[0], nt[0], dur * 0.9, "sq", 0.05, t)
		t += dur
	# the bass loops under the melody to fill the whole track
	t = 0.0
	var i := 0
	while t < total and not bass.is_empty():
		var nt: Array = bass[i % bass.size()]
		var dur: float = step * nt[1]
		if nt[0] > 0:
			_tone(buf, nt[0], nt[0], minf(dur * 0.92, total - t), "tri", 0.07, t)
		t += dur
		i += 1
	var stream := _to_wav(buf, true)
	if seq.has("loop_from"):
		stream.loop_begin = clampi(roundi(float(seq["loop_from"]) * RATE), 0, stream.loop_end - 1)
	return stream

func _to_wav(buf: PackedFloat32Array, loop: bool) -> AudioStreamWAV:
	var data := PackedByteArray()
	data.resize(buf.size() * 2)
	for i in buf.size():
		data.encode_s16(i * 2, int(clampf(buf[i], -1.0, 1.0) * 32000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.data = data
	if loop:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = buf.size()
	return w

func play(name: String) -> void:
	if muted or not SFX_DEFS.has(name):
		return
	if not sfx.has(name):
		sfx[name] = _render(SFX_DEFS[name])
	var p := pool[next_player]
	next_player = (next_player + 1) % pool.size()
	p.stream = sfx[name]
	p.play()

func play_music(name: String, offset := 0.0) -> void:
	if current_music == name and music_player.playing:
		return
	current_music = name
	var stream = _get_music(name)
	if stream == null:
		return
	music_player.stream = stream
	if not muted:
		music_player.play(offset)

# Called from a fresh user gesture (mouse click): starts the given track if it
# is not already playing, so browsers that keep audio suspended until an
# interaction begin the background music on that first click.
func unlock_music(track := "") -> void:
	if muted:
		return
	var name := track if track != "" else current_music
	if name == "" or music_player.playing:
		return
	current_music = name
	var stream = _get_music(name)
	if stream == null:
		return
	music_player.stream = stream
	music_player.play()

func stop_music() -> void:
	current_music = ""
	music_player.stop()

func set_muted(m: bool) -> void:
	muted = m
	if m:
		music_player.stop()
	elif current_music != "" and _get_music(current_music) != null:
		music_player.stream = music[current_music]
		music_player.play()
