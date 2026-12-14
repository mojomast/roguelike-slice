class_name WeaveBursts
extends RefCounted
## Analytic particles: an emitter owns a fixed slice of trajectories indexed
## by i, so there is no particle allocation, integration or RNG per frame.

const MAX_EMITTERS := 32
const MAX_PARTICLES := 160
const LOD_START := 12
const SIGIL_BUDGET := (WeaveBatch.CAP - WeaveBatch.SHOT_BUDGET) / MAX_EMITTERS

class Burst:
	var kind: StringName
	var id: StringName
	var at: Vector2
	var end: Vector2
	var look: WeaveLook
	var age: float
	var lifetime: float
	var radius: float
	var particles: int
	var spread: Vector2
	var signature: bool

var pool: Array[Burst] = []
var live := 0
var particles := 0
var signatures := 0
var drawn_signatures := 0
var intensity := 2
var quiet := false
var contrast := false
var slow := false


func _init() -> void:
	for i in MAX_EMITTERS:
		pool.append(Burst.new())


func reset() -> void:
	live = 0
	particles = 0
	signatures = 0
	drawn_signatures = 0
	for item in pool:
		item.look = null


func low_detail() -> bool:
	return quiet or contrast or slow or intensity < 2 or live >= LOD_START


func emit(kind: StringName, look: WeaveLook, at: Vector2, id: StringName = &"",
		end: Vector2 = Vector2.ZERO, radius: float = 38.0) -> void:
	if intensity == 0 or live >= MAX_EMITTERS:
		return
	var simple := kind == &"spark" or kind == &"muzzle" or kind == &"bounce"
	if simple and live >= MAX_EMITTERS / 2:
		return # reserve room for reactions even in a large volley
	if quiet and kind == &"muzzle":
		return
	var item := pool[live]
	live += 1
	item.kind = kind
	item.signature = kind == &"combo" or kind == &"recipe" or kind == &"reaction"
	if item.signature:
		signatures += 1
	item.look = look
	item.at = at
	item.end = end
	item.id = id
	item.age = 0.0
	item.radius = radius
	item.spread = Vector2.ZERO
	if kind == &"reaction":
		# Three elements can resolve three pairs in one tick. Unfold them
		# from the same contact instead of stamping three glyphs on top.
		var siblings := 0
		for i in live - 1:
			var other := pool[i]
			if other.kind == kind and other.at == at and other.age == 0.0:
				if siblings == 0:
					other.spread = Vector2.UP
				siblings += 1
		if siblings:
			item.spread = Vector2.UP.rotated(siblings * TAU / 3.0)
	item.lifetime = 0.19 if simple or kind == &"link" else 0.46
	var amount := look.teeth + (0 if simple else 6)
	if low_detail():
		amount = mini(amount, 2)
	if quiet or kind == &"link" or kind == &"muzzle":
		amount = 0
	item.particles = mini(amount, MAX_PARTICLES - particles)
	particles += item.particles


func advance(dt: float) -> void:
	for i in range(live - 1, -1, -1):
		var item := pool[i]
		item.age += dt
		if item.age >= item.lifetime:
			particles -= item.particles
			if item.signature:
				signatures -= 1
			item.look = null
			live -= 1
			pool[i] = pool[live]
			pool[live] = item


func draw(batch: WeaveBatch) -> void:
	# Draw entire signatures first, then spend the remaining space on
	# secondary bursts. Never run out halfway through a contact glyph.
	drawn_signatures = 0
	_draw_pass(batch, true)
	_draw_pass(batch, false)


func _draw_pass(batch: WeaveBatch, signature_pass: bool) -> void:
	for i in range(live - 1, -1, -1):
		var item := pool[i]
		if item.signature != signature_pass:
			continue
		if batch.count + SIGIL_BUDGET > WeaveBatch.CAP:
			return
		var age := item.age / item.lifetime
		var t := 0.4 if batch.quiet else age
		var alpha := (1.0 - age * age) * (0.48 if batch.quiet else 1.0)
		var a := Color(item.look.head, alpha)
		var b := Color(item.look.tail, alpha)
		var r := item.radius * (0.28 + 0.72 * (2.0 - t) * t)
		match item.kind:
			&"muzzle":
				for j in item.look.teeth:
					var u := float(j) / (item.look.teeth - 1)
					var angle := lerpf(-item.look.fan, item.look.fan, u)
					var length := item.look.length * (1.3 - t) * (1.0 - absf(u - 0.5))
					batch.core(item.at + Vector2.from_angle(angle) * length * 0.44,
							angle, length, 11.0, item.look.elements, a, b)
			&"reaction", &"combo", &"recipe":
				drawn_signatures += 1
				var center := item.at + item.spread * r * 0.68
				WeaveSigils.draw(batch, item.kind, item.id, center,
						r if item.spread.is_zero_approx() else r * 0.55, t, a, b)
			&"trigger":
				_trigger(batch, item, r, t, a, b)
			&"link":
				WeaveStrokes.link(batch, item.look, item.at, item.end, alpha)
			&"spark", &"bounce":
				batch.arc(item.at, r * 0.35, PI - item.look.fan, item.look.fan * 2, 2, a)
		if batch.quiet:
			continue
		var count := item.particles if batch.detail else mini(item.particles, 2)
		count = mini(count, WeaveBatch.CAP - batch.count - (signatures - drawn_signatures) * SIGIL_BUDGET)
		for j in count:
			var angle := j * 2.39996 + item.look.fan
			var travel := (item.look.length + item.radius) * (1.0 - t if item.id == &"implode" else t)
			var p := item.at + Vector2.from_angle(angle) * travel * (0.6 + 0.16 * (j % 4))
			WeaveStrokes.mote(batch, item.look, p, angle, j, t, alpha)


func _trigger(batch: WeaveBatch, item: Burst, r: float, t: float, a: Color, b: Color) -> void:
	var p := item.at
	match item.id:
		&"explode":
			for i in 7:
				var angle := TAU * i / 7.0
				batch.core(p + Vector2.from_angle(angle) * r * 0.61, angle,
						r, r * 0.59, item.look.elements, a, b)
		&"spawn":
			for i in 3:
				var d := Vector2.from_angle(TAU * i / 3.0)
				batch.gem(p + d * r, 18, 7, d.angle(), b)
				batch.line(p + d * r * 0.4, p + d * r, 1.8, a)
		&"lightning":
			var prev := p
			for i in 6:
				var tip := p + Vector2(9.0 * (-1 if i % 2 else 1), -r * (i + 1) * 0.4)
				batch.line(prev, tip, 3, a if i % 2 else b)
				prev = tip
		&"leech":
			var v := item.end - p
			var n := v.orthogonal().normalized() * 15.0
			var prev := p
			for i in range(1, 13):
				var u := i / 12.0
				var tip := p + v * u + n * sin(u * PI) * sin(u * TAU + t * TAU)
				batch.line(prev, tip, 4.0 if absf(u - t) < 0.09 else 1.2, b if u < t else a)
				prev = tip
		&"mark":
			for i in 4:
				var angle := PI * 0.5 * i
				batch.arc(p, r * 0.66, angle + 0.15, 1.27, 2, a)
				batch.gem(p + Vector2.from_angle(angle) * r * 0.65, r * 0.7, 5, angle, b)
		&"nova":
			batch.ring(p, r * 1.5, 2, a)
			batch.ring(p, r * 1.15, 3, b)
		&"implode":
			for i in 5:
				var angle := TAU * i / 5.0 + t * 2.0
				batch.arc(p, (1.0 - t) * item.radius, angle, 1.0, 3.5, b)
				batch.gem(p + Vector2.from_angle(angle) * (1.0 - t) * item.radius, 16, 4, angle, a)
		&"swarm":
			for i in 8:
				var angle := i * 2.4 + t * 4.0
				var tip := p + Vector2.from_angle(angle) * r * (1.0 - 0.17 * (i % 3))
				batch.gem(tip, 12, 5, angle + 1.0, b if i % 2 else a)
