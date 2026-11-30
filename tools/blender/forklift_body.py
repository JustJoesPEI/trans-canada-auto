# The Hoister H50, the yard's forklift (TruckModels "forklift"): a 5,000 lb
# sit-down counterbalance truck on solid tyres, after the 1990s yard
# forklifts (a rounded cast counterweight with the gas bottle on top, an
# engine cover the seat sits on, a low cowl and dash in front of the
# operator, fenders over the drive wheels, a square-tube overhead guard),
# modelled in Blender the cars' way.
#
#   python3 -I tools/blender/forklift_body.py data/vehicles/forklift_body.json [--count]
#
# Needs Blender's Python module (BPY_PATH, or /tmp/bpyenv/lib). Only the
# body that doesn't move: TruckBuilder._forklift draws the mast, the forks
# and the carriage (which move), the seat, pedals, levers and the rear
# lamps (which light up) from code, round this. Car space: x right, y up,
# the forks toward -z, metres; wheels on the ground at y = 0, the drive
# axle at z -0.55 (0.33 m tyres), the steer axle at z 1.0 (0.26 m).
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from shapes import * # Kit, key, lerp, stations, facing, the colours

OUT = sys.argv[1] if len(sys.argv) > 1 else '/tmp/forklift_body.json'

FA, FR = -0.55, 0.33 # the drive axle, its tyres' radius
RA, RR = 1.0, 0.26 # the steer axle
CAST = (0.13, 0.13, 0.14, 1.0) # the counterweight's dark enamel
GUARD = (0.06, 0.06, 0.065, 1.0) # the overhead guard's black
FLOOR = 0.58 # the operator's floor
GUARD_Y = 2.14 # the guard's top

K = Kit()


def rounded(w, h, r, n=3):
	"""A rounded rectangle's outline about its middle (half sizes w, h,
	corner radius r), the whole way round."""
	pts = []
	for cx, cy, a0 in ((w - r, h - r, 0.0), (-(w - r), h - r, 90.0), (-(w - r), -(h - r), 180.0), (w - r, -(h - r), 270.0)):
		for i in range(n + 1):
			a = math.radians(a0 + 90.0 * i / n)
			pts.append((cx + math.cos(a) * r, cy + math.sin(a) * r, 'edge'))
	return pts


# --- the frame: a tub between the drive wheels, the side pods behind them -------------------

def tub_section(z):
	w, yb, yt = 0.36, 0.24, FLOOR - 0.02
	return [
		(0.0, yb, 'under'), (w - 0.04, yb, 'under'), (w, yb + 0.04, 'edge'), (w, yt - 0.03, 'side'),
		(w - 0.025, yt, 'edge'), (w * 0.5, yt, 'top'), (0.0, yt, 'top'),
	]


K.loft('tub', stations(-0.8, 0.7, 0.3), tub_section, lambda z, s: ('satin', BLACK) if s == 0 else ('paint', WHITE),
	{'edge'}, ('paint', WHITE), ('paint', WHITE), levels=1, angle=6.0)
for s in (-1.0, 1.0):
	# The side pods behind the drive wheels, from the fender to the
	# counterweight: the frame's side plates, a step let into each.
	K.sweep('pod', [(s * 0.465, 0.44, z) for z in (-0.15, 0.25, 0.7)], rounded(0.105, 0.2, 0.035), 'paint', WHITE, levels=1, angle=6.0)
	K.tread((s * 0.5, 0.35, -0.06), 0.12, 0.22)
	# The fender over the drive wheel: a thick rounded strip on an arc,
	# from the frame in front of the tyre round to the pod behind it.
	arc = []
	ups = []
	for i in range(15):
		a = math.radians(12.0 + 156.0 * i / 14.0)
		r = FR + 0.08
		arc.append((s * 0.46, FR + 0.03 + math.sin(a) * r, FA - math.cos(a) * r))
		ups.append((0.0, math.sin(a), -math.cos(a)))
	K.sweep('fender', arc, rounded(0.13, 0.025, 0.012, 2), 'paint', WHITE, levels=1, angle=4.0, up=lambda i, ups=ups: ups[i])
	# Its black liner underneath.
	liner = [(p[0], p[1] - 0.03 * u[1], p[2] - 0.03 * u[2]) for p, u in zip(arc, ups)]
	K.sweep('liner', liner, rounded(0.11, 0.008, 0.004, 1), 'satin', BLACK, levels=0, angle=0.0, up=lambda i, ups=ups: ups[i])

# --- the cowl and dash in front of the operator ---------------------------------------------

COWL0, COWL1 = -0.78, -0.47


def cowl_section(z):
	top = key([(COWL0, 1.04), (COWL1, 1.1)], z, True)
	w = 0.38
	return [
		(0.0, FLOOR - 0.04, 'under'), (w - 0.03, FLOOR - 0.04, 'under'), (w, FLOOR, 'edge'), (w, top - 0.12, 'side'),
		(w - 0.02, top - 0.03, 'edge'), (w - 0.08, top, 'top'), (0.0, top + 0.004, 'top'),
	]


K.loft('cowl', stations(COWL0, COWL1, 0.1), cowl_section, lambda z, s: ('paint', WHITE), {'edge'}, ('paint', WHITE), ('satin', (0.11, 0.11, 0.12, 1.0)),
	levels=2, angle=4.0)

# --- the engine cover the seat sits on ------------------------------------------------------

HOOD0, HOOD1 = -0.06, 0.74


def hood_section(z):
	w = 0.5
	yt = 0.9
	return [
		(0.0, FLOOR, 'under'), (w - 0.02, FLOOR, 'under'), (w, FLOOR + 0.03, 'edge'), (w, yt - 0.08, 'side'),
		(w - 0.03, yt - 0.01, 'edge'), (w - 0.1, yt, 'top'), (0.0, yt + 0.006, 'top'),
	]


K.loft('hood', stations(HOOD0, HOOD1, 0.2, [HOOD0 + 0.03]), hood_section, lambda z, s: ('paint', WHITE), {'edge'},
	('paint', WHITE), ('paint', WHITE), levels=2, angle=4.0)
# The vents in its front face, below the seat.
for i in range(5):
	K.block((0.0, 0.66 + i * 0.045, HOOD0 - 0.004), (0.7, 0.012, 0.006), BLACK, 'satin', bevel=0.0, near=True)

# --- the counterweight: a heavy rounded casting ---------------------------------------------

CW0, CW1 = 0.68, 1.38


def cw_section(z):
	# The back corners round off in plan, the top's back edge rolls over.
	back = smooth01((z - (CW1 - 0.22)) / 0.22)
	w = 0.58 - 0.12 * back * back
	yb = 0.3
	d = z - RA
	if abs(d) < RR + 0.06:
		yb = max(yb, RR + 0.04 + math.sqrt((RR + 0.06) ** 2 - d * d)) # over the steer wheels
	yt = 1.2 - 0.16 * back ** 1.5
	return [
		(0.0, yb, 'under'), (w - 0.06, yb, 'under'), (w - 0.01, yb + 0.03, 'low'), (w, yb + 0.12, 'side'),
		(w + 0.01, (yb + yt) * 0.5, 'side'), (w, yt - 0.12, 'side'), (w - 0.04, yt - 0.03, 'shoulder'),
		(w - 0.12, yt, 'top'), (w * 0.5, yt + 0.008, 'top'), (0.0, yt + 0.01, 'top'),
	]


cw = K.loft('counterweight', stations(CW0, CW1, 0.1, [CW0 + 0.02, CW1 - 0.05, CW1 - 0.02, RA - RR - 0.06, RA + RR + 0.06]),
	cw_section, lambda z, s: ('satin', BLACK) if s == 0 else ('lens', CAST), {'low'}, ('lens', CAST), ('lens', CAST), levels=2, angle=4.0)
# The maker's name across its back, raised in yellow; the tow pin in its
# slot; the steer wheels' wells.
bc, bn = K.hit((0.0, 0.8, CW1 + 1.0), (0, 0, -1), [cw])
K.words('HOISTER', bc + bn * 0.004, facing(bn), 0.12, (0.9, 0.66, 0.1, 1.0), 'lens', near=False)
tc, tn = K.hit((0.0, 0.55, CW1 + 1.0), (0, 0, -1), [cw])
K.block(tc + tn * 0.002, (0.18, 0.1, 0.012), BLACK, 'satin', facing(tn), 0.01)
K.cyl(tc + tn * 0.02 + Vector((0, 0.1, 0)), tc + tn * 0.02 + Vector((0, -0.12, 0)), 0.025, CHROME, 'chrome', 8)
# The brake lamps on its back, either side of the name (they light up:
# LampGlow, from the file's "lamps").
LAMPS = []
for s in (-1.0, 1.0):
	lc, ln = K.hit((s * 0.36, 0.95, CW1 + 1.0), (0, 0, -1), [cw])
	K.block(lc + ln * 0.008, (0.14, 0.09, 0.02), BLACK, 'satin', facing(ln), 0.006)
	K.block(lc + ln * 0.02, (0.12, 0.07, 0.006), RED, 'lens', facing(ln), 0.004)
	LAMPS.append(['brake', list(lc + ln * 0.024), 0.12, 0.07, list(ln)])
# The model on the engine cover's sides.
for s in (-1.0, 1.0):
	hc, hn = K.on_side(0.45, 0.78, s)
	K.words('H50', hc + hn * 0.003, facing(hn), 0.07, BLACK, 'satin')

# --- the gas bottle on its cradle on the counterweight --------------------------------------

TZ, TY, TR = 1.0, 1.42, 0.17
BOTTLE = (0.82, 0.83, 0.82, 1.0) # silver-white, whatever the truck's colour
K.cyl((-0.36, TY, TZ), (0.36, TY, TZ), TR, BOTTLE, 'lens', 16, (False, False))
for s in (-1.0, 1.0):
	K.dome((s * 0.36, TY, TZ), TR, (s, 0, 0), BOTTLE, 'lens', 16, 3, squash=0.55)
	K.cyl((s * 0.22 - 0.018, TY, TZ), (s * 0.22 + 0.018, TY, TZ), TR + 0.012, GUARD, 'satin', 16, (False, False)) # its straps
	K.block((s * 0.22, TY - TR - 0.03, TZ), (0.04, 0.09, 0.3), GUARD, 'steel', bevel=0.0)
K.cyl((0.45, TY, TZ), (0.53, TY, TZ), 0.03, (0.75, 0.6, 0.2, 1.0), 'chrome', 8) # the valve
K.cyl((0.53, TY, TZ), (0.53, TY + 0.08, TZ), 0.025, (0.75, 0.6, 0.2, 1.0), 'chrome', 8)

# --- the overhead guard: square tube, posts leaning in a little ----------------------------

TUBE = rounded(0.03, 0.03, 0.008, 1)
for s in (-1.0, 1.0):
	K.sweep('post', [(s * 0.53, 0.86, -0.55), (s * 0.52, GUARD_Y, -0.52)], TUBE, 'lens', GUARD, levels=0, angle=0.0)
	K.sweep('post', [(s * 0.53, 1.18, 0.75), (s * 0.52, GUARD_Y, 0.72)], TUBE, 'lens', GUARD, levels=0, angle=0.0)
	K.sweep('rail', [(s * 0.52, GUARD_Y, -0.56), (s * 0.52, GUARD_Y, 0.76)], rounded(0.035, 0.03, 0.008, 1), 'lens', GUARD, levels=0, angle=0.0)
for zz in (-0.52, 0.72):
	K.sweep('rail', [(-0.55, GUARD_Y, zz), (0.55, GUARD_Y, zz)], TUBE, 'lens', GUARD, levels=0, angle=0.0, up=lambda i: (0, 1, 0))
for i in range(8):
	K.block((-0.42 + i * 0.12, GUARD_Y + 0.01, 0.1), (0.05, 0.02, 1.24), GUARD, 'lens', bevel=0.004)
# The work lamps on the front corners, the amber beacon at the back, the
# mirrors on the front posts.
for s in (-1.0, 1.0):
	lc = Vector((s * 0.5, GUARD_Y + 0.06, -0.57))
	K.block(lc, (0.12, 0.09, 0.06), BLACK, 'satin', bevel=0.012)
	K.block(lc + Vector((0, 0, -0.031)), (0.1, 0.07, 0.006), CLEAR, 'lens', bevel=0.004)
	K.cyl((s * 0.53, 1.85, -0.53), (s * 0.63, 1.9, -0.53), 0.008, GUARD, 'steel', 6, near=True)
	K.block((s * 0.67, 1.9, -0.53), (0.09, 0.13, 0.02), BLACK, 'satin', bevel=0.008)
	K.block((s * 0.67, 1.9, -0.519), (0.075, 0.11, 0.002), MIRROR, 'chrome', bevel=0.0)
K.cyl((0.42, GUARD_Y + 0.02, 0.66), (0.42, GUARD_Y + 0.06, 0.66), 0.065, GUARD, 'satin', 12)
K.cyl((0.42, GUARD_Y + 0.06, 0.66), (0.42, GUARD_Y + 0.15, 0.66), 0.058, AMBER, 'lens', 12, (False, False), r1=0.05)
K.dome((0.42, GUARD_Y + 0.15, 0.66), 0.05, (0, 1, 0), AMBER, 'lens', 12, 2)
# A grab handle up the left front post.
K.cyl((-0.48, 1.0, -0.5), (-0.48, 1.6, -0.49), 0.016, BLACK, 'rubber', 8)

K.export(OUT, {"lamps": LAMPS}, '--count' in sys.argv, 'forklift')
