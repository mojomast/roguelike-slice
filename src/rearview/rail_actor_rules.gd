class_name RailActorRules
extends RefCounted
## Shared by collision and presentation. A painted opening is an opening,
## and an elongated column is not approximated by a small invisible circle.

const DATA := preload("res://data/rearview/combat.json")


static func half_size(unit: String, radius: float) -> Vector3:
	if unit == "obstacle_pylon":
		var size: Array = DATA.data.pylon_half_size
		return Vector3(size[0], size[1], size[2])
	if unit == "obstacle_gate":
		return Vector3(DATA.data.gate_radius, DATA.data.gate_radius, 0.25)
	return Vector3(radius, radius, radius)


static func contact(unit: String, centre: Vector3, radius: float, ship: Vector3, ship_radius: float) -> bool:
	if unit == "obstacle_pylon":
		return RailCollision.sphere_box_overlap(ship, ship_radius, centre, half_size(unit, radius), 0.0)
	if unit == "obstacle_gate":
		var outer: float = DATA.data.gate_radius
		var opening: float = DATA.data.gate_opening
		var thickness := (outer - opening) * 0.5
		var mid := opening + thickness
		for side: int in [-1, 1]:
			if RailCollision.sphere_box_overlap(ship, ship_radius, centre + Vector3(side * mid, 0, 0),
					Vector3(thickness, outer, 0.25), 0.0):
				return true
			if RailCollision.sphere_box_overlap(ship, ship_radius, centre + Vector3(0, side * mid, 0),
					Vector3(opening, thickness, 0.25), 0.0):
				return true
		return false
	return RailCollision.spheres_overlap(ship, ship_radius, centre, radius)
