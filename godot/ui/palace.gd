extends Control
## Layers drawn once per layout on top of the original shared palace painting.
const GRADE := preload("res://ui/palace_grade.gdshader")
const GOLD := Color("#F7BE51")
const LIGHT := Color("#FFF3A7")
const SILVER := Color("#B5E4FD")
const STEEL := Color("#375775")
var vault := false

func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)

func dress(painting: TextureRect, world: String) -> void:
	visible = world in ["void_washroom","omni_throne"]
	painting.material = null
	if not visible: return
	vault = world == "void_washroom"
	var grade := ShaderMaterial.new()
	grade.shader = GRADE
	grade.set_shader_parameter("vault",vault)
	painting.material = grade
	queue_redraw()

func _draw() -> void:
	var center := size*.5
	var radius := minf(size.x*.46,size.y*.395)
	if vault:
		_vault(center,radius)
	else:
		_throne(center,radius)

func _vault(center: Vector2, radius: float) -> void:
	draw_circle(center,radius,Color("#081c459e"),true,-1,true)
	draw_arc(center,radius*.92,0,TAU,104,Color("#122536"),radius*.19,true)
	draw_arc(center,radius*.92,0,TAU,104,STEEL,radius*.15,true)
	draw_arc(center,radius*.98,0,TAU,104,SILVER,radius*.023,true)
	draw_arc(center,radius*.85,0,TAU,104,Color("#62eaf8"),radius*.015,true)
	for i: int in 48:
		var dir := Vector2.from_angle(i*TAU/48.)
		if i % 4:
			draw_line(center+dir*radius*.90,center+dir*radius*.94,SILVER,1.6,true)
		else:
			var bolt := center+dir*radius*.92
			draw_circle(bolt,radius*.052,Color("#102636"),true,-1,true)
			draw_circle(bolt,radius*.038,GOLD,true,-1,true)
			draw_circle(bolt-Vector2.ONE*radius*.011,radius*.018,LIGHT,true,-1,true)
	for side: int in [-1,1]:
		var start := center+Vector2(side*radius*.94,0)
		var end := Vector2(size.x if side == 1 else 0.,center.y)
		for y: float in [-.15,.15]:
			var offset := Vector2.DOWN*y*radius
			draw_line(start+offset,end+offset,STEEL,radius*.11,true)
			draw_line(start+offset,end+offset-Vector2(0,1.5),SILVER,radius*.038,true)

func _throne(center: Vector2, radius: float) -> void:
	for i: int in 32:
		var dir := Vector2.from_angle(i*TAU/32.)
		var mid := center+dir*radius*.48
		var side := dir.orthogonal()*radius*.069
		var tip := center+dir*radius*(1.76 if i%2 else 1.28)
		draw_polygon(PackedVector2Array([mid+side,tip,mid-side]),
			PackedColorArray([Color(LIGHT,.42),Color(LIGHT,0),Color(LIGHT,.42)]))
	for s: float in [1.,-1.]:
		draw_set_transform(Vector2(size.x if s < 0 else 0.,0.),0.,Vector2(s,1))
		for i: int in range(7,0,-1):
			var x := i*size.x*.045
			var hem := PackedVector2Array([Vector2.ZERO,Vector2(x,0),Vector2(x*.85,size.y*.13),
				Vector2(x*.56,size.y*.26),Vector2(x*.23,size.y*.36),Vector2(x*.38,size.y*.71),
				Vector2(x*.60,size.y*.91),Vector2(x*.55,size.y),Vector2(0,size.y)])
			draw_colored_polygon(hem,Color("#801438") if i%2 else Color("#430e26"))
			draw_polyline(hem, GOLD if i == 7 else Color("#bd3550"),3.5 if i == 7 else 1.25,true)
		var cord := Vector2(size.x*.075,size.y*.36)
		draw_line(Vector2(0,size.y*.34),cord,GOLD,8,true)
		draw_line(cord,cord+Vector2(0,32),LIGHT,3,true)
		draw_circle(cord+Vector2(0,32),6,GOLD,true,-1,true)
	draw_set_transform(Vector2.ZERO)
	draw_arc(center,radius*.923,-PI*.85,-PI*.15,58,GOLD,radius*.035,true)
	draw_arc(center,radius*.923,-PI*.85,-PI*.15,58,LIGHT,radius*.01,true)
	for i: int in range(-4,5):
		var jewel := center+Vector2.from_angle(i*.26-PI*.5)*radius*.925
		draw_circle(jewel,radius*.047,GOLD,true,-1,true)
		draw_circle(jewel,radius*.035,Color("#bd1d57"),true,-1,true)
		draw_circle(jewel-Vector2.ONE*radius*.012,radius*.012,LIGHT,true,-1,true)
