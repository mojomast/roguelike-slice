class_name ChargeWiring
extends RefCounted

signal stage_changed(event: Dictionary)
signal charge_cancelled(event: Dictionary)

const DEFAULT_STAGES: ChargeStageDef = preload("res://data/charge/default_stages.tres")
const LEGACY_AUTO_COMPLETE_STAGE := 2
const STAGE_META_KEYS: Array[StringName] = [&"charge_stage_def", &"charge_stages"]

var model := ChargeStageModel.new(DEFAULT_STAGES)
var weapon_definitions: Dictionary = {}
var last_payload: Dictionary = {}
var last_cancel: Dictionary = {}

var _input_held := false
var _blocked_until_release := false


func set_weapon_stages(weapon_id: StringName, definition: ChargeStageDef) -> void:
	if definition == null:
		weapon_definitions.erase(weapon_id)
	else:
		weapon_definitions[weapon_id] = definition


func stages_for(weapon: WeaponDef) -> ChargeStageDef:
	if weapon == null:
		return null
	if weapon_definitions.has(weapon.id):
		return weapon_definitions[weapon.id] as ChargeStageDef
	for key: StringName in STAGE_META_KEYS:
		if not weapon.has_meta(key):
			continue
		var candidate: Variant = weapon.get_meta(key)
		if candidate is ChargeStageDef:
			return candidate as ChargeStageDef
	return null


func tick(dt: float, fire_held: bool, charge_held: bool, definition: ChargeStageDef,
		mode: ChargeStageModel.Mode, legacy_auto_complete: bool = false) -> Dictionary:
	last_payload = {}
	if definition == null:
		if model.is_charging():
			cancel(&"weapon")
		_input_held = false
		_blocked_until_release = false
		return {}
	if model.definition != definition or model.mode != mode:
		if model.is_charging():
			cancel(&"weapon")
		model.configure(definition, mode)
	var effective_held := charge_held if mode == ChargeStageModel.Mode.AUTO_FIRE else fire_held
	if not effective_held:
		_input_held = false
		_blocked_until_release = false
		if model.is_charging():
			return _release()
		return {}
	if _blocked_until_release:
		_input_held = true
		return {}
	_input_held = true
	var events := model.hold(dt, fire_held, charge_held)
	for event: Dictionary in events:
		stage_changed.emit(event)
	if legacy_auto_complete and model.current_stage() >= LEGACY_AUTO_COMPLETE_STAGE:
		_blocked_until_release = true
		return _release()
	return {}


func cancel(reason: StringName) -> Dictionary:
	last_payload = {}
	last_cancel = model.cancel(reason)
	_blocked_until_release = _input_held
	if bool(last_cancel.get("cancelled", false)):
		charge_cancelled.emit(last_cancel)
	return last_cancel


func _release() -> Dictionary:
	last_payload = model.release()
	return last_payload


static func intent_auto_fire(source: Variant) -> bool:
	if source is HumanIntent:
		var human := source as HumanIntent
		return Settings.instance().auto_fire if human.follow_settings else human.auto_fire
	if source != null:
		var value: Variant = source.get("auto_fire")
		if value != null:
			return bool(value)
	return true
