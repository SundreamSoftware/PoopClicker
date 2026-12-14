class_name GameDialogs
extends ColorRect

signal navigate(tab: String)
var game: GameSession
var kind := ""
var shell := PanelContainer.new()
var stack := VBoxContainer.new()
var title: Label
var detail: Label
var controls := HBoxContainer.new()
var art: TextureRect
var input: TextEdit
var dump_button: Button
var share: Button
var double_claim: Button
var sequence: Tween
var pending_text := ""
var picker: FileDialog

func setup(session: GameSession) -> void:
	game = session
	GameStyle.full(self)
	color = Color("#03111acd")
	var center := CenterContainer.new()
	add_child(center)
	GameStyle.full(center)
	center.add_child(shell)
	shell.add_theme_stylebox_override("panel",GameStyle.box(GameStyle.DARK,20,16,GameStyle.SKY))
	shell.add_child(stack)
	stack.add_theme_constant_override("separation",12)
	title = GameStyle.label(stack,22,GameStyle.HONEY,true)
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	art = GameStyle.picture(stack)
	detail = GameStyle.label(stack,16,GameStyle.INK,true)
	detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	input = TextEdit.new()
	input.custom_minimum_size = Vector2(0,104)
	input.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	stack.add_child(input)
	stack.add_child(controls)
	resized.connect(_resize)
	game.platform.cloud.downloaded.connect(confirm_import)
	hide()

func _resize() -> void:
	shell.custom_minimum_size.x = clampf(size.x-24,290,410)
	art.custom_minimum_size.y = minf(size.y*0.4,300.0)

func _open(key: String, heading: String, body: String) -> void:
	if sequence: sequence.kill()
	for item: Node in controls.get_children():
		controls.remove_child(item)
		item.queue_free()
	kind = key
	var focused := get_viewport().gui_get_focus_owner()
	if focused: focused.release_focus()
	title.text = heading
	detail.text = body
	art.hide()
	input.hide()
	_resize()
	show()

func _option(key: String, call: Callable, primary: bool = false) -> Button:
	var btn := GameStyle.button(controls,key,call,&"Primary" if primary else &"")
	btn.size_flags_horizontal = SIZE_EXPAND_FILL
	btn.add_theme_font_size_override("font_size",14)
	btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return btn

func close() -> void:
	kind = ""
	input.clear()
	pending_text = ""
	hide()

func refresh() -> void:
	var reward: Variant = game.save.offlineReward
	var run: Variant = game.save.dailyDumpState.activeRuntime
	if kind == "dump" and run == null: close()
	if kind == "offline":
		if reward == null: close()
		else: double_claim.visible = game.platform.rewards_available()
	if kind == "dump":
		_update_dump(run)
		return
	if visible: return
	if reward != null:
		_open("offline","U_AWAY",tr("U_GAIN") % [Big.of(reward.earned).fmt(),int(reward.awayMs/60000.0)])
		_option("U_CLAIM",_claim.bind("offline"),true)
		double_claim = _option("U_DOUBLE" if game.platform.premium() else "U_AD_DOUBLE",_claim.bind("double_offline"))
		double_claim.visible = game.platform.rewards_available()
	elif run != null:
		_open("dump","U_DUMP","")
		dump_button = _option("U_HIT",hit,true)
		dump_button.custom_minimum_size = Vector2(126,115)
		share = _option("U_SHARE",_share)
		share.hide()
		dump_button.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
		_option("U_LEAVE",back)
		_update_dump(run)

func _claim(action: String) -> void:
	if game.act(action) and game.save.offlineReward == null: close()

func hit() -> void:
	if kind != "dump": return
	var run: Variant = game.save.dailyDumpState.activeRuntime
	if not run: return
	if run.phase == "finished":
		game.act("dump_claim")
	elif run.phase == "running":
		game.act("dump_tap")

func _share() -> void:
	DisplayServer.clipboard_set("Poop Clicker · " + tr("U_DUMP") + " · " + detail.text)
	share.text = tr("U_GOT")

func _update_dump(run: Dictionary) -> void:
	var left: int = maxi(0,ceili((run.endsAt-game.now)/1000.0))
	dump_button.disabled = run.phase == "countdown"
	dump_button.text = tr("U_CLAIM") if run.phase == "finished" else tr("U_HIT")
	if run.phase == "countdown":
		detail.text = tr("U_COUNT") % ceili((run.countdownEndsAt-game.now)/1000.0)
	elif run.phase == "finished":
		detail.text = tr("U_SCORE") % [run.score,tr("U_"+run.rewardTier),run.gtpReward]
		detail.text += "\n"+tr("U_PEAK") % run.peakCombo
		share.show()
	else:
		detail.text = tr("U_DUMP_SCORE") % [left,run.score,run.taps,run.combo,run.rollingCps]
		var tier := game.progress.dump_tier(run.score)
		if tier.next != null: detail.text += "\n"+tr("U_NEXT") % tier.remaining

func _leave() -> void:
	game.act("dump_abandon")
	close()

func back() -> void:
	match kind:
		"offline": _claim("offline")
		"dump":
			var run: Variant = game.save.dailyDumpState.activeRuntime
			if run and run.phase == "finished": hit()
			else:
				_open("abandon","U_DUMP","U_ABORT")
				_option("U_CANCEL",close,true)
				_option("U_LEAVE",_leave)
		"tutorial": _ack(title.get_meta("step"))
		_: close()

func tutorial() -> void:
	if visible or game.save.activeEvent: return
	var flags: Dictionary = game.save.tutorialFlags
	var step := ""
	if not flags.core: step = "core"
	elif not flags.generators and Big.of(game.save.currentPP).gte(15) and game.save.generators.is_empty(): step = "generators"
	elif not flags.flush and game.economy.flush_preview(game.now).canFlush: step = "flush"
	elif flags.flush and not flags.daily: step = "daily"
	elif flags.daily and not flags.collection: step = "collection"
	if step.is_empty(): return
	_open("tutorial","U_T_"+step,"U_HELP_"+step)
	title.set_meta("step",step)
	_option("U_GOT",_ack.bind(step),true)
	if step == "generators": _option("U_shop",_shop)
	_option("U_SKIP",_ack.bind("skip"))

func _shop() -> void:
	_ack("generators")
	navigate.emit("shop")

func _ack(step: String) -> void:
	game.act("tutorial",step)
	close()

func factors() -> void:
	var rows := PackedStringArray()
	for key: String in game.production.parts:
		rows.append(tr("U_MULT_"+key)+"   ×"+Big.of(game.production.parts[key]).fmt())
	rows.append(tr("U_TOTAL")+"   ×"+Big.of(game.production.globalMultiplier).fmt())
	_open("factors","U_PARTS","\n".join(rows))
	_option("U_GOT",close,true)

func animate(flush: bool, reward: String = "") -> void:
	var path := "P4_misc/flush/flush_%d.png" if flush else "P4_misc/chest_reward_animation/chest_animation%d.png"
	var count := 5 if flush else 6
	_open("sequence","U_flush" if flush else "U_CHEST",reward)
	art.show()
	_option("U_GOT",close,true)
	if game.save.settings.reducedMotion:
		art.texture = GameCatalog.texture(path % count)
		return
	sequence = create_tween()
	for index: int in range(1,count+1):
		sequence.tween_callback(art.set_texture.bind(GameCatalog.texture(path % index)))
		sequence.tween_interval(0.5)
	if flush: sequence.tween_callback(close)

func transfer(exporting: bool) -> void:
	_open("transfer","U_EXPORT" if exporting else "U_IMPORT","U_FILES")
	input.show()
	input.editable = not exporting
	input.text = game.store.export_json(game.save) if exporting else ""
	_option("U_FILE",_pick.bind(exporting))
	if exporting:
		_option("U_COPY",_copy,true)
	else:
		_option("U_IMPORT",_paste,true)
	_option("U_CANCEL",close)

func _copy() -> void:
	DisplayServer.clipboard_set(input.text)
	detail.text = tr("U_COPIED")

func _paste() -> void:
	confirm_import(input.text if not input.text.strip_edges().is_empty() else DisplayServer.clipboard_get())

func _pick(exporting: bool) -> void:
	if is_instance_valid(picker): picker.queue_free()
	picker = FileDialog.new()
	picker.access = FileDialog.ACCESS_FILESYSTEM
	picker.file_mode = FileDialog.FILE_MODE_SAVE_FILE if exporting else FileDialog.FILE_MODE_OPEN_FILE
	picker.filters = PackedStringArray(["*.json ; JSON"])
	picker.use_native_dialog = true
	add_child(picker)
	picker.current_dir = OS.get_system_dir(OS.SYSTEM_DIR_DOWNLOADS)
	if exporting: picker.current_file = "poop-clicker-save.json"
	picker.file_selected.connect(_file.bind(exporting))
	picker.popup_centered_ratio(0.88)

func _file(path: String, exporting: bool) -> void:
	var file := FileAccess.open(path,FileAccess.WRITE if exporting else FileAccess.READ)
	if not file:
		detail.text = tr("U_save_error")
		return
	if exporting:
		var wrote := file.store_string(input.text)
		file.flush()
		detail.text = tr("U_SAVED" if wrote and file.get_error() == OK else "U_save_error")
	elif file.get_length() <= SaveStore.MAX_BYTES:
		confirm_import(file.get_as_text())
	else: detail.text = tr("U_invalid")
	file.close()

func confirm_import(text: String) -> void:
	pending_text = text
	_open("confirm","U_IMPORT","U_REPLACE")
	_option("U_CANCEL",close)
	_option("U_IMPORT",_replace,true)

func _replace() -> void:
	var value := pending_text
	close()
	game.import_text(value)
