class_name ShopAdvisor
extends RefCounted
## Rank candidates using the same baseline (no combo, no Frenzy) as shopAdvisor.ts.
## Hypothetical levels do not grant milestones until an actual purchase.

var rules: ShopRules
var _model: IncomeModel
var _state: Dictionary
var _stock: Array = []
var _baseline: Dictionary
var _projection: Dictionary
var _without: Dictionary
var _levels: Dictionary


func _init(shop: ShopRules) -> void:
	rules = shop
	_model = shop.income
	_state = shop.save


# All shop previews in one revision share the original rates. Keep a deep
# copy of the economic inputs because the mutable save changes in place.
func _prepare(now: int) -> void:
	var active := []
	for boost: Dictionary in _state.activeBoosts:
		if boost.expiresAt > now and not Expansion.stock_paused(_state, boost, now):
			active.append(boost)
	var stock := [_state.generators, _state.claimedGeneratorMilestones,
		_state.purchasedRunUpgrades, _state.royalFlushLevels, _state.unlockedWorlds,
		_state.flushPower, _state.paidProductionMultiplier, _state.permanentProductionBonus,
		Expansion.rate(_state,now),_state.journey.team,_state.journey.helpers,_state.journey.perks,_state.achievements, _state.get("skinPerk", ""), _state.get("equippedCostumeId", ""), _state.get("equippedAccessoryId", ""), active]
	if _state.has("era"):
		stock.append_array([EraEconomy.multiplier(_state), EraEconomy.room_count(_state)])
	if _stock == stock:
		return
	_stock = stock.duplicate(true)
	_projection = {"rates": {}}
	_baseline = _model.compute(_state, now, 0.0, false, "idle", _projection)
	_without = {}
	_levels = {}


func _project_upgrade(def: Dictionary, now: int) -> Dictionary:
	var state := _state.duplicate()
	state.purchasedRunUpgrades = state.purchasedRunUpgrades.duplicate()
	state.purchasedRunUpgrades[def.id] = rules.level(def.id) + 1
	# Shop valuations always use zero combo and inactive Frenzy.
	var affects_idle: bool = def.effectType in [
		"idle_multiplier", "generator_production", "global_production", "best_gen_amp", "room_yield"]
	return _model.compute(state, now, 0.0, false, "idle", {}, null if affects_idle else IncomeModel.reward_rate(_baseline))


func _at_level(id: String, level: int) -> Big:
	if level <= 0:
		return Big.new()
	var current := rules.level(id)
	var rates: Dictionary = _projection.rates.duplicate()
	if not _without.has(id):
		rates.erase(id)
		_without[id] = IncomeModel.reward_rate(_baseline) if current == 0 else _model.aggregate(rates, _baseline.bestGenAmp)
		_levels[id] = {current: _online_gain(IncomeModel.reward_rate(_baseline).sub(_without[id]))}
	if not _levels[id].has(level):
		rates[id] = _model.generator_rate(_state, id, level, _projection.factors)
		var total := _model.aggregate(rates, _baseline.bestGenAmp)
		# Retain only the current level and last requested projection per item.
		_levels[id] = {current: _levels[id][current], level: _online_gain(total.sub(_without[id]))}
	return _levels[id][level]


func _online_gain(delta: Big) -> Big:
	var factor := SkinPerks.combined(_state, "idle")
	if _baseline.has("ppsBeforeStock"): factor *= 2.0
	return delta if factor == 1.0 else delta.mul(factor)


func generator_pps(id: String, level: int, now: int) -> Big:
	_prepare(now)
	return _at_level(id, level)


## Keep values and scores decimal all the way through the comparison.
## Two prices above e308 must never tie just because their projections do.
func _tap_value(prod: Dictionary) -> Big:
	var crit: float = 1.0 + prod.critChance * (prod.critMultiplier - 1.0)
	return Big.of(prod.tapPower).mul(_model.tuning.adviceTapRate * crit)


func _upgrade_value(before: Dictionary, after: Dictionary, effect: String) -> Big:
	var result := _tap_value(after).sub(_tap_value(before)).add(after.pps.sub(before.pps))
	var rate: float = _model.tuning.adviceTapRate
	match effect:
		"splash_power":
			result = result.add(after.tapPower.mul(after.splashMultiplier * rate / after.splashEveryN))
		"crit_chain":
			result = result.add(after.tapPower.mul(rate * after.critChance * after.critChainChance * (after.critMultiplier - 1)))
		"golden_frenzy":
			result = result.add(after.pps.mul(after.goldenFrenzySec * _model.tuning.adviceGoldenWeight))
	return result


func _candidates(now: int, count: int, auto: bool) -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	_prepare(now)
	var funds := Big.of(_state.currentPP)
	if not auto or _state.autoBuyPreferences.generators:
		for id: String in _model.generators:
			if not rules.lock_reason(id).is_empty():
				continue
			var cost := rules.cost(id, count)
			if auto and funds.lt(cost):
				continue
			var current := rules.level(id)
			var delta := _at_level(id, current + count).sub(_at_level(id, current))
			list.append({"id": id, "lane": "idle", "score": delta.div(cost)})
	if not auto or (_state.autoBuyPreferences.upgrades and Expansion.auto_level(_state) != 1):
		for id: String in _model.upgrades:
			if not rules.lock_reason(id).is_empty():
				continue
			var cost := rules.cost(id)
			if auto and funds.lt(cost):
				continue
			var def: Dictionary = _model.upgrades[id]
			var after := _project_upgrade(def, now)
			var delta := _upgrade_value(_baseline, after, def.effectType)
			var lane := "idle" if def.category == "idle" else "tap"
			list.append({"id": id, "lane": lane, "score": delta.div(cost)})
	return list


func auto_pick(now: int) -> String:
	if not _state.autoBuyUnlocked or not _state.autoBuyEnabled or Big.of(_state.currentPP).m <= 0:
		return ""
	var preferred := {"tap": "tap", "production": "idle"}.get(_state.autoBuyStrategy, "") as String
	var best: Dictionary = {}
	var fallback: Dictionary = {}
	for item: Dictionary in _candidates(now, 1, true):
		if fallback.is_empty() or item.score.gt(fallback.score):
			fallback = item
		if item.lane == preferred and (best.is_empty() or item.score.gt(best.score)):
			best = item
	return best.get("id", fallback.get("id", ""))


func advice(now: int, count: int = 1) -> Dictionary:
	var leaders := {"tap": {}, "idle": {}, "value": {}}
	var nearest := ""
	var distance := int(_model.tuning.milestoneNear) + 1
	for item: Dictionary in _candidates(now, maxi(1, count), false):
		for lane: String in ["value", item.lane]:
			if leaders[lane].is_empty() or item.score.gt(leaders[lane].score):
				leaders[lane] = item
		var milestone := rules.milestone(item.id)
		if not milestone.is_empty():
			var remaining: int = milestone.level - rules.level(item.id)
			if remaining < distance:
				distance = remaining
				nearest = item.id
	var best: String = leaders.value.get("id", "")
	return {
		"bestValueId": best, "bestTapId": leaders.tap.get("id", ""),
		"bestIdleId": leaders.idle.get("id", ""), "milestoneId": nearest,
		"recommendedId": nearest if distance <= _model.tuning.milestonePriority else best
	}


func quick_picks(now: int) -> Array[Dictionary]:
	var tips := advice(now)
	var picks: Array[Dictionary] = []
	var seen: Array[String] = [""]
	for hint: Array in [[tips.recommendedId, "recommended"], [tips.milestoneId, "milestone"],
			[tips.bestTapId, "tap"], [tips.bestIdleId, "idle"]]:
		var id: String = hint[0]
		if id not in seen:
			seen.append(id)
			var kind := "generator" if _model.generators.has(id) else "upgrade"
			picks.append({"kind": kind, "id": id, "reason": hint[1]})
	return picks
