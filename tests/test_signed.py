#!/usr/bin/env python3
"""The signed start, tried from outside on an installed drive (docs/SECURITY.md).
A drive is installed once. Then, on BIOS and on UEFI firmware, whoever can write to its boot partition tries what an attacker would:
one changed byte in the system file, a system file signed with a key of their own, no signature at all, and a configuration file telling
GRUB to stop checking. Each time NeOS must not start, the screen must say why, and Enter must switch the PC off.
With Secure Boot on and NeOS's certificate enrolled, the untouched drive starts, and a GRUB the owner's key did not sign is refused by the firmware.
usage: tests/test_signed.py          needs build/neos.iso and what it is made of: tools/build-iso.sh"""
import json, os, shutil, socket, subprocess, sys, tempfile, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import test_install as ti
from test_install import check, B, ROOT
OFF = 2048 * 512
CODE = '/usr/share/OVMF/OVMF_CODE_4M.fd'; SECCODE = '/usr/share/OVMF/OVMF_CODE_4M.secboot.fd'; VARS = '/usr/share/OVMF/OVMF_VARS_4M.fd'
OWNER = '4e654f53-0000-4000-8000-6f776e657200'       # the name under which the certificate is entered in the firmware: any GUID does

class VM:
    """one start of the drive: what the kernel says on the debug console, what GRUB and the firmware put on the screen"""
    def __init__(self, img, fw='bios', vars_=None):
        self.t = tempfile.mkdtemp(prefix='neos-signed-'); self.fw = fw
        sock = self.t + '/qmp'; self.dbgp = self.t + '/dbg'; self.serp = self.t + '/serial'; open(self.dbgp, 'w').close()
        a = ['qemu-system-x86_64', '-display', 'none', '-qmp', 'unix:%s,server,nowait' % sock, '-debugcon', 'file:' + self.dbgp,
             '-serial', 'file:' + self.serp, '-drive', 'file=%s,format=raw,if=none,id=d0' % img, '-device', 'virtio-blk-pci,drive=d0']
        if fw == 'bios': a += ['-m', '512', '-vga', 'std', '-boot', 'c', '-no-reboot']
        else:
            v = self.t + '/vars.fd'; shutil.copy(vars_ or VARS, v)
            if fw == 'uefi': a += ['-no-reboot']       # the Secure Boot firmware restarts once by itself on its first start
            a += ['-m', '1024', '-machine', 'q35,smm=on', '-global', 'driver=cfi.pflash01,property=secure,value=on', '-vga', 'none', '-device', 'ramfb',
                  '-device', 'qemu-xhci', '-device', 'usb-kbd', '-drive', 'if=pflash,format=raw,readonly=on,file=' + (SECCODE if fw == 'secure' else CODE),
                  '-drive', 'if=pflash,format=raw,file=' + v]
        self.p = subprocess.Popen(a, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        for _ in range(100):
            if os.path.exists(sock): break
            time.sleep(0.1)
        self.s = socket.socket(socket.AF_UNIX); self.s.connect(sock); self.f = self.s.makefile('rw'); self.f.readline(); self.cmd('qmp_capabilities')
    def cmd(self, name, **args):
        try:
            self.f.write(json.dumps({'execute': name, 'arguments': args}) + '\n'); self.f.flush()
            while True:
                line = self.f.readline()
                if not line: return {}
                r = json.loads(line)
                if 'return' in r or 'error' in r: return r
        except OSError: return {}
    def hmp(self, c): return self.cmd('human-monitor-command', **{'command-line': c})
    def started(self): return 'A' in open(self.dbgp).read()          # NeBoot's first screen: the kernel is running
    def screen(self):
        """the words on the screen: BIOS text memory, or what UEFI firmware copies to the serial port"""
        if self.fw != 'bios': return open(self.serp, 'rb').read().decode('latin-1')
        m = self.t + '/text'; self.cmd('pmemsave', val=0xb8000, size=4000, filename=m); time.sleep(0.2)
        try: return ' '.join(open(m, 'rb').read()[0::2].decode('latin-1').split())
        except OSError: return ''
    def wait(self, what, timeout):
        t = time.time()
        while time.time() - t < timeout:
            if what(): return True
            time.sleep(0.5)
        return False
    def off(self, timeout=30):
        try: self.p.wait(timeout); return True
        except subprocess.TimeoutExpired: return False
    def close(self):
        self.p.kill(); self.p.wait(); shutil.rmtree(self.t, ignore_errors=True)

def mt(*a): return subprocess.run(a, capture_output=True, text=True)
def put(img, src, dst): r = mt('mcopy', '-o', '-i', '%s@@%d' % (img, OFF), src, '::' + dst); assert r.returncode == 0, r.stderr
def get(img, src, dst): r = mt('mcopy', '-n', '-i', '%s@@%d' % (img, OFF), '::' + src, dst); assert r.returncode == 0, r.stderr

def other_key_sign(path):
    """a signature that is perfectly good, from a key GRUB was not given"""
    with tempfile.TemporaryDirectory() as h:
        os.chmod(h, 0o700)
        g = ['gpg', '--homedir', h, '--batch', '--no-tty', '--quiet', '--pinentry-mode', 'loopback', '--passphrase', '']
        subprocess.run(g + ['--quick-generate-key', 'somebody else', 'rsa4096', 'sign', 'never'], check=True, capture_output=True)
        subprocess.run(g + ['--digest-algo', 'SHA512', '--output', path + '.sig', '--detach-sign', path], check=True, capture_output=True)
        subprocess.run(['gpgconf', '--homedir', h, '--kill', 'gpg-agent'], capture_output=True)

def tamper(img, how, t):
    """the same thing done to both system slots: with one left whole, GRUB would start that one (tests/test_slots.py)"""
    for name in ('neos.bin', 'neos-b.bin'): tamper1(img, how, t, name)

def tamper1(img, how, t, name):
    k = t + '/' + name
    if os.path.exists(k): os.remove(k)
    if os.path.exists(k + '.sig'): os.remove(k + '.sig')
    get(img, 'boot/' + name, k); b = bytearray(open(k, 'rb').read())
    if how == 'byte':                    # one bit, in the middle of the code
        b[len(b) // 2] ^= 1; open(k, 'wb').write(b); put(img, k, 'boot/' + name)
    elif how == 'theirs':                # their own system file with their own, valid, signature
        b[len(b) // 2] ^= 1; open(k, 'wb').write(b); other_key_sign(k); put(img, k, 'boot/' + name); put(img, k + '.sig', 'boot/' + name + '.sig')
    elif how == 'nosig':
        r = mt('mdel', '-i', '%s@@%d' % (img, OFF), '::boot/' + name + '.sig'); assert r.returncode == 0, r.stderr
    elif how == 'config':                # the file GRUB used to obey, now telling it not to check, with a changed system file beside it
        b[len(b) // 2] ^= 1; open(k, 'wb').write(b); put(img, k, 'boot/' + name)
        c = t + '/grub.cfg'; open(c, 'w').write('set check_signatures=no\nset timeout=0\nmenuentry "x" {\n multiboot /boot/neos.bin\n multiboot2 /boot/neos.bin\n boot\n}\n')
        put(img, c, 'boot/grub/grub.cfg')

WHAT = {'byte': 'one changed bit in the system file', 'theirs': "a system file with somebody else's valid signature", 'nosig': 'the signature removed',
        'config': 'a changed system file and a grub.cfg that says not to check'}

def refused(img, fw, how, vars_=None):
    name = {'bios': 'BIOS', 'uefi': 'UEFI', 'secure': 'Secure Boot'}[fw]
    v = VM(img, fw, vars_)
    try:
        said = v.wait(lambda: 'NeOS did not start' in v.screen() or v.started(), 120)
        time.sleep(2)
        check(said and not v.started() and 'Press Enter to switch off' in v.screen(), '%s, %s: NeOS does not start, and the screen says why' % (name, WHAT[how]))
        v.hmp('sendkey ret')
        check(v.off() and not v.started(), '%s, %s: Enter switches the PC off, and no prompt is offered' % (name, WHAT[how]))
    finally: v.close()

def starts(img, fw, what, vars_=None):
    v = VM(img, fw, vars_)
    try: check(v.wait(v.started, 180), what)
    finally: v.close()

def main():
    good = '/tmp/neos-signed-good.img'; img = '/tmp/neos-signed.img'
    if os.path.exists(good): os.remove(good)
    with open(good, 'wb') as f: f.truncate(128 << 20)
    ti.run_installer('virtio', good)
    with tempfile.TemporaryDirectory() as t:
        for fw in ('bios', 'uefi'):
            starts(good, fw, '%s: the untouched drive starts NeOS' % fw.upper())
            for how in ('byte', 'theirs', 'nosig', 'config'):
                shutil.copy(good, img); tamper(img, how, t); refused(img, fw, how)
        # Secure Boot: the firmware knows one certificate, NeOS's, as the owner would enrol it from /NEOS.CER on the drive
        if not shutil.which('virt-fw-vars') or not os.path.exists(SECCODE):
            check(False, 'Secure Boot could not be tried: virt-fw-vars (pip install virt-firmware) or the OVMF Secure Boot firmware is missing')
        else:
            cer = t + '/neos.cer'; get(good, 'NEOS.CER', cer); sv = t + '/secure-vars.fd'
            r = mt('virt-fw-vars', '--input', VARS, '--output', sv, '--set-pk', OWNER, cer, '--add-kek', OWNER, cer, '--add-db', OWNER, cer, '--secure-boot')
            assert r.returncode == 0, r.stderr
            starts(good, 'secure', 'Secure Boot with the certificate from the drive enrolled: the untouched drive starts NeOS', sv)
            shutil.copy(good, img); tamper(img, 'byte', t); refused(img, 'secure', 'byte', sv)
            # a GRUB that checks nothing, in place of NeOS's: built the way an attacker would, signed by nobody the firmware knows
            g = t + '/evil.efi'; c = t + '/evil.cfg'; open(c, 'w').write('multiboot2 /boot/neos.bin\nboot\n')
            subprocess.run(['grub-mkimage', '-O', 'x86_64-efi', '-o', g, '-p', '/boot/grub', '-c', c, 'multiboot2', 'all_video', 'part_gpt', 'fat', 'boot'], check=True)
            shutil.copy(good, img); put(img, g, 'EFI/BOOT/BOOTX64.EFI')
            starts(img, 'uefi', 'Secure Boot off: a GRUB that checks nothing starts NeOS (which is why Secure Boot matters)')
            v = VM(img, 'secure', sv)
            try:
                v.wait(v.started, 45)
                check(not v.started(), 'Secure Boot on: the firmware refuses a GRUB that NeOS did not sign')
            finally: v.close()
    print('FAILED %d' % ti.fails if ti.fails else 'all signed start checks passed')
    sys.exit(1 if ti.fails else 0)
if __name__ == '__main__': main()        # tests/test_slots.py uses the VM class above
