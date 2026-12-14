extends SceneTree
## Thresholds, legacy round continuity, starter grant accounting and room income.

const NOW := 1_797_249_600_000
var checks := 0
var failures := 0


func _initialize() -> void:
	_thresholds()
	_world_income()
	_goals()
	_starter()
	print("Flush curve: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)


func _check(test: bool, label: String) -> void:
	checks += 1
	if not test:
		failures += 1
		printerr("FAIL ", label)


func _thresholds() -> void:
	var save := SaveSchema.fresh(NOW)
	var eco := Economy.new(save, GameCatalog.load_data())
	var prior := Big.new()
	for i: int in 252:
		var label := "Flush #%d" % (i + 1)
		var need := eco.flush_requirement()
		_check(need.gt(prior), label + " increases")
		if i < 25:
			_check(need.cmp(25000 * (1 << i)) == 0, label + " exact doubling")
		elif i < 100:
			_check(is_equal_approx(need.div(prior).num(), 1.5), label + " post-throne")
		elif i < 250:
			_check(is_equal_approx(need.div(prior).num(), 1.02), label + " post-coronation")
		else:
			var base := 25000.0 * (1 << 24) * pow(1.5, 75) * pow(1.02, 150)
			_check(is_equal_approx(need.sub(prior).num(), base * 0.02), label + " linear tail")
		save.runPPEarned = need.mul(0.99999).data()
		_check(not eco.flush_preview(NOW).canFlush and not eco.flush(NOW), label + " below goal")
		save.runPPEarned = need.data()
		var preview := eco.flush_preview(NOW)
		_check(preview.canFlush and preview.requiredPP.cmp(need) == 0, label + " preview")
		_check(preview.flushPowerGain == (12 if i == 0 else 10), label + " FP at goal")
		_check(eco.flush(NOW) and save.flushCount == i + 1, label + " perform")
		_check(save.unlockedWorlds == ["home_bathroom"], label + " no room without repairs")
		_check(Big.of(save.runPPEarned).m == 0.0, label + " clean run")
		prior = need
	save.flushCount = SaveMigration.MAX_COUNTER - 1
	var far := eco.flush_requirement()
	_check(far.gt(prior) and far.e < Big.MAX_EXPONENT and is_finite(far.num()), "finite tail")
	save.runPPEarned = Big.of("1e50000").data()
	_check(eco.flush_preview(NOW).canFlush and eco.flush_preview(NOW).flushPowerGain == IncomeModel.FP_LIMIT,
			"FP saturates even at a far-future threshold")


func _world_income() -> void:
	var save := SaveSchema.fresh(NOW)
	var eco := Economy.new(save, GameCatalog.load_data())
	save.generators.fiber_farmer = 2
	var base := eco.production(NOW)
	_check(eco.generator_pps("fiber_farmer", 2, NOW).cmp(2) == 0, "prime shopping projection")
	save.unlockedWorlds.append_array(["office_toilet", "omni_throne", "older_id", "gas_station_restroom"])
	var high := eco.production(NOW)
	_check(high.parts.world == 1.75, "highest known room, no stacking")
	_check(high.tapPower.cmp(base.tapPower.mul(1.75)) == 0, "best room affects taps")
	_check(high.pps.cmp(base.pps.mul(1.75)) == 0, "best room affects idle")
	_check(eco.generator_pps("fiber_farmer", 2, NOW).cmp(high.pps) == 0, "advisor invalidates on grant")
	save.currentWorldId = "office_toilet"
	_check(eco.production(NOW).pps.cmp(high.pps) == 0, "return trips preserve income")


func _goals() -> void:
	var save := SaveSchema.fresh(NOW)
	var eco := Economy.new(save, GameCatalog.load_data())
	var rooms := RoomCampaign.new(save, GameCatalog.load_data(), eco)
	var board := NextGoals.new(save, GameCatalog.load_data(), eco, rooms)
	save.generators.plunger_intern = 10
	eco.credit(Big.of(12500))
	rooms.sync(NOW)
	var is_world := func(goal: Dictionary) -> bool: return goal.kind == "world"
	_check(not board.list(NOW).any(is_world), "no room promise with one repair")
	save.generators.fiber_farmer = 1
	save.generators.bathroom_bard = 1
	rooms.sync(NOW)
	var targets := board.list(NOW).filter(is_world)
	_check(targets.size() == 1 and targets[0].progress == 0.5, "eligible room goal")
	eco.credit(Big.of(12500))
	_check(eco.flush(NOW), "first campaign threshold")
	rooms.sync(NOW)
	_check("office_toilet" in save.unlockedWorlds and not board.list(NOW).any(is_world),
			"granted room no longer advertised")
	eco.credit(Big.of(25000))
	var flushes := board.list(NOW).filter(func(goal: Dictionary) -> bool: return goal.kind == "flush")
	_check(flushes.size() == 1 and flushes[0].progress == 0.5, "halfway to second threshold")


func _starter() -> void:
	var old := SaveSchema.fresh(NOW)
	old.schemaVersion = 3
	for key: String in SaveSchema.V4_FIELDS:
		old.erase(key)
	old.flushPower = 3990.0
	old.flushCount = 15
	var save := SaveMigration.decode(old, NOW)
	_check(not save.is_empty() and save.legacyFlushCount == 15, "legacy offset")
	if save.is_empty():
		return
	save.firstFlushOfDayClaimedDate = Time.get_date_string_from_unix_time(NOW / 1000)
	save.activeEvent = {"type": "golden_poop"}
	var eco := Economy.new(save, GameCatalog.load_data())
	eco.credit(Big.of(25000))
	_check(eco.flush_requirement().cmp(25000) == 0, "imported current round protected")
	_check(eco.flush(NOW) and save.flushPower == 4000, "legacy prestige at 25K")
	_check(save.activeEvent == null and save.lastEventEndedAt.golden_poop == NOW, "gold cooldown")
	_check(is_equal_approx(Big.of(save.currentPP).num(), 25537.5), "spendable starting PP")
	_check(is_equal_approx(Big.of(save.lifetimePPEarned).num(), 50537.5), "lifetime credit exactly once")
	_check(eco.flush_requirement().cmp(50000) == 0, "new curve starts on following round")
	var loaded := SaveMigration.decode(save, NOW)
	_check(not loaded.is_empty() and loaded.legacyFlushCount == 15 and loaded.flushCount == 16,
			"reloading campaign does not reset threshold")
	_check(not eco.flush(NOW) and Big.of(save.runPPEarned).m == 0, "no immediate replay")
	eco.credit(Big.of(50000))
	_check(eco.buy("fiber_farmer", 1) and eco.flush(NOW), "spending earned PP retains prestige credit")
	save.flushPower = 1.0e8
	eco.credit(eco.flush_requirement())
	_check(eco.flush(NOW) and Big.of(save.currentPP).gte(eco.flush_requirement()), "oversized starter")
	_check(not eco.flush(NOW) and save.flushCount == 18, "oversized starter cannot loop")
