extends SceneTree
## Thresholds, legacy round continuity, starter grant accounting and room income.

const NOW := 1_797_249_600_000
var checks := 0
var failures := 0


func _initialize() -> void:
	_thresholds()
	_gain_curve()
	_saved_progress()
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
			_check(is_equal_approx(need.div(prior).num(), 1.35), label + " after 25")
		elif i < 250:
			_check(is_equal_approx(need.div(prior).num(), 1.06), label + " post-coronation")
		else:
			_check(is_equal_approx(need.div(prior).num(), 1.03), label + " tail")
		save.runPPEarned = need.mul(0.99999).data()
		_check(not eco.flush_preview(NOW).canFlush and not eco.flush(NOW), label + " below goal")
		save.runPPEarned = need.data()
		var preview := eco.flush_preview(NOW)
		_check(preview.canFlush and preview.requiredPP.cmp(need) == 0, label + " preview")
		_check(preview.flushPowerGain == (18 if i == 0 else 10), label + " FP at goal")
		_check(eco.flush(NOW) and save.flushCount == i + 1, label + " perform")
		_check(save.unlockedWorlds == ["home_bathroom"], label + " room grants belong to progression sync")
		_check(Big.of(save.runPPEarned).m == 0.0, label + " clean run")
		prior = need
	save.flushCount = SaveMigration.MAX_COUNTER - 1
	var far := eco.flush_requirement()
	_check(far.gt(prior) and far.e < Big.MAX_EXPONENT and is_finite(far.num()), "finite tail")
	save.runPPEarned = far.mul(1000).data()
	var preview := eco.flush_preview(NOW)
	_check(preview.canFlush and preview.flushPowerGain == 84, "far-future logarithmic award")


func _gain_curve() -> void:
	var save := SaveSchema.fresh(NOW)
	var eco := Economy.new(save, GameCatalog.load_data())
	save.flushCount=1
	save.legacyFlushCount=1
	var day := Time.get_date_string_from_unix_time(NOW / 1000)
	# Independent decimal reference values: surplus, ordinary FP, first UTC Flush.
	for row: Array in [
		[1, 10, 12], [4, 15, 18], [99, 45, 56], [100, 45, 56], [100.01, 45, 56],
		[102, 46, 57], [125, 49, 61], [400, 66, 82], [1000, 80, 100],
		["1e305", 10_569, 13_211], ["1e309", 10_708, 13_385], ["1e50000", 1_736_575, 2_170_718]
	]:
		save.runPPEarned = eco.flush_requirement().mul(row[0]).data()
		save.firstFlushOfDayClaimedDate = day
		var regular := eco.flush_preview(NOW)
		var first := eco.flush_preview(NOW + 86_400_000)
		_check(regular.flushPowerGain == row[1] and not regular.firstFlushBonusApplied, "FP at %s×" % row[0])
		_check(first.flushPowerGain == row[2] and first.firstFlushBonusApplied, "daily FP at %s×" % row[0])
	save.runPPEarned = Big.new(1.0, Big.MAX_EXPONENT).data()
	_check(eco.flush_preview(NOW).flushPowerGain == 34_731_986_725.0, "max decimal order stays finite")
	save.flushPower = IncomeModel.FP_LIMIT
	_check(eco.flush_preview(NOW).newFlushPower == IncomeModel.FP_LIMIT, "existing FP cap retained")
	# Replay the two largest early jumps from the 1.2.1 bulk purchase trace.
	save.legacyFlushCount=0
	for row: Array in [[8, "1.4426409687206025e15", 266], [15, "1.159104e25", 537]]:
		save.flushCount = row[0]
		save.flushPower = 123.0
		save.runPPEarned = Big.of(row[1]).data()
		var offer := eco.flush_preview(NOW)
		_check(offer.flushPowerGain == row[2], "bulk run at Flush %d" % (row[0] + 1))
		_check(eco.flush(NOW) and save.flushPower == 123.0 + row[2], "award matches preview")


func _saved_progress() -> void:
	var previous := SaveSchema.fresh(NOW)
	for key: String in SaveSchema.PERK_FIELDS:
		previous.erase(key)
	previous.flushCount = 25
	previous.flushPower = 2_142_810.0
	previous.gtp = 305
	previous.ownedSkins.append("king_poop")
	previous.runPPEarned = Big.of(600_000_000_000).data()
	var save := SaveMigration.decode(previous, NOW)
	_check(not save.is_empty() and save.flushPower == previous.flushPower and save.gtp == 305,
			"earned FP and GTP survive an update")
	if save.is_empty():
		return
	var eco := Economy.new(save, GameCatalog.load_data())
	_check(eco.flush_requirement().cmp(566_231_040_000) == 0, "lower threshold on the 26th Flush")
	_check(eco.flush_preview(NOW).canFlush and save.flushCount == 25, "no automatic reset on load")
	var control := save.duplicate(true)
	var plain := Economy.new(control, GameCatalog.load_data())
	_check(plain.flush(NOW) and CollectionProgress.new(save, GameCatalog.load_data()).equip("king_poop"), "neutral and idle profiles")
	_check(eco.flush(NOW) and save.flushPower == previous.flushPower + 12, "only new FP follow new rule")
	_check(Big.of(save.currentPP).cmp(control.currentPP) == 0 and eco.production(NOW).pps.gt(plain.production(NOW).pps),
			"an idle perk boosts live production without inflating starter PP")


func _world_income() -> void:
	var save := SaveSchema.fresh(NOW)
	var eco := Economy.new(save, GameCatalog.load_data())
	save.generators.fiber_farmer = 2
	var base := eco.production(NOW)
	_check(eco.generator_pps("fiber_farmer", 2, NOW).cmp(2.9) == 0, "prime shopping projection")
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
	save.flushCount = 1
	save.legacyFlushCount = 1
	var board := NextGoals.new(save, GameCatalog.load_data(), eco, rooms)
	eco.credit(Big.of(12500))
	rooms.sync(NOW)
	var is_world := func(goal: Dictionary) -> bool: return goal.kind == "world"
	_check(rooms.status().count == 0, "next flush can unlock a room without repairs")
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
	save.flushCount = 4
	rooms.sync(NOW)
	_check(board.list(NOW).any(is_world), "next unlock even when staying at home")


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
	_check(is_equal_approx(Big.of(save.currentPP).num(), 1.5*300*Expansion.pace(17)*eco.income.flush_multiplier(4000)*1.5), "spendable starting PP")
	_check(is_equal_approx(Big.of(save.lifetimePPEarned).num(), 25000+1.5*300*Expansion.pace(17)*eco.income.flush_multiplier(4000)*1.5), "lifetime credit exactly once")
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
