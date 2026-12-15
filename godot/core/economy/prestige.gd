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
## Every stage has a bounded exponent. Past the last authored milestone each
## additional goal adds a fixed fraction of that milestone's requirement.
func requirement() -> Big:
	var index: int = maxi(0, _save.flushCount - _save.get("legacyFlushCount", 0))
	var base: float = _income.config.firstFlushRequirement
	var applied := 0
	for stage: Dictionary in CURVE.data.steps:
		var end := mini(index, int(stage.throughFlush) - 1)
		base *= pow(stage.multiplier, end - applied)
		applied = end
		if applied == index:
			return Big.of(base)
	return Big.of(base).mul(1.0 + (index - applied) * CURVE.data.linearTailPerFlush)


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
	var day := Time.get_date_string_from_unix_time(floori(now / 1000.0))
	var first: bool = not _save.firstFlushOfDayClaimedDate or _save.firstFlushOfDayClaimedDate < day
	var required := requirement()
	var ratio := earned.div(required)
	var gain := 0.0
	if ratio.m > 0.0:
		# Two floors, including the first one before the daily multiplier.
		var scaled := _gain_factor(ratio, config.flushPowerExponent)
		var raw := floorf(config.flushPowerBase * minf(scaled, IncomeModel.FP_LIMIT))
		gain = maxf(1, floorf(raw * (1.0 + config.firstFlushOfDayBonus if first else 1.0)))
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
	_save.flushPower = offer.newFlushPower
	_save.flushCount += 1
	if offer.firstFlushBonusApplied:
		_save.firstFlushOfDayClaimedDate = Time.get_date_string_from_unix_time(floori(now / 1000.0))
	_save.currentPP = Big.new().data()
	_save.runPPEarned = Big.new().data()
	_save.generators = {}
	_save.purchasedRunUpgrades = {}
	_save.claimedGeneratorMilestones = {}
	_save.activeBoosts = []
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
