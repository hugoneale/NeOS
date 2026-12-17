#!/usr/bin/env python3
"""Crypto known-answer tests and TLS 1.3 sessions for the NeOS kernel, against Python and OpenSSL.
python3 tests/test_tls.py"""
import hashlib, hmac, os, subprocess, sys, tempfile, time

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
BIN = os.path.join(ROOT, 'build', 'neos.bin')
fails = []
def check(name, cond, detail=''):
    print(('PASS ' if cond else 'FAIL ') + name)
    if not cond:
        fails.append(name)
        if detail: print(detail)

def boot(extra, netargs=(), timeout=120):
    cmd = ['qemu-system-x86_64', '-kernel', BIN, '-m', '256M', '-display', 'none', '-serial', 'stdio',
           '-device', 'isa-debug-exit,iobase=0xf4,iosize=4', '-no-reboot', '-append', 'tlstest ' + extra] + list(netargs)
    p = subprocess.Popen(cmd, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
    return p

def run(extra, netargs=(), timeout=120):
    p = boot(extra, netargs)
    try: out, _ = p.communicate(timeout=timeout)
    except subprocess.TimeoutExpired:
        p.kill(); out, _ = p.communicate(); out += '\n<<timeout>>'
    return out

def kats(out):
    d = {}
    for l in out.splitlines():
        if l.startswith('KAT '):
            _, n, h = l.split(' ', 2)
            d[n] = h.strip()
    return d

def tls_session(extra, netargs, cert, key, port=4433, chain=None):
    srv = subprocess.Popen(['openssl', 's_server', '-accept', str(port), '-cert', cert, '-key', key, '-tls1_3'] + (['-cert_chain', chain] if chain else []) + [
                            '-ciphersuites', 'TLS_CHACHA20_POLY1305_SHA256', '-www', '-quiet'],
                           stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    time.sleep(0.7)
    try:
        return run('tlsnet ' + extra, netargs, timeout=150)
    finally:
        srv.kill(); srv.wait()

NET = ['-netdev', 'user,id=n0', '-device', 'virtio-net-pci,netdev=n0,disable-modern=on']

def main():
    out = run('')
    k = kats(out)
    pat = bytes((i * 7) & 255 for i in range(200))
    key = bytes((i * 3) & 255 for i in range(32))
    check('sha-256 "abc"', k.get('s25') == hashlib.sha256(b'abc').hexdigest(), out[-600:])
    check('sha-512 "abc"', k.get('s51') == hashlib.sha512(b'abc').hexdigest())
    check('sha-256 200 bytes (multi-block)', k.get('s26') == hashlib.sha256(pat).hexdigest())
    check('sha-512 200 bytes (multi-block)', k.get('s52') == hashlib.sha512(pat).hexdigest())
    check('hmac-sha256', k.get('hma') == hmac.new(key, pat, hashlib.sha256).hexdigest())
    from cryptography.hazmat.primitives.ciphers.aead import ChaCha20Poly1305
    from cryptography.hazmat.primitives.asymmetric.x25519 import X25519PrivateKey, X25519PublicKey
    from cryptography.hazmat.primitives import serialization as ser
    ak = bytes(i + 1 for i in range(32)); nn = bytes((i * 5) & 255 for i in range(12))
    aad = bytes(i + 100 for i in range(13)); pt = bytes((i * 11) & 255 for i in range(100))
    check('chacha20-poly1305 seal matches OpenSSL', k.get('aea') == ChaCha20Poly1305(ak).encrypt(nn, pt, aad).hex(), out[-500:])
    check('aead open accepts a valid record', k.get('opk') == '1')
    check('aead open rejects a flipped bit', k.get('opb') == '0')
    s1 = bytes(i + 1 for i in range(32)); s2 = bytes(i + 40 for i in range(32))
    raw = lambda pk: pk.public_bytes(ser.Encoding.Raw, ser.PublicFormat.Raw)
    p1 = X25519PrivateKey.from_private_bytes(s1); p2 = X25519PrivateKey.from_private_bytes(s2)
    check('x25519 public key 1', k.get('x1p') == raw(p1.public_key()).hex(), str(k))
    check('x25519 public key 2', k.get('x2p') == raw(p2.public_key()).hex())
    check('x25519 shared secret', k.get('xsh') == p1.exchange(p2.public_key()).hex())
    eds = [l for l in out.splitlines() if l.startswith('KAT ed')]
    check('ed25519: 2 valid signatures accepted', sum(1 for l in eds if l.startswith('KAT ed0') and l.endswith('1')) == 2, '\n'.join(eds))
    check('ed25519: 4 tampered message/signature cases rejected', sum(1 for l in eds if l[6] in '12' and l.endswith('0')) == 4, '\n'.join(eds))
    # ---- WPA2 crypto
    from cryptography.hazmat.primitives.ciphers import Cipher, algorithms, modes
    from cryptography.hazmat.primitives.ciphers.aead import AESCCM
    pat3 = bytes((i * 3) & 255 for i in range(100))
    check('sha-1', k.get('s11') == hashlib.sha1(pat3).hexdigest(), str(k))
    check('hmac-sha1', k.get('h11') == hmac.new(bytes(i + 7 for i in range(20)), pat3, hashlib.sha1).hexdigest())
    check('pbkdf2-hmac-sha1 (4096 rounds, the WPA2 passphrase hash)', k.get('pbk') == hashlib.pbkdf2_hmac('sha1', b'password', b'IEEE', 4096, 32).hex())
    akey = bytes(range(16)); blk = bytes((i * 3) & 255 for i in range(16))
    enc = Cipher(algorithms.AES(akey), modes.ECB()).encryptor().update(blk)
    check('aes-128 encrypt', k.get('aes') == enc.hex())
    check('aes-128 decrypt returns the block', k.get('adc') == blk.hex())
    cn = bytes(i + 50 for i in range(13)); caad = bytes(i + 9 for i in range(22)); cdt = bytes((i * 7) & 255 for i in range(45))
    ct = AESCCM(akey, tag_length=8).encrypt(cn, cdt, caad)
    check('aes-ccm (CCMP: M=8, L=2) seal matches OpenSSL', k.get('ccm') == ct.hex(), str(k.get('ccm')) + ' vs ' + ct.hex())
    check('aes-ccm open accepts its own output', k.get('cco') == '1')
    # ---- TLS 1.3 against OpenSSL s_server with an Ed25519 certificate
    d = tempfile.mkdtemp()
    key, cert = d + '/key.pem', d + '/cert.pem'
    subprocess.run(['openssl', 'genpkey', '-algorithm', 'ed25519', '-out', key], check=True, capture_output=True)
    subprocess.run(['openssl', 'req', '-new', '-x509', '-key', key, '-out', cert, '-days', '30', '-subj', '/CN=localhost'],
                   check=True, capture_output=True)
    der = subprocess.run(['openssl', 'pkey', '-in', key, '-pubout', '-outform', 'DER'], check=True, capture_output=True).stdout
    pin = der[-32:].hex()
    o = tls_session('pin=' + pin, NET, cert, key)
    kk = kats(o)
    check('tls 1.3: handshake with a pinned Ed25519 key succeeds', kk.get('tls') == '1', o[-800:])
    check('tls 1.3: http response decrypted (HTTP/1.0 200 ok)', kk.get('thd') == b'HTTP/1.0 200'.hex(), str(kk))
    check('tls 1.3: multi-record response received intact', int(kk.get('tln', '0')) > 1000, str(kk))
    bad = ('00' if pin[:2] != '00' else '01') + pin[2:]
    o = tls_session('pin=' + bad, NET, cert, key)
    kk = kats(o)
    check('tls 1.3: a wrong pinned key is refused (certificate mismatch)', kk.get('tls') == '0' and kk.get('tfc') == '22', o[-500:])
    # ---- certificate chains: root -> intermediate -> leaf, all Ed25519
    import datetime
    from cryptography import x509
    from cryptography.x509.oid import NameOID
    from cryptography.hazmat.primitives.asymmetric.ed25519 import Ed25519PrivateKey
    from cryptography.hazmat.primitives import serialization as ser, hashes
    def mk(subject, key, issuer_name, issuer_key, ca, san=None, nb=-1, na=30):
        now = datetime.datetime.now(datetime.timezone.utc)
        b = (x509.CertificateBuilder().subject_name(x509.Name([x509.NameAttribute(NameOID.COMMON_NAME, subject)]))
             .issuer_name(x509.Name([x509.NameAttribute(NameOID.COMMON_NAME, issuer_name)])).public_key(key.public_key())
             .serial_number(x509.random_serial_number()).not_valid_before(now + datetime.timedelta(days=nb))
             .not_valid_after(now + datetime.timedelta(days=na))
             .add_extension(x509.BasicConstraints(ca=ca, path_length=None), critical=True))
        if san: b = b.add_extension(x509.SubjectAlternativeName([x509.DNSName(n) for n in san]), critical=False)
        return b.sign(issuer_key, None)
    pem = lambda c: c.public_bytes(ser.Encoding.PEM)
    kpem = lambda k: k.private_bytes(ser.Encoding.PEM, ser.PrivateFormat.PKCS8, ser.NoEncryption())
    raw = lambda k: k.public_key().public_bytes(ser.Encoding.Raw, ser.PublicFormat.Raw).hex()
    rk, ik, lk = Ed25519PrivateKey.generate(), Ed25519PrivateKey.generate(), Ed25519PrivateKey.generate()
    root = mk('NeOS Test Root', rk, 'NeOS Test Root', rk, True)
    inter = mk('NeOS Test Intermediate', ik, 'NeOS Test Root', rk, True)
    def pki(name, san, nb=-1, na=30, signer=ik, issuer='NeOS Test Intermediate', leafca=False):
        leaf = mk('leaf', lk, issuer, signer, leafca, san, nb, na)
        open(d + '/%s.pem' % name, 'wb').write(pem(leaf))
        open(d + '/%s.key' % name, 'wb').write(kpem(lk))
        return d + '/%s.pem' % name, d + '/%s.key' % name
    open(d + '/inter.pem', 'wb').write(pem(inter))
    c, kf = pki('good', ['localhost'])
    o = tls_session('ca1=' + raw(rk), NET, c, kf, chain=d + '/inter.pem')
    kk = kats(o)
    check('x509: leaf + intermediate chain to a trusted root, host name and dates ok', kk.get('tls') == '1' and kk.get('thd') == b'HTTP/1.0 200'.hex(), o[-700:])
    o = tls_session('ca1=' + raw(ik), NET, c, kf, chain=d + '/inter.pem')
    check('x509: an intermediate key as the trust anchor works too', kats(o).get('tls') == '1', o[-400:])
    o = tls_session('ca1=' + raw(lk), NET, c, kf, chain=d + '/inter.pem')
    check('x509: the leaf key itself as an anchor works', kats(o).get('tls') == '1', o[-400:])
    o = tls_session('ca1=' + raw(Ed25519PrivateKey.generate()), NET, c, kf, chain=d + '/inter.pem')
    check('x509: an unknown trust anchor is refused', kats(o).get('tls') == '0' and kats(o).get('tfc') == '04')
    c2, k2 = pki('wrongname', ['other.example'])
    o = tls_session('ca1=' + raw(rk), NET, c2, k2, chain=d + '/inter.pem')
    check('x509: a certificate for another host name is refused', kats(o).get('tls') == '0' and kats(o).get('tfc') == '04')
    c3, k3 = pki('expired', ['localhost'], nb=-30, na=-1)
    o = tls_session('ca1=' + raw(rk), NET, c3, k3, chain=d + '/inter.pem')
    check('x509: an expired certificate is refused', kats(o).get('tls') == '0' and kats(o).get('tfc') == '04')
    c4, k4 = pki('forged', ['localhost'], signer=lk, issuer='NeOS Test Intermediate')
    o = tls_session('ca1=' + raw(rk), NET, c4, k4, chain=d + '/inter.pem')
    check('x509: a leaf not signed by the intermediate is refused', kats(o).get('tls') == '0' and kats(o).get('tfc') == '04')
    c5, k5 = pki('wild', ['*.localhost', 'x.test'])
    o = tls_session('ca1=' + raw(rk), NET, c5, k5, chain=d + '/inter.pem')
    check('x509: *.localhost does not match the bare name localhost', kats(o).get('tls') == '0')
    print('\n%d failed' % len(fails) if fails else '\nall tls/crypto tests passed')
    sys.stdout.flush()
    os._exit(1 if fails else 0)
main()
