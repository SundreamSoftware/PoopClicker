class_name EraPage
extends PanelPage
## Album pages are permanent. Only seats in the active chapter can be equipped.
var _stamp := 0
var _chapter := 0


func build() -> void:
	if not _chapter: _chapter = EraRules.chapter(save)
	var top := headline("worlds")
	var repairs := button(top, tr("P_repairs"), switch_to.bind("repairs"))
	repairs.add_theme_font_size_override("font_size", 13)
	var chapters: Array[String] = []
	for index: int in EraRules.END.size():
		chapters.append("era_r%d" % (index + 1))
	segments(chapters, "era_r%d" % _chapter, _show_chapter)
	# Keep all five translated labels and their touch targets on the 360 px layout.
	var tabs := bar.get_child(-1) as HBoxContainer
	tabs.add_theme_constant_override("separation", 3)
	for tab_button: Button in tabs.get_children():
		tab_button.text = tab_button.text.replace(" · ", "\n")
		for state: String in ["normal", "hover", "pressed", "disabled", "focus"]:
			var style := tab_button.get_theme_stylebox(state).duplicate() as StyleBox
			style.content_margin_left = 2
			style.content_margin_right = 2
			tab_button.add_theme_stylebox_override(state, style)
	var available := 0
	var seen := 0
	for room: Dictionary in EraRules.ROUTE.data:
		if room.chapter != _chapter: continue
		available += 1
		if int(room.id) in save.era.discovered: seen += 1
	var counter := text_line(bar, tr("ERA_album") % [seen,available,save.era.discovered.size(),EraRules.ROUTE.data.size()], 14, PanelEntry.MINT)
	counter.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	for room: Dictionary in EraRules.ROUTE.data:
		if room.chapter != _chapter: continue
		var id := int(room.id)
		var known: bool = id in save.era.discovered
		var here: bool = id == save.era.current
		var usable: bool = id in save.era.rooms
		var gate := EraRules.GATES.find(int(room.flush))
		if room.flush == 0 or gate >= 0:
			text_line(body, tr(EraRules.epoch_key(_chapter, gate + 1)), 17, PanelEntry.HONEY)
		var art := EraArt.texture(id)
		var item := PanelEntry.new(tr("ERA_ROOM_%02d" % id), "", art)
		body.add_child(item)
		item.name = "Seat%d" % id
		entries[str(id)] = item
		var image := item.line.get_child(0) as TextureRect
		image.custom_minimum_size = Vector2(62,62)
		if not known: image.modulate = Color(.39,.46,.54)
		var threshold := "R%02d  ·  F%d" % [_chapter, int(room.flush)]
		if here:
			item.highlight(tr("P_equipped"), PanelEntry.MINT)
			item.button(switch_to.bind("play"), tr("U_play"), &"Accent")
			reveal_after_layout(item)
		elif usable:
			item.highlight(threshold, PanelEntry.MUTED)
			item.button(dispatch.bind("toilet", str(id)), tr("P_enter"))
		elif known and _chapter < EraRules.chapter(save):
			item.highlight(tr("ERA_archived"), PanelEntry.MINT)
		else:
			item.highlight(tr("ERA_locked") % threshold, PanelEntry.MUTED)
	if _chapter == EraRules.chapter(save) and EraRules.at_chapter_end(save) and not EraRules.has_next_chapter(save):
		text_line(body,tr("ERA_wait"),14,PanelEntry.MUTED)
	_stamp = hash([save.era.current, save.era.rooms])


func _show_chapter(key: String) -> void:
	_chapter = key.trim_prefix("era_r").to_int()
	clear()
	build()


func refresh() -> void:
	if _stamp != hash([save.era.current, save.era.rooms]):
		clear(true)
		build()
