// A panel gap on a vehicle's paint (MeshKit.seam_quad): UV.x runs 0 to 1
// across it, UV.y is its shade (its colour is the paint's times that; 0
// on everything that isn't a gap). A gap is 8 to 16 mm: a few car lengths
// off it's a fraction of a pixel and, drawn as it is, breaks into dark
// dashes that crawl along the body as the car moves. So it fades back to
// the paint as it goes under a pixel and a half: crisp up close, gone
// where it can only flicker. Takes and gives the sRGB vertex colour.
vec3 seam_fade(vec3 c, vec2 uv) {
	if (uv.y <= 0.0 || uv.y >= 1.0) {
		return c;
	}
	float px = 1.0 / max(fwidth(uv.x), 1e-4); // its width on screen
	float keep = smoothstep(0.4, 1.5, px);
	return mix(c / uv.y, c, keep);
}
