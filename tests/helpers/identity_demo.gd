class_name IdentityDemo
extends RefCounted
## Shared 60 Hz input tapes for GUT and the Movie Maker entry. Only the range
## fixtures (targets and incoming rounds) are staged; all attacks go via intent.

const RECIPES := {
	"mirror": [["mirror_engine", "shot", ""], ["solar_lance", "shot", ""]],
	"singularity": [["singularity_driver", "arc", "critical_mass"], ["graviton_well", "arc", ""]],
	"engineer": [["orbital_foundry", "shot", "bulwark"], ["prismatic_choir", "shot", "spectrum"]],
	"ghost": [["phase_guillotine", "shot", "dash_edge"], ["chrono_fracture", "rail", "last_tuesday_paradox"]],
	"infection": [["blood_bloom", "shot", "nectar"], ["mirror_engine", "shot", ""]],
	"risk": [["storm_harvester", "shot", "thunderclap"], ["mirror_engine", "shot", ""]],
}
const LENGTHS := {"mirror": 210, "singularity": 255, "engineer": 248,
	"ghost": 245, "infection": 190, "risk": 335}

class Pilot:
	extends RefCounted
	var auto_fire := true
	var input := PlayerIntent.new()
	func read(_ctx: WorldContext, _buy: bool) -> PlayerIntent:
		return input


var scene: Node
var controller: RunController
var lab: WeaponLabSession
var world: GameWorld
var pilot := Pilot.new()
var executor: ArchetypeExecutor
var name: String
var tick := 0
var report: Dictionary
var _last_controls := ""
var _tracked: Dictionary = {}
var _last_mechanic_tick := -1


func start(host: Node, recipe: String) -> Array[String]:
	name = recipe
	var errors: Array[String] = []
	scene = preload("res://src/core/main.tscn").instantiate()
	host.add_child(scene)
	controller = scene.get_node("RunController") as RunController
	controller.profile.read_only = true
	controller.autoplay = false
	controller.start_weapon_lab()
	lab = controller.weapon_lab
	if lab == null:
		errors.append("Weapon Lab did not open")
		return errors
	world = controller.world
	executor = world.controller.weapons.archetype_executor
	report = {"demo": name, "seed": controller.run.run_seed, "acquisition": "Weapon Lab / apply_build",
		"builds": [], "controls": [], "effects": {}, "damage": [], "graze_count": 0,
		"od_peak": 0, "od_active": 0, "charge": 0, "rail_damage": 0.0, "rail_kills": 0,
		"route": "lab", "boss": "not scheduled", "rail": "not scheduled", "swaps": 0,
		"perfect": false, "echo_kills": 0, "prisms": 0, "constructs": 0, "marks": 0}
	for slot in 2:
		var spec: Array = RECIPES[name][slot]
		var cfg := WeaponLabConfig.BuildConfig.new()
		cfg.primary = StringName(spec[1])
		cfg.archetype_id = StringName(spec[0])
		if spec[2] != "":
			cfg.weave_layers.append(&"mark")
			cfg.upgrade_ids.append(&"family_movement_to_energy")
			cfg.upgrade_ids.append(ArchetypeEvolutionPolicy.card_id(cfg.archetype_id, StringName(spec[2])))
		if name == "singularity":
			cfg.weave_layers.append(&"shock")
		errors.append_array(lab.apply_build(slot, cfg))
		if not errors.is_empty():
			return errors
		var build := controller.run.rack.slots[slot]
		if not build.upgrade_ids.has(StringName("archetype_%s" % spec[0])):
			errors.append("Identity card not installed: %s" % spec[0])
		if spec[2] != "" and not build.evolution_ids.has(StringName(spec[2])):
			errors.append("Evolution not installed: %s" % spec[2])
		for id in cfg.upgrade_ids:
			if not build.upgrade_ids.has(id) or WeaponLabConfig.registry().get_def(id) == null:
				errors.append("Missing live card %s" % id)
		report.builds.append({"config": cfg.to_dict(), "installed": build.upgrade_ids.duplicate(),
			"selected": BuildFamilySelection.families(build), "evolutions": build.evolution_ids.duplicate()})
	lab.close_editor()
	world.set_physics_process(false)
	lab._filter.inner = pilot
	lab.set_scenario(&"group" if name == "infection" else &"durable")
	if name in ["mirror", "risk", "infection"]:
		lab.set_safe_mode(false)
	if name == "infection":
		# A partial injury through Health leaves real headroom for Nectar.
		world.controller.health.damage(0.5)
		report.hp_before = world.controller.health.hp
	if name == "engineer":
		for angle in [-0.28, 0.28]:
			lab.targets._spawn_target(Vector2(470, 360) + Vector2.RIGHT.rotated(angle) * 150.0, 200.0)
	if name == "ghost":
		lab.targets._spawn_target(Vector2(340, 360), 200.0)
		lab.targets._spawn_target(Vector2(540, 360), 4.0)
	if name == "risk":
		lab.targets._spawn_target(Vector2(226, 360), 200.0)
	_track_targets()
	return errors


func _track_targets() -> void:
	for entity in lab.targets.live_targets():
		var health := entity.health()
		var key := entity.get_instance_id()
		if not _tracked.has(key):
			var index := _tracked.size()
			_tracked[key] = health.hp
			health.damaged.connect(_damaged.bind(index, key))


func _damaged(_submitted: float, remaining: float, index: int, key: int) -> void:
	var lost := float(_tracked[key]) - remaining
	_tracked[key] = remaining
	if lost > 0.0:
		report.damage.append({"tick": tick, "target": index, "hp_loss": lost, "remaining": remaining})


func _round(offset: Vector2, speed: float) -> void:
	world.bullets.spawn(WeaponLabTargets.ROUND, world.player.global_position + offset,
		Vector2.LEFT * speed, BulletField.Team.ENEMY)


func _intent() -> PlayerIntent:
	var input := PlayerIntent.new()
	match name:
		"mirror":
			# Earn the capacitor from real near misses. Stagger the lanes so the
			# parry locks onto the lone central round after the curtains pass.
			if tick in [2, 16, 30, 44, 58]:
				for i in 6:
					for sign_y in [-1, 1]:
						_round(Vector2(80 + 16 * i, sign_y * 17), 420)
			if tick == 80:
				_round(Vector2(95, 0), 210)
			input.charge = tick >= 67 and tick < 102
			input.parry = tick == 96
			input.overdrive = tick == 100
			input.fire = tick == 100
		"singularity":
			input.move = Vector2.RIGHT if tick <= 91 else Vector2.ZERO
			input.charge = tick >= 15 and tick < 103
			input.swap = tick == 123
			input.fire = tick == 75 or tick == 140
		"engineer":
			if tick == 83:
				for i in 8:
					_round(Vector2(30, 0) + Vector2.from_angle(i * TAU / 8.0) * 56.0, 30.0)
			input.move = Vector2.RIGHT if tick <= 84 else Vector2.LEFT if tick >= 174 and tick < 196 else Vector2.ZERO
			input.fire = (tick >= 35 and tick <= 102) or tick == 201
			input.swap = tick == 134
			input.charge = tick >= 145 and tick < 166
		"ghost":
			input.move = Vector2.RIGHT if tick >= 16 and tick <= 71 else Vector2.ZERO
			input.dash = tick == 39
			input.swap = tick == 104
			input.charge = tick >= 114 and tick < 164
			input.fire = tick == 175
		"infection":
			input.fire = tick >= 12 and tick < 149
		"risk":
			if tick in [10, 28, 46]:
				_round(Vector2(190, 18), 255)
			if tick == 120:
				world.tunnel.arm(world, load("res://data/levels/level_1.tres") as LevelDef, controller.run.run_seed)
				world.tunnel.enter_at = 0.0
			var mode := world.tunnel.mode
			if mode != null and mode.transition.phase == RearTransition.Phase.ACTIVE:
				if mode._active_ticks in [2, 9, 16]:
					mode.flight._spawn(mode, {"unit": "shot_reflectable", "tick": 0, "impact_tick": 40,
						"x": 0.33, "y": 0.0})
				if mode._active_ticks == 80:
					mode.duration = mode.elapsed + GameWorld.DT
	return input


func advance() -> void:
	tick += 1
	var intent := _intent()
	pilot.input = intent
	var buttons := PackedStringArray()
	for key: String in ["charge", "fire", "dash", "parry", "overdrive", "swap"]:
		if intent.get(key):
			buttons.append(key)
	if intent.move != Vector2.ZERO:
		buttons.append("right" if intent.move.x > 0 else "left")
	var controls := "+".join(buttons) if not buttons.is_empty() else "idle"
	if controls != _last_controls:
		report.controls.append([tick, controls])
		_last_controls = controls
	var active := world.weapon_rack.active
	world.step(GameWorld.DT)
	if active != world.weapon_rack.active:
		report.swaps += 1
	_track_targets()
	report.graze_count = world.stats.grazes
	report.od_peak = maxi(report.od_peak, world.overdrive.energy)
	report.od_active = maxi(report.od_active, world.overdrive.active_ticks)
	report.charge = maxi(report.charge, world.controller.weapons.charge_wiring.model.current_stage())
	if world.feel.kit.last_parry.get("perfect", false):
		report.perfect = true
	var mode := world.tunnel.mode
	if mode != null:
		report.rail = "entered"
		report.rail_damage = mode.flight.damage_total
		report.rail_kills = mode.flight.kills
	elif report.rail == "entered":
		report.rail = "returned"
	var current := world.weapon_rack.mechanic_tick
	if current != _last_mechanic_tick and executor.budget.events_this_tick > 0:
		for row in executor.budget.history():
			if row.tick != current or row.result != EffectBudget.ACCEPTED:
				continue
			var id := String(row.effect_id)
			if not report.effects.has(id):
				report.effects[id] = []
			report.effects[id].append({"tick": tick, "space": "rail" if mode != null else "side",
				"submitted": row.damage, "kind": row.damage_kind, "generation": row.generation,
				"stage": row.payload.get("charge_stage", 0), "energy": row.payload.get("energy", 0)})
	_last_mechanic_tick = current
	var behaviour := executor.behaviour_for(world.weapon_rack.active)
	if behaviour is ChronoFractureBehaviour:
		report.echo_kills = behaviour.counters().echo_kills_total
	elif behaviour is OrbitalFoundryBehaviour:
		report.constructs = maxi(report.constructs, behaviour.snapshot().records.size())
	elif behaviour is PrismaticChoirBehaviour:
		report.prisms = maxi(report.prisms, behaviour.snapshot().records.size())
	elif behaviour is BloodBloomBehaviour:
		report.marks = maxi(report.marks, behaviour.snapshot().records.size())
	report.hp_after = world.controller.health.hp
	report.arc_queries = world.feel.chain_queries
	report.od_remaining = world.overdrive.energy
	report.refusals = executor.route_refusals


func done() -> bool:
	return tick >= int(LENGTHS[name])


func close() -> void:
	controller.return_to_title()
	scene.free()
