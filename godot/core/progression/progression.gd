class_name Progression
extends RefCounted
## Per-save progression. All producers of a given metric use one signal
## handler so manual and automatic purchases advance identical challenges.

signal event_resolved(id: String, success: bool, gtp: int, pp: Big)
signal achievement_unlocked(id: String)

const RULES: JSON = preload("res://data/progression.json")

var urgent_save := false
var last_chest: Dictionary:
	get:
		return inventory.last_reward
var rooms: RoomCampaign
var journey: Journey
var _state: Dictionary
var events: LiveEvents
var inventory: ChestInventory
var _calendar: ChallengeCalendar
var _trial: DailyTrial
var _collection: CollectionProgress
var _goals: NextGoals
var _economy: Economy
var _catalog: Dictionary
var _collection_changed := true

func _init(state: Dictionary, catalog: Dictionary, economy: Economy) -> void:
	_state = state
	_economy = economy
	_catalog = catalog
	_calendar = ChallengeCalendar.new(state, catalog, RULES.data, economy)
	journey = _calendar.journey
	_trial = DailyTrial.new(state, catalog.DAILY_DUMP, RULES.data)
	_collection = CollectionProgress.new(state, catalog)
	events = LiveEvents.new(state, catalog, economy, _calendar)
	inventory = ChestInventory.new(state, catalog, economy, RULES.data.chestIdle)
	rooms = RoomCampaign.new(state, catalog, economy)
	_goals = NextGoals.new(state, catalog, economy, rooms)
	economy.progress.connect(progress)
	events.resolved.connect(_resolved)
	_collection.unlocked.connect(achievement_unlocked.emit)

func _resolved(id: String, success: bool, gtp: int, pp: Big) -> void:
	urgent_save = true
	_collection_changed = true
	rooms.resolved(id, success)
	if success and journey.reached(10):
		_state.journey.eventScore += 1
		_state.journey.xp = mini(3000,_state.journey.xp+10)
	if success and id == "mega_clog" and journey.reached(15):
		_state.journey.bosses += 1
		journey.fragments(15)
	event_resolved.emit(id, success, gtp, pp)

func bootstrap(now: int, away_ms: int = 0) -> void:
	_state.journey.bestFlush = maxi(_state.journey.bestFlush,_state.flushCount)
	_collection.absence_ms = maxi(_collection.absence_ms, away_ms)
	_calendar.refresh(now, _economy.production(now), true)
	_trial.restore(now)
	events.restore(now)
	sync(now)

func tick(now: int, dt_ms: int, cps: float, prod: Dictionary) -> void:
	if _calendar.refresh(now, prod):
		urgent_save = true
		_collection_changed = true
	progress("active_seconds", dt_ms / 1000.0)
	# Plumber Premium replaces the optional 5 GTP ad. No backfill on resume.
	if Expansion.premium(_state) and now >= _state.journey.adAt and not journey.capped("ad_gtp") and _state.journey.freeGtp+5<=journey.rules.dailyLimit:
		GtpBalance.add(_state,5,"premium_ad_bonus")
		_state.journey.adAt=now+1800000
		journey.use("ad_gtp")
		urgent_save = true
	if _trial.tick(now, dt_ms):
		urgent_save = true
	events.tick(now, dt_ms, cps, prod)
	if _collection_changed or _collection.idle(now) or rooms.pending:
		sync(now)

func tap(now: int, prod: Dictionary) -> void:
	events.boss_tap(now, prod)
	if _collection_changed or _collection.tap(now) or rooms.pending:
		sync(now)

func progress(metric: String, amount: float) -> void:
	if metric == "generator_levels" or metric == "flush":
		_collection_changed = true
	if _calendar.progress(metric, amount):
		urgent_save = true

func sync(now: int) -> void:
	if rooms.sync(now):
		urgent_save = true
	_collection_changed = _collection.sync(now, events.golden_in_session, _economy.flush_with_corny)

func act(action: String, id: String, now: int, prod: Dictionary) -> bool:
	journey.rotate(now)
	var changed := false
	match action:
		"streak": changed = _calendar.claim_streak(now)
		"daily": changed = id.is_valid_int() and _calendar.claim(id.to_int(), now)
		"daily_chest": changed = _calendar.claim_chest()
		"bathroom": changed = _calendar.bathroom(id, now, prod)
		"mission": changed = _calendar.claim_mission(id)
		"achievement": changed = _collection.claim(id)
		"buy_skin":
			if WardrobeCatalog.chest_only(id): return false
			changed = WardrobeCatalog.buy(_state, id) if WardrobeCatalog.price(id) > 0 else _collection.buy(id)
		"equip": changed = _collection.equip(id)
		"wardrobe": changed = WardrobeCatalog.equip(_state, id)
		"world": changed = _collection.enter(id)
		"dump_start": return _trial.start(now)
		"dump_tap": return _trial.tap(now)
		"dump_claim": return _trial.claim(now)
		"dump_abandon": return _trial.abandon()
		"catch":
			changed = events.catch_target(id, now, prod)
			if changed: rooms.caught()
		"room_place": changed = rooms.place(id)
		"room_variant": changed = RoomVariants.toggle(_state, rooms, id)
		"vault_open": changed = inventory.open_vault(id)
		"vault_equip": changed = inventory.equip(id)
		"vault_buy": changed = inventory.purchase(id)
		"vault_exchange": changed = inventory.exchange(id)
		"vault_claim": changed = inventory.claim(prod, now)
		"chest_buy": changed = id.is_valid_int() and inventory.buy(id.to_int())
		"chest_open": changed = inventory.open(id)
	if changed and action in ["chest_open","vault_open"]: journey.card()
	if changed:
		sync(now)
	return changed

# Called only by the platform grant path, outside regular UI actions.
func spawn_event(id: String, now: int) -> bool:
	return events.spawn(id, now)

func can_reroll(index: int, now: int) -> bool:
	return _calendar.can_reroll(index, now)

func reroll(index: int, now: int) -> bool:
	return _calendar.reroll(index, now, _economy.production(now))

func weekly(now: int) -> Dictionary:
	return _trial.weekly(now)

func next_goals(now: int) -> Array[Dictionary]:
	return _goals.list(now)

func skin_status(id: String) -> String:
	return _collection.skin_status(id)

func collection_percent() -> int:
	return _collection.percent()

func can_start_dump(now: int) -> bool:
	return _trial.can_start(now)

func dump_tier(score: int) -> Dictionary:
	return _trial.tier(score)

func chest_odds(tier: String) -> Array[Dictionary]:
	return inventory.odds(tier)

func mission_cap() -> int:
	return _catalog.SESSION_MISSION_DAILY_GTP_CAP

func streak_day(now: int) -> int:
	return _calendar.streak_day(now)
