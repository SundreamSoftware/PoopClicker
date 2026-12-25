class_name ProgressionSuite
extends RefCounted

const REFERENCE: JSON = preload("res://tests/progression_reference.json")
const DAY := 86_400_000
const HOUR := 3_600_000

var _errors: Array[String] = []
var _catalog: Dictionary = GameCatalog.load_data()
var _start: int = REFERENCE.data.start
var _state: Dictionary
var _economy: Economy
var _progress: Progression
var _prod: Dictionary

static func run() -> Array[String]:
	var suite := ProgressionSuite.new()
	suite._calendar_reference()
	suite._calendar_integrations()
	suite._daily_budget()
	suite._missions()
	suite._trials()
	suite._event_rewards()
	suite._event_transitions()
	suite._passive_progress()
	suite._collections()
	suite._inventory()
	return suite._errors

func _expect(condition: bool, label: String) -> void:
	if not condition:
		_errors.append("Progression: " + label)

func _load(state: Dictionary, now: int, best_flush: int = 2) -> void:
	_state = state
	state.journey.created = mini(state.journey.created,now-8*DAY)
	state.journey.bestFlush = maxi(state.journey.bestFlush, best_flush)
	_economy = Economy.new(_state, _catalog)
	_progress = Progression.new(_state, _catalog, _economy)
	_progress.bootstrap(now)
	_progress.events.rng.seed = 304
	_progress.inventory.rng.seed = 106
	_economy.rng.seed = 908
	_prod = _economy.production(now)

func _restart(now: int) -> void:
	var decoded: Dictionary = JSON.parse_string(JSON.stringify(_state, "", true, true))
	_load(SaveMigration.decode(decoded, now), now)

func _calendar_reference() -> void:
	for row: Dictionary in REFERENCE.data.challenges:
		var state := SaveSchema.fresh(row.now)
		state.merge(row.profile, true)
		var economy := Economy.new(state, _catalog)
		economy.combo = 20
		var calendar := ChallengeCalendar.new(state, _catalog, Progression.RULES.data, economy)
		var prod := economy.production(row.now)
		prod.pps = Big.of(row.pps)
		var goals := calendar.generate(row.now, prod)
		var excluded: Array = []
		for i: int in goals.size():
			_expect(goals[i].metric == ["taps","tap_pp","active_seconds"][i] and goals[i].target > 0, "reachable daily goal")
			excluded.append(goals[i].templateId)
		var rerolled := calendar.generate(row.now, prod, excluded)
		for i: int in rerolled.size():
			_expect(rerolled[i].templateId not in excluded, "native reroll %d / %s / %d" % [row.now, row.pps, i])
	_load(SaveSchema.fresh(_start), _start)
	_state.journey.freeGtp = 150
	var balance := 0
	for i: int in REFERENCE.data.streak.size():
		var reference: Array = REFERENCE.data.streak[i]
		balance += [2,5,10,15,20,25,50][i % 7]
		var now := _start + i * DAY
		_expect(_progress.act("streak", "", now, _prod), "claim day %d" % i)
		_expect(not _progress.act("streak", "", now, _prod), "reject duplicate streak")
		_expect(_state.dailyStreak == reference[0] and _state.dailyStreakCycle == reference[1]
			and _state.streakSaverCharges == reference[2] and _state.gtp == balance,
			"fixed streak and saver payout day %d" % i)
	_expect(not _progress.act("streak", "", _start, _prod), "streak clock rollback")

# Independent oracle for the 1.3.0 adjustment to legacy reward vectors.
static func _free_gtp(base: int) -> int:
	return maxi(1, floori((base * 65.0 + 50.0) / 100.0)) if base > 0 else 0

func _calendar_integrations() -> void:
	_load(SaveSchema.fresh(_start), _start)
	_expect(_progress.act("streak", "", _start, _prod), "claim first")
	_expect(_progress.streak_day(_start + 2 * DAY) == 2, "streak saver preview")
	_progress.act("streak", "", _start + 2 * DAY, _prod)
	_expect(_state.dailyStreak == 2 and _state.streakSaverCharges == 0, "saver spent")
	_progress.act("streak", "", _start + 4 * DAY, _prod)
	_expect(_state.dailyStreak == 1 and _state.dailyStreakCycle == 1, "break without wrap")
	_load(SaveSchema.fresh(_start), _start)
	var legacy: String = _state.dailyChallenges[0].description
	_state.dailyChallenges[0].description = legacy + ": 10"
	_restart(_start)
	_expect(_state.dailyChallenges[0].description == legacy, "restore canonical localization key")
	var first: String = _state.dailyChallenges[0].templateId
	_expect(not _progress.act("reroll", "0", _start, _prod), "no bypass of platform reward")
	_expect(_progress.reroll(0, _start) and _state.dailyChallenges[0].templateId != first, "replace one task")
	_expect(not _progress.reroll(2, _start), "one reroll per day")
	for task: Dictionary in _state.dailyChallenges:
		_progress.progress(task.metric, task.target)
	_expect(_progress.next_goals(_start)[0].kind == "claim", "claim is top goal")
	_expect(_progress.act("daily", "0", _start, _prod), "claim completed")
	_expect(_state.gtp == 15, "first daily grants 15")
	_expect(not _progress.act("daily", "0", _start, _prod), "reject duplicate daily")
	_expect(not _progress.act("daily_chest", "", _start, _prod), "chest needs three")
	_progress.tick(_start + DAY, 100, 0, _prod)
	_expect(_state.gtp == 80 and _state.dailyChallengesCompletedTotal == 3, "auto-settle 15+20+25+20")
	_expect(_state.activeBoosts.size() == 1 and _state.activeBoosts[0].expiresAt == _start + DAY + 600000,
		"event challenge boost expiry")
	_expect(_state.dailyRerollsUsed == 0 and not _state.dailyChestClaimed, "daily reset")
	var date: String = _state.dailyChallengeDate
	_progress.bootstrap(_start)
	_expect(_state.dailyChallengeDate == date, "no regeneration on rollback")
	_load(SaveSchema.fresh(_start), _start)
	_state.generators = {"plunger_intern": 10}
	_prod = _economy.production(_start)
	_progress.bootstrap(_start + 30 * DAY)
	_expect(_state.bathroomBreakCharges == 2, "two-charge maximum")
	_expect(_progress.act("bathroom", "pp", _start + 30 * DAY, _prod), "redeem bathroom idle")
	_expect(is_equal_approx(Big.of(_state.currentPP).num(), 1305 * 1.05), "15 minutes PPS with Castle Keep at best Flush 2")
	_expect(_progress.act("bathroom", "tap_boost", _start + 30 * DAY, _prod), "redeem bathroom tap")
	_progress.bootstrap(_start + 30 * DAY)
	_expect(_state.bathroomBreakCharges == 0 and _state.activeBoosts[0].tapMultiplier == 2, "no stored excess charges")
	_state.paidBathroomChargeBonus = 1
	_progress.bootstrap(_start + 30 * DAY + 12 * HOUR)
	_expect(_state.bathroomBreakCharges == 3, "extra slot from pack")

func _daily_budget() -> void:
	_load(SaveSchema.fresh(_start), _start)
	var expected := 0
	for i: int in 14:
		var now := _start + DAY * i
		_progress.bootstrap(now)
		_state.journey.freeGtp = 150
		_expect(_progress.act("streak", "", now, _prod), "daily login")
		_progress.progress("taps", 300)
		_progress.progress("tap_pp", 750)
		_progress.tick(now + 300000, 300000, 0, _prod)
		for index: int in 3:
			_expect(_progress.act("daily", str(index), now + 300000, _prod), "reachable task")
		_expect(_progress.act("daily_chest", "", now + 300000, _prod), "complete daily set")
		_expect(not _progress.act("daily_chest", "", now + 300000, _prod), "no repeated chest")
		expected += 80 + [2,5,10,15,20,25,50][i % 7]
		_expect(_state.gtp == expected and _state.journey.freeGtp == 150, "independent daily budgets")

func _missions() -> void:
	_load(SaveSchema.fresh(_start), _start)
	for i: int in 50:
		_economy.tap(_start + i)
		_progress.tap(_start + i, _prod)
	_expect(_progress.urgent_save and _progress.act("mission", "taps_50", _start, _prod), "mission from economy signals")
	_expect(_state.gtp == 1 and _state.sessionMissions.dailyClaimedGtp == 2, "mission credits and cap units")
	_restart(_start + 500)
	_expect(not _progress.act("mission", "taps_50", _start, _prod), "already claimed after reload")
	for i: int in 3:
		_state.sessionsCount += 1
		_progress.bootstrap(_start + 1000)
		_expect(_state.sessionMissions.missions[0].progress == 0, "fresh mission in new session")
		for task: Dictionary in _state.sessionMissions.missions:
			_progress.progress(task.metric, task.target)
			_progress.act("mission", task.id, _start + 1000, _prod)
	_expect(_state.gtp == 12 and _state.sessionMissions.dailyClaimedGtp == 20, "UTC session cap")
	_progress.bootstrap(_start + DAY)
	_expect(_state.sessionMissions.dailyClaimedGtp == 0, "new mission budget")

func _trials() -> void:
	for row: Dictionary in REFERENCE.data.weekly:
		_load(SaveSchema.fresh(row.now), row.now)
		_state.dailyDumpState.weeklyBestScore = row.score
		_state.dailyDumpState.weeklyBestWeekKey = row.weekKey
		var grade := _progress.weekly(row.now)
		_expect(grade.weekKey == row.weekKey and grade.tier == row.tier and grade.percentile == row.percentile,
			"ISO week and FNV local grade %s / %d" % [row.weekKey, row.score])
	for row: Dictionary in REFERENCE.data.dump:
		_load(SaveSchema.fresh(_start), _start)
		_expect(_progress.act("dump_start", "", _start, _prod), "start trial")
		_expect(not _progress.act("dump_tap", "", _start + 2000, _prod), "reject early taps")
		_restart(_start + 1000)
		_expect(_progress.act("dump_start", "", _start + 1000, _prod), "resume countdown")
		var run: Dictionary = _state.dailyDumpState.activeRuntime
		_expect(run.countdownEndsAt == _start + 3000, "countdown persists")
		var t: int = run.countdownEndsAt
		while row.gap > 0 and t < run.endsAt:
			_progress.tick(t, 0 if t == run.countdownEndsAt else row.gap, 0, _prod)
			_progress.act("dump_tap", "", t, _prod)
			t += int(row.gap)
		_progress.tick(run.endsAt, 16, 0, _prod)
		_expect(run.phase == "finished" and run.score == row.score and run.rewardTier == row.rewardTier
			and is_equal_approx(run.peakCombo, row.peakCombo), "TS trial at %d ms intervals" % row.gap)
		_expect(_state.tapCount == 0 and Big.of(_state.currentPP).m == 0, "isolated trial")
		_expect(run.gtpReward == _free_gtp(row.gtpReward), "adjusted trial tier payout")
		_restart(_start + 64000)
		_expect(_progress.act("dump_claim", "", _start + 64000, _prod) and _state.gtp == _free_gtp(row.gtpReward), "adjusted TS tier grant")
		_expect(not _progress.act("dump_claim", "", _start + 64000, _prod), "no duplicate award")
		_expect(not _progress.can_start_dump(_start + 70000), "one attempt per day")
		_expect(_progress.can_start_dump(_start + DAY), "next day")
		_expect(not _progress.can_start_dump(_start - DAY), "trial rollback")
	_load(SaveSchema.fresh(_start), _start)
	_progress.act("dump_start", "", _start, _prod)
	_expect(_progress.act("dump_abandon", "", _start + 1000, _prod), "abandon")
	_expect(not _progress.can_start_dump(_start + 8000) and _state.gtp == 0, "abandon burns attempt")
	_progress.act("dump_start", "", _start + DAY, _prod)
	_restart(_start + 2 * DAY)
	_expect(_state.dailyDumpState.activeRuntime == null and _progress.can_start_dump(_start + 2 * DAY), "overnight resume")

	var midnight := _start + 12 * HOUR
	_load(SaveSchema.fresh(midnight - 5000), midnight - 5000)
	_progress.act("dump_start", "", midnight - 5000, _prod)
	_progress.tick(midnight, 5000, 0, _prod)
	_expect(_progress.act("dump_tap", "", midnight + 100, _prod), "active run survives midnight")
	_progress.tick(midnight + 58000, 58000, 0, _prod)
	_expect(_progress.act("dump_claim", "", midnight + 58000, _prod), "midnight claim")
	_expect(not _progress.can_start_dump(midnight + 60000), "finish date used at midnight")

func _event_rewards() -> void:
	for row: Dictionary in REFERENCE.data.rewards:
		var save := SaveSchema.fresh(_start)
		save.flushCount = int(row.flushCount)
		save.generators = {"plunger_intern": 10}
		save.royalFlushLevels = {"rf_event_1": 2}
		_load(save, _start)
		_expect(_progress.spawn_event(row.id, _start), "spawn " + row.id)
		var run: Dictionary = _state.activeEvent
		var pickups := 0
		match row.id:
			"golden_poop", "golden_rain":
				pickups = 20 if row.id == "golden_rain" else 1
				for count: int in pickups:
					var time := _start + 500 + count * 250
					var id: String = run.targets[0].id
					_expect(_progress.act("catch", id, time, _prod), "catch " + row.id)
					_expect(not _progress.act("catch", id, time, _prod), "same target twice")
					if row.id == "golden_rain":
						_progress.tick(time, 250, 0, _prod)
			"mega_clog":
				for i: int in 500:
					_progress.tap(_start + i * 100, _prod)
			"plumber_inspection":
				_progress.tick(_start + 6600, 6600, 5, _prod)
				_expect(is_equal_approx(run.bandScore, 1), "perfect band")
		_progress.tick(run.endsAt, 5400, 0, _prod)
		var base: float = IncomeModel.reward_rate(_prod).num() * (3 * pickups if row.id == "golden_rain" else 45)
		if row.id == "golden_poop": base = _prod.tapPower.num() * 40
		var expected := base * (1.0 + float(_prod.eventRewardBonus) + (0.25 if save.flushCount >= 15 else 0.1 if save.flushCount >= 5 else 0.0))
		_expect(_state.activeEvent == null and _state.eventCompletions.get(row.id, 0) == 1,
			"completed event " + row.id)
		_expect(is_equal_approx(Big.of(_state.currentPP).num(), expected),
			"live event reward %s / %d" % [row.id, row.flushCount])
		_expect(_state.nextGoldenPoopAt >= run.endsAt and _state.nextRandomEventAt >= run.endsAt,
			"reschedule both lanes")
		_expect(_state.sessionMissions.missions[2].progress == 1, "event mission")

func _event_transitions() -> void:
	_load(SaveSchema.fresh(_start), _start)
	_expect(not _progress.spawn_event("mega_clog", _start), "flush requirement")
	_state.nextGoldenPoopAt = _start
	_state.nextRandomEventAt = _start
	_progress.tick(_start + 59000, 100, 0, _prod)
	_expect(_state.activeEvent == null, "global floor")
	_progress.tick(_start + 60000, 100, 0, _prod)
	_expect(_state.activeEvent.type == "golden_poop", "priority for golden when both due")
	_expect(not _progress.spawn_event("golden_rain", _start + 61000), "exclusive slot")
	_progress.tick(_start + 68000, 100, 0, _prod)
	_expect(_state.activeEvent == null and _state.gtp == 0, "timeout without payout")
	_state.lastEventEndedAt.golden_rain = _start + 68000
	_state.nextGoldenPoopAt = _start + DAY
	_state.nextRandomEventAt = _start + 128000
	_progress.tick(_start + 128000, 100, 0, _prod)
	_expect(_state.activeEvent == null and _state.nextRandomEventAt == _start + 188000, "per-event cooldown")
	_progress.tick(_start + 668000, 100, 0, _prod)
	_expect(_state.activeEvent.type == "golden_poop", "ten-minute pity")
	_load(SaveSchema.fresh(_start), _start)
	_state.flushCount = 3
	_progress.spawn_event("mega_clog", _start)
	for i: int in 499:
		_progress.tap(_start + i * 100, _prod)
	_restart(_start + 50000)
	_expect(_state.activeEvent.phase == 3 and _state.activeEvent.taps == 499, "boss phase restore")
	_progress.tap(_start + 60000, _prod)
	_progress.tick(_start + 60000, 100, 0, _prod)
	_expect(_state.clogsFailed == 1 and _state.gtp == 0, "boss timeout excludes boundary tap")
	_progress.spawn_event("plumber_inspection", _start + 61000)
	var low: int = _state.activeEvent.inspectionMin
	_progress.tick(_start + 67599, 6599, low, _prod)
	_restart(_start + 68000)
	_expect(_state.activeEvent.inspectionMin == low and _state.activeEvent.inBandMs == 6599, "CPS band restore")
	_progress.tick(_start + 73000, 100, 8, _prod)
	_expect(_state.gtp == 0 and _state.activeEvent == null, "just below 55 percent")
	_progress.spawn_event("plumber_inspection", _start + 74000)
	_expect(_state.activeEvent.inspectionMin != low, "inspection varies after reload")
	_load(SaveSchema.fresh(_start), _start)
	_progress.spawn_event("golden_rain", _start)
	_expect(_state.activeEvent.targets.size() == 3, "three initial targets")
	for i: int in 30:
		var now := _start + 100 * i
		var target_id: String = _state.activeEvent.targets[0].id
		_progress.act("catch", target_id, now, _prod)
		_progress.tick(now, 100, 0, _prod)
		if i == 9:
			_restart(now)
			_expect(_state.activeEvent.caughtCount == 10 and _state.activeEvent.targets.size() == 3,
				"restore shower positions and count")
	_expect(_state.goldenPoopsCaught == 30 and _state.activeEvent.targets.is_empty(), "thirty spawns max")
	_expect(is_equal_approx(Big.of(_state.currentPP).num(), 90 * IncomeModel.reward_rate(_prod).num()), "three seconds per target")
	var balance: int = _state.gtp
	_progress.tick(_start + 15000, 100, 0, _prod)
	_expect(_state.gtp == balance, "no second shower payout")
	_progress.spawn_event("golden_rain", _start + 16000)
	_progress.tick(_start + 30900, 100, 0, _prod)
	_progress.tick(_start + 31001, 101, 0, _prod)
	_expect(_state.activeEvent.targets.size() == 3, "falling leftovers")
	_progress.tick(_start + 36000, 100, 0, _prod)
	_expect(_state.activeEvent == null and _state.eventsCompleted == 1, "no catch no reward")

func _passive_progress() -> void:
	var save := SaveSchema.fresh(_start)
	save.flushCount = 1
	save.currentWorldId = "office_toilet"
	save.unlockedWorlds.append("office_toilet")
	_load(save, _start)
	_economy.credit(Big.of(100000))
	_expect(_economy.buy("plunger_intern", 10), "generator purchase")
	_progress.tick(_start + 100, 100, 0, _prod)
	_expect(_state.achievements.gens_total_10.completed, "generator progress from economy signal")
	_economy.tick(_start + 1100, 1000)
	_progress.tick(_start + 1100, 1000, 0, _economy.production(_start + 1100))
	_state.officeSessionMs = 1799900
	_state.lifetimePPEarned = Big.of(999999).data()
	_economy.tick(_start + 2100, 1000)
	_progress.tick(_start + 2100, 1000, 0, _economy.production(_start + 2100))
	_expect(_state.achievements.office_long_session.completed, "idle office duration")
	_expect(_state.achievements.pp_1000000.completed, "idle lifetime PP threshold")

func _collections() -> void:
	_load(SaveSchema.fresh(_start), _start, 0)
	_expect(_state.achievements.size() == 126, "all achievements")
	_expect(not _state.achievements.flush_corny.discovered, "hidden badge")
	_expect(not _progress.act("buy_skin", "coffee_poop", _start, _prod), "skin funds")
	_state.gtp = 25
	_expect(_progress.act("buy_skin", "coffee_poop", _start, _prod), "skin purchase")
	_expect(_state.gtp == 0 and _state.ownedSkins.has("wood"), "P4 alias")
	_expect(_progress.act("equip", "coffee_poop", _start, _prod)
		and _progress.skin_status("coffee_poop") == "equipped"
		and _progress.skin_status("wood") == "owned", "equip coffee only")
	_expect(_progress.act("equip", "wood", _start, _prod)
		and _progress.skin_status("wood") == "equipped"
		and _progress.skin_status("coffee_poop") == "equipped", "wood under coffee")
	_expect(not _progress.act("world", "office_toilet", _start, _prod), "world lock")
	_state.tapCount = 1000
	_state.sessionTapCount = 1000
	_state.generators = {"plunger_intern": 47, "fiber_farmer": 1, "bathroom_bard": 1}
	_progress.sync(_start)
	_state.dailyChallenges = []
	_expect(_progress.next_goals(_start)[0].kind == "milestone", "nearby generator milestone")
	_expect(_state.ownedSkins.has("corny_poop") and _state.ownedSkins.has("vampire_poop"), "automatic skins")
	_expect(_progress.act("achievement", "taps_100", _start, _prod), "claim achievement")
	_expect(not _progress.act("achievement", "taps_100", _start, _prod) and _state.gtp == 3, "reward once")
	_progress.act("equip", "corny_poop", _start, _prod)
	_economy.credit(Big.of(25000))
	_economy.flush(_start)
	_progress.sync(_start)
	_expect(_state.achievements.flush_corny.completed, "flush with Corny")
	_state.flushCount = 2
	_progress.sync(_start)
	_expect(_progress.act("world", "office_toilet", _start, _prod), "enter new world")
	_expect(_state.achievements.session_taps_1k.completed and _state.achievements.taps_100.claimed,
		"retain after reset")
	_progress.bootstrap(_start + 48 * HOUR, 48 * HOUR)
	_expect(_state.achievements.touch_grass.completed, "48-hour absence")
	# Reach every threshold through its metric, with no preset completion flags.
	_state.gtp = 100000
	for row: Dictionary in _catalog.SKINS:
		if row.unlock.type == "gtp" and row.id not in _state.ownedSkins:
			_expect(_progress.act("buy_skin", row.id, _start, _prod), "skin " + row.id)
	for row: Dictionary in _catalog.EVENTS:
		_state.eventCompletions[row.id] = 250
	for row: Dictionary in _catalog.GENERATORS:
		_state.generators[row.id] = 1000
	_state.flushCount = 9999
	_state.journey.merge({"cycles":5,"gpTotal":80,"contracts":100,"bosses":25},true)
	for i: int in 36: _state.journey.cards.append(str(i))
	for id: String in Expansion.HELPERS: _state.journey.helpers[id]=5
	for id: String in Expansion.BRANCHES: _state.journey.pipes[id]=5
	# This fixture exercises collection metrics. Room gates have dedicated coverage.
	for world: Dictionary in _catalog.WORLDS:
		if world.id not in _state.unlockedWorlds:
			_state.unlockedWorlds.append(world.id)
	_state.tapCount = 1000000000
	_state.lifetimePPEarned = Big.of(1e24).data()
	_state.highestPPS = Big.of(1e18).data()
	_state.highestCPS = 15
	_state.dailyStreak = 7
	_state.goldenPoopsCaught = 250
	_state.clogsCompleted = 250
	_state.clogsFailed = 5
	_state.dailyChallengesCompletedTotal = 60
	_state.eventsCompleted = 1000
	_state.officeSessionMs = 1800000
	_progress.events.golden_in_session = 5
	# Collection and achievements-of-achievements consume the previous snapshot.
	for i: int in 4:
		_progress.sync(_start + i)
	for row: Dictionary in _catalog.SKINS:
		_expect(row.id in _state.ownedSkins, "unlock " + row.id)
	for id: String in _state.achievements:
		_expect(_state.achievements[id].completed, "unlock achievement " + id)
	_expect(_progress.collection_percent() == 100, "full collection")
	_expect(_state.unlockedWorlds.size() == 15 and _state.achievements.collection_100.completed,
		"all worlds and no circular collection dependency")

func _inventory() -> void:
	_load(SaveSchema.fresh(_start), _start)
	_state.gtp = 418
	for i: int in 3:
		var tier: String = _catalog.CHEST_SHOP_OFFERS[i].tier
		if i == 0:
			_expect(_progress.act("chest_buy", str(i+3), _start, _prod), "buy key before chest")
			_expect(not _progress.act("chest_open", tier, _start, _prod), "requires chest")
		_expect(_progress.act("chest_buy", str(i), _start, _prod), "buy chest " + tier)
		if i != 0:
			_expect(not _progress.act("chest_open", tier, _start, _prod), "requires key " + tier)
			_expect(_progress.act("chest_buy", str(i+3), _start, _prod), "buy key " + tier)
	_expect(_state.gtp == 0 and not _progress.act("chest_buy", "0", _start, _prod), "all six prices and insufficient funds")
	_progress.spawn_event("golden_poop", _start)
	var event := (_state.activeEvent as Dictionary).duplicate(true)
	_state.journey.previewTier = "regular"
	_state.journey.previewRoll = 0
	_expect(_progress.act("chest_open", "regular", _start, _prod), "open during event")
	_expect(_state.activeEvent == event and _state.gtp == 18, "preserve event and pay reserved reward")
	_expect(not _progress.act("chest_open", "regular", _start, _prod), "still requires another pair")
	_state.activeEvent = null
	var expected := [
		[2000, 2500, 1200, 400, 100, 800, 800, 800, 500, 100, 600, 180, 20, 0],
		[2000, 2500, 1200, 400, 100, 600, 500, 500, 500, 100, 400, 800, 350, 50],
		[2000, 2500, 1200, 400, 100, 300, 300, 200, 500, 100, 0, 600, 1300, 500],
	]
	var payouts := [
		[18, 30, 45, 80, 200],
		[45, 75, 115, 200, 500],
		[110, 180, 280, 480, 1200],
	]
	for i: int in ChestInventory.TIERS.size():
		var tier: String = ChestInventory.TIERS[i]
		var rows := _progress.chest_odds(tier)
		var price := int(_catalog.CHEST_SHOP_OFFERS[i].gtpCost + _catalog.CHEST_SHOP_OFFERS[i + 3].gtpCost)
		var credits := 0
		var profitable := 0
		var samples := []
		samples.resize(rows.size())
		samples.fill(0)
		for point: int in 10_000:
			var index := ChestDrops.index_for_roll(rows, point)
			if index < 0:
				_expect(false, "unassigned roll " + tier)
				return
			samples[index] += 1
			credits += rows[index].gtp
			if rows[index].gtp > price:
				profitable += 1
		_expect(samples == expected[i], "exact odds over every possible roll " + tier)
		_expect(credits == [217_000, 545_500, 1_318_000][i], "total direct GTP over 10,000 rolls " + tier)
		_expect(profitable == 1700, "17% exceed the chest and key price " + tier)
		for index: int in rows.size():
			var row: Dictionary = rows[index]
			_expect(is_equal_approx(row.percent, expected[i][index] / 100.0), "shown odds " + tier)
			_state.inventoryChests[tier] = 1
			_state.inventoryKeys[tier] = 1
			_state.journey.previewTier = tier
			_state.journey.previewRoll = index
			if row.weight == 0:
				_expect(not _progress.inventory.open(tier), "reject impossible preview " + tier)
				_expect(_state.inventoryChests[tier] == 1 and _state.inventoryKeys[tier] == 1, "preserve pair")
				continue
			var before: int = _state.gtp
			var earned: int = _state.cloudEarned
			var keys: Dictionary = _state.inventoryKeys.duplicate()
			keys[tier] -= 1
			var stock: Dictionary = _state.journey.stock.duplicate()
			var amount := 0
			if index < 5:
				amount = payouts[i][index]
			elif index < 8:
				var slot: String = ["tap", "production", "skip"][index - 5]
				slot += str(i if index != 7 else [3, 4, 0][i])
				stock[slot] = [2, 2, 3][i]
			elif index < 10:
				var key: String = ChestInventory.TIERS[mini(i + index - 8, 2)]
				keys[key] += 2 if index == 9 and i == 2 else 1
			_expect(_progress.act("chest_open", tier, _start, _prod), "open matching tier")
			var reward := _progress.last_chest
			_expect(_state.inventoryChests[tier] == 0 and _state.inventoryKeys == keys, "net keys " + tier)
			_expect(_state.journey.stock == stock and _state.activeBoosts.is_empty(), "stored units " + tier)
			_expect(_state.gtp == before + amount and _state.cloudEarned == earned + amount, "final GTP " + tier)
			_expect(_state.journey.previewTier.is_empty() and _state.activeEvent == null, "reservation consumed")
			_expect(reward.gtp == amount and reward.jackpot == (index == 4), "receipt matches payout")
			if index >= 10:
				var rarity: String = ["common", "rare", "epic", "legendary"][index - 10]
				_expect(reward.item in ChestDrops.pool(rarity) and WardrobeCatalog.owned(_state, reward.item),
					"owned cosmetic from the correct rarity")
