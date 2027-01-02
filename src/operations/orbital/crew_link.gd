## Optional direct link on a trusted private IPv4 network. No listener
## exists until Host is pressed. Only the command seat advances physics.
## Messages are bounded JSON scalar records, never object deserialisation.
extends RefCounted

const SIM := preload("res://src/operations/orbital/exercise.gd")
const PORT := 48267
const PERIOD := 0.10
const TIMEOUT := 6.0
const MAX_MESSAGE := 4096
const MAX_BUFFER := MAX_MESSAGE * 4

var role := "local"
var connected := false
var address := ""
var code := ""
var status := ""
var display := SIM.new()
var _listener: TCPServer
var _peer: StreamPeerTCP
var _receive := PackedByteArray()
var _send := PackedByteArray()
var _quiet := 0.0
var _timer := 0.0
var _sequence := 0
var _round := 0
var _remote_id := ""


static func private_ipv4(ip: String) -> bool:
	if not ip.is_valid_ip_address() or ip.contains(":"):
		return false
	var parts := ip.split(".")
	if parts.size() != 4:
		return false
	for part in parts:
		if str(part.to_int()) != part or part.to_int() < 0 or part.to_int() > 255:
			return false
	return ip == "127.0.0.1" or ip.begins_with("10.") or ip.begins_with("192.168.") \
			or (parts[0] == "172" and parts[1].to_int() >= 16 and parts[1].to_int() <= 31)


static func addresses() -> Array:
	var choices := []
	for ip in IP.get_local_addresses():
		if private_ipv4(ip) and ip != "127.0.0.1" and ip not in choices:
			choices.append(ip)
	choices.append("127.0.0.1")
	return choices


func close(reason := "") -> void:
	if _listener:
		_listener.stop()
	_listener = null
	if _peer:
		_peer.disconnect_from_host()
	_peer = null
	role = "local"
	connected = false
	_receive.clear()
	_send.clear()
	_quiet = 0
	_timer = 0
	_sequence = 0
	_round = 0
	_remote_id = ""
	status = reason
	address = ""
	code = ""


func listen(ip: String, port := PORT) -> bool:
	close()
	if not private_ipv4(ip) or ip not in addresses():
		status = "Choose one of this device’s private IPv4 addresses."
		return false
	_listener = TCPServer.new()
	if _listener.listen(port, ip) != OK:
		close("Could not open this port. Another session may be using it.")
		return false
	role = "host"
	address = ip
	code = str(randi_range(100000, 999999))
	status = "Waiting for pilot · %s · Code %s" % [ip, code]
	return true


func join(ip: String, invite: String, port := PORT) -> bool:
	close()
	if not private_ipv4(ip) or invite.length() != 6 or str(invite.to_int()) != invite or invite.to_int() < 100000:
		status = "Enter the commander's private IPv4 address and six-digit code."
		return false
	_peer = StreamPeerTCP.new()
	if _peer.connect_to_host(ip, port) != OK:
		close("Unable to connect.")
		return false
	role = "pilot"
	address = ip
	code = invite
	status = "Connecting to %s" % ip
	_queue({"join": code})
	return true


func new_round() -> void:
	if role == "host":
		_round += 1


func submit(slot: int) -> void:
	if connected and role == "pilot" and display.s.mode == "running":
		var controls := display.commands(1)
		if slot >= 0 and slot < controls.size():
			_queue({"slot":slot, "label":controls[slot], "round":_round, "stage":display.s.stage})


func _queue(record: Dictionary) -> void:
	var bytes := (JSON.stringify(record) + "\n").to_utf8_buffer()
	if bytes.size() > MAX_MESSAGE or _send.size() + bytes.size() > MAX_BUFFER:
		close("Crew link congested. Exercise paused.")
		return
	_send.append_array(bytes)


func poll(local: SIM, delta: float) -> void:
	if role == "local":
		return
	if role == "host" and not _peer:
		if _listener.is_connection_available():
			_peer = _listener.take_connection()
			_quiet = 0.0
		else:
			return
	_quiet += delta
	_peer.poll()
	if _quiet > TIMEOUT or _peer.get_status() in [StreamPeerTCP.STATUS_NONE, StreamPeerTCP.STATUS_ERROR]:
		close("Crew link lost. Check the address and code.")
		return
	if _peer.get_status() != StreamPeerTCP.STATUS_CONNECTED:
		return
	if _peer.get_available_bytes() > 0:
		var count := _peer.get_available_bytes()
		if count + _receive.size() > MAX_BUFFER:
			close("Crew packet limit exceeded.")
			return
		var result := _peer.get_partial_data(count)
		if result[0] != OK:
			close("Crew link read error.")
			return
		_receive.append_array(result[1])
		var pos := _receive.find(10)
		while pos >= 0:
			if pos > MAX_MESSAGE:
				close("Crew message too long.")
				return
			var record = JSON.parse_string(_receive.slice(0, pos).get_string_from_utf8())
			_receive = _receive.slice(pos + 1)
			if not record is Dictionary or not _handle(local, record):
				close("Crew link rejected. Check both copies and the invitation code.")
				return
			_quiet = 0.0
			pos = _receive.find(10)
	_timer -= delta
	if connected and _timer <= 0.0:
		_timer = PERIOD
		if role == "host":
			_sequence += 1
			_queue({"id":local.data.id, "s":local.s, "sequence":_sequence, "round":_round})
		else:
			_queue({"ack":_sequence})
	if _peer and not _send.is_empty():
		var sent := _peer.put_partial_data(_send)
		if sent[0] != OK:
			close("Crew link write error.")
		else:
			_send = _send.slice(sent[1])


func _handle(local: SIM, record: Dictionary) -> bool:
	if role == "host":
		if not connected:
			if record.get("join") != code:
				return false
			_listener.stop()
			connected = true
			status = "Pilot linked · Commander controls time"
			return true
		if record.has("ack"):
			return _integer(record.ack)
		if not _integer(record.get("slot")):
			return false
		var slot := int(record.slot)
		var labels := local.commands(1)
		# Discard stale button edges after a restart or stage change.
		if record.get("round") == _round and record.get("stage") == local.s.stage \
				and slot >= 0 and slot < labels.size() and record.get("label") == labels[slot]:
			local.command(1, slot)
		return true
	if not record.get("id") is String or not record.get("s") is Dictionary \
			or not _integer(record.get("sequence")) or not _integer(record.get("round")):
		return false
	if record.sequence <= _sequence:
		return false
	if record.id != _remote_id:
		if not display.reset(record.id):
			return false
		_remote_id = record.id
	if not _valid_state(record.s):
		return false
	display.s = record.s
	_round = int(record.round)
	_sequence = int(record.sequence)
	status = "Pilot linked · Commander controls time"
	connected = true
	return true


func _integer(value: Variant) -> bool:
	return (value is int or value is float) and is_finite(value) and absf(value) < 1e9 and value == int(value)


func _valid_state(state: Dictionary) -> bool:
	if state.size() != display.s.size() or state.get("mode") not in SIM.MODES:
		return false
	for key in display.s:
		if not state.has(key):
			return false
		var value = state[key]
		match typeof(display.s[key]):
			TYPE_BOOL:
				if not value is bool: return false
			TYPE_STRING:
				if not value is String or value.length() > 200: return false
			TYPE_INT, TYPE_FLOAT:
				if not (value is int or value is float) or not is_finite(value) or absf(value) > 1e8:
					return false
			_: return false
	if not _integer(state.stage) or state.stage < 0 or state.time < 0.0:
		return false
	match display.data.kind:
		"burn":
			return state.stage < display.data.goals_km.size() and state.peri == display.data.perigee_km \
					and state.apogee >= state.peri and state.apogee < 5000 and absf(state.command) <= display.data.budget \
					and state.coast >= 0.0 and state.coast <= SIM.COAST
		"eva":
			return _integer(state.line) and abs(state.line) <= 1 and _integer(state.clip) \
					and state.clip >= 0 and state.clip <= SIM.STEPS and state.rope >= 0.0 and state.rope <= display.data.tether_m \
					and state.x >= 0.0 and state.x <= display.data.tether_m + 0.13
		"endurance":
			return state.time <= display.data.days * display.data.seconds_per_day + SIM.DT \
					and absf(state.battery) <= 100 and absf(state.pressure) <= 100
		"approach":
			return absf(state.x) < 10000 and absf(state.z) < 10000 and absf(state.y) < 10000
	return true
