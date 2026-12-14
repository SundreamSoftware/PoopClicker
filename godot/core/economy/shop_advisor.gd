class_name ShopAdvisor
extends RefCounted
## Rank candidates using the same baseline (no combo, no Frenzy) as shopAdvisor.ts.
## Hypothetical levels do not grant milestones until an actual purchase.

var rules: ShopRules
var _model: IncomeModel
var _state: Dictionary


func _init(shop: ShopRules) -> void:
	rules = shop
	_model = shop.income
	_state = shop.save


func _project(id: String, level: int, now: int, is_generator: bool) -> Dictionary:
	var state := _state.duplicate()
	var key := "generators" if is_generator else "purchasedRunUpgrades"
	state[key] = state[key].duplicate()
	state[key][id] = level
	return _model.compute(state, now)


func generator_pps(id: String, level: int, now: int) -> Big:
	if level <= 0:
		return Big.new()
	return _project(id, level, now, true).pps.sub(_project(id, 0, now, true).pps)


func _tap_value(prod: Dictionary) -> float:
	var crit: float = 1.0 + prod.critChance * (prod.critMultiplier - 1.0)
	return prod.tapPower.num() * _model.tuning.adviceTapRate * crit


func _upgrade_value(before: Dictionary, after: Dictionary, effect: String) -> float:
	var result: float = _tap_value(after) - _tap_value(before) + (after.pps.num() - before.pps.num())
	var rate: float = _model.tuning.adviceTapRate
	match effect:
		"splash_power":
			result += after.tapPower.num() * after.splashMultiplier * rate / after.splashEveryN
		"crit_chain":
			result += after.tapPower.num() * rate * after.critChance * after.critChainChance * (after.critMultiplier - 1)
		"golden_frenzy":
			result += after.pps.num() * after.goldenFrenzySec * _model.tuning.adviceGoldenWeight
	return result


func _candidates(now: int, count: int, auto: bool) -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	var before := _model.compute(_state, now)
	var funds := Big.of(_state.currentPP)
	if not auto or _state.autoBuyPreferences.generators:
		for id: String in _model.generators:
			if not rules.lock_reason(id).is_empty():
				continue
			var cost := rules.cost(id, count)
			if auto and funds.lt(cost):
				continue
			var current := rules.level(id)
			var after := _project(id, current + count, now, true)
			var without: Big = before.pps if current == 0 else _project(id, 0, now, true).pps
			var delta: Big = after.pps.sub(without).sub(before.pps.sub(without))
			list.append({"id": id, "lane": "idle", "score": delta.num() / maxf(1e-9, cost.num())})
	if not auto or _state.autoBuyPreferences.upgrades:
		for id: String in _model.upgrades:
			if not rules.lock_reason(id).is_empty():
				continue
			var cost := rules.cost(id)
			if auto and funds.lt(cost):
				continue
			var def: Dictionary = _model.upgrades[id]
			var after := _project(id, rules.level(id) + 1, now, false)
			var delta := _upgrade_value(before, after, def.effectType)
			var lane := "idle" if def.category == "idle" else "tap"
			list.append({"id": id, "lane": lane, "score": delta / maxf(1e-9, cost.num())})
	return list


func auto_pick(now: int) -> String:
	if not _state.autoBuyUnlocked or not _state.autoBuyEnabled or Big.of(_state.currentPP).m <= 0:
		return ""
	var preferred := {"tap": "tap", "production": "idle"}.get(_state.autoBuyStrategy, "") as String
	var best: Dictionary = {}
	var fallback: Dictionary = {}
	for item: Dictionary in _candidates(now, 1, true):
		if fallback.is_empty() or item.score > fallback.score:
			fallback = item
		if item.lane == preferred and (best.is_empty() or item.score > best.score):
			best = item
	return best.get("id", fallback.get("id", ""))


func advice(now: int, count: int = 1) -> Dictionary:
	var leaders := {"tap": {}, "idle": {}, "value": {}}
	var nearest := ""
	var distance := int(_model.tuning.milestoneNear) + 1
	for item: Dictionary in _candidates(now, maxi(1, count), false):
		for lane: String in ["value", item.lane]:
			if leaders[lane].is_empty() or item.score > leaders[lane].score:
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
