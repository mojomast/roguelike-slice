class_name Profile
extends RefCounted
## The player's meta progress across runs: discovered fusion recipes, best
## scores per mode, per-date Daily bests, the highest Pew Pressure cleared and
## a few lifetime counters. Persists to `user://profile.cfg` as a ConfigFile.
##
## Autoload-free: RunController owns the live copy, the title screen reads its
## own copy from disk. Tests point `default_path` (or `path`) at a temp file so
## the player's file is never touched. The profile never feeds gameplay except
## through the explicit run options (the pressure unlock).

const PATH := "user://profile.cfg"
## Used whenever the GUT runner is driving the engine, so suites that boot
## main.tscn without overriding default_path never touch the player's file.
const TEST_PATH := "user://profile_under_test.cfg"
const SECTION := "profile"
const BESTS := "bests"
const DAILY := "daily"

## Where load_default() reads and new profiles save. Tests override this.
static var default_path: String = _initial_path()

var path: String = PATH


static func _initial_path() -> String:
	for arg in OS.get_cmdline_args():
		if arg.ends_with("gut_cmdln.gd"):
			return TEST_PATH
	return PATH
## Bot runs (--autoplay) load a read-only profile: save() does nothing.
var read_only := false

var discovered := PackedStringArray()
## mode ("normal", "pressure_<n>", "daily") -> best score.
var bests: Dictionary = {}
## "YYYYMMDD" -> best Daily score that day.
var daily_bests: Dictionary = {}
var highest_pressure_cleared := -1
var runs_played := 0
var runs_won := 0
var fusions_ignited := 0
## UnlockTracker ids already earned. The tracker owns the rules; the profile
## only remembers which ones have fired.
var unlock_ids := PackedStringArray()
## Set when the player finishes training, skips it, or dismisses the offer.
## A later launch does not put the training prompt up again. The TRAINING
## button on the title still starts it.
var tutorial_seen := false
## Training lesson ids the player has passed on their real check, in no order.
var lessons_passed := PackedStringArray()


static func load_default() -> Profile:
	return load_from(default_path)


## A profile backed by `p_path`; a missing file leaves the defaults.
static func load_from(p_path: String) -> Profile:
	var p := Profile.new()
	p.path = p_path
	p.load()
	return p


func load() -> Error:
	var cfg := ConfigFile.new()
	var err := cfg.load(path)
	if err != OK:
		return err
	var disc: Variant = cfg.get_value(SECTION, "discovered", PackedStringArray())
	discovered = PackedStringArray()
	if disc is PackedStringArray or disc is Array:
		for id: Variant in disc:
			discovered.append(str(id))
	highest_pressure_cleared = int(cfg.get_value(SECTION, "highest_pressure_cleared", -1))
	runs_played = int(cfg.get_value(SECTION, "runs_played", 0))
	runs_won = int(cfg.get_value(SECTION, "runs_won", 0))
	fusions_ignited = int(cfg.get_value(SECTION, "fusions_ignited", 0))
	unlock_ids = PackedStringArray()
	var saved_unlocks: Variant = cfg.get_value(SECTION, "unlocks", PackedStringArray())
	if saved_unlocks is PackedStringArray or saved_unlocks is Array:
		for id: Variant in saved_unlocks:
			var unlock_id := str(id)
			if unlock_id != "" and not unlock_ids.has(unlock_id):
				unlock_ids.append(unlock_id)
	bests = _read_section(cfg, BESTS)
	daily_bests = _read_section(cfg, DAILY)
	tutorial_seen = bool(cfg.get_value(SECTION, "tutorial_seen", false))
	lessons_passed = PackedStringArray()
	var saved_lessons: Variant = cfg.get_value(SECTION, "lessons_passed", PackedStringArray())
	if saved_lessons is PackedStringArray or saved_lessons is Array:
		for id: Variant in saved_lessons:
			note_lesson(str(id))
	return OK


func save() -> Error:
	if read_only:
		return ERR_UNAVAILABLE
	var cfg := ConfigFile.new()
	cfg.set_value(SECTION, "discovered", discovered)
	cfg.set_value(SECTION, "highest_pressure_cleared", highest_pressure_cleared)
	cfg.set_value(SECTION, "runs_played", runs_played)
	cfg.set_value(SECTION, "runs_won", runs_won)
	cfg.set_value(SECTION, "fusions_ignited", fusions_ignited)
	cfg.set_value(SECTION, "unlocks", unlock_ids)
	cfg.set_value(SECTION, "tutorial_seen", tutorial_seen)
	cfg.set_value(SECTION, "lessons_passed", lessons_passed)
	for mode: String in bests:
		cfg.set_value(BESTS, mode, int(bests[mode]))
	for date: String in daily_bests:
		cfg.set_value(DAILY, date, int(daily_bests[date]))
	return cfg.save(path)


static func _read_section(cfg: ConfigFile, section: String) -> Dictionary:
	var out := {}
	if not cfg.has_section(section):
		return out
	for key in cfg.get_section_keys(section):
		out[key] = int(cfg.get_value(section, key, 0))
	return out


## Remembers a passed training lesson. True only the first time.
func note_lesson(id: String) -> bool:
	if id == "" or lessons_passed.has(id):
		return false
	lessons_passed.append(id)
	return true


func has_lesson(id: String) -> bool:
	return lessons_passed.has(id)


func is_discovered(recipe_id: StringName) -> bool:
	return discovered.has(String(recipe_id))


func discovered_count() -> int:
	return discovered.size()


## Marks a recipe discovered. True only the first time.
func discover(recipe_id: StringName) -> bool:
	if recipe_id == &"" or is_discovered(recipe_id):
		return false
	discovered.append(String(recipe_id))
	return true


func best(mode: String) -> int:
	return int(bests.get(mode, 0))


## Type Pew keeps a separate best for each typing difficulty id, parallel to
## the pressure_<n> keys. The save format is unchanged: these are ordinary
## keys in the existing bests section.
static func typing_mode_key(difficulty_index: int) -> String:
	var clamped := clampi(difficulty_index, 0, TypingSettings.DIFFICULTY_IDS.size() - 1)
	return "%s_%s" % [RunOptions.MODE_TYPING, TypingSettings.DIFFICULTY_IDS[clamped]]


func daily_best(date: String) -> int:
	return int(daily_bests.get(date, 0))


func max_selectable_pressure() -> int:
	return RunOptions.max_selectable(highest_pressure_cleared)


func best_score() -> int:
	var top := 0
	for mode: String in bests:
		top = maxi(top, int(bests[mode]))
	return top


## Stats UnlockTracker.evaluate() reads. Call after record_run() so this run counts.
func unlock_stats() -> Dictionary:
	return {
		"runs_played": float(runs_played),
		"runs_won": float(runs_won),
		"fusions_ignited": float(fusions_ignited),
		"highest_pressure_cleared": float(highest_pressure_cleared),
		"best_score": float(best_score()),
	}


## Folds a finished run in and returns true when `score` beats the mode's
## best. Wins outside the Daily Run raise the pressure ladder.
func record_run(mode: String, score: int, won: bool, pressure: int, daily_date: String = "") -> bool:
	runs_played += 1
	if won:
		runs_won += 1
		if mode != RunOptions.MODE_DAILY and not mode.begins_with(RunOptions.MODE_TYPING):
			highest_pressure_cleared = maxi(highest_pressure_cleared, pressure)
	if mode == RunOptions.MODE_DAILY and daily_date != "":
		daily_bests[daily_date] = maxi(daily_best(daily_date), score)
	var is_best := score > best(mode)
	if is_best:
		bests[mode] = score
	return is_best
