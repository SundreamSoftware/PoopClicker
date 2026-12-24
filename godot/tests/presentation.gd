extends SceneTree
## Interaction and animation checks on real Controls. Uses an isolated test player.
var app: GameRoot
var failures := 0
var checks := 0

func _initialize() -> void:
	_run.call_deferred()

func _check(value: bool, test: String) -> void:
	checks += 1
	if not value:
		printerr("FAIL ",test)
		failures += 1

func _key(code: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	root.push_input(event,true)
	event.pressed = false
	root.push_input(event,true)

func _run() -> void:
	var path := "user://presentation-%d.json" % Time.get_ticks_usec()
	app = (load("res://main/main.tscn") as PackedScene).instantiate()
	app.storage_path = path
	root.add_child(app)
	await process_frame
	await process_frame
	app.dialogs._ack("skip")
	var game := app.game
	var field := app.dashboard.field
	_key(KEY_3)
	_check(app.tab == "daily","missions shortcut")
	_key(KEY_ESCAPE)
	_check(app.tab == "play","escape to game")
	_key(KEY_SPACE)
	_check(game.save.tapCount == 1,"space tap")
	for i: int in range(2,18):
		game.tap()
		if i in [2,6,10,13,17]:
			var level: int = {2:2,6:3,10:4,13:5,17:6}[i]
			_check(field.portrait.face.pose == level and field.face.texture == field.expressions[0],"face %d" % level)
	for finger: int in [0,1]:
		var touch := InputEventScreenTouch.new()
		touch.position = field.get_global_rect().get_center() + Vector2(30 * finger,0)
		touch.index = finger
		touch.pressed = true
		root.push_input(touch,true)
		touch.pressed = false
		root.push_input(touch,true)
		_check(game.save.tapCount == 18 + finger,"one tap per finger %d" % finger)
	var duplicate := InputEventMouseButton.new()
	duplicate.device = InputEvent.DEVICE_ID_EMULATION
	duplicate.button_index = MOUSE_BUTTON_LEFT
	duplicate.pressed = true
	field._gui_input(duplicate)
	_check(game.save.tapCount == 19,"ignore emulated mouse after touch")
	game.advance(4100)
	_check(field.portrait.face.pose == 1,"return to neutral")
	game.act("setting","reducedMotion",1)
	var before := field.pointer
	game.tap()
	_check(field.pointer == before,"motion reduced")
	game.act("setting","reducedMotion",0)
	game.act("setting","fps",30)
	_check(Engine.max_fps == 30,"30 FPS")
	game.act("setting","fps",60)
	_check(Engine.max_fps == 60,"60 FPS")
	for name: String in ["classic","deep","deep_alt","small"]:
		var sample := load("res://assets/P0_audio/farts/fart_%s.mp3" % name) as AudioStreamMP3
		_check(sample and sample.get_length() > 0.0, "MP3 "+name)
	for frequencies: Array in GameAudio.CUES.values():
		var cue := app.sound._samples(frequencies)
		_check(cue.data.size() > 0 and cue.get_length() > 0.0,"synthesized cue")
	_check(game.progress.spawn_event("golden_poop",game.now),"spawn")
	game.advance(700)
	_check(field.targets.front().visible, "visible target")
	field.targets.front().pressed.emit()
	_check(game.save.goldenPoopsCaught == 1 and game.save.activeEvent == null,"catch")
	game.save.inventoryChests.regular = 1
	game.save.inventoryKeys.regular = 1
	game.progress.inventory.rng.seed = 108
	_check(game.act("chest_open","regular"),"open chest")
	await _animation("regular",0)
	await _repeat_chest(path)
	game.economy.credit(Big.of(game.catalog.ECONOMY.firstFlushRequirement))
	_check(game.act("flush"),"flush")
	await _animation("flush",3)
	_check(game.save.flushCount == 1,"prestige")
	_check(not game.act("dump_start"),"trial locked before second Flush")
	game.save.journey.bestFlush=2
	_check(game.act("dump_start"),"start trial for feedback")
	game.advance(3100)
	var hits: Array[int] = []
	game.trial_tapped.connect(func() -> void: hits.append(1))
	app.dialogs.hit()
	_check(hits.size() == 1 and game.save.dailyDumpState.activeRuntime.taps == 1,"one feedback per trial tap")
	app.queue_free()
	await process_frame
	await process_frame
	for suffix: String in ["",".bak",".tmp",".before-import"]:
		if FileAccess.file_exists(path+suffix): DirAccess.remove_absolute(ProjectSettings.globalize_path(path+suffix))
	print("Presentation checks: ",checks," failures: ",failures)
	quit(0 if failures == 0 else 1)

func _animation(tier: String, level: int) -> void:
	var dialogs := app.dialogs
	_check(dialogs.kind == "sequence",tier)
	var reveal := dialogs.reveal
	if not reveal:
		_check(false,"missing reveal: "+tier)
		return
	_check(reveal.level == level and not reveal.result_shown(),"tier and initial state "+tier)
	await create_timer(0.25).timeout
	_check(reveal.time > 0 and reveal.is_visible_in_tree(),"motion advances "+tier)
	_key(KEY_SPACE)
	_check(reveal.result_shown() and not reveal.summary.text.is_empty(),"skip to summary "+tier)
	_key(KEY_ENTER)
	_check(not dialogs.visible and dialogs.reveal == null,"dismiss "+tier)
	await process_frame

func _repeat_chest(path: String) -> void:
	var game := app.game
	game.act("setting", "reducedMotion", 1)
	game.save.inventoryChests.golden = 2
	game.save.inventoryKeys.golden = 2
	game.save.journey.previewTier = "golden"
	game.save.journey.previewRoll = 13
	var before: Array = game.save.wardrobe.duplicate()
	_check(game.act("chest_open", "golden"), "first golden chest")
	var first := app.dialogs.reveal
	var item: String = game.progress.last_chest.item
	var restored := SaveStore.new(path).restore(game.now)
	_check(item in restored.wardrobePurchases and restored.wardrobe == before,
		"saved before reveal and not auto-equipped")
	_check(first.result_shown() and first.chest.again != null, "another pair available")
	_key(KEY_TAB)
	_key(KEY_TAB)
	_check(first.chest.again.has_focus(), "keyboard reaches repeat action")
	_key(KEY_ENTER)
	var second := app.dialogs.reveal
	_check(second != first and second.chest.again == null, "consume second pair and hide repeat")
	_check(game.save.inventoryChests.golden == 0, "last chest consumed")
	var after := game.save.duplicate(true)
	first.chest.again.pressed.emit()
	_check(game.save == after and second == app.dialogs.reveal, "stale repeat is inert")
	second.action.pressed.emit()
	_check(not app.dialogs.visible and game.save == after, "close without a second payout")
	await process_frame
	game.act("setting", "reducedMotion", 0)
