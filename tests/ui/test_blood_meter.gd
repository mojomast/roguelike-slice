extends GutTest


func _meter() -> BloodMeter:
	var meter := BloodMeter.new()
	add_child_autofree(meter)
	return meter


func test_meter_formats_litres_and_gibs() -> void:
	var summary := {"blood_litres": 1.25, "gibs": 12}
	assert_eq(BloodMeter.format_text(summary), "1.25 L  12 gibs")
	var meter := _meter()
	meter.set_summary(summary)
	assert_eq(BloodMeter.format_text(summary), "1.25 L  12 gibs")


func test_meter_hides_when_nothing_spilled() -> void:
	var meter := _meter()
	assert_false(meter.visible)
	meter.set_summary({"blood_litres": 0.0, "gibs": 0})
	assert_false(meter.visible)
	meter.set_summary({"blood_litres": 0.5, "gibs": 1})
	assert_true(meter.visible)
	meter.set_summary({"blood_litres": 0.0, "gibs": 4})
	assert_false(meter.visible)


func test_meter_fill_is_clamped() -> void:
	var meter := _meter()
	meter.set_summary({"blood_litres": 25.0, "gibs": 3})
	assert_almost_eq(meter.fill(), 0.25, 0.0001)
	meter.set_summary({"blood_litres": 100.0, "gibs": 3})
	assert_almost_eq(meter.fill(), 1.0, 0.0001)
	meter.set_summary({"blood_litres": 250.0, "gibs": 3})
	assert_almost_eq(meter.fill(), 1.0, 0.0001)
	meter.set_summary({"blood_litres": -5.0, "gibs": 3})
	assert_almost_eq(meter.fill(), 0.0, 0.0001)
