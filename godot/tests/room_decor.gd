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

func _verify_home() -> void:
	var home := "home_bathroom"
	var equipped: Dictionary = game.save.vault.equipped
	equipped.regular = "lamp_rose"
	equipped.silver = "fountain_jade"
	equipped.golden = "starlight"
	for goals: Array in [[0,0,0], [1,0,0], [10,0,0], [0,3,0], [0,0,1], [10,3,0], [0,3,1], [10,0,1], [10,3,1]]:
		_stage(home, goals)
		var count := int(goals[0] == 10) + int(goals[1] == 3) + int(goals[2] == 1)
		var path: String = game.catalog.BACKDROPS[home]
		if count == 2: path = "res://assets/P4_environments/L1_clean.png"
		if count == 3: path = "res://assets/P4_environments/L1_emerald.png"
		_expect(field.scene.texture.resource_path == path, "painting %s" % [goals])
		_expect(not field.decor.visible and not field.decor.get_child_count(), "no extra home objects")
		_expect(field.decor.third == (count == 3), "optional objective alone cannot award a trophy")
		_expect(not field.palace.visible and not field.regalia.visible, "plain foreground")
		_expect(field.location.text != field.location_key or count < 2, "translated finish")
		var original := field.scene
		field.refresh()
		_expect(field.scene == original, "refresh preserves background")
	for extent: Vector2 in [Vector2(628,534), Vector2(384,546), Vector2(360,432)]:
		field.size = extent
		_expect(not field.decor.get_child_count(), "resize does not add fixtures")
		var bottom := field.character.position.y + field.character.size.y * 0.93
		var seat := extent.y * 0.5 + 0.07 * maxf(extent.y, extent.x * 1672.0 / 941.0)
		_expect(absf(bottom - seat) <= 16.0, "aligned with the seat")
	_expect(equipped.regular == "lamp_rose" and equipped.silver == "fountain_jade"
		and equipped.golden == "starlight", "hidden items stay equipped")
	for key: String in equipped: equipped[key] = ""
	var nodes := field.get_child_count()
	game.save.settings.reducedMotion = false
	for state: Array in [[0,0,0],[10,3,0],[10,3,1]]:
		game.save.campaign.progress[home] = state
		game.progress.rooms = RoomCampaign.new(game.save, game.catalog, game.economy)
		field.refresh()
		_expect(field.fade != null and field.fade.is_running(), "renovation fades")
	game.save.settings.reducedMotion = true
	field.refresh()
	await process_frame
	await process_frame
	_expect(field.get_child_count() == nodes and is_equal_approx(field.scene.modulate.a, 1.0), "release old paintings")


func _verify_rooms() -> void:
	for row: Dictionary in game.catalog.WORLDS:
		var id: String = row.id
		var goal: Array = RoomCampaign.RULES.data[id]
		var values := [0,0,0]
		for step: int in 4:
			if step > 0: values[step-1] = goal[step-1].target
			_stage(id,values.duplicate())
			_expect(field.decor.third == (step == 3), "trophy "+id)
			_expect(field.regalia.visible == (id == "cloud_restroom" and step == 3), "robe "+id)
			if id != "home_bathroom" or step != 1:
				await _unique(id+"-"+str(step))
		if RoomVariants.OPTIONS.has(id) and id!="neon_arcade_stall":
			game.save.roomVariants[id] = 1
			field.refresh()
			_expect(field.decor.alternate == 1,"variant "+id)
			await _unique(id+"-alt")
	game.save.currentWorldId="omni_throne"
	field.refresh()
	_expect(not field.decor.coronation, "no early crown")
	game.save.flushCount = 100
	field.refresh()
	_expect(field.decor.coronation,"coronation after building and 100 Flushes")
	await _unique("coronation")
	print("Distinct room stages, variants and coronation: ",images.size())
	images.clear()

func _verify_prizes() -> void:
	_stage("office_toilet", [0,0,0])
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
	await _verify_home()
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
