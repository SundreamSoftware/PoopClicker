class_name GtpBalance
extends RefCounted
## Convert one free gameplay credit after its normal bonuses, caps and flooring.
## The source catalog, stored wallets, purchases and key refunds use full units.

const RULES: JSON = preload("res://data/balance/gtp.json")


static func reward(raw: int) -> int:
	if raw <= 0:
		return 0
	return maxi(int(RULES.data.minimumPositive), roundi(raw * RULES.data.freeRewardRatio))


static func quote(s: Dictionary, raw: int) -> int:
	if raw <= 0: return 0
	if maxi(s.lastActiveTimestamp,s.journey.lastTime) < s.journey.created + 7 * Expansion.DAY:
		return maxi(1, roundi(raw*Expansion.RULES.data.newPlayerRate))
	return reward(raw)


static func roll(s: Dictionary, now: int) -> void:
	var j: Dictionary = s.journey
	j.lastTime = maxi(now,j.lastTime)
	var day := floori(j.lastTime/float(Expansion.DAY))
	if j.day < day:
		j.day = day
		j.limits = {}
		j.freeGtp = 0
		j.dailyChest = 0
		j.dailyContracts = 0
		j.dailyWon = false


static func add(s: Dictionary, value: int, source: String, daily := true) -> int:
	roll(s,s.lastActiveTimestamp)
	var j: Dictionary = s.journey
	if daily:
		value = clampi(value,0,Expansion.RULES.data.dailyLimit-j.freeGtp)
		j.freeGtp += value
	s.gtp += value
	if source != "iap": s.cloudEarned += value
	j.flows[source] = j.flows.get(source,0)+value
	return value


static func spend(s: Dictionary, value: int, sink: String) -> void:
	s.gtp -= value
	s.cloudSpent += value
	var key := "spend_"+sink
	s.journey.flows[key] = s.journey.flows.get(key,0)+value


static func format_balance(value: int) -> String:
	return ("-" if value < 0 else "") + Big.of(absi(value)).fmt()
