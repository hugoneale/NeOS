; The Bedrock agents in the desktop image (ai/agent*.p), and the calls the Task Manager's Agents tab makes.
;   feed      every shell tick the new bytes of the kernel's log ring go into Quack's ring (ag_klog_put): a NEOS-PANIC bundle
;             the kernel printed is what Quack's `repro` tool parses
;   ask       a request in words goes to the language model with the list of that agent's tools; the model answers with one
;             tool, and that call goes through the harness like any other (agx_ask, then agx_tick when the answer is whole)
;   run       the fixed steps of each agent (the scripted brain). They run when the build has no language model, when the model
;             is busy, and when its answer names no tool of that agent
;   approve   a tool that needs the user parks the call; the tab shows Allow and Deny, `agx_approve` answers and resumes the script
;   report    AG_OUT, the text the last tool wrote
; shell/agentui_stub.p has the same functions for the builds that do not carry the agents (simulator, stand-alone NeBoot).
static AGU 256
static AGX 2048
; AGU words: 0 started, 1 log bytes already fed, 2 agent whose script is parked, 3 last run result, 4 last logged Reflex state, 5 a bit for each paused agent
;            6 agent (index + 1) the model is choosing a tool for, 0 none   7 who chose the tools of the last task: 0 nobody yet,
;            1 the model, 2 the fixed steps (no model in the build, or it was busy), 3 the fixed steps (the model's answer named no tool)
;            8 the tool the model chose last, 9 its number   10 tasks the model chose a tool for, 11 tasks the fixed steps ran
;            12 shell ticks the model took for its last answer   13 set when a task's log line is still to be written
;            14 the task that waits for its process, 15 tasks run in processes, 16 how the last process ended, 17 the test's fault
;            18 the task under way is a step of the circuit that runs   19 the router asked which circuit (the request is kept in
;            AGX from byte 1024, word 20 its length)   21 requests the router placed, 22 requests it asked back

fn agx_start
  u = static AGU
  s = ld64 u 0
  if ne s 0
    ret
  end
  st64 u 0 1
  call ag_init
  call bridge_init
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

; what the language model did, one line in the kernel log each time it finishes (lower case without 'k', as for agx_reflex):
;   "alm g h t n p a ms"   an agent's request: agent 0..4, h who chose (1 the model, 3 the fixed steps: no tool named), tool id,
;                          its number, tokens read, tokens written, milliseconds
;   "vlm p a ms"           an answer of VEGA: tokens read, tokens written, milliseconds
; Called from pst_tick with agx_reflex. The tests read the times from these lines.
fn agx_lmlog !hw
  u = static AGU
  w = ld64 u 13
  if ne w 0
    st64 u 13 0
    call putc 97
    call putc 108
    call putc 109
    call putc 32
    w = sub w 1
    call kdec w
    call putc 32
    v = ld64 u 7
    call kdec v
    call putc 32
    t = 0
    a = 0
    if eq v 1
      t = ld64 u 8
      a = ld64 u 9
    end
    call kdec t
    call putc 32
    call kdec a
    call putc 32
    v = call aglm_prompt_tokens
    call kdec v
    call putc 32
    v = call aglm_answer_tokens
    call kdec v
    call putc 32
    v = call aglm_ms
    call kdec v
    call putc 10
  end
  f = call vg_get 22
  if ne f 0
    call vg_set 22 0
    call putc 118
    call putc 108
    call putc 109
    call putc 32
    v = call vg_get 4
    call kdec v
    call putc 32
    v = call vg_get 6
    call kdec v
    call putc 32
    v = call vg_get 21
    call kdec v
    call putc 10
  end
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
  call agx_think
  call agc_pump
endfn

; the model's side of a request, once a shell tick: when its line is whole the tool it names is run through the harness.
; The harness decides as for any call: the mandate, the question to the user, the ledger, the one switch.
fn agx_think
  u = static AGU
  w = ld64 u 6
  if eq w 0
    ret
  end
  x = ld64 u 14
  if ne x 0
    ; a task waits for its process: the desktop runs it this round
    ret
  end
  k = ld64 u 12
  k = add k 1
  st64 u 12 k
  d = call aglm_poll
  if eq d 0
    ret
  end
  st64 u 6 0
  st64 u 13 w
  i = sub w 1
  id = add i 2
  z = call agx_paused i
  if ne z 0
    ; paused while the model was working: nothing runs
    st64 u 3 9
    ret
  end
  st = call ag_state id
  if eq st 0
    r = call ag_wake id
  end
  call ag_task_begin id
  tool = call aglm_finish id
  if eq tool 0
    r = call agx_script i 3
    ret
  end
  st64 u 7 1
  st64 u 8 tool
  a = call ag_parsed_arg
  st64 u 9 a
  c = ld64 u 10
  c = add c 1
  st64 u 10 c
  pm = ld64 u 15
  if ne pm 0
    x = or id 768
    st64 u 14 x
    st64 u 6 w
    ret
  end
  r = call ag_run id
  st64 u 3 r
  if eq r 1
    st64 u 2 id
  end
endfn

; a request in words for agent i. 5: the language model is choosing a tool (agx_thinking; the result comes with a later tick).
; Otherwise the fixed steps ran at once and this is their result, as agx_run gives it.
fn agx_ask i:i64 text:buf -> i64
  u = static AGU
  z = call agx_paused i
  if ne z 0
    ret 9
  end
  w = ld64 u 6
  if ne w 0
    ret 3
  end
  pend = call ag_pending
  if ne pend 0
    ; a question is waiting for the user: nothing new starts until it is answered
    ret 1
  end
  cb = call agc_busy
  if ne cb 0
    ; a circuit runs: its steps are all that is done until it has ended
    ret 3
  end
  id = add i 2
  st = call ag_state id
  if eq st 0
    r = call ag_wake id
  end
  st = call ag_state id
  if ne st 2
    ret 9
  end
  ok = call aglm_begin id text
  if eq ok 0
    r = call agx_script i 2
    ret r
  end
  w = add i 1
  st64 u 6 w
  st64 u 12 0
  ret 5
endfn

; the Run button: the agent's own standing request, in words
fn agx_ask_default i:i64 -> i64
  m = static AG_MSG
  x = static AGX
  k = M_Q_QUACK
  if eq i 1
    k = M_Q_GREMLIN
  end
  if eq i 2
    k = M_Q_WRENCH
  end
  if eq i 3
    k = M_Q_HERALD
  end
  if eq i 4
    k = M_Q_KESTREL
  end
  n = call ag_msg k
  for j 0 n
    c = ld8 m j
    st8 x j c
  end
  t = slice x 0 n
  r = call agx_ask i t
  ret r
endfn

; the agent (index + 1) the model is choosing a tool for, or 0
fn agx_thinking -> i64
  u = static AGU
  v = ld64 u 6
  ret v
endfn

; who chose the tools of the last task (AGU word 7), the tool and its number, and the two counts
fn agx_how -> i64
  u = static AGU
  v = ld64 u 7
  ret v
endfn

fn agx_chosen dst:buf -> i64
  u = static AGU
  t = ld64 u 8
  if eq t 0
    ret 0
  end
  k = call agt t AGT_NAME
  n = call ag_msg k
  m = static AG_MSG
  for j 0 n
    c = ld8 m j
    st8 dst j c
  end
  ret n
endfn

fn agx_chosen_arg -> i64
  u = static AGU
  v = ld64 u 9
  ret v
endfn

fn agx_by_model -> i64
  u = static AGU
  v = ld64 u 10
  ret v
endfn

fn agx_by_script -> i64
  u = static AGU
  v = ld64 u 11
  ret v
endfn

fn agx_think_ticks -> i64
  u = static AGU
  v = ld64 u 12
  ret v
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

; run agent i's fixed steps. 0 finished, 1 waiting for the user, anything else: it was stopped (see the report)
fn agx_run i:i64 -> i64
  u = static AGU
  w = ld64 u 6
  if ne w 0
    ret 3
  end
  r = call agx_script i 2
  ret r
endfn

; how: why the fixed steps run (AGU word 7: 2 no model, 3 the model's answer named no tool)
fn agx_script i:i64 how:i64 -> i64
  z = call agx_paused i
  if ne z 0
    ret 9
  end
  cb = call agc_busy
  if ne cb 0
    ret 3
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
  u = static AGU
  st64 u 7 how
  c = ld64 u 11
  c = add c 1
  st64 u 11 c
  pm = ld64 u 15
  if ne pm 0
    ; the task runs in a process of the agent's own (shell/agentproc.p); the result comes with a later tick, as with a model
    x = or id 512
    st64 u 14 x
    w = add i 1
    st64 u 6 w
    ret 5
  end
  r = call agx_inplace id 0
  st64 u 3 r
  if eq r 1
    st64 u 2 id
  end
  ret r
endfn

; where there are no processes (the simulator, the agents as a Linux program, a start without a drive) the task runs in place.
; The steps are the ones prog/agent.p holds. mode 0: the agent's own steps; otherwise the script goes on as it stands
fn agx_inplace id:i64 mode:i64 -> i64
  if eq mode 0
    if eq id 2
      call ag_script_add TL_JOURNAL 4 0
      call ag_script_add TL_REPRO 0 0
    end
    if eq id 3
      call ag_script_add TL_TESTRUN 0 0
    end
    if eq id 4
      call ag_script_add TL_SVCSTAT -1 0
    end
    if eq id 5
      call ag_script_add TL_SUMMARISE 0 0
    end
    if eq id 6
      call ag_script_add TL_DIAGNOSE 1 0
    end
  end
  r = call ag_run id
  ret r
endfn

; ---- the bridge to the agent's process (shell/agentproc.p, the NeOS image only)
; the desktop says once that it runs agents' tasks in processes
fn agx_proc_on
  u = static AGU
  st64 u 15 1
endfn

; the task that waits for its process: the agent, with 256 times (mode + 2) on top; 0 when none. Reading takes it
fn agx_proc_want -> i64
  u = static AGU
  x = ld64 u 14
  st64 u 14 0
  ret x
endfn

; the process has ended with result r (as ag_run gives it)
fn agx_proc_done id:i64 r:i64 last:i64
  u = static AGU
  st64 u 6 0
  st64 u 3 r
  st64 u 16 last
  if eq r 1
    st64 u 2 id
  end
  cf = ld64 u 18
  if ne cf 0
    ; it was a step of the circuit: the harness has noted what ran; a process that failed or was stopped ends the circuit
    st64 u 18 0
    if ne last 0
      call ac_abort ACW_PROC
    else
      call ac_settle r
    end
  end
endfn

; how the process of the last task ended: 0 well, 1 it failed, 2 it ran on too long, 3 it asked too often
fn agx_proc_last -> i64
  u = static AGU
  r = ld64 u 16
  ret r
endfn

; the result of the last task (as agx_run gives it)
fn agx_last -> i64
  u = static AGU
  r = ld64 u 3
  ret r
endfn

; for the test of a misbehaving agent (the Terminal's `agent`): the next task's process fails (2), runs on (3) or keeps asking (4)
fn agx_fault m:i64
  u = static AGU
  st64 u 17 m
endfn

fn agx_fault_take -> i64
  u = static AGU
  m = ld64 u 17
  st64 u 17 0
  ret m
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
    pm = ld64 u 15
    if ne pm 0
      ; the parked task goes on in a new process, from the step after the one that was answered
      x = or id 256
      st64 u 14 x
      w = sub id 1
      st64 u 6 w
      ret r
    end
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

; the tool the waiting question is about (a TL_ number), or 0
fn agx_pend_tool -> i64
  r = call ag_pending
  if eq r 0
    ret 0
  end
  p = static AG_PEND
  r = ld64 p 1
  ret r
endfn

; field f of ledger entry k, for the Hive panel's record: 2 agent, 3 tool, 4 verdict, 5 argument
fn agx_led k:i64 f:i64 -> i64
  r = call ag_led_get k f
  ret r
endfn

; ---------------------------------------------------------------- circuits and the Coordinator's router (ai/circuit.p)
; A circuit is started by the user: by hand (agc_start), or by a request in words that the router's rules place (agc_ask). When
; the rules are not sure nothing starts and the user is asked which circuit was meant (agc_asked, agc_pick). Every step is one
; task of its agent, run like any other: in a process of the agent's own where there are processes, through the harness always.
fn agc_count -> i64
  n = call ac_count
  ret n
endfn

; 1 while a circuit runs or waits (for the user at a gate, or for the model's words)
fn agc_busy -> i64
  st = call ac_state
  if eq st 0
    ret 0
  end
  if ge st ACT_DONE
    ret 0
  end
  ret 1
endfn

fn agc_ok c:i64 -> i64
  n = call ac_count
  if lt c 0
    ret 0
  end
  if ge c n
    ret 0
  end
  ret 1
endfn

fn agc_name c:i64 dst:buf -> i64
  ok = call agc_ok c
  if eq ok 0
    ret 0
  end
  n = call ac_name c dst
  ret n
endfn

fn agc_title c:i64 dst:buf -> i64
  ok = call agc_ok c
  if eq ok 0
    ret 0
  end
  n = call ac_title c dst
  ret n
endfn

; how many steps circuit c has; 0 for one that was refused at start
fn agc_steps c:i64 -> i64
  ok = call agc_ok c
  if eq ok 0
    ret 0
  end
  n = call ac_steps c
  ret n
endfn

; step i of circuit c: what 0 the agent (0 to 4, as the Agents tab numbers them), 1 the tool, 2 the kind (3: words from the
; model), 3 whether the user is asked before it
fn agc_step c:i64 i:i64 what:i64 -> i64
  n = call agc_steps c
  if lt i 0
    ret 0
  end
  if ge i n
    ret 0
  end
  v = call ac_step c i what
  if eq what 0
    v = sub v 2
  end
  ret v
endfn

; the name of the tool of step i, into dst; 0 for a step of words
fn agc_step_tool c:i64 i:i64 dst:buf -> i64
  t = call agc_step c i 1
  if eq t 0
    ret 0
  end
  k = call agt t AGT_NAME
  n = call ag_msg k
  m = static AG_MSG
  cap = len dst
  if gt n cap
    n = cap
  end
  for j 0 n
    x = ld8 m j
    st8 dst j x
  end
  ret n
endfn

; the circuit that runs or ran last (index + 1, 0 none); its state (1 running, 2 waiting for the user, 3 waiting for the
; model's words, 4 finished, 5 stopped); the step it is at; why it stopped; how step i stands
fn agc_active -> i64
  v = call ac_active
  ret v
endfn

fn agc_state -> i64
  v = call ac_state
  if eq v ACT_MODEL
    ; a message for the online service that waits for Allow is a question to the user like a gate
    b = call bridge_state
    if eq b 1
      ret ACT_USER
    end
  end
  ret v
endfn

fn agc_cursor -> i64
  v = call ac_cursor
  ret v
endfn

fn agc_why -> i64
  v = call ac_why
  ret v
endfn

fn agc_step_state i:i64 -> i64
  if lt i 0
    ret 0
  end
  if ge i AC_MAXS
    ret 0
  end
  v = call ac_step_state i
  ret v
endfn

; start circuit c by hand. 0 started; 1 no such circuit, 2 another job or a question is open, 6 all agents are paused
fn agc_start c:i64 -> i64
  u = static AGU
  w = ld64 u 6
  if ne w 0
    ret 2
  end
  st64 u 19 0
  ; started by hand: no request in words belongs to it
  x = static AGX
  t = slice x 1024 0
  call ac_request t
  r = call ac_begin c ACH_HAND
  ret r
endfn

; a request in words. Above 0: the rules chose that circuit (index + 1) and it has started. 0: the rules are not sure, nothing
; has started, and agc_best and agc_second name the nearest circuits to offer (agc_pick starts the one the user means).
; Below 0: the circuit was chosen but could not start (minus the reason, as agc_start gives it)
fn agc_ask text:buf -> i64
  u = static AGU
  w = ld64 u 6
  if ne w 0
    ret -2
  end
  x = static AGX
  n = len text
  if gt n 100
    n = 100
  end
  for j 0 n
    c = ld8 text j
    q = add 1024 j
    st8 x q c
  end
  st64 u 20 n
  t = slice x 1024 n
  call ac_request t
  r = call ar_route t
  if eq r 0
    call ar_note_asked
    st64 u 19 1
    call agc_mark 63
    v = ld64 u 22
    v = add v 1
    st64 u 22 v
    ret 0
  end
  st64 u 19 0
  c = sub r 1
  e = call ac_begin c ACH_RULE
  if ne e 0
    r = sub 0 e
    ret r
  end
  v = ld64 u 21
  v = add v 1
  st64 u 21 v
  ret r
endfn

; which circuit the rules would choose for a request (index + 1), 0 when they are not sure. Nothing starts and nothing is written
; down: the search in Start only names the job (shell/smart.p). While the router's own question is open its answer is left alone
fn agc_guess text:buf -> i64
  v = call agc_asked
  if ne v 0
    ret 0
  end
  r = call ar_route text
  ret r
endfn

; 1 while the router's question "which circuit did you mean" is open; the two nearest circuits (-1: none)
fn agc_asked -> i64
  u = static AGU
  v = ld64 u 19
  ret v
endfn

fn agc_best -> i64
  v = call ar_best
  ret v
endfn

fn agc_second -> i64
  v = call ar_second
  ret v
endfn

; the user's answer to the router's question: circuit c was meant (as agc_start answers), or with c below 0 none of them
fn agc_pick c:i64 -> i64
  u = static AGU
  a = ld64 u 19
  if eq a 0
    ret 1
  end
  st64 u 19 0
  if lt c 0
    ret 0
  end
  w = ld64 u 6
  if ne w 0
    ret 2
  end
  x = static AGX
  n = ld64 u 20
  t = slice x 1024 n
  call ac_request t
  r = call ac_begin c ACH_ASKED
  ret r
endfn

; the same for a program, which sends no numbers below 0: the circuit's number + 1, or 0 for none of them
fn agc_pick1 c1:i64 -> i64
  c = sub c1 1
  r = call agc_pick c
  ret r
endfn

; the user stops the circuit that runs. One that waits at a gate is stopped by the user's no (agx_approve 0)
fn agc_stop
  call ac_abort ACW_CANCEL
endfn

; the circuit's report: up to max bytes from byte off, into dst. Returns how many; agc_report_len is the whole length
fn agc_report dst:buf max:i64 off:i64 -> i64
  n = call ac_out_len
  if lt off 0
    ret 0
  end
  if lt max 0
    ret 0
  end
  if ge off n
    ret 0
  end
  m = sub n off
  if gt m max
    m = max
  end
  cap = len dst
  if gt m cap
    m = cap
  end
  o = static AC_OUT
  for j 0 m
    q = add off j
    c = ld8 o q
    st8 dst j c
  end
  ret m
endfn

fn agc_report_len -> i64
  n = call ac_out_len
  ret n
endfn

; jobs since start; requests the router placed and asked back; model calls and their milliseconds in all jobs
fn agc_jobs -> i64
  v = call ac_jobs
  ret v
endfn

fn agc_routed which:i64 -> i64
  u = static AGU
  k = add 21 which
  v = ld64 u k
  ret v
endfn

fn agc_model_calls -> i64
  v = call ac_model_calls 1
  ret v
endfn

fn agc_model_ms -> i64
  v = call ac_model_ms 1
  ret v
endfn

; once a shell tick: the circuit's next step, when nothing else is under way
; marks for the tests that drive the booted system: a circuit's state when it changes (its digit) and '?' when the router
; asks back. They wait here, eight at most, until the system's tick writes them to the debug console
fn agc_mark c:i64
  u = static AGU
  w = ld64 u 24
  w = shl w 8
  w = or w c
  st64 u 24 w
endfn

; the marks that wait, oldest in the highest byte, and none wait after this
fn agc_marks -> i64
  u = static AGU
  w = ld64 u 24
  st64 u 24 0
  ret w
endfn

; a `say` step waits for the online AI service (ai/bridge.p; bst its state). An answer: its words join the report as a
; model's. Refused by the user, or failed: the step is passed over, and the report says which
fn agc_online bst:i64
  if ult bst 4
    ret
  end
  x = static AGX
  t = slice x 0 1024
  n = 0
  if eq bst 4
    n = call bridge_take t 1000
  end
  call bridge_note
  if eq n 0
    call ac_say_none
    call agc_mark 110
  else
    t = slice x 0 n
    tin = call bridge_tokens 0
    tout = call bridge_tokens 1
    ms = call bridge_ms
    call ac_say_done t tin tout ms
    call agc_mark 97
  end
  call bridge_clear
endfn

fn agc_pump
  u = static AGU
  st = call ac_state
  x = static AGX
  w = ld64 u 23
  if ne w st
    if eq st ACT_RUN
      if ne w ACT_MODEL
        if ne w ACT_USER
          call bridge_forget
        end
      end
    end
    st64 u 23 st
    w = add 48 st
    call agc_mark w
  end
  if eq st ACT_MODEL
    bst = call bridge_state
    if ne bst 0
      call agc_online bst
      ret
    end
    d = call aglm_say_poll
    if ne d 0
      t = slice x 0 1024
      n = call aglm_answer t 1024
      t = slice x 0 n
      tin = call aglm_prompt_tokens
      tout = call aglm_answer_tokens
      ms = call aglm_ms
      call ac_say_done t tin tout ms
    end
    ret
  end
  ; no step waits for words: a message for the online service that still waits is withdrawn
  call bridge_drop
  if ne st ACT_RUN
    ret
  end
  w = ld64 u 6
  if ne w 0
    ret
  end
  w = ld64 u 14
  if ne w 0
    ret
  end
  ag = call ac_prepare
  if eq ag 0
    ret
  end
  if lt ag 0
    ; a step of words: the report of the step before goes to the model. Without one the step is passed over
    id = sub 0 ag
    t = slice x 0 1024
    n = call agx_report t 1024
    t = slice x 0 n
    ok = call aglm_say_begin id t
    if eq ok 0
      ; no model of NeOS's own took it. With the bridge on, the words are put before the user as a message for the online
      ; service (ai/bridge.p): it waits for their Allow, and the step waits with it
      ok = call bridge_offer id t
      if eq ok 0
        call ac_say_none
      else
        call agc_mark 115
      end
    end
    ret
  end
  i = sub ag 2
  z = call agx_paused i
  if ne z 0
    call ac_abort ACW_WAKE
    ret
  end
  st64 u 7 4
  pm = ld64 u 15
  if ne pm 0
    ; the step runs in a process of the agent's own: it takes the one call from the task and asks the harness for it
    w = or ag 768
    st64 u 14 w
    w = sub ag 1
    st64 u 6 w
    st64 u 18 1
    ret
  end
  r = call ag_run ag
  st64 u 3 r
  if eq r 1
    st64 u 2 ag
  end
  call ac_settle r
endfn
