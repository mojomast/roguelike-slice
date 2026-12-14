class_name LevelDef
extends Resource
## One level: which stage it plays and how it looks. data/levels/<id>.tres.
## Everything visual is a reference, so a new art style is a new LevelDef
## (plus an art set .tres) with no code: the art set says where the PNGs are,
## the palette recolours placeholder art and UI, the VFX tint grades effects,
## the backgrounds list the parallax layers and the HUD layout lines the HUD
## widgets up with the art set's HUD frame.

@export var id: StringName
@export var display_name: String
## Play order; LevelLibrary.for_sector() walks levels by this.
@export var order: int = 1
@export var stage: StageDef
## Art set for enemies, bosses, bullets, pickups and backgrounds.
@export var art: SkinDef
## Art set answering the hero's keys first (same ship in every level).
@export var protagonist: SkinDef
@export var palette: LevelPalette
@export var vfx_tint: VfxTintProfile
@export var ambient_count: int = 18
## Parallax layers back to front. Empty = the stage's default four layers.
@export var backgrounds: Array[BackgroundLayerDef] = []
## Layers crossfaded in from the boss warning until the sector ends (the
## stage-progression variant). Empty = keep `backgrounds`.
@export var boss_backgrounds: Array[BackgroundLayerDef] = []
## HUD widget placement and art keys. Empty = the plain procedural HUD.
@export var hud: HudLayoutDef
## Stage loop for this level (data/music/). Empty = the soundtrack's default.
@export var music: MusicDef
## Boss loop for this level. Empty = the soundtrack's shared boss theme.
@export var boss_music: MusicDef
## Full-length scrolling track (segments, terrain, set pieces). Empty = the
## stage's timeline over tiled `backgrounds`.
@export var track: LevelTrackDef


## Problems with this level's data (empty = valid).
func validate() -> PackedStringArray:
	var errors := PackedStringArray()
	if id == &"":
		errors.append("level has no id")
	if stage == null:
		errors.append("%s: no stage" % id)
	if art == null:
		errors.append("%s: no art set" % id)
	elif not art.has_folders():
		errors.append("%s: art set '%s' has no folders" % [id, art.id])
	if protagonist != null and protagonist.only_keys.is_empty():
		errors.append("%s: protagonist set must list only_keys" % id)
	for list: Array[BackgroundLayerDef] in [backgrounds, boss_backgrounds]:
		for i in list.size():
			if list[i] == null or list[i].key == "":
				errors.append("%s: background %d has no key" % [id, i])
	if track != null:
		errors.append_array(track.validate())
	return errors
