// A panel gap on a vehicle's paint (MeshKit.seam_quad): UV.x runs 0 to 1
// across it, UV.y is its shade (its colour is the paint's times that; 0
// on everything that isn't a gap). A gap is 8 to 16 mm: a few car lengths
// off it's a fraction of a pixel and, drawn as it is, breaks into dark
// dashes that crawl along the body as the car moves. So it fades back to
// the paint as it goes under a pixel and a half: crisp up close, gone
// where it can only flicker. Takes and gives the sRGB vertex colour.
// Call it outside any branch: it takes a derivative.
vec3 seam_fade(vec3 c, vec2 uv) {
	float px = 1.0 / max(fwidth(uv.x), 1e-4); // its width on screen
	if (uv.y <= 0.0 || uv.y >= 1.0) {
		return c;
	}
	float keep = smoothstep(0.4, 1.5, px);
	return mix(c / uv.y, c, keep);
}

// Specular anti-aliasing: a shine as tight as a clear coat's lands on one
// facet of a low-poly body in one frame and the next in the next, and
// sparkles as the car moves. Where the surface turns faster than a pixel
// can show (the normal's change across the pixel), the shine is widened
// by about that much, so it slides instead (Tokuyoshi and Kaplanyan's
// filtering, cut down). Up close the normal barely turns within a pixel
// and nothing changes.
float shine_filtered(float roughness, vec3 normal) {
	vec3 dn = fwidth(normal);
	float k = min(dot(dn, dn) * 0.5, 0.18);
	return sqrt(roughness * roughness + k);
}
