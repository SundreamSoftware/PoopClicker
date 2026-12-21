class_name PlatformService
extends Node
## Composed once by the game. Native dependencies are acquired by capability,
## never by a mandatory autoload or an editor-installed singleton.

signal changed
signal failed(reason: String)

var policy: PlatformPolicy = preload("res://platform/policy.tres")
var auth := AuthenticationService.new()
var cloud := CloudSaveService.new()
var achievements := AchievementService.new()
var leaderboard := LeaderboardService.new()
var billing := PurchaseService.new()
var ads := AdvertisementService.new()
var analytics := AnalyticsService.new()
var reminders := ReminderService.new()

var frenzy_check := Callable()
signal flush_resolved
var _flush_ad_id := -1
var _waiting_for_show := -1
var _ump_allowed := false
var _rules: RewardRules
var _save: Callable
var _suspended := false
var _pending := Callable()

func setup(get_save: Callable, persist: Callable, catalog: Dictionary) -> void:
	_save = get_save
	_rules = RewardRules.new(policy, int(catalog.EVENT_SCHEDULER.minIntervalMs))
	billing.changed.connect(changed.emit)
	billing.failed.connect(failed.emit)
	billing.fulfilled.connect(_purchased)
	billing.restored.connect(track.bind("iap_restore"))
	ads.rewarded.impression.connect(track.bind("ad_impression", {"type": "rewarded"}))
	ads.interstitial.impression.connect(track.bind("ad_impression", {"type": "interstitial"}))
	ads.rewarded.watched.connect(track.bind("rewarded_view"))
	ads.interstitial.impression.connect(_record_interstitial)
	ads.interstitial.closed.connect(_record_close)
	ads.interstitial.presented.connect(_resolve_flush)
	ads.interstitial.impression.connect(_resolve_flush)
	ads.changed.connect(changed.emit)
	ads.failed.connect(failed.emit)
	cloud.failed.connect(failed.emit)
	auth.changed.connect(changed.emit)
	auth.setup(policy)
	cloud.setup(auth, policy)
	achievements.setup(auth, policy)
	leaderboard.setup(auth, policy)
	reminders.setup(catalog.ECONOMY)
	var bridge: Object
	if OS.has_feature("android") and Engine.has_singleton("SundreamStore"):
		bridge = Engine.get_singleton("SundreamStore")
		bridge.connect("store_event", _event, CONNECT_DEFERRED)
	billing.setup(_save, persist, catalog.IAP_PRODUCTS, bridge if policy.android_iap else null)
	analytics.bridge = bridge if policy.android_analytics else null
	ads.consent_updated.connect(_on_consent)
	ads.setup(policy, bridge)
	if bridge and policy.android_ads:
		bridge.call("request", "start_ads", "{}")
		# Check for expired inventory in long sessions without retaining a pending show.
		var refresh := Timer.new()
		refresh.wait_time = 60.0
		refresh.timeout.connect(_refresh_ads)
		add_child(refresh)
		refresh.start()
	billing.start()
	if bridge and policy.android_cloud and policy.android_iap:
		cloud.native = bridge
		billing.cloud = cloud

func _refresh_ads() -> void:
	if _suspended:
		return
	if ads.interstitial.showing():
		ads.interstitial.reconcile()
	elif not ads.rewarded.showing():
		ads.resume()

func _event(event: String, payload: String) -> void:
	var data: Variant = JSON.parse_string(payload)
	if not data is Dictionary:
		return
	match event:
		"cloud": cloud.reply(data)
		"consent": ads.consent(data)
		"ad": ads.on_ad(data)
		"ads_error": ads.consent({"allowed": false})
		_: billing.handle(event, data)

func _record_interstitial() -> void:
	var s: Dictionary = _save.call()
	s.journey.lastAd = s.lastActiveTimestamp

func _record_close(rewarded: bool, _success: bool) -> void:
	_resolve_flush()
	if not rewarded and _success: track("interstitial_close")

func premium() -> bool:
	return (_save.is_valid() and Expansion.premium(_save.call())) or policy.desktop_premium and OS.get_name() in ["Windows", "Linux", "macOS", "BSD"]

func rewards_available() -> bool:
	return not _suspended and (premium() or ads.available())

func request_reward(placement: String, grant: Callable) -> bool:
	if not rewards_available() or not grant.is_valid():
		return false
	if not Journey.REWARD_ITEMS.has(placement) and placement not in ["daily_reroll", "double_offline","double_chest","ad_gtp","chest_repeat"] and not RewardRules.COOLDOWN_KEYS.has(placement):
		return false
	if premium():
		return grant.call() != false
	return ads.show_rewarded(_earned.bind(placement, grant))

func _earned(placement: String, grant: Callable) -> void:
	if _suspended:
		_pending = _earned.bind(placement, grant)
	elif grant.is_valid() and grant.call() != false:
		track("rewarded_ad_complete", {"placement": placement})

func cooldown(placement: String, now: int) -> int:
	return _rules.cooldown(_save.call(), placement, now)

func can_apply(placement: String, now: int) -> bool:
	return _rules.can_apply(_save.call(), placement, now)

func apply_boost(placement: String, now: int, economy: Economy, progress: Progression) -> bool:
	return _rules.apply(_save.call(), placement, now, economy, progress)

func cancel_interstitial() -> void:
	_flush_ad_id = -1
	ads.interstitial.cancel_pending()

func after_flush(frenzy: bool) -> void:
	cancel_interstitial()
	if _suspended or not ads.eligible(_save.call(), frenzy, Time.get_ticks_msec()):
		return
	_flush_ad_id = ads.interstitial.ready_id()
	if _flush_ad_id < 0:
		ads.interstitial.warm()

func confirm_flush() -> bool:
	var loaded_id := _flush_ad_id
	_flush_ad_id = -1
	if loaded_id < 0 or _suspended or ads.rewarded.showing():
		return false
	if loaded_id != ads.interstitial.ready_id():
		return false
	var frenzy: bool = frenzy_check.is_valid() and frenzy_check.call()
	if not ads.eligible(_save.call(), frenzy, Time.get_ticks_msec()) or not ads.interstitial.show():
		return false
	_waiting_for_show = loaded_id
	get_tree().create_timer(3.0).timeout.connect(_show_timeout.bind(loaded_id))
	return true

func _show_timeout(id: int) -> void:
	if id == _waiting_for_show:
		ads.interstitial.expire_pending(id)

func _resolve_flush() -> void:
	if _waiting_for_show >= 0:
		_waiting_for_show = -1
		flush_resolved.emit()

func has_analytics() -> bool:
	return analytics.bridge != null

func _on_consent(allowed: bool) -> void:
	cancel_interstitial()
	_ump_allowed = allowed
	update_analytics()

func update_analytics() -> void:
	if has_analytics():
		var save: Dictionary = _save.call()
		analytics.enable(_ump_allowed and save.settings.analytics)

func has_privacy() -> bool:
	return ads.has_privacy()

func show_privacy() -> bool:
	return ads.show_privacy()

func has_notifications() -> bool:
	return reminders.available()

func update_notifications(prompt: bool) -> void:
	reminders.update(_save.call(), prompt)

func billing_available() -> bool:
	return billing.available()

func products(at_ms: int = 0) -> Array[Dictionary]:
	return billing.products(at_ms)

func _purchased(id: String) -> void:
	cancel_interstitial()
	var state: Dictionary = _save.call()
	track("iap_success", {"product":id,"flush":state.flushCount,"playSeconds":state.totalPlayTimeMs/1000})

func purchase(id: String, at_ms: int = 0) -> bool:
	var started := billing.purchase(id,at_ms)
	track("iap_start" if started else "iap_unavailable", {"product": id})
	return started

func restore() -> bool:
	return billing.restore()

func track(event: String, data: Dictionary = {}) -> void:
	analytics.track(event, data)

func sync(force := false) -> void:
	if not _save.is_valid():
		return
	if policy.android_analytics:
		update_analytics()
	auth.refresh()
	if auth.signed_in:
		var state: Dictionary = _save.call()
		achievements.sync(state, force)
		leaderboard.sync(state)

func on_leave() -> void:
	cancel_interstitial()
	_suspended = true
	update_notifications(false)
	sync(true)

func on_resume() -> void:
	_suspended = false
	reminders.cancel()
	billing.resume()
	ads.interstitial.reconcile()
	ads.resume()
	if _pending.is_valid():
		var apply := _pending
		_pending = Callable()
		apply.call()

func _exit_tree() -> void:
	ads.shutdown()
	auth.shutdown()
