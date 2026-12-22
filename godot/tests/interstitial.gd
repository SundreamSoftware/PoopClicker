extends SceneTree
## Exercise real flush animations with a local SDK double. No network or player saves.

var app: GameRoot
var sdk := PlatformSuite.TestBridge.new()
var failures := 0
var grants := 0

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	app = (load("res://main/main.tscn") as PackedScene).instantiate()
	app.storage_path = "user://test-interstitial-%d.json" % Time.get_ticks_usec()
	root.add_child(app)
	app.clock.stop()
	app.dialogs._ack("skip")
	app.game.save.flushCount = 1
	var policy := app.platform.policy.duplicate() as PlatformPolicy
	policy.desktop_premium = false
	policy.android_rewarded_unit = "reward-fixture"
	policy.android_interstitial_unit = "interstitial-fixture"
	app.platform.policy = policy
	app.platform.ads.setup(policy, sdk)
	var slot := app.platform.ads.interstitial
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
	# Native reconciliation is requested independently of Billing, including
	# while the slot is occupied. No timeout or resume alone clears an active ad.
	var rewarded := app.platform.ads.rewarded
	rewarded.receive("loaded", 1)
	slot.receive("loaded", 7)
	app.platform.after_flush(false)
	app._action("flush", "")
	app.dialogs.reveal.seek(2.15)
	app.dialogs.reveal.skip_or_finish()
	app.platform.ads.on_ad({"event": "shown", "rewarded": false, "id": 7})
	app.platform.ads.on_ad({"event": "impression", "rewarded": false, "id": 7})
	_check(slot.showing() and app.platform.ads.session_count == 1, "presented and counted")
	app.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	app.notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	app.clock.stop()
	_check(slot.showing() and not app.platform.ads.available(), "resume does not release active ad")
	app.notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	_check(sdk.last == "reconcile_interstitial", "focus requests native reconciliation")
	app.platform._refresh_ads()
	_check(sdk.last == "reconcile_interstitial" and slot.showing(), "refresh reconciles occupied slot")
	app.platform._show_timeout(7)
	_check(slot.showing() and not app.platform.ads.available(), "no timeout after presentation")
	# The native layer now confirms the terminal state after the game window
	# regains stable focus. Simulate replay including a duplicate impression.
	app.platform._event("ad", '{"event":"impression","rewarded":false,"id":7}')
	app.platform._event("ad", '{"event":"closed","rewarded":false,"id":7}')
	_check(not slot.showing() and app.platform.ads.available(), "confirmed dismissal restores Rewarded")
	_check(app.platform.ads.session_count == 1, "replayed impression preserves cap")
	_check(sdk.displayed == 7 and grants == 0, "recovery does not show or award")
	for blocked in ["daily_reroll","double_chest","ad_gtp","chest_repeat","double_offline","income_boost","instant_pps","golden_spawn","event_retry"]:
		_check(not app.platform.request_reward(blocked, _grant), "blocked " + blocked)
	_check(app.platform.request_reward("ad_regular", _grant), "Rewarded available after recovery")
	rewarded.receive("earned", 1)
	rewarded.receive("earned", 1)
	rewarded.receive("closed", 1)
	_check(grants == 1, "Rewarded granted once")
	slot.receive("loaded", 8)
	slot.receive("closed", 7)
	slot.receive("impression", 7)
	_check(slot.ready_id() == 8 and app.platform.ads.session_count == 1, "late terminal cannot corrupt next slot")
	for uid in [8, 9]:
		app.platform.after_flush(false)
		_check(app.platform.confirm_flush(), "show after next flush")
		slot.receive("impression", uid)
		slot.receive("closed", uid)
		slot.receive("loaded", uid + 1)
	app.platform.after_flush(false)
	_check(app.platform.ads.session_count == 3 and not app.platform.confirm_flush() and slot.ready(), "fourth impression blocked")
	app.queue_free()
	await process_frame
	print("Interstitial checks completed, failures = ", failures)
	quit(1 if failures else 0)

func _grant() -> bool:
	grants += 1
	return true

func _check(ok: bool, scenario: String) -> void:
	if not ok:
		failures += 1
		printerr("Unexpected interstitial state in ", scenario)
