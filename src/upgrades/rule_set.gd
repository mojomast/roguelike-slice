class_name RuleSet
extends RefCounted
## The compiled shmup rules for one sector: classic defaults plus every
## drafted upgrade stacked on top. Gameplay systems read rules only from here.

const DEFAULTS := {
	# Power bar
	"cursor_step": 1, # slots a capsule advances the cursor
	"cursor_keep": false, # activating a slot leaves the cursor in place
	"capsule_magnet": 0.0, # px radius at which capsules drift to the ship
	"capsule_drop_bonus": 0.0, # extra drop chance added to every DropTable
	"graze_cursor_every": 0, # every N grazes advances the cursor (0 = off)
	"cursor_wraps_back": false, # cursor bounces at the ends instead of wrapping
	"slot_merge": false, # buying a slot also levels the next non-maxed slot
	"capsule_overflow_score": 0, # points for a capsule past the last slot (0 = off)
	"buy_keeps_cursor_every": 0, # every Nth buy leaves the cursor in place (0 = off)
	"start_cursor": 0, # cursor starts N slots in on setup and after power loss
	"death_keeps_levels": 0, # lose_power keeps up to N total levels (0 = classic wipe)
	"cursor_skips_maxed": false, # collecting skips maxed slots
	"capsule_double_every": 0, # every Nth capsule steps twice (0 = off)
	"slot_cap_bonus": 0, # every slot's max level gains this many levels
	"cursor_back_on_buy": false, # a buy steps the cursor back one slot
	# Options
	"max_options": 3,
	"option_mode": "trail", # "trail" (follow the ship's path) or "orbit"
	"option_formation": "", # "trail", "orbit", "fixed" or "spread" ("" = legacy mode)
	"options_block": false, # options erase enemy bullets they touch
	# Weapons: which WeaponDef each power slot grants (upgrades rewire these)
	"shot_weapon": "shot",
	"double_weapon": "double",
	"laser_weapon": "laser",
	"missile_weapon": "missile",
	"damage_mult": 1.0,
	"fire_rate_mult": 1.0,
	"missile_count": 1,
	"laser_width_mult": 1.0,
	"shot_bounces": 0, # player shots reflect off the play area's top/bottom this many times
	# Fusion Core (docs/FUSION.md): guns you power past melt into the core.
	"fusion_slots": 2, # absorbed guns the core holds (oldest drops out)
	"fusion_potency": 1.0, # payload damage multiplier
	"fusion_recursion": 0, # extra levels of payload-triggers-payload chain reactions
	# Sustained fire: cooldowns shrink from 1x to 1/(1+spin_up_max) while the
	# trigger is held, over spin_up_time seconds (0 = off, classic behaviour).
	"spin_up_max": 0.0,
	"spin_up_time": 2.0,
	# Ship
	"speed_bonus": 0, # extra speed levels beyond the bar's cap
	"shield_hits": 3,
	"shield_regen_time": 0.0, # seconds of no hits to regain one shield hit (0 = off)
	"extra_lives": 0,
	"keep_power_on_death": false,
	"hitbox_mult": 1.0,
	# Scoring
	"chain_window": 1.2, # seconds between kills to keep a chain
	"score_mult": 1.0,
	"cancel_on_kill_radius": 0.0, # kills turn nearby enemy bullets into points
	# Difficulty
	"rank_rate": 1.0,
	"bullet_speed_mult": 1.0,
	# Typing mode
	"typing_mult_bonus": 0.0, # added to the typing combo mult
	"typing_chip_mult": 1.0, # multiplies chips per word
	"typing_phrase_shield": 0, # shield hits granted per finished phrase
	"typing_mistake_forgive": 0, # wrong letters forgiven per word before a mistake counts
	"typing_combo_floor": 0, # combo never drops below this when a mistake resets it
}

const MULTIPLY_KEYS := ["damage_mult", "fire_rate_mult", "laser_width_mult", "hitbox_mult",
	"score_mult", "rank_rate", "bullet_speed_mult", "fusion_potency", "typing_chip_mult"]

var values: Dictionary = DEFAULTS.duplicate()


static func from_upgrades(upgrades: Array) -> RuleSet:
	var rules := RuleSet.new()
	for u in upgrades:
		rules.apply(u)
	return rules


func apply(upgrade: UpgradeDef) -> void:
	for key in upgrade.effects:
		if not DEFAULTS.has(key):
			push_error("Upgrade %s uses unknown rule key '%s'" % [upgrade.id, key])
			continue
		var current: Variant = values[key]
		var delta: Variant = upgrade.effects[key]
		match typeof(current):
			TYPE_BOOL:
				values[key] = current or bool(delta)
			TYPE_STRING:
				values[key] = String(delta)
			TYPE_FLOAT:
				values[key] = float(current) * float(delta) if key in MULTIPLY_KEYS else float(current) + float(delta)
			_:
				values[key] = int(current) + int(delta)


func b(key: String) -> bool:
	return bool(values[key])


func i(key: String) -> int:
	return int(values[key])


func f(key: String) -> float:
	return float(values[key])


func s(key: String) -> String:
	return String(values[key])
