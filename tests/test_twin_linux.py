#!/usr/bin/env python3
"""Twin Core, step T4 (kernel/hvlinux.p, docs/TWIN.md): an unchanged Linux kernel starts as a guest of NeOS, runs a program
from a RAM disk and asks for a restart. The kernel is the one Ubuntu ships (downloaded with apt, not kept in this repository),
the program is a static busybox.   python3 tests/test_twin_linux.py [--must]
Without the two packages the test says so and passes; with --must (CI) it fails."""
import glob, os, re, subprocess, sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
BIN = os.path.join(ROOT, 'build', 'neos.bin')
DIR = os.path.join(ROOT, 'build', 'twin')
MUST = '--must' in sys.argv

def fetch():
    """build/twin/vmlinuz and build/twin/busybox, from TWIN_KERNEL / TWIN_BUSYBOX or from Ubuntu's packages"""
    os.makedirs(DIR, exist_ok=True)
    k, b = os.path.join(DIR, 'vmlinuz'), os.path.join(DIR, 'busybox')
    for env, dst in (('TWIN_KERNEL', k), ('TWIN_BUSYBOX', b)):
        if os.environ.get(env): open(dst, 'wb').write(open(os.environ[env], 'rb').read())
    if not (os.path.exists(k) and os.path.exists(b)):
        try:
            out = subprocess.run(['apt-cache', 'depends', 'linux-image-virtual'], capture_output=True, text=True).stdout
            m = re.search(r'Depends: (linux-image-[\w.\-]+)', out)
            subprocess.run(['apt-get', 'download', m.group(1), 'busybox-static'], cwd=DIR, check=True, capture_output=True)
            for deb in glob.glob(os.path.join(DIR, '*.deb')):
                subprocess.run(['dpkg-deb', '-x', deb, os.path.join(DIR, 'x')], check=True)
            os.replace(glob.glob(os.path.join(DIR, 'x', 'boot', 'vmlinuz-*'))[0], k)
            os.replace(os.path.join(DIR, 'x', 'usr', 'bin', 'busybox'), b)
            os.chmod(k, 0o644)
        except Exception as e:
            return None, None, str(e)
    return k, b, ''

k, b, why = fetch()
if not k:
    print(('FAIL' if MUST else 'SKIP') + ' no Linux kernel and busybox to try: ' + why)
    sys.exit(1 if MUST else 0)
rd = os.path.join(DIR, 'initrd.cpio')
subprocess.run([sys.executable, os.path.join(ROOT, 'tools', 'mkinitrd_twin.py'), b, rd], check=True)

cmd = ['qemu-system-x86_64', '-kernel', BIN, '-initrd', '%s,%s' % (k, rd), '-append', 'twinlinux', '-m', '1G', '-display', 'none',
       '-serial', 'stdio', '-device', 'isa-debug-exit,iobase=0xf4,iosize=4', '-no-reboot', '-cpu', 'max']
p = subprocess.Popen(cmd, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, errors='replace')
try: out, _ = p.communicate(timeout=1500)
except subprocess.TimeoutExpired:
    p.kill(); out, _ = p.communicate(); out += '\n<<timeout>>'
i = out.find('twin: starting Linux')
lx = out[i:] if i >= 0 else ''
open(os.path.join(DIR, 'linux-guest.log'), 'w').write(lx)

fails = []
def check(name, cond, detail=''):
    print(('PASS ' if cond else 'FAIL ') + name)
    if not cond:
        fails.append(name)
        print(detail or lx[-3000:] or out[-2000:])

check('NeOS starts Linux as a guest', i >= 0)
m = re.search(r'Linux version (\S+)', lx)
check('the Linux kernel prints its own start-up log (%s)' % (m.group(1) if m else '?'), bool(m))
check('it is told its memory by NeOS: 256 MiB', 'mem 0x0000000000100000-0x000000000fffffff] usable' in lx)
check('it finds the RAM disk and unpacks it', 'Run /init as init process' in lx)
check('a Linux program runs and writes to the console', 'NeOS-TWIN: Linux user space is running' in lx)
check('that program asks the kernel who it is', re.search(r'\nLinux \S+ x86_64', lx) is not None)
check('and computes', 'NeOS-TWIN: 6 times 7 is 42' in lx)
m = re.search(r'twin: Linux ended, why / detail / last address: (\d+) (\w+)', lx)
check('Linux asks for a restart and NeOS ends the guest there', bool(m) and m.group(1) == '2' and int(m.group(2), 16) == 0xfe)
check('Linux did not stop with an error of its own', 'Kernel panic' not in lx and 'BUG:' not in lx)
check("NeOS's own tests pass in the same run", 'all tests passed' in out and p.returncode == 1, out[-1500:])
m = re.search(r'serial port: (\d+) (\d+) (\d+)', lx)
if m: print('the guest handed the processor back %s times in %s ticks of 10 ms and wrote %s bytes' % m.groups())
print('%d failed' % len(fails) if fails else 'all passed')
sys.exit(1 if fails else 0)
