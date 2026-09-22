## Documented pre-ATM Gemini instruction interpreter. This is an offline
## reconstruction/verification tool; no recovered SC4 operational program is
## bundled. See OBC_EXECUTION.md for source conflicts and deliberate traps.
extends RefCounted

const MemoryImage := preload("res://src/computer/obc_image.gd")
const WORD_MASK := (1 << 26) - 1
const SIGN := 1 << 25
const CYCLE_US := 140
const FORMAT := "gemini-obc-cpu-state-v1"
enum Op { HOP, DIV, PRO, RSU, ADD, SUB, CLA, AND, MPY, TRA, SHF, TMI, STO, SPQ, CLD, TNZ }

var memory := PackedInt32Array()
var image_sha256 := ""
var provenance: Dictionary = {}
var powered := false
var accumulator := 0
var sector := 0
var syllable := 0
# Includes A9: residual addressing does not overwrite the sector register.
var address := 0
var half_word := false
var cycles := 0
var remainder_us := 0
var pending_kind := ""
var pending_result := 0
var ready_cycle := -1
var last_div_store := -2
var fault := ""
var last_error := ""
# Explicit laboratory ports. Physical spacecraft peripheral protocols have
# not been implemented. A read of an unbound port faults instead of returning 0.
var inputs: Dictionary = {}
var outputs: Dictionary = {}
var discretes: Dictionary = {}


static func instruction(op: int, operand: int) -> int:
	return (op << 9) | operand


static func signed_word(bits: int) -> int:
	return bits - (1 << 26) if bits & SIGN else bits


func load_image(value: Variant) -> bool:
	last_error = MemoryImage.validate(value)
	if not last_error.is_empty():
		return false
	var next_memory: PackedInt32Array = MemoryImage.decode_memory(value.syllables)
	memory = next_memory
	image_sha256 = value.sha256
	provenance = value.provenance.duplicate(true)
	inputs.clear()
	outputs.clear()
	discretes.clear()
	powered = false
	_reset_registers()
	return true


func _reset_registers() -> void:
	accumulator = 0
	sector = 0
	syllable = 0
	address = 0
	half_word = false
	cycles = 0
	remainder_us = 0
	pending_kind = ""
	pending_result = 0
	ready_cycle = -1
	last_div_store = -2
	fault = ""


func set_powered(value: bool) -> bool:
	if value and memory.is_empty():
		last_error = "no image loaded"
		return false
	if value and not powered:
		# Ferrite memory survives. A power-on starts instruction 00:0:000.
		_reset_registers()
		for key in outputs:
			outputs[key] = 0
	powered = value
	return true


## Port arguments are octal YX encoded as integer values, e.g. 034 == 28.
## Strings in the dictionaries make JSON round trips lossless.
func bind_input(port: int, bits: int = 0) -> bool:
	if port < 0 or port > 63 or bits < 0 or bits > WORD_MASK or outputs.has(str(port)):
		return false
	inputs[str(port)] = bits
	return true


func bind_output(port: int) -> bool:
	if port < 0 or port > 63 or inputs.has(str(port)):
		return false
	outputs[str(port)] = 0
	return true


func bind_discrete(port: int, active: bool = false) -> bool:
	if port < 0 or port > 63:
		return false
	discretes[str(port)] = active
	return true


func _physical_word(operand: int) -> int:
	return (15 if operand & 256 else sector) * 256 + (operand & 255)


func _read_data(operand: int) -> int:
	var index := _physical_word(operand) * 3
	if half_word:
		return memory[index + 2]
	if memory[index] < 0 or memory[index + 1] < 0:
		return -1
	return memory[index] | (memory[index + 1] << 13)


func _store_data(operand: int, bits: int) -> void:
	var index := _physical_word(operand) * 3
	memory[index] = bits & 8191
	memory[index + 1] = (bits >> 13) & 8191


func _stop(reason: String) -> bool:
	fault = reason
	return false


## One instruction cycle. Simulator traps preserve the faulting PC, accumulator
## and memory. They diagnose unresolved/invalid execution, not a hardware MALF.
func step() -> bool:
	if not powered or not fault.is_empty():
		return false
	var bits := memory[_physical_word(address) * 3 + syllable]
	if bits < 0:
		return _stop("UNKNOWN_INSTRUCTION")
	var op := bits >> 9
	var operand := bits & 511
	var next_address := (address + 1) & 511
	var data := 0
	if op in [Op.HOP, Op.DIV, Op.RSU, Op.ADD, Op.SUB, Op.CLA, Op.AND, Op.MPY]:
		data = _read_data(operand)
		if data < 0:
			return _stop("UNKNOWN_DATA")
	if half_word and op in [Op.STO, Op.SPQ]:
		# SEDR 300 8-92 and IBM 66-542-01A 4.1.2.1 disagree. Do not
		# silently choose between no write and a ten-bit write for SC4.
		return _stop("UNRESOLVED_HALF_WORD_STORE")
	match op:
		Op.HOP:
			var next_syllable := (data >> 14) & 3
			if next_syllable == 3:
				return _stop("INVALID_HOP_SYLLABLE")
			sector = (data >> 9) & 15
			syllable = next_syllable
			half_word = bool(data & (1 << 17))
			next_address = data & 511
		Op.DIV, Op.MPY:
			if not pending_kind.is_empty():
				return _stop("UNSTORED_PRODUCT_QUOTIENT")
			var result := 0
			if op == Op.MPY:
				if last_div_store == cycles - 1:
					return _stop("MPY_IMMEDIATELY_AFTER_DIV_SPQ")
				var product := (signed_word(accumulator) >> 2) * (signed_word(data) >> 2)
				# 24-bit factors; IBM instruction footnote makes low 2 output
				# bits zero. Negative inexact rounding is not resolved by these
				# sources, so require an exact retained result in that case.
				if product < 0 and (product & ((1 << 23) - 1)) != 0:
					return _stop("UNRESOLVED_NEGATIVE_ROUNDING")
				result = (product >> 23) << 2
			else:
				var divisor := signed_word(accumulator)
				if divisor == 0:
					return _stop("DIVIDE_BY_ZERO")
				var numerator := signed_word(data) * (1 << 23)
				if (numerator < 0) != (divisor < 0) and numerator % divisor != 0:
					return _stop("UNRESOLVED_NEGATIVE_ROUNDING")
				@warning_ignore("integer_division")
				result = (numerator / divisor) << 2
			if result < -SIGN or result >= SIGN:
				return _stop("PRODUCT_QUOTIENT_OVERFLOW")
			pending_result = result & WORD_MASK
			pending_kind = "MPY" if op == Op.MPY else "DIV"
			# SEDR hardware description 8-94/8-102: one/four intervening
			# instructions, SPQ on the third/sixth cycle including MPY/DIV.
			ready_cycle = cycles + (2 if op == Op.MPY else 5)
		Op.PRO:
			var key := str(operand & 63)
			if operand == 56: # PRO70, documented no-op (IBM 66-542-01A p.7).
				pass
			elif inputs.has(key):
				accumulator = int(inputs[key]) if operand & 256 else accumulator | int(inputs[key])
			elif outputs.has(key):
				outputs[key] = accumulator
				if operand & 256:
					accumulator = 0
			else:
				return _stop("UNBOUND_PRO_PORT")
		Op.RSU:
			accumulator = (data - accumulator) & WORD_MASK
		Op.ADD:
			accumulator = (accumulator + data) & WORD_MASK
		Op.SUB:
			accumulator = (accumulator - data) & WORD_MASK
		Op.CLA:
			accumulator = data
		Op.AND:
			accumulator &= data
		Op.TRA:
			next_address = operand
		Op.SHF:
			var x := operand & 7
			var y := (operand >> 3) & 7
			if y == 3 or y == 4:
				accumulator = (accumulator << (y - 2)) & WORD_MASK
			elif y == 2 and x in [0, 1]:
				accumulator = (signed_word(accumulator) >> (2 - x)) & WORD_MASK
			else:
				accumulator = 0
		Op.TMI:
			if accumulator & SIGN:
				next_address = operand
		Op.STO:
			_store_data(operand, accumulator)
		Op.SPQ:
			if not pending_kind.is_empty() and cycles < ready_cycle:
				return _stop("EARLY_PRODUCT_QUOTIENT_STORE")
			_store_data(operand, pending_result)
			if pending_kind == "DIV":
				last_div_store = cycles
			pending_kind = ""
			pending_result = 0
			ready_cycle = -1
		Op.CLD:
			var key := str(operand & 63)
			if not discretes.has(key):
				return _stop("UNBOUND_CLD_PORT")
			accumulator = WORD_MASK if discretes[key] else 0
		Op.TNZ:
			if accumulator != 0:
				next_address = operand
	address = next_address
	cycles += 1
	return true


func run_cycles(count: int) -> int:
	var executed := 0
	for _i in range(maxi(count, 0)):
		if not step():
			break
		executed += 1
	return executed


func advance_us(elapsed_us: int) -> int:
	if elapsed_us <= 0 or not powered or not fault.is_empty():
		return 0
	var available := remainder_us + elapsed_us
	@warning_ignore("integer_division")
	var count := available / CYCLE_US
	remainder_us = available % CYCLE_US
	return run_cycles(count)


func snapshot() -> Dictionary:
	return {"format": FORMAT, "image_sha256": image_sha256, "provenance": provenance.duplicate(true),
		"memory": Array(memory), "powered": powered, "accumulator": accumulator,
		"sector": sector, "syllable": syllable, "address": address, "half_word": half_word,
		"cycles": cycles, "remainder_us": remainder_us, "pending_kind": pending_kind,
		"pending_result": pending_result, "ready_cycle": ready_cycle, "last_div_store": last_div_store,
		"fault": fault, "inputs": inputs.duplicate(), "outputs": outputs.duplicate(), "discretes": discretes.duplicate()}


static func validate_state(value: Variant) -> String:
	if not value is Dictionary or value.get("format") != FORMAT:
		return "invalid OBC state format"
	for key in ["powered", "half_word"]:
		if not value.get(key) is bool:
			return "OBC %s must be boolean" % key
	for key in ["image_sha256", "fault", "pending_kind"]:
		if not value.get(key) is String:
			return "OBC %s must be text" % key
	var hash_pattern := RegEx.create_from_string("^[0-9a-f]{64}$")
	if hash_pattern.search(value.image_sha256) == null or not value.get("provenance") is Dictionary:
		return "OBC state requires image identity"
	for key in ["kind", "source", "program", "revision"]:
		if not value.provenance.get(key) is String or String(value.provenance[key]).strip_edges().is_empty():
			return "invalid OBC provenance"
	if value.provenance.kind not in ["synthetic", "historical_transcription", "historical_binary"]:
		return "invalid OBC provenance kind"
	var ranges := {"accumulator": [0, WORD_MASK], "sector": [0, 15], "syllable": [0, 2],
		"address": [0, 511], "cycles": [0, 1 << 40], "remainder_us": [0, CYCLE_US - 1],
		"pending_result": [0, WORD_MASK], "ready_cycle": [-1, (1 << 40) + 5], "last_div_store": [-2, 1 << 40]}
	for key in ranges:
		if not MemoryImage.integer(value.get(key), ranges[key][0], ranges[key][1]):
			return "invalid OBC %s" % key
	if value.pending_kind not in ["", "MPY", "DIV"]:
		return "invalid pending OBC operation"
	if value.pending_kind == "":
		if int(value.ready_cycle) != -1 or int(value.pending_result) != 0:
			return "idle OBC arithmetic has a pending result"
	elif int(value.ready_cycle) < 0 or int(value.ready_cycle) > int(value.cycles) + 4 or (int(value.pending_result) & 3) != 0:
		return "invalid OBC result timing or precision"
	if int(value.last_div_store) >= int(value.cycles) or int(value.last_div_store) == -1:
		return "invalid OBC last division store"
	if not value.get("memory") is Array or value.memory.size() != MemoryImage.SYLLABLES:
		return "OBC memory must have 12288 syllables"
	for bits in value.memory:
		if not MemoryImage.integer(bits, -1, 8191):
			return "invalid OBC memory syllable"
	for name in ["inputs", "outputs", "discretes"]:
		if not value.get(name) is Dictionary:
			return "invalid OBC port map"
		for key in value[name]:
			if not key is String or not key.is_valid_int() or key != str(int(key)) or int(key) < 0 or int(key) > 63:
				return "invalid OBC port number"
			if name == "discretes":
				if not value[name][key] is bool:
					return "invalid OBC discrete value"
			elif not MemoryImage.integer(value[name][key], 0, WORD_MASK):
				return "invalid OBC port word"
			if name == "outputs" and value.inputs.has(key):
				return "OBC port cannot be both input and output"
	return ""


func restore(value: Variant) -> bool:
	last_error = validate_state(value)
	if not last_error.is_empty():
		return false
	# Validation above completes before any execution state is changed.
	for key in ["image_sha256", "powered", "accumulator", "sector", "syllable", "address", "half_word",
		"cycles", "remainder_us", "pending_kind", "pending_result", "ready_cycle", "last_div_store", "fault"]:
		set(key, value[key])
	memory = PackedInt32Array(value.memory)
	provenance = value.provenance.duplicate(true)
	# JSON numbers parse as doubles; normalize bit words back to integers.
	inputs.clear()
	outputs.clear()
	for key in value.inputs:
		inputs[key] = int(value.inputs[key])
	for key in value.outputs:
		outputs[key] = int(value.outputs[key])
	discretes = value.discretes.duplicate()
	return true
