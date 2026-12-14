class_name PrestigePage extends PanelPage

var area := "run"
var confirming := false
var visible_nodes: Array[Dictionary] = []
var count := -1


func build() -> void:
	count = save.flushCount
	visible_nodes.clear()
	headline("prestige")
	segments(["run", "permanent"], area, _select)
	if area == "run":
		entry("progress", tr("P_run_pp"), tr("P_resets"))
		entry("reward", tr("P_reward"))
		entry("bonus", tr("P_next_bonus"))
		if confirming:
			text_line(body, tr("P_flush_warning"), 16, Color("#ffb993"))
			entries.reward.action = button(body, tr("P_confirm_flush"), dispatch.bind("flush"), &"Danger")
			button(body, tr("P_cancel"), _select.bind("run"))
		else:
			entries.reward.action = button(body, tr("P_run"), _confirm, &"Primary")
	else:
		section("milestones")
		for item: Dictionary in data.FLUSH_MILESTONES:
			if item.flushCount > count + 1:
				entry("teaser", tr("P_next"), tr(item.name))
				break
			var row := entry(item.id, tr("P_flush_n") % item.flushCount + " · " + tr(item.name), tr(item.description))
			row.highlight(tr("P_complete") if item.flushCount <= count else tr("P_locked"))
		section("worlds")
		for world: Dictionary in data.WORLDS:
			if world.unlockFlushCount > count + 1:
				entry("world_teaser", tr(world.name), tr("P_flush_req") % world.unlockFlushCount)
				break
			world_card(world)
		section("royal")
		if count < 1:
			entry("locked", tr("P_royal_hint"))
			return
		var next: Dictionary = {}
		for group: String in data.ROYAL_FLUSH_CATEGORY_ORDER:
			var first := true
			for node: Dictionary in data.ROYAL_FLUSH_NODES:
				if node.category != group:
					continue
				if node.unlockFlushCount > count + 1:
					if next.is_empty() or node.unlockFlushCount < next.unlockFlushCount:
						next = node
					continue
				if first:
					text_line(body, tr("P_group_" + group), 16, PanelEntry.HONEY)
					first = false
				visible_nodes.append(node)
				royal_entry(node)
		if not next.is_empty():
			entry("node_teaser", tr(next.name), tr("P_flush_req") % next.unlockFlushCount)


func _select(value: String) -> void:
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
	scroller.ensure_control_visible.call_deferred(entries.reward.action)


func refresh() -> void:
	if count != save.flushCount:
		_select("run")
		return
	if area == "permanent":
		for item: Dictionary in visible_nodes:
			refresh_royal(item)
		for world: Dictionary in data.WORLDS:
			if entries.has(world.id) and world.id in save.unlockedWorlds:
				var active: bool = world.id == save.currentWorldId
				var btn := entries[String(world.id)].action
				btn.disabled = active
				btn.text = tr("P_active" if active else "P_enter")
		return
	var preview := eco.flush_preview(game.now)
	var earned := Big.of(save.runPPEarned)
	var need := Big.of(data.ECONOMY.firstFlushRequirement)
	entries.progress.highlight("%s / %s PP" % [earned.fmt(), need.fmt()])
	entries.progress.progress(earned.div(need).num())
	entries.reward.describe(tr("P_fp") % Big.of(preview.flushPowerGain).fmt())
	entries.reward.highlight(tr("P_first") % percent(data.ECONOMY.firstFlushOfDayBonus) if preview.firstFlushBonusApplied else "")
	entries.bonus.describe(tr("P_future") % [number(preview.newGlobalMultiplier), percent(preview.nextTapBonusPercent), percent(preview.nextIdleBonusPercent)])
	entries.reward.action.disabled = not preview.canFlush
