## Offline OBC experiment runner. Never connected to the capsule's actuators.
## godot --headless --path . -s tools/run_obc.gd -- --image FILE --cycles 30
extends SceneTree

const CPU := preload("res://src/computer/obc_cpu.gd")


func _initialize() -> void:
	_run.call_deferred()


func _fail(message: String) -> void:
	printerr(message)
	quit(1)


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var opts := {}
	if args.size() % 2 != 0:
		_fail("options require values: --image FILE | --restore FILE, --cycles N, --ports FILE, --save-state FILE")
		return
	for i in range(0, args.size(), 2):
		if args[i] not in ["--image", "--restore", "--cycles", "--ports", "--save-state"] or opts.has(args[i]):
			_fail("unknown or duplicate option: " + args[i])
			return
		opts[args[i]] = args[i + 1]
	if opts.has("--image") == opts.has("--restore"):
		_fail("choose exactly one --image or --restore")
		return
	var count_text: String = opts.get("--cycles", "1")
	if not count_text.is_valid_int() or int(count_text) < 1 or int(count_text) > 1000000:
		_fail("--cycles must be 1 through 1000000")
		return
	var cpu := CPU.new()
	var restoring := opts.has("--restore")
	var path: String = opts["--restore" if restoring else "--image"]
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		_fail("cannot open " + path)
		return
	var value: Variant = JSON.parse_string(file.get_as_text())
	var loaded: bool = cpu.restore(value) if restoring else cpu.load_image(value)
	if not loaded:
		_fail(cpu.last_error)
		return
	if opts.has("--ports"):
		var ports_file := FileAccess.open(opts["--ports"], FileAccess.READ)
		if ports_file == null:
			_fail("cannot open ports file")
			return
		var ports: Variant = JSON.parse_string(ports_file.get_as_text())
		if not ports is Dictionary:
			_fail("ports must be a JSON object")
			return
		var proposed := cpu.snapshot()
		for name in ["inputs", "outputs", "discretes"]:
			if ports.has(name):
				proposed[name] = ports[name]
		if not cpu.restore(proposed):
			_fail(cpu.last_error)
			return
	if not restoring:
		cpu.set_powered(true)
	var executed := cpu.run_cycles(int(count_text))
	print(JSON.stringify({"model": "documented-instruction-interpreter", "flight_integration": false,
		"program": cpu.provenance, "image_sha256": cpu.image_sha256, "executed": executed,
		"cycles": cpu.cycles, "elapsed_us": cpu.cycles * CPU.CYCLE_US,
		"pc": [cpu.sector, cpu.syllable, cpu.address], "accumulator": cpu.accumulator,
		"outputs": cpu.outputs, "fault": cpu.fault}))
	if opts.has("--save-state"):
		var target := FileAccess.open(opts["--save-state"], FileAccess.WRITE)
		if target == null:
			_fail("cannot write OBC state")
			return
		target.store_string(JSON.stringify(cpu.snapshot()))
	quit(0 if executed == int(count_text) else 2)
