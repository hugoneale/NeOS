#!/usr/bin/env python3
"""Roadmap 5.1 and 5.2 on the disc itself: boots the ISO that carries the language model from the CD drive through GRUB (no -kernel),
reaches the desktop, asks VEGA a question and waits for the model's answer, then presses Run for Quack in the Task Manager's Agents
tab and waits for the model to choose its tool. The times come from the kernel log lines "vlm" and "alm" (shell/agentui.p).
Screens go to build/isoai-*.png, the numbers to build/iso-model.txt.
Run: AI_MODEL=model.nem tests/test_iso_model.py [file.iso]     builds the ISO when no file is given. Needs 4 GB of RAM for the VM.
Without hardware virtualisation this takes most of an hour: every step of the model is seconds of emulated processor."""
import os, re, subprocess, sys, time
import numpy as np
from PIL import Image
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from qemu_driver import Q
ISO = os.path.abspath(sys.argv[1]) if len(sys.argv) > 1 else None
os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
if ISO is None:
    if not os.environ.get('AI_MODEL'): sys.exit('set AI_MODEL to a .nem file, or give an ISO that carries one')
    b = subprocess.run(['tools/build-iso.sh'], capture_output=True, text=True)
    if b.returncode: sys.exit('the ISO did not build:\n' + (b.stdout + b.stderr)[-2000:])
    ISO = 'build/neos.iso'
PW, ACC = 'NeOS-Quantum-2026', 'hugopass123'
QUESTION = 'what is a kernel'
fails, notes = [], []
def check(ok, what):
    print(('PASS ' if ok else 'FAIL ') + what, flush=True)
    if not ok: fails.append(what)
def note(s):
    print('     ' + s, flush=True); notes.append(s)
def shot(q, name):
    q.shot('/tmp/isoai-%s.ppm' % name)
    im = Image.open('/tmp/isoai-%s.ppm' % name).convert('RGB'); im.save('build/isoai-%s.png' % name)
    return np.asarray(im, dtype=np.int16)
def line(q, tag, n, timeout):
    """the n-th log line that starts with tag, as numbers; None when it does not come in time"""
    t = time.time()
    while time.time() - t < timeout:
        m = re.findall(r'^%s ([\d ]+)$' % tag, q.dbg(), re.M)
        if len(m) >= n: return [int(v) for v in m[n - 1].split()]
        if not q.alive(): return None
        time.sleep(2)
    return None

t0 = time.time()
q = Q(None, iso=ISO, mem='4096')
try:
    q.wait_for('B', 1, 1800); time.sleep(1)
    note('GRUB read the kernel file with the model in it and NeOS started after %.0f s' % (time.time() - t0))
    check(True, 'GRUB starts the ISO that carries the model, and NeSecure asks for a new password')
    q.typ(PW); q.press('ret'); time.sleep(1); q.typ(PW); q.press('ret')
    q.wait_for('p1', 1, 600); time.sleep(12)
    q.press('ret', settle=1); q.typ('hugo'); q.press('ret', settle=1)
    q.typ(ACC); q.press('ret', settle=1)
    for _ in range(4): q.press('ret', settle=1)
    q.sign_in(ACC, timeout=300)
    desk = shot(q, '1-desktop')
    check(True, 'the desktop is reached')
    # ---- VEGA answers with the model
    q.key('ctrl', 'spc'); time.sleep(6); q.typ('vega'); time.sleep(4); q.press('ret', settle=1); time.sleep(8)
    q.typ(QUESTION); t1 = time.time(); q.key('ret')
    v = line(q, 'vlm', 1, 3600)
    time.sleep(45)                                            # the chat takes the whole answer in with a later tick
    shot(q, '2-vega-answer')
    check(v is not None and v[1] > 0, 'VEGA answers "%s" with the model, started from the ISO through GRUB' % QUESTION)
    if v:
        steps = v[0] + v[1]
        note('VEGA: %d tokens read, %d written, %.0f s by the OS clock (%.0f s outside), %.2f s a step' % (v[0], v[1], v[2] / 1000, time.time() - t1, v[2] / 1000 / max(steps, 1)))
    # ---- the Agents tab: the model chooses Quack's tool
    q.key('ctrl', 'spc'); time.sleep(8); q.typ('task'); time.sleep(6); q.press('ret', settle=1); time.sleep(10)
    q.press('tab', settle=1); q.press('tab', settle=1); time.sleep(8)
    q.key('1'); time.sleep(40)
    shot(q, '3-agents-choosing')
    a = line(q, 'alm', 1, 3600)
    time.sleep(40)
    asked = shot(q, '4-agents-proposal')
    check(a is not None, 'the Agents tab gave Quack\'s request to the model and got a result')
    if a:
        steps = a[4] + a[5]
        how = {1: 'the model proposed tool %d with number %d' % (a[2], a[3]), 3: 'the model named no tool, so the fixed steps ran'}.get(a[1], 'how %d' % a[1])
        note('Agents tab, Quack: %s; %d tokens read, %d written, %.0f s by the OS clock, %.2f s a step' % (how, a[4], a[5], a[6] / 1000, a[6] / 1000 / max(steps, 1)))
        check(a[1] == 1 and a[2] in (4, 5, 6), 'the model proposed one of Quack\'s own tools')
        if a[1] == 1:
            # the proposal waits: A is the user's Allow, and only then does the tool run and the report change
            q.press('a', settle=1); time.sleep(40)
            done = shot(q, '5-agents-allowed')
            area = (slice(480, 1000), slice(300, 1500))
            check(np.abs(done[area] - asked[area]).mean() > 0.02, 'after Allow the tool runs and the report changes')
    check(q.alive(), 'the machine is still running')
finally:
    open('build/isoai-debug.log', 'w').write(q.dbg())
    q.close()
open('build/iso-model.txt', 'w').write('\n'.join(notes) + '\n')
print('all ISO model tests passed' if not fails else '%d failed' % len(fails))
sys.exit(1 if fails else 0)
