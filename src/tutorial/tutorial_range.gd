class_name TutorialRange
extends Node
## Training run layered on the first sector. Holds the stage director with
## GameWorld.step_hook, puts up one safe practice target or shot per step, and
## advances only when TutorialFlow sees the real action. Skip or completion
## drops the player into region 1 and remembers the run on the profile.

signal finished(completed: bool)

const DART: EnemyDef = preload("res://data/enemies/dart.tres")
const ROUND: BulletDef = preload("res://data/bullets/enemy_round.tres")
const DRONE_POS := Vector2(860, 360)
const SHOT_SPEED := 80.0
## Removed before a dash can carry the ship into the practice shot.
const CULL_RADIUS := 24.0
const MOVE_DISTANCE := 48.0
const OUTRO_S := 1.3
const PRACTICE_HP := 40.0

var running := false
var flow := TutorialFlow.new()
var banner: TutorialBanner
var _world: GameWorld
var _layout: PowerBarDef
var _filter: TutorialIntent
var _saved_intent: Variant
var _drone: Entity
var _mod_slot: PowerSlotDef
var _shield_slot: PowerSlotDef
var _word_id := -1
var _engine: TypingEngine
var _latch := ""
var _parry_base := 0
var _charge_base := 0
var _origin := Vector2.ZERO
var _saw_q := false
var _saw_e := false
var _closing := false
var _outro := 0.0
var _done := false


func attach(world: GameWorld, layout: PowerBarDef) -> void:
	_world = world
	_layout = layout
	_mod_slot = TutorialCatalog.first_mod_slot(layout)
	_shield_slot = layout.get_slot(&"shield") if layout != null else null
	running = true
	flow.start(TutorialCatalog.steps(), 0.0)
	_wrap_intent()
	_build_banner()
	world.step_hook = _hold
	_enter_step()


func _exit_tree() -> void:
	if EventBus.power_activated.is_connected(_on_power):
		EventBus.power_activated.disconnect(_on_power)
	if _world != null and _world.step_hook == _hold:
		_world.step_hook = Callable()
	if _world != null and _world.controller != null and _filter != null:
		if _world.controller.intent_source == _filter:
			_world.controller.intent_source = _saved_intent
	if EventBus.pause_toggled.is_connected(_on_pause_banner):
		EventBus.pause_toggled.disconnect(_on_pause_banner)
	if banner != null and is_instance_valid(banner):
		banner.queue_free()
		banner = null
	running = false


func skip() -> void:
	if _done:
		return
	if flow.status == TutorialFlow.ACTIVE:
		flow.skip()
	_release(false)


func _hold(dt: float, _alive: int) -> void:
	if _done or _world == null or _world.controller == null:
		return
	_freeze_typing_clock()
	if _closing:
		_outro -= dt
		if _outro <= 0.0:
			_release(flow.completed())
		return
	_guard_player()
	_practice(dt)
	var now := _world.ctx.time
	if _latch != "" and flow.note(_latch, now):
		_latch = ""
		if flow.finished():
			_begin_outro()
		else:
			_enter_step()


func _begin_outro() -> void:
	_closing = true
	_outro = OUTRO_S
	_clear_practice()
	if banner != null:
		banner.listen = ""
		var title := "TRAINING COMPLETE" if flow.completed() else "TRAINING SKIPPED"
		banner.show_message(title, "Region 1 is live. The same inputs still work.")


func _enter_step() -> void:
	_clear_practice()
	_latch = ""
	_saw_q = false
	_saw_e = false
	var step := flow.current()
	if step.is_empty():
		_begin_outro()
		return
	var id := String(step.get("id", ""))
	if _filter != null:
		_filter.freeze_move = id == "type" or id == "stage"
		_filter.freeze_fire = id == "type" or id == "stage"
	if banner != null:
		banner.listen = "type" if id == "type" else ("tabs" if id == "stage" else "")
		banner.show_step(flow.step_number(), flow.step_count(), String(step.get("title", "")), _body(step), id == "type")
	_origin = _world.player.position if _world.player != null else Vector2.ZERO
	if _world.feel != null:
		_parry_base = int(_world.feel.kit.parry.stats().get("parries", 0))
		_charge_base = _world.feel.kit.charge_shots
	var practice := String(step.get("practice", ""))
	if practice == "drone" or practice == "shoot" or practice == "charge":
		_spawn_drone(practice == "shoot")
	elif practice == "mod":
		_highlight(_mod_slot)
	elif practice == "shield":
		_highlight(_shield_slot)
	elif practice == "type":
		_arm_word()


func _body(step: Dictionary) -> String:
	var id := String(step.get("id", ""))
	if id == "mod":
		return InputGlyphs.format(TutorialCatalog.mod_step_body(_mod_slot))
	if id == "shield":
		return InputGlyphs.format(TutorialCatalog.shield_step_body(_shield_slot))
	return InputGlyphs.format(String(step.get("body", "")))


func _practice(_dt: float) -> void:
	var id := String(flow.current().get("id", ""))
	match id:
		"move":
			if _world.player != null and _world.player.position.distance_to(_origin) >= MOVE_DISTANCE:
				_latch = "moved"
		"shoot":
			if _drone == null or not is_instance_valid(_drone) or _drone.dead:
				_latch = "target_down"
		"dash":
			if _world.controller.dash_time > 0.0 or _world.controller.last_intent.dash:
				_latch = "dashed"
		"swap":
			if _world.controller.last_intent.swap:
				_latch = "swapped"
		"parry":
			_tick_parry()
		"charge":
			if _world.feel != null and _world.feel.kit.charge_shots > _charge_base:
				_latch = "charged"
		"type":
			_show_word()
		_:
			pass


func _tick_parry() -> void:
	if _world.feel != null and int(_world.feel.kit.parry.stats().get("parries", 0)) > _parry_base:
		_latch = "parried"
		_world.bullets.clear(BulletField.Team.ENEMY)
		return
	_cull_shots()
	var pool: BulletPool = _world.bullets.pools[BulletField.Team.ENEMY]
	if pool.count == 0:
		_spawn_shot()


func _spawn_shot() -> void:
	var start := Vector2(1040, 150)
	_world.bullets.spawn(ROUND, start, Vector2(-SHOT_SPEED, 0), BulletField.Team.ENEMY)


func _cull_shots() -> void:
	if _world.player == null:
		return
	var pool: BulletPool = _world.bullets.pools[BulletField.Team.ENEMY]
	var origin := _world.player.position
	var i := pool.count - 1
	while i >= 0:
		if pool.pos[i].distance_to(origin) < CULL_RADIUS or pool.pos[i].x < 20.0:
			pool.remove(i)
		i -= 1


func _spawn_drone(fragile: bool) -> void:
	_world.spawn_extra(DART, DRONE_POS)
	if _world.ctx.enemies.is_empty():
		return
	var drone := _world.ctx.enemies[_world.ctx.enemies.size() - 1] as Entity
	if drone == null:
		return
	_drone = drone
	drone.position = DRONE_POS
	drone.set_meta(&"tutorial_drone", true)
	var mover := drone.get_component(Mover) as Mover
	if mover != null:
		mover.held = true
	var hitbox := drone.get_component(Hitbox) as Hitbox
	if hitbox != null:
		hitbox.contact_damage = false
	var health := drone.health()
	if health != null and not fragile:
		health.max_hp = PRACTICE_HP
		health.hp = PRACTICE_HP


func _highlight(slot: PowerSlotDef) -> void:
	if slot == null or _world.controller == null or _world.controller.receiver == null:
		return
	var bar := _world.controller.receiver.bar
	var at := bar.layout.index_of(slot.id)
	if at < 0:
		return
	bar.cursor = at
	_world.controller.receiver.announce()


func _arm_word() -> void:
	_engine = TypingEngine.new()
	_word_id = _engine.add_target("pew")
	_show_word()


func _show_word() -> void:
	if banner == null or _engine == null or _word_id < 0:
		return
	banner.set_word(_engine.text(_word_id).to_upper(), _engine.progress(_word_id))


func _guard_player() -> void:
	var id := String(flow.current().get("id", ""))
	var health := _world.controller.health
	if health == null:
		return
	# Parry only resolves while the ship is vulnerable, so that step stays open
	# and the practice shot is culled before it can connect.
	if id == "parry":
		health.invulnerable_time = 0.0
	else:
		health.invulnerable_time = 1.0


func _freeze_typing_clock() -> void:
	var typing := _world.typing
	if typing != null:
		typing._stage_clock = 0.0


func _on_power(slot_id: StringName, _level: int, _at: Vector2) -> void:
	var id := String(flow.current().get("id", ""))
	if id == "mod" and _mod_slot != null and slot_id == _mod_slot.id:
		_latch = "mod_bought"
	elif id == "shield" and slot_id == &"shield":
		_latch = "shield_bought"


func _on_letter(ch: String) -> void:
	if _engine == null or _word_id < 0:
		return
	var result: Dictionary = _engine.feed(ch)
	_show_word()
	if bool(result.get("completed", false)):
		_latch = "typed"


func _on_tab(direction: int) -> void:
	if direction < 0:
		_saw_q = true
	else:
		_saw_e = true
	if _saw_q and _saw_e:
		_latch = "stage_tabs"


func _wrap_intent() -> void:
	if _world.controller == null:
		return
	_saved_intent = _world.controller.intent_source
	_filter = TutorialIntent.new()
	_filter.inner = _saved_intent
	_world.controller.intent_source = _filter


func _build_banner() -> void:
	var ui := _ui()
	if ui == null:
		return
	banner = TutorialBanner.new()
	banner.name = "TutorialBanner"
	ui.add_child(banner)
	banner.skip_pressed.connect(skip)
	banner.letter_typed.connect(_on_letter)
	banner.tab_pressed.connect(_on_tab)
	if not EventBus.power_activated.is_connected(_on_power):
		EventBus.power_activated.connect(_on_power)
	if not EventBus.pause_toggled.is_connected(_on_pause_banner):
		EventBus.pause_toggled.connect(_on_pause_banner)


func _ui() -> Node:
	var main := _world.get_parent() if _world != null else null
	if main == null:
		return null
	return main.get_node_or_null("UI")


func _on_pause_banner(paused: bool) -> void:
	if banner != null and is_instance_valid(banner):
		banner.visible = not paused


func _clear_practice() -> void:
	if _drone != null and is_instance_valid(_drone) and not _drone.dead:
		if _world != null and _world.ctx != null:
			_world.ctx.enemies.erase(_drone)
		_drone.despawn()
	_drone = null
	if _world != null and _world.bullets != null:
		_world.bullets.clear(BulletField.Team.ENEMY)


func _release(completed: bool) -> void:
	if _done:
		return
	_done = true
	running = false
	_clear_practice()
	if _world != null:
		if _world.step_hook == _hold:
			_world.step_hook = Callable()
		if _world.controller != null:
			if _filter != null and _world.controller.intent_source == _filter:
				_world.controller.intent_source = _saved_intent
			if _world.controller.health != null:
				_world.controller.health.invulnerable_time = 2.0
	if EventBus.power_activated.is_connected(_on_power):
		EventBus.power_activated.disconnect(_on_power)
	if EventBus.pause_toggled.is_connected(_on_pause_banner):
		EventBus.pause_toggled.disconnect(_on_pause_banner)
	if banner != null:
		banner.queue_free()
		banner = null
	finished.emit(completed)


class TutorialIntent:
	extends RefCounted
	var inner: Variant
	var freeze_move := false
	var freeze_fire := false

	func read(world: WorldContext, can_activate: bool) -> PlayerIntent:
		var intent := PlayerIntent.new()
		if inner != null and inner.has_method("read"):
			var raw: Variant = inner.call("read", world, can_activate)
			if raw is PlayerIntent:
				intent = raw as PlayerIntent
		if freeze_move:
			intent.move = Vector2.ZERO
		if freeze_fire:
			intent.fire = false
		return intent
