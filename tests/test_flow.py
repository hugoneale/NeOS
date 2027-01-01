#!/usr/bin/env python3
"""The films of arriving and leaving (shell/flow.p, docs/MOTION.md) in the Linux simulator, on real frames:
  - start-up begins in the dark, the light comes in from the left along the glass, and it ends on exactly the sign-in screen
    that is drawn without it,
  - sign in: the desktop arrives through frames in between and settles,
  - lock: the desktop is still there for a moment, then the sign-in screen, and the film ends,
  - shut down and restart: the screen ends black with no pointer, and only then is the host asked for the power
    (4.5 s after the start for off, 3.5 s for restart: the lengths of their sounds).
The simulator's clock is 33 ms per tick, so the run is the same every time.   Run: tests/test_flow.py"""
import os, subprocess, sys
import numpy as np
from PIL import Image
os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
subprocess.run(['tools/build_sim.sh'], check=True, stdout=subprocess.DEVNULL)
HEAD = open('tests/script_wm.txt').read().splitlines()[:13]      # setup, login, desktop
LOGIN = HEAD[:10]                                                # setup done, the sign-in screen shows
fails, ok = [], 0
def check(name, cond, note=''):
    global ok
    print(('PASS ' if cond else 'FAIL ') + name + (' (' + note + ')' if note else ''))
    if cond: ok += 1
    else: fails.append(name)
def run(script):
    sc = '\n'.join(script) + '\n'
    r = subprocess.run(['./build/neos-sim'], input=open('build/assets.bin', 'rb').read() + sc.encode(), capture_output=True)
    d, sz, i, out = r.stdout, 17 + 1920 * 1080 * 3, 0, []
    while i + sz <= len(d):
        out.append(np.asarray(Image.frombytes('RGB', (1920, 1080), d[i + 17:i + sz]), dtype=np.int16)[::4, ::4]); i += sz
    return out, r.returncode, r.stderr.decode(errors='replace')
def dist(a, b): return float(np.abs(a - b).mean())
def at(ms): return ['R'] * (ms // 33 - 1) + ['S']                # a frame ms after the one before, every frame between drawn as a host draws it
def click(x, y): return ['R', 'M %d %d' % (x, y), 'R', 'D %d %d' % (x, y), 'U %d %d' % (x, y)]
POWER = click(1688, 34) + ['T'] * 12                             # the power menu of the top bar; its entries:
LOCK, RESTART, OFF = click(1560, 96), click(1560, 167), click(1560, 199)

# ---- start-up, on a machine that has an account
shots = ['S'] + at(600) + at(1500) + at(900) + at(1500) + at(2500)      # 0, 0.6, 2.1, 3.0, 4.5 and 7 s
film, rc, _ = run(LOGIN + ['T'] * 40 + ['B'] + shots)
plain, _, _ = run(LOGIN + ['T'] * 40 + shots)
check('start-up: begins in the dark', film[0].mean() < 2, 'mean %.1f of 255' % film[0].mean())
check('start-up: the room comes out of the dark', 2 < film[1].mean() < film[2].mean() < film[4].mean())
l, r = film[2][:, :120].mean(), film[2][:, 360:].mean()
check('start-up: the light comes in from the left', l > r + 30, 'left %.0f, right %.0f at 2.1 s' % (l, r))
mid = (slice(110, 160), slice(180, 300))
check('start-up: the NeOS plate stands in the middle while the light comes', dist(film[3][mid], plain[3][mid]) > 6)
# the soda (shell/pour.p): red in the glass at the left of the screen. At 2.1 s it has not come, at the end it is there
def red(f): x = f[60:200, 20:200]; return float((x[..., 0] - x[..., 2]).mean())
check('start-up: the glass is empty before the soda runs in', red(film[2]) < red(plain[2]) - 3, 'red %.1f, with soda %.1f' % (red(film[2]), red(plain[2])))
side = (slice(0, 270), slice(350, 480))
check('start-up: the sign-in panel is not there yet at 3 s', dist(film[3][side], plain[3][side]) > 4)
# the background lives on: the soda that has just run in is still finding its level, so it is not the same to the bit
check('start-up: ends on the sign-in screen as it is drawn without it', dist(film[5], plain[5]) < 1.5, 'distance %.4f' % dist(film[5], plain[5]))

# ---- sign in: the fade from the sign-in screen, then bars and windows arrive
STILL = ['P 42 1'] + HEAD[:7] + ['K 49 0'] + HEAD[7:]                          # key 1 on the guide's look page stops the live background
fr, _, _ = run(['S'] + STILL + ['S'] + at(100) + at(200) + at(300) + at(1200) + at(600))
d = [dist(x, fr[-1]) for x in fr[1:]]
check('sign in: arrives through frames in between', d[0] > d[1] > d[2] > d[3] > 0, ' '.join('%.2f' % x for x in d))
check('sign in: settles', d[-2] == 0)

# ---- lock
_, rc, err = run(STILL + ['T'] * 60 + POWER + LOCK + ['E 9 0 2', 'E 31 0 3'] + ['T'] * 12 + ['E 9 0 1'] + ['T'] * 40 + ['E 31 0 0'])
check('lock: the desktop sinks away, then the sign-in screen, then the film is over', rc == 0, err.strip()[-120:])
fr, _, _ = run(STILL + ['T'] * 60 + ['S'] + POWER + LOCK + ['S'] + at(130) + at(1500) + at(600))
check('lock: the desktop is still on the screen in the first frames', dist(fr[1], fr[0]) < dist(fr[1], fr[-1]))
check('lock: settles on the sign-in screen (only its live background moves)', dist(fr[-1], fr[-2]) < 0.5 and dist(fr[-1], fr[0]) > 5, '%.3f between the last two, %.1f from the desktop' % (dist(fr[-1], fr[-2]), dist(fr[-1], fr[0])))

# ---- shut down and restart, from the desktop
for name, pick, ms, ask in (('shut down', OFF, 4500, 2), ('restart', RESTART, 3500, 1)):
    before, after = (ms - 200) // 33, 400 // 33
    fr, rc, err = run(STILL + ['T'] * 60 + POWER + pick + ['E 30 0 0'] + at(1000) + ['T'] * (before - 30) + ['E 30 0 0', 'S'] + ['T'] * after + ['E 30 0 %d' % ask, 'S'])
    check(name + ': the host is asked only when the film and its sound are over', rc == 0, err.strip()[-120:])
    check(name + ': the room is still lit a second in, with the plate', fr[0].mean() > 120 and dist(fr[0][mid], fr[1][mid]) > 100)
    check(name + ': ends black, with no pointer', fr[1].max() == 0 and fr[2].max() == 0)

# ---- power off from the sign-in screen
fr, rc, err = run(LOGIN + ['T'] * 40 + ['S'] + click(1870, 46) + ['T'] * 6 + click(1780, 154) + at(300) + ['T'] * 135 + ['E 30 0 2', 'S'])
check('sign-in screen: Power off plays the same film', rc == 0 and fr[2].max() == 0 and 0 < dist(fr[1], fr[0]), err.strip()[-120:])

print(f'flow: {ok} checks passed' if not fails else f'FAILED: {fails}')
sys.exit(1 if fails else 0)
