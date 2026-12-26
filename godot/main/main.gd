class_name GameRoot
extends Control

@export var era_campaign := false

const TABS := ["play","shop","boosts","rewards","collection","more"]
const SHORTCUTS := {KEY_1:"play",KEY_2:"shop",KEY_3:"daily",KEY_4:"achieve",KEY_5:"collection",KEY_6:"preferences",KEY_F:"flush",KEY_Q:"quick",KEY_B:"boosts",KEY_S:"stats",KEY_R:"rooms"}
var game := GameSession.new()
var panels := GamePanels.new()
var dashboard := Dashboard.new()
var dialogs := GameDialogs.new()
var platform := PlatformService.new()
var sound := GameAudio.new()
var safe := MarginContainer.new()
var column := VBoxContainer.new()
var row := HBoxContainer.new()
var nav := BoxContainer.new()
var flush_meter := ProgressBar.new()
var flush_caption := Label.new()
var flush_button: Button
var rail := PanelContainer.new()
var sidebar := PanelContainer.new()
var notice := NoticeFeed.new()
var return_event: Button
var daily_marker := Label.new()
var shop_marker := PanelContainer.new()
var buttons: Dictionary[String, Button] = {}
var small_icons: Array[Texture2D] = []
var large_icons: Array[Texture2D] = []
var tab := "play"
var wide := false
var last_tick := 0
var last_wall := 0
var next_panel := 0
var storage_path := "user://poop-clicker.json"
var clock := Timer.new()
var ready_to_play := false
var _own_close := false

func _ready() -> void:
	theme = GameStyle.build()
	add_child(platform)
	game.use_era = era_campaign
	game.start(SaveStore.new(storage_path),platform,_utc())
	add_child(sound)
	sound.setup(game)
	add_child(safe)
	GameStyle.full(safe)
	safe.add_child(column)
	dashboard.header(column)
	column.add_child(row)
	GameStyle.expand(row)
	row.add_child(dashboard)
	dashboard.setup(game)
	dashboard.navigate.connect(navigate)
	dashboard.breakdown.connect(dialogs.factors)
	dashboard.offer_selected.connect(_offer_selected)
	sidebar.add_theme_stylebox_override("panel",GameStyle.box(Color("#11293b"),16,10))
	row.add_child(sidebar)
	sidebar.add_child(panels)
	panels.setup(game)
	panels.navigate.connect(navigate)
	return_event = GameStyle.button(column,"U_READY_EVENT",navigate.bind("play"),&"Accent")
	return_event.hide()
	# Receipts must never participate in the container's minimum size.
	add_child(notice)
	notice.attach(dashboard.field,sidebar)
	_build_flush_strip()
	column.add_child(rail)
	rail.add_child(nav)
	for key: String in TABS:
		var btn := GameStyle.button(nav,"U_"+key,navigate.bind("store" if key == "boosts" else key),&"Nav")
		small_icons.append(MenuArt.icon(key))
		large_icons.append(MenuArt.icon(key))
		buttons[key] = btn
		btn.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		btn.expand_icon = true
		btn.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		btn.add_theme_constant_override("h_separation",0)
	buttons.shop.add_child(shop_marker)
	shop_marker.mouse_filter = MOUSE_FILTER_IGNORE
	shop_marker.add_theme_stylebox_override("panel",GameStyle.box(GameStyle.RAIL,10,2,GameStyle.HONEY))
	shop_marker.set_anchors_preset(PRESET_TOP_RIGHT)
	shop_marker.offset_left = -22
	shop_marker.offset_right = -2
	shop_marker.offset_top = 1
	shop_marker.offset_bottom = 21
	GameStyle.picture(shop_marker,"P4_misc/golden_toilet_paper.png")
	shop_marker.hide()
	buttons.rewards.add_child(daily_marker)
	daily_marker.mouse_filter = MOUSE_FILTER_IGNORE
	daily_marker.add_theme_stylebox_override("normal", GameStyle.box(GameStyle.HONEY, 9, 0))
	daily_marker.add_theme_color_override("font_color", GameStyle.DARK)
	daily_marker.add_theme_font_size_override("font_size", 12)
	daily_marker.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	daily_marker.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	daily_marker.set_anchors_preset(PRESET_TOP_RIGHT)
	daily_marker.offset_left = -20
	daily_marker.offset_right = -2
	daily_marker.offset_top = 2
	daily_marker.offset_bottom = 20
	daily_marker.hide()
	add_child(dialogs)
	dialogs.setup(game)
	dialogs.navigate.connect(navigate)
	dialogs.reward_skipped.connect(sound.skip_reward)
	dialogs.reward_closed.connect(sound.end_reward)
	dialogs.reward_closed.connect(platform.cancel_interstitial)
	dialogs.reward_skipped.connect(platform.cancel_interstitial)
	dialogs.visibility_changed.connect(_modal_changed)
	game.problem.connect(_problem)
	game.completed.connect(_action)
	game.changed.connect(_refresh)
	game.event_resolved.connect(_event)
	game.achievement_unlocked.connect(_achievement)
	game.room_repaired.connect(_repaired)
	game.room_unlocked.connect(_unlocked_room)
	game.platform.cloud.uploaded.connect(_toast.bind("U_SAVED"))
	resized.connect(_layout)
	get_window().size_changed.connect(_scale_window)
	_apply_settings()
	_layout()
	navigate("shop" if wide else "play")
	clock.wait_time = 0.1
	clock.timeout.connect(_tick)
	add_child(clock)
	clock.start()
	last_tick = Time.get_ticks_msec()
	last_wall = _utc()
	# Only the running game owns window close. Embedded test scenes keep their host's policy.
	_own_close = get_tree().current_scene == self and get_tree().auto_accept_quit and AudioServer.get_driver_name() != "Dummy"
	if _own_close: get_tree().auto_accept_quit = false
	ready_to_play = true
	_refresh()
	if game.store.recovered: _problem("recovered")

func _build_flush_strip() -> void:
	column.add_child(flush_meter)
	flush_meter.custom_minimum_size.y = 40
	flush_meter.show_percentage = false
	flush_meter.max_value = 1.0
	flush_meter.step = 0.00001
	flush_meter.add_theme_stylebox_override("background",GameStyle.box(Color("#112d41"),12,0,Color("#29536a")))
	flush_meter.add_theme_stylebox_override("fill",GameStyle.box(Color("#126a72"),12))
	flush_meter.add_child(flush_caption)
	GameStyle.full(flush_caption)
	flush_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	flush_caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	flush_caption.add_theme_font_size_override("font_size",14)
	flush_button = GameStyle.button(column, "", _review_flush, &"Primary")
	flush_button.custom_minimum_size.y = 40
	flush_button.hide()


func _review_flush() -> void:
	if not (game.save.has("era") and EraRules.can_prestige(game.save)) and not game.economy.flush_preview(game.now).canFlush:
		return
	navigate("flush")
	if not panels.page is PrestigePage: return
	(panels.page as PrestigePage)._confirm()
	_update_flush_strip()


func _update_flush_strip() -> void:
	var preview := game.economy.flush_preview(game.now)
	var save := game.save
	var campaign := save.has("era")
	var prestige := campaign and EraRules.can_prestige(save)
	var ready: bool = prestige or (preview.canFlush and (not campaign or EraRules.can_advance(save)))
	flush_meter.visible = not ready
	flush_button.visible = ready
	if ready:
		flush_button.disabled = tab == "flush" and panels.page is PrestigePage and panels.page.confirming
		if prestige:
			var destination := EraRules.chapter(save) + 1
			flush_button.text = tr("ERA_prestige_bar") % [destination, int(EraEconomy.prestige_factor(destination))]
		else:
			var action := tr("ERA_flood" if EraRules.is_flood(save) else "ERA_flush") if campaign else tr("U_flush")
			if campaign: action += "  ·  F%d" % (save.flushCount + 1)
			flush_button.text = action + "   ·   +" + Big.of(preview.flushPowerGain).fmt() + (" FP" if flush_button.disabled else " FP   ›")
	elif campaign and EraRules.at_chapter_end(save) and not EraRules.has_next_chapter(save):
		flush_meter.value = 1.0
		flush_caption.text = tr("ERA_soon_bar") % [EraRules.chapter(save), save.flushCount]
	else:
		var ratio: float = preview.runPPEarned.div(preview.requiredPP).num()
		flush_meter.value = ratio
		var progress := tr("V_progress")
		if campaign:
			progress = "R%02d  ·  F%d" % [EraRules.chapter(save), save.flushCount]
		flush_caption.text = progress + "   " + str(mini(99, floori(100*ratio))) + "%    ·    " + preview.runPPEarned.fmt() + " / " + preview.requiredPP.fmt() + " PP"
		if campaign and flush_caption.get_theme_font("font").get_string_size(flush_caption.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x > size.x - 26:
			flush_caption.text = progress + "   ·   " + str(mini(99, floori(100*ratio))) + "%   ·   " + preview.requiredPP.fmt() + " PP"


func _utc() -> int:
	return int(Time.get_unix_time_from_system()*1000.0)

func _tick() -> void:
	if game.paused: return
	var t := Time.get_ticks_msec()
	var wall := _utc()
	var elapsed := t-last_tick
	if elapsed > 5000 or wall-last_wall > 5000:
		game.suspend()
		game.resume(wall)
	else:
		game.advance(elapsed)
	last_tick = t
	last_wall = wall

func _scale_window() -> void:
	var window := get_window()
	var pixels: Vector2i = window.size
	if pixels.x <= 0 or pixels.y <= 0: return
	var logical := UiScale.logical_size(pixels,game.save.settings.uiScale)
	if window.content_scale_size != logical: window.content_scale_size = logical

func _apply_settings() -> void:
	Big.scientific = game.save.has("era") and game.save.era.scientific
	notice.reduced = game.save.settings.reducedMotion
	Engine.max_fps = game.save.settings.fps
	if not OS.has_feature("mobile") and DisplayServer.get_name() != "headless":
		var full := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
		if full != bool(game.save.settings.fullscreen):
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if not full else DisplayServer.WINDOW_MODE_WINDOWED)
	_scale_window()
	next_panel = 0

func _layout() -> void:
	var previous := wide
	wide = size.x >= 870 and size.x >= size.y*1.12
	var margins := [10,10,10,10] if not wide else [16,14,16,16]
	if OS.has_feature("mobile"):
		var usable := DisplayServer.get_display_safe_area()
		var pixels := DisplayServer.screen_get_size()
		if usable.has_area():
			var ratio := size/Vector2(pixels)
			margins = [10+ceil(usable.position.x*ratio.x),10+ceil(usable.position.y*ratio.y),
				10+ceil((pixels.x-usable.end.x)*ratio.x),10+ceil((pixels.y-usable.end.y)*ratio.y)]
	for i: int in 4:
		safe.add_theme_constant_override(["margin_left","margin_top","margin_right","margin_bottom"][i],margins[i])
	var narrow_desktop := wide and size.x < 1100
	var gap := 10 if narrow_desktop else 14
	column.add_theme_constant_override("separation",gap if wide else 8)
	row.add_theme_constant_override("separation",gap if wide else 0)
	dashboard.header_width = size.x - margins[0] - margins[2]
	dashboard.arrange(wide)
	sidebar.custom_minimum_size.x = clampf(size.x*.375,410,540) if wide else 0.0
	sidebar.size_flags_horizontal = SIZE_FILL if wide else SIZE_EXPAND_FILL
	sidebar.add_theme_stylebox_override("panel",GameStyle.frame(12 if wide else 6))
	_arrange_rail(narrow_desktop)
	if ready_to_play and previous != wide: navigate("shop" if wide and tab == "play" else tab)

func _arrange_rail(narrow_desktop: bool) -> void:
	var target: BoxContainer = row if wide else column
	if rail.get_parent() != target:
		rail.reparent(target,false)
		if wide: row.move_child(rail,0)
	nav.vertical = wide
	nav.add_theme_constant_override("separation",5 if wide else 3)
	var tight := size.y < 680
	var nav_width := 100 if narrow_desktop else 112
	rail.custom_minimum_size.x = nav_width if wide else 0
	rail.add_theme_stylebox_override("panel",GameStyle.frame(6) if wide else StyleBoxEmpty.new())
	var font_size := 14 if wide else (12 if dashboard.header_width >= 365 else 11)
	var index := 0
	for key: String in TABS:
		var btn := buttons[key]
		btn.size_flags_horizontal = SIZE_EXPAND_FILL
		btn.size_flags_vertical = SIZE_EXPAND_FILL if wide else SIZE_FILL
		btn.icon = large_icons[index] if wide else small_icons[index]
		btn.custom_minimum_size = Vector2(44,55 if wide else (58 if tight else 68))
		btn.add_theme_font_size_override("font_size",font_size)
		btn.add_theme_constant_override("icon_max_width",(34 if tight else 43) if wide else (29 if tight else 36))
		btn.add_theme_constant_override("v_separation",4 if wide else 1)
		btn.tooltip_text = tr("U_"+key) + "  [" + str(index+1) + "]" if wide else ""
		index += 1

func navigate(route: String) -> void:
	if route == "flush" and not game.flush_visible(): return
	var target := route
	if route.begins_with("item/") or route == "upgrades": route = "shop"
	# All Boosts shortcuts open the same shop unless they point to active timers.
	if route == "supply": route = "store"
	if route == "boosts":
		var running: bool = not game.save.activeBoosts.is_empty() or game.progress.journey.active_boost(game.now)
		route = "inventory" if running else "store"
	if route=="premium": route="packages"
	if route == "worlds": route = "collection"
	if route in ["chests", "chest_store"]: route = "boosts"
	if route not in TABS and route not in ["stats","flush","quick","rooms","repairs","journey","settings","daily","achieve","preferences","display","audio","privacy","save","about","store","packages","inventory"]: return
	tab = route
	dashboard.visible = wide or tab == "play"
	sidebar.visible = wide or tab != "play"
	var view := "quick" if wide and tab == "play" else tab
	panels.open(view)
	if wide and tab == "play": panels.page.bar.find_child("BackToPlay", true, false).hide()
	match target:
		"chest_store": (panels.page as ShopPage)._show_view("chest_store")
		"inventory": (panels.page as ShopPage)._show_view("effects")
		"worlds": (panels.page as CollectionPage)._select("worlds")
		"packages": (panels.page as ShopPage)._change_area("premium")
		"upgrades": (panels.page as ShopPage)._change_area("upgrades")
		"chests": (panels.page as ShopPage).show_vault()
	if target.begins_with("item/"):
		var id := target.trim_prefix("item/")
		if panels.page.entries.has(id):
			var item := panels.page.entries[id]
			panels.page.reveal_after_layout(item)
			if not item.action.disabled: item.action.grab_focus()
	var selected := route
	if route in ["daily","achieve","journey","flush"]: selected = "rewards"
	if route in ["settings","preferences","stats","display","audio","privacy","save","about"]: selected = "more"
	if route in ["store","inventory","packages"]: selected = "boosts"
	if route in ["rooms","repairs"]: selected = "collection"
	if route == "quick": selected = "shop"
	for key: String in buttons:
		buttons[key].theme_type_variation = &"Current" if key == selected else &"Nav"
	if not game.save.settings.reducedMotion and sidebar.visible:
		sidebar.modulate.a = 0.65
		sidebar.create_tween().tween_property(sidebar,"modulate:a",1.0,0.14)
	next_panel = 0
	if ready_to_play: _refresh()

func _offer_selected(open_shop: bool) -> void:
	var id := game.close_offer(open_shop)
	dashboard.show_offer({"id":""})
	if open_shop and not id.is_empty():
		navigate("premium")
		var shop := panels.page as ShopPage
		if shop.entries.has(id): shop.reveal_after_layout(shop.entries[id])

func _update_offers() -> void:
	var playing := tab=="play" and dashboard.is_visible_in_tree()
	var view := game.offer_view(playing)
	if tab=="daily": view.badge = false
	dashboard.show_offer(view)
	if view.get("confirm",false):
		# Navigation and dialogs may still supersede this refresh in the same frame.
		get_tree().process_frame.connect(_confirm_visible.bind(view.id),CONNECT_ONE_SHOT)
	shop_marker.visible = view.badge
	buttons.shop.accessibility_name = tr("U_shop")+(" · Starter Pack" if view.badge else "")

func _confirm_visible(id: String) -> void:
	if is_inside_tree() and (dashboard.offer.is_visible_in_tree() or dashboard.promo_tile.is_visible_in_tree()) and tab=="play":
		game.confirm_offer(id)

func _modal_changed() -> void:
	if not is_inside_tree(): return
	game.modal_active = dialogs.visible
	if dialogs.visible and ready_to_play: _update_offers()
	safe.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED if dialogs.visible else Control.FOCUS_BEHAVIOR_INHERITED
	_sync_event_visibility()

func _sync_event_visibility() -> void:
	var field_ready := dashboard.is_visible_in_tree() and not dialogs.visible
	game.progress.events.set_field_available(field_ready, game.now)
	var active := game.save.activeEvent != null
	return_event.visible = active and not dashboard.visible and not dialogs.visible
	notice.block(dialogs.visible or (active and field_ready) or (game.save.has("era") and tab == "flush"))

func _refresh() -> void:
	if not ready_to_play: return
	_update_flush_strip()
	var detail := game.now >= next_panel
	if detail:
		next_panel = game.now+250
		panels.refresh()
		var rewards := 0
		for task: Dictionary in game.save.dailyChallenges:
			if task.completed and not task.claimed: rewards += 1
		if not game.save.dailyChestClaimed and rewards == 0 and not game.save.dailyChallenges.is_empty():
			if game.save.dailyChallenges.all(func(task: Dictionary) -> bool: return task.claimed): rewards = 1
		daily_marker.visible = rewards > 0
		daily_marker.text = str(rewards)
		buttons.rewards.accessibility_name = tr("MAP_missions") % rewards if rewards else tr("U_rewards")
	dialogs.refresh()
	_sync_event_visibility()
	dashboard.refresh(detail)
	if detail and dashboard.visible and (wide or tab == "play"): dialogs.tutorial()
	if detail or dashboard.offer.visible or dashboard.promo_tile.visible or shop_marker.visible: _update_offers()

func _action(action: String, id: String) -> void:
	next_panel = 0
	match action:
		"language","setting":
			if id in ["sfxVolume","musicVolume","musicTrack"]: return
			_apply_settings()
			_layout()
		"import","export": dialogs.transfer(action == "export")
		"reset","imported":
			notice.clear()
			_apply_settings()
			navigate.call_deferred("play")
			_toast("U_RESET" if action == "reset" else "U_IMPORTED")
		"flush":
			dialogs.animate("flush", {
				"fp": game.last_flush_gain,
				"crown": (EraRules.chapter(game.save) == 1 and EraRules.at_chapter_end(game.save)) if game.save.has("era") else game.progress.rooms.crowned(),
			})
		"chest_open": dialogs.animate(id, game.progress.last_chest)
		_ when action == "stock_buy" or Journey.REWARD_ITEMS.has(action): _toast("V_added")
		"vault_claim", "vault_exchange": _toast("U_COLLECTED")
		"buy":
			_toast(tr("U_BOUGHT_RATE") % game.last_buy_increase.fmt() if game.last_buy_increase.gt(0) else "U_BOUGHT")
		"restored": _toast("U_SYNCHRONIZED")
		"purchased":
			if tab in ["store", "packages"]: panels.refresh()
			_toast("U_BOUGHT")
		"buy_auto","buy_skin","chest_buy": _toast("U_BOUGHT")
		"achievement","streak","bathroom","daily","mission","daily_chest","dump_claim","instant_pps","income_boost": _toast("U_COLLECTED")
		"breakthrough": navigate.call_deferred("play")
		"toilet": navigate.call_deferred("play")
		"world": navigate.call_deferred("repairs" if game.save.has("era") else "play")
		"golden_spawn","event_retry":
			if not wide: navigate.call_deferred("play")

func _repaired(id: String, stars: int) -> void:
	var room := game.progress.rooms.status(id)
	if stars == 3:
		notice.push(tr("MAP_trophy") % tr(room.trophy), true)
	elif id == "omni_throne":
		notice.push(tr("MAP_built"), true)
	elif not room.hasPart:
		notice.push(tr("MAP_bonus_chest"), true)
	else:
		notice.push(tr("MAP_repair") % tr(room.part), true)
	next_panel = 0

func _unlocked_room(id: String) -> void:
	if game.save.has("era"):
		if id.begins_with("ERA_ROOM_"): notice.push(tr("MAP_unlocked") % tr(id), true)
		return
	notice.push(tr("MAP_unlocked") % tr(game.progress.rooms.status(id).title), true)
	next_panel = 0

func _event(id: String, success: bool, gtp: int, pp: Big) -> void:
	notice.push(dashboard.field.event_result(id,success,gtp,pp),true)
	platform.track("event_complete" if success else "event_fail",{"event":id})

func _achievement(id: String) -> void:
	for entry: Dictionary in game.catalog.ACHIEVEMENTS:
		if entry.id == id:
			notice.unlock(entry.name)
			break
	platform.track("achievement_unlock",{"achievement":id})

func _problem(reason: String) -> void:
	_toast("U_"+reason)

func _toast(key: String) -> void:
	notice.push(tr(key))

func _input(event: InputEvent) -> void:
	if not ready_to_play or not event is InputEventKey: return
	if dialogs.visible:
		if dialogs.handle_key(event): get_viewport().set_input_as_handled()
		return
	# Space belongs to the field even when a purchase retained keyboard focus.
	# Consume both edges before BaseButton processes them. Enter activates focus.
	if event.keycode == KEY_SPACE and dashboard.visible:
		get_viewport().set_input_as_handled()
		if event.pressed and not event.echo: game.tap()

func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo or dialogs.visible: return
	if event.keycode == KEY_ESCAPE: _back()
	elif event.keycode == KEY_F11: game.act("setting","fullscreen",int(not game.save.settings.fullscreen))
	elif SHORTCUTS.has(event.keycode): navigate(SHORTCUTS[event.keycode])
	else: return
	get_viewport().set_input_as_handled()

func _back() -> void:
	if dialogs.visible: dialogs.back()
	elif tab != "play": navigate("play")
	elif OS.has_feature("android"): _close_app()

func _close_app() -> void:
	if not ready_to_play: return
	ready_to_play = false
	clock.stop()
	game.suspend()
	await sound.shutdown()
	get_tree().quit()

func _notification(what: int) -> void:
	if not ready_to_play: return
	match what:
		NOTIFICATION_WM_CLOSE_REQUEST:
			if _own_close: _close_app()
			else: game.suspend()
		NOTIFICATION_APPLICATION_PAUSED:
			clock.stop()
			sound.suspend(true)
			game.suspend()
		NOTIFICATION_APPLICATION_RESUMED:
			sound.suspend(false)
			last_tick = Time.get_ticks_msec()
			last_wall = _utc()
			game.resume(last_wall)
			clock.start()
		NOTIFICATION_WM_GO_BACK_REQUEST: _back()
		NOTIFICATION_APPLICATION_FOCUS_OUT:
			platform.cancel_interstitial()
			Engine.max_fps = 15
			if not game.paused: game.persist()
		NOTIFICATION_APPLICATION_FOCUS_IN:
			Engine.max_fps = game.save.settings.fps
			platform.ads.interstitial.reconcile()

func _exit_tree() -> void:
	if _own_close: get_tree().auto_accept_quit = true
	if ready_to_play and not game.paused: game.suspend()
