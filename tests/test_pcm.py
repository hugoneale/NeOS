#!/usr/bin/env python3
"""Sound from programs: a program in ring 3 hands its own samples to the sound service and the card plays them.

Boots the kernel in QEMU with the switches `sndtest pcm` (kernel/ktest12.p) and build/mod/sound.mod as a boot module, once with an
Intel HDA card and once with AC'97, and records what the card plays to a WAV file on the host. user/sndplay.p links to
/run/sound and plays a tone that climbs, each sample made by a whole-number rule this test knows too: three seconds at the card's
rate, which must arrive at the card bit for bit; three on one channel at half the rate, which must arrive as the mixer's straight
lines between its samples, bit for bit; three with a pause of half a second and half the volume after it; two programs at once;
and one that was not given the right to, which must be refused. No stream may run dry or lose a frame.
python3 tests/test_pcm.py [hda|ac97 ...]"""
import os, re, subprocess, sys, tempfile, wave
import numpy as np
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
BIN = os.path.join(ROOT, 'build', 'neos.bin')
MOD = os.path.join(ROOT, 'build', 'mod', 'sound.mod')
CARDS = {'hda': ['-device', 'intel-hda', '-device', 'hda-output,audiodev=snd0'], 'ac97': ['-device', 'AC97,audiodev=snd0']}
fails = []

def check(name, cond, detail=''):
    print(('PASS ' if cond else 'FAIL ') + name, flush=True)
    if not cond:
        fails.append(name)
        if detail: print(detail)

def boot(card):
    wav = tempfile.mktemp(suffix='.wav')
    cmd = ['qemu-system-x86_64', '-kernel', BIN, '-m', '256M', '-display', 'none', '-serial', 'stdio', '-nic', 'none',
           '-device', 'isa-debug-exit,iobase=0xf4,iosize=4', '-no-reboot', '-append', 'sndtest pcm', '-initrd', MOD,
           '-audiodev', 'wav,id=snd0,path=%s,out.frequency=44100,out.channels=2,out.format=s16' % wav] + CARDS[card]
    try: o = subprocess.run(cmd, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, timeout=300).stdout
    except subprocess.TimeoutExpired as e: o = (e.stdout or b'').decode(errors='replace') + '\n(timed out)'
    return o, wav

def tone(n):
    """what user/sndplay.p plays: a triangle whose pace goes up by one every 32 samples"""
    k = np.arange(1, n + 1); st = 200 + np.concatenate([[0], np.cumsum((k & 31) == 0)[:-1]])
    t = np.cumsum(st) & 65535
    return np.where(t < 32768, t - 16384, 49152 - t)

def stretches(a, gap=0.1):
    """[first, last] frames of each stretch of sound, pauses shorter than gap joined"""
    out = []
    for i in np.nonzero(np.abs(a).max(1) > 0)[0]:
        if out and i - out[-1][1] < gap * 44100: out[-1][1] = i
        else: out.append([i, i])
    return out

def main():
    if not os.path.exists(BIN) or not os.path.exists(MOD): sys.exit('build first: tools/build.sh')
    for card in sys.argv[1:] or list(CARDS):
        print('== sound card', card)
        o, wav = boot(card); tail = o[-2500:]
        for line, what in (('three seconds at the card\'s rate, never dry', 'a program plays three seconds and its stream never runs dry'),
                           ('one channel at half the card\'s rate', 'one channel at half the rate'), ('paused, then on at half the volume', 'pause, go on, volume'),
                           ('two programs at once', 'two programs at once'), ('not given the right is refused', 'a program without the right is refused'),
                           ('the service is well and silent afterwards', 'the service is well and silent afterwards')):
            check(card + ': ' + what, ('ok  sound from a program' in o or 'ok  sound from' in o) and re.search(r'ok  sound from[^\n]*' + re.escape(line), o) is not None, tail)
        check(card + ': a program may not set the card\'s volume (it ends with 0 only when that was refused)', o.count('a program that plays sound ended with 0') == 4, tail)
        check(card + ': no FAIL lines, no kernel panic', 'FAIL' not in o and 'NEOS-PANIC' not in o and 'all tests passed' in o, tail)
        if not os.path.exists(wav):
            check(card + ': recording written', False); continue
        w = wave.open(wav)
        a = np.frombuffer(w.readframes(w.getnframes()), '<i2').astype(int).reshape(-1, 2); os.remove(wav)
        st = stretches(a)
        print('   heard: ' + ', '.join('%.2f to %.2f s' % (x / 44100, y / 44100) for x, y in st))
        check(card + ': five stretches of sound are heard', len(st) == 5, str(st))
        if len(st) != 5: continue
        # the program sends whole messages of 62 frames: a few more than three seconds
        n = -(-132300 // 62) * 62; g = tone(n)
        s = a[st[0][0]:st[0][1] + 1]
        check(card + ': three seconds arrive at the card bit for bit, left and right opposed',
              len(s) == n and (s[:, 0] == g).all() and (s[:, 1] == -g).all())
        # half the rate: every other frame is a sample, those between lie half way (rounded down), and either may come first
        n = -(-66150 // 62) * 62 * 2
        x = tone(n // 2); nxt = np.concatenate([x[1:], [0]]); mid = x + ((nxt - x) >> 1)
        want = np.stack([x, mid], 1).reshape(-1)
        # when the mixer stood between two frames as the sound began, one frame half way up from silence comes first
        s = a[st[1][0]:st[1][1] + 1]; ok = False
        for lead in (0, 1):
            k = s[lead:]
            ok = ok or (len(k) == n and (k[:, 0] == want).all() and (k[:, 1] == want).all() and (lead == 0 or s[0, 0] == x[0] >> 1))
        check(card + ': one channel at half the rate arrives as straight lines between its samples, on both sides', ok)
        d = [(y - x) / 44100 for x, y in st]; gap = (st[3][0] - st[2][1]) / 44100
        p1 = np.abs(a[st[2][0]:st[2][1]]).max(); p2 = np.abs(a[st[3][0]:st[3][1]]).max()
        check(card + ': the pause: 1.5 s of sound, half a second of silence (%.2f s), 1.5 s at half the volume (%d, then %d)' % (gap, p1, p2),
              abs(d[2] - 1.5) < 0.03 and abs(d[3] - 1.5) < 0.03 and 0.45 < gap < 0.9 and 16000 < p1 <= 16384 and abs(p2 * 2 - p1) < 200)
        s = a[st[4][0]:st[4][1]]
        check(card + ': two programs at once are heard together for three seconds', abs(d[4] - 3.0) < 0.2 and np.abs(s).max() > 20000)
    print()
    if fails:
        print('FAILED: ' + '; '.join(fails)); sys.exit(1)
    print('programs play their own sound through the sound service')

main()
