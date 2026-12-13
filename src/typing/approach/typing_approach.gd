class_name TypingApproach
extends RefCounted
## Pure-math path an enemy follows while converging on the typing ship.
## No nodes and no drawing: a typing segment asks for a position at a time.
## Every path is deterministic; the seed picks between equivalent variants
## (first lattice axis, vein bulge side) instead of using global randomness.

## Arrival is measured against the ship, not a point: the enemy is close
## enough to be considered at the target once it is inside this radius.
const ARRIVE_RADIUS := 36.0
## A path that cannot arrive (speed zero) still reports a finite duration.
const MAX_TRAVEL_TIME := 120.0
## Step used by the generic travel-time search.
const TRAVEL_STEP := 1.0 / 60.0

## Path speed in px/s before the difficulty multiplier.
var base_speed := 70.0
## TypingDifficultyDef.approach_speed_mult for the active difficulty.
var speed_mult := 1.0
## The seed supplied by the typing segment.
var seed_value := 0
## The path's starting point. Lanes project it and hex snaps it to a cell,
## so subclasses may adjust this in setup().
var spawn := Vector2.ZERO
## The point the path converges on (the ship at the screen centre).
var target := Vector2.ZERO


## Stores the endpoints and seed. Subclasses call this then precompute.
func setup(p_spawn: Vector2, p_target: Vector2, p_seed: int) -> void:
	spawn = p_spawn
	target = p_target
	seed_value = p_seed


## Position at `t` seconds since spawn. Negative times clamp to 0; after the
## path ends this keeps returning the final point.
func position_at(t: float) -> Vector2:
	var time: float = maxf(t, 0.0)
	var total: float = spawn.distance_to(target)
	if total <= 0.0:
		return target
	var travelled: float = minf(total, _advance(time))
	return spawn + (target - spawn) / total * travelled


## Distance still to cover from the position at `t`.
func distance_left(t: float) -> float:
	return position_at(t).distance_to(target)


## True once the enemy is inside the arrival radius.
func arrived(t: float) -> bool:
	return distance_left(t) <= ARRIVE_RADIUS


## Seconds until arrival, found by stepping the path at a fixed 1/60 s.
## Subclasses with an exact answer (lanes) override this.
func travel_time() -> float:
	if arrived(0.0):
		return 0.0
	var t := 0.0
	while t < MAX_TRAVEL_TIME:
		t += TRAVEL_STEP
		if arrived(t):
			return t
	return MAX_TRAVEL_TIME


## Path distance travelled after `t` seconds. Straight paths use it directly;
## veins add its surge on top.
func _advance(t: float) -> float:
	return base_speed * speed_mult * t


## Milestone points of the path, used by tests and debugging. Straight paths
## only have their two endpoints.
func waypoints() -> PackedVector2Array:
	return PackedVector2Array([spawn, target])


## Deterministic two-way pick derived from the segment seed.
func _seed_pick(salt: String) -> int:
	var rng := SeededRng.new(SeededRng.derive(seed_value, salt))
	return rng.randi_range(0, 1)


## Smooth 0..1 ease used by the hopping paths.
static func _smoothstep(x: float) -> float:
	var u: float = clampf(x, 0.0, 1.0)
	return u * u * (3.0 - 2.0 * u)


## Builds the path for a level's id, or null when the id is unknown.
static func create(id: StringName) -> TypingApproach:
	match id:
		&"lanes":
			return ApproachLanes.new()
		&"lattice":
			return ApproachLattice.new()
		&"veins":
			return ApproachVeins.new()
		&"panels":
			return ApproachPanels.new()
		&"hex":
			return ApproachHex.new()
		_:
			return null
