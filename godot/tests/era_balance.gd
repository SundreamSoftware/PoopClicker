extends SceneTree
## Quote and progression checks without a save file or simulated player timing.
const START := 1797249600000
var failures := 0


func _check(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		printerr("era_balance: ", label)


func _initialize() -> void:
	var legacy := GameCatalog.load_data()
	var base := legacy.duplicate(true)
	var data := EraEconomy.catalog()
	EraEconomy.configure(data)
	_check(legacy == base and data.GENERATORS.size() == 35, "isolated, idempotent catalog")
	_check(data.ROYAL_FLUSH_NODES == base.ROYAL_FLUSH_NODES and data.IAP_PRODUCTS == base.IAP_PRODUCTS, "GTP and IAP unchanged")
	_check(data.UPGRADES.size() == 56 and data.ROYAL_FLUSH_NODES.size() == 37, "existing upgrades")
	_progression(data)
	_boosts(data)
	_purchase_paths(data)
	_large_values(data)
	print("Era balance failures ", failures)
	quit(failures)


func _progression(data: Dictionary) -> void:
	var s := SaveSchema.fresh(START)
	EraRules.enable(s)
	var eco := Economy.new(s, data)
	var seen := {}
	var gates := 0
	var max_price := Big.new()
	for i: int in 190:
		var r := EraRules.chapter(s)
		var f := int(s.flushCount)
		var label := " R%d F%d" % [r, f]
		var threshold := eco.flush_requirement()
		_check(threshold.gt(max_price), "increasing gross goal" + label)
		max_price = threshold
		_check(eco.production(START).pps.m == 0, "zero generator income at start" + label)
		_check(eco.production(START).tapPower.mul(60).gte(eco.cost("plunger_intern")), "starter affordable" + label)
		if r == 2 and f == 19:
			_check(threshold.cmp(9_500_000) == 0 and eco.cost("era_steam").cmp(617.5) == 0, "R02 F19 prices")
		for row: Dictionary in EraEconomy.RULES.data.generators:
			var unlocked: bool = row.chapter == r and f >= row.unlockFlushCount
			_check(eco.unlocked(row.id) == unlocked, "gate " + row.id + label)
			if not unlocked:
				_check(not eco.buy(row.id), "reject locked purchase" + label)
				continue
			if f == row.unlockFlushCount:
				if r == 2 and f > 0: _new_generator(s, data, row, threshold)
				s.currentPP = eco.cost(row.id).data()
				_check(eco.buy(row.id, 1) and eco.production(START).pps.gt(0), "buy new generator" + label)
				seen[row.id] = true
		if f == 92:
			_check(eco.unlocked("final_flush_foundry") and threshold.gt(eco.cost("final_flush_foundry")), "last tier affordable before prestige")
		if f == 99:
			for u: Dictionary in data.UPGRADES:
				_check(eco.cost(u.id).lt(threshold) and u.get("requiresFlushCount",0) <= f and not u.has("requiresWorldId"), "reachable " + u.id)
		if r == 2: s.purchasedRunUpgrades.more_fiber = 1
		s.runPPEarned = threshold.mul(.9999).data()
		_check(not eco.flush(START), "below threshold" + label)
		s.runPPEarned = threshold.data()
		var preview := eco.flush_preview(START)
		var flood := EraRules.is_flood(s)
		var wallet: int = s.gtp
		_check(preview.flushPowerGain == 1 and preview.newFlushPower == f + 1, "preview FP" + label)
		if flood: gates += 1
		_check(eco.flush(START), "accept threshold" + label)
		_check(is_equal_approx(preview.newGlobalMultiplier,EraEconomy.multiplier(s)), "preview" + label)
		_check(s.flushPower == s.flushCount and not eco.flush(START), "one FP once" + label)
		if r == 2:
			_check(flood == (s.flushCount in [20,45,70]), "R02 flood" + label)
			_check(s.generators.is_empty() and s.purchasedRunUpgrades.is_empty() == flood, "reset" + label)
			_check(s.gtp == wallet + (100 if s.flushCount == 50 else 0), "milestone wallet" + label)
			_check(is_equal_approx(Expansion.efficiency(s, START), .6 if s.flushCount >= 25 else .5), "offline rate" + label)
		if s.flushCount == 100:
			_check(EraRules.prestige(s), "one Prestige")
			_check(is_equal_approx(eco.cost("plunger_intern").num(), 15 * 9.5), "chapter price scale")
			_check(is_equal_approx(eco.cost("more_fiber").num(), 50 * 9.5), "chapter PP upgrade cost")
			_check(is_equal_approx(eco.production(START).parts.prestige, 10), "prestige factor")
			max_price = Big.new()
	_check(gates == 7 and seen.size() == 9 and s.era.total == 190 and s.flushCount == 90, "route completeness")
	_check(s.era.rewards == [125,150,175] and s.journey.offlineRanks == 1 and s.journey.extraSlot
			and s.journey.fpRanks == 1 and s.journey.tapStyle, "lifetime rewards")
	s.runPPEarned = eco.flush_requirement().data()
	_check(not EraRules.can_advance(s) and not EraRules.is_flood(s) and not eco.flush(START)
			and not EraRules.prestige(s) and eco.flush_preview(START).flushPowerGain == 0, "R02 F90 cap")
	for row: Dictionary in eco.visible_generators():
		_check(row.get("unlockFlushCount", 0) <= 90 and row.get("chapter", 2) == 2, "visible R02 generator")
	var visible := []
	for group: Array in eco.visible_upgrades().values():
		for row: Dictionary in group:
			visible.append(row.id)
	_check(visible.size() == 54, "only F92 and F95 PP upgrades hidden at R02 F90")
	# Fund each first level at the cap in catalog order, including prerequisites.
	s.purchasedRunUpgrades.clear()
	for u: Dictionary in data.UPGRADES:
		var allowed: bool = u.get("requiresFlushCount", 0) <= 90
		s.currentPP = eco.cost(u.id).data()
		_check((u.id in visible) == allowed and eco.buy(u.id, 1) == allowed, "R02 upgrade " + u.id)


func _new_generator(s: Dictionary, data: Dictionary, row: Dictionary, target: Big) -> void:
	var id: String = row.id
	var test := s.duplicate(true)
	var eco := Economy.new(test, data)
	var price := eco.cost(id)
	_check(is_equal_approx(price.num(), row.baseCost * 9.5) and price.lt(target.mul(.1)), "R02 starter cost " + id)
	var queued := test.duplicate(true)
	queued.currentPP = price.data()
	queued.autoBuyEnabled = true
	queued.autoBuyUnlocked = true
	queued.journey.auto = 2
	queued.journey.queue = [id]
	var auto := Economy.new(queued, data)
	auto.tick(START+100,100)
	_check(auto.level(id) == 1 and Big.of(queued.currentPP).m == 0 and queued.journey.queue.is_empty(), "queued purchase " + id)
	var first: Big = auto.production(START+100).pps
	var expected: float = row.baseProduction * EraEconomy.multiplier(queued) * 1.5 * 1.1
	_check(is_equal_approx(first.num(), expected), "R02 production with F100 and five GP " + id)
	_check(is_equal_approx(auto.cost(id).div(price).num(), 1.15), "price growth " + id)
	test.buyMultiplierIndex = 3
	test.currentPP = eco.cost(id,10).data()
	_check(eco.quantity(id) == 10 and eco.buy(id) and Big.of(test.currentPP).m == 0, "MAX boundary " + id)
	_check(eco.production(START).pps.cmp(first.mul(20)) == 0, "level 10 milestone " + id)


func _boosts(data: Dictionary) -> void:
	var s := SaveSchema.fresh(START)
	EraRules.enable(s)
	var eco := Economy.new(s, data)
	s.generators.plunger_intern = 1
	s.purchasedRunUpgrades.reinforced_toilet_seat = 5
	var base := eco.production(START)
	s.activeBoosts = [{"label":"test", "tapMultiplier":1.5, "idleMultiplier":1.0, "expiresAt":START+60000}]
	var tap := eco.production(START)
	_check(tap.pps.cmp(base.pps) == 0 and base.dividend.gt(0), "tap boost isolation")
	_check(is_equal_approx(tap.tapPower.div(base.tapPower).num(), 1.5), "tap +50%")
	s.activeBoosts[0].tapMultiplier = 1.0
	s.activeBoosts[0].idleMultiplier = 1.5
	var idle := eco.production(START)
	_check(is_equal_approx(idle.pps.div(base.pps).num(), 1.5), "production +50%")
	_check(is_equal_approx(idle.tapPower.div(base.tapPower).num(), 1.0), "tap unchanged")
	s.activeBoosts[0].tapMultiplier = 1.5
	var both := eco.production(START)
	_check(is_equal_approx(both.dividend.div(base.dividend).num(), 1.5), "dividend boosted once")
	_check(is_equal_approx(both.tapPower.div(base.tapPower).num(), 1.5) and both.pps.cmp(idle.pps) == 0, "independent channels")
	s.activeBoosts.clear()
	var book := Journey.new(s,eco)
	s.journey.stock = {"tap0":1,"production0":1}
	_check(book.act("stock_use","tap",0,START) and book.act("stock_use","production",0,START), "activate both ad items")
	var stock := eco.production(START)
	_check(stock.pps.cmp(base.pps.mul(2)) == 0 and stock.tapPower.cmp(base.tapPower.add(base.tapPower.sub(base.dividend))) == 0, "stock items exclude dividend")
	s.activeBoosts.clear()
	s.era.rooms = range(1,26)
	s.purchasedRunUpgrades.run_tiles = 5
	s.generators.turbine = 1
	_check(is_equal_approx(eco.production(START).parts.journey, 1.7875), "stack respects room cap")


func _purchase_paths(data: Dictionary) -> void:
	var s := SaveSchema.fresh(START)
	EraRules.enable(s)
	s.currentPP = Big.of(45).data()
	var manual := s.duplicate(true)
	var bulk := s.duplicate(true)
	var auto := Economy.new(s,data)
	s.autoBuyUnlocked = true
	s.autoBuyEnabled = true
	s.journey.auto = 1
	auto.tick(START+100,100)
	var single := Economy.new(manual,data)
	var maximum := Economy.new(bulk,data)
	bulk.buyMultiplierIndex = 3
	_check(single.buy("era_leaves",1) and maximum.buy("era_leaves"), "exact debit")
	_check(s.generators == manual.generators and manual.generators == bulk.generators, "manual, MAX and AutoBuy")
	_check(s.currentPP == manual.currentPP and manual.currentPP == bulk.currentPP, "identical balances")
	auto.credit(auto.flush_requirement())
	_check(auto.flush(START+100), "flush after AutoBuy")
	OfflineRewards.stage(s,START+28800000,auto.production(START+28800000))
	_check(s.offlineReward == null and Big.of(s.currentPP).m == 0, "offline after zero-generator reset")


func _large_values(data: Dictionary) -> void:
	# Two competing offers both overflow float. The second has the better ROI.
	var c := data.duplicate(true)
	c.GENERATORS = c.GENERATORS.slice(0,2)
	c.GENERATORS[0].baseCost = "1e940"
	c.GENERATORS[0].baseProduction = "1e970"
	c.GENERATORS[1].baseCost = "1e950"
	c.GENERATORS[1].baseProduction = "1e990"
	var s := SaveSchema.fresh(START)
	EraRules.enable(s)
	s.autoBuyUnlocked = true
	s.autoBuyEnabled = true
	s.currentPP = Big.of("1e1000").data()
	var eco := Economy.new(s,c)
	var id: String = c.GENERATORS[1].id
	_check(eco.advisor.auto_pick(START) == id, "AutoBuy orders 1e1000 offers")
	s.buyMultiplierIndex = 3
	var qty := eco.quantity(id)
	var cost := eco.cost(id,qty)
	_check(cost.lte(s.currentPP) and eco.cost(id,qty+1).gt(s.currentPP), "MAX boundary")
	_check(eco.buy(id,qty) and Big.of(s.currentPP).gt(0), "exact purchase")
	var output := eco.production(START)
	_check(output.pps.e >= 990 and IncomeModel.reward_rate(output).e >= 990, "large reward rate")
	var book := Journey.new(s,eco)
	s.journey.stock = {"skip0":1}
	_check(book.act("stock_use","skip",0,START), "large time skip")
	_check(Big.of(s.runPPEarned).cmp(output.pps.mul(3600 * Expansion.RULES.data.skipHours[0])) == 0, "time skip payout")
	var before := Big.of(s.runPPEarned)
	OfflineRewards.stage(s,START+28800000,output)
	_check(OfflineRewards.claim(s) and Big.of(s.runPPEarned).gt(before), "large offline collection")
