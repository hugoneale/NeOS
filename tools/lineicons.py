"""The line icons: one set, drawn as curves on a grid of 20, baked at every size the desktop uses them in.

tools/mkassets.py puts them into the asset pack as fonts F_IC<size>, one "letter" for each glyph number of shell/icons.p, so
they are drawn like letters: smooth, once for each pixel, and by the graphics card too. The pen is 1.5 wide at 20 px with round
ends, and its middle lies on a quarter (x.25 or x.75), so that at 20 px a straight stroke fills whole pixels on one side.
All of them are NeOS's own drawings.
  python3 tools/lineicons.py out.png     every icon at every size, to look at
"""
import io, math
import numpy as np
from PIL import Image
import cairosvg

SIZES = [12, 14, 16, 18, 20, 22, 24, 26, 32, 40]
PEN = 1.5

def P(d): return '<path d="%s"/>' % d
def C(x, y, r): return '<circle cx="%s" cy="%s" r="%s"/>' % (x, y, r)
def D(x, y, r): return '<circle cx="%s" cy="%s" r="%s" fill="#fff" stroke="none"/>' % (x, y, r)
def R(x, y, w, h, r): return '<rect x="%s" y="%s" width="%s" height="%s" rx="%s"/>' % (x, y, w, h, r)

def arc(cx, cy, r, a0, a1):
    """part of a circle; degrees, 0 at the top, clockwise"""
    p = [(cx + r * math.sin(math.radians(a)), cy - r * math.cos(math.radians(a))) for a in (a0, a1)]
    return P('M%.3f %.3fA%s %s 0 %d 1 %.3f %.3f' % (p[0] + (r, r, a1 - a0 > 180) + p[1]))

def gear(cx, cy, teeth=8, hi=7.5, lo=5.75):
    """a wheel with soft teeth: the radius swings between two circles, flat on both"""
    pts = []
    for k in range(361):
        a = math.radians(k)
        t = 0.5 + 0.5 * math.tanh(2.6 * math.cos(teeth * a)) / math.tanh(2.6)
        r = lo + (hi - lo) * t
        pts.append('%.3f %.3f' % (cx + r * math.sin(a), cy - r * math.cos(a)))
    return P('M' + 'L'.join(pts) + 'z')

SPEAKER = P('M2.75 8.25v3.5a1 1 0 0 0 1 1h2.1l3.3 2.95a.95.95 0 0 0 1.6-.7V5a.95.95 0 0 0-1.6-.7l-3.3 2.95h-2.1a1 1 0 0 0-1 1z')
WAVE1 = arc(9.6, 10, 4.1, 52, 128)
WAVE2 = arc(9.6, 10, 7.15, 47, 133)
BELL = P('M10 2.75a5 5 0 0 0-5 5v3.1l-1.35 2.6a.9.9 0 0 0 .8 1.3h11.1a.9.9 0 0 0 .8-1.3L15 10.85v-3.1a5 5 0 0 0-5-5z') + \
    P('M8 14.9a2 2 0 0 0 4 0')
PULSE = P('M2.25 10.75h3.1a.5.5 0 0 0 .47-.33L8 4.4l4 11.2 1.98-4.53a.5.5 0 0 1 .46-.32h3.31')
COPY = R(6.75, 6.75, 10.5, 10.5, 2) + P('M4 13.1a2 2 0 0 1-1.25-1.85v-6.5a2 2 0 0 1 2-2h6.5A2 2 0 0 1 13.1 4')
TRAY = 'M3.25 13.25v2a2 2 0 0 0 2 2h9.5a2 2 0 0 0 2-2v-2'
CASE = R(1.75, 5.25, 14.5, 9.5, 2.5) + P('M18.5 8.75v2.5')

ICONS = {
    # 1 files 2 browser 3 terminal 4 settings 5 editor 6 VEGA 7 calculator 8 images 9 task manager
    1: P('M2.75 14.25v-8.5a2 2 0 0 1 2-2h2.6a2 2 0 0 1 1.4.58l1.42 1.42h5.08a2 2 0 0 1 2 2v6.5a2 2 0 0 1-2 2H4.75a2 2 0 0 1-2-2z')
       + P('M2.75 8.75h14.5'),
    2: C(10, 10, 7.25) + '<ellipse cx="10" cy="10" rx="3.1" ry="7.25"/>' + P('M3.2 7.75h13.6M3.2 12.25h13.6'),
    3: P('M3.75 5.25 8.5 10l-4.75 4.75M10.25 15.25h6'),
    4: gear(10, 10) + C(10, 10, 2.25),
    5: P('M4.25 15.25V4.75a2 2 0 0 1 2-2h4.67a2 2 0 0 1 1.42.58l2.83 2.83a2 2 0 0 1 .58 1.42v7.67a2 2 0 0 1-2 2h-7.5a2 2 0 0 1-2-2z')
       + P('M7.25 9.25h5.5M7.25 13.25h3.5'),
    6: P('M10 2.5C10.5 6.8 13.2 9.5 17.5 10 13.2 10.5 10.5 13.2 10 17.5 9.5 13.2 6.8 10.5 2.5 10 6.8 9.5 9.5 6.8 10 2.5z'),
    7: R(4.25, 2.75, 11.5, 14.5, 2) + P('M7.25 6.25h5.5') + ''.join(D(x, y, .95) for x in (7.25, 10, 12.75) for y in (10.25, 13.75)),
    8: R(2.75, 3.75, 14.5, 12.5, 2.25) + D(6.9, 7.6, 1.2)
       + P('M3.4 15.1l4-3.95a1.5 1.5 0 0 1 2.1 0l4.9 4.9M11.6 13.2l1.15-1.15a1.5 1.5 0 0 1 2.1 0l2.1 2.1'),
    9: PULSE,
    # 10 Wi-Fi 11 sound 12 brightness 13 bluetooth 14 moon 15 messages 16 plane 17 focus 18 power 19 search 20 battery 21 lock
    10: D(10, 15.1, 1.35) + arc(10, 15.1, 4.3, -45, 45) + arc(10, 15.1, 7.7, -45, 45) + arc(10, 15.1, 11.1, -45, 45),
    11: SPEAKER + WAVE1 + WAVE2,
    12: C(10, 10, 3.25) + ''.join(P('M%.2f %.2fL%.2f %.2f' % (10 + 6 * math.sin(a), 10 - 6 * math.cos(a), 10 + 7.6 * math.sin(a), 10 - 7.6 * math.cos(a)))
                                  for a in [k * math.pi / 4 for k in range(8)]),
    13: P('M5.75 6.25l8.5 7.5L10 17.5v-15l4.25 3.75-8.5 7.5'),
    14: P('M16.9 11.9A7.25 7.25 0 1 1 8.1 3.1a5.9 5.9 0 0 0 8.8 8.8z'),
    15: BELL,
    16: P('M8.75 7.75V4a1.25 1.25 0 0 1 2.5 0v3.75l6 3.5v1.75l-6-1.75v3.5l2 1.5v1l-3.25-.75-3.25.75v-1l2-1.5v-3.5l-6 1.75v-1.75z'),
    17: C(10, 10, 7.25) + C(10, 10, 3.75) + D(10, 10, 1.2),
    18: arc(10, 10.5, 6.75, 35, 325) + P('M10 2.5v7'),
    19: C(8.75, 8.75, 5.5) + P('M12.75 12.75l4.5 4.5'),
    20: CASE + P('M4.75 8.5v3M7.75 8.5v3M10.75 8.5v3'),
    21: R(4.25, 8.25, 11.5, 9, 2) + P('M6.75 8.25V6a3.25 3.25 0 0 1 6.5 0v2.25') + D(10, 12.75, 1.15),
    # 22 apps 23 account 24 clock 25 information 26 accessibility 27 display 28 personalisation
    22: ''.join(R(x, y, 5.5, 5.5, 1.5) for x in (2.75, 11.75) for y in (2.75, 11.75)),
    23: C(10, 6.25, 3.5) + P('M3.75 16.75c0-2.6 2.4-4 6.25-4s6.25 1.4 6.25 4'),
    24: C(10, 10, 7.25) + P('M10 5.75V10l3.25 1.75'),
    25: C(10, 10, 7.25) + P('M10 9.25v4.5') + D(10, 6.4, 1),
    26: D(10, 3.7, 1.55) + P('M3.75 7.25c4 1.35 8.5 1.35 12.5 0M8.25 8.25v3.6L6.25 17M11.75 8.25v3.6L13.75 17M8.25 12h3.5'),
    27: R(2.75, 3.25, 14.5, 10, 2) + P('M10 13.25v3.5M6.75 16.75h6.5'),
    28: P('M13.1 3.9a2.12 2.12 0 0 1 3 3L7.2 15.8l-4 1 1-4zM11.4 5.6l3 3'),
    # 29 copy 30 paste 31 delete 32 getting started 33 home 34 downloads
    29: COPY,
    30: P('M7 4.25h-.75a2 2 0 0 0-2 2v9a2 2 0 0 0 2 2h7.5a2 2 0 0 0 2-2v-9a2 2 0 0 0-2-2H13') + R(7, 2.75, 6, 3, 1.25),
    31: P('M3.25 5.25h13.5M7.75 5.25v-.75a1.75 1.75 0 0 1 1.75-1.75h1a1.75 1.75 0 0 1 1.75 1.75v.75')
        + P('M4.9 5.25l.76 10.15a2 2 0 0 0 2 1.85h4.68a2 2 0 0 0 2-1.85l.76-10.15M8.4 8.75l.25 5M11.6 8.75l-.25 5'),
    32: P('M5.25 17.25V3.75h9.4a.6.6 0 0 1 .5.95L12.75 8l2.4 3.3a.6.6 0 0 1-.5.95h-9.4'),
    33: P('M3.75 15.25V8.9a2 2 0 0 1 .72-1.54l4.25-3.52a2 2 0 0 1 2.56 0l4.25 3.52a2 2 0 0 1 .72 1.54v6.35a1.5 1.5 0 0 1-1.5 1.5H12.5v-3.5'
          'a1.25 1.25 0 0 0-1.25-1.25h-2.5A1.25 1.25 0 0 0 7.5 13.25v3.5H5.25a1.5 1.5 0 0 1-1.5-1.5z'),
    34: P('M10 2.75v10M5.75 8.75L10 13l4.25-4.25M4.25 16.75h11.5'),
    # 35 a cell of the Hive 36 to 38 sound: muted, silent, soft 39 the bolt of the battery
    35: P('M9.13 2.75a1.75 1.75 0 0 1 1.74 0l4.75 2.72a1.75 1.75 0 0 1 .88 1.52v6.02a1.75 1.75 0 0 1-.88 1.52l-4.75 2.72a1.75 1.75 0 0 1-1.74 0'
          'l-4.75-2.72a1.75 1.75 0 0 1-.88-1.52V6.99a1.75 1.75 0 0 1 .88-1.52z'),
    36: SPEAKER + P('M13.5 7.75l4.5 4.5M18 7.75l-4.5 4.5'),
    37: SPEAKER,
    38: SPEAKER + WAVE1,
    39: '<path d="M11.2 3.4 5.9 10.6h3.3l-.9 6 5.5-7.6h-3.4z" fill="#fff" stroke-width=".8"/>',
    # 40 pin 41 pause 42 go on 43 robot 44 System Monitor 45 Jepa Kernel 46 devices 47 personalise 48 quick settings 49 memory
    40: P('M7 2.75h6M7.75 2.75v5.1L5.2 10.7a1 1 0 0 0 .75 1.67h8.1a1 1 0 0 0 .75-1.67l-2.55-2.85v-5.1M10 12.4v4.85'),
    41: R(4.75, 3.75, 3.5, 12.5, 1.25) + R(11.75, 3.75, 3.5, 12.5, 1.25),
    42: P('M5.75 4.6v10.8a1.1 1.1 0 0 0 1.67.94l8.75-5.4a1.1 1.1 0 0 0 0-1.88l-8.75-5.4a1.1 1.1 0 0 0-1.67.94z'),
    43: R(4.25, 6.25, 11.5, 9.5, 2.5) + P('M10 6.25v-2.5M2.25 10v2.5M17.75 10v2.5M8 13.25h4') + D(10, 3.2, 1.2) + D(7.6, 10, 1.1) + D(12.4, 10, 1.1),
    44: PULSE,
    45: R(5.25, 5.25, 9.5, 9.5, 2) + R(8.25, 8.25, 3.5, 3.5, .75)
        + P('M8 5.25v-2.5M12 5.25v-2.5M8 17.25v-2.5M12 17.25v-2.5M5.25 8h-2.5M5.25 12h-2.5M17.25 8h-2.5M17.25 12h-2.5'),
    46: P('M8.75 12.75h-4a2 2 0 0 1-2-2v-5a2 2 0 0 1 2-2h8.5a2 2 0 0 1 2 2M5.75 15.75h3') + R(11.75, 8.25, 5.5, 9, 1.5) + P('M14.25 14.75h.5'),
    47: P('M10 2.75a7.25 7.25 0 1 0 0 14.5c1.3 0 1.9-.95 1.5-2.05-.5-1.4.3-2.45 1.75-2.45h1.75c1.4 0 2.25-1 2.25-2.5 0-4.2-3.2-7.5-7.25-7.5z')
        + D(6.5, 10.6, 1.1) + D(7.7, 6.9, 1.1) + D(11.4, 6, 1.1) + D(14.1, 8.6, 1.1),
    48: P('M2.75 6.25h2.5M10.25 6.25h7M2.75 13.75h7M14.75 13.75h2.5') + C(7.75, 6.25, 2.25) + C(12.25, 13.75, 2.25),
    49: R(2.25, 5.75, 15.5, 7.5, 1.5) + P('M6 8.5v2M10 8.5v2M14 8.5v2M5.25 13.25v2.5M10 13.25v2.5M14.75 13.25v2.5'),
    # 50 drive 51 restart 52 tick 53 arrow 54 close 55 save 56 undo 57 copy 58 make small 59 make large
    50: P('M2.75 11.75l2.1-6.05a2 2 0 0 1 1.89-1.35h6.52a2 2 0 0 1 1.89 1.35l2.1 6.05') + R(2.75, 10.25, 14.5, 5.5, 1.75) + D(14, 13, 1.05),
    51:
        P('M16.25 10.25a6.25 6.25 0 1 1-1.95-4.53l1.95 1.83') + P('M16.25 3.5v4.05h-4.05'),
    52: P('M3.75 10.75l4 4 8.5-9'),
    53: P('M3.25 10h13.25M11 4.5l5.5 5.5-5.5 5.5'),
    54: P('M4.75 4.75l10.5 10.5M15.25 4.75l-10.5 10.5'),
    55: P('M10 2.75v9.5M6.25 8.5L10 12.25l3.75-3.75') + P(TRAY),
    56: P('M6.75 3.75l-3.5 3.5 3.5 3.5M3.25 7.25h8.5a4.75 4.75 0 0 1 0 9.5h-2.5'),
    57: COPY,
    58: P('M4.25 10h11.5'),
    59: R(4.25, 4.25, 11.5, 11.5, 2),
    # 75 paste 76 a panel beside the desktop 77 the case of the battery
    76: R(2.75, 3.75, 14.5, 12.5, 2.25) + P('M12.25 3.75v12.5'),
    77: CASE,
    # 78 cut 79 select all 81 clear
    78: C(5.75, 14.25, 2.5) + C(14.25, 14.25, 2.5) + P('M7.2 12.2l7.05-9.45M12.8 12.2L5.75 2.75'),
    79: P('M6.25 2.75h-1.5a2 2 0 0 0-2 2v1.5M13.75 2.75h1.5a2 2 0 0 1 2 2v1.5M6.25 17.25h-1.5a2 2 0 0 1-2-2v-1.5M13.75 17.25h1.5a2 2 0 0 0 2-2v-1.5')
        + R(6.25, 6.25, 7.5, 7.5, 1),
    # 80 a USB stick 82 sort 83 add 84 a list 85 86 back and on 91 zip: a box with a zip down its middle
    80: R(5.75, 7.25, 8.5, 10, 1.75) + P('M7.25 7.25v-4.5h5.5v4.5'),
    82: P('M3.25 5.25h13.5M3.25 10h9M3.25 14.75h4.5'),
    83: P('M10 3.75v12.5M3.75 10h12.5'),
    84: P('M3.25 5h.5M3.25 10h.5M3.25 15h.5M7.25 5h9.5M7.25 10h9.5M7.25 15h9.5'),
    86: P('M7.75 4.75L13 10l-5.25 5.25'),
    85: P('M12.25 4.75L7 10l5.25 5.25'),
    91: R(3.25, 4.25, 13.5, 12.5, 2) + P('M10 4.25v1.5M10 7.5v1.5') + R(8.4, 10.9, 3.2, 3.1, .8),
    81: P('M8.1 16.75l-4.3-4.3a1.5 1.5 0 0 1 0-2.1l6.6-6.6a1.5 1.5 0 0 1 2.1 0l4.3 4.3a1.5 1.5 0 0 1 0 2.1l-6.6 6.6zM8.1 16.75h8.65M7 7.15l6.4 6.4'),
    # 95 Task View
    95: R(2.75, 6.25, 10.75, 10.5, 2) + P('M6.5 3.25h8.25a2.5 2.5 0 0 1 2.5 2.5v7.75'),
}
ICONS[75] = ICONS[30]
# the apps in folders (pkg/) and the two that look after Windows programs, in the numbers of their 3D pictures (tools/icons3d/icons3.py)
ICONS.update({
    # 100 Solitaire 101 Spider 102 FreeCell 103 Hearts 104 Chess 105 Minesweeper 106 Mahjong 107 Games
    100: R(7.75, 3.75, 9, 13, 1.75) + P('M5 5.1l-1.2.35a1.5 1.5 0 0 0-1 1.85l2.3 8') + P('M12.25 7.25l2.25 3-2.25 3-2.25-3z'),
    101: C(10, 11, 3.75) + P('M10 7.25v-4.5M6.9 8.9L4 6.25v-2M13.1 8.9L16 6.25v-2M6.25 11h-3.5M13.75 11h3.5M7 13.3l-2.75 2.2v1.5M13 13.3l2.75 2.2v1.5'),
    102: ''.join(R(x, y, 6, 6, 1.25) for x in (2.75, 11.25) for y in (2.75, 11.25)),
    103: P('M10 16.75l-6.15-6.1a3.95 3.95 0 0 1 5.6-5.6l.55.55.55-.55a3.95 3.95 0 0 1 5.6 5.6z'),
    104: P('M5.25 16.75h9.5M6.75 14.25h7.1c.6-4.6.1-8.9-4.35-10.25l-.6-1.25-1.1 1.9-3.3 3.9a1.2 1.2 0 0 0 1.55 1.8l2.7-1.1c.2 2-2 2.6-2 5z'),
    105: C(9.25, 11, 5.25) + P('M13 7.25l2.75-2.75M9.25 3.75v2M2.25 11H4M4.1 5.9l1.4 1.4M9.25 16.25v1.5') + D(7.6, 9.4, .95),
    106: R(6.75, 2.75, 10, 12.5, 1.75) + P('M4.1 5.25a1.9 1.9 0 0 0-.85 1.6v8.4a2.25 2.25 0 0 0 2.25 2.25h6') + C(11.75, 7.25, 1.75) + P('M11.75 9v3.5'),
    107: P('M6.25 5.25h7.5a3.5 3.5 0 0 1 3.4 2.7l.85 4.6a2.05 2.05 0 0 1-3.6 1.6l-1.65-1.9h-5.5l-1.65 1.9a2.05 2.05 0 0 1-3.6-1.6l.85-4.6a3.5 3.5 0 0 1 3.4-2.7z') + P('M6.75 7.5v2.5M5.5 8.75H8') + D(13.25, 8.75, 1),
    # 108 Lantern 109 Program Check 110 Dictionary 111 Writer 112 Sheets 113 Slides 114 PDF Reader 115 Fonts 116 Sticky Notes
    108: P('M5 7.25h10l-2.5-2.5h-5zM5.75 7.25v7.5M14.25 7.25v7.5M4.75 17.25h10.5v-2.5H4.75zM8.25 4.5a1.75 1.75 0 0 1 3.5 0') + P('M10 9.25c1.6 1.6 1.6 3.25 0 3.25s-1.6-1.65 0-3.25z'),
    109: P('M8.75 15.25h-4a2 2 0 0 1-2-2v-7.5a2 2 0 0 1 2-2h10.5a2 2 0 0 1 2 2v2M2.75 7.25h14.5') + P('M14.25 9.75l3 1.1v2.4c0 2-1.4 3.4-3 4-1.6-.6-3-2-3-4v-2.4z'),
    110: P('M4.25 15.25V4.75a2 2 0 0 1 2-2h9.5v14.5h-9.5a2 2 0 0 1 0-4h9.5') + P('M7.75 6.25h4.5'),
    111: P('M10.75 2.75h-4.5a2 2 0 0 0-2 2v10.5a2 2 0 0 0 2 2h7.5a2 2 0 0 0 2-2v-2') + P('M7.25 6.75h2.5M7.25 10h1.5') + P('M10.25 13.25c.2-4.5 2.6-8.4 7-9.5.3 4.2-1.9 7.5-6 7.5'),
    112: R(2.75, 3.25, 14.5, 13.5, 2) + P('M2.75 7.75h14.5M7.25 7.75v9M7.25 12.25h10'),
    113: P('M2.25 3.25h15.5M3.75 3.25v8.5a1.5 1.5 0 0 0 1.5 1.5h9.5a1.5 1.5 0 0 0 1.5-1.5v-8.5M10 13.25l-3 4M10 13.25l3 4M7.25 10v-1.5M10 10V6.25M12.75 10V7.5'),
    114: P('M9.25 17.25h-3a2 2 0 0 1-2-2V4.75a2 2 0 0 1 2-2h4.67a2 2 0 0 1 1.42.58l2.83 2.83a2 2 0 0 1 .58 1.42v.9') + P('M7.25 8.25h3') + C(13.25, 12.25, 2.5) + P('M12 14.6v3l1.25-.9 1.25.9v-3'),
    115: P('M2.25 15.75L7 4.25l4.75 11.5M3.9 11.75h6.2') + C(15, 13.25, 2.5) + P('M17.5 10.75v5'),
    116: P('M4.75 3.25h10.5a1.5 1.5 0 0 1 1.5 1.5v7.5l-4.5 4.5h-7.5a1.5 1.5 0 0 1-1.5-1.5V4.75a1.5 1.5 0 0 1 1.5-1.5zM16.75 12.25h-3a1.5 1.5 0 0 0-1.5 1.5v3') + P('M6.75 7.25h6.5'),
    # 117 Video 118 Photos 119 Contacts 120 Reminders 121 Recorder 122 Backup 123 Paint 124 Zip 125 Sealed Box
    117: R(2.75, 8.25, 14.5, 8.5, 1.75) + P('M3 8L2.6 5.9l13.6-2.9.45 2.1zM6.4 5.1l1.7 1.8M10.9 4.15l1.7 1.8') + P('M8.75 10.75l3.25 1.75-3.25 1.75z'),
    118: R(5.75, 2.75, 11.5, 11.5, 1.75) + P('M14 17.25H5a2.25 2.25 0 0 1-2.25-2.25V6') + P('M6.5 13.4l3-3.1a1 1 0 0 1 1.45 0l3.6 3.7') + D(13.5, 6.5, 1.1),
    119: R(4.75, 2.75, 11.5, 14.5, 2) + P('M3 6.25h3M3 10h3M3 13.75h3') + C(11, 8.25, 1.75) + P('M8 13.75a3 3 0 0 1 6 0'),
    120: C(4.75, 5.25, 1.75) + C(4.75, 14.25, 1.75) + P('M9.25 5.25h8M9.25 14.25h8M9.25 9.75h5'),
    121: R(7.25, 2.25, 5.5, 9, 2.75) + P('M4.25 9a5.75 5.75 0 0 0 11.5 0M10 14.75v2.5M7.25 17.25h5.5'),
    122: R(2.75, 3.25, 14.5, 12.5, 2) + C(10, 9.5, 3) + P('M10 6.5v1M10 11.5v1M7 9.5h1M12 9.5h1M5.25 15.75v1.5M14.75 15.75v1.5'),
    123: P('M10 2.75a7.25 7.25 0 1 0 0 14.5c1.3 0 1.7-.95 1.3-1.85-.55-1.3.2-2.4 1.6-2.4h1.6a2.75 2.75 0 0 0 2.75-2.75c0-4.2-3.3-7.5-7.25-7.5z') + D(6.5, 10, 1) + D(8.25, 6.5, 1) + D(12.25, 6.75, 1),
    124: R(3.25, 6.75, 13.5, 10, 1.75) + P('M2.75 3.25h14.5v3.5H2.75z') + P('M10 9v1.5') + R(8.75, 11.75, 2.5, 2.5, .8),
    125: P('M2.75 3.25h14.5v3.5H2.75zM3.75 6.75v8a2 2 0 0 0 2 2h8.5a2 2 0 0 0 2-2v-8') + R(7.25, 11.25, 5.5, 3.5, .8) + P('M8.5 11.25v-.75a1.5 1.5 0 0 1 3 0v.75'),
})
# 60 take care: a triangle with a mark (78 is cut, in the menus and in Files)
ICONS[60] = P('M8.7 3.75a1.5 1.5 0 0 1 2.6 0l6 10.5a1.5 1.5 0 0 1-1.3 2.25H4a1.5 1.5 0 0 1-1.3-2.25z') + P('M10 7.75v4') + D(10, 14.1, 1)

def mask(body, s):
    """how much of each pixel of an s x s square the drawing covers, 0 to 255"""
    k = 8
    pen = max(PEN, 1.2 * 20 / s)                       # a thinner line than 1.2 px turns grey
    svg = ('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 20 20"><g fill="none" stroke="#fff" stroke-width="%s" '
           'stroke-linecap="round" stroke-linejoin="round">%s</g></svg>' % (pen, body))
    png = cairosvg.svg2png(bytestring=svg.encode(), output_width=s * k, output_height=s * k)
    a = np.asarray(Image.open(io.BytesIO(png)).convert('RGBA'))[..., 3].astype(np.uint32)
    return (a.reshape(s, k, s, k).sum((1, 3)) // (k * k)).astype(np.uint8)

def font(s, codes=144):
    """(records, bytes) as tools/mkassets.py wants them: for each glyph number its offset, w, h, x, y and width"""
    recs, out = [], b''
    for g in range(codes):
        if g not in ICONS:
            recs.append((len(out), 0, 0, 0, 0, 0)); continue
        m = mask(ICONS[g], s)
        ys, xs = np.nonzero(m)
        y0, y1, x0, x1 = ys.min(), ys.max() + 1, xs.min(), xs.max() + 1
        recs.append((len(out), int(x1 - x0), int(y1 - y0), int(x0), int(y0), s * 4))
        out += m[y0:y1, x0:x1].tobytes()
    return recs, out

if __name__ == '__main__':
    import sys
    show = [20, 40]
    n = 12
    rows = (len(ICONS) + n - 1) // n
    im = np.full((rows * 90, n * 90 + 0), 250, np.uint8)
    for i, (g, b) in enumerate(sorted(ICONS.items())):
        for s, dx, dy in ((40, 5, 20), (20, 55, 30)):
            m = mask(b, s).astype(int)
            y, x = i // n * 90 + dy, i % n * 90 + dx
            im[y:y + s, x:x + s] = 250 - m * 220 // 255
    Image.fromarray(im).resize((n * 180, rows * 180), 0).save(sys.argv[1])
