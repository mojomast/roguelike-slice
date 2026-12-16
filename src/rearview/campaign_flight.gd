class_name CampaignFlight
extends RefCounted
## Campaign choreography for RearViewMode. The flight owns only section state;
## the rail owns movement, collisions, survival points and the return snapshot.

const LEVELS := preload("res://data/rearview/campaign.json")
const FORK := preload("res://data/routes/neon_reef_fork_a.tres")
const GUARDIAN_HP := 60.0
const SIGN_UNITS := ["route_sign_left", "route_sign_right", "fork_gate"]
const OBSTACLES := ["obstacle_pylon", "obstacle_gate", "hazard_a", "hazard_b"]

var plan: Dictionary
var theme: Dictionary
var sprites: Dictionary = {}
var target_hp: Dictionary = {}
var hit_ticks: Dictionary = {}
var effects: Array[Dictionary] = []
var kills := 0
var damage_total := 0.0
var route := ""
var preferred := ""
var prompt := ""
var last_aim := Vector2.ZERO
var _attack_id := -1
var _target := Vector2.ZERO
var _firing_at := -1
var _shot_kind := "shot_unreflectable"
var _parry_ticks := 0
var _parry_age_ticks := 0
var _parry_cooldown := 0
var _parry_down := false
## Direct, tick-stamped fact for the rail archetype adapter, after real removal.
var reflection_reported: Callable = Callable()
var last_reflection: Dictionary = {}
const SHOT_CLASSES := {
	"shot_reflectable": ProjectileClass.Kind.REFLECTABLE,
	"shot_unreflectable": ProjectileClass.Kind.UNREFLECTABLE,
	"shot_absorbable": ProjectileClass.Kind.ABSORBABLE,
	"shot_cancellable": ProjectileClass.Kind.CANCELLABLE,
}
var guardian_hp := GUARDIAN_HP
var guardian_id := -1
var _next := 0
var _beat := 0
var _intent := PlayerIntent.new()
var _charge := 0
var _reflected := false
var _maintenance := false


static func art_set(art: String) -> SkinDef:
	var skin := SkinDef.new()
	var root := RearViewPresenter.ART_ROOT
	var prefix := "" if art == "neon_reef" else art + "_"
	skin.root_dir = root + art
	skin.search_dirs = PackedStringArray([root + prefix + "enemies", root + prefix + "miniboss",
		root + art + "_branch", root + art + ("_tunnel" if prefix.is_empty() else "_route"),
		root + "ship", root + "vfx"])
	return skin


func _init(level_id: StringName, seed: int) -> void:
	theme = LEVELS.data[String(level_id)]
	plan = NeonReefSequence.new().plan(seed)
	if level_id == &"level_1":
		return
	# Reuse the authored timings, action windows and fork contract. Rotate in
	# normalized space so vertical formations stay inside the shorter axis.
	plan.id = theme.art
	for spawn: Dictionary in plan.spawns:
		var group := ["coral_chevron", "current_weave", "reef_slalom"].find(spawn.beat_id)
		if group >= 0:
			var p := Vector2(spawn.x, spawn.y).rotated(int(theme.turns[group]) * PI / 2.0)
			spawn.x = p.x
			spawn.y = p.y
		if group == 2:
			spawn.unit = "hazard_a" if int(spawn.tick) % 180 < 90 else "hazard_b"
		if spawn.unit == "reef_guardian":
			spawn.unit = "guardian"


func steer(mode: RearViewMode, intent: PlayerIntent) -> void:
	if intent.parry and not _parry_down and _parry_cooldown == 0:
		_parry_ticks = int(ParryWindow.WINDOW_S * 60)
		_parry_age_ticks = 0
		_parry_cooldown = int(ParryWindow.WHIFF_COOLDOWN_S * 60)
	_parry_down = intent.parry
	_intent = intent
	mode.set_intent(Vector2(intent.move.x, -intent.move.y) * (0.4 if intent.focus else 1.0))


func step(mode: RearViewMode, tick: int) -> void:
	_parry_cooldown = maxi(0, _parry_cooldown - 1)
	if _parry_ticks > 0:
		_parry_ticks -= 1
		var perfect := float(_parry_age_ticks) * mode.FIXED_DT <= ParryWindow.PERFECT_S + 0.000001
		for slot in mode.rail_space.count:
			var id := mode.rail_space.ids[slot]
			if sprites.get(id) == "shot_reflectable" and mode.rail_space.positions[slot].distance_to(mode.player_position) < 2.6:
				var at := mode.rail_space.positions[slot]
				var source := 0
				if mode.weapons != null and mode.weapons.world != null and mode.weapons.world.player != null:
					source = mode.weapons.world.player.get_instance_id()
				var fact := {
					"id": id, "pos": at, "vel": mode.rail_space.velocities[slot],
					"rail_pos": at, "rail_vel": mode.rail_space.velocities[slot],
					"interaction": ProjectileClass.Kind.REFLECTABLE,
					"radius": mode.rail_space.radii[slot] / RailWeaponSpace.UNITS,
					"hostile": true, "perfect": perfect, "tick": tick, "source_id": source,
				}
				last_reflection = fact.duplicate(true)
				contact_effect(at, Palette.GOLD, false)
				mode._despawn_entity(id)
				if reflection_reported.is_valid():
					reflection_reported.call(fact)
				mode._add_score(100)
				_reflected = true
				_parry_ticks = 0
				break
		if _parry_ticks > 0:
			_parry_age_ticks += 1
	for id: int in hit_ticks:
		hit_ticks[id] = maxi(0, int(hit_ticks[id]) - 1)
	for i in range(effects.size() - 1, -1, -1):
		effects[i].age += mode.FIXED_DT
		if effects[i].age >= 0.55:
			effects.remove_at(i)
	_attack_run(mode, tick)
	if tick >= plan.beats[_beat].end_tick and _beat + 1 < plan.beats.size():
		_beat += 1
	var beat: Dictionary = plan.beats[_beat]
	var local := tick - int(beat.start_tick)
	if beat.kind == "branch" and route.is_empty():
		var x := mode.player_position.x
		route = preferred if absf(x) < 0.25 and not preferred.is_empty() else _lane(x)
		_maintenance = route == "maintenance"
	while _next < plan.spawns.size() and plan.spawns[_next].tick <= tick:
		var item: Dictionary = plan.spawns[_next]
		_next += 1
		if item.get("route", route) == route or (_maintenance and item.get("route") == "storm_conduit"):
			_spawn(mode, item)
	prompt = "STEER  /  FIRE AT DRONES  /  DODGE BARRIERS"
	match beat.kind:
		"route_choice":
			prompt = "LEFT   •   CONDUIT                     RIGHT   •   OPEN"
			if not preferred.is_empty():
				prompt += "      CENTER   •   " + preferred.to_upper().replace("_", " ")
		"branch":
			prompt = route.to_upper().replace("_", " ")
		"opportunity":
			prompt = "INCOMING  /  PARRY OR DODGE"
			for window: Dictionary in beat.windows:
				if tick >= window.start_tick and tick < window.end_tick:
					_opportunity(mode, window.action)
		"miniboss":
			_guardian(mode, local)


func _lane(x: float) -> String:
	var side := "left" if x < 0 else "right"
	for option: Dictionary in plan.route_options:
		if option.side == side:
			return option.id
	return ""


## Pairs approach on crossing paths. One locks an aimed shot, with a
## half-second tell. Destroying it during windup prevents that shot.
func _attack_run(mode: RearViewMode, tick: int) -> void:
	if tick in [0, 360, 720, 1140, 1680, 2010]:
		_shot_kind = "shot_reflectable" if tick % 720 > 0 else "shot_unreflectable"
		for side: int in [-1, 1]:
			var id := mode._next_entity_id
			mode._next_entity_id += 1
			var p := Vector3(side * 2.85, side * 0.85, 11.5)
			var velocity := Vector3(-side * 0.68, -side * 0.15, -1.65)
			if mode.rail_space.spawn(id, p, velocity, 0.45) >= 0:
				mode.entity_kinds[id] = &"drone"
				sprites[id] = "interceptor" if side == 1 else "drone_a"
				target_hp[id] = float(RailActorRules.DATA.data.targets[sprites[id]])
				if side == 1:
					_attack_id = id
					_firing_at = tick + 106
	if tick == _firing_at - 30:
		_target = Vector2(mode.player_position.x, mode.player_position.y)
	if tick != _firing_at:
		return
	var slot := mode.rail_space.find_id(_attack_id)
	if slot < 0:
		return
	var start := mode.rail_space.positions[slot]
	var end := Vector3(_target.x, _target.y, mode.PLAYER_DEPTH)
	var shot := mode._next_entity_id
	mode._next_entity_id += 1
	if mode.rail_space.spawn(shot, start, (end - start) / 1.25, 0.15) >= 0:
		mode.entity_kinds[shot] = &"obstacle"
		sprites[shot] = _shot_kind


func winding_up(id: int, tick: int) -> bool:
	return id == _attack_id and tick >= _firing_at - 30 and tick < _firing_at


func _spawn(mode: RearViewMode, item: Dictionary) -> void:
	var unit: String = item.unit
	var kind := &"drone"
	var radius := 0.42
	var ticks := 144
	if unit in SIGN_UNITS:
		kind = &"sign"
		ticks = 225 if unit != "fork_gate" else 135
	elif unit in OBSTACLES:
		kind = &"obstacle"
		radius = 0.58
	elif unit.begins_with("shot_"):
		kind = &"obstacle"
		radius = 0.18
		ticks = int(item.impact_tick) - int(item.tick)
	elif unit.ends_with("guardian"):
		kind = &"guardian"
		radius = 1.25
		unit = "miniboss_idle"
	var p := Vector3(item.x * mode.PLAYER_LIMITS.x, item.y * mode.PLAYER_LIMITS.y, 24.0)
	var velocity := Vector3(0, 0, -(p.z - mode.PLAYER_DEPTH) * 60.0 / ticks)
	if kind == &"guardian":
		velocity = Vector3.ZERO
		p.z = 12.0
	elif unit == "turret_pod" and item.beat_id == "return_current":
		velocity.z = -4.0
	var id := mode._next_entity_id
	mode._next_entity_id += 1
	if mode.rail_space.spawn(id, p, velocity, radius) >= 0:
		mode.entity_kinds[id] = kind
		sprites[id] = unit
		if kind in [&"drone", &"guardian"]:
			target_hp[id] = float(RailActorRules.DATA.data.targets.get(unit, 3.0))
		if kind == &"guardian":
			guardian_id = id


func _guardian(mode: RearViewMode, local: int) -> void:
	var slot := mode.rail_space.find_id(guardian_id)
	if slot < 0:
		prompt = "CLEAR  /  RETURNING TO SIDE VIEW"
		return
	prompt = "%s  /  %d" % [String(theme.guardian).to_upper(), guardian_hp]
	var phase := local % 120
	var space := mode.rail_space
	space.positions[slot].x = sin(local * 0.018) * 2.5
	sprites[guardian_id] = "miniboss_damaged" if guardian_hp < 5 else "miniboss_idle"
	if phase >= 60 and phase < 90:
		sprites[guardian_id] = "miniboss_windup"
	elif phase >= 90:
		sprites[guardian_id] = "miniboss_weakpoint"
	if phase == 90 and local < 570:
		_spawn(mode, {"unit":"shot_unreflectable", "tick":local, "impact_tick":local + 72,
			"x":mode.player_position.x / mode.PLAYER_LIMITS.x, "y":mode.player_position.y / mode.PLAYER_LIMITS.y})


func _opportunity(mode: RearViewMode, action: String) -> void:
	if action == "charge":
		prompt = "HOLD CHARGE  /  %d%%" % mini(100, _charge * 100 / 60)
		if _intent.charge:
			_charge += 1
			if _charge == 60:
				mode._add_score(250)
	if _reflected and action == "reflect":
		prompt = "REFLECT  +100"


func projectile_class(mode: RearViewMode, id: int) -> int:
	if mode.entity_kinds.get(id) != &"obstacle":
		return -1
	return int(SHOT_CLASSES.get(sprites.get(id, ""), -1))


func damage_target(mode: RearViewMode, id: int, amount: float) -> bool:
	var slot := mode.rail_space.find_id(id)
	if slot < 0 or float(target_hp.get(id, 0.0)) <= 0.0 or amount <= 0.0 or not is_finite(amount):
		return false
	if id == guardian_id and sprites[id] != "miniboss_weakpoint":
		return false
	var at := mode.rail_space.positions[slot]
	var before := float(target_hp[id])
	target_hp[id] = maxf(0.0, before - amount)
	damage_total += minf(before, amount)
	hit_ticks[id] = 6
	if id == guardian_id:
		guardian_hp = float(target_hp[id])
	if target_hp[id] <= 0.0:
		kills += 1
		contact_effect(at, Palette.GOLD, true)
		mode._despawn_entity(id)
		mode._add_score(100)
		EventBus.sound_requested.emit("explode_small", 1.0)
	return true


func contact_effect(at: Vector3, tint: Color, destroyed: bool) -> void:
	if effects.size() >= int(RailActorRules.DATA.data.effect_capacity):
		effects.pop_front()
	effects.append({"at": at, "color": tint, "age": 0.0, "destroyed": destroyed})
