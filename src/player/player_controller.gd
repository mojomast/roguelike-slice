class_name PlayerController
extends Node
## The ship's behaviour component: reads an intent source (human or
## autopilot), moves without inertia, buys power-ups, drives the options,
## weapons and shield, and handles the death/respawn cycle. Collision
## outcomes arrive from GameWorld through hit()/die().

signal respawned

const BASE_SPEED := 230.0
const SPEED_PER_LEVEL := 55.0
const FOCUS_MULT := 0.4
const FOCUS_CAP := 120.0
const HITBOX_RADIUS := 3.5
const GRAZE_RADIUS := 26.0
const RESPAWN_DELAY := 1.1
const RESPAWN_INVULN := 2.5
const SPAWN_POINT := Vector2(170, 360)
const MARGIN := Vector2(24, 20)
const BANK_UP_KEY := "player_ship_bank_up"
const BANK_DOWN_KEY := "player_ship_bank_down"
const BANK_FULL := 0.15
## Speed level from which the ship trails afterimages (cosmetic).
const AFTERIMAGE_SPEED_LEVEL := 2

## Anything with read(world, can_activate) -> PlayerIntent.
var intent_source: Variant
## Set by GameWorld. Null in fixtures that drive the controller alone.
var feel: CombatFeel
## Seconds left on a dash. Speed and i-frames read this.
var dash_time := 0.0
var alive := true
var can_respawn := true
var shield_hp := 0
var last_intent := PlayerIntent.new()
@onready var precision_view := PrecisionView.new()
var _respawn_timer := 0.0
var _regen_timer := 0.0
var _blink := 0.0
var _bank_dir := 0
var _bank_time := 0.0
var _afterimage := 0

@onready var body: Entity = get_parent()
@onready var receiver: PowerUpReceiver = body.get_component(PowerUpReceiver)
@onready var weapons: WeaponSystem = body.get_component(WeaponSystem)
@onready var options: OptionTrail = body.get_component(OptionTrail)
@onready var hitbox: Hitbox = body.get_component(Hitbox)
@onready var health: Health = body.get_component(Health)
@onready var sprite: SkinnedSprite = body.get_component(SkinnedSprite)
@onready var shield: ShieldView = body.get_component(ShieldView)


func _ready() -> void:
	precision_view.z_index = 10
	hitbox.add_child(precision_view)
	options.reset(body.position)
	var light := PointLight2D.new()
	light.texture = VfxTextures.get_texture("soft")
	light.texture_scale = 3.0
	light.color = Palette.PLAYER_ACCENT
	light.energy = 0.9
	light.position = Vector2(-26, 0)
	sprite.add_child(light)


func speed() -> float:
	var base := BASE_SPEED + SPEED_PER_LEVEL * receiver.bar.level(&"speed")
	if dash_time > 0.0:
		return base * CombatFeel.DASH_SPEED_MULT
	if last_intent.focus:
		return minf(base * FOCUS_MULT, FOCUS_CAP)
	return base


func apply_rules(rules: RuleSet) -> void:
	receiver.set_rules(rules)
	options.mode = rules.s("option_mode")
	hitbox.set_radius(HITBOX_RADIUS * rules.f("hitbox_mult"))
	options.set_count(receiver.bar.level(&"option"))


func tick(dt: float, world: WorldContext) -> void:
	if not alive:
		_respawn_timer -= dt
		if _respawn_timer <= 0.0 and can_respawn:
			_respawn(world)
		return
	var bar := receiver.bar
	var intent: PlayerIntent = intent_source.read(world, bar.highlighted() != &"" and not bar.is_maxed(bar.highlighted())) \
		if intent_source else PlayerIntent.new()
	last_intent = intent
	_update_afterimage()
	if intent.swap:
		EventBus.weapon_swap_requested.emit()
	if feel != null:
		feel.apply_player_intent(self, intent, world)
	var before := body.position
	var move := intent.move.limit_length(1.0)
	var p := body.position + move * speed() * dt
	p.x = clampf(p.x, world.bounds.position.x + MARGIN.x, world.bounds.end.x - MARGIN.x * 4.0)
	p.y = clampf(p.y, world.bounds.position.y + MARGIN.y, world.bounds.end.y - MARGIN.y)
	body.position = p
	world.player_pos = p
	options.record(p, p.distance_squared_to(before) > 0.01)
	if intent.power:
		_activate(world)
	_update_shield_regen(dt, world.rules)
	options.update(dt, world, p)
	var origins: Array[Vector2] = [p + Vector2(26, 0)]
	origins.append_array(options.positions())
	weapons.update(dt, world, intent.fire, origins, bar, options.option_angles())
	if dash_time > 0.0:
		dash_time = maxf(0.0, dash_time - dt)
	_update_bank(dt, 0.0 if Settings.reduced_motion() else move.y)
	_update_blink(dt)


## Banks the sprite while moving vertically: the slight pose first, the full
## pose after BANK_FULL seconds. Art sets without bank strips keep the ship.
func _update_bank(dt: float, vertical: float) -> void:
	var dir := 0 if absf(vertical) < 0.3 else int(signf(vertical))
	_bank_time = _bank_time + dt if dir == _bank_dir and dir != 0 else 0.0
	_bank_dir = dir
	sprite.variant = "" if dir == 0 else (BANK_UP_KEY if dir < 0 else BANK_DOWN_KEY)
	sprite.pose = 1 if _bank_time >= BANK_FULL else 0


func _activate(world: WorldContext) -> void:
	var slot := receiver.activate(body.position)
	match slot:
		&"option":
			options.set_count(receiver.bar.level(&"option"))
		&"shield":
			shield_hp = world.rules.i("shield_hits")
			_regen_timer = 0.0
			shield.visible = true


## Second Wind: while the shield is up but not full, a quiet streak of
## shield_regen_time seconds restores one hit. Any hit restarts the streak.
func _update_shield_regen(dt: float, rules: RuleSet) -> void:
	var regen_time := rules.f("shield_regen_time")
	var max_hits := rules.i("shield_hits")
	if regen_time <= 0.0 or shield_hp <= 0 or shield_hp >= max_hits:
		_regen_timer = 0.0
		return
	_regen_timer += dt
	if _regen_timer >= regen_time:
		_regen_timer = 0.0
		shield_hp = mini(shield_hp + 1, max_hits)
		shield.visible = true


## Returns true if the hit was absorbed by the shield.
func hit(at: Vector2) -> bool:
	_regen_timer = 0.0
	if shield_hp > 0:
		shield_hp -= 1
		shield.ripple(at)
		if shield_hp <= 0:
			shield.visible = false
			receiver.bar.levels[&"shield"] = 0
			receiver.announce()
		return true
	return false


func is_vulnerable() -> bool:
	return alive and not health.is_invulnerable()


func die() -> void:
	alive = false
	last_intent = PlayerIntent.new()
	_update_afterimage()
	precision_view.refresh(0.0, 0.0)
	_respawn_timer = RESPAWN_DELAY
	weapons.stop_beams()
	shield_hp = 0
	_regen_timer = 0.0
	shield.visible = false
	weapons.on_power_lost(receiver.bar.rules)
	receiver.bar.lose_power()
	options.set_count(receiver.bar.level(&"option"))
	receiver.announce()
	body.visible = false
	hitbox.detach()


func _respawn(world: WorldContext) -> void:
	alive = true
	body.position = SPAWN_POINT
	world.player_pos = SPAWN_POINT
	options.reset(SPAWN_POINT)
	var invuln := RESPAWN_INVULN
	if world.invuln_scale != 1.0:
		invuln *= world.invuln_scale
	health.invulnerable_time = invuln
	_update_blink(0.0)
	body.visible = true
	if world.combat:
		hitbox.attach(world.combat)
	respawned.emit()
	EventBus.player_respawned.emit(SPAWN_POINT)


func _update_blink(dt: float) -> void:
	precision_view.refresh(hitbox.radius if last_intent.focus else 0.0, health.invulnerable_time)
	if health.is_invulnerable() and not Settings.reduced_motion() and not AccessibilityOptions.flashes_reduced():
		_blink += dt
		sprite.modulate.a = 0.35 if int(_blink * 16.0) % 2 == 0 else 1.0
	else:
		sprite.modulate.a = 1.0


## Cosmetic speed trail: ghosts of the ship sprite once Speed is high enough.
func _update_afterimage() -> void:
	var fast := alive and not last_intent.focus and not Settings.reduced_motion() \
		and receiver.bar.level(&"speed") >= AFTERIMAGE_SPEED_LEVEL
	if fast and _afterimage == 0:
		_afterimage = VFX.attach(&"ship_afterimage", body, {"sprite": sprite})
	elif not fast and _afterimage != 0:
		VFX.stop(_afterimage)
		_afterimage = 0


func _exit_tree() -> void:
	if _afterimage != 0:
		VFX.stop(_afterimage)
		_afterimage = 0
