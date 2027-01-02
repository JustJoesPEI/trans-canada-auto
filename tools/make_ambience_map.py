#!/usr/bin/env python3
"""Bakes what the town sounds like where you stand: data/ambience.bin and
data/ambience.json, for WorldAmbience (scripts/world/world_ambience.gd).

    pip install numpy scipy pillow
    python3 tools/make_ambience_map.py

Sound carries, so what you hear isn't what's under your feet but what's
around you for a hundred metres or so. Four layers, on a 10 m grid over the
whole map (the elevation grid's area, from its north-west corner):

  * water: the harbour and the rivers, ground below sea level (the terrain's
    Terrain.WATER_Y, from the lidar heights). Blurred wide: the water slaps
    on the shore and the gulls work the whole waterfront.
  * trees: the lidar's and the mapped ones, by the ground their crowns
    cover. That's songbirds and leaves in the wind.
  * open: grass, fields and wetland from the ground mask, where there are
    no trees over it. That's crickets in the afternoon.
  * built: building footprints and asphalt (parking, commercial land, the
    streets). That's the town's hum, far traffic and the odd door or horn.

Each is a byte per cell (0..255), the four interleaved (water, trees,
open, built), zlib-compressed. ambience.json says where the grid is and lists the
churches, whose bells ring the hour.
"""

import glob
import json
import math
import os
import zlib

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
CELL = 10.0 # metres per cell of the output
FINE = 2.0 # metres per pixel the footprints are drawn at
WATER_Y = 0.15 # Terrain.WATER_Y
# How far each layer carries (Gaussian sigma, m).
REACH = {"water": 45.0, "trees": 30.0, "open": 40.0, "built": 60.0}
# Cover that counts as "all of it" once blurred (a share of the ground).
FULL = {"water": 0.35, "trees": 0.4, "open": 0.6, "built": 0.4}
CHURCH_WORDS = ("church", "cathedral", "basilica", "parish", "chapel")


def main():
    cfg = json.load(open(os.path.join(ROOT, "data", "map_config.json"), encoding="utf-8"))
    el = json.load(open(os.path.join(ROOT, "data", "elevation.json"), encoding="utf-8"))
    city = os.path.join(ROOT, cfg["city"].replace("res://", ""))
    ox, oz, sp = el["origin_x"], el["origin_z"], el["spacing"]
    nx, nz = el["nx"], el["nz"]
    width_m, depth_m = (nx - 1) * sp, (nz - 1) * sp
    w, h = int(math.ceil(width_m / CELL)), int(math.ceil(depth_m / CELL))

    lat0, lon0 = cfg["origin"]["lat"], cfg["origin"]["lon"]
    phi = math.radians(lat0)
    m_lat = 111132.92 - 559.82 * math.cos(2 * phi) + 1.175 * math.cos(4 * phi)
    m_lon = 111412.84 * math.cos(phi) - 93.5 * math.cos(3 * phi)

    def world(c):
        return ((c[0] - lon0) * m_lon, -(c[1] - lat0) * m_lat)

    # --- water: heights below sea level -----------------------------------------------
    raw = zlib.decompress(open(os.path.join(ROOT, "data", el["file"]), "rb").read())
    heights = np.frombuffer(raw, dtype="<i2").reshape(nz, nx).astype(np.float32) / 100.0
    wet = (heights < WATER_Y).astype(np.float32)
    k = int(round(CELL / sp))
    water = _pool(wet, k, h, w)

    # --- footprints and trees, drawn at FINE m per pixel -------------------------------
    fw, fh = int(math.ceil(width_m / FINE)), int(math.ceil(depth_m / FINE))
    bimg = Image.new("L", (fw, fh), 0)
    timg = Image.new("L", (fw, fh), 0)
    bd, td = ImageDraw.Draw(bimg), ImageDraw.Draw(timg)

    def px(x, z):
        return ((x - ox) / FINE, (z - oz) / FINE)

    churches = []
    for path in sorted(glob.glob(os.path.join(city, "chunks", "*.geojson"))):
        for f in json.load(open(path, encoding="utf-8"))["features"]:
            p = f["properties"]
            kind = p.get("kind")
            if kind == "building" and f.get("geometry", {}).get("type") == "Polygon":
                ring = [world(c) for c in f["geometry"]["coordinates"][0]]
                if len(ring) >= 3:
                    bd.polygon([px(x, z) for x, z in ring], fill=255)
                name = str(p.get("name", "")).lower()
                if p.get("building") in ("church", "cathedral", "chapel") or any(wd in name for wd in CHURCH_WORDS):
                    xs, zs = zip(*ring)
                    area = 0.5 * abs(sum(xs[i] * zs[i - 1] - xs[i - 1] * zs[i] for i in range(len(ring))))
                    if area > 250.0:
                        churches.append({"x": round(sum(xs) / len(xs), 1), "z": round(sum(zs) / len(zs), 1),
                                         "size": round(area), "big": p.get("building") == "cathedral" or "cathedral" in name})
            elif kind == "trees":
                t = p.get("t", [])
                for i in range(0, len(t) - 4, 5):
                    x, z, r = t[i], t[i + 1], max(1.5, t[i + 3])
                    cx, cz = px(x, z)
                    td.ellipse((cx - r / FINE, cz - r / FINE, cx + r / FINE, cz + r / FINE), fill=255)
            elif kind == "point" and p.get("type") == "natural=tree" and f.get("geometry"):
                x, z = world(f["geometry"]["coordinates"])
                cx, cz = px(x, z)
                td.ellipse((cx - 2, cz - 2, cx + 2, cz + 2), fill=255)
    k2 = int(round(CELL / FINE))
    buildings = _pool(np.asarray(bimg, np.float32) / 255.0, k2, h, w)
    canopy = _pool(np.asarray(timg, np.float32) / 255.0, k2, h, w)

    # --- grass and asphalt from the ground mask (4 m, packed; make_ground_mask.py) ----
    gm = np.asarray(Image.open(os.path.join(ROOT, "data", "ground_mask.png")), np.uint8)
    grass = (gm & 1).astype(np.float32)
    asphalt = ((gm >> 1) & 1).astype(np.float32)
    b_kind = (gm >> 4) & 7 # 1 sand, 2 wetland, 3 field, 4 plaza, 5 woodland floor
    grass = np.maximum(grass, np.isin(b_kind, (2, 3, 5)).astype(np.float32))
    plaza = (b_kind == 4).astype(np.float32)
    gres = width_m / gm.shape[1]
    grass_c = _resample(grass, gres, h, w)
    asphalt_c = _resample(np.maximum(asphalt, plaza), gres, h, w)

    trees = np.clip(canopy, 0.0, 1.0) * (1.0 - water)
    open_ground = np.clip(grass_c - canopy, 0.0, 1.0) * (1.0 - water)
    built = np.clip(buildings + 0.45 * asphalt_c, 0.0, 1.0)

    layers = []
    for name, a in (("water", water), ("trees", trees), ("open", open_ground), ("built", built)):
        b = ndimage.gaussian_filter(a, REACH[name] / CELL, mode="nearest")
        b = np.clip(b / FULL[name], 0.0, 1.0)
        layers.append((b * 255.0 + 0.5).astype(np.uint8))
        print("%-6s mean %.2f, cells over half: %d" % (name, b.mean(), int((b > 0.5).sum())))
    out = np.stack(layers, axis=-1) # (h, w, 4)
    open(os.path.join(ROOT, "data", "ambience.bin"), "wb").write(zlib.compress(out.tobytes(), 9))
    meta = {
        "_comment": "Made by tools/make_ambience_map.py: what the town sounds like where you stand (WorldAmbience). ambience.bin is bytes (water, trees, open, built) per cell, row by row from the north-west corner, zlib.",
        "origin_x": ox, "origin_z": oz, "cell": CELL, "width": w, "height": h,
        "churches": churches,
    }
    json.dump(meta, open(os.path.join(ROOT, "data", "ambience.json"), "w", encoding="utf-8"), indent=1)
    print("wrote data/ambience.bin (%d x %d at %g m), %d churches" % (w, h, CELL, len(churches)))
    if os.environ.get("AMBIENCE_PREVIEW"):
        Image.fromarray(out[:, :, [0, 1, 3]]).save(os.environ["AMBIENCE_PREVIEW"])


def _pool(a, k, h, w):
    """Mean over k x k blocks, padded out to (h, w) cells."""
    ph, pw = h * k, w * k
    pad = np.zeros((ph, pw), np.float32)
    pad[: min(ph, a.shape[0]), : min(pw, a.shape[1])] = a[:ph, :pw]
    return pad.reshape(h, k, w, k).mean(axis=(1, 3))


def _resample(a, res, h, w):
    """A grid at res m per pixel, to (h, w) cells of CELL m."""
    zoom = res / CELL
    b = ndimage.zoom(a, zoom, order=1)
    out = np.zeros((h, w), np.float32)
    out[: min(h, b.shape[0]), : min(w, b.shape[1])] = b[:h, :w]
    return out


if __name__ == "__main__":
    main()
