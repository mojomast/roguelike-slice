extends GutTest


func test_encode_decode_round_trip() -> void:
	var table := {"overdrive": "A", "spread": "B", "shield": "C"}
	var desc := {"seed": 123456789, "mode": "pressure", "pressure": 5,
		"modifier_ids": ["overdrive", "spread"]}
	var code := SeedCode.encode(desc, table)
	assert_ne(code, "", "valid run description encodes")
	var decoded := SeedCode.decode(code, table)
	assert_eq(decoded.get("seed"), 123456789)
	assert_eq(decoded.get("mode"), "pressure")
	assert_eq(decoded.get("pressure"), 5)
	assert_eq(decoded.get("modifier_ids"), ["overdrive", "spread"])

	var daily := SeedCode.encode({"seed": 4, "mode": "daily", "pressure": 0,
		"modifier_ids": []}, table)
	var daily_out := SeedCode.decode(daily, table)
	assert_eq(daily_out.get("mode"), "daily")
	assert_eq(daily_out.get("pressure"), 0)
	assert_eq(daily_out.get("modifier_ids"), [])

	var normal := SeedCode.encode({"seed": 0, "mode": "normal", "pressure": 0,
		"modifier_ids": ["shield"]}, table)
	assert_eq(SeedCode.decode(normal, table).get("modifier_ids"), ["shield"])


func test_checksum_catches_typos() -> void:
	var table := {"overdrive": "A", "spread": "B", "shield": "C"}
	var desc := {"seed": 987654321, "mode": "pressure", "pressure": 7,
		"modifier_ids": ["overdrive", "spread"]}
	var code := SeedCode.encode(desc, table)
	var flat := code.replace("-", "")
	var caught := 0
	for i in flat.length():
		var original := flat.substr(i, 1)
		var replacement := "Z" if original != "Z" else "Y"
		var typo := flat.substr(0, i) + replacement + flat.substr(i + 1)
		if SeedCode.decode(typo, table).is_empty():
			caught += 1
	assert_gt(caught, flat.length() - 2, "almost every single-character typo is rejected")

	var loose := " " + code.to_lower().replace("-", " ") + " "
	assert_eq(SeedCode.decode(loose, table).get("seed"), 987654321)


func test_codes_are_short_and_unambiguous() -> void:
	var table := {"overdrive": "A", "spread": "B", "shield": "C"}
	var desc := {"seed": 987654321, "mode": "daily", "pressure": 0,
		"modifier_ids": ["overdrive", "spread", "shield"]}
	var code := SeedCode.encode(desc, table)
	assert_ne(code, "")
	assert_eq(code, code.to_upper(), "codes are uppercase")
	assert_lt(code.length(), 24, "three modifiers still fit a short code")
	var flat := code.replace("-", "")
	for ambiguous in ["I", "O", "0", "1"]:
		assert_eq(flat.find(ambiguous), -1, "code excludes %s" % ambiguous)
	var parts := code.split("-")
	assert_eq(parts.size(), 4, "three four-character groups plus the checksum")
	assert_eq(parts[parts.size() - 1].length(), 2, "two-character checksum at the end")
	assert_eq(SeedCode.ALPHABET.length(), 32)


func test_unknown_modifier_id_is_rejected() -> void:
	var table := {"overdrive": "A"}
	var unknown := {"seed": 7, "mode": "normal", "pressure": 0,
		"modifier_ids": ["ghost"]}
	assert_eq(SeedCode.encode(unknown, table), "", "id missing from the table is rejected")

	var bad_token := {"seed": 7, "mode": "normal", "pressure": 0,
		"modifier_ids": ["overdrive"]}
	assert_eq(SeedCode.encode(bad_token, {"overdrive": "AA"}), "", "multi-symbol tokens are rejected")

	var good := SeedCode.encode(bad_token, table)
	assert_ne(good, "")
	assert_eq(SeedCode.decode(good, {"spread": "B"}), {}, "unknown modifier symbol is rejected")
