; Circuit, manifest, router and usage-log tests (ai/circuit.p) as a Linux program. tests/test_circuits.py writes commands to its
; standard input, one a line, and reads what it prints: `V id value`, `R id` blocks (text up to a line with a dot).
; A command is one letter, then up to four numbers, or for `q` the request's text. Names in @w0:name@ are packed by tools/agent_pre.py.
static TO 65536
static TS 64

fn to_c c:i64
  s = static TS
  n = ld64 s 0
  if lt n 65000
    o = static TO
    st8 o n c
    n = add n 1
    st64 s 0 n
  end
endfn

fn to_dec v:i64
  x = v
  if lt x 0
    call to_c 45
    x = sub 0 x
  end
  if eq x 0
    call to_c 48
    ret
  end
  t = static TS
  k = 0
  while ne x 0
    d = urem x 10
    j = add 8 k
    st8 t j d
    x = udiv x 10
    k = add k 1
  end
  while gt k 0
    k = sub k 1
    j = add 8 k
    d = ld8 t j
    d = add d 48
    call to_c d
  end
endfn

fn val id:i64 v:i64 !os
  call to_c 86
  call to_c 32
  call to_dec id
  call to_c 32
  call to_dec v
  call to_c 10
  call flush
endfn

fn rep id:i64 !os
  call to_c 82
  call to_c 32
  call to_dec id
  call to_c 10
  n = call ag_out_len
  o = static AG_OUT
  for i 0 n
    c = ld8 o i
    call to_c c
  end
  call to_c 10
  call to_c 46
  call to_c 10
endfn

fn flush !os
  s = static TS
  n = ld64 s 0
  o = static TO
  p = 0
  while lt p n
    q = sub n p
    w = slice o p q
    r = syscall 1 1 w
    if le r 0
      ret
    end
    p = add p r
  end
  st64 s 0 0
endfn

; put message k into the kernel log ring
fn klog_msg k:i64
  n = call ag_msg k
  m = static AG_MSG
  for i 0 n
    c = ld8 m i
    call ag_klog_put c
  end
endfn


static CIN 65536
static TRB 256
static TSB 16384
static THB 64
static CST 64

; the number that starts at p in the input (spaces skipped); CST word 1 gets the place after it
fn cnum p:i64 e:i64 -> i64
  b = static CIN
  s = static CST
  c = 0
  loop
    if ge p e
      break
    end
    c = ld8 b p
    if ne c 32
      break
    end
    p = add p 1
  end
  neg = 0
  if lt p e
    c = ld8 b p
    if eq c 45
      neg = 1
      p = add p 1
    end
  end
  v = 0
  loop
    if ge p e
      break
    end
    c = ld8 b p
    if lt c 48
      break
    end
    if gt c 57
      break
    end
    v = mul v 10
    c = sub c 48
    v = add v c
    p = add p 1
  end
  if ne neg 0
    v = sub 0 v
  end
  st64 s 1 p
  ret v
endfn

; an R block from a buffer
fn blk id:i64 o:buf n:i64 !os
  call to_c 82
  call to_c 32
  call to_dec id
  call to_c 10
  for i 0 n
    c = ld8 o i
    call to_c c
  end
  call to_c 10
  call to_c 46
  call to_c 10
  call flush
endfn

; the world the circuits work on: three services (one has failed), three drivers (one has crashed twice), a crash in the
; kernel log with the symbols to name it, two manifests of the build, and a device description for a driver draft
fn world
  call ag_init
  call klog_msg M_X_BOOT1
  call klog_msg M_X_BOOT2
  call klog_msg M_X_PANIC
  call aq_sym_add 0x204900 0x204c00 @w0:nvme_exec@ @w1:nvme_exec@
  call aq_man_set 0 0 @w0:sched.p@ @w1:sched.p@ 11
  call aq_man_set 0 1 @w0:nvme.p@ @w1:nvme.p@ 22
  call aq_man_set 1 0 @w0:sched.p@ @w1:sched.p@ 11
  call aq_man_set 1 1 @w0:nvme.p@ @w1:nvme.p@ 99
  call aw_svc_def 0 @w0:netd@ @w1:netd@ 1 4096
  call aw_svc_def 1 @w0:storaged@ @w1:storaged@ 2 8192
  call aw_svc_def 2 @w0:audiod@ @w1:audiod@ 1 2048
  call akd_def 0 0x20018086 @w0:nvme@ @w1:nvme@ 1 0
  call akd_def 1 0x10ec8139 @w0:rtl8139@ @w1:rtl8139@ 1 0
  call akd_dev_set 0x1234 0x5678 0x11 1 @w0:vtimer@ @w1:vtimer@
  call akd_dev_reg 0 32 1 @w0:ctrl@ @w1:ctrl@
  call akd_dev_reg 4 32 0 @w0:status@ @w1:status@
  call akd_dev_reg 8 16 2 @w0:kick@ @w1:kick@
endfn

fn do_h a0:i64 a1:i64 !os
  ; H 0: the host keeps the ledger (every entry and the head); H 1: it hands the head back to a new run; H 2 k: entry k of
  ; the kept ones was changed; H 3: how this run's chain stands
  sb = static TSB
  hb = static THB
  if eq a0 0
    n = call ag_led_count
    if gt n 256
      n = 256
    end
    for k 0 n
      off = shl k 6
      e = slice sb off 64
      call ag_led_raw k e
    end
    call ag_led_headcpy hb
    st64 hb 4 n
    call val 190 n
  end
  if eq a0 1
    n = ld64 hb 4
    h = slice hb 0 32
    r = call ag_led_resume h n
    call val 191 r
  end
  if eq a0 2
    n = ld64 hb 4
    j = shl a1 3
    j = add j 7
    x = ld64 sb j
    x = xor x 1
    st64 sb j x
    nb = shl n 6
    e = slice sb 0 nb
    h = slice hb 0 32
    r = call ag_led_chain e n h
    call val 192 r
    st64 sb j x
    x = xor x 1
    st64 sb j x
    r = call ag_led_chain e n h
    call val 192 r
  end
  if eq a0 3
    r = call ag_led_verify
    call val 193 r
    r = call ag_led_get 0 0
    call val 194 r
    r = call ag_led_count
    call val 195 r
  end
endfn

fn do_cmd c:i64 p:i64 e:i64 !os
  s = static CST
  a0 = call cnum p e
  q = ld64 s 1
  a1 = call cnum q e
  q = ld64 s 1
  a2 = call cnum q e
  q = ld64 s 1
  a3 = call cnum q e
  r = 0
  if eq c 105
    ; i: a fresh world
    call world
  end
  if eq c 98
    ; b circuit how
    r = call ac_begin a0 a1
    call val 1 r
  end
  if eq c 114
    ; r: run in place
    r = call ac_run
    call val 2 r
  end
  if eq c 121
    r = call ag_approve 1
    call val 3 r
  end
  if eq c 110
    r = call ag_approve 0
    call val 3 r
  end
  if eq c 115
    ; s: where the circuit stands
    r = call ac_state
    call val 10 r
    r = call ac_cursor
    call val 11 r
    r = call ac_why
    call val 12 r
    r = call ac_active
    call val 13 r
    r = call ag_pending
    call val 14 r
    for i 0 16
      r = call ac_step_state i
      k = add 100 i
      call val k r
    end
  end
  if eq c 111
    ; o: the circuit's report
    n = call ac_out_len
    o = static AC_OUT
    call blk 1 o n
  end
  if eq c 117
    ; u: take the usage log
    o = static CIN
    t = slice o 32768 32768
    n = call au_take t
    call blk 2 t n
    r = call au_len
    call val 15 r
  end
  if eq c 99
    ; c agent tool a b: a call that does not come from the circuit's runner
    r = call ag_call a0 a1 a2 a3
    call val 4 r
  end
  if eq c 112
    r = call ac_prepare
    call val 5 r
  end
  if eq c 116
    call ac_settle a0
  end
  if eq c 120
    r = call ag_run a0
    call val 6 r
  end
  if eq c 109
    ; m tin tout ms: the model's words arrive (the text is a fixed one here)
    n = call ag_msg M_X_BATT
    m = static AG_MSG
    o = static CIN
    for i 0 n
      x = ld8 m i
      j = add 32768 i
      st8 o j x
    end
    t = slice o 32768 n
    call ac_say_done t a0 a1 a2
  end
  if eq c 77
    call ac_say_none
  end
  if eq c 113
    ; q text: route a request
    o = static CIN
    n = sub e p
    t = slice o p n
    call ac_request t
    r = call ar_route t
    call val 7 r
    r = call ar_best
    call val 8 r
    r = call ar_second
    call val 9 r
  end
  if eq c 81
    call ar_note_asked
  end
  if eq c 97
    call ac_abort a0
  end
  if eq c 107
    call ac_clock a0 a1
  end
  if eq c 122
    call ag_stop_all a0
  end
  if eq c 108
    r = call ag_led_count
    call val 20 r
    r = call ag_led_verify
    call val 21 r
    r = call ag_led_tally LV_CIRC 0
    call val 22 r
    r = call ag_led_tally LV_ASK 0
    call val 23 r
    r = call ag_led_tally LV_REFUSED 0
    call val 24 r
  end
  if eq c 101
    ; e: what was read at start
    r = call ac_errors
    call val 30 r
    n = call ac_count
    call val 31 n
    o = static CIN
    t = slice o 32768 256
    for i 0 n
      r = call ac_steps i
      k = add 60 i
      call val k r
      r = call ac_name i t
      k = add 10 i
      call blk k t r
      r = call ac_title i t
      k = add 20 i
      call blk k t r
    end
  end
  if eq c 103
    ; g agent
    r = call aga a0 AGA_MAND
    call val 40 r
    r = call aga a0 AGA_TOOLS
    call val 41 r
    r = call ag_state a0
    call val 42 r
    r = call ag_wake a0
    call val 43 r
  end
  if eq c 102
    ; f: forget the usage log; what is left of it in memory
    call au_clear
    n = 0
    o = static AU_LOG
    for i 0 32768
      x = ld8 o i
      if ne x 0
        n = add n 1
      end
    end
    o = static AC_REQ
    for i 0 128
      x = ld8 o i
      if ne x 0
        n = add n 1
      end
    end
    call val 50 n
  end
  if eq c 83
    ; S service state
    sv = static AG_SVC
    j = shl a0 3
    j = add j 2
    st64 sv j a1
  end
  if eq c 68
    call akd_crash a0 a1
  end
  if eq c 80
    call ak_draft_poke a0 a1
  end
  if eq c 71
    ; G: the draft's gate state, what is staged, toasts shown
    r = call ag_g AGS_GATE
    call val 170 r
    r = call ak_staged_len
    call val 171 r
    r = call ah_toasts
    call val 172 r
    r = call aw_svc_state 1
    call val 173 r
    r = call ac_model_calls 0
    call val 174 r
    r = call ac_model_ms 0
    call val 175 r
    r = call ac_model_calls 1
    call val 176 r
  end
  if eq c 122
    r = call ag_stopped
    call val 177 r
  end
  if eq c 75
    ; K kind code rip cr2: this run's log holds no stop; the record of the run before says this
    call aq_klog_clear
    call aq_stop_set a0 a1 0 a2 a3
  end
  if eq c 66
    ; B addr: one caller more in that record
    call aq_stop_caller a0
  end
  if eq c 89
    ; Y lo hi: the kernel's function list knows this range (twice changes nothing)
    call aq_sym_once a0 a1 @w0:rpt_tick@ @w1:rpt_tick@
  end
  if eq c 84
    ; T: the report Quack filed, taken
    tb = static TRB
    r = call aq_rpt_take tb
    call blk 61 tb r
  end
  if eq c 79
    ; O: the report of the last tool
    ob = static AG_OUT
    r = call ag_out_len
    call blk 62 ob r
  end
  if eq c 70
    ; F i state again: the booted system feeds service i and driver i (both named net) from the kernel's tables
    call aw_svc_feed a0 @w0:net@ a1 a2
    call akd_feed a0 @w0:net@ a1 a2 0x5000
  end
  if eq c 78
    ; N i: what was asked of the kernel for service i and driver i, taken
    r = call aw_svc_want a0
    call val 180 r
    r = call akd_want a0
    call val 181 r
    r = call aw_svc_state a0
    call val 182 r
  end
  if eq c 72
    call do_h a0 a1
  end
  if eq c 87
    ; W: the seeded fuzz bug (a check that will not pass)
    call ag_fuzz_seed_bug
  end
endfn

fn main -> i64 !os
  b = static CIN
  n = 0
  loop
    room = sub 32768 n
    if le room 0
      break
    end
    w = slice b n room
    r = syscall 0 0 w
    if le r 0
      break
    end
    n = add n r
  end
  p = 0
  loop
    if ge p n
      break
    end
    e = p
    loop
      if ge e n
        break
      end
      c = ld8 b e
      if eq c 10
        break
      end
      e = add e 1
    end
    if gt e p
      c = ld8 b p
      q = add p 1
      if eq c 113
        q = add p 2
        if gt q e
          q = e
        end
      end
      call do_cmd c q e
    end
    p = add e 1
  end
  call flush
  ret 0
endfn
