extends GutTest

const IDLE_FRAMES := 600


func test_record_and_playback_round_trip() -> void:
	var rec := InputRecording.new(4242, "normal", 2)
	var want_bits := PackedInt32Array([
		0,
		InputRecording.BTN["up"] | InputRecording.BTN["fire"],
		InputRecording.BTN["down"] | InputRecording.BTN["left"],
		InputRecording.BTN["pick"],
		InputRecording.BTN["up"] | InputRecording.BTN["fire"],
	])
	var want_aim := PackedVector2Array([
		Vector2.ZERO,
		Vector2(1.0, 0.0),
		Vector2(0.25, -0.5),
		Vector2(-0.75, 0.125),
		Vector2(1.0, 0.0),
	])
	for i in want_bits.size():
		rec.record(want_bits[i], want_aim[i])
	assert_eq(rec.frame_count(), want_bits.size())

	var loaded := InputRecording.from_bytes(rec.finish())
	assert_not_null(loaded)
	assert_eq(loaded.frame_count(), want_bits.size())
	assert_eq(loaded.header(), rec.header())

	for i in want_bits.size():
		var frame := loaded.frame_at(i)
		assert_eq(int(frame["bits"]), want_bits[i])
		var aim: Vector2 = frame["aim"]
		assert_almost_eq(aim.x, want_aim[i].x, 1.0 / 64.0)
		assert_almost_eq(aim.y, want_aim[i].y, 1.0 / 64.0)

	loaded.reset_playback()
	var played := 0
	while loaded.has_next():
		var frame: Dictionary = loaded.next_frame()
		assert_eq(int(frame["bits"]), want_bits[played])
		var aim: Vector2 = frame["aim"]
		assert_almost_eq(aim.x, want_aim[played].x, 1.0 / 64.0)
		assert_almost_eq(aim.y, want_aim[played].y, 1.0 / 64.0)
		played += 1
	assert_eq(played, want_bits.size())
	assert_false(loaded.has_next())
	assert_true(loaded.next_frame().is_empty())


func test_rle_compresses_idle_frames() -> void:
	var rec := InputRecording.new(7)
	for i in IDLE_FRAMES:
		rec.record(0, Vector2.ZERO)

	var bytes := rec.finish()
	assert_eq(rec.frame_count(), IDLE_FRAMES)
	assert_lt(bytes.size(), 64, "one idle run stays close to header size")
	assert_lt(bytes.size(), InputRecording.RUN_BYTES * IDLE_FRAMES, "RLE beats raw frames")

	var loaded := InputRecording.from_bytes(bytes)
	assert_not_null(loaded)
	assert_eq(loaded.frame_count(), IDLE_FRAMES)
	for i in IDLE_FRAMES:
		var frame := loaded.frame_at(i)
		assert_eq(int(frame["bits"]), 0)
		assert_eq(frame["aim"], Vector2.ZERO)


func test_rejects_corrupt_data() -> void:
	var rec := InputRecording.new(42, "daily", 3)
	for i in 10:
		rec.record(InputRecording.BTN["fire"], Vector2(0.5, -0.25))
	var good := rec.finish()
	assert_not_null(InputRecording.from_bytes(good))

	var flipped := good.duplicate()
	flipped[flipped.size() - 5] = (flipped[flipped.size() - 5] + 1) & 0xFF
	assert_null(InputRecording.from_bytes(flipped), "checksum catches a flipped byte")

	assert_null(InputRecording.from_bytes(good.slice(0, good.size() - 1)), "truncation rejected")
	assert_null(InputRecording.from_bytes(PackedByteArray()), "empty rejected")
	assert_null(InputRecording.from_bytes(PackedByteArray([1, 2, 3, 4, 5, 6, 7, 8])), "garbage rejected")


func test_header_round_trip() -> void:
	var rec := InputRecording.new(-1234567890123, "typepew", 8)
	rec.record(InputRecording.BTN["pause"], Vector2(-0.5, 0.75))

	var loaded := InputRecording.from_bytes(rec.finish())
	assert_not_null(loaded)
	var header := loaded.header()
	assert_eq(int(header["version"]), InputRecording.VERSION)
	assert_eq(int(header["seed"]), -1234567890123)
	assert_eq(str(header["mode"]), "typepew")
	assert_eq(int(header["pressure"]), 8)
	assert_eq(loaded.mode, "typepew")
