shader_type canvas_item;
uniform bool vault = false;
varying vec4 tint;
void vertex() {
	tint = COLOR;
}
void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	float light = dot(tex.rgb,vec3(0.30,0.55,0.15));
	vec3 cold = mix(vec3(0.007,0.04,0.16), vec3(0.53,0.84,1.0),light*light);
	vec3 warm = mix(tex.rgb, vec3(light,light*0.52,light*0.44),0.50);
	COLOR = tint * vec4(vault ? cold : warm,1.0);
}
