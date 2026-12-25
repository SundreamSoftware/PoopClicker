extends PanelEntry
## The price always starts at the same offset from the top of a row. A new
## level, a translated tip or a MAX quote can wrap without moving the button.
const ART := preload("res://ui/panels/generators.svg")
const SLOT := {
	"plunger_intern":0, "fiber_farmer":1, "bathroom_bard":2, "portapotty_fleet":3,
	"sewer_syndicate":4, "chili_refinery":5, "office_toilet_network":6, "luxury_bidet_lab":7,
	"space_station_loo":8, "quantum_septic":9, "temporal_restroom":10, "galactic_septic_tank":11,
	"black_hole_plumber":12, "multiverse_bidet_network":13, "chrono_toilet":14,
	"reality_recycling_plant":15, "cosmic_colon_collider":16, "universal_brown_matter_reactor":17,
	"infinite_bathroom_bureaucracy":18, "toilet_singularity":19, "omniversal_sewer":20,
	"final_flush_foundry":21, "siphon":8, "turbine":10, "conduit":15, "aqueduct":19,
	"era_leaves":1, "era_canals":4, "era_cooper":3, "era_faience":7, "era_plumber":0, "era_steam":21,
}
var emblem := VBoxContainer.new()
var mark := TextureRect.new()
var rank := Label.new()
var advice := Label.new()
var title := ""
var last_level := -1
var flash: Tween


static func glyph(slot: int) -> AtlasTexture:
	var texture := AtlasTexture.new()
	texture.atlas = ART
	texture.region = Rect2((slot % 6) * 128, floori(slot / 6.0) * 128, 128, 128)
	texture.filter_clip = true
	return texture


func _init(id: String, caption: String, callback: Callable) -> void:
	super(caption)
	title = caption
	column.size_flags_vertical = SIZE_SHRINK_BEGIN
	column.custom_minimum_size.y = 68
	emblem.size_flags_vertical = SIZE_SHRINK_BEGIN
	emblem.add_theme_constant_override("separation",1)
	line.add_child(emblem)
	line.move_child(emblem,0)
	mark.texture = EraArt.generator_icon(id)
	if mark.texture == null: mark.texture = glyph(SLOT.get(id, 22))
	mark.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	mark.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	mark.custom_minimum_size = Vector2(54,50)
	mark.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	mark.mouse_filter = MOUSE_FILTER_IGNORE
	emblem.add_child(mark)
	emblem.add_child(rank)
	var price := VBoxContainer.new()
	price.size_flags_vertical = SIZE_SHRINK_BEGIN
	price.add_theme_constant_override("separation",5)
	line.add_child(price)
	button(callback)
	action.reparent(price)
	action.add_theme_constant_override("icon_max_width", 21)
	price.add_child(advice)
	for label: Label in [rank, advice]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.mouse_filter = MOUSE_FILTER_IGNORE
		label.add_theme_font_size_override("font_size",12)
		label.add_theme_color_override("font_color", MINT if label == advice else MUTED)
	advice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	resized.connect(_fit)
	_fit()


func _fit() -> void:
	# Leave more space for the translated title on portrait screens.
	mark.custom_minimum_size = Vector2(54,50) if size.x >= 365 else Vector2(36,36)
	action.custom_minimum_size.x = 110 if size.x >= 420 else 92
	action.add_theme_font_size_override("font_size",16 if size.x >= 420 else 14)
	heading.text = title if emblem.visible else title + " · " + rank.text


func display(level: int, available: bool, tag: String, reduced: bool) -> void:
	advice.text = tag
	advice.visible = not tag.is_empty()
	rank.text = tr("P_level") % level
	action.accessibility_name = "%s · %s · %s" % [title, rank.text, action.text]
	mark.modulate = Color.WHITE if available else Color(.73,.79,.87,.76)
	heading.add_theme_color_override("font_color",INK if available else MUTED)
	_fit()
	if last_level >= 0 and level > last_level and not reduced:
		if flash: flash.kill()
		heading.modulate = MINT
		flash = create_tween()
		flash.tween_property(heading,"modulate",Color.WHITE,.45)
	last_level = level
