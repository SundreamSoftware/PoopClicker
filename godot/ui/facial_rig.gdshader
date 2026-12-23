shader_type canvas_item;
render_mode unshaded;

// P4 reference canvas, 512 × 341. Brows pivot as solid pieces of the original
// artwork. The lids clip the moving irises. Mouth, teeth and tongue share a jaw.
uniform vec4 brow;  // inward angle, half spacing, height, furrow
uniform vec4 eyes;  // upper lid, slope, focus, charge
uniform vec4 lips;  // width and opening radii, centre, smile
uniform vec2 gaze;
uniform float blink;
uniform bool hide_eyes = false;
uniform bool still = false;
uniform float drop_end = 1.0;

varying vec2 point;
varying vec4 tint;
varying vec2 rotation;
varying vec2 bead;
const vec2 CANVAS = vec2(512.0, 341.333);
const vec3 INK = vec3(.115, .022, .012);
const vec3 IVORY = vec3(1., .978, .934);

void vertex() {
	tint = COLOR;
	point = (UV - .5) * CANVAS;
	rotation = vec2(cos(brow.x),sin(brow.x));
	float clock_time = still ? 0. : TIME;
	bead = fract(vec2(clock_time*.95, clock_time*1.21) + vec2(.37, .82));
}

float fill(float dist, float antialias) {
	return 1. - smoothstep(-antialias, antialias, dist);
}

float round_box(vec2 p, vec2 size, float radius) {
	vec2 d = abs(p) - size + radius;
	return length(max(d,vec2(0.))) + min(0.,max(d.x,d.y)) - radius;
}

vec4 eye(vec2 p, float side, float aa) {
	float focus = eyes.z;
	vec2 r = vec2(74. - focus*10., (65. - focus*4.)*(1. - blink*.78));
	vec2 v = p / r;
	float dist = (length(v) - 1.) * r.y;
	float line = mix(eyes.x - v.x*eyes.y + .067*v.x*v.x, .08 - .3*v.x*v.x, blink);
	float edge = (v.y - line) * r.y;
	// The orbit narrows as the lids meet. Keep the pupil round through a blink.
	vec2 look = vec2(gaze.x * side, gaze.y);
	vec2 iris = p - look + vec2(10. - focus*3., -6.);
	float norm = length(iris);
	float radius = 40. - 5.*focus;
	float u = norm / radius;
	vec3 sclera = mix(IVORY, vec3(.87,.75,.70), .77*smoothstep(.70,1.02,length(v)));
	sclera *= 1. - .18*fill(edge-13., 3.5);
	if (eyes.w>.42) {
		float veins = abs(v.y - .23 + abs(v.x-.83)*.8 - abs(v.x-.75)*1.62);
		float edge_tint = smoothstep(.58,.93,v.x)*smoothstep(.42,1.,eyes.w);
		sclera = mix(sclera,vec3(.99,.23,.14),edge_tint*(.27+.66*fill(veins-.011,.025)));
	}
	vec3 brown = mix(vec3(.24,.055,.014), vec3(.72,.286,.055), smoothstep(-.26,.91,iris.y/radius));
	brown = mix(brown,INK,fill(u-.56,.035));
	brown = mix(brown, INK, smoothstep(.87,.94,u));
	// Lightning flares in the pupil only at the peak of a sustained burst.
	if (eyes.w > .001) {
		vec2 b = vec2(iris.x*side, iris.y)/radius;
		float ray = abs(b.x + b.y*.82 + clamp(b.y*12.,-.21,.21) + .015);
		ray += max(0.,abs(b.y)-.62);
		brown += vec3(1.,.29,.009) * smoothstep(.35,1.,eyes.w) * (.74/(1.+12.*ray*ray) + fill(ray-.12,.055)*2.6);
		brown += vec3(1.,.82,.33) * fill(ray-.062,.031)*smoothstep(.6,1.,eyes.w);
	}
	vec2 shine = vec2(iris.x*side,iris.y);
	float white = fill(length((shine-vec2(18.,-1.-focus*12.))*vec2(.81,1.05))-9.,aa);
	white += fill(length(shine-vec2(11.,13.-focus*6.))-4.,aa);
	brown = mix(brown,vec3(1.),min(white,1.));
	vec3 globe = mix(sclera, brown, fill(norm - radius, aa));
	vec3 lid = mix(vec3(.72,.37,.22), vec3(1.,.74,.58), clamp(1.17-length(v)*1.04,0.,1.));
	lid = mix(lid,vec3(1.,.84,.64), fill(length(vec2((v.x-.49)*.53,(v.y+.62)-(v.x-.49)*.63))-.104,.04));
	lid *= 1. - .26*fill(-edge-10.,1.3);
	vec3 color = mix(lid, globe, fill(-edge,aa));
	float seam = max(abs(edge)-3.4, dist-4.);
	float shut = smoothstep(.60,1.,blink);
	color = mix(color, INK, fill(min(-dist - 5.,seam),aa));
	return vec4(color, fill(min(dist + shut*24.,seam),aa));
}

vec4 mouth(vec2 p, float aa) {
	float x = p.x/lips.x;
	float height = lips.y;
	float stress = smoothstep(32.,60.,height);
	p.y += lips.w*x*x;
	p.x *= 1. + smoothstep(13.,29.,height)*(.13-.26*stress)*p.y/height;
	float dist = round_box(p, lips.xy, height*.94);
	vec3 color = mix(vec3(.85,.265,.19),vec3(.39,.024,.044),smoothstep(8.,20.,height));
	color += vec3(.23,.25,.21)*fill(length(vec2(x*.39,p.y*.19+.35))-.25,.16);
	if (height > 9.) {
		vec2 n = p / lips.xy;
		float top = n.y+.17*x*x;
		vec3 inside = mix(vec3(.19,.012,.02),vec3(.54,.048,.045),smoothstep(.46,1.,abs(n.x)));
		// The tongue rises and cups at the centre as the jaw opens wider.
		vec2 arch = vec2((abs(n.x)-.20)*1.34, n.y-.74);
		float tongue = length(arch) - (.44+.43*stress);
		vec3 red = mix(vec3(.74,.035,.086),vec3(1.,.30,.29), smoothstep(.48,.78,length(arch)));
		red += vec3(.32,.43,.43)*fill(length((n-vec2(.39,.45-.50*stress))*vec2(.56,1.))-.056,.032);
		inside = mix(inside,red,fill(tongue,.04));
		float teeth = round_box(vec2(n.x,top+.87),vec2(.80,.86-.45*stress),.17);
		float lower = round_box(vec2(n.x,n.y-.10*x*x-1.),vec2(.85,.46*stress+.10),.12);
		teeth = min(teeth,lower);
		vec3 enamel = mix(IVORY,vec3(.77,.61,.58),.64*smoothstep(.69,.94,abs(n.y)));
		enamel -= vec3(.22,.25,.22)*smoothstep(.5,.96,stress)*fill(abs(fract(p.x*.037+.5)-.5)-.02,.06);
		inside = mix(inside, vec3(.11,.005,.01),fill(teeth-.077,.045));
		inside = mix(inside, enamel,fill(teeth,.047));
		color = mix(color,inside,smoothstep(9.,19.,height));
	}
	return vec4(mix(color,INK,fill(-dist-5.8,aa)),fill(dist,aa));
}

// A bead separates from the temple and accelerates down each cheek.
vec4 sweat(vec2 p, float phase, float strength, float aa) {
	p -= vec2(178. + 21.*phase,-74. + 184.*phase*phase);
	p.x -= .16*p.y;
	float radius = 13.*strength*smoothstep(0.,.20,phase);
	if (p.y < 0.) p *= vec2(1.-.034*p.y,.51);
	float d = length(p);
	vec3 color = mix(vec3(.07,.55,.97),vec3(.37,.95,1.),smoothstep(-10.,10.,p.y));
	color = mix(color,IVORY,fill(length(p+vec2(4.,2.))-3.,aa));
	color = mix(color,INK,fill(radius-d-2.7,aa));
	float opacity = smoothstep(.0,4.2,radius)*(1.-smoothstep(.8,1.,phase));
	if (drop_end < 1.) {
		opacity *= 1. - smoothstep(.82,drop_end,phase);
	}
	return vec4(color,fill(d-radius,aa)*opacity);
}

void fragment() {
	vec2 p = vec2(abs(point.x),point.y);
	float side = sign(point.x);
	float aa = max(.53,fwidth(point.x)*.69);
	// Mirroring the brows jumps across the texture at the centre line.
	// Sample with the original scale so that jump cannot select a blurry mip.
	vec2 tex_dx = dFdx(UV);
	vec2 tex_dy = dFdy(UV);
	vec4 color = vec4(0.);
	vec2 local = p - vec2(110.-eyes.z*19.,7.-eyes.z*39.);
	if (!hide_eyes && abs(local.x)<86. && abs(local.y)<72.) {
		color = eye(local,side,aa);
	}
	if (p.y < -34.) {
		vec2 v = p - brow.yz;
		vec2 q = vec2(dot(v,vec2(rotation.x,-rotation.y)),dot(v,rotation.yx));
		vec2 uv = vec2(.5)+(vec2(q.x*side,q.y)+vec2(120.*side,-103.))/CANVAS;
		if (uv.y < .303 && abs(q.x) < 79.) {
			vec4 ink = textureGrad(TEXTURE,uv,tex_dx,tex_dy);
			ink.rgb *= 1. - brow.w*.40;
			color = vec4(mix(color.rgb,ink.rgb,ink.a),max(color.a,ink.a));
		}
	}
	if (p.y>13. && p.x<106.) {
		vec4 lip = mouth(vec2(point.x,point.y-lips.z),aa);
		if (lip.a>0.) color = lip;
	}
	if (p.x>148. && eyes.w>.1) {
		vec4 drop = sweat(p, side<0. ? bead.x : bead.y, eyes.w, aa);
		if (drop.a>0.) color = drop;
	}
	COLOR = color * tint;
}
