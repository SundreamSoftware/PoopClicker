extends SceneTree
## Regression coverage for the audit, with native root input and real disposable saves.

var app: GameRoot
var game: GameSession
var dialogs: GameDialogs
var path := "user://interaction-%d.json" % Time.get_ticks_usec()
var failures := 0
var checks := 0
var output := ""

func _initialize() -> void:
	_run.call_deferred()

func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		printerr("FAIL ",label)
		failures += 1

func _key(code: Key, shift := false, repeat := false) -> void:
	for held: bool in [true,false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.shift_pressed = shift
		event.pressed = held
		event.echo = repeat and held
		root.push_input(event,true)

func _click(control: Control) -> void:
	var position := control.get_global_rect().get_center()
	var motion := InputEventMouseMotion.new()
	motion.position = position
	root.push_input(motion,true)
	for held: bool in [true,false]:
		var event := InputEventMouseButton.new()
		event.position = position
		event.global_position = position
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = held
		root.push_input(event,true)

func _settle(count := 5) -> void:
	for i: int in count: await process_frame

func _capture(label: String) -> void:
	if output.is_empty(): return
	await create_timer(0.25).timeout
	await RenderingServer.frame_post_draw
	_check(root.get_texture().get_image().save_png(output.path_join(label+".png")) == OK,label)

func _spawn() -> void:
	app = (load("res://main/main.tscn") as PackedScene).instantiate()
	app.storage_path = path
	root.add_child(app)
	app.clock.stop()
	game = app.game
	dialogs = app.dialogs
	await _settle()

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if "--capture" in args and DisplayServer.get_name() != "headless":
		output = args[args.find("--capture")+1]
		DirAccess.make_dir_recursive_absolute(output)
	root.size = Vector2i(1280,800)
	await _spawn()
	game.act("language","pl")
	await _capture("01-start")
	dialogs._ack("skip")
	app.navigate("shop")
	game.economy.credit(Big.of(1000))
	game.advance(500)
	await _settle()
	var first: String = game.catalog.GENERATORS.front().id
	_click(app.panels.page.entries[first].action)
	_check(game.economy.level(first) == 1, "mouse purchase")
	for fps: int in [30,60]:
		game.act("setting","fps",fps)
		var count: int = game.save.tapCount
		app.panels.page.entries[first].action.grab_focus()
		_key(KEY_SPACE)
		_key(KEY_SPACE,false,true)
		_check(game.save.tapCount == count + 1 and game.economy.level(first) == 1, "one Space at %d" % fps)
	await _capture("02-purchase")
	game.persist()
	var original := game.store.export_json(game.save)
	_check(game.import_text(original),"install a pre-import checkpoint")
	await _settle()
	await _modal_and_import()
	await _trial()
	await _offline()
	await _settle()
	await _rain()
	await _finish()

func _modal_and_import() -> void:
	app.navigate("settings")
	var options := app.panels.page as OptionsPage
	options._show("reset")
	await _settle()
	var original := FileAccess.get_file_as_string(path)
	var backup := FileAccess.get_file_as_string(path+".bak")
	var checkpoint := FileAccess.get_file_as_string(path+".before-import")
	_check(not checkpoint.is_empty() and not backup.is_empty(),"fixture has both backups")
	_click(app.dashboard.mult)
	await _settle()
	_check(dialogs.kind == "factors" and game.modal_active,"modal over reset")
	await _capture("03-factors")
	for i: int in 24:
		_key(KEY_TAB, i >= 12)
		var focus := root.gui_get_focus_owner()
		_check(focus != null and dialogs.is_ancestor_of(focus),"focus inside modal %d" % i)
	options._confirm()
	_check(not game.act("reset") and options.prompt == "reset","hidden confirmation inert")
	_key(KEY_ENTER)
	await _settle()
	_check(not dialogs.visible and game.save.tapCount == 2, "Enter dismisses only active dialog")
	_check(FileAccess.get_file_as_string(path) == original,"primary unmodified")
	_check(FileAccess.get_file_as_string(path+".bak") == backup,"backup unmodified")
	_check(FileAccess.get_file_as_string(path+".before-import") == checkpoint,"checkpoint preserved")
	_check(SaveStore.new(path).restore(game.now).tapCount == 2,"reopened player unchanged")
	dialogs.transfer(false)
	dialogs.confirm_import("invalid")
	_check(dialogs.kind == "transfer" and dialogs.pending_text.is_empty() and dialogs.detail.text == dialogs.tr("U_invalid"),"invalid preview blocked")
	dialogs.confirm_import(original)
	_check(dialogs.kind == "confirm" and dialogs.detail.text.contains("UTC") and dialogs.detail.text.contains("→"),"valid preview")
	_check(FileAccess.get_file_as_string(path) == original,"preview is read-only")
	await _capture("04-preview")
	_key(KEY_ESCAPE)
	options._show("")
	app.navigate("play")
	app.notice.clear()

func _trial() -> void:
	game.save.journey.bestFlush=2
	_check(game.act("dump_start"),"daily trial")
	game.advance(3100)
	await _settle()
	var trial: Dictionary = game.save.dailyDumpState.activeRuntime
	_click(dialogs.dump_button)
	_check(trial.taps == 1,"one mouse hit")
	for fps: int in [30,60]:
		game.act("setting","fps",fps)
		var count: int = trial.taps
		dialogs.dump_button.grab_focus()
		_key(KEY_SPACE)
		_key(KEY_SPACE,false,true)
		_check(trial.taps == count + 1, "one trial hit at %d" % fps)
	_key(KEY_ESCAPE)
	_check(dialogs.kind == "abandon","abandon confirmation")
	game.advance(60000)
	_check(dialogs.kind == "dump" and trial.phase == "finished","stale question replaced")
	await _capture("05-daily")
	dialogs._leave()
	_check(game.save.dailyDumpState.activeRuntime != null,"stale discard ignored")
	dialogs.hit()
	var payout: int = game.save.gtp
	dialogs.hit()
	_check(game.save.dailyDumpState.activeRuntime == null and game.save.gtp == payout,"single claim")

func _offline() -> void:
	game.suspend()
	game.resume(game.now + 3600000)
	_check(dialogs.kind == "offline" and dialogs.double_claim.visible,"offer visible")
	var reward := Big.of(game.save.offlineReward.earned)
	var balance := Big.of(game.save.currentPP)
	_key(KEY_ESCAPE)
	_check(game.save.offlineReward != null and balance.cmp(game.save.currentPP) == 0,"back preserves offer")
	await _capture("06-offline")
	dialogs._claim("double_offline")
	_check(game.save.offlineReward == null and balance.add(reward.mul(2)).cmp(game.save.currentPP) == 0,"explicit double payout")

func _rain() -> void:
	# A fresh run removes any unrelated event scheduled during the trial.
	_check(game.act("reset"),"explicit reset outside modal")
	game.act("tutorial","skip")
	await _settle()
	root.size = Vector2i(404,840)
	if DisplayServer.get_name() == "headless":
		root.content_scale_size = root.size
		app.size = Vector2(404,840)
		app._layout()
	await _settle()
	app.navigate("chests")
	game.save.inventoryChests.regular = 1
	game.save.inventoryKeys.regular = 1
	game.save.journey.previewTier = "regular"
	game.save.journey.previewRoll = 0
	_check(game.act("chest_open","regular"),"inventory roll")
	_check(game.progress.events.spawn("golden_rain",game.now,true),"rain under modal")
	if not game.save.activeEvent:
		_check(false,"rain created")
		return
	game.advance(20000)
	var run: Dictionary = game.save.activeEvent
	_check(run.targets.is_empty() and run.spawnedCount == 0, "no hidden rain targets")
	_check(game.save.inventoryChests.regular == 0 and game.save.inventoryKeys.regular == 0, "one pair consumed")
	var persisted := SaveStore.new(path).restore(game.now)
	_check(persisted.activeEvent != null and persisted.activeEvent.has("fieldCoveredAt") and persisted.inventoryChests.regular == 0,"pending rain survives save")
	_key(KEY_SPACE)
	await _capture("07-chest-reward")
	_key(KEY_ENTER)
	await _settle()
	_check(app.tab == "boosts" and run.targets.is_empty(), "chest returns to inventory")
	app.navigate("play")
	await _settle()
	_check(app.tab == "play" and run.startedAt == game.now and not run.targets.is_empty(), "start visible rain")
	game.advance(1700)
	await _settle()
	await _capture("08-rain")
	# A live event used to disable the inventory. Opening a room chest must
	# freeze the same targets, even if the animation outlasts their deadline.
	ChestInventory.grant(game.save, 0, 2)
	game.save.journey.previewTier = "regular"
	game.save.journey.previewRoll = 0
	var gtp_before: int = game.save.gtp
	app.navigate("chests")
	await _settle()
	var open := app.panels.page.entries.chest_regular.action
	_check(not open.disabled and game.can_reward("chest_repeat", "regular"), "chest available during rain")
	open.pressed.emit()
	await _settle()
	_check(app.dialogs.reveal and app.dialogs.reveal.chest and not app.dialogs.reveal.result_shown(),
		"animated draw during an active event")
	game.advance(7000)
	_check(game.save.activeEvent == run and run.has("fieldCoveredAt") and game.save.gtp == gtp_before + 18,
		"live rain remains suspended and chest pays once")
	_key(KEY_SPACE)
	_key(KEY_ENTER)
	await _settle()
	app.navigate("shop")
	game.advance(30000)
	_check(app.return_event.visible and run.has("fieldCoveredAt"),"return control in shop")
	await _settle()
	await _capture("09-return")
	app.return_event.pressed.emit()
	_check(not app.return_event.visible and app.tab == "play" and game.now - run.startedAt == 1700,"return resumes same deadline")
	game.save.generators.plunger_intern = 10
	game.advance(100)
	game.progress.events.rng.seed = 34 # Force the optional 5 GTP roll.
	app.dashboard.field.targets.front().pressed.emit()
	game.advance(19000)
	game.advance(4000)
	app.notice.unlock("U_CHEST")
	await _settle()
	_check(app.notice.visible and app.notice.text.contains("GTP") and app.notice.text.contains("PP"),"event payout precedes achievement")
	await _capture("10-event-result")

func _finish() -> void:
	app.queue_free()
	await _settle()
	for suffix: String in ["",".bak",".tmp",".before-import"]:
		if FileAccess.file_exists(path+suffix): DirAccess.remove_absolute(ProjectSettings.globalize_path(path+suffix))
	print("Interaction checks: ",checks," failures: ",failures)
	quit(0 if failures == 0 else 1)
