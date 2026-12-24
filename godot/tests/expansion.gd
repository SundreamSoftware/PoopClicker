extends SceneTree
## Public game actions, UTC boundaries, paid grants and migrations in isolation.
const NOW := 1_797_249_600_000
const DAY := 86_400_000
var catalog := GameCatalog.load_data()
var s: Dictionary
var eco: Economy
var progression: Progression
var book: Journey
var errors: Array[String] = []
var checks := 0
var writable := true


func _initialize() -> void:
	_first_week()
	_calendar()
	_cycle()
	_billing()
	_refund_debt()
	_limits()
	_stock_boosters()
	_paired_boosters()
	_boost_expiry()
	_boost_rewards()
	_starter_pause()
	_boost_isolation()
	_offline_stock()
	_migration()
	for message: String in errors: push_error(message)
	print("Expansion: %d checks, %d failures"%[checks,errors.size()])
	quit(0 if errors.is_empty() else 1)


func _check(value: bool, label: String) -> void:
	checks += 1
	if not value: errors.append(label)


func _reset(count := 0) -> void:
	s = SaveSchema.fresh(NOW)
	s.flushCount = count
	eco = Economy.new(s,catalog)
	progression = Progression.new(s,catalog,eco)
	progression.bootstrap(NOW)
	book = progression.journey


func _first_week() -> void:
	_reset()
	_check(not eco.unlocked("more_fiber") and not book.slots(),"first run locks")
	eco.rng.seed = 13
	for i: int in 20: eco.tap(NOW+i*250)
	_check(s.critCount>0,"guaranteed first crit")
	eco.credit(eco.flush_requirement())
	_check(eco.flush(NOW) and s.flushPower==18,"kickoff FP with UTC bonus")
	_check(eco.level("plunger_intern")==1 and eco.level("fiber_farmer")==1,"passive floor")
	_check(eco.production(NOW).pps.gt(0) and Big.of(s.runPPEarned).m==0,"no reset loop")
	_check(GtpBalance.add(s,149,"daily")==149 and GtpBalance.add(s,5,"event")==1,"daily cap")
	_check(GtpBalance.add(s,50,"iap",false)==50 and s.gtp==200,"separate paid grant")
	book.rotate(NOW+DAY)
	_check(GtpBalance.add(s,15,"daily")==15,"UTC reset")
	book.rotate(NOW)
	_check(s.journey.freeGtp==15,"clock rollback")
	book.rotate(NOW+7*DAY-1)
	_check(GtpBalance.quote(s,100)==80,"first week")
	book.rotate(NOW+7*DAY)
	_check(GtpBalance.quote(s,100)==65,"day eight")
	_check(Expansion.efficiency(s,NOW)==0.5,"base efficiency")
	s.royalFlushLevels.rf_yield=5
	_check(Expansion.efficiency(s,NOW)==0.75,"royal efficiency")
	_check(not eco.unlocked("rf_tap_1"),"Royal gated")


func _calendar() -> void:
	_reset(5)
	var j: Dictionary=s.journey
	_check(book.slots()==2 and not book.act("contract","",0,NOW),"contract gate")
	var k:=book.slot(0)
	book.advance(Journey.COUNTERS[k],book.target(k))
	_check(book.act("contract","",0,NOW) and not book.act("contract","",0,NOW),"contract exactly once")
	_check(j.contracts==1 and j.fragments==8 and j.cards.is_empty(),"early contract")
	var next: int = j.block * 28_800_000
	book.rotate(next-1)
	_check(j.claimed.size()==1,"8h block retained")
	book.rotate(next)
	_check(j.claimed.is_empty() and j.tasks[k]==0,"8h rollover")
	s.flushCount=20
	book.rotate(next)
	_check(book.slots()==4 and book.team_size()==2 and j.team==["finger"],"midgame slots")
	for i: int in 36: book.card()
	_check(Expansion.pages(j)==12 and "toilet_tycoon" in s.ownedSkins,"complete album")
	book.card()
	_check(j.fragments==18,"duplicate becomes fragments")
	_check(book.act("helper","luck",0,next) and book.act("join","luck",0,next),"train helper")
	_check(Expansion.helper(s,"luck")==1 and not book.act("helper","invalid",0,next),"helper gate")
	j.xp=100
	_check(book.act("pass","free",0,next) and not book.act("pass","free",0,next),"free tier once")
	_check(not book.act("pass","paid",0,next),"paid path locked")
	j.tokens=80
	_check(book.act("event_trade","skin",0,next) and not book.act("event_trade","skin",0,next),"festival skin")
	book.rotate(next+31*DAY)
	_check(j.freeTier==0 and j.paidTier==0 and j.tokens==0 and j.cards.size()==36,"new season retains album")
	_check(not SaveMigration.decode(JSON.parse_string(JSON.stringify(s)),next+31*DAY).is_empty(),"journey roundtrip")


func _cycle() -> void:
	_reset(99)
	_check(not book.breakthrough() and not eco.unlocked("siphon"),"no early breakthrough")
	s.gtp=1000
	_check(eco.buy("rf_tap_1") and book.act("respec","",0,NOW) and s.gtp==1000,"first respec")
	_check(eco.buy("rf_tap_1") and book.act("respec","",0,NOW) and s.gtp==950,"second respec")
	s.flushCount=100
	s.flushPower=1800
	s.royalFlushLevels.rf_tap_1=1
	s.journey.fragments=56
	s.purchasedRunUpgrades.more_fiber=2
	eco.credit(Big.of("1e22"))
	_check(book.breakthrough() and not book.breakthrough(),"one GP credit")
	progression.sync(NOW)
	_check(s.journey.gpTotal==5 and s.journey.gp==5 and s.journey.cycles==1 and not s.journey.respec,"cycle accounting")
	_check(s.flushCount==0 and s.flushPower==0 and Big.of(s.currentPP).m==0 and eco.level("more_fiber")==0,"reset run")
	_check(s.gtp==950 and s.journey.fragments==56 and s.royalFlushLevels.rf_tap_1==1,"collection preserved")
	_check("copper" in s.unlockedWorlds and book.team_size()==2,"room and prior milestones")
	_check(book.act("pipe","pressure",0,NOW) and eco.unlocked("siphon"),"first pipe")
	_check(s.journey.gp==4 and s.journey.gpTotal==5,"spent GP retains bonus")
	_check(not book.act("pipe","fake",0,NOW) and not SaveMigration.decode(s,NOW).is_empty(),"pipe roundtrip")
	_reset(14)
	eco.credit(eco.flush_requirement())
	_check(eco.flush(NOW) and s.journey.bossDue,"boss after Flush 15")
	progression.tick(NOW+1000,1000,0,eco.production(NOW))
	_check(s.activeEvent!=null and s.activeEvent.defId=="mega_clog","scheduled boss")
	progression.events.rng.seed = 1234
	for i: int in 500: progression.tap(NOW+1100+i*100,eco.production(NOW))
	_check(s.journey.bosses==1 and s.inventoryKeys.regular==0,"no guaranteed boss key")


func _verified(id: String) -> Dictionary:
	return {"digest":id.sha256_text(),"sku":PurchaseService.PACKAGE+"."+id,"credit":true}


func _billing() -> void:
	_reset(10)
	var billing := PurchaseService.new()
	billing.setup(func()->Dictionary: return s,func()->bool: return writable,catalog.IAP_PRODUCTS,null)
	writable=false
	_check(billing._apply_verified(_verified("mega_bundle"))=="save_error" and s.gtp==0,"payment rollback")
	writable=true
	for id: String in ["starter_pack","auto_buy_1","auto_buy_2","plumber_premium","plumber_pass","mega_bundle"]:
		var receipt := _verified(id)
		_check(billing._apply_verified(receipt)=="saved","grant "+id)
		var total: int = s.gtp
		_check(billing._apply_verified(receipt)=="saved" and s.gtp==total,"duplicate "+id)
		match id:
			"starter_pack": _check(total==150 and s.journey.noAdsUntil==NOW+DAY and s.journey.starterBoost==NOW+7200000,"starter bundle")
			"auto_buy_1": _check(Expansion.auto_level(s)==1,"basic automation")
			"auto_buy_2": _check(Expansion.auto_level(s)==2,"full automation")
			"plumber_premium": _check(s.removeAds and s.paidProductionMultiplier==1.25 and Expansion.efficiency(s,NOW)==1,"premium")
			"plumber_pass":
				s.journey.xp=100
				_check(book.act("pass","paid",0,NOW),"verified paid tier")
			"mega_bundle": _check(s.gtp==659 and Expansion.premium(s),"bundle")
	_check(s.journey.stock == {"timed0":2,"skip3":2,"skip4":2} and s.inventoryChests.regular==2,"both bundles grant stock exactly once")
	_check(not SaveMigration.decode(s,NOW).is_empty(),"new product ledger roundtrip")
	for id: String in ["mega_bundle","plumber_premium","starter_pack","auto_buy_2","auto_buy_1","plumber_pass"]:
		billing._revoke(_verified(id))
		billing._revoke(_verified(id))
	_check(not s.removeAds and s.journey.paidPass==0 and s.journey.noAdsUntil==0 and Expansion.auto_level(s)==0,"refunds remove entitlements")
	_check(s.gtp==9,"only already claimed tier left")
	var small := _verified("gtp_small")
	billing._apply_verified(small)
	small.digest="second".sha256_text()
	billing._apply_verified(small)
	_check(s.gtp==159,"legacy double first pack only")
	var updated := _verified("gtp_small")
	updated.digest = "updated".sha256_text()
	updated.packVersion = 2
	billing._apply_verified(updated)
	_check(s.gtp==189,"old purchase consumes new pack bonus")
	_check(not SaveMigration.decode(s.duplicate(true), NOW).is_empty(), "versioned ledger restore")
	billing._revoke(updated)
	_check(s.gtp==159,"exact updated refund")


func _limits() -> void:
	_reset(10)
	s.generators.fiber_farmer = 1
	s.gtp = 75
	for index: int in [3,4]:
		var before_skip := Big.of(s.currentPP)
		var seconds := 900 if index == 3 else 1800
		var expected := before_skip.add(IncomeModel.reward_rate(eco.production(NOW)).mul(seconds))
		_check(book.act("stock_buy","skip",index,NOW) and book.act("stock_use","skip",index,NOW),"short skip purchase and use")
		_check(expected.cmp(Big.of(s.currentPP))==0,"short skip exact reward")
	_check(s.gtp==0,"short skip prices")
	_reset(10)
	s.gtp = 120
	_check(not book.act("stock_buy","timed",0,NOW) and s.gtp == 120, "cannot buy a pair for the price of one item")
	_check(book.act("stock_buy","production",0,NOW) and s.gtp == 100 and not book.active_boost(NOW), "store without activation")
	_check(not book.act("stock_use","production",0,NOW) and book.units("production",0)==1,"no production preserves stock")
	s.generators.fiber_farmer = 1
	_check(book.act("stock_buy","skip",0,NOW) and s.gtp == 0 and Expansion.valid(s.journey),"stock survives validation")
	var restored := SaveMigration.decode(JSON.parse_string(JSON.stringify(s)), NOW)
	_check(restored.journey.stock == {"production0":1.0, "skip0":1.0}, "inventory survives JSON migration")
	restored.journey.stock.skip0 = -1
	_check(SaveMigration.decode(restored,NOW).is_empty(), "reject negative inventory")
	restored.journey.erase("stock")
	_check(SaveMigration.decode(restored,NOW).journey.stock.is_empty(), "existing v5 save without stock")
	_check(book.act("stock_use","production",0,NOW) and book.active_boost(NOW),"activate from stock")
	_check(book.act("stock_use","skip",0,NOW) and not book.act("stock_use","skip",0,NOW),"consume once")
	_reset(4)
	s.generators.fiber_farmer=1
	var before: float=eco.production(NOW).pps.num()
	s.journey.boostUntil=NOW+5000
	eco.tick(NOW+10000,10000)
	_check(is_equal_approx(Big.of(s.currentPP).num(),15*before),"split tick at boost expiry")
	_reset(10)
	s.generators.fiber_farmer=1
	s.gtp=5000
	for i: int in 3: _check(book.act("skip","",0,NOW),"time skip")
	_check(not book.act("skip","",0,NOW) and s.gtp==4700,"skip cap")
	_check(not book.act("timed", "", 0, NOW) and s.gtp == 4700, "combined purchase retired")
	for i: int in 6:
		var now := NOW + i * 900000
		_check(book.act("stock_buy", "production", 0, now) and book.act("stock_use", "production", 0, now), "boost")
		_check(not book.act("stock_use", "production", 0, now), "no additional activation")
	_check(Journey.grant_item(s, "production0") and not book.act("stock_use", "production", 0, NOW + 5400000)
			and s.gtp == 4580 and book.units("production", 0) == 1, "boost cap")
	_reset(10)
	s.ownedIapProducts.append("plumber_premium")
	for i: int in 5:
		progression.tick(NOW+i*1800000,1,0,eco.production(NOW))
		progression.tick(NOW+i*1800000+1,1,0,eco.production(NOW))
	_check(s.gtp==15 and book.capped("ad_gtp"),"premium cooldown and daily cap")


func _stock_boosters() -> void:
	_reset()
	s.gtp = 340
	for kind: String in ["tap", "production"]:
		for i: int in 3:
			_check(book.act("stock_buy", kind, i, NOW) and book.units(kind, i) == 1, "buy %s%d" % [kind,i])
	_check(s.gtp == 0 and s.cloudSpent == 340 and s.activeBoosts.is_empty(), "store six units without activation")
	_check(not book.act("stock_buy", "tap", 0, NOW), "insufficient funds")
	_check(not book.act("stock_use", "production", 0, NOW) and book.units("production", 0) == 1, "no generator preserves production boost")
	_check(book.act("stock_use", "tap", 1, NOW) and is_equal_approx(eco.production(NOW).tapPower.num(), 2.9), "tap boost on first run")
	_check(not book.act("stock_use", "tap", 2, NOW) and book.units("tap", 2) == 1, "overlap across durations denied")
	s.generators.plunger_intern = 1
	_check(book.act("stock_use", "production", 1, NOW + 100), "production can overlap tap")
	_check(s.journey.limits.boost == 1 and s.journey.limits.tap_boost == 1 and s.gtp == 0 and s.cloudSpent == 340, "one use per counter")
	var store := SaveStore.new("user://boost-%d.json" % Time.get_ticks_usec())
	var restored := store.preview_import(store.export_json(s), NOW + 200)
	_check(not restored.is_empty(), "stock and timers import")
	if restored.is_empty(): return
	_check(restored.journey.stock == {"tap0":1.0,"tap2":1.0,"production0":1.0,"production2":1.0}, "remaining stock after import")
	var imported := Journey.new(restored, Economy.new(restored, catalog))
	_check(imported.active_boost(NOW + 1_799_999, "tap") and not imported.active_boost(NOW + 1_800_000, "tap")
			and imported.active_boost(NOW + 1_800_000, "production") and not imported.active_boost(NOW + 1_800_100), "independent deadlines after import")
	var bad := restored.duplicate(true)
	bad.journey.stock.tap3 = 1
	_check(SaveMigration.decode(bad, NOW).is_empty(), "reject unknown duration")
	bad = restored.duplicate(true)
	bad.activeBoosts[0].idleMultiplier = 2
	_check(SaveMigration.decode(bad, NOW).is_empty(), "reject mislabeled multiplier")
	bad = restored.duplicate(true)
	bad.activeBoosts.append(bad.activeBoosts[0].duplicate())
	_check(SaveMigration.decode(bad, NOW).is_empty(), "reject duplicate stock timers")
	_check(book.active_boost(NOW + 1_799_999, "tap") and not book.active_boost(NOW + 1_800_000, "tap"), "tap expiry")
	_check(book.active_boost(NOW + 1_800_000, "production") and not book.active_boost(NOW + 1_800_100), "independent production expiry")
	s.journey.limits.boost = Journey.LIMITS.boost
	_check(book.act("stock_use", "tap", 0, NOW + 1_800_000), "tap restarts at exact boundary despite production limit")
	_check(not SaveMigration.decode(s, NOW + 1_800_000).is_empty(), "renewal before tick keeps valid timers")
	_check(not book.act("stock_use", "production", 2, NOW + 1_800_100) and book.units("production", 2) == 1, "production quota")
	_check(book.act("stock_use", "production", 2, NOW + DAY) and book.active_boost(NOW + DAY + 3_599_999, "production"), "new UTC day, one hour duration")
	_check(not book.capped("tap_boost") and s.journey.limits.boost == 1, "reset both quotas at UTC rollover")
	s.journey.limits.tap_boost = Journey.LIMITS.tap_boost
	_check(not book.act("stock_use", "tap", 2, NOW + DAY) and book.units("tap", 2) == 1, "tap quota")
	_check(book.act("stock_use", "production", 0, NOW + DAY + 3_600_000), "tap quota allows production")


func _paired_boosters() -> void:
	for index: int in 3:
		for first: String in ["tap", "production"]:
			_reset()
			var other := "tap" if first == "production" else "production"
			var slot := "timed" + str(index)
			s.journey.stock[slot] = 1
			_check(not book.act("stock_use", "production", index, NOW) and s.journey.stock[slot] == 1, "preserve pair without generator")
			s.generators.plunger_intern = 1
			_check(book.units(first, index) == 1 and book.units(other, index) == 1, "separate counts for " + slot)
			_check(book.act("stock_use", first, index, NOW) and not book.active_boost(NOW, other), "only " + first + " activated")
			var restored := SaveMigration.decode(JSON.parse_string(JSON.stringify(s)), NOW)
			var reloaded := Journey.new(restored, Economy.new(restored, catalog))
			_check(reloaded.units(first, index) == 0 and reloaded.units(other, index) == 1
					and not restored.journey.stock.has(slot), "one half remains after reload")
			_check(reloaded.act("stock_use", other, index, NOW + 1000) and restored.journey.stock.is_empty(), "use second half once")
			_check(restored.journey.limits.tap_boost == 1 and restored.journey.limits.boost == 1, "one use per counter")
			var deadline := NOW + int(book.rules.boostMinutes[index]) * 60_000
			_check(not reloaded.active_boost(deadline, first) and reloaded.active_boost(deadline, other)
					and not reloaded.active_boost(deadline + 1000), "independent durations for " + slot)
	_reset()
	s.journey.passBoosts = 1
	s.journey.stock = {"tap0": 1, "timed0": 1}
	_check(book.units("tap", 0) == 3 and book.units("production", 0) == 2, "mixed purchase, pass and pair")
	_check(book.act("stock_use", "tap", 0, NOW) and s.journey.stock == {"timed0":1}, "consume single before pair")
	_check(book.act("stock_use", "tap", 0, NOW + 900_000) and s.journey.passBoosts == 1, "keep ticket")
	_check(book.act("stock_use", "tap", 0, NOW + 1_800_000) and s.journey.passBoosts == 0
			and s.journey.stock == {"production0":2}, "pass half converts once, preserving other products")
	_reset()
	s.journey.stock = {"timed0": 1, "production0": ChestInventory.MAX_COUNTER}
	_check(not book.act("stock_use", "tap", 0, NOW) and s.journey.stock.timed0 == 1, "full opposite counter preserves pair")


func _boost_expiry() -> void:
	_reset()
	s.generators.plunger_intern = 100
	s.purchasedRunUpgrades.reinforced_toilet_seat = 5
	var base := eco.production(NOW)
	_check(base.dividend.m > 0, "test includes tap_from_pps")
	s.journey.stock = {"tap0":1,"production0":1,"timed0":1}
	s.journey.passBoosts = 1
	_check(book.act("stock_use", "production", 0, NOW), "production first")
	var prod := eco.production(NOW)
	_check(prod.tapPower.cmp(base.tapPower) == 0 and prod.pps.cmp(base.pps.mul(2)) == 0, "only PPS doubles")
	_check(prod.parts.boost == 2 and is_equal_approx(prod.globalMultiplier, 2 * base.globalMultiplier), "wallet shows production boost")
	_check(not book.act("stock_use", "timed", 0, NOW) and book.units("timed", 0) == 1, "preserve combined unit")
	_check(not book.act("coupon", "", 0, NOW) and s.journey.passBoosts == 1, "preserve combined coupon")
	_check(book.act("stock_use", "tap", 0, NOW + 5_000), "tap second")
	prod = eco.production(NOW + 5_000)
	var manual: Big = base.tapPower.add(base.tapPower.sub(base.dividend))
	_check(prod.tapPower.cmp(manual) == 0 and prod.dividend.cmp(base.dividend) == 0 and prod.pps.cmp(base.pps.mul(2)) == 0, "both axes double excluding dividend")
	eco.tick(NOW + 901_000, 2_000)
	_check(is_equal_approx(Big.of(s.currentPP).num(), base.pps.num() * 3), "split tick at production deadline")
	prod = eco.production(NOW + 901_000)
	_check(prod.parts.boost == 1 and prod.globalMultiplier == base.globalMultiplier, "tap boost never changes production display")
	_check(prod.tapPower.cmp(manual) == 0 and prod.pps.cmp(base.pps) == 0, "only manual tap remains doubled")
	eco.credit(eco.flush_requirement())
	_check(eco.flush(NOW + 902_000) and book.active_boost(NOW + 902_000, "tap"), "retain inventory duration through flush")
	_check(not book.act("stock_use", "timed", 0, NOW + 905_000), "legacy pair cannot bypass the split activation")
	_check(book.act("stock_use", "tap", 0, NOW + 905_000) and not book.active_boost(NOW + 905_000, "production"), "tap half after flush")


func _boost_rewards() -> void:
	_reset(100)
	var ads := RewardRules.new(preload("res://platform/policy.tres"), 60_000)
	s.generators.plunger_intern = 1
	_check(ads.can_apply(s, "income_boost", NOW), "combined ad available initially")
	_check(Journey.grant_item(s, "tap1") and Journey.grant_item(s, "production1"), "grant inventory rewards")
	_check(book.act("stock_use", "tap", 1, NOW) and not ads.can_apply(s, "income_boost", NOW), "combined ad cannot override tap timer")
	_check(book.act("stock_use", "production", 1, NOW), "both inventory rewards activate")
	s.activeBoosts.append({"label":"daily_boost","expiresAt":NOW+1_000,"tapMultiplier":2,"idleMultiplier":1})
	_check(book.breakthrough() and s.activeBoosts.size() == 2, "breakthrough keeps stock timers and clears run bonuses")
	_check(not ads.can_apply(s, "income_boost", NOW + 1_799_999) and ads.can_apply(s, "income_boost", NOW + 1_800_000), "ad eligibility at expiry")


func _starter_pause() -> void:
	_reset()
	var billing := PurchaseService.new()
	billing.setup(func()->Dictionary: return s,func()->bool: return writable,catalog.IAP_PRODUCTS,null)
	var receipt := _verified("starter_pack")
	s.generators.plunger_intern = 1
	s.journey.stock = {"tap0":1,"production1":1}
	var base := eco.production(NOW)
	_check(book.act("stock_use", "tap", 0, NOW) and book.act("stock_use", "production", 1, NOW), "stock before purchase")
	var store := SaveStore.new("user://starter-timers-%d.json" % Time.get_ticks_usec())
	var before := store.export_json(s)
	book.rotate(NOW + 1_000)
	var end := NOW + 1_000 + 7_200_000
	_check(billing._apply_verified(receipt) == "saved" and s.journey.starterBoost == end, "starter takes priority on delivery")
	var during := eco.production(end - 1)
	_check(during.tapPower.cmp(base.tapPower.mul(2)) == 0 and during.pps.cmp(base.pps.mul(2)) == 0, "starter remains x2, not x4")
	var paid := s.duplicate(true)
	var delivery := store.export_json(s)
	s = store.preview_import(delivery, NOW + 2_000)
	_check(not s.is_empty(), "reload during starter")
	if s.is_empty(): return
	eco = Economy.new(s, catalog)
	receipt.manual = true
	receipt.credit = false
	_check(billing._apply_verified(receipt) == "saved" and s.activeBoosts[0].expiresAt == end + 899_000
			and s.activeBoosts[1].expiresAt == end + 1_799_000, "restore cannot extend paused clocks twice")
	var resumed := eco.production(end)
	_check(resumed.tapPower.cmp(base.tapPower.mul(2)) == 0 and resumed.pps.cmp(base.pps.mul(2)) == 0, "resume both at starter expiry")
	resumed = eco.production(end + 899_000)
	_check(resumed.tapPower.cmp(base.tapPower) == 0 and resumed.pps.cmp(base.pps.mul(2)) == 0, "resume preserves independent durations")
	_check(eco.production(end + 1_799_000).pps.cmp(base.pps) == 0, "resumed boost ends exactly once")
	s.journey.lastTime = NOW + 2_000
	billing._revoke(receipt)
	_check(s.journey.starterBoost == 0 and s.activeBoosts[0].expiresAt == NOW + 901_000
			and s.activeBoosts[1].expiresAt == NOW + 1_801_000, "refund preserves only elapsed pause")
	var local := store.import_json(before, NOW + 2_000, paid)
	_check(not local.is_empty() and local.activeBoosts[0].expiresAt == end + 898_000, "defer imported split under local starter")
	_reset()
	s.generators.plunger_intern = 1
	s.journey.stock = {"tap0":1,"production0":1}
	receipt = _verified("starter_pack")
	_check(billing._apply_verified(receipt) == "saved" and not book.act("stock_use","tap",0,NOW)
			and not book.act("stock_use","production",0,NOW) and book.units("tap",0) == 2
			and book.units("production",0) == 2, "starter blocks both and preserves singles plus its own pair")


func _migration() -> void:
	_reset(150)
	s.erase("journey")
	s.schemaVersion=4
	s.vault.stars.resize(12)
	s.autoBuyUnlocked=true
	s.autoBuyEarned=true
	s.gtp=371
	var old := SaveMigration.decode(JSON.parse_string(JSON.stringify(s)),NOW)
	_check(not old.is_empty(),"v4 import")
	if old.is_empty(): return
	_check(old.gtp==371 and Expansion.auto_level(old)==2 and old.vault.stars.size()==15,"legacy wallet and automation")
	eco=Economy.new(old,catalog)
	var gate := 25000.0*pow(2,24)*pow(1.35,75)*pow(1.02,51)
	_check(is_equal_approx(eco.flush_requirement().num(),gate),"protect existing threshold")
	eco.credit(eco.flush_requirement())
	_check(eco.flush(NOW) and not old.journey.oldGoal and eco.flush_requirement().num()>gate*2,"new curve after protected run")
	for field: String in ["gp","xp","previewRoll","fragments","cycles"]:
		var corrupt := old.duplicate(true)
		corrupt.journey[field]=-1
		_check(SaveMigration.decode(corrupt,NOW).is_empty(),"invalid "+field)
	old.journey.previewTier="bogus"
	_check(SaveMigration.decode(old,NOW).is_empty(),"invalid chest preview")


func _refund_debt() -> void:
	_reset()
	var billing := PurchaseService.new()
	billing.setup(func()->Dictionary: return s,func()->bool: return writable,catalog.IAP_PRODUCTS,null)
	var first := _verified("gtp_small")
	var second := first.duplicate()
	second.digest = "repeat".sha256_text()
	billing._apply_verified(first)
	billing._apply_verified(second)
	GtpBalance.spend(s,123,"skin")
	_check(s.gtp==27,"refund baseline")
	writable = false
	billing._revoke(second)
	_check(s.gtp==27 and s.cloudSpent==123,"failed refund write rolls back")
	writable = true
	billing._revoke(second)
	billing._revoke(second)
	_check(s.gtp == -23 and s.cloudSpent==173,"one full refund when funds are insufficient")
	var store := SaveStore.new("user://debt-%d.json"%Time.get_ticks_usec())
	_check(store.write(s,NOW),"write debt")
	s = store.restore(NOW)
	_check(s.gtp == -23 and s.journey.first.has("gtp_small"),"persist debt and bonus history")
	_check(GtpBalance.format_balance(s.gtp)=="-23","signed HUD balance")
	_check(not Progression.new(s,catalog,Economy.new(s,catalog)).inventory.buy(0) and s.gtp == -23,"block spending while in debt")
	var debt := s.duplicate(true)
	GtpBalance.add(s,10,"mission",false)
	_check(s.gtp == -13,"partial reward repayment")
	GtpBalance.add(s,13,"mission",false)
	_check(s.gtp==0,"exact repayment")
	GtpBalance.add(s,3,"mission",false)
	_check(s.gtp==3,"surplus reward")
	s = debt
	var third := first.duplicate()
	third.digest = "again".sha256_text()
	billing._apply_verified(third)
	billing._apply_verified(third)
	_check(s.gtp==27,"repeat purchase repays debt once with no bonus")
	billing._revoke(first)
	_check(s.gtp == -73,"first refund includes bonus")
	var fresh := store.reset(s,NOW)
	_check(fresh.get("gtp",0)==-73 and fresh.cloudSpent==273,"reset preserves debt")


func _boost_isolation() -> void:
	_reset(2)
	s.generators.plunger_intern = 20
	s.purchasedRunUpgrades = {"run_pump":1, "reinforced_toilet_seat":5}
	s.journey.stock = {"tap1":1, "production1":1, "skip4":1}
	var base := eco.production(NOW)
	var quoted := eco.generator_pps("plunger_intern", 20, NOW)
	_check(book.act("stock_use", "tap", 1, NOW) and book.act("stock_use", "production", 1, NOW), "activate both split items")
	var prod := eco.production(NOW)
	_check(eco.generator_pps("plunger_intern", 20, NOW).cmp(quoted.mul(2)) == 0, "double generator quote")
	_check(eco.generator_pps("plunger_intern", 20, NOW + 1_800_000).cmp(quoted) == 0, "quote expires with boost")
	eco.tick(NOW + 1_000, 1_000)
	var per_second: Big = base.tapPower.mul(base.autoTaps).add(base.pps.mul(2))
	_check(base.autoTaps > 0 and Big.of(s.currentPP).cmp(per_second) == 0, "automatic taps never use Double Tap")
	for id: String in ["golden_poop", "golden_rain", "mega_clog", "plumber_inspection"]:
		var run := {"defId":id, "type":id}
		var expected := progression.events._reward_pp(run, base)
		_check(progression.events._reward_pp(run, prod).cmp(expected) == 0, "stock does not inflate " + id)
	s.tapCount = 19 # The twentieth tap guarantees the first critical.
	var hit := eco.tap(NOW + 1_000)
	var critical: Big = base.tapPower.sub(base.dividend).mul(2 * base.critMultiplier).add(base.dividend)
	_check(hit.crit and is_equal_approx(hit.gained.num(), critical.num()), "critical doubles manual part only")
	var before := Big.of(s.currentPP)
	_check(book.act("stock_use","skip",4,NOW + 1_000) and Big.of(s.currentPP).cmp(before.add(base.pps.mul(1800))) == 0, "instant excludes split boosts")
	var ads := RewardRules.new(preload("res://platform/policy.tres"), 60_000)
	before = Big.of(s.currentPP)
	_check(ads.apply(s, "instant_pps", NOW + 1_000, eco, progression)
			and Big.of(s.currentPP).cmp(before.add(base.pps.mul(60))) == 0, "legacy instant ad excludes split boosts")
	s.inventoryChests.regular = 1
	s.inventoryKeys.regular = 1
	s.journey.previewTier = "regular"
	s.journey.previewRoll = 7
	before = Big.of(s.currentPP)
	var skips := book.units("skip", 3)
	_check(progression.inventory.open("regular") and book.units("skip", 3) == skips + 2
			and Big.of(s.currentPP).cmp(before) == 0, "chest adds unused skips during active boosts")
	eco.credit(eco.flush_requirement())
	_check(eco.flush(NOW + 1_000) and Big.of(s.currentPP).cmp(eco.production(NOW + 1_800_000).pps.mul(300)) == 0, "flush grant uses normal PPS")


func _offline_stock() -> void:
	# Return before, at and after expiry, including a long absence over the cap.
	for seconds: int in [600, 900, 1_800, 36_000]:
		_reset()
		s.generators.plunger_intern = 10
		var base: Big = eco.production(NOW).pps
		s.journey.stock.production0 = 1
		_check(book.act("stock_use", "production", 0, NOW), "offline activation")
		var back := NOW + seconds * 1_000
		OfflineRewards.stage(s, back, eco.production(back))
		var eligible := mini(seconds, 28_800)
		var expected := base.mul(eligible + mini(eligible, 900)).mul(Expansion.efficiency(s, back))
		_check(s.offlineReward.awayMs == eligible * 1_000 and Big.of(s.offlineReward.earned).cmp(expected) == 0,
				"offline boost overlap for %d seconds" % seconds)
		OfflineRewards.stage(s, back + DAY, eco.production(back + DAY))
		_check(OfflineRewards.claim(s) and Big.of(s.currentPP).cmp(expected) == 0, "pending offer stays frozen")
	_reset()
	s.generators.plunger_intern = 10
	var rate: Big = eco.production(NOW).pps
	s.journey.stock.production1 = 1
	book.act("stock_use", "production", 1, NOW)
	s.lastActiveTimestamp = NOW + 300_000
	Expansion.set_starter_boost(s, s.lastActiveTimestamp, NOW + 900_000)
	var back := NOW + 1_200_000
	OfflineRewards.stage(s, back, eco.production(back))
	_check(Big.of(s.offlineReward.earned).cmp(rate.mul(900 + 300).mul(Expansion.efficiency(s, back))) == 0,
			"only resumed stock time counts after Starter pause")
