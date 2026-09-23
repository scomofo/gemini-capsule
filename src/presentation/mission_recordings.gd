## Load once, and distinguish a playable recording from an unhydrated LFS
## pointer. ResourceLoader.exists() alone can accept stale import metadata.
extends RefCounted

const SAMPLE_PATH := "res://assets/audio/comms/gemini_4/GT4_CRO_28.ogg"
static var _streams: Dictionary = {}


static func stream_for(path: String) -> AudioStream:
	if path.is_empty():
		return null
	if _streams.has(path):
		return _streams[path]
	_streams[path] = null
	if FileAccess.file_exists(path):
		var file := FileAccess.open(path, FileAccess.READ)
		if file != null and file.get_length() < 256 and file.get_buffer(64).get_string_from_utf8().begins_with("version https://git-lfs.github.com/spec/"):
			return null
		# A clone that previously imported a pointer may retain valid=false
		# metadata. The native Ogg/MP3 loaders read the delivered bytes directly.
		match path.get_extension().to_lower():
			"ogg":
				_streams[path] = AudioStreamOggVorbis.load_from_file(path)
				return _streams[path]
			"mp3":
				_streams[path] = AudioStreamMP3.load_from_file(path)
				return _streams[path]
	if ResourceLoader.exists(path):
		_streams[path] = load(path) as AudioStream
	return _streams[path]
