class_name BackgroundLayerDef
extends Resource
## One parallax layer of a level, back to front in LevelDef.backgrounds.
## `key` is looked up in the level's art set (through its key map), so the
## file can live anywhere under the art set's folders.

@export var key: String = "bg_layer_0"
## Generated stand-in (bg_layer_0..3) used only when none of the level's
## layers have art yet; layers never mix real art and placeholders.
@export var placeholder: String = "bg_layer_0"
## Autoscroll speed in px/s (depth: far layers slow, near layers fast).
@export var speed: float = 8.0
@export var tint: Color = Color.WHITE
## Draw in front of ships (foreground girders, cables).
@export var front: bool = false
