#!/usr/bin/env python3
"""kernel/roots.pem -> build/rootsgen.p: the root certificates NeOS trusts for websites, as kernel/x509.p reads them
(`roots_fill` writes them into ROOTS and returns their number). Of each root only what a check needs is kept: its name,
its public key and the day it ends.

kernel/roots.pem is Mozilla's list of roots trusted for websites, as the Python package certifi 2026.10.19 ships it
(https://github.com/certifi/python-certifi, taken from https://hg.mozilla.org/mozilla-central, file certdata.txt).
To renew it, replace the file with a newer cacert.pem and build again.

No Python package is needed: the little DER that is read here is read by hand."""
import base64, os, re, sys
root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))

def tlv(d, o):
    """(tag, content start, end) of the element at o"""
    tag = d[o]; l = d[o + 1]; o += 2
    if l & 0x80:
        k = l & 0x7f; l = int.from_bytes(d[o:o + k], 'big'); o += k
    return tag, o, o + l

def fields(der):
    """subject, SubjectPublicKeyInfo and not-after (YYYYMMDDHHMMSS) of a certificate"""
    _, c, _ = tlv(der, 0)
    _, t, _ = tlv(der, c)                # tbsCertificate
    o = t
    tag, _, e = tlv(der, o)
    if tag == 0xa0: o = e                # version
    for _ in range(3):                   # serial, signature algorithm, issuer
        _, _, o = tlv(der, o)
    _, v, vend = tlv(der, o)             # validity
    _, _, v2 = tlv(der, v)
    tag, a, b = tlv(der, v2)
    s = der[a:b].decode()
    until = int(('20' if int(s[:2]) < 50 else '19') + s[:12]) if tag == 0x17 else int(s[:14])
    _, _, send = tlv(der, vend)          # subject
    _, _, kend = tlv(der, send)          # SubjectPublicKeyInfo
    return der[vend:send], der[send:kend], until

def main():
    pem = open(os.path.join(root, 'kernel', 'roots.pem')).read()
    # a test's own authority, for a build that only a test starts (tests/test_browser.py); never set for an image that is given out
    if os.environ.get('NEOS_TEST_ROOT'): pem += open(os.environ['NEOS_TEST_ROOT']).read()
    blob = b''; n = 0
    for m in re.finditer(r'-----BEGIN CERTIFICATE-----(.*?)-----END CERTIFICATE-----', pem, re.S):
        subj, spki, until = fields(base64.b64decode(m.group(1)))
        body = subj + spki
        body += b'\0' * (-len(body) % 8)
        el = 16 + len(body)
        assert el < 65536
        blob += (el | len(subj) << 16 | len(spki) << 32).to_bytes(8, 'little') + until.to_bytes(8, 'little') + body
        n += 1
    blob += b'\0' * 8
    # room for roots added while NeOS runs (x509_add_root)
    o = ['const ROOTS_SIZE %d' % (len(blob) + 8192), 'const ROOTS_OWN %d' % (len(blob) - 8), 'static ROOTS %d' % (len(blob) + 8192), 'fn roots_fill -> i64', '  w = static ROOTS']
    for j in range(0, len(blob), 8):
        v = int.from_bytes(blob[j:j + 8], 'little')
        if v: o.append('  st64 w %d 0x%x' % (j // 8, v))
    o += ['  ret %d' % n, 'endfn']
    print('\n'.join(o))
    print('%d roots, %d bytes' % (n, len(blob)), file=sys.stderr)

main()
