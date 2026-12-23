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

func _covered(portrait: CostumePortrait, skin: Image, hat: Image) -> bool:
	# A horizontal cut must be fully hidden by the headgear on every material.
	var mat := portrait.body.material as ShaderMaterial
	if not mat or not hat or hat.is_empty(): return false
	var cut: float = mat.get_shader_parameter("hat_cut")
	if cut <= 0. or cut >= 1.: return false
	var top := portrait.body.position + Vector2.DOWN * cut * portrait.body.size.y
	var width := portrait.body.size.x
	var samples := 0
	for x: int in skin.get_width():
		if skin.get_pixel(x, roundi(cut * skin.get_height())).a < .2: continue
		var column := floori(top.x + (x + .5) * width / skin.get_width())
		for offset: int in [-1,0,1]:
			if hat.get_pixel(column, floori(top.y) + offset).a < .9: return false
		samples += 1
	return samples > 0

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
	var tiles := {}
	var hats := {}
	for skin: Dictionary in game.catalog.SKINS:
		game.save.equippedSkinId = skin.id
		field.refresh()
		_expect(portrait.current_id == skin.id and portrait.costume.id == skin.id,"skin refresh "+skin.id)
		var layer := portrait.costume
		var is_skin: bool = skin.id in game.catalog.P4_COLLECTION_SKIN_IDS
		_expect((layer.sprite == null) == is_skin, "collection layer "+skin.id)
		var suited: bool = not is_skin and skin.id not in SkinPerks.ACCESSORIES and skin.id != "corny_poop"
		var to_stage := portrait.stage.get_global_transform().affine_inverse() * portrait.body.get_global_transform()
		var base := to_stage * (portrait.body.size * Vector2(.5,1))
		var bottom := layer.position + Vector2(200,389) * layer.scale
		_expect(bottom.is_equal_approx(Vector2(256,475)) and is_equal_approx(base.x, bottom.x), "anchor "+skin.id)
		_expect(is_equal_approx(base.y, bottom.y + (-44 if suited else 6) * layer.scale.y), "body alignment "+skin.id)
		if layer.sprite:
			var sheet := layer.sprite.atlas
			var region := layer.sprite.region
			var key := [sheet.resource_path,region]
			_expect(not tiles.has(key) and Rect2(Vector2.ZERO,sheet.get_size()).encloses(region)
				and region.size == Vector2(400,400), "unique 400px tile "+skin.id)
			tiles[key] = skin.id
			if rendered and suited:
				hats[skin.id] = layer.sprite.get_image()
		if rendered:
			await _unique(skin.id,images)
	print("Wardrobe distinct images: ",images.size())
	_expect(tiles.size() == 44, "40 costumes and 4 accessories")
	for id: String in game.catalog.P4_COLLECTION_SKIN_IDS:
		portrait.dress(id)
		var full_skin := portrait.body.texture
		var skin := full_skin.get_image() if rendered else null
		for outfit: String in tiles.values():
			if outfit in SkinPerks.ACCESSORIES: continue
			if rendered:
				portrait.dress(id,false,outfit)
				if outfit == "corny_poop":
					_expect(portrait.body.texture == full_skin, "kernels preserve the full skin "+id)
				else:
					_expect(_covered(portrait,skin,hats[outfit]), "visible cut on %s with %s" % [id,outfit])
			for extra: String in SkinPerks.ACCESSORIES:
				portrait.dress(id,false,outfit,extra)
				_expect(portrait.body.texture != null and portrait.costume.sprite != null
					and portrait.accessory.sprite != null and portrait.costume.id == outfit
					and portrait.accessory.id == extra and portrait.current_id == id, "%s %s %s" % [id,outfit,extra])
	field.refresh()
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
