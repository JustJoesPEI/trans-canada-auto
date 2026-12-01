shader_type spatial;
// A truck's stand-in past Car.DISTANT_FROM (TruckBuilder._distant): its
// colours are the vertex colours, and the finish each part had in the full
// model rides in the vertex alpha, so the whole truck is one surface, one
// draw call: 1 paint (a little metallic, under a clear coat, as
// car_paint.gdshader), 0.67 chrome, 0.33 glass and gloss (lamps), 0 the
// rest (steel, rubber, plastic, the wood of a deck).

vec3 to_linear(vec3 c) {
	return mix(c / 12.92, pow((c + vec3(0.055)) / 1.055, vec3(2.4)), step(vec3(0.04045), c));
}

void fragment() {
	float kind = COLOR.a;
	float paint = step(0.84, kind);
	float chrome = step(0.5, kind) * (1.0 - paint);
	float gloss = step(0.17, kind) * (1.0 - step(0.5, kind));
	ALBEDO = to_linear(COLOR.rgb);
	METALLIC = 0.45 * paint + chrome;
	SPECULAR = mix(0.35, 0.6, paint + gloss);
	ROUGHNESS = mix(0.8, 0.3, paint) - 0.6 * chrome - 0.7 * gloss;
	CLEARCOAT = paint;
	CLEARCOAT_ROUGHNESS = 0.04;
}
