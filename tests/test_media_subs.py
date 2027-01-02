#!/usr/bin/env python3
"""media/subs.p: the written words of a film (.srt, .vtt): when each piece comes and goes, and what it says."""
import os, random, struct, subprocess, sys, tempfile
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from sound_host import ROOT, PL, HEAD
MAIN = '''
fn sb_pull off:i64 n:i64 -> i64
  d = static VD
  o = static SBIN
  t = static TOUT
  n = imin(n, t.u64[15] - off)
  for i 0 n
    o[i] = d[off + i]
  end
  ret n
endfn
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
  t = static TOUT
  t.u64[15] = n
  k = sb_read(n)
  t.u64[0] = k
  for i 1 9
    t.u64[i] = sb_at(i * 1000)
  end
  o = slice t 0 72
  r = syscall 1 1 o
  w = static SBT
  for i 0 k
    for f 0 4
      t.u64[f] = sb_get(i, f)
    end
    o = slice t 0 32
    r = syscall 1 1 o
    a = sb_get(i, SB_TEXT)
    l = sb_get(i, SB_LEN)
    o = slice w a l
    r = syscall 1 1 o
  end
  ret 0
endfn
'''
def build():
    src, d = HEAD, tempfile.mkdtemp()
    open(d + '/m.p', 'w').write(MAIN)
    for f in (ROOT + '/media/subs.p', d + '/m.p'):
        src += subprocess.run([sys.executable, PL + '/bin/p', 'op', f], stdout=subprocess.PIPE, check=True).stdout.decode()
    r = subprocess.run([PL + '/bootstrap/pc-x86_64'], input=src.encode(), stdout=subprocess.PIPE, stderr=subprocess.PIPE)
    if r.returncode: open('/tmp/lib.p', 'w').write(src); sys.exit('compile: ' + r.stderr.decode() + r.stdout[:300].decode('latin1'))
    open(d + '/subs', 'wb').write(r.stdout); os.chmod(d + '/subs', 0o755)
    return d + '/subs'

def read(exe, data):
    r = subprocess.run([exe], input=data, stdout=subprocess.PIPE, timeout=20)
    if r.returncode: return None
    n, *at = struct.unpack('<9q', r.stdout[:72]); o = 72; out = []
    for _ in range(n):
        a, b, _, l = struct.unpack('<4q', r.stdout[o:o + 32]); out.append((a, b, r.stdout[o + 32:o + 32 + l].decode('utf-8', 'replace'))); o += 32 + l
    return out, at

SRT = '1\n00:00:01,000 --> 00:00:02,500\nHello <i>there</i>,\n- how are you?\n\n2\n00:00:03,250 --> 00:00:05,000\n{\\an8}3 < 4, café\n\n3\n01:02:03,5 --> 01:02:04,000\nLate\n'
WANT = [(1000, 2500, 'Hello there,\n- how are you?'), (3250, 5000, '3 < 4, café'), (3723500, 3724000, 'Late')]
AT = [0, 0, -1, 1, -1, -1, -1, -1]

def main():
    exe = build(); bad = 0
    def check(what, data, want, at=None):
        nonlocal bad
        g = read(exe, data); ok = g is not None and g[0] == want and (at is None or g[1] == at)
        print('right ' if ok else 'WRONG ', what, '' if ok else '\n   wanted %s %s\n   got    %s' % (want, at, g)); bad += not ok
    check('SubRip', SRT.encode(), WANT, AT)
    check('with the line ends of Windows', SRT.replace('\n', '\r\n').encode(), WANT, AT)
    check('with a mark in front', b'\xef\xbb\xbf' + SRT.encode(), WANT, AT)
    check('Latin-1', SRT.encode('latin1'), WANT, AT)
    check('UTF-16', SRT.encode('utf-16'), WANT, AT)
    check('UTF-16, high byte first', b'\xfe\xff' + SRT.encode('utf-16-be'), WANT, AT)
    check('letters of other scripts', SRT.replace('Late', 'Łódź 東京 😀').encode('utf-16'), WANT[:2] + [(3723500, 3724000, 'Łódź 東京 😀')])
    check('WebVTT', ('WEBVTT\n\nNOTE made by hand\n\nintro\n00:01.000 --> 00:02.500 align:start\n<v Anna>Hello there,</v>\n- how are you?\n\n00:00:03.250 --> 00:00:05.000\n3 < 4, café\n\n01:02:03.500 --> 01:02:04.000\nLate').encode(), WANT, AT)
    check('out of order', '2\n00:00:03,250 --> 00:00:05,000\nB\n\n1\n00:00:01,000 --> 00:00:02,500\nA\n'.encode(), [(1000, 2500, 'A'), (3250, 5000, 'B')], AT)
    check('one inside another', '1\n00:00:01,000 --> 00:00:08,000\nlong\n\n2\n00:00:02,000 --> 00:00:03,000\nshort\n'.encode(), [(1000, 8000, 'long'), (2000, 3000, 'short')], [0, 1, 0, 0, 0, 0, 0, -1])
    check('empty pieces and a time that runs backwards', '1\n00:00:01,000 --> 00:00:02,000\n\n2\n00:00:04,000 --> 00:00:03,000\nno\n\n3\n00:00:05,000 --> 00:00:06,000\n<b></b>\n\n4\n00:00:07,000 --> 00:00:08,000\nyes\n'.encode(), [(7000, 8000, 'yes')])
    check('no words at all', b'just a text\nwith --> an arrow\n' * 50, [])
    many = ''.join('%d\n%02d:%02d:%02d,000 --> %02d:%02d:%02d,900\nline %d\n\n' % (i, i // 3600, i // 60 % 60, i % 60, i // 3600, i // 60 % 60, i % 60, i) for i in range(5000))
    g = read(exe, many.encode()); ok = g is not None and len(g[0]) == 5000 and g[0][4321][2] == 'line 4321'; bad += not ok; print('right ' if ok else 'WRONG ', '5000 pieces')
    rng = random.Random(9); died = 0; base = SRT.encode() * 20
    for i in range(400):
        b = bytearray(base)
        for _ in range(rng.choice((1, 20, 200))): b[rng.randrange(len(b))] = rng.choice((0, 10, 13, 32, 58, 45, 62, 60, 123, 255, rng.randrange(256)))
        if i % 4 == 0: b[:2] = b'\xff\xfe'
        died += read(exe, bytes(b[:rng.randrange(len(b) + 1)])) is None
    print('400 damaged files: %d stopped the program' % died); bad += died
    sys.exit(1 if bad else 0)

if __name__ == '__main__': main()
