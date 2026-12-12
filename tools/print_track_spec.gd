extends SceneTree
## Prints the per-file art table of a LevelTrackDef as Markdown, for
## docs/art/LEVEL_TRACK_SPEC.md.
## godot --headless --path . -s tools/print_track_spec.gd [-- res://path/to/track.tres]

const DEFAULT := "res://data/levels/tracks/level_1_track.tres"


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var track: LevelTrackDef = load(args[0] if args.size() > 0 else DEFAULT)
	var root := track.art_root.trim_suffix("/") + "/"
	print("| File (under `%s`) | Pixels | Kind | Scroll factor | Draw |" % root)
	print("|---|---|---|---|---|")
	for f in track.art_spec():
		var size: Vector2i = f.size
		var px := "%dx%d" % [size.x, size.y]
		if f.mode == "loop":
			px = "%d+x%d" % [size.x, size.y]
		print("| `%s` | %s | %s | %s | %s |" % [String(f.path).trim_prefix(root), px, f.mode,
			String.num(f.factor, 2), "front" if f.front else "back"])
	quit()
