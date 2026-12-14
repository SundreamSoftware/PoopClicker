class_name GtpBalance
extends RefCounted
## Convert one free gameplay credit after its normal bonuses, caps and flooring.
## The source catalog, stored wallets, purchases and key refunds use full units.

const RULES: JSON = preload("res://data/balance/gtp.json")


static func reward(raw: int) -> int:
	if raw <= 0:
		return 0
	return maxi(int(RULES.data.minimumPositive), roundi(raw * RULES.data.freeRewardRatio))
