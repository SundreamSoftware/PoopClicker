class_name ChestDrops
extends RefCounted
## Prices, wallet conversion and progression multipliers never affect this table.
## Row order is persisted for rewarded rerolls. Change VERSION if rows move.

const RULES: JSON = preload("res://data/balance/chest_drops.json")
const VERSION := 1
const TOTAL := 10000


static func pool(rarity: String) -> Array:
	return RULES.data.pools.get(rarity, []).duplicate()


static func contains(id: String) -> bool:
	for ids: Array in RULES.data.pools.values():
		if id in ids:
			return true
	return false


static func missing(rarity: String, state: Dictionary) -> Array:
	return pool(rarity).filter(func(id: String) -> bool: return id not in state.wardrobePurchases)


static func odds(tier: String, state: Dictionary) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	if tier not in ChestInventory.TIERS:
		return rows
	var production_index := 0
	for entry: Dictionary in RULES.data[tier]:
		if entry.get("boost") == "production":
			production_index = int(entry.index)
		var row := {
			"kind": entry.kind, "tier": tier, "weight": int(entry.weight),
			"percent": entry.weight * 100.0 / TOTAL, "count": int(entry.get("count", 1)),
			"gtp": int(entry.get("gtp", 0)), "jackpot": entry.get("jackpot", false),
			"boost": entry.get("boost", ""), "index": int(entry.get("index", 0)),
			"slot": "", "minutes": 0, "keyTier": entry.get("keyTier", ""),
			"rarity": entry.get("rarity", ""), "item": "", "fallback": false,
		}
		# A complete rarity yields a single production item, retaining its odds.
		if row.kind == "cosmetic" and missing(row.rarity, state).is_empty():
			row.kind = "boost"
			row.boost = "production"
			row.index = production_index
			row.fallback = true
		if row.kind == "boost":
			row.slot = row.boost + str(row.index)
			row.minutes = roundi(Expansion.RULES.data.skipHours[row.index] * 60) \
				if row.boost == "skip" else int(Expansion.RULES.data.boostMinutes[row.index])
		rows.append(row)
	return rows


static func index_for_roll(rows: Array[Dictionary], point: int) -> int:
	if point < 0 or point >= TOTAL:
		return -1
	for i: int in rows.size():
		if point < rows[i].weight:
			return i
		point -= rows[i].weight
	return -1
