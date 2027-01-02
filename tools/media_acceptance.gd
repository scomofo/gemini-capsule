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
	guide.show_view("audio")
	assert(guide._preview_button.is_visible_in_tree())
	guide._preview_button.pressed.emit()
	assert(audio._preview.playing)
	assert(not audio._archive.playing)
	assert(Bus.command_epoch == epoch and SimClock.get_seconds == get_s)
	main._menu.activate("archive")
	assert(not audio._preview.playing)
	assert(Bus.command_epoch == epoch and SimClock.get_seconds == get_s)
	# Use the orbit preset's powered UHF and the installed cockpit controls.
	# Keep headless playback enabled only for these synchronous checks.
	assert(Bus.get_value("elec.load.uhf_1.powered", false))
	audio.enabled = true
	guide.refresh()
	assert(audio.action_enabled and not audio._action.playing)
	assert(guide._clip_selector.item_count == audio.action_clips.size() and audio.action_clips.size() > 1)
	guide._action_toggle.pressed.emit()
	assert(not audio.action_enabled)
	main._menu.activate("next_clip")
	guide.refresh()
	assert(guide._clip_selector.selected == 1)
	guide._clip_button.pressed.emit()
	assert(audio._action.playing and audio.action_title == audio.action_clips[1].title)
	main._menu.activate("play_clip")
	guide.refresh()
	assert(guide._replay.is_visible_in_tree() and not guide._replay.disabled)
	guide._replay.pressed.emit()
	assert(audio._action.playing and audio.action_title == audio.action_clips[1].title)
	main._menu.activate("play_clip")
	main._menu.activate("calls")
	assert(audio.action_enabled and not audio._action.playing)
	assert(Bus.command_epoch == epoch and SimClock.get_seconds == get_s)
	var calls := {"ComputerOn": "Computer power check", "TimerStart": "Event timer and entry data"}
	for id in calls:
		guide.show_view("checklist")
		main._controls[id].actuate_far(1)
		SimClock.advance(SimClock.FIXED_DT)
		main._controls[id].release()
		guide.show_view("audio")
		assert(audio._action.playing and audio.action_title == calls[id], id)
		assert(guide._now_playing.text.contains(audio.action_title))
		guide._clip_button.pressed.emit()
		assert(not audio._action.playing)
	guide.show_view("checklist")
	assert(Bus.get_value("elec.load.computer.powered", false))
	assert(Bus.get_value("time.event_timer_running", false))
	# Check the actual archived pass at 1x with the real radio power feed.
	SimClock.get_seconds = 349219.0
	main.get_node("Systems/HistoricalComms").publish_state()
	audio._sync_archive()
	assert(audio._archive.playing)
	assert(absf(audio._archive.get_playback_position() - 10.0) < 0.25)
	audio.enabled = DisplayServer.get_name() != "headless"
	audio._stop_archive()
	print("Main scene: delivered audio, guide/wrist playback, cockpit clips, live pass seek and sky wiring passed")
	# These are explicit review poses, not a new mission scenario. The camera
	# stays at the design eye; only flight attitude changes for the Earth view.
	var dyn: Dynamics = main.get_node("Dynamics")
	Mission.load_file("res://assets/data/missions/gemini_4/mission.json").start_in_orbit(dyn)
	# Move the observer with the clock. Advancing only GET leaves the
	# direct-start position deep in eclipse and makes both views black.
	dyn.orbit.propagate(2400.0 - SimClock.get_seconds, 1.0)
	SimClock.get_seconds = 2400.0
	dyn.align_lvlh()
	dyn.attitude.q = (dyn.attitude.q * Quaternion(Vector3.RIGHT, PI)).normalized()
	var camera: Camera3D = main._rig.get_node("Camera3D")
	camera.rotation.x = deg_to_rad(52.0)
	main.get_node("Hud").visible = false
	guide.set_capture_visible(false)
	var pane: Node3D = main.get_node("CabinBlockout/HatchL/Plate/Window")
	var ray := camera.global_position.direction_to(pane.global_position)
	var day_level := 0.0
	for view in ["earth", "sky"]:
		world._process(0.0)
		var centre: Vector3 = world.earth_centre_cabin
		var hits_earth := ray.dot(centre) > 0.0 and ray.cross(centre).length() < Orbit.RE / 1000.0
		if hits_earth != (view == "earth") or world.solar_visibility < 0.99:
			push_error("Media fixture needs a sunlit orbit and the expected sightline: " + view)
			get_tree().quit(1)
			return
		if DisplayServer.get_name() != "headless":
			for i in 5:
				await RenderingServer.frame_post_draw
			var image := get_viewport().get_texture().get_image()
			var level := _aperture_level(image, camera.unproject_position(pane.global_position))
			print("Window %s, GET %.2f, FOV %.1f, Sun %.3f, level %.4f, %s" % [
				view, SimClock.get_seconds, camera.fov, world.solar_visibility, level,
				RenderingServer.get_current_rendering_method()])
			if view == "earth":
				day_level = level
			var path := output.path_join(view + "_through_window.png")
			if image.save_png(path) != OK or level < 0.0 or day_level < 0.05 or (view == "sky" and level >= day_level * 0.8):
				push_error("Missing or indistinguishable Earth/sky capture: " + view)
				get_tree().quit(1)
				return
		if view == "earth":
			dyn.attitude.q = (dyn.attitude.q * Quaternion(Vector3.RIGHT, PI)).normalized()
	main.queue_free()
	await get_tree().process_frame
	get_tree().quit(0)


## Sample a small central area inside the projected aperture at any resolution.
## Relative display-code check only. No calibration or exact GPU hash required.
func _aperture_level(image: Image, centre: Vector2) -> float:
	var offset := maxf(1.0, image.get_height() * 0.006)
	var total := 0.0
	for x in range(-4, 5):
		for y in range(-3, 4):
			var point := Vector2i(centre + Vector2(x, y) * offset)
			if not Rect2i(Vector2i.ZERO, image.get_size()).has_point(point):
				return -1.0
			total += image.get_pixelv(point).get_luminance()
	return total / 63.0
