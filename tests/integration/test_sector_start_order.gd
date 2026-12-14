extends GutTest

const MAIN := preload("res://src/core/main.tscn")


func _controller() -> RunController:
	var main: Node = add_child_autofree(MAIN.instantiate())
	var controller := main.get_node("RunController") as RunController
	controller.autoplay = true
	controller.world.set_physics_process(false)
	return controller


func test_sector_started_fires_after_state_is_playing() -> void:
	var controller := _controller()
	var observed_states: Array[int] = []
	var handler := func(_sector: int, _total: int, _stage_name: String) -> void:
		observed_states.append(controller.state)
	EventBus.sector_started.connect(handler)
	controller.start_run(7)
	EventBus.sector_started.disconnect(handler)
	assert_eq(observed_states, [RunController.State.PLAYING])


func test_endless_sector_started_fires_after_state_is_playing() -> void:
	var controller := _controller()
	controller.start_run(7)
	controller.run.sector = RunState.TOTAL_SECTORS - 1
	controller._set_state(RunController.State.DRAFT)
	var observed_states: Array[int] = []
	var handler := func(_sector: int, _total: int, _stage_name: String) -> void:
		observed_states.append(controller.state)
	EventBus.sector_started.connect(handler)
	controller._enter_endless()
	EventBus.sector_started.disconnect(handler)
	assert_eq(observed_states, [RunController.State.PLAYING])
