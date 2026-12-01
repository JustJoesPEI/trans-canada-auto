// Painted road markings (centre lines, crosswalks, parking stalls), worn by
// traffic: the asphalt grain shows through and the paint thins out in places.
//   UV2 = this corner's half of the strip's narrow way across, in metres
//         (x, z), pointing out from its middle (MeshKit.paint_quad); zero
//         on paint built without it, which is drawn as it is.
//
// A 10 cm line a few car lengths off, seen along the ground, is a fraction
// of a pixel across: drawn as it is, it lands on some pixels and misses the
// next, and far lines broke into dashes that crawled as the camera moved
// (worst on Low, drawn at 60% with no anti-aliasing). So a strip narrower
// than min_px on screen is drawn min_px wide, in a colour faded toward the
// asphalt by as much: what a camera sees of a thin line far off, a faint
// line, never a broken one.
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

#include "res://shaders/include/detail.gdshaderinc"

uniform vec3 paint_color : source_color = vec3(0.9, 0.9, 0.87);
uniform vec3 under_color : source_color = vec3(0.25, 0.258, 0.266); // the asphalt's (asphalt.gdshader base_color)
// Narrowest a strip is drawn, in pixels of the 3D picture.
uniform float min_px = 1.5;
// No strip is drawn wider than this many times its real width (a line far
// off along the ground would otherwise spread over the lot); past it the
// fade keeps going, so what's left is too faint to crawl.
uniform float max_grow = 8.0;

varying vec3 wpos;
varying float cover; // how much of the drawn strip the real paint covers

void vertex() {
	cover = 1.0;
	float hw = length(UV2);
	if (hw > 0.001) {
		vec3 out_m = vec3(UV2.x, 0.0, UV2.y);
		vec3 along_m = vec3(-UV2.y, 0.0, UV2.x) / hw;
		vec4 here = PROJECTION_MATRIX * (MODELVIEW_MATRIX * vec4(VERTEX, 1.0));
		vec4 there = PROJECTION_MATRIX * (MODELVIEW_MATRIX * vec4(VERTEX - 2.0 * out_m, 1.0));
		vec4 on = PROJECTION_MATRIX * (MODELVIEW_MATRIX * vec4(VERTEX + along_m, 1.0));
		if (here.w > 0.01 && there.w > 0.01 && on.w > 0.01) {
			// The strip's thickness on screen, in pixels: its width across,
			// measured square to the way it runs on screen (seen at a slant
			// the two sides land close together however far apart their
			// corners are).
			vec2 h = here.xy / here.w * 0.5 * VIEWPORT_SIZE;
			vec2 across = h - there.xy / there.w * 0.5 * VIEWPORT_SIZE;
			vec2 run = on.xy / on.w * 0.5 * VIEWPORT_SIZE - h;
			float run_len = length(run);
			float px = run_len > 0.001 ? abs(across.x * run.y - across.y * run.x) / run_len : length(across);
			float need = min_px / max(px, 0.001);
			if (need > 1.0) {
				VERTEX += out_m * (min(need, max_grow) - 1.0);
				cover = 1.0 / need;
			}
		}
	}
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = wpos.xz;
	float px = length(fwidth(p));
	float fine_ok = 1.0 - smoothstep(0.02, 0.08, px);
	float wear = smoothstep(0.35, 0.8, d_fbm(p * 1.4)) * 0.75;
	// Worn specks, a couple of centimetres: only where a pixel is under a
	// centimetre or so; farther out, their average, a slightly worn film.
	// Kept on (they were to 8 cm a pixel) each speck hit a pixel or missed
	// it, a stipple that stretched up from Low's 80% into a screen door
	// (Joe, the red crosswalks by the war memorial, 2026-12-01).
	float grain = d_noise(p * 45.0);
	float speck_ok = 1.0 - smoothstep(0.006, 0.016, px);
	wear = max(wear, mix(0.14, smoothstep(0.72, 0.78, grain), speck_ok) * 0.6 * fine_ok);
	grain = mix(0.5, grain, speck_ok);
	vec3 c = mix(paint_color * (0.9 + 0.1 * d_noise(p * 3.0)), under_color * (0.8 + 0.3 * grain), wear);
	ALBEDO = mix(under_color, c, cover);
	ROUGHNESS = mix(0.9, mix(0.6, 0.9, wear), cover);
	SPECULAR = 0.45;
}
