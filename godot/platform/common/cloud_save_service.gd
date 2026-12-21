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
	if native: return true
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
	if native: return sync_now(true, true)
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
	if native: return sync_now(false, true)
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

# Only the server can advance this revision. A stale local copy can never PUT
# on top of a revision the player has not accepted.
var native: Object
var ready := false
var dirty := false
var _session: WeakRef
var _serial := 0
var _busy := false
var _elapsed := 0
var _manual := false
var _candidate := ""
var _revision := 0
var _player := ""
var _pending: Array[String] = []
var _sending: Array[String] = []

func bind_session(game: RefCounted) -> void:
	_session = weakref(game)
	sync_now(false, false)

func queue_settle(digest: String) -> void:
	if digest not in _pending: _pending.append(digest)
	dirty = true
	sync_now(true, false)

func tick(ms: int) -> void:
	_elapsed += ms
	if _busy:
		if _elapsed > 60000:
			_busy = false
			_serial += 1
			_elapsed = 0
		return
	if not _candidate.is_empty(): return
	if _elapsed >= 120000 or (dirty and ready and _elapsed >= 3000) or (not _pending.is_empty() and _elapsed >= 15000):
		sync_now(ready, false)

func sync_now(write: bool, manual: bool) -> bool:
	if not _session or _busy or (write and not ready): return false
	var game: RefCounted = _session.get_ref()
	if not game: return false
	_serial += 1
	var input := {"id": _serial, "base": game.save.cloudRevision,
		"player": game.save.cloudPlayer, "interactive": manual}
	_sending.clear()
	if write:
		input.blob = game.store.export_json(game.save)
		if input.blob.is_empty(): return false
		_sending.assign(_pending)
		dirty = false
	_elapsed = 0
	_busy = true
	_manual = manual
	native.call("request","cloud",JSON.stringify(input))
	return true

func reply(data: Dictionary) -> void:
	if not _busy or data.get("id") != _serial: return
	_busy = false
	var game: RefCounted = _session.get_ref()
	if not game: return
	var result: Dictionary = data.get("result",{})
	var player: String = result.get("player","")
	var rev := int(result.get("revision",-1))
	if player.length()!=64 or rev<0 or game.save.cloudPlayer not in ["",player]:
		ready = false
		if _manual or not _pending.is_empty(): failed.emit("unavailable")
		game.changed.emit()
		return
	if result.get("saved",false) and rev == game.save.cloudRevision+1:
		game.save.cloudRevision = rev
		game.save.cloudPlayer = player
		if not game.persist():
			dirty = true
			return
		for digest: String in _sending:
			_pending.erase(digest)
			native.call("request","settle",JSON.stringify({"digest":digest}))
		if _manual: uploaded.emit()
		return
	ready = false
	if rev < game.save.cloudRevision:
		failed.emit("invalid")
		return
	if rev == game.save.cloudRevision:
		_candidate = ""
		game.save.cloudPlayer = player
		ready = true
		game.platform.billing.resume()
		game.changed.emit()
		sync_now(true,_manual)
		return
	var blob: String = result.get("blob","")
	var remote: Dictionary = game.store.preview_import(blob,game.now)
	if remote.is_empty() or remote.cloudRevision+1 != rev or remote.cloudPlayer != player:
		failed.emit("invalid")
		return
	# Don't discard an unsettled purchase from this device.
	for digest: String in game.save.purchaseLedger:
		if not remote.purchaseLedger.has(digest):
			failed.emit("unavailable")
			return
	_revision = rev
	_player = player
	_candidate = blob
	downloaded.emit(blob)

func can_restore(blob: String) -> bool:
	return not _busy and not blob.is_empty() and blob == _candidate

func accept(state: Dictionary) -> void:
	state.cloudRevision = _revision
	state.cloudPlayer = _player
	_candidate = ""
	ready = true
	dirty = true
