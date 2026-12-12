extends GutTest
## RUN-5: carriers and spinners now include the bomb pickup in their existing
## drop tables as a rare result, while their overall drop chance is unchanged.

const CARRIER: EnemyDef = preload("res://data/enemies/carrier.tres")
const SPINNER: EnemyDef = preload("res://data/enemies/spinner.tres")
const BOMB := &"bomb"
const CAPSULE := &"capsule"
const ROLLS := 400


func _weight_for(table: DropTable, id: StringName) -> float:
	var index := table.pickups.find(id)
	if index < 0 or index >= table.weights.size():
		return -1.0
	return table.weights[index]


func _seen_drops(table: DropTable, seed_value: int) -> Dictionary:
	var rng := SeededRng.new(seed_value)
	var seen := {}
	for i in ROLLS:
		seen[table.roll(rng)] = true
	return seen


func test_carrier_can_drop_a_bomb() -> void:
	assert_not_null(CARRIER.drop, "the carrier has a drop table")
	assert_true(CARRIER.drop.pickups.has(BOMB), "the carrier drop table lists a bomb")
	assert_almost_eq(CARRIER.drop.chance, 1.0, 0.001, "the carrier drop chance is unchanged")
	var seen := _seen_drops(CARRIER.drop, 11)
	assert_true(seen.has(BOMB), "the carrier rolls a bomb within %d drops" % ROLLS)
	assert_true(seen.has(CAPSULE), "the carrier still drops capsules")


func test_spinner_can_drop_a_bomb() -> void:
	assert_not_null(SPINNER.drop, "the spinner has a drop table")
	assert_true(SPINNER.drop.pickups.has(BOMB), "the spinner drop table lists a bomb")
	assert_almost_eq(SPINNER.drop.chance, 1.0, 0.001, "the spinner drop chance is unchanged")
	var seen := _seen_drops(SPINNER.drop, 23)
	assert_true(seen.has(BOMB), "the spinner rolls a bomb within %d drops" % ROLLS)
	assert_true(seen.has(CAPSULE), "the spinner still drops capsules")


func test_bomb_is_a_rare_drop() -> void:
	for def in [CARRIER, SPINNER]:
		var table: DropTable = (def as EnemyDef).drop
		var bomb_weight := _weight_for(table, BOMB)
		var capsule_weight := _weight_for(table, CAPSULE)
		var label := String((def as EnemyDef).id)
		assert_gt(bomb_weight, 0.0, "%s bomb weight is positive" % label)
		assert_gt(capsule_weight, 0.0, "%s capsule weight is positive" % label)
		assert_lt(bomb_weight, capsule_weight, "%s bombs are rarer than capsules" % label)
		var total := 0.0
		for weight in table.weights:
			total += weight
		assert_lt(bomb_weight / total, 0.25, "%s bombs stay a rare drop" % label)
