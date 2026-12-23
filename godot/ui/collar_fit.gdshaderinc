// In the 400 px garment frame, the raised edges sit behind the cheeks.
// The same boundary controls the visible front lip and its contact shadow.
uniform int collar_type : hint_enum("Flat", "Cape", "Seal") = 0;
const int CAPE = 1;

// Leave the painted cheek intact, then tuck the lower tier under the clothes.
float cheek_inset(float y) {
	float cheek = max(y - 214., 0.);
	float taper = collar_type == 0 ? .004 : .005;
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
