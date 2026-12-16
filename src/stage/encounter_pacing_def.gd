class_name EncounterPacingDef
extends Resource

@export_range(0.0, 120.0, 0.05) var intro_duration_s: float = 3.0
@export_range(0.0, 120.0, 0.05) var build_up_duration_s: float = 8.0
@export_range(0.0, 120.0, 0.05) var pressure_duration_s: float = 10.0
@export_range(0.0, 120.0, 0.05) var peak_duration_s: float = 5.0
@export_range(0.0, 120.0, 0.05) var recovery_duration_s: float = 6.0
@export_range(0.0, 120.0, 0.05) var reward_duration_s: float = 4.0

@export_range(0.0, 1.0, 0.01) var intro_intensity: float = 0.10
@export_range(0.0, 1.0, 0.01) var build_up_intensity: float = 0.35
@export_range(0.0, 1.0, 0.01) var pressure_intensity: float = 0.70
@export_range(0.0, 1.0, 0.01) var peak_intensity: float = 1.0
@export_range(0.0, 1.0, 0.01) var recovery_intensity: float = 0.12
@export_range(0.0, 1.0, 0.01) var reward_intensity: float = 0.0

@export_range(0.0, 4.0, 0.05) var min_spawn_scale: float = 0.0
@export_range(0.0, 4.0, 0.05) var max_spawn_scale: float = 1.35
@export_range(0.0, 1.0, 0.01) var safety_spawn_scale: float = 0.10
@export_range(0, 512, 1) var max_immediate_threats: int = 36
@export_range(0.0, 1.0, 0.01) var min_free_movement_area: float = 0.16
@export_range(0.0, 60.0, 0.1) var dead_period_s: float = 5.0

@export_range(0.1, 30.0, 0.1) var performance_window_s: float = 4.0
@export_range(0.0, 30.0, 0.1) var performance_warmup_s: float = 1.0
@export_range(0.01, 60.0, 0.01) var fast_clear_kills_per_second: float = 2.5
@export_range(0.1, 1.0, 0.05) var min_combat_phase_scale: float = 0.55
@export_range(0.0, 30.0, 0.1) var recent_damage_grace_s: float = 2.0
