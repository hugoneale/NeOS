; WRENCH (services, installs, sandboxes) and TOWN CRIER (notifications and the daily brief): their tools and the state they work on.
; The service table, the staged bundle and the notification history are filled by the host (the kernel or the shell); the agents only read them
; and change them through the tools below, every call being checked by the harness first.

static AG_SVC 512
static AG_APPS 512
static AG_PKG 4096
static AG_HIST 512
static AG_BRIEF 1024

; ---------------------------------------------------------------- WRENCH
; AG_SVC: 8 services x 8 words: 0 1 name, 2 state (0 stopped, 1 running, 2 failed), 3 memory limit KiB, 4 restarts
fn aw_svc_def i:i64 w0:i64 w1:i64 state:i64 lim:i64
  s = static AG_SVC
  b = shl i 3
  st64 s b w0
  j = add b 1
  st64 s j w1
  j = add b 2
  st64 s j state
  j = add b 3
  st64 s j lim
  j = add b 4
  st64 s j 0
  j = add b 5
  st64 s j 0
  j = add b 6
  st64 s j 0
endfn

; the booted system's own table of services is the source from here on (the shell calls this each tick for every service it
; has): name, state and restarts are the kernel's, and a restart is asked of the kernel, not done here
fn aw_svc_feed i:i64 w0:i64 state:i64 restarts:i64
  s = static AG_SVC
  b = shl i 3
  st64 s b w0
  j = add b 1
  st64 s j 0
  j = add b 2
  st64 s j state
  j = add b 4
  st64 s j restarts
  j = add b 6
  st64 s j 1
endfn

; the restart Wrench asked for on service i, taken: 1 once after each ask
fn aw_svc_want i:i64 -> i64
  s = static AG_SVC
  b = shl i 3
  j = add b 5
  v = ld64 s j
  st64 s j 0
  ret v
endfn

fn aw_svc_state i:i64 -> i64
  s = static AG_SVC
  b = shl i 3
  j = add b 2
  v = ld64 s j
  ret v
endfn

fn aw_svc_line i:i64
  s = static AG_SVC
  b = shl i 3
  w0 = ld64 s b
  j = add b 1
  w1 = ld64 s j
  call ao_msg M_R_SVC
  call ao_name w0 w1
  j = add b 2
  st = ld64 s j
  if eq st 1
    call ao_msg M_R_RUNNING
  end
  if eq st 0
    call ao_msg M_R_STOPPED
  end
  if eq st 2
    call ao_msg M_R_FAILED
  end
  call ao_msg M_R_RESTARTS
  j = add b 4
  v = ld64 s j
  call ao_dec v
  j = add b 3
  v = ld64 s j
  if eq v 0
    call ao_msg M_R_NOLIMIT
  else
    call ao_msg M_R_LIMIT
    call ao_dec v
  end
  call ao_nl
endfn

fn aw_svc_exists i:i64 -> i64
  if lt i 0
    ret 0
  end
  if ge i 8
    ret 0
  end
  s = static AG_SVC
  b = shl i 3
  w0 = ld64 s b
  if eq w0 0
    ret 0
  end
  ret 1
endfn

; a = service number, or -1 for all. Returns how many are running.
fn aw_svc_status a:i64 -> i64
  run = 0
  for i 0 8
    ex = call aw_svc_exists i
    if ne ex 0
      st = call aw_svc_state i
      if eq st 1
        run = add run 1
      end
      want = 0
      if lt a 0
        want = 1
      end
      if eq a i
        want = 1
      end
      if ne want 0
        call aw_svc_line i
      end
    end
  end
  ret run
endfn

fn aw_svc_restart a:i64 -> i64
  ex = call aw_svc_exists a
  if eq ex 0
    call ao_msg M_R_NOSVC
    ret 0
  end
  s = static AG_SVC
  b = shl a 3
  j = add b 6
  live = ld64 s j
  if ne live 0
    ; the kernel starts it; the table shows what came of it at the next look
    j = add b 5
    st64 s j 1
    call ao_msg M_R_RESTARTASK
    w0 = ld64 s b
    call ao_name w0 0
    call ao_nl
    ret 1
  end
  j = add b 2
  st64 s j 1
  j = add b 4
  v = ld64 s j
  v = add v 1
  st64 s j v
  call ao_msg M_R_RESTARTED
  j = shl a 3
  w0 = ld64 s j
  j = add j 1
  w1 = ld64 s j
  call ao_name w0 w1
  call ao_nl
  ret 1
endfn

; The staged bundle (AG_PKG): words 0-3 the expected SHA-256 (as sha_buf leaves it in DIG), the payload from byte 64: the app's name (16 bytes),
; its permission bits (8 bytes) and the rest. The payload length is a multiple of 64 (AGS_BUNDLEN).
; Permission bits: 1 files, 2 network, 4 capture, 8 audio.
fn aw_stage_bundle h0:i64 h1:i64 h2:i64 h3:i64 n:i64
  p = static AG_PKG
  st64 p 0 h0
  st64 p 1 h1
  st64 p 2 h2
  st64 p 3 h3
  call ag_s AGS_BUNDLEN n
endfn

fn aw_bundle_byte i:i64 v:i64
  p = static AG_PKG
  j = add 64 i
  st8 p j v
endfn

; hash check only: there is no signature check yet (ML-DSA is not built), and the report says so when it refuses
fn aw_pkg_install -> i64
  n = call ag_g AGS_BUNDLEN
  if eq n 0
    call ao_msg M_R_NOBUNDLE
    ret 0
  end
  m = and n 63
  if ne m 0
    call ao_msg M_R_BADHASH
    ret 0
  end
  if gt n 3000
    call ao_msg M_R_BADHASH
    ret 0
  end
  p = static AG_PKG
  s = slice p 64 n
  call sha_buf s n
  d = static DIG
  for i 0 4
    x = ld64 d i
    y = ld64 p i
    if ne x y
      call ao_msg M_R_BADHASH
      ret 0
    end
  end
  a = static AG_APPS
  for i 0 8
    b = shl i 2
    w = ld64 a b
    if eq w 0
      w0 = ld64 p 8
      j = add b 1
      w1 = ld64 p 9
      pm = ld64 p 10
      if eq w0 0
        call ao_msg M_R_BADHASH
        ret 0
      end
      st64 a b w0
      st64 a j w1
      j = add b 2
      st64 a j pm
      call ao_msg M_R_INSTALLED
      call ao_name w0 w1
      call ao_nl
      r = add i 1
      call ag_s AGS_NAPPS r
      ret r
    end
  end
  call ao_msg M_R_NOAPP
  ret 0
endfn

; 1-based app number; returns 1 if removed
fn aw_pkg_remove a:i64 -> i64
  if lt a 1
    call ao_msg M_R_NOAPP
    ret 0
  end
  if gt a 8
    call ao_msg M_R_NOAPP
    ret 0
  end
  ap = static AG_APPS
  i = sub a 1
  b = shl i 2
  w0 = ld64 ap b
  if eq w0 0
    call ao_msg M_R_NOAPP
    ret 0
  end
  j = add b 1
  w1 = ld64 ap j
  call ao_msg M_R_REMOVED
  call ao_name w0 w1
  call ao_nl
  for k 0 4
    j = add b k
    st64 ap j 0
  end
  ret 1
endfn

fn aw_app_name0 a:i64 -> i64
  ap = static AG_APPS
  i = sub a 1
  b = shl i 2
  v = ld64 ap b
  ret v
endfn

; recommend a sandbox profile from the requested permissions. Returns 1 strict, 2 network, 3 capture or audio.
fn aw_sandbox a:i64 -> i64
  call ao_msg M_R_PERMS
  call ao_hex a 1
  call ao_nl
  cap = and a 12
  if ne cap 0
    call ao_msg M_R_PROF_CAP
    call ao_nl
    ret 3
  end
  nt = and a 2
  if ne nt 0
    call ao_msg M_R_PROF_NET
    call ao_nl
    ret 2
  end
  call ao_msg M_R_PROF_NONE
  call ao_nl
  ret 1
endfn

; ---------------------------------------------------------------- TOWN CRIER
; AG_HIST: 16 entries x 4 words: 0 message id, 1 tick, 2 shown (1 toast shown, 0 held back), 3 severity
fn ah_dnd_set v:i64
  call ag_s AGS_DND v
  if eq v 0
    ; Do Not Disturb off: whatever was held back is shown now
    h = static AG_HIST
    n = call ag_g AGS_HISTN
    if gt n 16
      n = 16
    end
    for i 0 n
      b = shl i 2
      j = add b 2
      sh = ld64 h j
      if eq sh 0
        st64 h j 1
        t = call ag_g AGS_TOASTS
        t = add t 1
        call ag_s AGS_TOASTS t
      end
    end
  end
endfn

fn ah_notify msg:i64 sev:i64 -> i64
  h = static AG_HIST
  n = call ag_g AGS_HISTN
  i = urem n 16
  b = shl i 2
  st64 h b msg
  j = add b 1
  tk = call ag_g AGS_TICK
  st64 h j tk
  j = add b 3
  st64 h j sev
  n = add n 1
  call ag_s AGS_HISTN n
  dnd = call ag_g AGS_DND
  j = add b 2
  if ne dnd 0
    st64 h j 0
    call ao_msg M_R_HELD
    call ao_msg msg
    call ao_nl
    ret 0
  end
  st64 h j 1
  t = call ag_g AGS_TOASTS
  t = add t 1
  call ag_s AGS_TOASTS t
  call ao_msg M_R_TOAST
  call ao_msg msg
  call ao_nl
  ret 1
endfn

fn ah_toasts -> i64
  v = call ag_g AGS_TOASTS
  ret v
endfn

fn ah_history -> i64
  v = call ag_g AGS_HISTN
  ret v
endfn

; the brief: what the agents did (from the ledger), failed services, crashed drivers. It is also stored in AG_BRIEF (first 1000 bytes).
fn ah_summarise -> i64
  runs = call ag_led_tally LV_RUN 0
  den = call ag_led_tally LV_DENY 0
  ask = call ag_led_tally LV_ASK 0
  flt = call ag_led_tally LV_FAULT 0
  sf = 0
  for i 0 8
    ex = call aw_svc_exists i
    if ne ex 0
      st = call aw_svc_state i
      if eq st 2
        sf = add sf 1
      end
    end
  end
  dc = 0
  for i 0 8
    c = call akd_crashes i
    if gt c 0
      dc = add dc 1
    end
  end
  call ao_msg M_R_BRIEF
  call ao_dec runs
  call ao_msg M_R_ACTIONS
  call ao_dec den
  call ao_msg M_R_DENIED
  call ao_dec ask
  call ao_msg M_R_ASKED
  call ao_dec flt
  call ao_msg M_R_FAULTS
  call ao_dec sf
  call ao_msg M_R_DRVCRASH
  call ao_dec dc
  call ao_nl
  n = call ag_out_len
  if gt n 1000
    n = 1000
  end
  o = static AG_OUT
  b = static AG_BRIEF
  for i 0 n
    c = ld8 o i
    st8 b i c
  end
  call ag_s AGS_BRIEFN n
  ret runs
endfn

fn ah_brief_len -> i64
  v = call ag_g AGS_BRIEFN
  ret v
endfn
