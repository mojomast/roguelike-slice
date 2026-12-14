class_name AchievementDefs
extends RefCounted

const TITLE_PREFIX := "achievement."
const RULES: Array[Dictionary] = [
	{
		"id": "sector_1_clear",
		"title": "Reef Breaker",
		"stat": "sectors_cleared",
		"op": ">=",
		"value": 1,
	},
	{
		"id": "sector_3_clear",
		"title": "Halfway Home",
		"stat": "sectors_cleared",
		"op": ">=",
		"value": 3,
	},
	{
		"id": "campaign_clear",
		"title": "Capsule Legend",
		"all_of": [
			{"stat": "won", "op": "==", "value": true},
			{"stat": "sectors_cleared", "op": ">=", "value": 5},
		],
	},
	{
		"id": "kills_100",
		"title": "Centurion",
		"stat": "kills",
		"op": ">=",
		"value": 100,
	},
	{
		"id": "kills_500",
		"title": "Exterminator",
		"stat": "kills",
		"op": ">=",
		"value": 500,
	},
	{
		"id": "chain_20",
		"title": "Chain Reaction",
		"stat": "max_chain",
		"op": ">=",
		"value": 20,
	},
	{
		"id": "relics_3",
		"title": "Relic Hunter",
		"stat": "relic_count",
		"op": ">=",
		"value": 3,
	},
	{
		"id": "flawless_campaign",
		"title": "Untouchable",
		"all_of": [
			{"stat": "won", "op": "==", "value": true},
			{"stat": "sectors_cleared", "op": ">=", "value": 5},
			{"stat": "deaths", "op": "==", "value": 0},
		],
	},
	{
		"id": "grazes_50",
		"title": "Bullet Dancer",
		"stat": "grazes",
		"op": ">=",
		"value": 50,
	},
	{
		"id": "capsules_30",
		"title": "Power Collector",
		"stat": "capsules",
		"op": ">=",
		"value": 30,
	},
	{
		"id": "score_100000",
		"title": "High Scorer",
		"stat": "score",
		"op": ">=",
		"value": 100000,
	},
	{
		"id": "endless_10",
		"title": "Beyond the Core",
		"stat": "endless_waves",
		"op": ">=",
		"value": 10,
	},
]


static func title_key(id: String) -> String:
	return TITLE_PREFIX + id


static func add_strings(table: StringTable) -> void:
	var entries: Dictionary = {}
	for rule: Dictionary in RULES:
		var id := String(rule.get("id", ""))
		if not id.is_empty():
			entries[title_key(id)] = String(rule.get("title", id))
	table.add_locale(StringTable.DEFAULT_LOCALE, entries)
