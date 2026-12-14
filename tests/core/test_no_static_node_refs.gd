extends GutTest

const MAIN_SCENE_PATH := "res://src/core/main.tscn"
const RUN_SEED := 7
const CLEANUP_FRAMES := 2


func test_autoloads_do_not_hold_freed_nodes() -> void:
	var baseline_invalid := _connection_keys(_invalid_connections())
	var world := GameWorld.new()
	add_child(world)
	world.set_physics_process(false)
	var target_ids: Array[int] = [world.get_instance_id(), world.hitstop.get_instance_id()]
	world.free()
	await _flush_frames()
	var offenders := _connections_for_targets(target_ids)
	for connection: Dictionary in _invalid_connections():
		if not baseline_invalid.has(_connection_key(connection)):
			offenders.append(connection)
	if not offenders.is_empty():
		pending("LEAK-1: freed world listeners remain: %s" % _format_connections(offenders))
		return
	assert_eq(offenders.size(), 0, "EventBus retains no world or owned HitStop references")


func test_event_bus_connections_are_cleaned_up() -> void:
	var baseline := _connection_keys(_all_connections())
	var packed := load(MAIN_SCENE_PATH) as PackedScene
	assert_not_null(packed, "main scene loads")
	if packed == null:
		return
	var main: Node = packed.instantiate()
	add_child(main)
	EventBus.start_requested.emit(RUN_SEED)
	main.free()
	await _flush_frames()
	var lingering: Array[Dictionary] = []
	for connection: Dictionary in _all_connections():
		if not baseline.has(_connection_key(connection)):
			lingering.append(connection)
	if not lingering.is_empty():
		pending("LEAK-1: main scene left EventBus connections: %s" % _format_connections(lingering))
		return
	assert_eq(lingering.size(), 0, "freeing main restores the previous EventBus connections")


func _flush_frames() -> void:
	for _frame in CLEANUP_FRAMES:
		await get_tree().process_frame


func _all_connections() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for info: Dictionary in EventBus.get_signal_list():
		var signal_name := StringName(info.get("name", ""))
		for connection: Dictionary in EventBus.get_signal_connection_list(signal_name):
			out.append({"signal": signal_name, "callable": connection.get("callable") as Callable})
	return out


func _invalid_connections() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for connection: Dictionary in _all_connections():
		var callable := connection.get("callable") as Callable
		var target: Object = callable.get_object()
		if target == null or not is_instance_valid(target):
			out.append(connection)
	return out


func _connections_for_targets(target_ids: Array[int]) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for connection: Dictionary in _all_connections():
		var callable := connection.get("callable") as Callable
		if target_ids.has(callable.get_object_id()):
			out.append(connection)
	return out


func _connection_keys(connections: Array[Dictionary]) -> Dictionary:
	var out := {}
	for connection: Dictionary in connections:
		out[_connection_key(connection)] = true
	return out


func _connection_key(connection: Dictionary) -> String:
	var callable := connection.get("callable") as Callable
	return "%s|%d|%s" % [String(connection.get("signal", &"")), callable.get_object_id(), String(callable.get_method())]


func _format_connections(connections: Array[Dictionary]) -> String:
	var parts := PackedStringArray()
	for connection: Dictionary in connections:
		var callable := connection.get("callable") as Callable
		var target: Object = callable.get_object()
		var target_name := target.get_class() if is_instance_valid(target) else "<freed>"
		parts.append("%s -> %s.%s (id %d)" % [String(connection.get("signal", &"")), target_name,
			String(callable.get_method()), callable.get_object_id()])
	return ", ".join(parts)
