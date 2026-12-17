#!/usr/bin/env python3
"""A simulated WPA2-Personal access point for the NeOS virtual radio (tests/test_wifi.py).

QEMU runs with  -netdev socket,listen=...  and this process connects to it. Each frame on the socket is a 4-byte
big-endian length followed by an Ethernet frame. 802.11 frames travel inside Ethernet frames of type 0x88b5.
Everything the station sends (probe, authentication, association, EAPOL 4-way handshake, CCMP data) is answered
here, plus a tiny ARP / DHCP / ICMP echo responder at 10.9.0.1.
"""
import hashlib, hmac, os, socket, struct, sys, time
from cryptography.hazmat.primitives.ciphers.aead import AESCCM
from cryptography.hazmat.primitives.keywrap import aes_key_wrap

BSSID = bytes.fromhex('021122334455')
SSID = b'NeOS-Lab'
PASS = b'neos-wpa2-ok'
AP_IP = bytes([10, 9, 0, 1])
CLIENT_IP = bytes([10, 9, 0, 20])
RSN = bytes.fromhex('30140100000fac040100000fac040100000fac020000')  # WPA2, CCMP, PSK (22 bytes)


def prf384(key, label, data):
    out = b''
    i = 0
    while len(out) < 48:
        out += hmac.new(key, label + b'\0' + data + bytes([i]), hashlib.sha1).digest()
        i += 1
    return out[:48]


def csum(b):
    if len(b) % 2: b += b'\0'
    s = sum(struct.unpack('>%dH' % (len(b) // 2), b))
    while s >> 16: s = (s & 0xffff) + (s >> 16)
    return (~s) & 0xffff


class AP:
    def __init__(self, port, log=None):
        self.log = log if log is not None else []
        self.s = None
        for _ in range(100):
            try:
                self.s = socket.create_connection(('127.0.0.1', port)); break
            except OSError: time.sleep(0.1)
        if not self.s: raise RuntimeError('cannot reach qemu')
        self.s.settimeout(0.2)
        self.pmk = hashlib.pbkdf2_hmac('sha1', PASS, SSID, 4096, 32)
        self.sta = None; self.state = 'idle'; self.pn = 0; self.seq = 0; self.rc = 0
        self.tk = None; self.rxpn = 0; self.last = None
        self.stats = dict(echo=0, dhcp=0, arp=0, badmic=0, injected=0)
        self.buf = b''

    def say(self, m): self.log.append(m)

    # ---- carrier ----
    def send_raw(self, dst, frame):
        e = dst + BSSID + b'\x88\xb5' + frame
        if len(e) < 60: e += bytes(60 - len(e))
        self.s.sendall(struct.pack('>I', len(e)) + e)

    def recv(self):
        try: d = self.s.recv(4096)
        except socket.timeout: return None
        if not d: raise EOFError
        self.buf += d
        if len(self.buf) >= 4:
            n = struct.unpack('>I', self.buf[:4])[0]
            if len(self.buf) >= 4 + n:
                f = self.buf[4:4 + n]; self.buf = self.buf[4 + n:]
                return f
        return None

    def hdr(self, fc, a1, a2, a3):
        self.seq += 1
        return struct.pack('<HH', fc, 0) + a1 + a2 + a3 + struct.pack('<H', (self.seq & 0xfff) << 4)

    # ---- management ----
    def probe_resp(self, sta):
        body = bytes(8) + struct.pack('<HH', 100, 0x0411) + b'\0' + bytes([len(SSID)]) + SSID + b'\x01\x04\x82\x84\x8b\x96' + RSN
        self.send_raw(sta, self.hdr(0x0050, sta, BSSID, BSSID) + body)

    def handle_mgmt(self, sub, src, body):
        if sub == 4:
            ies = body
            if len(ies) >= 2 and ies[0] == 0 and ies[1] in (0, len(SSID)):
                if ies[1] == 0 or ies[2:2 + ies[1]] == SSID:
                    self.probe_resp(src)
        elif sub == 11:
            if self.state in ('idle', 'assoc', 'done') or True:
                self.send_raw(src, self.hdr(0x00b0, src, BSSID, BSSID) + struct.pack('<HHH', 0, 2, 0))
                self.sta = src; self.state = 'auth'
        elif sub == 0 and self.state in ('auth', 'assoc', 'done'):
            self.send_raw(src, self.hdr(0x0010, src, BSSID, BSSID) + struct.pack('<HHH', 0x0411, 0, 0xc001) + b'\x01\x04\x82\x84\x8b\x96')
            self.sta = src; self.state = 'assoc'; self.anonce = os.urandom(32); self.rc = 1; self.tk = None
            self.eapol(0x008a, self.anonce, b'')

    # ---- EAPOL ----
    def eapol(self, ki, nonce, kd, mic_key=None):
        e = bytes([2, 3]) + struct.pack('>H', 95 + len(kd)) + bytes([2]) + struct.pack('>HH', ki, 16) + struct.pack('>Q', self.rc)
        e += nonce + bytes(16) + bytes(8) + bytes(8) + bytes(16) + struct.pack('>H', len(kd)) + kd
        if mic_key:
            m = hmac.new(mic_key, e, hashlib.sha1).digest()[:16]
            e = e[:81] + m + e[97:]
        f = self.hdr(0x0208, self.sta, BSSID, BSSID) + b'\xaa\xaa\x03\0\0\0\x88\x8e' + e
        self.send_raw(self.sta, f)

    def handle_eapol(self, e):
        ki = struct.unpack('>H', e[5:7])[0]
        if ki == 0x010a and self.state == 'assoc':
            snonce = e[17:49]
            a, b = sorted([BSSID, self.sta]); n1, n2 = sorted([self.anonce, snonce])
            ptk = prf384(self.pmk, b'Pairwise key expansion', a + b + n1 + n2)
            self.kck, self.kek, self.tk = ptk[:16], ptk[16:32], ptk[32:48]
            z = e[:81] + bytes(16) + e[97:]
            if hmac.new(self.kck, z, hashlib.sha1).digest()[:16] != e[81:97]:
                self.say('ap: message 2 MIC wrong (wrong passphrase)'); self.stats['badmic'] += 1; self.tk = None; return
            gtk = os.urandom(16)
            kd = RSN + b'\xdd\x16\x00\x0f\xac\x01\x01\x00' + gtk
            kd += b'\xdd\x00'  # pad to a multiple of 8
            self.rc += 1
            self.eapol(0x13ca, self.anonce, aes_key_wrap(self.kek, kd), self.kck)
            self.state = 'msg3'
        elif ki == 0x030a and self.state == 'msg3':
            z = e[:81] + bytes(16) + e[97:]
            if hmac.new(self.kck, z, hashlib.sha1).digest()[:16] != e[81:97]:
                self.say('ap: message 4 MIC wrong'); return
            self.state = 'done'; self.pn = 0; self.rxpn = 0
            self.say('ap: handshake complete')

    # ---- CCMP ----
    def aad(self, fc, a1, a2, a3, sc):
        return struct.pack('<H', fc & 0xc7ff) + a1 + a2 + a3 + struct.pack('<H', sc & 0xf)

    def send_data(self, dst_mac, src_mac, ethertype, payload, flip_tag=False, pn=None, resend=False):
        fc = 0x4208
        if pn is None:
            self.pn += 1; pn = self.pn
        h = self.hdr(fc, self.sta, BSSID, src_mac)
        sc = struct.unpack('<H', h[22:24])[0]
        pnb = pn.to_bytes(6, 'big')
        nonce = b'\0' + BSSID + pnb
        pt = b'\xaa\xaa\x03\0\0\0' + struct.pack('>H', ethertype) + payload
        ct = AESCCM(self.tk, tag_length=8).encrypt(nonce, pt, self.aad(fc, self.sta, BSSID, src_mac, sc))
        if flip_tag: ct = ct[:-1] + bytes([ct[-1] ^ 1])
        ccmp = bytes([pnb[5], pnb[4], 0, 0x20, pnb[3], pnb[2], pnb[1], pnb[0]])
        f = h + ccmp + ct
        self.send_raw(self.sta, f)
        return f

    def handle_data(self, f):
        fc = struct.unpack('<H', f[:2])[0]
        a1, a2, a3 = f[4:10], f[10:16], f[16:22]
        sc = struct.unpack('<H', f[22:24])[0]
        body = f[24:]
        if not (fc & 0x4000):
            if body[6:8] == b'\x88\x8e': self.handle_eapol(body[8:])
            return
        if self.state != 'done' or not self.tk: return
        ccmp, ct = body[:8], body[8:]
        pn = int.from_bytes(bytes([ccmp[7], ccmp[6], ccmp[5], ccmp[4], ccmp[1], ccmp[0]]), 'big')
        nonce = b'\0' + a2 + pn.to_bytes(6, 'big')
        try: pt = AESCCM(self.tk, tag_length=8).decrypt(nonce, ct, self.aad(fc, a1, a2, a3, sc))
        except Exception: self.say('ap: bad ccmp from station'); return
        if pn <= self.rxpn: self.say('ap: replay from station'); return
        self.rxpn = pn
        et = struct.unpack('>H', pt[6:8])[0]; pl = pt[8:]
        if et == 0x0806 and pl[6:8] == b'\0\x01' and pl[24:28] == AP_IP:
            self.stats['arp'] += 1
            r = struct.pack('>HHBBH', 1, 0x0800, 6, 4, 2) + BSSID + AP_IP + pl[8:14] + pl[14:18]
            self.send_data(a2, BSSID, 0x0806, r)
        elif et == 0x0800:
            ihl = (pl[0] & 15) * 4; proto = pl[9]; src = pl[12:16]; dst = pl[16:20]; l4 = pl[ihl:]
            if proto == 1 and l4[0] == 8 and dst == AP_IP:
                self.stats['echo'] += 1
                rep = bytes([0, 0]) + b'\0\0' + l4[4:]
                rep = rep[:2] + struct.pack('>H', csum(bytes([0, 0, 0, 0]) + l4[4:])) + rep[4:]
                f1 = self.send_data(a2, BSSID, 0x0800, self.ip(proto, AP_IP, src, rep))
                # replay the same frame and a frame with a corrupted tag: the station must drop both
                self.send_raw(self.sta, f1); self.stats['injected'] += 1
                self.send_data(a2, BSSID, 0x0800, self.ip(proto, AP_IP, src, rep), flip_tag=True); self.stats['injected'] += 1
            elif proto == 17 and l4[2:4] == b'\0\x43':
                self.dhcp(l4[8:], a2)

    def ip(self, proto, src, dst, payload):
        h = bytes([0x45, 0]) + struct.pack('>HHHBB', 20 + len(payload), 0, 0, 64, proto) + b'\0\0' + src + dst
        h = h[:10] + struct.pack('>H', csum(h)) + h[12:]
        return h + payload

    def dhcp(self, d, sta):
        xid = d[4:8]; chaddr = d[28:34]
        opts = d[240:]; mt = None; i = 0
        while i < len(opts) and opts[i] != 255:
            if opts[i] == 0: i += 1; continue
            if opts[i] == 53: mt = opts[i + 2]
            i += 2 + opts[i + 1]
        if mt not in (1, 3): return
        self.stats['dhcp'] += 1
        rep = bytes([2, 1, 6, 0]) + xid + bytes(4) + bytes(4) + CLIENT_IP + AP_IP + bytes(4) + chaddr + bytes(10) + bytes(192) + b'\x63\x82\x53\x63'
        rep += bytes([53, 1, 2 if mt == 1 else 5, 54, 4]) + AP_IP + bytes([51, 4]) + struct.pack('>I', 3600)
        rep += bytes([1, 4, 255, 255, 255, 0, 3, 4]) + AP_IP + bytes([6, 4]) + AP_IP + bytes([255])
        udp = struct.pack('>HHHH', 67, 68, 8 + len(rep), 0) + rep
        self.send_data(sta, BSSID, 0x0800, self.ip(17, AP_IP, bytes([255] * 4), udp))

    def step(self):
        e = self.recv()
        if e is None or len(e) < 14 or e[12:14] != b'\x88\xb5': return
        f = e[14:]
        if len(f) < 24: return
        fc = struct.unpack('<H', f[:2])[0]
        ty = (fc >> 2) & 3; sub = (fc >> 4) & 15
        if f[10:16] == BSSID: return
        if ty == 0:
            if f[4:10] in (BSSID, b'\xff' * 6): self.handle_mgmt(sub, f[10:16], f[24:])
        elif ty == 2 and f[4:10] == BSSID:
            self.handle_data(f)


def serve(port, stop, log=None):
    ap = AP(port, log)
    try:
        while not stop():
            ap.step()
    except EOFError: pass
    return ap


if __name__ == '__main__':
    serve(int(sys.argv[1]), lambda: False)
