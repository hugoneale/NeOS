#!/usr/bin/env python3
"""HTTPS as public websites do it: RSA and ECDSA signatures, certificate chains and the roots NeOS carries.
python3 tests/test_https.py

1. Signatures: the kernel checks cases fed from here: NIST's published ECDSA (P-256, P-384) and RSA PKCS #1 v1.5 cases, right and
   wrong ones, RSA-PSS and more made with Python's cryptography package, and malformed signatures and keys.
2. Roots: every root in kernel/roots.pem signed itself. The kernel checks each such signature with the key it carries for that root.
3. Chains: made here in every way that must be refused (expired, another host, not a CA, changed, unknown root ...) and the ways
   that must pass.
4. Whole connections to `openssl s_server` with RSA, P-256 and P-384 certificates, and the ones that must be refused."""
import datetime, hashlib, os, re, socket, struct, subprocess, sys, tempfile, threading, time

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
BIN = os.path.join(ROOT, 'build', 'neos.bin')
VEC = os.path.join(ROOT, 'tests', 'vectors')
fails = []
def check(name, cond, detail=''):
    print(('PASS ' if cond else 'FAIL ') + name, flush=True)
    if not cond:
        fails.append(name)
        if detail: print(detail)

from cryptography import x509
from cryptography.x509.oid import NameOID, ExtendedKeyUsageOID, ObjectIdentifier
from cryptography.hazmat.primitives import hashes, serialization as ser
from cryptography.hazmat.primitives.asymmetric import ec, rsa, padding, utils, ed25519

NET = ['-netdev', 'user,id=n0', '-device', 'virtio-net-pci,netdev=n0,disable-modern=on']
SPKI = lambda pub: pub.public_bytes(ser.Encoding.DER, ser.PublicFormat.SubjectPublicKeyInfo)
DER = lambda c: c.public_bytes(ser.Encoding.DER)
HASH = {1: hashes.SHA256, 2: hashes.SHA384, 3: hashes.SHA512}

def qemu(append, timeout=900):
    cmd = ['qemu-system-x86_64', '-kernel', BIN, '-m', '256M', '-display', 'none', '-serial', 'stdio',
           '-device', 'isa-debug-exit,iobase=0xf4,iosize=4', '-no-reboot', '-append', append] + NET
    return subprocess.Popen(cmd, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)

def feed(cases, port=4434):
    """cases: (what, a, b, c). Returns the kernel's answers, one 0 or 1 for each, and what it printed."""
    srv = socket.socket(); srv.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
    srv.bind(('127.0.0.1', port)); srv.listen(1); srv.settimeout(120)
    p = qemu('tlstest pkfeed')
    got = []
    try:
        c, _ = srv.accept(); c.settimeout(120)
        for what, a, b, m in cases:
            c.sendall(struct.pack('<IIII', what, len(a), len(b), len(m)) + a + b + m)
            r = c.recv(1)
            if not r: break
            if what == 120:
                def exact(n):
                    b = b''
                    while len(b) < n:
                        x = c.recv(n - len(b))
                        if not x: break
                        b += x
                    return b
                n = int.from_bytes(exact(2), 'big')
                got.append(exact(n).decode('latin1'))
                continue
            got.append(r[0] - 48)
        c.sendall(struct.pack('<IIII', 0, 0, 0, 0))
        c.close()
    except (socket.timeout, OSError) as e:
        print('feed stopped: %r after %d cases' % (e, len(got)))
    finally:
        srv.close()
        try: out, _ = p.communicate(timeout=60)
        except subprocess.TimeoutExpired:
            p.kill(); out, _ = p.communicate()
    return got, out

def report(title, cases, names, want, got):
    bad = [(names[i], want[i], got[i] if i < len(got) else None) for i in range(len(cases)) if i >= len(got) or got[i] != want[i]]
    check('%s: %d cases, %d to accept and %d to refuse' % (title, len(cases), sum(want), len(want) - sum(want)), not bad,
          '\n'.join('  %s: wanted %s, got %s' % b for b in bad[:20]))

# ---------------------------------------------------------------- 1. signatures
def rsp(path):
    """a NIST response file as a list of (section header, {name: value}) in order, one per 'Result' line"""
    sec, cur, out = '', {}, []
    for l in open(path):
        l = l.strip()
        if not l or l[0] == '#': continue
        if l[0] == '[': sec = l; continue
        k, _, v = l.partition(' = ')
        cur[k] = v
        if k == 'Result':
            out.append((sec, dict(cur)))
    return out

def sig_cases():
    cs, names, want = [], [], []
    def add(name, what, key, sig, msg, ok):
        cs.append((what, key, sig, msg)); names.append(name); want.append(1 if ok else 0)
    hn = {'SHA-256': 1, 'SHA-384': 2, 'SHA-512': 3, 'SHA256': 1, 'SHA384': 2, 'SHA512': 3}
    # NIST ECDSA
    for i, (sec, v) in enumerate(rsp(os.path.join(VEC, 'ecdsa_sigver.rsp'))):
        cname, h = sec.strip('[]').split(',')
        curve = ec.SECP256R1() if cname == 'P-256' else ec.SECP384R1()
        ok = v['Result'].startswith('P')
        try:
            key = SPKI(ec.EllipticCurvePublicNumbers(int(v['Qx'], 16), int(v['Qy'], 16), curve).public_key())
        except ValueError:
            # a key that is not on the curve: Python refuses to build it, NeOS must refuse it too
            L = 32 if cname == 'P-256' else 48
            good = SPKI(ec.generate_private_key(curve).public_key())
            key = good[:-2 * L] + int(v['Qx'], 16).to_bytes(L, 'big') + int(v['Qy'], 16).to_bytes(L, 'big')
        sig = utils.encode_dss_signature(int(v['R'], 16), int(v['S'], 16))
        add('NIST ECDSA %s %s #%d (%s)' % (cname, h, i, v['Result']), 4 + hn[h], key, sig, bytes.fromhex(v['Msg']), ok)
    # NIST RSA PKCS #1 v1.5
    for i, (sec, v) in enumerate(rsp(os.path.join(VEC, 'rsa_sigver15.rsp'))):
        if v['SHAAlg'] not in hn: continue
        key = SPKI(rsa.RSAPublicNumbers(int(v['e'], 16), int(v['n'], 16)).public_key())
        add('NIST RSA %s %s #%d (%s)' % (sec, v['SHAAlg'], i, v['Result']), 1 + hn[v['SHAAlg']], key, bytes.fromhex(v['S']),
            bytes.fromhex(v['Msg']), v['Result'].startswith('P'))
    # RSA made here: PKCS #1 v1.5 and PSS, 2048 to 4096 bits
    msg = bytes((i * 13 + 5) & 255 for i in range(333))
    for bits in (2048, 3072, 4096):
        sk = rsa.generate_private_key(65537, bits); key = SPKI(sk.public_key())
        for h in (1, 2, 3):
            H = HASH[h]()
            s15 = sk.sign(msg, padding.PKCS1v15(), H)
            pss = sk.sign(msg, padding.PSS(padding.MGF1(H), H.digest_size), H)
            add('RSA-%d PKCS1 sha%d' % (bits, h), 1 + h, key, s15, msg, True)
            add('RSA-%d PSS sha%d' % (bits, h), 7 + h, key, pss, msg, True)
            add('RSA-%d PSS sha%d, message changed' % (bits, h), 7 + h, key, pss, msg + b'x', False)
            bad = bytearray(pss); bad[len(bad) // 2] ^= 4
            add('RSA-%d PSS sha%d, signature changed' % (bits, h), 7 + h, key, bytes(bad), msg, False)
            add('RSA-%d PKCS1 signature offered as PSS sha%d' % (bits, h), 7 + h, key, s15, msg, False)
            add('RSA-%d PSS signature offered as PKCS1 sha%d' % (bits, h), 1 + h, key, pss, msg, False)
            add('RSA-%d PSS sha%d checked with another hash' % (bits, h), 7 + (h % 3) + 1, key, pss, msg, False)
            short = sk.sign(msg, padding.PSS(padding.MGF1(H), 20), H)
            add('RSA-%d PSS sha%d with a salt of 20 bytes (TLS wants one as long as the hash)' % (bits, h), 7 + h, key, short, msg, False)
            add('RSA-%d PSS sha%d, one byte too short' % (bits, h), 7 + h, key, pss[1:], msg, False)
            add('RSA-%d PKCS1 sha%d, zero in front' % (bits, h), 1 + h, key, b'\0' + s15, msg, False)
        n = sk.public_key().public_numbers().n
        add('RSA-%d signature = modulus' % bits, 2, key, n.to_bytes(bits // 8, 'big'), msg, False)
        add('RSA-%d signature = 0' % bits, 2, key, bytes(bits // 8), msg, False)
        add('RSA-%d signature = 1' % bits, 2, key, (1).to_bytes(bits // 8, 'big'), msg, False)
        add('RSA-%d signature under an ECDSA name' % bits, 5, key, s15, msg, False)
    small = rsa.generate_private_key(65537, 1024)
    add('RSA-1024 is too small to be accepted', 2, SPKI(small.public_key()), small.sign(msg, padding.PKCS1v15(), hashes.SHA256()), msg, False)
    e3 = rsa.generate_private_key(3, 2048)
    add('RSA-2048 with exponent 3, a right signature', 2, SPKI(e3.public_key()), e3.sign(msg, padding.PKCS1v15(), hashes.SHA256()), msg, True)
    # Bleichenbacher's forgery for exponent 3: a cube root with the hash in front and rubbish behind must be refused
    n3 = e3.public_key().public_numbers().n
    di = bytes.fromhex('3031300d060960864801650304020105000420') + hashlib.sha256(msg).digest()
    em = b'\x00\x01' + b'\xff' * 8 + b'\x00' + di
    target = int.from_bytes(em + b'\xff' * (256 - len(em)), 'big')
    lo, hi = 0, 1 << 700
    while lo < hi:
        mid = (lo + hi + 1) // 2
        if mid ** 3 <= target: lo = mid
        else: hi = mid - 1
    assert (lo ** 3).to_bytes(256, 'big').startswith(em)
    add('RSA exponent 3: forged cube root with rubbish after the hash', 2, SPKI(e3.public_key()), lo.to_bytes(256, 'big'), msg, False)
    # ECDSA made here, and the edges
    for curve, L, h in ((ec.SECP256R1(), 32, 1), (ec.SECP384R1(), 48, 2)):
        nm = curve.name
        order = {32: 0xffffffff00000000ffffffffffffffffbce6faada7179e84f3b9cac2fc632551,
                 48: 0xffffffffffffffffffffffffffffffffffffffffffffffffc7634d81f4372ddf581a0db248b0a77aecec196accc52973}[L]
        for k in range(12):
            sk = ec.generate_private_key(curve); key = SPKI(sk.public_key())
            hh = 1 + (k % 3)
            m = os.urandom(20 + k * 37)
            sig = sk.sign(m, ec.ECDSA(HASH[hh]()))
            add('%s with sha%d #%d' % (nm, hh, k), 4 + hh, key, sig, m, True)
            add('%s with sha%d #%d, message changed' % (nm, hh, k), 4 + hh, key, sig, m + b'\0', False)
            add('%s with sha%d #%d, checked with another hash' % (nm, hh, k), 4 + (hh % 3) + 1, key, sig, m, False)
            r, s = utils.decode_dss_signature(sig)
            add('%s #%d, s replaced by n - s (also right)' % (nm, k), 4 + hh, key, utils.encode_dss_signature(r, order - s), m, True)
            add('%s #%d, r + 1' % (nm, k), 4 + hh, key, utils.encode_dss_signature(r + 1, s), m, False)
        sk = ec.generate_private_key(curve); key = SPKI(sk.public_key())
        sig = sk.sign(msg, ec.ECDSA(HASH[h]()))
        r, s = utils.decode_dss_signature(sig)
        enc = utils.encode_dss_signature
        for name, sg in (('r = 0', enc(0, s)), ('s = 0', enc(r, 0)), ('r = n', enc(order, s)), ('s = n', enc(r, order)),
                         ('r + n', enc(r + order, s)), ('s + n', enc(r, s + order)), ('r = s = 0', enc(0, 0)),
                         ('r = 1, s = 1', enc(1, 1)), ('r = n - 1', enc(order - 1, s)),
                         ('a byte after the signature', sig + b'\0'), ('cut short', sig[:-1]), ('empty', b''),
                         ('r negative', sig[:4] + bytes([sig[4] | 0x80]) + sig[5:] if sig[3] == L else sig[:-1]),
                         ('r and s as plain bytes', r.to_bytes(L, 'big') + s.to_bytes(L, 'big')),
                         ('three numbers', b'\x30' + bytes([len(sig) - 2 + 3]) + sig[2:] + b'\x02\x01\x01')):
            add('%s %s' % (nm, name), 4 + h, key, sg, msg, False)
        # keys that are not points of the curve
        flip = bytearray(key); flip[-1] ^= 1
        add('%s key not on the curve' % nm, 4 + h, bytes(flip), sig, msg, False)
        zero = key[:-2 * L] + bytes(2 * L)
        add('%s key (0, 0)' % nm, 4 + h, zero, sig, msg, False)
        prime = {32: 2**256 - 2**224 + 2**192 + 2**96 - 1, 48: 2**384 - 2**128 - 2**96 + 2**32 - 1}[L]
        pn = sk.public_key().public_numbers()
        big = key[:-2 * L] + (pn.x + prime).to_bytes(L + 1, 'big')[-L:] + pn.y.to_bytes(L, 'big') if pn.x + prime < 1 << (8 * L) else None
        if big: add('%s key with x + p' % nm, 4 + h, big, sig, msg, False)
        add('%s signature under an RSA name' % nm, 1 + h, key, sig, msg, False)
        add('%s signature under a PSS name' % nm, 7 + h, key, sig, msg, False)
    # AES-128-GCM against OpenSSL's: opened, sealed again, and changed ones refused
    from cryptography.hazmat.primitives.ciphers.aead import AESGCM
    for n, an in ((0, 0), (1, 5), (15, 13), (16, 5), (17, 0), (100, 5), (1400, 5), (16001, 5)):
        key, nonce, aad, pt = os.urandom(16), os.urandom(12), os.urandom(an), os.urandom(n)
        ct = AESGCM(key).encrypt(nonce, pt, aad)
        add('AES-128-GCM %d bytes, %d of additional data' % (n, an), 110, key + nonce, aad, ct, n <= 16000)
        if n <= 16000:
            bad = bytearray(ct); bad[-1] ^= 1
            add('AES-128-GCM %d bytes, tag changed' % n, 110, key + nonce, aad, bytes(bad), False)
            if n:
                bad = bytearray(ct); bad[0] ^= 0x80
                add('AES-128-GCM %d bytes, first byte changed' % n, 110, key + nonce, aad, bytes(bad), False)
            if an:
                add('AES-128-GCM %d bytes, additional data changed' % n, 110, key + nonce, aad[:-1] + bytes([aad[-1] ^ 1]), ct, False)
    ek = ed25519.Ed25519PrivateKey.generate()
    add('Ed25519 through the same door', 1, SPKI(ek.public_key()), ek.sign(msg), msg, True)
    add('Ed25519, message changed', 1, SPKI(ek.public_key()), ek.sign(msg), msg + b'!', False)
    return cs, names, want

# ---------------------------------------------------------------- 2. and 3. chains
def cert_list(ders):
    return b''.join(len(d).to_bytes(3, 'big') + d + b'\0\0' for d in ders)

def root_cases():
    import base64, warnings
    warnings.simplefilter('ignore')
    pem = open(os.path.join(ROOT, 'kernel', 'roots.pem')).read()
    cs, names, want = [], [], []
    now = datetime.datetime.now(datetime.timezone.utc)
    for m in re.finditer(r'-----BEGIN CERTIFICATE-----(.*?)-----END CERTIFICATE-----', pem, re.S):
        der = base64.b64decode(m.group(1))
        c = x509.load_der_x509_certificate(der)
        k = c.public_key()
        okkey = isinstance(k, rsa.RSAPublicKey) and 2048 <= k.key_size <= 4096 or \
                isinstance(k, ec.EllipticCurvePublicKey) and k.curve.name in ('secp256r1', 'secp384r1')
        okhash = isinstance(c.signature_hash_algorithm, (hashes.SHA256, hashes.SHA384, hashes.SHA512))
        oksig = c.signature_algorithm_oid.dotted_string in ('1.2.840.113549.1.1.11', '1.2.840.113549.1.1.12', '1.2.840.113549.1.1.13',
                                                           '1.2.840.10045.4.3.2', '1.2.840.10045.4.3.3', '1.2.840.10045.4.3.4')
        known = ('2.5.29.17', '2.5.29.19', '2.5.29.15', '2.5.29.37')
        okext = all(not e.critical or e.oid.dotted_string in known for e in c.extensions)
        # an older cryptography package gives these without a time zone, and they are UTC
        utc = lambda t: t.replace(tzinfo=datetime.timezone.utc)
        okdate = utc(c.not_valid_before) <= now <= utc(c.not_valid_after)
        okv = c.version == x509.Version.v3
        cs.append((101, cert_list([der]), b'', b''))
        names.append(c.subject.rfc4514_string()[:70])
        want.append(1 if okkey and okhash and oksig and okext and okdate and okv else 0)
    return cs, names, want

class CA:
    def __init__(self, cn, key, issuer=None, ca=True, days=(-10, 365), ku=True, sign_hash=None, extra=()):
        self.key, self.cn = key, cn
        self.name = x509.Name([x509.NameAttribute(NameOID.COMMON_NAME, cn)])
        now = datetime.datetime.now(datetime.timezone.utc)
        iss = issuer or self
        b = (x509.CertificateBuilder().subject_name(self.name).issuer_name(iss.name).public_key(key.public_key())
             .serial_number(x509.random_serial_number())
             .not_valid_before(now + datetime.timedelta(days=days[0])).not_valid_after(now + datetime.timedelta(days=days[1])))
        if ca is not None:
            b = b.add_extension(x509.BasicConstraints(ca=ca, path_length=None), critical=True)
        if ku is not None:
            b = b.add_extension(x509.KeyUsage(digital_signature=True, content_commitment=False, key_encipherment=False,
                data_encipherment=False, key_agreement=False, key_cert_sign=bool(ku), crl_sign=bool(ku), encipher_only=False,
                decipher_only=False), critical=True)
        for e, crit in extra: b = b.add_extension(e, critical=crit)
        self.cert = b.sign(iss.key, None if isinstance(iss.key, ed25519.Ed25519PrivateKey) else (sign_hash or hashes.SHA256()))
        self.der = DER(self.cert)
        self.pin = hashlib.sha256(SPKI(key.public_key())).digest()

def leaf(issuer, key, names=('localhost',), **kw):
    extra = [(x509.SubjectAlternativeName([x509.DNSName(n) for n in names]), False)] + list(kw.pop('extra', ()))
    kw.setdefault('ca', False); kw.setdefault('ku', 0)
    return CA('leaf', key, issuer=issuer, extra=extra, **kw)

def chain_cases():
    P256 = lambda: ec.generate_private_key(ec.SECP256R1())
    P384 = lambda: ec.generate_private_key(ec.SECP384R1())
    R = lambda bits=2048: rsa.generate_private_key(65537, bits)
    cs, names, want = [], [], []
    def trust(*cas):
        cs.append((103, b'', b'', b'')); names.append('forget'); want.append(1)
        for c in cas:
            cs.append((104, c.der, b'', b'')); names.append('root ' + c.cn); want.append(1)
    def pin(c):
        cs.append((103, b'', b'', b'')); names.append('forget'); want.append(1)
        cs.append((102, c.pin, b'', b'')); names.append('pin ' + c.cn); want.append(1)
    def add(name, certs, host, ok):
        cs.append((100, cert_list([c.der if hasattr(c, 'der') else c for c in certs]), host.encode(), b''))
        names.append(name); want.append(1 if ok else 0)
    root = CA('root rsa 4096', R(4096))
    mid = CA('mid p384', P384(), issuer=root, sign_hash=hashes.SHA384())
    lf = leaf(mid, P256(), sign_hash=hashes.SHA384())
    trust(root)
    add('RSA-4096 root, P-384 intermediate, P-256 leaf', [lf, mid], 'localhost', True)
    add('the same with the root sent too', [lf, mid, root], 'localhost', True)
    add('the same in another order', [lf, root, mid], 'localhost', True)
    other = CA('someone else', P256())
    add('the same with a certificate nobody needs', [lf, other, mid], 'localhost', True)
    add('another host name', [lf, mid], 'example.com', False)
    add('no host name', [lf, mid], '', False)
    add('the intermediate missing', [lf], 'localhost', False)
    add('the intermediate first (it has no name for the host)', [mid, lf], 'localhost', False)
    bad = bytearray(lf.der); bad[-5] ^= 1
    add('leaf signature changed', [bytes(bad), mid], 'localhost', False)
    i = lf.der.index(b'localhost'); bad = bytearray(lf.der); bad[i] ^= 1
    add('leaf contents changed', [bytes(bad), mid], 'localhost', False)
    bad = bytearray(mid.der); bad[-5] ^= 1
    add('intermediate signature changed', [lf, bytes(bad)], 'localhost', False)
    add('cut short', [lf.der[:-1], mid], 'localhost', False)
    cs.append((100, cert_list([lf.der, mid.der])[:-1], b'localhost', b'')); names.append('list cut short'); want.append(0)
    cs.append((100, b'', b'localhost', b'')); names.append('empty list'); want.append(0)
    add('expired leaf', [leaf(mid, P256(), days=(-30, -1)), mid], 'localhost', False)
    add('leaf not valid yet', [leaf(mid, P256(), days=(1, 30)), mid], 'localhost', False)
    oldmid = CA('mid p384', mid.key, issuer=root, days=(-300, -2))
    add('expired intermediate', [lf, oldmid], 'localhost', False)
    notca = CA('not a ca', P256(), issuer=root, ca=False)
    add('intermediate that is not a CA', [leaf(notca, P256()), notca], 'localhost', False)
    noext = CA('says nothing', P256(), issuer=root, ca=None, ku=None)
    add('intermediate without basicConstraints', [leaf(noext, P256()), noext], 'localhost', False)
    noku = CA('may not sign', P256(), issuer=root, ku=0)
    add('intermediate whose key usage does not allow signing certificates', [leaf(noku, P256()), noku], 'localhost', False)
    add('a leaf used as a CA', [leaf(lf, P256()), lf, mid], 'localhost', False)
    eku = lambda *o: [(x509.ExtendedKeyUsage(list(o)), False)]
    add('leaf for servers (extended key usage)', [leaf(mid, P256(), extra=eku(ExtendedKeyUsageOID.SERVER_AUTH, ExtendedKeyUsageOID.CLIENT_AUTH)), mid], 'localhost', True)
    add('leaf only for e-mail and clients', [leaf(mid, P256(), extra=eku(ExtendedKeyUsageOID.CLIENT_AUTH, ExtendedKeyUsageOID.EMAIL_PROTECTION)), mid], 'localhost', False)
    odd = [(x509.UnrecognizedExtension(ObjectIdentifier('1.3.6.1.4.1.55555.1'), b'\x05\x00'), True)]
    add('leaf with a critical extension NeOS does not know', [leaf(mid, P256(), extra=odd), mid], 'localhost', False)
    odd2 = [(x509.UnrecognizedExtension(ObjectIdentifier('1.3.6.1.4.1.55555.1'), b'\x05\x00'), False)]
    add('leaf with an unknown extension that is not critical', [leaf(mid, P256(), extra=odd2), mid], 'localhost', True)
    nc = [(x509.NameConstraints([x509.DNSName('example.org')], None), True)]
    ncmid = CA('only example.org', P256(), issuer=root, extra=nc)
    add('intermediate limited to other names (name constraints are refused whole)', [leaf(ncmid, P256()), ncmid], 'localhost', False)
    wl = leaf(mid, P256(), names=('*.example.org', 'example.net'))
    add('wildcard: www.example.org', [wl, mid], 'www.example.org', True)
    add('wildcard: WWW.Example.ORG', [wl, mid], 'WWW.Example.ORG', True)
    add('wildcard: example.org itself', [wl, mid], 'example.org', False)
    add('wildcard: a.b.example.org', [wl, mid], 'a.b.example.org', False)
    add('second name', [wl, mid], 'example.net', True)
    add('a name that only starts the same', [wl, mid], 'example.net.evil.test', False)
    # other shapes of chain
    trust()
    add('nothing trusted', [lf, mid, root], 'localhost', False)
    r2 = CA('root p256', P256()); m2 = CA('mid rsa 2048', R(), issuer=r2); l2 = leaf(m2, R(), sign_hash=hashes.SHA512())
    trust(r2)
    add('P-256 root, RSA-2048 intermediate (SHA-256), RSA leaf (SHA-512)', [l2, m2], 'localhost', True)
    add('the other root is not trusted now', [lf, mid, root], 'localhost', False)
    trust(m2)
    add('an intermediate taken as a root', [l2], 'localhost', True)
    pin(m2)
    add('the key of an intermediate named as trusted', [l2, m2], 'localhost', True)
    add('the same, the intermediate not sent', [l2], 'localhost', False)
    pin(l2)
    add('the key of the leaf named as trusted', [l2], 'localhost', True)
    add('the key of the leaf named as trusted, wrong host', [l2], 'other', False)
    r3 = CA('root p384', P384()); a = CA('a', R(3072), issuer=r3, sign_hash=hashes.SHA384()); b = CA('b', P256(), issuer=a, sign_hash=hashes.SHA512())
    c = CA('c', P384(), issuer=b); d = CA('d', R(), issuer=c, sign_hash=hashes.SHA384()); l3 = leaf(d, P384())
    trust(r3)
    add('five certificates deep, every kind of key', [l3, d, c, b, a], 'localhost', True)
    add('the same, one link missing', [l3, d, c, a], 'localhost', False)
    e = CA('e', P256(), issuer=d); f = CA('f', P256(), issuer=e); g = CA('g', P256(), issuer=f); l4 = leaf(g, P256())
    add('eight certificates deep', [l4, g, f, e, d, c, b, a], 'localhost', True)
    add('nine certificates: more than NeOS takes', [l4, g, f, e, d, c, b, a, r3], 'localhost', False)
    # two certificates that sign each other and nothing trusted: must end, refused
    k1, k2 = P256(), P256()
    x1 = CA('loop one', k1); x2 = CA('loop two', k2, issuer=x1); x1b = CA('loop one', k1, issuer=x2)
    trust()
    add('certificates that sign each other in a circle', [leaf(x2, P256()), x2, x1b], 'localhost', False)
    er = CA('root ed25519', ed25519.Ed25519PrivateKey.generate()); el = leaf(er, ed25519.Ed25519PrivateKey.generate())
    trust(er)
    add('Ed25519 root and leaf', [el], 'localhost', True)
    return cs, names, want

def fuzz_cases(n=500):
    """a good chain, damaged in one place at a time: whatever arrives, the kernel must answer, and accept only what is whole"""
    import random
    rnd = random.Random(4)
    root = CA('fuzz root', rsa.generate_private_key(65537, 2048))
    mid = CA('fuzz mid', ec.generate_private_key(ec.SECP384R1()), issuer=root)
    lf = leaf(mid, ec.generate_private_key(ec.SECP256R1()), names=('localhost', '*.example.org'),
              extra=[(x509.ExtendedKeyUsage([ExtendedKeyUsageOID.SERVER_AUTH]), False)])
    good = cert_list([lf.der, mid.der])
    whole = set(range(3, 3 + len(lf.der))) | set(range(8 + len(lf.der), 8 + len(lf.der) + len(mid.der)))
    cs = [(103, b'', b'', b''), (104, root.der, b'', b''), (100, good, b'localhost', b'')]
    names, want = ['forget', 'root', 'the chain as it is'], [1, 1, 1]
    for i in range(n):
        b = bytearray(good); kind = rnd.randrange(6); touched = True
        if kind == 0:
            p = rnd.randrange(len(b)); b[p] ^= 1 << rnd.randrange(8); touched = p in whole
        elif kind == 1:
            p = rnd.randrange(len(b)); b[p] = rnd.choice((0, 0x7f, 0x80, 0x81, 0x82, 0x83, 0xff)); touched = p in whole and b[p] != good[p]
        elif kind == 2: b = b[:rnd.randrange(len(b))]
        elif kind == 3:
            p = rnd.randrange(len(b)); del b[p:p + rnd.randrange(1, 9)]
        elif kind == 4:
            p = rnd.randrange(len(b)); b[p:p] = bytes(rnd.randrange(256) for _ in range(rnd.randrange(1, 9)))
        else:
            p = rnd.randrange(len(b) - 4); q = rnd.randrange(len(b) - 4); b[p:p + 4], b[q:q + 4] = b[q:q + 4], b[p:p + 4]
            touched = bytes(b) != good
        cs.append((100, bytes(b), b'localhost', b'')); names.append('damaged #%d (kind %d)' % (i, kind))
        want.append(0 if touched else None)
    return cs, names, want

def fuzz():
    cs, names, want = fuzz_cases()
    got, out = feed(cs)
    bad = [names[i] for i in range(len(cs)) if i >= len(got) or (want[i] is not None and got[i] != want[i])]
    check('damaged chains: %d of them, each answered, none accepted (%d refused)' % (len(cs) - 3, sum(1 for g in got[3:] if g == 0)),
          not bad and len(got) == len(cs) and 'NEOS-PANIC' not in out, ', '.join(bad[:10]) + out[-600:])

# ---------------------------------------------------------------- the text of a page
def page_cases():
    H = b'HTTP/1.1 200 OK\r\nContent-Type: text/html\r\n'
    html = (b'<!doctype html><html><head><title>A  page</title><style>p { color: red }</style>'
            b'<script>var x = "<p>not text</p>"; if (1 < 2) x = 3;</script></head>'
            b'<body><h1>Head\n line</h1><p>First   paragraph, with <a href="/x">a link</a>.</p>'
            b'<ul><li>one</li><LI>two</LI></ul><div>caf\xc3\xa9 costs 5 &amp; more</div><br><br><p></p>end</body></html>')
    want = 'A page\nHead line\nFirst paragraph, with a link.\none\ntwo\ncaf costs 5 &amp; more\nend'
    def chunked(b, sizes):
        o, i = b'', 0
        for n in sizes + [10 ** 6]:
            part = b[i:i + n]; i += n
            if not part: break
            o += b'%x\r\n' % len(part) + part + b'\r\n'
        return o + b'0\r\n\r\n'
    cs = [('plain', H + b'Content-Length: %d\r\n\r\n' % len(html) + html, want),
          ('in chunks', H + b'Transfer-Encoding: chunked\r\n\r\n' + chunked(html, [1, 16, 255, 7]), want),
          ('in chunks, header in other letters', H + b'transfer-encoding: CHUNKED\r\n\r\n' + chunked(html, [100]), want),
          ('no headers end', b'HTTP/1.1 200 OK\r\nContent-Type: text/html\r\n', ''),
          ('empty body', H + b'\r\n', ''),
          ('a tag never closed', H + b'\r\nabc <b', 'abc '),
          ('a script never closed', H + b'\r\nabc<script>x', 'abc'),
          ('a chunk longer than the answer', H + b'Transfer-Encoding: chunked\r\n\r\nffff\r\nabc', 'abc'),
          ('a chunk length that is no number', H + b'Transfer-Encoding: chunked\r\n\r\nzz\r\nabc', ''),
          ('a page longer than is kept', H + b'\r\n' + b'word ' * 1000, ('word ' * 1000)[:1800]),
          ('nothing but tags', H + b'\r\n' + b'<' * 3000, ''),
          ('bytes of every value', H + b'\r\n' + bytes(range(256)) * 3, None)]
    return cs

def pages():
    cs = page_cases()
    got, out = feed([(120, a, b'', b'') for _, a, _ in cs])
    bad = []
    for i, (name, _, want) in enumerate(cs):
        g = got[i] if i < len(got) else None
        if g is None or (want is not None and g != want) or (want is None and (len(g) > 1800 or any(ord(ch) > 126 for ch in g))):
            bad.append('  %s: wanted %r, got %r' % (name, want, g))
    check('the text of a page: %d answers, whole, in chunks, cut off and malformed' % len(cs), not bad, '\n'.join(bad) + out[-300:])

# ---------------------------------------------------------------- 4. whole connections
def kats(out):
    d = {}
    for l in out.splitlines():
        if l.startswith('KAT '):
            p = l.split(' ', 2)
            if len(p) == 3: d[p[1]] = p[2].strip()
    return d

def session(tmp, name, chain, key, pin, port, host='localhost', extra_args=(), append='tlstest tlsnet', suite='TLS_CHACHA20_POLY1305_SHA256', old=None):
    """chain: leaf first. Returns the kernel's lines."""
    cp, kp, ip = [os.path.join(tmp, name + s) for s in ('.crt', '.key', '.chain')]
    open(cp, 'wb').write(chain[0].cert.public_bytes(ser.Encoding.PEM))
    open(ip, 'wb').write(b''.join(c.cert.public_bytes(ser.Encoding.PEM) for c in chain[1:]))
    open(kp, 'wb').write(key.private_bytes(ser.Encoding.PEM, ser.PrivateFormat.PKCS8, ser.NoEncryption()))
    # old: a server without TLS 1.3, which offers this one TLS 1.2 suite
    if old and 'no-ems' in extra_args:
        # OpenSSL's test server cannot leave out the extended master secret; Python's can (option 1, SSL_OP_NO_EXTENDED_MASTER_SECRET)
        full = os.path.join(tmp, name + '.full'); open(full, 'wb').write(open(cp, 'rb').read() + open(ip, 'rb').read())
        code = ('import ssl, socket\nc = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER); c.maximum_version = ssl.TLSVersion.TLSv1_2; c.options |= 1\n'
                'c.set_ciphers(%r); c.load_cert_chain(%r, %r)\ns = socket.create_server(("127.0.0.1", %d))\n'
                'while True:\n    try:\n        k = c.wrap_socket(s.accept()[0], server_side=True); k.recv(4096)\n'
                '        k.sendall(b"HTTP/1.0 200 ok\\r\\nContent-Type: text/html\\r\\n\\r\\n<p>old</p>"); k.close()\n    except Exception: pass\n') % (old, full, kp, port)
        srv = subprocess.Popen([sys.executable, '-c', code], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    else: srv = subprocess.Popen(['openssl', 's_server', '-accept', str(port), '-cert', cp, '-key', kp] +
                           (['-tls1_2', '-cipher', old] if old else ['-tls1_3', '-ciphersuites', suite]) + ['-www', '-quiet'] +
                           (['-cert_chain', ip] if len(chain) > 1 else []) + list(extra_args),
                           stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    time.sleep(0.7)
    try:
        p = qemu('%s ca2=%s' % (append, pin.hex()))
        try: out, _ = p.communicate(timeout=240)
        except subprocess.TimeoutExpired:
            p.kill(); out, _ = p.communicate(); out += '\n<<timeout>>'
        return kats(out), out
    finally:
        srv.kill(); srv.wait()

def sessions():
    P256 = lambda: ec.generate_private_key(ec.SECP256R1())
    P384 = lambda: ec.generate_private_key(ec.SECP384R1())
    R = lambda bits=2048: rsa.generate_private_key(65537, bits)
    with tempfile.TemporaryDirectory() as tmp:
        port = [4433]
        def go(title, chain, key, pin, ok, **kw):
            k, out = session(tmp, 's%d' % port[0], chain, key, pin, port[0], **kw)
            if ok is None:
                check('https: ' + title, k.get('tls') == '0' and k.get('tfc') in ('02', '08', '07'), out[-500:])
            elif ok:
                check('https: ' + title, k.get('tls') == '1' and k.get('thd') == b'HTTP/1.0 200'.hex(), out[-500:])
            else:
                check('https refused: ' + title, k.get('tls') == '0' and k.get('tfc') == '04', out[-500:])
        root = CA('root rsa 4096', R(4096)); mid = CA('mid rsa 2048', R(), issuer=root)
        k = R(); go('RSA leaf (PSS in the handshake), RSA intermediate, RSA-4096 root', [leaf(mid, k), mid, root], k, root.pin, True)
        k = R(3072); go('RSA-3072 leaf', [leaf(mid, k), mid, root], k, root.pin, True)
        k = R(); go('a server that offers only TLS_AES_128_GCM_SHA256', [leaf(mid, k), mid, root], k, root.pin, True, suite='TLS_AES_128_GCM_SHA256')
        k = P256(); go('a server that offers only AES-256 is not reachable yet (refused before any certificate)', [leaf(mid, k), mid, root], k, root.pin, None, suite='TLS_AES_256_GCM_SHA384')
        k = P256(); go('P-256 leaf under the RSA chain', [leaf(mid, k), mid, root], k, root.pin, True)
        er = CA('root p384', P384()); em = CA('mid p384', P384(), issuer=er, sign_hash=hashes.SHA384())
        k = P384(); go('P-384 leaf, intermediate and root (sent in another order)', [leaf(em, k, sign_hash=hashes.SHA384()), er, em], k, er.pin, True)
        k = P256(); go('P-256 leaf under P-384, the root sent as well', [leaf(em, k, sign_hash=hashes.SHA384()), em, er], k, er.pin, True)
        k = P256(); go('a root NeOS was not told to trust', [leaf(em, k), em, er], k, root.pin, False)
        k = R(); go('expired certificate', [leaf(mid, k, days=(-30, -1)), mid, root], k, root.pin, False)
        k = R(); go('certificate for another host', [leaf(mid, k, names=('example.com',)), mid, root], k, root.pin, False)
        k = P256(); go('self-signed certificate', [leaf(None, k)], k, root.pin, False)
        # TLS 1.2, for servers that have no 1.3: the same two ciphers and a fresh X25519 exchange, nothing older
        def go12(title, chain, key, pin, ok, old, extra=()):
            port[0] += 1
            kk, out = session(tmp, 't%d' % port[0], chain, key, pin, port[0], append='tlstest web=10.0.2.2 wp=%d' % port[0], old=old, extra_args=extra)
            w = kk.get('web', '').split()
            if ok is True: check('TLS 1.2: ' + title, len(w) == 4 and w[:3] == ['200', '5', '0'] and kk.get('wl1', '').startswith('HTTP/1.0 200'), out[-500:])
            else: check('TLS 1.2 refused: ' + title, len(w) >= 3 and w[0] == '0' and w[2] in ok, out[-500:])
        k = R(); c = [leaf(mid, k, names=('10.0.2.2',)), mid, root]
        go12('RSA certificate, ChaCha20-Poly1305', c, k, root.pin, True, 'ECDHE-RSA-CHACHA20-POLY1305')
        go12('RSA certificate, AES-128-GCM', c, k, root.pin, True, 'ECDHE-RSA-AES128-GCM-SHA256')
        go12('RSA certificate that signs the older way (PKCS #1)', c, k, root.pin, True, 'ECDHE-RSA-AES128-GCM-SHA256', ('-sigalgs', 'rsa_pkcs1_sha256'))
        go12('a server without the extended master secret', c, k, root.pin, True, 'ECDHE-RSA-CHACHA20-POLY1305', ('no-ems',))
        go12('a server that asks for a certificate of ours gets none and goes on', c, k, root.pin, True, 'ECDHE-RSA-AES128-GCM-SHA256', ('-verify', '1'))
        go12('a root NeOS was not told to trust', c, k, er.pin, ('4',), 'ECDHE-RSA-CHACHA20-POLY1305')
        go12('a server with only AES-256', c, k, root.pin, ('2', '8', '7'), 'ECDHE-RSA-AES256-GCM-SHA384')
        go12('a server with only the old CBC ciphers', c, k, root.pin, ('2', '8', '7'), 'ECDHE-RSA-AES128-SHA256')
        go12('a server with only the RSA key exchange (no forward secrecy)', c, k, root.pin, ('2', '8', '7'), 'AES128-GCM-SHA256')
        go12('a server with only the curve P-256', c, k, root.pin, ('2', '8', '7'), 'ECDHE-RSA-AES128-GCM-SHA256', ('-curves', 'P-256'))
        k = P256(); c = [leaf(mid, k, names=('10.0.2.2',)), mid, root]
        go12('a server with an ECDSA certificate (not offered: it needs an exchange on the certificate\'s curve)', c, k, root.pin, ('2', '8', '7'), 'ECDHE-ECDSA-CHACHA20-POLY1305')
        k = R(); c = [leaf(mid, k, names=('10.0.2.2',), days=(-30, -1)), mid, root]
        go12('expired certificate', c, k, root.pin, ('4',), 'ECDHE-RSA-CHACHA20-POLY1305')
        port[0] = 4433
        # the whole fetch as the Terminal will use it: name to address, connection, TLS, GET, status
        k = P256(); ch = [leaf(mid, k, names=('10.0.2.2',)), mid, root]
        kk, out = session(tmp, 'web', ch, k, root.pin, 4433, append='tlstest web=10.0.2.2 wp=4433')
        w = kk.get('web', '').split()
        check('https_get: status 200, the page received (%s bytes)' % (w[3] if len(w) > 3 else '?'),
              len(w) == 4 and w[:3] == ['200', '5', '0'] and int(w[3]) > 500 and kk.get('wl1', '').startswith('HTTP/1.0 200'), out[-500:])
        kk, out = session(tmp, 'web2', ch, k, er.pin, 4433, append='tlstest web=10.0.2.2 wp=4433')
        check('https_get: an untrusted server is refused and says it was the certificate', kk.get('web', '').split()[:3] == ['0', '3', '4'], out[-500:])
        kk, out = session(tmp, 'web3', ch, k, root.pin, 4433, append='tlstest web=10.0.2.2 wp=4433 as=example.org')
        check('a server asked for a name its certificate does not hold is refused', kk.get('was') == '0 04', out[-500:])
        kk, out = session(tmp, 'web4', ch, k, root.pin, 4433, append='tlstest web=10.0.2.2 wp=4433 as=10.0.2.2')
        check('the same server asked for its own name is accepted', kk.get('was') == '1 00', out[-500:])

def main():
    if not os.path.exists(BIN): sys.exit('build first: tools/build.sh')
    cs, names, want = sig_cases()
    got, out = feed(cs)
    report('signatures', cs, names, want, got)
    cs, names, want = root_cases()
    got, out = feed(cs)
    k = kats(out)
    check('the kernel carries %s roots, as many as kernel/roots.pem holds' % k.get('roo'), k.get('roo') == str(len(cs)), out[-300:])
    report('roots: each root\'s own signature under the key NeOS carries for it', cs, names, want, got)
    print('     (%d of %d roots can be checked this way; the others signed themselves with SHA-1, which NeOS does not read, or use P-521)' % (sum(want), len(want)))
    cs, names, want = chain_cases()
    got, out = feed(cs)
    report('chains', cs, names, want, got)
    fuzz()
    pages()
    sessions()
    if fails:
        print('\n%d FAILED: %s' % (len(fails), ', '.join(fails))); sys.exit(1)
    print('\nall https tests passed')

if __name__ == '__main__':
    main()
