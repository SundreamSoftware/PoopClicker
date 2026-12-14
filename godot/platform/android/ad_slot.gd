class_name AdSlot
extends RefCounted
## One preloaded full-screen ad. A stale/duplicate SDK callback cannot
## authorize a different request because each load gets a unique native ID.

signal changed
signal closed(rewarded: bool, success: bool)
signal impression

var _sdk: Object
var _unit: String
var _uid := -1
var _rewarded: bool
var _loaded := false
var _allowed := false
var _grant := Callable()
var _started := false
var _earned := false

func bind(plugin: Object, unit: String, rewarded: bool) -> void:
	if not plugin or unit.is_empty():
		return
	_rewarded = rewarded
	_unit = unit
	var prefix := "on_rewarded_ad_" if rewarded else "on_interstitial_ad_"
	var callbacks := {
		"loaded": _on_loaded,
		"failed_to_load": _on_failure,
		"failed_to_show_full_screen_content": _on_failure,
		"dismissed_full_screen_content": _on_closed,
		"impression": _on_impression,
	}
	if rewarded:
		callbacks.user_earned_reward = _on_earned
	for key: String in callbacks:
		if not plugin.has_signal(prefix + key):
			return
	_sdk = plugin
	for key: String in callbacks:
		_sdk.connect(prefix + key, callbacks[key], CONNECT_DEFERRED)

func allow(enabled: bool) -> void:
	_allowed = enabled
	if not enabled:
		_discard()
	else:
		warm()

func warm() -> void:
	if not _sdk or not _allowed or _uid >= 0:
		return
	_uid = _sdk.call("create")
	var request := {"mediation_extras": {}, "extras": {}, "google_request_agent": "Godot-PoingStudios-5.1.0"}
	_sdk.call("load", _unit, request, PackedStringArray(), _uid)

func ready() -> bool:
	return _allowed and _loaded and not _started

func showing() -> bool:
	return _started

func show(grant := Callable()) -> bool:
	if not ready() or (_rewarded and not grant.is_valid()):
		return false
	_started = true
	_loaded = false
	_grant = grant
	_sdk.call("show", _uid)
	return true

func _on_loaded(id: int) -> void:
	if id == _uid and id >= 0 and not _started:
		_loaded = true
		changed.emit()

func _on_impression(id: int) -> void:
	if id == _uid and _started:
		impression.emit()

func _on_earned(id: int, _item: Dictionary) -> void:
	if id != _uid or not _started or _earned or not _grant.is_valid():
		return
	_earned = true
	var apply := _grant
	_grant = Callable()
	apply.call()

func _on_failure(id: int, _error: Dictionary) -> void:
	if id != _uid or id < 0:
		return
	var started := _started
	_discard()
	if started:
		closed.emit(_rewarded, false)
	changed.emit()

func _on_closed(id: int) -> void:
	if id != _uid or not _started:
		return
	var success := not _rewarded or _earned
	_discard()
	closed.emit(_rewarded, success)
	warm()

func _discard() -> void:
	if _sdk and _uid >= 0:
		_sdk.call("destroy", _uid)
	_uid = -1
	_loaded = false
	_started = false
	_earned = false
	_grant = Callable()
