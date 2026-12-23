extends SceneTree
## Exercise the playfield clock and the real wardrobe rig. On a rendering
## display, append -- --capture /path/to/dir to save one PNG per sustained rate.

const LEVELS := [1,2,2,2,2,3,3,3,3,4,4,4,5,5,5,5,6,6,6,6]
const ANGEL := ["s53","c42","","","",""]
const CYBER := ["s53","c37","a01","a12","a23","a34"]

var game := GameSession.new()
var field := PlayField.new()
var rig := field.portrait.face
var output := ""
var checks := 0
var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func _check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ",message)

func _equip(look: Array) -> void:
	var ids := ",".join(look)
	_check(game.act("wardrobe",ids),"equip "+ids)
	_check(game.save.wardrobe == look and field.portrait.look == look,"play layers "+ids)
	_check(field.portrait.face == rig and rig.is_visible_in_tree(),"one live rig "+ids)

func _advance(ms: int) -> void:
	# Synchronous samples must not depend on host frame time.
	for tween: Tween in [rig._movement,field.squish]:
		if tween and tween.is_valid() and tween.is_running():
			tween.custom_step(ms / 1000.0)
	game.advance(ms)

func _settled(level: int, label: String) -> void:
	_check(rig.pose == level and rig.brow.is_equal_approx(rig.BROW[level-1])
		and rig.eyes.is_equal_approx(rig.EYES[level-1])
		and rig.lips.is_equal_approx(rig.LIPS[level-1]),label+" pose %d" % level)

func _capture(rate: int) -> void:
	if output.is_empty(): return
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var file := output.path_join("cps-%02d.png" % rate)
	_check(image.get_size() == root.size and image.save_png(file) == OK,"capture "+file)

func _change_at_peak() -> void:
	_equip(CYBER)
	_settled(6,"change costume at peak")
	_check(rig._material.get_shader_parameter("hide_eyes") == true,"glasses hide the eyes")
	var frames := field.portrait.extras.glasses_rect()
	var center := rig.get_rect().get_center()
	var unit := rig.size.x/512.0
	for side: int in [-1,1]:
		_check(frames.has_point(center+Vector2(side*91,-32)*unit),"glasses cover the eye")
	_check(frames.end.y < center.y + (rig.lips.z-rig.lips.y)*unit,"glasses clear the jaw")
	_check(game.act("setting","reducedMotion",1),"reduce motion")
	_check(rig.pose == 6 and not rig.is_processing() and not field.portrait.aura.visible,"quiet peak")
	var still := rig.material as ShaderMaterial
	_check(still != null and still.get_shader_parameter("still") == true
		and still.get_shader_parameter("hide_eyes") == true,"static glasses")
	var clear := CYBER.duplicate()
	clear[2] = ""
	_equip(clear)
	_check(field.portrait.extras.glasses_rect() == Rect2(),"remove glasses without changing costume")
	_check(game.act("setting","reducedMotion",0),"resume motion")
	_settled(6,"resume at peak")
	_check(rig._material.get_shader_parameter("hide_eyes") == false,"eyes restored without glasses")
	_equip(ANGEL)

func _cadence(rate: int) -> void:
	var start := game.now
	var level: int = LEVELS[rate-1]
	var label := "%d CPS" % rate
	# Two complete sets of evenly spaced presses. The first builds the window,
	# the second puts one press exactly 1000 ms behind every new press.
	for i: int in range(2*rate):
		_advance(start + floori(1000.0*i/rate) - game.now)
		game.tap()
		var count := mini(rate,i+1)
		_check(game.economy.facial_cps(game.now) == count,label+" visual count at tap %d" % i)
		_check(rig.pose == LEVELS[count-1],label+" target at tap %d" % i)
		if i == 1 and rate > 1:
			_check(rig.brow == rig.BROW[0] and rig.lips == rig.LIPS[0],label+" continuous start")
			_advance(32)
			_check(rig.brow.x > 0.0 and rig.brow.x < rig.BROW[1].x
				and rig.lips == rig.LIPS[0],label+" delayed jaw")
	_check(game.economy.instant_cps == rate+1,label+" inclusive economic window")
	_settled(level,label+" sustained")
	_check(field.character.scale.y < 1.0,label+" tap squash")
	await _capture(rate)
	if rate == 20:
		_change_at_peak()
	var hold := 600 if rate < 6 else 350
	_advance(hold-1)
	_check(rig.pose == level and field.character.scale == Vector2.ONE,label+" hold until deadline")
	_advance(1)
	_check(rig.pose == 1,label+" direct return")
	if level >= 3:
		_advance(300)
		_check(rig.lips.y > rig.LIPS[0].y and rig.lips.y < rig.LIPS[level-1].y,label+" relaxing jaw")
	_advance(800)
	_settled(1,label+" released")

func _face_points() -> PackedVector2Array:
	# Sample the jaw, brow pivots and both eye contours in the shader's 512-unit canvas.
	var points := PackedVector2Array([Vector2(0,rig.lips.z),Vector2(0,rig.lips.z+rig.lips.y-2),
		Vector2(0,rig.lips.z-rig.lips.y+2)])
	var focus := rig.eyes.z
	for side: int in [-1,1]:
		points.append(Vector2(side*rig.brow.y,rig.brow.z))
		var centre := Vector2(side*(110-19*focus),7-39*focus)
		for index: int in 16:
			points.append(centre+Vector2.from_angle(index*TAU/16)*Vector2(72-10*focus,63-4*focus))
	return points

func _check_mask(mask: Image, front: Image, id: String, level: int) -> void:
	for point: Vector2 in _face_points():
		var pixel := Vector2i(rig.get_rect().get_center()+point*rig.size.x/512.0)
		# The astronaut's transparent window intentionally tints the whole face.
		if not Rect2i(0,0,400,400).has_point(pixel) or mask.get_pixelv(pixel).a < .90 \
				or front.get_pixelv(pixel).a > .20:
			_check(false,"%s pose %d clipped at %s" % [id,level,pixel])
			return
	_check(true,id+" facial clearance")

func _collection() -> void:
	# Legacy clothes and bodies use different rectangles on the same stage.
	# Check the actual imported pixels on both sides of the face.
	var portrait := field.portrait
	var poses: Array[PackedVector2Array] = []
	for level: int in range(1,7):
		rig.drive(level,false,Vector2.ZERO,field.expressions)
		if rig._movement and rig._movement.is_running():
			rig._movement.custom_step(.61)
		_settled(level,"collection")
		poses.append(_face_points())
	for id: String in portrait.costume.TILES:
		if id in SkinPerks.ACCESSORIES: continue
		portrait.dress("classic_poop",false,id)
		var front := portrait.costume.sprite.get_image()
		for skin: String in game.catalog.P4_COLLECTION_SKIN_IDS:
			portrait.dress(skin,false,id)
			var body := portrait.body.texture.get_image()
			for index: int in poses.size():
				var clear := true
				for point: Vector2 in poses[index]:
					var pos := rig.get_rect().get_center() + point * rig.size.x / 512.0
					var hat := Vector2i((pos - portrait.costume.position) / portrait.costume.scale)
					var base := Vector2i((pos - portrait.body.position) / portrait.body.size * Vector2(body.get_size()))
					if body.get_pixelv(base).a < .90 or front.get_pixelv(hat).a > .20:
						clear = false
						break
				_check(clear,"%s %s pose %d facial clearance" % [skin,id,index+1])

func _costumes() -> void:
	var items := WardrobeCatalog.items()
	for number: int in range(1,45):
		var id := "c%02d" % number
		_equip(["s53",id,"","","",""])
		var face: Dictionary = items[id].face
		_check(rig.get_rect().get_center().distance_to(Vector2(face.x,face.y)) < 1.0
			and absf(rig.size.x-512.0*face.scale) < 1.0,id+" fitted canvas")
		var mask := WardrobeCatalog.texture("m%02d" % number).get_image()
		var front := WardrobeCatalog.texture(id).get_image()
		if mask == null or front == null or mask.get_size() != Vector2i(400,400) or front.get_size() != mask.get_size():
			_check(false,id+" costume and mask resolution")
			continue
		for level: int in range(1,7):
			rig.drive(level,false,Vector2.ZERO,field.expressions)
			if rig._movement and rig._movement.is_running():
				rig._movement.custom_step(.61)
			_settled(level,id)
			_check_mask(mask,front,id,level)

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if "--capture" in args:
		var index := args.find("--capture")+1
		if index >= args.size() or DisplayServer.get_name() == "headless":
			printerr("Capture requires a display and an output directory.")
			quit(1)
			return
		output = args[index]
		_check(DirAccess.make_dir_recursive_absolute(output) == OK,"capture directory")
	root.size = Vector2i(640,720)
	root.content_scale_size = root.size
	var path := "user://wardrobe-cps-%d-%d.json" % [OS.get_process_id(),Time.get_ticks_usec()]
	var platform := PlatformService.new()
	root.add_child(platform)
	game.start(SaveStore.new(path),platform,1797249600000)
	game.save.settings.reducedMotion = false
	# Keep random gold targets out of the captured playfield.
	game.save.nextGoldenPoopAt = game.now + 120_000
	game.save.nextRandomEventAt = game.now + 120_000
	field.size = Vector2(root.size)
	root.add_child(field)
	field.setup(game)
	game.changed.connect(field.refresh)
	_equip(ANGEL)
	for rate: int in range(1,21):
		await _cadence(rate)
	_costumes()
	_check(game.save.tapCount == 420,"wardrobe and animations add no taps")
	_check(game.act("wardrobe",""),"restore legacy portrait")
	_check(field.portrait.current_id == game.save.equippedSkinId and rig.pose == 1,"legacy playfield restored")
	_collection()
	field.queue_free()
	platform.queue_free()
	await process_frame
	await process_frame
	for suffix: String in ["",".bak",".tmp"]:
		if FileAccess.file_exists(path+suffix):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path+suffix))
	print("Wardrobe CPS checks: ",checks," failures: ",failures)
	quit(0 if failures == 0 else 1)
