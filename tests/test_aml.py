#!/usr/bin/env python3
"""The ACPI interpreter (kernel/aml.p), run as a Linux program on made-up hardware.
suite   tests/aml/suite.asl: methods that check themselves, compiled with iasl. Where ACPICA's own acpiexec is installed the
        same methods are run there first, so that a check that is itself wrong is found
tables  the tables of 26 real laptops (19 from HP), listed in tests/aml/real.txt and fetched from a public collection: each
        loads and starts with exactly the errors noted there, and on one of them a made-up battery is read through the
        laptop's own firmware code
Run: tests/test_aml.py [suite] [tables]   (needs iasl: apt install acpica-tools)"""
import glob, os, re, shutil, struct, subprocess, sys, time, urllib.parse
os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
which = [a for a in sys.argv[1:] if not a.startswith('--')] or ['suite', 'tables']
fails = []
def check(ok, what):
    print(('PASS ' if ok else 'FAIL ') + what, flush=True)
    if not ok: fails.append(what)
subprocess.run(['tools/build_amlhost.sh'], check=True, stdout=subprocess.DEVNULL)

def pack(tables):
    """tables: whole ACPI tables (with their 36-byte headers), the DSDT first"""
    out = b'AMLH' + struct.pack('<I', len(tables))
    for t in tables: out += struct.pack('<II', len(t) - 36, t[8]) + t[36:]
    return out
def run(tables, cmds, timeout=120):
    r = subprocess.run(['build/aml-host'], input=pack(tables) + ('\n'.join(cmds) + '\n').encode(), capture_output=True, timeout=timeout)
    return r.returncode, r.stdout.decode('latin-1').splitlines()
def asl(src):
    out = 'build/aml/' + os.path.basename(src)[:-4]
    os.makedirs('build/aml', exist_ok=True)
    r = subprocess.run(['iasl', '-p', out, src], capture_output=True, text=True)
    if r.returncode: print(r.stdout[-3000:], r.stderr[-2000:]); sys.exit('iasl failed on ' + src)
    return open(out + '.aml', 'rb').read()

def suite():
    t = asl('tests/aml/suite.asl')
    names = sorted(set(re.findall(r'Method \((T\d\d\d)', open('tests/aml/suite.asl').read())))
    if shutil.which('acpiexec'):
        r = subprocess.run(['acpiexec', '-b', ';'.join('execute \\' + n for n in names), 'build/aml/suite.aml'], capture_output=True, text=True, timeout=300)
        got = dict(re.findall(r'Evaluation of \\(T\d\d\d) returned object[^\n]*\n\s*\[Integer\] = ([0-9A-Fa-f]+)', r.stdout))
        bad = [n for n in names if int(got.get(n, 'ff'), 16) != 0]
        check(not bad, 'the %d checks hold under ACPICA itself (%s)' % (len(names), ', '.join('%s=%s' % (n, got.get(n)) for n in bad) or 'all 0'))
    rc, out = run([t], ['I'] + ['E \\' + n for n in names] + ['E \\_SB.DEV0.INIT', 'E \\_SB.DEV1.INIT', 'S'])
    res = dict(l.split(' ', 1) for l in out if l.startswith('\\'))
    check(rc == 0 and not [l for l in out if l.startswith('L')], 'the table loads (%s)' % '; '.join(l for l in out if l.startswith('L')))
    for n in names: check(res.get('\\' + n) == '0x0', '%s (%s)' % (n, res.get('\\' + n)))
    check(res.get('\\_SB.DEV0.INIT') == '0x1' and res.get('\\_SB.DEV1.INIT') == '0x0', 'a device that is there is told so, one that is not is left alone')
    s = [l for l in out if l.startswith('S ')][0].split()
    rc, out2 = run([t], ['I'] + ['E \\' + n for n in names] * 3 + ['S'])
    s2 = [l for l in out2 if l.startswith('S ')][0].split()
    check(s[1:3] == s2[1:3], 'running everything three times keeps no more names or memory than once (%s, %s)' % (s[1:3], s2[1:3]))

def real_tables(name, path, commit):
    """the DSDT and SSDTs of one machine, in the order its firmware lists them; fetched once and kept in build/"""
    d = 'build/aml-real/' + name
    if not os.path.exists(d + '/dsdt.dat'):
        os.makedirs(d, exist_ok=True)
        url = 'https://raw.githubusercontent.com/linuxhw/ACPI/%s/%s' % (commit, urllib.parse.quote(path))
        for attempt in range(4):
            r = subprocess.run(['curl', '-sSfL', '--max-time', '120', '-o', d + '/dump.txt', url])
            if r.returncode == 0: break
            time.sleep(2 << attempt)
        else: return None
        subprocess.run(['acpixtract', '-a', 'dump.txt'], cwd=d, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        os.remove(d + '/dump.txt')
    num = lambda f: int(re.search(r'(\d+)', os.path.basename(f)).group(1))
    return [open(f, 'rb').read() for f in [d + '/dsdt.dat'] + sorted(glob.glob(d + '/ssdt*.dat'), key=num)]

def tables():
    lines = [l.strip() for l in open('tests/aml/real.txt') if l.strip() and not l.startswith('#')]
    commit = lines[0][1:]
    got = 0
    for l in lines[1:]:
        name, nbat, nerr, path = l.split('|')
        ts = real_tables(name, path, commit)
        if ts is None: print('OPEN %s: could not be fetched' % name, flush=True); continue
        got += 1
        rc, out = run(ts, ['I', 'B', 'S'])
        b = ([l for l in out if l.startswith('B ')] or ['B -'])[0].split()
        s = ([l for l in out if l.startswith('S ')] or ['S - - -'])[0].split()
        check(rc == 0 and b[1] == nbat and s[3] == nerr, '%s: %d tables (%d KiB) load and start, %s battery devices, %s errors (expected %s and %s)'
              % (name, len(ts), sum(map(len, ts)) >> 10, b[1], s[3], nbat, nerr))
        if name == 'hp-laptop-15-dy2': dy2(ts)
    check(got >= 20, 'real tables could be fetched (%d of %d)' % (got, len(lines) - 1))

def dy2(ts):
    """HP Laptop 15-dy2 (2021): the made-up embedded controller is given a battery, register by register as this laptop's own
    tables read them, and the firmware's methods must turn that into the right numbers"""
    ec = {0xa4: 1,                       # a battery is in
          0x70: 0x10, 0x71: 0x0e,        # designed for 3600 mAh
          0x72: 0x48, 0x73: 0x0d,        # 3400 mAh when last full
          0x74: 0x88, 0x75: 0x2c,        # 11.4 V by design
          0x82: 1,                       # discharging
          0x83: 0x24, 0x84: 0xfa,        # -1500 mA
          0x85: 0xa4, 0x86: 0x06,        # 1700 mAh left
          0x87: 0x5c, 0x88: 0x2b}        # 11.1 V now
    setup = ['I'] + ['C %x %x' % kv for kv in ec.items()] + ['M 6d17047d 1']
    rc, out = run(ts, setup + ['B', 'E \\_SB.BAT0._BST', 'C 40 1', 'C 82 2', 'C 83 e8', 'C 84 3', 'B', 'C a4 0', 'B'])
    b = [l.split()[2:] for l in out if l.startswith('B ')]
    # present, percent, state, rate mW, remaining mWh, full, design, mV, unit, mains, minutes, lid, errors
    check(b[0] == '1 50 1 17100 19380 38760 41040 11100 0 0 68 1 0'.split(), 'HP 15-dy2 on battery: 50 %%, 17.1 W out, 68 minutes left (%s)' % ' '.join(b[0]))
    check('\\_SB.BAT0._BST [0x1, 0x42CC, 0x4BB4, 0x2B5C]' in out, 'its _BST gives discharging, 17100 mW, 19380 mWh, 11100 mV')
    check(b[1] == '1 50 2 11400 19380 38760 41040 11100 0 1 102 1 0'.split(), 'plugged in: charging at 11.4 W, mains on, 102 minutes to full (%s)' % ' '.join(b[1]))
    check(b[2][:2] == ['0', '-1'] and b[2][9] == '1', 'battery taken out: none present, no percentage, still on mains (%s)' % ' '.join(b[2]))

for w in which: globals()[w]()
print('%d failed' % len(fails) if fails else 'all AML tests passed')
sys.exit(1 if fails else 0)
