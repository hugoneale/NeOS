; The language-model brain of the Bedrock agents: glue between the harness (ai/agent.p) and VEGA's generation loop (ai/vega.p).
; The model is asked for ONE line, "TOOL name number"; ag_parse_action turns it into a call for a tool the agent owns, or into nothing.
; A model that rambles, names another agent's tool or is not installed gives no call, never a guess.
;   aglm_begin agent task:buf   build the prompt (tools of that agent + the request) and start generating; returns 1, 0 without a model
;   (the shell keeps calling vega_tick)
;   aglm_poll                   1 when the answer is whole: the model stopped, or it has written its first line (generation is cut there)
;   aglm_finish agent           read the answer, append the call to the agent's script; returns the tool id (0 = no usable answer)
; Then ag_run executes the script as for the scripted brain: the mandate, the question to the user and the ledger are the harness's,
; whoever chose the tool. Nothing in this file runs a tool, answers a question or touches the one switch (docs/RULES.md, rule 6);
; shell/agentui.p drives it (agx_ask, agx_tick).
; VG_ST word 14 holds where the answer starts in the transcript, 18 the prompt's token count, 19 the answer's.
static AGLM_SYS 1024

fn aglm_begin agent:i64 task:buf -> i64
  ok = call vega_present
  if eq ok 0
    ret 0
  end
  busy = call vega_busy
  if ne busy 0
    ret 0
  end
  sys = static AGLM_SYS
  sl = slice sys 0 1024
  sn = call ag_prompt agent sl
  usr = static VG_USR
  n = len task
  if gt n 1500
    n = 1500
  end
  for i 0 n
    c = ld8 task i
    st8 usr i c
  end
  s = slice sys 0 sn
  u = slice usr 0 n
  cnt = call lm_chat s sn u n
  call mdl_reset
  call vg_set 3 0
  call vg_set 4 cnt
  call vg_set 6 0
  call vg_set 8 2
  call vg_set 9 24
  call vg_set 18 cnt
  call vg_set 19 0
  ; the transcript shows who is answering: "Quack: "
  nm = call aga agent AGA_NAME
  k = call ag_msg nm
  m = static AG_MSG
  for i 0 k
    c = ld8 m i
    call vg_put c
  end
  call vg_put 58
  call vg_put 32
  start = call vg_get 2
  call vg_set 14 start
  call vg_set 0 1
  ret 1
endfn

; 1 when the answer can be read. One line is all that is asked for, so generation is cut at the end of the first line
; that has anything on it: every further step would cost seconds and change nothing.
fn aglm_poll -> i64
  busy = call vega_busy
  if eq busy 0
    ret 1
  end
  if ne busy 2
    ret 0
  end
  o = static VG_OUT
  n = call vg_get 2
  st = call vg_get 14
  if lt n st
    ; the transcript started again in the middle: nothing usable will come of it
    call vega_stop
    ret 1
  end
  seen = 0
  i = st
  while lt i n
    c = ld8 o i
    if eq c 10
      if ne seen 0
        g = call vg_get 6
        call vg_set 19 g
        call vega_stop
        ret 1
      end
    else
      if ne c 32
        seen = 1
      end
    end
    i = add i 1
  end
  ret 0
endfn

; the model's answer as it stands in the transcript: copies up to max bytes into dst, returns the length
fn aglm_answer dst:buf max:i64 -> i64
  o = static VG_OUT
  n = call vg_get 2
  st = call vg_get 14
  if ge st n
    ret 0
  end
  m = sub n st
  if gt m max
    m = max
  end
  for i 0 m
    j = add st i
    c = ld8 o j
    st8 dst i c
  end
  ret m
endfn

; tokens the model read (the prompt) and wrote (the answer) for the last request
fn aglm_prompt_tokens -> i64
  v = call vg_get 18
  ret v
endfn

; milliseconds the model took for the last request (0 without a clock)
fn aglm_ms -> i64
  v = call vg_get 21
  ret v
endfn

fn aglm_answer_tokens -> i64
  v = call vg_get 19
  if eq v 0
    v = call vg_get 6
  end
  ret v
endfn

fn aglm_finish agent:i64 -> i64
  o = static VG_OUT
  n = call vg_get 2
  st = call vg_get 14
  if ge st n
    ret 0
  end
  m = sub n st
  t = slice o st m
  tool = call ag_parse_action agent t
  if eq tool 0
    ret 0
  end
  a = call ag_parsed_arg
  b = call ag_parsed_arg2
  nd = call ag_parsed_digits
  if eq nd 0
    ; "TOOL svc_status" with no number means every service, as the fixed steps ask it
    if eq tool TL_SVCSTAT
      a = -1
    end
  end
  call ag_script_add_lm tool a b
  ret tool
endfn

; ---------------------------------------------------------------- words for a circuit's `say` step (roadmap C.4)
; The one other thing the model is asked for: the report of the step before, put into plain words. Its answer is text for the
; circuit's report (ac_say_done, called by shell/agentui.p) and can do nothing: it is not read as a tool.
;   aglm_say_begin agent report:buf   1 when the model has started, 0 without a model or while it is busy
;   aglm_say_poll                     1 when the words are whole (the model stopped, or two lines are written)
fn aglm_say_begin agent:i64 report:buf -> i64
  ok = call vega_present
  if eq ok 0
    ret 0
  end
  busy = call vega_busy
  if ne busy 0
    ret 0
  end
  sys = static AGLM_SYS
  sl = slice sys 0 1024
  p = call ag_cat M_PR_HEAD sl 0
  nm = call aga agent AGA_NAME
  p = call ag_cat nm sl p
  p = call ag_cat M_PR_SAY sl p
  usr = static VG_USR
  n = len report
  if gt n 1200
    n = 1200
  end
  for i 0 n
    c = ld8 report i
    st8 usr i c
  end
  s = slice sys 0 p
  u = slice usr 0 n
  cnt = call lm_chat s p u n
  call mdl_reset
  call vg_set 3 0
  call vg_set 4 cnt
  call vg_set 6 0
  call vg_set 8 2
  call vg_set 9 60
  call vg_set 18 cnt
  call vg_set 19 0
  k = call ag_msg nm
  m = static AG_MSG
  for i 0 k
    c = ld8 m i
    call vg_put c
  end
  call vg_put 58
  call vg_put 32
  start = call vg_get 2
  call vg_set 14 start
  call vg_set 0 1
  ret 1
endfn

fn aglm_say_poll -> i64
  busy = call vega_busy
  if eq busy 0
    ret 1
  end
  if ne busy 2
    ret 0
  end
  o = static VG_OUT
  n = call vg_get 2
  st = call vg_get 14
  if lt n st
    call vega_stop
    ret 1
  end
  lines = 0
  seen = 0
  i = st
  while lt i n
    c = ld8 o i
    if eq c 10
      if ne seen 0
        lines = add lines 1
        seen = 0
      end
    else
      if ne c 32
        seen = 1
      end
    end
    i = add i 1
  end
  if ge lines 2
    g = call vg_get 6
    call vg_set 19 g
    call vega_stop
    ret 1
  end
  ret 0
endfn
