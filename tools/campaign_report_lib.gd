class_name CampaignReportLib
extends RefCounted
## Pure helpers for tools/campaign_report.gd: CLI parsing, the seeded choice
## policy and turning recorded campaign events into Markdown tables.
##
## Nothing here touches the scene tree or loads game resources, so tests can
## drive every table with synthetic events. The tool records one dictionary per
## event; the schema is:
##   {"kind": "sector_start", "campaign": int, "sector": int, "scrap": int, "lives": int}
##   {"kind": "sector_end", "campaign": int, "sector": int, "cleared": bool,
##    "ticks": int, "lives_lost": int, "earned": int, "scrap": int}
##   {"kind": "shop_entry", "campaign": int, "sector": int, "scrap": int}
##   {"kind": "offer", "campaign": int, "sector": int, "source": String, "ids": Array}
##   {"kind": "pick", "campaign": int, "sector": int, "source": String, "id": String}
##   {"kind": "buy", "campaign": int, "sector": int, "id": String, "cost": int}
##   {"kind": "campaign", "campaign": int, "won": bool, "sectors_reached": int}

const DEFAULT_POLICY := "random"
const DEFAULT_SEEDS := "0-2"
const DEFAULT_SECTORS := "1-5"
const TOTAL_SECTORS := 5

const POLICY_RANDOM := "random"
const POLICY_FIRST := "first"
const POLICY_GREEDY_COST := "greedy_cost"
const POLICIES: Array[String] = [POLICY_RANDOM, POLICY_FIRST, POLICY_GREEDY_COST]
## Salt for the policy RNG. The policy stream must be independent of the game
## RNG so rerunning one seed reproduces the same choices.
const POLICY_RNG_SALT := 97531
const POLICY_RNG_MODULUS := 2147483647

const KIND_SECTOR_START := "sector_start"
const KIND_SECTOR_END := "sector_end"
const KIND_SHOP_ENTRY := "shop_entry"
const KIND_OFFER := "offer"
const KIND_PICK := "pick"
const KIND_BUY := "buy"
const KIND_CAMPAIGN := "campaign"

const SOURCE_DRAFT := "draft"
const SOURCE_SHOP := "shop"
const SOURCE_BOON := "boon"
const SOURCE_ROUTE := "route"

const TICKS_PER_SECOND := 60.0


static func parse_args(args: PackedStringArray) -> Dictionary:
	var seeds_raw := DEFAULT_SEEDS
	var sectors_raw := DEFAULT_SECTORS
	var policy := DEFAULT_POLICY
	for arg in args:
		if arg.begins_with("--seeds="):
			seeds_raw = arg.trim_prefix("--seeds=")
		elif arg.begins_with("--sectors="):
			sectors_raw = arg.trim_prefix("--sectors=")
		elif arg.begins_with("--policy="):
			policy = arg.trim_prefix("--policy=").strip_edges()
		else:
			return _args_error("unknown argument: %s" % arg)
	var seeds_result := parse_seeds(seeds_raw)
	var seeds_error := String(seeds_result.get("error", ""))
	if not seeds_error.is_empty():
		return _args_error(seeds_error)
	var sectors_result := parse_sectors(sectors_raw)
	var sectors_error := String(sectors_result.get("error", ""))
	if not sectors_error.is_empty():
		return _args_error(sectors_error)
	if not POLICIES.has(policy):
		return _args_error("unknown policy: %s" % policy)
	var seeds: Array[int] = []
	for value in seeds_result.get("seeds", []):
		seeds.append(int(value))
	return {
		"seeds": seeds,
		"policy": policy,
		"sector_start": int(sectors_result.get("start", 1)),
		"sector_end": int(sectors_result.get("end", TOTAL_SECTORS)),
		"error": "",
	}


static func _args_error(message: String) -> Dictionary:
	return {
		"seeds": [] as Array[int],
		"policy": DEFAULT_POLICY,
		"sector_start": 1,
		"sector_end": TOTAL_SECTORS,
		"error": message,
	}


## Accepts one seed, a comma list or an inclusive a-b range.
static func parse_seeds(raw: String) -> Dictionary:
	var value := raw.strip_edges()
	if value.is_empty():
		return {"seeds": [] as Array[int], "error": "missing --seeds"}
	if value.contains(","):
		return _parse_seed_list(value)
	if value.contains("-"):
		return _parse_seed_range(value)
	if not _is_seed(value):
		return {"seeds": [] as Array[int], "error": "invalid seed: %s" % raw}
	return {"seeds": [value.to_int()] as Array[int], "error": ""}


static func _parse_seed_range(value: String) -> Dictionary:
	var bounds := value.split("-")
	if bounds.size() != 2:
		return {"seeds": [] as Array[int], "error": "invalid seed range: %s" % value}
	var first := bounds[0].strip_edges()
	var last := bounds[1].strip_edges()
	if not _is_seed(first) or not _is_seed(last):
		return {"seeds": [] as Array[int], "error": "invalid seed range: %s" % value}
	var start := first.to_int()
	var finish := last.to_int()
	if finish < start:
		return {"seeds": [] as Array[int], "error": "seed range is descending: %s" % value}
	var seeds: Array[int] = []
	for seed_value in range(start, finish + 1):
		seeds.append(seed_value)
	return {"seeds": seeds, "error": ""}


static func _parse_seed_list(value: String) -> Dictionary:
	var seeds: Array[int] = []
	for part in value.split(","):
		var token := part.strip_edges()
		if not _is_seed(token):
			return {"seeds": [] as Array[int], "error": "invalid seed list: %s" % value}
		seeds.append(token.to_int())
	return {"seeds": seeds, "error": ""}


static func _is_seed(value: String) -> bool:
	return value.is_valid_int() and value.to_int() >= 0


## Sectors are 1-based and the tool always starts at sector 1 so the campaign
## chain (draft, shop, scrap) is the same one a fresh run plays.
static func parse_sectors(raw: String) -> Dictionary:
	var value := raw.strip_edges()
	if value.is_empty():
		return {"start": 0, "end": 0, "error": "missing --sectors"}
	var bounds := value.split("-")
	var start := 0
	var finish := 0
	if bounds.size() == 1:
		var single := bounds[0].strip_edges()
		if not single.is_valid_int():
			return {"start": 0, "end": 0, "error": "invalid sectors: %s" % value}
		start = single.to_int()
		finish = start
	elif bounds.size() == 2:
		var first := bounds[0].strip_edges()
		var last := bounds[1].strip_edges()
		if not first.is_valid_int() or not last.is_valid_int():
			return {"start": 0, "end": 0, "error": "invalid sectors: %s" % value}
		start = first.to_int()
		finish = last.to_int()
	else:
		return {"start": 0, "end": 0, "error": "invalid sectors: %s" % value}
	if start != 1:
		return {"start": 0, "end": 0, "error": "sectors must start at 1: %s" % value}
	if finish < start or finish > TOTAL_SECTORS:
		return {"start": 0, "end": 0, "error": "sectors must be within 1-%d: %s" % [TOTAL_SECTORS, value]}
	return {"start": start, "end": finish, "error": ""}


## Deterministic policy RNG seed for one run seed. Independent of the game RNG.
static func policy_seed(run_seed: int) -> int:
	return int(posmod(run_seed * 2654435761 + POLICY_RNG_SALT, POLICY_RNG_MODULUS))


static func make_policy_rng(run_seed: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = policy_seed(run_seed)
	return rng


## Chooses one candidate index. `candidates` entries are either numbers or
## dictionaries with a numeric `score`; the chosen entry is never mutated.
static func policy_choice(policy: String, rng: RandomNumberGenerator, candidates: Array) -> int:
	var count := candidates.size()
	if count <= 0:
		return -1
	if policy == POLICY_FIRST:
		return 0
	if policy == POLICY_GREEDY_COST:
		var best := 0
		var best_score := _candidate_score(candidates[0])
		for i in range(1, count):
			var score := _candidate_score(candidates[i])
			if score > best_score:
				best_score = score
				best = i
		return best
	return rng.randi_range(0, count - 1)


static func _candidate_score(candidate: Variant) -> float:
	if candidate is Dictionary:
		var entry: Dictionary = candidate
		return float(entry.get("score", 0.0))
	return float(candidate)


## Per-sector reached/cleared/clear-rate, mean length and mean lives lost.
static func sector_table(events: Array) -> Array[Dictionary]:
	var totals: Dictionary = {}
	var sectors_seen: Array[int] = []
	for event_value in events:
		var event: Dictionary = event_value
		if String(event.get("kind", "")) != KIND_SECTOR_END:
			continue
		var sector := int(event.get("sector", 0))
		if sector <= 0:
			continue
		if not totals.has(sector):
			totals[sector] = {"attempts": 0, "cleared": 0, "ticks": 0, "lives_lost": 0}
			sectors_seen.append(sector)
		var entry: Dictionary = totals[sector]
		entry["attempts"] = int(entry.get("attempts", 0)) + 1
		if bool(event.get("cleared", false)):
			entry["cleared"] = int(entry.get("cleared", 0)) + 1
		entry["ticks"] = int(entry.get("ticks", 0)) + int(event.get("ticks", 0))
		entry["lives_lost"] = int(entry.get("lives_lost", 0)) + int(event.get("lives_lost", 0))
	sectors_seen.sort()
	var rows: Array[Dictionary] = []
	for sector in sectors_seen:
		var entry: Dictionary = totals[sector]
		var attempts := int(entry.get("attempts", 0))
		var cleared := int(entry.get("cleared", 0))
		rows.append({
			"sector": sector,
			"attempts": attempts,
			"cleared": cleared,
			"clear_rate": float(cleared) / float(attempts) if attempts > 0 else 0.0,
			"mean_seconds": (float(int(entry.get("ticks", 0))) / TICKS_PER_SECOND) / float(attempts) if attempts > 0 else 0.0,
			"mean_lives_lost": float(int(entry.get("lives_lost", 0))) / float(attempts) if attempts > 0 else 0.0,
		})
	return rows


## Campaigns played/won and the overall win rate.
static func campaign_summary(events: Array) -> Dictionary:
	var outcomes: Dictionary = {}
	for event_value in events:
		var event: Dictionary = event_value
		if String(event.get("kind", "")) != KIND_CAMPAIGN:
			continue
		var key := str(event.get("campaign", 0))
		if not outcomes.has(key):
			outcomes[key] = bool(event.get("won", false))
	var played := outcomes.size()
	var wins := 0
	for key in outcomes:
		if bool(outcomes[key]):
			wins += 1
	return {
		"campaigns": played,
		"wins": wins,
		"win_rate": float(wins) / float(played) if played > 0 else 0.0,
	}


## Per-sector shop economy: mean scrap earned, spent, and unspent at shop entry.
## Earned comes from each sector_end; spend is grouped by the sector its shop
## belongs to; shop_entry samples the wallet before the first purchase.
static func economy_table(events: Array) -> Array[Dictionary]:
	var totals: Dictionary = {}
	var sectors_seen: Array[int] = []
	for event_value in events:
		var event: Dictionary = event_value
		var kind := String(event.get("kind", ""))
		var sector := int(event.get("sector", 0))
		if sector <= 0:
			continue
		if kind == KIND_SECTOR_END or kind == KIND_SHOP_ENTRY or kind == KIND_BUY:
			if not totals.has(sector):
				totals[sector] = {
					"attempts": 0, "earned": 0, "spent": 0,
					"shop_entries": 0, "unspent": 0,
				}
				sectors_seen.append(sector)
			var entry: Dictionary = totals[sector]
			if kind == KIND_SECTOR_END:
				entry["attempts"] = int(entry.get("attempts", 0)) + 1
				entry["earned"] = int(entry.get("earned", 0)) + int(event.get("earned", 0))
			elif kind == KIND_SHOP_ENTRY:
				entry["shop_entries"] = int(entry.get("shop_entries", 0)) + 1
				entry["unspent"] = int(entry.get("unspent", 0)) + int(event.get("scrap", 0))
			elif kind == KIND_BUY:
				entry["spent"] = int(entry.get("spent", 0)) + int(event.get("cost", 0))
	sectors_seen.sort()
	var rows: Array[Dictionary] = []
	for sector in sectors_seen:
		var entry: Dictionary = totals[sector]
		var attempts := int(entry.get("attempts", 0))
		var entries := int(entry.get("shop_entries", 0))
		rows.append({
			"sector": sector,
			"attempts": attempts,
			"mean_earned": float(int(entry.get("earned", 0))) / float(attempts) if attempts > 0 else 0.0,
			"mean_spent": float(int(entry.get("spent", 0))) / float(attempts) if attempts > 0 else 0.0,
			"mean_unspent": float(int(entry.get("unspent", 0))) / float(entries) if entries > 0 else 0.0,
		})
	return rows


## Per-id offer/pick counts, pick rate, and the win rate of campaigns that
## picked the id compared with every campaign's overall win rate.
static func pick_table(events: Array) -> Array[Dictionary]:
	var offered: Dictionary = {}
	var picked: Dictionary = {}
	var campaigns_picked: Dictionary = {}
	var campaign_won: Dictionary = {}
	var campaigns_played := 0
	for event_value in events:
		var event: Dictionary = event_value
		var kind := String(event.get("kind", ""))
		if kind == KIND_CAMPAIGN:
			var campaign_key := str(event.get("campaign", 0))
			if not campaign_won.has(campaign_key):
				campaign_won[campaign_key] = bool(event.get("won", false))
				campaigns_played += 1
		elif kind == KIND_OFFER:
			var ids: Array = event.get("ids", [])
			for id_value in ids:
				var id := String(id_value)
				if id.is_empty():
					continue
				offered[id] = int(offered.get(id, 0)) + 1
		elif kind == KIND_PICK:
			var id := String(event.get("id", ""))
			if id.is_empty():
				continue
			picked[id] = int(picked.get(id, 0)) + 1
			var campaign_key := str(event.get("campaign", 0))
			var seen: Dictionary = campaigns_picked.get(id, {})
			seen[campaign_key] = true
			campaigns_picked[id] = seen
	var overall_wins := 0
	for key in campaign_won:
		if bool(campaign_won[key]):
			overall_wins += 1
	var overall_win_rate := float(overall_wins) / float(campaigns_played) if campaigns_played > 0 else 0.0
	var ids: Array[String] = []
	for id_value in offered.keys():
		ids.append(String(id_value))
	for id_value in picked.keys():
		var id := String(id_value)
		if not ids.has(id):
			ids.append(id)
	var rows: Array[Dictionary] = []
	for id in ids:
		var count_offered := int(offered.get(id, 0))
		var count_picked := int(picked.get(id, 0))
		var seen: Dictionary = campaigns_picked.get(id, {})
		var campaigns_with_id := seen.size()
		var wins_with_id := 0
		for campaign_key in seen:
			if bool(campaign_won.get(campaign_key, false)):
				wins_with_id += 1
		rows.append({
			"id": id,
			"offered": count_offered,
			"picked": count_picked,
			"pick_rate": float(count_picked) / float(count_offered) if count_offered > 0 else 0.0,
			"campaigns_picked": campaigns_with_id,
			"campaigns_won_when_picked": wins_with_id,
			"win_rate_when_picked": float(wins_with_id) / float(campaigns_with_id) if campaigns_with_id > 0 else 0.0,
			"overall_win_rate": overall_win_rate,
		})
	rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if int(a["offered"]) != int(b["offered"]):
			return int(a["offered"]) > int(b["offered"])
		if int(a["picked"]) != int(b["picked"]):
			return int(a["picked"]) > int(b["picked"])
		return String(a["id"]) < String(b["id"]))
	return rows


## Renders the whole report. `meta` carries seeds, policy and sector range so
## the header says exactly what was measured.
static func format_report(events: Array, meta: Dictionary) -> String:
	var lines := PackedStringArray()
	var seeds: Array = meta.get("seeds", [])
	var policy := String(meta.get("policy", DEFAULT_POLICY))
	var sector_start := int(meta.get("sector_start", 1))
	var sector_end := int(meta.get("sector_end", TOTAL_SECTORS))
	var summary := campaign_summary(events)
	lines.append("# Campaign report")
	lines.append("")
	lines.append("Policy: `%s` · Seeds: %s · Sectors: %d-%d" % [
		policy, _format_seeds(seeds), sector_start, sector_end,
	])
	lines.append("")
	lines.append("Campaigns: %d played, %d won (%.2f%%)" % [
		int(summary.get("campaigns", 0)),
		int(summary.get("wins", 0)),
		float(summary.get("win_rate", 0.0)) * 100.0,
	])
	lines.append("")
	lines.append("## Sectors")
	lines.append("")
	var sectors := sector_table(events)
	if sectors.is_empty():
		lines.append("(no sector data)")
	else:
		lines.append("| Sector | Attempts | Cleared | Clear rate | Mean length (s) | Mean lives lost |")
		lines.append("|---:|---:|---:|---:|---:|---:|")
		for row_value in sectors:
			var row: Dictionary = row_value
			lines.append("| %d | %d | %d | %.2f%% | %.2f | %.2f |" % [
				int(row.get("sector", 0)),
				int(row.get("attempts", 0)),
				int(row.get("cleared", 0)),
				float(row.get("clear_rate", 0.0)) * 100.0,
				float(row.get("mean_seconds", 0.0)),
				float(row.get("mean_lives_lost", 0.0)),
			])
	lines.append("")
	lines.append("## Shop economy")
	lines.append("")
	var economy := economy_table(events)
	if economy.is_empty():
		lines.append("(no economy data)")
	else:
		lines.append("| Sector | Attempts | Mean scrap earned | Mean scrap spent | Mean unspent at shop entry |")
		lines.append("|---:|---:|---:|---:|---:|")
		for row_value in economy:
			var row: Dictionary = row_value
			lines.append("| %d | %d | %.2f | %.2f | %.2f |" % [
				int(row.get("sector", 0)),
				int(row.get("attempts", 0)),
				float(row.get("mean_earned", 0.0)),
				float(row.get("mean_spent", 0.0)),
				float(row.get("mean_unspent", 0.0)),
			])
	lines.append("")
	lines.append("## Pick table")
	lines.append("")
	var picks := pick_table(events)
	if picks.is_empty():
		lines.append("(no offers or picks)")
	else:
		lines.append("| Id | Offered | Picked | Pick rate | Win rate when picked | Overall win rate |")
		lines.append("|---|---:|---:|---:|---:|---:|")
		for row_value in picks:
			var row: Dictionary = row_value
			lines.append("| %s | %d | %d | %.2f%% | %.2f%% | %.2f%% |" % [
				String(row.get("id", "")),
				int(row.get("offered", 0)),
				int(row.get("picked", 0)),
				float(row.get("pick_rate", 0.0)) * 100.0,
				float(row.get("win_rate_when_picked", 0.0)) * 100.0,
				float(row.get("overall_win_rate", 0.0)) * 100.0,
			])
	return "\n".join(lines)


static func _format_seeds(seeds: Array) -> String:
	if seeds.is_empty():
		return "(none)"
	if seeds.size() == 1:
		return str(int(seeds[0]))
	var parts := PackedStringArray()
	for value in seeds:
		parts.append(str(int(value)))
	return ",".join(parts)
