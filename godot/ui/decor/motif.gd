extends Control
## Artwork is authored on a 100 × 100 grid. The same antialiased vector
## surfaces are used both on the stage and in the inventory.
const EDGE := Color("20152c")
const GOLD := Color("f6ae33")
const IVORY := Color("fff3bc")
const INK := Color("272337")
const SKY := Color("7edaff")
const MINT := Color("44ebbe")
const RUBY := Color("ec355e")
const VIOLET := Color("ad85ff")
const COLORS := {"amber":GOLD, "jade":MINT, "rose":Color("ff6393"), "sky":SKY}
const THEMES := {
	"sunrise":[Color("ff9643"),Color("ffe480")],
	"midnight":[Color("4435a5"),Color("6eb5ff")],
	"aurora":[Color("25e2ac"),Color("9154f3")],
	"sunset":[Color("ee456a"),Color("fd9735")],
	"starlight":[Color("237ed5"),Color("ffe6af")],
	"blossom":[Color("ed538e"),Color("ffebdc")],
}
static var _halo: GradientTexture2D
var kind := ""
var tone := GOLD
var variant := 0

func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)

func dress(id: String, alt: int = 0) -> void:
	kind = id.get_slice("_",0)
	tone = COLORS.get(id.get_slice("_",1), GOLD)
	variant = alt
	queue_redraw()

func _draw() -> void:
	var factor := minf(size.x,size.y) / 100.
	if factor <= 0.0:
		return
	draw_set_transform(size*.5 - Vector2.ONE*factor*50.,0.,Vector2.ONE*factor)
	paint()

func glow(at: Vector2, radius: float, color: Color) -> void:
	if not _halo:
		_halo = GradientTexture2D.new()
		_halo.width = 128
		_halo.height = 128
		_halo.fill = GradientTexture2D.FILL_RADIAL
		_halo.fill_from = Vector2(.5,.5)
		_halo.fill_to = Vector2(.5,0)
		var stops := Gradient.new()
		stops.offsets = [0.,.26,.60,1.]
		stops.colors = [Color.WHITE,Color(1,1,1,.65),Color(1,1,1,.18),Color(1,1,1,0)]
		_halo.gradient = stops
	draw_texture_rect(_halo,Rect2(at-Vector2.ONE*radius,Vector2.ONE*radius*2.),false,color)

func star(at: Vector2, radius: float, color: Color = IVORY, count: int = 4) -> void:
	var points := PackedVector2Array()
	for i: int in count*2:
		points.append(at + Vector2.from_angle(PI*i/count-PI*.5) * radius * (1. if i%2 == 0 else .30))
	draw_colored_polygon(points,color)

func path(points: PackedVector2Array, color: Color, width: float = 3.) -> void:
	draw_polyline(points,color,width,true)

func shape(points: PackedVector2Array, color: Color, border: Color = EDGE, width: float = 2.8) -> void:
	draw_colored_polygon(points,color)
	if width > 0.:
		var outer := points.duplicate()
		outer.append(outer[0])
		path(outer,border,width)

func dot(at: Vector2, radius: float, color: Color) -> void:
	draw_circle(at,radius,color,true,-1,true)

func oval(at: Vector2, radii: Vector2, color: Color, border: Color = EDGE, width: float = 0.) -> void:
	var points := PackedVector2Array()
	for i: int in 32:
		points.append(at + Vector2.from_angle(i*TAU/32.)*radii)
	shape(points,color,border,width)

func rim(at: Vector2, radius: float, color: Color, width: float) -> void:
	draw_circle(at,radius,color,false,width,true)

func arc(at: Vector2, radius: float, start: float, end: float, color: Color, width: float) -> void:
	draw_arc(at,radius,start,end,28,color,width,true)

func orb(at: Vector2, radius: float, color: Color) -> void:
	dot(at,radius+1.4,EDGE)
	dot(at,radius,color.darkened(.44))
	dot(at-Vector2(0,.15)*radius,radius*.85,color)
	dot(at-Vector2(.23,.44)*radius,radius*.30,color.lightened(.7))

func band(x: float, y: float, w: float, h: float, color: Color) -> void:
	var box := Rect2(x,y,w,h)
	draw_rect(box,color.darkened(.42))
	draw_rect(Rect2(x,y,w,h*.66),color)
	draw_line(Vector2(x+2,y+2),Vector2(x+w-2,y+2),color.lightened(.53),1.6,true)
	draw_rect(box,EDGE,false,2.,true)

func jewel(at: Vector2, w: float, h: float, color: Color) -> void:
	var top := at+Vector2.UP*h
	var low := at+Vector2.DOWN*h
	var left := at+Vector2.LEFT*w
	var right := at+Vector2.RIGHT*w
	shape([top,left,low,right],color.darkened(.42))
	draw_colored_polygon([top,left,at],color.lightened(.65))
	draw_colored_polygon([top,at,right],color)
	draw_colored_polygon([at,left,low],color.darkened(.15))

func paint() -> void:
	if not THEMES.has(kind):
		return
	var shades: Array = THEMES[kind]
	var a: Color = shades[0]
	var b: Color = shades[1]
	var at := Vector2(50,50)
	glow(at,50.,Color(a,.83))
	dot(at,41.,EDGE)
	dot(at,38.,a.darkened(.6))
	dot(at+Vector2(0,4),33.,a.darkened(.28))
	arc(at,39.,PI,TAU,a.lightened(.6),3.)
	arc(at,39.,0.,PI,a,3.)
	glow(at,38.,b)
	match kind:
		"sunrise","sunset":
			for i: int in 9:
				var dir := Vector2.from_angle(PI+i*PI/8.)
				draw_line(at+dir*22.,at+dir*29.,IVORY,3.,true)
			dot(at,17.,IVORY)
			var line := 54. if kind == "sunrise" else 45.
			for i: int in 5:
				draw_line(Vector2(19+i*3,line+i*5),Vector2(81-i*3,line+i*5),a.darkened(.54),4.,true)
		"midnight":
			dot(Vector2(48,50),23.,IVORY)
			dot(Vector2(58,41),22.,a.darkened(.52))
			star(Vector2(61,41),10.)
		"aurora":
			for i: int in 18:
				var x := 23+i*3
				var y := 38.+sin(i*.33)*9.
				draw_line(Vector2(x,y), Vector2(x,y+24), a.lerp(b,i/17.),3.,true)
				dot(Vector2(x,y),1.5,IVORY)
		"starlight":
			star(at,30.)
			star(at,12.,a)
			star(Vector2(69,32),7.)
			star(Vector2(30,60),5.)
		"blossom":
			for i: int in 5:
				dot(at+Vector2.from_angle(i*TAU/5.-PI*.5)*17.,11.,b)
			orb(at,7.,GOLD)
