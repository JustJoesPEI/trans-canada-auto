// Style lab (preview only): the diecast cars' paint. A deep gloss: a
// metallic base under a hard clear coat, and, because a car in the open
// shows the world in its panels, a cheap stand-in for that reflection: the
// sky above, a bright horizon line, the dark road below, strongest at
// glancing angles (Fresnel). That horizon line running down the doors is
// what makes a model car look like a model car. No textures, no probes.
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform vec4 paint : source_color = vec4(1.0);
uniform float flake = 0.6;

varying vec3 v_local;

float hash(vec3 p) {
	return fract(sin(dot(p, vec3(12.9898, 78.233, 37.719))) * 43758.5453);
}

void vertex() {
	v_local = VERTEX;
}

void fragment() {
	vec3 base = paint.rgb * COLOR.rgb;
	// Metallic flake: a faint sparkle in the sun, only up close.
	float f = hash(floor(v_local * 900.0));
	ALBEDO = base * (1.0 + (f - 0.5) * 0.08 * flake);
	METALLIC = 0.4;
	ROUGHNESS = 0.3;
	SPECULAR = 0.55;
	CLEARCOAT = 1.0;
	CLEARCOAT_ROUGHNESS = 0.02;
	vec3 n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec3 v = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	vec3 r = reflect(-v, n);
	float fres = 0.04 + 0.96 * pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 5.0);
	vec3 sky = mix(vec3(0.72, 0.74, 0.76), vec3(0.32, 0.48, 0.72), smoothstep(0.02, 0.6, r.y));
	vec3 ground = vec3(0.1, 0.09, 0.085);
	vec3 env = mix(ground, sky, smoothstep(-0.015, 0.015, r.y));
	// The horizon: a crisp bright line, just above level.
	env += vec3(1.1, 1.0, 0.88) * (smoothstep(0.0, 0.012, r.y) - smoothstep(0.03, 0.06, r.y)) * 0.9;
	EMISSION = env * fres * 0.55 * (0.4 + 0.6 * dot(base, vec3(0.3, 0.59, 0.11)) + 0.3);
	RIM = 0.1;
}
