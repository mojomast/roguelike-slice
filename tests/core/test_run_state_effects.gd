extends GutTest

const DEFAULT_RULES_BEFORE_WIRE := {
	"cursor_step": 1,
	"cursor_keep": false,
	"capsule_magnet": 0.0,
	"capsule_drop_bonus": 0.0,
	"graze_cursor_every": 0,
	"cursor_wraps_back": false,
	"slot_merge": false,
	"capsule_overflow_score": 0,
	"buy_keeps_cursor_every": 0,
	"start_cursor": 0,
	"death_keeps_levels": 0,
	"cursor_skips_maxed": false,
	"capsule_double_every": 0,
	"slot_cap_bonus": 0,
	"cursor_back_on_buy": false,
	"max_options": 3,
	"option_mode": "trail",
	"option_formation": "",
	"options_block": false,
	"shot_weapon": "shot",
	"double_weapon": "double",
	"laser_weapon": "laser",
	"missile_weapon": "missile",
	"damage_mult": 1.0,
	"fire_rate_mult": 1.0,
	"missile_count": 1,
	"laser_width_mult": 1.0,
	"shot_bounces": 0,
	"fusion_slots": 2,
	"fusion_potency": 1.0,
	"fusion_recursion": 0,
	"spin_up_max": 0.0,
	"spin_up_time": 2.0,
	"speed_bonus": 0,
	"shield_hits": 3,
	"shield_regen_time": 0.0,
	"extra_lives": 0,
	"keep_power_on_death": false,
	"hitbox_mult": 1.0,
	"chain_window": 1.2,
	"score_mult": 1.0,
	"cancel_on_kill_radius": 0.0,
	"rank_rate": 1.0,
	"bullet_speed_mult": 1.0,
	"typing_mult_bonus": 0.0,
	"typing_chip_mult": 1.0,
	"typing_phrase_shield": 0,
	"typing_mistake_forgive": 0,
	"typing_combo_floor": 0,
}

const PRESSURE_3_RULES_BEFORE_WIRE := {
	"cursor_step": 1,
	"cursor_keep": false,
	"capsule_magnet": 0.0,
	"capsule_drop_bonus": -0.08,
	"graze_cursor_every": 0,
	"cursor_wraps_back": false,
	"slot_merge": false,
	"capsule_overflow_score": 0,
	"buy_keeps_cursor_every": 0,
	"start_cursor": 0,
	"death_keeps_levels": 0,
	"cursor_skips_maxed": false,
	"capsule_double_every": 0,
	"slot_cap_bonus": 0,
	"cursor_back_on_buy": false,
	"max_options": 3,
	"option_mode": "trail",
	"option_formation": "",
	"options_block": false,
	"shot_weapon": "shot",
	"double_weapon": "double",
	"laser_weapon": "laser",
	"missile_weapon": "missile",
	"damage_mult": 1.0,
	"fire_rate_mult": 1.0,
	"missile_count": 1,
	"laser_width_mult": 1.0,
	"shot_bounces": 0,
	"fusion_slots": 2,
	"fusion_potency": 1.0,
	"fusion_recursion": 0,
	"spin_up_max": 0.0,
	"spin_up_time": 2.0,
	"speed_bonus": 0,
	"shield_hits": 3,
	"shield_regen_time": 0.0,
	"extra_lives": 0,
	"keep_power_on_death": false,
	"hitbox_mult": 1.0,
	"chain_window": 1.2,
	"score_mult": 1.5208749999999995,
	"cancel_on_kill_radius": 0.0,
	"rank_rate": 1.25,
	"bullet_speed_mult": 1.12,
	"typing_mult_bonus": 0.0,
	"typing_chip_mult": 1.0,
	"typing_phrase_shield": 0,
	"typing_mistake_forgive": 0,
	"typing_combo_floor": 0,
}


func test_rules_unchanged_without_effects() -> void:
	var run := RunState.new(7)
	assert_null(run.get("_effect_engine"), "the engine is lazy")
	assert_eq_deep(run.rules().values, DEFAULT_RULES_BEFORE_WIRE)
	assert_eq(run.notify_effect(ConditionalEffect.Trigger.ON_KILL), 0)
	run.tick_effects(1.0)
	assert_null(run.get("_effect_engine"), "unused pass-throughs do not allocate an engine")
	assert_eq_deep(run.rules().values, DEFAULT_RULES_BEFORE_WIRE)


func test_pressure_rules_unchanged_without_effects() -> void:
	var run := RunState.new(7)
	run.set_pressure(3)
	assert_null(run.get("_effect_engine"))
	assert_eq_deep(run.rules().values, PRESSURE_3_RULES_BEFORE_WIRE)
	run.tick_effects(1.0)
	assert_eq_deep(run.rules().values, PRESSURE_3_RULES_BEFORE_WIRE)


func test_on_kill_effect_applies_through_run_state() -> void:
	var run := RunState.new(7)
	var upgrade := UpgradeDef.new()
	upgrade.id = &"test_base_damage"
	upgrade.effects = {"damage_mult": 2.0}
	run.add_upgrade(upgrade)
	var def := _effect(ConditionalEffect.Trigger.ON_KILL, {"max_options": 2, "damage_mult": 1.5}, 2.0)
	assert_true(run.add_conditional_effect(def))
	assert_not_null(run.get("_effect_engine"))
	assert_eq(run.rules().i("max_options"), 3, "registered but inactive effects do not apply")
	assert_almost_eq(run.rules().f("damage_mult"), 2.0, 0.0001)
	assert_eq(run.notify_effect(ConditionalEffect.Trigger.ON_GRAZE), 0)
	assert_eq(run.notify_effect(ConditionalEffect.Trigger.ON_KILL), 1)
	assert_eq(run.rules().i("max_options"), 5)
	assert_almost_eq(run.rules().f("damage_mult"), 3.0, 0.0001, "effects apply after drafted upgrades")


func test_effect_expires_via_tick_effects() -> void:
	var run := RunState.new(7)
	var def := _effect(ConditionalEffect.Trigger.ON_KILL, {"max_options": 2}, 0.5)
	assert_true(run.add_conditional_effect(def))
	assert_eq(run.notify_effect(ConditionalEffect.Trigger.ON_KILL), 1)
	assert_eq(run.rules().i("max_options"), 5)
	run.tick_effects(0.25)
	assert_eq(run.rules().i("max_options"), 5)
	run.tick_effects(0.26)
	assert_eq(run.rules().i("max_options"), 3)


func _effect(trigger: ConditionalEffect.Trigger, deltas: Dictionary, duration: float = 1.0) -> ConditionalEffect:
	var def := ConditionalEffect.new()
	def.id = &"test_run_state_effect"
	def.trigger = trigger
	def.rule_deltas = deltas
	def.duration_s = duration
	return def
