class_name StageDossier
extends RefCounted
## One stage-select card, built from the level, stage, boss and spawn data.
## Names and facts come from those resources. The finale is real data inside
## and "???" once presented.

const PREVIEW_DIR := "res://assets/ui/stage_select"
const LOCK_LINE := "Clear all 4 regions to unlock"
const UNKNOWN := "???"
const THREAT_LABELS: Array[String] = ["", "SCOUT", "GUARDED", "HOSTILE", "SEVERE", "EXTREME"]
const NOTABLE_LIMIT := 5

var stage_number := 1
var level_id: StringName = &""
var selectable := true
var region_name := ""
var flavor := ""
var threat_pips := 1
var threat_label := ""
var hazards := ""
var boss_name := ""
var boss_intel := ""
var enemy_names: PackedStringArray = PackedStringArray()
var enemies_line := ""
var accent := Color(0.45, 1.0, 1.0)
var preview_path := ""


static func roster() -> Array[StageDossier]:
	var out: Array[StageDossier] = []
	var levels := LevelLibrary.all()
	for i in levels.size():
		var finale := i == levels.size() - 1
		out.append(_from_level(levels[i], i + 1, not finale and i < StageCampaign.PLAYABLE))
	return out


static func for_number(number: int) -> StageDossier:
	var all := roster()
	if all.is_empty():
		return StageDossier.new()
	return all[clampi(number, 1, all.size()) - 1]


func presented() -> Dictionary:
	if selectable:
		return {
			"region": "%02d   %s" % [stage_number, region_name],
			"flavor": flavor,
			"threat": "%s   %s" % [_pips(), threat_label],
			"hazards": "HAZARDS   " + hazards,
			"boss": "BOSS   " + boss_name + "\n" + boss_intel,
			"enemies": "HOSTILES   " + enemies_line,
			"launch": "LAUNCH",
		}
	return {
		"region": "%02d   %s" % [stage_number, UNKNOWN],
		"flavor": LOCK_LINE,
		"threat": "LOCKED",
		"hazards": "HAZARDS   " + UNKNOWN,
		"boss": "BOSS   " + UNKNOWN + "\n" + UNKNOWN,
		"enemies": "HOSTILES   " + UNKNOWN,
		"launch": "LOCKED",
	}


func _pips() -> String:
	var marks := ""
	for i in 5:
		marks += "◆" if i < threat_pips else "◇"
	return marks


static func _from_level(level: LevelDef, number: int, can_pick: bool) -> StageDossier:
	var card := StageDossier.new()
	card.stage_number = number
	card.level_id = level.id
	card.selectable = can_pick
	card.region_name = level.display_name if level.display_name != "" else String(level.id)
	card.preview_path = "%s/%s.jpg" % [PREVIEW_DIR, String(level.id)]
	card.threat_pips = clampi(level.order, 1, 5)
	card.threat_label = THREAT_LABELS[card.threat_pips]
	if level.palette != null:
		card.accent = level.palette.player
	var stage := level.stage
	var spawned := _spawned_defs(level)
	card.flavor = _flavor(level, stage)
	card.hazards = _hazards(stage, spawned)
	if stage != null and stage.boss != null:
		card.boss_name = stage.boss.display_name if stage.boss.display_name != "" else String(stage.boss.id)
		card.boss_intel = _boss_intel(stage.boss)
	var notable := _notable(spawned, NOTABLE_LIMIT)
	for enemy in notable:
		var label := _enemy_name(enemy)
		if not card.enemy_names.has(label):
			card.enemy_names.append(label)
	card.enemies_line = ", ".join(card.enemy_names)
	var extra := spawned.size() - card.enemy_names.size()
	if extra > 0:
		card.enemies_line += "   +%d" % extra
	return card


static func _flavor(level: LevelDef, stage: StageDef) -> String:
	var bits: PackedStringArray = []
	if level.music != null and level.music.display_name != "":
		bits.append("%s · %d bpm" % [level.music.display_name, int(round(level.music.bpm))])
	if level.track != null and not level.track.segments.is_empty():
		var first := level.track.segments[0]
		var last := level.track.segments[level.track.segments.size() - 1]
		var from_name := first.display_name if first.display_name != "" else String(first.id)
		var to_name := last.display_name if last.display_name != "" else String(last.id)
		bits.append("%d stretches, %s to %s" % [level.track.segments.size(), from_name, to_name])
		var biomes := _biomes(level)
		if not biomes.is_empty():
			bits.append(", ".join(biomes))
	elif stage != null and stage.display_name != "":
		bits.append(stage.display_name)
	if bits.is_empty():
		bits.append(level.display_name)
	return _clip(" · ".join(bits), 180)


static func _biomes(level: LevelDef) -> PackedStringArray:
	var out: PackedStringArray = []
	if level.track == null:
		return out
	for seg in level.track.segments:
		if seg.biome != "" and not out.has(seg.biome):
			out.append(seg.biome)
	return out


static func _hazards(stage: StageDef, spawned: Array[EnemyDef]) -> String:
	var bits: PackedStringArray = []
	if stage != null:
		bits.append("Scroll %.0f · %.0fs clock" % [stage.scroll_speed, stage.duration])
		if stage.mid_boss != null:
			var mid := stage.mid_boss.display_name if stage.mid_boss.display_name != "" else String(stage.mid_boss.id)
			bits.append("Mid-boss %s at %.0fs" % [mid, stage.mid_boss_time])
	var shields: PackedStringArray = []
	var spawners: PackedStringArray = []
	var splitters: PackedStringArray = []
	for enemy in spawned:
		var label := _enemy_name(enemy)
		if enemy.front_shield_arc > 0.0 and not shields.has(label):
			shields.append(label)
		if enemy.spawn_id != &"" and not spawners.has(label):
			spawners.append(label)
		if (enemy.death_spawn != null or enemy.death_spawn_count > 0) and not splitters.has(label):
			splitters.append(label)
	if not shields.is_empty():
		bits.append("Front shield: " + ", ".join(shields))
	if not spawners.is_empty():
		bits.append("Spawner: " + ", ".join(spawners))
	if not splitters.is_empty():
		bits.append("Splits: " + ", ".join(splitters))
	if bits.is_empty():
		return "No special hazard logged"
	return _clip(". ".join(bits), 220)


static func _boss_intel(boss: BossDef) -> String:
	var phases: PackedStringArray = []
	var attacks: PackedStringArray = []
	var beams: PackedStringArray = []
	for phase in boss.phases:
		if phase == null:
			continue
		var pname := phase.display_name if phase.display_name != "" else "Phase"
		if phase.starts_below < 0.99:
			pname += " ≤%d%%" % int(round(phase.starts_below * 100.0))
		phases.append(pname)
		for pattern in phase.patterns:
			var phrase := _pattern_phrase(pattern)
			if phrase != "" and not attacks.has(phrase):
				attacks.append(phrase)
		if phase.beam_interval > 0.0:
			if phase.beam_count > 1:
				beams.append("%s x%d" % [phase.display_name, phase.beam_count])
			else:
				beams.append(phase.display_name)
	var bits: PackedStringArray = []
	if not phases.is_empty():
		bits.append("Phases " + ", ".join(phases))
	if not attacks.is_empty():
		bits.append("Attacks " + ", ".join(attacks))
	if not beams.is_empty():
		bits.append("Beams " + ", ".join(beams))
	bits.append(_weak_line(boss))
	return _clip(". ".join(bits), 280)


static func _weak_line(boss: BossDef) -> String:
	var exposing: PackedStringArray = []
	for part in boss.parts:
		if part != null and part.exposes_core:
			exposing.append(_pretty(String(part.id)))
	if not exposing.is_empty():
		return "Weak point: break " + ", ".join(exposing) + " to open the core"
	if boss.core_damage_mult > 1.01:
		return "Weak point: core takes x%.1f" % boss.core_damage_mult
	if boss.hull_circles.size() > 0:
		return "Weak point: the core behind an armored hull"
	return "Weak point: the core"


static func _pattern_phrase(pattern: PatternDef) -> String:
	if pattern == null:
		return ""
	var raw := String(pattern.id).trim_prefix("boss_").replace("_", " ").strip_edges()
	if raw == "":
		var shapes: PackedStringArray = ["shot", "fan", "ring", "spread", "wall", "arms", "generated"]
		raw = shapes[clampi(int(pattern.shape), 0, shapes.size() - 1)]
	if pattern.aimed:
		raw = "aimed " + raw
	if not is_zero_approx(pattern.spin_deg):
		raw += " spiral"
	return raw


static func _spawned_defs(level: LevelDef) -> Array[EnemyDef]:
	var out: Array[EnemyDef] = []
	var seen := {}
	if level.stage != null:
		_take_waves(level.stage.waves, out, seen)
	if level.track != null:
		for seg in level.track.segments:
			_take_waves(seg.waves, out, seen)
	return out


static func _take_waves(waves: Array[WaveDef], out: Array[EnemyDef], seen: Dictionary) -> void:
	for wave in waves:
		if wave == null or wave.enemy == null:
			continue
		if seen.has(wave.enemy.id):
			continue
		seen[wave.enemy.id] = true
		out.append(wave.enemy)


static func _notable(spawned: Array[EnemyDef], limit: int) -> Array[EnemyDef]:
	var ranked: Array[EnemyDef] = []
	for enemy in spawned:
		ranked.append(enemy)
	ranked.sort_custom(func(a: EnemyDef, b: EnemyDef) -> bool:
		var sa := _notability(a)
		var sb := _notability(b)
		if sa == sb:
			return _enemy_name(a) < _enemy_name(b)
		return sa > sb)
	var out: Array[EnemyDef] = []
	for i in mini(limit, ranked.size()):
		out.append(ranked[i])
	return out


static func _notability(enemy: EnemyDef) -> int:
	var score := int(round(enemy.hp))
	if enemy.front_shield_arc > 0.0:
		score += 40
	if enemy.spawn_id != &"":
		score += 30
	if enemy.death_spawn != null or enemy.death_spawn_count > 0:
		score += 24
	if enemy.behavior_id != &"":
		score += 16
	score += mini(enemy.patterns.size(), 4) * 4
	return score


static func _enemy_name(enemy: EnemyDef) -> String:
	if enemy.display_name != "":
		return enemy.display_name
	return _pretty(String(enemy.id))


static func _pretty(id: String) -> String:
	return id.replace("_", " ").strip_edges()


static func _clip(text: String, max_chars: int) -> String:
	var clean := text.strip_edges()
	if clean.length() <= max_chars:
		return clean
	var cut := clean.substr(0, max_chars)
	var space := cut.rfind(" ")
	if space > max_chars / 2:
		cut = cut.substr(0, space)
	return cut
