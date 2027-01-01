; The agents' language-model brain as a Linux program: the same code path as the desktop (agx_ask, then vega_tick and agx_tick
; every "shell tick" until the answer is whole), with the model read from /tmp/neos.nem. tests/test_agent_model.py feeds it the
; 20 fixed requests and scores the answers.
;   stdin    one request a line: "<agent 0..4> <words>"
;   stdout   Q <agent> <how> <tool> <number> <second number> <prompt tokens> <answer tokens> <result> <waits for the user> <ticks>
;            A <the model's own words>
; how: 1 the model chose the tool, 2 the fixed steps ran (no model), 3 the fixed steps ran (the answer named no tool).
static TO 8192
static TS 64
static IN 16384
static PATHB 32
static ANS 512

fn to_c c:i64
  s = static TS
  n = ld64 s 0
  if lt n 8000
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

fn to_num v:i64
  call to_c 32
  call to_dec v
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

; the desktop's kernel log: none here
fn klog_total -> i64
  ret 0
endfn

fn klog_byte i:i64 -> i64
  ret 0
endfn

fn rd_model -> i64 !os
  m = static MODEL
  p = static PATHB
  tot = len m
  if le tot 4096
    ret 0
  end
  st64 p 0 0x6f656e2f706d742f
  st64 p 1 0x6d656e2e73
  s = slice p 0 14
  fd = syscall 2 s 0
  if lt fd 0
    ret 0
  end
  n = 0
  while lt n tot
    r0 = sub tot n
    if gt r0 1048576
      r0 = 1048576
    end
    s2 = slice m n r0
    r = syscall 0 fd s2
    if le r 0
      break
    end
    n = add n r
  end
  ret n
endfn

fn rd_all -> i64 !os
  b = static IN
  n = 0
  loop
    s = slice b n 4096
    r = syscall 0 0 s
    if le r 0
      break
    end
    n = add n r
    if gt n 12000
      break
    end
  end
  ret n
endfn

fn main -> i64 !os
  got = call rd_model
  ok = call mdl_init
  call vg_set 7 ok
  call vg_set 0 0
  call vg_set 2 0
  call agx_start
  n = call rd_all
  b = static IN
  an = static ANS
  p = 0
  while lt p n
    ; one line: the agent's digit, a space, the words
    e = p
    while lt e n
      c = ld8 b e
      if eq c 10
        break
      end
      e = add e 1
    end
    l = sub e p
    if gt l 2
      i = ld8 b p
      i = sub i 48
      q = add p 2
      tl = sub l 2
      t = slice b q tl
      r = call agx_ask i t
      ticks = 0
      while eq r 5
        call vega_tick
        call agx_tick
        ticks = add ticks 1
        th = call agx_thinking
        if eq th 0
          r = 0
        end
        if gt ticks 2000
          r = 7
        end
      end
      how = call agx_how
      tool = 0
      a = 0
      a2 = 0
      u = static AGU
      if eq how 1
        tool = ld64 u 8
        a = ld64 u 9
        a2 = call ag_parsed_arg2
      end
      pt = call aglm_prompt_tokens
      at = call aglm_answer_tokens
      res = ld64 u 3
      pend = call agx_pending
      call to_c 81
      call to_num i
      call to_num how
      call to_num tool
      call to_num a
      call to_num a2
      call to_num pt
      call to_num at
      call to_num res
      call to_num pend
      call to_num ticks
      call to_c 10
      call to_c 65
      call to_c 32
      m = call aglm_answer an 400
      for k 0 m
        c = ld8 an k
        if eq c 10
          c = 124
        end
        call to_c c
      end
      call to_c 10
      call flush
      if ne pend 0
        ; the test is the user here, and says no
        r = call agx_approve 0
      end
    end
    p = add e 1
  end
  ret 0
endfn
