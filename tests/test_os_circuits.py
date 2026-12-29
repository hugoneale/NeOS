#!/usr/bin/env python3
"""Circuits inside the combined NeOS image (roadmap C.1 to C.3). Boots it in QEMU and, from the Terminal, starts the check
circuit by name, gives the Coordinator a request in words that it places on the repair circuit, answers that circuit's gate
in the Task Manager's Circuits tab, gives a request the Coordinator cannot place (it must ask back and start nothing), and
makes a step's process fail (the circuit must stop instead of going on). The system marks each change of a circuit's state
on the debug console ('<' and a digit: 1 running, 2 waiting for the user, 3 waiting for words, 4 done, 5 stopped; '<?' when
the Coordinator asks back). Saves the Circuits tab at the gate to build/os-circuits.png.
Run: tests/test_os_circuits.py   (about 8 minutes without KVM)"""
import os, subprocess, sys, time
import numpy as np
from PIL import Image
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from qemu_driver import Q
os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
subprocess.run(['tools/build-os.sh'], check=True, stdout=subprocess.DEVNULL)
DISK = 'build/os-circuits-test.img'
subprocess.run([sys.executable, 'tools/mkdisk.py', DISK], check=True, stdout=subprocess.DEVNULL)
PW, ACC = 'NeOS-Quantum-2026', 'hugopass123'
fails = []
def check(ok, what):
    print(('PASS ' if ok else 'FAIL ') + what, flush=True)
    if not ok: fails.append(what)
def shot(q, name):
    q.shot('/tmp/%s.ppm' % name)
    return np.asarray(Image.open('/tmp/%s.ppm' % name).convert('RGB'), dtype=np.int16)
def marks(q, m): return q.dbg().count('<' + m)
def wait_k(q):
    try: q.wait_for('K', 1, 30); return True
    except TimeoutError: return False
def wait(q, m, n, t):
    end = time.time() + t
    while time.time() < end:
        if marks(q, m) >= n: return True
        time.sleep(0.5)
    return False

SER = 'build/os-circuits-serial.log'
if os.path.exists(SER): os.remove(SER)
def serial(): return open(SER, errors='replace').read() if os.path.exists(SER) else ''
q = Q(DISK, kernel='build/neos-os.bin', extra=['-netdev', 'user,id=n0', '-device', 'e1000,netdev=n0', '-serial', 'file:' + SER])
try:
    q.wait_for('B', 1, 90); time.sleep(1)
    q.typ(PW); q.press('ret'); time.sleep(1); q.typ(PW); q.press('ret'); time.sleep(50)
    q.press('ret', settle=1); q.typ('hugo'); q.press('ret', settle=1)
    q.typ(ACC); q.press('ret', settle=1)
    for _ in range(4): q.press('ret', settle=1)
    q.typ(ACC); q.press('ret'); time.sleep(6)
    q.key('ctrl', 'spc'); time.sleep(6); q.typ('terminal'); time.sleep(4); q.press('ret', settle=1); time.sleep(8)

    # 1. a circuit started by name runs to its end with no question
    q.typ('circuit check'); q.press('ret')
    check(wait(q, '1', 1, 30), 'circuit check: the circuit starts')
    check(wait(q, '4', 1, 240), 'circuit check: it runs to its end')
    check(marks(q, '2') == 0 and marks(q, '5') == 0, 'circuit check: it asked nothing and did not stop')

    # 2. a service is ended and left down, as the kernel leaves one that ends five times in a minute. A request in words is
    # placed by the rules on the repair circuit, which finds that service in the kernel's own table, stops at its gate and waits
    q.typ('services fail'); q.press('ret')
    check(wait_k(q), 'the network service was ended and left down')
    time.sleep(3)
    starts0 = serial().count('service started: net')
    q.typ('ask the machine crashed last night'); q.press('ret')
    check(wait(q, '1', 2, 30), 'ask: the Coordinator places a crash request and a circuit starts')
    check(marks(q, '?') == 0, 'ask: it did not ask back for a request its rules know')
    check(wait(q, '2', 1, 240), 'repair: the circuit reaches its gate and waits for the user')
    time.sleep(5)
    check(marks(q, '4') == 1 and marks(q, '5') == 0, 'repair: nothing goes on while the question is open')
    check(serial().count('service started: net') == starts0, 'repair: the service is still down while the question is open')

    # 3. the Circuits tab shows it; A answers the question there and the circuit goes on to its end
    q.key('ctrl', 'spc'); time.sleep(6); q.typ('task'); time.sleep(4); q.press('ret', settle=1); time.sleep(8)
    procs = shot(q, 'ci0')
    for _ in range(3): q.press('tab', settle=1)
    time.sleep(20)
    tab = shot(q, 'ci1')
    Image.fromarray(tab.astype(np.uint8)).save('build/os-circuits.png')
    check(np.abs(procs - tab).mean() > 0.3, 'the Circuits tab opens (the window content changes)')
    q.press('a', settle=1)
    check(wait(q, '4', 2, 240), 'repair: after Allow in the Circuits tab the circuit runs to its end')
    check(wait(q, 's', 1, 30), 'repair: the restart Wrench asked for was done by the kernel')
    time.sleep(3)
    check(serial().count('service started: net') == starts0 + 1, 'repair: the network service runs again, started once')
    time.sleep(15)
    done = shot(q, 'ci2')
    Image.fromarray(done.astype(np.uint8)).save('build/os-circuits-done.png')
    check(np.abs(done - tab).mean() > 0.02, 'the diagram changes once the circuit is done')

    # 4. a request the rules do not know: typed into the tab's own field, the Coordinator asks back and starts nothing
    n1 = marks(q, '1')
    q.typ('paint the fence blue'); q.press('ret')
    check(wait(q, '?', 1, 30), 'an unknown request: the Coordinator asks which job was meant')
    time.sleep(4)
    check(marks(q, '1') == n1, 'an unknown request: no circuit starts')
    q.press('0', settle=1); time.sleep(2)
    check(marks(q, '1') == n1, 'answering "none of these" starts nothing')

    # 5. started from the tab: Enter with nothing typed starts the job picked in the list (the first one, the brief)
    q.press('ret', settle=1)
    check(wait(q, '1', n1 + 1, 30), 'Enter in the Circuits tab starts the picked circuit')
    n4 = marks(q, '4') + marks(q, '5')
    end = time.time() + 240
    while time.time() < end and marks(q, '4') + marks(q, '5') + (1 if marks(q, '2') > 1 else 0) == n4: time.sleep(0.5)
    if marks(q, '2') > 1: q.press('a', settle=1)
    check(wait(q, '4', 3, 240), 'that circuit runs to its end')
    check(q.alive(), 'the system is still running')

    # 6. what the agents did is kept: after a restart the ledger on the sealed drive is taken up and this run links on to it
    q.key('meta_l', 't'); time.sleep(4); q.press('esc', settle=1)
    q.typ('restart'); q.press('ret')
    end = time.time() + 90
    while time.time() < end and q.alive(): time.sleep(1)
    check(not q.alive(), 'the system restarts when asked')
finally:
    q.close()
q = Q(DISK, kernel='build/neos-os.bin', extra=['-netdev', 'user,id=n0', '-device', 'e1000,netdev=n0'])
try:
    q.wait_for('A', 1, 90); time.sleep(1)
    q.typ(PW); q.press('ret'); time.sleep(50)
    q.sign_in(ACC)
    check(wait(q, 'L', 1, 90), 'after the restart the kept ledger checks and is taken up')
    check(marks(q, 'D') == 0 and marks(q, 'N') == 0, 'it was not set aside and not left out')
    q.key('meta_l', 't'); time.sleep(4); q.press('esc', settle=1)
    q.typ('circuit log'); q.press('ret'); time.sleep(6)
    Image.fromarray(shot(q, 'ci3').astype(np.uint8)).save('build/os-circuits-log.png')
    q.typ('circuit brief'); q.press('ret')
    check(wait(q, '4', 1, 240), 'a circuit runs in the new run')
    check(q.alive(), 'the system is still running')
finally:
    q.close()
sys.exit(1 if fails else 0)
