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
	var service := PlatformService.new()
	root.add_child(service)
	var game := GameSession.new()
	game.start(SaveStore.new("user://fixture-%d.json" % Time.get_ticks_usec()),service,NOW)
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
	service.free()
	print("Cloud sync failures ",errors)
	quit(errors)
