class_name AdvertisementService
extends RefCounted
## UMP, AdMob and independent session caps. Missing plugins default to disabled.

signal changed
signal failed(reason: String)
signal consent_updated(allowed: bool)

const NOT_REQUIRED := 1
const REQUIRED := 2
const OBTAINED := 3

var rewarded := AdSlot.new()
var interstitial := AdSlot.new()
var session_start := Time.get_ticks_msec()
var last_reward_ms := -1
var last_interstitial_ms := -1
var session_count := 0
var _policy: PlatformPolicy
var _consent: Object
var _forms: Object
var _mobile: Object
var _allowed := false
var _initialized := false

func setup(config: PlatformPolicy) -> void:
	_policy = config
	if not config.android_ads or not OS.has_feature("android"):
		return
	for name: String in ["PoingGodotAdMob", "PoingGodotAdMobConsentInformation", "PoingGodotAdMobUserMessagingPlatform"]:
		if not Engine.has_singleton(name):
			return
	_mobile = Engine.get_singleton("PoingGodotAdMob")
	_consent = Engine.get_singleton("PoingGodotAdMobConsentInformation")
	_forms = Engine.get_singleton("PoingGodotAdMobUserMessagingPlatform")
	_consent.connect("on_consent_info_updated_success", _updated, CONNECT_DEFERRED)
	_consent.connect("on_consent_info_updated_failure", _error, CONNECT_DEFERRED)
	_forms.connect("on_consent_form_load_success_listener", _loaded, CONNECT_DEFERRED)
	_forms.connect("on_consent_form_load_failure_listener", _error, CONNECT_DEFERRED)
	_forms.connect("on_consent_form_dismissed", _dismissed, CONNECT_DEFERRED)
	_forms.connect("on_privacy_options_form_dismissed_listener", _privacy_result, CONNECT_DEFERRED)
	_mobile.connect("on_initialization_complete", _ready, CONNECT_DEFERRED)
	if Engine.has_singleton("PoingGodotAdMobRewardedAd"):
		rewarded.bind(Engine.get_singleton("PoingGodotAdMobRewardedAd"), config.android_rewarded_unit, true)
	if config.interstitial_enabled and Engine.has_singleton("PoingGodotAdMobInterstitialAd"):
		interstitial.bind(Engine.get_singleton("PoingGodotAdMobInterstitialAd"), config.android_interstitial_unit, false)
	rewarded.changed.connect(changed.emit)
	rewarded.closed.connect(_closed)
	interstitial.impression.connect(_record_impression)
	interstitial.closed.connect(_closed)
	_consent.call("update", {})

func _updated() -> void:
	var status: int = _consent.call("get_consent_status")
	if status == REQUIRED and _consent.call("get_is_consent_form_available"):
		_forms.call("load_consent_form")
		return
	_allow(status == NOT_REQUIRED or status == OBTAINED)

func _loaded(id: int) -> void:
	_forms.call("show", id)

func _dismissed(_id: int, error: Dictionary) -> void:
	_privacy_result(error)

func _privacy_result(error: Dictionary) -> void:
	if not error.is_empty():
		_error(error)
		return
	_allow(_consent.call("get_consent_status") in [NOT_REQUIRED, OBTAINED])

func _error(_reason: Dictionary) -> void:
	_allow(false)

func _allow(enabled: bool) -> void:
	_allowed = enabled
	consent_updated.emit(enabled)
	if enabled and not _initialized:
		_mobile.call("initialize")
	else:
		rewarded.allow(enabled)
		interstitial.allow(enabled)
	changed.emit()

func _ready(_status: Dictionary) -> void:
	_initialized = true
	rewarded.allow(_allowed)
	interstitial.allow(_allowed)

func has_privacy() -> bool:
	return _forms != null and _consent.call("get_privacy_options_requirement_status") == REQUIRED

func show_privacy() -> bool:
	if not has_privacy() or interstitial.showing() or rewarded.showing():
		return false
	_allow(false)
	_forms.call("show_privacy_options_form")
	return true

func available() -> bool:
	return rewarded.ready() and not interstitial.showing()

func show_rewarded(grant: Callable) -> bool:
	return available() and rewarded.show(_grant.bind(grant))

func _grant(grant: Callable) -> void:
	last_reward_ms = Time.get_ticks_msec()
	if grant.is_valid():
		grant.call()

func _closed(is_rewarded: bool, earned: bool) -> void:
	if is_rewarded and not earned:
		failed.emit("cancelled")
	changed.emit()

func _record_impression() -> void:
	last_interstitial_ms = Time.get_ticks_msec()
	session_count += 1

func eligible(save: Dictionary, frenzy: bool, now: int) -> bool:
	if not _policy.interstitial_enabled or save.removeAds or frenzy or save.activeEvent:
		return false
	if now - session_start < _policy.interstitial_session_age_ms or session_count >= _policy.interstitial_session_limit:
		return false
	if last_reward_ms >= 0 and now - last_reward_ms < _policy.interstitial_after_reward_ms:
		return false
	return last_interstitial_ms < 0 or now - last_interstitial_ms >= _policy.interstitial_interval_ms

func resume() -> void:
	rewarded.warm()
	interstitial.warm()

func shutdown() -> void:
	rewarded.allow(false)
	interstitial.allow(false)
