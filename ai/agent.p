; The agent harness: the one framework every Bedrock and Hive specialist runs on (design document 2.4, prompt pack G10).
; Pure P-Type, integer only, no hardware access, so the same file builds into the shell simulator, the Bedrock image and the tests.
;
;   registry   tools are a table in the code (ag_init): a tool has a level and flags. An agent has an identity in the code and nothing
;              else: its mandate, its budgets and the tools it may call come from its manifest (ai/manifests, read by ai/circuit.p).
;              An agent without a manifest cannot wake, and a tool its manifest does not list is refused
;   circuits   while a circuit runs (ai/circuit.p) only its current step can be called, and a gate in it always asks the user
;   lifecycle  dormant -> active -> (waiting for the user) -> dormant; an active agent holds memory from a shared pool; idle agents go to sleep
;   switch     one switch stops every agent (ag_stop_all): while it is on no agent wakes, no tool runs and no approval is taken
;   policy     a tool call is checked against the agent's mandate: run, ask the user, or deny (ag_verdict)
;   ledger     every wake, call, question, answer, denial and fault is appended to a hash-chained log (ag_led_add / ag_led_verify)
;   loop       an agent works through a script of tool calls; the script comes from a scripted brain (tests) or from a language model
;              (ai/agent_lm.p builds the prompt with ag_prompt and turns the answer into a call with ag_parse_action)
;
; A model can only choose between tools. It never writes memory, files or the drive itself.
; Needs: build/agenttexts.p (tools/genagents.py) and boot/crypto.p (sha_buf, DIG) in the same build.

; ---- mandate levels: 2 reads and reports, 3 changes its own staging area, 4 changes the system
; ---- a tool needs level L; an agent with mandate M runs it when L <= M, asks the user when L = M + 1, and is refused above that
; ---- tool flags: 1 always ask the user
const AGS_LCOUNT 0
const AGS_TICK 1
const AGS_MEMUSED 2
const AGS_MEMPOOL 3
const AGS_DND 4
const AGS_OUTN 5
const AGS_RES 6
const AGS_SCRN 7
const AGS_SCRC 8
const AGS_GATE 9
const AGS_DRAFTN 10
const AGS_STAGEDN 11
const AGS_DHASH 12
const AGS_TOASTS 13
const AGS_HISTN 14
const AGS_SEED 15
const AGS_FAULT 16
const AGS_PANIC 17
const AGS_PA 18
const AGS_PB 19
const AGS_PAG 20
const AGS_PTL 21
const AGS_SEEDED 22
const AGS_BUNDLEN 23
const AGS_NAPPS 24
const AGS_KN 25
const AGS_KW 26
const AGS_LASTV 27
const AGS_TV 28
const AGS_TE 29
const AGS_EL 30
const AGS_EK 31
const AGS_FZ 32
const AGS_BRIEFN 33
const AGS_STOP 34
const AGS_PN 35
const AGS_PB2 36
const AGS_BYLM 37
; the sequence number of this run's first entry (the entries kept from the runs before come first)
const AGS_LBASE 38

const AGA_STATE 0
const AGA_MAND 1
const AGA_NAME 2
const AGA_PANIC 3
const AGA_STEPS 4
const AGA_USED 5
const AGA_IDLE 6
const AGA_IDLEMAX 7
const AGA_DONE 8
const AGA_FAIL 9
const AGA_MEM 10
const AGA_TOOLS 11
const AGA_KEY 12

const AGT_LEVEL 1
const AGT_FLAGS 2
const AGT_NAME 3
const AGT_DESC 4
const AGT_CALLS 5

; ledger verdicts
const LV_WAKE 1
const LV_SLEEP 2
const LV_RUN 3
const LV_DENY 4
const LV_ASK 5
const LV_APPROVED 6
const LV_REFUSED 7
const LV_OK 8
const LV_FAULT 9
const LV_BUDGET 10
const LV_NOTACTIVE 11
const LV_STOPPED 12
const LV_CIRC 13

; ag_call statuses
const AGR_OK 0
const AGR_ASK 1
const AGR_DENIED 2
const AGR_NOTACTIVE 3
const AGR_NOTOWNER 4
const AGR_LEDGERFULL 5
const AGR_FAULT 6
const AGR_BUDGET 8
const AGR_STOPPED 9
const AGR_NOTINCIRC 10

; tool ids
const TL_ECHO 1
const TL_CRASH 2
const TL_DANGER 3
const TL_JOURNAL 4
const TL_REPRO 5
const TL_BISECT 6
const TL_TESTRUN 7
const TL_FUZZ 8
const TL_GATE 9
const TL_SVCSTAT 10
const TL_SVCRESTART 11
const TL_PKGINSTALL 12
const TL_PKGREMOVE 13
const TL_SANDBOX 14
const TL_NOTIFY 15
const TL_SUMMARISE 16
const TL_DIAGNOSE 17
const TL_DRAFT 18
const TL_STAGE 19
const TL_MODPROBE 20

; agent ids
const AG_ECHO 1
const AG_QUACK 2
const AG_GREMLIN 3
const AG_WRENCH 4
const AG_HERALD 5
const AG_KESTREL 6

const LED_MAX 1024

static AG_ST 512
static AG_NUM 32
static AG_TAB 1024
static AG_TL 2048
static AG_LED 65536
static AG_HEAD 32
; the hash the first entry of this run links back to: zeros, or the head of the ledger kept from the runs before
static AG_BASE 32
static AG_TMP 32
static AG_OUT 8192
static AG_SCR 768
static AG_PEND 64
static AG_PAT 128

fn ag_g k:i64 -> i64
  s = static AG_ST
  v = ld64 s k
  ret v
endfn

fn ag_s k:i64 v:i64
  s = static AG_ST
  st64 s k v
endfn

fn aga id:i64 k:i64 -> i64
  t = static AG_TAB
  i = shl id 4
  i = add i k
  v = ld64 t i
  ret v
endfn

fn aga_set id:i64 k:i64 v:i64
  t = static AG_TAB
  i = shl id 4
  i = add i k
  st64 t i v
endfn

fn agt t:i64 k:i64 -> i64
  b = static AG_TL
  i = shl t 3
  i = add i k
  v = ld64 b i
  ret v
endfn

fn agt_set t:i64 k:i64 v:i64
  b = static AG_TL
  i = shl t 3
  i = add i k
  st64 b i v
endfn

; ---------------------------------------------------------------- report text (AG_OUT)
fn ao_reset
  call ag_s AGS_OUTN 0
endfn

fn ao_c c:i64
  n = call ag_g AGS_OUTN
  if lt n 8190
    o = static AG_OUT
    st8 o n c
    n = add n 1
    call ag_s AGS_OUTN n
  end
endfn

fn ao_msg k:i64
  n = call ag_msg k
  m = static AG_MSG
  for i 0 n
    c = ld8 m i
    call ao_c c
  end
endfn

fn ao_nl
  call ao_c 10
endfn

fn ao_dec v:i64
  x = v
  if lt x 0
    call ao_c 45
    x = sub 0 x
  end
  if eq x 0
    call ao_c 48
    ret
  end
  t = static AG_NUM
  k = 0
  while ne x 0
    d = urem x 10
    st8 t k d
    x = udiv x 10
    k = add k 1
  end
  while gt k 0
    k = sub k 1
    d = ld8 t k
    d = add d 48
    call ao_c d
  end
endfn

fn ao_hex v:i64 nd:i64
  k = nd
  while gt k 0
    k = sub k 1
    s = shl k 2
    d = shr v s
    d = and d 15
    if lt d 10
      d = add d 48
    else
      d = add d 87
    end
    call ao_c d
  end
endfn

; a name held in two words (up to 16 ASCII bytes)
fn ao_name w0:i64 w1:i64
  for i 0 8
    s = shl i 3
    c = shr w0 s
    c = and c 255
    if ne c 0
      call ao_c c
    end
  end
  for i 0 8
    s = shl i 3
    c = shr w1 s
    c = and c 255
    if ne c 0
      call ao_c c
    end
  end
endfn

fn ao_str b:buf n:i64
  for i 0 n
    c = ld8 b i
    call ao_c c
  end
endfn

fn ag_out_len -> i64
  v = call ag_g AGS_OUTN
  ret v
endfn

; ---------------------------------------------------------------- the registry
; who an agent is: its name, its panic line and the key a manifest names it by. It has no mandate, no memory and no tools yet
fn ag_ident id:i64 nm:i64 pn:i64 key:i64
  call aga_set id AGA_STATE 0
  call aga_set id AGA_NAME nm
  call aga_set id AGA_PANIC pn
  call aga_set id AGA_KEY key
  call aga_set id AGA_IDLEMAX 3000
endfn

; what an agent may do, from its manifest. The one caller is the manifest reader (ac_commit in ai/circuit.p), once at start;
; an agent that already has a mandate is not given another
fn ag_def id:i64 mand:i64 steps:i64 mem:i64 tools:i64
  was = call aga id AGA_MAND
  if ne was 0
    ret
  end
  call aga_set id AGA_MAND mand
  call aga_set id AGA_STEPS steps
  call aga_set id AGA_MEM mem
  call aga_set id AGA_TOOLS tools
endfn

; 1 when the agent's manifest lists the tool
fn ag_may agent:i64 tool:i64 -> i64
  if lt tool 1
    ret 0
  end
  if gt tool 31
    ret 0
  end
  m = call aga agent AGA_TOOLS
  m = shr m tool
  m = and m 1
  ret m
endfn

fn ag_deft t:i64 level:i64 flags:i64 nm:i64 ds:i64
  call agt_set t AGT_LEVEL level
  call agt_set t AGT_FLAGS flags
  call agt_set t AGT_NAME nm
  call agt_set t AGT_DESC ds
endfn

fn ag_zero b:buf
  n = len b
  for i 0 n
    st8 b i 0
  end
endfn

; sets up the registry. Memory budgets (in the manifests) are in KiB: the pool is the policy of PIT BOSS (the resource manager), not a limit of the model.
fn ag_init
  a = static AG_ST
  call ag_zero a
  a = static AG_TAB
  call ag_zero a
  a = static AG_TL
  call ag_zero a
  a = static AG_HEAD
  call ag_zero a
  a = static AG_BASE
  call ag_zero a
  a = static AG_PEND
  call ag_zero a
  call ag_s AGS_MEMPOOL 320
  call ag_s AGS_SEED 88172645463325252
  call ag_ident AG_ECHO M_N_ECHO M_P_ECHO M_AK_ECHO
  call ag_ident AG_QUACK M_N_QUACK M_P_QUACK M_AK_QUACK
  call ag_ident AG_GREMLIN M_N_GREMLIN M_P_GREMLIN M_AK_GREMLIN
  call ag_ident AG_WRENCH M_N_WRENCH M_P_WRENCH M_AK_WRENCH
  call ag_ident AG_HERALD M_N_HERALD M_P_HERALD M_AK_HERALD
  call ag_ident AG_KESTREL M_N_KESTREL M_P_KESTREL M_AK_KESTREL
  call ag_deft TL_ECHO 2 0 M_T_ECHO M_D_ECHO
  call ag_deft TL_CRASH 2 0 M_T_CRASH M_D_CRASH
  call ag_deft TL_DANGER 4 0 M_T_DANGER M_D_DANGER
  call ag_deft TL_JOURNAL 2 0 M_T_JOURNAL M_D_JOURNAL
  call ag_deft TL_REPRO 2 0 M_T_REPRO M_D_REPRO
  call ag_deft TL_BISECT 2 0 M_T_BISECT M_D_BISECT
  call ag_deft TL_TESTRUN 2 0 M_T_TESTRUN M_D_TESTRUN
  call ag_deft TL_FUZZ 3 0 M_T_FUZZ M_D_FUZZ
  call ag_deft TL_GATE 3 0 M_T_GATE M_D_GATE
  call ag_deft TL_SVCSTAT 2 0 M_T_SVCSTAT M_D_SVCSTAT
  call ag_deft TL_SVCRESTART 3 0 M_T_SVCRESTART M_D_SVCRESTART
  call ag_deft TL_PKGINSTALL 3 1 M_T_PKGINSTALL M_D_PKGINSTALL
  call ag_deft TL_PKGREMOVE 3 1 M_T_PKGREMOVE M_D_PKGREMOVE
  call ag_deft TL_SANDBOX 2 0 M_T_SANDBOX M_D_SANDBOX
  call ag_deft TL_NOTIFY 2 0 M_T_NOTIFY M_D_NOTIFY
  call ag_deft TL_SUMMARISE 2 0 M_T_SUMMARISE M_D_SUMMARISE
  call ag_deft TL_DIAGNOSE 2 0 M_T_DIAGNOSE M_D_DIAGNOSE
  call ag_deft TL_DRAFT 3 0 M_T_DRAFT M_D_DRAFT
  call ag_deft TL_STAGE 3 1 M_T_STAGE M_D_STAGE
  call ag_deft TL_MODPROBE 3 0 M_T_MODPROBE M_D_MODPROBE
  ; the manifests and the circuits (ai/manifests, ai/circuits): who may call what
  call ac_reset
  e = call ac_load
endfn

fn ag_set_pool kib:i64
  call ag_s AGS_MEMPOOL kib
endfn

fn ag_state id:i64 -> i64
  v = call aga id AGA_STATE
  ret v
endfn

fn ag_result -> i64
  v = call ag_g AGS_RES
  ret v
endfn

fn ag_tick_get -> i64
  v = call ag_g AGS_TICK
  ret v
endfn

; ---------------------------------------------------------------- the ledger (hash chain)
; entry, 64 bytes: words 0-3 SHA-256 of the previous entry, 4 sequence, 5 tick, 6 agent<<56 | tool<<48 | verdict<<40 | arg (40 bits), 7 result
; AG_HEAD holds the hash of the newest entry. The chain makes a rewrite of any older entry visible; an attacker who can also rewrite
; AG_HEAD needs the head kept somewhere else (the sealed volume, once the ledger is persisted there).
fn ag_led_hash n:i64
  led = static AG_LED
  off = shl n 6
  s = slice led off 64
  call sha_buf s 64
endfn

fn ag_led_add agent:i64 tool:i64 verdict:i64 a:i64 res:i64 -> i64
  n = call ag_g AGS_LCOUNT
  if ge n LED_MAX
    ret 0
  end
  led = static AG_LED
  hd = static AG_HEAD
  base = shl n 3
  for i 0 4
    x = ld64 hd i
    j = add base i
    st64 led j x
  end
  j = add base 4
  sq = call ag_g AGS_LBASE
  sq = add sq n
  st64 led j sq
  tk = call ag_g AGS_TICK
  j = add base 5
  st64 led j tk
  w = shl agent 56
  t = shl tool 48
  w = or w t
  t = shl verdict 40
  w = or w t
  t = and a 0xffffffffff
  w = or w t
  j = add base 6
  st64 led j w
  j = add base 7
  st64 led j res
  call ag_led_hash n
  d = static DIG
  for i 0 4
    x = ld64 d i
    st64 hd i x
  end
  n = add n 1
  call ag_s AGS_LCOUNT n
  ret 1
endfn

; 0 when the chain is intact; otherwise the 1-based number of the first entry whose back link does not match (the entry before it
; was changed), or count + 1 when the newest entry no longer matches AG_HEAD
fn ag_led_verify -> i64
  n = call ag_g AGS_LCOUNT
  led = static AG_LED
  hd = static AG_HEAD
  pv = static AG_TMP
  d = static DIG
  bs = static AG_BASE
  for i 0 4
    x = ld64 bs i
    st64 pv i x
  end
  for k 0 n
    base = shl k 3
    for i 0 4
      y = ld64 pv i
      j = add base i
      x = ld64 led j
      if ne x y
        r = add k 1
        ret r
      end
    end
    call ag_led_hash k
    for i 0 4
      x = ld64 d i
      st64 pv i x
    end
  end
  for i 0 4
    x = ld64 hd i
    y = ld64 pv i
    if ne x y
      r = add n 1
      ret r
    end
  end
  ret 0
endfn

; ---- the ledger across runs. The host keeps the entries in a file on the sealed drive (apps/agentstore.p) and, before this run
; has written its first entry, hands back the head of what it kept: this run's entries then link on to it, one chain over all runs.
; 1 when taken; 0 when this run has entries already (the chain is not bent to fit)
fn ag_led_resume hd:buf seq:i64 -> i64
  n = call ag_g AGS_LCOUNT
  if ne n 0
    ret 0
  end
  l = len hd
  if lt l 32
    ret 0
  end
  h = static AG_HEAD
  b = static AG_BASE
  for i 0 4
    x = ld64 hd i
    st64 h i x
    st64 b i x
  end
  call ag_s AGS_LBASE seq
  ret 1
endfn

; entry k of this run as its 64 bytes, and the head, for the host to keep
fn ag_led_raw k:i64 dst:buf
  led = static AG_LED
  base = shl k 3
  for i 0 8
    j = add base i
    x = ld64 led j
    st64 dst i x
  end
endfn

fn ag_led_headcpy dst:buf
  h = static AG_HEAD
  for i 0 4
    x = ld64 h i
    st64 dst i x
  end
endfn

; does a kept piece of the chain hold: n entries in e, each linking back to the hash of the one before, the last one hashing to
; hd. 0 when it does, otherwise the 1-based number of the first entry that does not fit (n + 1: the head)
fn ag_led_chain e:buf n:i64 hd:buf -> i64
  d = static DIG
  l = len e
  need = shl n 6
  if lt l need
    ret 1
  end
  for k 0 n
    if gt k 0
      base = shl k 3
      for i 0 4
        j = add base i
        x = ld64 e j
        y = ld64 d i
        if ne x y
          r = add k 1
          ret r
        end
      end
    end
    off = shl k 6
    s = slice e off 64
    call sha_buf s 64
  end
  if gt n 0
    for i 0 4
      x = ld64 hd i
      y = ld64 d i
      if ne x y
        r = add n 1
        ret r
      end
    end
  end
  ret 0
endfn

fn ag_led_count -> i64
  v = call ag_g AGS_LCOUNT
  ret v
endfn

; field f of entry k: 0 sequence, 1 tick, 2 agent, 3 tool, 4 verdict, 5 arg, 6 result
fn ag_led_get k:i64 f:i64 -> i64
  led = static AG_LED
  base = shl k 3
  if eq f 0
    j = add base 4
    v = ld64 led j
    ret v
  end
  if eq f 1
    j = add base 5
    v = ld64 led j
    ret v
  end
  if eq f 6
    j = add base 7
    v = ld64 led j
    ret v
  end
  j = add base 6
  w = ld64 led j
  if eq f 2
    v = shr w 56
    ret v
  end
  if eq f 3
    v = shr w 48
    v = and v 255
    ret v
  end
  if eq f 4
    v = shr w 40
    v = and v 255
    ret v
  end
  v = and w 0xffffffffff
  ret v
endfn

; how many entries with this verdict (agent 0 = any)
fn ag_led_tally verdict:i64 agent:i64 -> i64
  n = call ag_g AGS_LCOUNT
  c = 0
  for k 0 n
    v = call ag_led_get k 4
    if eq v verdict
      ag = call ag_led_get k 2
      if eq agent 0
        c = add c 1
      else
        if eq ag agent
          c = add c 1
        end
      end
    end
  end
  ret c
endfn

; ---------------------------------------------------------------- the one switch (docs/RULES.md, rule 5)
; on: nothing an agent could do happens until it is turned off again. The switch sits in the gateway every call goes through, so
; it holds whoever asks: the Agents tab, VEGA or a language model. Turning it on and off is itself written to the ledger.
; A question an agent had already asked stays open, and can be answered once the switch is off.
fn ag_stop_all on:i64
  v = 0
  if ne on 0
    v = 1
  end
  was = call ag_g AGS_STOP
  if eq was v
    ret
  end
  call ag_s AGS_STOP v
  call ag_led_add 0 0 LV_STOPPED v 0
endfn

fn ag_stopped -> i64
  v = call ag_g AGS_STOP
  ret v
endfn

; ---------------------------------------------------------------- lifecycle
fn ag_wake id:i64 -> i64
  if lt id 1
    ret 0
  end
  if gt id 7
    ret 0
  end
  sp = call ag_g AGS_STOP
  if ne sp 0
    call ag_led_add id 0 LV_STOPPED 0 0
    ret 0
  end
  st = call aga id AGA_STATE
  if ne st 0
    ret 0
  end
  mem = call aga id AGA_MEM
  if eq mem 0
    ret 0
  end
  used = call ag_g AGS_MEMUSED
  pool = call ag_g AGS_MEMPOOL
  nu = add used mem
  if gt nu pool
    call ag_led_add id 0 LV_REFUSED nu 0
    ret 0
  end
  call ag_s AGS_MEMUSED nu
  call aga_set id AGA_STATE 2
  call aga_set id AGA_IDLE 0
  call aga_set id AGA_USED 0
  call ag_led_add id 0 LV_WAKE mem 0
  ret 1
endfn

fn ag_sleep id:i64
  st = call aga id AGA_STATE
  if eq st 0
    ret
  end
  mem = call aga id AGA_MEM
  used = call ag_g AGS_MEMUSED
  used = sub used mem
  call ag_s AGS_MEMUSED used
  call aga_set id AGA_STATE 0
  pg = call ag_g AGS_PAG
  if eq pg id
    call ag_s AGS_PAG 0
  end
  call ag_led_add id 0 LV_SLEEP 0 0
endfn

fn ag_mem_used -> i64
  v = call ag_g AGS_MEMUSED
  ret v
endfn

; one shell tick: idle agents go back to sleep
fn ag_tick
  t = call ag_g AGS_TICK
  t = add t 1
  call ag_s AGS_TICK t
  for id 1 7
    st = call aga id AGA_STATE
    if eq st 2
      i = call aga id AGA_IDLE
      i = add i 1
      call aga_set id AGA_IDLE i
      mx = call aga id AGA_IDLEMAX
      if ge i mx
        call ag_sleep id
      end
    end
  end
endfn

fn ag_set_idle_max id:i64 v:i64
  call aga_set id AGA_IDLEMAX v
endfn

; ---------------------------------------------------------------- policy
; the rule itself: 0 run, 1 ask the user, 2 refuse
fn ag_rule mand:i64 lvl:i64 fl:i64 -> i64
  top = add mand 1
  if gt lvl top
    ret 2
  end
  if gt lvl mand
    ret 1
  end
  f = and fl 1
  if ne f 0
    ret 1
  end
  ret 0
endfn

; 0 run, 1 ask the user, 2 refuse
fn ag_verdict agent:i64 tool:i64 a:i64 b:i64 -> i64
  lvl = call agt tool AGT_LEVEL
  mand = call aga agent AGA_MAND
  fl = call agt tool AGT_FLAGS
  v = call ag_rule mand lvl fl
  if ne v 0
    ret v
  end
  ; an approval gate of the circuit that runs: the step behind it asks the user, whatever the tool and the mandate
  cg = call ac_gate_here agent tool
  if ne cg 0
    ret 1
  end
  ; a tool that a language model chose is a proposal: the user is asked before it runs, whatever the tool and the mandate.
  ; docs/RULES.md, rule 8: on the 20 fixed requests the model picks the right tool less often than a simple method does
  ; (tests/test_agent_model.py), so it stays advisory and controls nothing until a measurement says otherwise
  lm = call ag_g AGS_BYLM
  if ne lm 0
    ret 1
  end
  ; enabling a driver that crashed before always asks
  if eq tool TL_MODPROBE
    if eq b 1
      cr = call akd_crashes a
      if gt cr 0
        ret 1
      end
    end
  end
  ret 0
endfn

; ---------------------------------------------------------------- the gateway: every tool call goes through here
fn ag_exec agent:i64 tool:i64 a:i64 b:i64 -> i64
  used = call aga agent AGA_USED
  bud = call aga agent AGA_STEPS
  if ge used bud
    call ag_led_add agent tool LV_BUDGET a used
    ret AGR_BUDGET
  end
  used = add used 1
  call aga_set agent AGA_USED used
  call aga_set agent AGA_IDLE 0
  c = call agt tool AGT_CALLS
  c = add c 1
  call agt_set tool AGT_CALLS c
  call ag_s AGS_FAULT 0
  call ag_s AGS_RES 0
  call ao_reset
  ok = call ag_led_add agent tool LV_RUN a 0
  if eq ok 0
    ret AGR_LEDGERFULL
  end
  r = call ag_dispatch tool a b
  call ag_s AGS_RES r
  f = call ag_g AGS_FAULT
  if ne f 0
    call ag_led_add agent tool LV_FAULT a r
    fl = call aga agent AGA_FAIL
    fl = add fl 1
    call aga_set agent AGA_FAIL fl
    pn = call aga agent AGA_PANIC
    call ag_s AGS_PANIC pn
    call ac_note_exec agent tool r 1
    ret AGR_FAULT
  end
  call ag_led_add agent tool LV_OK a r
  call ac_note_exec agent tool r 0
  ret AGR_OK
endfn

fn ag_call agent:i64 tool:i64 a:i64 b:i64 -> i64
  sp = call ag_g AGS_STOP
  if ne sp 0
    call ag_led_add agent tool LV_STOPPED a 0
    ret AGR_STOPPED
  end
  st = call aga agent AGA_STATE
  if ne st 2
    call ag_led_add agent tool LV_NOTACTIVE a st
    ret AGR_NOTACTIVE
  end
  if lt tool 1
    ret AGR_NOTOWNER
  end
  if gt tool 31
    ret AGR_NOTOWNER
  end
  ow = call ag_may agent tool
  if eq ow 0
    ; the agent's manifest does not list this tool
    call ag_led_add agent tool LV_REFUSED a 0
    ret AGR_NOTOWNER
  end
  n = call ag_g AGS_LCOUNT
  if ge n LED_MAX
    ret AGR_LEDGERFULL
  end
  ; while a circuit runs, the one call that can be made is its current step, with the numbers the circuit gives it
  cz = call ac_allows agent tool a b
  if eq cz 0
    call ag_led_add agent tool LV_REFUSED a 1
    call ao_reset
    call ao_msg M_R_NOTCIRC
    ret AGR_NOTINCIRC
  end
  v = call ag_verdict agent tool a b
  call ag_s AGS_LASTV v
  if eq v 2
    call ag_led_add agent tool LV_DENY a 0
    call ao_reset
    call ao_msg M_R_NOTOWN
    ret AGR_DENIED
  end
  if eq v 1
    p = static AG_PEND
    st64 p 0 agent
    st64 p 1 tool
    st64 p 2 a
    st64 p 3 b
    call ag_s AGS_PAG agent
    call aga_set agent AGA_STATE 4
    call ag_led_add agent tool LV_ASK a 0
    call ao_reset
    call ao_msg M_R_ASKING
    nm = call agt tool AGT_NAME
    call ao_msg nm
    call ac_note_ask agent tool
    ret AGR_ASK
  end
  r = call ag_exec agent tool a b
  ret r
endfn

; is a question waiting? returns the agent id or 0
fn ag_pending -> i64
  v = call ag_g AGS_PAG
  ret v
endfn

; the user's answer: 1 approves and runs the call, 0 refuses it. Returns the status of the call (AGR_DENIED when refused).
fn ag_approve yes:i64 -> i64
  agent = call ag_g AGS_PAG
  if eq agent 0
    ret AGR_NOTACTIVE
  end
  sp = call ag_g AGS_STOP
  if ne sp 0
    call ag_led_add agent 0 LV_STOPPED 0 0
    ret AGR_STOPPED
  end
  p = static AG_PEND
  tool = ld64 p 1
  a = ld64 p 2
  b = ld64 p 3
  call ag_s AGS_PAG 0
  call aga_set agent AGA_STATE 2
  if eq yes 0
    call ag_led_add agent tool LV_REFUSED a 0
    call ao_reset
    call ac_note_answer 0
    ret AGR_DENIED
  end
  call ag_led_add agent tool LV_APPROVED a 0
  call ac_note_answer 1
  r = call ag_exec agent tool a b
  ret r
endfn

; ---------------------------------------------------------------- tasks: a script of calls
; the scripted brain (tests, and the fallback when no model is installed); a language model appends to the same script
fn ag_task_begin agent:i64
  call ag_s AGS_SCRN 0
  call ag_s AGS_SCRC 0
  call ag_s AGS_BYLM 0
  call aga_set agent AGA_USED 0
endfn

fn ag_script_add tool:i64 a:i64 b:i64
  n = call ag_g AGS_SCRN
  if ge n 32
    ret
  end
  s = static AG_SCR
  i = mul n 3
  st64 s i tool
  i = add i 1
  st64 s i a
  i = add i 1
  st64 s i b
  n = add n 1
  call ag_s AGS_SCRN n
endfn

; the same for a call a language model chose: every call of that task then asks the user first (ag_verdict)
fn ag_script_add_lm tool:i64 a:i64 b:i64
  call ag_s AGS_BYLM 1
  call ag_script_add tool a b
endfn

; runs the script from the cursor. 0 finished, 1 waiting for the user (call ag_approve, then ag_run again), otherwise the status
; that stopped it: a fault, an exhausted step budget, a sleeping agent. A refused call does not stop the task: the agent just moves on.
fn ag_run agent:i64 -> i64
  s = static AG_SCR
  loop
    c = call ag_g AGS_SCRC
    n = call ag_g AGS_SCRN
    if ge c n
      break
    end
    i = mul c 3
    tool = ld64 s i
    i = add i 1
    a = ld64 s i
    i = add i 1
    b = ld64 s i
    c = add c 1
    call ag_s AGS_SCRC c
    r = call ag_call agent tool a b
    if eq r AGR_ASK
      ret 1
    end
    if gt r AGR_DENIED
      ret r
    end
  end
  d = call aga agent AGA_DONE
  d = add d 1
  call aga_set agent AGA_DONE d
  ret 0
endfn

; the panic line of the agent that failed last (a message id), 0 if none
fn ag_panic_line -> i64
  v = call ag_g AGS_PANIC
  ret v
endfn

; ---------------------------------------------------------------- the model's side: prompt and answer
; the prompt text for an agent: its name, the rules and the tools it owns. Returns the length.
fn ag_put dst:buf at:i64 -> i64
  n = call ag_g AGS_KN
  cap = len dst
  m = static AG_MSG
  p = at
  for i 0 n
    c = ld8 m i
    if lt p cap
      st8 dst p c
      p = add p 1
    end
  end
  ret p
endfn

fn ag_cat k:i64 dst:buf at:i64 -> i64
  n = call ag_msg k
  call ag_s AGS_KN n
  p = call ag_put dst at
  ret p
endfn

fn ag_prompt agent:i64 dst:buf -> i64
  p = call ag_cat M_PR_HEAD dst 0
  nm = call aga agent AGA_NAME
  p = call ag_cat nm dst p
  p = call ag_cat M_PR_ROLE dst p
  for t 1 32
    ow = call ag_may agent t
    if ne ow 0
      cap = len dst
      if lt p cap
        st8 dst p 10
        p = add p 1
      end
      k = call agt t AGT_NAME
      p = call ag_cat k dst p
      if lt p cap
        st8 dst p 58
        p = add p 1
      end
      if lt p cap
        st8 dst p 32
        p = add p 1
      end
      k = call agt t AGT_DESC
      p = call ag_cat k dst p
    end
  end
  ret p
endfn

; first position of the pattern (in AG_PAT, length pl) in txt, or -1
fn ag_find txt:buf pl:i64 -> i64
  n = len txt
  pat = static AG_PAT
  if gt pl n
    ret -1
  end
  last = sub n pl
  last = add last 1
  for i 0 last
    ok = 1
    for j 0 pl
      q = add i j
      x = ld8 txt q
      y = ld8 pat j
      if ne x y
        ok = 0
        break
      end
    end
    if ne ok 0
      ret i
    end
  end
  ret -1
endfn

; builds "TOOL <name>" in AG_PAT, returns its length
fn ag_pat_tool t:i64 -> i64
  pat = static AG_PAT
  n = call ag_msg M_PR_TOOL
  m = static AG_MSG
  for i 0 n
    c = ld8 m i
    st8 pat i c
  end
  k = call agt t AGT_NAME
  l = call ag_msg k
  for i 0 l
    c = ld8 m i
    j = add n i
    st8 pat j c
  end
  r = add n l
  ret r
endfn

; 1 for a letter, a digit or an underscore
fn ag_wordc c:i64 -> i64
  if eq c 95
    ret 1
  end
  if ge c 48
    if le c 57
      ret 1
    end
  end
  d = or c 32
  if ge d 97
    if le d 122
      ret 1
    end
  end
  ret 0
endfn

; the model's answer -> a call. The answer must contain "TOOL <name>" for a tool this agent owns, optionally followed by a number
; ("TOOL journal_read 12"), and a second one ("TOOL modprobe 1 2"). Anything else, including a tool of another agent, gives 0 and no
; call. The earliest match wins; without the word TOOL, a tool's name is taken only as the first word of the answer. Returns the tool id; the numbers are in ag_parsed_arg and ag_parsed_arg2.
fn ag_parse_action agent:i64 txt:buf -> i64
  n = len txt
  best = 0
  bestat = n
  bestend = 0
  for t 1 32
    ow = call ag_may agent t
    if ne ow 0
      pl = call ag_pat_tool t
      at = call ag_find txt pl
      if ge at 0
        if lt at bestat
          best = t
          bestat = at
          bestend = add at pl
        end
      end
    end
  end
  if eq best 0
    ; a small model often leaves the word TOOL out and writes "journal_read 12". That is taken too, but only as the first
    ; word of the answer: a tool's name somewhere in a sentence is still nothing
    q = 0
    while lt q n
      c = ld8 txt q
      if gt c 32
        break
      end
      q = add q 1
    end
    m = static AG_MSG
    for t 1 32
      ow = call ag_may agent t
      if ne ow 0
        if eq best 0
          k = call agt t AGT_NAME
          l = call ag_msg k
          e = add q l
          if le e n
            ok = 1
            for j 0 l
              i = add q j
              x = ld8 txt i
              y = ld8 m j
              if ne x y
                ok = 0
                break
              end
            end
            if lt e n
              ; the name must end there: "repro" is not "reproduce"
              x = ld8 txt e
              w = call ag_wordc x
              if ne w 0
                ok = 0
              end
            end
            if ne ok 0
              best = t
              bestend = e
            end
          end
        end
      end
    end
  end
  v = 0
  nd = 0
  p = bestend
  ; "svc_restart 2", and also "svc_restart: 2", "svc_restart(2)" and "svc_restart = 2"
  while lt p n
    c = ld8 txt p
    sk = 0
    if eq c 32
      sk = 1
    end
    if eq c 58
      sk = 1
    end
    if eq c 61
      sk = 1
    end
    if eq c 40
      sk = 1
    end
    if eq sk 0
      break
    end
    p = add p 1
  end
  while lt p n
    c = ld8 txt p
    if lt c 48
      break
    end
    if gt c 57
      break
    end
    if lt v 100000000
      v = mul v 10
      d = sub c 48
      v = add v d
    end
    nd = add nd 1
    p = add p 1
  end
  ; an optional second number on the same line ("TOOL modprobe 1 2")
  v2 = 0
  while lt p n
    c = ld8 txt p
    sk = 0
    if eq c 32
      sk = 1
    end
    if eq c 44
      sk = 1
    end
    if eq sk 0
      break
    end
    p = add p 1
  end
  while lt p n
    c = ld8 txt p
    if lt c 48
      break
    end
    if gt c 57
      break
    end
    if lt v2 100000000
      v2 = mul v2 10
      d = sub c 48
      v2 = add v2 d
    end
    p = add p 1
  end
  call ag_s AGS_PA v
  call ag_s AGS_PN nd
  call ag_s AGS_PB2 v2
  ret best
endfn

fn ag_parsed_arg -> i64
  v = call ag_g AGS_PA
  ret v
endfn

; how many digits the first number had (0: the answer gave no number), and the second number
fn ag_parsed_digits -> i64
  v = call ag_g AGS_PN
  ret v
endfn

fn ag_parsed_arg2 -> i64
  v = call ag_g AGS_PB2
  ret v
endfn
