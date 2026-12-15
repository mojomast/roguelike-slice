class_name RouteBranchDef
extends Resource
## A fork in a level track: at trigger_distance inside entry_segment_index the
## route offers options that rejoin at rejoin_segment (or end the route).
## trigger_distance and signage_lead_distance are terrain-plane pixels local
## to the entry segment; signage appears at trigger_distance - lead.

@export var id: StringName = &""
@export var entry_segment_index: int = 0
@export var trigger_distance: float = 0.0
@export var options: Array[RouteOptionDef] = []
@export var rejoin_segment: int = -1
@export var checkpoint_id: StringName = &""
@export var signage_lead_distance: float = 0.0


## Segment-local distance where the branch signage sits.
func signage_distance() -> float:
	return trigger_distance - signage_lead_distance


## Destination segment for an option (-1 exit overrides inherit the branch).
func resolved_exit_for(option: RouteOptionDef) -> int:
	if option == null:
		return -1
	if option.exit_segment == -1:
		return rejoin_segment
	return option.exit_segment


## Deterministic seeded option choice; null when there are no options.
func pick_option(rng: SeededRng) -> RouteOptionDef:
	var index := pick_option_index(rng)
	return options[index] if index >= 0 else null


## Deterministic seeded index using the options' relative weights.
func pick_option_index(rng: SeededRng) -> int:
	if options.is_empty() or rng == null:
		return -1
	var total := 0.0
	for option in options:
		if option != null:
			total += maxf(0.0, option.weight)
	if total <= 0.0:
		return 0
	var roll := rng.randf() * total
	for i in options.size():
		var option := options[i]
		var w := maxf(0.0, option.weight) if option != null else 0.0
		roll -= w
		if roll < 0.0:
			return i
	return options.size() - 1
