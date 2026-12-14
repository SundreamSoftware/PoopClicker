extends SceneTree
## Exhaust every chest payout in both locales. Never open a real player save.
const Reveal := preload("res://motion/reward.gd")
var checks := 0
var failures := 0
var stage := Control.new()
var catalog := GameCatalog.load_data()


func _initialize() -> void:
	_run.call_deferred()


func _check(test: bool, label: String) -> void:
	checks += 1
	if not test:
		failures += 1
		printerr("FAIL ", label)


func _run() -> void:
	root.add_child(stage)
	stage.theme = GameStyle.build()
	for language: String in ["pl", "en"]:
		TranslationServer.set_locale(language)
		for reduced: bool in [true, false]:
			stage.size = Vector2(360, 580) if reduced else Vector2(1280, 800)
			for tier: String in catalog.CHEST_ROLLS:
				for raw: Dictionary in catalog.CHEST_ROLLS[tier]:
					var result := raw.duplicate()
					result.pp = Big.of(0 if reduced else "3.65e325")
					result.idleMultiplier = Progression.RULES.data.chestIdle
					_validate(tier, result, reduced)
			_validate("flush", {"fp": 0. if reduced else 1e29}, reduced)
	await _input_checks()
	_touch_check()
	stage.queue_free()
	await process_frame
	print("Reward animation checks: ", checks, " failures: ", failures)
	quit(0 if failures == 0 else 1)


func _show(tier: String, result: Dictionary, reduced: bool) -> Reveal:
	var view := Reveal.new()
	stage.add_child(view)
	view.setup(tier, result, reduced)
	return view


func _validate(tier: String, result: Dictionary, reduced: bool) -> void:
	var view := _show(tier, result, reduced)
	var tag: String = (
		tier + " · " + result.get("kind", "flush") + " · " + TranslationServer.get_locale()
	)
	_check(view.result_shown() == reduced, tag + " reveal timing")
	if not reduced:
		view.seek(0.55)
		_check(view.summary.modulate.a == 0.0, tag + " result initially hidden")
		if tier != "flush":
			_check(view.trunk.key.visible and not view.trunk.coins.visible, tag + " locked")
		view._process(3.)
	_check(view.result_shown() and not view.is_processing(), tag + " settled")
	_check(
		view.action.focus_next == NodePath(".") and view.action.focus_previous == NodePath("."),
		tag + " focus"
	)
	_check(
		Rect2(Vector2.ZERO, stage.size).encloses(view.card.get_global_rect()), tag + " card fits"
	)
	for item: Label in [view.title, view.summary, view.footer]:
		var text := item.tr(item.text)
		var font_size := item.get_theme_font_size("font_size")
		var width := (
			item
			. get_theme_font("font")
			. get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
			. x
		)
		_check(
			width <= item.size.x - 8. and not text.begins_with("U_") and not text.begins_with("P_"),
			tag + " text fits " + text
		)
	if tier == "flush":
		_check(
			not view.trunk and view.summary.text == "+" + Big.of(result.fp).fmt() + " FP",
			tag + " FP"
		)
	else:
		_check(view.trunk.coins.visible and not view.trunk.key.visible, tag + " unlatched")
		_check(
			view.viewport.render_target_update_mode != SubViewport.UPDATE_ALWAYS,
			tag + " idle viewport"
		)
		if result.gtp > 0:
			_check(view.summary.text == "+%d GTP" % result.gtp, tag + " GTP")
		if result.ppMinutes > 0:
			var line := view.footer.text if result.gtp > 0 else view.summary.text
			_check(line.contains("+" + result.pp.fmt() + " PP"), tag + " production credit")
			_check(view.footer.text.contains(str(int(result.ppMinutes))), tag + " minutes")
			_check(view.footer.text.contains("0 PP/s") == reduced, tag + " zero production")
		if result.idleBoostMinutes > 0:
			_check(
				view.summary.text == "×" + Big.of(result.idleMultiplier).fmt() + " PP/s",
				tag + " multiplier"
			)
			_check(
				view.footer.text.contains(str(int(result.idleBoostMinutes))), tag + " boost time"
			)
		if result.goldenShower:
			_check(view.summary.text == view.tr("Golden Poop Shower"), tag + " event")
			_check(
				view.action.text.contains(str(ceili(catalog.GOLDEN_SHOWER.durationMs / 1000.))),
				tag + " rain time"
			)
	view.free()


func _input_checks() -> void:
	var view := _show("regular", catalog.CHEST_ROLLS.regular[0], false)
	var signals: Array[String] = []
	view.skipped.connect(func() -> void: signals.append("skip"))
	view.finished.connect(func() -> void: signals.append("finish"))
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.position = Vector2(50, 50)
	click.pressed = true
	root.push_input(click, true)
	click.pressed = false
	root.push_input(click, true)
	_check(signals == ["skip"] and view.result_shown(), "first click only reveals")
	stage.size = Vector2(360, 580)
	await process_frame
	_check(
		Rect2(Vector2.ZERO, stage.size).encloses(view.card.get_global_rect()), "resize after skip"
	)
	_check(view.action.get_global_rect().size.y >= 44., "narrow action height")
	view.action.grab_focus()
	_check(view.action.has_focus(), "continue reachable by keyboard")
	view.action.pressed.emit()
	view.skip_or_finish()
	_check(signals == ["skip", "finish"], "close only once")
	view.free()


func _touch_check() -> void:
	var view := _show("flush", {"fp": 15.0}, false)
	view.seek(0.65)
	var signals: Array[String] = []
	view.skipped.connect(func() -> void: signals.append("skip"))
	view.finished.connect(func() -> void: signals.append("finish"))
	var position := view.action.get_global_rect().get_center()
	# The viewport receives an emulated mouse event before the physical touch.
	# A tap in the button area must not both skip and dismiss the modal.
	for down: bool in [true, false]:
		var mouse := InputEventMouseButton.new()
		mouse.device = InputEvent.DEVICE_ID_EMULATION
		mouse.button_index = MOUSE_BUTTON_LEFT
		mouse.position = position
		mouse.pressed = down
		root.push_input(mouse, true)
		if down:
			_check(not view.result_shown(), "synthetic mouse waits for touch")
		var touch := InputEventScreenTouch.new()
		touch.position = position
		touch.pressed = down
		root.push_input(touch, true)
	_check(signals == ["skip"] and view.result_shown(), "one touch only reveals")
	view.free()
