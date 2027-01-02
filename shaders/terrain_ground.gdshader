// The open ground between the streets, draped over the real terrain.
// The ground mask says what covers each spot (R lawn, G parking and other
// asphalt, B what else it is: 255 stone-paved square, 190 farm field, 125
// wetland, 60 sand, 30 woodland floor, 95 mud, 160 clay; A path: 255 brick, 100 gravel trail, 180 dirt track); anything else is
// rough grass. The four are packed into one byte a pixel (read_mask).
// Colours are written in sRGB and converted.
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

#include "res://shaders/include/detail.gdshaderinc"

uniform sampler2D ground_mask : filter_nearest, repeat_disable;
uniform vec2 mask_origin;
uniform vec2 mask_size = vec2(1.0);
// Four tiling fbm patterns (textures/ground/noise.png, made by
// tools/make_ground_noise.py), set by Terrain.ground_material. The broad
// noise (patches tens of metres across) is read from it rather than worked
// out per pixel: gn(p).r is the same kind of pattern as d_fbm(p), for a
// texture read instead of twelve hashes. The fine noise stays worked out.
uniform sampler2D ground_noise : filter_linear_mipmap, repeat_enable;

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

vec3 lin(vec3 c) {
	return pow(c, vec3(2.2));
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

// Four fbm patterns at noise-space point p (one lattice cell a unit, as
// d_fbm), from the noise texture: 32 cells across it.
vec4 gn(vec2 p) {
	return texture(ground_noise, p * (1.0 / 32.0));
}

// Running-bond pavers of a given size, with joints. `px` is metres a
// pixel. The joints (about 2 cm on a flag, 6 mm on a brick) are drawn at
// least a pixel wide but only as dark as the share of the pixel they cover,
// and the pattern fades to its average once a paver is a few pixels: drawn
// hard-edged at any distance, every joint hit a pixel or missed it, and
// the squares round Province House were a grain that Low's stretch from
// 80% laid out as a screen door (Joe, 2026-12-01).
vec3 pavers(vec2 m, vec3 col, vec3 joint, float len, float wid, float px) {
	float row = floor(m.y / wid);
	float x = m.x / len + mod(row, 2.0) * 0.5;
	float bx = fract(x);
	float by = fract(m.y / wid);
	float near = 1.0 - smoothstep(wid * 0.25, wid * 0.8, px);
	float jm = wid * 0.06; // the joint, metres
	vec2 to_joint = vec2(min(bx, 1.0 - bx) * len, min(by, 1.0 - by) * wid);
	float ink = clamp(jm / max(px, 1e-5), 0.0, 1.0);
	float j = (1.0 - smoothstep(0.0, jm * 0.5 + px * 0.5, min(to_joint.x, to_joint.y))) * ink * 0.6 * near;
	vec3 c = col * (0.97 + 0.18 * (hash(vec2(floor(x), row)) - 0.5) * near);
	return mix(c, joint, j);
}

// The mask packs the four layers into a byte a pixel, a quarter of the
// memory of RGBA (tools/make_ground_mask.py, pack): bit 0 lawn (R), bit 1
// asphalt (G), bits 2-3 the path (A: 1 gravel, 2 brick, 3 dirt track), bits 4-6 the B
// kind (1 sand, 2 wetland, 3 field, 4 plaza, 5 woodland floor, 6 mud,
// 7 clay). It's read as the four pixels
// round the spot, each unpacked, and blended as the texture filter blended
// the RGBA mask (`raw`, R, G and A as they were). B holds one kind per
// pixel, so each pixel is sorted into what it is before blending (`k`:
// plaza, field, wetland, sand; `woods` apart): two neighbouring kinds
// never smear into a third between them.
// One pixel of the mask, unpacked, added in with weight wt.
void mask_texel(int v, float wt, inout vec4 raw, inout vec4 k, inout vec4 more) {
	int path = (v >> 2) & 3;
	int kind = (v >> 4) & 7;
	vec4 one_raw = vec4(float(v & 1), float((v >> 1) & 1), 0.0, path == 2 ? 1.0 : (path == 1 ? 100.0 / 255.0 : 0.0));
	vec4 one = vec4(float(kind == 4), float(kind == 3), float(kind == 2), float(kind == 1));
	raw += one_raw * wt;
	k += one * wt;
	more += vec4(float(kind == 5), float(kind == 6), float(kind == 7), float(path == 3)) * wt;
}

// With `mask_edges` (a chunk's own mask) each pixel also says how far its
// middle is from the edge of its ground (green, EDGE_MAX metres at 1.0:
// tools/make_ground_mask.py, worked out from the map's own outlines). Of
// the four pixels round the spot, the nearest one's ground and the next
// most weighted other ground meet where the distances, signed (out of the
// nearest's ground is below nought) and blended, cross nought: the edge
// where the map has it, between the pixels, where a blend of the pixels
// alone drew an edge a little off the grid's line (a footpath, a lot's
// side) as half-metre stair steps a few metres long.
uniform bool mask_edges = false;
const float EDGE_MAX = 1.0;
// How wide the blend across an edge is (either side, metres): narrow, as
// a spot whose four pixels are all one ground is drawn as that ground, and
// a blend reaching into it would break off at its pixels' lines (the
// stair steps again, smaller); never under a screen pixel (`px`, metres),
// or far off the edge crawls as the camera moves.
const float EDGE_BLEND = 0.02;

// What shows on top of a pixel of the mask, in the order the layers are
// drawn (fragment): a path over a lot line is the path either side of it.
// tools/make_ground_mask.py `seen` is the same, for the distances.
int seen(int v) {
	int path = (v >> 2) & 3;
	int kind = (v >> 4) & 7;
	if (path == 1 || path == 2) return 20 + path;
	if (kind == 4) return 14;
	if ((v & 2) != 0) return 2;
	if (kind == 6 || kind == 7) return 10 + kind;
	if (path == 3) return 23;
	if (kind >= 1) return 10 + kind;
	return v & 1;
}

void read_mask(vec2 uv, float px, out vec4 raw, out vec4 k, out vec4 more) {
	ivec2 sz = textureSize(ground_mask, 0);
	vec2 t = uv * vec2(sz) - 0.5;
	ivec2 i0 = ivec2(floor(t));
	vec2 f = fract(t);
	raw = vec4(0.0);
	k = vec4(0.0);
	more = vec4(0.0); // woodland floor, mud, clay, dirt track
	int v[4];
	float d[4];
	float wt[4];
	for (int j = 0; j < 4; j++) {
		ivec2 c = ivec2(j & 1, j >> 1);
		vec4 texel = texelFetch(ground_mask, clamp(i0 + c, ivec2(0), sz - 1), 0);
		v[j] = int(texel.r * 255.0 + 0.5);
		d[j] = texel.g * EDGE_MAX;
		vec2 w2 = mix(1.0 - f, f, vec2(c));
		wt[j] = w2.x * w2.y;
	}
	if (!mask_edges) {
		for (int j = 0; j < 4; j++) {
			mask_texel(v[j], wt[j], raw, k, more);
		}
		return;
	}
	int near = 0;
	for (int j = 1; j < 4; j++) {
		if (wt[j] > wt[near]) {
			near = j;
		}
	}
	int a = v[near];
	int sa = seen(a);
	int b = a;
	float best_b = -1.0;
	float phi = 0.0;
	for (int j = 0; j < 4; j++) {
		bool same = seen(v[j]) == sa;
		phi += wt[j] * (same ? d[j] : -d[j]);
		if (!same && wt[j] > best_b) {
			best_b = wt[j];
			b = v[j];
		}
	}
	if (best_b < 0.0) {
		mask_texel(a, 1.0, raw, k, more);
		return;
	}
	float blend = max(EDGE_BLEND, px);
	float s = smoothstep(-blend, blend, phi);
	mask_texel(a, s, raw, k, more);
	mask_texel(b, 1.0 - s, raw, k, more);
}

void fragment() {
	vec2 uv = (wpos.xz - mask_origin) / mask_size;
	vec4 w = vec4(0.0);
	vec4 raw = vec4(0.0);
	vec3 soft = vec3(0.0); // field, wetland, sand
	float floor_w = 0.0; // woodland floor
	vec2 dirt = vec2(0.0); // mud, clay
	float track = 0.0; // a mud run's dirt track
	if (uv.x >= 0.0 && uv.x <= 1.0 && uv.y >= 0.0 && uv.y <= 1.0) {
		vec4 k;
		vec4 more;
		read_mask(uv, length(fwidth(wpos.xz)), raw, k, more);
		float woods = more.x;
		w = vec4(raw.rg, k.x, raw.a);
		// Crisp edges: the map is half a metre per pixel, so sharpen the
		// blend between areas into a clean line a few centimetres wide.
		// Ragged, worn borders instead of ruler-straight ones.
		float edge_n = gn(wpos.xz * 0.9).r - 0.5;
		// The coarse mask far chunks use is 4 m a pixel: sharpened like the
		// fine one, a slanting edge comes out as 4 m stair steps from the
		// air. The coarser the mask, the wider the blend, so it stays a
		// soft line instead.
		float texel_m = mask_size.x / float(textureSize(ground_mask, 0).x);
		float blur = clamp((texel_m - 0.5) / 3.5, 0.0, 1.0);
		w = smoothstep(vec4(mix(0.36, 0.08, blur)), vec4(mix(0.64, 0.92, blur)), w + vec4(edge_n * 0.35, edge_n * 0.12, edge_n * 0.12, 0.0));
		soft = smoothstep(vec3(mix(0.3, 0.08, blur)), vec3(mix(0.7, 0.92, blur)), k.yzw + vec3(edge_n * 0.3));
		// The wood's edge is ragged and wide: the litter thins out into the
		// grass over a couple of metres, as it does under the outer trees.
		floor_w = smoothstep(0.15, 0.85, woods + (gn(wpos.xz * 0.35 + 17.0).g - 0.5) * 0.7);
		// Mud and clay edges churned ragged by the tyres that go round.
		dirt = smoothstep(vec2(0.25), vec2(0.75), more.yz + vec2((gn(wpos.xz * 0.5 + 71.0).r - 0.5) * 0.6));
		track = smoothstep(0.3, 0.7, more.w + (gn(wpos.xz * 0.7 + 63.0).g - 0.5) * 0.5);
	}
	float wet_shine = 0.0;
	float fine = vnoise(wpos.xz * 1.7);
	// Ground nobody has mapped: rough grass, a little duller than a lawn.
	vec3 lot = lin(mix(vec3(0.3, 0.34, 0.2), vec3(0.46, 0.44, 0.3), gn(wpos.xz * 0.04).g)) * (0.85 + 0.25 * fine);
	// Each kind of ground is only worked out where it shows (its weight
	// over nothing): most of the screen is one or two of them, and they're
	// each a handful of noise lookups a pixel. (Blending in a weight of
	// nothing changes nothing, so it looks the same.)
	float px = length(fwidth(wpos.xz));
	float px_x = fwidth(wpos.x); // across the farm fields' rows
	float near = 1.0 - smoothstep(0.02, 0.08, px);
	float blades = 0.0;
	float rows_seen = 0.0;
	float ridge = 0.0;
	float pool = 0.0;
	vec3 c = lot;
	if (w.r > 0.0) {
		// Lawns: patchy green with drier yellowish spots and a fine blade
		// texture up close.
		if (near > 0.0) {
			blades = d_noise(wpos.xz * vec2(38.0, 31.0)) * 0.5 + d_noise(wpos.xz * vec2(23.0, 47.0) + 3.0) * 0.5;
		}
		float dry = smoothstep(0.55, 0.85, gn(wpos.xz * 0.18 + 21.0).a);
		// Big, slow patches (tens of metres) so a lawn never reads as one
		// flat colour: greener damp hollows, straw-coloured dry stretches.
		float macro = gn(wpos.xz * 0.025 + 3.0).r;
		float mid = gn(wpos.xz * 0.11 + 9.0).b;
		vec3 grass = lin(mix(vec3(0.27, 0.41, 0.17), vec3(0.42, 0.52, 0.22), macro));
		grass = mix(grass, lin(vec3(0.2, 0.3, 0.14)), smoothstep(0.55, 0.8, mid) * 0.5);
		grass = mix(grass, lin(vec3(0.55, 0.52, 0.28)), dry * 0.25);
		// Worn, browner grass along the edge of paths and pavement.
		float worn = (1.0 - smoothstep(0.55, 0.95, raw.r)) * step(0.3, raw.r);
		grass = mix(grass, lin(vec3(0.46, 0.44, 0.26)), worn * 0.2);
		// Painted Island: soft mown stripes instead of blade noise.
		grass *= (0.97 + 0.06 * fine) * mix(1.0, 0.95 + 0.1 * blades, near) * (0.96 + 0.06 * smoothstep(-0.3, 0.3, sin((wpos.x + wpos.z) * 0.9)));
		c = mix(c, grass, w.r);
	}
	if (soft.x > 0.0) {
		// Farm fields: PEI's red soil in potato drills, ridges about 0.9 m
		// apart across x (the tyres feel the same furrows,
		// GroundMap.bump_at), young plants along the ridge tops, thicker in
		// some stretches than others, and darker wet hollows.
		// The rows run along z, so what counts is how much x a pixel
		// spans: 0.9 m rows need three pixels or so to be drawn, or they
		// alias into broad false stripes. The plants are smaller still
		// (clumps a few centimetres across, cut out sharp): drawn past a
		// few centimetres a pixel they broke into blocky green patches
		// that crawled (Joe, on Low at 60%: "hurts the eyes"), so they go
		// to their average, a soft green band along each ridge, first.
		rows_seen = 1.0 - smoothstep(0.1, 0.3, px_x);
		float plants_seen = 1.0 - smoothstep(0.03, 0.1, px);
		ridge = 0.5 + 0.5 * sin(wpos.x * 6.2832 / 0.9);
		float growth = mix(0.5, 0.88, smoothstep(0.3, 0.7, gn(wpos.xz * 0.012 + 40.0).g));
		float ridge_top = smoothstep(0.55, 0.95, ridge);
		float plants = ridge_top * clamp((growth - 0.3) / 0.6, 0.0, 1.0) * 0.9;
		float leaves = 0.5;
		if (plants_seen > 0.0) {
			leaves = d_noise(wpos.xz * vec2(4.0, 6.0)) * 0.65 + d_noise(wpos.xz * vec2(13.0, 17.0)) * 0.35;
			plants = mix(plants, ridge_top * smoothstep(1.0 - growth, 1.1 - growth, leaves) * 0.9, plants_seen);
		}
		float wet_soil = smoothstep(0.55, 0.75, gn(wpos.xz * 0.05 + 11.0).b);
		vec3 soil = lin(mix(vec3(0.44, 0.26, 0.19), vec3(0.31, 0.17, 0.12), wet_soil * 0.8)) * (0.88 + 0.2 * fine);
		soil *= mix(1.0, 0.75 + 0.35 * ridge, rows_seen);
		vec3 crop = lin(vec3(0.24, 0.42, 0.16)) * (0.85 + 0.25 * leaves);
		// From afar the rows blur into a green tint over the soil.
		// Painted Island: a potato field reads green over red from the road.
		vec3 field = mix(soil, crop, mix(0.35 + growth * 0.6, plants, rows_seen));
		c = mix(c, field, soft.x);
	}
	if (soft.y > 0.0) {
		// Wetland: dark sedge with standing water between the tussocks.
		pool = smoothstep(0.6, 0.7, gn(wpos.xz * 0.15 + 5.0).a);
		vec3 bog = mix(lin(vec3(0.26, 0.29, 0.15)) * (0.75 + 0.4 * fine), lin(vec3(0.1, 0.11, 0.09)), pool);
		c = mix(c, bog, soft.y);
	}
	if (soft.z > 0.0) {
		// Sand: beaches and the golf course's bunkers.
		vec3 sand = lin(vec3(0.74, 0.67, 0.52)) * (0.9 + 0.15 * fine);
		c = mix(c, sand, soft.z);
	}
	if (floor_w > 0.0) {
		// Woodland floor (Victoria Park's woods, the woodlots): in summer
		// mostly green under the trees (ferns, wild sarsaparilla, moss and
		// seedlings) over last autumn's leaves, dark brown where they show
		// through in drifts and along the damp hollows. Brown, never the
		// red of a ploughed field (that read as desert, style.md "Fix
		// once"). Broad patches only, from the noise texture (no grain).
		vec4 fn = gn(wpos.xz * 0.21 + 33.0);
		float bare = smoothstep(0.5, 0.72, fn.r);
		float damp = smoothstep(0.6, 0.82, fn.b);
		float drift = gn(wpos.xz * 0.06 + 51.0).a;
		vec3 growth = lin(mix(vec3(0.2, 0.28, 0.11), vec3(0.27, 0.35, 0.13), drift));
		vec3 litter = lin(mix(vec3(0.26, 0.2, 0.14), vec3(0.33, 0.26, 0.17), drift));
		vec3 litter_col = mix(growth, litter, bare * 0.85);
		litter_col = mix(litter_col, lin(vec3(0.17, 0.15, 0.1)), damp * 0.4);
		c = mix(c, litter_col * (0.9 + 0.16 * fine), floor_w);
	}
	if (track > 0.0) {
		// A mud run's track: bare brown dirt churned by tyres, damp and
		// darker in the low bits, the odd tuft of grass left standing.
		vec4 tn = gn(wpos.xz * 0.4 + 41.0);
		vec3 tdirt = lin(mix(vec3(0.36, 0.31, 0.25), vec3(0.28, 0.24, 0.19), tn.b)) * (0.9 + 0.15 * fine);
		tdirt = mix(tdirt, lin(vec3(0.3, 0.33, 0.17)), smoothstep(0.62, 0.8, tn.r) * 0.6);
		c = mix(c, tdirt, track);
	}
	if (dirt.x > 0.0) {
		// Mud (the mud run's holes): dark, wet, churned brown, with
		// standing water in the low spots that shines like the bog's.
		vec4 mn = gn(wpos.xz * 0.3 + 83.0);
		float puddle = smoothstep(0.55, 0.68, mn.a);
		vec3 mud = lin(mix(vec3(0.27, 0.2, 0.14), vec3(0.2, 0.15, 0.1), mn.r)) * (0.88 + 0.18 * fine);
		mud = mix(mud, lin(vec3(0.16, 0.14, 0.11)), puddle * 0.8);
		c = mix(c, mud, dirt.x);
		wet_shine = max(wet_shine, dirt.x * (0.35 + 0.65 * puddle));
	}
	if (dirt.y > 0.0) {
		// Clay (the climb): the Island's red clay, wet, smeared darker
		// where it's been spun up. Red here is a track, not a field.
		vec4 cn = gn(wpos.xz * 0.25 + 97.0);
		vec3 clay = lin(mix(vec3(0.42, 0.23, 0.16), vec3(0.34, 0.19, 0.13), cn.g)) * (0.9 + 0.12 * fine);
		clay = mix(clay, lin(vec3(0.26, 0.15, 0.11)), smoothstep(0.55, 0.75, cn.b) * 0.6);
		c = mix(c, clay, dirt.y);
		wet_shine = max(wet_shine, dirt.y * 0.3);
	}
	if (w.g > 0.0) {
		// Parking lots: asphalt like the streets, with darker oil stains and
		// lighter patched areas. The stall lines are painted on separately.
		// Stains are the odd one, in clusters (where cars sit most), not a
		// carpet of smudges over the whole lot.
		vec4 pn = gn(wpos.xz * 0.12 + 61.0);
		float stain = smoothstep(0.8, 0.93, d_noise(wpos.xz * vec2(0.9, 2.3))) * smoothstep(0.45, 0.7, pn.g);
		vec3 parking = lin(vec3(0.25, 0.25, 0.26)) * (0.84 + 0.24 * pn.r) * (1.0 - 0.2 * stain);
		parking = mix(parking, lin(vec3(0.31, 0.31, 0.31)), 0.5 * smoothstep(0.6, 0.75, gn(wpos.xz * 0.05 + 7.0).a));
		c = mix(c, parking, w.g);
	}
	if (w.b > 0.0) {
		vec3 plaza = lin(pavers(wpos.xz, vec3(0.58, 0.55, 0.5), vec3(0.45, 0.43, 0.4), 0.6, 0.4, px));
		c = mix(c, plaza, w.b);
	}
	// The path channel: 255 is a brick footpath, about 100 a gravel trail.
	float a_raw = raw.a;
	float brick = smoothstep(0.7, 0.85, a_raw);
	float trail = smoothstep(0.28, 0.36, a_raw) * (1.0 - brick);
	if (trail > 0.0) {
		vec3 gravel = lin(vec3(0.55, 0.5, 0.42)) * (0.85 + 0.2 * fine);
		c = mix(c, gravel, trail);
	}
	if (brick > 0.0) {
		vec3 path = lin(pavers(wpos.xz, vec3(0.55, 0.4, 0.35), vec3(0.55, 0.52, 0.48), 0.2, 0.1, px));
		c = mix(c, path, brick);
	}
	ALBEDO = c;
	ROUGHNESS = mix(mix(mix(0.97, 0.88, max(w.g, w.b)), 0.15, pool * soft.y), 0.3, wet_shine);
	if (gfx_detail > 0.5 && near > 0.0) {
		NORMAL = d_bump(NORMAL, VERTEX, blades * 0.006 * near * w.r, 1.0);
	}
	if (gfx_detail > 0.5 && rows_seen > 0.0 && soft.x > 0.0) {
		NORMAL = d_bump(NORMAL, VERTEX, ridge * 0.06 * rows_seen * soft.x, 1.0);
	}
}
