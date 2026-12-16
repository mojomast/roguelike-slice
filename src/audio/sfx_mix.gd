class_name SfxMix
extends RefCounted
## Mix data for AudioDirector: per-hook gain, voice cap, repeat gap and pitch
## jitter. The rendered sounds in assets/audio are already loudness-matched by
## tools/sfx/render_sfx.py; these tables tune them in the game mix without a
## re-render. Hooks missing from a table use the defaults.

## Players live on this bus; AudioDirector creates it when the layout lacks one.
const BUS := &"SFX"
## Level every hook starts from before its own gain.
const BASE_DB := -6.0
const DEFAULT_VOICES := 3
## Minimum seconds between two plays of the same hook (rapid fire).
const DEFAULT_GAP := 0.045
const STEAL_FADE_S := 0.015
const STEAL_SILENCE_DB := -60.0

const GAIN_DB := {
	"shot": -3.0, "laser": -2.0, "hit": -2.0, "graze": -3.0, "shard": -2.0, "ricochet": -2.0,
	"zap": -1.0, "armor": -2.0, "ui_move": -2.0, "missile": -1.0, "wave_ring": -1.0,
	"explode_big": 1.0, "fusion_overload": 1.0, "player_die": 1.0,
}

## Simultaneous voices per hook. The oldest voice of a hook is stolen when a
## new one would exceed its cap, so a wall of hits never drowns the mix.
const MAX_VOICES := {
	"shot": 3, "laser": 2, "hit": 4, "graze": 2, "shard": 4, "ricochet": 3, "zap": 3, "armor": 2,
	"lance": 2, "crit": 2, "blast": 3, "wave_ring": 2, "missile": 3, "explode_small": 4,
	"explode_big": 2, "rail": 2, "cancel": 2, "capsule": 2, "player_die": 1, "boss_warning": 1,
	"boss_phase": 1, "fusion_absorb": 1, "fusion_ignite": 1, "fusion_overload": 1, "discovery": 1,
	"new_best": 1, "win": 1, "lose": 1, "start": 1, "elite": 2, "essence": 2, "ui_move": 2,
	"ui_confirm": 1, "offer": 1, "pick": 1, "power_up": 1, "shield_hit": 2,
}

const MIN_GAP := {
	"shot": 0.05, "laser": 0.06, "hit": 0.035, "graze": 0.06, "shard": 0.03, "ricochet": 0.04,
	"explode_big": 0.12, "fusion_overload": 0.3, "fusion_ignite": 0.3, "discovery": 0.5, "new_best": 0.5,
	"boss_warning": 0.5, "player_die": 0.3, "ui_move": 0.03,
}

## Relative pitch spread per play (0.06 = +-6%) so repeated sounds never read
## as one sample on a loop. Musical stingers stay in tune (no entry).
const PITCH_JITTER := {
	"shot": 0.06, "laser": 0.03, "hit": 0.08, "graze": 0.0, "shard": 0.08, "ricochet": 0.08,
	"zap": 0.06, "armor": 0.06, "lance": 0.04, "crit": 0.04, "blast": 0.07, "wave_ring": 0.05,
	"missile": 0.05, "explode_small": 0.07, "explode_big": 0.04, "rail": 0.03, "shield_hit": 0.04,
	"cancel": 0.04, "ui_move": 0.02,
}


static func gain_db(hook: String) -> float:
	return float(GAIN_DB.get(hook, 0.0))


static func max_voices(hook: String) -> int:
	return int(MAX_VOICES.get(hook, DEFAULT_VOICES))


static func min_gap(hook: String) -> float:
	return float(MIN_GAP.get(hook, DEFAULT_GAP))


static func pitch_jitter(hook: String) -> float:
	return float(PITCH_JITTER.get(hook, 0.0))


# --- Authored WAV-backed weapon profile namespace ----------------------------
# WAV-backed authored layers use layer-scoped rules instead of legacy per-hook
# OGG tables. Tiers mirror the reviewed AuditionPlan/audio-audit conventions
# (identity 4, modifier 5, routine impact 6, cosmetic 7); protected tiers 1/2
# are never assigned here. Pitch jitter is zero so explicit semantic pitch
# (capture perfect 1.15 / normal 1.0) is preserved.
const AUTHORED_LAYER_GAIN_DB := {
	"attack": 0.0, "body": 0.0, "element": -1.0, "accent": -2.0,
	"charge_start": -1.0, "charge_sustain": -2.0, "charge_threshold": -1.0,
	"release": 0.0, "impact": -2.0, "tail": -4.0, "reflect": -1.0,
	"overload": 0.0, "evolution": 0.0, "synergy": -1.0,
}
const AUTHORED_LAYER_TIER := {
	"attack": 4, "body": 4, "element": 4, "accent": 5,
	"charge_start": 4, "charge_sustain": 4, "charge_threshold": 4,
	"release": 4, "impact": 6, "tail": 7, "reflect": 5, "overload": 6,
	"evolution": 5, "synergy": 5,
}
const AUTHORED_LAYER_MAX_VOICES := {
	"attack": 4, "body": 3, "element": 3, "accent": 4,
	"charge_start": 2, "charge_sustain": 1, "charge_threshold": 2,
	"release": 3, "impact": 4, "tail": 3, "reflect": 4, "overload": 2,
	"evolution": 1, "synergy": 1,
}
const AUTHORED_LAYER_MIN_GAP := {
	"attack": 0.0, "body": 0.0, "element": 0.0, "accent": 0.0,
	"charge_start": 0.05, "charge_sustain": 0.0, "charge_threshold": 0.05,
	"release": 0.03, "impact": 0.0, "tail": 0.03, "reflect": 0.0,
	"overload": 0.03, "evolution": 0.0, "synergy": 0.0,
}
const AUTHORED_LAYER_PITCH_JITTER := {
	"attack": 0.0, "body": 0.0, "element": 0.0, "accent": 0.0,
	"charge_start": 0.0, "charge_sustain": 0.0, "charge_threshold": 0.0,
	"release": 0.0, "impact": 0.0, "tail": 0.0, "reflect": 0.0,
	"overload": 0.0, "evolution": 0.0, "synergy": 0.0,
}
const AUTHORED_DEFAULT_TIER := 6


static func is_authored_layer(layer: String) -> bool:
	return AUTHORED_LAYER_TIER.has(layer)


static func authored_layer_gain_db(layer: String) -> float:
	return float(AUTHORED_LAYER_GAIN_DB.get(layer, 0.0))


static func authored_layer_tier(layer: String) -> int:
	return int(AUTHORED_LAYER_TIER.get(layer, AUTHORED_DEFAULT_TIER))


static func authored_layer_max_voices(layer: String) -> int:
	return int(AUTHORED_LAYER_MAX_VOICES.get(layer, DEFAULT_VOICES))


static func authored_layer_min_gap(layer: String) -> float:
	return float(AUTHORED_LAYER_MIN_GAP.get(layer, DEFAULT_GAP))


static func authored_layer_pitch_jitter(layer: String) -> float:
	return float(AUTHORED_LAYER_PITCH_JITTER.get(layer, 0.0))


static func fade_out(player: AudioStreamPlayer) -> Tween:
	var tween := player.create_tween()
	tween.tween_property(player, "volume_db", STEAL_SILENCE_DB, STEAL_FADE_S)
	tween.tween_callback(player.stop)
	return tween


## Creates the SFX bus (sent to Master) if the bus layout has none.
static func ensure_bus() -> int:
	var idx := AudioServer.get_bus_index(BUS)
	if idx < 0:
		AudioServer.add_bus()
		idx = AudioServer.bus_count - 1
		AudioServer.set_bus_name(idx, BUS)
		AudioServer.set_bus_send(idx, &"Master")
	return idx
