"""Independent Python reference of NeSecure's on-disk format, used by the tests to check the P-Type implementation."""
import hashlib, struct
NSEC = 4096
VOL_LBA = 16528  # volume sector s (1-based) lives at LBA VOL_LBA + s - 1
ROUNDS = 3 << 32 | 65536
MAGIC = b'NESECV01'

def kdf(pw, salt, rounds=ROUNDS):
    if rounds >> 32:
        # Argon2id, by the reference C library: passes in the high half, KiB of memory in the low half
        from argon2.low_level import hash_secret_raw, Type
        h = hash_secret_raw(bytes(pw), bytes(salt), time_cost=rounds >> 32, memory_cost=rounds & 0xffffffff, parallelism=1, hash_len=32, type=Type.ID)
    else:
        # drives sealed before Argon2id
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

# ---- format 2 (kernel/vol.p): what NeFS lives in. 33 blocks of 4096 bytes = one block of entries + 32 data blocks
def _core(s):
    w = s[:]
    def qr(a, b, c, d):
        w[a] = (w[a] + w[b]) & 0xffffffff; w[d] = _rotl(w[d] ^ w[a], 16)
        w[c] = (w[c] + w[d]) & 0xffffffff; w[b] = _rotl(w[b] ^ w[c], 12)
        w[a] = (w[a] + w[b]) & 0xffffffff; w[d] = _rotl(w[d] ^ w[a], 8)
        w[c] = (w[c] + w[d]) & 0xffffffff; w[b] = _rotl(w[b] ^ w[c], 7)
    for _ in range(10):
        qr(0,4,8,12); qr(1,5,9,13); qr(2,6,10,14); qr(3,7,11,15)
        qr(0,5,10,15); qr(1,6,11,12); qr(2,7,8,13); qr(3,4,9,14)
    return w
_SIGMA = [0x61707865, 0x3320646e, 0x79622d32, 0x6b206574]

def hchacha(key, inp16):
    w = _core(_SIGMA + list(struct.unpack('<8I', key)) + list(struct.unpack('<4I', inp16)))
    return struct.pack('<8I', *(w[:4] + w[12:]))

def _stream(key, nonce12, ctr):
    s = _SIGMA + list(struct.unpack('<8I', key)) + [ctr] + list(struct.unpack('<3I', nonce12))
    return struct.pack('<16I', *[(a + b) & 0xffffffff for a, b in zip(_core(s), s)])

def _poly1305(key, msg):
    r = int.from_bytes(key[:16], 'little') & 0x0ffffffc0ffffffc0ffffffc0fffffff; a = 0
    for i in range(0, len(msg), 16): a = (a + int.from_bytes(msg[i:i + 16] + b'\x01', 'little')) * r % ((1 << 130) - 5)
    return ((a + int.from_bytes(key[16:32], 'little')) & ((1 << 128) - 1)).to_bytes(16, 'little')

def v2_places(bno):
    """byte offsets on the drive of (entry of 128 bytes, data) for block bno"""
    base = VOL_LBA * 512 + (bno // 32) * 33 * 4096
    return base + (bno % 32) * 128, base + (1 + bno % 32) * 4096

def v2_slots(entry):
    """[(mount id, write number, generation, tag)] of an entry's two slots"""
    return [(entry[o:o + 16], *struct.unpack('<2Q', entry[o + 16:o + 32]), entry[o + 32:o + 48]) for o in (0, 64)]

def v2_open(master, bno, entry, ct):
    """the clear text of block bno, or None when neither slot opens it"""
    k2 = hashlib.sha256(master + b'NeOS volume v2').digest()
    for mid, seq, gen, tag in sorted(v2_slots(entry), key=lambda s: -(s[2] & (1 << 62) - 1)):
        sub = hchacha(k2, mid); nonce = b'\0\0\0\0' + struct.pack('<Q', seq); aad = struct.pack('<2Q', bno, gen)
        if _poly1305(_stream(sub, nonce, 0)[:32], aad + ct + struct.pack('<2Q', 16, 4096)) == tag:
            return bytes(a ^ b for a, b in zip(ct, b''.join(_stream(sub, nonce, 1 + i) for i in range(64))))
    return None

# ---- the recovery key: words 20-31 of the header (boot/crypto.p rk_*, boot/main.p nes_recovery)
RK_LETTERS = '0123456789ABCDEFGHJKMNPQRSTVWXYZ'

def rk_check(first25):
    """the five letters that check the 25 random ones"""
    x = struct.unpack('<Q', hashlib.sha256(b'NeOS-RK1' + first25.encode()).digest()[:8])[0]
    return ''.join(RK_LETTERS[x >> 5 * i & 31] for i in range(5))

def rk_unlock(sec0, key):
    """the master key, or None: the drive has no recovery key or this is not it. key: thirty letters, dashes do not count"""
    k = key.replace('-', '')
    if sec0[240:248] != b'NERECV01' or len(k) != 30 or rk_check(k[:25]) != k[25:]: return None
    kek, vfy = kdf(k.encode(), sec0[160:176], struct.unpack('<Q', sec0[248:256])[0])
    if vfy != sec0[176:208]: return None
    return bytes(a ^ b for a, b in zip(sec0[208:240], kek))
