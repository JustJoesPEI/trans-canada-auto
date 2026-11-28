shader_type spatial;
// Overhead wires (power lines, the crosswalk span wires): a box 2.5 cm
// thick, stretched along the wire (StreetProps._wire, _wire_xform: x and y
// across it, unit scale; z along it). Past a few dozen metres 2.5 cm is
// thinner than a pixel, and a wire thinner than a pixel is drawn as a row
// of dots that flicker as it moves. So it's never drawn thinner than about
// a pixel: widened across to that, and faded by as much (a wire a third of
// a pixel wide is a pixel-wide line a third as dark), which reads as the
// faint, steady line a real wire is at that distance.
render_mode blend_mix, depth_draw_opaque, cull_back;

uniform vec3 colour : source_color = vec3(0.06);
uniform float roughness = 0.7;
uniform float thickness = 0.025; // the box's own size across (m)
// In screen pixels: VIEWPORT_SIZE is the screen's, and a scaled picture
// (Graphics: down to 60% of it) draws fewer, so a bit over one and a half
// screen pixels is still about one drawn pixel there.
uniform float min_pixels = 1.6;

varying float coverage;

void vertex() {
	// How big a pixel is (m) at this point of the wire, from its middle line.
	vec4 mid = MODELVIEW_MATRIX * vec4(0.0, 0.0, VERTEX.z, 1.0);
	float depth = max(-mid.z, 0.05);
	float pixel = depth * 2.0 / (PROJECTION_MATRIX[1][1] * VIEWPORT_SIZE.y);
	float wide = max(thickness, pixel * min_pixels);
	VERTEX.xy *= wide / thickness;
	coverage = thickness / wide;
}

void fragment() {
	ALBEDO = colour;
	ROUGHNESS = roughness;
	ALPHA = coverage;
}
