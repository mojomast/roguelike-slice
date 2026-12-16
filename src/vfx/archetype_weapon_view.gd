class_name ArchetypeWeaponView
extends Node2D
## Fixed-capacity side primitives for accepted archetype facts. Damage and
## movement remain in the behaviour/adapter; this node only draws cached art.

const MAX_RECORDS := 16
const SOLAR_BEAM_KEY := "arch_solar_lance_beam"
const SOLAR_CHARGE_KEY := "arch_solar_lance_charge"
const MIRROR_SHARD_KEY := "arch_mirror_shard"

var records: Array[Dictionary] = []
## Transient strokes never compete for executor spawn/construct reservations.
var contacts := ArchetypeContactStrokes.new()
var _textures: Dictionary = {}
var _charge_stage := 0
var _origin := Vector2.ZERO


func _init() -> void:
	z_index = 32
	refresh_art()


func _ready() -> void:
	EventBus.skin_changed.connect(func(_id: String, _name: String) -> void: refresh_art())


func refresh_art() -> void:
	_textures.clear()
	for key in [SOLAR_BEAM_KEY, SOLAR_CHARGE_KEY, MIRROR_SHARD_KEY]:
		var entry := SkinLibrary.lookup(key)
		if not entry.is_empty():
			_textures[key] = entry.get("texture") as Texture2D


func spawn(cause_id: int, output: Dictionary) -> bool:
	if StringName(output.get("kind", &"")) == &"shockwave":
		return sync_construct(cause_id, output)
	if records.size() >= MAX_RECORDS:
		for index in records.size():
			if StringName(String(records[index]["kind"])) == &"mirror_capture":
				records.remove_at(index)
				break
	if records.size() >= MAX_RECORDS:
		return false
	var kind := StringName(String(output.get("kind", "")))
	if kind != &"beam" and kind != &"sunline":
		return false
	var direction := output.get("direction", Vector2.RIGHT) as Vector2
	records.append({
		"cause_id": cause_id,
		"kind": kind,
		"pos": output.get("pos", Vector2.ZERO),
		"aim": direction.normalized() if direction.length_squared() > 0.0 else Vector2.RIGHT,
		"length": maxf(0.0, float(output.get("length", 0.0))),
		"width": maxf(1.0, float(output.get("width", 1.0))),
		"ttl": maxf(0.0, float(output.get("ttl", 0.0))),
		"age": 0.0,
		"overload": bool(output.get("overload", false)),
		"generation": 1 if kind == &"sunline" else 0,
	})
	return true


func sync_construct(cause_id: int, descriptor: Dictionary) -> bool:
	if bool(descriptor.get("retired", false)):
		erase(cause_id)
		return true
	var row: Dictionary = {}
	for record in records:
		if int(record["cause_id"]) == cause_id:
			row = record
			break
	if row.is_empty():
		if records.size() >= MAX_RECORDS:
			return false
		row = {"cause_id": cause_id}
		records.append(row)
	# The closing link can disappear while the anchor itself keeps its cause.
	row.erase("end")
	row.merge(descriptor, true)
	row["age"] = 0.0
	row["ttl"] = maxf(0.02, float(descriptor.get("ttl", 0.0)))
	row["construct"] = true
	queue_redraw()
	return true


func tick(dt: float, origin: Vector2, aim: Vector2) -> void:
	contacts.tick(dt)
	_origin = origin
	for i in range(records.size() - 1, -1, -1):
		var row := records[i]
		row["age"] = float(row["age"]) + dt
		if float(row["age"]) >= float(row["ttl"]):
			records.remove_at(i)
			continue
		if bool(row.get("construct", false)) or StringName(String(row["kind"])) in [&"mirror_capture", &"sunline"]:
			continue
		row["pos"] = origin
		if not bool(row["overload"]):
			var current := row["aim"] as Vector2
			var delta := clampf(current.angle_to(aim), -1.25 * dt, 1.25 * dt)
			row["aim"] = current.rotated(delta).normalized()
	queue_redraw()


func erase(cause_id: int) -> void:
	contacts.erase(cause_id)
	for i in range(records.size() - 1, -1, -1):
		if int(records[i]["cause_id"]) == cause_id:
			records.remove_at(i)
	queue_redraw()


func present(event: EffectEvent, at: Vector2) -> void:
	if event.effect_id == &"solar_charge":
		_charge_stage = clampi(int(event.payload.get("stage", 0)), 0, 3)
		_origin = at
		queue_redraw()
		return
	if event.effect_id != &"mirror_capture":
		return
	if records.size() >= MAX_RECORDS:
		return
	records.append({"cause_id": 0, "kind": &"mirror_capture", "pos": at,
		"age": 0.0, "ttl": 0.28})
	queue_redraw()


func clear_contacts() -> void:
	contacts.clear()
	queue_redraw()


func clear() -> void:
	clear_contacts()
	records.clear()
	_charge_stage = 0
	queue_redraw()


func _process(_delta: float) -> void:
	if not records.is_empty() or not contacts.live.is_empty() or _charge_stage > 0:
		queue_redraw()


func _draw() -> void:
	var quiet := ArchetypeContactStrokes.quiet()
	contacts.draw(self, quiet)
	for row in records:
		var kind := StringName(String(row["kind"]))
		if bool(row.get("construct", false)):
			ArchetypeContactStrokes.construct(self, row, quiet)
		elif kind == &"mirror_capture":
			_draw_capture(row)
		else:
			_draw_beam(row)
	if _charge_stage > 0:
		var radius := 18.0 + float(_charge_stage) * 10.0
		var texture := _textures.get(SOLAR_CHARGE_KEY) as Texture2D
		if texture != null:
			draw_texture_rect(texture, Rect2(_origin - Vector2.ONE * radius,
				Vector2.ONE * radius * 2.0), false, Palette.glow(Palette.GOLD, 1.4))
		else:
			draw_arc(_origin, radius, 0.0, TAU, 40, Palette.glow(Palette.GOLD), 2.0, true)


func _draw_capture(row: Dictionary) -> void:
	var alpha := 1.0 - float(row["age"]) / maxf(0.001, float(row["ttl"]))
	var at := row["pos"] as Vector2
	var texture := _textures.get(MIRROR_SHARD_KEY) as Texture2D
	if texture != null:
		draw_texture_rect(texture, Rect2(at - Vector2.ONE * 16.0, Vector2.ONE * 32.0),
			false, Color(1.0, 1.0, 1.0, alpha))
	else:
		draw_arc(at, 18.0 * alpha, 0.0, TAU, 24, Color(Palette.PLAYER_ACCENT, alpha), 2.0, true)


func _draw_beam(row: Dictionary) -> void:
	var at := row["pos"] as Vector2
	var direction := (row["aim"] as Vector2).normalized()
	var length := float(row["length"])
	var width := float(row["width"])
	var alpha := clampf(1.0 - float(row["age"]) / maxf(0.001, float(row["ttl"])), 0.15, 1.0)
	var texture := _textures.get(SOLAR_BEAM_KEY) as Texture2D
	draw_set_transform(at, direction.angle(), Vector2.ONE)
	if texture != null:
		draw_texture_rect(texture, Rect2(0.0, -width * 0.5, length, width), false,
			Color(1.0, 1.0, 1.0, alpha))
	else:
		draw_line(Vector2.ZERO, Vector2.RIGHT * length, Color(Palette.GOLD, alpha), width, true)
		draw_line(Vector2.ZERO, Vector2.RIGHT * length, Color(Palette.PLAYER_ACCENT, alpha), 1.0, true)
	draw_set_transform(Vector2.ZERO)
