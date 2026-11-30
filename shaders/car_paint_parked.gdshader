shader_type spatial;
// Everything opaque on the cars parked along the curbs, in one surface (see
// CarBuilder._commit_parked). UV2.x says which finish a vertex is:
//   0 paint  1 gloss (chrome, lenses)  2 rough (tyres, trim)  3 satin  4 metal
// matching CarBuilder.material(). A whole tile of one model is a single
// MultiMesh; each car's colour comes from its instance custom data and the
// paint's vertex colours shade it (white is the colour itself, darker for
// the panel gaps, which fade into the paint when they're too thin on screen
// to draw: car_seam.gdshaderinc). The other finishes take their vertex
// colour as it is.

#include "res://shaders/include/car_seam.gdshaderinc"

varying vec3 paint;
varying flat float finish;

vec3 to_linear(vec3 c) {
	return mix(c / 12.92, pow((c + vec3(0.055)) / 1.055, vec3(2.4)), step(vec3(0.04045), c));
}

void vertex() {
	paint = INSTANCE_CUSTOM.rgb;
	finish = UV2.x;
}

void fragment() {
	// Worked out for every pixel before the finishes split, so the
	// derivatives are taken in step (car_seam.gdshaderinc).
	vec3 dn = fwidth(NORMAL);
	float k = min(dot(dn, dn) * 0.5, 0.18);
	vec3 painted = seam_fade(COLOR.rgb, UV);
	if (finish < 0.5) {
		ALBEDO = to_linear(painted * paint);
		METALLIC = 0.45;
		SPECULAR = 0.6;
		ROUGHNESS = sqrt(0.09 + k);
		CLEARCOAT = 1.0;
		CLEARCOAT_ROUGHNESS = sqrt(0.0016 + k);
	} else {
		ALBEDO = to_linear(COLOR.rgb);
		if (finish < 1.5) {
			ROUGHNESS = sqrt(0.0144 + k);
			SPECULAR = 0.7;
			CLEARCOAT = 1.0;
			CLEARCOAT_ROUGHNESS = sqrt(0.0009 + k);
		} else if (finish < 2.5) {
			ROUGHNESS = 0.8;
			SPECULAR = 0.35;
		} else if (finish < 3.5) {
			ROUGHNESS = 0.42;
			SPECULAR = 0.45;
		} else {
			METALLIC = 1.0;
			ROUGHNESS = sqrt(0.0256 + k);
		}
	}
}
