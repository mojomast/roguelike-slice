class_name RunArcade
extends RefCounted
## Glue for one run's continue, extend, bonus-stage and side-objective rules.
##
## The four modules stay pure: this type only remembers the run, draws the
## objective set from the run seed, and turns their results into the numbers
## RunController applies. A boss escape is never a continue. Time is the clock
## the caller advances, so headless tests stay deterministic.

const OBJECTIVE_COUNT := 2
const BONUS_MEDALS := 8
## Rush tally per medal. The live chain still scores through the pickup field;
## this is the extra payout unit BonusStageRules multiplies.
const MEDAL_RUSH_VALUE := 1

const LABELS := {
	"kills": "Down 25 hostiles",
	"medals": "Collect 5 medals",
	"clean": "15 kills, no hit",
	"boss": "Boss down in 90s",
}

var continues := ContinueRules.new()
var extend_rules := ExtendRules.new()
var bonus := BonusStageRules.new()
var objectives := SideObjectives.new()

var clock_s := 0.0
var sector_hits := 0
var sector_medals := 0
var continue_open := false
var bonus_open := false
var resume_endless := false
var bonus_start_s := 0.0
var rush_collected := 0
var objective_log: Array[String] = []
var objective_reward_total := 0
var bonus_paid := 0


func begin_run() -> void:
	continues.reset_run()
	extend_rules.configure()
	bonus.reset_run()
	objectives = SideObjectives.new()
	clock_s = 0.0
	sector_hits = 0
	sector_medals = 0
	continue_open = false
	bonus_open = false
	resume_endless = false
	bonus_start_s = 0.0
	rush_collected = 0
	objective_log.clear()
	objective_reward_total = 0
	bonus_paid = 0


func advance_clock(dt: float) -> void:
	clock_s += maxf(0.0, dt)


## Replaces the sector's objectives. Same seed and sector always draw the same pair.
func draw_for_sector(run_seed: int, sector: int) -> void:
	sector_hits = 0
	sector_medals = 0
	var rng := RandomNumberGenerator.new()
	rng.seed = SeededRng.derive(run_seed, "objectives:%d" % sector)
	objectives.draw(rng, objective_pool(), OBJECTIVE_COUNT)


func note_kill() -> void:
	objectives.on_event("kills", 1, clock_s)
	objectives.on_event("clean", 1, clock_s)


func note_hit() -> void:
	sector_hits += 1
	objectives.on_hit_taken()


func note_medal(count_sector: bool, rush: bool) -> void:
	if count_sector:
		sector_medals += 1
		objectives.on_event("medals", 1, clock_s)
	if rush and bonus.collect(MEDAL_RUSH_VALUE):
		rush_collected += 1


func note_boss(sector_time: float) -> void:
	objectives.on_event("boss", 1, sector_time)


func note_time(sector_time: float) -> void:
	objectives.on_event("tick", 0, sector_time)


## Lives ExtendRules wants added for this cumulative score.
func on_score(total: int, lives: int) -> int:
	return extend_rules.on_score(total, lives)


## A life-loss can offer a continue. A boss escape cannot: fleeing the final
## boss is a loss, and an earlier escape is a clear, not a game over.
func death_can_continue(lives: int, boss_fled: bool) -> bool:
	if boss_fled or lives > 0:
		return false
	return continues.continues_used() < ContinueRules.MAX_CONTINUES


func open_continue(score: int, endless: bool) -> void:
	continues.on_game_over(clock_s, score)
	continue_open = true
	resume_endless = endless


func accept_continue() -> Dictionary:
	var result := continues.accept(clock_s)
	if bool(result.get("ok", false)):
		continue_open = false
	return result


## Closes the offer without spending a continue.
func decline_continue() -> void:
	continue_open = false
	continues.accept(clock_s + ContinueRules.COUNTDOWN_S)


func seconds_left() -> int:
	return continues.seconds_left(clock_s)


func continue_expired() -> bool:
	return continue_open and continues.expired(clock_s)


func sector_stats() -> Dictionary:
	return {"hits_taken": sector_hits, "medals": sector_medals}


## Humans only, and only after the sector actually simulated a tick, so a
## scripted clear still follows the draft path.
func should_offer_bonus(played_ticks: int, final_sector: bool, autoplay: bool) -> bool:
	if autoplay or final_sector or played_ticks < 1:
		return false
	return bonus.eligible(sector_stats())


func open_bonus() -> bool:
	bonus_start_s = clock_s
	rush_collected = 0
	var started := bonus.start(clock_s, BONUS_MEDALS)
	bonus_open = started
	return started


func bonus_seconds_left() -> int:
	if not bonus_open:
		return 0
	var remaining := BonusStageRules.DURATION_S - (clock_s - bonus_start_s)
	if remaining <= 0.0:
		return 0
	return clampi(ceili(remaining), 0, int(BonusStageRules.DURATION_S))


func bonus_finished() -> bool:
	return bonus_open and bonus.finished(clock_s)


## Ends the rush immediately. The caller owns the clock, so cashing out is just
## "the duration has elapsed".
func cash_out_bonus() -> int:
	if not bonus_open:
		return 0
	bonus.finished(bonus_start_s + BonusStageRules.DURATION_S)
	var pay := bonus.payout()
	bonus_paid += pay
	bonus_open = false
	return pay


## Pays every objective completed since the last claim, once.
func claim_objectives() -> int:
	var fresh: Array = objectives.completed()
	var paid := objectives.claim_rewards()
	for row: Variant in fresh:
		if not row is Dictionary:
			continue
		var item := row as Dictionary
		var id := String(item.get("id", ""))
		objective_log.append("%s +%d" % [label_for(id), int(item.get("reward", 0))])
	objective_reward_total += paid
	return paid


func objective_lines() -> PackedStringArray:
	var lines := PackedStringArray()
	var snapshot := objectives.to_dict()
	var rows: Array = snapshot.get("objectives", [])
	for row: Variant in rows:
		if not row is Dictionary:
			continue
		var item := row as Dictionary
		var id := String(item.get("id", ""))
		var progress := int(float(item.get("progress", 0.0)))
		var target := int(float(item.get("target", 0.0)))
		var reward := int(item.get("reward", 0))
		var status := String(item.get("status", SideObjectives.STATUS_ACTIVE))
		lines.append("%s  %d/%d  +%d  %s" % [label_for(id), progress, target, reward, status])
	return lines


func extend_hint() -> String:
	var at := extend_rules.next_threshold()
	if at < 0:
		return "Extends spent"
	return "Next extend  %d" % at


func stamp(stats: Dictionary) -> void:
	stats["continues_used"] = continues.continues_used()
	stats["extends"] = extend_rules.awarded()
	stats["bonus_payout"] = bonus_paid
	stats["objective_reward"] = objective_reward_total
	stats["unranked"] = continues.disqualifies_leaderboard()
	if not objective_log.is_empty():
		var packed := PackedStringArray()
		for line in objective_log:
			packed.append(line)
		stats["objectives"] = ", ".join(packed)


func label_for(id: String) -> String:
	return String(LABELS.get(id, id))


static func objective_pool() -> Array:
	return [
		{"id": "kills", "kind": SideObjectives.KIND_COUNT, "target": 25.0, "reward": 500},
		{"id": "medals", "kind": SideObjectives.KIND_COUNT, "target": 5.0, "reward": 800},
		{"id": "clean", "kind": SideObjectives.KIND_NO_HIT, "target": 15.0, "reward": 1200},
		{"id": "boss", "kind": SideObjectives.KIND_TIMER, "target": 90.0, "reward": 1500},
	]


static func bonus_medal_positions() -> Array[Vector2]:
	var out: Array[Vector2] = []
	for i in BONUS_MEDALS:
		var col := i % 4
		var row := int(float(i) / 4.0)
		out.append(Vector2(360.0 + float(col) * 160.0, 200.0 + float(row) * 280.0))
	return out
