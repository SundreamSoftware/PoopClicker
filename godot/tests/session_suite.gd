class_name SessionSuite
extends RefCounted

static func run() -> Array[String]:
	var errors: Array[String] = []
	var test := SessionSuite.new()
	test._exercise(errors)
	return errors

func _exercise(errors: Array[String]) -> void:
	var timestamp := 1784548800000
	var path := "user://loop-%d.json" % Time.get_ticks_usec()
	var game := GameSession.new()
	var platform := PlatformService.new()
	game.start(SaveStore.new(path),platform,timestamp)
	if game._authorized("daily_reroll","0",game._generation,ChallengeCalendar.date_key(timestamp-86400000)) or game.save.dailyRerollsUsed:
		errors.append("yesterday's authorization replaced today's challenge")
	game.economy.rng.seed = 83
	var gen: String = game.catalog.GENERATORS.front().id
	if game.act("buy",gen): errors.append("empty wallet")
	for i: int in 60:
		game.advance(85)
		game.tap()
	if not game.act("buy",gen): errors.append("first generator")
	if game.act("buy",game.catalog.UPGRADES.front().id): errors.append("premature upgrade")
	game.advance(2010)
	var stored := SaveStore.new(path).restore(game.now)
	if stored.tapCount != 60 or stored.generators.get(gen) != 1: errors.append("timed checkpoint")
	if not game.act("streak") or game.act("streak"): errors.append("daily streak idempotency")
	var sessions: int = game.save.sessionsCount
	game.suspend()
	var elapsed: int = game.save.totalPlayTimeMs
	game.advance(10000)
	if game.save.totalPlayTimeMs != elapsed: errors.append("suspended accrual")
	game.resume(game.now+3600000)
	game.resume(game.now+3600000)
	if game.save.sessionsCount != sessions: errors.append("resume replaced session")
	if game.save.offlineReward == null:
		errors.append("missing reward")
	else:
		var expected := Big.of(game.save.currentPP).add(Big.of(game.save.offlineReward.earned).mul(2))
		if not game.act("double_offline") or game.act("offline"): errors.append("offline claim")
		if expected.cmp(game.save.currentPP) != 0: errors.append("double reward total")
	if platform.premium():
		if not game.act("boost","income_boost") or game.act("boost","income_boost"):
			errors.append("boost authorization and cooldown")
	if game.act("spawn","golden_rain"): errors.append("unapproved event")
	if game.act("setting","uiScale",120) == false or not is_equal_approx(game.save.settings.uiScale,1.2):
		errors.append("UI scale")
	if game.import_text("[]") or game.economy.level(gen) != 1: errors.append("bad import changed live player")
	# Play through the first threshold with normal income and real store transactions.
	for step: int in 1200:
		if game.economy.flush_preview(game.now).canFlush: break
		game.advance(1000)
		for i: int in 6: game.tap()
		if step%5 == 0: game.act("buy",gen)
	if not game.act("flush") or game.save.flushCount != 1 or game.economy.level(gen) != 1:
		errors.append("could not finish and reset a normal run")
	var fp: float = game.save.flushPower
	var exported := game.store.export_json(game.save)
	game.suspend()
	platform.free()
	var restored := GameSession.new()
	var services := PlatformService.new()
	restored.start(SaveStore.new(path),services,game.now+200)
	if restored.save.flushPower != fp or restored.save.flushCount != 1:
		errors.append("cold launch lost prestige")
	if not restored.act("reset") or restored.save.flushPower != 0 or not is_equal_approx(restored.save.settings.uiScale,1.2):
		errors.append("reset and preferences")
	if not restored.import_text(exported) or restored.save.flushCount != 1:
		errors.append("export/import round trip")
	services.free()
	for suffix: String in ["",".bak",".tmp",".before-import"]:
		if FileAccess.file_exists(path+suffix): DirAccess.remove_absolute(ProjectSettings.globalize_path(path+suffix))
