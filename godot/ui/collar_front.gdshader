shader_type canvas_item;
render_mode unshaded;
#include "res://ui/collar_fit.gdshaderinc"

varying vec2 point;
varying vec4 tint;

void vertex() {
	point = VERTEX;
	tint = COLOR;
}

void fragment() {
	vec2 uv = UV;
	float x = point.x - 200.;
	vec2 cloth = point;
	if (shoulder.x > 0.) {
		cloth = shoulder_point(point);
		uv += (cloth - point) * TEXTURE_PIXEL_SIZE;
	} else if (point.y > 220.) {
		if (collar_type == CAPE) {
			// Lower the clasp while keeping the cape hem at y=389.
			uv.y -= (389. - point.y) * .065 * TEXTURE_PIXEL_SIZE.y;
		} else {
			// Tighten just the neck seal. Keep the belt and badge in place.
			float inset = x * .088 * (1. - smoothstep(245., 330., point.y));
			uv.x += (clamp(x + inset, -200., 200.) - x) * TEXTURE_PIXEL_SIZE.x;
		}
	}
	vec4 color = texture(TEXTURE, uv);
	if (collar_type != 0) {
		float depth = shoulder.x > 0. ? wrapped_lip(cloth) - cloth.y : collar_height(x) - point.y;
		float hidden = min(depth, cheek_distance(point) - 1.8);
		float aa = max(.6, fwidth(hidden) * .58);
		if (point.y > 220.) {
			color.a *= 1. - smoothstep(-aa, aa, hidden);
			if (shoulder.x > 0.) {
				color.rgb *= 1. - .45 * smoothstep(-2.8, 0., hidden);
			}
		}
	}
	COLOR = color * tint;
}
