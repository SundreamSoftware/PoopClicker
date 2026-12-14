extends SceneTree
## Isolate progression hooks. Production is computed before timing so an idle
## tick excludes the economy, service callbacks, save I/O and UI rendering.

const START_MS := 1_797_249_600_000
const SAMPLES := 2000
const STEP_MS := 100

func _initialize() -> void:
	var db := GameCatalog.load_data()
	for late: bool in [false, true]:
		for action: String in ["sync", "next_goals", "tap", "shower", "idle"]:
			_measure(db, late, action)
	quit()

func _measure(db: Dictionary, late: bool, action: String) -> void:
	var state := SaveSchema.fresh(START_MS)
	state.nextRandomEventAt = START_MS + (SAMPLES + 1) * STEP_MS
	state.nextGoldenPoopAt = state.nextRandomEventAt
	if late:
		state.flushCount = 100
		for gen: Dictionary in db.GENERATORS:
			state.generators[gen.id] = 100
		for skin: Dictionary in db.SKINS:
			if skin.id not in state.ownedSkins:
				state.ownedSkins.append(skin.id)
	var economy := Economy.new(state, db)
	var progression := Progression.new(state, db, economy)
	progression.bootstrap(START_MS)
	progression.events.rng.seed = 1234
	var prod := economy.production(START_MS)
	var times := PackedInt64Array()
	for i: int in SAMPLES:
		var now := START_MS + i * STEP_MS
		if action == "shower" and state.activeEvent == null:
			progression.spawn_event("golden_rain", now)
		var before := Time.get_ticks_usec()
		match action:
			"sync": progression.sync(now)
			"next_goals": progression.next_goals(now)
			"tap": progression.tap(now, prod)
			_: progression.tick(now, STEP_MS, 0, prod)
		times.push_back(Time.get_ticks_usec() - before)
		progression.urgent_save = false
	times.sort()
	print("%s %s n=%d p50=%dus p95=%dus" % ["late" if late else "early", action,
		SAMPLES, times[floori(SAMPLES * 0.5)], times[floori(SAMPLES * 0.95)]])
