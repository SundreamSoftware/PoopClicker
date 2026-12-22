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
	_check(book.act("stock_buy","timed",0,NOW) and s.gtp == 100 and not book.active_boost(NOW), "store without activation")
	_check(not book.act("stock_use","timed",0,NOW) and book.units("timed",0)==1,"no production preserves stock")
	s.generators.fiber_farmer = 1
	_check(book.act("stock_buy","skip",0,NOW) and s.gtp == 0 and Expansion.valid(s.journey),"stock survives validation")
	var restored := SaveMigration.decode(JSON.parse_string(JSON.stringify(s)), NOW)
	_check(restored.journey.stock == {"timed0":1.0, "skip0":1.0}, "inventory survives JSON migration")
	restored.journey.stock.skip0 = -1
	_check(SaveMigration.decode(restored,NOW).is_empty(), "reject negative inventory")
	restored.journey.erase("stock")
	_check(SaveMigration.decode(restored,NOW).journey.stock.is_empty(), "existing v5 save without stock")
	_check(book.act("stock_use","timed",0,NOW) and book.active_boost(NOW),"activate from stock")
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
	for i: int in 6:
		_check(book.act("timed","",0,NOW+i*900000),"boost")
		_check(not book.act("timed","",0,NOW+i*900000),"no stacking")
	_check(not book.act("timed","",0,NOW+5400000) and s.gtp==4580,"boost cap")
	_reset(10)
	s.ownedIapProducts.append("plumber_premium")
	for i: int in 5:
		progression.tick(NOW+i*1800000,1,0,eco.production(NOW))
		progression.tick(NOW+i*1800000+1,1,0,eco.production(NOW))
	_check(s.gtp==15 and book.capped("ad_gtp"),"premium cooldown and daily cap")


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
