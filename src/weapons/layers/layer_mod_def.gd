class_name LayerModDef
extends Resource
## A pickup or draft card that slots one or more layers. `upgrade_id` ties it
## to an existing UpgradeDef so drafting that card slots the layer without a
## new rule key. data/layers/mods/<id>.tres.

@export var id: StringName
@export var display_name: String = ""
@export_multiline var blurb: String = ""
@export var grants: PackedStringArray = PackedStringArray()
## When this upgrade is in the run, the mod slots itself.
@export var upgrade_id: StringName = &""
@export var color: Color = Color.WHITE
