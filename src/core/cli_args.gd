class_name CliArgs
extends RefCounted
## Parses game flags passed after `--`:
##   --seed=N  --autoplay  --film  --skin=<style id>  --level=<level id>  --skip-intro
##   --pressure=N (Pew Pressure 0-8, ignores the profile unlock)  --daily (Daily Run)
##   --typepew (Type Pew typing-only run)
##   --endless (after the last sector, keep going; human runs do this anyway)
##   --weave-live (woven volley at full scale; normal runs use LayerBalance.LIVE_SCALE)
##   --weave=<combo id|demo|layer,layer> (lock the bar to that combination)
##   --swap-demo (film: Sun Lance up, Event Horizon parked, swap once, then quit)


static func parse(args: PackedStringArray) -> Dictionary:
	var out := {"seed": -1, "autoplay": false, "film": false, "skin": "", "level": "", "skip_intro": false,
		"pressure": -1, "daily": false, "typepew": false, "endless": false,
		"weave_live": false, "weave": "", "swap_demo": false}
	for arg in args:
		if arg.begins_with("--seed="):
			out.seed = int(arg.get_slice("=", 1))
		elif arg.begins_with("--pressure="):
			out.pressure = clampi(int(arg.get_slice("=", 1)), 0, RunOptions.MAX_PRESSURE)
		elif arg == "--daily":
			out.daily = true
		elif arg == "--typepew":
			out.typepew = true
		elif arg == "--endless":
			out.endless = true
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
		elif arg == "--weave-live":
			out.weave_live = true
		elif arg.begins_with("--weave="):
			out.weave = arg.get_slice("=", 1)
		elif arg == "--swap-demo":
			out.swap_demo = true
	return out


static func from_os() -> Dictionary:
	return parse(OS.get_cmdline_user_args())
