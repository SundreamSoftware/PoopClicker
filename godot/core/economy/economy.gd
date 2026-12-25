class_name Economy
extends RefCounted
## Owns active play. No UI, storage or external service calls.

signal bought(id: String, count: int)
signal progress(kind: String, amount: float)

var combo := 0.0
var rolling_cps := 0.0
var instant_cps := 0
var tap_state := "idle"
var frenzy_until := 0
var flush_with_corny := 0
var rng := RandomNumberGenerator.new()
var income: IncomeModel
var advisor: ShopAdvisor
var _shop: ShopRules
var _prestige: Prestige
var _save: Dictionary
var _catalog: Dictionary
var _tuning: Dictionary
var _timestamps: Array[int] = []
var _frenzy_start := 0
var _next_sample := 0
var _last_tap_at := 0
var _last_auto := 0
var _next_auto_check := 0
var _last_pps := Big.new()


func _init(save: Dictionary, catalog: Dictionary) -> void:
	_save = save
	_catalog = catalog
	income = IncomeModel.new(catalog)
	_tuning = income.tuning
	_shop = ShopRules.new(save, income)
	advisor = ShopAdvisor.new(_shop)
	_prestige = Prestige.new(save, catalog, income)


func production(now: int) -> Dictionary:
	var result := income.compute(_save, now, combo, now < frenzy_until, tap_state)
	_last_pps = result.pps
	return result


static func credit_to(state: Dictionary, amount: Big) -> void:
	if amount.m > 0:
		for key: String in ["currentPP", "runPPEarned", "lifetimePPEarned"]:
			state[key] = Big.of(state[key]).add(amount).data()


func credit(amount: Big) -> void:
	if amount.m <= 0.0:
		return
	credit_to(_save, amount)
	if _last_pps.gt(_save.highestPPS):
		_save.highestPPS = _last_pps.data()


func tap(now: int) -> Dictionary:
	_last_tap_at = now
	_timestamps.append(now)
	_sample_cps(now)
	var prod := production(now)
	combo = minf(prod.comboMax, combo + 1.0)
	_save.tutorialFlags.core = true
	var gained: Big = prod.tapPower.sub(prod.dividend)
	var splash: bool = prod.splashEveryN != null and (int(_save.tapCount) + 1) % prod.splashEveryN == 0
	if splash:
		gained = gained.add(gained.mul(prod.splashMultiplier))
	var crit: bool = rng.randf() < float(prod.critChance) or (_save.critCount == 0 and _save.tapCount >= 19)
	var chains := 0
	if crit:
		while chains < income.quality.critChainCap and prod.critChainChance > 0 and rng.randf() < prod.critChainChance:
			chains += 1
		gained = gained.mul(1+(1+chains)*(prod.critMultiplier-1))
		_save.critCount += 1 + chains
		progress.emit("crit_taps", 1.0)
	gained = gained.add(prod.dividend)
	credit(gained)
	_save.tapCount += 1
	_save.sessionTapCount += 1
	_save.highestCPS = maxf(_save.highestCPS, rolling_cps)
	progress.emit("taps", 1.0)
	progress.emit("tap_pp", gained.num())
	progress.emit("cps", rolling_cps)
	progress.emit("combo", combo)
	if rolling_cps >= prod.frenzyThreshold:
		if now >= frenzy_until:
			_frenzy_start = now
		frenzy_until = maxi(frenzy_until, now + int(_tuning.frenzyMs + prod.frenzyDurationBonus * 1000))
		progress.emit("frenzy", 1.0)
	tap_state = speed(instant_cps, tap_state)
	return {"gained": gained, "crit": crit, "critChains": chains, "splash": splash, "combo": combo, "state": tap_state}


func speed(cps: float, previous: String) -> String:
	var states: Array = _tuning.speed
	var previous_index := states.find(previous)
	for i: int in range(states.size() - 1, -1, -1):
		if cps >= _tuning.enter[i]:
			if i < previous_index and cps >= _tuning.exit[i + 1]:
				return states[i + 1]
			return states[i]
	return states[0]


# The reward window includes taps exactly one second old. For animation,
# exclude that boundary so a steady N taps per second never drives pose N+1.
func facial_cps(now: int) -> int:
	return _timestamps.size() - _timestamps.bsearch(now - int(_tuning.tapWindowMs), false)


func _sample_cps(now: int) -> void:
	while not _timestamps.is_empty() and now - _timestamps.front() > _tuning.tapWindowMs:
		_timestamps.pop_front()
	instant_cps = _timestamps.size()
	rolling_cps = rolling_cps * (1.0 - _tuning.cpsWeight) + instant_cps * _tuning.cpsWeight


func extend_frenzy(now: int) -> void:
	if now < frenzy_until:
		frenzy_until += int(production(now).goldenFrenzySec * 1000.0)


func _update_cps(start: int, now: int) -> void:
	if _next_sample <= start:
		_next_sample = start + 100
	while _next_sample <= now and (not _timestamps.is_empty() or rolling_cps > 0.0):
		_sample_cps(_next_sample)
		tap_state = speed(instant_cps, tap_state)
		_next_sample += 100
		if instant_cps == 0 and _next_sample > _last_tap_at + _tuning.tapIdleMs:
			rolling_cps = 0.0
	if _next_sample <= now:
		_next_sample += (1 + floori((now - _next_sample) / 100.0)) * 100


func tick(now: int, dt_ms: int) -> void:
	if dt_ms <= 0:
		return
	var cursor := now - dt_ms
	_update_cps(cursor, now)
	# Split at time-sensitive economic transitions. Inactive spans are one step
	# even for a 30-day simulation. Background rewards are handled separately.
	var automatic: bool = _save.autoBuyUnlocked and _save.autoBuyEnabled
	if _next_auto_check <= cursor:
		_next_auto_check = cursor + 100
	while cursor < now:
		var end := now
		var expires := maxi(_save.journey.starterBoost,_save.journey.boostUntil)
		if expires>cursor: end = mini(end,expires)
		for boost: Dictionary in _save.activeBoosts:
			if boost.expiresAt > cursor:
				end = mini(end, int(ceilf(boost.expiresAt)))
		if frenzy_until > cursor:
			end = mini(end, frenzy_until)
		var due := maxi(_next_auto_check, _last_auto + auto_interval()) if automatic else now + 1
		end = mini(end, due)
		_accrue(cursor, end - cursor)
		if end == due:
			var pick := ""
			var queue: Array = _save.journey.queue
			if Expansion.auto_level(_save) == 2 and not queue.is_empty():
				if unlocked(queue[0]): pick = queue[0]
				else: queue.pop_front()
			if pick.is_empty(): pick = advisor.auto_pick(end)
			if not pick.is_empty() and buy(pick, 1):
				if not queue.is_empty() and queue[0] == pick: queue.pop_front()
				_last_auto = end
			elif _last_pps.m == 0.0:
				# Without production no new item can become affordable in this tick.
				automatic = false
			_next_auto_check = end + 100
		cursor = end
	if frenzy_until > 0 and now >= frenzy_until:
		if frenzy_until - _frenzy_start >= _tuning.completeFrenzyMs:
			progress.emit("frenzy_complete", 1.0)
		_frenzy_start = 0
		frenzy_until = 0
	if _save.currentWorldId == "office_toilet":
		_save.officeSessionMs += dt_ms
	_save.totalPlayTimeMs += dt_ms
	_save.lastActiveTimestamp = maxi(_save.lastActiveTimestamp, now)
	for i: int in range(_save.activeBoosts.size() - 1, -1, -1):
		if _save.activeBoosts[i].expiresAt <= now:
			_save.activeBoosts.remove_at(i)


func _accrue(start: int, duration_ms: int) -> void:
	var prod := production(start)
	var seconds := duration_ms / 1000.0
	if prod.autoTaps > 0:
		var auto := IncomeModel.non_manual_tap(prod).mul(seconds*prod.autoTaps)
		credit(auto)
		progress.emit("tap_pp",auto.num())
	if prod.pps.m > 0.0:
		var amount: Big = prod.pps.mul(seconds)
		if prod.comboGenBonus > 0 and combo >= income.quality.comboGenThreshold:
			var boosted := clampf((combo - income.quality.comboGenThreshold) / prod.comboDecay, 0.0, seconds)
			amount = prod.pps.mul(boosted).add(prod.pps.div(1.0 + prod.comboGenBonus).mul(seconds - boosted))
		credit(amount)
		progress.emit("idle_pp", amount.num())
	combo = maxf(0.0, combo - prod.comboDecay * seconds)


func buy(id: String, count: int = 0) -> bool:
	if count < 0 or not unlocked(id):
		return false
	if income.royal.has(id):
		var gtp_cost := roundi(cost(id).num())
		if _save.gtp < gtp_cost:
			return false
		GtpBalance.spend(_save,gtp_cost,"royal")
		_save.royalFlushLevels[id] = level(id) + 1
		if id == _catalog.AUTO_BUY_SPEED_NODE_ID:
			_save.autoBuySpeedLevel = level(id)
		return true
	var generator := income.generators.has(id)
	if generator:
		count = _shop.affordable_quantity(id, count if count > 0 else quantity(id))
		if count == 0:
			return false
	else:
		count = clampi(count, 1, int(income.upgrades[id].maxLevel) - level(id))
	var price := cost(id, count)
	var balance := Big.of(_save.currentPP)
	if balance.lt(price) or price.m <= 0.0:
		return false
	_save.currentPP = balance.sub(price).data()
	if generator:
		_save.generators[id] = level(id) + count
		if _save.has("era") and id not in _save.era.generators:
			_save.era.generators.append(id)
		_save.tutorialFlags.generators = true
		_claim_milestones(id)
		bought.emit(id,count)
		progress.emit("generator_levels", float(count))
		progress.emit("generator_level", float(level(id)))
	else:
		_save.purchasedRunUpgrades[id] = level(id) + count
		progress.emit("upgrades", float(count))
	progress.emit("spend_pp", price.num())
	return true


func _claim_milestones(id: String) -> void:
	var levels: Array = []
	for item: Dictionary in income.generators[id].milestones:
		if level(id) >= item.level:
			levels.append(int(item.level))
	if not levels.is_empty():
		_save.claimedGeneratorMilestones[id] = levels


func buy_auto() -> bool:
	var level_now := Expansion.auto_level(_save)
	if level_now >= 2: return false
	var price: int = Expansion.RULES.data.autoCosts[level_now]
	if _save.gtp < price: return false
	GtpBalance.spend(_save,price,"auto")
	_save.journey.auto = level_now+1
	_save.autoBuyEarned = true
	_save.autoBuyUnlocked = true
	_save.autoBuyEnabled = true
	return true


func set_auto_strategy(id: String) -> bool:
	if id not in _catalog.AUTO_BUY_STRATEGIES:
		return false
	_save.autoBuyStrategy = id
	return true


func auto_interval() -> int:
	var settings: Dictionary = _catalog.AUTO_BUY
	var speed_level := maxi(_save.autoBuySpeedLevel, level(_catalog.AUTO_BUY_SPEED_NODE_ID))
	speed_level = clampi(speed_level, 0, settings.maxSpeedLevel)
	return maxi(settings.minIntervalMs, settings.baseIntervalMs - speed_level * settings.intervalStepMs)


func flush_requirement() -> Big:
	return _prestige.requirement()


func flush_preview(now: int) -> Dictionary:
	return _prestige.preview(now)


func flush(now: int) -> bool:
	if not _prestige.perform(now):
		return false
	if _save.has("era"): frenzy_until = 0
	var costume: String = _save.wardrobe[1] if _save.wardrobe[0] else _save.equippedCostumeId
	if costume == "corny_poop":
		flush_with_corny += 1
	combo = 0.0
	progress.emit("flush", 1.0)
	return true


func cost(id: String, count: int = 1) -> Big:
	return _shop.cost(id, count)


func level(id: String) -> int:
	return _shop.level(id)


func upgrade_quantity(id: String, index: int) -> int:
	return _shop.upgrade_quantity(id, index)


func quantity(id: String) -> int:
	return _shop.quantity(id)


func lock_reason(id: String) -> String:
	return _shop.lock_reason(id)


func unlocked(id: String) -> bool:
	return lock_reason(id).is_empty()


func milestone(id: String) -> Dictionary:
	return _shop.milestone(id)


func visible_generators() -> Array:
	return _shop.visible_generators()


func visible_upgrades() -> Dictionary:
	return _shop.visible_upgrades()


func generator_pps(id: String, at_level: int, now: int) -> Big:
	return advisor.generator_pps(id, at_level, now)


func quick_picks(now: int) -> Array[Dictionary]:
	return advisor.quick_picks(now)


func advice(now: int, count: int = 1) -> Dictionary:
	return advisor.advice(now, count)


func badge(id: String, tips: Dictionary) -> String:
	if tips.recommendedId == id:
		return "MILESTONE" if tips.milestoneId == id else "RECOMMENDED"
	if tips.bestValueId == id:
		return "BEST_VALUE"
	if tips.bestTapId == id:
		return "BEST_TAP"
	if tips.bestIdleId == id:
		return "BEST_IDLE"
	return "MILESTONE" if tips.milestoneId == id else ""


func archetypes() -> Dictionary:
	var scores := {}
	for group: String in _catalog.ARCHETYPE_UPGRADE_IDS:
		var score := 0
		for id: String in _catalog.ARCHETYPE_UPGRADE_IDS[group]:
			score += maxi(0, level(id))
		scores[group] = score
	return scores
