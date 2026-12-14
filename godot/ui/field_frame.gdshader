shader_type canvas_item;
render_mode unshaded;

// Only the outer edge needs a mask. The interior samples no screen texture.
uniform vec2 extent;
uniform vec4 surround : source_color;
void fragment() {
	vec2 p = (abs(UV-0.5)-0.5) * extent;
	vec2 d = p + vec2(18.0);
	float distance_to_edge = length(max(d,0.0)) + min(max(d.x,d.y),0.0) - 18.0;
	float border = smoothstep(-1.6,-0.5,distance_to_edge);
	float edge = smoothstep(-0.5,0.4,distance_to_edge);
	vec3 trim = mix(vec3(0.13,0.22,0.28),vec3(0.28,0.40,0.45),1.0-UV.y);
	COLOR = vec4(mix(trim,surround.rgb,edge),border);
}
