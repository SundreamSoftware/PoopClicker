class_name AdvertisementService
extends RefCounted
## UMP, AdMob and independent session caps. Missing plugins default to disabled.

signal changed
signal failed(reason: String)
signal consent_updated(allowed: bool)

var rewarded := AdSlot.new()
var interstitial := AdSlot.new()
var session_start := Time.get_ticks_msec()
var last_reward_ms := -1
var last_interstitial_ms := -1
var session_count := 0
var _policy: PlatformPolicy
var _bridge: Object
var _privacy := false

func setup(config: PlatformPolicy, bridge: Object = null) -> void:
	_policy = config
	if not config.android_ads or not bridge:
		return
	_bridge = bridge
	rewarded.bind(bridge, config.android_rewarded_unit, true)
	if config.interstitial_enabled:
		interstitial.bind(bridge, config.android_interstitial_unit, false)
	rewarded.changed.connect(changed.emit)
	rewarded.closed.connect(_closed)
	interstitial.impression.connect(_record_impression)
	interstitial.closed.connect(_closed)

func on_ad(data: Dictionary) -> void:
	var slot := rewarded if data.get("rewarded", false) else interstitial
	slot.receive(str(data.get("event", "")), int(data.get("id", -1)))

func consent(data: Dictionary) -> void:
	_privacy = data.get("privacy", false)
	consent_updated.emit(data.get("allowed", false))
	var enabled: bool = data.get("ready", false) and data.get("allowed", false)
	rewarded.allow(enabled)
	interstitial.allow(enabled)
	changed.emit()

func has_privacy() -> bool:
	return _bridge != null and _privacy

func show_privacy() -> bool:
	if not has_privacy() or interstitial.showing() or rewarded.showing():
		return false
	consent({"privacy": true})
	_bridge.call("request", "privacy", "{}")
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
	if save.get("flushCount",0)<4 or save.get("totalPlayTimeMs",0)<1200000: return false
	if save.lastActiveTimestamp < save.journey.noAdsUntil or save.lastActiveTimestamp-save.journey.lastAd<600000: return false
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
