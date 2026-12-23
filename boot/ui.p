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
; the drive was opened with the recovery key: the next password screens change its password
const S_REC 18
; the drive has a recovery key
const S_RKHAS 19
const S_BB 40
const S_PB 44
const S_T0 48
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
static TL 11520
static BRIMG 65536
static TP 256
; small text on the light sheets: darker than MUTED, 8:1
const BODYC 0x5a3a40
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

; the lava, standing still, with the shade that sign-in has over it (docs/DESIGN.md, section 9)
fn draw_base
  call fx_init SW SH
  call gset G_W SW
  call gset G_H SH
  call gfx_size SW SH
  fb = static FB
  call lv_draw fb 0
  hh = shr SH 1
  call veil 0 0 SW hh 0 0xaa006414050a
  call veil 0 hh SW hh 0 0x6400be14050a
endfn

; top status bar in mono, with a hairline under it
fn topbar kl:i64 kr:i64
  w = call tx F_MONO 36 36 kl WHITE
  call txr F_MONO 1884 36 kr WHITE
  call rr 0 58 1920 1 0 0x50ffffff
endfn

; floating hint pill at the bottom of the screen
fn bottom_pill k:i64
  w = call tx_w F_MONO k
  pw = add w 64
  hw = shr pw 1
  x = sub 960 hw
  call ws_glass x 1006 pw 48 24 226
  call txc F_MONO 960 1036 k WHITE
endfn

; an image centred on cx
fn img_c ofs:i64 cx:i64 y:i64 w:i64 h:i64
  hw = shr w 1
  x = sub cx hw
  call img ofs x y w h 256
endfn

fn nbutton x:i64 y:i64 w:i64 k:i64
  call raise x y w 52 14 1
  c = call pk 14 CHERRY 256
  call rrect x y w 52 c
  call veil x y w 52 14 0x26000000
  hw = shr w 1
  cx = add x hw
  by = add y 33
  call txc F_BTN cx by k WHITE
endfn

; ---------------------------------------------------------------- NeSecure
fn sec_card tk:i64 sk:i64
  call topbar T_BAR_SEC_L T_BAR_SEC_R
  x = sub CX 12
  y = sub CY 12
  w = add CW 24
  h = add CH 24
  call raise x y w h 28 4
  call ws_glass x y w h 28 226
  call ws_sheet CX CY CW CH 18
  call img_c I_MARK86 960 294 I_MARK86_W I_MARK86_H
  call txc F_H1 960 432 tk INK
  call txc F_BODY 960 470 sk BODYC
endfn

fn pw_static first:i64
  tk = T_TYPEPW
  sk = T_LOCKSUB
  bk = T_BTN_UNLOCK
  m = call sget S_RKHAS
  if ne m 0
    sk = T_RKSUB
  end
  if eq first 1
    tk = T_SETPW
    sk = T_SETSUB
    rec = call sget S_REC
    if ne rec 0
      sk = T_RKNEW
    end
    bk = T_BTN_CONT
  end
  if eq first 2
    tk = T_CONFIRM
    sk = T_CONFSUB
    bk = T_BTN_SET
  end
  call sec_card tk sk
  call nbutton 740 650 440 bk
  call txc F_SMALL 960 760 T_PQ BODYC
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
  call ws_field x 510 440 21
  cx = add x 58
  for i 0 n
    if ge i 19
      break
    end
    call disc_aa cx 536 6 INK
    cx = add cx 19
  end
  if eq ph 0
    c2 = sub cx 8
    call rr c2 522 2 28 1 0xffc8102e
  end
  if ne e 0
    e = sub e 1
    call txc F_BTN 960 598 e 0xa30c24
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
  call txc F_SMALL 960 760 T_PQ BODYC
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
  w = call tbuf F_MONO x 566 s BODYC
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
  call txc F_SMALL 960 760 T_PQ BODYC
endfn

fn msg_static tk:i64 sk:i64
  call raise 708 318 504 384 28 4
  call ws_glass 708 318 504 384 28 226
  call ws_sheet 720 330 480 360 18
  call img_c I_MARK86 960 380 I_MARK86_W I_MARK86_H
  call txc F_H1 960 540 tk INK
  call txc F_BODY 960 582 sk BODYC
endfn

; ---------------------------------------------------------------- NeoBoot menu
fn menu_row i:i64 sel:i64 nk:i64 sk:i64 cd:i64
  y = mul i 106
  y = add y 398
  tc = INK
  sc = BODYC
  call raise 586 y 748 92 16 1
  if eq i sel
    c = call pk 16 CHERRY 256
    call rrect 586 y 748 92 c
    call veil 586 y 748 92 16 0x26000000
    tc = WHITE
    sc = WHITE
    ty = add y 56
    w = call glyph F_ROWT 134 614 ty WHITE
  else
    c = call pk 16 0xfffafa 256
    call rrect 586 y 748 92 c
    call veil 586 y 748 92 16 0x1ac98a96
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
  call rr 586 842 748 1 0 0x50ffffff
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
  w = call tx F_TITLE x 204 T_WORD WHITE
  call txc F_SUB 960 284 T_TAG1 WHITE
  call txc F_SUB2 960 318 T_TAG2 0xf0dfe2
  call raise 550 366 820 560 24 4
  call ws_glass 550 366 820 560 24 226
  call txc F_MONO 960 886 T_MENU_HINT 0xf0dfe2
  call bottom_pill T_PILL
endfn

; dynamic: the countdown line on the selected first row. rectangle 650,450 .. 1320,478
fn menu_dyn cd:i64
  if le cd 0
    ret
  end
  b = static TP
  n = call ntext T_O_NEOS3
  tx0 = static NTXT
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
  w = call tbuf F_BODY 650 468 sl WHITE
endfn

; ---------------------------------------------------------------- NeOS start-up: Lava Lamp Liquid
; soft ramp: 0 when e <= 0, 256 when e >= w
fn ramp e:i64 w:i64 -> i64
  if le e 0
    ret 0
  end
  if ge e w
    ret 256
  end
  r = mul e 256
  r = div r w
  ret r
endfn

; Composite the logo layers over the restored background. Every pixel has a flow value u (0..65535, distance along
; the tube from the pour point). fd: how far the flat ink has run, rv: how far the glass has formed,
; fr: how far the cherry liquid has poured (the loader), ph: phase of the flowing lava blobs,
; du: how much of each blob cycle is liquid (38000 while pumping; 65536 and up: the liquid settles, as in the reference).
; The glass goes down first and the liquid over it: both at full strength give back the reference render.
fn lava_draw fd:i64 rv:i64 fr:i64 ph:i64 du:i64
  fb = static FB
  a = static ASSETS
  bs = shr I_LSHELL 2
  bl = shr I_LLIQ 2
  bf = shr I_LFLAT 2
  bu = shr U_FLOW 1
  for j 0 L_H
    yy = add L_Y j
    row = mul yy SW
    row = add row L_X
    src = mul j L_W
    for i 0 L_W
      q = add src i
      uq = add bu q
      u = ld16 a uq
      e = sub rv u
      ks = call ramp e 1300
      e = sub fd u
      kf = call ramp e 900
      any = or ks kf
      if ne any 0
        p = add row i
        d = ld32 fb p
        if gt kf 0
          kf = mul kf 256
          t = sub 256 ks
          kf = mul kf t
          kf = shr kf 16
          sq = add bf q
          s = ld32 a sq
          d = call blend_pm d s kf
        end
        if gt ks 0
          sq = add bs q
          s = ld32 a sq
          d = call blend_pm d s ks
          sa = s
          e = sub fr u
          lk = call ramp e 900
          if gt lk 0
            v = mul u 3
            v = sub v ph
            v = and v 0xffff
            b1 = 256
            if lt du 65536
              e = sub du v
              b1 = call ramp e 5000
              b2 = call ramp v 5000
              if lt b2 b1
                b1 = b2
              end
            end
            lk = mul lk b1
            lk = shr lk 8
            lk = mul lk ks
            lk = shr lk 8
            if gt lk 0
              sq = add bl q
              s = ld32 a sq
              d = call blend_pm d s lk
            end
          end
          ; the glass arriving: a bright leading edge
          e = sub rv u
          if ge e 0
            if lt e 2600
              w = sub 2600 e
              w = mul w 120
              w = div w 2600
              al = shr sa 24
              w = mul w al
              w = shr w 8
              d = call mix d 0xffffff w
            end
          end
        end
        st32 fb p d
      end
    end
  end
endfn

; a soft glowing dot of radius r px at quarter-pixel (x4, y4), strength a (0..256)
fn glowdot x4:i64 y4:i64 r:i64 a:i64 col:i64
  fb = static FB
  cx = shr x4 2
  cy = shr y4 2
  r4 = shl r 2
  rr2 = mul r4 r4
  x0 = sub cx r
  x1 = add cx r
  x1 = add x1 1
  y0 = sub cy r
  y1 = add cy r
  y1 = add y1 1
  x0 = call clamp x0 0 SW
  x1 = call clamp x1 0 SW
  y0 = call clamp y0 0 SH
  y1 = call clamp y1 0 SH
  for py y0 y1
    row = mul py SW
    ey = shl py 2
    ey = add ey 2
    ey = sub ey y4
    ey = mul ey ey
    for px x0 x1
      ex = shl px 2
      ex = add ex 2
      ex = sub ex x4
      ex = mul ex ex
      d2 = add ex ey
      if lt d2 rr2
        k = sub rr2 d2
        k = mul k 256
        k = div k rr2
        k = mul k k
        k = shr k 8
        k = mul k a
        k = shr k 8
        i = add row px
        p = ld32 fb i
        p = call mix p col k
        st32 fb i p
      end
    end
  end
endfn

; sweep point i, in quarter pixels
fn sweep_x i:i64 -> i64
  a = static ASSETS
  q = shr P_SWEEP 1
  k = mul i 2
  q = add q k
  x = ld16 a q
  x = shl x 48
  x = sar x 48
  ret x
endfn

fn sweep_y i:i64 -> i64
  a = static ASSETS
  q = shr P_SWEEP 1
  k = mul i 2
  q = add q k
  q = add q 1
  y = ld16 a q
  y = shl y 48
  y = sar y 48
  ret y
endfn

; the comet: a tapering cherry trail of n points ending at point head, with a hot white core
fn comet head:i64 n:i64
  for k 0 n
    idx = sub head k
    if lt idx 0
      break
    end
    x = call sweep_x idx
    y = call sweep_y idx
    f = sub n k
    a = mul f 200
    a = div a n
    r = mul f 10
    r = div r n
    r = add r 3
    call glowdot x y r a CHERRY
  end
  x = call sweep_x head
  y = call sweep_y head
  call glowdot x y 18 70 0xff6b84
  call glowdot x y 5 230 0xffffff
endfn

; bounding box (pixels) of the comet's last n points, padded for the glow: packs x0,y0,x1,y1 into S_BB..S_BB+3
fn comet_box head:i64 n:i64
  x0 = 9999
  y0 = 9999
  x1 = -9999
  y1 = -9999
  for k 0 n
    idx = sub head k
    if lt idx 0
      break
    end
    x = call sweep_x idx
    x = sar x 2
    y = call sweep_y idx
    y = sar y 2
    if lt x x0
      x0 = x
    end
    if gt x x1
      x1 = x
    end
    if lt y y0
      y0 = y
    end
    if gt y y1
      y1 = y
    end
  end
  x0 = sub x0 22
  y0 = sub y0 22
  x1 = add x1 22
  y1 = add y1 22
  x0 = call clamp x0 0 SW
  x1 = call clamp x1 0 SW
  y0 = call clamp y0 0 SH
  y1 = call clamp y1 0 SH
  call sset S_BB x0
  b = add S_BB 1
  call sset b y0
  b = add S_BB 2
  call sset b x1
  b = add S_BB 3
  call sset b y1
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


; ---------------------------------------------------------------- Bedrock: the read-only recovery shell
fn bed_static
  call img I_MARK22 36 18 I_MARK22_W I_MARK22_H 256
  w = call tx F_MONO 76 36 T_BEDBAR_L WHITE
  call txr F_MONO 1884 36 T_BEDBAR_R WHITE
  call rr 0 58 1920 1 0 0x50ffffff
  ; agent dock: the four responders and the shell
  call ncard 22 286 76 448 38
  call chip 60 342 0x9f0b24 81 0
  call chip 60 424 0x7c4dff 71 0
  call chip 60 506 0xd99400 87 0
  call chip 60 588 0xc8102e 72 0
  call rr 40 640 40 1 0 0xffebd5da
  mx = shr I_MARK30_W 1
  mx = sub 60 mx
  call img I_MARK30 mx 664 I_MARK30_W I_MARK30_H 256
  ; main window
  call ncard 128 92 1130 892 18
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
  call ncard 1282 92 616 892 18
  w = call tx F_ROWT 1310 130 T_TRACE INK
  call rr 1282 152 616 1 0 0xffebd5da
  ; taskbar
  call ncard -4 1030 1928 54 0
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
  call nbutton 406 816 300 T_BTN_LOAD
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

