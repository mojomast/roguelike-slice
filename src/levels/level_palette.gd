class_name LevelPalette
extends Resource
## A level's colour set: clear colour, placeholder art, VFX accents and HUD.
## LevelLibrary applies it to `Palette`, which every system reads. The
## defaults here are the neon look; data/levels/palettes/<id>.tres overrides.
## Values above 1.0 bloom when HDR 2D glow is on (Forward+).

@export var id: StringName = &"default"
@export var bg := Color(0.02, 0.025, 0.06)
@export var player := Color(0.35, 0.95, 1.0)
@export var player_accent := Color(1.0, 0.55, 0.2)
@export var option := Color(1.0, 0.6, 0.15)
@export var player_bullet := Color(0.5, 1.0, 1.0)
@export var laser := Color(0.45, 0.8, 1.0)
@export var missile := Color(1.0, 0.85, 0.4)
@export var enemy := Color(1.0, 0.35, 0.45)
@export var enemy_alt := Color(0.75, 0.45, 1.0)
@export var enemy_bullet := Color(1.0, 0.3, 0.75)
@export var enemy_bullet_alt := Color(1.0, 0.7, 0.25)
@export var boss := Color(0.85, 0.3, 0.55)
@export var core := Color(0.3, 1.0, 0.6)
@export var capsule := Color(1.0, 0.3, 0.2)
@export var shield := Color(0.4, 0.75, 1.0)
@export var gold := Color(1.0, 0.82, 0.24)
@export var danger := Color(1.0, 0.2, 0.33)
@export var text := Color(0.9, 0.93, 1.0)
@export var text_dim := Color(0.55, 0.6, 0.8)
