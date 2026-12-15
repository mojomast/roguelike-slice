class_name RouteOptionDef
extends Resource
## One selectable branch of a RouteBranchDef: its enemy set, extra segment
## layers, and the tags that make it distinct from its siblings. Enemy sets
## are either embedded WaveDefs or a path to an existing StageDef.

@export var id: StringName = &""
@export var label_key: String = ""
## Relative selection weight for deterministic seeded picking.
@export var weight: float = 1.0
## Embedded waves, timed from the option's start. Empty = use stage_path.
@export var waves: Array[WaveDef] = []
## Optional res:// path to an existing StageDef whose waves form the enemy set.
@export var stage_path: String = ""
@export var hazard_tag: StringName = &""
@export var reward_tag: StringName = &""
@export var camera_preset_tag: StringName = &""
@export var audio_atmosphere_tag: StringName = &""
@export var movement_tag: StringName = &""
@export var weapon_tag: StringName = &""
@export var objective_tag: StringName = &""
## Layers added on top of the option's segment layers, back to front.
@export var extra_layers: Array[SegmentLayerDef] = []
## Track segment this option rejoins; -1 inherits RouteBranchDef.rejoin_segment.
@export var exit_segment: int = -1
## True when the option is a terminal branch ending on the track's last segment.
@export var ends_route: bool = false


## The waves this option actually spawns (embedded first, else the stage).
func resolved_waves() -> Array[WaveDef]:
	if not waves.is_empty():
		return waves
	if stage_path == "" or not ResourceLoader.exists(stage_path):
		return []
	var res: Resource = load(stage_path)
	if res is StageDef:
		return (res as StageDef).waves
	return []


## Stable signature of the enemy set, used to compare composition.
func enemy_signature() -> String:
	var ids: Array[String] = []
	for w in resolved_waves():
		if w != null and w.enemy != null:
			ids.append(String(w.enemy.id))
	ids.sort()
	return ",".join(ids)


## Stable signature of the extra layers, used to compare composition.
func layer_signature() -> String:
	var names: Array[String] = []
	for l in extra_layers:
		if l != null:
			names.append("%s:%.2f" % [String(l.name), l.factor])
	names.sort()
	return "|".join(names)
