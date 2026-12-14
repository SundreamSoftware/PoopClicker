extends "res://ui/decor/motif.gd"
## Shared chest and room fixtures. Highlights move independently of their frame.

func paint() -> void:
	match kind:
		"lamp": _lamp()
		"fern": _fern()
		"mat": _mat()
		"vase": _vase()
		"mirror","glass","shard","haunted": _mirror()
		"fountain": _fountain()
		"neon": _neon()
		"glint": star(Vector2(51,48),16.,Color.WHITE)
		"spray":
			for i: int in 3:
				dot(Vector2(28+22*i,39+7*(i%2)),2.6,IVORY)
		_: super.paint()

func _lamp() -> void:
	oval(Vector2(50,90),Vector2(36,6),Color(EDGE,.5))
	oval(Vector2(50,84),Vector2(24,7),GOLD.darkened(.32),EDGE,2.4)
	oval(Vector2(50,81),Vector2(22,5),GOLD,EDGE,1.8)
	band(45,28,10,53,GOLD)
	path([Vector2(75,41),Vector2(75,64)],IVORY,1.6)
	orb(Vector2(75,66),3.,GOLD)
	orb(Vector2(50,14),6.,GOLD)
	glow(Vector2(50,41),49.,Color(tone,.92))
	shape([Vector2(28,16),Vector2(72,16),Vector2(88,54),Vector2(12,54)],tone.darkened(.30))
	shape([Vector2(33,17),Vector2(61,17),Vector2(67,53),Vector2(23,53)],tone,EDGE,0.)
	shape([Vector2(36,17),Vector2(45,17),Vector2(43,53),Vector2(31,53)],tone.lightened(.5),EDGE,0.)
	oval(Vector2(50,53),Vector2(38,5),IVORY,EDGE,2.3)
	star(Vector2(69,32),7.)

func _pot() -> void:
	oval(Vector2(50,91),Vector2(33,5),Color(EDGE,.6))
	shape([Vector2(24,60),Vector2(76,60),Vector2(66,90),Vector2(34,90)],tone.darkened(.33))
	shape([Vector2(28,62),Vector2(63,62),Vector2(58,89),Vector2(36,89)],tone,EDGE,0.)
	band(21,54,58,11,tone)
	path([Vector2(35,68),Vector2(40,84)],tone.lightened(.54),4.)
	jewel(Vector2(51,77),6.,8.,IVORY)

func _leaf(at: Vector2, head: Vector2, radius: float, color: Color) -> void:
	var mid := (at+head)*.5
	var side := (head-at).normalized().orthogonal()*radius
	var curve := (head-at)*.26
	shape([at,mid-side,mid+curve-side*.72,head,mid+curve+side*.72,mid+side],color.darkened(.35),EDGE,2.)
	draw_colored_polygon([at,mid-side,mid+curve-side*.72,head,mid],color)
	draw_line(at,mid+curve,color.lightened(.25),1.6,true)

func _fern() -> void:
	for i: int in [0,4,1,3,2]:
		var origin := Vector2(32+i*9,58)
		var heading := Vector2(10+i*20,11+6*pow(i-2,2))
		_leaf(origin,heading,11. if i%2==0 else 8.,MINT.lerp(tone,.18 if i%2==0 else .60))
	_pot()

func _mat() -> void:
	var points := PackedVector2Array([Vector2(21,31),Vector2(79,31),Vector2(96,68),Vector2(4,68)])
	shape(points,tone.darkened(.36))
	shape([Vector2(27,35),Vector2(73,35),Vector2(86,62),Vector2(14,62)],tone,IVORY,2.)
	for i: int in 13:
		draw_line(Vector2(8+i*7,69),Vector2(6+i*7,76),IVORY,2.,true)
	jewel(Vector2(50,49),16.,9.,tone.darkened(.55))
	star(Vector2(50,49),7.)

func _vase() -> void:
	oval(Vector2(50,91),Vector2(32,5),Color(EDGE,.6))
	for s: float in [-1.,1.]:
		path([Vector2(50,39),Vector2(50+s*21,16)],MINT,3.)
		_leaf(Vector2(50+s*13,25),Vector2(50+s*35,26),6.,MINT)
		orb(Vector2(50+s*21,14),6.,IVORY)
	oval(Vector2(50,64),Vector2(28,26),tone.darkened(.45),EDGE,3.)
	oval(Vector2(45,61),Vector2(21,22),tone)
	shape([Vector2(37,31),Vector2(63,31),Vector2(59,46),Vector2(41,46)],tone)
	band(34,25,32,8,GOLD)
	arc(Vector2(49,67),18.,3.1,4.,tone.lightened(.65),4.)
	path([Vector2(23,65),Vector2(50,69),Vector2(77,65)],IVORY,4.)
	jewel(Vector2(50,68),8.,10.,GOLD)

func _mirror() -> void:
	var p := Vector2(50,51)
	oval(p+Vector2(3,4),Vector2(36,44),Color(EDGE,.6))
	oval(p,Vector2(35,43),GOLD.darkened(.35),EDGE,3.)
	oval(p,Vector2(32,40),GOLD,IVORY,2.)
	oval(p,Vector2(28,36),tone.darkened(.4),EDGE,2.6)
	oval(p,Vector2(27,35),tone.darkened(.13))
	oval(p+Vector2(4,8),Vector2(21,26),tone.lightened(.18))
	path([Vector2(29,52),Vector2(50,25)],Color(IVORY,.67),5.)
	path([Vector2(31,63),Vector2(60,24)],Color(IVORY,.62),2.)
	jewel(Vector2(50,13),10.,9.,tone)
	if kind=="shard":
		path([Vector2(28,69),Vector2(54,58),Vector2(48,42),Vector2(66,23)],EDGE,2.)
		path([Vector2(52,52),Vector2(76,60)],EDGE,2.)
	elif kind=="haunted":
		_ghost()
	else:
		star(Vector2(62,41),9.,Color.WHITE)

func _ghost() -> void:
	glow(Vector2(50,52),45.,MINT)
	oval(Vector2(50,47),Vector2(15,17),IVORY)
	shape([Vector2(35,47),Vector2(31,68),Vector2(43,63),Vector2(49,70),Vector2(56,63),Vector2(68,68),Vector2(65,47)],IVORY,INK,0.)
	for x: int in [44,56]:
		oval(Vector2(x,46),Vector2(2.5,4.),INK)
	dot(Vector2(50,54),2.5,INK)

func _fountain() -> void:
	oval(Vector2(50,90),Vector2(36,6),Color(EDGE,.48))
	band(27,81,46,10,GOLD)
	band(39,44,22,39,tone)
	for s: int in [-1,1]:
		var p := Vector2(50+s*12,32)
		arc(p,12.,PI,TAU,tone,5.)
		draw_line(p+Vector2(s*12,0),p+Vector2(s*12,32),tone,5.,true)
		draw_line(p+Vector2(s*12,0),p+Vector2(s*12,30),IVORY,1.8,true)
	path([Vector2(50,17),Vector2(50,57)],tone,6.)
	orb(Vector2(50,14),5.,tone)
	for dish: Vector3 in [Vector3(50,57,38),Vector3(50,36,21)]:
		var at := Vector2(dish.x,dish.y)
		oval(at+Vector2(0,6),Vector2(dish.z,12),GOLD.darkened(.34),EDGE,2.)
		oval(at,Vector2(dish.z,7),tone,IVORY,2.5)
		arc(at,5.,PI,TAU,IVORY,1.7)
	star(Vector2(73,35),7.,Color.WHITE)

func _neon() -> void:
	var sign_shape := PackedVector2Array([Vector2(54,12),Vector2(27,54),Vector2(47,54),Vector2(40,89),Vector2(76,41),Vector2(53,41),Vector2(60,12),Vector2(54,12)])
	glow(Vector2(50,50),49.,tone)
	path(sign_shape,EDGE,15.)
	path(sign_shape,tone.darkened(.2),11.)
	path(sign_shape,tone,8.)
	path(sign_shape,Color.WHITE,3.)
	star(Vector2(79,25),8.,tone)
	star(Vector2(21,67),6.,Color.WHITE)
