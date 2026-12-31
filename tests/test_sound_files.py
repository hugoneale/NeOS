#!/usr/bin/env python3
"""media/snd.p, flac.p, mp3.p, vorbis.p (the sound decoders) compiled for Linux, against files ffmpeg writes and what ffmpeg makes of them.
WAV and FLAC must come out bit for bit; MP3 and Ogg Vorbis within one step of 65536 of ffmpeg's decoders. Then names and covers, places in the middle of
a file, and 800 damaged files, which must end in an error or in sound, never in a fault or an endless loop.
Run: python3 tests/test_sound_files.py   (needs ffmpeg and numpy; ffmpeg is not in tools/setup.sh: apt-get install ffmpeg)"""
import io, os, random, struct, subprocess, sys, tempfile
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from sound_host import build, decode, ffmpeg, wav, music, ROOT

exe = build(); tmp = tempfile.mkdtemp(); fails = 0
def check(ok, what):
    global fails
    print(('PASS ' if ok else 'FAIL ') + what); fails += not ok

def enc(a, rate, args, ext, extra_in=()):
    """a sound packed by ffmpeg into a file it can go back in to finish (the count of frames is written last)"""
    src = os.path.join(tmp, 'in.wav'); out = os.path.join(tmp, 'out.' + ext)
    open(src, 'wb').write(wav(a, rate))
    ffmpeg(['-i', src, *extra_in, *args, out])
    return open(out, 'rb').read()
def ref(data, ch, fmt=None, how=()):
    """what ffmpeg hears in a file; how: with which of its decoders"""
    p = os.path.join(tmp, 'ref.bin'); open(p, 'wb').write(data)
    a = np.frombuffer(ffmpeg((['-f', fmt] if fmt else []) + list(how) + ['-i', p, '-f', 's16le', '-'], None), '<i2').astype(int)
    return a.reshape(-1, ch) if ch == 2 else a
def same(s, want):
    return s is not None and s.kind != 0 and s.pcm.shape == want.shape and (s.pcm == want).all()

st = music(2.5, 44100); mono = music(2.5, 44100, 1)[:, 0]

# ---- WAV ----
s = decode(exe, wav(st, 44100))
check(same(s, st) and (s.kind, s.rate, s.ch, s.total, s.bits) == (1, 44100, 2, len(st), 16), 'WAV 16 bits stereo, bit for bit')
check(same(decode(exe, wav(mono, 22050)), mono), 'WAV 16 bits mono')
check(same(decode(exe, wav(st >> 8, 8000, 1)), (st >> 8) << 8), 'WAV 8 bits')
check(same(decode(exe, wav(st * 256 + 77, 48000, 3)), st), 'WAV 24 bits, the top 16 heard')
check(same(decode(exe, wav(st * 65536 + 4242, 96000, 4)), st), 'WAV 32 bits')
for codec, name, tol in (('pcm_f32le', 'floating point of 32 bits', 1), ('pcm_f64le', 'floating point of 64 bits', 1), ('pcm_alaw', 'A-law', 0), ('pcm_mulaw', 'mu-law', 0)):
    d = enc(st, 44100, ['-c:a', codec], 'wav'); s = decode(exe, d); r = ref(d, 2)
    check(s is not None and s.pcm.shape == r.shape and abs(s.pcm - r).max() <= tol, 'WAV ' + name)
six = np.stack([music(0.5, 48000, 1, k)[:, 0] // 2 for k in range(6)], -1)
d = enc(six, 48000, ['-c:a', 'pcm_s16le'], 'wav'); s = decode(exe, d)
fold = np.stack([np.clip((six[:, 0] * 256 + (six[:, 2] + six[:, 4]) * 181) >> 8, -32768, 32767), np.clip((six[:, 1] * 256 + (six[:, 2] + six[:, 5]) * 181) >> 8, -32768, 32767)], -1)
check(same(s, fold) and s.srcch == 6 and s.ch == 2, 'WAV of six channels folded to two')
info = b'INFO' + b''.join(k + struct.pack('<I', len(v)) + v + bytes(len(v) & 1) for k, v in ((b'INAM', b'Night Drive\0'), (b'IART', b'Caf\xc3\xa9 Tacvba'), (b'IPRD', b'Rev\xc3\xa9s ')))
w = wav(st[:1000], 44100); w = w[:4] + struct.pack('<I', len(w) - 8 + 8 + len(info)) + w[8:] + b'LIST' + struct.pack('<I', len(info)) + info
s = decode(exe, w)
check(same(s, st[:1000]) and (s.title, s.artist, s.album) == ('Night Drive', 'Café Tacvba', 'Revés'), 'WAV names after the sound')
s = decode(exe, wav(st, 44100), 50000)
check(s.at == 50000 and (s.pcm == st[50000:]).all(), 'WAV from a place in the middle')
w = wav(st, 44100); w = w[:40] + struct.pack('<I', 0) + w[44:]
check(same(decode(exe, w), st), 'WAV that does not say how long it is')

# ---- FLAC ----
def flac(a, rate, *args, fmt='s16'):
    return enc(a, rate, ['-c:a', 'flac', '-sample_fmt', fmt, *args], 'flac')
d = flac(st, 44100); s = decode(exe, d)
check(same(s, st) and (s.kind, s.rate, s.ch, s.total, s.bits) == (2, 44100, 2, len(st), 16), 'FLAC 16 bits stereo, bit for bit')
check(same(decode(exe, flac(mono, 32000)), mono), 'FLAC mono')
for lvl in (0, 8, 12):
    check(same(decode(exe, flac(st, 44100, '-compression_level', str(lvl))), st), 'FLAC packed at level %d' % lvl)
for extra, name in ((['-lpc_type', 'none'], 'constant and verbatim blocks only'), (['-lpc_type', 'fixed'], 'fixed predictors'), (['-lpc_type', 'cholesky', '-max_prediction_order', '32', '-min_prediction_order', '20', '-compression_level', '12'], 'prediction of order 20 to 32'),
                    (['-frame_size', '192'], 'blocks of 192'), (['-frame_size', '16384'], 'blocks of 16384'), (['-ch_mode', 'indep'], 'channels on their own'), (['-ch_mode', 'left_side'], 'left and difference'),
                    (['-ch_mode', 'right_side'], 'difference and right'), (['-ch_mode', 'mid_side'], 'sum and difference')):
    check(same(decode(exe, flac(st, 44100, *extra)), st), 'FLAC ' + name)
quiet = np.concatenate([np.zeros((5000, 2), int), st[:9000], np.full((5000, 2), 1234), (st[:6000] >> 3) << 3])
check(same(decode(exe, flac(quiet, 44100)), quiet), 'FLAC silence, one value held, and samples whose low bits are empty')
rng = np.random.default_rng(3); noise = rng.integers(-32768, 32768, (20000, 2))
check(same(decode(exe, flac(noise, 44100, '-compression_level', '8')), noise), 'FLAC noise (the codes with an escape)')
big = st * 256 + (st & 255)
src = os.path.join(tmp, 'in24.wav'); open(src, 'wb').write(wav(big, 96000, 3)); out = os.path.join(tmp, 'o24.flac')
ffmpeg(['-i', src, '-c:a', 'flac', '-sample_fmt', 's32', '-bits_per_raw_sample', '24', out]); s = decode(exe, open(out, 'rb').read())
check(same(s, st) and s.bits == 24 and s.rate == 96000, 'FLAC 24 bits at 96 kHz, the top 16 heard')
d = enc(six, 48000, ['-c:a', 'flac'], 'flac'); s = decode(exe, d)
check(same(s, fold) and s.srcch == 6, 'FLAC of six channels folded to two')
long = music(20, 44100, 2, 4); d = flac(long, 44100)
ok = True
for f in (0, 1, 4095, 4096, 300000, 441000, len(long) - 10, len(long)):
    s = decode(exe, d, f, 3)
    ok &= s is not None and s.at <= f and f - s.at < 4608 and (s.pcm == long[s.at:s.at + len(s.pcm)]).all() and (len(s.pcm) > 0 or f == len(long))
check(ok, 'FLAC from eight places in a file: the block that holds the frame, and the right sound')
png = os.path.join(tmp, 'c.png')
ffmpeg(['-f', 'lavfi', '-i', 'color=c=red:s=64x64', '-frames:v', '1', png]); pic = open(png, 'rb').read()
d = enc(st[:20000], 44100, ['-map', '0:a', '-map', '1:v', '-c:a', 'flac', '-c:v', 'copy', '-disposition:v', 'attached_pic', '-metadata', 'title=Blue in Green', '-metadata', 'artist=Björk', '-metadata', 'album=夜の歌'], 'flac', ['-i', png])
s = decode(exe, d)
check(same(s, st[:20000]) and (s.title, s.artist, s.album) == ('Blue in Green', 'Björk', '夜の歌'), 'FLAC names in any script')
check(s.artn == len(pic) and d[s.art:s.art + s.artn] == pic, 'FLAC cover picture found')
check(same(decode(exe, b'ID3\x04\0\0\0\0\0\x0a' + bytes(10) + flac(mono, 32000)), mono), 'FLAC behind an ID3 tag')

# ---- MPEG audio ----
def near(s, r, tol=1):
    return s is not None and s.kind == 3 and s.pcm.shape == r.shape and abs(s.pcm - r).max() <= tol
def mp3(a, rate, *args):
    return enc(a, rate, ['-c:a', 'libmp3lame', *args], 'mp3')
for args, name in ((['-b:a', '128k'], '128 kbit/s'), (['-b:a', '320k'], '320 kbit/s'), (['-b:a', '48k'], '48 kbit/s'), (['-q:a', '2'], 'changing bitrate'), (['-q:a', '9'], 'changing bitrate, smallest'),
                   (['-b:a', '128k', '-joint_stereo', '0'], 'two channels on their own')):
    d = mp3(st, 44100, *args); s = decode(exe, d); r = ref(d, 2)
    check(near(s, r) and s.total == len(r) and abs(len(r) - len(st)) < 2, 'MP3 %s: as ffmpeg hears it, and as long as before packing' % name)
d = mp3(mono, 44100, '-b:a', '64k'); check(near(decode(exe, d), ref(d, 1)), 'MP3 mono')
for rate, name in ((48000, 'MPEG-1 at 48 kHz'), (32000, 'MPEG-1 at 32 kHz'), (24000, 'MPEG-2 at 24 kHz'), (22050, 'MPEG-2 at 22.05 kHz'), (16000, 'MPEG-2 at 16 kHz'), (12000, 'MPEG-2.5 at 12 kHz'), (11025, 'MPEG-2.5 at 11.025 kHz'), (8000, 'MPEG-2.5 at 8 kHz')):
    a = music(2, rate); d = mp3(a, rate, '-b:a', '32k' if rate < 16000 else '64k'); s = decode(exe, d)
    check(near(s, ref(d, 2)) and s.rate == rate, 'MP3 ' + name)
click = np.zeros((44100, 2), int); click[::3000] = 20000; click[1::3000] = -20000; click += music(1, 44100) // 8
d = mp3(click, 44100, '-b:a', '128k'); check(near(decode(exe, d), ref(d, 2)), 'MP3 with clicks (short blocks)')
raw = ffmpeg(['-f', 'wav', '-i', '-', '-c:a', 'libmp3lame', '-b:a', '128k', '-write_xing', '0', '-id3v2_version', '0', '-f', 'mp3', '-'], wav(st, 44100)); s = decode(exe, raw); r = ref(raw, 2, 'mp3')
check(near(s, r) and abs(s.total - len(r)) < 1200, 'MP3 with no note from the encoder: length worked out from the bitrate (%d for %d)' % (s.total if s else 0, len(r)))
for codec, ext, args, name in (('mp2', 'mp2', ['-b:a', '192k'], 'layer 2'), ('mp2', 'mp2', ['-b:a', '48k', '-ac', '1'], 'layer 2 mono at a low bitrate'), ('mp2', 'mp2', ['-b:a', '64k', '-ar', '22050'], 'layer 2 of MPEG-2')):
    d = enc(st, 44100, ['-c:a', codec, *args], ext); ch = 1 if '-ac' in args else 2; s = decode(exe, d)
    check(near(s, ref(d, ch)), 'MPEG audio ' + name)
for v in ('3', '4'):
    d = enc(st[:30000], 44100, ['-map', '0:a', '-map', '1:v', '-c:a', 'libmp3lame', '-c:v', 'copy', '-id3v2_version', v, '-write_id3v1', '1', '-metadata', 'title=Blue in Green', '-metadata', 'artist=Björk', '-metadata', 'album=夜の歌'], 'mp3', ['-i', png])
    s = decode(exe, d)
    check(near(s, ref(d, 2)) and (s.title, s.artist, s.album) == ('Blue in Green', 'Björk', '夜の歌') and d[s.art:s.art + s.artn] == pic, 'MP3 names and cover from an ID3 2.%s tag' % v)
old = raw + b'TAG' + b'Old Song'.ljust(30, b'\0') + b'Old Singer'.ljust(30) + b'Old Record'.ljust(30, b'\0') + bytes(35)
s = decode(exe, old); check(s is not None and (s.title, s.artist, s.album) == ('Old Song', 'Old Singer', 'Old Record') and len(s.pcm) == len(r), 'MP3 names from the old tag at the end, which is not played')
d = mp3(long, 44100, '-b:a', '128k'); whole = decode(exe, d).pcm; ok = True; worst = 0
for f in (0, 1000, 44100, 300000, 600000, len(long) - 3000):
    s = decode(exe, d, f, 4)
    if s is None or s.at > f or f - s.at > 1152 or len(s.pcm) < 1152: ok = False; continue
    # the frame is known to a 26th of a second: find where what is heard lies in the whole, and it must be the same sound there
    best = min(range(-2304, 2305, 1152), key=lambda k: abs(whole[max(0, s.at + k):max(0, s.at + k) + 1152] - s.pcm[:1152]).mean() if s.at + k >= 0 else 1e9)
    part = whole[s.at + best:s.at + best + len(s.pcm)]; worst = max(worst, abs(best)); good = len(part) > 1000 and abs(part - s.pcm[:len(part)]).max() <= 1; ok &= good
check(ok, 'MP3 from six places in a file: the same sound as playing through, at most %d frames from where it says' % worst)

# ---- Ogg Vorbis ----
def ogg(a, rate, *args, codec='libvorbis'):
    return enc(a, rate, ['-c:a', codec, *args], 'ogg')
def vnear(s, r, tol=1, n=None):
    # ffmpeg does not always end where the file says the sound ends (a block more, or one less): compare what both have, and count the
    # frames apart
    global why
    why = 'the decoder died' if s is None else 'kind %s' % s.kind if s.kind != 4 else ''
    if why: return False
    k = min(len(r), len(s.pcm)); far = abs(s.pcm[:k] - r[:k]); worst = int(far.max()) if k else -1
    why = '%s frames, ffmpeg %s, wanted %s; largest difference %s (allowed %s), %s samples beyond it, the first at %s' % (
        len(s.pcm), len(r), n, worst, tol, int((far > tol).sum()), np.argwhere(far > tol)[:3].tolist())
    return (n is None or len(s.pcm) == n) and k > 0.99 * len(s.pcm) and worst <= tol
def vcheck(d, ok, what):
    """a check on a Vorbis file; one that fails says why and leaves the file where the run on GitHub keeps what failed, and in its log"""
    check(ok, what)
    if ok: return
    print('     ' + why)
    os.makedirs(os.path.join(ROOT, 'build', 'sound-fail'), exist_ok=True)
    name = ''.join(c if c.isalnum() else '-' for c in what)[:60]
    open(os.path.join(ROOT, 'build', 'sound-fail', name + '.ogg.log'), 'wb').write(d)
    import base64, zlib
    z = base64.b64encode(zlib.compress(d, 9)).decode()
    print('     the file (zlib, base64): ' + name); [print('     =' + z[i:i + 160]) for i in range(0, len(z), 160)]
why = ''
for q in ('0', '4', '9'):
    d = ogg(st, 44100, '-q:a', q); s = decode(exe, d); r = ref(d, 2)
    vcheck(d, vnear(s, r, 2 if q == '9' else 1, len(st)) and s.total == len(st), 'Vorbis at quality %s: as ffmpeg hears it, and as long as before packing' % q)
d = ogg(mono, 44100, '-q:a', '3'); vcheck(d, vnear(decode(exe, d), ref(d, 1)), 'Vorbis mono')
for rate in (8000, 22050, 48000, 96000):
    a = music(1.5, rate); d = ogg(a, rate, '-q:a', '5'); s = decode(exe, d)
    vcheck(d, vnear(s, ref(d, 2)) and s.rate == rate, 'Vorbis at %g kHz' % (rate / 1000))
d = ogg(click, 44100, '-q:a', '6'); vcheck(d, vnear(decode(exe, d), ref(d, 2), 1, len(click)), 'Vorbis with clicks (short blocks between long ones)')
# ffmpeg's own Vorbis encoder writes other code books than libvorbis. Its file is judged by libvorbis, the library the format is defined
# by, not by ffmpeg's own decoder. On GitHub's machine the two were far apart in the right channel of such a file (job 163088008168);
# here, on that very file, this decoder, ffmpeg's and libvorbis agree to within 2. This decoder is whole numbers only and should give
# the same everywhere, so the file GitHub's run wrote is kept (tests/data) and must come out bit for bit as it did here: if that check
# fails on another machine, the fault is in media/vorbis.p; if only the note below appears, it is ffmpeg's decoder that differs there.
import hashlib
def vref(d): return ref(d, 2, None, ['-c:a', 'libvorbis'])
def vnote(d, r):
    own = ref(d, 2); k = min(len(own), len(r)); apart = int(abs(own[:k] - r[:k]).max()) if k else -1
    if apart > 2: print("     note: ffmpeg's own Vorbis decoder is %d apart from libvorbis on this file, on this machine" % apart)
d = ogg(st, 44100, '-strict', '-2', '-b:a', '128k', codec='vorbis'); s = decode(exe, d); r = vref(d)
vcheck(d, vnear(s, r, 2), "Vorbis from ffmpeg's own encoder (other code books): as libvorbis hears it"); vnote(d, r)
d = open(os.path.join(ROOT, 'tests', 'data', 'vorbis-ffmpeg-encoder.ogg'), 'rb').read(); s = decode(exe, d); r = vref(d)
got = hashlib.sha256(s.pcm.astype('<i2').tobytes()).hexdigest() if s is not None else ''
vcheck(d, vnear(s, r, 2, 110272), "the file of that kind that GitHub's run wrote: as libvorbis hears it"); vnote(d, r)
check(got == '44b4c30b53c03eb473cd2a0bed34834bf40c1be6377cf02c4c7511d02fd1333a', 'and bit for bit what this decoder made of it when the file was added (%s)' % got[:16])
d = enc(six, 48000, ['-c:a', 'libvorbis', '-q:a', '5'], 'ogg'); s = decode(exe, d)
p6 = os.path.join(tmp, 'six.ogg'); open(p6, 'wb').write(d)
r6 = np.frombuffer(ffmpeg(['-i', p6, '-f', 's16le', '-'], None), '<i2').astype(int).reshape(-1, 6)
f6 = np.stack([np.clip((r6[:, 0] * 256 + (r6[:, 2] + r6[:, 4]) * 181) >> 8, -32768, 32767), np.clip((r6[:, 1] * 256 + (r6[:, 2] + r6[:, 5]) * 181) >> 8, -32768, 32767)], -1)
check(s is not None and s.srcch == 6 and len(s.pcm) == len(six) and abs(s.pcm - f6[:len(s.pcm)]).max() <= 3, 'Vorbis of six channels folded to two')
d = enc(st[:30000], 44100, ['-c:a', 'libvorbis', '-metadata', 'title=Blue in Green', '-metadata', 'artist=Björk', '-metadata', 'album=夜の歌'], 'ogg'); s = decode(exe, d)
check(vnear(s, ref(d, 2), 1, 30000) and (s.title, s.artist, s.album) == ('Blue in Green', 'Björk', '夜の歌'), 'Vorbis names')
d = ogg(long, 44100, '-q:a', '4'); whole = decode(exe, d).pcm; ok = len(whole) == len(long)
for f in (0, 1, 5000, 44100, 300000, 600000, len(long) - 3000, len(long)):
    s = decode(exe, d, f, 4)
    ok &= s is not None and s.at <= f and f - s.at < 4096 and (len(s.pcm) > 0 or f == len(long)) and abs(whole[s.at:s.at + len(s.pcm)] - s.pcm).max(initial=0) <= 1 and s.at + len(s.pcm) <= len(whole)
check(ok, 'Vorbis from eight places in a file: the block that holds the frame, and the same sound as playing through')
src = os.path.join(tmp, 'in.wav'); open(src, 'wb').write(wav(st, 44100)); ogv = os.path.join(tmp, 'film.ogv')
ffmpeg(['-f', 'lavfi', '-i', 'testsrc=s=64x48:r=10:d=2.5', '-i', src, '-c:v', 'libtheora', '-c:a', 'libvorbis', '-shortest', ogv]); d = open(ogv, 'rb').read(); s = decode(exe, d)
ra = np.frombuffer(ffmpeg(['-i', ogv, '-vn', '-f', 's16le', '-'], None), '<i2').astype(int).reshape(-1, 2)
check(s is not None and s.kind == 4 and len(s.pcm) > 80000 and abs(s.pcm - ra[:len(s.pcm)]).max() <= 1, 'the sound of an Ogg film: the pages of its pictures are passed over')

# ---- AAC in MP4 ----
def m4a(a, rate, *args): return enc(a, rate, ['-c:a', 'aac', *args], 'm4a')
def near(s, r, tol, n=None):
    """as ffmpeg hears it; ffmpeg gives whole blocks, this the length the file says"""
    return s is not None and s.kind == 5 and (n is None or len(s.pcm) == n) and len(s.pcm) <= len(r) and len(s.pcm) > 0 and abs(s.pcm - r[:len(s.pcm)]).max() <= tol
for br in ('32k', '128k', '256k'):
    d = m4a(st, 44100, '-b:a', br, '-aac_pns', '0'); s = decode(exe, d)
    check(near(s, ref(d, 2), 1, len(st)) and (s.rate, s.ch, s.total) == (44100, 2, len(st)), 'AAC at %s: as ffmpeg hears it, and as long as before packing' % br)
d = m4a(mono, 44100, '-b:a', '64k', '-aac_pns', '0'); check(near(decode(exe, d), ref(d, 1), 1, len(mono)), 'AAC mono')
for rate in (8000, 11025, 16000, 22050, 32000, 48000, 96000):
    a = music(1.5, rate); d = m4a(a, rate, '-b:a', '%dk' % max(rate // 500, 24), '-aac_pns', '0'); s = decode(exe, d)
    check(near(s, ref(d, 2), 1) and s.rate == rate, 'AAC at %g kHz' % (rate / 1000))
d = m4a(click, 44100, '-b:a', '96k', '-aac_pns', '0'); check(near(decode(exe, d), ref(d, 2), 1, len(click)), 'AAC with clicks (eight short blocks between long ones)')
d = m4a(st, 44100, '-b:a', '48k', '-aac_pns', '0', '-aac_is', '1', '-aac_ms', '1', '-aac_tns', '1'); check(near(decode(exe, d), ref(d, 2), 1), 'AAC with shared bands, sum and difference, and noise shaped in time')
d = m4a(st, 44100, '-b:a', '128k', '-aac_pns', '0', '-movflags', '+faststart'); check(near(decode(exe, d), ref(d, 2), 1, len(st)), 'AAC in a file whose tables come first')
# noise bands are made of chance numbers: each decoder has its own, so only how loud each part of the spectrum is can be compared
d = m4a(st, 44100, '-b:a', '40k', '-aac_pns', '1'); s = decode(exe, d); r = ref(d, 2); ok = s is not None and len(s.pcm) == len(st)
if ok:
    k = len(s.pcm) // 4096 * 4096
    A = (np.abs(np.fft.rfft(s.pcm[:k, 0].reshape(-1, 4096) * np.hanning(4096))) ** 2).mean(0); B = (np.abs(np.fft.rfft(r[:k, 0].reshape(-1, 4096) * np.hanning(4096))) ** 2).mean(0)
    db = [10 * np.log10((A[i:i + 128].sum() + 1) / (B[i:i + 128].sum() + 1)) for i in range(0, 1536, 128)]; ok = max(abs(x) for x in db) < 1.5
check(ok, 'AAC with bands of noise: as loud as ffmpeg makes them in every part of the spectrum (%s dB apart at most)' % (('%.2f' % max(abs(x) for x in db)) if s is not None and len(s.pcm) == len(st) else '?'))
d = enc(six, 48000, ['-c:a', 'aac', '-b:a', '384k', '-aac_pns', '0'], 'm4a'); s = decode(exe, d)
p6 = os.path.join(tmp, 'six.m4a'); open(p6, 'wb').write(d)
r6 = np.frombuffer(ffmpeg(['-i', p6, '-f', 's16le', '-'], None), '<i2').astype(int).reshape(-1, 6)
f6 = np.stack([np.clip((r6[:, 0] * 256 + (r6[:, 2] + r6[:, 4]) * 181) >> 8, -32768, 32767), np.clip((r6[:, 1] * 256 + (r6[:, 2] + r6[:, 5]) * 181) >> 8, -32768, 32767)], -1)
check(s is not None and s.kind == 5 and s.srcch == 6 and len(s.pcm) == len(six) and abs(s.pcm - f6[:len(s.pcm)]).max() <= 3, 'AAC of six channels folded to two')
d = enc(st[:30000], 44100, ['-c:a', 'aac', '-aac_pns', '0', '-metadata', 'title=Blue in Green', '-metadata', 'artist=Björk', '-metadata', 'album=夜の歌'], 'm4a'); s = decode(exe, d)
check(near(s, ref(d, 2), 1, 30000) and (s.title, s.artist, s.album) == ('Blue in Green', 'Björk', '夜の歌'), 'AAC names')
d = m4a(long, 44100, '-b:a', '96k', '-aac_pns', '0'); whole = decode(exe, d).pcm; ok = len(whole) == len(long)
for f in (0, 1, 5000, 44100, 300000, 600000, len(long) - 3000, len(long)):
    s = decode(exe, d, f, 4)
    ok &= s is not None and s.at <= f and f - s.at < 1024 and (len(s.pcm) > 0 or f == len(long)) and abs(whole[s.at:s.at + len(s.pcm)] - s.pcm).max(initial=0) <= 1 and s.at + len(s.pcm) <= len(whole)
check(ok, 'AAC from eight places in a file: the block that holds the frame, and the same sound as playing through')
src = os.path.join(tmp, 'in.wav'); open(src, 'wb').write(wav(st, 44100)); mp4 = os.path.join(tmp, 'film.mp4')
ffmpeg(['-f', 'lavfi', '-i', 'testsrc=s=64x48:r=10:d=2.5', '-i', src, '-c:v', 'libx264', '-c:a', 'aac', '-aac_pns', '0', '-shortest', mp4]); d = open(mp4, 'rb').read(); s = decode(exe, d)
ra = np.frombuffer(ffmpeg(['-i', mp4, '-vn', '-f', 's16le', '-'], None), '<i2').astype(int).reshape(-1, 2)
check(s is not None and s.kind == 5 and len(s.pcm) > 80000 and abs(s.pcm - ra[:len(s.pcm)]).max() <= 1, 'the sound of an MP4 film')
d = enc(st, 44100, ['-c:a', 'alac'], 'm4a'); check(decode(exe, d).kind == 0, 'an MP4 file with sound of a kind this does not read is refused')

# ---- what is not sound, and damage ----
check(decode(exe, b'hello there, this is not a sound file at all. ' * 400).kind == 0, 'a text file is refused')
check(decode(exe, bytes(100000)).kind == 0, 'a file of zeros is refused')
check(decode(exe, b'').kind == 0 and decode(exe, b'RIFF').kind == 0 and decode(exe, b'fLaC\0\0').kind == 0, 'files of a few bytes are refused')
random.seed(7); short = music(0.4, 44100); faults = []; kinds = {}
seeds = [wav(short, 44100), flac(short, 44100), flac(short, 44100, '-compression_level', '12'), mp3(short, 44100, '-b:a', '96k'), mp3(short, 22050, '-q:a', '5'), enc(short, 44100, ['-c:a', 'mp2'], 'mp2'), ogg(short, 44100, '-q:a', '4'), ogg(short, 22050, '-q:a', '1'),
         m4a(short, 44100, '-b:a', '96k'), m4a(short, 22050, '-b:a', '32k', '-movflags', '+faststart')]
for i in range(1000):
    d = bytearray(seeds[i % len(seeds)]); how = i % 3
    if how == 0:
        for _ in range(random.randint(1, 6)): d[random.randrange(len(d))] = random.randrange(256)
    elif how == 1: d = d[:random.randrange(1, len(d))]
    else:
        at = random.randrange(len(d)); n = random.randint(1, 60); d[at:at + n] = random.randbytes(n)
    try:
        s = decode(exe, bytes(d), random.choice((-1, -1, 3000, 15000)), timeout=20); rc = 'fault' if s is None else ('sound' if s.kind else 'refused')
    except subprocess.TimeoutExpired: rc = 'endless'
    kinds[rc] = kinds.get(rc, 0) + 1
    if rc in ('fault', 'endless'): faults.append((i, rc))
check(not faults, '1000 damaged files: %s' % kinds + (' %s' % faults[:8] if faults else ''))
sys.exit(1 if fails else 0)
