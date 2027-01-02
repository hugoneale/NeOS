#!/usr/bin/env python3
"""The sound driver outside the kernel, as a module: loaded, used, ended and started again without a restart, at the kernel.

Boots the kernel in QEMU with the `sndtest` switch (kernel/ktest10.p) and build/mod/sound.mod as a boot module, once with an Intel
HDA card and once with AC'97, and records what the card plays to a WAV file on the host. The kernel's own sound drivers stay out of
the run: the drivers, the mixer and the chime come from the signed package and run as a process in ring 3. The kernel must take
the module in, start it because the machine has a card, play the chime through it, mend a fault in the middle of a chime, and
take it out and load it again twice with nothing left behind and a counting thread never missing a beat. The recording must
hold what was asked for: four whole chimes that match the original, the one cut short by the fault, and silence while the
driver is out. A third boot without a card must start nothing.
python3 tests/test_sound.py [hda|second|ac97 ...]"""
import os, re, subprocess, sys, tempfile, wave
import numpy as np
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
BIN = os.path.join(ROOT, 'build', 'neos.bin')
MOD = os.path.join(ROOT, 'build', 'mod', 'sound.mod')
CHIME = os.path.join(ROOT, 'assets', 'audio', 'neos-boot-chime.wav')
CARDS = {'hda': ['-device', 'intel-hda', '-device', 'hda-output,audiodev=snd0'],
         # a laptop's: a card without anything on it comes first
         'second': ['-device', 'intel-hda,id=none', '-device', 'ich9-intel-hda,id=real', '-device', 'hda-output,bus=real.0,audiodev=snd0'],
         'ac97': ['-device', 'AC97,audiodev=snd0']}
fails = []

def check(name, cond, detail=''):
    print(('PASS ' if cond else 'FAIL ') + name, flush=True)
    if not cond:
        fails.append(name)
        if detail: print(detail)

def regions(x, rate, thr=300, gap=0.15):
    """(start, end) in seconds of stretches louder than thr, merging pauses shorter than gap"""
    idx = np.nonzero(np.abs(x) > thr)[0]
    out = []
    for i in idx:
        if out and i - out[-1][1] < gap * rate: out[-1][1] = i
        else: out.append([i, i])
    return [(a / rate, b / rate) for a, b in out]

def boot(card):
    wav = tempfile.mktemp(suffix='.wav')
    cmd = ['qemu-system-x86_64', '-kernel', BIN, '-m', '256M', '-display', 'none', '-serial', 'stdio', '-nic', 'none',
           '-device', 'isa-debug-exit,iobase=0xf4,iosize=4', '-no-reboot', '-append', 'sndtest', '-initrd', MOD]
    if card: cmd += ['-audiodev', 'wav,id=snd0,path=%s,out.frequency=44100,out.channels=2,out.format=s16' % wav] + CARDS[card]
    try: o = subprocess.run(cmd, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, timeout=240).stdout
    except subprocess.TimeoutExpired as e: o = (e.stdout or b'').decode(errors='replace') + '\n(timed out)'
    return o, wav

def chime_corr(m, rate, start):
    """how well the recording from `start` matches the original chime, aligned within 150 ms"""
    ref = wave.open(CHIME)
    r = np.frombuffer(ref.readframes(ref.getnframes()), '<i2').astype(float)
    r = np.interp(np.arange(0, len(r) / ref.getframerate(), 1 / rate), np.arange(len(r)) / ref.getframerate(), r)
    s = int(start * rate); pad = int(.15 * rate)
    seg = m[max(0, s - pad):s + 4 * rate + pad]
    N = 1 << 20
    cc = np.fft.irfft(np.fft.rfft(seg, N) * np.conj(np.fft.rfft(r, N)), N)
    lag = int(np.argmax(cc[:len(seg)]))
    al = seg[lag:lag + len(r)]
    n = min(len(al), len(r))
    return np.corrcoef(al[:n], r[:n])[0, 1] if n > rate else 0.0

def main():
    if not os.path.exists(BIN) or not os.path.exists(MOD): sys.exit('build first: tools/build.sh')
    for card in sys.argv[1:] or list(CARDS):
        print('== sound card', card)
        o, wav = boot(card); tail = o[-2500:]
        check(card + ': the signed sound driver is taken in', re.search(r'module package 0: \d+', o) is not None and 'ok  sound module: the signed' in o, tail)
        check(card + ': a module that is only known does not touch the card', 'ok  sound module: known but not loaded' in o, tail)
        check(card + ': it is started because the card is there', 'ok  sound module: loaded exactly when' in o and 'modules started for this machine: 1' in o, tail)
        k = re.search(r'sound card found by the module: (\d)', o)
        check(card + ': the driver, in its own process, finds the card', k is not None and int(k[1]) == (2 if card == 'ac97' else 1) and 'ok  sound module: the loaded driver finds' in o, tail)
        check(card + ': the chime plays through it', 'ok  sound module: the chime plays through' in o, tail)
        check(card + ': a fault in the middle of a chime is mended by the watcher, nothing else stops, and it plays again', 'ok  sound module: a fault in the middle' in o, tail)
        check(card + ': taken out three times: process gone, card quiet, not started again, nothing else stopped',
              o.count('ok  sound module: taken out while running') == 2 and 'ok  sound module: nothing is left behind' in o, tail)
        check(card + ': loaded again twice without a restart, the chime each time', o.count('ok  sound module: loaded again without a restart') == 2, tail)
        fr = re.findall(r'pages free with the module out: (\d+)', o)
        if fr: print('   pages free after each taking out: ' + ', '.join(fr))
        check(card + ': no FAIL lines, no kernel panic', 'FAIL' not in o and 'NEOS-PANIC' not in o and 'all tests passed' in o, tail)
        if not os.path.exists(wav):
            check(card + ': recording written', False); continue
        w = wave.open(wav); rate = w.getframerate()
        m = np.frombuffer(w.readframes(w.getnframes()), '<i2').astype(float).reshape(-1, w.getnchannels()).mean(axis=1)
        os.remove(wav)
        reg = [r for r in regions(m, rate) if r[1] - r[0] > 0.1]
        print('   heard:', [(round(a, 2), round(b, 2)) for a, b in reg])
        whole = [r for r in reg if 3.0 < r[1] - r[0] < 4.3]
        cut = [r for r in reg if 0.4 < r[1] - r[0] < 2.0]
        check(card + ': four whole chimes are heard', len(whole) == 4, str(reg))
        check(card + ': and the one the fault cut short, after the first', len(cut) == 1 and len(whole) >= 2 and whole[0][1] < cut[0][0] < whole[1][0], str(reg))
        cs = [chime_corr(m, rate, a) for a, _ in whole]
        check(card + ': each whole chime matches the original (%s)' % ', '.join('%.3f' % c for c in cs), len(cs) > 0 and min(cs) > 0.9)
        if len(whole) == 4:
            gaps = [whole[i + 1][0] - whole[i][1] for i in (1, 2)]
            check(card + ': silence while the driver is out (%.1f s and %.1f s)' % tuple(gaps), min(gaps) > 1.5)
    if len(sys.argv) < 2:
        print('== no sound card')
        o, _ = boot(None); tail = o[-2500:]
        check('no card: the driver is taken in and nothing is started', 'modules started for this machine: 0' in o and 'ok  sound module: loaded exactly when' in o, tail)
        check('no card: the driver stays out and can be forgotten', 'ok  sound module: no card' in o, tail)
        check('no card: no FAIL lines, no kernel panic', 'FAIL' not in o and 'NEOS-PANIC' not in o and 'all tests passed' in o, tail)
    print('\n%d failed' % len(fails) if fails else '\nthe sound driver is loaded, used, ended and started again without a restart')
    sys.exit(1 if fails else 0)

main()
