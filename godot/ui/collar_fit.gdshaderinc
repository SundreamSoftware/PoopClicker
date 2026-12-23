// In the 400 px garment frame, the raised edges sit behind the cheeks.
// The same boundary controls the visible front lip and its contact shadow.
uniform int collar_type : hint_enum("None", "Cape", "Seal", "Hood", "Box", "Suit") = 0;
const int CAPE = 1;
const int SEAL = 2;
const int HOOD = 3;
const int BOX = 4;
uniform vec3 shoulder;

// Sample the same shoulder shape for the garment and the shadow on the skin.
vec2 shoulder_point(vec2 p) {
	float x = p.x - 200.;
	float weight = smoothstep(198., 224., p.y) * (1. - smoothstep(226., 344., p.y));
	float span = smoothstep(40., 151., abs(x)) * (1. - smoothstep(132., 210., abs(x)));
	float tilt = shoulder.z * sign(x) * (1. - smoothstep(122., 150., abs(x)));
	float rise = (shoulder.y + tilt) * smoothstep(40., 164., abs(x));
	return p + vec2(-sign(x) * shoulder.x * span, rise) * weight;
}

// Leave the painted cheek intact, then tuck the lower tier under the clothes.
float cheek_inset(float y) {
	float cheek = max(y - 214., 0.);
	float taper = collar_type == CAPE || collar_type == SEAL ? .005 : .004;
	return min(18., taper * cheek * cheek);
}

// The lower tier ends behind the opaque shoulders, clear of the exposed art.
float under_shirt(float y) {
	return 117. - 1.8 * (y - 278.);
}

float cheek_distance(vec2 p) {
	return min(139. - cheek_inset(p.y), under_shirt(p.y)) - abs(p.x - 200.);
}

float collar_height(float offset_x) {
	float x = offset_x / 100.;
	if (collar_type == CAPE) {
		// Keep the pointed top of the ruby in front of the cape.
		return min(308. - 29. * x * x, 291. + 73. * abs(x));
	}
	float square = x * x;
	return 295. - square * (18. + 5.2 * square);
}

// Measured front edges, in source artwork coordinates. Only hide the lining.
float wrapped_lip(vec2 p) {
	float x = abs(p.x - 200.);
	if (collar_type == HOOD) {
		float side = max(0., x - 69.);
		return 296.5 - .00092 * x * x - .0045 * side * side;
	}
	if (collar_type == BOX) {
		float side = max(0., x - 58.);
		return 294. - .0009 * x * x - .004 * side * side;
	}
	// The suit has a straight shirt collar between the green lapels.
	float side = max(0., x - 68.);
	return 287. - .004 * side * side;
}
