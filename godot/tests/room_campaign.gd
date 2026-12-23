extends SceneTree
## Finite campaign walk with synthetic PP funding, real purchases, event
## settlement, placements, prestige, rewards and save restoration.
const NOW := 1_797_249_600_000
var path := "user://room-test-%d-%d.json" % [OS.get_process_id(), Time.get_ticks_usec()]
var game: GameSession
var checks := 0
var failures := 0
var repairs: Array[String] = []
var opened: Array[String] = []


func _initialize() -> void:
	_start()
	_gate()
	_flush_route()
	_existing_save()
	_suggestions()
	_route(false)
	_route(true)
	_migration()
	_validation()
	_clean()
	print("Room campaign: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)


func _check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ", message)


func _clean() -> void:
	if game:
		game.platform.free()
		game = null
	for suffix: String in ["", ".bak", ".tmp", ".reset"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path + suffix))


func _start() -> void:
	_clean()
	game = GameSession.new()
	game.start(SaveStore.new(path), PlatformService.new(), NOW)
	game.room_repaired.connect(func(id: String, n: int) -> void: repairs.append(id + str(n)))
	game.room_unlocked.connect(func(id: String) -> void: opened.append(id))
	game.economy.rng.seed = 13
	game.progress.events.rng.seed = 42
	repairs.clear()
	opened.clear()


func _gate() -> void:
	var rooms := game.progress.rooms
	_check(rooms.status().count == 0 and not rooms.place("omni_throne"), "fresh")
	_check(not game.act("world", "office_toilet"), "no shortcuts")
	game.economy.credit(game.economy.flush_requirement())
	_check(game.act("buy", "plunger_intern", 10), "first repair")
	_check(rooms.status().count == 1, "one task")
	_check(game.act("flush") and not rooms.status().nextUnlocked, "first flush is below the gate")
	_check(rooms.status().goals[0].done, "first repair persisted")
	_check(game.progress.spawn_event("golden_poop", game.now), "single target")
	game.advance(500)
	_check(game.act("catch", game.save.activeEvent.targets[0].id), "single catch")
	_check(not rooms.status().nextUnlocked,"repairs do not bypass the two-flush gate")
	_flush()
	_check(rooms.parts() == 1 and rooms.status().nextUnlocked, "alternate two out of three")
	_check(game.save.inventoryKeys.regular == 1 and game.progress.inventory.stock("regular") == 1, "free pair")
	for i: int in 10:
		game.progress.sync(game.now)
	_check(opened == ["office_toilet"] and repairs == ["home_bathroom2"], "signals once")
	_check(game.persist(), "save campaign")
	var before: Dictionary = game.save.campaign.duplicate(true)
	var stamp := game.now
	game.platform.free()
	game = GameSession.new()
	game.start(SaveStore.new(path), PlatformService.new(), stamp)
	_check(game.save.campaign == before and game.save.inventoryKeys.regular == 1, "no replay on restore")
	_check(game.act("world", "office_toilet"), "enter unlocked room")
	game.progress.rooms.resolved("plumber_inspection", false)
	game.progress.sync(stamp)
	_check(game.progress.rooms.status().count == 0, "failed event")
	_check(not game.act("room_place", "chrono_chamber"), "reject placement in inactive room")


func _flush_route() -> void:
	_start()
	var rooms := game.progress.rooms
	var gates := [0, 2, 5, 10, 15, 20, 25, 30, 35, 40, 50, 60, 70, 85, 100]
	var ids := ["home_bathroom", "office_toilet", "gas_station_restroom", "stadium_loo",
		"space_loo", "quantum_bathroom", "chrono_chamber", "neon_arcade_stall",
		"volcanic_spa_toilet", "cloud_restroom", "void_washroom", "copper", "reservoir",
		"delta", "omni_throne"]
	_check(rooms.route.size() == ids.size(), "all toilets in the route")
	_check(rooms.status().title == "Grimy Bathroom", "start in the grimy bathroom")
	# Stay in the starting room throughout. No repairs, purchases, visits or breakthrough.
	for i: int in range(1, ids.size()):
		var id: String = ids[i]
		var previous := rooms.status(ids[i - 1])
		_check(previous.nextId == id and previous.nextFlush == gates[i], "route " + id)
		while game.save.flushCount < gates[i]:
			_check(rooms.next_locked().id == id and not game.act("world", id), "locked " + id)
			_flush()
		_check(game.save.unlockedWorlds == ids.slice(0, i + 1), "only eligible rooms " + id)
		_check(rooms.status(id).unlocked and opened == ids.slice(1, i + 1), "exact unlock " + id)
	_check(rooms.parts() == 0 and repairs.is_empty(), "no automatic parts")
	_check(game.progress.inventory.stock("regular") == 0, "no automatic repair rewards")
	_check(game.save.flushCount == 100 and rooms.next_locked().is_empty(), "all toilets at 100")
	_check(game.act("world", "omni_throne") and not rooms.crowned(), "enter without building the throne")
	_check(rooms.status().nextId.is_empty() and not game.act("world", "coming_soon"), "royal is last")
	_check(game.persist(), "persist unlocked route")
	var restored := SaveStore.new(path).restore(game.now)
	_check(restored.currentWorldId == "omni_throne" and restored.unlockedWorlds == ids, "route round trip")
	_check(game.act("breakthrough") and game.save.flushCount == 0, "start another cycle")
	_check(rooms.flush_count() == 100 and game.save.unlockedWorlds == ids, "keep all destinations")
	_check(opened.size() == ids.size() - 1, "no duplicate notifications")


func _existing_save() -> void:
	_start()
	var save := SaveSchema.fresh(NOW)
	save.flushCount = 25
	save.unlockedWorlds.append("omni_throne")
	save.currentWorldId = "omni_throne"
	save.campaign.progress.home_bathroom = [10, 3, 0]
	_check(game.import_text(game.store.export_json(save)), "restore original 25-flush throne")
	var rooms := game.progress.rooms
	_check(rooms.status().id == "omni_throne" and rooms.status().unlocked, "keep previous selection")
	_check(rooms.status("chrono_chamber").unlocked and not rooms.status("neon_arcade_stall").unlocked,
			"fill missing rooms through 25")
	_check(rooms.parts() == 1 and game.progress.inventory.stock("regular") == 1, "original rewards")
	_check(game.act("world", "home_bathroom") and game.act("world", "omni_throne"), "keep earlier access")
	_check(not rooms.crowned(), "access and coronation remain separate")
	var before: Array = game.save.unlockedWorlds.duplicate()
	game.progress.bootstrap(game.now)
	_check(game.save.unlockedWorlds == before and game.progress.inventory.stock("regular") == 1, "idempotent restore")


func _purchase(count: int, level: int, upgrades: int = 0) -> void:
	game.economy.credit(Big.of("1e9"))
	for i: int in count:
		var id: String = game.catalog.GENERATORS[i].id
		var amount := level - game.economy.level(id)
		if amount > 0:
			_check(game.act("buy", id, amount), "buy %s ×%d" % [id, amount])
	for i: int in upgrades:
		_check(game.act("buy", "night_light_loo"), "idle upgrade")


func _place(count: int) -> void:
	var id: String = game.save.currentWorldId
	for n: int in count:
		_check(game.progress.rooms.status().canPlace, "placement available " + id)
		_check(game.act("room_place", id), "place " + id)
	_check(not game.act("room_place", id), "placement capped " + id)


func _flush() -> void:
	game.economy.credit(game.economy.flush_requirement())
	_check(game.act("flush"), "perform flush")


func _optional(index: int) -> void:
	var rooms := game.progress.rooms
	match index:
		0:
			_check(game.progress.spawn_event("golden_poop", game.now), "spawn single")
			game.advance(500)
			_check(game.act("catch", game.save.activeEvent.targets[0].id), "single catch")
		1, 7:
			for n: int in (2 if index == 7 else 1):
				_check(game.progress.spawn_event("plumber_inspection", game.now), "inspection")
				game.now += 12_000
				game.progress.tick(game.now, 12000, 5.0, game.production)
		2:
			_check(game.progress.spawn_event("golden_rain", game.now), "shower")
			for n: int in 5:
				game.advance(500)
				_check(game.act("catch", game.save.activeEvent.targets[0].id), "rain catch")
			game.advance(20_000)
		3, 10:
			for n: int in (3 if index == 10 else 1):
				_check(game.progress.spawn_event("mega_clog", game.now), "clog")
				for tap: int in 500:
					game.tap()
		4:
			for tap: int in 30:
				game.tap()
		5, 9:
			# One event type can fill only one slot even across syncs.
			rooms.resolved("mega_clog", true)
			rooms.resolved("mega_clog", true)
			game.progress.sync(game.now)
			_check(rooms.status().goals[2].current == 1, "distinct event types")
			rooms.resolved("plumber_inspection", true)
			if index == 9:
				rooms.resolved("golden_rain", true)
			game.progress.sync(game.now)


func _route(perfect: bool) -> void:
	_start()
	var rooms := game.progress.rooms
	for i: int in 12:
		var world: Dictionary = game.catalog.WORLDS[i]
		for n: int in range(game.save.flushCount, int(world.unlockFlushCount)):
			_check(world.id not in game.save.unlockedWorlds, "still flush locked " + world.id)
			_flush()
		if not game.act("world", world.id):
			_check(false, "enter " + world.id)
			return
		_check(rooms.status().id == world.id, "current room")
		match i:
			0: _purchase(3, 10)
			1: _purchase(2, 10, 3)
			2: _purchase(3, 10)
			3: _purchase(4, 25)
			4: _purchase(5, 1, 5)
			5:
				_purchase(3, 25)
				game.advance(100)
				_check(rooms.status().goals[0].current > 0, "idle progress")
				game.save.offlineReward = {"awayMs": 60000, "earned": Big.of(500000).data()}
				_check(game.act("offline") and not game.act("offline"), "offline one claim")
				_check(rooms.status().goals[0].done, "offline completes repair")
			6:
				_purchase(3, 1)
				_place(2)
			7: _purchase(6, 1)
			8: _purchase(1, 50, 10)
			9:
				_purchase(5, 25)
				_place(2)
			10:
				_purchase(2, 50)
				_place(4)
			11:
				_check(rooms.parts() == 11 and not rooms.status().built, "all parts ready")
				_flush()
				_check(not rooms.status().repaired and game.save.vault.stars[i] == 0, "assembly mandatory")
				_place(11)
				_check(rooms.status().built and rooms.crowned(), "optional coronation after assembly")
		if i == 7:
			_purchase(1, 50)
		_check(rooms.status().repaired, "two tasks " + world.id)
		if perfect:
			_optional(i)
			_check(rooms.status().complete, "all tasks " + world.id)
		_check(RoomCampaign.valid(game.save.campaign), "valid campaign " + world.id)
		_check(not SaveMigration.decode(JSON.parse_string(JSON.stringify(game.save)), game.now).is_empty(),
				"save round trip " + world.id)
	_check(opened.size() == rooms.route.size() - 1 and rooms.parts() == 11, "all gates")
	_check(game.progress.inventory.stock("regular") == 12, "one regular per room")
	if perfect:
		_check(rooms.completed() == 12, "all optional trophies")
		_check(game.progress.inventory.stock("silver") == 6 and game.progress.inventory.stock("golden") == 4,
				"mastery and chapters")
		_check(rooms.crowned() and game.save.flushCount >= 100, "coronation at or after 100")
		var before: Dictionary = game.save.inventoryKeys.duplicate(true)
		game.progress.bootstrap(game.now)
		_check(game.save.inventoryKeys == before, "no duplicate campaign drop")
	else:
		_check(rooms.completed() == 0 and game.progress.inventory.stock("golden") == 0, "no mandatory events")


func _suggestions() -> void:
	_start()
	var rooms := game.progress.rooms
	_check(rooms.suggest_item(0) == "plunger_intern", "anchor first generator")
	_check(rooms.suggest_item(-1).is_empty() and rooms.suggest_item(3).is_empty(), "invalid task")
	_check(rooms.suggest_item(2).is_empty(), "no item for event")
	_purchase(1, 10)
	_check(rooms.suggest_item(0).is_empty(), "do not suggest completed repair")
	_check(rooms.suggest_item(1) == "fiber_farmer", "suggest missing type")
	game.save.unlockedWorlds.append("stadium_loo")
	_check(game.act("world", "stadium_loo"), "load workshop fixture")
	_check(game.act("buy", "fiber_farmer", 24), "almost at workshop target")
	_check(rooms.suggest_item(1) == "fiber_farmer", "closest generator if affordable")
	game.save.currentPP = Big.of(100).data()
	_check(rooms.suggest_item(1) == "plunger_intern", "affordability beats distance")
	game.save.unlockedWorlds.append("chrono_chamber")
	_check(game.act("world", "chrono_chamber"), "load lineup fixture")
	_check(rooms.suggest_item(0) == "bathroom_bard", "first three generators only")


func _migration() -> void:
	var old := SaveSchema.fresh(NOW)
	for key: String in SaveSchema.V4_FIELDS:
		old.erase(key)
	old.schemaVersion = 3
	old.flushCount = 10
	old.currentWorldId = "office_toilet"
	old.unlockedWorlds.append("office_toilet")
	var restored := SaveMigration.decode(old, NOW)
	_check(not restored.is_empty() and restored.unlockedWorlds.size() == 10, "legacy entitlement")
	var economy := Economy.new(restored, game.catalog)
	var progress := Progression.new(restored, game.catalog, economy)
	progress.bootstrap(NOW)
	_check(restored.currentWorldId == "office_toilet" and progress.rooms.parts() == 9, "legacy itinerary")
	_check(progress.rooms.completed() == 0 and progress.inventory.stock("regular") == 9, "legacy rewards")
	var before: Dictionary = restored.inventoryKeys.duplicate(true)
	var reloaded := SaveMigration.decode(JSON.parse_string(JSON.stringify(restored)), NOW)
	economy = Economy.new(reloaded, game.catalog)
	progress = Progression.new(reloaded, game.catalog, economy)
	progress.bootstrap(NOW)
	_check(reloaded.inventoryKeys == before and progress.rooms.parts() == 9, "legacy replay")


func _validation() -> void:
	var invalid := RoomCampaign.fresh()
	for row: Variant in [[10, 3], [11, 0, 0], [1.5, 0, 0], [0, -1, 0], ["1", 0, 0], [NAN, 0, 0]]:
		invalid.progress.home_bathroom = row
		_check(not RoomCampaign.valid(invalid), "malformed counters")
	invalid = RoomCampaign.fresh()
	invalid.progress.quantum_bathroom = [0, 0, 2]
	invalid.events.quantum_bathroom = ["golden_rain", "golden_rain"]
	_check(not RoomCampaign.valid(invalid), "duplicate event")
	invalid.events.quantum_bathroom = ["golden_rain", "ghost"]
	_check(not RoomCampaign.valid(invalid), "unknown event")
