class_name Dashboard
extends VBoxContainer

signal navigate(tab: String)
signal breakdown
signal offer_selected(open_shop: bool)
var horizons := HBoxContainer.new()
var offer := HBoxContainer.new()
var offer_button: Button
var dismiss: Button
var offer_title: Label
var offer_note: Label

var game: GameSession
var field := PlayField.new()
var targets: Array[Button] = []
var goal: Button
var goal_progress := ProgressBar.new()
var streak: Button
var boost: Button
var prestige: Button
var progress := ProgressBar.new()
var goal_route := "rooms"
var rooms_button: Button
var pp: Label
var pps: Label
var gtp: Label
var fp: Label
var mult: Button
var brand: Label
var heading := PanelContainer.new()
var brand_group := HBoxContainer.new()
var splits: Array[ColorRect] = []
var coin: TextureRect
var shortcuts: Array[Button] = []
var shortcut_art: Array[Texture2D] = []
var reward_icon := GameStyle.art(1)
var goal_name: Label
var goal_info: Label
var reward_hint: Label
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
var goals := HBoxContainer.new()
var shortcuts_line := HBoxContainer.new()
var promo_tile: Button

func setup(session: GameSession) -> void:
	game = session
	GameStyle.expand(self)
	add_child(field)
	field.setup(game)
	_build_offer()
	horizons.add_theme_constant_override("separation",4)
	add_child(horizons)
	for i: int in 3:
		var chip := GameStyle.button(horizons,"",navigate.emit.bind("journey"))
		chip.size_flags_horizontal = SIZE_EXPAND_FILL
		chip.custom_minimum_size = Vector2(0,44)
		chip.add_theme_font_size_override("font_size",13)
		chip.clip_text = true
		chip.add_theme_stylebox_override("normal",GameStyle.box(GameStyle.RAIL,10,3,GameStyle.SKY))
		chip.add_theme_color_override("font_color",[GameStyle.MINT,GameStyle.INK,GameStyle.HONEY][i])
		targets.append(chip)
	add_child(goals)
	rooms_button = GameStyle.button(goals,"", navigate.emit.bind("rooms"))
	rooms_button.custom_minimum_size = Vector2(53, 56)
	rooms_button.tooltip_text = "MAP_play"
	rooms_button.accessibility_name = "MAP_focus"
	rooms_button.icon = GameStyle.art(4)
	rooms_button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rooms_button.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
	rooms_button.add_theme_constant_override("icon_max_width", 26)
	rooms_button.add_theme_constant_override("v_separation", 0)
	rooms_button.add_theme_font_size_override("font_size", 13)
	rooms_button.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	goal = GameStyle.button(goals,"",_go_to_goal)
	goal.size_flags_horizontal = SIZE_EXPAND_FILL
	# The goal changes as a direct consequence of a purchase. Two anchored
	# lines keep its height stable even if the new copy is longer.
	goal.custom_minimum_size.y = 56
	goal.add_theme_constant_override("icon_max_width",31)
	goal.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	goal_name = GameStyle.label(goal,15)
	goal_info = GameStyle.label(goal,13,GameStyle.MUTED)
	reward_hint = GameStyle.label(goal,22,GameStyle.MINT,true)
	reward_hint.text = "›"
	for label: Label in [goal_name,goal_info]:
		label.clip_text = true
		label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		label.set_anchors_preset(PRESET_TOP_WIDE)
		label.offset_right = -24
	goal_name.offset_top = 4
	goal_info.offset_top = 25
	reward_hint.set_anchors_preset(PRESET_CENTER_RIGHT)
	reward_hint.offset_left = -26
	reward_hint.offset_right = -4
	reward_hint.offset_top = -19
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
	var line := shortcuts_line
	add_child(line)
	for route: String in ["quick","boosts","flush"]:
		var btn := GameStyle.button(line,"U_"+route,navigate.emit.bind(route))
		btn.size_flags_horizontal = SIZE_EXPAND_FILL
		btn.add_theme_font_size_override("font_size",15)
		btn.add_theme_constant_override("icon_max_width",25)
		btn.add_theme_constant_override("h_separation",7)
		btn.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
		shortcuts.append(btn)
		shortcut_art.append(GameStyle.art(6+shortcuts.size()))
		if route == "boosts": boost = btn
		if route == "flush": prestige = btn
	progress.show_percentage = false
	progress.step = 0.01
	progress.custom_minimum_size.y = 7
	add_child(progress)
	game.tapped.connect(_animate_total)

func _build_offer() -> void:
	# Share the goals slot so a change cannot move the tap target.
	field.add_child(offer)
	offer.set_anchors_preset(Control.PRESET_TOP_WIDE)
	offer.offset_left = 6
	offer.offset_right = -6
	offer.offset_top = 54
	offer.offset_bottom = 100
	promo_tile = GameStyle.button(field,"V_offer",_expand_offer)
	promo_tile.hide()
	promo_tile.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	promo_tile.offset_left = -72
	promo_tile.offset_right = -8
	promo_tile.offset_top = 58
	promo_tile.offset_bottom = 126
	promo_tile.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
	MenuArt.decorate(promo_tile,"boosts",42)
	promo_tile.add_theme_font_size_override("font_size",12)
	var glow := GameStyle.box(Color("#623509"),12,3,GameStyle.HONEY)
	glow.shadow_color = Color("#ffbe5088")
	glow.shadow_size = 9
	promo_tile.add_theme_stylebox_override("normal",glow)
	offer.hide()
	offer_button = GameStyle.button(offer,"",offer_selected.emit.bind(true))
	offer_button.size_flags_horizontal = SIZE_EXPAND_FILL
	offer_button.add_theme_stylebox_override("normal",GameStyle.box(GameStyle.RAIL,10,3,GameStyle.HONEY))
	offer_title = GameStyle.label(offer_button,14,GameStyle.HONEY)
	offer_note = GameStyle.label(offer_button,13)
	for label: Label in [offer_title,offer_note]:
		label.clip_text = true
		label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		label.set_anchors_preset(PRESET_TOP_WIDE)
		label.offset_left = 10
		label.offset_right = -8
	offer_title.offset_top = 2
	offer_note.offset_top = 21
	dismiss = GameStyle.button(offer,"P_dismiss_offer",offer_selected.emit.bind(false))
	dismiss.add_theme_font_size_override("font_size",13)

func _expand_offer() -> void:
	promo_tile.hide()
	offer.show()


func show_offer(view: Dictionary) -> void:
	var id: String = view.id
	offer.visible = not id.is_empty() and (wide or offer.visible)
	promo_tile.visible = not id.is_empty() and not offer.visible
	horizons.visible = wide
	if id.is_empty(): return
	var title := tr("P_offer_"+id)
	if id=="plumber_premium": title = title%view.hours
	offer_title.text = title+"  ·  "+str(view.price)
	offer_note.text = tr("P_shop_offer")
	if id=="remove_ads":
		offer_note.text = tr("P_after_flush")
	elif id=="plumber_pass":
		offer_note.text = tr("P_pass_until")%ContextOffers.end_date(game.save.journey.season)
	elif id=="starter_pack":
		offer_note.text = tr("P_offer_time")%GameStyle.offer_clock(ContextOffers.starter_end(game.save)-game.now)
	offer_button.accessibility_name = offer_title.text+" · "+offer_note.text+" · "+tr("P_shop_offer")
	offer_button.tooltip_text = offer_button.accessibility_name

func header(parent: VBoxContainer) -> void:
	var line := HBoxContainer.new()
	parent.add_child(heading)
	heading.add_child(line)
	line.add_child(brand_group)
	brand_group.add_theme_constant_override("separation",0)
	var mark := GameStyle.picture(brand_group,"P4_misc/golden_poop_shower/_display/golden_poop_01.png")
	mark.custom_minimum_size.x = 46
	mark.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	brand = GameStyle.label(brand_group,25,GameStyle.INK)
	brand.text = " Poop"
	var name_end := GameStyle.label(brand_group,25,GameStyle.HONEY)
	name_end.text = "Clicker"
	for piece: Label in [brand,name_end]:
		piece.add_theme_color_override("font_shadow_color",Color("#020911"))
		piece.add_theme_constant_override("shadow_offset_y",2)
	_split(line)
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
	coin = GameStyle.picture(values,"P1_ui/currency/icon_pp.svg")
	coin.custom_minimum_size.x = 32
	var totals := VBoxContainer.new()
	totals.add_theme_constant_override("separation",0)
	totals.size_flags_horizontal = SIZE_EXPAND_FILL
	values.add_child(totals)
	pp = GameStyle.label(totals,23)
	pps = GameStyle.label(totals,14,GameStyle.MINT)
	wallet.add_child(reserves)
	_split(reserves)
	reserves.size_flags_horizontal = SIZE_EXPAND_FILL
	var gold := HBoxContainer.new()
	gold.add_theme_constant_override("separation",4)
	gold.size_flags_horizontal = SIZE_EXPAND_FILL
	reserves.add_child(gold)
	paper = GameStyle.picture(gold,"P4_misc/golden_toilet_paper.png")
	gtp = GameStyle.label(gold,16,GameStyle.HONEY)
	gtp.size_flags_horizontal = SIZE_EXPAND_FILL
	_split(reserves)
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

func _split(parent: Container) -> void:
	var divider := ColorRect.new()
	divider.custom_minimum_size = Vector2(1,28)
	divider.size_flags_vertical = SIZE_SHRINK_CENTER
	divider.color = Color("#2a4256")
	divider.mouse_filter = MOUSE_FILTER_IGNORE
	parent.add_child(divider)
	splits.append(divider)

func arrange(desktop: bool) -> void:
	wide = desktop
	goals.visible = wide
	shortcuts_line.visible = wide
	horizons.visible = wide
	progress.visible = wide
	brand_group.visible = wide
	for item: ColorRect in splits: item.visible = wide
	var generous := wide and header_width >= 1100
	var frame := GameStyle.frame(7)
	frame.content_margin_left = 14
	frame.content_margin_right = 14
	heading.add_theme_stylebox_override("panel", frame if wide else StyleBoxEmpty.new())
	brand_group.custom_minimum_size.x = 230 if generous else 196
	var room := 24 if generous else 12
	(heading.get_child(0) as HBoxContainer).add_theme_constant_override("separation",room if wide else 8)
	reserves.add_theme_constant_override("separation",room if wide else (0 if reserves.vertical else 8))
	wallet.add_theme_constant_override("h_separation",room if wide else 8)
	values.size_flags_stretch_ratio = .72 if wide else 1.0
	values.add_theme_constant_override("separation",9 if wide else 4)
	coin.custom_minimum_size.x = 42 if wide else 32
	for image: Control in [coin, paper,power]:
		image.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	gtp.add_theme_font_size_override("font_size",19 if wide else 16)
	fp.add_theme_font_size_override("font_size",19 if wide else 16)
	mult.custom_minimum_size.x = 68 if wide else 44
	mult.add_theme_font_size_override("font_size",17 if wide else 14)
	goal.icon = reward_icon if generous else null
	goal_name.offset_left = 48 if generous else 10
	goal_info.offset_left = goal_name.offset_left
	goal_info.offset_right = -26 if wide else -10
	streak.custom_minimum_size.x = 128 if generous else 0
	streak.text = "U_STREAK" if header_width >= 415 else "MAP_streak"
	streak.tooltip_text = "U_STREAK"
	for i: int in shortcuts.size():
		var item := shortcuts[i]
		item.icon = shortcut_art[i] if generous else null
		item.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		item.custom_minimum_size.y = 48 if wide else 44
	field.desktop(wide)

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
	var icon_width := 23 if compact else (38 if wide else 30)
	if paper.custom_minimum_size.x != icon_width:
		paper.custom_minimum_size.x = icon_width
		power.custom_minimum_size.x = 23 if compact else (32 if wide else 26)
	# Keep a single row while the two smaller balances fit beside PP.
	# Otherwise the flow places them side by side below PP.
	var gold_width := gtp.get_combined_minimum_size().x + icon_width + 4
	var power_width := fp.get_combined_minimum_size().x + icon_width + 4
	var together := values.get_combined_minimum_size().x + maxf(gold_width,power_width) + 8
	var stack := compact and (together <= room or gold_width + power_width + 8 > room)
	if reserves.vertical != stack:
		reserves.vertical = stack
		if not wide: reserves.add_theme_constant_override("separation",0 if stack else 8)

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
	pp.text = Big.of(save.currentPP).fmt() + " PP"
	pps.text = game.production.pps.fmt() + (" PP/s" if wide else " /s")
	gtp.text = GtpBalance.format_balance(save.gtp) + " GTP"
	fp.text = Big.of(save.flushPower).fmt() + " FP"
	mult.text = "×" + Big.of(game.production.globalMultiplier).fmt()
	if not visible: return
	field.refresh()
	if not detail: return
	var ratio: float = minf(1,Big.of(save.runPPEarned).div(game.economy.flush_requirement()).num())
	progress.value = ratio*100.0
	prestige.visible = game.flush_visible()
	prestige.text = tr("U_flush") + " %d%%" % floori(ratio * 100.0)
	prestige.theme_type_variation = &"Primary" if ratio >= 1.0 else &""
	boost.text = tr("U_boosts") + (" · %d" % save.activeBoosts.size() if save.activeBoosts else "")
	if save.has("era"):
		_era_goal(save)
	else:
		_goal(game.progress.rooms.status())
	var j: Dictionary = save.journey
	var jobs := game.progress.journey
	var daily: int = j.dailyContracts if jobs.reached(5) else save.dailyChallenges.filter(func(d: Dictionary)->bool: return d.claimed).size()
	targets[0].text = tr("EX_quick")+" %d/180"%j.shortTaps
	targets[1].text = tr("EX_day")+" %d/%d"%[mini(daily,3 if jobs.reached(5) else 1),3 if jobs.reached(5) else 1]
	var target := jobs.long_target()
	var lifetime := save.has("era") and target > 100
	if lifetime:
		targets[2].text = "Σ %d" % save.era.total
		if target <= EraRules.reachable_total(save):
			targets[2].text = "Σ %d/%d" % [mini(save.era.total, target), target]
	else:
		var count: int = mini(j.bestFlush, target) if save.has("era") else save.flushCount
		targets[2].text = "Flush %d/%d" % [count, target]
	var hints := ["EX_goal_short", "EX_goal_daily" if jobs.reached(5) else "EX_early_daily", "ERA_total" if lifetime else "EX_goal_long"]
	for i: int in 3:
		targets[i].tooltip_text = tr(hints[i])
		targets[i].accessibility_name = targets[i].tooltip_text+" "+targets[i].text
	if j.frame: heading.add_theme_stylebox_override("panel",GameStyle.box(GameStyle.RAIL,12,5,GameStyle.HONEY))
	var remaining := maxi(j.starterBoost,j.boostUntil)-game.now
	if remaining>0: boost.text = "×2  %d:%02d"%[remaining/60000,(remaining/1000)%60]
	streak.visible = game.progress.streak_day(game.now) > 0

func _era_goal(save: Dictionary) -> void:
	goal_route = "rooms"
	rooms_button.text = "R%02d" % EraRules.chapter(save)
	rooms_button.tooltip_text = tr("P_worlds")
	rooms_button.accessibility_name = rooms_button.tooltip_text
	goal_name.text = tr(EraRules.room_name(save))
	goal_info.text = "F%d   ·   %s" % [save.flushCount, tr(EraRules.epoch_name(save))]
	goal.tooltip_text = goal_name.text + " · " + goal_info.text
	goal.accessibility_name = goal.tooltip_text
	goal_progress.value = save.flushCount / float(EraRules.END[EraRules.chapter(save) - 1])
	if EraRules.can_prestige(save):
		prestige.text = tr("ERA_prestige")
		prestige.theme_type_variation = &"Primary"
	elif not EraRules.can_advance(save):
		prestige.text = tr("P_era")
		prestige.theme_type_variation = &""
	elif EraRules.is_flood(save):
		prestige.text = tr("ERA_flood") + " %d%%" % floori(progress.value)


func _goal(room: Dictionary) -> void:
	rooms_button.text = "%d/3" % room.count
	rooms_button.accessibility_name = tr("MAP_repairs") % room.count
	goal_route = "rooms"
	var title := tr(room.intro)
	var info := tr("MAP_repairs") % room.count
	var amount: float = room.count / 3.0
	if not room.nextId.is_empty():
		title = tr(room.nextName)
		if room.nextUnlocked:
			goal_route = "worlds"
			info = tr("MAP_open")
			amount = 1.0
		else:
			goal_route = "flush" if game.flush_visible() else "worlds"
			info = tr("MAP_after") % [game.progress.rooms.flush_count(), room.nextFlush]
			amount = float(game.progress.rooms.flush_count()) / room.nextFlush
	elif room.repaired:
		title = tr("MAP_coronation")
		var flushes := game.progress.rooms.flush_count()
		info = tr("MAP_ready") if game.progress.rooms.crowned() else tr("MAP_after") % [flushes, 100]
		amount = minf(1, flushes / 100.0)
	else:
		for index: int in room.goals.size():
			var task: Dictionary = room.goals[index]
			if task.done: continue
			var count := "%s/%s" % [Big.of(task.current).fmt(), Big.of(task.target).fmt()]
			title = tr("MAP_focus") + "  ·  " + count
			info = tr(task.label)
			if task.action == "buy":
				title = tr("MAP_level") % count
				info = tr("MAP_lever")
				goal_route = "item/" + str(task.id)
			elif task.action == "shop":
				var next_item := game.progress.rooms.suggest_item(index)
				goal_route = "shop" if next_item.is_empty() else "item/" + next_item
			elif task.action in ["upgrades", "flush"]:
				goal_route = task.action
			amount = float(task.current) / maxf(1, task.target)
			break
	if goal_route == "flush" and not game.flush_visible(): goal_route = "rooms"
	goal_name.text = title
	goal_info.text = info
	goal.tooltip_text = title + " · " + info
	goal.accessibility_name = goal.tooltip_text
	goal_progress.value = amount
