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

# --- Choreography (phase 0 drives the entrance, retreat and death timings) ---
## Seconds the boss glides in from `BossDef.enter_from` while invulnerable.
@export var entrance_time: float = 1.2
## Seconds the retreat move takes to carry the boss fully off-screen.
@export var retreat_time: float = 1.2
## Seconds the staged death explosion chain runs before `boss_defeated`.
@export var death_time: float = 1.5
## Explosion bursts in the death chain (the final `BossDef.death_vfx` is extra).
@export var death_explosions: int = 6
## Existing explode VFX ids cycled through the death chain.
@export var death_vfx_ids: Array[StringName] = [&"explode_small", &"explode_medium"]
