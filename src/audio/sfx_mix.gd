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
	"shot": 0.06, "laser": 0.03, "hit": 0.08, "graze": 0.05, "shard": 0.08, "ricochet": 0.08,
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
