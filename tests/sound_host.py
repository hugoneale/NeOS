"""The sound decoders of media/ compiled for Linux with a few lines around them, for the tests: a file goes in, what the decoder says about
it and the sound come out."""
import os, struct, subprocess, sys, tempfile
import numpy as np
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
PL = os.environ.get('PTYPE') or os.path.join(ROOT, '../P-Language')
HEAD = '''
static VD 67108864
static TOUT 128
fn clamp v:i64 lo:i64 hi:i64 -> i64
  if lt v lo
    ret lo
  end
  if gt v hi
    ret hi
  end
  ret v
endfn
fn imin a:i64 b:i64 -> i64
  if lt a b
    ret a
  end
  ret b
endfn
fn imax a:i64 b:i64 -> i64
  if gt a b
    ret a
  end
  ret b
endfn
'''
# the file stands in VD after 16 bytes: the frame to start from (-1: the start) and how many blocks to work out (0: all)
MAIN = '''
fn snd_pull off:i64 -> i64
  d = static VD
  w = static SNIN
  t = static TOUT
  size = ld64 t 15
  n = sub size off
  if gt n 131072
    n = 131072
  end
  if le n 0
    ret 0
  end
  for i 0 n
    j = add off i
    j = add j 16
    b = ld8 d j
    st8 w i b
  end
  ret n
endfn

fn main -> i64 !os
  d = static VD
  n = 0
  loop
    s = slice d n 1048576
    r = syscall 0 0 s
    if le r 0
      break
    end
    n = add n r
    if gt n 66000000
      break
    end
  end
  o = static TOUT
  n = sub n 16
  st64 o 15 n
  from = ld64 d 0
  most = ld64 d 1
  k = call snd_open n
  st64 o 0 k
  for i 1 9
    j = add i 3
    v = call sn_get j
    st64 o i v
  end
  v = call sn_get SN_ART
  st64 o 6 v
  v = call sn_get SN_ARTN
  st64 o 7 v
  at = 0
  if ne k 0
    if ge from 0
      at = call snd_seek from
    end
  end
  st64 o 8 at
  h = slice o 0 72
  r = syscall 1 1 h
  t = static SNTAG
  r = syscall 1 1 t
  if eq k 0
    ret 0
  end
  ch = call sn_get SN_CHN
  pcm = static SNPCM
  blocks = 0
  loop
    f = call snd_next
    if le f 0
      break
    end
    b = mul f ch
    b = mul b 2
    s = slice pcm 0 b
    r = syscall 1 1 s
    blocks = add blocks 1
    if eq blocks most
      break
    end
  end
  ret 0
endfn
'''
STUB = {'flac.p': ('fl', 'FLAC'), 'mp3.p': ('mp3', 'MP3'), 'vorbis.p': ('ogv', 'OGG')}

def build():
    """the decoders as a program; a decoder that is not written yet answers 'not a sound file'"""
    src = HEAD
    for f in ('snd.p', 'flac.p', 'mp3tab.p', 'mp3.p', 'vorbistab.p', 'vorbis.p', 'mp4.p', 'aactab.p', 'aac.p'):
        p = os.path.join(ROOT, 'media', f)
        if f.endswith('tab.p'): src += open(p).read()
        elif os.path.exists(p):
            src += subprocess.run([sys.executable, PL + '/bin/p', 'op', p], stdout=subprocess.PIPE, check=True).stdout.decode()
        else:
            a = STUB[f][0]
            src += 'fn %s_open base:i64 -> i64\n  ret 0\nendfn\nfn %s_next -> i64\n  ret 0\nendfn\nfn %s_seek f:i64 -> i64\n  ret 0\nendfn\n' % (a, a, a)
    exe = os.path.join(tempfile.mkdtemp(), 'snd')
    r = subprocess.run([PL + '/bootstrap/pc-x86_64'], input=(src + MAIN).encode(), stdout=subprocess.PIPE, stderr=subprocess.PIPE)
    if r.returncode: sys.exit('compile: ' + r.stderr.decode() + r.stdout[:300].decode('latin1'))
    open(exe, 'wb').write(r.stdout); os.chmod(exe, 0o755)
    return exe

class Sound:
    pass

def decode(exe, data, start=-1, blocks=0, timeout=120):
    """what the decoder makes of a file: None when the program died, else a Sound (kind 0: refused)"""
    p = subprocess.run([exe], input=struct.pack('<qq', start, blocks) + data, stdout=subprocess.PIPE, timeout=timeout)
    if p.returncode or len(p.stdout) < 72 + 512: return None
    s = Sound()
    s.kind, s.rate, s.ch, s.srcch, s.bits, s.total, s.art, s.artn, s.at = struct.unpack('<9q', p.stdout[:72])
    tags = p.stdout[72:72 + 512]
    s.title, s.artist, s.album = (tags[i * 128:i * 128 + 128].split(b'\0')[0].decode('utf-8', 'replace') for i in range(3))
    s.pcm = np.frombuffer(p.stdout[584:], '<i2').astype(int)
    if s.kind and s.ch == 2: s.pcm = s.pcm[:len(s.pcm) // 2 * 2].reshape(-1, 2)
    return s

def ffmpeg(args, data=None):
    r = subprocess.run(['ffmpeg', '-v', 'error', '-y'] + args, input=data, stdout=subprocess.PIPE, stderr=subprocess.PIPE)
    if r.returncode: raise RuntimeError(r.stderr.decode()[-400:])
    return r.stdout

def wav(a, rate, width=2):
    """a WAV file of whole numbers; a: frames x channels"""
    a = np.atleast_2d(np.asarray(a).T).T; ch = a.shape[1]
    if width == 1: body = (a + 128).astype('u1').tobytes()
    elif width == 3: body = b''.join(int(v).to_bytes(3, 'little', signed=True) for v in a.reshape(-1))
    else: body = a.astype('<i%d' % width).tobytes()
    return (b'RIFF' + struct.pack('<I', 36 + len(body)) + b'WAVEfmt ' + struct.pack('<IHHIIHH', 16, 1, ch, rate, rate * ch * width, ch * width, width * 8)
            + b'data' + struct.pack('<I', len(body)) + body)

def music(seconds, rate, ch=2, seed=1):
    """something like music: a few notes with overtones that come and go, a sweep and some noise; frames x channels, 16 bits"""
    rng = np.random.default_rng(seed); t = np.arange(int(seconds * rate)) / rate; out = []
    for c in range(ch):
        x = np.zeros(len(t))
        for k, f in enumerate((220, 277.2, 329.6, 440, 554.4)):
            env = 0.5 + 0.5 * np.sin(2 * np.pi * (0.7 + 0.3 * k + 0.1 * c) * t + k)
            for h in (1, 2, 3, 5): x += env * np.sin(2 * np.pi * f * h * t + c + k) / (h * 5)
        x += 0.2 * np.sin(2 * np.pi * (300 + 3000 * t / max(seconds, 0.01)) * t)
        x += rng.normal(0, 0.02, len(t))
        k = int(rate * 0.3)
        if len(x) > 2 * k: x[k:k + 40] += 0.6          # a click
        out.append(x)
    a = np.stack(out, -1); a = a / np.abs(a).max() * 0.8
    return np.round(a * 32767).astype(int)
