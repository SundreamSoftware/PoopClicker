class_name CostumePortrait
extends Control
## Body coordinates share a 512-unit stage. A single rig drives thumbnails and play.
const Wardrobe := preload("res://ui/costume.gd")
const Energy := preload("res://ui/energy.gd")
const CLEAN_RIM := preload("res://ui/clean_rim.gdshader")
# The ten hard-cut sprites have white residue in the ink line. The five
# original soft-alpha materials and all thumbnails already have clean edges.
const RIM_INK := {
	"basic": "240901", "cosmic": "150239", "diamond": "032553", "gold": "6f3102",
	"lava": "150101", "obsidian": "020210", "ooze": "090d02", "pink": "57021b",
	"stone": "090a09", "wood": "471701",
}
const BLINK := preload("res://ui/blink.gdshader")

# Left, top, width and height of each opaque silhouette in the square, aspect-fit
# source frame. Includes the blank bars around the five landscape originals.
const CONTOURS := {
	"basic": Rect2(.083,.037,.833,.894),
	"black_crystal": Rect2(.183,.191,.637,.617),
	"cosmic": Rect2(.066,.053,.870,.880),
	"diamond": Rect2(.069,.052,.860,.872),
	"emerald": Rect2(.208,.181,.605,.635),
	"gold": Rect2(.075,.071,.855,.848),
	"lava": Rect2(.067,.027,.869,.931),
	"obsidian": Rect2(.081,.057,.846,.864),
	"ooze": Rect2(.052,.041,.895,.889),
	"pearl": Rect2(.196,.188,.614,.626),
	"pink": Rect2(.074,.033,.856,.899),
	"rainbow": Rect2(.193,.181,.617,.640),
	"stone": Rect2(.035,.045,.931,.904),
	"strawberry_jam": Rect2(.197,.191,.611,.617),
	"wood": Rect2(.081,.067,.846,.850),
}

var body: TextureRect
var face: TextureRect
var aura := Energy.new()
var costume := Wardrobe.new()
var stage := Control.new()
var current_id := ""
var idle: Tween
var rim: ShaderMaterial
var eyelids: ShaderMaterial
var idle_allowed := false

func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	stage.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(stage)
	stage.size = Vector2.ONE * 512
	stage.pivot_offset = Vector2(256,475)
	stage.add_child(aura)
	aura.hide()
	body = GameStyle.picture(stage)
	body.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	stage.add_child(costume)
	face = GameStyle.picture(stage)
	face.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	face.size = Vector2(374,249)
	face.position = Vector2(69,147)
	resized.connect(_fit)
	visibility_changed.connect(_motion)

func _fit() -> void:
	var diameter := minf(size.x,size.y)
	var ratio := diameter / 512.0
	scale = Vector2.ONE * ratio
	pivot_offset = Vector2.ZERO
	stage.position = (size / maxf(.001,ratio) - Vector2.ONE * 512) * .5

func dress(id: String, thumbnail: bool = false) -> void:
	current_id = id
	var texture_id := GameCatalog.material(id)
	var path := "P4_skins/_thumbnails/%s_192.png" if thumbnail else "P4_skins/%s.png"
	body.texture = GameCatalog.texture(path % texture_id)
	if not thumbnail and texture_id in RIM_INK:
		if not rim:
			rim = ShaderMaterial.new()
			rim.shader = CLEAN_RIM
		rim.set_shader_parameter("ink", Color(RIM_INK[texture_id]))
		body.material = rim
	else:
		body.material = null
	var contour: Rect2 = CONTOURS.get(texture_id,CONTOURS.basic)
	var diameter := 442.0 / contour.size.y
	body.size = Vector2.ONE * diameter
	body.position = Vector2(256,475) - Vector2(contour.get_center().x,contour.end.y) * diameter
	body.self_modulate = costume.dress(id)
	aura.tint(texture_id,body.self_modulate)

func animate(level: int, reduced: bool) -> void:
	var active := level >= 4 and not reduced
	if active and (not aura.visible or aura.overdrive != (level == 6)):
		aura.overdrive = level == 6
		aura.queue_redraw()
	aura.visible = active
	var enable := level == 1 and not reduced
	if enable != idle_allowed:
		idle_allowed = enable
		_motion()

func _motion() -> void:
	if idle:
		idle.kill()
		idle = null
	stage.scale = Vector2.ONE
	face.material = null
	if not idle_allowed or not is_visible_in_tree() or not is_inside_tree():
		return
	if not eyelids:
		eyelids = ShaderMaterial.new()
		eyelids.shader = BLINK
	eyelids.set_shader_parameter("closed",0.0)
	face.material = eyelids
	idle = create_tween().set_loops().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	idle.tween_property(stage,"scale",Vector2(.992,1.017),1.95)
	idle.tween_property(stage,"scale",Vector2.ONE,2.1)
	idle.tween_property(eyelids,"shader_parameter/closed",1.,.075)
	idle.tween_property(eyelids,"shader_parameter/closed",0.,.11)

static func preview(row: PanelEntry, id: String) -> void:
	var toggle := Button.new()
	toggle.custom_minimum_size = Vector2(54,58)
	toggle.size_flags_vertical = SIZE_SHRINK_CENTER
	toggle.toggle_mode = true
	toggle.tooltip_text = row.tr("U_SKIN_PREVIEW") % row.heading.text
	toggle.accessibility_name = toggle.tooltip_text
	toggle.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	row.line.add_child(toggle)
	row.line.move_child(toggle,0)
	_mount(toggle,id,46,true)
	var zoom := GameStyle.label(toggle,15,GameStyle.MINT)
	zoom.text = "+"
	zoom.position = Vector2(41,37)
	var enlarged := PanelContainer.new()
	enlarged.custom_minimum_size.y = 182
	enlarged.mouse_filter = MOUSE_FILTER_IGNORE
	enlarged.hide()
	row.add_sibling(enlarged)
	toggle.toggled.connect(func(open: bool) -> void:
		zoom.text = "−" if open else "+"
		enlarged.visible = open
		if not open:
			for child: Node in enlarged.get_children():
				enlarged.remove_child(child)
				child.queue_free()
			return
		var frame := Control.new()
		frame.mouse_filter = MOUSE_FILTER_IGNORE
		enlarged.add_child(frame)
		_mount(frame,id,144,false)
		var scroll := row.get_parent().get_parent() as ScrollContainer
		if scroll: _reveal.call_deferred(scroll,enlarged)
	)

static func _reveal(scroll: ScrollContainer, enlarged: PanelContainer) -> void:
	if is_instance_valid(scroll) and is_instance_valid(enlarged) and enlarged.is_visible_in_tree():
		scroll.ensure_control_visible(enlarged)

static func _mount(parent: Control, id: String, diameter: int, thumbnail: bool) -> void:
	var portrait := CostumePortrait.new()
	parent.add_child(portrait)
	portrait.size = Vector2.ONE * diameter
	portrait.set_anchors_preset(PRESET_CENTER,true)
	portrait.position = (parent.size - portrait.size) * .5 + Vector2.DOWN * diameter * .05
	portrait.dress(id,thumbnail)
	portrait.face.texture = GameCatalog.texture("P4_expressions/expr_01.png")
