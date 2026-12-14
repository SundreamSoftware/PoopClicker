extends SceneTree
## Sample the real pose curves explicitly so wall-clock stalls cannot hide a cut.

var checks := 0
var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func _expect(condition: bool, reason: String) -> void:
	checks += 1
	if not condition:
		printerr("FAIL ",reason)
		failures += 1

func _run() -> void:
	var service := PlatformService.new()
	root.add_child(service)
	var path := "user://expression-%d-%d.json" % [OS.get_process_id(),Time.get_ticks_usec()]
	var game := GameSession.new()
	game.start(SaveStore.new(path),service,1797249600000)
	game.save.settings.reducedMotion = false
	var field := PlayField.new()
	field.size = Vector2(628,554)
	root.add_child(field)
	field.setup(game)
	game.changed.connect(field.refresh)
	var rig := field.portrait.face
	var aura := field.portrait.aura
	_expect(rig.pose == 1 and rig.material != null and not rig.is_processing(),"resting rig")
	for i: int in 10: game.tap()
	_expect(rig.pose == 4 and not aura.visible,"10 instantaneous taps are not yet a real Frenzy")
	_expect(field.character.scale != Vector2.ONE,"body reacts before the face")
	_expect(rig.brow == rig.BROW[0] and rig.lips == rig.LIPS[0],"no one-frame cut")
	rig._movement.custom_step(.034)
	_expect(rig.brow.x > 0. and rig.eyes != rig.EYES[0],"brow and lids begin")
	_expect(rig.lips == rig.LIPS[0],"mouth follows the brow")
	rig._movement.custom_step(.061)
	_expect(rig.lips.y > rig.LIPS[0].y and rig.lips.y < rig.LIPS[3].y,"in-between mouth")
	var interrupted := rig.lips
	for i: int in 7: game.tap()
	_expect(rig.lips == interrupted and rig.pose == 6,"interrupt from the rendered state")
	_expect(rig.texture == field.expressions.front(),"one continuous canvas")
	_expect(aura.visible and aura.overdrive and game.economy.frenzy_until > game.now,"Frenzy aura")
	rig._movement.custom_step(.21)
	_expect(rig.brow.is_equal_approx(rig.BROW[5]) and rig.eyes.w == 1.,"peak intensity")
	game.advance(400)
	_expect(rig.pose == 1 and aura.visible and not aura.overdrive,"release leaves active bonus visible")
	rig._movement.custom_step(.30)
	_expect(rig.lips.y > rig.LIPS[0].y and rig.lips.y < rig.LIPS[5].y,"jaw relaxes gradually")
	rig._blink.custom_step(.26)
	_expect(rig._material.get_shader_parameter("blink") > .9,"release blink")
	rig._blink.custom_step(.13)
	_expect(rig._material.get_shader_parameter("blink") < .01,"eyes reopen")
	rig._movement.custom_step(.32)
	_expect(rig.lips.is_equal_approx(rig.LIPS[0]),"relaxed in 600 ms")
	for step: int in 7:
		game.advance(100)
		_expect(rig.pose == 1,"no replay of descending tiers")
	game.advance(game.economy.frenzy_until-game.now-220)
	_expect(aura.visible and aura.modulate.a > .0 and aura.modulate.a < .8,"aura fades")
	game.advance(220)
	_expect(not aura.visible,"aura expires")
	_expect(game.progress.spawn_event("golden_poop",game.now),"gold test")
	game.advance(150)
	game.advance(100)
	rig._process(.1)
	var target := field.targets[0]
	var offset := target.get_rect().get_center() - field.size*.5
	_expect(rig.gaze.dot(offset)>0. and rig.gaze.length()<=16.01,"gaze follows the gold")
	target.pressed.emit()
	rig._process(.4)
	_expect(rig.gaze == Vector2.ZERO and not rig.is_processing(),"stop tracking a consumed target")
	game.act("setting","reducedMotion",1)
	for i: int in 18: game.tap()
	_expect(not rig.material and rig.texture == field.expressions.back(),"static P4 art")
	_expect(not aura.visible and not rig.is_processing(),"quiet under reduced motion")
	_expect(game.save.tapCount == 35,"animation cannot add currency taps")
	game.act("setting","reducedMotion",0)
	field.hide()
	_expect(not rig._blink.is_running() and not rig.is_processing(),"hidden rig stops")
	field.show()
	_expect(rig._blink.is_running(),"visible rig resumes")
	field.queue_free()
	service.queue_free()
	await process_frame
	await process_frame
	for suffix: String in ["",".bak",".tmp"]:
		if FileAccess.file_exists(path+suffix):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path+suffix))
	print("Facial motion checks: ",checks," failures: ",failures)
	quit(0 if failures == 0 else 1)
