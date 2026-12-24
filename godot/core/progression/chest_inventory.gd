class_name ChestInventory
extends RefCounted
## Campaign chests draw decorations. Inventory chests draw from ChestDrops.
## Both consume a matching key and commit the reward before the reveal.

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
var _idle_multiplier: float
var _vault: Dictionary


func _init(state: Dictionary, catalog: Dictionary, economy: Economy, idle: float) -> void:
	_save = state
	_catalog = catalog
	_economy = economy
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


func _unlock(id: String) -> void:
	_vault.declined.erase(id)
	_vault.owned.append(id)


func open_vault(tier: String) -> bool:
	if tier not in TIERS or _save.activeEvent != null or _save.inventoryKeys[tier] < 1:
		return false
	var options := preview(tier)
	if options.is_empty():
		return false
	var id := options[rng.randi_range(0, options.size() - 1)]
	_save.inventoryKeys[tier] -= 1
	_vault.spent[tier] += 1
	for other: String in options:
		if other != id and other not in _vault.declined:
			_vault.declined.append(other)
	_unlock(id)
	last_reward = {"kind": "decor", "tier": tier, "item": id}
	return true


func purchase(id: String) -> bool:
	var tier := tier_of(id)
	if tier.is_empty() or id not in _vault.declined or id in _vault.owned or _save.gtp < price(id):
		return false
	GtpBalance.spend(_save,price(id),"decor")
	_unlock(id)
	_vault.equipped[tier] = id
	return true


func equip(id: String) -> bool:
	var tier := tier_of(id)
	if tier.is_empty() or id not in _vault.owned:
		return false
	_vault.equipped[tier] = "" if _vault.equipped[tier] == id else id
	return true


func odds(tier: String) -> Array[Dictionary]:
	return ChestDrops.odds(tier, _save)


static func production_reward(pps: Big, minutes: int) -> Big:
	return pps.mul(minutes * 60)


func reroll(tier: String) -> void:
	if tier not in TIERS:
		return
	_save.journey.previewTier = tier
	_save.journey.previewRoll = _draw(odds(tier))


func _draw(rows: Array[Dictionary]) -> int:
	return ChestDrops.index_for_roll(rows, rng.randi_range(0, ChestDrops.TOTAL - 1))


func _grant(reward: Dictionary) -> bool:
	match reward.kind:
		"gtp":
			if _save.gtp > MAX_COUNTER - reward.gtp or _save.cloudEarned > MAX_COUNTER - reward.gtp:
				return false
			if _save.journey.flows.get("chest", 0) > Expansion.MAX_JOURNEY_COUNTER - reward.gtp:
				return false
			GtpBalance.add(_save, reward.gtp, "chest", false)
		"boost":
			return Journey.grant_item(_save, reward.slot, reward.count)
		"key":
			# The opening key has already been checked and will be consumed below.
			var spent := int(reward.keyTier == reward.tier)
			if _save.inventoryKeys[reward.keyTier] - spent > MAX_COUNTER - reward.count:
				return false
			_save.inventoryKeys[reward.keyTier] += reward.count
		"cosmetic":
			var choices := ChestDrops.missing(reward.rarity, _save)
			if choices.is_empty():
				return false
			reward.item = choices[rng.randi_range(0, choices.size() - 1)]
			_save.wardrobePurchases.append(reward.item)
		_:
			return false
	return true


func open(tier: String) -> bool:
	if tier not in TIERS or _save.activeEvent != null:
		return false
	if _save.inventoryChests[tier] < 1 or _save.inventoryKeys[tier] < 1:
		return false
	var rows := odds(tier)
	var reserved: bool = _save.journey.previewTier == tier
	var index: int = _save.journey.previewRoll if reserved else _draw(rows)
	if index < 0 or index >= rows.size() or rows[index].weight <= 0:
		return false
	if not _grant(rows[index]):
		return false
	if reserved:
		_save.journey.previewTier = ""
		_save.journey.previewRoll = 0
	_save.inventoryChests[tier] -= 1
	_save.inventoryKeys[tier] -= 1
	last_reward = rows[index]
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
