## GUT can skip a script that fails to parse without failing the run. Keep
## that failure visible by checking every test selected by the suite config.
extends GutTest


func test_all_configured_test_scripts_can_instantiate() -> void:
	var config: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://.gutconfig.json"))
	var paths: Array[String] = []
	for directory in config["dirs"]:
		_collect(directory, config, paths)
	assert_gt(paths.size(), 0, "test discovery must find scripts")
	for path in paths:
		var script := load(path) as GDScript
		assert_not_null(script, path)
		if script != null:
			assert_true(script.can_instantiate(), "test script must compile: " + path)


func _collect(path: String, config: Dictionary, paths: Array[String]) -> void:
	var directory := DirAccess.open(path)
	assert_not_null(directory, "test directory: " + path)
	if directory == null:
		return
	for file in directory.get_files():
		if file.begins_with(config["prefix"]) and file.ends_with(config["suffix"]):
			paths.append(path.path_join(file))
	if config.get("include_subdirs", false):
		for child in directory.get_directories():
			_collect(path.path_join(child), config, paths)
