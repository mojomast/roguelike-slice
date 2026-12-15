class_name InputRecording
extends RefCounted
## Deterministic input replay format for a whole run.
##
## A recording is a header plus a fixed-rate stream of per-frame inputs: an
## integer bitmask built from [constant BTN] and an optional analog aim vector
## quantised to 1/64 of a unit. Identical consecutive frames are run-length
## encoded so idle stretches cost almost nothing.
##
## Binary layout (little-endian):
##   magic      "CDR1" (4 bytes)
##   version    u8
##   seed       s64
##   mode       u16 byte length + UTF-8 bytes
##   pressure   s16
##   frames     u32 total frame count
##   runs       u32 run count
##   each run   u32 repeat count, u16 bits, s16 aim_x, s16 aim_y
##   checksum   u32 (CRC-32 over every preceding byte)
##
## The format is deliberately small and self-checking: every field is read with
## explicit bounds checks and the checksum is verified before any frame data is
## trusted, so [method from_bytes] returns null for truncated or corrupt data.
## All randomness and time come from the caller; this class never reads the
## global RNG, clock or file system outside the injectable save helpers.

const MAGIC := "CDR1"
const VERSION := 1
const DEFAULT_PATH := "user://replay.bin"

## Bit positions for one frame's input. Keep the values stable: recordings
## written by older builds must stay readable.
const BTN := {
	"up": 1 << 0,
	"down": 1 << 1,
	"left": 1 << 2,
	"right": 1 << 3,
	"fire": 1 << 4,
	"bomb": 1 << 5,
	"pick": 1 << 6,
	"pause": 1 << 7,
	"focus": 1 << 8,
	"overdrive": 1 << 9,
}
const BTN_MASK := 0xFFFF
const AIM_SCALE := 64.0
const AIM_MIN := -32768
const AIM_MAX := 32767
const RUN_BYTES := 10
const MIN_BYTES := 29
## Guards against a crafted header asking for an unbounded allocation.
const MAX_FRAMES := 1000000

var version: int = VERSION
var seed_value: int = 0
var mode := ""
var pressure := 0
var cursor := 0

var _bits := PackedInt32Array()
var _aim_x := PackedInt32Array()
var _aim_y := PackedInt32Array()


func _init(p_seed: int = 0, p_mode: String = "", p_pressure: int = 0) -> void:
	seed_value = p_seed
	mode = p_mode
	pressure = p_pressure


## Appends one frame. [param aim] is in normalised units; storage quantises it
## to 1/64 so a replay is byte-identical across machines.
func record(frame_bits: int, aim: Vector2 = Vector2.ZERO) -> void:
	var quantised := quantise_aim(aim)
	_bits.append(frame_bits & BTN_MASK)
	_aim_x.append(quantised.x)
	_aim_y.append(quantised.y)


func frame_count() -> int:
	return _bits.size()


## Returns {"bits": int, "aim": Vector2} for one frame, or {} when out of range.
func frame_at(index: int) -> Dictionary:
	if index < 0 or index >= _bits.size():
		return {}
	return {
		"bits": _bits[index],
		"aim": Vector2(_aim_x[index] / AIM_SCALE, _aim_y[index] / AIM_SCALE),
	}


func header() -> Dictionary:
	return {"version": version, "seed": seed_value, "mode": mode, "pressure": pressure}


## Player-style playback cursor: hands back the current frame and advances.
## Returns {} once the recording is exhausted so callers can stop cleanly.
func next_frame() -> Dictionary:
	if not has_next():
		return {}
	var frame := frame_at(cursor)
	cursor += 1
	return frame


func has_next() -> bool:
	return cursor < _bits.size()


func reset_playback() -> void:
	cursor = 0


## Serialises the recording with run-length encoding and a trailing checksum.
func finish() -> PackedByteArray:
	var out := PackedByteArray()
	out.append_array(MAGIC.to_utf8_buffer())
	_push_u8(out, version)
	_push_s64(out, seed_value)
	var mode_bytes := mode.to_utf8_buffer()
	if mode_bytes.size() > 0xFFFF:
		mode_bytes = mode_bytes.slice(0, 0xFFFF)
	_push_u16(out, mode_bytes.size())
	out.append_array(mode_bytes)
	_push_s16(out, pressure)
	_push_u32(out, _bits.size())
	_push_u32(out, _run_count())
	var i := 0
	while i < _bits.size():
		var j := i + 1
		while j < _bits.size() and _same_frame(i, j):
			j += 1
		_push_u32(out, j - i)
		_push_u16(out, _bits[i])
		_push_s16(out, _aim_x[i])
		_push_s16(out, _aim_y[i])
		i = j
	_push_u32(out, _crc32(out))
	return out


## Parses [param bytes] into a recording, or returns null for anything that
## fails the magic, version, length or checksum checks.
static func from_bytes(bytes: PackedByteArray) -> InputRecording:
	if bytes.size() < MIN_BYTES:
		return null
	if bytes.slice(0, 4) != MAGIC.to_utf8_buffer():
		return null
	var checksum_at := bytes.size() - 4
	if bytes.decode_u32(checksum_at) != _crc32(bytes.slice(0, checksum_at)):
		return null
	var rec := InputRecording.new()
	var at := 4
	rec.version = bytes.decode_u8(at)
	at += 1
	if rec.version != VERSION:
		return null
	rec.seed_value = bytes.decode_s64(at)
	at += 8
	var mode_len := bytes.decode_u16(at)
	at += 2
	if mode_len > checksum_at - at:
		return null
	rec.mode = bytes.slice(at, at + mode_len).get_string_from_utf8()
	at += mode_len
	rec.pressure = bytes.decode_s16(at)
	at += 2
	var total := bytes.decode_u32(at)
	at += 4
	var runs := bytes.decode_u32(at)
	at += 4
	if total > MAX_FRAMES or runs > total:
		return null
	if at + runs * RUN_BYTES != checksum_at:
		return null
	var filled := 0
	for _run in runs:
		var repeat := bytes.decode_u32(at)
		var bits := bytes.decode_u16(at + 4)
		var aim_x := bytes.decode_s16(at + 6)
		var aim_y := bytes.decode_s16(at + 8)
		at += RUN_BYTES
		if repeat == 0 or filled + repeat > total:
			return null
		for _i in repeat:
			rec._bits.append(bits)
			rec._aim_x.append(aim_x)
			rec._aim_y.append(aim_y)
		filled += repeat
	if filled != total:
		return null
	return rec


func save_to(path: String = DEFAULT_PATH) -> Error:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_buffer(finish())
	file.close()
	return OK


static func load_from(path: String = DEFAULT_PATH) -> InputRecording:
	if not FileAccess.file_exists(path):
		return null
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return null
	var bytes := file.get_buffer(file.get_length())
	file.close()
	return from_bytes(bytes)


static func quantise_aim(aim: Vector2) -> Vector2i:
	return Vector2i(
		clampi(roundi(aim.x * AIM_SCALE), AIM_MIN, AIM_MAX),
		clampi(roundi(aim.y * AIM_SCALE), AIM_MIN, AIM_MAX))


func _same_frame(a: int, b: int) -> bool:
	return _bits[a] == _bits[b] and _aim_x[a] == _aim_x[b] and _aim_y[a] == _aim_y[b]


func _run_count() -> int:
	var count := 0
	var i := 0
	while i < _bits.size():
		var j := i + 1
		while j < _bits.size() and _same_frame(i, j):
			j += 1
		count += 1
		i = j
	return count


## CRC-32 (reflected polynomial 0xEDB88320) implemented inline so the format
## does not depend on an external library.
static func _crc32(data: PackedByteArray) -> int:
	var crc := 0xFFFFFFFF
	for byte in data:
		crc ^= byte
		for _bit in 8:
			if crc & 1:
				crc = (crc >> 1) ^ 0xEDB88320
			else:
				crc >>= 1
	return (crc ^ 0xFFFFFFFF) & 0xFFFFFFFF


static func _push_u8(buf: PackedByteArray, value: int) -> void:
	buf.append(value & 0xFF)


static func _push_u16(buf: PackedByteArray, value: int) -> void:
	var at := buf.size()
	buf.resize(at + 2)
	buf.encode_u16(at, value & 0xFFFF)


static func _push_s16(buf: PackedByteArray, value: int) -> void:
	var at := buf.size()
	buf.resize(at + 2)
	buf.encode_s16(at, clampi(value, AIM_MIN, AIM_MAX))


static func _push_u32(buf: PackedByteArray, value: int) -> void:
	var at := buf.size()
	buf.resize(at + 4)
	buf.encode_u32(at, value & 0xFFFFFFFF)


static func _push_s64(buf: PackedByteArray, value: int) -> void:
	var at := buf.size()
	buf.resize(at + 8)
	buf.encode_s64(at, value)
