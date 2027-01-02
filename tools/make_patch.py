#!/usr/bin/env python3
"""A patch from one Windows build to the next, for the game's own updater
(UpdateCheck, docs/website.md "Downloads and updates").

    python3 tools/make_patch.py OLD_DIR NEW_DIR FROM_VERSION TO_VERSION OUT.zip

OLD_DIR and NEW_DIR are the two builds' folders (the Release zips,
unpacked). The patch is a zip holding patch.json and, for each file that
changed:

  * a big one (over 1 MB, the game's exe with its data inside): the
    difference from the old one, made with `zstd --patch-from` (the
    game applies it with the zstd.exe that ships beside it), as
    patched/NAME.zst;
  * a small or new one: the whole file, as whole/NAME.

patch.json says which is which, with each new file's SHA-256 so the game
can check what it made before swapping it in, and which old files are gone.
Files that didn't change aren't in it at all.

Needs the zstd command (apt install zstd). Prints the patch's size.
"""

import hashlib
import json
import os
import subprocess
import sys
import tempfile
import zipfile

BIG = 1 << 20


def sha256(path: str) -> str:
    h = hashlib.sha256()
    with open(path, "rb") as f:
        for block in iter(lambda: f.read(1 << 20), b""):
            h.update(block)
    return h.hexdigest()


def files(root: str) -> dict:
    out = {}
    for d, _, names in os.walk(root):
        for n in names:
            p = os.path.join(d, n)
            out[os.path.relpath(p, root).replace(os.sep, "/")] = p
    return out


def same(a: str, b: str) -> bool:
    return os.path.getsize(a) == os.path.getsize(b) and sha256(a) == sha256(b)


def main() -> int:
    if len(sys.argv) != 6:
        print(__doc__)
        return 2
    old_dir, new_dir, from_v, to_v, out = sys.argv[1:]
    old, new = files(old_dir), files(new_dir)
    manifest = {"from": from_v, "to": to_v, "patched": [], "whole": [], "gone": sorted(set(old) - set(new))}
    with tempfile.TemporaryDirectory() as tmp, zipfile.ZipFile(out, "w", zipfile.ZIP_STORED) as z:
        for name in sorted(new):
            path = new[name]
            if name in old and same(old[name], path):
                continue
            if name in old and os.path.getsize(path) > BIG:
                diff = os.path.join(tmp, "diff.zst")
                subprocess.run(["zstd", "-q", "-f", "-19", "-T0", "--long=31",
                                "--patch-from=" + old[name], path, "-o", diff], check=True)
                z.write(diff, "patched/" + name + ".zst")
                os.remove(diff)
                manifest["patched"].append({"name": name, "sha256": sha256(path), "size": os.path.getsize(path)})
            else:
                z.write(path, "whole/" + name, zipfile.ZIP_DEFLATED)
                manifest["whole"].append({"name": name, "sha256": sha256(path)})
        z.writestr("patch.json", json.dumps(manifest, indent=1))
    print("%s: %s to %s, %.1f MB (%d patched, %d whole, %d gone)" % (
        out, from_v, to_v, os.path.getsize(out) / 1e6,
        len(manifest["patched"]), len(manifest["whole"]), len(manifest["gone"])))
    return 0


if __name__ == "__main__":
    sys.exit(main())
