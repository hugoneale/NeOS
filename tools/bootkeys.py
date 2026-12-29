#!/usr/bin/env python3
"""The keys of the signed start, and what is done with them.
usage: bootkeys.py init                 make the keys when there are none
       bootkeys.py pub OUT              the public key GRUB carries inside it (OpenPGP, binary)
       bootkeys.py sign FILE            -> FILE.sig, the signature GRUB asks for before it loads FILE
       bootkeys.py verify FILE          0 when FILE.sig is this key's signature of FILE
       bootkeys.py efisign IN OUT       sign a UEFI program for Secure Boot
       bootkeys.py cert OUT             the Secure Boot certificate (DER), for the owner to enrol in the PC's firmware
       bootkeys.py updpub OUT           the public key NeOS itself checks an update with (Ed25519, 32 bytes)
       bootkeys.py updsign FILE OUT     that key's signature of FILE (64 bytes)
       bootkeys.py pkgpub OUT           the public key NeOS checks a package with (apps, drivers, models, agents: tools/mkpkg.py)
       bootkeys.py pkgsign FILE OUT     that key's signature of FILE (64 bytes)
       bootkeys.py kind                 'release' or 'development'

Three keys, because three programs check: NeOS checks an update before it writes it, with an Ed25519 key (tools/mkupdate.py); GRUB checks the NeOS system file with an OpenPGP key (RSA 4096, SHA-512), and the PC's firmware checks
GRUB with an X.509 certificate (RSA 2048, what every Secure Boot firmware takes).

Where they are: the folder NEOS_KEYS names, or else build/keys. A build without NEOS_KEYS makes itself a key pair and calls itself a
development build: its drives start only what that one build signed, so such a drive cannot take a later update. A release is built with
NEOS_KEYS pointing at a folder kept off the build machine's repository and off the internet; whoever holds it can sign a NeOS that every
installed drive will start. The private halves are stored without a pass phrase: keep the folder on an encrypted drive."""
import os, subprocess, sys
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
RELEASE = bool(os.environ.get('NEOS_KEYS'))
HOME = os.path.abspath(os.environ.get('NEOS_KEYS') or os.path.join(ROOT, 'build', 'keys'))
UPD = os.path.join(HOME, 'update.key'); PKG = os.path.join(HOME, 'package.key'); GPG = os.path.join(HOME, 'gnupg'); KEY = os.path.join(HOME, 'secureboot.key'); CRT = os.path.join(HOME, 'secureboot.crt')
NAME = 'NeOS start' if RELEASE else 'NeOS start (development build, not for release)'

def run(*a, **k): return subprocess.run(a, check=True, stdout=subprocess.PIPE, stderr=subprocess.PIPE, **k)
def gpg(*a):
    # no agent is left running, and the user's own key ring is never touched
    try: return run('gpg', '--homedir', GPG, '--batch', '--no-tty', '--quiet', '--pinentry-mode', 'loopback', '--passphrase', '', *a)
    finally: subprocess.run(['gpgconf', '--homedir', GPG, '--kill', 'gpg-agent'], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)

def init():
    if not os.path.isdir(GPG):
        if RELEASE and os.environ.get('NEOS_KEYS_NEW') != '1':
            sys.exit('NEOS_KEYS=%s holds no keys. New release keys are made only on purpose: run again with NEOS_KEYS_NEW=1' % HOME)
        os.makedirs(GPG, mode=0o700)
        gpg('--quick-generate-key', NAME, 'rsa4096', 'sign', 'never')
    if not (os.path.exists(KEY) and os.path.exists(CRT)):
        run('openssl', 'req', '-x509', '-newkey', 'rsa:2048', '-sha256', '-nodes', '-days', '7300', '-subj', '/CN=%s/' % NAME,
            '-addext', 'keyUsage=critical,digitalSignature', '-addext', 'extendedKeyUsage=codeSigning', '-keyout', KEY, '-out', CRT)
        os.chmod(KEY, 0o600)
    for k in (UPD, PKG):
        if not os.path.exists(k): run('openssl', 'genpkey', '-algorithm', 'ed25519', '-out', k); os.chmod(k, 0o600)

def main():
    a = sys.argv[1:]
    if not a: sys.exit(__doc__)
    if a[0] == 'kind': print('release' if RELEASE else 'development'); return
    init()
    if a[0] == 'pub': open(a[1], 'wb').write(gpg('--export').stdout)
    elif a[0] == 'sign':
        if os.path.exists(a[1] + '.sig'): os.remove(a[1] + '.sig')
        gpg('--digest-algo', 'SHA512', '--output', a[1] + '.sig', '--detach-sign', a[1])
    elif a[0] == 'verify':
        try: gpg('--verify', a[1] + '.sig', a[1])
        except subprocess.CalledProcessError: sys.exit(1)
    elif a[0] == 'efisign': run('sbsign', '--key', KEY, '--cert', CRT, '--output', a[2], a[1])
    elif a[0] == 'updpub': open(a[1], 'wb').write(run('openssl', 'pkey', '-in', UPD, '-pubout', '-outform', 'DER').stdout[-32:])
    elif a[0] == 'updsign': run('openssl', 'pkeyutl', '-sign', '-inkey', UPD, '-rawin', '-in', a[1], '-out', a[2])
    elif a[0] == 'pkgpub': open(a[1], 'wb').write(run('openssl', 'pkey', '-in', PKG, '-pubout', '-outform', 'DER').stdout[-32:])
    elif a[0] == 'pkgsign': run('openssl', 'pkeyutl', '-sign', '-inkey', PKG, '-rawin', '-in', a[1], '-out', a[2])
    elif a[0] == 'cert': run('openssl', 'x509', '-in', CRT, '-outform', 'DER', '-out', a[1])
    elif a[0] != 'init': sys.exit(__doc__)
main()
