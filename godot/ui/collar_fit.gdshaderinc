// In the 400 px garment frame, the raised edges sit behind the cheeks.
// The same boundary controls the visible front lip and its contact shadow.
uniform int collar_type : hint_enum("Flat", "Cape", "Seal") = 0;
const int CAPE = 1;
uniform float taper;

float cheek_distance(vec2 p) {
	float depth = max(p.y - 216., 0.);
	float side = 138. + max(206. - p.y, 0.) * .35 - taper * depth * depth;
	return side - abs(p.x - 200.);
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
