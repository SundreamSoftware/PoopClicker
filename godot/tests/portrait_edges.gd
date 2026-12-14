extends SceneTree
## Inspect the body in isolation so white eyes, clothes and room highlights
## cannot be mistaken for an opaque white matte in the silhouette.
var checks := 0
var failures := 0
var rendered := DisplayServer.get_name() != "headless"

func _initialize() -> void:
	_run.call_deferred()

func _expect(condition: bool, description: String) -> void:
	checks += 1
	if not condition:
		printerr("FAIL ", description)
		failures += 1

func _inspect(image: Image, material: String, diameter: int) -> void:
	var bright := 0
	var samples := 0
	for y: int in range(0, image.get_height(), 2):
		for step: int in [1, -1]:
			var x := 0 if step == 1 else image.get_width() - 1
			while x >= 0 and x < image.get_width():
				var pixel := image.get_pixel(x, y)
				if pixel.a >= 0.20:
					samples += 1
					if minf(pixel.r, minf(pixel.g, pixel.b)) > 0.4:
						bright += 1
					break
				x += step
	_expect(samples > diameter / 2.0 and bright == 0,
		"%s at %d px had %d white samples in %d" % [material, diameter, bright, samples])

func _run() -> void:
	var preview := SubViewport.new()
	preview.transparent_bg = true
	preview.size = Vector2i(686, 686)
	root.add_child(preview)
	var portrait := CostumePortrait.new()
	preview.add_child(portrait)
	portrait.costume.hide()
	var checked := {}
	for skin: Dictionary in GameCatalog.load_data().SKINS:
		var material := GameCatalog.material(skin.id)
		if checked.has(material): continue
		checked[material] = true
		portrait.dress(skin.id)
		var hard_cut := material in CostumePortrait.RIM_INK
		_expect((portrait.body.material != null) == hard_cut, "edge treatment " + material)
		if rendered and hard_cut:
			portrait.body.self_modulate = Color.WHITE
			for diameter: int in [205, 336, 650]:
				portrait.size = Vector2.ONE * diameter
				portrait.position = (Vector2(preview.size) - portrait.size) * 0.5
				preview.render_target_update_mode = SubViewport.UPDATE_ONCE
				await RenderingServer.frame_post_draw
				_inspect(preview.get_texture().get_image(), material, diameter)
		portrait.dress(skin.id, true)
		_expect(portrait.body.material == null, "preserve thumbnail " + material)
	_expect(checked.size() == 15 and CostumePortrait.RIM_INK.size() == 10, "all materials covered")
	preview.queue_free()
	await process_frame
	print("Portrait edge checks: ", checks, " failures: ", failures)
	quit(0 if failures == 0 else 1)
