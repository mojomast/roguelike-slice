class_name CliArgs
extends RefCounted
## Parses game flags passed after `--`:
##   --seed=N  --autoplay  --film  --skin=<style id>  --level=<level id>  --skip-intro


static func parse(args: PackedStringArray) -> Dictionary:
	var out := {"seed": -1, "autoplay": false, "film": false, "skin": "", "level": "", "skip_intro": false}
	for arg in args:
		if arg.begins_with("--seed="):
			out.seed = int(arg.get_slice("=", 1))
		elif arg == "--autoplay":
			out.autoplay = true
		elif arg == "--film":
			out.film = true
		elif arg == "--skip-intro":
			out.skip_intro = true
		elif arg.begins_with("--skin="):
			out.skin = arg.get_slice("=", 1)
		elif arg.begins_with("--level="):
			out.level = arg.get_slice("=", 1)
	return out


static func from_os() -> Dictionary:
	return parse(OS.get_cmdline_user_args())
