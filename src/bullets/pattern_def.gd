class_name PatternDef
extends Resource
## One volley shape. Emitters fire it every interval; weapons fire it on the
## trigger. Angles are degrees, 0 = right (+X), 180 = left, 90 = down.

enum Shape { SINGLE, FAN, RING, RANDOM_SPREAD, WALL, ARMS, GENERATED }

@export var id: StringName
@export var bullet: BulletDef
@export var shape: Shape = Shape.SINGLE
@export var count: int = 1
## Total arc for FAN and RANDOM_SPREAD.
@export var spread_deg: float = 30.0
@export var wall_width: float = 240.0
@export var gap_index: int = -1
@export var arm_count: int = 3
@export var speed: float = 220.0
## Extra speed per bullet index: count=5, speed_step=20 makes a stacked line.
@export var speed_step: float = 0.0
## Base heading when not aimed.
@export var angle_deg: float = 180.0
## Aim at the target (the player for enemies) instead of angle_deg.
@export var aimed: bool = false
## Lock to target even when the previous pattern on this emitter built up spin.
@export var lock_aim: bool = false
## Added to the heading after every volley (spirals).
@export var spin_deg: float = 0.0
## FAN: leave this much space between the two banks, even as rank adds shots.
@export var opening_deg: float = 0.0
## FAN: interpret accumulated spin as phase instead of unbounded rotation.
## Moves the opening between fixed outer edges, or swings the whole fan.
@export var sweep_deg: float = 0.0
## Sweep even and odd strands in opposite directions (without an opening).
@export var braid: bool = false
## RING: number of radial speed peaks around the rim. Zero keeps a flat ring.
@export var petals: int = 0
## Non-generated volleys: replace every Nth shot starting at slot zero.
@export var accent: BulletDef
@export var accent_stride: int = 2
@export var accent_speed: float = 1.0
## Volleys per trigger and the gap between them.
@export var bursts: int = 1
@export var burst_gap: float = 0.08
@export var offset: Vector2 = Vector2.ZERO
## Rank scaling: extra bullets per rank point and speed multiplier per rank.
@export var rank_count: float = 0.0
@export var rank_speed: float = 0.0
## When set, PatternRunner builds the volley with PatternGenerators.
## `generator_a/b/c` are that generator's shape arguments (turns, petals, gap...).
@export var generator: StringName = &""
@export var generator_a: float = 1.0
@export var generator_b: float = 0.0
@export var generator_c: float = 0.0


func uses_generator() -> bool:
	return generator != &"" or shape == Shape.GENERATED


func bullets_at_rank(rank: float) -> int:
	return maxi(1, count + int(floor(rank_count * rank)))


func speed_at_rank(rank: float) -> float:
	return speed * (1.0 + rank_speed * rank)
