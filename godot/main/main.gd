class_name GameRoot
extends Control

const TABS := ["play","shop","daily","achieve","collection","settings"]
const SHORTCUTS := {KEY_1:"play",KEY_2:"shop",KEY_3:"daily",KEY_4:"achieve",KEY_5:"collection",KEY_6:"settings",KEY_F:"flush",KEY_Q:"quick",KEY_B:"boosts",KEY_S:"stats"}
var game := GameSession.new()
var panels := GamePanels.new()
var dashboard := Dashboard.new()
var dialogs := GameDialogs.new()
var platform := PlatformService.new()
var sound := GameAudio.new()
var safe := MarginContainer.new()
var column := VBoxContainer.new()
var row := HBoxContainer.new()
var nav := HBoxContainer.new()
var sidebar := PanelContainer.new()
var notice: Label
var toast_animation: Tween
var buttons: Dictionary[String, Button] = {}
var nav_icons: Dictionary[String, TextureRect] = {}
var tab := "play"
var wide := false
var last_tick := 0
var last_wall := 0
var next_panel := 0
var storage_path := "user://poop-clicker.json"
var clock := Timer.new()
var ready_to_play := false

func _ready() -> void:
	theme = GameStyle.build()
	add_child(platform)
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
	sidebar.add_theme_stylebox_override("panel",GameStyle.box(Color("#11293b"),16,10))
	row.add_child(sidebar)
	sidebar.add_child(panels)
	panels.setup(game)
	panels.navigate.connect(navigate)
	column.add_child(nav)
	nav.add_theme_constant_override("separation",3)
	for name_key: String in TABS:
		var btn := GameStyle.button(nav,"U_"+name_key,navigate.bind(name_key),&"Nav")
		var icon := GameStyle.picture(btn,"P1_ui/nav/"+name_key+".svg")
		nav_icons[name_key] = icon
		icon.size = Vector2(22,22)
		icon.set_anchors_preset(Control.PRESET_CENTER)
		buttons[name_key] = btn
		btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		btn.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		btn.add_theme_constant_override("v_separation",2)
		btn.size_flags_horizontal = SIZE_EXPAND_FILL
		btn.clip_text = true
		btn.custom_minimum_size.y = 56
		buttons[name_key] = btn
	add_child(dialogs)
	dialogs.setup(game)
	dialogs.navigate.connect(navigate)
	notice = GameStyle.label(self,15,GameStyle.INK,true)
	notice.add_theme_stylebox_override("normal",GameStyle.box(Color("#06111af5"),12,12,GameStyle.MINT))
	notice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	notice.hide()
	game.problem.connect(_problem)
	game.completed.connect(_action)
	game.changed.connect(_refresh)
	game.event_resolved.connect(_event)
	game.achievement_unlocked.connect(_achievement)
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
	ready_to_play = true
	_refresh()
	if game.store.recovered: _problem("recovered")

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
	var factor: float = game.save.settings.uiScale
	var landscape := pixels.x >= pixels.y
	var units: float = minf(pixels.y/800.0, pixels.x/1140.0) if landscape else minf(pixels.x/404.0,pixels.y/760.0)
	var scale_by: float = minf(maxf(units,1.0)*factor,minf(pixels.x/360.0,pixels.y/580.0))
	var logical := Vector2i((Vector2(pixels)/maxf(0.1,scale_by)).round())
	if window.content_scale_size != logical: window.content_scale_size = logical

func _apply_settings() -> void:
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
	var margins := [10,10,10,10] if not wide else [20,14,20,14]
	if OS.has_feature("mobile"):
		var usable := DisplayServer.get_display_safe_area()
		var pixels := DisplayServer.screen_get_size()
		if usable.has_area():
			var ratio := size/Vector2(pixels)
			margins = [10+ceil(usable.position.x*ratio.x),10+ceil(usable.position.y*ratio.y),
				10+ceil((pixels.x-usable.end.x)*ratio.x),10+ceil((pixels.y-usable.end.y)*ratio.y)]
	for i: int in 4:
		safe.add_theme_constant_override(["margin_left","margin_top","margin_right","margin_bottom"][i],margins[i])
	dashboard.wide = wide
	row.add_theme_constant_override("separation",16 if wide else 0)
	sidebar.custom_minimum_size.x = clampf(size.x*0.41,405,540) if wide else 0.0
	sidebar.size_flags_horizontal = SIZE_FILL if wide else SIZE_EXPAND_FILL
	sidebar.add_theme_stylebox_override("panel",GameStyle.box(Color("#11293b"),16,12 if wide else 6))
	for key: String in buttons:
		var btn := buttons[key]
		btn.add_theme_font_size_override("font_size",16 if wide else 11)
		btn.add_theme_constant_override("icon_max_width",22 if wide else 20)
		var icon := nav_icons[key]
		icon.position = btn.size*0.5 - Vector2(11,11)
		var font := btn.get_theme_font("font")
		var text_width := font.get_string_size(tr("U_"+key),HORIZONTAL_ALIGNMENT_LEFT,-1,16).x
		icon.visible = wide
		icon.offset_left = -text_width*0.5-30.0
		icon.offset_right = icon.offset_left+22.0
		icon.offset_top = -11.0
		icon.offset_bottom = 11.0
		btn.icon = null if wide else icon.texture
		btn.vertical_icon_alignment = VERTICAL_ALIGNMENT_CENTER if wide else VERTICAL_ALIGNMENT_TOP
		btn.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT if wide else HORIZONTAL_ALIGNMENT_CENTER
		btn.custom_minimum_size.y = 50 if wide else 54
		btn.add_theme_constant_override("h_separation",8 if wide else 0)
		btn.alignment = HORIZONTAL_ALIGNMENT_CENTER
		if wide: btn.add_theme_constant_override("icon_max_width",24)
	if ready_to_play and previous != wide: navigate("shop" if wide and tab == "play" else tab)
	_position_notice()

func navigate(route: String) -> void:
	if route not in TABS and route not in ["stats","flush","boosts","quick"]: return
	tab = route
	dashboard.visible = wide or tab == "play"
	sidebar.visible = wide or tab != "play"
	var view := "quick" if wide and tab == "play" else tab
	panels.open(view)
	for key: String in buttons:
		buttons[key].theme_type_variation = &"Current" if key == tab else &"Nav"
	if not game.save.settings.reducedMotion and sidebar.visible:
		sidebar.modulate.a = 0.65
		sidebar.create_tween().tween_property(sidebar,"modulate:a",1.0,0.14)
	next_panel = 0
	if ready_to_play: _refresh()

func _refresh() -> void:
	if not ready_to_play: return
	var detail := game.now >= next_panel
	if detail:
		next_panel = game.now+250
		panels.refresh()
	dashboard.refresh(detail)
	dialogs.refresh()
	if detail and dashboard.visible and (wide or tab == "play"): dialogs.tutorial()

func _action(action: String, id: String) -> void:
	next_panel = 0
	match action:
		"language","setting":
			_apply_settings()
			_layout()
		"import","export": dialogs.transfer(action == "export")
		"reset","imported":
			_apply_settings()
			navigate.call_deferred("play")
			_toast("U_RESET" if action == "reset" else "U_IMPORTED")
		"flush":
			navigate.call_deferred("play")
			dialogs.animate(true)
		"chest_open":
			var results := PackedStringArray()
			var reward := game.progress.last_chest
			if reward.gtp > 0: results.append("+%d GTP" % reward.gtp)
			if reward.ppMinutes > 0: results.append(tr("U_MIN") % reward.ppMinutes)
			if reward.idleBoostMinutes > 0: results.append(tr("U_IDLE"))
			if reward.goldenShower: results.append(tr("Golden Poop Shower"))
			dialogs.animate(false," · ".join(results))
		"restored": _toast("U_SYNCHRONIZED")
		"buy","buy_auto","buy_skin","chest_buy","purchased": _toast("U_BOUGHT")
		"achievement","streak","bathroom","daily","mission","daily_chest","dump_claim","instant_pps","income_boost": _toast("U_COLLECTED")
		"world","equip": navigate.call_deferred("play")
		"golden_spawn","event_retry":
			if not wide: navigate.call_deferred("play")

func _event(id: String, success: bool, gtp: int, pp: Big) -> void:
	_toast("+%s PP  ·  +%d GTP" % [pp.fmt(),gtp] if success else "U_FAIL")
	platform.track("event_complete" if success else "event_fail",{"event":id})

func _achievement(id: String) -> void:
	for entry: Dictionary in game.catalog.ACHIEVEMENTS:
		if entry.id == id:
			_toast(tr("U_UNLOCK")+" · "+tr(entry.name))
			break
	platform.track("achievement_unlock",{"achievement":id})

func _problem(reason: String) -> void:
	_toast("U_"+reason)

func _position_notice() -> void:
	if not notice: return
	notice.size = Vector2(minf(size.x-32,425),0)
	notice.position = Vector2((size.x-notice.size.x)/2.0,74.0)

func _toast(key: String) -> void:
	if not notice: return
	notice.text = key
	notice.modulate.a = 1.0
	notice.show()
	_position_notice()
	if toast_animation: toast_animation.kill()
	toast_animation = create_tween()
	toast_animation.tween_interval(1.45)
	if not game.save.settings.reducedMotion: toast_animation.tween_property(notice,"modulate:a",0,0.3)
	toast_animation.tween_callback(notice.hide)

func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo: return
	if event.keycode == KEY_ESCAPE: _back()
	elif event.keycode == KEY_F11: game.act("setting","fullscreen",int(not game.save.settings.fullscreen))
	elif dialogs.visible:
		if event.keycode == KEY_SPACE: dialogs.hit()
	elif event.keycode == KEY_SPACE and dashboard.visible: game.tap()
	elif SHORTCUTS.has(event.keycode): navigate(SHORTCUTS[event.keycode])
	else: return
	get_viewport().set_input_as_handled()

func _back() -> void:
	if dialogs.visible: dialogs.back()
	elif tab != "play": navigate("play")
	elif OS.has_feature("android"):
		game.suspend()
		get_tree().quit()

func _notification(what: int) -> void:
	if not ready_to_play: return
	match what:
		NOTIFICATION_APPLICATION_PAUSED,NOTIFICATION_WM_CLOSE_REQUEST:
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
			Engine.max_fps = 15
			if not game.paused: game.persist()
		NOTIFICATION_APPLICATION_FOCUS_IN: Engine.max_fps = game.save.settings.fps

func _exit_tree() -> void:
	if ready_to_play and not game.paused: game.suspend()
