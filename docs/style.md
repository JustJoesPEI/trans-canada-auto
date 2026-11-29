# The game's look

How Trans-Canada Auto looks, worked out with Joe (2026-11-29). It's the
picture's side of `docs/voice.md`, and works the same way: **a straight
face, and the honest line in what's shown.** Everything drawn (the town,
cars, people, props, signs, menus, loading screens, photos) follows
this, inside the drawing-cost rules of `docs/models.md` and
`docs/world_art.md`. A new model or texture isn't finished until it fits.

The short version: **the brochure, honestly.** Lit like the tourism board
shot it; full of what the brochure leaves out.

## The rules

1. **The straight face is the light.** Every frame is lit like the
   tourism ad: a warm afternoon sun, cool blue shade, a little more colour
   than life, under the game's own blue sky. Never a synthwave sunset
   (that's the other series). The light and grade are in
   `scenes/main.tscn` (sun, sky, environment adjustment).
2. **The honest line is what's in the frame.** The true, specific Island
   detail: portables behind the school, NOW HIRING / STAFF HOUSING NOT
   INCLUDED, a crane over another condo, the Tim's line out onto
   Riverside, a vinyl box between two heritage houses, the patched
   pothole, the lifted truck. Dirt isn't the joke; the situation is. No
   grime for its own sake.
3. **Real, not cute.** Believable proportions and silhouettes, simplified
   but grounded. No toy look, nothing chunky-friendly or twee (no
   gingerbread). Cars look like what people here drive; people look like
   Islanders. Nobody in the frame knows they're funny: silly things (the
   Boo-Boo Bus) are drawn dead straight.
4. **The palette is the place.** Red clay, field green, harbour blue, and
   the real house colours (by neighbourhood, `data/map_config.json`),
   beige vinyl included. Truth over prettiness.
5. **Surfaces are colour and light, not photo noise.** Materials show
   their shapes (bricks, boards, slabs, leaves) with clean joints and a
   lit edge; colour drifts in broad patches. No grain, pits, gum, oil or
   grime texture. Wear only where it tells something.
6. **Lettering is the hero.** Signs, fleet lettering, school signs,
   sandwich boards, ads and prints are made properly, to one standard,
   because that's where the jokes are. In a calm, clean world the words
   are the sharpest thing on screen.
7. **Brandable people and cars.** A TCA person and a TCA car are
   recognizable in silhouette, by one consistent way of simplifying the
   real thing, never by cartoon proportions (worked out in the people and
   vehicles rework; record what Joe picks below).
8. **Photos borrow the formats.** A shot can come out as a tourism ad, a
   real-estate listing or a Kinbook post: the format is the straight face,
   the caption the honest line (and the caption follows `docs/voice.md`).

## Tried with Joe

| Landed | Why |
|---|---|
| The warm afternoon light and colour grade | The straight face; it made the town feel like a place |
| Calmer, cleaner textures (the "Painted Island" pass: no grain or grime, lit edges, broad colour drift) | One standard for the town, the cars and the people |

| Didn't land | Lesson |
|---|---|
| Plastic toy figures for people | Cute and borrowed; we want our own, grounded |
| A whole-screen inked outline / comic filter | Didn't look good; the look has to come from the things themselves |
| Blurring the existing photo-style textures | Paving didn't change, leaves broke up: restyle at the source |
| Gingerbread trim, chunky-friendly shapes, "Greetings from" postcards | Twee: doesn't fit the voice |
