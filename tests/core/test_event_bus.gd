extends GutTest
## The autoload bus is a contract: every signal declared in event_bus.gd must be
## connectable and emittable with exactly the arguments its declaration names.
## GUT's watch_signals records both the connection and the received parameters.

func test_event_bus_signals_emit_with_declared_args() -> void:
	var script := EventBus.get_script() as Script
	var signals: Array = script.get_script_signal_list()
	assert_gt(signals.size(), 0, "event_bus.gd declares signals")
	var muted := _mute_listeners(&"vfx_requested")
	watch_signals(EventBus)
	for entry: Dictionary in signals:
		var signal_name := StringName(entry.get("name", ""))
		var specs: Array = entry.get("args", [])
		var args := _sample_args(specs)
		_emit(signal_name, args)
		assert_signal_emitted(EventBus, signal_name, "%s is connected and emittable" % signal_name)
		var received: Array = get_signal_parameters(EventBus, signal_name)
		assert_eq(received.size(), specs.size(), "%s keeps its declared arity" % signal_name)
	_restore_listeners(&"vfx_requested", muted)


## The VFX autoload reacts to vfx_requested; mute its real spawner while the
## contract test fires the signal with placeholder arguments.
func _mute_listeners(signal_name: StringName) -> Array:
	var saved: Array = EventBus.get_signal_connection_list(signal_name)
	for conn: Dictionary in saved:
		EventBus.disconnect(signal_name, conn.get("callable") as Callable)
	return saved


func _restore_listeners(signal_name: StringName, saved: Array) -> void:
	for conn: Dictionary in saved:
		EventBus.connect(signal_name, conn.get("callable") as Callable)


func _emit(signal_name: StringName, args: Array) -> void:
	match args.size():
		0:
			EventBus.emit_signal(signal_name)
		1:
			EventBus.emit_signal(signal_name, args[0])
		2:
			EventBus.emit_signal(signal_name, args[0], args[1])
		3:
			EventBus.emit_signal(signal_name, args[0], args[1], args[2])
		4:
			EventBus.emit_signal(signal_name, args[0], args[1], args[2], args[3])
		_:
			fail_test("%s declares more than 4 arguments" % signal_name)


func _sample_args(specs: Array) -> Array:
	var out: Array = []
	for spec: Dictionary in specs:
		out.append(_sample_value(int(spec.get("type", TYPE_NIL))))
	return out


func _sample_value(type: int) -> Variant:
	match type:
		TYPE_BOOL:
			return false
		TYPE_INT:
			return 0
		TYPE_FLOAT:
			return 0.0
		TYPE_STRING:
			return ""
		TYPE_STRING_NAME:
			return &""
		TYPE_VECTOR2:
			return Vector2.ZERO
		TYPE_DICTIONARY:
			return {}
		TYPE_ARRAY:
			return []
		TYPE_PACKED_STRING_ARRAY:
			return PackedStringArray()
		_:
			return null
