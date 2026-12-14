class_name PlayField
extends Control
## Layers mirror the P4 authored character. Input is on the stage behind catchable targets.
var game: GameSession
var scene: TextureRect
var character: Control
var body: TextureRect
var face: TextureRect
var aura: TextureRect
var location: Label
var speed: Label
var event_label: Label
var current_material := ""
var current_location := ""
var current_expression := 0
var squish: Tween
var floaters: Array[Label] = []
var tweens: Array[Tween] = []
var expressions: Array[Texture2D] = []
var targets: Array[TextureButton] = []
var catch_ids: Array[String] = []
var movement: Array[Tween] = []
var pointer: int = 0
var tip: Label

func setup(session: GameSession) -> void:
	game = session
	clip_contents = true
	mouse_default_cursor_shape = CURSOR_POINTING_HAND
	GameStyle.expand(self)
	scene = GameStyle.picture(self)
	scene.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	GameStyle.full(scene)
	character = Control.new()
	character.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(character)
	aura = GameStyle.picture(character, "P0_character/poop_classic_frenzy_aura.svg")
	body = GameStyle.picture(character)
	face = GameStyle.picture(character)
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
	event_label = GameStyle.label(self,17,GameStyle.MINT,true)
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
		target.pressed.connect(_catch.bind(i))
		add_child(target)
		targets.append(target)
		catch_ids.append("")
		movement.append(null)
	for i: int in 14:
		var item := GameStyle.label(self,25,GameStyle.HONEY,true)
		item.add_theme_constant_override("outline_size",7)
		item.add_theme_color_override("font_outline_color",GameStyle.DARK)
		item.hide()
		floaters.append(item)
		tweens.append(null)
	resized.connect(_layout)
	game.tapped.connect(_bounce)
	_layout()
	refresh()

func _layout() -> void:
	var diameter := minf(size.x*0.68, size.y*0.63)
	var base := Vector2.ONE*diameter
	character.size = base
	character.position = (size-base)*0.5
	character.pivot_offset = base*0.5
	body.size = base
	aura.size = base*1.22
	aura.position = -base*0.11
	face.size = base*Vector2(0.78,0.52)
	face.position = base*Vector2(0.11,0.26)
	location.position = Vector2(14,11)
	location.size = Vector2(maxf(0,size.x-137),32)
	speed.position = Vector2(size.x-137,11)
	speed.size = Vector2(123,32)
	event_label.position = Vector2(4,44)
	event_label.size = Vector2(maxf(0,size.x-8),26)
	tip.position = Vector2(6,size.y-44)
	tip.size = Vector2(maxf(0,size.x-12),28)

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
	character.scale = Vector2(1.075,0.90)
	squish = create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	squish.tween_property(character,"scale",Vector2.ONE,0.21)
	var item := floaters[pointer]
	if tweens[pointer]: tweens[pointer].kill()
	var color: Color = GameStyle.HONEY if result.crit else GameStyle.INK
	item.add_theme_color_override("font_color",color)
	item.text = "+" + result.gained.fmt() + ("!" if result.crit else "")
	item.modulate.a = 1.0
	item.show()
	item.reset_size()
	item.position = Vector2(size.x*randf_range(0.33,0.67)-item.size.x/2.0,size.y*0.34)
	var tween := create_tween().set_parallel()
	tween.tween_property(item,"position:y",item.position.y-76.0,0.65)
	tween.tween_property(item,"modulate:a",0.0,0.38).set_delay(0.27)
	tween.chain().tween_callback(item.hide)
	tweens[pointer] = tween
	pointer = (pointer + 1) % floaters.size()

func _catch(index: int) -> void:
	if not catch_ids[index].is_empty():
		game.act("catch",catch_ids[index])

func refresh() -> void:
	var save := game.save
	if current_location != save.currentWorldId:
		current_location = save.currentWorldId
		scene.texture = GameCatalog.texture(game.catalog.BACKDROPS[current_location])
		for world: Dictionary in game.catalog.WORLDS:
			if world.id == current_location:
				location.text = world.name
				break
	var material := GameCatalog.material(save.equippedSkinId)
	if current_material != material:
		current_material = material
		body.texture = GameCatalog.texture("P4_skins/%s.png" % material)
	var cps := game.economy.instant_cps
	var level: int = 1 if cps < 2 else 2 if cps < 6 else 3 if cps < 10 else 4 if cps < 13 else 5 if cps <= 16 else 6
	var band: String = game.economy.tap_state
	level = maxi(level, {"active":2,"fast":3,"frenzy":4,"overdrive":6}.get(band,1))
	if band == "idle": level = 1
	if current_expression != level:
		current_expression = level
		face.texture = expressions[level-1]
		aura.texture = GameCatalog.texture("P0_character/poop_classic_%s_aura.svg" % ("overdrive" if level == 6 else "frenzy"))
	aura.visible = level >= 4 and not save.settings.reducedMotion
	speed.text = "CPS " + Big.of(game.economy.rolling_cps).fmt(1)
	tip.text = tr("U_TAP") % game.production.tapPower.fmt()
	if game.economy.combo >= 2.0:
		tip.text += "    ·    " + tr("U_COMBO") % int(game.economy.combo)
	if game.economy.frenzy_until > game.now:
		tip.text += "    ·    " + tr("U_FRENZY")
	_show_event(save.activeEvent if save.activeEvent else {})

func _show_event(run: Dictionary) -> void:
	event_label.text = ""
	var live: Array = run.get("targets",[])
	if not run.is_empty():
		var seconds: int = maxi(0, ceili((run.endsAt-game.now)/1000.0))
		match run.type:
			"golden_rain": event_label.text = tr("U_RAIN") % [run.caughtCount,seconds]
			"golden_poop": event_label.text = tr("U_GOLD") % seconds
			"mega_clog": event_label.text = tr("U_CLOG") % [run.phase,run.taps,run.tapTarget,seconds]
			"plumber_inspection": event_label.text = tr("U_BAND") % [roundi(run.bandScore*100),seconds]
	for i: int in targets.size():
		var target := targets[i]
		target.visible = i < live.size()
		if not target.visible:
			catch_ids[i] = ""
			continue
		var point: Dictionary = live[i]
		var fresh: bool = catch_ids[i] != point.id
		if fresh:
			catch_ids[i] = point.id
			var frame: int = clampi(point.get("frame",1),1,6)
			target.texture_normal = GameCatalog.texture("P4_misc/golden_poop_shower/_display/golden_poop_0%d.png" % frame)
		target.size = Vector2.ONE * clampf(minf(size.x,size.y)*0.22,72,112)
		var destination := (size-target.size)*Vector2(point.x,point.y)*0.01
		if movement[i]: movement[i].kill()
		if fresh or game.save.settings.reducedMotion:
			target.position = destination
		else:
			movement[i] = create_tween()
			movement[i].tween_property(target,"position",destination,0.10)
