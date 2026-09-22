extends GutTest

const CPU := preload("res://src/computer/obc_cpu.gd")
const MemoryImage := preload("res://src/computer/obc_image.gd")


func _image(rows: Array) -> Dictionary:
	return {"format": MemoryImage.FORMAT, "hardware": MemoryImage.HARDWARE,
		"provenance": {"kind": "synthetic", "source": "Independent instruction tests", "program": "TEST", "revision": "1"},
		"sha256": MemoryImage.payload_digest(rows), "syllables": rows}


func _data(rows: Array, sector: int, address: int, bits: int) -> void:
	bits &= CPU.WORD_MASK
	rows.append([sector, 0, address, bits & 8191])
	rows.append([sector, 1, address, bits >> 13])


func _cpu(ops: Array, values: Dictionary = {}, extra: Array = []) -> RefCounted:
	var rows: Array = extra.duplicate(true)
	for i in range(ops.size()):
		rows.append([0, 0, i, CPU.instruction(ops[i][0], ops[i][1])])
	for key in values:
		_data(rows, 0, int(key), int(values[key]))
	var cpu := CPU.new()
	assert_true(cpu.load_image(_image(rows)), cpu.last_error)
	assert_true(cpu.set_powered(true))
	return cpu


func _word(cpu: RefCounted, sector: int, address: int) -> int:
	var index := (sector * 256 + address) * 3
	return cpu.memory[index] | (cpu.memory[index + 1] << 13)


func _exercise() -> RefCounted:
	var cpu := CPU.new()
	var value: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://tests/fixtures/obc/instruction_exercise.json"))
	assert_true(cpu.load_image(value), cpu.last_error)
	cpu.bind_input(35, 16)
	cpu.bind_output(5)
	cpu.bind_output(28)
	cpu.bind_discrete(8, true)
	cpu.set_powered(true)
	return cpu


func test_authored_machine_program_exercises_all_sixteen_opcodes() -> void:
	var cpu := _exercise()
	assert_eq(cpu.run_cycles(30), 30, cpu.fault)
	assert_eq(_word(cpu, 0, 102), 4194304, "0.5 times 0.25 = 0.125, Q25 encoding")
	assert_eq(_word(cpu, 0, 105), 16777216, "memory 0.25 divided by accumulator 0.5 = 0.5")
	assert_eq(_word(cpu, 0, 107), 0, "SPQ without MPY/DIV is store zero")
	assert_eq(_word(cpu, 15, 11), 4194304)
	assert_eq(cpu.memory[(15 * 256 + 11) * 3 + 2], 1234, "stores never modify syllable 2")
	assert_eq(cpu.outputs["5"], CPU.WORD_MASK, "CLD sets all 26 bits before PRO")
	assert_eq(cpu.outputs["28"], 0, "conditional branches skipped the failure path")
	assert_eq([cpu.sector, cpu.syllable, cpu.address], [1, 1, 2])
	assert_eq(cpu.accumulator, 4194304)
	assert_eq(cpu.provenance.kind, "synthetic", "exercise is not historical flight code")


func test_integer_arithmetic_wrap_logic_and_operand_order() -> void:
	for row in [
		[CPU.Op.ADD, 67108863, 1, 0],
		[CPU.Op.ADD, 33554431, 1, 33554432],
		[CPU.Op.SUB, 0, 1, 67108863],
		[CPU.Op.RSU, 5, 3, 67108862],
		[CPU.Op.AND, 42, 15, 10],
		[CPU.Op.CLA, 12, 67108863, 67108863],
	]:
		var cpu := _cpu([[CPU.Op.CLA, 100], [row[0], 101], [CPU.Op.STO, 102]], {100: row[1], 101: row[2]})
		assert_eq(cpu.run_cycles(3), 3, cpu.fault)
		assert_eq(cpu.accumulator, row[3])
		assert_eq(_word(cpu, 0, 102), row[3])


func test_stored_instruction_is_executed_and_survives_a_checkpoint() -> void:
	var cpu := _cpu([[CPU.Op.CLA, 100], [CPU.Op.STO, 2], [CPU.Op.TRA, 2], [CPU.Op.STO, 102]],
		{100: CPU.instruction(CPU.Op.CLA, 101), 101: 42}, [[0, 2, 2, 1234]])
	assert_eq(cpu.run_cycles(2), 2)
	var replay := CPU.new()
	assert_true(replay.restore(JSON.parse_string(JSON.stringify(cpu.snapshot()))), replay.last_error)
	assert_eq(replay.run_cycles(2), 2)
	assert_eq(_word(replay, 0, 102), 42, "STO replaced the loop with CLA")
	assert_eq(replay.memory[8], 1234, "syllable 2 retained")


func test_shift_sign_extension_wrap_and_illegal_codes() -> void:
	for row in [[67108863, 17, 67108863], [33554432, 16, 58720256],
		[33554432, 24, 0], [7, 31, 14], [3, 32, 12], [1234, 0, 0], [1234, 18, 0]]:
		var cpu := _cpu([[CPU.Op.CLA, 100], [CPU.Op.SHF, row[1]]], {100: row[0]})
		assert_eq(cpu.run_cycles(2), 2)
		assert_eq(cpu.accumulator, row[2], str(row))


func test_hop_residual_branches_preserve_the_sector_register() -> void:
	var rows := [[2, 1, 7, CPU.instruction(CPU.Op.TRA, 264)],
		[15, 1, 8, CPU.instruction(CPU.Op.CLA, 101)],
		[15, 1, 9, CPU.instruction(CPU.Op.TRA, 10)],
		[2, 1, 10, CPU.instruction(CPU.Op.STO, 102)]]
	_data(rows, 2, 101, 42)
	var cpu := _cpu([[CPU.Op.HOP, 100]], {100: (2 << 9) | (1 << 14) | 7}, rows)
	assert_eq(cpu.run_cycles(5), 5, cpu.fault)
	assert_eq([cpu.sector, cpu.syllable, cpu.address], [2, 1, 11])
	assert_eq(_word(cpu, 2, 102), 42, "residual instruction still addresses current-sector data")


func test_instruction_counter_uses_nine_bits_and_wraps_without_changing_sector() -> void:
	var rows := [[2, 1, 255, CPU.instruction(CPU.Op.PRO, 56)],
		[15, 1, 0, CPU.instruction(CPU.Op.TRA, 511)],
		[15, 1, 255, CPU.instruction(CPU.Op.PRO, 56)]]
	var cpu := _cpu([[CPU.Op.HOP, 100]], {100: (2 << 9) | (1 << 14) | 255}, rows)
	assert_eq(cpu.run_cycles(2), 2)
	assert_eq(cpu.address, 256)
	assert_eq(cpu.run_cycles(2), 2)
	assert_eq(cpu.address, 0)
	assert_eq(cpu.sector, 2)
	assert_eq(cpu.syllable, 1)


func test_half_word_reads_and_hop_exit_but_disputed_store_traps() -> void:
	var rows := [[2, 1, 5, CPU.instruction(CPU.Op.CLA, 101)],
		[2, 1, 6, CPU.instruction(CPU.Op.HOP, 102)], [2, 2, 101, 8191],
		[2, 2, 102, (3 << 9) | 3], [3, 0, 3, CPU.instruction(CPU.Op.CLA, 103)]]
	_data(rows, 3, 103, 43981)
	var cpu := _cpu([[CPU.Op.HOP, 100]], {100: (1 << 17) | (2 << 9) | (1 << 14) | 5}, rows)
	assert_eq(cpu.run_cycles(2), 2)
	assert_true(cpu.half_word)
	assert_eq(cpu.accumulator, 8191)
	assert_eq(cpu.run_cycles(2), 2)
	assert_false(cpu.half_word)
	assert_eq(cpu.syllable, 0)
	assert_eq(cpu.accumulator, 43981)
	for op in [CPU.Op.STO, CPU.Op.SPQ]:
		var disputed := _cpu([[CPU.Op.HOP, 100], [op, 101]], {100: (1 << 17) | 1})
		assert_eq(disputed.run_cycles(1), 1)
		var before: Dictionary = disputed.snapshot()
		assert_false(disputed.step())
		before.fault = "UNRESOLVED_HALF_WORD_STORE"
		assert_eq(disputed.snapshot(), before, "no invented write behavior")


func test_multiply_precision_signs_parallel_accumulator_and_store() -> void:
	# Expected words independently evaluated as signed binary fractions.
	for row in [[16777216, 8388608, 4194304], [16777219, 8388611, 4194304],
		[50331648, 8388608, 62914560], [50331648, 58720256, 4194304]]:
		var cpu := _cpu([[CPU.Op.CLA, 100], [CPU.Op.MPY, 101], [CPU.Op.ADD, 103], [CPU.Op.SPQ, 102]],
			{100: row[0], 101: row[1], 103: 1})
		assert_eq(cpu.run_cycles(2), 2)
		assert_eq(cpu.ready_cycle, 3)
		assert_eq(cpu.accumulator, row[0], "MPY leaves accumulator intact")
		assert_eq(cpu.run_cycles(2), 2)
		assert_eq(_word(cpu, 0, 102), row[2])
		assert_eq(cpu.accumulator, row[0] + 1, "SPQ does not replace accumulator")


func test_divide_memory_by_accumulator_with_four_intervening_instructions() -> void:
	for row in [[16777216, 8388608, 16777216], [16777216, 58720256, 50331648],
		[50331648, 8388608, 50331648], [25165824, 4194304, 5592404], [16777216, 0, 0]]:
		var cpu := _cpu([[CPU.Op.CLA, 100], [CPU.Op.DIV, 101], [CPU.Op.PRO, 56],
			[CPU.Op.PRO, 56], [CPU.Op.PRO, 56], [CPU.Op.PRO, 56], [CPU.Op.SPQ, 102]], {100: row[0], 101: row[1]})
		assert_eq(cpu.run_cycles(6), 6)
		assert_eq(cpu.ready_cycle, 6)
		assert_eq(cpu.run_cycles(1), 1)
		assert_eq(_word(cpu, 0, 102), row[2])
		assert_eq(cpu.accumulator, row[0])


func test_invalid_arithmetic_and_ambiguous_rounding_stop_before_mutation() -> void:
	for row in [[CPU.Op.DIV, 0, 1, "DIVIDE_BY_ZERO"],
		[CPU.Op.DIV, 8388608, 16777216, "PRODUCT_QUOTIENT_OVERFLOW"],
		[CPU.Op.MPY, 33554432, 33554432, "PRODUCT_QUOTIENT_OVERFLOW"],
		[CPU.Op.DIV, 41943040, 4194304, "UNRESOLVED_NEGATIVE_ROUNDING"],
		[CPU.Op.MPY, 67108860, 4, "UNRESOLVED_NEGATIVE_ROUNDING"]]:
		var cpu := _cpu([[CPU.Op.CLA, 100], [row[0], 101]], {100: row[1], 101: row[2]})
		cpu.step()
		var before: Dictionary = cpu.snapshot()
		assert_false(cpu.step())
		before.fault = row[3]
		assert_eq(cpu.snapshot(), before)
		assert_eq(cpu.run_cycles(10), 0, "fault remains latched")


func test_pipeline_interlocks_and_zero_store() -> void:
	var early := _cpu([[CPU.Op.CLA, 100], [CPU.Op.MPY, 100], [CPU.Op.SPQ, 101]], {100: 16777216})
	assert_eq(early.run_cycles(3), 2)
	assert_eq(early.fault, "EARLY_PRODUCT_QUOTIENT_STORE")
	var overlap := _cpu([[CPU.Op.CLA, 100], [CPU.Op.MPY, 100], [CPU.Op.DIV, 100]], {100: 16777216})
	assert_eq(overlap.run_cycles(3), 2)
	assert_eq(overlap.fault, "UNSTORED_PRODUCT_QUOTIENT")
	var spacing := _cpu([[CPU.Op.CLA, 100], [CPU.Op.DIV, 101], [CPU.Op.PRO, 56], [CPU.Op.PRO, 56],
		[CPU.Op.PRO, 56], [CPU.Op.PRO, 56], [CPU.Op.SPQ, 102], [CPU.Op.MPY, 100]], {100: 16777216, 101: 8388608})
	assert_eq(spacing.run_cycles(8), 7)
	assert_eq(spacing.fault, "MPY_IMMEDIATELY_AFTER_DIV_SPQ")
	var zero := _cpu([[CPU.Op.CLA, 100], [CPU.Op.SPQ, 101]], {100: 123, 101: 456})
	assert_eq(zero.run_cycles(2), 2)
	assert_eq(_word(zero, 0, 101), 0)
	assert_eq(zero.accumulator, 123)


func test_pro_input_or_replace_output_clear_and_cld_all_bits() -> void:
	var cpu := _cpu([[CPU.Op.CLA, 100], [CPU.Op.PRO, 35], [CPU.Op.PRO, 291],
		[CPU.Op.PRO, 5], [CPU.Op.PRO, 261], [CPU.Op.CLD, 8], [CPU.Op.CLD, 9]], {100: 3})
	assert_true(cpu.bind_input(35, 4))
	assert_false(cpu.bind_output(35), "one-way port contract")
	cpu.bind_output(5)
	cpu.bind_discrete(8, true)
	cpu.bind_discrete(9, false)
	cpu.run_cycles(2)
	assert_eq(cpu.accumulator, 7)
	cpu.step()
	assert_eq(cpu.accumulator, 4)
	cpu.step()
	assert_eq(cpu.outputs["5"], 4)
	assert_eq(cpu.accumulator, 4)
	cpu.step()
	assert_eq(cpu.accumulator, 0)
	cpu.step()
	assert_eq(cpu.accumulator, CPU.WORD_MASK)
	cpu.step()
	assert_eq(cpu.accumulator, 0)


func test_unknown_memory_ports_and_invalid_hop_are_explicit() -> void:
	for row in [[[CPU.Op.PRO, 1], {}, "UNBOUND_PRO_PORT"],
		[[CPU.Op.CLD, 1], {}, "UNBOUND_CLD_PORT"],
		[[CPU.Op.CLA, 100], {}, "UNKNOWN_DATA"],
		[[CPU.Op.HOP, 100], {100: 3 << 14}, "INVALID_HOP_SYLLABLE"]]:
		var cpu := _cpu([row[0]], row[1])
		assert_false(cpu.step())
		assert_eq(cpu.fault, row[2])
		assert_eq(cpu.address, 0)
		assert_eq(cpu.cycles, 0)
	var missing := _cpu([[CPU.Op.TRA, 1]])
	assert_eq(missing.run_cycles(2), 1)
	assert_eq(missing.fault, "UNKNOWN_INSTRUCTION")


func test_140_microsecond_cadence_pending_result_and_json_replay() -> void:
	var cpu := _exercise()
	assert_eq(cpu.advance_us(139), 0)
	assert_eq(cpu.advance_us(1), 1)
	assert_eq(cpu.advance_us(210), 1)
	assert_eq(cpu.remainder_us, 70)
	assert_eq(cpu.pending_kind, "MPY")
	var saved: Dictionary = JSON.parse_string(JSON.stringify(cpu.snapshot()))
	var replay := CPU.new()
	assert_true(replay.restore(saved), replay.last_error)
	assert_eq(replay.advance_us(1400), 10)
	for i in range(10):
		assert_eq(cpu.advance_us(140), 1)
	assert_eq(JSON.stringify(replay.snapshot()).sha256_text(), JSON.stringify(cpu.snapshot()).sha256_text(), "bit-exact JSON state after replay")
	assert_eq(cpu.advance_us(0), 0)
	assert_eq(cpu.advance_us(-100), 0)
	assert_eq(cpu.remainder_us, 70)


func test_power_restart_preserves_core_memory_and_stops_elapsed_cycles() -> void:
	var cpu := _exercise()
	cpu.run_cycles(30)
	cpu.set_powered(false)
	var stopped: Dictionary = cpu.snapshot()
	assert_eq(cpu.advance_us(20000), 0)
	assert_eq(cpu.snapshot(), stopped)
	assert_true(cpu.set_powered(true))
	assert_eq([cpu.sector, cpu.syllable, cpu.address, cpu.cycles, cpu.accumulator], [0, 0, 0, 0, 0])
	assert_eq(_word(cpu, 0, 102), 4194304)
	assert_eq(cpu.outputs["5"], 0)
	assert_eq(cpu.pending_kind, "")
	assert_eq(cpu.remainder_us, 0)


func test_image_rejection_is_atomic_and_never_invents_missing_syllables() -> void:
	var cpu := _exercise()
	cpu.run_cycles(2)
	var saved: Dictionary = cpu.snapshot()
	var original: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tests/fixtures/obc/instruction_exercise.json"))
	var bad_images: Array = [null, {}, original.duplicate(true), original.duplicate(true), original.duplicate(true), original.duplicate(true)]
	bad_images[2].syllables[0][3] += 1
	bad_images[3].syllables.append(bad_images[3].syllables[0])
	bad_images[4].syllables[0][0] = 16
	bad_images[5].provenance.kind = "verified"
	for bad in bad_images:
		assert_false(cpu.load_image(bad))
		assert_eq(cpu.snapshot(), saved)
	assert_eq(MemoryImage.validate(original), "", "Python-authored digest agrees with Godot canonical bytes")
	var decoded := MemoryImage.decode_memory(original.syllables)
	assert_eq(decoded[1000], -1, "absent memory is unknown, not zero")


func test_state_rejection_is_atomic_with_pipeline_and_memory_validation() -> void:
	var cpu := _exercise()
	cpu.run_cycles(2)
	var saved: Dictionary = cpu.snapshot()
	for change in [{"accumulator": -1}, {"accumulator": INF}, {"cycles": 0.5},
		{"syllable": 3}, {"address": 512}, {"powered": 1}, {"memory": []},
		{"pending_kind": ""}, {"pending_result": 1}, {"ready_cycle": 100},
		{"last_div_store": 2}, {"remainder_us": 140}, {"image_sha256": "wrong"},
		{"inputs": {"99": 1}}, {"discretes": {"8": 1}}, {"outputs": {"35": 1}}]:
		var bad := saved.duplicate(true)
		bad.merge(change, true)
		assert_false(cpu.restore(bad), str(change))
		assert_eq(cpu.snapshot(), saved, "rejected state leaves running program intact")
	var invalid_memory := saved.duplicate(true)
	invalid_memory.memory[4] = 8192
	assert_false(cpu.restore(invalid_memory))
	assert_eq(cpu.snapshot(), saved)
