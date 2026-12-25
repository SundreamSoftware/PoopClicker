extends SceneTree
## Private fixtures only. No account, device identifier, network or real purchase.
const DAY := Expansion.DAY
const NOW := 1767225600000
var checks := 0
var errors := 0
var folder := ""
var app: GameRoot
var game: GameSession
var bridge := PlatformSuite.TestBridge.new()

class Collector:
	extends RefCounted
	var events: Array = []
	func request(op: String,payload: String) -> void:
		if op=="track": events.append(JSON.parse_string(payload))

func _initialize() -> void:
	_run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks+=1
	if not ok:
		errors+=1
		printerr("Retention failed ",label)

func settle() -> void:
	for frame: int in 6: await process_frame

func capture(tag: String) -> void:
	if folder.is_empty(): return
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(folder.path_join(tag+".png"))==OK,tag)

func _domain() -> void:
	var s := SaveSchema.fresh(NOW)
	s.journey.starter = NOW-1000
	s.flushCount = 2
	var o: Dictionary = s.offers
	var stock := {"starter_pack":true}
	check(ContextOffers.select(s,NOW,stock)=="","no card before F3")
	s.flushCount = 3
	check(ContextOffers.select(s,NOW,{})=="","no default catalog")
	check(ContextOffers.select(s,NOW,stock)=="starter_pack","starter window")
	check(ContextOffers.select(s,ContextOffers.starter_end(s),stock)=="","window end exclusive")
	ContextOffers.shown(s,"starter_pack",NOW)
	check(ContextOffers.select(s,NOW+DAY,stock)=="","never repeat starter")
	o.manual = 99
	stock = {"auto_buy_1":true}
	check(ContextOffers.select(s,NOW+DAY,stock)=="","99 manual actions")
	o.manual = 100
	check(ContextOffers.select(s,NOW-DAY,stock)=="" and ContextOffers.select(s,NOW+DAY-1,stock)=="","clock rollback and rolling day")
	check(ContextOffers.select(s,NOW+DAY,stock)=="auto_buy_1","manual threshold")
	ContextOffers.shown(s,"auto_buy_1",NOW+DAY)
	o.capped = 2
	stock = {"plumber_premium":true}
	check(ContextOffers.select(s,NOW+2*DAY,stock)=="","2 capped claims")
	o.capped = 3
	s.paidOfflineCapHours = 4
	check(ContextOffers.select(s,NOW+2*DAY,stock)=="","legacy capacity")
	s.paidOfflineCapHours = 0
	check(ContextOffers.select(s,NOW+2*DAY,stock)=="plumber_premium","third capped claim")
	ContextOffers.shown(s,"plumber_premium",NOW+2*DAY)
	stock = {"remove_ads":true}
	for i: int in 3: ContextOffers.watched(o,NOW+7*DAY-1)
	check(ContextOffers.select(s,NOW+7*DAY-1,stock)=="","rolling week")
	check(ContextOffers.select(s,NOW+7*DAY,stock)=="","UTC day resets ad eligibility")
	for i: int in 3: ContextOffers.watched(o,NOW+7*DAY)
	check(ContextOffers.select(s,NOW+7*DAY,stock)=="remove_ads","third watched ad")
	s.journey.season = floori(NOW/float(DAY*30))+3
	stock = {"plumber_pass":true}
	var start := ContextOffers.season_end(s.journey.season-1)
	check(ContextOffers.select(s,start,stock)=="plumber_pass","season start")
	ContextOffers.shown(s,"plumber_pass",start)
	check(ContextOffers.select(s,start+DAY,stock)=="","once per season")
	s.journey.season += 1
	check(ContextOffers.select(s,start+30*DAY,stock)=="plumber_pass","new season")
	var old := SaveSchema.fresh(NOW)
	old.erase("offers")
	old.settings.erase("hideOffers")
	var decoded := SaveMigration.decode(old,NOW)
	check(decoded.offers==ContextOffers.fresh() and not decoded.settings.hideOffers,"existing v5")
	decoded.offers.manual = -1
	check(SaveMigration.decode(decoded,NOW).is_empty(),"malformed history rejected")

func _reward_stock(path: String) -> void:
	var service := PlatformService.new()
	service.policy = service.policy.duplicate()
	service.policy.desktop_premium = false
	root.add_child(service)
	game = GameSession.new()
	game.start(SaveStore.new(path),service,NOW)
	var slot := service.ads.rewarded
	slot.bind(bridge,"fixture",true)
	slot.allow(true)
	slot.receive("loaded",1)
	check(game.act("ad_x2"),"open reward")
	slot.receive("closed",1)
	check(game.stock_ad_wait("ad_x2") == 0 and game.save.journey.stock.is_empty()
			and not game.save.journey.limits.has("income_boost"), "cancel costs no quota")
	var store := JourneyPage.new()
	var chests := ShopPage.new()
	chests.shelf = "chest_store"
	root.add_child(store)
	root.add_child(chests)
	store.setup(game, "store")
	chests.setup(game, "boosts")
	check(store._reward_buttons.ad_x2.text.contains(store.tr("V_loading_ad")), "separate loading state")
	slot.receive("failed", 2)
	store.refresh()
	check(store._reward_buttons.ad_x2.text.contains(store.tr("V_no_ad")), "unavailable after failed load")
	service._refresh_ads()
	var serial := 3
	for round_index in 5:
		var start := game.now
		for placement: String in ["ad_x2", "ad_tap", "ad_skip", "ad_regular"]:
			slot.receive("loaded",serial)
			var page: PanelPage = chests if placement == "ad_regular" else store
			page.refresh()
			check(not page._reward_buttons[placement].disabled, "ready " + placement)
			page._reward_buttons[placement].pressed.emit()
			check(slot.showing(), "independent reward " + placement)
			slot.receive("earned",serial - 1)
			slot.receive("earned",serial)
			slot.receive("earned",serial)
			slot.receive("closed",serial)
			serial += 1
			check(game.stock_ad_wait(placement) == 60_000, "one minute after earned")
			if placement == "ad_x2":
				check(game.save.journey.stock.production0 == round_index + 1
						and game.save.journey.stock.get("tap0", 0) == round_index
						and game.can_reward("ad_tap"), "production keeps tap available")
			if placement == "ad_tap":
				check(game.save.journey.stock.tap0 == round_index + 1
						and game.save.journey.stock.production0 == round_index + 1,
						"one item per ad despite duplicate callbacks")
			if round_index == 0 and placement == "ad_x2":
				var reload_save := SaveStore.new(path).restore(game.now)
				check(reload_save.rewardedCooldowns.stockReadyAt.ad_x2 == game.now + 60_000, "cooldown persisted")
				check(reload_save.rewardedCooldowns.stockReadyAt.ad_regular == 0
						and reload_save.rewardedCooldowns.stockReadyAt.ad_tap == 0
						and not reload_save.journey.limits.has("ad_tap"), "independent on restore")
				var legacy := reload_save.duplicate(true)
				legacy.rewardedCooldowns.erase("stockReadyAt")
				check(SaveMigration.decode(legacy,game.now).rewardedCooldowns.stockReadyAt.ad_x2 == 0, "previous save")
			if round_index == 0:
				page.refresh()
				var claim: Button = page._reward_buttons[placement]
				check(claim.disabled and claim.text.contains("1:00"),"visible countdown " + placement)
			game.now += 1000
		game.now = start + 59_999
		slot.receive("loaded",serial)
		check(not game.act("ad_x2"), "blocked at 59.999 s")
		game.now += 1
		store.refresh()
		check(game.stock_ad_wait("ad_x2") == 0 and game.stock_ad_wait("ad_tap") == 1000
				and game.stock_ad_wait("ad_skip") == 2000, "separate expiry")
		check(store._reward_buttons.ad_x2.disabled == (round_index == 4), "button updates at expiry")
		game.now += 3000
	for placement: String in Journey.REWARD_ITEMS:
		check(game.save.journey.limits.get(Journey.reward_key(placement)) == 5
				and not game.act(placement) and slot.ready(), "sixth ad blocked before display " + placement)
	store.free()
	chests.free()
	check(not service.can_apply("income_boost",game.now), "direct reward shares daily cap")
	var restored := SaveStore.new(path).restore(game.now)
	var stock: Dictionary = restored.journey.stock
	check(stock.size() == 3 and stock.get("tap0") == 5 and stock.get("production0") == 5
			and stock.get("skip3") == 5 and restored.inventoryChests.regular == 5, "stock survives restart")
	var saved_book := Journey.new(restored, Economy.new(restored, game.catalog))
	check(not saved_book.capped("tap_boost") and not saved_book.capped("boost"), "activation caps unaffected")
	check(saved_book.act("stock_use", "tap", 0, game.now) and saved_book.units("tap", 0) == 4
			and saved_book.units("production", 0) == 5 and not saved_book.active_boost(game.now, "production"),
			"ad stock usable independently before first generator")
	check(restored.inventoryKeys.regular==0 and restored.journey.limits.ad_skip==5,"no key and saved limit")
	game.now = NOW + DAY
	game.progress.journey.rotate(game.now)
	for placement: String in Journey.REWARD_ITEMS:
		check(game.can_reward(placement),"UTC reset " + placement)
	for i: int in 5:
		slot.receive("loaded",serial)
		check(game.act("ad_tap"), "tap-only ad")
		slot.receive("earned",serial)
		slot.receive("closed",serial)
		serial += 1
		game.now += 60_000
	check(not game.can_reward("ad_tap") and game.can_reward("ad_x2") and not service.can_apply("income_boost", game.now),
			"five tap ads block only tap and the legacy combined grant")
	check(game.save.journey.stock.tap0 == 10 and game.save.journey.stock.production0 == 5
			and not game.save.journey.limits.has("income_boost"), "tap-only ads leave production at five remaining")
	service.queue_free()
	game = null


func _actions(path: String) -> void:
	var service := PlatformService.new()
	root.add_child(service)
	game = GameSession.new()
	game.start(SaveStore.new(path),service,NOW)
	var s := game.save
	var backup := game.store.export_json(s)
	s.currentPP = Big.of(1e12).data()
	check(game.act("buy","plunger_intern",10) and s.offers.manual==1,"bulk click counted once")
	check(game.economy.buy("plunger_intern",1) and s.offers.manual==1,"automatic purchase excluded")
	check(not game.act("buy","plunger_intern",-1) and s.offers.manual==1,"failed action excluded")
	for hours: int in [1,8,9,10]:
		s.lastActiveTimestamp = NOW-hours*3600000
		OfflineRewards.stage(s,NOW,game.economy.production(NOW))
		var saved := game.store.preview_import(game.store.export_json(s),NOW)
		check(saved.offlineReward.atCap==(hours>=8),"snapshot at cap")
		check(game.act("offline") and not game.act("offline"),"single claim")
	check(s.offers.capped==3,"three capped claims")
	check(game._offline_extension()==4,"full extension")
	game.production.offlineCapHoursBonus = 15
	check(game._offline_extension()==1,"only the actual hour left")
	game.production.offlineCapHoursBonus = 16
	check(game._offline_extension()==0,"no upgrade at cap")
	var ad := service.ads.rewarded
	ad.bind(bridge,"fixture",true)
	ad.allow(true)
	ad.receive("loaded",1)
	ad.show(func()->void: pass)
	ad.receive("impression",1)
	ad.receive("closed",1)
	check(s.offers.ads==0,"cancelled ad")
	ad.receive("loaded",2)
	ad.show(func()->void: pass)
	ad.receive("earned",2)
	ad.receive("earned",2)
	ad.receive("closed",2)
	var screen := service.ads.interstitial
	screen.bind(bridge,"fixture",false)
	screen.allow(true)
	screen.receive("loaded",1)
	screen.show()
	screen.receive("impression",1)
	screen.receive("impression",1)
	screen.receive("closed",1)
	screen.receive("closed",1)
	check(s.offers.ads==2,"idempotent SDK callbacks")
	var collector := Collector.new()
	service.analytics.bridge = collector
	service.analytics.enable(false)
	game.tap()
	check(collector.events.is_empty(),"no transmission before consent")
	service.analytics.enable(true)
	game.tap()
	game.advance(60000)
	service.analytics.enable(false)
	var pulses := collector.events.filter(func(e: Dictionary)->bool: return e.name=="activity")
	check(pulses.size()==2 and pulses[0].data.count==0 and pulses[1].data.count==1 and pulses[1].data.playSeconds==60,"consented taps only")
	var before := collector.events.size()
	game.advance(60000)
	check(before==collector.events.size(),"revocation")
	s.journey.starter = NOW-5000
	ContextOffers.shown(s,"starter_pack",NOW)
	game.act("setting","hideOffers",1)
	var bad := s.duplicate(true)
	bad.offers.ads = 4
	check(not game.import_text(game.store.export_json(bad)) and game.save.settings.hideOffers,"rejected import leaves live state")
	check(game.import_text(backup) and game.save.settings.hideOffers and game.save.offers.starter_pack and game.save.journey.starter==NOW-5000,"old import respects local suppression")
	check(game.act("reset") and game.save.settings.hideOffers and game.save.offers.starter_pack,"reset respects suppression")
	game.persist()
	var file := FileAccess.open(path,FileAccess.WRITE)
	file.store_string("invalid")
	file.close()
	var store := SaveStore.new(path)
	var restored := store.restore(game.now)
	check(store.recovered and restored.settings.hideOffers and restored.offers.starter_pack,"backup recovery")
	service.queue_free()
	game = null

func _screen(locale: String, size: Vector2i, path: String) -> void:
	root.size = size
	await settle()
	app = (load("res://main/main.tscn") as PackedScene).instantiate()
	app.storage_path = path
	root.add_child(app)
	app.clock.stop()
	app.dialogs._ack("skip")
	game = app.game
	game.act("language",locale)
	game.act("setting","reducedMotion",1)
	var s := game.save
	s.flushCount = 3
	s.journey.starter = game.now-5000
	s.totalPlayTimeMs = 599999
	s.generators = {"plunger_intern":1,"fiber_farmer":1}
	s.currentPP = Big.of(9e125 if size.x==320 else 530).data()
	s.gtp = 1234567 if size.x==320 else 60
	s.flushPower = 1234567 if size.x==320 else 38
	app.navigate("play")
	var bill := game.platform.billing
	bill.setup(game._get_save,game.persist,game.catalog.IAP_PRODUCTS,bridge)
	var rows := []
	for id: String in ContextOffers.PRODUCTS:
		rows.append({"sku":PurchaseService.PACKAGE+"."+id,"price":"9,99 zł","title":tr("P_offer_"+id),"description":""})
	bill.handle("catalog",{"products":rows})
	app.navigate("play")
	check(not app.shop_marker.visible and not s.offers.latest,"first ten minutes")
	s.totalPlayTimeMs += 1
	game.economy.combo = 3
	app.navigate("play")
	check(not s.offers.latest,"combo")
	game.economy.combo = 0
	game.economy.frenzy_until = game.now+1
	app.navigate("play")
	check(not s.offers.latest,"frenzy")
	game.economy.frenzy_until = 0
	s.journey.bossDue = true
	app.navigate("play")
	check(not s.offers.latest,"boss")
	s.journey.bossDue = false
	game.progress.events.last_result = {"taps":10,"target":30}
	game.progress.event_resolved.emit("mega_clog",false,0,Big.new())
	app.navigate("play")
	check(not s.offers.latest,"loss")
	game.now += ContextOffers.QUIET_MS
	s.lastEventActivityAt = game.now
	app.notice.clear()
	app.navigate("daily")
	game._refresh()
	check(not s.offers.latest and not app.shop_marker.visible,"daily page")
	app.dialogs.factors()
	app.navigate("play")
	check(not s.offers.latest,"modal")
	app.dialogs.close()
	s.flushCount = 2
	app.navigate("play")
	await settle()
	check(app.shop_marker.visible and not s.offers.latest,"badge only")
	var y := app.dashboard.field.size.y
	s.flushCount = 3
	app.navigate("play")
	await settle()
	var panel := app.dashboard
	if not app.wide:
		check(panel.promo_tile.is_visible_in_tree(), "compact offer")
		panel.promo_tile.pressed.emit()
		await settle()
	check(panel.offer.is_visible_in_tree() and panel.offer_title.text.contains("9,99") and s.offers.starter_pack,"localized price")
	check(panel.field.size.y==y and panel.dismiss.get_global_rect().end.x<=app.size.x and panel.dismiss.size.y>=44,"stable, accessible card")
	var tag := locale+"-"+str(size.x)
	await capture(tag+"-starter")
	if size.x==360:
		panel.offer_button.pressed.emit()
		await settle()
		var shop := app.panels.page as ShopPage
		check(shop.area=="premium" and shop.entries.has("starter_pack") and bridge.last!="buy","navigation without purchase")
		var title := shop.entries.starter_pack.note.text
		game.advance(1100)
		check(title!=shop.entries.starter_pack.note.text,"live clock")
		await capture(tag+"-shop")
		app.navigate("store")
		await settle()
		var tile := app.panels.page.find_child("ShowPremium",true,false) as Button
		check(tile != null and tile.accessibility_name.contains("9,99 zł") and tile.accessibility_name.contains("Starter Pack"), "featured live catalog card")
		await capture(tag+"-featured")
		if tile:
			tile.pressed.emit()
			await settle()
			check(app.tab=="packages" and bridge.last!="buy", "premium details without payment")
	else:
		panel.dismiss.pressed.emit()
	app.navigate("play")
	check(not panel.offer.visible,"dismissal and click are final")
	game.now = ContextOffers.starter_end(s)
	s.lastEventActivityAt = game.now
	check(not bill.purchase("starter_pack",game.now),"purchase refused exactly at expiry")
	s.flushCount = 99
	s.journey.longWon = 4
	if size.x!=320: s.flushPower = 1002
	game.advance(1)
	app.notice.clear()
	app.navigate("flush")
	await settle()
	var page := app.panels.page as PrestigePage
	check(s.offers.passSeason==0,"unrendered card not charged")
	check(page.entries.bonus.note.text.contains("#100 ×34") and not app.shop_marker.visible,"next pace and expiry")
	await capture(tag+"-pace")
	app.dialogs.factors()
	check(app.dialogs.detail.text.contains(tr("U_MULT_pace")) and not app.dialogs.detail.text.contains("U_MULT_"),"factor labels")
	app.dialogs.close()
	game.progress.journey.rotate(game.now)
	app.navigate("play")
	await settle()
	if panel.promo_tile.visible: panel.promo_tile.pressed.emit()
	check(s.offers.passSeason==s.journey.season and panel.offer_note.text.contains(ContextOffers.end_date(s.journey.season)) and panel.offer.is_visible_in_tree(),"visible season deadline")
	await capture(tag+"-pass")
	if size.x==320:
		for id: String in ["plumber_premium","remove_ads","auto_buy_1"]:
			panel.show_offer({"id":id,"hours":1,"price":"49,99 zł"})
			await settle()
			for label: Label in [panel.offer_title,panel.offer_note]:
				var width := label.get_theme_font("font").get_string_size(label.text,HORIZONTAL_ALIGNMENT_LEFT,-1,label.get_theme_font_size("font_size")).x
				check(width<=label.size.x,"fit "+label.text)
	app.navigate("premium")
	var season_shop := app.panels.page as ShopPage
	check(season_shop.entries.plumber_pass.note.text.contains(ContextOffers.end_date(s.journey.season)) and not season_shop.entries.has("starter_pack"),"shop deadline, expired SKU removed")
	app.navigate("settings")
	var settings := app.panels.page
	settings.entries.hideOffers.action.pressed.emit()
	await settle()
	check(s.settings.hideOffers and not app.shop_marker.visible,"durable toggle")
	app.queue_free()
	await settle()

func _gtp_screen(locale: String) -> void:
	root.size = Vector2i(320,568)
	app = (load("res://main/main.tscn") as PackedScene).instantiate()
	app.storage_path = "user://gtp-ui-%d.json" % Time.get_ticks_usec()
	root.add_child(app)
	app.clock.stop()
	app.dialogs._ack("skip")
	game = app.game
	game.act("language",locale)
	var bill := game.platform.billing
	bill.setup(game._get_save,game.persist,game.catalog.IAP_PRODUCTS,bridge)
	var sku := PurchaseService.PACKAGE + ".gtp_small"
	bill.handle("catalog",{"products":[{"sku":sku,"price":"4,99 zł","title":"30 GTP","description":"30 GTP"}]})
	app.navigate("packages")
	await settle()
	var page := app.panels.page as ShopPage
	var row: PanelEntry = page.entries.gtp_small
	check(row.heading.text=="35 GTP" and row.note.visible and row.detail.text.contains("+ 5") and row.note.text.contains("+15%"),"first purchase split "+locale)
	check(row.action.text=="4,99 zł" and row.action.get_global_rect().end.x <= app.size.x+1,"price accessible "+locale)
	var record := {"digest":"first".sha256_text(),"sku":sku,"credit":true,"packVersion":2}
	bill.handle("verified",record)
	await settle()
	row = page.entries.gtp_small
	check(game.save.gtp==35 and row.heading.text=="30 GTP" and not row.note.visible and not row.detail.visible,"live bonus removal "+locale)
	record.digest = "second".sha256_text()
	bill.handle("verified",record)
	await settle()
	check(game.save.gtp==65,"second purchase "+locale)
	app.queue_free()
	await settle()


func _run() -> void:
	await _gtp_screen("pl")
	await _gtp_screen("en")
	var args := OS.get_cmdline_user_args()
	if args.size() and DisplayServer.get_name()!="headless":
		folder = args[0]
		DirAccess.make_dir_recursive_absolute(folder)
	_domain()
	for i: int in 8:
		var path := "user://retention-%d-%d.json"%[OS.get_process_id(),Time.get_ticks_usec()]
		if i==0: _actions(path)
		elif i==7: _reward_stock(path)
		else: await _screen("pl" if i<=3 else "en",[Vector2i(320,568),Vector2i(360,800),Vector2i(1280,800)][(i-1)%3],path)
		for suffix: String in ["",".bak",".tmp",".before-import"]:
			if FileAccess.file_exists(path+suffix):
				DirAccess.remove_absolute(ProjectSettings.globalize_path(path+suffix))
	print("Retention %d checks, %d failures"%[checks,errors])
	quit(int(errors>0))
