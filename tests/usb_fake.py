"""USB devices that exist only in this file, for QEMU's `usb-redir` device.

QEMU has no game controller of its own. Its usb-redir device speaks a small protocol over a socket to "the machine the USB
device is plugged into"; this file is that machine, and the device is a description in Python: descriptors, what it answers,
and the reports the test tells it to send. NeOS sees a USB device like any other, through xHCI.

    pad = FakeUsb(ds4())                       # listens on a socket of its own
    qemu ... *pad.qemu_args('p0')              # -chardev socket,... -device usb-redir,...
    pad.wait_ready(); pad.send(ds4_report(...))

The protocol is usbredir 0.7 with 64-bit ids (QEMU's xHCI asks for them) (include/usbredirproto.h of the usbredir project). Only what a low or full
speed device with control and interrupt endpoints needs is here."""
import os, socket, struct, tempfile, threading, time

HELLO, CONNECT, DISCONNECT, RESET, IF_INFO, EP_INFO, SET_CONF, GET_CONF, CONF_STATUS = range(9)
SET_ALT, GET_ALT, ALT_STATUS = 9, 10, 11
START_INT, STOP_INT, INT_STATUS = 15, 16, 17
CONTROL, BULK, ISO, INTERRUPT = 100, 101, 102, 103
CAP_CONNECT_VERSION, CAP_EP_MAX_PACKET, CAP_64BIT_IDS, CAP_32BIT_BULK = 1, 4, 5, 6
OK, STALL = 0, 4


def ep_index(addr):
    return (addr & 15) | ((addr & 0x80) >> 3)


class Device:
    """What a device is: its descriptors and how it answers. Subclasses set the fields and may override the hooks."""
    vendor, product, version = 0, 0, 0x0100
    dev_class = (0, 0, 0)
    speed = 1                                  # full speed
    interfaces = []                            # (number, class, subclass, protocol, [(endpoint address, max packet, interval)], extra bytes)
    hid_reports = {}                           # interface number -> report descriptor
    strings = ['', 'NeOS tests', 'Made-up controller']

    def device_descriptor(self):
        c = self.dev_class
        return struct.pack('<BBHBBBBHHHBBBB', 18, 1, 0x0200, c[0], c[1], c[2], 64, self.vendor, self.product, self.version, 1, 2, 0, 1)

    def config_descriptor(self):
        body = b''
        for num, cl, sub, pr, eps, extra in self.interfaces:
            body += struct.pack('<BBBBBBBBB', 9, 4, num, 0, len(eps), cl, sub, pr, 0)
            if num in self.hid_reports:
                body += struct.pack('<BBHBBBH', 9, 0x21, 0x0111, 0, 1, 0x22, len(self.hid_reports[num]))
            body += extra
            for addr, mps, iv in eps:
                body += struct.pack('<BBBBHB', 7, 5, addr, 3, mps, iv)
        return struct.pack('<BBHBBBBB', 9, 2, 9 + len(body), len(self.interfaces), 1, 0, 0x80, 250) + body

    def control(self, reqtype, request, value, index, length, data):
        """Returns (status, bytes) for a control transfer."""
        if reqtype == 0x80 and request == 6:
            kind, idx = value >> 8, value & 255
            if kind == 1: return OK, self.device_descriptor()[:length]
            if kind == 2: return OK, self.config_descriptor()[:length]
            if kind == 3:
                if idx == 0: return OK, bytes([4, 3, 9, 4])[:length]
                if idx < len(self.strings):
                    s = self.strings[idx].encode('utf-16-le')
                    return OK, (bytes([2 + len(s), 3]) + s)[:length]
            return STALL, b''
        if reqtype == 0x81 and request == 6 and value >> 8 == 0x22 and index in self.hid_reports:
            return OK, self.hid_reports[index][:length]
        if reqtype == 0x21 and request in (0x0a, 0x0b, 0x09):      # SET_IDLE, SET_PROTOCOL, SET_REPORT
            return OK, b''
        if reqtype & 0x80 and request == 0:                         # GET_STATUS
            return OK, bytes(2)[:length]
        return STALL, b''

    def out(self, fake, addr, data):
        """Bytes arrived on an interrupt endpoint that leads to the device."""


class FakeUsb:
    def __init__(self, device, path=None):
        self.dev = device
        self.path = path or os.path.join(tempfile.gettempdir(), 'neos-fakeusb-%d-%d.sock' % (os.getpid(), id(self) & 0xffff))
        if os.path.exists(self.path): os.remove(self.path)
        self.srv = socket.socket(socket.AF_UNIX)
        self.srv.bind(self.path); self.srv.listen(1)
        self.sock = None
        self.lock = threading.Lock()
        self.listening = set()                 # endpoints QEMU asked reports from
        self.received = []                     # (endpoint address, bytes) the system sent to the device
        self.controls = []                     # (request type, request, value, index) of every control transfer
        self.configured = False
        self.next_id = 1
        self.closed = False
        threading.Thread(target=self._run, daemon=True).start()

    def qemu_args(self, name, bus=None):
        d = 'usb-redir,chardev=%s,id=%s' % (name, name + 'd')
        if bus: d += ',' + bus
        return ['-chardev', 'socket,id=%s,path=%s' % (name, self.path), '-device', d]

    # ---- what the test calls
    def wait_ready(self, limit=60):
        """Until the system listens on the device's first inward endpoint."""
        t = time.time()
        while time.time() - t < limit:
            if self.listening: return True
            time.sleep(0.02)
        return False

    def send(self, data, addr=None):
        """A report from the device."""
        if addr is None:
            addr = next(a for i in self.dev.interfaces for a, _, _ in i[4] if a & 0x80)
        if addr not in self.listening: return False
        with self.lock:
            i = self.next_id; self.next_id += 1
            self._put(INTERRUPT, i, struct.pack('<BBH', addr, OK, len(data)) + data)
        return True

    def unplug(self):
        with self.lock:
            self._put(DISCONNECT, 0, b'')
        self.listening.clear()

    def plug(self):
        with self.lock:
            self._announce()

    def close(self):
        self.closed = True
        for s in (self.sock, self.srv):
            try:
                if s: s.close()
            except OSError: pass
        if os.path.exists(self.path): os.remove(self.path)

    # ---- the protocol
    def _put(self, kind, ident, body):
        # the two hellos have short ids: neither side knows yet what the other can do
        try: self.sock.sendall(struct.pack('<III' if kind == HELLO else '<IIQ', kind, len(body), ident) + body)
        except OSError: pass

    def _get(self, n):
        b = b''
        while len(b) < n:
            c = self.sock.recv(n - len(b))
            if not c: raise EOFError
            b += c
        return b

    def _announce(self):
        d = self.dev
        types = [255] * 32; ivs = [0] * 32; ifs = [0] * 32; mps = [0] * 32
        types[0] = types[16] = 0; mps[0] = mps[16] = 64
        for num, cl, sub, pr, eps, extra in d.interfaces:
            for addr, mp, iv in eps:
                k = ep_index(addr); types[k] = 3; ivs[k] = iv; ifs[k] = num; mps[k] = mp
        self._put(EP_INFO, 0, bytes(types) + bytes(ivs) + bytes(ifs) + struct.pack('<32H', *mps))
        n = len(d.interfaces)
        col = lambda k: bytes([i[k] for i in d.interfaces] + [0] * (32 - n))
        self._put(IF_INFO, 0, struct.pack('<I', n) + col(0) + col(1) + col(2) + col(3))
        c = d.dev_class
        self._put(CONNECT, 0, struct.pack('<BBBBHHH', d.speed, c[0], c[1], c[2], d.vendor, d.product, d.version))

    def _run(self):
        try:
            self.sock, _ = self.srv.accept()
            caps = 1 << CAP_CONNECT_VERSION | 1 << CAP_EP_MAX_PACKET | 1 << CAP_64BIT_IDS | 1 << CAP_32BIT_BULK
            with self.lock:
                self._put(HELLO, 0, b'neos-usb-fake 0.1'.ljust(64, b'\0') + struct.pack('<I', caps))
            greeted = False
            while not self.closed:
                kind, length, ident = struct.unpack('<IIQ', self._get(16)) if greeted else struct.unpack('<III', self._get(12))
                greeted = True
                body = self._get(length)
                with self.lock:
                    self._handle(kind, ident, body)
        except (EOFError, OSError):
            pass

    def _handle(self, kind, ident, body):
        d = self.dev
        if kind == HELLO:
            self._announce()
        elif kind == RESET:
            self.listening.clear()
        elif kind == SET_CONF:
            self.configured = True
            self._put(CONF_STATUS, ident, bytes([OK, body[0]]))
        elif kind == GET_CONF:
            self._put(CONF_STATUS, ident, bytes([OK, 1 if self.configured else 0]))
        elif kind == SET_ALT:
            self._put(ALT_STATUS, ident, bytes([OK, body[0], body[1]]))
        elif kind == GET_ALT:
            self._put(ALT_STATUS, ident, bytes([OK, body[0], 0]))
        elif kind == START_INT:
            self._put(INT_STATUS, ident, bytes([OK, body[0]]))
            self.listening.add(body[0])
        elif kind == STOP_INT:
            self.listening.discard(body[0])
            self._put(INT_STATUS, ident, bytes([OK, body[0]]))
        elif kind == CONTROL:
            ep, request, reqtype, status, value, index, length = struct.unpack('<BBBBHHH', body[:10])
            self.controls.append((reqtype, request, value, index))
            st, data = d.control(reqtype, request, value, index, length, body[10:])
            if not reqtype & 0x80: data = b''
            n = len(data) if reqtype & 0x80 else length
            self._put(CONTROL, ident, struct.pack('<BBBBHHH', ep, request, reqtype, st, value, index, n) + data)
        elif kind == INTERRUPT:
            ep, status, length = struct.unpack('<BBH', body[:4])
            data = body[4:4 + length]
            self.received.append((ep, data))
            self._put(INTERRUPT, ident, struct.pack('<BBH', ep, OK, length))
            threading.Thread(target=d.out, args=(self, ep, data), daemon=True).start()


# ---------------------------------------------------------------- the controllers

def hx(s):
    return bytes.fromhex(''.join(s.split()))

def bits(names, order):
    """A number with the bits of `order` set whose names are in `names`."""
    return sum(1 << i for i, n in enumerate(order) if n and n in names)

HAT = {(): 8, ('up',): 0, ('right', 'up'): 1, ('right',): 2, ('down', 'right'): 3, ('down',): 4, ('down', 'left'): 5,
       ('left',): 6, ('left', 'up'): 7}
def hat(names):
    return HAT[tuple(sorted(n for n in ('up', 'down', 'left', 'right') if n in names))]


class Ds4(Device):
    """A PlayStation DualShock 4 on its cable: a HID game pad with report id 1."""
    vendor, product = 0x054c, 0x09cc
    REPORT = hx("""05 01 09 05 a1 01 85 01
        09 30 09 31 09 32 09 35 15 00 26 ff 00 75 08 95 04 81 02
        09 39 15 00 25 07 35 00 46 3b 01 65 14 75 04 95 01 81 42 65 00
        05 09 19 01 29 0e 15 00 25 01 75 01 95 0e 81 02
        06 00 ff 09 20 75 06 95 01 15 00 25 7f 81 02
        05 01 09 33 09 34 15 00 26 ff 00 75 08 95 02 81 02
        06 00 ff 09 21 95 36 81 02
        85 05 09 22 95 1f b1 02 c0""")
    interfaces = [(0, 3, 0, 0, [(0x84, 64, 5), (0x03, 64, 5)], b'')]
    hid_reports = {0: REPORT}
    ORDER = ['square', 'cross', 'circle', 'triangle', 'l1', 'r1', 'l2', 'r2', 'share', 'options', 'l3', 'r3', 'ps', 'touchpad']

    @classmethod
    def report(cls, names=(), lx=128, ly=128, rx=128, ry=128, l2=0, r2=0):
        b = bits(names, cls.ORDER)
        r = bytes([1, lx, ly, rx, ry, hat(names) | (b & 15) << 4, (b >> 4) & 255, (b >> 12) & 3, l2, r2])
        return r.ljust(64, b'\0')


class DualSense(Device):
    """A PlayStation 5 DualSense on its cable: the triggers come right after the sticks, and there is one button more."""
    vendor, product = 0x054c, 0x0ce6
    REPORT = hx("""05 01 09 05 a1 01 85 01
        09 30 09 31 09 32 09 35 09 33 09 34 15 00 26 ff 00 75 08 95 06 81 02
        06 00 ff 09 20 95 01 81 02
        05 01 09 39 15 00 25 07 35 00 46 3b 01 65 14 75 04 95 01 81 42 65 00
        05 09 19 01 29 0f 15 00 25 01 75 01 95 0f 81 02
        06 00 ff 09 21 95 0d 81 02
        06 00 ff 09 22 15 00 26 ff 00 75 08 95 34 81 02 c0""")
    interfaces = [(0, 3, 0, 0, [(0x84, 64, 6), (0x03, 64, 6)], b'')]
    hid_reports = {0: REPORT}
    ORDER = Ds4.ORDER + ['mute']

    @classmethod
    def report(cls, names=(), lx=128, ly=128, rx=128, ry=128, l2=0, r2=0, seq=0):
        b = bits(names, cls.ORDER)
        r = bytes([1, lx, ly, rx, ry, l2, r2, seq, hat(names) | (b & 15) << 4, (b >> 4) & 255, (b >> 12) & 7])
        return r.ljust(64, b'\0')


class PlainPad(Device):
    """An ordinary pad as shops sell them (the layout of a Logitech F310 switched to D): a HID joystick, no report id, four
    axes, a direction switch and twelve buttons. Its triggers are buttons."""
    vendor, product = 0x046d, 0xc216
    REPORT = hx("""05 01 09 04 a1 01 a1 02
        75 08 95 04 15 00 26 ff 00 35 00 46 ff 00 09 30 09 31 09 32 09 35 81 02
        75 04 95 01 25 07 46 3b 01 65 14 09 39 81 42 65 00
        75 01 95 0c 25 01 45 01 05 09 19 01 29 0c 81 02
        06 00 ff 75 01 95 08 25 01 45 01 09 01 81 02
        c0 c0""")
    interfaces = [(0, 3, 0, 0, [(0x81, 8, 10)], b'')]
    hid_reports = {0: REPORT}
    ORDER = ['x', 'a', 'b', 'y', 'lb', 'rb', 'lt', 'rt', 'back', 'start', 'l3', 'r3']

    @classmethod
    def report(cls, names=(), lx=128, ly=128, rx=128, ry=128):
        b = bits(names, cls.ORDER)
        return bytes([lx, ly, rx, ry, hat(names) | (b & 15) << 4, (b >> 4) & 255, 0])


class Xbox360(Device):
    """An Xbox 360 controller on its cable. Not a HID device: interface class 255, subclass 93, protocol 1. A second
    interface (the headset's) is there to be passed over."""
    vendor, product = 0x045e, 0x028e
    dev_class = (255, 255, 255)
    interfaces = [(0, 255, 93, 1, [(0x81, 32, 4), (0x01, 32, 8)], hx('11 21 00 01 01 25 81 14 00 00 00 00 13 08 00 00 00')),
                  (1, 255, 93, 3, [(0x82, 32, 2)], b'')]
    B2 = ['up', 'down', 'left', 'right', 'start', 'back', 'l3', 'r3']
    B3 = ['lb', 'rb', 'guide', None, 'a', 'b', 'x', 'y']

    @classmethod
    def report(cls, names=(), lx=0, ly=0, rx=0, ry=0, lt=0, rt=0):
        return struct.pack('<BBBBBBhhhh', 0, 0x14, bits(names, cls.B2), bits(names, cls.B3), lt, rt, lx, ly, rx, ry) + bytes(6)


class XboxOne(Device):
    """An Xbox One or Xbox Series controller on its cable: class 255, subclass 71, protocol 208. It says nothing until it is
    told to switch on (05 20 ...), and it repeats the Xbox button's message until that is answered (01 20 ...)."""
    vendor, product = 0x045e, 0x0b12
    dev_class = (255, 71, 208)
    interfaces = [(0, 255, 71, 208, [(0x02, 64, 4), (0x82, 64, 4)], b''),
                  (1, 255, 71, 208, [], b'')]
    B4 = ['sync', None, 'menu', 'view', 'a', 'b', 'x', 'y']
    B5 = ['up', 'down', 'left', 'right', 'lb', 'rb', 'l3', 'r3']

    def __init__(self):
        self.on = False
        self.guide_acked = threading.Event()

    def out(self, fake, addr, data):
        if data[:2] == bytes([5, 0x20]) and data[4:5] == b'\0':
            self.on = True
        if data[:2] == bytes([1, 0x20]) and len(data) >= 6 and data[5] == 7:
            self.guide_acked.set()

    @classmethod
    def report(cls, names=(), lx=0, ly=0, rx=0, ry=0, lt=0, rt=0, seq=1):
        return struct.pack('<BBBBBBHHhhhh', 0x20, 0, seq, 14, bits(names, cls.B4), bits(names, cls.B5), lt, rt, lx, ly, rx, ry)

    def guide(self, fake, down, seq=9, tries=20):
        """Press or let go of the Xbox button, saying so until the system answers. Returns how often it had to be said."""
        self.guide_acked.clear()
        for n in range(1, tries + 1):
            fake.send(bytes([7, 0x30, seq, 2, 1 if down else 0, 0x5b]))
            if self.guide_acked.wait(0.15): return n
        return 0
