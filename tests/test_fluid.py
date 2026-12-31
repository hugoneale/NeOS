#!/usr/bin/env python3
"""The lava of shell/fluid.p on its own: started from drops of three kinds and left to run for 10 minutes of the desktop's time.
  - not a bit of lava or of its volume is lost or made; nothing grows without end
  - the flow squeezes nothing: what enters a cell leaves it
  - it never comes to rest, and never repeats the picture it had
  - hot lava rises and cold lava sinks; the walls hold
  - one step is quick enough for a processor to do 20 a second beside everything else
Run: tests/test_fluid.py        Needs numpy."""
import os, sys, time
import numpy as np
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__))); sys.path.insert(0, os.path.join(ROOT, 'tools'))
import fluid
bad = 0
def check(name, ok, note=''):
    global bad; bad += not ok; print(('PASS ' if ok else 'FAIL ') + name + (' (%s)' % note if note else ''), flush=True)

data = open(os.path.join(ROOT, 'assets', 'knot.bin'), 'rb').read(); at = np.frombuffer(data, '<u4', 10)
pull = np.frombuffer(data, '<i2', 4096, at[1]).reshape(1024, 4); prog = fluid.build('/tmp/neos-lava-%d' % os.getpid()); STEPS, PART = 12000, 400
cells = lambda a: a[:, :, 1:33].astype(np.int64)
try:
    first = fluid.drops(pull)        # the first start: drops as tools/fluid.py lays them (assets/knot.bin no longer carries a first moment of lava)
    l = fluid.Lava(prog, pull, *first); t = time.time(); l.run(300); t = (time.time() - t) / 300 * 1000
    check('a step of both tubes is quick', t < 12, '%.1f ms' % t)
    p = l.picture(); th = p[..., 2].astype(int) * 256 + p[..., 1]
    check('the shown thickness is lava and clear liquid, nothing else', th.max() < 1.15 * 16384 and (th > 14000).mean() > .15 and (th < 3000).mean() > .15, 'most %.2f' % (th.max() / 16384)); l.close()
    for seed in (0, 1, 2):
        a = first
        if seed: a = fluid.drops(pull, seed, 5 + 2 * seed)
        l = fluid.Lava(prog, pull, *a); f = l.run(1); mass = cells(f['lava']).sum((1, 2)); old = [cells(f['lava']) / 65536]; least, high, low, lift = 9, 0, 0, []; ok = True; near = 9
        for _ in range(STEPS // PART):
            f = l.run(PART); a = cells(f['lava']); ok &= bool((a.sum((1, 2)) == mass).all()); a = a / 65536; high, low = max(high, a.max()), min(low, a.min())
            least = min(least, float(np.abs(a - old[-1]).mean((1, 2)).min())); near = min([near] + [float(np.abs(a - b).mean()) for b in old[:-1]]); old.append(a)
            # speed along the tube, times the pull there: above 0 for what goes down
            y = f['stream'].astype(float); u = (y[:, :, 1:33] - y[:, :, 0:32]) / 65536; u = u - u.mean(2, keepdims=True); g = pull[:, 0].reshape(2, 512, 1) / 4096; w = cells(f['warmth']) / 65536
            sink = u * g * (a > .7); lift.append((sink[w > .65].mean(), sink[w < .35].mean()))
        l.close(); lift = np.mean(lift, 0); n = 'start %d' % seed
        check(n + ': the amount of lava is the same to the last bit', ok)
        check(n + ': steady for %d steps' % STEPS, high < 1.3 and low > -.2, '%.2f..%.2f' % (low, high))
        check(n + ': never at rest', least > .02, 'least change in %d steps %.3f' % (PART, least)); check(n + ': never the same picture twice', near > .02, 'closest two %.3f' % near)
        check(n + ': warm lava rises and cold lava sinks', lift[0] < 0 < lift[1], 'down %.4f and %.4f cells a step' % tuple(lift))
        div = np.abs(f['stream'][:, :, 0]).max(); check(n + ': nothing goes through the glass', len(np.unique(f['stream'][0, :, 32])) <= 8 and div <= 8, '')
finally: os.remove(prog)
print('ALL PASS' if not bad else '%d FAILED' % bad); sys.exit(bool(bad))
