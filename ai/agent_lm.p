; The language-model brain of the Bedrock agents: glue between the harness (ai/agent.p) and VEGA's generation loop (ai/vega.p).
; The model is asked for ONE line, "TOOL name number"; ag_parse_action turns it into a call for a tool the agent owns, or into nothing.
; A model that rambles, names another agent's tool or is not installed gives no call, never a guess.
;   aglm_begin agent task:buf   build the prompt (tools of that agent + the task text) and start generating; returns 1, 0 without a model
;   (the shell keeps calling vega_tick; vega_busy() is 0 when the answer is complete)
;   aglm_finish agent           read the answer, append the call to the agent's script; returns the tool id (0 = no usable answer)
; Then ag_run executes the script as for the scripted brain; a tool's report (AG_OUT) can be given back to the model as the next task text.
; VG_ST word 14 holds where the answer starts in the transcript.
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
  call lm_reset
  call vg_set 3 0
  call vg_set 4 cnt
  call vg_set 6 0
  call vg_set 8 2
  call vg_set 9 24
  start = call vg_get 2
  call vg_set 14 start
  call vg_set 0 1
  ret 1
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
  call ag_script_add tool a 0
  ret tool
endfn
