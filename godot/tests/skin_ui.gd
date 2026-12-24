extends SceneTree
## Exercise the same skin, perk and equip controls on both layouts.
## Use -- --capture /path/to/dir with a display to save the tested views.

var app: GameRoot
var page: CollectionPage
var output := ""
var tag := ""
var checks := 0
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		printerr("Skin UI ", tag, " ", label)


func _settle() -> void:
	for frame: int in 4:
		await process_frame


func _capture(label: String) -> void:
	if output.is_empty():
		return
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	_check(image.get_size() == root.size, label + " viewport")
	_check(image.save_png(output.path_join(tag + "-" + label + ".png")) == OK, "capture " + label)


func _press(btn: Button) -> void:
	_check(btn.is_visible_in_tree() and not btn.disabled, "reachable " + btn.name)
	if page and page.scroller.is_ancestor_of(btn):
		page.reveal(btn)
		await _settle()
		_check(page.scroller.get_global_rect().has_point(btn.get_global_rect().get_center()), "scroll " + btn.name)
	_check(btn.size.y >= 44, "touch height " + btn.name)
	btn.pressed.emit()
	await _settle()


func _tab(area: String) -> void:
	if page.area == "overview":
		await _press(page.entries[area].action)
	else:
		await _press(page.bar.find_child("Segment_" + area, true, false) as Button)
	_check(page.area == area, "open " + area)
	_check(page.scroller.size.y > 50 and page.size.x <= app.sidebar.size.x, "viewport " + area)
	_check(page.bar.get_global_rect().end.x <= app.size.x, "header " + area)
	_check(page.body.get_combined_minimum_size().x <= page.scroller.size.x, "cards " + area)


func _drag(control: Control, touch := false) -> void:
	page.reveal(control)
	await _settle()
	var point := control.get_global_rect().get_center()
	var before := page.scroller.scroll_vertical
	if touch:
		await _touch_drag(point)
	else:
		var motion := InputEventMouseMotion.new()
		motion.position = point
		if control is Button: root.push_input(motion, true)
		var click := InputEventMouseButton.new()
		click.position = point
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = true
		root.push_input(click, true)
		motion.position.y -= 16
		motion.relative.y = -16
		motion.button_mask = MOUSE_BUTTON_MASK_LEFT
		root.push_input(motion, true)
		click.position = motion.position
		click.pressed = false
		root.push_input(click, true)
	await _settle()
	_check(page.scroller.scroll_vertical > before, "drag " + control.name)
	_check(app.game.save.gtp == 100, "drag must not buy")


func _touch_drag(point: Vector2) -> void:
	var press := InputEventScreenTouch.new()
	press.position = root.get_final_transform() * point
	press.pressed = true
	Input.parse_input_event(press)
	await process_frame
	var drag := InputEventScreenDrag.new()
	drag.relative = Vector2(0, -16)
	drag.position = press.position + drag.relative
	Input.parse_input_event(drag)
	await process_frame
	var release := InputEventScreenTouch.new()
	release.position = drag.position
	Input.parse_input_event(release)


func _tour() -> void:
	var game := app.game
	game.save.gtp = 100
	await _press(app.buttons.collection)
	page = app.panels.page as CollectionPage
	_check(not page.bar.find_child("Segment_perks", true, false), "no manual perks")
	await _tab("outfits")
	_check(not page.entries.has("coffee_poop"), "cup excluded from costumes")
	# Keep the saved inventory key even though only c26 is an astronaut now.
	var diver := "Nurek głębinowy" if tag.begins_with("pl") else "Deep-Sea Diver"
	_check(page.entries.astronaut_poop.heading.text == diver, "diver uses the original inventory slot")
	_check(page.entries.astronaut_poop.note.text.contains("450 GTP")
		and SkinPerks.for_skin("astronaut_poop") == "offline", "unchanged diver price and perk")
	_check(page.entries.burrito_poop.get_index() < page.entries.corny_poop.get_index(), "affordable first")
	_check(page.skin_notes.burrito_poop.text.contains("2,5%" if tag.begins_with("pl") else "2.5%"), "localized decimal")
	for touch: bool in [true, false]:
		await _drag(page.entries.burrito_poop.heading, touch)
		await _drag(page.entries.burrito_poop.action, touch)
	await _tab("skins")
	_check(page.entries.size() == game.catalog.COLLECTION_SKINS.size() + 57, "base appearances")
	await _press(page.entries.wood.action)
	await _press(page.entries.wood.action)
	_check(game.save.skinPerk == "hybrid", "automatic wood bonus")
	await _tab("outfits")
	await _press(page.entries.burrito_poop.action)
	await _press(page.entries.burrito_poop.action)
	await _tab("accessories")
	_check(page.entries.size() == SkinPerks.ACCESSORIES.size() + 44, "accessories only")
	_check(page.entries.coffee_poop.note.text.contains("25 GTP"), "price visible")
	await _press(page.entries.coffee_poop.action)
	await _press(page.entries.coffee_poop.action)
	_check(game.save.gtp == 10 and is_equal_approx(SkinPerks.combined(game.save,"tap"),1.10), "three sources")
	_check(game.persist(), "save")
	var restored := SaveStore.new(app.storage_path).restore(game.now)
	_check(restored.equippedSkinId == "wood" and restored.equippedCostumeId == "burrito_poop" and restored.equippedAccessoryId == "coffee_poop", "reload layers")
	await _capture("accessories")
	await _press(page.bar.find_child("BackToPlay", true, false) as Button)
	var portrait := app.dashboard.field.portrait
	_check(app.tab == "play" and portrait.current_id == "wood" and portrait.costume.id == "burrito_poop" and portrait.accessory.id == "coffee_poop", "play layers")
	await _press(app.buttons.collection)
	page = app.panels.page as CollectionPage
	await _tab("accessories")
	var selector := page.bar.find_child("SkinFilter", true, false) as OptionButton
	selector.item_selected.emit(1)
	await _settle()
	_check(page.entries.size() == 1, "owned only")
	await _press(page.entries.coffee_poop.action)
	_check(game.save.equippedAccessoryId == "" and game.save.equippedCostumeId == "burrito_poop", "remove cup")
	await _tab("skins")
	await _press(page.entries.classic_poop.action)
	_check(game.save.skinPerk == "" and game.save.equippedCostumeId == "burrito_poop", "switch skin")
	await _tab("outfits")
	await _press(page.entries.burrito_poop.action)
	_check(is_equal_approx(SkinPerks.combined(game.save, "tap"), 1.0), "remove final bonus")


func _case(locale: String, size: Vector2i) -> void:
	tag = "%s-%d" % [locale, size.x]
	root.size = size
	await _settle()
	var path := "user://skin-ui-%d-%d.json" % [OS.get_process_id(), Time.get_ticks_usec()]
	app = (load("res://main/main.tscn") as PackedScene).instantiate()
	app.storage_path = path
	root.add_child(app)
	app.clock.stop()
	app.dialogs._ack("skip")
	app.game.act("language", locale)
	app.game.act("setting", "reducedMotion", 1)
	app.navigate("play")
	await _settle()
	await _tour()
	app.queue_free()
	await _settle()
	for suffix: String in ["", ".bak", ".tmp", ".before-import"]:
		if FileAccess.file_exists(path + suffix):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path + suffix))


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if "--capture" in args and DisplayServer.get_name() != "headless":
		output = args[args.find("--capture") + 1]
		DirAccess.make_dir_recursive_absolute(output)
	for locale: String in ["pl", "en"]:
		for size: Vector2i in [Vector2i(1280, 800), Vector2i(360, 800), Vector2i(320, 568)]:
			await _case(locale, size)
	print("Skin UI: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
