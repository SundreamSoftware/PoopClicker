class_name GameDialogs
extends ColorRect

const Reveal := preload("res://motion/reward.gd")
const SHADE := Color("#03111acd")
signal navigate(tab: String)
signal reward_skipped
signal reward_closed
var reveal: Reveal
var _return_to_field := false
var _transcript := ScrollContainer.new()
var _offline_tween: Tween
var _offline_meter := ProgressBar.new()
var game: GameSession
var kind := ""
var shell := PanelContainer.new()
var stack := VBoxContainer.new()
var title: Label
var detail: Label
var controls := HBoxContainer.new()
var input: TextEdit
var dump_button: Button
var share: Button
var double_claim: Button
var pending_text := ""
var picker: FileDialog

func setup(session: GameSession) -> void:
	game = session
	GameStyle.full(self)
	color = SHADE
	var center := CenterContainer.new()
	add_child(center)
	GameStyle.full(center)
	center.add_child(shell)
	shell.add_theme_stylebox_override("panel",GameStyle.box(GameStyle.DARK,20,16,GameStyle.SKY))
	shell.add_child(stack)
	stack.add_theme_constant_override("separation",12)
	title = GameStyle.label(stack,22,GameStyle.HONEY,true)
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	stack.add_child(_transcript)
	_transcript.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_transcript.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	_transcript.follow_focus = true
	detail = GameStyle.label(_transcript,16,GameStyle.INK,true)
	detail.size_flags_horizontal = SIZE_EXPAND_FILL
	detail.minimum_size_changed.connect(_resize_text)
	detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	input = TextEdit.new()
	input.custom_minimum_size = Vector2(0,104)
	input.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	stack.add_child(input)
	_offline_meter.custom_minimum_size.y = 8
	_offline_meter.show_percentage = false
	_offline_meter.max_value = 1.0
	_offline_meter.step = .001
	stack.add_child(_offline_meter)
	_offline_meter.hide()
	stack.add_child(controls)
	resized.connect(_resize)
	game.platform.cloud.downloaded.connect(confirm_import)
	hide()

func _resize() -> void:
	shell.custom_minimum_size.x = clampf(size.x-24,290,410)
	_resize_text()

func _resize_text() -> void:
	var limit := maxf(76, size.y - (325 if input and input.visible else 230))
	_transcript.custom_minimum_size.y = minf(limit, maxf(28, detail.get_combined_minimum_size().y))

func _open(key: String, heading: String, body: String) -> void:
	_offline_meter.visible = key == "offline"
	if is_instance_valid(reveal): _release_reveal()
	color = SHADE
	shell.show()
	_transcript.scroll_vertical = 0
	for item: Node in controls.get_children():
		controls.remove_child(item)
		item.queue_free()
	kind = key
	var focused := get_viewport().gui_get_focus_owner()
	if focused: focused.release_focus()
	title.text = heading
	detail.text = body
	input.hide()
	_resize()
	show()

func _option(key: String, call: Callable, primary: bool = false) -> Button:
	var btn := GameStyle.button(controls,key,call,&"Primary" if primary else &"")
	btn.size_flags_horizontal = SIZE_EXPAND_FILL
	btn.add_theme_font_size_override("font_size",14)
	btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return btn

func _finish_reward(is_flush: bool) -> void:
	if is_flush and game.platform.confirm_flush():
		var current := reveal
		await game.platform.flush_resolved
		if not is_instance_valid(current) or reveal != current:
			return
	close()

func _release_reveal() -> void:
	reveal.hide()
	reveal.queue_free()
	reveal = null
	reward_closed.emit()
	shell.show()
	color = SHADE

func close() -> void:
	if _offline_tween: _offline_tween.kill()
	if is_instance_valid(reveal): _release_reveal()
	kind = ""
	input.clear()
	pending_text = ""
	hide()
	if _return_to_field:
		_return_to_field = false
		navigate.emit("play")

func refresh() -> void:
	var reward: Variant = game.save.offlineReward
	var run: Variant = game.save.dailyDumpState.activeRuntime
	if kind == "abandon" and (run == null or run.phase == "finished"):
		close()
	if kind == "dump" and run == null: close()
	if kind == "offline":
		if reward == null: close()
		else: double_claim.visible = game.platform.premium() and not game.progress.journey.capped("double_offline")
	if kind == "dump":
		_update_dump(run)
		return
	if visible: return
	if reward != null:
		_open("offline","U_AWAY",tr("U_GAIN") % [Big.of(reward.earned).fmt(),int(reward.awayMs/60000.0)])
		_offline_meter.value = 1.0 if game.save.settings.reducedMotion else 0.0
		if not game.save.settings.reducedMotion:
			_offline_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			_offline_tween.tween_property(_offline_meter, "value", 1.0, 0.55)
		_option("U_CLAIM",_claim.bind("offline"),true)
		double_claim = _option("U_DOUBLE" if game.platform.premium() else "U_AD_DOUBLE",_claim.bind("double_offline"))
		double_claim.visible = game.platform.premium() and not game.progress.journey.capped("double_offline")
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
	var run: Variant = game.save.dailyDumpState.activeRuntime
	if kind != "abandon" or run == null or run.phase == "finished":
		refresh()
		return
	game.act("dump_abandon")
	close()

func back() -> void:
	match kind:
		"offline":
			if not double_claim.visible: _claim("offline")
			else:
				if not detail.text.ends_with(tr("U_CHOOSE")): detail.text += "\n"+tr("U_CHOOSE")
				controls.get_child(0).grab_focus()
		"sequence":
			game.platform.cancel_interstitial()
			reveal.skip_or_finish()
		"abandon":
			close()
			refresh()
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
	var help := "U_HELP_" + step
	if game.save.has("era") and step in ["flush", "collection"]:
		help = "ERA_help_" + step
	_open("tutorial","U_T_"+step,help)
	title.set_meta("step",step)
	if step == "generators":
		_option("U_GO_SHOP",_shop,true)
	else:
		_option("U_GOT",_ack.bind(step),true)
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
		var factor: float = game.production.parts[key]
		if key=="journey" and not game.save.has("era"):
			var pace := Expansion.pace(game.save.flushCount+1)
			rows.append(tr("U_MULT_pace")+"   ×"+Big.of(pace).fmt())
			factor /= pace
		rows.append(tr("U_MULT_"+key)+"   ×"+Big.of(factor).fmt())
	rows.append(tr("U_TOTAL")+"   ×"+Big.of(game.production.globalMultiplier).fmt())
	rows.append("")
	for key: String in ["PP", "GTP", "FP", "CPS"]:
		rows.append(tr("ERA_fp" if key == "FP" and game.save.has("era") else "U_TERM_"+key))
	_open("factors","U_PARTS","\n".join(rows))
	_option("U_GOT",close,true)

func animate(tier: String, reward: Dictionary) -> void:
	_open("sequence","","")
	color = Color.TRANSPARENT
	shell.hide()
	_return_to_field = tier == "flush"
	reveal = Reveal.new()
	add_child(reveal)
	reveal.finished.connect(_finish_reward.bind(tier == "flush" and not game.save.settings.reducedMotion), CONNECT_ONE_SHOT)
	reveal.skipped.connect(reward_skipped.emit)
	var again := Callable()
	if tier != "flush" and game.progress.inventory.can_open(tier):
		again = _open_next.bind(tier, reveal)
	reveal.setup(tier, reward, game.save.settings.reducedMotion, game.save, again)
	if tier == "flush" and game.save.has("era"):
		if game.save.flushCount in EraRules.gates(game.save):
			reveal.title.text = tr("ERA_flood")
			reveal.footer.text = tr(EraRules.epoch_name(game.save))
		elif EraRules.at_chapter_end(game.save):
			reveal.footer.text = tr(EraRules.room_name(game.save))

func _open_next(tier: String, source: Reveal) -> void:
	if source == reveal and source.result_shown() and not game.act("chest_open", tier):
		source.chest.again.disabled = true
		source.action.grab_focus()

## Called before the GUI handles keys. Keep keyboard navigation inside the top
## dialog, including when a button is disabled or replaced under the pointer.
func handle_key(event: InputEventKey) -> bool:
	var code := event.keycode
	if code == KEY_ESCAPE:
		if event.pressed and not event.echo: back()
		return true
	if kind == "sequence":
		if event.pressed and not event.echo:
			var again := reveal.chest.again if reveal.chest else null
			if code in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
				if again and again.has_focus() and not again.disabled:
					again.pressed.emit()
				else:
					reveal.skip_or_finish()
			elif code == KEY_TAB and not reveal.action.disabled:
				if again and not again.disabled and reveal.action.has_focus():
					again.grab_focus()
				else:
					reveal.action.grab_focus()
		return true
	if code == KEY_SPACE and kind == "dump":
		if event.pressed and not event.echo: hit()
		return true
	var owner := get_viewport().gui_get_focus_owner()
	if code == KEY_TAB or (code in [KEY_LEFT,KEY_RIGHT,KEY_UP,KEY_DOWN] and owner != input):
		if event.pressed:
			_cycle_focus(-1 if event.shift_pressed or code in [KEY_LEFT,KEY_UP] else 1)
		return true
	if code in [KEY_PAGEUP, KEY_PAGEDOWN] and owner != input:
		if event.pressed:
			_transcript.scroll_vertical += (1 if code == KEY_PAGEDOWN else -1) * int(_transcript.size.y * .85)
		return true
	return not is_instance_valid(owner) or not is_ancestor_of(owner)

func _cycle_focus(step: int) -> void:
	var items: Array[Control] = []
	if input.visible: items.append(input)
	for item: Button in controls.get_children():
		if item.visible and not item.disabled: items.append(item)
	if items.is_empty(): return
	var owner := get_viewport().gui_get_focus_owner()
	var index := items.find(owner)
	var target := posmod(index+step,items.size()) if index >= 0 else (0 if step > 0 else items.size()-1)
	items[target].grab_focus()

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
	var state := game.store.preview_import(text,game.now)
	if state.is_empty():
		pending_text = ""
		if kind == "transfer":
			detail.text = tr("U_invalid")
		else:
			_open("invalid","U_IMPORT","U_invalid")
			_option("U_GOT",close,true)
		return
	pending_text = text
	var stamp := Time.get_datetime_string_from_unix_time(floori(state.lastSaveTimestamp/1000.0),true)
	var lines := PackedStringArray([tr("U_SAVE_AT") % stamp, tr("U_IMPORT_COMPARE")])
	for key: String in ["currentPP","gtp","flushPower","flushCount","tapCount"]:
		var local := GtpBalance.format_balance(game.save.gtp) if key == "gtp" else Big.of(game.save[key]).fmt()
		var remote := GtpBalance.format_balance(state.gtp) if key == "gtp" else Big.of(state[key]).fmt()
		lines.append("%s   %s → %s" % [tr("U_VALUE_"+key),local,remote])
	lines.append(tr("U_REPLACE"))
	_open("confirm","U_IMPORT","\n".join(lines))
	_option("U_CANCEL",close)
	_option("U_IMPORT",_replace,true)

func _replace() -> void:
	if kind != "confirm" or pending_text.is_empty(): return
	var value := pending_text
	close()
	game.import_text(value)
