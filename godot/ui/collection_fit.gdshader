shader_type canvas_item;
render_mode unshaded;

// The hat clips the same full-skin UVs, even in a 192 px thumbnail.
uniform vec4 bounds;
uniform float hat_cut;
uniform sampler2D garment : filter_linear_mipmap, repeat_disable;
uniform vec4 cell;
#include "res://ui/collar_fit.gdshaderinc"
#include "res://ui/wardrobe_fit.gdshaderinc"
uniform sampler2D pattern : source_color, filter_linear_mipmap, repeat_disable;
uniform vec4 pattern_region;
// Width and height of the source art and width of the bare skin on stage.
uniform vec3 pattern_size;
varying vec4 tint;

void vertex() {
	tint = COLOR;
}

void fragment() {
	if (UV.y < hat_cut) discard;
	vec2 p = bounds.xy + UV * bounds.zw;
	// Tuck the lower coil inside the collar using only the silhouette.
	// Sampling colour here would smear a few rows across the entire chin.
	float below = max(0., p.y - 192.);
	vec2 source = UV;
	source.y -= (below - below / (1. + below * .012)) / bounds.w;
	// Shape the outer cheeks using the original antialiased edge. Keep
	// the texture in the middle of the face at its original width.
	float dx = p.x - 200.;
	source.x += sign(dx) * smoothstep(66., 126., abs(dx)) * cheek_inset(p.y) / bounds.z;
	source.x = clamp(source.x, 0., 1.);
	vec3 mapped = fit_swirl(vec2(source.x * bounds.z, p.y - bounds.y), bounds.z, pattern_size.xy, pattern_size.z);
	vec3 paint = texture(pattern, pattern_region.xy + mapped.xy * pattern_region.zw).rgb;
	vec4 skin = vec4(paint, texture(TEXTURE, source).a);
	float rim = smoothstep(.60, .97, textureLod(TEXTURE, source, 1.6).a);
	// The same atlas cell casts the contact shadow under the brim and collar.
	float shade;
	if (shoulder.x > 0. && p.y > 220.) {
		vec2 cloth = shoulder_point(p);
		shade = textureLod(garment, cell.xy + (cloth + vec2(0., 6.)) * cell.zw, 3.8).a;
		if (collar_type != 0) {
			shade = min(shade, smoothstep(-19., 3., cloth.y - wrapped_lip(cloth)));
		}
	} else if (collar_type != 0 && p.y > 220.) {
		shade = .85 * smoothstep(-16., 4., p.y - collar_height(dx));
	} else {
		shade = textureLod(garment, cell.xy + p * cell.zw, 3.6).a;
	}
	vec3 color = skin.rgb * (1. - shade * .60);
	skin.rgb = mix(vec3(.105, .036, .064), color, rim);
	skin.a *= smoothstep(-1., 1., under_shirt(p.y) - abs(dx));
	COLOR = skin * tint;
}
