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
  call sets_init
  call wall_still fb
  so = call th_soda
  if eq so 0
    hh = shr SH 1
    call veil 0 0 SW hh 0 0xaa006414050a
    call veil 0 hh SW hh 0 0x6400be14050a
  end
endfn

; the start-up terminal stands on a plain dark ground, whatever the theme: its tiles are dark
fn draw_base_dark
  call fx_init SW SH
  call gset G_W SW
  call gset G_H SH
  call gfx_size SW SH
  call rr 0 0 SW SH 0 0xff14050a
  call veil 0 0 SW SH 0 0x0000402a0c16
endfn

; a hairline on the wallpaper or on its glass: light over the lava, ink in the pale room. a: how strong, 0..255
fn hair a:i64 -> i64
  c = call on_wall WHITE
  a = shl a 24
  c = or c a
  ret c
endfn

; top bar: the mark, where you are, and what is true of the computer; the hairline under it
fn topbar kl:i64 kr:i64
  call brand 24 12 0
  wc = call on_wall WHITE
  w = call tx F_BTN 84 35 kl wc
  call txr F_BODY 1884 35 kr wc
  hc = call hair 80
  call rr 0 58 1920 1 0 hc
endfn

; floating pill with the keys that work, at the bottom of the screen
fn bottom_pill k:i64
  w = call tx_w F_BODY k
  pw = add w 64
  hw = shr pw 1
  x = sub 960 hw
  call ws_glass x 1006 pw 48 24 226
  wc = call on_wall WHITE
  call txc F_BODY 960 1035 k wc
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
; the picture of row i: the desktop, a check-up, a terminal, power
fn menu_icon i:i64 -> i64
  g = 27
  if eq i 1
    g = 19
  end
  if eq i 2
    g = 3
  end
  if eq i 3
    g = 18
  end
  ret g
endfn
fn menu_row i:i64 sel:i64 nk:i64 sk:i64 cd:i64
  y = mul i 106
  y = add y 398
  tc = INK
  sc = BODYC
  call raise 586 y 748 92 16 1
  g = call menu_icon i
  iy = add y 32
  if eq i sel
    c = call pk 16 CHERRY 256
    call rrect 586 y 748 92 c
    call veil 586 y 748 92 16 0x26000000
    tc = WHITE
    sc = WHITE
    ty = add y 56
    w = call glyph F_ROWT 134 1290 ty WHITE
    call ic g 612 iy 28 WHITE
  else
    c = call pk 16 0xfffafa 256
    call rrect 586 y 748 92 c
    call veil 586 y 748 92 16 0x1ac98a96
    call ic g 612 iy 28 CHERRY
  end
  ty = add y 40
  w = call tx F_ROWT 662 ty nk tc
  ty = add y 70
  if eq cd 0
    w = call tx F_BODY 662 ty sk sc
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
  if eq c0 1
    call menu_dyn cd
  end
endfn

fn menu_static sel:i64 cd:i64
  call topbar T_BAR_BOOT_L T_BAR_BOOT_R
  ww = call tx_w F_TITLE T_WORD
  tw = add I_MARK86_W 56
  tw = add tw ww
  hw = shr tw 1
  x = sub 960 hw
  call brand x 112 2
  x = add x I_MARK86_W
  x = add x 56
  wc = call on_wall WHITE
  w = call tx F_TITLE x 194 T_WORD wc
  call txc F_SUB 960 288 T_TAG1 wc
  wc = call on_wall 0xf0dfe2
  call txc F_BODY 960 322 T_TAG2 wc
  call raise 550 366 820 484 24 4
  call ws_glass 550 366 820 484 24 226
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
  st8 b n 32
  n = add n 1
  st8 b n 115
  n = add n 1
  sl = slice b 0 n
  w = call tbuf F_BODY 662 468 sl WHITE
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


; Bedrock came up by itself because GRUB had to pass over the system's own slot. BREPS word 0: 1 it will put that slot back, 2 it
; did, 3 it could not; word 1: 1 once NeOS was started after that without being asked
static BREPS 32
fn brep_get w:i64 -> i64
  r = static BREPS
  v = ld64 r w
  ret v
endfn
fn brep_set w:i64 v:i64
  r = static BREPS
  st64 r w v
endfn

; ---------------------------------------------------------------- Bedrock: the read-only recovery shell
; the check-up at the left on a light sheet, what they found at the right on dark glass, the keys below
fn bed_static
  rp = call brep_get 0
  if eq rp 0
    call topbar T_BEDBAR_L T_BEDBAR_R
  else
    call topbar T_BEDBAR_L T_BEDBAR_R2
  end
  call raise 36 88 1216 892 24 4
  call ws_glass 36 88 1216 892 24 226
  call ws_sheet 46 98 1196 872 18
  if eq rp 0
    w = call tx F_H1 80 160 T_BEDWIN INK
    w = call tx F_BODY 80 196 T_BEDWIN2 BODYC
    t = call pu_tint 2
    c = call pk 15 t 256
    call rrect 1096 128 112 30 c
    call txc F_SMALL 1152 148 T_READONLY 0x1b6b47
  else
    ; the one time Bedrock writes: it says so, and the chip that says "Read-only" is not shown
    w = call tx F_H1 80 160 T_BEDREP INK
    w = call tx F_BODY 80 196 T_BEDREP2 BODYC
  end
  call raise 1272 88 612 892 24 4
  call ws_glass 1272 88 612 892 24 236
  wc = call on_wall WHITE
  w = call tx F_SUB 1300 138 T_TRACE wc
  hc = call hair 64
  call rr 1300 162 556 1 0 hc
  call bottom_pill T_TASK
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

; row i: the agent on a tile of its colour, its name, what it found, and a mark at the right
fn resp_row i:i64 nk:i64
  y = mul i 112
  y = add y 236
  s = call rstate i
  call raise 80 y 1128 96 14 1
  c = call pk 14 0xfffdfd 256
  call rrect 80 y 1128 96 c
  p = add i 1
  t = call pu_tint p
  c = call pk 14 t 256
  ty = add y 14
  call rrect 98 ty 68 68 c
  mood = 1
  if eq s 0
    mood = 0
  end
  if eq s 1
    mood = 2
  end
  ty = add y 24
  call agent_sprite i mood 108 ty
  ty = add y 43
  w = call tx F_ROWT 188 ty nk INK
  ty = add y 72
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
      rp = call brep_get 0
      if eq rp 2
        k = T_W_FIX
      end
      if eq rp 3
        k = T_W_NOFIX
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
  w = call tx F_BODY 188 ty k BODYC
  ; at the right: a grey ring, a red ring at work, a green disc with a tick, or an amber one when something is wrong
  ty = add y 34
  if eq s 0
    c = call pk 14 0xd6c9cc 256
    call rrect 1158 ty 28 28 c
    ty = add ty 2
    c = call pk 12 0xfffdfd 256
    call rrect 1160 ty 24 24 c
  end
  if eq s 1
    call bed_ring ty CHERRY
  end
  if eq s 2
    col = 0x1f7a40
    bad = 0
    if eq ok3 0
      if eq i 1
        bad = 1
      end
      if eq i 2
        bad = 1
      end
    end
    if eq bad 1
      col = 0xa85a00
    end
    c = call pk 14 col 256
    call rrect 1158 ty 28 28 c
    if eq bad 0
      ty = add ty 5
      call ic 52 1163 ty 18 WHITE
    else
      hy = add ty 6
      call rr 1171 hy 3 9 1 0xffffffff
      hy = add ty 18
      call rr 1171 hy 3 3 1 0xffffffff
    end
  end
endfn
fn bed_ring y:i64 col:i64
  c = call pk 14 col 256
  call rrect 1158 y 28 28 c
  y1 = add y 3
  c = call pk 11 0xfffdfd 256
  call rrect 1161 y1 22 22 c
  y1 = add y 9
  c = call pk 5 col 256
  call rrect 1167 y1 10 10 c
endfn

; between stage changes only the working responder's icon pulses: redraw just that. returns the row's y or -1
fn bed_pulse -> i64
  for i 0 4
    s = call rstate i
    if eq s 1
      y = mul i 112
      y = add y 236
      ry = add y 22
      t = call sget S_TMR
      t = and t 31
      if gt t 15
        t = sub 31 t
      end
      a = mul t 12
      col = call mix CHERRY 0xf3c3cc a
      ty = add y 34
      call bed_ring ty col
      ret ry
    end
  end
  ret -1
endfn

; dynamic: responders, summary and buttons. rectangle 60,220 .. 1240,970
fn bed_dyn
  call resp_row 0 T_Q
  call resp_row 1 T_G
  call resp_row 2 T_W
  call resp_row 3 T_H
  st0 = call sget S_BST
  if lt st0 8
    ret
  end
  ; the verdict on a band of its colour: green when all is well, amber when something needs a repair
  ok = call sget S_C3
  k = T_HEALTHY
  p = 2
  col = 0x1b6b47
  g = 52
  if eq ok 0
    k = T_NEEDREP
    p = 3
    col = 0x8a4b08
    g = 25
  end
  rp = call brep_get 0
  if eq ok 1
    if eq rp 2
      k = T_REPAIRED
    end
    if eq rp 3
      k = T_NOTREP
      p = 3
      col = 0x8a4b08
      g = 25
    end
  end
  t = call pu_tint p
  c = call pk 14 t 256
  call rrect 80 708 1128 92 c
  call ic g 104 738 32 col
  ; asked to put the files back from the snapshot: the question says so, and Start NeOS is the yes
  fb = call brep_get 2
  q = T_ASKLOAD
  if ne fb 0
    q = T_ASKBACK
    k = T_BACKBODY
  end
  w = call tx F_ROWT 160 748 q INK
  w = call tx F_BODY 160 777 k BODYC
  bs = call sget S_BSEL
  if eq bs 0
    call rr 966 884 248 64 20 0x50c8102e
  end
  if eq bs 1
    call rr 754 884 200 64 20 0x50c8102e
  end
  if eq bs 2
    call rr 78 884 272 64 20 0x50c8102e
  end
  call raise 84 890 260 52 14 1
  c = call pk 14 0xffffff 256
  call rrect 84 890 260 52 c
  q = T_BTN_BACK
  if ne fb 0
    q = T_BTN_BACKOFF
  end
  call txc F_BTN 214 923 q INK
  call nbutton 972 890 236 T_BTN_LOAD
  call raise 760 890 188 52 14 1
  c = call pk 14 0xffffff 256
  call rrect 760 890 188 52 c
  call txc F_BTN 854 923 T_BTN_STAY INK
endfn

; dynamic: the trace log. rectangle 1290,170 .. 1870,970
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
      y = add y 200
      wc = call on_wall 0xf0dfe2
      w = call tbuf F_MONO 1300 y s wc
    end
  end
endfn

; dynamic: the clock at the lower right. rectangle 1760,1006 .. 1910,1056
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
  wc = call on_wall WHITE
  w = call tbuf F_MONO x 1035 s wc
endfn

