; media/h264.p: H.264 video (ITU-T H.264, also called AVC or MPEG-4 part 10) out of an MP4 file: the settings, the slices' headers, which
; pictures are kept to lean on and the order they are shown in. media/h264mb.p reads the blocks of a slice and media/h264px.p makes their
; dots. Whole numbers only, no allocation; what comes out is what the standard says, bit for bit.
;   Read: the Baseline, Main and High kinds with 8 bits a dot and colour at half size (or none), whole frames, up to 8160 blocks of
;   16 x 16 (1920 x 1088). Refused: interlaced films, 10 bits, 4:2:2 and 4:4:4, blocks in another order (FMO).
;   k = h2_open              mp4_open (media/mp4.p) has read the file: 1 when its pictures are H.264 this reads
;   r = h2_frame             1: the next picture to show is in H2F at h2_g(HK_SHOW) * h2_g(HK_FSZ), due at h2_g(HK_DUE) ms; 0: the end
;   t = h2_seek ms           go to the last picture at or before ms that stands alone; the pictures before ms are left out
; A sample of the file is one picture: its pieces (NAL units) have their length in front. Each is copied into H2B without the bytes that
; only keep the start codes apart. The file's own times say when a picture is due; the pictures' own numbers say in which order they come.
; Every number is checked against what the tables hold before it is used, so a damaged film ends in spoilt pictures, never in a fault.
static H2S 2048
static H2B 2097216
; the settings said for all pictures (32 of them) and for some (256), 64 numbers each; their quantiser matrices, 224 bytes each
static H2SP 16384
static H2PP 131072
static H2SL 64512
static H2CY 65536
; the matrices in force and what a value is multiplied by, for each quantiser: 6 kinds of 4 x 4, then 2 of 8 x 8
static H2WL 224
static H2DQ 46592
; the pictures kept: 40 of 16 numbers
static H2FR 5120
static H2RL 1024
static H2KEY 320
static H2WT 3072
static H2IW 8448
static H2MM 1056
static H2F 21934336
; for each block of 16 x 16: 16 bytes (HB_), and the slice it belongs to + 1 (0: not worked out yet)
static H2MB 130560
static H2MS 16384
const HB_TY 0         ; what it is, below
const HB_CBP 1
const HB_QP 2
const HB_T8 3
const HB_CPM 4
const HB_DC 5        ; which of its three DC blocks hold values
const HB_IDC 6       ; the edge filter: 1 off, 2 not over the slice's edge; its two offsets + 12
const HB_OA 7
const HB_OB 8
const HB_QC 9        ; the quantisers of the two colours
const HB_QR 10
const HT_I4 1
const HT_I8 2
const HT_I16 3
const HT_PCM 4
const HT_P 5
const HT_PSKIP 6
const HT_B 7
const HT_BDIR 8
const HT_BSKIP 9
; ---- the numbers of H2S
const HK_BP 0        ; the bit to read next and how many there are
const HK_BN 1
const HK_ERR 2
const HK_CV 3        ; the arithmetic coder: value, range, spare bits, next byte
const HK_CR 4
const HK_CK 5
const HK_CB 6
const HK_INIT 7
const HK_NLS 8       ; bytes of a length
const HK_SPS 9       ; in force: settings (id + 1), blocks across and down
const HK_PPS 10
const HK_MW 11
const HK_MH 12
const HK_MBS 13
const HK_GW 14       ; small blocks (4 x 4) across
const HK_LW 15       ; dots across a stored picture
const HK_FSZ 16
const HK_YSZ 17
const HK_CSZ 18
const HK_NF 19       ; pictures there is room for
const HK_DPB 20
const HK_REOR 21
const HK_CUR 22      ; the picture being made
const HK_SHOW 23     ; the one shown (its place + 1 in HK_SHOWN)
const HK_SHOWN 24
const HK_DUE 25
const HK_NEXT 26     ; the sample to read next
const HK_FROM 27     ; pictures due before this are not shown
const HK_EPOCH 28
const HK_PTS 29
const HK_FIRST 30    ; a slice of this sample was read
const HK_NALT 31
const HK_NRI 32
const HK_STYPE 33    ; 0 P, 1 B, 2 I
const HK_FN 34
const HK_PFN 35      ; the frame number of the reference before
const HK_PMSB 36
const HK_PLSB 37
const HK_FNOFF 38
const HK_PFNO 39
const HK_POC 40
const HK_IDR 41
const HK_N0 42       ; pictures in the two lists
const HK_N1 43
const HK_SDIR 44     ; the neighbours say the vectors of a block without (else the times)
const HK_CABAC 45
const HK_CINI 46
const HK_QP 47
const HK_IDC 48
const HK_OA 49
const HK_OB 50
const HK_WP 51       ; weights: 0 none, 1 said, 2 from the times
const HK_LWD 52
const HK_CWD 53
const HK_SN 54       ; slices so far in this picture
const HK_MB 55
const HK_MX 56
const HK_MY 57
const HK_G 58
const HK_AL 59       ; the neighbours that are in this slice: left, above, above right, above left
const HK_AT 60
const HK_ATR 61
const HK_ATL 62
const HK_T8 63
const HK_LQD 64
const HK_RA 65
const HK_MA 66
const HK_RB 67
const HK_MVB 68
const HK_RC 69
const HK_MC 70
const HK_D8 71
const HK_PT8 72
const HK_CIP 73
const HK_QOC 74
const HK_QOR 75
const HK_NMM 76
const HK_LONG 77     ; an IDR picture is kept for long
const HK_COLS 78
const HK_COLSH 79    ; the first of the second list is kept for short
const HK_SKIPN 80
const HK_QPC 81
const HK_QPR 82
const HK_IL 83       ; the neighbours a block that stands alone may lean on
const HK_IT 84
const HK_ITR 85
const HK_ITL 86
const HK_DQSET 87
const HK_FAST 88     ; 1: leave out pictures nothing leans on, 2: and the edge filter
const HK_MMCO5 89
const HK_POCT 90
const HK_FNBITS 91
const HK_CBPV 92
const HK_LEFTOUT 93
const HK_SEL 94
const HK_VER 95
; ---- a picture kept
const HF_REF 0       ; 0 no, 1 for short, 2 for long
const HF_FN 1
const HF_PN 2
const HF_LT 3
const HF_POC 4
const HF_OUT 5       ; waits to be shown
const HF_KEY 6
const HF_PTS 7
const HF_HAS 8       ; it holds dots
const HF_COL 9
; ---- settings for all pictures
const SP_OK 0
const SP_PROF 1
const SP_LEVEL 2
const SP_MONO 3
const SP_FNB 4
const SP_POCT 5
const SP_POCB 6
const SP_DZ 7
const SP_ONR 8
const SP_OTB 9
const SP_NCYC 10
const SP_REFS 11
const SP_GAPS 12
const SP_MW 13
const SP_MH 14
const SP_D8 15
const SP_CL 16
const SP_CR 17
const SP_CT 18
const SP_CB 19
const SP_SARW 20
const SP_SARH 21
const SP_REOR 22
const SP_DPB 23
const SP_MAT 24
const SP_CSUM 25
const SP_MODE 32
; ---- settings for some
const PP_OK 0
const PP_SPS 1
const PP_CABAC 2
const PP_POCP 3
const PP_N0 4
const PP_N1 5
const PP_WP 6
const PP_WB 7
const PP_QP 8
const PP_QOC 9
const PP_DFC 10
const PP_CIP 11
const PP_RED 12
const PP_T8 13
const PP_QOR 14
const PP_MAT 15
const PP_MODE 32

fn h2_g i:i64 -> i64
  s = static H2S
  ret s.u64[i]
endfn

fn h2_set i:i64 v:i64
  s = static H2S
  s.u64[i] = v
endfn

fn h2_err
  s = static H2S
  s.u64[HK_ERR] = 1
endfn

; ---------------------------------------------------------------- bits
; the next n bits (up to 32), not taken yet
fn h2_peek n:i64 -> i64
  s = static H2S
  b = static H2B
  p = s.u64[HK_BP]
  o = p >> 3
  v = (b[o] << 32) | (b[o + 1] << 24) | (b[o + 2] << 16) | (b[o + 3] << 8) | b[o + 4]
  ret (v >> (40 - (p & 7) - n)) & ((1 << n) - 1)
endfn

fn h2_skip n:i64
  s = static H2S
  p = s.u64[HK_BP] + n
  if p > s.u64[HK_BN]
    p = s.u64[HK_BN]
    s.u64[HK_ERR] = 1
  end
  s.u64[HK_BP] = p
endfn

fn h2_bits n:i64 -> i64
  if n == 0
    ret 0
  end
  v = h2_peek(n)
  h2_skip(n)
  ret v
endfn

fn h2_ue -> i64
  v = h2_peek(32)
  if v == 0
    h2_err()
    ret 0
  end
  n = 0
  while v < 0x80000000
    v = v << 1
    n += 1
  end
  h2_skip(n)
  ret h2_bits(n + 1) - 1
endfn

fn h2_se -> i64
  v = h2_ue()
  if v & 1 != 0
    ret (v + 1) >> 1
  end
  ret 0 - (v >> 1)
endfn

; ---------------------------------------------------------------- the settings
fn h2_sg id:i64 k:i64 -> i64
  t = static H2SP
  ret t.u64[id * 64 + k]
endfn

fn h2_ss id:i64 k:i64 v:i64
  t = static H2SP
  t.u64[id * 64 + k] = v
endfn

fn h2_pg id:i64 k:i64 -> i64
  t = static H2PP
  ret t.u64[id * 64 + k]
endfn

fn h2_ps id:i64 k:i64 v:i64
  t = static H2PP
  t.u64[id * 64 + k] = v
endfn

; the n matrices of a setting: their bytes from base on in H2SL. The way each is said comes back two bits each: 0 as the one before, 1 the
; standard's own, 2 here
fn h2_lists base:i64 n:i64 -> i64
  l = static H2SL
  z = static H2TSC
  modes = 0
  for i 0 n
    if h2_bits(1) != 0
      m = 2
      sz = 16
      o = base + i * 16
      zo = 0
      if i >= 6
        sz = 64
        o = base + 96 + (i - 6) * 64
        zo = 64
      end
      last = 8
      nx = 8
      for j 0 sz
        if nx != 0
          nx = (last + h2_se() + 256) & 255
          if j == 0
            if nx == 0
              m = 1
              break
            end
          end
        end
        if nx != 0
          last = nx
        end
        l[o + z[zo + j]] = last
      end
      modes = modes | (m << (i * 2))
    end
  end
  ret modes
endfn

fn h2_hrd
  n = h2_ue() + 1
  if n > 32
    h2_err()
    ret
  end
  x = h2_bits(8)
  for i 0 n
    x = h2_ue()
    x = h2_ue()
    x = h2_bits(1)
  end
  x = h2_bits(20)
endfn

fn h2_vui id:i64
  if h2_bits(1) != 0
    k = h2_bits(8)
    w = 0
    h = 0
    if k == 255
      w = h2_bits(16)
      h = h2_bits(16)
    else
      ; the shapes that have a number
      if k == 2
        w = 12
        h = 11
      end
      if k == 3
        w = 10
        h = 11
      end
      if k == 4
        w = 16
        h = 11
      end
      if k == 5
        w = 40
        h = 33
      end
      if k == 14
        w = 4
        h = 3
      end
      if k == 15
        w = 3
        h = 2
      end
    end
    h2_ss(id, SP_SARW, w)
    h2_ss(id, SP_SARH, h)
  end
  if h2_bits(1) != 0
    x = h2_bits(1)
  end
  if h2_bits(1) != 0
    x = h2_bits(4)
    if h2_bits(1) != 0
      x = h2_bits(24)
    end
  end
  if h2_bits(1) != 0
    x = h2_ue()
    x = h2_ue()
  end
  if h2_bits(1) != 0
    x = h2_bits(32)
    x = h2_bits(32)
    x = h2_bits(1)
  end
  a = h2_bits(1)
  if a != 0
    h2_hrd()
  end
  b = h2_bits(1)
  if b != 0
    h2_hrd()
  end
  if a | b != 0
    x = h2_bits(1)
  end
  x = h2_bits(1)
  if h2_bits(1) != 0
    x = h2_bits(1)
    x = h2_ue()
    x = h2_ue()
    x = h2_ue()
    x = h2_ue()
    r = h2_ue()
    d = h2_ue()
    if h2_g(HK_ERR) == 0
      if d <= 16
        if r <= d
          h2_ss(id, SP_REOR, r)
          h2_ss(id, SP_DPB, imax(d, 1))
        end
      end
    end
  end
endfn

fn h2_sps
  s = static H2S
  prof = h2_bits(8)
  x = h2_bits(8)
  level = h2_bits(8)
  id = h2_ue()
  if id > 31
    ret
  end
  for i 0 64
    h2_ss(id, i, 0)
  end
  s.u64[HK_VER] = s.u64[HK_VER] + 1
  h2_ss(id, SP_PROF, prof)
  h2_ss(id, SP_LEVEL, level)
  hi = 0
  if prof == 100
    hi = 1
  end
  if prof == 110
    hi = 1
  end
  if prof == 122
    hi = 1
  end
  if prof == 244
    hi = 1
  end
  if prof == 44
    hi = 1
  end
  if prof == 83
    hi = 1
  end
  if prof == 86
    hi = 1
  end
  if prof == 118
    hi = 1
  end
  if prof == 128
    hi = 1
  end
  if hi != 0
    c = h2_ue()
    if c > 1
      ret
    end
    if c == 0
      h2_ss(id, SP_MONO, 1)
    end
    if h2_ue() != 0
      ret
    end
    if h2_ue() != 0
      ret
    end
    if h2_bits(1) != 0
      ret
    end
    if h2_bits(1) != 0
      h2_ss(id, SP_MAT, 1)
      h2_ss(id, SP_MODE, h2_lists(id * 224, 8))
    end
  end
  n = h2_ue()
  if n > 12
    ret
  end
  h2_ss(id, SP_FNB, n + 4)
  t = h2_ue()
  h2_ss(id, SP_POCT, t)
  if t > 2
    ret
  end
  if t == 0
    n = h2_ue()
    if n > 12
      ret
    end
    h2_ss(id, SP_POCB, n + 4)
  end
  if t == 1
    cy = static H2CY
    h2_ss(id, SP_DZ, h2_bits(1))
    h2_ss(id, SP_ONR, h2_se())
    h2_ss(id, SP_OTB, h2_se())
    n = h2_ue()
    if n > 255
      ret
    end
    h2_ss(id, SP_NCYC, n)
    tot = 0
    for i 0 n
      v = h2_se()
      tot += v
      cy.u64[id * 256 + i] = tot
    end
    h2_ss(id, SP_CSUM, tot)
  end
  n = h2_ue()
  if n > 16
    ret
  end
  h2_ss(id, SP_REFS, n)
  h2_ss(id, SP_GAPS, h2_bits(1))
  w = h2_ue() + 1
  h = h2_ue() + 1
  if w > 240
    ret
  end
  if h > 240
    ret
  end
  if w * h > 8160
    ret
  end
  h2_ss(id, SP_MW, w)
  h2_ss(id, SP_MH, h)
  if h2_bits(1) == 0
    ; interlaced
    ret
  end
  h2_ss(id, SP_D8, h2_bits(1))
  if h2_bits(1) != 0
    a = h2_ue()
    b = h2_ue()
    c = h2_ue()
    d = h2_ue()
    if (a + b) * 2 < w * 16
      if (c + d) * 2 < h * 16
        h2_ss(id, SP_CL, a * 2)
        h2_ss(id, SP_CR, b * 2)
        h2_ss(id, SP_CT, c * 2)
        h2_ss(id, SP_CB, d * 2)
      end
    end
  end
  if s.u64[HK_ERR] != 0
    ret
  end
  ; how many pictures may wait or be leaned on, by the level
  m = 184320
  if level <= 50
    m = 110400
  end
  if level <= 42
    m = 34816
  end
  if level <= 41
    m = 32768
  end
  if level <= 32
    m = 20480
  end
  if level <= 31
    m = 18000
  end
  if level <= 30
    m = 8100
  end
  if level <= 21
    m = 4752
  end
  if level <= 20
    m = 2376
  end
  if level <= 11
    m = 900
  end
  if level <= 10
    m = 396
  end
  h2_ss(id, SP_DPB, clamp(m / (w * h), 1, 16))
  h2_ss(id, SP_REOR, 0 - 1)
  if h2_bits(1) != 0
    h2_vui(id)
    s.u64[HK_ERR] = 0
  end
  if h2_sg(id, SP_DPB) < h2_sg(id, SP_REFS)
    h2_ss(id, SP_DPB, h2_sg(id, SP_REFS))
  end
  if h2_sg(id, SP_REOR) < 0
    h2_ss(id, SP_REOR, h2_sg(id, SP_DPB))
    if t == 2
      h2_ss(id, SP_REOR, 0)
    end
  end
  h2_ss(id, SP_OK, 1)
endfn

fn h2_pps
  s = static H2S
  id = h2_ue()
  sp = h2_ue()
  if id > 255
    ret
  end
  if sp > 31
    ret
  end
  for i 0 64
    h2_ps(id, i, 0)
  end
  s.u64[HK_VER] = s.u64[HK_VER] + 1
  h2_ps(id, PP_SPS, sp)
  h2_ps(id, PP_CABAC, h2_bits(1))
  h2_ps(id, PP_POCP, h2_bits(1))
  if h2_ue() != 0
    ret
  end
  a = h2_ue() + 1
  b = h2_ue() + 1
  if a > 32
    ret
  end
  if b > 32
    ret
  end
  h2_ps(id, PP_N0, a)
  h2_ps(id, PP_N1, b)
  h2_ps(id, PP_WP, h2_bits(1))
  h2_ps(id, PP_WB, h2_bits(2))
  h2_ps(id, PP_QP, h2_se() + 26)
  x = h2_se()
  c = clamp(h2_se(), 0 - 12, 12)
  h2_ps(id, PP_QOC, c)
  h2_ps(id, PP_QOR, c)
  h2_ps(id, PP_DFC, h2_bits(1))
  h2_ps(id, PP_CIP, h2_bits(1))
  h2_ps(id, PP_RED, h2_bits(1))
  if s.u64[HK_BP] < s.u64[HK_BN]
    t8 = h2_bits(1)
    h2_ps(id, PP_T8, t8)
    if h2_bits(1) != 0
      h2_ps(id, PP_MAT, 1)
      h2_ps(id, PP_MODE, h2_lists(7168 + id * 224, 6 + 2 * t8))
    end
    h2_ps(id, PP_QOR, clamp(h2_se(), 0 - 12, 12))
  end
  if s.u64[HK_ERR] == 0
    h2_ps(id, PP_OK, 1)
  end
endfn

; the matrices one after the other: those of H2SL at base as `modes` says; what is not said is the one before, and the first of a kind is
; the standard's own (how 0) or what is in force (how 1)
fn h2_resolve base:i64 modes:i64 how:i64
  w = static H2WL
  l = static H2SL
  d = static H2TDS
  for i 0 8
    m = (modes >> (i * 2)) & 3
    sz = 16
    o = i * 16
    dq = (i / 3) * 16
    first = 0
    if i % 3 == 0
      first = 1
    end
    if i >= 6
      sz = 64
      o = 96 + (i - 6) * 64
      dq = 32 + (i - 6) * 64
      first = 1
    end
    if m == 0
      if first != 0
        if how == 0
          m = 1
        end
      else
        for j 0 sz
          w[o + j] = w[o - sz + j]
        end
      end
    end
    if m == 1
      for j 0 sz
        w[o + j] = d[dq + j]
      end
    end
    if m == 2
      for j 0 sz
        w[o + j] = l[base + o + j]
      end
    end
  end
endfn

; the multipliers for the settings in force
fn h2_dequant sp:i64 pp:i64
  w = static H2WL
  q = static H2DQ
  a = static H2TN4
  b = static H2TN8
  for i 0 224
    w[i] = 16
  end
  mat = h2_sg(sp, SP_MAT)
  if mat != 0
    h2_resolve(sp * 224, h2_sg(sp, SP_MODE), 0)
  end
  if h2_pg(pp, PP_MAT) != 0
    h2_resolve(7168 + pp * 224, h2_pg(pp, PP_MODE), mat)
  end
  for i 0 6
    for k 0 52
      r = (k % 6) * 16
      sh = k / 6
      o = (i * 52 + k) * 16
      for j 0 16
        q.u32[o + j] = (w[i * 16 + j] * a[r + j]) << sh
      end
    end
  end
  for i 0 2
    for k 0 52
      r = (k % 6) * 64
      sh = k / 6
      o = 4992 + (i * 52 + k) * 64
      for j 0 64
        q.u32[o + j] = (w[96 + i * 64 + j] * b[r + j]) << sh
      end
    end
  end
endfn

; ---------------------------------------------------------------- the pictures kept
fn h2_fg f:i64 k:i64 -> i64
  t = static H2FR
  ret t.u64[f * 16 + k]
endfn

fn h2_fs f:i64 k:i64 v:i64
  t = static H2FR
  t.u64[f * 16 + k] = v
endfn

; a place that nothing needs, -1 when there is none
fn h2_free -> i64
  s = static H2S
  t = static H2FR
  n = s.u64[HK_NF]
  for f 0 n
    if t.u64[f * 16 + HF_REF] | t.u64[f * 16 + HF_OUT] == 0
      if f + 1 != s.u64[HK_SHOWN]
        ret f
      end
    end
  end
  ret 0 - 1
endfn

fn h2_drop_all
  s = static H2S
  n = s.u64[HK_NF]
  for f 0 n
    h2_fs(f, HF_REF, 0)
  end
endfn

; the oldest kept for short goes; 0 when there is none
fn h2_slide -> i64
  s = static H2S
  n = s.u64[HK_NF]
  best = 0 - 1
  bv = 0
  for f 0 n
    if h2_fg(f, HF_REF) == 1
      if f != s.u64[HK_CUR]
        v = h2_fg(f, HF_PN)
        if best < 0
          best = f
          bv = v
        else
          if v < bv
            best = f
            bv = v
          end
        end
      end
    end
  end
  if best < 0
    ret 0
  end
  h2_fs(best, HF_REF, 0)
  ret 1
endfn

; how the frame numbers of those kept stand to the number fn
fn h2_picnums fn1:i64
  s = static H2S
  n = s.u64[HK_NF]
  for f 0 n
    if h2_fg(f, HF_REF) == 1
      v = h2_fg(f, HF_FN)
      if v > fn1
        v -= 1 << s.u64[HK_FNBITS]
      end
      h2_fs(f, HF_PN, v)
    end
  end
endfn

fn h2_nrefs -> i64
  s = static H2S
  n = s.u64[HK_NF]
  c = 0
  for f 0 n
    if h2_fg(f, HF_REF) != 0
      if f != s.u64[HK_CUR]
        c += 1
      end
    end
  end
  ret c
endfn

; the picture that comes next on the screen, when it is sure that none comes before it; -1 else. all: no more pictures come (or no room)
fn h2_pick all:i64 -> i64
  s = static H2S
  n = s.u64[HK_NF]
  best = 0 - 1
  bk = 0
  c = 0
  for f 0 n
    if h2_fg(f, HF_OUT) != 0
      c += 1
      k = h2_fg(f, HF_KEY)
      if best < 0
        best = f
        bk = k
      else
        if k < bk
          best = f
          bk = k
        end
      end
    end
  end
  if best < 0
    ret best
  end
  if all != 0
    ret best
  end
  if c > s.u64[HK_REOR]
    ret best
  end
  if (bk >> 33) < s.u64[HK_EPOCH]
    ret best
  end
  ret 0 - 1
endfn

; settings sp take force: 0 when they cannot
fn h2_start sp:i64 -> i64
  s = static H2S
  w = h2_sg(sp, SP_MW)
  h = h2_sg(sp, SP_MH)
  same = 0
  if s.u64[HK_MW] == w
    if s.u64[HK_MH] == h
      same = 1
    end
  end
  dpb = h2_sg(sp, SP_DPB)
  fsz = w * h * 384
  n = imin(21934080 / fsz, 34)
  if n < h2_sg(sp, SP_REFS) + 2
    ret 0
  end
  if same == 0
    if s.u64[HK_MW] != 0
      ; a film that changes its size in the middle: not read
      ret 0
    end
    for f 0 40
      for k 0 16
        h2_fs(f, k, 0)
      end
    end
  end
  s.u64[HK_NF] = n
  s.u64[HK_MW] = w
  s.u64[HK_MH] = h
  s.u64[HK_MBS] = w * h
  s.u64[HK_GW] = w * 4
  s.u64[HK_LW] = w * 16
  s.u64[HK_YSZ] = w * h * 256
  s.u64[HK_CSZ] = w * h * 64
  s.u64[HK_FSZ] = fsz
  s.u64[HK_DPB] = dpb
  s.u64[HK_REOR] = imin(h2_sg(sp, SP_REOR), n - 2)
  s.u64[HK_D8] = h2_sg(sp, SP_D8)
  s.u64[HK_FNBITS] = h2_sg(sp, SP_FNB)
  s.u64[HK_POCT] = h2_sg(sp, SP_POCT)
  s.u64[HK_SPS] = sp + 1
  ret 1
endfn

; the picture's place in the order of showing, from what its header says
fn h2_poc sp:i64 lsb:i64 d0:i64 d1:i64
  s = static H2S
  t = s.u64[HK_POCT]
  idr = s.u64[HK_IDR]
  top = 0
  bot = 0
  if t == 0
    if idr != 0
      s.u64[HK_PMSB] = 0
      s.u64[HK_PLSB] = 0
    end
    m = 1 << h2_sg(sp, SP_POCB)
    pm = s.u64[HK_PMSB]
    pl = s.u64[HK_PLSB]
    msb = pm
    if lsb < pl
      if pl - lsb >= m / 2
        msb = pm + m
      end
    end
    if lsb > pl
      if lsb - pl > m / 2
        msb = pm - m
      end
    end
    top = msb + lsb
    bot = top + d0
    if s.u64[HK_NRI] != 0
      s.u64[HK_PMSB] = msb
      s.u64[HK_PLSB] = lsb
    end
  else
    fnn = s.u64[HK_FN]
    off = 0
    if idr == 0
      off = s.u64[HK_PFNO]
      if s.u64[HK_PFN] > fnn
        off += 1 << s.u64[HK_FNBITS]
      end
    end
    s.u64[HK_PFNO] = off
    if t == 1
      nc = h2_sg(sp, SP_NCYC)
      a = 0
      if nc != 0
        a = off + fnn
      end
      if s.u64[HK_NRI] == 0
        if a > 0
          a -= 1
        end
      end
      e = 0
      if a > 0
        cy = static H2CY
        c = (a - 1) / nc
        k = (a - 1) % nc
        e = c * h2_sg(sp, SP_CSUM) + cy.u64[sp * 256 + k]
      end
      if s.u64[HK_NRI] == 0
        e += h2_sg(sp, SP_ONR)
      end
      top = e + d0
      bot = top + h2_sg(sp, SP_OTB) + d1
    else
      top = 2 * (off + fnn)
      if idr == 0
        if s.u64[HK_NRI] == 0
          top -= 1
        end
      else
        top = 0
      end
      bot = top
    end
  end
  s.u64[HK_POC] = clamp(imin(top, bot), 0 - 0x40000000, 0x40000000)
endfn

; a new picture begins: a place for it. 0 when there is none
fn h2_begin -> i64
  s = static H2S
  ms = static H2MS
  s.u64[HK_CUR] = 0 - 1
  f = h2_free()
  if f < 0
    if h2_slide() == 0
      h2_drop_all()
    end
    f = h2_free()
    if f < 0
      ret 0
    end
  end
  s.u64[HK_CUR] = f
  h2_fs(f, HF_REF, 0)
  h2_fs(f, HF_FN, s.u64[HK_FN])
  h2_fs(f, HF_PN, s.u64[HK_FN])
  h2_fs(f, HF_POC, s.u64[HK_POC])
  h2_fs(f, HF_PTS, s.u64[HK_PTS])
  h2_fs(f, HF_HAS, 1)
  h2_fs(f, HF_COL, 0)
  s.u64[HK_SN] = 0
  n = 2048
  for i 0 n
    ms.u64[i] = 0
  end
  ret 1
endfn

; numbers were left out between the last reference and this picture: the places they would have taken
fn h2_gap
  s = static H2S
  m = 1 << s.u64[HK_FNBITS]
  fnn = s.u64[HK_FN]
  p = (s.u64[HK_PFN] + 1) & (m - 1)
  refs = imax(h2_sg(s.u64[HK_SPS] - 1, SP_REFS), 1)
  if ((fnn - p) & (m - 1)) > refs
    p = (fnn - refs) & (m - 1)
  end
  for turn 0 17
    if p == fnn
      break
    end
    s.u64[HK_CUR] = 0 - 1
    h2_picnums(p)
    if h2_nrefs() >= refs
      x = h2_slide()
    end
    f = h2_free()
    if f < 0
      break
    end
    ; the dots of the one before stand in for it
    b = 0 - 1
    n = s.u64[HK_NF]
    bv = 0
    for i 0 n
      if h2_fg(i, HF_REF) == 1
        if b < 0
          b = i
          bv = h2_fg(i, HF_PN)
        else
          if h2_fg(i, HF_PN) > bv
            b = i
            bv = h2_fg(i, HF_PN)
          end
        end
      end
    end
    if b >= 0
      d = static H2F
      fz = s.u64[HK_FSZ] / 8
      o0 = b * fz
      o1 = f * fz
      for i 0 fz
        d.u64[o1 + i] = d.u64[o0 + i]
      end
      h2_fs(f, HF_POC, h2_fg(b, HF_POC))
    end
    h2_fs(f, HF_REF, 1)
    h2_fs(f, HF_FN, p)
    h2_fs(f, HF_PN, p)
    h2_fs(f, HF_OUT, 0)
    h2_fs(f, HF_HAS, 1)
    h2_fs(f, HF_COL, 0)
    ; the numbering has got this far: the next picture must not find the same gap again
    if s.u64[HK_PFN] > p
      s.u64[HK_PFNO] = s.u64[HK_PFNO] + m
    end
    s.u64[HK_PFN] = p
    p = (p + 1) & (m - 1)
  end
  s.u64[HK_CUR] = 0 - 1
endfn

; the pictures in order of their keys (H2KEY, -1 left out) go into list l; how many
fn h2_order l:i64 -> i64
  s = static H2S
  k = static H2KEY
  r = static H2RL
  n = s.u64[HK_NF]
  c = 0
  for turn 0 32
    best = 0 - 1
    for f 0 n
      if k.u64[f] >= 0
        if best < 0
          best = f
        else
          if k.u64[f] < k.u64[best]
            best = f
          end
        end
      end
    end
    if best < 0
      break
    end
    r.u64[l * 64 + c] = best
    k.u64[best] = 0 - 1
    c += 1
  end
  ret c
endfn

; the two lists of pictures this slice leans on, as they are before the slice changes them
fn h2_initlists
  s = static H2S
  k = static H2KEY
  r = static H2RL
  n = s.u64[HK_NF]
  cur = s.u64[HK_CUR]
  b = s.u64[HK_STYPE]
  poc = s.u64[HK_POC]
  for i 0 128
    r.u64[i] = 0 - 1
  end
  h2_picnums(s.u64[HK_FN])
  c = 0
  for l 0 2
    if l <= b
      for f 0 n
        v = 0 - 1
        m = h2_fg(f, HF_REF)
        if f == cur
          m = 0
        end
        if m == 1
          if b == 0
            v = 0x100000 - h2_fg(f, HF_PN)
          else
            v = h2_fg(f, HF_POC) - poc
            if l == 0
              v = 0 - v
            end
            if v < 0
              v = 0x200000000 - v
            end
          end
        end
        if m == 2
          v = 0x10000000000 + h2_fg(f, HF_LT)
        end
        k.u64[f] = v
      end
      c = h2_order(l)
    end
  end
  if b == 1
    if c > 1
      same = 1
      for i 0 c
        if r.u64[i] != r.u64[64 + i]
          same = 0
        end
      end
      if same != 0
        x = r.u64[64]
        r.u64[64] = r.u64[65]
        r.u64[65] = x
      end
    end
  end
endfn

; the slice changes the order of list l
fn h2_reorder l:i64
  s = static H2S
  r = static H2RL
  o = l * 64
  nf = s.u64[HK_NF]
  n = s.u64[HK_N0 + l]
  m = 1 << s.u64[HK_FNBITS]
  pred = s.u64[HK_FN]
  for i 0 66
    k = h2_ue()
    if k == 3
      ret
    end
    if k > 3
      h2_err()
      ret
    end
    if i >= n
      h2_err()
      ret
    end
    v = h2_ue()
    f = 0 - 1
    if k == 2
      for j 0 nf
        if h2_fg(j, HF_REF) == 2
          if h2_fg(j, HF_LT) == v
            f = j
          end
        end
      end
    else
      if k == 0
        pred = (pred - v - 1) & (m - 1)
      else
        pred = (pred + v + 1) & (m - 1)
      end
      pn = pred
      if pn > s.u64[HK_FN]
        pn -= m
      end
      for j 0 nf
        if h2_fg(j, HF_REF) == 1
          if h2_fg(j, HF_PN) == pn
            if j != s.u64[HK_CUR]
              f = j
            end
          end
        end
      end
    end
    if f >= 0
      ; in at place i; where it stood before closes up
      j = n
      while j > i
        r.u64[o + j] = r.u64[o + j - 1]
        j -= 1
      end
      r.u64[o + i] = f
      w = i + 1
      e = n + 1
      for j w e
        if r.u64[o + j] != f
          r.u64[o + w] = r.u64[o + j]
          w += 1
        end
      end
    end
  end
  h2_err()
endfn

; the weights the slice says: for each picture of the lists six numbers, how much and how much more for the brightness and two colours
fn h2_weights mono:i64
  s = static H2S
  w = static H2WT
  s.u64[HK_LWD] = imin(h2_ue(), 7)
  if mono == 0
    s.u64[HK_CWD] = imin(h2_ue(), 7)
  end
  b = s.u64[HK_STYPE] + 1
  for l 0 b
    n = s.u64[HK_N0 + l]
    for i 0 n
      o = (l * 32 + i) * 6
      w.u64[o] = 1 << s.u64[HK_LWD]
      w.u64[o + 1] = 0
      w.u64[o + 2] = 1 << s.u64[HK_CWD]
      w.u64[o + 3] = 0
      w.u64[o + 4] = 1 << s.u64[HK_CWD]
      w.u64[o + 5] = 0
      if h2_bits(1) != 0
        w.u64[o] = clamp(h2_se(), 0 - 128, 127)
        w.u64[o + 1] = clamp(h2_se(), 0 - 128, 127)
      end
      if mono == 0
        if h2_bits(1) != 0
          w.u64[o + 2] = clamp(h2_se(), 0 - 128, 127)
          w.u64[o + 3] = clamp(h2_se(), 0 - 128, 127)
          w.u64[o + 4] = clamp(h2_se(), 0 - 128, 127)
          w.u64[o + 5] = clamp(h2_se(), 0 - 128, 127)
        end
      end
    end
  end
endfn

; how far picture b of the first list and picture a of the second pull, from the times: 256 when the two times are one
fn h2_scale f0:i64 f1:i64 -> i64
  s = static H2S
  p0 = h2_fg(f0, HF_POC)
  p1 = h2_fg(f1, HF_POC)
  td = clamp(p1 - p0, 0 - 128, 127)
  if td == 0
    ret 9999
  end
  if h2_fg(f0, HF_REF) == 2
    ret 9999
  end
  tb = clamp(s.u64[HK_POC] - p0, 0 - 128, 127)
  h = td / 2
  if h < 0
    h = 0 - h
  end
  tx = (16384 + h) / td
  ret clamp(sar(tb * tx + 32, 6), 0 - 1024, 1023)
endfn

; the weights that follow from the times: for picture i of the first list and j of the second at i * 32 + j; and from 1024 on how vectors
; are scaled for each picture of the first list
fn h2_times
  s = static H2S
  r = static H2RL
  t = static H2IW
  n0 = s.u64[HK_N0]
  n1 = s.u64[HK_N1]
  for i 0 n0
    f0 = r.u64[i]
    for j 0 n1
      f1 = r.u64[64 + j]
      d = h2_scale(f0, f1)
      if j == 0
        t.u64[1024 + i] = d
      end
      w = 32
      if d != 9999
        if h2_fg(f1, HF_REF) != 2
          k = sar(d, 2)
          if k >= 0 - 64
            if k <= 128
              w = k
            end
          end
        end
      end
      t.u64[i * 32 + j] = w
    end
  end
endfn

; ---------------------------------------------------------------- a slice
; the marking the picture asks for is kept until the picture is whole
fn h2_marking
  s = static H2S
  m = static H2MM
  s.u64[HK_NMM] = 0 - 1
  s.u64[HK_LONG] = 0
  if s.u64[HK_IDR] != 0
    x = h2_bits(1)
    s.u64[HK_LONG] = h2_bits(1)
    ret
  end
  if h2_bits(1) == 0
    ret
  end
  n = 0
  for i 0 40
    k = h2_ue()
    if k == 0
      break
    end
    if k > 6
      h2_err()
      break
    end
    a = 0
    b = 0
    if k == 1
      a = h2_ue()
    end
    if k == 2
      a = h2_ue()
    end
    if k == 3
      a = h2_ue()
      b = h2_ue()
    end
    if k == 4
      a = h2_ue()
    end
    if k == 6
      a = h2_ue()
    end
    m.u64[n * 3] = k
    m.u64[n * 3 + 1] = a
    m.u64[n * 3 + 2] = b
    n += 1
  end
  s.u64[HK_NMM] = n
endfn

fn h2_slice
  s = static H2S
  first = h2_ue()
  st = h2_ue()
  pp = h2_ue()
  if s.u64[HK_ERR] != 0
    ret
  end
  if pp > 255
    ret
  end
  if h2_pg(pp, PP_OK) == 0
    ret
  end
  sp = h2_pg(pp, PP_SPS)
  if h2_sg(sp, SP_OK) == 0
    ret
  end
  st = st % 5
  if st >= 3
    ; the kinds for switching between streams
    ret
  end
  s.u64[HK_STYPE] = st
  if s.u64[HK_FIRST] == 0
    if h2_start(sp) == 0
      ret
    end
  else
    if s.u64[HK_SPS] != sp + 1
      ret
    end
  end
  if first >= s.u64[HK_MBS]
    ret
  end
  key = (s.u64[HK_VER] << 16) | (pp + 1)
  if s.u64[HK_DQSET] != key
    h2_dequant(sp, pp)
    s.u64[HK_DQSET] = key
  end
  s.u64[HK_PPS] = pp + 1
  idr = 0
  if s.u64[HK_NALT] == 5
    idr = 1
  end
  fnn = h2_bits(s.u64[HK_FNBITS])
  if idr != 0
    x = h2_ue()
  end
  lsb = 0
  d0 = 0
  d1 = 0
  if s.u64[HK_POCT] == 0
    lsb = h2_bits(h2_sg(sp, SP_POCB))
    if h2_pg(pp, PP_POCP) != 0
      d0 = h2_se()
    end
  end
  if s.u64[HK_POCT] == 1
    if h2_sg(sp, SP_DZ) == 0
      d0 = h2_se()
      if h2_pg(pp, PP_POCP) != 0
        d1 = h2_se()
      end
    end
  end
  if h2_pg(pp, PP_RED) != 0
    if h2_ue() != 0
      ret
    end
  end
  if s.u64[HK_FIRST] == 0
    s.u64[HK_IDR] = idr
    s.u64[HK_FN] = fnn
    if idr != 0
      h2_drop_all()
      s.u64[HK_EPOCH] = s.u64[HK_EPOCH] + 1
      s.u64[HK_PFN] = 0
    else
      p = s.u64[HK_PFN]
      if fnn != p
        if fnn != ((p + 1) & ((1 << s.u64[HK_FNBITS]) - 1))
          h2_gap()
        end
      end
    end
    h2_poc(sp, lsb, d0, d1)
    h2_picnums(fnn)
    if h2_begin() == 0
      ret
    end
    s.u64[HK_FIRST] = 1
    s.u64[HK_NMM] = 0 - 1
    s.u64[HK_LONG] = 0
  end
  ; ---- the lists
  s.u64[HK_SDIR] = 0
  if st == 1
    s.u64[HK_SDIR] = h2_bits(1)
  end
  s.u64[HK_N0] = 0
  s.u64[HK_N1] = 0
  if st <= 1
    n0 = h2_pg(pp, PP_N0)
    n1 = h2_pg(pp, PP_N1)
    if h2_bits(1) != 0
      n0 = h2_ue() + 1
      if st == 1
        n1 = h2_ue() + 1
      end
    end
    if n0 > 32
      ret
    end
    if n1 > 32
      ret
    end
    if st == 0
      n1 = 0
    end
    s.u64[HK_N0] = n0
    s.u64[HK_N1] = n1
    h2_initlists()
    if h2_bits(1) != 0
      h2_reorder(0)
    end
    if st == 1
      if h2_bits(1) != 0
        h2_reorder(1)
      end
    end
    ; a picture that should be there and is not: the last that is
    r = static H2RL
    any = s.u64[HK_CUR]
    nf = s.u64[HK_NF]
    for f 0 nf
      if h2_fg(f, HF_REF) != 0
        if f != s.u64[HK_CUR]
          any = f
        end
      end
    end
    for i 0 n0
      if r.u64[i] < 0
        r.u64[i] = any
      end
    end
    for i 0 n1
      if r.u64[64 + i] < 0
        r.u64[64 + i] = any
      end
    end
  end
  s.u64[HK_WP] = 0
  if st == 0
    s.u64[HK_WP] = h2_pg(pp, PP_WP)
  end
  if st == 1
    s.u64[HK_WP] = h2_pg(pp, PP_WB)
    h2_times()
    r = static H2RL
    c = r.u64[64]
    s.u64[HK_COLS] = c
    s.u64[HK_COLSH] = 0
    if h2_fg(c, HF_REF) == 1
      s.u64[HK_COLSH] = 1
    end
  end
  if s.u64[HK_WP] == 1
    h2_weights(h2_sg(sp, SP_MONO))
  end
  if s.u64[HK_WP] > 2
    ret
  end
  if s.u64[HK_NRI] != 0
    h2_marking()
  end
  s.u64[HK_CABAC] = h2_pg(pp, PP_CABAC)
  if s.u64[HK_CABAC] != 0
    if st != 2
      c = h2_ue()
      if c > 2
        ret
      end
      s.u64[HK_CINI] = c + 1
    else
      s.u64[HK_CINI] = 0
    end
  end
  q = h2_pg(pp, PP_QP) + h2_se()
  if q < 0
    ret
  end
  if q > 51
    ret
  end
  s.u64[HK_QP] = q
  s.u64[HK_IDC] = 0
  s.u64[HK_OA] = 12
  s.u64[HK_OB] = 12
  if h2_pg(pp, PP_DFC) != 0
    d = h2_ue()
    if d > 2
      ret
    end
    s.u64[HK_IDC] = d
    if d != 1
      s.u64[HK_OA] = clamp(h2_se() * 2 + 12, 0, 24)
      s.u64[HK_OB] = clamp(h2_se() * 2 + 12, 0, 24)
    end
  end
  s.u64[HK_PT8] = h2_pg(pp, PP_T8)
  s.u64[HK_CIP] = h2_pg(pp, PP_CIP)
  s.u64[HK_QOC] = h2_pg(pp, PP_QOC)
  s.u64[HK_QOR] = h2_pg(pp, PP_QOR)
  if s.u64[HK_ERR] != 0
    ret
  end
  n = s.u64[HK_SN] + 1
  if n > 65000
    ret
  end
  s.u64[HK_SN] = n
  h2_slicedata(first)
endfn

; ---------------------------------------------------------------- the picture is whole
fn h2_mark
  s = static H2S
  m = static H2MM
  cur = s.u64[HK_CUR]
  nf = s.u64[HK_NF]
  s.u64[HK_MMCO5] = 0
  if s.u64[HK_NRI] == 0
    ret
  end
  if s.u64[HK_IDR] != 0
    h2_fs(cur, HF_REF, 1 + s.u64[HK_LONG])
    h2_fs(cur, HF_LT, 0)
    ret
  end
  refs = imax(h2_sg(s.u64[HK_SPS] - 1, SP_REFS), 1)
  n = s.u64[HK_NMM]
  long = 0
  if n < 0
    if h2_nrefs() >= refs
      x = h2_slide()
    end
  else
    for i 0 n
      k = m.u64[i * 3]
      a = m.u64[i * 3 + 1]
      b = m.u64[i * 3 + 2]
      pn = s.u64[HK_FN] - a - 1
      if k == 4
        for f 0 nf
          if h2_fg(f, HF_REF) == 2
            if h2_fg(f, HF_LT) >= a
              h2_fs(f, HF_REF, 0)
            end
          end
        end
      end
      if k == 5
        for f 0 nf
          if f != cur
            h2_fs(f, HF_REF, 0)
          end
        end
        s.u64[HK_MMCO5] = 1
      end
      ltn = 0 - 1
      if k == 3
        ltn = b
      end
      if k == 6
        ltn = a
      end
      if ltn >= 0
        for f 0 nf
          if h2_fg(f, HF_REF) == 2
            if h2_fg(f, HF_LT) == ltn
              h2_fs(f, HF_REF, 0)
            end
          end
        end
      end
      if k == 6
        long = 1
        h2_fs(cur, HF_LT, a)
      end
      for f 0 nf
        if f != cur
          r = h2_fg(f, HF_REF)
          if k == 1
            if r == 1
              if h2_fg(f, HF_PN) == pn
                h2_fs(f, HF_REF, 0)
              end
            end
          end
          if k == 2
            if r == 2
              if h2_fg(f, HF_LT) == a
                h2_fs(f, HF_REF, 0)
              end
            end
          end
          if k == 3
            if r == 1
              if h2_fg(f, HF_PN) == pn
                h2_fs(f, HF_REF, 2)
                h2_fs(f, HF_LT, b)
              end
            end
          end
        end
      end
    end
    ; a damaged film may ask to keep more than there is room for
    for turn 0 17
      if h2_nrefs() < refs
        break
      end
      if h2_slide() == 0
        h2_drop_all()
      end
    end
  end
  h2_fs(cur, HF_REF, 1 + long)
endfn

fn h2_finish
  s = static H2S
  if s.u64[HK_FIRST] == 0
    ret
  end
  cur = s.u64[HK_CUR]
  h2_conceal()
  if s.u64[HK_FAST] < 2
    h2_filter()
  end
  h2_picnums(s.u64[HK_FN])
  h2_mark()
  poc = s.u64[HK_POC]
  if s.u64[HK_MMCO5] != 0
    s.u64[HK_EPOCH] = s.u64[HK_EPOCH] + 1
    poc = 0
    h2_fs(cur, HF_POC, 0)
    h2_fs(cur, HF_FN, 0)
    s.u64[HK_FN] = 0
    s.u64[HK_PMSB] = 0
    s.u64[HK_PLSB] = 0
    s.u64[HK_PFNO] = 0
  end
  if s.u64[HK_NRI] != 0
    s.u64[HK_PFN] = s.u64[HK_FN]
  else
    if s.u64[HK_POCT] != 0
      s.u64[HK_PFN] = s.u64[HK_FN]
    end
  end
  h2_fs(cur, HF_KEY, (s.u64[HK_EPOCH] << 33) | (poc + 0x80000000))
  if h2_fg(cur, HF_PTS) >= s.u64[HK_FROM]
    h2_fs(cur, HF_OUT, 1)
  end
endfn

; ---------------------------------------------------------------- the pieces of a sample
; the piece of n bytes at p of the file; kind 0: a slice may come, 1: only settings
fn h2_nal p:i64 n:i64 only:i64
  s = static H2S
  b = static H2B
  if n < 2
    ret
  end
  if n > 2097152
    ret
  end
  h = mv_u8(0, p)
  t = h & 31
  nri = (h >> 5) & 3
  ok = 0
  if t == 7
    ok = 1
  end
  if t == 8
    ok = 1
  end
  if only == 0
    if t == 1
      ok = 1
    end
    if t == 5
      ok = 1
    end
  end
  if ok == 0
    ret
  end
  if t == 1
    if nri == 0
      if s.u64[HK_FAST] != 0
        s.u64[HK_LEFTOUT] = s.u64[HK_LEFTOUT] + 1
        ret
      end
    end
  end
  z = 0
  o = 0
  for i 1 n
    c = mv_u8(0, p + i)
    skip = 0
    if z >= 2
      if c == 3
        skip = 1
      end
    end
    if skip != 0
      z = 0
    else
      b[o] = c
      o += 1
      if c == 0
        z += 1
      else
        z = 0
      end
    end
  end
  for i 0 64
    b[o + i] = 0
  end
  ; the last bit that is set ends the piece
  while o > 0
    if b[o - 1] != 0
      break
    end
    o -= 1
  end
  if o == 0
    ret
  end
  c = b[o - 1]
  k = 0
  while (c >> k) & 1 == 0
    k += 1
  end
  s.u64[HK_BP] = 0
  s.u64[HK_BN] = o * 8 - k - 1
  s.u64[HK_ERR] = 0
  if t == 7
    h2_sps()
  end
  if t == 8
    h2_pps()
  end
  if t <= 5
    s.u64[HK_NALT] = t
    s.u64[HK_NRI] = nri
    h2_slice()
  end
endfn

fn h2_sample i:i64
  s = static H2S
  s.u64[HK_FIRST] = 0
  if m4_at(0, i) == 0
    ret
  end
  p = m4_get(0, M4P_OFF)
  e = p + m4_get(0, M4P_LEN)
  s.u64[HK_PTS] = (m4_get(0, M4P_DTS) + m4_get(0, M4P_CTO) - m4_get(0, M4K_SKIP)) * 1000 / m4_get(0, M4K_TS)
  nl = s.u64[HK_NLS]
  for turn 0 4096
    if p + nl > e
      break
    end
    n = 0
    for k 0 nl
      n = (n << 8) | mv_u8(0, p + k)
    end
    p += nl
    if n > e - p
      n = e - p
    end
    h2_nal(p, n, 0)
    p += n
  end
  h2_finish()
endfn

; ---------------------------------------------------------------- the film
fn h2_open -> i64
  s = static H2S
  if m4_get(0, M4K_HAVE) == 0
    ret 0
  end
  if m4_get(0, M4K_CODEC) != M4C_AVC
    ret 0
  end
  ini = s.u64[HK_INIT]
  for i 0 256
    s.u64[i] = 0
  end
  if ini == 0
    h264_tables()
    h2_pxinit()
  end
  s.u64[HK_INIT] = 1
  for i 0 32
    h2_ss(i, SP_OK, 0)
  end
  for i 0 256
    h2_ps(i, PP_OK, 0)
  end
  p = m4_get(0, M4K_CFG)
  e = p + m4_get(0, M4K_CFGN)
  if e < p + 7
    ret 0
  end
  s.u64[HK_NLS] = (mv_u8(0, p + 4) & 3) + 1
  sp = 0 - 1
  q = p + 6
  for part 0 2
    n = 0
    if part == 0
      n = mv_u8(0, p + 5) & 31
    else
      if q >= e
        break
      end
      n = mv_u8(0, q)
      q += 1
    end
    for i 0 n
      if q + 2 > e
        break
      end
      k = (mv_u8(0, q) << 8) | mv_u8(0, q + 1)
      q += 2
      if q + k > e
        break
      end
      h2_nal(q, k, 1)
      q += k
    end
  end
  for i 0 32
    if sp < 0
      if h2_sg(i, SP_OK) != 0
        sp = i
      end
    end
  end
  if sp < 0
    ret 0
  end
  if h2_start(sp) == 0
    ret 0
  end
  s.u64[HK_SEL] = sp
  s.u64[HK_FROM] = 0 - 0x100000000
  ret 1
endfn

fn h2_frame -> i64
  s = static H2S
  n = m4_get(0, M4K_N)
  for turn 0 0x7fffffff
    i = s.u64[HK_NEXT]
    all = 0
    if i >= n
      all = 1
    end
    if h2_free() < 0
      all = 1
    end
    f = h2_pick(all)
    if f >= 0
      h2_fs(f, HF_OUT, 0)
      s.u64[HK_SHOW] = f
      s.u64[HK_SHOWN] = f + 1
      s.u64[HK_DUE] = h2_fg(f, HF_PTS)
      ret 1
    end
    if i >= n
      ; the end: the last picture stays the one that is shown, and can be asked for again in another size
      ret 0
    end
    s.u64[HK_NEXT] = i + 1
    h2_sample(i)
  end
  ret 0
endfn

fn h2_restart i:i64
  s = static H2S
  n = s.u64[HK_NF]
  for f 0 n
    h2_fs(f, HF_REF, 0)
    h2_fs(f, HF_OUT, 0)
  end
  s.u64[HK_SHOWN] = 0
  s.u64[HK_NEXT] = i
  s.u64[HK_PFN] = 0
  s.u64[HK_PMSB] = 0
  s.u64[HK_PLSB] = 0
  s.u64[HK_PFNO] = 0
  s.u64[HK_EPOCH] = s.u64[HK_EPOCH] + 1
endfn

fn h2_seek ms:i64 -> i64
  s = static H2S
  n = m4_get(0, M4K_N)
  ts = m4_get(0, M4K_TS)
  i = m4_find(0, ms * ts / 1000 + m4_get(0, M4K_SKIP))
  k = m4_key(0, i)
  ; the pictures may be shown later than they are worked out: when the one found comes after ms, start one earlier
  if k > 0
    if m4_at(0, k) != 0
      t = (m4_get(0, M4P_DTS) + m4_get(0, M4P_CTO) - m4_get(0, M4K_SKIP)) * 1000 / ts
      if t > ms
        k = m4_key(0, k - 1)
      end
    end
  end
  h2_restart(k)
  ; the picture that stands on the screen at ms may have come up to a picture's length earlier
  s.u64[HK_FROM] = 0 - 0x100000000
  if ms > 0
    s.u64[HK_FROM] = ms - m4_get(0, M4K_TOTAL) * 1000 / ts / imax(n, 1) + 1
  end
  if h2_frame() == 0
    ret 0 - 1
  end
  ret s.u64[HK_DUE]
endfn
