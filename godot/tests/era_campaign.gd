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


func _album() -> void:
	var count := 25
	app.navigate("rooms")
	await _settle()
	var page := app.panels.page as EraPage
	_check(page != null and page.entries.size() == count, "album size %d" % count)
	if page:
		_check(page.body.get_global_rect().end.x <= app.size.x + 1, "album width")
		await _capture("album-%02d-%d" % [game.save.era.current,root.size.x])
		var chapter := EraRules.chapter(game.save)
		var last := str(25 * chapter)
		_check(page.entries.has(last) and not page.entries.has(str(25 * chapter + 1)), "album boundaries")
		if game.save.flushCount < 100:
			_check(page.entries[last].action == null, "future toilet locked")
		for old: int in range(1, chapter):
			page._show_chapter("era_r%d" % old)
			await _settle()
			var end := str(old * 25)
			_check(page.entries.size() == count and page.entries.has(end) and page.entries[end].action == null, "archive R%d" % old)
	app.navigate("play")
	await _settle()


func _links() -> void:
	root.size = Vector2i(320,568)
	game.act("language","en")
	await _settle()
	await _album()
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
	if id == EraArt.CHARON:
		var original := root.size
		for viewport: Vector2i in [Vector2i(320,568),Vector2i(800,720)]:
			root.size = viewport
			await _capture("charon-%d" % viewport.x)
			var bounds := field.character.get_rect()
			_check(bounds.position.x >= -1 and bounds.end.x <= field.size.x + 1, "Charon character in frame")
			var region := (field.scene.texture as AtlasTexture).region
			var album := EraArt.texture(id).region
			_check(album.size.x == 504.0 and (region == album) == (field.size.x >= field.size.y), "Charon crop and thumbnail")
		root.size = original
		await _settle()
	if id % 5 == 1 or id % 25 == 0: await _album()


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
	_check(restored.gtp == game.save.gtp, label + " wallet persisted")
	_check(EraRules.reachable_total(game.save) == 500, label + " lifetime cap")
	var chapter := EraRules.chapter(game.save)
	if action == "flush":
		var f: int = game.save.flushCount
		var gate_count := int(f >= 20) + int(f >= 45) + int(f >= 70) + int(f >= 91)
		_check(EraRules.floods(game.save) == gate_count, label + " Flood count")
		_check(EraRules.epoch_name(game.save) == "ERA_AGE_%d" % (5 * (chapter - 1) + gate_count + 1), label + " era")
		if f in [20,45,70,91]:
			_check(game.save.era.current == (chapter - 1) * 25 + gate_count * 5 + 1, label + " Flood first seat")
			_check(game.save.purchasedRunUpgrades.is_empty(), label + " PP upgrades cleared")
		var n: int = game.save.era.total
		if n in [125,150,175,200,225,250]:
			_check(n in restored.era.rewards and restored.journey.titles == before.journey.titles + 1, label + " milestone")
			var grant: int = {150:100,200:150,250:250}.get(n,0)
			_check(restored.gtp == before.gtp + grant, label + " credit exactly once")
			if n == 150: _check(restored.journey.extraSlot, "150 bonus")
			if n == 200: _check(restored.ownedSkins.count("void_poop") == 1, "200 costume")
			if n == 250: _check(restored.journey.frame, "250 frame")
	else:
		_check(chapter == before.era.chapter + 1 and restored.flushCount == 0 and restored.flushPower == 0, label + " Prestige")
		_check(restored.era.rooms == [25 * (chapter - 1) + 1] and restored.era.total == before.era.total, label + " restart")
		_check(restored.journey.gpTotal == before.journey.gpTotal + 5 and restored.gtp == before.gtp, label + " GP and wallet")
		_check(EraEconomy.multiplier(restored) == [1.0,10.0,100.0,1000.0,10000.0][chapter - 1], label + " Prestige factor")
		_check(restored.era.discovered.size() == 25 * (chapter - 1) + 1, label + " archived discoveries")
		_check(restored.era.rewards == before.era.rewards, label + " milestone history retained")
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
	for chapter: int in [1,2,3,4,5]:
		for f: int in 100:
			if f in [19,44,69,90]:
				game.save.purchasedRunUpgrades.more_fiber = 1
				_check(EraRules.is_flood(game.save), "preview R%d Flood after F%d" % [chapter,f])
			game.save.runPPEarned = game.economy.flush_requirement().data()
			var retry: bool = f in [19,44,69,90,99] or game.save.era.total + 1 in [125,150,175,200,225,250]
			if not await _advance("flush", retry): break
			_check(game.save.flushCount == f+1 and game.save.flushPower == f+1, "F and FP")
		game.save.runPPEarned = Big.of("1e1000").data()
		_check(not game.act("flush"), "chapter cap")
		var first := 25 * (chapter - 1) + 1
		_check(game.act("toilet",str(first)), "select earlier seat")
		await _settle()
		_check(app.dashboard.field._seat == first and game.act("toilet",str(25 * chapter)), "return to last seat")
		await _settle()
		if chapter < 5:
			_check(not game.act("toilet",str(25 * chapter + 1)), "next chapter locked")
			if not await _advance("breakthrough",true): break
			_check(not game.act("toilet",str(first)), "archived seat locked")
	_check(seats.size() == 125 and commits == 504 and game.save.era.total == 500, "complete route")
	_check(game.save.era.rewards == [125,150,175,200,225,250] and game.save.gtp == 500, "milestones once")
	_check(not game.act("breakthrough") and not game.act("toilet","126"), "no R06")
	_check(game.save.era.current == 125 and game.save.era.discovered.size() == 125, "complete album")
	_check(game.save.journey.gpTotal == 20 and game.save.journey.cycles == 4, "four Prestiges")
	_check(EraRules.room_name(game.save) == "ERA_ROOM_125", "Heart of the Black Hole")
	await _links()
	app.queue_free()
	await _settle()
	for suffix: String in ["", ".bak", ".tmp", ".before-era"]:
		if FileAccess.file_exists(path + suffix):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path + suffix))
	print("Era route: %d checks, %d failures, %d pictures" % [checks,failures,seats.size()])
	quit(1 if failures else 0)
