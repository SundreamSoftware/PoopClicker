class_name CloudSaveService
extends RefCounted
## Manual sync transports only the existing SaveStore envelope. Neither a read
## nor a provider conflict writes local progress. The UI confirms replacement.

signal downloaded(text: String)
signal uploaded
signal failed(reason: String)

const SLOT := "poop-clicker"
const LIMIT := SaveStore.MAX_BYTES
var _auth: AuthenticationService
var _policy: PlatformPolicy
var _operation := ""
var _started := 0

func setup(auth: AuthenticationService, policy: PlatformPolicy) -> void:
	_auth = auth
	_policy = policy
	if auth.games and policy.android_cloud:
		auth.games.connect("gameLoaded", _loaded, CONNECT_DEFERRED)
		auth.games.connect("gameSaved", _saved, CONNECT_DEFERRED)
		auth.games.connect("conflictEmitted", _conflict, CONNECT_DEFERRED)

func available() -> bool:
	if not _auth.signed_in:
		return false
	if _auth.games:
		return _policy.android_cloud
	if _auth.steam and _policy.steam_cloud:
		var client: Object = _auth.steam
		for method: String in ["isCloudEnabledForAccount", "isCloudEnabledForApp", "fileRead", "fileWrite", "getFileSize"]:
			if not client.has_method(method):
				return false
		return client.call("isCloudEnabledForAccount") and client.call("isCloudEnabledForApp")
	return false

func _begin(action: String) -> bool:
	if not available():
		return false
	if not _operation.is_empty() and Time.get_ticks_msec() - _started < 30000:
		return false
	_operation = action
	_started = Time.get_ticks_msec()
	return true

func upload(text: String) -> bool:
	var data := text.to_utf8_buffer()
	if data.is_empty() or data.size() > LIMIT or not _begin("put"):
		return false
	if _auth.games:
		_auth.games.call("saveGame", SLOT, SLOT, data, 0, 0)
		return true
	var success: bool = _auth.steam.call("fileWrite", SLOT, data)
	_saved(success, SLOT, SLOT)
	return success

func download() -> bool:
	if not _begin("get"):
		return false
	if _auth.games:
		_auth.games.call("loadGame", SLOT, false)
		return true
	var size: int = _auth.steam.call("getFileSize", SLOT)
	if size <= 0 or size > LIMIT:
		return _error()
	var result: Dictionary = _auth.steam.call("fileRead", SLOT, size)
	var bytes: PackedByteArray = result.get("buffer", PackedByteArray())
	if bytes.size() != size:
		return _error()
	return _receive(bytes)

func _saved(success: bool, slot: String, _description: String) -> void:
	if _operation != "put" or slot != SLOT:
		return
	_operation = ""
	if success:
		uploaded.emit()
	else:
		_error()

func _loaded(raw: String) -> void:
	if _operation != "get":
		return
	var json := JSON.new()
	if json.parse(raw) != OK or not json.data is Dictionary:
		_error()
		return
	var payload: Dictionary = json.data
	if not payload.get("content") is Array or payload.content.size() > LIMIT:
		_error()
		return
	if not payload.get("metadata") is Dictionary or payload.metadata.get("uniqueName") != SLOT:
		_error()
		return
	_receive(PackedByteArray(payload.content))

func _receive(bytes: PackedByteArray) -> bool:
	if bytes.is_empty() or bytes.size() > LIMIT:
		return _error()
	_operation = ""
	downloaded.emit(bytes.get_string_from_utf8())
	return true

func _conflict(_payload: String) -> void:
	if not _operation.is_empty():
		_error()

func _error() -> bool:
	_operation = ""
	failed.emit("unavailable")
	return false
