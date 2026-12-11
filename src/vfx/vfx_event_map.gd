class_name VfxEventMap
extends Resource
## Data binding from EventBus signal names to VFX ids, so world events
## (player death, power-ups, boss phases...) get effects without gameplay
## code naming any effect. data/vfx/event_map.tres.

## EventBus signal name -> VfxDef id. The first Vector2 argument of the
## signal is used as the position (screen centre if there is none).
@export var bindings: Dictionary = {}
