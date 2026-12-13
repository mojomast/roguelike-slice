class_name SeedCode
extends RefCounted
## Shareable run codes. A code packs the run seed, mode, Pew Pressure level
## and a short list of modifier ids into uppercase base32, grouped in fours
## and protected by a two-character checksum. Pure static helpers; a later
## ticket wires this into the title screen and the run controllers.
##
## Modifier ids are never spelled out in the code. The caller passes an
## explicit table mapping id -> one base32 symbol, so codes stay short and the
## vocabulary can grow without changing the format. Decode reverses the same
## table; without one it returns the raw symbols as ids.

## 32 symbols, no I, O, 0 or 1, so a code never spells an ambiguous letter.
const ALPHABET := "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"
const MODES := ["normal", "pressure", "daily"]
const MAX_PRESSURE := 8
const PRESSURE_BASE := MAX_PRESSURE + 1
const SEED_SYMBOLS := 7
const CHECKSUM_SYMBOLS := 2
const CHECKSUM_BASE := 1 << (5 * CHECKSUM_SYMBOLS)
const GROUP_SIZE := 4
const MAX_SEED := 0xFFFFFFFF
const FNV_OFFSET := 0x811C9DC5
const FNV_PRIME := 0x01000193
## Typed look-alikes for excluded characters. Decode maps them before the
## checksum runs, so a player who types I/O/0/1 still gets the right run.
const LOOK_ALIKES := {"0": "Q", "O": "Q", "1": "L", "I": "L"}


## Encodes a run description, or returns "" when any field is invalid or a
## modifier id is missing from the table.
static func encode(desc: Dictionary, modifier_table: Dictionary) -> String:
	var seed_v: Variant = desc.get("seed")
	if typeof(seed_v) != TYPE_INT:
		return ""
	var seed_value: int = int(seed_v)
	if seed_value < 0 or seed_value > MAX_SEED:
		return ""
	var mode_v: Variant = desc.get("mode")
	if typeof(mode_v) != TYPE_STRING:
		return ""
	var mode: String = str(mode_v)
	var mode_index: int = int(MODES.find(mode))
	if mode_index < 0:
		return ""
	var pressure_v: Variant = desc.get("pressure", 0)
	if typeof(pressure_v) != TYPE_INT:
		return ""
	var pressure: int = int(pressure_v)
	if pressure < 0 or pressure > MAX_PRESSURE:
		return ""
	var mods_v: Variant = desc.get("modifier_ids", [])
	if not (mods_v is Array):
		return ""
	var mods: Array = mods_v as Array
	var body := _encode_int(seed_value, SEED_SYMBOLS)
	body += ALPHABET[mode_index * PRESSURE_BASE + pressure]
	body += ALPHABET[mods.size()]
	var used: Dictionary = {}
	for id_v in mods:
		if typeof(id_v) != TYPE_STRING:
			return ""
		var id: String = str(id_v)
		var token_v: Variant = modifier_table.get(id)
		if typeof(token_v) != TYPE_STRING:
			return ""
		var token: String = str(token_v)
		if token.length() != 1 or ALPHABET.find(token) < 0:
			return ""
		if used.has(token):
			return ""
		used[token] = true
		body += token
	return _grouped(body, _checksum_symbols(body))


## Decodes a code into {seed, mode, pressure, modifier_ids}, or {} when the
## checksum, shape or a modifier symbol is wrong.
static func decode(code: String, modifier_table: Dictionary = {}) -> Dictionary:
	var clean := _normalize(code)
	var body_length := clean.length() - CHECKSUM_SYMBOLS
	var min_body := SEED_SYMBOLS + 2
	if body_length < min_body:
		return {}
	var body := clean.substr(0, body_length)
	var given := clean.substr(body_length, CHECKSUM_SYMBOLS)
	if given != _checksum_symbols(body):
		return {}
	var seed_value := _decode_int(body.substr(0, SEED_SYMBOLS))
	if seed_value < 0:
		return {}
	var mode_symbol := int(ALPHABET.find(body[SEED_SYMBOLS]))
	if mode_symbol < 0:
		return {}
	var mode_index := int(mode_symbol / float(PRESSURE_BASE))
	var pressure := mode_symbol - mode_index * PRESSURE_BASE
	if mode_index >= MODES.size():
		return {}
	var count_symbol := int(ALPHABET.find(body[SEED_SYMBOLS + 1]))
	if count_symbol < 0:
		return {}
	if body.length() != SEED_SYMBOLS + 2 + count_symbol:
		return {}
	var reverse: Dictionary = _reverse_table(modifier_table)
	var ids: Array[String] = []
	for i in count_symbol:
		var at := SEED_SYMBOLS + 2 + i
		var token := body.substr(at, 1)
		if not reverse.is_empty():
			if not reverse.has(token):
				return {}
			ids.append(str(reverse[token]))
		else:
			ids.append(token)
	return {"seed": seed_value, "mode": str(MODES[mode_index]), "pressure": pressure, "modifier_ids": ids}


static func _encode_int(value: int, symbols: int) -> String:
	var out := ""
	var remaining := value
	for i in symbols:
		var digit := remaining & 31
		out = ALPHABET[digit] + out
		remaining = remaining >> 5
	return out


static func _decode_int(symbols: String) -> int:
	var value := 0
	for i in symbols.length():
		var digit := int(ALPHABET.find(symbols[i]))
		if digit < 0:
			return -1
		value = (value << 5) | digit
	return value


static func _checksum_symbols(body: String) -> String:
	var h := FNV_OFFSET
	for i in body.length():
		h = ((h ^ body.unicode_at(i)) * FNV_PRIME) & 0xFFFFFFFF
	var checksum := h & (CHECKSUM_BASE - 1)
	return ALPHABET[checksum >> 5] + ALPHABET[checksum & 31]


static func _normalize(code: String) -> String:
	var out := ""
	for i in code.length():
		var c := code.substr(i, 1).to_upper()
		if c == "-" or c == " " or c == "\t":
			continue
		if LOOK_ALIKES.has(c):
			c = str(LOOK_ALIKES[c])
		out += c
	return out


static func _grouped(body: String, checksum: String) -> String:
	var groups: PackedStringArray = []
	var at := 0
	while at < body.length():
		groups.append(body.substr(at, GROUP_SIZE))
		at += GROUP_SIZE
	groups.append(checksum)
	return "-".join(groups)


static func _reverse_table(modifier_table: Dictionary) -> Dictionary:
	var reverse: Dictionary = {}
	for key in modifier_table.keys():
		var token_v: Variant = modifier_table[key]
		if typeof(token_v) != TYPE_STRING:
			continue
		var token: String = str(token_v)
		if token.length() == 1 and ALPHABET.find(token) >= 0:
			reverse[token] = str(key)
	return reverse
