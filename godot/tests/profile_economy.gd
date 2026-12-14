extends SceneTree
## Microbenchmark only. No UI, services, filesystem writes or save I/O.

const START_MS := 1_720_000_000_000


func _initialize() -> void:
	var db := GameCatalog.load_data()
	for late: bool in [false, true]:
		var state := SaveSchema.fresh(START_MS)
		for def: Dictionary in db.GENERATORS:
			if not late and state.generators.size() == 2:
				break
			state.generators[def.id] = 500 if late else 10
			state.claimedGeneratorMilestones[def.id] = [10, 25, 50, 100, 250, 500] if late else [10]
		state.flushCount = 100 if late else 0
		for def: Dictionary in db.UPGRADES:
			if late or def.id == "more_fiber":
				state.purchasedRunUpgrades[def.id] = 1
		state.currentPP = Big.of(1e80).data()
		var economy := Economy.new(state, db)
		economy.rng.seed = 1234
		for action: String in ["production", "tap", "tick", "advice", "new_stock"]:
			var n := 100 if action in ["advice", "new_stock"] else 2000
			var times := PackedInt64Array()
			for i: int in range(n):
				if action == "new_stock":
					state.generators.plunger_intern += 1
				var start := Time.get_ticks_usec()
				match action:
					"production": economy.production(START_MS)
					"tap": economy.tap(START_MS + 100 * i)
					"tick": economy.tick(START_MS + 200000 + 100 * i, 100)
					_: economy.advice(START_MS)
				times.push_back(Time.get_ticks_usec() - start)
			times.sort()
			print("%s %s n=%d p50=%dus p95=%dus" % ["late" if late else "early",
				action, n, times[floori(n * 0.50)], times[floori(n * 0.95)]])
	quit()
