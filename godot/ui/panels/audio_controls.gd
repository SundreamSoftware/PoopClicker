class_name AudioControls extends HSlider
## Commit on release, avoiding a disk save for every mouse motion during a drag.
var _dragging := false
var _key: String
var _session: GameSession
var _label: Label
var _preview: Button

static func build(page: PanelPage) -> void:
	var settings: Dictionary = page.save.settings
	for key: String in ["sfx", "music"]:
		page.toggle(key, settings[key], "setting")
		var row := page.entries[key]
		row.action.name = "Audio" + key.capitalize()
		var slider := AudioControls.new()
		row.column.add_child(slider)
		slider._bind(page.game, key, row.heading)
		if key == "sfx":
			slider._preview = page.button(page.body, page.tr("P_audio_preview"), page.game.audio_preview.emit)
			slider._preview.name = "AudioPreview"
			slider._update_text()
	page.section("audio_track")
	var line := HBoxContainer.new()
	page.body.add_child(line)
	for i: int in GameAudio.TRACKS.size():
		if i == 2 and "aurora" not in page.save.vault.owned:
			continue
		var label := page.tr("P_audio_" + GameAudio.TRACKS[i])
		var btn := page.button(page.body if i == 2 else line, label, page.dispatch.bind("setting", "musicTrack", i),
			&"Accent" if i == settings.musicTrack else &"")
		btn.name = "AudioTrack%d" % i
		btn.add_theme_font_size_override("font_size", 14)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL

func _bind(session: GameSession, key: String, caption: Label) -> void:
	_session = session
	_label = caption
	_key = key + "Volume"
	name = "Audio" + key.capitalize() + "Volume"
	accessibility_name = tr("P_" + key + "_volume")
	custom_minimum_size.y = 44
	scrollable = false
	step = 1.0
	value = session.save.settings[_key]
	editable = session.save.settings[key]
	if not editable: focus_mode = FOCUS_NONE
	var fill := GameStyle.MINT if editable else GameStyle.MUTED
	add_theme_stylebox_override("slider", GameStyle.box(GameStyle.DARK, 4, 4))
	add_theme_stylebox_override("grabber_area", GameStyle.box(fill, 4, 4))
	add_theme_stylebox_override("grabber_area_highlight", GameStyle.box(fill.lightened(0.25), 4, 4))
	_update_text()
	drag_started.connect(func() -> void: _dragging = true)
	drag_ended.connect(_end_drag)
	value_changed.connect(_change)

func _update_text() -> void:
	var caption := tr("P_sfx" if _key == "sfxVolume" else "P_music")
	_label.text = "%s · %d%%" % [caption, int(value)]
	if _preview:
		_preview.disabled = not editable or value == 0
		_preview.focus_mode = FOCUS_NONE if _preview.disabled else FOCUS_ALL

func _change(_amount: float) -> void:
	_update_text()
	if not _dragging: _commit()

func _end_drag(changed: bool) -> void:
	_dragging = false
	if changed: _commit()

func _commit() -> void:
	if editable and _session.save.settings[_key] != int(value):
		_session.act("setting", _key, int(value))
