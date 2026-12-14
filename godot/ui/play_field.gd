class_name PlayField
extends Control
## Layers mirror the P4 authored character. Input is on the stage behind catchable targets.
var game: GameSession
const Portrait := preload("res://ui/skin_portrait.gd")
const Palace := preload("res://ui/palace.gd")
var frame := ColorRect.new()
var trim := ShaderMaterial.new()
var is_desktop := false
var scene: TextureRect
var palace: Palace
var fade: Tween
var portrait := Portrait.new()
var character: Control
var body: TextureRect
var face: TextureRect
var location: Label
var speed: Label
const EventReadout := preload("res://ui/event_readout.gd")
const BURST_MS := 150
var event_label := EventReadout.new()
var current_location := ""
var location_key := ""
var current_expression := 0
var squish: Tween
var floaters: Array[Label] = []
var tweens: Array[Tween] = []
var burst_at: Array[int] = [-BURST_MS, -BURST_MS]
var burst_pp: Array[Big] = [Big.new(), Big.new()]
var expressions: Array[Texture2D] = []
var targets: Array[TextureButton] = []
var catch_ids: Array[String] = []
var movement: Array[Tween] = []
var destinations: Array[Vector2] = []
var target_layout := Vector2.ZERO
var pointer: int = 0
var tip: Label

func setup(session: GameSession) -> void:
	game = session
	clip_contents = true
	mouse_default_cursor_shape = CURSOR_POINTING_HAND
	GameStyle.expand(self)
	_new_room()
	character = Control.new()
	character.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(character)
	character.add_child(portrait)
	body = portrait.body
	face = portrait.face
	for i: int in range(1,7):
		expressions.append(GameCatalog.texture("P4_expressions/expr_0%d.png" % i))
	var shade := Gradient.new()
	shade.offsets = PackedFloat32Array([0.0,0.22,0.75,1.0])
	shade.colors = PackedColorArray([Color("#02121ce6"),Color("#02121c00"),Color("#02121c00"),Color("#02121cc0")])
	var veil := GradientTexture2D.new()
	veil.gradient = shade
	veil.fill_to = Vector2.DOWN
	var cover := GameStyle.picture(self)
	cover.texture = veil
	cover.stretch_mode = TextureRect.STRETCH_SCALE
	GameStyle.full(cover)
	location = GameStyle.label(self,18)
	speed = GameStyle.label(self,16,GameStyle.HONEY)
	speed.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	add_child(event_label)
	tip = GameStyle.label(self,16,GameStyle.INK,true)
	for label: Label in [location, speed, event_label, tip]:
		label.clip_text = true
		label.add_theme_constant_override("outline_size",5)
		label.add_theme_color_override("font_outline_color",Color("#071319cc"))
	for i: int in 3:
		var target := TextureButton.new()
		target.ignore_texture_size = true
		target.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
		target.mouse_default_cursor_shape = CURSOR_POINTING_HAND
		target.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
		target.hide()
		target.pressed.connect(_catch.bind(i))
		add_child(target)
		targets.append(target)
		catch_ids.append("")
		movement.append(null)
		destinations.append(Vector2.ZERO)
	for i: int in 2:
		var item := GameStyle.label(self,25,GameStyle.INK if i == 0 else GameStyle.HONEY,true)
		item.add_theme_constant_override("outline_size",5)
		item.add_theme_color_override("font_outline_color",GameStyle.DARK)
		item.hide()
		floaters.append(item)
		tweens.append(null)
	frame.mouse_filter = MOUSE_FILTER_IGNORE
	trim.shader = preload("res://ui/field_frame.gdshader")
	trim.set_shader_parameter("surround",RenderingServer.get_default_clear_color())
	frame.material = trim
	add_child(frame)
	GameStyle.full(frame)
	resized.connect(_layout)
	game.tapped.connect(_bounce)
	_layout()
	refresh()

func desktop(enabled: bool) -> void:
	is_desktop = enabled
	frame.visible = enabled
	location.add_theme_stylebox_override("normal",GameStyle.box(Color("#071825ba"),12,7) if enabled else StyleBoxEmpty.new())
	speed.add_theme_stylebox_override("normal",GameStyle.box(Color("#071825dd"),12,7) if enabled else StyleBoxEmpty.new())
	_layout()

func _layout() -> void:
	trim.set_shader_parameter("extent",size)
	var diameter := minf(size.x*0.68, size.y*0.63)
	var base := Vector2.ONE*diameter
	character.size = base
	character.position = (size-base)*0.5
	character.pivot_offset = base*0.5
	portrait.size = base
	_place_status()
	event_label.position = Vector2(4,44)
	event_label.size = Vector2(maxf(0,size.x-8),40)
	tip.position = Vector2(6,size.y-44)
	tip.size = Vector2(maxf(0,size.x-12),28)
	_fit_text(tip, 16)
	_fit_text(location, 18)
	_fit_text(event_label, 17)
	for item: Label in floaters:
		item.hide()
	if game and game.save.activeEvent:
		_show_event(game.save.activeEvent)

func _place_status() -> void:
	location.position = Vector2(14,11)
	var room := maxf(0,size.x-137)
	var title := location.get_theme_font("font").get_string_size(location.text,HORIZONTAL_ALIGNMENT_LEFT,-1,18).x
	location.size = Vector2(minf(title+23,room) if is_desktop else room,38 if is_desktop else 32)
	speed.position = Vector2(size.x-118,11)
	speed.size = Vector2(104,38 if is_desktop else 32)
	location.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if is_desktop else HORIZONTAL_ALIGNMENT_LEFT
	speed.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if is_desktop else HORIZONTAL_ALIGNMENT_RIGHT
	speed.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	location.vertical_alignment = VERTICAL_ALIGNMENT_CENTER

func _fit_text(label: Label, normal_size: int) -> void:
	if label.text.is_empty() or label.size.x < 1:
		return
	var font := label.get_theme_font("font")
	var px := normal_size
	while px > 12 and font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > label.size.x - 4.0:
		px -= 1
	if label.get_theme_font_size("font_size") != px:
		label.add_theme_font_size_override("font_size",px)

func _gui_input(event: InputEvent) -> void:
	# Each finger produces a touch. The first can also generate a synthetic mouse click.
	if event is InputEventScreenTouch:
		if not event.pressed or event.canceled: return
	elif event is InputEventMouseButton:
		if event.device == InputEvent.DEVICE_ID_EMULATION or not event.pressed or event.button_index != MOUSE_BUTTON_LEFT: return
	else:
		return
	accept_event()
	game.tap()

func _bounce(result: Dictionary) -> void:
	if game.save.settings.reducedMotion: return
	if squish: squish.kill()
	# Preserve the rhythm at high CPS without snapping the entire aura up and down.
	var pressure := smoothstep(2.0,9.0,float(game.economy.instant_cps))
	var travel := lerpf(.075,.019,pressure)
	character.scale = Vector2(1.0+travel*.78,1.0-travel)
	squish = create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	squish.tween_property(character,"scale",Vector2.ONE,lerpf(.21,.105,pressure))
	_show_gain(result.gained, result.crit)

func _show_gain(gain: Big, critical: bool) -> void:
	# Aggregate the display only. Critical and normal hits own distinct lanes.
	var lane := int(critical)
	var item := floaters[lane]
	var clock := Time.get_ticks_msec()
	var fresh := not item.visible or clock - burst_at[lane] >= BURST_MS
	if fresh:
		burst_at[lane] = clock
		burst_pp[lane] = gain
		pointer += 1
	else:
		burst_pp[lane] = burst_pp[lane].add(gain)
	item.text = "+" + burst_pp[lane].fmt() + ("!" if critical else "")
	var catching: bool = game.save.activeEvent != null and game.save.activeEvent.type in ["golden_rain","golden_poop"]
	var width := size.x - 2.0 * _track_margin() if catching else size.x * 0.5
	var max_width := width - 8.0
	var top := 83.0 if game.save.activeEvent else 44.0
	var bottom := character.position.y + character.size.y * 0.25 - 6.0
	var baseline := size.y * 0.30
	# Targets occupy the sides, so place the two totals above and below
	# the face instead of squeezing both amounts into a single narrow line.
	if catching and critical:
		bottom = tip.position.y - 3.0
		top = character.position.y + character.size.y * 0.79
		baseline = bottom
	var px := clampi(floori((bottom - top) / 1.5), 14, 25)
	var measured := item.get_theme_font("font").get_string_size(item.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px)
	if measured.x > max_width:
		px = maxi(10, floori(px * max_width / measured.x))
	item.add_theme_font_size_override("font_size",px)
	item.show()
	item.reset_size()
	item.scale = Vector2.ONE * minf(1.0, maxf(1.0, max_width) / maxf(1.0, item.size.x))
	var center := size.x * (0.5 if catching else 0.25 + 0.50 * lane)
	item.position.x = center - item.size.x * item.scale.x * 0.5
	if not fresh:
		return
	if tweens[lane]: tweens[lane].kill()
	item.modulate.a = 1.0
	item.position.y = maxf(top, minf(baseline, bottom - item.size.y))
	var tween := create_tween().set_parallel()
	tween.tween_property(item,"position:y",maxf(top,item.position.y-44.0),0.65)
	tween.tween_property(item,"modulate:a",0.0,0.38).set_delay(0.27)
	tween.chain().tween_callback(item.hide)
	tweens[lane] = tween

func _catch(index: int) -> void:
	if not catch_ids[index].is_empty():
		game.act("catch",catch_ids[index])

func _new_room() -> void:
	scene = GameStyle.picture(self)
	scene.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	GameStyle.full(scene)
	palace = Palace.new()
	scene.add_child(palace)
	GameStyle.full(palace)

func _room(world: String, reduced: bool) -> void:
	if fade and fade.is_valid():
		fade.custom_step(1.0)
	if scene.texture and not reduced:
		var previous := scene
		_new_room()
		move_child(scene,previous.get_index()+1)
		scene.modulate.a = 0.
		fade = create_tween().set_trans(Tween.TRANS_SINE)
		fade.tween_property(scene,"modulate:a",1.,.34)
		fade.tween_callback(previous.queue_free)
	scene.texture = GameCatalog.texture(game.catalog.BACKDROPS[world])
	palace.dress(scene,world)

func refresh() -> void:
	var save := game.save
	if save.settings.reducedMotion:
		if fade and fade.is_valid(): fade.custom_step(1.0)
		if squish and squish.is_valid(): squish.custom_step(1.0)
	if current_location != save.currentWorldId:
		current_location = save.currentWorldId
		_room(current_location,save.settings.reducedMotion)
		for world: Dictionary in game.catalog.WORLDS:
			if world.id == current_location:
				location_key = world.name
				break
	var title := tr(location_key)
	if title != location.text:
		location.text = title
		_place_status()
		_fit_text(location, 18)
	if portrait.current_id != save.equippedSkinId:
		portrait.dress(save.equippedSkinId)
	var cps := game.economy.instant_cps
	var level: int = 1 if cps < 2 else 2 if cps < 6 else 3 if cps < 10 else 4 if cps < 13 else 5 if cps <= 16 else 6
	var band: String = game.economy.tap_state
	level = maxi(level, {"active":2,"fast":3,"frenzy":4,"overdrive":6}.get(band,1))
	if band == "idle": level = 1
	if current_expression != level:
		current_expression = level
		face.texture = expressions[level-1]
	portrait.animate(level,save.settings.reducedMotion)
	speed.text = "CPS " + Big.of(game.economy.rolling_cps).fmt(1)
	var info := tr("U_TAP") % game.production.tapPower.fmt()
	if game.economy.combo >= 2.0:
		info += " · " + tr("U_COMBO") % int(game.economy.combo)
	if game.economy.frenzy_until > game.now:
		info += " · " + tr("U_FRENZY")
	if info != tip.text:
		tip.text = info
		_fit_text(tip, 16)
	_show_event(save.activeEvent if save.activeEvent else {})

func event_result(id: String, success: bool, gtp: int, pp: Big) -> String:
	return event_label.result(id, game.progress.events.last_result, success, gtp, pp)

func _track_margin() -> float:
	return minf(size.x * 0.32, character.position.x + character.size.x * 0.09)

func _target_rect(i: int, point: Dictionary, rain: bool) -> Rect2:
	# One full-height track on the right, two half-height tracks on the left.
	# Map the same simulated fall into each track without altering its lifetime.
	var right: bool = i == 1 if rain else point.originX >= 50.0
	var top := 72.0
	var height := maxf(0.0, tip.position.y - top)
	if rain and not right:
		height = maxf(0.0, (height - 6.0) * 0.5)
		if i == 2: top += height + 6.0
	var margin := _track_margin()
	var diameter := minf(minf(margin - 6.0, height), game.catalog.GOLDEN_SHOWER.targetSizePx)
	diameter = maxf(0, diameter)
	var x := 3.0 + maxf(0, margin - diameter - 6.0) * clampf(point.x * 0.01, 0, 1)
	var travel := maxf(1.0, game.catalog.GOLDEN_SHOWER.despawnY - point.originY)
	var descent := clampf((point.y - point.originY) / travel, 0, 1)
	var y := top + descent * (height - diameter)
	return Rect2(size.x - x - diameter if right else x, y, diameter, diameter)

func _show_event(run: Dictionary) -> void:
	var previous := event_label.text
	if previous.is_empty() and run.is_empty(): return
	event_label.update_event(run, game.now, game.economy.rolling_cps)
	if previous != event_label.text:
		_fit_text(event_label, 17)
		if previous.is_empty():
			for item: Label in floaters:
				item.hide()
	var live: Array = run.get("targets", [])
	# Keep survivors in their assigned slots even when the first target is
	# caught and the simulation compacts the array.
	for i: int in targets.size():
		var found := false
		for point: Dictionary in live:
			if point.id == catch_ids[i]:
				found = true
				break
		if not found:
			targets[i].hide()
			catch_ids[i] = ""
	for point: Dictionary in live:
		var i := catch_ids.find(point.id)
		var fresh := i < 0
		if fresh: i = catch_ids.find("")
		if i < 0: break
		var target := targets[i]
		if fresh:
			catch_ids[i] = point.id
			var frame := clampi(point.get("frame",1),1,6)
			target.texture_normal = GameCatalog.texture("P4_misc/golden_poop_shower/_display/golden_poop_0%d.png" % frame)
			target.show()
		var rect := _target_rect(i,point,run.type == "golden_rain")
		target.size = rect.size
		var snap: bool = fresh or game.save.settings.reducedMotion or target_layout != size
		if not snap and destinations[i] == rect.position: continue
		destinations[i] = rect.position
		if movement[i]: movement[i].kill()
		if snap:
			target.position = rect.position
		else:
			movement[i] = create_tween()
			movement[i].tween_property(target,"position",rect.position,0.10)
	target_layout = size
