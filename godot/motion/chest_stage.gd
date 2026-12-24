extends Control
## Playback of an already committed inventory receipt. The strip has a private
## random stream and the winning card always comes from the session.
const FONT := preload("res://assets/fonts/Nunito_700Bold.ttf")
const PAPER := preload("res://assets/P4_misc/golden_toilet_paper.png")
const BASE := Vector2(540, 960)
const STOP := 24
const STILL := 5.95
const GOLD := Color("#ffda76")
const INK := Color("#160d2b")
const COLORS := {
	"common": Color("#a6eed9"), "rare": Color("#5bd7ff"),
	"epic": Color("#e593ff"), "legendary": GOLD,
}
const TYPES := {"s": "U_DROP_SKIN", "c": "U_DROP_COSTUME", "a": "U_DROP_ACCESSORY"}

var title: Label
var summary: Label
var footer: Label
var action: Button
var again: Button
var _skip: Label
var _status: Label
var _header: Label
var _room: Texture2D
var _key: Texture2D
var _chest: Texture2D
var _strip: Array[Dictionary] = []
var _prize: Dictionary
var _rank := 1
var _time := 0.0
var _styles: Dictionary = {}
var _shine := GradientTexture2D.new()


func build(tier: String, reward: Dictionary, dismiss: Callable, repeat: Callable) -> void:
	size = BASE
	clip_contents = true
	_rank = ChestInventory.TIERS.find(tier) + 1
	_room = GameCatalog.texture("vault/%s_room.webp" % tier)
	_shine.width = 256
	_shine.height = 256
	_shine.fill = GradientTexture2D.FILL_RADIAL
	_shine.fill_from = Vector2(.5, .5)
	_shine.fill_to = Vector2(1., .5)
	_shine.gradient = Gradient.new()
	_shine.gradient.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0)])
	_prize = _card(reward)
	_header = _label("U_DROP_VAULT", 43, 30, GOLD)
	title = _label("P_" + tier, 161, 43, Color("#fff1c1"))
	_skip = _label("U_REVEAL_SKIP", 823, 23, Color.WHITE)
	summary = _label(_prize.caption, 154, 45, _prize.tint)
	footer = _label(_prize.detail, 615, 29, Color.WHITE)
	_status = _label(_prize.status, 685, 23, Color("#8dfbb9"))
	action = _button("U_DROP_RETURN", dismiss, not repeat.is_valid())
	if repeat.is_valid():
		again = _button("U_DROP_AGAIN", repeat, true)
		action.position.y = 846
		for button: Button in [action, again]:
			var other := action if button == again else again
			button.focus_next = button.get_path_to(other)
			button.focus_previous = button.focus_next


func prepare_motion(tier: String, state: Dictionary, reward: Dictionary) -> void:
	# Two independent tracks keep the teeth and handle aligned to the lock.
	# Only load the current tier and skip both atlases in reduced motion mode.
	_chest = GameCatalog.texture("vault/%s_chest.webp" % tier)
	_key = GameCatalog.texture("vault/%s_key.webp" % tier)
	# Odds for the next chest can differ from this one when the draw just
	# completed a rarity. Reconstruct the eligible pool without editing the save.
	var prior := {"wardrobePurchases": state.get("wardrobePurchases", []).duplicate()}
	if reward.kind == "cosmetic":
		prior.wardrobePurchases.erase(reward.item)
	var rows := ChestDrops.odds(tier, prior)
	var rng := RandomNumberGenerator.new()
	for i: int in STOP + 4:
		if i == STOP:
			_strip.append(_prize)
			continue
		var point := rng.randi_range(0, ChestDrops.TOTAL - 1)
		var row := rows[ChestDrops.index_for_roll(rows, point)].duplicate()
		if row.kind == "cosmetic":
			var choices := ChestDrops.missing(row.rarity, prior)
			row.item = choices[rng.randi_range(0, choices.size() - 1)]
		_strip.append(_card(row))


func _card(row: Dictionary) -> Dictionary:
	var icon: Texture2D
	var tint := GOLD
	var caption := ""
	var detail := ""
	var status := "U_DROP_STORED"
	var short := ""
	match row.kind:
		"gtp":
			icon = PAPER
			short = "%d GTP" % row.gtp
			caption = "+" + short
			detail = tr("U_REVEAL_GTP")
			status = "U_DROP_BALANCE"
			if row.jackpot:
				detail = tr("VAULT_jackpot").to_upper() + "  ·  " + detail
		"boost":
			icon = BoostIcon.texture(row.boost)
			tint = Color("#82f4c1")
			caption = tr("U_DROP_SKIP" if row.boost == "skip" else "P_double_" + row.boost)
			short = "%d × %d min" % [row.count, row.minutes]
			detail = short
			if row.fallback:
				status = "U_DROP_COMPLETE"
		"key":
			for offer: Dictionary in GameCatalog.load_data().CHEST_SHOP_OFFERS:
				if offer.kind == "key" and offer.tier == row.keyTier:
					icon = GameCatalog.texture(offer.asset)
					caption = tr(offer.name)
					break
			if row.keyTier == "silver":
				tint = Color("#a3e4ff")
			short = tr("U_DROP_KEY") + " ×%d" % row.count
			detail = tr("P_" + row.keyTier) + "  ·  ×%d" % row.count
		"cosmetic":
			icon = WardrobeCatalog.texture(row.item)
			caption = tr("W_item_" + row.item)
			short = tr(TYPES[row.item.left(1)])
			tint = COLORS[row.rarity]
			detail = short + "  ·  " + tr("U_DROP_RARITY") % tr("P_rarity_" + row.rarity).to_lower()
			status = "U_DROP_COLLECTION"
	return {"icon": icon, "tint": tint, "caption": caption, "detail": detail,
		"short": short, "status": status, "jackpot": row.jackpot}


func _label(key: String, center_y: float, px: int, tint: Color) -> Label:
	var item := GameStyle.label(self, px, tint, true)
	item.add_theme_font_override("font", FONT)
	item.text = tr(key)
	var width := FONT.get_string_size(item.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	if width > 476.:
		item.add_theme_font_size_override("font_size", floori(px * 476. / width))
	item.add_theme_color_override("font_outline_color", INK)
	item.add_theme_constant_override("outline_size", 7 if px > 30 else 4)
	item.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	item.size = Vector2(520, 80)
	item.position = Vector2(10, center_y - 40.)
	return item


func _button(key: String, callback: Callable, primary: bool) -> Button:
	var btn := GameStyle.button(self, key, callback)
	btn.add_theme_font_override("font", FONT)
	btn.add_theme_font_size_override("font_size", 30 if primary else 25)
	btn.add_theme_color_override("font_outline_color", Color("#145127") if primary else INK)
	btn.add_theme_constant_override("outline_size", 5)
	btn.size = Vector2(452, 84)
	btn.position = Vector2(44, 742)
	btn.focus_mode = FOCUS_ALL
	btn.focus_next = NodePath(".")
	btn.focus_previous = NodePath(".")
	for side: Side in [SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM, SIDE_LEFT]:
		btn.set_focus_neighbor(side, NodePath("."))
	var fill := Color("#48c343") if primary else Color("#382952")
	for mode: String in ["normal", "hover", "pressed", "disabled"]:
		var color := fill.lightened(.1) if mode == "hover" else fill
		var style := GameStyle.box(color.darkened(.17) if mode == "pressed" else color, 20, 0,
			Color("#acfa72") if primary else Color("#836dae"))
		style.set_border_width_all(3)
		style.shadow_color = fill.darkened(.55)
		style.shadow_size = 2
		style.shadow_offset = Vector2(0, 5)
		btn.add_theme_stylebox_override(mode, style)
		var prop := "font_color" if mode == "normal" else "font_" + mode + "_color"
		btn.add_theme_color_override(prop, Color.WHITE)
	return btn


func seek(t: float) -> void:
	_time = t
	var fade := smoothstep(4.98, 5.45, t)
	title.modulate.a = 1. - smoothstep(1.38, 1.78, t)
	_header.text = tr("U_DROP_DRAW" if t >= 1.78 and t < 5.1 else "U_DROP_VAULT")
	_skip.modulate.a = 1. - fade
	summary.modulate.a = fade
	footer.modulate.a = smoothstep(5.18, 5.54, t)
	_status.modulate.a = smoothstep(5.28, 5.65, t)
	action.disabled = t < 5.55
	action.visible = not action.disabled
	action.modulate.a = smoothstep(5.54, 5.83, t)
	if again:
		again.disabled = action.disabled
		again.visible = action.visible
		again.modulate.a = action.modulate.a
	queue_redraw()


func _draw() -> void:
	draw_texture_rect(_room, Rect2(Vector2.ZERO, BASE), false)
	var fade := smoothstep(4.98, 5.45, _time)
	_insignia()
	if fade < 1. and _chest:
		var tint := Color(1, 1, 1, 1. - fade)
		var lid := roundi(24 * clampf((_time - 1.7) / .86, 0., 1.))
		var key := roundi(48 * clampf(_time / 1.8, 0., 1.))
		_frame(_chest, Rect2(66, 100, 408, 402), lid, 5, tint)
		_frame(_key, Rect2(32, 314, 264, 248), key, 7, tint)
		_burst(_time - 2.14, GOLD, Vector2(270, 332))
		_reel()
		_progress(1. - fade)
	if fade > 0.:
		_result(fade)


func _insignia() -> void:
	var edge := 12. + _rank * 18.
	for side: int in [-1, 1]:
		draw_line(Vector2(270. + side * edge, 100), Vector2(270 + side * 133, 100), GOLD, 2., true)
	for i: int in _rank:
		var p := Vector2(270 + (i - (_rank - 1) * .5) * 36., 100)
		var star := PackedVector2Array()
		for j: int in 10:
			star.append(p + Vector2.UP.rotated(j * TAU / 10.) * (15. if j % 2 == 0 else 7.))
		draw_colored_polygon(star, GOLD)


func _frame(sheet: Texture2D, box: Rect2, index: int, columns: int, tint: Color) -> void:
	var cell := Vector2(index % columns, floorf(float(index) / columns))
	draw_texture_rect_region(sheet, box, Rect2(cell * box.size, box.size), tint)


func _icon(entry: Dictionary, center: Vector2, width: float, alpha: float) -> void:
	var image: Texture2D = entry.icon
	var dims := image.get_size()
	dims *= width / maxf(dims.x, dims.y)
	draw_texture_rect(image, Rect2(center - dims * .5, dims), false, Color(1, 1, 1, alpha))


func _glow(center: Vector2, width: float, color: Color) -> void:
	var dims := Vector2.ONE * width
	draw_texture_rect(_shine, Rect2(center - dims * .5, dims), false, color)


func _text(text: String, center: Vector2, px: int, tint: Color) -> void:
	var w := FONT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var start := center + Vector2(-w * .5, px * .34)
	draw_string_outline(FONT, start, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 3, Color(INK, tint.a))
	draw_string(FONT, start, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, tint)


func _progress(alpha: float) -> void:
	var progress := clampf(_time / 5.07, 0., 1.)
	var names := ["U_DROP_LOCK", "U_DROP_DRAW", "U_DROP_PRIZE"]
	for i: int in 3:
		var p := Vector2(96 + 174 * i, 659)
		if i < 2:
			var start := p + Vector2(14, 0)
			var line := Vector2(146, 0)
			draw_line(start, start + line, Color("#514468", alpha), 5.)
			var part := clampf((progress - [.0, .34][i]) / [.34, .66][i], 0., 1.)
			draw_line(start, start + line * part, Color(GOLD, alpha), 5.)
		var active: bool = progress >= [0., .34, .96][i]
		var col := Color(GOLD if active else Color("#746098"), alpha)
		if active:
			_glow(p, 82, Color(GOLD, .38 * alpha))
		draw_colored_polygon(PackedVector2Array([p + Vector2.UP * 16, p + Vector2.RIGHT * 12,
			p + Vector2.DOWN * 16, p + Vector2.LEFT * 12]), col)
		_text(tr(names[i]), p + Vector2(0, 47), 21, Color(GOLD if active else Color("#bcb3d7"), alpha))
	var skip := _style(Color("#786599"), false)
	skip.bg_color = Color("#342449", alpha)
	skip.border_color = Color("#786599", alpha)
	skip.shadow_color = Color(INK, alpha)
	draw_style_box(skip, Rect2(124, 788, 292, 72))


func _style(tint: Color, selected: bool) -> StyleBoxFlat:
	var color := Color("#fff1b1") if selected else tint
	if not _styles.has(color):
		var style := GameStyle.box(Color("#24183e"), 14, 0, color)
		style.set_border_width_all(4 if selected else 2)
		style.shadow_size = 6
		style.shadow_color = Color("#0c071caa")
		_styles[color] = style
	return _styles[color]


func _reel() -> void:
	var show := smoothstep(2.53, 2.81, _time)
	var alpha := show * (1. - smoothstep(5.01, 5.41, _time))
	if alpha <= 0.:
		return
	var run := clampf((_time - 2.67) / 2.15, 0., 1.)
	var pos := STOP - (STOP - 3.) * pow(1. - run, 2.38)
	var y := 297. + (1. - show) * 37.
	for i: int in _strip.size():
		var dx := (i - pos) * 115.
		if absf(dx) > 335.:
			continue
		var selected := absf(dx) < 57.5
		var row := _strip[i]
		var tint: Color = row.tint
		var center := Vector2(270. + dx, y)
		var dims := Vector2(100, 130) * (1. + .13 * maxf(0., 1. - absf(dx) / 125.))
		if selected:
			_glow(center, 228, Color(tint, alpha * .9))
		var style := _style(tint, selected)
		style.bg_color = Color("#24183e", .97 * alpha)
		style.border_color = Color(GOLD if selected else tint, alpha)
		style.shadow_color = Color(INK, alpha * .75)
		draw_style_box(style, Rect2(center - dims * .5, dims))
		_icon(row, center - Vector2(0, 12), dims.x * .73, alpha)
		_text(row.short, center + Vector2(0, 41), 16, Color(Color.WHITE, alpha))
	for side: int in [-1, 1]:
		var origin := Vector2(270, y + side * 97)
		var points := PackedVector2Array([origin + Vector2(-17, 0), origin + Vector2(17, 0),
			origin + Vector2(0, -side * 27)])
		draw_colored_polygon(points, Color(GOLD, alpha))
		points.append(points[0])
		draw_polyline(points, Color(INK, alpha), 3., true)


func _burst(age: float, tint: Color, origin: Vector2) -> void:
	if age <= 0. or age >= 1.:
		return
	for i: int in 36:
		var dir := Vector2.from_angle(i * 2.4)
		var p := origin + dir * (55 + i * 4) * (1. - pow(1. - age, 3.))
		p.y += 120. * age * age - 80. * age
		var color := Color(Color.WHITE if i % 3 == 0 else tint, sin(age * PI))
		var radius := 2. + i % 4
		draw_line(p - Vector2.UP * radius, p + Vector2.UP * radius, color, 3., true)
		draw_line(p - Vector2.LEFT * radius, p + Vector2.LEFT * radius, color, 3., true)


func _result(fade: float) -> void:
	var center := Vector2(270, 348)
	var tint: Color = _prize.tint
	_glow(center, 535., Color(tint, fade * .93))
	var x := clampf((_time - 5.05) / .6, 0., 1.) - 1.
	var pop := 1. + 2.42 * x * x * x + 1.42 * x * x
	if _prize.jackpot:
		for i: int in 12:
			var dir := Vector2.from_angle(i * TAU / 12. + _time * .45)
			_icon(_prize, center + dir * Vector2(207, 151), 44. * pop, fade)
	_icon(_prize, center, 232. * pop, fade)
	_burst(_time - 5.05, tint, center)
	for i: int in 10:
		var dir := Vector2.from_angle(i * TAU / 10. + _time * .27)
		var p := center + dir * Vector2(171, 130)
		var col := Color(Color.WHITE, fade * (.7 + .3 * cos(_time * 6. + i)))
		draw_line(p - Vector2.UP * 8, p + Vector2.UP * 8, col, 3., true)
		draw_line(p - Vector2.LEFT * 5, p + Vector2.LEFT * 5, col, 3., true)
