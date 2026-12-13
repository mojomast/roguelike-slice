class_name DpsMeter
extends RefCounted
## Standalone damage statistics for the debug overlay and stats screen.
## Time is passed in by the caller (seconds, monotonic) so the meter never
## reads a clock itself; the same samples replay identically in a fixed step.
##
## dps() is the damage recorded inside the trailing `window_s` divided by that
## window length, so a fresh burst reads its raw rate rather than being diluted
## by a partial window. peak_dps() is the highest WINDOW_S rate seen at a
## record() call since the last reset().

## Default trailing window for dps() and breakdown().
const WINDOW_S := 3.0
## Samples older than this (relative to the newest prune time) are dropped.
const MAX_WINDOW_S := 10.0
## Hard cap on the retained sample buffer; oldest samples go first.
const MAX_SAMPLES := 2048
## Guard against a zero or negative window dividing by zero.
const MIN_WINDOW_S := 0.000001

var _samples: Array[Dictionary] = []
var _total := 0.0
var _peak := 0.0


## Adds one damage event caused by `source_id` at `now_s`.
func record(now_s: float, source_id: String, amount: float) -> void:
	if amount <= 0.0:
		return
	_samples.append({"t": now_s, "source": source_id, "amount": amount})
	_total += amount
	prune(now_s)
	_peak = maxf(_peak, dps(now_s))


## Damage per second over the trailing `window_s`, ending at `now_s`.
func dps(now_s: float, window_s: float = WINDOW_S) -> float:
	var w := clampf(window_s, MIN_WINDOW_S, MAX_WINDOW_S)
	return _window_sum(now_s, w) / w


## Per-source stats in the trailing `window_s`, sorted by dps descending then
## by source id. Each entry is {source_id: String, dps: float, share: float}.
## Shares are the source's fraction of the window's damage and sum to 1 when
## any damage lands in the window (empty array otherwise).
func breakdown(now_s: float, window_s: float = WINDOW_S) -> Array:
	var w := clampf(window_s, MIN_WINDOW_S, MAX_WINDOW_S)
	var sums := {}
	for s in _samples:
		if _in_window(s, now_s, w):
			var key: String = s["source"]
			sums[key] = float(sums.get(key, 0.0)) + float(s["amount"])
	var window_total := 0.0
	for key in sums:
		window_total += float(sums[key])
	var out: Array = []
	for key in sums:
		var source_sum: float = float(sums[key])
		var share := 0.0
		if window_total > 0.0:
			share = source_sum / window_total
		out.append({"source_id": key, "dps": source_sum / w, "share": share})
	out.sort_custom(_by_dps_desc)
	return out


## Highest WINDOW_S rate observed at record() since the last reset().
func peak_dps() -> float:
	return _peak


## All damage recorded since the last reset(), including pruned samples.
func total() -> float:
	return _total


## Drops samples older than MAX_WINDOW_S relative to `now_s` and trims the
## buffer to MAX_SAMPLES, oldest first.
func prune(now_s: float) -> void:
	var cutoff := now_s - MAX_WINDOW_S
	var kept: Array[Dictionary] = []
	for s in _samples:
		if float(s["t"]) >= cutoff - MIN_WINDOW_S:
			kept.append(s)
	_samples = kept
	if _samples.size() > MAX_SAMPLES:
		_samples.assign(_samples.slice(_samples.size() - MAX_SAMPLES))


func reset() -> void:
	_samples.clear()
	_total = 0.0
	_peak = 0.0


func _window_sum(now_s: float, window_s: float) -> float:
	var sum := 0.0
	for s in _samples:
		if _in_window(s, now_s, window_s):
			sum += float(s["amount"])
	return sum


static func _in_window(sample: Dictionary, now_s: float, window_s: float) -> bool:
	# Half-open (now - window, now] so a sample landing exactly on an older
	# boundary is not counted twice between adjacent windows.
	return float(sample["t"]) > now_s - window_s and float(sample["t"]) <= now_s + MIN_WINDOW_S


static func _by_dps_desc(a: Dictionary, b: Dictionary) -> bool:
	var ad := float(a["dps"])
	var bd := float(b["dps"])
	if not is_equal_approx(ad, bd):
		return ad > bd
	return String(a["source_id"]) < String(b["source_id"])
