extends GutTest


func test_overlapping_requests_take_the_longest_and_cap() -> void:
	var h := HitStop.new()
	h.request(3)
	h.request(2)
	var frozen := 0
	while h.consume():
		frozen += 1
	assert_eq(frozen, 3)
	h.request(100)
	frozen = 0
	while h.consume():
		frozen += 1
	assert_eq(frozen, HitStop.MAX_TICKS)
