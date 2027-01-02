## Ideal contacts from SEDR 300 IV pp. 4-43..48 and Fig. 4-10 (SC-4).
## This module evaluates live bus/switch/breaker truth, without advancing state.
extends RefCounted

static var _feeds: Dictionary = {}
const DEFINITIONS_PATH := "res://assets/data/spacecraft/sequence_feeds.json"


static func definitions() -> Dictionary:
	if _feeds.is_empty():
		var parsed = JSON.parse_string(FileAccess.get_file_as_string(DEFINITIONS_PATH))
		var feeds = parsed.get("feeds", null) if parsed is Dictionary else null
		assert(feeds is Dictionary, "Malformed sequence feed definitions at %s" % DEFINITIONS_PATH)
		_feeds = feeds
	return _feeds


static func bus(name: String) -> bool:
	return bool(Bus.get_value("elec.bus.%s.powered" % name, false))


static func armed(group: String) -> bool:
	if group == "":
		return true
	if group == "retro" and abort_contact():
		# SC-4 K3-38/K3-88 bypass RETRO PWR; they do NOT arm LANDING.
		return true
	var channel: String = {"bia": "boost_insert_arm", "retro": "retro_power_arm", "landing": "landing_arm"}[group]
	return int(Bus.get_value("ctl.seq." + channel, 0)) == 1


static func powered(id: String) -> bool:
	var feed: Dictionary = definitions()[id]
	return bus(feed["bus"]) and bool(Bus.get_value(feed["breaker"], true)) and armed(feed.get("arm", ""))


static func either(prefix: String) -> bool:
	return powered(prefix + "_1") or powered(prefix + "_2")


static func abort_contact() -> bool:
	return int(Bus.get_value("ctl.seq.abort_handle", 0)) == 2 and either("boost_insert")


static func retro_squib() -> bool:
	return armed("retro") and (bus("oams_squib_1") or bus("oams_squib_2"))


## Normal firing circuits only. The emergency salvo has individual motor
## contacts. Guidance and separation checks are crew procedure, not wiring.
static func retro_ready(feed: String) -> bool:
	if not powered(feed) or not retro_squib():
		return false
	for i in range(1, 5):
		if int(Bus.get_value("ctl.seq.retro_squib_%d" % i, 0)) != 1:
			return false
	return true


static func publish() -> void:
	for id in definitions():
		Bus.set_value("elec.feed.%s.powered" % id, powered(id))
