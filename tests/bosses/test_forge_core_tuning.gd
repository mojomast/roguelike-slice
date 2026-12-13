extends GutTest

const FORGE: BossDef = preload("res://data/bosses/forge_core.tres")


func test_forge_core_changed_values_are_pinned() -> void:
	# The BAL-5B before/after table pins the two weave removals that prevent hull contact.
	assert_eq(FORGE.phases[0].move.amplitude, 0.0, "Furnace stays on the safe horizontal lane")
	assert_eq(FORGE.phases[1].move.amplitude, 0.0, "Pistons no longer sweeps Hull0 through the ship")
