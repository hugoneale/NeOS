#!/usr/bin/env python3
"""Living colour in the booted system (apps/alive.p, docs/LOOK.md): the colours of the desktop follow the sound the kernel's
mixer plays. Boots the NeOS image with a sound card and `sndtest`, which plays every sound of NeOS in turn once the desktop
shows, photographs the screen four times a second and measures how full in colour the wallpaper is: it has to rise while a
sound plays and be at rest between two sounds and after the last.
Run: tests/test_alive_os.py   (about 4 minutes; QEMU, numpy and Pillow needed)"""
import os, re, subprocess, sys, time
import numpy as np
from PIL import Image
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from qemu_driver import Q
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
os.chdir(ROOT)
if '--built' not in sys.argv: subprocess.run(['tools/build-os.sh'], check=True, stdout=subprocess.DEVNULL)
DISK = 'build/alive-test.img'
subprocess.run([sys.executable, 'tools/mkdisk.py', DISK], check=True, stdout=subprocess.DEVNULL)
EX = ['-device', 'intel-hda', '-device', 'hda-output,audiodev=snd0', '-audiodev', 'wav,id=snd0,path=build/alive-test.wav,out.frequency=44100',
      '-append', 'sndtest']
PW, ACC = 'NeOS-Quantum-2026', 'hugopass123'
fails = []
def check(ok, what):
    print(('PASS ' if ok else 'FAIL ') + what)
    if not ok: fails.append(what)
def chroma(path):
    """how colourful the wallpaper is where no window, bar or tile stands: on the right, under the tiles (one of them shows a picture
    that changes by itself)"""
    w = np.asarray(Image.open(path).convert('RGB'), dtype=float)[640:960, 1320:1900]
    ch = w.max(2) - w.min(2)
    m = ch > 24
    sat = float((ch[m] / w.max(2)[m]).mean() * 100) if m.sum() > 1000 else 0.0
    return float(ch.mean()), sat

q = Q(DISK, kernel='build/neos-os.bin', extra=EX)
series = []                                             # (cues played so far, sounding now, chroma)
try:
    q.wait_for('B', 1, 90); time.sleep(1)
    q.typ(PW); q.press('ret'); time.sleep(1); q.typ(PW); q.press('ret')
    q.wait_for('p1', 1, 120); time.sleep(12)
    q.press('ret', settle=1); q.typ('hugo'); q.press('ret', settle=1)
    q.typ(ACC); q.press('ret', settle=1)
    for _ in range(4): q.press('ret', settle=1)
    q.sign_in(ACC)
    end = time.time() + 400
    done = 0
    while time.time() < end:
        log = q.dbg()
        n = len(re.findall(r'snd1\.\d\d', log))
        q.shot('/dev/shm/alive-os.ppm')
        try: series.append((n,) + chroma('/dev/shm/alive-os.ppm'))
        except Exception: pass
        if 'snd1.15' in log:
            done += 1
            if done > 40: break                         # ten seconds after the last sound began
        time.sleep(0.25)
finally:
    open('build/alive-test.log', 'w').write(q.dbg())
    q.close()

open('build/alive-test.txt', 'w').write('\n'.join('%d %.2f %.2f' % x for x in series))
c = np.array([x[1] for x in series]); n = np.array([x[0] for x in series])
check(len(series) > 60 and n.max() == 17, 'the desktop showed and all sounds played (%d pictures, %d sounds)' % (len(series), n.max()))
rest = float(np.percentile(c, 10)); top = float(c.max())
check(top > rest * 1.12, 'the wallpaper is fuller in colour while NeOS sounds: %.1f at rest, %.1f at the most' % (rest, top))
# each of the five pieces lifts the colours: the start-up film and signing in play two sounds, then `sndtest` plays all, the pieces first
lifted = sum(1 for k in range(3, 8) if (n == k).any() and c[n == k].max() > rest * 1.08)
check(lifted == 5, 'each of the five pieces lifts the colours (%d of 5)' % lifted)
tail = c[-8:]
check(len(tail) and abs(float(tail.mean()) - rest) < rest * 0.04, 'after the last sound the colours are at rest again (%.1f against %.1f)' % (float(tail.mean()) if len(tail) else 0, rest))
print('%d failed' % len(fails) if fails else 'all passed')
sys.exit(1 if fails else 0)
