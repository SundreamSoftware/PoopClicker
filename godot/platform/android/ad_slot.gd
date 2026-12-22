class_name AdSlot
extends RefCounted
## One preloaded full-screen ad. A stale/duplicate SDK callback cannot
## authorize a different request because each load gets a unique native ID.

signal changed
signal closed(rewarded: bool, success: bool)
signal impression
signal watched
signal presented

const MAX_AGE_MS := 3600000

const LOAD_TIMEOUT_MS := 60000
var _requested_at := 0
var _loaded_at := 0
var _sdk: Object
var _unit: String
var _uid := -1
var _sequence := 0
var _rewarded: bool
var _loaded := false
var _allowed := false
var _grant := Callable()
var _started := false
var _earned := false
var _impressed := false

func bind(plugin: Object, unit: String, rewarded: bool) -> void:
	if not plugin or unit.is_empty():
		return
	_rewarded = rewarded
	_unit = unit
	_sdk = plugin

func receive(event: String, id: int) -> void:
	match event:
		"loaded": _on_loaded(id)
		"shown":
			if id == _uid and _started and not _rewarded:
				presented.emit()
		"impression": _on_impression(id)
		"earned": _on_earned(id, {})
		"closed": _on_closed(id)
		"failed": _on_failure(id, {})

func allow(enabled: bool) -> void:
	_allowed = enabled
	if not enabled:
		var was_showing := _started
		cancel_pending()
		_discard()
		if was_showing:
			closed.emit(_rewarded, false)
	else:
		warm()

func expire_pending(id: int) -> void:
	if _started and not _rewarded and _uid == id and not _impressed:
		cancel_pending()
		_on_failure(id, {})

func cancel_pending() -> void:
	if _started and not _rewarded:
		_sdk.call("request", "cancel_interstitial", "{}")

func reconcile() -> void:
	if _started and not _rewarded:
		_sdk.call("request", "reconcile_interstitial", JSON.stringify({"id": _uid}))

func warm() -> void:
	if _uid >= 0 and not _loaded and not _started and Time.get_ticks_msec() - _requested_at >= LOAD_TIMEOUT_MS:
		_discard()
	if _loaded and not ready():
		_discard()
	if not _sdk or not _allowed or _uid >= 0:
		return
	_sequence += 1
	_uid = _sequence
	_requested_at = Time.get_ticks_msec()
	_sdk.call("request", "load", JSON.stringify({"rewarded": _rewarded, "unit": _unit, "id": _uid}))

func loading() -> bool:
	return _allowed and _uid >= 0 and not _loaded and not _started

func ready() -> bool:
	return _allowed and _loaded and not _started and Time.get_ticks_msec() - _loaded_at < MAX_AGE_MS

func ready_id() -> int:
	return _uid if ready() else -1

func showing() -> bool:
	return _started

func show(grant := Callable()) -> bool:
	if not ready() or (_rewarded and not grant.is_valid()):
		return false
	_started = true
	_loaded = false
	_grant = grant
	_sdk.call("request", "show", JSON.stringify({"rewarded": _rewarded, "id": _uid}))
	return true

func _on_loaded(id: int) -> void:
	if id == _uid and id >= 0 and not _started and not _loaded:
		_loaded_at = Time.get_ticks_msec()
		_loaded = true
		changed.emit()

func _on_impression(id: int) -> void:
	if id == _uid and _started and not _impressed:
		_impressed = true
		impression.emit()

func _on_earned(id: int, _item: Dictionary) -> void:
	if id != _uid or not _started or _earned or not _grant.is_valid():
		return
	_earned = true
	watched.emit()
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
		warm()
	changed.emit()

func _on_closed(id: int) -> void:
	if id != _uid or not _started:
		return
	if not _rewarded and _impressed: watched.emit()
	var success := not _rewarded or _earned
	_discard()
	closed.emit(_rewarded, success)
	warm()

func _discard() -> void:
	_uid = -1
	_loaded = false
	_started = false
	_impressed = false
	_earned = false
	_grant = Callable()
