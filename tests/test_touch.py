#!/usr/bin/env python3
"""Trackpads and touch screens on I2C (kernel/i2chid.p, kernel/touch.p), run as a Linux program against made-up controllers and
devices (tests/touch_host.p) that complain about anything the manuals forbid. No virtual machine: a few seconds.
What it cannot show is that a real laptop behaves as its manuals say."""
import os, struct, subprocess, sys
os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
fails = []
def check(ok, what):
    print(('PASS ' if ok else 'FAIL ') + what, flush=True)
    if not ok: fails.append(what)
subprocess.run(['tools/build_touchhost.sh'], check=True, stdout=subprocess.DEVNULL)

# ---- descriptions
def it(tag, v=None, n=None):
    if v is None: return bytes([tag])
    if n is None: n = 1 if -128 <= v < 128 else 2 if -32768 <= v < 32768 else 4
    return bytes([tag | {1: 1, 2: 2, 4: 3}[n]]) + (v & (1 << 8 * n) - 1).to_bytes(n, 'little')
MOUSE = b''.join([it(5 & 0xfc, 1), it(8, 2), it(0xa0, 1), it(0x84, 2), it(8, 1), it(0xa0, 0), it(4, 9), it(0x18, 1), it(0x28, 2), it(0x14, 0), it(0x24, 1),
    it(0x74, 1), it(0x94, 2), it(0x80, 2), it(0x94, 6), it(0x80, 3), it(4, 1), it(8, 0x30), it(8, 0x31), it(0x14, -127), it(0x24, 127), it(0x74, 8), it(0x94, 2), it(0x80, 6),
    it(0xc0), it(0xc0)])
def finger(xm, ym, xmm, ymm, conf):
    """a byte of bits (confidence, tip), the finger's number in 4 bits, x and y in 16 bits; lengths in 0.01 cm"""
    o = [it(4, 13), it(8, 0x22), it(0xa0, 2), it(0x14, 0), it(0x24, 1), it(0x74, 1)]
    o += [it(8, 0x47), it(8, 0x42), it(0x94, 2), it(0x80, 2)] if conf else [it(8, 0x42), it(0x94, 1), it(0x80, 2), it(0x94, 1), it(0x80, 3)]
    o += [it(0x94, 2), it(0x80, 3), it(0x74, 4), it(0x94, 1), it(0x24, 15), it(8, 0x51), it(0x80, 2), it(4, 1), it(0x74, 16),
          it(0x54, 0x0e), it(0x64, 0x11), it(0x24, xm), it(0x44, xmm), it(8, 0x30), it(0x80, 2), it(0x24, ym), it(0x44, ymm), it(8, 0x31), it(0x80, 2), it(0x44, 0), it(0x64, 0), it(0x54, 0), it(0xc0)]
    return b''.join(o)
def tail(button):
    o = [it(4, 13), it(0x24, 65535, 4), it(0x74, 16), it(0x94, 1), it(8, 0x56), it(0x80, 2), it(8, 0x54), it(0x24, 127), it(0x74, 8), it(0x80, 2)]
    if button: o += [it(4, 9), it(8, 1), it(0x24, 1), it(0x74, 1), it(0x80, 2), it(0x94, 7), it(0x80, 3), it(0x94, 1)]
    return b''.join(o)
def pad(slots, xm=1224, ym=804, xmm=1020, ymm=670):
    """a precision touchpad of 102 by 67 mm: a mouse until the setting in feature report 5 is 3"""
    return MOUSE + b''.join([it(4, 13), it(8, 5), it(0xa0, 1), it(0x84, 3)]) + finger(xm, ym, xmm, ymm, 1) * slots + tail(1) + b''.join([
        it(4, 13), it(0x84, 8), it(8, 0x55), it(0x24, 5), it(0x74, 8), it(0xb0, 2), it(0xc0),
        it(4, 13), it(8, 0x0e), it(0xa0, 1), it(0x84, 5), it(8, 0x22), it(0xa0, 2), it(0x14, 0), it(0x24, 10), it(0x74, 8), it(0x94, 1), it(8, 0x52), it(0xb0, 2), it(0xc0), it(0xc0)])
def screen(slots, xm=3839, ym=2159, rid=1):
    return b''.join([it(4, 13), it(8, 4), it(0xa0, 1), it(0x84, rid)]) + finger(xm, ym, 3440, 1940, 0) * slots + tail(0) + b''.join([
        it(4, 13), it(0x84, 10), it(8, 0x55), it(0x24, 10), it(0x74, 8), it(0xb0, 2), it(0xc0)])
PEN = b''.join([it(4, 13), it(8, 2), it(0xa0, 1), it(0x84, 7), it(8, 0x20), it(0xa0, 0), it(8, 0x42), it(8, 0x44), it(8, 0x45), it(8, 0x3c), it(8, 0x32), it(0x14, 0), it(0x24, 1), it(0x74, 1),
    it(0x94, 5), it(0x80, 2), it(0x94, 3), it(0x80, 3), it(0xa4), it(4, 1), it(0x74, 16), it(0x94, 1), it(0x24, 21472), it(8, 0x30), it(0x80, 2), it(0x24, 13398), it(8, 0x31), it(0x80, 2), it(0xb4),
    it(4, 13), it(8, 0x30), it(0x24, 4095), it(0x74, 16), it(0x94, 1), it(0x80, 2), it(0xc0), it(0xc0)])

# ---- the program's commands
def dev(row, desc, ctrl=0, addr=0x2c, reg=0x20, flags=0): return struct.pack('<BBBBHHHBH', 1, row, ctrl, addr, reg, 0x06cb, 0xce17, flags, len(desc)) + desc
def rep(row, data): return struct.pack('<BBH', 2, row, len(data)) + data
def ticks(n):
    o = b''
    while n > 0: o += bytes([3, min(n, 200)]); n -= 200
    return o
def fault(row, what): return bytes([4, row, what])
INFO = b'\x05'
def run(*cmds):
    r = subprocess.run(['build/touch-host'], input=b''.join(cmds), capture_output=True, timeout=60)
    L = r.stdout.decode().splitlines()
    if r.returncode: L.append('E crash %d' % r.returncode)
    return L
ev = lambda L: [tuple(map(int, l.split()[1:])) for l in L if l[0] == 'P']
bad = lambda L: [l for l in L if l[0] == 'E']
info = lambda L: [l.split()[1:] for l in L if l[0] == 'D']
clock = [0]
def pf(fingers, slots, btn=0, rid=3, split=None, conf=True, button=True):
    """one frame: fingers are (number, x, y[, confident[, touching]]); with more fingers than slots it takes several reports"""
    clock[0] += 80; o = []
    fs = list(fingers); first = True
    while first or fs:
        part, fs = fs[:slots], fs[slots:]
        b = bytes([rid])
        for k in range(slots):
            if k < len(part):
                f = tuple(part[k]) + (1, 1)[len(part[k]) - 3:] if len(part[k]) < 5 else part[k]
                b += bytes([((f[3] | f[4] << 1) if conf else f[4]) | f[0] << 4]) + struct.pack('<HH', f[1], f[2])
            else: b += bytes(5)
        b += struct.pack('<HB', clock[0] & 65535, len(fingers) if first else 0)
        if button: b += bytes([btn])
        o.append(b); first = False
    return o
UP = 1000                # ticks until every device has been started
def play(desc, frames, step=1, row=0, pre=b'', after=100, flags=0, gap=b''):
    """start a device, give it one frame every `step` ticks; frames are lists of reports, or make one (so that each carries its own time)"""
    c = [dev(row, desc, flags=flags), pre, ticks(UP)]
    for f in frames:
        if callable(f): f = f()
        c += [rep(row, r) for r in f] + [ticks(step)]
    return run(*c, ticks(after), INFO)
def total(e):
    """how far the pointer went: the desktop doubles steps of more than 6"""
    f = lambda v: v * 2 if abs(v) > 6 else v
    return sum(f(x[2]) for x in e), sum(f(x[3]) for x in e), sum(x[4] for x in e)

# ---- starting
P5 = pad(5)
L = play(P5, [])
check(not bad(L) and info(L)[0][1:4] == ['1', '0', '9'], 'a trackpad is found, described and started (%s %s)' % (info(L), bad(L)))
check([l for l in L if l[0] in 'CF'] == ['C 0 8 0', 'C 0 1 0', 'F 0 53 3 35 0 4 0 5 3'], 'it is switched on, reset, and told to be a trackpad (%s)' % [l for l in L if l[0] in 'CF'])
L = run(dev(0, P5, flags=2), ticks(UP), INFO)
check(not bad(L) and info(L)[0][1] == '1', "Intel's controller is let out of reset first (%s %s)" % (info(L), bad(L)))

# ---- trackpad
for slots, name in ((5, 'five fingers in a report'), (1, 'one finger in a report')):
    D = pad(slots)
    F = lambda fs, btn=0: lambda: pf(fs, slots, btn)
    line = [F([(1, 300 + 6 * i, 200 + 3 * i)]) for i in range(40)]
    L = play(D, line + [F([(1, 540, 320, 1, 0)])]); e = ev(L); t = total(e)
    # 39 steps of 0.5 mm and 0.25 mm: 19.5 mm at 8 to 16 points for each
    check(not bad(L) and 200 < t[0] < 400 and abs(t[0] - 2 * t[1]) <= 3 and not any(x[1] for x in e) and len(e) > 30, '%s: one finger moves the pointer (%s, %d events)' % (name, t, len(e)))
    L = play(D, [F([(1, 300 + i // 3, 200)]) for i in range(60)] + [F([])]); t = total(ev(L))
    check(5 < t[0] < 40 and t[1] == 0, '%s: a slow finger is not lost to rounding (%s)' % (name, t))
    L = play(D, [F([(1, 300, 200)])] * 5 + [F([(1, 300, 200, 1, 0)])]); e = ev(L)
    check([x[1] for x in e] == [1, 0] and total(e) == (0, 0, 0), '%s: a tap is a click (%s)' % (name, e))
    L = play(D, [F([(1, 300, 200)])] * 40 + [F([])]); check(ev(L) == [], '%s: resting is not a tap (%s)' % (name, ev(L)))
    L = play(D, [F([(1, 300, 200)]), *[F([(1, 300, 200), (2, 500, 210)])] * 5, F([(2, 500, 210)]), F([])]); e = ev(L)
    check([x[1] for x in e] == [2, 0], '%s: two fingers tapping are the right button (%s)' % (name, e))
    L = play(D, [F([(1, 300, 200), (2, 500, 210), (3, 600, 200)])] * 5 + [F([])]); check([x[1] for x in ev(L)] == [4, 0], '%s: three are the middle one' % name)
    L = play(D, [F([(1, 300, 200)])] * 4 + [F([])] * 6 + [F([(1, 300, 200)])] * 4 + [F([])]); e = ev(L)
    check([x[1] for x in e] == [1, 0, 1, 0], '%s: two taps are a double click (%s)' % (name, e))
    L = play(D, [F([(1, 300, 200)])] * 4 + [F([])] * 6 + [F([(1, 300 + 8 * i, 200)]) for i in range(30)] + [F([])]); e = ev(L)
    check(e[0][1] == 1 and e[-1][1] == 0 and all(x[1] == 1 for x in e[:-1]) and total(e)[0] > 100, '%s: tap, touch and move drags (%s)' % (name, total(e)))
    L = play(D, [F([(1, 300, 200 + 6 * i), (2, 500, 210 + 6 * i)]) for i in range(40)] + [F([])]); e = ev(L)
    check(total(e)[0] == 0 == total(e)[1] and 3 <= total(e)[2] <= 5 and not any(x[1] for x in e), '%s: two fingers scroll, the page following them (%s)' % (name, total(e)))
    L = play(D, [F([(1, 300, 200)])] * 3 + [F([(1, 300, 200)], 1)] * 10 + [F([(1, 300 + 6 * i, 200)], 1) for i in range(20)] + [F([(1, 420, 200)])] + [F([])]); e = ev(L)
    check(e[0][1] == 1 and e[-1][1] == 0 and total(e)[0] > 50, '%s: pressing the pad and moving drags (%s)' % (name, total(e)))
    L = play(D, [F([(1, 1100, 750)], 1)] * 5 + [F([(1, 1100, 750)])] * 3 + [F([])]); check([x[1] for x in ev(L)] == [2, 0], '%s: a press in the corner is the right button (%s)' % (name, ev(L)))
    L = play(D, [F([(1, 300, 200), (2, 500, 200)], 1)] * 5 + [F([(1, 300, 200), (2, 500, 200)])] * 3 + [F([])]); check([x[1] for x in ev(L)] == [2, 0], '%s: so is a press with two fingers (%s)' % (name, ev(L)))
    L = play(D, [F([(1, 300, 200), (2, 700 + 6 * i, 300)], 1) for i in range(30)] + [F([])]); check(total(ev(L))[0] > 100, '%s: one finger presses, the other moves' % name)
    L = play(D, [F([(1, 300 + 9 * i, 200, 0)]) for i in range(30)] + [F([(1, 560, 200, 0, 0)])]); check(ev(L) == [], '%s: a palm does nothing (%s)' % (name, ev(L)[:3]))
    L = play(D, [F([(1, 300 + 6 * i, 200)]) for i in range(20)] + [F([(1, 414, 200), (2, 900, 700)])] * 2 + [F([(2, 900, 700)])] * 5 + [F([])]); check(total(ev(L))[0] < 200 and total(ev(L))[1] == 0, '%s: a second finger makes the pointer jump nowhere (%s)' % (name, total(ev(L))))
    L = play(D, [F([(1, 300, 200)], 1)] * 5, after=300); check([x[1] for x in ev(L)] == [1], '%s: a button held still stays down' % name)
L = play(P5, [pf([(1, 300 + 30 * i, 200)], 5) for i in range(20)]); a = total(ev(L))[0]
L = play(P5, [pf([(1, 300 + 3 * i, 200)], 5) for i in range(200)]); b = total(ev(L))[0]
check(a > 1.6 * b, 'the same way in a tenth of the time moves farther (%d, %d)' % (a, b))
L = play(P5, [b for i in range(25) for b in [pf([(1, 300 + 12 * i, 200)], 5) + pf([(1, 306 + 12 * i, 200)], 5)]]); n = total(ev(L))[0]
check(not bad(L) and 300 < n, 'two reports in one tick are both read (%d)' % n)
L = play(P5, [pf([(1, 300 + 6 * i, 200)], 5) for i in range(20)], flags=1, after=300); e = ev(L)
check(not bad(L) and len(e) > 10 and not any(x[1] for x in e), 'a pad that repeats its last report: the finger is let go and nothing clicks (%d)' % len(e))
L = play(P5, [[bytes([2, 1, 5, 0xfb])], [bytes([2, 0, 0, 0])]]); check(ev(L) == [(0, 1, 5, -5, 0), (0, 0, 0, 0, 0)], 'one that stays a mouse works as a mouse (%s)' % ev(L))

# ---- touch screen
S = screen(10); s = lambda fs: lambda: pf(fs, 10, rid=1, conf=False, button=False)
L = play(S, [s([(0, 1920, 1080)])] * 3 + [s([(0, 1920, 1080, 1, 0)])]); e = ev(L)
check(not bad(L) and info(L)[0][3] == '2' and [x[:2] for x in e] == [(1, 0), (1, 1), (1, 0)] and all(abs(x[2] - 16387) < 9 and abs(x[3] - 16391) < 9 for x in e), 'touch screen: a tap clicks where the finger is (%s)' % e)
L = play(S, [s([(0, 400 + 40 * i, 1080)]) for i in range(40)] + [s([])]); e = ev(L)
check(e[1][1] == 1 and abs(e[1][2] - 400 * 32767 // 3839) < 9 and e[-1][1] == 0 and all(x[1] for x in e[1:-1]) and abs(e[-1][2] - 1960 * 32767 // 3839) < 9, 'a finger drags from where it came down to where it left (%s, %s)' % (e[1], e[-1]))
L = play(S, [s([(0, 1000, 500)])] * 100 + [s([])]); check([x[1] for x in ev(L)] == [0, 1, 0, 2, 0], 'held still it becomes the right button (%s)' % [x[1] for x in ev(L)])
L = play(S, [s([(0, 400 + 40 * i, 1080)]) for i in range(40)] + [s([(0, 1960, 1080)])] * 100 + [s([])]); check(2 not in [x[1] for x in ev(L)] and ev(L)[-1][1] == 0, 'but not at the end of a drag')
L = play(S, [s([(0, 1000, 500)])] * 2 + [s([(0, 1000, 500 + 12 * i), (1, 1500, 500 + 12 * i)]) for i in range(60)] + [s([])]); e = ev(L)
check(total(e)[2] in range(8, 13) and not any(x[1] for x in e), 'two fingers scroll without a click (%s)' % total(e)[2])
L = play(S, [s([(0, 1000, 500)])] * 20, after=100); check([x[1] for x in ev(L)] == [0, 1, 0], 'a finger whose going is never told is let go (%s)' % [x[1] for x in ev(L)])
L = play(S, [s([(0, 1000, 500)])] * 20 + [s([(1, 3000, 2000)])] * 10 + [s([])]); e = ev(L); check([x[1] for x in e] == [0, 1, 0] and e[-1][2] < 9000, 'one finger is not taken for another')
pn = lambda b, x, y: [struct.pack('<BBHHH', 7, b, x, y, 100)]
L = play(screen(10) + PEN, [pn(16, 5000, 5000)] * 3 + [pn(17, 6000, 5000)] * 3 + [pn(18, 6000, 5000)] + [pn(16, 6000, 5000)] + [pn(0, 0, 0)]); e = ev(L)
check(info(L)[0][3] == '6' and [x[1] for x in e] == [0, 1, 2, 0] and e[-1][2] > 9000, 'pen: hover, touch, side button (%s)' % [x[1] for x in e])

# ---- both at once, and trouble
c = [dev(0, P5, 0, 0x2c, 0x20), dev(1, S, 1, 0x10, 1), ticks(UP)]
for i in range(20): c += [rep(0, pf([(1, 300 + 6 * i, 200)], 5)[0]), rep(1, s([(0, 1000 + 40 * i, 500)])()[0]), ticks(1)]
L = run(*c, ticks(50), INFO); e = ev(L)
check(not bad(L) and len([x for x in e if x[0] == 0]) > 10 and len([x for x in e if x[0] == 1]) > 10, 'trackpad and touch screen on two controllers, together')
c[1] = dev(1, S, 0, 0x10, 1); L = run(*c, ticks(50), INFO); e = ev(L)
check(not bad(L) and len([x for x in e if x[0] == 0]) > 10 and len([x for x in e if x[0] == 1]) > 10, 'and on one they share (%s)' % bad(L))
L = run(dev(0, P5), fault(0, 1), ticks(3000), INFO); check(not bad(L) and info(L)[0][1] == '2' and int(info(L)[0][6]) in range(3, 8), 'a device that is not there is asked for less and less often (%s)' % info(L))
L = run(dev(0, P5), fault(0, 1), ticks(300), fault(0, 0), ticks(1000), INFO); check(info(L)[0][1] == '1', 'one that answers late is found')
hold = [rep(0, pf([(1, 300, 200)], 5, 1)[0]), ticks(3)]
for w, name in ((1, 'stops answering'), (2, 'holds the bus')):
    L = run(dev(0, P5), ticks(UP), *hold, fault(0, w), ticks(200), fault(0, 0), ticks(3000), *[x for i in range(20) for x in (rep(0, pf([(1, 300 + 6 * i, 200)], 5)[0]), ticks(1))], INFO); e = ev(L)
    check(not bad(L) and [x[1] for x in e[:2]] == [1, 0] and total(e)[0] > 50, 'one that %s: its button is let go, and it works again afterwards (%s, %s)' % (name, e[:2], bad(L)))

# ---- descriptions and reports that make no sense
import random
random.seed(7); n = 0
for i in range(300):
    d = bytearray(random.choice((P5, S, S + PEN)))
    for k in range(random.randrange(1, 12)): d[random.randrange(len(d))] = random.randrange(256)
    if i % 3 == 0: d = d[:random.randrange(1, len(d))]
    L = run(dev(0, bytes(d)), ticks(150), *[x for k in range(8) for x in (rep(0, bytes([random.choice((1, 2, 3, 7))]) + random.randbytes(random.randrange(0, 60))), ticks(1))], ticks(40), INFO)
    if bad(L) or not info(L): n += 1; last = (bytes(d).hex(), L[-3:])
check(n == 0, '300 damaged descriptions with random reports: nothing breaks%s' % ('' if n == 0 else ' (%d, %s)' % (n, last)))

print('%d failed' % len(fails) if fails else 'all touch tests passed')
sys.exit(1 if fails else 0)
