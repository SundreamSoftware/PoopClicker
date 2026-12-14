extends TextureRect
## Pose targets follow the cadence. Each channel starts from its last drawn
## value, so a change of tempo never queues poses or swaps a moving face.

const RIG := preload("res://ui/facial_rig.gdshader")
# Measured from the six P4 expressions at 512 px. Angles are in radians.
const BROW := [
	Vector4(0,120,-103,0), Vector4(.05,121,-110,0), Vector4(.64,108,-101,0),
	Vector4(.82,106,-108,.08), Vector4(.97,99,-109,.15), Vector4(1.09,96,-110,.95)
]
const EYES := [
	Vector4(-.022,0,0,0), Vector4(-.126,.04,0,0), Vector4(-.134,.115,.14,0),
	Vector4(-.18,.34,.78,0), Vector4(-1.3,0,.92,.35), Vector4(-1.3,0,1,1)
]
const LIPS := [
	Vector4(49,11,112,-3), Vector4(55,12,113,13), Vector4(72,28,102,19),
	Vector4(83,51,87,-8), Vector4(93,56,85,-11), Vector4(81,66,79,-8)
]

var pose := 1
var brow: Vector4 = BROW[0]
var eyes: Vector4 = EYES[0]
var lips: Vector4 = LIPS[0]
var gaze := Vector2.ZERO
var _material: ShaderMaterial
var _movement: Tween
var _blink: Tween
var _looking := Vector2.ZERO
var _reduced := true

func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	expand_mode = EXPAND_IGNORE_SIZE
	stretch_mode = STRETCH_KEEP_ASPECT_CENTERED
	visibility_changed.connect(_visibility)

func _ready() -> void:
	# Godot enables _process on entry. Static previews have no rig material.
	set_process(false)

func drive(level: int, reduced: bool, look: Vector2, art: Array[Texture2D]) -> void:
	if _reduced != reduced or not texture:
		_reduced = reduced
		pose = level
		if not reduced and not _material:
			_material = ShaderMaterial.new()
			_material.shader = RIG
		material = null if reduced else _material
		texture = art[level-1 if reduced else 0]
		_visibility()
	if reduced:
		if level != pose:
			pose = level
			texture = art[level-1]
		return
	if level != pose:
		var release := level == 1 and pose > 2
		pose = level
		if is_visible_in_tree():
			_move(release)
	if _looking != look:
		_looking = look
		set_process(is_visible_in_tree())

func _visibility() -> void:
	if _movement: _movement.kill()
	if _blink: _blink.kill()
	set_process(false)
	if _reduced or not is_visible_in_tree():
		return
	_brow(BROW[pose-1])
	_eyes(EYES[pose-1])
	_lips(LIPS[pose-1])
	gaze = _looking
	_material.set_shader_parameter("gaze",gaze)
	_material.set_shader_parameter("blink",0.)
	_schedule_blink(false)

func _move(release: bool) -> void:
	if _movement: _movement.kill()
	_movement = create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_movement.tween_method(_brow,brow,BROW[pose-1],.48 if release else .14)
	_movement.tween_method(_eyes,eyes,EYES[pose-1],.53 if release else .16)
	_movement.tween_method(_lips,lips,LIPS[pose-1],.55 if release else .15).set_delay(.05)
	if release and _material.get_shader_parameter("blink") == 0.:
		_schedule_blink(true)

func _schedule_blink(release: bool) -> void:
	if _blink: _blink.kill()
	_blink = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_blink.tween_interval(.19 if release else 4.12)
	_blink.tween_property(_material,"shader_parameter/blink",1.,.075)
	_blink.tween_property(_material,"shader_parameter/blink",0.,.105)
	_blink.tween_callback(_schedule_blink.bind(false))

func _brow(value: Vector4) -> void:
	brow = value
	_material.set_shader_parameter("brow",value)

func _eyes(value: Vector4) -> void:
	eyes = value
	_material.set_shader_parameter("eyes",value)

func _lips(value: Vector4) -> void:
	lips = value
	_material.set_shader_parameter("lips",value)

# Only enabled for tracking a moving golden target and settling back to centre.
func _process(delta: float) -> void:
	gaze = gaze.lerp(_looking,1.-exp(-22.*delta))
	if gaze.distance_squared_to(_looking)<.0025:
		gaze = _looking
		set_process(false)
	_material.set_shader_parameter("gaze",gaze)
