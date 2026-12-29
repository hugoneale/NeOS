; Manifests, circuits, the Coordinator's router and the usage log (ROADMAP 5.6, C.1 to C.4). Pure P-Type, whole numbers only, no
; hardware: the same file builds into the NeOS image, the simulator and the tests. It sits on the harness (ai/agent.p) and never
; goes round it: every tool a circuit runs is one ag_call, checked, asked about and written to the ledger like any other.
;
;   manifest   one file an agent (ai/manifests/*.agent): its mandate, its budgets and the tools it may call. Read once at start.
;              A manifest with a line this reader does not know, an unknown tool or a mandate above 3 gives the agent nothing
;   circuit    one file a job (ai/circuits/*.circuit): a fixed list of steps, each one agent and one tool with its numbers, the
;              gates where the user is asked, and a limit. While a circuit runs the harness lets exactly its current step through
;              (ac_allows), a gate makes that step ask (ac_gate_here), and the place moves on only after the harness has run the
;              step's tool itself (ac_note_exec). So a step cannot be swapped and a gate cannot be skipped, whoever drives the circuit
;   router     plain rules: the words of a request against each circuit's word list. One clear winner is chosen, anything else is
;              asked back (ar_route gives 0). No model takes part
;   words      a `say` step is the only place a language model is called: it puts the report of the step before it into plain words.
;              What it writes is text in the report and nothing else. Without a model the step is skipped and the log says so
;   usage log  every job as readable lines: the request, the circuit, each step and its result, each answer of the user, the model
;              calls and the time (au_*). The desktop keeps it on the sealed drive and can delete it
;
; The text of all manifests and circuits is in AC_TXT (build/agentdata.p, written by tools/gencircuits.py from the files).

const ACS_LOADED 0
const ACS_NCIRC 1
const ACS_ERRS 2
const ACS_ACT 3
const ACS_CUR 4
const ACS_STATE 5
const ACS_WHY 6
const ACS_USED 7
const ACS_JOB 8
const ACS_HOW 9
const ACS_LS 10
const ACS_LE 11
const ACS_TS 12
const ACS_TN 13
const ACS_NUMOK 14
const ACS_PKIND 15
const ACS_PID 16
const ACS_PBAD 17
const ACS_PMAND 18
const ACS_PSTEPS 19
const ACS_PMEM 20
const ACS_PMASK 21
const ACS_PGATE 22
const ACS_TXTN 23
const ACS_NOW 24
const ACS_WALL 25
const ACS_JOBT0 26
const ACS_STEPT0 27
const ACS_MCALLS 28
const ACS_MMS 29
const ACS_EXEC 30
const ACS_ARMED 31
const ACS_RESV 32
const ACS_OUTN 33
const ACS_ULEN 34
const ACS_ULOST 35
const ACS_TMCALLS 36
const ACS_TMMS 37
const ACS_RBEST 38
const ACS_RSECOND 39
const ACS_RBESTS 40
const ACS_RSECS 41
const ACS_STEPA 42
const ACS_JDONE 43
const ACS_JSTOP 44
const ACS_REQN 45
const ACS_SKIPF 46
const ACS_STEPB 47
const ACS_SST 48
const ACS_SCORE 64

; a circuit in AC_TAB: 80 words. 0 1 its name (place and length in AC_TXT), 2 3 its title, 4 5 its word list, 6 steps, 7 limit,
; then 16 steps of 4 words: agent | tool << 8 | kind << 16 | gate << 24 | number-is-a-named-value << 32, the two numbers, one spare
const ACC_NAME 0
const ACC_TITLE 2
const ACC_WORDS 4
const ACC_NSTEPS 6
const ACC_LIMIT 7
const AC_MAXC 16
const AC_MAXS 16

; step kinds: 0 step (any result), 1 check (the result must be above 0), 2 clean (the result must be 0), 3 say (words from the model)
const ACK_STEP 0
const ACK_CHECK 1
const ACK_CLEAN 2
const ACK_SAY 3

; the state of the circuit that runs: 0 none, 1 running, 2 waiting for the user at a gate, 3 waiting for the model's words, 4 finished, 5 stopped
const ACT_RUN 1
const ACT_USER 2
const ACT_MODEL 3
const ACT_DONE 4
const ACT_STOPPED 5

; a step in the picture: 0 not reached, 1 now, 2 done, 3 waiting for the user, 4 failed, 5 skipped, 6 the user said no, 7 waiting for the model
const ACP_NOW 1
const ACP_DONE 2
const ACP_ASK 3
const ACP_FAIL 4
const ACP_SKIP 5
const ACP_NO 6
const ACP_MODEL 7

; why a circuit stopped
const ACW_NO 1
const ACW_CHECK 2
const ACW_FAULT 3
const ACW_REFUSED 4
const ACW_LIMIT 5
const ACW_SWITCH 6
const ACW_WAKE 7
const ACW_CANCEL 8
const ACW_PROC 9
const ACW_BUDGET 10

; how a job was chosen: 1 the router's rule, 2 the user answered the router's question, 3 the user started it by hand
const ACH_RULE 1
const ACH_ASKED 2
const ACH_HAND 3

static AC_ST 1024
static AC_TAB 10240
static AC_OUT 8192
static AU_LOG 32768
static AC_REQ 128
static AC_W 32

fn acg k:i64 -> i64
  s = static AC_ST
  v = ld64 s k
  ret v
endfn

fn acs k:i64 v:i64
  s = static AC_ST
  st64 s k v
endfn

fn acc c:i64 k:i64 -> i64
  t = static AC_TAB
  i = mul c 80
  i = add i k
  v = ld64 t i
  ret v
endfn

fn acc_set c:i64 k:i64 v:i64
  t = static AC_TAB
  i = mul c 80
  i = add i k
  st64 t i v
endfn

; word k (0 to 3) of step i of circuit c
fn acst c:i64 i:i64 k:i64 -> i64
  j = shl i 2
  j = add j 8
  j = add j k
  v = call acc c j
  ret v
endfn

fn ac_reset
  a = static AC_ST
  call ag_zero a
  a = static AC_TAB
  call ag_zero a
  a = static AC_REQ
  call ag_zero a
  a = static AU_LOG
  call ag_zero a
endfn

; ---------------------------------------------------------------- reading the text
; the line that starts at p: ACS_LS is its first byte that is not a space, ACS_LE its end with a comment and spaces cut off.
; Returns where the next line starts
fn ac_line p:i64 -> i64
  t = static AC_TXT
  n = call acg ACS_TXTN
  c = 0
  loop
    if ge p n
      break
    end
    c = ld8 t p
    if ne c 32
      break
    end
    p = add p 1
  end
  call acs ACS_LS p
  e = p
  cut = -1
  loop
    if ge e n
      break
    end
    c = ld8 t e
    if eq c 10
      break
    end
    if eq c 59
      if lt cut 0
        cut = e
      end
    end
    e = add e 1
  end
  nx = e
  if lt e n
    nx = add e 1
  end
  if ge cut 0
    e = cut
  end
  loop
    if le e p
      break
    end
    q = sub e 1
    c = ld8 t q
    if ne c 32
      break
    end
    e = q
  end
  call acs ACS_LE e
  ret nx
endfn

; the next word of the line from p: ACS_TS and ACS_TN (0 when the line has no more). Returns the place after it
fn ac_tok p:i64 -> i64
  t = static AC_TXT
  le = call acg ACS_LE
  c = 0
  loop
    if ge p le
      break
    end
    c = ld8 t p
    if ne c 32
      break
    end
    p = add p 1
  end
  call acs ACS_TS p
  q = p
  loop
    if ge q le
      break
    end
    c = ld8 t q
    if eq c 32
      break
    end
    q = add q 1
  end
  n = sub q p
  call acs ACS_TN n
  ret q
endfn

; 1 when the word is exactly message k
fn ac_is k:i64 -> i64
  n = call ag_msg k
  tn = call acg ACS_TN
  if ne n tn
    ret 0
  end
  t = static AC_TXT
  m = static AG_MSG
  ts = call acg ACS_TS
  for i 0 n
    j = add ts i
    x = ld8 t j
    y = ld8 m i
    if ne x y
      ret 0
    end
  end
  ret 1
endfn

; the word as a number (a minus sign and up to nine digits); ACS_NUMOK says whether it was one
fn ac_num -> i64
  t = static AC_TXT
  ts = call acg ACS_TS
  tn = call acg ACS_TN
  call acs ACS_NUMOK 0
  if eq tn 0
    ret 0
  end
  i = 0
  neg = 0
  c = ld8 t ts
  if eq c 45
    neg = 1
    i = 1
  end
  nd = sub tn i
  if lt nd 1
    ret 0
  end
  if gt nd 9
    ret 0
  end
  v = 0
  while lt i tn
    j = add ts i
    c = ld8 t j
    if lt c 48
      ret 0
    end
    if gt c 57
      ret 0
    end
    v = mul v 10
    c = sub c 48
    v = add v c
    i = add i 1
  end
  if ne neg 0
    v = sub 0 v
  end
  call acs ACS_NUMOK 1
  ret v
endfn

; the agent the word names, 0 when none
fn ac_agent_tok -> i64
  for id 1 8
    k = call aga id AGA_KEY
    if ne k 0
      x = call ac_is k
      if ne x 0
        ret id
      end
    end
  end
  ret 0
endfn

; the tool the word names, 0 when none
fn ac_tool_tok -> i64
  for t 1 32
    lv = call agt t AGT_LEVEL
    if ne lv 0
      k = call agt t AGT_NAME
      x = call ac_is k
      if ne x 0
        ret t
      end
    end
  end
  ret 0
endfn

; a named value in place of a number: 1 the service that has failed, 2 the driver that has crashed, 3 to 5 a notice. 0 when the word is none
fn ac_fact_tok -> i64
  x = call ac_is M_F_FAILEDSVC
  if ne x 0
    ret 1
  end
  x = call ac_is M_F_CRASHEDDRV
  if ne x 0
    ret 2
  end
  x = call ac_is M_F_NREPAIR
  if ne x 0
    ret 3
  end
  x = call ac_is M_F_NDRIVER
  if ne x 0
    ret 4
  end
  x = call ac_is M_F_NCHECK
  if ne x 0
    ret 5
  end
  ret 0
endfn

; the record being read is not usable
fn ac_bad
  b = call acg ACS_PBAD
  if eq b 0
    e = call acg ACS_ERRS
    e = add e 1
    call acs ACS_ERRS e
  end
  call acs ACS_PBAD 1
endfn

; the record being read ends here: an agent gets what its manifest gave it, a circuit joins the table. A bad record gives nothing
fn ac_commit
  k = call acg ACS_PKIND
  call acs ACS_PKIND 0
  bad = call acg ACS_PBAD
  id = call acg ACS_PID
  if eq k 1
    mand = call acg ACS_PMAND
    steps = call acg ACS_PSTEPS
    mem = call acg ACS_PMEM
    mask = call acg ACS_PMASK
    if eq bad 0
      full = 1
      if eq mand 0
        full = 0
      end
      if eq steps 0
        full = 0
      end
      if eq mem 0
        full = 0
      end
      if eq mask 0
        full = 0
      end
      if ne full 0
        call ag_def id mand steps mem mask
      else
        call ac_bad
      end
    end
  end
  if eq k 2
    g = call acg ACS_PGATE
    if ne g 0
      ; a gate with no step behind it
      call ac_bad
    end
    ns = call acc id ACC_NSTEPS
    if eq ns 0
      call ac_bad
    end
    bad = call acg ACS_PBAD
    if eq bad 0
      lim = call acc id ACC_LIMIT
      if eq lim 0
        call acc_set id ACC_LIMIT ns
      end
      n = call acg ACS_NCIRC
      n = add n 1
      call acs ACS_NCIRC n
    else
      ; the place is used again by the next circuit
      for i 0 80
        call acc_set id i 0
      end
    end
  end
endfn

fn ac_agent_line q:i64
  x = call ac_is M_KW_TOOL
  if ne x 0
    q = call ac_tok q
    t = call ac_tool_tok
    if eq t 0
      call ac_bad
      ret
    end
    m = call acg ACS_PMASK
    b = shl 1 t
    m = or m b
    call acs ACS_PMASK m
    ret
  end
  which = 0
  x = call ac_is M_KW_MANDATE
  if ne x 0
    which = 1
  end
  x = call ac_is M_KW_STEPS
  if ne x 0
    which = 2
  end
  x = call ac_is M_KW_MEMORY
  if ne x 0
    which = 3
  end
  if eq which 0
    call ac_bad
    ret
  end
  q = call ac_tok q
  v = call ac_num
  ok = call acg ACS_NUMOK
  if eq ok 0
    call ac_bad
    ret
  end
  if eq which 1
    ; a manifest gives level 2 or 3. Level 4, changing the system unasked, is not given to any agent
    if lt v 2
      call ac_bad
      ret
    end
    if gt v 3
      call ac_bad
      ret
    end
    call acs ACS_PMAND v
  end
  if eq which 2
    if lt v 1
      call ac_bad
      ret
    end
    if gt v 40
      call ac_bad
      ret
    end
    call acs ACS_PSTEPS v
  end
  if eq which 3
    if lt v 1
      call ac_bad
      ret
    end
    if gt v 256
      call ac_bad
      ret
    end
    call acs ACS_PMEM v
  end
endfn

fn ac_step_add kind:i64 ag:i64 t:i64 a:i64 b:i64 ak:i64
  c = call acg ACS_PID
  n = call acc c ACC_NSTEPS
  if ge n AC_MAXS
    call ac_bad
    ret
  end
  g = call acg ACS_PGATE
  call acs ACS_PGATE 0
  w = shl t 8
  w = or w ag
  x = shl kind 16
  w = or w x
  x = shl g 24
  w = or w x
  x = shl ak 32
  w = or w x
  j = shl n 2
  j = add j 8
  call acc_set c j w
  j = add j 1
  call acc_set c j a
  j = add j 1
  call acc_set c j b
  n = add n 1
  call acc_set c ACC_NSTEPS n
endfn

; the rest of the line after the keyword, as a place and a length in fields k and k + 1
fn ac_rest q:i64 k:i64
  c = call acg ACS_PID
  q = call ac_tok q
  ts = call acg ACS_TS
  le = call acg ACS_LE
  n = sub le ts
  call acc_set c k ts
  k = add k 1
  call acc_set c k n
endfn

fn ac_circ_line q:i64
  c = call acg ACS_PID
  x = call ac_is M_KW_TITLE
  if ne x 0
    call ac_rest q ACC_TITLE
    ret
  end
  x = call ac_is M_KW_WORDS
  if ne x 0
    call ac_rest q ACC_WORDS
    ret
  end
  x = call ac_is M_KW_LIMIT
  if ne x 0
    q = call ac_tok q
    v = call ac_num
    ok = call acg ACS_NUMOK
    if eq ok 0
      call ac_bad
      ret
    end
    if lt v 1
      call ac_bad
      ret
    end
    if gt v AC_MAXS
      call ac_bad
      ret
    end
    call acc_set c ACC_LIMIT v
    ret
  end
  x = call ac_is M_KW_GATE
  if ne x 0
    g = call acg ACS_PGATE
    if ne g 0
      call ac_bad
    end
    call acs ACS_PGATE 1
    ret
  end
  x = call ac_is M_KW_SAY
  if ne x 0
    g = call acg ACS_PGATE
    if ne g 0
      ; a gate guards a tool: words need none
      call ac_bad
      ret
    end
    q = call ac_tok q
    ag = call ac_agent_tok
    if eq ag 0
      call ac_bad
      ret
    end
    call ac_step_add ACK_SAY ag 0 0 0 0
    ret
  end
  kind = -1
  x = call ac_is M_KW_STEP
  if ne x 0
    kind = ACK_STEP
  end
  x = call ac_is M_KW_CHECK
  if ne x 0
    kind = ACK_CHECK
  end
  x = call ac_is M_KW_CLEAN
  if ne x 0
    kind = ACK_CLEAN
  end
  if lt kind 0
    call ac_bad
    ret
  end
  q = call ac_tok q
  ag = call ac_agent_tok
  if eq ag 0
    call ac_bad
    ret
  end
  q = call ac_tok q
  t = call ac_tool_tok
  if eq t 0
    call ac_bad
    ret
  end
  a = 0
  b = 0
  ak = 0
  q = call ac_tok q
  tn = call acg ACS_TN
  if ne tn 0
    f = call ac_fact_tok
    if ne f 0
      ak = 1
      a = f
    else
      a = call ac_num
      ok = call acg ACS_NUMOK
      if eq ok 0
        call ac_bad
        ret
      end
    end
    q = call ac_tok q
    tn = call acg ACS_TN
    if ne tn 0
      b = call ac_num
      ok = call acg ACS_NUMOK
      if eq ok 0
        call ac_bad
        ret
      end
    end
  end
  call ac_step_add kind ag t a b ak
endfn

fn ac_parse_line
  ls = call acg ACS_LS
  q = call ac_tok ls
  x = call ac_is M_KW_AGENT
  if ne x 0
    call ac_commit
    q = call ac_tok q
    id = call ac_agent_tok
    call acs ACS_PKIND 1
    call acs ACS_PID id
    call acs ACS_PBAD 0
    call acs ACS_PMAND 0
    call acs ACS_PSTEPS 0
    call acs ACS_PMEM 0
    call acs ACS_PMASK 0
    if eq id 0
      call ac_bad
      ret
    end
    was = call aga id AGA_MAND
    if ne was 0
      ; a second manifest for one agent: the first one stands, this one gives nothing
      call ac_bad
    end
    ret
  end
  x = call ac_is M_KW_CIRCUIT
  if ne x 0
    call ac_commit
    q = call ac_tok q
    c = call acg ACS_NCIRC
    call acs ACS_PKIND 2
    call acs ACS_PBAD 0
    call acs ACS_PGATE 0
    if ge c AC_MAXC
      ; no room: the lines of this circuit are read as belonging to nothing
      call acs ACS_PKIND 3
      call ac_bad
      ret
    end
    call acs ACS_PID c
    for i 0 80
      call acc_set c i 0
    end
    ts = call acg ACS_TS
    tn = call acg ACS_TN
    call acc_set c ACC_NAME ts
    j = add ACC_NAME 1
    call acc_set c j tn
    if eq tn 0
      call ac_bad
    end
    ret
  end
  k = call acg ACS_PKIND
  if eq k 1
    call ac_agent_line q
    ret
  end
  if eq k 2
    call ac_circ_line q
    ret
  end
  if eq k 0
    ; a line that belongs to no record
    e = call acg ACS_ERRS
    e = add e 1
    call acs ACS_ERRS e
  end
endfn

; a circuit may only name tools the agent's own manifest lists. One that does not is taken out whole
fn ac_validate
  n = call acg ACS_NCIRC
  for c 0 n
    ns = call acc c ACC_NSTEPS
    bad = 0
    for i 0 ns
      w = call acst c i 0
      ag = and w 255
      t = shr w 8
      t = and t 255
      kind = shr w 16
      kind = and kind 255
      if ne kind ACK_SAY
        ok = call ag_may ag t
        if eq ok 0
          bad = 1
        end
      end
    end
    if ne bad 0
      call acc_set c ACC_NSTEPS 0
      e = call acg ACS_ERRS
      e = add e 1
      call acs ACS_ERRS e
    end
  end
endfn

; reads the manifests and circuits, once. Returns how many records or lines were refused
fn ac_load -> i64
  ld = call acg ACS_LOADED
  if eq ld 0
    call acs ACS_LOADED 1
    n = call ac_text
    call acs ACS_TXTN n
    p = 0
    loop
      if ge p n
        break
      end
      p = call ac_line p
      ls = call acg ACS_LS
      le = call acg ACS_LE
      if lt ls le
        call ac_parse_line
      end
    end
    call ac_commit
    call ac_validate
  end
  e = call acg ACS_ERRS
  ret e
endfn

fn ac_errors -> i64
  e = call acg ACS_ERRS
  ret e
endfn

; ---------------------------------------------------------------- what the desktop reads
fn ac_count -> i64
  n = call acg ACS_NCIRC
  ret n
endfn

; a piece of AC_TXT copied into dst; returns the length
fn ac_copy off:i64 n:i64 dst:buf -> i64
  t = static AC_TXT
  cap = len dst
  if gt n cap
    n = cap
  end
  for i 0 n
    j = add off i
    x = ld8 t j
    st8 dst i x
  end
  ret n
endfn

fn ac_name c:i64 dst:buf -> i64
  off = call acc c ACC_NAME
  k = add ACC_NAME 1
  n = call acc c k
  r = call ac_copy off n dst
  ret r
endfn

fn ac_title c:i64 dst:buf -> i64
  off = call acc c ACC_TITLE
  k = add ACC_TITLE 1
  n = call acc c k
  r = call ac_copy off n dst
  ret r
endfn

; 0 when the circuit cannot run (it was taken out at start)
fn ac_steps c:i64 -> i64
  n = call acc c ACC_NSTEPS
  ret n
endfn

; step i of circuit c: what 0 the agent, 1 the tool, 2 the kind, 3 whether a gate stands before it
fn ac_step c:i64 i:i64 what:i64 -> i64
  w = call acst c i 0
  s = shl what 3
  v = shr w s
  v = and v 255
  ret v
endfn

; the circuit that runs or ran last (index + 1, 0 none), its state, the step it is at, why it stopped, how a step stands
fn ac_active -> i64
  v = call acg ACS_ACT
  ret v
endfn

fn ac_state -> i64
  v = call acg ACS_STATE
  ret v
endfn

fn ac_cursor -> i64
  v = call acg ACS_CUR
  ret v
endfn

fn ac_why -> i64
  v = call acg ACS_WHY
  ret v
endfn

fn ac_step_state i:i64 -> i64
  k = add ACS_SST i
  v = call acg k
  ret v
endfn

fn ac_sst_set i:i64 v:i64
  k = add ACS_SST i
  call acs k v
endfn

fn ac_jobs -> i64
  v = call acg ACS_JOB
  ret v
endfn

; the host's clock: milliseconds since start, and the date as seconds (0 when the machine has no clock)
fn ac_clock ms:i64 wall:i64
  call acs ACS_NOW ms
  call acs ACS_WALL wall
endfn

; ---------------------------------------------------------------- the circuit's report (AC_OUT): every step under its agent's name
fn aco_c c:i64
  n = call acg ACS_OUTN
  if lt n 8190
    o = static AC_OUT
    st8 o n c
    n = add n 1
    call acs ACS_OUTN n
  end
endfn

fn aco_msg k:i64
  n = call ag_msg k
  m = static AG_MSG
  for i 0 n
    c = ld8 m i
    call aco_c c
  end
endfn

; the head of a step's part: "Quack > repro: "
fn aco_head ag:i64 t:i64
  nm = call aga ag AGA_NAME
  call aco_msg nm
  if ne t 0
    call aco_msg M_CR_DOT
    nm = call agt t AGT_NAME
    call aco_msg nm
  end
  call aco_msg M_CR_SEP
endfn

; the tool's own report, as it stands in AG_OUT
fn aco_tool
  n = call ag_out_len
  o = static AG_OUT
  last = 10
  for i 0 n
    last = ld8 o i
    call aco_c last
  end
  if ne last 10
    call aco_c 10
  end
endfn

fn ac_out_len -> i64
  v = call acg ACS_OUTN
  ret v
endfn

; ---------------------------------------------------------------- the usage log (AU_LOG): what has not been taken by the host yet
fn au_c c:i64
  n = call acg ACS_ULEN
  if lt n 32760
    o = static AU_LOG
    st8 o n c
    n = add n 1
    call acs ACS_ULEN n
  else
    if eq c 10
      l = call acg ACS_ULOST
      l = add l 1
      call acs ACS_ULOST l
    end
  end
endfn

fn au_msg k:i64
  n = call ag_msg k
  m = static AG_MSG
  for i 0 n
    c = ld8 m i
    call au_c c
  end
endfn

fn au_dec v:i64
  x = v
  if lt x 0
    call au_c 45
    x = sub 0 x
  end
  if eq x 0
    call au_c 48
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
    call au_c d
  end
endfn

fn au_txt off:i64 n:i64
  t = static AC_TXT
  for i 0 n
    j = add off i
    c = ld8 t j
    call au_c c
  end
endfn

; " step 3 wrench svc_restart 1"
fn au_step_head kw:i64 i:i64 ag:i64 t:i64
  call au_msg kw
  i1 = add i 1
  call au_dec i1
  call au_c 32
  k = call aga ag AGA_KEY
  call au_msg k
  if ne t 0
    call au_c 32
    k = call agt t AGT_NAME
    call au_msg k
    call au_c 32
    a = call acg ACS_STEPA
    call au_dec a
  end
endfn

; the end of a job: " end done 8 steps 5300ms model calls 1 120000ms"
fn au_end done:i64
  call au_msg M_U_END
  if ne done 0
    call au_msg M_U_DONE
  else
    call au_msg M_U_STOPPED
    w = call acg ACS_WHY
    call au_dec w
  end
  call au_c 32
  u = call acg ACS_USED
  call au_dec u
  call au_msg M_U_STEPS
  now = call acg ACS_NOW
  t0 = call acg ACS_JOBT0
  d = sub now t0
  call au_dec d
  call au_msg M_U_MS
  call au_msg M_U_CALLS
  v = call acg ACS_MCALLS
  call au_dec v
  call au_c 32
  v = call acg ACS_MMS
  call au_dec v
  call au_msg M_U_MS
  call au_c 10
endfn

; how many bytes wait to be kept, and how many lines were dropped because nobody took them
fn au_len -> i64
  v = call acg ACS_ULEN
  ret v
endfn

fn au_lost -> i64
  v = call acg ACS_ULOST
  ret v
endfn

; the host takes what waits (to put it on the drive): up to len dst bytes, whole lines only. Returns how many
fn au_take dst:buf -> i64
  n = call acg ACS_ULEN
  cap = len dst
  o = static AU_LOG
  m = n
  if gt m cap
    m = cap
    ; back to the end of a line
    loop
      if le m 0
        break
      end
      q = sub m 1
      c = ld8 o q
      if eq c 10
        break
      end
      m = q
    end
  end
  for i 0 m
    c = ld8 o i
    st8 dst i c
  end
  r = sub n m
  for i 0 r
    j = add m i
    c = ld8 o j
    st8 o i c
  end
  for i r n
    st8 o i 0
  end
  call acs ACS_ULEN r
  ret m
endfn

; forget: nothing of the log is left in memory. The host deletes its file
fn au_clear
  o = static AU_LOG
  call ag_zero o
  call acs ACS_ULEN 0
  call acs ACS_ULOST 0
  o = static AC_REQ
  call ag_zero o
  call acs ACS_REQN 0
endfn

; ---------------------------------------------------------------- the router (roadmap C.3): rules, no model
; the request as the user wrote it, kept for the job's first line in the usage log (100 bytes of it, line ends taken out)
fn ac_request txt:buf
  n = len txt
  if gt n 100
    n = 100
  end
  r = static AC_REQ
  for i 0 n
    c = ld8 txt i
    if lt c 32
      c = 32
    end
    if gt c 126
      c = 63
    end
    st8 r i c
  end
  call acs ACS_REQN n
endfn

; 1 when the word in AC_W (wl bytes) is in the word list of circuit c: the same word, or a longer one that starts with a
; listed word of four letters or more ("crashing" for "crash")
fn ar_has c:i64 wl:i64 -> i64
  t = static AC_TXT
  w = static AC_W
  p = call acc c ACC_WORDS
  k = add ACC_WORDS 1
  n = call acc c k
  e = add p n
  x = 0
  loop
    ; the next listed word: from p, kl bytes
    loop
      if ge p e
        break
      end
      x = ld8 t p
      if ne x 32
        break
      end
      p = add p 1
    end
    if ge p e
      break
    end
    q = p
    loop
      if ge q e
        break
      end
      x = ld8 t q
      if eq x 32
        break
      end
      q = add q 1
    end
    kl = sub q p
    try = 0
    if eq kl wl
      try = 1
    end
    if ge kl 4
      if gt wl kl
        try = 1
      end
    end
    if ne try 0
      same = 1
      for i 0 kl
        j = add p i
        x = ld8 t j
        y = ld8 w i
        if ne x y
          same = 0
          break
        end
      end
      if ne same 0
        ret 1
      end
    end
    p = q
  end
  ret 0
endfn

; the word in AC_W counts for every circuit that lists it
fn ar_count wl:i64
  n = call acg ACS_NCIRC
  for c 0 n
    ns = call acc c ACC_NSTEPS
    if ne ns 0
      h = call ar_has c wl
      if ne h 0
        k = add ACS_SCORE c
        v = call acg k
        v = add v 1
        call acs k v
      end
    end
  end
endfn

; which circuit the request is for: its index + 1, or 0 when the rules are not sure (no listed word, or two circuits level).
; Then the user is asked; ar_best and ar_second give the two nearest to offer first
fn ar_route txt:buf -> i64
  for c 0 AC_MAXC
    k = add ACS_SCORE c
    call acs k 0
  end
  w = static AC_W
  n = len txt
  wl = 0
  for i 0 n
    c = ld8 txt i
    lc = or c 32
    isw = 0
    if ge lc 97
      if le lc 122
        isw = 1
        c = lc
      end
    end
    if ge c 48
      if le c 57
        isw = 1
      end
    end
    if ne isw 0
      if lt wl 31
        st8 w wl c
        wl = add wl 1
      end
    else
      if ge wl 3
        call ar_count wl
      end
      wl = 0
    end
  end
  if ge wl 3
    call ar_count wl
  end
  best = -1
  bs = 0
  sec = -1
  ss = 0
  nc = call acg ACS_NCIRC
  for c 0 nc
    k = add ACS_SCORE c
    v = call acg k
    if gt v bs
      sec = best
      ss = bs
      best = c
      bs = v
    else
      if gt v ss
        sec = c
        ss = v
      end
    end
  end
  call acs ACS_RBEST best
  call acs ACS_RSECOND sec
  call acs ACS_RBESTS bs
  call acs ACS_RSECS ss
  if lt bs 1
    ret 0
  end
  if le bs ss
    ret 0
  end
  r = add best 1
  ret r
endfn

; the nearest and the second nearest circuit of the last request (-1: none had a word of it)
fn ar_best -> i64
  v = call acg ACS_RBEST
  ret v
endfn

fn ar_second -> i64
  v = call acg ACS_RSECOND
  ret v
endfn

; the request the router could not place goes into the usage log as asked back
fn ar_note_asked
  call au_msg M_U_ROUTE
  r = static AC_REQ
  n = call acg ACS_REQN
  for i 0 n
    c = ld8 r i
    call au_c c
  end
  call au_c 10
endfn

; ---------------------------------------------------------------- running a circuit
; the number a step is called with. A named value is worked out here, in plain code; ACS_SKIPF is set when there is nothing
; for the step to do (no service has failed, no driver has crashed)
fn ac_arg c:i64 i:i64 -> i64
  call acs ACS_SKIPF 0
  w = call acst c i 0
  a = call acst c i 1
  ak = shr w 32
  ak = and ak 255
  if eq ak 0
    ret a
  end
  if eq a 1
    for s 0 8
      ex = call aw_svc_exists s
      if ne ex 0
        st = call aw_svc_state s
        if eq st 2
          ret s
        end
      end
    end
    call acs ACS_SKIPF 1
    ret 0
  end
  if eq a 2
    for s 0 8
      cr = call akd_crashes s
      if gt cr 0
        ret s
      end
    end
    call acs ACS_SKIPF 1
    ret 0
  end
  if eq a 3
    ret M_X_NREPAIR
  end
  if eq a 4
    ret M_X_NDRIVER
  end
  ret M_X_NCHECK
endfn

; the circuit is over: its agents go back to sleep, the ledger and the usage log get the end
fn ac_close done:i64
  c = call acg ACS_ACT
  c = sub c 1
  for id 1 8
    st = call aga id AGA_STATE
    if eq st 2
      call ag_sleep id
    end
  end
  x = 3
  if ne done 0
    x = 2
  end
  call ag_led_add 0 0 LV_CIRC c x
  call au_end done
  call acs ACS_ARMED 0
  call acs ACS_EXEC 0
endfn

fn ac_stop why:i64
  st = call acg ACS_STATE
  if eq st 0
    ret
  end
  if ge st ACT_DONE
    ret
  end
  call acs ACS_STATE ACT_STOPPED
  call acs ACS_WHY why
  call aco_msg M_CR_STOP
  k = add M_CW_NO why
  k = sub k 1
  call aco_msg k
  call aco_c 10
  v = call acg ACS_JSTOP
  v = add v 1
  call acs ACS_JSTOP v
  call ac_close 0
endfn

fn ac_finish
  call acs ACS_STATE ACT_DONE
  call aco_msg M_CR_DONE
  call aco_c 10
  v = call acg ACS_JDONE
  v = add v 1
  call acs ACS_JDONE v
  call ac_close 1
endfn

; start circuit c. how: ACH_RULE, ACH_ASKED or ACH_HAND. 0 started; 1 no such circuit, 2 another job or a question is open, 6 all agents are stopped
fn ac_begin c:i64 how:i64 -> i64
  n = call acg ACS_NCIRC
  if lt c 0
    ret 1
  end
  if ge c n
    ret 1
  end
  ns = call acc c ACC_NSTEPS
  if eq ns 0
    ret 1
  end
  st = call acg ACS_STATE
  if ne st 0
    if lt st ACT_DONE
      ret 2
    end
  end
  p = call ag_pending
  if ne p 0
    ret 2
  end
  sp = call ag_stopped
  if ne sp 0
    ret 6
  end
  ; agents that sit idle go to sleep, so that the circuit's own fit into the memory pool
  for id 1 8
    s = call aga id AGA_STATE
    if eq s 2
      call ag_sleep id
    end
  end
  x = add c 1
  call acs ACS_ACT x
  call acs ACS_CUR 0
  call acs ACS_STATE ACT_RUN
  call acs ACS_WHY 0
  call acs ACS_USED 0
  call acs ACS_EXEC 0
  call acs ACS_ARMED 0
  call acs ACS_HOW how
  call acs ACS_MCALLS 0
  call acs ACS_MMS 0
  call acs ACS_OUTN 0
  for i 0 AC_MAXS
    call ac_sst_set i 0
  end
  j = call acg ACS_JOB
  j = add j 1
  call acs ACS_JOB j
  now = call acg ACS_NOW
  call acs ACS_JOBT0 now
  call ag_led_add 0 0 LV_CIRC c 1
  ; "job 3 at 1767027000 circuit repair by rule: my computer crashed"
  call au_msg M_U_JOB
  call au_dec j
  call au_msg M_U_AT
  wl = call acg ACS_WALL
  call au_dec wl
  call au_msg M_U_CIRC
  off = call acc c ACC_NAME
  k = add ACC_NAME 1
  nl = call acc c k
  call au_txt off nl
  k = M_U_BYHAND
  if eq how ACH_RULE
    k = M_U_BYRULE
  end
  if eq how ACH_ASKED
    k = M_U_BYASK
  end
  call au_msg k
  r = static AC_REQ
  rn = call acg ACS_REQN
  for i 0 rn
    ch = ld8 r i
    call au_c ch
  end
  call acs ACS_REQN 0
  call au_c 10
  ret 0
endfn

; the next thing to do. 0: nothing (the circuit is over, or waits for the user or the model). Above 0: that agent's task holds
; the step's one call and is to be run (ag_run, or the agent's process). Below 0: a `say` step waits for words for agent -r
; (ac_say_done or ac_say_none).
fn ac_prepare -> i64
  st = call acg ACS_STATE
  if ne st ACT_RUN
    ret 0
  end
  c = call acg ACS_ACT
  c = sub c 1
  ns = call acc c ACC_NSTEPS
  lim = call acc c ACC_LIMIT
  cur = 0
  w = 0
  a = 0
  loop
    ex = call acg ACS_EXEC
    cur = call acg ACS_CUR
    if ne ex 0
      ; the harness has run this step (or it was skipped): on to the next
      cur = add cur 1
      call acs ACS_CUR cur
      call acs ACS_EXEC 0
    end
    if ge cur ns
      call ac_finish
      ret 0
    end
    used = call acg ACS_USED
    if ge used lim
      call ac_stop ACW_LIMIT
      ret 0
    end
    w = call acst c cur 0
    kind = shr w 16
    kind = and kind 255
    if eq kind ACK_SAY
      used = add used 1
      call acs ACS_USED used
      call acs ACS_STATE ACT_MODEL
      call ac_sst_set cur ACP_MODEL
      ag = and w 255
      r = sub 0 ag
      ret r
    end
    a = call ac_arg c cur
    sk = call acg ACS_SKIPF
    if eq sk 0
      break
    end
    ; nothing for this step to do: it is passed over, and its gate with it
    call ac_sst_set cur ACP_SKIP
    ag = and w 255
    t = shr w 8
    t = and t 255
    call aco_head ag t
    call aco_msg M_CR_SKIP
    call aco_c 10
    call acs ACS_STEPA 0
    call au_step_head M_U_STEP cur ag 0
    call au_c 32
    k = call agt t AGT_NAME
    call au_msg k
    call au_msg M_U_SKIP
    call au_c 10
    call acs ACS_EXEC 1
  end
  ag = and w 255
  t = shr w 8
  t = and t 255
  b = call acst c cur 2
  s = call ag_state ag
  if eq s 0
    x = call ag_wake ag
  end
  s = call ag_state ag
  if ne s 2
    call ac_sst_set cur ACP_FAIL
    sp = call ag_stopped
    if ne sp 0
      call ac_stop ACW_SWITCH
    else
      call ac_stop ACW_WAKE
    end
    ret 0
  end
  call ag_task_begin ag
  call ag_script_add t a b
  call acs ACS_STEPA a
  call acs ACS_STEPB b
  call acs ACS_ARMED 1
  now = call acg ACS_NOW
  call acs ACS_STEPT0 now
  call ac_sst_set cur ACP_NOW
  used = call acg ACS_USED
  used = add used 1
  call acs ACS_USED used
  ret ag
endfn

; ---- what the harness asks and tells (ai/agent.p calls these; nothing else should)
; may this call be made now? With no circuit running: yes. While one runs: only its current step, once, with its own numbers
fn ac_allows agent:i64 tool:i64 a:i64 b:i64 -> i64
  st = call acg ACS_STATE
  if eq st 0
    ret 1
  end
  if ge st ACT_DONE
    ret 1
  end
  if ne st ACT_RUN
    ret 0
  end
  arm = call acg ACS_ARMED
  if eq arm 0
    ret 0
  end
  c = call acg ACS_ACT
  c = sub c 1
  cur = call acg ACS_CUR
  w = call acst c cur 0
  ag = and w 255
  t = shr w 8
  t = and t 255
  if ne ag agent
    ret 0
  end
  if ne t tool
    ret 0
  end
  x = call acg ACS_STEPA
  if ne x a
    ret 0
  end
  x = call acg ACS_STEPB
  if ne x b
    ret 0
  end
  call acs ACS_ARMED 0
  ret 1
endfn

; 1 when a gate stands before the step that is being called
fn ac_gate_here agent:i64 tool:i64 -> i64
  st = call acg ACS_STATE
  if ne st ACT_RUN
    ret 0
  end
  c = call acg ACS_ACT
  c = sub c 1
  cur = call acg ACS_CUR
  w = call acst c cur 0
  g = shr w 24
  g = and g 255
  ret g
endfn

; the harness has asked the user about the current step
fn ac_note_ask agent:i64 tool:i64
  st = call acg ACS_STATE
  if ne st ACT_RUN
    ret
  end
  call acs ACS_STATE ACT_USER
  cur = call acg ACS_CUR
  call ac_sst_set cur ACP_ASK
endfn

; the user has answered
fn ac_note_answer yes:i64
  st = call acg ACS_STATE
  if ne st ACT_USER
    ret
  end
  c = call acg ACS_ACT
  c = sub c 1
  cur = call acg ACS_CUR
  w = call acst c cur 0
  ag = and w 255
  t = shr w 8
  t = and t 255
  call au_step_head M_U_STEP cur ag t
  call au_msg M_U_ASKED
  if ne yes 0
    call au_msg M_U_YES
    call au_c 10
    call acs ACS_STATE ACT_RUN
    call ac_sst_set cur ACP_NOW
    ret
  end
  call au_msg M_U_NO
  call au_c 10
  call ac_sst_set cur ACP_NO
  call aco_head ag t
  call aco_c 10
  call acs ACS_STATE ACT_RUN
  call ac_stop ACW_NO
endfn

; the harness has run a tool. When it is the current step of the circuit, the step is done: its report joins the circuit's, the
; usage log gets its line, and a `check` or `clean` step that did not pass stops the circuit here
fn ac_note_exec agent:i64 tool:i64 r:i64 fault:i64
  st = call acg ACS_STATE
  if ne st ACT_RUN
    ret
  end
  c = call acg ACS_ACT
  c = sub c 1
  cur = call acg ACS_CUR
  w = call acst c cur 0
  ag = and w 255
  t = shr w 8
  t = and t 255
  if ne ag agent
    ret
  end
  if ne t tool
    ret
  end
  ex = call acg ACS_EXEC
  if ne ex 0
    ret
  end
  call acs ACS_EXEC 1
  call acs ACS_RESV r
  call aco_head ag t
  call aco_tool
  call au_step_head M_U_STEP cur ag t
  call au_msg M_U_EQ
  call au_dec r
  call au_c 32
  now = call acg ACS_NOW
  t0 = call acg ACS_STEPT0
  d = sub now t0
  call au_dec d
  call au_msg M_U_MS
  call au_c 10
  if ne fault 0
    call ac_sst_set cur ACP_FAIL
    call ac_stop ACW_FAULT
    ret
  end
  kind = shr w 16
  kind = and kind 255
  pass = 1
  if eq kind ACK_CHECK
    if le r 0
      pass = 0
    end
  end
  if eq kind ACK_CLEAN
    if ne r 0
      pass = 0
    end
  end
  if eq pass 0
    call ac_sst_set cur ACP_FAIL
    call ac_stop ACW_CHECK
    ret
  end
  call ac_sst_set cur ACP_DONE
endfn

; ---- what the runner tells
; the step's task came back with status r (as ag_run gives it) and the harness did not run the tool: the circuit stops there.
; A step that ran, and one that waits for the user, are left as they are
fn ac_settle r:i64
  st = call acg ACS_STATE
  if ne st ACT_RUN
    ret
  end
  ex = call acg ACS_EXEC
  if ne ex 0
    ret
  end
  cur = call acg ACS_CUR
  call ac_sst_set cur ACP_FAIL
  why = ACW_REFUSED
  if eq r AGR_STOPPED
    why = ACW_SWITCH
  end
  if eq r AGR_BUDGET
    why = ACW_BUDGET
  end
  if eq r AGR_FAULT
    why = ACW_FAULT
  end
  call ac_stop why
endfn

; the runner gives up on the circuit: the user stopped it (ACW_CANCEL), or the agent's process failed (ACW_PROC).
; A circuit that waits at a gate is stopped by the user's no, not here
fn ac_abort why:i64
  st = call acg ACS_STATE
  if eq st ACT_RUN
    cur = call acg ACS_CUR
    call ac_sst_set cur ACP_FAIL
    call ac_stop why
  end
  if eq st ACT_MODEL
    cur = call acg ACS_CUR
    call ac_sst_set cur ACP_FAIL
    call ac_stop why
  end
endfn

; the model's words for the `say` step that waits: they join the report, marked as the model's, and the log gets the call
fn ac_say_done txt:buf tin:i64 tout:i64 ms:i64
  st = call acg ACS_STATE
  if ne st ACT_MODEL
    ret
  end
  c = call acg ACS_ACT
  c = sub c 1
  cur = call acg ACS_CUR
  w = call acst c cur 0
  ag = and w 255
  call aco_head ag 0
  call aco_msg M_CR_LM
  n = len txt
  if gt n 1200
    n = 1200
  end
  for i 0 n
    ch = ld8 txt i
    if lt ch 32
      ch = 32
    end
    call aco_c ch
  end
  call aco_c 10
  v = call acg ACS_MCALLS
  v = add v 1
  call acs ACS_MCALLS v
  v = call acg ACS_MMS
  v = add v ms
  call acs ACS_MMS v
  v = call acg ACS_TMCALLS
  v = add v 1
  call acs ACS_TMCALLS v
  v = call acg ACS_TMMS
  v = add v ms
  call acs ACS_TMMS v
  call au_step_head M_U_SAY cur ag 0
  call au_msg M_U_MODEL
  call au_dec tin
  call au_c 43
  call au_dec tout
  call au_msg M_U_TOK
  call au_dec ms
  call au_msg M_U_MS
  call au_c 10
  call ac_sst_set cur ACP_DONE
  call acs ACS_EXEC 1
  call acs ACS_STATE ACT_RUN
endfn

; there is no model to ask (none in the build, or it is busy): the step is passed over
fn ac_say_none
  st = call acg ACS_STATE
  if ne st ACT_MODEL
    ret
  end
  c = call acg ACS_ACT
  c = sub c 1
  cur = call acg ACS_CUR
  w = call acst c cur 0
  ag = and w 255
  call aco_head ag 0
  call aco_msg M_CR_NOLM
  call aco_c 10
  call au_step_head M_U_SAY cur ag 0
  call au_msg M_U_NOMODEL
  call au_c 10
  call ac_sst_set cur ACP_SKIP
  call acs ACS_EXEC 1
  call acs ACS_STATE ACT_RUN
endfn

; model calls and their time: of the job that runs or ran last, and of all jobs since start
fn ac_model_calls all:i64 -> i64
  if ne all 0
    v = call acg ACS_TMCALLS
    ret v
  end
  v = call acg ACS_MCALLS
  ret v
endfn

fn ac_model_ms all:i64 -> i64
  if ne all 0
    v = call acg ACS_TMMS
    ret v
  end
  v = call acg ACS_MMS
  ret v
endfn

; runs the circuit in place, where an agent's task has no process of its own (the simulator, the tests, a start without a drive)
; and no model is asked. 0 the circuit is over (ac_state says how), 1 it waits for the user (answer, then call this again)
fn ac_run -> i64
  loop
    ag = call ac_prepare
    if eq ag 0
      break
    end
    if lt ag 0
      call ac_say_none
    else
      r = call ag_run ag
      call ac_settle r
    end
  end
  st = call acg ACS_STATE
  if eq st ACT_USER
    ret 1
  end
  ret 0
endfn
