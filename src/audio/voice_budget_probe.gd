class_name VoiceBudgetProbe
extends RefCounted

const DEFAULT_TIER := VoiceBudget.TIER_ROUTINE_IMPACT
const HOOK_TIERS := {
	"boss_warning": VoiceBudget.TIER_CRITICAL_WARNING,
	"boss_phase": VoiceBudget.TIER_CRITICAL_WARNING,
	"elite": VoiceBudget.TIER_CRITICAL_WARNING,
	"player_die": VoiceBudget.TIER_PLAYER_DAMAGE,
	"shield_hit": VoiceBudget.TIER_PLAYER_DAMAGE,
	"typing_mistake": VoiceBudget.TIER_PLAYER_DAMAGE,
	"cancel": VoiceBudget.TIER_REWARD,
	"drive_ready": VoiceBudget.TIER_REWARD,
	"drive_start": VoiceBudget.TIER_REWARD,
	"drive_finish": VoiceBudget.TIER_REWARD,
	"finish_mirror_engine": VoiceBudget.TIER_REWARD,
	"finish_solar_lance": VoiceBudget.TIER_REWARD,
	"finish_graviton_well": VoiceBudget.TIER_REWARD,
	"ballet_chime": VoiceBudget.TIER_COSMETIC,
	"win": VoiceBudget.TIER_REWARD,
	"lose": VoiceBudget.TIER_REWARD,
	"discovery": VoiceBudget.TIER_REWARD,
	"new_best": VoiceBudget.TIER_REWARD,
	"typing_word_done": VoiceBudget.TIER_REWARD,
	"typing_phrase_done": VoiceBudget.TIER_REWARD,
	"typing_combo_tier": VoiceBudget.TIER_REWARD,
	"reflect": VoiceBudget.TIER_REWARD,
	"perfect_reflect": VoiceBudget.TIER_REWARD,
	"charge_complete": VoiceBudget.TIER_REWARD,
	"charge_threshold": VoiceBudget.TIER_REWARD,
	"shot": VoiceBudget.TIER_WEAPON_IDENTITY,
	"laser": VoiceBudget.TIER_WEAPON_IDENTITY,
	"rail": VoiceBudget.TIER_WEAPON_IDENTITY,
	"zap": VoiceBudget.TIER_WEAPON_IDENTITY,
	"missile": VoiceBudget.TIER_WEAPON_IDENTITY,
	"capsule": VoiceBudget.TIER_MODIFIER,
	"weave_split": VoiceBudget.TIER_MODIFIER,
	"weave_ricochet": VoiceBudget.TIER_MODIFIER,
	"weave_pierce": VoiceBudget.TIER_MODIFIER,
	"weave_chain": VoiceBudget.TIER_MODIFIER,
	"weave_homing": VoiceBudget.TIER_MODIFIER,
	"weave_returning": VoiceBudget.TIER_MODIFIER,
	"power_up": VoiceBudget.TIER_MODIFIER,
	"fusion_absorb": VoiceBudget.TIER_MODIFIER,
	"fusion_ignite": VoiceBudget.TIER_MODIFIER,
	"fusion_overload": VoiceBudget.TIER_MODIFIER,
	"ricochet": VoiceBudget.TIER_MODIFIER,
	"shard": VoiceBudget.TIER_MODIFIER,
	"lance": VoiceBudget.TIER_MODIFIER,
	"crit": VoiceBudget.TIER_MODIFIER,
	"blast": VoiceBudget.TIER_MODIFIER,
	"wave_ring": VoiceBudget.TIER_MODIFIER,
	"essence": VoiceBudget.TIER_MODIFIER,
	"hit": VoiceBudget.TIER_ROUTINE_IMPACT,
	"armor": VoiceBudget.TIER_ROUTINE_IMPACT,
	"explode_small": VoiceBudget.TIER_ROUTINE_IMPACT,
	"explode_big": VoiceBudget.TIER_ROUTINE_IMPACT,
	"graze": VoiceBudget.TIER_COSMETIC,
	"offer": VoiceBudget.TIER_COSMETIC,
	"pick": VoiceBudget.TIER_COSMETIC,
	"start": VoiceBudget.TIER_COSMETIC,
	"ui_move": VoiceBudget.TIER_COSMETIC,
	"ui_confirm": VoiceBudget.TIER_COSMETIC,
	"typing_letter_ok": VoiceBudget.TIER_COSMETIC,
}


class TrackedBudget:
	extends VoiceBudget

	func request(hook: String, tier: int, now_s: float, key: String,
			length_s: float = -1.0) -> Dictionary:
		var decision: Dictionary = super.request(hook, tier, now_s, key, length_s)
		decision["voice_id"] = _next_id - 1 if bool(decision["play"]) else -1
		return decision


	func release(voice_id: int, now_s: float) -> void:
		var voice := _voice_by_id(voice_id)
		if voice != null:
			voice.ends_at = now_s
		prune(now_s)


static func tier_for(hook: String) -> int:
	return int(HOOK_TIERS.get(hook, DEFAULT_TIER))
