## Full Main-scene media wiring check. Use a real display for window captures:
## godot --xr-mode off --path . tools/media_acceptance.tscn -- output_dir
## --headless checks the same callbacks/state without claiming rendered evidence.
extends Node


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var output := args[0] if not args.is_empty() else "screenshots/media"
	DirAccess.make_dir_recursive_absolute(output)
	SimClock.manual = true
	var main: Node = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	var guide: Node = main.get_node("Presentation/CockpitGuide")
	var audio: Node = main.get_node("Presentation/AudioDirector")
	var world: Node = main.get_node("World")
	var environment: Environment = main.get_node("WorldEnvironment").environment
	assert(environment.sky.sky_material == world.sky_material)
	assert(bool(Bus.get_value("audio.archive.available", false)))
	var epoch := Bus.command_epoch
	var get_s := SimClock.get_seconds
	guide._preview_button.pressed.emit()
	assert(audio._preview.playing)
	assert(not audio._archive.playing)
	assert(Bus.command_epoch == epoch and SimClock.get_seconds == get_s)
	main._menu.activate("archive")
	assert(not audio._preview.playing)
	assert(Bus.command_epoch == epoch and SimClock.get_seconds == get_s)
	# Check the actual archived pass at 1x with the real radio power feed.
	SimClock.get_seconds = 349219.0
	Bus.set_value("elec.load.uhf_1.powered", true)
	main.get_node("Systems/HistoricalComms").publish_state()
	audio.enabled = true
	audio._sync_archive()
	assert(audio._archive.playing)
	assert(absf(audio._archive.get_playback_position() - 10.0) < 0.25)
	audio.enabled = DisplayServer.get_name() != "headless"
	audio._stop_archive()
	print("Main scene: delivered audio, guide/wrist playback, live pass seek and sky wiring passed")
	# These are explicit review poses, not a new mission scenario. The camera
	# stays at the design eye; only flight attitude changes for the Earth view.
	var dyn: Dynamics = main.get_node("Dynamics")
	Mission.load_file("res://assets/data/missions/gemini_4/mission.json").start_in_orbit(dyn)
	SimClock.get_seconds = 2400.0
	dyn.align_lvlh()
	dyn.attitude.q = (dyn.attitude.q * Quaternion(Vector3.RIGHT, PI)).normalized()
	var camera: Camera3D = main._rig.get_node("Camera3D")
	camera.rotation.x = deg_to_rad(52.0)
	main.get_node("Hud").visible = false
	guide.set_capture_visible(false)
	world._process(0.0)
	if DisplayServer.get_name() != "headless":
		for i in 5:
			await get_tree().process_frame
		get_viewport().get_texture().get_image().save_png(output.path_join("earth_through_window.png"))
		dyn.attitude.q = (dyn.attitude.q * Quaternion(Vector3.RIGHT, PI)).normalized()
		world._process(0.0)
		for i in 5:
			await get_tree().process_frame
		get_viewport().get_texture().get_image().save_png(output.path_join("sky_through_window.png"))
	main.queue_free()
	await get_tree().process_frame
	get_tree().quit(0)
