class_name OptionsPage extends PanelPage

const COUNTERS := [
	"tapCount", "sessionTapCount", "critCount", "highestCPS", "highestPPS",
	"runPPEarned", "lifetimePPEarned", "flushCount", "flushPower",
	"dailyChallengesCompletedTotal", "bathroomBreakClaimsTotal", "goldenPoopsCaught",
	"clogsCompleted", "clogsFailed", "eventsCompleted", "sessionsCount", "totalPlayTimeMs"
]
var signature := 0
var prompt := ""


func _stamp() -> int:
	# A live volume adjustment must keep the original slider and pointer capture.
	var settings: Dictionary = save.settings.duplicate()
	settings.erase("sfxVolume")
	settings.erase("musicVolume")
	if save.has("era"): settings.scientific = save.era.scientific
	return hash([settings, TranslationServer.get_locale(), UiScale.limit(get_window().size),
		game.platform.billing_available(), game.platform.auth.sign_in_available(),
		game.platform.cloud.available(), game.platform.has_privacy(),
		game.platform.has_notifications(), game.platform.has_analytics()])


func build() -> void:
	if tab == "stats":
		headline("stats")
		if save.has("era"):
			entry("totalFlushes", tr("ERA_total"))
		for stat: String in COUNTERS:
			entry(stat, tr("P_" + stat))
		section("events")
		for event: Dictionary in data.EVENTS:
			entry(event.id, tr(event.name))
		return
	signature = _stamp()
	if not prompt.is_empty():
		button(headline(prompt), tr("P_back"), _show.bind(""))
		if prompt == "licenses":
			var font := FileAccess.get_file_as_string("res://assets/fonts/OFL.txt")
			text_line(body, Engine.get_license_text() + "\n\n" + font, 14)
		else:
			text_line(body, tr("P_warn_" + prompt), 16, PanelEntry.HONEY)
			button(body, tr("P_confirm_" + prompt), _confirm, &"Danger")
			button(body, tr("P_cancel"), _show.bind(""))
		return
	var conf: Dictionary = save.settings
	if tab == "settings":
		headline("settings")
	else:
		var header := headline("settings")
		(header.get_child(1) as Label).text = tr("V_" + tab)
	if tab in ["settings", "display"]: _display(conf)
	if tab in ["settings", "audio"]: _audio(conf)
	if tab in ["settings", "privacy"]: _privacy(conf)
	if tab in ["settings", "save"]: _account()
	if tab in ["settings", "about"]:
		var version := str(ProjectSettings.get_setting("application/config/version"))
		var code := int(ProjectSettings.get_setting("application/config/build_code", 0))
		if code > 0:
			version += " (%d)" % code
		entry("version", ProjectSettings.get_setting("application/config/name"), tr("V_version") % version, "P4_skins/_thumbnails/basic_192.png")
		entry("studio", "SundreamSoftware", "Godot Engine")
		MenuArt.decorate(button(body, tr("P_licenses"), _show.bind("licenses")), "licenses")


func _display(conf: Dictionary) -> void:
	section("language")
	segments(["en", "pl"], conf.language, _language, body)
	if save.has("era"):
		section("notation")
		segments(["standard", "scientific"], "scientific" if save.era.scientific else "standard", _notation, body)
	section("display")
	var controls := HBoxContainer.new()
	body.add_child(controls)
	for fps: int in [30, 60]:
		var btn := button(controls, "%d FPS" % fps, dispatch.bind("setting", "fps", fps), &"Accent" if conf.fps == fps else &"")
		btn.name = "FPS%d" % fps
		btn.size_flags_horizontal = SIZE_EXPAND_FILL
	var pixels := get_window().size
	var scale_percent := roundi(UiScale.effective(pixels, conf.uiScale) * 100.0)
	var limit := roundi(UiScale.limit(pixels) * 100.0)
	var row := entry("scale", tr("P_scale") + " · %d%%" % scale_percent)
	if scale_percent >= limit and limit < 125:
		row.highlight(tr("P_scale_limit"))
	for step: int in [-5, 5]:
		var proposed := floori((scale_percent - 1) / 5.0) * 5 if step < 0 else mini(ceili((scale_percent + 1) / 5.0) * 5, limit)
		var btn := button(row.line, "−" if step < 0 else "+", dispatch.bind("setting", "uiScale", proposed))
		btn.name = "ScaleDown" if step < 0 else "ScaleUp"
		btn.custom_minimum_size.x = 46
		btn.disabled = proposed < 85 or proposed == scale_percent
	if not OS.has_feature("mobile"):
		toggle("fullscreen", conf.fullscreen, "setting")
	toggle("reducedMotion", conf.reducedMotion, "setting")


func _audio(conf: Dictionary) -> void:
	section("audio" if OS.has_feature("mobile") else "sound")
	if OS.has_feature("mobile"):
		toggle("haptics", conf.haptics, "setting")
	AudioControls.build(self)


func _privacy(conf: Dictionary) -> void:
	if game.platform.has_notifications():
		toggle("notifications", conf.notifications, "setting")
	toggle("hideOffers", conf.hideOffers, "setting")
	if game.platform.has_analytics():
		toggle("analytics", conf.analytics, "setting")
	if game.platform.policy.privacy_url.begins_with("https://"):
		MenuArt.decorate(button(body, tr("P_privacy_policy"), OS.shell_open.bind(game.platform.policy.privacy_url)), "privacy", 26)
	if game.platform.has_privacy():
		MenuArt.decorate(button(body, tr("P_privacy"), dispatch.bind("privacy")), "privacy", 26)


func _account() -> void:
	if game.platform.billing_available():
		MenuArt.decorate(button(body, tr("P_restore"), dispatch.bind("restore")), "shop", 26)
	section("save")
	if game.platform.auth.sign_in_available():
		MenuArt.decorate(button(body, tr("P_sign_in"), dispatch.bind("sign_in")), "play", 26)
	if game.platform.cloud.available():
		MenuArt.decorate(button(body, tr("P_cloud_upload"), _show.bind("cloud_upload")), "save", 26)
		MenuArt.decorate(button(body, tr("P_cloud_download"), dispatch.bind("cloud_download")), "save", 26)
	MenuArt.decorate(button(body, tr("P_export"), dispatch.bind("export")), "save", 26)
	if not game.platform.cloud.native: MenuArt.decorate(button(body, tr("P_import"), dispatch.bind("import")), "save", 26)
	MenuArt.decorate(button(body, tr("P_reset"), _show.bind("reset"), &"Danger"), "settings", 26)


func go_back() -> void:
	if prompt: _show("")
	else: super.go_back()


func _language(language: String) -> void:
	dispatch("language", language)


func _notation(mode: String) -> void:
	dispatch("setting", "scientific", int(mode == "scientific"))


func _show(mode: String) -> void:
	prompt = mode
	clear()
	build()


func _confirm() -> void:
	if game.modal_active or prompt not in ["reset", "cloud_upload"]:
		return
	var command := prompt
	_show("")
	dispatch(command)


func _rebuild() -> void:
	var focus := get_viewport().gui_get_focus_owner()
	var key: StringName = focus.name if focus and is_ancestor_of(focus) else &""
	var offset := scroller.scroll_vertical
	clear(true)
	build()
	if key != &"" and not game.modal_active:
		var target := find_child(key, true, false) as Control
		if target is Button and target.disabled and key in [&"ScaleUp", &"ScaleDown"]:
			target = find_child("ScaleDown" if key == &"ScaleUp" else "ScaleUp", true, false) as Control
		if target and target.is_visible_in_tree() and target.focus_mode != FOCUS_NONE:
			# Wrapped text changes height during the container's first sort.
			# Keep keyboard ownership immediately and reveal after layout settles.
			scroller.follow_focus = false
			target.grab_focus()
			scroller.follow_focus = true
			await get_tree().process_frame
			if is_instance_valid(target):
				_restore_scroll(target, offset)


func _restore_scroll(target: Control, offset: int) -> void:
	if is_inside_tree() and is_instance_valid(target) and target.has_focus() and scroller.is_ancestor_of(target):
		scroller.scroll_vertical = offset
		reveal(target)


func refresh() -> void:
	if tab != "stats":
		if _stamp() != signature:
			_rebuild()
		return
	if save.has("era"):
		entries.totalFlushes.highlight(str(save.era.total))
	for stat: String in COUNTERS:
		var value := Big.of(save[stat]).fmt()
		if stat == "totalPlayTimeMs":
			var seconds := floori(save.totalPlayTimeMs / 1000.0)
			value = "%d:%02d:%02d" % [floori(seconds / 3600.0), floori(seconds / 60.0) % 60, seconds % 60]
		entries[stat].highlight(value)
	for event: Dictionary in data.EVENTS:
		entries[String(event.id)].highlight(str(int(save.eventCompletions.get(event.id, 0))))
