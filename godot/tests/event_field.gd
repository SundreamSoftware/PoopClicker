extends SceneTree
## Run with godot --headless --path godot --script tests/event_field.gd
## The simulation uses only in-memory fixtures, including across reloads.

const START := 1_797_249_600_000
var game := GameSession.new()
var field := PlayField.new()
var checks := 0
var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ", label)

func _load(state: Dictionary, now: int) -> void:
	game.now = now
	game.save = state
	game.economy = Economy.new(state, game.catalog)
	game.progress = Progression.new(state, game.catalog, game.economy)
	game.progress.bootstrap(now)
	game.progress.events.rng.seed = 1234
	game.production = game.economy.production(now)

func _tick(elapsed: int, cps: float = 0) -> void:
	game.now += elapsed
	game.progress.events.tick(game.now, elapsed, cps, game.production)
	field.refresh()

func _reload(away: int) -> void:
	var raw: Dictionary = JSON.parse_string(JSON.stringify(game.save, "", true, true))
	_load(SaveMigration.decode(raw, game.now + away), game.now + away)

func _rain() -> void:
	game.save.inventoryChests.regular = 1
	game.save.inventoryKeys.regular = 1
	game.progress.inventory.rng.seed = 14
	_check(game.progress.act("chest_open", "regular", game.now, game.production), "open")
	_check(game.progress.last_chest.goldenShower, "same seed gives the rain reward")
	_tick(16_307)
	_check(game.save.activeEvent != null and game.save.activeEvent.spawnedCount == 0,
		"no targets under chest reveal")
	_reload(3_600_000)
	_check(game.save.inventoryChests.regular == 0 and game.save.inventoryKeys.regular == 0,
		"consume pair once across restore")
	var events := game.progress.events
	events.set_field_available(true, game.now)
	var rain: Dictionary = game.save.activeEvent
	_check(rain.endsAt - game.now == 15_000 and rain.targets.size() == 3, "entire event after reveal")
	_tick(1700)
	var id: String = rain.targets[0].id
	var birth: int = rain.targets[0].bornAt
	events.set_field_available(false, game.now)
	_tick(2000)
	events.set_field_available(false, game.now)
	_tick(30_000)
	_check(not events.catch_target(id,game.now,game.production), "cannot catch under a modal")
	events.set_field_available(true, game.now)
	events.set_field_available(true, game.now)
	_check(rain.targets[0].bornAt == birth + 32_000 and rain.endsAt - game.now == 13_300,
		"one shift for repeated cover/uncover")
	_check(events.catch_target(id,game.now,game.production), "catch resumed target")
	_check(not events.catch_target(id,game.now,game.production), "reject duplicate catch")
	var survivor := field.catch_ids[1]
	_tick(100)
	_check(field.catch_ids[1] == survivor, "a catch does not move the other targets")
	_reload(0)
	_tick(17_000)
	_check(game.save.activeEvent == null and game.save.gtp == 15 and Big.of(game.save.currentPP).num() == 40,
		"single rain reward")
	_check("+40 PP" in field.event_result("golden_rain", true, 15, Big.new()),
		"rain receipt includes pickups after restore")

func _geometry() -> void:
	for extent: Vector2 in [Vector2(340,288),Vector2(384,568),Vector2(700,544)]:
		for reduced: bool in [true, false]:
			_load(SaveSchema.fresh(START), START)
			game.save.settings.reducedMotion = reduced
			field.size = extent
			field.refresh()
			game.progress.events.spawn("golden_rain", START)
			for i: int in 18:
				_tick(100)
				for a: int in field.targets.size():
					var r := field.targets[a].get_global_rect()
					_check(field.get_global_rect().encloses(r) and r.size.x >= 44, "target hit area")
					_check(not r.intersects(field.face.get_global_rect()), "outside face")
					for b: int in range(a + 1, field.targets.size()):
						_check(not r.intersects(field.targets[b].get_global_rect()), "separate tracks")

func _inspection() -> void:
	_load(SaveSchema.fresh(START), START)
	game.save.flushCount = 3
	var events := game.progress.events
	events.set_field_available(false, game.now)
	game.save.nextGoldenPoopAt = START
	_tick(60_000)
	_tick(30_000)
	_check(game.save.activeEvent != null and game.save.activeEvent.targets.is_empty(),
		"scheduled event waits outside field")
	events.set_field_available(true, game.now)
	_tick(8000)
	_check(game.save.activeEvent == null and game.save.gtp == 0, "missed golden target")
	events.spawn("plumber_inspection", game.now)
	_tick(6599, 5)
	events.set_field_available(false, game.now)
	_tick(12000, 5)
	events.set_field_available(true, game.now)
	_tick(5401, 0)
	for language: String in ["pl", "en"]:
		TranslationServer.set_locale(language)
		var result := field.event_result("plumber_inspection", false, 0, Big.new())
		_check("54%" in result and "55%" in result and "4–6 CPS" in result,
			"just below threshold is not presented as a win " + language)
	events.spawn("plumber_inspection", game.now)
	_tick(6600, 5)
	_check("55%" in field.event_label.text, "success threshold visible")
	_tick(5400, 0)
	_check(game.save.gtp == 12, "exact threshold still pays")

func _run() -> void:
	_load(SaveSchema.fresh(START), START)
	root.add_child(field)
	field.theme = GameStyle.build()
	field.size = Vector2(384, 568)
	field.setup(game)
	_rain()
	_geometry()
	_inspection()
	game.tapped.emit({"gained":Big.of(2), "crit":false})
	game.tapped.emit({"gained":Big.of(3), "crit":false})
	game.tapped.emit({"gained":Big.of(7), "crit":true})
	_check(field.floaters[0].text == "+5" and field.floaters[1].text == "+7!", "two independent sums")
	_check(not field.floaters[0].get_rect().intersects(field.floaters[1].get_rect()), "different gain lanes")
	field.queue_free()
	await process_frame
	print("Event field checks: ", checks, " failures: ", failures)
	quit(1 if failures else 0)
