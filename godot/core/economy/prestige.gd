class_name Prestige
extends RefCounted

const CURVE: JSON = preload("res://data/balance/flush_curve.json")

var _save: Dictionary
var _catalog: Dictionary
var _income: IncomeModel


func _init(state: Dictionary, catalog: Dictionary, income: IncomeModel) -> void:
	_save = state
	_catalog = catalog
	_income = income


## The migration offset keeps the ongoing legacy round at its original goal.
## The exponential tail uses decimal arithmetic even beyond binary64.
func requirement() -> Big:
	if _save.has("era"):
		return EraEconomy.requirement(_save)
	var index: int = maxi(0, _save.flushCount - _save.get("legacyFlushCount", 0))
	var base: float = _income.config.firstFlushRequirement
	var applied := 0
	for stage: Dictionary in CURVE.data.steps:
		var end := mini(index, int(stage.throughFlush) - 1)
		var rate: float = 1.02 if _save.journey.oldGoal and applied == 99 else stage.multiplier
		base *= pow(rate, end - applied)
		applied = end
		if applied == index:
			return Big.of(base)
	if _save.journey.oldGoal: return Big.of(base).mul(1.0+(index-applied)*.02)
	return Big.of(base).mul(Big.of(CURVE.data.tailMultiplier).power(mini(index-applied,60_000_000_000)))


## Keep the original power law through the configured surplus, then follow
## its tangent in log space so both value and slope match at the transition.
func _gain_factor(ratio: Big, exponent: float) -> float:
	var taper: float = CURVE.data.gainTaperRatio
	var value := ratio.num()
	if value <= taper:
		return pow(value, exponent)
	# log(ratio / taper) from the decimal parts also handles PP beyond binary64.
	var log_surplus := log(ratio.m / taper) + ratio.e * log(10.0)
	return pow(taper, exponent) * (1.0 + exponent * log_surplus)


func preview(now: int) -> Dictionary:
	var config := _income.config
	var earned := Big.of(_save.runPPEarned)
	if _save.has("era"):
		var target := requirement()
		var open := EraRules.can_advance(_save)
		var fp: float = _save.flushPower + (1.0 if open else 0.0)
		var next := _save.duplicate()
		next.flushPower = fp
		if open:
			next.flushCount += 1
		var projected := EraEconomy.multiplier(next)
		return {
			"canFlush": open and earned.gte(target), "requiredPP": target,
			"runPPEarned": earned, "flushPowerGain": 1.0 if open else 0.0,
			"firstFlushBonusApplied": false, "newFlushPower": fp,
			"newGlobalMultiplier": projected,
			"nextTapBonusPercent": projected - 1.0, "nextIdleBonusPercent": projected - 1.0
		}
	var day := Time.get_date_string_from_unix_time(floori(now / 1000.0))
	var first: bool = not _save.firstFlushOfDayClaimedDate or _save.firstFlushOfDayClaimedDate < day
	var required := requirement()
	var ratio := earned.div(required)
	var gain := 0.0
	if ratio.m > 0.0:
		# Two floors, including the first one before the daily multiplier.
		var scaled := _gain_factor(ratio, config.flushPowerExponent)
		var raw := floorf(config.flushPowerBase * minf(scaled, IncomeModel.FP_LIMIT))
		var kickoff: float = Expansion.RULES.data.starterFp if _save.flushCount == 0 and _save.journey.cycles == 0 else 1.0
		gain = maxf(1,floorf(raw*kickoff*(1.0+config.firstFlushOfDayBonus if first else 1.0)*(1.0+0.05*_save.journey.fpRanks)))
		gain = minf(gain, IncomeModel.FP_LIMIT)
	var total := minf(IncomeModel.FP_LIMIT, _save.flushPower + gain)
	var multiplier := _income.flush_multiplier(total)
	return {
		"canFlush": earned.gte(required), "requiredPP": required,
		"runPPEarned": earned, "flushPowerGain": gain, "firstFlushBonusApplied": first,
		"newFlushPower": total, "newGlobalMultiplier": multiplier,
		"nextTapBonusPercent": multiplier - 1.0, "nextIdleBonusPercent": multiplier - 1.0
	}


func perform(now: int) -> bool:
	var offer := preview(now)
	if not offer.canFlush:
		return false
	if _save.has("era"):
		if not EraRules.flush(_save): return false
		if _save.flushCount == 2 and _save.journey.starter == 0: _save.journey.starter = now
		if _save.activeEvent != null and _save.activeEvent.type == "golden_poop":
			_save.lastEventEndedAt.golden_poop = now
		_save.activeEvent = null
		return true
	_save.flushPower = offer.newFlushPower
	_save.flushCount += 1
	var j: Dictionary = _save.journey
	j.oldGoal = false
	j.bestFlush = maxi(j.bestFlush,_save.flushCount)
	j.runStart = _save.totalPlayTimeMs
	if _save.flushCount == 2 and j.starter == 0: j.starter = now
	if _save.flushCount >= 15 and int(_save.flushCount) % 10 == 5: j.bossDue = true
	if _save.flushCount >= 100 and int(_save.flushCount) % 25 == 0:
		j.titles += 1
		match _save.flushCount:
			125:
				j.third = true
				if j.cycles < 2: j.offlineRanks += 1
			150:
				j.extraSlot = true
				if not j.cycles: GtpBalance.add(_save,100,"milestone",false)
			175:
				j.tapStyle = true
				if j.cycles < 2: j.fpRanks += 1
			200:
				if not j.cycles: GtpBalance.add(_save,150,"milestone",false)
				if "void_poop" not in _save.ownedSkins: _save.ownedSkins.append("void_poop")
			250:
				j.frame = true
				if not j.cycles: GtpBalance.add(_save,250,"milestone",false)
	if offer.firstFlushBonusApplied:
		_save.firstFlushOfDayClaimedDate = Time.get_date_string_from_unix_time(floori(now / 1000.0))
	_save.currentPP = Big.new().data()
	_save.runPPEarned = Big.new().data()
	_save.generators = {"plunger_intern":1,"fiber_farmer":1}
	_save.purchasedRunUpgrades = {}
	if _save.buyMultiplierIndex==4: _save.buyMultiplierIndex=0
	_save.claimedGeneratorMilestones = {}
	Expansion.reset_run_boosts(_save)
	if _save.activeEvent != null and _save.activeEvent.type == "golden_poop":
		_save.lastEventEndedAt.golden_poop = now
	_save.activeEvent = null
	_save.sessionTapCount = 0
	_save.tutorialFlags.flush = true
	var minutes := 0
	var level := 0
	for milestone: Dictionary in _catalog.FLUSH_MILESTONES:
		if milestone.flushCount > _save.flushCount:
			continue
		if milestone.get("unlockAutoBuy", false):
			_save.autoBuyEarned = true
			_save.autoBuyUnlocked = true
		_save.permanentProductionBonus = maxf(_save.permanentProductionBonus, milestone.get("permanentProductionBonus", 0.0))
		if milestone.has("unlockSkinId") and milestone.unlockSkinId not in _save.ownedSkins:
			_save.ownedSkins.append(milestone.unlockSkinId)
		minutes = maxi(minutes, milestone.get("startBonusPpMinutes", 0))
		level = maxi(level, milestone.get("startGeneratorBonusLevel", 0))
	# Campaign progression owns all room grants, including the final throne.
	if level > 0:
		_save.generators[_income.tuning.startGenerator] = level
	if minutes > 0:
		var bonus := IncomeModel.reward_rate(_income.compute(_save, now)).mul(minutes * 60)
		# Starter funds are spendable, but must never trigger the next Flush.
		_save.currentPP = bonus.data()
		_save.lifetimePPEarned = Big.of(_save.lifetimePPEarned).add(bonus).data()
	return true
