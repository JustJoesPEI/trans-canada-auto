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

vec2 to_px(vec4 clip, vec2 size) {
	return clip.xy / clip.w * 0.5 * size;
}

void vertex() {
	cover = 1.0;
	// The wire's thickness on screen, in pixels: its two sides projected,
	// measured square to the way the wire runs on screen.
	mat4 mvp = PROJECTION_MATRIX * MODELVIEW_MATRIX;
	vec4 c = mvp * vec4(VERTEX, 1.0);
	vec4 cx = mvp * vec4(VERTEX + vec3(thickness, 0.0, 0.0), 1.0);
	vec4 cy = mvp * vec4(VERTEX + vec3(0.0, thickness, 0.0), 1.0);
	vec4 cz = mvp * vec4(VERTEX + vec3(0.0, 0.0, 0.1), 1.0);
	if (c.w > 0.01 && cx.w > 0.01 && cy.w > 0.01 && cz.w > 0.01) {
		vec2 h = to_px(c, VIEWPORT_SIZE);
		vec2 run = to_px(cz, VIEWPORT_SIZE) - h;
		vec2 ax = to_px(cx, VIEWPORT_SIZE) - h;
		vec2 ay = to_px(cy, VIEWPORT_SIZE) - h;
		float rl = length(run);
		float px = rl > 1e-4
			? max(abs(ax.x * run.y - ax.y * run.x), abs(ay.x * run.y - ay.y * run.x)) / rl
			: max(length(ax), length(ay));
		float need = min_px / max(px, 1e-4);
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
