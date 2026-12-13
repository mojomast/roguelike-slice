extends GutTest
## SIM-5: a balance guard over every shipped WeaponDef. Nominal single-target
## DPS is computed from the weapon's own fields only: damage times shots per
## second times pellets, ignoring pierce, splash and chain hops. BEAM damage is
## already per second. The band is deliberately wide because the shipped data
## includes Split Beam's two-bolt volley at 0.12 s (about 125 DPS) next to
## launchers near 3 DPS; a bad extra zero still lands outside it.

const WEAPON_DIR := "res://data/weapons"
## Band around the median DPS the shipped weapons actually span.
const BAND_LOW := 0.25
const BAND_HIGH := 16.0

var _rows: Array[Dictionary] = []
var _median_dps := 0.0


func before_all() -> void:
	var resources := ResourceDirectory.load_all(WEAPON_DIR)
	assert_gt(resources.size(), 0, "data/weapons ships at least one weapon")
	var values: Array[float] = []
	for resource in resources:
		var w := resource as WeaponDef
		if w == null:
			continue
		var dps := _nominal_dps(w)
		_rows.append({"id": String(w.id), "kind": w.kind, "dps": dps})
		values.append(dps)
	_rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return String(a["id"]) < String(b["id"]))
	_median_dps = _median(values)
	gut.p("=== Weapon nominal single-target DPS ===")
	for row in _rows:
		gut.p("%-16s kind=%d dps=%8.3f" % [String(row["id"]), int(row["kind"]), float(row["dps"])])
	gut.p("weapons=%d median=%.3f band=[%.3f, %.3f]" % [
		_rows.size(), _median_dps, _median_dps * BAND_LOW, _median_dps * BAND_HIGH])


## Damage per trigger times pellets times triggers per second.
func _nominal_dps(w: WeaponDef) -> float:
	if w.kind == WeaponDef.Kind.BEAM:
		return w.damage
	var pellets := 1
	if w.kind == WeaponDef.Kind.PROJECTILE and w.pattern != null:
		pellets = w.pattern.bullets_at_rank(0.0) * maxi(1, w.pattern.bursts)
	return w.damage * float(pellets) / maxf(w.cooldown, 0.0001)


## Full-charge release: one tier up from the base shot on every non-BEAM weapon
## (WeaponSystemFire spends `charge_damage_mult` damage across
## `charge_pattern_mult` volleys). Beams own no charge tier.
func _upgraded_dps(w: WeaponDef) -> float:
	if w.kind == WeaponDef.Kind.BEAM:
		return _nominal_dps(w)
	var mult := w.charge_damage_mult * float(maxi(1, w.charge_pattern_mult))
	return _nominal_dps(w) * mult


func _median(values: Array[float]) -> float:
	if values.is_empty():
		return 0.0
	var sorted: Array[float] = values.duplicate()
	sorted.sort()
	var mid := sorted.size() / 2
	if sorted.size() % 2 == 1:
		return sorted[mid]
	return (sorted[mid - 1] + sorted[mid]) * 0.5


func test_every_weapon_has_positive_dps() -> void:
	assert_gt(_rows.size(), 0, "the table covers at least one weapon")
	for row in _rows:
		var wid := String(row["id"])
		var dps := float(row["dps"])
		assert_gt(dps, 0.0, "%s has positive nominal DPS" % wid)


func test_weapon_dps_stays_in_band() -> void:
	assert_gt(_median_dps, 0.0, "the DPS median is positive")
	var low := _median_dps * BAND_LOW
	var high := _median_dps * BAND_HIGH
	for row in _rows:
		var wid := String(row["id"])
		var dps := float(row["dps"])
		assert_between(dps, low, high,
			"%s DPS %.3f stays in [%.3f, %.3f]" % [wid, dps, low, high])


func test_upgraded_weapon_beats_base() -> void:
	var checked := 0
	for resource in ResourceDirectory.load_all(WEAPON_DIR):
		var w := resource as WeaponDef
		if w == null or w.kind == WeaponDef.Kind.BEAM:
			continue
		var base := _nominal_dps(w)
		var upgraded := _upgraded_dps(w)
		if not is_equal_approx(upgraded, base):
			assert_gt(upgraded, base, "%s's top tier beats its base DPS" % w.id)
		checked += 1
	assert_gt(checked, 0, "at least one tiered weapon was checked")
