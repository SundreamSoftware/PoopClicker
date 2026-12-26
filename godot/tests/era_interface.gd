extends SceneTree
## Real strip, reset confirmations and notation selector in an isolated profile.
## Add -- --capture /private/directory with a display to save the tested views.

const FLOOD_GENERATORS := {
	2: ["era_piston", "era_crew", "era_technician", "era_rocket"],
	3: ["era_lunar", "era_mars", "era_geyser", "era_probe"],
	4: ["era_filter", "era_tug", "era_stellar", "era_relay"],
	5: ["era_dynamo", "era_tidal", "era_rotor", "era_collector"],
}
const PRESTIGE_FACTORS := [10, 100, 1000, 10000]

var app: GameRoot
var game: GameSession
var folder := ""
var tag := ""
var failures := 0
var checks := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		printerr("Era UI ", tag, " ", label)
		failures += 1


func _settle() -> void:
	for i: int in 5: await process_frame


func _capture(label: String) -> void:
	await _settle()
	_check(app.size.x <= root.content_scale_size.x + 1, label + " viewport width")
	var page := app.panels.page
	if page:
		for node: Control in [page.body, page.bar]:
			_check(node.get_global_rect().end.x <= app.size.x + 1, label + " panel width")
	if folder.is_empty(): return
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	_check(image.save_png(folder.path_join(tag + "-" + label + ".png")) == OK, "capture " + label)


func _advance_to(count: int) -> void:
	while game.save.flushCount < count:
		game.save.runPPEarned = game.economy.flush_requirement().data()
		if not EraRules.flush(game.save):
			_check(false, "setup at F%d" % game.save.flushCount)
			return
	game.save.journey.bossDue = false
	game.save.activeEvent = null
	app.next_panel = 0 # The scene clock is stopped during scripted advancement.
	game._refresh()


func _shop_art(focus_id: String) -> void:
	app.navigate("shop")
	await _settle()
	var shop := app.panels.page as ShopPage
	if not shop or not shop.entries.has(focus_id):
		_check(false, "shop entry " + focus_id)
		return
	for generator: Dictionary in EraEconomy.RULES.data.generators:
		var id: String = generator.id
		if generator.chapter != game.save.era.chapter:
			_check(not shop.entries.has(id), "other chapter hidden " + id)
			continue
		if generator.unlockFlushCount > game.save.flushCount:
			_check(not game.economy.unlocked(id) and (not shop.entries.has(id) or shop.entries[id].action.disabled),
				"future generator locked " + id)
			continue
		var row := shop.entries.get(id) as ShopPage.GeneratorRow
		_check(row and row.heading.text != id, "translated generator " + id)
		if not row: continue
		var atlas := row.mark.texture as AtlasTexture
		var expected := EraArt.generator_icon(id)
		if ShopPage.GeneratorRow.SLOT.has(id):
			expected = ShopPage.GeneratorRow.glyph(ShopPage.GeneratorRow.SLOT[id])
		_check(expected and atlas and atlas.atlas and atlas.atlas == expected.atlas
			and atlas.region == expected.region and atlas.region.has_area(), "generator icon " + id)
	var focus := shop.entries[focus_id]
	if game.save.era.chapter >= 4:
		_check(focus.action.disabled, "empty wallet " + focus_id)
		game.save.currentPP = game.economy.cost(focus_id, 1).data()
		game._refresh()
		shop.refresh()
	shop.reveal_after_layout(focus)
	await _capture(focus_id)
	_check(focus.detail.get_line_count() == 1, "production and purchase gain fit " + focus_id)
	if game.save.era.chapter >= 4:
		_check(not focus.action.disabled and shop.scroller.get_global_rect().has_point(focus.action.get_global_rect().get_center()),
			"buy available " + focus_id)
		focus.action.pressed.emit()
		await _settle()
		_check(game.economy.level(focus_id) == 1 and game.production.pps.m > 0, "buy via shop " + focus_id)
		app.notice.clear()
	app.navigate("play")
	await _settle()


func _pipes() -> void:
	game.save.journey.longWon = 5
	app.navigate("journey")
	await _settle()
	var page := app.panels.page as JourneyPage
	_check(page.entries.long.action.visible and page.entries.long.action.disabled, "125 pending")
	_check(page.entries.long.detail.text == "119 / 125", "lifetime progress after Prestige")
	_check(page.entries.has("at200") and page.entries.has("at250"), "milestones through R03")
	_check(page.entries.at175.detail.text == tr("ERA_m175") and "FP" not in page.entries.at175.detail.text, "campaign tap effect")
	page._select("pipes")
	await _capture("pipes")
	_check(tr("ERA_gp") != "ERA_gp" and tr("ERA_pipe_unlock") != "ERA_pipe_unlock", "pipe translations")
	for id: String in ["start", "harvest"]:
		var action := page.entries[id].action
		_check(not action.disabled, "first level offered " + id)
		action.pressed.emit()
		await _settle()
		_check(page.entries[id].action.disabled, "no wasted GP " + id)
		_check(not game.act("pipe", id) and game.save.journey.pipes[id] == 1, "level cap " + id)
	game.save.journey.pipes.start = 2
	page._select("pipes")
	await _settle()
	_check(page.entries.start.action.disabled and not game.act("pipe", "start"), "legacy pipe stays capped")
	_check(game.save.journey.pipes.start == 2 and game.economy.unlocked("aqueduct"), "legacy generator remains unlocked")
	app.navigate("play")
	await _settle()


func _review(label: String, epoch: String = "") -> void:
	var old_f: int = game.save.flushCount
	var chapter := EraRules.chapter(game.save)
	var suffix := "-" + epoch if epoch else "-R%02d-F%d" % [chapter, old_f + int(label == "Flush")]
	_check(app.flush_button.visible and not app.flush_button.disabled, label + " available")
	_check(label in app.flush_button.text, label + " caption")
	app.flush_button.pressed.emit()
	await _capture(label + suffix)
	var page := app.panels.page as PrestigePage
	_check(page and page.confirming and app.flush_button.disabled, label + " confirmation")
	_check(not app.notice.visible, label + " controls unobstructed")
	if not page or not page.entries.has("reward"): return
	var confirm := page.entries.reward.action
	_check(label in confirm.text and not confirm.disabled, label + " confirm button")
	_check(page.scroller.get_global_rect().has_point(confirm.get_global_rect().get_center()), label + " primary action visible")
	var cancel := page.find_child("CancelReset", true, false) as Button
	_check(cancel and page.scroller.get_global_rect().has_point(cancel.get_global_rect().get_center()), label + " cancel visible")
	_check("ERA_" not in page.entries.progress.heading.text, "epoch translation")
	_check("ERA_" not in page.entries.progress.detail.text, "toilet translation")
	if epoch:
		_check(page.entries.reward.detail.text == tr(epoch) and tr(epoch) != epoch, "destination preview " + epoch)
		_check(page.entries.bonus.note.text == tr("ERA_next_flood") % (game.save.flushCount + 1), "upcoming Flood " + epoch)
	if label == "Prestige":
		var factor: int = PRESTIGE_FACTORS[chapter - 1]
		_check(app.flush_button.text == tr("ERA_prestige_bar") % [chapter + 1, factor], "Prestige strip")
		_check(page.entries.reward.detail.text == tr("ERA_prestige_info") % [chapter + 1, 5, str(factor)], "Prestige target and GP")
		_check(page.entries.reward.note.text.ends_with("×%d" % factor), "Prestige after multiplier")
		_check(page.entries.progress.note.text == tr("ERA_complete") % chapter, "completed chapter")
	if label in ["Flush", "Prestige"] and cancel:
		cancel.pressed.emit()
		await _settle()
		_check(not page.confirming and game.save.flushCount == old_f and EraRules.chapter(game.save) == chapter, "cancel keeps progress")
		page.entries.reward.action.pressed.emit()
		await _settle()
		confirm = page.entries.reward.action
	confirm.pressed.emit()
	await _settle()
	if label == "Flood":
		_check(app.dialogs.reveal and app.dialogs.reveal.title.text == label, "Flood reveal title")
		_check(app.dialogs.reveal and app.dialogs.reveal.footer.text == tr(epoch), "Flood reveal " + epoch)
		await _capture("unlocked" + suffix)
	elif label == "Flush" and old_f == 99:
		_check(app.dialogs.reveal and app.dialogs.reveal.footer.text == tr(EraRules.room_name(game.save)), "chapter finale")
	elif label == "Prestige":
		_check(EraRules.chapter(game.save) == chapter + 1 and game.save.flushCount == 0, "next chapter")
		_check(game.production.parts.prestige == PRESTIGE_FACTORS[chapter - 1], "Prestige multiplier applied")
		_check(game.save.journey.gpTotal == 5 * chapter, "GP credited once")
	if app.dialogs.kind == "sequence": app.dialogs.close()
	await _settle()


func _chapter(chapter: int) -> void:
	var gates := [20, 45, 70, 91]
	var next_epoch := 5 * (chapter - 1) + 2
	var next_seat := 25 * (chapter - 1) + 6
	app.navigate("flush")
	await _settle()
	(app.panels.page as PrestigePage)._select("destinations")
	await _capture("gates-R%02d" % chapter)
	var stages := app.panels.page.entries
	for i: int in gates.size():
		var key := "gate%d" % gates[i]
		_check(stages.has(key) and stages[key].detail.text == tr("ERA_AGE_%d" % (next_epoch + i)), "map " + key)
	if chapter < 5:
		var destination := "ERA_AGE_%d" % (5 * chapter + 1)
		_check(stages.has("gate100") and stages.gate100.detail.text == tr(destination), "Prestige to " + destination)
		_check(not stages.has("soon"), "next chapter available")
	else:
		_check(not stages.has("gate100") and stages.soon.detail.text == tr("ERA_limit") % [5, 100], "no R06")
	app.navigate("play")
	for i: int in gates.size():
		var gate: int = gates[i]
		_advance_to(gate - 1)
		game.save.runPPEarned = game.economy.flush_requirement().data()
		game._refresh()
		await _settle()
		var target := (chapter - 1) * 100 + (i + 1) * 25
		_check(app.dashboard.targets[2].text == "Σ %d/%d" % [game.save.era.total, target], "next total milestone")
		await _review("Flood", "ERA_AGE_%d" % (next_epoch + i))
		_check(game.save.flushCount == gate and game.save.flushPower == gate, "Flood F%d" % gate)
		_check(game.save.era.current == next_seat + 5 * i, "first room F%d" % gate)
		app.notice.clear()
		await _shop_art(FLOOD_GENERATORS[chapter][i])
		if gate == 91:
			_advance_to(99)
			game.save.runPPEarned = game.economy.flush_requirement().data()
			game._refresh()
			await _review("Flush")
			app.notice.clear()
		else:
			_advance_to((i + 1) * 25)
		await _claim_milestone(target)


func _claim_milestone(total: int) -> void:
	app.navigate("journey")
	await _settle()
	var page := app.panels.page as JourneyPage
	if total <= 250:
		var stage := page.entries["at%d" % total]
		_check(stage.note.text == tr("P_complete"), "automatic reward %d" % total)
		_check(not stage.detail.text.begins_with("EX_"), "milestone translation")
		page.reveal_after_layout(stage)
		await _capture("milestone-%d" % total)
	else:
		_check(not page.entries.has("at%d" % total), "no unearned milestone")
	_check(page.entries.long.action.visible and not page.entries.long.action.disabled, "claim %d" % total)
	page.entries.long.action.pressed.emit()
	await _settle()
	_check(game.progress.journey.long_target() == total + 25, "claim advances %d" % total)
	if total == 500:
		_check(not page.entries.long.action.visible, "no unreachable 525 claim")
	elif total in [300, 400]:
		_check(page.entries.long.action.visible and page.entries.long.action.disabled, "pending target %d" % (total + 25))
	app.navigate("play")
	await _settle()


func _outfit_reward() -> void:
	app.navigate("collection")
	await _settle()
	var page := app.panels.page as CollectionPage
	page._select("outfits")
	var row := page.entries.void_poop
	_check(row.action and not row.action.disabled and row.heading.text == tr("Void Poop"), "earned Void costume")
	_check("200" in row.note.text and "75%" in row.note.text, "both outfit unlock routes")
	var wallet: int = game.save.gtp
	row.action.pressed.emit()
	await _settle()
	_check(game.save.equippedCostumeId == "void_poop" and game.save.gtp == wallet, "wear reward free")
	_check(SkinPerks.combined(game.save, "idle") > 1 and SkinPerks.combined(game.save, "offline") > 1, "costume benefits")
	page.reveal_after_layout(page.entries.void_poop)
	await _capture("outfit-200")
	app.navigate("play")
	await _settle()


func _album(seat: int) -> void:
	var current := EraRules.chapter(game.save)
	app.navigate("rooms")
	await _settle()
	var page := app.panels.page as EraPage
	await _capture("album-R%02d" % current)
	for chapter: int in [1, 2, 3, 4, 5]:
		var key := "era_r%d" % chapter
		var tab := page.bar.find_child("Segment_" + key, true, false) as Button
		_check(tab and tab.is_visible_in_tree() and not tab.disabled, "album tab " + key)
		if not tab: return
		_check(tab.text == tr("P_" + key).replace(" · ", "\n") and tab.text.begins_with("R%02d" % chapter), "full tab name " + key)
		_check(app.get_global_rect().encloses(tab.get_global_rect()) and tab.size.x >= 44 and tab.size.y >= 44, "tab bounds " + key)
		tab.pressed.emit()
		await _settle()
		var last := str(25 * chapter)
		_check(page.entries.size() == 25 and page.entries.has(last), "album entries " + key)
		_check((page.entries[last].action == null) == (chapter != current), "album availability " + key)
	_check(not page.bar.find_child("Segment_era_r6", true, false), "no R06 tab")
	if current != 5:
		page._show_chapter("era_r%d" % current)
		await _settle()
	var longest := page.entries[str(seat)]
	page.reveal_after_layout(longest)
	await _capture("album-%d" % seat)
	longest.action.pressed.emit()
	await _settle()
	app.navigate("play")
	await _capture("seat-%d" % seat)
	var title := app.dashboard.field.location
	var font := title.get_theme_font("font")
	var width := font.get_string_size(title.text, HORIZONTAL_ALIGNMENT_LEFT, -1, title.get_theme_font_size("font_size")).x
	_check(title.text == tr("ERA_ROOM_%d" % seat) and width <= title.size.x, "full translated room name")
	_check(game.act("toilet", str(25 * current)), "return to final toilet")
	await _settle()


func _case(locale: String, size: Vector2i) -> void:
	tag = "%s-%d" % [locale, size.x]
	root.size = size
	await _settle()
	var path := "user://era-interface-%d-%d.json" % [OS.get_process_id(), Time.get_ticks_usec()]
	app = (load("res://main/campaign.tscn") as PackedScene).instantiate()
	app.storage_path = path
	root.add_child(app)
	app.clock.stop()
	app.dialogs._ack("skip")
	game = app.game
	if not game.save.has("era"):
		_check(false, "pilot active in main scene")
		app.queue_free()
		await _settle()
		return
	game.act("language", locale)
	game.act("setting", "reducedMotion", 1)
	app.navigate("display")
	await _settle()
	var sample := Big.of("1.25e15")
	_check(sample.fmt().ends_with("Qa"), "standard notation")
	_check(Big.of("1e1000").fmt().ends_with("e1000"), "standard fallback")
	var selector := app.panels.page.find_child("Segment_scientific", true, false) as Button
	selector.pressed.emit()
	await _capture("scientific")
	_check(game.save.era.scientific and sample.fmt().ends_with("e15"), "scientific notation")
	_check(Big.of("9.9999e500").fmt().ends_with("e501"), "scientific rollover")
	_check(game.store.preview_import(game.store.export_json(game.save), game.now).era.scientific, "notation round trip")
	app.navigate("play")
	game.save.currentPP = Big.of("1.25e1000").data()
	game._refresh()
	await _capture("wallet")
	_check("e1000 PP" in app.dashboard.pp.text, "large wallet")
	game.save.currentPP = game.economy.flush_requirement().data()
	game.save.runPPEarned = game.save.currentPP
	game._refresh()
	await _shop_art("era_leaves")
	await _review("Flush")
	_check(game.save.flushCount == 1 and game.save.flushPower == 1, "F0 to F1")
	_advance_to(19)
	game.save.runPPEarned = game.economy.flush_requirement().data()
	game._refresh()
	await _review("Flood", "ERA_AGE_2")
	_check(game.save.flushCount == 20 and game.save.flushPower == 20, "F19 to F20")
	app.notice.clear()
	app.navigate("flush")
	await _settle()
	(app.panels.page as PrestigePage)._select("destinations")
	await _capture("gates")
	_check(app.panels.page.entries.has("gate91"), "fourth Flood shown")
	app.navigate("play")
	_advance_to(100)
	await _shop_art("era_plumber")
	await _review("Prestige")
	_check(EraRules.chapter(game.save) == 2 and game.save.flushCount == 0, "R02 at F0")
	_advance_to(19)
	app.notice.clear()
	await _shop_art("era_steam")
	await _pipes()
	await _chapter(2)
	_check(game.save.era.current == 50 and game.save.gtp == 250, "rocket bathroom and 200th lifetime reward")
	await _outfit_reward()
	await _review("Prestige")
	_check(game.save.era.current == 51 and game.save.equippedCostumeId == "void_poop", "R03 F0 retains outfit")
	app.notice.clear()
	await _shop_art("era_orbit")
	await _chapter(3)
	_check(game.save.gtp == 500 and game.save.journey.frame, "250th lifetime reward")
	await _review("Prestige")
	_check(game.save.era.current == 76 and game.save.equippedCostumeId == "void_poop", "R04 F0 retains outfit")
	app.notice.clear()
	await _shop_art("era_photon")
	await _chapter(4)
	_check(game.save.gtp == 500 and game.save.era.total == 400, "R04 preserves milestone balance")
	await _album(95)
	await _review("Prestige")
	_check(game.save.era.current == 101 and game.save.equippedCostumeId == "void_poop", "R05 F0 retains outfit")
	app.notice.clear()
	await _shop_art("era_radio")
	await _chapter(5)
	_check(game.save.gtp == 500 and game.save.era.total == 500, "R05 preserves milestone balance")
	await _album(123)
	game.save.runPPEarned = Big.of("1e1000").data()
	game._refresh()
	await _capture("end")
	_check(not app.flush_button.visible and app.flush_caption.text == tr("ERA_soon_bar") % [5, 100], "R05 stops at F100")
	_check(app.dashboard.targets[2].text == "Σ 500", "no unreachable target at F100")
	_check(app.dashboard.goal_name.text == tr("ERA_ROOM_125"), "last room")
	app.navigate("flush")
	await _settle()
	_check(app.panels.page.entries.bonus.note.text == tr("ERA_limit") % [5, 100], "end of R05")
	_check(not app.panels.page.entries.has("reward"), "no reset beyond R05 F100")
	app.queue_free()
	await _settle()
	for suffix: String in ["", ".bak", ".tmp", ".before-era"]:
		if FileAccess.file_exists(path + suffix):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path + suffix))


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if "--capture" in args and DisplayServer.get_name() != "headless":
		folder = args[args.find("--capture") + 1]
		DirAccess.make_dir_recursive_absolute(folder)
	for locale: String in ["pl", "en"]:
		for size: Vector2i in [Vector2i(320, 568), Vector2i(390, 844)]:
			await _case(locale, size)
	print("Era interface: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
