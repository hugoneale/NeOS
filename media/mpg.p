; media/mpg.p: film files for the film player. MPEG-1 video, alone (.m1v, .mpv) or with its sound in a program stream (.mpg, .mpeg, the
; .dat of a Video CD); the sound (layers 1 to 3) is worked out by media/mp3.p. Whole numbers only, no allocation. A file is never held
; whole: the program that uses this brings   mpg_pull off w -> n   which puts up to MV_WIN bytes of the file from off into window w of
; MVIN (w is 0 for the pictures and 1 for the sound: its bytes go to MVIN from w * MV_WIN) and says how many; and its   snd_pull off
; is   ret mpg_snd_pull(off)   so that media/snd.p hears the film's sound as a sound file. Every read is bounded by the file and every
; loop by what a file may say, so a damaged or hostile file ends in a spoilt picture or an early end, never in a fault or an endless loop.
;   k = mpg_open size       0: not a film this reads. Else 1, and mv_get of MV_W and MV_H (the picture), MV_DW and MV_DH (its shape on a
;                           screen of square dots), MV_FPSN / MV_FPSD (pictures a second), MV_MS (how long, in ms; 0 when the file does
;                           not say), MV_SND (0: silent, else SK_MP3: sn_get of SN_RATE and SN_CHN say what the sound is like)
;   r = mpg_frame           1: the next picture is ready, 0: the end. Picture number mv_get(MV_NUM) - 1 since the start or the last
;                           mpg_seek is due at MV_T0 + (MV_NUM - 1) * 1000 * MV_FPSD / MV_FPSN ms
;   n = mpg_snd_next        the next n frames of the sound wait in SNPCM, as after snd_next; 0 at the end. The first of them since the
;                           start or the last mpg_seek sounds at MV_AT0 ms (never before the first picture: what would is left out),
;                           so a player shows a picture when MV_AT0 + the sound it has played has reached the time the picture is due
;   mpg_show ow oh smooth   the picture that is ready, ow x oh dots (at most 640 x 480), into MVPIX: rows of 640, 0xRRGGBB, as
;                           d_pic_put takes them. smooth 1 blends neighbours when the size changes, 0 takes the nearest dot (quicker)
;   t = mpg_seek ms         go to the last place at or before about half a second before ms where pictures can start; the first
;                           picture from there is ready and t is its time (-1: none). The sound starts again from there too.
; The decoding of a picture follows pl_mpeg (Dominic Szablewski, MIT licence; see media/mpgtab.p for its notice); the inverse transform
; is the whole-number one of Chen and Wang, which meets IEEE 1180.
; Limits: a picture of at most 3600 blocks of 16 x 16 (1280 x 720) and at most 2048 wide. MPEG-2 video (DVD) is refused.
const MV_WIN 131072
const MV_CAP 1048576
const MV_MAXMB 3600
static MVIN 262144
; the pictures' bytes that wait to be worked out: MV_CAP and a little to read past
static MVB 1048608
; three pictures: the one being made and the two it may lean on. Each is its brightness, then its two colour planes of half the size
static MVF 4159488
static MVPIX 1228800
static MVS 1024
; the weights of a block: 64 for a block that stands alone, 64 for one that leans on another
static MVQ 1024
static MVBD 512
static MVXM 5120
const MV_SIZE 0
const MV_WOFF 1
const MV_WLEN 3
; 1: a program stream, 0: pictures alone
const MV_PS 5
const MV_P0 6
const MV_VPOS 7
const MV_VID 8
const MV_AID 9
const MV_VPTS0 10
const MV_APTS0 11
const MV_LPTS 12
; the packet mp_packet found
const MV_PID 13
const MV_PAY 14
const MV_PLEN 15
const MV_PPTS 16
const MV_BLEN 17
const MV_BUSE 18
const MV_SYNC 19
const MV_HAVE 20
const MV_MPEG2 21
const MV_W 22
const MV_H 23
const MV_MBW 24
const MV_MBH 25
const MV_LW 26
const MV_LH 27
const MV_FR 28
const MV_PAR 29
const MV_FPSN 30
const MV_FPSD 31
const MV_BR 32
const MV_MS 33
const MV_CUR 34
const MV_FWD 35
const MV_BWD 36
const MV_SHOW 37
const MV_REFS 38
const MV_HASREF 39
const MV_NUM 40
const MV_T0 41
const MV_AT0 42
const MV_FIRST 43
const MV_CLOSED 44
const MV_SND 45
const MV_DW 46
const MV_DH 47
const MQ_POS 48
const MQ_LIM 49
const MV_TYPE 50
const MV_FFULL 51
const MV_FRS 52
const MV_BFULL 53
const MV_BRS 54
const MV_MBA 55
const MV_BEGIN 56
const MV_QS 57
const MV_MBR 58
const MV_MBC 59
const MV_INTRA 60
const MV_FSET 61
const MV_BSET 62
const MV_FH 63
const MV_FV 64
const MV_BH 65
const MV_BV 66
const MV_DC 67
; the sound: where in the file its byte 0 is looked for from, where the search stands and which byte of the sound comes next there,
; and two earlier such places to go back to
const MA_BASE 70
const MA_FP 71
const MA_ES 72
const MA_CK 73
const MV_HASA 78
const MV_PICS 79
; the last four packets of pictures that said their time: where their bytes begin in MVB, the time, and where the packet lies in the file
const MV_PTSR 80
const MV_PTSN 92
; the picture being gathered began (with what stands before it) at MV_UNIT0 of MVB when MV_INUNIT is 1; the one before at MV_PREVU
const MV_INUNIT 93
const MV_UNIT0 94
const MV_PREVU 95
const MV_UPOS 96
const MV_ASKIP 97
const MV_TR0 98
const MV_FBY 104       ; where the picture to show starts, and its colours
const MV_FBC 105
const MV_DIRECT 106    ; 1: the sound lies in the file as it is (MP4): snd_pull brings the file's own bytes

fn mv_get i:i64 -> i64
  s = static MVS
  ret s.u64[i]
endfn

fn mv_set i:i64 v:i64
  s = static MVS
  s.u64[i] = v
endfn

; the byte at p of the file, through window w; 0 past its end
fn mv_u8 w:i64 p:i64 -> i64
  s = static MVS
  o = p - s.u64[MV_WOFF + w]
  if o u>= s.u64[MV_WLEN + w]
    if p u>= s.u64[MV_SIZE]
      ret 0
    end
    n = mpg_pull(p, w)
    if n > MV_WIN
      n = MV_WIN
    end
    s.u64[MV_WOFF + w] = p
    if n <= 0
      s.u64[MV_WLEN + w] = 0
      ret 0
    end
    s.u64[MV_WLEN + w] = n
    o = 0
  end
  d = static MVIN
  ret d[w * MV_WIN + o]
endfn

; ---- the program stream: packets of pictures and of sound in turn ----
; the time written at p: 33 bits in 90000ths of a second
fn mp_pts w:i64 p:i64 -> i64
  a = (mv_u8(w, p) >> 1) & 7
  b = (mv_u8(w, p + 1) << 7) | (mv_u8(w, p + 2) >> 1)
  c = (mv_u8(w, p + 3) << 7) | (mv_u8(w, p + 4) >> 1)
  ret (a << 30) | (b << 15) | c
endfn

; what stands in front of a packet's bytes. q: after its length, e: its end. Sets MV_PAY, MV_PLEN, MV_PPTS
fn mp_head w:i64 q:i64 e:i64
  s = static MVS
  pts = 0 - 1
  c = mv_u8(w, q)
  if (c >> 6) == 2
    ; as MPEG-2 writes it
    if (mv_u8(w, q + 1) & 0x80) != 0
      pts = mp_pts(w, q + 3)
    end
    q = q + 3 + mv_u8(w, q + 2)
  else
    k = 0
    while c == 0xff
      q += 1
      c = mv_u8(w, q)
      k += 1
      if k == 16
        break
      end
    end
    if (c >> 6) == 1
      q += 2
      c = mv_u8(w, q)
    end
    t = c >> 4
    if t == 2
      pts = mp_pts(w, q)
      q += 5
    else
      if t == 3
        pts = mp_pts(w, q)
        q += 10
      else
        q += 1
      end
    end
  end
  if q > e
    q = e
  end
  s.u64[MV_PAY] = q
  s.u64[MV_PLEN] = e - q
  s.u64[MV_PPTS] = pts
endfn

; the next packet of pictures or sound at p or after it and before lim. The answer is where to look on from, or -1 when there is none;
; MV_PID says which stream it belongs to
fn mp_packet w:i64 p:i64 lim:i64 -> i64
  s = static MVS
  size = s.u64[MV_SIZE]
  if lim > size
    lim = size
  end
  a = 0xffffff
  while p < lim
    a = ((a << 8) | mv_u8(w, p)) & 0xffffffff
    p += 1
    if (a >> 8) == 1
      id = a & 255
      if id == 0xba
        ; the head of a pack: 8 bytes as MPEG-1 writes it, 10 and some filling as MPEG-2 does
        if (mv_u8(w, p) >> 6) == 1
          p = p + 10 + (mv_u8(w, p + 9) & 7)
        else
          p += 8
        end
        a = 0xffffff
      else
        if id > 0xba
          e = p + 2 + ((mv_u8(w, p) << 8) | mv_u8(w, p + 1))
          if e > size
            e = size
          end
          if id >= 0xc0
            if id < 0xf0
              mp_head(w, p + 2, e)
              s.u64[MV_PID] = id
              ret e
            end
          end
          p = e
          a = 0xffffff
        end
      end
    end
  end
  ret 0 - 1
endfn

; the time of the first packet of pictures at p or after it and before lim that says its time; -1: none
fn mp_time p:i64 lim:i64 -> i64
  s = static MVS
  loop
    p = mp_packet(0, p, lim)
    if p < 0
      ret 0 - 1
    end
    if s.u64[MV_PID] == s.u64[MV_VID]
      if s.u64[MV_PPTS] >= 0
        ret s.u64[MV_PPTS]
      end
    end
  end
  ret 0 - 1
endfn

; ---- the pictures' bytes ----
; bring some more of them to the end of MVB. The answer is how many; 0 at the end of the file
fn mv_more -> i64
  s = static MVS
  b = static MVB
  fill = s.u64[MV_BLEN]
  p = s.u64[MV_VPOS]
  if fill + 65536 > MV_CAP
    ret 0
  end
  if s.u64[MV_PS] == 0
    n = imin(s.u64[MV_SIZE] - p, 32768)
    if n <= 0
      ret 0
    end
    for i 0 n
      b[fill + i] = mv_u8(0, p + i)
    end
    s.u64[MV_VPOS] = p + n
    s.u64[MV_BLEN] = fill + n
    ret n
  end
  loop
    from = p
    p = mp_packet(0, p, p + 16777216)
    if p < 0
      ret 0
    end
    id = s.u64[MV_PID]
    if (id & 0xf0) == 0xe0
      if s.u64[MV_VID] == 0
        s.u64[MV_VID] = id
      end
      if id == s.u64[MV_VID]
        n = s.u64[MV_PLEN]
        q = s.u64[MV_PAY]
        t = s.u64[MV_PPTS]
        if t >= 0
          k = MV_PTSR + (s.u64[MV_PTSN] & 3) * 3
          s.u64[MV_PTSN] = s.u64[MV_PTSN] + 1
          s.u64[k] = fill
          s.u64[k + 1] = t
          s.u64[k + 2] = from
          s.u64[MV_LPTS] = t
          if s.u64[MV_VPTS0] < 0
            s.u64[MV_VPTS0] = t
          end
        end
        for i 0 n
          b[fill + i] = mv_u8(0, q + i)
        end
        s.u64[MV_VPOS] = p
        s.u64[MV_BLEN] = fill + n
        if n > 0
          ret n
        end
      end
    end
  end
  ret 0
endfn

; where the next start code (0 0 1 and a byte that says what follows) lies in MVB at from or after it; -1 when no more comes
fn mv_scan from:i64 -> i64
  s = static MVS
  b = static MVB
  i = from
  loop
    n = s.u64[MV_BLEN]
    while i + 3 < n
      c = b[i + 2]
      if c > 1
        i += 3
      else
        if (b[i] | b[i + 1]) == 0
          if c == 1
            ret i
          end
        end
        i += 1
      end
    end
    if mv_more() <= 0
      break
    end
  end
  ret 0 - 1
endfn

; ---- reading bits of a picture ----
fn mq_bits n:i64 -> i64
  s = static MVS
  b = static MVB
  pos = s.u64[MQ_POS]
  s.u64[MQ_POS] = pos + n
  if pos + n > s.u64[MQ_LIM]
    ret 0
  end
  p = pos >> 3
  a = (b[p] << 24) | (b[p + 1] << 16) | (b[p + 2] << 8) | b[p + 3]
  ret (a >> (32 - (pos & 7) - n)) & ((1 << n) - 1)
endfn

; one code of the tree that starts at t in MVT: 16 bits of what it stands for. Past the end: 0, and a bit is used up all the same
fn mq_vlc t:i64 -> i64
  s = static MVS
  b = static MVB
  tb = static MVT
  pos = s.u64[MQ_POS]
  if pos >= s.u64[MQ_LIM]
    s.u64[MQ_POS] = pos + 1
    ret 0
  end
  p = pos >> 3
  a = (b[p] << 24) | (b[p + 1] << 16) | (b[p + 2] << 8) | b[p + 3]
  a = a << (32 + (pos & 7))
  i = 0
  v = 0
  for k 0 24
    e = tb.u64[t + i + (a >> 63)]
    a = a << 1
    pos += 1
    i = e & 0xffff
    if i == 0
      v = (e >> 16) & 0xffff
      break
    end
    if i == 0xffff
      break
    end
  end
  s.u64[MQ_POS] = pos
  ret v
endfn

; ---- one block of 8 x 8: its numbers, then back from waves to dots ----
fn mv_idrow i:i64
  b = static MVBD
  x1 = b.u64[i + 4] << 11
  x2 = b.u64[i + 6]
  x3 = b.u64[i + 2]
  x4 = b.u64[i + 1]
  x5 = b.u64[i + 7]
  x6 = b.u64[i + 5]
  x7 = b.u64[i + 3]
  if (x1 | x2 | x3 | x4 | x5 | x6 | x7) == 0
    x0 = b.u64[i] << 3
    for k 0 8
      b.u64[i + k] = x0
    end
    ret
  end
  x0 = (b.u64[i] << 11) + 128
  x8 = 565 * (x4 + x5)
  x4 = x8 + 2276 * x4
  x5 = x8 - 3406 * x5
  x8 = 2408 * (x6 + x7)
  x6 = x8 - 799 * x6
  x7 = x8 - 4017 * x7
  x8 = x0 + x1
  x0 -= x1
  x1 = 1108 * (x3 + x2)
  x2 = x1 - 3784 * x2
  x3 = x1 + 1568 * x3
  x1 = x4 + x6
  x4 -= x6
  x6 = x5 + x7
  x5 -= x7
  x7 = x8 + x3
  x8 -= x3
  x3 = x0 + x2
  x0 -= x2
  x2 = sar(181 * (x4 + x5) + 128, 8)
  x4 = sar(181 * (x4 - x5) + 128, 8)
  b.u64[i] = sar(x7 + x1, 8)
  b.u64[i + 1] = sar(x3 + x2, 8)
  b.u64[i + 2] = sar(x0 + x4, 8)
  b.u64[i + 3] = sar(x8 + x6, 8)
  b.u64[i + 4] = sar(x8 - x6, 8)
  b.u64[i + 5] = sar(x0 - x4, 8)
  b.u64[i + 6] = sar(x3 - x2, 8)
  b.u64[i + 7] = sar(x7 - x1, 8)
endfn

fn mv_idcol i:i64
  b = static MVBD
  x1 = b.u64[i + 32] << 8
  x2 = b.u64[i + 48]
  x3 = b.u64[i + 16]
  x4 = b.u64[i + 8]
  x5 = b.u64[i + 56]
  x6 = b.u64[i + 40]
  x7 = b.u64[i + 24]
  if (x1 | x2 | x3 | x4 | x5 | x6 | x7) == 0
    x0 = sar(b.u64[i] + 32, 6)
    for k 0 8
      b.u64[i + k * 8] = x0
    end
    ret
  end
  x0 = (b.u64[i] << 8) + 8192
  x8 = 565 * (x4 + x5) + 4
  x4 = sar(x8 + 2276 * x4, 3)
  x5 = sar(x8 - 3406 * x5, 3)
  x8 = 2408 * (x6 + x7) + 4
  x6 = sar(x8 - 799 * x6, 3)
  x7 = sar(x8 - 4017 * x7, 3)
  x8 = x0 + x1
  x0 -= x1
  x1 = 1108 * (x3 + x2) + 4
  x2 = sar(x1 - 3784 * x2, 3)
  x3 = sar(x1 + 1568 * x3, 3)
  x1 = x4 + x6
  x4 -= x6
  x6 = x5 + x7
  x5 -= x7
  x7 = x8 + x3
  x8 -= x3
  x3 = x0 + x2
  x0 -= x2
  x2 = sar(181 * (x4 + x5) + 128, 8)
  x4 = sar(181 * (x4 - x5) + 128, 8)
  b.u64[i] = sar(x7 + x1, 14)
  b.u64[i + 8] = sar(x3 + x2, 14)
  b.u64[i + 16] = sar(x0 + x4, 14)
  b.u64[i + 24] = sar(x8 + x6, 14)
  b.u64[i + 32] = sar(x8 - x6, 14)
  b.u64[i + 40] = sar(x0 - x4, 14)
  b.u64[i + 48] = sar(x3 - x2, 14)
  b.u64[i + 56] = sar(x7 - x1, 14)
endfn

; read the numbers of block blk into MVBD. The answer is how many places were gone through (1: only the first holds anything),
; 0 for a damaged block
fn mv_coefs blk:i64 -> i64
  s = static MVS
  bd = static MVBD
  q = static MVQ
  z = static MVZ
  intra = s.u64[MV_INTRA]
  qs = s.u64[MV_QS]
  n = 0
  qo = 64
  if intra != 0
    pl = 0
    t = MVT_DCL
    if blk > 3
      pl = blk - 3
      t = MVT_DCC
    end
    pred = s.u64[MV_DC + pl]
    sz = mq_vlc(t)
    if sz > 0
      d = mq_bits(sz)
      if (d >> (sz - 1)) != 0
        pred += d
      else
        pred = pred + d + 1 - (1 << sz)
      end
    end
    s.u64[MV_DC + pl] = pred
    bd.u64[0] = pred * 8
    n = 1
    qo = 0
  end
  loop
    c = mq_vlc(MVT_COEF)
    if c == 1
      if n > 0
        if mq_bits(1) == 0
          break
        end
      end
    end
    run = 0
    lv = 0
    sg = 0
    if c == 0xffff
      run = mq_bits(6)
      lv = mq_bits(8)
      if lv == 0
        lv = mq_bits(8)
      else
        if lv == 128
          lv = 256 - mq_bits(8)
          sg = 1
        else
          if lv > 128
            lv = 256 - lv
            sg = 1
          end
        end
      end
    else
      run = c >> 8
      lv = c & 255
      sg = mq_bits(1)
    end
    n += run
    if n >= 64
      ret 0
    end
    k = z[n]
    n += 1
    v = lv * 2
    if intra == 0
      if lv != 0
        v += 1
      end
    end
    v = (v * qs * q.u64[qo + k]) >> 4
    if (v & 1) == 0
      if v > 0
        v -= 1
      end
    end
    if v > 2047
      v = 2047
    end
    if sg != 0
      v = 0 - v
    end
    bd.u64[k] = v
  end
  ret n
endfn

; block blk of the macroblock: 0 to 3 its brightness, 4 and 5 its colours
fn mv_block blk:i64
  s = static MVS
  bd = static MVBD
  f = static MVF
  n = mv_coefs(blk)
  if n == 0
    for i 0 64
      bd.u64[i] = 0
    end
    ret
  end
  lw = s.u64[MV_LW]
  mbr = s.u64[MV_MBR]
  mbc = s.u64[MV_MBC]
  dw = lw
  d = s.u64[MV_CUR] * s.u64[MV_FR]
  if blk < 4
    d = d + ((mbr * lw + mbc) << 4)
    if (blk & 1) != 0
      d += 8
    end
    if (blk & 2) != 0
      d = d + (lw << 3)
    end
  else
    dw = lw >> 1
    d = d + lw * s.u64[MV_LH] + ((mbr * lw) << 2) + (mbc << 3)
    if blk == 5
      d = d + ((lw * s.u64[MV_LH]) >> 2)
    end
  end
  intra = s.u64[MV_INTRA]
  if n == 1
    v = sar(bd.u64[0] + 4, 3)
    bd.u64[0] = 0
    if intra != 0
      if v u> 255
        if v < 0
          v = 0
        else
          v = 255
        end
      end
      for y 0 8
        for x 0 8
          f[d + x] = v
        end
        d += dw
      end
      ret
    end
    for y 0 8
      for x 0 8
        t = f[d + x] + v
        if t u> 255
          if t < 0
            t = 0
          else
            t = 255
          end
        end
        f[d + x] = t
      end
      d += dw
    end
    ret
  end
  for i 0 8
    mv_idrow(i * 8)
  end
  for i 0 8
    mv_idcol(i)
  end
  k = 0
  for y 0 8
    for x 0 8
      t = bd.u64[k]
      bd.u64[k] = 0
      k += 1
      if intra == 0
        t = t + f[d + x]
      end
      if t u> 255
        if t < 0
          t = 0
        else
          t = 255
        end
      end
      f[d + x] = t
    end
    d += dw
  end
endfn

; ---- leaning on another picture ----
; a square of bs x bs of one plane (sb: where the plane starts in the picture leant on, db: in the one being made), moved by (mh, mvv)
; half dots; avg 1: the mean of that and what is there already
fn mv_mc sb:i64 db:i64 mh:i64 mvv:i64 bs:i64 avg:i64
  s = static MVS
  f = static MVF
  dw = s.u64[MV_MBW] * bs
  mbr = s.u64[MV_MBR]
  mbc = s.u64[MV_MBC]
  si = (mbr * bs + sar(mvv, 1)) * dw + mbc * bs + sar(mh, 1)
  di = (mbr * dw + mbc) * bs
  if si u> dw * (s.u64[MV_MBH] * bs - bs + 1) - bs
    ret
  end
  a = sb + si
  d = db + di
  k = (mh & 1) * 2 + (mvv & 1)
  skip = dw - bs
  if k == 0
    for y 0 bs
      for x 0 bs
        v = f[a]
        if avg != 0
          v = (f[d] + v + 1) >> 1
        end
        f[d] = v
        a += 1
        d += 1
      end
      a += skip
      d += skip
    end
    ret
  end
  if k == 1
    for y 0 bs
      for x 0 bs
        v = (f[a] + f[a + dw] + 1) >> 1
        if avg != 0
          v = (f[d] + v + 1) >> 1
        end
        f[d] = v
        a += 1
        d += 1
      end
      a += skip
      d += skip
    end
    ret
  end
  if k == 2
    for y 0 bs
      for x 0 bs
        v = (f[a] + f[a + 1] + 1) >> 1
        if avg != 0
          v = (f[d] + v + 1) >> 1
        end
        f[d] = v
        a += 1
        d += 1
      end
      a += skip
      d += skip
    end
    ret
  end
  for y 0 bs
    for x 0 bs
      v = (f[a] + f[a + 1] + f[a + dw] + f[a + dw + 1] + 2) >> 2
      if avg != 0
        v = (f[d] + v + 1) >> 1
      end
      f[d] = v
      a += 1
      d += 1
    end
    a += skip
    d += skip
  end
endfn

; the whole macroblock from picture src
fn mv_from src:i64 mh:i64 mvv:i64 avg:i64
  s = static MVS
  fr = s.u64[MV_FR]
  ys = s.u64[MV_LW] * s.u64[MV_LH]
  sb = src * fr
  db = s.u64[MV_CUR] * fr
  mv_mc(sb, db, mh, mvv, 16, avg)
  mv_mc(sb + ys, db + ys, mh / 2, mvv / 2, 8, avg)
  ys = ys + (ys >> 2)
  mv_mc(sb + ys, db + ys, mh / 2, mvv / 2, 8, avg)
endfn

fn mv_predict
  s = static MVS
  fh = s.u64[MV_FH]
  fv = s.u64[MV_FV]
  if s.u64[MV_FFULL] != 0
    fh = fh << 1
    fv = fv << 1
  end
  if s.u64[MV_TYPE] != 3
    mv_from(s.u64[MV_FWD], fh, fv, 0)
    ret
  end
  bh = s.u64[MV_BH]
  bv = s.u64[MV_BV]
  if s.u64[MV_BFULL] != 0
    bh = bh << 1
    bv = bv << 1
  end
  if s.u64[MV_FSET] != 0
    mv_from(s.u64[MV_FWD], fh, fv, 0)
    if s.u64[MV_BSET] != 0
      mv_from(s.u64[MV_BWD], bh, bv, 1)
    end
  else
    mv_from(s.u64[MV_BWD], bh, bv, 0)
  end
endfn

; one part of a movement: what it was, changed by what the file says
fn mv_vector rs:i64 m:i64 -> i64
  fs = 1 << rs
  c = mq_vlc(MVT_MOT)
  if c > 32767
    c -= 65536
  end
  d = c
  if c != 0
    if rs != 0
      r = mq_bits(rs)
      d = c
      if c < 0
        d = 0 - c
      end
      d = ((d - 1) << rs) + r + 1
      if c < 0
        d = 0 - d
      end
    end
  end
  m += d
  if m > (fs << 4) - 1
    m = m - (fs << 5)
  else
    if m < 0 - (fs << 4)
      m = m + (fs << 5)
    end
  end
  ret m
endfn

fn mv_dc_reset
  s = static MVS
  s.u64[MV_DC] = 128
  s.u64[MV_DC + 1] = 128
  s.u64[MV_DC + 2] = 128
endfn

; one macroblock: 16 x 16 dots
fn mv_mb
  s = static MVS
  inc = 0
  t = mq_vlc(MVT_MBA)
  while t == 34
    t = mq_vlc(MVT_MBA)
  end
  while t == 35
    inc += 33
    t = mq_vlc(MVT_MBA)
  end
  inc += t
  mbw = s.u64[MV_MBW]
  ptype = s.u64[MV_TYPE]
  mba = s.u64[MV_MBA]
  if s.u64[MV_BEGIN] != 0
    s.u64[MV_BEGIN] = 0
    mba += inc
  else
    if mba + inc >= mbw * s.u64[MV_MBH]
      s.u64[MV_MBA] = mbw * s.u64[MV_MBH]
      ret
    end
    if inc > 1
      mv_dc_reset()
      if ptype == 2
        s.u64[MV_FH] = 0
        s.u64[MV_FV] = 0
      end
    end
    while inc > 1
      mba += 1
      s.u64[MV_MBR] = mba / mbw
      s.u64[MV_MBC] = mba % mbw
      mv_predict()
      inc -= 1
    end
    mba += 1
  end
  s.u64[MV_MBA] = mba
  if mba u>= mbw * s.u64[MV_MBH]
    ret
  end
  s.u64[MV_MBR] = mba / mbw
  s.u64[MV_MBC] = mba % mbw
  tt = MVT_TI
  if ptype == 2
    tt = MVT_TP
  end
  if ptype == 3
    tt = MVT_TB
  end
  mt = mq_vlc(tt)
  intra = mt & 1
  s.u64[MV_INTRA] = intra
  s.u64[MV_FSET] = mt & 8
  s.u64[MV_BSET] = mt & 4
  if (mt & 16) != 0
    s.u64[MV_QS] = mq_bits(5)
  end
  if intra != 0
    s.u64[MV_FH] = 0
    s.u64[MV_FV] = 0
    s.u64[MV_BH] = 0
    s.u64[MV_BV] = 0
  else
    mv_dc_reset()
    if (mt & 8) != 0
      rs = s.u64[MV_FRS]
      s.u64[MV_FH] = mv_vector(rs, s.u64[MV_FH])
      s.u64[MV_FV] = mv_vector(rs, s.u64[MV_FV])
    else
      if ptype == 2
        s.u64[MV_FH] = 0
        s.u64[MV_FV] = 0
      end
    end
    if (mt & 4) != 0
      rs = s.u64[MV_BRS]
      s.u64[MV_BH] = mv_vector(rs, s.u64[MV_BH])
      s.u64[MV_BV] = mv_vector(rs, s.u64[MV_BV])
    end
    mv_predict()
  end
  cbp = 0
  if (mt & 2) != 0
    cbp = mq_vlc(MVT_CBP)
  else
    if intra != 0
      cbp = 63
    end
  end
  for blk 0 6
    if ((cbp << blk) & 32) != 0
      mv_block(blk)
    end
  end
endfn

; a row of macroblocks, or a piece of one or of several
fn mv_slice sl:i64
  s = static MVS
  size = s.u64[MV_MBW] * s.u64[MV_MBH]
  s.u64[MV_BEGIN] = 1
  s.u64[MV_MBA] = (sl - 1) * s.u64[MV_MBW] - 1
  s.u64[MV_FH] = 0
  s.u64[MV_FV] = 0
  s.u64[MV_BH] = 0
  s.u64[MV_BV] = 0
  mv_dc_reset()
  s.u64[MV_QS] = mq_bits(5)
  while mq_bits(1) != 0
    s.u64[MQ_POS] = s.u64[MQ_POS] + 8
  end
  lim = s.u64[MQ_LIM]
  loop
    mv_mb()
    if s.u64[MV_MBA] >= size - 1
      break
    end
    pos = s.u64[MQ_POS]
    if pos >= lim
      break
    end
    ; 23 bits of nothing: the slice is over
    s.u64[MQ_LIM] = lim + 32
    t = mq_bits(23)
    s.u64[MQ_LIM] = lim
    s.u64[MQ_POS] = pos
    if t == 0
      break
    end
  end
endfn

; the picture whose bytes are MVB[p .. e), p after its start code. The answer is its kind (1: whole in itself, 2: leans on the one
; before, 3: on the ones before and after), or 0 when it was left out
fn mv_picture p:i64 e:i64 -> i64
  s = static MVS
  b = static MVB
  s.u64[MQ_POS] = p * 8 + 10
  s.u64[MQ_LIM] = e * 8
  ptype = mq_bits(3)
  s.u64[MQ_POS] = s.u64[MQ_POS] + 16
  if ptype < 1
    ret 0
  end
  if ptype > 3
    ret 0
  end
  refs = s.u64[MV_REFS]
  if ptype != 1
    if refs == 0
      ret 0
    end
    s.u64[MV_FFULL] = mq_bits(1)
    fc = mq_bits(3)
    if fc == 0
      ret 0
    end
    s.u64[MV_FRS] = fc - 1
  end
  if ptype == 3
    ; without both neighbours it cannot be made, unless the file says this run of pictures leans on nothing before it
    if refs < 2
      if s.u64[MV_CLOSED] == 0
        ret 0
      end
    end
    s.u64[MV_BFULL] = mq_bits(1)
    fc = mq_bits(3)
    if fc == 0
      ret 0
    end
    s.u64[MV_BRS] = fc - 1
  end
  s.u64[MV_TYPE] = ptype
  tmp = s.u64[MV_FWD]
  if ptype != 3
    s.u64[MV_FWD] = s.u64[MV_BWD]
  end
  size = s.u64[MV_MBW] * s.u64[MV_MBH]
  s.u64[MV_MBA] = 0 - 1
  i = (s.u64[MQ_POS] + 7) >> 3
  while i + 3 < e
    c = b[i + 2]
    if c > 1
      i += 3
    else
      if (b[i] | b[i + 1]) == 0
        if c == 1
          c = b[i + 3]
          if c >= 1
            if c <= 0xaf
              s.u64[MQ_POS] = (i + 4) * 8
              mv_slice(c)
              if s.u64[MV_MBA] >= size - 1
                break
              end
              i = imax(i + 1, (s.u64[MQ_POS] >> 3) - 3)
              if i > e
                i = e
              end
            end
          end
        end
      end
      i += 1
    end
  end
  if ptype != 3
    s.u64[MV_BWD] = s.u64[MV_CUR]
    s.u64[MV_CUR] = tmp
    s.u64[MV_REFS] = refs + 1
  end
  ret ptype
endfn

; what the file says of all its pictures: their size and pace, and the weights of a block. p: after the start code in MVB
fn mv_sequence p:i64
  s = static MVS
  q = static MVQ
  z = static MVZ
  s.u64[MQ_POS] = p * 8
  s.u64[MQ_LIM] = s.u64[MV_BLEN] * 8
  w = mq_bits(12)
  h = mq_bits(12)
  par = mq_bits(4)
  fr = mq_bits(4)
  br = mq_bits(18)
  s.u64[MQ_POS] = s.u64[MQ_POS] + 12
  if mq_bits(1) != 0
    for i 0 64
      q.u64[z[i]] = mq_bits(8)
    end
  else
    for i 0 64
      q.u64[i] = z[64 + i]
    end
  end
  if mq_bits(1) != 0
    for i 0 64
      q.u64[64 + z[i]] = mq_bits(8)
    end
  else
    for i 0 64
      q.u64[64 + i] = 16
    end
  end
  mbw = (w + 15) >> 4
  mbh = (h + 15) >> 4
  ok = 1
  if w == 0
    ok = 0
  end
  if h == 0
    ok = 0
  end
  if mbw * mbh > MV_MAXMB
    ok = 0
  end
  if mbw > 128
    ok = 0
  end
  if s.u64[MQ_POS] > s.u64[MQ_LIM]
    ok = 0
  end
  if ok == 0
    s.u64[MV_HAVE] = 0
    ret
  end
  if s.u64[MV_HAVE] != 0
    if w == s.u64[MV_W]
      if h == s.u64[MV_H]
        ret
      end
    end
  end
  ; a new size: what was shown before is of no used
  s.u64[MV_HAVE] = 1
  s.u64[MV_REFS] = 0
  s.u64[MV_HASREF] = 0
  s.u64[MV_W] = w
  s.u64[MV_H] = h
  s.u64[MV_MBW] = mbw
  s.u64[MV_MBH] = mbh
  s.u64[MV_LW] = mbw * 16
  s.u64[MV_LH] = mbh * 16
  s.u64[MV_FR] = mbw * mbh * 384 + 4096
  s.u64[MV_PAR] = par
  s.u64[MV_BR] = br
  n = 25
  d = 1
  if fr == 1
    n = 24000
    d = 1001
  end
  if fr == 2
    n = 24
  end
  if fr == 4
    n = 30000
    d = 1001
  end
  if fr == 5
    n = 30
  end
  if fr == 6
    n = 50
  end
  if fr == 7
    n = 60000
    d = 1001
  end
  if fr == 8
    n = 60
  end
  s.u64[MV_FPSN] = n
  s.u64[MV_FPSD] = d
  mv_shape(w, h, par)
endfn

; the shape on a screen of square dots: the file says how tall a dot is for its width, in 10000ths
fn mv_shape w:i64 h:i64 par:i64
  s = static MVS
  r = 10000
  if par == 2
    r = 6735
  end
  if par == 3
    r = 7031
  end
  if par == 4
    r = 7615
  end
  if par == 5
    r = 8055
  end
  if par == 6
    r = 8437
  end
  if par == 7
    r = 8935
  end
  if par == 8
    r = 9157
  end
  if par == 9
    r = 9815
  end
  if par == 10
    r = 10255
  end
  if par == 11
    r = 10695
  end
  if par == 12
    r = 10950
  end
  if par == 13
    r = 11575
  end
  if par == 14
    r = 12015
  end
  ; keep the taller side as the file has it
  if r <= 10000
    s.u64[MV_DW] = imax(1, (w * 10000 + r / 2) / r)
    s.u64[MV_DH] = h
  else
    s.u64[MV_DW] = w
    s.u64[MV_DH] = imax(1, (h * r + 5000) / 10000)
  end
endfn

; the time the packet says for the picture that was just gathered, in 90000ths of a second, or -1 when its packet does not speak of
; it; where that packet lies goes to MV_UPOS
fn mv_when -> i64
  s = static MVS
  u = s.u64[MV_UNIT0]
  best = 0 - 1
  at = s.u64[MV_PREVU]
  for k 0 4
    o = s.u64[MV_PTSR + k * 3]
    if o <= u
      if o > at
        at = o
        best = k
      end
    end
  end
  if best < 0
    ret 0 - 1
  end
  s.u64[MV_UPOS] = s.u64[MV_PTSR + best * 3 + 2]
  ret s.u64[MV_PTSR + best * 3 + 1]
endfn

; after going to another place: when is the first picture due? Its packet may say; if not, a later picture of the same run whose packet
; does say tells it, for each picture carries its number in the run. made: the picture was worked out; tr: its number
fn mv_first made:i64 tr:i64
  s = static MVS
  st = s.u64[MV_FIRST]
  if st == 1
    if made == 0
      ret
    end
    s.u64[MV_TR0] = tr
    s.u64[MV_UPOS] = 0 - 1
    t = mv_when()
    if t >= 0
      s.u64[MV_T0] = (t - s.u64[MV_VPTS0]) / 90
      s.u64[MV_FIRST] = 0
    else
      s.u64[MV_FIRST] = 2
      if s.u64[MV_LPTS] >= 0
        s.u64[MV_T0] = (s.u64[MV_LPTS] - s.u64[MV_VPTS0]) / 90
      end
    end
    ret
  end
  keep = s.u64[MV_UPOS]
  t = mv_when()
  s.u64[MV_UPOS] = keep
  if t >= 0
    s.u64[MV_T0] = (t - s.u64[MV_VPTS0]) / 90 - (tr - s.u64[MV_TR0]) * 1000 * s.u64[MV_FPSD] / s.u64[MV_FPSN]
    s.u64[MV_FIRST] = 0
  end
endfn

; work out the next picture in the file. The answer is its kind, or 0 at the end
fn mv_unit -> i64
  s = static MVS
  b = static MVB
  loop
    ; what has been gone through makes room
    used = s.u64[MV_BUSE]
    n = s.u64[MV_BLEN] - used
    if used > 0
      for k 0 n
        b[k] = b[k + used]
      end
      s.u64[MV_BLEN] = n
      s.u64[MV_BUSE] = 0
      s.u64[MV_UNIT0] = s.u64[MV_UNIT0] - used
      s.u64[MV_PREVU] = s.u64[MV_PREVU] - used
      for k 0 4
        s.u64[MV_PTSR + k * 3] = s.u64[MV_PTSR + k * 3] - used
      end
    end
    i = mv_scan(0)
    if i < 0
      if s.u64[MV_BLEN] + 65536 > MV_CAP
        ; a megabyte without a start: not pictures
        s.u64[MV_BLEN] = 0
      else
        ret 0
      end
    else
      c = b[i + 3]
      used = i + 4
      if s.u64[MV_INUNIT] == 0
        s.u64[MV_UNIT0] = i
        if c == 0
          s.u64[MV_INUNIT] = 1
        end
        if c == 0xb3
          s.u64[MV_INUNIT] = 1
        end
        if c == 0xb8
          s.u64[MV_INUNIT] = 1
        end
      end
      if c == 0xb3
        while s.u64[MV_BLEN] < i + 160
          if mv_more() <= 0
            break
          end
        end
        mv_sequence(i + 4)
        s.u64[MV_SYNC] = 0
      end
      if c == 0xb5
        if s.u64[MV_PICS] == 0
          s.u64[MV_MPEG2] = 1
        end
      end
      if c == 0xb8
        while s.u64[MV_BLEN] < i + 16
          if mv_more() <= 0
            break
          end
        end
        s.u64[MV_CLOSED] = (b[i + 7] >> 6) & 1
        s.u64[MV_SYNC] = 0
        if s.u64[MV_FIRST] == 2
          s.u64[MV_FIRST] = 0
        end
      end
      r = 0
      pic = 0
      if c == 0
        pic = 1
        ; the picture runs up to the next picture or the next of what stands between pictures
        j = i + 4
        e = 0
        loop
          e = mv_scan(j)
          if e < 0
            e = s.u64[MV_BLEN]
            for k 0 8
              b[e + k] = 0
            end
            break
          end
          c = b[e + 3]
          if c == 0
            break
          end
          if c == 0xb3
            break
          end
          if c == 0xb7
            break
          end
          if c == 0xb8
            break
          end
          j = e + 4
        end
        used = e
        if s.u64[MV_SYNC] == 0
          if s.u64[MV_HAVE] != 0
            if s.u64[MV_MPEG2] == 0
              r = mv_picture(i + 4, e)
            end
          end
        end
      end
      s.u64[MV_BUSE] = used
      if r != 0
        s.u64[MV_PICS] = s.u64[MV_PICS] + 1
      end
      if pic == 1
        if s.u64[MV_FIRST] != 0
          mv_first(r, (b[i + 4] << 2) | (b[i + 5] >> 6))
        end
        s.u64[MV_PREVU] = s.u64[MV_UNIT0]
        s.u64[MV_INUNIT] = 0
      end
      if r != 0
        ret r
      end
    end
  end
  ret 0
endfn

fn mpg_frame -> i64
  s = static MVS
  loop
    r = mv_unit()
    if r == 0
      if s.u64[MV_HASREF] != 0
        s.u64[MV_HASREF] = 0
        s.u64[MV_SHOW] = s.u64[MV_BWD]
        s.u64[MV_NUM] = s.u64[MV_NUM] + 1
        ret 1
      end
      ret 0
    end
    if r == 3
      s.u64[MV_SHOW] = s.u64[MV_CUR]
      s.u64[MV_NUM] = s.u64[MV_NUM] + 1
      ret 1
    end
    if s.u64[MV_HASREF] != 0
      s.u64[MV_SHOW] = s.u64[MV_FWD]
      s.u64[MV_NUM] = s.u64[MV_NUM] + 1
      ret 1
    end
    s.u64[MV_HASREF] = 1
  end
  ret 0
endfn

; ---- the sound of the film, as a sound file for media/snd.p ----
; bring the sound's bytes from off into SNIN; the answer is how many
fn mpg_snd_pull off:i64 -> i64
  s = static MVS
  w = static SNIN
  if s.u64[MV_HASA] == 0
    ret 0
  end
  if off u>= 0x8000000000
    ret 0
  end
  ; go on from the latest place known that is not past off
  fp = s.u64[MA_BASE]
  es = 0
  for k 0 3
    t = s.u64[MA_FP + k * 2 + 1]
    if t <= off
      if t >= es
        es = t
        fp = s.u64[MA_FP + k * 2]
      end
    end
  end
  s.u64[MA_CK + 2] = s.u64[MA_CK]
  s.u64[MA_CK + 3] = s.u64[MA_CK + 1]
  n = 0
  seen = 0
  loop
    nx = mp_packet(1, fp, fp + 16777216)
    if nx < 0
      ; the end: now it is known how long the sound is
      sn_set(SN_SIZE, es)
      sn_set(SN_END, es)
      break
    end
    if s.u64[MV_PID] == s.u64[MV_AID]
      pl = s.u64[MV_PLEN]
      if es + pl > off
        if seen == 0
          seen = 1
          s.u64[MA_CK] = fp
          s.u64[MA_CK + 1] = es
        end
        a = imax(off, es)
        e = imin(off + SN_WIN, es + pl)
        q = s.u64[MV_PAY] - es
        for i a e
          w[i - off] = mv_u8(1, q + i)
        end
        n = e - off
        if es + pl >= off + SN_WIN
          break
        end
      end
      es += pl
    end
    fp = nx
  end
  s.u64[MA_FP] = fp
  s.u64[MA_ES] = es
  ret n
endfn

; look for sound from file place p on and make media/snd.p ready for it. The answer is SK_MP3, or 0 for a film without sound it reads
fn mpg_sound p:i64 -> i64
  s = static MVS
  for i 0 64
    sn_set(i, 0)
  end
  s.u64[MV_SND] = 0
  s.u64[MV_HASA] = 0
  s.u64[MV_AT0] = 0
  if s.u64[MV_PS] == 0
    ret 0
  end
  ; the first packet of sound within a few megabytes
  q = p
  lim = p + 4194304
  pts = 0 - 1
  found = 0
  loop
    q = mp_packet(1, q, lim)
    if q < 0
      break
    end
    id = s.u64[MV_PID]
    if (id & 0xe0) == 0xc0
      if s.u64[MV_AID] == 0
        s.u64[MV_AID] = id
      end
      if id == s.u64[MV_AID]
        found = 1
        if s.u64[MV_PPTS] >= 0
          pts = s.u64[MV_PPTS]
          break
        end
      end
    end
  end
  if found == 0
    ret 0
  end
  if pts >= 0
    if s.u64[MV_VPTS0] >= 0
      s.u64[MV_AT0] = (pts - s.u64[MV_VPTS0]) / 90
    end
  end
  s.u64[MA_BASE] = p
  s.u64[MA_FP] = p
  s.u64[MA_ES] = 0
  for i 0 4
    s.u64[MA_CK + i] = 0
  end
  s.u64[MA_CK] = p
  s.u64[MA_CK + 2] = p
  s.u64[MV_HASA] = 1
  ; a sound whose end is not known yet
  sn_set(SN_SIZE, 0x10000000000)
  k = mp3_open(0)
  sn_set(SN_TOTAL, 0)
  sn_set(SN_AT, 0)
  sn_set(SN_KIND, k)
  if k == 0
    s.u64[MV_HASA] = 0
  end
  s.u64[MV_SND] = k
  ; what sounds before the first picture is left out
  s.u64[MV_ASKIP] = 0
  if k != 0
    d = s.u64[MV_T0] - s.u64[MV_AT0]
    if d > 0
      s.u64[MV_ASKIP] = d * sn_get(SN_RATE) / 1000
      s.u64[MV_AT0] = s.u64[MV_T0]
    end
  end
  ret k
endfn

; the next piece of the film's sound: n frames wait in SNPCM as after snd_next; 0 at the end
fn mpg_snd_next -> i64
  s = static MVS
  o = static SNPCM
  if s.u64[MV_SND] == 0
    ret 0
  end
  loop
    n = mp3_next()
    if n <= 0
      break
    end
    skip = s.u64[MV_ASKIP]
    if skip == 0
      ret n
    end
    d = imin(skip, n)
    s.u64[MV_ASKIP] = skip - d
    n -= d
    if n > 0
      nch = sn_get(SN_CHN)
      k = n * nch
      for i 0 k
        o.u16[i] = o.u16[i + d * nch]
      end
      ret n
    end
  end
  ret 0
endfn

; ---- from the start, or from another place ----
; begin again at file place p; sync 1: leave pictures out until a place where they can start
fn mv_restart p:i64 sync:i64
  s = static MVS
  s.u64[MV_VPOS] = p
  s.u64[MV_BLEN] = 0
  s.u64[MV_BUSE] = 0
  s.u64[MV_SYNC] = sync
  s.u64[MV_REFS] = 0
  s.u64[MV_HASREF] = 0
  s.u64[MV_CLOSED] = 0
  s.u64[MV_NUM] = 0
  s.u64[MV_LPTS] = 0 - 1
  s.u64[MV_FIRST] = sync
  s.u64[MV_T0] = 0
  s.u64[MV_INUNIT] = 0
  s.u64[MV_PREVU] = 0 - 0x10000000000
  s.u64[MV_UPOS] = 0 - 1
  for k 0 4
    s.u64[MV_PTSR + k * 3] = 0 - 0x20000000000
  end
endfn

fn mpg_open size:i64 -> i64
  s = static MVS
  for i 0 128
    s.u64[i] = 0
  end
  mpg_tables()
  s.u64[MV_SIZE] = size
  s.u64[MV_VPTS0] = 0 - 1
  s.u64[MV_APTS0] = 0 - 1
  s.u64[MV_CUR] = 0
  s.u64[MV_FWD] = 1
  s.u64[MV_BWD] = 2
  ; a film begins, within a little, with a pack of a program stream or with what is said of all the pictures
  a = 0xffffff
  p = 0
  lim = imin(size, 262144)
  kind = 0
  while p < lim
    a = ((a << 8) | mv_u8(0, p)) & 0xffffffff
    p += 1
    if a == 0x1ba
      kind = 1
      break
    end
    if a == 0x1b3
      kind = 2
      break
    end
  end
  if kind == 0
    ret 0
  end
  p -= 4
  s.u64[MV_PS] = 2 - kind
  s.u64[MV_P0] = p
  mv_restart(p, 0)
  if mv_unit() == 0
    ret 0
  end
  if s.u64[MV_MPEG2] != 0
    ret 0
  end
  mv_restart(p, 0)
  s.u64[MV_PICS] = 1
  ; how long: from the last time written near the end, or from the pace of the bytes
  ms = 0
  if kind == 1
    if s.u64[MV_VPTS0] >= 0
      q = imax(p, size - 524288)
      last = 0 - 1
      loop
        q = mp_packet(0, q, size)
        if q < 0
          break
        end
        if s.u64[MV_PID] == s.u64[MV_VID]
          if s.u64[MV_PPTS] > last
            last = s.u64[MV_PPTS]
          end
        end
      end
      if last > s.u64[MV_VPTS0]
        ms = (last - s.u64[MV_VPTS0]) / 90 + 1000 * s.u64[MV_FPSD] / s.u64[MV_FPSN]
      end
    end
  else
    br = s.u64[MV_BR]
    if br != 0
      if br != 0x3ffff
        ms = (size - p) * 20 / br
      end
    end
  end
  s.u64[MV_MS] = ms
  mpg_sound(p)
  ret 1
endfn

fn mpg_seek ms:i64 -> i64
  s = static MVS
  size = s.u64[MV_SIZE]
  p0 = s.u64[MV_P0]
  p = p0
  if s.u64[MV_PS] == 0
    if ms > 0
      if s.u64[MV_MS] > 0
        p = p0 + (size - p0) * imin(ms, s.u64[MV_MS]) / s.u64[MV_MS]
      end
    end
  else
    if ms > 500
      if s.u64[MV_VPTS0] >= 0
        want = s.u64[MV_VPTS0] + (ms - 500) * 90
        hi = size
        for it 0 48
          if hi - p < 65536
            break
          end
          mid = (p + hi) / 2
          t = mp_time(mid, hi)
          if t < 0
            hi = mid
          else
            if t <= want
              p = mid
            else
              hi = mid
            end
          end
        end
      end
    end
  end
  ; when no picture starts from there to the end, try from earlier
  got = 0
  for turn 0 8
    sync = 1
    if p == p0
      sync = 0
    end
    mv_restart(p, sync)
    if s.u64[MV_PS] == 0
      if sync == 1
        s.u64[MV_T0] = (p - p0) * s.u64[MV_MS] / imax(1, size - p0)
      end
    end
    got = mpg_frame()
    if got != 0
      break
    end
    if p == p0
      break
    end
    p = imax(p0, p - 262144 * (turn + 1))
  end
  if s.u64[MV_UPOS] >= 0
    p = s.u64[MV_UPOS]
  end
  mpg_sound(p)
  if got == 0
    ret 0 - 1
  end
  ret s.u64[MV_T0]
endfn

; ---- the picture as dots of red, green and blue ----
; the brightness between four dots: e holds the dot to the left and how far to go right, yf how far to go down, in 256ths
fn mv_blend f:buf r0:i64 r1:i64 e:i64 yf:i64 -> i64
  xi = e & 0xffff
  xf = e >> 16
  a = f[r0 + xi] * (256 - xf) + f[r0 + xi + 1] * xf
  b = f[r1 + xi] * (256 - xf) + f[r1 + xi + 1] * xf
  ret (a * (256 - yf) + b * yf + 32768) >> 16
endfn

; row y of what is shown, from row yi of the picture, whose first dot stands in f at MV_FBY and whose colours start at MV_FBC
fn mv_row f:buf y:i64 yi:i64 yf:i64 ow:i64
  xm = static MVXM
  pix = static MVPIX
  lw = mv_get(MV_LW)
  r0 = mv_get(MV_FBY) + yi * lw
  r1 = r0
  if yi + 1 < mv_get(MV_H)
    r1 = r0 + lw
  end
  cb0 = mv_get(MV_FBC) + (yi >> 1) * (lw >> 1)
  cr0 = cb0 + ((lw * mv_get(MV_LH)) >> 2)
  o = y * 640
  for x 0 ow
    e = xm.u64[x]
    xi = e & 0xffff
    yy = 0
    if (yf | (e >> 16)) == 0
      yy = f[r0 + xi]
    else
      yy = mv_blend(f, r0, r1, e, yf)
    end
    yy = sar((yy - 16) * 76309, 16)
    u = f[cb0 + (xi >> 1)] - 128
    v = f[cr0 + (xi >> 1)] - 128
    r = yy + sar(v * 104597, 16)
    g = yy - sar(u * 25674 + v * 53278, 16)
    b = yy + sar(u * 132201, 16)
    if r u> 255
      if r < 0
        r = 0
      else
        r = 255
      end
    end
    if g u> 255
      if g < 0
        g = 0
      else
        g = 255
      end
    end
    if b u> 255
      if b < 0
        b = 0
      else
        b = 255
      end
    end
    pix.u32[o + x] = (r << 16) | (g << 8) | b
  end
endfn

fn mpg_show ow:i64 oh:i64 smooth:i64
  f = static MVF
  fb = mv_get(MV_SHOW) * mv_get(MV_FR)
  mv_set(MV_FBY, fb)
  mv_set(MV_FBC, fb + mv_get(MV_LW) * mv_get(MV_LH))
  mv_show(f, ow, oh, smooth)
endfn

fn mv_show f:buf ow:i64 oh:i64 smooth:i64
  xm = static MVXM
  w = mv_get(MV_W)
  h = mv_get(MV_H)
  if mv_get(MV_HAVE) == 0
    ret
  end
  ow = clamp(ow, 1, 640)
  oh = clamp(oh, 1, 480)
  if ow == w
    if oh == h
      smooth = 0
    end
  end
  for x 0 ow
    if smooth == 0
      xm.u64[x] = x * w / ow
    else
      fx = imax(0, (2 * x + 1) * w * 128 / ow - 128)
      if (fx >> 8) >= w - 1
        fx = (w - 1) << 8
      end
      xm.u64[x] = (fx >> 8) | ((fx & 255) << 16)
    end
  end
  for y 0 oh
    if smooth == 0
      mv_row(f, y, y * h / oh, 0, ow)
    else
      fy = imax(0, (2 * y + 1) * h * 128 / oh - 128)
      if (fy >> 8) >= h - 1
        fy = (h - 1) << 8
      end
      mv_row(f, y, fy >> 8, fy & 255, ow)
    end
  end
endfn
