// Tree bark: a photographed bark texture (CC0, Poly Haven) wrapped round
// the trunk and branches by their position, so the generated meshes need
// no UVs. Vertical grain follows the trunk; branches get it from the side.
shader_type spatial;
render_mode diffuse_burley;

#include "res://shaders/include/detail.gdshaderinc"

uniform sampler2D bark : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 tint : source_color = vec3(1.0);
// White birch (StreetProps._birch, the woods): chalk-white bark with dark
// horizontal lenticels, black patches where old branches were, and the
// dark, furrowed foot an old birch has.
uniform float birch = 0.0;
varying vec3 lpos;
varying vec3 lnrm;

void vertex() {
	lpos = VERTEX;
	lnrm = NORMAL;
}

void fragment() {
	// Painted Island: soft vertical streaks of warm grey-brown instead of
	// the bark photo, lighter up the trunk, a cool shade at its foot.
	float n = d_noise(vec2((lpos.x + lpos.z) * 9.0, lpos.y * 0.7)) * 0.7 + d_noise(vec2((lpos.x - lpos.z) * 4.0, lpos.y * 0.3)) * 0.3;
	vec3 c = mix(vec3(0.2, 0.15, 0.11), vec3(0.4, 0.31, 0.23), n);
	c *= mix(0.8, 1.05, clamp(lpos.y / 3.0, 0.0, 1.0));
	c *= mix(vec3(0.9, 0.9, 0.93), vec3(1.0), clamp(lpos.y, 0.0, 1.0));
	if (birch > 0.5) {
		vec3 white = mix(vec3(0.78, 0.77, 0.72), vec3(0.88, 0.87, 0.83), n);
		// Lenticels: short dark dashes across the trunk, a few per metre.
		float ring = d_noise(vec2((lpos.x + lpos.z) * 3.0, lpos.y * 11.0));
		float dash = smoothstep(0.72, 0.8, ring) * smoothstep(0.35, 0.6, d_noise(vec2(atan(lpos.z, lpos.x) * 2.0, lpos.y * 2.5)));
		// Gone to the plain white once a dash is under a couple of pixels,
		// so a far trunk never crawls (style.md, "Fix once").
		dash *= 1.0 - smoothstep(0.015, 0.04, fwidth(lpos.y));
		// Black scars, broad and few, mostly up where the limbs leave.
		float scar = smoothstep(0.68, 0.76, d_noise(vec2(atan(lpos.z, lpos.x) * 1.3 + 7.0, lpos.y * 0.9))) * smoothstep(1.2, 2.5, lpos.y);
		white = mix(white, vec3(0.16, 0.15, 0.14), max(dash * 0.75, scar * 0.85));
		// The foot: grey-black and rough for the first half metre or so.
		white = mix(vec3(0.17, 0.15, 0.13) * (0.8 + 0.4 * n), white, smoothstep(0.15, 0.7, lpos.y + (n - 0.5) * 0.3));
		// Far off, toward a pale grey: a thin chalk-white trunk against the
		// dark woods shimmers once it's a pixel or two wide.
		c = mix(white, vec3(0.5, 0.48, 0.44), smoothstep(0.03, 0.12, fwidth(lpos.y)) * 0.7);
	}
	ALBEDO = c * tint;
	ROUGHNESS = 0.95;
}
