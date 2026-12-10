# Run with: godot --headless --path rescate-godot -s tests/bake_mobile_music.gd
extends SceneTree

func _initialize() -> void:
	var synth := Synth.new()
	var tracks := Resource.new()
	for name in Synth.EPIC:
		tracks.set_meta(name, synth._render_epic(Synth.EPIC[name]))
	synth.free()
	var result := ResourceSaver.save(tracks, Synth.BAKED_MUSIC_PATH, ResourceSaver.FLAG_COMPRESS)
	if result != OK:
		push_error("Couldn't save %s: %s" % [Synth.BAKED_MUSIC_PATH, error_string(result)])
	quit(result)
