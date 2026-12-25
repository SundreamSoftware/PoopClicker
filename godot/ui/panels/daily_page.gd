class_name DailyPage extends PanelPage

var rerolls: Array[Button] = []
var goals: Array[PanelEntry] = []
var share: Label
var date := ""
var reroll_visible := false
var bathroom_buttons: Array[Button] = []


func build() -> void:
	date = str(save.dailyChallengeDate)
	reroll_visible = game.platform.premium()
	rerolls.clear()
	goals.clear()
	bathroom_buttons.clear()
	button(headline("daily"),tr("P_journey"),switch_to.bind("journey"),&"Accent")
	entry("streak", tr("P_streak")).button(dispatch.bind("streak"))
	entry("dump", tr("P_dump")).button(dispatch.bind("dump_start"))
	section("challenges")
	for index: int in save.dailyChallenges.size():
		var row := entry(str(index), "")
		row.button(dispatch.bind("daily", str(index)))
		if reroll_visible:
			var caption := tr("P_reroll" if game.platform.premium() else "P_reroll_ad")
			rerolls.append(button(row.column, caption, dispatch.bind("reroll", str(index))))
	entry("chest", tr("P_daily_chest")).button(dispatch.bind("daily_chest"))
	entry("break", tr("P_break"))
	var choices := HBoxContainer.new()
	body.add_child(choices)
	var rules: Dictionary = Progression.RULES.data.bathroom
	var benefits := {
		"pp": tr("P_break_pp") % rules.ppMinutes,
		"tap_boost": tr("P_break_tap_boost") % [rules.tap, rules.boostMinutes],
	}
	for id: String in benefits:
		var btn := button(choices, benefits[id], dispatch.bind("bathroom", id), &"Primary")
		btn.size_flags_horizontal = SIZE_EXPAND_FILL
		btn.add_theme_font_size_override("font_size", 14)
		bathroom_buttons.append(btn)
	entry("session", tr("P_session"))
	for mission: Dictionary in save.sessionMissions.missions:
		entry(mission.id, tr("P_" + mission.id) % mission.target).button(dispatch.bind("mission", mission.id))
	section("objectives")
	for index: int in 3:
		goals.append(entry("goal_%d" % index, ""))
	entry("weekly", tr("P_weekly")).button(_copy, tr("P_copy"))
	share = text_line(body, "", 14, PanelEntry.MINT)


func _copy() -> void:
	var league := game.progress.weekly(game.now)
	var summary := tr("P_share") % [league.weekKey, league.score, tr("P_grade_" + league.tier)]
	DisplayServer.clipboard_set(summary)
	share.text = tr("P_copied" if DisplayServer.clipboard_get() == summary else "P_copy_failed")


func refresh() -> void:
	if date != str(save.dailyChallengeDate) or reroll_visible != game.platform.premium():
		clear(true)
		build()
	var day := game.progress.streak_day(game.now)
	var current_day := day if day > 0 else clampi(save.dailyStreak, 1, 7)
	entries.streak.describe(tr("P_streak_day") % [current_day, save.streakSaverCharges] + " · +%d GTP" % Progression.RULES.data.streak.gtp[current_day-1])
	entries.streak.action.text = tr("P_day") % day if day > 0 else tr("P_claimed")
	entries.streak.action.disabled = day <= 0
	entries["break"].describe(tr("P_charges") % [save.bathroomBreakCharges, data.ECONOMY.bathroomBreakMaxCharges + save.paidBathroomChargeBonus, number(data.ECONOMY.bathroomBreakIntervalMs / 3600000.0)])
	for btn: Button in bathroom_buttons:
		btn.disabled = save.bathroomBreakCharges <= 0
	var claimed := 0
	for index: int in save.dailyChallenges.size():
		var task: Dictionary = save.dailyChallenges[index]
		var row := entries[str(index)]
		row.heading.text = tr(task.name)
		row.describe(tr(task.description))
		_task(row, task, int(Progression.RULES.data.dailyGtp[index]))
		if index < rerolls.size():
			rerolls[index].disabled = not game.progress.can_reroll(index, game.now)
			rerolls[index].visible = not task.completed and not task.claimed
		claimed += int(task.claimed)
	entries.chest.describe(tr("P_claim_count") % [claimed, save.dailyChallenges.size()] + " · +%d GTP" % Progression.RULES.data.dailyChestBase)
	entries.chest.action.text = tr("P_claimed" if save.dailyChestClaimed else "P_claim")
	entries.chest.action.disabled = save.dailyChestClaimed or claimed < save.dailyChallenges.size()
	var cap := game.progress.mission_cap()
	var remaining := maxi(0, cap - save.sessionMissions.dailyClaimedGtp)
	entries.session.describe(tr("P_mission_cap") % [remaining, cap])
	for mission: Dictionary in save.sessionMissions.missions:
		_task(entries[String(mission.id)], mission, GtpBalance.quote(save,mini(remaining, mission.reward)))
	var plan := game.progress.next_goals(game.now)
	for index: int in goals.size():
		var row := goals[index]
		row.visible = index < plan.size()
		if row.visible:
			var goal: Dictionary = plan[index]
			row.heading.text = goal.title
			row.describe(goal.subtitle)
			row.progress(goal.progress)
	_trial()


func _task(row: PanelEntry, task: Dictionary, reward: int) -> void:
	var amount := minf(task.progress, task.target)
	row.progress(amount / task.target)
	row.highlight("%s / %s" % [Big.of(amount).fmt(), Big.of(task.target).fmt()])
	row.action.disabled = task.claimed or task.progress < task.target or reward == 0
	row.action.text = tr("P_claimed") if task.claimed else "+%d GTP" % reward


func _trial() -> void:
	var dump: Dictionary = save.dailyDumpState
	var ready := game.progress.can_start_dump(game.now)
	entries.dump.describe(tr("P_trial") % [data.DAILY_DUMP.durationMs / 1000.0, dump.bestScore])
	entries.dump.highlight(tr("P_last") % [dump.lastScore, tr("P_grade_" + String(dump.lastTier).capitalize())])
	entries.dump.action.text = tr("P_start" if ready else "P_played")
	entries.dump.action.disabled = not ready
	entries.dump.visible = game.progress.journey.reached(2) or dump.activeRuntime != null
	var league := game.progress.weekly(game.now)
	var row := entries.weekly
	row.describe(tr("P_week") % league.weekKey)
	row.action.disabled = league.score <= 0
	row.progress(league.percentile / 100.0 if league.score > 0 else 0.0)
	row.highlight(tr("P_result") % [league.score, tr("P_grade_" + league.tier), 101 - league.percentile] if league.score > 0 else tr("P_trial_hint"))
