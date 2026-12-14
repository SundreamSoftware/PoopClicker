extends SceneTree
## Verifies the visual binding independently of the campaign award tests.
## An actual display also compares each repaired room and every equipped item.

const Reveal := preload("res://motion/reward.gd")
const Decor := preload("res://ui/room_decor.gd")
const VAULT: JSON = preload("res://data/vault.json")
var rendered := DisplayServer.get_name() != "headless"
var failures := 0
var checks := 0
var game := GameSession.new()
var field := PlayField.new()
var images := {}

func _initialize() -> void:
	_run.call_deferred()

func _expect(value: bool, label: String) -> void:
	checks += 1
	if not value:
		printerr("FAIL ",label)
		failures += 1

func _unique(label: String) -> void:
	if not rendered: return
	await RenderingServer.frame_post_draw
	var frame := root.get_texture().get_image()
	var digest := HashingContext.new()
	digest.start(HashingContext.HASH_SHA256)
	# Exclude the title from the comparison, including the CPS counter.
	digest.update(frame.get_region(Rect2i(0,51,360,360)).get_data())
	var id := digest.finish().hex_encode()
	_expect(not images.has(id), "%s matches %s" % [label, images.get(id,"")])
	images[id] = label

func _stage(world: String, counts: Array) -> void:
	game.save.currentWorldId = world
	game.save.campaign.progress[world] = counts
	game.progress.rooms = RoomCampaign.new(game.save, game.catalog, game.economy)
	field.refresh()
	_expect(field.decor.world == world,"current room "+world)
	_expect(field.decor._motion.is_empty(),"reduced motion "+world)
	_expect(field.decor.mouse_filter == Control.MOUSE_FILTER_IGNORE,"stage input "+world)
	for item: Control in field.decor.get_children():
		_expect(item.mouse_filter == Control.MOUSE_FILTER_IGNORE,"input passes through "+item.kind)

func _verify_rooms() -> void:
	_stage("home_bathroom", [0,0,1])
	_expect(field.decor._early_goal and not field.decor.third, "optional objective alone cannot award a trophy")
	_stage("home_bathroom", [1,0,0])
	_expect(field.decor.first == 1, "first purchase displays lever")
	for row: Dictionary in game.catalog.WORLDS:
		var id: String = row.id
		var goal: Array = RoomCampaign.RULES.data[id]
		var values := [0,0,0]
		for step: int in 4:
			if step > 0: values[step-1] = goal[step-1].target
			_stage(id,values.duplicate())
			_expect(field.decor.third == (step == 3), "trophy "+id)
			_expect(field.regalia.visible == (id == "cloud_restroom" and step == 3), "robe "+id)
			await _unique(id+"-"+str(step))
		if RoomVariants.OPTIONS.has(id) and id!="neon_arcade_stall":
			game.save.roomVariants[id] = 1
			field.refresh()
			_expect(field.decor.alternate == 1,"variant "+id)
			await _unique(id+"-alt")
	_expect(not field.decor.coronation, "no early crown")
	game.save.flushCount = 100
	field.refresh()
	_expect(field.decor.coronation,"coronation after building and 100 Flushes")
	await _unique("coronation")
	print("Distinct room stages, variants and coronation: ",images.size())
	images.clear()

func _verify_prizes() -> void:
	game.save.currentWorldId = "home_bathroom"
	var equipped: Dictionary = game.save.vault.equipped
	for tier: String in VAULT.data.items:
		for id: String in VAULT.data.items[tier]:
			var thumb := Decor.preview(id,44)
			_expect(thumb.custom_minimum_size == Vector2(44,44) and thumb.clip_contents,"preview "+id)
			thumb.free()
			equipped[tier] = id
			field.refresh()
			var first := field.decor.get_child(0)
			field.refresh()
			_expect(first == field.decor.get_child(0),"refresh preserves art "+id)
			await _unique(id)
		equipped[tier] = ""
	print("Distinct equipped rewards: ",images.size())
	equipped.golden = "starlight"
	equipped.silver = "fountain_jade"
	equipped.regular = "lamp_rose"
	game.save.settings.reducedMotion = false
	field.refresh()
	_expect(not field.decor._motion.is_empty(),"prize animation")
	field.hide()
	for t: Tween in field.decor._motion: _expect(not t.is_running(),"hidden tween paused")
	field.show()
	game.tap()
	await process_frame
	game.save.settings.reducedMotion = true
	field.refresh()
	_expect(field.decor._motion.is_empty(),"stop ongoing animations")
	_expect(field.decor.modulate.a == 1.,"restore opacity")

func _verify_whirls() -> void:
	images.clear()
	field.hide()
	for id: String in [""] + VAULT.data.items.golden + ["crowned"]:
		var view := Reveal.new()
		root.add_child(view)
		var crown := id == "crowned"
		var theme_id := "" if crown else id
		view.setup("flush", {"fp": 12, "theme": theme_id, "crown": crown}, true)
		_expect(not view.is_processing() and view.summary.text == "+12 FP", "static reward "+id)
		_expect((view._crown != null) == crown, "crown "+id)
		if not theme_id.is_empty():
			_expect(view.water.get_shader_parameter("current") == Reveal.CURRENTS[theme_id], "current "+id)
		await _unique("whirl-"+id)
		view.free()
	print("Distinct Flush results: ",images.size())

func _run() -> void:
	root.size = Vector2i(360,432)
	root.content_scale_size = root.size
	var path := "user://decor-%d.json" % Time.get_ticks_usec()
	var services := PlatformService.new()
	root.add_child(services)
	game.start(SaveStore.new(path),services,1797249600000)
	game.save.settings.reducedMotion = true
	game.save.flushCount = 25
	field.size = root.size
	root.add_child(field)
	field.setup(game)
	await _verify_rooms()
	await _verify_prizes()
	await _verify_whirls()
	field.queue_free()
	services.queue_free()
	await process_frame
	await process_frame
	for suffix: String in ["",".bak",".tmp"]:
		if FileAccess.file_exists(path+suffix):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path+suffix))
	print("Room art checks: ",checks," failures: ",failures)
	quit(0 if failures == 0 else 1)
