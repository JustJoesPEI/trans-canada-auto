#!/usr/bin/env python3
"""Synthesizes the car sounds: engines, tyres, road, wind, knocks.

    pip install numpy scipy
    python3 tools/make_car_sounds.py            # writes sounds/cars/...
    python3 tools/make_car_sounds.py --wav      # also keeps .wav copies (for listening; not committed)

Nothing here is a recording, but it isn't a beep generator either: the engine
is modelled the way a real one makes its noise, so it comes out sounding
like one.

  * Each cylinder fires in turn, in the engine's real firing order, and
    each firing sends a pressure pulse down the exhaust: a sharp blowdown
    crack when the valve opens, then the push of the piston. How long the
    valve is open is a crank angle, so at low revs the pulses are long and
    thumpy and at high revs short and hard, just as in a real engine.
  * No two firings are alike. Every one is a little stronger or weaker
    than the last (more so at idle and off the throttle), and the revs
    wander slightly, which is most of what makes an engine sound alive.
  * A cross-plane V8 sends four uneven pulses down each bank's pipe; that
    unevenness is the V8 burble. The pickup's banks meet in a Y-pipe, the
    pony car's run separately to two tailpipes.
  * The pipes are acoustic tubes: the pulses bounce off the open end and
    ring at the pipe's own pitches (a delay line with losses), then go
    through the muffler's chambers and out of the tailpipe.
  * Under it all: intake roar that rises with load and revs, valvetrain
    tick, a touch of saturation, and the ground reflection and a little
    air, so the sound sits outdoors instead of in a vacuum.

The engine is rendered as looping clips at a ladder of steady revs, both on
the throttle ("on") and coasting ("off"). The game (CarAudio) plays the two
clips either side of the engine's revs, pitches them to match exactly and
blends between them, which is how racing games handle real recordings too.

Everything else is one-shots or loops built the same way: tyre squeal from
wandering stick-slip tones, road roar and wind from shaped noise, knocks and
bumps from a body's ringing modes struck with a crunch.

Output is Ogg Vorbis (small enough for the web build). Clips are seeded, so
rebuilding gives the same files.
"""

import argparse
import os
import shutil
import subprocess
import sys

import numpy as np
from scipy import signal

FS = 44100
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
OUT = os.path.join(ROOT, "sounds", "cars")

# --------------------------------------------------------------------------------------------
# The engines
# --------------------------------------------------------------------------------------------


def v8_cross_plane(order, bank_of):
    """Firing angles (crank degrees in the 720 cycle) and bank for each firing."""
    return [(i * 90.0, bank_of[c]) for i, c in enumerate(order)]


ENGINES = {
    # Fjord Pony GT: the 1985 Mustang GT's 5.0 HO, a cross-plane V8 with the
    # 351's firing order (1-3-7-2-6-5-4-8), cylinders 1-4 on the right
    # bank, a four-barrel carb, shorty headers, an H-pipe joining the banks
    # and two light mufflers. Each bank's firings come unevenly (90, 180,
    # 270 degrees apart), which is the burble; the H-pipe rounds it off
    # into a roar up top. Built cycle by cycle (render_cycles).
    "pony_gt": {
        "firings": v8_cross_plane([1, 3, 7, 2, 6, 5, 4, 8],
                                  {1: 0, 2: 0, 3: 0, 4: 0, 5: 1, 6: 1, 7: 1, 8: 1}),
        "banks": [
            {"header": 0.55, "pipe": 2.9, "tail_delay": 0.0},
            {"header": 0.63, "pipe": 2.95, "tail_delay": 0.001, "gain": 0.75, "muffler_scale": 1.08},
        ],
        "merge": False,
        "reflect": -0.3, "pipe_damp": 0.5,
        "muffler": [(80.0, 1.6, 5.0), (210.0, 2.0, 2.5), (650.0, 1.5, -2.0)],
        "lowpass": 3000.0, "bark": 0.55, "flow": 0.6,
        "spread": 0.07, "idle_spread": 0.22, "lope": 0.035,
        "intake_hz": 260.0, "intake": 0.35, "mech": 0.05,
        "drive": 2.2, "loudness": 0.7,
        "pop": 1.0,
        "cycles": {"seed": 23, "rungs": 13, "cyl_amp": 0.08, "cyl_deg": 0.8,
                   "var_on": 0.05, "var_off": 0.16, "lope": 0.1, "stumble": 0.1,
                   "off_blow": 0.22, "off_dull": 0.5, "rasp_hz": 4500.0, "intake_q": 1.6,
                   "throttle_hiss": 0.15, "block_hz": 1600.0, "block": 0.18,
                   "belt": 2.5, "belt_level": 0.012, "crossover": 0.2, "runner": 0.3,
                   # The starter: the 1967 Corvette's (Bryan Gold, Sonniss
                   # #GameAudioGDC 2024), cranking until it catches.
                   "crank": {"file": "pony_gt_crank.ogg", "db": -6.0, "flare": 0.6}},
    },
    # Hanaka Civique: the 1992 Civic DX's 1.5 SOHC sixteen-valve four,
    # firing every half turn, a cast manifold into one small pipe, a
    # resonator and a stock muffler. Busy and a bit buzzy, the valves
    # ticking at idle; up top the airbox honks and the pipe rasps.
    "civique": {
        "firings": [(0.0, 0), (180.0, 0), (360.0, 0), (540.0, 0)],
        "banks": [{"header": 0.55, "pipe": 3.1, "tail_delay": 0.0}],
        "merge": False,
        "reflect": -0.28, "pipe_damp": 0.55,
        "muffler": [(110.0, 1.4, 1.5), (420.0, 2.0, 2.5), (1250.0, 2.0, 3.0)],
        "lowpass": 2800.0, "bark": 0.45, "flow": 0.55,
        "spread": 0.05, "idle_spread": 0.1, "lope": 0.008,
        "intake_hz": 520.0, "intake": 0.5, "mech": 0.12,
        "drive": 1.7, "loudness": 0.78,
        "pop": 0.0,
        "cycles": {"seed": 11, "rungs": 13, "cyl_amp": 0.04, "cyl_deg": 0.5,
                   "var_on": 0.03, "var_off": 0.1, "lope": 0.03, "stumble": 0.03,
                   "off_blow": 0.18, "off_dull": 0.6, "rasp_hz": 5000.0, "intake_q": 2.0,
                   "throttle_hiss": 0.25, "block_hz": 2200.0, "block": 0.25,
                   "belt": 2.5, "belt_level": 0.02, "runner": 0.4},
    },
    # Halfton pickup: a big lazy small-block V8 (GM-style order 1-8-4-3-6-5-7-2,
    # odd cylinders left), banks joined in a Y-pipe with unequal headers,
    # into one heavy muffler. Deep and soft, still a little lumpy.
    "halfton": {
        "firings": v8_cross_plane([1, 8, 4, 3, 6, 5, 7, 2],
                                  {1: 0, 3: 0, 5: 0, 7: 0, 2: 1, 4: 1, 6: 1, 8: 1}),
        "banks": [
            {"header": 0.7, "pipe": 3.6, "tail_delay": 0.0},
            {"header": 1.35, "pipe": 3.6, "tail_delay": 0.0},
        ],
        "merge": True,
        "reflect": -0.3, "pipe_damp": 0.6,
        "muffler": [(70.0, 1.3, 5.0), (160.0, 1.8, 3.0), (500.0, 1.5, -4.0)],
        "lowpass": 1600.0, "bark": 0.35, "flow": 0.35,
        "spread": 0.06, "idle_spread": 0.14, "lope": 0.015,
        "intake_hz": 420.0, "intake": 0.2, "mech": 0.06,
        "drive": 1.8, "loudness": 0.85,
        "idle": 700.0, "redline": 5800.0,
        "rpms": [700, 950, 1300, 1750, 2300, 3000, 3900, 5000, 6000],
        "pop": 0.25,
    },
    # Dodgy Jaunt: a 3.6 litre 60-degree V6, firing 1-2-3-4-5-6 every 120
    # degrees, both banks into one pipe and a big quiet muffler. Smooth and
    # a bit buzzy, with a touch of growl when it's worked.
    "jaunt": {
        "firings": [(i * 120.0, i % 2) for i in range(6)],
        "banks": [
            {"header": 0.75, "pipe": 3.4, "tail_delay": 0.0},
            {"header": 0.9, "pipe": 3.4, "tail_delay": 0.0},
        ],
        "merge": True,
        "reflect": -0.28, "pipe_damp": 0.58,
        "muffler": [(95.0, 1.4, 3.0), (300.0, 2.2, 2.0), (900.0, 1.8, 1.0)],
        "lowpass": 2000.0, "bark": 0.38, "flow": 0.38,
        "spread": 0.05, "idle_spread": 0.1, "lope": 0.008,
        "intake_hz": 700.0, "intake": 0.32, "mech": 0.08,
        "drive": 1.7, "loudness": 0.72,
        "idle": 700.0, "redline": 6400.0,
        "rpms": [700, 950, 1300, 1750, 2300, 3000, 3900, 5000, 6600],
        "pop": 0.0,
    },
    # Dodgy Rammer: a 5.7 litre Hemi V8, Chrysler order 1-8-4-3-6-5-7-2 (odd
    # cylinders left), true duals with a crossover, fairly free mufflers.
    # Deeper and louder than the Halfton, with the Hemi's lope.
    "rammer": {
        "firings": v8_cross_plane([1, 8, 4, 3, 6, 5, 7, 2],
                                  {1: 0, 3: 0, 5: 0, 7: 0, 2: 1, 4: 1, 6: 1, 8: 1}),
        "banks": [
            {"header": 0.8, "pipe": 3.9, "tail_delay": 0.0},
            {"header": 0.95, "pipe": 3.95, "tail_delay": 0.0003},
        ],
        "merge": False,
        "reflect": -0.3, "pipe_damp": 0.55,
        "muffler": [(65.0, 1.4, 5.5), (180.0, 1.9, 3.0), (550.0, 1.5, -3.0)],
        "lowpass": 2000.0, "bark": 0.45, "flow": 0.45,
        "spread": 0.065, "idle_spread": 0.16, "lope": 0.02,
        "intake_hz": 450.0, "intake": 0.22, "mech": 0.05,
        "drive": 2.0, "loudness": 0.95,
        "idle": 650.0, "redline": 5800.0,
        "rpms": [650, 900, 1250, 1700, 2250, 2950, 3850, 4900, 6000],
        "pop": 0.3,
    },
}

# --- the dealers' cars ------------------------------------------------------------------------


def ladder(idle, redline, rungs=9):
    """Clip revs from idle to a little past the redline, closer together low down."""
    r = np.geomspace(idle, redline * 1.04, rungs)
    return [int(round(x / 10.0) * 10) for x in r]


INLINE4 = [(0.0, 0), (180.0, 0), (360.0, 0), (540.0, 0)]
# A flat four fires evenly (1-3-2-4) but 1 and 3 share one bank and 2 and 4
# the other; with unequal-length headers meeting in one pipe the pulses
# arrive unevenly, and that's the boxer's burble.
BOXER4 = [(0.0, 0), (180.0, 0), (360.0, 1), (540.0, 1)]
V6_60 = [(i * 120.0, i % 2) for i in range(6)]
GM_V8 = {1: 0, 3: 0, 5: 0, 7: 0, 2: 1, 4: 1, 6: 1, 8: 1}
FORD_V8 = {1: 0, 2: 0, 3: 0, 4: 0, 5: 1, 6: 1, 7: 1, 8: 1}


def four(idle, redline, **kw):
    """A transverse inline four into one pipe, with the usual settings; kw wins."""
    cfg = {
        "firings": INLINE4,
        "banks": [{"header": 0.62, "pipe": 3.3, "tail_delay": 0.0}],
        "merge": False,
        "reflect": -0.28, "pipe_damp": 0.55,
        "muffler": [(120.0, 1.4, 2.5), (380.0, 2.5, 2.0), (1150.0, 2.0, 3.5)],
        "lowpass": 2400.0, "bark": 0.42, "flow": 0.4,
        "spread": 0.05, "idle_spread": 0.1, "lope": 0.008,
        "intake_hz": 950.0, "intake": 0.42, "mech": 0.13,
        "drive": 1.6, "loudness": 0.62,
        "idle": idle, "redline": redline, "rpms": ladder(idle, redline), "pop": 0.0,
    }
    cfg.update(kw)
    return cfg


def vee(firings, idle, redline, **kw):
    """A V engine, both banks into one pipe unless kw says otherwise."""
    cfg = {
        "firings": firings,
        "banks": [
            {"header": 0.75, "pipe": 3.4, "tail_delay": 0.0},
            {"header": 0.9, "pipe": 3.4, "tail_delay": 0.0},
        ],
        "merge": True,
        "reflect": -0.28, "pipe_damp": 0.58,
        "muffler": [(95.0, 1.4, 3.0), (300.0, 2.2, 2.0), (900.0, 1.8, 1.0)],
        "lowpass": 2000.0, "bark": 0.38, "flow": 0.38,
        "spread": 0.05, "idle_spread": 0.1, "lope": 0.008,
        "intake_hz": 700.0, "intake": 0.32, "mech": 0.08,
        "drive": 1.7, "loudness": 0.72,
        "idle": idle, "redline": redline, "rpms": ladder(idle, redline), "pop": 0.0,
    }
    cfg.update(kw)
    return cfg


ENGINES.update({
    # Hanaka Interlude: a 2.0 DOHC sixteen-valve four that loves to rev; a
    # free 4-2-1 header and a small muffler, so it rasps and howls on top.
    "interlude": four(850.0, 7200.0, lowpass=3000.0, bark=0.5, flow=0.5, intake_hz=1100.0, intake=0.55,
                      mech=0.15, drive=1.9, loudness=0.7,
                      muffler=[(140.0, 1.4, 2.0), (450.0, 2.2, 3.0), (1400.0, 2.0, 4.0)]),
    # Hanaka CR-Eh: a 1.5 turbo four behind a big muffler and the turbo
    # itself, which eats the pulses: hushed, with a faint whistle when pushed.
    "cr_eh": four(750.0, 6200.0, lowpass=1700.0, bark=0.3, flow=0.3, intake=0.3, mech=0.1, loudness=0.5,
                  muffler=[(110.0, 1.3, 2.0), (330.0, 2.2, 1.0), (1000.0, 2.0, -2.0)],
                  whine=[("turbo", 38.0, 0.06)]),
    # Toyola Haulux: the 2.4 22R, a long-stroke chain-driven four. Low-revving,
    # gruff and a little uneven at idle, through a rusty truck muffler.
    "haulux": four(750.0, 5200.0, lowpass=1800.0, bark=0.45, flow=0.45, spread=0.07, idle_spread=0.18,
                   lope=0.02, intake_hz=650.0, intake=0.35, mech=0.1, drive=1.8, loudness=0.66,
                   banks=[{"header": 0.85, "pipe": 3.0, "tail_delay": 0.0}],
                   muffler=[(90.0, 1.3, 4.0), (260.0, 2.0, 2.5), (800.0, 1.6, 0.0)]),
    # Toyola Pious: a 1.5 Atkinson-cycle four that runs only when it must,
    # soft and buzzy, muffled to almost nothing (the electric push is silent).
    "pious": four(1000.0, 5200.0, lowpass=1500.0, bark=0.25, flow=0.28, intake=0.25, mech=0.12,
                  drive=1.3, loudness=0.42, intake_hz=1000.0,
                  muffler=[(130.0, 1.3, 1.0), (400.0, 2.2, 0.0), (1200.0, 2.0, -3.0)]),
    # Toyola Corollary: a smooth, quiet 1.8 four. Nothing to report.
    "corollary": four(750.0, 6400.0, lowpass=2000.0, bark=0.35, flow=0.35, intake=0.35, loudness=0.52,
                      muffler=[(120.0, 1.4, 1.5), (380.0, 2.5, 1.0), (1150.0, 2.0, 1.0)]),
    # Dodgy Grand Caravel: the 3.8 pushrod V6, 60 degrees, one pipe, a huge
    # muffler: a low, slightly coarse drone.
    "grand_caravel": vee(V6_60, 700.0, 5800.0, lowpass=1500.0, bark=0.3, flow=0.32, intake_hz=520.0,
                         intake=0.25, mech=0.06, spread=0.06, idle_spread=0.12, loudness=0.62,
                         muffler=[(80.0, 1.3, 3.0), (240.0, 2.0, 2.0), (700.0, 1.6, -2.0)]),
    # Dodgy Charlatan SRT: a supercharged 6.2 Hemi V8, Chrysler order, true
    # duals with free mufflers, and the blower's whine over everything.
    "charlatan": {
        "firings": v8_cross_plane([1, 8, 4, 3, 6, 5, 7, 2], GM_V8),
        "banks": [
            {"header": 0.8, "pipe": 3.9, "tail_delay": 0.0},
            {"header": 0.95, "pipe": 3.95, "tail_delay": 0.0003},
        ],
        "merge": False,
        "reflect": -0.3, "pipe_damp": 0.5,
        "muffler": [(60.0, 1.4, 6.0), (170.0, 1.9, 3.5), (520.0, 1.5, -2.0)],
        "lowpass": 2600.0, "bark": 0.55, "flow": 0.55,
        "spread": 0.07, "idle_spread": 0.2, "lope": 0.03,
        "intake_hz": 480.0, "intake": 0.25, "mech": 0.05,
        "drive": 2.3, "loudness": 1.0,
        "idle": 750.0, "redline": 6200.0, "rpms": ladder(750.0, 6200.0),
        "pop": 1.0,
        "whine": [("blower", 24.0, 0.12)],
    },
    # Fjord Crown Vista: the 4.6 two-valve modular V8, Ford order, a single
    # muffled pipe: a soft, smooth burble, like every taxi you've ever been in.
    "crown_vista": vee(v8_cross_plane([1, 3, 7, 2, 6, 5, 4, 8], FORD_V8), 650.0, 5600.0,
                       banks=[{"header": 0.7, "pipe": 3.8, "tail_delay": 0.0},
                              {"header": 1.25, "pipe": 3.8, "tail_delay": 0.0}],
                       reflect=-0.3, pipe_damp=0.6, lowpass=1500.0, bark=0.32, flow=0.33,
                       spread=0.055, idle_spread=0.12, lope=0.012, intake_hz=430.0, intake=0.2,
                       mech=0.05, drive=1.7, loudness=0.8,
                       muffler=[(70.0, 1.3, 5.0), (170.0, 1.8, 3.0), (480.0, 1.5, -4.0)]),
    # Fjord Bucko: a 2.7 twin-turbo V6; the turbos smother the exhaust into a
    # flat, gruff hum, with their whistle and a gust of air on boost.
    "bucko": vee(V6_60, 700.0, 5800.0, lowpass=1700.0, bark=0.35, flow=0.4, intake=0.3, mech=0.07,
                 drive=1.9, loudness=0.74, spread=0.055,
                 muffler=[(85.0, 1.4, 3.5), (260.0, 2.0, 2.0), (800.0, 1.6, -1.0)],
                 whine=[("turbo", 34.0, 0.08), ("turbo", 41.0, 0.05)]),
    # Chevalet Cavalcade: the 2.2 pushrod four, coarse and buzzy, through a
    # cheap muffler that's started to blow.
    "cavalcade": four(800.0, 5800.0, lowpass=2200.0, bark=0.45, flow=0.48, spread=0.065, idle_spread=0.14,
                      intake_hz=780.0, intake=0.35, mech=0.16, drive=1.9, loudness=0.64,
                      muffler=[(110.0, 1.3, 3.0), (340.0, 2.0, 3.0), (1000.0, 1.8, 2.0)]),
    # Chevalet Camarillo IROQ: a 5.7 tuned-port small block, GM order, dual
    # pipes with a crossover: deep, lumpy and loud when you open it up.
    "camarillo": {
        "firings": v8_cross_plane([1, 8, 4, 3, 6, 5, 7, 2], GM_V8),
        "banks": [
            {"header": 0.75, "pipe": 3.1, "tail_delay": 0.0},
            {"header": 0.9, "pipe": 3.15, "tail_delay": 0.00035},
        ],
        "merge": False,
        "reflect": -0.3, "pipe_damp": 0.52,
        "muffler": [(75.0, 1.5, 5.0), (200.0, 2.0, 2.5), (620.0, 1.5, -3.0)],
        "lowpass": 2500.0, "bark": 0.5, "flow": 0.5,
        "spread": 0.07, "idle_spread": 0.2, "lope": 0.03,
        "intake_hz": 480.0, "intake": 0.22, "mech": 0.05,
        "drive": 2.1, "loudness": 0.95,
        "idle": 750.0, "redline": 5600.0, "rpms": ladder(750.0, 5600.0),
        "pop": 0.6,
    },
    # General Motives Yukoner: a 5.3 LS V8 (order 1-8-7-2-6-5-4-3) under a
    # big SUV's mufflers: a deep, polite rumble.
    "yukoner": vee(v8_cross_plane([1, 8, 7, 2, 6, 5, 4, 3], GM_V8), 650.0, 5800.0,
                   banks=[{"header": 0.7, "pipe": 4.2, "tail_delay": 0.0},
                          {"header": 1.3, "pipe": 4.2, "tail_delay": 0.0}],
                   reflect=-0.3, pipe_damp=0.6, lowpass=1500.0, bark=0.33, flow=0.34,
                   spread=0.055, idle_spread=0.12, lope=0.01, intake_hz=430.0, intake=0.22,
                   mech=0.05, drive=1.8, loudness=0.84,
                   muffler=[(62.0, 1.3, 5.5), (150.0, 1.8, 3.0), (460.0, 1.5, -4.5)]),
    # General Motives Roadmeister Estate: a Corvette's LT1, choked by a
    # wagon's long single pipe: low and mellow, a muscle car with manners.
    "roadmeister": vee(v8_cross_plane([1, 8, 4, 3, 6, 5, 7, 2], GM_V8), 650.0, 5500.0,
                       banks=[{"header": 0.75, "pipe": 4.4, "tail_delay": 0.0},
                              {"header": 1.2, "pipe": 4.4, "tail_delay": 0.0}],
                       reflect=-0.3, pipe_damp=0.6, lowpass=1650.0, bark=0.36, flow=0.36,
                       spread=0.06, idle_spread=0.14, lope=0.016, intake_hz=440.0, intake=0.2,
                       mech=0.05, drive=1.8, loudness=0.84,
                       muffler=[(68.0, 1.3, 5.0), (165.0, 1.8, 3.0), (500.0, 1.5, -3.5)]),
    # Nissun Sylph 240: the 2.4 KA24 truck-derived four, torquey and a bit
    # agricultural, through the cat-back every one of them has.
    "sylph": four(800.0, 6500.0, lowpass=2600.0, bark=0.55, flow=0.52, intake_hz=820.0, intake=0.45,
                  mech=0.12, drive=2.0, loudness=0.72, spread=0.06, idle_spread=0.13, pop=0.4,
                  banks=[{"header": 0.7, "pipe": 2.9, "tail_delay": 0.0}],
                  muffler=[(100.0, 1.5, 4.0), (300.0, 2.0, 3.0), (950.0, 1.8, 1.5)]),
    # Nissun Rouge: a 2.5 four behind a CVT: a steady, hushed drone.
    "rouge": four(700.0, 6400.0, lowpass=1800.0, bark=0.3, flow=0.32, intake=0.32, mech=0.11, loudness=0.5,
                  muffler=[(110.0, 1.3, 2.0), (340.0, 2.2, 1.0), (1000.0, 2.0, -2.0)]),
    # Hyunsung Filly: a 1.4 carburetted Mitsubishi four with a tiny pipe and
    # a tinny muffler: thin, busy and a little wheezy.
    "filly": four(850.0, 5800.0, lowpass=2800.0, bark=0.5, flow=0.5, spread=0.07, idle_spread=0.18,
                  lope=0.015, intake_hz=1200.0, intake=0.45, mech=0.18, drive=1.7, loudness=0.55,
                  banks=[{"header": 0.5, "pipe": 2.4, "tail_delay": 0.0}],
                  muffler=[(160.0, 1.4, 2.0), (520.0, 2.4, 4.0), (1500.0, 2.0, 4.0)]),
    # Hyunsung Ironiq 5: two electric motors (four pole pairs) through a
    # single reduction gear.
    "ironiq": {
        "electric": True, "pole_pairs": 4, "gear_teeth": 19,
        "idle": 300.0, "redline": 15500.0, "loudness": 0.45,
        "rpms": [300, 600, 1200, 2200, 3800, 6000, 8800, 12000, 16000],
        "firings": INLINE4, "pop": 0.0,
    },
    # Kayo Sole: a plain 2.0 four, a little boomy in that tall box.
    "sole": four(750.0, 6500.0, lowpass=1900.0, bark=0.35, flow=0.35, intake=0.36, loudness=0.54,
                 muffler=[(100.0, 1.6, 3.5), (350.0, 2.2, 1.0), (1100.0, 2.0, 0.0)]),
    # Kayo Gadfly GT: a 3.3 twin-turbo V6 with an active exhaust: smoother
    # and sharper than the Bucko's, with a hard edge and a whistle on boost.
    "gadfly": vee(V6_60, 700.0, 6500.0,
                  banks=[{"header": 0.7, "pipe": 3.2, "tail_delay": 0.0},
                         {"header": 0.8, "pipe": 3.25, "tail_delay": 0.0003}],
                  merge=False, lowpass=2600.0, bark=0.5, flow=0.5, intake=0.35, mech=0.07,
                  drive=2.1, loudness=0.82, pop=0.6,
                  muffler=[(90.0, 1.5, 4.0), (280.0, 2.0, 2.5), (850.0, 1.6, 0.5)],
                  whine=[("turbo", 36.0, 0.07), ("turbo", 44.0, 0.04)]),
    # Suburoo Imprezzo WRZ: the 2.5 turbo flat four with unequal-length
    # headers: the boxer burble, a big-bore exhaust, the turbo's whistle, and
    # crackles on the overrun.
    "imprezzo": four(850.0, 7000.0, firings=BOXER4,
                     banks=[{"header": 0.55, "pipe": 2.9, "tail_delay": 0.0},
                            {"header": 1.05, "pipe": 2.9, "tail_delay": 0.0}],
                     merge=True, lowpass=2500.0, bark=0.55, flow=0.55, spread=0.07, idle_spread=0.16,
                     lope=0.02, intake_hz=700.0, intake=0.4, mech=0.1, drive=2.1, loudness=0.82, pop=0.8,
                     muffler=[(85.0, 1.6, 5.0), (250.0, 2.0, 3.0), (800.0, 1.6, 0.0)],
                     whine=[("turbo", 40.0, 0.09)]),
    # Suburoo Hinterland: the same flat four's burble, without the turbo and
    # behind a sensible muffler.
    "hinterland": four(700.0, 6200.0, firings=BOXER4,
                       banks=[{"header": 0.6, "pipe": 3.2, "tail_delay": 0.0},
                              {"header": 1.0, "pipe": 3.2, "tail_delay": 0.0}],
                       merge=True, lowpass=1900.0, bark=0.4, flow=0.4, spread=0.06, idle_spread=0.13,
                       lope=0.012, intake_hz=650.0, intake=0.32, mech=0.09, drive=1.7, loudness=0.62,
                       muffler=[(85.0, 1.5, 4.0), (250.0, 2.0, 2.0), (800.0, 1.6, -2.0)]),
})

# --- the working vehicles ---------------------------------------------------------------------

INLINE6 = [(i * 120.0, 0) for i in range(6)]

ENGINES.update({
    # Westerly Hauler 579: a 15 litre inline-six diesel (firing 1-5-3-6-2-4
    # every 120 degrees) through a big turbo and up twin stacks. Slow, deep
    # and gravelly, the injectors clattering under the hood and the turbo
    # whistling on boost; lift off above 1,200 rpm and the engine brake
    # barks down the stacks.
    "hauler": {
        "firings": INLINE6,
        "banks": [{"header": 1.4, "pipe": 4.6, "tail_delay": 0.0}],
        "merge": False,
        "reflect": -0.32, "pipe_damp": 0.62,
        "muffler": [(48.0, 1.2, 5.0), (120.0, 1.6, 3.5), (420.0, 1.4, 1.5)],
        "lowpass": 850.0, "bark": 0.3, "flow": 0.45,
        "spread": 0.06, "idle_spread": 0.13, "lope": 0.012,
        "intake_hz": 380.0, "intake": 0.3, "mech": 0.04, "clatter": 0.14,
        "drive": 2.8, "loudness": 1.0,
        "idle": 650.0, "redline": 2100.0, "rpms": ladder(650.0, 2100.0),
        "pop": 0.0, "jake": (1050.0, 1450.0),
        "whine": [("turbo", 46.0, 0.05)],
    },
    # Fjord F-550 Rollback: a 6.7 litre V8 turbo diesel, Ford order
    # 1-3-7-2-6-5-4-8, both banks into the turbo and one pipe. Gruffer and
    # busier than the big six, with the same clatter at idle.
    "rollback": vee(v8_cross_plane([1, 3, 7, 2, 6, 5, 4, 8], FORD_V8), 700.0, 3200.0,
                    banks=[{"header": 0.6, "pipe": 3.8, "tail_delay": 0.0},
                           {"header": 0.75, "pipe": 3.8, "tail_delay": 0.0}],
                    reflect=-0.3, pipe_damp=0.6, lowpass=1000.0, bark=0.32, flow=0.45,
                    spread=0.06, idle_spread=0.12, lope=0.01, intake_hz=420.0, intake=0.28,
                    mech=0.04, clatter=0.13, drive=2.6, loudness=0.9,
                    muffler=[(60.0, 1.3, 4.5), (150.0, 1.7, 3.0), (480.0, 1.5, 0.0)],
                    whine=[("turbo", 40.0, 0.06)]),
    # Hoister H50 Forklift: a 2.4 litre four on propane, governed low, with
    # a short pipe and a little can of a muffler under the counterweight:
    # a busy, flat, industrial drone.
    "forklift": four(800.0, 2800.0, lowpass=1900.0, bark=0.45, flow=0.42, spread=0.06, idle_spread=0.12,
                     lope=0.01, intake_hz=600.0, intake=0.3, mech=0.16, drive=1.7, loudness=0.6,
                     banks=[{"header": 0.4, "pipe": 1.1, "tail_delay": 0.0}],
                     muffler=[(130.0, 1.4, 3.0), (420.0, 2.0, 3.5), (1100.0, 1.8, 2.0)]),
})

C_HOT = 520.0  # speed of sound in hot exhaust gas, m/s


def car_spec(car):
    """idle and redline from CarModels (read from the GDScript, so they can't drift apart)."""
    import re
    src = (open(os.path.join(ROOT, "scripts", "vehicles", "car_models.gd")).read()
           + open(os.path.join(ROOT, "scripts", "vehicles", "truck_models.gd")).read())
    i = src.index('\n\t"%s": {' % car)
    m = re.search(r'"idle_rpm":\s*([\d.]+),\s*"redline_rpm":\s*([\d.]+)', src[i:])
    return float(m.group(1)), float(m.group(2))

# --------------------------------------------------------------------------------------------
# Filters
# --------------------------------------------------------------------------------------------


def biquad(kind, f0, q=0.707, gain_db=0.0):
    """RBJ cookbook biquad as (b, a)."""
    w = 2 * np.pi * f0 / FS
    cw, sw = np.cos(w), np.sin(w)
    alpha = sw / (2 * q)
    A = 10 ** (gain_db / 40)
    if kind == "lp":
        b = [(1 - cw) / 2, 1 - cw, (1 - cw) / 2]
        a = [1 + alpha, -2 * cw, 1 - alpha]
    elif kind == "hp":
        b = [(1 + cw) / 2, -(1 + cw), (1 + cw) / 2]
        a = [1 + alpha, -2 * cw, 1 - alpha]
    elif kind == "bp":
        b = [alpha, 0, -alpha]
        a = [1 + alpha, -2 * cw, 1 - alpha]
    elif kind == "peak":
        b = [1 + alpha * A, -2 * cw, 1 - alpha * A]
        a = [1 + alpha / A, -2 * cw, 1 - alpha / A]
    else:
        raise ValueError(kind)
    b, a = np.array(b), np.array(a)
    return b / a[0], a / a[0]


def filt(x, kind, f0, q=0.707, gain_db=0.0):
    b, a = biquad(kind, f0, q, gain_db)
    return signal.lfilter(b, a, x)


def tube(x, length, reflect, damp):
    """An open-ended pipe: the pulse runs to the end and back, partly reflected
    (inverted, at an open end), losing its top end each trip."""
    d = max(2, int(round(2 * length / C_HOT * FS)))
    p = damp  # one-pole lowpass in the loop
    b = np.array([1.0, -p])
    a = np.zeros(d + 1)
    a[0], a[1] = 1.0, -p
    a[d] -= reflect * (1 - p)
    return signal.lfilter(b, a, x)


def frac_delay(x, seconds):
    if seconds <= 0:
        return x
    n = seconds * FS
    i = int(n)
    f = n - i
    y = np.zeros_like(x)
    y[i:] += x[: len(x) - i] * (1 - f)
    y[i + 1:] += x[: len(x) - i - 1] * f
    return y


def smooth_noise(rng, n, rate_hz, order=2):
    """Slowly wandering noise, unit-ish std."""
    w = rng.standard_normal(n)
    sos = signal.butter(order, rate_hz / (FS / 2), output="sos")
    y = signal.sosfilt(sos, w)
    return y / (np.std(y) + 1e-12)


def pink(rng, n):
    w = np.fft.rfft(rng.standard_normal(n))
    f = np.fft.rfftfreq(n, 1 / FS)
    f[0] = f[1]
    y = np.fft.irfft(w / np.sqrt(f), n)
    return y / np.std(y)


def outdoors(x, rng, wet=0.015):
    """A close mic outdoors: the ground's bounce and a trace of air.

    Kept faint on purpose. A strong, sharp copy of the sound a few
    milliseconds late (a hard reflection) carves evenly spaced notches all
    through the spectrum, which is exactly what makes a recording sound
    hollow, tinny and far away. Real ground (asphalt, grass) soaks up the
    highs, so its bounce is soft and only in the low end.
    """
    ir_len = int(0.1 * FS)
    t = np.arange(ir_len) / FS
    bounce = np.zeros(ir_len)
    g = int(0.0045 * FS)
    bounce[g] = 0.18
    bounce = filt(bounce, "lp", 350, 0.5)
    tail = rng.standard_normal(ir_len) * np.exp(-t / 0.025)
    tail[: int(0.008 * FS)] = 0
    tail = filt(tail, "lp", 2500)
    ir = bounce + tail * wet
    ir[0] += 1.0
    return signal.fftconvolve(x, ir)[: len(x)]


def saturate(x, drive):
    m = np.max(np.abs(x)) + 1e-12
    return np.tanh(drive * x / m) / np.tanh(drive) * m


def loopify(x, n, fade):
    """x has n + fade samples; fold the overhang onto the start so it loops."""
    out = x[:n].copy()
    t = np.linspace(0, np.pi / 2, fade)
    out[:fade] = x[:fade] * np.sin(t) + x[n:n + fade] * np.cos(t)
    return out


# --------------------------------------------------------------------------------------------
# Engine
# --------------------------------------------------------------------------------------------


def firing_events(cfg, rpm_curve, rng):
    """Times (s), banks and cylinder slots of every firing, following the rpm curve."""
    crank = np.cumsum(rpm_curve / 60.0 * 360.0 / FS)  # degrees
    start = rng.uniform(0, 720)
    crank = crank + start
    events = []
    cycles = int(crank[-1] // 720) + 2
    for cyc in range(int(start // 720), cycles):
        for slot, (ang, bank) in enumerate(cfg["firings"]):
            a = cyc * 720.0 + ang
            if a < crank[0] or a > crank[-1]:
                continue
            idx = np.searchsorted(crank, a)
            if idx <= 0:
                continue
            # interpolate a sub-sample time
            c0, c1 = crank[idx - 1], crank[idx]
            tf = (idx - 1 + (a - c0) / max(c1 - c0, 1e-9)) / FS
            events.append((tf, bank, slot))
    events.sort()
    return events


def add_pulse(buf, t0, rpm, blow, hump, decay_scale=1.0):
    """One exhaust pulse: the blowdown crack and the piston's push."""
    valve = 235.0 / (6.0 * max(rpm, 150.0))  # seconds the exhaust valve is open
    tau_d = np.clip(0.11 * valve, 0.0006, 0.0045) * decay_scale
    tau_r = 0.00012
    length = valve + 5 * tau_d
    i0 = int(np.floor(t0 * FS))
    n = int(length * FS) + 2
    i1 = min(len(buf), i0 + n)
    if i1 <= i0 or i0 < 0:
        return
    t = (np.arange(i0, i1) / FS) - t0
    t = np.maximum(t, 0.0)
    p = blow * (np.exp(-t / tau_d) - np.exp(-t / tau_r))
    ph = np.clip(t / valve, 0, 1)
    p += hump * np.sin(np.pi * ph) ** 2 * (1 - ph) * 1.6
    buf[i0:i1] += p


def render_engine(cfg, rpm_curve, load_curve, seed, pops=None, pulse_gain=1.0, jake=0.0):
    """The engine's sound for a given rpm and load over time (arrays, one per sample).

    jake (0 to 1) is a diesel's compression-release engine brake: off the
    throttle with it on, each firing is a sharp crack of released air.
    """
    rng = np.random.default_rng(seed)
    n = len(rpm_curve)
    redline = cfg["redline"]
    idle = cfg["idle"]
    # The revs never sit perfectly still: a slow wander, plus cam lope at idle.
    near_idle = np.clip(1.0 - (rpm_curve - idle) / (idle * 1.2), 0, 1)
    wander = smooth_noise(rng, n, 1.5) * (0.0025 + cfg["lope"] * near_idle)
    rpm_live = rpm_curve * (1 + wander)
    events = firing_events(cfg, rpm_live, rng)

    nb = len(cfg["banks"])
    pulses = [np.zeros(n) for _ in range(nb)]
    ticks = np.zeros(n)
    env = np.zeros(n)
    clatter = np.zeros(n)  # a diesel's combustion knock, one click per firing
    prev_amp = 1.0
    for tf, bank, slot in events:
        i = min(int(tf * FS), n - 1)
        rpm = rpm_live[i]
        load = load_curve[i]
        rfrac = np.clip((rpm - idle) / (redline - idle), 0, 1)
        idle_ness = np.clip(1.0 - rfrac * 3, 0, 1)
        spread = cfg["spread"] + (cfg["idle_spread"] - cfg["spread"]) * max(idle_ness, 1 - load) * 0.8
        # Cycle-to-cycle variation, a little correlated with the last firing.
        amp = 0.7 * prev_amp + 0.3 * (1 + spread * rng.standard_normal() * 1.8)
        amp = max(0.25, amp)
        prev_amp = amp
        lf = 0.3 + 0.7 * load
        blow = pulse_gain * amp * lf * (0.75 + 0.5 * rfrac)
        hump = pulse_gain * amp * (0.5 + 0.3 * load)
        if jake > 0.0:
            # The engine brake: no fuel, and at the top of each compression
            # stroke the exhaust valve is cracked open, so the squeezed air
            # bangs out down the pipe. A hard, sharp crack and no push.
            blow = blow * (1.0 - jake) + pulse_gain * amp * jake * 2.4
            hump *= 1.0 - 0.85 * jake
        # Combustion never lights at exactly the same crank angle, and never
        # burns at exactly the same speed: about a degree either way.
        jitter = rng.normal(0, 0.9) / (6.0 * max(rpm, 150.0))
        add_pulse(pulses[bank], tf + jitter, rpm, blow, hump,
                  decay_scale=rng.uniform(0.8, 1.2) * (1.0 - 0.55 * jake))
        # valvetrain tick, a bit after the firing
        tk = tf + 0.25 * 60.0 / max(rpm, 150) * 0.5
        j = int(tk * FS)
        if 0 <= j < n:
            ticks[j] += rng.uniform(0.6, 1.0)
        if 0 <= i < n:
            env[i] += amp * (0.3 + load)
            clatter[i] += amp * (0.55 + 0.45 * load) * rng.uniform(0.75, 1.25)

    if pops:
        for tf, strength in pops:
            i = min(int(tf * FS), n - 1)
            bank = rng.integers(nb)
            add_pulse(pulses[bank], tf, rpm_live[i], strength * 2.2, strength * 0.2, decay_scale=0.35)

    # Each bank down its pipe. The gas rushing out with each pulse is
    # turbulent: a hiss and rasp riding on the pulses, which is most of what
    # you hear above a few hundred hertz in a real exhaust.
    outs = []
    for b, bank in enumerate(cfg["banks"]):
        x = pulses[b]
        flow = np.maximum(x, 0.0)
        flow = signal.lfilter([0.15], [1, -0.85], flow)
        turb = filt(filt(pink(rng, n), "hp", 300, 0.6), "lp", 2800, 0.6)
        x = x + turb * flow * cfg["flow"] * 1.0
        x = tube(x, bank["header"], -0.12, 0.35)
        if not cfg["merge"]:
            x = tube(x, bank["pipe"], cfg["reflect"], cfg["pipe_damp"])
        outs.append(frac_delay(x, bank["tail_delay"]))
    if cfg["merge"]:
        y = tube(sum(outs), cfg["banks"][0]["pipe"], cfg["reflect"], cfg["pipe_damp"])
    else:
        y = sum(outs)

    # The muffler's chambers, then out of the tailpipe.
    for f0, q, g in cfg["muffler"]:
        y = filt(y, "peak", f0, q, g)
    y = filt(y, "lp", cfg["lowpass"], 0.6)
    y = filt(y, "lp", cfg["lowpass"] * 1.8, 0.5)
    # Out of the tailpipe the low end radiates weakly (a small pipe end is a
    # poor woofer), which is what gives an exhaust its bark.
    b1, a1 = signal.butter(1, 250.0 / (FS / 2), "high")
    rad = signal.lfilter(b1, a1, y) * 1.6
    y = (1 - cfg["bark"]) * y + cfg["bark"] * rad
    y = filt(y, "hp", 28.0, 0.7)

    # Intake roar, breathing with the firings, louder with load and revs.
    rfrac_all = np.clip((rpm_curve - idle) / (redline - idle), 0, 1)
    env_s = signal.lfilter([0.02], [1, -0.98], env)
    env_s /= (np.max(env_s) + 1e-9)
    noise = rng.standard_normal(n)
    ih = cfg["intake_hz"] * (0.75 + 0.6 * rfrac_all.mean())
    intake = filt(noise, "bp", ih, 1.2) + 0.5 * filt(noise, "bp", ih * 2.3, 2.0)
    intake *= (0.3 + env_s) * (0.15 + 0.85 * load_curve) * (0.25 + rfrac_all ** 1.3)
    y_rms = np.sqrt(np.mean(y ** 2)) + 1e-9

    # Valvetrain and injector tick.
    tk = signal.lfilter([1.0], [1, -0.93], ticks)
    mech = filt(rng.standard_normal(n) * tk, "hp", 2800, 0.7)
    mech += filt(rng.standard_normal(n) * signal.lfilter([1.0], [1, -0.995], ticks) * 0.08, "bp", 1700, 1.5)

    y = y + intake * cfg["intake"] * y_rms * 2.0 + mech * cfg["mech"] * y_rms * 3.0
    if cfg.get("clatter", 0.0) > 0.0:
        # Diesel clatter: the fuel lights all at once as it's injected, and
        # the pressure spike rings the block. A hard click at every firing,
        # through the iron (a few kilohertz), heard through the hood.
        k = signal.lfilter([1.0], [1, -0.9], clatter * (1.0 - jake))
        ring = filt(rng.standard_normal(n) * k, "bp", 2300.0, 1.4) + 0.6 * filt(rng.standard_normal(n) * k, "bp", 3600.0, 2.0)
        ring += 0.5 * filt(signal.lfilter([1.0], [1, -0.97], clatter * (1.0 - jake)), "bp", 900.0, 2.5)
        y = y + ring / (np.sqrt(np.mean(ring ** 2)) + 1e-9) * y_rms * cfg["clatter"]
    y = saturate(y, cfg["drive"] * (0.6 + 0.4 * float(np.mean(load_curve))))
    y = y + forced_induction(cfg, rpm_curve, load_curve, seed) * y_rms
    # A breath of air around it.
    y += pink(rng, n) * y_rms * 0.006
    y = outdoors(y, rng)
    return y


def forced_induction(cfg, rpm_curve, load_curve, seed):
    """A blower's or turbo's whine, for an engine that has one ("whine").

    A supercharger is belt-driven, so its whine is locked to the crank and
    rises with the revs, loudest under load: the rotors' lobes passing make
    a tone at a fixed multiple of engine speed. A turbo spins up with the
    exhaust flow, so its whistle grows with load and revs together and
    wanders a little on its own. Each entry is (kind, multiple of the crank
    frequency, level).
    """
    out = np.zeros(len(rpm_curve))
    if not cfg.get("whine"):
        return out
    rng = np.random.default_rng(seed + 7919)
    n = len(rpm_curve)
    rfrac = np.clip((rpm_curve - cfg["idle"]) / (cfg["redline"] - cfg["idle"]), 0, 1)
    for kind, mult, level in cfg["whine"]:
        f = rpm_curve / 60.0 * mult
        if kind == "turbo":
            f = f * (1 + 0.01 * smooth_noise(rng, n, 2.0))
            amp = load_curve * rfrac ** 1.4
        else:
            amp = (0.25 + 0.75 * load_curve) * (0.2 + 0.8 * rfrac)
        ph = np.cumsum(f / FS) * 2 * np.pi
        tone = np.sin(ph) + 0.35 * np.sin(2 * ph + 0.7) + 0.15 * np.sin(3 * ph + 1.9)
        # The air rushing through it, a band of hiss round the tone.
        hiss = filt(rng.standard_normal(n), "bp", float(np.mean(f)) * 1.3, 2.5)
        out += (tone + 0.4 * hiss) * amp * level
    return out


# --------------------------------------------------------------------------------------------
# Engines built cycle by cycle ("cycles" in an engine's settings)
# --------------------------------------------------------------------------------------------
#
# The same physical model as render_engine, with three things a player hears
# when a car drives through its revs:
#
#  * Seamless loops. Each steady clip holds a whole number of engine cycles
#    (two turns of the crank), and everything in it, every firing's
#    strength and timing and every hiss, repeats exactly after that many
#    cycles. It's rendered three times over and the middle copy kept, so
#    even the pipes' echoes wrap round: there's no join to hear at all.
#  * One engine across the whole ladder. Every clip, on the throttle and
#    off, at every rung, starts on cylinder 1's firing, and each cylinder
#    has the same small quirks in every clip (one a touch stronger, one a
#    hair late: what gives a real engine its own lumpy voice). CarAudio
#    starts a clip that comes in at the same point of the engine's turn as
#    the one already playing (engine.json "aligned"), so two clips blended
#    halfway between rungs fire together and sound like one engine, not
#    two a little out of step.
#  * On and off the throttle are different sounds, not one at two
#    volumes. Pulling: strong, sharp firings, the gas tearing out of the
#    pipe, the intake roaring. Coasting: the throttle shut, weak hollow
#    pulses that stumble (a V8 burbles), the air hissing past the closed
#    throttle, and the belts and valves you can hear underneath.


def cylinder_quirks(cfg):
    """Each cylinder's own small differences, the same in every clip."""
    rng = np.random.default_rng(cfg["cycles"]["seed"])
    n = len(cfg["firings"])
    q = cfg["cycles"]
    out = {
        "amp": 1.0 + rng.normal(0, q["cyl_amp"], n),
        "deg": rng.normal(0, q["cyl_deg"], n),
        "decay": 1.0 + rng.normal(0, 0.08, n),
    }
    # Each cylinder's header pipe is its own length ("runner": the spread
    # of them, in metres), so its pulse reaches the collector a little
    # sooner or later than the next one's: a fixed time, so more of a turn
    # the faster it spins. That unevenness is most of what gives an engine
    # a voice of its own rather than one smooth note, and it changes as
    # the revs climb, the way a real engine's does.
    spread = q.get("runner", 0.0)
    out["runner"] = (rng.uniform(-0.5, 0.5, n) * spread / C_HOT) if spread > 0 else np.zeros(n)
    return out


def periodic_noise(rng, n, period, kind="white"):
    """Noise for n samples that repeats every period samples (period=None: plain)."""
    m = period or n
    if kind == "pink":
        w = np.fft.rfft(rng.standard_normal(m))
        f = np.fft.rfftfreq(m, 1 / FS)
        f[0] = f[1]
        base = np.fft.irfft(w / np.sqrt(f), m)
        base /= np.std(base)
    else:
        base = rng.standard_normal(m)
    return np.tile(base, n // m + 1)[:n] if period else base


def half_sine_pulse(buf, t0, dur, amp):
    i0 = int(np.floor(t0 * FS))
    n = int(dur * FS) + 2
    i1 = min(len(buf), i0 + n)
    if i1 <= i0 or i0 < 0:
        return
    t = np.arange(i0, i1) / FS - t0
    buf[i0:i1] += amp * np.sin(np.pi * np.clip(t / dur, 0, 1))


def cycle_pulse(buf, t0, rpm, blow, hump, decay_scale, soft):
    """One exhaust pulse, as add_pulse, with a softer front at low revs and
    off the throttle (soft 0 to 1): a thump, not a click."""
    valve = 235.0 / (6.0 * max(rpm, 150.0))
    tau_d = np.clip(0.11 * valve, 0.0006, 0.0045) * decay_scale
    tau_r = np.clip(0.018 * valve, 0.00012, 0.0008) * (1.0 + 1.5 * soft)
    tau_d = max(tau_d, tau_r * 2.5)
    length = valve + 5 * tau_d
    i0 = int(np.floor(t0 * FS))
    i1 = min(len(buf), i0 + int(length * FS) + 2)
    if i1 <= i0 or i0 < 0:
        return
    t = np.maximum(np.arange(i0, i1) / FS - t0, 0.0)
    p = blow * (np.exp(-t / tau_d) - np.exp(-t / tau_r))
    ph = np.clip(t / valve, 0, 1)
    p += hump * np.sin(np.pi * ph) ** 2 * (1 - ph) * 1.6
    buf[i0:i1] += p


def cycle_whine(cfg, rpm_curve, load_curve, rng, per_n):
    """forced_induction for an engine built cycle by cycle: the same blower
    whine and turbo whistle, made to repeat exactly round a loop. Each
    tone's multiple of the crank is a whole number, so it turns a whole
    number of times in a loop of whole cycles; a turbo's wander is a few
    slow waves that fit the loop, and the air's hiss is the loop's noise."""
    n = len(rpm_curve)
    out = np.zeros(n)
    if not cfg.get("whine"):
        return out
    rfrac = np.clip((rpm_curve - cfg["idle"]) / (cfg["redline"] - cfg["idle"]), 0, 1)
    t = np.arange(n) / FS
    span = (per_n or n) / FS
    for kind, mult, level in cfg["whine"]:
        f = rpm_curve / 60.0 * mult
        if kind == "turbo":
            wob = sum(rng.normal(0, 1) * np.sin(2 * np.pi * h * t / span + rng.uniform(0, 6.3)) for h in (1, 2, 3, 5))
            f = f * (1 + 0.006 * wob)
            amp = load_curve * rfrac ** 1.4
        else:
            amp = (0.25 + 0.75 * load_curve) * (0.2 + 0.8 * rfrac)
        ph = np.cumsum(f / FS) * 2 * np.pi
        tone = np.sin(ph) + 0.35 * np.sin(2 * ph + 0.7) + 0.15 * np.sin(3 * ph + 1.9)
        hiss = filt(periodic_noise(rng, n, per_n), "bp", float(np.mean(f)) * 1.3, 2.5)
        out += (tone + 0.4 * hiss) * amp * level
    return out


def render_cycles(cfg, rpm_curve, load_curve, seed, pops=None, pulse_gain=1.0, jake=0.0, period=None):
    """The engine's sound for given rpm and load curves (one value per sample).

    period: (cycles, samples) for a steady loop: the rpm curve is constant
    and that many cycles fill exactly that many samples; the curves are
    three loops long and the middle one is what's kept (by the caller).
    """
    q = cfg["cycles"]
    quirks = cylinder_quirks(cfg)
    rng = np.random.default_rng(seed)
    n = len(rpm_curve)
    idle, redline = cfg["idle"], cfg["redline"]
    nfire = len(cfg["firings"])
    per_n = period[1] if period else None
    cycles_in_loop = period[0] if period else 1 << 30

    # Each cycle's own variation (repeating every loop when there's a period).
    n_var = period[0] if period else int(np.sum(rpm_curve) / FS / 60.0 * 0.5) + 4
    var_amp = rng.standard_normal((n_var, nfire))
    var_deg = rng.standard_normal((n_var, nfire))
    var_burn = rng.uniform(0, 1, (n_var, nfire))
    # A slow swell over the cycles (a lumpy cam hunting at idle): smooth,
    # and round the loop.
    k = np.arange(n_var)
    swell = sum(rng.normal(0, 1) * np.cos(2 * np.pi * h * k / n_var + rng.uniform(0, 6.3)) for h in (1, 2, 3)) / 1.7

    # Crank angle, from cylinder 1's firing at the first sample.
    crank = np.concatenate([[0.0], np.cumsum(rpm_curve[:-1] / 60.0 * 360.0 / FS)])
    nb = len(cfg["banks"])
    pulses = [np.zeros(n) for _ in range(nb)]
    flow_env = [np.zeros(n) for _ in range(nb)]
    intake_p = np.zeros(n)
    ticks = np.zeros(n)
    bursts = np.zeros(n)
    clatter = np.zeros(n)  # a diesel's combustion knock, one click per firing
    total_cycles = int(crank[-1] // 720) + 1
    for cyc in range(-1, total_cycles + 1):
        ci = cyc % cycles_in_loop % n_var
        for slot, (ang, bank) in enumerate(cfg["firings"]):
            a = cyc * 720.0 + ang
            if a < 0 or a > crank[-1]:
                continue
            idx = int(np.searchsorted(crank, a))
            idx = min(max(idx, 1), n - 1)
            c0, c1 = crank[idx - 1], crank[idx]
            tf = (idx - 1 + (a - c0) / max(c1 - c0, 1e-9)) / FS
            rpm = rpm_curve[idx]
            load = load_curve[idx]
            deg_s = 1.0 / (6.0 * max(rpm, 150.0))  # seconds per crank degree
            rfrac = np.clip((rpm - idle) / (redline - idle), 0, 1)
            low = np.clip(1.0 - rfrac * 2.5, 0, 1)  # near idle
            # How much each firing varies: little when pulling hard, more
            # coasting and at idle (a lumpy cam's overlap).
            sd = q["var_on"] * load + q["var_off"] * (1 - load) + q["lope"] * low
            amp = quirks["amp"][slot] * (1 + sd * var_amp[ci, slot] + q["lope"] * low * 1.5 * swell[ci])
            # Coasting, now and then a cylinder barely lights (a stumble in
            # the burble); pulling, never.
            if load < 0.5 and var_burn[ci, slot] < q["stumble"] * (1 - 2 * load):
                amp *= 0.35
            amp = max(amp, 0.1)
            when = tf + (quirks["deg"][slot] + var_deg[ci, slot] * (0.6 + 1.2 * (1 - load))) * deg_s + quirks["runner"][slot]
            # Pulling: a hard blowdown crack and a strong push. Coasting:
            # the cylinder's nearly empty, a soft, dull pulse.
            blow = pulse_gain * amp * (q["off_blow"] + (1 - q["off_blow"]) * load) * (0.8 + 0.4 * rfrac)
            hump = pulse_gain * amp * (0.35 + 0.35 * load)
            decay = quirks["decay"][slot] * (1.0 + q["off_dull"] * (1 - load))
            if jake > 0.0:
                # The engine brake: no fuel, and at the top of each
                # compression stroke the exhaust valve is cracked open, so
                # the squeezed air bangs out down the pipe. A hard, sharp
                # crack and no push.
                blow = blow * (1.0 - jake) + pulse_gain * amp * jake * 2.4
                hump *= 1.0 - 0.85 * jake
                decay *= 1.0 - 0.55 * jake
            cycle_pulse(pulses[bank], when, rpm, blow, hump, decay, (1 - load) * 0.7 + low * 0.3)
            j = int(when * FS)
            if 0 <= j < n:
                flow_env[bank][j] += blow + 0.3 * hump
                bursts[j] += amp * load
                clatter[j] += amp * (0.55 + 0.45 * load) * (0.75 + 0.5 * var_burn[ci, slot])
            # The intake stroke a turn later: the cylinder pulls on the
            # intake, a suction pulse lasting most of half a turn.
            ti = when + 380.0 * deg_s
            half_sine_pulse(intake_p, ti, 200.0 * deg_s, -(0.25 + 0.75 * load) * amp)
            # The valves seating (two clicks a cylinder, a little apart).
            for dv in (130.0, 500.0):
                jt = int((when + dv * deg_s) * FS)
                if 0 <= jt < n:
                    ticks[jt] += 0.7 + 0.3 * var_burn[ci, slot]

    if pops:
        for tf, strength in pops:
            i = min(int(tf * FS), n - 1)
            b = int(rng.integers(nb))
            add_pulse(pulses[b], tf, rpm_curve[i], strength * 2.2, strength * 0.2, decay_scale=0.35)
            flow_env[b][i] += strength * 2.0

    rfrac_c = np.clip((rpm_curve - idle) / (redline - idle), 0, 1)
    mean_load = float(np.mean(load_curve))

    # Down the pipes. The gas tearing out with each pulse is turbulent: a
    # rasp riding on the pulses, most of what you hear above a few hundred
    # hertz when it's pulling.
    outs = []
    for b, bank in enumerate(cfg["banks"]):
        env = signal.lfilter([1.0], [1, -np.exp(-1.0 / (0.0015 * FS))], flow_env[b])
        turb = periodic_noise(rng, n, per_n, "pink")
        turb = filt(filt(turb, "hp", 350, 0.6), "lp", q["rasp_hz"], 0.6)
        x = pulses[b] + turb * env * cfg["flow"]
        x = tube(x, bank["header"], -0.12, 0.35)
        outs.append(x)
    if q.get("crossover", 0.0) > 0.0 and nb == 2:
        # An H-pipe: each bank hears a little of the other, a moment late.
        c = q["crossover"]
        a, b = outs
        outs = [a + c * frac_delay(b, 0.0007), b + c * frac_delay(a, 0.0007)]
    def muffle(x, scale=1.0):
        for f0, qq, g in cfg["muffler"]:
            x = filt(x, "peak", f0 * scale, qq, g)
        return x

    if cfg["merge"]:
        y = muffle(tube(sum(outs), cfg["banks"][0]["pipe"], cfg["reflect"], cfg["pipe_damp"]))
    else:
        # Two pipes, two mufflers, never quite alike (one a little louder,
        # its chambers a little off the other's): heard together from
        # behind, that difference is much of a V8's burble.
        y = sum(frac_delay(muffle(tube(x, bank["pipe"], cfg["reflect"], cfg["pipe_damp"]),
                                  bank.get("muffler_scale", 1.0)) * bank.get("gain", 1.0), bank["tail_delay"])
                for x, bank in zip(outs, cfg["banks"]))
    # Pulling, the muffler's passed more of the top end (more flow, more
    # rasp); coasting it's duller.
    lp = cfg["lowpass"] * (0.7 + 0.3 * mean_load)
    y = filt(y, "lp", lp, 0.6)
    y = filt(y, "lp", lp * 1.8, 0.5)
    b1, a1 = signal.butter(1, 250.0 / (FS / 2), "high")
    y = (1 - cfg["bark"]) * y + cfg["bark"] * signal.lfilter(b1, a1, y) * 1.6
    y = filt(y, "hp", 28.0, 0.7)
    y_rms = np.sqrt(np.mean(y ** 2)) + 1e-9

    # The intake: the cylinders' suction rings the airbox (its own note,
    # the "honk" a four has up high), with the roar of air through the
    # filter riding on it. All of it with the throttle open; shut, just a
    # thin hiss past the throttle plate.
    ih = cfg["intake_hz"]
    honk = filt(intake_p, "bp", ih, q["intake_q"]) + 0.5 * filt(intake_p, "bp", ih * 2.1, 3.0)
    ienv = signal.lfilter([1.0], [1, -np.exp(-1.0 / (0.004 * FS))], np.abs(np.diff(intake_p, prepend=0.0)))
    ienv /= np.max(ienv) + 1e-9
    roar = filt(periodic_noise(rng, n, per_n), "bp", ih * 1.4, 0.9) * (0.4 + ienv)
    honk /= np.sqrt(np.mean(honk ** 2)) + 1e-9
    roar /= np.sqrt(np.mean(roar ** 2)) + 1e-9
    open_ = load_curve ** 1.3 * (0.2 + 0.8 * rfrac_c ** 1.2)
    intake = (honk * 0.8 + roar * 0.6) * open_ * cfg["intake"]
    hiss = filt(filt(periodic_noise(rng, n, per_n), "bp", 2600, 1.2), "lp", 5000)
    hiss *= (1 - load_curve) * (0.1 + 0.9 * rfrac_c) * q["throttle_hiss"]

    # Combustion through the block: a short, hard burst with every firing
    # when it's pulling (the rasp you hear from the front of the car).
    bk = signal.lfilter([1.0], [1, -np.exp(-1.0 / (0.0012 * FS))], bursts)
    block = filt(periodic_noise(rng, n, per_n), "bp", q["block_hz"], 1.1) * bk
    block /= np.sqrt(np.mean(block ** 2)) + 1e-9

    # The valvetrain ticking, and the belts' whine (alternator and pumps,
    # a fixed multiple of the crank), more noticeable with the throttle shut.
    tk = signal.lfilter([1.0], [1, -0.9], ticks)
    mech = filt(periodic_noise(rng, n, per_n) * tk, "hp", 3000, 0.7)
    mech /= np.sqrt(np.mean(mech ** 2)) + 1e-9
    ph = np.cumsum(rpm_curve / 60.0 * q["belt"] / FS) * 2 * np.pi
    belt = (np.sin(ph) + 0.3 * np.sin(2 * ph + 0.5)) * (0.4 + 0.6 * rfrac_c)

    y = (y + y_rms * (intake * 1.6 + hiss + block * q["block"] * (0.3 + 0.7 * rfrac_c)
                      + mech * cfg["mech"] * (1.4 - 0.6 * load_curve) + belt * q["belt_level"]))
    if cfg.get("clatter", 0.0) > 0.0:
        # Diesel clatter: the fuel lights all at once as it's injected, and
        # the pressure spike rings the block. A hard click at every firing,
        # through the iron (a few kilohertz), heard through the hood. Not
        # with the engine brake on: no fuel.
        k = signal.lfilter([1.0], [1, -0.9], clatter * (1.0 - jake))
        ring = (filt(periodic_noise(rng, n, per_n) * k, "bp", 2300.0, 1.4)
                + 0.6 * filt(periodic_noise(rng, n, per_n) * k, "bp", 3600.0, 2.0))
        ring += 0.5 * filt(signal.lfilter([1.0], [1, -0.97], clatter * (1.0 - jake)), "bp", 900.0, 2.5)
        y = y + ring / (np.sqrt(np.mean(ring ** 2)) + 1e-9) * y_rms * cfg["clatter"]
    y = saturate(y, cfg["drive"] * (0.55 + 0.45 * mean_load))
    y = y + cycle_whine(cfg, rpm_curve, load_curve, rng, per_n) * y_rms
    y += periodic_noise(rng, n, per_n, "pink") * y_rms * 0.004
    if period:
        # the ground's bounce, wrapped round the loop like everything else
        y = outdoors(np.concatenate([y[-per_n:], y]), rng)[per_n:]
    else:
        y = outdoors(y, rng)
    return y


def cycle_loop(cfg, rpm, load, seed, seconds=8.0):
    """A seamless steady loop at rpm: a whole number of cycles, rendered
    three times over with the middle copy kept. Returns (clip, exact rpm)."""
    cycle = 120.0 / rpm
    cycles = max(4, int(round(seconds / cycle)))
    m = int(round(cycles * cycle * FS))
    exact = cycles * 120.0 * FS / m
    rpm_curve = np.full(3 * m, exact)
    load_curve = np.full(3 * m, float(load))
    y = render_cycles(cfg, rpm_curve, load_curve, seed, jake=jake_amount(cfg, exact, load), period=(cycles, m))
    return y[m:2 * m]


def blend_correlation(cfg, clips):
    """How alike neighbouring on-throttle clips are, halfway between them,
    as CarAudio plays them: pitched to the same revs and started in step to
    within the 128 samples Godot's playback runs ahead (it allows for half
    of that, so up to 64 either way). CarAudio blends by this
    (engine.json "blend_correlation"): clips that add up like one sound
    need less of each to keep the level steady through the blend."""
    rng = np.random.default_rng(5)
    out = []
    rpms = cfg["rpms"]
    n = FS // 2
    for ra, rb in zip(rpms, rpms[1:]):
        mid = np.sqrt(ra * rb)
        a, b = clips[f"on_{ra}"], clips[f"on_{rb}"]
        for _ in range(4):
            off = rng.uniform(-64, 64)
            ia = (np.arange(n) * mid / ra) % len(a)
            ib = (off + np.arange(n) * mid / rb) % len(b)
            pa = np.interp(ia, np.arange(len(a)), a)
            pb = np.interp(ib, np.arange(len(b)), b)
            out.append(np.sum(pa * pb) / np.sqrt(np.sum(pa * pa) * np.sum(pb * pb)))
    return float(np.clip(np.mean(out), 0.0, 0.9))


SOURCES = os.path.join(os.path.dirname(os.path.abspath(__file__)), "sound_sources")


def recorded_crank_start(cfg, seed):
    """Key on with a real starter motor ("crank" in the cycle settings: a
    recording of one cranking, up to the moment it catches), handing over
    to this engine catching, flaring and settling to idle. A starter's
    whirr and the crank heaving against each compression is hard to
    make up; the engine after it is ours."""
    c = cfg["cycles"]["crank"]
    raw = subprocess.run(["ffmpeg", "-loglevel", "error", "-i", os.path.join(SOURCES, c["file"]),
                          "-ac", "1", "-ar", str(FS), "-f", "f32le", "-"], check=True, capture_output=True).stdout
    crank = np.frombuffer(raw, "<f4").astype(np.float64).copy()
    total = int(1.3 * FS)
    t = np.arange(total) / FS
    idle = cfg["idle"]
    flare = idle * (1 + c.get("flare", 0.5) * np.exp(-np.maximum(t - 0.12, 0) / 0.22) * np.clip(t / 0.12, 0, 1))
    rpm = 260.0 + (flare - 260.0) * np.clip(t / 0.08, 0, 1)
    load = 0.25 * np.exp(-t / 0.25)
    eng = render_cycles(cfg, rpm, load, seed)
    eng[: int(0.01 * FS)] *= np.linspace(0, 1, int(0.01 * FS))
    settled = np.sqrt(np.mean(eng[-int(0.4 * FS):] ** 2))
    crank *= settled * 10 ** (c["db"] / 20) / (np.sqrt(np.mean(crank ** 2)) + 1e-9)
    xf = int(0.04 * FS)
    w = np.linspace(0, np.pi / 2, xf)
    return np.concatenate([crank[:-xf], crank[-xf:] * np.cos(w) + eng[:xf] * np.sin(w), eng[xf:]])


def engine_renderer(cfg):
    return render_cycles if "cycles" in cfg else render_engine


def cycle_ladder(idle, redline, rungs):
    """From just under idle (CarAudio holds the revs at 0.9 of it at least)
    to just past the redline (1.05), evenly spaced in pitch."""
    r = np.geomspace(idle * 0.9, redline * 1.06, rungs)
    return [int(round(x / 10.0) * 10) for x in r]


def render_electric(cfg, rpm_curve, load_curve, seed, per_n=None):
    """An electric drive: no firings at all. The motor's magnetic hum at
    its pole-passing frequency and harmonics, the inverter's thin whine an
    octave and a half above, the reduction gears' mesh, and tyre-and-air
    hiss rising with speed. Nearly silent at a standstill, louder and
    higher as it spins up, and much louder pulling than coasting.
    """
    rng = np.random.default_rng(seed)
    n = len(rpm_curve)
    rfrac = np.clip(rpm_curve / cfg["redline"], 0, 1)
    f_pole = rpm_curve / 60.0 * cfg["pole_pairs"]
    ph = np.cumsum(f_pole / FS) * 2 * np.pi
    hum = np.sin(ph) + 0.5 * np.sin(2 * ph + 0.4) + 0.35 * np.sin(6 * ph + 1.3) + 0.2 * np.sin(12 * ph + 2.1)
    ph_inv = np.cumsum(f_pole * 3.0 / FS) * 2 * np.pi
    inverter = np.sin(ph_inv) * (0.3 + 0.7 * load_curve)
    ph_gear = np.cumsum(rpm_curve / 60.0 * cfg["gear_teeth"] / FS) * 2 * np.pi
    gear = np.sin(ph_gear) * (0.2 + 0.8 * rfrac)
    air = pink(rng, n) if per_n is None else periodic_noise(rng, n, per_n, "pink")
    air = filt(filt(air, "hp", 400, 0.6), "lp", 5000, 0.6) * rfrac ** 1.5
    pull = 0.25 + 0.75 * load_curve
    y = (hum * 0.6 * pull + inverter * 0.35 * pull + gear * 0.3 + air * 0.5) * (0.04 + rfrac)
    y = filt(y, "lp", 7000, 0.6)
    y = outdoors(y, rng)
    return y


def engine_loop(cfg, rpm, load, seed, seconds=2.6):
    fade = int(0.3 * FS)
    pre = int(0.4 * FS)
    n = int(seconds * FS)
    total = pre + n + fade
    rpm_curve = np.full(total, float(rpm))
    load_curve = np.full(total, float(load))
    if cfg.get("electric"):
        y = render_electric(cfg, rpm_curve, load_curve, seed)[pre:]
    else:
        y = render_engine(cfg, rpm_curve, load_curve, seed, jake=jake_amount(cfg, rpm, load))[pre:]
    return loopify(y, n, fade)


def electric_loop(cfg, rpm, load, seed, seconds=8.0):
    """A seamless steady loop of an electric drive at rpm: a whole, even
    number of the motor's turns (every tone in it is a whole multiple of
    the turn, so they all come round together), with the air's hiss
    repeating, rendered three times over and the middle kept, as
    cycle_loop does. Even, so CarAudio can start a clip in step with
    another as it does an engine's (its "cycle" is two turns)."""
    turns = max(4, int(round(seconds * rpm / 60.0 / 2.0)) * 2)
    m = int(round(turns * 60.0 / rpm * FS))
    exact = turns * 60.0 * FS / m
    y = render_electric(cfg, np.full(3 * m, exact), np.full(3 * m, float(load)), seed, per_n=m)
    return y[m:2 * m]


def jake_amount(cfg, rpm, load):
    """How much engine brake a coasting clip has: none on the throttle or at
    idle, coming in over the revs a truck driver would have it working."""
    if load > 0.0 or not cfg.get("jake"):
        return 0.0
    lo, hi = cfg["jake"]
    return float(np.clip((rpm - lo) / (hi - lo), 0.0, 1.0))


def power_on(cfg, seed):
    """An electric car's key on: a soft contactor clunk and a rising chime
    from the drive as it wakes, then the faint hum it sits at."""
    rng = np.random.default_rng(seed)
    total = int(1.0 * FS)
    t = np.arange(total) / FS
    clunk = filt(rng.standard_normal(total), "lp", 300) * np.exp(-t / 0.02) * 0.6
    f = 520.0 + 260.0 * np.clip((t - 0.15) / 0.35, 0, 1)
    chime = np.sin(np.cumsum(f / FS) * 2 * np.pi) * np.clip((t - 0.15) / 0.05, 0, 1) * np.exp(-np.maximum(t - 0.5, 0) / 0.2) * 0.25
    hum = render_electric(cfg, np.full(total, cfg["rpms"][0]), np.zeros(total), seed + 1)
    return outdoors(clunk + chime, rng) + hum * np.clip((t - 0.3) / 0.3, 0, 1)


def power_off(cfg, seed):
    """Key off: the hum fades and the contactors let go."""
    rng = np.random.default_rng(seed)
    total = int(0.6 * FS)
    t = np.arange(total) / FS
    hum = render_electric(cfg, np.full(total, cfg["rpms"][0]), np.zeros(total), seed + 1) * np.clip(1 - t / 0.3, 0, 1)
    clunk = filt(rng.standard_normal(total), "lp", 300) * np.exp(-np.maximum(t - 0.3, 0) / 0.02) * (t > 0.3) * 0.4
    return hum + outdoors(clunk, rng)


def starter(cfg, seed):
    """Key on: the starter cranks, it catches, flares and settles to idle."""
    if cfg.get("electric"):
        return power_on(cfg, seed)
    rng = np.random.default_rng(seed)
    # A modern fuel-injected engine: a third of a second or so on the
    # starter, it catches, a quick blip of half again idle, and it settles.
    crank_s = 0.3 + rng.uniform(0.0, 0.12)
    total = int((crank_s + 1.2) * FS)
    t = np.arange(total) / FS
    idle = cfg["idle"]
    tc = t - crank_s
    rpm = np.where(tc < 0, 0.0,
                   idle + idle * 0.5 * np.exp(-np.maximum(tc - 0.12, 0) / 0.22) * np.clip(tc / 0.12, 0, 1))
    load = np.where(tc < 0, 0.0, 0.2 * np.exp(-np.maximum(tc, 0) / 0.25))
    rpm_eng = np.maximum(rpm, 200.0)
    eng = engine_renderer(cfg)(cfg, rpm_eng, load, seed + 1)
    gate = np.clip((tc + 0.02) / 0.04, 0, 1)
    eng *= gate

    # The starter: a geared whine with the crank heaving against compression.
    n_crank = int((crank_s + 0.1) * FS)
    cyl = len(cfg["firings"])
    crank_rpm = 230.0 * (1 + 0.05 * smooth_noise(rng, n_crank, 3))
    comp_hz = crank_rpm / 60.0 * cyl / 2
    ph = np.cumsum(comp_hz / FS)
    heave = 0.55 + 0.45 * np.cos(2 * np.pi * ph)  # slows on each compression stroke
    whine_hz = 330.0 * (0.85 + 0.25 * heave) * (0.7 + 0.3 * np.clip(np.arange(n_crank) / (0.12 * FS), 0, 1))
    wph = np.cumsum(whine_hz / FS) * 2 * np.pi
    whine = (np.sin(wph) + 0.5 * np.sin(2 * wph + 0.3) + 0.3 * np.sin(3 * wph + 1.1)) * heave
    grind = filt(rng.standard_normal(n_crank), "bp", 1400, 1.0) * heave * 0.6
    chug = filt(rng.standard_normal(n_crank), "lp", 180) * (1 - heave) * 1.8
    st = whine * 0.35 + grind + chug
    st *= np.clip(np.arange(n_crank) / (0.02 * FS), 0, 1)
    st[-int(0.1 * FS):] *= np.linspace(1, 0, int(0.1 * FS))
    st = outdoors(st, rng)
    ref = np.sqrt(np.mean(eng[int(crank_s * FS):] ** 2)) + 1e-9
    out = eng.copy()
    out[:n_crank] += st / (np.sqrt(np.mean(st ** 2)) + 1e-9) * ref * 0.45
    return out


def shutdown(cfg, seed):
    """Key off: the revs fall away and it shudders to a stop."""
    if cfg.get("electric"):
        return power_off(cfg, seed)
    total = int(0.9 * FS)
    t = np.arange(total) / FS
    rpm = cfg["idle"] * np.maximum(1 - t / 0.55, 0) ** 0.7
    rpm = np.maximum(rpm, 180.0)
    load = np.zeros(total)
    y = engine_renderer(cfg)(cfg, rpm, load, seed, pulse_gain=1.0)
    y *= np.clip(1 - (t - 0.35) / 0.35, 0, 1) ** 1.5
    return y


def pop_shot(cfg, seed):
    """Overrun pops: unburnt fuel lighting off in the hot exhaust."""
    rng = np.random.default_rng(seed)
    total = int(0.7 * FS)
    rpm = np.full(total, cfg["redline"] * rng.uniform(0.45, 0.7))
    load = np.zeros(total)
    k = rng.integers(1, 4)
    times = np.sort(rng.uniform(0.01, 0.28, k))
    pops = [(tt, rng.uniform(0.7, 1.4)) for tt in times]
    return engine_renderer(cfg)(cfg, rpm, load, seed, pops=pops, pulse_gain=0.0)


# --------------------------------------------------------------------------------------------
# Tyres, road, wind, knocks
# --------------------------------------------------------------------------------------------


def tread_block(f0, belt, grip, zeta=0.02, over=4):
    """One tread block on its spring (its own pitch, f0), dragged across the
    road at belt speed with grip pressing it down. Rubber grips harder the
    slower it slides (velocity-weakening friction), so past a certain grip
    the block sticks, is pulled along, snaps free and sticks again, hundreds
    of times a second: that stick-slip is the squeal. Under it, nothing;
    over it, a tone that pulls flatter the harder it's pressed and comes and
    goes as the grip wanders. Returns the block's speed (what radiates)."""
    dt = 1.0 / (FS * over)
    w = 2 * np.pi * f0
    x = v = 0.0
    n = len(belt)
    out = np.empty(n)
    for i in range(n):
        vb = belt[i]
        nf = grip[i] * w * vb
        eps = 0.05 * vb
        vs = 0.5 * vb
        for _ in range(over):
            vr = vb - v
            mu = (0.55 + 0.45 * np.exp(-abs(vr) / vs)) * np.tanh(vr / eps)
            v += (nf * mu - w * w * x - 2 * zeta * w * v) * dt
            x += v * dt
        out[i] = v
    return out


# The tread blocks' own pitches: a cluster a little apart, as a real
# tyre's blocks and carcass modes are.
TREAD_HZ = [(640.0, 0.6), (790.0, 1.0), (905.0, 0.9), (1040.0, 0.8), (1210.0, 0.6), (1430.0, 0.45), (1690.0, 0.3)]


def tyre_squeal(seed, seconds=8.0):
    """A tyre sliding: tread blocks stick-slipping (tread_block), each
    pressed by the tyre's load, which heaves slowly and chatters over the
    road's texture. One or two lock in loud at a time and hand over to
    others, the pitch jumping as they do, the way a real squeal does (it
    used to be four steady tones played as a chord: a whistle). Under them
    the rubber's scrub."""
    rng = np.random.default_rng(seed)
    fade = int(0.35 * FS)
    n = int(seconds * FS)
    total = n + fade
    load = smooth_noise(rng, total, 0.7)  # the whole tyre's load, heaving
    belt = 1.0 + 0.15 * smooth_noise(rng, total, 0.5)
    y = np.zeros(total)
    for f0, amp in TREAD_HZ:
        own = smooth_noise(rng, total, 2.5)  # this block's share of the contact patch
        chatter = smooth_noise(rng, total, 30.0)  # the road's texture under it
        grip = 0.95 + 0.35 * load + 0.45 * own + 0.12 * chatter
        blk = tread_block(f0 * rng.uniform(0.98, 1.02), belt, np.clip(grip, 0.2, 2.5))
        y += blk * amp
    y = filt(y, "hp", 380, 0.7)
    y = filt(y, "lp", 6000, 0.6)
    y /= np.std(y) + 1e-9
    y += tyre_scrub_noise(rng, total) * 0.35
    y = saturate(y, 1.3)
    y = outdoors(y, rng)
    return loopify(y, n, fade)


def tyre_scrub_noise(rng, n):
    """Rubber dragged across the road short of a squeal: a rough, grainy
    hiss with the tread blocks ringing faintly in it (struck, not yet
    stick-slipping), rough from the road's texture. Unit level."""
    grains = np.abs(smooth_noise(rng, n, 180.0)) ** 1.5  # the road's stones, one after another
    hiss = filt(filt(rng.standard_normal(n), "bp", 1100, 0.5), "lp", 3500, 0.6) * (0.35 + grains)
    ring = sum(filt(rng.standard_normal(n) * (0.3 + grains), "bp", f0, 12.0) * amp for f0, amp in TREAD_HZ)
    body = filt(rng.standard_normal(n), "bp", 420, 0.9) * (0.5 + 0.5 * grains)
    y = hiss / np.std(hiss) + 0.45 * ring / np.std(ring) + 0.4 * body / np.std(body)
    y *= np.clip(1.0 + 0.35 * smooth_noise(rng, n, 3.0), 0.3, 1.8)
    return y / (np.std(y) + 1e-9)


def tyre_scrub(seed, seconds=6.0):
    """The tyres working at the edge of their grip, before they squeal
    (CarAudio plays it coming up to the limit, and under the squeal)."""
    rng = np.random.default_rng(seed)
    fade = int(0.35 * FS)
    n = int(seconds * FS)
    y = outdoors(tyre_scrub_noise(rng, n + fade), rng)
    return loopify(y, n, fade)


def road_roar(seed, seconds=12.0):
    """Tyres rolling on asphalt: a low rumble with the road's grain in it.
    Twelve seconds, so its swells don't come round often enough to hear."""
    rng = np.random.default_rng(seed)
    fade = int(0.35 * FS)
    n = int(seconds * FS)
    total = n + fade
    x = pink(rng, total)
    x = filt(x, "lp", 650, 0.6)
    x = filt(x, "hp", 45, 0.7)
    x = filt(x, "peak", 120, 1.0, 4.0)
    grain = filt(rng.standard_normal(total), "bp", 900, 0.7) * 0.25
    grain *= np.clip(0.6 + 0.4 * smooth_noise(rng, total, 25), 0, 2)
    texture = 1 + 0.18 * smooth_noise(rng, total, 4.0)
    y = (x / np.std(x) + grain / (np.std(grain) + 1e-9) * 0.2) * texture
    y = outdoors(y, rng)
    return loopify(y, n, fade)


def offroad(seed, seconds=4.0):
    """Tyres on grass and dirt: a soft, lumpy thrum, grass swishing at the
    tread and now and then a stone or a clod knocking the arches."""
    rng = np.random.default_rng(seed)
    fade = int(0.35 * FS)
    n = int(seconds * FS)
    total = n + fade
    thrum = filt(pink(rng, total), "lp", 260, 0.7)
    thrum = filt(thrum, "hp", 30, 0.7)
    thrum *= np.clip(1 + 0.45 * smooth_noise(rng, total, 7.0), 0.2, 2.0)
    swish = filt(rng.standard_normal(total), "bp", 2400, 0.6)
    swish *= np.clip(0.5 + 0.6 * smooth_noise(rng, total, 14.0), 0, 2)
    knocks = np.zeros(total)
    for t in rng.uniform(0, total - FS // 20, int(seconds * 5)):
        k = int(t)
        m = FS // 25
        env = np.exp(-np.arange(m) / (FS * 0.006))
        knocks[k:k + m] += filt(rng.standard_normal(m), "bp", rng.uniform(500, 1200), 1.5) * env * rng.uniform(0.3, 1.0)
    y = thrum / np.std(thrum) + swish / np.std(swish) * 0.22 + knocks / (np.std(knocks) + 1e-9) * 0.12
    y = outdoors(y, rng)
    return loopify(y, n, fade)


def mud(seed, seconds=4.0):
    """Tyres churning through wet mud: low sucking slurps and squelches,
    the tread slapping wet clay, splatters against the body."""
    rng = np.random.default_rng(seed)
    fade = int(0.35 * FS)
    n = int(seconds * FS)
    total = n + fade
    y = np.zeros(total)
    t = 0
    while t < total - FS // 4:
        m = int(rng.uniform(0.05, 0.18) * FS)
        a = np.arange(m) / FS
        # A squelch: a short, falling, gurgling tone in a soft envelope.
        f0 = rng.uniform(140, 320)
        f = f0 * np.exp(-a * rng.uniform(4, 12)) + 60
        ph = np.cumsum(f / FS) * 2 * np.pi
        env = np.sin(np.pi * np.clip(a / (m / FS), 0, 1)) ** 2
        burble = 1 + 0.6 * np.sin(2 * np.pi * rng.uniform(25, 45) * a)
        y[t:t + m] += np.sin(ph) * env * burble * rng.uniform(0.4, 1.0)
        t += int(rng.uniform(0.03, 0.12) * FS)
    wet = filt(rng.standard_normal(total), "bp", 900, 0.8)
    wet *= np.clip(0.3 + 0.8 * smooth_noise(rng, total, 10.0), 0, 2)
    slop = filt(pink(rng, total), "lp", 180, 0.7)
    y = filt(y, "lp", 1400, 0.7)
    y = y / np.std(y) + wet / np.std(wet) * 0.3 + slop / np.std(slop) * 0.5
    y = outdoors(y, rng)
    return loopify(y, n, fade)


def wind(seed, seconds=16.0):
    """Air rushing past the body, gusting a little. Sixteen seconds and gentle
    gusts: a five-second loop with one big gust in it came round every five
    seconds at speed, a whoosh like something going past (Joe, 2026-12-02)."""
    rng = np.random.default_rng(seed)
    fade = int(0.4 * FS)
    n = int(seconds * FS)
    total = n + fade
    x = pink(rng, total)
    x = filt(x, "bp", 520, 0.5) + 0.35 * filt(x, "bp", 1900, 0.9)
    gust = np.clip(1 + 0.12 * smooth_noise(rng, total, 0.6) + 0.06 * smooth_noise(rng, total, 5), 0.3, 2)
    # a faint whistle round the mirrors, coming up with the gusts
    whistle = filt(rng.standard_normal(total), "bp", 1450, 18)
    whistle *= np.clip(gust - 0.8, 0, 1)
    y = x * gust + whistle / (np.std(whistle) + 1e-9) * 0.08
    return loopify(y / np.std(y), n, fade)


def siren(seconds=8.0):
    """A police siren's wail: an electronic tone, rich in odd harmonics like
    a square wave, sweeping 650 to 1500 Hz and back every four seconds,
    through a horn speaker (a band around 1 to 3 kHz, a little distortion).
    The sweep starts and ends at the bottom, in phase, so it loops."""
    n = int(seconds * FS)
    t = np.arange(n) / FS
    period = 4.0
    # Up quickly, ease over the top, down slower: the way the wail sounds.
    ph = (t % period) / period
    shape = np.where(ph < 0.45, np.sin(np.clip(ph / 0.45, 0, 1) * np.pi / 2) ** 1.4,
                     np.cos(np.clip((ph - 0.45) / 0.55, 0, 1) * np.pi / 2) ** 1.2)
    f = 650 + (1500 - 650) * shape
    phase = 2 * np.pi * np.cumsum(f) / FS
    # Make the whole loop a whole number of turns so it joins up.
    phase *= np.round(phase[-1] / (2 * np.pi)) * 2 * np.pi / phase[-1]
    y = np.zeros(n)
    for k in (1, 3, 5, 7, 9):
        y += np.sin(k * phase) / k ** 1.3
    y = np.tanh(1.8 * y)
    y = filt(y, "hp", 450, 0.7)
    y = filt(y, "peak", 1800, 0.8, 5.0)
    y = filt(y, "lp", 5500, 0.7)
    return y / np.max(np.abs(y))


def knock(seed, heavy):
    """A car body struck: a thump, a crunch, and the panels ringing."""
    rng = np.random.default_rng(seed)
    dur = 1.4 if heavy else 0.6
    n = int(dur * FS)
    t = np.arange(n) / FS
    # thump: the whole body taking the hit
    f0 = rng.uniform(55, 80) if heavy else rng.uniform(85, 130)
    thump = np.sin(2 * np.pi * np.cumsum(f0 * (1 + 0.8 * np.exp(-t / 0.02))) / FS) * np.exp(-t / (0.12 if heavy else 0.05))
    # the panels: inharmonic modes, the low ones lasting longest
    modes = np.zeros(n)
    for _ in range(26 if heavy else 14):
        f = np.exp(rng.uniform(np.log(140), np.log(5200)))
        dec = rng.uniform(0.04, 0.5) * (300 / f) ** 0.4 * (1.3 if heavy else 0.6)
        modes += rng.uniform(0.2, 1.0) * np.sin(2 * np.pi * f * t + rng.uniform(0, 6.3)) * np.exp(-t / dec)
    modes /= np.std(modes[: int(0.1 * FS)]) + 1e-9
    # the crunch: crumpling sheet and plastic, a burst of crackles
    crack = np.zeros(n)
    k = 90 if heavy else 25
    span = 0.14 if heavy else 0.05
    ts = rng.exponential(span / 3, k)
    for tt in ts[ts < span * 2]:
        i = int(tt * FS)
        crack[i] += rng.uniform(-1, 1) * np.exp(-tt / span)
    crack = filt(signal.lfilter([1.0], [1, -0.6], crack), "hp", 900)
    crunch = filt(rng.standard_normal(n), "bp", 2200, 0.7) * np.exp(-t / (0.06 if heavy else 0.02))
    y = thump * 1.4 + modes * 0.35 * np.exp(-t / 0.3) + crack * 6 + crunch * 0.6
    if heavy:
        # something loose rattling after
        rat = np.zeros(n)
        for tt in np.cumsum(rng.uniform(0.02, 0.09, 12)) + 0.08:
            if tt < dur - 0.05:
                rat[int(tt * FS)] += rng.uniform(0.3, 1) * np.exp(-tt / 0.3)
        rat = filt(signal.lfilter([1.0], [1, -0.9], rat), "bp", 3000, 2)
        y += rat * 2.5
    y = saturate(y, 1.6)
    y = outdoors(y, rng)
    y *= np.clip((dur - t) / 0.05, 0, 1)
    return y


def bump(seed):
    """A wheel hitting a curb or landing: a dull thud through the suspension."""
    rng = np.random.default_rng(seed)
    n = int(0.45 * FS)
    t = np.arange(n) / FS
    f0 = rng.uniform(48, 75)
    thud = np.sin(2 * np.pi * np.cumsum(f0 * (1 + 1.2 * np.exp(-t / 0.012))) / FS) * np.exp(-t / 0.07)
    clunk = filt(rng.standard_normal(n), "bp", rng.uniform(300, 500), 1.5) * np.exp(-t / 0.03)
    rattle = filt(rng.standard_normal(n), "hp", 2500) * np.exp(-t / 0.015) * 0.3
    y = thud + clunk * 0.5 + rattle
    y = outdoors(y, rng)
    y *= np.clip((0.45 - t) / 0.05, 0, 1)
    return y


# --------------------------------------------------------------------------------------------
# Working vehicles: alarms, air, hydraulics, the winch, the fifth wheel, straps
# --------------------------------------------------------------------------------------------


def backup_alarm(seconds=1.0):
    """A reversing alarm: a hard, square-ish beep at about 1.1 kHz through a
    small horn, half a second on and half off, so the loop is one beep."""
    n = int(seconds * FS)
    t = np.arange(n) / FS
    f = 1120.0
    ph = 2 * np.pi * f * t
    y = np.zeros(n)
    for k in (1, 3, 5, 7):
        y += np.sin(k * ph) / k
    y = np.tanh(2.2 * y)
    gate = ((t >= 0.02) & (t < 0.48)).astype(float)
    gate = signal.lfilter([0.08], [1, -0.92], gate)  # a soft edge, no click
    y = filt(y * gate, "bp", 1300.0, 0.9)
    return y / np.max(np.abs(y))


def air_hiss(seed, seconds=0.9, bright=1.0):
    """Air brakes: the valve dumps and a burst of compressed air rushes out,
    loud at first and tailing away, with a whistle in it."""
    rng = np.random.default_rng(seed)
    n = int(seconds * FS)
    t = np.arange(n) / FS
    env = np.clip(t / 0.015, 0, 1) * np.exp(-t / (seconds * 0.32))
    x = filt(filt(rng.standard_normal(n), "hp", 1800, 0.6), "lp", 9000 * bright, 0.6)
    x += 0.4 * filt(rng.standard_normal(n), "bp", 4200, 6.0)
    x += 0.25 * filt(rng.standard_normal(n), "bp", 650, 1.0) * np.exp(-t / 0.05)  # the valve's thump
    y = x * env
    return outdoors(y, rng)


def hydraulic(seed, seconds=3.0):
    """A hydraulic pump under load: a whine at the pump's vane rate, its
    harmonics, the motor's hum, and fluid hissing through the valves."""
    rng = np.random.default_rng(seed)
    fade = int(0.3 * FS)
    n = int(seconds * FS)
    total = n + fade
    f = 290.0 * (1 + 0.006 * smooth_noise(rng, total, 3.0))
    ph = np.cumsum(f / FS) * 2 * np.pi
    whine = np.sin(ph) + 0.6 * np.sin(2 * ph + 0.4) + 0.35 * np.sin(3 * ph + 1.2) + 0.2 * np.sin(5 * ph + 2.0)
    hum = np.sin(ph / 3.0) * 0.5 + 0.25 * np.sin(2 * ph / 3.0)
    hiss = filt(filt(rng.standard_normal(total), "hp", 1500, 0.6), "lp", 6000, 0.6)
    hiss *= np.clip(0.8 + 0.3 * smooth_noise(rng, total, 6), 0.3, 1.5)
    y = whine * 0.45 + hum * 0.5 + hiss / np.std(hiss) * 0.25
    y = filt(y, "lp", 3500, 0.6)
    y = outdoors(y, rng)
    return loopify(y / np.std(y), n, fade)


def winch_motor(seed, seconds=3.0):
    """A deck winch reeling in: a motor's whir, the gear train's mesh, the
    drum's rumble and a ticking of cable laying on."""
    rng = np.random.default_rng(seed)
    fade = int(0.3 * FS)
    n = int(seconds * FS)
    total = n + fade
    f = 155.0 * (1 + 0.01 * smooth_noise(rng, total, 2.0))
    ph = np.cumsum(f / FS) * 2 * np.pi
    motor = np.sin(ph) + 0.5 * np.sin(2 * ph + 0.3) + 0.3 * np.sin(4 * ph + 0.9)
    mesh = np.sin(ph * 5.3) * (0.6 + 0.4 * np.sin(ph * 0.21))
    rumble = filt(rng.standard_normal(total), "lp", 120) * 4.0
    ticks = np.zeros(total)
    for tt in np.arange(0.0, total / FS, 0.19):
        ticks[int(tt * FS)] = rng.uniform(0.5, 1.0)
    tick = filt(signal.lfilter([1.0], [1, -0.85], ticks), "bp", 2600, 2.0) * 3.0
    y = motor * 0.5 + mesh * 0.3 + rumble / (np.std(rumble) + 1e-9) * 0.3 + tick
    y = saturate(filt(y, "lp", 4000, 0.6), 1.5)
    y = outdoors(y, rng)
    return loopify(y / np.std(y), n, fade)


def metal_clunk(seed, heavy=True):
    """Steel on steel: the fifth wheel's jaws snapping shut on the kingpin,
    a thud through the frame and the plate ringing."""
    rng = np.random.default_rng(seed)
    dur = 0.9 if heavy else 0.45
    n = int(dur * FS)
    t = np.arange(n) / FS
    f0 = rng.uniform(70, 90) if heavy else rng.uniform(140, 180)
    thud = np.sin(2 * np.pi * np.cumsum(f0 * (1 + 1.0 * np.exp(-t / 0.01))) / FS) * np.exp(-t / 0.06)
    modes = np.zeros(n)
    for _ in range(14):
        f = np.exp(rng.uniform(np.log(380), np.log(4200)))
        dec = rng.uniform(0.05, 0.25) * (600 / f) ** 0.5
        modes += rng.uniform(0.3, 1.0) * np.sin(2 * np.pi * f * t + rng.uniform(0, 6.3)) * np.exp(-t / dec)
    modes /= np.std(modes[: int(0.05 * FS)]) + 1e-9
    click = filt(rng.standard_normal(n), "hp", 2500) * np.exp(-t / 0.004)
    y = thud * 1.3 + modes * 0.3 + click * 0.8
    if heavy:
        # the release handle rattling in its slot just after
        k = int(0.07 * FS)
        y[k:] += 0.35 * (modes[: n - k] * np.exp(-t[: n - k] / 0.04))
    y = saturate(y, 1.4)
    y = outdoors(y, rng)
    y *= np.clip((dur - t) / 0.05, 0, 1)
    return y


def ratchet(seed, clicks=6):
    """A ratchet strap being cranked tight: a run of sharp pawl clicks,
    each with the webbing's creak, slowing as it tightens."""
    rng = np.random.default_rng(seed)
    gaps = 0.085 * np.linspace(1.0, 1.7, clicks) * rng.uniform(0.9, 1.1, clicks)
    times = np.concatenate([[0.03], 0.03 + np.cumsum(gaps)])[:clicks]
    dur = times[-1] + 0.25
    n = int(dur * FS)
    t = np.arange(n) / FS
    y = np.zeros(n)
    for i, tt in enumerate(times):
        i0 = int(tt * FS)
        m = n - i0
        tl = t[:m]
        c = filt(rng.standard_normal(m), "bp", rng.uniform(2800, 3600), 3.0) * np.exp(-tl / 0.006)
        body = np.sin(2 * np.pi * rng.uniform(900, 1100) * tl) * np.exp(-tl / 0.012) * 0.4
        creak = filt(rng.standard_normal(m), "bp", 600, 4.0) * np.exp(-tl / 0.03) * 0.3 * (i / clicks)
        y[i0:] += (c + body + creak) * rng.uniform(0.7, 1.0)
    y = outdoors(y, rng)
    return y


def strap_release(seed):
    """Letting a strap go: the ratchet's release snaps open and the webbing
    slackens with a flap."""
    rng = np.random.default_rng(seed)
    n = int(0.5 * FS)
    t = np.arange(n) / FS
    snap = filt(rng.standard_normal(n), "bp", 2400, 1.5) * np.exp(-t / 0.01)
    clack = np.sin(2 * np.pi * 760 * t) * np.exp(-t / 0.02) * 0.5
    flap = filt(rng.standard_normal(n), "bp", 380, 1.2) * np.exp(-np.maximum(t - 0.08, 0) / 0.06) * (t > 0.08) * 0.6
    y = snap + clack + flap
    return outdoors(y, rng)


def strap_snap(seed):
    """A strap breaking: a crack and a twang as the torn webbing whips."""
    rng = np.random.default_rng(seed)
    n = int(0.8 * FS)
    t = np.arange(n) / FS
    crack = filt(rng.standard_normal(n), "hp", 1200) * np.exp(-t / 0.008) * 1.5
    f = 210 * (1 + 0.5 * np.exp(-t / 0.05))
    twang = np.sin(np.cumsum(f / FS) * 2 * np.pi) * np.exp(-t / 0.18) * 0.6
    whip = filt(rng.standard_normal(n), "bp", 700, 1.0) * np.exp(-np.maximum(t - 0.04, 0) / 0.08) * (t > 0.04) * 0.5
    y = saturate(crack + twang + whip, 1.5)
    return outdoors(y, rng)


def horn(seed, tones, kind, seconds=1.5):
    """A horn held down, as a loop (the game fades it in and out).

    "electric": a car's disc horns, each a diaphragm buzzing on a magnet, so
    a harsh, clipped tone with a buzz in it, two of them a third apart and
    through the small bell's resonance. "air": a truck's trumpets on
    compressed air, a brassy chord with the air rushing through it. "buzz":
    a little 12 volt horn, thin and nasal.
    """
    rng = np.random.default_rng(seed)
    fade = int(0.25 * FS)
    n = int(seconds * FS)
    total = n + fade
    y = np.zeros(total)
    for f0, amp in tones:
        f = f0 * (1 + 0.003 * smooth_noise(rng, total, 4.0))
        ph = np.cumsum(f / FS)
        if kind == "air":
            # Brass: a sawtooth with its top softened, the reed's flutter.
            saw = 2 * (ph % 1.0) - 1
            tone = filt(saw, "lp", 2200, 0.7) * (1 + 0.04 * smooth_noise(rng, total, 18))
        else:
            # A diaphragm slapping its stop: nearly square, clipped hard.
            tone = np.tanh(4.0 * np.sin(2 * np.pi * ph) + 0.6 * np.sin(4 * np.pi * ph + 0.5))
        y += tone * amp
    if kind == "air":
        y += filt(rng.standard_normal(total), "bp", 1800, 1.0) * 0.06
        y = filt(y, "peak", 700, 1.0, 4.0)
        y = filt(y, "hp", 90, 0.7)
    elif kind == "buzz":
        y = filt(y, "peak", 1900, 2.0, 6.0)
        y = filt(y, "hp", 380, 0.7)
        y = filt(y, "lp", 5000, 0.7)
    else:
        # The bell's resonances, and a rasp of the contacts buzzing.
        y = filt(y, "peak", 1250, 1.6, 6.0)
        y = filt(y, "peak", 2600, 2.5, 4.0)
        y = filt(y, "hp", 250, 0.7)
        y = filt(y, "lp", 6500, 0.7)
        y += filt(rng.standard_normal(total), "bp", 3000, 2.0) * 0.04 * np.std(y)
    y = saturate(y, 1.6)
    y = outdoors(y, rng)
    return loopify(y / np.std(y), n, fade)


def ground_sounds():
    """Tyres off the pavement, name -> (clip, peak level)."""
    return {"offroad": (offroad(10), 0.5), "mud": (mud(11), 0.55)}


def work_sounds():
    """The working vehicles' sounds, name -> (clip, peak level)."""
    out = {
        "backup_alarm": (backup_alarm(), 0.7),
        "air_brake": (air_hiss(90, 0.9), 0.75),
        "air_short": (air_hiss(91, 0.35, 0.8), 0.6),
        "hydraulic": (hydraulic(92), 0.55),
        "winch": (winch_motor(93), 0.55),
        "fifth_wheel": (metal_clunk(94, True), 0.95),
        "clunk": (metal_clunk(95, False), 0.7),
        "ratchet": (ratchet(96), 0.7),
        "strap_release": (strap_release(97), 0.6),
        "strap_snap": (strap_snap(98), 0.9),
        "horn_car": (horn(99, [(415.0, 1.0), (505.0, 0.9)], "electric"), 0.7),
        "horn_air": (horn(100, [(185.0, 1.0), (233.0, 0.85), (277.0, 0.7)], "air"), 0.85),
        "horn_buzz": (horn(101, [(610.0, 1.0)], "buzz"), 0.6),
    }
    return out


# --------------------------------------------------------------------------------------------
# Writing
# --------------------------------------------------------------------------------------------


def write(path, y, peak_ref, keep_wav):
    y = y / peak_ref
    y = np.clip(y, -0.999, 0.999)
    pcm = (y * 32767).astype("<i2")
    os.makedirs(os.path.dirname(path), exist_ok=True)
    wav = path[:-4] + ".wav"
    import wave
    with wave.open(wav, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(FS)
        w.writeframes(pcm.tobytes())
    subprocess.run(["ffmpeg", "-loglevel", "error", "-y", "-i", wav, "-c:a", "libvorbis", "-q:a", "5", path],
                   check=True)
    if not keep_wav:
        os.remove(wav)


def rms_db(y):
    return 20 * np.log10(np.sqrt(np.mean(y ** 2)) + 1e-12)


def level_ladder(cfg, clips):
    """Even out the loudness from one rung of the rev ladder to the next.

    A pipe resonance can make one clip a few dB louder than its neighbours;
    in the game the clips are blended while pitched to the same revs, and a
    lump like that would swell and fade as you drive through it. Real
    engines get louder smoothly with revs, so each clip is pulled most of
    the way onto a smooth line, and coasting sits a set distance below
    pulling (closer at idle, further at high revs).
    """
    rpms = np.array(cfg["rpms"], float)
    x = np.log(rpms)
    on = np.array([rms_db(clips[f"on_{r}"]) for r in cfg["rpms"]])
    k, c = np.polyfit(x, on, 1)
    fit = k * x + c
    rfrac = np.clip((rpms - cfg["idle"]) / (cfg["redline"] - cfg["idle"]), 0, 1)
    for i, r in enumerate(cfg["rpms"]):
        clips[f"on_{r}"] *= 10 ** ((fit[i] - on[i]) * 0.8 / 20)
        target_off = fit[i] - (7.0 + 6.0 * rfrac[i])
        jk = jake_amount(cfg, r, 0.0)
        if jk > 0.0:
            # An engine brake is nearly as loud as the engine pulling.
            target_off = target_off * (1.0 - jk) + (fit[i] - 2.5) * jk
        clips[f"off_{r}"] *= 10 ** ((target_off - rms_db(clips[f"off_{r}"])) / 20)
    # The key-on clip ends at idle and the key-off clip starts there:
    # match them to the idle clip they hand over to.
    idle_db = rms_db(clips[f"off_{cfg['rpms'][0]}"])
    st = clips["start"]
    st *= 10 ** ((idle_db - rms_db(st[-int(0.4 * FS):])) / 20)
    sp = clips["stop"]
    sp *= 10 ** ((idle_db - rms_db(sp[: int(0.15 * FS)])) / 20)


# Every other engine built cycle by cycle too (Joe, 2026-12-02: the old
# 2.6 s loops "drown"): its own settings above, and the cycle settings of
# its kind, from the two tuned by ear (the Civique's four and the Pony
# GT's V8), with its own lumpiness carried over from its "lope" and
# "spread" (how much the old model let it hunt and vary), and its own seed
# so no two engines share their cylinders' quirks.
CYCLE_KINDS = {
    # a four: busy and even, the valves ticking (the Civique's)
    "four": {"cyl_amp": 0.04, "cyl_deg": 0.5, "off_blow": 0.18, "off_dull": 0.6, "rasp_hz": 5000.0,
             "intake_q": 2.0, "throttle_hiss": 0.25, "block_hz": 2200.0, "block": 0.25,
             "belt": 2.5, "belt_level": 0.02, "runner": 0.4},
    # a flat four: a four with its banks' pulses meeting unevenly
    "boxer": {"cyl_amp": 0.06, "cyl_deg": 0.6, "off_blow": 0.2, "off_dull": 0.55, "rasp_hz": 4800.0,
              "intake_q": 1.8, "throttle_hiss": 0.22, "block_hz": 2000.0, "block": 0.22,
              "belt": 2.5, "belt_level": 0.018, "runner": 0.5},
    # a V6: smoother than a four, not a V8's burble
    "v6": {"cyl_amp": 0.05, "cyl_deg": 0.6, "off_blow": 0.2, "off_dull": 0.55, "rasp_hz": 4600.0,
           "intake_q": 1.8, "throttle_hiss": 0.2, "block_hz": 1900.0, "block": 0.2,
           "belt": 2.5, "belt_level": 0.015, "runner": 0.35},
    # a V8 (the Pony GT's)
    "v8": {"cyl_amp": 0.08, "cyl_deg": 0.8, "off_blow": 0.22, "off_dull": 0.5, "rasp_hz": 4500.0,
           "intake_q": 1.6, "throttle_hiss": 0.15, "block_hz": 1600.0, "block": 0.18,
           "belt": 2.5, "belt_level": 0.012, "runner": 0.3},
    # a diesel: no throttle plate to hiss past, the block doing the talking
    "diesel": {"cyl_amp": 0.05, "cyl_deg": 0.6, "off_blow": 0.3, "off_dull": 0.4, "rasp_hz": 3000.0,
               "intake_q": 1.5, "throttle_hiss": 0.03, "block_hz": 1500.0, "block": 0.3,
               "belt": 2.5, "belt_level": 0.02, "runner": 0.25},
}
# (A belt's multiple of the crank times two must be whole, as every
# whine's must: a loop holds a whole number of cycles of two turns, and the
# belt has to come round with it or its whine jumps at the join.)
CYCLE_KIND_OF = {
    "halfton": "v8", "rammer": "v8", "charlatan": "v8", "crown_vista": "v8", "camarillo": "v8",
    "yukoner": "v8", "roadmeister": "v8",
    "jaunt": "v6", "grand_caravel": "v6", "bucko": "v6", "gadfly": "v6",
    "interlude": "four", "cr_eh": "four", "haulux": "four", "pious": "four", "corollary": "four",
    "cavalcade": "four", "sylph": "four", "rouge": "four", "filly": "four", "sole": "four",
    "forklift": "four",
    "imprezzo": "boxer", "hinterland": "boxer",
    "hauler": "diesel", "rollback": "diesel",
}
for _i, (_car, _kind) in enumerate(sorted(CYCLE_KIND_OF.items())):
    _cfg = ENGINES[_car]
    if "cycles" in _cfg:
        continue
    _c = dict(CYCLE_KINDS[_kind])
    # The tuned pair: the Civique's lope 0.008 became 0.03, the Pony's 0.035
    # became 0.1; spread 0.05 and 0.07 became 0.03 and 0.05 pulling;
    # idle_spread 0.1 and 0.22 became 0.1 and 0.16 coasting.
    _c["lope"] = round(0.01 + 2.6 * _cfg["lope"], 3)
    _c["stumble"] = round(0.01 + 2.6 * _cfg["lope"], 3) if _kind != "diesel" else 0.0
    _c["var_on"] = round(0.03 + (_cfg["spread"] - 0.05), 3)
    _c["var_off"] = round(0.1 + 0.5 * (_cfg["idle_spread"] - 0.1), 3)
    _c["seed"] = 101 + 7 * _i
    _c["rungs"] = 13
    if len(_cfg["banks"]) == 2 and not _cfg["merge"] and _kind == "v8":
        _c["crossover"] = 0.2  # true duals usually have an X or H between them
        # The two pipes never quite alike: one a little quieter and later
        # (the Pony GT's, Joe 2027-01-01 "not very satisfying": pulling, a
        # V8 with its banks too alike was one smooth note, not a burble).
        _cfg["banks"][1]["gain"] = min(_cfg["banks"][1].get("gain", 1.0), 0.8)
        _cfg["banks"][1]["tail_delay"] = max(_cfg["banks"][1].get("tail_delay", 0.0), 0.001)
    _cfg["cycles"] = _c

# Built cycle by cycle the engines' sharper firings put their peaks higher
# for the same loudness, so they came out quieter. The old ones were also
# all louder than the two tuned by ear (the Civique and the Pony GT, about
# -21 and -19 dB): these trims keep each engine's place against the others
# (a Hemi louder than a minivan) and set the lot level with that pair. The
# electric car keeps its old (near silent) level. dB on "loudness".
LOUDNESS_TRIM_DB = {
    "bucko": -0.4,
    "camarillo": -1.1,
    "cavalcade": +1.1,
    "charlatan": -1.2,
    "corollary": +0.1,
    "cr_eh": -2.0,
    "crown_vista": -2.7,
    "filly": +2.9,
    "forklift": -0.4,
    "gadfly": -0.4,
    "grand_caravel": -2.1,
    "halfton": -0.9,
    "hauler": -2.5,
    "haulux": -0.6,
    "hinterland": -0.5,
    "imprezzo": +1.7,
    "interlude": +2.6,
    "ironiq": +0.6,
    "jaunt": +0.6,
    "pious": -1.8,
    "rammer": -1.8,
    "roadmeister": -2.9,
    "rollback": -2.4,
    "rouge": -0.7,
    "sole": -0.8,
    "sylph": +0.9,
    "yukoner": -2.5
}
for _car, _db in LOUDNESS_TRIM_DB.items():
    ENGINES[_car]["loudness"] *= 10 ** (_db / 20.0)

# The engines built cycle by cycle take their idle and redline from the car
# itself, and their rev ladder from those.
for _car, _cfg in ENGINES.items():
    if "cycles" in _cfg:
        _cfg["idle"], _cfg["redline"] = car_spec(_car)
        _cfg["rpms"] = cycle_ladder(_cfg["idle"], _cfg["redline"], _cfg["cycles"]["rungs"])


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--wav", action="store_true", help="keep .wav copies next to the .ogg files")
    ap.add_argument("--car", help="only this car")
    ap.add_argument("--out", help="write into this folder instead of sounds/cars (to try changes)")
    ap.add_argument("--siren", action="store_true", help="only the police siren")
    ap.add_argument("--work", action="store_true", help="only the working vehicles' sounds (alarms, air, hydraulics...)")
    ap.add_argument("--ground", action="store_true", help="only the tyres-off-the-pavement sounds (grass, mud)")
    args = ap.parse_args()
    if not shutil.which("ffmpeg"):
        sys.exit("needs ffmpeg (for the Ogg Vorbis encode)")
    global OUT
    if args.out:
        OUT = args.out

    if args.work:
        for name, (y, level) in work_sounds().items():
            write(os.path.join(OUT, "shared", name + ".ogg"), y, np.max(np.abs(y)) / level, args.wav)
        print("done")
        return

    if args.ground:
        for name, (y, level) in ground_sounds().items():
            write(os.path.join(OUT, "shared", name + ".ogg"), y, np.max(np.abs(y)) / level, args.wav)
        print("done")
        return

    if args.siren:
        write(os.path.join(OUT, "shared", "siren.ogg"), siren(), 1.0 / 0.85, args.wav)
        print("done")
        return

    for car, cfg in ENGINES.items():
        if args.car and car != args.car:
            continue
        print(car)
        # A car whose engine is built from recordings (tools/make_recorded_engines.py)
        # keeps it; only its overrun pops still come from here.
        info = os.path.join(OUT, car, "engine.json")
        recorded = os.path.exists(info) and '"recorded"' in open(info).read()
        if recorded:
            clips = {f"pop_{k}": pop_shot(cfg, 50 + k) for k in range(4)}
            ref = max(np.max(np.abs(engine_loop(cfg, r, 1.0, 1000 + i))) for i, r in enumerate(cfg["rpms"]))
            for name, y in clips.items():
                write(os.path.join(OUT, car, name + ".ogg"), y, ref / (0.9 * cfg["loudness"]), args.wav)
            continue
        clips = {}
        cycles = "cycles" in cfg or cfg.get("electric", False)
        for i, r in enumerate(cfg["rpms"]):
            loop = electric_loop if cfg.get("electric") else (cycle_loop if cycles else engine_loop)
            clips[f"on_{r}"] = loop(cfg, r, 1.0, 1000 + i)
            clips[f"off_{r}"] = loop(cfg, r, 0.0, 2000 + i)
        if cycles:
            # A new ladder: clear the old rungs out, and tell CarAudio the
            # clips are in step (engine.json "aligned").
            os.makedirs(os.path.join(OUT, car), exist_ok=True)
            for f in os.listdir(os.path.join(OUT, car)):
                if f.startswith(("on_", "off_")) and f.endswith(".ogg"):
                    os.remove(os.path.join(OUT, car, f))
            rho = blend_correlation(cfg, clips)
            with open(info, "w") as fh:
                fh.write('{\n "source": "synth",\n "aligned": true,\n "blend_correlation": %.2f\n}\n' % rho)
        clips["start"] = recorded_crank_start(cfg, 31) if "crank" in cfg.get("cycles", {}) else starter(cfg, 31)
        clips["stop"] = shutdown(cfg, 41)
        if not cfg.get("electric"):
            for k in range(4):
                clips[f"pop_{k}"] = pop_shot(cfg, 50 + k)
        level_ladder(cfg, clips)
        # One level for the whole car, so loud stays loud and idle stays idle.
        peak = max(np.max(np.abs(v)) for k, v in clips.items() if k.startswith("on_")) / (0.9 * cfg["loudness"])
        for name, y in clips.items():
            write(os.path.join(OUT, car, name + ".ogg"), y, peak, args.wav)

    if not args.car:
        print("shared")
        shared = {
            "tyre_squeal": (tyre_squeal(7), 0.6),
            "tyre_scrub": (tyre_scrub(12), 0.5),
            "road": (road_roar(8), 0.5),
            "wind": (wind(9), 0.5),
        }
        for k in range(3):
            shared[f"knock_light_{k}"] = (knock(60 + k, False), 0.8)
            shared[f"knock_heavy_{k}"] = (knock(70 + k, True), 0.95)
            shared[f"bump_{k}"] = (bump(80 + k), 0.8)
        shared["siren"] = (siren(), 0.85)
        shared.update(work_sounds())
        shared.update(ground_sounds())
        for name, (y, level) in shared.items():
            write(os.path.join(OUT, "shared", name + ".ogg"), y, np.max(np.abs(y)) / level, args.wav)
    print("done")


if __name__ == "__main__":
    main()
