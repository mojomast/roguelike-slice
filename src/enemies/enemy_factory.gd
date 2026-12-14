class_name EnemyFactory
extends RefCounted
## Builds enemy Entities from EnemyDefs by composing components:
## SkinnedSprite + Health + Hitbox + Mover + Emitter + DropOnDeath + Spawner.
## New enemies are new .tres files; no code changes.

## Elites are a spawn-time stat/tint bump, never a separate EnemyDef.
const ELITE_HP_MULT := 1.8
const ELITE_POINTS_MULT := 2.5
## Warm gold, multiplied into the sprite's base tint.
const ELITE_TINT := Color(1.0, 0.84, 0.42)
## Entity meta flag set on elites, read through is_elite().
const ELITE_META := &"elite"
## Scrap banked on death and the extra cull margin for large sprites.
const SCRAP_META := &"size_scrap"
const CULL_PAD_META := &"size_cull_pad"


## `size` (from EnemySizeRoller) makes the enemy a brute, elite or giant. With
## no pick nothing is scaled, so direct builds stay exactly as authored.
static func build(def: EnemyDef, at: Vector2, mirror: bool = false, elite: bool = false,
		size: EnemySizePick = null) -> Entity:
	var e: Entity
	if def.scene:
		e = def.scene.instantiate()
		# Hand-built scenes can pin a placeholder key. The def is the art
		# the stage asked for, so the sprite follows it once the skin is on.
		var scene_sprite := e.get_component(SkinnedSprite) as SkinnedSprite
		if scene_sprite != null and def.sprite_key != "":
			scene_sprite.asset_key = def.sprite_key
	else:
		e = Entity.new()
		var sprite := SkinnedSprite.new()
		sprite.name = "Sprite"
		sprite.asset_key = def.sprite_key
		sprite.size = def.size
		sprite.flip_h = def.flip
		sprite.tint = def.tint
		e.add_child(sprite)
		var health := Health.new()
		health.name = "Health"
		health.max_hp = def.hp
		e.add_child(health)
		var mover := Mover.new()
		mover.name = "Mover"
		mover.move = def.move
		mover.mirror = mirror
		e.add_child(mover)
		var hitbox := Hitbox.new()
		hitbox.name = "Hitbox"
		hitbox.radius = def.hitbox_radius
		e.add_child(hitbox)
		if not def.patterns.is_empty():
			var emitter := Emitter.new()
			emitter.name = "Emitter"
			emitter.patterns = def.patterns
			emitter.interval = def.fire_interval
			emitter.initial_delay = def.fire_delay
			emitter.telegraph = def.telegraph
			e.add_child(emitter)
			if def.telegraph > 0.0:
				emitter.telegraphed.connect(sprite.flash.bind(0.12))
		if def.drop:
			var drop := DropOnDeath.new()
			drop.name = "Drop"
			drop.table = def.drop
			e.add_child(drop)
	if def.death_pattern:
		var burst := DeathBurst.new()
		burst.name = "DeathBurst"
		burst.pattern = def.death_pattern
		e.add_child(burst)
	if def.death_spawn != null and def.death_spawn_count > 0:
		var death_spawn := DeathSpawn.new()
		death_spawn.name = "DeathSpawn"
		death_spawn.child_def = def.death_spawn
		death_spawn.count = def.death_spawn_count
		death_spawn.spread = def.death_spawn_spread
		e.add_child(death_spawn)
	if def.spawn_id != &"":
		var spawner := Spawner.new()
		spawner.name = "Spawner"
		spawner.configure(def.spawn_id, def.spawn_interval, def.spawn_max)
		e.add_child(spawner)
	e.name = String(def.id)
	e.entity_id = def.id
	e.team = Entity.Team.ENEMY
	e.points = def.points
	if elite:
		_apply_elite(e, def)
	e.def = def
	e.position = at
	if size != null and size.tier != null:
		_apply_size(e, def, size, elite)
	if def.behavior_id != &"" or def.generated_pattern != null:
		var driver := BehaviorDriver.new()
		driver.name = "Behavior"
		driver.setup_from(def)
		e.add_child(driver)
	return e


static func is_elite(e: Entity) -> bool:
	return e != null and e.has_meta(ELITE_META)


## Elites only get more HP, more points and a warm gold tint.
static func _apply_elite(e: Entity, def: EnemyDef) -> void:
	e.set_meta(ELITE_META, true)
	var health := e.get_component(Health) as Health
	if health:
		health.max_hp = def.hp * ELITE_HP_MULT
		health.hp = health.max_hp
	e.points = int(round(float(def.points) * ELITE_POINTS_MULT))
	var sprite := e.get_component(SkinnedSprite) as SkinnedSprite
	if sprite:
		sprite.tint = sprite.tint * ELITE_TINT


## Adds the tier's stats and the live EnemySize/EnemyHpBar components. An
## elite keeps the elite HP and points above; its tier only adds size.
static func _apply_size(e: Entity, def: EnemyDef, size: EnemySizePick, elite: bool) -> void:
	var t := size.tier
	if not elite:
		var health := e.get_component(Health) as Health
		if health:
			health.max_hp = def.hp * t.hp_mult
			health.hp = health.max_hp
		e.points = int(round(float(def.points) * t.points_mult))
		var sprite := e.get_component(SkinnedSprite) as SkinnedSprite
		if sprite:
			sprite.tint = sprite.tint * t.tint
	if t.nearest_filter:
		for node in e.find_children("*", "SkinnedSprite", true, false):
			(node as SkinnedSprite).filter_override = CanvasItem.TEXTURE_FILTER_NEAREST
	e.set_meta(SCRAP_META, t.scrap)
	e.set_meta(CULL_PAD_META, def.size.x * size.scale * 0.5)
	var comp := EnemySize.new()
	comp.name = "Size"
	e.add_child(comp)
	comp.setup(t, size.scale)
	if t.bar != EnemySizeDef.Bar.NEVER and e.get_component(Health) != null:
		var bar := EnemyHpBar.new()
		bar.name = "HpBar"
		e.add_child(bar)
		var width := clampf(def.size.x * size.scale * 0.8, 36.0, 120.0)
		bar.setup(t.bar, e.health(), width, -(def.size.y * size.scale * 0.5 + 12.0))
		comp.anger_started.connect(bar.set_angry.bind(true))


static func size_tier(e: Entity) -> EnemySizeDef:
	var comp := e.get_component(EnemySize) as EnemySize if e != null else null
	return comp.tier if comp != null else null
