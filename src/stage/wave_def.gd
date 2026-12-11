class_name WaveDef
extends Resource
## One spawn group in a stage timeline.

enum Formation { LINE, COLUMN, V, STAGGER, SNAKE, PINCER }

## Seconds after the stage starts.
@export var time: float = 0.0
@export var enemy: EnemyDef
@export var count: int = 5
## Seconds between members (LINE/STAGGER/SNAKE; per side in PINCER).
@export var interval: float = 0.25
@export var formation: Formation = Formation.LINE
## Spawn height (0..1 of the playfield) and spacing between members (px).
@export_range(0.0, 1.0) var y: float = 0.5
@export var spacing: float = 48.0
## SNAKE squads share one sine path: amplitude in px, period in seconds.
@export var snake_amplitude: float = 64.0
@export var snake_period: float = 2.4
## The director may mirror this wave vertically for variety.
@export var mirrorable: bool = true
## Killing every member drops a capsule where the last one died (Gradius).
@export var formation_drop: bool = false
