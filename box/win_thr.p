; box/win_thr.p: threads, locks and time for the program in the box (after box/win_crt.p, before box/win_file.p).
; All threads of a program share the one processor its box has, so two of them never run in the same moment. One is the thread
; that runs: its registers are in WBC. The others wait in WQT with theirs. The host changes threads when one waits, ends or gives
; way, and when one has had WB_TURN ticks. The kernel knows nothing of it.
; The floating point registers belong to the box's process. The host is P-Type and never touches them, so they stay the last
; thread's until the program's side changes them: a stub of its own (wq_fpu) stores them in one thread's block and loads another's.
const WQ_N 32
const WQ_WORDS 128
; words of a thread: 0 to 23 its registers, then these. 64 to 127 are the handles it waits for
const WQ_STATE 24
const WQ_TEB 25
const WQ_BLOCK 26
const WQ_OBJ 27
const WQ_UNTIL 28
const WQ_KIND 29
const WQ_A 30
const WQ_B 31
const WQ_RES 32
const WQ_WOKEN 33
const WQ_MODE 34
const WQ_HELD 35
const WQ_FREE 0
const WQ_READY 1
const WQ_WAITS 2
; what a thread waits for
const WK_TIME 0
const WK_OBJ 1
const WK_CS 2
const WK_SRWX 3
const WK_SRWS 4
const WK_COND 5
const WK_LOCK 6
const WK_DEPTH 7
const WK_IN 8
static WQT 32768
; what a handle names, eight words each: 0 the kind, 1 signalled (a semaphore: how many), 2 stays signalled (a semaphore: the most;
; a thread: what it left with), 3 the owner + 1 (a mutex; a thread: itself + 1), 4 how often it is held, 5 how many handles,
; 6 its owner ended without giving it back
const WO_N 128
const WO_THREAD 1
const WO_EVENT 2
const WO_MUTEX 3
const WO_SEM 4
static WQO 8192
; 0 the thread that runs, 1 how many there are, 2 it gives way, 3 the tick its turn began, 4 whose floating point registers are in
; the processor, 5 the TlsAlloc places taken, 8 to 15 the thread that owns each depth of WB_DEPTH, 16 the clock's rate, 17 where
; it began, 18 the last time told, 19 the date and time the program started (seconds since 1970; 0 not known), 24 the tick then, 20 to 23 the program's thread data (.tls): where it stands, how long, how long with its zeros
static WQG 256
; the locks the C library keeps for itself (_lock): the owner + 1 and how often, for 64
static WQL 1024
; the registers a floating point change runs with
static WQF 192
const WBF_FPRET 0xfffd
const WQ_FPAREA 0xc00
const WQ_FPNONE 0xa00

fn wq_get t:i64 k:i64 -> i64
  q = static WQT
  ret q.u64[t * WQ_WORDS + k]
endfn

fn wq_set t:i64 k:i64 v:i64
  q = static WQT
  q.u64[t * WQ_WORDS + k] = v
endfn

fn wo_get o:i64 k:i64 -> i64
  q = static WQO
  ret q.u64[o * 8 + k]
endfn

fn wo_set o:i64 k:i64 v:i64
  q = static WQO
  q.u64[o * 8 + k] = v
endfn

fn wq_g k:i64 -> i64
  g = static WQG
  ret g.u64[k]
endfn

fn wq_gs k:i64 v:i64
  g = static WQG
  g.u64[k] = v
endfn

; what GetCurrentThreadId says of thread t
fn wq_id t:i64 -> i64
  ret t * 4 + 8
endfn

fn wq_err e:i64 !hw
  s = static WB
  wp32(s.u64[WB_CTEB] + 0x68, e)
endfn

; ---- the things handles name
fn wo_new kind:i64 -> i64
  for o 0 WO_N
    if wo_get(o, 0) == 0
      for k 0 8
        wo_set(o, k, 0)
      end
      wo_set(o, 0, kind)
      wo_set(o, 5, 1)
      ret o
    end
  end
  ret -1
endfn

fn wo_h o:i64 -> i64
  ret 0x1000 + o * 4
endfn

; the thing behind handle h, or -1. -2 is the thread that asks
fn wo_of h:i64 -> i64
  if h == -2
    ret wq_get(wq_g(0), WQ_OBJ)
  end
  if h & 3 != 0
    ret -1
  end
  o = (h - 0x1000) >> 2
  if o u>= WO_N
    ret -1
  end
  if wo_get(o, 0) == 0
    ret -1
  end
  if wo_get(o, 5) == 0
    ret -1
  end
  ret o
endfn

; one handle less; the thing goes with its last, a thread's only when the thread has ended as well
fn wo_drop o:i64
  n = wo_get(o, 5) - 1
  wo_set(o, 5, n)
  if n <= 0
    if wo_get(o, 0) == WO_THREAD
      if wo_get(o, 1) == 0
        ret
      end
    end
    wo_set(o, 0, 0)
  end
endfn

; would thing o let thread t go on?
fn wo_ready o:i64 t:i64 -> i64
  k = wo_get(o, 0)
  if k == WO_MUTEX
    w = wo_get(o, 3)
    if w == 0
      ret 1
    end
    if w == t + 1
      ret 1
    end
    ret 0
  end
  if k == 0
    ret 0
  end
  if wo_get(o, 1) != 0
    ret 1
  end
  ret 0
endfn

; it does, and that changes it. 0x80 when it is a mutex whose owner ended with it
fn wo_take o:i64 t:i64 -> i64
  k = wo_get(o, 0)
  if k == WO_EVENT
    if wo_get(o, 2) == 0
      wo_set(o, 1, 0)
    end
  end
  if k == WO_SEM
    wo_set(o, 1, wo_get(o, 1) - 1)
  end
  if k == WO_MUTEX
    wo_set(o, 3, t + 1)
    wo_set(o, 4, wo_get(o, 4) + 1)
    if wo_get(o, 6) != 0
      wo_set(o, 6, 0)
      ret 0x80
    end
  end
  ret 0
endfn

; ---- waiting. Has what thread t waits for come (or its time run out)? Then it is taken, WQ_RES says how it went, and 1
fn wq_poll t:i64 -> i64 !hw !os
  late = 0
  u = wq_get(t, WQ_UNTIL)
  if u != -1
    now = syscall 6
    if now >= u
      late = 1
    end
  end
  k = wq_get(t, WQ_KIND)
  a = wq_get(t, WQ_A)
  if k == WK_TIME
    ret late
  end
  if k == WK_OBJ
    all = wq_get(t, WQ_B)
    n = 0
    for i 0 a
      o = wq_get(t, 64 + i)
      if wo_ready(o, t) != 0
        n += 1
        if all == 0
          wq_set(t, WQ_RES, i + wo_take(o, t))
          ret 1
        end
      end
    end
    if all != 0
      if n == a
        r = 0
        for i 0 a
          r = r | wo_take(wq_get(t, 64 + i), t)
        end
        wq_set(t, WQ_RES, r)
        ret 1
      end
    end
    if late != 0
      wq_set(t, WQ_RES, 0x102)
      ret 1
    end
    ret 0
  end
  if k == WK_COND
    go = wq_get(t, WQ_WOKEN)
    if go == 0
      if late == 0
        ret 0
      end
      ; too late: told so once it has its lock back
      wq_set(t, WQ_RES, 0)
      wp32(wq_get(t, WQ_TEB) + 0x68, 1460)
    end
    k = wq_get(t, WQ_MODE)
    a = wq_get(t, WQ_B)
    wq_set(t, WQ_KIND, k)
    wq_set(t, WQ_A, a)
    wq_set(t, WQ_UNTIL, -1)
  end
  if k == WK_CS
    ; the program's own 40 bytes, as Windows lays them out: at 12 how often it is held, at 16 by which thread
    if wg64(a + 16) != 0
      ret 0
    end
    wp64(a + 16, wq_id(t))
    wp32(a + 12, 1)
    ret 1
  end
  if k == WK_SRWX
    if wg64(a) != 0
      ret 0
    end
    wp64(a, 1)
    ret 1
  end
  if k == WK_SRWS
    v = wg64(a)
    if v & 1 != 0
      ret 0
    end
    wp64(a, v + 16)
    ret 1
  end
  if k == WK_LOCK
    l = static WQL
    if l.u64[a * 2] != 0
      ret 0
    end
    l.u64[a * 2] = t + 1
    l.u64[a * 2 + 1] = 1
    ret 1
  end
  if k == WK_IN
    ret wy_ready(a)
  end
  if k == WK_DEPTH
    s = static WB
    if s.u64[WB_DEPTH] == a
      ret 1
    end
  end
  ret 0
endfn

; thread t waits: may it go on now?
fn wq_try t:i64 !hw !os
  if wq_get(t, WQ_STATE) == WQ_WAITS
    if wq_poll(t) != 0
      wq_set(t, WQ_STATE, WQ_READY)
      wq_set(t, 14, wq_get(t, WQ_RES))
    end
  end
endfn

; something was given back or signalled: whoever waited for it has it at once, before the thread that gave it goes on. A second
; signal in the same turn then finds the next one waiting, as on Windows
fn wq_kick !hw !os
  if wq_g(1) > 1
    t = wq_g(0)
    for i 1 WQ_N
      wq_try((t + i) & 31)
    end
  end
endfn

; when `ms` thousandths of a second are over, in ticks; -1 never
fn wq_until ms:i64 -> i64 !os
  ms = ms & 0xffffffff
  if ms == 0xffffffff
    ret -1
  end
  now = syscall 6
  ret now + (ms + 9) / 10
endfn

; the thread that runs waits for a of kind k until tick u; res is what it is told when a lock comes. It goes on at once when
; that is there already
fn wq_wait k:i64 a:i64 b:i64 u:i64 res:i64 -> i64 !hw !os
  c = static WBC
  t = wq_g(0)
  wq_set(t, WQ_KIND, k)
  wq_set(t, WQ_A, a)
  wq_set(t, WQ_B, b)
  wq_set(t, WQ_UNTIL, u)
  wq_set(t, WQ_RES, res)
  wq_set(t, WQ_WOKEN, 0)
  if k != WK_COND
    if wq_poll(t) != 0
      c.u64[14] = wq_get(t, WQ_RES)
      ret 1
    end
  end
  wq_set(t, WQ_STATE, WQ_WAITS)
  ret 1
endfn

; ---- changing threads
; the floating point registers into the block at address a, and those of the block at address b into the processor
fn wq_fpu a:i64 b:i64 -> i64 !hw !os
  s = static WB
  f = static WQF
  for i 0 24
    f.u64[i] = 0
  end
  f.u64[14] = a
  f.u64[12] = b
  f.u64[16] = s.u64[WB_STUBS] + s.u64[WB_NST] * 8 + 48
  f.u64[19] = a
  fa = addr f
  ; four instructions. The stub stands where the program could write, so it gets no more than a few turns
  for i 0 4
    f.u64[21] = WB_TURN
    why = syscall 41 fa
    if why == 1
      ret 0
    end
    if why != 3 break
  end
  x = wb_bad(b)
  ret 1
endfn

; the next thread that can go on has the processor: 0, or 1 when the program has ended (somebody stopped it)
fn wq_next -> i64 !hw !os
  s = static WB
  c = static WBC
  q = static WQT
  t = wq_g(0)
  if wq_get(t, WQ_STATE) != WQ_FREE
    for i 0 21
      q.u64[t * WQ_WORDS + i] = c.u64[i]
    end
  end
  n = -1
  loop
    ; the one that ran comes last
    for i 1 33
      k = (t + i) & 31
      wq_try(k)
      if wq_get(k, WQ_STATE) == WQ_READY
        if wq_get(k, WQ_HELD) == 0
          n = k
          break
        end
      end
    end
    if n >= 0 break
    ; all wait: the processor is somebody else's for a tick, and the window still answers
    x = syscall 3 1
    if wb_idle() != 0
      s.u64[WB_WHY] = WBW_STOP
      s.u64[WB_STATUS] = WBX_STOP
      ret 1
    end
  end
  for i 0 21
    c.u64[i] = q.u64[n * WQ_WORDS + i]
  end
  s.u64[WB_CTEB] = wq_get(n, WQ_TEB)
  now = syscall 6
  wq_gs(0, n)
  wq_gs(2, 0)
  wq_gs(3, now)
  p = wq_g(4)
  if p != n
    a = s.u64[WB_TEB] + WQ_FPNONE
    if p >= 0
      a = wq_get(p, WQ_TEB) + WQ_FPAREA
    end
    wq_gs(4, n)
    ret wq_fpu(a, s.u64[WB_CTEB] + WQ_FPAREA)
  end
  ret 0
endfn

; after every question and every turn: does another thread run now? 1 when the program has ended
fn wq_turn -> i64 !hw !os
  t = wq_g(0)
  go = 0
  if wq_get(t, WQ_STATE) != WQ_READY
    go = 1
  end
  if wq_get(t, WQ_HELD) != 0
    go = 1
  end
  if wq_g(1) > 1
    if wq_g(2) != 0
      go = 1
    end
    now = syscall 6
    if now - wq_g(3) >= WB_TURN
      go = 1
    end
  end
  if go == 0
    ret 0
  end
  ret wq_next()
endfn

; one of the program's own functions came back to the host: 1 when it is the one the host waits for. Another thread's has to wait
; until those begun after it are done; and 0 when the host never ran one for this thread
fn wq_cbret -> i64 !hw !os
  s = static WB
  t = wq_g(0)
  d = s.u64[WB_DEPTH]
  if d == 0
    ret 0
  end
  if wq_g(7 + d) == t
    ret 1
  end
  while d > 1
    d -= 1
    if wq_g(7 + d) == t
      c = static WBC
      ; asked again when it goes on: it still stands behind the stub's int 0x80, so back to it (two bytes), with the number in rax
      c.u64[16] = c.u64[16] - 2
      x = wq_wait(WK_DEPTH, d, 0, -1, WBF_CBRET)
      ret 2
    end
  end
  ret 0
endfn

; ---- threads
; a thread's block: what it reads through GS, clean floating point registers, and its copy of the program's thread data behind it
fn wq_teb t:i64 teb:i64 lo:i64 hi:i64 !hw
  s = static WB
  wp64(teb + 0x08, hi)
  wp64(teb + 0x10, lo)
  wp64(teb + 0x30, teb)
  wp64(teb + 0x40, 4)
  wp64(teb + 0x48, wq_id(t))
  wp64(teb + 0x60, s.u64[WB_TEB] + 4096)
  wp32(teb + WQ_FPAREA, 0x37f)
  wp32(teb + WQ_FPAREA + 24, 0x1f80)
  wq_set(t, WQ_TEB, teb)
endfn

; the program's thread data for the block teb, at address a (room for it was made): the pointer list GS:0x58 names has one entry
fn wq_tls teb:i64 a:i64 !hw
  n = wq_g(21)
  if wq_g(22) != 0
    wp64(teb + 0x58, teb + 0xe00)
    wp64(teb + 0xe00, a)
    src = wq_g(20)
    for i 0 n
      wp8(a + i, wg8(src + i))
    end
  end
endfn

; what the program's TLS directory says (its addresses were moved with the rest): 0, or 1 when it lies
fn wq_tlsdir -> i64 !hw
  s = static WB
  dd = wb_dir(9)
  if (dd >> 32) == 0
    ret 0
  end
  d = wi(dd & 0xffffffff, 40)
  if d == 0
    ret 1
  end
  a = wg64(d)
  n = wg64(d + 8) - a
  z = wg32(d + 32)
  if n u> 1048576
    ret 1
  end
  if z u> 1048576
    ret 1
  end
  if n != 0
    if wg_ok(a, n) == 0
      ret 1
    end
  end
  wq_gs(20, a)
  wq_gs(21, n)
  wq_gs(22, n + z)
  ; its number in the list
  x = wg64(d + 16)
  if x != 0
    if wg_ok(x, 4) != 0
      wp32(x, 0)
    end
  end
  ret 0
endfn

; before the program starts: its first thread, which is the one that runs. 0, or 1 when there is no room for its data
fn wq_init -> i64 !hw !os
  s = static WB
  q = static WQT
  for i 0 4096
    q.u64[i] = 0
  end
  q = static WQO
  for i 0 1024
    q.u64[i] = 0
  end
  q = static WQL
  for i 0 128
    q.u64[i] = 0
  end
  for i 0 32
    wq_gs(i, 0)
  end
  teb = s.u64[WB_TEB]
  s.u64[WB_CTEB] = teb
  wq_teb(0, teb, s.u64[WB_BASE], s.u64[WB_BASE] + WB_STACK)
  o = wo_new(WO_THREAD)
  wo_set(o, 3, 1)
  wq_set(0, WQ_OBJ, o)
  wq_set(0, WQ_STATE, WQ_READY)
  wq_gs(1, 1)
  now = syscall 6
  wq_gs(3, now)
  wq_gs(24, now)
  wq_gs(19, wh_now())
  if wq_tlsdir() != 0
    ret 1
  end
  n = wq_g(22)
  if n != 0
    a = wb_alloc(n, 16)
    if a == 0
      ret 1
    end
    wb_zero(a, n)
    wq_tls(teb, a)
  end
  ret 0
endfn

; a new thread runs the program's function fn with argument p on a stack of its own: its handle, or 0
fn wq_new stack:i64 start:i64 p:i64 held:i64 -> i64 !hw !os
  s = static WB
  t = -1
  for i 0 WQ_N
    if wq_get(i, WQ_STATE) == WQ_FREE
      t = i
      break
    end
  end
  if t < 0
    ret 0
  end
  z = (stack + 4095) & -4096
  if z u< 262144
    z = 262144
  end
  if z u> 1048576
    z = 1048576
  end
  n = WB_TEBSZ + wq_g(22)
  b = wb_alloc(z + n, 4096)
  if b == 0
    ret 0
  end
  o = wo_new(WO_THREAD)
  if o < 0
    x = wb_free(b)
    ret 0
  end
  for i 0 WQ_WORDS
    wq_set(t, i, 0)
  end
  wb_zero(b + z, n)
  teb = b + z
  wq_teb(t, teb, b, teb)
  wq_tls(teb, teb + WB_TEBSZ)
  sp = teb - 0x48
  wp64(sp, s.u64[WB_STUBS] + s.u64[WB_NST] * 8 + 32)
  wq_set(t, 16, start)
  wq_set(t, 13, p)
  wq_set(t, 19, sp)
  wq_set(t, 15, teb)
  wq_set(t, WQ_BLOCK, b)
  wq_set(t, WQ_OBJ, o)
  wq_set(t, WQ_HELD, held)
  wq_set(t, WQ_STATE, WQ_READY)
  wo_set(o, 3, t + 1)
  wq_gs(1, wq_g(1) + 1)
  ret wo_h(o)
endfn

; the thread that runs ends with code: 1, or 2 when it was the last one and the program ends with it
fn wq_exit code:i64 -> i64 !hw !os
  s = static WB
  t = wq_g(0)
  code = code & 0xffffffff
  ; a thread that ends inside a function the host runs for it leaves the host waiting for ever: the box does not have that
  d = s.u64[WB_DEPTH]
  for i 0 d
    if wq_g(8 + i) == t
      s.u64[WB_WHY] = WBW_MISSING
      s.u64[WB_DETAIL] = 0
      s.u64[WB_STATUS] = WBX_NOFN
      ret 2
    end
  end
  if wq_g(1) == 1
    ret wb_end(code)
  end
  o = wq_get(t, WQ_OBJ)
  wo_set(o, 1, 1)
  wo_set(o, 2, code)
  if wo_get(o, 5) == 0
    wo_set(o, 0, 0)
  end
  for i 0 WO_N
    if wo_get(i, 0) == WO_MUTEX
      if wo_get(i, 3) == t + 1
        wo_set(i, 3, 0)
        wo_set(i, 4, 0)
        wo_set(i, 6, 1)
      end
    end
  end
  wq_set(t, WQ_STATE, WQ_FREE)
  b = wq_get(t, WQ_BLOCK)
  if b != 0
    x = wb_free(b)
  end
  if wq_g(4) == t
    wq_gs(4, -1)
  end
  wq_gs(1, wq_g(1) - 1)
  for i 0 WQ_N
    wq_try(i)
  end
  ret 1
endfn

; ---- time
; ten millionths of a second since some moment: the processor's own counter, its rate measured once against the kernel's clock
fn wq_fine -> i64 !hw !os
  hz = wq_g(16)
  if hz == 0
    x = syscall 3 1
    t0 = syscall 6
    a = rdtsc
    x = syscall 3 5
    t1 = syscall 6
    b = rdtsc
    n = t1 - t0
    if n < 1
      n = 1
    end
    hz = udiv((b - a) * 100, n)
    if hz == 0
      hz = 1
    end
    wq_gs(16, hz)
    wq_gs(17, a - hz)
  end
  v = rdtsc
  v = v - wq_g(17)
  w = udiv(v, hz)
  v = v - w * hz
  r = w * 10000000 + udiv(v * 10000000, hz)
  ; two processors' counters may differ by a little: time never goes back
  if r u< wq_g(18)
    r = wq_g(18)
  end
  wq_gs(18, r)
  ret r
endfn

fn wq_ret v:i64 -> i64
  c = static WBC
  c.u64[14] = v
  ret 1
endfn

; handle of a new thing, or 0 with error 8
fn wq_made o:i64 -> i64 !hw
  if o < 0
    wq_err(8)
    ret wq_ret(0)
  end
  wq_err(0)
  ret wq_ret(wo_h(o))
endfn

; the thing behind handle h of kind k, or -1 with error 6
fn wq_obj h:i64 k:i64 -> i64 !hw
  o = wo_of(h)
  if o >= 0
    if wo_get(o, 0) == k
      ret o
    end
  end
  wq_err(6)
  ret -1
endfn

; wait for n handles, the first of them h or a list at address a
fn wq_objs n:i64 a:i64 h:i64 all:i64 ms:i64 -> i64 !hw !os
  t = wq_g(0)
  n = n & 0xffffffff
  if n - 1 u>= 64
    wq_err(87)
    ret wq_ret(0xffffffff)
  end
  if a != 0
    if wg_ok(a, n * 8) == 0
      ret wb_bad(a)
    end
  end
  for i 0 n
    if a != 0
      h = wg64(a + i * 8)
    end
    o = wo_of(h)
    if o < 0
      wq_err(6)
      ret wq_ret(0xffffffff)
    end
    wq_set(t, 64 + i, o)
  end
  ret wq_wait(WK_OBJ, n, all & 0xffffffff, wq_until(ms), 0)
endfn

; ---- locks in the program's own memory. k: WK_CS, WK_SRWX, WK_SRWS
fn wq_leave k:i64 a:i64 !hw !os
  if k == WK_CS
    n = wg32(a + 12) - 1
    wp32(a + 12, n)
    if n & 0xffffffff != 0
      ret
    end
    wp64(a + 16, 0)
  end
  if k == WK_SRWX
    wp64(a, 0)
  end
  if k == WK_SRWS
    wp64(a, wg64(a) - 16)
  end
  wq_kick()
endfn

fn wq_cs f:i64 a:i64 -> i64 !hw !os
  t = wq_g(0)
  m = 0
  if f == WBF_INITIALIZE_CRITICAL_SECTION
    m = 1
  end
  if f == WBF_INITIALIZE_CRITICAL_SECTION_AND_SPIN_COUNT
    m = 1
  end
  if f == WBF_INITIALIZE_CRITICAL_SECTION_EX
    m = 1
  end
  if f == WBF_DELETE_CRITICAL_SECTION
    m = 1
  end
  if f == WBF_ENTER_CRITICAL_SECTION
    m = 2
  end
  if f == WBF_TRY_ENTER_CRITICAL_SECTION
    m = 3
  end
  if f == WBF_LEAVE_CRITICAL_SECTION
    m = 4
  end
  if m == 0
    ret 0
  end
  if wg_ok(a, 40) == 0
    ret wb_bad(a)
  end
  if m == 1
    wp64(a, 0)
    wp64(a + 8, 0xffffffff)
    wp64(a + 16, 0)
    wp64(a + 24, 0)
    wp64(a + 32, 0)
    ret wq_ret(1)
  end
  if m == 4
    if wg64(a + 16) == wq_id(t)
      wq_leave(WK_CS, a)
    end
    ret wq_ret(0)
  end
  ; its own again
  if wg64(a + 16) == wq_id(t)
    wp32(a + 12, wg32(a + 12) + 1)
    ret wq_ret(1)
  end
  if m == 3
    if wg64(a + 16) != 0
      ret wq_ret(0)
    end
  end
  ret wq_wait(WK_CS, a, 0, -1, 1)
endfn

fn wq_srw f:i64 a:i64 -> i64 !hw !os
  m = 0
  k = WK_SRWX
  if f == WBF_INITIALIZE_SRWLOCK
    m = 1
  end
  if f == WBF_INITIALIZE_CONDITION_VARIABLE
    m = 1
  end
  if f == WBF_ACQUIRE_SRWLOCK_EXCLUSIVE
    m = 2
  end
  if f == WBF_TRY_ACQUIRE_SRWLOCK_EXCLUSIVE
    m = 3
  end
  if f == WBF_RELEASE_SRWLOCK_EXCLUSIVE
    m = 4
  end
  if f == WBF_ACQUIRE_SRWLOCK_SHARED
    m = 2
    k = WK_SRWS
  end
  if f == WBF_TRY_ACQUIRE_SRWLOCK_SHARED
    m = 3
    k = WK_SRWS
  end
  if f == WBF_RELEASE_SRWLOCK_SHARED
    m = 4
    k = WK_SRWS
  end
  if m == 0
    ret 0
  end
  if wg_ok(a, 8) == 0
    ret wb_bad(a)
  end
  if m == 1
    wp64(a, 0)
    ret wq_ret(0)
  end
  if m == 4
    wq_leave(k, a)
    ret wq_ret(0)
  end
  if m == 3
    v = wg64(a)
    if k == WK_SRWS
      v = v & 1
    end
    if v != 0
      ret wq_ret(0)
    end
  end
  ret wq_wait(k, a, 0, -1, 1)
endfn

fn wq_cond f:i64 -> i64 !hw !os
  c = static WBC
  a0 = c.u64[13]
  a1 = c.u64[12]
  k = 0
  if f == WBF_SLEEP_CONDITION_VARIABLE_CS
    k = WK_CS
  end
  if f == WBF_SLEEP_CONDITION_VARIABLE_SRW
    k = WK_SRWX
    if c.u64[6] & 1 != 0
      k = WK_SRWS
    end
  end
  if k != 0
    if wg_ok(a0, 8) == 0
      ret wb_bad(a0)
    end
    if wg_ok(a1, 8) == 0
      ret wb_bad(a1)
    end
    if k == WK_CS
      if wg_ok(a1, 40) == 0
        ret wb_bad(a1)
      end
    end
    ; first it waits, then the lock is free: a wake between the two is not lost
    r = wq_wait(WK_COND, a0, a1, wq_until(c.u64[7]), 1)
    wq_set(wq_g(0), WQ_MODE, k)
    wq_leave(k, a1)
    ret 1
  end
  all = 0
  if f == WBF_WAKE_ALL_CONDITION_VARIABLE
    all = 1
  end
  if f != WBF_WAKE_CONDITION_VARIABLE
    if all == 0
      ret 0
    end
  end
  me = wq_g(0)
  for i 1 WQ_N
    t = (me + i) & 31
    if wq_get(t, WQ_STATE) == WQ_WAITS
      if wq_get(t, WQ_KIND) == WK_COND
        if wq_get(t, WQ_A) == a0
          wq_set(t, WQ_WOKEN, 1)
          wq_try(t)
          if all == 0
            ret wq_ret(0)
          end
        end
      end
    end
  end
  ret wq_ret(0)
endfn

; ---- a thread's own values (TlsAlloc): 64 places in its block, where Windows has them
fn wq_tlsv f:i64 -> i64 !hw
  s = static WB
  c = static WBC
  a0 = c.u64[13] & 0xffffffff
  m = 0
  if f == WBF_TLS_ALLOC
    m = 1
  end
  if f == WBF_FLS_ALLOC
    m = 1
  end
  if f == WBF_TLS_FREE
    m = 2
  end
  if f == WBF_FLS_FREE
    m = 2
  end
  if f == WBF_TLS_GET_VALUE
    m = 3
  end
  if f == WBF_FLS_GET_VALUE
    m = 3
  end
  if f == WBF_TLS_SET_VALUE
    m = 4
  end
  if f == WBF_FLS_SET_VALUE
    m = 4
  end
  if m == 0
    ret 0
  end
  used = wq_g(5)
  if m == 1
    for i 0 64
      b = 1 << i
      if used & b == 0
        wq_gs(5, used | b)
        for t 0 WQ_N
          if wq_get(t, WQ_STATE) != WQ_FREE
            wp64(wq_get(t, WQ_TEB) + 0x1480 + i * 8, 0)
          end
        end
        ret wq_ret(i)
      end
    end
    wq_err(8)
    ret wq_ret(0xffffffff)
  end
  if a0 >= 64
    wq_err(87)
    ret wq_ret(0)
  end
  if m == 2
    b = 1 << a0
    if used & b == 0
      wq_err(87)
      ret wq_ret(0)
    end
    wq_gs(5, used ^ b)
    ret wq_ret(1)
  end
  p = s.u64[WB_CTEB] + 0x1480 + a0 * 8
  if m == 3
    wq_err(0)
    ret wq_ret(wg64(p))
  end
  wp64(p, c.u64[12])
  ret wq_ret(1)
endfn

; ---- what the program asks. 1 answered, 2 the program has ended, 0 not about threads or time
fn wq_things f:i64 -> i64 !hw !os
  c = static WBC
  a0 = c.u64[13]
  a1 = c.u64[12]
  a2 = c.u64[7]
  m = 0
  if f == WBF_CREATE_EVENT_A
    m = 1
  end
  if f == WBF_CREATE_EVENT_W
    m = 1
  end
  if m != 0
    o = wo_new(WO_EVENT)
    if o >= 0
      if a1 & 0xffffffff != 0
        wo_set(o, 2, 1)
      end
      if a2 & 0xffffffff != 0
        wo_set(o, 1, 1)
      end
    end
    ret wq_made(o)
  end
  if f == WBF_CREATE_MUTEX_A
    m = 1
  end
  if f == WBF_CREATE_MUTEX_W
    m = 1
  end
  if m != 0
    o = wo_new(WO_MUTEX)
    if o >= 0
      if a1 & 0xffffffff != 0
        x = wo_take(o, wq_g(0))
      end
    end
    ret wq_made(o)
  end
  if f == WBF_CREATE_SEMAPHORE_A
    m = 1
  end
  if f == WBF_CREATE_SEMAPHORE_W
    m = 1
  end
  if m != 0
    a1 = a1 & 0xffffffff
    a2 = a2 & 0xffffffff
    bad = 0
    if a2 - 1 u>= 0x7fffffff
      bad = 1
    end
    if a1 u> a2
      bad = 1
    end
    if bad != 0
      wq_err(87)
      ret wq_ret(0)
    end
    o = wo_new(WO_SEM)
    if o >= 0
      wo_set(o, 1, a1)
      wo_set(o, 2, a2)
    end
    ret wq_made(o)
  end
  if f == WBF_SET_EVENT
    o = wq_obj(a0, WO_EVENT)
    if o < 0
      ret wq_ret(0)
    end
    wo_set(o, 1, 1)
    wq_kick()
    ret wq_ret(1)
  end
  if f == WBF_RESET_EVENT
    o = wq_obj(a0, WO_EVENT)
    if o < 0
      ret wq_ret(0)
    end
    wo_set(o, 1, 0)
    ret wq_ret(1)
  end
  if f == WBF_RELEASE_MUTEX
    o = wq_obj(a0, WO_MUTEX)
    if o < 0
      ret wq_ret(0)
    end
    if wo_get(o, 3) != wq_g(0) + 1
      wq_err(288)
      ret wq_ret(0)
    end
    n = wo_get(o, 4) - 1
    wo_set(o, 4, n)
    if n == 0
      wo_set(o, 3, 0)
      wq_kick()
    end
    ret wq_ret(1)
  end
  if f == WBF_RELEASE_SEMAPHORE
    o = wq_obj(a0, WO_SEM)
    if o < 0
      ret wq_ret(0)
    end
    a1 = a1 & 0xffffffff
    n = wo_get(o, 1)
    if a1 == 0
      wq_err(87)
      ret wq_ret(0)
    end
    if n + a1 > wo_get(o, 2)
      wq_err(298)
      ret wq_ret(0)
    end
    if a2 != 0
      if wg_ok(a2, 4) == 0
        ret wb_bad(a2)
      end
      wp32(a2, n)
    end
    wo_set(o, 1, n + a1)
    wq_kick()
    ret wq_ret(1)
  end
  if f == WBF_CLOSE_HANDLE
    ; files have handles of their own (box/win_file.p)
    if a0 == -2
      ret wq_ret(1)
    end
    if a0 == -1
      ret wq_ret(1)
    end
    o = wo_of(a0)
    if o < 0
      ret 0
    end
    wo_drop(o)
    ret wq_ret(1)
  end
  if f == WBF_DUPLICATE_HANDLE
    ; one more handle for a thread, an event, a mutex or a semaphore. The number stays the same
    o = wo_of(a1)
    if o < 0
      wq_err(6)
      ret wq_ret(0)
    end
    r = c.u64[6]
    if wg_ok(r, 8) == 0
      ret wb_bad(r)
    end
    wo_set(o, 5, wo_get(o, 5) + 1)
    wp64(r, wo_h(o))
    ret wq_ret(1)
  end
  ret 0
endfn

fn wq_threads f:i64 -> i64 !hw !os
  c = static WBC
  a0 = c.u64[13]
  a1 = c.u64[12]
  a2 = c.u64[7]
  m = 0
  if f == WBF_CREATE_THREAD
    m = 1
  end
  if f == WBF_U_BEGINTHREADEX
    m = 1
  end
  if m != 0
    pid = wb_sarg(1)
    if pid != 0
      if wg_ok(pid, 4) == 0
        ret wb_bad(pid)
      end
    end
    h = wq_new(a1 & 0xffffffff, a2, c.u64[6], (wb_sarg(0) >> 2) & 1)
    if h == 0
      wq_err(8)
      ret wq_ret(0)
    end
    if pid != 0
      wp32(pid, wq_id(wo_get(wo_of(h), 3) - 1))
    end
    ret wq_ret(h)
  end
  if f == WBF_U_BEGINTHREAD
    h = wq_new(a1 & 0xffffffff, a0, a2, 0)
    if h == 0
      ret wq_ret(-1)
    end
    ; its handle closes itself when it ends
    wo_set(wo_of(h), 5, 0)
    ret wq_ret(h)
  end
  if f == WBF_EXIT_THREAD
    ret wq_exit(a0)
  end
  if f == WBF_U_ENDTHREADEX
    ret wq_exit(a0)
  end
  if f == WBF_U_ENDTHREAD
    ret wq_exit(0)
  end
  if f == WBF_GET_CURRENT_THREAD
    ret wq_ret(-2)
  end
  if f == WBF_GET_CURRENT_THREAD_ID
    ret wq_ret(wq_id(wq_g(0)))
  end
  if f == WBF_GET_EXIT_CODE_THREAD
    o = wq_obj(a0, WO_THREAD)
    if o < 0
      ret wq_ret(0)
    end
    if wg_ok(a1, 4) == 0
      ret wb_bad(a1)
    end
    r = 259
    if wo_get(o, 1) != 0
      r = wo_get(o, 2)
    end
    wp32(a1, r)
    ret wq_ret(1)
  end
  if f == WBF_RESUME_THREAD
    m = -1
  end
  if f == WBF_SUSPEND_THREAD
    m = 1
  end
  if m != 0
    o = wq_obj(a0, WO_THREAD)
    if o < 0
      ret wq_ret(0xffffffff)
    end
    if wo_get(o, 1) != 0
      ret wq_ret(0xffffffff)
    end
    t = wo_get(o, 3) - 1
    n = wq_get(t, WQ_HELD)
    if n + m >= 0
      wq_set(t, WQ_HELD, n + m)
    end
    ret wq_ret(n)
  end
  ; every thread has the same share of the processor
  if f == WBF_SET_THREAD_PRIORITY
    ret wq_ret(1)
  end
  if f == WBF_GET_THREAD_PRIORITY
    ret wq_ret(0)
  end
  if f == WBF_SWITCH_TO_THREAD
    wq_gs(2, 1)
    r = 0
    if wq_g(1) > 1
      r = 1
    end
    ret wq_ret(r)
  end
  if f == WBF_SLEEP
    m = 1
  end
  if f == WBF_SLEEP_EX
    m = 1
  end
  if m != 0
    if a0 & 0xffffffff == 0
      wq_gs(2, 1)
      ret wq_ret(0)
    end
    ret wq_wait(WK_TIME, 0, 0, wq_until(a0), 0)
  end
  if f == WBF_WAIT_FOR_SINGLE_OBJECT
    m = 1
  end
  if f == WBF_WAIT_FOR_SINGLE_OBJECT_EX
    m = 1
  end
  if m != 0
    ret wq_objs(1, 0, a0, 0, a1)
  end
  if f == WBF_WAIT_FOR_MULTIPLE_OBJECTS
    m = 1
  end
  if f == WBF_WAIT_FOR_MULTIPLE_OBJECTS_EX
    m = 1
  end
  if m != 0
    if a1 == 0
      ret wb_bad(0)
    end
    ret wq_objs(a0, a1, 0, a2, c.u64[6])
  end
  if f == WBF_U_LOCK
    m = 1
  end
  if f == WBF_U_UNLOCK
    m = 2
  end
  if m != 0
    l = static WQL
    n = a0 & 63
    me = wq_g(0) + 1
    if m == 1
      if l.u64[n * 2] == me
        l.u64[n * 2 + 1] = l.u64[n * 2 + 1] + 1
        ret wq_ret(0)
      end
      ret wq_wait(WK_LOCK, n, 0, -1, 0)
    end
    if l.u64[n * 2] == me
      l.u64[n * 2 + 1] = l.u64[n * 2 + 1] - 1
      if l.u64[n * 2 + 1] == 0
        l.u64[n * 2] = 0
        wq_kick()
      end
    end
    ret wq_ret(0)
  end
  ret 0
endfn

fn wq_time f:i64 -> i64 !hw !os
  c = static WBC
  a0 = c.u64[13]
  m = 0
  if f == WBF_GET_TICK_COUNT
    m = 1
  end
  if f == WBF_TIME_GET_TIME
    m = 1
  end
  if m != 0
    t = syscall 6
    ret wq_ret((t * 10) & 0xffffffff)
  end
  if f == WBF_GET_TICK_COUNT64
    t = syscall 6
    ret wq_ret(t * 10)
  end
  ; the clock's step is what it is: asked for a finer one, it says yes, as Windows does
  if f == WBF_TIME_BEGIN_PERIOD
    ret wq_ret(0)
  end
  if f == WBF_TIME_END_PERIOD
    ret wq_ret(0)
  end
  if f == WBF_QUERY_PERFORMANCE_COUNTER
    m = 1
  end
  if f == WBF_QUERY_PERFORMANCE_FREQUENCY
    m = 2
  end
  if m != 0
    if wg_ok(a0, 8) == 0
      ret wq_ret(0)
    end
    v = 10000000
    if m == 1
      v = wq_fine()
    end
    wp64(a0, v)
    ret wq_ret(1)
  end
  ; the date: hundredths of a second since 1970, by the clock NeOS shows. Windows counts tenths of millionths since 1601
  t = syscall 6
  t = wq_g(19) * 100 + t - wq_g(24)
  if f == WBF_GET_SYSTEM_TIME_AS_FILE_TIME
    m = 1
  end
  if f == WBF_GET_SYSTEM_TIME_PRECISE_AS_FILE_TIME
    m = 1
  end
  if m != 0
    if wg_ok(a0, 8) == 0
      ret wb_bad(a0)
    end
    wp64(a0, t * 100000 + 116444736000000000)
    ret wq_ret(0)
  end
  if f == WBF_TIME
    m = 1
  end
  if f == WBF_U_TIME64
    m = 1
  end
  if m != 0
    t = t / 100
    if a0 != 0
      if wg_ok(a0, 8) == 0
        ret wb_bad(a0)
      end
      wp64(a0, t)
    end
    ret wq_ret(t)
  end
  if f == WBF_GET_SYSTEM_INFO
    if wg_ok(a0, 48) == 0
      ret wb_bad(a0)
    end
    ; an x86-64 machine with pages of 4 KB and one processor, which is what the box has
    wp32(a0, 9)
    wp32(a0 + 4, 4096)
    wp64(a0 + 8, 0x10000)
    wp64(a0 + 16, 0x7ffffffeffff)
    wp64(a0 + 24, 1)
    wp32(a0 + 32, 1)
    wp32(a0 + 36, 8664)
    wp32(a0 + 40, 65536)
    wp32(a0 + 44, 6)
    ret wq_ret(0)
  end
  ret 0
endfn

fn wq_all f:i64 -> i64 !hw !os
  c = static WBC
  r = wq_threads(f)
  if r != 0
    ret r
  end
  r = wq_things(f)
  if r != 0
    ret r
  end
  r = wq_cs(f, c.u64[13])
  if r != 0
    ret r
  end
  r = wq_srw(f, c.u64[13])
  if r != 0
    ret r
  end
  r = wq_cond(f)
  if r != 0
    ret r
  end
  r = wq_tlsv(f)
  if r != 0
    ret r
  end
  ret wq_time(f)
endfn
