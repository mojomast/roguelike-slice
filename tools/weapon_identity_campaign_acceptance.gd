extends SceneTree


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var run_seed := 40
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--seed="):
			run_seed = int(arg.trim_prefix("--seed="))
	var driver: Variant = load("res://tests/helpers/identity_campaign.gd").new()
	root.add_child(driver)
	if OS.get_cmdline_user_args().has("--candidates"):
		driver.candidates()
		driver.free()
		quit()
		return
	var result: Dictionary = driver.play(run_seed)
	print("CAMPAIGN ", JSON.stringify(result))
	driver.free()
	quit(0 if result.success else 1)
