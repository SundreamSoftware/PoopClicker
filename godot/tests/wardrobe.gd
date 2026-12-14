extends SceneTree
## PC-08/18/19/28. On a rendering display this also checks for duplicate images.
## Fixed time and reduced motion keep a blink or idle movement from hiding aliases.
var failures := 0
var checks := 0
var rendered := DisplayServer.get_name() != "headless"

func _initialize() -> void:
	_run.call_deferred()

func _expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		printerr("FAIL ",message)
		failures += 1

func _unique(id: String, images: Dictionary) -> void:
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	# Ignore text, including the world name, and the footer.
	var patch := image.get_region(Rect2i(0,86,360,360)).get_data()
	var digest := HashingContext.new()
	digest.start(HashingContext.HASH_SHA256)
	digest.update(patch)
	var key := digest.finish().hex_encode()
	_expect(not images.has(key), "%s matches %s" % [id,images.get(key,"")])
	images[key] = id

func _run() -> void:
	root.size = Vector2i(360,512)
	root.content_scale_size = root.size
	var path := "user://wardrobe-%d.json" % Time.get_ticks_usec()
	var platform := PlatformService.new()
	root.add_child(platform)
	var game := GameSession.new()
	game.start(SaveStore.new(path),platform,1784000123012)
	game.save.settings.reducedMotion = true
	var field := PlayField.new()
	field.size = Vector2(360,512)
	root.add_child(field)
	field.setup(game)
	var portrait := field.portrait
	var images := {}
	for skin: Dictionary in game.catalog.SKINS:
		game.save.equippedSkinId = skin.id
		field.refresh()
		_expect(portrait.current_id == skin.id and portrait.costume.id == skin.id,"skin refresh "+skin.id)
		var material := GameCatalog.material(skin.id)
		var rect: Rect2 = portrait.CONTOURS[material]
		var base := portrait.body.position + portrait.body.size * Vector2(rect.get_center().x,rect.end.y)
		_expect(base.is_equal_approx(Vector2(256,475)), "base "+skin.id)
		if rendered:
			await _unique(skin.id,images)
	print("Wardrobe distinct images: ",images.size())
	for level: int in [4,5,6]:
		portrait.animate(level,false,8000)
		_expect(portrait.aura.visible and portrait.aura.overdrive == (level == 6),"frenzy %d" % level)
		portrait.animate(level,true,8000)
		_expect(not portrait.aura.visible,"reduced frenzy %d" % level)
	portrait.animate(1,false,0)
	_expect(portrait.idle != null,"idle enabled")
	portrait.animate(1,true,0)
	_expect(portrait.idle == null and portrait.stage.scale == Vector2.ONE,"idle disabled")
	images.clear()
	for world: Dictionary in game.catalog.WORLDS:
		game.save.currentWorldId = world.id
		field.refresh()
		_expect(field.palace.visible == (world.id in ["void_washroom","omni_throne"]), "scenery "+world.id)
		if rendered:
			await _unique(world.id,images)
	print("Backdrop distinct images: ",images.size())
	game.save.settings.reducedMotion = false
	var count := field.get_child_count()
	for id: String in ["home_bathroom","void_washroom","omni_throne"]:
		game.save.currentWorldId = id
		field.refresh()
	await create_timer(.48).timeout
	await process_frame
	_expect(field.get_child_count() == count and field.scene.get_index() == 0,"dispose interrupted fades")
	var rows := VBoxContainer.new()
	root.add_child(rows)
	var row := PanelEntry.new("Burrito")
	rows.add_child(row)
	CostumePortrait.preview(row,"burrito_poop")
	var button := row.line.get_child(0) as Button
	var enlarged := rows.get_child(1) as PanelContainer
	var thumbnail := button.get_child(0) as CostumePortrait
	_expect(not thumbnail.face.is_processing() and not thumbnail.face.material,"static preview")
	button.button_pressed = true
	_expect(enlarged.visible and enlarged.get_child_count() == 1,"expand preview")
	button.button_pressed = false
	_expect(not enlarged.visible and enlarged.get_child_count() == 0,"close preview")
	rows.queue_free()
	field.queue_free()
	platform.queue_free()
	await process_frame
	await process_frame
	for suffix: String in ["",".bak",".tmp"]:
		if FileAccess.file_exists(path+suffix):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path+suffix))
	print("Wardrobe checks: ",checks," failures: ",failures)
	quit(0 if failures == 0 else 1)
