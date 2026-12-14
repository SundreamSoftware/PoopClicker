class_name AuthenticationService
extends RefCounted
## Local progress never requires a signed-in account.

signal changed

var steam: Object
var games: Object
var signed_in := false
var _signing_in := false

func setup(policy: PlatformPolicy) -> void:
	if OS.has_feature("android") and policy.android_game_services and Engine.has_singleton("GodotPlayGameServices"):
		games = Engine.get_singleton("GodotPlayGameServices")
		games.connect("userAuthenticated", _authenticated, CONNECT_DEFERRED)
		games.call("initialize")
		_signing_in = true
		games.call("isAuthenticated")
	elif OS.get_name() in ["Windows", "Linux", "macOS"] and policy.steam_app_id > 0 and Engine.has_singleton("Steam"):
		var client := Engine.get_singleton("Steam")
		if not client.has_method("steamInitEx") or not client.has_method("loggedOn"):
			return
		var result: Dictionary = client.call("steamInitEx", policy.steam_app_id, true)
		if int(result.get("status", -1)) == 0:
			steam = client
			signed_in = client.call("loggedOn")

func _authenticated(success: bool) -> void:
	_signing_in = false
	signed_in = success
	changed.emit()

func sign_in_available() -> bool:
	return games != null and not signed_in and not _signing_in

func sign_in() -> bool:
	if not sign_in_available():
		return false
	_signing_in = true
	games.call("signIn")
	return true

func refresh() -> void:
	if steam:
		var online: bool = steam.call("loggedOn")
		if signed_in != online:
			_authenticated(online)

func shutdown() -> void:
	if steam:
		steam.call("steamShutdown")
		steam = null
		signed_in = false
