// Style lab (preview only): lamp lenses, glowing faintly in their own colour.
shader_type spatial;
render_mode diffuse_lambert_wrap, specular_schlick_ggx;

void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 0.15;
	SPECULAR = 0.7;
	EMISSION = COLOR.rgb * 0.22;
}
