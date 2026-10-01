## A flight is detached before its replacement publishes initial state.
## Its audio must stop observing the bus immediately, including deferred work.
extends GutTest

const AUDIO := preload("res://src/presentation/audio_director.gd")
var clip_path: String


func before_all() -> void:
	# Transport fixture only; this does not substitute for historical recordings.
	clip_path = "user://audio-lifecycle-%s.res" % Time.get_ticks_usec()
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_8_BITS
	stream.mix_rate = 8000
	var samples := PackedByteArray()
	samples.resize(30 * 8000)
	stream.data = samples
	assert_eq(ResourceSaver.save(stream, clip_path), OK)


func after_all() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(clip_path))


func before_each() -> void:
	Bus.reset()
	SimClock.reset()


func test_detached_flight_does_not_count_replacement_control_events() -> void:
	var old: Node = add_child_autofree(AUDIO.new())
	Bus.set_value("ctl.elec.main_batt_1", 0)
	assert_eq(old.counts.get("click", 0), 1)
	old.get_parent().remove_child(old)
	Bus.reset()
	SimClock.reset()
	var replacement: Node = add_child_autofree(AUDIO.new())
	Bus.set_value("ctl.elec.main_batt_1", 1)
	assert_eq(old.counts.get("click", 0), 1, "Detached flight must ignore new controls before queue_free")
	assert_eq(replacement.counts.get("click", 0), 1)
	assert_eq(Bus.get_value("audio.events").get("click", 0), 1, "Only replacement audio owns the new bus")


func test_queued_archive_work_cannot_follow_the_replacement_flight() -> void:
	var old: Node = add_child_autofree(AUDIO.new())
	old.enabled = true
	old.set_process(false)
	Bus.set_value("comms.cue.asset_ready", true)
	Bus.set_value("comms.cue.asset_path", clip_path)
	Bus.set_value("comms.cue.id", "old-flight")
	Bus.set_value("comms.cue.offset_s", 1.0)
	Bus.set_value("comms.cue.active", true)
	old._sync_archive()
	assert_true(old._archive.playing, "Exercise actual playback on the headless audio driver")
	Bus.set_value("comms.cue.offset_s", 2.0) # Leaves deferred sync pending.
	old.get_parent().remove_child(old)
	Bus.reset()
	SimClock.reset()
	var replacement: Node = add_child_autofree(AUDIO.new())
	replacement.enabled = true
	replacement.set_process(false)
	Bus.set_value("comms.cue.asset_ready", true)
	Bus.set_value("comms.cue.asset_path", clip_path)
	Bus.set_value("comms.cue.id", "new-flight")
	Bus.set_value("comms.cue.offset_s", 5.0)
	Bus.set_value("comms.cue.active", true)
	await get_tree().process_frame
	assert_eq(old._archive_cue_id, "", "Pending work must not select the new flight's recording")
	assert_false(old._archive.playing)
	assert_eq(replacement._archive_cue_id, "new-flight")
	assert_true(replacement._archive.playing)
	assert_almost_eq(replacement._archive.get_playback_position(), 5.0, 0.25)
	SimClock.paused = true
	SimClock.rate = 10.0
	assert_false(old._archive_sync_queued, "Detached flight must ignore global clock changes")
	await get_tree().process_frame
	assert_false(replacement._archive.playing, "Active flight still obeys the clock")
