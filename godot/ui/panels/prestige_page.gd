class_name PrestigePage extends PanelPage

var area := "run"
var confirming := false
var visible_nodes: Array[Dictionary] = []
var count := -1
var expanded: Dictionary[String, bool] = {}
var group_buttons: Dictionary[String, Button] = {}
var royal_balance: Label


func build() -> void:
	count = save.flushCount
	visible_nodes.clear()
	group_buttons.clear()
	var campaign := save.has("era")
	var header := headline("era" if campaign else "prestige")
	if campaign:
		var badge := GameStyle.label(header, 15, GameStyle.HONEY)
		badge.text = "R%02d   ·   F%d" % [EraRules.chapter(save), count]
		badge.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var tabs := ["run", "destinations"]
	if game.progress.journey.reached(10): tabs.insert(1, "permanent")
	segments(tabs, area, _select)
	if campaign:
		(bar.find_child("Segment_run", true, false) as Button).text = tr("P_era_status")
		(bar.find_child("Segment_destinations", true, false) as Button).text = tr("P_era_map")
		if area == "run":
			_era_run()
			return
		if area == "destinations":
			_era_map()
			return
	if area == "run":
		entry("progress", tr("P_run_pp"), tr("P_resets"))
		entry("reward", tr("P_reward"))
		entry("bonus", tr("P_next_bonus"))
		var next := entry("road",tr("P_journey"))
		for f: int in Journey.CHECKPOINTS:
			if f>count:
				next.describe(tr("P_flush_n")%f+" · "+tr("EX_m%d"%f))
				break
		next.button(switch_to.bind("journey"),tr("P_open"),&"Accent")
		if confirming:
			text_line(body, tr("P_flush_warning"), 16, Color("#ffb993"))
			entries.reward.action = button(body, tr("P_confirm_flush"), dispatch.bind("flush"), &"Danger")
			button(body, tr("P_cancel"), _select.bind("run"))
		else:
			entries.reward.action = button(body, tr("P_run"), _confirm, &"Primary")
	elif area == "destinations":
		section("milestones")
		for item: Dictionary in data.FLUSH_MILESTONES:
			var milestone := tr(item.name)
			var description := tr("MAP_crown") if item.flushCount == 100 else tr(item.description)
			if item.flushCount > count + 1:
				entry("teaser", tr("P_next"), milestone)
				break
			var row := entry(item.id, tr("P_flush_n") % item.flushCount + " · " + milestone, description)
			row.highlight(tr("P_complete") if item.flushCount <= count else tr("P_locked"))
		section("worlds")
		var rooms := game.progress.rooms
		for world: Dictionary in rooms.route:
			if world.id in save.unlockedWorlds:
				world_card(world)
		var locked := rooms.next_locked()
		if not locked.is_empty():
			entry("world_teaser", tr(locked.name), tr("MAP_after") % [rooms.flush_count(), locked.unlockFlushCount])
	else:
		section("royal")
		if not game.progress.journey.reached(10):
			state_card(MenuArt.icon("rewards"),tr("P_royal"),tr("P_royal_hint"))
			return
		royal_balance = text_line(body, "", 14, PanelEntry.MUTED)
		var next: Dictionary = {}
		for group: String in data.ROYAL_FLUSH_CATEGORY_ORDER:
			var first := true
			for node: Dictionary in data.ROYAL_FLUSH_NODES:
				if node.category != group:
					continue
				if node.unlockFlushCount > maxi(count,save.journey.bestFlush) + 1:
					if next.is_empty() or node.unlockFlushCount < next.unlockFlushCount:
						next = node
					continue
				if first:
					if not expanded.has(group):
						expanded[group] = group_buttons.is_empty()
					group_buttons[group] = button(body, "", _toggle_group.bind(group))
					first = false
				visible_nodes.append(node)
				royal_entry(node)
			if not first:
				_display_group(group)
		if not next.is_empty():
			entry("node_teaser", tr(next.name), tr("P_flush_req") % next.unlockFlushCount)


func _era_map() -> void:
	var row := entry("room", tr(EraRules.room_name(save)), tr(EraRules.epoch_name(save)))
	row.button(switch_to.bind("rooms"), tr("P_open"), &"Accent")
	var chapter := EraRules.chapter(save)
	var gates := EraRules.gates(save)
	var limit: int = EraRules.END[chapter - 1]
	if EraRules.has_next_chapter(save): gates.append(limit)
	var next := EraRules.next_flood(save)
	for i: int in gates.size():
		var gate: int = gates[i]
		var prestige := gate == limit and EraRules.has_next_chapter(save)
		var transition := tr("ERA_prestige" if prestige else "ERA_flood")
		var epoch := EraRules.epoch_key(chapter + 1, 0) if prestige else EraRules.epoch_key(chapter, i + 1)
		var stage := entry("gate%d" % gate, "F%d   ·   %s" % [gate, transition], tr(epoch))
		stage.progress(float(count) / gate)
		if count >= gate and not prestige:
			stage.highlight(tr("P_complete"), GameStyle.MINT)
		elif gate == next:
			stage.highlight(tr("P_next"))
	if not EraRules.has_next_chapter(save):
		entry("soon", tr("ERA_soon"), tr("ERA_limit") % [chapter, limit])


func _era_run() -> void:
	var prestige := EraRules.at_chapter_end(save) and EraRules.has_next_chapter(save)
	var flood := EraRules.is_flood(save)
	var review := tr("ERA_prestige" if prestige else ("ERA_flood" if flood else "ERA_flush"))
	var finished := EraRules.at_chapter_end(save) and not prestige
	var preview := eco.flush_preview(game.now)
	var current := entry("progress", tr(EraRules.epoch_name(save)), tr(EraRules.room_name(save)))
	current.heading.add_theme_color_override("font_color", GameStyle.MINT)
	if finished:
		current.highlight(tr("ERA_soon"))
		text_line(body, tr("ERA_wait"), 15, GameStyle.MUTED)
	else:
		var summary := entry("reward", review)
		var after := number(preview.newGlobalMultiplier)
		if prestige:
			var target := EraRules.chapter(save) + 1
			after = number(EraEconomy.prestige_factor(target))
			summary.describe(tr("ERA_prestige_info") % [target, game.progress.journey.gp_gain(), after])
		else:
			var gain := tr("P_fp") % Big.of(preview.flushPowerGain).fmt()
			summary.heading.text = "%s   ·   F%d   ·   %s" % [review, count + 1, gain]
			var destination := EraRules.epoch_key(EraRules.chapter(save), EraRules.floods(save) + 1) if flood else "ERA_next"
			summary.describe(tr(destination))
		var before := number(EraEconomy.multiplier(save))
		summary.highlight(tr("ERA_change") % [before, after])
		if confirming:
			var warning := "ERA_clear_prestige" if prestige else ("ERA_clear_flood" if flood else "ERA_clear_flush")
			text_line(body, tr(warning), 15, Color("#ffb993"))
			var action := "breakthrough" if prestige else "flush"
			var controls := HBoxContainer.new()
			body.add_child(controls)
			button(controls, tr("P_cancel"), _select.bind("run")).name = "CancelReset"
			summary.action = button(controls, tr("ERA_accept") % review, dispatch.bind(action), &"Danger")
			summary.action.size_flags_horizontal = SIZE_EXPAND_FILL
		else:
			summary.action = button(body, review, _confirm, &"Primary")
	_era_breakdown()


func _era_breakdown() -> void:
	var parts: Dictionary = game.production.parts
	var caption := tr("ERA_factors") % [number(parts.flush), number(parts.flood), number(parts.prestige)]
	var bonus := entry("bonus", tr("ERA_multiplier") % number(EraEconomy.multiplier(save)), caption)
	bonus.heading.add_theme_color_override("font_color", GameStyle.HONEY)
	var next := EraRules.next_flood(save)
	if next in EraRules.gates(save):
		bonus.highlight(tr("ERA_next_flood") % next, GameStyle.MINT)
	elif not EraRules.has_next_chapter(save):
		bonus.highlight(tr("ERA_limit") % [EraRules.chapter(save), next], GameStyle.MINT)
	elif EraRules.can_advance(save):
		bonus.highlight(tr("ERA_gate_prestige") % next, GameStyle.MINT)


func _display_group(group: String) -> void:
	var shown := expanded[group]
	group_buttons[group].text = ("−   " if shown else "+   ") + tr("P_group_" + group)
	group_buttons[group].theme_type_variation = &"Accent" if shown else &""
	for node: Dictionary in visible_nodes:
		if node.category == group:
			entries[String(node.id)].visible = shown


func _toggle_group(group: String) -> void:
	expanded[group] = not expanded[group]
	_display_group(group)
	reveal_after_layout(group_buttons[group])


func _select(value: String) -> void:
	if value == "permanent" and not game.progress.journey.reached(10): return
	confirming = false
	area = value
	clear()
	build()
	refresh()


func _confirm() -> void:
	if save.has("era") and not (EraRules.can_prestige(save) or eco.flush_preview(game.now).canFlush):
		return
	area = "run"
	confirming = true
	clear(true)
	build()
	refresh()
	reveal_after_layout(entries.reward.action)


func refresh() -> void:
	if count != save.flushCount:
		_select("run")
		return
	if area == "permanent":
		if game.progress.journey.reached(10):
			royal_balance.text = tr("P_royal_rules") % [Big.of(save.flushPower).fmt(), GtpBalance.format_balance(save.gtp)]
		for item: Dictionary in visible_nodes:
			refresh_royal(item)
		return
	if area == "destinations":
		if save.has("era"): return
		for world: Dictionary in game.progress.rooms.route:
			if entries.has(world.id):
				refresh_world(world)
		return
	var preview := eco.flush_preview(game.now)
	if save.has("era"):
		if not entries.has("reward"): return
		var prestige := EraRules.can_prestige(save)
		entries.reward.action.disabled = not ((prestige and save.activeEvent == null) or preview.canFlush)
		if prestige:
			entries.progress.highlight(tr("ERA_complete") % EraRules.chapter(save) if save.activeEvent == null else tr("ERA_finish_event"))
			return
		entries.progress.highlight("%s / %s PP" % [preview.runPPEarned.fmt(), preview.requiredPP.fmt()])
		entries.progress.progress(preview.runPPEarned.div(preview.requiredPP).num())
		return
	var earned := Big.of(save.runPPEarned)
	var need: Big = preview.requiredPP
	entries.progress.highlight("%s / %s PP" % [earned.fmt(), need.fmt()])
	entries.progress.progress(earned.div(need).num())
	entries.reward.describe(tr("P_fp") % Big.of(preview.flushPowerGain).fmt())
	entries.reward.highlight(tr("P_first") % percent(data.ECONOMY.firstFlushOfDayBonus) if preview.firstFlushBonusApplied else "")
	entries.bonus.describe(tr("P_future") % [number(preview.newGlobalMultiplier), percent(preview.nextTapBonusPercent), percent(preview.nextIdleBonusPercent)])
	var run := count+1
	entries.bonus.highlight(tr("P_pace")%[run, number(Expansion.pace(run)),run+1,number(Expansion.pace(run+1))])
	entries.reward.action.disabled = not preview.canFlush
