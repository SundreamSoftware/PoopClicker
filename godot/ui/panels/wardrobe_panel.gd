extends RefCounted
## Changes stay in the fitting room until the player applies the entire look.
## The collection's perk-bearing equipment is independent of these six slots.

const PAGE_SIZE := 9
const TABS := ["skins", "outfits", "accessories"]
const SLOTS := ["eyes", "neck", "pin", "treat"]
const RARITIES := ["", "common", "rare", "epic", "legendary", "mythic"]
const COLORS := {
	"common": GameStyle.MUTED, "rare": Color("#75ccff"), "epic": Color("#d7a1ff"),
	"legendary": GameStyle.HONEY, "mythic": Color("#ff97b2"),
}

var _page: PanelPage
var _items := WardrobeCatalog.items()
var _look: Array
var _saved: Array
var _slot := 0
var _offset := 0
var _controls := VBoxContainer.new()
var _frame := Control.new()
var _filter := OptionButton.new()
var _tabs: Array[Button] = []
var _slots := HBoxContainer.new()
var _grid := GridContainer.new()
var _portrait := CostumePortrait.new()
var _status: Label
var _title: Label
var _detail: Label
var _wear: Button
var _revert: Button
var _clear: Button
var _prev: Button
var _next: Button
var _range: Label
var _empty: Button
var _hint: Label
var _tiles: Dictionary[String, Button] = {}
var _badges: Dictionary[String, Label] = {}


func _init(page: PanelPage) -> void:
	_page = page
	_saved = page.save.wardrobe.duplicate()
	_look = _saved.duplicate()


func build() -> void:
	var header := _page.headline("wardrobe")
	_clear = _page.button(header, tr("W_clear"), _remove)
	_clear.name = "ClearLook"
	_clear.add_theme_font_size_override("font_size", 14)
	_clear.tooltip_text = tr("W_clear_hint")
	_page.bar.add_child(_controls)
	_preview_card()
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 4)
	_controls.add_child(tabs)
	for index: int in TABS.size():
		var tab := _page.button(tabs, tr("P_" + TABS[index]), _switch.bind(index))
		tab.name = "Wardrobe_" + TABS[index]
		tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tab.add_theme_font_size_override("font_size", 14)
		_tabs.append(tab)
	_controls.add_child(_slots)
	_slots.add_theme_constant_override("separation", 4)
	for index: int in SLOTS.size():
		var btn := _page.button(_slots, "", _switch.bind(index + 2))
		btn.name = "WardrobeSlot%d" % (index + 2)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.add_theme_font_size_override("font_size", 13)
	_pager()
	_grid.columns = 3
	_grid.add_theme_constant_override("h_separation", 6)
	_grid.add_theme_constant_override("v_separation", 6)
	_page.body.add_child(_grid)
	_empty = _page.button(_page.body, tr("W_no_match"), _filter_by.bind(0))
	_empty.name = "WardrobeShowAll"
	_hint = _page.text_line(_page.body, "", 14, GameStyle.MUTED)
	_page.resized.connect(_fit_header)
	_fit_header()
	_show_look()
	_switch(0)


func _fit_header() -> void:
	var tight := _page.size.y < 480
	_controls.add_theme_constant_override("separation", 4 if tight else 7)
	_frame.custom_minimum_size = Vector2.ONE * (94 if tight else 118)


func _preview_card() -> void:
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", GameStyle.box(GameStyle.RAIL, 16, 5, GameStyle.LINE))
	_controls.add_child(card)
	var row := HBoxContainer.new()
	card.add_child(row)
	# Keep the scaled portrait out of the container's layout calculations.
	_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(_frame)
	_frame.add_child(_portrait)
	GameStyle.full(_portrait)
	var labels := VBoxContainer.new()
	labels.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	labels.add_theme_constant_override("separation", 1)
	row.add_child(labels)
	var info := HBoxContainer.new()
	labels.add_child(info)
	_status = GameStyle.label(info, 13)
	_status.name = "LookStatus"
	_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_detail = GameStyle.label(info, 13, GameStyle.MUTED)
	_title = _page.text_line(labels, "", 16)
	_title.name = "LookTitle"
	_title.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 5)
	labels.add_child(actions)
	_wear = _page.button(actions, tr("P_wear"), _apply, &"Accent")
	_wear.name = "WearLook"
	_revert = _page.button(actions, tr("W_revert"), _revert_look)
	_revert.name = "RevertLook"
	for btn: Button in [_wear, _revert]:
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.add_theme_font_size_override("font_size", 14)


func _pager() -> void:
	var row := HBoxContainer.new()
	_controls.add_child(row)
	_filter.name = "WardrobeFilter"
	_filter.accessibility_name = tr("W_rarity")
	_filter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_filter.fit_to_longest_item = false
	_filter.custom_minimum_size.y = 44
	_filter.add_theme_font_size_override("font_size", 14)
	_filter.get_popup().add_theme_constant_override("v_separation", 20)
	for rarity: String in RARITIES:
		_filter.add_item(tr("P_rarity_" + rarity) if rarity else tr("P_cat_all"))
	_filter.item_selected.connect(_filter_by)
	row.add_child(_filter)
	_prev = _page.button(row, "‹", _turn.bind(-1))
	_prev.name = "WardrobePrev"
	_prev.accessibility_name = tr("W_prev")
	_range = GameStyle.label(row, 14, GameStyle.MUTED, true)
	_range.custom_minimum_size.x = 78
	_next = _page.button(row, "›", _turn.bind(1))
	_next.name = "WardrobeNext"
	_next.accessibility_name = tr("W_next")
	for btn: Button in [_prev, _next]:
		btn.custom_minimum_size.x = 44
		btn.add_theme_font_size_override("font_size", 22)


func _switch(slot: int) -> void:
	_slot = slot
	for i: int in _tabs.size():
		_tabs[i].theme_type_variation = &"Accent" if i == mini(2, slot) else &""
	_slots.visible = slot >= 2
	_hint.text = tr(["W_hint_skin", "W_hint_costume", "W_hint_extra"][mini(2, slot)])
	_filter_by(0)


func _filter_by(index: int) -> void:
	_filter.select(index)
	if index == 0:
		_filter.text = tr("W_rarity")
	_offset = 0
	_populate()


func _turn(direction: int) -> void:
	_offset += direction * PAGE_SIZE
	_populate()


func _populate() -> void:
	_tiles.clear()
	_badges.clear()
	for child: Node in _grid.get_children():
		_grid.remove_child(child)
		child.queue_free()
	_page.scroller.scroll_vertical = 0
	var matching: Array[String] = []
	var rarity: String = RARITIES[_filter.selected]
	for id: String in _items:
		var item: Dictionary = _items[id]
		if item.slot == _slot and (rarity.is_empty() or item.rarity == rarity):
			matching.append(id)
	matching.sort()
	var last := mini(matching.size(), _offset + PAGE_SIZE)
	for i: int in range(_offset, last):
		_add_tile(matching[i])
	_empty.visible = matching.is_empty()
	_grid.visible = not matching.is_empty()
	_prev.disabled = _offset == 0
	_next.disabled = last == matching.size()
	_range.text = "0" if matching.is_empty() else "%d–%d / %d" % [_offset + 1, last, matching.size()]
	_update_selection()


func _add_tile(id: String) -> void:
	var item: Dictionary = _items[id]
	var tile := _page.button(_grid, "", _try_on.bind(id))
	tile.name = "Wardrobe_" + id
	tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tile.custom_minimum_size.y = 116
	var labels := VBoxContainer.new()
	labels.mouse_filter = Control.MOUSE_FILTER_IGNORE
	labels.add_theme_constant_override("separation", 1)
	tile.add_child(labels)
	GameStyle.full(labels)
	labels.offset_left = 4
	labels.offset_right = -4
	labels.offset_top = 5
	labels.offset_bottom = -5
	var art := GameStyle.picture(labels)
	art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	art.texture = WardrobeCatalog.texture(item.get("icon", id))
	art.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var title := _page.text_line(labels, tr(item.name), 13)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.max_lines_visible = 2
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_badges[id] = GameStyle.label(labels, 12, COLORS[item.rarity], true)
	tile.tooltip_text = title.text + " · " + tr("P_rarity_" + item.rarity)
	_tiles[id] = tile


func _show_look() -> void:
	if _look[0]:
		_portrait.dress_look(_look)
	else:
		var state := _page.save
		_portrait.dress(state.equippedSkinId, false, state.equippedCostumeId, state.equippedAccessoryId)
		_portrait.face.texture = GameCatalog.texture("P4_expressions/expr_01.png")


func _update_selection() -> void:
	var pending := _look != _saved
	var id: String = _look[_slot]
	_wear.disabled = not pending or not WardrobeCatalog.can_equip(_look)
	_wear.text = tr("P_locked" if pending and _wear.disabled else "P_wear")
	_revert.disabled = not pending
	_clear.disabled = not _saved[0]
	_status.text = tr("W_preview" if pending else "W_active")
	_status.add_theme_color_override("font_color", GameStyle.HONEY if pending else GameStyle.MINT)
	_title.text = tr(_items[id].name) if id else tr("W_empty" if _slot else "W_classic")
	_detail.text = tr("W_preview_only" if pending and _wear.disabled else "P_perk_cosmetic")
	for i: int in SLOTS.size():
		var btn := _slots.get_child(i) as Button
		var extra: String = _look[i + 2]
		btn.text = tr("W_" + SLOTS[i]) + (" •" if extra else "")
		btn.theme_type_variation = &"Primary" if i + 2 == _slot else &""
		btn.accessibility_name = tr("W_" + SLOTS[i]) + " · " + (tr(_items[extra].name) if extra else tr("W_empty"))
		btn.tooltip_text = btn.accessibility_name
	for key: String in _tiles:
		var tile := _tiles[key]
		var worn: bool = key == _saved[_slot]
		var trying := key == id and not worn
		var border := GameStyle.MINT if worn else (GameStyle.HONEY if trying else GameStyle.LINE)
		var style := GameStyle.box(GameStyle.SKY if worn or trying else GameStyle.CARD, 12, 4, border)
		style.set_border_width_all(2 if worn or trying else 1)
		tile.add_theme_stylebox_override("normal", style)
		tile.add_theme_stylebox_override("hover", style)
		tile.accessibility_name = tile.tooltip_text
		var badge := _badges[key]
		if worn or trying:
			badge.text = tr("W_active" if worn else "W_preview")
			badge.add_theme_color_override("font_color", border)
			tile.accessibility_name += " · " + badge.text
		else:
			badge.text = tr("P_rarity_" + _items[key].rarity)
			badge.add_theme_color_override("font_color", COLORS[_items[key].rarity])


func _try_on(id: String) -> void:
	_look = WardrobeCatalog.select_item(_look, id)
	_show_look()
	_update_selection()


func _revert_look() -> void:
	_look = _saved.duplicate()
	_show_look()
	_update_selection()


func _apply() -> void:
	if _page.game.act("wardrobe", ",".join(_look)):
		refresh()


func _remove() -> void:
	if _page.game.act("wardrobe", ""):
		refresh()


func refresh() -> void:
	if _saved != _page.save.wardrobe:
		_saved = _page.save.wardrobe.duplicate()
		_revert_look()
