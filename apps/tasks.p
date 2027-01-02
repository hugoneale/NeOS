; apps/tasks.p: everything that runs, as one list for the System resources panel and the Task Manager. Rows are made fresh at most
; once in 15 shell ticks: the windows, then the agents, then the system's own work. Percentages are of one processor and in tenths.
; An app inside the kernel image has no processor time of its own to measure, so the desktop's time is divided among the windows by
; how much each one paints; a program outside the kernel (apps/prog.p) is measured.
const TK_KIND 0
const TK_CPU 1
const TK_KIB 2
const TK_STATE 3
const TK_WIN 4
const TK_END 5
const TK_REF 6
const TKK_SYS 0
const TKK_WIN 1
const TKK_PROG 2
const TKK_AGENT 3
const TK_MAX 40
; word 0 rows, 1 tick they were made at + 1; then 8 words a row
static TKT 2816

fn tk_add kind:i64 cpu:i64 kib:i64 state:i64 win:i64 ref:i64
  t = static TKT
  n = t.u64[0]
  if n >= TK_MAX
    ret
  end
  o = 8 + n * 8
  t.u64[o] = kind
  t.u64[o + 1] = cpu
  t.u64[o + 2] = kib
  t.u64[o + 3] = state
  t.u64[o + 4] = win
  t.u64[o + 5] = 0
  if win != 0
    t.u64[o + 5] = 1
  end
  t.u64[o + 6] = ref
  t.u64[0] = n + 1
endfn

fn tk_make
  t = static TKT
  now = gget(G_TICK) + 1
  if t.u64[1] != 0
    ; made anew with every reading of the processor too: an older list stood beside a newer total
    if t.u64[2] == sys_get(SYS_UP)
      if now - t.u64[1] < 15
        ret
      end
    end
  end
  t.u64[1] = now
  t.u64[2] = sys_get(SYS_UP)
  t.u64[0] = 0
  ; a window drawn inside the desktop has no time of its own that is measured (- 1: not shown); it is part of the desktop's
  left = sys_get(SYS_TDESK)
  sp = static SYSP
  for w 1 WMAXW
    ; a window that is closing is no longer listed, though it is still in the table while it fades
    live = wget(w, W_USED)
    if wm_dying(w) != 0
      live = 0
    end
    if live != 0
      a = wget(w, W_APP)
      cpu = 0 - 1
      kib = (app_mem(a, w) + 1023) / 1024
      kind = TKK_WIN
      state = 1
      if wget(w, W_MIN) != 0
        state = 0
      end
      if ua_get(w, UA_ST) == US_RUN
        kind = TKK_PROG
        p = ua_get(w, UA_PID) & 31
        cpu = sp.u64[p * 2]
        kib = sp.u64[p * 2 + 1]
      end
      if ua_get(w, UA_ST) == US_DEAD
        state = 3
      end
      tk_add(kind, cpu, kib, state, w, a)
    end
  end
  n = agx_count()
  for i 0 n
    s = agx_state(i)
    state = 0
    if s == 2
      state = 1
    end
    if s == 4
      state = 2
    end
    if agx_paused(i) != 0
      state = 3
    end
    tk_add(TKK_AGENT, 0, 0, state, 0, i)
  end
  if sys_get(SYS_OK) != 0
    tk_add(TKK_SYS, imax(left, 0), 0, 1, 0, AT_TK_DESK)
    tk_add(TKK_SYS, sys_get(SYS_TNET), 0, sys_get(SYS_LINK), 0, AT_TK_NET)
    tk_add(TKK_SYS, sys_get(SYS_TUSB), 0, 1, 0, AT_TK_USB)
  end
endfn

fn tk_count -> i64
  tk_make()
  t = static TKT
  ret t.u64[0]
endfn

fn tk_get i:i64 f:i64 -> i64
  t = static TKT
  if i >= t.u64[0]
    ret 0
  end
  ret t.u64[8 + i * 8 + f]
endfn

fn tk_name i:i64 dst:buf -> i64
  kind = tk_get(i, TK_KIND)
  r = tk_get(i, TK_REF)
  if kind == TKK_AGENT
    ret agx_name(r, dst)
  end
  if kind == TKK_SYS
    b = static ATB
    n = atext(r)
    for k 0 n
      dst[k] = b[k]
    end
    ret n
  end
  ret app_name(r, dst)
endfn

; end row i: 1 when it is closing. An app with unsaved work asks first, as with its close button
fn tk_end i:i64 -> i64
  if tk_get(i, TK_END) == 0
    ret 0
  end
  w = tk_get(i, TK_WIN)
  wm_close(w)
  tk_stale()
  ret 1
endfn

; a window has just been closed: the list is made anew the next time it is asked for, and not at its next turn
fn tk_stale
  t = static TKT
  t.u64[1] = 0
endfn

; what the Reflex Engine (the JEPA-style model) sees and proposes: 0 workload (0 interactive, 1 batch, 2 idle), 1 anomaly level,
; 2 how far off its last prediction was (65536 is one), 3 time slice in ms, 4 prefetch depth,
; 5 processor speed (0 low, 1 balanced, 2 high). It only proposes: nothing here is applied yet
fn rfx_get k:i64 -> i64
  ret rx_get(k)
endfn
