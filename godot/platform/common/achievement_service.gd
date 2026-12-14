class_name AchievementService
extends RefCounted
## Only explicitly mapped IDs reach a provider. Events may be replayed after
## reconnect, since platform achievement unlocks are themselves idempotent.

var _auth: AuthenticationService
var _policy: PlatformPolicy
var _sent: Dictionary[String, bool] = {}
var _stats: Dictionary[String, int] = {}
var _dirty := false
var _last_flush := -60000

func setup(auth: AuthenticationService, policy: PlatformPolicy) -> void:
	_auth = auth
	_policy = policy
	if auth.games:
		auth.games.connect("achievementUnlocked", _unlocked, CONNECT_DEFERRED)
	if auth.steam and auth.steam.has_signal("user_stats_stored"):
		auth.steam.connect("user_stats_stored", _stored, CONNECT_DEFERRED)

func _unlocked(success: bool, id: String) -> void:
	if not success:
		_sent.erase(id)

func _stored(_game_id: int, result: int) -> void:
	if result != 1:
		_sent.clear()
		_stats.clear()
		_dirty = true

func sync(save: Dictionary, force: bool) -> void:
	if not _auth.signed_in:
		return
	var api: Object = _auth.steam
	var mapping := _policy.steam_achievements if api else _policy.android_achievements
	for key: String in mapping:
		var id: String = mapping[key]
		if id.is_empty() or _sent.has(id) or not save.achievements.get(key, {}).get("completed", false):
			continue
		if api:
			if api.call("setAchievement", id):
				_sent[id] = true
				_dirty = true
		elif _auth.games:
			_auth.games.call("unlockAchievement", id)
			_sent[id] = true
	if not api:
		return
	for key: String in _policy.steam_stats:
		var id: String = _policy.steam_stats[key]
		if id.is_empty() or not (save.get(key) is int or save.get(key) is float):
			continue
		var value := clampi(int(save[key]), 0, 2147483647)
		if not _stats.has(id) and api.has_method("getStatInt"):
			_stats[id] = int(api.call("getStatInt", id))
		if value <= _stats.get(id, -1):
			continue
		if api.call("setStatInt", id, value):
			_stats[id] = value
			_dirty = true
	var now := Time.get_ticks_msec()
	if _dirty and (force or now - _last_flush >= 60000):
		_last_flush = now
		if api.call("storeStats"):
			_dirty = false
