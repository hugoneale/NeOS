#!/usr/bin/env python3
"""The sound driver as a SmartDriver (svc/smartsnd.p, docs/SMART.md): it keeps more sound ready where its process comes too late for
what it was written with, and tries nothing where sound plays cleanly.

Boots the kernel in QEMU with `sndtest pcm smart` (p12_smart in kernel/ktest12.p) and a sound card. The chime plays for 25
seconds undisturbed: no gap, no trial. Then the kernel keeps the processor to itself for 150 ms once a second, which is longer
than the 139 ms the driver keeps ready as written: the driver has to find a level at which that is not heard, keep it, still
know it after its process was ended, and let go of it when told to forget. Switched off it must try nothing.
The emulated PC's clock counts its own instructions (-icount), so every run is the same.
python3 tests/test_smartsnd.py [hda|ac97 ...]   (build first: tools/build.sh)"""
import os, subprocess, sys
from concurrent.futures import ThreadPoolExecutor
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
BIN, MOD = (os.path.join(ROOT, 'build', *p) for p in (('neos.bin',), ('mod', 'sound.mod')))
CARDS = {'hda': ['-device', 'intel-hda', '-device', 'hda-output,audiodev=snd0'], 'ac97': ['-device', 'AC97,audiodev=snd0']}
WANT = [('while it plays cleanly nothing is tried', 'ok  smart sound: while it plays cleanly'),
        ('late again and again, it learns to keep more ready', 'ok  smart sound: late again and again'),
        ('as late as before, and no gap any more', 'ok  smart sound: as late as before'),
        ('its process ended and started again, it still knows', 'ok  smart sound: started again it still knows'),
        ('forgotten it is as written, switched off it tries nothing', 'ok  smart sound: forgotten it is as written'),
        ('it says what it does', 'smart sound: kept')]

def boot(card):
    cmd = ['qemu-system-x86_64', '-kernel', BIN, '-m', '256M', '-display', 'none', '-serial', 'stdio', '-nic', 'none',
           '-device', 'isa-debug-exit,iobase=0xf4,iosize=4', '-no-reboot', '-append', 'sndtest pcm smart', '-initrd', MOD,
           '-icount', 'shift=1,sleep=off', '-audiodev', 'none,id=snd0'] + CARDS[card]
    try: return subprocess.run(cmd, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, timeout=300).stdout
    except subprocess.TimeoutExpired as e: return (e.stdout or b'').decode(errors='replace') + '\n(timed out)'

if not os.path.exists(BIN) or not os.path.exists(MOD): sys.exit('build first: tools/build.sh')
fails = 0
cards = sys.argv[1:] or list(CARDS)
for card, o in zip(cards, ThreadPoolExecutor(2).map(boot, cards)):
    print('== sound card', card)
    for l in o.split('\n'):
        if 'smart sound' in l and 'ok  ' not in l: print('   ' + l.strip())
    bad = [n for n, w in WANT if w not in o]
    if 'FAIL' in o or 'NEOS-PANIC' in o or 'all tests passed' not in o: bad.append('no FAIL lines, no kernel panic')
    for n in [n for n, _ in WANT] + ['no FAIL lines, no kernel panic']: print('FAIL' if n in bad else 'PASS', card + ': ' + n)
    if bad: print(o[-2500:])
    fails += len(bad)
print('\n%d failed' % fails if fails else '\nthe sound driver learns where it has to, and only there')
sys.exit(fails > 0)
