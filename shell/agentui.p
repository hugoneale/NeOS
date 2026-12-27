; The Bedrock agents in the desktop image (ai/agent*.p), and the calls the Task Manager's Agents tab makes.
;   feed      every shell tick the new bytes of the kernel's log ring go into Quack's ring (ag_klog_put): a NEOS-PANIC bundle
;             the kernel printed is what Quack's `repro` tool parses
;   run       one button per agent runs a short script of that agent's tools (the scripted brain: no language model needed)
;   approve   a tool that needs the user parks the call; the tab shows Allow and Deny, `agx_approve` answers and resumes the script
;   report    AG_OUT, the text the last tool wrote
; shell/agentui_stub.p has the same functions for the builds that do not carry the agents (simulator, stand-alone NeBoot).
static AGU 64
static AGX 2048
; AGU words: 0 started, 1 log bytes already fed, 2 agent whose script is parked, 3 last run result, 4 last logged Reflex state, 5 a bit for each paused agent

fn agx_start
  u = static AGU
  s = ld64 u 0
  if ne s 0
    ret
  end
  st64 u 0 1
  call ag_init
  call aq_klog_clear
  t = call klog_total
  st64 u 1 0
endfn

; 1 when the agents are in this build
fn agx_have -> i64
  ret 1
endfn

; the Reflex Engine's decisions, one line in the kernel log each time one changes:
;   "rfx w s p a"   w workload (0 interactive, 1 batch, 2 idle), s time slice in ms, p prefetch depth, a anomaly level
; Called from pst_tick (shell/persist.p), the shell tick that may touch hardware. Lower case without 'k' on purpose: the boot tests count marker letters on the same debug console.
fn agx_reflex !hw
  u = static AGU
  w = call rx_get 0
  s = call rx_get 3
  p = call rx_get 4
  a = call rx_get 1
  now = shl w 8
  now = or now s
  now = shl now 8
  now = or now p
  now = shl now 8
  now = or now a
  now = add now 1
  was = ld64 u 4
  if eq now was
    ret
  end
  st64 u 4 now
  call putc 114
  call putc 102
  call putc 120
  call putc 32
  call kdec w
  call putc 32
  call kdec s
  call putc 32
  call kdec p
  call putc 32
  call kdec a
  call putc 10
endfn

fn agx_tick
  u = static AGU
  s = ld64 u 0
  if eq s 0
    ret
  end
  t = call klog_total
  f = ld64 u 1
  d = sub t f
  if ugt d 8192
    f = sub t 8192
  end
  n = 0
  while ult f t
    if ugt n 512
      break
    end
    c = call klog_byte f
    call ag_klog_put c
    f = add f 1
    n = add n 1
  end
  st64 u 1 f
  call ag_tick
endfn

fn agx_count -> i64
  ret 5
endfn

; agent number i (0..4) -> its id in the harness
fn agx_id i:i64 -> i64
  r = add i 2
  ret r
endfn

fn agx_name i:i64 dst:buf -> i64
  m = static AG_MSG
  k = M_N_QUACK
  if eq i 1
    k = M_N_GREMLIN
  end
  if eq i 2
    k = M_N_WRENCH
  end
  if eq i 3
    k = M_N_HERALD
  end
  if eq i 4
    k = M_N_KESTREL
  end
  n = call ag_msg k
  for j 0 n
    c = ld8 m j
    st8 dst j c
  end
  ret n
endfn

; 0 asleep, 2 awake and idle, 4 waiting for the user
fn agx_state i:i64 -> i64
  id = add i 2
  r = call ag_state id
  ret r
endfn

fn agx_mandate i:i64 -> i64
  id = add i 2
  r = call aga id AGA_MAND
  ret r
endfn

fn agx_done i:i64 -> i64
  id = add i 2
  r = call aga id AGA_DONE
  ret r
endfn

; a paused agent takes no work until it is let go on. What it had asked the user stays open
fn agx_paused i:i64 -> i64
  u = static AGU
  v = ld64 u 5
  v = shr v i
  v = and v 1
  ret v
endfn

fn agx_pause i:i64 on:i64
  u = static AGU
  v = ld64 u 5
  b = shl 1 i
  v = or v b
  if eq on 0
    v = xor v b
  end
  st64 u 5 v
  ; every agent paused is the one switch of docs/RULES.md: the harness itself then refuses every wake, call and approval,
  ; whoever asks (this tab, VEGA or a language model). One agent let go on turns it off again
  n = call agx_count
  all = shl 1 n
  all = sub all 1
  v = and v all
  on2 = 0
  if eq v all
    on2 = 1
  end
  call ag_stop_all on2
endfn

fn agx_pause_all on:i64
  n = call agx_count
  for i 0 n
    call agx_pause i on
  end
endfn

; run agent i's canned task. 0 finished, 1 waiting for the user, anything else: it was stopped (see the report)
fn agx_run i:i64 -> i64
  z = call agx_paused i
  if ne z 0
    ret 9
  end
  id = add i 2
  st = call ag_state id
  if eq st 0
    w = call ag_wake id
  end
  st = call ag_state id
  if ne st 2
    ret 9
  end
  call ag_task_begin id
  if eq i 0
    call ag_script_add TL_JOURNAL 4 0
    call ag_script_add TL_REPRO 0 0
  end
  if eq i 1
    call ag_script_add TL_TESTRUN 0 0
  end
  if eq i 2
    call ag_script_add TL_SVCSTAT -1 0
  end
  if eq i 3
    call ag_script_add TL_SUMMARISE 0 0
  end
  if eq i 4
    call ag_script_add TL_DIAGNOSE 1 0
  end
  r = call ag_run id
  u = static AGU
  st64 u 3 r
  if eq r 1
    st64 u 2 id
  end
  ret r
endfn

; the agent id with a question waiting, or 0
fn agx_pending -> i64
  r = call ag_pending
  ret r
endfn

; the user's answer; the parked script goes on
fn agx_approve yes:i64 -> i64
  u = static AGU
  id = ld64 u 2
  r = call ag_approve yes
  if ne id 0
    st64 u 2 0
    r2 = call ag_run id
    st64 u 3 r2
    if eq r2 1
      st64 u 2 id
    end
  end
  ret r
endfn

; copy up to max bytes of the last tool's report into dst; returns the length
fn agx_report dst:buf max:i64 -> i64
  n = call ag_out_len
  if ugt n max
    n = max
  end
  o = static AG_OUT
  for j 0 n
    c = ld8 o j
    st8 dst j c
  end
  ret n
endfn

fn agx_ledger -> i64
  r = call ag_led_count
  ret r
endfn

; 0 when the hash chain of the ledger is intact, else the entry (1-based) where it breaks
fn agx_verify -> i64
  r = call ag_led_verify
  ret r
endfn
