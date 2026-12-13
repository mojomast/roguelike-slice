class_name EventLibrary
extends RefCounted
## Data table and pure helpers for random run events. Events are built from an
## in-code table (no .tres), picked with a derived SeededRng so a run seed and
## sector always offer the same node, and resolved into a normalised outcome
## that reuses RuleSet.DEFAULTS keys only.

const MIN_EVENTS := 12
## Bounds applied by resolve() so a bad data row can never wreck a run.
const MAX_RULE_DELTA := 100.0
const MAX_INT_DELTA := 100
const MAX_SCRAP := 500
const MAX_SCORE := 5000
const MAX_LIVES := 5
const RNG_SALT := "run_event"

## One row per event. `choices` holds {"label": String, "outcome": Dictionary};
## outcome rule keys must exist in RuleSet.DEFAULTS.
const EVENT_TABLE: Array[Dictionary] = [
	{
		"id": &"derelict_convoy", "title": "Derelict Convoy",
		"min_sector": 0, "max_sector": 2, "weight": 3,
		"body": "A column of cargo haulers drifts without power. Their holds are sealed, but the escort drones still twitch.",
		"choices": [
			{"label": "Strip the holds", "outcome": {"scrap": 60, "text": "+60 scrap"}},
			{"label": "Overcharge the guns", "outcome": {
				"rule_deltas": {"damage_mult": 1.1}, "scrap": 20, "text": "Damage x1.1, +20 scrap"}},
		],
	},
	{
		"id": &"gambling_den", "title": "Gambling Den",
		"min_sector": 0, "max_sector": 2, "weight": 2,
		"body": "A hollowed asteroid runs a card table on reactor heat. The dealer smiles with too many teeth.",
		"choices": [
			{"label": "Bet the house", "outcome": {"score": 600, "text": "+600 score"}},
			{"label": "Cash out early", "outcome": {"scrap": 40, "text": "+40 scrap"}},
		],
	},
	{
		"id": &"shield_merchant", "title": "Shield Merchant",
		"min_sector": 0, "max_sector": 2, "weight": 3,
		"body": "A wandering fitter offers surplus plating. The install takes ten minutes and one favour.",
		"choices": [
			{"label": "Bolt on the plating", "outcome": {
				"rule_deltas": {"shield_hits": 1}, "text": "+1 shield hit"}},
			{"label": "Sell the spare parts", "outcome": {"scrap": 50, "text": "+50 scrap"}},
		],
	},
	{
		"id": &"scrap_bazaar", "title": "Scrap Bazaar",
		"min_sector": 0, "max_sector": 2, "weight": 2,
		"body": "Three factions trade hull fragments under a dead sun. Everything is negotiable except the toll.",
		"choices": [
			{"label": "Trade for scrap", "outcome": {"scrap": 90, "text": "+90 scrap"}},
			{"label": "Take the toll deal", "outcome": {
				"rule_deltas": {"score_mult": 0.9}, "scrap": 150, "text": "Score x0.9, +150 scrap"}},
		],
	},
	{
		"id": &"ghost_signal", "title": "Ghost Signal",
		"min_sector": 1, "max_sector": 2, "weight": 2,
		"body": "An old distress beacon repeats a name you almost recognise. The carrier wave thickens like fog.",
		"choices": [
			{"label": "Let the options eat bullets", "outcome": {
				"rule_deltas": {"options_block": true}, "text": "Options erase enemy bullets"}},
			{"label": "Log the coordinates", "outcome": {"score": 300, "text": "+300 score"}},
		],
	},
	{
		"id": &"black_market", "title": "Black Market",
		"min_sector": 1, "max_sector": 2, "weight": 3,
		"body": "A pressure-sealed kiosk sells guns with the serials burned off. The clerk never asks your name.",
		"choices": [
			{"label": "Buy a hot barrel", "outcome": {
				"rule_deltas": {"damage_mult": 1.15}, "text": "Damage x1.15"}},
			{"label": "Buy a slim profile", "outcome": {
				"rule_deltas": {"hitbox_mult": 0.9}, "text": "Hitbox x0.9"}},
			{"label": "Sell the manifest", "outcome": {"scrap": 80, "text": "+80 scrap"}},
		],
	},
	{
		"id": &"warp_anomaly", "title": "Warp Anomaly",
		"min_sector": 0, "max_sector": 2, "weight": 1,
		"body": "Space folds at the edge of the lane. Your hull hums in a key it was never tuned for.",
		"choices": [
			{"label": "Ride the current", "outcome": {
				"rule_deltas": {"speed_bonus": 1}, "text": "+1 speed level"}},
			{"label": "Scan the fold", "outcome": {"score": 250, "text": "+250 score"}},
		],
	},
	{
		"id": &"repair_drone", "title": "Repair Drone",
		"min_sector": 0, "max_sector": 2, "weight": 3,
		"body": "A maintenance drone docks without asking. It patches your shields while humming a lullaby.",
		"choices": [
			{"label": "Accept the patch", "outcome": {
				"rule_deltas": {"shield_hits": 2}, "text": "+2 shield hits"}},
			{"label": "Scrap the drone", "outcome": {"scrap": 50, "text": "+50 scrap"}},
		],
	},
	{
		"id": &"orphaned_fleet", "title": "Orphaned Fleet",
		"min_sector": 0, "max_sector": 1, "weight": 2,
		"body": "Cadet pilots guard a broken carrier. They ask for an escort and offer a spare hull core.",
		"choices": [
			{"label": "Take the core", "outcome": {
				"rule_deltas": {"extra_lives": 1}, "text": "+1 life"}},
			{"label": "Escort them home", "outcome": {"score": 350, "text": "+350 score"}},
		],
	},
	{
		"id": &"dust_pirates", "title": "Dust Pirates",
		"min_sector": 0, "max_sector": 1, "weight": 2,
		"body": "Raiders block the lane with welded freighters. Their captain offers a toll or a fight.",
		"choices": [
			{"label": "Fight through", "outcome": {"score": 400, "text": "+400 score"}},
			{"label": "Pay the toll", "outcome": {
				"rule_deltas": {"bullet_speed_mult": 1.05}, "text": "Enemy bullets x1.05"}},
		],
	},
	{
		"id": &"abandoned_outpost", "title": "Abandoned Outpost",
		"min_sector": 0, "max_sector": 0, "weight": 1,
		"body": "A refuelling post sits dark and fully stocked. The logs end mid-sentence.",
		"choices": [
			{"label": "Prime the power bar", "outcome": {
				"rule_deltas": {"start_cursor": 1}, "text": "Cursor starts +1"}},
			{"label": "Empty the capsules", "outcome": {
				"rule_deltas": {"capsule_drop_bonus": 0.2}, "text": "+0.2 capsule drop chance"}},
		],
	},
	{
		"id": &"iron_tithe", "title": "Iron Tithe",
		"min_sector": 0, "max_sector": 2, "weight": 2,
		"body": "A shrine ship collects a tithe from every passing pilot. Refusal is answered with a targeting lock.",
		"choices": [
			{"label": "Pay in scrap", "outcome": {
				"rule_deltas": {"rank_rate": 1.1}, "text": "Rank x1.1"}},
			{"label": "Pay in favours", "outcome": {"scrap": 120, "text": "+120 scrap"}},
		],
	},
	{
		"id": &"nebula_choir", "title": "Nebula Choir",
		"min_sector": 1, "max_sector": 2, "weight": 1,
		"body": "Gas giants sing in a chord that stretches every kill window. The choir asks for an audience.",
		"choices": [
			{"label": "Tune the chain window", "outcome": {
				"rule_deltas": {"chain_window": 0.2}, "text": "+0.2s chain window"}},
			{"label": "Sell the recording", "outcome": {
				"rule_deltas": {"score_mult": 1.1}, "text": "Score x1.1"}},
		],
	},
	{
		"id": &"final_beacon", "title": "Final Beacon",
		"min_sector": 2, "max_sector": 2, "weight": 3,
		"body": "The last beacon before the core burns white-hot. A voice promises one wish if you survive.",
		"choices": [
			{"label": "Wish for glory", "outcome": {"score": 800, "text": "+800 score"}},
			{"label": "Wish for one more hull", "outcome": {
				"rule_deltas": {"extra_lives": 1}, "text": "+1 life"}},
		],
	},
]


## All shipped events, freshly built so callers may mutate their copies.
static func all() -> Array[RunEvent]:
	var out: Array[RunEvent] = []
	for row in EVENT_TABLE:
		out.append(_from_row(row))
	return out


## Weighted pick for one sector. Returns null when every eligible event is
## already in seen_ids (or no event fits the sector window). The same
## seed/sector/seen inputs always pick the same event.
static func pick(seed: int, sector: int, seen_ids: Array) -> RunEvent:
	var pool: Array[RunEvent] = []
	var weights: Array[float] = []
	for event in all():
		if not event.in_sector(sector):
			continue
		if seen_ids.has(event.id):
			continue
		if event.weight <= 0:
			continue
		pool.append(event)
		weights.append(float(event.weight))
	if pool.is_empty():
		return null
	var rng := SeededRng.new(SeededRng.derive(seed, "%s:%d" % [RNG_SALT, sector]))
	return rng.weighted_pick(pool, weights) as RunEvent


## Normalises the chosen outcome: clamps choice_index and reward values, drops
## unknown rule keys into `ignored`, and coerces known keys to the type in
## RuleSet.DEFAULTS so callers can apply them exactly like an UpgradeDef.
static func resolve(event: RunEvent, choice_index: int) -> Dictionary:
	var result := _empty_outcome()
	if event == null or event.choices.is_empty():
		return result
	var idx := clampi(choice_index, 0, event.choices.size() - 1)
	var choice: Dictionary = event.choices[idx]
	var outcome: Dictionary = choice.get("outcome", {})
	var rule_deltas: Dictionary = {}
	var ignored: Array[String] = []
	var source: Dictionary = outcome.get("rule_deltas", {})
	for key_any in source.keys():
		var key := String(key_any)
		if not RuleSet.DEFAULTS.has(key):
			ignored.append(key)
			continue
		rule_deltas[key] = _coerce_delta(key, source[key_any])
	result["choice_index"] = idx
	result["label"] = String(choice.get("label", ""))
	result["text"] = String(outcome.get("text", ""))
	result["rule_deltas"] = rule_deltas
	result["scrap"] = clampi(int(outcome.get("scrap", 0)), 0, MAX_SCRAP)
	result["lives"] = clampi(int(outcome.get("lives", 0)), -MAX_LIVES, MAX_LIVES)
	result["score"] = clampi(int(outcome.get("score", 0)), 0, MAX_SCORE)
	result["ignored"] = ignored
	return result


static func _empty_outcome() -> Dictionary:
	return {
		"choice_index": 0,
		"label": "",
		"text": "",
		"rule_deltas": {},
		"scrap": 0,
		"lives": 0,
		"score": 0,
		"ignored": [] as Array[String],
	}


static func _from_row(row: Dictionary) -> RunEvent:
	var event := RunEvent.new()
	event.id = StringName(String(row.get("id", "")))
	event.title = String(row.get("title", ""))
	event.body = String(row.get("body", ""))
	event.min_sector = int(row.get("min_sector", 0))
	event.max_sector = int(row.get("max_sector", RunState.TOTAL_SECTORS - 1))
	event.weight = int(row.get("weight", 1))
	var choices: Array[Dictionary] = []
	for choice_any in row.get("choices", []):
		choices.append((choice_any as Dictionary).duplicate(true))
	event.choices = choices
	return event


static func _coerce_delta(key: String, value: Variant) -> Variant:
	var reference: Variant = RuleSet.DEFAULTS[key]
	match typeof(reference):
		TYPE_BOOL:
			return bool(value)
		TYPE_STRING:
			return String(value)
		TYPE_FLOAT:
			return clampf(float(value), -MAX_RULE_DELTA, MAX_RULE_DELTA)
		_:
			return clampi(int(value), -MAX_INT_DELTA, MAX_INT_DELTA)
