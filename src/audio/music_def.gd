class_name MusicDef
extends Resource
## One piece of music: data/music/<id>.tres. A loop (stage, boss, draft,
## title, game over) repeats from loop_offset; a sting plays once and then
## hands back to whatever the MusicDirector queued. The audio lives in
## assets/music/ (rendered with an offline chip-synth renderer, see docs/MUSIC.md).
##
## Optional intensity layers: when `layers` is non-empty, it holds synced stem
## streams in canonical order [pad, bass, drums, lead] and `layer_gains_db`
## holds per-layer default gain offsets in dB. Empty `layers` plays `stream`
## as a single stream.

const LAYER_PAD := 0
const LAYER_BASS := 1
const LAYER_DRUMS := 2
const LAYER_LEAD := 3
const LAYER_COUNT := 4
const DEFAULT_LAYER_GAIN_DB := 0.0

@export var id: StringName
@export var display_name: String
@export var stream: AudioStream
## Optional stem streams in order [pad, bass, drums, lead]. Empty = single stream.
@export var layers: Array[AudioStream] = []
## Per-layer default gains in dB in the same order as `layers`.
@export var layer_gains_db: PackedFloat32Array = PackedFloat32Array()
## &"loop" or &"sting".
@export var kind: StringName = &"loop"
## Seconds into the stream where a loop restarts (0 = whole file loops).
@export var loop_offset: float = 0.0
@export var bpm: float = 120.0
@export var bars: int = 0
@export var beats_per_bar: int = 4
@export var volume_db: float = 0.0
## Art style this cue was written for ("all" = any level).
@export var art_style: String = "all"
## A sting with hold_queue lets queued loops wait until it ends (stage clear,
## boss warning). Without it, the next loop request cuts the sting.
@export var hold_queue: bool = false


func is_loop() -> bool:
	return kind == &"loop"


func is_layered() -> bool:
	return not layers.is_empty()


## Default gain offset in dB for stem `index` (falls back to DEFAULT_LAYER_GAIN_DB).
func layer_gain_db(index: int) -> float:
	if index >= 0 and index < layer_gains_db.size():
		return layer_gains_db[index]
	return DEFAULT_LAYER_GAIN_DB


## Length implied by tempo and bars (the rendered loop is cut to exactly this).
func musical_length() -> float:
	if bpm <= 0.0 or bars <= 0:
		return 0.0
	return bars * beats_per_bar * 60.0 / bpm


## Problems with this cue's data (empty = valid).
func validate() -> PackedStringArray:
	var errors := PackedStringArray()
	if id == &"":
		errors.append("music has no id")
	if not is_layered() and stream == null:
		errors.append("%s: no stream" % id)
	if is_layered():
		for i in layers.size():
			var stem := layers[i]
			if stem == null:
				errors.append("%s: layer %d has no stream" % [id, i])
			elif is_loop() and loop_offset >= stem.get_length():
				errors.append("%s: loop_offset past the end of layer %d" % [id, i])
	if kind != &"loop" and kind != &"sting":
		errors.append("%s: kind must be loop or sting" % id)
	if is_loop() and stream != null and loop_offset >= stream.get_length():
		errors.append("%s: loop_offset past the end" % id)
	return errors
