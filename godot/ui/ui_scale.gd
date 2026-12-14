class_name UiScale
extends RefCounted
## Zoom relative to the default layout on the current device. Even at 100% a
## small window may need a subpixel scale to fit the minimum play area.

const MIN_SIZE := Vector2(360,580)


static func _cap(pixels: Vector2i) -> float:
	var usable := Vector2(pixels)
	if OS.has_feature("mobile"):
		var area := DisplayServer.get_display_safe_area()
		var screen := DisplayServer.screen_get_size()
		if area.has_area() and screen.x > 0 and screen.y > 0:
			usable *= Vector2(area.size) / Vector2(screen)
	return maxf(0.01,minf(usable.x / MIN_SIZE.x,usable.y / MIN_SIZE.y))


static func _base(pixels: Vector2i) -> float:
	var target := Vector2(1140,800) if pixels.x >= pixels.y else Vector2(404,760)
	var fit := minf(pixels.x / target.x,pixels.y / target.y)
	return minf(maxf(fit,1.0),_cap(pixels))


static func limit(pixels: Vector2i) -> float:
	return minf(1.25,floorf(100.0 * _cap(pixels) / _base(pixels) + 0.0001) / 100.0)


static func effective(pixels: Vector2i, requested: float) -> float:
	return clampf(requested,0.85,limit(pixels))


static func logical_size(pixels: Vector2i, requested: float) -> Vector2i:
	var scale := _base(pixels) * effective(pixels,requested)
	return Vector2i((Vector2(pixels) / scale).round())
