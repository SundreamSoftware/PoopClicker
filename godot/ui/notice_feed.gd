class_name NoticeFeed
extends Label
## An input-transparent overlay independent of layout. A result stays readable while achievements
## accumulate, including unlocks emitted in the same frame as the grant.

var _results: Array[String] = []
var _message := ""
var _showing_result := false
var _unlocks: Array[String] = []
var _blocked := false
var _showing := false
var _transition: Tween
var reduced := false
var _field: Control
var _panel: Control

func attach(field: Control, panel: Control) -> void:
	_field = field
	_panel = panel
	for surface: Control in [field,panel]:
		surface.item_rect_changed.connect(_place)
		surface.visibility_changed.connect(_place)
	resized.connect(_center)
	# Label calculates line breaks after width changes. Drop the old
	# minimum height once the new text has been shaped.
	minimum_size_changed.connect(_fit_lines)

func _fit_lines() -> void:
	if visible:
		size.y = get_combined_minimum_size().y
		_center()

func _place() -> void:
	if not visible or not is_instance_valid(_field): return
	var target := _field if _field.is_visible_in_tree() else _panel
	var available := maxf(120.0,target.size.x - 24.0)
	var font := get_theme_font("font")
	var width := font.get_multiline_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,get_theme_font_size("font_size")).x
	size = Vector2(minf(minf(available,490.0),ceilf(width)+38.0),0)
	_center()

func _center() -> void:
	if not visible or not is_instance_valid(_field): return
	var playing := _field.is_visible_in_tree()
	var rect := _field.get_global_rect() if playing else _panel.get_global_rect()
	# The top of the field already reserves a lane for events. The two
	# never run at once. On phone panels, float above the bottom toolbar.
	var offset_y := 52.0 if playing else rect.size.y - size.y - 6.0
	global_position = (rect.position + Vector2((rect.size.x-size.x)*.5,offset_y)).round()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_font_size_override("font_size", 15)
	add_theme_color_override("font_color", GameStyle.INK)
	var bubble := GameStyle.box(Color("#081b2bf5"), 18, 8, Color("#42746e"))
	bubble.content_margin_left = 16
	bubble.content_margin_right = 16
	bubble.shadow_color = Color("#03111d80")
	bubble.shadow_size = 4
	bubble.shadow_offset = Vector2(0,2)
	add_theme_stylebox_override("normal",bubble)
	vertical_alignment = VERTICAL_ALIGNMENT_CENTER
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
		_place()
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
	_place()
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
