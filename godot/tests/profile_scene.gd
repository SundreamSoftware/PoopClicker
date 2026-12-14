extends SceneTree
## Actual presentation timings, including rendering and autosave. Run on a display.
var app: GameRoot
var samples: Array[float] = []

func _initialize() -> void:
	_measure.call_deferred()

func _measure() -> void:
	var path := "user://profile-%d.json" % Time.get_ticks_usec()
	app = (load("res://main/main.tscn") as PackedScene).instantiate()
	app.storage_path = path
	root.add_child(app)
	app.game.act("tutorial","skip")
	app.game.economy.rng.seed = 33
	app.navigate("shop")
	for i: int in 35: await process_frame
	print("Adapter: ",RenderingServer.get_video_adapter_name()," / ",root.size)
	for scenario: String in ["idle","tapping","rain"]:
		if scenario == "rain":
			app.game.progress.spawn_event("golden_rain",app.game.now)
		samples.clear()
		var start := Time.get_ticks_usec()
		var previous := start
		var next := start
		for i: int in 120:
			if scenario != "idle" and Time.get_ticks_usec() >= next:
				app.game.tap()
				next += 100000
			await process_frame
			var stamp := Time.get_ticks_usec()
			samples.append((stamp-previous)/1000.0)
			previous = stamp
		samples.sort()
		print("%s n=%d fps=%.2f median_ms=%.2f p95_ms=%.2f max_ms=%.2f static_MiB=%.2f" % [
			scenario,samples.size(),120000000.0/(previous-start),samples[59],samples[113],samples.back(),
			Performance.get_monitor(Performance.MEMORY_STATIC)/1048576.0])
	app.queue_free()
	await process_frame
	await process_frame
	for suffix: String in ["",".bak",".tmp"]:
		if FileAccess.file_exists(path+suffix): DirAccess.remove_absolute(ProjectSettings.globalize_path(path+suffix))
	quit()
