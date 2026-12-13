class_name TypingSettings
extends RefCounted
## Reads the typing-mode difficulty ladder out of Settings. Typing mode has its
## own ladder, separate from the game's Pew Pressure levels: the profile data
## lives in res://data/typing/difficulty/, named by DIFFICULTY_IDS.

const DIFFICULTY_IDS: Array[StringName] = [&"super_easy", &"easy", &"medium", &"hard"]
const DIFFICULTY_NAMES: Array[String] = ["Super Easy", "Easy", "Medium", "Hard"]
const DIFFICULTY_DIR := "res://data/typing/difficulty/"


## Loads the profile for a difficulty index, clamping it into range. Returns
## null only when the data file is missing.
static func profile_for(index: int) -> TypingDifficultyDef:
	var clamped := clampi(index, 0, DIFFICULTY_IDS.size() - 1)
	var path := "%s%s.tres" % [DIFFICULTY_DIR, DIFFICULTY_IDS[clamped]]
	if not ResourceLoader.exists(path):
		return null
	return load(path) as TypingDifficultyDef


## The player's current typing profile (Settings.instance() when none is given).
static func profile(settings: Settings = null) -> TypingDifficultyDef:
	var source := settings if settings != null else Settings.instance()
	return profile_for(source.typing_difficulty)


## Human-readable name for a difficulty index, clamped into range.
static func difficulty_name(index: int) -> String:
	var clamped := clampi(index, 0, DIFFICULTY_NAMES.size() - 1)
	return DIFFICULTY_NAMES[clamped]
