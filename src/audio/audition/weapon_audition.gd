extends Node
## Dev scene for auditioning modular weapon audio (EVO-AUD-4).
## Builds its UI in code, loads WAV layers from `wav_directory` and plays the
## AuditionPlan while showing voice counts and a peak/clip meter. Headless runs
## are a no-op (no audio device, UI or players).

@export var wav_directory: String = "res://assets/audio/weapons"
@export var default_weapon: String = "mirror_engine"
@export var default_scenario: String = "single"
@export var default_charge_stage: int = 0
@export var default_seed: int = 7
@export var player_pool_size: int = 24

const SAMPLE_RATE := 44100
const WEAPON_IDS := [
	"mirror_engine", "solar_lance", "graviton_well", "chrono_fracture",
]
const MODIFIER_IDS := [
	"split", "ricochet", "pierce", "chain", "homing", "returning", "perfect_reflect",
]
const SCENARIO_IDS := ["single", "rapid_fire", "compare", "dense_combat"]

var _weapon_picker: OptionButton
var _modifier_checks: Dictionary = {}
var _charge_picker: OptionButton
var _scenario_picker: OptionButton
var _dir_edit: LineEdit
var _seed_spin: SpinBox
var _play_button: Button
var _voices_label: Label
var _stats_label: Label
var _peak_bar: ProgressBar
var _peak_label: Label
var _players: Array[AudioStreamPlayer] = []
var _next_player := 0
var _streams: Dictionary = {}
var _report: Dictionary = {}
var _events: Array = []
var _event_index := 0
var _playback_t := 0.0
var _playing := false
var _peak_linear := 0.0
var _clipped := 0


func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		set_process(false)
		return
	_build_ui()
	_build_players()
	_refresh()


func _process(delta: float) -> void:
	if not _playing:
		return
	_playback_t += delta
	while _event_index < _events.size() and float(_events[_event_index]["t"]) <= _playback_t:
		var event: Dictionary = _events[_event_index]
		_trigger_event(event)
		_event_index += 1
	_update_voice_label()
	var duration := float(_report.get("duration", 1.2))
	if _playback_t >= duration and _event_index >= _events.size():
		_playing = false
		_update_voice_label(int(_report.get("max_voices", 0)))


func _build_ui() -> void:
	var panel := PanelContainer.new()
	panel.position = Vector2(20.0, 20.0)
	panel.custom_minimum_size = Vector2(560.0, 0.0)
	add_child(panel)
	var box := VBoxContainer.new()
	panel.add_child(box)

	var weapon_row := _row(box, "Weapon")
	_weapon_picker = OptionButton.new()
	for id in WEAPON_IDS:
		_weapon_picker.add_item(String(id))
	_weapon_picker.select(maxi(WEAPON_IDS.find(default_weapon), 0))
	_weapon_picker.item_selected.connect(_on_picker_changed)
	weapon_row.add_child(_weapon_picker)

	var mod_title := Label.new()
	mod_title.text = "Modifier accents"
	box.add_child(mod_title)
	var mod_flow := HFlowContainer.new()
	box.add_child(mod_flow)
	for id in MODIFIER_IDS:
		var check := CheckBox.new()
		check.text = String(id)
		check.toggled.connect(_on_check_toggled)
		mod_flow.add_child(check)
		_modifier_checks[String(id)] = check

	var charge_row := _row(box, "Charge stage")
	_charge_picker = OptionButton.new()
	for stage in AuditionPlan.MAX_CHARGE_STAGE + 1:
		_charge_picker.add_item(str(stage))
	_charge_picker.select(clampi(default_charge_stage, 0, AuditionPlan.MAX_CHARGE_STAGE))
	_charge_picker.item_selected.connect(_on_picker_changed)
	charge_row.add_child(_charge_picker)

	var scenario_row := _row(box, "Scenario")
	_scenario_picker = OptionButton.new()
	for scenario in SCENARIO_IDS:
		_scenario_picker.add_item(String(scenario))
	_scenario_picker.select(maxi(SCENARIO_IDS.find(default_scenario), 0))
	_scenario_picker.item_selected.connect(_on_picker_changed)
	scenario_row.add_child(_scenario_picker)

	var seed_row := _row(box, "Seed")
	_seed_spin = SpinBox.new()
	_seed_spin.min_value = 0.0
	_seed_spin.max_value = 2147483647.0
	_seed_spin.rounded = true
	_seed_spin.value = float(default_seed)
	_seed_spin.value_changed.connect(_on_spin_changed)
	seed_row.add_child(_seed_spin)

	var dir_row := _row(box, "WAV directory")
	_dir_edit = LineEdit.new()
	_dir_edit.text = wav_directory
	_dir_edit.custom_minimum_size = Vector2(360.0, 0.0)
	_dir_edit.text_changed.connect(_on_text_changed)
	dir_row.add_child(_dir_edit)

	_play_button = Button.new()
	_play_button.text = "Play plan"
	_play_button.pressed.connect(_on_play_pressed)
	box.add_child(_play_button)

	_voices_label = Label.new()
	box.add_child(_voices_label)
	_stats_label = Label.new()
	box.add_child(_stats_label)
	_peak_bar = ProgressBar.new()
	_peak_bar.min_value = 0.0
	_peak_bar.max_value = 1.0
	_peak_bar.show_percentage = false
	_peak_bar.custom_minimum_size = Vector2(480.0, 18.0)
	box.add_child(_peak_bar)
	_peak_label = Label.new()
	box.add_child(_peak_label)


func _row(parent: Control, title: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	var label := Label.new()
	label.text = title
	label.custom_minimum_size = Vector2(120.0, 0.0)
	row.add_child(label)
	parent.add_child(row)
	return row


func _build_players() -> void:
	for i in maxi(player_pool_size, 1):
		var player := AudioStreamPlayer.new()
		add_child(player)
		_players.append(player)


func _current_weapon() -> String:
	var idx := maxi(_weapon_picker.selected, 0)
	return String(WEAPON_IDS[clampi(idx, 0, WEAPON_IDS.size() - 1)])


func _current_modifiers() -> Array:
	var selected: Array = []
	for id in MODIFIER_IDS:
		var check: CheckBox = _modifier_checks.get(String(id)) as CheckBox
		if check != null and check.button_pressed:
			selected.append(String(id))
	return selected


func _current_scenario() -> String:
	var idx := maxi(_scenario_picker.selected, 0)
	return String(SCENARIO_IDS[clampi(idx, 0, SCENARIO_IDS.size() - 1)])


func _on_picker_changed(_index: int) -> void:
	_refresh()


func _on_check_toggled(_pressed: bool) -> void:
	_refresh()


func _on_spin_changed(_value: float) -> void:
	_refresh()


func _on_text_changed(_text: String) -> void:
	_refresh()


func _refresh() -> void:
	_playing = false
	var charge := clampi(_charge_picker.selected, 0, AuditionPlan.MAX_CHARGE_STAGE)
	_report = AuditionPlan.run(_current_weapon(), _current_modifiers(), charge,
		_current_scenario(), int(_seed_spin.value))
	_events = _report["events"]
	_streams.clear()
	_peak_linear = 0.0
	_clipped = 0
	_peak_bar.value = 0.0
	_peak_label.text = "Peak: --  clips: 0"
	_update_voice_label(int(_report.get("max_voices", 0)))
	_stats_label.text = "Events: %d   played: %d   coalesced: %d   denied: %d" % [
		_events.size(),
		int(_report.get("played", 0)),
		int(_report.get("coalesced", 0)),
		int(_report.get("denied", 0)),
	]


func _update_voice_label(active_override: int = -1) -> void:
	var active := active_override
	if active < 0:
		var windows: Array = _report.get("voices_per_window", [])
		if windows.is_empty():
			active = 0
		else:
			var idx := clampi(int(_playback_t / AuditionPlan.WINDOW_S), 0, windows.size() - 1)
			active = int(windows[idx])
	_voices_label.text = "Active voices: %d   peak: %d / %d  (50 ms windows)" % [
		active, int(_report.get("max_voices", 0)), VoiceBudget.DEFAULT_MAX_VOICES,
	]


func _on_play_pressed() -> void:
	_refresh()
	_load_streams()
	_measure_mix()
	_playback_t = 0.0
	_event_index = 0
	_playing = true
	_update_voice_label()


func _load_streams() -> void:
	_streams.clear()
	var directory := _dir_edit.text.strip_edges()
	if directory == "":
		directory = wav_directory
	for raw in _events:
		var event: Dictionary = raw
		var key := _stream_key(event)
		if _streams.has(key):
			continue
		var filename := "%s__%s__v%d.wav" % [
			String(event["recipe"]), String(event["layer"]), int(event["variation"]),
		]
		var path := directory.path_join(filename)
		_streams[key] = _load_stream(path)


func _stream_key(event: Dictionary) -> String:
	return "%s|%s|%d" % [
		String(event["recipe"]), String(event["layer"]), int(event["variation"]),
	]


static func _load_stream(path: String) -> AudioStreamWAV:
	var data := _read_wav_data(path)
	if data.is_empty():
		return null
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = SAMPLE_RATE
	stream.stereo = false
	stream.data = data
	return stream


static func _read_wav_data(path: String) -> PackedByteArray:
	if not FileAccess.file_exists(path):
		return PackedByteArray()
	var bytes := FileAccess.get_file_as_bytes(path)
	if bytes.size() < 44:
		return PackedByteArray()
	var pos := 12
	while pos + 8 <= bytes.size():
		var chunk_id := bytes.slice(pos, pos + 4).get_string_from_ascii()
		var size := bytes.decode_u32(pos + 4)
		if chunk_id == "data":
			var start := pos + 8
			var length := mini(size, bytes.size() - start)
			return bytes.slice(start, start + length)
		pos += 8 + size + (size & 1)
	return PackedByteArray()


func _measure_mix() -> void:
	var total := int(round(float(_report.get("duration", 1.2)) * float(SAMPLE_RATE)))
	var mix := PackedFloat32Array()
	mix.resize(total)
	for raw in _events:
		var event: Dictionary = raw
		var stream: AudioStreamWAV = _streams.get(_stream_key(event)) as AudioStreamWAV
		if stream == null:
			continue
		var data := stream.data
		var frames := int(float(data.size()) / 2.0)
		var start := int(round(float(event["t"]) * float(SAMPLE_RATE)))
		var count := mini(frames, total - start)
		if count <= 0:
			continue
		var gain := float(event["gain"]) / 32768.0
		for i in count:
			mix[start + i] += float(data.decode_s16(i * 2)) * gain
	var peak := 0.0
	var clipped := 0
	for value in mix:
		var magnitude := absf(value)
		if magnitude > 1.0:
			clipped += 1
		if magnitude > peak:
			peak = magnitude
	_peak_linear = peak
	_clipped = clipped
	_peak_bar.value = clampf(peak, 0.0, 1.0)
	if peak > 0.0:
		var db := 20.0 * log(minf(peak, 1.0)) / log(10.0)
		_peak_label.text = "Peak: %.2f dBFS   clips: %d" % [db, clipped]
	else:
		_peak_label.text = "Peak: --   clips: %d (no WAV layers found)" % clipped


func _trigger_event(event: Dictionary) -> void:
	var stream: AudioStreamWAV = _streams.get(_stream_key(event)) as AudioStreamWAV
	if stream == null or _players.is_empty():
		return
	var player := _players[_next_player]
	_next_player = (_next_player + 1) % _players.size()
	player.stream = stream
	player.volume_db = linear_to_db(maxf(float(event["gain"]), 0.0001))
	player.play()
