extends SceneTree

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var app: GameRoot = load("res://main/main.tscn").instantiate()
	app.storage_path = "user://demo-%s.json" % Time.get_ticks_usec()
	root.add_child(app)
	app.clock.stop()
	app.navigate("shop")
	await process_frame
	var demo_button := app.panels.page.bar.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.text == "TEST · 14")
	assert(demo_button.size() == 1)
	demo_button[0].pressed.emit()
	await process_frame
	var game := app.game
	var offers := game.platform.products(game.now)
	assert(offers.size() == 14)
	for item: Dictionary in offers:
		assert(app.panels.page.entries.has(item.id))
		assert(item.price.begins_with("$"))
		assert(game.platform.purchase(item.id,game.now))
		await process_frame
	assert(game.save.purchaseLedger.size() == 14)
	assert(game.save.removeAds and game.save.ownedIapProducts.size() == 8)
	assert(not game.platform.purchase("remove_ads",game.now))
	assert(game.platform.purchase("gtp_small",game.now))
	assert(game.save.purchaseLedger.size() == 15)
	print("DEMO OK")
	quit()
