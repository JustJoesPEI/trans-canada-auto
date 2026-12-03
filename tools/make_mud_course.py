#!/usr/bin/env python3
"""Lays out a mud run's course from its plan below and writes it into the
map edits and the street challenges:

    python3 tools/make_mud_course.py            # write data/edits.json and data/activities.json
    python3 tools/make_mud_course.py --dry-run  # say what it would write

Plot 7 (docs/design.md 8 1/2, "Mud runs"): a loop at the east end of the
Experimental Farm. Down off the ridge into the wet ground by the ponds
(two mud holes, a winch tree at each), north along the basin over a log
crossing between log piles, up the ridge's west face in wet red clay, over
the top through the woods between the research buildings, down the east
edge of the woods to a hollow (the third hole), and out to the finish.
The plan is in game metres (x east, z south; tools/shot.sh's), on the
real ground (the lidar): the climb is the steepest face the ridge has.

What it writes, every id starting "edit:plot7_" (the old ones are replaced):
  * the trail, a strip TRAIL_W wide along LINE (area "tca:ground=trail",
    painted as a dirt track, rough to drive),
  * the mud holes (area "natural=mud": bog to the tyres, dark mud and
    standing water to look at) and the climb (area "tca:ground=clay": a
    ploughed field's grip in red clay),
  * log crossings (prop=log_crossing, driven over), log piles beside the
    trail (prop=log_pile, solid, a winch anchor), fallen trees
    (prop=fallen_tree), trail stakes with flagging tape every STAKE_EVERY m,
    winch trees (natural=tree) and the sign at the start,
and the run itself in data/activities.json "mud_runs" (id RUN_ID): its
gates at LINE[GATES], the trail between them as each gate's "via".

After running it: python3 tools/make_ground_mask.py (the mud, clay and
trail are painted into the ground masks), then
godot --headless --path . --script res://tools/make_recovery_spots.gd.
"""
import json
import math
import os
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
LAT0 = 46.2346406
LON0 = -63.1255718
M_LAT = 111132.92 - 559.82 * math.cos(2 * math.radians(LAT0)) + 1.175 * math.cos(4 * math.radians(LAT0))
M_LON = 111412.84 * math.cos(math.radians(LAT0)) - 93.5 * math.cos(3 * math.radians(LAT0))

RUN_ID = "mud_plot7"
RUN_NAME = "Plot 7"
PREFIX = "edit:plot7_"
# How fast the town's middle time drives it (m/s): mud, winching, the climb.
PACE = 6.0
STAKE_EVERY = 30.0
# The sign at the start (docs/voice.md, Pending Joe).
SIGN = "SOIL COMPACTION TRIAL|PLOT 7|Volunteers bring own truck.|Results pending since 2009."

# --- the plan ---------------------------------------------------------------------------------
LINE=[(-400,-1625),(-450,-1618),(-500,-1612),(-545,-1605),(-590,-1600),(-612,-1620),(-620,-1660),
      (-618,-1700),(-612,-1740),(-603,-1780),(-595,-1820),(-588,-1852),(-570,-1872),(-540,-1868),
      (-505,-1858),(-470,-1850),(-435,-1845),(-400,-1840),(-365,-1846),(-332,-1846),(-306,-1841),(-281,-1847),
      (-260,-1855),(-225,-1848),(-190,-1838),(-160,-1825),(-140,-1800),(-132,-1770),(-130,-1740),
      (-135,-1705),(-145,-1675),(-165,-1645),(-195,-1625),(-230,-1615)]
TRAIL_W=5.0
MUD=[ # name, centre, half-length, half-width
  ("Pond hole", (-588,-1600), 17, 8),
  ("Basin hole", (-604,-1775), 15, 7),
  ("Wood hollow", (-131,-1748), 12, 6.5),
]
CLAY=(14, 18) # LINE indices of the climb: from the foot to the top
LOGS_ACROSS=[(-592,-1838),(-243,-1852)]   # log crossings
LOG_PILES=[(-580,-1846,8),(-602,-1860,8),(-415,-1628,6),(-212,-1858,5),(-150,-1792,5)] # x,z,side offset
WINCH_TREES=[(-575,-1590),(-620,-1786),(-118,-1756)]
FALLEN=[(-275,-1866),(-152,-1812),(-142,-1688)]
# start, checkpoints, finish (LINE indices). A checkpoint stands in the middle
# of each mud hole (LINE 4, 9 and 28), and a mud run's gates are tight
# (ActivityRuns.MUD_SLACK): through the mud, not round it on the grass (Joe).
GATES=[0, 4, 9, 12, 19, 28, len(LINE)-1]


# --- making it --------------------------------------------------------------------------------

def ll(p):
    """[longitude, latitude] of game point (x, z), as the map edits keep them."""
    return [round(p[0] / M_LON + LON0, 7), round(-p[1] / M_LAT + LAT0, 7)]


def bearing(d):
    """Compass degrees of direction (dx, dz): 0 north, 90 east."""
    return round(math.degrees(math.atan2(d[0], -d[1])) % 360.0, 1)


def unit(a, b):
    dx, dz = b[0] - a[0], b[1] - a[1]
    n = math.hypot(dx, dz)
    return (dx / n, dz / n)


def along(i):
    """The trail's direction at LINE[i]."""
    if i >= len(LINE) - 1:
        return unit(LINE[-2], LINE[-1])
    return unit(LINE[i], LINE[i + 1])


def nearest_dir(p):
    best = None
    for i in range(len(LINE) - 1):
        a, b = LINE[i], LINE[i + 1]
        m = ((a[0] + b[0]) / 2, (a[1] + b[1]) / 2)
        d = math.dist(m, p)
        if best is None or d < best[0]:
            best = (d, unit(a, b))
    return best[1]


def strip(pts, half):
    """A ring round the line pts, half wide each side (mitred at the bends)."""
    left, right = [], []
    for i, p in enumerate(pts):
        d0 = unit(pts[max(i - 1, 0)], pts[max(i, 1)]) if i > 0 else unit(pts[0], pts[1])
        d1 = unit(pts[i], pts[i + 1]) if i < len(pts) - 1 else d0
        nx, nz = -(d0[1] + d1[1]), d0[0] + d1[0]
        n = math.hypot(nx, nz) or 1.0
        cos_half = max(0.5, ((d0[0] * d1[0] + d0[1] * d1[1]) + 1.0) / 2.0) ** 0.5
        s = half / cos_half
        left.append((p[0] + nx / n * s, p[1] + nz / n * s))
        right.append((p[0] - nx / n * s, p[1] - nz / n * s))
    ring = left + right[::-1]
    return [ll(q) for q in ring + [ring[0]]]


def ellipse(c, a, b, d, n=18):
    side = (-d[1], d[0])
    ring = []
    for k in range(n):
        t = 2 * math.pi * k / n
        # A little uneven, as a churned hole is.
        wob = 1.0 + 0.08 * math.sin(3 * t + c[0])
        ring.append((c[0] + (d[0] * math.cos(t) * a + side[0] * math.sin(t) * b) * wob,
                     c[1] + (d[1] * math.cos(t) * a + side[1] * math.sin(t) * b) * wob))
    return [ll(q) for q in ring + [ring[0]]]


def point(id_, p, type_, direction=None, note="", **tags):
    t = {"type": type_}
    if direction is not None:
        t["direction"] = str(direction)
    if note:
        t["note"] = note
    t.update({k: str(v) for k, v in tags.items()})
    return {"id": PREFIX + id_, "kind": "point", "pos": ll(p), "tags": t}


def area(id_, ring, type_, note):
    return {"id": PREFIX + id_, "kind": "area", "tags": {"type": type_, "note": note}, "ring": ring}


def features():
    out = []
    out.append(area("trail", strip(LINE, TRAIL_W / 2), "tca:ground=trail",
                    "Plot 7 mud run: the trail, a dirt track through the hay and the woods (tools/make_mud_course.py)."))
    for i, (name, c, a, b) in enumerate(MUD):
        out.append(area("mud%d" % (i + 1), ellipse(c, a, b, nearest_dir(c)), "natural=mud",
                        "Plot 7 mud run: %s (bog to the tyres)." % name))
    out.append(area("clay", strip(LINE[CLAY[0]:CLAY[1] + 1], 3.5), "tca:ground=clay",
                    "Plot 7 mud run: the climb up the ridge's west face, wet red clay."))
    for i, (x, z) in enumerate(LOGS_ACROSS):
        out.append(point("logs%d" % (i + 1), (x, z), "prop=log_crossing", bearing(nearest_dir((x, z))),
                         "Plot 7: logs laid across the trail to drive over."))
    for i, (x, z, off) in enumerate(LOG_PILES):
        d = nearest_dir((x, z))
        side = 1 if i % 2 == 0 else -1
        p = (x - d[1] * off * side, z + d[0] * off * side)
        out.append(point("pile%d" % (i + 1), p, "prop=log_pile", bearing((-d[1], d[0])),
                         "Plot 7: a log pile beside the trail (hook the winch to it)."))
    for i, (x, z) in enumerate(FALLEN):
        out.append(point("fallen%d" % (i + 1), (x, z), "prop=fallen_tree", bearing(nearest_dir((x, z))),
                         "Plot 7: a tree down beside the trail."))
    for i, (x, z) in enumerate(WINCH_TREES):
        out.append(point("tree%d" % (i + 1), (x, z), "natural=tree", None, "Plot 7: a big tree to winch off, by a mud hole."))
    # Stakes along the way, alternating sides, clear of the gates' posts.
    gates = [LINE[g] for g in GATES]
    dist, k, n = 0.0, 0, 0
    for i in range(len(LINE) - 1):
        a, b = LINE[i], LINE[i + 1]
        seg = math.dist(a, b)
        d = unit(a, b)
        while dist <= seg:
            p = (a[0] + d[0] * dist, a[1] + d[1] * dist)
            if min(math.dist(p, g) for g in gates) > 12.0:
                side = 1 if k % 2 == 0 else -1
                q = (p[0] - d[1] * (TRAIL_W / 2 + 0.8) * side, p[1] + d[0] * (TRAIL_W / 2 + 0.8) * side)
                out.append(point("stake%d" % n, q, "prop=trail_stake", bearing(d)))
                n += 1
            k += 1
            dist += STAKE_EVERY
        dist -= seg
    # The sign at the start: to the left of the way in, facing whoever comes up the lane.
    d = along(0)
    s = (LINE[0][0] + d[1] * 7.0 - d[0] * 2.0, LINE[0][1] - d[0] * 7.0 - d[1] * 2.0)
    out.append(point("sign", s, "sign=custom", bearing((-d[0], -d[1])),
                     "Plot 7 mud run: the sign at the start (words pending Joe, docs/voice.md).",
                     text=SIGN, colour="#f2efe6", text_colour="#1f6b45", width="3.0", height="1.4"))
    return out


def gate(i, via):
    d = along(i) if i < len(LINE) - 1 else unit(LINE[i - 1], LINE[i])
    g = {"pos": ll(LINE[i]), "direction": bearing(d), "half": TRAIL_W / 2 + 0.5}
    if via:
        g["via"] = [ll(LINE[k]) for k in via]
    return g


def run():
    gs = []
    for j, i in enumerate(GATES):
        via = list(range(GATES[j - 1] + 1, i)) if j > 0 else []
        gs.append(gate(i, via))
    return {"id": RUN_ID, "name": RUN_NAME, "start": gs[0], "checkpoints": gs[1:-1], "finish": gs[-1], "pace": PACE,
            "_comment": "Made by tools/make_mud_course.py: run it again rather than editing this by hand."}


def main():
    dry = "--dry-run" in sys.argv
    feats = features()
    length = sum(math.dist(LINE[i], LINE[i + 1]) for i in range(len(LINE) - 1))
    print("Plot 7: %.0f m, %d gates, par %.0f s; %d map features" % (length, len(GATES), length / PACE, len(feats)))
    if dry:
        return
    path = os.path.join(ROOT, "data", "edits.json")
    edits = json.load(open(path, encoding="utf-8"))
    edits["new_features"] = [f for f in edits["new_features"] if not str(f.get("id", "")).startswith(PREFIX)] + feats
    open(path, "w", encoding="utf-8").write(json.dumps(edits, indent=2, ensure_ascii=False) + "\n")
    path = os.path.join(ROOT, "data", "activities.json")
    raw = open(path, encoding="utf-8").read()
    acts = json.loads(raw)
    runs = [r for r in acts.get("mud_runs", []) if r.get("id") != RUN_ID] + [run()]
    # The file keeps one challenge a line: only the "mud_runs" block is
    # written, the rest left as it is.
    block = '  "mud_runs": [\n' + ",\n".join("    " + json.dumps(r, ensure_ascii=False) for r in runs) + "\n  ]"
    start = raw.find('  "mud_runs": [')
    if start >= 0:
        end = raw.index("\n  ]", start) + len("\n  ]")
        raw = raw[:start] + block + raw[end:]
    else:
        last = raw.rstrip().rfind("]")
        raw = raw[:last + 1] + ",\n" + block + raw[last + 1:]
    assert json.loads(raw)["mud_runs"] == runs
    open(path, "w", encoding="utf-8").write(raw)
    print("wrote data/edits.json and data/activities.json")


if __name__ == "__main__":
    main()
