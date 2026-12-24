class_name PanelEntry extends PanelContainer
## A flexible list row. Only the text column expands, so buttons stay reachable on phones.

const MINT := GameStyle.MINT
const HONEY := GameStyle.HONEY
const MUTED := GameStyle.MUTED
const INK := GameStyle.INK

var heading := Label.new()
var detail := Label.new()
var note := Label.new()
var action: Button
var meter: ProgressBar
var line := HBoxContainer.new()
var column := VBoxContainer.new()


func _init(title: String, description: String = "", picture: Texture2D = null) -> void:
	theme_type_variation = &"Card"
	add_child(line)
	line.add_theme_constant_override("separation", 9)
	if picture != null:
		var thumbnail := TextureRect.new()
		thumbnail.custom_minimum_size = Vector2(44, 44)
		thumbnail.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		thumbnail.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		thumbnail.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		thumbnail.texture = picture
		line.add_child(thumbnail)
	column.size_flags_horizontal = SIZE_EXPAND_FILL
	column.size_flags_vertical = SIZE_SHRINK_CENTER
	column.add_theme_constant_override("separation", 3)
	line.add_child(column)
	for label: Label in [heading, detail, note]:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		column.add_child(label)
	heading.text = title
	detail.add_theme_color_override("font_color", MUTED)
	detail.add_theme_font_size_override("font_size", 14)
	describe(description)
	note.add_theme_font_size_override("font_size", 13)
	note.hide()


func describe(value: String) -> void:
	detail.text = value
	detail.visible = not value.is_empty()


func highlight(value: String, color: Color = HONEY) -> void:
	note.text = value
	note.visible = not value.is_empty()
	note.add_theme_color_override("font_color", color)


func button(callback: Callable, caption: String = "", variant: StringName = &"Primary") -> Button:
	action = Button.new()
	action.theme_type_variation = variant
	action.custom_minimum_size = Vector2(92, 45)
	action.size_flags_vertical = SIZE_SHRINK_CENTER
	action.add_theme_font_size_override("font_size", 14)
	action.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	action.pressed.connect(callback)
	action.text = caption
	line.add_child(action)
	return action


func progress(ratio: float) -> void:
	if not meter:
		meter = ProgressBar.new()
		meter.show_percentage = false
		meter.max_value = 1.0
		meter.step = 0.001
		meter.custom_minimum_size.y = 7
		for style: String in ["background", "fill"]:
			var box := StyleBoxFlat.new()
			box.bg_color = MINT if style == "fill" else Color("#0b2031")
			box.set_corner_radius_all(4)
			meter.add_theme_stylebox_override(style, box)
		column.add_child(meter)
	meter.value = clampf(ratio, 0.0, 1.0)
