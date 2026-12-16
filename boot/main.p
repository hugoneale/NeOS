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
      call sset S_SCR SC_MENU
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
    ok = call ata_read sec s
    call crypt_sector sec
    ok = call ata_write sec s
    done = add done 1
  end
  st64 h 3 done
  ok = call ata_write 0 h
  call sset S_DONE done
endfn

fn sig_ok sec:i64 !hw -> i64
  s = static SEC
  ok = call ata_read sec s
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

fn do_bed_checks !hw
  s = static SEC
  ok = call ata_read 0 s
  x = ld64 s 0
  c1 = 0
  if eq x MAGIC
    c1 = 1
  end
  call sset S_C1 c1
  c2 = 0
  a = ld64 s 2
  b = ld64 s 3
  if eq a NSEC
    if eq b NSEC
      c2 = 1
    end
  end
  call sset S_C2 c2
  c3 = call sig_ok 1
  call sset S_C3 c3
  c4 = call sig_ok NSEC
  call sset S_C4 c4
endfn

; ---------------------------------------------------------------- terminal
; make room for one more output line: returns its byte offset
fn tslot -> i64
  tl = static TL
  c = call sget S_TL
  if lt c 15
    c1 = add c 1
    call sset S_TL c1
    o = mul c 64
    ret o
  end
  for i 0 14
    a = mul i 64
    b = add a 64
    for j 0 64
      q = add b j
      x = ld8 tl q
      pp = add a j
      st8 tl pp x
    end
  end
  for j 0 64
    pp = add 896 j
    st8 tl pp 0
  end
  ret 896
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
  for j 0 6
    c = ld8 tx j
    p = add o j
    st8 tl p c
  end
  ti = static TIN
  for j 0 40
    c = ld8 ti j
    if eq c 0
      break
    end
    p = add o j
    p = add p 6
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
  for i 0 1024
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

; draw the static layer of a screen into FB
fn build_static scr:i64 !hw
  fb = static FB
  base = static BASE
  call copy_frame fb base
  if ne scr SC_TERM
    call orb 800 650 90
  end
  n = call pw_len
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
    call scr_work T_STRETCH
  end
  if eq scr SC_ENC
    call enc_static
  end
  if eq scr SC_MENU
    sel = call sget S_SEL
    call scr_menu sel
  end
  if eq scr SC_TERM
    call term_static
  end
  if eq scr SC_BED
    call scr_bed
    c = call sget S_C1
    call bed_row 0 T_C1 c
    c = call sget S_C2
    call bed_row 1 T_C3 c
    c = call sget S_C3
    call bed_row 2 T_C2 c
    c = call sget S_C4
    call bed_row 3 T_C4 c
    all = call sget S_C1
    x = call sget S_C2
    all = and all x
    x = call sget S_C3
    all = and all x
    x = call sget S_C4
    all = and all x
    if eq all 1
      call sayc 512 580 T_NOTHING 2 0xffffff
    else
      call sayc 512 580 T_NEEDREP 2 0xffffff
    end
  end
  if eq scr SC_NEOS
    call neos_static
  end
  if eq scr SC_OFF
    act = call sget S_ACT
    if eq act 2
      call scr_msg T_REBOOT T_BYE
    else
      call scr_msg T_POWEROFF T_BYE
    end
  end
  if eq scr SC_NODISK
    call scr_msg T_NODISK T_NODISK2
  end
  scn = static SCN
  call copy_frame scn fb
endfn

; draw the dynamic layer of the screen on top of the restored rectangle; sets R_* to what must be presented
fn draw_dyn scr:i64 ph:i64 !hw
  call rect 0 0 0 0
  if eq scr SC_LOCK
    n = call pw_len
    call rect 200 386 624 120
    call restore 200 386 624 120
    call pw_dyn n ph
  end
  if eq scr SC_SET1
    n = call pw_len
    call rect 200 386 624 120
    call restore 200 386 624 120
    call pw_dyn n ph
  end
  if eq scr SC_SET2
    n = call pw_len
    call rect 200 386 624 120
    call restore 200 386 624 120
    call pw_dyn n ph
  end
  if eq scr SC_ENC
    d = call sget S_DONE
    p = mul d 100
    p = div p NSEC
    call rect 262 392 500 70
    call restore 262 392 500 70
    call enc_dyn p
  end
  if eq scr SC_TERM
    call rect 116 158 792 444
    call restore 116 158 792 444
    call term_dyn ph
  end
  if eq scr SC_NEOS
    tm = call sget S_TMR
    p = mul tm 1
    if gt p 100
      p = 100
    end
    call rect 302 430 420 30
    call restore 302 430 420 30
    call neos_dyn p
  end
endfn

fn handle_key key:i64 !hw
  scr = call sget S_SCR
  if ne key 10
    call sset S_ERR 0
  end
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
  if eq scr SC_MENU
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
    call sset S_SEL sel
    if eq key 10
      call sset S_TMR 0
      if eq sel 0
        call sset S_SCR SC_NEOS
      end
      if eq sel 1
        call do_bed_checks
        call sset S_SCR SC_BED
      end
      if eq sel 2
        call term_enter
        call sset S_SCR SC_TERM
      end
      if eq sel 3
        call sset S_ACT 1
        call sset S_SCR SC_OFF
      end
    end
    ret
  end
  if eq scr SC_TERM
    if eq key 10
      call term_exec
    else
      call term_key key
    end
    ret
  end
  if eq scr SC_BED
    if eq key 27
      call sset S_SCR SC_MENU
    end
    ret
  end
  if eq scr SC_NEOS
    if eq key 27
      call sset S_SCR SC_MENU
    end
    ret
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

fn work_step !hw
  pl = call pulse
  scr = call sget S_SCR
  if eq scr SC_WORK
    ; the frame showing "deriving key" has been presented once before the heavy work starts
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
      if eq pl 1
        tm = call sget S_TMR
        tm = add tm 1
        call sset S_TMR tm
      end
      tm = call sget S_TMR
      if gt tm 40
        call sset S_SCR SC_MENU
        call sset S_TMR 0
      end
    end
    ret
  end
  if eq scr SC_NEOS
    if eq pl 1
      tm = call sget S_TMR
      tm = add tm 1
      call sset S_TMR tm
    end
    ret
  end
  if eq scr SC_OFF
    if eq pl 1
      tm = call sget S_TMR
      tm = add tm 1
      call sset S_TMR tm
    end
    tm = call sget S_TMR
    if gt tm 36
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
  call draw_base base
  call sset S_SEL 0
  p = call ata_present
  if eq p 0
    call sset S_SCR SC_NODISK
  else
    h = static HDR
    ok = call ata_read 0 h
    m = ld64 h 0
    if eq m MAGIC
      call sset S_SCR SC_LOCK
    else
      call sset S_SCR SC_SET1
    end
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
    full = 0
    if ne scr ls
      full = 1
    end
    if ne sel lsel
      full = 1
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
      f = 1
      call sset S_LTK tk
    end
    if eq scr SC_ENC
      f = 1
    end
    if eq scr SC_NEOS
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
      f = 1
    end
    if eq f 1
      ph = shr tk 0
      ph = and ph 1
      call draw_dyn scr ph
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
      end
      call sset S_FORCE 0
    end
    sh = call sget S_SHAKE
    if gt sh 0
      sh = sub sh 1
      call sset S_SHAKE sh
    end
  end
  ret 0
endfn
