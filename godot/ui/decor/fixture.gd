extends "res://ui/decor/furnishing.gd"
## Permanent repairs. The alternate finish only changes a completed room.
const TROPHIES := {
	"home_bathroom":"duck", "office_toilet":"banner", "gas_station_restroom":"haunted_jade",
	"stadium_loo":"whistle", "space_loo":"neon_sky", "quantum_bathroom":"chandelier",
	"chrono_chamber":"house", "neon_arcade_stall":"song", "volcanic_spa_toilet":"mosaic",
	"cloud_restroom":"robe", "void_washroom":"lock", "omni_throne":"crown",
	"copper":"gear_amber", "reservoir":"glass_sky", "delta":"fountain_amber"
}

func preview_item(id: String, alt: int) -> void:
	var item: String = TROPHIES.get(id,id)
	if id == "space_loo" and not alt: item = "neon_rose"
	dress(item,alt)

func paint() -> void:
	match kind:
		"lever": _lever()
		"shelf": _shelf()
		"vault": _vault_shutter()
		"cistern": _cistern()
		"bulb": _bulb()
		"duck": _duck()
		"banner": _banner()
		"crest": _crest()
		"ghost": _ghost()
		"torch": _torch()
		"gear","lock": _gear()
		"whistle": _whistle()
		"city": _skyline()
		"ice": _ice()
		"chandelier": _chandelier()
		"house": _house()
		"song": _song()
		"mosaic": _mosaic()
		"robe": _robe()
		"crown": _crown()
		"post": _post()
		"pedestal": _pedestal()
		"gem": jewel(Vector2(50,50),25,34,tone)
		_: super.paint()

func _vault_shutter() -> void:
	var p := Vector2(50,50)
	var side := PI/2. if not variant else -PI/2.
	var plate := PackedVector2Array()
	for i: int in 33:
		plate.append(p + Vector2.from_angle(side+PI*i/32.)*48.)
	shape(plate,Color("193459"),EDGE,1.8)
	for r: int in [46,41,34]:
		arc(p,float(r),side,side+PI,Color("567795"),2.8)
		arc(p,r+.7,side,side+PI,SKY,.51)
	for i: int in 9:
		var dir := Vector2.from_angle(side+PI*(i+.5)/9.)
		var bolt := p+dir*41.
		dot(bolt,1.6,EDGE)
		dot(bolt-Vector2(0,.3),1.2,GOLD)
	var lock := p+Vector2(27 if variant else -27,0)
	band(lock.x-5,37,10,26,Color("638fad"))
	for h: int in [44,56]: dot(Vector2(lock.x,h),2.1,IVORY)

func _shelf() -> void:
	for x: int in [20,80]:
		band(x-4,94,8,15,Color("925430"))
	band(2,89,96,10,Color("ae663c"))
	oval(Vector2(50,90),Vector2(42,4),Color(EDGE,.5))
	for x: int in [11,89]:
		dot(Vector2(x,94),2.,GOLD)

func _cistern() -> void:
	var copper := Color("bd814f")
	var enamel := Color("e6e2d9")
	draw_line(Vector2(45,76),Vector2(134,76),EDGE,15,true)
	draw_line(Vector2(45,76),Vector2(134,76),copper,10,true)
	draw_line(Vector2(45,74),Vector2(134,74),IVORY,2.,true)
	band(92,66,8,19,copper)
	band(14,22,72,61,enamel)
	draw_rect(Rect2(18,30,64,47),enamel)
	band(9,17,82,12,enamel)
	oval(Vector2(36,54),Vector2(17,17),Color("8a784d"))
	dot(Vector2(68,69),3,Color("af9374"))

func _lever() -> void:
	var steel := Color("9ab7bf")
	var base := Vector2(32,54)
	var tip := Vector2(78,36 if variant else 68)
	oval(base+Vector2(4,5),Vector2(26,27),Color(EDGE,.5))
	orb(base,24,steel)
	rim(base,18,EDGE,2)
	draw_line(base,tip,EDGE,16,true)
	draw_line(base,tip,steel,11,true)
	draw_line(base+Vector2.UP*3,tip+Vector2.UP*3,Color.WHITE,2.4,true)
	orb(base,11,GOLD)
	orb(tip,14,GOLD if variant else RUBY)
	if variant:
		star(tip+Vector2(6,-6),10.)

func _bulb() -> void:
	var p := Vector2(50,53)
	glow(p,97.,Color("ffb01cc4"))
	path([Vector2(50,-180),Vector2(50,33)],EDGE,4.)
	dot(p,25,EDGE)
	dot(p,23,GOLD)
	dot(p+Vector2(0,3),19,IVORY)
	dot(p+Vector2(0,4),13,Color.WHITE)
	band(37,13,26,15,GOLD)
	shape([Vector2(11,37),Vector2(34,24),Vector2(66,24),Vector2(89,37)],Color("509d97"))
	oval(Vector2(50,37),Vector2(39,5),GOLD,EDGE,2.4)
	for i: int in 5:
		var dir := Vector2.from_angle(PI*i*.25)
		draw_line(p+dir*31,p+dir*38,IVORY,2.5,true)

func _duck() -> void:
	oval(Vector2(50,86),Vector2(44,8),Color(EDGE,.52))
	shape([Vector2(62,57),Vector2(91,44),Vector2(86,68),Vector2(69,80)],GOLD)
	oval(Vector2(50,67),Vector2(37,19),Color("cc6817"),EDGE,2.8)
	oval(Vector2(49,64),Vector2(34,16),GOLD)
	oval(Vector2(51,60),Vector2(21,8),IVORY)
	orb(Vector2(37,39),23,Color("ffca33"))
	shape([Vector2(26,40),Vector2(6,43),Vector2(11,51),Vector2(25,51)],Color("ff7429"),EDGE,2.1)
	dot(Vector2(32,36),5.,EDGE)
	dot(Vector2(31,35),2.,Color.WHITE)
	oval(Vector2(59,64),Vector2(15,9),Color("ffc445"),Color("db7813"),2.)
	arc(Vector2(55,58),9.,.1,1.9,IVORY,2.2)
	star(Vector2(52,23),9.)

func _banner() -> void:
	for x: int in [24,76]:
		draw_line(Vector2(x,11),Vector2(x,-180),EDGE,5.,true)
		draw_line(Vector2(x,11),Vector2(x,-180),GOLD,2.,true)
	var blue := Color("236596")
	var fill := blue if variant else Color("be1946")
	shape([Vector2(21,12),Vector2(79,12),Vector2(79,69),Vector2(50,93),Vector2(21,69)],EDGE)
	shape([Vector2(25,14),Vector2(75,14),Vector2(75,68),Vector2(50,88),Vector2(25,68)],fill,GOLD,3.)
	draw_colored_polygon([Vector2(50,15),Vector2(75,15),Vector2(75,68),Vector2(50,86)],fill.darkened(.24))
	band(12,9,76,8,GOLD)
	for x: int in [12,88]:
		orb(Vector2(x,13),6.,GOLD)
	_emblem()

func _crest() -> void:
	# Embroider the existing cloth without adding a second hanging banner.
	var cloth := Color("14669f") if variant else Color("ad2141")
	draw_rect(Rect2(1,0,98,100),Color(cloth,.83))
	draw_rect(Rect2(5,2,90,96),Color(GOLD,.8),false,3.)
	draw_set_transform(size*.5-Vector2.ONE*size.x,0.,size/50.)
	_emblem()

func _emblem() -> void:
	var blue := Color("236596")
	if variant:
		shape([Vector2(50,29),Vector2(65,35),Vector2(63,53),Vector2(50,66),Vector2(37,53),Vector2(35,35)],blue.darkened(.53),IVORY,2.)
		jewel(Vector2(50,46),7.,11.,IVORY)
	else:
		shape([Vector2(36,41),Vector2(46,47),Vector2(50,34),Vector2(55,47),Vector2(64,41),Vector2(61,56),Vector2(39,56)],GOLD,IVORY,1.7)
		draw_line(Vector2(39,61),Vector2(61,61),IVORY,2.5,true)

func _torch() -> void:
	var flame := Color("ff681f") if tone == GOLD else tone
	orb(Vector2(50,76),17.,Color("7d553c"))
	band(43,54,14,39,Color("92574b"))
	glow(Vector2(50,32),89.,Color(flame,.85))
	shape([Vector2(49,6),Vector2(54,27),Vector2(63,19),Vector2(72,38),Vector2(65,55),Vector2(35,55),Vector2(28,36),Vector2(38,24),Vector2(40,35)],flame,flame.darkened(.43),2.)
	draw_colored_polygon([Vector2(50,24),Vector2(61,43),Vector2(53,53),Vector2(37,50)],IVORY)
	shape([Vector2(30,53),Vector2(70,53),Vector2(60,73),Vector2(40,73)],Color("855538"))
	band(26,50,48,8,GOLD)
	band(37,68,26,6,GOLD)

func _gear() -> void:
	var p := Vector2(50,50)
	var metal := tone
	if kind=="lock": metal=SKY
	dot(p,37,EDGE)
	rim(p,32,metal.darkened(.54),7.)
	for i: int in 10:
		var dir := Vector2.from_angle(i*TAU/10.)
		if kind=="gear":
			draw_line(p+dir*32,p+dir*45,EDGE,16.,true)
			draw_line(p+dir*32,p+dir*43,metal,11.,true)
		if i%2==0:
			draw_line(p,p+dir*30,metal,8.,true)
			draw_line(p,p+dir*30,IVORY,1.,true)
	rim(p,30,metal,7.)
	arc(p,33.,PI,TAU,metal.lightened(.7),2.6)
	orb(p,14.,metal)
	if kind=="lock":
		dot(p,7.,EDGE)
		draw_line(p,p+Vector2(0,12),EDGE,6.,true)
	else:
		dot(p,6.,EDGE)

func _whistle() -> void:
	var brass := Color("c57828")
	band(19,70,62,18,brass)
	band(26,35,16,36,GOLD)
	band(54,19,17,51,GOLD)
	for p: Vector2 in [Vector2(34,29),Vector2(63,14)]:
		orb(p,11.,GOLD)
		band(p.x-13,p.y+5,26,6,GOLD)
		draw_line(p+Vector2(-7,17),p+Vector2(7,17),EDGE,5.,true)
	for i: int in 4:
		dot(Vector2(27+i*15,79),2.4,IVORY)

func _skyline() -> void:
	for i: int in 4:
		var x := 5+22*i
		var h := 36+16*((i+variant)%3)
		var y := 87-h
		draw_rect(Rect2(x,y,22,h),Color("18244b"))
		draw_line(Vector2(x,y),Vector2(x+21,y),tone,3.,true)
		for j: int in 6:
			if 10+j*10>h:break
			for dx: int in [4,12]:
				var c := tone if (i+j*dx)%3 else IVORY
				draw_rect(Rect2(x+dx,y+6+j*10,5,6),c)
	glow(Vector2(50,57),63.,Color(tone,.3))

func _ice() -> void:
	for i: int in 5:
		var x := 12+19*i
		var low := 34+(i*19+variant*9)%58
		shape([Vector2(x-12,7),Vector2(x+12,7),Vector2(x,low)],SKY,Color("457cdc"),1.7)
		draw_colored_polygon([Vector2(x-9,8),Vector2(x,8),Vector2(x,low-6)],Color("cff9ff"))
	star(Vector2(60,21),11.,Color.WHITE)

func _chandelier() -> void:
	var p := Vector2(50,45)
	glow(p,70.,Color(SKY,.77))
	draw_line(p,Vector2(50,-150),GOLD,4.,true)
	for i: int in 5:
		var at := p+Vector2(18*(i-2),-4*pow(i-2,2))
		path([p,at,at+Vector2(0,23)],GOLD,3.)
		jewel(at+Vector2(0,24),6.5,16.,SKY)
		dot(at,6.,IVORY)
		star(at,12.,Color.WHITE)
	orb(p,10.,GOLD)
	jewel(p+Vector2(0,34),8.,14.,SKY)

func _house() -> void:
	band(20,41,60,46,IVORY)
	shape([Vector2(8,44),Vector2(50,12),Vector2(92,44),Vector2(86,49),Vector2(50,24),Vector2(14,49)],RUBY)
	band(42,57,16,30,MINT)
	orb(Vector2(50,41),6.,SKY)
	for x: int in [30,69]:
		star(Vector2(x,64),8.,GOLD)

func _song() -> void:
	glow(Vector2(50,50),48.,Color(MINT,.54))
	var beam := PackedVector2Array([Vector2(33,73),Vector2(33,30),Vector2(76,15),Vector2(76,61)])
	path(beam,EDGE,14.)
	path(beam,MINT,9.)
	for p: Vector2 in [beam[0],beam[3]]:
		oval(p-Vector2(8,0),Vector2(15,11),MINT,EDGE,2.7)
	star(Vector2(50,45),10.)

func _mosaic() -> void:
	var c := RUBY if variant else MINT
	shape([Vector2(50,4),Vector2(96,50),Vector2(50,96),Vector2(4,50)],c.darkened(.63),GOLD,3.)
	for i: int in 4:
		var d := Vector2.from_angle(PI*.5*i)*16
		var at := Vector2(50,50)
		shape([at,at+d+d.orthogonal(),at+2.*d,at+d-d.orthogonal()],c,IVORY,1.8)
	orb(Vector2(50,50),8.,GOLD)

func _robe() -> void:
	var line := PackedVector2Array()
	for i: int in 25:
		line.append(Vector2(7.+i*86./24.,40.+sin(i*PI/24.)*16.))
	path(line,EDGE,16.)
	path(line,Color("b02644"),13.)
	path(line,IVORY,6.)
	for i: int in range(1,24,2):
		dot(line[i],1.2,INK)
	orb(Vector2(50,57),8.,GOLD)
	jewel(Vector2(50,57),5.,7.,RUBY)

func _crown() -> void:
	glow(Vector2(50,48),49.,Color(GOLD,.79))
	shape([Vector2(10,31),Vector2(34,45),Vector2(50,14),Vector2(66,45),Vector2(90,31),Vector2(82,73),Vector2(18,73)],GOLD)
	draw_colored_polygon([Vector2(13,35),Vector2(35,49),Vector2(50,17),Vector2(45,68),Vector2(21,69)],IVORY)
	for at: Vector2 in [Vector2(10,30),Vector2(50,13),Vector2(90,30)]:
		orb(at,6.,GOLD)
	band(16,65,68,13,GOLD)
	jewel(Vector2(50,57),10.,14.,RUBY)
	for x: int in [28,72]:
		orb(Vector2(x,60),5.,MINT)

func _post() -> void:
	band(36,18,28,69,GOLD)
	band(43,24,14,60,RUBY)
	band(27,79,46,12,GOLD)
	band(27,29,46,9,GOLD)
	orb(Vector2(50,18),16.,GOLD)
	jewel(Vector2(50,18),7.,10.,RUBY)

func _pedestal() -> void:
	band(30,33,40,52,Color("fff1dc"))
	band(17,21,66,15,GOLD)
	band(20,78,60,14,GOLD)
	for i: int in 3:
		draw_line(Vector2(37+i*12,39),Vector2(37+i*12,75),Color("cca788"),4.,true)
