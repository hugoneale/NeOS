; media/aac.p: AAC sound (ISO/IEC 14496-3, the kind called AAC-LC, which is what films and songs in MP4 files hold), for media/snd.p.
; Whole numbers only: spectral values carry 10 fractional bits, sines and windows 20. Up to eight channels are worked out and folded to
; two. A block is 1024 frames. What is not read: the main and long-term prediction kinds, blocks of 960, and the upper half of the
; spectrum that HE-AAC adds (such a file plays with what its AAC-LC core holds).
; Every band, every section and every code is checked against the tables and against the end of the block, so a damaged block is
; silence and never a fault.
;   aac_config(off, n)   the settings (AudioSpecificConfig) lie at off in the file: 1 when this reads such sound
;   aac_block(off, n)    work out the block at off: 1024 frames for each channel wait in AAOUT (0 when the block is damaged)
;   m4a_open, m4a_next, m4a_seek: a song or a film's sound in an MP4 file (media/mp4.p)
static AAS 512
static AAI 32768
static AAQ 8192
static AASPEC 16384
static AAOV 65536
static AAOUT 65536
static AAIQ 65536
static AAFR 4096
static AAFI 4096
static AAU 8192
static AAY 16384
static AAROOT 16384
static AAPREL 8192
static AAPRES 1024
static AAW 18432
static AAREV 2048
static AASEED 4096
static AALPC 256
const AAK_BP 0
const AAK_BEND 1
const AAK_CACHE 2
const AAK_CN 3
const AAK_ERR 4
const AAK_INIT 5
const AAK_SFI 6
const AAK_RATE 7
const AAK_CHCFG 8
const AAK_NEXT 9       ; the sample of the track that comes next
const AAK_DROP 10      ; frames to leave out before the next that are given
const AAK_RND 11
const AAK_NCH 12       ; channels in the block worked out last
const AAK_LFE 13       ; which of them are deep bass
const AAK_POS 14       ; frames given so far
const AAK_SKIP 15      ; frames at the start of the track that are not sound
const AAK_PSHAPE 16    ; the window shape of each channel's block before (8)
; a channel of the element being read: 2048 numbers
const AAC_WSEQ 0
const AAC_SHAPE 1
const AAC_MAXSFB 2
const AAC_NWIN 3
const AAC_NGRP 4
const AAC_GG 5
const AAC_TNS 6
const AAC_PULSE 7
const AAC_NSWB 8
const AAC_PSTART 9
const AAC_PN 10
const AAC_GLEN 16
const AAC_CB 32
const AAC_SF 544
const AAC_MS 1056
const AAC_POFF 1568
const AAC_PAMP 1572
const AAC_NF 1600
const AAC_FILT 1608

fn aa_g i:i64 -> i64
  s = static AAS
  ret s.u64[i]
endfn

; ---------------------------------------------------------------- bits
fn aa_start off:i64 n:i64
  s = static AAS
  s.u64[AAK_BP] = off
  s.u64[AAK_BEND] = off + n
  s.u64[AAK_CACHE] = 0
  s.u64[AAK_CN] = 0
  s.u64[AAK_ERR] = 0
endfn

fn aa_bits n:i64 -> i64
  s = static AAS
  cn = s.u64[AAK_CN]
  c = s.u64[AAK_CACHE]
  if cn < n
    p = s.u64[AAK_BP]
    e = s.u64[AAK_BEND]
    while cn <= 48
      b = 0
      if p < e
        b = sn_u8(p)
      end
      p += 1
      c = ((c << 8) | b) & 0xffffffffffffff
      cn += 8
    end
    s.u64[AAK_BP] = p
    s.u64[AAK_CACHE] = c
  end
  cn -= n
  s.u64[AAK_CN] = cn
  ret (c >> cn) & ((1 << n) - 1)
endfn

; 1 when more was read than the block holds
fn aa_over -> i64
  s = static AAS
  if s.u64[AAK_ERR] != 0
    ret 1
  end
  if s.u64[AAK_BP] * 8 - s.u64[AAK_CN] > s.u64[AAK_BEND] * 8
    ret 1
  end
  ret 0
endfn

fn aa_fail -> i64
  s = static AAS
  s.u64[AAK_ERR] = 1
  ret 0 - 1
endfn

; the next code of a book (0 the scale factors, 1 to 11 the spectral books): its value, -1 when there is no such code
fn aa_huff book:i64 -> i64
  t = static AAHT
  r = static AAHR
  node = r.u16[book]
  for i 0 20
    v = t.u16[node * 2 + aa_bits(1)]
    if v >= 0x8000
      ret v & 0x7fff
    end
    if v == 0
      ret aa_fail()
    end
    node = v
  end
  ret aa_fail()
endfn

; ---------------------------------------------------------------- the tables that are worked out
; sin(pi * num / den) with 30 fractional bits, for 0 <= 2 * num <= den
fn aa_sin num:i64 den:i64 -> i64
  x = 3373259426 * num / den
  x2 = (x * x) >> 30
  t = 1073741824
  t = 1073741824 - ((x2 * t) >> 30) / 210
  t = 1073741824 - ((x2 * t) >> 30) / 156
  t = 1073741824 - ((x2 * t) >> 30) / 110
  t = 1073741824 - ((x2 * t) >> 30) / 72
  t = 1073741824 - ((x2 * t) >> 30) / 42
  t = 1073741824 - ((x2 * t) >> 30) / 20
  t = 1073741824 - ((x2 * t) >> 30) / 6
  ret (x * t) >> 30
endfn

fn aa_init
  s = static AAS
  if s.u64[AAK_INIT] != 0
    ret
  end
  s.u64[AAK_INIT] = 1
  aac_tables()
  ; |q|^(4/3) with 16 fractional bits: q times its cube root
  q = static AAIQ
  for i 0 8192
    lo = 0
    hi = 2097152
    x = i << 48
    while lo < hi
      m = (lo + hi + 1) / 2
      if m * m * m <= x
        lo = m
      else
        hi = m - 1
      end
    end
    q.u64[i] = i * lo
  end
  ; cos and sin of pi * i / 1024, 20 fractional bits
  r = static AAROOT
  for i 0 513
    r.u64[i * 2] = aa_sin(1024 - 2 * i, 2048) >> 10
    r.u64[i * 2 + 1] = aa_sin(i, 1024) >> 10
  end
  for i 513 1024
    r.u64[i * 2] = 0 - r.u64[(1024 - i) * 2]
    r.u64[i * 2 + 1] = r.u64[(1024 - i) * 2 + 1]
  end
  ; cos and sin of pi * (4j + 1) / (4M) for the long and the short transform
  p = static AAPREL
  for j 0 512
    p.u64[j * 2] = aa_sin(4096 - 2 * (4 * j + 1), 8192) >> 10
    p.u64[j * 2 + 1] = aa_sin(4 * j + 1, 4096) >> 10
  end
  p = static AAPRES
  for j 0 64
    p.u64[j * 2] = aa_sin(512 - 2 * (4 * j + 1), 1024) >> 10
    p.u64[j * 2 + 1] = aa_sin(4 * j + 1, 512) >> 10
  end
  ; the windows, rising: the sine ones, then the Kaiser-Bessel ones; each long (1024) then short (128)
  w = static AAW
  k = static AAKBD
  for n 0 1024
    w.u64[n] = aa_sin(2 * n + 1, 4096) >> 10
  end
  for n 0 128
    w.u64[1024 + n] = aa_sin(2 * n + 1, 512) >> 10
  end
  for n 0 1152
    w.u64[1152 + n] = k.u32[n] >> 10
  end
  ; the order the transform takes its numbers in: 512 of them, then 64
  v = static AAREV
  for i 0 512
    x = 0
    for b 0 9
      x = (x << 1) | ((i >> b) & 1)
    end
    v.u16[i] = x
  end
  for i 0 64
    x = 0
    for b 0 6
      x = (x << 1) | ((i >> b) & 1)
    end
    v.u16[512 + i] = x
  end
endfn

; 2^(e/4) with 20 fractional bits, for e from -128 to 96
fn aa_pow e:i64 -> i64
  qu = static AAQU
  e = clamp(e, 0 - 128, 96)
  k = (e + 128) & 3
  sh = ((e + 128) >> 2) - 32
  m = qu.u64[k]
  if sh >= 10
    ret m << (sh - 10)
  end
  ret m >> (10 - sh)
endfn

; ---------------------------------------------------------------- the transform
; M numbers at AASPEC + so become 2M at AAY: the inverse MDCT, by way of a transform of M/2 complex numbers
fn aa_imdct so:i64 m:i64
  sp = static AASPEC
  fr = static AAFR
  fi = static AAFI
  u = static AAU
  y = static AAY
  rt = static AAROOT
  rv = static AAREV
  pre = static AAPREL
  ro = 0
  if m == 128
    pre = static AAPRES
    ro = 512
  end
  h = m / 2
  for j 0 h
    a = sp.u64[so + 2 * j]
    b = sp.u64[so + m - 1 - 2 * j]
    c = pre.u64[j * 2]
    d = pre.u64[j * 2 + 1]
    k = rv.u16[ro + j]
    fr.u64[k] = sar(a * c + b * d, 20)
    fi.u64[k] = sar(b * c - a * d, 20)
  end
  n = 2
  while n <= h
    half = n / 2
    step = 2048 / n
    i = 0
    while i < h
      for k 0 half
        c = rt.u64[k * step * 2]
        d = rt.u64[k * step * 2 + 1]
        p = i + k
        q = p + half
        xr = fr.u64[q]
        xi = fi.u64[q]
        tr = sar(xr * c + xi * d, 20)
        ti = sar(xi * c - xr * d, 20)
        ar = fr.u64[p]
        ai = fi.u64[p]
        fr.u64[q] = ar - tr
        fi.u64[q] = ai - ti
        fr.u64[p] = ar + tr
        fi.u64[p] = ai + ti
      end
      i += n
    end
    n = n * 2
  end
  step = 1024 / m
  sh = 10
  if m == 128
    sh = 7
  end
  rnd = 1 << (sh + 19)
  for j 0 h
    c = rt.u64[j * step * 2]
    d = rt.u64[j * step * 2 + 1]
    xr = fr.u64[j]
    xi = fi.u64[j]
    u.u64[2 * j] = sar(xr * c + xi * d + rnd, (20 + sh))
    u.u64[m - 1 - 2 * j] = 0 - (sar(xi * c - xr * d + rnd, (20 + sh)))
  end
  for n 0 h
    y.u64[n] = u.u64[n + h]
    y.u64[3 * h + n] = 0 - u.u64[n]
  end
  for n 0 m
    y.u64[h + n] = 0 - u.u64[m - 1 - n]
  end
endfn

; ---------------------------------------------------------------- a channel of an element
fn aa_i c:i64 k:i64 -> i64
  t = static AAI
  ret t.u64[c * 2048 + k]
endfn

fn aa_is c:i64 k:i64 v:i64
  t = static AAI
  t.u64[c * 2048 + k] = v
endfn

; where band i of channel c begins
fn aa_swb c:i64 i:i64 -> i64
  s = static AAS
  if aa_i(c, AAC_WSEQ) == 2
    t = static AASWS
    ret t.u16[s.u64[AAK_SFI] * 32 + i]
  end
  t = static AASWL
  ret t.u16[s.u64[AAK_SFI] * 64 + i]
endfn

fn aa_ics_info c:i64 -> i64
  s = static AAS
  x = aa_bits(1)
  seq = aa_bits(2)
  aa_is(c, AAC_WSEQ, seq)
  aa_is(c, AAC_SHAPE, aa_bits(1))
  nswb = 0
  if seq == 2
    t = static AANS
    nswb = t[s.u64[AAK_SFI]]
    aa_is(c, AAC_MAXSFB, aa_bits(4))
    gr = aa_bits(7)
    ng = 1
    aa_is(c, AAC_GLEN, 1)
    for i 0 7
      if gr & (64 >> i) != 0
        aa_is(c, AAC_GLEN + ng - 1, aa_i(c, AAC_GLEN + ng - 1) + 1)
      else
        ng += 1
        aa_is(c, AAC_GLEN + ng - 1, 1)
      end
    end
    aa_is(c, AAC_NGRP, ng)
    aa_is(c, AAC_NWIN, 8)
  else
    t = static AANL
    nswb = t[s.u64[AAK_SFI]]
    aa_is(c, AAC_MAXSFB, aa_bits(6))
    if aa_bits(1) != 0
      ret aa_fail()
    end
    aa_is(c, AAC_NGRP, 1)
    aa_is(c, AAC_GLEN, 1)
    aa_is(c, AAC_NWIN, 1)
  end
  aa_is(c, AAC_NSWB, nswb)
  if aa_i(c, AAC_MAXSFB) > nswb
    ret aa_fail()
  end
  ret 0
endfn

; an escape of book 11: a run of ones says how many bits the number has
fn aa_esc -> i64
  n = 4
  for i 0 16
    if aa_bits(1) == 0
      break
    end
    n += 1
  end
  if n > 12
    ret aa_fail()
  end
  ret (1 << n) + aa_bits(n)
endfn

; n spectral values of book cb into AAQ from p on
fn aa_spec cb:i64 p:i64 n:i64 -> i64
  q = static AAQ
  if p + n > 1024
    ret aa_fail()
  end
  i = 0
  if cb <= 4
    while i < n
      x = aa_huff(cb)
      if x < 0
        ret 0 - 1
      end
      a = x / 27
      b = (x / 9) % 3
      c = (x / 3) % 3
      d = x % 3
      if cb <= 2
        a -= 1
        b -= 1
        c -= 1
        d -= 1
      else
        if a != 0
          if aa_bits(1) != 0
            a = 0 - a
          end
        end
        if b != 0
          if aa_bits(1) != 0
            b = 0 - b
          end
        end
        if c != 0
          if aa_bits(1) != 0
            c = 0 - c
          end
        end
        if d != 0
          if aa_bits(1) != 0
            d = 0 - d
          end
        end
      end
      q.u64[p + i] = a
      q.u64[p + i + 1] = b
      q.u64[p + i + 2] = c
      q.u64[p + i + 3] = d
      i += 4
    end
    ret 0
  end
  md = 9
  if cb >= 7
    md = 8
  end
  if cb >= 9
    md = 13
  end
  if cb == 11
    md = 17
  end
  while i < n
    x = aa_huff(cb)
    if x < 0
      ret 0 - 1
    end
    a = x / md
    b = x % md
    if cb <= 6
      a -= 4
      b -= 4
    else
      sa = 0
      sb = 0
      if a != 0
        sa = aa_bits(1)
      end
      if b != 0
        sb = aa_bits(1)
      end
      if cb == 11
        if a == 16
          a = aa_esc()
          if a < 0
            ret 0 - 1
          end
        end
        if b == 16
          b = aa_esc()
          if b < 0
            ret 0 - 1
          end
        end
      end
      if sa != 0
        a = 0 - a
      end
      if sb != 0
        b = 0 - b
      end
    end
    q.u64[p + i] = a
    q.u64[p + i + 1] = b
    i += 2
  end
  ret 0
endfn

; the quantised values of channel c become its spectrum. pair: it is the second channel of a pair whose noise may be the first's
fn aa_dequant c:i64 pair:i64
  s = static AAS
  q = static AAQ
  iq = static AAIQ
  sp = static AASPEC
  sd = static AASEED
  short = 0
  if aa_i(c, AAC_WSEQ) == 2
    short = 1
  end
  ng = aa_i(c, AAC_NGRP)
  ms = aa_i(c, AAC_MAXSFB)
  so = c * 1024
  for i 0 1024
    sp.u64[so + i] = 0
  end
  wb = 0
  for g 0 ng
    gl = aa_i(c, AAC_GLEN + g)
    for b 0 ms
      cb = aa_i(c, AAC_CB + g * 64 + b)
      o0 = aa_swb(c, b)
      n = aa_swb(c, b + 1) - o0
      sf = aa_i(c, AAC_SF + g * 64 + b)
      if cb == 13
        ; noise of the energy the scale factor says
        gn = aa_pow(sf) >> 8
        for w 0 gl
          p = o0
          if short != 0
            p = (wb + w) * 128 + o0
          end
          seed = s.u64[AAK_RND]
          corr = 0
          if pair != 0
            if aa_i(0, AAC_CB + g * 64 + b) == 13
              if aa_i(0, AAC_MS + g * 64 + b) != 0
                corr = 1
                seed = sd.u64[((g * 64 + b) * 8 + w) & 511]
              end
            end
          else
            sd.u64[((g * 64 + b) * 8 + w) & 511] = seed
          end
          e = 0
          x = seed
          for i 0 n
            x = (x * 1664525 + 1013904223) & 0xffffffff
            r = ((x >> 16) & 0xffff) - 32768
            e += r * r
          end
          if corr == 0
            s.u64[AAK_RND] = x
          end
          ; the root of the energy
          lo = 1
          hi = 4194304
          while lo < hi
            m = (lo + hi + 1) / 2
            if m * m <= e
              lo = m
            else
              hi = m - 1
            end
          end
          x = seed
          for i 0 n
            x = (x * 1664525 + 1013904223) & 0xffffffff
            r = ((x >> 16) & 0xffff) - 32768
            sp.u64[so + p + i] = sar(r * gn / lo, 2)
          end
        end
      end
      if cb >= 1
        if cb <= 11
          e = sf - 100
          qu = static AAQU
          m = qu.u64[e & 3] >> 10
          sh = 26 - sar(e, 2)
          for w 0 gl
            p = o0
            if short != 0
              p = (wb + w) * 128 + o0
            end
            for i 0 n
              v = q.u64[p + i]
              if v != 0
                neg = 0
                if v < 0
                  neg = 1
                  v = 0 - v
                end
                x = iq.u64[v & 8191] * m
                if sh >= 0
                  if sh > 62
                    x = 0
                  else
                    x = (x + ((1 << sh) >> 1)) >> sh
                  end
                else
                  x = x << imin(0 - sh, 8)
                end
                x = imin(x, 274877906944)
                if neg != 0
                  x = 0 - x
                end
                sp.u64[so + p + i] = x
              end
            end
          end
        end
      end
    end
    wb += gl
  end
endfn

; one channel: what its bands hold. cw: its windows were said before, for both channels of a pair
fn aa_ics c:i64 cw:i64 -> i64
  s = static AAS
  q = static AAQ
  tc = static AATNC
  gg = aa_bits(8)
  aa_is(c, AAC_GG, gg)
  if cw == 0
    if aa_ics_info(c) < 0
      ret 0 - 1
    end
  end
  short = 0
  if aa_i(c, AAC_WSEQ) == 2
    short = 1
  end
  ng = aa_i(c, AAC_NGRP)
  ms = aa_i(c, AAC_MAXSFB)
  nswb = aa_i(c, AAC_NSWB)
  nwin = aa_i(c, AAC_NWIN)
  ; ---- which book each band uses
  sb = 5
  if short != 0
    sb = 3
  end
  esc = (1 << sb) - 1
  for g 0 ng
    k = 0
    for turn 0 128
      if k >= ms
        break
      end
      cb = aa_bits(4)
      if cb == 12
        ret aa_fail()
      end
      l = 0
      for j 0 32
        inc = aa_bits(sb)
        l += inc
        if inc != esc
          break
        end
      end
      if l == 0
        ret aa_fail()
      end
      if k + l > ms
        ret aa_fail()
      end
      for j 0 l
        aa_is(c, AAC_CB + g * 64 + k + j, cb)
      end
      k += l
    end
    if k < ms
      ret aa_fail()
    end
  end
  ; ---- how loud each band is
  sf = gg
  nrg = gg - 90
  isp = 0
  first = 1
  for g 0 ng
    for b 0 ms
      cb = aa_i(c, AAC_CB + g * 64 + b)
      v = 0
      if cb != 0
        if cb >= 14
          x = aa_huff(0)
          if x < 0
            ret 0 - 1
          end
          isp += x - 60
          v = clamp(isp, 0 - 155, 100)
        else
          if cb == 13
            if first != 0
              first = 0
              nrg += aa_bits(9) - 256
            else
              x = aa_huff(0)
              if x < 0
                ret 0 - 1
              end
              nrg += x - 60
            end
            v = clamp(nrg, 0 - 100, 155)
          else
            x = aa_huff(0)
            if x < 0
              ret 0 - 1
            end
            sf += x - 60
            if sf < 0
              ret aa_fail()
            end
            if sf > 255
              ret aa_fail()
            end
            v = sf
          end
        end
      end
      aa_is(c, AAC_SF + g * 64 + b, v)
    end
  end
  ; ---- single large values added afterwards
  pulse = aa_bits(1)
  aa_is(c, AAC_PULSE, pulse)
  if pulse != 0
    if short != 0
      ret aa_fail()
    end
    np = aa_bits(2) + 1
    st = aa_bits(6)
    if st >= nswb
      ret aa_fail()
    end
    aa_is(c, AAC_PN, np)
    aa_is(c, AAC_PSTART, st)
    for i 0 np
      aa_is(c, AAC_POFF + i, aa_bits(5))
      aa_is(c, AAC_PAMP + i, aa_bits(4))
    end
  end
  ; ---- the filters that shape the noise in time
  tns = aa_bits(1)
  aa_is(c, AAC_TNS, tns)
  if tns != 0
    for w 0 nwin
      nf = 0
      if short != 0
        nf = aa_bits(1)
      else
        nf = aa_bits(2)
      end
      aa_is(c, AAC_NF + w, nf)
      if nf != 0
        res = aa_bits(1)
        for f 0 nf
          fo = AAC_FILT + f * 32
          ln = 0
          order = 0
          if short != 0
            fo = AAC_FILT + w * 32
            ln = aa_bits(4)
            order = aa_bits(3)
          else
            ln = aa_bits(6)
            order = aa_bits(5)
          end
          if order > 20
            ret aa_fail()
          end
          aa_is(c, fo, ln)
          aa_is(c, fo + 1, order)
          if order != 0
            aa_is(c, fo + 2, aa_bits(1))
            cmp = aa_bits(1)
            cl = res + 3 - cmp
            ti = (cmp * 2 + res) * 16
            for i 0 order
              aa_is(c, fo + 3 + i, tc.u64[ti + aa_bits(cl)])
            end
          end
        end
      end
    end
  end
  if aa_bits(1) != 0
    ret aa_fail()
  end
  ; ---- the values
  for i 0 1024
    q.u64[i] = 0
  end
  wb = 0
  for g 0 ng
    gl = aa_i(c, AAC_GLEN + g)
    for b 0 ms
      cb = aa_i(c, AAC_CB + g * 64 + b)
      if cb >= 1
        if cb <= 11
          o0 = aa_swb(c, b)
          n = aa_swb(c, b + 1) - o0
          for w 0 gl
            p = o0
            if short != 0
              p = (wb + w) * 128 + o0
            end
            if aa_spec(cb, p, n) < 0
              ret 0 - 1
            end
          end
        end
      end
    end
    wb += gl
  end
  if pulse != 0
    k = aa_swb(c, aa_i(c, AAC_PSTART))
    np = aa_i(c, AAC_PN)
    for i 0 np
      k += aa_i(c, AAC_POFF + i)
      if k >= 1024
        ret aa_fail()
      end
      v = q.u64[k]
      if v > 0
        v += aa_i(c, AAC_PAMP + i)
      else
        v -= aa_i(c, AAC_PAMP + i)
      end
      q.u64[k] = v
    end
  end
  if aa_over() != 0
    ret aa_fail()
  end
  ret 0
endfn

; the two channels of a pair: sum and difference, and bands of which only one channel and a direction were sent
fn aa_stereo msp:i64
  sp = static AASPEC
  short = 0
  if aa_i(0, AAC_WSEQ) == 2
    short = 1
  end
  ng = aa_i(0, AAC_NGRP)
  ms = aa_i(0, AAC_MAXSFB)
  wb = 0
  for g 0 ng
    gl = aa_i(0, AAC_GLEN + g)
    for b 0 ms
      c0 = aa_i(0, AAC_CB + g * 64 + b)
      c1 = aa_i(1, AAC_CB + g * 64 + b)
      used = aa_i(0, AAC_MS + g * 64 + b)
      o0 = aa_swb(0, b)
      n = aa_swb(0, b + 1) - o0
      if c1 >= 14
        gn = aa_pow(0 - aa_i(1, AAC_SF + g * 64 + b))
        if c1 == 14
          gn = 0 - gn
        end
        ; the direction turns round where the band is marked for sum and difference: as ffmpeg reads it, also when all bands are
        if msp != 0
          if used != 0
            gn = 0 - gn
          end
        end
        for w 0 gl
          p = o0
          if short != 0
            p = (wb + w) * 128 + o0
          end
          for i 0 n
            sp.u64[1024 + p + i] = sar(sp.u64[p + i] * gn, 20)
          end
        end
      else
        if used != 0
          if c0 < 13
            if c1 < 13
              for w 0 gl
                p = o0
                if short != 0
                  p = (wb + w) * 128 + o0
                end
                for i 0 n
                  l = sp.u64[p + i]
                  r = sp.u64[1024 + p + i]
                  sp.u64[p + i] = l + r
                  sp.u64[1024 + p + i] = l - r
                end
              end
            end
          end
        end
      end
    end
    wb += gl
  end
endfn

; the filters of channel c run over its spectrum
fn aa_tns c:i64
  s = static AAS
  sp = static AASPEC
  lp = static AALPC
  if aa_i(c, AAC_TNS) == 0
    ret
  end
  short = 0
  t = static AATNL
  if aa_i(c, AAC_WSEQ) == 2
    short = 1
    t = static AATNS
  end
  mm = imin(aa_i(c, AAC_MAXSFB), t[s.u64[AAK_SFI]])
  nwin = aa_i(c, AAC_NWIN)
  so = c * 1024
  for w 0 nwin
    bottom = aa_i(c, AAC_NSWB)
    nf = aa_i(c, AAC_NF + w)
    for f 0 nf
      fo = AAC_FILT + f * 32
      if short != 0
        fo = AAC_FILT + w * 32
      end
      top = bottom
      bottom = imax(top - aa_i(c, fo), 0)
      order = aa_i(c, fo + 1)
      if order != 0
        ; from the reflection coefficients to the filter's, 20 fractional bits
        for i 0 order
          r = sar(0 - aa_i(c, fo + 3 + i), 4)
          lp.u64[i] = r
          hf = (i + 1) / 2
          for j 0 hf
            a = lp.u64[j]
            b = lp.u64[i - 1 - j]
            lp.u64[j] = a + (sar(r * b, 20))
            lp.u64[i - 1 - j] = b + (sar(r * a, 20))
          end
        end
        st = aa_swb(c, imin(bottom, mm))
        en = aa_swb(c, imin(top, mm))
        size = en - st
        if size > 0
          inc = 1
          if aa_i(c, fo + 2) != 0
            inc = 0 - 1
            st = en - 1
          end
          st += w * 128
          for m 0 size
            k = imin(m, order) + 1
            v = sp.u64[so + st]
            for i 1 k
              v -= sar(sp.u64[so + st - i * inc] * lp.u64[i - 1], 20)
            end
            sp.u64[so + st] = clamp(v, 0 - 274877906944, 274877906944)
            st += inc
          end
        end
      end
    end
  end
endfn

; the spectrum of channel c becomes 1024 frames of output channel oc
fn aa_synth c:i64 oc:i64
  s = static AAS
  sp = static AASPEC
  y = static AAY
  ov = static AAOV
  out = static AAOUT
  w = static AAW
  seq = aa_i(c, AAC_WSEQ)
  cur = aa_i(c, AAC_SHAPE) * 1152
  prev = s.u64[AAK_PSHAPE + oc] * 1152
  oo = oc * 1024
  so = c * 1024
  if seq == 2
    for i 0 1024
      out.u64[oo + i] = ov.u64[oo + i]
      ov.u64[oo + i] = 0
    end
    for k 0 8
      aa_imdct(so + k * 128, 128)
      wa = cur + 1024
      if k == 0
        wa = prev + 1024
      end
      base = 448 + k * 128
      for n 0 128
        a = sar(y.u64[n] * w.u64[wa + n], 20)
        b = sar(y.u64[128 + n] * w.u64[cur + 1024 + 127 - n], 20)
        p = base + n
        if p < 1024
          out.u64[oo + p] = out.u64[oo + p] + a
        else
          ov.u64[oo + p - 1024] = ov.u64[oo + p - 1024] + a
        end
        p += 128
        if p < 1024
          out.u64[oo + p] = out.u64[oo + p] + b
        else
          ov.u64[oo + p - 1024] = ov.u64[oo + p - 1024] + b
        end
      end
    end
  else
    aa_imdct(so, 1024)
    for n 0 1024
      a = y.u64[n]
      if seq == 3
        if n < 448
          a = 0
        else
          if n < 576
            a = sar(a * w.u64[prev + 1024 + n - 448], 20)
          end
        end
      else
        a = sar(a * w.u64[prev + n], 20)
      end
      out.u64[oo + n] = ov.u64[oo + n] + a
      b = y.u64[1024 + n]
      if seq == 1
        if n >= 576
          b = 0
        else
          if n >= 448
            b = sar(b * w.u64[cur + 1024 + 127 - (n - 448)], 20)
          end
        end
      else
        b = sar(b * w.u64[cur + 1023 - n], 20)
      end
      ov.u64[oo + n] = b
    end
  end
  s.u64[AAK_PSHAPE + oc] = aa_i(c, AAC_SHAPE)
  for n 0 1024
    out.u64[oo + n] = sar(out.u64[oo + n] + 512, 10)
  end
endfn

; ---------------------------------------------------------------- a block
fn aa_silence
  s = static AAS
  ov = static AAOV
  out = static AAOUT
  for i 0 8192
    ov.u64[i] = 0
    out.u64[i] = 0
  end
endfn

fn aac_block off:i64 n:i64 -> i64
  s = static AAS
  aa_start(off, n)
  nch = 0
  lfe = 0
  bad = 0
  for turn 0 64
    id = aa_bits(3)
    if id == 7
      break
    end
    if id == 0
      if nch >= 8
        bad = 1
        break
      end
      x = aa_bits(4)
      if aa_ics(0, 0) < 0
        bad = 1
        break
      end
      aa_dequant(0, 0)
      aa_tns(0)
      aa_synth(0, nch)
      nch += 1
    end
    if id == 3
      if nch >= 8
        bad = 1
        break
      end
      x = aa_bits(4)
      if aa_ics(0, 0) < 0
        bad = 1
        break
      end
      aa_dequant(0, 0)
      aa_tns(0)
      aa_synth(0, nch)
      lfe = lfe | (1 << nch)
      nch += 1
    end
    if id == 1
      if nch >= 7
        bad = 1
        break
      end
      x = aa_bits(4)
      cw = aa_bits(1)
      msp = 0
      for i 0 512
        aa_is(0, AAC_MS + i, 0)
      end
      if cw != 0
        if aa_ics_info(0) < 0
          bad = 1
          break
        end
        for i 0 48
          aa_is(1, i, aa_i(0, i))
        end
        msp = aa_bits(2)
        if msp == 3
          bad = 1
          break
        end
        ng = aa_i(0, AAC_NGRP)
        ms = aa_i(0, AAC_MAXSFB)
        for g 0 ng
          for b 0 ms
            v = 1
            if msp == 1
              v = aa_bits(1)
            end
            if msp == 0
              v = 0
            end
            aa_is(0, AAC_MS + g * 64 + b, v)
          end
        end
      end
      if aa_ics(0, cw) < 0
        bad = 1
        break
      end
      aa_dequant(0, 0)
      if aa_ics(1, cw) < 0
        bad = 1
        break
      end
      aa_dequant(1, cw)
      if cw != 0
        aa_stereo(msp)
      end
      aa_tns(0)
      aa_tns(1)
      aa_synth(0, nch)
      aa_synth(1, nch + 1)
      nch += 2
    end
    if id == 2
      ; a channel that is mixed into others: not read
      bad = 1
      break
    end
    if id == 4
      x = aa_bits(4)
      al = aa_bits(1)
      cnt = aa_bits(8)
      if cnt == 255
        cnt += aa_bits(8)
      end
      if al != 0
        x = aa_bits(s.u64[AAK_CN] & 7)
      end
      for i 0 cnt
        x = aa_bits(8)
      end
    end
    if id == 5
      ; what the channels are, said in the stream: passed over
      x = aa_bits(10)
      nf = aa_bits(4)
      ns = aa_bits(4)
      nb = aa_bits(4)
      nl = aa_bits(2)
      na = aa_bits(3)
      nc = aa_bits(4)
      if aa_bits(1) != 0
        x = aa_bits(4)
      end
      if aa_bits(1) != 0
        x = aa_bits(4)
      end
      if aa_bits(1) != 0
        x = aa_bits(3)
      end
      k = (nf + ns + nb + nc) * 5 + (nl + na) * 4
      for i 0 k
        x = aa_bits(1)
      end
      x = aa_bits(s.u64[AAK_CN] & 7)
      cnt = aa_bits(8)
      for i 0 cnt
        x = aa_bits(8)
      end
    end
    if id == 6
      cnt = aa_bits(4)
      if cnt == 15
        cnt += aa_bits(8) - 1
      end
      for i 0 cnt
        x = aa_bits(8)
      end
    end
    if aa_over() != 0
      bad = 1
      break
    end
  end
  if nch == 0
    bad = 1
  end
  if bad != 0
    aa_silence()
    ret 0
  end
  s.u64[AAK_NCH] = nch
  s.u64[AAK_LFE] = lfe
  ret 1024
endfn

; the settings: what kind of AAC, the sample rate and the channels
fn aac_config off:i64 n:i64 -> i64
  s = static AAS
  aa_init()
  aa_start(off, n)
  kind = aa_bits(5)
  if kind == 31
    kind = 32 + aa_bits(6)
  end
  sfi = aa_bits(4)
  if sfi == 15
    ; the rate as a number: the table's nearest
    hz = aa_bits(24)
    sfi = 12
    r = static AARATE
    for i 0 12
      if hz * 2 >= r.u32[i] + r.u32[i + 1]
        sfi = i
        break
      end
    end
  end
  ch = aa_bits(4)
  if kind == 5
    x = aa_bits(4)
    if x == 15
      x = aa_bits(24)
    end
    kind = aa_bits(5)
  end
  if kind == 29
    x = aa_bits(4)
    if x == 15
      x = aa_bits(24)
    end
    kind = aa_bits(5)
  end
  if kind != 2
    ret 0
  end
  if sfi > 12
    ret 0
  end
  if aa_bits(1) != 0
    ret 0
  end
  if aa_over() != 0
    ret 0
  end
  r = static AARATE
  s.u64[AAK_SFI] = sfi
  s.u64[AAK_RATE] = r.u32[sfi]
  s.u64[AAK_CHCFG] = ch
  s.u64[AAK_RND] = 0x1f2e3d4c
  for i 0 8
    s.u64[AAK_PSHAPE + i] = 0
  end
  aa_silence()
  ret 1
endfn

; frames f0 up to f1 of the block go to SNPCM from frame at on, folded to one or two channels
fn aa_pcm f0:i64 f1:i64 at:i64 chn:i64
  s = static AAS
  out = static AAOUT
  pcm = static SNPCM
  nch = s.u64[AAK_NCH]
  lfe = s.u64[AAK_LFE]
  for n f0 f1
    l = 0
    r = 0
    if nch == 1
      l = out.u64[n]
      r = l
    end
    if nch == 2
      l = out.u64[n]
      r = out.u64[1024 + n]
    end
    if nch >= 3
      ; the centre first, then pairs from the front to the back; the centre and the pairs behind at 0.7, a single one behind at half
      l = out.u64[1024 + n] * 256 + out.u64[n] * 181
      r = out.u64[2048 + n] * 256 + out.u64[n] * 181
      k = 3
      while k < nch
        if (lfe >> k) & 1 == 0
          two = 0
          if k + 1 < nch
            if (lfe >> (k + 1)) & 1 == 0
              two = 1
            end
          end
          if two != 0
            l += out.u64[k * 1024 + n] * 181
            r += out.u64[(k + 1) * 1024 + n] * 181
            k += 1
          else
            l += out.u64[k * 1024 + n] * 128
            r += out.u64[k * 1024 + n] * 128
          end
        end
        k += 1
      end
      l = sar(l, 8)
      r = sar(r, 8)
    end
    if chn == 1
      if nch >= 2
        l = (l + r) / 2
      end
      pcm.u16[at] = clamp(l, 0 - 32768, 32767)
      at += 1
    else
      pcm.u16[at] = clamp(l, 0 - 32768, 32767)
      pcm.u16[at + 1] = clamp(r, 0 - 32768, 32767)
      at += 2
    end
  end
endfn

; ---------------------------------------------------------------- sound in an MP4 file
; mp4_open has read the file: 1 when its sound is AAC this reads
fn m4a_open -> i64
  s = static AAS
  if m4_get(1, M4K_HAVE) == 0
    ret 0
  end
  if m4_get(1, M4K_CODEC) != M4C_AAC
    ret 0
  end
  if aac_config(m4_get(1, M4K_CFG), m4_get(1, M4K_CFGN)) == 0
    ret 0
  end
  rate = s.u64[AAK_RATE]
  ts = m4_get(1, M4K_TS)
  ch = s.u64[AAK_CHCFG]
  if ch == 0
    ch = imax(m4_get(1, M4K_CH), 1)
  end
  if ch == 7
    ch = 8
  end
  sn_set(SN_RATE, rate)
  sn_set(SN_SRCCH, ch)
  sn_set(SN_CHN, imin(ch, 2))
  sn_set(SN_BITS, 16)
  skip = m4_get(1, M4K_SKIP) * rate / ts
  s.u64[AAK_SKIP] = skip
  tot = m4_get(1, M4K_TOTAL) * rate / ts - skip
  sn_set(SN_TOTAL, imax(tot, 0))
  s.u64[AAK_NEXT] = 0
  s.u64[AAK_DROP] = skip
  s.u64[AAK_POS] = 0
  ret 1
endfn

fn m4a_next -> i64
  s = static AAS
  n = m4_get(1, M4K_N)
  chn = sn_get(SN_CHN)
  tot = sn_get(SN_TOTAL)
  for turn 0 64
    i = s.u64[AAK_NEXT]
    if i >= n
      ret 0
    end
    if s.u64[AAK_POS] >= tot
      ret 0
    end
    s.u64[AAK_NEXT] = i + 1
    got = 0
    if m4_at(1, i) != 0
      got = aac_block(m4_get(1, M4P_OFF), m4_get(1, M4P_LEN))
    end
    if got == 0
      aa_silence()
      s.u64[AAK_NCH] = 1
      s.u64[AAK_LFE] = 0
    end
    d = s.u64[AAK_DROP]
    if d >= 1024
      s.u64[AAK_DROP] = d - 1024
    else
      s.u64[AAK_DROP] = 0
      k = imin(1024 - d, tot - s.u64[AAK_POS])
      aa_pcm(d, d + k, 0, chn)
      s.u64[AAK_POS] = s.u64[AAK_POS] + k
      sn_set(SN_AT, s.u64[AAK_POS])
      ret k
    end
  end
  ret 0
endfn

fn m4a_seek f:i64 -> i64
  s = static AAS
  skip = s.u64[AAK_SKIP]
  k = (f + skip) / 1024
  k = clamp(k, 0, imax(m4_get(1, M4K_N) - 1, 0))
  k0 = imax(k - 1, 0)
  at = k * 1024 - skip
  drop = (k - k0) * 1024
  if at < 0
    drop += 0 - at
    at = 0
  end
  s.u64[AAK_NEXT] = k0
  s.u64[AAK_DROP] = drop
  s.u64[AAK_POS] = at
  aa_silence()
  sn_set(SN_AT, at)
  ret at
endfn
