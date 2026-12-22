extends SceneTree
## Compare earned currency, cached shop quotes and delayed awards for every profile.

const NOW := 1_797_249_600_000
var catalog := GameCatalog.load_data()
var checks := 0
var failures := 0


func _initialize() -> void:
	# Active tap, online generator, offline and event resolution factors.
	var ratios := {
		"": [1.0, 1.0, 1.0, 1.0],
		"tap": [1.05, 1.0, 1.0, 1.0],
		"idle": [1.0, 1.03, 1.0, 1.0],
		"offline": [1.0, 1.0, 1.04, 1.0],
		"event": [1.0, 1.0, 1.0, 1.04],
		"hybrid": [1.025, 1.015, 1.0, 1.0],
		"shift": [1.0, 1.015, 1.02, 1.0]
	}
	for profile: String in ratios:
		var factors: Array = ratios[profile]
		_online(profile, factors[0], factors[1])
		_away(profile, factors[2])
		_award(profile, factors[3])
		_shower(profile)
	_away("shift", 1.06, "cactus_poop")
	_award("idle", 1.04, "gamer_poop")
	var pair := _state("hybrid")
	pair.equippedCostumeId = "office_poop"
	pair.ownedSkins.append("office_poop")
	var model := Economy.new(pair, catalog)
	_expect(model.production(NOW).pps, 0.725 * 1.045, "combined idle income")
	_expect(model.generator_pps("plunger_intern", 5, NOW), 0.725 * 1.045, "combined shop")
	pair.skinPerk = ""
	_expect(model.production(NOW).pps, 0.725 * 1.03, "single item counted once")
	print("Perk income: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL perk income: ", label)


func _expect(value: Variant, expected: float, label: String) -> void:
	var actual := Big.of(value).num()
	_check(absf(actual - expected) < 1.0e-8, "%s expected %s, got %s" % [label, expected, actual])


func _state(profile: String) -> Dictionary:
	var s := SaveSchema.fresh(NOW)
	s.generators.plunger_intern = 5
	s.skinPerk = profile
	return s


func _online(profile: String, tap: float, idle: float) -> void:
	var s := _state("")
	var eco := Economy.new(s, catalog)
	eco.rng.seed = 1234
	_expect(eco.generator_pps("plunger_intern", 5, NOW), 0.725, "baseline shop")
	s.skinPerk = profile
	_expect(eco.generator_pps("plunger_intern", 5, NOW), 0.725 * idle, profile + " cached shop")
	_expect(IncomeModel.reward_rate(eco.production(NOW)), 0.725, profile + " PP per reward second")
	eco.tick(NOW + 10000, 10000)
	_expect(s.currentPP, 7.25 * idle, profile + " active")
	_expect(eco.tap(NOW + 10000).gained, tap*1.45, profile + " manual tap")
	_expect(s.currentPP, 7.25 * idle + tap*1.45, profile + " wallet")
	s.purchasedRunUpgrades.reinforced_toilet_seat = 5
	s.skinPerk = ""
	var base: Big = eco.production(NOW + 10000).tapPower
	s.skinPerk = profile
	_expect(eco.production(NOW + 10000).tapPower, base.num() * tap, profile + " tap from PPS")


func _away(profile: String, offline: float, outfit := "") -> void:
	var s := _state(profile)
	s.equippedCostumeId = outfit
	if outfit: s.ownedSkins.append(outfit)
	var eco := Economy.new(s, catalog)
	var back := NOW + 10 * 3600000
	OfflineRewards.stage(s, back, eco.production(back))
	_expect(s.offlineReward.earned, 10440.0 * offline, profile + " eight hour cap")
	s.skinPerk = "offline" if profile != "offline" else ""
	OfflineRewards.stage(s, back + 100000, eco.production(back + 100000))
	_check(OfflineRewards.claim(s) and not OfflineRewards.claim(s), profile + " claim once")
	_expect(s.currentPP, 10440.0 * offline, profile + " frozen offline offer")


func _award(profile: String, event: float, outfit := "") -> void:
	var s := _state(profile)
	s.equippedCostumeId = outfit
	if outfit: s.ownedSkins.append(outfit)
	var eco := Economy.new(s, catalog)
	var progress := Progression.new(s, catalog, eco)
	progress.bootstrap(NOW)
	s.skinPerk = profile
	_check(progress.spawn_event("golden_poop", NOW), profile + " gold spawn")
	s.equippedCostumeId = ""
	# Switching both ways cannot change the event bonus recorded at spawn.
	s.skinPerk = "idle" if profile == "event" else "event"
	var id: String = s.activeEvent.targets[0].id
	_check(progress.act("catch", id, NOW + 1000, eco.production(NOW + 1000)), profile + " catch")
	_expect(s.currentPP, eco.production(NOW + 1000).tapPower.num() * 40 * event, profile + " frozen prize")
	_check(s.gtp in [0,5], profile + " GTP independent of profile")


func _shower(profile: String) -> void:
	var s := _state(profile)
	s.flushCount = 10
	var eco := Economy.new(s, catalog)
	var progress := Progression.new(s, catalog, eco)
	progress.bootstrap(NOW)
	s.skinPerk = profile
	_check(progress.spawn_event("golden_rain", NOW), profile + " shower spawn")
	var id: String = s.activeEvent.targets[0].id
	_check(progress.act("catch", id, NOW + 300, eco.production(NOW + 300)), profile + " pickup")
	_expect(s.currentPP, IncomeModel.reward_rate(eco.production(NOW+300)).num()*3*1.1*SkinPerks.stacked(s,"event",profile,"",""), profile + " pickup production")
