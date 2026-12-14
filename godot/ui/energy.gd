extends Node2D
## A single back layer in the portrait's 512-unit stage. The shader clock
## continues between taps. Hidden portraits and reduced motion draw nothing.
const STREAMS := preload("res://ui/energy.gdshader")
const QUAD := Rect2(-72.0, -22.0, 656.0, 600.0)

var overdrive := false
var _warmth := 1.0

func tint(texture_id: String, modifier: Color) -> void:
	var cool := texture_id in ["black_crystal", "cosmic", "diamond", "obsidian"]
	_warmth = clampf((0.3 if cool else 1.0) + modifier.r - modifier.b, 0.0, 1.0)
	queue_redraw()

func _draw() -> void:
	# Keep collection thumbnails free of unused shader instances.
	if not material:
		var streams := ShaderMaterial.new()
		streams.shader = STREAMS
		material = streams
	draw_rect(QUAD, Color(_warmth, 1.0 if overdrive else 0.0, 0.0))
