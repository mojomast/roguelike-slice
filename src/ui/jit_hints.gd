class_name JitHints
extends RefCounted
## Just-in-time hint triggers read from the live field, and the brief
## slow-motion beat that lands with a hint so it can be read mid-fight. Pure
## reads of the world: the meta shell feeds the events to HintScheduler and
## folds `scale()` into Engine.time_scale. The beat never touches gameplay
## state; the fixed step still advances 1/60 s per tick.

const CROWD_RADIUS := 110.0
const CROWD_SHOTS := 4
const SWARM_SHOTS := 18
const WING_ENEMIES := 4
## Real seconds the beat lasts, and how slow the world runs during it.
const BEAT_S := 0.5
const BEAT_SCALE := 0.35
const SWAP_SIGNAL := &"weapon_rack_changed"

var beat_left := 0.0
## Headless runs and tests leave Engine.time_scale alone unless asked.
var beat_in_headless := false


## Events for the current field: first_crowd (shots close around the ship),
## first_swarm (a screen full of shots), first_wing (a wing on screen).
static func scan(world: GameWorld) -> PackedStringArray:
	var out := PackedStringArray()
	if world == null or world.player == null or world.bullets == null or not world.running:
		return out
	var pool: BulletPool = world.bullets.pools[BulletField.Team.ENEMY]
	var origin := world.player.position
	var close := 0
	for i in pool.count:
		if pool.pos[i].distance_squared_to(origin) <= CROWD_RADIUS * CROWD_RADIUS:
			close += 1
	if close >= CROWD_SHOTS:
		out.append("first_crowd")
	if pool.count >= SWARM_SHOTS:
		out.append("first_swarm")
	var on_screen := 0
	for e in world.ctx.enemies:
		if not e.dead and world.ctx.on_screen(e.global_position):
			on_screen += 1
	if on_screen >= WING_ENEMIES:
		out.append("first_wing")
	return out


## True when the parked gun of the dual loadout holds something worth swapping to.
static func swap_ready(slot_b_line: String) -> bool:
	var text := slot_b_line.strip_edges()
	return text != "" and not text.ends_with("—")


static func has_swap_signal() -> bool:
	return EventBus.has_signal(SWAP_SIGNAL)


func beat_allowed(bot: bool, film: bool, replaying: bool) -> bool:
	if bot or film or replaying:
		return false
	return beat_in_headless or DisplayServer.get_name() != "headless"


func start_beat() -> void:
	beat_left = BEAT_S


## Counts the beat down in real seconds. True on the tick it ends.
func tick(real_dt: float) -> bool:
	if beat_left <= 0.0:
		return false
	beat_left = maxf(0.0, beat_left - real_dt)
	return beat_left <= 0.0


func scale() -> float:
	return BEAT_SCALE if beat_left > 0.0 else 1.0
