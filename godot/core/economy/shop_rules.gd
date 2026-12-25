class_name ShopRules
extends RefCounted
## Pure quotes and eligibility shared by the UI, automated and manual purchases.

var income: IncomeModel
var save: Dictionary


func _init(state: Dictionary, model: IncomeModel) -> void:
	save = state
	income = model


static func series(base: Big, growth: float, start: int, count: int) -> Big:
	if count <= 0:
		return Big.new()
	var ratio := Big.new(growth)
	var first := base if start <= 0 else base.mul(ratio.power(start))
	if absf(growth - 1.0) < 1e-9:
		return first.mul(count)
	return first.mul(ratio.power(count).sub(1)).div(growth - 1.0)


static func affordable(funds: Big, base: Big, growth: float, start: int, limit: int) -> int:
	if funds.m <= 0.0 or base.m <= 0.0:
		return 0
	var low := 0
	var high := mini(limit, 1)
	while high < limit and series(base, growth, start, high).lte(funds):
		low = high
		high = mini(limit, high * 2)
	while low < high:
		var mid := (low + high + 1) >> 1
		if series(base, growth, start, mid).lte(funds):
			low = mid
		else:
			high = mid - 1
	return low


func level(id: String) -> int:
	if income.generators.has(id):
		return save.generators.get(id, 0)
	if income.upgrades.has(id):
		return save.purchasedRunUpgrades.get(id, 0)
	return save.royalFlushLevels.get(id, 0)


func _base(def: Dictionary) -> Big:
	var base := Big.of(def.baseCost)
	if def.has("milestones"):
		base = base.mul(Expansion.discount(save))
	return base.mul(EraEconomy.price_scale(save)) if save.has("era") else base


func cost(id: String, count: int = 1) -> Big:
	var current := level(id)
	if income.generators.has(id):
		var def: Dictionary = income.generators[id]
		return series(_base(def), def.costGrowth, current, count)
	if income.upgrades.has(id):
		var def: Dictionary = income.upgrades[id]
		var first := _base(def).mul(Big.of(def.costGrowth).power(current))
		if count <= 1: return first
		return series(_base(def), def.costGrowth, current, count)
	if income.royal.has(id):
		var def: Dictionary = income.royal[id]
		return Big.new(floorf(def.baseCost * pow(def.costGrowth, current)))
	return Big.new()


func affordable_quantity(id: String, limit: int) -> int:
	var def: Dictionary = income.generators[id]
	return affordable(Big.of(save.currentPP), _base(def), def.costGrowth,
		level(id), mini(limit, income.tuning.maxBulk))


# Upgrades are capped, unlike generators. A MAX quote must use the same
# arithmetic as the debit, including exact single-level boundary prices.
func upgrade_quantity(id: String, index: int) -> int:
	var remaining := maxi(1, int(income.upgrades[id].maxLevel) - level(id))
	if index >= 0 and index < income.config.buyMultipliers.size():
		return mini(remaining, income.config.buyMultipliers[index])
	var funds := Big.of(save.currentPP)
	var low := 1
	var high := remaining
	while low < high:
		var mid := ceili((low + high) / 2.0)
		if funds.gte(cost(id, mid)): low = mid
		else: high = mid - 1
	return low


func quantity(id: String) -> int:
	if not income.generators.has(id):
		return 1
	var index: int = save.buyMultiplierIndex
	if index==4 and level("run_bulk")>0:
		var next := milestone(id)
		return maxi(1,int(next.level)-level(id)) if next else 1
	if index >= 0 and index < income.config.buyMultipliers.size():
		return int(income.config.buyMultipliers[index])
	return maxi(1, affordable_quantity(id, income.tuning.maxBulk))


func lock_reason(id: String) -> String:
	if income.generators.has(id):
		var def: Dictionary = income.generators[id]
		if def.has("chapter") and (not save.has("era") or def.chapter != EraRules.chapter(save)):
			return "chapter_locked"
		if def.has("pipeBranch") and (save.journey.cycles == 0 or save.journey.pipes.get(Expansion.BRANCHES[int(def.pipeBranch)],0) == 0): return "pipe_locked"
		if save.flushCount < def.get("unlockFlushCount", 0):
			return "flush_locked"
		if def.has("unlockPP") and level(id) == 0:
			if Big.of(save.currentPP).lt(def.unlockPP) and Big.of(save.lifetimePPEarned).lt(def.unlockPP):
				return "pp_locked"
	elif income.upgrades.has(id):
		var def: Dictionary = income.upgrades[id]
		if maxi(save.journey.bestFlush,save.flushCount)<1: return "first_flush"
		if level(id) >= def.maxLevel:
			return "maxed"
		if save.flushCount < def.get("requiresFlushCount", 0):
			return "flush_locked"
		if def.has("requiresWorldId") and def.requiresWorldId not in save.unlockedWorlds:
			return "world_locked"
		if def.has("requiresUpgradeId") and level(def.requiresUpgradeId) <= 0:
			return "upgrade_locked"
		if def.has("requiresAchievementId") and not save.achievements.get(def.requiresAchievementId, {}).get("completed", false):
			return "achievement_locked"
	elif income.royal.has(id):
		var def: Dictionary = income.royal[id]
		if level(id) >= def.maxLevel:
			return "maxed"
		if maxi(save.journey.bestFlush,save.flushCount) < maxi(10,def.unlockFlushCount):
			return "flush_locked"
		for required: String in def.requires:
			if level(required) <= 0:
				return "requires"
	else:
		return "missing"
	return ""


func milestone(id: String) -> Dictionary:
	if income.generators.has(id):
		var current := level(id)
		for item: Dictionary in income.generators[id].milestones:
			if current < item.level:
				return {"level": int(item.level), "multiplier": item.productionMultiplier}
	return {}


func visible_generators() -> Array:
	var result := []
	var limit: int = save.flushCount + income.tuning.flushLookahead
	if save.has("era"):
		limit = mini(limit, EraRules.END[EraRules.chapter(save) - 1])
	for def: Dictionary in income.generators.values():
		if def.has("chapter") and (not save.has("era") or def.chapter != EraRules.chapter(save)):
			continue
		if def.has("pipeBranch") and not save.journey.cycles: continue
		if def.get("unlockFlushCount", 0) <= limit:
			result.append(def)
	return result


func visible_upgrades() -> Dictionary:
	var groups := {"tap": [], "combo": [], "crit": [], "idle": []}
	var next: Dictionary = {}
	var limit: int = EraRules.END[EraRules.chapter(save) - 1] if save.has("era") else 0x7fffffff
	for def: Dictionary in income.upgrades.values():
		var count: int = def.get("requiresFlushCount", 0)
		if count > save.flushCount and count <= limit and (next.is_empty() or count < next.requiresFlushCount):
			next = def
	for def: Dictionary in income.upgrades.values():
		if def.get("requiresFlushCount", 0) > limit: continue
		if def.get("requiresFlushCount", 0) <= save.flushCount + income.tuning.flushLookahead or def == next:
			var group: String = "crit" if def.category == "critical" else def.category
			groups[group].append(def)
	return groups
