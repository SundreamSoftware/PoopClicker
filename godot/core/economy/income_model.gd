class_name IncomeModel
extends RefCounted
## Pure calculations used by both the live game and hypothetical shop previews.
## In each category, stack additive modifiers in reference catalog order.

const INTERACTION: JSON = preload("res://data/balance/interaction.json")
const FP_LIMIT := 1.0e240
# Bound only the binary64 projections of pathological imported boost stacks.
# The idle and tap currencies keep the excess in a separate decimal factor.
const BOOST_DISPLAY_LIMIT := 1.0e32

var config: Dictionary
var quality: Dictionary
var tuning: Dictionary = INTERACTION.data
var worlds: Dictionary[String, float] = {}
var generators: Dictionary[String, Dictionary] = {}
var upgrades: Dictionary[String, Dictionary] = {}
var royal: Dictionary[String, Dictionary] = {}
var _achievement_bonuses: Dictionary[String, Dictionary] = {}


func _init(catalog: Dictionary) -> void:
	config = catalog.ECONOMY
	quality = catalog.QUALITY
	for def: Dictionary in catalog.WORLDS:
		worlds[def.id] = def.get("productionBonus", 0.0)
	for def: Dictionary in catalog.GENERATORS:
		generators[def.id] = def
	for def: Dictionary in catalog.UPGRADES:
		upgrades[def.id] = def
	for def: Dictionary in catalog.ROYAL_FLUSH_NODES:
		royal[def.id] = def
	for def: Dictionary in catalog.ACHIEVEMENTS:
		if def.get("permanentBonus") is Dictionary:
			_achievement_bonuses[def.id] = def.permanentBonus


func flush_multiplier(fp: float) -> float:
	var threshold: float = config.flushPowerSoftCapStart
	var per_point: float = config.flushPowerProductionBonus
	if fp <= 0.0 or not is_finite(fp):
		return 1.0
	if fp <= threshold:
		return 1.0 + fp * per_point
	var linear := minf(2000.0,fp) - threshold
	var tail := maxf(0,fp-2000)
	return 1.0 + threshold * per_point + linear * Expansion.RULES.data.postCap + Expansion.RULES.data.sqrtScale * (sqrt(2000+tail) - sqrt(2000))


## Ownership determines the multiplier. Replaying a room never downgrades it.
func world_bonus(unlocked: Array) -> float:
	var best := 0.0
	for id: String in unlocked:
		best = maxf(best, worlds.get(id, 0.0))
	return best


func _stack(totals: Dictionary, definitions: Dictionary, levels: Dictionary) -> void:
	for id: String in definitions:
		var level: int = levels.get(id, 0)
		if level > 0:
			var def: Dictionary = definitions[id]
			totals[def.effectType] = totals.get(def.effectType, 0.0) + level * def.effectValue


func _effects(state: Dictionary) -> Dictionary:
	var totals: Dictionary = {}
	_stack(totals, upgrades, state.purchasedRunUpgrades)
	_stack(totals, royal, state.royalFlushLevels)
	for id: String in _achievement_bonuses:
		if state.achievements.get(id, {}).get("claimed", false):
			var bonus: Dictionary = _achievement_bonuses[id]
			totals[bonus.type] = totals.get(bonus.type, 0.0) + bonus.value
	return totals


func generator_rate(state: Dictionary, id: String, level: int, factors: Array[Big]) -> Big:
	if level <= 0:
		return Big.new()
	var def: Dictionary = generators[id]
	var multiplier := 1.0
	var claimed: Array = state.claimedGeneratorMilestones.get(id, [])
	for item: Dictionary in def.milestones:
		if item.level <= level and (int(item.level) in claimed or float(item.level) in claimed):
			multiplier *= item.productionMultiplier
	var rate := Big.of(def.baseProduction).mul(level).mul(factors[0])
	return rate.mul(multiplier).mul(factors[1]).mul(factors[2])


func aggregate(rates: Dictionary, best_bonus: float) -> Big:
	var best := Big.new()
	var pps := Big.new()
	for id: String in generators:
		if not rates.has(id):
			continue
		var rate: Big = rates[id]
		pps = pps.add(rate)
		if rate.gt(best):
			best = rate
	if best_bonus > 0.0:
		pps = pps.add(best.mul(best_bonus))
	return pps


func _idle(state: Dictionary, totals: Dictionary, global: Big, combo: float, frenzy: bool,
		projection: Dictionary) -> Big:
	var rates := {}
	var factors: Array[Big] = [
		Big.new(1.0 + totals.get("generator_production", 0.0)),
		Big.new(1.0 + totals.get("idle_multiplier", 0.0)),
		global
	]
	for id: String in generators:
		var level: int = state.generators.get(id, 0)
		if level > 0:
			rates[id] = generator_rate(state, id, level, factors)
	var pps := aggregate(rates, totals.get("best_gen_amp", 0.0))
	if not projection.is_empty():
		projection.factors = factors
		projection.rates = rates
	if frenzy and totals.has("frenzy_idle"):
		pps = pps.mul(1.0 + totals.frenzy_idle)
	if combo >= quality.comboGenThreshold and totals.has("combo_gen"):
		pps = pps.mul(1.0 + totals.combo_gen)
	return pps


## Time-equivalent prizes and the prestige starter grant use the underlying
## rate. Offline production accounts separately for the active stock interval.
static func reward_rate(production: Dictionary) -> Big:
	return Big.of(production.get("basePps", production.pps))


static func non_manual_tap(production: Dictionary) -> Big:
	return Big.of(production.get("nonManualTapPower", production.tapPower))


func compute(state: Dictionary, now: int, combo: float = 0.0, frenzy: bool = false,
		tap_state: String = "idle", projection: Dictionary = {}, unchanged_pps: Big = null) -> Dictionary:
	var fx := _effects(state)
	var tap_boost := 1.0
	var idle_boost := 1.0
	var double_tap := false
	var double_production := false
	var excess_tap: Big
	var excess_idle: Big
	for boost: Dictionary in state.activeBoosts:
		if boost.expiresAt > now and not Expansion.stock_paused(state, boost, now):
			# Stock boosts are applied after all cross-source calculations.
			match boost.get("label"):
				Expansion.DOUBLE_TAP:
					double_tap = true
					continue
				Expansion.DOUBLE_PRODUCTION:
					double_production = true
					continue
			tap_boost *= boost.tapMultiplier
			idle_boost *= boost.idleMultiplier
			if tap_boost > BOOST_DISPLAY_LIMIT:
				excess_tap = Big.of(boost.tapMultiplier) if not excess_tap else excess_tap.mul(boost.tapMultiplier)
				tap_boost /= boost.tapMultiplier
			if idle_boost > BOOST_DISPLAY_LIMIT:
				excess_idle = Big.of(boost.idleMultiplier) if not excess_idle else excess_idle.mul(boost.idleMultiplier)
				idle_boost /= boost.idleMultiplier

	var parts := {
		"flush": flush_multiplier(state.flushPower),
		"world": 1.0 + world_bonus(state.unlockedWorlds),
		"permanent": 1.0 + state.permanentProductionBonus,
		"paid": state.paidProductionMultiplier if state.paidProductionMultiplier > 0 else 1.0,
		"royal": 1.0 + fx.get("global_production", 0.0),
		"boost": idle_boost
	}
	parts.journey = Expansion.rate(state,now) * (1.0 + fx.get("room_yield",0.0)*EraEconomy.room_count(state))
	var era_factor: Big
	var global_rate: Big
	var global: float
	if state.has("era"):
		parts.world = 1.0  # Old room records are historical, not active bonuses.
		parts.flush = 1.0 + state.flushPower * EraEconomy.RULES.data.perFP
		parts.flood = pow(EraEconomy.RULES.data.flood, EraRules.floods(state))
		parts.prestige = pow(EraEconomy.RULES.data.prestige, EraRules.chapter(state) - 1)
		era_factor = Big.of(parts.flush).mul(parts.flood).mul(parts.prestige).mul(parts.journey)
		era_factor = era_factor.mul(parts.permanent).mul(parts.paid).mul(parts.royal)
		global_rate = era_factor.mul(idle_boost)
		global = global_rate.num()
	else:
		global = parts.journey * parts.flush * parts.world * parts.permanent * parts.paid * parts.royal * idle_boost
		global_rate = Big.of(global)
	var pps := unchanged_pps
	if pps == null:
		if excess_idle:
			global_rate = global_rate.mul(excess_idle)
		pps = _idle(state, fx, global_rate, combo, frenzy, projection)
	var milestone_count := 0
	for levels: Array in state.claimedGeneratorMilestones.values():
		milestone_count += levels.size()
	var tap_mult: float = 1.0 + fx.get("tap_multiplier", 0.0) + fx.get("tap_power", 0.0)
	var soft: float = Expansion.RULES.data.softTap
	if tap_mult > 1+soft: tap_mult = 1+soft*pow((tap_mult-1)/soft,0.8)
	var tap_rate: Big
	if era_factor:
		tap_rate = era_factor.mul(tap_mult).mul(tap_boost).mul(1.0 + milestone_count * fx.get("milestone_tap", 0.0))
		tap_mult = tap_rate.num()
	else:
		tap_mult = parts.journey * tap_mult * tap_boost * parts.flush * parts.world * parts.permanent * parts.paid * parts.royal
		tap_mult *= 1.0 + milestone_count * fx.get("milestone_tap", 0.0)
		tap_rate = Big.of(tap_mult)
	var tap := Big.of(config.tapBase).mul(tap_rate).mul(1.0 + combo * tuning.comboTapStep)
	if excess_tap:
		tap = tap.mul(excess_tap)
	var share := minf(0.05,fx.get("tap_from_pps",0.0))
	# Generator dividends do not re-trigger splash or critical multipliers.
	var dividend := pps.mul(share)
	if state.has("era") and dividend.m > 0.0:
		# A timed tap modifier covers the whole click. Derive the share
		# before timed production boosts so a pair of ×1.5s never yields ×2.25.
		if idle_boost > 0 and tap_boost != idle_boost:
			dividend = dividend.div(idle_boost).mul(tap_boost)
		if excess_idle: dividend = dividend.div(excess_idle)
		if excess_tap: dividend = dividend.mul(excess_tap)
	tap = tap.add(dividend)

	var chance: float = config.critBaseChance + fx.get("crit_chance", 0.0)
	chance += minf(quality.comboCritChanceCap, combo * fx.get("combo_crit", 0.0))
	var critical: float = config.critBaseMultiplier + fx.get("crit_multiplier", 0.0)
	if tap_state == "overdrive":
		critical += fx.get("overdrive_crit", 0.0)
	var ceiling := lerpf(Expansion.RULES.data.critCeiling,Expansion.RULES.data.lateCritCeiling,clampf((state.flushCount-25)/75.0,0,1))
	critical = minf(critical,ceiling)
	chance += .005*Expansion.helper(state,"luck")
	var splash: float = fx.get("splash_power", 0.0)
	var result := {
		"tapPower": tap, "pps": pps, "dividend": dividend,
		"autoTaps":minf(3.0, float(fx.get("auto_tap",0)) + .6*Expansion.helper(state,"finger")), "parts": parts,
		"critChance": minf(tuning.maxCritChance, chance), "critMultiplier": critical,
		"comboMax": maxf(tuning.minComboCap, config.comboMaxBase + fx.get("combo_max", 0.0)),
		"comboDecay": maxf(tuning.minComboDecay, config.comboDecayPerSecond + fx.get("combo_decay", 0.0)),
		"frenzyThreshold": maxf(tuning.minFrenzyThreshold, config.frenzyCpsThreshold + fx.get("frenzy_threshold", 0.0)),
		"frenzyDurationBonus": fx.get("frenzy_duration", 0.0),
		"offlineCapHoursBonus": fx.get("offline_cap", 0.0) + maxf(0, state.paidOfflineCapHours),
		"goldenChanceBonus": fx.get("golden_chance", 0.0),
		"eventRewardBonus": fx.get("event_reward", 0.0),
		"globalMultiplier": global, "tapMultiplier": tap_mult,
		"idleMultiplier": (1.0 + fx.get("idle_multiplier", 0.0)) * global,
		"splashEveryN": int(quality.splashEveryN) if splash > 0 else null,
		"splashMultiplier": 1.0 + splash if splash > 0 else 0.0,
		"critChainChance": minf(quality.critChainChanceCap, fx.get("crit_chain", 0.0)),
		"comboCritPerCombo": fx.get("combo_crit", 0.0), "tapFromPps": share,
		"milestoneTapPer": fx.get("milestone_tap", 0.0), "frenzyIdleBonus": fx.get("frenzy_idle", 0.0),
		"bestGenAmp": fx.get("best_gen_amp", 0.0), "goldenFrenzySec": fx.get("golden_frenzy", 0.0),
		"overdriveCritBonus": fx.get("overdrive_crit", 0.0), "comboGenBonus": fx.get("combo_gen", 0.0)
	}
	# Finish all cross-source derivations first (notably tap_from_pps).
	var profile: String = state.get("skinPerk", "")
	if not profile.is_empty() or state.get("equippedCostumeId", "") != "" or state.get("equippedAccessoryId", "") != "":
		var tap_factor := SkinPerks.combined(state, "tap")
		var idle_factor := SkinPerks.combined(state, "idle")
		if tap_factor != 1.0:
			result.baseTapPower = tap
			result.tapPower = tap.mul(tap_factor)
			result.dividend = dividend.mul(tap_factor)
		if idle_factor != 1.0:
			result.basePps = pps
			result.pps = pps.mul(idle_factor)
	if double_tap:
		result.nonManualTapPower = result.tapPower
		result.tapPower = result.tapPower.add(result.tapPower.sub(result.dividend))
		result.tapMultiplier *= 2.0
	if double_production:
		result.basePps = pps
		result.ppsBeforeStock = result.pps
		result.pps = result.pps.mul(2)
		# The wallet shows the production factor and its breakdown.
		result.parts.boost *= 2.0
		result.globalMultiplier *= 2.0
		result.idleMultiplier *= 2.0
	return result
