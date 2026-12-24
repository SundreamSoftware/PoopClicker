extends SceneTree
## Open the live collection controls against an isolated test save.
## Pass -- --capture /path/to/dir on a rendering display to save the tested views.

const LOOK := ["s53", "c44", "a01", "a12", "a23", "a34"]
const EMPTY := ["", "", "", "", "", ""]
const COLLECTION := ["wood", "pirate_poop", "", "", "", "coffee_poop"]
const NEW_SKIN := ["s53", "multiverse_poop", "a01", "a12", "developer_poop", "coffee_poop"]
const NEW_COSTUME := ["wood", "c44", "a01", "a12", "developer_poop", "coffee_poop"]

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


func _filter(index: int, key: String = "WardrobeFilter") -> void:
	var selector := _control(key) as OptionButton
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
	_check(page.wardrobe._detail.text == ("Tylko ze skrzyń" if tag.begins_with("pl") else "Only from chests"),
		"chest-only preview label")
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
	await _filter(2, "WardrobeSource")
	await _filter(5)
	_check(_control("WardrobeShowAll").visible, "no mythic items in new right-hand slot")
	await _filter(0, "WardrobeSource")
	_check(_control("Wardrobe_time_traveller_poop") != null, "classic pocket watch in combined results")
	await _filter(2, "WardrobeSource")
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
		for part: String in LOOK.slice(1):
			_check(page.entries.skin.detail.text.contains(tr(WardrobeCatalog.items()[part].name)), "overview " + part)
		await _capture("overview")
		await _press("OpenWardrobe")
		_layout("large balances")
		await _press("ClearLook")
		_check(state.wardrobe == EMPTY and state.ownedSkins == original, "restore collection look")
	else:
		_check(_control("WearLook").disabled and _control("WearLook").text == tr("P_locked"), "release preview only")
		await _press("RevertLook")


func _check_mixed(look: Array) -> void:
	_check(page.wardrobe._portrait.look == look, "mixed preview " + str(look))
	_check(WardrobeCatalog.collection_look(app.game.save) == COLLECTION, "collection perks unchanged")
	if OS.is_debug_build():
		await _press("WearLook")
		var saved := SaveStore.new(app.storage_path).restore(app.game.now)
		_check(app.game.save.wardrobe == look and saved.wardrobe == look, "save mixed look")
	else:
		_check(_control("WearLook").disabled and app.game.save.wardrobe == EMPTY, "mixed preview only")


func _mixed() -> void:
	_check(page.wardrobe._portrait.look == COLLECTION, "start from purchased gear")
	await _press("Wardrobe_skins")
	await _filter(4)
	await _press("Wardrobe_s53")
	_check(page.wardrobe._portrait.look == ["s53", "pirate_poop", "", "", "", "coffee_poop"], "replace skin alone")
	await _press("Wardrobe_outfits")
	await _filter(1, "WardrobeSource")
	_check(_control("Wardrobe_corny_poop") != null and not _control("Wardrobe_c01"), "original outfits")
	await _filter(5)
	await _press("Wardrobe_multiverse_poop")
	_layout("original outfits")
	await _press("Wardrobe_accessories")
	await _press("Wardrobe_a01")
	await _press("WardrobeSlot3")
	await _press("Wardrobe_a12")
	await _press("WardrobeSlot4")
	await _filter(1, "WardrobeSource")
	await _press("Wardrobe_developer_poop")
	_layout("original pin and mug")
	await _capture("mixed")
	await _check_mixed(NEW_SKIN)
	await _press("Wardrobe_skins")
	await _filter(1, "WardrobeSource")
	await _press("Wardrobe_wood")
	await _press("Wardrobe_outfits")
	await _filter(5)
	await _press("Wardrobe_c44")
	await _check_mixed(NEW_COSTUME)
	await _press("ClearLook" if OS.is_debug_build() else "RevertLook")
	_check(page.wardrobe._portrait.look == COLLECTION, "restore purchased gear")
	if not OS.is_debug_build():
		await _filter(0)
		await _filter(1, "WardrobeSource")
		await _press("Wardrobe_corny_poop")
		_check(_control("WearLook").disabled, "unowned original item is preview only")
		await _press("Wardrobe_corny_poop")
		await _press("WearLook")
		_check(app.game.save.wardrobe == ["wood", "", "", "", "", "coffee_poop"], "owned release look")
		await _press("ClearLook")
		_check(page.wardrobe._portrait.look == COLLECTION, "restore release loadout")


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
	if pixels.x == 320:
		app.game.save.gtp = 200
		for id: String in ["wood", "pirate_poop", "coffee_poop"]:
			_check(app.game.act("buy_skin", id) and app.game.act("equip", id), "collection " + id)
		app.notice.clear()
	app.navigate("collection")
	await _settle()
	page = app.panels.page as CollectionPage
	await _tour()
	if pixels.x == 320:
		await _mixed()
	app.game.save.gtp = 1000
	for area: String in ["skins", "outfits", "accessories"]:
		page._select(area)
		await _settle()
		for item: Dictionary in WardrobeCatalog.DATA.data.items.values():
			if CollectionPage.COUNTS[mini(2, item.slot)] == area:
				_check(page.entries.has(item.id), "standard collection " + item.id)
				if WardrobeCatalog.chest_only(item.id):
					var row: PanelEntry = page.entries[item.id]
					_check(row.action == null and row.note.text == tr("W_chest_only"),
						"no GTP button " + item.id)
	page.entries.a42.action.pressed.emit()
	await _settle()
	_check(app.game.save.gtp == 0 and WardrobeCatalog.owned(app.game.save, "c43"), "buy full set")
	page.entries.a42.action.pressed.emit()
	await _settle()
	_check("a42" in app.game.save.wardrobe, "wear purchased accessory")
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
