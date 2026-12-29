#!/usr/bin/env python3
"""The ACPI interpreter (kernel/aml.p), run as a Linux program on made-up hardware.
suite   tests/aml/suite.asl: methods that check themselves, compiled with iasl. Where ACPICA's own acpiexec is installed the
        same methods are run there first, so that a check that is itself wrong is found
tables  every set of real tables in tests/aml/real: loads without an error, and the battery methods give what a battery gives
Run: tests/test_aml.py [suite] [tables]   (needs iasl: apt install acpica-tools)"""
import glob, os, re, shutil, struct, subprocess, sys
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

def tables():
    sets = sorted(glob.glob('tests/aml/real/*'))
    check(bool(sets), 'there are real tables to try (%d)' % len(sets))
    for d in sets:
        ts = [open(f, 'rb').read() for f in sorted(glob.glob(d + '/*.dat'), key=lambda f: (not os.path.basename(f).startswith('dsdt'), f))]
        want = open(d + '/expect.txt').read().split('\n') if os.path.exists(d + '/expect.txt') else []
        cmds = [l[2:] for l in want if l.startswith('> ')]
        rc, out = run(ts, cmds or ['I', 'S'])
        bad = [l for l in out if l.startswith('L') or '!' in l.split(' ', 1)[-1][:1]]
        check(rc == 0 and not [l for l in out if l.startswith('L')], '%s: %d tables load (%s)' % (os.path.basename(d), len(ts), '; '.join(bad[:3])))
        for l in want:
            if l.startswith('= '): check(l[2:] in out, '%s: %s' % (os.path.basename(d), l[2:]))

for w in which: globals()[w]()
print('%d failed' % len(fails) if fails else 'all AML tests passed')
sys.exit(1 if fails else 0)
