extends GutTest

const PolicyBase = preload("res://src/sim/policies/sim_policy.gd")
const DualPolicy = preload("res://src/sim/policies/dual_weapon_policy.gd")
const CampaignPolicies = preload("res://tools/campaign_report_policies.gd")

var registry: UpgradeRegistry


func before_each() -> void:
	WeaveMods.clear_all()
	registry = UpgradeRegistry.load_dir()


func after_each() -> void:
	WeaveMods.clear_all()


func test_policy_swaps_and_drafts_into_both_slots() -> void:
	var policy := DualPolicy.new() as DualWeaponPolicy
	var rack := WeaponRack.new()
	var first := policy.pick_upgrade(_offer([&"arc_coil", &"rail_driver", &"glass_cannon"]), rack)
	assert_same(first.get("def"), registry.get_def(&"rail_driver"))
	assert_eq(int(first.get("slot", -1)), DualWeaponPolicy.BOSS_SLOT)
	_install(rack, first)
	var second := policy.pick_upgrade(_offer([&"rail_driver", &"arc_coil", &"chain_reaction"]), rack)
	assert_same(second.get("def"), registry.get_def(&"arc_coil"))
	assert_eq(int(second.get("slot", -1)), DualWeaponPolicy.CROWD_SLOT)
	_install(rack, second)
	assert_true(rack.slots[0].upgrade_ids.has(&"rail_driver"))
	assert_true(rack.slots[1].upgrade_ids.has(&"arc_coil"))
	var core := FusionCore.new()
	var crowd := DualWeaponPolicy.swap_state(rack, core, 10.0, false, 6, "Crowd")
	assert_true(policy.wants_swap(crowd))
	assert_true(policy.try_swap(crowd))
	assert_eq(rack.active, DualWeaponPolicy.CROWD_SLOT)
	assert_false(policy.try_swap(crowd), "the production swap cooldown blocks an immediate second swap")
	rack.tick(WeaponRack.SWAP_COOLDOWN)
	var boss := DualWeaponPolicy.swap_state(rack, core, 10.45, true, 1, "Boss")
	assert_true(policy.wants_swap(boss))
	assert_true(policy.try_swap(boss))
	assert_eq(rack.active, DualWeaponPolicy.BOSS_SLOT)
	rack.tick(WeaponRack.SWAP_COOLDOWN)
	assert_false(policy.wants_swap(boss), "the boss build stays selected for a boss")


func test_baseline_policy_is_unchanged() -> void:
	var baseline := PolicyBase.BaselinePolicy.new() as SimPolicy
	var rack := WeaponRack.new()
	for seed_value: int in range(8):
		var run := RunState.new(seed_value)
		var offer := run.roll_draft(registry)
		var choice := baseline.pick_upgrade(offer, run.rack)
		assert_same(choice.get("def"), RunFlowHelpers.autoplay_pick(offer), "seed %d keeps the autopilot card" % seed_value)
		assert_eq(int(choice.get("slot", -1)), run.rack.active)
		assert_true(run.rack.slots[0].upgrades.is_empty(), "choosing a card does not install it")
	assert_false(baseline.wants_swap({}))
	var pinned := _offer([&"glass_cannon", &"arc_coil", &"phoenix_core"])
	assert_same(baseline.pick_upgrade(pinned, rack).get("def"), registry.get_def(&"arc_coil"))
	var empty := baseline.pick_upgrade([], rack)
	assert_null(empty.get("def"))
	assert_eq(int(empty.get("slot", -1)), 0)
	var default_args := CampaignPolicies.parse_args(PackedStringArray())
	assert_eq(String(default_args.get("error", "")), "")
	assert_eq(String(default_args.get("policy", "")), CampaignPolicies.POLICY_BASELINE)
	var dual_args := CampaignPolicies.parse_args(PackedStringArray(["--policy=dual", "--seeds=3"]))
	assert_eq(String(dual_args.get("error", "")), "")
	assert_eq(String(dual_args.get("policy", "")), CampaignPolicies.POLICY_DUAL)
	assert_eq(dual_args.get("seeds", []), [3])
	assert_true(CampaignPolicies.make_policy(CampaignPolicies.POLICY_BASELINE) is SimPolicy)
	assert_true(CampaignPolicies.make_policy(CampaignPolicies.POLICY_DUAL) is DualWeaponPolicy)
	assert_null(CampaignPolicies.make_policy("random"))
	var invalid := CampaignPolicies.parse_args(PackedStringArray(["--policy=random"]))
	assert_eq(String(invalid.get("error", "")), "unknown policy: random")


func _offer(ids: Array) -> Array[UpgradeDef]:
	var offer: Array[UpgradeDef] = []
	for id: Variant in ids:
		offer.append(registry.get_def(StringName(String(id))))
	return offer


func _install(rack: WeaponRack, choice: Dictionary) -> void:
	var def := choice.get("def") as UpgradeDef
	assert_not_null(def)
	if def != null:
		assert_true(rack.install(int(choice.get("slot", -1)), def))
