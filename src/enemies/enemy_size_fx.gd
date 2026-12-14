class_name EnemySizeFx
extends RefCounted
## Cosmetic mailbox: GameWorld sets death_scale just before it emits
## enemy_destroyed for a sized enemy and clears it right after, so gore can
## size its droplets and gibs without a new EventBus signal. Never read by
## gameplay.

static var death_scale := 1.0
