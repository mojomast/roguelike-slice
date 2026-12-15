extends Node2D

const MODE_SCENE = preload("res://src/rearview/rear_view_mode.tscn")
const SNAPSHOT_SCRIPT = preload("res://src/rearview/run_snapshot.gd")
const SAMPLE_SEED: int = 73021
const LABEL_POSITION := Vector2(24.0, 20.0)
const LABEL_TEXT: String = "REAR VIEW DEV  |  WASD / arrows: fly  |  deterministic 40 s loop"

var _mode: RearViewMode = null


func _ready() -> void:
	_start_section()
	if DisplayServer.get_name() != "headless":
		var label := Label.new()
		label.text = LABEL_TEXT
		label.position = LABEL_POSITION
		add_child(label)


func _physics_process(_delta: float) -> void:
	if _mode == null:
		return
	var input := Vector2(
		float(Input.is_physical_key_pressed(KEY_RIGHT) or Input.is_physical_key_pressed(KEY_D)) \
			- float(Input.is_physical_key_pressed(KEY_LEFT) or Input.is_physical_key_pressed(KEY_A)),
		float(Input.is_physical_key_pressed(KEY_UP) or Input.is_physical_key_pressed(KEY_W)) \
			- float(Input.is_physical_key_pressed(KEY_DOWN) or Input.is_physical_key_pressed(KEY_S))
	)
	_mode.set_intent(input)
	_mode.step(RailSpace.FIXED_DT)
	if _mode.is_finished():
		_mode.finish()
		_start_section()


func _start_section() -> void:
	if is_instance_valid(_mode):
		remove_child(_mode)
		_mode.queue_free()
	_mode = MODE_SCENE.instantiate() as RearViewMode
	add_child(_mode)
	_mode.begin(SNAPSHOT_SCRIPT.new(sample_snapshot()), SAMPLE_SEED)


static func sample_snapshot() -> Dictionary:
	return {
		"schema_version": SNAPSHOT_SCRIPT.SCHEMA_VERSION,
		"transaction_id": "rear-dev-loop",
		"sector_id": &"level_1",
		"simulation_tick": 0,
		"authoritative_time": 0.0,
		"weapon_slots": [
			{"id": &"speed", "level": 1, "weapon_id": &"standard", "cooldown": 0.0},
			{"id": &"laser", "level": 1, "weapon_id": &"rail", "cooldown": 0.2},
		],
		"fusion": {"essences": [&"burn", &"pierce"], "active_recipe": &"sun_lance", "ignited": true},
		"health": {"lives": 3, "current": 8, "shield": 1, "alive": true, "invulnerability": 0.0},
		"score": {"total": 0, "chain": 0, "multiplier": 1.0, "unbanked_mode_score": 0},
		"inventory": {"capsules": 0, "cursor": 0, "upgrades": [], "relics": [], "scrap": 0},
		"persistent_modifiers": {
			"rules": {"damage_mult": 1.0, "fire_rate_mult": 1.0},
			"difficulty": &"normal",
			"reduced_motion": false,
		},
		"run_seed": SAMPLE_SEED,
		"cooldowns": {"slots": {"speed": 0.0, "laser": 0.2}, "fusion_procs": {}},
		"music_position": 0.0,
	}
