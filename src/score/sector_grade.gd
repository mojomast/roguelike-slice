class_name SectorGrade
extends RefCounted
## GRADE-1: grades a cleared sector S/A/B/C/D from a plain stats summary.
##
## Pure and standalone: no scene tree, no clock and no RNG, so a results screen
## and a test grade the same numbers to the same letter. Stats keys are
## kills, spawned, hits_taken, time_s, par_time_s, medals and medals_spawned;
## a missing key reads as zero.

## Weight of each part in the final 0..1 score. A caller-supplied table is
## normalised by its sum, so {"kills": 1.0} grades on kills alone.
const DEFAULT_WEIGHTS: Dictionary = {
	"kills": 0.4,
	"no_damage": 0.25,
	"time": 0.2,
	"medals": 0.15,
}

## Score lost per hit taken; four hits zero the no-damage part.
const HIT_PENALTY: float = 0.25

## The time factor reaches zero at this multiple of par time.
const TIME_ZERO_MULT: float = 2.0

## Minimum score for each letter. The lookup sorts these descending, so the
## literal order here does not matter.
const THRESHOLDS: Dictionary = {
	"S": 0.9,
	"A": 0.75,
	"B": 0.6,
	"C": 0.4,
	"D": 0.0,
}

## Every part grade() scores, in reporting order.
const PARTS: Array[String] = ["kills", "no_damage", "time", "medals"]


## Grades one cleared sector. Returns {letter, score, parts}; score and every
## part are 0..1, and weights with a zero or missing total fall back to 0.0.
static func grade(stats: Dictionary, weights: Dictionary = DEFAULT_WEIGHTS) -> Dictionary:
	var parts := _parts(stats)
	var total_weight := 0.0
	var score := 0.0
	for part in PARTS:
		var weight := maxf(float(weights.get(part, 0.0)), 0.0)
		if weight <= 0.0:
			continue
		var value: float = parts[part]
		total_weight += weight
		score += value * weight
	if total_weight > 0.0:
		score /= total_weight
	score = clampf(score, 0.0, 1.0)
	return {
		"letter": _letter(score),
		"score": score,
		"parts": parts,
	}


static func _parts(stats: Dictionary) -> Dictionary:
	var time_s := float(stats.get("time_s", 0.0))
	var par_time_s := float(stats.get("par_time_s", 0.0))
	var hits := maxi(int(stats.get("hits_taken", 0)), 0)
	return {
		"kills": _ratio(int(stats.get("kills", 0)), int(stats.get("spawned", 0))),
		"no_damage": clampf(1.0 - float(hits) * HIT_PENALTY, 0.0, 1.0),
		"time": _time_factor(time_s, par_time_s),
		"medals": _ratio(int(stats.get("medals", 0)), int(stats.get("medals_spawned", 0))),
	}


## A sector with nothing to kill or collect has nothing to miss, so an empty
## denominator scores a full part instead of dividing by zero.
static func _ratio(got: int, total: int) -> float:
	if total <= 0:
		return 1.0
	return clampf(float(got) / float(total), 0.0, 1.0)


static func _time_factor(time_s: float, par_time_s: float) -> float:
	if par_time_s <= 0.0 or time_s <= par_time_s:
		return 1.0
	var zero_at := par_time_s * TIME_ZERO_MULT
	if zero_at <= par_time_s:
		return 0.0
	return clampf(1.0 - (time_s - par_time_s) / (zero_at - par_time_s), 0.0, 1.0)


static func _letter(score: float) -> String:
	for letter in _letters_descending():
		if score >= float(THRESHOLDS[letter]):
			return letter
	return "D"


static func _letters_descending() -> Array[String]:
	var letters: Array[String] = []
	for key: Variant in THRESHOLDS:
		letters.append(String(key))
	letters.sort_custom(func(a: String, b: String) -> bool:
		return float(THRESHOLDS[a]) > float(THRESHOLDS[b]))
	return letters
