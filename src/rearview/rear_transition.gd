class_name RearTransition
extends RefCounted

signal control_authority_changed(rear_mode_active: bool)
signal phase_changed(next_phase: int)

const ENTER_DURATION_S: float = 0.8
const EXIT_DURATION_S: float = 0.65
const REDUCED_ENTER_DURATION_S: float = 0.12
const REDUCED_EXIT_DURATION_S: float = 0.12
const INVULNERABILITY_GRACE_S: float = 0.3
const STEERING_THRESHOLD: float = 0.2
const PHASE_EPSILON: float = 0.0000001

enum Phase { IDLE, ENTER, ACTIVE, EXIT, DONE }

var phase: Phase = Phase.IDLE
var phase_elapsed: float = 0.0
var camera_blend: float = 0.0
var reduced_motion: bool = false
var rear_control_active: bool = false
var enter_authority_count: int = 0
var exit_authority_count: int = 0
var bank_pose: StringName = &"ship_rear"
var grace_remaining: float = 0.0
var _ship_input: Vector2 = Vector2.ZERO
var _exit_after_enter: bool = false


func start(p_reduced_motion: bool = false) -> bool:
	if phase != Phase.IDLE:
		return false
	reduced_motion = p_reduced_motion
	phase_elapsed = 0.0
	camera_blend = 0.0
	rear_control_active = false
	enter_authority_count = 0
	exit_authority_count = 0
	grace_remaining = 0.0
	_exit_after_enter = false
	_set_phase(Phase.ENTER)
	return true


func request_exit() -> bool:
	if phase == Phase.ENTER:
		_exit_after_enter = true
		return true
	if phase != Phase.ACTIVE:
		return false
	_set_phase(Phase.EXIT)
	return true


func tick(dt: float) -> void:
	if dt <= 0.0:
		return
	grace_remaining = maxf(0.0, grace_remaining - dt)
	var remaining: float = dt
	var transitions: int = 0
	while remaining > 0.0 and transitions < 3:
		if phase != Phase.ENTER and phase != Phase.EXIT:
			break
		var duration: float = phase_duration()
		var needed: float = maxf(0.0, duration - phase_elapsed)
		var consumed: float = minf(remaining, needed)
		phase_elapsed += consumed
		remaining -= consumed
		_update_camera_blend()
		if phase_elapsed + PHASE_EPSILON < duration:
			break
		_complete_phase()
		transitions += 1


func set_ship_input(input: Vector2) -> void:
	_ship_input = input.limit_length(1.0)
	bank_pose = &"ship_rear"
	if reduced_motion:
		return
	if _ship_input.x < -STEERING_THRESHOLD:
		bank_pose = &"ship_bank_left"
	elif _ship_input.x > STEERING_THRESHOLD:
		bank_pose = &"ship_bank_right"
	elif _ship_input.y > STEERING_THRESHOLD:
		bank_pose = &"ship_pitch_up"
	elif _ship_input.y < -STEERING_THRESHOLD:
		bank_pose = &"ship_pitch_down"


func is_invulnerable() -> bool:
	return phase == Phase.ENTER or phase == Phase.EXIT or grace_remaining > 0.0


func is_simplified_transition() -> bool:
	return reduced_motion


func transition_style() -> StringName:
	return &"crossfade" if reduced_motion else &"camera_blend"


func phase_duration() -> float:
	match phase:
		Phase.ENTER:
			return REDUCED_ENTER_DURATION_S if reduced_motion else ENTER_DURATION_S
		Phase.EXIT:
			return REDUCED_EXIT_DURATION_S if reduced_motion else EXIT_DURATION_S
		_:
			return 0.0


func _set_phase(next_phase: Phase) -> void:
	phase = next_phase
	phase_elapsed = 0.0
	_update_camera_blend()
	phase_changed.emit(int(phase))


func _update_camera_blend() -> void:
	var duration: float = phase_duration()
	var t: float = 1.0 if duration <= 0.0 else clampf(phase_elapsed / duration, 0.0, 1.0)
	var eased: float = t if reduced_motion else t * t * (3.0 - 2.0 * t)
	if phase == Phase.ENTER:
		camera_blend = eased
	elif phase == Phase.EXIT:
		camera_blend = 1.0 - eased
	elif phase == Phase.ACTIVE:
		camera_blend = 1.0
	else:
		camera_blend = 0.0


func _complete_phase() -> void:
	if phase == Phase.ENTER:
		phase = Phase.ACTIVE
		phase_elapsed = 0.0
		camera_blend = 1.0
		grace_remaining = INVULNERABILITY_GRACE_S
		rear_control_active = true
		enter_authority_count += 1
		phase_changed.emit(int(phase))
		control_authority_changed.emit(true)
		if _exit_after_enter:
			_exit_after_enter = false
			_set_phase(Phase.EXIT)
	elif phase == Phase.EXIT:
		phase = Phase.DONE
		phase_elapsed = 0.0
		camera_blend = 0.0
		grace_remaining = INVULNERABILITY_GRACE_S
		rear_control_active = false
		exit_authority_count += 1
		phase_changed.emit(int(phase))
		control_authority_changed.emit(false)
