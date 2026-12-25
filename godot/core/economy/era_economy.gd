class_name EraEconomy
extends RefCounted
## Isolated price book. Never mutate the shared archived catalog or change IDs.
const RULES: JSON = preload("res://data/balance/era_economy.json")
static var _pilot: Dictionary = {}


static func catalog() -> Dictionary:
	if _pilot.is_empty():
		_pilot = GameCatalog.load_data().duplicate(true)
		configure(_pilot)
	return _pilot


static func configure(data: Dictionary) -> void:
	if data.get("eraConfigured", false):
		return
	data.eraConfigured = true
	data.ECONOMY.flushPowerProductionBonus = RULES.data.perFP
	data.ECONOMY.firstFlushRequirement = RULES.data.goals[0][1]
	for generator: Dictionary in data.GENERATORS:
		var tier: Array = RULES.data.tiers[generator.id]
		generator.baseCost = tier[0]
		generator.baseProduction = tier[1]
		generator.unlockFlushCount = tier[2]
		if generator.has("unlockPP"):
			generator.unlockPP = float(tier[0]) * 0.5
	for source: Dictionary in RULES.data.generators:
		var generator := source.duplicate()
		generator.name = source.id
		generator.description = source.id + "_info"
		generator.milestones = data.GENERATORS[0].milestones.duplicate(true)
		data.GENERATORS.append(generator)
	# Every chapter ends at F100. Its PP upgrades must remain reachable
	# independently of the player's legacy room collection.
	for item: Dictionary in data.UPGRADES:
		if RULES.data.upgrades.has(item.id):
			var offer: Array = RULES.data.upgrades[item.id]
			item.baseCost = offer[0]
			item.requiresFlushCount = offer[1]
			item.erase("requiresWorldId")
	data.GENERATORS.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return Big.of(a.baseCost).lt(b.baseCost))


static func price_scale(state: Dictionary) -> float:
	return pow(RULES.data.chapterCost, EraRules.chapter(state) - 1) if state.has("era") else 1.0


static func room_count(state: Dictionary) -> int:
	if not state.has("era"):
		return state.unlockedWorlds.size()
	return mini(state.era.rooms.size(), RULES.data.maxBonusRooms)


static func prestige_factor(chapter: int) -> float:
	return pow(RULES.data.prestige, chapter - 1)


static func multiplier(state: Dictionary) -> float:
	return (1.0 + RULES.data.perFP * state.flushPower) * pow(RULES.data.flood, EraRules.floods(state)) * prestige_factor(EraRules.chapter(state))


## Geometric interpolation between design anchors keeps the requirement tied
## to gross run earnings. The player's spending never moves their target.
static func requirement(state: Dictionary) -> Big:
	var points: Array = RULES.data.goals
	var f: int = state.flushCount
	var factor := price_scale(state)
	for i: int in range(1, points.size()):
		var end: Array = points[i]
		if f > end[0]:
			continue
		var start: Array = points[i - 1]
		if f == start[0]:
			return Big.of(start[1]).mul(factor)
		if f == end[0]:
			return Big.of(end[1]).mul(factor)
		var progress: float = float(f - start[0]) / (end[0] - start[0])
		return Big.of(start[1]).mul(Big.of(end[1]).div(start[1]).power(progress)).mul(factor)
	return Big.of(points.back()[1]).mul(factor)
