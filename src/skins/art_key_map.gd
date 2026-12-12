class_name ArtKeyMap
extends Resource
## Maps the game's asset keys to the file names an art set actually uses, so
## art workers can keep their own naming (enemy_drone, boss_final, mut_pierce)
## and the game still finds it. The key itself is always tried first.
## Also carries the per-file frame layout the art workers' asset table
## declares, for strips whose file name has no `_strip<N>` suffix.
## data/art/<name>_keys.tres.

## game key -> file stems to try after the key itself, in order. A list that
## names the key itself is used exactly as written (to prefer an alias, e.g.
## an animated strip over the static sprite).
@export var aliases: Dictionary = {}
## Strips whose file name has no `_strip<N>` suffix: stem -> frame count.
@export var frame_counts: Dictionary = {}
## stem -> how many frames make one looping pose (default: all of them).
## A 3-frame strip with loop 2 plays frames 0-1; a 3-frame boss strip with
## loop 1 holds one frame per pose (phase).
@export var loop_frames: Dictionary = {}
## stem -> frame shown while the sprite flashes from a hit (-1 = none).
@export var flash_frames: Dictionary = {}


func candidates(key: String) -> PackedStringArray:
	if not aliases.has(key):
		return PackedStringArray([key])
	var listed := PackedStringArray(aliases[key])
	if listed.has(key):
		return listed
	var out := PackedStringArray([key])
	for stem in listed:
		if not out.has(stem):
			out.append(stem)
	return out


func frames_for(stem: String) -> int:
	return maxi(1, int(frame_counts.get(stem, 1)))


func loop_for(stem: String, frames: int) -> int:
	return clampi(int(loop_frames.get(stem, frames)), 1, frames)


func flash_frame_for(stem: String, frames: int) -> int:
	var f := int(flash_frames.get(stem, -1))
	return f if f >= 0 and f < frames else -1
