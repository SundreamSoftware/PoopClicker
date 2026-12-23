shader_type canvas_item;
render_mode unshaded;

// The cropped body still samples full-skin UVs, even in a 192 px thumbnail.
uniform vec4 bounds;
uniform sampler2D garment : filter_linear_mipmap, repeat_disable;
uniform vec4 cell;
#include "res://ui/collar_fit.gdshaderinc"
varying vec4 tint;

void vertex() {
	tint = COLOR;
}

void fragment() {
	vec2 p = bounds.xy + UV * bounds.zw;
	// Continue the middle tier down to the neckline. The wide bottom tier
	// belongs inside the clothes, not outside the shoulders.
	float below = max(0., p.y - 192.);
	vec2 source = UV;
	source.y -= (below - below / (1. + below * .012)) / bounds.w;
	vec4 skin = texture(TEXTURE, source);
	float edge = cheek_distance(p);
	float aa = max(.65, fwidth(edge) * .55);
	float border = smoothstep(2.8 - aa, 3.8 + aa, edge);
	float rim = smoothstep(.60, .97, textureLod(TEXTURE, source, 1.6).a);
	// The same atlas cell casts the contact shadow under the brim and collar.
	float shade = textureLod(garment, cell.xy + p * cell.zw, 3.6).a;
	if (collar_type != 0 && p.y > 220.) {
		shade = .85 * smoothstep(-16., 4., p.y - collar_height(p.x - 200.));
	}
	vec3 color = skin.rgb * (1. - shade * .60) * mix(.65, 1., smoothstep(2., 23., edge));
	skin.rgb = mix(vec3(.105, .036, .064), color, min(border, rim));
	skin.a *= smoothstep(-aa, aa, edge);
	COLOR = skin * tint;
}
