#!/usr/bin/env python3
"""The drive tied to the PC's TPM and to an unchanged start (docs/SECURITY.md, kernel/tpm.p), on UEFI firmware with an emulated TPM 2.0.
What has to hold:
  - nothing changes until the owner types `tpm on`, and that is refused while the drive has no recovery key.
  - after the next start the password alone no longer opens the drive: an independent reader of the header (tests/nesecure_ref.py) gets
    the wrong key. In this PC, with an unchanged start, the password opens it as before; also from the other system slot.
  - with the boot loader changed, or the drive in another PC, or in a PC without a TPM, the right password is refused, and the screen
    asks for the recovery key; a wrong password is still called wrong. The recovery key opens the drive, and lets the TPM go.
  - a request to let the TPM go that was written to the drive by somebody else is not obeyed.
  - after `tpm off` and a start the password alone opens the drive again.
usage: tests/test_tpm.py [tis] [crb]     needs swtpm, OVMF, build/neos.iso and what it is made of: tools/build-iso.sh"""
import hashlib, json, os, shutil, socket, struct, subprocess, sys, tempfile, threading, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import nesecure_ref as ns, test_install as ti, test_signed as ts, test_slots as sl
from test_install import check, ROOT
from qemu_driver import Q
PW, ACC, HDR = ti.PW, 'hugopass123', 34816 * 512
KEY = '0123456789ABCDEFGHJKMNPQR'; KEY += ns.rk_check(KEY)

class PC(Q):
    """the installed drive in a UEFI PC with a TPM of the given kind, whose memory is the folder tpm (None: a PC without one)"""
    def __init__(self, img, tpm, kind='tis', vars_=None):
        self.t = tempfile.mkdtemp(prefix='neos-tpm-'); sock = self.t + '/qmp'; self.dbg_path = self.t + '/dbg'; open(self.dbg_path, 'w').close()
        self.lock = threading.Lock(); self.sw = None; v = self.t + '/vars.fd'; shutil.copy(ts.VARS, v)
        a = ['qemu-system-x86_64', '-display', 'none', '-no-reboot', '-qmp', 'unix:%s,server,nowait' % sock, '-debugcon', 'file:' + self.dbg_path, '-m', '1024',
             '-machine', 'q35,smm=on', '-global', 'driver=cfi.pflash01,property=secure,value=on', '-vga', 'none', '-device', 'ramfb',
             '-drive', 'if=pflash,format=raw,readonly=on,file=' + ts.CODE, '-drive', 'if=pflash,format=raw,file=' + v,
             '-drive', 'file=%s,format=raw,if=none,id=d0' % img, '-device', 'virtio-blk-pci,drive=d0', '-serial', 'file:' + self.t + '/serial']
        if tpm:
            os.makedirs(tpm, exist_ok=True); c = self.t + '/tpm'
            self.sw = subprocess.Popen(['swtpm', 'socket', '--tpm2', '--tpmstate', 'dir=' + tpm, '--ctrl', 'type=unixio,path=' + c, '--terminate',
                                        '--log', 'file=%s/tpm.log,level=20' % self.t])
            while not os.path.exists(c): time.sleep(0.1)
            a += ['-chardev', 'socket,id=ct,path=' + c, '-tpmdev', 'emulator,id=t0,chardev=ct', '-device', 'tpm-%s,tpmdev=t0' % kind]
        self.p = subprocess.Popen(a, stdout=subprocess.DEVNULL)
        for _ in range(100):
            if os.path.exists(sock): break
            time.sleep(0.1)
        self.s = socket.socket(socket.AF_UNIX); self.s.connect(sock); self.f = self.s.makefile('rw'); self.f.readline(); self.cmd('qmp_capabilities')
    def close(self):
        super().close()
        if self.sw:
            try: self.sw.wait(10)
            except subprocess.TimeoutExpired: self.sw.kill(); self.sw.wait()
        shutil.rmtree(self.t, ignore_errors=True)
    def asked(self):
        """the numbers of the commands the TPM was given, in order"""
        out = []
        for part in open(self.t + '/tpm.log').read().split('SWTPM_IO_Read')[1:]:
            b = [x for l in part.split('\n')[1:] if l.startswith(' ') for x in l.split()][:10]
            if len(b) == 10: out.append(int(''.join(b[6:]), 16))
        return out
    def lockscreen(self): self.wait_for('A', 1, 240); time.sleep(1)
    def until(self, mark, t=120, n=1):
        try: self.wait_for(mark, n, t); return True
        except TimeoutError: return False
    def opened(self): return self.until('E')                              # the start menu: the drive is open
    def desk(self, first=False):
        self.press('ret'); self.wait_for('M', 1, 240)
        if first:
            self.wait_for('g0', 1, 240); time.sleep(12)
            self.press('ret', settle=1); self.typ('hugo'); self.press('ret', settle=1); self.typ(ACC); self.press('ret', settle=1)
            for _ in range(4): self.press('ret', settle=1)
        else: self.wait_for('g1', 1, 240); time.sleep(3)
        self.sign_in(ACC, 240); self.key('meta_l', 't'); time.sleep(4); self.press('esc', settle=1)
    def say(self, s, name): self.typ(s); self.press('ret', settle=3); self.shot(os.path.join(ROOT, 'build', name + '.ppm'))

def head(img):
    with open(img, 'rb') as f: f.seek(HDR); return f.read(512)
def put_head(img, h):
    with open(img, 'r+b') as f: f.seek(HDR); f.write(h)
def tied(h): return h[256:264] == b'NETPM001'
def password(q, pw=PW.decode()): q.lockscreen(); q.typ(pw); q.press('ret')

def change_loader(img, t):
    """what an attacker does who can write to the drive: another boot loader. One letter in a text nobody reads; it starts NeOS all the same"""
    g = t + '/g.efi'
    if os.path.exists(g): os.remove(g)
    ts.get(img, 'EFI/BOOT/BOOTX64.EFI', g); b = open(g, 'rb').read(); a = b'https://www.gnu.org/software/grub/'
    assert a in b; open(g, 'wb').write(b.replace(a, a[:-1] + b'!')); ts.put(img, g, 'EFI/BOOT/BOOTX64.EFI')

def run(kind, good, t):
    img = '/tmp/neos-tpm.img'; tpm = t + '/tpm-' + kind; shutil.copy(good, img)
    # ---- turning it on
    q = PC(img, tpm, kind)
    try:
        password(q); check(q.opened(), '%s: a drive that is not tied opens with its password' % kind)
        q.desk(first=True); h = head(img); q.say('tpm on', 'tpm-1-needs-key'); time.sleep(2)
        check(head(img)[256:] == h[256:], '%s: without a recovery key `tpm on` does nothing' % kind)
    finally: q.close()
    h = bytearray(head(img)); master = ns.unlock(bytes(h), PW); assert master
    salt = bytes(range(16)); kek, vfy = ns.kdf(KEY.encode(), salt)         # a recovery key, as Settings makes one (tests/test_recovery.py)
    h[160:256] = salt + vfy + bytes(a ^ b for a, b in zip(master, kek)) + b'NERECV01' + struct.pack('<Q', ns.ROUNDS); put_head(img, h)
    assert ns.rk_unlock(bytes(h), KEY) == master
    q = PC(img, tpm, kind)
    try:
        password(q); q.opened(); q.desk(); q.say('tpm', 'tpm-2-off'); q.say('tpm on', 'tpm-3-asked'); time.sleep(3)
        h = head(img); check(not tied(h) and h[272:288] != bytes(16) and ns.unlock(h, PW) == master, '%s: `tpm on` leaves a request for the next start, and nothing else yet' % kind)
    finally: q.close()
    q = PC(img, tpm, kind)
    try:
        password(q); ok = q.opened(); h = head(img)
        check(ok and 'X1' in q.dbg() and tied(h), '%s: the next start ties the drive to the TPM' % kind)
        w = ns.unlock(h, PW); check(w is not None and w != master, '%s: the password alone does not give the key of the drive any more' % kind)
        check(ns.rk_unlock(h, KEY) == master, '%s: the recovery key still does' % kind)
    finally: q.close()
    # ---- every day
    q = PC(img, tpm, kind)
    try:
        password(q); check(q.opened() and 'X0' not in q.dbg(), '%s: same PC, same start: the password opens the drive' % kind)
        c = q.asked(); check(0x15e in c and 0x182 in c[len(c) - c[::-1].index(0x15e):], '%s: with the drive open, the TPM is closed for the rest of this start' % kind)
        for _ in range(2): q.press('down', settle=1)                      # the start menu's own terminal, and its word `lock`
        q.press('ret', settle=2); q.typ('lock'); q.press('ret', settle=2); q.typ(PW.decode()); q.press('ret')
        check(q.until('E', n=2) and 'X0' not in q.dbg(), '%s: locked again in the same start, it opens again' % kind)
        q.desk(); q.say('tpm', 'tpm-4-on')
    finally: q.close()
    sl.env(img, t, slot='b')
    q = PC(img, tpm, kind)
    try: password(q); check(q.opened() and 'X0' not in q.dbg(), '%s: started from the other system slot, as after an update, it opens too' % kind)
    finally: q.close()
    sl.env(img, t, slot='a'); keep = t + '/tied.img'; shutil.copy(img, keep)
    # ---- somebody else at the drive
    def refused(what, tpm, name=None):
        q = PC(img, tpm, kind)
        try:
            password(q, 'not-the-password'); q.wait_for('A', 2, 60); time.sleep(1); wrong = 'X0' not in q.dbg()
            q.typ(PW.decode()); q.press('ret'); no = q.until('X0', 60); q.wait_for('A', 3, 60); time.sleep(1)
            if name: q.shot(os.path.join(ROOT, 'build', name + '.ppm'))
            check(wrong and no and 'E' not in q.dbg().split('A', 1)[1], '%s: %s: the right password is refused, and a wrong one is still only wrong' % (kind, what))
            return q
        except Exception: q.close(); raise
    change_loader(img, t); q = refused('a changed boot loader', tpm, 'tpm-5-changed')
    try:
        q.typ(KEY.lower()); q.press('ret'); ok = q.until('B', 60); time.sleep(1)
        for _ in range(2): q.typ('a-new-password'); q.press('ret'); time.sleep(1)
        ok = ok and q.opened(); h = head(img)
        check(ok and not tied(h) and ns.unlock(h, b'a-new-password') == master, '%s: the recovery key opens it, and the drive is not tied any more' % kind)
    finally: q.close()
    shutil.copy(keep, img); refused('the drive in another PC', t + '/other-' + kind).close()
    if kind == 'tis': refused('the drive in a PC without a TPM', None).close()
    # ---- a request nobody sealed with the drive's key
    shutil.copy(keep, img); h = bytearray(head(img)); h[272:288] = hashlib.sha256(b'off').digest()[:16]; put_head(img, h)
    q = PC(img, tpm, kind)
    try:
        password(q); ok = q.opened(); check(ok and tied(head(img)) and 'X2' not in q.dbg(), '%s: a request to let go that somebody wrote to the drive is not obeyed' % kind)
        # ---- turning it off
        q.desk(); q.say('tpm off', 'tpm-6-off')
    finally: q.close()
    q = PC(img, tpm, kind)
    try:
        password(q); ok = q.opened(); h = head(img)
        check(ok and 'X2' in q.dbg() and h[256:] == bytes(256) and ns.unlock(h, PW) == master, '%s: after `tpm off` and a start the password alone opens the drive again' % kind)
    finally: q.close()

def main():
    kinds = sys.argv[1:] or ['tis', 'crb']; good = '/tmp/neos-tpm-good.img'
    if os.path.exists(good): os.remove(good)
    with open(good, 'wb') as f: f.truncate(128 << 20)
    ti.run_installer('virtio', good)
    with tempfile.TemporaryDirectory() as t:
        for k in kinds: run(k, good, t)
    print('FAILED %d' % ti.fails if ti.fails else 'all TPM checks passed')
    sys.exit(1 if ti.fails else 0)
if __name__ == '__main__': main()
