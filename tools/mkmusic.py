#!/usr/bin/env python3
"""The NeOS glass music, made from maths alone (numpy; no samples, no recordings).

Every sound is a sum of sines that behave like glass:
  strike  a tapped glass: the ring modes of a wine glass (close to 1, 2.32, 4.25, 6.63, 9.38 times the note), each mode
          split into two sines a fraction of a hertz apart, as real glass is never perfectly round; high modes die first
  bow     a wet finger on a rim (glass harmonica): slow to speak, almost a pure tone, the split pair set left and right
          so the beat drifts across the room
  deep    the floor under it: a sine an octave or two down with enough second and third harmonic to be heard on
          small speakers
and the room is a made-up hall: decaying noise, darker as it dies, convolved with the dry sound.

All pitches are in just intonation on D flat (pure thirds and fifths, which is what makes glass chords glow).

  tools/mkmusic.py OUTDIR             writes every piece as 44.1 kHz 16-bit stereo WAV, for listening
  tools/mkmusic.py --pack [FILE]      writes the sound bank NeOS carries (default assets/audio/neos-sounds.bin); it is
                                      committed, so a build needs no synthesis. tools/mkassets.py puts it in the asset pack
  tools/mkmusic.py --decode OUTDIR    what NeOS will play, unpacked from the bank, as WAV: for listening and for tests

The bank (little endian): 'NEOSSND1', u32 count, u32 rate; at 16 the 89 step sizes of IMA ADPCM as u32; at 384 one
16-byte record a cue: u32 where its data starts in the bank, u32 frames, u32 channels, u32 where its first sample goes
in the unpacked PCM (in samples); then the data, 4 bits a sample at 22.05 kHz, a stereo cue as its left channel followed
by its right. The five pieces are stereo, the small sounds mono. Cue numbers (shell/pstbump.p) are places in PIECES + 1.
"""
import sys, os, wave
import numpy as np

SR = 44100
TONIC = 277.1826  # D flat 4
JI = {'Db': 1.0, 'Eb': 9 / 8, 'F': 5 / 4, 'Gb': 4 / 3, 'Ab': 3 / 2, 'Bb': 5 / 3, 'C': 15 / 8,
      'E': 6 / 5, 'A': 8 / 5, 'B': 16 / 9, 'G': 45 / 32, 'D': 16 / 15}

def hz(name):
    """'Ab5' -> frequency. Octaves change at D flat here, so Db4..C5 is octave 4."""
    return TONIC * JI[name[:-1]] * 2.0 ** (int(name[-1]) - 4)

MODES = [1.0, 2.32, 4.25, 6.63, 9.38]

class Mix:
    def __init__(self, seconds, seed=1):
        self.n = int(seconds * SR)
        self.dry = np.zeros((2, self.n + SR))      # goes to the output and the hall
        self.rng = np.random.default_rng(seed)

    def put(self, t, sig, pan=0.0, amp=1.0):
        """sig mono (n) or stereo (2, n); pan -1..1 equal power"""
        i = int(round(t * SR))
        if sig.ndim == 1:
            a = (pan + 1) * np.pi / 4
            sig = np.stack([sig * np.cos(a), sig * np.sin(a)])
        if i < 0:
            sig = sig[:, -i:]; i = 0
        m = min(sig.shape[1], self.dry.shape[1] - i)
        if m > 0:
            self.dry[:, i:i + m] += amp * sig[:, :m]

    # a tapped glass
    def strike(self, t, note, amp=1.0, pan=0.0, ring=1.0, bright=1.0, reverse=False):
        f = hz(note) if isinstance(note, str) else note
        base = 2.6 * ring * (440.0 / f) ** 0.35            # seconds for the note itself to fall 60 dB
        dur = min(base * 1.1, 7.0)
        n = int(dur * SR)
        x = np.arange(n) / SR
        out = np.zeros((2, n))
        t60 = [base, base * 0.34, base * 0.18, base * 0.10, base * 0.06]
        lev = [1.0, 0.34 * bright, 0.18 * bright, 0.09 * bright, 0.045 * bright]
        for k, r in enumerate(MODES):
            fk = f * r
            if fk > 16000:
                continue
            split = 0.35 + 0.25 * k                         # hertz between the two halves of the mode
            env = np.exp(-6.91 * x / t60[k]) * lev[k]
            ph = self.rng.uniform(0, 2 * np.pi, 2)
            out[0] += env * np.sin(2 * np.pi * (fk - split / 2) * x + ph[0])
            out[1] += env * np.sin(2 * np.pi * (fk + split / 2) * x + ph[1])
        # a little of the true octave, as a struck bowl has: this is what keeps it warm rather than bell-like
        out += 0.10 * np.exp(-6.91 * x / (base * 0.5)) * np.sin(2 * np.pi * 2 * f * x)
        # the tap itself: 6 ms of band noise
        m = int(0.006 * SR)
        tap = self.rng.standard_normal(m) * np.hanning(m)
        tap = np.diff(tap, prepend=0.0)
        out[:, :m] += 0.05 * bright * tap
        a = int(0.0025 * SR)
        out[:, :a] *= 0.5 - 0.5 * np.cos(np.pi * np.arange(a) / a)
        out *= 0.5
        # stereo: the two halves lean apart, the whole note sits at pan
        mid = (out[0] + out[1]) * 0.5
        side = (out[0] - out[1]) * 0.5
        ang = (pan + 1) * np.pi / 4
        st = np.stack([mid * np.cos(ang) * 1.414 + 0.6 * side, mid * np.sin(ang) * 1.414 - 0.6 * side])
        if reverse:
            st = st[:, ::-1] * np.linspace(0, 1, n) ** 1.5
            self.put(t - dur, st, amp=amp)
        else:
            self.put(t, st, amp=amp)

    # a wet finger on a rim
    def bow(self, t, note, dur, amp=1.0, attack=0.8, release=1.2, beat=0.7, air=0.0, pan=0.0):
        f = hz(note) if isinstance(note, str) else note
        n = int((dur + release) * SR)
        x = np.arange(n) / SR
        env = np.ones(n)
        a = int(attack * SR)
        env[:a] = (0.5 - 0.5 * np.cos(np.pi * np.arange(a) / a)) ** 1.5
        r = int(release * SR)
        env[-r:] *= (0.5 + 0.5 * np.cos(np.pi * np.arange(r) / r)) ** 1.5
        # the finger never moves evenly: a slow wander in loudness
        wob = 1 + 0.08 * np.sin(2 * np.pi * self.rng.uniform(0.15, 0.4) * x + self.rng.uniform(0, 6.28))
        out = np.zeros((2, n))
        for r_, lv in ((1.0, 1.0), (2.0, 0.06), (2.32, 0.05), (4.25, 0.012)):
            if f * r_ > 15000:
                continue
            ph = self.rng.uniform(0, 2 * np.pi, 2)
            b = beat * (1 + 0.5 * (r_ - 1))
            out[0] += lv * np.sin(2 * np.pi * (f * r_ - b / 2) * x + ph[0])
            out[1] += lv * np.sin(2 * np.pi * (f * r_ + b / 2) * x + ph[1])
        out *= env * wob * 0.21
        if air > 0:
            # the hiss of the finger: noise held near the note
            nz = self.rng.standard_normal((2, n))
            F = np.fft.rfft(nz, axis=1)
            fr = np.fft.rfftfreq(n, 1 / SR)
            F *= np.exp(-0.5 * ((np.log2(np.maximum(fr, 1) / (f * 4))) / 0.6) ** 2)
            nz = np.fft.irfft(F, n, axis=1)
            nz /= np.max(np.abs(nz)) + 1e-9
            out += air * 0.05 * nz * env
        mid = (out[0] + out[1]) * 0.5
        side = (out[0] - out[1]) * 0.5
        ang = (pan + 1) * np.pi / 4
        self.put(t, np.stack([mid * np.cos(ang) * 1.414 + side, mid * np.sin(ang) * 1.414 - side]), amp=amp)

    # the floor
    def deep(self, t, note, dur, amp=1.0, attack=1.0, release=1.5):
        f = hz(note) if isinstance(note, str) else note
        n = int((dur + release) * SR)
        x = np.arange(n) / SR
        env = np.ones(n)
        a = int(attack * SR)
        env[:a] = (0.5 - 0.5 * np.cos(np.pi * np.arange(a) / a)) ** 2
        r = int(release * SR)
        env[-r:] *= (0.5 + 0.5 * np.cos(np.pi * np.arange(r) / r)) ** 2
        s = np.sin(2 * np.pi * f * x) + 0.35 * np.sin(2 * np.pi * 2 * f * x + 0.5) + 0.16 * np.sin(2 * np.pi * 3 * f * x + 1.1) \
            + 0.06 * np.sin(2 * np.pi * 4 * f * x + 2.0)
        s *= env * (1 + 0.05 * np.sin(2 * np.pi * 0.23 * x)) * 0.21
        self.put(t, s, amp=amp)

    # a breath of glass dust: high noise that swells and closes
    def breath(self, t, dur, amp=1.0, lo=3000.0, hi=9000.0, peak=0.75):
        n = int(dur * SR)
        nz = self.rng.standard_normal((2, n))
        F = np.fft.rfft(nz, axis=1)
        fr = np.fft.rfftfreq(n, 1 / SR)
        c = np.sqrt(lo * hi)
        F *= np.exp(-0.5 * (np.log2(np.maximum(fr, 1) / c) / (np.log2(hi / lo) / 2)) ** 2)
        nz = np.fft.irfft(F, n, axis=1)
        nz /= np.max(np.abs(nz)) + 1e-9
        x = np.arange(n) / n
        env = np.where(x < peak, (x / peak) ** 2.5, ((1 - x) / (1 - peak)) ** 2)
        self.put(t, nz * env * 0.1, amp=amp)

    def render(self, wet=0.34, hall=3.6, fade=0.5, level=0.89, hall_bright=1.0):
        ir = hall_ir(hall, hall_bright)
        n = self.dry.shape[1]
        m = n + ir.shape[1]
        size = 1 << (m - 1).bit_length()
        D = np.fft.rfft(self.dry, size, axis=1)
        w = np.stack([np.fft.irfft(D[c] * np.fft.rfft(ir[c], size), size)[:n] for c in range(2)])
        # a little of each side's hall in the other
        w = np.stack([w[0] + 0.25 * w[1], w[1] + 0.25 * w[0]])
        y = (self.dry * (1 - wet * 0.4) + wet * w)[:, :self.n]
        f = int(fade * SR)
        y[:, -f:] *= 0.5 + 0.5 * np.cos(np.pi * np.arange(f) / f)
        # nothing below 22 Hz
        Y = np.fft.rfft(y, axis=1)
        fr = np.fft.rfftfreq(y.shape[1], 1 / SR)
        Y *= 1 / np.sqrt(1 + (22.0 / np.maximum(fr, 1e-3)) ** 8)
        y = np.fft.irfft(Y, y.shape[1], axis=1)
        y *= level / (np.max(np.abs(y)) + 1e-12)
        return y

_IR = {}
def hall_ir(t60, bright=1.0):
    """A hall that never existed: noise that decays, the top of it three times faster than the bottom."""
    key = (t60, bright)
    if key in _IR:
        return _IR[key]
    rng = np.random.default_rng(77)
    n = int(t60 * 1.25 * SR)
    x = np.arange(n) / SR
    nz = rng.standard_normal((2, n))
    F = np.fft.rfft(nz, axis=1)
    fr = np.fft.rfftfreq(n, 1 / SR)
    ir = np.zeros((2, n))
    edges = [0, 250, 800, 2500, 6000, 22051]
    times = [t60 * 0.9, t60, t60 * 0.8, t60 * 0.5 * bright, t60 * 0.28 * bright]
    gains = [0.7, 1.0, 0.9, 0.7 * bright, 0.45 * bright]
    for b in range(5):
        lo, hi = edges[b], edges[b + 1]
        mask = 1 / (1 + np.exp(-(fr - lo) / (20 + lo * 0.08))) * (1 / (1 + np.exp((fr - hi) / (20 + hi * 0.08))))
        band = np.fft.irfft(F * mask, n, axis=1)
        ir += gains[b] * band * np.exp(-6.91 * x / times[b])
    # the hall takes 60 ms to fill, after 18 ms of nothing
    pre = int(0.018 * SR)
    on = int(0.06 * SR)
    ir[:, :on] *= (np.arange(on) / on) ** 1.5
    ir = np.concatenate([np.zeros((2, pre)), ir], axis=1)
    ir /= np.sqrt(np.sum(ir ** 2, axis=1, keepdims=True))
    _IR[key] = ir
    return ir

def save(path, y):
    d = np.clip(np.round(y.T * 32767), -32768, 32767).astype('<i2')
    w = wave.open(path, 'wb'); w.setnchannels(2); w.setsampwidth(2); w.setframerate(SR)
    w.writeframes(d.tobytes()); w.close()

# ---------------------------------------------------------------------------------------------------------------
# The pieces. One idea runs through all of them, the NeOS call: up a fourth, up a third, and a step back down
# (A flat, D flat, F, E flat). Start-up says it whole, over a chord that opens from the fourth degree onto home.
# Log in says the first three notes quickly; log out and shutdown say it backwards; reboot falls and then asks.

def startup():
    m = Mix(6.5, seed=11)
    # the floor opens: G flat, the fourth degree, warm and unfinished
    m.deep(0.0, 'Gb1', 2.2, amp=0.55, attack=1.1, release=0.9)
    m.deep(0.0, 'Gb2', 2.2, amp=0.50, attack=1.0, release=0.9)
    for note, a, p in (('Db3', .50, -.5), ('F3', .42, .4), ('Bb3', .40, -.2), ('Ab4', .22, .6)):
        m.bow(0.05, note, 2.2, amp=a, attack=1.1, release=1.2, pan=p, air=0.5)
    m.breath(0.1, 1.15, amp=0.5, peak=0.9)
    # a strike played backwards swells into the first note
    m.strike(1.2, 'Ab5', amp=0.30, reverse=True, ring=0.6)
    # the call
    m.strike(1.20, 'Ab4', amp=0.85, pan=-0.35)
    m.strike(1.20, 'Ab5', amp=0.30, pan=0.2, bright=0.6)
    m.strike(1.56, 'Db5', amp=0.80, pan=-0.05)
    m.strike(1.92, 'F5', amp=0.86, pan=0.25)
    # home: D flat, with the ninth the melody lands on
    m.deep(2.42, 'Db1', 1.3, amp=0.60, attack=0.35, release=2.4)
    m.deep(2.42, 'Db2', 1.3, amp=0.60, attack=0.30, release=2.4)
    for note, a, p in (('Ab2', .45, .0), ('Db3', .40, .5), ('F3', .40, -.5), ('Ab3', .36, .3), ('Eb4', .30, -.3), ('F4', .22, .55)):
        m.bow(2.25, note, 1.5, amp=a, attack=0.7, release=2.4, pan=p, air=0.4)
    m.strike(2.50, 'Eb5', amp=0.95, pan=0.0, ring=1.2)
    m.strike(2.50, 'Db3', amp=0.55, pan=0.0, ring=1.2, bright=0.5)
    # the answer, high and far: fifth and seventh, left hanging in the hall
    m.strike(3.30, 'Ab5', amp=0.50, pan=-0.45)
    m.strike(3.70, 'C6', amp=0.46, pan=0.45, ring=1.3)
    m.strike(3.70, 'Eb6', amp=0.16, pan=0.2, bright=0.5)
    m.bow(3.6, 'C5', 1.0, amp=0.14, attack=0.8, release=1.6, pan=-0.3)
    return m.render(wet=0.40, hall=3.8, fade=0.8)

def login():
    m = Mix(3.0, seed=21)
    m.deep(0.0, 'Db2', 1.0, amp=0.55, attack=0.12, release=1.3)
    for note, a, p in (('Ab2', .32, .0), ('Db3', .36, -.5), ('F3', .34, .5), ('Eb4', .22, -.3), ('Ab4', .16, .3)):
        m.bow(0.0, note, 1.0, amp=a, attack=0.30, release=1.5, pan=p, air=0.3)
    m.strike(0.10, 'Ab4', amp=0.75, pan=-0.35)
    m.strike(0.32, 'Db5', amp=0.78, pan=0.0)
    m.strike(0.54, 'F5', amp=0.90, pan=0.3, ring=1.1)
    m.strike(0.90, 'Eb6', amp=0.34, pan=-0.2, bright=0.7)
    m.strike(0.90, 'Ab5', amp=0.22, pan=0.4, bright=0.6)
    return m.render(wet=0.36, hall=2.6, fade=0.6)

def logout():
    m = Mix(3.0, seed=31)
    m.deep(0.0, 'Gb2', 1.0, amp=0.50, attack=0.15, release=1.4)
    for note, a, p in (('Db3', .34, -.5), ('Gb3', .28, .0), ('Bb3', .32, .5), ('F4', .20, -.2)):
        m.bow(0.0, note, 1.0, amp=a, attack=0.30, release=1.5, pan=p, air=0.3)
    m.strike(0.10, 'F5', amp=0.80, pan=0.3)
    m.strike(0.34, 'Eb5', amp=0.66, pan=0.1)
    m.strike(0.58, 'Db5', amp=0.70, pan=-0.1)
    m.strike(0.90, 'Bb4', amp=0.84, pan=-0.3, ring=1.2)
    m.strike(0.90, 'Bb3', amp=0.30, pan=0.0, bright=0.5)
    return m.render(wet=0.38, hall=2.8, fade=0.7, hall_bright=0.85)

def shutdown():
    m = Mix(4.5, seed=41)
    m.deep(0.0, 'Bb1', 1.3, amp=0.42, attack=0.2, release=0.9)
    for note, a, p in (('Bb2', .34, .0), ('Db3', .32, -.5), ('F3', .32, .5), ('Ab3', .26, .2), ('C4', .18, -.3)):
        m.bow(0.0, note, 1.25, amp=a, attack=0.35, release=1.0, pan=p, air=0.3)
    m.strike(0.10, 'C6', amp=0.55, pan=0.4)
    m.strike(0.42, 'Ab5', amp=0.62, pan=0.2)
    m.strike(0.76, 'F5', amp=0.68, pan=-0.05)
    m.strike(1.12, 'Eb5', amp=0.70, pan=-0.25)
    # the last note is home, two octaves under where the day began
    m.deep(1.55, 'Db1', 1.0, amp=0.70, attack=0.15, release=1.7)
    m.deep(1.55, 'Db2', 1.0, amp=0.62, attack=0.12, release=1.7)
    for note, a, p in (('Ab2', .34, .3), ('Db3', .34, -.3), ('F3', .26, .0)):
        m.bow(1.5, note, 0.9, amp=a, attack=0.3, release=1.7, pan=p)
    m.strike(1.60, 'Db4', amp=1.0, pan=0.0, ring=1.1, bright=0.7)
    m.strike(1.60, 'Db3', amp=0.60, pan=0.0, ring=1.0, bright=0.4)
    m.strike(1.60, 'Ab4', amp=0.22, pan=0.3, bright=0.5)
    return m.render(wet=0.40, hall=3.0, fade=1.2, hall_bright=0.7)

def reboot():
    m = Mix(3.5, seed=51)
    m.deep(0.0, 'Gb2', 1.1, amp=0.48, attack=0.15, release=0.6)
    for note, a, p in (('Db3', .32, -.5), ('F3', .30, .5), ('Bb3', .28, .0)):
        m.bow(0.0, note, 1.1, amp=a, attack=0.3, release=0.7, pan=p, air=0.3)
    m.strike(0.10, 'F5', amp=0.76, pan=0.3)
    m.strike(0.36, 'Eb5', amp=0.66, pan=0.05)
    m.strike(0.62, 'Db5', amp=0.70, pan=-0.2)
    # the turn: the fifth degree, hanging, waiting for start-up to answer
    m.deep(1.25, 'Ab1', 0.9, amp=0.50, attack=0.2, release=1.2)
    for note, a, p in (('Ab2', .34, .0), ('Eb3', .34, -.5), ('Gb3', .22, .2), ('Db4', .26, .5)):
        m.bow(1.2, note, 0.9, amp=a, attack=0.3, release=1.3, pan=p, air=0.3)
    m.strike(1.3, 'Ab5', amp=0.2, reverse=True, ring=0.35)
    m.strike(1.30, 'Ab4', amp=0.78, pan=-0.3)
    m.strike(1.56, 'Eb5', amp=0.74, pan=0.1)
    m.strike(1.82, 'Ab5', amp=0.62, pan=0.4, ring=1.2)
    return m.render(wet=0.36, hall=2.6, fade=0.7)

# The small sounds. Dry and short, so they never pile up.

def small(seconds, notes, seed, wet=0.22, hall=1.2, level=0.6, floor=None, bright=1.0):
    m = Mix(seconds, seed=seed)
    if floor:
        m.deep(0.0, floor, 0.15, amp=0.5, attack=0.03, release=seconds * 0.6)
    for t, note, amp, pan in notes:
        m.strike(t, note, amp=amp, pan=pan, ring=0.45, bright=bright)
    return m.render(wet=wet, hall=hall, fade=0.25, level=level)

def notify():      return small(1.4, [(0.02, 'Ab5', .8, -.2), (0.20, 'Eb6', .7, .2)], 61)
def done():        return small(1.5, [(0.02, 'Db5', .7, -.3), (0.15, 'F5', .7, 0), (0.28, 'Ab5', .8, .3)], 62, floor='Db3')
def question():    return small(1.3, [(0.02, 'F5', .8, -.2), (0.22, 'Bb5', .7, .2)], 63)
def warning():     return small(1.4, [(0.02, 'Bb4', .8, 0), (0.24, 'Bb4', .7, 0), (0.02, 'E5', .35, .3), (0.24, 'E5', .3, .3)], 64, floor='Bb2')
def error():       return small(1.5, [(0.02, 'E4', .9, .1), (0.02, 'Bb3', .8, -.1), (0.26, 'Db4', .9, 0), (0.26, 'Bb2', .6, 0)], 65, floor='Bb1', bright=0.6)
def connect():     return small(1.1, [(0.02, 'Db5', .7, -.2), (0.16, 'Ab5', .8, .2)], 66)
def disconnect():  return small(1.1, [(0.02, 'Ab5', .7, .2), (0.16, 'Db5', .8, -.2)], 67)
def tick():        return small(0.45, [(0.01, 'Ab6', .7, 0)], 68, wet=0.12, hall=0.6, level=0.4)
def message():     return small(1.2, [(0.02, 'Eb6', .6, .2), (0.14, 'C6', .7, -.2)], 69)
def agent():       return small(1.8, [(0.02, 'Ab4', .6, -.3), (0.14, 'Db5', .6, -.1), (0.26, 'F5', .7, .1), (0.42, 'Eb5', .8, .3)], 70, floor='Db3', wet=0.3, hall=1.8)

PIECES = [('startup', startup), ('login', login), ('logout', logout), ('shutdown', shutdown), ('reboot', reboot),
          ('notify', notify), ('done', done), ('question', question), ('warning', warning), ('error', error),
          ('connect', connect), ('disconnect', disconnect), ('tick', tick), ('message', message), ('agent', agent)]

BANK_RATE = 22050
STEP = [7, 8, 9, 10, 11, 12, 13, 14, 16, 17, 19, 21, 23, 25, 28, 31, 34, 37, 41, 45, 50, 55, 60, 66, 73, 80, 88, 97,
        107, 118, 130, 143, 157, 173, 190, 209, 230, 253, 279, 307, 337, 371, 408, 449, 494, 544, 598, 658, 724, 796,
        876, 963, 1060, 1166, 1282, 1411, 1552, 1707, 1878, 2066, 2272, 2499, 2749, 3024, 3327, 3660, 4026, 4428,
        4871, 5358, 5894, 6484, 7132, 7845, 8630, 9493, 10442, 11487, 12635, 13899, 15289, 16818, 18500, 20350,
        22385, 24623, 27086, 29794, 32767]
IDX = [-1, -1, -1, -1, 2, 4, 6, 8]
STEREO = 5      # the first five are the pieces
BANK = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), 'assets/audio/neos-sounds.bin')

def halve(d):
    """band-limited to BANK_RATE by cutting the spectrum"""
    n = int(round(len(d) * BANK_RATE / SR))
    F = np.fft.rfft(d)
    G = F[:n // 2 + 1].copy()
    G[-8:] *= np.linspace(1, 0, 8)
    y = np.fft.irfft(G, n) * (n / len(d))
    return np.clip(np.round(y * 32767), -32768, 32767).astype(int)

def encode(pcm):
    pred, idx, out = 0, 0, []
    for s in pcm.tolist():
        step = STEP[idx]
        diff = s - pred
        code = 0
        if diff < 0:
            code, diff = 8, -diff
        d = step >> 3
        if diff >= step: code |= 4; diff -= step; d += step
        if diff >= step >> 1: code |= 2; diff -= step >> 1; d += step >> 1
        if diff >= step >> 2: code |= 1; d += step >> 2
        pred = pred - d if code & 8 else pred + d
        pred = max(-32768, min(32767, pred))
        idx = max(0, min(88, idx + IDX[code & 7]))
        out.append(code)
    if len(out) % 2: out.append(0)
    return bytes(out[i] | (out[i + 1] << 4) for i in range(0, len(out), 2))

def decode(blob, n):
    pred, idx, res = 0, 0, []
    for i in range(n):
        code = (blob[i >> 1] >> (4 * (i & 1))) & 15
        step = STEP[idx]
        d = step >> 3
        if code & 1: d += step >> 2
        if code & 2: d += step >> 1
        if code & 4: d += step
        pred = pred - d if code & 8 else pred + d
        pred = max(-32768, min(32767, pred))
        idx = max(0, min(88, idx + IDX[code & 7]))
        res.append(pred)
    return res

def pack(path):
    import struct
    recs, data, at = [], b'', 0
    first = 384 + 16 * len(PIECES)
    for k, (name, fn) in enumerate(PIECES):
        y = fn()
        chans = [halve(y[0]), halve(y[1])] if k < STEREO else [halve((y[0] + y[1]) * 0.5)]
        n = len(chans[0])
        recs.append(struct.pack('<4I', first + len(data), n, len(chans), at))
        for c in chans:
            data += encode(c)
        at += n * len(chans)
        print('%-11s %d frames, %d channel(s)' % (name, n, len(chans)))
    head = b'NEOSSND1' + struct.pack('<2I', len(PIECES), BANK_RATE) + struct.pack('<89I', *STEP) + bytes(12)
    blob = head + b''.join(recs) + data
    blob += bytes(-len(blob) % 16)
    open(path, 'wb').write(blob)
    print('%s: %d bytes, %d samples unpacked' % (path, len(blob), at))

def bank_cues(blob):
    """[(name, frames, channels, first sample, [channel bytes])] of a bank"""
    import struct
    n, rate = struct.unpack_from('<2I', blob, 8)
    res = []
    for k in range(n):
        off, fr, ch, at = struct.unpack_from('<4I', blob, 384 + 16 * k)
        nb = (fr + 1) // 2
        res.append((PIECES[k][0], fr, ch, at, [blob[off + c * nb:off + (c + 1) * nb] for c in range(ch)]))
    return res

def unpack(out):
    os.makedirs(out, exist_ok=True)
    for name, fr, ch, at, parts in bank_cues(open(BANK, 'rb').read()):
        d = np.array([decode(p, fr) for p in parts], dtype='<i2').T
        w = wave.open(os.path.join(out, 'neos-%s.wav' % name), 'wb'); w.setnchannels(ch); w.setsampwidth(2); w.setframerate(BANK_RATE)
        w.writeframes(d.tobytes()); w.close()

if __name__ == '__main__':
    if sys.argv[1] == '--pack':
        pack(sys.argv[2] if len(sys.argv) > 2 else BANK); sys.exit(0)
    if sys.argv[1] == '--decode':
        unpack(sys.argv[2]); sys.exit(0)
    out = sys.argv[1]
    os.makedirs(out, exist_ok=True)
    only = sys.argv[2:]
    for name, fn in PIECES:
        if only and name not in only:
            continue
        y = fn()
        save(os.path.join(out, 'neos-%s.wav' % name), y)
        rms = 20 * np.log10(np.sqrt(np.mean(y ** 2)) + 1e-12)
        print('%-11s %.2f s  peak %.2f  rms %.1f dB' % (name, y.shape[1] / SR, np.max(np.abs(y)), rms))
