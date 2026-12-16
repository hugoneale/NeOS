; ---------------------------------------------------------------- NeBoot main: NeSecure unlock, then the boot menu
const MAGIC 0x313056434553454e
const VOLSIG 0x4c4f562d534f454e

fn clear_pw
  p = static PW
  q = static PW2
  for i 0 64
    st8 p i 0
    st8 q i 0
  end
  n = static PWN
  st64 n 0 0
endfn

fn pw_len -> i64
  n = static PWN
  r = ld64 n 0
  ret r
endfn

; feed one key into the password buffer. returns 1 on enter
fn pw_key key:i64 -> i64
  n = static PWN
  l = ld64 n 0
  p = static PW
  if eq key 10
    ret 1
  end
  if eq key 8
    if gt l 0
      l = sub l 1
      st8 p l 0
      st64 n 0 l
    end
    ret 0
  end
  if ge key 32
    if lt key 127
      if lt l 32
        st8 p l key
        l = add l 1
        st64 n 0 l
      end
    end
  end
  ret 0
endfn

fn gen_random out:buf off:i64 !hw
  m = static SHM
  p = static PW
  pw0 = ld64 p 0
  for i 0 6
    e = call entropy_word
    e = xor e pw0
    e = mul e 0x9e3779b97f4a7c15
    st64 m i e
  end
  call sha_msg 48
  d = static DIG
  for i 0 16
    b = ld8 d i
    j = add off i
    st8 out j b
  end
endfn

fn do_unlock !hw
  h = static HDR
  r = ld64 h 1
  call kdf r
  vv = static VFY
  hv = slice h 48 32
  ok = call bufeq vv hv 32
  if eq ok 1
    mk = static MASTER
    kk = static KEK
    for i 0 32
      j = add i 80
      a = ld8 h j
      b = ld8 kk i
      c = xor a b
      st8 mk i c
    end
    call clear_pw
    dn = ld64 h 3
    call sset S_DONE dn
    call sset S_ERR 0
    if lt dn NSEC
      call sset S_SCR SC_ENC
    else
      call menu_enter
    end
  else
    call clear_pw
    ex = add T_WRONG 1
    call sset S_ERR ex
    call sset S_SHAKE 12
    call sset S_SCR SC_LOCK
  end
endfn

fn do_setup !hw
  h = static HDR
  for i 0 64
    st64 h i 0
  end
  st64 h 0 MAGIC
  st64 h 1 KDF_ROUNDS
  st64 h 2 NSEC
  st64 h 3 0
  call gen_random h 32
  call kdf KDF_ROUNDS
  vv = static VFY
  for i 0 32
    b = ld8 vv i
    j = add i 48
    st8 h j b
  end
  ; master key: fresh randomness, 32 bytes
  mk = static MASTER
  call gen_random mk 0
  call gen_random mk 16
  kk = static KEK
  for i 0 32
    a = ld8 mk i
    b = ld8 kk i
    c = xor a b
    j = add i 80
    st8 h j c
  end
  ok = call ata_write 0 h
  call clear_pw
  call sset S_DONE 0
  call sset S_ERR 0
  call sset S_SCR SC_ENC
endfn

; encrypt up to 64 sectors per frame, then record progress in the header
fn enc_step !hw
  done = call sget S_DONE
  s = static SEC
  h = static HDR
  for i 0 64
    if ge done NSEC
      break
    end
    sec = add done 1
    lba = add VOL_LBA done
    ok = call ata_read lba s
    call crypt_sector sec
    ok = call ata_write lba s
    done = add done 1
  end
  st64 h 3 done
  ok = call ata_write 0 h
  call sset S_DONE done
endfn

fn sig_ok sec:i64 !hw -> i64
  s = static SEC
  lba = add VOL_LBA sec
  lba = sub lba 1
  ok = call ata_read lba s
  if eq ok 0
    ret 0
  end
  call crypt_sector sec
  x = ld64 s 0
  if eq x VOLSIG
    ret 1
  end
  ret 0
endfn

; Quack: the NeSecure header
fn bed_check_header !hw
  s = static SEC
  ok = call ata_read 0 s
  x = ld64 s 0
  c1 = 0
  if eq x MAGIC
    a = ld64 s 2
    b = ld64 s 3
    if eq a NSEC
      if eq b NSEC
        c1 = 1
      end
    end
  end
  call sset S_C1 c1
endfn

; Gremlin: decrypt 64 sample sectors spread over the volume
fn bed_check_volume !hw
  good = 0
  for i 0 64
    sec = mul i 64
    sec = add sec 1
    k = call sig_ok sec
    good = add good k
  end
  c3 = 0
  if eq good 64
    c3 = 1
  end
  call sset S_C3 c3
endfn

; Bedrock's own partition: read it and check it against the hash compiled into NeoBoot
fn bed_partition_ok !hw -> i64
  b = static BRIMG
  ok = call ata_read_n BR_LBA BR_SECTORS b
  if eq ok 0
    ret 0
  end
  call sha_buf b BR_BYTES
  r = call dig_eq BR_H0 BR_H1 BR_H2 BR_H3
  ret r
endfn

; ---------------------------------------------------------------- terminal
; make room for one more output line: returns its byte offset
; make room for one more 96-byte line (30 lines): returns its byte offset
fn tslot -> i64
  tl = static TL
  c = call sget S_TL
  if lt c 30
    c1 = add c 1
    call sset S_TL c1
    o = mul c 96
    ret o
  end
  for i 0 29
    a = mul i 96
    b = add a 96
    for j 0 96
      q = add b j
      x = ld8 tl q
      pp = add a j
      st8 tl pp x
    end
  end
  for j 0 96
    pp = add 2784 j
    st8 tl pp 0
  end
  ret 2784
endfn

fn tprint k:i64
  o = call tslot
  n = call text k
  tl = static TL
  tx = static TXT
  for j 0 n
    c = ld8 tx j
    p = add o j
    st8 tl p c
  end
endfn

fn tprint_cmd
  o = call tslot
  tl = static TL
  tx = static TXT
  n = call text T_PROMPT
  for j 0 n
    c = ld8 tx j
    p = add o j
    st8 tl p c
  end
  ti = static TIN
  for j 0 60
    c = ld8 ti j
    if eq c 0
      break
    end
    p = add o j
    p = add p n
    st8 tl p c
  end
endfn

fn tclear_in
  ti = static TIN
  for i 0 64
    st8 ti i 0
  end
endfn

fn tclear_all
  tl = static TL
  for i 0 2880
    st8 tl i 0
  end
  call sset S_TL 0
endfn

fn term_enter
  call sset S_TL 0
  call tclear_in
  call tclear_all
  call tprint T_T1
  call tprint T_T2
endfn

fn term_exec !hw
  ti = static TIN
  w0 = ld64 ti 0
  w1 = ld64 ti 1
  call tprint_cmd
  call tclear_in
  if eq w0 0
    ret
  end
  if ne w1 0
    call tprint T_UNKNOWN
    ret
  end
  hit = 0
  if eq w0 0x706c6568
    call tprint T_HELP
    hit = 1
  end
  if eq w0 0x726576
    call tprint T_VER
    hit = 1
  end
  if eq w0 0x6576697264
    call tprint T_DRIVE1
    call tprint T_DRIVE2
    call tprint T_DRIVE3
    hit = 1
  end
  if eq w0 0x7261656c63
    call tclear_all
    hit = 1
  end
  if eq w0 0x756e656d
    call sset S_SCR SC_MENU
    hit = 1
  end
  if eq w0 0x6b636f6c
    ; lock: wipe the key from memory and go back to NeSecure
    mk = static MASTER
    for i 0 32
      st8 mk i 0
    end
    call sset S_ERR 0
    call sset S_SCR SC_LOCK
    hit = 1
  end
  if eq w0 0x746f6f626572
    call sset S_SCR SC_OFF
    call sset S_ACT 2
    call sset S_TMR 0
    hit = 1
  end
  if eq w0 0x66666f7265776f70
    call sset S_SCR SC_OFF
    call sset S_ACT 1
    call sset S_TMR 0
    hit = 1
  end
  if eq hit 0
    call tprint T_UNKNOWN
  end
endfn

fn term_key key:i64
  ti = static TIN
  n = 0
  for i 0 40
    c = ld8 ti i
    if eq c 0
      break
    end
    n = add n 1
  end
  if eq key 8
    if gt n 0
      n = sub n 1
      st8 ti n 0
    end
    ret
  end
  if ge key 32
    if lt key 127
      if lt n 38
        st8 ti n key
      end
    end
  end
endfn

; ---------------------------------------------------------------- scene cache
; The heavy glass is drawn once per screen into SCN. Per frame only the small dynamic rectangle is restored from SCN,
; redrawn and presented, so typing stays responsive even though the blur is done in software.
const R_X 20
const R_Y 21
const R_W 22
const R_H 23
const S_LS 24
const S_LSEL 25
const S_LTK 26
const S_FORCE 27
const S_LP 28

fn rect x:i64 y:i64 w:i64 h:i64
  call sset R_X x
  call sset R_Y y
  call sset R_W w
  call sset R_H h
endfn

const S_PI 29
const S_FULL 30
const S_BROK 31
const S_RS 32

; draw the static layer of a screen into FB, then cache it in SCN
fn build_static scr:i64 !hw
  fb = static FB
  base = static BASE
  call copy_frame fb base
  if eq scr SC_LOCK
    call pw_static 0
  end
  if eq scr SC_SET1
    call pw_static 1
  end
  if eq scr SC_SET2
    call pw_static 2
  end
  if eq scr SC_WORK
    act = call sget S_ACT
    call work_static act
  end
  if eq scr SC_ENC
    call enc_static
  end
  if eq scr SC_MENU
    sel = call sget S_SEL
    cd = call sget S_CD
    call menu_static sel cd
  end
  if eq scr SC_TERM
    call term_static
  end
  if eq scr SC_BED
    call bed_static
  end
  if eq scr SC_OFF
    act = call sget S_ACT
    if eq act 2
      call msg_static T_REBOOT T_BYE
    else
      call msg_static T_POWEROFF T_BYE
    end
  end
  if eq scr SC_NODISK
    call msg_static T_NODISK T_NODISK2
  end
  scn = static SCN
  call copy_frame scn fb
endfn

; draw the dynamic layer on top of the restored rectangle; sets R_* to what must be presented
fn draw_dyn scr:i64 ph:i64 !hw
  call rect 0 0 0 0
  if lt scr SC_ENC
    n = call pw_len
    call rect 690 494 540 110
    call restore 690 494 540 110
    call pw_dyn n ph
  end
  if eq scr SC_ENC
    d = call sget S_DONE
    p = mul d 100
    p = div p NSEC
    call rect 730 500 460 80
    call restore 730 500 460 80
    call enc_dyn p
  end
  if eq scr SC_MENU
    cd = call sget S_CD
    sel = call sget S_SEL
    call rect 556 370 808 486
    call restore 556 370 808 486
    call menu_rows sel cd
  end
  if eq scr SC_TERM
    call rect 20 80 1880 980
    call restore 20 80 1880 980
    call term_dyn ph
  end
  if eq scr SC_BED
    call rect 150 220 1740 760
    call restore 150 220 1740 760
    call bed_dyn
    call trace_dyn
  end
  if eq scr SC_NEOS
    call neos_frame
  end
endfn

; one frame of the start-up sequence (ticks of ~33 ms in S_TMR)
fn neos_frame !hw
  t = call sget S_TMR
  mx = call mark_x
  my = 320
  if lt t 120
    ; 1. the outline draws itself, pen-like, on top of the previous frame
    p0 = call sget S_PI
    p1 = mul t P_MARK_N
    p1 = div p1 116
    if gt p1 P_MARK_N
      p1 = P_MARK_N
    end
    call path_draw p0 p1 mx my
    call sset S_PI p1
    call rect 660 300 600 340
    ret
  end
  hw = shr I_GLASS_W 1
  gx = sub 960 hw
  hh = shr I_GLASS_H 1
  gy = sub 470 hh
  if lt t 200
    call rect 600 230 720 660
    call restore 600 230 720 660
  end
  if lt t 150
    ; 2. the cherry body pours in under the outline
    call path_draw 0 P_MARK_N mx my
    ga = sub t 120
    ga = mul ga 9
    if gt ga 256
      ga = 256
    end
    call img I_MARKBIG mx my I_MARKBIG_W I_MARKBIG_H ga
    ret
  end
  if lt t 200
    ; 3. and turns to liquid glass from the centre out
    call img I_MARKBIG mx my I_MARKBIG_W I_MARKBIG_H 256
    r = sub t 150
    r = mul r 9
    call img_reveal I_GLASS gx gy I_GLASS_W I_GLASS_H r
    ret
  end
  ; 4. glass mark (drawn once), then only the wordmark and progress change
  pi = call sget S_PI
  if ne pi -1
    call rect 600 230 720 660
    call restore 600 230 720 660
    call img I_GLASS gx gy I_GLASS_W I_GLASS_H 256
    call sset S_PI -1
  else
    call rect 600 720 720 160
    call restore 600 720 720 160
  end
  a = sub t 200
  a = mul a 12
  if gt a 256
    a = 256
  end
  c = call mix BGC INK a
  call txc F_WORD 960 772 T_WORD c
  c = call mix BGC MUTED a
  call txc F_BODY 960 812 T_STARTING c
  p = sub t 215
  if lt p 0
    p = 0
  end
  p = mul p 1
  if gt p 100
    p = 100
  end
  call pbar 860 842 200 4 p
endfn

fn pw_screen_key key:i64 scr:i64 !hw
  if eq scr SC_LOCK
    e = call pw_key key
    if eq e 1
      n = call pw_len
      if gt n 0
        call sset S_SCR SC_WORK
        call sset S_ACT 1
        call sset S_ERR 0
      end
    end
    ret
  end
  if eq scr SC_SET1
    e = call pw_key key
    if eq e 1
      n = call pw_len
      if lt n 8
        ex = add T_MIN 1
        call sset S_ERR ex
        call sset S_SHAKE 12
      else
        p = static PW
        q = static PW2
        for i 0 64
          c = ld8 p i
          st8 q i c
        end
        call sset S_ERR 0
        n0 = static PWN
        st64 n0 1 n
        st64 n0 0 0
        for i 0 64
          st8 p i 0
        end
        call sset S_SCR SC_SET2
      end
    end
    ret
  end
  if eq scr SC_SET2
    e = call pw_key key
    if eq e 1
      p = static PW
      q = static PW2
      n0 = static PWN
      n = ld64 n0 0
      m = ld64 n0 1
      same = 0
      if eq n m
        same = call bufeq p q 64
      end
      if eq same 1
        call sset S_SCR SC_WORK
        call sset S_ACT 2
        call sset S_ERR 0
      else
        call clear_pw
        ex = add T_MISMATCH 1
        call sset S_ERR ex
        call sset S_SHAKE 12
        call sset S_SCR SC_SET1
      end
    end
    ret
  end
endfn

fn handle_key key:i64 !hw
  scr = call sget S_SCR
  if ne key 10
    call sset S_ERR 0
  end
  if lt scr SC_ENC
    call pw_screen_key key scr
    ret
  end
  if eq scr SC_MENU
    cd = call sget S_CD
    if gt cd 0
      call sset S_CD -1
    end
    sel = call sget S_SEL
    if eq key 200
      if gt sel 0
        sel = sub sel 1
      end
    end
    if eq key 201
      if lt sel 3
        sel = add sel 1
      end
    end
    if eq key 204
      sel = 1
      key = 10
    end
    call sset S_SEL sel
    if eq key 10
      call menu_go sel
    end
    ret
  end
  if eq scr SC_TERM
    if eq key 27
      call sset S_SCR SC_MENU
      ret
    end
    if eq key 10
      call term_exec
    else
      call term_key key
    end
    ret
  end
  if eq scr SC_BED
    if eq key 27
      call bed_leave
      call sset S_SCR SC_MENU
      ret
    end
    st0 = call sget S_BST
    if lt st0 8
      ret
    end
    bs = call sget S_BSEL
    if eq key 202
      bs = 0
    end
    if eq key 203
      bs = 1
    end
    if eq key 9
      bs = xor bs 1
    end
    call sset S_BSEL bs
    if eq key 10
      if eq bs 0
        call bed_leave
        call neos_enter
      else
        call bed_enter
      end
    end
    ret
  end
  if eq scr SC_NEOS
    if eq key 27
      call sset S_SEL 0
      call sset S_CD -1
      call sset S_SCR SC_MENU
    end
    ret
  end
endfn

fn menu_go sel:i64 !hw
  call sset S_TMR 0
  if eq sel 0
    call neos_enter
  end
  if eq sel 1
    call bed_enter
  end
  if eq sel 2
    call term_enter
    call sset S_SCR SC_TERM
  end
  if eq sel 3
    call sset S_ACT 1
    call sset S_SCR SC_OFF
  end
endfn

fn neos_enter
  call sset S_TMR 0
  call sset S_PI 0
  call sset S_SCR SC_NEOS
endfn

fn bed_enter !hw
  call tclear_all
  call sset S_TMR 0
  call sset S_BST 0
  call sset S_BSEL 0
  call sset S_C1 0
  call sset S_C3 0
  ok = call bed_partition_ok
  call sset S_BROK ok
  call ata_ro 1
  if eq ok 1
    call tprint T_TR1
  end
  call tprint T_TR2
  call sset S_SCR SC_BED
  call sset S_LS 255
  call sset S_FULL 1
endfn

fn bed_leave
  call ata_ro 0
endfn

; Bedrock's responders, one stage at a time (stage 2i+1 = responder i working, 2i+2 = done)
fn bed_tick !hw
  t = call sget S_TMR
  st0 = call sget S_BST
  nx = st0
  if eq st0 0
    if gt t 40
      nx = 1
    end
  end
  if eq st0 1
    if gt t 150
      call bed_check_header
      call tprint T_TR3
      call tprint T_TR4
      nx = 3
    end
  end
  if eq st0 3
    if gt t 260
      call bed_check_volume
      ok = call sget S_C3
      if eq ok 1
        call tprint T_TR5
      else
        call tprint T_TR9
      end
      nx = 5
    end
  end
  if eq st0 5
    if gt t 380
      ; the repair agent tries to touch the drive: the read-only partition refuses
      h = static HDR
      w = call ata_write 0 h
      if eq w 0
        call tprint T_TR8
      end
      call tprint T_TR6
      nx = 7
    end
  end
  if eq st0 7
    if gt t 480
      call tprint T_TR7
      nx = 8
    end
  end
  if ne nx st0
    call sset S_BST nx
    call sset S_FORCE 1
  end
endfn

; 1 when a new ~33 ms tick has begun
fn pulse !hw -> i64
  t = rdtsc
  t = shr t 25
  l = call sget S_LP
  if eq t l
    ret 0
  end
  call sset S_LP t
  ret 1
endfn

fn tick_tmr pl:i64
  if eq pl 1
    tm = call sget S_TMR
    tm = add tm 1
    call sset S_TMR tm
  end
endfn

fn work_step !hw
  pl = call pulse
  scr = call sget S_SCR
  if eq scr SC_WORK
    w = call sget S_BUSY
    if eq w 0
      call sset S_BUSY 1
      ret
    end
    call sset S_BUSY 0
    act = call sget S_ACT
    if eq act 1
      call do_unlock
    else
      call do_setup
    end
    ret
  end
  if eq scr SC_ENC
    d = call sget S_DONE
    if lt d NSEC
      call enc_step
    else
      call tick_tmr pl
      tm = call sget S_TMR
      if gt tm 24
        call menu_enter
      end
    end
    ret
  end
  if eq scr SC_MENU
    cd = call sget S_CD
    if gt cd 0
      ; count real seconds off the CMOS clock, so the 5 s auto-boot is 5 s however fast the machine draws
      rs = call rtc_sec
      lrs = call sget S_RS
      if ne rs lrs
        call sset S_RS rs
        cd = sub cd 1
        call sset S_CD cd
        call sset S_FORCE 1
        if eq cd 0
          call neos_enter
        end
      end
    end
    ret
  end
  if eq scr SC_NEOS
    if eq pl 1
      call tick_tmr pl
      call sset S_FORCE 1
    end
    ret
  end
  if eq scr SC_BED
    if eq pl 1
      call tick_tmr pl
      call bed_tick
    end
    ret
  end
  if eq scr SC_OFF
    call tick_tmr pl
    tm = call sget S_TMR
    if gt tm 40
      act = call sget S_ACT
      if eq act 2
        call reboot
      else
        call poweroff
      end
    end
    ret
  end
endfn

fn menu_enter !hw
  call sset S_SCR SC_MENU
  call sset S_TMR 0
  call sset S_SEL 0
  call sset S_CD 6
  rs = call rtc_sec
  call sset S_RS rs
endfn

; read the asset pack from the plain boot area and check it against the hash compiled in
fn load_assets !hw -> i64
  a = static ASSETS
  ok = call ata_read_n ASSET_LBA ASSET_SECTORS a
  if eq ok 0
    ret 0
  end
  call sha_buf a ASSET_BYTES
  r = call dig_eq ASSET_H0 ASSET_H1 ASSET_H2 ASSET_H3
  ret r
endfn

fn fail_screen !hw
  fb = static FB
  m = mul SW SH
  for i 0 m
    st32 fb i 0x5a0516
  end
  call fx_init SW SH
  call fx_font
  call fxset FX_INK 0xffffff
  call fxset FX_SCALE 4
  b = static TP
  st64 b 0 0x4146205445535341
  st64 b 1 0x2020202044454c49
  s = slice b 0 12
  call fx_text fb 80 80 s
  call present fb
  loop
    hlt
  end
endfn

fn main -> i64 !hw
  fb = static FB
  base = static BASE
  bar = call findlfb
  if ne bar 0xfd000000
    call putc 33
    hlt
  end
  call video_init
  call keymap_init
  p = call ata_present
  if eq p 0
    call fail_screen
  end
  ok = call load_assets
  if eq ok 0
    call putc 88
    call fail_screen
  end
  call draw_base
  call copy_frame base fb
  call sset S_SEL 0
  h = static HDR
  ok = call ata_read 0 h
  m = ld64 h 0
  if eq m MAGIC
    call sset S_SCR SC_LOCK
  else
    call sset S_SCR SC_SET1
  end
  call sset S_LS 255
  loop
    for i 0 64
      k = call kbd_poll
      if ne k 0
        call handle_key k
        call putc 107
        call sset S_FORCE 1
      end
    end
    call work_step
    scr = call sget S_SCR
    sel = call sget S_SEL
    ls = call sget S_LS
    lsel = call sget S_LSEL
    full = call sget S_FULL
    if ne scr ls
      full = 1
    end
    if ne sel lsel
      call sset S_LSEL sel
      call sset S_FORCE 1
    end
    f = call sget S_FORCE
    sh = call sget S_SHAKE
    if gt sh 0
      f = 1
    end
    tk = rdtsc
    tk = shr tk 28
    ltk = call sget S_LTK
    if ne tk ltk
      call sset S_LTK tk
      ; only the caret screens blink; Bedrock pulses one icon; the clock follows
      if lt scr SC_ENC
        f = 1
      end
      if eq scr SC_TERM
        f = 1
      end
      if eq scr SC_BED
        if eq f 0
          if eq full 0
            py = call bed_pulse
            if ge py 0
              call present_rect 1160 py 52 52
            end
            hm = call rtc_hm
            call restore 1760 1036 150 40
            call clock_dyn hm
            call present_rect 1760 1036 150 40
          end
        end
      end
    end
    if eq scr SC_ENC
      f = 1
    end
    if eq full 1
      call build_static scr
      if ne scr ls
        mk = add scr 65
        call putc mk
      end
      call sset S_LS scr
      call sset S_LSEL sel
      call sset S_FULL 0
      f = 1
    end
    if eq f 1
      ph = and tk 1
      call draw_dyn scr ph
      if eq scr SC_BED
        hm = call rtc_hm
        call restore 1760 1036 150 40
        call clock_dyn hm
      end
      rw = call sget R_W
      if eq full 1
        call present fb
      else
        if gt rw 0
          rx = call sget R_X
          ry = call sget R_Y
          rh = call sget R_H
          call present_rect rx ry rw rh
        end
        if eq scr SC_BED
          call present_rect 1760 1036 150 40
        end
      end
      call sset S_FORCE 0
      call putc 46
    end
    sh = call sget S_SHAKE
    if gt sh 0
      sh = sub sh 1
      call sset S_SHAKE sh
    end
  end
  ret 0
endfn
