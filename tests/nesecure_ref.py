"""Independent Python reference of NeSecure's on-disk format, used by the tests to check the P-Type implementation."""
import hashlib, struct
NSEC = 4096
VOL_LBA = 16528  # volume sector s (1-based) lives at LBA VOL_LBA + s - 1
ROUNDS = 20000
MAGIC = b'NESECV01'

def kdf(pw, salt, rounds=ROUNDS):
    h = hashlib.sha256(salt + pw + b'\x01').digest()
    for _ in range(rounds):
        h = hashlib.sha256(h + salt).digest()
    return hashlib.sha256(h + b'KEK').digest(), hashlib.sha256(h + b'VFY').digest()

def _rotl(x, n): return ((x << n) | (x >> (32 - n))) & 0xffffffff

def chacha_block(key, n0, n1, ctr):
    s = [0x61707865, 0x3320646e, 0x79622d32, 0x6b206574] + list(struct.unpack('<8I', key)) + [ctr, 0, n0, n1]
    w = s[:]
    def qr(a, b, c, d):
        w[a] = (w[a] + w[b]) & 0xffffffff; w[d] = _rotl(w[d] ^ w[a], 16)
        w[c] = (w[c] + w[d]) & 0xffffffff; w[b] = _rotl(w[b] ^ w[c], 12)
        w[a] = (w[a] + w[b]) & 0xffffffff; w[d] = _rotl(w[d] ^ w[a], 8)
        w[c] = (w[c] + w[d]) & 0xffffffff; w[b] = _rotl(w[b] ^ w[c], 7)
    for _ in range(10):
        qr(0,4,8,12); qr(1,5,9,13); qr(2,6,10,14); qr(3,7,11,15)
        qr(0,5,10,15); qr(1,6,11,12); qr(2,7,8,13); qr(3,4,9,14)
    return struct.pack('<16I', *[(w[i] + s[i]) & 0xffffffff for i in range(16)])

def crypt_sector(key, sec, data):
    ks = b''.join(chacha_block(key, sec, 0, b) for b in range(8))
    return bytes(a ^ b for a, b in zip(data, ks))

def parse_header(sec0):
    w = struct.unpack('<14Q', sec0[:112])
    return dict(magic=sec0[:8], rounds=w[1], nsec=w[2], done=w[3], salt=sec0[32:48], vfy=sec0[48:80], wrapped=sec0[80:112])

def unlock(sec0, pw):
    h = parse_header(sec0)
    kek, vfy = kdf(pw, h['salt'], h['rounds'])
    if vfy != h['vfy']: return None
    return bytes(a ^ b for a, b in zip(h['wrapped'], kek))

def volume_plain(sec):
    """What tools/mkdisk.py writes into data sector `sec` (1-based)."""
    head = b'NEOS-VOL sector %05d  ' % sec
    return (head + bytes((sec * 31 + i) & 0xff for i in range(512)))[:512]
