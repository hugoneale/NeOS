#!/usr/bin/env python3
"""Music, Video and Recorder (pkg/music, pkg/video, pkg/recorder) in the simulator: the real desktop with the three apps inside it,
driven by keys and clicks; songs and films are put into the file system byte by byte. There is no sound card in the simulator, so the
sound goes nowhere and the clock says how far it is (media/play.p); tests/test_media_image.py hears the same apps in the booted system.
  Music     lists a folder, plays WAV, MP3, Ogg Vorbis and FLAC, goes on to the next song by itself, pauses, jumps, repeats,
            refuses a file that is not sound
  Video     lists films, plays one with sound in step with its clock, the picture on the screen is the one ffmpeg makes of that
            moment, pauses, jumps back, ends, plays a silent film by the ticks
  Recorder  records (in the simulator a steady tone stands in for the microphone), writes a WAV of the right length, plays it,
            records in two channels, deletes only after asking; Music then plays the recording
Run: python3 tests/test_media_apps.py   (ffmpeg, numpy and Pillow needed; about a minute)"""
import os, subprocess, sys, tempfile
import numpy as np
from PIL import Image
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, 'tools')); os.chdir(ROOT)
from shotlib import Sc
import shot
fails = []
def check(ok, what):
    print(('PASS ' if ok else 'FAIL ') + what, flush=True)
    if not ok: fails.append(what)

TMP = tempfile.mkdtemp()
def ff(name, args):
    p = os.path.join(TMP, name)
    subprocess.run(['ffmpeg', '-y', '-loglevel', 'error'] + args + [p], check=True)
    return open(p, 'rb').read()
def tone(hz, secs): return ['-f', 'lavfi', '-i', 'sine=frequency=%d:duration=%s' % (hz, secs)]

class P(Sc):
    """a script that also reads cells: read(name, window, cell, values it may hold) -> go() says which it held"""
    def __init__(s): super().__init__(); s.reads = []
    def read(s, name, win, cell, cand):
        cand = list(cand); s.reads.append((name, len(s.c), cand))
        s.c.append('E 11 0 987654321')       # never true: it marks where the lines of this read are
        s.c += ['E 11 %d %d' % (win * 128 + cell, v) for v in cand]
        return s
    def size(s, name, ino, cand):
        cand = list(cand); s.reads.append((name, len(s.c), cand))
        s.c.append('E 11 0 987654321'); s.c += ['E 12 %d %d' % (ino, v) for v in cand]
        return s
    def put(s, ino, data): s.c += ['W %d 256' % ino] + ['W %d %d' % (ino, b) for b in data]; return s
    def go(s, prefix=None):
        lines = shot.login() + s.c
        p = subprocess.run(['build/neos-sim'], input=open('build/assets.bin', 'rb').read() + ('\n'.join(lines) + '\n').encode(), capture_output=True)
        bad = set(int(l[1:]) for l in p.stderr.decode(errors='replace').split() if len(l) == 5 and l[0] == 'F' and l[1:].isdigit())
        base = len(shot.login())
        # the simulator prints the last four digits of a failed line's number
        def hits(d): return {name: [v for i, v in enumerate(cand) if (base + at + 1 + i + d) % 10000 not in bad] for name, at, cand in s.reads}
        ds = [d for d in range(-2, 4) if all((base + at + d) % 10000 in bad for _, at, _ in s.reads)]
        if not ds: raise SystemExit('the simulator did not run the script: ' + p.stderr.decode(errors='replace')[-300:])
        # the right count of lines is the one with which a read finds one value
        d = max(ds, key=lambda d: sum(len(h) == 1 for h in hits(d).values()))
        out = {name: (h[0] if len(h) == 1 else None) for name, h in hits(d).items()}
        frames, o, i = [], p.stdout, 0
        while i < len(o):
            parts = o[i:i + 20].split(b'\n', 3); w, h = map(int, parts[1].split()); hl = len(parts[0]) + len(parts[1]) + len(parts[2]) + 3
            frames.append(Image.frombytes('RGB', (w, h), o[i + hl:i + hl + w * h * 3])); i += hl + w * h * 3
        if prefix:
            for k, f in enumerate(frames): f.save('%s%d.png' % (prefix, k))
        return out, frames

W = 3                      # the app's window: the Terminal, opened first, is 2
small = range(0, 8)
def term(cmds):
    s = P().app('term').t(8)
    for c in cmds: s.typ(c, 1).key(13, 0, 3)
    return s

# the number the system gives the first file made in a new folder: it depends on what the image brings along, so it is asked for
def first_file():
    s = term(['mkdir Probe', 'echo ' + 'p' * 56 + ' > Probe/p'])
    for i in range(8, 200): s.size('i%d' % i, i, [56, 57])
    r, _ = s.go()
    got = [i for i in range(8, 200) if r['i%d' % i] is not None]
    if len(got) != 1: raise SystemExit('cannot tell which number a new file gets: %s' % got)
    return got[0]
F0 = first_file()

# ------------------------------------------------------------------ Music
wav = ff('a.wav', tone(440, 2) + ['-ar', '8000', '-ac', '1'])
mp3 = ff('b.mp3', tone(660, 2) + ['-ar', '22050', '-ac', '2', '-b:a', '32k', '-metadata', 'title=Second Song', '-metadata', 'artist=The Testers'])
ogg = ff('c.ogg', tone(550, 2) + ['-ar', '22050', '-ac', '1', '-c:a', 'libvorbis', '-q:a', '0'])
flac = ff('d.flac', tone(330, 2) + ['-ar', '8000', '-ac', '1'])
ST, CUR, SEL, N, VOL, REP, SHUF, EOF_, ERR, RATE, TOTAL, POS, KIND, PLAYED, T10 = 0, 1, 2, 5, 6, 7, 8, 12, 13, 14, 15, 16, 17, 28, 29
s = P().app('term').t(8).app('music').t(10)
s.read('n', 2 + 1, N, small).read('st', 3, ST, small)
r, _ = s.go()
check(r['n'] == 0 and r['st'] == 0, 'Music opens with nothing to play and says where songs go')

s = term(['mkdir Music', 'echo x > Music/a.wav', 'echo x > Music/b.mp3', 'echo x > Music/c.ogg', 'echo x > Music/d.flac', 'echo x > Music/e.mp3', 'echo x > Music/notes.txt'])
s.put(F0, wav).put(F0 + 1, mp3).put(F0 + 2, ogg).put(F0 + 3, flac)
s.app('music').t(10).read('n', W, N, small).shot()
heard8k = [k * 8000 // 30 for k in range(0, 70)]
s.key(13).t(20).read('st1', W, ST, small).read('cur1', W, CUR, small).read('kind1', W, KIND, small).read('rate1', W, RATE, [8000, 22050, 44100]).read('tot1', W, TOTAL, [16000])
s.read('pos1', W, POS, heard8k)
s.t(60).read('cur2', W, CUR, small).read('kind2', W, KIND, small).read('rate2', W, RATE, [8000, 22050, 44100]).read('played2', W, PLAYED, small).shot()
s.key(ord('n')).t(10).read('cur3', W, CUR, small).read('kind3', W, KIND, small)
s.key(ord('n')).t(10).read('cur4', W, CUR, small).read('kind4', W, KIND, small)
s.key(32).t(3).read('st5', W, ST, small).read('pos5a', W, T10, range(0, 60)).t(20).read('pos5b', W, T10, range(0, 60))
s.key(32).t(15).read('st6', W, ST, small).read('pos6', W, T10, range(0, 60))
s.key(200).t(4).read('pos7', W, T10, range(0, 60))                                     # five seconds back: the start
s.key(ord('+')).read('vol8', W, VOL, range(0, 101)).key(ord('-')).key(ord('-')).read('vol9', W, VOL, range(0, 101))
s.key(ord('r')).read('rep', W, REP, small)
s.t(70).read('cur10', W, CUR, small).read('played10', W, PLAYED, range(0, 20))            # d ends, e cannot be played
s.read('err10', W, ERR, small).read('st10', W, ST, small)
s.key(202).key(202).key(202).key(202).key(203).key(13).t(6).read('cur11', W, CUR, small).read('st11', W, ST, small)  # up to the top, one down, Enter
s.click(400, 455).t(6).read('cur12', W, CUR, small)                                        # a click on the first row
s.key(ord('s')).read('shuf', W, SHUF, small)
r, fr = s.go('build/media-music-')
check(r['n'] == 5, 'Music lists the five sound files of the folder and leaves out the text file (%s)' % r['n'])
check(r['st1'] == 1 and r['cur1'] == 0 and r['kind1'] == 1 and r['rate1'] == 8000 and r['tot1'] == 16000, 'Enter plays the first: a WAV, 8000 a second, two seconds long')
check(r['pos1'] is not None and 4000 <= r['pos1'] <= 6000, 'after 20 ticks it is two thirds of a second in (%s frames)' % r['pos1'])
check(r['cur2'] == 1 and r['kind2'] == 3 and r['rate2'] == 22050 and r['played2'] == 2, 'when the song ends the next one starts by itself: an MP3')
check(r['cur3'] == 2 and r['kind3'] == 4, 'N goes to the next: Ogg Vorbis')
check(r['cur4'] == 3 and r['kind4'] == 2, 'and again: FLAC')
check(r['st5'] == 2 and r['pos5a'] is not None and r['pos5a'] == r['pos5b'], 'Space pauses: the place stands still (%s)' % r['pos5a'])
check(r['st6'] == 1 and r['pos6'] is not None and r['pos6'] > r['pos5b'], 'Space again goes on (%s)' % r['pos6'])
check(r['pos7'] is not None and r['pos7'] < 3, 'the left arrow jumps back five seconds, here to the start (%s)' % r['pos7'])
check(r['vol8'] == 85 and r['vol9'] == 75, 'plus and minus change how loud it is')
check(r['rep'] == 1, 'R turns on playing the list again and again')
check(r['err10'] == 1 and r['st10'] == 0 and r['played10'] == 4, 'a file that is not sound is not played, and Music says so')
check(r['cur11'] == 1 and r['st11'] == 1, 'the arrows walk the list and Enter plays the one they are on')
check(r['cur12'] == 0, 'a click on a row plays that song')
check(r['shuf'] == 1, 'S turns on playing in any order')

m4a = ff('s.m4a', tone(440, 2) + ['-ar', '16000', '-ac', '1', '-c:a', 'aac', '-b:a', '24k'])
s = term(['mkdir Music', 'echo x > Music/a.m4a']); s.put(F0, m4a)
s.app('music').t(10).read('n', W, N, small).key(13).t(20).read('st', W, ST, small).read('kind', W, KIND, small).read('rate', W, RATE, [16000, 44100]).read('t', W, T10, range(0, 60))
r, _ = s.go()
check(r['n'] == 1 and r['st'] == 1 and r['kind'] == 5 and r['rate'] == 16000 and r['t'] is not None and r['t'] >= 5, 'an .m4a song (AAC) is listed and plays')

# ------------------------------------------------------------------ Video
film = ff('f.mpg', ['-f', 'lavfi', '-i', 'testsrc=size=320x240:rate=25:duration=4'] + tone(440, 4) + ['-c:v', 'mpeg1video', '-b:v', '150k', '-c:a', 'mp2', '-b:a', '32k', '-ar', '22050', '-ac', '1', '-f', 'mpeg'])
silent = ff('g.m1v', ['-f', 'lavfi', '-i', 'testsrc2=size=160x120:rate=25:duration=2', '-c:v', 'mpeg1video', '-b:v', '100k', '-f', 'mpeg1video'])
subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-i', os.path.join(TMP, 'f.mpg'), os.path.join(TMP, 'fr%03d.png')], check=True)
# pictures are compared at a quarter of their dots: the desktop paints the film larger dot by dot, which moves its edges a little
def frame(k): return np.asarray(Image.open(os.path.join(TMP, 'fr%03d.png' % (k + 1))).convert('RGB').resize((160, 120), Image.BOX), dtype=np.int16)
VST, VN, VSEL, VSND, VPOS, VMS, VPW, VPH, VZ, VERR, VSHOWN, VPIC, VW, VH, VHASSND, VDROP = 0, 3, 4, 7, 38, 39, 17, 18, 19, 22, 27, 28, 31, 32, 35, 36
s = term(['mkdir Videos', 'echo x > Videos/trial.mpg', 'echo x > Videos/silent.m1v', 'echo x > Videos/broken.mpg'])
s.put(F0, film).put(F0 + 1, silent)
s.app('video').t(10).read('n', W, VN, small).read('st0', W, VST, small).shot()
s.key(203).key(203).key(13).t(40).shot()                                                   # silent, trial: the third is the film with sound
s.read('st1', W, VST, small).read('w', W, VW, [320, 160]).read('h', W, VH, [240, 120]).read('ms', W, VMS, range(30, 50)).read('hassnd', W, VHASSND, small)
s.read('shown1', W, VSHOWN, range(0, 200)).read('pos1', W, VPOS, range(0, 60)).read('pw', W, VPW, range(0, 641)).read('ph', W, VPH, range(0, 481)).read('z', W, VZ, range(0, 801))
s.key(32).t(3).read('st2', W, VST, small).read('shown2a', W, VSHOWN, range(0, 200)).t(20).read('shown2b', W, VSHOWN, range(0, 200))
s.key(200).t(3).read('pos3', W, VPOS, range(0, 60)).shot()                               # paused, five seconds back: the first picture shows
s.key(32).t(150).read('st4', W, VST, small).read('drop', W, VDROP, range(0, 200)).read('pos4', W, VPOS, range(0, 60))
s.key(32).t(10).read('st5', W, VST, small).read('pos5', W, VPOS, range(0, 60))           # at the end: again from the start
s.key(27).t(3).read('st6', W, VST, small)
s.key(202).key(13).t(30).read('st7', W, VST, small).read('hassnd7', W, VHASSND, small).read('w7', W, VW, [320, 160]).read('shown7', W, VSHOWN, range(0, 200)).shot()
s.t(50).read('st8', W, VST, small)
s.key(27).t(3).key(202).key(202).key(13).t(5).read('st9', W, VST, small).read('err9', W, VERR, small)   # the broken one
r, fr = s.go('build/media-video-')
check(r['n'] == 3 and r['st0'] == 0, 'Video lists the three films of the folder')
check(r['st1'] == 1 and r['w'] == 320 and r['h'] == 240 and r['hassnd'] == 1 and r['ms'] is not None, 'Enter plays one: 320 x 240, with sound, about four seconds long (%s tenths)' % r['ms'])
check(r['shown1'] is not None and r['pos1'] is not None and abs(r['shown1'] - r['pos1'] * 2.5) <= 4, 'it shows the pictures in step with its clock: %s pictures after %s tenths of a second' % (r['shown1'], r['pos1']))
def on_screen(shot_, pw, ph, ks):
    """how far the film's place on the screen is from the nearest of the pictures ks, and which that is. The window is drawn about
    190, 140 from the corner of the screen, its title bar is 44 high and the place for the picture 818 x 484; the film goes over at
    its own size and the desktop paints it larger, in the middle"""
    a = np.asarray(shot_, dtype=np.int16); z = min(818 * 100 // pw, 490 * 100 // ph); dw, dh = pw * z // 100, ph * z // 100
    best = (999.0, -1)
    for dx in range(-3, 4):
        for dy in range(-3, 4):
            x0, y0 = 191 + (818 - dw) // 2 + dx, 184 + (490 - dh) // 2 + dy
            got = np.asarray(Image.fromarray(a[y0:y0 + dh, x0:x0 + dw].astype(np.uint8)).resize((160, 120), Image.BOX), dtype=np.int16)
            best = min(best, min((float(np.abs(got - frame(k)).mean()), k) for k in ks))
    return best
ok, how = False, ''
if r['pw'] and r['ph'] and len(fr) >= 2:
    k0 = (r['pos1'] or 0) * 25 // 10
    best = on_screen(fr[1], r['pw'], r['ph'], range(max(k0 - 5, 0), min(k0 + 5, 99)))
    ok, how = best[0] < 4, 'picture %d of the film, %.1f of 255 apart on average' % (best[1], best[0])
check(ok, 'what is on the screen is the picture ffmpeg makes of that moment (%s)' % how)
check(r['pw'] == 320 and r['ph'] == 240, 'the film goes to the desktop at its own size, 320 x 240, and is painted larger there')
check(r['st2'] == 2 and r['shown2a'] is not None and r['shown2a'] == r['shown2b'], 'Space pauses: no more pictures (%s)' % r['shown2a'])
ok = len(fr) >= 3 and bool(r['pw']) and on_screen(fr[2], r['pw'], r['ph'], [0, 1, 2])[0] < 4
check(ok and r['pos3'] is not None and r['pos3'] < 3, 'a jump back while paused shows the first picture at once')
check(r['st4'] == 3 and r['pos4'] is not None, 'the film plays to its end and stops there (%s tenths)' % r['pos4'])
check(r['drop'] is not None and r['drop'] <= 2, 'hardly a picture was left out for being late (%s)' % r['drop'])
check(r['st5'] == 1 and r['pos5'] is not None and r['pos5'] < 10, 'Space at the end plays it again from the start')
check(r['st6'] == 0, 'Esc goes back to the list')
check(r['st7'] == 1 and r['hassnd7'] == 0 and r['w7'] == 160 and r['shown7'] is not None and 20 <= r['shown7'] <= 28, 'a silent film plays by the ticks: %s pictures in a second' % r['shown7'])
check(r['st8'] == 3, 'and ends after its two seconds')
check(r['st9'] == 0 and r['err9'] == 1, 'a file that is not a film is not played, and Video says so')

# an MP4 film: H.264 pictures, some of them from both sides, and AAC sound; larger than the desktop's store of pictures
film4 = ff('f.mp4', ['-f', 'lavfi', '-i', 'testsrc=size=720x540:rate=25:duration=4'] + tone(440, 4) + ['-c:v', 'libx264', '-pix_fmt', 'yuv420p', '-x264-params', 'threads=1:bframes=2:keyint=25', '-c:a', 'aac', '-b:a', '64k', '-ar', '44100', '-ac', '1'])
subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-i', os.path.join(TMP, 'f.mp4'), os.path.join(TMP, 'fr%03d.png')], check=True)
s = term(['mkdir Videos', 'echo x > Videos/new.mp4', 'echo x > Videos/other.mov']).put(F0, film4).put(F0 + 1, film4[:9000])
s.app('video').t(10).read('n', W, VN, small).key(13).t(40).shot()
s.read('st1', W, VST, small).read('w', W, VW, [720, 640]).read('h', W, VH, [540, 480]).read('ms', W, VMS, range(30, 50)).read('hassnd', W, VHASSND, small)
s.read('shown1', W, VSHOWN, range(0, 200)).read('pos1', W, VPOS, range(0, 60)).read('pw', W, VPW, range(0, 641)).read('ph', W, VPH, range(0, 481))
s.key(32).t(3).key(200).t(3).read('pos3', W, VPOS, range(0, 60)).shot().key(32).t(150).read('st4', W, VST, small).read('drop', W, VDROP, range(0, 200))
s.key(27).t(3).key(203).key(13).t(5).read('st9', W, VST, small).read('err9', W, VERR, small)
r, fr = s.go('build/media-video4-')
check(r['n'] == 2, 'Video lists .mp4 and .mov files')
check(r['st1'] == 1 and r['w'] == 720 and r['h'] == 540 and r['hassnd'] == 1 and r['ms'] is not None, 'an MP4 film plays: 720 x 540, with sound, about four seconds long (%s tenths)' % r['ms'])
check(r['shown1'] is not None and r['pos1'] is not None and abs(r['shown1'] - r['pos1'] * 2.5) <= 4, 'its pictures come in step with the clock: %s pictures after %s tenths of a second' % (r['shown1'], r['pos1']))
ok, how = False, ''
if r['pw'] and r['ph'] and len(fr) >= 1:
    k0 = (r['pos1'] or 0) * 25 // 10; best = on_screen(fr[0], r['pw'], r['ph'], range(max(k0 - 5, 0), min(k0 + 5, 99)))
    ok, how = best[0] < 5, 'picture %d of the film, %.1f of 255 apart on average' % (best[1], best[0])
check(ok, 'what is on the screen is the picture ffmpeg makes of that moment (%s)' % how)
check(r['pos3'] is not None and r['pos3'] < 3 and len(fr) >= 2 and on_screen(fr[1], r['pw'], r['ph'], [0, 1, 2])[0] < 5, 'a jump back to the start shows the first picture')
check(r['st4'] == 3 and r['drop'] is not None and r['drop'] <= 4, 'it plays to its end, and hardly a picture is left out (%s)' % r['drop'])
check(r['st9'] == 0 and r['err9'] == 1, 'an MP4 file cut short before its tables is not played, and Video says so')

# ------------------------------------------------------------------ Recorder, and Music with what it recorded
RST, RRATE, RCH, RN, RCNT, RERR, RMODE, RSAVED, RASK = 0, 1, 2, 3, 5, 8, 9, 12, 19
s = P().app('term').t(8).app('recorder').t(10).read('st0', W, RST, small).read('cnt0', W, RCNT, small).shot()
s.key(32).t(60).read('st1', W, RST, small).read('rate1', W, RRATE, [22050, 44100]).read('ch1', W, RCH, small).read('n1', W, RN, [k * 735 for k in range(40, 90)]).shot()
s.key(32).t(50).read('st2', W, RST, small).read('saved2', W, RSAVED, small).read('cnt2', W, RCNT, small)
sizes = [44 + k * 735 * 2 for k in range(40, 90)]
s.size('size2', F0, sizes)
s.key(13).t(20).read('st3', W, RST, small).t(80).read('st4', W, RST, small)
s.click(190 + 24 + 118 + 55, 140 + 44 + 18 + 96 + 18).read('mode', W, RMODE, small)          # the button "Music": two channels
s.key(32).t(30).read('ch5', W, RCH, small).read('rate5', W, RRATE, [22050, 44100]).key(32).t(50).read('saved5', W, RSAVED, small).read('cnt5', W, RCNT, small)
s.size('size5', F0 + 1, [44 + k * 1470 * 4 for k in range(15, 60)])
by = 140 + 580 - 78 + 18
s.click(190 + 24 + 108 + 50, by).read('ask', W, RASK, small).click(190 + 24 + 108 + 50, by).t(50).read('cnt6', W, RCNT, small)    # Delete, then the same place again: Keep
s.click(190 + 24 + 108 + 50, by).click(190 + 24 + 218 + 50, by).t(50).read('cnt7', W, RCNT, small).shot()                         # Delete, then Delete
s.app('music').t(10).read('mn', 4, N, small).key(13).t(10).read('mst', 4, ST, small).read('mkind', 4, KIND, small).read('mrate', 4, RATE, [8000, 22050, 44100])
r, fr = s.go('build/media-recorder-')
check(r['st0'] == 0 and r['cnt0'] == 0, 'Recorder opens with no recordings')
check(r['st1'] == 1 and r['rate1'] == 22050 and r['ch1'] == 1 and r['n1'] is not None and abs(r['n1'] - 44100) < 3000, 'Space records: voice, one channel at 22050 a second, %s frames after two seconds' % r['n1'])
check(r['st2'] == 0 and r['saved2'] == 1 and r['cnt2'] == 1, 'Space again stops and the recording is in the list')
check(r['size2'] is not None and r['n1'] is not None and r['size2'] >= 44 + r['n1'] * 2, 'the file is a WAV of that length (%s bytes)' % r['size2'])
check(r['st3'] == 2 and r['st4'] == 0, 'Enter plays it back, to its end')
check(r['mode'] == 1 and r['ch5'] == 2 and r['rate5'] == 44100 and r['saved5'] == 2 and r['cnt5'] == 2 and r['size5'] is not None, 'the choice Music records two channels at the full rate (%s bytes for a second)' % r['size5'])
check(r['ask'] == 1 and r['cnt6'] == 2, 'Delete asks first, and a second press on the same place keeps the recording')
check(r['cnt7'] == 1, 'Delete and then Delete removes it')
check(r['mn'] == 1 and r['mst'] == 1 and r['mkind'] == 1 and r['mrate'] in (22050, 44100), 'Music finds the recording in the same folder and plays it')
print('media apps: ' + ('all passed' if not fails else '%d FAILED' % len(fails)))
sys.exit(1 if fails else 0)
