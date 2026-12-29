; prog/agent.p: an agent's task as a process of its own, in core P-Type. It has no window and no files. All it can do is ask the
; desktop for one of its tools (system call 21: ag_me, ag_step, ag_tool, ag_end); the harness there decides whether the tool runs,
; asks the user or refuses, and writes the ledger (ai/agent.p, shell/agentproc.p).
; Modes 2 to 4 misbehave on purpose, for the test that such a process is stopped: 2 fails, 3 runs on without asking, 4 asks for
; a tool that is not its own, without end.

; the fixed steps of agent id: step c, part k (0 the tool, 1 and 2 its numbers); tool 0 ends the task
fn step_of id:i64 c:i64 k:i64 -> i64
  t = 0
  a = 0
  if eq id AG_QUACK
    if eq c 0
      t = TL_JOURNAL
      a = 4
    end
    if eq c 1
      t = TL_REPRO
    end
  end
  if eq c 0
    if eq id AG_GREMLIN
      t = TL_TESTRUN
    end
    if eq id AG_WRENCH
      t = TL_SVCSTAT
      a = -1
    end
    if eq id AG_HERALD
      t = TL_SUMMARISE
    end
    if eq id AG_KESTREL
      t = TL_DIAGNOSE
      a = 1
    end
  end
  if eq k 0
    ret t
  end
  if eq k 1
    ret a
  end
  ret 0
endfn

fn main -> i64 !os
  me = call ag_me
  id = and me 255
  mode = shr me 8
  mode = and mode 255
  c = shr me 16
  if eq id 0
    ret 1
  end
  if eq mode 2
    z = sub id id
    x = div 7 z
    ret x
  end
  if eq mode 3
    x = 0
    loop
      x = add x 1
    end
  end
  if eq mode 4
    loop
      r = call ag_tool TL_SVCRESTART 0 0
    end
  end
  t = 0
  a = 0
  b = 0
  loop
    if eq mode 1
      t = call ag_step 0
      a = call ag_step 1
      b = call ag_step 2
    else
      t = call step_of id c 0
      a = call step_of id c 1
      b = call step_of id c 2
    end
    if eq t 0
      break
    end
    r = call ag_tool t a b
    c = add c 1
    if eq r AGR_ASK
      x = call ag_end 1
      ret 0
    end
    if gt r AGR_DENIED
      x = call ag_end r
      ret 0
    end
  end
  x = call ag_end 0
  ret 0
endfn
