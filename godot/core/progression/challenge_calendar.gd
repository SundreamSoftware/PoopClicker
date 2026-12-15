class_name ChallengeCalendar
extends RefCounted
## UTC challenges and session missions share the same metrics. The calendar
## consumes an explicit wall time. Rendering and local time zones are irrelevant.

const DAY_MS := 86_400_000
const MASK := 0xffffffff

var journey: Journey
var _economy: Economy
var _save: Dictionary
var _catalog: Dictionary
var rules: Dictionary
var _seed: int
var _checked_day := -1

func _init(state: Dictionary, catalog: Dictionary, config: Dictionary, economy: Economy) -> void:
	_economy = economy
	journey = Journey.new(state,economy)
	_save = state
	_catalog = catalog
	rules = config

static func date_key(now: int) -> String:
	return Time.get_date_string_from_unix_time(floori(now / 1000.0))

static func hash_seed(key: String) -> int:
	# FNV-1a. Date, week and PP seed strings are all ASCII.
	var result := 2166136261
	for value: int in key.to_ascii_buffer():
		result = ((result ^ value) * 16777619) & MASK
	return result

static func _imul(left: int, right: int) -> int:
	# Low 32 bits of the product, without overflowing signed int64.
	return ((left & 65535) * right + ((((left >> 16) * right) & 65535) << 16)) & MASK

func _random() -> float:
	# Mulberry32 matches the JS selection sequence, including unsigned shifts.
	_seed = (_seed + 0x6d2b79f5) & MASK
	var n := _imul(_seed ^ (_seed >> 15), _seed | 1)
	n = (n ^ (n + _imul(n ^ (n >> 7), n | 61))) & MASK
	return float(n ^ (n >> 14)) / 4294967296.0

static func _pps_key(pps: float) -> String:
	# JS uses scientific notation for integer values >= 1e21.
	var digits := JSON.stringify(floorf(pps), "", true, true).trim_suffix(".0")
	if pps >= 1e21 or not digits.contains("e"):
		return digits
	var parts := digits.split("e")
	var coefficient := parts[0].replace(".", "")
	return coefficient + "0".repeat(1 + int(parts[1]) - coefficient.length())

func _scale(template: Dictionary, pps: float, crit: float, levels: int) -> float:
	var t: Dictionary = rules.target
	var base: float = template.baseTarget
	var flushes: int = _save.flushCount
	var cps: float = _save.highestCPS
	match template.scaling:
		"pps":
			var minutes: float = t.spendMinutes if template.metric == "spend_pp" else t.earnMinutes
			return maxf(base, floorf(clampf(pps, 1, t.ppsCap) * 60 * minutes))
		"taps":
			var taps := maxf(base, t.tapsBase + flushes * t.tapsPerFlush + floorf(cps * t.tapsPerCps))
			return maxf(base, ceilf(taps * crit)) if template.metric == "crit_taps" else taps
		"generators":
			return maxf(base, t.generatorBase + floorf(levels / float(t.levelsPerTarget)) + flushes)
		"flush":
			return maxf(base, 1 + floorf(flushes / float(t.flushesPerTarget)))
	match template.metric:
		"cps":
			return clampf(floorf(t.cpsBase + cps * t.cpsFactor), t.cpsMin, t.cpsMax)
		"combo":
			return minf(t.comboMax, t.comboMin + flushes)
	return base

func generate(now: int, prod: Dictionary, exclude: Array = []) -> Array:
	var pps: float = prod.pps.num()
	# The original takes the current PPS, but computes expected critical taps
	# with combo zero. A reroll during Frenzy must not raise the crit target.
	var crit: float = _economy.income.compute(_save, now).critChance
	_seed = hash_seed("%s:%d:%s" % [date_key(now), _save.flushCount, _pps_key(pps)])
	var levels := 0
	for level: int in _save.generators.values():
		levels += level
	var result: Array = []
	for i: int in rules.categories.size():
		var category: String = rules.categories[i]
		var choices: Array[Dictionary] = []
		for row: Dictionary in _catalog.CHALLENGE_TEMPLATES:
			if row.category == category and not exclude.has(row.id):
				choices.append(row)
		if choices.is_empty():
			return []
		var template: Dictionary = choices[floori(_random() * choices.size())]
		result.append({
			"templateId": template.id, "category": category, "metric": template.metric,
			"name": template.name, "description": template.description,
			"target": _scale(template, pps, crit, levels), "progress": 0,
			"completed": false, "claimed": false, "rewardGtp": rules.dailyGtp[i],
			"rewardBoostMinutes": rules.dailyBoostMinutes[i],
		})
	return result

func refresh(now: int, prod: Dictionary, force: bool = false) -> bool:
	journey.rotate(now)
	_charge(now)
	var day := floori(now / float(DAY_MS))
	if not force and _checked_day == day:
		return false
	_checked_day = day
	var today := date_key(now)
	_restore_missions(today)
	if _save.dailyChallengeDate != null and _save.dailyChallengeDate > today:
		return false
	if _save.dailyChallengeDate == today and _save.dailyChallenges.size() == rules.categories.size():
		return false
	# Settle completed tasks and the daily chest before rolling the calendar.
	for index: int in _save.dailyChallenges.size():
		claim(index, now)
	claim_chest()
	_save.dailyChallengeDate = today
	_save.dailyChallenges = generate(now, prod)
	_save.dailyChestClaimed = false
	_save.dailyRerollsUsed = 0
	return true

func can_reroll(index: int, now: int) -> bool:
	if index < 0 or index >= _save.dailyChallenges.size() or _save.dailyRerollsUsed >= rules.dailyRerolls:
		return false
	var task: Dictionary = _save.dailyChallenges[index]
	return not task.completed and not task.claimed and task.progress < task.target and date_key(now) == _save.dailyChallengeDate

func reroll(index: int, now: int, prod: Dictionary) -> bool:
	# A mission may have completed while waiting for the platform grant.
	if not can_reroll(index, now):
		return false
	var exclude: Array = []
	for task: Dictionary in _save.dailyChallenges:
		exclude.append(task.templateId)
	var replacements := generate(now, prod, exclude)
	for task: Dictionary in replacements:
		if task.category == _save.dailyChallenges[index].category:
			_save.dailyChallenges[index] = task
			_save.dailyRerollsUsed += 1
			return true
	return false

func _restore_missions(today: String) -> void:
	var state: Dictionary = _save.sessionMissions
	var same_day: bool = state.dateKey != null and state.dateKey >= today
	var rollback: bool = same_day and state.dateKey > today
	var previous: Dictionary = {}
	if rollback or (same_day and state.sessionId == _save.sessionsCount):
		for metric: Dictionary in state.missions:
			previous[metric.id] = metric
	if not same_day:
		state.dailyClaimedGtp = 0
	if not rollback:
		state.sessionId = _save.sessionsCount
		state.dateKey = today
	state.missions = []
	for template: Dictionary in rules.missions:
		var persisted: Dictionary = previous.get(template.id, {})
		var mission := template.duplicate()
		mission.claimed = persisted.get("claimed", false)
		mission.progress = mission.target if mission.claimed else clampi(persisted.get("progress", 0), 0, mission.target)
		state.missions.append(mission)

func progress(metric: String, amount: float) -> bool:
	if amount <= 0 or not is_finite(amount):
		return false
	var completed := false
	for task: Dictionary in _save.dailyChallenges:
		if task.metric != metric or task.completed:
			continue
		var peak := metric in ["cps", "combo", "generator_level"]
		var value: float = maxf(task.progress, amount) if peak else task.progress + amount
		task.progress = minf(value, task.target * 2.0)
		task.completed = value >= task.target
		completed = task.completed
	for mission: Dictionary in _save.sessionMissions.missions:
		if mission.metric == metric and mission.progress < mission.target:
			mission.progress = minf(mission.target, mission.progress + amount)
			completed = completed or mission.progress >= mission.target
	return completed

func claim_mission(id: String) -> bool:
	var state: Dictionary = _save.sessionMissions
	var remaining: int = _catalog.SESSION_MISSION_DAILY_GTP_CAP - state.dailyClaimedGtp
	if remaining <= 0:
		return false
	for mission: Dictionary in state.missions:
		if mission.id == id and not mission.claimed and mission.progress >= mission.target:
			var reward := mini(mission.reward, remaining)
			mission.claimed = true
			# Spend the original quota so old saves and daily eligibility stay consistent.
			state.dailyClaimedGtp += reward
			GtpBalance.add(_save,GtpBalance.quote(_save,reward),"mission")
			return true
	return false

func _boost(id: String, now: int, minutes: int, tap: float, idle: float = 1.0) -> void:
	_save.activeBoosts.append({
		"id": "%s_%d" % [id, now], "label": id,
		"tapMultiplier": tap, "idleMultiplier": idle,
		"expiresAt": now + minutes * 60_000,
	})

func claim(index: int, now: int) -> bool:
	if index < 0 or index >= _save.dailyChallenges.size():
		return false
	var task: Dictionary = _save.dailyChallenges[index]
	if task.claimed or not task.completed:
		return false
	task.claimed = true
	GtpBalance.add(_save,GtpBalance.quote(_save,task.rewardGtp),"daily")
	_save.dailyChallengesCompletedTotal += 1
	if task.rewardBoostMinutes > 0:
		_boost("daily_boost", now, task.rewardBoostMinutes, rules.dailyTap, rules.dailyIdle)
	return true

func claim_chest() -> bool:
	if _save.dailyChestClaimed or _save.dailyChallenges.size() != rules.categories.size():
		return false
	for task: Dictionary in _save.dailyChallenges:
		if not task.claimed:
			return false
	_save.dailyChestClaimed = true
	_save.journey.dailyChest = GtpBalance.add(_save,GtpBalance.quote(_save,rules.dailyChestBase + _save.dailyStreakCycle * rules.dailyChestPerCycle),"daily_chest")
	return true

func _days_since_claim(now: int) -> int:
	if not _save.lastDailyClaim:
		return 0
	var last := Time.get_unix_time_from_datetime_string(_save.lastDailyClaim + "T00:00:00")
	return floori(now / float(DAY_MS)) - floori(last / 86400.0)

func streak_day(now: int) -> int:
	if not _save.lastDailyClaim:
		return 1
	var gap := _days_since_claim(now)
	if gap <= 0:
		return 0
	if gap == 1 or (gap == 2 and _save.streakSaverCharges > 0):
		return 1 + int(_save.dailyStreak) % rules.streak.gtp.size()
	return 1

func claim_streak(now: int) -> bool:
	var day := streak_day(now)
	if day == 0:
		return false
	var config: Dictionary = rules.streak
	var gap := _days_since_claim(now)
	var continued: bool = gap == 1 or (gap == 2 and _save.streakSaverCharges > 0)
	if continued and gap == 2:
		_save.streakSaverCharges -= 1
	if continued and day == 1:
		_save.dailyStreakCycle = mini(_save.dailyStreakCycle + 1, config.maxCycle)
	var today := date_key(now)
	_save.lastDailyClaim = today
	_save.dailyStreak = day
	var multiplier: float = 1.0 + (_save.dailyStreakCycle - 1) * config.bonusPerCycle
	var reward := floori(config.gtp[day - 1] * multiplier)
	if day == config.extraDay:
		reward += int(config.extraGtp)
	GtpBalance.add(_save,GtpBalance.quote(_save,reward),"streak")
	if day == config.boostDay:
		_boost("streak_boost", now, config.boostMinutes, config.tap)
	if day == config.gtp.size() and _save.lastStreakSaverEarnDate != today:
		_save.streakSaverCharges = mini(_save.streakSaverCharges + 1, config.maxSavers)
		_save.lastStreakSaverEarnDate = today
	return true

func _charge(now: int) -> void:
	var interval: int = _catalog.ECONOMY.bathroomBreakIntervalMs
	var elapsed: int = now - int(_save.lastBathroomBreakGeneration)
	if elapsed < 0:
		_save.lastBathroomBreakGeneration = now
	elif elapsed >= interval:
		# Discard complete intervals beyond the cap in one analytical step.
		var limit: int = _catalog.ECONOMY.bathroomBreakMaxCharges + maxi(0, _save.paidBathroomChargeBonus)
		var gained := floori(elapsed / float(interval))
		_save.bathroomBreakCharges = mini(limit, _save.bathroomBreakCharges + gained)
		_save.lastBathroomBreakGeneration += gained * interval

func bathroom(choice: String, now: int, prod: Dictionary) -> bool:
	if choice not in ["pp", "tap_boost"] or _save.bathroomBreakCharges <= 0:
		return false
	_save.bathroomBreakCharges -= 1
	_save.bathroomBreakClaimsTotal += 1
	if choice == "pp":
		_economy.credit(IncomeModel.reward_rate(prod).mul(rules.bathroom.ppMinutes * 60))
	else:
		_boost("bathroom_tap", now, rules.bathroom.boostMinutes, rules.bathroom.tap)
	return true
