class_name VfxEventBinder
extends Node
## Connects every binding in a VfxEventMap to the matching EventBus signal
## and plays the bound effect when it fires.

const DEFAULT_MAP := "res://data/vfx/event_map.tres"

@export var map: VfxEventMap

var played: Dictionary = {}


func _ready() -> void:
	if map == null and ResourceLoader.exists(DEFAULT_MAP):
		map = load(DEFAULT_MAP)
	if map == null:
		return
	for sig: String in map.bindings:
		if not EventBus.has_signal(sig):
			push_error("VfxEventMap binds unknown EventBus signal '%s'" % sig)
			continue
		EventBus.connect(sig, _on_event.bind(StringName(sig)))


func _on_event(...args: Array) -> void:
	var sig: StringName = args.pop_back()
	var pos := Vector2(640, 360)
	for a in args:
		if a is Vector2:
			pos = a
			break
	var id := StringName(map.bindings[String(sig)])
	played[id] = int(played.get(id, 0)) + 1
	VFX.play(id, pos)
