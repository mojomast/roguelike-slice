class_name RouteAutoplay
extends RefCounted

const POLICY_DEFAULT := &"default"
const POLICY_AGGRESSIVE := &"aggressive"
const POLICY_DEFENSIVE := &"defensive"
const ELITE_MARKER := "elite"
const SAFE_HAZARD_TAGS: Array[StringName] = [&"", &"none", &"clear", &"safe"]
const HAZARD_SEPARATORS: Array[String] = [",", "|", ";"]

var branch: RouteBranchDef


func _init(p_branch: RouteBranchDef) -> void:
	branch = p_branch


func target_lane_y(policy: StringName = POLICY_DEFAULT) -> float:
	return RouteRuntime.lane_center(choose_option_index(policy), branch.options.size())


func target_y(policy: StringName = POLICY_DEFAULT) -> float:
	return target_lane_y(policy)


func choose_option(policy: StringName = POLICY_DEFAULT) -> RouteOptionDef:
	var index := choose_option_index(policy)
	return branch.options[index] if index >= 0 else null


func choose_option_index(policy: StringName = POLICY_DEFAULT) -> int:
	match policy:
		POLICY_AGGRESSIVE:
			return _most_aggressive_option()
		POLICY_DEFENSIVE:
			return _fewest_hazards_option()
		_:
			return _first_option_index()


static func target_y_for(p_branch: RouteBranchDef, policy: StringName = POLICY_DEFAULT) -> float:
	return RouteAutoplay.new(p_branch).target_lane_y(policy)


func _first_option_index() -> int:
	for i in branch.options.size():
		if branch.options[i] != null:
			return i
	return -1


func _most_aggressive_option() -> int:
	var best := -1
	var best_score := -INF
	for i in branch.options.size():
		var option := branch.options[i]
		if option == null:
			continue
		var score := _aggressive_score(option)
		if score > best_score:
			best = i
			best_score = score
	return best


func _aggressive_score(option: RouteOptionDef) -> float:
	var score := 0.0
	if option.reward_tag != &"":
		score += 1.0
	if _has_elite_tag(option):
		score += 2.0
	return score


func _has_elite_tag(option: RouteOptionDef) -> bool:
	var tags: Array[StringName] = [
		option.reward_tag,
		option.hazard_tag,
		option.movement_tag,
		option.weapon_tag,
		option.objective_tag,
		option.camera_preset_tag,
		option.audio_atmosphere_tag,
	]
	for tag in tags:
		if String(tag).to_lower().contains(ELITE_MARKER):
			return true
	return false


func _fewest_hazards_option() -> int:
	var best := -1
	var best_count := 1 << 30
	for i in branch.options.size():
		var option := branch.options[i]
		if option == null:
			continue
		var count := hazard_count(option)
		if count < best_count:
			best = i
			best_count = count
	return best


static func hazard_count(option: RouteOptionDef) -> int:
	var tag := option.hazard_tag
	if SAFE_HAZARD_TAGS.has(tag):
		return 0
	var text := String(tag).to_lower()
	for separator in HAZARD_SEPARATORS:
		text = text.replace(separator, "+")
	var count := 0
	for token in text.split("+", false):
		var hazard := StringName(token.strip_edges())
		if not SAFE_HAZARD_TAGS.has(hazard):
			count += 1
	return count
