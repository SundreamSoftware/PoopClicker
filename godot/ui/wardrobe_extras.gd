extends Node2D
## Accessories from both collections. Only the eyewear follows the facial rig.
const FacialRig := preload("res://ui/facial_rig.gd")
const Wardrobe := preload("res://ui/costume.gd")

# Fixed anchors in extras.js include a 40 px border around the 400 px body.
const BORDER := Vector2(40, 40)
const COLLAR := {12:365, 26:369, 37:382, 40:379, 43:380, 44:366}
const HEM := {0:417, 25:418, 29:418, 32:420, 37:420, 38:420, 39:418, 42:420, 43:420}
const PIN_X := {
	4:127, 9:106, 18:122, 25:119, 26:128, 29:125,
	34:123, 35:123, 36:128, 41:118, 42:125, 43:120
}
const PIN_DY := {25:4, 36:10, 42:8}
const ARM_COLORS := [Color("#120f20"), Color("#216093"), Color("#55ddee"), Color("#b9fcff")]
const ARM_WIDTHS := [21.0, 16.0, 7.0, 2.0]

var _front: CanvasItem
var _face: FacialRig
var _origin: Vector2
var _unit: float
var _id: int
var _glasses: Texture2D
var _lens: Texture2D
var _visor: Node2D
var _items: Array[Texture2D] = []
var _rects: Array[Rect2] = []

func _init(front: CanvasItem) -> void:
	_front = front
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

func dress(fit: Dictionary, extras: Array, face: FacialRig) -> void:
	if _face and _face != face:
		clear()
	_face = face
	_id = -1 if fit.get("legacy", false) else str(fit.get("id", "")).trim_prefix("c").to_int()
	_origin = Vector2(fit.face.x, fit.face.y)
	_unit = fit.face.scale
	_glasses = _texture(extras, 0)
	_lens = WardrobeCatalog.texture("visor") if _id == 37 and not _glasses else null
	if _lens and not _visor:
		# The arm ends behind the headset. All removable items go in front.
		_visor = Node2D.new()
		_visor.show_behind_parent = true
		_visor.texture_filter = texture_filter
		_visor.draw.connect(_draw_visor)
		_front.add_child(_visor)
	if _visor:
		_visor.visible = _lens != null
		if _lens:
			_visor.queue_redraw()
	_face.set_wardrobe(true, _glasses != null, fit.face.get("dropEnd", 1.0))
	if _face.anchors_changed.is_connected(_follow):
		_face.anchors_changed.disconnect(_follow)
	if _glasses or _lens:
		_face.anchors_changed.connect(_follow)
	_fit_body(fit, extras)
	queue_redraw()

func clear() -> void:
	if _face:
		if _face.anchors_changed.is_connected(_follow):
			_face.anchors_changed.disconnect(_follow)
		_face.set_wardrobe(false)
		_face = null
	if _visor:
		_visor.hide()
	_glasses = null
	_lens = null
	_items.clear()
	_rects.clear()
	queue_redraw()

func _texture(extras: Array, slot: int) -> Texture2D:
	if slot >= extras.size() or not extras[slot]:
		return null
	if extras[slot] in Wardrobe.ACCESSORY_BOUNDS:
		return Wardrobe.region_for(extras[slot])
	return WardrobeCatalog.texture(extras[slot])

func _follow() -> void:
	if _lens:
		_visor.queue_redraw()
	elif _glasses:
		queue_redraw()

func glasses_rect() -> Rect2:
	if not _glasses:
		return Rect2()
	var focus := _face.eyes.z
	var jaw := _face.lips
	var lip_top := jaw.z - jaw.y - maxf(0.0, jaw.w)
	var width := 390.0 if _id == 0 else 440.0 if _id == 44 else 464.0
	var height := minf(168.0, width * _glasses.get_height() / _glasses.get_width())
	var extent := Vector2(width, height) * (1.0 - 0.14 * focus)
	var center_y := minf(7.0 - 39.0 * focus, lip_top - 5.0 - extent.y * 0.5)
	var center := _origin + Vector2.DOWN * center_y * _unit
	return Rect2(center - extent * _unit * 0.5, extent * _unit)

func _draw() -> void:
	if _glasses:
		draw_texture_rect(_glasses, glasses_rect(), false)
	for i in _items.size():
		draw_texture_rect(_items[i], _rects[i], false)

func _draw_visor() -> void:
	if not _lens:
		return
	var focus := _face.eyes.z
	var jaw := _face.lips
	# The mouth lags the eyes during release. Keep its raised corner clear.
	var lag := maxf(0.0, (jaw.y - 12.0) / 54.0 - focus - 0.11)
	var dy := 7.0 - 49.0 * focus - 0.75 * maxf(0.0, jaw.w) - 56.0 * lag
	var center := _origin + Vector2(110.0 - 10.0 * focus, dy) * _unit
	var extent := Vector2(215.0 - 18.0 * focus, 171.0 - 10.0 * focus) * _unit
	var start := center + Vector2(extent.x * 0.435, -5)
	var finish := Vector2(323, 221)
	for i in ARM_WIDTHS.size():
		var width: float = ARM_WIDTHS[i]
		var color: Color = ARM_COLORS[i]
		_visor.draw_line(start, finish, color, width, true)
		_visor.draw_circle(start, width * 0.5, color, true, -1.0, true)
		_visor.draw_circle(finish, width * 0.5, color, true, -1.0, true)
	_visor.draw_texture_rect(_lens, Rect2(center - extent * 0.5, extent), false)

func _place(item: Texture2D, center: Vector2, extent: Vector2) -> void:
	var corner := (center - extent * 0.5).clamp(Vector2(2, 2), Vector2(478, 478) - extent)
	_items.append(item)
	_rects.append(Rect2(corner - BORDER, extent))

func _place_collection(id: String, item: Texture2D, below_frames: float) -> void:
	# Collection sprites include their transparent padding. Only the two
	# right-hand props can reach the lower rim of glasses on a tall face.
	var rect: Rect2 = Wardrobe.ACCESSORY_BOUNDS[id]
	if id == "coffee_poop" or id == "time_traveller_poop":
		var inset := 17.16 if id == "coffee_poop" else 5.10
		rect.position.y = maxf(rect.position.y, below_frames - BORDER.y - inset)
	_items.append(item)
	_rects.append(rect)


func _fit_body(fit: Dictionary, extras: Array) -> void:
	var neck := _texture(extras, 1)
	var pin := _texture(extras, 2)
	var drink := _texture(extras, 3)
	# Release previous regions after acquiring the next ones so their shared
	# atlas stays loaded when changing accessories.
	_items.clear()
	_rects.clear()
	# Reserve the widest opening of the jaw even at rest. The lower items
	# stay on the clothing through every tap and are fitted only on dress.
	var ref_y := 232.0
	if _id == 26:
		ref_y = 220.0
	elif _id:
		ref_y = fit.rect[3] * 0.583 + maxf(fit.rect[1], 0.0)
	var torso := minf(355.0, ref_y + 117.0)
	var below_frames := _origin.y + BORDER.y + 91.0 * _unit + 4.0
	if neck:
		var home: float = COLLAR.get(_id, torso + 24 if _id else 365)
		var hem: float = HEM.get(_id, 424.0)
		var below_jaw := _origin.y + BORDER.y + 146.0 * _unit + 5.0
		var width := 168.0 if _id else 149.0
		var height := minf(88.0 if _id else 82.0, hem - below_jaw)
		var extent := neck.get_size() * minf(width / neck.get_width(), height / neck.get_height())
		var cy := clampf(home, below_jaw + extent.y * 0.5, hem - extent.y * 0.5)
		_place(neck, Vector2(240, cy), extent)
	if pin and extras[2] in Wardrobe.ACCESSORY_BOUNDS:
		_place_collection(extras[2], pin, below_frames)
	elif pin:
		var px: float = PIN_X.get(_id, 114 if _id else 127)
		var py: float = torso + 21.0 + PIN_DY.get(_id, 0)
		var extent := pin.get_size() * ((60.0 if _id else 55.0) / maxf(pin.get_width(), pin.get_height()))
		_place(pin, Vector2(px, maxf(py, below_frames + extent.y * 0.5)), extent)
	if drink and extras[3] in Wardrobe.ACCESSORY_BOUNDS:
		_place_collection(extras[3], drink, below_frames)
	elif drink:
		var extent := drink.get_size() * minf(110.0 / drink.get_width(), 120.0 / drink.get_height())
		var cy := maxf(ref_y + 149.0, below_frames + extent.y * 0.5)
		_place(drink, Vector2(389 if _id else 383, cy), extent)
