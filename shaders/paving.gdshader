// Red brick pavers, as on Victoria Row and the plazas around Province House
// and Confederation Centre. Ground meshes use UV = metres * 0.25.
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform vec3 brick_color : source_color = vec3(0.6, 0.38, 0.32);
uniform vec3 joint_color : source_color = vec3(0.55, 0.52, 0.48);
uniform float brick_length = 0.2;
uniform float brick_width = 0.1;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	vec2 m = UV * 4.0;
	float row = floor(m.y / brick_width);
	float x = m.x / brick_length + mod(row, 2.0) * 0.5;
	vec2 cell = vec2(floor(x), row);
	float bx = fract(x);
	float by = fract(m.y / brick_width);
	// Fade the pattern out where a paver is a few pixels: otherwise it
	// shimmers into patchy noise across a plaza.
	float px = length(fwidth(m));
	float near = 1.0 - smoothstep(brick_width * 0.25, brick_width * 0.8, px);
	// The joints (6 mm on a brick, 2 cm on a stone flag): drawn at least a
	// pixel wide but only as dark as the share of the pixel they really
	// cover (as the sidewalk's), centred on the paver's edge. Hard-edged (step), each joint hit a pixel
	// or missed it, a grain over the plazas round Province House that Low's
	// stretch from 80% laid out as a screen door (Joe, 2026-12-01).
	vec2 to_joint = vec2(min(bx, 1.0 - bx) * brick_length, min(by, 1.0 - by) * brick_width); // metres
	float jm = brick_width * 0.06; // the joint, metres
	float jw = jm * 0.5 + px * 0.5;
	float ink = clamp(jm / max(px, 1e-5), 0.0, 1.0);
	float joint = (1.0 - smoothstep(0.0, jw, min(to_joint.x, to_joint.y))) * ink * 0.6 * near;
	// Painted Island: soft colour patches across the paving, each paver
	// lit along its top edge and shaded at its foot: bands a fifth of a
	// paver, gone before they're a pixel, or they'd break up.
	float bevel = 1.0 - smoothstep(brick_width * 0.1, brick_width * 0.3, px);
	float drift = sin(m.x * 0.7 + sin(m.y * 0.5) * 2.0) * 0.5 + 0.5;
	vec3 c = brick_color * (1.0 + (0.97 + 0.05 * hash(cell) - 1.0) * near) * mix(vec3(0.97, 0.98, 1.02), vec3(1.04, 1.0, 0.96), drift);
	float lit = smoothstep(0.75, 0.94, by);
	float foot = 1.0 - smoothstep(0.06, 0.2, by);
	c *= 1.0 + (0.1 * lit - 0.08 * foot) * bevel;
	ALBEDO = mix(c, joint_color, joint);
	ROUGHNESS = 0.9;
}
