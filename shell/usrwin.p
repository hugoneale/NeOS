; shell/usrwin.p: between the desktop and the programs outside the kernel (kernel/usrv.p). NeOS image only; runs on the shell's thread.
;   start     a window that waits for its program (apps/prog.p): the file comes from /apps on the drive, never from this image
;   events    size, keys, clicks and the wish to close go to the program; its drawing list comes back
;   files     what a program asked to open, read or write is done here, because this thread owns the file system
;   end       a program that ended takes its window with it; one that died of a fault leaves a message and a report in /home/neo/Reports
static UWP 128
static UWB 4096
static UWC 4096
; per pid: when it was asked to end, in ticks
static UWD 256
static UWR 2048
static UWN 64
; UWS: 0 position in the report text, 1 what programs draw from has changed in this round, 2 what it was (a sum), 3 a key or a click
; went to a program in this round
static UWS 32

fn usrv_textw font:i64 s:buf n:i64 -> i64
  f = call ua_font font
  t = slice s 0 n
  r = call tbuf_w f t
  ret r
endfn

; ---------------------------------------------------------------- the files in /apps
; "/apps/" and the name of program i into UWP; returns the length
fn uw_path i:i64 -> i64
  p = static UWP
  st64 p 0 0x2f737070612f
  t = slice p 6 64
  n = call prog_name i t
  r = add n 6
  ret r
endfn

; is the file of program i what this image brings (its bytes are in UIMG, n of them)
fn uw_same i:i64 n:i64 -> i64 !hw
  p = static UWP
  pn = call uw_path i
  fd = call vfs_open p pn O_READ
  if lt fd 0
    ret 0
  end
  b = static UWB
  im = static UIMG
  same = 1
  sz = call vfs_size fd
  if ne sz n
    same = 0
  end
  off = 0
  while ult off n
    if eq same 0
      break
    end
    g = call vfs_read fd b 4096
    if le g 0
      same = 0
      break
    end
    for k 0 g
      x = ld8 b k
      j = add off k
      y = ld8 im j
      if ne x y
        same = 0
      end
    end
    off = add off g
  end
  cc = call vfs_close fd
  ret same
endfn

; the program files this image brings lie packed behind its code, below the statics (prog/gen.py, tools/addprogs.py): the
; boot loader loads them with the file. Unpacked here once, at start-up, into UPK (shell/unlz.p, which takes the pack a byte at a
; time from where it lies). 1 when the pack is the one this image was built with and came out whole
; where the pack's bytes lie: 0 the address of the first, 1 how many there are
static UPW 16
const SLOT_BYTES 12288000       ; the size of a system slot (install/inst.p SLOT_CL clusters of 4 KiB; tools/addprogs.py keeps to it too)
fn uw_pack_byte i:i64 -> i64 !hw
  w = static UPW
  a = ld64 w 0
  n = ld64 w 1
  if uge i n
    ret 0
  end
  z = phys a n
  c = ld8 z i
  ret c
endfn
fn uw_unpack -> i64 !hw
  ; the room: from the image's start to its statics (kernel/vm.p kimg_data), and never more than a system slot holds
  top = call kimg_data
  top = sub top 0x100000
  if ugt top SLOT_BYTES
    top = SLOT_BYTES
  end
  km = phys 0x100000 top
  ; the pack starts at the first page after the code (tools/addprogs.py). What comes behind it differs: nothing on an installed drive,
  ; the drive's image on the live disc (tools/mkiso_image.py). So the pages are looked through, from the last below the statics down
  s = sub top 4096
  found = 0
  while ugt s 0
    t = shr s 3
    m = ld64 km t
    if eq m 0x474f5250534f454e
      t = add t 1
      n = ld64 km t
      t = add t 1
      m = ld64 km t
      if eq n PROG_PACKED
        if eq m PROG_BYTES
          found = s
          break
        end
      end
    end
    s = sub s 4096
  end
  if eq found 0
    ret 0
  end
  n = PROG_PACKED
  rest = sub top found
  x = add n 24
  if ugt x rest
    ret 0
  end
  x = call late_try LATE_UPK LATE_UPK_BYTES
  if eq x 0
    ret 0
  end
  ; behind the pack: which source line each place belongs to (shell/lines.p)
  x = add n 24
  a = add found 0x100000
  a = add a x
  x = sub rest x
  call ln_behind a x
  w = static UPW
  a = add found 0x100018
  st64 w 0 a
  st64 w 1 n
  r = call unlz n PROG_BYTES
  st64 w 1 0
  if ne r 0
    o = static UPK
    call lz_calls o PROG_BYTES
  end
  ret r
endfn

; the bytes of program i into dst; returns how many
fn prog_load i:i64 dst:buf -> i64
  o = static UPK
  a = call prog_off i
  n = call prog_len i
  for k 0 n
    j = add a k
    c = ld8 o j
    st8 dst k c
  end
  ret n
endfn

; at start-up: the programs of this image go to /apps, those that differ only. Then windows may use them
fn uw_install !hw
  ok = call uw_unpack
  if eq ok 0
    ; a system file without its programs (built without tools/addprogs.py): the apps inside the desktop are used
    call late_give LATE_UPK LATE_UPK_BYTES
    call ua_enable 0
    outb 0xe9 112
    outb 0xe9 48
    ret
  end
  p = static UWP
  st64 p 0 0x737070612f
  rc = call vfs_mkdir p 5
  im = static UIMG
  bi = 0
  bc = 0
  for i 0 PROG_N
    f = call irq_save
    n = call prog_load i im
    call irq_restore f
    s = call uw_same i n
    if eq s 0
      pn = call uw_path i
      fl = or O_WRITE O_CREATE
      fl = or fl O_TRUNC
      fd = call vfs_open p pn fl
      if lt fd 0
        ok = 0
        bi = i
        bc = fd
      else
        w = 0
        while ult w n
          m = sub n w
          if ugt m 4096
            m = 4096
          end
          t = slice im w m
          g = call vfs_write fd t m
          if le g 0
            ok = 0
            bi = i
            bc = g
            break
          end
          w = add w g
        end
        cc = call vfs_close fd
      end
    end
  end
  ; what they were unpacked into is not needed again until the next start
  call late_give LATE_UPK LATE_UPK_BYTES
  s = call vfs_sync
  call ua_enable ok
  ; debug console: 'p' and whether the programs are in place
  outb 0xe9 112
  c = add ok 48
  outb 0xe9 c
  ; when not: the last program that could not be written, and what the drive answered
  if eq ok 0
    call sys_dec bi
    if lt bc 0
      bc = sub 0 bc
    end
    call sys_dec bc
  end
endfn

; the file of program i into UIMG; returns its size, or less than 1
fn uw_load i:i64 -> i64 !hw
  p = static UWP
  pn = call uw_path i
  fd = call vfs_open p pn O_READ
  if lt fd 0
    ret fd
  end
  im = static UIMG
  sz = call vfs_size fd
  if ugt sz 4194304
    sz = 0
  end
  off = 0
  while ult off sz
    m = sub sz off
    if ugt m 4096
      m = 4096
    end
    t = slice im off m
    g = call vfs_read fd t m
    if le g 0
      off = 0
      break
    end
    off = add off g
  end
  cc = call vfs_close fd
  ret off
endfn

; ---------------------------------------------------------------- windows
; start the program of window w; 1 when it runs
fn uw_start w:i64 -> i64 !hw
  i = call ua_get w UA_PROG
  ; UA_CODE says why it did not start: E_NOMEM, or 0 for a file that is missing or no program
  call ua_set w UA_CODE 0
  n = call uw_load i
  if lt n 40
    ret 0
  end
  ok = call uimg_ok n
  if eq ok 0
    ret 0
  end
  ; room for it, with what can be done without given up first (shell/reclaim.p). Log line: "app nor N", the pages it wanted
  z = call uimg_pages
  ok = call bud_make_room BUD_PROG z
  if eq ok 0
    call ua_set w UA_CODE E_NOMEM
    call putc 97
    call putc 112
    call putc 112
    call putc 32
    call putc 110
    call putc 111
    call putc 114
    call putc 32
    call kdec z
    call putc 10
    ret 0
  end
  ; the lock is held until the new process has its rights: it may start on another CPU at once
  f = call irq_save
  pid = call proc_create_img n -1
  if gt pid 0
    m = call prog_rights i
    m = or m MAY_WINDOW
    call uv_set pid UV_MAY m
    ; the folder of the user's files it may work in
    rp = static UWN
    rn = call prog_root i rp
    ri = 0
    if ne rn 0
      rs = slice rp 0 rn
      ri = call afs_resolve 1 rs
    end
    call ud_root_set pid ri
    ; the right to play: it may link to the sound service
    sn = and m 32768
    if ne sn 0
      st64 rp 0 0x756f732f6e75722f
      st64 rp 1 0x646e
      rs = slice rp 0 10
      sg = call usrv_grant pid rs 10 MAY_LINK
      ; the microphone is a right of its own (mi): without it the service refuses to record
      mi = and m 1048576
      if ne mi 0
        sg = call usrv_grant pid rs 10 MAY_HEAR
      end
    end
    call pset pid P_TERM 1
    g = call pget pid P_GEN
    call ua_set w UA_PID pid
    call ua_set w UA_GEN g
  end
  call irq_restore f
  if le pid 0
    call ua_set w UA_CODE pid
    ret 0
  end
  d = static UWD
  st64 d pid 0
  call ua_set w UA_VER 0
  ; a window made of a tab shows what the tab showed until its program has it (shell/tabhand.p)
  wt = call ts_waits w
  if eq wt 0
    call ua_set w UA_LEN 0
  end
  call ua_set w UA_W 0
  ; what was typed, or asked of it by the desktop (ua_show), since its window opened is waiting for it: the list of those is
  ; emptied when a window opens (ua_open) and when a program that stopped is opened again (ua_again), not here
  call ua_set w UA_ASKED 0
  call ua_set w UA_DIRTY 0
  call ua_set w UA_TICKED 0
  call ua_set w UA_ST US_RUN
  ; debug console: a program was started, and which one: a for the first of prog/PROGS, b for the next; from the 27th on
  ; a brace and its place in the list as three digits (u1{031)
  outb 0xe9 117
  outb 0xe9 49
  if ult i 26
    c = add i 97
    outb 0xe9 c
  else
    outb 0xe9 123
    c = udiv i 100
    c = add c 48
    outb 0xe9 c
    c = udiv i 10
    c = urem c 10
    c = add c 48
    outb 0xe9 c
    c = urem i 10
    c = add c 48
    outb 0xe9 c
  end
  ret 1
endfn

; is the process of window w still the one that was started
fn uw_alive w:i64 -> i64
  pid = call ua_get w UA_PID
  g = call ua_get w UA_GEN
  h = call pget pid P_GEN
  s = call pget pid P_STATE
  r = 0
  if eq g h
    if eq s PS_RUN
      r = 1
    end
  end
  ret r
endfn

fn uw_window w:i64 !hw
  st = call ua_get w UA_ST
  if eq st US_WANT
    ok = call uw_start w
    if eq ok 0
      ; no file, or no room: the message with "Open again"
      call ua_set w UA_ST US_DEAD
    end
    ret
  end
  if ne st US_RUN
    ret
  end
  pid = call ua_get w UA_PID
  al = call uw_alive w
  if eq al 0
    code = call pget pid P_EXIT
    call ua_set w UA_CODE code
    call ua_set w UA_ST US_DEAD
    ; its pictures go back to the sheet (apps/pic.p)
    call pix_gone w
    if le code -1000
      call uw_report w pid
    else
      if eq code 0
        call ua_set w UA_ST US_NONE
        call se_quiet w
        call wm_close w
      end
    end
    ret
  end
  ; the size it is to draw for
  ww = call wget w W_W
  sd = call ts_side w
  ww = sub ww sd
  wh = call wget w W_H
  ow = call ua_get w UA_W
  oh = call ua_get w UA_H
  ch = 0
  if ne ww ow
    ch = 1
  end
  if ne wh oh
    ch = 1
  end
  if ne ch 0
    ok = call usrv_event pid EV_SIZE ww wh 0
    if ne ok 0
      call ua_set w UA_W ww
      call ua_set w UA_H wh
    end
  end
  q = static UAQ
  loop
    h = call ua_get w UA_EH
    t = call ua_get w UA_ET
    if eq h t
      break
    end
    i = and t 127
    i = shl i 2
    o = shl w 9
    i = add i o
    k = ld64 q i
    j = add i 1
    a = ld64 q j
    j = add i 2
    b = ld64 q j
    j = add i 3
    c = ld64 q j
    ok = call usrv_event pid k a b c
    if eq ok 0
      break
    end
    t = add t 1
    call ua_set w UA_ET t
    ; a key or a click went out in this round: the program will ask for the state at once (uw_tick waits for that). Not a game
    x = call gm_plays pid
    if eq x 0
      sm = static UWS
      st64 sm 3 1
    end
    ; the wheel comes as a key and is no press: it gives a program no leave to do anything
    if eq k 2
      if ge a 212
        if le a 213
          k = 0
        end
      end
    end
    call ud_pressed pid k
  end
  ; time passes for a program that asked to be told, and every program hears when something it draws from has changed
  i = call ua_get w UA_PROG
  ev = call prog_tick i
  gb = call gm_plays pid
  if ne gb 0
    ev = 0
  end
  now = call gget G_TICK
  rt = call tick_real
  last = call ua_get w UA_TICKED
  due = 0
  if ne ev 0
    x = sub rt last
    if uge x ev
      due = 1
    end
  end
  sm = static UWS
  x = ld64 sm 1
  if ne x 0
    due = 1
  end
  x = call ua_get w UA_FILE
  if ne x 0
    due = 1
  end
  hd = call uv_get pid UV_EVH
  tl = call uv_get pid UV_EVT
  ; made to fault from the Terminal (ua_crash, apps/prog.p): that is done when it sleeps (uw_tick, below), so nothing more is sent
  ; that wakes it. Since ticks go by the real clock, a slow machine owes a program one in nearly every round, and one that
  ; takes long over each was never found asleep
  fk = static UAK
  fp = and pid 31
  fx = ld64 fk fp
  if eq fx 2
    due = 0
    gb = 0
  end
  ; a game is told of every round of the desktop, as soon as it has nothing else to do: that is when it makes its next picture
  if ne gb 0
    if eq hd tl
      ok = call usrv_event pid EV_FRAME now 0 0
    end
  end
  if ne due 0
    if eq hd tl
      ok = call usrv_event pid EV_TICK 0 0 0
      call ua_set w UA_TICKED rt
    end
  end
  ; asked whether it may close and no answer for two seconds: it closes
  x = call ua_get w UA_ASKED
  if ne x 0
    x = sub now x
    if ugt x 60
      call ua_set w UA_ASKED 0
      call ua_set w UA_DIRTY 0
      call wm_close w
      ret
    end
  end
  call uw_list w
endfn

; what the program of window w drew last, when it is newer than what the window shows
fn uw_list w:i64 !hw
  st = call ua_get w UA_ST
  if ne st US_RUN
    ret
  end
  pid = call ua_get w UA_PID
  wt = call ts_waits w
  if ne wt 0
    ret
  end
  v = call uv_get pid UV_LVER
  s = call ua_get w UA_VER
  if ne v s
    l = static UAL
    o = shl w 16
    d = slice l o ULIST
    n = call usrv_list pid d
    call ua_set w UA_LEN n
    call ua_set w UA_VER v
    call rs_news
  end
endfn

; the window of process pid, or 0
fn uw_of pid:i64 -> i64
  r = 0
  for w 1 WMAXW
    s = call ua_get w UA_ST
    p = call ua_get w UA_PID
    if eq s US_RUN
      if eq p pid
        r = w
      end
    end
  end
  ret r
endfn

; every round of the desktop
fn uw_tick !hw
  call agp_pump
  call stick_tick
  call bkd_tick
  call pcr_pump
  call xf_pump
  on = call ua_on
  if eq on 0
    ret
  end
  call ud_games
  ; has anything changed that programs draw from: the settings, the look, who has the keys, the minute
  sm = static UWS
  h = call gget G_FOCUS
  x = call gget G_HM
  h = mul h 31
  h = add h x
  for kk 0 64
    x = call ss_get kk
    h = mul h 31
    h = add h x
  end
  for kk 0 LK_N
    x = call lk kk
    h = mul h 31
    h = add h x
  end
  x = ld64 sm 2
  st64 sm 2 h
  st64 sm 1 0
  if ne x h
    st64 sm 1 1
  end
  for w 1 WMAXW
    u = call wget w W_USED
    if ne u 0
      ; the shell of a mode that is kept ready hears of nothing until it is in front again (shell/mode.p)
      u = call mds_hush w
      if eq u 0
        call uw_window w
      end
    end
  end
  ; what the programs ask. One that draws asks many things in a row: while requests keep coming they are answered at once, for at
  ; most three ticks of a round
  t0 = call ticks_now
  rqd = static URQD
  p = call usrv_next 0
  ; a program that was just handed a key or a click wakes and asks at once: waiting one tick for that here saves it a whole
  ; round of the desktop, and the user the wait for what was typed to show
  ev = ld64 sm 3
  st64 sm 3 0
  if eq p 0
    if ne ev 0
      p = call usrv_wait
    end
  end
  any = p
  while ne p 0
    loop
      if eq p 0
        break
      end
      nr = call uv_get p UV_RQNR
      r = 0
      if eq nr SYS_WINOPEN
        w = call uw_of p
        r = E_ACCES
        if ne w 0
          r = 0
        end
      end
      if eq nr SYS_DESK
        op = call uv_get p UV_A1
        n = call uv_get p UV_A2
        o = shl p 12
        dat = slice rqd o 4096
        call kv_who p
        r = call ud_call p op dat n
        call kv_who 0
      end
      if uge nr SYS_OPEN
        if ule nr SYS_FSIZE
          r = call usrv_file p
        end
      end
      call usrv_done p r
      p = call usrv_next p
    end
    now = call ticks_now
    x = sub now t0
    if ugt x 3
      break
    end
    p = call usrv_wait
  end
  ; what was drawn while the requests were answered shows in this round's picture
  if ne any 0
    for w 1 WMAXW
      u = call wget w W_USED
      if ne u 0
        call uw_list w
      end
    end
  end
  ; programs whose window is gone: asked first, ended after a second
  k = static UAK
  d = static UWD
  now = call ticks_now
  for p 1 MAXPROC
    a = ld64 k p
    if ne a 0
      s = call pget p P_STATE
      if ne s PS_RUN
        st64 k p 0
        a = 0
      end
      if eq a 2
        ; the Terminal's `crash`: tried until the program is asleep
        x = call proc_break p
        if ne x 0
          st64 k p 0
        end
      end
      if eq a 1
        t = ld64 d p
        if eq t 0
          x = call usrv_event p EV_CLOSE 0 0 0
          st64 d p now
        else
          x = sub now t
          if ugt x 100
            call proc_kill p -1
            st64 k p 0
          end
        end
      end
    end
  end
endfn

; ---------------------------------------------------------------- reports: one format for everything that goes wrong (docs/REPORTS.md)
fn rp_c c:i64
  s = static UWS
  b = static UWR
  n = ld64 s 0
  if ult n 2040
    st8 b n c
    n = add n 1
    st64 s 0 n
  end
endfn

fn rp_k k:i64
  b = static ATB
  n = call atext k
  for i 0 n
    c = ld8 b i
    call rp_c c
  end
endfn

fn rp_hex v:i64
  call rp_c 48
  call rp_c 120
  on = 0
  for i 0 16
    s = sub 15 i
    s = shl s 2
    d = shr v s
    d = and d 15
    if ne d 0
      on = 1
    end
    if eq i 15
      on = 1
    end
    if ne on 0
      c = add d 48
      if ugt d 9
        c = add d 87
      end
      call rp_c c
    end
  end
endfn

fn rp_dec v:i64
  t = static UWN
  n = call uw_itoa t 0 v
  for i 0 n
    c = ld8 t i
    call rp_c c
  end
endfn

; what an exception number means, in words
fn rp_why vec:i64 -> i64
  r = AT_RP_OTHER
  if eq vec 0
    r = AT_RP_DIV
  end
  if eq vec 6
    r = AT_RP_UD
  end
  if eq vec 13
    r = AT_RP_GP
  end
  if eq vec 14
    r = AT_RP_PF
  end
  ret r
endfn

; "RAX " ... from the frame's order: r15 to r8, rdi, rsi, rbp, rbx, rdx, rcx, rax
fn rp_regs c:buf
  rn = static UWN
  k = call atext AT_RP_REGS
  b = static ATB
  for i 0 15
    r = urem i 3
    if eq r 0
      call rp_c 10
    else
      call rp_c 32
    end
    j = mul i 4
    for z 0 3
      q = add j z
      x = ld8 b q
      st8 rn z x
    end
    for z 0 3
      x = ld8 rn z
      if ne x 32
        call rp_c x
      end
    end
    call rp_c 61
    v = ld64 c i
    call rp_hex v
  end
endfn

; the report about process pid of window w, as a file the user can open, send on or delete
fn uw_report w:i64 pid:i64 !hw
  cr = static UCRASH
  o = shl pid 8
  c = slice cr o 256
  s = static UWS
  st64 s 0 0
  call rp_k AT_RP_HEAD
  i = call ua_get w UA_PROG
  nm = static UWN
  n = call prog_name i nm
  for k 0 n
    x = ld8 nm k
    call rp_c x
  end
  call rp_k AT_RP_WHY
  vec = call pget pid P_FAULT
  k = call rp_why vec
  call rp_k k
  call rp_k AT_RP_TIME
  hm = call rtc_hm
  x = udiv hm 100
  call rp_dec x
  call rp_c 58
  x = urem hm 100
  d = udiv x 10
  d = add d 48
  call rp_c d
  d = urem x 10
  d = add d 48
  call rp_c d
  call rp_k AT_RP_UP
  x = ld64 c UC_AT
  x = udiv x 100
  call rp_dec x
  call rp_k AT_RP_VEC
  call rp_dec vec
  call rp_c 32
  x = ld64 c F_ERR
  call rp_hex x
  call rp_k AT_RP_AT
  x = ld64 c F_RIP
  call rp_hex x
  ; the function and the line, when the program is one NeOS brought: i is its number in the list
  z = static UWN
  st64 z 0 0
  st64 z 1 0
  n = call prog_name i z
  if ule n 16
    w0 = ld64 z 0
    w1 = ld64 z 1
    r = call ln_open 112 w0 w1
    if ne r 0
      call ln_report x 1
      call ln_close
    end
  end
  call rp_k AT_RP_ADDR
  x = ld64 c UC_CR2
  call rp_hex x
  call rp_k AT_RP_NR
  x = ld64 c UC_NR
  call rp_dec x
  call rp_k AT_RP_STACK
  x = ld64 c F_RSP
  call rp_hex x
  call rp_regs c
  call rp_c 10
  call rpt_serial
  r = call rp_save i
  ; debug console: 'x', and whether the report was written
  outb 0xe9 120
  r = add r 48
  outb 0xe9 r
endfn

; "<name>-<n>.txt" into UWN
fn rp_name i:i64 k:i64 -> i64
  nm = static UWN
  n = call prog_name i nm
  st8 nm n 45
  n = add n 1
  c = add k 48
  st8 nm n c
  n = add n 1
  t = slice nm n 8
  st32 t 0 0x7478742e
  n = add n 4
  ret n
endfn

; the text goes into the user's files, from where it reaches the drive like any other (pst_sync). Eight for each program, the oldest goes
fn rp_save i:i64 -> i64
  p = static UWP
  k = call atext AT_RP_DIR
  b = static ATB
  h0 = slice b 0 9
  home = call afs_resolve 1 h0
  if eq home 0
    ret 0
  end
  m = sub k 10
  dn = slice b 10 m
  dir = call vfs_find home dn
  if eq dir 0
    dir = call vfs_make home dn 2
  end
  if eq dir 0
    ret 0
  end
  slot = 0
  for q 1 9
    n = call rp_name i q
    nm = static UWN
    v = slice nm 0 n
    e = call vfs_find dir v
    if eq e 0
      if eq slot 0
        slot = q
      end
    end
  end
  if eq slot 0
    for q 1 9
      n = call rp_name i q
      nm = static UWN
      v = slice nm 0 n
      e = call vfs_find dir v
      if eq q 1
        x = call vfs_remove e
      else
        z = sub q 1
        n = call rp_name i z
        v = slice nm 0 n
        x = call afs_rename e v
      end
    end
    slot = 8
  end
  n = call rp_name i slot
  nm = static UWN
  v = slice nm 0 n
  f = call vfs_make dir v 1
  if eq f 0
    ret 0
  end
  s = static UWS
  n = ld64 s 0
  r = static UWR
  call afs_write f 0 r n
  ret 1
endfn
