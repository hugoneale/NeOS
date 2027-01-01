#!/usr/bin/env python3
"""Sound from programs: a program in ring 3 hands its own samples to the sound service and the card plays them.

Boots the kernel in QEMU with the switches `sndtest pcm` (kernel/ktest12.p) and build/mod/sound.mod as a boot module, once with an
Intel HDA card and once with AC'97, and records what the card plays to a WAV file on the host. user/sndplay.p links to
/run/sound and plays a tone that climbs, each sample made by a whole-number rule this test knows too: three seconds at the card's
rate, which must arrive at the card bit for bit; three on one channel at half the rate, which must arrive as the mixer's straight
lines between its samples, bit for bit; three with a pause of half a second and half the volume after it; two programs at once;
one that was not given the right to, which must be refused; and three seconds with little delay (a
game's), of which never more than 62 ms are sent and not heard yet. No stream may run dry or lose a frame.

Then recording (`sndtest pcm rec`, user/sndrec.p): QEMU's microphone is fed from a file, at its true pace, by SDL's file sound
driver: 440 Hz on the left and 660 Hz on the right. A program must hear just that on two channels and sound on one, lose
nothing, and a second program must be told that another is recording. On a card without an input it must be told so.
python3 tests/test_pcm.py [hda|ac97 ...]   (QEMU with its SDL sound module: qemu-system-gui, which tools/setup.sh installs)"""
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
    """The emulated PC's clock counts its own instructions (-icount), and the card's clock with it. A stream with little delay has
    less than 62 ms in hand: on the host's clock it ran dry whenever the host did not run QEMU for that long, whatever NeOS did.
    Now only what NeOS does decides, each start is the same as the one before, and it takes a third of the time"""
    wav = tempfile.mktemp(suffix='.wav')
    cmd = ['qemu-system-x86_64', '-kernel', BIN, '-m', '256M', '-display', 'none', '-serial', 'stdio', '-nic', 'none',
           '-device', 'isa-debug-exit,iobase=0xf4,iosize=4', '-no-reboot', '-append', 'sndtest pcm', '-initrd', MOD,
           '-icount', 'shift=1,sleep=off', '-audiodev', 'wav,id=snd0,path=%s,out.frequency=44100,out.channels=2,out.format=s16' % wav] + CARDS[card]
    try: o = subprocess.run(cmd, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, timeout=300).stdout
    except subprocess.TimeoutExpired as e: o = (e.stdout or b'').decode(errors='replace') + '\n(timed out)'
    return o, wav

RECCARDS = {'hda': [('line in', ['-device', 'intel-hda', '-device', 'hda-duplex,audiodev=snd0']), ('microphone', ['-device', 'intel-hda', '-device', 'hda-micro,audiodev=snd0']),
                    ('no input', ['-device', 'intel-hda', '-device', 'hda-output,audiodev=snd0'])],
            'ac97': [('microphone', ['-device', 'AC97,audiodev=snd0'])]}
def boot_rec(dev):
    """boot with a microphone that hears 440 Hz on the left and 660 Hz on the right"""
    d = tempfile.mkdtemp(); t = np.arange(44100 * 60) / 44100
    np.stack([12000 * np.sin(2 * np.pi * 440 * t), 12000 * np.sin(2 * np.pi * 660 * t)], 1).astype('<i2').tofile(os.path.join(d, 'in.raw'))
    env = dict(os.environ, SDL_AUDIODRIVER='disk', SDL_DISKAUDIOFILE=os.path.join(d, 'out.raw'), SDL_DISKAUDIOFILEIN=os.path.join(d, 'in.raw'))
    cmd = ['qemu-system-x86_64', '-kernel', BIN, '-m', '256M', '-display', 'none', '-serial', 'stdio', '-nic', 'none',
           '-device', 'isa-debug-exit,iobase=0xf4,iosize=4', '-no-reboot', '-append', 'sndtest pcm rec', '-initrd', MOD,
           '-audiodev', 'sdl,id=snd0,in.frequency=44100,in.format=s16,in.channels=2,out.frequency=44100,out.format=s16,out.channels=2'] + dev
    try: o = subprocess.run(cmd, stdin=subprocess.DEVNULL, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, timeout=300, env=env).stdout
    except subprocess.TimeoutExpired as e: o = (e.stdout or b'').decode(errors='replace') + '\n(timed out)'
    for f in os.listdir(d): os.remove(os.path.join(d, f))
    os.rmdir(d)
    return o

def recording(card):
    for name, dev in RECCARDS[card]:
        o = boot_rec(dev); tail = o[-1500:]; who = '%s, %s: ' % (card, name)
        two = re.search(r'heard on two channels: (-?\d+)', o); one = re.search(r'heard on one channel: (-?\d+)', o)
        two = int(two[1]) if two else -1; one = int(one[1]) if one else -1
        if name == 'no input':
            check(who + 'a program that wants to record is told there is nothing to record from', two == 19 and one == 19 and 'NEOS-PANIC' not in o, tail)
            continue
        l, r = (two - 1000000) // 1000, (two - 1000000) % 1000
        check(who + 'a program records two seconds on two channels and hears 440 Hz left and 660 Hz right (%d, %d), nothing lost' % (l, r),
              two > 1000000 and abs(l - 440) <= 2 and abs(r - 660) <= 2, tail)
        check(who + 'and on one channel the two together', one > 1000000 and (one - 1000000) // 1000 == (one - 1000000) % 1000 > 400, tail)
        check(who + 'a second program is told that another records, and the first goes on', 'ok  recording: a second program is told' in o, tail)
        check(who + 'a program that may only play is refused the microphone', 'ok  a program that may play and was not given the microphone' in o, tail)
        check(who + 'no FAIL lines, no kernel panic', 'FAIL' not in o and 'NEOS-PANIC' not in o and 'all tests passed' in o, tail)

def tone(n):
    """what user/sndplay.p plays: a triangle whose pace goes up by one every 32 samples"""
    k = np.arange(1, n + 1); st = 200 + np.concatenate([[0], np.cumsum((k & 31) == 0)[:-1]])
    t = np.cumsum(st) & 65535
    return np.where(t < 32768, t - 16384, 49152 - t)

CODEC = 2048     # frames in the buffer of QEMU's emulated HDA codec (8192 bytes)
def same(s, g, card):
    """(s is g, left and right opposed; how many of the emulated codec's buffers are missing). When the machine under the emulator stands
    still for 46 ms, that codec finds its buffer full and drops it whole (hda_audio_output_cb in QEMU's hw/audio/hda-codec.c). NeOS has handed
    over every frame then, so up to two such holes of exactly this size are allowed; anything else that is missing or changed is not"""
    i = lost = 0
    while True:
        k = min(len(s) - i, len(g) - i - lost * CODEC); part = g[i + lost * CODEC:][:k]
        bad = np.flatnonzero((s[i:i + k, 0] != part) | (s[i:i + k, 1] != -part))
        if not len(bad): return len(s) + lost * CODEC == len(g), lost
        i += int(bad[0]); lost += 1
        if card != 'hda' or lost > 2: return False, lost

def stretches(a, gap=0.1):
    """[first, last] frames of each stretch of sound, pauses shorter than gap joined"""
    out = []
    for i in np.nonzero(np.abs(a).max(1) > 0)[0]:
        if out and i - out[-1][1] < gap * 44100: out[-1][1] = i
        else: out.append([i, i])
    return out

def late(s, g):
    """is s the tone g with nothing but silence put in, and how often? Where it is not, the place in g"""
    i = j = n = 0
    while j < len(g):
        m = min(len(s) - i, len(g) - j); bad = np.flatnonzero(s[i:i + m] != g[j:j + m])
        if not len(bad): return m == len(g) - j, n, j + m
        i += int(bad[0]); j += int(bad[0]); k = i
        while k < len(s) and s[k] == 0: k += 1
        if k == i: return False, n, j
        i = k; n += 1
    return True, n, j

def main():
    if not os.path.exists(BIN) or not os.path.exists(MOD): sys.exit('build first: tools/build.sh')
    for card in sys.argv[1:] or list(CARDS):
        print('== sound card', card)
        o, wav = boot(card); tail = o[-2500:]
        for line, what in (('three seconds at the card\'s rate, never dry', 'a program plays three seconds and its stream never runs dry'),
                           ('one channel at half the card\'s rate', 'one channel at half the rate'), ('paused, then on at half the volume', 'pause, go on, volume'),
                           ('two programs at once', 'two programs at once'), ('not given the right is refused', 'a program without the right is refused'),
                           ('little delay', 'with little delay, never more than 62 ms ahead of what is heard, and never dry'),
                           ('late again and again', 'a program that is late again and again'),
                           ('the service is well and silent afterwards', 'the service is well and silent afterwards')):
            check(card + ': ' + what, ('ok  sound from a program' in o or 'ok  sound from' in o) and re.search(r'ok  sound from[^\n]*' + re.escape(line), o) is not None, tail)
        check(card + ': a program may not set the card\'s volume (it ends with 0 only when that was refused)', o.count('a program that plays sound ended with 0') == 6, tail)
        check(card + ': no FAIL lines, no kernel panic', 'FAIL' not in o and 'NEOS-PANIC' not in o and 'all tests passed' in o, tail)
        if not os.path.exists(wav):
            check(card + ': recording written', False); continue
        w = wave.open(wav)
        a = np.frombuffer(w.readframes(w.getnframes()), '<i2').astype(int).reshape(-1, 2); os.remove(wav)
        st = stretches(a)
        print('   heard: ' + ', '.join('%.2f to %.2f s' % (x / 44100, y / 44100) for x, y in st))
        check(card + ': seven stretches of sound are heard', len(st) == 7, str(st))
        if len(st) != 7: continue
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
        n = -(-132300 // 62) * 62; g = tone(n); s = a[st[5][0]:st[5][1] + 1]
        ok, lost = same(s, g, card)
        check(card + ': the stream with little delay arrives bit for bit too' + (', but for %d of the emulated card\'s own buffers' % lost if lost else ''), ok, str(len(s) - n))
        ok, gaps, at = late(a[st[6][0]:st[6][1] + 1, 0], g[:n])
        check(card + ': what a late program sends is heard late and whole (%d silences)' % gaps, ok and gaps >= 5, 'frames are missing from %d on' % at)
    for card in sys.argv[1:] or list(CARDS):
        print('== recording,', card)
        recording(card)
    print()
    if fails:
        print('FAILED: ' + '; '.join(fails)); sys.exit(1)
    print('programs play their own sound through the sound service, and record')

main()
