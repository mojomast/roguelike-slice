class_name IdentityCampaign
extends Node

class Pilot extends Autopilot:
	var swap := false
	var preserve := false

	func read(world: WorldContext, can_activate: bool) -> PlayerIntent:
		var intent := super.read(world, can_activate)
		if preserve and bar != null and intent.power:
			for option in bar.layout.slots:
				if option.id == bar.highlighted() and option.exclusive_group == &"main":
					intent.power = false
		intent.swap = swap
		swap = false
		intent.overdrive = decisions % 60 == 0
		for index in _nearby_bullets(world, world.player_pos):
			if world.bullets.pools[BulletField.Team.ENEMY].pos[index].distance_to(world.player_pos) < 78.0:
				intent.parry = decisions % 4 == 0
				break
		return intent


## Bot mode explicitly disables staged charge. For a single hold/release
## provide normal manual input, then hand back to the typing/rail pilot.
class ManualHold extends RefCounted:
	var pilot: Pilot
	var held_ticks := 0
	var auto_fire := true

	func read(ctx: WorldContext, can_activate: bool) -> PlayerIntent:
		var intent := pilot.read(ctx, can_activate)
		intent.charge = held_ticks < 100
		held_ticks += 1
		return intent

var rc: RunController
var world: GameWorld
var pilot := Pilot.new()
var manual := ManualHold.new()
var report := {"success": false, "events": [], "picks": [], "swaps": 0, "words": 0, "deaths": 0,
	"end_boss_kills": 0, "boss_damage": {}, "forks": 0, "world_steps": 0, "steps_us": 0,
	"physical_routes": [], "continues": 0, "routes": [], "opening": "", "evolved_crossings": 0,
	"boss_kills": [], "reflects": 0, "charges": 0, "rail": 0.0, "side": 0.0, "returns": 0}
var observed := {}
var ticks := 0
var saved: RunState
var locked := false


func candidates() -> void:
	for number in range(4, 2000, 12):
		var first := BuildRecipe.gun_recipe(number, 0)
		var second := BuildRecipe.gun_recipe(number, 1)
		var a := _families(first)
		var b := _families(second)
		if a.has(&"trigger") and a.has(&"movement") and b.has(&"movement") and b.has(&"element"):
			print(number, " ", first, " ", second)


func _families(ids: Array[StringName]) -> Array[StringName]:
	var stack := LayerStack.new()
	for id in ids:
		stack.add_layer(id)
	var out: Array[StringName] = []
	for pick in LegacyLayerBridge.picks(stack):
		out.append(pick.family)
	return out


func play(run_seed: int) -> Dictionary:
	var previous := LevelLibrary.current()
	var main: Node = load("res://src/core/main.tscn").instantiate()
	add_child(main)
	rc = main.get_node("RunController")
	world = rc.world
	rc.profile.read_only = true
	rc.autoplay = false
	rc.tutorial_pending = false
	world.set_physics_process(false)
	rc.set_process(false)
	report.seed = run_seed
	EventBus.boss_defeated.connect(_killed)
	EventBus.boss_escaped.connect(func(id: String) -> void: _event(["escape", id]))
	EventBus.typing_word_completed.connect(func(_id: int, _word: String, _chips: int, _at: Vector2) -> void: report.words += 1)
	EventBus.player_died.connect(func(_at: Vector2, lives: int) -> void:
		report.deaths += 1
		_event(["death", lives]))
	EventBus.weapon_audio_requested.connect(_cue)
	rc.start_run(run_seed)
	print("campaign start ", run_seed, " identities ", ArchetypeAdmission.ids())
	_offer()
	world.set_intent_source(pilot)
	manual.pilot = pilot
	for i in 110000:
		ticks = i
		if rc.meta.endless_active or rc.state == RunController.State.ENDED:
			break
		if rc.weapon_access.active():
			_offer()
		elif rc._meta_open:
			_prompt()
		elif rc.state == RunController.State.CONTINUE:
			report.continues += 1
			_event(["continue"])
			break
		elif rc.state == RunController.State.DRAFT:
			if not _draft():
				break
		elif rc.state == RunController.State.ROUTE:
			var route: Variant = rc._route_offer[0]
			report.routes.append(route.id)
			_event(["route", route.id, route.kind])
			EventBus.route_chosen.emit(route.id)
		elif world.running:
			_step()
		else:
			_event(["stalled", rc.state])
			break
		rc._process(GameWorld.DT)
	report.final = _builds()
	report.ticks = ticks
	report.score = world.score.score
	report.lives = world.lives
	report.charge_ticks = manual.held_ticks
	report.success = rc.meta.campaign_cleared
	rc.return_to_title()
	if saved != null:
		rc.resume_state = saved
		rc.start_run()
		report.resumed = _builds()
		report.resumed_composition = _composition(false)
		report.resumed_cards = _cards()
		report.resume_sector = rc.run.sector
		rc.return_to_title()
	print("campaign summary ", JSON.stringify(report))
	main.free()
	get_tree().paused = false
	LevelLibrary.activate(previous)
	WeaveMods.clear_all()
	return report


func _event(row: Array) -> void:
	var entry := [ticks, rc.run.sector + 1] + row
	print("WI ", JSON.stringify(entry))
	report.events.append(entry)


func _builds() -> Array:
	var out := []
	for build in rc.run.rack.slots:
		out.append([build.primary_id, build.secondary_id, build.archetype_id,
			build.evolution_ids.duplicate(), BuildFamilySelection.families(build)])
	return out


## Compare the last actual volleys (including the parked gun's) to the cold
## reconstruction, before a resumed simulation tick can populate either cache.
func _composition(live: bool) -> Array:
	var out := []
	for build in rc.run.rack.slots:
		var plan := build.cached_family_plan() if live else BuildFamilySelection.plan(build)
		var selected := {}
		for key in ["presentation_signature", "stack_counts", "element_copy_counts", "trigger_copy_counts",
				"delivery", "movement", "transformation", "elements", "triggers"]:
			selected[key] = plan.get(key)
		out.append(selected.duplicate(true))
	return out


func _cards() -> Array:
	var rack := rc.run.rack
	return [rack.active, rack.slots[0].upgrade_ids.duplicate(), rack.slots[1].upgrade_ids.duplicate()]


func _offer() -> void:
	var panel := rc.weapon_access.panel
	var opening := not rc.run.weapon_opening_done
	if not opening:
		panel.set_slot(1 if rc.run.sector >= 1 else 0)
	var ids := []
	for entry in panel.current_offer():
		ids.append(entry.weapon_id)
	var slot := panel.destination_slot()
	var chosen := &""
	if opening or (slot == 1 and rc.run.sector == 1):
		for id: String in ["helix", "wave", "homing", "rail"]:
			if ids.has(id):
				panel.select_weapon(ids.find(id))
				break
		chosen = panel.selected_entry().weapon_id
		panel.equip_selected()
		if opening:
			report.opening = chosen
	else:
		panel.request_keep()
	_event(["weapon", ids, slot, chosen, _builds()])


func _draft() -> bool:
	var ids := []
	var pick := -1
	var slot := 0 if rc.run.sector < 2 else 1
	var build := rc.run.rack.slots[slot]
	var desired := &"mirror_engine" if slot == 0 else &"graviton_well"
	for card in rc._offer:
		if card.archetype_id == desired and build.can_install(card):
			pick = ids.size()
		ids.append(card.id)
	_event(["draft", ids, slot, pick, _builds()])
	if pick == -1:
		return false
	var card: UpgradeDef = rc._offer[pick]
	if card.evolution_id != &"":
		var missing := ArchetypeEvolutionPolicy.missing(build, card.archetype_id, card.evolution_id)
		if not missing.is_empty():
			return false
	rc._draft_picker.target_slot = slot
	rc._draft_picker.choose(pick)
	if build.upgrade_ids.has(card.id):
		report.picks.append(card.id)
	pilot.preserve = true
	if rc.run.sector == 3:
		pilot.swap = true
	return build.upgrade_ids.has(ids[pick])


func _prompt() -> void:
	if rc.meta.prompt == "shop":
		var ids := []
		for card in rc.meta.stock:
			ids.append(card.id)
		_event(["shop", ids, rc.meta.scrap.scrap])
		# Seed 40: Twin Cursor also contributes the recipe's mark trigger.
		if ids.has(&"twin_cursor"):
			rc._on_meta_pick(ids.find(&"twin_cursor"))
			if rc.run.rack.current().upgrade_ids.has(&"twin_cursor"):
				report.purchase = "twin_cursor"
				_event(["bought", report.purchase, rc.meta.scrap.scrap, _builds()])
	else:
		rc._on_meta_pick(0)
	rc._on_meta_continue()


func _step() -> void:
	if rc.run.sector == 1 and manual.held_ticks == 0:
		world.set_intent_source(manual)
	elif manual.held_ticks > 100 and world.controller.intent_source == manual:
		world.set_intent_source(pilot)
		pilot.swap = true
	elif rc.run.sector == 4 and rc.run.rack.active == 0 and report.swaps == 2 and world.tunnel.mode == null:
		pilot.swap = true
	var mode := world.tunnel.mode
	var damage: float = mode.flight.damage_total if mode != null and mode.flight != null else 0.0
	var active := rc.run.rack.active
	var start := Time.get_ticks_usec()
	world.step(GameWorld.DT)
	report.steps_us += Time.get_ticks_usec() - start
	report.world_steps += 1
	if world.tunnel.fork != null and world.tunnel.fork.choice_locked and not locked:
		locked = true
		report.forks += 1
		_event(["physical", world.player.position.y, world.tunnel.fork.preview_option_index])
	if mode == null and world.tunnel.mode != null:
		_event(["enter", _builds()])
	if rc.run.sector == 4 and saved == null and mode != null and world.tunnel.mode == null:
		var path := "user://identity_campaign_test.json"
		report.checkpoint = _builds()
		report.checkpoint_composition = _composition(true)
		report.saved_cards = _cards()
		if RunSnapshot.save(rc.run, path) == OK:
			saved = RunSnapshot.load(path)
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	if active != rc.run.rack.active:
		report.swaps += 1
		_event(["swap", rc.run.rack.active])
	if mode != null and mode.flight != null:
		report.rail += maxf(0, mode.flight.damage_total - damage)
	if mode != null and world.tunnel.mode == null:
		locked = false
		report.physical_routes.append(world.tunnel.route)
		var slots := rc.run.rack.slots
		if not slots[0].evolution_ids.is_empty() and not slots[1].evolution_ids.is_empty():
			report.evolved_crossings += 1
		report.returns += 1
		_event(["return", world.tunnel.route, _builds()])
	for enemy: Entity in world.ctx.enemies:
		_observe(enemy)


func _observe(enemy: Entity, boss: String = "") -> void:
	if enemy == world.boss or enemy == world.mid_boss:
		boss = enemy.def.display_name
	var health := enemy.health()
	if health != null and not observed.has(health.get_instance_id()):
		observed[health.get_instance_id()] = true
		health.damaged.connect(_damage.bind(boss))
	for child in enemy.get_children():
		if child is Entity:
			_observe(child, boss)


func _damage(amount: float, _remaining: float, boss: String) -> void:
	report.side += amount
	if boss != "":
		report.boss_damage[boss] = float(report.boss_damage.get(boss, 0.0)) + amount


func _killed(id: String, _at: Vector2) -> void:
	if is_instance_valid(world.boss) and world.boss.def.display_name == id:
		report.end_boss_kills += 1
	report.boss_kills.append(id)
	_event(["kill", id, world.lives, report.side])


func _cue(fact: Dictionary) -> void:
	if fact.phase == &"reflect":
		report.reflects += 1
	if fact.phase == &"release":
		report.charges += 1
