extends Control
## Deterministic accents for the chest or the water vortex. Their random stream
## is private to the view and cannot affect the session's reward rolls.
const RAIN := preload("res://assets/P4_misc/golden_poop_shower/_display/golden_poop_01.png")
const GTP := preload("res://assets/P4_misc/golden_toilet_paper.png")
const FP := preload("res://motion/power.svg")
const FONT := preload("res://assets/fonts/Nunito_700Bold.ttf")

var level: int
var kind: String
var multiplier := ""
var time: float
var tint: Color
var glow: GradientTexture2D
var decoration: Control
var rnd := RandomNumberGenerator.new()
var midpoint := Vector2(190, 242)


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	glow = GradientTexture2D.new()
	glow.fill = GradientTexture2D.FILL_RADIAL
	glow.width = 192
	glow.height = 192
	glow.fill_from = Vector2(.5, .5)
	glow.fill_to = Vector2(1., .5)
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0, .13, .36, .78, 1])
	g.colors = PackedColorArray(
		[
			Color.WHITE,
			Color(1, 1, 1, .76),
			Color(1, 1, 1, .34),
			Color(1, 1, 1, .046),
			Color.TRANSPARENT
		]
	)
	glow.gradient = g


func light(p: Vector2, s: float, c: Color) -> void:
	draw_texture_rect(glow, Rect2(p - Vector2.ONE * s, Vector2.ONE * s * 2), false, c)


func star(p: Vector2, d: float, a: float, c: Color) -> void:
	if d < .25:
		return
	var v := PackedVector2Array()
	for i: int in 8:
		v.append(p + Vector2.from_angle(a + i * PI * .25) * d * (.235 if i % 2 else 1.))
	light(p, d * 2.4, Color(c, c.a * .45))
	draw_colored_polygon(v, c)


func bubble(p: Vector2, d: float, alpha: float) -> void:
	if d < .3:
		return
	draw_circle(p, d, Color(.11, .79, 1., alpha * .91), true, -1., true)
	draw_circle(
		p + Vector2(.02, .10) * d, d * .8, Color(.04, .31, .89, alpha * .79), true, -1., true
	)
	draw_circle(p - Vector2(.25, .36) * d, d * .29, Color(1., 1., 1., alpha), true, -1., true)
	draw_arc(p, d * .78, .64, 1.98, 12, Color(.6, 1., 1., alpha), maxf(.6, d * .19), true)


func _draw() -> void:
	rnd.seed = 21988
	var t := time
	var water := level == 3
	var delay := 1.34 if water else 1.17
	var burst := t - delay
	var center := midpoint - Vector2(0, 13 if water else 1)
	var k := smoothstep(.05, .4, t)
	_ambient(center, t, k)
	if water:
		_swirl(center, t, k, burst)
	else:
		_unlock(center, t, burst)
	_reveal(center, t, burst, water)


func _ambient(center: Vector2, t: float, k: float) -> void:
	# Consume the same sequence even for clipped sparks. Changing the stream
	# moves every subsequent particle to another trajectory between frames.
	for i: int in 42:
		var theta := i * 2.3999 + t * .20
		var distance := rnd.randf_range(70, 161)
		var pt := center + Vector2(cos(theta), sin(theta) * .868) * distance
		var pulse: float = pow(.5 + .5 * cos(3.2 * t + float(i) * .78), 2.)
		var point_radius := rnd.randf_range(.55, 1.62)
		if pt.y > 363.:
			continue
		if i % 4 == 0:
			star(pt, (3.0 + pulse * 5.4) * k, t * .57, Color(tint, pulse * .8 + .11))
		else:
			draw_circle(pt, point_radius, Color(tint, k * (.22 + .61 * pulse)), true, -1., true)


func _unlock(center: Vector2, t: float, burst: float) -> void:
	var focus := center + Vector2(-19., 35.)
	var charge := smoothstep(.32, .66, t) * (1. - smoothstep(.83, 1.05, t))
	light(focus, 46 * charge, Color("#FFAF42"))
	star(focus, 14. * charge, t * 3., Color("#FFFFDD"))
	var z := smoothstep(.89, 1.21, t) * (1. - .84 * smoothstep(1.21, 1.69, t))
	var p2 := center + Vector2(1., 17.)
	light(p2, 127., Color("#FF9A1E", z))
	light(p2, 85., Color("#FFF159", z * .94))
	for i: int in 15:
		var a: float = -PI / 2 + rnd.randf_range(-1.27, 1.27)
		var q: float = rnd.randf_range(80., 160.) * (.92 + .08 * sin(t * 6. + i))
		var v := Vector2.from_angle(a)
		var side := v.orthogonal()
		var alpha := z * (.22 + .16 * cos(float(i)))
		draw_colored_polygon(
			PackedVector2Array(
				[p2 - side * 2., p2 + side * 2., p2 + v * q + side * 6., p2 + v * (q + 20.)]
			),
			Color("#FFEB7E", alpha)
		)
	if burst > -.21 and burst < 1.1:
		_coin_burst(p2, burst)


func _coin_burst(p2: Vector2, burst: float) -> void:
	for i: int in 20:
		var age := burst + .18 - rnd.randf_range(0, .28)
		var v := Vector2(rnd.randf_range(-224., 224.), -rnd.randf_range(180., 366.))
		var lifespan := rnd.randf_range(.59, .96)
		var off := rnd.randf_range(0., 6.)
		if age < 0 or age > lifespan:
			continue
		var p := p2 + v * age + Vector2(0, 429.) * age * age
		var scale_v := smoothstep(.0, .09, age) * (1. - smoothstep(lifespan - .23, lifespan, age))
		if absf(p.x - midpoint.x) > 174. or p.y > 367.:
			continue
		draw_set_transform(
			p, age * 4. + off, Vector2(scale_v, scale_v * (.15 + .85 * absf(sin(age * 10. + off))))
		)
		draw_circle(Vector2.ZERO, 6.1, Color("#F39714"), true, -1., true)
		draw_circle(Vector2.ZERO, 4.7, Color("#FFE851"), true, -1., true)
		draw_circle(Vector2.ZERO, 3.55, Color("#FBB124"), true, -1., true)
		draw_rect(Rect2(-1.6, -1.6, 3.2, 3.2), Color("#FFFBD0"))
		draw_set_transform(Vector2.ZERO)


func _swirl(center: Vector2, t: float, k: float, burst: float) -> void:
	var sp := 1.6 * t + 1.5 * pow(minf(1.2, t), 2.) + .76 * maxf(t - 1.2, 0.)
	var power := (
		.84
		- .29 * smoothstep(.77, 1.06, t)
		+ .47 * smoothstep(1.06, 1.30, t)
		- .21 * smoothstep(1.30, 1.72, t)
	)
	for j: int in 54:
		var a := j * TAU / 54 + sp
		var radius := 130.0 * rnd.randf_range(.89, 1.21) + sin(t * 3. + j) * 9.
		var location := center + Vector2(cos(a), sin(a) * .94) * radius * power * k
		bubble(location, rnd.randf_range(.9, 5.6) * k, .80)
	for i: int in 29:
		var age := burst + .20 - rnd.randf_range(0, .23)
		var direction := Vector2.from_angle(i * 2.4) * rnd.randf_range(127., 174.)
		var d := rnd.randf_range(2., 11.)
		if age < 0 or age > .98:
			continue
		var p := center + direction * (1. - pow(1. - age, 3.0)) + Vector2(0, 61.) * age * age
		if absf(p.y - center.y) > 132:
			continue
		bubble(p, d * (1. - age * .77), 1. - smoothstep(.55, .95, age))


func _reveal(center: Vector2, t: float, burst: float, water: bool) -> void:
	if burst < -.31:
		return
	var flash := exp(-pow((burst + .025) * 9., 2.))
	light(center, 157., Color(tint, flash * .87))
	light(center, 100., Color(1., 1., 1., flash))
	if burst < -.18:
		return
	var show := smoothstep(-.18, .075, burst)
	var bump := maxf(0., burst - .075)
	var s := show * (1. + .133 * cos(13. * bump) * exp(-5. * bump))
	var reward_pos := (
		center + Vector2(0., (-4. if water else -66.) + sin(t * 3.3) * 3.9 + (1. - show) * 56.)
	)
	light(reward_pos, 99. * s, Color(tint, .63))
	if water:
		_token(FP, reward_pos, Vector2.ONE * 130. * s)
	elif kind == "decor":
		decoration.position = reward_pos - decoration.pivot_offset
		decoration.scale = Vector2.ONE * s
		decoration.visible = s > 0.01
	elif kind == "pp_minutes":
		_medallion(reward_pos, s, "PP")
	elif kind == "idle_boost":
		_medallion(reward_pos, s, multiplier, true)
	elif kind == "golden_shower":
		_token(RAIN, reward_pos, Vector2.ONE * 112. * s)
	elif kind == "combo":
		_token(GTP, reward_pos - Vector2(12., 0.) * s, Vector2(88., 132.) * s)
		_medallion(reward_pos + Vector2(34., 23.) * s, .70 * s, "PP")
	else:
		_token(GTP, reward_pos, Vector2(98, 147) * s)
	for j: int in 5:
		var theta := j * TAU / 5.0 + .29 + burst * .42
		var amp := pow(.5 + .5 * cos(5.3 * burst + float(j) * 2.5), 2.)
		star(
			reward_pos + Vector2.from_angle(theta) * s * (66. if water else 45.),
			s * (3. + 8. * amp),
			t * .46,
			Color(1., 1., .89, .5 + amp * .5)
		)


func _token(texture: Texture2D, at: Vector2, extent: Vector2) -> void:
	draw_texture_rect(texture, Rect2(at - extent * .5, extent), false)


## Raised medallions preserve the PP / multiplier mark at every scale. The
## renderer used by the game does not import SVG text from the small HUD icon.
func _medallion(at: Vector2, factor: float, mark: String, boost: bool = false) -> void:
	if factor < 0.02:
		return
	var metal := Color("#4cffff") if boost else Color("#ffcf42")
	var face := Color("#044a77") if boost else Color("#c04c02")
	var rim := Color("#027e98") if boost else Color("#9f3a00")
	var glow_color := Color("#86ffcd") if boost else Color("#fff9a3")
	var angle := .12 * sin(time * 2.8)
	draw_set_transform(at, angle, Vector2(.95, 1.) * factor)
	draw_circle(Vector2(0, 2), 50., Color("#341831"), true, -1, true)
	draw_circle(Vector2(0, 3), 47., rim, true, -1, true)
	draw_circle(Vector2(0, -2), 45., metal, true, -1, true)
	draw_circle(Vector2(0, -2), 38., rim, true, -1, true)
	draw_circle(Vector2(0, -1), 36., face, true, -1, true)
	draw_arc(Vector2(0, -2), 42., 3.2, 5.1, 18, glow_color, 5., true)
	draw_arc(Vector2(0, -2), 42., .4, 1.3, 18, glow_color, 3., true)
	draw_arc(Vector2(0, -2), 35., .5, 2.5, 18, metal, 2., true)
	for i: int in 24:
		var theta := i * TAU / 24
		var point := Vector2.from_angle(theta) * 42. - Vector2(0, 2)
		draw_circle(point, 1.4, Color(rim, .52), true, -1, true)
	var font_size := 32 if mark.length() <= 2 else 21
	draw_string(FONT, Vector2(-33, 12), mark, HORIZONTAL_ALIGNMENT_CENTER, 66, font_size, rim)
	draw_string(FONT, Vector2(-33, 9), mark, HORIZONTAL_ALIGNMENT_CENTER, 66, font_size, glow_color)
	draw_set_transform(Vector2.ZERO)
