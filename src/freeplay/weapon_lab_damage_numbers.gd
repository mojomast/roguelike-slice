class_name WeaponLabDamageNumbers
extends Node2D
## World-space readout of accepted Health hits, including the lethal signal
## before GameWorld retires the enemy. The session owns the fixed-step clock.

const MAX_RECORDS := 32
const LIFETIME := 0.6
const MERGE_WINDOW := 0.1
const FONT := preload("res://assets/fonts/Bungee-Regular.ttf")
const FONT_SIZE := 19
const LINE_HEIGHT := 28.0

class Record:
	extends RefCounted
	var active := false
	var target_id := 0
	var amount := 0.0
	var remaining := 0.0
	var text := ""
	var width := 0.0
	var age := 0.0
	var lane := 0
	var origin := Vector2.ZERO
	var position := Vector2.ZERO


## Fixed slots; consumers can inspect active rows without retaining enemies.
var records: Array[Record] = []
var enabled := true
var _root: Node2D
var _next := 0
var _count := 0


func _init() -> void:
	z_index = 80
	for _i in MAX_RECORDS:
		records.append(Record.new())


func watch_world(world: GameWorld) -> void:
	if not is_instance_valid(world):
		detach()
		return
	if _root == world.enemies_root:
		return
	detach()
	_root = world.enemies_root
	# Catch children spawned *within* a step, before another attack can hit.
	_root.child_entered_tree.connect(_watch)
	_root.child_exiting_tree.connect(_unwatch)
	for enemy in world.ctx.enemies:
		_watch(enemy)


func _watch(node: Node) -> void:
	var enemy := node as Entity
	if enemy == null or enemy.team != Entity.Team.ENEMY or enemy.dead:
		return
	var health := enemy.health()
	if health != null:
		health.damaged.connect(_on_damage.bind(enemy.get_instance_id()))
		enemy.removed.connect(_unwatch)


func _unwatch(node: Node) -> void:
	var enemy := node as Entity
	if enemy == null or not enemy.removed.is_connected(_unwatch):
		return
	enemy.removed.disconnect(_unwatch)
	var health := enemy.health()
	if health != null:
		health.damaged.disconnect(_on_damage.bind(enemy.get_instance_id()))


func detach() -> void:
	if is_instance_valid(_root):
		_root.child_entered_tree.disconnect(_watch)
		_root.child_exiting_tree.disconnect(_unwatch)
		for child in _root.get_children():
			_unwatch(child)
	_root = null
	clear()


func _exit_tree() -> void:
	detach()


func set_enabled(value: bool) -> void:
	enabled = value
	if not enabled:
		clear()


func clear() -> void:
	for row in records:
		row.active = false
	_next = 0
	_count = 0
	queue_redraw()


func live_count() -> int:
	return _count


func _on_damage(amount: float, remaining: float, target_id: int) -> void:
	if not enabled or amount <= 0.0:
		return
	var enemy := instance_from_id(target_id) as Entity
	if enemy == null or enemy.dead:
		return
	var row: Record
	var occupied := 0
	for candidate in records:
		if not candidate.active or candidate.target_id != target_id:
			continue
		if candidate.age < MERGE_WINDOW:
			row = candidate
			break
		occupied |= 1 << candidate.lane
	if row == null:
		row = records[_next]
		_next = (_next + 1) % MAX_RECORDS
		if not row.active:
			_count += 1
		row.active = true
		row.target_id = target_id
		row.amount = 0.0
		row.age = 0.0
		row.lane = 0
		while occupied & (1 << row.lane):
			row.lane += 1
		row.origin = to_local(enemy.global_position)
		var def := enemy.def as EnemyDef
		var height := def.size.y * 0.5 if def != null else 20.0
		row.position = row.origin - Vector2(0.0, height + 10.0 + LINE_HEIGHT * row.lane)
		# Stack below a high target rather than pushing hits above the screen.
		if row.position.y < LINE_HEIGHT + FONT_SIZE:
			row.position.y = row.origin.y + height + LINE_HEIGHT * (row.lane + 1)
	else:
		# Follow a moving target during the merge window without undoing drift.
		var latest := to_local(enemy.global_position)
		row.position += latest - row.origin
		row.origin = latest
	row.amount += amount
	row.remaining = remaining
	row.text = String.num(row.amount, 2) if row.amount >= 0.01 else "<0.01"
	row.width = FONT.get_string_size(row.text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x
	queue_redraw()


func tick(dt: float) -> void:
	if _count == 0 or dt <= 0.0:
		return
	var still := Settings.reduced_motion() or AccessibilityOptions.flashes_reduced()
	for row in records:
		if not row.active:
			continue
		row.age += dt
		if row.age >= LIFETIME:
			row.active = false
			_count -= 1
		elif not still:
			row.position.y -= dt * 20.0
	queue_redraw()


func _draw() -> void:
	for row in records:
		if not row.active:
			continue
		var alpha := 1.0 - smoothstep(0.36, LIFETIME, row.age)
		var color := Palette.GOLD if row.remaining <= 0.0 else Palette.TEXT
		var at := (row.position - Vector2(row.width * 0.5, 0.0)).round()
		draw_string_outline(FONT, at, row.text, HORIZONTAL_ALIGNMENT_LEFT, -1,
			FONT_SIZE, 5, Color(Palette.BG, alpha))
		draw_string(FONT, at, row.text, HORIZONTAL_ALIGNMENT_LEFT, -1,
			FONT_SIZE, Color(color, alpha))
