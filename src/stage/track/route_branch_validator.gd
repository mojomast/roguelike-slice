class_name RouteBranchValidator
extends RefCounted
## Headless, deterministic validation for authored RouteBranchDef resources:
## reachable rejoins/ends, valid enemy sets, signage lead, transition spawn
## safety, and at least two differing dimensions between every option pair.

const MIN_OPTIONS := 2
## Signage must be placed at least this many px before the trigger.
const MIN_SIGNAGE_LEAD := 256.0
## Player entry lane at the transition, in viewport logical pixels.
const PLAYER_ENTRY_X := 240.0
const ENTRY_LANE_HALF_WIDTH := 240.0
const ENTRY_LANE_HALF_HEIGHT := 120.0
const DEFAULT_LANE_Y := 360.0
## Enemy spawns closer than this to the entry lane inside the transition
## window are unsafe.
const SAFE_SPAWN_RADIUS := 420.0
const TRANSITION_WINDOW_S := 1.5
## Spawn geometry mirrors StageDirector's layout constants.
const V_DEPTH_RATIO := 0.8
const DIFF_DIMENSIONS: Array[String] = [
	"composition", "movement", "hazard", "weapon",
	"reward", "objective", "camera", "audio",
]


## Problems with `branch` on `track` (empty = valid).
static func validate(branch: RouteBranchDef, track: LevelTrackDef) -> PackedStringArray:
	var errors := PackedStringArray()
	if branch == null:
		errors.append("route branch is null")
		return errors
	var name_prefix := String(branch.id) if branch.id != &"" else "<unnamed>"
	if branch.id == &"":
		errors.append("%s: missing id" % name_prefix)
	if branch.checkpoint_id == &"":
		errors.append("%s: missing checkpoint id" % name_prefix)
	if track == null or track.segments.is_empty():
		errors.append("%s: no track provided" % name_prefix)
		return errors
	var count := track.segments.size()
	if branch.entry_segment_index < 0 or branch.entry_segment_index >= count:
		errors.append("%s: entry segment %d out of range" % [name_prefix, branch.entry_segment_index])
		return errors
	var entry_width := track.segments[branch.entry_segment_index].width
	if branch.trigger_distance <= 0.0 or branch.trigger_distance > entry_width:
		errors.append("%s: trigger distance %.1f outside entry segment (0..%.1f)" % [
			name_prefix, branch.trigger_distance, entry_width])
	if branch.signage_lead_distance < MIN_SIGNAGE_LEAD:
		errors.append("%s: signage lead %.1f is shorter than %.1f" % [
			name_prefix, branch.signage_lead_distance, MIN_SIGNAGE_LEAD])
	if branch.signage_distance() < 0.0:
		errors.append("%s: signage appears before the entry segment start" % name_prefix)
	if branch.options.size() < MIN_OPTIONS:
		errors.append("%s: needs at least %d options" % [name_prefix, MIN_OPTIONS])
	var seen_ids := {}
	for i in branch.options.size():
		var option := branch.options[i]
		if option == null:
			errors.append("%s: option %d is null" % [name_prefix, i])
			continue
		var opt_name := "%s/%s" % [name_prefix, String(option.id) if option.id != &"" else str(i)]
		if option.id == &"":
			errors.append("%s: missing option id" % opt_name)
		elif seen_ids.has(option.id):
			errors.append("%s: duplicate option id" % opt_name)
		seen_ids[option.id] = true
		errors.append_array(_validate_option(branch, option, opt_name, track))
	_validate_differences(branch, name_prefix, errors)
	return errors


static func _validate_option(
		branch: RouteBranchDef, option: RouteOptionDef, opt_name: String, track: LevelTrackDef) -> PackedStringArray:
	var errors := PackedStringArray()
	if option.label_key == "":
		errors.append("%s: missing label key" % opt_name)
	var exit_index := branch.resolved_exit_for(option)
	var count := track.segments.size()
	if exit_index < 0 or exit_index >= count:
		errors.append("%s: exit segment %d is unreachable (out of range)" % [opt_name, exit_index])
	elif option.ends_route:
		if exit_index != count - 1:
			errors.append("%s: route end must be the final segment, got %d" % [opt_name, exit_index])
	elif exit_index <= branch.entry_segment_index:
		errors.append("%s: exit segment %d does not advance past entry %d" % [
			opt_name, exit_index, branch.entry_segment_index])
	if option.weight < 0.0:
		errors.append("%s: negative weight" % opt_name)
	var waves := _enemy_waves(option, opt_name, errors)
	if waves.is_empty():
		errors.append("%s: enemy set is empty" % opt_name)
	for l in option.extra_layers:
		if l == null:
			errors.append("%s: null extra layer" % opt_name)
		elif l.factor < 0.0:
			errors.append("%s: extra layer %s has negative factor" % [opt_name, String(l.name)])
	_validate_spawn_safety(option, waves, opt_name, errors)
	return errors


static func _enemy_waves(option: RouteOptionDef, opt_name: String, errors: PackedStringArray) -> Array[WaveDef]:
	var waves: Array[WaveDef] = []
	if not option.waves.is_empty():
		waves = option.waves
	elif option.stage_path != "":
		if not ResourceLoader.exists(option.stage_path):
			errors.append("%s: stage path %s does not exist" % [opt_name, option.stage_path])
			return waves
		var res: Resource = load(option.stage_path)
		if not (res is StageDef):
			errors.append("%s: stage path %s is not a StageDef" % [opt_name, option.stage_path])
			return waves
		waves = (res as StageDef).waves
	else:
		errors.append("%s: no waves and no stage path" % opt_name)
	for w in waves:
		if w == null:
			errors.append("%s: null wave" % opt_name)
			continue
		if w.enemy == null:
			errors.append("%s: wave enemy is null" % opt_name)
			continue
		if w.enemy.id == &"":
			errors.append("%s: wave enemy has no id" % opt_name)
		if w.enemy.resource_path != "" and not ResourceLoader.exists(w.enemy.resource_path):
			errors.append("%s: enemy %s does not exist" % [opt_name, w.enemy.resource_path])
		if w.time < 0.0:
			errors.append("%s: wave time %.2f is negative" % [opt_name, w.time])
		if w.count <= 0:
			errors.append("%s: wave count must be positive" % opt_name)
	return waves


static func _validate_spawn_safety(
		option: RouteOptionDef, waves: Array[WaveDef], opt_name: String, errors: PackedStringArray) -> void:
	for w in waves:
		if w == null or w.enemy == null:
			continue
		for spawn in _early_spawns(w):
			var t: float = float(spawn["time"])
			var pos: Vector2 = spawn["pos"] as Vector2
			if t < -0.001 or t > TRANSITION_WINDOW_S:
				continue
			var d := _distance_to_lane(pos)
			if d < SAFE_SPAWN_RADIUS:
				errors.append("%s: enemy %s spawns %.1f px from player entry lane at transition (min %.1f)" % [
					opt_name, String(w.enemy.id), d, SAFE_SPAWN_RADIUS])
				break


## Early spawn points as {time, pos}, mirroring StageDirector layout.
static func _early_spawns(wave: WaveDef) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var n := maxi(wave.count, 1)
	var base_y := clampf(wave.y * StageDirector.Y_SPAN + StageDirector.Y_OFFSET,
		StageDirector.MIN_Y, StageDirector.MAX_Y)
	var rear_count := int(floor(float(n) * 0.5))
	for k in n:
		var x := StageDirector.RIGHT_SPAWN_X
		var y := base_y
		var t := wave.time
		match wave.formation:
			WaveDef.Formation.LINE:
				t += k * wave.interval
				var line := FormationLayout.line_delta(k, n, 0.0)
				x += line.x
				y += line.y
			WaveDef.Formation.COLUMN:
				y += FormationLayout.column_offset(k, n, wave.spacing)
			WaveDef.Formation.V:
				var wing := FormationLayout.vee_offset(k, n, wave.spacing, V_DEPTH_RATIO)
				y += wing.y
				x += wing.x
			WaveDef.Formation.STAGGER:
				t += k * wave.interval
				y += wave.spacing if k % 2 == 0 else -wave.spacing
			WaveDef.Formation.SNAKE:
				t += k * wave.interval
				var snake := FormationLayout.line_delta(k, n, 0.0)
				x += snake.x
				y += snake.y
			WaveDef.Formation.PINCER:
				var rear := k < rear_count
				var lane := k if rear else k - rear_count
				t += lane * wave.interval
				if rear:
					x = StageDirector.LEFT_SPAWN_X
		if t <= TRANSITION_WINDOW_S:
			out.append({"time": t, "pos": Vector2(x, clampf(y, StageDirector.MIN_Y, StageDirector.MAX_Y))})
	return out


static func _distance_to_lane(point: Vector2) -> float:
	var dx := maxf(absf(point.x - PLAYER_ENTRY_X) - ENTRY_LANE_HALF_WIDTH, 0.0)
	var dy := maxf(absf(point.y - DEFAULT_LANE_Y) - ENTRY_LANE_HALF_HEIGHT, 0.0)
	return sqrt(dx * dx + dy * dy)


static func _validate_differences(
		branch: RouteBranchDef, name_prefix: String, errors: PackedStringArray) -> void:
	for i in branch.options.size():
		var a := branch.options[i]
		if a == null:
			continue
		for j in range(i + 1, branch.options.size()):
			var b := branch.options[j]
			if b == null:
				continue
			var differing := _differing_dimensions(a, b)
			if differing < 2:
				errors.append("%s: options %s and %s differ in only %d dimension(s), need 2" % [
					name_prefix, String(a.id), String(b.id), differing])


static func _differing_dimensions(a: RouteOptionDef, b: RouteOptionDef) -> int:
	var count := 0
	var sig_a := _dimension_signature(a)
	var sig_b := _dimension_signature(b)
	for dim in DIFF_DIMENSIONS:
		if String(sig_a.get(dim, "")) != String(sig_b.get(dim, "")):
			count += 1
	return count


static func _dimension_signature(option: RouteOptionDef) -> Dictionary:
	return {
		"composition": option.enemy_signature() + "|" + option.layer_signature(),
		"movement": String(option.movement_tag),
		"hazard": String(option.hazard_tag),
		"weapon": String(option.weapon_tag),
		"reward": String(option.reward_tag),
		"objective": String(option.objective_tag),
		"camera": String(option.camera_preset_tag),
		"audio": String(option.audio_atmosphere_tag),
	}
