shader_type canvas_item;
uniform float closed : hint_range(0, 1) = 0.0;

// Only the neutral face has a clear band between brows and mouth.
void fragment() {
	vec2 uv = UV;
	if (uv.y > 0.31 && uv.y < 0.77) {
		uv.y = 0.54 + (uv.y - 0.54) / (1.0 - 0.93 * closed);
		COLOR = uv.y > 0.31 && uv.y < 0.77 ? texture(TEXTURE, uv) : vec4(0.0);
	}
}
