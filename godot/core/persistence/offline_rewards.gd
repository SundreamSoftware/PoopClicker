class_name OfflineRewards
extends RefCounted
## UTC milliseconds persist across process restarts. An existing unclaimed
## offer keeps its exact amount, including the production rate used at return.

static func stage(state: Dictionary, now_ms: int, production: Dictionary) -> int:
	var catalog := GameCatalog.load_data()
	var policy: Dictionary = catalog.OFFLINE_POLICY
	var start := int(state.lastActiveTimestamp)
	var away := clampi(now_ms - start, 0, policy.maximumAwayMs)
	# Move the watermark even for zero production and short absences. A clock
	# correction must never let a previously settled interval be paid again.
	state.lastActiveTimestamp = maxi(now_ms, state.lastActiveTimestamp)
	if away <= policy.minimumAwayMs or state.offlineReward != null:
		return away

	var cap := minf(policy.maximumCapHours,
		catalog.ECONOMY.offlineCapHoursBase + production.offlineCapHoursBonus)
	var capped := mini(away, int(cap * 3_600_000))
	# Only the part of Double Production inside the capped absence pays
	# an extra generator rate. Starter Pack pauses the stock timer.
	var extra_ms := 0
	for boost: Dictionary in state.activeBoosts:
		if boost.get("label") == Expansion.DOUBLE_PRODUCTION:
			var active_start := maxi(start, state.journey.starterBoost)
			extra_ms = maxi(0, mini(start + capped, boost.expiresAt) - active_start)
			break
	var earned := IncomeModel.reward_rate(production).mul((capped + extra_ms) / 1000.0).mul(Expansion.efficiency(state,now_ms))
	# The persisted selection belongs to the session that just ended.
	# Snapshot the credit once, before a player can change the profile.
	var factor := SkinPerks.combined(state, "offline")
	if factor != 1.0:
		earned = earned.mul(factor)
	if earned.gt(0):
		state.offlineReward = {"awayMs": capped, "earned": earned.data(), "atCap": capped == int(cap * 3_600_000)}
		if Big.of(production.pps).gt(state.highestPPS):
			state.highestPPS = Big.of(production.pps).data()
	return away


static func claim(state: Dictionary, doubled: bool = false) -> bool:
	if state.offlineReward == null:
		return false
	var amount := Big.of(state.offlineReward.earned)
	state.offlineReward = null
	Economy.credit_to(state, amount.mul(2) if doubled else amount)
	return true
