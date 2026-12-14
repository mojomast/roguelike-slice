class_name PickupField
extends Node2D
## Power capsules in the playfield. They drift left with the scroll, get
## pulled in by the capsule_magnet rule, and are collected by touching the
## ship. Collection is reported through `collected` and the EventBus.
## Essence Orbs (elite drops, id "essence_<essence>") are drawn by EssenceOrb,
## drift slower, ease toward mid-screen and have a reach of their own, so
## they are hard to miss. GameWorld routes them to the Fusion Core.

signal collected(pickup_id: StringName, at: Vector2)

const COLLECT_RADIUS := 26.0
const DRIFT := Vector2(-70, 0)
## Medals chain their value and use their own art key, with a gold fallback
## placeholder until the sprite lands in the art sets.
const MEDAL_ID := &"medal"
const MEDAL_SPRITE_KEY := "pickup_medal"
const MEDAL_TINT := Color(1.0, 0.82, 0.25)
## Bombs use their own art key with a hot fallback placeholder, like medals.
const BOMB_ID := &"bomb"
const BOMB_SPRITE_KEY := "pickup_bomb"
const BOMB_TINT := Color(1.0, 0.35, 0.12)
const ESSENCE_PREFIX := "essence_"
const ORB_DRIFT := Vector2(-40, 0)
## Orbs ease toward this height at ORB_HOME_RATE (fraction per second).
const ORB_HOME_Y := 360.0
const ORB_HOME_RATE := 0.5
## Orbs are pulled in from at least this far, magnet rule or not.
const ORB_MAGNET := 120.0
const ORB_COLLECT_RADIUS := 34.0
## Floor for the magnet pull speed, in px/s: the original flat pull. The magnet
## model may only make a pull faster than this, never slower, so pickup timing
## (and pinned autopilot seeds) match the pre-model behaviour.
const PULL_FLOOR := 420.0
## Visual only. Cyan and gold stay readable on neon (no brown, tan or rust)
## and pop against the blood-red of Crimson Vein.
const HALO_CYAN := Color(0.25, 1.75, 1.95, 0.5)
const HALO_GOLD := Color(1.9, 1.55, 0.28, 0.72)
const HALO_RIM := Color(1.0, 1.0, 1.0, 0.95)
const BOB_AMPLITUDE := 14.0
const BOB_HZ := 4.2
const PULSE_AMPLITUDE := 0.16
const PULSE_HZ := 5.5

var live: Array[Node2D] = []
var total_collected := 0
var medal_chain: MedalChain = MedalChain.new()
## The pickup magnet: reach bonus and vacuum burst state. Public so a later
## pickup or ability can call `magnet.start_vacuum`.
var magnet: MagnetModel = MagnetModel.new()


## Pull speed for a pickup at `at` inside the magnet `radius` (or anywhere while
## a vacuum burst is active): the MagnetModel speed, floored at PULL_FLOOR.
func pull_speed(at: Vector2, player_pos: Vector2, radius: float) -> float:
	var model_speed := magnet.velocity_for(at, player_pos, radius, Vector2.ZERO).length()
	return maxf(PULL_FLOOR, model_speed)


## The pickup id of an Essence Orb carrying `essence`.
static func essence_pickup_id(essence: StringName) -> StringName:
	return StringName(ESSENCE_PREFIX + String(essence))


## The essence an orb pickup id carries, or &"" for any other pickup.
static func essence_of(pickup_id: StringName) -> StringName:
	var s := String(pickup_id)
	if not s.begins_with(ESSENCE_PREFIX):
		return &""
	return StringName(s.substr(ESSENCE_PREFIX.length()))


func spawn(pickup_id: StringName, at: Vector2) -> Node2D:
	var essence := essence_of(pickup_id)
	if essence != &"":
		var orb := EssenceOrb.new()
		orb.setup(essence)
		return _track(orb, pickup_id, at)
	var c := SkinnedSprite.new()
	if pickup_id == MEDAL_ID:
		c.asset_key = MEDAL_SPRITE_KEY
		c.tint = MEDAL_TINT
	elif pickup_id == BOMB_ID:
		c.asset_key = BOMB_SPRITE_KEY
		c.tint = BOMB_TINT
	else:
		c.asset_key = String(pickup_id)
	c.size = Vector2(22, 22)
	return _track(c, pickup_id, at)


func _track(c: Node2D, pickup_id: StringName, at: Vector2) -> Node2D:
	c.position = at
	c.set_meta("pickup_id", pickup_id)
	c.set_meta("age", 0.0)
	add_child(c)
	live.append(c)
	return c


func tick(dt: float, world: WorldContext) -> void:
	var magnet_rule := world.rules.f("capsule_magnet")
	magnet.tick(dt)
	var i := 0
	while i < live.size():
		var c := live[i]
		var age: float = c.get_meta("age") + dt
		c.set_meta("age", age)
		var orb := c is EssenceOrb
		# This sine is the drift the magnet tests pin. The bright halo bobs
		# on its own in _draw and does not move the pickup.
		var p := c.position + (ORB_DRIFT if orb else DRIFT) * dt + Vector2(0, sin(age * 3.0) * 12.0 * dt)
		if orb:
			p.y += (ORB_HOME_Y - p.y) * minf(1.0, ORB_HOME_RATE * dt)
		if world.player_alive:
			var to := world.player_pos - p
			var d := to.length()
			var reach := maxf(magnet_rule, ORB_MAGNET) if orb else magnet_rule
			var radius := magnet.effective_radius(reach)
			if d > 0.0 and (magnet.is_vacuum_active() or (radius > 0.0 and d < radius)):
				p += to.normalized() * minf(d, pull_speed(p, world.player_pos, radius) * dt)
			var collect_r := ORB_COLLECT_RADIUS if orb else COLLECT_RADIUS
			# Bonus drops use a side roll so the sector stream stays put.
			# The soak bot does not take them; a player still does.
			var bot_skips := bool(c.get_meta("abundant", false)) and bool(world.get_meta(&"bot_pilot", false))
			if d < collect_r and not bot_skips:
				var id: StringName = c.get_meta("pickup_id")
				total_collected += 1
				collected.emit(id, p)
				# Orbs announce themselves as essence_infused (GameWorld), not as a capsule.
				if not orb:
					EventBus.pickup_collected.emit(id, p)
				if id == MEDAL_ID:
					EventBus.overflow_scored.emit(medal_chain.collect(), p)
				c.queue_free()
				live.remove_at(i)
				continue
		c.position = p
		if p.x < -40.0:
			if c.get_meta("pickup_id") == MEDAL_ID:
				medal_chain.miss()
			c.queue_free()
			live.remove_at(i)
			continue
		i += 1
	world.pickups = live
	queue_redraw()


## Draw-only bob. Pickup motion stays on the old drift sine.
static func halo_shift(age: float) -> Vector2:
	return Vector2(0.0, sin(age * BOB_HZ) * BOB_AMPLITUDE)


static func halo_pulse(age: float) -> float:
	return 1.0 + PULSE_AMPLITUDE * sin(age * PULSE_HZ)


func _draw() -> void:
	for c in live:
		if not is_instance_valid(c) or c is EssenceOrb:
			continue
		var age := float(c.get_meta("age", 0.0))
		var at := c.position + halo_shift(age)
		var pulse := halo_pulse(age)
		draw_circle(at, 22.0 * pulse, HALO_CYAN)
		draw_circle(at, 13.0 * pulse, HALO_GOLD)
		draw_arc(at, 16.0 * pulse, 0.0, TAU, 24, HALO_RIM, 2.0)


func clear() -> void:
	for c in live:
		c.queue_free()
	live.clear()
