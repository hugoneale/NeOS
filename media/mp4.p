; media/mp4.p: MP4 files (ISO/IEC 14496-12, and QuickTime's .mov where it is the same): where the pictures and the sound of a film or a
; song lie in the file. Whole numbers only, no allocation; the file is read through sn_u8 of media/snd.p, a window at a time.
; A file is boxes in boxes. `moov` says what there is: for each track its kind, its clock, how its samples (a picture, or a block of
; sound) are packed into chunks, how long each lasts and which pictures stand alone. The tables are copied into M4T as they are, so that
; a sample is found without reading the file again: 16 MiB, which holds a film of many hours; a file with more is refused.
;   k = mp4_open size        1 when the file is one this reads and holds a track. Then for track t (0 the pictures, 1 the sound):
;   m4_get(t, M4K_HAVE)        1 when there is such a track; M4K_CODEC says what it is (M4C_AVC, M4C_AAC, M4C_MP3), M4K_N how many samples,
;                            M4K_TS ticks of its clock in a second, M4K_CFG and M4K_CFGN where the decoder's settings lie in the file
;   m4_at(t, i)              sample i: then M4P_OFF and M4P_LEN (where it lies), M4P_DTS (when it is worked out), M4P_CTO (how much later it is
;                            shown) and M4P_KEY (it stands alone); 0 when there is no such sample or it lies outside the file
;   m4_find(t, time)         the sample that is being worked out at this time of the track's clock
;   m4_key(t, i)             the last sample at or before i that stands alone
; Every number a file gives is checked against the file and the tables before it is used.
static M4S 2048
static M4T 16777216
const M4_SIZE 0
const M4_USED 1      ; bytes of M4T taken
const M4_MTS 2       ; the film's clock, ticks in a second
const M4_BLEN 3      ; the body of the box m4_child found last
const M4_BAD 4
const M4C_AVC 1
const M4C_AAC 2
const M4C_MP3 3
; a track is 96 numbers from 32 + t * 96
const M4K_HAVE 0
const M4K_TS 1
const M4K_DUR 2
const M4K_N 3
const M4K_STSZ 4       ; where in M4T the sizes are; M4K_FIX when all are the same
const M4K_FIX 5
const M4K_STCO 6       ; where the chunks begin, M4K_NCH of them, 4 bytes each or 8 (M4K_CO64)
const M4K_NCH 7
const M4K_CO64 8
const M4K_STSC 9       ; runs of chunks with the same number of samples
const M4K_NSC 10
const M4K_STTS 11      ; runs of samples that last the same
const M4K_NTT 12
const M4K_CTTS 13      ; runs of samples shown the same time later
const M4K_NCT 14
const M4K_STSS 15      ; the samples that stand alone; without the table (M4K_HASSS 0) all do
const M4K_NSS 16
const M4K_HASSS 17
const M4K_CFG 18
const M4K_CFGN 19
const M4K_W 20
const M4K_H 21
const M4K_CH 22
const M4K_RATE 23
const M4K_SKIP 24      ; ticks of the track's clock to leave out at its start (an edit list)
const M4K_CODEC 25
const M4K_CTV1 26      ; the times later are signed
const M4K_TOTAL 27     ; ticks all its samples last
; where the track is
const M4P_I 32
const M4P_CH 33
const M4P_SC 34
const M4P_FIRST 35
const M4P_OFF 36
const M4P_LEN 37
const M4P_TI 38
const M4P_TK 39
const M4P_DTS 40
const M4P_CI 41
const M4P_CK 42
const M4P_CTO 43
const M4P_KEY 44
const M4P_SPC 45       ; samples in each chunk of the run, and the chunk the next run begins with
const M4P_NEXTFC 46

fn m4_g i:i64 -> i64
  s = static M4S
  ret s.u64[i]
endfn

fn m4_get t:i64 k:i64 -> i64
  s = static M4S
  ret s.u64[32 + t * 96 + k]
endfn

fn m4_set t:i64 k:i64 v:i64
  s = static M4S
  s.u64[32 + t * 96 + k] = v
endfn

; a number of 4 bytes in the tables
fn m4_t32 o:i64 -> i64
  t = static M4T
  if o u>= 16777212
    ret 0
  end
  ret (t[o] << 24) | (t[o + 1] << 16) | (t[o + 2] << 8) | t[o + 3]
endfn

; the box of this kind among those in [p, lim): where its body begins, 0 when there is none; M4_BLEN is the body's length
fn m4_child p:i64 lim:i64 kind:i64 -> i64
  s = static M4S
  for turn 0 4096
    if p + 8 > lim
      ret 0
    end
    n = sn_be(p, 4)
    k = sn_be(p + 4, 4)
    h = 8
    if n == 1
      if p + 16 > lim
        ret 0
      end
      n = sn_be(p + 8, 8)
      h = 16
    end
    if n == 0
      n = lim - p
    end
    if n < h
      ret 0
    end
    if n > lim - p
      ret 0
    end
    if k == kind
      s.u64[M4_BLEN] = n - h
      ret p + h
    end
    p += n
  end
  ret 0
endfn

; copy a table of n bytes from the file into M4T; where it stands, -1 when there is no room or the file ends first
fn m4_keep p:i64 n:i64 -> i64
  s = static M4S
  t = static M4T
  u = s.u64[M4_USED]
  if n < 0
    ret 0 - 1
  end
  if n > 16777216 - 8 - u
    s.u64[M4_BAD] = 1
    ret 0 - 1
  end
  if p + n > s.u64[M4_SIZE]
    s.u64[M4_BAD] = 1
    ret 0 - 1
  end
  for i 0 n
    t[u + i] = sn_u8(p + i)
  end
  s.u64[M4_USED] = u + n
  ret u
endfn

; the length of a descriptor in an `esds` box: 7 bits a byte, up to 4 bytes; the place after it comes back in M4_BLEN
fn m4_dlen p:i64 -> i64
  s = static M4S
  v = 0
  for i 0 4
    b = sn_u8(p)
    p += 1
    v = (v << 7) | (b & 127)
    if b & 128 == 0
      break
    end
  end
  s.u64[M4_BLEN] = p
  ret v
endfn

; the sound's settings: in [p, lim) an `esds` box, maybe inside a `wave` box
fn m4_esds t:i64 p:i64 lim:i64
  s = static M4S
  e = m4_child(p, lim, 0x65736473)
  if e == 0
    w = m4_child(p, lim, 0x77617665)
    if w == 0
      ret
    end
    e = m4_child(w, w + s.u64[M4_BLEN], 0x65736473)
    if e == 0
      ret
    end
  end
  ee = e + s.u64[M4_BLEN]
  q = e + 4
  if sn_u8(q) != 3
    ret
  end
  n = m4_dlen(q + 1)
  q = s.u64[M4_BLEN]
  fl = sn_u8(q + 2)
  q += 3
  if fl & 128 != 0
    q += 2
  end
  if fl & 64 != 0
    q += 1 + sn_u8(q)
  end
  if fl & 32 != 0
    q += 2
  end
  if q + 15 > ee
    ret
  end
  if sn_u8(q) != 4
    ret
  end
  n = m4_dlen(q + 1)
  q = s.u64[M4_BLEN]
  oti = sn_u8(q)
  q += 13
  c = 0
  if oti == 0x40
    c = M4C_AAC
  end
  if oti == 0x66
    c = M4C_AAC
  end
  if oti == 0x67
    c = M4C_AAC
  end
  if oti == 0x68
    c = M4C_AAC
  end
  if oti == 0x69
    c = M4C_MP3
  end
  if oti == 0x6b
    c = M4C_MP3
  end
  m4_set(t, M4K_CODEC, c)
  if q + 2 > ee
    ret
  end
  if sn_u8(q) != 5
    ret
  end
  n = m4_dlen(q + 1)
  q = s.u64[M4_BLEN]
  if q + n > ee
    ret
  end
  m4_set(t, M4K_CFG, q)
  m4_set(t, M4K_CFGN, n)
endfn

; one track: [p, lim) is the body of its `trak` box
fn m4_trak p:i64 lim:i64
  s = static M4S
  md = m4_child(p, lim, 0x6d646961)
  if md == 0
    ret
  end
  mde = md + s.u64[M4_BLEN]
  h = m4_child(md, mde, 0x68646c72)
  if h == 0
    ret
  end
  kind = sn_be(h + 8, 4)
  t = 0 - 1
  if kind == 0x76696465
    t = 0
  end
  if kind == 0x736f756e
    t = 1
  end
  if t < 0
    ret
  end
  if m4_get(t, M4K_HAVE) != 0
    ret
  end
  for i 0 96
    m4_set(t, i, 0)
  end
  h = m4_child(md, mde, 0x6d646864)
  if h == 0
    ret
  end
  if sn_u8(h) == 1
    m4_set(t, M4K_TS, sn_be(h + 20, 4))
    m4_set(t, M4K_DUR, sn_be(h + 24, 8))
  else
    m4_set(t, M4K_TS, sn_be(h + 12, 4))
    m4_set(t, M4K_DUR, sn_be(h + 16, 4))
  end
  if m4_get(t, M4K_TS) == 0
    ret
  end
  mi = m4_child(md, mde, 0x6d696e66)
  if mi == 0
    ret
  end
  st = m4_child(mi, mi + s.u64[M4_BLEN], 0x7374626c)
  if st == 0
    ret
  end
  ste = st + s.u64[M4_BLEN]
  ; ---- what it is
  d = m4_child(st, ste, 0x73747364)
  if d == 0
    ret
  end
  de = d + s.u64[M4_BLEN]
  if sn_be(d + 4, 4) == 0
    ret
  end
  en = d + 8
  ene = en + sn_be(en, 4)
  if ene > de
    ret
  end
  if ene < en + 16
    ret
  end
  fmt = sn_be(en + 4, 4)
  if t == 0
    m4_set(t, M4K_W, sn_be(en + 32, 2))
    m4_set(t, M4K_H, sn_be(en + 34, 2))
    ok = 0
    if fmt == 0x61766331
      ok = 1
    end
    if fmt == 0x61766333
      ok = 1
    end
    if ok != 0
      c = m4_child(en + 86, ene, 0x61766343)
      if c != 0
        m4_set(t, M4K_CODEC, M4C_AVC)
        m4_set(t, M4K_CFG, c)
        m4_set(t, M4K_CFGN, s.u64[M4_BLEN])
      end
    end
  else
    m4_set(t, M4K_CH, sn_be(en + 24, 2))
    m4_set(t, M4K_RATE, sn_be(en + 32, 2))
    ver = sn_be(en + 16, 2)
    q = en + 36
    if ver == 1
      q += 16
    end
    if ver == 2
      q += 36
    end
    if fmt == 0x6d703461
      m4_esds(t, q, ene)
    end
    if fmt == 0x2e6d7033
      m4_set(t, M4K_CODEC, M4C_MP3)
    end
  end
  ; ---- the tables
  b = m4_child(st, ste, 0x7374737a)
  if b != 0
    m4_set(t, M4K_FIX, sn_be(b + 4, 4))
    n = sn_be(b + 8, 4)
    if m4_get(t, M4K_FIX) == 0
      if n * 4 + 12 > s.u64[M4_BLEN]
        ret
      end
      o = m4_keep(b + 12, n * 4)
      if o < 0
        ret
      end
      m4_set(t, M4K_STSZ, o)
    end
    m4_set(t, M4K_N, n)
  end
  b = m4_child(st, ste, 0x7374636f)
  if b != 0
    n = sn_be(b + 4, 4)
    if n * 4 + 8 > s.u64[M4_BLEN]
      ret
    end
    o = m4_keep(b + 8, n * 4)
    if o < 0
      ret
    end
    m4_set(t, M4K_STCO, o)
    m4_set(t, M4K_NCH, n)
  else
    b = m4_child(st, ste, 0x636f3634)
    if b == 0
      ret
    end
    n = sn_be(b + 4, 4)
    if n * 8 + 8 > s.u64[M4_BLEN]
      ret
    end
    o = m4_keep(b + 8, n * 8)
    if o < 0
      ret
    end
    m4_set(t, M4K_STCO, o)
    m4_set(t, M4K_NCH, n)
    m4_set(t, M4K_CO64, 1)
  end
  b = m4_child(st, ste, 0x73747363)
  if b == 0
    ret
  end
  n = sn_be(b + 4, 4)
  if n * 12 + 8 > s.u64[M4_BLEN]
    ret
  end
  o = m4_keep(b + 8, n * 12)
  if o < 0
    ret
  end
  m4_set(t, M4K_STSC, o)
  m4_set(t, M4K_NSC, n)
  b = m4_child(st, ste, 0x73747473)
  if b == 0
    ret
  end
  n = sn_be(b + 4, 4)
  if n * 8 + 8 > s.u64[M4_BLEN]
    ret
  end
  o = m4_keep(b + 8, n * 8)
  if o < 0
    ret
  end
  m4_set(t, M4K_STTS, o)
  m4_set(t, M4K_NTT, n)
  tot = 0
  for i 0 n
    tot += m4_t32(o + i * 8) * m4_t32(o + i * 8 + 4)
  end
  m4_set(t, M4K_TOTAL, tot)
  b = m4_child(st, ste, 0x63747473)
  if b != 0
    n = sn_be(b + 4, 4)
    if n * 8 + 8 <= s.u64[M4_BLEN]
      o = m4_keep(b + 8, n * 8)
      if o >= 0
        m4_set(t, M4K_CTTS, o)
        m4_set(t, M4K_NCT, n)
        m4_set(t, M4K_CTV1, sn_u8(b))
      end
    end
  end
  b = m4_child(st, ste, 0x73747373)
  if b != 0
    n = sn_be(b + 4, 4)
    if n * 4 + 8 <= s.u64[M4_BLEN]
      o = m4_keep(b + 8, n * 4)
      if o >= 0
        m4_set(t, M4K_STSS, o)
        m4_set(t, M4K_NSS, n)
        m4_set(t, M4K_HASSS, 1)
      end
    end
  end
  ; ---- what to leave out at the start
  e = m4_child(p, lim, 0x65647473)
  if e != 0
    e = m4_child(e, e + s.u64[M4_BLEN], 0x656c7374)
    if e != 0
      n = imin(sn_be(e + 4, 4), 8)
      v1 = sn_u8(e)
      q = e + 8
      for i 0 n
        mt = 0
        if v1 == 1
          mt = sn_be(q + 8, 8)
          q += 20
        else
          mt = sn_be(q + 4, 4)
          if mt >= 0x80000000
            mt = 0 - 1
          end
          q += 12
        end
        if mt >= 0
          m4_set(t, M4K_SKIP, imin(mt, m4_get(t, M4K_TOTAL)))
          break
        end
      end
    end
  end
  if m4_get(t, M4K_CODEC) == 0
    ret
  end
  if m4_get(t, M4K_N) == 0
    ret
  end
  if m4_get(t, M4K_NCH) == 0
    ret
  end
  if m4_get(t, M4K_NSC) == 0
    ret
  end
  m4_set(t, M4P_I, 0 - 1)
  m4_set(t, M4K_HAVE, 1)
endfn

; one name of a song (moov / udta / meta / ilst): the item of this kind becomes tag tg, or the cover picture when tg is 3
fn m4_name p:i64 lim:i64 kind:i64 tg:i64
  s = static M4S
  it = m4_child(p, lim, kind)
  if it == 0
    ret
  end
  d = m4_child(it, it + s.u64[M4_BLEN], 0x64617461)
  if d == 0
    ret
  end
  n = s.u64[M4_BLEN] - 8
  if n <= 0
    ret
  end
  if tg == 3
    sn_set(SN_ART, d + 8)
    sn_set(SN_ARTN, n)
  else
    sn_tag_put(tg, d + 8, imin(n, 1024), 1)
  end
endfn

fn mp4_open size:i64 -> i64
  s = static M4S
  for i 0 256
    s.u64[i] = 0
  end
  s.u64[M4_SIZE] = size
  if size < 16
    ret 0
  end
  if sn_be(4, 4) != 0x66747970
    ; QuickTime films may begin with another box
    k = sn_be(4, 4)
    ok = 0
    if k == 0x6d6f6f76
      ok = 1
    end
    if k == 0x6d646174
      ok = 1
    end
    if k == 0x77696465
      ok = 1
    end
    if k == 0x66726565
      ok = 1
    end
    if ok == 0
      ret 0
    end
  end
  mv = m4_child(0, size, 0x6d6f6f76)
  if mv == 0
    ret 0
  end
  mve = mv + s.u64[M4_BLEN]
  h = m4_child(mv, mve, 0x6d766864)
  if h != 0
    if sn_u8(h) == 1
      s.u64[M4_MTS] = sn_be(h + 20, 4)
    else
      s.u64[M4_MTS] = sn_be(h + 12, 4)
    end
  end
  p = mv
  for turn 0 64
    b = m4_child(p, mve, 0x7472616b)
    if b == 0
      break
    end
    n = s.u64[M4_BLEN]
    m4_trak(b, b + n)
    p = b + n
  end
  if m4_get(0, M4K_HAVE) + m4_get(1, M4K_HAVE) == 0
    ret 0
  end
  u = m4_child(mv, mve, 0x75647461)
  if u != 0
    u = m4_child(u, u + s.u64[M4_BLEN], 0x6d657461)
    if u != 0
      ue = u + s.u64[M4_BLEN]
      il = m4_child(u + 4, ue, 0x696c7374)
      if il != 0
        ile = il + s.u64[M4_BLEN]
        m4_name(il, ile, 0xa96e616d, 0)
        m4_name(il, ile, 0xa9415254, 1)
        m4_name(il, ile, 0xa9616c62, 2)
        m4_name(il, ile, 0x636f7672, 3)
      end
    end
  end
  ret 1
endfn

fn m4_size t:i64 i:i64 -> i64
  f = m4_get(t, M4K_FIX)
  if f != 0
    ret f
  end
  ret m4_t32(m4_get(t, M4K_STSZ) + i * 4)
endfn

fn m4_chunk t:i64 c:i64 -> i64
  o = m4_get(t, M4K_STCO)
  if m4_get(t, M4K_CO64) != 0
    ret (m4_t32(o + c * 8) << 32) | m4_t32(o + c * 8 + 4)
  end
  ret m4_t32(o + c * 4)
endfn

; the run of chunks e: how many samples each holds and where the next run begins
fn m4_run t:i64 e:i64
  o = m4_get(t, M4K_STSC) + e * 12
  nch = m4_get(t, M4K_NCH)
  m4_set(t, M4P_SC, e)
  m4_set(t, M4P_SPC, m4_t32(o + 4))
  nx = nch
  if e + 1 < m4_get(t, M4K_NSC)
    nx = imin(m4_t32(o + 12) - 1, nch)
  end
  m4_set(t, M4P_NEXTFC, nx)
endfn

; does sample i stand alone
fn m4_iskey t:i64 i:i64 -> i64
  if m4_get(t, M4K_HASSS) == 0
    ret 1
  end
  o = m4_get(t, M4K_STSS)
  lo = 0
  hi = m4_get(t, M4K_NSS)
  while lo < hi
    m = (lo + hi) / 2
    v = m4_t32(o + m * 4) - 1
    if v == i
      ret 1
    end
    if v < i
      lo = m + 1
    else
      hi = m
    end
  end
  ret 0
endfn

fn m4_key t:i64 i:i64 -> i64
  if m4_get(t, M4K_HASSS) == 0
    ret i
  end
  o = m4_get(t, M4K_STSS)
  lo = 0
  hi = m4_get(t, M4K_NSS)
  best = 0
  while lo < hi
    m = (lo + hi) / 2
    v = m4_t32(o + m * 4) - 1
    if v <= i
      best = v
      lo = m + 1
    else
      hi = m
    end
  end
  ret imax(best, 0)
endfn

; the signed time a sample is shown after it is worked out
fn m4_cto t:i64 e:i64 -> i64
  v = m4_t32(m4_get(t, M4K_CTTS) + e * 8 + 4)
  if v >= 0x80000000
    v -= 0x100000000
  end
  ret v
endfn

fn m4_done t:i64 i:i64 -> i64
  n = m4_size(t, i)
  off = m4_get(t, M4P_OFF)
  m4_set(t, M4P_LEN, n)
  m4_set(t, M4P_I, i)
  m4_set(t, M4P_KEY, m4_iskey(t, i))
  if off + n > m4_g(M4_SIZE)
    m4_set(t, M4P_I, 0 - 1)
    ret 0
  end
  ret 1
endfn

fn m4_at t:i64 i:i64 -> i64
  if m4_get(t, M4K_HAVE) == 0
    ret 0
  end
  if i < 0
    ret 0
  end
  if i >= m4_get(t, M4K_N)
    ret 0
  end
  cur = m4_get(t, M4P_I)
  if i == cur
    ret 1
  end
  ntt = m4_get(t, M4K_NTT)
  nct = m4_get(t, M4K_NCT)
  stts = m4_get(t, M4K_STTS)
  ctts = m4_get(t, M4K_CTTS)
  if cur >= 0
    if i == cur + 1
      ; ---- the next one
      if i - m4_get(t, M4P_FIRST) >= m4_get(t, M4P_SPC)
        c = m4_get(t, M4P_CH) + 1
        if c >= m4_get(t, M4K_NCH)
          m4_set(t, M4P_I, 0 - 1)
          ret 0
        end
        if c >= m4_get(t, M4P_NEXTFC)
          m4_run(t, m4_get(t, M4P_SC) + 1)
          if m4_get(t, M4P_SPC) == 0
            m4_set(t, M4P_I, 0 - 1)
            ret 0
          end
        end
        m4_set(t, M4P_CH, c)
        m4_set(t, M4P_FIRST, i)
        m4_set(t, M4P_OFF, m4_chunk(t, c))
      else
        m4_set(t, M4P_OFF, m4_get(t, M4P_OFF) + m4_get(t, M4P_LEN))
      end
      e = m4_get(t, M4P_TI)
      if e < ntt
        m4_set(t, M4P_DTS, m4_get(t, M4P_DTS) + m4_t32(stts + e * 8 + 4))
        k = m4_get(t, M4P_TK) + 1
        if k >= m4_t32(stts + e * 8)
          k = 0
          e += 1
        end
        m4_set(t, M4P_TK, k)
        m4_set(t, M4P_TI, e)
      end
      e = m4_get(t, M4P_CI)
      if e < nct
        k = m4_get(t, M4P_CK) + 1
        if k >= m4_t32(ctts + e * 8)
          k = 0
          e += 1
        end
        m4_set(t, M4P_CK, k)
        m4_set(t, M4P_CI, e)
      end
      m4_set(t, M4P_CTO, 0)
      if e < nct
        m4_set(t, M4P_CTO, m4_cto(t, e))
      end
      ret m4_done(t, i)
    end
  end
  ; ---- from the tables
  m4_set(t, M4P_I, 0 - 1)
  nsc = m4_get(t, M4K_NSC)
  nch = m4_get(t, M4K_NCH)
  acc = 0
  found = 0
  for e 0 nsc
    m4_run(t, e)
    spc = m4_get(t, M4P_SPC)
    fc = m4_t32(m4_get(t, M4K_STSC) + e * 12) - 1
    nx = m4_get(t, M4P_NEXTFC)
    if spc == 0
      break
    end
    if fc < 0
      break
    end
    if nx <= fc
      break
    end
    cnt = (nx - fc) * spc
    if i < acc + cnt
      k = (i - acc) / spc
      m4_set(t, M4P_CH, fc + k)
      m4_set(t, M4P_FIRST, acc + k * spc)
      found = 1
      break
    end
    acc += cnt
  end
  if found == 0
    ret 0
  end
  off = m4_chunk(t, m4_get(t, M4P_CH))
  f = m4_get(t, M4P_FIRST)
  for j f i
    off += m4_size(t, j)
  end
  m4_set(t, M4P_OFF, off)
  dts = 0
  acc = 0
  e = 0
  k = 0
  while e < ntt
    cnt = m4_t32(stts + e * 8)
    if i < acc + cnt
      k = i - acc
      dts += k * m4_t32(stts + e * 8 + 4)
      break
    end
    dts += cnt * m4_t32(stts + e * 8 + 4)
    acc += cnt
    e += 1
  end
  m4_set(t, M4P_TI, e)
  m4_set(t, M4P_TK, k)
  m4_set(t, M4P_DTS, dts)
  acc = 0
  e = 0
  k = 0
  while e < nct
    cnt = m4_t32(ctts + e * 8)
    if i < acc + cnt
      k = i - acc
      break
    end
    acc += cnt
    e += 1
  end
  m4_set(t, M4P_CI, e)
  m4_set(t, M4P_CK, k)
  m4_set(t, M4P_CTO, 0)
  if e < nct
    m4_set(t, M4P_CTO, m4_cto(t, e))
  end
  ret m4_done(t, i)
endfn

fn m4_find t:i64 time:i64 -> i64
  ntt = m4_get(t, M4K_NTT)
  stts = m4_get(t, M4K_STTS)
  n = m4_get(t, M4K_N)
  acc = 0
  dts = 0
  for e 0 ntt
    cnt = m4_t32(stts + e * 8)
    d = m4_t32(stts + e * 8 + 4)
    if d > 0
      if time < dts + cnt * d
        ret clamp(acc + (time - dts) / d, 0, n - 1)
      end
    end
    dts += cnt * d
    acc += cnt
  end
  ret imax(n - 1, 0)
endfn
