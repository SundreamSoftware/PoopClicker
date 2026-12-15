class_name DailyTrial
extends RefCounted
## Daily Dump keeps a separate combo, taps and countdown. A saved deadline is
## authoritative across process restarts. A player can resume, never restart.

var _save: Dictionary
var _config: Dictionary
var _rules: Dictionary

func _init(state: Dictionary, config: Dictionary, rules: Dictionary) -> void:
	_save = state
	_config = config
	_rules = rules

static func week_key(now: int) -> String:
	# Thursday determines the ISO year and week, including New Year boundaries.
	var unix_day := floori(now / 86_400_000.0)
	var thursday := unix_day + 3 - posmod(unix_day + 3, 7)
	var year: int = Time.get_date_dict_from_unix_time(thursday * 86400).year
	var start := Time.get_unix_time_from_datetime_string("%04d-01-01T00:00:00" % year)
	var week := 1 + floori((thursday - start / 86400.0) / 7.0)
	return "%04d-W%02d" % [year, week]

func weekly(now: int) -> Dictionary:
	var key := week_key(now)
	var result: Dictionary = _save.dailyDumpState
	var score: int = result.weeklyBestScore if result.weeklyBestWeekKey == key else 0
	var config: Dictionary = _rules.weekly
	var jitter: float = ((ChallengeCalendar.hash_seed(key) % 10000) / 10000.0 - 0.5) * config.jitter
	var normalized := 1.0 - exp(-float(score) / config.curve)
	var percentile := clampi(roundi((normalized + jitter) * 100), 1, 99)
	var tier := "Wood"
	var minimum := 0
	for name: String in config.tiers:
		var threshold: int = config.tiers[name]
		if percentile >= threshold and threshold >= minimum:
			minimum = threshold
			tier = name
	return {"weekKey": key, "score": score, "percentile": percentile, "tier": tier}

func tier(score: int) -> Dictionary:
	var level := "none"
	var next: Variant = null
	var threshold := 0
	var remaining := 0
	for key: String in _config.tiers:
		var target: int = _config.tiers[key]
		if score >= target and target > threshold:
			level = key
			threshold = target
		elif score < target and (next == null or target - score < remaining):
			remaining = target - score
			next = key
	return {"current": level, "next": next, "remaining": remaining}

func can_start(now: int) -> bool:
	if maxi(_save.flushCount,_save.journey.bestFlush)<2 and _save.dailyDumpState.activeRuntime==null: return false
	var state: Dictionary = _save.dailyDumpState
	if state.activeRuntime != null and state.activeRuntime.phase == "finished":
		return false # Claim the previous prize before starting another run.
	var today := ChallengeCalendar.date_key(now)
	if state.lastPlayedDate == null or state.lastPlayedDate < today:
		return true
	return state.lastPlayedDate == today and state.activeRuntime != null and not state.rewardClaimed

func restore(now: int) -> void:
	var state: Dictionary = _save.dailyDumpState
	var today := ChallengeCalendar.date_key(now)
	if state.activeRuntime == null:
		return
	var finished: bool = state.activeRuntime.phase == "finished"
	if state.rewardClaimed or (not finished and state.lastPlayedDate != null and state.lastPlayedDate < today):
		state.activeRuntime = null
		return
	if state.lastPlayedDate == null:
		state.lastPlayedDate = today
	if finished:
		_set_reward(state.activeRuntime, true)
		return
	state.activeRuntime.merge({"tapTimestamps": [], "rollingCps": 0})
	tick(now, 0)

func _set_reward(run: Dictionary, preserve_quote: bool) -> void:
	# A finished pre-1.3 trial already quoted its full reward. Keep it only
	# when it matches the score and the old catalog exactly.
	run.rewardTier = tier(run.score).current
	var raw: int = _config.rewards[run.rewardTier]
	if not preserve_quote or run.gtpReward != raw:
		run.gtpReward = GtpBalance.quote(_save,raw)

func start(now: int) -> bool:
	if not can_start(now):
		return false
	var state: Dictionary = _save.dailyDumpState
	if state.activeRuntime != null and state.lastPlayedDate == ChallengeCalendar.date_key(now):
		return true
	state.lastPlayedDate = ChallengeCalendar.date_key(now)
	state.rewardClaimed = false
	state.lastScore = 0
	state.lastTier = "none"
	var start_time: int = now + _config.countdownMs
	state.activeRuntime = {
		"startedAt": now, "phase": "countdown", "countdownEndsAt": start_time,
		"endsAt": start_time + _config.durationMs, "score": 0, "taps": 0,
		"combo": 0.0, "peakCombo": 0.0, "rollingCps": 0, "tapTimestamps": [],
		"rewardTier": "none", "gtpReward": 0,
	}
	return true

func tick(now: int, elapsed: int) -> bool:
	var state: Dictionary = _save.dailyDumpState
	if state.activeRuntime == null:
		return false
	var run: Dictionary = state.activeRuntime
	if run.phase == "countdown" and now >= run.countdownEndsAt:
		run.phase = "running"
		run.endsAt = run.countdownEndsAt + _config.durationMs
	if run.phase != "running":
		return false
	while not run.tapTimestamps.is_empty() and now - run.tapTimestamps[0] > 1000:
		run.tapTimestamps.pop_front()
	run.rollingCps = run.tapTimestamps.size()
	run.combo = maxf(0, run.combo - _rules.dumpDecayPerSecond * elapsed / 1000.0)
	if now < run.endsAt:
		return false
	run.phase = "finished"
	state.lastPlayedDate = ChallengeCalendar.date_key(now)
	_set_reward(run, false)
	return true

func tap(now: int) -> bool:
	tick(now, 0)
	if _save.dailyDumpState.activeRuntime == null:
		return false
	var run: Dictionary = _save.dailyDumpState.activeRuntime
	if run.phase != "running" or now < run.countdownEndsAt:
		return false
	run.combo = minf(_config.maxCombo, run.combo + 1)
	run.peakCombo = maxf(run.peakCombo, run.combo)
	run.score += floori(_config.pointsPerTap * (1.0 + run.combo * _config.comboBonusPerStack))
	run.taps += 1
	run.tapTimestamps.append(now)
	run.rollingCps = run.tapTimestamps.size()
	return true

func claim(now: int) -> bool:
	var state: Dictionary = _save.dailyDumpState
	if state.activeRuntime == null or state.rewardClaimed or state.activeRuntime.phase != "finished":
		return false
	var run: Dictionary = state.activeRuntime
	_set_reward(run, true)
	var key := week_key(run.endsAt if run.endsAt > 0 else now)
	var score: int = run.score
	GtpBalance.add(_save,run.gtpReward,"dump")
	state.weeklyBestScore = maxi(score, state.weeklyBestScore if key == state.weeklyBestWeekKey else 0)
	state.weeklyBestWeekKey = key
	state.bestScore = maxi(score, state.bestScore)
	state.lastScore = score
	state.lastTier = run.rewardTier
	state.rewardClaimed = true
	state.activeRuntime = null
	return true

func abandon() -> bool:
	var state: Dictionary = _save.dailyDumpState
	if state.activeRuntime == null or state.activeRuntime.phase == "finished":
		return false
	state.rewardClaimed = true
	state.activeRuntime = null
	return true
