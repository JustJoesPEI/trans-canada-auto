shader_type spatial;
// A car's paint (CarBuilder.paint_material, one per colour): the colour
// times the vertex colour (white is the colour itself, darker for panel
// gaps and trim drawn in paint), with the finish a StandardMaterial gave
// it before: a little metallic, under a clear coat. Panel gaps fade into
// the paint when they're too thin on screen to draw (car_seam.gdshaderinc).

#include "res://shaders/include/car_seam.gdshaderinc"

uniform vec4 paint : source_color = vec4(1.0);

vec3 to_linear(vec3 c) {
	return mix(c / 12.92, pow((c + vec3(0.055)) / 1.055, vec3(2.4)), step(vec3(0.04045), c));
}

void fragment() {
	ALBEDO = paint.rgb * to_linear(seam_fade(COLOR.rgb, UV));
	METALLIC = 0.45;
	SPECULAR = 0.6;
	ROUGHNESS = shine_filtered(0.3, NORMAL);
	CLEARCOAT = 1.0;
	CLEARCOAT_ROUGHNESS = shine_filtered(0.04, NORMAL);
}
