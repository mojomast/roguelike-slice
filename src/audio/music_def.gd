class_name MusicDef
extends Resource
## One piece of music: data/music/<id>.tres. A loop (stage, boss, draft,
## title, game over) repeats from loop_offset; a sting plays once and then
## hands back to whatever the MusicDirector queued. The audio lives in
## assets/music/ (rendered with MorningDAW, see docs/MUSIC.md).

@export var id: StringName
@export var display_name: String
@export var stream: AudioStream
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
	if stream == null:
		errors.append("%s: no stream" % id)
	if kind != &"loop" and kind != &"sting":
		errors.append("%s: kind must be loop or sting" % id)
	if is_loop() and stream != null and loop_offset >= stream.get_length():
		errors.append("%s: loop_offset past the end" % id)
	return errors
