class_name ChestInventory
extends RefCounted
## Campaign chests are earned, then exchanged for a known decoration.
## Pre-campaign chests retain their original rolls. Both consume matching keys.

const RULES: JSON = preload("res://data/vault.json")
const TIERS := ["regular", "silver", "golden"]
const MAX_COUNTER := 9007199254740991
# Converting minutes to milliseconds must leave headroom for the current UTC timestamp.
const MAX_BANK_MINUTES := 100000000000

var rng := RandomNumberGenerator.new()
var last_reward: Dictionary = {}
var _save: Dictionary
var _catalog: Dictionary
var _economy: Economy
var _events: LiveEvents
var _idle_multiplier: float
var _vault: Dictionary


func _init(state: Dictionary, catalog: Dictionary, economy: Economy, events: LiveEvents, idle: float) -> void:
	_save = state
	_catalog = catalog
	_economy = economy
	_events = events
	_idle_multiplier = idle
	_vault = state.vault


static func fresh() -> Dictionary:
	var stars := []
	stars.resize(GameCatalog.load_data().WORLDS.size())
	stars.fill(0)
	return {
		"stars": stars,
		"spent": {"regular": 0, "silver": 0, "golden": 0},
		"equipped": {"regular": "", "silver": "", "golden": ""},
		"owned": [], "declined": [],
		"bankMinutes": 0, "bankBoost": 0,
	}


static func tier_of(id: String) -> String:
	for tier: String in TIERS:
		if id in RULES.data.items[tier]:
			return tier
	return ""


static func price(id: String) -> int:
	return RULES.data.price.get(tier_of(id), 0)


static func _counter(value: Variant) -> bool:
	return (value is int or value is float) and is_finite(value) and value >= 0 \
		and value <= MAX_COUNTER and value == floorf(value)


static func valid(value: Variant) -> bool:
	if not value is Dictionary or not value.has_all(fresh().keys()):
		return false
	if not value.owned is Array or not value.declined is Array or not value.stars is Array:
		return false
	if not value.spent is Dictionary or not value.equipped is Dictionary:
		return false
	if not _counter(value.bankMinutes) or not _counter(value.bankBoost):
		return false
	if value.bankMinutes > MAX_BANK_MINUTES or value.bankBoost > MAX_BANK_MINUTES:
		return false
	if value.stars.size() != GameCatalog.load_data().WORLDS.size():
		return false
	for score: Variant in value.stars:
		if not _counter(score) or int(score) not in [0, 2, 3]:
			return false
	var seen := {}
	var owned_count := {"regular": 0, "silver": 0, "golden": 0}
	for id: Variant in value.owned + value.declined:
		if not id is String or seen.has(id) or tier_of(id).is_empty():
			return false
		seen[id] = true
		if id in value.owned:
			owned_count[tier_of(id)] += 1
	for tier: String in TIERS:
		var count: Variant = value.spent.get(tier)
		if not _counter(count) or count > _earned(value.stars, tier) or count > owned_count[tier]:
			return false
		var active: Variant = value.equipped.get(tier)
		if not active is String or (active != "" and (active not in value.owned or tier_of(active) != tier)):
			return false
	return true


static func _earned(stars: Array, tier: String) -> int:
	var total := 0
	var chapter_size := int(RULES.data.chapterLength)
	var in_chapter := 0
	for i: int in stars.size():
		var score := int(stars[i])
		match tier:
			"regular": total += int(score >= 2)
			"silver": total += int(score == 3)
			"golden":
				in_chapter += int(score == 3)
				if (i + 1) % chapter_size == 0:
					total += int(in_chapter == chapter_size)
					in_chapter = 0
	return floori(total / float(RULES.data.silverInterval)) if tier == "silver" else total


static func _remaining(vault: Dictionary, tier: String) -> int:
	var remaining := 0
	for id: String in RULES.data.items[tier]:
		remaining += int(id not in vault.owned)
	return remaining


## Monotonic room scores encode which grants have already been processed.
## Repairing old rooms out of order or restoring a save never repeats a key.
static func grant(state: Dictionary, index: int, stars: int) -> void:
	var vault: Dictionary = state.vault
	if index < 0 or index >= vault.stars.size() or stars not in [2, 3] or stars <= vault.stars[index]:
		return
	var before: Array = vault.stars.duplicate()
	vault.stars[index] = stars
	for tier: String in TIERS:
		var total := _earned(vault.stars, tier)
		if total == _earned(before, tier) or _remaining(vault, tier) == 0:
			continue
		var interval := int(RULES.data[tier + "KeyInterval"])
		if state.inventoryKeys[tier] < MAX_COUNTER and ((tier == "regular" and total == 1) or total % interval == 0):
			state.inventoryKeys[tier] += 1


func complete(tier: String) -> bool:
	return tier in TIERS and _remaining(_vault, tier) == 0


func stock(tier: String) -> int:
	if tier not in TIERS:
		return 0
	return mini(_remaining(_vault, tier), _earned(_vault.stars, tier) - _vault.spent[tier])


func key_offer(tier: String) -> int:
	for index: int in _catalog.CHEST_SHOP_OFFERS.size():
		var offer: Dictionary = _catalog.CHEST_SHOP_OFFERS[index]
		if offer.kind == "key" and offer.tier == tier:
			return index
	return -1


func _outstanding(tier: String) -> int:
	return stock(tier) + _save.inventoryChests[tier]


func needs_key(tier: String) -> bool:
	return tier in TIERS and _outstanding(tier) > 0 and _save.inventoryKeys[tier] == 0


func can_buy(index: int) -> bool:
	if index < 0 or index >= _catalog.CHEST_SHOP_OFFERS.size():
		return false
	var offer: Dictionary = _catalog.CHEST_SHOP_OFFERS[index]
	if offer.kind not in ["chest", "key"] or offer.tier not in TIERS or _save.gtp < offer.gtpCost:
		return false
	var counts: Dictionary = _save.inventoryKeys if offer.kind == "key" else _save.inventoryChests
	return counts[offer.tier] < MAX_COUNTER


func buy(index: int) -> bool:
	if not can_buy(index): return false
	var offer: Dictionary = _catalog.CHEST_SHOP_OFFERS[index]
	var counts: Dictionary = _save.inventoryKeys if offer.kind == "key" else _save.inventoryChests
	GtpBalance.spend(_save, int(offer.gtpCost), offer.kind)
	counts[offer.tier] += 1
	return true


func surplus(tier: String) -> int:
	return maxi(0, _save.inventoryKeys[tier] - _outstanding(tier)) if tier in TIERS else 0


func exchange(tier: String) -> bool:
	if surplus(tier) == 0:
		return false
	var refund := int(_catalog.CHEST_SHOP_OFFERS[key_offer(tier)].gtpCost)
	if _save.gtp > MAX_COUNTER - refund:
		return false
	_save.inventoryKeys[tier] -= 1
	GtpBalance.add(_save,refund,"key_exchange",false)
	return true


## The same owned/declined IDs always yield the same preview. Prefer unseen
## rewards, then fill any remaining slots from previously declined choices.
func preview(tier: String) -> Array[String]:
	var options: Array[String] = []
	if stock(tier) < 1:
		return options
	for offered: bool in [false, true]:
		for id: String in RULES.data.items[tier]:
			if id not in _vault.owned and (id in _vault.declined) == offered:
				options.append(id)
				if options.size() >= RULES.data.choiceCount:
					return options
	return options


func _unlock(id: String, tier: String) -> void:
	_vault.declined.erase(id)
	_vault.owned.append(id)
	_vault.equipped[tier] = id


func choose(id: String) -> bool:
	var tier := tier_of(id)
	if tier.is_empty() or _save.activeEvent != null or _save.inventoryKeys[tier] < 1:
		return false
	var options := preview(tier)
	if id not in options:
		return false
	_save.inventoryKeys[tier] -= 1
	_vault.spent[tier] += 1
	for other: String in options:
		if other != id and other not in _vault.declined:
			_vault.declined.append(other)
	_unlock(id, tier)
	last_reward = {"kind": "decor", "tier": tier, "item": id}
	return true


func purchase(id: String) -> bool:
	var tier := tier_of(id)
	if tier.is_empty() or id not in _vault.declined or id in _vault.owned or _save.gtp < price(id):
		return false
	GtpBalance.spend(_save,price(id),"decor")
	_unlock(id, tier)
	return true


func equip(id: String) -> bool:
	var tier := tier_of(id)
	if tier.is_empty() or id not in _vault.owned:
		return false
	_vault.equipped[tier] = "" if _vault.equipped[tier] == id else id
	return true


func odds(tier: String) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	var total := 0.0
	for row: Dictionary in _catalog.CHEST_ROLLS.get(tier, []):
		rows.append(row.duplicate())
		total += row.weight
	for row: Dictionary in rows:
		row.percent = snappedf(100.0 * row.weight / total, 0.1)
		row.gtp = GtpBalance.quote(_save,row.gtp)
	return rows

static func production_reward(pps: Big, minutes: int) -> Big:
	return pps.mul(minutes * 60)

func reroll(tier: String) -> void:
	var result := _draw(odds(tier))
	_save.journey.previewTier = tier
	_save.journey.previewRoll = result


func _draw(rows: Array[Dictionary]) -> int:
	# Keep the draw on the original integer-weight distribution. Display
	# rounding must not move any probability mass to the final entry.
	var total := 0.0
	for row: Dictionary in rows: total += float(row.weight)
	var pick := rng.randf()*total
	for i: int in rows.size():
		pick -= rows[i].weight
		if pick <= 0: return i
	return rows.size()-1


func open(tier: String, now: int, prod: Dictionary) -> bool:
	if _save.activeEvent != null or not _catalog.CHEST_ROLLS.has(tier):
		return false
	if _save.inventoryChests.get(tier, 0) < 1 or _save.inventoryKeys.get(tier, 0) < 1:
		return false
	var rows := odds(tier)
	var idx: int = _save.journey.previewRoll if _save.journey.previewTier==tier else _draw(rows)
	if idx < 0 or idx >= rows.size(): return false
	var reward: Dictionary = rows[idx]
	if _save.gtp > MAX_COUNTER - reward.gtp:
		return false
	var rate := IncomeModel.reward_rate(prod)
	if rate.m == 0 and (_vault.bankMinutes > MAX_BANK_MINUTES - reward.ppMinutes \
			or _vault.bankBoost > MAX_BANK_MINUTES - reward.idleBoostMinutes):
		return false
	# Save the reserved event together with the consumed pair, before the reveal.
	if reward.goldenShower and not _events.spawn("golden_rain", now, true):
		return false
	if _save.journey.previewTier==tier: _save.journey.previewTier = ""
	_save.inventoryChests[tier] -= 1
	_save.inventoryKeys[tier] -= 1
	GtpBalance.add(_save,reward.gtp,"legacy_chest",false)
	reward.pp = production_reward(rate, reward.ppMinutes)
	reward.idleMultiplier = _idle_multiplier if reward.idleBoostMinutes > 0 else 1.0
	if rate.m == 0 and (reward.ppMinutes > 0 or reward.idleBoostMinutes > 0):
		# A legacy roll retains its value even before the first generator.
		_vault.bankMinutes += int(reward.ppMinutes)
		_vault.bankBoost += int(reward.idleBoostMinutes)
		reward.banked = true
	elif reward.ppMinutes > 0:
		_economy.credit(reward.pp)
	elif reward.idleBoostMinutes > 0:
		_apply_boost(now, reward.idleBoostMinutes)
	last_reward = reward
	return true


func _apply_boost(now: int, minutes: int) -> void:
	_save.activeBoosts.append({
		"id": "chest_idle_%d" % now, "label": "chest_idle",
		"tapMultiplier": 1, "idleMultiplier": _idle_multiplier,
		"expiresAt": now + minutes * 60_000,
	})


func claim(prod: Dictionary, now: int) -> bool:
	var rate := IncomeModel.reward_rate(prod)
	if rate.m <= 0 or (_vault.bankMinutes == 0 and _vault.bankBoost == 0):
		return false
	if _vault.bankMinutes > 0:
		_economy.credit(production_reward(rate, _vault.bankMinutes))
		_vault.bankMinutes = 0
	if _vault.bankBoost > 0:
		_apply_boost(now, _vault.bankBoost)
		_vault.bankBoost = 0
	return true
