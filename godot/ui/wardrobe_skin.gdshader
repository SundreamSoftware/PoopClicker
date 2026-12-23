shader_type canvas_item;
render_mode unshaded;
#include "res://ui/wardrobe_fit.gdshaderinc"

// The costume mask stores cheek ink, backing coverage, lining type and
// silhouette coverage in RGBA. All geometry is in the 400 px authoring frame.
uniform sampler2D skin : source_color, filter_linear_mipmap, repeat_disable;
uniform vec4 region;
uniform vec4 bounds;
uniform int costume;
varying vec2 point;
varying vec4 tint;

void vertex() {
	point = VERTEX;
	tint = COLOR;
}

bool inside(vec2 p, vec4 box) {
	return all(greaterThanEqual(p,box.xy)) && all(lessThan(p,box.xy+box.zw));
}

void fragment() {
	vec4 mask = texture(TEXTURE, UV);
	vec2 local = (point-bounds.xy)/bounds.zw;
	// Continue the lower tier through the two openings between the bandages.
	if (costume == 33) {
		if (inside(point,vec4(352.,300.,28.,21.))) {
			local = (point + vec2(-62.,19.)) / vec2(334.,381.);
		} else if (inside(point,vec4(265.,358.,41.,17.))) {
			local = (point + vec2(-39.,-14.)) / vec2(334.,381.);
		}
	}
	vec4 body;
	if (profile_index >= 0) {
		vec3 mapped = fit_swirl(local * vec2(334.,381.), 334., vec2(320.), 334.);
		body = vec4(texture(skin, mapped.xy).rgb, mapped.z);
	} else {
		body = texture(skin, region.xy+clamp(local,vec2(0.),vec2(1.))*region.zw);
	}
	if (!inside(local,vec4(0.,0.,1.,1.))) body.a = 0.;
	vec3 liner = vec3(40.,21.,27.);
	if (costume == 26) liner = vec3(49.,73.,97.);
	if (costume == 37) liner = vec3(20.,36.,52.);
	if (costume == 34) liner = mix(vec3(48.,18.,62.),vec3(40.,19.,52.),mask.b);
	float under = mask.g*(1.-body.a);
	float opacity = body.a+under;
	vec3 rgb = (body.rgb*body.a + liner/255.*under)/max(opacity,0.0001);
	COLOR = vec4(mix(rgb,vec3(37.,20.,27.)/255.,mask.r),mask.a*opacity)*tint;
}
