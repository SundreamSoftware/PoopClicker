extends SceneTree
## Contract checks against 1.2.1 credit amounts. Expected values are independent
## of both GtpBalance.reward and the displayed amounts.

const NOW := 1_797_249_600_000
const DAY := 86_400_000

var _catalog: Dictionary = GameCatalog.load_data()
var _errors: Array[String] = []
var _checks := 0


func _initialize() -> void:
	for pair: Array in [[-1, 0], [0, 0], [1, 1], [2, 1], [3, 2], [5, 3], [10, 7],
			[15, 10], [25, 16], [45, 29], [65, 42], [500, 325]]:
		_expect(GtpBalance.reward(pair[0]) == pair[1], "rounding %d" % pair[0])
	_achievements()
	_missions()
	_event()
	_trial()
	_inventory()
	for error: String in _errors:
		push_error(error)
	print("Free GTP: %d checks, %d failures" % [_checks, _errors.size()])
	quit(0 if _errors.is_empty() else 1)


func _expect(condition: bool, label: String) -> void:
	_checks += 1
	if not condition:
		_errors.append(label)


func _achievements() -> void:
	var state := SaveSchema.fresh(NOW)
	state.journey.created -= 8*DAY
	state.gtp = 2000
	var collection := CollectionProgress.new(state, _catalog)
	for row: Dictionary in _catalog.ACHIEVEMENTS:
		state.achievements[row.id].completed = true
		_expect(collection.claim(row.id) and not collection.claim(row.id), "single grant " + row.id)
	_expect(state.gtp == 2000 + 3287 + 40*16, "126 individually rounded awards, no repricing of savings")


func _missions() -> void:
	var state := SaveSchema.fresh(NOW)
	state.journey.created -= 8*DAY
	var economy := Economy.new(state, _catalog)
	var calendar := ChallengeCalendar.new(state, _catalog, Progression.RULES.data, economy)
	for session: int in 3:
		state.sessionsCount += 1
		calendar.refresh(NOW, economy.production(NOW), true)
		for mission: Dictionary in state.sessionMissions.missions:
			calendar.progress(mission.metric, mission.target)
			_expect(calendar.claim_mission(mission.id) == (session < 2), "daily mission eligibility")
	_expect(state.gtp == 12 and state.sessionMissions.dailyClaimedGtp == 20,
		"two full mission sessions use the original daily quota")


func _event() -> void:
	var state := SaveSchema.fresh(NOW)
	state.journey.created -= 8*DAY
	var economy := Economy.new(state, _catalog)
	var progress := Progression.new(state, _catalog, economy)
	progress.bootstrap(NOW)
	_expect(progress.spawn_event("golden_poop", NOW), "golden event")
	var prod := economy.production(NOW)
	prod.eventRewardBonus = 0.15
	progress.events.rng.seed = 1234
	var id: String = state.activeEvent.targets[0].id
	_expect(progress.act("catch", id, NOW + 1000, prod), "golden catch")
	_expect(state.gtp == 0, "no guaranteed event GTP")


func _trial() -> void:
	# Score, current payout, saved quote, expected claim after a week boundary.
	for row: Array in [[59, 0, 0, 0], [60, 5, 5, 5], [120, 10, 10, 10], [180, 16, 16, 16],
			[240, 26, 26, 26], [60, 5, 8, 8], [240, 26, 40, 40], [60, 5, 999, 5]]:
		var state := SaveSchema.fresh(NOW)
		state.journey.created -= 8*DAY
		state.flushCount=2
		var trial := DailyTrial.new(state, _catalog.DAILY_DUMP, Progression.RULES.data)
		_expect(trial.start(NOW), "start trial")
		var run: Dictionary = state.dailyDumpState.activeRuntime
		run.score = row[0]
		_expect(trial.tick(run.endsAt, 0) and run.gtpReward == row[1], "trial preview %d" % row[0])
		run.gtpReward = row[2]
		var later := NOW + 7 * DAY
		state = SaveMigration.decode(state, later)
		trial = DailyTrial.new(state, _catalog.DAILY_DUMP, Progression.RULES.data)
		trial.restore(later)
		_expect(not trial.start(later) and state.dailyDumpState.activeRuntime.gtpReward == row[3],
			"preserve only valid trial quotes")
		_expect(trial.claim(later) and state.gtp == row[3] and not trial.claim(later),
			"single trial credit %d" % row[3])
		_expect(trial.weekly(later).score == 0 and trial.can_start(later),
			"delayed claim belongs to original week and leaves next attempt available")


func _inventory() -> void:
	var state := SaveSchema.fresh(NOW)
	state.journey.created -= 8*DAY
	var economy := Economy.new(state, _catalog)
	var progress := Progression.new(state, _catalog, economy)
	progress.bootstrap(NOW)
	var stock := progress.inventory
	state.inventoryKeys.regular = 1
	_expect(stock.exchange("regular") and state.gtp == 35, "surplus key refund at full price")
	var preview := stock.odds("regular")
	var reopened := stock.odds("regular")
	_expect(preview == reopened and preview[0].gtp == 10 and preview[4].gtp == 200
		and _catalog.CHEST_ROLLS.regular[0].gtp == 12, "fixed payouts never mutate archived catalog")
	var collection := CollectionProgress.new(state, _catalog)
	_expect(collection.buy("coffee_poop") and state.gtp == 10, "unchanged skin price")
	_expect(collection.equip("coffee_poop") and collection.skin_status("wood") == "owned"
		and collection.equip("wood") and collection.skin_status("coffee_poop") == "equipped" and collection.skin_status("wood") == "equipped",
		"material and costume stay equipped together")
	var prod := economy.production(NOW)
	prod.basePps = Big.of(1)
	prod.pps = Big.of(2)
	state.vault.bankMinutes = 10
	state.bathroomBreakCharges = 1
	_expect(stock.claim(prod, NOW) and is_equal_approx(Big.of(state.currentPP).num(), 600),
		"banked production uses underlying rate")
	_expect(progress.act("bathroom", "pp", NOW, prod) and is_equal_approx(Big.of(state.currentPP).num(), 1500),
		"bathroom prize excludes online-only perk")
