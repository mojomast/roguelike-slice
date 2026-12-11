class_name SkinManager
extends Node
## Live style switcher: F3/F4 (or EventBus.skin_cycle_requested) and the
## --skin=<id> flag. Broadcasts EventBus.skin_changed so every SkinnedSprite,
## the bullet field and the backdrop re-skin themselves.


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	SkinLibrary.rescan()
	var wanted: String = CliArgs.from_os().skin
	if wanted != "" and not SkinLibrary.select(wanted):
		push_warning("Unknown skin '%s'. Available: %s" % [wanted, ", ".join(SkinLibrary.ids())])
	EventBus.skin_cycle_requested.connect(cycle)
	_announce.call_deferred()


func cycle(direction: int) -> void:
	SkinLibrary.cycle(direction)
	_announce()


func _announce() -> void:
	var skin := SkinLibrary.current()
	EventBus.skin_changed.emit(skin.id, skin.display_name)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("skin_next"):
		cycle(1)
	elif event.is_action_pressed("skin_prev"):
		cycle(-1)
