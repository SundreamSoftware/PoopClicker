extends SceneTree
## Exercise real flush animations with a local SDK double. No network or player saves.

var app: GameRoot
var sdk := PlatformSuite.TestBridge.new()
var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	app = (load("res://main/main.tscn") as PackedScene).instantiate()
	app.storage_path = "user://test-interstitial-%d.json" % Time.get_ticks_usec()
	root.add_child(app)
	app.clock.stop()
	app.dialogs._ack("skip")
	app.platform.ads.session_start = -1300000
	app.game.save.flushCount = 4
	app.game.save.totalPlayTimeMs = 1300000
	var slot := app.platform.ads.interstitial
	slot.bind(sdk, "fixture", false)
	slot.allow(true)
	for scenario: String in ["late load", "skip", "close", "back", "reduced motion", "background",
			"focus lost", "purchase", "consent", "expired", "normal"]:
		app.game.save.settings.reducedMotion = scenario == "reduced motion"
		app.platform.after_flush(false)
		app._action("flush", "")
		match scenario:
			"late load": slot.receive("loaded", 1)
			"skip": app.dialogs.reveal.skip_or_finish()
			"close": app.dialogs.close()
			"background":
				app.platform.on_leave()
				app.platform.on_resume()
			"focus lost":
				app.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
				app.notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
			"purchase": app.game.save.removeAds = true
			"consent":
				app.platform.ads.consent({"allowed": false})
				app.platform.ads.consent({"allowed": true, "ready": true})
				slot.receive("loaded", 2)
			"expired":
				slot._loaded_at -= AdSlot.MAX_AGE_MS
				_check(not slot.ready(), "expiry")
				app.platform._refresh_ads()
				slot.receive("loaded", 3)
		if app.dialogs.visible:
			app.dialogs.reveal.seek(2.15)
			if scenario == "normal":
				await create_timer(1.45).timeout
			_check(sdk.displayed == 0, "no show before confirmation")
			if scenario == "back": app.dialogs.back()
			else: app.dialogs.reveal.skip_or_finish()
		_check(sdk.displayed == (3 if scenario == "normal" else 0), scenario)
		if scenario == "normal":
			_check(app.dialogs.visible and not app.platform.confirm_flush(), "single pending show")
			app.platform.cancel_interstitial()
			_check(sdk.last == "cancel_interstitial", "native cancellation")
			slot.receive("failed", 3)
			_check(not app.dialogs.visible and sdk.last == "load", "recovery")
		app.dialogs.close()
		app.game.save.removeAds = false
	slot._requested_at -= AdSlot.LOAD_TIMEOUT_MS
	slot.warm()
	slot.receive("loaded", 4)
	_check(not slot.ready(), "ignore stale load")
	slot.receive("loaded", 5)
	_check(slot.ready(), "replacement available")
	app.platform.after_flush(false)
	app._action("flush", "")
	app.dialogs.reveal.seek(2.15)
	app.dialogs.reveal.skip_or_finish()
	slot.receive("shown", 5)
	_check(not app.dialogs.visible and slot.showing(), "SDK presentation releases result")
	app.platform._show_timeout(5)
	_check(slot.showing(), "watchdog ignores presented ad")
	slot.receive("closed", 5)
	slot.receive("loaded", 6)
	app.platform.after_flush(false)
	app._action("flush", "")
	app.dialogs.reveal.seek(2.15)
	app.dialogs.reveal.skip_or_finish()
	app.platform._show_timeout(6)
	_check(not app.dialogs.visible and not slot.showing(), "missing SDK response")
	app.queue_free()
	await process_frame
	print("Interstitial checks completed, failures = ", failures)
	quit(1 if failures else 0)

func _check(ok: bool, scenario: String) -> void:
	if not ok:
		failures += 1
		printerr("Unexpected interstitial state in ", scenario)
