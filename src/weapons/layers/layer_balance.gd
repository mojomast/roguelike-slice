class_name LayerBalance
extends RefCounted
## Caps and the live-damage hook. The woven volley is on in normal play.
## LIVE_SCALE is the fraction of weapon damage each woven projectile carries,
## tuned so the extra fan is obvious without deleting the lane. `--weave-live`
## forces full scale for a film. The autopilot floor is measured with this
## scale on, not with the volley disabled.

const LIVE_SCALE := 0.12
## Minimum seconds between woven volleys, including beam sparks.
const VOLLEY_GAP := 0.18
const MAX_PROJECTILES := 48
const MAX_RECURSION := 3
const MAX_CHAIN := 4
const MAX_PROCS_PER_TICK := 24
const MAX_VOLLEY := 5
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
