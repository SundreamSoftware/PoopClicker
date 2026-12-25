class_name GameSession
extends RefCounted
## Composition root for one player. No scene or rendering dependency.
signal changed
signal event_resolved(id: String, success: bool, gtp: int, pp: Big)
signal achievement_unlocked(id: String)
signal tapped(result: Dictionary)
signal trial_tapped
signal room_repaired(id: String, stars: int)
signal room_unlocked(id: String)
signal audio_preview
signal completed(action: String, id: String)
signal problem(reason: String)

var save: Dictionary
var use_era := false
var catalog: Dictionary = GameCatalog.load_data()
var economy: Economy
var progress: Progression
var production: Dictionary
var platform: PlatformService
var store: SaveStore
var now: int
var paused: bool = false
var modal_active := false
var last_flush_gain := 0.0
var last_buy_increase := Big.new()
var _unsaved_ms: int = 0
var _generation: int = 0
var _collecting := false
var _sample_ms := 0
var _manual_taps := 0
var _card := ""
var _card_season := 0
var _card_seen := false

func start(storage: SaveStore, services: PlatformService, timestamp: int) -> void:
	store = storage
	platform = services
	now = timestamp
	save = store.restore(now)
	_prepare_campaign(save)
	# Selective Auto Backup excludes this local consent marker.
	if OS.has_feature("android") and not FileAccess.file_exists("user://analytics.optin"):
		save.settings.analytics = false
	platform.changed.connect(_platform_changed)
	platform.failed.connect(problem.emit)
	platform.billing.fulfilled.connect(_purchase_confirmed)
	platform.billing.restored.connect(completed.emit.bind("restored", ""))
	platform.frenzy_check = _frenzy_active
	platform.analytics.collection_changed.connect(_collection_changed)
	platform.ads.rewarded.watched.connect(_ad_watched)
	platform.ads.interstitial.watched.connect(_ad_watched)
	platform.setup(_get_save, persist, catalog)
	_install(save, true)
	if platform.cloud.native:
		platform.cloud.bind_session(self)
	if store.recovered:
		problem.emit("recovered")

func _purchase_confirmed(id: String) -> void:
	completed.emit("purchased", id)

func _frenzy_active() -> bool:
	return economy != null and economy.frenzy_until > now

func _get_save() -> Dictionary:
	return save

func _prepare_campaign(data: Dictionary) -> void:
	if use_era or data.has("era"):
		EraRules.enable(data)
		catalog = EraEconomy.catalog()

func _install(data: Dictionary, count_session: bool) -> void:
	_prepare_campaign(data)
	_generation += 1
	_card = ""
	_sample_ms = 0
	_manual_taps = 0
	save = data
	if count_session:
		save.sessionsCount += 1
	economy = Economy.new(save, catalog)
	progress = Progression.new(save, catalog, economy)
	_connect_run()
	production = economy.production(now)
	var away: int = OfflineRewards.stage(save, now, production)
	progress.bootstrap(now, away)
	TranslationServer.set_locale(save.settings.language)
	platform.track("session_start", {"sessionsCount": save.sessionsCount})
	_refresh()
	persist()

func _connect_run() -> void:
	progress.journey.tracked.connect(platform.track)
	economy.bought.connect(_track_purchase)
	progress.event_resolved.connect(_resolved)
	progress.rooms.repaired.connect(room_repaired.emit)
	progress.rooms.unlocked.connect(room_unlocked.emit)
	progress.achievement_unlocked.connect(achievement_unlocked.emit)

func _resolved(id: String, success: bool, gtp: int, pp: Big) -> void:
	if not success:
		save.offers.quietUntil = maxi(save.offers.quietUntil,now+ContextOffers.QUIET_MS)
	event_resolved.emit(id,success,gtp,pp)

func _ad_watched() -> void:
	ContextOffers.watched(save.offers,now)
	if not paused: persist()

func _collection_changed(enabled: bool) -> void:
	_collecting = enabled
	_sample_ms = 0
	_manual_taps = 0
	if enabled: _activity("start")

func _activity(kind: String) -> void:
	if not _collecting: return
	platform.track("activity",{"type":kind,"seconds":_sample_ms/1000,"count":_manual_taps,
		"playSeconds":save.totalPlayTimeMs/1000,"balance":save.gtp,"flush":save.flushCount,
		"cycle":save.journey.cycles,"sessionsCount":save.sessionsCount})
	_sample_ms = 0
	_manual_taps = 0

func offers_allowed() -> bool:
	return not (paused or modal_active or save.settings.hideOffers or save.totalPlayTimeMs<600_000
		or save.activeEvent!=null or save.journey.bossDue or save.dailyDumpState.activeRuntime!=null
		or save.offlineReward!=null or economy.combo>0 or _frenzy_active() or now<save.offers.quietUntil
		or platform.ads.rewarded.showing() or platform.ads.interstitial.showing() or not platform.billing_available())

func _offline_extension() -> int:
	# Quote only the hours a player can actually use under the global limit.
	var current: float = catalog.ECONOMY.offlineCapHoursBase + production.offlineCapHoursBonus
	var room := floori(catalog.OFFLINE_POLICY.maximumCapHours-current)
	for item: Dictionary in catalog.IAP_PRODUCTS:
		if item.id=="plumber_premium":
			return clampi(room,0,int(item.grants.offlineCapHours))
	return 0

func offer_view(on_play: bool) -> Dictionary:
	var view := {"badge":false,"id":"","price":""}
	if not offers_allowed():
		_card = ""
		return view
	var available := {}
	for item: Dictionary in platform.products(now): available[item.id] = item.price
	if available.has("plumber_premium") and save.offers.capped>=3:
		view.hours = _offline_extension()
		if not view.hours: available.erase("plumber_premium")
	view.badge = available.has("starter_pack") and ContextOffers.eligible(save,"starter_pack",now)
	if not on_play:
		_card = ""
		return view
	if not _card.is_empty() and (not available.has(_card) or not ContextOffers.eligible(save,_card,now)
			or (_card=="plumber_pass" and save.journey.season!=_card_season)):
		_card = ""
	if _card.is_empty():
		_card = ContextOffers.select(save,now,available)
		if _card.is_empty(): return view
		_card_season = save.journey.season
		_card_seen = false
		view.confirm = true
	view.id = _card
	view.price = available[_card]
	return view

func confirm_offer(id: String) -> void:
	if id.is_empty() or _card!=id or _card_seen or not offers_allowed(): return
	_card_seen = true
	ContextOffers.shown(save,id,now)
	if not persist():
		_card = ""
		return
	platform.track("offer_shown",{"product":id,"flush":save.flushCount})

func close_offer(open_shop: bool) -> String:
	confirm_offer(_card)
	var id := _card
	_card = ""
	if id.is_empty() or not offers_allowed(): return ""
	platform.track("offer_open" if open_shop else "offer_dismiss",{"product":id})
	return id

func _track_purchase(id: String, count: int) -> void:
	platform.track("generator_buy",{"id":id,"count":count,"flush":save.flushCount})

func _platform_changed() -> void:
	if progress and not paused:
		progress.sync(now)
		_refresh()

func _refresh() -> void:
	production = economy.production(now)
	changed.emit()

func advance(elapsed_ms: int) -> void:
	if paused or elapsed_ms <= 0:
		return
	now += elapsed_ms
	if platform.cloud.native: platform.cloud.tick(elapsed_ms)
	_unsaved_ms += elapsed_ms
	economy.tick(now, elapsed_ms)
	if _collecting:
		_sample_ms += elapsed_ms
		if _sample_ms>=60_000: _activity("pulse")
	production = economy.production(now)
	progress.tick(now, elapsed_ms, economy.rolling_cps, production)
	if _unsaved_ms >= 2000 or progress.urgent_save:
		persist()
	changed.emit()

func tap() -> void:
	if paused or save.offlineReward != null or save.dailyDumpState.activeRuntime != null:
		return
	var result: Dictionary = economy.tap(now)
	if _collecting: _manual_taps += 1
	progress.tap(now, production)
	platform.track("first_tap" if save.tapCount == 1 else "tap")
	tapped.emit(result)
	_refresh()
	if progress.urgent_save:
		persist()

func flush_visible() -> bool:
	return progress.journey.reached(1) or Big.of(save.runPPEarned).gte(economy.flush_requirement())


func act(action: String, id: String = "", amount: int = 1) -> bool:
	if paused:
		return false
	if save.has("era") and action in ["flush","breakthrough"]:
		return _commit_transition(action)
	if action == "reroll" and (not id.is_valid_int() or not progress.can_reroll(id.to_int(), now)):
		return false
	if Journey.REWARD_ITEMS.has(action):
		if not can_reward(action): return false
		return platform.request_reward(action, _authorized.bind(action, "", _generation, ChallengeCalendar.date_key(now)))
	if action in ["boost", "reroll", "double_offline","double_chest","ad_gtp","chest_repeat"]:
		if action == "double_offline" and (save.offlineReward == null or progress.journey.capped(action)): return false
		if action in ["double_chest","ad_gtp","chest_repeat"] and not can_reward(action,id): return false
		var placement: String = {"reroll":"daily_reroll","double_offline":"double_offline"}.get(action, id if action=="boost" else action)
		if action == "boost" and not platform.can_apply(id, now):
			return false
		return platform.request_reward(placement, _authorized.bind(placement, id, _generation, ChallengeCalendar.date_key(now)))
	if action in ["import", "export"]:
		completed.emit(action, id)
		return true
	if action == "reset":
		if modal_active: return false
		var fresh: Dictionary = store.reset(save, now)
		if fresh.is_empty():
			problem.emit("save_error")
			return false
		_install(fresh, true)
		platform.billing.resume()
		completed.emit(action, id)
		return true
	if action in ["privacy","restore","purchase","sign_in","cloud_upload","cloud_download"]:
		return _service(action, id)
	if not _perform(action, id, amount):
		if action != "dump_tap":
			problem.emit("unavailable")
		return false
	_commit(action, id)
	return true

## Prepare rewards on a detached run. A failing write cannot grant FP, consume
## an event or play an interstitial. Only the durable run gets live signals.
func _commit_transition(action: String) -> bool:
	var candidate := save.duplicate(true)
	var engine := Economy.new(candidate, catalog)
	var staged := Progression.new(candidate, catalog, engine)
	var was_frenzy := economy.frenzy_until > now
	var duration: int = save.totalPlayTimeMs - save.journey.runStart
	var old_room: int = save.era.current
	engine.flush_with_corny = economy.flush_with_corny
	staged.events.golden_in_session = progress.events.golden_in_session
	staged.events.field_available = progress.events.field_available
	var achievements: Array[String] = []
	var collect := func(key: String) -> void: achievements.append(key)
	staged.achievement_unlocked.connect(collect)
	if action == "flush":
		if not engine.flush(now): return false
		staged.journey.rotate(now)
	elif not staged.journey.breakthrough():
		return false
	staged.sync(now)
	staged.achievement_unlocked.disconnect(collect)
	var flows: Dictionary = candidate.journey.flows
	candidate.journey.flows = {}
	if not store.write(candidate, now):
		problem.emit("save_error")
		return false
	last_flush_gain = candidate.flushPower - save.flushPower if action == "flush" else 0
	var earned: int = candidate.journey.gp - save.journey.gp
	save = candidate
	progress = staged
	economy = engine
	_connect_run()
	_record_persisted(flows)
	if platform.cloud.native: platform.cloud.dirty = true
	if action == "flush":
		platform.track("flush_result", {"flush":save.flushCount,"seconds":duration/1000,"fp":last_flush_gain,
			"playSeconds":save.totalPlayTimeMs/1000,"cycle":save.journey.cycles,"balance":save.gtp})
		platform.track("flush", {"id":""})
		platform.after_flush(was_frenzy)
	else:
		platform.track("breakthrough", {"gp":earned,"cycle":save.journey.cycles})
	if old_room != save.era.current: room_unlocked.emit(EraRules.room_name(save))
	for key: String in achievements: achievement_unlocked.emit(key)
	completed.emit(action, "")
	_refresh()
	return true

func _commit(action: String, id: String) -> void:
	if action == "dump_tap":
		trial_tapped.emit()
	else:
		progress.sync(now)
		platform.track(action, {"id": id})
		persist()
		completed.emit(action, id)
	_refresh()

func _offline(doubled: bool = false) -> bool:
	if save.offlineReward == null:
		return false
	var amount := Big.of(save.offlineReward.earned)
	if doubled and progress.journey.capped("double_offline"): return false
	var away: int = save.offlineReward.awayMs
	var capped: bool = save.offlineReward.get("atCap",false)
	if not OfflineRewards.claim(save, doubled):
		return false
	if capped: save.offers.capped = mini(3,save.offers.capped+1)
	if doubled: progress.journey.use("double_offline")
	platform.track("offline_return",{"seconds":away/1000,"ppOrder":amount.mul(2 if doubled else 1).e,"ppUnits":roundi(amount.mul(2 if doubled else 1).m*1000),"doubled":int(doubled)})
	progress.rooms.offline(amount.mul(2) if doubled else amount)
	return true

const STOCK_AD_INTERVAL_MS := 60_000

func stock_ad_wait(placement: String) -> int:
	if platform.premium(): return 0
	return clampi(int(save.rewardedCooldowns.stockReadyAt[placement]) - now, 0, STOCK_AD_INTERVAL_MS)


func can_reward(action: String, id: String="") -> bool:
	if progress.journey.capped(Journey.reward_key(action)): return false
	if Journey.REWARD_ITEMS.has(action):
		if stock_ad_wait(action) > 0: return false
		var slot: String = Journey.REWARD_ITEMS[action]
		var counts: Dictionary = save.inventoryChests if slot == "regular" else save.journey.stock
		return counts.get(slot, 0) < ChestInventory.MAX_COUNTER
	match action:
		"ad_gtp": return not Expansion.premium(save) and save.journey.freeGtp <= Expansion.RULES.data.dailyLimit-5
		"double_chest": return save.journey.dailyChest > 0 and save.journey.freeGtp+save.journey.dailyChest<=Expansion.RULES.data.dailyLimit
		"chest_repeat": return progress.inventory.can_open(id)
	return false

func _authorized(placement: String, id: String, generation: int, request_day: String) -> bool:
	if generation != _generation:
		return false
	var granted: bool
	match placement:
		_ when Journey.REWARD_ITEMS.has(placement):
			if request_day != ChallengeCalendar.date_key(now) or not can_reward(placement): return false
			granted = Journey.grant_item(save, Journey.REWARD_ITEMS[placement])
			if granted:
				progress.journey.use(Journey.reward_key(placement))
				if not platform.premium():
					save.rewardedCooldowns.stockReadyAt[placement] = now + STOCK_AD_INTERVAL_MS
		"double_offline": granted = _offline(true)
		"double_chest","ad_gtp","chest_repeat":
			if request_day != ChallengeCalendar.date_key(now) or not can_reward(placement,id): return false
			if placement=="chest_repeat":
				progress.inventory.reroll(id)
			else:
				GtpBalance.add(save,5 if placement=="ad_gtp" else save.journey.dailyChest,placement)
			progress.journey.use(placement)
			granted = true
		"daily_reroll":
			if request_day != ChallengeCalendar.date_key(now): return false
			granted = progress.reroll(id.to_int(), now)
		_: granted = platform.apply_boost(placement, now, economy, progress)
	if granted:
		_commit(placement, id)
	return granted

func _service(action: String, id: String) -> bool:
	match action:
		"privacy": return platform.show_privacy()
		"restore": return platform.restore()
		"purchase": return platform.purchase(id,now)
		"sign_in": return platform.auth.sign_in()
		"cloud_upload": return platform.cloud.upload(store.export_json(save))
		"cloud_download": return platform.cloud.download()
	return false

func _perform(action: String, id: String, amount: int) -> bool:
	match action:
		"toilet":
			if not save.has("era") or not id.is_valid_int() or int(id) not in save.era.rooms: return false
			save.era.current = int(id)
		"buy":
			var previous: Big = production.pps
			if amount < 0 or not economy.buy(id, amount): return false
			if economy.income.generators.has(id): save.offers.manual = mini(100,save.offers.manual+1)
			last_buy_increase = economy.production(now).pps.sub(previous)
		"multiplier":
			if amount < 0 or amount > 4 or (amount==4 and economy.level("run_bulk")==0): return false
			save.buyMultiplierIndex = amount
		"buy_auto": return economy.buy_auto()
		"strategy": return economy.set_auto_strategy(id)
		"auto":
			if not save.autoBuyUnlocked: return false
			if id == "enabled": save.autoBuyEnabled = bool(amount)
			elif id=="generators" or (id=="upgrades" and Expansion.auto_level(save)==2): save.autoBuyPreferences[id] = bool(amount)
			else: return false
		"flush":
			var frenzy: bool = economy.frenzy_until > now
			var previous_fp: float = save.flushPower
			var duration: int = save.totalPlayTimeMs-save.journey.runStart
			if not economy.flush(now): return false
			last_flush_gain = float(save.flushPower) - previous_fp
			progress.journey.rotate(now)
			platform.track("flush_result",{"flush":save.flushCount,"seconds":duration/1000,"fp":last_flush_gain,
				"playSeconds":save.totalPlayTimeMs/1000,"cycle":save.journey.cycles,"balance":save.gtp})
			platform.after_flush(frenzy)
		"offline": return _offline()
		"language":
			if id not in ["en","pl"]: return false
			save.settings.language = id
			TranslationServer.set_locale(id)
		"setting":
			match id:
				"scientific":
					if not save.has("era"): return false
					save.era.scientific = bool(amount)
				"sfxVolume","musicVolume": save.settings[id] = clampi(amount,0,100)
				"musicTrack": save.settings.musicTrack = clampi(amount, 0, 1)
				"fps": save.settings.fps = 30 if amount == 30 else 60
				"uiScale": save.settings.uiScale = clampi(amount,85,125) / 100.0
				"reducedMotion","sfx","music","notifications","haptics","fullscreen","analytics","hideOffers":
					save.settings[id] = bool(amount)
					if id == "notifications": platform.update_notifications(bool(amount))
					if id == "analytics":
						if OS.has_feature("android"):
							if save.settings.analytics:
								var marker := FileAccess.open("user://analytics.optin", FileAccess.WRITE)
								if marker:
									marker.close()
								else:
									save.settings.analytics = false
							else:
								_clear_consent()
						platform.update_analytics()
				_: return false
		"tutorial":
			for flag: String in ["core","generators","flush","daily","collection","events"]:
				if flag == id or id == "skip": save.tutorialFlags[flag] = true
		"spawn", "reroll": return false
		_:
			if action in ["goal","contract","join","helper","perk","pipe","breakthrough","respec","queue","pass","event_trade","festival","stock_buy","stock_use","skip"]:
				return progress.journey.act(action,id,amount,now)
			if not progress.act(action, id, now, production): return false
			if action == "bathroom": platform.update_notifications(true)
	return true

func _clear_consent() -> void:
	if FileAccess.file_exists("user://analytics.optin"):
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://analytics.optin"))

func import_text(value: String) -> bool:
	var cloud := platform.cloud
	if cloud.native and not cloud.can_restore(value):
		problem.emit("invalid")
		return false
	var paid: Dictionary = save if OS.has_feature("android") and not cloud.native else {}
	var imported: Dictionary = store.import_json(value, now, paid,save)
	if imported.is_empty():
		problem.emit("invalid")
		return false
	if OS.has_feature("android"):
		_clear_consent()
	platform.analytics.enable(false)
	if cloud.native: cloud.accept(imported)
	_install(imported, false)
	platform.billing.resume()
	completed.emit("imported", "")
	return true

func persist() -> bool:
	if paused or save.is_empty(): return false
	var flows: Dictionary = save.journey.flows
	save.journey.flows = {}
	if not store.write(save, now):
		save.journey.flows = flows
		problem.emit("save_error")
		return false
	_record_persisted(flows)
	return true

func _record_persisted(flows: Dictionary) -> void:
	for key: String in flows:
		if flows[key]>0: platform.track("gtp_flow",{"type":key,"count":flows[key],"balance":save.gtp,"day":save.journey.day})
	if platform.cloud.native and not flows.is_empty(): platform.cloud.dirty = true
	_unsaved_ms = 0
	if progress:
		progress.urgent_save = false
	platform.sync()

func suspend() -> void:
	if paused: return
	if platform.cloud.native: platform.cloud.sync_now(true, false)
	_activity("leave")
	platform.track("session_end")
	platform.on_leave()
	persist()
	paused = true

func resume(timestamp: int) -> void:
	if not paused: return
	paused = false
	now = maxi(timestamp, now)
	var away: int = OfflineRewards.stage(save, now, economy.production(now))
	progress.bootstrap(now, away)
	platform.on_resume()
	_activity("resume")
	_refresh()
	persist()
