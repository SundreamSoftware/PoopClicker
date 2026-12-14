shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;

varying vec2 point;
varying vec4 pulse;
varying vec3 state;

void vertex() {
	point = (VERTEX - vec2(256.0, 278.0)) / vec2(246.0, 220.0);
	state = COLOR.rga;
	// Two desynchronised sides. Use the same time base when the tap tier changes.
	pulse = sin(TIME * vec4(3.2, 3.8, 5.3, 5.9) + vec4(0.5, 2.8, 1.8, 0.2));
}

float glint(vec2 v, float scale) {
	vec2 d = abs(v * vec2(1.0, 0.72)) / scale;
	return 1.0 - smoothstep(0.77, 1.0, d.x + d.y + 13.0*d.x*d.y);
}

// Short, radially tapered slivers outside the fast ring.
float streak(vec2 delta, float span) {
	float x = abs(delta.x) / span;
	float y = abs(delta.y + 0.30 * delta.x);
	return 1.0 - smoothstep(0.009, 0.024, y + x*0.020);
}

float flare(float x) {
	return 1.0 / (1.0 + x*x);
}

void fragment() {
	float hot = state.y;
	vec2 wave = point.x < 0.0 ? pulse.xz : pulse.yw;
	vec2 p = vec2(abs(point.x), point.y);
	float r = length(p);
	float a = atan(-p.y, max(0.001, p.x));
	// Taper both ends of a luminous primary stroke and a finer outer strand.
	float local = a - 0.19 - wave.x*0.16;
	float taper = max(0.0, 1.0 - local*local*0.74);
	float d = r - 0.98 + a*0.057 - wave.y*0.018;
	float thin = max(0.0, 1.0 - 1.45*abs(a - 0.33 + wave.y*0.21));
	float outer = abs(d - 0.136 + a*0.092);
	float width = (0.022 + hot*0.019)*taper*taper;
	float feather = clamp(fwidth(r)*0.82, 0.004, 0.014);
	float arc = (1.0 - smoothstep(width-feather, width+feather, abs(d))) * min(taper*4.0,1.0);
	float trace = (1.0 - smoothstep(0.0, feather + 0.017*thin, outer))*min(1.0,thin*6.0);
	float core = (1.0 - smoothstep(0.0, width*0.60+feather, abs(d+0.006)))*taper;
	float haze = flare(d*10.0)*taper + flare(outer*21.0)*thin*0.54;
	// A moving highlight travelling along each rim and small independent sparks.
	float head = a - 0.48 - wave.x*0.32;
	float star = glint(vec2(head, d), 0.061 + 0.034*hot);
	star += glint(vec2(a + 0.29 + wave.y*0.12, r - 1.14), 0.041 + 0.014*wave.x);
	star += glint(vec2(a - 0.98 + wave.y*0.16, r - 1.066), 0.057 + 0.02*wave.x);
	float light = flare(17.0 * head)*flare(d*14.0);
	star += hot * streak(vec2(r - 1.17 - wave.y*0.032, a - 0.66 - wave.x*0.12), 0.094);
	star += hot * streak(vec2(r - 1.19 - wave.y*0.023, a - 0.54 - wave.x*0.12), 0.047);
	vec3 gold = mix(vec3(1.0,0.70,0.16), vec3(1.0,0.57,0.03), state.x);
	vec3 ember = mix(gold, vec3(1.0,0.14,0.02), hot*0.94);
	float alpha = min(1.0, arc + trace*(0.42 + 0.48*hot) + star);
	vec3 rgb = gold*alpha + ember*(haze*(0.43+0.44*hot) + light*0.66) + vec3(1.0,0.90,0.54)*(core + star + light);
	float edge = 1.0 - smoothstep(1.17, 1.31, r);
	COLOR = vec4(rgb,alpha) * (edge * state.z);
}
