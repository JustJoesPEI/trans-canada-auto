// Overhead wires (StreetProps._wire: a 2.5 cm box, 1 m along z, stretched
// span by span in a MultiMesh). A wire a few car lengths off is a fraction
// of a pixel thick: drawn as it is it lands on some pixels and misses the
// next, and every line along a street broke into dashes that crawled
// across the sky (the worst of it in tools/flicker.py). So a wire thinner
// than min_px on screen is drawn min_px thick, see-through by as much: what
// a camera sees of a wire far off, a faint line, never a broken one.
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded;

uniform vec3 colour : source_color = vec3(0.06, 0.06, 0.06);
uniform float thickness = 0.025; // metres, the box's x and y
uniform float min_px = 1.5;
uniform float max_grow = 12.0;

varying float cover;

void vertex() {
	cover = 1.0;
	float depth = -(MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).z;
	if (depth > 0.01) {
		// Metres a pixel spans at this depth.
		float m_per_px = 2.0 * depth / (PROJECTION_MATRIX[1][1] * VIEWPORT_SIZE.y);
		float need = min_px * m_per_px / thickness;
		if (need > 1.0) {
			VERTEX.xy *= min(need, max_grow);
			cover = 1.0 / need;
		}
	}
}

void fragment() {
	ALBEDO = colour;
	ALPHA = cover;
}
