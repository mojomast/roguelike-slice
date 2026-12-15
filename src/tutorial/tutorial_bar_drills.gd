class_name TutorialBarDrills
extends RefCounted
## Lessons that run through the power bar and the gun's insides: weapon mod
## (collect real capsules, then buy), fusion (buy a main gun so the held one
## is absorbed and a recipe ignites, then use it), essence (kill an elite,
## collect its orb), weave (capsules slot a layer, then use it) and shield
## (buy it, then let it eat a shot). Each gate reads the real system state.

const ROUND: BulletDef = preload("res://data/bullets/enemy_round.tres")
const CAPSULE_LEAD := Vector2(170, 0)
const AIMED_SHOT_SPEED := 130.0
const PACK: Array[Vector2] = [Vector2(820, 300), Vector2(820, 420)]
const ELITE_POS := Vector2(760, 360)
const ELITE_HP := 30.0

var owner: TutorialDrills
var mod_slot: PowerSlotDef
var shield_slot: PowerSlotDef
var fusion_slot: PowerSlotDef
var phase := 0
var capsules := 0
var id := ""
var _base := 0
var _shield_hit := false
var _infused := false
var _elite: Entity


func setup(p_owner: TutorialDrills, layout: PowerBarDef) -> void:
	owner = p_owner
	mod_slot = TutorialCatalog.first_mod_slot(layout)
	shield_slot = layout.get_slot(&"shield") if layout != null else null
	fusion_slot = TutorialCatalog.fusion_slot(layout, mod_slot)


func arm(lesson: String) -> void:
	clear()
	id = lesson
	phase = 0
	capsules = 0
	_shield_hit = false
	_infused = false
	EventBus.pickup_collected.connect(_on_pickup)
	match lesson:
		"mod":
			_base = _level(mod_slot)
		"fusion":
			_base = _core().total_absorbed if _core() != null else 0
			_highlight(fusion_slot)
		"essence":
			EventBus.essence_infused.connect(_on_infused)
			_spawn_elite()
		"weave":
			_base = WeaveMods.from_capsules.size()
		"shield":
			_base = _level(shield_slot)
			_highlight(shield_slot)
			EventBus.shield_hit.connect(_on_shield_hit)


func tick() -> String:
	match id:
		"mod":
			return _tick_mod()
		"fusion":
			return _tick_fusion()
		"essence":
			return _tick_essence()
		"weave":
			return _tick_weave()
		"shield":
			return _tick_shield()
	return ""


func clear() -> void:
	for pair: Array in [[EventBus.pickup_collected, _on_pickup], [EventBus.shield_hit, _on_shield_hit],
			[EventBus.essence_infused, _on_infused]]:
		var sig: Signal = pair[0]
		var call: Callable = pair[1]
		if sig.is_connected(call):
			sig.disconnect(call)
	_elite = null
	id = ""


func _tick_mod() -> String:
	if mod_slot == null:
		return "mod_bought"
	if _level(mod_slot) > _base:
		return "mod_bought"
	phase = 1 if power_bar().highlighted() == mod_slot.id else 0
	if phase == 0:
		_feed_capsule()
	return ""


func _tick_fusion() -> String:
	var core := _core()
	if fusion_slot == null or core == null:
		return "fused"
	if phase == 0:
		if core.total_absorbed > _base and core.recipe != null:
			phase = 1
			for at in PACK:
				owner.spawn_drone(at, false)
		elif power_bar().highlighted() != fusion_slot.id and _level(fusion_slot) == 0:
			_highlight(fusion_slot)
		return ""
	if owner.alive_drones() == 0:
		return "fused"
	return ""


func _tick_essence() -> String:
	if _infused:
		return "infused"
	if phase == 0:
		if _elite == null or not is_instance_valid(_elite) or _elite.dead:
			phase = 1 if _orb_live() else 0
			if phase == 0:
				_spawn_elite()
		return ""
	if not _orb_live():
		phase = 0
		_spawn_elite()
	return ""


func _tick_weave() -> String:
	if phase == 0:
		if WeaveMods.from_capsules.size() > _base:
			phase = 1
			owner.world.pickups.clear()
			owner.spawn_drone(TutorialDrills.DRONE_POS, false)
		else:
			_feed_capsule()
		return ""
	if owner.alive_drones() == 0:
		return "woven"
	return ""


func _tick_shield() -> String:
	if shield_slot == null:
		return "shield_held"
	var world := owner.world
	if phase == 0:
		if _level(shield_slot) > _base and world.controller.shield_hp > 0:
			phase = 1
			_shield_hit = false
		elif power_bar().highlighted() != shield_slot.id:
			_highlight(shield_slot)
		return ""
	if _shield_hit:
		world.bullets.clear(BulletField.Team.ENEMY)
		return "shield_held"
	if world.controller.shield_hp <= 0:
		owner.cull_shots(TutorialDrills.CULL_RADIUS)
		return ""
	owner.cull_shots(-1.0)
	if world.bullets.pools[BulletField.Team.ENEMY].count == 0:
		var from := world.player.position + Vector2(180.0, 0.0)
		var aim := (world.player.position - from).normalized()
		world.bullets.spawn(ROUND, from, aim * AIMED_SHOT_SPEED, BulletField.Team.ENEMY)
	return ""


## Keeps one real capsule drifting toward the ship.
func _feed_capsule() -> void:
	var world := owner.world
	for node in world.pickups.live:
		if is_instance_valid(node) and node.get_meta("pickup_id", &"") == &"capsule":
			return
	var at := world.player.position + CAPSULE_LEAD
	at.x = minf(at.x, world.ctx.bounds.end.x - 80.0)
	at.y = clampf(at.y, 60.0, world.ctx.bounds.end.y - 60.0)
	world.pickups.spawn(&"capsule", at)


func _spawn_elite() -> void:
	owner.spawn_drone(ELITE_POS, false)
	var world := owner.world
	if world.ctx.enemies.is_empty():
		return
	var e := world.ctx.enemies[world.ctx.enemies.size() - 1] as Entity
	if e == null:
		return
	e.set_meta(EnemyFactory.ELITE_META, true)
	var health := e.health()
	if health != null:
		health.max_hp = ELITE_HP
		health.hp = ELITE_HP
	var sprite := e.get_component(SkinnedSprite) as SkinnedSprite
	if sprite != null:
		sprite.tint = sprite.tint * EnemyFactory.ELITE_TINT
	VFX.attach(&"elite_aura", e)
	VFX.play(&"elite_telegraph", ELITE_POS)
	_elite = e


func _orb_live() -> bool:
	for node in owner.world.pickups.live:
		if is_instance_valid(node) and node is EssenceOrb:
			return true
	return false


func _core() -> FusionCore:
	var world := owner.world
	if world == null or world.controller == null or world.controller.weapons == null:
		return null
	return world.controller.weapons.fusion


func recipe_name() -> String:
	var core := _core()
	if core == null or core.recipe == null:
		return ""
	return core.recipe.display_name if core.recipe.display_name != "" else String(core.recipe.id)


func new_layer() -> StringName:
	if WeaveMods.from_capsules.is_empty():
		return &""
	return WeaveMods.from_capsules[WeaveMods.from_capsules.size() - 1]


func power_bar() -> PowerBar:
	if owner == null or owner.world == null or owner.world.controller == null:
		return null
	return owner.world.controller.receiver.bar


func _level(slot: PowerSlotDef) -> int:
	if slot == null or owner.world.controller == null:
		return 0
	return power_bar().level(slot.id)


func _highlight(slot: PowerSlotDef) -> void:
	if slot == null or owner.world.controller == null:
		return
	var at := power_bar().layout.index_of(slot.id)
	if at < 0:
		return
	power_bar().cursor = at
	owner.world.controller.receiver.announce()


func _on_pickup(pickup_id: StringName, _at: Vector2) -> void:
	if pickup_id == &"capsule":
		capsules += 1


func _on_shield_hit(_at: Vector2) -> void:
	if id == "shield" and phase == 1:
		_shield_hit = true


func _on_infused(_essence: StringName, _at: Vector2) -> void:
	if id == "essence":
		_infused = true
