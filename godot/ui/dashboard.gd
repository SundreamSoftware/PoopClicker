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
	var values := HBoxContainer.new()
	line.add_child(values)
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
	var paper := GameStyle.picture(values,"P4_misc/golden_toilet_paper.png")
	paper.custom_minimum_size.x = 30
	gtp = GameStyle.label(values,17,GameStyle.HONEY)
	gtp.size_flags_horizontal = SIZE_EXPAND_FILL
	var power := GameStyle.picture(values,"P1_ui/currency/icon_flush_power.svg")
	power.custom_minimum_size.x = 26
	fp = GameStyle.label(values,16)
	fp.size_flags_horizontal = SIZE_EXPAND_FILL
	mult = GameStyle.button(line,"",breakdown.emit)
	mult.add_theme_font_size_override("font_size",14)
	mult.tooltip_text = "U_PARTS"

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
	gtp.text = Big.of(save.gtp).fmt() + (" GTP" if wide else "")
	fp.text = Big.of(save.flushPower).fmt() + (" FP" if wide else "")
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
