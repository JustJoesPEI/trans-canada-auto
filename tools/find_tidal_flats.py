#!/usr/bin/env python3
"""Find the tidal flats the lidar caught dry and write data/tidal_flats.json.

NRCan's 2020 lidar over Charlottetown flew at low tide: mud flats, the
floors of the marinas and the docks it took for ground came in a few
centimetres to half a metre above sea level, over the game's water
(Terrain.WATER_Y, 0.15 m), and were drawn as sand. This finds them: level
ground between WATER_Y and TOP (inside a marina, anything under
MARINA_TOP: its mud banks), joined to the harbour, clear of the streets
and buildings and of mapped land (woods, yards, fields, parking), and
writes each one's outline. The game lowers the grid points inside to DEPTH
at startup, only those still under TOP (WorldBuilder, Terrain.sink_area),
so an outline can't take the bank beside it down too.

Run again after fetch_elevation.py or osm_to_geojson.py:

    python3 tools/find_tidal_flats.py
"""

import glob
import json
import math
import os
import zlib

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage
from shapely.geometry import box
from shapely.ops import unary_union

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
WATER_Y = 0.15   # Terrain.WATER_Y
TOP = 0.55       # m: flats lie under this (a high tide covers them)
DEPTH = -0.4     # m: where they go (docks moor over -0.2, TownDressing)
MARINA_TOP = 1.1 # m: inside a marina (leisure=marina), its mud banks too
MIN_AREA = 150.0 # m2
SEA_CELLS = 20000
# Mapped land a flat never takes.
LAND = ("landuse=residential", "landuse=industrial", "landuse=commercial", "landuse=retail",
        "amenity=parking", "natural=wood", "landuse=forest", "landuse=meadow", "landuse=grass",
        "landuse=farmland", "leisure=pitch", "leisure=playground", "landuse=cemetery",
        "natural=beach", "natural=sand", "natural=wetland")
# Footpaths don't keep a flat dry: a marina's docks are mapped as footways
# out over the water.
FOOT = ("footway", "path", "pedestrian", "steps", "cycleway")


def main():
    cfg = json.load(open(os.path.join(ROOT, "data", "map_config.json"), encoding="utf-8"))
    lat0, lon0 = cfg["origin"]["lat"], cfg["origin"]["lon"]
    e = json.load(open(os.path.join(ROOT, "data", "elevation.json")))
    h = np.frombuffer(zlib.decompress(open(os.path.join(ROOT, "data", e["file"]), "rb").read()), dtype="<i2")
    h = h.reshape(e["nz"], e["nx"]) / 100.0
    ox, oz, sp = e["origin_x"], e["origin_z"], e["spacing"]
    phi = math.radians(lat0)
    m_lat = 111132.92 - 559.82 * math.cos(2 * phi) + 1.175 * math.cos(4 * phi)
    m_lon = 111412.84 * math.cos(phi) - 93.5 * math.cos(3 * phi)

    def px(q):
        return (((q[0] - lon0) * m_lon - ox) / sp, (-(q[1] - lat0) * m_lat - oz) / sp)

    nz, nx = h.shape
    built = Image.new("L", (nx, nz), 0)
    land = Image.new("L", (nx, nz), 0)
    marina = Image.new("L", (nx, nz), 0)
    db, dl, dm = ImageDraw.Draw(built), ImageDraw.Draw(land), ImageDraw.Draw(marina)
    city = os.path.join(ROOT, cfg["city"].replace("res://", ""))
    for f in glob.glob(os.path.join(city, "chunks", "*.geojson")):
        for ft in json.load(open(f, encoding="utf-8"))["features"]:
            g, p = ft.get("geometry"), ft["properties"]
            if not g or g["type"] != "Polygon":
                continue
            ring = [px(q) for q in g["coordinates"][0]]
            if p.get("kind") == "building":
                db.polygon(ring, fill=1)
            elif str(p.get("type", "")) in LAND:
                dl.polygon(ring, fill=1)
            elif str(p.get("type", "")) == "leisure=marina":
                dm.polygon(ring, fill=1)
    # Land drawn in the map editor (lawns and the like) is land too.
    edits = json.load(open(os.path.join(ROOT, "data", "edits.json"), encoding="utf-8"))
    for f in edits.get("new_features", []):
        if f.get("kind") == "area" and len(f.get("ring", [])) > 2:
            t = str(f.get("tags", {}).get("type", ""))
            if t in LAND or t.startswith("highway="):
                dl.polygon([px(q) for q in f["ring"]], fill=1)
    for ft in json.load(open(os.path.join(city, "roads.geojson"), encoding="utf-8"))["features"]:
        g = ft["geometry"]
        if g["type"] == "LineString" and ft["properties"].get("highway") not in FOOT:
            db.line([px(q) for q in g["coordinates"]], fill=1, width=6)
    blocked = ndimage.binary_dilation(np.array(built) > 0, iterations=3) | (np.array(land) > 0)

    sea = h < WATER_Y
    lab, n = ndimage.label(sea)
    sizes = ndimage.sum(sea, lab, range(1, n + 1))
    harbour = np.isin(lab, 1 + np.where(sizes > SEA_CELLS)[0])
    gz, gx = np.gradient(h)
    in_marina = np.array(marina) > 0
    cand = (h >= WATER_Y) & ~blocked & (((h < TOP) & (np.hypot(gx, gz) < 0.15)) | (in_marina & (h < MARINA_TOP)))
    lab2, n2 = ndimage.label(cand)
    touch = ndimage.binary_dilation(harbour, iterations=2)
    flats = []
    for i in range(1, n2 + 1):
        r = lab2 == i
        if r.sum() * sp * sp < MIN_AREA or not (r & touch).any():
            continue
        zs, xs = np.where(r)
        # The cells as squares round the grid points, joined, a metre out.
        shape = unary_union([box(ox + x * sp - sp / 2, oz + z * sp - sp / 2, ox + x * sp + sp / 2, oz + z * sp + sp / 2)
                             for z, x in zip(zs, xs)]).buffer(1.0).simplify(0.8)
        for poly in getattr(shape, "geoms", [shape]):
            ring = [[round(lat0 - z / m_lat, 7), round(lon0 + x / m_lon, 7)] for x, z in list(poly.exterior.coords)[:-1]]
            top = MARINA_TOP if in_marina[r].mean() > 0.5 else TOP
            flats.append({"area": round(poly.area), "top": top, "ring": ring})
    flats.sort(key=lambda f: -f["area"])
    out = {"_comment": "Tidal flats the 2020 lidar caught dry (it flew at low tide), put under the water at startup: each ring [[latitude, longitude], ...] is lowered to depth where the ground is under top (m). Made by tools/find_tidal_flats.py; run it again when the elevation or the map changes.",
           "depth": DEPTH, "top": TOP, "flats": flats}
    path = os.path.join(ROOT, "data", "tidal_flats.json")
    with open(path, "w", encoding="utf-8") as fh:
        json.dump(out, fh, separators=(",", ":"))
        fh.write("\n")
    print("wrote %s: %d flats, %d m2" % (path, len(flats), sum(f["area"] for f in flats)))


if __name__ == "__main__":
    main()
