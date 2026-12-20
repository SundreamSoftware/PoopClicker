class_name EconomySuite
extends RefCounted

const ORACLE: JSON = preload("res://tests/economy_reference.json")
const EPSILON := 1e-10
# Golden deltas from the reviewed native 1.4 run. Keep every other field
# in the original TS oracle, including inputs and unsuccessful purchases.
const NATIVE_PRODUCTION: JSON = preload("res://tests/production_140.json")
# FP awarded, resulting FP, resulting multiplier, starting wallet
const FLUSH_140 := [
	[16.0,16.0,1.8,120.0], [18.0,18.0,1.9,0.0], [20.0,20.0,2.0,0.0],
	[33.0,75.0,4.75,1542.42], [66.0,150.0,8.5,2712.996],
	[300.0,489.0,25.45,10870.713], [300.0,594.0,29.29,12590.0136],
	[430.0,934.0,41.19,19751.4288], [690.0,1719.0,68.665,122731.821],
	[1081.0,3160.0,114.471580526904,3152547.32771094]
]

var _catalog: Dictionary = GameCatalog.load_data()
var _errors: Array[String] = []
var _now: int = ORACLE.data.now
var _count := 0


static func run() -> Array[String]:
	var suite := EconomySuite.new()
	var locale := TranslationServer.get_locale()
	TranslationServer.set_locale("en")
	suite._compare_reference()
	TranslationServer.set_locale("pl")
	suite._check(Big.of(1250).fmt() == "1,25K", "Polish decimal comma")
	for language: String in ["en", "pl"]:
		TranslationServer.set_locale(language)
		for i: int in 1000:
			suite._check(Big.of(i).fmt() == str(i), "%s integer %d" % [language,i])
		suite._check(Big.of(-688).fmt() == "-688", "negative display")
		suite._check(Big.of(687.999999999).fmt() == "687", "keep floor below whole number")
		suite._check(Big.of(113.9).fmt() == "113", "keep floor on fractions")
	TranslationServer.set_locale(locale)
	suite._regressions()
	print("Economy: %d TypeScript vectors, %d assertions, %d failures" % [
		suite._vector_count(), suite._count, suite._errors.size()])
	return suite._errors


func _vector_count() -> int:
	var count := 0
	for group: Variant in ORACLE.data.values():
		if group is Array:
			count += group.size()
	return count


func _check(test: bool, label: String) -> void:
	_count += 1
	if not test:
		_errors.append(label)


func _state(overrides: Dictionary) -> Dictionary:
	var state := SaveSchema.fresh(_now)
	state.merge(overrides.duplicate(true), true)
	# The TS fixtures specify the equipped room only. Treat it as owned so
	# production vectors exercise the same room bonus under campaign rules.
	if state.currentWorldId not in state.unlockedWorlds:
		state.unlockedWorlds.append(state.currentWorldId)
	return state


func _equals(actual: Variant, expected: Variant, label: String) -> void:
	if expected is Dictionary:
		if expected.has("m") and expected.has("e"):
			var n := Big.of(actual)
			var ref := Big.of(expected)
			var matches := n.cmp(ref) == 0 or (ref.m != 0 and absf(n.div(ref).num() - 1.0) <= EPSILON)
			_check(matches, "%s got %s expected %s" % [label, n.data(), expected])
			return
		if not actual is Dictionary:
			_check(false, label + " expected a dictionary")
			return
		for k: String in expected:
			if not actual.has(k):
				_check(false, label + " missing " + k)
				continue
			_equals(actual[k], expected[k], label + "." + k)
		_check(expected.size() > 0 or actual.is_empty(), label + " should be empty")
		return
	if expected is Array:
		if not actual is Array or actual.size() != expected.size():
			_check(false, label + " array size mismatch")
			return
		for i: int in range(expected.size()):
			_equals(actual[i], expected[i], "%s[%s]" % [label, i])
		return
	if expected is float and (actual is float or actual is int):
		_check(absf(actual - expected) <= EPSILON * maxf(1, absf(expected)),
			"%s got %s expected %s" % [label, actual, expected])
		return
	_check(typeof(actual) == typeof(expected) and actual == expected,
		"%s got %s expected %s" % [label, actual, expected])


func _compare_reference() -> void:
	var fixtures: Dictionary = ORACLE.data
	var scratch := SaveSchema.fresh(_now)
	var quotes := Economy.new(scratch, _catalog)
	for row: Array in fixtures.format:
		_equals(Big.of(row[0]).fmt(), row[1], "format %s" % row[0])
	for row: Array in fixtures.speed:
		_equals(quotes.speed(row[0], row[1]), row[2], "speed %s from %s" % [row[0], row[1]])
	for row: Array in fixtures.costs:
		var id: String = row[0]
		var key := "generators" if row.size() > 4 else "purchasedRunUpgrades"
		if id.begins_with("rf_"):
			key = "royalFlushLevels"
		scratch[key][id] = row[1]
		var quote := Big.of(row[3])
		if key == "royalFlushLevels":
			quote = Big.of(floorf(Expansion.RULES.data.royalPrices[id]*pow(1.35,row[1])))
		elif id == "reinforced_toilet_seat":
			quote = quote.mul(0.036)
		elif id in ["forbidden_taco","the_brown_equation","ultimate_poop_theory"]:
			quote = quote.mul(0.25)
		_equals(quotes.cost(id, row[2]), quote.data(), "cost %s L%d" % [id, row[1]])
		if row.size() > 4:
			scratch.currentPP = row[4]
			scratch.buyMultiplierIndex = 3
			_equals(quotes.quantity(id), row[5], "MAX %s L%d" % [id, row[1]])
	for i: int in fixtures.production.size():
		var row: Dictionary = fixtures.production[i]
		var s := _state(row.init)
		var eco := Economy.new(s, _catalog)
		var prod := eco.income.compute(s, _now, row.combo, row.frenzyActive, row.tapState)
		_equals(prod, row.output.merged(NATIVE_PRODUCTION.data[i],true), "production " + s.currentWorldId)
	for i: int in fixtures.flush.size():
		var row: Dictionary = fixtures.flush[i]
		var s := _state(row.init)
		# Imported rounds keep the original 25K threshold through their next
		# Flush. Preserve the TS expectations except for explicit balance changes.
		s.legacyFlushCount = s.flushCount
		var eco := Economy.new(s, _catalog)
		var label := "legacy flush %d" % s.flushCount
		var preview: Dictionary = row.preview.duplicate(true)
		var ratio := Big.of(row.init.runPPEarned).div(_catalog.ECONOMY.firstFlushRequirement)
		var expected: Dictionary = row.output.duplicate(true)
		if row.ok:
			# Only campaign tasks grant rooms. The original starting award
			# remains spendable but no longer counts as earned in the next run.
			expected.unlockedWorlds = s.unlockedWorlds.duplicate()
			_equals(expected.runPPEarned, expected.currentPP, label + " TS starter amount")
			expected.runPPEarned = Big.new().data()
			expected.generators = {"plunger_intern":5.0 if s.flushCount>=9 else 1.0,"fiber_farmer":1.0}
		var revised: Array = FLUSH_140[i]
		preview.flushPowerGain = revised[0]
		preview.newFlushPower = revised[1]
		preview.newGlobalMultiplier = revised[2]
		if row.ok:
			expected.currentPP = Big.of(revised[3]).data()
			expected.lifetimePPEarned = Big.of(row.init.lifetimePPEarned).add(revised[3]).data()
		if ratio.gt(100):
			_check(preview.flushPowerGain < row.preview.flushPowerGain, label + " tapered FP")
		_equals(eco.flush_preview(_now), preview, label + " preview")
		_equals(eco.flush(_now), row.ok, label + " eligibility")
		_equals(s, expected, label)
		# A fresh campaign at the same ratio must give identical FP and UTC bonuses.
		var fresh := _state(row.init)
		var campaign := Economy.new(fresh, _catalog)
		fresh.runPPEarned = ratio.mul(campaign.flush_requirement()).data()
		_equals(campaign.flush_preview(_now), preview, label + " scaled")
		_equals(campaign.flush(_now), row.ok, label + " scaled eligibility")
		var fp: float = preview.newFlushPower if row.ok else row.init.flushPower
		_equals(fresh.flushPower, fp, label + " scaled FP")
		_equals(s.flushPower, fp, label + " imported FP")
	for row: Dictionary in fixtures.purchases:
		var s := _state(row.init)
		s.journey.bestFlush = 10
		var eco := Economy.new(s, _catalog)
		_equals(eco.buy(row.id), row.ok, "purchase " + row.id)
		var expected: Dictionary = row.output.duplicate(true)
		if row.id=="rf_tap_1": expected.gtp = 94.0 # New first rank costs 6 GTP.
		_equals(s, expected, "balance " + row.id)
	for row: Dictionary in fixtures.shop:
		var s := _state(row.init)
		s.journey.bestFlush = 1
		var eco := Economy.new(s, _catalog)
		_equals(eco.advisor.auto_pick(_now), row.pick.id, "auto " + s.autoBuyStrategy)
		_equals(eco.advice(_now), row.advice, "advice")
		_equals(eco.quick_picks(_now), row.quick, "quick")
		_equals(eco.archetypes(), row.build, "archetypes")
	for row: Dictionary in fixtures.taps:
		var eco := Economy.new(_state(row.init), _catalog)
		# Godot 4.7 seeds producing the non-critical and maximum-chain paths.
		eco.rng.seed = 1638 if row.output.crit else 0
		var tap: Dictionary = row.output.duplicate(true)
		tap.gained = Big.of(5.887 * (13 if tap.crit else 1)).data()
		if tap.crit: tap.critChains = 2.0
		_equals(eco.tap(_now), tap, "splash / crit")
	for row: Dictionary in fixtures.durations:
		var s := _state(row.init)
		var eco := Economy.new(s, _catalog)
		var dt_ms := int(row.hours * 3600000)
		eco.tick(_now + dt_ms, dt_ms)
		_equals(s.currentPP, Big.of(row.pp).mul(1.45).data(), "%dh active PP" % row.hours)
		_check(s.totalPlayTimeMs == dt_ms, "active time %dh" % row.hours)


func _bulk_upgrades() -> void:
	var state := SaveSchema.fresh(_now)
	state.flushCount = 1
	var eco := Economy.new(state, _catalog)
	var id := "more_fiber"
	var quote := eco.cost(id, 10)
	state.currentPP = quote.sub(1).data()
	_check(not eco.buy(id,10) and eco.level(id)==0, "bulk debit atomic")
	_check(eco.upgrade_quantity(id,3)==9, "MAX below boundary")
	state.currentPP = quote.data()
	_check(eco.upgrade_quantity(id,3)==10, "MAX at boundary")
	_check(eco.buy(id,10) and eco.level(id)==10 and Big.of(state.currentPP).m==0, "pay quoted total")
	state.currentPP = Big.of(1e12).data()
	_check(eco.upgrade_quantity(id,2)==15, "clamp 25 to remaining levels")
	_check(eco.buy(id,25) and eco.level(id)==25 and not eco.buy(id), "level cap")


func _regressions() -> void:
	_bulk_upgrades()
	_check(Big.of(NAN).m == 0 and Big.of(INF).m == 0, "finite inputs")
	_check(Big.of("1e1000").gt("1e999") and is_finite(Big.of("1e1000").num()), "finite number projection")
	_check(Big.of("1e500").div("1e499").num() == 10.0, "extreme division")
	_check(Big.of("1e-500").gt(0.0) and Big.of("-1e700").lt(-1), "sign and zero")
	_check(Big.new(0.0).power(0.0).num() == 1, "zero exponent")
	_check(ShopRules.series(Big.new(15), 1.0, 3, 10).num() == 150, "flat price")
	_check(ShopRules.affordable(Big.of("1e10000"), Big.new(15), 1.12, 0, 10000) == 10000, "bulk cap")
	var s := SaveSchema.fresh(_now)
	var eco := Economy.new(s, _catalog)
	_check(Big.of(1e24).m == 1.0 and Big.of(1e24).e == 24, "decimal power normalization")
	_check(not eco.buy("unknown") and not eco.buy("more_fiber") and not eco.buy_auto(), "insufficient funds")
	_check(not eco.unlocked("final_flush_foundry") and not eco.unlocked("premium_fiber"), "gates")
	s.gtp = 2300
	_check(eco.buy_auto() and s.gtp == 1500 and Expansion.auto_level(s)==1,"first auto tier")
	_check(eco.buy_auto() and s.gtp == 0 and not eco.buy_auto(), "second tier once")
	_check(not eco.set_auto_strategy("invalid"), "strategy validation")
	s.autoBuyPreferences = {"generators": false, "upgrades": false}
	s.buyMultiplierIndex = 3
	eco.credit(Big.of(10000))
	eco.tick(_now + 100, 100)
	_check(s.generators.is_empty() and s.purchasedRunUpgrades.is_empty(), "disabled categories")
	s.autoBuyPreferences.generators = true
	eco.tick(_now + 200, 100)
	_check(eco.level("fiber_farmer") == 1, "auto buys one despite MAX")
	_check(eco.buy("plunger_intern", 10) and is_equal_approx(eco.production(_now).pps.num(),4.35), "milestone active")
	s.autoBuyEnabled = false
	s.flushPower = 20
	s.flushCount = 10
	s.gtp = 25
	_check(eco.buy("rf_autobuy_speed") and eco.auto_interval() == 14000, "Royal speed")
	_check(s.gtp == 0 and s.flushPower == 20, "FP retained")
	eco.credit(Big.of("1e9999"))
	_check(eco.flush(_now) and is_finite(s.flushPower), "extreme prestige")
	var rapid := SaveSchema.fresh(_now)
	var taps := Economy.new(rapid, _catalog)
	taps.rng.seed = 24
	var sum := Big.new()
	for i: int in range(500):
		sum = sum.add(taps.tap(_now).gained)
	_equals(rapid.currentPP, sum.data(), "rapid total")
	_check(rapid.tapCount == 500 and taps.combo == 25 and taps.tap_state == "overdrive", "rapid state")
	_check(taps.frenzy_until > _now, "frenzy activation")
	taps.tick(_now + 3100, 3100)
	_check(taps.tap_state == "idle" and taps.rolling_cps == 0, "idle transition")
	_projection_regressions()
	var baseline := _simulate(1)
	for fps: int in [15, 30, 60, 120]:
		_equals(_simulate(fps), baseline, "FPS %d" % fps)


func _projection_regressions() -> void:
	var s := _state({"generators": {"fiber_farmer": 5}})
	var eco := Economy.new(s, _catalog)
	var id := "fiber_farmer"
	_check(is_equal_approx(eco.generator_pps(id, 5, _now).num(), 5*1.45), "baseline row")
	s.activeBoosts.append({"idleMultiplier": 2, "tapMultiplier": 1, "expiresAt": _now + 50})
	_check(is_equal_approx(eco.generator_pps(id, 5, _now).num(), 10*1.45), "new boost invalidates preview")
	_check(is_equal_approx(eco.generator_pps(id, 5, _now + 50).num(), 5*1.45), "expired boost invalidates preview")
	s.generators[id] = 10
	s.claimedGeneratorMilestones[id] = [10]
	_check(is_equal_approx(eco.generator_pps(id, 10, _now + 50).num(), 20*1.45), "purchase invalidates preview")
	for i: int in range(1100):
		s.activeBoosts.append({"idleMultiplier": 2, "tapMultiplier": 2, "expiresAt": _now + 100})
	var prod := eco.production(_now)
	_check(prod.pps.e > 308 and prod.tapPower.e > 308, "stacked boosts retain full values")
	_check(is_finite(prod.globalMultiplier) and is_finite(prod.tapMultiplier), "finite multipliers")


func _simulate(fps: int) -> Dictionary:
	var s := _state({
		"currentPP": Big.of(100000.0).data(), "generators": {"plunger_intern": 8},
		"purchasedRunUpgrades": {"eternal_combo": 4, "frenzy_festival": 4},
		"activeBoosts": [{"expiresAt": _now + 4455, "idleMultiplier": 2, "tapMultiplier": 2}],
		"autoBuyEnabled": true, "autoBuyUnlocked": true, "autoBuyStrategy": "production"
	})
	var eco := Economy.new(s, _catalog)
	eco.combo = 12.0
	eco.frenzy_until = _now + 5555
	var last := 0
	for i: int in range(1, fps * 20 + 1):
		var elapsed := roundi(i * 1000.0 / fps)
		eco.tick(_now + elapsed, elapsed - last)
		last = elapsed
	return {"pp": s.currentPP, "earned": s.runPPEarned, "levels": s.generators,
		"upgrades": s.purchasedRunUpgrades, "time": s.totalPlayTimeMs}
