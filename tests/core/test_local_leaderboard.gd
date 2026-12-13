extends GutTest
## LocalLeaderboard: per-mode ordering/trimming, tie-breaks, persistence and
## name sanitising. Every persistence test uses a temp file, never user://.

const TEMP := "user://test_local_leaderboard.json"


func before_each() -> void:
	_wipe()


func after_each() -> void:
	_wipe()


func _wipe() -> void:
	if FileAccess.file_exists(TEMP):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEMP))


func _entry(score: int, timestamp: int, name: String = "PILOT", seed_: int = 1, depth: int = 1) -> Dictionary:
	return {
		"score": score,
		"seed": seed_,
		"depth": depth,
		"timestamp": timestamp,
		"name": name,
	}


func test_scores_sorted_and_trimmed() -> void:
	var board := LocalLeaderboard.new()
	for i in LocalLeaderboard.MAX_ENTRIES + 5:
		board.submit("normal", _entry(i * 100, i))
	var rows := board.top("normal")
	assert_eq(rows.size(), LocalLeaderboard.MAX_ENTRIES, "table is capped at MAX_ENTRIES")
	for i in rows.size() - 1:
		var a: Dictionary = rows[i]
		var b: Dictionary = rows[i + 1]
		assert_gte(int(a["score"]), int(b["score"]), "rows are sorted score descending")
	var first: Dictionary = rows[0]
	assert_eq(int(first["score"]), (LocalLeaderboard.MAX_ENTRIES + 4) * 100, "highest score leads")
	assert_eq(board.top("normal", 3).size(), 3, "top honours n")
	assert_eq(board.top("normal", 0).size(), 0, "top handles n = 0")
	var missed := board.submit("normal", _entry(1, 999))
	assert_eq(missed, -1, "an entry below a full table does not place")
	var placed := board.submit("normal", _entry(999999, 1000))
	assert_eq(placed, 1, "a new best places at rank 1")


func test_ties_break_by_older_run() -> void:
	var board := LocalLeaderboard.new()
	board.submit("normal", _entry(500, 200, "NEWER"))
	board.submit("normal", _entry(500, 100, "OLDER"))
	board.submit("normal", _entry(900, 300, "TOP"))
	var rows := board.top("normal")
	assert_eq(int(rows[0]["timestamp"]), 300, "higher score wins first")
	assert_eq(String(rows[1]["name"]), "OLDER", "older run wins a score tie")
	assert_eq(String(rows[2]["name"]), "NEWER", "newer run follows the older tie")
	var rank := board.submit("normal", _entry(500, 50, "OLDEST"))
	assert_eq(rank, 2, "an older tied run inserts ahead of the other ties")
	var again := board.top("normal")
	assert_eq(String(again[1]["name"]), "OLDEST")


func test_save_load_round_trip_rejects_corrupt() -> void:
	var board := LocalLeaderboard.new()
	board.submit("normal", _entry(1200, 10, "ACE", 42, 3))
	board.submit("daily", _entry(800, 20, "DAILY"))
	assert_true(board.save_json(TEMP), "save succeeds")
	var loaded := LocalLeaderboard.new()
	assert_true(loaded.load_json(TEMP), "load succeeds")
	assert_eq(int(loaded.personal_best("normal")["score"]), 1200, "score round-trips")
	assert_eq(int(loaded.personal_best("normal")["seed"]), 42, "seed round-trips")
	assert_eq(int(loaded.personal_best("daily")["score"]), 800, "modes stay separate")

	var broken := FileAccess.open(TEMP, FileAccess.WRITE)
	broken.store_string("{ not json")
	broken.close()
	var kept := LocalLeaderboard.new()
	kept.submit("normal", _entry(50, 5, "KEEP"))
	assert_false(kept.load_json(TEMP), "corrupt JSON is rejected")
	assert_eq(int(kept.personal_best("normal")["score"]), 50, "existing entries survive corruption")

	var mis_typed := FileAccess.open(TEMP, FileAccess.WRITE)
	mis_typed.store_string(JSON.stringify({
		"modes": {"normal": [{"score": "high", "seed": 1, "depth": 1, "timestamp": 1, "name": "X"}]},
	}))
	mis_typed.close()
	assert_false(kept.load_json(TEMP), "wrongly-typed payload is rejected")
	assert_eq(int(kept.personal_best("normal")["score"]), 50, "existing entries survive bad types")
	assert_false(kept.load_json("user://missing_local_leaderboard.json"), "missing file is rejected")


func test_name_is_sanitised() -> void:
	var board := LocalLeaderboard.new()
	board.submit("normal", _entry(100, 1, "  a\tb\nc  "))
	var cleaned := String(board.personal_best("normal")["name"])
	assert_eq(cleaned, "abc", "control characters and padding are removed")
	assert_lte(cleaned.length(), LocalLeaderboard.NAME_MAX_LEN)
	board.submit("normal", _entry(200, 2, "abcdefghijklmnop"))
	assert_eq(String(board.personal_best("normal")["name"]), "abcdefghijkl", "names cap at 12 chars")
	board.submit("normal", _entry(300, 3, "   "))
	assert_eq(String(board.personal_best("normal")["name"]), LocalLeaderboard.DEFAULT_NAME, "empty names fall back")
