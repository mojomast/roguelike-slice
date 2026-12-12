class_name SegmentDef
extends Resource
## One stretch of a LevelTrackDef: its parallax layers, terrain, set pieces,
## waves, hooks and music. Segments are laid end to end in track order;
## `width` is in terrain-plane pixels (logical, 1280x720 viewport), so at
## StageDef.scroll_speed 90 px/s a 2048 px segment lasts about 23 s.

@export var id: StringName = &"segment"
@export var display_name: String = ""
## Biome label (palette notes and placeholder captions): neon city,
## industrial, data storm, boss arena.
@export var biome: String = ""
@export var width: float = 2048.0
## Multiplies the stage scroll speed while the camera's left edge is in
## this segment.
@export_range(0.0, 4.0) var speed_scale: float = 1.0
## Parallax layers, back to front. Empty = LevelTrackDef.default_layers.
@export var layers: Array[SegmentLayerDef] = []
## Optional ceiling and floor (solid).
@export var terrain: TerrainStrip
@export var set_pieces: Array[SetPieceDef] = []
## Waves timed from the moment this segment's left edge reaches the right
## edge of the screen (WaveDef.time is relative to that).
@export var waves: Array[WaveDef] = []
## Emitted as EventBus.track_event(enter_event, index) when the camera
## centre crosses into the segment.
@export var enter_event: StringName = &""
## Stage loop to crossfade to on entering. Empty = keep the current music.
@export var music: MusicDef
## The boss fight happens here: the boss warning is timed so the camera
## arrives as the boss spawns, and scrolling eases to a stop once it does.
@export var boss_arena: bool = false
## Seconds the scroll takes to ease to a stop when the boss spawns.
@export var boss_lock_ease: float = 1.5

@export_group("Placeholder palette")
## Colours for the generated placeholder strips and the clear colour behind
## the layers. Real art ignores them.
@export var sky_top: Color = Color(0.08, 0.04, 0.16)
@export var sky_bottom: Color = Color(0.32, 0.1, 0.36)
@export var silhouette: Color = Color(0.16, 0.1, 0.3)
@export var accent: Color = Color(0.2, 0.9, 1.0)
@export var terrain_color: Color = Color(0.12, 0.1, 0.2)
