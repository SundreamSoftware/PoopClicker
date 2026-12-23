shader_type canvas_item;

// Keep highlights inside the silhouette when mipmaps blend the ink at small sizes.
void fragment() {
	float coverage = textureLod(TEXTURE, UV, 1.6).a;
	COLOR.rgb = mix(vec3(.10,.04,.07), COLOR.rgb, smoothstep(.60,.97, coverage));
}
