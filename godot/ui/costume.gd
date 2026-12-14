extends Node2D
## Accessories are aligned in the same 512-unit stage as the face.
## Each sprite rect includes its transparent source padding.
const HATS := {
	"pirate_poop": ["pirate_hat",Rect2(97,-21,327,218)],
	"angel_poop": ["aureola",Rect2(73,-70,366,244)],
	"gamer_poop": ["headphones",Rect2(-143,-34,798,381)],
	"devil_poop": ["horns",Rect2(113,-101,286,429)],
	"wizard_poop": ["wizard_hat",Rect2(119,-111,280,280)],
	"king_poop": ["crown",Rect2(122,-5,268,179)],
	"ceo_poop": ["hi_hat",Rect2(138,-98,236,354)],
	"the_final_poop": ["crown",Rect2(88,-45,336,224)],
	"toilet_tycoon": ["hi_hat",Rect2(133,-106,246,369)],
}
const SHADES := {
	"coffee_poop":"d3ae97","taco_poop":"ffca89","burrito_poop":"ecf0cf",
	"doctor_poop":"cce2fb","cactus_poop":"76ff93","construction_poop":"ffdc8c",
	"pirate_poop":"dfb7a4","pumpkin_poop":"ffb059","astronaut_poop":"b2efff",
	"cyber_poop":"94efff","ghost_poop":"bed5ffa0","zombie_poop":"aaff72",
	"void_poop":"9478ff","black_hole_poop":"c18a61","samurai_poop":"ffb3a5",
	"angel_poop":"ffecab","toilet_tycoon":"ffc7e7","vampire_poop":"fa8794",
	"the_final_poop":"ffad68","glitch_poop":"90ffea","nuclear_poop":"fff660"
}
const DARK := Color("#281C32")
const CREAM := Color("#FFF3CB")
const AMBER := Color("#FFB42D")
const RED := Color("#EA3553")
const BLUE := Color("#63CCFF")
const STEEL := Color("#9BAFC9")
const MINT := Color("#54F4B2")
const PURPLE := Color("#974BFF")
const PINK := Color("#FF67CC")
var id := ""
var hat: Texture2D

func dress(skin_id: String) -> Color:
	id = skin_id
	hat = GameCatalog.texture("P4_extras/%s.png" % HATS[id][0]) if HATS.has(id) else null
	queue_redraw()
	return Color(SHADES.get(id,"ffffff"))

func _line(points: PackedVector2Array, tone: Color, width: float = 6) -> void:
	draw_polyline(points,DARK,width+8,true)
	draw_polyline(points,tone,width,true)

func _shape(points: PackedVector2Array, tone: Color) -> void:
	draw_colored_polygon(points,tone)
	points.append(points[0])
	draw_polyline(points,DARK,5,true)

func _gem(p: Vector2, radius: float, tone: Color) -> void:
	draw_circle(p,radius+4,DARK,true,-1,true)
	draw_circle(p,radius,tone.darkened(.24),true,-1,true)
	draw_circle(p-Vector2(1,.17*radius),radius*.81,tone,true,-1,true)
	draw_circle(p+Vector2(-.28,-.43)*radius,radius*.26,tone.lightened(.75),true,-1,true)

func _spark(p: Vector2, k: float, tone: Color) -> void:
	var points := PackedVector2Array()
	for step: int in 8:
		points.append(p+Vector2.from_angle(PI*.25*step)*k*(1. if step%2==0 else .30))
	draw_colored_polygon(points,tone)

func _medal(p: Vector2,tone: Color) -> void:
	_gem(p,44,AMBER)
	_gem(p,33,tone)

func _orbital(p: Vector2, radius: float, tone: Color) -> void:
	draw_arc(p,radius,0,TAU,64,Color(tone,.32),22,true)
	draw_arc(p,radius,0,TAU,64,tone,8,true)
	draw_arc(p,radius,0,TAU,64,CREAM,3,true)

func _helm(tone: Color) -> void:
	var cap := PackedVector2Array()
	for i: int in 33:
		cap.append(Vector2(256,144)+Vector2.from_angle(PI+i*PI/32)*Vector2(116,126))
	_shape(cap,tone)
	draw_arc(Vector2(256,133),95,PI*1.10,PI*1.36,20,tone.lightened(.5),15,true)
	_shape([Vector2(223,141),Vector2(289,141),Vector2(272,14),Vector2(240,14)],tone.lightened(.42))
	_line([Vector2(126,152),Vector2(256,137),Vector2(386,152)],tone,26)
	_gem(Vector2(256,137),14,CREAM)

func _tie(tone: Color, bow: bool = true) -> void:
	if bow:
		for side: int in [-1,1]:
			var x := 256+side*74
			_shape([Vector2(x,382),Vector2(x,456),Vector2(256,421)],tone)
	else:
		_shape([Vector2(256,393),Vector2(290,454),Vector2(256,486),Vector2(222,454)],tone)
	_gem(Vector2(256,417),19,tone.lightened(.2))

func _label(text: String, tone: Color) -> void:
	var face := preload("res://assets/fonts/Nunito_700Bold.ttf")
	_line([Vector2(182,427),Vector2(330,427)],DARK,55)
	draw_string(face,Vector2(182,441),text,HORIZONTAL_ALIGNMENT_CENTER,148,44,tone)

func _draw() -> void:
	if hat:
		draw_texture_rect(hat,HATS[id][1],false)
	match id:
		"office_poop": _tie(BLUE,false)
		"ceo_poop": _tie(RED)
		"toilet_tycoon": _tie(MINT,false)
		"developer_poop": _label("</>",MINT)
		"404_poop": _label("404",RED)
		"the_final_poop":
			_orbital(Vector2(256,268),248,AMBER)
			for i: int in 8:
				_spark(Vector2(256,268)+Vector2.from_angle((i+.5)*PI*.25)*248,34,CREAM)
		"corny_poop":
			for p: Vector2 in [Vector2(96,341),Vector2(320,125),Vector2(172,174),Vector2(357,408),Vector2(166,401),Vector2(418,328)]:
				_gem(p,16,AMBER)
		"burrito_poop":
			_shape([Vector2(58,356),Vector2(258,411),Vector2(451,329),Vector2(434,439),Vector2(315,472),Vector2(170,465),Vector2(76,440)],CREAM)
			_line([Vector2(87,363),Vector2(242,406),Vector2(393,442)],Color("#D29444"),9)
			for p: Vector2 in [Vector2(101,360),Vector2(148,373),Vector2(388,355),Vector2(420,342)]:
				_gem(p,16,MINT if p.x < 130 or p.x > 400 else RED)
		"taco_poop":
			_shape([Vector2(151,117),Vector2(195,51),Vector2(223,15),Vector2(291,15),Vector2(317,51),Vector2(359,117)],AMBER)
			_line([Vector2(169,91),Vector2(334,91)],RED,17)
			_line([Vector2(72,90),Vector2(117,126),Vector2(391,126),Vector2(440,90)],AMBER,34)
			for x: int in range(128,392,32):
				_gem(Vector2(x,126),7,MINT if x%64 else RED)
		"coffee_poop":
			var cup := Vector2(382,388)
			draw_arc(cup+Vector2(43,0),24,0,TAU,26,DARK,21,true)
			draw_arc(cup+Vector2(43,0),24,0,TAU,26,CREAM,11,true)
			_shape([cup+Vector2(-53,-36),cup+Vector2(47,-36),cup+Vector2(32,44),cup+Vector2(-42,44)],CREAM)
			_line([cup+Vector2(-42,-29),cup+Vector2(37,-29)],Color("#74332B"),9)
			_gem(cup+Vector2(-5,8),17,Color("#A75C30"))
			for dx: int in [-21,9]:
				var top := cup+Vector2(dx,-53)
				draw_polyline([top,top+Vector2(6,-15),top+Vector2(-3,-29),top+Vector2(6,-45)],CREAM,5,true)
		"construction_poop": _helm(AMBER)
		"knight_poop":
			_helm(STEEL)
			_shape([Vector2(184,398),Vector2(328,398),Vector2(297,462),Vector2(215,462)],STEEL)
			for x: int in [226,256,286]:
				draw_line(Vector2(x,414),Vector2(x,445),DARK,10,true)
		"viking_poop":
			_helm(STEEL)
			for s: int in [-1,1]:
				_shape([Vector2(256+s*83,87),Vector2(256+s*157,73),Vector2(256+s*183,-1),
					Vector2(256+s*184,89),Vector2(256+s*119,151)],CREAM)
		"samurai_poop":
			_helm(RED)
			_line([Vector2(107,7),Vector2(256,134),Vector2(405,7)],AMBER,19)
			_gem(Vector2(256,124),20,RED)
		"chef_poop":
			for p: Vector2 in [Vector2(183,61),Vector2(329,61),Vector2(256,24)]:
				_gem(p,62,Color.WHITE)
			_line([Vector2(166,126),Vector2(346,126)],CREAM,40)
			_tie(RED)
		"doctor_poop":
			_line([Vector2(145,139),Vector2(368,139)],Color.WHITE,26)
			_gem(Vector2(308,134),46,STEEL)
			_gem(Vector2(308,134),10,BLUE)
			_line([Vector2(114,352),Vector2(161,413),Vector2(320,435),Vector2(401,340)],BLUE,13)
			_gem(Vector2(266,426),29,STEEL)
		"cowboy_poop":
			_shape([Vector2(135,135),Vector2(190,16),Vector2(256,39),Vector2(322,16),Vector2(377,135)],Color("#B8612C"))
			_line([Vector2(167,89),Vector2(345,89)],RED,20)
			_line([Vector2(49,92),Vector2(161,138),Vector2(351,138),Vector2(463,92)],Color("#DE8742"),29)
			_medal(Vector2(256,112),AMBER)
			_spark(Vector2(256,112),26,CREAM)
		"cactus_poop":
			for s: int in [-1,1]:
				var p := Vector2(256+s*181,303)
				_line([p,p+Vector2(s*56,-25),p+Vector2(s*56,-88)],Color("#32BB50"),42)
				_gem(p+Vector2(s*56,-88),21,Color("#32BB50"))
			for i: int in 6:
				_gem(Vector2(205,96)+Vector2.from_angle(i*TAU/6.)*31,19,PINK)
			_gem(Vector2(205,96),22,AMBER)
		"rainbow_poop":
			for i: int in 6:
				draw_arc(Vector2(256,175),179-i*13,PI,TAU,64,[RED,AMBER,CREAM,MINT,BLUE,PURPLE][i],13,true)
			for s: int in [-1,1]:
				_gem(Vector2(256+s*149,164),34,Color.WHITE)
		"disco_poop":
			_gem(Vector2(256,80),69,PURPLE)
			for y: int in range(-1,2):
				for x: int in range(-1,2):
					draw_rect(Rect2(245+x*26,69+y*26,22,22),[PINK,BLUE,AMBER][posmod(x+y,3)])
			for p: Vector2 in [Vector2(151,70),Vector2(357,97),Vector2(408,402)]:
				_spark(p,33,CREAM)
		"ghost_poop":
			for s: int in [-1,1]:
				var p := Vector2(256+s*183,157)
				_gem(p,40,Color.WHITE)
				for k: int in [-1,1]:
					draw_circle(p+Vector2(15*k,0),8,DARK,true,-1,true)
				_spark(p+Vector2(39*s,-58),19,CREAM)
		"zombie_poop":
			_line([Vector2(121,381),Vector2(228,447)],Color("#915A68"),8)
			for i: int in 4:
				var p := Vector2(132+i*25,390+i*15)
				draw_line(p-Vector2(12,-18),p+Vector2(12,-18),DARK,8,true)
			_line([Vector2(131,162),Vector2(331,79)],CREAM,38)
			_line([Vector2(166,84),Vector2(344,158)],CREAM,39)
		"vampire_poop":
			for s: int in [-1,1]:
				_shape([Vector2(256+s*112,425),Vector2(256+s*223,240),Vector2(256+s*219,416)],RED)
			_medal(Vector2(256,423),RED)
		"pumpkin_poop":
			_line([Vector2(246,102),Vector2(272,16),Vector2(332,4)],Color("#669738"),33)
			_shape([Vector2(265,53),Vector2(186,19),Vector2(138,84),Vector2(215,98)],Color("#8FC735"))
		"santa_poop":
			_shape([Vector2(139,126),Vector2(238,-12),Vector2(304,-17),Vector2(412,92),Vector2(302,70),Vector2(371,126)],RED)
			_line([Vector2(127,140),Vector2(381,140)],Color.WHITE,40)
			_gem(Vector2(408,92),34,Color.WHITE)
		"unicorn_poop":
			_shape([Vector2(209,126),Vector2(256,-50),Vector2(301,126)],AMBER)
			for i: int in 3:
				_line([Vector2(221+i*7,111-i*38),Vector2(290-i*7,92-i*38)],CREAM,11)
			for pos: Vector2 in [Vector2(166,83),Vector2(357,38),Vector2(327,118)]: _spark(pos,32,Color.WHITE)
		"alien_poop":
			for s: int in [-1,1]:
				_line([Vector2(256+s*55,127),Vector2(256+s*104,16)],MINT,14)
				_gem(Vector2(256+s*104,16),31,PURPLE)
		"astronaut_poop":
			_orbital(Vector2(256,243),220,Color.WHITE)
			draw_arc(Vector2(256,243),201,3.8,4.52,20,Color("#ffffff99"),15,true)
			for s: int in [-1,1]:
				_gem(Vector2(256+s*221,258),34,STEEL)
		"cyber_poop","glitch_poop":
			var glitch := id == "glitch_poop"
			for s: int in [-1,1]:
				for i: int in 4:
					var p := Vector2(256+s*(117+i*21),121+i*77)
					if glitch:
						draw_rect(Rect2(p,Vector2(62*s,13).abs()),PINK)
						draw_rect(Rect2(p-Vector2(35,12),Vector2(74,19)),BLUE)
					else:
						_line([p,p+Vector2(s*39,-24),p+Vector2(s*64,-24)],MINT,7)
						_gem(p+Vector2(s*67,-24),10,MINT)
		"pixel_poop":
			for i: int in 5:
				draw_rect(Rect2(136+i*48,65+(i%2)*43,48,75-(i%2)*43),AMBER)
			draw_rect(Rect2(136,140,240,26),AMBER)
			draw_rect(Rect2(240,112,32,32),RED)
		"nuclear_poop":
			var p := Vector2(256,114)
			_gem(p,70,AMBER)
			draw_circle(p,12,DARK)
			for i: int in 3:
				draw_arc(p,38,i*TAU/3.,i*TAU/3.+PI/3.,12,DARK,38,true)
		"black_hole_poop","void_poop","holographic_poop","multiverse_poop":
			var tint: Color = {"black_hole_poop":AMBER,"void_poop":PURPLE,"holographic_poop":BLUE,"multiverse_poop":PINK}[id]
			var copies := 2 if id == "multiverse_poop" else 1
			for i: int in copies:
				draw_set_transform(Vector2(256,178),.25 if i else -.25,Vector2(1,.59))
				_orbital(Vector2.ZERO,254,BLUE if i else tint)
				_spark(Vector2(-246,60),32,CREAM)
			draw_set_transform(Vector2.ZERO)
			if id == "holographic_poop":
				for y: int in range(134,400,17): draw_line(Vector2(89,y),Vector2(423,y),Color("#8fedff47"),4)
		"time_traveller_poop":
			var p := Vector2(362,392)
			_medal(p,CREAM)
			_line([p-Vector2(0,23),p,p+Vector2(18,9)],DARK,3)
		"schrodingers_poop":
			for s: int in [-1,1]:
				_shape([Vector2(256+s*63,133),Vector2(256+s*155,18),Vector2(256+s*170,172)],PINK)
				for y: int in [-1,0,1]:
					draw_line(Vector2(256+s*146,329),Vector2(256+s*232,330+31*y),CREAM,6,true)
