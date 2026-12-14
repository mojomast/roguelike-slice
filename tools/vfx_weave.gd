extends Node2D
## Deterministic contact sheet / movie. Use --fixed-fps 30 --quit-after 720.
## -- --stress instead measures a saturated emitter pool and 48 moving shots.

const TITLE := preload("res://assets/fonts/Bungee-Regular.ttf")
const BODY := preload("res://assets/fonts/ChakraPetch-SemiBold.ttf")
const PAGE := 2.4
const CELLS := 6
const ICE := Color("62efff")
const DIM := Color("94aaca")
var batch := WeaveBatch.new()
var bursts := WeaveBursts.new()
var looks: Array[WeaveLook] = []
var ids: Array[StringName] = []
var kinds: Array[StringName] = []
var titles := PackedStringArray()
var notes := PackedStringArray()
var page := -1
var clock := 0.0
var cycle := -1
var stress := false
var samples := PackedInt32Array()
var wall := PackedInt32Array()
var last := 0


func _ready() -> void:
	add_child(batch)
	stress = "--stress" in OS.get_cmdline_user_args()
	for combo in LayerLibrary.combos():
		_add(&"combo", combo.id, combo.display_name, combo.requires)
	_add(&"combo", &"combustor", "Combustor + Shock", PackedStringArray(["helix", "burn", "poison", "shock"]))
	for reaction in LayerLibrary.reactions():
		_add(&"reaction", reaction.id, reaction.display_name, PackedStringArray([reaction.a, reaction.b]))
	for recipe in FusionLibrary.recipes():
		_add(&"recipe", recipe.id, recipe.display_name, recipe.requires)
	if stress:
		samples.resize(360)
		wall.resize(360)


func _add(kind: StringName, id: StringName, title: String, layers: PackedStringArray) -> void:
	var stack := LayerStack.new()
	if kind == &"recipe":
		for essence in layers:
			stack.merge_essence(essence)
	else:
		for layer in layers:
			stack.add_layer(layer)
	looks.append(WeaveLook.resolve(&"shot", PackedStringArray(stack.order), id if kind == &"recipe" else &""))
	titles.append(title)
	notes.append("  +  ".join(layers).to_upper())
	kinds.append(kind)
	ids.append(id)


func _cell(i: int) -> Vector2:
	return Vector2(34 + (i % 3) * 407, 108 + (i / 3) * 290)


func _process(dt: float) -> void:
	if stress:
		_bench()
		return
	var next := floori(clock / PAGE) % ceili(float(ids.size()) / CELLS)
	var beat := floori(clock * 2.0 / PAGE)
	var u := fposmod(clock * 2.0 / PAGE, 1.0)
	if next != page:
		page = next
		queue_redraw()
	if beat != cycle:
		cycle = beat
		bursts.reset()
		for i in CELLS:
			var j := (page * CELLS + i) % ids.size()
			bursts.emit(kinds[j], looks[j], _cell(i) + Vector2(260, 158), ids[j], Vector2.ZERO, 79)
	batch.begin(clock, false, true)
	for i in CELLS:
		var look := looks[(page * CELLS + i) % ids.size()]
		var from := _cell(i) + Vector2(44, 158)
		# Two successive pulses make both the flight and contact legible in
		# the same frame. The gallery intentionally slows the impact envelope.
		var p := from + Vector2(216 * fposmod(u * 2.0 + 0.5, 1.0), 0)
		var a := Color(look.tail, 0.48)
		batch.line(from, p, 1.5, a)
		WeaveStrokes.dart(batch, look, p, 0, 1.95)
	if u >= 0.25:
		bursts.draw(batch)
		bursts.advance(dt * 0.5)
	batch.submit()
	clock += dt


func _draw() -> void:
	draw_rect(Rect2(0, 0, 1280, 720), Color("060c1c"))
	if stress or page < 0:
		return
	draw_string(BODY, Vector2(36, 36), "SHOTTY PEW PEW  2     /     FX LAB", 0, -1, 17, ICE)
	draw_string(TITLE, Vector2(34, 81), "Weapon weave", 0, -1, 36, Color.WHITE)
	draw_string(BODY, Vector2(1050, 72), "%02d     /     %02d" % [page + 1, ceili(ids.size() / 6.0)], 2, 192, 24, ICE)
	for i in CELLS:
		var j := (page * CELLS + i) % ids.size()
		var pos := _cell(i)
		var color := looks[j].head
		draw_rect(Rect2(pos, Vector2(392, 272)), Color("0c162e"))
		for x in 14:
			for y in 6:
				draw_circle(pos + Vector2(14 + x * 28, 83 + y * 28), 1.0, Color("243654"))
		draw_line(pos, pos + Vector2(92, 0), color, 3)
		draw_string(BODY, pos + Vector2(20, 30), String(kinds[j]).to_upper(), 0, -1, 15, color)
		draw_string(TITLE, pos + Vector2(19, 59), titles[j], 0, -1, 21, Color.WHITE)
		var font_size := 15 if notes[j].length() < 40 else 12
		draw_string(BODY, pos + Vector2(20, 254), notes[j], 0, 356, font_size, DIM)


func _bench() -> void:
	var start := Time.get_ticks_usec()
	var frame := Engine.get_process_frames()
	if frame >= 420:
		samples.sort()
		wall.sort()
		print("Weave stress, 360 frames: CPU p50/p95 %d/%d us, frame p50/p95 %d/%d us" %
				[samples[180], samples[342], wall[180], wall[342]])
		get_tree().quit()
		return
	for i in 8:
		var j := (frame + i) % ids.size()
		bursts.emit(kinds[j], looks[j], Vector2((j * 151) % 1280, (j * 239) % 720), ids[j])
	batch.begin(frame / 60.0, false, not bursts.low_detail())
	for i in LayerBalance.MAX_PROJECTILES:
		WeaveStrokes.dart(batch, looks[i], Vector2((i * 173 + frame * 6) % 1280, (i * 61) % 720), 0)
	bursts.draw(batch)
	batch.submit()
	bursts.advance(1.0 / 60.0)
	if frame >= 60:
		samples[frame - 60] = Time.get_ticks_usec() - start
		wall[frame - 60] = start - last
	last = start
