; ---------------------------------------------------------------- Terminal mode: a tiled, keyboard-first environment
; Up to four tiles share the screen the way a tiling Wayland compositor lays them out: one full, two side by side,
; a master on the left with two stacked on the right, or a 2x2 grid. A tile is a shell (neosh) or a file manager.
;   F2 new shell tile   F3 new file manager tile   F4 close tile   Tab next tile   Esc back to the boot menu
; The top bar shows the workspace, then network, power and the clock on the right.
const S_TLC 52
const S_NT 60
const S_FT 61
const S_TKND 62
const S_FDIR 76
const S_FSEL 80
const S_TT 68
const S_G 70
const TERM_BG 0x1a0408
const TILE_BG 0x260710
const TILE_BAR 0x320a15

; geometry of tile i for the current tile count, into S_G .. S_G+3 (x, y, w, h)
fn tile_geom i:i64
  n = call sget S_NT
  x = 16
  y = 60
  w = 1888
  h = 1004
  hw = 938
  hh = 496
  if eq n 2
    w = hw
    if eq i 1
      x = 966
    end
  end
  if eq n 3
    w = hw
    if gt i 0
      x = 966
      h = hh
      if eq i 2
        y = 568
      end
    end
  end
  if eq n 4
    w = hw
    h = hh
    if eq i 1
      x = 966
    end
    if eq i 2
      y = 568
    end
    if eq i 3
      x = 966
      y = 568
    end
  end
  call sset S_G x
  b = add S_G 1
  call sset b y
  b = add S_G 2
  call sset b w
  b = add S_G 3
  call sset b h
endfn

fn gget k:i64 -> i64
  b = add S_G k
  r = call sget b
  ret r
endfn

fn tile_kind i:i64 -> i64
  b = add S_TKND i
  r = call sget b
  ret r
endfn

; open a new tile of kind (0 shell, 1 files) and focus it
fn tile_new kind:i64
  n = call sget S_NT
  if ge n 4
    call tprint T_TILEFULL
    ret
  end
  b = add S_TKND n
  call sset b kind
  call sset S_FT n
  call sset S_TT n
  n1 = add n 1
  call sset S_NT n1
  call tclear_all
  call tclear_in
  if eq kind 0
    call tprint T_T1
    call tprint T_T2
  else
    sd = add S_FDIR n
    call sset sd 0
    ss = add S_FSEL n
    call sset ss 0
  end
endfn

; close the focused tile; the ones after it move up, keeping their scrollback
fn tile_close
  n = call sget S_NT
  if le n 1
    ret
  end
  f = call sget S_FT
  tl = static TL
  last = sub n 1
  for i f last
    j = add i 1
    k = call tile_kind j
    b = add S_TKND i
    call sset b k
    b = add S_FDIR j
    v = call sget b
    b = add S_FDIR i
    call sset b v
    b = add S_FSEL j
    v = call sget b
    b = add S_FSEL i
    call sset b v
    da = mul i 2880
    sa = mul j 2880
    for q 0 2880
      s = add sa q
      x = ld8 tl s
      d = add da q
      st8 tl d x
    end
    call sset S_TT j
    cs = call tl_cnt_slot
    c = call sget cs
    call sset S_TT i
    cd = call tl_cnt_slot
    call sset cd c
  end
  call sset S_NT last
  if ge f last
    f = sub last 1
  end
  call sset S_FT f
  call sset S_TT f
  call tclear_in
endfn

; ---------------------------------------------------------------- the file manager's view of the NeOS disk
; Each folder lists the real areas of the drive NeBoot just read. entry (dir, i) -> name text, or 0 past the end
fn fs_name dir:i64 i:i64 -> i64
  if eq dir 0
    if eq i 0
      ret T_FBOOT
    end
    if eq i 1
      ret T_FBED
    end
    if eq i 2
      ret T_FNEOS
    end
    if eq i 3
      ret T_FHDR
    end
    ret 0
  end
  if eq dir 1
    if eq i 0
      ret T_FNEBOOT
    end
    if eq i 1
      ret T_FASSETS
    end
    ret 0
  end
  if eq dir 2
    if eq i 0
      ret T_FMANI
    end
    if eq i 1
      ret T_FQ
    end
    if eq i 2
      ret T_FG
    end
    if eq i 3
      ret T_FW
    end
    if eq i 4
      ret T_FC
    end
    ret 0
  end
  if eq dir 3
    if eq i 0
      ret T_FVOL
    end
  end
  ret 0
endfn

fn fs_count dir:i64 -> i64
  n = 0
  for i 0 8
    k = call fs_name dir i
    if eq k 0
      break
    end
    n = add n 1
  end
  ret n
endfn

; folder an entry opens, or 0 for a file
fn fs_target dir:i64 i:i64 -> i64
  if eq dir 0
    if lt i 3
      r = add i 1
      ret r
    end
  end
  ret 0
endfn

fn fs_kind dir:i64 i:i64 -> i64
  t = call fs_target dir i
  if ne t 0
    ret T_KDIR
  end
  if eq dir 0
    ret T_KFILE
  end
  if eq dir 1
    if eq i 0
      ret T_KKERN
    end
    ret T_KFILE
  end
  if eq dir 2
    ret T_KRO
  end
  ret T_KENC
endfn

; size in bytes, or -1 when it is not a fixed area
fn fs_size dir:i64 i:i64 -> i64
  if eq dir 0
    if eq i 3
      ret 512
    end
    ret -1
  end
  if eq dir 1
    if eq i 1
      ret ASSET_BYTES
    end
    ret -1
  end
  if eq dir 2
    if eq i 0
      ret BR_BYTES
    end
    ret 256
  end
  r = mul NSEC 512
  ret r
endfn

; "512 B", "64 KiB", "5.4 MiB" into TP; returns the length
fn fmt_size v:i64 -> i64
  b = static TP
  n = 0
  u = 66
  w = v
  fr = 0
  unit = 0
  if ge v 1048576
    w = shr v 20
    fr = and v 1048575
    fr = mul fr 10
    fr = shr fr 20
    unit = 2
  else
    if ge v 1024
      w = shr v 10
      unit = 1
    end
  end
  ; integer part, up to 4 digits
  started = 0
  dv = 1000
  for k 0 4
    dg = div w dv
    dg = urem dg 10
    if gt dg 0
      started = 1
    end
    if eq dv 1
      started = 1
    end
    if eq started 1
      c = add dg 48
      st8 b n c
      n = add n 1
    end
    dv = div dv 10
  end
  if eq unit 2
    st8 b n 46
    n = add n 1
    c = add fr 48
    st8 b n c
    n = add n 1
  end
  st8 b n 32
  n = add n 1
  if eq unit 1
    st8 b n 75
    n = add n 1
    st8 b n 105
    n = add n 1
  end
  if eq unit 2
    st8 b n 77
    n = add n 1
    st8 b n 105
    n = add n 1
  end
  st8 b n u
  n = add n 1
  ret n
endfn

; small drawn icons
fn icon_folder x:i64 y:i64
  call rr x y 10 5 2 0xffb30b27
  y1 = add y 3
  call rr x y1 22 15 3 0xffc8102e
  x1 = add x 2
  y2 = add y 6
  call rr x1 y2 18 2 1 0x40ffffff
endfn

fn icon_file x:i64 y:i64 col:i64
  x1 = add x 3
  call rr x1 y 16 20 3 0xff6b3a44
  x2 = add x 4
  y1 = add y 1
  ca = or col 0xff000000
  call rr x2 y1 14 18 2 ca
  x3 = add x 7
  y3 = add y 7
  call rr x3 y3 8 1 0 0x90ffffff
  y3 = add y3 4
  call rr x3 y3 8 1 0 0x90ffffff
endfn

fn draw_files i0:i64 x:i64 y:i64 w:i64 h:i64 foc:i64
  sd = add S_FDIR i0
  dir = call sget sd
  ss = add S_FSEL i0
  sel = call sget ss
  ; breadcrumb
  bx = add x 18
  iy0 = add y 47
  call icon_folder bx iy0
  tx0 = add bx 32
  ty = add y 64
  ww = call tx F_ROWT tx0 ty T_FROOT 0xffffff
  if gt dir 0
    tx0 = add tx0 ww
    ww = call tx F_ROWT tx0 ty T_SLASH 0xb98d96
    tx0 = add tx0 ww
    k = T_FBOOT
    if eq dir 2
      k = T_FBED
    end
    if eq dir 3
      k = T_FNEOS
    end
    ww = call tx F_ROWT tx0 ty k 0xffffff
  end
  ; column header
  hy = add y 102
  cx1 = add x 56
  cx2 = add x w
  cx2 = sub cx2 300
  cx3 = add x w
  cx3 = sub cx3 170
  ww = call tx F_SMALL cx1 hy T_FHDR_N 0xb98d96
  ww = call tx F_SMALL cx2 hy T_FHDR_S 0xb98d96
  ww = call tx F_SMALL cx3 hy T_FHDR_K 0xb98d96
  ly = add y 114
  lx = add x 16
  lw = sub w 32
  call rr lx ly lw 1 0 0xff4a1621
  n = call fs_count dir
  for i 0 n
    ry = mul i 44
    ry = add ry 124
    ry = add ry y
    if eq i sel
      ca = 0x38c8102e
      if eq foc 1
        ca = 0x70c8102e
      end
      call rr lx ry lw 40 10 ca
    end
    t = call fs_target dir i
    ix = add x 26
    iy = add ry 10
    if ne t 0
      call icon_folder ix iy
    else
      col = 0xf3dfe3
      if eq dir 2
        col = 0xf6d48a
      end
      if eq dir 3
        col = 0xe98a9b
      end
      call icon_file ix iy col
    end
    ty = add ry 27
    k = call fs_name dir i
    ww = call tx F_BODY cx1 ty k 0xffffff
    sz = call fs_size dir i
    if ge sz 0
      m = call fmt_size sz
      tp = static TP
      s = slice tp 0 m
      ww = call tbuf F_MONO cx2 ty s 0xe5c9cf
    else
      ww = call tx F_MONO cx2 ty T_DASH 0x9c7680
    end
    k = call fs_kind dir i
    ww = call tx F_SMALL cx3 ty k 0xd9b3bb
  end
  fy = add y h
  fy = sub fy 18
  fx = add x 18
  ww = call tx F_SMALL fx fy T_FHINT 0x9c7680
endfn

; shell tile: the last lines that fit, then the prompt (and the caret if focused)
fn draw_shell i:i64 x:i64 y:i64 h:i64 foc:i64 ph:i64
  tl = static TL
  call sset S_TT i
  cs = call tl_cnt_slot
  n = call sget cs
  avail = sub h 70
  fit = div avail 28
  first = 0
  tot = add n 1
  if gt tot fit
    first = sub tot fit
  end
  base = mul i 2880
  lx = add x 20
  row = 0
  for k first n
    ln = mul k 96
    ln = add ln base
    m = 0
    for j 0 95
      q = add ln j
      c = ld8 tl q
      if eq c 0
        break
      end
      m = add m 1
    end
    yy = mul row 28
    yy = add yy y
    yy = add yy 72
    if gt m 0
      s = slice tl ln m
      ww = call tbuf F_MONO2 lx yy s 0xf3dfe3
    end
    row = add row 1
  end
  yy = mul row 28
  yy = add yy y
  yy = add yy 72
  ww = call tx F_MONO2 lx yy T_PROMPT CHERRY
  if eq foc 1
    tp = static TP
    ti = static TIN
    kk = 0
    for q 0 60
      c = ld8 ti q
      if eq c 0
        break
      end
      st8 tp q c
      kk = add kk 1
    end
    cx = add lx ww
    if gt kk 0
      s = slice tp 0 kk
      w2 = call tbuf F_MONO2 cx yy s 0xffffff
      cx = add cx w2
    end
    if eq ph 0
      cy = sub yy 18
      call rr cx cy 11 22 0 0xffc8102e
    end
  end
endfn

fn draw_tile i:i64 ph:i64
  call tile_geom i
  x = call gget 0
  y = call gget 1
  w = call gget 2
  h = call gget 3
  f = call sget S_FT
  foc = 0
  if eq f i
    foc = 1
  end
  if eq foc 1
    x0 = sub x 2
    y0 = sub y 2
    w0 = add w 4
    h0 = add h 4
    call rr x0 y0 w0 h0 14 0xffc8102e
  else
    call rr x y w h 12 0xff3d121b
  end
  x1 = add x 1
  y1 = add y 1
  w1 = sub w 2
  h1 = sub h 2
  call rr x1 y1 w1 h1 11 0xff260710
  call rr x1 y1 w1 34 11 0xff320a15
  y2 = add y 24
  call rr x1 y2 w1 11 0 0xff320a15
  ; title: a dot in the tile's colour, its name and number
  dx = add x 20
  dy = add y 18
  kind = call tile_kind i
  col = 0xe98a9b
  if eq kind 1
    col = 0xf6d48a
  end
  call disc_aa dx dy 5 col
  tx0 = add x 34
  ty = add y 24
  k = T_SHELLT
  if eq kind 1
    k = T_FILEST
  end
  tc = 0xd9b3bb
  if eq foc 1
    tc = 0xffffff
  end
  ww = call tx F_SMALL tx0 ty k tc
  if eq kind 1
    call draw_files i x y w h foc
  else
    call draw_shell i x y h foc ph
  end
endfn

; ---------------------------------------------------------------- top bar and the whole screen
fn icon_net x:i64 y:i64
  ; three signal bars, unlit: QEMU gives NeBoot no network device
  for k 0 3
    bh = mul k 5
    bh = add bh 5
    bx = mul k 6
    bx = add bx x
    by = sub y bh
    call rr bx by 4 bh 1 0xff6b4650
  end
endfn

fn icon_power x:i64 y:i64
  ; battery outline, full, with a plug bolt: running on mains
  call rr x y 30 15 4 0xffd9b3bb
  x1 = add x 2
  y1 = add y 2
  call rr x1 y1 26 11 3 0xff1a0408
  x2 = add x 4
  y2 = add y 4
  call rr x2 y2 22 7 2 0xff4cc38a
  x3 = add x 31
  y3 = add y 4
  call rr x3 y3 3 7 1 0xffd9b3bb
endfn

fn term_static
  fb = static FB
  m = mul SW SH
  for i 0 m
    st32 fb i TERM_BG
  end
  call rr 0 0 1920 44 0 0xff2b070d
  call rr 0 44 1920 1 0 0xff4a1621
  call img I_MARKW22 20 11 I_MARKW22_W I_MARKW22_H 256
  w = call tx F_ROWT 58 30 T_TERMT 0xffffff
  ; workspaces
  call rr 130 10 28 24 8 0xffc8102e
  call txc F_SMALL 144 28 T_WS1 0xffffff
  call rr 164 10 28 24 8 0xff3d121b
  call txc F_SMALL 178 28 T_WS2 0x9c7680
  call rr 198 10 28 24 8 0xff3d121b
  call txc F_SMALL 212 28 T_WS3 0x9c7680
  call txc F_SMALL 960 28 T_TERMR 0x9c7680
  call icon_net 1640 29
  w = call tx F_SMALL 1666 28 T_OFFLINE 0xb98d96
  call icon_power 1740 15
  w = call tx F_SMALL 1778 28 T_AC 0xb98d96
endfn

fn term_dyn ph:i64
  n = call sget S_NT
  for i 0 n
    call draw_tile i ph
  end
  f = call sget S_FT
  call sset S_TT f
endfn

fn term_clock !hw
  hm = call rtc_hm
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
  w = call tbuf_w F_ROWT s
  x = sub 1900 w
  w = call tbuf F_ROWT x 30 s 0xffffff
endfn

; ---------------------------------------------------------------- keys
fn term_handle key:i64 !hw
  if eq key 27
    call sset S_SCR SC_MENU
    ret
  end
  if eq key 205
    call tile_new 0
    ret
  end
  if eq key 206
    call tile_new 1
    ret
  end
  if eq key 207
    call tile_close
    ret
  end
  f = call sget S_FT
  if eq key 9
    n = call sget S_NT
    f = add f 1
    if ge f n
      f = 0
    end
    call sset S_FT f
    call sset S_TT f
    call tclear_in
    ret
  end
  call sset S_TT f
  kind = call tile_kind f
  if eq kind 1
    sd = add S_FDIR f
    ss = add S_FSEL f
    dir = call sget sd
    sel = call sget ss
    n = call fs_count dir
    if eq key 200
      if gt sel 0
        sel = sub sel 1
      end
    end
    if eq key 201
      last = sub n 1
      if lt sel last
        sel = add sel 1
      end
    end
    if eq key 10
      t = call fs_target dir sel
      if ne t 0
        call sset sd t
        sel = 0
      end
    end
    if eq key 8
      if ne dir 0
        sel = sub dir 1
        call sset sd 0
      end
    end
    call sset ss sel
    ret
  end
  if eq key 10
    call term_exec
  else
    call term_key key
  end
endfn
