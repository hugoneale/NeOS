; apps/perf.p: what the computer is doing, for the Task Manager and the System Monitor. It asks the performance monitor (prf_get,
; prf_do: docs/APPS.md, "What the Task Manager reads") once for each of its readings, keeps the answer, and writes numbers as words.
; Where there is no monitor it uses what the desktop knows by itself (sys_get, tk_get, and apps/perf_none.p for the curves), and says -1 for everything else. -1 is "not
; measured" everywhere here: it is shown as a dash and never as 0.
; Shares are tenths of a percent of the whole computer.

; the words of "now"
const NW_VER 0
const NW_SEQ 1
const NW_SEC 2
const NW_CORES 3
const NW_USED 4
const NW_MHZ 5
const NW_BUSY 6
const NW_SW 7
const NW_IRQ 8
const NW_SYS 9
const NW_PF 10
const NW_MEM 11
const NW_TAKEN 12
const NW_KERN 13
const NW_DESK 14
const NW_PROG 15
const NW_CACHE 16
const NW_RD 17
const NW_WR 18
const NW_DBUSY 19
const NW_DANS 20
const NW_DN 21
const NW_UP 22
const NW_PICS 23
const NW_PAVG 24
const NW_PDRAW 25
const NW_PJOIN 26
const NW_PSEND 27
const NW_PCHG 28
const NW_PLATE 29
const NW_PMAX 30
const NW_GPU 31
; the words of a process
const PR_KIND 0
const PR_PID 1
const PR_GEN 2
const PR_WIN 3
const PR_APP 4
const PR_CPU 5
const PR_KIB 6
const PR_WAKE 7
const PR_SYS 8
const PR_FILE 9
const PR_START 10
const PR_TIME 11
const PR_WAIT 12
const PR_DRAW 13
const PR_ST 14
const PR_NL 15          ; how long its name is (filled in here)
const PR_MAX 40
const PR_W 16
; what a process of NeOS itself is (PR_APP of TKK_SYS)
const PS_DESK 0
const PS_NET 1
const PS_FILES 2
const PS_SOUND 3
const PS_USB 4
const PS_KERNEL 5
const PS_DRIVE 6
const PS_MODEL 7
; the curves
const PC_BUSY 0
const PC_MEM 1
const PC_DN 2
const PC_UP 3
const PC_RD 4
const PC_WR 5
const PC_PICS 6
const PC_PTIME 7
const PC_CORE 16
; the events
const PE_BEGAN 1
const PE_ENDED 2
const PE_AGAIN 3
const PE_LATE 4
const PE_FRONT 5
const PE_OPEN 6
const PE_CLOSE 7
const PE_AGON 8
const PE_AGOFF 9
const PE_MARK 10

static PFN 256          ; now
static PFC 512          ; the cores, a word each
static PFP 5128         ; how many processes, then 16 words each
static PFM 1280         ; their names, 32 bytes each
static PFV 480          ; the last curve asked for
static PFI 2048         ; the last pictures, 4 words each
static PFE 8192         ; the last 128 events, 8 words each, in a ring
static PFQ 4096         ; an answer as it came
; 0 tick of the last reading + 1, 1 its number, 2 which parts belong to it (bit k), 3 events kept, 4 events lost, 5 number of the last one
; 6 the curve in PFV + 1, 7 pictures in PFI, 8 the reading the small curves of the processes have
static PFS 128
; the share of each process in the last 60 readings: who it is (32), then 60 values of 16 bits each
static PHK 256
static PHV 3840

fn pf_s k:i64 -> i64
  s = static PFS
  ret s.u64[k]
endfn

fn pf_now k:i64 -> i64
  n = static PFN
  ret n.u64[k & 31]
endfn

; 1 when the monitor answers
fn pf_have -> i64
  if pf_now(NW_VER) > 0
    ret 1
  end
  ret 0
endfn

; 1 when anything is measured at all
fn pf_ok -> i64
  if pf_have() != 0
    ret 1
  end
  ret sys_get(SYS_OK)
endfn

; a share of one processor in tenths of a percent, as a share of the computer
fn pf_whole v:i64 -> i64
  if v < 0
    ret 0 - 1
  end
  ret v / imax(sys_get(SYS_CPUS), 1)
endfn

; what the desktop knows by itself
fn pf_plain
  n = static PFN
  for i 0 32
    n.u64[i] = 0 - 1
  end
  n.u64[NW_VER] = 0
  n.u64[NW_SEC] = tick_real() / 30
  n.u64[NW_SEQ] = tick_real() / 30
  if sys_get(SYS_OK) == 0
    ret
  end
  n.u64[NW_SEC] = sys_get(SYS_UP)
  n.u64[NW_CORES] = sys_get(SYS_CPUS)
  n.u64[NW_MHZ] = sys_get(SYS_MHZ)
  n.u64[NW_BUSY] = pf_whole(sys_get(SYS_LOAD) * 10)
  n.u64[NW_MEM] = sys_get(SYS_RAM) * 1024
  n.u64[NW_TAKEN] = sys_get(SYS_RAMUSED) * 1024
  n.u64[NW_RD] = sys_get(SYS_RDB)
  n.u64[NW_WR] = sys_get(SYS_WRB)
  n.u64[NW_DN] = sys_get(SYS_RXB)
  n.u64[NW_UP] = sys_get(SYS_TXB)
endfn

; called before a picture is drawn and with every tick: a new reading when there is one. 1 when there was
fn pf_load -> i64
  s = static PFS
  now = tick_real() + 1
  if s.u64[0] != 0
    if now - s.u64[0] < 15
      if now >= s.u64[0]
        ret 0
      end
    end
  end
  s.u64[0] = now
  n = static PFN
  q = static PFQ
  was = s.u64[1]
  if prf_get(0, 0, q) >= 256
    for i 0 32
      n.u64[i] = q.u64[i]
    end
  else
    pf_plain()
  end
  s.u64[1] = n.u64[NW_SEQ]
  ; when a minute begins is noticed also while no time is shown
  m = pf_clock(0)
  if was == n.u64[NW_SEQ]
    if s.u64[2] != 0
      ret 0
    end
  end
  s.u64[2] = 1
  s.u64[6] = 0
  pf_events()
  pf_procs()
  pf_keep()
  ret 1
endfn

; the next question asks again (something was ended)
fn pf_stale
  s = static PFS
  s.u64[0] = 0
  s.u64[2] = 0
endfn

; ---------------------------------------------------------------- cores
fn pf_core i:i64 -> i64
  s = static PFS
  c = static PFC
  if s.u64[2] & 2 == 0
    s.u64[2] = s.u64[2] | 2
    q = static PFQ
    n = prf_get(1, 0, q) / 8
    for j 0 64
      c.u64[j] = 0 - 1
      if j < n
        c.u64[j] = q.u64[j]
      end
    end
  end
  ret c.u64[i & 63]
endfn

; ---------------------------------------------------------------- processes
fn pr_n -> i64
  p = static PFP
  ret p.u64[0]
endfn

fn pr_get i:i64 f:i64 -> i64
  p = static PFP
  if i u>= p.u64[0]
    ret 0
  end
  ret p.u64[1 + i * PR_W + f]
endfn

; who row i is, as one number that stays the same: the process number with how often it was given out, or kind and place in the list
fn pr_key i:i64 -> i64
  if i u>= pr_n()
    ret 0
  end
  k = pr_get(i, PR_KIND)
  a = pr_get(i, PR_APP)
  ret 1 | k << 4 | (a & 0xffff) << 8 | (pr_get(i, PR_WIN) & 255) << 24 | ((pr_get(i, PR_PID) + 1) & 255) << 32 | (pr_get(i, PR_GEN) & 0xffff) << 40
endfn

; the row with this key, or -1
fn pr_find key:i64 -> i64
  n = pr_n()
  if key != 0
    for i 0 n
      if pr_key(i) == key
        ret i
      end
    end
  end
  ret 0 - 1
endfn

; what a process of NeOS itself is called
fn ps_name a:i64 -> i64
  ret AT_TS_DESK + clamp(a, 0, 7)
endfn
fn ps_glyph a:i64 -> i64
  if a == PS_DESK
    ret app_glyph(A_PERS)
  end
  if a == PS_NET
    ret 10
  end
  if a == PS_FILES
    ret 1
  end
  if a == PS_SOUND
    ret 11
  end
  if a == PS_USB
    ret 80
  end
  if a == PS_DRIVE
    ret 50
  end
  if a == PS_MODEL
    ret app_glyph(A_VEGA)
  end
  ret 45
endfn

; the name of a process by what it is, into o; the length
fn pr_word kind:i64 a:i64 o:buf -> i64
  if kind == TKK_AGENT
    ret imin(agx_name(imin(a, 4), o), 32)
  end
  if kind == TKK_SYS
    b = static ATB
    n = imin(atext(ps_name(a)), 32)
    for k 0 n
      o[k] = b[k]
    end
    ret n
  end
  ret clamp(app_name(a & 0xffff, o), 0, 32)
endfn

fn pf_procs
  p = static PFP
  q = static PFQ
  m = prf_get(2, 0, q)
  n = 0
  if m >= 8
    n = imin(imin(q.u64[0], (m / 8 - 1) / PR_W), PR_MAX)
    for i 0 n
      for j 0 PR_W
        p.u64[1 + i * PR_W + j] = q.u64[1 + i * PR_W + j]
      end
    end
  else
    n = imin(tk_count(), PR_MAX)
    for i 0 n
      o = 1 + i * PR_W
      for j 1 PR_W
        p.u64[o + j] = 0 - 1
      end
      k = tk_get(i, TK_KIND)
      a = tk_get(i, TK_REF)
      if k == TKK_SYS
        w = PS_DESK
        if a == AT_TK_NET
          w = PS_NET
        end
        if a == AT_TK_USB
          w = PS_USB
        end
        a = w
      end
      p.u64[o + PR_KIND] = k
      p.u64[o + PR_APP] = a
      p.u64[o + PR_WIN] = tk_get(i, TK_WIN)
      p.u64[o + PR_GEN] = 0
      p.u64[o + PR_ST] = tk_get(i, TK_STATE)
      if k != TKK_AGENT
        p.u64[o + PR_CPU] = pf_whole(tk_get(i, TK_CPU))
      end
      if tk_get(i, TK_KIB) > 0
        p.u64[o + PR_KIB] = tk_get(i, TK_KIB)
      end
    end
  end
  p.u64[0] = n
  nm = static PFM
  for i 0 n
    o = i * 32
    s = slice nm o 32
    p.u64[1 + i * PR_W + PR_NL] = pr_word(pr_get(i, PR_KIND), pr_get(i, PR_APP), s)
  end
endfn

; the line the share of process key is kept in, or -1
fn ph_slot key:i64 -> i64
  k = static PHK
  for i 0 32
    if k.u64[i] == key
      ret i
    end
  end
  ret 0 - 1
endfn

; one more value for the small curve of every process; the line of one that has gone is free again
fn pf_keep
  k = static PHK
  v = static PHV
  for i 0 32
    at = 0 - 1
    if k.u64[i] != 0
      at = pr_find(k.u64[i])
      if at < 0
        k.u64[i] = 0
      end
    end
    if at >= 0
      for j 0 59
        v.u16[i * 60 + j] = v.u16[i * 60 + j + 1]
      end
      v.u16[i * 60 + 59] = clamp(pr_get(at, PR_CPU), 0, 1000)
    end
  end
  n = pr_n()
  for i 0 n
    if ph_slot(pr_key(i)) < 0
      f = ph_slot(0)
      if f >= 0
        k.u64[f] = pr_key(i)
        for j 0 60
          v.u16[f * 60 + j] = 0
        end
        v.u16[f * 60 + 59] = clamp(pr_get(i, PR_CPU), 0, 1000)
      end
    end
  end
endfn

; ---------------------------------------------------------------- curves and pictures
; 60 values of curve which over range r (0 a minute, 1 ten, 2 an hour), oldest first, in PFV; -1 where there is none yet
fn pf_curve which:i64 r:i64
  s = static PFS
  key = 1 + (which | r << 8)
  if s.u64[6] == key
    ret
  end
  s.u64[6] = key
  v = static PFV
  q = static PFQ
  m = prf_get(3, which | r << 8, q)
  if m >= 480
    for i 0 60
      v.u64[i] = q.u64[i]
    end
    ret
  end
  for i 0 60
    v.u64[i] = 0 - 1
  end
endfn

fn pf_pics -> i64
  s = static PFS
  if s.u64[2] & 16 == 0
    s.u64[2] = s.u64[2] | 16
    q = static PFQ
    p = static PFI
    m = prf_get(4, 0, q)
    n = 0
    if m >= 8
      n = imin(imin(q.u64[0], (m / 8 - 1) / 4), 64)
      e = n * 4
      for i 0 e
        p.u64[i] = q.u64[1 + i]
      end
    end
    s.u64[7] = n
  end
  ret s.u64[7]
endfn
fn pf_pic i:i64 k:i64 -> i64
  p = static PFI
  ret p.u64[(i & 63) * 4 + k]
endfn

; ---------------------------------------------------------------- what happened
; the events since the last question go into the ring
fn pf_events
  s = static PFS
  e = static PFE
  q = static PFQ
  ; at most four answers at a time: 124 events
  for turn 0 4
    m = prf_get(5, s.u64[5], q)
    if m >= 80
      n = imin(q.u64[0], (m / 8 - 2) / 8)
      s.u64[4] = s.u64[4] + q.u64[1]
      for i 0 n
        o = (s.u64[3] & 127) * 8
        for j 0 8
          e.u64[o + j] = q.u64[2 + i * 8 + j]
        end
        s.u64[5] = e.u64[o]
        s.u64[3] = s.u64[3] + 1
      end
      if n < 31
        ret
      end
    else
      ret
    end
  end
endfn
fn pvt_n -> i64
  ret imin(pf_s(3), 128)
endfn
; word k of event i, 0 the newest
fn pvt_get i:i64 k:i64 -> i64
  e = static PFE
  ret e.u64[((pf_s(3) - 1 - i) & 127) * 8 + k]
endfn

; ---------------------------------------------------------------- a line of text put together from words and numbers
static TXLB 1024
static TXLN 8
fn tx_open
  l = static TXLN
  l.u64[0] = 0
endfn
fn tx_len -> i64
  l = static TXLN
  ret l.u64[0]
endfn
fn tx_c c:i64
  l = static TXLN
  b = static TXLB
  n = l.u64[0]
  if n < 1000
    b[n] = c
    l.u64[0] = n + 1
  end
endfn
fn tx_k k:i64
  a = static ATB
  n = atext(k)
  for i 0 n
    tx_c(a[i])
  end
endfn
fn tx_s s:buf
  n = len(s)
  for i 0 n
    tx_c(s[i])
  end
endfn
; a whole number, with a comma after the thousands
fn tx_n v:i64
  if v < 0
    tx_c('-')
    v = 0 - v
  end
  if v >= 1000
    tx_n(v / 1000)
    tx_c(',')
    tx_c(48 + v / 100 % 10)
    tx_c(48 + v / 10 % 10)
  else
    if v >= 100
      tx_c(48 + v / 100)
    end
    if v >= 10
      tx_c(48 + v / 10 % 10)
    end
  end
  tx_c(48 + v % 10)
endfn
; a number in tenths
fn tx_d v:i64
  tx_n(v / 10)
  tx_c('.')
  tx_c(48 + v % 10)
endfn
fn tx_2 v:i64
  tx_c(48 + v / 10 % 10)
  tx_c(48 + v % 10)
endfn
fn tx_dash
  tx_k(AT_TM_DASH)
endfn
; a share in tenths of a percent
fn tx_pc v:i64
  if v < 0
    tx_dash()
    ret
  end
  if v >= 1000
    tx_n(v / 10)
  else
    tx_d(v)
  end
  tx_c('%')
endfn
; memory in KiB
fn tx_mem v:i64
  if v < 0
    tx_dash()
    ret
  end
  if v < 1024
    tx_n(v)
    tx_k(AT_PN_KB)
    ret
  end
  if v < 1048576
    tx_n((v + 512) / 1024)
    tx_k(AT_PN_MB)
    ret
  end
  tx_d(v / 104858)
  tx_k(AT_PN_GB)
endfn
; bytes a second; 1 when split is given: the number alone (the unit: tx_unit)
fn tx_rate v:i64
  if v < 0
    tx_dash()
    ret
  end
  if v == 0
    tx_c('0')
    ret
  end
  tx_ratn(v)
  tx_unit(v)
endfn
fn tx_ratn v:i64
  if v < 0
    tx_dash()
    ret
  end
  if v < 1024
    tx_n(v)
    ret
  end
  if v < 1048576
    tx_n(v / 1024)
    ret
  end
  tx_d(v / 104858)
endfn
fn tx_unit v:i64
  if v < 1024
    tx_k(AT_PN_BS)
    ret
  end
  if v < 1048576
    tx_k(AT_PN_KBS)
    ret
  end
  tx_k(AT_PN_MBS)
endfn
; microseconds as milliseconds
fn tx_ms v:i64
  if v < 0
    tx_dash()
    ret
  end
  if v >= 10000
    tx_n((v + 500) / 1000)
  else
    tx_d((v + 50) / 100)
  end
  tx_k(AT_PN_MS)
endfn
; a length of time in seconds: 42 s, 12 min 5 s, 3 h 20 min
fn tx_dur v:i64
  if v < 0
    tx_dash()
    ret
  end
  if v < 60
    tx_n(v)
    tx_k(AT_TM_S)
    ret
  end
  if v < 3600
    tx_n(v / 60)
    tx_k(AT_TM_MIN)
    if v < 600
      if v % 60 != 0
        tx_c(32)
        tx_n(v % 60)
        tx_k(AT_TM_S)
      end
    end
    ret
  end
  tx_n(v / 3600)
  tx_k(AT_TM_H)
  if v / 60 % 60 != 0
    tx_c(32)
    tx_n(v / 60 % 60)
    tx_k(AT_TM_MIN)
  end
endfn
; the minute of the day it is, or -1 when the clock is not known
fn pf_minute -> i64
  h = gget(G_HM) - 1
  if h < 0
    ret 0 - 1
  end
  ret h / 100 * 60 + h % 100
endfn
; the minute of the day the second sec since the start was in. The clock only tells minutes, so the second the start was at is worked
; out from when a minute begins (PFZ: 1 when known, that second of the day), and a line in the history keeps its time
static PFZ 16
fn pf_clock sec:i64 -> i64
  z = static PFZ
  m = pf_minute()
  if m < 0
    ret 0 - 1
  end
  c = m * 60 - pf_now(NW_SEC)
  d = (c - z.i64[1]) % 86400
  if d > 43200
    d = d - 86400
  end
  if d < 0 - 43200
    d = d + 86400
  end
  if z.i64[0] == 0
    d = 1
  end
  if d < 0 - 61
    d = 1
  end
  if d > 0
    z.i64[0] = 1
    z.i64[1] = c
  end
  s = (z.i64[1] + sec) % 86400
  if s < 0
    s = s + 86400
  end
  ret s / 60
endfn
fn tx_hm m:i64
  if m < 0
    tx_dash()
    ret
  end
  tx_2(m / 60)
  tx_c(':')
  tx_2(m % 60)
endfn
fn tx_who kind:i64 a:i64
  b = static PFWD
  n = pr_word(kind, a, b)
  s = slice b 0 n
  tx_s(s)
endfn
static PFWD 64
; the name of row i
fn tx_row i:i64
  m = static PFM
  o = clamp(i, 0, PR_MAX - 1) * 32
  n = clamp(pr_get(i, PR_NL), 0, 32)
  s = slice m o n
  tx_s(s)
endfn

; draw the line: at the left and at most wc >> 24 wide (fit), or with its end at rx
fn tx_at f:i64 x:i64 y:i64 wc:i64 -> i64
  b = static TXLB
  n = tx_len()
  s = slice b 0 n
  ret dtf(f, x, y, s, wc)
endfn
fn tx_end f:i64 rx:i64 y:i64 col:i64
  b = static TXLB
  n = tx_len()
  s = slice b 0 n
  dsr(f, rx, y, s, col)
endfn
fn tx_wide f:i64 -> i64
  b = static TXLB
  n = tx_len()
  s = slice b 0 n
  ret dtw(f, s)
endfn
; the line broken between words, at most max lines of lh pixels; the lines it took. wc: the width and the colour (fit)
fn tx_wrap f:i64 x:i64 y:i64 wc:i64 lhm:i64 -> i64
  b = static TXLB
  n = tx_len()
  lh = lhm >> 32
  most = lhm & 0xffffffff
  lines = 0
  a = 0
  while a < n
    if lines >= most
      break
    end
    e = a
    k = a
    ; as many words as fit
    while k < n
      k += 1
      while k < n
        if b[k] == 32
          break
        end
        k += 1
      end
      m = k - a
      s = slice b a m
      if e > a
        if dtw(f, s) > wc >> 24
          break
        end
      end
      e = k
    end
    m = e - a
    s = slice b a m
    dtf(f, x, y + lines * lh, s, wc)
    lines += 1
    a = e
    if a < n
      a += 1
    end
  end
  ret lines
endfn

; ---------------------------------------------------------------- a curve from values of its own
static GRV 1024
static GRQ 256
; a curve through the first n values of GRV 2 to 128 of them, as high as top: wh = width << 16 | height
fn graph x:i64 y:i64 wh:i64 col:i64 n:i64 top:i64
  v = static GRV
  if n < 2
    ret
  end
  if wh >> 16 < 4
    ret
  end
  s = slice v 0 1024
  spark(x, y, ((wh >> 16) << 40) | ((wh & 65535) << 24) | col, s, (imin(n, 128) << 40) | imax(top, 1))
endfn
; the n values in PFV from place at, drawn as high as top: wh = w << 16 | h. What is not measured at the front is left out
fn graph_pf x:i64 y:i64 wh:i64 col:i64 top:i64
  v = static PFV
  g = static GRV
  f = 0
  while f < 60
    if v.u64[f] >= 0
      break
    end
    f += 1
  end
  n = 60 - f
  for i 0 n
    g.u64[i] = imax(v.u64[f + i], 0)
  end
  w = wh >> 16
  off = w * f / 59
  graph(x + off, y, (imax(w - off, 0) << 16) | (wh & 65535), col, n, imax(top, 1))
endfn
; the highest of the curve, at least low
fn graph_top low:i64 -> i64
  v = static PFV
  m = low
  for i 0 60
    m = imax(m, v.u64[i])
  end
  ret m
endfn
; the small curve of process key
fn graph_row x:i64 y:i64 wh:i64 col:i64 key:i64
  s = ph_slot(key)
  if s < 0
    ret
  end
  v = static PHV
  g = static GRV
  top = 20
  for i 0 60
    g.u64[i] = v.u16[s * 60 + i]
    top = imax(top, g.u64[i])
  end
  graph(x, y, wh, col, 60, top)
endfn
