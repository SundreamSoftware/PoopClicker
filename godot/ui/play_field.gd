class_name PlayField
extends Control
## Layers mirror the P4 authored character. Input is on the stage behind catchable targets.
var game: GameSession
# The first room uses complete paintings. Its ID stays stable in saves and menus.
const HOME := "home_bathroom"
const HOME_PAINTINGS := {
	2: "res://assets/P4_environments/L1_clean.png",
	3: "res://assets/P4_environments/L1_emerald.png",
}
const Portrait := preload("res://ui/skin_portrait.gd")
const Palace := preload("res://ui/palace.gd")
const Decor := preload("res://ui/room_decor.gd")
var decor: Decor
var regalia := Decor.preview("cloud_restroom",0)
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
var _seat := 0
var _painting_stage := 0
var location_key := ""
var current_expression := 0
var _last_press := 0
var _hold_ms := 0
var squish: Tween
var floaters: Array[Label] = []
var tweens: Array[Tween] = []
var burst_at: Array[int] = [-BURST_MS, -BURST_MS]
var burst_pp: Array[Big] = [Big.new(), Big.new()]
var expressions: Array[Texture2D] = []
var targets: Array[TextureButton] = []
var catch_ids: Array[String] = []
# Existing gold sprites have different transparent margins. Trim for
# singles, so the art and its input area cross the bottom edge together.
const GOLD_BOUNDS := [
	Rect2(30,4,69,75), Rect2(30,4,68,76), Rect2(30,4,69,73),
	Rect2(29,2,71,80), Rect2(27,3,76,78), Rect2(12,7,103,110),
]
var _gold_clock := -1
var _gold_offset_ms := 0.0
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
	portrait.stage.add_child(regalia)
	regalia.size = Vector2.ONE*277
	regalia.position = Vector2(117,283)
	regalia.hide()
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
	# Interpolate after the game clock. Drawing before a tick repeats that
	# simulation sample for a frame, which is especially visible at 30 FPS.
	process_priority = 1
	set_process(false)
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
	game.tapped.connect(_decorate_tap)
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
	if _seat == EraArt.CHARON: scene.texture = EraArt.texture(_seat, size)
	_place_character()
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

func _place_character() -> void:
	if _seat > 0:
		var span := minf(size.x * .64, size.y * .57)
		var anchor := EraArt.seat(_seat, size)
		character.size = Vector2.ONE * span
		character.pivot_offset = Vector2(span * .5, span * .93)
		character.position = anchor - character.pivot_offset
		portrait.size = character.size
		return
	var diameter := minf(size.x*0.68, size.y*0.63)
	var middle := size.y * 0.5
	if current_location == HOME:
		# The lid sits at 57% in all three portraits. Account for the cover
		# crop and the transparent rim below the body in its 512px canvas.
		var height := maxf(size.y, size.x * 1672.0 / 941.0)
		diameter *= 0.89 if size.x > size.y else 0.92
		var seat := size.y * 0.5 + 0.07 * height
		var minimum := size.y * (0.42 if size.x > size.y else 0.395)
		middle = clampf(seat - diameter * 0.43, minimum, size.y * 0.505)
	var base := Vector2.ONE*diameter
	character.size = base
	character.position = Vector2(size.x * 0.5, middle) - base * 0.5
	character.pivot_offset = Vector2(diameter * 0.5, diameter * (0.93 if current_location == HOME else 0.5))
	portrait.size = base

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
	_last_press = game.now
	_hold_ms = 600 if game.economy.facial_cps(game.now) < 6 else 350
	if game.save.settings.reducedMotion: return
	if squish: squish.kill()
	# Preserve the rhythm at high CPS without snapping the entire aura up and down.
	var pressure := smoothstep(2.0,9.0,float(game.economy.facial_cps(game.now)))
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
	if game.save.journey.tapStyle: item.add_theme_color_override("font_color",GameStyle.HONEY if critical else GameStyle.MINT)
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
	if targets[index].is_visible_in_tree() and not catch_ids[index].is_empty():
		game.act("catch",catch_ids[index])

func _decorate_tap(_result: Dictionary) -> void:
	decor.respond()

func _new_room() -> void:
	scene = GameStyle.picture(self)
	scene.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	GameStyle.full(scene)
	palace = Palace.new()
	scene.add_child(palace)
	GameStyle.full(palace)
	decor = Decor.new()
	scene.add_child(decor)
	GameStyle.full(decor)

func _room(world: String, stage: int, reduced: bool) -> void:
	if fade and fade.is_valid():
		fade.custom_step(1.0)
	if scene.texture and not reduced:
		var previous := scene
		_new_room()
		move_child(scene,previous.get_index()+1)
		scene.modulate.a = 0.
		fade = create_tween().set_trans(Tween.TRANS_SINE)
		fade.tween_property(scene, "modulate:a", 1.0, 0.62 if stage > 0 else 0.34)
		fade.tween_callback(previous.queue_free)
	if _seat > 0:
		scene.texture = EraArt.texture(_seat, size)
		palace.hide()
		decor.hide()
		return
	var path: String = HOME_PAINTINGS.get(stage, game.catalog.BACKDROPS[world])
	scene.texture = GameCatalog.texture(path)
	palace.dress(scene,world)

func refresh() -> void:
	var save := game.save
	if save.settings.reducedMotion:
		if fade and fade.is_valid(): fade.custom_step(1.0)
		if squish and squish.is_valid(): squish.custom_step(1.0)
	var stage := 0
	var new_seat := int(save.era.current) if save.has("era") else 0
	if not new_seat and save.currentWorldId == HOME:
		var tasks := game.progress.rooms.objective_count(HOME)
		if tasks >= RoomCampaign.BASIC:
			stage = tasks
	if _seat != new_seat or current_location != save.currentWorldId or stage != _painting_stage:
		_seat = new_seat
		current_location = save.currentWorldId
		_place_character()
		_painting_stage = stage
		_room(current_location, stage, save.settings.reducedMotion)
		location_key = EraRules.room_name(save) if _seat else game.progress.rooms.title_key(current_location)
	if not _seat: decor.refresh(game)
	regalia.visible = not _seat and current_location=="cloud_restroom" and decor.complete
	var title := tr(location_key)
	if title != location.text:
		location.text = title
		_place_status()
		_fit_text(location, 18)
	# The wardrobe action and restore path validate the six slots and ownership.
	if save.wardrobe[0] != "":
		if portrait.look != save.wardrobe:
			portrait.dress_look(save.wardrobe)
	else:
		var layer: String = save.equippedCostumeId if save.equippedCostumeId else save.equippedSkinId
		if not portrait.look.is_empty() or portrait.current_id != save.equippedSkinId or portrait.costume.id != layer or portrait.accessory.id != save.equippedAccessoryId:
			portrait.dress(save.equippedSkinId, false, save.equippedCostumeId, save.equippedAccessoryId)
	# Return directly to rest on release instead of replaying every speed tier
	# backwards while taps slowly expire from the one-second economic window.
	var cps := game.economy.facial_cps(game.now)
	var level := 1 if cps < 2 else 2 if cps < 6 else 3 if cps < 10 else 4 if cps < 13 else 5 if cps <= 16 else 6
	var pause_ms := game.now - _last_press
	if pause_ms >= _hold_ms:
		level = 1
	elif level < current_expression and pause_ms > 0:
		level = current_expression
	current_expression = level
	var gaze := Vector2.ZERO
	if save.activeEvent and save.activeEvent.type == "golden_poop" and not save.activeEvent.targets.is_empty():
		var track := catch_ids.find(save.activeEvent.targets[0].id)
		if track >= 0:
			var delta_target := targets[track].get_rect().get_center() - character.get_rect().get_center()
			gaze = (delta_target/maxf(1.,size.y*.4)).limit_length()*16.
	portrait.face.drive(level,save.settings.reducedMotion,gaze,expressions)
	portrait.animate(level,save.settings.reducedMotion,game.economy.frenzy_until-game.now)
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

func _rain_rect(i: int, point: Dictionary) -> Rect2:
	# Stable, separate full-height lanes, including the third pickup.
	var lane := size.x / targets.size()
	var diameter := clampf(minf(lane, size.y) * 0.46, 44.0, game.catalog.GOLDEN_SHOWER.targetSizePx)
	var x := lane * i + (lane - diameter) * clampf(point.x * 0.01, 0, 1)
	var travel := maxf(1.0, game.catalog.GOLDEN_SHOWER.despawnY - point.originY)
	var extra := _gold_offset_ms if game.now == _gold_clock and not game.save.settings.reducedMotion else 0.0
	var descent := clampf((point.y - point.originY + point.vy * extra) / travel, 0, 1)
	return Rect2(x, descent * (size.y - diameter), diameter, diameter)

# Advance visible pickups between simulation samples. A purchase,
# tap, or resize can refresh the field multiple times within one sample.
func _process(delta: float) -> void:
	if game.paused or not is_visible_in_tree():
		return
	var current: Variant = game.save.activeEvent
	if current == null or current.type not in ["golden_poop","golden_rain"] or current.targets.is_empty():
		set_process(false)
		return
	if current.has("fieldCoveredAt"):
		return
	if _gold_clock == game.now:
		_gold_offset_ms += delta * 1000.0
	else:
		_gold_clock = game.now
		_gold_offset_ms = 0.0
	if current.type == "golden_poop":
		_draw_single(current, current.targets[0])
	elif not game.save.settings.reducedMotion:
		for point: Dictionary in current.targets:
			var lane := catch_ids.find(point.id)
			if lane >= 0:
				targets[lane].position = _rain_rect(lane, point).position

func _draw_single(run: Dictionary, point: Dictionary) -> void:
	var target := targets[0]
	var elapsed := float(run.get("fieldCoveredAt", game.now) - run.startedAt)
	if _gold_clock == game.now and not run.has("fieldCoveredAt"):
		elapsed += _gold_offset_ms
	var fraction := clampf(elapsed / maxf(1, run.endsAt - run.startedAt), 0.0, 1.0)
	target.visible = fraction < 1.0
	event_label.visible = target.visible
	if not target.visible:
		return
	var top := 72.0
	var margin := _track_margin()
	var diameter := clampf(margin - 16.0, 44.0, game.catalog.GOLDEN_SHOWER.targetSizePx)
	var direction := 1.0 if point.originX < 50.0 else -1.0
	var wave := 0.0 if game.save.settings.reducedMotion else sin(fraction * TAU)
	var drift := clampf((margin - diameter) * 0.5 - 4.0, 0.0, diameter * 0.14)
	var center := margin * 0.5 + wave * drift
	target.size = Vector2.ONE * diameter
	target.pivot_offset = target.size * 0.5
	target.rotation = direction * deg_to_rad(7.0) * wave
	target.position = Vector2(
		(center if direction > 0 else size.x - center) - diameter * 0.5,
		lerpf(top, size.y, LiveEvents.single_distance(fraction))
	)

func _show_event(run: Dictionary) -> void:
	var previous := event_label.text
	if previous.is_empty() and run.is_empty(): return
	event_label.show()
	event_label.update_event(run, game.now, game.economy.rolling_cps)
	if previous != event_label.text:
		_fit_text(event_label, 17)
		if previous.is_empty():
			for item: Label in floaters:
				item.hide()
	var live: Array = run.get("targets", [])
	var single: bool = run.get("type") == "golden_poop" and not live.is_empty()
	set_process(not live.is_empty() and not run.has("fieldCoveredAt"))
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
			targets[i].rotation = 0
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
			var icon := GameCatalog.texture("P4_misc/golden_poop_shower/_display/golden_poop_0%d.png" % frame)
			if single:
				var crop := AtlasTexture.new()
				crop.atlas = icon
				crop.region = GOLD_BOUNDS[frame - 1]
				target.texture_normal = crop
			else:
				target.texture_normal = icon
			target.show()
		if single:
			if fresh:
				_gold_clock = -1
				_gold_offset_ms = 0.0
			_draw_single(run, point)
			continue
		var rect := _rain_rect(i,point)
		target.size = rect.size
		target.position = rect.position
