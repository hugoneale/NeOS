#!/usr/bin/env python3
"""Boots the NeOS kernel in QEMU with each supported sound card (Intel HDA, AC'97), records what the card plays to a
WAV file on the host and checks it: a tone, a muted tone that must stay silent, then the boot chime, which is compared
with the original recording.
python3 tests/test_audio.py [hda|second|ac97 ...]"""
import os, subprocess, sys, tempfile, wave
import numpy as np

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
BIN = os.path.join(ROOT, 'build', 'neos.bin')
CHIME = os.path.join(ROOT, 'assets', 'audio', 'neos-boot-chime.wav')
# second: a card without anything on it comes first, as a graphics card's does when no screen with sound is connected
CARDS = {'hda': ['-device', 'intel-hda', '-device', 'hda-output,audiodev=snd0'],
         'second': ['-device', 'intel-hda,id=none', '-device', 'ich9-intel-hda,id=real', '-device', 'hda-output,bus=real.0,audiodev=snd0'],
         'ac97': ['-device', 'AC97,audiodev=snd0']}
fails = []

def check(name, cond, detail=''):
    print(('PASS ' if cond else 'FAIL ') + name)
    if not cond:
        fails.append(name)
        if detail: print(detail)

def regions(x, rate, thr=300, gap=0.15):
    """(start, end) in seconds of stretches louder than thr, merging pauses shorter than gap"""
    loud = np.abs(x) > thr
    idx = np.nonzero(loud)[0]
    out = []
    for i in idx:
        if out and i - out[-1][1] < gap * rate: out[-1][1] = i
        else: out.append([i, i])
    return [(a / rate, b / rate) for a, b in out]

def run(card):
    wav = tempfile.mktemp(suffix='.wav')
    cmd = ['qemu-system-x86_64', '-kernel', BIN, '-m', '256M', '-display', 'none', '-serial', 'stdio',
           '-device', 'isa-debug-exit,iobase=0xf4,iosize=4', '-no-reboot', '-append', 'audtest',
           '-audiodev', 'wav,id=snd0,path=%s,out.frequency=44100,out.channels=2,out.format=s16' % wav] + CARDS[card]
    r = subprocess.run(cmd, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, timeout=120)
    return r.stdout, wav

def main():
    if not os.path.exists(BIN): sys.exit('build first: tools/build.sh')
    for card in sys.argv[1:] or list(CARDS):
        print('== sound card', card)
        out, wav = run(card)
        for key in ('audio device found and initialised', 'audio: mixer plays a tone', 'audio: the ring position advances',
                    'audio: a muted tone stays silent', 'audio: the boot chime plays through', 'audio: voices finish'):
            check(card + ': kernel: ' + key, 'ok  ' + key in out, out[-600:])
        check(card + ': no FAIL lines', 'FAIL' not in out, out[-600:])
        if not os.path.exists(wav):
            check(card + ': capture written', False); continue
        w = wave.open(wav)
        rate = w.getframerate()
        d = np.frombuffer(w.readframes(w.getnframes()), '<i2').astype(float).reshape(-1, w.getnchannels())
        m = d.mean(axis=1)
        reg = [r for r in regions(m, rate) if r[1] - r[0] > 0.1]
        print('  regions:', [(round(a, 2), round(b, 2)) for a, b in reg])
        # tone (0.5 s) and chime (4 s); the muted tone and the eight short voices must not appear as long regions
        chime = [r for r in reg if r[1] - r[0] > 2.5]
        tone = [r for r in reg if 0.3 < r[1] - r[0] < 1.2]
        check(card + ': a 0.5 s tone', len(tone) >= 1 and abs((tone[0][1] - tone[0][0]) - 0.5) < 0.2, str(reg))
        check(card + ': the muted tone is silent', len(tone) == 1, str(reg))
        check(card + ': a chime of about 4 s', len(chime) == 1 and 3.0 < chime[0][1] - chime[0][0] < 4.3, str(reg))
        if chime:
            s = int(chime[0][0] * rate)
            seg = m[s:s + 4 * rate]
            ref = wave.open(CHIME)
            r = np.frombuffer(ref.readframes(ref.getnframes()), '<i2').astype(float)
            r = np.interp(np.arange(0, len(r) / ref.getframerate(), 1 / rate), np.arange(len(r)) / ref.getframerate(), r)
            n = min(len(seg), len(r))
            # align by cross correlation (FFT) within +-150 ms, then compare
            pad = int(.15 * rate)
            seg = m[max(0, s - pad):s + 4 * rate + pad]
            N = 1 << 20
            cc = np.fft.irfft(np.fft.rfft(seg, N) * np.conj(np.fft.rfft(r, N)), N)
            lag = int(np.argmax(cc[:len(seg)]))
            al = seg[lag:lag + len(r)]
            n = min(len(al), len(r))
            corr = np.corrcoef(al[:n], r[:n])[0, 1]
            check(card + ': chime matches the recording (corr %.3f)' % corr, corr > 0.9)
            def peak(x):
                f = np.abs(np.fft.rfft(x[:2 * rate])); return np.fft.rfftfreq(2 * rate, 1 / rate)[np.argmax(f)]
            check(card + ': chime pitch peak %.0f Hz vs %.0f Hz' % (peak(al), peak(r)), abs(peak(al) - peak(r)) < 20)
    print('\n%d failed' % len(fails) if fails else '\nall audio tests passed')
    sys.exit(1 if fails else 0)

main()
