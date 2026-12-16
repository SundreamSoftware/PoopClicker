extends "res://ui/decor/motif.gd"
## Atmosphere is drawn once at the room's viewport size. Animated fixtures
## are separate canvas items to avoid rerasterizing the room on each frame.
const PAINTING := Vector2(941,1672)
var world := ""
var first := false
var second := false
var complete := false
var repaired := false
var restoration := 0.0
var placed := 0
var thaw := 0
var coronation := false
var theme_id := ""
var alternate := 0

func painting_scale() -> float:
	return maxf(size.x/PAINTING.x,size.y/PAINTING.y)

func mirror_anchor() -> Vector2:
	# The glass in L3 ends around y=540. Keep the ghost inside the visible
	# part of the mirror when the cover crop cuts off its top on desktop.
	var crop_top := (PAINTING.y-size.y/painting_scale())*.5
	return Vector2(355,clampf(crop_top+56.,437.,493.))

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
		"office_toilet":
			if complete:
				glow(size*Vector2(.18,.41),unit*.49,Color("53baff91") if alternate else Color("ff913b84"))
		"gas_station_restroom":
			var mirror := size*.5 + (mirror_anchor()-PAINTING*.5)*painting_scale()
			glow(mirror,218.*painting_scale(),Color(MINT,.56*restoration))
		"space_loo":
			if complete: glow(size*Vector2(.76,.30),unit*.40,Color("48f3ff66") if alternate else Color("f752c766"))
		"quantum_bathroom":
			if thaw > 0:
				var strength := float(thaw)/8.
				glow(size*.5,unit*.97,Color(1.,.72,.40,.35*strength))
		"chrono_chamber":
			if first: glow(size*Vector2(.80,.30),unit*.40,Color("fff1a057"))
			_lights(unit,Color("a4f6ff"))
		"volcanic_spa_toilet":
			_mosaic()
		"cloud_restroom":
			_lights(unit,Color("ffcc5f"))
		"void_washroom":
			_vault_lights()
		"omni_throne":
			_throne(unit)

## Neglect fades with every finished goal, so progress reads as a repair
## painted into the room instead of objects pinned on top of it.
func _grime(unit: float) -> void:
	var wear := 1.-restoration
	if complete:
		glow(size*Vector2(.5,.32),unit*.75,Color("ffe9a52e"))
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

func _lights(unit: float, tint: Color) -> void:
	for i: int in placed:
		var x := .14 if i == 0 else .86
		glow(size*Vector2(x,.34),unit*.46,Color(tint,.52))
		glow(size*Vector2(x,.76),unit*.36,Color(tint,.25))

func _vault_lights() -> void:
	var radius := minf(size.x*.46,size.y*.395)
	for i: int in placed:
		var start := (i-1)*PI*.5
		draw_arc(size*.5,radius*.85,start+.04,start+PI*.5-.04,32,MINT,radius*.027,true)
		glow(size*.5+Vector2.from_angle(start+PI*.25)*radius*.85,radius*.49,Color(MINT,.55))

func _mosaic() -> void:
	# Set the tiles inside the brass dado of L9, in source artwork pixels.
	var scale_px := painting_scale()
	var tint := RUBY if complete and alternate else MINT
	draw_set_transform((size-PAINTING*scale_px)*.5,0.,Vector2.ONE*scale_px)
	var tiles := floori(42.*restoration)
	for i: int in tiles:
		var x := 200. + i*16.
		var stone := tint.darkened(.40 if i%2 else .24)
		draw_rect(Rect2(x,642,15,12),Color(stone,.86))
		draw_colored_polygon([Vector2(x+1,648),Vector2(x+7.5,642),Vector2(x+14,648),Vector2(x+7.5,654)],tint.lightened(.23))
	if complete:
		for x: float in [255.,815.]:
			glow(Vector2(x,648),245.,Color(tint,.47))
	draw_set_transform(Vector2.ZERO)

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
	if placed > 0:
		oval(seat,Vector2(1.11,.26)*radius,Color("680d2b"),EDGE,unit*.023)
		oval(seat,Vector2(1.10,.25)*radius,Color("be2240"),GOLD,unit*.013)
	for side: int in [-1,1]:
		var base := seat + Vector2(radius*side*.97,0)
		if placed >= (2 if side < 0 else 3):
			var end := base-Vector2(0,radius*1.10)
			draw_line(base,end,EDGE,.13*radius,true)
			draw_line(base,end,GOLD,.10*radius,true)
			draw_line(base,end,IVORY,.043*radius,true)
			orb(end,radius*.123,GOLD)
			orb(end,radius*.078,RUBY)
		if complete:
			var spot := center+Vector2(side*radius*.82,-radius*1.4)
			glow(spot,unit*.36,Color("fff3aebd"))
			draw_polygon([spot,seat+Vector2(-radius,unit*.18),seat+Vector2(radius,unit*.18)],
				[Color("fff2addd"),Color("ffe07b13"),Color("ffe07b13")])
		if placed > 3 or second:
			var intensity := .50*maxi(0,placed-3)/8. + (.40 if second else 0.)
			glow(center+Vector2(radius*side*.86,0.),radius*.92,Color(GOLD,intensity))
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
		glow(bend,unit*.19,Color(color,.35 if complete else .16))
		draw_circle(bend,unit*.06,Color("#142d43"))
		draw_arc(bend,unit*.046,0,TAU,32,color,unit*.008,true)
		for n: int in 6:
			draw_line(bend,bend+Vector2.RIGHT.rotated(n*PI/3)*unit*.045,color,unit*.006,true)
		draw_circle(bend,unit*.013,Color.WHITE if second else color)
