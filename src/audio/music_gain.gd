class_name MusicGain
extends RefCounted
## One writer for the Music bus: configured base plus source-owned attenuation.
## Never infer a new base from a bus that already includes a live duck.

const BUS := &"Music"

static var _base_db := 0.0
static var _offsets: Dictionary = {}


static func ensure_bus() -> int:
	var idx := AudioServer.get_bus_index(BUS)
	if idx < 0:
		AudioServer.add_bus()
		idx = AudioServer.bus_count - 1
		AudioServer.set_bus_name(idx, BUS)
		AudioServer.set_bus_send(idx, &"Master")
	return idx


## Settings can change the base even during a duck; its mute flag is separate.
static func set_base_db(value: float) -> void:
	_base_db = value
	_apply(ensure_bus())


## Replaces this source's attenuation, so refreshing a duck cannot compound it.
static func set_offset(source: Object, value: float) -> void:
	var offset := minf(value, 0.0)
	if is_zero_approx(offset):
		release(source)
		return
	var idx := ensure_bus()
	if _offsets.is_empty():
		# A cold/idle bus may come from the project layout or editor mix.
		_base_db = AudioServer.get_bus_volume_db(idx)
	_offsets[source.get_instance_id()] = offset
	_apply(idx)


## Directors release only their contribution, including when leaving the tree.
static func release(source: Object) -> void:
	if _offsets.erase(source.get_instance_id()):
		_apply(ensure_bus())


static func _apply(idx: int) -> void:
	var mixed := _base_db
	for offset: float in _offsets.values():
		mixed += offset
	AudioServer.set_bus_volume_db(idx, mixed)
