extends SceneTree
## Optional long regression. One hour of simulated active input spread across 30 UTC days.
const START := 1784548800000
const DAY := 86400000
const DAYS := 30
const TICKS := 1200
const TICK_MS := 100
var failed := false
var purchases := 0
var offers := 0
var flushes := 0
var path := "user://month-%d-%d.json" % [OS.get_process_id(),Time.get_ticks_usec()]

func _initialize() -> void:
	_run.call_deferred()

func _expect(condition: bool, label: String, day: int) -> void:
	if not condition:
		failed = true
		printerr("Day %d failed at %s" % [day+1,label])

func _run() -> void:
	var total := Big.new()
	for day: int in DAYS:
		var session := GameSession.new()
		var services := PlatformService.new()
		session.start(SaveStore.new(path),services,START + day * DAY)
		session.economy.rng.seed = 13 + day
		session.progress.events.rng.seed = 42 + day
		_expect(session.save.sessionsCount == day+1,"reload",day)
		_expect(session.save.tapCount == day * TICKS / 2,"saved taps",day)
		_expect(Big.of(session.save.lifetimePPEarned).cmp(total) == 0,"durable earnings",day)
		if session.save.offlineReward != null:
			offers += 1
			_expect(session.act("offline") and not session.act("offline"),"single claim",day)
		_expect(session.act("streak") and not session.act("streak"),"streak",day)
		for step: int in TICKS:
			session.advance(TICK_MS)
			if step % 2 == 0:
				session.tap()
			if step % 100 == 99:
				for i: int in range(5,-1,-1):
					if session.act("buy",session.catalog.GENERATORS[i].id):
						purchases += 1
						break
		if day % 7 == 6 and session.economy.flush_preview(session.now).canFlush:
			_expect(session.act("flush"),"prestige",day)
			flushes += 1
		_expect(Big.of(session.save.currentPP).m >= 0,"nonnegative wallet",day)
		_expect(Big.of(session.save.lifetimePPEarned).gt(total),"earnings",day)
		total = Big.of(session.save.lifetimePPEarned)
		session.suspend()
		var stored := SaveStore.new(path).restore(session.now)
		_expect(stored.tapCount == (day+1) * TICKS / 2 and stored.flushCount == flushes,"checkpoint",day)
		services.free()
		_expect(Big.of(stored.lifetimePPEarned).cmp(total) == 0,"exact PP",day)
		if failed:
			quit(1)
			return
	_expect(offers >= 25 and purchases > 0 and flushes > 0,"progression",DAYS-1)
	print("Days %d, taps %d, purchases %d, offline claims %d, Flushes %d, failure %s" % [
		DAYS, DAYS * TICKS / 2, purchases, offers, flushes, failed])
	for suffix: String in ["",".bak",".tmp"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path+suffix))
	quit(1 if failed else 0)
