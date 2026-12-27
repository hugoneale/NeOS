#!/usr/bin/env python3
"""Two system slots and the trial start, tried from outside on an installed drive (docs/SECURITY.md).
The test plays the part NeOS will play when it updates itself: it puts a new signed system into the other slot and writes the state file.
What has to hold, on BIOS and on UEFI (the trial also with Secure Boot on):
  - a new system on trial is started once. Unless it is confirmed, the next start is the old system again, by itself.
  - a confirmed slot is the system from then on.
  - a trial whose file was changed or damaged is passed over in the same start: the old system comes up.
  - when the system's own slot is damaged, the other slot starts. With both damaged, nothing starts and the screen says so.
  - a state file that is missing or holds rubbish starts slot a.
The "new system" is the kernel's self-test image: it tells itself apart from NeOS by what it writes to the serial port.
usage: tests/test_slots.py          needs build/neos.iso and what it is made of: tools/build-iso.sh"""
import os, shutil, subprocess, sys, tempfile, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import test_install as ti, test_signed as ts
from test_install import check, B, ROOT
from test_signed import VM, put, get, mt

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
    print('FAILED %d' % ti.fails if ti.fails else 'all slot checks passed')
    sys.exit(1 if ti.fails else 0)
if __name__ == '__main__': main()
