class_name Dashboard
extends VBoxContainer

signal navigate(tab: String)
signal breakdown

var game: GameSession
var field := PlayField.new()
var goal: Button
var goal_progress := ProgressBar.new()
var streak: Button
var boost: Button
var prestige: Button
var progress := ProgressBar.new()
var goal_route := "daily"
var pp: Label
var pps: Label
var gtp: Label
var fp: Label
var mult: Button
var brand: Label
var wallet := HFlowContainer.new()
var header_width := 340.0:
	set(value):
		header_width = value
		wallet.queue_sort()
var values := HBoxContainer.new()
var reserves := BoxContainer.new()
var paper: TextureRect
var power: TextureRect
var number_tween: Tween
var wide: bool = false

func setup(session: GameSession) -> void:
	game = session
	GameStyle.expand(self)
	add_child(field)
	field.setup(game)
	var goals := HBoxContainer.new()
	add_child(goals)
	goal = GameStyle.button(goals,"",_go_to_goal)
	goal.size_flags_horizontal = SIZE_EXPAND_FILL
	goal.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	goal.add_theme_font_size_override("font_size",15)
	goal.add_child(goal_progress)
	goal_progress.mouse_filter = MOUSE_FILTER_IGNORE
	goal_progress.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	goal_progress.offset_left = 10
	goal_progress.offset_right = -10
	goal_progress.offset_top = -5
	goal_progress.offset_bottom = -2
	goal_progress.show_percentage = false
	goal_progress.max_value = 1.0
	goal_progress.step = 0.001
	streak = GameStyle.button(goals,"U_STREAK",_claim_streak,&"Accent")
	streak.add_theme_font_size_override("font_size",14)
	var line := HBoxContainer.new()
	add_child(line)
	for route: String in ["quick","boosts","flush"]:
		var btn := GameStyle.button(line,"U_"+route,navigate.emit.bind(route))
		btn.size_flags_horizontal = SIZE_EXPAND_FILL
		btn.add_theme_font_size_override("font_size",15)
		if route == "boosts": boost = btn
		if route == "flush": prestige = btn
	progress.show_percentage = false
	progress.step = 0.01
	progress.custom_minimum_size.y = 7
	add_child(progress)
	game.tapped.connect(_animate_total)

func header(parent: VBoxContainer) -> void:
	var line := HBoxContainer.new()
	parent.add_child(line)
	brand = GameStyle.label(line,22,GameStyle.HONEY)
	brand.text = "Poop Clicker"
	brand.custom_minimum_size.x = 158
	# Flow whole currency groups so scientific notation can wrap onto two
	# rows without pushing the multiplier, the sidebar or the tabs offscreen.
	line.add_child(wallet)
	wallet.size_flags_horizontal = SIZE_EXPAND_FILL
	wallet.add_theme_constant_override("h_separation",8)
	wallet.add_theme_constant_override("v_separation",2)
	wallet.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	wallet.tooltip_text = "U_PARTS"
	wallet.gui_input.connect(_wallet_input)
	wallet.add_child(values)
	values.size_flags_horizontal = SIZE_EXPAND_FILL
	values.add_theme_constant_override("separation",4)
	var coin := GameStyle.picture(values,"P1_ui/currency/icon_pp.svg")
	coin.custom_minimum_size.x = 32
	var totals := VBoxContainer.new()
	totals.add_theme_constant_override("separation",0)
	totals.size_flags_horizontal = SIZE_EXPAND_FILL
	values.add_child(totals)
	pp = GameStyle.label(totals,23)
	pps = GameStyle.label(totals,14,GameStyle.MINT)
	wallet.add_child(reserves)
	reserves.size_flags_horizontal = SIZE_EXPAND_FILL
	var gold := HBoxContainer.new()
	gold.add_theme_constant_override("separation",4)
	gold.size_flags_horizontal = SIZE_EXPAND_FILL
	reserves.add_child(gold)
	paper = GameStyle.picture(gold,"P4_misc/golden_toilet_paper.png")
	gtp = GameStyle.label(gold,16,GameStyle.HONEY)
	gtp.size_flags_horizontal = SIZE_EXPAND_FILL
	var flush := HBoxContainer.new()
	flush.add_theme_constant_override("separation",4)
	flush.size_flags_horizontal = SIZE_EXPAND_FILL
	reserves.add_child(flush)
	power = GameStyle.picture(flush,"P1_ui/currency/icon_flush_power.svg")
	fp = GameStyle.label(flush,16)
	fp.size_flags_horizontal = SIZE_EXPAND_FILL
	mult = GameStyle.button(line,"",breakdown.emit)
	mult.custom_minimum_size = Vector2(44,44)
	mult.add_theme_font_size_override("font_size",14)
	mult.tooltip_text = "U_PARTS"
	wallet.pre_sort_children.connect(_fit_wallet)

func _wallet_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		wallet.accept_event()
		breakdown.emit()

func _fit_wallet() -> void:
	# Measure against the available width, not a row already widened by its
	# content. This lets a long number shrink again after rotating the screen.
	var room := header_width - 8 - mult.get_combined_minimum_size().x
	var compact := room < 420
	var size_px := 23
	if compact and pp.text.length() >= 11:
		var width := pp.get_theme_font("font").get_string_size(pp.text,HORIZONTAL_ALIGNMENT_LEFT,-1,23).x
		size_px = clampi(floori(23.0 * (room - 40) / width),15,23)
	if pp.get_theme_font_size("font_size") != size_px:
		pp.add_theme_font_size_override("font_size",size_px)
	var icon_width := 23 if compact else 30
	if paper.custom_minimum_size.x != icon_width:
		paper.custom_minimum_size.x = icon_width
		power.custom_minimum_size.x = 23 if compact else 26
	# Keep a single row while the two smaller balances fit beside PP.
	# Otherwise the flow places them side by side below PP.
	var gold_width := gtp.get_combined_minimum_size().x + icon_width + 4
	var power_width := fp.get_combined_minimum_size().x + icon_width + 4
	var together := values.get_combined_minimum_size().x + maxf(gold_width,power_width) + 8
	var stack := compact and (together <= room or gold_width + power_width + 8 > room)
	if reserves.vertical != stack:
		reserves.vertical = stack
		reserves.add_theme_constant_override("separation",0 if stack else 8)

func _animate_total(_result: Dictionary) -> void:
	if game.save.settings.reducedMotion: return
	if number_tween: number_tween.kill()
	pp.modulate = GameStyle.HONEY
	number_tween = create_tween()
	number_tween.tween_property(pp,"modulate",Color.WHITE,0.28)

func _go_to_goal() -> void:
	navigate.emit(goal_route)

func _claim_streak() -> void:
	game.act("streak")

func refresh(detail: bool) -> void:
	var save := game.save
	brand.visible = wide
	pp.text = Big.of(save.currentPP).fmt() + " PP"
	pps.text = game.production.pps.fmt() + " /s"
	gtp.text = Big.of(save.gtp).fmt() + " GTP"
	fp.text = Big.of(save.flushPower).fmt() + " FP"
	mult.text = "×" + Big.of(game.production.globalMultiplier).fmt()
	if not visible: return
	field.refresh()
	if not detail: return
	var ratio: float = minf(1,Big.of(save.runPPEarned).div(game.catalog.ECONOMY.firstFlushRequirement).num())
	progress.value = ratio*100.0
	prestige.text = tr("U_flush") + " %d%%" % floori(progress.value)
	prestige.theme_type_variation = &"Primary" if ratio >= 1.0 else &""
	boost.text = tr("U_boosts") + (" · %d" % save.activeBoosts.size() if save.activeBoosts else "")
	var list := game.progress.next_goals(game.now)
	if not list.is_empty():
		var entry: Dictionary = list.front()
		goal.text = entry.title + ("    " if wide else "  ·  ") + entry.subtitle
		goal.tooltip_text = goal.text
		goal_progress.value = entry.progress
		goal_route = {"upgrade":"shop","world":"collection","milestone":"shop","flush":"flush"}.get(entry.kind,"daily")
	else:
		goal_progress.value = 0
		goal.text = tr("U_daily")
		goal_route = "daily"
	streak.visible = game.progress.streak_day(game.now) > 0
