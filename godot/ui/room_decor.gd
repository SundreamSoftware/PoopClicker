extends "res://ui/decor/setting.gd"
## One input-transparent decoration layer per backdrop, so room art follows
## the existing crossfade. Only changes to a visible stage rebuild its nodes.
const Ornament := preload("res://ui/decor/fixture.gd")
var _previous: Array = []
var _equipped: Dictionary = {}
var _motion: Array[Tween] = []
var _reduced := false
var _reaction: Control
var _response: Tween
var _reveal: Tween

static func preview(id: String, diameter: int = 72, alt: int = 0) -> Ornament:
	var art := Ornament.new()
	art.custom_minimum_size = Vector2.ONE*diameter
	art.clip_contents = true
	art.preview_item(id,alt)
	return art

func _init() -> void:
	super()
	resized.connect(_build)
	visibility_changed.connect(_pause)

func refresh(game: GameSession) -> void:
	var save := game.save
	var next: String = save.currentWorldId
	var progress: Array = save.campaign.progress.get(next,RoomCampaign.EMPTY)
	var alt := int(save.roomVariants.get(next,0))
	var reduced: bool = save.settings.reducedMotion
	var crowned := next=="omni_throne" and game.progress.rooms.crowned()
	var same: bool = (next==world and alternate==alt and _reduced==reduced
			and _equipped==save.vault.equipped and coronation==crowned)
	if same and _previous==progress:
		return
	var status := game.progress.rooms.status()
	if status.is_empty():
		return
	_previous = progress.duplicate()
	# Use the same objectives as the journal. Reserve the last quarter of
	# each goal's contribution for completing it. Quantize passive income.
	var light := float(status.count)
	var steps := 0
	for goal: Dictionary in status.goals:
		if not goal.done:
			light += .75 * floorf(100.0 * goal.current / goal.target) / 100.0
		if goal.action == "room_place":
			steps = goal.current
	light /= RoomCampaign.PERFECT
	var a: Dictionary = status.goals[0]
	var b: Dictionary = status.goals[1]
	var heat := floori(8.0*a.current/a.target) if next=="quantum_bathroom" else 0
	if restoration != light or placed != steps or thaw != heat:
		restoration = light
		placed = steps
		thaw = heat
		queue_redraw()
	# Moving a counter must not restart animations or the vault entrance.
	if same and first==a.done and second==b.done and repaired==status.repaired and complete==status.complete:
		return
	_reduced = reduced
	_equipped = save.vault.equipped.duplicate()
	theme_id = _equipped.golden
	var before := world
	var entering := next!=world or not complete
	var newly_crowned := crowned and not coronation
	world = next
	alternate = alt
	first = a.done
	second = b.done
	repaired = status.repaired
	complete = status.complete
	coronation = crowned
	if world=="chrono_chamber":
		var id := "home_bathroom" if complete and alternate else world
		(get_parent() as TextureRect).texture = GameCatalog.texture(game.catalog.BACKDROPS[id])
	_build(entering, newly_crowned)
	if _reveal and _reveal.is_valid(): _reveal.kill()
	modulate.a = 1.
	if world==before and not reduced:
		_reveal = create_tween()
		_reveal.tween_property(self,"modulate:a",1.,.27).from(.5)

func _pause() -> void:
	for loop: Tween in _motion:
		if loop.is_valid():
			if is_visible_in_tree(): loop.play()
			else: loop.pause()

func _loop(art: Control, property: String, to: Variant, seconds: float) -> void:
	if _reduced: return
	var t := art.create_tween().set_loops()
	_motion.append(t)
	if property=="rotation":
		t.tween_property(art,property,to,seconds).from(0.)
	else:
		var old: Variant = art.get_indexed(property)
		t.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		t.tween_property(art,property,to,seconds)
		t.tween_property(art,property,old,seconds)

func _flicker(art: Control) -> void:
	# A faulty bulb stutters until the room is repaired, then burns steadily.
	if _reduced: return
	var t := art.create_tween().set_loops()
	_motion.append(t)
	for step: Array in [[.35,.07],[1.,.11],[.55,.05],[1.,.9],[.4,.06],[1.,1.4]]:
		t.tween_property(art,"modulate:a",step[0],step[1])

func _place(id: String, x: float, y: float, diameter: float, alt: int = 0) -> Control:
	var unit := minf(size.x,size.y)
	var art := Ornament.new()
	art.dress(id,alt)
	art.size = Vector2.ONE*unit*diameter
	art.position = size*Vector2(x,y)-art.size*.5
	art.pivot_offset = art.size*.5
	add_child(art)
	match art.kind:
		"gear": _loop(art,"rotation",TAU if not alt else -TAU,13.)
		"torch","neon","glint": _loop(art,"modulate:a",.54,1.08)
		"spray": _loop(art,"position:y",art.position.y-art.size.y*.19,.68)
		"duck","song","crown": _loop(art,"rotation_degrees",6.,1.4)
		"banner": _loop(art,"rotation_degrees",2.,1.93)
		"bulb": if not repaired: _flicker(art)
	return art

# Map an existing feature in the painting through KEEP_ASPECT_COVERED.
func _painted(id: String, at: Vector2, width: float, alt: int = 0) -> Control:
	var scale_px := painting_scale()
	var pos := size*.5 + (at-PAINTING*.5)*scale_px
	return _place(id,pos.x/size.x,pos.y/size.y,width*scale_px/minf(size.x,size.y),alt)

func respond() -> void:
	if _reduced or not is_instance_valid(_reaction) or (_response and _response.is_running()):return
	_response = _reaction.create_tween().set_trans(Tween.TRANS_SINE)
	_response.tween_property(_reaction,"rotation_degrees",-9.,.12)
	_response.tween_property(_reaction,"rotation_degrees",0.,.26)

func _open_vault() -> void:
	# Two halves leave the scene once. No entrance replay on resize.
	for side: int in 2:
		var panel := _place("vault",.5,.5,.90,side)
		var exit := size.x if side else -panel.size.x
		var slide := panel.create_tween().set_trans(Tween.TRANS_CUBIC)
		slide.set_ease(Tween.EASE_IN_OUT)
		slide.tween_property(panel,"position:x",exit,1.).set_delay(.25)
		slide.tween_callback(panel.queue_free)

func _build(entering: bool = false, newly_crowned: bool = false) -> void:
	if world.is_empty() or size.x<=0 or size.y<=0: return
	for t: Tween in _motion:
		if t.is_valid(): t.kill()
	_motion.clear()
	if _response and _response.is_valid(): _response.kill()
	_reaction = null
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()
	queue_redraw()
	# The home renovation and furnishings are painted into the scene. The
	# collection can still preview and equip items for the other locations.
	visible = world != "home_bathroom"
	if not visible: return
	match world:
		"office_toilet":
			if first or second: _place("torch_sky" if complete and alternate else "torch",.18,.44,.21)
			if complete: _painted("crest",Vector2(686,545),78.,alternate)
		"gas_station_restroom":
			if second: _place("torch_jade",.84,.46,.24)
			if complete: _reaction = _painted("ghost",mirror_anchor(),174.)
		"stadium_loo":
			if first or second: _place("gear",.84,.44,.23)
		"space_loo":
			if complete: _place("neon_sky" if alternate else "neon_rose",.76,.28,.21)
		"quantum_bathroom":
			if complete: _place("chandelier",.31,.24,.17)
		"chrono_chamber":
			if first: _place("bulb",.8,.29,.16)
		"neon_arcade_stall":
			if first:
				_place("fountain_jade",.15,.51,.23)
				_place("spray",.15,.51,.23)
		"cloud_restroom":
			if first: _place("chandelier",.5,.165,.135)
		"void_washroom":
			if first: _place("lock",.5,.168,.126)
			if complete and entering and not _reduced: _open_vault()
		"omni_throne":
			if complete: _place("torch",.113,.395,.187)
			if coronation:
				var diadem := _place("crown",.5,.164,.182)
				if newly_crowned and not _reduced:
					var rise := diadem.create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
					rise.tween_property(diadem,"position:y",diadem.position.y,.88).from(-diadem.size.y)
	if _equipped.regular:
		_place(_equipped.regular,.13,.81,.19)
	if _equipped.silver:
		var art := _place(_equipped.silver,.86,.81,.19)
		if art.kind=="mirror": _place("glint",.84,.74,.15)
		if art.kind=="fountain": _place("spray",.86,.78,.196)
	if THEMES.has(theme_id):
		for i: int in 4:
			var art := _place("glint",.04+fmod(i*.31,.92),.19+fmod(i*.17,.65),.038+.013*(i%3))
			art.modulate = THEMES[theme_id][i%2]
			_loop(art,"position:y",art.position.y-size.y*.093,3.+.54*(i%5))
	_pause()
