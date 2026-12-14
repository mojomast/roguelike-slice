class_name LayerBindDef
extends Resource
## Maps a weapon id (data/layers/binds/) or an essence id
## (data/layers/essence_binds/) onto layers. Missing binds fall back to the
## weapon kind inside LayerLibrary, so an old gun still weaves.

@export var id: StringName
@export var pattern: StringName = &""
@export var behaviors: PackedStringArray = PackedStringArray()
@export var elements: PackedStringArray = PackedStringArray()
@export var triggers: PackedStringArray = PackedStringArray()
