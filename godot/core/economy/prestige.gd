class_name Prestige
extends RefCounted

var _save: Dictionary
var _catalog: Dictionary
var _income: IncomeModel


func _init(state: Dictionary, catalog: Dictionary, income: IncomeModel) -> void:
	_save = state
	_catalog = catalog
	_income = income


func preview(now: int) -> Dictionary:
	var config := _income.config
	var earned := Big.of(_save.runPPEarned)
	var day := Time.get_date_string_from_unix_time(floori(now / 1000.0))
	var first: bool = not _save.firstFlushOfDayClaimedDate or _save.firstFlushOfDayClaimedDate < day
	var ratio := earned.div(config.firstFlushRequirement)
	var gain := 0.0
	if ratio.m > 0.0:
		# Two floors, including the first one before the daily multiplier.
		# Retain the decimal exponent if the ratio exceeds a JS Number.
		var scaled: float = ratio.power(config.flushPowerExponent).num() if ratio.e > 307 else pow(ratio.num(), config.flushPowerExponent)
		var raw := floorf(config.flushPowerBase * minf(scaled, IncomeModel.FP_LIMIT))
		gain = maxf(1, floorf(raw * (1.0 + config.firstFlushOfDayBonus if first else 1.0)))
		gain = minf(gain, IncomeModel.FP_LIMIT)
	var total := minf(IncomeModel.FP_LIMIT, _save.flushPower + gain)
	var multiplier := _income.flush_multiplier(total)
	return {
		"canFlush": earned.gte(config.firstFlushRequirement),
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
	_save.activeEvent = null
	_save.sessionTapCount = 0
	_save.tutorialFlags.flush = true
	var minutes := 0
	var level := 0
	for milestone: Dictionary in _catalog.FLUSH_MILESTONES:
		if milestone.flushCount > _save.flushCount:
			continue
		if milestone.get("unlockAutoBuy", false):
			_save.autoBuyUnlocked = true
		_save.permanentProductionBonus = maxf(_save.permanentProductionBonus, milestone.get("permanentProductionBonus", 0.0))
		if milestone.has("unlockSkinId") and milestone.unlockSkinId not in _save.ownedSkins:
			_save.ownedSkins.append(milestone.unlockSkinId)
		if milestone.has("unlockWorldId") and milestone.unlockWorldId not in _save.unlockedWorlds:
			_save.unlockedWorlds.append(milestone.unlockWorldId)
		minutes = maxi(minutes, milestone.get("startBonusPpMinutes", 0))
		level = maxi(level, milestone.get("startGeneratorBonusLevel", 0))
	for world: Dictionary in _catalog.WORLDS:
		if _save.flushCount >= world.unlockFlushCount and world.id not in _save.unlockedWorlds:
			_save.unlockedWorlds.append(world.id)
	if level > 0:
		_save.generators[_income.tuning.startGenerator] = level
	if minutes > 0:
		var bonus: Big = _income.compute(_save, now).pps.mul(minutes * 60)
		_save.currentPP = bonus.data()
		_save.runPPEarned = bonus.data()
		_save.lifetimePPEarned = Big.of(_save.lifetimePPEarned).add(bonus).data()
	return true
