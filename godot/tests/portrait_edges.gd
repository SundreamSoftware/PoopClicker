extends SceneTree
## Inspect the body in isolation so white eyes, clothes and room highlights
## cannot be mistaken for an opaque white matte in the silhouette.
var checks := 0
var failures := 0
var rendered := DisplayServer.get_name() != "headless"
# Expected lip heights at the clasp, under each cheek and near the shoulders.
# These are measurements in the art frame, independent of the shader equations.
const COLLAR_EDGES := {
	"vampire_poop": [Vector2(0,293), Vector2(54,300), Vector2(88,286), Vector2(100,279)],
	"nuclear_poop": [Vector2(0,295), Vector2(54,289), Vector2(88,278), Vector2(100,272)],
}
# The last sample on wrapped outfits is outside the cheek at offset 148.
const WRAPPED_EDGES := {
	"void_poop": [Vector2(0,291), Vector2(100,277), Vector2(120,264), Vector2(148,244)],
	"ceo_poop": [Vector2(0,299), Vector2(100,277), Vector2(120,264), Vector2(148,244)],
	"gamer_poop": [Vector2(0,297), Vector2(100,282), Vector2(120,272), Vector2(148,234)],
	"holographic_poop": [Vector2(0,295), Vector2(100,268), Vector2(120,256), Vector2(148,239)],
	"multiverse_poop": [Vector2(0,295), Vector2(35,305), Vector2(100,280), Vector2(115,266), Vector2(148,221)],
	"schrodingers_poop": [Vector2(0,295), Vector2(100,278), Vector2(120,267), Vector2(148,235)],
	"toilet_tycoon": [Vector2(0,299), Vector2(54,291), Vector2(100,272), Vector2(115,260), Vector2(148,216)],
}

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

func _capture(preview: SubViewport) -> Image:
	preview.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	return preview.get_texture().get_image()

func _compare_skin(base: Image, suited: Image, label: String) -> void:
	# Compare the two cheeks independently from eye level down to the chin.
	# Stay inside the silhouette and allow a small difference for collar shadows.
	for side: int in [-1, 1]:
		var error := 0.0
		var samples := 0
		for y: int in range(214, 276, 2):
			for dx: int in range(4, 81, 2):
				var art := Vector2(200 + dx * side, y)
				var p := Vector2i(CostumePortrait.Wardrobe.ORIGIN + art * CostumePortrait.Wardrobe.FACTOR)
				var delta := base.get_pixelv(p) - suited.get_pixelv(p)
				error += absf(delta.r) + absf(delta.g) + absf(delta.b)
				samples += 3
		var mean_error := error / samples
		_expect(mean_error < .02, "%s cheek %d mean RGB error %.4f" % [label, side, mean_error])

func _texture_fit(preview: SubViewport, portrait: CostumePortrait) -> void:
	# Lava cracks expose stretched texture even if the silhouette passes.
	# Exercise the original collection at both resolutions, then both skin
	# families in the wardrobe. Each bare portrait supplies its own reference.
	portrait.face.hide()
	var outfits := ["taco_poop", "gamer_poop", "vampire_poop", "toilet_tycoon"]
	for small: bool in [false, true]:
		portrait.dress("lava", small)
		var base := await _capture(preview)
		for outfit: String in outfits:
			portrait.dress("lava", small, outfit)
			_compare_skin(base, await _capture(preview), "lava %s thumbnail=%s" % [outfit, small])
	for skin: String in ["lava", "s40"]:
		portrait.dress_look([skin, "", "", "", "", ""])
		var base := await _capture(preview)
		for outfit: String in outfits:
			portrait.dress_look([skin, outfit, "", "", "", ""])
			_compare_skin(base, await _capture(preview), "%s %s wardrobe" % [skin, outfit])

func _cheeks(image: Image, origin: Vector2, factor: Vector2) -> bool:
	# Check both painted edges just inside their silhouette. The old mask
	# cut across the cheek at eye level and pulled away from the shoulders.
	for side: int in [-1, 1]:
		for point: Vector2 in [Vector2(136,220), Vector2(133,245), Vector2(127,260)]:
			var sample := origin + Vector2(200 + side * point.x, point.y) * factor
			if image.get_pixelv(Vector2i(sample)).a < .90: return false
	return true

func _neckline(image: Image, garment: CostumePortrait.Wardrobe, dressed: bool) -> bool:
	var origin := garment.position
	var factor := garment.scale
	# In 400 px costume coordinates, the chin must reach the collar while
	# the lower roll stays inside both shoulders. Test actual shader output.
	if not dressed:
		for side: int in [-1, 1]:
			for point: Vector2 in [Vector2(120,278), Vector2(104,298), Vector2(82,320)]:
				point.x *= side
				var sample := origin + (Vector2(200,0) + point) * factor
				if image.get_pixelv(Vector2i(sample)).a > .05: return false
	# The open mouth sits above y=285. With the outfit on, inspect the
	# entire join for holes that a body-only silhouette check would miss.
	var half := 116 if dressed else 52
	if dressed and garment.id in WRAPPED_EDGES:
		half = 130
	for y: int in range(260, 312 if dressed else 285):
		for x: int in range(200 - half, 201 + half):
			var sample := origin + Vector2(x,y) * factor
			if image.get_pixelv(Vector2i(sample)).a < .90: return false
	return true

func _front_lip(preview: SubViewport, portrait: CostumePortrait) -> void:
	# Hide the skin. A fully opaque composite can still hide a misplaced lining.
	var garment := portrait.costume
	portrait.body.hide()
	var layer := await _capture(preview)
	portrait.body.show()
	for point: Vector2 in COLLAR_EDGES.get(garment.id, WRAPPED_EDGES.get(garment.id)):
		for side: int in [-1, 1]:
			if point.x == 0 and side == 1: continue
			var edge := garment.position + Vector2(200 + side * point.x, point.y) * garment.scale
			var above := layer.get_pixelv(Vector2i(edge + Vector2.UP * 4))
			var below := layer.get_pixelv(Vector2i(edge + Vector2.DOWN * 4))
			_expect(above.a < .05 and below.a > .95, "%s front lip at %s" % [garment.id, edge])

func _kernels(preview: SubViewport, portrait: CostumePortrait, skin: String, small: bool) -> void:
	# Corn is embedded in the bare skin. Neither a hat cut nor a collar applies.
	portrait.dress(skin, small)
	var texture := portrait.body.texture
	var material := portrait.body.material
	var body := portrait.body.get_rect()
	var face := portrait.face.get_rect()
	var label := "%s kernels, thumbnail=%s" % [skin, small]
	portrait.dress(skin, small, "corny_poop")
	_expect(portrait.body.texture == texture and portrait.body.material == material
		and portrait.body.get_rect().is_equal_approx(body), label + " preserve skin")
	_expect(portrait.face.get_rect().is_equal_approx(face), label + " preserve face")
	_expect(portrait.costume.sprite != null and portrait.costume.material == null, label + " overlay")
	if not rendered: return
	portrait.costume.hide()
	var base := await _capture(preview)
	portrait.costume.show()
	portrait.body.hide()
	var layer := await _capture(preview)
	portrait.body.show()
	var covered := 0
	var outside := 0
	for y: int in layer.get_height():
		for x: int in layer.get_width():
			if layer.get_pixel(x,y).a < .20: continue
			covered += 1
			if base.get_pixel(x,y).a < .90: outside += 1
	_expect(outside == 0, "%s outside silhouette: %d" % [label, outside])
	# A solid cob or a broad band of leaves would cover much of the portrait.
	_expect(covered > 100 and covered < layer.get_width() * layer.get_height() * .15,
		"%s sparse coverage: %d" % [label, covered])

func _collars(preview: SubViewport, portrait: CostumePortrait, skin: String) -> void:
	portrait.size = Vector2.ONE * 512
	portrait.position = Vector2.ZERO
	var garment := portrait.costume
	var count := 0
	for outfit: String in garment.TILES:
		if outfit in SkinPerks.ACCESSORIES: continue
		count += 1
		for small: bool in [false, true]:
			if outfit == "corny_poop":
				await _kernels(preview, portrait, skin, small)
				continue
			portrait.dress(skin, small, outfit)
			var mat := portrait.body.material as ShaderMaterial
			_expect(mat != null and mat.shader == CostumePortrait.COLLECTION_FIT
				and mat.get_shader_parameter("garment") == garment.sprite.atlas,
				"%s %s fit, thumbnail=%s" % [skin,outfit,small])
			if not rendered: continue
			for dressed: bool in [false,true]:
				garment.visible = dressed
				var image := await _capture(preview)
				if not dressed:
					_expect(_cheeks(image, garment.position, garment.scale),
						"%s %s cheek width, thumbnail=%s" % [skin,outfit,small])
				_expect(_neckline(image, garment, dressed),
					"%s %s neckline, thumbnail=%s dressed=%s" % [skin,outfit,small,dressed])
			if outfit in COLLAR_EDGES or outfit in WRAPPED_EDGES:
				await _front_lip(preview, portrait)
	_expect(count == 40, "all collection outfits checked")
	portrait.dress(skin)
	_expect(portrait.body.material == portrait.rim, "unequip restores the full silhouette")
	_expect(garment.material == null, "unequip removes the collar mask")

func _run() -> void:
	var preview := SubViewport.new()
	preview.transparent_bg = true
	preview.size = Vector2i(686, 686)
	root.add_child(preview)
	var portrait := CostumePortrait.new()
	preview.add_child(portrait)
	portrait.costume.hide()
	var checked := {}
	for id: String in GameCatalog.load_data().P4_COLLECTION_SKIN_IDS:
		var material := GameCatalog.material(id)
		checked[material] = true
		portrait.dress(id)
		_expect(portrait.body.material != null and portrait.body.texture.get_size() == Vector2(320,320), "edge treatment " + material)
		if rendered:
			portrait.body.self_modulate = Color.WHITE
			for diameter: int in [205, 336, 650]:
				portrait.size = Vector2.ONE * diameter
				portrait.position = (Vector2(preview.size) - portrait.size) * 0.5
				_inspect(await _capture(preview), material, diameter)
		portrait.dress(id, true)
		_expect(portrait.body.material == null and portrait.body.texture.get_size() == Vector2(192,192), "preserve thumbnail " + material)
	_expect(checked.size() == 15, "all materials covered")
	preview.size = Vector2i(512,512)
	if "--all-skins" in OS.get_cmdline_user_args():
		_expect(rendered, "--all-skins requires a rendering display")
		for id: String in GameCatalog.load_data().P4_COLLECTION_SKIN_IDS:
			await _collars(preview, portrait, id)
	else:
		await _collars(preview, portrait, "pearl")
	if rendered:
		await _texture_fit(preview, portrait)
	preview.queue_free()
	await process_frame
	print("Portrait edge checks: ", checks, " failures: ", failures)
	quit(0 if failures == 0 else 1)
