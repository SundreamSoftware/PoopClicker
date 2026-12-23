class_name CostumePortrait
extends Control
## Body coordinates share a 512-unit stage. A single rig drives thumbnails and play.
const Wardrobe := preload("res://ui/costume.gd")
const WardrobeExtras := preload("res://ui/wardrobe_extras.gd")
const PROFILES := preload("res://assets/wardrobe/profiles.png")
const FIT := preload("res://ui/wardrobe_skin.gdshader")
const Energy := preload("res://ui/energy.gd")
const CLEAN_RIM := preload("res://ui/clean_rim.gdshader")
const COLLECTION_FIT := preload("res://ui/collection_fit.gdshader")
const COLLAR_FRONT := preload("res://ui/collar_front.gdshader")
const FacialRig := preload("res://ui/facial_rig.gd")
# Most brims cover the top quarter of the body. Align the cut inside the
# opaque band even on the thin headset, open rings and asymmetric top hats.
const HAT_CUT := {
	"gamer_poop": .15, "multiverse_poop": .32, "toilet_tycoon": .21,
	"vampire_poop": .21, "santa_poop": .21,
}
const BASE := Rect2(29,3,342,392)
const CLOTHED := Rect2(40,11,320,334)
# Match the lining types in collar_fit.gdshaderinc. A raised shoulder can
# use the painted edge directly or tuck a separate lining behind the cheek.
enum Lining { NONE, CAPE, SEAL, HOOD, BOX }
const LININGS := {
	"vampire_poop": Lining.CAPE, "nuclear_poop": Lining.SEAL,
	"gamer_poop": Lining.HOOD, "schrodingers_poop": Lining.BOX,
}
# Width added per side, shoulder rise and correction for uneven inner seams.
const WRAPPED_COLLARS := {
	"void_poop": Vector3(14, 26, 0),
	"ceo_poop": Vector3(19, 26, 0),
	"gamer_poop": Vector3(24, 18, 0),
	"holographic_poop": Vector3(22, 23, -3),
	"schrodingers_poop": Vector3(24, 16, 0),
}

var body: TextureRect
var face := FacialRig.new()
var aura := Energy.new()
var costume := Wardrobe.new()
var accessory := Wardrobe.new()
var stage := Control.new()
var current_id := ""
var idle: Tween
var rim: ShaderMaterial
var _collar: ShaderMaterial
var idle_allowed := false
var look: Array = []
var extras: WardrobeExtras
var _frame := Node2D.new()
var _rear: TextureRect
var _fitted: TextureRect
var _front: TextureRect
var _cutout: ShaderMaterial

func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	stage.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(stage)
	stage.size = Vector2.ONE * 512
	stage.pivot_offset = Vector2(256,475)
	stage.add_child(aura)
	aura.hide()
	# Keep both renderers in the integer art frame. Scaling a TextureRect's
	# position and size separately snaps the dressed and bare skins differently.
	var body_frame := Node2D.new()
	stage.add_child(body_frame)
	body_frame.position = Wardrobe.ORIGIN
	body_frame.scale = Vector2.ONE * Wardrobe.FACTOR
	body = GameStyle.picture(body_frame)
	body.stretch_mode = TextureRect.STRETCH_SCALE
	body.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	stage.add_child(costume)
	stage.add_child(_frame)
	_frame.add_child(face)
	stage.add_child(accessory)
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

func _create_layers() -> void:
	# Keep the same live rig in the tree. Reparenting it mid-tap restarts its tween.
	_rear = GameStyle.picture(_frame)
	_fitted = GameStyle.picture(_frame)
	_frame.move_child(_rear, 0)
	_frame.move_child(_fitted, 1)
	_front = GameStyle.picture(_frame)
	for layer: TextureRect in [_rear, _fitted, _front]:
		layer.size = Vector2(400, 400)
		layer.stretch_mode = TextureRect.STRETCH_SCALE
		layer.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	extras = WardrobeExtras.new(_front)
	_frame.add_child(extras)
	_cutout = ShaderMaterial.new()
	_cutout.shader = FIT


static func _region(skin: AtlasTexture) -> Vector4:
	var size := skin.atlas.get_size()
	return Vector4(skin.region.position.x, skin.region.position.y, skin.region.size.x, skin.region.size.y) / Vector4(size.x,size.y,size.x,size.y)


func _fit_body(skin: Texture2D, fit: Dictionary) -> void:
	if not fit.id:
		_cutout.set_shader_parameter("skin", null)
		_fitted.material = null
		_fitted.texture = skin
		_fitted.position = Vector2(33, 9)
		_fitted.size = Vector2(334, 381)
		return
	var number := str(fit.id).trim_prefix("c")
	var rect: Array = fit.rect
	if skin is AtlasTexture:
		_cutout.set_shader_parameter("skin", skin.atlas)
		_cutout.set_shader_parameter("region", _region(skin))
		_cutout.set_shader_parameter("profile_index", -1)
	else:
		var index: int = GameCatalog.load_data().P4_COLLECTION_SKIN_IDS.find(current_id)
		_cutout.set_shader_parameter("skin", skin)
		_cutout.set_shader_parameter("profile_index", WardrobeCatalog.NEW_SKIN_COUNT + index)
		_cutout.set_shader_parameter("profile_table", PROFILES)
	_cutout.set_shader_parameter("bounds", Vector4(rect[0], rect[1], rect[2], rect[3]))
	_cutout.set_shader_parameter("costume", int(number))
	_fitted.texture = WardrobeCatalog.texture("m" + number)
	_fitted.size = Vector2(400, 400)
	_fitted.position = Vector2.ZERO
	_fitted.material = _cutout


func dress_look(selection: Array) -> void:
	if not extras:
		_create_layers()
	look = selection.duplicate()
	current_id = look[0]
	body.material = null
	body.hide()
	costume.hide()
	accessory.hide()
	_frame.scale = Vector2.ONE * Wardrobe.FACTOR
	_frame.position = Wardrobe.ORIGIN
	_front.material = null
	var outfit: String = look[1]
	var original: bool = current_id in GameCatalog.load_data().P4_COLLECTION_SKIN_IDS
	var texture_id := GameCatalog.material(current_id) if original else current_id
	var skin: Texture2D = GameCatalog.texture("P4_skins/%s.png" % texture_id) if original else WardrobeCatalog.texture(current_id)
	var fit := {"id":"", "face":WardrobeCatalog.DATA.data.defaultFace}
	var clothed := outfit != "" and outfit != "corny_poop"
	if outfit in WardrobeCatalog.DATA.data.items:
		fit = WardrobeCatalog.items()[outfit]
		_front.texture = WardrobeCatalog.texture(outfit)
	else:
		_front.texture = Wardrobe.region_for(outfit)
	_rear.texture = WardrobeCatalog.texture(fit.rear) if fit.has("rear") else null
	if (clothed and outfit in Wardrobe.TILES) or (not clothed and original):
		# Legacy clothes need their own hat cut, cheek contour and contact shadow.
		_collection_body(_fitted, _front, _front.texture, skin, outfit, clothed, false)
		if clothed:
			fit = {"id":outfit, "legacy":true, "face":_collection_face(outfit),
				"rect":[CLOTHED.position.x,CLOTHED.position.y,CLOTHED.size.x,CLOTHED.size.y]}
		_cutout.set_shader_parameter("skin", null)
	else:
		_collar = null
		_fit_body(skin, fit)
	face.size = Vector2(512, 1024.0/3.0) * fit.face.scale
	face.position = Vector2(fit.face.x, fit.face.y) - face.size * 0.5
	if not face.texture:
		face.texture = GameCatalog.texture("P4_expressions/expr_01.png")
	extras.dress(fit, look.slice(2), face)
	aura.tint(texture_id,Color.WHITE)


func _restore_legacy() -> void:
	look = []
	extras.clear()
	_rear.texture = null
	_front.texture = null
	_front.material = null
	_collar = null
	_fitted.texture = null
	_fitted.material = null
	_cutout.set_shader_parameter("skin", null)
	_frame.scale = Vector2.ONE
	_frame.position = Vector2.ZERO
	face.size = Vector2(374,249)
	face.position = Vector2(69,147)
	body.show()
	costume.show()
	accessory.show()


func _fit_collar(style: String, target: TextureRect, garment: CanvasItem, sprite: AtlasTexture, pattern: Texture2D) -> void:
	if not _collar:
		_collar = ShaderMaterial.new()
		_collar.shader = COLLECTION_FIT
		_collar.set_shader_parameter("bounds", Vector4(CLOTHED.position.x, CLOTHED.position.y, CLOTHED.size.x, CLOTHED.size.y))
		_collar.set_shader_parameter("profile_table", PROFILES)
	var sheet := sprite.atlas
	var uv := sprite.region.position / sheet.get_size()
	var shoulder: Vector3 = WRAPPED_COLLARS.get(style, Vector3.ZERO)
	var profile: int = LININGS.get(style, Lining.NONE)
	_collar.set_shader_parameter("garment", sheet)
	_collar.set_shader_parameter("cell", Vector4(uv.x, uv.y, 1.0 / sheet.get_width(), 1.0 / sheet.get_height()))
	_collar.set_shader_parameter("collar_type", profile)
	_collar.set_shader_parameter("shoulder", shoulder)
	# Clip inside the brim without moving or resizing the texture rectangle.
	# Otherwise the pixel-snapped origin changes for every hat height.
	var height := target.texture.get_height()
	_collar.set_shader_parameter("hat_cut", floorf(height * HAT_CUT.get(style, .25)) / height)
	if pattern is AtlasTexture:
		_collar.set_shader_parameter("profile_index", int(current_id.trim_prefix("s")) - 1)
		_collar.set_shader_parameter("pattern", pattern.atlas)
		_collar.set_shader_parameter("pattern_region", _region(pattern))
		_collar.set_shader_parameter("pattern_size", Vector3(334,381,334))
	else:
		var ids: Array = GameCatalog.load_data().P4_COLLECTION_SKIN_IDS
		# A standalone costume card uses the classic body as its mannequin.
		var index := maxi(0,ids.find(current_id))
		_collar.set_shader_parameter("profile_index", WardrobeCatalog.NEW_SKIN_COUNT + ids.size() + index)
		_collar.set_shader_parameter("pattern", pattern)
		_collar.set_shader_parameter("pattern_region", Vector4(0,0,1,1))
		_collar.set_shader_parameter("pattern_size", Vector3(320,320,BASE.size.x))
	target.material = _collar
	if profile == Lining.NONE and shoulder == Vector3.ZERO:
		garment.material = null
		return
	var front := garment.material as ShaderMaterial
	if not front:
		front = ShaderMaterial.new()
		front.shader = COLLAR_FRONT
		garment.material = front
	front.set_shader_parameter("collar_type", profile)
	front.set_shader_parameter("shoulder", shoulder)


func _collection_body(target: TextureRect, front: CanvasItem, sprite: AtlasTexture, skin: Texture2D,
		style: String, suited: bool, thumbnail: bool) -> void:
	var bounds := CLOTHED if suited else BASE
	var pattern := skin
	if suited and skin is AtlasTexture:
		skin = GameCatalog.texture("P4_skins/basic.png")
	target.texture = skin
	target.size = bounds.size
	target.position = bounds.position
	if suited:
		_fit_collar(style, target, front, sprite, pattern)
	else:
		_collar = null
		front.material = null
		if not thumbnail and not rim:
			rim = ShaderMaterial.new()
			rim.shader = CLEAN_RIM
		target.material = null if thumbnail else rim


static func _collection_face(style: String) -> Dictionary:
	if style == "gamer_poop":
		return {"x":200, "y":222, "scale":.38}
	return {"x":200, "y":216, "scale":.44}


func dress(id: String, thumbnail: bool = false, outfit: String = "", extra: String = "") -> void:
	if not look.is_empty(): _restore_legacy()
	current_id = id
	var texture_id := GameCatalog.material(id)
	var path := "P4_skins/_thumbnails/%s_192.png" if thumbnail else "P4_skins/%s.png"
	var skin := GameCatalog.texture(path % texture_id)
	var style := outfit if outfit else id
	costume.dress(style)
	accessory.dress(extra if extra != style else "")
	# Individual kernels use the full skin outline and its normal facial rig.
	var suited := costume.sprite != null and style not in SkinPerks.ACCESSORIES and style != "corny_poop"
	_collection_body(body, costume, costume.sprite, skin, style, suited, thumbnail)
	var layout: Dictionary = _collection_face(style) if suited else WardrobeCatalog.DATA.data.defaultFace
	face.size = Vector2(512, 1024.0/3.0) * layout.scale * Wardrobe.FACTOR
	face.position = Wardrobe.ORIGIN + Vector2(layout.x,layout.y) * Wardrobe.FACTOR - face.size * .5
	aura.tint(texture_id,Color.WHITE)

func animate(level: int, reduced: bool, frenzy_ms: int) -> void:
	var active := frenzy_ms > 0 and not reduced
	if active:
		aura.modulate.a = smoothstep(0.,520.,frenzy_ms)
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
	if not is_visible_in_tree() or not idle_allowed:
		stage.scale = Vector2.ONE
		return
	idle = create_tween().set_loops().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	idle.tween_property(stage,"scale",Vector2(.992,1.017),1.95)
	idle.tween_property(stage,"scale",Vector2.ONE,2.1)

static func preview(row: PanelEntry, id: String, outfit: String = "", extra: String = "", selection: Array = []) -> void:
	var toggle := Button.new()
	toggle.custom_minimum_size = Vector2(54,58)
	toggle.size_flags_vertical = SIZE_SHRINK_CENTER
	toggle.toggle_mode = true
	toggle.tooltip_text = row.tr("U_SKIN_PREVIEW") % row.heading.text
	toggle.accessibility_name = toggle.tooltip_text
	toggle.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	row.line.add_child(toggle)
	row.line.move_child(toggle,0)
	_mount(toggle,id,46,true,outfit,extra,selection)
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
		_mount(frame,id,144,false,outfit,extra,selection)
		var scroll := row.get_parent().get_parent() as ScrollContainer
		if scroll: _reveal.call_deferred(scroll,enlarged)
	)

static func _reveal(scroll: ScrollContainer, enlarged: PanelContainer) -> void:
	if is_instance_valid(scroll) and is_instance_valid(enlarged) and enlarged.is_visible_in_tree():
		scroll.ensure_control_visible(enlarged)

static func _mount(parent: Control, id: String, diameter: int, thumbnail: bool, outfit: String, extra: String, selection: Array) -> void:
	var portrait := CostumePortrait.new()
	parent.add_child(portrait)
	portrait.size = Vector2.ONE * diameter
	portrait.set_anchors_preset(PRESET_CENTER,true)
	portrait.position = (parent.size - portrait.size) * .5 + Vector2.DOWN * diameter * .05
	if not selection.is_empty() and selection[0]:
		portrait.dress_look(selection)
		return
	portrait.dress(id,thumbnail,outfit,extra)
	portrait.face.texture = GameCatalog.texture("P4_expressions/expr_01.png")
