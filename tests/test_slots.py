#!/usr/bin/env python3
"""Two system slots and the trial start, tried from outside on an installed drive (docs/SECURITY.md).
The test plays the part NeOS will play when it updates itself: it puts a new signed system into the other slot and writes the state file.
What has to hold, on BIOS and on UEFI (the trial also with Secure Boot on):
  - a new system on trial is started once. Unless it is confirmed, the next start is the old system again, by itself.
  - a confirmed slot is the system from then on.
  - a trial whose file was changed or damaged is passed over in the same start: the old system comes up.
  - when the system's own slot is damaged, the other slot starts. With both damaged, nothing starts and the screen says so.
  - a state file that is missing or holds rubbish starts slot a.
  - the watchdog: a system that is started twice without getting to its first screen is passed over for the other slot, which
    then puts it back. NeOS itself leaves no count behind.
The "new system" is the kernel's self-test image: it tells itself apart from NeOS by what it writes to the serial port.
usage: tests/test_slots.py          needs build/neos.iso and what it is made of: tools/build-iso.sh"""
import os, shutil, subprocess, sys, tempfile, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import test_install as ti, test_signed as ts
from test_install import check, B, ROOT
from test_signed import VM, put, get, mt
from qemu_driver import Q

def env(img, t, text=None, **kv):
    e = t + '/neos.env'
    if os.path.exists(e): os.remove(e)
    if text is not None: open(e, 'wb').write(text)
    else:
        subprocess.run(['grub-editenv', e, 'create'], check=True)
        for k, v in kv.items(): subprocess.run(['grub-editenv', e, 'set', '%s=%s' % (k, v)], check=True)
    put(img, e, 'boot/neos.env')
def state(img, t):
    e = t + '/got.env'
    if os.path.exists(e): os.remove(e)
    get(img, 'boot/neos.env', e)
    return dict(l.split('=', 1) for l in mt('grub-editenv', e, 'list').stdout.split())
def flip(img, t, name):
    k = t + '/flip'
    if os.path.exists(k): os.remove(k)
    get(img, 'boot/' + name, k); b = bytearray(open(k, 'rb').read()); b[len(b) // 2] ^= 1; open(k, 'wb').write(b); put(img, k, 'boot/' + name)

def start(img, fw, vars_=None, timeout=150):
    """which system comes up: 'old' (NeOS as installed), 'new' (the self-test kernel), 'none' (the refusal screen)"""
    v = VM(img, fw, vars_)
    try:
        def which():
            if b'\nok  ' in open(v.serp, 'rb').read(): return 'new'
            if v.started(): return 'old'
            if 'NeOS did not start' in v.screen(): return 'none'
        got = []
        v.wait(lambda: got.append(which()) or got[-1], timeout)
        return got[-1] or 'nothing within %d s' % timeout
    finally: v.close()

class Disk(Q):
    """the installed drive started as a PC would start it (BIOS), with the keyboard and the debug console of tests/qemu_driver.py"""
    def __init__(self, img, extra=()):
        import json, socket, threading
        sock = '/tmp/neos-slots-qmp.sock'; self.dbg_path = '/tmp/neos-slots-dbg.log'
        if os.path.exists(sock): os.remove(sock)
        open(self.dbg_path, 'w').close(); self.lock = threading.Lock()
        self.p = subprocess.Popen(['qemu-system-x86_64', '-m', '512', '-display', 'none', '-no-reboot', '-vga', 'std', '-boot', 'c', '-qmp', 'unix:%s,server,nowait' % sock,
            '-debugcon', 'file:' + self.dbg_path, '-drive', 'file=%s,format=raw,if=none,id=d0' % img, '-device', 'virtio-blk-pci,drive=d0', *extra], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        for _ in range(100):
            if os.path.exists(sock): break
            time.sleep(0.1)
        self.s = socket.socket(socket.AF_UNIX); self.s.connect(sock); self.f = self.s.makefile('rw'); self.f.readline(); self.cmd('qmp_capabilities')
    def unlock(self):
        """the drive's password, then NeOS from the start menu. On a start from the spare slot there is no menu: Bedrock comes up by
        itself, puts the other slot back ('H' and how it went) and starts NeOS."""
        self.wait_for('A', 1, 120); self.typ(ti.PW.decode()); self.press('ret')
        t = time.time()
        while time.time() - t < 240 and 'E' not in self.dbg() and 'H1' not in self.dbg() and 'H2' not in self.dbg(): time.sleep(0.5)
        if 'H1' not in self.dbg() and 'H2' not in self.dbg(): self.wait_for('E', 1, 5); self.press('ret')
        self.wait_for('M', 1, 300)

def confirm(good, img, t):
    """NeOS's own part: a system started on trial becomes the system once the owner has signed in, and not before"""
    ACC = 'hugopass123'
    shutil.copy(good, img)
    q = Disk(img)
    try:      # the first start: the guide, a name and a password for the account
        q.unlock(); q.wait_for('g0', 1, 120); time.sleep(12)
        q.press('ret', settle=1); q.typ('hugo'); q.press('ret', settle=1); q.typ(ACC); q.press('ret', settle=1)
        for _ in range(4): q.press('ret', settle=1)
        q.sign_in(ACC, 180); time.sleep(25)
        check('U' not in q.dbg().replace('g', ''), 'an ordinary start confirms nothing: the state file is left alone (%s)' % state(img, t))
    finally: q.close()
    env(img, t, slot='a', trial='b')
    q = Disk(img)
    try:      # on trial, but nobody signs in: switched off at the sign-in screen
        q.unlock(); q.wait_for('g1', 1, 240); time.sleep(5)
    finally: q.close()
    st = state(img, t)
    check(st.get('slot') == 'a' and st.get('trial', '') == '', 'a trial that nobody signed in to is not confirmed: slot a is still the system (%s)' % st)
    env(img, t, slot='a', trial='b')
    q = Disk(img)
    try:
        q.unlock(); q.wait_for('g1', 1, 240); time.sleep(3); q.sign_in(ACC, 180)
        ok = True
        try: q.wait_for('U1', 1, 30)
        except TimeoutError: ok = False
        time.sleep(3)
    finally: q.close()
    st = state(img, t)
    check(ok and st.get('slot') == 'b' and 'trial' not in st, 'on trial and signed in: NeOS makes the new slot the system (%s, %s)' % (ok, st))
    lines = open(t + '/got.env', 'rb').read()
    check(len(lines) == 1024 and lines.startswith(b'# GRUB Environment Block'), 'the state file NeOS wrote is one GRUB reads: 1024 bytes under the same heading')

def watchdog(good, img, t, new):
    """a system that passes its signature and still does not start: after two tries the spare slot starts, and NeOS puts it back"""
    import test_update as tu
    # the system goes into slot b the way NeOS's own update writes it (boot/upd.p upd_apply): into the slot's sectors, with its
    # signature and the two lengths in /boot. The slot keeps the room the installer gave it, which a file copied in would not
    import struct
    shutil.copy(good, img); d = open(new, 'rb').read(); sg = open(new + '.sig', 'rb').read()
    with open(img, 'r+b') as f:
        f.seek(14177 * 512); f.write(d + b'\0' * (-len(d) % 512)); f.seek(2165 * 512); f.write(sg.ljust(2048, b'\0'))
        f.seek(2145 * 512 + 6 * 32 + 28); f.write(struct.pack('<I', len(d))); f.seek(2145 * 512 + 9 * 32 + 28); f.write(struct.pack('<I', len(sg)))
    env(img, t, slot='b')
    a = start(img, 'bios'); b = start(img, 'bios'); st = state(img, t)
    check(a == 'new' and b == 'new' and st.get('tries') == '2', 'a system that never says it is up is started twice, and both starts are counted (%s, %s, %s)' % (a, b, st))
    before = tu.slots(img, t)
    q = Disk(img)
    try:
        q.unlock(); time.sleep(3); d = q.dbg()
    finally: q.close()
    after = tu.slots(img, t); st = state(img, t)
    check('H1' in d and 'E' not in d, 'the third start is the spare slot: Bedrock comes up by itself and puts the system back before NeOS starts')
    check(after[2:] == after[:2] and after[:2] == before[:2] and 'tries' not in st and st.get('slot') == 'b', 'both slots hold the system that starts, and the count is gone (%s)' % st)
    a = start(img, 'bios'); st = state(img, t)
    check(a == 'old' and 'tries' not in st, 'the start after that is NeOS from its own slot, and it takes its count off (%s, %s)' % (a, st))

def main():
    good = '/tmp/neos-slots-good.img'; img = '/tmp/neos-slots.img'
    if os.path.exists(good): os.remove(good)
    with open(good, 'wb') as f: f.truncate(128 << 20)
    ti.run_installer('virtio', good)
    with tempfile.TemporaryDirectory() as t:
        # the update: another system, signed with NeOS's key
        subprocess.run([os.path.join(ROOT, 'tools/build.sh')], check=True, stdout=subprocess.DEVNULL)
        new = t + '/neos-b.bin'
        subprocess.run([sys.executable, os.path.join(ROOT, 'tools/mb2wrap.py'), os.path.join(B, 'neos.bin'), new], check=True, stdout=subprocess.DEVNULL)
        subprocess.run([sys.executable, os.path.join(ROOT, 'tools/bootkeys.py'), 'sign', new], check=True)
        def fresh(update=True):
            shutil.copy(good, img)
            if update: put(img, new, 'boot/neos-b.bin'); put(img, new + '.sig', 'boot/neos-b.bin.sig')
        sv = None
        if shutil.which('virt-fw-vars') and os.path.exists(ts.SECCODE):
            cer = t + '/neos.cer'; get(good, 'NEOS.CER', cer); sv = t + '/secure-vars.fd'
            r = mt('virt-fw-vars', '--input', ts.VARS, '--output', sv, '--set-pk', ts.OWNER, cer, '--add-kek', ts.OWNER, cer, '--add-db', ts.OWNER, cer, '--secure-boot')
            assert r.returncode == 0, r.stderr
        else: check(False, 'Secure Boot could not be tried: virt-fw-vars (pip install virt-firmware) or the OVMF Secure Boot firmware is missing')
        for fw, name in (('bios', 'BIOS'), ('uefi', 'UEFI'), ('secure', 'Secure Boot')):
            vars_ = sv if fw == 'secure' else None
            if fw == 'secure' and not sv: continue
            fresh(); env(img, t, slot='a', trial='b')
            a = start(img, fw, vars_); st = state(img, t)
            check(a == 'new' and st.get('trial', '') == '' and st.get('slot') == 'a', '%s: an update on trial is started, and the trial is off the list before it runs (%s, %s)' % (name, a, st))
            a = start(img, fw, vars_)
            check(a == 'old', '%s: not confirmed, so the next start is the old system again (%s)' % (name, a))
            if fw == 'secure': continue          # the rest is the same script; BIOS and UEFI cover it
            env(img, t, slot='b')
            a = start(img, fw); check(a == 'new', '%s: a confirmed slot is the system (%s)' % (name, a))
            flip(img, t, 'neos-b.bin')
            a = start(img, fw); check(a == 'old', "%s: the system's own slot damaged: the other slot starts (%s)" % (name, a))
            fresh(); flip(img, t, 'neos-b.bin'); env(img, t, slot='a', trial='b')
            a = start(img, fw); st = state(img, t)
            check(a == 'old' and st.get('trial', '') == '', '%s: a damaged update on trial is passed over in the same start (%s, %s)' % (name, a, st))
            flip(img, t, 'neos.bin')
            a = start(img, fw); check(a == 'none', '%s: both slots damaged: nothing starts, and the screen says so (%s)' % (name, a))
            fresh(); env(img, t, text=os.urandom(1024))
            a = start(img, fw); check(a == 'old', '%s: a state file of rubbish starts slot a (%s)' % (name, a))
            fresh(); env(img, t, slot='b; halt', trial='$(reboot)')
            a = start(img, fw); check(a == 'old', '%s: a state file with commands in it runs none of them (%s)' % (name, a))
            mt('mdel', '-i', '%s@@%d' % (img, ts.OFF), '::boot/neos.env')
            a = start(img, fw); check(a == 'old', '%s: no state file starts slot a (%s)' % (name, a))
            # the watchdog: NeOS takes its count off at its first screen; the self-test kernel never does
            fresh(); a = [start(img, fw) for _ in range(3)]; st = state(img, t)
            check(a == ['old'] * 3 and 'tries' not in st, '%s: NeOS starts as often as it is asked, and no count is left behind (%s, %s)' % (name, a, st))
            env(img, t, slot='b'); a = [start(img, fw) for _ in range(4)]; st = state(img, t)
            check(a == ['new', 'new', 'old', 'new'], '%s: a system that does not get to its first screen twice is passed over once for the other slot (%s, %s)' % (name, a, st))
        watchdog(good, img, t, new)
        confirm(good, img, t)
    print('FAILED %d' % ti.fails if ti.fails else 'all slot checks passed')
    sys.exit(1 if ti.fails else 0)
if __name__ == '__main__': main()
