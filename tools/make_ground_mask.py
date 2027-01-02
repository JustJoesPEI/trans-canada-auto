#!/usr/bin/env python3
"""Paint the OSM ground areas into images the terrain shader reads.

Lawns and parks, parking lots and driveways, stone-paved squares and paths
are drawn as four layers:
    R = grass, G = parking and driveways (asphalt),
    B = what else the ground is: 255 plaza (stone), 190 farm field
        (soil), 125 wetland, 60 sand (beaches, bunkers), 30 woodland floor
        (leaf litter under the trees), 95 mud and 160 clay (the mud run's
        holes and its climb); one value per pixel, which the shader reads
        without blending,
    A = path: 255 brick footpath, 100 gravel trail, 180 dirt track (a
        mud run's trail, churned by tyres)
and packed into one byte a pixel (pack() below: a quarter of the graphics
memory of RGBA, and still exact), which terrain_ground.gdshader unpacks.
Anything left blank is ordinary rough grass. Because the
terrain mesh reads these, the areas follow the real slope with no extra
geometry. Yards in residential areas, school grounds, cemeteries and
playing fields are lawn; commercial and industrial land is asphalt.

The same areas are also written as what a tyre drives on (GroundMap): one
byte per square metre, a GroundMap kind (KINDS below), zlib-compressed, in
data/city/ground/X_Z.bin. Fields are mud, wetland is a bog, sand is soft.

Three outputs:
  * data/city/masks/X_Z.bin, one per map chunk (same squares as
    data/city/chunks), at --resolution metres per pixel. The game loads the
    ones near the player. Two bytes a pixel (zlib): the packed layers, and
    how far each pixel's middle is from the edge of what shows there
    (edge_distances), so the shader draws an edge where the map has it,
    not in the pixels' stair steps.
  * data/ground_mask.png, the whole map at --coarse metres per pixel, for
    the low-detail ground further away.
  * data/city/ground/X_Z.bin, per chunk, what the ground is to drive on,
    a byte per metre.

Hand edits (data/edits.json, the map editor's) are laid over the OSM
areas the way the game lays them over its data: areas deleted or given new
tags or a new outline under "features" ("area:<osm id>"), and new areas in
"new_features" (kind "area", a "ring" of [longitude, latitude]). Run it
again after adding or changing an area in the editor; --chunks rewrites
only the squares named (and the whole-map mask), leaving the rest as they
are:

    python3 tools/make_ground_mask.py --chunks 6_-10,6_-11

Run after osm_to_geojson.py and fetch_elevation.py. Needs Pillow.
--repack packs masks written as RGBA (before the masks were packed) in
place, without painting anything again.

    python3 tools/make_ground_mask.py --resolution 0.5 --coarse 4
"""

import argparse
import glob
import json
import math
import os
import zlib

import numpy as np
from PIL import Image, ImageChops, ImageDraw

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))

# Must match the categories terrain_ground.gdshader draws.
YARDS = {"landuse=residential", "landuse=cemetery", "landuse=recreation_ground", "landuse=meadow",
         "amenity=school", "amenity=university", "amenity=college", "leisure=common",
         "leisure=golf_course"}
# Soft ground: its B value in the mask and its GroundMap kind.
SOFT = {"landuse=farmland": "field", "natural=wetland": "wet", "natural=sand": "sand", "natural=beach": "sand",
        "natural=wood": "woods", "landuse=forest": "woods",
        "natural=mud": "mud", "tca:ground=clay": "clay"}
SOFT_B = {"field": 190, "wet": 125, "sand": 60, "woods": 30, "mud": 95, "clay": 160}
# What a tyre finds on each soft kind (GroundMap): the mud run's holes are
# bog, its climb wet clay like a ploughed field, the woods rough.
SOFT_GROUND = {"field": "field", "wet": "wet", "sand": "sand", "woods": "rough", "mud": "wet", "clay": "field"}
# A dirt track drawn as an area (the mud run's trail, map editor
# "tca:ground=trail"): a dirt track (path 180), rough to drive.
TRAIL = "tca:ground=trail"
# GroundMap kinds (scripts/world/ground_map.gd): what each spot is to a tyre.
KINDS = {"paved": 0, "gravel": 1, "lawn": 2, "rough": 3, "field": 4, "wet": 5, "sand": 6}
# Mapped areas that are lawn to look at but rough, uneven ground to drive on.
ROUGH_AREAS = {"landuse=meadow", "natural=wood", "landuse=forest", "natural=scrub", "natural=grassland"}
BARE = {"landuse=commercial", "landuse=retail", "landuse=industrial", "landuse=paved"}
GRASS = {"landuse=grass", "landuse=village_green", "landuse=flowerbed", "landuse=religious",
         "leisure=park", "leisure=garden", "leisure=playground",
         "natural=scrub", "natural=grassland", "leisure=pitch", "leisure=sports_centre"}
PLAZA = {"highway=pedestrian", "highway=footway", "area:highway=pedestrian", "area:highway=footway",
         "place=square", "leisure=outdoor_seating", "amenity=fountain", "leisure=track"}
# Lines painted as paths: width in metres and alpha (255 brick, 100 gravel).
PATHS = {"footway": (2.2, 255), "pedestrian": (4.0, 255), "steps": (2.0, 255),
         "path": (2.0, 100), "cycleway": (3.0, 100), "track": (3.0, 100), "bridleway": (2.0, 100)}
# Surfaces that make a footway a track, not brick (painted as gravel), and
# one that leaves nothing to paint (a mown path through the grass).
UNPAVED = {"gravel", "fine_gravel", "dirt", "ground", "earth", "woodchips", "compacted", "unpaved", "mud"}
MOWN = {"grass"}


def path_style(p):
    """(width, alpha) a path line is painted with, or None for no path."""
    hw = p.get("highway")
    if hw not in PATHS or p.get("area") == "yes" or p.get("footway") in ("sidewalk", "crossing"):
        return None
    surface = p.get("surface", "")
    if surface in MOWN:
        return None
    width, alpha = PATHS[hw]
    return (width, 100) if surface in UNPAVED else (width, alpha)


# Service roads aren't built as streets; they're painted as asphalt.
SERVICE = {"driveway": 3.2, "parking_aisle": 6.0, "alley": 4.0, "drive-through": 3.5, "": 5.0}


# The values each layer can take, in the order of their codes in pack().
B_CODES = (0, 60, 125, 190, 255, 30, 95, 160)
A_CODES = (0, 100, 255, 180)


def pack(img):
    """The four layers of an RGBA mask in one 8-bit grey image: bit 0 grass
    (R), bit 1 asphalt (G), bits 2-3 the path (A: 1 gravel, 2 brick, 3 dirt track), bits
    4-6 the B kind (1 sand, 2 wetland, 3 field, 4 plaza, 5 woodland
    floor, 6 mud, 7 clay). Exact: every value
    a layer can have has its own code (anything else is an error)."""
    r, g, b, a = img.split()
    lut_b = [0] * 256
    lut_a = [0] * 256
    for i in range(256):
        lut_b[i] = (B_CODES.index(i) << 4) if i in B_CODES else 255
        lut_a[i] = (A_CODES.index(i) << 2) if i in A_CODES else 255
    for band, name in ((r, "R"), (g, "G")):
        if any(band.histogram()[1:255]):
            raise ValueError("mask %s layer has values other than 0 and 255" % name)
    bb = b.point(lut_b)
    aa = a.point(lut_a)
    if 255 in (bb.getextrema()[1], aa.getextrema()[1]):
        raise ValueError("mask B or A layer has a value with no code")
    rr = r.point(lambda v: 1 if v else 0)
    gg = g.point(lambda v: 2 if v else 0)
    # The bits never overlap (and add up to under 128), so adding is OR.
    return ImageChops.add(ImageChops.add(rr, gg), ImageChops.add(bb, aa))


def repack(paths):
    """Packs RGBA masks (written before pack()) in place."""
    n = 0
    for path in paths:
        img = Image.open(path)
        if img.mode in ("L", "LA"):
            continue
        pack(img.convert("RGBA")).save(path, optimize=True)
        n += 1
    print("packed %d masks" % n)


def kind(props):
    surface = props.get("surface", "")
    t = props.get("type", "")
    if t == "leisure=track" and surface in ("asphalt", "paved") and not str(props.get("osm_id", "")).startswith("r"):
        return "track" # a paved walk round a lawn, drawn as its outline
    if surface == "grass":
        return "grass"
    if surface in ("paving_stones", "brick", "sett", "concrete") and t != "amenity=parking":
        return "plaza"
    if t == "amenity=parking" or surface == "asphalt":
        return "parking"
    if t == TRAIL:
        return "trail"
    if t in SOFT:
        return SOFT[t]
    if t in GRASS:
        return "grass"
    if t in PLAZA:
        return "plaza"
    if t in YARDS:
        return "yard"
    if t in BARE:
        return "bare"
    return ""


# The chunk masks carry, with each pixel's ground, how far its middle is
# from where that ground ends (EDGE_MAX metres or more is 255): worked out
# from the areas painted EDGE_SUPERSAMPLE times finer, so the shader can
# draw the edge where the map has it, between the pixels, instead of as
# the pixels' stair steps (a footpath a little off the grid's line came
# out as half-metre steps a few metres long).
EDGE_SUPERSAMPLE = 8
EDGE_MAX = 1.0


def seen(f):
    """What shows on top at each packed pixel, in the order the ground
    shader draws its layers (shaders/terrain_ground.gdshader, read_mask's
    `seen`): a path over a lot line shows as the path on both sides of it,
    so no edge is drawn there."""
    path = (f >> 2) & 3
    kind = (f >> 4) & 7
    key = np.where(f & 1, 1, 0).astype(np.uint8) # lawn over rough
    key = np.where((kind >= 1) & (kind <= 3), 10 + kind, key) # field, wetland, sand
    key = np.where(kind == 5, 15, key) # woodland floor
    key = np.where(path == 3, 23, key) # a mud run's track
    key = np.where((kind == 6) | (kind == 7), 10 + kind, key) # mud, clay
    key = np.where(f & 2, 2, key) # asphalt
    key = np.where(kind == 4, 14, key) # plaza
    key = np.where((path == 1) | (path == 2), 20 + path, key) # gravel, brick
    return key.astype(np.uint8)


def edge_distances(fine, s, res):
    """For a packed mask painted s times finer than res (metres a pixel):
    the packed ground at each coarse pixel's middle and how far (metres, up
    to EDGE_MAX) that middle is from the nearest fine pixel where something
    else shows (seen), as two uint8 arrays."""
    packed = np.asarray(fine, np.uint8)
    f = seen(packed)
    h, w = f.shape[0] // s, f.shape[1] // s
    reach = int(math.ceil(EDGE_MAX / (res / s))) + 1
    pad = np.pad(f, reach, mode="edge")
    half = s // 2
    # The coarse pixel's middle sits on the corner between fine pixels
    # half-1 and half: the fine pixel at half stands for its ground.
    own = pad[reach + half:reach + half + h * s:s, reach + half:reach + half + w * s:s]
    ground = packed[half::s, half::s][:h, :w]
    best = np.full((h, w), np.inf, np.float32)
    for ky in range(-reach, reach):
        for kx in range(-reach, reach):
            # From the corner to that fine pixel's middle, in fine pixels.
            r = math.hypot(ky + 0.5, kx + 0.5)
            if r > reach:
                continue
            y0 = reach + half + ky
            x0 = reach + half + kx
            other = pad[y0:y0 + h * s:s, x0:x0 + w * s:s]
            # The edge lies half a fine pixel short of the other ground's middle.
            np.minimum(best, np.where(other != own, np.float32(r - 0.5), np.float32(np.inf)), out=best)
    d = np.clip(best * (res / s) / EDGE_MAX, 0.0, 1.0)
    return ground, np.round(d * 255.0).astype(np.uint8)


def load_edits(path):
    """The area edits in the map editor's file: (changes by osm id, new
    areas as GeoJSON features)."""
    if not os.path.exists(path):
        return {}, []
    edits = json.load(open(path, encoding="utf-8"))
    changes = {}
    for key, ch in edits.get("features", {}).items():
        if key.startswith("area:") and isinstance(ch, dict):
            changes[key[len("area:"):]] = ch
    for rid, ch in edits.get("roads", {}).items():
        if isinstance(ch, dict) and ch.get("tags"):
            changes["road:" + str(rid)] = ch
    new = []
    for f in edits.get("new_features", []):
        if not isinstance(f, dict) or f.get("kind") != "area" or len(f.get("ring", [])) < 3:
            continue
        ring = list(f["ring"])
        if ring[0] != ring[-1]:
            ring.append(ring[0])
        props = dict(f.get("tags", {}))
        props["kind"] = "area"
        props["osm_id"] = str(f.get("id", ""))
        new.append({"type": "Feature", "properties": props, "geometry": {"type": "Polygon", "coordinates": [ring]}})
    return changes, new


def edited(areas, changes):
    """The areas with the editor's changes made: deleted ones left out,
    tags (None removes one) and outlines replaced."""
    out = []
    for f in areas:
        ch = changes.get(str(f["properties"].get("osm_id", "")))
        if ch is None:
            out.append(f)
            continue
        if ch.get("delete"):
            continue
        f = {"type": "Feature", "properties": dict(f["properties"]), "geometry": f["geometry"]}
        for k, v in ch.get("tags", {}).items():
            if v is None:
                f["properties"].pop(k, None)
            else:
                f["properties"][k] = v
        if len(ch.get("ring", [])) >= 3:
            f["geometry"] = {"type": "Polygon", "coordinates": [ch["ring"]]}
        out.append(f)
    return out


def load(city, changes, new):
    roads = [f for f in json.load(open(os.path.join(city, "roads.geojson"), encoding="utf-8"))["features"]
             if f["properties"]["kind"] == "road"]
    for f in roads:
        # The map editor's tag changes on a way (a footway retagged as a
        # woodchip path, say); None removes a tag.
        ch = changes.get("road:" + str(f["properties"].get("osm_id", "")))
        if ch:
            for k, v in ch["tags"].items():
                if v is None:
                    f["properties"].pop(k, None)
                elif not k.startswith("tca:"):
                    f["properties"][k] = v
    areas = {}
    for path in sorted(glob.glob(os.path.join(city, "chunks", "*.geojson"))):
        for f in json.load(open(path, encoding="utf-8"))["features"]:
            if f["properties"]["kind"] == "area":
                areas[f["properties"]["osm_id"]] = f
    return roads, edited(list(areas.values()), changes) + new


def paint(w, h, to_px, res, roads, areas):
    """One RGBA mask of w x h pixels; to_px maps (lon, lat) to pixel (x, y)."""
    layers = {k: Image.new("L", (w, h), 0) for k in ("grass", "parking", "plaza", "path")}
    draws = {k: ImageDraw.Draw(im) for k, im in layers.items()}
    # Fields, wetland and sand sit on the big areas round them, under
    # anything paved.
    # Big areas first, so a small park inside a residential area wins, and a
    # parking lot always wins over the lawn round it. Commercial and
    # industrial land is mostly parking and yards of asphalt in real life,
    # so it's painted as asphalt under whatever is mapped on top.
    for want in ORDER:
        for f in areas:
            k = regrass(f["properties"]) if want == "lawn_in_woods" else kind(f["properties"])
            if k != want:
                continue
            ring = [to_px(c) for c in f["geometry"]["coordinates"][0]]
            if k in ("yard", "grass", "lawn_in_woods"):
                draws["grass"].polygon(ring, fill=255)
                draws["plaza"].polygon(ring, fill=0)
                if k == "grass":
                    draws["parking"].polygon(ring, fill=0)
            elif k == "trail":
                draws["path"].polygon(ring, fill=180)
            elif k == "track":
                tw = max(1, int(round(TRACK_W / res)))
                for name, inside, edge in (("grass", 255, 0), ("parking", 0, 255), ("plaza", 0, 0)):
                    draws[name].polygon(ring, fill=inside)
                    draws[name].line(ring + ring[1:2], fill=edge, width=tw, joint="curve")
            elif k in SOFT_B:
                draws["plaza"].polygon(ring, fill=SOFT_B[k])
                draws["grass"].polygon(ring, fill=0)
                draws["parking"].polygon(ring, fill=0)
                if k in ("mud", "clay"):
                    draws["path"].polygon(ring, fill=0) # the hole, not the track through it
            elif k in ("bare", "parking"):
                draws["parking"].polygon(ring, fill=255)
                draws["grass"].polygon(ring, fill=0)
                draws["plaza"].polygon(ring, fill=0)
            else:
                draws["plaza"].polygon(ring, fill=255)
                draws["parking"].polygon(ring, fill=0)
                draws["grass"].polygon(ring, fill=0)
    for f in roads:
        p = f["properties"]
        hw = p.get("highway")
        pts = [to_px(c) for c in f["geometry"]["coordinates"]]
        if hw == "service":
            width = SERVICE.get(p.get("service", ""), SERVICE[""])
            draws["parking"].line(pts, fill=255, width=max(1, int(round(width / res))), joint="curve")
            draws["grass"].line(pts, fill=0, width=max(1, int(round(width / res))), joint="curve")
            draws["plaza"].line(pts, fill=0, width=max(1, int(round(width / res))), joint="curve")
        elif path_style(p):
            width, alpha = path_style(p)
            draws["path"].line(pts, fill=alpha, width=max(1, int(round(width / res))), joint="curve")
    return Image.merge("RGBA", (layers["grass"], layers["parking"], layers["plaza"], layers["path"]))


# Big areas first, so what's mapped inside them wins (see paint). Woods
# come after the parks round them (Victoria Park's woods are inside the
# park), then the lawns, pitches and playgrounds mapped inside a park are
# painted again over the woods ("lawn_in_woods").
ORDER = ("yard", "grass", "woods", "lawn_in_woods", "field", "wet", "sand", "trail", "mud", "clay", "bare", "parking", "plaza", "track")
# A paved track mapped as one outline (Confederation Landing's oval: an
# asphalt walk round the lawn concerts are on, CBC 2025) is drawn as that:
# a walk TRACK_W wide round a lawn. A track mapped as a ring (a
# relation with its hole, UPEI's) or unpaved (Red Shores) fills its area.
TRACK_W = 3.0


def regrass(props):
    """"lawn_in_woods" for a lawn, pitch or playground (anything grass but a
    whole park), painted again after the woods so a clearing mapped inside a
    wood stays mown; "" for the rest."""
    return "lawn_in_woods" if kind(props) == "grass" and props.get("type", "") != "leisure=park" else ""


def paint_kinds(w, h, to_px, res, roads, areas):
    """What a tyre drives on, w x h pixels of GroundMap kinds, painted in the
    same order as the mask so the two always agree."""
    img = Image.new("L", (w, h), KINDS["rough"])
    d = ImageDraw.Draw(img)
    for want in ORDER:
        for f in areas:
            k = regrass(f["properties"]) if want == "lawn_in_woods" else kind(f["properties"])
            if k != want:
                continue
            ring = [to_px(c) for c in f["geometry"]["coordinates"][0]]
            if k in ("yard", "grass", "lawn_in_woods"):
                t = f["properties"].get("type", "")
                d.polygon(ring, fill=KINDS["rough"] if t in ROUGH_AREAS else KINDS["lawn"])
            elif k == "trail":
                d.polygon(ring, fill=KINDS["rough"])
            elif k == "track":
                d.polygon(ring, fill=KINDS["lawn"])
                d.line(ring + ring[1:2], fill=KINDS["paved"], width=max(1, int(round(TRACK_W / res))), joint="curve")
            elif k in SOFT_B:
                d.polygon(ring, fill=KINDS[SOFT_GROUND[k]]) # woods: leaf litter over roots, rough
            else:
                d.polygon(ring, fill=KINDS["paved"])
    for f in roads:
        p = f["properties"]
        hw = p.get("highway")
        pts = [to_px(c) for c in f["geometry"]["coordinates"]]
        if hw == "service":
            width = SERVICE.get(p.get("service", ""), SERVICE[""])
            d.line(pts, fill=KINDS["paved"], width=max(1, int(round(width / res))), joint="curve")
        elif path_style(p):
            width, alpha = path_style(p)
            d.line(pts, fill=KINDS["paved"] if alpha == 255 else KINDS["gravel"], width=max(1, int(round(width / res))), joint="curve")
    return img


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--resolution", type=float, default=0.5, help="metres per pixel in the chunk masks")
    ap.add_argument("--coarse", type=float, default=4.0, help="metres per pixel in the whole-map mask")
    ap.add_argument("--chunks", default="", help="only rewrite these chunks' files (X_Z,X_Z,...); the rest are left as they are")
    ap.add_argument("--repack", action="store_true", help="pack masks still in RGBA, in place, and stop")
    args = ap.parse_args()
    if args.repack:
        repack([os.path.join(ROOT, "data", "ground_mask.png")])
        return
    only = set(k for k in args.chunks.split(",") if k)
    cfg = json.load(open(os.path.join(ROOT, "data", "map_config.json"), encoding="utf-8"))
    city = os.path.join(ROOT, cfg["city"].replace("res://", ""))
    index = json.load(open(os.path.join(city, "index.json"), encoding="utf-8"))
    el = json.load(open(os.path.join(ROOT, "data", "elevation.json"), encoding="utf-8"))
    lat0, lon0 = cfg["origin"]["lat"], cfg["origin"]["lon"]
    phi = math.radians(lat0)
    m_lat = 111132.92 - 559.82 * math.cos(2 * phi) + 1.175 * math.cos(4 * phi)
    m_lon = 111412.84 * math.cos(phi) - 93.5 * math.cos(3 * phi)
    changes, new_areas = load_edits(os.path.join(ROOT, cfg.get("edits", "res://data/edits.json").replace("res://", "")))
    roads, areas = load(city, changes, new_areas)

    def world(c):
        return ((c[0] - lon0) * m_lon, -(c[1] - lat0) * m_lat)

    def bounds(f):
        cs = f["geometry"]["coordinates"]
        if f["geometry"]["type"] == "Polygon":
            cs = cs[0]
        xs, zs = zip(*(world(c) for c in cs))
        return min(xs), min(zs), max(xs), max(zs)

    new_box = [(bounds(f), f) for f in new_areas]

    def areas_of(key, x0, z0):
        """A chunk's areas, as the game sees them with the edits."""
        feats = json.load(open(os.path.join(city, "chunks", key + ".geojson"), encoding="utf-8"))["features"]
        own = edited([f for f in feats if f["properties"]["kind"] == "area"], changes)
        return own + [f for (b, f) in new_box if b[2] > x0 and b[0] < x0 + size and b[3] > z0 and b[1] < z0 + size]

    keys = [k for k in index["chunks"] if not only or k in only]

    # Whole map, coarse.
    ox, oz = el["origin_x"], el["origin_z"]
    width_m = (el["nx"] - 1) * el["spacing"]
    depth_m = (el["nz"] - 1) * el["spacing"]
    res = args.coarse
    w, h = int(round(width_m / res)), int(round(depth_m / res))
    img = paint(w, h, lambda c: ((world(c)[0] - ox) / res, (world(c)[1] - oz) / res), res, roads, areas)
    pack(img).save(os.path.join(ROOT, "data", "ground_mask.png"), optimize=True)
    print("wrote data/ground_mask.png: %d x %d px at %.1f m per pixel" % (w, h, res))

    # One mask per chunk.
    size = float(index["chunk_size"])
    out_dir = os.path.join(city, "masks")
    os.makedirs(out_dir, exist_ok=True)
    for old in glob.glob(os.path.join(out_dir, "*.png")) + glob.glob(os.path.join(out_dir, "*.png.import")) + glob.glob(os.path.join(out_dir, "*.bin")):
        if not only or os.path.basename(old).split(".")[0] in only:
            os.remove(old)
    road_box = [(bounds(f), f) for f in roads if f["properties"].get("highway") in PATHS or f["properties"].get("highway") == "service"]
    res = args.resolution
    px = int(round(size / res))
    written = 0
    total = 0
    for key in keys:
        cx, cz = (int(v) for v in key.split("_"))
        x0, z0 = cx * size, cz * size
        chunk_areas = areas_of(key, x0, z0)
        pad = 6.0
        chunk_roads = [f for (b, f) in road_box if b[2] > x0 - pad and b[0] < x0 + size + pad and b[3] > z0 - pad and b[1] < z0 + size + pad]
        fr = res / EDGE_SUPERSAMPLE
        img = paint(px * EDGE_SUPERSAMPLE, px * EDGE_SUPERSAMPLE, lambda c: ((world(c)[0] - x0) / fr, (world(c)[1] - z0) / fr), fr, chunk_roads, chunk_areas)
        if not any(band.getbbox() for band in img.split()):
            continue # nothing painted (Pillow's own getbbox looks at the alpha alone)
        own, dist = edge_distances(pack(img), EDGE_SUPERSAMPLE, res)
        path = os.path.join(out_dir, key + ".bin")
        # Two bytes a pixel, row by row: the ground (packed), then the
        # distance to its edge; zlib, as the ground maps. Raw, not a PNG:
        # Godot's importer "fixes" the colour under a pixel with little
        # alpha, and the distance is exactly that near an edge.
        with open(path, "wb") as out:
            out.write(zlib.compress(np.dstack((own, dist)).astype(np.uint8).tobytes(), 9))
        written += 1
        total += os.path.getsize(path)
    print("wrote %d chunk masks in %s (%.1f MB) at %.2f m per pixel" % (written, out_dir, total / 1e6, res))

    # What each chunk is to drive on, a byte per metre.
    ground_dir = os.path.join(city, "ground")
    os.makedirs(ground_dir, exist_ok=True)
    for old in glob.glob(os.path.join(ground_dir, "*.bin")):
        if not only or os.path.basename(old)[:-4] in only:
            os.remove(old)
    res = 1.0
    px = int(round(size / res))
    written = 0
    total = 0
    for key in keys:
        cx, cz = (int(v) for v in key.split("_"))
        x0, z0 = cx * size, cz * size
        chunk_areas = areas_of(key, x0, z0)
        pad = 6.0
        chunk_roads = [f for (b, f) in road_box if b[2] > x0 - pad and b[0] < x0 + size + pad and b[3] > z0 - pad and b[1] < z0 + size + pad]
        img = paint_kinds(px, px, lambda c: ((world(c)[0] - x0) / res, (world(c)[1] - z0) / res), res, chunk_roads, chunk_areas)
        if img.getextrema() == (KINDS["rough"], KINDS["rough"]):
            continue # all rough ground, which is what a chunk with no file is
        path = os.path.join(ground_dir, key + ".bin")
        with open(path, "wb") as out:
            out.write(zlib.compress(img.tobytes(), 9))
        written += 1
        total += os.path.getsize(path)
    print("wrote %d ground maps in %s (%.1f MB) at %.0f m per cell" % (written, ground_dir, total / 1e6, res))


if __name__ == "__main__":
    main()
