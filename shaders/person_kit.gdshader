// People put together from the kit (tools/blender/people_kit.py,
// PeopleKit). The mesh is shared by everyone dressed alike: each vertex
// says which of the person's colours it takes (a palette slot), and the
// person's own colours, prints and face are set per person (instance
// uniforms, PeopleKit.dress), so a crowd costs a handful of meshes.
//
// Per vertex:
//   UV, CUSTOM2.x  the point's place on the body at rest (patterns stay
//              put on the clothes as people move; the paint overlay uses it)
//   CUSTOM2.y  round the body, for plaid, stripes and ribs
//   CUSTOM0    a print or the face: u, v across it, which (SPOT_*), extra
//              (the face: 0 his, 1 hers)
//   CUSTOM1    fabric pattern x 16 + the slot of its second colour, matte,
//              slot, shade (/ 2)
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

#include "res://shaders/include/detail.gdshaderinc"

uniform sampler2D prints : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D uniform_prints : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D faces : filter_linear_mipmap, repeat_disable;

// The person's colours (sRGB, as typed), in slot order.
instance uniform vec3 c_skin = vec3(0.87, 0.69, 0.57);
instance uniform vec3 c_hair = vec3(0.23, 0.16, 0.11);
instance uniform vec3 c_top = vec3(0.66, 0.16, 0.13);
instance uniform vec3 c_top2 = vec3(0.82, 0.8, 0.74);
instance uniform vec3 c_bottom = vec3(0.21, 0.25, 0.34);
instance uniform vec3 c_bottom2 = vec3(0.92, 0.72, 0.18);
instance uniform vec3 c_shoes = vec3(0.16, 0.12, 0.1);
instance uniform vec3 c_shoes2 = vec3(0.86, 0.84, 0.8);
instance uniform vec3 c_hat = vec3(0.15, 0.2, 0.32);
instance uniform vec3 c_hat2 = vec3(0.92, 0.72, 0.18);
// Prints' tiles + 1 (0 for none), plus 100 for one with its own ground:
// front, back, sleeve patch, hat. Tiles from 16 are on the uniforms' sheet.
instance uniform vec4 print_tiles = vec4(0.0);
// HumanoidModel.EXPRESSIONS, in order; -1 for no face (a statue).
instance uniform float face_expr = 0.0;

const float PLAID = 1.0;
const float DENIM = 2.0;
const float QUILTED = 3.0;
const float RIBBED = 4.0;
const float RIBBED_STRIPES = 5.0;
const float CHECK = 6.0;
const float SMOOTH = 7.0;
const float FACE = 8.0;
// Older people's hair: greying, most at the temples and over the ears.
const float GREYING = 9.0;

const float SPOT_FRONT = 1.0;
const float SPOT_BACK = 2.0;
const float SPOT_PATCH = 3.0;
const float SPOT_HAT = 4.0;
const float SPOT_FACE = 5.0;

varying vec3 v_base;
varying vec3 v_second;
varying float v_matte;
varying flat float v_pattern;
varying vec4 v_print;
varying vec2 v_rest;
varying float v_skin;
varying flat float v_slot;

vec3 palette(int s) {
	switch (s) {
		case 0: return c_skin;
		case 1: return c_hair;
		case 2: return c_top;
		case 3: return c_top2;
		case 4: return c_bottom;
		case 5: return c_bottom2;
		case 6: return c_shoes;
		case 7: return c_shoes2;
		case 8: return c_hat;
		case 9: return c_hat2;
		case 10: return vec3(0.07, 0.065, 0.06); // ink: zips, frames, the cap's peak
		case 11: return vec3(0.11, 0.1, 0.09); // rubber soles
		case 12: return vec3(0.78, 0.8, 0.83); // metal: badges, buckles, snaps
		case 13: return vec3(0.82, 0.84, 0.86); // reflective silver
		case 14: return vec3(0.045, 0.045, 0.05); // duty gear
		case 15: return vec3(0.22, 0.25, 0.19); // olive drab
		// What people carry (people_kit.py, build_carry).
		case 16: return vec3(0.72, 0.58, 0.4); // a paper grocery bag
		case 17: return vec3(0.93, 0.91, 0.87); // a takeout cup
		case 18: return vec3(0.6, 0.11, 0.09); // its lid and sleeve, Tim Hardly's red
		case 19: return vec3(0.11, 0.13, 0.2); // a hockey bag's canvas
		case 20: return vec3(0.74, 0.6, 0.38); // a stick's wood
		default: return vec3(0.18, 0.19, 0.21); // a stroller's frame
	}
}

// A painted line d metres from its middle, w wide, drawn at least a pixel
// wide (px metres) and faded out as it gets finer than the pixels, so it
// never breaks into dashes far off (docs/style.md, "Fix once").
float thread_line(float d, float w, float px) {
	float cover = 1.0 - smoothstep(w * 0.5, w * 0.5 + px, d);
	return cover * (1.0 - smoothstep(w * 0.8, w * 2.5, px));
}

void vertex() {
	vec4 c1 = round(CUSTOM1 * 255.0);
	v_pattern = floor(c1.x / 16.0);
	v_second = palette(int(mod(c1.x, 16.0)));
	v_matte = c1.y / 255.0;
	v_base = palette(int(c1.z)) * c1.w / 127.5;
	v_print = CUSTOM0;
	v_rest = CUSTOM2.xy;
	v_skin = c1.z < 0.5 ? 1.0 : 0.0;
	v_slot = c1.z;
}

void fragment() {
	// The tips of the hands, feet and head close in to a point whose normal
	// can come out as zero: fall back to facing the camera.
	vec3 nn = NORMAL;
	if (!(dot(nn, nn) > 0.0001)) {
		nn = VIEW;
	}
	NORMAL = normalize(nn);
	vec3 rest = vec3(UV.x, UV.y, v_rest.x);
	float wrap = v_rest.y;
	vec3 base = v_base;
	vec3 second = v_second;
	float relief = 0.0;
	float pat = v_pattern;
	// Metres of cloth a pixel covers. Each weave's detail fades to its
	// average colour as it gets finer than the pixels: drawn as it is, a
	// flannel's fine lines and a gingham's centimetre checks shimmered and
	// crawled on everyone a few metres off (tools/flicker.py, "+creep").
	float fp = length(fwidth(vec2(wrap, rest.y)));

	if (pat == PLAID) {
		// Flannel: wide bands of the second colour both ways, darker where
		// they cross, and fine light lines between.
		vec2 g = vec2(wrap, rest.y) / 0.075;
		vec2 f = abs(fract(g) - 0.5);
		float e = fp / 0.075; // a pixel, in the pattern's own units
		vec2 band = 1.0 - smoothstep(0.17 - e, 0.21 + e, f);
		vec2 line = 1.0 - smoothstep(0.012, 0.03 + e, abs(f - 0.38));
		vec3 c = mix(base, second, max(band.x, band.y) * 0.85);
		c *= 1.0 - band.x * band.y * 0.35;
		c = mix(c, vec3(0.92, 0.9, 0.84), max(line.x, line.y) * 0.45 * (1.0 - smoothstep(0.002, 0.006, fp)));
		// Further off, the bands too: the cloth's average (bands both ways
		// cover about 0.62 of it).
		vec3 avg = mix(base, second, 0.62 * 0.85) * (1.0 - 0.14 * 0.35);
		base = mix(c, avg, smoothstep(0.012, 0.03, fp));
	} else if (pat == DENIM) {
		// Twill: fine diagonal lines, and faded patches.
		float twill = sin((wrap + rest.y) * 1100.0) * 0.5 + 0.5;
		float fade = d_fbm(vec2(wrap, rest.y) * 9.0);
		base *= 0.9 + (twill - 0.5) * 0.12 * gfx_detail * (1.0 - smoothstep(0.0008, 0.0025, fp)) + 0.06 * gfx_detail;
		base = mix(base, base * 1.35 + 0.03, smoothstep(0.55, 0.85, fade) * 0.35);
		relief = twill * 0.0004 * (1.0 - smoothstep(0.0008, 0.0025, fp));
		if (abs(v_slot - 4.0) < 0.5) {
			// Jeans: gold topstitching where a real pair has it (the 2027-01-02
			// clothing pass: they read as leggings), each seam a shade darker
			// beside its thread so the panels still read a little further off.
			float X = rest.x, Y = rest.y, Z = rest.z;
			float ax = abs(X);
			float px = fp * 0.7;
			// Down the outside of each leg and over the hip: the legs and
			// seat are modelled round z = 0, so the outside seam is where the
			// outer half crosses it.
			float d_out = (ax > 0.1 && Y < 0.95) ? abs(Z) : 1.0;
			float seam = d_out;
			float sew = thread_line(abs(d_out - 0.004), 0.0014, px) * step(d_out, 0.5);
			if (Z < 0.0) {
				// The fly's J, on the wearer's left, and the front pockets' curve.
				float d_fly = Y > 0.87 ? abs(X - 0.024) : (X > 0.0 ? abs(length(vec2(X, Y - 0.87)) - 0.024) : 1.0);
				if (Y > 0.95) d_fly = 1.0;
				sew = max(sew, thread_line(d_fly, 0.0014, px));
				seam = min(seam, Y < 0.955 && Y > 0.84 ? abs(X) : 1.0);
				vec2 q = (vec2(ax, Y) - vec2(0.15, 0.955)) / vec2(0.068, 0.07);
				float d_pk = (ax < 0.15 && Y < 0.955) ? abs(length(q) - 1.0) * 0.068 : 1.0;
				sew = max(sew, thread_line(d_pk, 0.0014, px));
				seam = min(seam, d_pk);
			} else if (Y > 0.78) {
				// The yoke across the back, dipping to the middle, and the
				// back pockets under it.
				float d_yoke = abs(Y - (0.905 + 0.032 * smoothstep(0.0, 0.15, ax)));
				sew = max(sew, thread_line(abs(d_yoke - 0.003), 0.0014, px));
				seam = min(seam, d_yoke);
				vec2 c = vec2(0.078, 0.85);
				vec2 h = vec2(0.046, 0.042);
				vec2 k = abs(vec2(ax, Y) - c) - h;
				float box = length(max(k, 0.0)) + min(max(k.x, k.y), 0.0);
				if (Y < 0.89) {
					sew = max(sew, thread_line(abs(box + 0.004), 0.0014, px));
					seam = min(seam, abs(box));
				}
			}
			base *= 1.0 - 0.16 * (1.0 - smoothstep(0.0, 0.003 + px, seam)) * (1.0 - smoothstep(0.004, 0.012, fp));
			base = mix(base, vec3(0.78, 0.6, 0.32), sew * 0.85);
		}
	} else if (pat == CHECK) {
		vec2 g = floor(vec2(wrap, rest.y) / 0.0105);
		base = mix(base, second, mix(mod(g.x + g.y, 2.0), 0.5, smoothstep(0.003, 0.008, fp)));
	} else if (pat == RIBBED || pat == RIBBED_STRIPES) {
		// Knit: fine ribs; the varsity kind has two stripes.
		float rib = mix(sin(wrap * 900.0) * 0.5 + 0.5, 0.5, smoothstep(0.0012, 0.004, fp));
		base *= 0.88 + 0.12 * rib;
		relief = rib * 0.0012 * (1.0 - smoothstep(0.0012, 0.004, fp));
		if (pat == RIBBED_STRIPES) {
			float s = fract(rest.y / 0.024);
			base = mix(base, second, mix(step(0.35, s) * step(s, 0.6), 0.25, smoothstep(0.003, 0.008, fp)));
		}
	}

	float spot = round(v_print.z);
	vec2 puv = v_print.xy;
	float printed = 0.0;
	bool inside = all(greaterThan(puv, vec2(0.0))) && all(lessThan(puv, vec2(1.0))) && abs(v_print.z - spot) < 0.02;
	if (pat == GREYING) {
		float temples = smoothstep(0.045, 0.075, abs(rest.x)) * (1.0 - smoothstep(1.66, 1.74, rest.y));
		base = mix(base, vec3(0.74, 0.73, 0.7), 0.22 + 0.55 * temples);
	}
	if (pat == FACE) {
		// The painted face (tools/make_faces.py): masks for ink, white, a
		// shade of the skin, and the brows in the hair's colour.
		if (inside && spot == SPOT_FACE && face_expr > -0.5) {
			float t = round(v_print.w) + 2.0 * round(face_expr);
			vec2 at = (vec2(mod(t, 4.0), floor(t / 4.0)) + mix(vec2(0.004), vec2(0.996), puv)) / 4.0;
			vec4 m = texture(faces, at);
			base *= 1.0 - m.b * 0.24;
			base = mix(base, vec3(0.9, 0.88, 0.85), m.g);
			base = mix(base, second * 0.7, m.a);
			base = mix(base, vec3(0.06, 0.045, 0.04), m.r);
		}
	} else if (inside && spot > 0.5) {
		// A screen print: the person's tile for this spot.
		float tile = spot == SPOT_FRONT ? print_tiles.x : spot == SPOT_BACK ? print_tiles.y : spot == SPOT_PATCH ? print_tiles.z : print_tiles.w;
		// Over 100: a print with its own ground (Outfit.OWN_GROUND).
		bool own_ground = tile > 99.5;
		tile -= own_ground ? 100.0 : 0.0;
		if (tile > 0.5) {
			float t = round(tile) - 1.0;
			float u = step(15.5, t);
			t -= u * 16.0;
			vec2 at = (vec2(mod(t, 4.0), floor(t / 4.0)) + mix(vec2(0.01), vec2(0.99), puv)) / 4.0;
			vec4 ink = mix(texture(prints, at), texture(uniform_prints, at), u);
			// Faded out at the print's own edges: further off, the sheet's
			// smaller mipmaps blend in a little of the next tile there, which
			// drew a faint box round every print.
			vec2 edge = smoothstep(vec2(0.0), vec2(0.04), puv) * smoothstep(vec2(0.0), vec2(0.04), vec2(1.0) - puv);
			ink.a *= edge.x * edge.y;
			printed = ink.a;
			// Pale inks print dark on a pale garment, as a shop would. (An ink
			// near the garment's own colour is kept off it by the colourway:
			// Outfit.PRINT_INK.)
			float lum = dot(base, vec3(0.3, 0.59, 0.11));
			if (!own_ground && lum > 0.6 && dot(ink.rgb, vec3(0.3, 0.59, 0.11)) > 0.72) {
				ink.rgb = vec3(0.09, 0.1, 0.12);
			}
			base = mix(base, ink.rgb, ink.a * 0.95);
		}
	}

	// Cloth gets soft folds that hang down the body, long and broad, as
	// colour and a little light; skin and hair are clean. No weave: a
	// fine noise bumped through the pixels' slopes crinkled every shirt
	// like a towel (the 2027-01-02 people pass; docs/style.md rule 5).
	float cloth = (pat == SMOOTH || pat == FACE || pat == GREYING) ? 0.0 : 1.0;
	// From the rest position itself (round the body, wrap jumps at the
	// back, and drew a line down every back).
	vec2 hang = vec2((rest.x + rest.z * 0.8) * 9.0, rest.y * 3.5);
	vec2 hang2 = vec2((rest.z - rest.x * 0.7) * 11.0, rest.y * 4.2 + 3.1);
	float folds = (d_noise(hang) * 0.6 + d_noise(hang2) * 0.4) * cloth + 0.5 * (1.0 - cloth);
	ALBEDO = d_lin(base) * (0.92 + 0.1 * folds);
	ROUGHNESS = mix(0.36, 0.82, v_matte) + printed * 0.08;
	SPECULAR = mix(0.55, 0.35, v_matte);
	// A little rim for the shape against the street; on skin hardly any,
	// or the arms and necks glowed orange at their edges like wax.
	RIM = mix(0.14, 0.04, v_skin);
	RIM_TINT = 0.5;
	if (gfx_detail > 0.5) {
		NORMAL = d_bump(NORMAL, VERTEX, folds * 0.0025 * cloth + relief, 1.0);
	}
}
