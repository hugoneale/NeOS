#!/usr/bin/env python3
"""Films of living colour (docs/LOOK.md): the simulator's own pictures at 30 a second, with the glass music of tools/mkmusic.py.
   tools/film_alive.py OUT_DIR [name ...]      (build/neos-sim and ffmpeg needed; without names: all films)
The sound level NeOS would measure in its mixer (kernel/mixer.p mix_level, shell/persist.p snd_tick) is worked out here from the
same sounds, picture by picture, and given to the simulator as measurement 27, so the colours follow what is heard in the film.
The simulator has no start-up and no shutdown screen of its own: those two films fade with the brightness setting."""
import math, os, subprocess, sys, wave
import numpy as np
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, 'tools'))
import shot
FPS = 30                       # the simulator's clock steps 33 ms a tick
RATE = 44100
MUSIC = os.environ.get('NEOS_MUSIC', '/mnt/project-files/neos-music/wav')
SYSVOL = 0.70                  # S_SYSVOL as NeOS starts with it

class Film:
    def __init__(self, seconds):
        self.n = int(seconds * FPS); self.ev = [[] for _ in range(self.n)]; self.au = np.zeros((int(seconds * RATE) + RATE, 2)); self.pre = []
    def at(self, t, *cmds):
        self.ev[min(int(t * FPS), self.n - 1)].extend(cmds); return self
    def key(self, t, code, mods=0): return self.at(t, 'R', 'K %d %d' % (code, mods))
    def typ(self, t, text, gap=0.14):
        for i, ch in enumerate(text): self.key(t + i * gap, ord(ch))
        return t + len(text) * gap
    def move(self, t0, t1, a, b):
        """the pointer from a to b, eased"""
        k0, k1 = int(t0 * FPS), max(int(t1 * FPS), int(t0 * FPS) + 1)
        for k in range(k0, k1 + 1):
            u = (k - k0) / (k1 - k0); u = u * u * (3 - 2 * u)
            self.ev[min(k, self.n - 1)].append('M %d %d' % (a[0] + (b[0] - a[0]) * u, a[1] + (b[1] - a[1]) * u))
        return self
    def click(self, t, p):
        self.at(t, 'R', 'M %d %d' % p, 'D %d %d' % p); self.at(t + 0.1, 'U %d %d' % p); return self
    def fade(self, t0, t1, a, b):
        for k in range(int(t0 * FPS), int(t1 * FPS) + 1):
            u = (k - t0 * FPS) / max((t1 - t0) * FPS, 1)
            self.ev[min(k, self.n - 1)].append('P 2 %d' % round(a + (b - a) * min(max(u, 0), 1)))
        return self
    def sound(self, t, name):
        w = wave.open(os.path.join(MUSIC, 'neos-%s.wav' % name)); a = np.frombuffer(w.readframes(w.getnframes()), '<i2').reshape(-1, 2)
        o = int(t * RATE); a = a[:len(self.au) - o]; self.au[o:o + len(a)] += a * SYSVOL; return self
    def levels(self):
        """what snd_tick would put in SYS_SNDLVL for each picture: the square root of twice the loudest sample since the last one"""
        out = []
        for k in range(self.n):
            seg = self.au[k * RATE // FPS:(k + 1) * RATE // FPS]
            out.append(min(math.isqrt(int(min(np.abs(seg).max(), 32767)) * 2), 256))
        return out
    def script(self):
        o = list(self.pre)
        for k, lv in enumerate(self.levels()): o += self.ev[k] + ['Y 27 %d' % lv, 'T', 'S']
        return o
    def render(self, out, sim='build/neos-sim', assets='build/assets.bin'):
        wav = out + '.wav'
        w = wave.open(wav, 'wb'); w.setnchannels(2); w.setsampwidth(2); w.setframerate(RATE)
        w.writeframes(np.clip(self.au[:self.n * RATE // FPS], -32768, 32767).astype('<i2').tobytes()); w.close()
        ff = subprocess.Popen(['ffmpeg', '-y', '-loglevel', 'error', '-f', 'image2pipe', '-framerate', str(FPS), '-c:v', 'ppm', '-i', '-', '-i', wav,
                               '-c:v', 'libx264', '-preset', 'medium', '-crf', '17', '-pix_fmt', 'yuv420p', '-c:a', 'aac', '-b:a', '192k', '-shortest',
                               '-movflags', '+faststart', out], stdin=subprocess.PIPE)
        sm = subprocess.Popen([sim], stdin=subprocess.PIPE, stdout=ff.stdin, stderr=subprocess.DEVNULL)
        sm.stdin.write(open(assets, 'rb').read() + ('\n'.join(self.script()) + '\n').encode()); sm.stdin.close()
        sm.wait(); ff.stdin.close(); ff.wait(); os.remove(wav)
        print('%s: %d pictures' % (out, self.n))

def signed_in(*extra):
    """first-time setup and sign-in without pictures, then what the film asks for"""
    return shot.login() + ['T', 'R'] + list(extra) + ['T', 'R'] * 4
POWER, BELL = (1868, 35), (1828, 35)
LOCK, OFF = (1704, 95), (1722, 163)

def start_up():
    f = Film(8.5); f.pre = signed_in('R', 'M %d %d' % POWER, 'D %d %d' % POWER, 'T', 'U %d %d' % POWER, 'T', 'R', 'T', 'R', 'M %d %d' % LOCK, 'D %d %d' % LOCK, 'T',
                                     'U %d %d' % LOCK, 'M 960 900', 'P 2 0') + ['T', 'R'] * 30
    f.sound(0.3, 'startup').fade(0.3, 1.5, 0, 100)
    return f
def log_in():
    f = Film(8.0); f.pre = signed_in('H 235', 'R', 'M %d %d' % POWER, 'D %d %d' % POWER, 'T', 'U %d %d' % POWER, 'T', 'R', 'T', 'R', 'M %d %d' % LOCK, 'D %d %d' % LOCK, 'T',
                                     'U %d %d' % LOCK, 'M 1500 800') + ['T', 'R'] * 30
    t = f.typ(1.0, 'Neo'); f.key(t + 0.5, 13); f.sound(t + 0.55, 'login')
    f.sound(t + 4.2, 'notify')
    return f
def log_out():
    f = Film(8.0); f.pre = signed_in('H 150', 'M 1200 500')
    f.move(0.6, 1.4, (1200, 500), POWER).click(1.5, POWER).move(1.9, 2.4, POWER, LOCK).click(2.6, LOCK).sound(2.65, 'logout')
    return f
def shut_down():
    f = Film(9.0); f.pre = signed_in('P 0 1', 'M 1200 500')
    f.move(0.6, 1.4, (1200, 500), POWER).click(1.5, POWER).move(1.9, 2.5, POWER, OFF).click(2.7, OFF).sound(2.75, 'shutdown')
    f.fade(2.75 + 1.6, 2.75 + 3.0, 100, 0)
    return f
def warning():
    f = Film(11.0); f.pre = signed_in('H 300', 'P 0 1', 'Y 0 1', 'Y 4 1000000', 'Y 5 500000', 'Y 2 8000', 'Y 3 3000', 'M 1100 520')
    f.at(1.0, 'Y 5 20000').sound(1.0, 'warning')
    f.move(1.8, 2.6, (1100, 520), BELL).click(2.8, BELL)
    f.at(5.0, 'Y 3 7700').sound(5.0, 'warning')
    f.at(7.6, 'Y 5 500000').sound(7.6, 'done')
    f.at(9.0, 'Y 3 3000').sound(9.0, 'done')
    return f
def colours():
    """the strip in Settings: one colour after another while the music plays, then light to dark"""
    f = Film(22.0)
    f.pre = signed_in() + shotkeys_settings()
    strip = lambda h: (881 + h * 240 // 360, 482)
    hues = [(2.0, 235), (5.0, 150), (8.0, 300), (11.0, 60)]
    p = (700, 640)
    for t, h in hues:
        f.move(t - 0.9, t - 0.1, p, strip(h)).click(t, strip(h)); p = strip(h)
    f.move(13.2, 13.9, p, (1068, 356)).click(14.0, (1068, 356))
    f.move(16.3, 16.9, (1068, 356), strip(20)).click(17.0, strip(20))
    f.move(18.6, 19.3, strip(20), (962, 356)).click(19.4, (962, 356))
    for t, s in ((0.4, 'startup'), (7.2, 'login'), (10.4, 'logout'), (13.6, 'reboot'), (17.2, 'login'), (19.5, 'startup')): f.sound(t, s)
    return f
def shotkeys_settings():
    from shotlib import Sc
    s = Sc(); s.app('settings'); s.t(10); s.key(27, 0, 6); s.click(270, 227, 6); s.c += ['M 700 640', 'T', 'R']
    return s.c
def sound_on_off():
    """the same seconds twice over: left the colours follow the sound, right they stay still (Settings, Off). Two films side by side"""
    return None

FILMS = dict(start_up=start_up, log_in=log_in, log_out=log_out, shut_down=shut_down, warning=warning, colours=colours)
if __name__ == '__main__':
    os.chdir(ROOT)
    out = sys.argv[1]; os.makedirs(out, exist_ok=True)
    for name in (sys.argv[2:] or list(FILMS)):
        FILMS[name]().render(os.path.join(out, name.replace('_', '-') + '.mp4'))
