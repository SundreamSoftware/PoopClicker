extends SceneTree

const NOW := 1767225600000
var errors := 0

func check(ok: bool, label: String) -> void:
	if not ok:
		errors += 1
		printerr(label)

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	_round_trip(false)
	_round_trip(true)
	_campaign_conflict(2, 19, 2)
	_campaign_conflict(2, 90, 3)
	_campaign_conflict(3, 100, 4)
	_campaign_conflict(4, 100, 5)
	print("Cloud sync failures ",errors)
	quit(errors)

func _round_trip(pilot: bool) -> void:
	var service := PlatformService.new()
	root.add_child(service)
	var game := GameSession.new()
	game.use_era = pilot
	game.start(SaveStore.new("user://fixture-%d.json" % Time.get_ticks_usec()),service,NOW)
	check(game.save.has("era") == pilot,"correct schema for each build")
	var cloud := service.cloud
	var bridge := PlatformSuite.TestBridge.new()
	cloud.native = bridge
	cloud.bind_session(game)
	var player := "player".sha256_text()
	check(not cloud.ready and bridge.last=="cloud","initial read")
	cloud.reply({"id":1,"result":{"player":player,"revision":0}})
	check(cloud.ready and game.save.cloudPlayer==player,"migration")
	cloud.queue_settle("fixture")
	cloud.reply({"id":2,"result":{"player":player,"revision":1,"saved":true}})
	check(bridge.settled==0,"no early consumption")
	cloud.tick(4000)
	cloud.reply({"id":3,"result":{"player":player,"revision":2,"saved":true}})
	check(bridge.settled==1,"consume after commit")
	var remote := game.save.duplicate(true)
	GtpBalance.add(remote,100,"iap",false)
	GtpBalance.spend(remote,30,"skin")
	var blob := game.store.export_json(remote)
	check(cloud.sync_now(true,false),"upload")
	cloud.reply({"id":4,"result":{"player":player,"revision":3,"blob":blob}})
	check(game.save.gtp==0 and not cloud.ready and not cloud.upload(blob),"conflict blocks overwrites")
	check(not cloud.can_restore(blob+" "),"exact response")
	check(game.import_text(blob) and game.save.gtp==70 and game.save.cloudRevision==3,"restore")
	# A refund on another device must restore a signed wallet.
	var negative := game.save.duplicate(true)
	GtpBalance.spend(negative,93,"refund")
	var debt_blob := game.store.export_json(negative)
	cloud.sync_now(false,false)
	cloud.reply({"id":5,"result":{"player":player,"revision":4,"blob":debt_blob}})
	check(game.import_text(debt_blob) and game.save.gtp == -23,"restore debt from cloud")
	var saved := game.store.restore(NOW)
	check(saved.gtp == -23 and saved.cloudSpent==123 and saved.cloudEarned==0,"wallet survives restart")
	cloud.sync_now(false,false)
	cloud.reply({"id":6,"result":{"player":"other".sha256_text(),"revision":3}})
	check(not cloud.ready and game.save.cloudPlayer==player,"account isolation")
	if pilot:
		_upgrade_cloud(game, cloud, player)
	service.free()

func _upgrade_cloud(game: GameSession, cloud: CloudSaveService, player: String) -> void:
	var old := SaveSchema.fresh(NOW)
	old.cloudPlayer = player
	old.cloudRevision = 4
	old.flushCount = 150
	old.journey.bestFlush = 150
	old.journey.extraSlot = true
	old.gtp = -23
	old.cloudSpent = 123
	var blob := game.store.export_json(old)
	check(cloud.sync_now(false,false), "read v5 on pilot client")
	cloud.reply({"id":7,"result":{"player":player,"revision":5,"blob":blob}})
	check(cloud.can_restore(blob) and game.save.flushCount == 0, "remote migration awaits confirmation")
	check(game.import_text(blob) and game.save.schemaVersion == 6 and game.save.flushCount == 100
		and game.save.era.total == 150 and game.save.journey.extraSlot, "legacy progress through F150")
	var next := game.save.duplicate(true)
	check(EraRules.prestige(next), "confirmed transition to R02")
	var damaged := next.duplicate(true)
	damaged.era.current = 1
	var invalid := game.store.export_json(damaged)
	check(cloud.sync_now(false,false), "read invalid v6 on pilot client")
	cloud.reply({"id":8,"result":{"player":player,"revision":6,"blob":invalid}})
	check(not cloud.can_restore(invalid) and game.save.era.chapter == 1 and game.save.cloudRevision == 5,
		"invalid v6 cannot advance revision")
	blob = game.store.export_json(next)
	check(cloud.sync_now(false,false), "read valid v6 on pilot client")
	cloud.reply({"id":9,"result":{"player":player,"revision":6,"blob":blob}})
	check(game.import_text(blob), "restore v6 after Prestige")
	var saved := game.store.restore(NOW)
	check(saved.era.chapter == 2 and saved.era.rooms == [26] and saved.era.discovered.size() == 26
		and saved.flushCount == 0 and saved.flushPower == 0 and saved.gtp == -23 and saved.cloudRevision == 6,
		"cloud preserves R02, room history and debt after restart")


func _campaign_conflict(chapter: int, from_f: int, revision: int) -> void:
	var service := PlatformService.new()
	root.add_child(service)
	var game := GameSession.new()
	game.use_era = true
	var path := "user://cloud-r%d-%d.json" % [chapter,Time.get_ticks_usec()]
	game.start(SaveStore.new(path),service,NOW)
	var cloud := service.cloud
	var bridge := PlatformSuite.TestBridge.new()
	cloud.native = bridge
	cloud.bind_session(game)
	var player := "player".sha256_text()
	var old := FileAccess.get_file_as_string("res://tests/era_r%02d_f%d.json" % [chapter,from_f])
	cloud.reply({"id":1,"result":{"player":player,"revision":revision,"blob":old}})
	check(game.import_text(old) and game.save.flushCount == from_f and game.save.cloudRevision == revision,
		"restore original v6 F%d from cloud" % from_f)
	var remote := game.save.duplicate(true)
	if from_f == 100:
		# Force the real session transaction to fail before advancing the local slot.
		var blocker := ProjectSettings.globalize_path(path + ".tmp")
		var original := FileAccess.get_file_as_string(path)
		check(DirAccess.make_dir_absolute(blocker) == OK, "block R%02d Prestige write" % chapter)
		check(not game.act("breakthrough") and game.save == remote
			and FileAccess.get_file_as_string(path) == original, "failed Prestige leaves R%02d intact" % chapter)
		check(DirAccess.remove_absolute(blocker) == OK, "unblock R%02d Prestige write" % chapter)
		check(EraRules.prestige(remote), "other device completes R%02d Prestige" % chapter)
	else:
		check(EraRules.flush(remote), "remote device crosses R02 Flood after F%d" % from_f)
	if from_f == 90:
		for i: int in range(92,101):
			remote.runPPEarned = EraEconomy.requirement(remote).data()
			check(EraRules.flush(remote), "remote R02 F%d" % i)
		check(EraRules.prestige(remote), "remote Prestige to R03")
	var blob := game.store.export_json(remote)
	check(cloud.sync_now(true,false), "stale F%d upload" % from_f)
	cloud.reply({"id":2,"result":{"player":player,"revision":revision+1,"blob":blob}})
	check(not cloud.ready and not cloud.upload(old) and cloud.can_restore(blob)
		and game.save.flushCount == from_f and game.save.cloudRevision == revision, "hold F%d until confirmed" % from_f)
	check(game.import_text(blob), "confirm newer campaign save")
	var saved := game.store.restore(NOW)
	check(saved.era.scientific and saved.cloudRevision == revision+1, "persist accepted revision and settings")
	if from_f == 19:
		check(saved.flushCount == 20 and saved.era.current == 31 and saved.gtp == -23, "persist F20")
	elif from_f == 90:
		check(saved.era.chapter == 3 and saved.era.current == 51 and saved.flushCount == 0
			and saved.gtp == 227 and saved.era.total == 200 and saved.journey.cycles == 2
			and saved.ownedSkins.count("void_poop") == 1, "persist R03 without replaying milestone 200")
	else:
		var first := chapter * 25 + 1
		check(saved.era.chapter == chapter + 1 and saved.era.current == first and saved.era.discovered.size() == first
			and saved.flushCount == 0 and saved.era.total == chapter * 100 and saved.journey.cycles == chapter
			and saved.journey.gpTotal == chapter * 5 and saved.gtp == 477 and saved.equippedCostumeId == "void_poop"
			and not game.act("breakthrough"), "restored save cannot repeat R%02d Prestige" % chapter)
	service.free()
