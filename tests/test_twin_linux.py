#!/usr/bin/env python3
"""Twin Core, steps T4 and T5 (kernel/hvlinux.p, kernel/hvpci.p, docs/TWIN.md): an unchanged Linux kernel starts as a guest of
NeOS, runs a program from a RAM disk, opens the drive NeOS gave it (an ext4 file system made here with mke2fs), reads a small
and a 3 MB file from it and writes one. Then it starts a web server, NeOS fetches a page from it over the guest's network card,
whose cable goes to NeOS only, and Linux asks for a restart. The kernel is the one Ubuntu ships (downloaded with apt, not kept in this repository),
the program is a static busybox.   python3 tests/test_twin_linux.py [--must]
Without the two packages the test says so and passes; with --must (CI) it fails."""
import glob, hashlib, os, re, shutil, subprocess, sys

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

# the guest's drive: 16 MiB, ext4, with a line of text and 3 MB of bytes that are different on every run
dd, img = os.path.join(DIR, 'd'), os.path.join(DIR, 'disk.img')
shutil.rmtree(dd, ignore_errors=True); os.makedirs(dd)
HELLO = "hello from NeOS, on the guest's drive"
open(os.path.join(dd, 'hello.txt'), 'w').write(HELLO + '\n')
big = os.urandom(3000000)
open(os.path.join(dd, 'big.bin'), 'wb').write(big)
if os.path.exists(img): os.remove(img)
mk = shutil.which('mke2fs') or '/usr/sbin/mke2fs'
r = subprocess.run([mk, '-q', '-t', 'ext4', '-d', dd, img, '16M'], capture_output=True, text=True)
if r.returncode:
    print(('FAIL' if MUST else 'SKIP') + ' mke2fs could not make the drive: ' + r.stderr)
    sys.exit(1 if MUST else 0)

cmd = ['qemu-system-x86_64', '-kernel', BIN, '-initrd', '%s,%s,%s' % (k, rd, img), '-append', 'twinlinux twinnet', '-netdev', 'user,id=n0', '-device', 'virtio-net-pci,disable-modern=on,netdev=n0', '-m', '1G', '-display', 'none',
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
check('Linux finds a PCI bus with the drive on it', '[1af4:1001]' in lx and re.search(r'virtio_blk virtio0: \[vda\] 32768 512-byte', lx) is not None)
check('it opens the file system on the drive', 'NeOS-TWIN: its file system opened' in lx)
check('and reads the line NeOS left there', 'the file NeOS left says: ' + HELLO in lx)
check('3 MB read through the drive are the bytes that were put there', 'big file: ' + hashlib.md5(big).hexdigest() in lx)
check('it closes the file system cleanly', 'NeOS-TWIN: closed cleanly' in lx and 'EXT4-fs error' not in lx and 'I/O error' not in lx)
check('the line Linux wrote to a file is on the drive afterwards', 'twin: the drive holds the line Linux wrote' in lx)
m = re.search(r'the guest.s drive, sectors read / written / requests refused: (\d+) (\d+) (\d+)', lx)
check('NeOS counted the sectors, and refused no request', bool(m) and int(m.group(1)) > 5800 and int(m.group(2)) > 0 and m.group(3) == '0')
check('Linux finds a network card and brings it up', '[1af4:1000]' in lx and 'NeOS-TWIN: a network card is here' in lx)
check('Linux pings NeOS and is answered', 'NeOS-TWIN: NeOS answers ping' in lx)
check('nothing beyond NeOS answers the guest: the PC\'s own network is not reachable from it', 'NeOS-TWIN: nothing outside NeOS answers' in lx and 'OUTSIDE REACHED' not in lx)
m = re.search(r'twin: the Linux server answered: (.*)', lx)
check('NeOS fetches a page from the web server Linux runs', bool(m) and 'HTTP/1.1 200 OK' in m.group(1) and 'served by Linux, 42' in m.group(1))
check('NeOS pings the guest and is answered', "twin: the guest answered NeOS's ping" in lx)
check('a line NeOS sends to a second Linux program arrives', 'NeOS-TWIN: said to port 8081: goodbye from NeOS' in lx)
m = re.search(r'network card, frames to NeOS / to the guest / thrown away / lost: (\d+) (\d+) (\d+) (\d+)', lx)
check('frames went both ways and none was lost', bool(m) and int(m.group(1)) > 10 and int(m.group(2)) > 10 and m.group(4) == '0')
check('a line NeOS types on the guest\'s serial port is read by the Linux shell and carried out', 'NeOS-TWIN: a line was typed: echo typed-' in lx and re.search(r'\nTYPED-42', lx) is not None)
m = re.search(r'twin: Linux ended, why / detail / last address: (\d+) (\w+)', lx)
check('Linux asks for a restart and NeOS ends the guest there', bool(m) and m.group(1) == '2' and int(m.group(2), 16) == 0xfe)
check('Linux did not stop with an error of its own', 'Kernel panic' not in lx and 'BUG:' not in lx)
check("NeOS's own tests pass in the same run", 'all tests passed' in out and p.returncode == 1, out[-1500:])
m = re.search(r'serial port: (\d+) (\d+) (\d+)', lx)
if m: print('the guest handed the processor back %s times in %s ticks of 10 ms and wrote %s bytes' % m.groups())

# the same Linux from files on NeOS's own sealed drive, started by a program in ring 3 (user/twin.p); then NeOS starts again
nd = os.path.join(DIR, 'neos.img')
if os.path.exists(nd): os.remove(nd)
with open(nd, 'wb') as f: f.truncate(256 << 20)
def neos(append, *more):
    c = ['qemu-system-x86_64', '-kernel', BIN, '-append', append, '-m', '1G', '-display', 'none', '-serial', 'stdio', '-cpu', 'max', '-no-reboot',
         '-device', 'isa-debug-exit,iobase=0xf4,iosize=4', '-drive', 'file=%s,if=virtio,format=raw' % nd, *more]
    try: r = subprocess.run(c, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=1500)
    except subprocess.TimeoutExpired as e: return -1, (e.stdout or b'').decode(errors='replace') + '\n<<timeout>>'
    return r.returncode, r.stdout.decode(errors='replace')
rc, o = neos('twinfile', '-initrd', '%s,%s,%s' % (k, rd, img))
j = o.find('twin: Linux from files'); fl = o[j:] if j >= 0 else o[-3000:]
check("the Linux image, its RAM disk and its drive are put on NeOS's drive as files", "ok  the Linux image, its RAM disk" in fl, fl[-3000:])
check('a program with the right starts Linux from them and sees it end', 'ok  a program starts Linux from them' in fl, fl[-3000:])
check('Linux reads its 3 MB file unchanged through the file on the sealed drive', 'big file: ' + hashlib.md5(big).hexdigest() in fl, fl[-3000:])
check('the line the program types is carried out by the Linux shell', re.search(r'\nby-42-hand', fl) is not None, fl[-3000:])
check('it gets no network card', 'NeOS-TWIN: no network card' in fl, fl[-3000:])
check('when the program is ended, its guest ends too', 'ok  when the program that started a guest is ended' in fl, fl[-3000:])
check('nothing of NeOS failed in that run', rc == 1 and 'all tests passed' in o, o[-1500:])
rc, o = neos('twinkept')
check('after a restart of NeOS what Linux wrote is still in the file', rc == 1 and "ok  after a restart of NeOS, the guest's drive still holds" in o, o[-1500:])
raw = open(nd, 'rb').read()
check('and on the PC\'s own drive it cannot be read: the file is sealed like every other', b'TWIN-WROTE-42' not in raw and HELLO.encode() not in raw)
print('%d failed' % len(fails) if fails else 'all passed')
sys.exit(1 if fails else 0)
