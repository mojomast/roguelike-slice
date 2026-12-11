class_name BossPhaseDef
extends Resource
## One boss phase: starts when HP fraction drops to `starts_below`.
## Phases introduce, then densify, then combine (Flukz boss design).

@export var display_name: String = "Phase"
## Phase begins when HP fraction <= this (first phase uses 1.0).
@export var starts_below: float = 1.0
@export var move: MoveDef
@export var patterns: Array[PatternDef] = []
@export var fire_interval: float = 1.2
@export var telegraph: float = 0.3
## Telegraphed beam sweeps (0 interval = none).
@export var beam_interval: float = 0.0
@export var beam_warning: float = 0.9
@export var beam_duration: float = 1.1
@export var beam_width: float = 34.0
## Number of beams per volley, spread vertically around the player.
@export var beam_count: int = 1
@export var beam_spacing: float = 140.0
