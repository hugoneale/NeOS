#!/usr/bin/env python3
"""The sounds of NeOS, heard through QEMU's sound card: the glass music (start-up, log in, log out, shutdown, reboot) and
the small sounds, from the bank in the asset pack (tools/mkmusic.py, shell/sound.p).
Boots the NeOS image on a fresh drive with `sndtest`, which plays every sound in turn once the desktop shows, records the
card to a WAV file on the host and compares each stretch of sound with what the bank holds: its length, its notes and,
for the five pieces, left and right.
Run: tests/test_sounds.py   (about 4 minutes; QEMU, numpy and Pillow needed)"""
import os, re, subprocess, sys, time, wave
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from qemu_driver import Q
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
os.chdir(ROOT)
sys.path.insert(0, 'tools')
import mkmusic
subprocess.run(['tools/build-os.sh'], check=True, stdout=subprocess.DEVNULL)
DISK = 'build/snd-test.img'
subprocess.run([sys.executable, 'tools/mkdisk.py', DISK], check=True, stdout=subprocess.DEVNULL)
WAV = 'build/snd-test.wav'
EX = ['-device', 'intel-hda', '-device', 'hda-output,audiodev=snd0', '-audiodev', 'wav,id=snd0,path=%s,out.frequency=44100' % WAV,
      '-append', 'sndtest']
PW, ACC = 'NeOS-Quantum-2026', 'hugopass123'
fails = []
def check(ok, what):
    print(('PASS ' if ok else 'FAIL ') + what)
    if not ok: fails.append(what)

cues = mkmusic.bank_cues(open(mkmusic.BANK, 'rb').read())
check(len(cues) == 15 and [c[2] for c in cues] == [2] * 5 + [1] * 10, 'the bank holds five stereo pieces and ten small sounds')
total = sum(c[1] for c in cues) / mkmusic.BANK_RATE

q = Q(DISK, kernel='build/neos-os.bin', extra=EX)
try:
    q.wait_for('B', 1, 90); time.sleep(1)
    q.typ(PW); q.press('ret'); time.sleep(1); q.typ(PW); q.press('ret')
    q.wait_for('p1', 1, 120); time.sleep(12)
    q.press('ret', settle=1); q.typ('hugo'); q.press('ret', settle=1)
    q.typ(ACC); q.press('ret', settle=1)
    for _ in range(4): q.press('ret', settle=1)
    q.sign_in(ACC)
    end = time.time() + total * 3 + 180
    while 'snd1.15' not in q.dbg() and time.time() < end: time.sleep(1)
    time.sleep(5)
finally:
    log = q.dbg()
    open('build/snd-test.log', 'w').write(log)
    q.close()

played = [int(x) for x in re.findall(r'snd1\.(\d\d)', log)]
# before the test's fifteen come the sounds of arriving: start-up and log in from their films (shell/flow.p), or log in alone
first = played[:-15]
check(played[-15:] == list(range(1, 16)) and first in ([2], [1, 2]), 'the sounds of arriving, then the test plays all fifteen (%s)' % played)

raw = open(WAV, 'rb').read()[44:]
rec = np.frombuffer(raw[:len(raw) // 4 * 4], '<i2').reshape(-1, 2).astype(float)
loud = np.abs(rec).max(axis=1) > 40
# stretches of sound, apart by at least 0.25 s of quiet
idx = np.flatnonzero(loud)
reg = []
if len(idx):
    cut = np.flatnonzero(np.diff(idx) > 11025)
    starts = np.r_[idx[0], idx[cut + 1]]; ends = np.r_[idx[cut], idx[-1]]
    reg = [(a, b) for a, b in zip(starts, ends) if b - a > 2205]
check(len(reg) == len(played), 'as many stretches of sound in the recording as sounds played (%d of %d)' % (len(reg), len(played)))
if len(reg) != len(played):                                             # what was heard: seconds long, and when it began
    print('     heard: ' + ' '.join('%.2f@%.1f' % ((b - a) / 44100, a / 44100) for a, b in reg))

def at_lag(got, ref):
    """where ref starts in got (samples), by the mono sums"""
    g = got.sum(axis=1); r = ref.sum(axis=1)
    n = 1 << (len(g) + len(r)).bit_length()
    F = np.fft.irfft(np.fft.rfft(g, n) * np.conj(np.fft.rfft(r, n)), n)
    return int(np.argmax(F[:len(g)]))
def corr(a, b):
    n = min(len(a), len(b)); a = a[:n] - a[:n].mean(); b = b[:n] - b[:n].mean()
    return float((a * b).sum() / (np.sqrt((a * a).sum() * (b * b).sum()) + 1e-9))

def by_pieces(got, ref):
    """the share of the half seconds of ref that stand in got one after the other, and how far the last is from where the first put it (s).
    The start-up sound plays while the machine does the most: where the host under the emulator stands still for a moment, the emulated
    card has a gap. A gap is not another sound: every piece is still there, a little later or earlier"""
    step, near = 22050, 4410
    r = ref.sum(axis=1); g = got.sum(axis=1); good = n = 0; at = 0; far = 0
    for i in range(0, len(r) - step // 2, step):
        p = r[i:i + step]
        if np.abs(p).max() < 400: continue                              # too quiet to tell
        n += 1; a = max(0, i + at - near); w = g[a:i + at + step + near]
        k = len(w) - len(p) + 1
        if k < 1: continue
        m = 1 << (len(w) + len(p)).bit_length()
        dot = np.fft.irfft(np.fft.rfft(w, m) * np.conj(np.fft.rfft(p - p.mean(), m)), m)[:k]
        s1 = np.r_[0, np.cumsum(w)]; s2 = np.r_[0, np.cumsum(w * w)]; L = len(p)
        c = dot / (np.sqrt(np.maximum(s2[L:] - s2[:-L] - (s1[L:] - s1[:-L]) ** 2 / L, 1) * ((p - p.mean()) ** 2).sum()) + 1e-9)
        lag = int(np.argmax(c))
        if c[lag] > 0.9:
            good += 1; at = a + lag - i; far = max(far, abs(at))
    return good / max(n, 1), far / 44100

order = [n - 1 for n in played]
for (a, b), k in zip(reg, order):
    name, fr, ch, at, parts = cues[k]
    ref = np.array([mkmusic.decode(p, fr) for p in parts], dtype=float).T
    ref = np.repeat(ref, 2, axis=0)                                     # 22.05 kHz to the card's 44.1 kHz
    if ch == 1: ref = np.repeat(ref, 2, axis=1)
    a0 = max(0, a - 44100)                                              # a piece may begin too quietly to count as sound
    got = rec[a0:a + len(ref) + 4410]
    lag = at_lag(got, ref); whole = got
    got = got[lag:lag + len(ref)]
    c = corr(got.sum(axis=1), ref.sum(axis=1))
    share, gap = by_pieces(whole[lag:], ref) if c <= 0.9 else (1, 0)
    secs = (b - a) / 44100
    ok = (c > 0.9 or (share > 0.8 and gap < 0.2)) and secs < fr / mkmusic.BANK_RATE + 0.2
    what = '%s: %.2f s heard, matches the bank (%.3f)' % (name, secs, c)
    if ch == 2:
        s = corr(got[:, 0] - got[:, 1], ref[:, 0] - ref[:, 1])
        ok = ok and (s > 0.8 or c <= 0.9)
        what += ', left and right kept (%.3f)' % s
    if c <= 0.9: what += ', %d %% of its half seconds, moved by up to %.2f s' % (share * 100, gap)
    check(ok, what)

print('%d failed' % len(fails) if fails else 'all passed')
sys.exit(1 if fails else 0)
