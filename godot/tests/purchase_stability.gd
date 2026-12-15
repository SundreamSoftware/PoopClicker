extends SceneTree
## Check screen geometry on every frame of a receipt, including its dismissal.
## Run with --fixed-fps 60 for deterministic presentation timing.

const SCREENS := [Vector2i(1280, 800), Vector2i(1920, 1080), Vector2i(360, 800)]
var app: GameRoot
var failures := 0
var layouts := 0
var frames := 0
var purchases := 0
var reported: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String, detail := "") -> void:
	if ok or label in reported:
		return
	reported.append(label)
	failures += 1
	printerr("FAIL ", root.size, " ", TranslationServer.get_locale(), " ", label, " ", detail)


func _click(position: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = position
	root.push_input(motion, true)
	for held: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = position
		event.global_position = position
		event.pressed = held
		root.push_input(event, true)


func _geometry(id: String) -> Dictionary[String, Rect2]:
	var rects: Dictionary[String, Rect2] = {}
	rects["navigation"] = app.nav.get_global_rect()
	rects["shop tab"] = app.buttons.shop.get_global_rect()
	if app.dashboard.visible:
		rects["field"] = app.dashboard.field.get_global_rect()
		rects["character"] = app.dashboard.field.character.get_global_rect()
		rects["prestige"] = app.dashboard.prestige.get_global_rect()
	if not id.is_empty() and app.panels.page.entries.has(id):
		rects["shop"] = app.sidebar.get_global_rect()
		rects["scroll area"] = app.panels.page.scroller.get_global_rect()
		rects["buy"] = app.panels.page.entries[id].action.get_global_rect()
	return rects


func _observe(id: String, initial: Dictionary[String, Rect2], scroll: int, count: int) -> void:
	for frame: int in count:
		await process_frame
		frames += 1
		var current := _geometry(id)
		for key: String in initial:
			if not current.has(key) or not initial[key].is_equal_approx(current[key]):
				_check(false, app.tab + " " + key, "%s -> %s" % [initial[key], current.get(key)])
		if not id.is_empty():
			_check(app.panels.page.scroller.scroll_vertical == scroll, "shop scroll offset")
			var row := app.panels.page.entries.get(id) as PanelEntry
			_check(row and root.gui_get_focus_owner() == row.action, app.tab + " purchase focus")


func _purchase(id: String, quantity: int) -> void:
	if not app.panels.page.entries.has(id):
		_check(false, app.tab + " missing purchase " + id)
		return
	_check(not app.panels.page.entries[id].action.disabled, "purchase enabled")
	var scroll := app.panels.page.scroller.scroll_vertical
	var before := _geometry(id)
	var level := app.game.economy.level(id)
	var point := before.buy.get_center()
	_check(before["scroll area"].has_point(point), "purchase must be accessible")
	# All clicks reuse the original pointer coordinates at a 15 Hz cadence.
	for i: int in quantity:
		_click(point)
		await _observe(id, before, scroll, 4)
		_check(app.game.economy.level(id) == level + i + 1, "one level per purchase")
		purchases += 1
	_check(app.notice.visible, "purchase feedback appears")
	# Advance receipt and any queued achievement tweens, keeping the game clock fixed.
	Engine.time_scale = 10.0
	for i: int in 120:
		if not app.notice.visible:
			break
		await _observe(id, before, scroll, 1)
	Engine.time_scale = 1.0
	await _observe(id, before, scroll, 3)
	_check(not app.notice.visible, "receipts expired")


func _settle() -> void:
	for i: int in 5:
		await process_frame


func _upgrade_and_quick() -> void:
	var page := app.panels.page as ShopPage
	var upgrades := page.find_child("Segment_upgrades", true, false) as Button
	upgrades.pressed.emit()
	page.groups.tap.pressed.emit()
	await _settle()
	await _purchase("more_fiber", 1)
	# The second level changes the advisor ranking. The item under the cursor
	# must remain the same for another click on the same panel.
	app.navigate("quick")
	await _settle()
	await _purchase("more_fiber", 2)
	app.navigate("shop")
	await _settle()


func _exercise(locale: String, size: Vector2i) -> void:
	reported.clear()
	layouts += 1
	root.size = size
	await process_frame
	var path := "user://stability-%d.json" % Time.get_ticks_usec()
	app = (load("res://main/main.tscn") as PackedScene).instantiate()
	app.storage_path = path
	root.add_child(app)
	app.clock.stop()
	app.game.act("language", locale)
	app.game.act("tutorial", "skip")
	app.dialogs.close()
	app.navigate("shop")
	app.game.save.journey.bestFlush=1
	app.game.economy.credit(Big.of(10000))
	app.game.advance(500)
	await _settle()
	app.notice.clear()
	await _settle()
	_check(app.wide == (size.x > size.y), "expected screen layout")
	await _upgrade_and_quick()
	# First generator purchase, repeated purchases past a milestone, then a different row with scroll.
	await _purchase("plunger_intern", 1)
	await _purchase("plunger_intern", 11)
	app.panels.page.scroller.scroll_vertical = 64
	await process_frame
	_check(app.panels.page.scroller.scroll_vertical > 0, "scrolled fixture")
	await _purchase("fiber_farmer", 2)
	app.navigate("play")
	await _settle()
	var on_field := _geometry("")
	app.notice.push(app.tr("U_SAVED"))
	await _observe("", on_field, 0, 5)
	_check(app.notice.visible, "save feedback appears")
	app.notice.clear()
	await _observe("", on_field, 0, 4)
	app.queue_free()
	await process_frame
	for suffix: String in ["", ".bak", ".tmp", ".before-import"]:
		if FileAccess.file_exists(path + suffix):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path + suffix))


func _run() -> void:
	for locale: String in ["en", "pl"]:
		for size: Vector2i in SCREENS:
			await _exercise(locale, size)
	print("Purchase stability: ", layouts, " layouts, ", purchases, " purchases, ", frames, " frames, ", failures, " failures")
	quit(0 if failures == 0 else 1)
