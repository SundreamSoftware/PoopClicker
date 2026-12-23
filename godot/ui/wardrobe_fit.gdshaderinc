// The two collections have different swirl heights and outlines. Map the
// outer 62 px towards the target silhouette without stretching the centre.
// See tools/godot/bake_wardrobe_profiles.gd for the scanline landmarks.
uniform sampler2D profile_table : filter_nearest, repeat_disable;
uniform int profile_index = -1;

vec2 profile_values(ivec2 lookup_position) {
	vec4 data = texelFetch(profile_table, lookup_position, 0) * 255.;
	return (data.rb * 256. + data.ga) / 64.;
}

// Interpolate decoded positions. Filtering the split bytes produces visible
// steps on renderers that round the high byte before decoding.
vec2 profile_row(ivec2 lookup_position, float t) {
	return mix(profile_values(lookup_position), profile_values(lookup_position + ivec2(1,0)), t);
}

// Return source UV and target silhouette coverage, in local skin coordinates.
vec3 fit_swirl(vec2 pixel, float target_width, vec2 source_size, float natural_width) {
	float y = clamp(pixel.y - .5, 0., 380.);
	ivec2 lookup_position = ivec2(min(int(y),379), profile_index * 3);
	float t = y - float(lookup_position.x);
	vec2 target = profile_row(lookup_position, t);
	vec2 original = profile_row(lookup_position + ivec2(0,1), t);
	float sy = profile_row(lookup_position + ivec2(0,2), t).x;
	vec2 edge = vec2(pixel.x - target.x, target.y - pixel.x);
	float margin = clamp((target.y - target.x) * .45, .01, 62.);
	float ratio = source_size.x / natural_width;
	float offset = (natural_width - target_width) * .5 * ratio;
	vec2 weight = 1. - smoothstep(vec2(0.), vec2(margin), edge);
	float sx = pixel.x * ratio + offset + dot(original - (target * ratio + offset), weight);
	sx = clamp(sx, original.x + .5, max(original.x + .5, original.y - .5));
	float coverage = clamp(min(edge.x,edge.y) + .5, 0., 1.);
	return vec3(vec2(sx,sy)/source_size, coverage);
}
