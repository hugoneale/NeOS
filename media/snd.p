; media/snd.p: sound files for the music player, the film player and the recorder. Whole numbers only, no allocation. A file is never held
; whole: the decoders ask for the bytes at a place (sn_u8) and the program that uses them brings them in a window at a time (snd_pull).
; Every read is bounded by the file and every loop by what a file may say, so a damaged or hostile file ends in silence or an error, never
; in a fault or an endless loop.
;   WAV    8, 16, 24 and 32 bits, floating point of 32 and 64 bits, A-law and mu-law, one to eight channels  (this file)
;   FLAC   media/flac.p        MP3   media/mp3.p        Ogg Vorbis   media/vorbis.p
; The program brings   snd_pull off -> n   which puts up to SN_WIN bytes of the file from off into SNIN and says how many.
;   k = snd_open size      0 not a sound file this reads, else SK_WAV, SK_FLAC, SK_MP3, SK_OGG. Then sn_get of SN_RATE, SN_CHN (1 or 2, what
;                          comes out), SN_SRCCH (what the file holds), SN_BITS, SN_TOTAL (frames, 0 when the file does not say),
;                          SN_ART and SN_ARTN (where a cover picture lies in the file, for apps/pic.p), and SNTAG: title, artist and album
;                          as UTF-8, 128 bytes each, ended by a zero
;   n = snd_next           the next n frames wait in SNPCM (16 bits, signed, left and right in turn when SN_CHN is 2); 0 at the end
;   at = snd_seek frame    the next frames come from here; the answer is where it really is (the start of a block at or before the wish)
; More than two channels are folded to two: front left and right as they are, the centre and the surrounds at 0.7, the deep bass left out.
const SN_WIN 131072
const SK_WAV 1
const SK_FLAC 2
const SK_MP3 3
const SK_OGG 4
const SK_M4A 5
static SNIN 131072
static SNPCM 262144
; the block being worked out: up to eight channels of 65536 samples, a word each
static SNW 4194304
static SNS 512
static SNTAG 512
const SN_SIZE 0
const SN_WOFF 1
const SN_WLEN 2
const SN_KIND 3
const SN_RATE 4
const SN_CHN 5
const SN_SRCCH 6
const SN_BITS 7
const SN_TOTAL 8
; where in the file the next block starts, and which frame it starts with
const SN_POS 9
const SN_AT 10
; a read went past the end of the file
const SN_OVR 11
; the sound itself lies in [SN_DATA, SN_END)
const SN_DATA 12
const SN_END 13
const SN_ART 14
const SN_ARTN 15
; WAV: what kind of samples, bytes of one sample, bytes of one frame
const SN_FMT 16
const SN_SB 17
const SN_BA 18
; bytes of each tag so far
const SN_TLEN 20
; how much of each channel goes left and right, in 256ths
const SN_WL 24
const SN_WR 32

fn sn_get i:i64 -> i64
  s = static SNS
  ret s.u64[i]
endfn

fn sn_set i:i64 v:i64
  s = static SNS
  s.u64[i] = v
endfn

; the byte at p of the file; 0 past its end
fn sn_u8 p:i64 -> i64
  s = static SNS
  o = p - s.u64[SN_WOFF]
  if o u>= s.u64[SN_WLEN]
    if p u>= s.u64[SN_SIZE]
      s.u64[SN_OVR] = 1
      ret 0
    end
    n = snd_pull(p)
    if n > SN_WIN
      n = SN_WIN
    end
    s.u64[SN_WOFF] = p
    s.u64[SN_WLEN] = n
    if n <= 0
      s.u64[SN_WLEN] = 0
      s.u64[SN_OVR] = 1
      ret 0
    end
    o = 0
  end
  d = static SNIN
  ret d[o]
endfn

fn sn_le p:i64 n:i64 -> i64
  v = 0
  for i 0 n
    v = v | (sn_u8(p + i) << (i * 8))
  end
  ret v
endfn

fn sn_be p:i64 n:i64 -> i64
  v = 0
  for i 0 n
    v = (v << 8) | sn_u8(p + i)
  end
  ret v
endfn

; one more character for a tag, as UTF-8; a tag holds 127 bytes
fn sn_tag_ch tg:i64 c:i64
  s = static SNS
  t = static SNTAG
  n = s.u64[SN_TLEN + tg]
  o = tg * 128 + n
  if c < 0x80
    if n + 1 > 127
      ret
    end
    t[o] = c
    n += 1
  else
    if c < 0x800
      if n + 2 > 127
        ret
      end
      t[o] = 0xc0 | (c >> 6)
      t[o + 1] = 0x80 | (c & 63)
      n += 2
    else
      if c < 0x10000
        if n + 3 > 127
          ret
        end
        t[o] = 0xe0 | (c >> 12)
        t[o + 1] = 0x80 | ((c >> 6) & 63)
        t[o + 2] = 0x80 | (c & 63)
        n += 3
      else
        if n + 4 > 127
          ret
        end
        t[o] = 0xf0 | ((c >> 18) & 7)
        t[o + 1] = 0x80 | ((c >> 12) & 63)
        t[o + 2] = 0x80 | ((c >> 6) & 63)
        t[o + 3] = 0x80 | (c & 63)
        n += 4
      end
    end
  end
  t[tg * 128 + n] = 0
  s.u64[SN_TLEN + tg] = n
endfn

fn sn_tag_clear tg:i64
  s = static SNS
  t = static SNTAG
  s.u64[SN_TLEN + tg] = 0
  t[tg * 128] = 0
endfn

; a tag from n bytes of the file that are UTF-8 already (how 1) or Latin-1 (how 0), up to a zero; spaces at the end go
fn sn_tag_put tg:i64 p:i64 n:i64 how:i64
  sn_tag_clear(tg)
  t = static SNTAG
  for i 0 n
    c = sn_u8(p + i)
    if c == 0
      break
    end
    if how == 0
      sn_tag_ch(tg, c)
    else
      k = sn_get(SN_TLEN + tg)
      if k < 127
        t[tg * 128 + k] = c
        t[tg * 128 + k + 1] = 0
        sn_set(SN_TLEN + tg, k + 1)
      end
    end
  end
  k = sn_get(SN_TLEN + tg)
  ; never leave half a character at the cut
  if k == 127
    while k > 0
      c = t[tg * 128 + k - 1]
      k -= 1
      if c & 0xc0 != 0x80
        if c < 0x80
          k += 1
        end
        break
      end
    end
  end
  while k > 0
    if t[tg * 128 + k - 1] != 32
      break
    end
    k -= 1
  end
  t[tg * 128 + k] = 0
  sn_set(SN_TLEN + tg, k)
endfn

; 1 when the n bytes at p start with the capital letters packed in key (first letter lowest), whatever their case in the file
fn sn_key p:i64 n:i64 key:i64 klen:i64 -> i64
  if n < klen
    ret 0
  end
  for i 0 klen
    c = sn_u8(p + i)
    if c >= 97
      if c <= 122
        c -= 32
      end
    end
    if c != (key >> (i * 8)) & 255
      ret 0
    end
  end
  ret 1
endfn

; one line of a Vorbis comment (FLAC and Ogg): NAME=value
fn sn_comment p:i64 n:i64
  if sn_key(p, n, 0x3d454c544954, 6) == 1
    sn_tag_put(0, p + 6, n - 6, 1)
  end
  if sn_key(p, n, 0x3d545349545241, 7) == 1
    sn_tag_put(1, p + 7, n - 7, 1)
  end
  if sn_key(p, n, 0x3d4d55424c41, 6) == 1
    sn_tag_put(2, p + 6, n - 6, 1)
  end
endfn

fn id3_safe p:i64 -> i64
  ret ((sn_u8(p) & 127) << 21) | ((sn_u8(p + 1) & 127) << 14) | ((sn_u8(p + 2) & 127) << 7) | (sn_u8(p + 3) & 127)
endfn

; the text of an ID3 frame: a byte that says how it is written, then the text
fn id3_text tg:i64 d:i64 n:i64
  enc = sn_u8(d)
  if enc == 0
    sn_tag_put(tg, d + 1, n - 1, 0)
    ret
  end
  if enc == 3
    sn_tag_put(tg, d + 1, n - 1, 1)
    ret
  end
  ; UTF-16: with a mark that says which byte comes first (1) or the high byte first (2)
  sn_tag_clear(tg)
  big = 1
  i = 1
  if enc == 1
    if n >= 3
      if sn_u8(d + 1) == 0xff
        big = 0
      end
      i = 3
    end
  end
  hi = 0
  while i + 1 < n
    a = sn_u8(d + i)
    b = sn_u8(d + i + 1)
    i += 2
    c = (b << 8) | a
    if big == 1
      c = (a << 8) | b
    end
    if c == 0
      break
    end
    if c >> 10 == 0x36
      hi = c
    else
      if c >> 10 == 0x37
        if hi != 0
          c = 0x10000 + ((hi & 0x3ff) << 10) + (c & 0x3ff)
          sn_tag_ch(tg, c)
        end
      else
        sn_tag_ch(tg, c)
      end
      hi = 0
    end
  end
endfn

; a picture inside an ID3 tag: skip what describes it and note where its bytes lie. old 1: the frame of ID3 2.2
fn id3_pic d:i64 n:i64 old:i64
  if sn_get(SN_ARTN) != 0
    ret
  end
  enc = sn_u8(d)
  p = d + 1
  e = d + n
  if old == 1
    p += 3
  else
    while p < e
      p += 1
      if sn_u8(p - 1) == 0
        break
      end
    end
  end
  p += 1
  ; the description ends with one zero, or two for UTF-16
  wide = 0
  if enc == 1
    wide = 1
  end
  if enc == 2
    wide = 1
  end
  if wide == 1
    while p + 1 < e
      p += 2
      if sn_u8(p - 2) | sn_u8(p - 1) == 0
        break
      end
    end
  else
    while p < e
      p += 1
      if sn_u8(p - 1) == 0
        break
      end
    end
  end
  if p < e
    sn_set(SN_ART, p)
    sn_set(SN_ARTN, e - p)
  end
endfn

; the ID3 tag at base (versions 2.2, 2.3 and 2.4): title, artist, album and the cover. The answer is how many bytes it takes
fn id3_read base:i64 -> i64
  ver = sn_u8(base + 3)
  flags = sn_u8(base + 5)
  size = id3_safe(base + 6)
  total = size + 10
  if flags & 0x10 != 0
    total += 10
  end
  if ver < 2
    ret total
  end
  if ver > 4
    ret total
  end
  p = base + 10
  e = base + 10 + size
  if e > sn_get(SN_SIZE)
    e = sn_get(SN_SIZE)
  end
  if flags & 0x40 != 0
    if ver == 3
      p += 4 + sn_be(p, 4)
    end
    if ver == 4
      p += id3_safe(p)
    end
  end
  hl = 10
  if ver == 2
    hl = 6
  end
  ; a tag holds a few dozen frames; one that claims thousands is damaged
  for turn 0 4096
    if p + hl > e
      break
    end
    id = 0
    n = 0
    if ver == 2
      id = sn_be(p, 3)
      n = sn_be(p + 3, 3)
    else
      id = sn_be(p, 4)
      n = sn_be(p + 4, 4)
      if ver == 4
        n = id3_safe(p + 4)
      end
    end
    if id == 0
      break
    end
    d = p + hl
    if d + n > e
      break
    end
    if n > 1
      tg = -1
      if id == 0x54495432
        tg = 0
      end
      if id == 0x545432
        tg = 0
      end
      if id == 0x54504531
        tg = 1
      end
      if id == 0x545031
        tg = 1
      end
      if id == 0x54414c42
        tg = 2
      end
      if id == 0x54414c
        tg = 2
      end
      if tg >= 0
        id3_text(tg, d, n)
      end
      if id == 0x41504943
        id3_pic(d, n, 0)
      end
      if id == 0x504943
        id3_pic(d, n, 1)
      end
    end
    p = d + n
  end
  ret total
endfn

; which part each channel plays, a hex digit a channel from the lowest: 0 left, 1 right, 2 centre, 3 deep bass, 4 and 5 the surrounds,
; 6 back centre. order 0: as WAV and FLAC lay them, 1: as Vorbis does
fn sn_roles ch:i64 order:i64 -> i64
  if order == 0
    if ch == 3
      ret 0x210
    end
    if ch == 4
      ret 0x5410
    end
    if ch == 5
      ret 0x54210
    end
    if ch == 6
      ret 0x543210
    end
    if ch == 7
      ret 0x5463210
    end
    ret 0x54543210
  end
  if ch == 3
    ret 0x120
  end
  if ch == 4
    ret 0x5410
  end
  if ch == 5
    ret 0x54120
  end
  if ch == 6
    ret 0x354120
  end
  if ch == 7
    ret 0x3654120
  end
  ret 0x35454120
endfn

; the file holds ch channels: what comes out, and how each is folded
fn sn_layout ch:i64 order:i64
  s = static SNS
  s.u64[SN_SRCCH] = ch
  s.u64[SN_CHN] = 2
  if ch == 1
    s.u64[SN_CHN] = 1
  end
  r = sn_roles(ch, order)
  for c 0 8
    k = (r >> (c * 4)) & 15
    l = 0
    rr = 0
    if k == 0
      l = 256
    end
    if k == 1
      rr = 256
    end
    if k == 2
      l = 181
      rr = 181
    end
    if k == 4
      l = 181
    end
    if k == 5
      rr = 181
    end
    if k == 6
      l = 128
      rr = 128
    end
    s.u64[SN_WL + c] = l
    s.u64[SN_WR + c] = rr
  end
endfn

; n samples of ch channels wait in SNW, each bits wide: into SNPCM as one or two channels of 16 bits
fn sn_out n:i64 ch:i64 bits:i64
  w = static SNW
  o = static SNPCM
  s = static SNS
  up = 0
  dn = 0
  if bits < 16
    up = 16 - bits
  else
    dn = bits - 16
  end
  if ch == 1
    for i 0 n
      v = sar(w.u64[i] << up, dn)
      o.u16[i] = clamp(v, -32768, 32767) & 65535
    end
    ret
  end
  if ch == 2
    for i 0 n
      a = sar(w.u64[i] << up, dn)
      b = sar(w.u64[65536 + i] << up, dn)
      o.u16[i * 2] = clamp(a, -32768, 32767) & 65535
      o.u16[i * 2 + 1] = clamp(b, -32768, 32767) & 65535
    end
    ret
  end
  for i 0 n
    l = 0
    r = 0
    for c 0 ch
      v = sar(w.u64[c * 65536 + i] << up, dn)
      l += v * s.u64[SN_WL + c]
      r += v * s.u64[SN_WR + c]
    end
    o.u16[i * 2] = clamp(sar(l, 8), -32768, 32767) & 65535
    o.u16[i * 2 + 1] = clamp(sar(r, 8), -32768, 32767) & 65535
  end
endfn

; ---- WAV ----
; a floating point number of 32 bits as a sample of 16
fn wav_f32 b:i64 -> i64
  e = (b >> 23) & 255
  m = (b & 0x7fffff) | 0x800000
  v = 0
  if e >= 135
    v = 32768
  else
    if e > 100
      v = m >> (135 - e)
    end
  end
  if b >> 31 != 0
    v = 0 - v
  end
  ret v
endfn

fn wav_f64 b:i64 -> i64
  e = (b >> 52) & 2047
  m = (b & 0xfffffffffffff) | 0x10000000000000
  v = 0
  if e >= 1023
    v = 32768
  else
    if e > 1000
      v = m >> (1060 - e)
    end
  end
  if b >> 63 != 0
    v = 0 - v
  end
  ret v
endfn

fn wav_ulaw b:i64 -> i64
  u = (b ^ 255) & 255
  v = ((((u & 15) << 3) + 0x84) << ((u >> 4) & 7)) - 0x84
  if u & 0x80 != 0
    v = 0 - v
  end
  ret v
endfn

fn wav_alaw b:i64 -> i64
  a = b ^ 0x55
  e = (a >> 4) & 7
  v = ((a & 15) << 4) + 8
  if e > 0
    v = (v + 0x100) << (e - 1)
  end
  if a & 0x80 == 0
    v = 0 - v
  end
  ret v
endfn

; the names of a LIST INFO chunk
fn wav_info p:i64 n:i64
  e = p + n
  p += 4
  for turn 0 256
    if p + 8 > e
      break
    end
    id = sn_le(p, 4)
    k = sn_le(p + 4, 4)
    if p + 8 + k > e
      break
    end
    if id == 0x4d414e49
      sn_tag_put(0, p + 8, k, 1)
    end
    if id == 0x54524149
      sn_tag_put(1, p + 8, k, 1)
    end
    if id == 0x44525049
      sn_tag_put(2, p + 8, k, 1)
    end
    p += 8 + k + (k & 1)
  end
endfn

fn wav_open base:i64 -> i64
  s = static SNS
  if sn_le(base + 8, 4) != 0x45564157
    ret 0
  end
  size = s.u64[SN_SIZE]
  p = base + 12
  have = 0
  for turn 0 4096
    if p + 8 > size
      break
    end
    id = sn_le(p, 4)
    n = sn_le(p + 4, 4)
    p += 8
    if id == 0x20746d66
      if n < 16
        ret 0
      end
      tag = sn_le(p, 2)
      bits = sn_le(p + 14, 2)
      if tag == 0xfffe
        if n < 40
          ret 0
        end
        tag = sn_le(p + 24, 2)
      end
      ch = sn_le(p + 2, 2)
      s.u64[SN_RATE] = sn_le(p + 4, 4)
      s.u64[SN_FMT] = tag
      s.u64[SN_BITS] = bits
      s.u64[SN_SB] = (bits + 7) / 8
      s.u64[SN_BA] = imax(sn_le(p + 12, 2), ch * s.u64[SN_SB])
      s.u64[SN_SRCCH] = ch
      have = 1
    end
    if id == 0x61746164
      s.u64[SN_DATA] = p
      ; a file written as it was recorded may not say how long it is
      if n == 0
        n = size - p
      end
      if p + n > size
        n = size - p
      end
      s.u64[SN_END] = p + n
    end
    if id == 0x5453494c
      if sn_le(p, 4) == 0x4f464e49
        wav_info(p, imin(n, size - p))
      end
    end
    p += n + (n & 1)
  end
  if have == 0
    ret 0
  end
  if s.u64[SN_DATA] == 0
    ret 0
  end
  tag = s.u64[SN_FMT]
  bits = s.u64[SN_BITS]
  ok = 0
  if tag == 1
    if bits >= 8
      if bits <= 32
        ok = 1
      end
    end
  end
  if tag == 3
    if bits == 32
      ok = 1
    end
    if bits == 64
      ok = 1
    end
  end
  if tag == 6
    if bits == 8
      ok = 1
    end
  end
  if tag == 7
    if bits == 8
      ok = 1
    end
  end
  ch = s.u64[SN_SRCCH]
  if ch < 1
    ok = 0
  end
  if ch > 8
    ok = 0
  end
  rate = s.u64[SN_RATE]
  if rate < 1000
    ok = 0
  end
  if rate > 768000
    ok = 0
  end
  if ok == 0
    ret 0
  end
  sn_layout(ch, 0)
  s.u64[SN_TOTAL] = (s.u64[SN_END] - s.u64[SN_DATA]) / s.u64[SN_BA]
  s.u64[SN_POS] = s.u64[SN_DATA]
  ret SK_WAV
endfn

fn wav_next -> i64
  s = static SNS
  w = static SNW
  p = s.u64[SN_POS]
  ba = s.u64[SN_BA]
  n = imin(4096, (s.u64[SN_END] - p) / ba)
  if n <= 0
    ret 0
  end
  ch = s.u64[SN_SRCCH]
  sb = s.u64[SN_SB]
  tag = s.u64[SN_FMT]
  sh = 64 - sb * 8
  for c 0 ch
    q = p + c * sb
    o = c * 65536
    for i 0 n
      v = sn_le(q, sb)
      q += ba
      if tag == 1
        if sb == 1
          v -= 128
        else
          v = sar(v << sh, sh)
        end
      end
      if tag == 3
        if sb == 4
          v = wav_f32(v)
        else
          v = wav_f64(v)
        end
      end
      if tag == 6
        v = wav_alaw(v)
      end
      if tag == 7
        v = wav_ulaw(v)
      end
      w.u64[o + i] = v
    end
  end
  bits = 16
  if tag == 1
    bits = sb * 8
  end
  sn_out(n, ch, bits)
  s.u64[SN_POS] = p + n * ba
  s.u64[SN_AT] = s.u64[SN_AT] + n
  ret n
endfn

fn wav_seek f:i64 -> i64
  s = static SNS
  s.u64[SN_POS] = s.u64[SN_DATA] + f * s.u64[SN_BA]
  s.u64[SN_AT] = f
  ret f
endfn

; ---- every kind ----
fn snd_begin size:i64
  s = static SNS
  for i 0 64
    s.u64[i] = 0
  end
  t = static SNTAG
  for i 0 64
    t.u64[i] = 0
  end
  s.u64[SN_SIZE] = size
endfn

; snd_open for WAV alone, to be read on with wav_next: a program that needs no other kind does without the others and their tables
fn snd_open_wav size:i64 -> i64
  s = static SNS
  snd_begin(size)
  k = 0
  if sn_be(0, 4) == 0x52494646
    k = wav_open(0)
  end
  s.u64[SN_KIND] = k
  ret k
endfn

fn snd_open size:i64 -> i64
  s = static SNS
  snd_begin(size)
  base = 0
  ; an ID3 tag may stand in front of any kind of file
  if sn_be(0, 3) == 0x494433
    base = id3_read(0)
    if base >= size
      ret 0
    end
  end
  a = sn_be(base, 4)
  k = 0
  if a == 0x52494646
    k = wav_open(base)
  end
  if a == 0x664c6143
    k = fl_open(base)
  end
  if a == 0x4f676753
    k = ogv_open(base)
  end
  ; an MP4 file says so in its second word
  b = sn_be(base + 4, 4)
  m4 = 0
  if b == 0x66747970
    m4 = 1
  end
  if b == 0x6d6f6f76
    m4 = 1
  end
  if b == 0x6d646174
    m4 = 1
  end
  if b == 0x77696465
    m4 = 1
  end
  if b == 0x66726565
    m4 = 1
  end
  if m4 != 0
    if base == 0
      if mp4_open(size) != 0
        if m4a_open() != 0
          k = SK_M4A
        end
      end
    end
  end
  if k == 0
    if a != 0x52494646
      if a != 0x4f676753
        if m4 == 0
          k = mp3_open(base)
        end
      end
    end
  end
  s.u64[SN_KIND] = k
  s.u64[SN_AT] = 0
  ret k
endfn

fn snd_next -> i64
  k = sn_get(SN_KIND)
  n = 0
  if k == SK_WAV
    n = wav_next()
  end
  if k == SK_FLAC
    n = fl_next()
  end
  if k == SK_MP3
    n = mp3_next()
  end
  if k == SK_OGG
    n = ogv_next()
  end
  if k == SK_M4A
    n = m4a_next()
  end
  ret n
endfn

fn snd_seek f:i64 -> i64
  k = sn_get(SN_KIND)
  if f < 0
    f = 0
  end
  t = sn_get(SN_TOTAL)
  if t > 0
    if f > t
      f = t
    end
  end
  r = 0
  if k == SK_WAV
    r = wav_seek(f)
  end
  if k == SK_FLAC
    r = fl_seek(f)
  end
  if k == SK_MP3
    r = mp3_seek(f)
  end
  if k == SK_OGG
    r = ogv_seek(f)
  end
  if k == SK_M4A
    r = m4a_seek(f)
  end
  ret r
endfn
