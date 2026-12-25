extends SceneTree
## Runs the actual entry scene with a dedicated save. Optional -- --capture /path
## requires a rendering display. No debug graphics are injected into the scene.
const SIZES := [Vector2i(1280,800),Vector2i(404,840),Vector2i(320,568),Vector2i(768,1024),Vector2i(1366,768),Vector2i(960,540)]
const ROUTES := ["play","shop","quick","boosts","daily","achieve","collection","flush","settings","stats",
	"rooms","worlds","chest_store","chests","upgrades","rewards","more","preferences","display","audio","privacy","save","about","store","inventory"]
var app: GameRoot
var failures: Array[String] = []
var output := ""
var checks := 0

func _initialize() -> void:
	_run.call_deferred()

func _check(test: bool, label: String) -> void:
	checks += 1
	if not test:
		failures.append(label)
		printerr("FAIL ",label)

func _settle(count: int = 3) -> void:
	for i: int in count:
		await process_frame

func _capture(name: String) -> void:
	if output.is_empty(): return
	await create_timer(0.30).timeout
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	_check(image.save_webp(output.path_join(name+".webp"),false,0.93) == OK, "capture "+name)

func _size(pixels: Vector2i) -> void:
	if DisplayServer.get_name() == "headless":
		root.content_scale_size = pixels
		root.size = pixels
		app.size = pixels
		app._layout()
	else:
		root.size = pixels
	await _settle(5)

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if "--capture" in args and DisplayServer.get_name() != "headless":
		output = args[args.find("--capture")+1]
		DirAccess.make_dir_recursive_absolute(output)
	var path := "user://ui-test-%d.json" % Time.get_ticks_usec()
	app = (load("res://main/main.tscn") as PackedScene).instantiate()
	app.storage_path = path
	root.add_child(app)
	await _settle()
	var game := app.game
	_check(app.dialogs.kind == "tutorial","first run tutorial")
	app.dialogs._ack("skip")
	await _size(SIZES.front())
	app.buttons.more.pressed.emit()
	app.panels.page.entries.settings.action.pressed.emit()
	_check(app.tab == "preferences", "settings categories via More")
	app.panels.page.entries.display.action.pressed.emit()
	_check(app.tab == "display", "open display settings")
	app.buttons.shop.pressed.emit()
	await _settle()
	await _capture("desktop")
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	app.dashboard.field._gui_input(click)
	_check(game.save.tapCount == 1,"stage click")
	for i: int in 18: game.tap()
	var generator: String = game.catalog.GENERATORS[0].id
	game.advance(300)
	var buy_entry: PanelEntry = app.panels.page.entries.get(generator)
	_check(buy_entry != null and not buy_entry.action.disabled,"first generator enabled")
	if buy_entry: buy_entry.action.pressed.emit()
	_check(game.economy.level(generator) == 1,"shop purchase")
	var before := Big.of(game.save.currentPP)
	game.advance(1000)
	_check(Big.of(game.save.currentPP).gt(before),"idle accrual")
	await _settle()
	await _capture("purchase")
	for pixels: Vector2i in SIZES:
		await _size(pixels)
		for locale: String in ["en","pl"]:
			game.act("language",locale)
			for route: String in ROUTES:
				app.navigate(route)
				await _settle()
				var key := "%s %s %s" % [pixels,locale,route]
				_check(app.dashboard.visible == (app.wide or route == "play"),key+" stage")
				_check(app.sidebar.visible == (app.wide or route != "play"),key+" panel")
				if route == "collection":
					_check(not app.panels.page.entries.has("decor"), key + " no decoration catalog")
				if app.sidebar.visible:
					_check(app.panels.page != null and app.panels.page.scroller.size.y > 50,key+" scroll")
					_check(app.sidebar.get_global_rect().end.x <= app.size.x+1,key+" width")
				_check(app.nav.get_global_rect().end.y <= app.size.y+1,key+" height")
				if pixels == SIZES[1] and locale == "pl" and route in ["play","daily","shop","collection"]:
					await _capture("mobile-"+route)
				if pixels == SIZES[0] and locale == "en" and route in ["daily","achieve","collection","flush","settings","stats"]:
					await _capture(route)
	game.act("language","en")
	await _size(SIZES.front())
	app.navigate("play")
	_check(game.act("boost","income_boost"),"desktop direct reward")
	app.navigate("boosts")
	await _settle()
	_check(app.panels.page.entries.has("active_0"),"active boost countdown")
	await _capture("boosts")
	app.navigate("play")
	if not game.save.activeEvent:
		game.progress.spawn_event("golden_rain",game.now)
	game.advance(1200)
	await _settle()
	await _capture("event")
	game.save.journey.bestFlush=2
	_check(game.act("dump_start"),"daily trial")
	game.advance(3100)
	for i: int in 30: app.dialogs.hit()
	await _capture("dump")
	game.advance(60000)
	_check(game.save.dailyDumpState.activeRuntime.phase == "finished","trial result")
	app.dialogs.hit()
	_check(game.save.dailyDumpState.activeRuntime == null,"trial claimed")
	game.suspend()
	game.resume(game.now+3600000)
	_check(game.save.offlineReward != null,"offline modal")
	_check(app.dialogs.double_claim.visible,"premium reward after resume")
	await _capture("offline")
	app.dialogs.back()
	_check(game.save.offlineReward != null and app.dialogs.double_claim.visible,"back preserves double choice")
	app.dialogs._claim("offline")
	_check(game.save.offlineReward == null,"explicit claim")
	app.dialogs.transfer(true)
	var exported := app.dialogs.input.text
	app.dialogs.close()
	app.dialogs.confirm_import(exported)
	app.dialogs._replace()
	_check(game.economy.level(generator) == 1,"UI transfer")
	_check(game.act("reset"),"UI reset")
	await _settle()
	_check(game.save.tapCount == 0,"reset cleared counters")
	app.queue_free()
	await _settle()
	for suffix: String in ["",".bak",".tmp",".before-import"]:
		if FileAccess.file_exists(path+suffix): DirAccess.remove_absolute(ProjectSettings.globalize_path(path+suffix))
	print("UI checks: ",checks," failures: ",failures.size())
	quit(0 if failures.is_empty() else 1)
