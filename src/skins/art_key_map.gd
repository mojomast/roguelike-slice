class_name ArtKeyMap
extends Resource
## Maps the game's asset keys to the file names an art set actually uses, so
## art workers can keep their own naming (enemy_drone, boss_core, bg_layer_far)
## and the game still finds it. The key itself is always tried first.
## data/art/<name>_keys.tres.

## game key -> file stems to try after the key itself, in order. A list that
## names the key itself is used exactly as written (to prefer an alias, e.g.
## an animated strip over the static sprite).
@export var aliases: Dictionary = {}
## Strips whose file name has no `_strip<N>` suffix: stem -> frame count.
@export var frame_counts: Dictionary = {}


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
