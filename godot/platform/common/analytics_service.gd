class_name AnalyticsService
extends RefCounted
## No persistent log, identifiers or replay of pre-consent events.

signal recorded(event: String, data: Dictionary)

var _taps := 0
var _configured := false
var _allowed := false
var _initialized := false
var _core: Object
var _firebase: Object

func enable(allowed: bool) -> void:
	if _configured and _allowed == allowed:
		return
	if not Engine.has_singleton("GodotxFirebaseCore") or not Engine.has_singleton("GodotxFirebaseAnalytics"):
		return
	_configured = true
	_allowed = allowed
	if not _core:
		_core = Engine.get_singleton("GodotxFirebaseCore")
		_firebase = Engine.get_singleton("GodotxFirebaseAnalytics")
		_core.connect("core_initialized", _core_ready, CONNECT_DEFERRED)
		_firebase.connect("analytics_initialized", _analytics_ready, CONNECT_DEFERRED)
	_firebase.call("set_consent", {
		"analytics_storage": "granted" if allowed else "denied",
		"ad_storage": "denied", "ad_user_data": "denied", "ad_personalization": "denied",
	})
	_firebase.call("set_analytics_collection_enabled", allowed)
	if allowed and not _initialized:
		_core.call("initialize")

func _core_ready(success: bool) -> void:
	if success and _allowed:
		_firebase.call("initialize")

func _analytics_ready(success: bool) -> void:
	_initialized = success
	if success:
		_firebase.call("set_analytics_collection_enabled", _allowed)

func track(event: String, data: Dictionary = {}) -> void:
	if event == "tap":
		_taps += 1
		if _taps % 50 != 0:
			return
		event = "taps_aggregated"
		data = {"count": _taps}
	recorded.emit(event, data)
	if _allowed and _initialized:
		_firebase.call("log_event", event.left(40), data)
