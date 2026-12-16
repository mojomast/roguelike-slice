extends GutTest


func test_aura_excludes_self_and_drops_on_range_interrupt_or_death() -> void:
	var beacon := SupportUnit.new(1)
	var allies := [{"id": 1, "pos": Vector2.ZERO}, {"id": 2, "pos": Vector2.RIGHT},
		{"id": 3, "pos": Vector2.ZERO, "support": true}]
	var links := beacon.links(0, Vector2.ZERO, allies)
	assert_eq(links.size(), 1)
	assert_gt(float(links[2]), 1.0)
	assert_true(beacon.links(1, Vector2(500, 0), allies).is_empty())
	beacon.interrupt(2)
	assert_true(beacon.links(3, Vector2.ZERO, allies).is_empty())
	assert_eq(beacon.links(92, Vector2.ZERO, allies), links)
	beacon.destroy()
	assert_true(beacon.links(93, Vector2.ZERO, allies).is_empty())
