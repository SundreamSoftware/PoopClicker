extends SceneTree
## Exercise the same wallet and tab controls as the running game. Run with
## godot --headless --path godot --fixed-fps 60 --script tests/wallet_layout.gd

const SCREENS := [
	Vector2i(320,568),Vector2i(360,800),Vector2i(404,840),Vector2i(768,1024),
	Vector2i(960,540),Vector2i(1280,800),Vector2i(1366,768)
]
const BALANCES := [
	["0",-23,0.0], ["0",-SaveMigration.MAX_COUNTER,0.0],
	["0",0,0.0], ["1.234e7",1234,1234.0], ["1.234e1321",1234567,123456789.0],
	["9.99e999999999",SaveMigration.MAX_COUNTER,9.99e239]
]
var app: GameRoot
var failures := 0
var layouts := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		printerr("Wallet ", root.size, " ", app.size, " ", TranslationServer.get_locale(),
			" ", app.dashboard.pp.text, " ", label)


func _verify() -> void:
	layouts += 1
	var area := app.get_global_rect()
	var hud := app.dashboard
	if app.game.save.gtp == -23: _check(hud.gtp.text == "-23 GTP","debt sign")
	for item: Control in [hud.pp,hud.pps,hud.gtp,hud.fp,hud.mult]:
		_check(area.encloses(item.get_global_rect()),"outside window " + item.text)
	_check(hud.mult.size.x >= 44 and hud.mult.size.y >= 44,"small multiplier")
	_check(area.encloses(app.nav.get_global_rect()),"navigation outside window")
	for tab: Button in app.buttons.values():
		var fs := tab.get_theme_font_size("font_size")
		var width := tab.get_theme_font("font").get_string_size(tab.tr(tab.text),HORIZONTAL_ALIGNMENT_LEFT,-1,fs).x
		var padding := tab.get_theme_stylebox("normal").get_minimum_size().x
		_check(width + padding <= tab.size.x and tab.size.x >= 44,"clipped tab " + tab.text)


func _balance(balance: Array) -> void:
	app.game.save.currentPP = Big.of(balance[0]).data()
	app.game.save.gtp = balance[1]
	app.game.save.flushPower = balance[2]
	app.game._refresh()


func _narrow_window() -> void:
	# Match ui_smoke's direct 320 logical pixels, even where the normal scale
	# policy would choose 360. Exercise both live status rows independently.
	app.game.act("setting","uiScale",100)
	root.size = Vector2i(320,568)
	root.content_scale_size = root.size
	app.size = root.size
	app._layout()
	for balance: Array in BALANCES:
		_balance(balance)
		for tab: String in ["shop","settings","play"]:
			app.navigate(tab)
			for event: bool in [false,true]:
				app.notice.clear()
				if event:
					app.game.progress.spawn_event("golden_rain",app.game.now)
				else:
					app.notice.push(app.tr("U_BOUGHT_RATE") % "1.25")
				app._refresh()
				for frame: int in 4:
					await process_frame
				_verify()
				var area := app.get_global_rect()
				if event and tab != "play":
					_check(app.return_event.visible and area.encloses(app.return_event.get_global_rect()),"event return")
				if not event:
					_check(app.notice.visible and area.encloses(app.notice.get_global_rect()),"purchase notice")
				app.game.save.activeEvent = null
				app._refresh()


func _run() -> void:
	var path := "user://wallet-test-%d.json" % Time.get_ticks_usec()
	app = (load("res://main/main.tscn") as PackedScene).instantiate()
	app.storage_path = path
	root.add_child(app)
	app.clock.stop()
	app.dialogs._ack("skip")
	await process_frame
	app.game.save.settings.reducedMotion = true
	app.navigate("play")
	_check(UiScale.limit(Vector2i(320,568)) == 1.0,"small screen limit")
	_check(UiScale.limit(Vector2i(960,540)) == 1.0,"short window limit")
	_check(UiScale.limit(Vector2i(720,1600)) == 1.12,"portrait limit")
	for locale: String in ["en","pl"]:
		app.game.act("language",locale)
		for pixels: Vector2i in SCREENS:
			root.size = pixels
			for zoom: float in [1.0,1.25,0.85]:
				app.game.save.settings.uiScale = zoom
				app._scale_window()
				if DisplayServer.get_name() == "headless":
					app.size = root.content_scale_size
				app._layout()
				for balance: Array in BALANCES:
					_balance(balance)
					for frame: int in 4:
						await process_frame
					_verify()
		await _narrow_window()
	app.queue_free()
	await process_frame
	for suffix: String in ["",".bak",".tmp",".before-import"]:
		if FileAccess.file_exists(path+suffix):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path+suffix))
	print("Wallet layouts: ",layouts," failures: ",failures)
	var expected := BALANCES.size() * 2 * (SCREENS.size() * 3 + 3 * 2)
	quit(0 if layouts == expected and failures == 0 else 1)
