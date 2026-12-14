class_name SetPieceDef
extends Resource
## A placed moment in a track segment: an optional decoration on the terrain
## plane, plus whatever fires when it reaches the right edge of the screen
## (an enemy spawn, an effect, a stage event). Decorations never collide;
## only the segment's TerrainStrip is solid.
##
## Art: `art_path` when set, otherwise <LevelTrackDef.art_root>/<segment id>/<id>.png,
## drawn at `size` (logical px; the PNG is 1.5x that). Without the file a
## labelled placeholder box is drawn.

@export var id: StringName = &"set_piece"
## Optional explicit res:// PNG; when empty the old <art_root>/<segment id>/<id>.png rule applies.
@export var art_path: String = ""
## Segment-local position on the terrain plane (x along the segment, y from
## the top of the screen). The decoration is centred here.
@export var at: Vector2 = Vector2(1024, 360)
## Decoration size in logical px. Zero = no decoration.
@export var size: Vector2 = Vector2.ZERO
@export var label: String = ""
## Draw in front of ships.
@export var front: bool = false
## Spawned at the piece's screen position when it enters.
@export var enemy: EnemyDef
@export var vfx: StringName = &""
## Emitted as EventBus.track_event(event, segment index).
@export var event: StringName = &""
