; ---------------------------------------------------------------- NeoBoot screens (NeoGlass light: cherry on warm white)
const S_SCR 0
const S_T 1
const S_SEL 2
const S_ERR 3
const S_SHAKE 4
const S_DONE 5
const S_BUSY 6
const S_ACT 7
const S_TMR 8
const S_C1 9
const S_C2 10
const S_C3 11
const S_C4 12
const S_TL 13
const S_CD 14
const S_BSEL 15
const S_BST 16
const S_HM 17
const SC_LOCK 0
const SC_SET1 1
const SC_SET2 2
const SC_ENC 3
const SC_MENU 4
const SC_TERM 5
const SC_BED 6
const SC_NEOS 7
const SC_OFF 8
const SC_NODISK 9
const SC_WORK 10
const SC_BADASSET 11
static ST 1024
static SCN 8294400
static PW2 64
static TIN 64
static TL 2880
static BRIMG 65536
static TP 256
; card geometry of the NeSecure screens
const CX 680
const CY 250
const CW 560
const CH 560

fn sget k:i64 -> i64
  s = static ST
  r = ld64 s k
  ret r
endfn

fn sset k:i64 v:i64
  s = static ST
  st64 s k v
endfn

fn copy_frame dst:buf src:buf
  m = mul SW SH
  for i 0 m
    c = ld32 src i
    st32 dst i c
  end
endfn

; restore a rectangle of FB from the cached scene
fn restore x:i64 y:i64 w:i64 h:i64
  dst = static FB
  src = static SCN
  for j 0 h
    yy = add y j
    row = mul yy SW
    row = add row x
    for i 0 w
      k = add row i
      c = ld32 src k
      st32 dst k c
    end
  end
endfn

fn draw_base
  call fx_init SW SH
  call facet_bg
  call blush 1920 0 760 0xf7c9d2 200
  call blush 0 1080 680 0xf9d6dc 170
endfn

; top status bar in mono, with a hairline under it
fn topbar kl:i64 kr:i64
  w = call tx F_MONO 36 36 kl 0x5a3a40
  call txr F_MONO 1884 36 kr 0x5a3a40
  call rr 0 58 1920 1 0 0xffebd5da
endfn

; floating hint pill at the bottom of the screen
fn bottom_pill k:i64
  w = call tx_w F_MONO k
  pw = add w 64
  hw = shr pw 1
  x = sub 960 hw
  call card x 1006 pw 48 24
  call txc F_MONO 960 1036 k 0x5a3a40
endfn

; an image centred on cx
fn img_c ofs:i64 cx:i64 y:i64 w:i64 h:i64
  hw = shr w 1
  x = sub cx hw
  call img ofs x y w h 256
endfn

fn button x:i64 y:i64 w:i64 k:i64
  call glow x y w 52 26 CHERRY
  call pill_grad x y w 52 26
  hw = shr w 1
  cx = add x hw
  by = add y 33
  call txc F_BTN cx by k WHITE
endfn

; ---------------------------------------------------------------- NeSecure
fn sec_card tk:i64 sk:i64
  call topbar T_BAR_SEC_L T_BAR_SEC_R
  call card CX CY CW CH 24
  call img_c I_MARK86 960 294 I_MARK86_W I_MARK86_H
  call txc F_H2 960 432 tk INK
  call txc F_BODY 960 468 sk MUTED
endfn

fn pw_static first:i64
  tk = T_TYPEPW
  sk = T_LOCKSUB
  bk = T_BTN_UNLOCK
  if eq first 1
    tk = T_SETPW
    sk = T_SETSUB
    bk = T_BTN_CONT
  end
  if eq first 2
    tk = T_CONFIRM
    sk = T_CONFSUB
    bk = T_BTN_SET
  end
  call sec_card tk sk
  call button 740 650 440 bk
  call txc F_TINY 960 760 T_PQ MUTED
  call bottom_pill T_HINT_PW
endfn

fn shake_x -> i64
  s = call sget S_SHAKE
  if le s 0
    ret 0
  end
  a = mul s 110
  x = call fx_sin a
  x = mul x s
  x = sar x 10
  ret x
endfn

; dynamic: field, dots, caret and the error line. rectangle 690,494 .. 1230,604
fn pw_dyn n:i64 ph:i64
  sh = call shake_x
  x = add 740 sh
  e = call sget S_ERR
  ring = 0xffebd5da
  if ne e 0
    ring = 0xffc8102e
  end
  call rr x 510 440 56 28 ring
  x1 = add x 1
  call rr x1 511 438 54 27 0xffffffff
  cx = add x 30
  for i 0 n
    call disc_aa cx 538 6 INK
    cx = add cx 20
  end
  if eq ph 0
    c2 = sub cx 9
    call rr c2 524 2 28 1 0xffc8102e
  end
  if ne e 0
    e = sub e 1
    call txc F_BODY 960 598 e CHERRY
  end
endfn

fn disc_aa cx:i64 cy:i64 r:i64 col:i64
  x = sub cx r
  y = sub cy r
  d = mul r 2
  ca = or col 0xff000000
  call rr x y d d r ca
endfn

fn enc_static
  call sec_card T_ENCRYPTING T_ENCSUB
  call txc F_TINY 960 760 T_PQ MUTED
endfn

; dynamic: bar and percentage. rectangle 730,500 .. 1190,580
fn enc_dyn pct:i64
  call pbar 740 520 440 8 pct
  b = static TP
  n = call put_num b pct
  s = slice b 0 n
  w = call tbuf_w F_MONO s
  hw = shr w 1
  x = sub 960 hw
  w = call tbuf F_MONO x 566 s MUTED
endfn

fn put_num b:buf n:i64 -> i64
  d = 0
  if ge n 100
    q = div n 100
    q = add q 48
    st8 b d q
    d = add d 1
  end
  if ge n 10
    q = div n 10
    q = urem q 10
    q = add q 48
    st8 b d q
    d = add d 1
  end
  q = urem n 10
  q = add q 48
  st8 b d q
  d = add d 1
  st8 b d 37
  d = add d 1
  ret d
endfn

fn work_static act:i64
  tk = T_UNLOCKING
  if eq act 2
    tk = T_SECURING
  end
  call sec_card tk T_STRETCH
  call pbar 740 520 440 8 64
  call txc F_TINY 960 760 T_PQ MUTED
endfn

fn msg_static tk:i64 sk:i64
  call card 720 330 480 360 24
  call img_c I_MARK86 960 380 I_MARK86_W I_MARK86_H
  call txc F_H2 960 540 tk INK
  call txc F_BODY 960 580 sk MUTED
endfn

; ---------------------------------------------------------------- NeoBoot menu
fn menu_row i:i64 sel:i64 nk:i64 sk:i64 cd:i64
  y = mul i 106
  y = add y 398
  tc = INK
  sc = MUTED
  if eq i sel
    call glow 586 y 748 92 16 CHERRY
    call pill_grad 586 y 748 92 16
    tc = WHITE
    sc = 0xffe3e8
    ty = add y 56
    w = call glyph F_ROWT 134 614 ty WHITE
  else
    call row_card 586 y 748 92 16
  end
  ty = add y 40
  w = call tx F_ROWT 650 ty nk tc
  ty = add y 70
  if eq cd 0
    w = call tx F_BODY 650 ty sk sc
  end
endfn

; dynamic: the four option rows (the selection and countdown live here). rectangle 556,370 808x486
fn menu_rows sel:i64 cd:i64
  c0 = 0
  if gt cd 0
    if eq sel 0
      c0 = 1
    end
  end
  call menu_row 0 sel T_O_NEOS T_O_NEOS2 c0
  call menu_row 1 sel T_O_BED T_O_BED2 0
  call menu_row 2 sel T_O_TERM T_O_TERM2 0
  call menu_row 3 sel T_O_EXIT T_O_EXIT2 0
  call rr 586 842 748 1 0 0xffebd5da
  if eq c0 1
    call menu_dyn cd
  end
endfn

fn menu_static sel:i64 cd:i64
  call topbar T_BAR_BOOT_L T_BAR_BOOT_R
  ww = call tx_w F_TITLE T_WORD
  tw = add I_MARK86_W 22
  tw = add tw ww
  hw = shr tw 1
  x = sub 960 hw
  call img I_MARK86 x 132 I_MARK86_W I_MARK86_H 256
  x = add x I_MARK86_W
  x = add x 22
  w = call tx F_TITLE x 204 T_WORD INK
  call txc F_SUB 960 284 T_TAG1 INK
  call txc F_SUB2 960 318 T_TAG2 MUTED
  call card 550 366 820 560 24
  call txc F_MONO 960 886 T_MENU_HINT 0x7d5c62
  call bottom_pill T_PILL
endfn

; dynamic: the countdown line on the selected first row. rectangle 650,450 .. 1320,478
fn menu_dyn cd:i64
  if le cd 0
    ret
  end
  b = static TP
  n = call text T_O_NEOS3
  tx0 = static TXT
  for i 0 n
    c = ld8 tx0 i
    st8 b i c
  end
  s = sub cd 1
  if gt s 5
    s = 5
  end
  q = add s 48
  st8 b n q
  n = add n 1
  st8 b n 115
  n = add n 1
  st8 b n 41
  n = add n 1
  sl = slice b 0 n
  w = call tbuf F_BODY 650 468 sl 0xffe3e8
endfn

; ---------------------------------------------------------------- NeOS start-up: the mark draws itself, fills, turns to glass
fn mark_x -> i64
  hw = shr I_MARKBIG_W 1
  x = sub 960 hw
  ret x
endfn

; stamp an anti-aliased pen dot at quarter-pixel position (x4, y4)
fn pen x4:i64 y4:i64 col:i64
  fb = static FB
  cx = shr x4 2
  cy = shr y4 2
  for dy 0 5
    py = add cy dy
    py = sub py 2
    row = mul py SW
    for dx 0 5
      px = add cx dx
      px = sub px 2
      ex = shl px 2
      ex = add ex 2
      ex = sub ex x4
      ey = shl py 2
      ey = add ey 2
      ey = sub ey y4
      d2 = mul ex ex
      e2 = mul ey ey
      d2 = add d2 e2
      if lt d2 52
        k = sub 52 d2
        k = mul k 9
        if gt k 256
          k = 256
        end
        i = add row px
        p = ld32 fb i
        p = call mix p col k
        st32 fb i p
      end
    end
  end
endfn

; draw path points [from, upto) of the mark outline, offset to the mark's place
fn path_draw from:i64 upto:i64 mx:i64 my:i64
  a = static ASSETS
  base = shr P_MARK 1
  ox = shl mx 2
  oy = shl my 2
  for i from upto
    q = mul i 2
    q = add q base
    x = ld16 a q
    x = shl x 48
    x = sar x 48
    q = add q 1
    y = ld16 a q
    y = shl y 48
    y = sar y 48
    if ne x -32768
      x = add x ox
      y = add y oy
      call pen x y CHERRY
    end
  end
endfn

; glass mark revealed inside a growing soft circle of radius rad around its centre
fn img_reveal ofs:i64 x:i64 y:i64 w:i64 h:i64 rad:i64
  fb = static FB
  a = static ASSETS
  base = shr ofs 2
  hw = shr w 1
  hh = shr h 1
  r0 = sub rad 60
  if lt r0 0
    r0 = 0
  end
  r02 = mul r0 r0
  r2 = mul rad rad
  band = sub r2 r02
  if le band 0
    band = 1
  end
  for j 0 h
    yy = add y j
    row = mul yy SW
    src = mul j w
    src = add src base
    dy = sub j hh
    dy = mul dy dy
    for i 0 w
      dx = sub i hw
      dx = mul dx dx
      d2 = add dx dy
      if lt d2 r2
        ga = 256
        if gt d2 r02
          ga = sub r2 d2
          ga = mul ga 256
          ga = div ga band
        end
        k = add src i
        s = ld32 a k
        xx = add x i
        p = add row xx
        d = ld32 fb p
        d = call blend_pm d s ga
        st32 fb p d
      end
    end
  end
endfn

; ---------------------------------------------------------------- Bedrock: the read-only recovery shell
fn bed_static !hw
  call img I_MARK22 36 18 I_MARK22_W I_MARK22_H 256
  w = call tx F_MONO 76 36 T_BEDBAR_L 0x5a3a40
  call txr F_MONO 1884 36 T_BEDBAR_R 0x5a3a40
  call rr 0 58 1920 1 0 0xffebd5da
  ; agent dock: the four responders and the shell
  call card 22 286 76 448 38
  call chip 60 342 0x9f0b24 81 0
  call chip 60 424 0x7c4dff 71 0
  call chip 60 506 0xd99400 87 0
  call chip 60 588 0xc8102e 72 0
  call rr 40 640 40 1 0 0xffebd5da
  mx = shr I_MARK30_W 1
  mx = sub 60 mx
  call img I_MARK30 mx 664 I_MARK30_W I_MARK30_H 256
  ; main window
  call card 128 92 1130 892 18
  call disc_aa 156 122 7 0xff5f57
  call disc_aa 180 122 7 0xfebc2e
  call disc_aa 204 122 7 0x28c840
  w = call tx F_ROWT 232 130 T_BEDWIN INK
  call rr 1100 106 138 30 15 0xfffbe9ec
  call txc F_TINY 1169 126 T_READONLY CHERRY
  call rr 128 152 1130 1 0 0xffebd5da
  w = call tx F_BODY 168 196 T_BEDWIN2 MUTED
  for i 0 4
    y = mul i 112
    y = add y 236
    call row_card 168 y 1050 96 16
  end
  ; trace window
  call card 1282 92 616 892 18
  w = call tx F_ROWT 1310 130 T_TRACE INK
  call rr 1282 152 616 1 0 0xffebd5da
  ; taskbar
  call card -4 1030 1928 54 0
  call img I_MARK22 24 1046 I_MARK22_W I_MARK22_H 256
  w = call tx F_BODY 62 1063 T_TASK INK
endfn

; state of responder i at the current stage: 0 asleep, 1 working, 2 done
fn rstate i:i64 -> i64
  st0 = call sget S_BST
  a = mul i 2
  a = add a 1
  if lt st0 a
    ret 0
  end
  if eq st0 a
    ret 1
  end
  ret 2
endfn

fn resp_row i:i64 nk:i64 ring:i64 code:i64
  y = mul i 112
  y = add y 236
  s = call rstate i
  dim = 1
  if ne s 0
    dim = 0
  end
  cy = add y 48
  call chip 216 cy ring code dim
  ty = add y 42
  w = call tx F_ROWT 262 ty nk INK
  ty = add y 74
  k = T_Q_IDLE
  ok3 = call sget S_C3
  if eq i 0
    if eq s 1
      k = T_Q_RUN
    end
    if eq s 2
      k = T_Q_OK
    end
  end
  if eq i 1
    if eq s 1
      k = T_G_RUN
    end
    if eq s 2
      k = T_G_OK
      if eq ok3 0
        k = T_G_BAD
      end
    end
  end
  if eq i 2
    k = T_W_WAIT
    if eq s 2
      k = T_W_OK
      if eq ok3 0
        k = T_W_BAD
      end
    end
  end
  if eq i 3
    if eq s 1
      k = T_H_RUN
    end
    if eq s 2
      k = T_H_OK
    end
  end
  w = call tx F_BODY 262 ty k MUTED
  ic = 136
  col = 0xc9a9b0
  if eq s 1
    ic = 137
    col = CHERRY
  end
  if eq s 2
    ic = 135
    col = 0x1f9d55
  end
  ty = add y 58
  w = call glyph F_H2 ic 1170 ty col
endfn

; between stage changes only the working responder's icon pulses: redraw just that. returns the row's y or -1
fn bed_pulse -> i64
  for i 0 4
    s = call rstate i
    if eq s 1
      y = mul i 112
      y = add y 236
      ry = add y 22
      call restore 1160 ry 52 52
      t = call sget S_TMR
      t = and t 31
      if gt t 15
        t = sub 31 t
      end
      a = mul t 16
      col = call mix CHERRY 0xf3c3cc a
      ty = add y 58
      w = call glyph F_H2 137 1170 ty col
      ret ry
    end
  end
  ret -1
endfn

; dynamic: responders, summary and buttons. rectangle 150,220 .. 1240,970
fn bed_dyn
  call resp_row 0 T_Q 0x9f0b24 81
  call resp_row 1 T_G 0x7c4dff 71
  call resp_row 2 T_W 0xd99400 87
  call resp_row 3 T_H 0xc8102e 72
  st0 = call sget S_BST
  if lt st0 8
    ret
  end
  call txc F_SUB 693 724 T_ASKLOAD INK
  ok = call sget S_C3
  k = T_HEALTHY
  if eq ok 0
    k = T_NEEDREP
  end
  call txc F_BODY 693 758 k MUTED
  bs = call sget S_BSEL
  if eq bs 0
    call rr 400 810 312 64 32 0x50c8102e
  else
    call rr 732 810 264 64 32 0x50c8102e
  end
  call button 406 816 300 T_BTN_LOAD
  call row_card 738 816 252 52 26
  call txc F_BTN 864 849 T_BTN_STAY INK
endfn

; dynamic: the trace log. rectangle 1294,160 .. 1886,970
fn trace_dyn
  tl = static TL
  n = call sget S_TL
  for i 0 n
    ln = mul i 96
    m = 0
    for j 0 95
      q = add ln j
      c = ld8 tl q
      if eq c 0
        break
      end
      m = add m 1
    end
    if gt m 0
      s = slice tl ln m
      y = mul i 30
      y = add y 190
      w = call tbuf F_MONO 1310 y s 0x5a3a40
    end
  end
endfn

; dynamic: the taskbar clock. rectangle 1760,1036 .. 1910,1076
fn clock_dyn hm:i64
  b = static TP
  h = div hm 100
  m = urem hm 100
  q = div h 10
  q = add q 48
  st8 b 0 q
  q = urem h 10
  q = add q 48
  st8 b 1 q
  st8 b 2 58
  q = div m 10
  q = add q 48
  st8 b 3 q
  q = urem m 10
  q = add q 48
  st8 b 4 q
  s = slice b 0 5
  w = call tbuf_w F_MONO s
  x = sub 1890 w
  w = call tbuf F_MONO x 1063 s INK
endfn

; ---------------------------------------------------------------- terminal mode: the dark FORGE shell
fn term_static
  fb = static FB
  m = mul SW SH
  for i 0 m
    st32 fb i 0x2b070d
  end
  call rr 0 0 1920 64 0 0xff3a0c15
  call img I_MARKW22 28 21 I_MARKW22_W I_MARKW22_H 256
  w = call tx F_BODY 66 39 T_TERMT 0xffffff
  call txr F_MONO 1890 39 T_TERMR 0xd9a7b0
endfn

; dynamic: lines and prompt. rectangle 20,80 .. 1900,1060
fn term_dyn ph:i64
  tl = static TL
  n = call sget S_TL
  for i 0 n
    ln = mul i 96
    m = 0
    for j 0 95
      q = add ln j
      c = ld8 tl q
      if eq c 0
        break
      end
      m = add m 1
    end
    if gt m 0
      s = slice tl ln m
      y = mul i 30
      y = add y 116
      w = call tbuf F_MONO2 40 y s 0xf3dfe3
    end
  end
  y = mul n 30
  y = add y 116
  w = call tx F_MONO2 40 y T_PROMPT CHERRY
  tp = static TP
  ti = static TIN
  k = 0
  for i 0 60
    c = ld8 ti i
    if eq c 0
      break
    end
    st8 tp i c
    k = add k 1
  end
  x = add 40 w
  if gt k 0
    s = slice tp 0 k
    w2 = call tbuf F_MONO2 x y s 0xffffff
    x = add x w2
  end
  if eq ph 0
    cy = sub y 18
    call rr x cy 11 22 0 0xffc8102e
  end
endfn
