class_name RouteRuntime
extends RefCounted

signal option_locked(option: RouteOptionDef)

const LANE_TOP := 0.0
const LANE_BOTTOM := LevelTrackDef.VIEW.y
const CHECKPOINT_VERSION := 1

var branch: RouteBranchDef
var track: LevelTrackDef
var sector: int
var fallback_rng: SeededRng
var track_distance_px := 0.0
var player_y := LevelTrackDef.VIEW.y * 0.5
var signage_visible := false
var current_lane_index := -1
var preview_option_index := -1
var chosen_option_index := -1
var chosen_option: RouteOptionDef = null
var choice_locked := false
var choice_just_locked := false
var lock_count := 0
var rejoin_segment_index := -1
var _choice_event_pending := false
var _fallback_seed := 0


func _init(p_branch: RouteBranchDef, p_track: LevelTrackDef,
		p_fallback_rng: SeededRng = null, p_sector: int = 0) -> void:
	branch = p_branch
	track = p_track
	sector = p_sector
	_fallback_seed = p_fallback_rng.seed_value if p_fallback_rng != null else SeededRng.derive(0, String(branch.id))
	fallback_rng = SeededRng.new(_fallback_seed)
	rejoin_segment_index = branch.rejoin_segment


func trigger_track_distance() -> float:
	return track.start_of(branch.entry_segment_index) + branch.trigger_distance


func signage_track_distance() -> float:
	return track.start_of(branch.entry_segment_index) + branch.signage_distance()


func local_distance() -> float:
	return track_distance_px - track.start_of(branch.entry_segment_index)


static func lane_index_for_y(y: float, option_count: int) -> int:
	if option_count <= 0 or is_nan(y) or is_inf(y) or y < LANE_TOP or y >= LANE_BOTTOM:
		return -1
	var lane_height := (LANE_BOTTOM - LANE_TOP) / float(option_count)
	return clampi(int(floor((y - LANE_TOP) / lane_height)), 0, option_count - 1)


static func lane_center(option_index: int, option_count: int) -> float:
	if option_count <= 0:
		return (LANE_TOP + LANE_BOTTOM) * 0.5
	var lane_height := (LANE_BOTTOM - LANE_TOP) / float(option_count)
	var index := clampi(option_index, 0, option_count - 1)
	return LANE_TOP + (float(index) + 0.5) * lane_height


func step(p_track_distance_px: float, p_player_y: float) -> Dictionary:
	track_distance_px = p_track_distance_px
	player_y = p_player_y
	choice_just_locked = false
	current_lane_index = lane_index_for_y(player_y, branch.options.size())
	preview_option_index = current_lane_index
	signage_visible = track_distance_px >= signage_track_distance()
	if not choice_locked and track_distance_px >= trigger_track_distance():
		_lock_choice()
	if choice_locked:
		preview_option_index = chosen_option_index
	return state()


func _lock_choice() -> void:
	choice_locked = true
	choice_just_locked = true
	lock_count += 1
	chosen_option_index = current_lane_index
	if chosen_option_index < 0 or chosen_option_index >= branch.options.size() \
			or branch.options[chosen_option_index] == null:
		chosen_option_index = branch.pick_option_index(fallback_rng)
	if chosen_option_index >= 0 and chosen_option_index < branch.options.size():
		chosen_option = branch.options[chosen_option_index]
	rejoin_segment_index = branch.resolved_exit_for(chosen_option)
	_choice_event_pending = true
	option_locked.emit(chosen_option)


func consume_option_lock() -> RouteOptionDef:
	if not _choice_event_pending:
		return null
	_choice_event_pending = false
	return chosen_option


func extra_layers() -> Array[SegmentLayerDef]:
	var out: Array[SegmentLayerDef] = []
	if chosen_option != null:
		out.assign(chosen_option.extra_layers)
	return out


func enemy_set() -> Array[WaveDef]:
	var out: Array[WaveDef] = []
	if chosen_option != null:
		out.assign(chosen_option.resolved_waves())
	return out


func rejoin_segment() -> int:
	return rejoin_segment_index


func state() -> Dictionary:
	var layers := extra_layers()
	var waves := enemy_set()
	return {
		"branch_id": branch.id,
		"track_distance_px": track_distance_px,
		"local_distance": local_distance(),
		"player_y": player_y,
		"signage_visible": signage_visible,
		"lane_index": current_lane_index,
		"preview_option_index": preview_option_index,
		"choice_locked": choice_locked,
		"choice_just_locked": choice_just_locked,
		"option": chosen_option,
		"option_id": chosen_option.id if chosen_option != null else &"",
		"extra_layers": layers,
		"enemy_set": waves,
		"waves": waves,
		"rejoin_segment": rejoin_segment_index,
	}


func to_checkpoint() -> Dictionary:
	return {
		"version": CHECKPOINT_VERSION,
		"branch_id": branch.id,
		"track_id": track.id,
		"sector": sector,
		"fallback_seed": _fallback_seed,
		"track_distance_px": track_distance_px,
		"player_y": player_y,
		"signage_visible": signage_visible,
		"current_lane_index": current_lane_index,
		"preview_option_index": preview_option_index,
		"chosen_option_index": chosen_option_index,
		"option_id": chosen_option.id if chosen_option != null else &"",
		"choice_locked": choice_locked,
		"choice_just_locked": choice_just_locked,
		"choice_event_pending": _choice_event_pending,
		"lock_count": lock_count,
		"rejoin_segment": rejoin_segment_index,
	}


func from_checkpoint(data: Dictionary) -> bool:
	if int(data.get("version", -1)) != CHECKPOINT_VERSION:
		return false
	if StringName(data.get("branch_id", &"")) != branch.id:
		return false
	if StringName(data.get("track_id", &"")) != track.id:
		return false
	var locked := bool(data.get("choice_locked", false))
	var option_id := StringName(data.get("option_id", &""))
	var option_index := int(data.get("chosen_option_index", -1))
	if locked:
		option_index = _option_index_by_id(option_id)
		if option_index < 0:
			return false
	sector = int(data.get("sector", 0))
	_fallback_seed = int(data.get("fallback_seed", _fallback_seed))
	fallback_rng = SeededRng.new(_fallback_seed)
	track_distance_px = float(data.get("track_distance_px", 0.0))
	player_y = float(data.get("player_y", LevelTrackDef.VIEW.y * 0.5))
	signage_visible = bool(data.get("signage_visible", false))
	current_lane_index = int(data.get("current_lane_index", -1))
	preview_option_index = int(data.get("preview_option_index", -1))
	chosen_option_index = option_index if locked else -1
	chosen_option = branch.options[chosen_option_index] if locked else null
	choice_locked = locked
	choice_just_locked = bool(data.get("choice_just_locked", false))
	_choice_event_pending = bool(data.get("choice_event_pending", false))
	lock_count = int(data.get("lock_count", 0))
	rejoin_segment_index = branch.resolved_exit_for(chosen_option) if locked else branch.rejoin_segment
	return true


func _option_index_by_id(option_id: StringName) -> int:
	for i in branch.options.size():
		var option := branch.options[i]
		if option != null and option.id == option_id:
			return i
	return -1


func to_history_entry() -> Dictionary:
	return {
		"branch_id": branch.id,
		"option_id": chosen_option.id if chosen_option != null else &"",
		"sector": sector,
		"checkpoint_id": branch.checkpoint_id,
	}
