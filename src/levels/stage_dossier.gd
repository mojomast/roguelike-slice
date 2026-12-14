class_name StageDossier
extends RefCounted
## One stage-select card. Names, briefings, and recon notes come from the
## level, track, boss, and spawn data. The finale keeps that data inside and
## presents only the redacted side.

const PREVIEW_DIR := "res://assets/ui/stage_select"
const LOCK_LINE := "Clear all 4 regions to unlock"
const UNKNOWN := "???"
const CLASSIFIED := "CLASSIFIED"
const THREAT_LABELS: Array[String] = ["", "SCOUT", "GUARDED", "HOSTILE", "SEVERE", "EXTREME"]

var stage_number := 1
var level_id: StringName = &""
var selectable := true
var region_name := ""
var tagline := ""
var briefing := ""
var flavor := ""
var threat_pips := 1
var threat_label := ""
var hazards := ""
var boss_name := ""
var boss_line := ""
var boss_intel := ""
var weak_point := ""
var boss_sprite := ""
var phases: PackedStringArray = PackedStringArray()
var enemy_names: PackedStringArray = PackedStringArray()
var enemies_line := ""
var recon: Array[StageNote] = []
var hazard_notes: Array[StageNote] = []
var art: SkinDef
var density := 0.0
var boss_rank := 0.0
var route_rank := 0.0
var density_label := ""
var boss_rank_label := ""
var route_label := ""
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
			"tagline": tagline,
			"briefing": briefing,
			"flavor": flavor,
			"threat": threat_label,
			"hazards": hazards,
			"boss": boss_name + "\n" + boss_line + "\n" + weak_point,
			"weak": weak_point,
			"enemies": enemies_line,
			"launch": "LAUNCH",
		}
	return {
		"region": "%02d   %s" % [stage_number, CLASSIFIED],
		"tagline": CLASSIFIED,
		"briefing": LOCK_LINE,
		"flavor": LOCK_LINE,
		"threat": "LOCKED",
		"hazards": "HAZARDS   " + UNKNOWN,
		"boss": "BOSS   " + UNKNOWN,
		"weak": UNKNOWN,
		"enemies": "HOSTILES   " + UNKNOWN,
		"launch": "LOCKED",
	}


static func _from_level(level: LevelDef, number: int, can_pick: bool) -> StageDossier:
	var card := StageDossier.new()
	card.stage_number = number
	card.level_id = level.id
	card.selectable = can_pick
	card.art = level.art
	card.region_name = level.display_name if level.display_name != "" else String(level.id)
	card.preview_path = "%s/%s.webp" % [PREVIEW_DIR, String(level.id)]
	card.threat_pips = clampi(level.order, 1, 5)
	card.threat_label = THREAT_LABELS[card.threat_pips]
	if level.palette != null:
		card.accent = level.palette.player
	var stage := level.stage
	var spawned := StageRecon.spawned(level)
	card.tagline = StageBriefing.tagline(String(level.id))
	card.briefing = StageBriefing.body(String(level.id))
	if card.briefing == "":
		card.briefing = _fallback_briefing(level, stage)
	card.flavor = card.briefing
	card.hazard_notes = StageRecon.hazards(level, stage, spawned)
	card.hazards = _hazard_line(card.hazard_notes)
	if stage != null and stage.boss != null:
		var boss := stage.boss
		card.boss_name = boss.display_name if boss.display_name != "" else String(boss.id)
		card.boss_sprite = boss.sprite_key
		card.phases = _phase_names(boss)
		card.boss_line = _boss_line(card.phases)
		card.weak_point = _weak_line(boss)
		card.boss_intel = card.boss_line + " " + card.weak_point
		card.boss_rank = clampf(boss.hp / 420.0, 0.15, 1.0)
		card.boss_rank_label = "HP %d" % int(round(boss.hp))
		card.route_rank = clampf(stage.duration / 180.0, 0.15, 1.0)
		card.route_label = "%.0fs route" % stage.duration
	card.recon = StageRecon.notes(level, spawned)
	for note in card.recon:
		if not card.enemy_names.has(note.title):
			card.enemy_names.append(note.title)
	card.enemies_line = ", ".join(card.enemy_names)
	card.density = clampf(float(spawned.size()) / 20.0, 0.12, 1.0)
	card.density_label = "%d types" % spawned.size()
	return card


static func _fallback_briefing(level: LevelDef, stage: StageDef) -> String:
	var where := level.display_name
	if stage != null and stage.boss != null and stage.boss.display_name != "":
		return "%s. %s holds the end of the route." % [where, stage.boss.display_name]
	return where


static func _hazard_line(notes: Array[StageNote]) -> String:
	var bits: PackedStringArray = []
	for note in notes:
		bits.append(note.title)
	if bits.is_empty():
		return "No special hazard logged"
	return "Hazards: " + ", ".join(bits)


static func _phase_names(boss: BossDef) -> PackedStringArray:
	var out := PackedStringArray()
	for phase in boss.phases:
		if phase == null:
			continue
		var pname := phase.display_name if phase.display_name != "" else "Phase"
		if not out.has(pname):
			out.append(pname)
	return out


static func _boss_line(phases: PackedStringArray) -> String:
	if phases.is_empty():
		return "One continuous phase."
	if phases.size() == 1:
		return "Fights in a single phase, %s." % phases[0]
	var rest := PackedStringArray()
	for i in range(1, phases.size()):
		rest.append(phases[i])
	return "Opens in %s, then %s." % [phases[0], ", ".join(rest)]


static func _weak_line(boss: BossDef) -> String:
	var exposing: PackedStringArray = []
	for part in boss.parts:
		if part != null and part.exposes_core:
			exposing.append(_part_name(String(part.id)))
	if not exposing.is_empty():
		return "Break the %s to open the core." % _and_join(exposing)
	if boss.hull_circles.size() > 0:
		return "The core sits behind an armored hull."
	if boss.core_damage_mult > 1.01:
		return "The core takes extra damage once it is open."
	return "The core is the weak point."


static func _part_name(id: String) -> String:
	if id.begins_with("turret_"):
		return id.trim_prefix("turret_").replace("_", " ") + " turret"
	if id.begins_with("gate_"):
		return id.trim_prefix("gate_").replace("_", " ") + " gate"
	return _pretty(id)


static func _and_join(parts: PackedStringArray) -> String:
	if parts.size() == 1:
		return parts[0]
	if parts.size() == 2:
		return "%s and %s" % [parts[0], parts[1]]
	var head := PackedStringArray()
	for i in parts.size() - 1:
		head.append(parts[i])
	return "%s, and %s" % [", ".join(head), parts[parts.size() - 1]]


static func _pretty(id: String) -> String:
	return id.replace("_", " ").strip_edges()
