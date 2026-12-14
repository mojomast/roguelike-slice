extends GutTest
## Contract tests for tools/campaign_report_lib.gd: pick rates, per-card win
## rates against the overall campaign rate, per-sector economy means, and the
## seeded policy stream. Synthetic events only; no campaign is played here.

const CampaignLib = preload("res://tools/campaign_report_lib.gd")


func _row(rows: Array, id: String) -> Dictionary:
	for row_value in rows:
		var row: Dictionary = row_value
		if String(row.get("id", "")) == id:
			return row
	return {}


func test_pick_rate_is_picks_over_offers() -> void:
	var events: Array = [
		{"kind": "campaign", "campaign": 0, "won": false},
		{"kind": "offer", "campaign": 0, "sector": 1, "source": "draft", "ids": ["alpha", "beta"]},
		{"kind": "offer", "campaign": 0, "sector": 2, "source": "draft", "ids": ["alpha", "gamma"]},
		{"kind": "pick", "campaign": 0, "sector": 1, "source": "draft", "id": "alpha"},
		{"kind": "offer", "campaign": 0, "sector": 2, "source": "shop", "ids": ["delta"]},
	]
	var rows := CampaignLib.pick_table(events)
	var alpha := _row(rows, "alpha")
	assert_eq(int(alpha.get("offered", 0)), 2)
	assert_eq(int(alpha.get("picked", 0)), 1)
	assert_almost_eq(float(alpha.get("pick_rate", 0.0)), 0.5, 0.0001)
	var beta := _row(rows, "beta")
	assert_eq(int(beta.get("offered", 0)), 1)
	assert_eq(int(beta.get("picked", 0)), 0)
	assert_almost_eq(float(beta.get("pick_rate", 0.0)), 0.0, 0.0001)
	var delta := _row(rows, "delta")
	assert_eq(int(delta.get("offered", 0)), 1)
	assert_eq(int(delta.get("picked", 0)), 0)


func test_win_rate_when_picked_vs_overall() -> void:
	var events: Array = [
		{"kind": "campaign", "campaign": 0, "won": true, "sectors_reached": 5},
		{"kind": "campaign", "campaign": 1, "won": false, "sectors_reached": 2},
		{"kind": "offer", "campaign": 0, "sector": 1, "source": "draft", "ids": ["winner", "loser"]},
		{"kind": "offer", "campaign": 1, "sector": 1, "source": "draft", "ids": ["loser", "unpicked"]},
		{"kind": "pick", "campaign": 0, "sector": 1, "source": "draft", "id": "winner"},
		{"kind": "pick", "campaign": 1, "sector": 1, "source": "draft", "id": "loser"},
	]
	var rows := CampaignLib.pick_table(events)
	var overall := float(_row(rows, "winner").get("overall_win_rate", 0.0))
	assert_almost_eq(overall, 0.5, 0.0001)
	var winner := _row(rows, "winner")
	assert_eq(int(winner.get("campaigns_picked", 0)), 1)
	assert_eq(int(winner.get("campaigns_won_when_picked", 0)), 1)
	assert_almost_eq(float(winner.get("win_rate_when_picked", 0.0)), 1.0, 0.0001)
	var loser := _row(rows, "loser")
	assert_eq(int(loser.get("campaigns_picked", 0)), 1)
	assert_almost_eq(float(loser.get("win_rate_when_picked", 0.0)), 0.0, 0.0001)
	var unpicked := _row(rows, "unpicked")
	assert_eq(int(unpicked.get("campaigns_picked", 0)), 0)
	assert_almost_eq(float(unpicked.get("win_rate_when_picked", 0.0)), 0.0, 0.0001)


func test_economy_means_per_sector() -> void:
	var events: Array = [
		{"kind": "sector_end", "campaign": 0, "sector": 1, "cleared": true,
			"ticks": 600, "lives_lost": 0, "earned": 10, "scrap": 10},
		{"kind": "sector_end", "campaign": 1, "sector": 1, "cleared": true,
			"ticks": 1200, "lives_lost": 1, "earned": 20, "scrap": 20},
		{"kind": "shop_entry", "campaign": 0, "sector": 2, "scrap": 8},
		{"kind": "buy", "campaign": 0, "sector": 2, "id": "a", "cost": 6},
		{"kind": "shop_entry", "campaign": 1, "sector": 2, "scrap": 4},
		{"kind": "buy", "campaign": 1, "sector": 2, "id": "b", "cost": 2},
		{"kind": "sector_end", "campaign": 0, "sector": 2, "cleared": true,
			"ticks": 900, "lives_lost": 2, "earned": 30, "scrap": 32},
	]
	var rows := CampaignLib.economy_table(events)
	assert_eq(rows.size(), 2, str(rows))
	var sector_one: Dictionary = rows[0]
	assert_eq(int(sector_one.get("sector", 0)), 1)
	assert_eq(int(sector_one.get("attempts", 0)), 2)
	assert_almost_eq(float(sector_one.get("mean_earned", 0.0)), 15.0, 0.0001)
	assert_almost_eq(float(sector_one.get("mean_spent", 0.0)), 0.0, 0.0001)
	assert_almost_eq(float(sector_one.get("mean_unspent", 0.0)), 0.0, 0.0001)
	var sector_two: Dictionary = rows[1]
	assert_eq(int(sector_two.get("sector", 0)), 2)
	assert_eq(int(sector_two.get("attempts", 0)), 1)
	assert_almost_eq(float(sector_two.get("mean_earned", 0.0)), 30.0, 0.0001)
	assert_almost_eq(float(sector_two.get("mean_spent", 0.0)), 8.0, 0.0001)
	assert_almost_eq(float(sector_two.get("mean_unspent", 0.0)), 6.0, 0.0001)
	var sectors := CampaignLib.sector_table(events)
	assert_eq(sectors.size(), 2, str(sectors))
	var sector_one_stats: Dictionary = sectors[0]
	assert_almost_eq(float(sector_one_stats.get("mean_seconds", 0.0)), 15.0, 0.0001)
	assert_almost_eq(float(sector_one_stats.get("mean_lives_lost", 0.0)), 0.5, 0.0001)


func test_policy_rng_is_reproducible() -> void:
	var candidates: Array = [
		{"id": "cheap", "score": 1.0},
		{"id": "dear", "score": 9.0},
		{"id": "mid", "score": 4.0},
	]
	var first := CampaignLib.make_policy_rng(7)
	var second := CampaignLib.make_policy_rng(7)
	assert_eq(first.seed, second.seed)
	var first_choices: Array[int] = []
	var second_choices: Array[int] = []
	for _i in 32:
		first_choices.append(CampaignLib.policy_choice(
			CampaignLib.POLICY_RANDOM, first, candidates))
		second_choices.append(CampaignLib.policy_choice(
			CampaignLib.POLICY_RANDOM, second, candidates))
	assert_eq(first_choices, second_choices)
	assert_eq(CampaignLib.policy_choice(CampaignLib.POLICY_FIRST, first, candidates), 0)
	assert_eq(CampaignLib.policy_choice(CampaignLib.POLICY_GREEDY_COST, first, candidates), 1)
	var other := CampaignLib.make_policy_rng(8)
	assert_ne(first.seed, other.seed)
