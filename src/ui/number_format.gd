class_name NumberFormat
extends RefCounted
## Standalone number display formatting for the UI: digit grouping, compact
## K/M/B suffixes, clocks and percentages. Pure static helpers, no Node tree,
## no engine clock and no RNG, so tests stay deterministic.

const GROUP_SEPARATOR := ","
const SUFFIXES := "KMB"
const UNIT := 1000.0
## Values below this many of a unit show one decimal; from here up none.
const ONE_DECIMAL_BELOW := 100.0
const DECIMAL_STEPS := 10.0
const DECIMAL_BASE := 10.0
const SECONDS_PER_MINUTE := 60
const SECONDS_PER_HOUR := 3600


## Thousands separators, with a leading '-' for negatives. A custom separator
## may be passed (including an empty one to group nothing).
static func grouped(n: int, sep: String = GROUP_SEPARATOR) -> String:
	var text := str(n)
	var negative := text.begins_with("-")
	if negative:
		text = text.substr(1)
	var out := ""
	for i in text.length():
		if i > 0 and (text.length() - i) % 3 == 0:
			out += sep
		out += text[i]
	if negative:
		return "-" + out
	return out


## Compact score-style number: K/M/B from a thousand up, one decimal below
## 100 of a unit and none above. Rounding never leaves '1000K' on screen; it
## rolls over to the next suffix instead.
static func compact(n: int) -> String:
	var magnitude := absf(float(n))
	if magnitude < UNIT:
		return str(n)
	var index := 0
	var unit := UNIT
	while index + 1 < SUFFIXES.length() and magnitude >= unit * UNIT:
		unit *= UNIT
		index += 1
	var value := magnitude / unit
	var shown := _rounded(value)
	if index + 1 < SUFFIXES.length() and shown >= UNIT:
		unit *= UNIT
		index += 1
		value = magnitude / unit
		shown = _rounded(value)
	var sign := "-" if n < 0 else ""
	return sign + _amount(shown) + SUFFIXES[index]


## 'M:SS' below an hour and 'H:MM:SS' from an hour up. Negative input clamps
## to zero; whole seconds are floored.
static func clock(seconds: float) -> String:
	var total := int(floorf(maxf(seconds, 0.0)))
	var minutes_total := int(floorf(float(total) / float(SECONDS_PER_MINUTE)))
	var secs := total - minutes_total * SECONDS_PER_MINUTE
	if total < SECONDS_PER_HOUR:
		return "%d:%02d" % [minutes_total, secs]
	var hours := int(floorf(float(minutes_total) / float(SECONDS_PER_MINUTE)))
	var minutes := minutes_total - hours * SECONDS_PER_MINUTE
	return "%d:%02d:%02d" % [hours, minutes, secs]


## Fraction (0.0..1.0) as a clamped 0..100 percentage string, for example
## 0.725 -> '72.5%' at one decimal.
static func percent(frac: float, decimals: int = 0) -> String:
	var value := clampf(frac * 100.0, 0.0, 100.0)
	return _fixed(value, maxi(decimals, 0)) + "%"


static func _rounded(value: float) -> float:
	if value < ONE_DECIMAL_BELOW:
		return float(_round_tenths(value)) / DECIMAL_STEPS
	return float(roundi(value))


## Round to the nearest tenth, with exact halves going to the even tenth so
## 1.25 reads as '1.2' rather than drifting up.
static func _round_tenths(value: float) -> int:
	var scaled := value * DECIMAL_STEPS
	var lower := floori(scaled)
	var frac := scaled - float(lower)
	if frac > 0.5:
		return lower + 1
	if frac < 0.5:
		return lower
	if lower % 2 == 0:
		return lower
	return lower + 1


static func _amount(shown: float) -> String:
	if shown >= ONE_DECIMAL_BELOW:
		return str(roundi(shown))
	return String.num(shown, 1)


## Fixed-decimal text for non-negative values; String.num trims trailing
## zeros, so the digits are padded here to keep the requested places.
static func _fixed(value: float, places: int) -> String:
	var scale := pow(DECIMAL_BASE, float(places))
	var scaled := roundi(value * scale)
	if places <= 0:
		return str(scaled)
	var whole := floori(float(scaled) / scale)
	var frac := scaled - whole * int(scale)
	var frac_text := str(frac)
	while frac_text.length() < places:
		frac_text = "0" + frac_text
	return "%d.%s" % [whole, frac_text]
