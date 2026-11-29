// Style lab (preview only): car glass, dark and solid-looking, with a sky
// painted in it: blue above the horizon, a bright band at it, the warm
// dark of the street below, and a soft diagonal glint that slides as the
// car moves. You see the people inside, dimly.
shader_type spatial;
render_mode blend_mix, cull_back, diffuse_lambert, specular_schlick_ggx, depth_draw_opaque;

varying vec3 v_local;

void vertex() {
	v_local = VERTEX;
}

void fragment() {
	vec3 r = (INV_VIEW_MATRIX * vec4(reflect(-VIEW, NORMAL), 0.0)).xyz;
	float sky = smoothstep(-0.04, 0.35, r.y);
	float band = exp(-pow((r.y - 0.03) / 0.06, 2.0));
	vec3 refl = mix(vec3(0.05, 0.045, 0.04), vec3(0.32, 0.42, 0.58), sky) + vec3(0.65, 0.6, 0.52) * band * 0.7;
	float glint = smoothstep(0.42, 0.5, fract((v_local.z * 0.6 + v_local.y * 0.9) * 0.9)) * (1.0 - smoothstep(0.5, 0.62, fract((v_local.z * 0.6 + v_local.y * 0.9) * 0.9)));
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	ALBEDO = vec3(0.03, 0.035, 0.04);
	ROUGHNESS = 0.08;
	SPECULAR = 0.6;
	EMISSION = refl * (0.35 + 0.65 * fres) + vec3(0.55, 0.6, 0.65) * glint * 0.12;
	ALPHA = mix(0.78, 0.97, fres);
}
