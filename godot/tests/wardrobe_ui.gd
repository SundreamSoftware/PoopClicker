extends SceneTree
## Open the live collection controls against an isolated test save.
## Pass -- --capture /path/to/dir on a rendering display to save the tested views.

const LOOK := ["s53", "c44", "a01", "a12", "a23", "a34"]
const EMPTY := ["", "", "", "", "", ""]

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
		printerr("Wardrobe UI ", tag, " ", label)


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


func _control(key: String) -> Button:
	return page.find_child(key, true, false) as Button


func _press(key: String) -> void:
	var btn := _control(key)
	var enabled := btn != null and btn.is_visible_in_tree() and not btn.disabled
	_check(enabled, "enabled " + key)
	if not enabled:
		return
	if page.scroller.is_ancestor_of(btn):
		page.reveal(btn)
		await _settle()
		_check(page.scroller.get_global_rect().has_point(btn.get_global_rect().get_center()), "scroll " + key)
	_check(btn.size.y >= 44 and btn.size.x >= 44, "touch size " + key)
	var motion := InputEventMouseMotion.new()
	motion.position = btn.get_global_rect().get_center()
	root.push_input(motion, true)
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.position = motion.position
	for pressed: bool in [true, false]:
		click.pressed = pressed
		root.push_input(click, true)
	await _settle()


func _drag_tile() -> void:
	var touch := InputEventScreenTouch.new()
	touch.position = root.get_final_transform() * _control("Wardrobe_s02").get_global_rect().get_center()
	touch.pressed = true
	Input.parse_input_event(touch)
	await process_frame
	var drag := InputEventScreenDrag.new()
	drag.relative = Vector2(0, -32)
	drag.position = touch.position + drag.relative
	Input.parse_input_event(drag)
	await process_frame
	touch.pressed = false
	touch.position = drag.position
	Input.parse_input_event(touch)
	await _settle()
	_check(page.scroller.scroll_vertical > 0 and _control("RevertLook").disabled, "drag scrolls without trying on")


func _layout(label: String) -> void:
	_check(page.bar.get_global_rect().end.x <= app.size.x + 1, "header " + label)
	_check(page.scroller.size.y >= 116, "grid viewport " + label + " " + str(page.scroller.size))
	_check(page.body.get_combined_minimum_size().x <= page.scroller.size.x, "grid width " + label)
	for control: Control in page.find_children("*", "Control", true, false):
		if not control.is_visible_in_tree():
			continue
		if control is Label or control is Button:
			_check(not control.text.begins_with("W_") and not control.text.begins_with("P_"), "localized " + control.name)
			_check(control.get_global_rect().end.x <= app.size.x + 1, "width " + control.name)


func _filter(index: int) -> void:
	var selector := _control("WardrobeFilter") as OptionButton
	selector.item_selected.emit(index)
	await _settle()


func _tour() -> void:
	var state := app.game.save
	var original: Array = state.ownedSkins.duplicate()
	await _press("OpenWardrobe")
	_check(page.area == "wardrobe" and state.wardrobe == EMPTY, "starts with collection look")
	_layout("skins")
	await _capture("skins")
	await _drag_tile()
	await _press("Wardrobe_s02")
	var status := page.find_child("LookStatus", true, false) as Label
	var title := page.find_child("LookTitle", true, false) as Label
	_check(title.text == ("Karmel" if tag.begins_with("pl") else "Caramel"), "item language")
	_check(status.text == tr("W_preview") and state.wardrobe == EMPTY, "unsaved preview")
	await _press("RevertLook")
	_check(status.text == tr("W_active") and _control("WearLook").disabled, "discard")
	await _press("WardrobeNext")
	_check(_control("Wardrobe_s10") != null and not _control("Wardrobe_s01"), "second page")
	await _press("WardrobePrev")
	await _filter(4)
	await _press("Wardrobe_s53")
	await _press("Wardrobe_outfits")
	await _filter(5)
	_check(_control("Wardrobe_c44") != null and not _control("Wardrobe_c01"), "mythic filter")
	await _press("Wardrobe_c44")
	_layout("costumes")
	await _capture("costumes")
	await _press("Wardrobe_accessories")
	for slot: int in range(2, 6):
		await _press("WardrobeSlot%d" % slot)
		await _press("Wardrobe_" + LOOK[slot])
	_layout("accessories")
	_check(state.wardrobe == EMPTY, "accessories still pending")
	await _capture("accessories")
	await _press("Wardrobe_a39")
	_layout("long item")
	await _press("Wardrobe_a34")
	await _filter(5)
	_check(page.body.find_children("Wardrobe_a*", "Button", true, false).is_empty(), "no mythic treats")
	await _press("WardrobeShowAll")
	if OS.is_debug_build():
		await _press("WearLook")
		_check(state.wardrobe == LOOK and status.text == tr("W_active"), "all six slots")
		_check(state.ownedSkins == original, "separate inventory")
		await _capture("equipped")
		var restored := SaveStore.new(app.storage_path).restore(app.game.now)
		_check(restored.wardrobe == LOOK, "saved look")
		await _press("Wardrobe_a34")
		_check(title.text == tr("W_empty") and state.wardrobe == LOOK, "toggle one slot in preview")
		await _press("RevertLook")
		_check(title.text == tr("W_item_a34"), "recover saved slot")
		state.currentPP = Big.of("9.997e150").data()
		state.gtp = 12345678
		await _press("BackToPlay")
		_check(page.area == "overview" and page.entries.skin.heading.text == tr("W_item_s53"), "overview")
		await _press("OpenWardrobe")
		_layout("large balances")
		await _press("ClearLook")
		_check(state.wardrobe == EMPTY and state.ownedSkins == original, "restore collection look")
	else:
		_check(_control("WearLook").disabled and _control("WearLook").text == tr("P_locked"), "release preview only")


func _case(locale: String, pixels: Vector2i) -> void:
	tag = "%s-%d" % [locale, pixels.x]
	root.size = pixels
	await _settle()
	var path := "user://wardrobe-ui-%d-%d.json" % [OS.get_process_id(), Time.get_ticks_usec()]
	app = (load("res://main/main.tscn") as PackedScene).instantiate()
	app.storage_path = path
	root.add_child(app)
	app.clock.stop()
	app.dialogs._ack("skip")
	app.game.act("language", locale)
	app.game.act("setting", "reducedMotion", 1)
	app.navigate("collection")
	await _settle()
	page = app.panels.page as CollectionPage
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
		for pixels: Vector2i in [Vector2i(1280, 800), Vector2i(360, 800), Vector2i(320, 568)]:
			await _case(locale, pixels)
	print("Wardrobe UI: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
