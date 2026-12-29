; shell/agentproc.p: an agent's task runs in a process of its own (ROADMAP 5.9). The program is prog/agent.p: it knows the steps of
; each agent and asks for every tool through system call 21. The harness stays here, on the desktop's side: the mandate, the question
; to the user, the ledger and the one switch (ai/agent.p). The process can only ask; it is bound to one agent and cannot speak for another.
; A process that fails, runs on without asking, or keeps asking beyond its limits is ended, the agent is put to sleep, the ledger
; says so and the desktop carries on.
;   AGP: 0 the process, 1 its generation, 2 the agent, 3 the mode (0 its own steps, 1 the step a model chose; 2 to 4 misbehave on
;        purpose, for the test), 4 it said it has ended, 5 with this result, 6 calls it made, 7 free,
;        8 tasks started, 9 processes that failed, 10 processes that were stopped, 11 how the last one ended (0 well, 1 failed, 2 too long, 3 too many calls)
const AGP_TICKS 200
const AGP_CALLS 40
static AGP 128

; is pid the agent process that runs now
fn agp_is pid:i64 -> i64
  g = static AGP
  p = ld64 g 0
  r = 0
  if eq p pid
    if ne pid 0
      a = ld64 g 1
      b = call pget pid P_GEN
      if eq a b
        r = 1
      end
    end
  end
  ret r
endfn

; who am I: the agent, the mode and the step to go on from
fn ud_ag_me pid:i64 -> i64
  ok = call agp_is pid
  if eq ok 0
    ret 0
  end
  g = static AGP
  r = ld64 g 2
  m = ld64 g 3
  m = shl m 8
  r = or r m
  c = call ag_g AGS_SCRC
  c = shl c 16
  r = or r c
  ret r
endfn

; the step a model chose for this task: k 0 the tool, 1 and 2 its numbers; 0 when there is none left
fn ud_ag_step pid:i64 k:i64 -> i64
  ok = call agp_is pid
  if eq ok 0
    ret 0
  end
  c = call ag_g AGS_SCRC
  n = call ag_g AGS_SCRN
  if ge c n
    ret 0
  end
  s = static AG_SCR
  i = mul c 3
  i = add i k
  r = ld64 s i
  ret r
endfn

; the process asks for a tool. The harness decides as for any call
fn ud_ag_tool pid:i64 tool:i64 a:i64 b:i64 -> i64
  ok = call agp_is pid
  if eq ok 0
    ret AGR_NOTOWNER
  end
  g = static AGP
  c = ld64 g 6
  c = add c 1
  st64 g 6 c
  if ugt c AGP_CALLS
    ret AGR_BUDGET
  end
  id = ld64 g 2
  c = call ag_g AGS_SCRC
  c = add c 1
  call ag_s AGS_SCRC c
  r = call ag_call id tool a b
  ret r
endfn

fn ud_ag_end pid:i64 r:i64 -> i64
  ok = call agp_is pid
  if eq ok 0
    ret 0
  end
  g = static AGP
  st64 g 4 1
  st64 g 5 r
  ret 1
endfn

fn agp_mark c:i64 !hw
  outb 0xe9 123
  outb 0xe9 c
endfn

; run agent id's task in a process and wait for it. mode 0: the agent's own steps; 1: the step a model chose; -1: go on after the user's answer.
; Returns what ag_run returns: 0 finished, 1 waiting for the user, otherwise the status that stopped it
fn agp_run id:i64 mode:i64 -> i64 !hw
  g = static AGP
  again = 0
  if eq mode -1
    again = 1
    mode = ld64 g 3
    if ugt mode 1
      mode = 0
    end
  else
    m = call agx_fault_take
    if ne m 0
      mode = m
    end
  end
  n = 0
  on = call ua_on
  if ne on 0
    n = call uw_load PROG_AGENT
  end
  if lt n 40
    ; no programs here (a start without a drive): the task runs in place, as it did before agents had processes
    st64 g 11 0
    x = mode
    if ne again 0
      x = 1
    end
    r = call agx_inplace id x
    ret r
  end
  pid = 0
  if ge n 40
    f = call irq_save
    pid = call proc_create_img n -1
    if gt pid 0
      call uv_set pid UV_MAY MAY_AGENT
      call ud_root_set pid 0
      call pset pid P_TERM 1
      x = call pget pid P_GEN
      st64 g 0 pid
      st64 g 1 x
    end
    call irq_restore f
  end
  if le pid 0
    call ag_led_add id 0 LV_STOPPED 0 0
    call ao_reset
    call ao_msg M_R_AGNOPROC
    ret AGR_STOPPED
  end
  st64 g 2 id
  st64 g 3 mode
  st64 g 4 0
  st64 g 5 0
  st64 g 6 0
  x = ld64 g 8
  x = add x 1
  st64 g 8 x
  call agp_mark 97
  t0 = call ticks_now
  spent = 0
  over = 0
  rqd = static URQD
  loop
    ok = call agp_is pid
    s = call pget pid P_STATE
    if eq ok 0
      break
    end
    if ne s PS_RUN
      break
    end
    e = ld64 g 4
    if ne e 0
      break
    end
    rq = call uv_get pid UV_RQ
    if eq rq 1
      nr = call uv_get pid UV_RQNR
      r = E_ACCES
      if eq nr SYS_DESK
        op = call uv_get pid UV_A1
        nn = call uv_get pid UV_A2
        o = shl pid 12
        dat = slice rqd o 4096
        ta = call ticks_now
        r = call ud_call pid op dat nn
        tb = call ticks_now
        tb = sub tb ta
        spent = add spent tb
      end
      call usrv_done pid r
    else
      now = call ticks_now
      x = sub now t0
      x = sub x spent
      if ugt x AGP_TICKS
        over = 2
        break
      end
      c = ld64 g 6
      if ugt c AGP_CALLS
        over = 3
        break
      end
      call usrv_wait_for pid
    end
  end
  e = ld64 g 4
  s = call pget pid P_STATE
  code = call pget pid P_EXIT
  ok = call agp_is pid
  st64 g 0 0
  if ne ok 0
    if eq s PS_RUN
      call proc_kill pid -1
    end
  end
  if ne e 0
    r = ld64 g 5
    st64 g 11 0
    if eq r 0
      d = call aga id AGA_DONE
      d = add d 1
      call aga_set id AGA_DONE d
    end
    call agp_mark 101
    ret r
  end
  if ne over 0
    st64 g 11 over
    x = ld64 g 10
    x = add x 1
    st64 g 10 x
    call ag_led_add id 0 LV_STOPPED over 0
    call ag_sleep id
    call ao_reset
    if eq over 2
      call ao_msg M_R_AGLONG
    else
      call ao_msg M_R_AGMANY
    end
    call agp_mark 115
    ret AGR_STOPPED
  end
  ; it is gone and never said it had ended: it failed
  st64 g 11 1
  x = ld64 g 9
  x = add x 1
  st64 g 9 x
  call ag_led_add id 0 LV_FAULT 0 code
  fl = call aga id AGA_FAIL
  fl = add fl 1
  call aga_set id AGA_FAIL fl
  pn = call aga id AGA_PANIC
  call ag_s AGS_PANIC pn
  call ag_sleep id
  call ao_reset
  call ao_msg M_R_AGFAULT
  call agp_mark 102
  ret AGR_FAULT
endfn

; every round of the desktop (uw_tick): a task that waits gets its process now
fn agp_pump !hw
  call agx_proc_on
  x = call agx_proc_want
  if eq x 0
    ret
  end
  id = and x 255
  mode = shr x 8
  mode = sub mode 2
  r = call agp_run id mode
  g = static AGP
  l = ld64 g 11
  call agx_proc_done id r l
endfn
