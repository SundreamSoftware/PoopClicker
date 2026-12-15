class_name GameStyle
extends RefCounted

const INK := Color("#fff8e9")
const HONEY := Color("#ffce68")
const MINT := Color("#63e5ca")
const MUTED := Color("#a6c1d5")
const DARK := Color("#0c202a")
const SKY := Color("#223f55")
const CARD := Color("#152d41")

const RAIL := Color("#0e2031")
const LINE := Color("#263e52")
const ATLAS := preload("res://assets/P1_ui/desktop/controls.svg")

static func art(index: int) -> AtlasTexture:
	var texture := AtlasTexture.new()
	texture.atlas = ATLAS
	texture.region = Rect2(index*128,0,128,128)
	texture.filter_clip = true
	return texture

static func frame(padding: int) -> StyleBoxFlat:
	var style := box(RAIL,17,padding,LINE)
	style.shadow_color = Color("#020b1648")
	style.shadow_offset = Vector2(0,4)
	style.shadow_size = 6
	return style

static func box(fill: Color, radius: int = 14, padding: int = 0, border: Color = Color.TRANSPARENT) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.set_corner_radius_all(radius)
	style.corner_detail = 10
	style.set_content_margin_all(padding)
	if border.a > 0:
		style.set_border_width_all(1)
		style.border_color = border
	return style

static func build() -> Theme:
	var theme := Theme.new()
	theme.default_font = load("res://assets/fonts/Nunito_700Bold.ttf") as Font
	theme.default_font_size = 16
	theme.set_color("font_color","Label",INK)
	theme.set_type_variation("Card", "PanelContainer")
	theme.set_stylebox("panel","Card",box(CARD,14,12,Color("#29465b")))
	theme.set_stylebox("panel","PanelContainer",box(DARK,16,12))
	theme.set_stylebox("panel","PopupPanel",box(DARK,16,14))
	theme.set_stylebox("background","ProgressBar",box(Color("#090f1a"),5))
	theme.set_stylebox("fill","ProgressBar",box(MINT,5))
	for pair: Array in [["Button",SKY,INK],["Primary",HONEY,DARK],["Accent",MINT,DARK],["Danger",Color("#ff917d"),DARK],["Nav",Color("#10273a"),MUTED],["Current",Color("#24473f"),HONEY]]:
		var kind: StringName = pair[0]
		var fill: Color = pair[1]
		var ink: Color = pair[2]
		if kind != &"Button": theme.set_type_variation(kind, "Button")
		for state: String in ["normal","hover","pressed","hover_pressed","disabled","focus"]:
			var paint := fill
			if state == "hover": paint = fill.lightened(0.1)
			if state.contains("pressed"): paint = fill.darkened(0.12)
			if state == "disabled": paint = Color("#192e40")
			var style := box(paint, 11, 6)
			if state != "focus" and state != "disabled":
				style.set_border_width_all(1)
				style.border_color = paint.lightened(.08)
				style.border_width_bottom = 2
				style.border_color = paint.darkened(.19) if kind in [&"Primary",&"Accent"] else paint.lightened(.07)
			if kind == &"Nav" and state == "normal":
				style.bg_color = Color.TRANSPARENT
				style.set_border_width_all(0)
			if kind == &"Current" and state != "focus":
				style.bg_color = Color("#203e51") if state == "normal" else Color("#294a5e")
				style.set_border_width_all(1)
				style.border_color = Color("#39637a")
			if kind == &"Nav" or kind == &"Current":
				# Reserve the 44 px hit area on the Button. At 320 logical
				# pixels translated titles need the remaining horizontal room.
				style.content_margin_left = 2
				style.content_margin_right = 2
			if state == "focus":
				style.bg_color = Color.TRANSPARENT
				style.set_border_width_all(2)
				style.border_color = Color("#ffffff99")
			theme.set_stylebox(state,kind,style)
			theme.set_color("font_color" if state == "normal" else "font_" + state + "_color",kind,Color("#93aabd") if state == "disabled" else ink)
		theme.set_constant("h_separation",kind,6)
		theme.set_constant("icon_max_width",kind,24)
	var track := box(Color("#091623"),4)
	track.content_margin_left = 4
	track.content_margin_right = 4
	theme.set_stylebox("scroll","VScrollBar",track)
	for kind: String in ["grabber","grabber_highlight","grabber_pressed"]:
		theme.set_stylebox(kind,"VScrollBar",box(Color("#426075") if kind=="grabber" else MINT,4))
	for kind: String in ["HBoxContainer","VBoxContainer"]:
		theme.set_constant("separation",kind,8)
	return theme

static func offer_clock(remaining_ms: int) -> String:
	var seconds := maxi(0,ceili(remaining_ms/1000.0))
	return "%02d:%02d:%02d"%[seconds/3600,(seconds/60)%60,seconds%60]

static func label(parent: Node, size_px: int = 16, color: Color = INK, center: bool = false) -> Label:
	var item := Label.new()
	item.add_theme_font_size_override("font_size",size_px)
	item.add_theme_color_override("font_color",color)
	item.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if center: item.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	parent.add_child(item)
	return item

static func button(parent: Node, key: String, callback: Callable, variant: StringName = &"") -> Button:
	var item := Button.new()
	item.theme_type_variation = variant
	item.text = key
	item.custom_minimum_size.y = 44
	item.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	item.pressed.connect(callback)
	parent.add_child(item)
	return item

static func picture(parent: Node, path: String = "") -> TextureRect:
	var rect := TextureRect.new()
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if path: rect.texture = GameCatalog.texture(path)
	parent.add_child(rect)
	return rect

static func full(item: Control) -> void:
	item.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

static func expand(item: Control) -> void:
	item.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	item.size_flags_vertical = Control.SIZE_EXPAND_FILL
