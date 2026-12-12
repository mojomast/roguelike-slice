class_name SegmentLayerDef
extends Resource
## One parallax layer of a track segment. The art lives at
## <LevelTrackDef.art_root>/<segment id>/<name>.png (1080 px high; see
## docs/art/LEVEL_TRACK_SPEC.md for widths).
##
## STRIP: a unique slice of one long panorama. Chunk i sits in the layer's own
## space at factor * segment start, so far layers show what's coming before
## the camera gets there, exactly as a single painted panorama would.
## LOOP: a seamless tile repeated across the screen; the tile follows the
## segment under the camera centre and crossfades at segment boundaries
## (skies and other layers too slow to read as a panorama).

enum Mode { STRIP, LOOP }

## File stem and label: sky, far, mid, near, front.
@export var name: StringName = &"far"
## Scroll factor relative to the terrain plane (1.0 = moves with the terrain).
@export_range(0.0, 2.0) var factor: float = 0.25
@export var mode: Mode = Mode.STRIP
@export var tint: Color = Color.WHITE
## Draw in front of ships (foreground girders, cables).
@export var front: bool = false
