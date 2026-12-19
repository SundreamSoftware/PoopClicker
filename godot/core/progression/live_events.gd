class_name LiveEvents
extends RefCounted
## Two independent foreground deadlines, one exclusive event slot.
## Saved targets retain their birth coordinates so suspend never resets a fall.

const GOLD: JSON = preload("res://data/balance/gold.json")

signal resolved(id: String, success: bool, gtp: int, pp: Big)

var golden_in_session := 0
var rng := RandomNumberGenerator.new()
var last_result: Dictionary = {}
var field_available := true
var _save: Dictionary
var _catalog: Dictionary
var _economy: Economy
var _calendar: ChallengeCalendar
var _schedule: Dictionary
var _shower: Dictionary
var _definitions: Dictionary = {}

func _init(state: Dictionary, catalog: Dictionary, economy: Economy, calendar: ChallengeCalendar) -> void:
	_save = state
	_catalog = catalog
	_economy = economy
	_calendar = calendar
	_schedule = catalog.EVENT_SCHEDULER
	_shower = catalog.GOLDEN_SHOWER
	for definition: Dictionary in catalog.EVENTS:
		_definitions[definition.id] = definition
	# Keep the generated TypeScript catalog intact for other sessions and fixtures.
	_definitions.golden_poop = _definitions.golden_poop.duplicate()
	_definitions.golden_poop.durationMs = int(GOLD.data.singleDurationMs)

static func rain_percent(caught: int, legacy: bool = false) -> int:
	if legacy and caught > 0:
		return 100
	var percent := 0
	for step: Dictionary in GOLD.data.rainSteps:
		if caught < step.caught:
			break
		percent = int(step.percent)
	return percent

static func rain_goal(caught: int, legacy: bool = false) -> int:
	if legacy:
		return 1 if caught == 0 else 0
	for step: Dictionary in GOLD.data.rainSteps:
		if caught < step.caught:
			return int(step.caught)
	return 0

static func single_distance(fraction: float) -> float:
	var t := clampf(fraction, 0.0, 1.0)
	return lerpf(t, t * t, GOLD.data.singleAcceleration)

func _gold_ready() -> int:
	if not _save.lastEventEndedAt.has("golden_poop"):
		return 0
	return int(_save.lastEventEndedAt.golden_poop) + int(_definitions.golden_poop.cooldownMs)

func _next(now: int) -> int:
	return now + rng.randi_range(_schedule.minIntervalMs, _schedule.maxIntervalMs)

func _schedule_event(now: int) -> void:
	var elapsed: int = now - int(_save.lastEventActivityAt)
	if elapsed < _schedule.minIntervalMs:
		return
	if now >= _gold_ready() and (now >= _save.nextGoldenPoopAt or elapsed >= _schedule.pityMs):
		spawn("golden_poop", now)
		return
	if now < _save.nextRandomEventAt:
		return
	var choices: Array[String] = []
	for row: Dictionary in _catalog.EVENTS:
		if row.type == "mega_clog" and _save.journey.bestFlush>=15: continue
		if row.type == "golden_poop" or _save.flushCount < row.minFlushCount:
			continue
		if now - _save.lastEventEndedAt.get(row.id, 0) >= row.cooldownMs:
			choices.append(row.id)
	if choices.is_empty():
		_save.nextRandomEventAt = now + _schedule.minIntervalMs
	else:
		spawn(choices[rng.randi_range(0, choices.size() - 1)], now)

func _runtime(definition: Dictionary, now: int) -> Dictionary:
	var count: int = definition.get("tapTarget", 0)
	if definition.type == "plumber_inspection":
		count = 0
	return {
		"defId": definition.id, "type": definition.type, "startedAt": now,
		"endsAt": now + definition.durationMs, "taps": 0, "tapTarget": count,
		"completed": false, "failed": false, "rewardClaimed": false,
		"caughtCount": 0, "spawnedCount": 0, "targets": [],
		"phase": 1, "phaseTapTarget": ceili(float(count) / _calendar.rules.bossPhases),
		"inBandMs": 0, "lastCpsSampleAt": now, "bandScore": 0.0,
	}

func restore(now: int) -> void:
	if _save.nextRandomEventAt <= 0:
		_save.nextRandomEventAt = _next(now)
	if _save.activeEvent == null:
		return
	var run: Dictionary = _save.activeEvent
	if not _definitions.has(run.defId) or run.rewardClaimed or run.failed:
		_save.activeEvent = null
		return
	var definition: Dictionary = _definitions[run.defId]
	run.merge(_runtime(definition, run.startedAt))
	run.type = definition.type
	if run.type == "golden_poop":
		# Older runs had an eight-second clock. Preserve the fraction left,
		# including when the playfield was already covered at the checkpoint.
		var old_duration: int = run.endsAt - run.startedAt
		if old_duration > definition.durationMs:
			var at := mini(run.endsAt, maxi(run.startedAt, run.get("fieldCoveredAt", now)))
			var fraction := float(at - run.startedAt) / old_duration
			run.startedAt = at - roundi(fraction * definition.durationMs)
			run.endsAt = run.startedAt + definition.durationMs
		for target: Dictionary in run.targets:
			target.bornAt = run.startedAt
			target.expiresAt = run.endsAt
	if not run.has("fieldCoveredAt"):
		_place_targets(run, now)

func _place_targets(run: Dictionary, now: int) -> void:
	match run.type:
		"golden_poop":
			if run.targets.is_empty() and now < run.endsAt:
				run.spawnedCount = 1
				run.targets.append(_target(run.startedAt, 0, run.endsAt - run.startedAt))
			for target: Dictionary in run.targets:
				_move_single(target, now)
		"golden_rain":
			_update_shower(run, now)
		"mega_clog":
			_phase(run)

## Only the event clock pauses. Save the original timestamp once so an
## interrupted reveal, repeated navigation and restore all resume identically.
func set_field_available(available: bool, now: int) -> void:
	field_available = available
	if _save.activeEvent == null:
		return
	var run: Dictionary = _save.activeEvent
	if not available:
		if not run.has("fieldCoveredAt"):
			run.fieldCoveredAt = now
		return
	if not run.has("fieldCoveredAt"):
		return
	var delay := now - int(run.fieldCoveredAt)
	run.erase("fieldCoveredAt")
	run.startedAt += delay
	run.endsAt += delay
	run.lastCpsSampleAt += delay
	for target: Dictionary in run.targets:
		target.bornAt += delay
		if target.has("expiresAt"):
			target.expiresAt += delay
	_place_targets(run, now)

func spawn(id: String, now: int, wait_for_reveal: bool = false) -> bool:
	if _save.activeEvent != null or not _definitions.has(id):
		return false
	var definition: Dictionary = _definitions[id]
	if id == "golden_poop" and now < _gold_ready():
		return false
	if _save.flushCount < definition.minFlushCount:
		return false
	var run := _runtime(definition, now)
	run.costume = _save.equippedCostumeId
	run.accessory = _save.equippedAccessoryId
	run.skinPerk = _save.get("skinPerk", "")
	if wait_for_reveal or not field_available:
		run.fieldCoveredAt = now
	else:
		_place_targets(run, now)
	_save.activeEvent = run
	_save.lastEventActivityAt = now
	_save.tutorialFlags.events = true
	return true

func _target(now: int, index: int, lifetime: int) -> Dictionary:
	var x := 12.0 + fmod(index * 17 + rng.randf() * 40, 76)
	var y := -8.0 - rng.randf() * 12
	return {
		"id": "golden_%d_%d" % [now, index], "kind": "golden",
		"x": x, "y": y, "originX": x, "originY": y,
		"vx": (rng.randf() - 0.5) * 0.012, "vy": 0.034 + rng.randf() * 0.006,
		"bornAt": now, "expiresAt": now + lifetime, "caught": false,
		"frame": rng.randi_range(1, _shower.frameCount),
	}

func _move_single(target: Dictionary, now: int) -> void:
	var duration := maxi(1, target.expiresAt - target.bornAt)
	var fraction := float(now - target.bornAt) / duration
	target.y = lerpf(target.originY, _shower.despawnY, single_distance(fraction))

func _move(target: Dictionary, now: int) -> void:
	var elapsed := maxi(0, now - int(target.bornAt))
	target.x = clampf(target.originX + target.vx * elapsed, 4, 92)
	target.y = target.originY + target.vy * elapsed

func _update_shower(run: Dictionary, now: int) -> void:
	var targets: Array = run.targets
	for i: int in range(targets.size() - 1, -1, -1):
		_move(targets[i], now)
		if targets[i].get("caught", false) or targets[i].y >= _shower.despawnY:
			targets.remove_at(i)
	# Remaining targets stay catchable after the deadline until they leave.
	if now >= run.endsAt:
		return
	while targets.size() < _shower.maxLive and run.spawnedCount < _shower.totalSpawns:
		targets.append(_target(now, run.spawnedCount, _shower.targetLifeMs))
		run.spawnedCount += 1

func _phase(run: Dictionary) -> void:
	var phase_size := maxi(1, run.phaseTapTarget)
	run.phase = mini(_calendar.rules.bossPhases, 1 + floori(run.taps / float(phase_size)))

func boss_tap(now: int, prod: Dictionary) -> void:
	if _save.activeEvent == null or _save.activeEvent.has("fieldCoveredAt"):
		return
	var run: Dictionary = _save.activeEvent
	if run.type != "mega_clog" or now >= run.endsAt or now < run.startedAt:
		return
	run.taps += 1
	_phase(run)
	if run.taps >= run.tapTarget:
		_finish(run, true, now, prod)

func catch_target(id: String, now: int, prod: Dictionary) -> bool:
	if _save.activeEvent == null or _save.activeEvent.has("fieldCoveredAt"):
		return false
	var run: Dictionary = _save.activeEvent
	if run.type not in ["golden_rain", "golden_poop"] or now < run.startedAt:
		return false
	for i: int in run.targets.size():
		var target: Dictionary = run.targets[i]
		if target.id != id or target.get("caught", false):
			continue
		if run.type == "golden_rain":
			_move(target, now)
			if target.y >= _shower.despawnY:
				return false
		elif now >= run.endsAt:
			return false
		run.targets.remove_at(i)
		run.caughtCount += 1
		run.taps += 1
		_calendar.progress("golden_poops", 1)
		golden_in_session += 1
		_save.goldenPoopsCaught += 1
		_save.lastGoldenPoopAt = now
		_economy.extend_frenzy(now)
		if run.type == "golden_rain":
			var tap: Big = prod.get("baseTapPower", prod.tapPower)
			var payout := tap.mul(_shower.catchTapMultiplier)
			_economy.credit(payout)
			# Receipt only. Already paid pickups are never credited on resolution.
			run.caughtPP = Big.of(run.get("caughtPP", 0)).add(payout).data()
		else:
			_finish(run, true, now, prod)
		return true
	return false

func tick(now: int, elapsed: int, cps: float, prod: Dictionary) -> void:
	if _save.activeEvent == null:
		if _save.journey.bossDue and spawn("mega_clog",now):
			_save.journey.bossDue = false
			return
		_schedule_event(now)
		return
	var run: Dictionary = _save.activeEvent
	if run.has("fieldCoveredAt"):
		return
	match run.type:
		"golden_rain":
			_update_shower(run, now)
			if now >= run.endsAt and run.targets.is_empty():
				_finish(run, run.caughtCount > 0, now, prod)
		"golden_poop":
			var magnet := Expansion.helper(_save,"magnet")+int(_save.royalFlushLevels.get("rf_magnet",0))
			var auto_at := int(run.endsAt)-350-300*magnet
			if maxi(_save.flushCount,_save.journey.bestFlush)>=3 and now>=auto_at and now<run.endsAt and not run.targets.is_empty():
				catch_target(run.targets[0].id,now,prod)
			elif now >= run.endsAt:
				_finish(run, false, now, prod)
			else:
				for target: Dictionary in run.targets:
					_move_single(target, now)
		"mega_clog":
			if now >= run.endsAt or run.taps >= run.tapTarget:
				_finish(run, run.taps >= run.tapTarget, now, prod)
		"plumber_inspection":
			var band: Dictionary = _calendar.rules.plumber
			var until := mini(now, run.endsAt)
			var sample := maxi(0, until - maxi(run.lastCpsSampleAt, now - elapsed))
			if cps >= band.minCps and cps <= band.maxCps:
				run.inBandMs += sample
			run.lastCpsSampleAt = maxi(run.lastCpsSampleAt, until)
			run.bandScore = minf(1, float(run.inBandMs) / maxi(1, until - run.startedAt))
			if now >= run.endsAt:
				_finish(run, run.bandScore >= band.ratio, now, prod)

func _finish(run: Dictionary, success: bool, now: int, prod: Dictionary) -> void:
	var id: String = run.defId
	var pp := Big.of(0)
	var gtp := 0
	var percent := 100 if success else 0
	if success:
		var row: Dictionary = _definitions[id]
		var bonus := 0.0
		for milestone: Dictionary in _catalog.FLUSH_MILESTONES:
			if milestone.flushCount <= _save.flushCount:
				bonus = maxf(bonus, milestone.get("eventBonusPercent", 0))
		var multiplier: float = 1.0 + prod.eventRewardBonus + bonus
		if id == "golden_rain":
			# One cumulative payout. Earlier catches were already credited separately.
			percent = rain_percent(run.caughtCount, run.get("legacyPayout", false))
			multiplier *= percent * 0.01
		pp = IncomeModel.reward_rate(prod).mul(row.rewardPpMinutes * 60).mul(multiplier)
		# A change of appearance or perk mid-event must not reprice its prize.
		var factor := SkinPerks.stacked(_save, "event", run.get("skinPerk", ""), run.get("costume", ""), run.get("accessory", ""))
		if factor != 1.0:
			pp = pp.mul(factor)
		gtp = GtpBalance.quote(_save,floori(row.rewardGtp * multiplier))
		_economy.credit(pp)
		gtp = GtpBalance.add(_save,gtp,"event")
		_save.eventsCompleted += 1
		_save.eventCompletions[id] = _save.eventCompletions.get(id, 0) + 1
		_calendar.progress("events", 1)
		if id == "mega_clog":
			_save.clogsCompleted += 1
			_calendar.progress("clogs", 1)
	elif id == "mega_clog":
		_save.clogsFailed += 1
	last_result = {
		"id": id, "taps": run.taps, "target": run.tapTarget,
		"caught": run.caughtCount, "caughtPP": Big.of(run.get("caughtPP", 0)),
		"bandScore": run.bandScore, "bonusPercent": percent,
	}
	_save.activeEvent = null
	_save.lastEventEndedAt[id] = now
	_save.nextGoldenPoopAt = maxi(_next(now), _gold_ready())
	_save.nextRandomEventAt = _next(now)
	_save.lastEventActivityAt = now
	resolved.emit(id, success, gtp, pp)
