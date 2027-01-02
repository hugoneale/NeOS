; shell/report.p: one report format for everything that goes wrong. shell/usrwin.p writes it for a program that died; here it is
; written for a service that ended, for a kernel that stopped (found on the drive at the next start, kernel/trace.p) and for an
; agent. Every report begins "NeOS report, format 1", then says what it is about (program, service, kernel or agent) and what
; happened in words, then the clock, the seconds since start, and what is known of the place. A report is a file in
; /home/neo/Reports, the last eight for each name, and a copy of its text goes to the serial line.
static RPN 64
static RPS 512
static RPG 16

static RPA 256
; a byte to the serial line only: the debug console carries the tests' markers
fn rpt_ser c:i64 !hw
  sp = static SERP
  have = ld64 sp 0
  if eq have 0
    ret
  end
  for i 0 200000
    s = inb 0x3fd
    t = and s 0x20
    if ne t 0
      break
    end
  end
  outb COM1 c
endfn

; the report as it stands, to the serial line
fn rpt_serial !hw
  s = static UWS
  tn = ld64 s 0
  txt = static UWR
  for i 0 tn
    c = ld8 txt i
    if eq c 10
      call rpt_ser 13
    end
    call rpt_ser c
  end
endfn

; start a report: the first lines (a text of apps/strings.txt that ends in "program: ", "service: " and so on), then the name
fn rpt_begin head:i64 name:buf n:i64
  s = static UWS
  st64 s 0 0
  call rp_k head
  for k 0 n
    c = ld8 name k
    call rp_c c
  end
endfn

; the clock (hours * 100 + minutes) and the seconds since start, as in every report; at: ticks since start when it happened
fn rpt_when at:i64 hm:i64
  call rp_k AT_RP_TIME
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
  x = udiv at 100
  call rp_dec x
endfn

; "<name>-<k>.txt" into RPN; its length
fn rpt_fname name:buf n:i64 k:i64 -> i64
  nm = static RPN
  if ugt n 40
    n = 40
  end
  for i 0 n
    c = ld8 name i
    st8 nm i c
  end
  st8 nm n 45
  n = add n 1
  c = add k 48
  st8 nm n c
  n = add n 1
  st8 nm n 46
  n = add n 1
  st8 nm n 116
  n = add n 1
  st8 nm n 120
  n = add n 1
  st8 nm n 116
  n = add n 1
  ret n
endfn

; the text built so far becomes /home/neo/Reports/<name>-<k>.txt: eight for each name, the oldest goes. 1 when it was written
fn rpt_save name:buf n:i64 -> i64 !hw
  call rp_c 10
  call rpt_serial
  s = static UWS
  tn = ld64 s 0
  txt = static UWR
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
  nm = static RPN
  slot = 0
  for q 1 9
    ln = call rpt_fname name n q
    v = slice nm 0 ln
    e = call vfs_find dir v
    if eq e 0
      if eq slot 0
        slot = q
      end
    end
  end
  if eq slot 0
    for q 1 9
      ln = call rpt_fname name n q
      v = slice nm 0 ln
      e = call vfs_find dir v
      if eq q 1
        x = call vfs_remove e
      else
        z = sub q 1
        ln = call rpt_fname name n z
        v = slice nm 0 ln
        x = call afs_rename e v
      end
    end
    slot = 8
  end
  ln = call rpt_fname name n slot
  v = slice nm 0 ln
  f = call vfs_make dir v 1
  if eq f 0
    ret 0
  end
  call afs_write f 0 txt tn
  ret 1
endfn

; the name of service s into RPN+48; its length
fn rpt_svname s:i64 -> i64
  nm = static RPN
  w = call sv_get s SV_NAME
  n = 0
  for i 0 8
    c = and w 255
    if eq c 0
      break
    end
    j = add 48 n
    st8 nm j c
    n = add n 1
    w = shr w 8
  end
  ret n
endfn

; a service ended (kernel/svc.p kept what there is to say): its report
fn rpt_service s:i64 !hw
  nm = static RPN
  n = call rpt_svname s
  name = slice nm 48 n
  call rpt_begin AT_RP_HEAD_S name n
  how = call sv_get s SV_HOW
  vec = call sv_get s SV_FAULT
  sc = static SVCR
  o = shl s 8
  c = slice sc o 256
  call rp_k AT_RP_WHY
  k = AT_RP_S_SELF
  if eq how 1
    k = call rp_why vec
  end
  if eq how 2
    k = AT_RP_S_KILLED
  end
  if eq how 3
    k = AT_RP_S_HUNG
  end
  call rp_k k
  at = call ticks_now
  if eq how 1
    at = ld64 c UC_AT
  end
  hm = call rtc_hm
  call rpt_when at hm
  call rp_k AT_RP_S_AGAIN
  x = call sv_get s SV_RESTARTS
  call rp_dec x
  if eq how 1
    call rp_k AT_RP_VEC
    call rp_dec vec
    call rp_c 32
    x = ld64 c F_ERR
    call rp_hex x
    call rp_k AT_RP_AT
    x = ld64 c F_RIP
    call rp_hex x
    ; not for a driver that was loaded as a module: it may be another than the one this system file brings
    w0 = call sv_get s SV_NAME
    r = call rpt_own s
    if ne r 0
      r = call ln_open 115 w0 0
    end
    if ne r 0
      call ln_report x 1
      call ln_close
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
  end
  r = call rpt_save name n
  ; debug console: 'y', and whether the report was written
  outb 0xe9 121
  r = add r 48
  outb 0xe9 r
endfn

; why the kernel stopped itself (kernel/panic.p), in words
fn rpt_kwhy reason:i64 -> i64
  r = AT_RP_K_OTHER
  if eq reason 1
    r = AT_RP_K_HEAP
  end
  if eq reason 2
    r = AT_RP_K_FRAME
  end
  if eq reason 3
    r = AT_RP_K_OOM
  end
  if eq reason 5
    r = AT_RP_K_SCHED
  end
  if eq reason 6
    r = AT_RP_K_STACK
  end
  if eq reason 7
    r = AT_RP_K_LOCK
  end
  ret r
endfn

; the name of the function of table entry p, into the report
fn rpt_fname2 p:i64
  for i 0 40
    c = call ksym_ch p i
    if eq c 0
      break
    end
    call rp_c c
  end
endfn

; a line with the name of the function that holds address x, when the kernel's function list is there and knows it
fn rpt_fn key:i64 x:i64 !hw
  have = call ksym_load
  if eq have 0
    ret
  end
  p = call ksym_find x
  if lt p 0
    ret
  end
  call rp_k key
  call rpt_fname2 p
endfn

; one address of the record, by name, for the agent that reads stops
fn rpt_quack_sym x:i64
  p = call ksym_find x
  if lt p 0
    ret
  end
  lo = call ksym_lo p
  hi = call ksym_hi p
  if eq hi 0
    hi = add lo 1048576
  end
  w0 = call ksym_word p 0
  w1 = call ksym_word p 1
  call aq_sym_once lo hi w0 w1
endfn

; what stopped the last run goes to Quack too (ai/agents_debug.p): the numbers of the record, and the names of the functions
; its addresses lie in. Quack reads it through its own tools, like everything it reads
fn rpt_quack k:buf !hw
  h = call agx_have
  if eq h 0
    ret
  end
  kind = ld64 k KS_KIND
  code = ld64 k KS_CODE
  err = ld64 k KS_ERR
  rip = ld64 k KS_RIP
  cr2 = ld64 k KS_CR2
  call aq_stop_set kind code err rip cr2
  n = ld64 k KS_NBT
  if ugt n 16
    n = 16
  end
  have = 0
  me = call ln_build
  v = ld64 k KS_BUILD
  if eq v me
    have = call ksym_load
  end
  if ne have 0
    call rpt_quack_sym rip
  end
  for i 0 n
    j = add KS_BT i
    x = ld64 k j
    call aq_stop_caller x
    if ne have 0
      call rpt_quack_sym x
    end
  end
endfn

; the kernel stopped before this start and left its last words on the drive: its report
fn rpt_kernel k:buf !hw
  nm = static RPN
  st64 nm 6 0x6c656e72656b
  name = slice nm 48 6
  call rpt_begin AT_RP_HEAD_K name 0
  call rp_k AT_RP_K_NAME
  kind = ld64 k KS_KIND
  code = ld64 k KS_CODE
  ; names and lines are this build's: a kernel that was updated since it stopped is reported by address
  me = call ln_build
  v = ld64 k KS_BUILD
  same = 0
  if eq v me
    same = 1
  end
  call rp_k AT_RP_WHY
  if eq kind 1
    w = call rp_why code
    if eq code 8
      w = AT_RP_K_DOUBLE
    end
    call rp_k w
  else
    w = call rpt_kwhy code
    call rp_k w
  end
  call rp_k AT_RP_K_BEFORE
  x = ld64 k KS_TICKS
  hm = ld64 k KS_CLOCK
  call rpt_when x hm
  if eq kind 1
    call rp_k AT_RP_VEC
    call rp_dec code
    call rp_c 32
    x = ld64 k KS_ERR
    call rp_hex x
    call rp_k AT_RP_AT
    x = ld64 k KS_RIP
    call rp_hex x
    if ne same 0
      call rpt_fn AT_RP_K_FN x
      r = call ln_open 107 0x6c656e72656b 0
      if ne r 0
        call ln_report x 0
        call ln_close
      end
    end
    call rp_k AT_RP_ADDR
    x = ld64 k KS_CR2
    call rp_hex x
  else
    call rp_k AT_RP_K_REASON
    call rp_dec code
  end
  n = ld64 k KS_NBT
  if ugt n 16
    n = 16
  end
  call rp_k AT_RP_K_CALLERS
  for i 0 n
    j = add KS_BT i
    x = ld64 k j
    call rp_c 32
    call rp_hex x
  end
  have = 0
  if ne same 0
    have = call ksym_load
  end
  if ne have 0
    call rp_k AT_RP_K_CNAMES
    for i 0 n
      j = add KS_BT i
      x = ld64 k j
      call rp_c 32
      p = call ksym_find x
      if lt p 0
        call rp_c 63
      else
        call rpt_fname2 p
      end
    end
  end
  have = 0
  if ne same 0
    have = call ln_open 107 0x6c656e72656b 0
  end
  if ne have 0
    call rp_k AT_RP_K_CLINES
    for i 0 n
      j = add KS_BT i
      x = ld64 k j
      ; what is kept is where the call returns to: the call itself is just before
      x = sub x 1
      call rp_c 32
      z = call ln_find x
      if eq z 2
        call ln_say_line
      else
        call rp_c 63
      end
    end
    call ln_close
  end
  if eq same 0
    call rp_k AT_RP_K_OLDER
  end
  r = call rpt_save name 6
  call rpt_quack k
  ; debug console: 'z', and whether the report was written
  outb 0xe9 122
  r = add r 48
  outb 0xe9 r
endfn

; an agent has something to report: its name and what happened, in words. The agents' own code calls this (ai/), so that what goes
; wrong in an agent is found where everything else is, in the same format. 1 when the report was written
fn rpt_agent name:buf n:i64 why:buf m:i64 -> i64 !hw
  call rpt_begin AT_RP_HEAD_A name n
  call rp_k AT_RP_WHY
  for i 0 m
    c = ld8 why i
    if uge c 32
      call rp_c c
    end
  end
  at = call ticks_now
  hm = call rtc_hm
  call rpt_when at hm
  r = call rpt_save name n
  ret r
endfn

; once a tick of the desktop: write the reports that are waiting
fn rpt_tick !hw
  st = call gget G_STAGE
  if ne st 2
    ret
  end
  g = static RPG
  done = ld64 g 0
  if eq done 0
    st64 g 0 1
    k = static RPS
    have = call kstop_take k
    if ne have 0
      call rpt_kernel k
    end
  end
  ; for the test of all this (tests/test_reports.py): with `stoptest` on the kernel's command line the kernel stops itself a
  ; minute after the desktop came up, by a real fault: a read through the page that is never there
  p = 0x74736574706f7473
  x = call cmd_has p 8
  if ne x 0
    t0 = ld64 g 1
    now = call ticks_now
    if eq t0 0
      st64 g 1 now
      t0 = now
    end
    dt = sub now t0
    if ugt dt 6000
      w0 = phys 0 8
      v = ld64 w0 0
    end
  end
  ; an agent has something to report (Quack, when it has read what stopped the last run): its text becomes a report file
  ab = static RPA
  an = call aq_rpt_take ab
  if gt an 0
    nm = static RPN
    st64 nm 6 0x6b63617551
    qn = slice nm 48 5
    why = slice ab 0 an
    x = call rpt_agent qn 5 why an
    ; debug console: '<t' when it could not be written, '<u' when it was
    outb 0xe9 60
    x = add x 116
    outb 0xe9 x
  end
  for s 0 SVC_MAX
    w = call sv_get s SV_REPORT
    if ne w 0
      call sv_set s SV_REPORT 0
      call rpt_service s
    end
  end
endfn

; runs service s from the image this system file brought (1), or from a module that was taken in later (0)
fn rpt_own s:i64 -> i64
  img = call sv_get s SV_IMG
  if lt img MOD_IMG0
    ret 1
  end
  m = sub img MOD_IMG0
  b = call md_get m MD_BUILTIN
  if ne b 0
    ret 1
  end
  ret 0
endfn
