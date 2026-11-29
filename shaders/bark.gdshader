// Tree bark: a photographed bark texture (CC0, Poly Haven) wrapped round
// the trunk and branches by their position, so the generated meshes need
// no UVs. Vertical grain follows the trunk; branches get it from the side.
shader_type spatial;
render_mode diffuse_burley;

#include "res://shaders/include/detail.gdshaderinc"

uniform sampler2D bark : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 tint : source_color = vec3(1.0);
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
	vec3 c = mix(vec3(0.17, 0.13, 0.1), vec3(0.3, 0.25, 0.2), n);
	c *= mix(0.8, 1.05, clamp(lpos.y / 3.0, 0.0, 1.0));
	c *= mix(vec3(0.85, 0.88, 0.95), vec3(1.0), clamp(lpos.y, 0.0, 1.0));
	ALBEDO = c * tint;
	ROUGHNESS = 0.95;
}
