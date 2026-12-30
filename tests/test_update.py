#!/usr/bin/env python3
"""NeOS updates itself (docs/SECURITY.md, boot/upd.p): an update package on a second drive, and `update` typed in Terminal.
What has to hold:
  - a package that is not signed with NeOS's update key, one whose heading was changed after signing, one that is not newer than the
    running system, one whose system file was changed, and one too long for the slot are each refused, and the drive is as it was.
  - a good package is written into the other slot only: the state file then names it for one trial, the running slot is untouched.
  - the next start is the new system, checked by GRUB; unless it is confirmed, the start after that is the old one again.
  - the whole way round with NeOS itself as the update: written by NeOS, started on trial, the owner signs in, and it is the system.
  - a note written over after a snapshot is put back from Bedrock before sign-in.
  - a system slot that was damaged is passed over by the boot loader and written again by NeOS from the good one, by itself and before sign-in.
usage: tests/test_update.py         needs build/neos.iso and what it is made of: tools/build-iso.sh"""
import hashlib, os, shutil, struct, subprocess, sys, tempfile, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import test_install as ti, test_signed as ts, test_slots as sl
from test_install import check, B, ROOT
from test_signed import get
sys.path.insert(0, os.path.join(ROOT, 'tools'))
import genupd, mkupdate
ACC = 'hugopass123'; SIZE = 8 << 20

def resign(pkg, foreign=False):
    """sign the heading again: with NeOS's update key, or with a key of somebody else"""
    b = bytearray(open(pkg, 'rb').read())
    if foreign:
        from cryptography.hazmat.primitives.asymmetric.ed25519 import Ed25519PrivateKey
        b[96:160] = Ed25519PrivateKey.generate().sign(bytes(b[:96]))
    else:
        with tempfile.TemporaryDirectory() as t:
            open(t + '/h', 'wb').write(b[:96]); mkupdate.keys('updsign', t + '/h', t + '/s'); b[96:160] = open(t + '/s', 'rb').read()
    open(pkg, 'wb').write(b)
def insert(stick, pkg=None):
    """what the second drive holds: a package, or nothing. The file keeps its size, so it can change under a running machine"""
    d = open(pkg, 'rb').read() if pkg else b''
    assert len(d) <= SIZE
    with open(stick, 'r+b') as f: f.write(d.ljust(SIZE, b'\0')); f.flush(); os.fsync(f.fileno())
def slots(img, t):
    """the two system files and their signatures as they lie on the drive"""
    r = []
    for n in ('neos.bin', 'neos.bin.sig', 'neos-b.bin', 'neos-b.bin.sig'):
        f = t + '/slot'
        if os.path.exists(f): os.remove(f)
        get(img, 'boot/' + n, f); r.append(hashlib.sha256(open(f, 'rb').read()).hexdigest())
    return r
def update(q):
    """type `update`, wait for what came of it, and type it again so that Terminal says it; the digit NeOS gave"""
    n = q.count('V'); q.typ('update'); q.press('ret'); q.wait_for('V', n + 1, 240); time.sleep(1)
    got = q.dbg().rsplit('V', 1)[1][:1]
    q.typ('update'); q.press('ret', settle=1)
    return got
def desk(q, first=False):
    q.unlock()
    if first:
        q.wait_for('g0', 1, 120); time.sleep(12)
        q.press('ret', settle=1); q.typ('hugo'); q.press('ret', settle=1); q.typ(ACC); q.press('ret', settle=1)
        for _ in range(4): q.press('ret', settle=1)
    else: q.wait_for('g1', 1, 240); time.sleep(3)
    q.sign_in(ACC, 180)

def main():
    img = '/tmp/neos-update.img'; stick = '/tmp/neos-update-stick.img'
    for f in (img, stick):
        if os.path.exists(f): os.remove(f)
    with open(img, 'wb') as f: f.truncate(128 << 20)
    with open(stick, 'wb') as f: f.truncate(SIZE)
    ti.run_installer('virtio', img)
    two = ['-drive', 'file=%s,format=raw,if=none,id=d1,cache=directsync' % stick, '-device', 'nvme,drive=d1,serial=update']    # another kind of drive: the virtio driver knows one drive only
    if '--usb' in sys.argv:     # the package on a USB stick, which is how an update gets to a PC by hand
        two = ['-drive', 'file=%s,format=raw,if=none,id=d1,cache=directsync' % stick, '-device', 'qemu-xhci,id=ux', '-device', 'usb-storage,drive=d1,bus=ux.0,port=1']
    with tempfile.TemporaryDirectory() as t:
        # the update: another system (the kernel's self-test image, which tells itself apart on the serial port)
        subprocess.run([os.path.join(ROOT, 'tools/build.sh')], check=True, stdout=subprocess.DEVNULL)
        new = t + '/new.bin'; now = genupd.number()
        subprocess.run([sys.executable, os.path.join(ROOT, 'tools/mb2wrap.py'), os.path.join(B, 'neos.bin'), new], check=True, stdout=subprocess.DEVNULL)
        good = t + '/good.upd'; mkupdate.package(new, now + 1, good)
        def variant(name, change, foreign=False, sign=True):
            p = t + '/' + name; b = bytearray(open(good, 'rb').read()); change(b); open(p, 'wb').write(b)
            if sign: resign(p, foreign)
            return p
        def num(n):
            def f(b): b[8:16] = struct.pack('<Q', n)
            return f
        def flip(b): b[1024 + (len(b) - 1024) // 2] ^= 1
        def long(b): b[16:24] = struct.pack('<Q', 3000 * 2048 + 1)
        bad = [('2', None, 'no package on the other drive'),
               ('3', variant('theirs', lambda b: None, foreign=True), "a package signed with somebody else's key"),
               ('3', variant('edited', num(now + 9), sign=False), 'a package whose heading was changed after signing'),
               ('4', variant('same', num(now)), 'a signed package with the build number the system already has'),
               ('4', variant('older', num(now - 1)), 'a signed package that is older'),
               ('7', variant('flipped', flip, sign=False), 'a package whose system file has one bit changed'),
               ('5', variant('long', long), 'a signed package too long for the slot')]
        # the boot loader's count of starts comes and goes in the state file (tools/mkgrub.py); what counts is the words that are set
        said = lambda: dict((k, v) for k, v in sl.state(img, t).items() if v)
        before = slots(img, t); st0 = said()
        q = sl.Disk(img, two)
        try:
            desk(q, first=True); q.key('meta_l', 't'); time.sleep(3); q.press('esc', settle=1)
            for want, pkg, what in bad:
                insert(stick, pkg); got = update(q); time.sleep(1)
                same = slots(img, t) == before and said() == st0
                check(got == want and same, '%s is refused, and nothing on the drive changed (answer %s, wanted %s; unchanged: %s)' % (what, got, want, same))
            q.shot(os.path.join(ROOT, 'build/update-refused.ppm'))
            insert(stick, good); got = update(q); time.sleep(2)
            q.shot(os.path.join(ROOT, 'build/update-done.ppm'))
        finally: q.close()
        after = slots(img, t); st = sl.state(img, t)
        get(img, 'boot/neos-b.bin', t + '/b'); get(img, 'boot/neos-b.bin.sig', t + '/b.sig')
        check(got == '1' and open(t + '/b', 'rb').read() == open(new, 'rb').read(), 'a good package is written into the other slot, byte for byte (answer %s)' % got)
        r = subprocess.run([sys.executable, os.path.join(ROOT, 'tools/bootkeys.py'), 'verify', t + '/b'], capture_output=True)
        check(r.returncode == 0, 'its signature for GRUB lies beside it and holds')
        check(after[:2] == before[:2], 'the slot NeOS runs from is untouched')
        check(st.get('slot') == 'a' and st.get('trial') == 'b', 'the state file names the new slot for one trial and keeps the old one as the system (%s)' % st)
        a = sl.start(img, 'bios'); st = sl.state(img, t)
        check(a == 'new' and st.get('trial', '') == '', 'the next start is the new system, and the trial is used up (%s, %s)' % (a, st))
        a = sl.start(img, 'bios')
        check(a == 'old', 'it was not confirmed, so the start after that is the old system again (%s)' % a)
        # the whole way round: NeOS itself as the update, one build number on
        full = t + '/full.upd'; mkupdate.package(os.path.join(ROOT, 'build/inst/neos.bin'), now + 1, full); insert(stick, full)
        q = sl.Disk(img, two)
        try:
            desk(q); q.key('meta_l', 't'); time.sleep(3); q.press('esc', settle=1)
            got = update(q); time.sleep(2)
        finally: q.close()
        st = sl.state(img, t)
        check(got == '1' and st.get('trial') == 'b', 'NeOS writes a newer NeOS into the other slot (answer %s, %s)' % (got, st))
        insert(stick)
        q = sl.Disk(img, two)
        try:
            desk(q); ok = True
            try: q.wait_for('U1', 1, 30)
            except TimeoutError: ok = False
            time.sleep(3)
        finally: q.close()
        st = sl.state(img, t)
        check(ok and st.get('slot') == 'b' and 'trial' not in st, 'it starts on trial, the owner signs in with the same password and files, and it is the system from then on (%s, %s)' % (ok, st))
        # a damaged system slot is mended: slot b is the system now; change one bit of it
        sl.flip(img, t, 'neos-b.bin'); before = slots(img, t)
        q = sl.Disk(img, two)
        try:
            desk(q); ok = True
            try: q.wait_for('H1', 1, 120)
            except TimeoutError: ok = False
            time.sleep(3)
        finally: q.close()
        after = slots(img, t); st = sl.state(img, t)
        get(img, 'boot/neos-b.bin', t + '/b'); get(img, 'boot/neos-b.bin.sig', t + '/b.sig')
        r = subprocess.run([sys.executable, os.path.join(ROOT, 'tools/bootkeys.py'), 'verify', t + '/b'], capture_output=True)
        check(ok and after[2:] == after[:2] and after[:2] == before[:2] and r.returncode == 0,
              "the system's slot damaged: the other one starts, and before sign-in NeOS has written the damaged slot again, signature and all (%s, %s)" % (ok, st))
        q = sl.Disk(img, two)
        try:
            desk(q); time.sleep(20)
            d = q.dbg(); check('H1' not in d and 'H2' not in d and slots(img, t) == after, 'at the next start there is nothing to mend, and nothing is written')
        finally: q.close()
        # the snapshot, put back from Bedrock (docs/STORAGE.md): a note, a snapshot, the note written over; then Bedrock from the
        # start menu, "Put my files back", "Start NeOS"
        import re
        def saved(q, s):
            n = q.count('S0'); q.typ(s); q.press('ret', settle=1); q.wait_for('S0', n + 1, 90); time.sleep(1)
        q = sl.Disk(img)
        try:
            desk(q); q.key('meta_l', 't'); time.sleep(3); q.press('esc', settle=1)
            saved(q, 'echo first > note')
            n = q.count('N'); q.typ('snapshot now'); q.press('ret', settle=1); q.wait_for('N', n + 1, 60); time.sleep(1)
            saved(q, 'echo the second version > note'); time.sleep(3)
        finally: q.close()
        q = sl.Disk(img)
        try:
            q.wait_for('A', 1, 300); q.typ(ti.PW.decode()); q.press('ret'); q.wait_for('E', 1, 240); time.sleep(2)
            q.press('down', settle=1); q.press('ret'); time.sleep(45)
            q.press('left', settle=1); q.press('left', settle=1); q.press('ret', settle=2)
            q.shot(os.path.join(ROOT, 'build/bedrock-files-back.ppm'))
            q.press('ret'); q.wait_for('g1', 1, 400); time.sleep(3)
            got = re.findall(r'R[/=][^\n]*', q.dbg())
        finally: q.close()
        check(got == ['R/home/neo/note 5', 'R=1'], 'Bedrock, "Put my files back": the note is as it was at the snapshot before anyone signs in (%s)' % got)
    print('FAILED %d' % ti.fails if ti.fails else 'all update checks passed')
    sys.exit(1 if ti.fails else 0)
if __name__ == '__main__': main()
