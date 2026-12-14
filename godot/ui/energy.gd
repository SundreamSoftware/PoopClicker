extends Node2D
## Separate burst and fists, all drawn inside the field even at maximum squash.
const TINTS := {
	"basic":"AD5B27","wood":"AD5925","stone":"8F897E","gold":"FFBF13",
	"diamond":"76C6FD","emerald":"0ED15C","cosmic":"9C41F9","ooze":"B9ED18",
	"pink":"FF7EB7","rainbow":"ED6DD2","lava":"EB5022","obsidian":"423A68",
	"black_crystal":"1C4E7F","pearl":"F6D0E0","strawberry_jam":"F13655",
}
var bronze: Color
var overdrive := false

func tint(texture_id: String, modifier: Color) -> void:
	bronze = Color(TINTS.get(texture_id,"AD5B27")) * modifier
	queue_redraw()

func _draw() -> void:
	var center := Vector2(256,260)
	var fire := Color("#FF6E36") if overdrive else Color("#FDD75A")
	for i: int in 24:
		var ray := Vector2.from_angle(i * TAU / 24.)
		var reach := 286 if i % 2 == 0 else 242
		var outer := center + ray * reach
		var base := center + ray * 64
		var wing := ray.orthogonal() * 37
		draw_polygon(PackedVector2Array([base-wing,outer,base+wing]),
			PackedColorArray([fire,Color(fire,0),fire]))
	for side: int in [-1,1]:
		var elbow := Vector2(256+side*160,376)
		var fist := Vector2(256+side*294,313 if not overdrive else 276)
		var rim := bronze.darkened(.72)
		draw_line(elbow,fist,rim,43,true)
		draw_line(elbow,fist,bronze.darkened(.25),31,true)
		draw_line(elbow-Vector2(0,9),fist-Vector2(0,9),bronze,11,true)
		draw_circle(fist,37,rim,true,-1,true)
		draw_circle(fist,31,bronze.darkened(.25),true,-1,true)
		draw_circle(fist-Vector2(1,5),26,bronze,true,-1,true)
		draw_arc(fist,22,-2.62,-1.62,10,bronze.lightened(.68),6,true)
