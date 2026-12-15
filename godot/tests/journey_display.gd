extends SceneTree
## Scripted tour in a private save. Progression jumps are fixtures only.
var app: GameRoot
var game: GameSession
var demo := false
var index := 0
var folder := ""
var errors := 0

func _initialize() -> void:
	call_deferred("_run")

func frames(n: int, tapping := false) -> void:
	for i: int in (n if demo or index==0 else 5):
		if tapping and i%6==0: game.tap()
		game.advance(42)
		await process_frame
		index += 1

func snap(key: String) -> void:
	if folder.is_empty(): return
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	if img.save_png(folder.path_join(key+".png"))!=OK: errors += 1

func check_area() -> void:
	var page := app.panels.page as JourneyPage
	if page==null: errors+=1; return
	for box: Control in [page.bar,page.body,page.scroller]:
		if box.get_global_rect().end.x>app.size.x+1 or box.size.x<=0:
			errors+=1
			printerr("Overflow ",page.area," ",box.get_global_rect()," ",app.size)
	for row: PanelEntry in page.entries.values():
		if row.action and row.action.get_global_rect().end.x>app.size.x+1:
			errors+=1
			printerr("Button overflow ",page.area," ",row.heading.text)

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size(): folder=args[0]
	demo = "movie" in args
	app=(load("res://main/main.tscn") as PackedScene).instantiate()
	app.storage_path="user://tour-%s.json"%Time.get_ticks_usec()
	root.add_child(app)
	game=app.game
	app.clock.stop()
	game.problem.connect(func(reason: String) -> void: printerr("Unexpected ",reason," at ",index); errors+=1)
	app.dialogs._ack("skip")
	game.act("language","pl")
	game.act("setting","music",1)
	game.act("streak")
	app.navigate("play")
	await frames(108,true)
	await snap("01-start")
	app.navigate("shop")
	await frames(24)
	if app.panels.page.entries.plunger_intern.action.disabled: errors+=1
	app.panels.page.entries.plunger_intern.action.pressed.emit()
	await frames(32)
	game.save.runPPEarned=game.economy.flush_requirement().data()
	app.navigate("flush")
	await frames(30)
	app.panels.page.entries.reward.action.pressed.emit()
	await frames(26)
	app.panels.page.entries.reward.action.pressed.emit()
	await frames(52)
	if app.dialogs.kind=="sequence": app.dialogs.close()
	app.navigate("play")
	await frames(50,true)
	await snap("02-started")
	var j: Dictionary=game.save.journey
	game.save.flushCount=24
	j.bestFlush=24
	game.save.flushPower=248
	game.save.gtp=920
	j.fragments=120
	j.contracts=8
	j.xp=480
	j.tokens=130
	j.eventScore=12
	game.progress.journey.rotate(game.now)
	for n: int in 8: game.progress.journey.card()
	j.tasks=[210,30,75,1,7,25,6000,40000]
	game.progress.sync(game.now)
	game.save.runPPEarned=game.economy.flush_requirement().data()
	app.notice.clear()
	app.navigate("journey")
	var page := app.panels.page as JourneyPage
	for key: String in ["jobs","album","crew","season","supply","pipes"]:
		page._select(key)
		await frames(45)
		check_area()
		await snap(key)
		if key=="jobs":
			for i: int in game.progress.journey.slots():
				var btn := page.entries["job"+str(i)].action
				if not btn.disabled:
					btn.pressed.emit()
					break
		elif key=="crew":
			page.entries.magnet.action.pressed.emit()
			await frames(18)
			if "magnet" not in j.team: game.act("join","magnet")
		elif key=="season": page.entries.free.action.pressed.emit()
		elif key=="supply": page.entries.timed0.action.pressed.emit()
		await frames(52)
	if app.dialogs.kind=="sequence": app.dialogs.close()
	app.navigate("flush")
	await frames(22)
	app.panels.page.entries.reward.action.pressed.emit()
	await frames(15)
	app.panels.page.entries.reward.action.pressed.emit()
	await frames(34)
	if app.dialogs.kind=="sequence": app.dialogs.close()
	app.navigate("play")
	await frames(54,true)
	await snap("boss")
	await frames(35,true)
	if game.save.activeEvent:
		game.advance(90000)
		app.notice.clear()
	game.save.flushCount=100
	j.bestFlush=100
	game.save.flushPower=1020
	app.navigate("journey")
	page=app.panels.page
	page._select("pipes")
	await frames(52)
	if app.dialogs.kind=="sequence": app.dialogs.close()
	page._ask("breakthrough")
	await frames(48)
	await snap("confirm")
	if not game.act("breakthrough"): errors+=1;printerr("breakthrough refused ",game.save.activeEvent,game.save.flushCount)
	await frames(28)
	app.navigate("journey")
	page=app.panels.page
	page._select("pipes")
	await frames(24)
	page.entries.pressure.action.pressed.emit()
	await frames(30)
	await snap("pipes-active")
	if not game.act("world","copper"): errors+=1;printerr("copper refused ",game.save.unlockedWorlds)
	app.navigate("play")
	await frames(75,true)
	await snap("copper")
	if not demo:
		for px: Vector2i in [Vector2i(320,568),Vector2i(404,840),Vector2i(1280,800)]:
			root.size=px
			if DisplayServer.get_name()=="headless":
				root.content_scale_size=px
				app.size=px
				app._layout()
			await frames(4)
			for lang: String in ["en","pl"]:
				game.act("language",lang)
				app.navigate("journey")
				page=app.panels.page
				for key: String in ["jobs","album","crew","season","supply","pipes"]:
					page._select(key)
					await frames(4)
					check_area()
					if lang=="pl" and key in ["crew","jobs"]: await snap("%d-"%px.x+key)
	print("Journey display errors ",errors," frames ",index)
	app.queue_free()
	await process_frame
	quit(1 if errors else 0)
