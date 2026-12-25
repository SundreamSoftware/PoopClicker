extends SceneTree
## Optional long simulation. Examples after -- are seed offset and seconds
## away per active half hour. A zero interval represents uninterrupted play.
## Add "chapter" as the third argument to target a perfect first chapter.
## No user:// writes. All earnings come from the normal gameplay classes.

const START := 1_797_249_600_000 # 2026-12-14 12:00 UTC
const STEP := 100
const CPS := 4
const SHOP := 5_000
const HALF_HOUR := 1_800_000
const LIMIT := 24 * 3_600_000

var state: Dictionary
var economy: Economy
var progression: Progression
var catalog: Dictionary
var now := START
var active := 0
var marks: Dictionary = {}
var failed := false
var breaks := 0
var purchases := 0
var away_seconds := 0
var finished := false
var first_chapter := false


func _initialize() -> void:
	_run.call_deferred()


func _failure(message: String) -> void:
	failed = true
	printerr("Campaign check failed at %d ms: %s" % [active, message])


func _mark(label: String) -> void:
	if marks.has(label):
		return
	marks[label] = [active / 1000, (now - START) / 1000, state.flushCount, state.tapCount,
			state.gtp, purchases, progression.rooms.parts(), state.currentWorldId]
	print("MARK ", label, " ", JSON.stringify(marks[label]))


func _act(action: String, id: String = "") -> void:
	if not progression.act(action, id, now, economy.production(now)):
		_failure(action + " " + id)


func _collect() -> void:
	for item: Dictionary in state.sessionMissions.missions:
		if not item.claimed and item.progress >= item.target and state.sessionMissions.dailyClaimedGtp < progression.mission_cap():
			_act("mission", item.id)
	for index: int in state.dailyChallenges.size():
		var daily: Dictionary = state.dailyChallenges[index]
		if not daily.claimed and daily.completed:
			_act("daily", str(index))
	if not state.dailyChestClaimed and state.dailyChallenges.all(func(row: Dictionary) -> bool: return row.claimed):
		_act("daily_chest")
	for key: String in state.achievements:
		if state.achievements[key].completed and not state.achievements[key].claimed:
			_act("achievement", key)


func _purchase(id: String) -> bool:
	if not id.is_empty() and economy.buy(id, 1):
		purchases += 1
		progression.sync(now)
		return true
	return false


func _focus(goal: Dictionary) -> String:
	var ids: Array[String] = []
	match goal.metric:
		"level":
			ids.append(goal.id)
		"generators", "lineup":
			var count := 0
			for gen: Dictionary in catalog.GENERATORS:
				count += 1
				if count > goal.target:
					break
				if economy.level(gen.id) < goal.get("level", 1):
					ids.append(gen.id)
		"upgrades", "idle_upgrades":
			for upgrade: Dictionary in catalog.UPGRADES:
				if goal.metric == "upgrades" or upgrade.category == "idle":
					ids.append(upgrade.id)
	var choice := ""
	for id: String in ids:
		if economy.unlocked(id) and (choice.is_empty() or economy.cost(id).lt(economy.cost(choice))):
			choice = id
	return choice


func _decide() -> void:
	# Prioritize the two deterministic room objectives. Spend remaining
	# decisions on the best affordable single level using the game's advisor.
	var status := progression.rooms.status()
	for i: int in 2:
		if status.goals[i].done:
			continue
		var goal: Dictionary = RoomCampaign.RULES.data[status.id][i]
		if _purchase(_focus(goal)):
			return
	var options := economy.advisor._candidates(now, 1, true)
	var best: Dictionary = {}
	for item: Dictionary in options:
		if best.is_empty() or item.score > best.score:
			best = item
	if best and not _purchase(best.id):
		_failure("blocked advisor purchase")


func _open_first_gold() -> void:
	if progression.inventory.needs_key("golden"):
		var key := progression.inventory.key_offer("golden")
		if state.gtp < catalog.CHEST_SHOP_OFFERS[key].gtpCost:
			return
		_act("chest_buy", str(key))
	if progression.inventory.stock("golden") < 1:
		_failure("missing earned gold chest")
		return
	_act("chest_open", "golden")
	_mark("opened")
	finished = true


func _route() -> void:
	var status := progression.rooms.status()
	if status.canPlace:
		_act("room_place", status.id)
		status = progression.rooms.status()
	for tier: String in ChestInventory.TIERS:
		if not marks.has(tier) and progression.inventory.stock(tier) > 0:
			_mark(tier)
	if status.repaired:
		_mark("repaired:" + status.id)
	if first_chapter:
		if not status.complete or state.activeEvent != null:
			return
		if status.id == "gas_station_restroom":
			_open_first_gold()
			return
	if status.nextUnlocked and status.goals[0].done and status.goals[1].done:
		_act("world", status.nextId)
		_mark("arrived:" + status.nextId)
		return
	if status.id == "omni_throne" and status.repaired and status.goals[0].done and status.goals[1].done:
		finished = true
		return
	if active % SHOP != 0 or state.activeEvent != null:
		return
	if not status.goals[0].done or (not status.goals[1].done and status.id != "omni_throne"):
		return
	if not economy.flush_preview(now).canFlush:
		return
	if not economy.flush(now):
		_failure("blocked flush")
		return
	progression.sync(now)
	_mark("flush:" + str(state.flushCount))


func _leave() -> void:
	if away_seconds <= 0:
		return
	now += away_seconds * 1000
	var away := OfflineRewards.stage(state, now, economy.production(now))
	progression.bootstrap(now, away)
	if state.offlineReward != null:
		var amount := Big.of(state.offlineReward.earned)
		if not OfflineRewards.claim(state) or OfflineRewards.claim(state):
			_failure("offline claim")
		progression.rooms.offline(amount)
		progression.sync(now)
		breaks += 1


func _step() -> void:
	active += STEP
	now += STEP
	economy.tick(now, STEP)
	var prod := economy.production(now)
	progression.tick(now, STEP, economy.rolling_cps, prod)
	# Replace one tap per second with a visible pickup, when available.
	var caught := false
	if state.activeEvent != null and active % 1000 == 0:
		for target: Dictionary in state.activeEvent.targets:
			if target.y >= 14 and target.y <= 82:
				_act("catch", target.id)
				caught = true
				break
	if (active * CPS) / 1000 > ((active - STEP) * CPS) / 1000 and not caught:
		economy.tap(now)
		progression.tap(now, prod)
	if active % SHOP == 0:
		_decide()
	if active % 15000 == 0:
		_collect()
	if active % 1000 == 0:
		_route()
	if active % 900000 == 0:
		_mark("time:" + str(active / 1000))
	if active % HALF_HOUR == 0 and not finished:
		_leave()


func _run() -> void:
	catalog = GameCatalog.load_data()
	var args := OS.get_cmdline_user_args()
	var offset := int(args[0]) if args.size() > 0 else 0
	away_seconds = int(args[1]) if args.size() > 1 else 0
	first_chapter = args.size() > 2 and args[2] == "chapter"
	state = SaveSchema.fresh(START)
	state.sessionsCount = 1
	state.tutorialFlags.core = true
	economy = Economy.new(state, catalog)
	progression = Progression.new(state, catalog, economy)
	economy.rng.seed = 1234 + offset
	progression.events.rng.seed = 3456 + offset
	progression.inventory.rng.seed = 4567 + offset
	state.nextGoldenPoopAt = progression.events._next(START)
	state.nextRandomEventAt = progression.events._next(START)
	progression.bootstrap(START)
	_act("streak")
	print("Seed offset %d, offline seconds %d" % [offset, away_seconds])
	print("Columns: active seconds, elapsed seconds, Flushes, taps, GTP, purchases, parts, room")
	while active < LIMIT and not finished and not failed:
		_step()
	var goal_met: bool = state.unlockedWorlds.size() == catalog.WORLDS.size() and progression.rooms.parts() == 11
	if first_chapter:
		goal_met = state.vault.spent.golden == 1 and progression.rooms.completed() == 3
	if not finished or not goal_met:
		_failure("unfinished")
	if SaveMigration.decode(state, now).is_empty():
		_failure("invalid save")
	print("Campaign completed: %s, offline claims: %d, failures: %s" % [finished, breaks, failed])
	quit(1 if failed else 0)
