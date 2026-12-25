extends SceneTree
## Post-layout regression tests against an isolated game session.
## Pass -- --capture /absolute/path with a display to save the tested views.

var app: GameRoot
var checks := 0
var failures := 0
var output := ""


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("Panel UX: ", label)


func _settle() -> void:
	for i: int in 5:
		await process_frame


func _capture(label: String) -> void:
	if output.is_empty():
		return
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	_check(image.save_png(output.path_join(label + ".png")) == OK, "capture " + label)


func _push_key(key: Key) -> void:
	for down: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = key
		event.pressed = down
		root.push_input(event, true)


func _focus_and_press(key: String) -> void:
	var page := app.panels.page as OptionsPage
	var button := page.find_child(key, true, false) as Button
	button.grab_focus()
	await _settle()
	var offset := page.scroller.scroll_vertical
	_push_key(KEY_ENTER)
	await _settle()
	var focus := root.gui_get_focus_owner()
	_check(focus != null and focus.name == key and focus != button, "restore focus " + key)
	_check(absi(page.scroller.scroll_vertical - offset) <= 1, "preserve scroll " + key)
	_push_key(KEY_TAB)
	await _settle()
	var next := root.gui_get_focus_owner()
	_check(next and next != focus and page.is_ancestor_of(next), "Tab stays inside settings after " + key)


func _gates(game: GameSession) -> void:
	app.navigate("play")
	app.navigate("flush")
	_check(app.tab == "play" and not app.dashboard.prestige.visible, "early flush hidden")
	var initial: Dictionary = game.save.runPPEarned
	game.save.runPPEarned = game.economy.flush_requirement().data()
	app._refresh()
	_check(app.flush_button.visible and not app.flush_meter.visible and app.flush_button.text.contains(Big.of(game.economy.flush_preview(game.now).flushPowerGain).fmt()+" FP"),"ready FP strip")
	app.flush_button.pressed.emit()
	_check(app.tab == "flush" and app.panels.page.confirming and game.save.flushCount == 0, "first PP threshold and safe confirmation")
	game.save.runPPEarned = initial
	app._refresh()
	_check(app.flush_meter.visible and not app.flush_button.visible, "progress strip below threshold")
	app.navigate("shop")
	var shop := app.panels.page as ShopPage
	_check(shop.upgrade_tab.visible and not shop.auto_button.visible, "early shop")
	var funds: int = game.save.gtp
	game.save.gtp = int(Expansion.RULES.data.autoCosts[0])
	game.save.flushCount = 1
	shop.refresh()
	_check(shop.upgrade_tab.visible and shop.auto_button.visible, "shop thresholds")
	game.save.gtp = funds
	app.navigate("daily")
	_check(not app.panels.page.entries.dump.visible, "trial hidden")
	game.save.flushCount = 2
	app.panels.page.refresh()
	_check(app.panels.page.entries.dump.visible, "trial visible")
	for n: int in [0, 5, 7, 10, 99, 100]:
		game.save.flushCount = n
		app.navigate("journey")
		var page := app.panels.page
		for key: String in ["crew","season","album","pipes"]:
			var threshold: int = {"crew":7,"season":10,"album":10,"pipes":100}[key]
			_check((page.bar.find_child("Segment_" + key, true, false) != null) == (n >= threshold), "%s at %d" % [key,n])
	game.save.flushCount = 0


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if "--capture" in args and DisplayServer.get_name() != "headless":
		output = args[args.find("--capture") + 1]
		DirAccess.make_dir_recursive_absolute(output)
	var path := "user://panel-ux-%d-%d.json" % [OS.get_process_id(), Time.get_ticks_usec()]
	root.size = Vector2i(360, 800)
	app = (load("res://main/main.tscn") as PackedScene).instantiate()
	app.storage_path = path
	root.add_child(app)
	app.clock.stop()
	app.dialogs._ack("skip")
	var game := app.game
	_gates(game)
	game.act("language", "en")
	game.act("setting", "reducedMotion", 1)
	game.act("setting", "uiScale", 125)
	app.navigate("settings")
	await _settle()
	var page := app.panels.page as OptionsPage
	var plus := page.find_child("ScaleUp", true, false) as Button
	_check(plus.disabled and page.entries.scale.heading.text.contains("100%"), "show 100% limit at 360 px")
	_check(game.save.settings.uiScale == 1.25, "retain preferred scale when capped")
	await _focus_and_press("Segment_pl")
	_check(TranslationServer.get_locale().begins_with("pl"), "apply Polish")
	await _focus_and_press("AudioSfx")
	_check(not game.save.settings.sfx, "disable sound effects")
	await _capture("sound")
	await _focus_and_press("FPS30")
	_check(game.save.settings.fps == 30, "apply 30 FPS")
	await _focus_and_press("AudioTrack1")
	_check(game.save.settings.musicTrack == 1, "select second track")
	await _focus_and_press("AudioSfx")
	_check(game.save.settings.sfx, "restore sound effects")
	game.act("setting", "fps", 60)
	game.act("setting", "uiScale", 100)
	game.economy.credit(Big.of(15))
	app.navigate("shop")
	await _settle()
	await _capture("shop")
	var shop := app.panels.page as ShopPage
	shop._change_area("auto")
	await _settle()
	await _capture("auto")
	app.navigate("boosts")
	_check(app.tab == "store" and app.panels.page.entries.has("tap0") and app.panels.page.entries.has("production0"),
			"boost shortcut opens separate offers before activation")
	var store := app.panels.page
	await _settle()
	for placement: String in ["ad_tap", "ad_x2"]:
		var claim := store._reward_buttons[placement]
		var offer := store.entries[Journey.REWARD_ITEMS[placement]]
		store.reveal(claim)
		await _settle()
		_check(store.scroller.get_global_rect().encloses(claim.get_global_rect())
				and offer.get_global_rect().encloses(claim.get_global_rect())
				and not offer.action.get_global_rect().intersects(claim.get_global_rect()),
				"separate reward reachable below price " + placement)
		await _capture(placement)
	app.navigate("chests")
	shop = app.panels.page as ShopPage
	await _settle()
	_check(not shop.entries.has("chest_regular"), "empty inventory excludes unowned chests")
	await _settle()
	await _capture("empty")
	game.save.inventoryChests.regular = 1
	shop.refresh()
	await _settle()
	_check(shop.odds_labels.regular.is_visible_in_tree(),"odds visible before obtaining a key")
	var key := shop.entries[str(game.progress.inventory.key_offer("regular"))]
	_check(key.is_visible_in_tree() and key.get_parent() == shop.odds_labels.regular.get_parent()
			and key.get_index() > shop.odds_labels.regular.get_index(), "matching key below odds")
	var toggle := shop.find_child("Odds_regular", true, false) as Button
	toggle.pressed.emit()
	_check(not shop.odds_labels.regular.is_visible_in_tree() and not key.is_visible_in_tree(), "collapse odds and key shortcut")
	toggle.pressed.emit()
	await _settle()
	var odds := shop.odds_labels.regular
	_check(odds.is_visible_in_tree() and shop.scroller.get_global_rect().has_point(odds.get_global_rect().position), "expanded odds start in view")
	await _capture("odds")
	shop.scroller.ensure_control_visible(key)
	await _settle()
	_check(shop.scroller.get_global_rect().encloses(key.get_global_rect()), "key reachable below full list of rewards")
	if game.platform.premium():
		_check(game.act("boost", "income_boost"), "restore a running global bonus")
		app.navigate("boosts")
		await _settle()
		shop = app.panels.page as ShopPage
		_check(app.tab == "inventory" and not shop.entries.has("income_boost"), "no combined offer via active shortcut")
		_check(shop.bar.find_child("Tab_store", true, false) != null, "store still reachable")
		var duration := shop._clock(game.platform.policy.income_duration_ms)
		_check(shop.entries.active_0.heading.text == tr("P_double_tap") and shop.entries.active_1.heading.text == tr("P_double_production"), "separate running effects")
		for i: int in 2:
			_check(shop.entries["active_%d" % i].note.text == tr("P_ends_in") % duration, "existing timer retained")
		_check(game.platform.cooldown("income_boost", game.now) == game.platform.policy.boost_cooldown_ms, "cooldown retained")
		await _capture("timers")
	app.navigate("quick")
	await _settle()
	await _capture("quick")
	game.save.achievements.session_taps_1k.merge({"completed":true, "progress":1000, "discovered":true}, true)
	app.navigate("achieve")
	var awards := app.panels.page as CollectionPage
	_check(awards.entries.session_taps_1k.get_index() == 0, "claimable first without filtering")
	awards.ready_button.pressed.emit()
	await _settle()
	_check(awards.scroller.get_global_rect().encloses(awards.entries.session_taps_1k.get_global_rect()), "late ready award above fold")
	await _capture("ready")
	game.save.flushCount = 25
	game.save.flushPower = 100.0
	game.save.gtp = 1000
	app.navigate("flush")
	var prestige := app.panels.page as PrestigePage
	prestige._select("permanent")
	await _settle()
	var first := prestige.entries.rf_tap_1.action
	_check(prestige.scroller.get_global_rect().encloses(first.get_global_rect()), "royal purchase above fold")
	await _capture("permanent")
	prestige.scroller.scroll_vertical = 160
	await _settle()
	var previous := prestige.scroller.scroll_vertical
	first.pressed.emit()
	await _settle()
	_check(game.economy.level("rf_tap_1") == 1 and prestige.scroller.scroll_vertical == previous, "royal purchase retains scroll")
	prestige._select("destinations")
	await _settle()
	await _capture("worlds")
	app.queue_free()
	await _settle()
	for suffix: String in ["", ".bak", ".tmp", ".before-import"]:
		if FileAccess.file_exists(path + suffix):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path + suffix))
	print("Panel UX: ", checks, " checks, ", failures, " failures")
	quit(0 if failures == 0 else 1)
