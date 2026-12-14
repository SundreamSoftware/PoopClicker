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
	return hash([save.settings, game.platform.billing_available(), game.platform.auth.sign_in_available(), game.platform.cloud.available(), game.platform.has_privacy(), game.platform.has_notifications()])


func build() -> void:
	if tab == "stats":
		button(headline("stats"), tr("P_settings"), switch_to.bind("settings"))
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
	button(headline("settings"), tr("P_stats"), switch_to.bind("stats"))
	section("language")
	segments(["en", "pl"], conf.language, _language, body)
	section("display")
	var controls := HBoxContainer.new()
	body.add_child(controls)
	for fps: int in [30, 60]:
		var btn := button(controls, "%d FPS" % fps, dispatch.bind("setting", "fps", fps), &"Accent" if conf.fps == fps else &"")
		btn.size_flags_horizontal = SIZE_EXPAND_FILL
	var scale_percent := roundi(conf.uiScale * 100.0)
	var row := entry("scale", tr("P_scale") + " · %d%%" % scale_percent)
	for step: int in [-5, 5]:
		var btn := button(row.line, "−" if step < 0 else "+", dispatch.bind("setting", "uiScale", scale_percent + step))
		btn.custom_minimum_size.x = 46
		btn.disabled = scale_percent + step < 85 or scale_percent + step > 125
	if not OS.has_feature("mobile"):
		toggle("fullscreen", conf.fullscreen, "setting")
	toggle("reducedMotion", conf.reducedMotion, "setting")
	section("audio" if OS.has_feature("mobile") else "sound")
	if OS.has_feature("mobile"):
		toggle("haptics", conf.haptics, "setting")
	for key: String in ["sfx", "music"]:
		toggle(key, conf[key], "setting")
	if game.platform.has_notifications():
		toggle("notifications", conf.notifications, "setting")
	if game.platform.has_analytics():
		toggle("analytics", conf.analytics, "setting")
	if game.platform.has_privacy():
		button(body, tr("P_privacy"), dispatch.bind("privacy"))
	if game.platform.billing_available():
		button(body, tr("P_restore"), dispatch.bind("restore"))
	section("save")
	if game.platform.auth.sign_in_available():
		button(body, tr("P_sign_in"), dispatch.bind("sign_in"))
	if game.platform.cloud.available():
		button(body, tr("P_cloud_upload"), _show.bind("cloud_upload"))
		button(body, tr("P_cloud_download"), dispatch.bind("cloud_download"))
	button(body, tr("P_export"), dispatch.bind("export"))
	button(body, tr("P_import"), dispatch.bind("import"))
	button(body, tr("P_reset"), _show.bind("reset"), &"Danger")
	button(body, tr("P_licenses"), _show.bind("licenses"))


func _language(language: String) -> void:
	dispatch("language", language)


func _show(mode: String) -> void:
	prompt = mode
	clear()
	build()


func _confirm() -> void:
	var command := prompt
	_show("")
	dispatch(command)


func refresh() -> void:
	if tab == "settings":
		if _stamp() != signature:
			clear(true)
			build()
		return
	for stat: String in COUNTERS:
		var value := Big.of(save[stat]).fmt()
		if stat == "totalPlayTimeMs":
			var seconds := floori(save.totalPlayTimeMs / 1000.0)
			value = "%d:%02d:%02d" % [floori(seconds / 3600.0), floori(seconds / 60.0) % 60, seconds % 60]
		entries[stat].highlight(value)
	for event: Dictionary in data.EVENTS:
		entries[String(event.id)].highlight(str(int(save.eventCompletions.get(event.id, 0))))
