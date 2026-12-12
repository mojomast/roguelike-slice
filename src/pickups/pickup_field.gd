class_name PickupField
extends Node2D
## Power capsules in the playfield. They drift left with the scroll, get
## pulled in by the capsule_magnet rule, and are collected by touching the
## ship. Collection is reported through `collected` and the EventBus.

signal collected(pickup_id: StringName, at: Vector2)

const COLLECT_RADIUS := 26.0
const DRIFT := Vector2(-70, 0)
## Medals chain their value and use their own art key, with a gold fallback
## placeholder until the sprite lands in the art sets.
const MEDAL_ID := &"medal"
const MEDAL_SPRITE_KEY := "pickup_medal"
const MEDAL_TINT := Color(1.0, 0.82, 0.25)

var live: Array[Node2D] = []
var total_collected := 0
var medal_chain: MedalChain = MedalChain.new()


func spawn(pickup_id: StringName, at: Vector2) -> Node2D:
	var c := SkinnedSprite.new()
	c.asset_key = MEDAL_SPRITE_KEY if pickup_id == MEDAL_ID else String(pickup_id)
	if pickup_id == MEDAL_ID:
		c.tint = MEDAL_TINT
	c.size = Vector2(22, 22)
	c.position = at
	c.set_meta("pickup_id", pickup_id)
	c.set_meta("age", 0.0)
	add_child(c)
	live.append(c)
	return c


func tick(dt: float, world: WorldContext) -> void:
	var magnet := world.rules.f("capsule_magnet")
	var i := 0
	while i < live.size():
		var c := live[i]
		var age: float = c.get_meta("age") + dt
		c.set_meta("age", age)
		var p := c.position + DRIFT * dt + Vector2(0, sin(age * 3.0) * 12.0 * dt)
		if world.player_alive:
			var to := world.player_pos - p
			var d := to.length()
			if magnet > 0.0 and d < magnet:
				p += to.normalized() * minf(d, 420.0 * dt)
			if d < COLLECT_RADIUS:
				var id: StringName = c.get_meta("pickup_id")
				total_collected += 1
				collected.emit(id, p)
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


func clear() -> void:
	for c in live:
		c.queue_free()
	live.clear()
