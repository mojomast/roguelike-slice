class_name StageDef
extends Resource
## A stage: a timeline of waves, then a boss. data/stages/<id>.tres.
## Sectors replay the same stage remixed by the StageDirector (seeded
## timing jitter, mirroring and rank-based extra members).

@export var id: StringName
@export var display_name: String
@export var waves: Array[WaveDef] = []
## Seconds of waves before the boss warning.
@export var duration: float = 45.0
@export var boss: BossDef
## Optional mid-boss during the wave phase. Null = the mechanism is off.
@export var mid_boss: BossDef
## Seconds into the WAVES phase when the mid-boss arrives. Ignored when
## mid_boss is null.
@export var mid_boss_time: float = 0.0
@export var extra_mid_bosses: Array[BossDef] = []
@export var extra_mid_boss_times: PackedFloat32Array = PackedFloat32Array()
## Maximum authored-clock gap between ordinary encounters after the first
## mid-boss and the end-boss arrival. Zero keeps the authored waves unchanged.
## Track composition extends `duration`; StageDirector fills that added span.
@export_range(0.0, 4.0, 0.1) var max_live_wave_gap: float = 0.0
@export var boss_warning_time: float = 2.5
@export var scroll_speed: float = 90.0
## Parallax speeds (px/s) for bg_layer_0..3. Layer 3 draws in front.
@export var layer_speeds: PackedFloat32Array = PackedFloat32Array([8.0, 24.0, 60.0, 150.0])
@export var layer_tints: PackedColorArray = PackedColorArray([Color.WHITE, Color.WHITE, Color.WHITE, Color.WHITE])
## Ambient darkness for 2D lights (CanvasModulate).
@export var ambient: Color = Color(0.82, 0.84, 0.95)
## Typing-mode segments woven into this stage's timeline.
@export var typing_segments: Array[TypingSegmentDef] = []
## Seconds of stage clock at the start of the stage during which no hybrid
## typing segment or boss typing phase starts. 0 disables the grace period.
@export var typing_grace_time: float = 0.0
