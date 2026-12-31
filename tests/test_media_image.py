#!/usr/bin/env python3
"""Music, Video and Recorder as programs of their own in the booted NeOS image, with a sound card: QEMU's microphone is fed 440 Hz on
the left and 660 Hz on the right from a file, and what the card plays is written to a file (SDL's file sound driver).
  Recorder records four seconds through the sound service, saves them, and plays them back: both tones are heard
  Music lists the folder and plays an MP3: its tone is heard
  Video plays an MPEG-1 film and an MP4 film (H.264 and AAC): their colour bars are on the screen, the picture moves, the sound is heard
The song and the films come from a small app that only this test builds (it writes them into the user's files): there is no other
way yet to bring a file into the booted system.
Run: python3 tests/test_media_image.py   (QEMU with SDL sound, ffmpeg, numpy, Pillow; about 15 minutes without KVM)"""
import os, shutil, subprocess, sys, tempfile, time
import numpy as np
from PIL import Image
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, 'tools')); sys.path.insert(0, os.path.join(ROOT, 'tests'))
os.chdir(ROOT)
fails = []
# the two files ride in a program, and a program is 256 KiB at most: they are small
def check(ok, what):
    print(('PASS ' if ok else 'FAIL ') + what, flush=True)
    if not ok: fails.append(what)

TMP = tempfile.mkdtemp()
def ff(name, args):
    p = os.path.join(TMP, name)
    subprocess.run(['ffmpeg', '-y', '-loglevel', 'error'] + args + [p], check=True)
    return open(p, 'rb').read()
song = ff('song.mp3', ['-f', 'lavfi', '-i', 'sine=frequency=1000:duration=5', '-ar', '22050', '-ac', '1', '-b:a', '24k'])
film = ff('film.mpg', ['-f', 'lavfi', '-i', 'testsrc=size=160x120:rate=25:duration=7', '-f', 'lavfi', '-i', 'sine=frequency=1500:duration=7',
                       '-c:v', 'mpeg1video', '-b:v', '30k', '-c:a', 'mp2', '-b:a', '32k', '-ar', '22050', '-ac', '1', '-f', 'mpeg'])

film4 = ff('film.mp4', ['-f', 'lavfi', '-i', 'testsrc=size=160x120:rate=25:duration=7', '-f', 'lavfi', '-i', 'sine=frequency=2000:duration=7',
                        '-c:v', 'libx264', '-pix_fmt', 'yuv420p', '-b:v', '40k', '-x264-params', 'threads=1:bframes=2', '-c:a', 'aac', '-aac_pns', '0', '-b:a', '32k', '-ar', '22050', '-ac', '1'])

# ---- the apps that bring the files: pkg/ and a few more folders, each with a piece of at most 60 KB (a program is 256 KiB at most)
PKG = os.path.join(ROOT, 'build', 'mediatest-pkg')
shutil.rmtree(PKG, ignore_errors=True); shutil.copytree(os.path.join(ROOT, 'pkg'), PKG)
PIECE = 60000
pieces = [('MUSIC', 'SONG', 0, song)] + [('VIDEOS', kf, o, d[o:o + PIECE]) for kf, d in (('FILM4', film4), ('FILM', film)) for o in range(0, len(d), PIECE)]
SEEDS = ['fsd%d' % k for k in range(len(pieces))]
for k, (kd, kf, off, data) in enumerate(pieces):
    n = SEEDS[k]; N = n.upper(); d = os.path.join(PKG, n); os.makedirs(d)
    words = [int.from_bytes(data[i:i + 8].ljust(8, b'\0'), 'little', signed=True) for i in range(0, len(data), 8)]
    # a function holds a thousand lines at most
    tab = 'static %s_D %d\n' % (N, len(words) * 8)
    parts = [words[i:i + 1000] for i in range(0, len(words), 1000)]
    for j, pw in enumerate(parts):
        tab += 'fn %s_fill%d\n  t = static %s_D\n' % (n, j, N) + ''.join('  st64 t %d %d\n' % (j * 1000 + i, w) for i, w in enumerate(pw)) + 'endfn\n'
    tab += 'fn %s_fill\n' % n + ''.join('  call %s_fill%d\n' % (n, j) for j in range(len(parts))) + 'endfn\n'
    open(os.path.join(ROOT, 'build', n + '_tab.p'), 'w').write(tab)
    open(os.path.join(d, 'app.txt'), 'w').write('id %d\nname Seed%s\nsize 420 300\nicon 70 slate\nprefix %s\nrights fr,fw\nfolder /home/neo\ntick 0\nraw build/%s_tab.p\n' % (76 + k, 'abcdefgh'[k], n, n))
    open(os.path.join(d, 'strings.txt'), 'w').write('%s_HOME|/home/neo\n%s_MUSIC|Music\n%s_VIDEOS|Videos\n%s_SONG|song.mp3\n%s_FILM|film.mpg\n%s_FILM4|film.mp4\n%s_DONE|Bytes written\n' % ((N,) * 7))
    open(os.path.join(d, n + '.p'), 'w').write("""; written by tests/test_media_image.py: puts a piece of a song or a film into the user's files
fn %(n)s_init win:i64
  %(n)s_fill()
  b = static ATB
  m = atext(AT_%(N)s_HOME)
  s = slice b 0 m
  home = afs_resolve(1, s)
  m = atext(AT_%(N)s_%(kd)s)
  s = slice b 0 m
  dir = vfs_find(home, s)
  if dir == 0
    dir = vfs_make(home, s, VKIND_DIR)
  end
  m = atext(AT_%(N)s_%(kf)s)
  s = slice b 0 m
  ino = vfs_find(dir, s)
  if ino == 0
    ino = vfs_make(dir, s, VKIND_FILE)
  end
  t = static %(N)s_D
  u = slice t 0 %(len)d
  as_set(win, 0, afs_write(ino, %(off)d, u, %(len)d))
endfn
fn %(n)s_draw win:i64 x:i64 y:i64 w:i64 h:i64
  dk(F_H2, x + 32, y + 60, AT_%(N)s_DONE, th_ink())
  nw = dnum(F_H1, x + 32, y + 120, as_get(win, 0), th_ink())
endfn
fn %(n)s_click win:i64 hit:i64 x:i64 y:i64
endfn
fn %(n)s_key win:i64 c:i64 mods:i64
endfn
""" % dict(n=n, N=N, kd=kd, kf=kf, off=off, len=len(data)))

t = np.arange(44100 * 120) / 44100
np.stack([12000 * np.sin(2 * np.pi * 440 * t), 12000 * np.sin(2 * np.pi * 660 * t)], 1).astype('<i2').tofile(os.path.join(TMP, 'in.raw'))
OUT = os.path.join(TMP, 'out.raw')
env = dict(os.environ, NEOS_PKG=PKG)
from qemu_driver import Q, prog_mark
def tones(a, hz):
    """how many quarter seconds of the sound are mostly this tone"""
    n, k = 11025, 0
    for i in range(0, len(a) - n, n):
        w = a[i:i + n].astype(float)
        if np.abs(w).max() < 300: continue
        sp = np.abs(np.fft.rfft(w * np.hanning(n))); f = np.fft.rfftfreq(n, 1 / 44100)
        band = sp[(f > hz - 25) & (f < hz + 25)].sum()
        if band > 0.3 * sp[f > 100].sum(): k += 1
    return k
try:
    r = subprocess.run(['tools/build-os.sh'], env=env, capture_output=True, text=True)
    check(r.returncode == 0, 'the image builds with the three apps as programs' + ('' if r.returncode == 0 else ': ' + r.stderr[-400:]))
    if r.returncode == 0:
        print([l for l in r.stdout.splitlines() if 'room left' in l][-1:])
        os.environ['NEOS_PKG'] = PKG
        os.environ.update(SDL_AUDIODRIVER='disk', SDL_DISKAUDIOFILE=OUT, SDL_DISKAUDIOFILEIN=os.path.join(TMP, 'in.raw'))
        DISK = 'build/media-test.img'
        subprocess.run([sys.executable, 'tools/mkdisk.py', DISK], check=True, stdout=subprocess.DEVNULL)
        PW, ACC = 'NeOS-Quantum-2026', 'hugopass123'
        # 1 GB: the system takes some 390 MB for itself, and a program gets all its memory when it starts (Video 57 MB, Music 27, Recorder 23).
        # In 512 MB each of them runs, but not all three beside the windows this test leaves open
        # in.buffer-count: with its usual four pieces of 1024 frames QEMU drops what the microphone says whenever the emulator is held up for
        # a tenth of a second, and that is no fault of NeOS
        q = Q(DISK, kernel='build/neos-os.bin', mem='1024', extra=['-smp', '2', '-cpu', 'max', '-audiodev',
              'sdl,id=snd0,in.frequency=44100,in.buffer-count=64,in.format=s16,in.channels=2,out.frequency=44100,out.format=s16,out.channels=2',
              '-device', 'intel-hda', '-device', 'hda-duplex,audiodev=snd0'])
        def size(): return os.path.getsize(OUT) // 4 if os.path.exists(OUT) else 0
        def heard(a, b): return np.fromfile(OUT, dtype='<i2')[a * 2:b * 2].reshape(-1, 2).mean(1)
        def shot(name):
            q.shot('build/%s.ppm' % name); im = Image.open('build/%s.ppm' % name).convert('RGB'); im.save('build/%s.png' % name); os.remove('build/%s.ppm' % name)
            return np.asarray(im, dtype=np.int16)
        try:
            q.wait_for('B', 1, 180); time.sleep(1)
            q.typ(PW); q.press('ret'); time.sleep(1); q.typ(PW); q.press('ret')
            q.wait_for('p1', 1, 900)
            time.sleep(12)
            q.press('ret', settle=1); q.typ('hugo'); q.press('ret', settle=1)
            q.typ(ACC); q.press('ret', settle=1)
            for _ in range(4): q.press('ret', settle=1)
            q.sign_in(ACC)
            for k, n in enumerate(SEEDS):
                q.terminal(); q.typ('open seed' + 'abcdefgh'[k]); q.press('ret', settle=15)
            check(all(q.count(prog_mark(n)) == 1 for n in SEEDS), 'the song and the films are written into the user\'s files')
            # ---- Recorder
            q.terminal(); q.typ('open recorder'); q.press('ret', settle=12)
            check(q.count(prog_mark('recorder')) == 1 and q.alive(), 'Recorder starts as a program of its own')
            q.press('spc', settle=5); shot('media-image-recorder'); q.press('spc', settle=6)
            # saving fetches what still waits in the sound service, which takes the emulator a while; then the playing has to begin
            time.sleep(35); a = size(); t0 = time.time(); q.press('ret', settle=9)
            def loud():
                s = heard(a, size()); i = np.nonzero(np.abs(s) > 300)[0]
                return s[i[0]:i[-1]] if len(i) else s[:0]
            # the emulator cannot keep up with playing: the sound stops for a moment, for up to some seconds, and goes on where it was
            def played():
                while time.time() - t0 < 90:
                    n = len(loud()); time.sleep(8)
                    if n > 44100 and len(loud()) == n: break
                return loud()
            s = played(); np.save('build/media-image-record.npy', s)
            # the pauses (a thousandth of a second or more of silence) are taken out; what is left must be the two tones of the microphone
            # and nothing else, and one unbroken pair of them: a piece lost or played twice on the way would move the tones against the clock
            still = np.diff(np.r_[0, (np.abs(s) < 3).astype(int), 0]); at = np.nonzero(still == 1)[0]; to = np.nonzero(still == -1)[0]
            keep = np.ones(len(s), bool); pauses = [(x, y) for x, y in zip(at, to) if y - x > 44]
            for x, y in pauses: keep[x:y] = False
            rest = s[keep]; good = every = 0; turns = []
            for k in range(0, len(rest) - 882, 882):
                w = rest[k:k + 882]; t2 = (k + np.arange(882)) / 44100; M = np.stack([f(2 * np.pi * h * t2) for h in (440, 660) for f in (np.sin, np.cos)], 1)
                c = np.linalg.lstsq(M, w, rcond=None)[0]; every += 1
                if (w - M @ c).std() < 0.1 * max(w.std(), 1) and min(np.hypot(*c[:2]), np.hypot(*c[2:])) > 300:
                    good += 1; turns.append((np.arctan2(c[1], c[0]), np.arctan2(c[3], c[2])))
            check(len(rest) > 4.5 * 44100, 'it records and plays the recording back: %.1f s of sound of the 5 or more it recorded (and %d pauses, %.1f s, of the emulator)' % (
                len(rest) / 44100, len(pauses), (len(s) - len(rest)) / 44100))
            check(every > 0 and good > 0.9 * every, 'what is heard is what the microphone was given: 440 Hz and 660 Hz together, clean in %d of %d fiftieths of a second' % (good, every))
            t3 = np.array(turns or [(0, 9)]); off = np.degrees(np.abs(np.angle(np.exp(1j * (t3 - t3[0]))))).max()
            check(off < 45, 'nothing is missing or doubled in between: the tones stay within %.0f degrees of where they began' % off)
            # the same recording again: however late the sound begins and however often it stops, it is heard to its end
            a = size(); t0 = time.time(); q.press('ret', settle=9); s2 = played()
            still = np.diff(np.r_[0, (np.abs(s2) < 3).astype(int), 0]); whole = len(s2) - sum(y - x for x, y in zip(np.nonzero(still == 1)[0], np.nonzero(still == -1)[0]) if y - x > 44)
            check(abs(whole - len(rest)) < 441, 'played a second time it is as long as before: %.2f s and %.2f s' % (len(rest) / 44100, whole / 44100))
            # ---- Music
            q.terminal(); q.typ('open music'); q.press('ret', settle=12)
            check(q.count(prog_mark('music')) == 1 and q.alive(), 'Music starts as a program of its own')
            a = size(); q.press('down', settle=1); q.press('ret', settle=8); shot('media-image-music'); b = size()
            q.press('spc', settle=2)
            k = tones(heard(a, b), 1000)
            check(k >= 12, 'Music plays the MP3: its tone of 1000 Hz is heard for %.1f s of the %.1f that passed' % (k / 4, (b - a) / 44100))
            # ---- Video
            q.terminal(); q.typ('open video'); q.press('ret', settle=12)
            check(q.count(prog_mark('video')) == 1 and q.alive(), 'Video starts as a program of its own')
            # the emulated machine is some fifty times slower than a real one, and handing a picture to the desktop is what a program
            # there is slowest at: the film is given the time it takes to open, and a picture a second is what it shows. The sound
            # must come through whole all the same, and the pictures must be the film's and move
            def bars(p): return [int(((np.abs(p - np.array(c)).max(2)) < 48).sum()) for c in ((255, 0, 255), (0, 255, 255), (255, 255, 0), (0, 255, 0), (0, 0, 255))]
            # the list goes by name: film.mp4, film.mpg
            for kind, hz, keys in (('MP4 film', 2000, []), ('MPEG-1 film', 1500, ['esc', 'down'])):
                for c in keys: q.press(c, settle=3)
                a = size(); t0 = time.time(); q.press('ret', settle=2); p1 = shot('media-image-video-%d' % hz)
                while min(bars(p1)) <= 3000 and time.time() - t0 < 60:
                    time.sleep(2); p1 = shot('media-image-video-%d' % hz)
                t1 = time.time() - t0
                check(min(bars(p1)) > 3000, '%s: its colour bars are on the screen after %.0f s (%s dots of magenta, cyan, yellow, green, blue)' % (kind, t1, bars(p1)))
                moved = 0
                while time.time() - t0 < t1 + 30:
                    time.sleep(2); p2 = shot('media-image-video2-%d' % hz); moved = int((np.abs(p1 - p2).max(2) > 60).sum())
                    if moved > 200: break
                check(moved > 200, '%s: a little later the picture is another one (%d dots differ)' % (kind, moved))
                # opening takes the emulator longer than the film lasts: listen until most of it was heard
                while True:
                    b = size(); k = tones(heard(a, b), hz)
                    if k >= 24 or time.time() - t0 > t1 + 45: break
                    time.sleep(2)
                np.fromfile(OUT, dtype='<i2')[a * 2:b * 2].tofile('build/media-image-%d.raw' % hz)
                check(k >= 20, '%s: its sound is heard: %d Hz for %.1f s of its 7, in the %.1f that passed' % (kind, hz, k / 4, (b - a) / 44100))
                time.sleep(12); p3 = shot('media-image-video3-%d' % hz)
                check(min(bars(p3)) > 20000, '%s: its last picture stays on the screen, whole (%s)' % (kind, bars(p3)))
            check(q.alive() and 'NEOS-PANIC' not in q.dbg(), 'the system is still up')
        finally:
            open('build/media-image-boot.log', 'w').write(q.dbg()); q.close()
finally:
    os.environ.pop('NEOS_PKG', None)
    subprocess.run(['tools/build-os.sh'], check=True, stdout=subprocess.DEVNULL)
print('media in the image: ' + ('all passed' if not fails else '%d FAILED' % len(fails)))
sys.exit(1 if fails else 0)
