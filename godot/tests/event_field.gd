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
	state.journey.created=START-8*Expansion.DAY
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
	game.save.journey.created=START-8*Expansion.DAY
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
	_tick(700)
	var id: String = rain.targets[0].id
	events.rng.seed = 34 # Winning roll before the save.
	game.production.pps = Big.of(10)
	game.production.basePps = Big.of(10)
	var birth: int = rain.targets[0].bornAt
	events.set_field_available(false, game.now)
	_tick(2000)
	events.set_field_available(false, game.now)
	_tick(30_000)
	_check(not events.catch_target(id,game.now,game.production), "cannot catch under a modal")
	events.set_field_available(true, game.now)
	events.set_field_available(true, game.now)
	_check(rain.targets[0].bornAt == birth + 32_000 and rain.endsAt - game.now == 14_300,
		"one shift for repeated cover/uncover")
	_check(events.catch_target(id,game.now,game.production), "catch resumed target")
	_check(not events.catch_target(id,game.now,game.production), "reject duplicate catch")
	var survivor := field.catch_ids[1]
	_tick(100)
	_check(field.catch_ids[1] == survivor, "a catch does not move the other targets")
	_reload(0)
	_tick(17_000)
	_check(game.save.activeEvent == null and game.save.gtp == 5 and Big.of(game.save.currentPP).num() == 30,
		"single rain reward")
	var receipt := field.event_result("golden_rain", true, game.save.gtp, Big.new())
	_check("+30 PP" in receipt and "+5 GTP" in receipt, "rain receipt includes both rewards after restore")

func _single() -> void:
	for fps: int in [30, 60]:
		_load(SaveSchema.fresh(START), START)
		var events := game.progress.events
		_check(events.spawn("golden_poop", START), "single spawned")
		var run: Dictionary = game.save.activeEvent
		var point: Dictionary = run.targets[0]
		_check(run.endsAt == START + 4000 and point.expiresAt == run.endsAt, "one flight deadline")
		field.refresh()
		field._process(0.0)
		var button := field.targets[0]
		var y := button.position.y
		var first_distance := 0.0
		for i: int in range(1, fps * 4):
			if i % (fps / 10) == 0:
				_tick(100)
			field._process(1.0 / fps)
			if i % 7 == 0:
				field.refresh() # A purchase must not restart interpolation.
			var dy := button.position.y - y
			_check(button.visible and dy > 0.0, "continuous descent at %d FPS #%d" % [fps,i])
			if i == 1: first_distance = dy
			if i == fps * 4 - 1:
				_check(dy > first_distance and field.size.y - button.position.y < dy * 1.1,
					"accelerates through bottom at %d FPS" % fps)
			y = button.position.y
		_check(not events.catch_target(point.id, START + 4000, game.production), "reject boundary tap")
		_tick(100)
		_check(game.save.activeEvent == null and field.event_label.text.is_empty()
			and not button.visible and not field.is_processing(), "remove timer and hitbox at four seconds")
		_check(not events.catch_target(point.id, game.now, game.production) and game.save.gtp == 0,
			"miss pays nothing")
		game.save.nextGoldenPoopAt = game.now
		game.save.nextRandomEventAt = game.now + 600_000
		_tick(179_999)
		_check(game.save.activeEvent == null and not events.spawn("golden_poop", game.now),
			"cooldown on scheduled and direct spawns")
		_tick(1)
		_check(game.save.activeEvent.type == "golden_poop", "single eligible again at 180 seconds")

func _single_restore() -> void:
	_load(SaveSchema.fresh(START), START)
	game.save.settings.reducedMotion = true
	game.progress.events.spawn("golden_poop", START)
	var old: Dictionary = game.save.activeEvent
	old.endsAt = START + 8000
	old.targets[0].expiresAt = old.endsAt
	_reload(2000)
	_check(game.save.activeEvent.endsAt - game.now == 3000, "old eight-second save keeps elapsed fraction")
	field.refresh()
	var y := field.targets[0].position.y
	_check(field.targets[0].rotation == 0.0, "reduced motion suppresses rotation")
	game.progress.events.set_field_available(false, game.now)
	_reload(60_000)
	game.progress.events.set_field_available(true, game.now)
	field.refresh()
	_check(field.targets[0].position.y == y and game.save.activeEvent.endsAt - game.now == 3000,
		"one pause across reload")
	_tick(2999)
	var id: String = game.save.activeEvent.targets[0].id
	_check(game.progress.events.catch_target(id, game.now, game.production), "last visible millisecond")
	_check(not game.progress.events.catch_target(id, game.now, game.production)
		and game.save.gtp in [0,5] and game.save.goldenPoopsCaught == 1, "single pays once")

func _rain_steps() -> void:
	for count: int in [0,1,4,5,11,12,19,20,30]:
		var state := SaveSchema.fresh(START)
		state.generators = {"plunger_intern":10}
		_load(state, START)
		game.progress.events.spawn("golden_rain", START)
		for index: int in count:
			var id: String = game.save.activeEvent.targets[0].id
			_check(game.progress.events.catch_target(id, game.now, game.production), "rain pickup")
			_tick(100)
		for locale: String in ["en","pl"]:
			TranslationServer.set_locale(locale)
			field.refresh()
			_check(("%d/30" % count) in field.event_label.text, "pickup count " + locale)
		var balance: int = game.save.gtp
		_tick(20_000)
		_check(game.save.gtp == balance and balance % 5 == 0 and balance <= count*5, "no final roll")
		var expected_pp := IncomeModel.reward_rate(game.production).mul(3 * count)
		_check(is_equal_approx(Big.of(game.save.currentPP).num(), expected_pp.num()), "production per pickup")

func _geometry() -> void:
	for extent: Vector2 in [Vector2(340,288),Vector2(384,568),Vector2(700,544)]:
		for reduced: bool in [true, false]:
			_load(SaveSchema.fresh(START), START)
			game.save.settings.reducedMotion = reduced
			field.size = extent
			field.refresh()
			game.progress.events.spawn("golden_rain", START)
			field.refresh()
			for button: TextureButton in field.targets:
				_check(button.position.y == 0, "all lanes start at top")
			for i: int in 14:
				_tick(100)
				for a: int in field.targets.size():
					var r := field.targets[a].get_global_rect()
					_check(field.get_global_rect().encloses(r) and r.size.x >= 44, "target hit area")
					if reduced and i == 13: _check(r.end.y >= extent.y * 0.9, "reaches bottom")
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
	var low: int = game.save.activeEvent.inspectionMin
	_tick(6599, low)
	events.set_field_available(false, game.now)
	_tick(12000, 5)
	events.set_field_available(true, game.now)
	_tick(5401, 0)
	for language: String in ["pl", "en"]:
		TranslationServer.set_locale(language)
		var result := field.event_result("plumber_inspection", false, 0, Big.new())
		_check("54%" in result and "55%" in result and ("%d–%d CPS" % [low,low+2]) in result,
			"just below threshold is not presented as a win " + language)
	events.spawn("plumber_inspection", game.now)
	_check(game.save.activeEvent.inspectionMin != low, "different band")
	_tick(6600, game.save.activeEvent.inspectionMin + 2)
	_check("55%" in field.event_label.text, "success threshold visible")
	_tick(5400, 0)
	_check(game.save.eventCompletions.plumber_inspection == 1, "exact threshold passes")

func _boss_deadline() -> void:
	_load(SaveSchema.fresh(START), START)
	game.save.flushCount = 3
	var events := game.progress.events
	_check(events.spawn("mega_clog", START), "boss start")
	var boss: Dictionary = game.save.activeEvent
	_check(boss.tapTarget == 500 and boss.endsAt == START + 60000, "500 taps within 60 seconds")
	for i: int in 499:
		events.boss_tap(START + i*120, game.production)
	_check(game.save.activeEvent != null and boss.taps == 499, "499 is insufficient")
	events.boss_tap(START + 59999, game.production)
	_check(game.save.activeEvent == null and game.save.clogsCompleted == 1, "last millisecond win")

func _draws() -> void:
	for id: String in ["golden_poop","golden_rain","plumber_inspection","mega_clog"]:
		_load(SaveSchema.fresh(START), START)
		var hits := 0
		var amount := 5 if id.begins_with("golden") else 3
		var seen := {}
		for i: int in 20000:
			game.save.journey.freeGtp = 0
			var run := {"defId":id, "type":id}
			var gtp := game.progress.events._roll_bonus(run)
			if gtp != 0:
				_check(gtp == amount and not run.has("prize"), "exact standalone payout")
			if gtp or run.has("prize"):
				hits += 1
				var item: String = run.get("prize","gtp")
				seen[item] = seen.get(item,0)+1
		var expected := 400 if amount == 5 else 800 if id == "plumber_inspection" else 1000
		_check(absi(hits-expected) < 150, "seeded bonus frequency " + id)
		_check(game.save.gtp == seen.gtp * amount, "wallet total")
		if id == "mega_clog":
			_check(seen.size() == 4 and seen.key == game.save.inventoryKeys.regular
				and seen.regular == game.save.inventoryChests.regular
				and seen.timed0 == game.save.journey.stock.timed0, "inventory totals")
			for tally: int in seen.values():
				_check(absi(tally - 250) < 75, "equal boss odds")
		print(id, " / 20000: ", seen)

func _run() -> void:
	_load(SaveSchema.fresh(START), START)
	root.add_child(field)
	field.theme = GameStyle.build()
	field.size = Vector2(384, 568)
	field.setup(game)
	_rain()
	_single()
	_single_restore()
	_rain_steps()
	_geometry()
	_inspection()
	_boss_deadline()
	_draws()
	game.tapped.emit({"gained":Big.of(2), "crit":false})
	game.tapped.emit({"gained":Big.of(3), "crit":false})
	game.tapped.emit({"gained":Big.of(7), "crit":true})
	_check(field.floaters[0].text == "+5" and field.floaters[1].text == "+7!", "two independent sums")
	_check(not field.floaters[0].get_rect().intersects(field.floaters[1].get_rect()), "different gain lanes")
	field.queue_free()
	await process_frame
	print("Event field checks: ", checks, " failures: ", failures)
	quit(1 if failures else 0)
