shader_type canvas_item;

// The hard-cut P4 sprites include some opaque white pixels from a light matte.
// A fixed source-space coverage sample detects the outer band without keying
// highlights in the interior. Keep the original filtered alpha for antialiasing.
uniform vec4 ink : source_color;
varying vec3 tint;

void vertex() {
	tint = COLOR.rgb;
}

void fragment() {
	float coverage = textureLod(TEXTURE, UV, 3.0).a;
	COLOR.rgb = mix(ink.rgb * tint, COLOR.rgb, smoothstep(0.77, 0.98, coverage));
}
