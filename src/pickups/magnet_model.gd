class_name MagnetModel
extends RefCounted
## Standalone pickup-magnet maths. Pickups drift with `base_drift` until they
## enter the magnet radius, where they accelerate toward the player: MIN_PULL at
## the rim, MAX_PULL on top of the ship. A vacuum burst pulls every pickup at
## MAX_PULL regardless of distance until it runs out. No Node tree, no clock of
## its own: callers pass dt, so tests stay deterministic. PickupField keeps its
## own movement; this model is wired in by a later ticket.

## Pull speed at the edge of the radius, in px/s.
const MIN_PULL := 60.0
## Pull speed right on top of the player, in px/s.
const MAX_PULL := 420.0
## Largest radius fraction a bonus may add (0.5 = +50% reach).
const MAX_BONUS := 1.0

## Extra reach as a fraction of the base radius, already clamped.
var radius_bonus: float = 0.0
## Seconds of vacuum pull left; 0 means no vacuum.
var vacuum_left: float = 0.0


## Velocity a pickup should move at this step. `radius` is the effective magnet
## reach (see effective_radius); outside it the pickup keeps `base_drift`.
func velocity_for(
		pickup_pos: Vector2, player_pos: Vector2, radius: float, base_drift: Vector2
) -> Vector2:
	var to_player := player_pos - pickup_pos
	var distance := to_player.length()
	if vacuum_left > 0.0:
		if distance <= 0.0:
			return base_drift
		return to_player / distance * MAX_PULL
	if radius <= 0.0 or distance >= radius:
		return base_drift
	if distance <= 0.0:
		return base_drift
	var closeness := clampf(1.0 - distance / radius, 0.0, 1.0)
	var speed := lerpf(MIN_PULL, MAX_PULL, closeness)
	return to_player / distance * speed


## Adds a radius fraction, clamped to [0, MAX_BONUS].
func set_radius_bonus(frac: float) -> void:
	radius_bonus = clampf(frac, 0.0, MAX_BONUS)


## The magnet reach for a base radius, with the current bonus applied.
func effective_radius(base: float) -> float:
	return maxf(0.0, base) * (1.0 + clampf(radius_bonus, 0.0, MAX_BONUS))


## Starts (or refreshes) a vacuum burst lasting `duration_s` seconds.
func start_vacuum(duration_s: float) -> void:
	vacuum_left = maxf(duration_s, 0.0)


## Advances the vacuum timer. Pulling itself is decided in velocity_for.
func tick(dt: float) -> void:
	vacuum_left = maxf(vacuum_left - maxf(dt, 0.0), 0.0)


## Whether a vacuum burst is currently active.
func is_vacuum_active() -> bool:
	return vacuum_left > 0.0
