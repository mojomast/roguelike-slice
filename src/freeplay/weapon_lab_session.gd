class_name WeaponLabSession
extends Node
## Freeplay range lifecycle around injected production world/run objects.
## Applies the two validated builds through the real WeaponRack, WeaponSystem,
## FusionCore and WeaveMods; runs bounded targets; blocks gameplay input while
## the editor is open; keeps safe mode on unless explicitly turned off.

signal editor_opened
signal editor_closed
signal build_applied(slot: int)
signal weapon_swapped(active: int)
signal arena_reset
signal scenario_changed(scenario_id: StringName)
signal safe_mode_changed(enabled: bool)
signal exit_requested

var config: WeaponLabConfig = WeaponLabConfig.new()
var safe_mode := true
var scenario: StringName = WeaponLabTargets.SCENARIO_DURABLE
var handle_swap_requests := true
## Optional typed runtime-owner hook. Parent wires this to the runtime
## replacement API once published (see docs/progress/WI-FREEPLAY.md):
## (slot: int, previous: WeaponBuild, next: WeaponBuild) -> void.
## Called after the rack slot points at the fresh build.
var build_replaced_handler: Callable = Callable()
var panel: WeaponLabPanel
var targets: WeaponLabTargets
var spawner: WeaponLabSpawner
var damage_numbers: WeaponLabDamageNumbers
var show_damage := true

var _world: GameWorld
var _run: RunState
var _filter: LabIntentFilter
var _saved_intent: Variant
var _saved_step_hook: Callable = Callable()
var _saved_world_rack: WeaponRack
var _saved_running := false
var _saved_physics := false
var _saved_practice := false
var _saved_tree_paused := false
var _editor_open := false
var _attached := false
var _initial_lives := 3


class LabIntentFilter:
	extends RefCounted
	## Sits between the controller and its normal intent source. While the
	## editor is open it returns neutral intent without polling the inner
	## source, so gameplay actions cannot leak. In safe mode the ship stays
	## invulnerable except during a real armed parry window with a cancellable
	## bullet in reach, so GameWorld's real vulnerable parry path still runs.
	var inner: Variant
	var world_node: GameWorld
	var blocked := false
	var safe_mode := true
	## Mirrors the wrapped source; a source without auto_fire is manual.
	var auto_fire := false
	var _temp_shield := false
	var _gated: Dictionary = {}

	func read(ctx: WorldContext, can_activate: bool) -> PlayerIntent:
		if blocked or world_node == null or world_node.controller == null:
			return PlayerIntent.new()
		var intent := PlayerIntent.new()
		if inner != null and inner.has_method("read"):
			var raw: Variant = inner.call("read", ctx, can_activate)
			if raw is PlayerIntent:
				_copy_intent(raw as PlayerIntent, intent)
			if inner is HumanIntent:
				var human := inner as HumanIntent
				auto_fire = Settings.instance().auto_fire if human.follow_settings else human.auto_fire
			elif inner is Object:
				var value: Variant = (inner as Object).get("auto_fire")
				auto_fire = bool(value) if value != null else false
			else:
				auto_fire = false
		_apply_release_gate(intent)
		if safe_mode:
			_guard_safe_vulnerability(intent, ctx)
		return intent

	func _gate_actions() -> Array[StringName]:
		var actions: Array[StringName] = [
			&"move_up", &"move_down", &"move_left", &"move_right",
			&"fire", &"power", &"dash", &"bomb", &"parry", &"lock_on",
			&"charge", &"focus", &"overdrive", &"weapon_swap",
		]
		return actions

	func _begin_release_gate() -> void:
		_gated.clear()
		for action in _gate_actions():
			if InputMap.has_action(action) and Input.is_action_pressed(action):
				_gated[action] = true

	func _apply_release_gate(intent: PlayerIntent) -> void:
		if _gated.is_empty():
			return
		var move_gated := false
		for action in _gate_actions():
			if not _gated.has(action):
				continue
			if not Input.is_action_pressed(action):
				_gated.erase(action)
				continue
			match action:
				&"move_up", &"move_down", &"move_left", &"move_right":
					move_gated = true
				&"fire":
					intent.fire = false
				&"power":
					intent.power = false
				&"dash":
					intent.dash = false
				&"bomb":
					intent.bomb = false
				&"parry":
					intent.parry = false
				&"lock_on":
					intent.lock_on = false
				&"charge":
					intent.charge = false
				&"focus":
					intent.focus = false
				&"overdrive":
					intent.overdrive = false
				&"weapon_swap":
					intent.swap = false
		if move_gated:
			intent.move = Vector2.ZERO

	func reset_safe_state() -> void:
		if _temp_shield and world_node != null and world_node.controller != null \
				and world_node.controller.shield_hp > 0:
			world_node.controller.shield_hp = 0
		_temp_shield = false
		_gated.clear()

	static func _copy_intent(src: PlayerIntent, dst: PlayerIntent) -> void:
		dst.move = src.move
		dst.fire = src.fire
		dst.power = src.power
		dst.dash = src.dash
		dst.bomb = src.bomb
		dst.parry = src.parry
		dst.lock_on = src.lock_on
		dst.charge = src.charge
		dst.focus = src.focus
		dst.overdrive = src.overdrive
		dst.swap = src.swap

	func _guard_safe_vulnerability(intent: PlayerIntent, ctx: WorldContext) -> void:
		var controller := world_node.controller
		if controller == null:
			return
		var health := controller.health
		if health == null:
			return
		var open := false
		var kit: CombatKit = null
		if world_node.feel != null:
			kit = world_node.feel.kit
		if kit != null and world_node.player != null:
			var until := kit._parry_until
			var armed := until >= 0.0 and ctx.time <= until
			if not armed and intent.parry and kit.parry.can_press(ctx.time):
				armed = true
			if armed and _cancellable_in_reach(world_node.player.global_position):
				open = true
		if open:
			# One temporary shield point absorbs a stray hit on the same tick a
			# parry is resolved, so a mistimed parry recovers instead of ending
			# the run. It is removed again on the next non-parry-open tick.
			if controller.shield_hp <= 0:
				controller.shield_hp = 1
				_temp_shield = true
			health.invulnerable_time = 0.0
		else:
			if _temp_shield:
				controller.shield_hp = 0
				_temp_shield = false
			health.invulnerable_time = maxf(health.invulnerable_time, 1.0)

	func _cancellable_in_reach(origin: Vector2) -> bool:
		if world_node == null:
			return false
		var field := world_node.bullets
		if field == null:
			return false
		var pool := field.pools[BulletField.Team.ENEMY]
		var reach_sq := CombatKit.PARRY_REACH * CombatKit.PARRY_REACH
		for i in pool.count:
			if pool.pos[i].distance_squared_to(origin) > reach_sq:
				continue
			var def := field.get_def(int(pool.def_index[i]))
			if def != null and ProjectileClass.can_cancel(def.interaction):
				return true
		return false

	func release_block() -> void:
		blocked = false
		if world_node == null or world_node.controller == null:
			return
		if inner is HumanIntent:
			var human := inner as HumanIntent
			# Drain held-key state so keys released/held while the editor owned
			# input cannot become fresh edge presses (swap/parry/fire) on close.
			human.read(world_node.ctx, false)
			human.input_buffer.clear()
			human._power_buffer = 0
			# Release gate: any action still physically held at close stays
			# suppressed until it is released, even though Input polling sees it.
			_begin_release_gate()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func attach(world: GameWorld, run: RunState, host: Node = null) -> bool:
	if world == null or run == null or run.rack == null:
		return false
	if world.controller == null or world.controller.weapons == null or world.controller.receiver == null:
		return false
	if _attached:
		detach()
	if config == null or config.builds.size() != WeaponLabConfig.SLOT_COUNT:
		config = WeaponLabConfig.new()
	var errors := config.validate()
	if not errors.is_empty():
		push_error("WeaponLabSession invalid config: %s" % WeaponLabConfig.join_errors(errors, "; "))
		return false
	_world = world
	_run = run
	_initial_lives = maxi(1, world.lives)
	WeaveMods.ensure_listening()
	_saved_intent = world.controller.intent_source
	_filter = LabIntentFilter.new()
	_filter.inner = _saved_intent
	_filter.world_node = world
	_filter.safe_mode = safe_mode
	world.controller.intent_source = _filter
	_saved_step_hook = world.step_hook
	world.step_hook = Callable(self, "_on_world_step")
	_saved_practice = world._practice
	world._practice = true
	_saved_world_rack = world.weapon_rack
	world.weapon_rack = run.rack
	world.controller.weapons.bind_rack(run.rack, run.run_seed)
	_saved_running = world.running
	_saved_physics = world.is_physics_processing()
	run.rack.active = 0
	run.rack.cooldown = 0.0
	run.rack.anim = 0.0
	run.rack.bonus_volleys = 0
	for slot in WeaponLabConfig.SLOT_COUNT:
		_install_rack_slot(slot, config.builds[slot], false)
	WeaponRack.rebind(run)
	_ensure_panel(host)
	_attached = true
	_sync_live(true, true)
	targets = WeaponLabTargets.new()
	targets.setup(world)
	if scenario != WeaponLabTargets.SCENARIO_DURABLE:
		targets.set_scenario(scenario)
	spawner = WeaponLabSpawner.new()
	spawner.setup(world)
	damage_numbers = WeaponLabDamageNumbers.new()
	world.add_child(damage_numbers)
	damage_numbers.set_enabled(show_damage)
	damage_numbers.watch_world(world)
	if EventBus.weapon_swap_requested.is_connected(_on_swap_requested):
		EventBus.weapon_swap_requested.disconnect(_on_swap_requested)
	EventBus.weapon_swap_requested.connect(_on_swap_requested)
	if EventBus.weave_changed.is_connected(_on_weave_changed):
		EventBus.weave_changed.disconnect(_on_weave_changed)
	EventBus.weave_changed.connect(_on_weave_changed)
	if _world.controller.health != null and safe_mode:
		_world.controller.health.invulnerable_time = maxf(_world.controller.health.invulnerable_time, 1.0)
	_sync_panel_live()
	return true


func detach() -> void:
	if _editor_open or (panel != null and is_instance_valid(panel) and panel.is_open()):
		close_editor()
	if not _attached and _world == null:
		_free_panel()
		return
	if damage_numbers != null and is_instance_valid(damage_numbers):
		damage_numbers.detach()
		damage_numbers.queue_free()
	damage_numbers = null
	if spawner != null:
		spawner.clear()
	spawner = null
	if targets != null:
		targets.clear()
	if _attached:
		_clear_transient_shots()
	if _world != null:
		if _world.step_hook == Callable(self, "_on_world_step"):
			_world.step_hook = _saved_step_hook
		if _world.controller != null and _world.controller.intent_source == _filter:
			_world.controller.intent_source = _saved_intent
		_world._practice = _saved_practice
		_world.running = _saved_running
		if _world.weapon_rack != _saved_world_rack:
			_world.weapon_rack = _saved_world_rack
			if _world.controller != null and _world.controller.weapons != null:
				_world.controller.weapons.bind_rack(_saved_world_rack,
					_run.run_seed if _run != null else 0)
	if EventBus.weapon_swap_requested.is_connected(_on_swap_requested):
		EventBus.weapon_swap_requested.disconnect(_on_swap_requested)
	if EventBus.weave_changed.is_connected(_on_weave_changed):
		EventBus.weave_changed.disconnect(_on_weave_changed)
	if _filter != null:
		_filter.reset_safe_state()
	if WeaveMods.mirror != null and _run != null and _run.rack != null \
			and _run.rack.slots.has(WeaveMods.mirror):
		WeaveMods.mirror = null
	_free_panel()
	_filter = null
	_saved_intent = null
	_world = null
	_run = null
	targets = null
	_attached = false


func open_editor() -> void:
	if not _attached or _editor_open:
		return
	_editor_open = true
	_stop_live_charge()
	if is_inside_tree():
		_saved_tree_paused = get_tree().paused
		get_tree().paused = true
	_saved_running = _world.running
	_saved_physics = _world.is_physics_processing()
	_world.running = false
	_world.set_physics_process(false)
	if _filter != null:
		_filter.blocked = true
	if panel != null:
		panel.open(config, _run.rack.active, scenario, safe_mode)
	_sync_range_controls()
	editor_opened.emit()


func close_editor() -> void:
	if not _editor_open:
		if panel != null and is_instance_valid(panel):
			panel.close()
		return
	_editor_open = false
	if panel != null and is_instance_valid(panel):
		panel.close()
	if _world != null:
		_world.running = _saved_running
		_world.set_physics_process(_saved_physics)
		if _filter != null:
			_filter.release_block()
	if is_inside_tree():
		get_tree().paused = _saved_tree_paused
	editor_closed.emit()


func editor_open() -> bool:
	return _editor_open


func is_attached() -> bool:
	return _attached


func active_rules() -> RuleSet:
	if _run == null or _run.rack == null or config == null:
		return RuleSet.new()
	var slot := clampi(_run.rack.active, 0, WeaponLabConfig.SLOT_COUNT - 1)
	return config.builds[slot].rules()


func apply_build(slot: int, cfg: WeaponLabConfig.BuildConfig) -> Array[String]:
	var errors: Array[String] = []
	if not _attached or _run == null or _world == null:
		errors.append("lab is not attached")
		return errors
	if slot < 0 or slot >= WeaponLabConfig.SLOT_COUNT:
		errors.append("unknown build slot %d" % slot)
		return errors
	errors = WeaponLabConfig.validate_build(cfg)
	if not errors.is_empty():
		return errors
	var copy := cfg.duplicate_config()
	config.builds[slot] = copy
	_install_rack_slot(slot, copy)
	WeaponRack.rebind(_run)
	if slot == _run.rack.active:
		_sync_live(true, true)
	else:
		# Applying a parked slot retires its old owned state through the runtime
		# hook above and drops any live charge/beam state before resuming play.
		_stop_live_charge()
	build_applied.emit(slot)
	if _editor_open:
		close_editor()
	return errors


func swap_active() -> bool:
	if not _attached or _world == null or _run == null or _run.rack == null:
		return false
	if _world.controller == null or _world.controller.weapons == null:
		return false
	var weapons: WeaponSystem = _world.controller.weapons
	var summary := weapons.weave.compact() if weapons.weave != null else ""
	if _editor_open:
		# Editing is paused; an explicit compare click should not wait on a
		# wall-clock cooldown that cannot tick while paused.
		_run.rack.cooldown = 0.0
	if not _run.rack.commit_swap(weapons.fusion, summary):
		return false
	WeaponRack.rebind(_run)
	weapons.swap_volleys = _run.rack.bonus_volleys
	weapons.bind_rack(_run.rack, _run.run_seed)
	_sync_live(false, false)
	_run.rack.announce(1.0)
	_sync_panel_live()
	weapon_swapped.emit(_run.rack.active)
	return true


func reset_arena() -> void:
	if not _attached or _world == null:
		return
	_cancel_charge(&"lab_reset")
	if spawner != null:
		spawner.clear()
	if damage_numbers != null:
		damage_numbers.clear()
	if targets != null:
		targets.clear()
	_world.clear_field()
	_clear_transient_shots()
	_reset_player_for_arena()
	if targets != null:
		targets.reset()
	if damage_numbers != null:
		damage_numbers.watch_world(_world)
	_sync_range_controls()
	arena_reset.emit()


func set_scenario(id: StringName) -> bool:
	if not WeaponLabTargets.SCENARIOS.has(id):
		return false
	scenario = id
	if spawner != null:
		spawner.clear()
	if damage_numbers != null:
		damage_numbers.clear()
	if targets != null:
		targets.set_scenario(id)
	if damage_numbers != null:
		damage_numbers.watch_world(_world)
	_sync_range_controls()
	_sync_panel_live()
	scenario_changed.emit(id)
	return true


func set_safe_mode(enabled: bool) -> void:
	safe_mode = enabled
	if _filter != null:
		_filter.safe_mode = enabled
		if not enabled:
			_filter.reset_safe_state()
	if _attached and _world != null and _world.controller != null and _world.controller.health != null:
		if enabled:
			_world.controller.health.invulnerable_time = maxf(_world.controller.health.invulnerable_time, 1.0)
		else:
			_world.controller.health.invulnerable_time = 0.0
	_sync_panel_live()
	safe_mode_changed.emit(enabled)


func targets_controller() -> WeaponLabTargets:
	return targets


func spawn_enemies(id: StringName, count: int, stationary: bool) -> int:
	if not _attached or spawner == null:
		return 0
	var valid := false
	for entry in WeaponLabSpawner.catalog():
		if StringName(entry.id) == id:
			valid = true
			break
	if not valid or count <= 0:
		return 0
	if scenario != WeaponLabTargets.SCENARIO_EMPTY:
		set_scenario(WeaponLabTargets.SCENARIO_EMPTY)
	var spawned := spawner.spawn(id, count, stationary)
	if damage_numbers != null:
		damage_numbers.watch_world(_world)
	_sync_range_controls()
	if panel != null:
		panel.show_status("Spawned %d / %d enemies. Close the editor to fire." % [spawned, count]
			if spawned > 0 else "Range full. Clear enemies before spawning more.")
	return spawned


func clear_enemies() -> void:
	if not _attached:
		return
	set_scenario(WeaponLabTargets.SCENARIO_EMPTY)
	_clear_transient_shots()
	if panel != null:
		panel.show_status("Range cleared. Select an enemy to spawn, or choose a range scenario.")


func set_damage_numbers(enabled: bool) -> void:
	show_damage = enabled
	if damage_numbers != null:
		damage_numbers.set_enabled(enabled)
	_sync_range_controls()


func _sync_range_controls() -> void:
	if panel != null and panel.range_controls != null:
		panel.range_controls.set_live_count(spawner.live_count() if spawner != null else 0)
		panel.range_controls.set_damage_enabled(show_damage)


# --- Internals -------------------------------------------------------------

func _ensure_panel(host: Node) -> void:
	if panel != null and is_instance_valid(panel):
		return
	panel = WeaponLabPanel.new()
	panel.name = "WeaponLabPanel"
	panel.apply_requested.connect(_on_panel_apply)
	panel.edit_slot_changed.connect(_on_panel_edit_slot)
	panel.swap_requested.connect(_on_panel_swap)
	panel.reset_requested.connect(_on_panel_reset)
	panel.scenario_changed.connect(_on_panel_scenario)
	panel.safe_mode_changed.connect(_on_panel_safe)
	panel.close_requested.connect(close_editor)
	panel.exit_requested.connect(_on_panel_exit)
	panel.spawn_requested.connect(spawn_enemies)
	panel.clear_enemies_requested.connect(clear_enemies)
	panel.damage_numbers_changed.connect(set_damage_numbers)
	panel.set_random_seed(_run.run_seed)
	var host_node: Node = host
	if host_node == null:
		host_node = get_parent() if get_parent() != null else self
	host_node.add_child(panel)


func _free_panel() -> void:
	if panel == null or not is_instance_valid(panel):
		panel = null
		return
	if panel.is_inside_tree():
		panel.queue_free()
	else:
		panel.free()
	panel = null


func _install_rack_slot(slot: int, cfg: WeaponLabConfig.BuildConfig, notify: bool = true) -> void:
	if _run == null or _run.rack == null or cfg == null:
		return
	var previous := _run.rack.slots[slot]
	var build := WeaponLabConfig.build_from_config(cfg, slot)
	_run.rack.slots[slot] = build
	if notify and build_replaced_handler.is_valid():
		build_replaced_handler.call(slot, previous, build)


func _sync_live(apply_bank: bool, reset_shots: bool) -> void:
	if _world == null or _run == null or _run.rack == null:
		return
	if _world.controller == null or _world.controller.weapons == null:
		return
	var active := clampi(_run.rack.active, 0, WeaponLabConfig.SLOT_COUNT - 1)
	var cfg: WeaponLabConfig.BuildConfig = config.builds[active]
	var build: WeaponBuild = _run.rack.slots[active]
	var rules := WeaponLabConfig.rules_for(cfg)
	var weapons: WeaponSystem = _world.controller.weapons
	var receiver: PowerUpReceiver = _world.controller.receiver
	if receiver != null and receiver.bar != null:
		var bar: PowerBar = receiver.bar
		for slot_def in bar.layout.slots:
			if slot_def != null and slot_def.exclusive_group == &"main":
				bar.levels[slot_def.id] = 0
		bar.levels[&"missile"] = 1 if cfg.missile != &"" else 0
		bar.levels[&"speed"] = 0
		bar.levels[&"option"] = 0
		bar.cursor = -1
	_world.apply_swapped_rules(rules)
	_cancel_charge(&"lab_apply" if apply_bank else &"lab_swap")
	WeaveMods.ensure_listening()
	if apply_bank:
		weapons.fusion.adopt(build.absorbed, build.infused)
		WeaveMods.clear_all()
		WeaveMods.mod_queue.clear()
		WeaveMods.mod_cursor = 0
		if not build.recipe.is_empty():
			var ladder: Array[StringName] = []
			ladder.assign(build.recipe)
			WeaveMods.ladder = ladder
		WeaveMods.load_bank(build)
		weapons.swap_volleys = 0
	else:
		WeaveMods.mod_queue.clear()
		WeaveMods.mod_cursor = 0
		WeaveMods.ladder.clear()
		if not build.recipe.is_empty():
			var ladder2: Array[StringName] = []
			ladder2.assign(build.recipe)
			WeaveMods.ladder = ladder2
	EventBus.upgrades_changed.emit(_run.upgrades.duplicate())
	weapons.fusion.observe(cfg.primary, cfg.missile, rules.i("fusion_slots"))
	weapons.weave_view.on_power_lost(true)
	if reset_shots:
		_clear_transient_shots()
	weapons.weave_view.refresh(weapons, _world.ctx)
	build.summary = cfg.summary_label()
	if apply_bank:
		_run.rack.announce(0.0)


func _stop_live_charge() -> void:
	if _world == null or _world.controller == null or _world.controller.weapons == null:
		return
	var weapons: WeaponSystem = _world.controller.weapons
	_cancel_charge(&"lab_interface")
	weapons.stop_beams()
	weapons.accent_model.cancel()
	weapons._drop_accent()


func _cancel_charge(reason: StringName) -> void:
	if _world == null or _world.controller == null:
		return
	if _world.feel != null and _world.feel.kit != null:
		_world.feel.kit.cancel_charge(reason)
	if _world.controller.weapons != null:
		_world.controller.weapons.cancel_charge(reason)


func _clear_transient_shots() -> void:
	if _world == null:
		return
	if _world.feel != null and _world.feel.kit != null:
		_world.feel.kit.cancel_charge(&"lab_reset")
	if _world.controller == null or _world.controller.weapons == null:
		return
	var weapons: WeaponSystem = _world.controller.weapons
	weapons.stop_beams()
	weapons.cancel_charge(&"lab_reset")
	weapons.accent_model.cancel()
	weapons.charge_model.cancel()
	weapons._drop_accent()
	if weapons.missiles != null:
		weapons.missiles.clear()
	for ring in weapons.ripples:
		if ring.vfx_handle > 0:
			VFX.stop(ring.vfx_handle)
	weapons.ripples.clear()
	weapons.payloads.clear()
	weapons.weave_sim.reset()
	weapons.weave_view.on_power_lost(true)
	weapons.swap_volleys = 0
	if _world.bullets != null:
		_world.bullets.clear()


func _reset_player_for_arena() -> void:
	if _world == null:
		return
	var controller := _world.controller
	if _world.player != null:
		_world.player.position = PlayerController.SPAWN_POINT
		_world.player.visible = true
	_world.ctx.player_pos = PlayerController.SPAWN_POINT
	if controller != null:
		controller.alive = true
		controller.can_respawn = true
		controller.dash_time = 0.0
		if controller.health != null:
			controller.health.is_dead = false
			controller.health.hp = controller.health.max_hp
			controller.health.invulnerable_time = 1.0 if safe_mode else 0.0
		if controller.hitbox != null and _world.combat != null and not controller.hitbox.is_attached():
			controller.hitbox.attach(_world.combat)
	if safe_mode:
		_world.lives = maxi(_world.lives, _initial_lives)
	if controller != null and controller.receiver != null and controller.receiver.bar != null:
		controller.receiver.announce()


func _on_world_step(dt: float, _alive: int) -> void:
	if not _attached or _editor_open:
		return
	if targets != null:
		targets.tick(dt)
	if spawner != null:
		spawner.tick(dt)
	if damage_numbers != null:
		damage_numbers.watch_world(_world)
		damage_numbers.tick(dt)


func _on_swap_requested() -> void:
	if not _attached or _editor_open or not handle_swap_requests:
		return
	swap_active()


func _on_weave_changed(summary: String, _ids: PackedStringArray, _combo: StringName) -> void:
	if not _attached or _run == null or _run.rack == null:
		return
	var build := _run.rack.current()
	if build != null:
		build.summary = summary


func _on_panel_apply(slot: int, cfg: WeaponLabConfig.BuildConfig) -> void:
	var errors := apply_build(slot, cfg)
	if not errors.is_empty() and panel != null and is_instance_valid(panel):
		panel.show_status("FIX BEFORE APPLY:\n" + WeaponLabConfig.join_errors(errors))


func _on_panel_edit_slot(_slot: int) -> void:
	pass


func _on_panel_swap() -> void:
	if swap_active():
		_sync_panel_live()
		if panel != null and is_instance_valid(panel):
			panel.show_status("Active gun swapped to %s. Apply edits to fire them." % WeaponLabConfig.slot_label(_run.rack.active))
	elif panel != null and is_instance_valid(panel):
		panel.show_status("Swap cooling down — wait a moment, or close the editor to play.")


func _on_panel_reset() -> void:
	reset_arena()
	if panel != null and is_instance_valid(panel):
		panel.show_status("Arena reset. Selected builds and fusion stay equipped.")


func _on_panel_scenario(id: StringName) -> void:
	set_scenario(id)


func _on_panel_safe(enabled: bool) -> void:
	set_safe_mode(enabled)


func _on_panel_exit() -> void:
	if _editor_open:
		close_editor()
	exit_requested.emit()


func _sync_panel_live() -> void:
	if panel == null or not is_instance_valid(panel) or _run == null or _run.rack == null:
		return
	panel.set_live_state(_run.rack.active, scenario, safe_mode)
	_sync_range_controls()
