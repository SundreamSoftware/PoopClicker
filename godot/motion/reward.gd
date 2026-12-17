extends Control
## A single presentation of an already granted reward. Neither completing nor
## skipping the animation ever mutates the wallet, the inventory or the clock.
signal finished
signal skipped

const Trunk := preload("res://motion/trunk.gd")
const Decor := preload("res://ui/room_decor.gd")
const Sparks := preload("res://motion/sparks.gd")
const Motif := preload("res://ui/decor/motif.gd")
# Arms, spiral curvature, spin rate and contour depth.
const CURRENTS := {
	"sunrise": Vector4(8., 1.12, .81, .10),
	"midnight": Vector4(3., 2.45, .70, .14),
	"aurora": Vector4(4., 2.13, 1.08, .125),
	"sunset": Vector4(6., 1.81, .90, .10),
	"starlight": Vector4(5., 1.12, .95, .19),
	"blossom": Vector4(7., .72, .66, .16),
}
const WHIRL := preload("res://motion/whirl.gdshader")
const AURA := preload("res://motion/aura.gdshader")
const FONT := preload("res://assets/fonts/Nunito_700Bold.ttf")
const BASE := Vector2(380, 528)
const TIERS := ["regular", "silver", "golden", "flush"]
const FLUSH_RESULT_AT := 1.35
const STILL := 2.15
const END := 3.45

var card := Control.new()
var trunk: Trunk
var effects := Sparks.new()
var rays := ShaderMaterial.new()
var water := ShaderMaterial.new()
var _crown: Control
var viewport: SubViewport
var time := 0.0
var level: int
var summary: Label
var action: Button
var footer: Label
var title: Label
var hot: Color
var wash: Color
var _veil := ColorRect.new()
var _skip_hint: Label
var _exit_started := false
var _value: Big
var _unit := ""
var _fit := 1.0


func setup(tier: String, reward: Dictionary, reduce_motion: bool) -> void:
	level = TIERS.find(tier)
	assert(level >= 0)
	hot = Color(["#FFD078", "#A2E3FF", "#FFD365", "#70F0DC"][level])
	wash = Color(["#b9713c", "#4082bb", "#ce7326", "#137EC5"][level])
	var current: String = reward.get("theme", "") if tier == "flush" else ""
	if CURRENTS.has(current):
		var palette: Array = Motif.THEMES[current]
		wash = palette[0]
		hot = (palette[1] as Color).lightened(.31)
	GameStyle.full(self)
	_build_background()
	if tier == "flush":
		_build_whirl(current, reward.get("crown", false))
	else:
		_build_trunk(tier)
	effects.level = level
	effects.tint = hot
	effects.kind = reward.get("kind", "flush")
	card.add_child(effects)
	effects.size = BASE
	_build_header(tier)
	summary = _label("", 365, 35, hot)
	footer = _label("", 417, 15, Color("#c6ddea"))
	_skip_hint = _label("U_REVEAL_SKIP", 465, 15, Color("#b6cddd"))
	_build_button(reward.get("goldenShower", false))
	_set_prize(reward)
	_layout()
	resized.connect(_layout)
	seek(STILL if reduce_motion else 0.0)
	if reduce_motion:
		_stop()


func _label(key: String, y: float, font_size: int, tint: Color) -> Label:
	var item := GameStyle.label(card, font_size, tint, true)
	item.add_theme_font_override("font", FONT)
	item.size = Vector2(BASE.x, font_size * 1.52)
	item.position.y = y
	item.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	item.pivot_offset = item.size * 0.5
	item.clip_text = true
	item.text = key
	return item


func _layout() -> void:
	card.size = BASE
	card.pivot_offset = BASE * 0.5
	card.position = (size - BASE) * 0.5
	_fit = clampf(minf((size.x - 24.) / BASE.x, (size.y - 24.) / BASE.y), 0.1, 1.25)
	card.scale = Vector2.ONE * _fit
	if viewport:
		var pixels := get_screen_transform().get_scale().x * 339. * _fit
		var dimension := clampi(ceili(pixels), 360, 480 if OS.has_feature("mobile") else 640)
		if viewport.size != Vector2i.ONE * dimension:
			viewport.size = Vector2i.ONE * dimension
			if not is_processing():
				viewport.render_target_update_mode = SubViewport.UPDATE_ONCE


func _build_background() -> void:
	add_child(_veil)
	_veil.color = Color("#020914c2")
	GameStyle.full(_veil)
	add_child(card)
	var panel := Panel.new()
	var bg := GameStyle.box(Color("#0c1e32"), 28, 0, Color(hot, .69))
	bg.shadow_color = Color("#000711c0")
	bg.shadow_size = 22
	bg.shadow_offset = Vector2(0, 9)
	panel.add_theme_stylebox_override("panel", bg)
	card.add_child(panel)
	panel.size = BASE
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0., .36, .71, 1.])
	grad.colors = PackedColorArray(
		[wash.darkened(.29), wash.darkened(.57), Color("#102539"), Color("#0c1e32")]
	)
	var tx := GradientTexture2D.new()
	tx.gradient = grad
	tx.width = 256
	tx.height = 256
	tx.fill = GradientTexture2D.FILL_RADIAL
	tx.fill_from = Vector2(.5, .485)
	tx.fill_to = Vector2(1., .485)
	var field := GameStyle.picture(card)
	field.stretch_mode = TextureRect.STRETCH_SCALE
	field.texture = tx
	field.position = Vector2(2., 39.)
	field.size = BASE - Vector2(4., 105.)
	var fan := ColorRect.new()
	fan.material = rays
	rays.shader = AURA
	rays.set_shader_parameter("tint", Vector3(wash.r, wash.g, wash.b))
	fan.position = Vector2(3, 62)
	fan.size = Vector2(374, 342)
	card.add_child(fan)


func _build_trunk(tier: String) -> void:
	viewport = SubViewport.new()
	viewport.transparent_bg = true
	viewport.own_world_3d = true
	viewport.msaa_3d = Viewport.MSAA_2X if OS.has_feature("mobile") else Viewport.MSAA_4X
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	card.add_child(viewport)
	var eye := Camera3D.new()
	eye.fov = 31.
	viewport.add_child(eye)
	eye.position = Vector3(0, 3.8, 9.0)
	eye.look_at(Vector3(0, .1, 0))
	trunk = Trunk.new()
	viewport.add_child(trunk)
	trunk.build(tier)
	var shadow := GameStyle.picture(card)
	var sh := GradientTexture2D.new()
	sh.fill = GradientTexture2D.FILL_RADIAL
	sh.fill_from = Vector2(.5, .5)
	sh.fill_to = Vector2(1., .5)
	sh.gradient = Gradient.new()
	sh.gradient.colors = PackedColorArray([Color("#030b1bcc"), Color("#030b1b00")])
	shadow.stretch_mode = TextureRect.STRETCH_SCALE
	shadow.texture = sh
	shadow.size = Vector2(298, 40)
	shadow.position = Vector2(41, 333)
	var tex := GameStyle.picture(card)
	tex.texture = viewport.get_texture()
	tex.size = Vector2(339, 339)
	tex.position = Vector2(20.5, 65)


func _build_whirl(current: String, crowned: bool) -> void:
	water.shader = WHIRL
	if CURRENTS.has(current):
		var palette: Array = Motif.THEMES[current]
		water.set_shader_parameter("tinted", true)
		water.set_shader_parameter("depth", palette[0])
		water.set_shader_parameter("foam", palette[1])
		water.set_shader_parameter("current", CURRENTS[current])
	water.set_shader_parameter("crowned", crowned)
	var swirl := ColorRect.new()
	swirl.size = Vector2(345., 345.)
	swirl.position = Vector2(17.5, 56)
	swirl.material = water
	card.add_child(swirl)
	if crowned:
		_crown = Decor.preview("omni_throne", 65)
		_crown.position = Vector2(157.5, 96)
		card.add_child(_crown)


func _build_header(tier: String) -> void:
	for side: float in [-1., 1.]:
		var bar := ColorRect.new()
		bar.size = Vector2(54, 1)
		bar.position = Vector2(163. + side * 72., 31.)
		bar.color = Color(hot, .55)
		card.add_child(bar)
	var rank := mini(level + 1, 3)
	for i: int in rank:
		var dot := ColorRect.new()
		dot.size = Vector2.ONE * (9. if i * 2 == rank - 1 else 6.)
		dot.pivot_offset = dot.size * .5
		dot.position = Vector2(190. + (i - (rank - 1) * .5) * 17., 31.5) - dot.size * .5
		dot.rotation = PI * .25
		dot.color = hot
		card.add_child(dot)
	title = _label("U_REVEAL_FLUSH" if level == 3 else "P_" + tier, 43., 27, Color("#fff6e3"))


func _build_button(rain: bool) -> void:
	var caption: String = "U_REVEAL_NEXT"
	if rain:
		var seconds := ceili(GameCatalog.load_data().GOLDEN_SHOWER.durationMs / 1000.0)
		caption = tr("U_REVEAL_START") % seconds
	action = GameStyle.button(card, caption, skip_or_finish)
	action.size = Vector2(278, 54)
	action.position = Vector2(51, 451)
	action.add_theme_font_override("font", FONT)
	action.add_theme_font_size_override("font_size", 18)
	action.focus_mode = FOCUS_ALL
	action.focus_next = NodePath(".")
	action.focus_previous = NodePath(".")
	for side: Side in [SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM, SIDE_LEFT]:
		action.set_focus_neighbor(side, NodePath("."))
	for state: String in ["normal", "hover", "pressed", "disabled", "focus"]:
		var c := hot.lightened(.14) if state == "hover" else hot
		var style := GameStyle.box(c.darkened(.11) if state == "pressed" else c, 15)
		style.shadow_color = Color(hot.darkened(.57), .88)
		style.shadow_size = 1
		style.shadow_offset = Vector2(0, 3)
		if state == "focus":
			style = GameStyle.box(Color.TRANSPARENT, 15, 0, Color.WHITE)
			style.set_border_width_all(2)
		action.add_theme_stylebox_override(state, style)
		action.add_theme_color_override(
			"font_color" if state == "normal" else "font_" + state + "_color", Color("#0b2334")
		)


func _set_prize(reward: Dictionary) -> void:
	if level == 3:
		_value = Big.of(reward.fp)
		_unit = "FP"
		footer.text = "U_MULT_flush"
	elif reward.get("kind") == "decor":
		summary.text = tr("VAULT_" + reward.item)
		footer.text = tr("VAULT_home" if reward.get("home", false) else "VAULT_deployed")
		effects.decoration = Decor.preview(reward.item, 116)
		effects.add_child(effects.decoration)
		effects.decoration.pivot_offset = Vector2(58, 58)
		effects.decoration.hide()
	elif reward.get("banked", false):
		var minutes := int(reward.ppMinutes) + int(reward.idleBoostMinutes)
		summary.text = tr("VAULT_saved") % minutes
		if reward.gtp > 0:
			footer.text = "+%d GTP · " % reward.gtp + tr("VAULT_bank")
		else:
			footer.text = tr("VAULT_boost") % minutes if reward.idleBoostMinutes > 0 else tr("VAULT_bank")
	elif reward.goldenShower:
		summary.text = tr("Golden Poop Shower")
		footer.text = "U_REVEAL_RAIN_HINT"
	elif reward.idleBoostMinutes > 0:
		effects.multiplier = "×" + Big.of(reward.idleMultiplier).fmt()
		summary.text = effects.multiplier + " PP/s"
		footer.text = tr("U_REVEAL_BOOST") % reward.idleBoostMinutes
	else:
		if reward.gtp > 0:
			_value = Big.of(reward.gtp)
			_unit = "GTP"
			footer.text = "U_REVEAL_GTP"
		if reward.ppMinutes > 0:
			var pp := Big.of(reward.pp)
			var minutes := tr("U_REVEAL_ZERO" if pp.m == 0. else "U_MIN") % reward.ppMinutes
			if reward.gtp > 0:
				footer.text = "+%s PP · %s" % [pp.fmt(), minutes]
			else:
				_value = pp
				_unit = "PP"
				footer.text = minutes
	if _value:
		summary.text = _counter(1.)
	_fit_line(summary, 35)
	_fit_line(footer, 15)


func _fit_line(label: Label, px: int) -> void:
	# Leave space for the bounce at the end of the count.
	var width := FONT.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	if width > 316:
		label.add_theme_font_size_override("font_size", floori(px * 316. / width))


func _counter(progress: float) -> String:
	var quantity := _value if progress >= 1. else _value.mul(progress)
	if _unit != "PP" and quantity.e < 3 and progress < 1.:
		quantity = Big.of(roundi(quantity.num()))
	return "+%s %s" % [quantity.fmt(), _unit]


func flush_in_progress() -> bool:
	return is_visible_in_tree() and level == 3 and not _exit_started and time < FLUSH_RESULT_AT


func result_shown() -> bool:
	return not action.disabled


func skip_or_finish() -> void:
	if _exit_started:
		return
	if not result_shown():
		seek(STILL)
		_stop()
		skipped.emit()
	else:
		_exit_started = true
		finished.emit()


func _input(e: InputEvent) -> void:
	if _exit_started or result_shown() or not is_visible_in_tree():
		return
	if (
		(e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and e.pressed)
		or (e is InputEventScreenTouch and e.pressed)
	):
		get_viewport().set_input_as_handled()
		# Godot sends an emulated mouse press before its corresponding touch.
		# Reveal on the physical press so the same gesture cannot dismiss it.
		if e.device != InputEvent.DEVICE_ID_EMULATION:
			skip_or_finish()


func _process(delta: float) -> void:
	if _exit_started:
		return
	seek(time + delta)
	if time >= END:
		_stop()


func _stop() -> void:
	set_process(false)
	if viewport:
		viewport.render_target_update_mode = SubViewport.UPDATE_ONCE


func seek(t: float) -> void:
	time = t
	var intro := smoothstep(.0, .225, t)
	_veil.modulate.a = intro
	card.modulate.a = intro
	card.scale = Vector2.ONE * _fit * (.9 + .10 * intro + .016 * exp(-pow((t - .233) * 18., 2.)))
	if trunk:
		trunk.update_motion(t)
	else:
		if _crown:
			var settle := smoothstep(1.31, 1.82, t)
			_crown.position.y = 95. + 24. * settle
			_crown.modulate.a = settle
		water.set_shader_parameter("time", t)
		water.set_shader_parameter("strength", smoothstep(.06, .32, t))
		water.set_shader_parameter(
			"spread",
			(
				(
					smoothstep(-.02, .52, t)
					* (
						.91
						- .32 * smoothstep(.72, 1.06, t)
						+ .50 * smoothstep(1.06, 1.32, t)
						- .23 * smoothstep(1.32, 1.83, t)
					)
				)
				+ .015
			)
		)
	rays.set_shader_parameter("time", t)
	rays.set_shader_parameter(
		"energy", .62 + .77 * smoothstep(.65, 1.18, t) - .57 * smoothstep(1.18, 1.9, t)
	)
	effects.time = t
	effects.queue_redraw()
	var start := FLUSH_RESULT_AT if level == 3 else 1.18
	var blend := smoothstep(start, start + .285, t)
	if _value:
		summary.text = _counter(blend)
	summary.modulate.a = smoothstep(start, start + .135, t)
	summary.scale = (
		Vector2.ONE * (.64 + .36 * blend + .12 * exp(-pow((t - start - .271) * 13., 2.)))
	)
	footer.modulate.a = smoothstep(start + .11, start + .34, t)
	_skip_hint.modulate.a = 1. - smoothstep(start, start + .22, t)
	action.modulate.a = smoothstep(start + .26, start + .48, t)
	action.disabled = t < start + .35
	action.position.y = 451. + (1. - action.modulate.a) * 8.
