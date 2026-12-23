extends SceneTree
## Rebuild after changing skin silhouettes. From the repository root run
## godot --headless --path godot --script "$PWD/tools/godot/bake_wardrobe_profiles.gd"
## Store per-scanline UV landmarks instead of an extra copy of each skin.
const PATH := "res://assets/wardrobe/profiles.png"
const COLLECTION := [Vector2(7,0), Vector2(69,74), Vector2(98,99), Vector2(161,178),
	Vector2(179,196), Vector2(215,230), Vector2(246,256), Vector2(273,272), Vector2(291,278), Vector2(334,280)]
const MODERN := [Vector2(0,0), Vector2(74,69), Vector2(99,98), Vector2(178,161), Vector2(258,223), Vector2(379,0)]


func _outline(id: String) -> PackedVector2Array:
	var image: Image
	if id in WardrobeCatalog.DATA.data.items:
		var cell: Array = WardrobeCatalog.DATA.data.sprites[id]
		var sheet := Image.load_from_file(ProjectSettings.globalize_path("res://assets/wardrobe/" + cell[0]))
		image = sheet.get_region(Rect2i(cell[1], cell[2], cell[3], cell[4]))
	else:
		image = Image.load_from_file(ProjectSettings.globalize_path("res://assets/P4_skins/%s.png" % GameCatalog.material(id)))
	var rows := PackedVector2Array()
	for y: int in image.get_height():
		var a := 0
		var b := image.get_width() - 1
		while a <= b and image.get_pixel(a,y).a < .5: a += 1
		if a > b:
			rows.append(Vector2.ZERO)
			continue
		while image.get_pixel(b,y).a < .5: b -= 1
		var left := image.get_pixel(a-1,y).a if a else 0.0
		var right := image.get_pixel(b+1,y).a if b+1 < image.get_width() else 0.0
		rows.append(Vector2(a-.5 + inverse_lerp(left, image.get_pixel(a,y).a, .5),
			b+1.5 - inverse_lerp(right, image.get_pixel(b,y).a, .5)))
	return rows


func _span(rows: PackedVector2Array, y: float) -> Vector2:
	var i := floori(y)
	return rows[i].lerp(rows[mini(i+1,rows.size()-1)], y-i)


func _encode(pair: Vector2) -> Color:
	# Two fixed-point values. Keep alpha nonzero to preserve the other bytes.
	var x := roundi(pair.x * 64.0)
	var y := roundi(pair.y * 64.0)
	return Color8(x >> 8, x & 255, y >> 8, maxi(1, y & 255))


func _profile(image: Image, index: int, id: String, target: PackedVector2Array, old_outfit: bool) -> void:
	var source := _outline(id)
	var anchors := (COLLECTION if old_outfit else MODERN).duplicate()
	var top := 0
	var end := source.size() - 1
	while source[top] == Vector2.ZERO: top += 1
	while source[end] == Vector2.ZERO: end -= 1
	anchors[0].y = top
	if not old_outfit: anchors[-1].y = end
	var segment := 1
	for y: int in (334 if old_outfit else 381):
		while segment < anchors.size()-1 and y > anchors[segment].x: segment += 1
		var start: Vector2 = anchors[segment-1]
		var finish: Vector2 = anchors[segment]
		var sy := clampf(lerpf(start.y,finish.y,inverse_lerp(start.x,finish.x,y)),top,end)
		var ty := float(y)
		if old_outfit:
			# The collection shader compresses the lower coil. Follow that outline
			# while sampling colour at the uncompressed height to retain detail.
			var below := maxf(y + 11.5 - 192.0, 0.0)
			ty = (y + .5 - below + below / (1.0 + below * .012)) * 320.0 / 334.0 - .5
		image.set_pixel(y, index*3, _encode(_span(target,maxf(ty,0.0))))
		image.set_pixel(y, index*3+1, _encode(_span(source,sy)))
		image.set_pixel(y, index*3+2, _encode(Vector2(sy+.5,0)))


func _initialize() -> void:
	var classic := _outline("classic_poop")
	var modern := _outline("s01")
	var ids: Array = GameCatalog.load_data().P4_COLLECTION_SKIN_IDS
	var image := Image.create(381, (57+ids.size())*3, false, Image.FORMAT_RGBA8)
	for i: int in 57:
		_profile(image, i, "s%02d" % (i+1), classic, true)
	for i: int in ids.size():
		_profile(image, i+57, ids[i], modern, false)
	quit(image.save_png(PATH))
