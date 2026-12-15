extends "res://ui/decor/motif.gd"
## Atmosphere is drawn once at the room's viewport size. Animated fixtures
## are separate canvas items to avoid rerasterizing the room on each frame.
var world := ""
var first := 0
var second := 0
var third := false
var coronation := false
var theme_id := ""
var alternate := 0

func _draw() -> void:
	var unit := minf(size.x,size.y)
	if unit < 1:
		return
	if THEMES.has(theme_id):
		_sky(unit)
	if world not in ["copper","reservoir","delta"]:
		_grime(unit)
	match world:
		"copper","reservoir","delta": _pipes(unit)
		"space_loo":
			if third: glow(size*Vector2(.76,.30),unit*.40,Color("48f3ff66") if alternate else Color("f752c766"))
		"quantum_bathroom":
			if first > 0:
				var strength := float(first)/8.
				glow(size*.5,unit*.97,Color(1.,.72,.40,.35*strength))
		"chrono_chamber":
			if first > 0: glow(size*Vector2(.80,.30),unit*.40,Color("fff1a057"))
		"omni_throne":
			_throne(unit)

## Neglect fades with every finished goal, so progress reads as a repair
## painted into the room instead of objects pinned on top of it.
func _grime(unit: float) -> void:
	var level := int(first>0)+int(second>0)+int(third)
	var wear := 1.-level/3.
	if wear<=0.:
		if alternate: glow(size*Vector2(.5,.32),unit*.75,Color("9fd2ff2e"))
		else: glow(size*Vector2(.5,.32),unit*.75,Color("ffe9a52e"))
		return
	var dark := Color("1b1220")
	var clear := Color(dark,0.)
	var shade := Color(dark,.62*wear)
	var depth := unit*.36
	var w := size.x
	var h := size.y
	draw_rect(Rect2(Vector2.ZERO,size),Color(dark,.16*wear))
	draw_polygon([Vector2(0,0),Vector2(w,0),Vector2(w,depth),Vector2(0,depth)],[shade,shade,clear,clear])
	draw_polygon([Vector2(0,h),Vector2(w,h),Vector2(w,h-depth),Vector2(0,h-depth)],[shade,shade,clear,clear])
	draw_polygon([Vector2(0,0),Vector2(depth,0),Vector2(depth,h),Vector2(0,h)],[shade,clear,clear,shade])
	draw_polygon([Vector2(w,0),Vector2(w-depth,0),Vector2(w-depth,h),Vector2(w,h)],[shade,clear,clear,shade])
	# Soft dirt along the walls and floor. No hard lines, so nothing crosses
	# the painted paper holder or the HUD.
	var dirt := Color(dark,.38*wear)
	for spot: Vector3 in [Vector3(.04,.80,.30),Vector3(.96,.66,.26),Vector3(.52,.98,.34),Vector3(.90,.96,.26),Vector3(.10,.20,.22)]:
		glow(size*Vector2(spot.x,spot.y),unit*spot.z,dirt)

func _sky(unit: float) -> void:
	var palette: Array = THEMES[theme_id]
	var a: Color = palette[0]
	var b: Color = palette[1]
	var top := Color(a,.48)
	var low := Color(b,.28)
	draw_polygon([Vector2.ZERO,Vector2(size.x,0),size,Vector2(0,size.y)],[top,top,low,low])
	var origin := Vector2(.8,.22) if theme_id=="sunset" else Vector2(.22,.25)
	glow(size*origin,unit*.68,Color(b,.66))
	if theme_id in ["sunrise","sunset","aurora"]:
		for i: int in 6:
			var start := Vector2(size.x*.21*(i-.5),0)
			var end := start+Vector2(size.x*(-.36 if theme_id=="sunset" else .36),size.y)
			var tint := Color(a.lerp(b,i/5.),.43)
			draw_polygon([start,start+Vector2(size.x*.10,0),end+Vector2(size.x*.20,0),end],
				[tint,tint,Color(tint,0),Color(tint,0)])
			if theme_id=="aurora":
				glow(start+Vector2(0,.27*size.y),.33*unit,Color(tint,.48))

func _throne(unit: float) -> void:
	var center := size*.5
	var radius := unit*.346
	var seat := center + Vector2(0.,radius*.75)
	if first > 0:
		oval(seat,Vector2(1.11,.26)*radius,Color("680d2b"),EDGE,unit*.023)
		oval(seat,Vector2(1.10,.25)*radius,Color("be2240"),GOLD,unit*.013)
	for side: int in [-1,1]:
		var base := seat + Vector2(radius*side*.97,0)
		if first >= (2 if side < 0 else 3):
			var end := base-Vector2(0,radius*1.10)
			draw_line(base,end,EDGE,.13*radius,true)
			draw_line(base,end,GOLD,.10*radius,true)
			draw_line(base,end,IVORY,.043*radius,true)
			orb(end,radius*.123,GOLD)
			orb(end,radius*.078,RUBY)
		if third:
			var spot := center+Vector2(side*radius*.82,-radius*1.4)
			glow(spot,unit*.36,Color("fff3aebd"))
			draw_polygon([spot,seat+Vector2(-radius,unit*.18),seat+Vector2(radius,unit*.18)],
				[Color("fff2addd"),Color("ffe07b13"),Color("ffe07b13")])
		if second: glow(center+Vector2(radius*side*.86,0.),radius*.8,Color("ffb72b90"))
	if coronation:
		glow(center-Vector2(0,radius*.75),unit*.45,Color("fff07ccb"))


func _pipes(unit: float) -> void:
	var color: Color = {"copper":Color("#ff9152"),"reservoir":Color("#50e1e9"),"delta":Color("#ffcf58")}[world]
	if not first: color = color.lerp(Color("#334858"),.68)
	draw_rect(Rect2(Vector2.ZERO,size),Color("#09253955"))
	for side: int in [-1,1]:
		var x := size.x*(.5+.43*side)
		var start := Vector2(x,0)
		var bend := Vector2(x,size.y*(.25 if side==1 else .33))
		var route := PackedVector2Array([start,bend,bend+Vector2(unit*.035*side,unit*.035),Vector2(x+unit*.035*side,size.y)])
		draw_polyline(route,Color("#081c32"),unit*.058,true)
		draw_polyline(route,color.darkened(.48),unit*.047,true)
		draw_polyline(route,color,unit*.028,true)
		draw_polyline(route,color.lightened(.5),unit*.008,true)
		for y: float in [.09,.17,.60,.77]:
			var center := Vector2(x+(unit*.035*side if y>.4 else 0.0),size.y*y)
			draw_rect(Rect2(center-Vector2(.035,.015)*unit,Vector2(.07,.03)*unit),Color("#133844"))
			draw_circle(center,unit*.009,color)
		glow(bend,unit*.19,Color(color,.35 if third else .16))
		draw_circle(bend,unit*.06,Color("#142d43"))
		draw_arc(bend,unit*.046,0,TAU,32,color,unit*.008,true)
		for n: int in 6:
			draw_line(bend,bend+Vector2.RIGHT.rotated(n*PI/3)*unit*.045,color,unit*.006,true)
		draw_circle(bend,unit*.013,Color.WHITE if second else color)
