class_name FusionCore
extends RefCounted
## The Fusion Core: guns you power past are absorbed instead of thrown away.
##
## Whenever the active (primary) gun changes, the gun you were holding melts
## into the core, up to `fusion_slots` guns (oldest drops out first). An
## owned missile is always fused in. The primary fires as normal and every
## fused essence rides along as an on-hit payload (FusionPayloads). When the
## mix of essences satisfies a FusionRecipeDef, that named fusion ignites.
##
## Pure state: WeaponSystem feeds it once per tick and announces changes.

## Infused essences (from elite Essence Orbs) the core holds at most; the
## oldest is pushed out first. Deliberately not a RuleSet key.
const MAX_INFUSED := 2

## Absorbed weapon ids, oldest first.
var absorbed: Array[StringName] = []
## Essence ids infused straight into the core by Essence Orbs, oldest first.
var infused: Array[StringName] = []
var primary: StringName = &""
var missile: StringName = &""
var recipe: FusionRecipeDef
## Bumped on every change so listeners can tell states apart.
var revision := 0
## How many guns have ever been absorbed this run (stat for the end screen).
var total_absorbed := 0
## How many essences have ever been infused this run.
var total_infused := 0


## Feeds the current loadout. Returns true when the core changed.
func observe(primary_id: StringName, missile_id: StringName, slots: int) -> bool:
	var changed := false
	if primary_id != primary:
		if primary != &"":
			_absorb(primary, slots)
		primary = primary_id
		changed = true
	if missile_id != missile:
		missile = missile_id
		changed = true
	while absorbed.size() > maxi(0, slots):
		absorbed.pop_front()
		changed = true
	if changed:
		_resolve()
	return changed


func _absorb(id: StringName, slots: int) -> void:
	if slots <= 0:
		return
	absorbed.erase(id)
	absorbed.append(id)
	total_absorbed += 1
	while absorbed.size() > slots:
		absorbed.pop_front()


## Infuses an essence straight into the core (an elite's Essence Orb). It
## rides along like an absorbed gun's essence until it is pushed out by a
## newer infusion or the core empties on death.
func infuse(essence_id: StringName) -> void:
	if essence_id == &"":
		return
	infused.append(essence_id)
	while infused.size() > MAX_INFUSED:
		infused.pop_front()
	total_infused += 1
	_resolve()


## Which essence an Essence Orb carries: a seeded pick among the essences the
## core lacks, so orbs open combos the power bar alone would not; any essence
## when the core already holds them all. Sorted first so the pick only
## depends on the RNG state.
static func choose_essence(rng: SeededRng, present: Array[StringName]) -> StringName:
	var all := PackedStringArray()
	for id: Variant in FusionLibrary.essence_ids():
		all.append(String(id))
	all.sort()
	var missing: Array = []
	for id in all:
		if not present.has(StringName(id)):
			missing.append(id)
	var pool: Array = missing if not missing.is_empty() else Array(all)
	if pool.is_empty():
		return &""
	var picked: String = rng.pick(pool)
	return StringName(picked)


## Loads a parked gun's essences and lets the next observe() adopt the live
## power-bar weapon without absorbing it into this core.
func adopt(p_absorbed: Array[StringName], p_infused: Array[StringName]) -> void:
	absorbed.clear()
	for id in p_absorbed:
		absorbed.append(id)
	infused.clear()
	for id in p_infused:
		infused.append(id)
	primary = &""
	missile = &""
	recipe = null
	_resolve()


## Gradius death penalty: the core empties along with the power bar.
func clear() -> void:
	var had := not absorbed.is_empty() or not infused.is_empty() or recipe != null
	absorbed.clear()
	infused.clear()
	primary = &""
	missile = &""
	recipe = null
	if had:
		revision += 1


func _resolve() -> void:
	recipe = FusionLibrary.resolve(essences())
	revision += 1


## Every essence in the loadout: primary first, then absorbed, then
## infused, then missile.
func essences() -> Array[StringName]:
	var out: Array[StringName] = []
	_append_essence(out, primary)
	for id in absorbed:
		_append_essence(out, id)
	out.append_array(infused)
	_append_essence(out, missile)
	return out


static func _append_essence(out: Array[StringName], weapon_id: StringName) -> void:
	var e := essence_of(weapon_id)
	if e != &"":
		out.append(e)


## Essences that fire as payloads: everything, plus the recipe's bonus. A
## payload never re-applies the essence of the gun that caused the hit, so
## the primary only "resonates" with its own essence when a copy is fused.
func payload_essences() -> Array[StringName]:
	var out := essences()
	if recipe != null:
		for e in recipe.bonus_essences:
			out.append(StringName(e))
	return out


## True when anything beyond the bare primary is fused in.
func is_fused() -> bool:
	return essences().size() >= 2


static func essence_of(weapon_id: StringName) -> StringName:
	if weapon_id == &"":
		return &""
	var w := WeaponLibrary.get_weapon(weapon_id)
	return w.essence if w != null else &""


func potency_mult() -> float:
	return recipe.potency_mult if recipe != null else 1.0


func fire_rate_mult() -> float:
	return recipe.fire_rate_mult if recipe != null else 1.0


func recursion() -> int:
	return recipe.recursion if recipe != null else 0


func proc_gap_mult() -> float:
	return recipe.proc_gap_mult if recipe != null else 1.0
