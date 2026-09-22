## Reviewable interchange for OBC memory, not a decoder for an IBM loader tape.
## Unknown syllables remain unknown; an incomplete dump is never zero-filled.
## A matching digest proves content integrity, not historical authenticity.
extends RefCounted

const FORMAT := "gemini-obc-image-v1"
const HARDWARE := "gemini-pre-atm"
const SYLLABLES := 4096 * 3
const WORD_MASK := (1 << 26) - 1


static func integer(value: Variant, minimum: int, maximum: int) -> bool:
	if value is int:
		return value >= minimum and value <= maximum
	return value is float and is_finite(value) and value == floor(value) and value >= minimum and value <= maximum


## The canonical payload includes the fixed hardware/start convention and every
## supplied syllable, in physical address order. Provenance is separate metadata.
static func payload_digest(rows: Array) -> String:
	var ordered := rows.duplicate(true)
	ordered.sort_custom(func(a: Array, b: Array) -> bool:
		return int(a[0]) * 768 + int(a[2]) * 3 + int(a[1]) < int(b[0]) * 768 + int(b[2]) * 3 + int(b[1]))
	var payload := FORMAT + "\n" + HARDWARE + "\nstart=00:0:000\n"
	for row: Array in ordered:
		payload += "%02d:%d:%03d:%04x\n" % [int(row[0]), int(row[1]), int(row[2]), int(row[3])]
	return payload.sha256_text()


static func validate(value: Variant) -> String:
	if not value is Dictionary:
		return "image must be an object"
	if value.get("format") != FORMAT or value.get("hardware") != HARDWARE:
		return "image requires gemini-obc-image-v1 and gemini-pre-atm hardware"
	var provenance: Variant = value.get("provenance")
	if not provenance is Dictionary:
		return "image requires provenance"
	for key in ["kind", "source", "program", "revision"]:
		if not provenance.get(key) is String or String(provenance[key]).strip_edges().is_empty():
			return "image provenance.%s must be nonempty text" % key
	if provenance.kind not in ["synthetic", "historical_transcription", "historical_binary"]:
		return "image provenance kind is unknown"
	var rows: Variant = value.get("syllables")
	if not rows is Array or rows.is_empty() or rows.size() > SYLLABLES:
		return "image requires 1 through 12288 syllable rows"
	var seen := {}
	for row in rows:
		if not row is Array or row.size() != 4:
			return "syllable row must be [sector, syllable, address, bits]"
		for i in range(4):
			if not integer(row[i], 0, [15, 2, 255, 8191][i]):
				return "syllable row contains an invalid coordinate or 13-bit value"
		var index := int(row[0]) * 768 + int(row[2]) * 3 + int(row[1])
		if seen.has(index):
			return "image has duplicate syllables"
		seen[index] = true
	if not seen.has(0):
		return "image is missing the pre-ATM start at 00:0:000"
	if not value.get("sha256") is String or value.sha256 != payload_digest(rows):
		return "image payload SHA-256 mismatch"
	return ""


static func decode_memory(rows: Array) -> PackedInt32Array:
	var memory := PackedInt32Array()
	memory.resize(SYLLABLES)
	memory.fill(-1)
	for row: Array in rows:
		memory[int(row[0]) * 768 + int(row[2]) * 3 + int(row[1])] = int(row[3])
	return memory
