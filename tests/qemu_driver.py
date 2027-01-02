"""Tiny QMP driver: boots NeBoot in QEMU, types keys, takes screendumps."""
import json, os, re, socket, subprocess, sys, threading, time

def prog_mark(name):
    """what the debug console shows when program `name` starts (shell/usrwin.p): the programs of prog/PROGS, then the apps in pkg/"""
    root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    sys.path.insert(0, os.path.join(root, 'tools'))
    import genapps
    names = [l.split()[0] for l in open(os.path.join(root, 'prog', 'PROGS')) if l.strip() and l[0] != '#'] + [a['dir'] for a in genapps.load()]
    i = names.index(name)
    return 'u1' + (chr(97 + i) if i < 26 else '{%03d' % i)

class Q:
    gpu = False
    def __init__(self, disk, kernel='build/neboot.bin', sock=None, extra=(), no_reboot=True, iso=None, mem='512', vga='std', gpu=False, log=None, qemu=('qemu-system-x86_64',)):
        # paths carry the process id so that two tests can run side by side
        self.lock = threading.Lock()
        sock = sock or '/tmp/neboot-qmp-%d.sock' % os.getpid()
        self.dbg_path = log or '/tmp/neboot-dbg-%d.log' % os.getpid()
        if os.path.exists(self.dbg_path): os.remove(self.dbg_path)
        # iso: boot that disc through the firmware and GRUB, as a VM or a PC would; otherwise QEMU loads the kernel itself
        boot = ['-cdrom', iso, '-boot', 'd'] if iso else ['-kernel', kernel]
        drive = ['-drive', 'file=%s,format=raw,if=ide' % disk] if disk else []
        if os.path.exists(sock): os.remove(sock)
        # gpu: virtio-gpu with 3D (virgl), drawn by the host through OpenGL into a window on $DISPLAY (tests/test_gpu.py starts one)
        self.gpu = gpu
        video = ['-vga', 'none', '-device', 'virtio-vga-gl', '-display', 'sdl,gl=on'] if gpu else ['-vga', vga, '-display', 'none']
        self.p = subprocess.Popen([*qemu, *boot, '-m', mem, *video, *drive, *(['-no-reboot'] if no_reboot else []),
            '-qmp', 'unix:%s,server,nowait' % sock, '-debugcon', 'file:' + self.dbg_path, *extra])
        for _ in range(100):
            if os.path.exists(sock): break
            time.sleep(0.1)
        self.s = socket.socket(socket.AF_UNIX); self.s.connect(sock)
        self.f = self.s.makefile('rw'); self.f.readline()
        self.cmd('qmp_capabilities')

    def cmd(self, name, **args):
        with self.lock:
            self.f.write(json.dumps({'execute': name, 'arguments': args}) + '\n'); self.f.flush()
            while True:
                line = self.f.readline()
                if not line: return {'error': 'closed'}
                r = json.loads(line)
                if 'return' in r or 'error' in r: return r

    def key(self, *keys):
        self.cmd('human-monitor-command', **{'command-line': 'sendkey ' + '-'.join(keys)})

    def type(self, text, delay=0.12):
        names = {' ': 'spc', '-': 'minus', '.': 'dot', '/': 'slash', '!': 'shift-1', '#': 'shift-3'}
        for ch in text:
            if ch in names: self.key(*names[ch].split('-'))
            elif ch.isupper(): self.key('shift', ch.lower())
            else: self.key(ch)
            time.sleep(delay)

    def shot(self, path):
        if self.gpu:                                           # the picture is on the host's graphics card: photograph the window
            import numpy as np; from PIL import Image          # the root window is black around QEMU's window
            subprocess.run('xwd -silent -root | convert xwd:- %s.png' % path, shell=True, check=True)
            im = Image.open(path + '.png').convert('RGB'); lit = np.asarray(im).max(2) > 0; os.remove(path + '.png')
            x, y = int(lit.any(0).argmax()), int(lit.any(1).argmax())
            im.crop((x, y, x + 1920, y + 1080)).save(path)
            return
        self.cmd('screendump', filename=path)

    # --- the guest writes one marker byte to the debug console per screen built ('A'+screen) and one 'k' per key handled
    def dbg(self):
        try: return open(self.dbg_path).read()
        except OSError: return ''

    def count(self, ch): return self.dbg().count(ch)

    def said(self, most=1500):
        """the end of the log for a person to read: a row of frame marks is given as its number, or it would be all there is"""
        return re.sub(r'\.{4,}', lambda m: '<%d frames>' % len(m[0]), self.dbg())[-most:]

    def wait_for(self, ch, n, timeout=60):
        t = time.time()
        while self.count(ch) < n:
            # what the machine said last goes into the error: a wait that ran out is not understood without it
            if time.time() - t > timeout: raise TimeoutError('marker %r x%d after %d s; the machine said last: %r' % (ch, n, timeout, self.said()))
            time.sleep(0.05)

    def press(self, *keys, settle=0.0):
        n = self.count('k') + 1
        self.key(*keys); self.wait_for('k', n); time.sleep(settle)

    def typ(self, text, gap=0.06):
        names = {' ': ['spc'], '-': ['minus'], '=': ['equal'], '.': ['dot'], '/': ['slash'], '>': ['shift', 'dot'], '_': ['shift', 'minus'],
                 ':': ['shift', 'semicolon'], '"': ['shift', 'apostrophe'], '\\': ['backslash'],
                 ';': ['semicolon'], "'": ['apostrophe'], ',': ['comma'], '<': ['shift', 'comma'], '|': ['shift', 'backslash'], '@': ['shift', '2'], '$': ['shift', '4'],
                 '&': ['shift', '7'], '*': ['shift', '8'], '(': ['shift', '9'], ')': ['shift', '0'], '+': ['shift', 'equal']}
        for ch in text:
            n = self.count('k') + 1
            self.key(*(names.get(ch) or (['shift', ch.lower()] if ch.isupper() else [ch])))
            self.wait_for('k', n); time.sleep(gap)

    def terminal(self, wait=25):
        """Super+T, then wait until the Terminal's program runs: each start of a program is u1 on the debug console
        (shell/usrwin.p). On an image where the Terminal is not a program nothing comes, and this goes on after `wait` seconds"""
        n = self.count('u1'); t0 = time.time()
        self.key('meta_l', 't')
        while time.time() - t0 < wait and self.count('u1') == n: time.sleep(0.2)
        time.sleep(max(3 - (time.time() - t0), 0) + 2)          # the window settles into its place and the program draws
        self.press('esc', settle=1)

    def sign_in(self, password, timeout=90):
        """at the sign-in screen: type it and wait for the desktop. Checking a password takes seconds on a slow machine"""
        n = self.count('g2'); self.typ(password); self.press('ret'); self.wait_for('g2', n + 1, timeout); time.sleep(3)

    def alive(self): return self.p.poll() is None

    def close(self):
        try: self.cmd('quit')
        except Exception: pass
        try: self.p.wait(timeout=5)
        except Exception: self.p.kill()
        try: self.f.close()
        except OSError: pass                                   # the machine went off by itself
