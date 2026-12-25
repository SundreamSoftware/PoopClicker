@abstract
class_name PanelPage extends VBoxContainer
## A fixed control strip over one scroll surface. Binding updates never steal focus.

const BOOSTS := ["instant_pps", "golden_spawn", "event_retry"]

signal navigate(tab: String)

var game: GameSession
var tab: String
var bar := VBoxContainer.new()
var scroller := ScrollContainer.new()
var body := VBoxContainer.new()
var _reward_buttons: Dictionary[String, Button] = {}
var entries: Dictionary[String, PanelEntry] = {}
var save: Dictionary:
	get: return game.save
var data: Dictionary:
	get: return game.catalog
var eco: Economy:
	get: return game.economy


func setup(session: GameSession, route: String) -> void:
	game = session
	tab = route
	size_flags_vertical = SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 10)
	bar.add_theme_constant_override("separation", 7)
	add_child(bar)
	scroller.size_flags_vertical = SIZE_EXPAND_FILL
	scroller.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroller.follow_focus = true
	scroller.scroll_deadzone = 8
	add_child(scroller)
	body.size_flags_horizontal = SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 8)
	scroller.add_child(body)
	build()
	refresh()


@abstract func build() -> void
@abstract func refresh() -> void


func clear(keep_position: bool = false) -> void:
	_reward_buttons.clear()
	entries.clear()
	for container: Control in [bar, body]:
		for child: Node in container.get_children():
			container.remove_child(child)
			child.queue_free()
	if not keep_position:
		scroller.scroll_vertical = 0


# Wait for container layout before scrolling. A second input can switch pages.
func reveal_after_layout(item: Control) -> void:
	await get_tree().process_frame
	if is_instance_valid(item):
		reveal(item)


func reveal(item: Control) -> void:
	if is_inside_tree() and is_instance_valid(item) and scroller.is_ancestor_of(item):
		scroller.ensure_control_visible(item)


func switch_to(route: String) -> void:
	navigate.emit(route)


func entry(key: String, title: String, description: String = "", icon: String = "") -> PanelEntry:
	var art: Texture2D = GameCatalog.texture(icon) if icon else null
	var row := PanelEntry.new(title, description, art)
	body.add_child(row)
	entries[key] = row
	return row


func text_line(parent: Control, value: String, size_px: int = 15, color: Color = PanelEntry.INK) -> Label:
	var label := Label.new()
	label.text = value
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = SIZE_EXPAND_FILL
	label.add_theme_font_size_override("font_size", size_px)
	label.add_theme_color_override("font_color", color)
	parent.add_child(label)
	return label


func state_card(icon: Texture2D, title: String, hint: String) -> void:
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", GameStyle.box(Color("#122f44"), 18, 18, Color("#285064")))
	body.add_child(card)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 10)
	card.add_child(stack)
	var picture := GameStyle.picture(stack)
	picture.texture = icon
	picture.custom_minimum_size = Vector2(80,80)
	picture.size_flags_horizontal = SIZE_SHRINK_CENTER
	text_line(stack, title, 19, GameStyle.HONEY).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	text_line(stack, hint, 15, GameStyle.INK).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


func ad_item(parent: Control, placement: String) -> Button:
	var claim := button(parent, "", dispatch.bind(placement), &"Accent")
	claim.name = "Reward_" + placement
	claim.add_theme_font_size_override("font_size", 13)
	_reward_buttons[placement] = claim
	_refresh_stock_button(placement, claim)
	return claim


func refresh_stock_ads() -> void:
	for placement: String in _reward_buttons:
		_refresh_stock_button(placement, _reward_buttons[placement])


func _refresh_stock_button(placement: String, claim: Button) -> void:
	var key := Journey.reward_key(placement)
	var remaining: int = Journey.LIMITS[key] - save.journey.limits.get(key, 0)
	var wait_ms := game.stock_ad_wait(placement)
	var ready := game.platform.rewards_available()
	claim.disabled = not ready or not game.can_reward(placement)
	var label := "▶  " + tr("V_get" if game.platform.premium() else "P_watch")
	if wait_ms > 0:
		label = _clock(wait_ms)
	elif not ready:
		label = tr("V_loading_ad" if game.platform.ads.rewarded.loading() else "V_no_ad")
	claim.text = tr("V_tomorrow") if remaining <= 0 else label + "   ·   " + tr("V_left") % remaining
	var offer := entries.get(Journey.REWARD_ITEMS[placement]) as PanelEntry
	claim.accessibility_name = offer.heading.text + " · " + claim.text if offer else claim.text


func section(key: String) -> Label:
	return text_line(body, tr("P_" + key), 17, PanelEntry.MINT)


func stock_section(kind: String) -> void:
	var key := Journey.stock_limit(kind)
	var line := HBoxContainer.new()
	line.name = "Stock_" + kind
	body.add_child(line)
	var title := tr("P_skip" if kind == "skip" else "P_double_" + kind)
	text_line(line, title, 17, PanelEntry.HONEY if kind == "production" else PanelEntry.MINT)
	var usage := tr("EX_used") % [save.journey.limits.get(key, 0), Journey.LIMITS[key]]
	var counter := text_line(line, usage, 13, PanelEntry.MUTED)
	counter.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	counter.vertical_alignment = VERTICAL_ALIGNMENT_CENTER


func go_back() -> void:
	match tab:
		"daily","achieve","flush": switch_to("rewards")
		"journey": switch_to("daily")
		"preferences","settings","stats": switch_to("more")
		"display","audio","privacy","save","about": switch_to("preferences")
		"inventory","packages": switch_to("store")
		_: switch_to("play")


func link_row(item: PanelEntry, callback: Callable) -> void:
	var open := item.button(callback, "›", &"")
	open.add_theme_font_size_override("font_size", 22)
	open.accessibility_name = item.heading.text
	open.custom_minimum_size.x = 44
	# Let the Button own press/cancel semantics during a scroll gesture.
	item.mouse_filter = MOUSE_FILTER_IGNORE
	var hit := button(item, "", callback)
	hit.flat = true
	hit.accessibility_name = item.heading.text
	hit.focus_mode = FOCUS_NONE
	hit.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	hit.add_theme_stylebox_override("hover", StyleBoxEmpty.new())
	hit.add_theme_stylebox_override("pressed", StyleBoxEmpty.new())


func store_offers() -> Array[Dictionary]:
	var offers := game.platform.products(game.now)
	for i: int in offers.size():
		if offers[i].id == "starter_pack":
			offers.push_front(offers.pop_at(i))
			break
	return offers


func boost_tabs(section_id: String) -> void:
	headline("boosts")
	var chests := section_id in ["chests", "chest_store"]
	var bag := section_id in ["inventory", "chests"]
	var rail := PanelContainer.new()
	rail.add_theme_stylebox_override("panel", GameStyle.box(Color("#071723"), 16, 4))
	bar.add_child(rail)
	var top := HBoxContainer.new()
	rail.add_child(top)
	_boost_tab(top, "V_boosts", "store", not chests, false)
	_boost_tab(top, "V_chests", "chest_store", chests, false)
	var parts := HBoxContainer.new()
	parts.add_theme_constant_override("separation", 3)
	bar.add_child(parts)
	_boost_tab(parts, "P_shop", "chest_store" if chests else "store", not bag, true)
	_boost_tab(parts, "P_inventory", "chests" if chests else "inventory", bag, true)


func _boost_tab(parent: HBoxContainer, title: String, route: String, selected: bool, secondary: bool) -> void:
	var btn := button(parent, tr(title), switch_to.bind(route))
	btn.name = "Tab_" + route
	btn.size_flags_horizontal = SIZE_EXPAND_FILL
	btn.add_theme_font_size_override("font_size", 14)
	var ink := Color("#afc3d6")
	var style := GameStyle.box(Color.TRANSPARENT, 0 if secondary else 12, 0)
	if secondary:
		style.border_width_bottom = 3 if selected else 1
		style.border_color = Color("#ffda70") if selected else Color("#2d4758")
		style.content_margin_top = 3
		if selected: ink = style.border_color
	elif selected:
		style.bg_color = Color("#75e2c4")
		ink = Color("#092030")
	for state: String in ["normal", "hover", "pressed", "hover_pressed"]:
		btn.add_theme_stylebox_override(state, style)
	for state: String in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		btn.add_theme_color_override(state, ink)


func headline(key: String) -> HBoxContainer:
	var line := HBoxContainer.new()
	bar.add_child(line)
	if tab != "play":
		var back := button(line, "←", go_back)
		back.name = "BackToPlay"
		back.tooltip_text = tr("P_back")
		back.accessibility_name = tr("P_back")
		back.custom_minimum_size = Vector2(44, 44)
	var heading := text_line(line, tr("P_" + key), 23)
	heading.size_flags_vertical = SIZE_SHRINK_CENTER
	return line


func button(parent: Control, caption: String, callback: Callable, variant: StringName = &"") -> Button:
	return GameStyle.button(parent, caption, callback, variant)


func segments(options: Array, current: String, selected: Callable, parent: Control = bar) -> void:
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 5)
	parent.add_child(line)
	for opt: String in options:
		var btn := button(line, tr("P_" + opt), selected.bind(opt), &"Accent" if current == opt else &"")
		btn.name = "Segment_" + opt
		btn.add_theme_font_size_override("font_size", 13 if options.size() >= 4 else 14)
		btn.size_flags_horizontal = SIZE_EXPAND_FILL


func dispatch(action: String, id: String = "", amount: int = 1) -> void:
	if game.act(action, id, amount) and is_inside_tree():
		refresh()


func toggle(key: String, value: bool, action: String) -> void:
	var row := entry(key, tr("P_" + key))
	if self is OptionsPage:
		var glyph: String = {"music":"music","sfx":"audio","haptics":"audio","notifications":"notifications","analytics":"stats","hideOffers":"privacy"}.get(key,"display")
		var art := GameStyle.picture(row.line)
		art.texture = MenuArt.icon(glyph)
		art.custom_minimum_size = Vector2(28,28)
		row.line.move_child(art,0)
	row.button(dispatch.bind(action, key, int(not value)), tr("P_on" if value else "P_off"), &"Accent" if value else &"")
	row.action.name = "Toggle_" + key


func find_name(items: Array, id: String) -> String:
	for item: Dictionary in items:
		if item.id == id:
			return tr(item.name)
	return id


func world_card(world: Dictionary) -> void:
	var row := entry(world.id, tr(world.name))
	var art: Control = preload("res://ui/room_decor.gd").preview(world.id, 49, int(save.roomVariants.get(world.id, 0)))
	row.line.add_child(art)
	row.line.move_child(art, 0)
	row.button(_visit.bind(world.id))


func _visit(id: String) -> void:
	if id == save.currentWorldId:
		switch_to("repairs" if save.has("era") else "rooms")
	else:
		dispatch("world", id)


func refresh_world(world: Dictionary) -> void:
	var row := entries[String(world.id)]
	var active: bool = world.id == save.currentWorldId
	var unlocked: bool = world.id in save.unlockedWorlds
	row.heading.text = tr(game.progress.rooms.title_key(world.id))
	row.action.disabled = not unlocked
	row.action.mouse_default_cursor_shape = CURSOR_POINTING_HAND if unlocked else CURSOR_ARROW
	row.action.text = tr("MAP_focus" if active else ("P_enter" if unlocked else "P_locked"))
	if save.has("era") and unlocked: row.action.text = tr("P_open")
	row.action.theme_type_variation = &"Accent" if active else &"Primary"
	row.describe(tr("P_perk_equipped") if active else "")
	if unlocked:
		if save.has("era"):
			row.highlight(tr("MAP_repairs") % game.progress.rooms.objective_count(world.id), PanelEntry.MINT)
		else:
			row.highlight(tr("P_world_bonus") % percent(world.productionBonus) if world.productionBonus else "", PanelEntry.MINT)
	else:
		row.highlight(tr("MAP_after") % [game.progress.rooms.flush_count(), world.unlockFlushCount])


func percent(ratio: float) -> String:
	return number(snappedf(ratio * 100.0, 0.01)) + "%"


func number(value: float) -> String:
	if absf(value) >= 1e6:
		return Big.of(value).fmt()
	var s := String.num(value, 3).trim_suffix(".0")
	return s.replace(".", ",") if TranslationServer.get_locale().begins_with("pl") else s


func level_effect(item: Dictionary) -> String:
	var raw := number(item.effectValue)
	var pct := percent(absf(item.effectValue))
	return tr("P_eff_" + item.effectType).format({"n": raw, "p": pct})


func royal_entry(item: Dictionary) -> void:
	var icon_key: String = {"pressure":"fp", "plumbing":"settings", "combo":"music", "idle":"display", "luck":"achieve"}.get(item.category,"achieve")
	var image := GameCatalog.texture("P1_ui/currency/icon_flush_power.svg") if icon_key == "fp" else MenuArt.icon(icon_key)
	var row := PanelEntry.new(tr(item.name),level_effect(item),image)
	body.add_child(row)
	entries[item.id] = row
	row.button(dispatch.bind("buy", item.id))


func refresh_royal(node: Dictionary) -> void:
	var row := entries[String(node.id)]
	var level := eco.level(node.id)
	var price := roundi(eco.cost(node.id).num())
	var reason := eco.lock_reason(node.id)
	var info := "%d GTP"%price
	match reason:
		"requires":
			var missing := PackedStringArray()
			for id: String in node.requires:
				if eco.level(id) <= 0:
					missing.append(find_name(data.ROYAL_FLUSH_NODES, id))
			info += " · " + tr("P_need") % ", ".join(missing)
		"flush_locked": info += " · " + tr("P_flush_req") % node.unlockFlushCount
		"maxed": info = tr("P_complete")
	row.heading.text = "%s  %d/%d" % [tr(node.name), level, node.maxLevel]
	row.highlight(info)
	row.action.text = tr("P_max") if level >= node.maxLevel else "%d GTP" % price
	row.action.disabled = not eco.unlocked(node.id) or level >= node.maxLevel or save.gtp < price


# Observe the mouse stream before cards and buttons can consume it. Touch
# devices also emit this stream through Godot's mouse emulation.
var _tracking := false
var _dragging := false
var _origin_y := 0.0
var _offset := 0


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or not event is InputEventMouse:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_tracking = false
		if _dragging:
			body.propagate_notification(NOTIFICATION_SCROLL_END)
			_dragging = false
		if not event.pressed or not scroller.get_global_rect().has_point(event.position):
			return
		_tracking = scroller.get_v_scroll_bar().max_value > scroller.size.y
		_origin_y = event.position.y
		_offset = scroller.scroll_vertical
	elif _tracking and event is InputEventMouseMotion:
		var delta: float = _origin_y - event.position.y
		if not _dragging:
			# A touch press has no prior hover. Let the GUI resolve its target first.
			var hovered := get_viewport().gui_get_hovered_control()
			if hovered and hovered != scroller and not scroller.is_ancestor_of(hovered):
				_tracking = false
				return
			if hovered is ScrollBar or hovered is Slider or hovered is LineEdit or hovered is TextEdit:
				_tracking = false
				return
			if absf(delta) < scroller.scroll_deadzone:
				return
			_dragging = true
			body.propagate_notification(NOTIFICATION_SCROLL_BEGIN)
		scroller.scroll_vertical = _offset + roundi(delta)
		get_viewport().set_input_as_handled()


func _clock(milliseconds: int) -> String:
	var seconds := maxi(0, ceili(milliseconds / 1000.0))
	return "%d:%02d" % [floori(seconds / 60.0), seconds % 60]


func add_reward_offers() -> void:
	if game.platform.premium():
		if tab != "boosts" or not save.activeBoosts.is_empty():
			section("boosts")
		for placement: String in BOOSTS:
			var name_key := tr("P_" + placement)
			var info := tr("P_info_" + placement)
			match placement:
				"instant_pps": info = info % game.platform.policy.instant_seconds
				"golden_spawn": info = info % [data.GOLDEN_SHOWER.totalSpawns, data.GOLDEN_SHOWER.durationMs / 1000.0]
			var row := entry(placement, name_key, info)
			row.button(dispatch.bind("boost", placement))


func refresh_reward_offers() -> void:
	for placement: String in BOOSTS:
		if not entries.has(placement):
			continue
		var btn := entries[placement].action
		var delay := game.platform.cooldown(placement, game.now)
		btn.text = tr("P_use" if game.platform.premium() else "P_watch")
		entries[placement].highlight(tr("P_available_in") % _clock(delay) if delay > 0 else "")
		btn.disabled = not game.platform.can_apply(placement, game.now)
