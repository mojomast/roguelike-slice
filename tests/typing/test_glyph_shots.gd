extends GutTest
## TYP-11 contract tests for GlyphShotField. Drives the pure field directly:
## no nodes, no input, no rendering.

const CENTER := Vector2.ZERO


func _letters() -> PackedStringArray:
	var out := PackedStringArray()
	for code in range(97, 123):
		out.append(String.chr(code))
	return out


func test_spawn_assigns_unique_live_letters() -> void:
	var field := GlyphShotField.new()
	var a := field.spawn("a", Vector2(0, 0), Vector2(100, 0), 10.0)
	var b := field.spawn("b", Vector2(10, 0), Vector2(110, 0), 10.0)
	var c := field.spawn("c", Vector2(20, 0), Vector2(120, 0), 10.0)
	assert_eq(a, 1, "first id is 1")
	assert_eq(b, 2, "ids are assigned in order")
	assert_eq(c, 3, "ids are unique")
	assert_eq(field.count(), 3, "every spawn is live")
	assert_true(field.has_letter("a"), "a is live")
	assert_true(field.has_letter("b"), "b is live")
	assert_true(field.has_letter("c"), "c is live")
	var snapshot: Array = field.shots()
	assert_eq(snapshot.size(), 3, "snapshot has every shot")
	var letters := {}
	for entry in snapshot:
		var shot: Dictionary = entry
		letters[String(shot["letter"])] = true
	assert_eq(letters.size(), 3, "live letters are all distinct")


func test_shot_travels_to_target_and_reports_arrival() -> void:
	var field := GlyphShotField.new()
	watch_signals(field)
	var id := field.spawn("a", Vector2(0, 0), Vector2(100, 0), 100.0)
	field.step(0.5)
	var midway: Array = field.shots()
	var shot: Dictionary = midway[0]
	var pos: Vector2 = shot["pos"]
	assert_almost_eq(pos.x, 50.0, 0.001, "shot has travelled half the distance")
	assert_eq(field.count(), 1, "shot is still live")
	assert_signal_not_emitted(field, "arrived")
	field.step(0.5)
	assert_eq(field.count(), 0, "arriving shot is removed")
	assert_signal_emitted_with_parameters(field, "arrived", [id, "a"])


func test_deflect_matching_key_reflects_nearest_shot() -> void:
	var field := GlyphShotField.new()
	watch_signals(field)
	var near := field.spawn("a", Vector2(20, 0), Vector2(200, 0), 10.0, 4)
	var far := field.spawn("a", Vector2(90, 0), Vector2(200, 0), 10.0, 9)
	var result := field.try_deflect("a", CENTER)
	assert_true(bool(result["hit"]), "matching key deflects")
	assert_eq(int(result["id"]), near, "nearest shot is chosen")
	assert_eq(String(result["letter"]), "a", "result reports the letter")
	assert_eq(int(result["owner"]), 4, "result reports the owner")
	assert_eq(field.count(), 2, "both shots stay live after the deflection")
	assert_signal_emitted_with_parameters(field, "deflected", [near, "a", Vector2(20, 0)])
	var snapshot: Array = field.shots()
	var near_entry: Dictionary = snapshot[0]
	var far_entry: Dictionary = snapshot[1]
	assert_true(bool(near_entry["reflected"]), "nearest shot is marked reflected")
	assert_eq(int(near_entry["id"]), near, "the reflected entry is the nearest shot")
	assert_false(bool(far_entry["reflected"]), "far shot is untouched")
	assert_eq(int(far_entry["id"]), far, "the untouched entry is the far shot")
	assert_true(field.has_letter("a"), "the untouched far shot still carries a")


func test_deflect_ignores_wrong_letter_and_out_of_range() -> void:
	var field := GlyphShotField.new()
	watch_signals(field)
	var close := field.spawn("b", Vector2(10, 0), Vector2(200, 0), 10.0)
	field.spawn("a", Vector2(300, 0), Vector2(400, 0), 10.0)
	var wrong := field.try_deflect("a", CENTER)
	assert_false(bool(wrong["hit"]), "a shot outside the ring is not deflected")
	assert_eq(int(wrong["id"]), 0, "a miss reports no id")
	var mismatched := field.try_deflect("z", CENTER)
	assert_false(bool(mismatched["hit"]), "wrong letter is not deflected")
	var matched := field.try_deflect("b", CENTER)
	assert_true(bool(matched["hit"]), "the in-range matching shot deflects")
	assert_eq(int(matched["id"]), close, "the in-range shot is the one reflected")
	assert_eq(field.count(), 2, "both shots remain live after a deflection")
	var snapshot: Array = field.shots()
	var reflected: Dictionary = snapshot[0]
	var untouched: Dictionary = snapshot[1]
	assert_true(bool(reflected["reflected"]), "the in-range b is reflected")
	assert_false(bool(untouched["reflected"]), "the out-of-range a stays normal")
	assert_false(field.has_letter("b"), "the reflected shot no longer counts as b")
	assert_true(field.has_letter("a"), "the out-of-range a is still a normal shot")


func test_deflected_shot_returns_to_its_owner() -> void:
	var field := GlyphShotField.new()
	watch_signals(field)
	var id := field.spawn("a", Vector2(0, 0), Vector2(100, 0), 20.0, 7)
	field.step(2.0)
	var travelled: Dictionary = field.shots()[0]
	var before: Vector2 = travelled["pos"]
	assert_almost_eq(before.x, 40.0, 0.001, "shot advanced before being deflected")
	var result := field.try_deflect("a", before)
	assert_true(bool(result["hit"]), "shot deflects at its current position")
	field.step(0.1)
	var moving: Dictionary = field.shots()[0]
	var back: Vector2 = moving["pos"]
	assert_almost_eq(back.x, 36.0, 0.001, "reflected shot moves at twice its speed toward the owner")
	assert_eq(field.count(), 1, "reflected shot is still live while returning")
	field.step(1.0)
	assert_eq(field.count(), 0, "returned shot is removed at its origin")
	assert_signal_emitted_with_parameters(field, "returned", [id, 7])
	assert_signal_not_emitted(field, "arrived")


func test_case_insensitive_unless_hard() -> void:
	var soft := GlyphShotField.new()
	var id := soft.spawn("A", Vector2(10, 0), Vector2(200, 0), 10.0)
	var soft_hit := soft.try_deflect("a", CENTER)
	assert_true(bool(soft_hit["hit"]), "lowercase key deflects uppercase letter by default")
	assert_eq(int(soft_hit["id"]), id, "the uppercase shot is reflected")

	var hard := GlyphShotField.new()
	hard.case_sensitive = true
	var hard_id := hard.spawn("A", Vector2(10, 0), Vector2(200, 0), 10.0)
	var hard_miss := hard.try_deflect("a", CENTER)
	assert_false(bool(hard_miss["hit"]), "case-sensitive field ignores the wrong case")
	assert_true(hard.has_letter("A"), "the uppercase shot is still live")
	var hard_hit := hard.try_deflect("A", CENTER)
	assert_true(bool(hard_hit["hit"]), "case-sensitive field accepts the exact case")
	assert_eq(int(hard_hit["id"]), hard_id, "the exact-case shot is reflected")


func test_capacity_cap_drops_spawn() -> void:
	var field := GlyphShotField.new()
	for i in GlyphShotField.MAX_SHOTS:
		var id := field.spawn(String.chr(97 + (i % 26)), Vector2(i, 0), Vector2(i + 100, 0), 10.0)
		assert_gt(id, 0, "spawn %d is accepted" % i)
	assert_eq(field.count(), GlyphShotField.MAX_SHOTS, "field is at capacity")
	var overflow := field.spawn("a", Vector2(0, 0), Vector2(100, 0), 10.0)
	assert_eq(overflow, -1, "a spawn past capacity is rejected")
	assert_eq(field.count(), GlyphShotField.MAX_SHOTS, "rejected spawn does not grow the field")


func test_clear_empties_field() -> void:
	var field := GlyphShotField.new()
	field.spawn("a", Vector2(0, 0), Vector2(100, 0), 10.0)
	field.spawn("b", Vector2(0, 0), Vector2(100, 0), 10.0)
	assert_eq(field.count(), 2, "two live shots before clear")
	field.clear()
	assert_eq(field.count(), 0, "clear removes every shot")
	assert_eq(field.shots().size(), 0, "snapshot is empty after clear")
	assert_false(field.has_letter("a"), "no letter survives clear")
	var respawn := field.spawn("c", Vector2(0, 0), Vector2(100, 0), 10.0)
	assert_gt(respawn, 0, "field accepts spawns after clear")


func test_pick_letter_avoids_live_letters() -> void:
	var rng := SeededRng.new(1234)
	var everything := _letters()
	var live := PackedStringArray()
	for i in 25:
		live.append(everything[i])
	var missing := GlyphShotField.pick_letter(rng, live)
	assert_eq(missing, "z", "the only unused letter is chosen")

	var partial := PackedStringArray(["a", "b", "c"])
	var roll := GlyphShotField.pick_letter(SeededRng.new(42), partial)
	assert_eq(roll.length(), 1, "a single letter is returned")
	assert_false(partial.has(roll), "the picked letter is not already live")
	assert_gte(roll.unicode_at(0), 97, "picked letter is lowercase a-z")
	assert_lte(roll.unicode_at(0), 122, "picked letter is lowercase a-z")

	var full := GlyphShotField.pick_letter(SeededRng.new(7), everything)
	assert_eq(full, "", "every letter used yields an empty string")
