class_name NoticeFeed
extends Label
## Status row outside the play field. A result stays readable while achievements
## accumulate, including unlocks emitted in the same frame as the grant.

var _results: Array[String] = []
var _message := ""
var _showing_result := false
var _unlocks: Array[String] = []
var _blocked := false
var _showing := false
var _transition: Tween
var reduced := false

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_font_size_override("font_size", 15)
	add_theme_color_override("font_color", GameStyle.INK)
	add_theme_stylebox_override("normal", GameStyle.box(Color("#06111af5"), 12, 6, GameStyle.MINT))
	horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hide()

func push(message: String, result := false) -> void:
	if message.is_empty(): return
	if result:
		_results.append(message)
		if _showing and not _showing_result:
			_transition.kill()
			_showing = false
	else:
		# A burst of receipts needs only its most recent status.
		_message = message
	_next()

func unlock(key: String) -> void:
	if key not in _unlocks: _unlocks.append(key)
	_next.call_deferred()

func block(value: bool) -> void:
	if _blocked == value: return
	_blocked = value
	if _blocked:
		if _showing:
			_transition.pause()
			hide()
	elif _showing:
		show()
		_transition.play()
	else:
		_next.call_deferred()

func clear() -> void:
	if _transition: _transition.kill()
	_results.clear()
	_message = ""
	_unlocks.clear()
	_showing = false
	hide()

func _next() -> void:
	if _showing or _blocked or not is_inside_tree(): return
	var achievement := false
	_showing_result = not _results.is_empty()
	if _showing_result:
		text = _results.pop_front()
	elif not _message.is_empty():
		text = _message
		_message = ""
	elif not _unlocks.is_empty():
		achievement = true
		text = tr("U_UNLOCK")+" · "+tr(_unlocks.front()) if _unlocks.size() == 1 else tr("U_UNLOCKED_COUNT") % _unlocks.size()
		_unlocks.clear()
	else:
		hide()
		return
	_showing = true
	show()
	modulate.a = 1.0
	scale = Vector2.ONE
	add_theme_color_override("font_color",GameStyle.HONEY if achievement else GameStyle.INK)
	_transition = create_tween()
	if not reduced:
		modulate.a = 0.0
		_transition.tween_property(self,"modulate:a",1.0,0.12)
	_transition.tween_interval(2.8 if achievement or _showing_result or text.length() > 38 else 1.65)
	if not reduced: _transition.tween_property(self,"modulate:a",0.0,0.22)
	_transition.tween_callback(_done)

func _done() -> void:
	_showing = false
	_next()
