"""Runs the lava of shell/fluid.p on this computer, outside NeOS: for tools/bake_knot.py (the first moment) and tests/test_fluid.py."""
import os, struct, subprocess, tempfile
import numpy as np
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
PTYPE = os.environ.get('PTYPE', os.path.join(ROOT, '..', 'P-Language')); PC = os.environ.get('PC', os.path.join(PTYPE, 'bootstrap', 'pc-x86_64'))
NU, NV = 512, 32
FIELDS = 'lava warmth tension stream goal turn turn1 turn2 along across'.split()
HELP = 'fn imax a:i64 b:i64 -> i64\nif a > b\nret a\nend\nret b\nendfn\nfn imin a:i64 b:i64 -> i64\nif a < b\nret a\nend\nret b\nendfn\n'

def build(out):
    src = open(os.path.join(PTYPE, 'lib', 'fx.p')).read()
    with tempfile.TemporaryDirectory() as d:
        a, b = os.path.join(d, 'a.p'), os.path.join(d, 'b.p')
        open(a, 'w').write(HELP + open(os.path.join(ROOT, 'shell', 'fluid.p')).read() + open(os.path.join(ROOT, 'tools', 'fluid_main.p')).read())
        subprocess.run(['python3', os.path.join(PTYPE, 'bin', 'p'), 'op', a, '-o', b], check=True, stdout=subprocess.DEVNULL)
        code = subprocess.run([PC], input=(src + open(b).read()).encode(), stdout=subprocess.PIPE, check=True).stdout
    open(out, 'wb').write(code); os.chmod(out, 0o755)
    return out

class Lava:
    """program: what build made. pull: 1024 x 4 numbers of 16 bits. lava, warmth: 2 tubes x 512 x 32, one is 1.0"""
    def __init__(s, program, pull, lava, warmth):
        s.p = subprocess.Popen([program], stdin=subprocess.PIPE, stdout=subprocess.PIPE)
        s.p.stdin.write(pull.astype('<i2').tobytes() + pack(lava, warmth))
    def _ask(s, n, what, size):
        s.p.stdin.write(struct.pack('<2I', n, what)); s.p.stdin.flush()
        d = s.p.stdout.read(size)
        if len(d) != size: raise RuntimeError('the lava program stopped')
        return d
    def run(s, n):
        """n steps; all fields by name, whole numbers, 65536 is one: tube, along, across (0 and 33 are the walls)"""
        a = np.frombuffer(s._ask(n, 1, 2 * 10 * NU * 34 * 8), '<i8').reshape(2, 10, NU, 34)
        return {f: a[:, k] for k, f in enumerate(FIELDS)}
    def picture(s):
        """64 x 512 x 4 bytes: warmth, low and high byte of the thickness, 255"""
        return np.frombuffer(s._ask(0, 2, 131072), np.uint8).reshape(64, NU, 4)
    def close(s): s.p.stdin.close(); s.p.wait()

def pack(lava, warmth):
    return np.clip(np.round(np.stack([lava, warmth], 1) * 16384), -32768, 32767).astype('<i2').tobytes()

def drops(pull, seed=1, n=7):
    """n round drops in each tube, warm where it is low: something to start from"""
    rng = np.random.default_rng(seed); u = np.arange(NU); v = (np.arange(NV) + .5) / NV * 2 - 1; out = []
    for ob in (0, 1):
        phi = np.zeros((NU, NV)); y = pull[ob * NU:(ob + 1) * NU, 3] / 4096
        for k in range(n):
            c, size, w = (k + rng.random() * .5) * NU / n, 15 + rng.random() * 9, rng.normal() * .2
            du = (u - c + NU / 2) % NU - NU / 2
            phi = np.maximum(phi, .5 - .5 * np.tanh((np.hypot(du[:, None] / size, (v[None] - w) * .95) - 1) * 7))
        out.append((phi, np.repeat((1 - y)[:, None], NV, 1) * .8 + .1))
    return np.stack([a for a, _ in out]), np.stack([b for _, b in out])
