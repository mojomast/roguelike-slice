class_name TutorialRange
extends Node
## Training run inside the sandbox sector. Holds the stage director with
## GameWorld.step_hook, lets TutorialDrills arm each lesson and report its
## real outcome, and advances TutorialFlow on that outcome only. The pause
## menu can skip or replay a lesson, or end training. RunController decides
## what follows (a fresh region-1 run or the title).

signal finished(completed: bool)

const OUTRO_S := 1.3

var running := false
var flow := TutorialFlow.new()
var drills := TutorialDrills.new()
var banner: TutorialBanner
## True when only some lessons were asked for (a How to Play drill).
var drill := false
var _world: GameWorld
var _filter: TutorialIntent
var _saved_intent: Variant
var _latch := ""
var _closing := false
var _outro := 0.0
var _done := false
var _body_key := ""


func attach(world: GameWorld, layout: PowerBarDef, lessons: PackedStringArray = PackedStringArray(),
		run: RunState = null, registry: UpgradeRegistry = null) -> void:
	_world = world
	drill = not lessons.is_empty()
	drills.setup(world, run, registry, layout)
	running = true
	flow.start(TutorialCatalog.steps_for(lessons), world.ctx.time)
	_wrap_intent()
	_build_banner()
	world.step_hook = _hold
	_enter_step()


func _exit_tree() -> void:
	drills.clear()
	_unhook()
	if banner != null and is_instance_valid(banner):
		banner.queue_free()
		banner = null
	running = false


## Ends training now. RunController moves on from `finished`.
func skip() -> void:
	if _done:
		return
	if flow.status == TutorialFlow.ACTIVE:
		flow.skip()
	_release(false)


func skip_lesson() -> void:
	if _done or _closing or _world == null:
		return
	_latch = ""
	if flow.skip_step(_world.ctx.time):
		_after_step()


func replay_lesson() -> void:
	if _done or _closing or _world == null:
		return
	_latch = ""
	if flow.replay_step(_world.ctx.time):
		_enter_step()


func passed_lessons() -> PackedStringArray:
	return flow.passed_ids()


func current_lesson() -> String:
	return flow.current_id()


func _hold(dt: float, _alive: int) -> void:
	if _done or _world == null or _world.controller == null:
		return
	if _closing:
		_outro -= dt
		if _outro <= 0.0:
			_release(flow.completed())
		return
	var event := drills.tick(dt)
	if event != "":
		_latch = event
	if _latch != "" and flow.note(_latch, _world.ctx.time):
		_latch = ""
		EventBus.sound_requested.emit("ui_confirm", 1.25)
		if banner != null:
			banner.flash_pass()
		_after_step()
		return
	_refresh_body()


func _after_step() -> void:
	if flow.finished():
		_begin_outro()
	else:
		_enter_step()


func _begin_outro() -> void:
	_closing = true
	_outro = OUTRO_S
	drills.clear()
	if banner != null:
		banner.listen = ""
		var title := "TRAINING COMPLETE" if flow.completed() else "TRAINING SKIPPED"
		banner.show_message(title, "%d / %d lessons passed. The same inputs work in every run." % [
			flow.passed_ids().size(), flow.step_count()])


func _enter_step() -> void:
	_latch = ""
	var step := flow.current()
	if step.is_empty():
		_begin_outro()
		return
	var id := String(step.get("id", ""))
	drills.arm(id)
	if _filter != null:
		_filter.freeze_move = id == "stage"
		_filter.freeze_fire = id == "stage"
	if banner != null:
		banner.world = _world
		banner.ship = _world.player
		banner.hud = _hud()
		banner.listen = "tabs" if id == "stage" else ("swap" if id == "swap" and not drills.swap.uses_rack else "")
		banner.show_step(flow.step_number(), flow.step_count(), flow.passed_ids().size())
		banner.cue = TutorialCues.build(drills)
	_body_key = _cue_key()


func _refresh_body() -> void:
	if banner != null:
		banner.set_typing(_world.typing != null and _world.typing.is_active())
	var key := _cue_key()
	if key == _body_key or banner == null:
		return
	_body_key = key
	banner.cue = TutorialCues.build(drills)


func _cue_key() -> String:
	return "%s:%d:%d:%s" % [drills.id, drills.phase, drills.words, InputGlyphs.device]


func _hud() -> Hud:
	var main := _world.get_parent() if _world != null else null
	var ui := main.get_node_or_null("UI") if main != null else null
	if ui == null:
		return null
	return ui.get_node_or_null("HUD") as Hud


func _release(completed: bool) -> void:
	if _done:
		return
	_done = true
	running = false
	drills.clear()
	_unhook()
	if _world != null and _world.controller != null and _world.controller.health != null:
		_world.controller.health.invulnerable_time = 2.0
	if banner != null:
		banner.queue_free()
		banner = null
	finished.emit(completed)


func _unhook() -> void:
	if _world != null:
		if _world.step_hook == _hold:
			_world.step_hook = Callable()
		if _world.controller != null and _filter != null and _world.controller.intent_source == _filter:
			_world.controller.intent_source = _saved_intent
	if EventBus.pause_toggled.is_connected(_on_pause_banner):
		EventBus.pause_toggled.disconnect(_on_pause_banner)


func _wrap_intent() -> void:
	if _world.controller == null:
		return
	_saved_intent = _world.controller.intent_source
	_filter = TutorialIntent.new()
	_filter.inner = _saved_intent
	_world.controller.intent_source = _filter


func _build_banner() -> void:
	var main := _world.get_parent() if _world != null else null
	var ui := main.get_node_or_null("UI") if main != null else null
	if ui == null:
		return
	banner = TutorialBanner.new()
	banner.name = "TutorialBanner"
	ui.add_child(banner)
	banner.tab_pressed.connect(drills.on_tab)
	banner.swap_pressed.connect(drills.on_swap_pressed)
	if not EventBus.pause_toggled.is_connected(_on_pause_banner):
		EventBus.pause_toggled.connect(_on_pause_banner)


func _on_pause_banner(paused: bool) -> void:
	if banner != null and is_instance_valid(banner):
		banner.visible = not paused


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
