// Asphalt for every street. Weathered grey with aggregate grain, darker
// repair patches, polished wheel paths, oil drips down the
// middle of each lane and road grime along the gutters. Near the camera,
// street furniture from the street-marks array
// (include/street_marks.gdshaderinc): manhole covers down the lanes and in
// junctions, storm drains along the gutters.
//   UV   = metres * 0.25 (world position)
//   UV2  x = metres from the right-hand curb, or -1 in a junction box
//        y = the street's half width (negative on one-way streets)
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

#include "res://shaders/include/detail.gdshaderinc"
#include "res://shaders/include/street_marks.gdshaderinc"

// Four tiling fbm patterns (textures/ground/noise.png, the ground's): the
// broad blotches are read from it, one texture read where d_fbm is twelve
// hashes a pixel (docs/world_art.md W10). gn(p).r is d_fbm(p)'s kind.
uniform sampler2D ground_noise : filter_linear_mipmap, repeat_enable;

vec4 gn(vec2 p) {
	return texture(ground_noise, p * (1.0 / 32.0));
}

// 0.25: darker than the sidewalks and walls, so the bottom half of the
// screen is the calm part of the picture, as streets are (0.3 read as a
// light grey sheet in the sun).
uniform vec3 base_color : source_color = vec3(0.25, 0.258, 0.266);

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = wpos.xz;
	float px = length(fwidth(p)); // metres per pixel here
	float fine_ok = 1.0 - smoothstep(0.02, 0.08, px);

	// Big soft blotches of older and newer surface.
	float big = gn(p * 0.07).r;
	vec3 c = base_color * (0.92 + 0.14 * big); // Painted Island: soft patches, no grain
	float rough = 0.93;
	float h = 0.0;
	// Aggregate (light and dark stones in the binder): close-up detail,
	// faded out by a few metres a pixel, so only worked out where it shows.
	float grain = 0.5;
	if (fine_ok > 0.0) {
		grain = d_noise(p * 45.0);
		c *= mix(1.0, 0.97 + 0.06 * grain, fine_ok * 0.7);
		// (Hairline cracks went with the calmer style: docs/style.md.)
	}

	// Repair patches: a few rectangles of darker, newer asphalt.
	vec2 cell = floor(p / 7.0);
	float pick = d_hash(cell + 3.7);
	if (pick < 0.1) {
		vec2 q = fract(p / 7.0);
		vec2 lo = vec2(0.1, 0.15) + 0.2 * vec2(d_hash(cell + 1.1), d_hash(cell + 2.3));
		vec2 hi = lo + vec2(0.15, 0.12) + 0.2 * vec2(d_hash(cell + 4.1), d_hash(cell + 5.9));
		vec2 e = min(q - lo, hi - q) * 7.0;
		float inside = step(0.0, min(e.x, e.y));
		float seam = inside * (1.0 - smoothstep(0.0, 0.06, min(e.x, e.y)));
		c = mix(c, c * 0.94, inside); // Painted Island: a patch, not a hole
		c *= 1.0 - seam * 0.25;
		h -= seam * 0.6;
	}

	// Where across the street are we?
	float across = UV2.x;
	float hw = abs(UV2.y);

	// Street furniture, near only: at most one read a pixel (a manhole
	// cover or a storm drain).
	vec2 dpx = dFdx(p);
	vec2 dpy = dFdy(p);
	float dax = dFdx(across);
	float day = dFdy(across);
	// Marks are bigger than the grain, so they fade out further away.
	float mark_ok = 1.0 - smoothstep(0.05, 0.14, px);
	if (mark_ok > 0.0) {
		// Manholes and drains go by the street's own lines: along it (from
		// the way `across` grows over the ground) and across it.
		vec4 fixture = vec4(0.5, 0.5, 0.5, 0.0);
		float fixture_layer = MARK_MANHOLE;
		float det = dpx.x * dpy.y - dpx.y * dpy.x;
		if (across >= 0.0 && hw > 0.5 && abs(det) > 1e-12) {
			vec2 g = vec2(dax * dpy.y - day * dpx.y, dpx.x * day - dpy.x * dax) / det;
			if (dot(g, g) > 0.25) {
				vec2 t = normalize(vec2(-g.y, g.x));
				float along = dot(p, t);
				float w = hw * 2.0;
				bool far_side = across > hw;
				float dc = far_side ? w - across : across;
				float lane = clamp(hw - 1.9, 1.7, 4.4);
				vec2 dq = vec2(dot(dpx, t), far_side ? -dax : dax);
				vec2 dqy2 = vec2(dot(dpy, t), far_side ? -day : day);
				// The gutter drain is off (docs/world_art.md, street marks): its
				// place came out as a speckled smear down the curb.
				if (false && dc < 1.2) {
					// A storm drain in the gutter every 25 m or so, on one side.
					float k = floor(along / 25.0);
					float hh = d_hash(vec2(k, floor(hw * 4.0)) + 41.0);
					if (hh < 0.85 && (hh < 0.42) == far_side) {
						float ac = (k + 0.25 + 0.5 * d_hash(vec2(k, 3.0))) * 25.0;
						vec2 q = vec2(along - ac, dc - 0.3) / 0.5;
						fixture = street_mark(q, dq / 0.5, dqy2 / 0.5, MARK_DRAIN);
						fixture_layer = MARK_DRAIN;
					}
				} else if (abs(dc - lane) < 0.6 && px < 0.03) { // near only: further out its place shimmers into stray bright pixels
					// A manhole cover in the middle of a lane every 35 m or so.
					float k = floor(along / 35.0);
					float hh = d_hash(vec2(k, floor(hw * 4.0)) + 57.0);
					if (hh < 0.7 && (hh < 0.35) == far_side) {
						float ac = (k + 0.2 + 0.6 * d_hash(vec2(k, 9.0))) * 35.0;
						vec2 q = vec2(along - ac, dc - lane) / 0.42;
						fixture = street_mark(q, dq / 0.42, dqy2 / 0.42, MARK_MANHOLE);
					}
				}
			}
		} else if (across < 0.0) {
			// Junctions: the odd manhole cover near the middle.
			vec2 jc = floor(p / 14.0);
			if (d_hash(jc + 61.0) < 0.3) {
				vec2 centre = (jc + 0.5 + (vec2(d_hash(jc + 1.7), d_hash(jc + 6.1)) - 0.5) * 0.4) * 14.0;
				fixture = street_mark((p - centre) / 0.42, dpx / 0.42, dpy / 0.42, MARK_MANHOLE);
			}
		}
		float fa = fixture.a * mark_ok;
		c = mix(c, c * fixture.rgb * 2.0, fa);
		h += fa * (fixture.r * 2.0 - 1.0) * 0.6;
		rough = mix(rough, MARK_ROUGH[int(fixture_layer)], fa);
	}
	if (across >= 0.0 && hw > 0.5) {
		float w = hw * 2.0;
		float dc = min(across, w - across); // metres from the nearest curb
		// The travel lane's centre, measured from each curb: wide streets
		// have a parking lane against the curb first.
		float lane = clamp(hw - 1.9, 1.7, 4.4);
		// Wheel paths: smoother and a touch darker where the tyres run.
		float wp = exp(-pow((dc - (lane - 0.82)) / 0.32, 2.0)) + exp(-pow((dc - (lane + 0.82)) / 0.32, 2.0));
		c *= 1.0 - 0.1 * wp;
		rough -= 0.05 * wp; // Painted Island: a hint, not a glare into the sun
		// Oil drips down the middle of the lane.
		float drip = exp(-pow((dc - lane) / 0.35, 2.0)) * smoothstep(0.45, 0.85, gn(p * 0.9 + 11.0).g);
		rough -= 0.0 * drip;
		// Gutter: grit and dust along the curb, with a seam at the curb itself.
		float gutter = 1.0 - smoothstep(0.05, 0.55, dc);
		c = mix(c, c * 0.88, gutter * 0.6);
		c *= 1.0 - (1.0 - smoothstep(0.0, 0.06, dc)) * 0.35;
	} else if (across < 0.0) {
		// Junction box: turning traffic polishes it unevenly.
		float wear = gn(p * 0.25 + 7.0).b;
		rough -= 0.12 * smoothstep(0.4, 0.8, wear);
		c *= 1.0 - 0.08 * smoothstep(0.4, 0.8, wear);
	}

	ALBEDO = c;
	ROUGHNESS = rough;
	SPECULAR = 0.3;
	if (gfx_detail > 0.5 && fine_ok > 0.0) {
		float grain_h = (grain - 0.5) * 0.08 * fine_ok; // no glitter on the tarmac
		NORMAL = d_bump(NORMAL, VERTEX, h * 0.01 + grain_h * 0.004, 1.0);
	}
}
