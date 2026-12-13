extends GutTest
## SIM-6 balance guard: every enemy in data/enemies must have a finite,
## plausible time to kill with the starting weapon. The table is derived from
## the starting weapon's own fields, so a stray extra zero or a missing
## decimal in an enemy `hp` value fails here before it reaches a run.

const ENEMY_DIR := "res://data/enemies"
const STARTING_WEAPON_PATH := "res://data/weapons/shot.tres"
## Seconds to kill at the nominal starting DPS. The shipped table spans about
## 0.055-3.3 s; the band leaves generous room while still catching an added
## zero on most enemies (for example 8 hp -> 80 hp becomes ~8.8 s).
const BAND_LOW := 0.02
const BAND_HIGH := 5.0
const ELITE_SUFFIXES: Array[String] = ["_elite", "_heavy"]


func _enemy_paths() -> Array[String]:
	var paths: Array[String] = []
	var dir := DirAccess.open(ENEMY_DIR)
	assert_not_null(dir, "data/enemies/ is readable")
	if dir == null:
		return paths
	for file_name in dir.get_files():
		if file_name.ends_with(".tres"):
			paths.append("%s/%s" % [ENEMY_DIR, file_name])
	paths.sort()
	return paths


func _enemy_defs() -> Array[EnemyDef]:
	var defs: Array[EnemyDef] = []
	for path in _enemy_paths():
		var enemy := ResourceLoader.load(path) as EnemyDef
		assert_not_null(enemy, "%s loads as an EnemyDef" % path)
		if enemy != null:
			defs.append(enemy)
	return defs


func _starting_weapon() -> WeaponDef:
	var weapon := ResourceLoader.load(STARTING_WEAPON_PATH) as WeaponDef
	assert_not_null(weapon, "the starting weapon loads as a WeaponDef")
	return weapon


## Nominal sustained DPS from the starting weapon's own numbers: bullets per
## volley, volleys per trigger, damage per hit and seconds between triggers.
func _nominal_dps(weapon: WeaponDef) -> float:
	if weapon == null:
		return 0.0
	if weapon.kind == WeaponDef.Kind.BEAM:
		return weapon.damage
	var volleys := 1
	var pattern := weapon.pattern
	if pattern != null:
		volleys = maxi(1, pattern.count) * maxi(1, pattern.bursts)
	return weapon.damage * float(volleys) / maxf(weapon.cooldown, 0.001)


func _time_to_kill(enemy: EnemyDef, dps: float) -> float:
	return enemy.hp / dps


func _format_table(defs: Array[EnemyDef], dps: float) -> String:
	var lines: Array[String] = []
	lines.append("SIM-6 enemy durability: starting weapon shot, nominal DPS %.3f" % dps)
	lines.append("id\thp\ttime_to_kill_s")
	for enemy in defs:
		lines.append("%s\t%.2f\t%.3f" % [String(enemy.id), enemy.hp, _time_to_kill(enemy, dps)])
	return "\n".join(lines)


func test_every_enemy_has_a_time_to_kill() -> void:
	var defs := _enemy_defs()
	assert_gt(defs.size(), 0, "data/enemies ships at least one EnemyDef")
	var dps := _nominal_dps(_starting_weapon())
	assert_gt(dps, 0.0, "the starting weapon has a positive nominal DPS")
	gut.p(_format_table(defs, dps))
	var failures: Array[String] = []
	for enemy in defs:
		var ttk := _time_to_kill(enemy, dps)
		if not is_finite(ttk) or ttk <= 0.0:
			failures.append("%s: hp=%s time_to_kill=%s" % [
				String(enemy.id), str(enemy.hp), str(ttk)])
	assert_true(failures.is_empty(),
		"every enemy has a finite, positive time to kill:\n%s" % "\n".join(failures))


func test_time_to_kill_stays_in_band() -> void:
	var defs := _enemy_defs()
	var dps := _nominal_dps(_starting_weapon())
	var failures: Array[String] = []
	for enemy in defs:
		var ttk := _time_to_kill(enemy, dps)
		if not is_finite(ttk) or ttk < BAND_LOW or ttk > BAND_HIGH:
			failures.append("%s: hp=%s time_to_kill=%s outside [%s, %s]" % [
				String(enemy.id), str(enemy.hp), str(ttk), str(BAND_LOW), str(BAND_HIGH)])
	assert_true(failures.is_empty(),
		"every time to kill stays in the durability band:\n%s" % "\n".join(failures))


func test_elite_variants_outlast_their_base() -> void:
	var defs := _enemy_defs()
	var hp_by_id := {}
	for enemy in defs:
		hp_by_id[String(enemy.id)] = enemy.hp
	var failures: Array[String] = []
	for enemy in defs:
		var id := String(enemy.id)
		for suffix in ELITE_SUFFIXES:
			if not id.ends_with(suffix):
				continue
			var base_id := id.trim_suffix(suffix)
			if not hp_by_id.has(base_id):
				continue
			var base_hp := float(hp_by_id[base_id])
			if enemy.hp <= base_hp:
				failures.append("%s hp %.2f is not greater than base %s hp %.2f" % [
					id, enemy.hp, base_id, base_hp])
	assert_true(failures.is_empty(),
		"elite and heavy variants outlast their base:\n%s" % "\n".join(failures))
