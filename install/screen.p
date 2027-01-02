; screen.p: the installer's picture on the firmware's screen, and its mouse. install/pic.p draws; here the drawing goes out, presses
; come in as if they had been typed, and the work reports how far it is. When there is no picture (no 32-bit mode, a screen narrower
; than the card, an asset pack that does not unpack) everything here does nothing and install/console.p shows its characters.
; PIC words: 0 a key put back, 1 the control under the mouse, 2 the button was down, 3 the control it went down on, 4 done in this step,
; 5 all of this step, 6 when the last picture was drawn (ms), 7 a key put back + 1
static PIC 64

fn pix_get k:i64 -> i64
  s = static PIC
  r = ld64 s k
  ret r
endfn
fn pix_put k:i64 v:i64
  s = static PIC
  st64 s k v
endfn

; the asset pack is module 4: unpack it where the drawing looks for it
fn pix_assets -> i64 !hw
  a = static ASSETS
  n = call mod_count
  if ule n M_ASSETS
    ret 0
  end
  st = call mod_start M_ASSETS
  en = call mod_end M_ASSETS
  n = sub en st
  full = mul ASSET_SECTORS 512
  if ult n full
    ret 0
  end
  s = sub ASSET_ROOM full
  w = phys st full
  b = slice a s full
  k = shr full 3
  for i 0 k
    v = ld64 w i
    st64 b i v
  end
  r = call unpack_assets a s
  ret r
endfn

; the picture is as large as the screen, or a whole part of it: 3840 x 2160 is drawn 2 x 2
fn pix_init va:i64 -> i64 !hw
  f = static FWB
  w = ld64 f 2
  h = ld64 f 3
  k = 1
  fw = w
  fh = h
  loop
    fw = udiv w k
    fh = udiv h k
    ok = 1
    if ugt fw SW
      ok = 0
    end
    if ugt fh SH
      ok = 0
    end
    if ne ok 0
      break
    end
    k = add k 1
  end
  small = 0
  if ult fw 960
    small = 1
  end
  if ult fh 584
    small = 1
  end
  if ne small 0
    if eq k 1
      ret 0
    end
    ; just over the largest: that one in the middle, with bars
    fw = SW
    fh = SH
    if ult h fh
      fh = h
    end
    if ult w fw
      fw = w
    end
  end
  fw = and fw -8
  fh = and fh -2
  ok = call pix_assets
  if eq ok 0
    ret 0
  end
  call fw_start va f
  call video_mode fw fh
  ki = static KIN
  st64 ki 0 1
  call mouse_init
  x = shr fw 1
  y = shr fh 1
  m = static MST
  st64 m M_X x
  st64 m M_Y y
  call mo_init
  call sets_init
  call gset G_W fw
  call gset G_H fh
  call gset G_STAGE ST_SETUP
  call gset G_MX x
  call gset G_MY y
  call gfx_size fw fh
  call fx_init fw fh
  call fx_font
  ; the lava stands still here, so it is drawn once
  fb = static FB
  call gl_frame 0
  call wall_still fb
  bg = static BASE
  n = mul fw fh
  n = shr n 1
  for i 0 n
    v = ld64 fb i
    st64 bg i v
  end
  sd = static SCN
  for i 0 n
    st64 sd i -1
  end
  call ip_set IP_ON 1
  ret 1
endfn

fn pix_show !hw
  on = call ip_get IP_ON
  if eq on 0
    ret
  end
  call ip_set IP_DIRTY 0
  fb = static FB
  bg = static BASE
  w = call gget G_W
  h = call gget G_H
  n = mul w h
  n = shr n 1
  for i 0 n
    v = ld64 bg i
    st64 fb i v
  end
  ; the glass keeps what it saw last time: this is a new frame
  call gl_frame 0
  call ip_draw
  call ux_draw fb
  sd = static SCN
  ch = call present_diff fb sd
  t = call ms_now
  call pix_put 6 t
endfn

; the mouse, and the picture when something changed. Returns what a press stands for, or -1
fn pix_poll -> i64 !hw
  on = call ip_get IP_ON
  if eq on 0
    ret -1
  end
  u = call pix_get 7
  if ne u 0
    call pix_put 7 0
    u = sub u 1
    ret u
  end
  call kin_pointer
  m = static MST
  x = ld64 m M_X
  y = ld64 m M_Y
  bt = ld64 m M_BT
  bt = and bt 1
  call gset G_MX x
  call gset G_MY y
  dirty = call ip_get IP_DIRTY
  k = call ux_key x y
  o = call pix_get 1
  if ne k o
    call pix_put 1 k
    dirty = 1
  end
  was = call pix_get 2
  r = -1
  if ne bt was
    call pix_put 2 bt
    call gset G_BTN bt
    dirty = 1
    if ne bt 0
      call pix_put 3 k
      call gset G_PRESS k
    else
      p = call pix_get 3
      call pix_put 3 0
      call gset G_PRESS 0
      if eq p k
        c = call ip_press k
        if ne c 0
          r = c
        end
      end
    end
  end
  ; the pointer has rested on something for two seconds: say what it does (shell/tip.p)
  t = call ms_now
  due = call tip_due t
  dirty = or dirty due
  if ne dirty 0
    call pix_show
  end
  call cur_pick
  s = call ip_get IP_SCR
  if eq s 7
    call cur_set CU_WAIT
  end
  call cursor_draw dirty
  ret r
endfn

fn pix_unget c:i64
  v = add c 1
  call pix_put 7 v
endfn

fn pix_screen n:i64 !hw
  call ip_set IP_SCR n
  call ip_set IP_NOTE 0
  call ip_set IP_LEN 0
  dv = call is_get 0
  dv = add dv 1
  call ip_set IP_DEV dv
  call ip_set IP_DIRTY 1
  if ge n 7
    r = call pix_poll
  end
endfn

fn pix_note k:i64
  k = add k 1
  call ip_set IP_NOTE k
  call ip_set IP_DIRTY 1
endfn

; what is typed now; of a password only how long it is
fn pix_line b:buf n:i64 hid:i64
  call ip_set IP_LEN n
  call ip_set IP_HID hid
  call ip_set IP_DIRTY 1
  if ne hid 0
    ret
  end
  d = static IPB
  for i 0 n
    if ult i 63
      c = ld8 b i
      st8 d i c
    end
  end
endfn

; the arrows (1 up, 2 down) become a press on the next row that can be chosen; anything that means nothing becomes 0
fn pix_choose c:i64 -> i64
  n = call ip_rows
  if ge c 256
    if ge c 300
      ret 0
    end
    ret c
  end
  if eq c 0
    ret 0
  end
  if gt c 2
    ret c
  end
  d = -1
  if eq c 2
    d = 1
  end
  r = call ip_row
  scr = call ip_get IP_SCR
  loop
    r = add r d
    if lt r 1
      ret 0
    end
    if gt r n
      ret 0
    end
    ok = 1
    if eq scr 1
      i = sub r 1
      ok = call ip_fits i
    end
    if ne ok 0
      r = add r 255
      ret r
    end
  end
  ret 0
endfn

fn pix_disks !hw
  n = call blk_count
  call ip_set IP_NDEV n
  for i 0 n
    k = call blk_kind i
    k = shl k 48
    s = call blk_sectors i
    k = or k s
    call ip_disk i k
  end
endfn

; the choices of where NeOS goes on a disk that holds something (install/gpt.p), and why a free space is not among them
fn pix_opts !hw
  n = call gp_get GP_NOPT
  call ip_set IP_NOPT n
  for i 0 n
    o = call gp_opt i
    k = shr o 48
    v = 0
    if eq k 1
      o = and o 1
      v = call gp_free_n o
    end
    k = shl k 48
    v = or v k
    call ip_opt i v
  end
  w = 0
  c = call gp_get GP_CODE
  if eq c 2
    w = add T_IP_OLDTAB 1
  end
  if eq c 3
    w = add T_IP_BADTAB 1
  end
  if eq c 1
    f = call gp_get GP_NFREE
    if eq f 0
      w = add T_IP_NOFREE 1
    end
    sb = call gp_get GP_SLOTB
    if lt sb 0
      w = add T_IP_BADTAB 1
    end
  end
  call ip_set IP_WHY w
endfn

; ---------------------------------------------------------------- the work
; where step n starts, of 1000
fn pix_from n:i64 -> i64
  r = 1000
  if le n 1
    r = 0
  end
  if eq n 2
    r = 30
  end
  if eq n 3
    r = 50
  end
  if eq n 4
    r = 60
  end
  if eq n 5
    r = 240
  end
  if eq n 6
    r = 450
  end
  if eq n 7
    r = 650
  end
  if eq n 8
    r = 970
  end
  ret r
endfn

fn pix_step n:i64 !hw
  on = call ip_get IP_ON
  if eq on 0
    ret
  end
  call ip_set IP_STEP n
  p = call pix_from n
  call ip_set IP_PCT p
  call ip_set IP_DIRTY 1
  call pix_put 4 0
  t = 1
  if eq n 2
    t = call mod_secs M_CORE
  end
  sys = call mod_secs M_SIG
  k = call mod_secs M_KERN
  sys = add sys k
  k = call mod_secs M_EFI
  sys = add sys k
  app = call mod_secs M_ASSETS
  k = call mod_secs M_BED
  app = add app k
  if eq n 4
    t = sys
  end
  if eq n 5
    t = app
  end
  if eq n 6
    t = 512
  end
  if eq n 7
    t = add sys app
    k = call mod_secs M_CORE
    t = add t k
  end
  call pix_put 5 t
  r = call pix_poll
endfn

; c more of this step's pieces are done. The picture follows four times a second, the mouse always
fn pix_did c:i64 !hw
  on = call ip_get IP_ON
  if eq on 0
    ret
  end
  d = call pix_get 4
  d = add d c
  call pix_put 4 d
  t = call pix_get 5
  if ugt d t
    d = t
  end
  n = call ip_get IP_STEP
  a = call pix_from n
  n = add n 1
  b = call pix_from n
  b = sub b a
  b = mul b d
  b = udiv b t
  a = add a b
  call ip_set IP_PCT a
  t = call ms_now
  o = call pix_get 6
  t = sub t o
  if gt t 250
    call ip_set IP_DIRTY 1
  end
  r = call pix_poll
endfn
