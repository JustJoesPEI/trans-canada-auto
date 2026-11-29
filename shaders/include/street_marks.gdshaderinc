// Street furniture on the asphalt (textures/ground/street_decals.png, made
// by tools/make_street_decals.py): one mark centred in each 256 px layer,
// RGB the change to the surface under it (a multiplier, 0.5 = none), A how
// much of it is there. The asphalt shader places them along the street from
// a hash of the spot, so a pixel reads at most one and none is a node or a
// Decal.
//
// Layers: 0 manhole cover. (The storm drain was layer 1, placed in the
// gutter from pixel derivatives; it came out as a speckled smear down the
// curb, and is a curb prop now: StreetClutter.drains.) The cracks,
// patches, oil and tyre marks the array used to hold went with the calmer
// style (docs/style.md: no grain, pits, gum, oil or grime); the tool still
// draws them, should one come back.

uniform sampler2DArray street_decals : filter_linear_mipmap_anisotropic, repeat_disable;

const float MARK_MANHOLE = 0.0;
// Roughness each mark leaves.
const float MARK_ROUGH[1] = float[1](0.55);

// The mark `layer` at q (-1..1 across the mark's square), with q's change
// per pixel given (it's read inside branches, where the GPU's own
// derivatives can't be trusted). Outside the square: nothing, unread.
vec4 street_mark(vec2 q, vec2 dqx, vec2 dqy, float layer) {
	if (abs(q.x) >= 1.0 || abs(q.y) >= 1.0) {
		return vec4(0.5, 0.5, 0.5, 0.0);
	}
	return textureGrad(street_decals, vec3(q * 0.5 + 0.5, layer), dqx * 0.5, dqy * 0.5);
}
