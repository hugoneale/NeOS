; media/mp3.p: MPEG audio for media/snd.p: layers 1, 2 and 3 (MP3) of MPEG-1, MPEG-2 and MPEG-2.5, every bitrate including free format,
; joint stereo of both kinds, and the count of frames and the silence to skip that encoders write into the first frame (Xing, Info, LAME),
; so a song is as long as it was before it was packed. Whole numbers only: a sample is kept with 24 bits behind the point.
; The way through a frame follows minimp3 (github.com/lieff/minimp3, public domain, CC0), whose packed Huffman tables are used
; (media/mp3tab.p); the arithmetic here is fixed point where minimp3 uses floating point.
static MPS 512
; bytes: the main data of a frame with what earlier frames left for it at 0, the frame as it stands in the file at 3072
static MPB 8192
static MPRES 512
; four parts of a frame (two granules of two channels), 24 words each
static MPGI 768
; the 576 lines of each channel, 24 bits behind the point; room to put short blocks in order
static MPGR 9216
static MPSCR 4608
; what each channel's transform carries into the next granule, and what the filter bank carries
static MPOV 4608
static MPQMF 7680
static MPLINS 16896
static MPCS 144
static MPT 256
static MPAB 64
static MPMB 24
static MPSZ 32
static MPISCF 48
static MPIST 96
static MPSG 384
; x^(4/3) for the 8207 values a line can take, 16 bits behind the point
static MPPOW 65664
; layers 1 and 2: how the bits of each band are given out, the bits and scale of each band
static MPAL 128
static MPBA 64
static MPSCC 64
static MPSCF 1536
const M_HDR 0
const M_FREE 1
const M_RESV 2
const M_BPOS 3
const M_BLIM 4
const H_CACHE 5
const H_SH 6
const H_PTR 7
const H_END 8
const H_LIM 9
const M3_H 10
const M_NCH 11
; frames still to drop at the start, those to drop at the start of the file, 1 when the length is known exactly
const M_SKIP 12
const M_SKIP0 13
const M_EXACT 14
const M_SPF 15
; how many frames of MPEG audio the file holds, where the first lies, the table of a hundred places and the bytes it counts in
const M_NFR 16
const M_DATA0 17
const M_TOC 18
const M_BYTES 19
const M_FSIZE 20
const M_TOTB 21
const M_STB 22
const M_READY 23
; a part of a frame
const GI_P23 0
const GI_BIG 1
const GI_SFC 2
const GI_GAIN 3
const GI_BT 4
const GI_MIX 5
const GI_NL 6
const GI_NS 7
const GI_TS 8
const GI_RC 11
const GI_SBG 14
const GI_PRE 17
const GI_SCALE 18
const GI_C1 19
const GI_SCFSI 20
const GI_SFB 21
; cosines of 10 to 80 degrees and other constants of the transforms, 24 bits behind the point
const MC_C20 15765426
const MC_C40 12852093
const MC_C80 2913333
const MC_C30 14529495
const MC_C10 16522332
const MC_C70 5738146
const MC_C50 10784187
const MC_R2 11863283
const MC_SQ2 23726566
const MC_T8 3337196
const MC_S8 6420363
const MC_D1 8552951
const MC_D2 9079764
const MC_D3 10088893
const MC_D5 15099095
const MC_D6 21920489
const MC_D7 42998586

; ---- the four bytes every frame starts with ----
fn mh_valid h:i64 -> i64
  if h >> 24 != 0xff
    ret 0
  end
  a = (h >> 16) & 255
  ok = 0
  if a & 0xf0 == 0xf0
    ok = 1
  end
  if a & 0xfe == 0xe2
    ok = 1
  end
  if ok == 0
    ret 0
  end
  if (a >> 1) & 3 == 0
    ret 0
  end
  if (h >> 12) & 15 == 15
    ret 0
  end
  if (h >> 10) & 3 == 3
    ret 0
  end
  ret 1
endfn

fn mh_free h:i64 -> i64
  if (h >> 12) & 15 == 0
    ret 1
  end
  ret 0
endfn

fn mh_same a:i64 b:i64 -> i64
  if mh_valid(b) == 0
    ret 0
  end
  if ((a ^ b) >> 16) & 0xfe != 0
    ret 0
  end
  if ((a ^ b) >> 8) & 0x0c != 0
    ret 0
  end
  if mh_free(a) != mh_free(b)
    ret 0
  end
  ret 1
endfn

fn mh_mpeg1 h:i64 -> i64
  ret (h >> 19) & 1
endfn

fn mh_layer1 h:i64 -> i64
  if (h >> 16) & 6 == 6
    ret 1
  end
  ret 0
endfn

fn mh_kbps h:i64 -> i64
  t = static MPHALF
  ret 2 * t[mh_mpeg1(h) * 45 + (((h >> 17) & 3) - 1) * 15 + ((h >> 12) & 15)]
endfn

fn mh_hz h:i64 -> i64
  k = (h >> 10) & 3
  v = 44100
  if k == 1
    v = 48000
  end
  if k == 2
    v = 32000
  end
  v = v >> (1 - mh_mpeg1(h))
  ret v >> (1 - ((h >> 20) & 1))
endfn

fn mh_samples h:i64 -> i64
  if mh_layer1(h) == 1
    ret 384
  end
  if (h >> 16) & 14 == 2
    ret 576
  end
  ret 1152
endfn

fn mh_bytes h:i64 free:i64 -> i64
  n = mh_samples(h) * mh_kbps(h) * 125 / mh_hz(h)
  if mh_layer1(h) == 1
    n = n & -4
  end
  if n == 0
    ret free
  end
  ret n
endfn

fn mh_pad h:i64 -> i64
  if h & 0x200 == 0
    ret 0
  end
  ret 1 + mh_layer1(h) * 3
endfn

fn mh_mono h:i64 -> i64
  if h & 0xc0 == 0xc0
    ret 1
  end
  ret 0
endfn

; the two channels are stored as sum and difference
fn mh_ms h:i64 -> i64
  if h & 0xe0 == 0x60
    ret 1
  end
  ret 0
endfn

; the high bands are stored once, with a place between left and right
fn mh_ist h:i64 -> i64
  if h & 0xd0 == 0x50
    ret 1
  end
  ret 0
endfn

; ---- bits ----
fn mb_bits n:i64 -> i64
  s = static MPS
  b = static MPB
  pos = s.u64[M_BPOS]
  s.u64[M_BPOS] = pos + n
  if pos + n > s.u64[M_BLIM]
    ret 0
  end
  p = pos >> 3
  a = (b[p] << 24) | (b[p + 1] << 16) | (b[p + 2] << 8) | b[p + 3]
  ret (a >> (32 - (pos & 7) - n)) & ((1 << n) - 1)
endfn

; ---- layer 3 ----
; what the frame says about its parts. The answer is how many bytes of main data lie in earlier frames, or -1 for a damaged frame
fn m3_side -> i64
  s = static MPS
  gi = static MPGI
  h = s.u64[M3_H]
  mono = mh_mono(h)
  mpeg1 = mh_mpeg1(h)
  sr = ((h >> 10) & 3) + (((h >> 19) & 1) + ((h >> 20) & 1)) * 3
  if sr != 0
    sr -= 1
  end
  cnt = 2 - mono
  scfsi = 0
  mdb = 0
  if mpeg1 == 1
    cnt = cnt * 2
    mdb = mb_bits(9)
    scfsi = mb_bits(7 + cnt)
  else
    mdb = mb_bits(8 + cnt) >> cnt
  end
  total = 0
  for g 0 cnt
    o = g * 24
    if mono == 1
      scfsi = scfsi << 4
    end
    v = mb_bits(12)
    total += v
    gi.u64[o + GI_P23] = v
    v = mb_bits(9)
    if v > 288
      ret -1
    end
    gi.u64[o + GI_BIG] = v
    gi.u64[o + GI_GAIN] = mb_bits(8)
    sfc = mb_bits(9 - mpeg1 * 5)
    gi.u64[o + GI_SFC] = sfc
    gi.u64[o + GI_SFB] = sr * 23
    gi.u64[o + GI_NL] = 22
    gi.u64[o + GI_NS] = 0
    gi.u64[o + GI_BT] = 0
    gi.u64[o + GI_MIX] = 0
    tables = 0
    if mb_bits(1) != 0
      bt = mb_bits(2)
      if bt == 0
        ret -1
      end
      mix = mb_bits(1)
      gi.u64[o + GI_BT] = bt
      gi.u64[o + GI_MIX] = mix
      gi.u64[o + GI_RC] = 7
      gi.u64[o + GI_RC + 1] = 255
      gi.u64[o + GI_RC + 2] = 255
      if bt == 2
        scfsi = scfsi & 0x0f0f
        if mix == 0
          gi.u64[o + GI_RC] = 8
          gi.u64[o + GI_SFB] = 184 + sr * 40
          gi.u64[o + GI_NL] = 0
          gi.u64[o + GI_NS] = 39
        else
          gi.u64[o + GI_SFB] = 504 + sr * 40
          gi.u64[o + GI_NL] = 6 + mpeg1 * 2
          gi.u64[o + GI_NS] = 30
        end
      end
      tables = mb_bits(10) << 5
      gi.u64[o + GI_SBG] = mb_bits(3)
      gi.u64[o + GI_SBG + 1] = mb_bits(3)
      gi.u64[o + GI_SBG + 2] = mb_bits(3)
    else
      tables = mb_bits(15)
      gi.u64[o + GI_RC] = mb_bits(4)
      gi.u64[o + GI_RC + 1] = mb_bits(3)
      gi.u64[o + GI_RC + 2] = 255
    end
    gi.u64[o + GI_TS] = tables >> 10
    gi.u64[o + GI_TS + 1] = (tables >> 5) & 31
    gi.u64[o + GI_TS + 2] = tables & 31
    pre = 0
    if mpeg1 == 1
      pre = mb_bits(1)
    else
      if sfc >= 500
        pre = 1
      end
    end
    gi.u64[o + GI_PRE] = pre
    gi.u64[o + GI_SCALE] = mb_bits(1)
    gi.u64[o + GI_C1] = mb_bits(1)
    gi.u64[o + GI_SCFSI] = (scfsi >> 12) & 15
    scfsi = scfsi << 4
  end
  if total + s.u64[M_BPOS] > s.u64[M_BLIM] + mdb * 8
    ret -1
  end
  ret mdb
endfn

; 2^(e4/4) as a factor and a shift for a line of 16 bits behind the point to come out with 24
fn m3_gain e4:i64 -> i64
  q = static MPQU
  sh = 16 - sar(e4, 2)
  if sh > 63
    sh = 63
  end
  if sh < 0
    sh = 0
  end
  ret q.u64[e4 & 3] | (sh << 32)
endfn

; the scale of each band of part g of channel ch: read, and turned into a gain a band
fn m3_scf g:i64 ch:i64
  s = static MPS
  gi = static MPGI
  isc = static MPISCF
  ist = static MPIST
  pt = static MPPART
  sz = static MPSZ
  o = g * 24
  h = s.u64[M3_H]
  nl = gi.u64[o + GI_NL]
  ns = gi.u64[o + GI_NS]
  po = 0
  if ns != 0
    po += 28
  end
  if nl == 0
    po += 28
  end
  shift = gi.u64[o + GI_SCALE] + 1
  scfsi = gi.u64[o + GI_SCFSI]
  sfc = gi.u64[o + GI_SFC]
  if mh_mpeg1(h) == 1
    t = static MPSCFC
    part = t[sfc]
    sz.u64[0] = part >> 2
    sz.u64[1] = part >> 2
    sz.u64[2] = part & 3
    sz.u64[3] = part & 3
  else
    md = static MPMOD
    istf = mh_ist(h) * ch
    sfc = sfc >> istf
    k = istf * 12
    loop
      mp = 1
      for j 0 4
        i = 3 - j
        sz.u64[i] = (sfc / mp) % md[k + i]
        mp = mp * md[k + i]
      end
      sfc -= mp
      k += 4
      if sfc < 0
        break
      end
    end
    po += k
    scfsi = -16
  end
  io = ch * 48
  so = 0
  for i 0 4
    cnt = pt[po + i]
    if cnt == 0
      break
    end
    if scfsi & 8 != 0
      for k 0 cnt
        isc[so + k] = ist[io + k]
      end
    else
      bits = sz.u64[i]
      if bits == 0
        for k 0 cnt
          isc[so + k] = 0
          ist[io + k] = 0
        end
      else
        mx = -1
        if scfsi < 0
          mx = (1 << bits) - 1
        end
        for k 0 cnt
          v = mb_bits(bits)
          isc[so + k] = v
          if v == mx
            v = 255
          end
          ist[io + k] = v
        end
      end
    end
    io += cnt
    so += cnt
    scfsi = scfsi * 2
  end
  isc[so] = 0
  isc[so + 1] = 0
  isc[so + 2] = 0
  if ns != 0
    sh = 3 - shift
    i = 0
    while i < ns
      for k 0 3
        isc[nl + i + k] = (isc[nl + i + k] + (gi.u64[o + GI_SBG + k] << sh)) & 255
      end
      i += 3
    end
  else
    if gi.u64[o + GI_PRE] != 0
      pr = static MPPRE
      for i 0 10
        isc[11 + i] = isc[11 + i] + pr[i]
      end
    end
  end
  ge = gi.u64[o + GI_GAIN] - 214 - mh_ms(h) * 2
  sg = static MPSG
  n = nl + ns
  for i 0 n
    sg.u64[i] = m3_gain(ge - (isc[i] << shift))
  end
endfn

; start reading Huffman codes at the place of the bit reader; they end at bit limit
fn m3_cache limit:i64
  s = static MPS
  b = static MPB
  pos = s.u64[M_BPOS]
  bend = s.u64[M_BLIM] >> 3
  ptr = pos >> 3
  cache = 0
  for k 0 4
    v = 0
    if ptr + k < bend
      v = b[ptr + k]
    end
    cache = (cache << 8) | v
  end
  s.u64[H_CACHE] = (cache << (pos & 7)) & 0xffffffff
  s.u64[H_SH] = (pos & 7) - 8
  s.u64[H_PTR] = ptr + 4
  s.u64[H_END] = bend
  s.u64[H_LIM] = limit
endfn

fn m3_bspos -> i64
  s = static MPS
  ret s.u64[H_PTR] * 8 - 24 + s.u64[H_SH]
endfn

; two lines from Huffman table cb (with lin extra bits for large values) into MPGR at di, scaled by one. 1: the codes have run out
fn m3_pair cb:i64 lin:i64 di:i64 one:i64 -> i64
  s = static MPS
  b = static MPB
  tb = static MPHUF
  gr = static MPGR
  pw = static MPPOW
  cache = s.u64[H_CACHE]
  sh = s.u64[H_SH]
  ptr = s.u64[H_PTR]
  if ptr * 8 - 24 + sh > s.u64[H_LIM]
    ret 1
  end
  w = 5
  leaf = (tb.u16[cb + (cache >> 27)] ^ 0x8000) - 0x8000
  while leaf < 0
    cache = (cache << w) & 0xffffffff
    sh += w
    w = leaf & 7
    leaf = (tb.u16[cb + (cache >> (32 - w)) - sar(leaf, 3)] ^ 0x8000) - 0x8000
  end
  n = leaf >> 8
  cache = (cache << n) & 0xffffffff
  sh += n
  for j 0 2
    lsb = leaf & 15
    if lsb == 15
      if lin != 0
        lsb += cache >> (32 - lin)
        cache = (cache << lin) & 0xffffffff
        sh += lin
        while sh >= 0
          if ptr >= s.u64[H_END]
            break
          end
          cache = cache | (b[ptr] << sh)
          ptr += 1
          sh -= 8
        end
      end
    end
    v = (pw.u64[lsb] * (one & 0xffffffff)) >> (one >> 32)
    if v > 0x100000000
      v = 0x100000000
    end
    if lsb != 0
      if cache >> 31 != 0
        v = 0 - v
      end
      cache = (cache << 1) & 0xffffffff
      sh += 1
    end
    gr.u64[di + j] = v
    leaf = leaf >> 4
  end
  while sh >= 0
    if ptr >= s.u64[H_END]
      break
    end
    cache = cache | (b[ptr] << sh)
    ptr += 1
    sh -= 8
  end
  s.u64[H_CACHE] = cache
  s.u64[H_SH] = sh
  s.u64[H_PTR] = ptr
  ret 0
endfn

; the lines after the large values: fours of 0, 1 and -1, up to the end of the codes
fn m3_count1 c1o:i64 np:i64 si:i64 di:i64 sfo:i64 ch:i64
  s = static MPS
  b = static MPB
  c1 = static MPC1
  sf = static MPSFB
  sg = static MPSG
  gr = static MPGR
  cache = s.u64[H_CACHE]
  sh = s.u64[H_SH]
  ptr = s.u64[H_PTR]
  one = 0
  if si > 0
    g = sg.u64[si - 1]
    one = (65536 * (g & 0xffffffff)) >> (g >> 32)
  end
  loop
    leaf = c1[c1o + (cache >> 28)]
    if leaf & 8 == 0
      leaf = c1[c1o + (leaf >> 3) + (((cache << 4) & 0xffffffff) >> (32 - (leaf & 3)))]
    end
    n = leaf & 7
    cache = (cache << n) & 0xffffffff
    sh += n
    if ptr * 8 - 24 + sh > s.u64[H_LIM]
      break
    end
    if di > ch * 576 + 572
      break
    end
    for half 0 2
      np -= 1
      if np == 0
        np = sf[sfo + si] / 2
        si += 1
        if np == 0
          break
        end
        g = sg.u64[si - 1]
        one = (65536 * (g & 0xffffffff)) >> (g >> 32)
      end
      for j 0 2
        if leaf & (128 >> (half * 2 + j)) != 0
          v = one
          if cache >> 31 != 0
            v = 0 - one
          end
          gr.u64[di + half * 2 + j] = v
          cache = (cache << 1) & 0xffffffff
          sh += 1
        end
      end
    end
    if np == 0
      break
    end
    while sh >= 0
      if ptr >= s.u64[H_END]
        break
      end
      cache = cache | (b[ptr] << sh)
      ptr += 1
      sh -= 8
    end
    di += 4
  end
endfn

; the 576 lines of part g of channel ch
fn m3_huff ch:i64 g:i64 limit:i64
  s = static MPS
  gi = static MPGI
  sf = static MPSFB
  sg = static MPSG
  hx = static MPHIX
  lb = static MPLIN
  m3_cache(limit)
  o = g * 24
  big = gi.u64[o + GI_BIG]
  sfo = gi.u64[o + GI_SFB]
  si = 0
  di = ch * 576
  ireg = 0
  while big > 0
    if m3_bspos() > limit
      break
    end
    tn = gi.u64[o + GI_TS + ireg]
    cnt = gi.u64[o + GI_RC + ireg]
    if ireg < 2
      ireg += 1
    end
    cb = hx.u16[tn]
    lin = lb[tn]
    loop
      np = sf[sfo + si] / 2
      if np == 0
        big = 0
        break
      end
      pairs = imin(big, np)
      one = sg.u64[si]
      si += 1
      for k 0 pairs
        if m3_pair(cb, lin, di, one) != 0
          break
        end
        di += 2
      end
      big -= np
      if big <= 0
        break
      end
      cnt -= 1
      if cnt < 0
        break
      end
    end
  end
  m3_count1(gi.u64[o + GI_C1] * 32, 1 - big, si, di, sfo, ch)
  s.u64[M_BPOS] = limit
endfn

fn m3_midside base:i64 n:i64
  gr = static MPGR
  for i 0 n
    a = gr.u64[base + i]
    b = gr.u64[base + 576 + i]
    gr.u64[base + i] = a + b
    gr.u64[base + 576 + i] = a - b
  end
endfn

fn m3_isband base:i64 n:i64 kl:i64 kr:i64
  gr = static MPGR
  for i 0 n
    a = gr.u64[base + i]
    gr.u64[base + 576 + i] = sar(a * kr, 24)
    gr.u64[base + i] = sar(a * kl, 24)
  end
endfn

; bands the right channel leaves empty are stored once: share them out between left and right
fn m3_istereo g:i64
  s = static MPS
  gi = static MPGI
  sf = static MPSFB
  ist = static MPIST
  gr = static MPGR
  mb = static MPMB
  pan = static MPPAN
  qu = static MPQU
  o = g * 24
  h = s.u64[M3_H]
  sfo = gi.u64[o + GI_SFB]
  nl = gi.u64[o + GI_NL]
  nsfb = nl + gi.u64[o + GI_NS]
  mb.u64[0] = -1
  mb.u64[1] = -1
  mb.u64[2] = -1
  r = 576
  for i 0 nsfb
    w = sf[sfo + i]
    k = 0
    while k < w
      if gr.u64[r + k] | gr.u64[r + k + 1] != 0
        mb.u64[i % 3] = i
        break
      end
      k += 2
    end
    r += w
  end
  blocks = 3
  if gi.u64[o + GI_NS] == 0
    blocks = 1
  end
  if nl != 0
    m = imax(imax(mb.u64[0], mb.u64[1]), mb.u64[2])
    mb.u64[0] = m
    mb.u64[1] = m
    mb.u64[2] = m
  end
  mpeg1 = mh_mpeg1(h)
  for i 0 blocks
    itop = nsfb - blocks + i
    prev = itop - blocks
    if mb.u64[i] >= prev
      ist[48 + itop] = mpeg1 * 3
    else
      ist[48 + itop] = ist[48 + prev]
    end
  end
  msh = gi.u64[o + 24 + GI_SFC] & 1
  maxpos = 64
  if mpeg1 == 1
    maxpos = 7
  end
  ms = (h >> 5) & 1
  left = 0
  for i 0 40
    w = sf[sfo + i]
    if w == 0
      break
    end
    ipos = ist[48 + i]
    did = 0
    if i > mb.u64[i % 3]
      if ipos < maxpos
        kl = 0x1000000
        kr = 0x1000000
        if mpeg1 == 1
          kl = pan.u64[2 * ipos]
          kr = pan.u64[2 * ipos + 1]
        else
          x = ((ipos + 1) >> 1) << msh
          kr = qu.u64[4 + (x & 3)] >> (x >> 2)
          if ipos & 1 != 0
            kl = kr
            kr = 0x1000000
          end
        end
        if ms == 1
          kl = (kl * MC_SQ2) >> 24
          kr = (kr * MC_SQ2) >> 24
        end
        m3_isband(left, w, kl, kr)
        did = 1
      end
    end
    if did == 0
      if ms == 1
        m3_midside(left, w)
      end
    end
    left += w
  end
endfn

; short blocks are stored a window after the other: lay their lines side by side
fn m3_reorder base:i64 so:i64
  gr = static MPGR
  sc = static MPSCR
  sf = static MPSFB
  src = base
  d = 0
  for turn 0 16
    w = sf[so]
    if w == 0
      break
    end
    for i 0 w
      sc.u64[d] = gr.u64[src]
      sc.u64[d + 1] = gr.u64[src + w]
      sc.u64[d + 2] = gr.u64[src + 2 * w]
      d += 3
      src += 1
    end
    so += 3
    src += 2 * w
  end
  for i 0 d
    gr.u64[base + i] = sc.u64[i]
  end
endfn

; take out what one band of the encoder's filter leaked into its neighbour
fn m3_antialias base:i64 nbands:i64
  gr = static MPGR
  aa = static MPAA
  for n 0 nbands
    o = base + n * 18
    for i 0 8
      u = gr.u64[o + 18 + i]
      d = gr.u64[o + 17 - i]
      gr.u64[o + 18 + i] = sar(u * aa.u64[i] - d * aa.u64[8 + i], 24)
      gr.u64[o + 17 - i] = sar(u * aa.u64[8 + i] + d * aa.u64[i], 24)
    end
  end
endfn

fn m3_dct3_9 o:i64
  y = static MPCS
  s0 = y.u64[o]
  s2 = y.u64[o + 2]
  s4 = y.u64[o + 4]
  s6 = y.u64[o + 6]
  s8 = y.u64[o + 8]
  t0 = s0 + sar(s6, 1)
  s0 -= s6
  t4 = sar((s4 + s2) * MC_C20, 24)
  t2 = sar((s8 + s2) * MC_C40, 24)
  s6 = sar((s4 - s8) * MC_C80, 24)
  s4 += s8 - s2
  s2 = s0 - sar(s4, 1)
  y.u64[o + 4] = s4 + s0
  s8 = t0 - t2 + s6
  s0 = t0 - t4 + t2
  s4 = t0 + t4 - s6
  s1 = y.u64[o + 1]
  s3 = y.u64[o + 3]
  s5 = y.u64[o + 5]
  s7 = y.u64[o + 7]
  s3 = sar(s3 * MC_C30, 24)
  t0 = sar((s5 + s1) * MC_C10, 24)
  t4 = sar((s5 - s7) * MC_C70, 24)
  t2 = sar((s1 + s7) * MC_C50, 24)
  s1 = sar((s1 - s5 - s7) * MC_C30, 24)
  s5 = t0 - s3 - t2
  s7 = t4 - s3 - t0
  s3 = t4 + s3 - t2
  y.u64[o] = s4 - s7
  y.u64[o + 1] = s2 + s1
  y.u64[o + 2] = s0 - s3
  y.u64[o + 3] = s8 + s5
  y.u64[o + 5] = s8 - s5
  y.u64[o + 6] = s0 + s3
  y.u64[o + 7] = s2 - s1
  y.u64[o + 8] = s4 + s7
endfn

; long blocks: 18 lines of each of nbands bands become 18 samples of that band; win is where the window starts in MPMW
fn m3_imdct36 base:i64 ov:i64 win:i64 nbands:i64
  gr = static MPGR
  c = static MPCS
  ovl = static MPOV
  tw = static MPTW9
  mw = static MPMW
  for j 0 nbands
    g = base + j * 18
    q = ov + j * 9
    c.u64[0] = 0 - gr.u64[g]
    c.u64[9] = gr.u64[g + 17]
    for i 0 4
      a = gr.u64[g + 4 * i + 1]
      b = gr.u64[g + 4 * i + 2]
      c.u64[17 - 2 * i] = a - b
      c.u64[1 + 2 * i] = a + b
      a = gr.u64[g + 4 * i + 4]
      b = gr.u64[g + 4 * i + 3]
      c.u64[16 - 2 * i] = a - b
      c.u64[2 + 2 * i] = 0 - (a + b)
    end
    m3_dct3_9(0)
    m3_dct3_9(9)
    c.u64[10] = 0 - c.u64[10]
    c.u64[12] = 0 - c.u64[12]
    c.u64[14] = 0 - c.u64[14]
    c.u64[16] = 0 - c.u64[16]
    for i 0 9
      o = ovl.u64[q + i]
      co = c.u64[i]
      si = c.u64[9 + i]
      sum = sar(co * tw.u64[9 + i] + si * tw.u64[i], 24)
      ovl.u64[q + i] = sar(co * tw.u64[i] - si * tw.u64[9 + i], 24)
      gr.u64[g + i] = sar(o * mw.u64[win + i] - sum * mw.u64[win + 9 + i], 24)
      gr.u64[g + 17 - i] = sar(o * mw.u64[win + 9 + i] + sum * mw.u64[win + i], 24)
    end
  end
endfn

; one short window: six lines (every third from x in MPSCR) to gr at d, with what it leaves in MPOV at q
fn m3_imdct12 x:i64 d:i64 q:i64 tod:i64
  sc = static MPSCR
  gr = static MPGR
  ovl = static MPOV
  tw = static MPTW3
  c = static MPCS
  x0 = 0 - sc.u64[x]
  x1 = sc.u64[x + 6] + sc.u64[x + 3]
  x2 = sc.u64[x + 12] + sc.u64[x + 9]
  m1 = sar(x1 * MC_C30, 24)
  a1 = x0 - sar(x2, 1)
  c.u64[1] = x0 + x2
  c.u64[0] = a1 + m1
  c.u64[2] = a1 - m1
  x0 = sc.u64[x + 15]
  x1 = sc.u64[x + 12] - sc.u64[x + 9]
  x2 = sc.u64[x + 6] - sc.u64[x + 3]
  m1 = sar(x1 * MC_C30, 24)
  a1 = x0 - sar(x2, 1)
  c.u64[4] = 0 - (x0 + x2)
  c.u64[3] = a1 + m1
  c.u64[5] = a1 - m1
  for i 0 3
    o = ovl.u64[q + i]
    co = c.u64[i]
    si = c.u64[3 + i]
    sum = sar(co * tw.u64[3 + i] + si * tw.u64[i], 24)
    ovl.u64[q + i] = sar(co * tw.u64[i] - si * tw.u64[3 + i], 24)
    a = sar(o * tw.u64[2 - i] - sum * tw.u64[5 - i], 24)
    b = sar(o * tw.u64[5 - i] + sum * tw.u64[2 - i], 24)
    if tod == 0
      gr.u64[d + i] = a
      gr.u64[d + 5 - i] = b
    else
      ovl.u64[d + i] = a
      ovl.u64[d + 5 - i] = b
    end
  end
endfn

fn m3_imdct_short base:i64 ov:i64 nbands:i64
  gr = static MPGR
  sc = static MPSCR
  ovl = static MPOV
  for n 0 nbands
    g = base + n * 18
    q = ov + n * 9
    for i 0 18
      sc.u64[i] = gr.u64[g + i]
    end
    for i 0 6
      gr.u64[g + i] = ovl.u64[q + i]
    end
    m3_imdct12(0, g + 6, q + 6, 0)
    m3_imdct12(1, g + 12, q + 6, 0)
    m3_imdct12(2, q, q + 6, 1)
  end
endfn

; lines to samples for one channel: the lines at base, what carries over at ov
fn m3_imdct base:i64 ov:i64 bt:i64 nlong:i64
  if nlong != 0
    m3_imdct36(base, ov, 0, nlong)
  end
  if bt == 2
    m3_imdct_short(base + 18 * nlong, ov + 9 * nlong, 32 - nlong)
  else
    w = 0
    if bt == 3
      w = 18
    end
    m3_imdct36(base + 18 * nlong, ov + 9 * nlong, w, 32 - nlong)
  end
  gr = static MPGR
  b = 0
  while b < 32
    o = base + 18 + b * 18
    i = 1
    while i < 18
      gr.u64[o + i] = 0 - gr.u64[o + i]
      i += 2
    end
    b += 2
  end
endfn

; one granule: both channels from codes to 32 bands of 18 samples each
fn m3_granule g:i64 nch:i64
  s = static MPS
  gi = static MPGI
  gr = static MPGR
  h = s.u64[M3_H]
  n = nch * 576
  for i 0 n
    gr.u64[i] = 0
  end
  for ch 0 nch
    o = (g + ch) * 24
    limit = s.u64[M_BPOS] + gi.u64[o + GI_P23]
    m3_scf(g + ch, ch)
    m3_huff(ch, g + ch, limit)
  end
  if nch == 2
    if mh_ist(h) == 1
      m3_istereo(g)
    else
      if mh_ms(h) == 1
        m3_midside(0, 576)
      end
    end
  end
  sr = ((h >> 10) & 3) + (((h >> 19) & 1) + ((h >> 20) & 1)) * 3
  for ch 0 nch
    o = (g + ch) * 24
    aa = 31
    nlong = 0
    if gi.u64[o + GI_MIX] != 0
      nlong = 2
      if sr == 2
        nlong = 4
      end
    end
    if gi.u64[o + GI_NS] != 0
      aa = nlong - 1
      m3_reorder(ch * 576 + nlong * 18, gi.u64[o + GI_SFB] + gi.u64[o + GI_NL])
    end
    if aa > 0
      m3_antialias(ch * 576, aa)
    end
    m3_imdct(ch * 576, ch * 288, gi.u64[o + GI_BT], nlong)
  end
endfn

; ---- the filter bank: 32 bands back to sound ----
fn ms_dct2 base:i64 n:i64
  gr = static MPGR
  t = static MPT
  sec = static MPSEC
  for k 0 n
    y = base + k
    for i 0 8
      x0 = gr.u64[y + i * 18]
      x1 = gr.u64[y + (15 - i) * 18]
      x2 = gr.u64[y + (16 + i) * 18]
      x3 = gr.u64[y + (31 - i) * 18]
      t0 = x0 + x3
      t1 = x1 + x2
      t2 = sar((x1 - x2) * sec.u64[3 * i], 24)
      t3 = sar((x0 - x3) * sec.u64[3 * i + 1], 24)
      t.u64[i] = t0 + t1
      t.u64[8 + i] = sar((t0 - t1) * sec.u64[3 * i + 2], 24)
      t.u64[16 + i] = t3 + t2
      t.u64[24 + i] = sar((t3 - t2) * sec.u64[3 * i + 2], 24)
    end
    for i 0 4
      x = i * 8
      x0 = t.u64[x]
      x1 = t.u64[x + 1]
      x2 = t.u64[x + 2]
      x3 = t.u64[x + 3]
      x4 = t.u64[x + 4]
      x5 = t.u64[x + 5]
      x6 = t.u64[x + 6]
      x7 = t.u64[x + 7]
      xt = x0 - x7
      x0 += x7
      x7 = x1 - x6
      x1 += x6
      x6 = x2 - x5
      x2 += x5
      x5 = x3 - x4
      x3 += x4
      x4 = x0 - x3
      x0 += x3
      x3 = x1 - x2
      x1 += x2
      t.u64[x] = x0 + x1
      t.u64[x + 4] = sar((x0 - x1) * MC_R2, 24)
      x5 = x5 + x6
      x6 = sar((x6 + x7) * MC_R2, 24)
      x7 = x7 + xt
      x3 = sar((x3 + x4) * MC_R2, 24)
      x5 -= sar(x7 * MC_T8, 24)
      x7 += sar(x5 * MC_S8, 24)
      x5 -= sar(x7 * MC_T8, 24)
      x0 = xt - x6
      xt += x6
      t.u64[x + 1] = sar((xt + x7) * MC_D1, 24)
      t.u64[x + 2] = sar((x4 + x3) * MC_D2, 24)
      t.u64[x + 3] = sar((x0 - x5) * MC_D3, 24)
      t.u64[x + 5] = sar((x0 + x5) * MC_D5, 24)
      t.u64[x + 6] = sar((x4 - x3) * MC_D6, 24)
      t.u64[x + 7] = sar((xt - x7) * MC_D7, 24)
    end
    for i 0 7
      gr.u64[y] = t.u64[i]
      gr.u64[y + 18] = t.u64[16 + i] + t.u64[24 + i] + t.u64[24 + i + 1]
      gr.u64[y + 36] = t.u64[8 + i] + t.u64[8 + i + 1]
      gr.u64[y + 54] = t.u64[16 + i + 1] + t.u64[24 + i] + t.u64[24 + i + 1]
      y += 72
    end
    gr.u64[y] = t.u64[7]
    gr.u64[y + 18] = t.u64[23] + t.u64[31]
    gr.u64[y + 36] = t.u64[15]
    gr.u64[y + 54] = t.u64[31]
  end
endfn

fn ms_pcm a:i64 -> i64
  ret clamp(sar(a + 0x800000, 24), -32768, 32767) & 65535
endfn

fn ms_pair pi:i64 nch:i64 z:i64
  l = static MPLINS
  o = static SNPCM
  a = (l.u64[z + 896] - l.u64[z]) * 29
  a += (l.u64[z + 64] + l.u64[z + 832]) * 213
  a += (l.u64[z + 768] - l.u64[z + 128]) * 459
  a += (l.u64[z + 192] + l.u64[z + 704]) * 2037
  a += (l.u64[z + 640] - l.u64[z + 256]) * 5153
  a += (l.u64[z + 320] + l.u64[z + 576]) * 6574
  a += (l.u64[z + 512] - l.u64[z + 384]) * 37489
  a += l.u64[z + 448] * 75038
  o.u16[pi] = ms_pcm(a)
  z += 2
  a = l.u64[z + 896] * 104
  a += l.u64[z + 768] * 1567
  a += l.u64[z + 640] * 9727
  a += l.u64[z + 512] * 64019
  a -= l.u64[z + 384] * 9975
  a -= l.u64[z + 256] * 45
  a += l.u64[z + 128] * 146
  a -= l.u64[z] * 5
  o.u16[pi + 16 * nch] = ms_pcm(a)
endfn

; two time slots of the 32 bands (xl: where the left channel's lie in MPGR) to 64 samples at pi of SNPCM; lo: this pair's place in MPLINS
fn ms_synth xl:i64 pi:i64 nch:i64 lo:i64
  gr = static MPGR
  l = static MPLINS
  win = static MPWIN
  ab = static MPAB
  o = static SNPCM
  xr = xl + 576 * (nch - 1)
  dr = pi + nch - 1
  zl = lo + 960
  l.u64[zl + 60] = gr.u64[xl + 288]
  l.u64[zl + 61] = gr.u64[xr + 288]
  l.u64[zl + 62] = gr.u64[xl]
  l.u64[zl + 63] = gr.u64[xr]
  l.u64[zl + 124] = gr.u64[xl + 289]
  l.u64[zl + 125] = gr.u64[xr + 289]
  l.u64[zl + 126] = gr.u64[xl + 1]
  l.u64[zl + 127] = gr.u64[xr + 1]
  ms_pair(dr, nch, lo + 61)
  ms_pair(dr + 32 * nch, nch, lo + 125)
  ms_pair(pi, nch, lo + 60)
  ms_pair(pi + 32 * nch, nch, lo + 124)
  wi = 0
  for n 0 15
    i = 14 - n
    z = zl + 4 * i
    l.u64[z] = gr.u64[xl + 18 * (31 - i)]
    l.u64[z + 1] = gr.u64[xr + 18 * (31 - i)]
    l.u64[z + 2] = gr.u64[xl + 1 + 18 * (31 - i)]
    l.u64[z + 3] = gr.u64[xr + 1 + 18 * (31 - i)]
    l.u64[z + 64] = gr.u64[xl + 1 + 18 * (1 + i)]
    l.u64[z + 65] = gr.u64[xr + 1 + 18 * (1 + i)]
    l.u64[z - 62] = gr.u64[xl + 18 * (1 + i)]
    l.u64[z - 61] = gr.u64[xr + 18 * (1 + i)]
    for j 0 8
      ab.u64[j] = 0
    end
    for k 0 8
      w0 = win.u64[wi]
      w1 = win.u64[wi + 1]
      wi += 2
      vz = z - k * 64
      vy = z - (15 - k) * 64
      if k & 1 == 0
        for j 0 4
          a = l.u64[vz + j]
          b = l.u64[vy + j]
          ab.u64[4 + j] = ab.u64[4 + j] + a * w1 + b * w0
          ab.u64[j] = ab.u64[j] + a * w0 - b * w1
        end
      else
        for j 0 4
          a = l.u64[vz + j]
          b = l.u64[vy + j]
          ab.u64[4 + j] = ab.u64[4 + j] + a * w1 + b * w0
          ab.u64[j] = ab.u64[j] + b * w1 - a * w0
        end
      end
    end
    o.u16[dr + (15 - i) * nch] = ms_pcm(ab.u64[1])
    o.u16[dr + (17 + i) * nch] = ms_pcm(ab.u64[5])
    o.u16[pi + (15 - i) * nch] = ms_pcm(ab.u64[0])
    o.u16[pi + (17 + i) * nch] = ms_pcm(ab.u64[4])
    o.u16[dr + (47 - i) * nch] = ms_pcm(ab.u64[3])
    o.u16[dr + (49 + i) * nch] = ms_pcm(ab.u64[7])
    o.u16[pi + (47 - i) * nch] = ms_pcm(ab.u64[2])
    o.u16[pi + (49 + i) * nch] = ms_pcm(ab.u64[6])
  end
endfn

; nbands time slots of both channels in MPGR to sound at pi of SNPCM
fn ms_granule nbands:i64 nch:i64 pi:i64
  q = static MPQMF
  l = static MPLINS
  for c 0 nch
    ms_dct2(c * 576, nbands)
  end
  for i 0 960
    l.u64[i] = q.u64[i]
  end
  n = 960 + 64 * nbands
  for i 960 n
    l.u64[i] = 0
  end
  i = 0
  while i < nbands
    ms_synth(i, pi + 32 * nch * i, nch, i * 64)
    i += 2
  end
  o = nbands * 64
  if nch == 1
    i = 0
    while i < 960
      q.u64[i] = l.u64[o + i]
      i += 2
    end
  else
    for i 0 960
      q.u64[i] = l.u64[o + i]
    end
  end
endfn

; ---- layers 1 and 2 ----
fn l12_info
  s = static MPS
  al = static MPAL
  ba = static MPBA
  sc = static MPSCC
  scf = static MPSCF
  bact = static MPBACT
  h = s.u64[M3_H]
  mode = (h >> 6) & 3
  stb = 32
  if mode == 3
    stb = 0
  end
  if mode == 1
    stb = (((h >> 4) & 3) << 2) + 4
  end
  nb = 32
  row = 0
  if mh_layer1(h) == 0
    if mh_mpeg1(h) == 0
      row = 4
      nb = 30
    else
      sri = (h >> 10) & 3
      kbps = mh_kbps(h)
      if mode != 3
        kbps = kbps >> 1
      end
      if kbps == 0
        kbps = 192
      end
      row = 8
      nb = 27
      if kbps < 56
        row = 12
        nb = 8
        if sri == 2
          nb = 12
        end
      else
        if kbps >= 96
          if sri != 1
            nb = 30
          end
        end
      end
    end
  end
  stb = imin(stb, nb)
  s.u64[M_TOTB] = nb
  s.u64[M_STB] = stb
  k = 0
  bits = 0
  tabo = 0
  for i 0 nb
    if i == k
      e = al.u64[row]
      row += 1
      k += e >> 16
      bits = (e >> 8) & 255
      tabo = e & 255
    end
    v = bact[tabo + mb_bits(bits)]
    ba[2 * i] = v
    if i < stb
      v = bact[tabo + mb_bits(bits)]
    end
    if stb == 0
      v = 0
    end
    ba[2 * i + 1] = v
  end
  n = 2 * nb
  for i 0 n
    v = 6
    if ba[i] != 0
      v = 2
      if mh_layer1(h) == 0
        v = mb_bits(2)
      end
    end
    sc[i] = v
  end
  dq = static MPDQ
  o = 0
  for i 0 n
    a = ba[i]
    mask = 0
    if a != 0
      mask = 4 + ((19 >> sc[i]) & 3)
    end
    v = 0
    for j 0 3
      if mask & (4 >> j) != 0
        b = mb_bits(6)
        v = dq.u64[a * 3 - 6 + b % 3] | ((6 + b / 3) << 32)
      end
      scf.u64[o] = v
      o += 1
    end
  end
  for i stb nb
    ba[2 * i + 1] = 0
  end
endfn

; four groups of gs samples for every band, as the numbers the file holds. The answer is gs * 4
fn l12_dequant base:i64 gs:i64 -> i64
  s = static MPS
  ba = static MPBA
  gr = static MPGR
  n = 2 * s.u64[M_TOTB]
  for j 0 4
    d = base + gs * j
    choff = 576
    for i 0 n
      a = ba[i]
      if a != 0
        if a < 17
          half = (1 << (a - 1)) - 1
          for k 0 gs
            gr.u64[d + k] = mb_bits(a) - half
          end
        else
          m = (2 << (a - 17)) + 1
          code = mb_bits(m + 2 - (m >> 3))
          for k 0 gs
            gr.u64[d + k] = code % m - m / 2
            code = code / m
          end
        end
      end
      d += choff
      choff = 18 - choff
    end
  end
  ret gs * 4
endfn

fn l12_scale igr:i64
  s = static MPS
  gr = static MPGR
  scf = static MPSCF
  nb = s.u64[M_TOTB]
  stb = s.u64[M_STB]
  n = (nb - stb) * 18
  o = stb * 18
  for i 0 n
    gr.u64[576 + o + i] = gr.u64[o + i]
  end
  for i 0 nb
    a = scf.u64[igr + i * 6]
    b = scf.u64[igr + i * 6 + 3]
    d = i * 18
    for k 0 12
      gr.u64[d + k] = sar(gr.u64[d + k] * (a & 0xffffffff), a >> 32)
      gr.u64[d + 576 + k] = sar(gr.u64[d + 576 + k] * (b & 0xffffffff), b >> 32)
    end
  end
endfn

; ---- frames ----
fn mp3_reset
  s = static MPS
  s.u64[M_HDR] = 0
  s.u64[M_FREE] = 0
  s.u64[M_RESV] = 0
  q = static MPQMF
  for i 0 960
    q.u64[i] = 0
  end
  o = static MPOV
  for i 0 576
    o.u64[i] = 0
  end
  t = static MPIST
  for i 0 12
    t.u64[i] = 0
  end
endfn

; 1 when the frame at p is followed by frames like it (up to ten), or by the end
fn mp3_match p:i64 left:i64 fb:i64 -> i64
  h0 = sn_be(p, 4)
  i = 0
  for nm 0 10
    h = sn_be(p + i, 4)
    i += mh_bytes(h, fb) + mh_pad(h)
    ok = 0
    if nm > 0
      ok = 1
    end
    if i + 4 > left
      ret ok
    end
    h = sn_be(p + i, 4)
    if h == 0
      ret ok
    end
    if left - i == 128
      if h >> 8 == 0x544147
        ret ok
      end
    end
    if mh_same(h0, h) == 0
      ret 0
    end
  end
  ret 1
endfn

; the first frame at p or after it and before e: its place (e when there is none); its bytes in M_FSIZE
fn mp3_find p:i64 e:i64 -> i64
  s = static MPS
  start = p
  h = sn_be(p, 3)
  while p + 4 < e
    h = ((h << 8) | sn_u8(p + 3)) & 0xffffffff
    if p + 3 >= sn_get(SN_SIZE)
      ; the end came sooner than was thought (the sound of a film)
      break
    end
    if mh_valid(h) == 1
      left = e - p
      fb = mh_bytes(h, s.u64[M_FREE])
      fp = fb + mh_pad(h)
      if fb == 0
        ; a frame that does not say how long it is: as long as up to the next two that begin like it
        k = 4
        while k < 2304
          if 2 * k + 4 >= left
            break
          end
          if mh_same(h, sn_be(p + k, 4)) == 1
            f2 = k - mh_pad(h)
            nx = f2 + mh_pad(sn_be(p + k, 4))
            if k + nx + 4 <= left
              if mh_same(h, sn_be(p + k + nx, 4)) == 1
                fp = k
                fb = f2
                s.u64[M_FREE] = f2
                break
              end
            end
          end
          k += 1
        end
      end
      ok = 0
      if fb != 0
        if fp <= left
          ok = mp3_match(p, left, fb)
        end
      end
      if p == start
        if fp == left
          ok = 1
        end
      end
      if ok == 1
        s.u64[M_FSIZE] = fp
        ret p
      end
      s.u64[M_FREE] = 0
    end
    p += 1
  end
  s.u64[M_FSIZE] = 0
  ret e
endfn

; the next frame of the file as sound from the start of SNPCM. The answer is its samples a channel, 0 at the end of the file
fn mp3_frame -> i64
  s = static MPS
  b = static MPB
  o = static SNPCM
  p = sn_get(SN_POS)
  e = imin(sn_get(SN_END), sn_get(SN_SIZE))
  if e - p <= 4
    ret 0
  end
  fs = 0
  h = sn_be(p, 4)
  if s.u64[M_HDR] != 0
    if mh_same(s.u64[M_HDR], h) == 1
      fs = mh_bytes(h, s.u64[M_FREE]) + mh_pad(h)
      if fs != e - p
        if p + fs + 4 > e
          fs = 0
        else
          if mh_same(h, sn_be(p + fs, 4)) == 0
            fs = 0
          end
        end
      end
    end
  end
  if fs == 0
    mp3_reset()
    ; the end may have become known by looking ahead (the sound of a film)
    e = imin(e, sn_get(SN_SIZE))
    p = mp3_find(p, e)
    fs = s.u64[M_FSIZE]
    if fs == 0
      sn_set(SN_POS, e)
      ret 0
    end
    if p + fs > e
      sn_set(SN_POS, e)
      ret 0
    end
    h = sn_be(p, 4)
  end
  s.u64[M_HDR] = h
  s.u64[M3_H] = h
  sn_set(SN_POS, p + fs)
  nch = 2 - mh_mono(h)
  spf = mh_samples(h)
  n = spf * nch
  for i 0 n
    o.u16[i] = 0
  end
  if fs > 2400
    mp3_reset()
    ret spf
  end
  for i 0 fs
    b[3072 + i] = sn_u8(p + i)
  end
  for i 0 8
    b[3072 + fs + i] = 0
  end
  s.u64[M_BPOS] = 3076 * 8
  s.u64[M_BLIM] = (3072 + fs) * 8
  if h & 0x10000 == 0
    v = mb_bits(16)
  end
  if (h >> 17) & 3 == 1
    mdb = m3_side()
    if mdb < 0
      mp3_reset()
      ret spf
    end
    if s.u64[M_BPOS] > s.u64[M_BLIM]
      mp3_reset()
      ret spf
    end
    ; the main data: what earlier frames kept for this one, then this frame's own
    r = static MPRES
    fbytes = (s.u64[M_BLIM] - s.u64[M_BPOS]) / 8
    src = s.u64[M_BPOS] / 8
    resv = s.u64[M_RESV]
    have = imin(resv, mdb)
    from = imax(0, resv - mdb)
    for i 0 have
      b[i] = r[from + i]
    end
    for i 0 fbytes
      b[have + i] = b[src + i]
    end
    for i 0 8
      b[have + fbytes + i] = 0
    end
    s.u64[M_BPOS] = 0
    s.u64[M_BLIM] = (have + fbytes) * 8
    if resv >= mdb
      grs = 1 + mh_mpeg1(h)
      for g 0 grs
        m3_granule(g * nch, nch)
        ms_granule(18, nch, g * 576 * nch)
      end
    end
    pos = (s.u64[M_BPOS] + 7) / 8
    left = s.u64[M_BLIM] / 8 - pos
    if left > 511
      pos += left - 511
      left = 511
    end
    if left < 0
      left = 0
    end
    for i 0 left
      r[i] = b[pos + i]
    end
    s.u64[M_RESV] = left
  else
    gr = static MPGR
    l12_info()
    for i 0 1152
      gr.u64[i] = 0
    end
    gs = 3
    if mh_layer1(h) == 1
      gs = 1
    end
    i = 0
    pi = 0
    for igr 0 3
      i += l12_dequant(i, gs)
      if i == 12
        i = 0
        l12_scale(igr)
        ms_granule(12, nch, pi)
        for k 0 1152
          gr.u64[k] = 0
        end
        pi += 384 * nch
      end
      if s.u64[M_BPOS] > s.u64[M_BLIM]
        mp3_reset()
        for k 0 n
          o.u16[k] = 0
        end
        ret spf
      end
    end
  end
  ret spf
endfn

fn mp3_next -> i64
  s = static MPS
  o = static SNPCM
  for turn 0 64
    n = mp3_frame()
    if n == 0
      ret 0
    end
    nch = sn_get(SN_CHN)
    skip = s.u64[M_SKIP]
    if skip > 0
      d = imin(skip, n)
      s.u64[M_SKIP] = skip - d
      n -= d
      k = n * nch
      for i 0 k
        o.u16[i] = o.u16[i + d * nch]
      end
    end
    if n > 0
      at = sn_get(SN_AT)
      if s.u64[M_EXACT] == 1
        if at + n > sn_get(SN_TOTAL)
          n = sn_get(SN_TOTAL) - at
          if n <= 0
            sn_set(SN_POS, sn_get(SN_END))
            ret 0
          end
        end
      end
      sn_set(SN_AT, at + n)
      ret n
    end
  end
  ret 0
endfn

fn mp3_seek f:i64 -> i64
  s = static MPS
  spf = s.u64[M_SPF]
  skip0 = s.u64[M_SKIP0]
  data = s.u64[M_DATA0]
  e = sn_get(SN_END)
  k = (f + skip0) / spf
  ; six frames earlier: a frame takes bytes from up to three before it and half its sound from the one before, and the place is found to a frame
  k2 = imax(0, k - 6)
  nfr = imax(1, s.u64[M_NFR])
  p = data
  if k2 > 0
    p = data + (e - data) * k2 / nfr
    toc = s.u64[M_TOC]
    if toc != 0
      x = k2 * 100 * 256 / nfr
      i = imin(x >> 8, 99)
      a = sn_u8(toc + i)
      b = 256
      if i < 99
        b = sn_u8(toc + i + 1)
      end
      p = data + (a * 256 + (b - a) * (x & 255)) * s.u64[M_BYTES] / 65536
    end
    if p >= e
      p = e
    end
  end
  mp3_reset()
  sn_set(SN_OVR, 0)
  ; which frame this is: frames of one bitrate are as far apart as each other, so the place says it; with a changing bitrate it is a guess
  if k2 > 0
    p = mp3_find(p, e)
    k2 = ((p - data) * nfr + (e - data) / 2) / (e - data)
  end
  sn_set(SN_POS, p)
  s.u64[M_HDR] = 0
  for turn 0 8
    if k2 >= k
      break
    end
    v = mp3_frame()
    k2 += 1
  end
  at = k2 * spf - skip0
  s.u64[M_SKIP] = 0
  if at < 0
    s.u64[M_SKIP] = 0 - at
    at = 0
  end
  sn_set(SN_AT, at)
  ret at
endfn

; x^(4/3) with 16 bits behind the point: x times its cube root
fn mp3_pow
  pw = static MPPOW
  for x 0 8207
    v = x << 48
    r = 0
    b = 1 << 20
    while b != 0
      t = r | b
      if t * t * t <= v
        r = t
      end
      b = b >> 1
    end
    pw.u64[x] = x * r
  end
endfn

fn mp3_open base:i64 -> i64
  s = static MPS
  if s.u64[M_READY] == 0
    mp3_tables()
    mp3_pow()
    al = static MPAL
    al.u64[0] = 76 | (4 << 8) | (32 << 16)
    al.u64[4] = 60 | (4 << 8) | (4 << 16)
    al.u64[5] = 44 | (3 << 8) | (7 << 16)
    al.u64[6] = 44 | (2 << 8) | (19 << 16)
    al.u64[8] = 0 | (4 << 8) | (3 << 16)
    al.u64[9] = 16 | (4 << 8) | (8 << 16)
    al.u64[10] = 32 | (3 << 8) | (12 << 16)
    al.u64[11] = 40 | (2 << 8) | (7 << 16)
    al.u64[12] = 44 | (4 << 8) | (2 << 16)
    al.u64[13] = 44 | (3 << 8) | (10 << 16)
  end
  for i 0 24
    s.u64[i] = 0
  end
  s.u64[M_READY] = 1
  mp3_reset()
  size = sn_get(SN_SIZE)
  e = size
  ; the old kind of tag: the last 128 bytes
  if size > 0x8000000000
    ; a sound whose end is not known yet (the sound of a film): nothing to look for there
    size = 0
  end
  if size > 128
    if sn_be(size - 128, 3) == 0x544147
      e = size - 128
      if sn_get(SN_TLEN) == 0
        sn_tag_put(0, e + 3, 30, 0)
      end
      if sn_get(SN_TLEN + 1) == 0
        sn_tag_put(1, e + 33, 30, 0)
      end
      if sn_get(SN_TLEN + 2) == 0
        sn_tag_put(2, e + 63, 30, 0)
      end
    end
  end
  ; a file that is MPEG audio has a frame near its start
  p = mp3_find(base, imin(e, base + 262144))
  fs = s.u64[M_FSIZE]
  if fs == 0
    ret 0
  end
  h = sn_be(p, 4)
  nch = 2 - mh_mono(h)
  spf = mh_samples(h)
  hz = mh_hz(h)
  s.u64[M_SPF] = spf
  sn_set(SN_RATE, hz)
  sn_set(SN_BITS, 16)
  sn_layout(nch, 0)
  sn_set(SN_END, e)
  data = p
  nfr = 0
  if (h >> 17) & 3 == 1
    ; the first frame of many files holds no sound but a note from the encoder
    x = p + 4 + 17
    if mh_mpeg1(h) == 1
      if nch == 2
        x = p + 4 + 32
      end
    else
      if nch == 1
        x = p + 4 + 9
      end
    end
    id = sn_be(x, 4)
    note = 0
    if id == 0x58696e67
      note = 1
    end
    if id == 0x496e666f
      note = 1
    end
    if note == 1
      flags = sn_be(x + 4, 4)
      q = x + 8
      if flags & 1 != 0
        nfr = sn_be(q, 4)
        q += 4
      end
      if flags & 2 != 0
        s.u64[M_BYTES] = sn_be(q, 4)
        q += 4
      end
      if flags & 4 != 0
        s.u64[M_TOC] = q
        q += 100
      end
      if flags & 8 != 0
        q += 4
      end
      data = p + fs
      ; how much silence the encoder put in front and behind
      pads = sn_be(q + 21, 3)
      if pads != 0
        if nfr != 0
          s.u64[M_SKIP0] = (pads >> 12) + 529
          s.u64[M_EXACT] = 1
          sn_set(SN_TOTAL, imax(0, nfr * spf - (pads >> 12) - (pads & 4095)))
        end
      end
    end
  end
  if nfr == 0
    kb = mh_kbps(h)
    if kb != 0
      sn_set(SN_TOTAL, (e - data) * hz / (kb * 125))
      nfr = sn_get(SN_TOTAL) / spf
    end
  else
    if s.u64[M_EXACT] == 0
      sn_set(SN_TOTAL, nfr * spf)
    end
  end
  s.u64[M_NFR] = nfr
  s.u64[M_DATA0] = data
  s.u64[M_SKIP] = s.u64[M_SKIP0]
  sn_set(SN_DATA, data)
  sn_set(SN_POS, data)
  sn_set(SN_OVR, 0)
  ret SK_MP3
endfn
