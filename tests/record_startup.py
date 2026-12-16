#!/usr/bin/env python3
"""Records just the Lava Lamp Liquid start-up at 1920x1080: from choosing NeOS in the boot menu, through the comet,
the abstract logo, the morph into glass and the pumped liquid loader, to the hand-off into the NeOS shell.
Frames are QEMU's own screendumps, captured first and encoded afterwards. QEMU's software CPU draws the 1080p
start-up at only a few frames a second, so this builds a copy whose start-up clock runs at a quarter speed
(NEOS_TS=27), captures that, and plays it back 4x faster: the same frames the real build draws, four times as many."""
import os, subprocess, sys, threading, time
from PIL import Image
sys.path.insert(0, os.path.dirname(__file__))
from qemu_driver import Q

OUT = sys.argv[1] if len(sys.argv) > 1 else 'build/neos-startup.mp4'
DISK = 'build/startup-disk.img'
subprocess.run(['tools/build-boot.sh'], check=True, stdout=subprocess.DEVNULL, env=dict(os.environ, NEOS_TS='27', OUT='build/neboot-slow.bin'))
subprocess.run([sys.executable, 'tools/mkdisk.py', DISK], check=True, stdout=subprocess.DEVNULL)
FRAMES = '/tmp/neos-startup-frames'
os.makedirs(FRAMES, exist_ok=True)
for f in os.listdir(FRAMES): os.remove(os.path.join(FRAMES, f))
q = Q(DISK, kernel='build/neboot-slow.bin')
q.wait_for('B', 1, 90)
q.typ('NeOS-Quantum-2026', 0.02); q.press('ret'); q.wait_for('C', 1, 30)
q.typ('NeOS-Quantum-2026', 0.02); q.press('ret'); q.wait_for('E', 1, 300); time.sleep(1.5)
stop = False; shots = []; t_start = time.time()
def grab():
    last = None
    while not stop:
        t = time.time() - t_start
        try:
            q.cmd('screendump', filename='/dev/shm/ns.ppm'); raw = Image.open('/dev/shm/ns.ppm').convert('RGB')
        except Exception:
            time.sleep(0.05); continue
        b = raw.tobytes()
        if b != last:
            p = os.path.join(FRAMES, '%05d.png' % len(shots)); raw.save(p, compress_level=1); shots.append((t, p)); last = b
        time.sleep(0.02)
th = threading.Thread(target=grab); th.start()
time.sleep(1.2)
q.press('ret'); q.wait_for('H', 1, 30)          # choose NeOS
time.sleep(46)                                   # the whole start-up at quarter speed, then the shell takes over
stop = True; th.join(); end = time.time() - t_start; q.close()
with open('/tmp/neos-startup-frames.txt', 'w') as f:
    for n, (t, p) in enumerate(shots):
        nxt = shots[n + 1][0] if n + 1 < len(shots) else end
        f.write("file '%s'\nduration %.4f\n" % (p, max(nxt - t, 0.001)))
    f.write("file '%s'\n" % shots[-1][1])
subprocess.run(['ffmpeg', '-loglevel', 'error', '-y', '-f', 'concat', '-safe', '0', '-i', '/tmp/neos-startup-frames.txt',
    '-vf', 'setpts=PTS/4,fps=30', '-c:v', 'libx264', '-preset', 'slow', '-crf', '15', '-pix_fmt', 'yuv420p', OUT], check=True)
print('wrote', OUT, round(end, 1), 's,', len(shots), 'distinct frames')
