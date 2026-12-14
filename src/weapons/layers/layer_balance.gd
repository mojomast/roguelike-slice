class_name LayerBalance
extends RefCounted
## Caps and the live-damage hook. Woven shots are real, but LIVE_SCALE stays
## at 0 so they do not move kill timing, drops or the pinned autopilot seeds.
## Tests and `--weave-live` run the sim at full scale. Raise LIVE_SCALE only
## after re-measuring the 6/8 floor with seeds 0 and 7 still winning.

const LIVE_SCALE := 0.0
const MAX_PROJECTILES := 48
const MAX_RECURSION := 3
const MAX_CHAIN := 4
const MAX_PROCS_PER_TICK := 24
const MAX_VOLLEY := 8
const PATTERN_CAP := 2
const BEHAVIOR_CAP := 4
const ELEMENT_CAP := 3
const TRIGGER_CAP := 3

## Tests set this to a scale >= 0. Negative means "use LIVE_SCALE / the CLI".
static var forced_scale := -1.0


static func live_scale() -> float:
	if forced_scale >= 0.0:
		return forced_scale
	var cli := CliArgs.from_os()
	if bool(cli.get("weave_live", false)):
		return 1.0
	return LIVE_SCALE


static func kind_cap(kind: LayerDef.Kind) -> int:
	match kind:
		LayerDef.Kind.PATTERN:
			return PATTERN_CAP
		LayerDef.Kind.BEHAVIOR:
			return BEHAVIOR_CAP
		LayerDef.Kind.ELEMENT:
			return ELEMENT_CAP
		_:
			return TRIGGER_CAP
