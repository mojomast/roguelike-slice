class_name ReflectFormationDef
extends Resource
## Authored reflection-encounter formation. Standalone data contract for a
## coordinator WIRE ticket: one lead enemy group plus optional escort group,
## with the timing and spacing that make reflection teachable.

@export var id: StringName
@export var enemy: EnemyDef
@export var count: int = 1
## FormationSlots layout name ("line", "v", "ring", "snake").
@export var slot_layout: String = "line"
## Seconds before the formation starts entering.
@export var entry_delay_s: float = 0.0
## Seconds between consecutive formation members.
@export var spacing_s: float = 0.0
## Text key for the teaching prompt shown with this formation.
@export var teaching_text_key: StringName
## Optional second enemy group spawned alongside the lead group.
@export var escort_enemy: EnemyDef
@export var escort_count: int = 0
