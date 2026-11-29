// Style lab (preview only): satin car paint. The colour is a uniform (one
// mesh for every colour), lit with soft wrapped light; a little darker
// toward the sills so the car sits on the road; and the sky drawn in it as
// a soft horizon at glancing angles instead of a mirror's reflection.
shader_type spatial;
render_mode diffuse_lambert_wrap, specular_schlick_ggx;

uniform vec4 paint : source_color = vec4(1.0);
varying float v_y;

void vertex() {
	v_y = VERTEX.y;
}

void fragment() {
	vec3 base = paint.rgb * COLOR.rgb;
	base *= mix(0.6, 1.0, smoothstep(0.18, 0.78, v_y));
	ALBEDO = base;
	ROUGHNESS = 0.34;
	SPECULAR = 0.42;
	vec3 r = (INV_VIEW_MATRIX * vec4(reflect(-VIEW, NORMAL), 0.0)).xyz;
	float sky = smoothstep(-0.08, 0.2, r.y);
	float band = exp(-pow((r.y - 0.04) / 0.07, 2.0));
	vec3 refl = mix(vec3(0.07, 0.06, 0.055), vec3(0.45, 0.55, 0.72), sky) + vec3(0.5, 0.45, 0.38) * band * 0.6;
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.5);
	EMISSION = refl * fres * 0.45;
	RIM = 0.25;
	RIM_TINT = 0.6;
}
