class_name TerrainStrip
extends Resource
## Ceiling and floor of one track segment (Gradius caves), as polylines in
## segment-local coordinates: x from 0 to the segment width, y in viewport
## pixels from the top. The terrain moves with the terrain plane (factor 1),
## kills the player on contact and stops player shots.
##
## An empty polyline means no ceiling (or floor) in this segment. A missing
## side counts as open: ceiling 0, floor 720. Neighbouring segments must meet
## at the same heights (LevelTrackDef.validate checks it).

const OPEN_CEILING := 0.0
const OPEN_FLOOR := 720.0
## Heights reported where there is no terrain at all (well off screen, so
## nothing ever touches it).
const NONE := Vector2(-10000.0, 10000.0)

## (x, y) points, x ascending. y is the ceiling's lower edge.
@export var ceiling_line: PackedVector2Array = PackedVector2Array()
## (x, y) points, x ascending. y is the floor's upper edge.
@export var floor_line: PackedVector2Array = PackedVector2Array()


func has_ceiling() -> bool:
	return ceiling_line.size() >= 2


func has_floor() -> bool:
	return floor_line.size() >= 2


## Ceiling height at segment-local x (OPEN_CEILING when there is none).
func ceiling_at(x: float) -> float:
	return sample(ceiling_line, x) if has_ceiling() else OPEN_CEILING


## Floor height at segment-local x (OPEN_FLOOR when there is none).
func floor_at(x: float) -> float:
	return sample(floor_line, x) if has_floor() else OPEN_FLOOR


## Linear interpolation along a polyline, clamped to its ends.
static func sample(line: PackedVector2Array, x: float) -> float:
	if line.is_empty():
		return 0.0
	if x <= line[0].x:
		return line[0].y
	for i in range(1, line.size()):
		var b := line[i]
		if x <= b.x:
			var a := line[i - 1]
			var span := b.x - a.x
			return b.y if span <= 0.0 else lerpf(a.y, b.y, (x - a.x) / span)
	return line[line.size() - 1].y


## Problems with the polylines for a segment of `width` (empty = valid).
## `lane` is the band around y = 360 that must stay open (respawns happen
## at (170, 360)).
func validate(width: float, lane: Vector2 = Vector2(300, 420)) -> PackedStringArray:
	var errors := PackedStringArray()
	for pair in [["ceiling", ceiling_line], ["floor", floor_line]]:
		var line: PackedVector2Array = pair[1]
		if line.size() == 1:
			errors.append("%s needs at least two points" % pair[0])
			continue
		if line.is_empty():
			continue
		if absf(line[0].x) > 0.5 or absf(line[line.size() - 1].x - width) > 0.5:
			errors.append("%s must span x = 0..%d" % [pair[0], int(width)])
		for i in range(1, line.size()):
			if line[i].x < line[i - 1].x:
				errors.append("%s x must ascend" % pair[0])
				break
	for p in ceiling_line:
		if p.y > lane.x:
			errors.append("ceiling dips into the open lane at x=%d" % int(p.x))
			break
	for p in floor_line:
		if p.y < lane.y:
			errors.append("floor rises into the open lane at x=%d" % int(p.x))
			break
	return errors
