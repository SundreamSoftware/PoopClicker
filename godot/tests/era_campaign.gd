extends SceneTree
## Drive the configured entry scene, including the actual SaveStore transaction.
## Optional display mode: -- --capture /private/directory

class GateStore extends SaveStore:
	var reject := false
	func write(state: Dictionary, now_ms: int) -> bool:
		if reject: return false
		return super.write(state, now_ms)


var app: GameRoot
var game: GameSession
var storage: GateStore
var path: String
var folder := ""
var checks := 0
var failures := 0
var commits := 0
var seats := {}


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("Campaign: ", label)


func _settle() -> void:
	for i: int in 5: await process_frame


func _capture(label: String) -> void:
	app.notice.clear()
	await _settle()
	if folder.is_empty(): return
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	_check(image.save_png(folder.path_join(label + ".png")) == OK, "capture " + label)


func _album(count: int) -> void:
	app.navigate("rooms")
	await _settle()
	var page := app.panels.page as EraPage
	_check(page != null and page.entries.size() == count, "album size %d" % count)
	if page:
		_check(page.body.get_global_rect().end.x <= app.size.x + 1, "album width")
		await _capture("album-%02d-%d" % [game.save.era.current,root.size.x])
		if count == 5:
			page._show_chapter("era_r1")
			await _settle()
			_check(page.entries.size() == 25 and page.entries["25"].action == null, "archive")
	app.navigate("play")
	await _settle()


func _links() -> void:
	root.size = Vector2i(320,568)
	game.act("language","en")
	await _settle()
	await _album(5)
	app.navigate("repairs")
	await _settle()
	_check(app.panels.page is RoomPage, "original repairs")
	app.navigate("worlds")
	await _settle()
	var page := app.panels.page as CollectionPage
	_check(page and page.entries.size() == 15, "original vault room order")
	if page:
		page._collection_tab("worlds")
		await _settle()
		_check(app.panels.page is EraPage, "toilets tab opens campaign album")


func _room() -> void:
	var id: int = game.save.era.current
	if seats.has(id): return
	await _capture("seat-%02d" % id)
	var field := app.dashboard.field
	_check(field._seat == id, "visible seat %d" % id)
	var tile := field.scene.texture as AtlasTexture
	if tile == null or tile.atlas == null:
		_check(false, "missing art %d" % id)
		return
	var key := [tile.atlas.resource_path, tile.region]
	_check(tile.atlas.get_size() == Vector2(1536,1024), "sheet dimensions")
	_check(key not in seats.values(), "unique picture %d" % id)
	_check(Rect2(Vector2.ZERO, field.size).has_point(EraArt.seat(id,field.size)), "visible anchor")
	seats[id] = key
	if id in [1,25,30]: await _album(25 if id <= 25 else 5)


func _completed(action: String, _id: String) -> void:
	if action in ["flush","breakthrough"]: commits += 1


func _advance(action: String, gate: bool) -> bool:
	var count := commits
	var before: Dictionary = game.save.duplicate(true)
	var label := "R%d F%d %s" % [before.era.chapter, before.flushCount, action]
	if gate:
		storage.reject = true
		_check(not game.act(action), label + " write failed")
		storage.reject = false
		_check(commits == count and before == game.save, label + " no partial grant")
	if not game.act(action):
		_check(false,label + " failed")
		return false
	if app.dialogs.visible: app.dialogs.close()
	_check(not game.act(action), label + " no replay")
	_check(commits == count + 1, label + " one completion")
	var restored := SaveStore.new(path).restore(game.now)
	_check(restored.get("era") == game.save.era and restored.flushPower == game.save.flushPower, label + " reload")
	await _room()
	return true


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() == 2 and args[0] == "--capture": folder = args[1]
	root.size = Vector2i(390,844)
	await _settle()
	path = "user://campaign-test-%s-%s.json" % [OS.get_process_id(),Time.get_ticks_usec()]
	app = (load(ProjectSettings.get_setting("application/run/main_scene")) as PackedScene).instantiate()
	app.storage_path = path
	root.add_child(app)
	app.clock.stop()
	app.dialogs._ack("skip")
	game = app.game
	if not game.save.has("era"):
		printerr("Missing campaign in project entry scene")
		quit(1)
		return
	game.act("setting","reducedMotion",1)
	game.act("language","pl")
	storage = GateStore.new(path)
	storage.restore(game.now)
	game.store = storage
	game.completed.connect(_completed)
	_check(not game.act("toilet","25"), "locked throne")
	await _room()
	for chapter: int in [1,2]:
		for f: int in EraRules.END[chapter-1]:
			game.save.runPPEarned = game.economy.flush_requirement().data()
			if not await _advance("flush", f in [19,44,69,90,99]): break
			_check(game.save.flushCount == f+1 and game.save.flushPower == f+1, "F and FP")
		_check(not game.act("flush"), "chapter cap")
		if chapter == 1:
			_check(game.act("toilet","1"),"select earlier seat")
			await _settle()
			_check(app.dashboard.field._seat == 1 and game.act("toilet","25"), "return to throne")
			if not await _advance("breakthrough",true): break
			_check(not game.act("toilet","1"), "archived seat locked")
	_check(seats.size() == 30 and commits == 120 and game.save.era.total == 119, "complete route")
	await _links()
	app.queue_free()
	await _settle()
	for suffix: String in ["", ".bak", ".tmp", ".before-era"]:
		if FileAccess.file_exists(path + suffix):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path + suffix))
	print("Era route: %d checks, %d failures, %d pictures" % [checks,failures,seats.size()])
	quit(1 if failures else 0)
