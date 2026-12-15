class_name AnalyticsService
extends RefCounted
## No persistent log, identifiers or replay of pre-consent events.

signal collection_changed(enabled: bool)
signal recorded(event: String, data: Dictionary)

var _taps := 0
var _configured := false
var _allowed := false
var bridge: Object

func enable(allowed: bool) -> void:
	if not bridge or (_configured and _allowed == allowed):
		return
	_configured = true
	_allowed = allowed
	_taps = 0
	bridge.call("request", "collect", JSON.stringify({"enabled": allowed}))
	collection_changed.emit(allowed)

func track(event: String, data: Dictionary = {}) -> void:
	if event == "tap":
		_taps += 1
		if _taps % 50 != 0:
			return
		event = "taps_aggregated"
		data = {"count": _taps}
	recorded.emit(event, data)
	if _allowed and bridge:
		bridge.call("request", "track", JSON.stringify({"name": event, "data": data}))
