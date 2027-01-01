// A licence plate: PEI white with green characters, the province's name
// over them, in a black frame. The meshes are shared by every car of a
// look; the number is the car's own (`number`, six bits a character,
// four to an int: LicencePlate.pack).
shader_type spatial;

uniform sampler2D font : filter_linear_mipmap_anisotropic, repeat_disable;
instance uniform ivec2 number = ivec2(0);

float ink(vec2 cell, vec2 p, vec2 size, vec2 dx, vec2 dy) {
	vec2 k = size / vec2(512.0, 256.0);
	return textureGrad(font, (cell + clamp(p, 0.0, 1.0) * size) / vec2(512.0, 256.0), dx * k, dy * k).r;
}

void fragment() {
	// The frame round the edge, then the plate, 0..1 across.
	vec2 p = (UV - 0.5) * vec2(1.07, 1.14) + 0.5;
	bool plate = p.x > 0.0 && p.x < 1.0 && p.y > 0.0 && p.y < 1.0;
	float k = 0.0;
	// Characters: eight places, the empty ones at the end left out.
	int n = 0;
	for (int i = 0; i < 8; i++) {
		if (((number[i / 4] >> ((i % 4) * 6)) & 63) != 0) {
			n = i + 1;
		}
	}
	float w = min(0.94 / float(max(n, 1)), 0.134);
	vec2 q = vec2((p.x - 0.5) / w + float(n) * 0.5, (p.y - 0.3) / 0.58);
	vec2 dx = dFdx(q);
	vec2 dy = dFdy(q);
	if (q.x > 0.0 && q.x < float(n) && q.y > 0.0 && q.y < 1.0) {
		int i = int(q.x);
		int c = (number[i / 4] >> ((i % 4) * 6)) & 63; // 0 nothing, 1 a space
		if (c > 1) {
			k = ink(vec2(float((c - 2) % 10) * 50.0, float((c - 2) / 10) * 56.0), vec2(fract(q.x), q.y), vec2(50.0, 56.0), dx, dy);
		}
	}
	vec2 r = vec2((p.x - 0.16) / 0.68, (p.y - 0.09) / 0.15);
	vec2 rx = dFdx(r);
	vec2 ry = dFdy(r);
	if (r.x > 0.0 && r.x < 1.0 && r.y > 0.0 && r.y < 1.0) {
		k = ink(vec2(0.0, 224.0), r, vec2(512.0, 32.0), rx, ry);
	}
	// Stamped thick, so the strokes hold their green further off.
	k = smoothstep(0.1, 0.6, k);
	// (the white and the green in linear light)
	vec3 face = mix(vec3(0.80, 0.80, 0.75), vec3(0.013, 0.064, 0.033), k);
	ALBEDO = plate ? face : vec3(0.012);
	ROUGHNESS = 0.6;
	SPECULAR = 0.3;
}
