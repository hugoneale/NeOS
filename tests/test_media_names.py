#!/usr/bin/env python3
"""media/medname.p: what a film's file is, from its name and its folders. Each line: the path, then what has to come out."""
import os, struct, subprocess, sys, tempfile, random
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from sound_host import ROOT, PL, HEAD
MAIN = '''
fn main -> i64 !os
  d = static VD
  n = 0
  loop
    s = slice d n 1048576
    r = syscall 0 0 s
    if r <= 0
      break
    end
    n += r
  end
  a = 0
  m = static MNN
  t = static MNT
  for i 0 n
    if d[i] == 10
      z = i - a
      q = slice d a z
      k = mn_read(q, z)
      o = slice m 0 64
      r = syscall 1 1 o
      o = slice t 0 256
      r = syscall 1 1 o
      a = i + 1
    end
  end
  ret 0
endfn
'''
F, E, O = 1, 2, 3
# path: kind, title, year, season, episode, last, name of the episode
NAMES = [
 ('The Long Tide (2019).mp4', F, 'The Long Tide', 2019, 0, 0, 0, ''),
 ('The.Long.Tide.2019.1080p.BluRay.x264-GRP.mp4', F, 'The Long Tide', 2019, 0, 0, 0, ''),
 ('the_long_tide.mp4', F, 'the long tide', 0, 0, 0, 0, ''),
 ('Blade Runner 2049 (2017).mp4', F, 'Blade Runner 2049', 2017, 0, 0, 0, ''),
 ('Blade.Runner.2049.2017.2160p.UHD.BluRay.x265.mp4', F, 'Blade Runner 2049', 2017, 0, 0, 0, ''),
 ('1917.mp4', F, '1917', 0, 0, 0, 0, ''),
 ('1917.2019.720p.mp4', F, '1917', 2019, 0, 0, 0, ''),
 ('2012 (2009).mp4', F, '2012', 2009, 0, 0, 0, ''),
 ("Charlotte's Web.mp4", F, "Charlotte's Web", 0, 0, 0, 0, ''),
 ("Charlottes.Web.2006.WEB.DL.mp4", F, 'Charlottes Web', 2006, 0, 0, 0, ''),
 ("Charlotte's Web 1080p.mp4", F, "Charlotte's Web", 0, 0, 0, 0, ''),
 ('Harbour Lights WEB x264.mp4', F, 'Harbour Lights', 0, 0, 0, 0, ''),
 ('Mr. Robot and the Sea.mp4', F, 'Mr. Robot and the Sea', 0, 0, 0, 0, ''),
 ('S.W.A.T. (2003).mp4', F, 'S.W.A.T.', 2003, 0, 0, 0, ''),
 ('(500) Days of Summer (2009).mp4', F, '500 Days of Summer', 2009, 0, 0, 0, ''),
 ('Harbour Lights 1080p.mp4', F, 'Harbour Lights', 0, 0, 0, 0, ''),
 ('Harbour Lights [1080p] [x264].mp4', F, 'Harbour Lights', 0, 0, 0, 0, ''),
 ('Long Way Round (2004)/movie.mp4', F, 'Long Way Round', 2004, 0, 0, 0, ''),
 ('Long Way Round (2004)/Long Way Round.mp4', F, 'Long Way Round', 2004, 0, 0, 0, ''),
 ('Films/Harbour.mp4', F, 'Harbour', 0, 0, 0, 0, ''),
 ('Films 2019/Harbour.mp4', F, 'Harbour', 0, 0, 0, 0, ''),
 ('Aviator.1080i.mpg', F, 'Aviator', 0, 0, 0, 0, ''),
 ('Ama\u0301lie \u2013 L\u00e9on.mp4', F, 'Ama\u0301lie \u2013 L\u00e9on', 0, 0, 0, 0, ''),
 ('no extension', F, 'no extension', 0, 0, 0, 0, ''),
 ('Blue.Harbour.S02E05.The.Tide.1080p.WEB.h264.mp4', E, 'Blue Harbour', 0, 2, 5, 0, 'The Tide'),
 ('Blue Harbour - S02E05 - The Tide.mp4', E, 'Blue Harbour', 0, 2, 5, 0, 'The Tide'),
 ('Blue Harbour (2019) - S01E01 - Pilot.mp4', E, 'Blue Harbour', 2019, 1, 1, 0, 'Pilot'),
 ('blue harbour 2x05 the tide.mp4', E, 'blue harbour', 0, 2, 5, 0, 'the tide'),
 ('Blue Harbour S01E01E02.mp4', E, 'Blue Harbour', 0, 1, 1, 2, ''),
 ('Blue Harbour S01E01-E03 Three at once.mp4', E, 'Blue Harbour', 0, 1, 1, 3, 'Three at once'),
 ('Blue Harbour s1 e4.mp4', E, 'Blue Harbour', 0, 1, 4, 0, ''),
 ('Blue Harbour S01 - E04 - Storm.mp4', E, 'Blue Harbour', 0, 1, 4, 0, 'Storm'),
 ('Blue Harbour Season 1 Episode 12 The Long Night.mp4', E, 'Blue Harbour', 0, 1, 12, 0, 'The Long Night'),
 ('Shows/Blue Harbour/Season 2/05 - The Tide.mp4', E, 'Blue Harbour', 0, 2, 5, 0, 'The Tide'),
 ('Shows/Blue Harbour/Series 2/5. The Tide.mp4', E, 'Blue Harbour', 0, 2, 5, 0, 'The Tide'),
 ('Shows/Blue Harbour (2019)/S02/S02E05.mp4', E, 'Blue Harbour', 2019, 2, 5, 0, ''),
 ('Blue Harbour Season 2/E05.mp4', E, 'Blue Harbour', 0, 2, 5, 0, ''),
 ('Blue Harbour/S02E05 The Tide.mp4', E, 'Blue Harbour', 0, 2, 5, 0, 'The Tide'),
 ('Blue Harbour/Specials/Blue Harbour S00E02.mp4', E, 'Blue Harbour', 0, 0, 2, 0, ''),
 ('[Group] Blue Harbour - 05 [1080p].mp4', E, 'Blue Harbour', 0, 1, 5, 0, ''),
 ('Blue Harbour - 05.mp4', E, 'Blue Harbour', 0, 1, 5, 0, ''),
 ('Blue.Harbour.S02E05.720p.[grp].mp4', E, 'Blue Harbour', 0, 2, 5, 0, ''),
 ('Blue.Harbour.S02E05.The.1920x1080.Problem.mp4', E, 'Blue Harbour', 0, 2, 5, 0, 'The 1920x1080 Problem'),
 ('Screen 1920x1080.mp4', F, 'Screen 1920x1080', 0, 0, 0, 0, ''),
 ('IMG_1234.mov', O, 'IMG 1234', 0, 0, 0, 0, ''),
 ('VID_20240501_120000.mp4', O, 'VID 20240501 120000', 2024, 0, 0, 0, ''),
 ('20240501_120000.mp4', O, '20240501 120000', 2024, 0, 0, 0, ''),
 ('2024-05-01 12.30.00.mp4', O, '2024-05-01 12.30.00', 2024, 0, 0, 0, ''),
 ('GX010042.mp4', O, 'GX010042', 0, 0, 0, 0, ''),
 ('Screen Recording 2026-12-30.mov', O, 'Screen Recording 2026-12-30', 0, 0, 0, 0, ''),
 ('WhatsApp Video 2026-12-30.mp4', O, 'WhatsApp Video 2026-12-30', 0, 0, 0, 0, ''),
 ('Clip of the day.mp4', F, 'Clip of the day', 0, 0, 0, 0, ''),
 ('Recording.mp4', F, 'Recording', 0, 0, 0, 0, ''),
]

def build():
    src = HEAD + subprocess.run([sys.executable, PL + '/bin/p', 'op', ROOT + '/media/medname.p'], stdout=subprocess.PIPE, check=True).stdout.decode()
    m = os.path.join(tempfile.mkdtemp(), 'm.p'); open(m, 'w').write(MAIN)
    src += subprocess.run([sys.executable, PL + '/bin/p', 'op', m], stdout=subprocess.PIPE, check=True).stdout.decode()
    r = subprocess.run([PL + '/bootstrap/pc-x86_64'], input=src.encode(), stdout=subprocess.PIPE, stderr=subprocess.PIPE)
    if r.returncode: sys.exit('compile: ' + r.stderr.decode() + r.stdout[:300].decode('latin1'))
    exe = os.path.join(os.path.dirname(m), 'names'); open(exe, 'wb').write(r.stdout); os.chmod(exe, 0o755)
    return exe

def read(exe, lines):
    r = subprocess.run([exe], input=b''.join(l + b'\n' for l in lines), stdout=subprocess.PIPE, timeout=60)
    assert r.returncode == 0, 'the program died (%d)' % r.returncode
    assert len(r.stdout) == 320 * len(lines), 'an answer is missing'
    out = []
    for i in range(len(lines)):
        b = r.stdout[i * 320:i * 320 + 320]; n = struct.unpack('<8q', b[:64])
        out.append((n[0], b[64:192].split(b'\0')[0].decode('utf-8', 'replace'), n[1], n[2], n[3], n[4], b[192:320].split(b'\0')[0].decode('utf-8', 'replace')))
    return out

def main():
    exe = build(); bad = 0
    for want, got in zip(NAMES, read(exe, [n[0].encode() for n in NAMES])):
        if want[1:] != got: bad += 1; print('WRONG', want[0], '\n   wanted', want[1:], '\n   got   ', got)
    print('%d names read, %d wrong' % (len(NAMES), bad))
    # whatever a name holds, the answer comes and every text ends in the middle of no letter
    rng = random.Random(5); lines = []
    bits = [b'S01E02', b' ', b'.', b'/', b'(', b')', b'[', b']', b'1999', b'-', b'x', b'\xc3\xa9', b'\xe2\x80\x93', b'1080p', b'Season 2', b'E', b's', b'99999999999', b'\xff', b'_', b'a' * 90]
    for _ in range(4000): lines.append(b''.join(rng.choice(bits) for _ in range(rng.randrange(0, 40))))
    for l, g in zip(lines, read(exe, lines)):
        assert g[0] in (1, 2, 3)
    print('4000 names of odd pieces: an answer each time')
    sys.exit(1 if bad else 0)

if __name__ == '__main__': main()
