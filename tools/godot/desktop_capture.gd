extends Node
## CI loads this scene outside the release pack. The scene and its override.cfg
## are local to the smoke job. The player scene still comes from the shipped PCK.

const SIZE := Vector2i(1280, 800)
var app: GameRoot
var output: String
var failed := false


func _ready() -> void:
	_run.call_deferred()


func _check(condition: bool, message: String) -> void:
	if not condition:
		push_error(message)
		failed = true


func _frames(count: int) -> void:
	for frame: int in count:
		await get_tree().process_frame


func _capture(label: String) -> void:
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	if image == null or image.is_empty():
		_check(false, "Missing framebuffer for " + label)
		return
	_check(image.get_size() == SIZE, "Unexpected viewport size " + str(image.get_size()))
	var samples: Dictionary[int, bool] = {}
	for y: int in range(0, image.get_height(), 32):
		for x: int in range(0, image.get_width(), 32):
			samples[image.get_pixel(x, y).to_rgba32()] = true
	_check(samples.size() > 40, "Empty or flat render for " + label)
	_check(image.save_png(output.path_join(label + ".png")) == OK, "Could not save " + label)
	print(label, " ", image.get_size(), " field ", app.dashboard.field.get_global_rect())


func _run() -> void:
	print("DESKTOP_CAPTURE_STARTED ", RenderingServer.get_current_rendering_driver_name(),
			" ", RenderingServer.get_video_adapter_name())
	output = OS.get_cmdline_user_args()[0]
	get_window().size = SIZE
	await _frames(2)
	app = (load("res://main/main.tscn") as PackedScene).instantiate()
	app.storage_path = "user://qa-%d.json" % Time.get_ticks_usec()
	add_child(app)
	app.clock.stop()
	var game := app.game
	game.act("tutorial", "skip")
	app.dialogs.close()
	game.save.gtp = 15
	game.economy.credit(Big.of(1900))
	game.economy.rng.seed = 1234
	for i: int in 14:
		_check(game.act("buy", "plunger_intern"), "Could not prepare generator")
	for i: int in 2:
		_check(game.act("buy", "fiber_farmer"), "Could not prepare second generator")
	game.save.currentPP = Big.of(1290).data()
	game.advance(500)
	app.notice.clear()
	for language: String in ["pl", "en"]:
		game.act("language", language)
		app.navigate("shop")
		await _frames(15)
		_check(TranslationServer.get_locale().begins_with(language), "Wrong shop language")
		_check(app.wide and app.sidebar.is_visible_in_tree() and not app.dialogs.visible, "Missing shop")
		await _capture("shop-" + language)
	var field := app.dashboard.field.get_global_rect()
	var action := app.panels.page.entries["plunger_intern"].action
	var before := action.get_global_rect()
	action.pressed.emit()
	await _frames(12)
	_check(game.economy.level("plunger_intern") == 15 and app.notice.visible, "Missing purchase")
	_check(field.is_equal_approx(app.dashboard.field.get_global_rect()), "Purchase moved playfield")
	_check(before.is_equal_approx(action.get_global_rect()), "Purchase moved button")
	await _capture("purchase")
	app.notice.clear()
	for i: int in 20:
		game.tap()
		game.advance(50)
		await _frames(3)
	_check(game.economy.frenzy_until > game.now, "Frenzy was not reached")
	await _capture("frenzy")
	game.economy.credit(Big.of(1100))
	_check(game.act("buy", "bathroom_bard"), "Missing third generator")
	_check(game.progress.inventory.stock("regular") == 1, "Missing first chest")
	app.notice.clear()
	game.act("language", "pl")
	for route: String in ["rooms", "chests"]:
		app.navigate(route)
		await _frames(18)
		_check(app.sidebar.is_visible_in_tree() and not app.dialogs.visible, "Missing " + route)
		await _capture(route)
	if not failed:
		print("DESKTOP_CAPTURE_PASSED")
	get_tree().quit(1 if failed else 0)
