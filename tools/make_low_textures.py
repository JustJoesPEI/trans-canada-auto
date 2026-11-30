#!/usr/bin/env python3
"""Makes the half-size copies of textures that the Low graphics setting
loads instead of the full ones (WorldLod.texture), to save graphics memory
on laptops whose graphics share the computer's memory (docs/world_art.md,
"Graphics memory").

    python3 tools/make_low_textures.py

Only for pictures that Low never shows bigger than half their size: Low
draws the town at 60% of the screen to start with, and these are only ever
seen small (the prints on people's clothes: a chest print is 0.3 m, about
100 pixels from the chase camera, and its tile is 512). Each copy goes in
a `low/` folder beside its original, with the original's import settings
(VRAM-compressed, mipmapped), and is redrawn from it: run this again after
remaking an original (tools/make_clothing_prints.py,
tools/make_uniform_prints.py).

Commit each copy's .import with it (`git add -f`: .gitignore leaves out
every .import). Without it the build imports the copy with Godot's
defaults, uncompressed and with no mipmaps: until Nov 2026 the clothing
prints were 5 MB on Low instead of under 2, and the plaid shimmered.
"""
import os

from PIL import Image

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
TEXTURES = [
    "textures/clothing/prints.png",
    "textures/clothing/uniform_prints.png",
]


def main():
    for rel in TEXTURES:
        src = os.path.join(ROOT, rel)
        out_dir = os.path.join(os.path.dirname(src), "low")
        os.makedirs(out_dir, exist_ok=True)
        out = os.path.join(out_dir, os.path.basename(src))
        im = Image.open(src)
        half = im.resize((im.width // 2, im.height // 2), Image.LANCZOS)
        half.save(out, optimize=True)
        # The original's import settings, without what Godot fills in itself.
        params = open(src + ".import").read().split("[params]", 1)[1]
        res = "res://" + os.path.relpath(out, ROOT).replace(os.sep, "/")
        with open(out + ".import", "w") as f:
            f.write('[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\n\n[deps]\n\nsource_file="%s"\n\n[params]%s' % (res, params))
        print("wrote %s %dx%d" % (os.path.relpath(out, ROOT), half.width, half.height))


if __name__ == "__main__":
    main()
