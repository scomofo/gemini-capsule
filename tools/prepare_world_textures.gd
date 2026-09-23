## Offline asset build: preserve NASA geography while fitting GPU texture limits.
## godot --headless --path . -s tools/prepare_world_textures.gd
extends SceneTree


func _init() -> void:
	var source := "res://reference/BLUEMARBLE/BMNG-JUNE-2004.jpg"
	var output := "res://assets/textures/world/earth_june.jpg"
	if not FileAccess.file_exists(source):
		push_error("Download the reviewed NASA terrain master to %s first; see docs/EARTH_AND_MISSION_AUDIO.md" % source)
		quit(1)
		return
	if FileAccess.get_sha256(source) != "6aebde5c1e11864198a0d104e75250bf4feb68f170026aecef4cd36ec0768aff":
		push_error("NASA terrain master checksum differs from the reviewed source; leaving runtime texture unchanged")
		quit(1)
		return
	var photo := Image.load_from_file(source)
	if photo == null or photo.get_size() != Vector2i(21600, 10800):
		push_error("Expected the ingested NASA 21600x10800 June terrain master")
		quit(1)
		return
	photo.resize(8192, 4096, Image.INTERPOLATE_LANCZOS)
	if photo.save_jpg(output, 0.94) != OK:
		quit(1)
		return
	print("Built 8192x4096 Earth texture: ", FileAccess.get_sha256(output))
	quit(0)
