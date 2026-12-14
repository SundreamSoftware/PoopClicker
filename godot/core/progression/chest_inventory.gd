class_name ChestInventory
extends RefCounted
## The odds preview and the actual roll use the same rows, in source order.

var rng := RandomNumberGenerator.new()
var last_reward: Dictionary = {}
var _save: Dictionary
var _catalog: Dictionary
var _economy: Economy
var _events: LiveEvents
var _idle_multiplier: float

func _init(state: Dictionary, catalog: Dictionary, economy: Economy, events: LiveEvents, idle: float) -> void:
	_save = state
	_catalog = catalog
	_economy = economy
	_events = events
	_idle_multiplier = idle

func buy(index: int) -> bool:
	if index < 0 or index >= _catalog.CHEST_SHOP_OFFERS.size():
		return false
	var offer: Dictionary = _catalog.CHEST_SHOP_OFFERS[index]
	if _save.gtp < offer.gtpCost:
		return false
	var items: Dictionary = _save.inventoryChests if offer.kind == "chest" else _save.inventoryKeys
	_save.gtp -= offer.gtpCost
	items[offer.tier] += 1
	return true

func odds(tier: String) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	var total := 0.0
	for row: Dictionary in _catalog.CHEST_ROLLS.get(tier, []):
		rows.append(row.duplicate())
		total += row.weight
	for row: Dictionary in rows:
		row.percent = snappedf(100.0 * row.weight / total, 0.1)
	return rows

static func production_reward(pps: Big, minutes: int) -> Big:
	return pps.mul(minutes * 60)

func open(tier: String, now: int, prod: Dictionary) -> bool:
	if _save.activeEvent != null or not _catalog.CHEST_ROLLS.has(tier):
		return false
	if _save.inventoryChests.get(tier, 0) < 1 or _save.inventoryKeys.get(tier, 0) < 1:
		return false
	var rows := odds(tier)
	var pick := rng.randf() * 100.0
	var reward: Dictionary = rows.back()
	for row: Dictionary in rows:
		pick -= row.percent
		if pick <= 0:
			reward = row
			break
	# Save the reserved event together with the consumed pair, before the reveal.
	if reward.goldenShower and not _events.spawn("golden_rain", now, true):
		return false
	_save.inventoryChests[tier] -= 1
	_save.inventoryKeys[tier] -= 1
	_save.gtp += reward.gtp
	reward.pp = production_reward(prod.pps, reward.ppMinutes)
	reward.idleMultiplier = _idle_multiplier if reward.idleBoostMinutes > 0 else 1.0
	if reward.ppMinutes > 0:
		_economy.credit(reward.pp)
	if reward.idleBoostMinutes > 0:
		_save.activeBoosts.append({
			"id": "chest_idle_%d" % now, "label": "chest_idle",
			"tapMultiplier": 1, "idleMultiplier": _idle_multiplier,
			"expiresAt": now + reward.idleBoostMinutes * 60_000,
		})
	last_reward = reward
	return true
