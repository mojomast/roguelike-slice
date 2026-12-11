class_name SoundtrackDef
extends Resource
## Which MusicDef plays for each game moment: data/music/soundtrack.tres.
## Stage and boss music normally come from the active LevelDef (music,
## boss_music); the stage/boss entries here are the fallback for levels
## that name none.

@export var title: MusicDef
@export var stage: MusicDef
@export var boss: MusicDef
@export var boss_warning: MusicDef
@export var draft: MusicDef
@export var stage_clear: MusicDef
@export var victory: MusicDef
@export var game_over_sting: MusicDef
@export var game_over: MusicDef
@export var power_up: MusicDef
## Stage loops by art style id, for levels and tools that pick by style.
@export var by_style: Dictionary = {}


func all_cues() -> Array[MusicDef]:
	var out: Array[MusicDef] = []
	for cue: MusicDef in [title, stage, boss, boss_warning, draft, stage_clear, victory, game_over_sting, game_over, power_up]:
		if cue != null and not out.has(cue):
			out.append(cue)
	for cue: Variant in by_style.values():
		if cue is MusicDef and not out.has(cue):
			out.append(cue)
	return out


func for_style(style: String) -> MusicDef:
	var cue: Variant = by_style.get(style)
	return cue if cue is MusicDef else stage
