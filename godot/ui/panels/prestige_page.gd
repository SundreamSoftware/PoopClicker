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
	headline("prestige")
	var tabs := ["run", "destinations"]
	if game.progress.journey.reached(10): tabs.insert(1, "permanent")
	segments(tabs, area, _select)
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
		for world: Dictionary in game.progress.rooms.route:
			if entries.has(world.id):
				refresh_world(world)
		return
	var preview := eco.flush_preview(game.now)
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
