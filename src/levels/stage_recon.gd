class_name StageRecon
extends RefCounted
## Notable enemies and hazard chips for one region, taken only from that
## level's spawn waves, mid-boss, typing segments and track set pieces.

const RECON_LIMIT := 4
const HAZARD_LIMIT := 3


static func spawned(level: LevelDef) -> Array[EnemyDef]:
	var out: Array[EnemyDef] = []
	var seen := {}
	if level.stage != null:
		_take_waves(level.stage.waves, out, seen)
	if level.track != null:
		for seg in level.track.segments:
			_take_waves(seg.waves, out, seen)
	return out


static func notes(level: LevelDef, hosts: Array[EnemyDef]) -> Array[StageNote]:
	var ranked := _notable(hosts, RECON_LIMIT)
	ranked = _prefer_motion(level, hosts, ranked)
	var out: Array[StageNote] = []
	for enemy in ranked:
		var note := StageNote.new()
		note.title = _enemy_name(enemy)
		note.note = _tactical(enemy)
		note.sprite_key = enemy.sprite_key
		out.append(note)
	return out


static func hazards(level: LevelDef, stage: StageDef, hosts: Array[EnemyDef]) -> Array[StageNote]:
	var out: Array[StageNote] = []
	if stage != null and stage.mid_boss != null:
		var mid := StageNote.new()
		mid.title = stage.mid_boss.display_name if stage.mid_boss.display_name != "" else String(stage.mid_boss.id)
		mid.note = "Arrives mid-route, before the finale."
		mid.sprite_key = stage.mid_boss.sprite_key
		out.append(mid)
	if stage != null and not stage.typing_segments.is_empty():
		var typing := StageNote.new()
		typing.title = "Typing"
		typing.note = "%s stretches, including the boss fights." % _approach_name(stage.typing_segments[0])
		out.append(typing)
	var feature := _feature_piece(level)
	if feature != null:
		out.append(feature)
	else:
		var shield := _shield_note(hosts)
		if shield != null:
			out.append(shield)
	while out.size() > HAZARD_LIMIT:
		out.remove_at(out.size() - 1)
	return out


static func _approach_name(seg: TypingSegmentDef) -> String:
	if seg == null:
		return "Typing"
	match seg.approach:
		TypingSegmentDef.Approach.LANES:
			return "Lanes"
		TypingSegmentDef.Approach.LATTICE:
			return "Lattice"
		TypingSegmentDef.Approach.VEINS:
			return "Veins"
		TypingSegmentDef.Approach.PANELS:
			return "Panels"
		TypingSegmentDef.Approach.HEX:
			return "Hex"
	return "Typing"


static func _feature_piece(level: LevelDef) -> StageNote:
	if level.track == null:
		return null
	var best: StageNote = null
	var best_score := -1
	for seg in level.track.segments:
		if seg == null or seg.boss_arena:
			continue
		for piece in seg.set_pieces:
			if piece == null:
				continue
			var score := _piece_score(String(piece.id), seg.biome)
			if score > best_score:
				best_score = score
				var note := StageNote.new()
				note.title = _pretty(String(piece.id))
				var place := seg.display_name if seg.display_name != "" else seg.biome
				note.note = "Set piece in %s." % place
				best = note
	return best


static func _piece_score(piece_id: String, biome: String) -> int:
	var score := 1
	var blob := piece_id + " " + biome
	for word in ["storm", "fall", "plume", "valve", "vent", "drip", "clot", "coolant", "marrow"]:
		if blob.contains(word):
			score += 3
	return score


static func _shield_note(hosts: Array[EnemyDef]) -> StageNote:
	for enemy in hosts:
		if enemy.front_shield_arc <= 0.0:
			continue
		var note := StageNote.new()
		note.title = "Front shield"
		note.note = "%s stops shots from the front." % _enemy_name(enemy)
		note.sprite_key = enemy.sprite_key
		return note
	return null


static func _prefer_motion(level: LevelDef, hosts: Array[EnemyDef], ranked: Array[EnemyDef]) -> Array[EnemyDef]:
	var moving := 0
	for enemy in ranked:
		if _frame_count(level, enemy.sprite_key) > 1:
			moving += 1
	if moving > 0 or level.art == null:
		return ranked
	for enemy in hosts:
		if _frame_count(level, enemy.sprite_key) <= 1 or ranked.has(enemy):
			continue
		if ranked.size() < RECON_LIMIT:
			ranked.append(enemy)
		else:
			ranked[ranked.size() - 1] = enemy
		break
	return ranked


static func _frame_count(level: LevelDef, key: String) -> int:
	if level.art == null or key == "":
		return 0
	return int(level.art.lookup(key).get("frames", 0))


static func _tactical(enemy: EnemyDef) -> String:
	var bits: PackedStringArray = []
	match String(enemy.behavior_id):
		"charge":
			bits.append("Charges straight in")
		"strafe":
			bits.append("Strafes and fires")
		"curve_dive":
			bits.append("Dives in on a curve")
		"flock":
			bits.append("Moves as a flock")
		"regroup":
			bits.append("Regroups under fire")
		"sniper_orbit":
			bits.append("Orbits and snipes")
	if enemy.front_shield_arc > 0.0:
		bits.append("front shield stops head-on shots")
	if enemy.spawn_id != &"":
		bits.append("releases %s" % _pretty(String(enemy.spawn_id)).capitalize())
	if enemy.death_spawn_count > 0:
		bits.append("splits into %d" % enemy.death_spawn_count)
	if bits.is_empty():
		if enemy.patterns.size() > 0:
			bits.append("Holds position and fires")
		elif enemy.hp <= 1.5:
			bits.append("Light hull")
		else:
			bits.append("Tough hull")
	if enemy.hp >= 12.0:
		bits.append("HP %d" % int(round(enemy.hp)))
	return _clip(". ".join(bits), 88)


static func _take_waves(waves: Array[WaveDef], out: Array[EnemyDef], seen: Dictionary) -> void:
	for wave in waves:
		if wave == null or wave.enemy == null or seen.has(wave.enemy.id):
			continue
		seen[wave.enemy.id] = true
		out.append(wave.enemy)


static func _notable(hosts: Array[EnemyDef], limit: int) -> Array[EnemyDef]:
	var ranked: Array[EnemyDef] = []
	for enemy in hosts:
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
