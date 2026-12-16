class_name RailWeaponFusion
extends RefCounted
## Native 3D execution of the shared essence/recipe payload configuration.
var config := FusionPayloads.new()
var procs := 0
var reports: Array[Dictionary] = []
var _count := 0
var _last: Dictionary = {}
var _overcharge := 0
var _revision := -1
var _recursion := -1


func _init() -> void:
	for _i in FusionPayloads.MAX_QUEUE:
		reports.append({"id": -1, "at": Vector3.ZERO, "damage": 0.0, "source": &"", "depth": 0})


func clear() -> void:
	_count = 0
	_last.clear()
	_overcharge = 0
	procs = 0
	_revision = -1


func begin_tick(r: RailWeapons) -> void:
	var recursion := r.fusion.recursion() + r.rules.i("fusion_recursion")
	if _revision != r.fusion.revision or _recursion != recursion:
		_revision = r.fusion.revision
		_recursion = recursion
		config.configure(r.fusion.payload_essences(), r.fusion.potency_mult(),
			recursion, r.fusion.proc_gap_mult())
	for id: int in _last.keys():
		if not r.space.exists(id):
			_last.erase(id)


func report(_r: RailWeapons, id: int, at: Vector3, damage: float,
		source: StringName, depth: int = 0) -> void:
	if depth > config.recursion or _count >= reports.size() or config.order.is_empty():
		return
	var item := reports[_count]
	_count += 1
	item.id = id
	item.at = at
	item.damage = damage
	item.source = source
	item.depth = depth


func flush(r: RailWeapons) -> void:
	var budget := FusionPayloads.MAX_PROCS_PER_FLUSH
	var index := 0
	while index < _count and budget > 0:
		var item := reports[index]
		index += 1
		if int(item.depth) == 0:
			if r.tick - int(_last.get(item.id, -9999)) < config.proc_gap:
				continue
			_last[item.id] = r.tick
		for id in config.order:
			var n := int(config.counts[id]) - (1 if id == item.source else 0)
			if n <= 0 or budget <= 0:
				continue
			var essence := FusionLibrary.essence(id)
			if essence == null:
				continue
			budget -= 1
			procs += 1
			_run(r, essence, n, item)
	_count = 0


func _run(r: RailWeapons, essence: EssenceDef, n: int, item: Dictionary) -> void:
	var amount := float(item.damage) * essence.damage_scale * config.potency * \
		(1.0 + 0.5 * (n - 1)) * r.rules.f("fusion_potency")
	var at: Vector3 = item.at
	var depth := int(item.depth) + 1
	var skip := {int(item.id): true}
	match essence.payload:
		EssenceDef.Payload.RICOCHET:
			for _i in essence.count + n - 1:
				var target := r.space.nearest(at, essence.reach * r.UNITS, skip)
				if target < 0:
					break
				skip[target] = true
				var end := r.space.position(target)
				RailWeaponFire.line(r, &"rail", at, end, essence.width * r.UNITS, essence.vfx, essence.color)
				r.hurt(target, amount * r.rules.f("damage_mult"), end, essence.id, depth)
		EssenceDef.Payload.SHRAPNEL, EssenceDef.Payload.LANCE:
			var shards := essence.payload == EssenceDef.Payload.SHRAPNEL
			var count := maxi(1, essence.count + n + (1 if shards else -1))
			var span := essence.spread_deg if shards else 8.0 * (n - 1)
			for i in mini(count, 32):
				var angle := deg_to_rad((float(i) / maxi(1, count - 1) - 0.5) * span) if count > 1 else 0.0
				var forward := r.space.direction(at) if at.z < r.mode.RETICLE_DEPTH - 0.1 else Vector3.BACK
				var side := RailWeaponSpace.side(forward)
				var end := at + (forward * cos(angle) + side * sin(angle)) * essence.reach * r.UNITS
				RailWeaponFire.ray(r, at, end, essence.width * r.UNITS,
					amount, essence.id, essence.vfx, skip, depth)
		EssenceDef.Payload.OVERCHARGE:
			_overcharge += 1
			if _overcharge % maxi(1, essence.every - (n - 1)) == 0:
				r.hurt(int(item.id), amount * r.rules.f("damage_mult"), at, essence.id, depth)
				RailWeaponFire.burst(r, at, essence.vfx, essence.color)
		EssenceDef.Payload.ARC:
			RailWeaponFire.chain(r, at, amount, essence.count + n - 1, essence.reach * r.UNITS,
				essence.id, essence.vfx, skip, depth)
		EssenceDef.Payload.BLAST:
			var radius := essence.reach * (1.0 + 0.25 * (n - 1)) * r.UNITS
			for target in r.space.ids:
				if target == int(item.id) or r.space.overlaps(target, at, radius):
					r.hurt(target, amount * r.rules.f("damage_mult"), at, essence.id, depth)
			RailWeaponFire.burst(r, at, essence.vfx, essence.color, radius)
		EssenceDef.Payload.RING:
			for i in maxi(1, essence.count + n - 1):
				var p := RailWeaponFire.ring(r, at, Vector3.BACK, amount,
					FusionPayloads.RING_SPEED * (1.0 - 0.25 * i) * r.UNITS,
					FusionPayloads.RING_START_RADIUS * r.UNITS, 0.0,
					FusionPayloads.RING_LIFETIME, essence.id, essence.vfx, depth)
				if p.is_empty():
					break
				p.max_radius = essence.reach * r.UNITS
				p.hit[int(item.id)] = true
