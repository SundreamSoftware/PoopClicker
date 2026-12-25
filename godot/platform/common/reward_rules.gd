class_name RewardRules
extends RefCounted

const COOLDOWN_KEYS := {
	"income_boost": "incomeBoostAt", "instant_pps": "instantPpsAt",
	"golden_spawn": "goldenSpawnAt", "event_retry": "eventRetryAt",
}

var policy: PlatformPolicy
var event_floor_ms: int

func _init(config: PlatformPolicy, event_interval: int) -> void:
	policy = config
	event_floor_ms = event_interval

func cooldown(save: Dictionary, placement: String, now: int) -> int:
	if not COOLDOWN_KEYS.has(placement):
		return 0
	var last := int(save.rewardedCooldowns[COOLDOWN_KEYS[placement]])
	return maxi(0, last + policy.boost_cooldown_ms - now)

func can_apply(save: Dictionary, placement: String, now: int) -> bool:
	if placement == "income_boost":
		# The legacy direct grant still covers both effects.
		for key: String in ["income_boost", "ad_tap"]:
			if save.journey.limits.get(key, 0) >= Journey.LIMITS[key]: return false
		if Journey.boost_in_use(save, now): return false
	if not COOLDOWN_KEYS.has(placement) or cooldown(save, placement, now) > 0:
		return false
	return not save.activeEvent or placement not in ["event_retry", "golden_spawn"]

func apply(save: Dictionary, placement: String, now: int, economy: Economy, progress: Progression) -> bool:
	if not can_apply(save, placement, now):
		return false
	match placement:
		"income_boost":
			save.journey.boostUntil = now+policy.income_duration_ms
			progress.journey.use(placement)
			progress.journey.use("ad_tap")
		"instant_pps":
			var prod := economy.production(now)
			economy.credit(prod.get("ppsBeforeStock", prod.pps).mul(policy.instant_seconds))
		"golden_spawn":
			if not progress.spawn_event("golden_rain", now):
				return false
		"event_retry":
			var floor_time := int(save.lastEventActivityAt) + event_floor_ms
			save.nextRandomEventAt = maxi(now, floor_time)
			save.nextGoldenPoopAt = maxi(int(save.nextGoldenPoopAt), floor_time)
	save.rewardedCooldowns[COOLDOWN_KEYS[placement]] = now
	return true
