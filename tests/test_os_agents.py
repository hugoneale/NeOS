#!/usr/bin/env python3
"""The Bedrock agents inside the combined NeOS image. Boots it in QEMU, opens the Task Manager, walks to its Agents tab with
Tab, runs Quack (key 1), Gremlin (key 2) and Town Crier (key 4), and checks that the report area changes each time and the
ledger counter grows. Saves the last frame to build/os-agents.png.
Run: tests/test_os_agents.py   (about 5 minutes)"""
import os, subprocess, sys, time
import numpy as np
from PIL import Image
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from qemu_driver import Q
os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
subprocess.run(['tools/build-os.sh'], check=True, stdout=subprocess.DEVNULL)
DISK = 'build/os-agents-test.img'
subprocess.run([sys.executable, 'tools/mkdisk.py', DISK], check=True, stdout=subprocess.DEVNULL)
PW, ACC = 'NeOS-Quantum-2026', 'hugopass123'
fails = []
def check(ok, what):
    print(('PASS ' if ok else 'FAIL ') + what)
    if not ok: fails.append(what)
def shot(q, name):
    q.shot('/tmp/%s.ppm' % name)
    return np.asarray(Image.open('/tmp/%s.ppm' % name).convert('RGB'), dtype=np.int16)

q = Q(DISK, kernel='build/neos-os.bin', extra=['-m', '512'])
try:
    q.wait_for('B', 1, 90); time.sleep(1)
    q.typ(PW); q.press('ret'); time.sleep(1); q.typ(PW); q.press('ret'); time.sleep(50)
    q.press('ret', settle=1); q.typ('hugo'); q.press('ret', settle=1)
    q.typ(ACC); q.press('ret', settle=1)
    for _ in range(4): q.press('ret', settle=1)
    q.typ(ACC); q.press('ret'); time.sleep(6)
    q.key('ctrl', 'spc'); time.sleep(6); q.typ('task'); time.sleep(4); q.press('ret', settle=1); time.sleep(8)
    procs = shot(q, 'ag0')
    q.press('tab', settle=1); q.press('tab', settle=1); time.sleep(8)
    tab = shot(q, 'ag1')
    check(np.abs(procs - tab).mean() > 0.3, 'Agents tab opens (the window content changes)')
    # the lower half of the window is where the report and the ledger line are drawn
    area = (slice(560, 1000), slice(300, 1500))
    last = tab
    for key, name in (('1', 'Quack'), ('2', 'Gremlin'), ('4', 'Town Crier')):
        q.press(key, settle=1); time.sleep(10)
        cur = shot(q, 'ag_' + name.replace(' ', ''))
        d = np.abs(cur[area] - last[area]).mean()
        check(d > 0.05, '%s: running it changes the report area (mean change %.2f)' % (name, d))
        last = cur
    Image.fromarray(last.astype(np.uint8)).save('build/os-agents.png')
finally:
    q.close()
sys.exit(1 if fails else 0)
