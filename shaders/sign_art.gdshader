shader_type spatial;
render_mode cull_disabled;

// A painted sign (scripts/world/sign_art.gd), all of it one draw call:
// the face from the picture, cut out where the picture is clear (a diamond,
// a chalkboard's legs); the back of a one-sided face in its vertex colour
// (painted steel, plywood; vertex alpha 0); and the posts, frames and
// stakes drawn from the picture's opaque white strip, tinted by their
// vertex colour (vertex alpha 1). Vertex colours are linear.

uniform sampler2D art : source_color, filter_linear_mipmap_anisotropic, repeat_disable;

void fragment() {
	vec4 t = texture(art, UV);
	vec3 c = t.rgb;
	if (COLOR.a > 0.5) {
		c = t.rgb * COLOR.rgb;
	} else if (!FRONT_FACING) {
		c = COLOR.rgb;
	}
	ALBEDO = c;
	ALPHA = t.a;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	ROUGHNESS = 0.6;
}
