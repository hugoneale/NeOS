; apps/tmrec.p: the performance recorder of the Task Manager and its report. The kernel's monitor takes a reading a second in the background,
; for an hour at most, and keeps the record in memory (prf_do, prf_get 6 and 7). When it has ended this file reads the record, works out what
; was slow and why, and writes the report into Documents/Performance: words for people and agents first, then the numbers the pictures are
; drawn from. Only names of apps and numbers are in it: never a title, an address, a file's name or what was typed.
; Every reason is marked: measured, a best guess (things that happened together), or not known.

const K_RV 50          ; what is shown: 0 start, 1 the report, 2 one moment, 3 two reports side by side
const K_RG 51          ; what is to be recorded, a bit each (prf_do)
const K_RSC 52         ; 1: the report names only the apps chosen below
const K_RMOM 53        ; the moment shown
const K_RST 54         ; reading the record: 0 no, 1 yes
const K_RAT 55         ; as far as it is read, in bytes
const K_RERR 56        ; what to say: 0 nothing, 1 no memory, 2 no monitor, 3 could not be saved, 4 saved, 5 copied, 6 the file is not a report
const K_RFILE 57       ; the report's file
const K_RSURE 58       ; 1: Start was pressed while a finished record waits
const K_RSCR 59

; the record while it is read: a second has 8 numbers of 32 bits, a process a share for each second
const RZ_N 3600
static RZS 115200
static RZP 172800
; the events of the record, 8 words each
static RZE 16384
; 0 readings, 1 processes, 2 events, 3 bytes in all, 4 the second read last
static RZN 64
; a process in the record: 0 kind | app << 8, 1 sum of its shares, 2 highest, 3 most memory, 4 longest drawing, 5 bytes of files, 6 its
; process numbers as bits, 7 seconds it was busy
const RP_MAX 24
static RZQ 1536
; the apps chosen for the report
static RCK 128
static RCKN 8

; the report: numbers only, as they are in its file
const RR_WORDS 4800
static RX 38400
static RY 38400        ; the other one, when two are compared
const RR_VER 0
const RR_N 1           ; seconds
const RR_MIN 3         ; the minute of the day it began, 9999 when the clock was not known
const RR_DAY 4
const RR_GRP 5
const RR_CORES 6
const RR_MEM 7
const RR_OWN 8
const RR_LOST 9
const RR_AVG 10
const RR_TOP 11
const RR_MTOP 12
const RR_PICS 13
const RR_LATE 14
const RR_SLOW 15
const RR_NP 16
const RR_NM 17
const RR_STEP 18
const RR_NB 19
const RR_SCOPE 20
const RR_BUK 32        ; 120 times: busy, late pictures, memory
const RR_PRC 400       ; 24 times 8: kind | app << 8, average, highest, memory, drawing, KiB of files, how many processes
const RR_HEAT 600      ; 24 times 120 shares
const RR_MOM 3480      ; 10 moments of 132 words
const MM_MAX 10
const MM_W 132
const MM_KIND 0        ; 1 slow pictures, 2 a busy processor, 3 a service began again, 4 a program failed, 5 marked, 6 memory nearly full
const MM_AT 1
const MM_LEN 2
const MM_WHO 3         ; kind | app << 8, + 1; 0 nobody in particular
const MM_SHARE 4
const MM_USUAL 5
const MM_DRAW 6
const MM_LATE 7
const MM_SLOW 8
const MM_FILES 9
const MM_NET 10
const MM_BUSY 11
const MM_MEM 12
const MM_NPIC 13
const MM_PSTEP 14
const MM_NSTEP 15
const MM_TOP 16        ; four of the busiest: who + 1, share << 16 | usual
const MM_PIC 24        ; the slowest picture in each part of it, microseconds
const MM_STEP 84       ; eight steps: second, event, kind, app, value, 0

; the reports in the folder, the newest first, and what the second line of each says
static RLF 128
static RLT 1024
static RLN 8
; the text of a report while it is put together or read
static RTX 65536
static RTN 8

fn rpx i:i64 -> i64
  b = static RX
  ret b.u64[i]
endfn
fn rr_set i:i64 v:i64
  b = static RX
  b.u64[i] = v
endfn
fn mmt m:i64 k:i64 -> i64
  ret rpx(RR_MOM + m * MM_W + k)
endfn
fn mm_set m:i64 k:i64 v:i64
  rr_set(RR_MOM + m * MM_W + k, v)
endfn

; ---------------------------------------------------------------- the recorder in the kernel
static RCS 64
static RCA 8
; its state, asked for at most twice a second
fn rc_get k:i64 -> i64
  s = static RCS
  a = static RCA
  now = tick_real() + 1
  if now - a.u64[0] >= 15
    a.u64[0] = 0
  end
  if a.u64[0] == 0
    a.u64[0] = now
    q = static PFQ
    m = prf_get(6, 0, q)
    for i 0 8
      s.u64[i] = 0
      if m >= 64
        s.u64[i] = q.u64[i]
      end
    end
  end
  ret s.u64[k]
endfn
fn rc_fresh
  a = static RCA
  a.u64[0] = 0
endfn
; 0 none, 1 running, 2 finished and not read yet
fn rc_state -> i64
  ret rc_get(0)
endfn

fn tr_init win:i64
  as_set(win, K_RG, 127)
  n = static RCKN
  n.u64[0] = 0
  n = static RZN
  n.u64[0] = 0
  l = static RLW
  l.u64[0] = 0
endfn

; a record that has ended is read and saved by itself, also one that ended while the Task Manager was closed
fn tr_tick win:i64
  if rc_state() == 2
    if as_get(win, K_RST) == 0
      if as_get(win, K_RERR) != 3
        as_set(win, K_RST, 1)
        as_set(win, K_RAT, 0)
      end
    end
  end
endfn

; a slice of reading; 1 while there is more
fn tr_work win:i64 -> i64
  if as_get(win, K_RST) != 1
    ret 0
  end
  for i 0 6
    if as_get(win, K_RST) == 1
      rs_part(win)
    end
  end
  if as_get(win, K_RST) == 1
    ret 1
  end
  ret 0
endfn

fn tr_start win:i64
  if rc_state() == 2
    if as_get(win, K_RSURE) == 0
      as_set(win, K_RSURE, 1)
      ret
    end
    r = prf_do(4, 0)
  end
  as_set(win, K_RSURE, 0)
  as_set(win, K_RERR, 0)
  r = prf_do(1, as_get(win, K_RG))
  rc_fresh()
  if r == 0 - 12
    as_set(win, K_RERR, 1)
  end
  if r == 0 - 38
    as_set(win, K_RERR, 2)
  end
  if r == 0 - 11
    as_set(win, K_RERR, 7)
  end
endfn

; ---------------------------------------------------------------- reading the record
fn rs_wipe
  n = static RZN
  for i 0 8
    n.u64[i] = 0
  end
  s = static RZS
  for i 0 28800
    s.u32[i] = 0
  end
  p = static RZP
  for i 0 86400
    p.u16[i] = 0
  end
  q = static RZQ
  for i 0 192
    q.u64[i] = 0
  end
  x = static RX
  for i 0 RR_WORDS
    x.u64[i] = 0
  end
endfn

; who: kind | app << 8. 1 when the report names it
fn rs_named who:i64 -> i64
  n = static RCKN
  k = static RCK
  c = n.u64[0]
  if c == 0
    ret 1
  end
  if who & 15 == TKK_SYS
    ret 1
  end
  for i 0 c
    if k.u64[i] == who
      ret 1
    end
  end
  ret 0
endfn

; the line of who in the record; the last one holds everything there is no line for
fn rs_slot who:i64 -> i64
  q = static RZQ
  n = static RZN
  c = n.u64[1]
  if rs_named(who) == 0
    who = 15
  end
  for i 0 c
    if q.u64[i * 8] == who
      ret i
    end
  end
  if c >= RP_MAX - 1
    who = 15
    if c == RP_MAX
      ret RP_MAX - 1
    end
  end
  q.u64[c * 8] = who
  n.u64[1] = c + 1
  ret c
endfn

fn rs_second o:i64
  q = static PFQ
  s = static RZS
  n = static RZN
  t = q.u32[o]
  if t >= RZ_N
    ret
  end
  n.u64[4] = t
  n.u64[0] = imax(n.u64[0], t + 1)
  b = t * 8
  s.u32[b] = imin(q.u32[o + 1], 1000) | imin(q.u32[o + 9], 65535) << 16
  s.u32[b + 1] = q.u32[o + 2]
  s.u32[b + 2] = imin(q.u32[o + 3] + q.u32[o + 4], 0xffffffff)
  s.u32[b + 3] = imin(q.u32[o + 5] + q.u32[o + 6], 0xffffffff)
  s.u32[b + 4] = q.u32[o + 8]
  s.u32[b + 5] = q.u32[o + 7]
  s.u32[b + 6] = 1
endfn
fn rs_proc o:i64
  q = static PFQ
  r = static RZQ
  n = static RZN
  h = static RZP
  v = q.u32[o]
  i = rs_slot(v & 15 | (v >> 8 & 255) << 8)
  b = i * 8
  at = i * RZ_N + n.u64[4]
  c = imin(q.u32[o + 1], 1000)
  sum = imin(h.u16[at] + c, 1000)
  h.u16[at] = sum
  r.u64[b + 1] = r.u64[b + 1] + c
  r.u64[b + 2] = imax(r.u64[b + 2], sum)
  r.u64[b + 3] = imax(r.u64[b + 3], q.u32[o + 2])
  r.u64[b + 4] = imax(r.u64[b + 4], q.u32[o + 6])
  r.u64[b + 5] = r.u64[b + 5] + q.u32[o + 5]
  r.u64[b + 6] = r.u64[b + 6] | 1 << (v >> 16 & 31)
  r.u64[b + 7] = r.u64[b + 7] + 1
endfn
fn rs_event o:i64
  q = static PFQ
  e = static RZE
  n = static RZN
  if n.u64[2] >= 256
    ret
  end
  b = n.u64[2] * 8
  for i 0 7
    e.u64[b + i] = q.u32[o + i]
  end
  n.u64[2] = n.u64[2] + 1
endfn

; the next piece of the record: whole entries only, what is cut off is asked for again
fn rs_part win:i64
  q = static PFQ
  n = static RZN
  at = as_get(win, K_RAT)
  if at == 0
    rs_wipe()
    n.u64[3] = rc_get(2)
  end
  m = prf_get(7, at, q) / 4
  i = 0
  if at == 0
    if m < 16
      as_set(win, K_RST, 0)
      as_set(win, K_RERR, 6)
      r = prf_do(4, 0)
      ret
    end
    if q.u32[0] != 0x50524631
      as_set(win, K_RST, 0)
      as_set(win, K_RERR, 6)
      r = prf_do(4, 0)
      ret
    end
    rr_set(RR_GRP, q.u32[2])
    rr_set(2, q.u32[4])
    rr_set(RR_CORES, q.u32[5])
    rr_set(RR_MEM, q.u32[6])
    rr_set(RR_OWN, q.u32[7])
    rr_set(RR_LOST, q.u32[8])
    i = 16
  end
  while i < m
    t = q.u32[i]
    l = t >> 8
    if i + 1 + l > m
      break
    end
    k = t & 255
    if k == 1
      if l >= 10
        rs_second(i + 1)
      end
    end
    if k == 2
      if l >= 7
        rs_proc(i + 1)
      end
    end
    if k == 3
      if l >= 7
        rs_event(i + 1)
      end
    end
    i += 1 + l
  end
  if i == 0
    ; the end, or an entry longer than an answer, which there is not
    rs_done(win)
    ret
  end
  as_set(win, K_RAT, at + i * 4)
endfn

; ---------------------------------------------------------------- what the record says
fn rs_get t:i64 k:i64 -> i64
  s = static RZS
  ret s.u32[t * 8 + k]
endfn
fn rs_busy t:i64 -> i64
  ret rs_get(t, 0) & 65535
endfn
fn rs_late t:i64 -> i64
  ret rs_get(t, 0) >> 16
endfn
; the average share of line p from second a on, n seconds
fn rs_share p:i64 a:i64 n:i64 -> i64
  h = static RZP
  t = 0
  for i 0 n
    t += h.u16[p * RZ_N + a + i]
  end
  ret t / imax(n, 1)
endfn

; a moment of its own kind from second a, n seconds long: who was busy, who was busier than usual, and what else went on
fn rs_moment kind:i64 a:i64 n:i64
  m = rpx(RR_NM)
  if m >= MM_MAX
    ret
  end
  all = rpx(RR_N)
  n = clamp(n, 1, all - a)
  rr_set(RR_NM, m + 1)
  mm_set(m, MM_KIND, kind)
  mm_set(m, MM_AT, a)
  mm_set(m, MM_LEN, n)
  late = 0
  slow = 0
  files = 0
  net = 0
  busy = 0
  mem = 0
  for i 0 n
    t = a + i
    late += rs_late(t)
    slow = imax(slow, rs_get(t, 4))
    files += rs_get(t, 2)
    net += rs_get(t, 3)
    busy += rs_busy(t)
    mem = imax(mem, rs_get(t, 1))
  end
  ; the pictures of that time and of five seconds on both sides, in 60 parts at most
  from = imax(a - 5, 0)
  pn = imin(a + n + 5, all) - from
  st = (pn + 59) / 60
  for i 0 pn
    k = MM_PIC + i / st
    mm_set(m, k, imax(mmt(m, k), rs_get(from + i, 4)))
  end
  mm_set(m, MM_LATE, late)
  mm_set(m, MM_SLOW, slow)
  mm_set(m, MM_FILES, files / n)
  mm_set(m, MM_NET, net / n)
  mm_set(m, MM_BUSY, busy / n)
  mm_set(m, MM_MEM, mem)
  mm_set(m, MM_NPIC, (pn + st - 1) / st)
  mm_set(m, MM_PSTEP, st)
  rs_who(m, a, n)
  rs_steps(m, a, n)
endfn
; the four busiest, and the one that rose most. A process of NeOS is named only when no app or agent rose at least half as much
fn rs_who m:i64 a:i64 n:i64
  q = static RZQ
  c = static RZN
  np = c.u64[1]
  all = rpx(RR_N)
  done = 0
  for r 0 4
    best = 0 - 1
    bv = 0
    for p 0 np
      if done >> p & 1 == 0
        v = rs_share(p, a, n)
        if v > bv
          bv = v
          best = p
        end
      end
    end
    if best >= 0
      done = done | 1 << best
      us = (q.u64[best * 8 + 1] - bv * n) / imax(all - n, 1)
      mm_set(m, MM_TOP + r * 2, q.u64[best * 8] + 1)
      mm_set(m, MM_TOP + r * 2 + 1, bv << 16 | clamp(us, 0, 1000))
    end
  end
  ; who rose most
  for sys 0 2
    up = 0
    for r 0 4
      w = mmt(m, MM_TOP + r * 2)
      v = mmt(m, MM_TOP + r * 2 + 1)
      d = (v >> 16) - (v & 65535)
      own = 0
      if (w - 1) & 15 == TKK_SYS
        own = 1
      end
      if w == 16
        own = 2
      end
      if w != 0
        if own == sys
          if d > up
            if d > imax(mmt(m, MM_SHARE) - mmt(m, MM_USUAL), 0) * 2 * sys
              up = d
              mm_set(m, MM_WHO, w)
              mm_set(m, MM_SHARE, v >> 16)
              mm_set(m, MM_USUAL, v & 65535)
            end
          end
        end
      end
    end
  end
  for p 0 np
    if q.u64[p * 8] + 1 == mmt(m, MM_WHO)
      mm_set(m, MM_DRAW, q.u64[p * 8 + 4])
    end
  end
endfn
; what was written down shortly before and during it, eight entries at most
fn rs_steps m:i64 a:i64 n:i64
  e = static RZE
  c = static RZN
  ne = c.u64[2]
  k = 0
  for i 0 ne
    t = e.u64[i * 8]
    if t + 5 >= a
      if t <= a + n + 2
        if k < 8
          b = MM_STEP + k * 6
          mm_set(m, b, t)
          for j 1 5
            mm_set(m, b + j, e.u64[i * 8 + j])
          end
          k += 1
        end
      end
    end
  end
  mm_set(m, MM_NSTEP, k)
endfn

; 1 when a moment already covers second t
fn rs_covered t:i64 long:i64 -> i64
  n = rpx(RR_NM)
  for m 0 n
    if t + 3 >= mmt(m, MM_AT)
      if t <= mmt(m, MM_AT) + mmt(m, MM_LEN) + 3
        ; a mark of some seconds does not stand for minutes that were slow
        if mmt(m, MM_LEN) * 3 >= long
          ret 1
        end
      end
    end
  end
  ret 0
endfn

; runs of seconds in which what (1 pictures came late, 2 the processor was much busier than usual, 6 memory nearly full) holds,
; a gap of three seconds does not end one; those of at least min seconds or, for pictures, with enough of them
fn rs_runs what:i64 min:i64
  n = rpx(RR_N)
  from = 0 - 1
  last = 0
  sum = 0
  slow = 0
  lim = imax(rpx(RR_AVG) * 2, 200)
  end1 = n + 5
  for t 0 end1
    yes = 0
    if t < n
      if what == 1
        if rs_late(t) > 0
          yes = 1
          sum += rs_late(t)
          slow = imax(slow, rs_get(t, 4))
        end
      end
      if what == 2
        if rs_busy(t) >= lim
          yes = 1
        end
      end
      if what == 6
        if rs_get(t, 1) >= rpx(RR_MEM) / 100 * 90
          yes = 1
        end
      end
    end
    if yes != 0
      if from < 0
        from = t
      end
      last = t
    else
      if from >= 0
        if t - last > 3
          big = 0
          if last - from + 1 >= min
            big = 1
          end
          if what == 1
            big = 0
            if sum >= 6
              big = 1
            end
            if slow >= 60000
              big = 1
            end
          end
          if big != 0
            if rs_covered((from + last) / 2, last - from + 1) == 0
              rs_moment(what, from, last - from + 1)
            end
          end
          from = 0 - 1
          sum = 0
          slow = 0
        end
      end
    end
  end
endfn
; the moments an event tells of: a service that began again, a program that failed, a mark of the user
fn rs_told
  e = static RZE
  c = static RZN
  ne = c.u64[2]
  for i 0 ne
    b = i * 8
    k = e.u64[b + 1]
    kind = 0
    if k == PE_AGAIN
      kind = 3
    end
    if k == PE_ENDED
      if e.u64[b + 4] != 0
        kind = 4
      end
    end
    if k == PE_MARK
      kind = 5
    end
    if kind != 0
      t = imin(e.u64[b], imax(rpx(RR_N) - 1, 0))
      m = rpx(RR_NM)
      a = t
      n = 1
      if kind == 5
        ; a mark: the ten seconds before it too
        a = imax(t - 10, 0)
        n = t - a + 3
      end
      rs_moment(kind, a, n)
      if m < MM_MAX
        if kind != 5
          mm_set(m, MM_WHO, (e.u64[b + 2] & 15 | (e.u64[b + 3] & 255) << 8) + 1)
        end
      end
    end
  end
endfn
; the moments in the order of time
fn rs_order
  b = static RX
  n = rpx(RR_NM)
  for i 1 n
    j = i
    while j > 0
      if mmt(j - 1, MM_AT) <= mmt(j, MM_AT)
        break
      end
      p = RR_MOM + (j - 1) * MM_W
      for k 0 MM_W
        v = b.u64[p + k]
        b.u64[p + k] = b.u64[p + MM_W + k]
        b.u64[p + MM_W + k] = v
      end
      j -= 1
    end
  end
endfn

; the whole record is read: the report is worked out and saved
fn rs_done win:i64
  c = static RZN
  n = c.u64[0]
  rr_set(RR_VER, 1)
  rr_set(RR_N, n)
  m = pf_clock(rpx(2))
  if m < 0
    m = 9999
  end
  rr_set(RR_MIN, m)
  rr_set(RR_DAY, gget(G_DAY))
  k = static RCKN
  rr_set(RR_SCOPE, k.u64[0])
  rs_sums(n)
  rs_rows(n)
  rs_told()
  rs_runs(1, 1)
  rs_runs(2, 8)
  rs_runs(6, 5)
  rs_order()
  as_set(win, K_RST, 0)
  as_set(win, K_TAB, 7)
  as_set(win, K_RV, 1)
  as_set(win, K_RFILE, 0)
  if n == 0
    as_set(win, K_RERR, 6)
    as_set(win, K_RV, 0)
    r = prf_do(4, 0)
    rc_fresh()
    ret
  end
  rp_keep(win)
endfn
fn rs_sums n:i64
  sum = 0
  top = 0
  mtop = 0
  pics = 0
  late = 0
  slow = 0
  st = imax((n + 119) / 120, 1)
  for t 0 n
    v = rs_busy(t)
    sum += v
    top = imax(top, v)
    mtop = imax(mtop, rs_get(t, 1))
    pics += rs_get(t, 5)
    late += rs_late(t)
    slow = imax(slow, rs_get(t, 4))
    b = RR_BUK + t / st * 3
    rr_set(b, rpx(b) + v)
    rr_set(b + 1, rpx(b + 1) + rs_late(t))
    rr_set(b + 2, imax(rpx(b + 2), rs_get(t, 1)))
  end
  nb = (n + st - 1) / st
  for i 0 nb
    b = RR_BUK + i * 3
    rr_set(b, rpx(b) / imin(st, imax(n - i * st, 1)))
  end
  rr_set(RR_AVG, sum / imax(n, 1))
  rr_set(RR_TOP, top)
  rr_set(RR_MTOP, mtop)
  rr_set(RR_PICS, pics)
  rr_set(RR_LATE, late)
  rr_set(RR_SLOW, slow)
  rr_set(RR_STEP, st)
  rr_set(RR_NB, nb)
endfn
; the processes, the one that used most first
fn rs_rows n:i64
  q = static RZQ
  c = static RZN
  np = c.u64[1]
  rr_set(RR_NP, np)
  done = 0
  st = rpx(RR_STEP)
  nb = rpx(RR_NB)
  for r 0 np
    best = 0 - 1
    bv = 0 - 1
    for p 0 np
      if done >> p & 1 == 0
        if q.u64[p * 8 + 1] > bv
          bv = q.u64[p * 8 + 1]
          best = p
        end
      end
    end
    done = done | 1 << best
    b = RR_PRC + r * 8
    o = best * 8
    rr_set(b, q.u64[o])
    rr_set(b + 1, bv / imax(n, 1))
    rr_set(b + 2, q.u64[o + 2])
    rr_set(b + 3, q.u64[o + 3])
    rr_set(b + 4, q.u64[o + 4])
    rr_set(b + 5, q.u64[o + 5] / 1024)
    v = q.u64[o + 6]
    k = 0
    while v != 0
      k += v & 1
      v = v >> 1
    end
    rr_set(b + 6, k)
    for i 0 nb
      rr_set(RR_HEAT + r * 120 + i, rs_share(best, i * st, imin(st, n - i * st)))
    end
  end
endfn

; ---------------------------------------------------------------- the words of the report
fn tx_whom w:i64
  if w & 15 == 15
    tx_k(AT_RC_OTHERS)
    ret
  end
  tx_who(w & 15, w >> 8)
endfn
; when second t of the record was
fn tx_when t:i64
  m = rpx(RR_MIN)
  if m == 9999
    tx_n(t / 60)
    tx_c(':')
    tx_2(t % 60)
    ret
  end
  tx_hm((m + t / 60) % 1440)
endfn

; the heading of moment m
fn mo_head m:i64
  k = mmt(m, MM_KIND)
  w = mmt(m, MM_WHO)
  if k == 1
    if w != 0
      tx_whom(w - 1)
      tx_k(AT_RC_H1)
    else
      tx_k(AT_RC_H1B)
    end
    ret
  end
  if k == 2
    if w != 0
      tx_whom(w - 1)
      tx_k(AT_RC_H2)
    else
      tx_k(AT_RC_H2B)
    end
    ret
  end
  if k == 3
    tx_whom(w - 1)
    tx_k(AT_RC_H3)
    ret
  end
  if k == 4
    tx_whom(w - 1)
    tx_k(AT_RC_H4)
    ret
  end
  if k == 5
    tx_k(AT_RC_H5)
    ret
  end
  tx_k(AT_RC_H6)
endfn
; what the user noticed of it
fn mo_effect m:i64
  n = mmt(m, MM_LATE)
  if n == 0
    k = mmt(m, MM_KIND)
    if k == 3
      tx_k(AT_RC_EFIX)
      ret
    end
    if k == 4
      tx_k(AT_RC_ECRASH)
      ret
    end
    tx_k(AT_RC_ENONE)
    ret
  end
  tx_n(n)
  k = AT_RC_ELATE
  if n == 1
    k = AT_RC_ELATE1
  end
  tx_k(k)
  tx_ms(mmt(m, MM_SLOW))
  tx_c('.')
endfn
; reason r of moment m into the line; what kind of reason it is: 1 measured, 2 a best guess, 3 not known, 0 there is none
fn mo_why m:i64 r:i64 -> i64
  k = mmt(m, MM_KIND)
  w = mmt(m, MM_WHO)
  if r == 0
    if k == 3
      tx_k(AT_RC_WSVC)
      ret 1
    end
    if k == 4
      tx_k(AT_RC_WCRASH)
      ret 1
    end
    if k == 6
      tx_k(AT_RC_WMEM)
      tx_mem(mmt(m, MM_MEM))
      tx_k(AT_TM_OF)
      tx_mem(rpx(RR_MEM))
      tx_c('.')
      ret 1
    end
    if w == 0
      tx_k(AT_RC_WALL)
      tx_pc(mmt(m, MM_BUSY))
      tx_c('.')
      ret 1
    end
    tx_whom(w - 1)
    tx_k(AT_RC_WUSED)
    tx_pc(mmt(m, MM_SHARE))
    tx_k(AT_RC_WUSUAL)
    tx_pc(mmt(m, MM_USUAL))
    tx_c('.')
    ret 1
  end
  if r == 1
    if k >= 3
      if k != 5
        ret 0
      end
    end
    if mmt(m, MM_DRAW) < 8000
      ret 0
    end
    tx_k(AT_RC_WDRAW)
    tx_ms(mmt(m, MM_DRAW))
    tx_k(AT_RC_WDRAW2)
    ret 1
  end
  if r > 2
    ret 0
  end
  ; the guess: what else went on at the time
  if k == 3
    tx_k(AT_RC_NOTSVC)
    ret 3
  end
  if k == 4
    tx_k(AT_RC_NOTSVC)
    ret 3
  end
  if k == 6
    ret 0
  end
  if mmt(m, MM_MEM) >= rpx(RR_MEM) / 100 * 90
    tx_k(AT_RC_GMEM)
    ret 2
  end
  if mmt(m, MM_FILES) >= 4194304
    tx_k(AT_RC_GFILE)
    tx_rate(mmt(m, MM_FILES))
    tx_c('.')
    ret 2
  end
  if mmt(m, MM_NET) >= 524288
    tx_k(AT_RC_GNET)
    tx_rate(mmt(m, MM_NET))
    tx_c('.')
    ret 2
  end
  if w != 0
    if mmt(m, MM_SHARE) >= 100
      tx_k(AT_RC_GOWN)
      ret 2
    end
  end
  tx_k(AT_RC_NOTKNOWN)
  ret 3
endfn
; a thing worth doing, number i; 0 when there is no more
fn rp_do i:i64 -> i64
  n = rpx(RR_NM)
  slow = 0 - 1
  mem = 0
  svc = 0
  for m 0 n
    k = mmt(m, MM_KIND)
    if k == 1
      if slow < 0
        slow = m
      else
        if mmt(m, MM_LATE) > mmt(slow, MM_LATE)
          slow = m
        end
      end
    end
    if k == 6
      mem = 1
    end
    if k == 3
      svc = 1
    end
  end
  if i == 0
    if slow < 0
      tx_k(AT_RC_DNONE)
      ret 1
    end
    if mmt(slow, MM_WHO) == 0
      tx_k(AT_RC_DMARK)
      ret 1
    end
    ; 1: the desktop (TKK_SYS, PS_DESK), which cannot be closed
    if mmt(slow, MM_WHO) == 1
      tx_k(AT_RC_DDESK)
      ret 1
    end
    tx_k(AT_RC_DCLOSE)
    tx_whom(mmt(slow, MM_WHO) - 1)
    tx_k(AT_RC_DCLOSE2)
    ret 1
  end
  if i == 1
    if mem != 0
      tx_k(AT_RC_DMEM)
      ret 1
    end
    if svc != 0
      tx_k(AT_RC_DSVC)
      ret 1
    end
    if rpx(RR_LATE) * 100 < rpx(RR_PICS)
      tx_k(AT_RC_DGOOD)
      ret 1
    end
  end
  ret 0
endfn

; the line goes to the end of the text, with a new line after it
fn rt_line
  t = static RTX
  n = static RTN
  b = static TXLB
  l = tx_len()
  at = n.u64[0]
  if at + l + 1 < 65536
    for i 0 l
      t[at + i] = b[i]
    end
    t[at + l] = 10
    n.u64[0] = at + l + 1
  end
  tx_open()
endfn
fn rt_gap m:i64
  while tx_len() < m
    tx_c(32)
  end
endfn
; a word of 12 letters' width, then a value written by the caller
fn rt_key k:i64
  tx_open()
  tx_k(k)
  rt_gap(13)
endfn

; moment m as text; what the page of one moment shows and copies too
fn rt_moment m:i64
  tx_open()
  tx_k(AT_RC_TMOM)
  tx_n(m + 1)
  rt_line()
  rt_key(AT_RC_TTIME)
  tx_when(mmt(m, MM_AT))
  tx_k(AT_RC_TFOR)
  tx_dur(mmt(m, MM_LEN))
  rt_line()
  rt_key(AT_RC_TWHAT)
  mo_head(m)
  rt_line()
  rt_key(AT_RC_TEFF)
  mo_effect(m)
  rt_line()
  for r 0 3
    tx_open()
    rt_gap(13)
    k = mo_why(m, r)
    if k != 0
      ; the kind of reason goes in front of what was just written
      b = static TXLB
      w = static ATB
      n = imin(atext(AT_RC_T0 + k), 12)
      for i 0 n
        b[i] = w[i]
      end
      rt_line()
    end
  end
  rt_key(AT_RC_TELSE)
  tx_pc(mmt(m, MM_BUSY))
  tx_k(AT_RC_TELSE1)
  tx_rate(mmt(m, MM_FILES))
  tx_k(AT_RC_TELSE2)
  tx_rate(mmt(m, MM_NET))
  rt_line()
endfn

fn rp_text
  n = static RTN
  n.u64[0] = 0
  tx_open()
  tx_k(AT_RC_TITLE)
  rt_line()
  rp_line2()
  rt_line()
  rt_line()
  rt_key(AT_RC_TSTART)
  tx_when(0)
  rt_line()
  rt_key(AT_RC_TPROC)
  tx_pc(rpx(RR_AVG))
  tx_k(AT_RC_TAVG)
  tx_pc(rpx(RR_TOP))
  tx_k(AT_RC_THIGH)
  rt_line()
  rt_key(AT_RC_TMEMO)
  tx_mem(rpx(RR_MTOP))
  tx_k(AT_RC_THIGH1)
  tx_mem(rpx(RR_MEM))
  rt_line()
  rt_key(AT_RC_TPICS)
  tx_n(rpx(RR_PICS))
  tx_k(AT_RC_TDRAWN)
  tx_n(rpx(RR_LATE))
  tx_k(AT_RC_TLATE)
  tx_ms(rpx(RR_SLOW))
  rt_line()
  rt_key(AT_RC_TOWN)
  tx_pc(rpx(RR_OWN))
  rt_line()
  if rpx(RR_LOST) > 0
    rt_key(AT_RC_TLOST)
    tx_n(rpx(RR_LOST))
    tx_k(AT_TM_LOST)
    rt_line()
  end
  rt_line()
  m = rpx(RR_NM)
  for i 0 m
    rt_moment(i)
    rt_line()
  end
  tx_k(AT_RC_TTAB)
  rt_line()
  np = rpx(RR_NP)
  for i 0 np
    b = RR_PRC + i * 8
    tx_whom(rpx(b))
    rt_gap(20)
    tx_pc(rpx(b + 1))
    rt_gap(30)
    tx_pc(rpx(b + 2))
    rt_gap(40)
    tx_mem(rpx(b + 3))
    rt_gap(52)
    if rpx(b + 4) > 0
      tx_ms(rpx(b + 4))
    else
      tx_dash()
    end
    rt_line()
  end
  rt_line()
  tx_k(AT_RC_TGUESS)
  rt_line()
  rt_line()
endfn
; how long, and how many moments: the second line of the file, shown in the list of earlier ones
fn rp_line2
  tx_dur(rpx(RR_N))
  tx_c(',')
  tx_c(32)
  n = rpx(RR_NM)
  if n == 0
    tx_k(AT_RC_NOMOM)
    ret
  end
  tx_n(n)
  k = AT_RC_MOMS
  if n == 1
    k = AT_RC_MOM1
  end
  tx_k(k)
endfn

; the numbers behind the words: noughts that follow each other as -n
fn rp_nums
  tx_open()
  tx_k(AT_RC_NUMS)
  rt_line()
  i = 0
  while i < RR_WORDS
    z = 0
    while i + z < RR_WORDS
      if rpx(i + z) != 0
        break
      end
      z += 1
    end
    if z > 1
      tx_c('-')
      tx_raw(z)
      i += z
    else
      tx_raw(rpx(i) & 0xffffffffffff)
      i += 1
    end
    tx_c(32)
    if tx_len() > 900
      rt_line()
    end
  end
  rt_line()
endfn

fn rp_keep win:i64
  rp_text()
  rp_nums()
  d = tm_dir(1)
  ok = 0
  if d > 0
    ; the name: the day and the minute it began; a second one of the same minute replaces nothing
    for turn 0 9
      if ok == 0
        tx_open()
        tx_k(AT_RC_FILE)
        v = rpx(RR_DAY)
        if v > 0
          tx_day(v - 1)
          tx_c(32)
        end
        m = rpx(RR_MIN)
        if m != 9999
          tx_2(m / 60)
          tx_c('.')
          tx_2(m % 60)
        end
        if turn > 0
          tx_c(32)
          tx_n(turn + 1)
        end
        tx_k(AT_RC_EXT)
        b = static TXLB
        n = tx_len()
        s = slice b 0 n
        if vfs_find(d, s) == 0
          f = vfs_make(d, s, VKIND_FILE)
          if f > 0
            t = static RTX
            l = static RTN
            n = l.u64[0]
            s = slice t 0 n
            if afs_put(f, s, n) != 0
              ok = f
            else
              n = vfs_remove(f)
            end
          end
          break
        end
      end
    end
  end
  if ok != 0
    as_set(win, K_RFILE, ok)
    as_set(win, K_RERR, 4)
    r = prf_do(4, 0)
    rc_fresh()
  else
    as_set(win, K_RERR, 3)
  end
  rl_make()
endfn
; a day since 1970 as 2027-01-02, so that the names stand in the order of time
fn tx_day d:i64
  z = d + 719468
  era = z / 146097
  doe = z - era * 146097
  yoe = (doe - doe / 1460 + doe / 36524 - doe / 146096) / 365
  doy = doe - (365 * yoe + yoe / 4 - yoe / 100)
  mp = (5 * doy + 2) / 153
  y = yoe + era * 400
  m = mp + 3
  if m > 12
    m -= 12
    y += 1
  end
  tx_raw(y)
  tx_c('-')
  tx_2(m)
  tx_c('-')
  tx_2(doy - (153 * mp + 2) / 5 + 1)
endfn

; ---------------------------------------------------------------- the reports that are there
fn rl_make
  l = static RLF
  n = static RLN
  t = static RLT
  q = static PFQ
  n.u64[0] = 0
  d = tm_dir(0)
  if d == 0
    ret
  end
  all = static RTX
  a = slice all 0 32768
  c = vfs_list(d, a)
  nm = static TMB
  k = 0
  ; the list is in the order of the names: the last ones are the newest
  for j 0 c
    f = a.u64[c - 1 - j]
    if k < 12
      m = vfs_name(f, nm)
      if rl_is(m) != 0
        l.u64[k] = f
        g = afs_read(f, 0, q, imin(afs_size(f), 120))
        w = 0
        i = 0
        line = 0
        while i < g
          if q[i] == 10
            line += 1
          else
            if line == 1
              if w < 60
                t[k * 64 + 1 + w] = q[i]
                w += 1
              end
            end
          end
          i += 1
        end
        t[k * 64] = w
        k += 1
      end
    end
  end
  n.u64[0] = k
endfn
; the name in TMB, m letters, is one of a report: it begins like one
fn rl_is m:i64 -> i64
  nm = static TMB
  b = static ATB
  n = atext(AT_RC_FILE)
  if m < n
    ret 0
  end
  for i 0 n
    if nm[i] != b[i]
      ret 0
    end
  end
  ret 1
endfn
static RLW 8             ; the tick it was last looked for, + 1
fn rl_n -> i64
  w = static RLW
  now = tick_real() + 1
  if w.u64[0] != 0
    if now - w.u64[0] >= 150
      w.u64[0] = 0
    end
  end
  if w.u64[0] == 0
    ; a report can also come or go in Files
    w.u64[0] = now
    rl_make()
  end
  n = static RLN
  ret n.u64[0]
endfn

; the numbers of file f into x; 1 when it is a report. Every number is brought into bounds by rx_mend
fn rp_load f:i64 x:buf64 -> i64
  t = static RTX
  n = imin(afs_size(f), 65536)
  n = afs_read(f, 0, t, n)
  ; the numbers begin behind a line that says so
  b = static ATB
  m = atext(AT_RC_NUMS)
  i = 0
  at = 0 - 1
  while i + m < n
    if t[i] == b[0]
      same = 1
      for j 0 m
        if t[i + j] != b[j]
          same = 0
        end
      end
      if same != 0
        at = i + m
        break
      end
    end
    i += 1
  end
  if at < 0
    ret 0
  end
  k = 0
  v = 0
  got = 0
  neg = 0
  i = at
  while i < n
    c = t[i]
    i += 1
    if c == '-'
      neg = 1
    end
    if c u>= 48
      if c <= 57
        v = (v * 10 + c - 48) & 0xffffffffffff
        got = 1
      end
    else
      if c <= 32
        if got != 0
          if neg != 0
            while v > 0
              if k < RR_WORDS
                x.u64[k] = 0
              end
              k += 1
              v -= 1
              if k > RR_WORDS
                break
              end
            end
          else
            if k < RR_WORDS
              x.u64[k] = v
            end
            k += 1
          end
          v = 0
          got = 0
          neg = 0
        end
      end
    end
  end
  if k != RR_WORDS
    ret 0
  end
  if x.u64[0] != 1
    ret 0
  end
  rx_mend(x)
  ret 1
endfn
; a file can hold anything: counts and places are kept inside the report
fn rx_mend x:buf64
  x.u64[RR_N] = clamp(x.u64[RR_N], 1, RZ_N)
  x.u64[RR_NP] = clamp(x.u64[RR_NP], 0, RP_MAX)
  x.u64[RR_NM] = clamp(x.u64[RR_NM], 0, MM_MAX)
  x.u64[RR_NB] = clamp(x.u64[RR_NB], 1, 120)
  x.u64[RR_STEP] = clamp(x.u64[RR_STEP], 1, 30)
  for m 0 MM_MAX
    o = RR_MOM + m * MM_W
    x.u64[o] = clamp(x.u64[o], 1, 6)
    x.u64[o + MM_AT] = clamp(x.u64[o + MM_AT], 0, RZ_N)
    x.u64[o + MM_LEN] = clamp(x.u64[o + MM_LEN], 1, RZ_N)
    x.u64[o + MM_NPIC] = clamp(x.u64[o + MM_NPIC], 0, 60)
    x.u64[o + MM_NSTEP] = clamp(x.u64[o + MM_NSTEP], 0, 8)
    x.u64[o + MM_PSTEP] = clamp(x.u64[o + MM_PSTEP], 1, 60)
  end
endfn

fn rp_open win:i64 i:i64
  l = static RLF
  if i >= rl_n()
    ret
  end
  x = static RX
  as_set(win, K_RERR, 0)
  if rp_load(l.u64[i], x) == 0
    as_set(win, K_RERR, 6)
    as_set(win, K_RV, 0)
    ret
  end
  as_set(win, K_RFILE, l.u64[i])
  as_set(win, K_RV, 1)
endfn

; ---------------------------------------------------------------- the pages
fn pg_rec win:i64 x:i64 y:i64 w:i64 h:i64
  v = as_get(win, K_RV)
  if v == 0
    rc_page(win, x, y, w, h)
  end
  if v == 1
    rp_page(win, x, y, w, h)
  end
  if v == 2
    mo_page(win, x, y, w, h)
  end
  if v == 3
    rq_page(win, x, y, w, h)
  end
endfn

fn rg_ic i:i64 -> i64
  if i == 0
    ret 45
  end
  if i == 1
    ret 49
  end
  if i == 2
    ret 50
  end
  if i == 3
    ret 10
  end
  if i == 4
    ret 27
  end
  if i == 5
    ret 133
  end
  if i == 6
    ret 35
  end
  ret 130
endfn

; what to record, which apps, and the button; or the recording that runs
fn rc_page win:i64 x:i64 y:i64 w:i64 h:i64
  bx = x + 24
  bw = w - 48
  st = rc_state()
  dk(F_H2, bx, y + 16, AT_RC_PAGE, th_ink())
  tx_open()
  tx_k(AT_RC_PAGESAY)
  tx_at(F_SMALL, bx, y + 52, fit(bw, th_muted()))
  rw = imin(bw * 36 / 100, 320)
  lw = bw - rw - 16
  if w < 700
    lw = bw
    rw = 0
  end
  yy = y + 92
  if st == 1
    rc_live(win, bx, yy, lw, 300)
  else
    dk(F_BTN, bx, yy, AT_RC_WHAT, th_ink())
    cw0 = (lw - 10) / 2
    for i 0 8
      cx = bx + i % 2 * (cw0 + 10)
      cy = yy + 30 + i / 2 * 64
      on = as_get(win, K_RG) >> i & 1
      if on != 0
        rrect(cx, cy, cw0, 56, pk(9, pu_tint(PU_GREEN), 256))
      else
        edged(cx, cy, cw0, 56, 9)
      end
      ic(rg_ic(i), cx + 14, cy + 19, 18, pu_ink(PU_GREEN))
      tx_open()
      tx_k(AT_RC_G0 + i)
      tx_at(F_BTN, cx + 44, cy + 8, fit(cw0 - 84, th_ink()))
      tx_open()
      tx_k(AT_RC_GS0 + i)
      tx_at(F_SMALL, cx + 44, cy + 30, fit(cw0 - 84, th_muted()))
      rc_tick(cx + cw0 - 34, cy + 18, on)
      hit(580 + i, cx, cy, cw0, 56)
    end
    yy += 30 + 4 * 64 + 14
    rc_apps(win, bx, yy, lw, y + h - yy - (700 - imin(w, 700) + 699) / 700 * 60)
  end
  if rw != 0
    rc_side(win, bx + lw + 16, y + 92, rw, h - 110)
  else
    if st != 1
      hot_set(1)
      btn(532, bx, y + h - 54, 180, AT_RC_START)
    end
  end
endfn
; a box with a tick
fn rc_tick x:i64 y:i64 on:i64
  if on != 0
    rrect(x, y, 20, 20, pk(5, pu_bar(PU_GREEN), 256))
    ic(52, x + 3, y + 3, 14, th_card())
  else
    edged(x, y, 20, 20, 5)
  end
endfn
; the apps the report names: everything, or those pressed
fn rc_apps win:i64 x:i64 y:i64 w:i64 h:i64
  dk(F_BTN, x, y, AT_RC_WHICH, th_ink())
  only = as_get(win, K_RSC)
  segs(530, x, y + 28, 2 << 32 | 104, AT_RC_S0 << 8 | only)
  tx_open()
  tx_k(AT_RC_SSAY0 + only)
  tx_at(F_SMALL, x + 222, y + 36, fit(w - 224, th_muted()))
  n = pr_n()
  xx = x
  yy = y + 76
  for i 0 n
    if pr_get(i, PR_KIND) != TKK_SYS
      tx_open()
      tx_row(i)
      bw = tx_wide(F_SMALL) + 50
      if xx + bw > x + w
        xx = x
        yy += 42
      end
      if yy + 34 <= y + h - 10
        on = 0
        if only != 0
          on = rk_has(pr_who(i))
        end
        if on != 0
          rrect(xx, yy, bw, 34, pk(17, pu_bar(PU_GREEN), 256))
          rrect(xx + 1, yy + 1, bw - 2, 32, pk(16, pu_tint(PU_GREEN), 256))
        else
          edged(xx, yy, bw, 34, 17)
        end
        pr_icon(i, xx + 10, yy + 8, 18)
        tx_at(F_SMALL, xx + 36, yy + 7, fit(bw, th_ink()))
        hit(540 + i, xx, yy, bw, 34)
        xx += bw + 8
      end
    end
  end
endfn
fn pr_who i:i64 -> i64
  ret pr_get(i, PR_KIND) | (pr_get(i, PR_APP) & 255) << 8
endfn
fn rk_has who:i64 -> i64
  n = static RCKN
  k = static RCK
  c = n.u64[0]
  for i 0 c
    if k.u64[i] == who
      ret 1
    end
  end
  ret 0
endfn
fn rk_flip who:i64
  n = static RCKN
  k = static RCK
  c = n.u64[0]
  for i 0 c
    if k.u64[i] == who
      k.u64[i] = k.u64[c - 1]
      n.u64[0] = c - 1
      ret
    end
  end
  if c < 16
    k.u64[c] = who
    n.u64[0] = c + 1
  end
endfn

; what to expect, the button, and the reports that are there
fn rc_side win:i64 x:i64 y:i64 w:i64 h:i64
  tm_card(x, y, w, h)
  ix = x + 18
  iw = w - 36
  yy = y + 16
  if rc_state() != 1
    dk(F_ROWT, ix, yy, AT_RC_READY, th_ink())
    yy += 30
    for i 0 4
      tx_open()
      tx_k(AT_RC_V0 + i)
      tm_line(ix, yy, iw, AT_RC_L0 + i)
      yy += 34
    end
    tx_open()
    tx_k(AT_RC_PRIV)
    yy += 8 + tx_wrap(F_SMALL, ix, yy + 8, fit(iw, th_muted()), 20 << 32 | 5) * 20 + 10
    e = as_get(win, K_RERR)
    k = 0
    if e == 1
      k = AT_RC_NOMEM
    end
    if e == 2
      k = AT_RC_NOMON
    end
    if e == 3
      k = AT_RC_NOSAVE
    end
    if e == 7
      k = AT_RC_SOON
    end
    if e == 6
      k = AT_RC_BADFILE
    end
    if as_get(win, K_RSURE) != 0
      k = AT_RC_SURE
    end
    if k != 0
      tx_open()
      tx_k(k)
      yy += tx_wrap(F_SMALL, ix, yy, fit(iw, pu_ink(PU_ROSE)), 20 << 32 | 4) * 20 + 10
    end
    if as_get(win, K_RST) == 1
      dk(F_SMALL, ix, yy, AT_RC_READING, th_ink())
      n = static RZN
      tm_bar(ix, yy + 24, iw, as_get(win, K_RAT), imax(n.u64[3], 1), PU_GREEN)
      yy += 48
    else
      hot_set(1)
      btn(532, ix, yy, iw, AT_RC_START)
      yy += 52
    end
  end
  if rc_state() != 1
    rrect(ix, yy, iw, 1, pk(0, th_line(), 256))
  end
  dk(F_BTN, ix, yy + 12, AT_RC_EARLIER, th_ink())
  rl_draw(win, ix, yy + 40, iw, y + h - yy - 50)
endfn
fn rl_draw win:i64 x:i64 y:i64 w:i64 h:i64
  n = rl_n()
  l = static RLF
  t = static RLT
  nm = static TMB
  if n == 0
    dk(F_SMALL, x, y, AT_RC_NOEARLY, th_muted())
    ret
  end
  for i 0 n
    yy = y + i * 54
    if yy + 50 <= y + h
      on = 0
      if as_get(win, K_RV) == 3
        r = static RY
        if r.u64[RR_WORDS - 1] == i + 1
          on = 1
        end
      end
      row_bg(x - 8, yy, w + 16, 50, on)
      ic(44, x, yy + 16, 18, pu_ink(PU_GREEN))
      a = atext(AT_RC_FILE)
      m = vfs_name(l.u64[i], nm)
      m = imax(m - a - 4, 0)
      s = slice nm a m
      dtf(F_BTN, x + 30, yy + 5, s, fit(w - 50, th_ink()))
      m = t[i * 64]
      o = i * 64 + 1
      s = slice t o m
      dtf(F_SMALL, x + 30, yy + 26, s, fit(w - 50, th_muted()))
      ic(86, x + w - 16, yy + 18, 14, th_muted())
      hit(600 + i, x - 8, yy, w + 16, 50)
    end
  end
endfn

; while it records: how long, what it costs, a mark and the end
fn rc_live win:i64 x:i64 y:i64 w:i64 h:i64
  tm_card(x, y, w, h)
  rrect(x + 22, y + 26, 14, 14, pk(7, pu_bar(PU_ROSE), 256))
  dk(F_ROWT, x + 48, y + 20, AT_RC_RUNS, th_ink())
  n = rc_get(1)
  tx_open()
  tx_2(n / 60)
  tx_c(':')
  tx_2(n % 60)
  tx_end(F_H1, x + w - 22, y + 14, th_ink())
  bw = w - 44
  rrect(x + 22, y + 74, bw, 8, pk(4, th_ink(), 28))
  rrect(x + 22, y + 74, imax(bw * imin(n, RZ_N) / RZ_N, 8), 8, pk(4, pu_bar(PU_ROSE), 256))
  rrect(x + 22 + bw / 2, y + 70, 2, 16, pk(1, th_muted(), 256))
  tx_open()
  tx_hm(pf_clock(rc_get(6)))
  tx_at(F_SMALL, x + 22, y + 90, fit(80, th_muted()))
  dkc(F_SMALL, x + 22, bw, y + 90, AT_RC_HALF, th_muted())
  tx_open()
  m = pf_clock(rc_get(6))
  if m >= 0
    tx_hm((m + 60) % 1440)
    tx_c(',')
    tx_c(32)
  end
  tx_k(AT_RC_STOPS)
  tx_end(F_SMALL, x + w - 22, y + 90, th_muted())
  tx_open()
  tx_n(rc_get(4))
  tm_line(x + 22, y + 120, bw, AT_RC_SLOWSO)
  tx_open()
  tx_pc(rc_get(5))
  tx_k(AT_RC_OFPROC)
  tx_mem(rc_get(2) / 1024)
  tm_line(x + 22, y + 154, bw, AT_RC_COST)
  tx_open()
  tx_k(AT_RC_MEMONLY)
  tx_wrap(F_SMALL, x + 22, y + 196, fit(bw, th_muted()), 20 << 32 | 2)
  btni(534, x + 22, y + 246, 190, 40 << 16 | AT_RC_MARK)
  hot_set(1)
  btn(533, x + w - 22 - 220, y + 246, 220, AT_RC_STOP)
endfn

; the recorder in short, for its card in the Overview
fn rc_short win:i64 x:i64 y:i64 w:i64 h:i64
  st = rc_state()
  if st == 1
    rrect(x, y + 8, 12, 12, pk(6, pu_bar(PU_ROSE), 256))
    n = rc_get(1)
    tx_open()
    tx_2(n / 60)
    tx_c(':')
    tx_2(n % 60)
    tx_at(F_H2, x + 24, y - 4, fit(w, th_ink()))
    btn(533, x + w - 110, y, 110, AT_RC_STOP)
    ret
  end
  tx_open()
  tx_k(AT_RC_CARDSAY)
  tx_wrap(F_SMALL, x, y, fit(w - 190, th_muted()), 20 << 32 | 3)
  btn(535, x + w - 176, y, 176, AT_RC_NEW)
endfn

; a word on a small pill: what kind of reason it is
fn rc_mark x:i64 y:i64 k:i64 -> i64
  hu = PU_GREEN
  if k == 2
    hu = PU_AMBER
  end
  if k == 3
    hu = PU_SLATE
  end
  w = dkw(F_TINY, AT_RC_M0 + k) + 16
  rrect(x, y + 1, w, 18, pk(9, pu_tint(hu), 256))
  dk(F_TINY, x + 8, y + 2, AT_RC_M0 + k, pu_ink(hu))
  ret w
endfn
; the number of a moment in a dark circle
fn rc_no x:i64 y:i64 m:i64
  rrect(x, y, 20, 20, pk(10, th_ink(), 256))
  tx_open()
  tx_n(m + 1)
  a = tx_wide(F_TINY)
  tx_at(F_TINY, x + (20 - a) / 2, y + 2, fit(40, th_card()))
endfn

; the reasons of moment m, one under the other; where they end
fn rc_whys m:i64 x:i64 y:i64 w:i64 -> i64
  for r 0 3
    tx_open()
    k = mo_why(m, r)
    if k != 0
      rc_mark(x, y, k)
      y += 22
      y += tx_wrap(F_SMALL, x, y, fit(w, th_ink()), 19 << 32 | 4) * 19 + 8
    end
  end
  ret y
endfn

; ---------------------------------------------------------------- the report
fn rp_page win:i64 x:i64 y:i64 w:i64 h:i64
  bx = x + 24
  bw = w - 48
  tx_open()
  tx_k(AT_RC_REPORT)
  if rpx(RR_DAY) > 0
    if rpx(RR_DAY) == gget(G_DAY)
      tx_k(AT_RC_TODAY)
    else
      tx_day(rpx(RR_DAY) - 1)
    end
    tx_c(32)
  end
  tx_when(0)
  tx_at(F_H2, bx, y + 16, fit(bw - 290, th_ink()))
  tx_open()
  if rpx(RR_SCOPE) == 0
    tx_k(AT_RC_ALLP)
  else
    tx_k(AT_RC_SOMEP)
  end
  tx_k(AT_RC_COSTS)
  tx_pc(rpx(RR_OWN))
  tx_k(AT_RC_COSTS2)
  if rpx(RR_LOST) > 0
    tx_c(32)
    tx_n(rpx(RR_LOST))
    tx_k(AT_TM_LOST)
  end
  tx_at(F_SMALL, bx, y + 52, fit(bw - 290, th_muted()))
  btni(536, bx + bw - 274, y + 24, 112, 29 << 16 | AT_RC_COMP)
  btni(535, bx + bw - 154, y + 24, 154, 83 << 16 | AT_RC_NEW)
  rw = imin(bw * 30 / 100, 320)
  gap = 14
  if w < 780
    rw = 0
    gap = 0
  end
  lw = bw - rw - gap
  yy = y + 86
  tm_card(bx, yy, lw, 88)
  fw = (lw - 36) / 4
  tx_open()
  tx_dur(rpx(RR_N))
  tm_fact(bx + 18, yy + 12, fw, AT_RC_F0, 0)
  tx_open()
  tx_pc(rpx(RR_AVG))
  tm_fact(bx + 18 + fw, yy + 12, fw, AT_RC_F0 + 1, 0)
  tx_open()
  tx_k(AT_RC_UPTO)
  tx_pc(rpx(RR_TOP))
  tx_at(F_SMALL, bx + 18 + fw, yy + 58, fit(fw, th_muted()))
  tx_open()
  tx_n(rpx(RR_LATE))
  tm_fact(bx + 18 + fw * 2, yy + 12, fw, AT_RC_F0 + 2, AT_RC_OVER)
  tx_open()
  tx_mem(rpx(RR_MTOP))
  tm_fact(bx + 18 + fw * 3, yy + 12, fw, AT_RC_F0 + 3, 0)
  yy += 100
  low = 124
  rp_strips(win, bx, yy, lw, y + h - 18 - low - 12 - yy)
  yy = y + h - 18 - low
  hw = (lw - 12) / 2
  tm_card(bx, yy, hw, low)
  dk(F_BTN, bx + 18, yy + 12, AT_RC_WORTH, th_ink())
  ty = yy + 38
  for i 0 2
    tx_open()
    if rp_do(i) != 0
      ic(52, bx + 18, ty + 2, 14, pu_ink(PU_GREEN))
      ty += tx_wrap(F_SMALL, bx + 42, ty, fit(hw - 60, th_ink()), 19 << 32 | 2) * 19 + 5
    end
  end
  sx = bx + hw + 12
  tm_card(sx, yy, hw, low)
  dk(F_BTN, sx + 18, yy + 12, AT_RC_SHARE, th_ink())
  e = as_get(win, K_RERR)
  tx_open()
  if e == 3
    tx_k(AT_RC_NOSAVE)
  else
    if e == 5
      tx_k(AT_RC_COPIED)
    else
      tx_k(AT_RC_SHARESAY)
    end
  end
  tx_wrap(F_SMALL, sx + 18, yy + 36, fit(hw - 36, th_muted()), 19 << 32 | 2)
  btn(537, sx + 18, yy + 80, (hw - 46) / 2, AT_RC_VEGA)
  btn(538, sx + 28 + (hw - 46) / 2, yy + 80, (hw - 46) / 2, AT_RC_COPYT)
  if rw != 0
    rp_moms(win, bx + lw + 14, y + 86, rw, h - 104)
  end
endfn

; the whole computer as a curve and each process as a strip, paler for less and deeper for more, on one line of time
fn rp_strips win:i64 x:i64 y:i64 w:i64 h:i64
  tm_card(x, y, w, h)
  dk(F_BTN, x + 18, y + 12, AT_RC_WHOWHEN, th_ink())
  dkr(F_SMALL, x + w - 18, y + 13, AT_RC_PALE, th_muted())
  nb = rpx(RR_NB)
  sx = x + 168
  sw = w - 168 - 128
  top = y + 64
  gh = 54
  g = static GRV
  most = 200
  ; the curve takes 60 values: two parts of the record are one
  nn = imin(nb, 60)
  for i 0 nn
    v = rpx(RR_BUK + i * nb / nn * 3)
    if nb > 60
      v = imax(v, rpx(RR_BUK + (i * nb / nn + 1) * 3))
    end
    g.u64[i] = v
    most = imax(most, v)
  end
  dk(F_SMALL, x + 18, top + 18, AT_RC_WHOLEC, th_ink())
  graph(sx, top, sw << 16 | gh, pu_bar(PU_GREEN), nn, most)
  tx_open()
  tx_pc(rpx(RR_AVG))
  tx_end(F_SMALL, x + w - 70, top + 18, th_ink())
  tx_open()
  tx_pc(rpx(RR_TOP))
  tx_end(F_SMALL, x + w - 16, top + 18, th_muted())
  yy = top + gh + 10
  np = rpx(RR_NP)
  rows = imin(np, imax((y + h - 32 - yy) / 26, 0))
  rh = clamp((y + h - 32 - yy) / imax(rows, 1), 26, 36)
  for r 0 rows
    rp_strip(x, yy + r * rh, sx << 32 | sw, w, r)
  end
  by = yy + rows * rh
  ; the numbered moments and a line down from each
  n = rpx(RR_NM)
  all = imax(rpx(RR_N), 1)
  for m 0 n
    mx = sx + sw * mmt(m, MM_AT) / all
    rrect(mx, top - 6, 1, by - top + 4, pk(0, th_ink(), 110))
    rc_no(mx - 10, top - 26, m)
    hit(620 + m, mx - 14, top - 30, 28, 28)
  end
  for i 0 5
    tx_open()
    s = rpx(RR_N) * i / 4
    if rpx(RR_N) < 300
      ; a short one counts from its start: all its minutes would read the same
      tx_n(s / 60)
      tx_c(':')
      tx_2(s % 60)
    else
      tx_when(s)
    end
    a = tx_wide(F_TINY)
    tx_at(F_TINY, sx + sw * i / 4 - a * i / 4, by + 6, fit(80, th_muted()))
  end
  dkr(F_TINY, x + w - 70, by + 6, AT_RC_AVG, th_muted())
  dkr(F_TINY, x + w - 16, by + 6, AT_RC_HIGH, th_muted())
endfn
fn rp_icon who:i64 x:i64 y:i64 s:i64
  k = who & 15
  a = who >> 8 & 255
  if k == TKK_AGENT
    icon(35, x, y, s, PU_VIOLET)
    ret
  end
  if k == TKK_SYS
    icon(ps_glyph(a), x, y, s, PU_SLATE)
    ret
  end
  if k == 15
    icon(84, x, y, s, PU_SLATE)
    ret
  end
  icon(app_glyph(a), x, y, s, app_purpose(a))
endfn
; neighbours of the same depth are one box: a quiet strip takes little to draw
fn rp_strip x:i64 y:i64 ss:i64 w:i64 r:i64
  sx = ss >> 32
  sw = ss & 0xffffffff
  b = RR_PRC + r * 8
  rp_icon(rpx(b), x + 18, y + 2, 18)
  tx_open()
  tx_whom(rpx(b))
  tx_at(F_SMALL, x + 44, y + 1, fit(116, th_ink()))
  nb = rpx(RR_NB)
  rrect(sx, y + 3, sw, 16, pk(3, th_ink(), 12))
  from = 0
  was = 0
  nb1 = nb + 1
  col = pu_bar(PU_GREEN)
  for i 0 nb1
    d = 0
    if i < nb
      ; eight depths: a tenth of the computer is half the colour
      v = rpx(RR_HEAT + r * 120 + i)
      d = imin((v * 8 + 99) / 100, 8)
      if v > 200
        d = imin(8 + v / 200, 10)
      end
    end
    if d != was
      if was > 0
        a = sx + sw * from / nb
        rrect(a, y + 3, sx + sw * i / nb - a, 16, pk(0, col, was * 23 + 14))
      end
      from = i
      was = d
    end
  end
  tx_open()
  tx_pc(rpx(b + 1))
  tx_end(F_SMALL, x + w - 70, y + 1, th_ink())
  tx_open()
  tx_pc(rpx(b + 2))
  tx_end(F_SMALL, x + w - 16, y + 1, th_muted())
endfn

; the moments in words
fn rp_moms win:i64 x:i64 y:i64 w:i64 h:i64
  tm_card(x, y, w, h)
  dk(F_ROWT, x + 18, y + 14, AT_RC_WHY, th_ink())
  n = rpx(RR_NM)
  yy = y + 50
  foot = y + h - 56
  if n == 0
    tx_open()
    tx_k(AT_RC_QUIET)
    tx_wrap(F_SMALL, x + 18, yy, fit(w - 36, th_muted()), 20 << 32 | 5)
  end
  top = clamp(as_get(win, K_RSCR), 0, imax(n - 1, 0))
  as_set(win, K_RSCR, top)
  for m top n
    if yy + 84 < foot
      y0 = yy
      rc_no(x + 16, yy, m)
      tx_open()
      mo_head(m)
      yy += tx_wrap(F_BTN, x + 46, yy - 1, fit(w - 64, th_ink()), 20 << 32 | 2) * 20
      tx_open()
      tx_when(mmt(m, MM_AT))
      tx_k(AT_RC_TFOR)
      tx_dur(mmt(m, MM_LEN))
      tx_at(F_SMALL, x + 46, yy, fit(w - 64, th_muted()))
      yy += 22
      tx_open()
      mo_effect(m)
      yy += tx_wrap(F_SMALL, x + 46, yy, fit(w - 64, th_ink()), 19 << 32 | 2) * 19 + 4
      if yy + 120 < foot
        yy = rc_whys(m, x + 46, yy, w - 64)
      end
      hit(620 + m, x + 8, y0 - 6, w - 16, yy - y0 + 4)
      rrect(x + 18, yy, w - 36, 1, pk(0, th_line(), 256))
      yy += 14
    end
  end
  tx_open()
  tx_k(AT_RC_GUESSAY)
  tx_wrap(F_SMALL, x + 18, y + h - 48, fit(w - 36, th_muted()), 19 << 32 | 2)
endfn

; ---------------------------------------------------------------- one moment
fn mo_page win:i64 x:i64 y:i64 w:i64 h:i64
  m = clamp(as_get(win, K_RMOM), 0, imax(rpx(RR_NM) - 1, 0))
  bx = x + 24
  bw = w - 48
  btnv(539, bx, y + 24, 40, 85)
  tx_open()
  mo_head(m)
  tx_at(F_H2, bx + 54, y + 16, fit(bw - 290, th_ink()))
  tx_open()
  tx_k(AT_RC_MOMNO)
  tx_n(m + 1)
  tx_k(AT_TM_OF)
  tx_n(rpx(RR_NM))
  tx_c(',')
  tx_c(32)
  tx_when(mmt(m, MM_AT))
  tx_k(AT_RC_TFOR)
  tx_dur(mmt(m, MM_LEN))
  tx_at(F_SMALL, bx + 54, y + 52, fit(bw - 290, th_muted()))
  btn(571, bx + bw - 212, y + 24, 100, AT_RC_BEFORE)
  btn(572, bx + bw - 104, y + 24, 104, AT_RC_NEXT)
  rw = imin(bw * 30 / 100, 320)
  gap = 14
  if w < 780
    rw = 0
    gap = 0
  end
  lw = bw - rw - gap
  yy = y + 86
  ph = imin((h - 104) * 30 / 100, 200)
  mo_pics(m, bx, yy, lw, ph)
  yy += ph + 12
  hw = (lw - 12) / 2
  sh = 184
  tm_card(bx, yy, hw, sh)
  dk(F_BTN, bx + 18, yy + 12, AT_RC_WHOBUSY, th_ink())
  for r 0 4
    k = mmt(m, MM_TOP + r * 2)
    v = mmt(m, MM_TOP + r * 2 + 1)
    if k != 0
      ry = yy + 44 + r * 34
      rp_icon(k - 1, bx + 18, ry, 20)
      tx_open()
      tx_whom(k - 1)
      tx_at(F_SMALL, bx + 48, ry + 1, fit(110, th_ink()))
      tm_bar(bx + 164, ry + 7, hw - 164 - 158, v >> 16, mmt(m, MM_TOP + 1) >> 16, PU_GREEN)
      tx_open()
      tx_pc(v >> 16)
      tx_end(F_SMALL, bx + hw - 106, ry + 1, th_ink())
      tx_open()
      tx_k(AT_RC_USUALLY)
      tx_pc(v & 65535)
      tx_end(F_TINY, bx + hw - 14, ry + 2, th_muted())
    end
  end
  mo_steps(m, bx + hw + 12, yy, hw, sh)
  yy += sh + 12
  mo_plain(win, m, bx, yy, lw << 16 | (y + h - 18 - yy))
  if rw == 0
    ret
  end
  rx0 = bx + lw + 14
  tm_card(rx0, y + 86, rw, h - 104)
  dk(F_ROWT, rx0 + 18, y + 100, AT_RC_WHYSLOW, th_ink())
  tx_open()
  mo_effect(m)
  ty = y + 134
  ty += tx_wrap(F_SMALL, rx0 + 18, ty, fit(rw - 36, th_ink()), 19 << 32 | 3) * 19 + 10
  ty = rc_whys(m, rx0 + 18, ty, rw - 36) + 8
  dk(F_BTN, rx0 + 18, ty, AT_RC_AROUND, th_ink())
  ty += 22
  tx_open()
  tx_mem(imax(rpx(RR_MEM) - mmt(m, MM_MEM), 0))
  tx_k(AT_RC_FREE)
  tm_line(rx0 + 18, ty, rw - 36, AT_TM_M0 + 1)
  tx_open()
  tx_rate(mmt(m, MM_FILES))
  tm_line(rx0 + 18, ty + 34, rw - 36, AT_TM_M0 + 2)
  tx_open()
  tx_rate(mmt(m, MM_NET))
  tm_line(rx0 + 18, ty + 68, rw - 36, AT_TM_M0 + 3)
  ty += 116
  if ty + 60 < y + h
    k = mo_times(m)
    tx_open()
    if k > 1
      tx_n(k)
      tx_k(AT_RC_TIMES)
    else
      tx_k(AT_RC_ONCE)
    end
    tx_wrap(F_SMALL, rx0 + 18, ty, fit(rw - 36, th_muted()), 19 << 32 | 2)
  end
endfn
; how many moments of this recording have the same kind and the same app
fn mo_times m:i64 -> i64
  n = rpx(RR_NM)
  k = 0
  for i 0 n
    if mmt(i, MM_KIND) == mmt(m, MM_KIND)
      if mmt(i, MM_WHO) == mmt(m, MM_WHO)
        k += 1
      end
    end
  end
  ret k
endfn
; the slowest picture of each second (or of a few), those over 16.7 ms in another colour
fn mo_pics m:i64 x:i64 y:i64 w:i64 h:i64
  tm_card(x, y, w, h)
  tx_open()
  st = mmt(m, MM_PSTEP)
  if st == 1
    tx_k(AT_RC_EACH1)
  else
    tx_k(AT_RC_EACHN)
    tx_n(st)
    tx_k(AT_RC_EACHN2)
  end
  tx_at(F_BTN, x + 18, y + 12, fit(w - 200, th_ink()))
  a = dkw(F_SMALL, AT_RC_ONTIME)
  dk(F_SMALL, x + w - 18 - a, y + 13, AT_RC_ONTIME, th_ink())
  rrect(x + w - 34 - a, y + 18, 10, 10, pk(3, pu_bar(PU_SLATE), 256))
  b = dkw(F_SMALL, AT_RC_LATEW)
  dk(F_SMALL, x + w - 54 - a - b, y + 13, AT_RC_LATEW, th_ink())
  rrect(x + w - 70 - a - b, y + 18, 10, 10, pk(3, pu_bar(PU_ROSE), 256))
  n = mmt(m, MM_NPIC)
  top = 20000
  for i 0 n
    top = imax(top, mmt(m, MM_PIC + i))
  end
  gh = h - 62
  gw = w - 90
  by = y + h - 14
  bw = clamp(gw / imax(n, 1), 4, 40)
  for i 0 n
    v = mmt(m, MM_PIC + i)
    hu = PU_SLATE
    if v > 16700
      hu = PU_ROSE
    end
    bh = imax(v * gh / top, 2)
    rrect(x + 18 + i * bw, by - bh, bw - 2, bh, pk(2, pu_bar(hu), 256))
  end
  ly0 = by - 16700 * gh / top
  k = gw / 10
  for i 0 k
    rrect(x + 18 + i * 10, ly0, 5, 1, pk(0, th_muted(), 256))
  end
  dkr(F_TINY, x + w - 16, ly0 - 8, AT_RC_167, th_muted())
endfn
; what was written down, in seconds from the beginning of the moment
fn mo_steps m:i64 x:i64 y:i64 w:i64 h:i64
  tm_card(x, y, w, h)
  dk(F_BTN, x + 18, y + 12, AT_RC_STEPS, th_ink())
  n = mmt(m, MM_NSTEP)
  if n == 0
    tx_open()
    tx_k(AT_RC_NOSTEPS)
    tx_wrap(F_SMALL, x + 18, y + 44, fit(w - 36, th_muted()), 19 << 32 | 3)
    ret
  end
  for i 0 n
    yy = y + 42 + i * 23
    if yy + 22 < y + h
      o = MM_STEP + i * 6
      d = mmt(m, o) - mmt(m, MM_AT)
      tx_open()
      if d >= 0
        tx_c('+')
      end
      tx_n(d)
      tx_k(AT_TM_S)
      tx_end(F_SMALL, x + 62, yy, th_muted())
      hu = PU_SLATE
      if any2(mmt(m, o + 1), PE_LATE, PE_AGAIN) != 0
        hu = PU_ROSE
      end
      rrect(x + 74, yy + 6, 8, 8, pk(4, pu_bar(hu), 256))
      tx_open()
      pv_say(mmt(m, o + 1), mmt(m, o + 2) & 15, mmt(m, o + 3) & 255, mmt(m, o + 4))
      tx_at(F_SMALL, x + 92, yy, fit(w - 106, th_ink()))
    end
  end
endfn
; the same as plain text, which an agent reads
fn mo_plain win:i64 m:i64 x:i64 y:i64 wh:i64
  w = wh >> 16
  h = wh & 65535
  if h < 90
    ret
  end
  tm_card(x, y, w, h)
  dk(F_BTN, x + 18, y + 14, AT_RC_ASREAD, th_ink())
  k = AT_TM_COPY
  if as_get(win, K_RERR) == 5
    k = AT_TM_COPY + 1
  end
  btn(573, x + w - 106, y + 8, 88, k)
  l = static RTN
  l.u64[0] = 0
  rt_moment(m)
  t = static RTX
  n = l.u64[0]
  a = 0
  yy = y + 50
  for i 0 n
    if t[i] == 10
      if yy + 20 <= y + h - 6
        c = i - a
        s = slice t a c
        dtf(F_MONO, x + 18, yy, s, fit(w - 36, th_ink()))
      end
      yy += 20
      a = i + 1
    end
  end
endfn

; ---------------------------------------------------------------- two reports side by side
fn ry i:i64 -> i64
  b = static RY
  ret b.u64[i]
endfn
fn rq_open win:i64 i:i64
  l = static RLF
  if i >= rl_n()
    ret
  end
  b = static RY
  if rp_load(l.u64[i], b) != 0
    ; the last word is not used by any moment: which one of the list it is
    b.u64[RR_WORDS - 1] = i + 1
  end
endfn
fn rq_page win:i64 x:i64 y:i64 w:i64 h:i64
  bx = x + 24
  bw = w - 48
  btnv(539, bx, y + 24, 40, 85)
  dk(F_H2, bx + 54, y + 16, AT_RC_COMPH, th_ink())
  dk(F_SMALL, bx + 54, y + 52, AT_RC_COMPSAY, th_muted())
  rw = imin(bw * 34 / 100, 300)
  lw = bw - rw - 14
  tm_card(bx, y + 86, lw, h - 104)
  tm_card(bx + lw + 14, y + 86, rw, h - 104)
  dk(F_BTN, bx + lw + 32, y + 100, AT_RC_WITH, th_ink())
  rl_draw(win, bx + lw + 32, y + 130, rw - 36, h - 160)
  c1 = bx + lw - 250
  c2 = bx + lw - 140
  c3 = bx + lw - 18
  ty = y + 102
  dkr(F_SMALL, c1 + 20, ty, AT_RC_THIS, th_muted())
  dkr(F_SMALL, c2 + 20, ty, AT_RC_OTHER, th_muted())
  dkr(F_SMALL, c3, ty, AT_RC_DIFF, th_muted())
  if ry(0) != 1
    dk(F_SMALL, bx + 18, ty + 40, AT_RC_PICKONE, th_muted())
    ret
  end
  for i 0 6
    a = rq_val(i, rpx(RR_AVG), rpx(RR_TOP), rpx(RR_MTOP), rpx(RR_SLOW))
    b = rq_val(i, ry(RR_AVG), ry(RR_TOP), ry(RR_MTOP), ry(RR_SLOW))
    if i == 2
      a = rpx(RR_LATE) * 1000 / imax(rpx(RR_PICS), 1)
      b = ry(RR_LATE) * 1000 / imax(ry(RR_PICS), 1)
    end
    if i == 5
      a = rpx(RR_NM)
      b = ry(RR_NM)
    end
    yy = ty + 30 + i * 38
    dk(F_BODY, bx + 18, yy, AT_RC_Q0 + i, th_ink())
    rq_cell(i, a, c1 + 20, yy, th_ink())
    rq_cell(i, b, c2 + 20, yy, th_ink())
    rq_diff(a, b, c3, yy)
    rrect(bx + 18, yy + 28, lw - 36, 1, pk(0, th_line(), 256))
  end
  ; the processes of this one, and the same in the other
  n = rpx(RR_NP)
  for r 0 n
    yy = ty + 30 + (r + 6) * 38
    if yy + 34 < y + h - 18
      o = RR_PRC + r * 8
      rp_icon(rpx(o), bx + 18, yy, 20)
      tx_open()
      tx_whom(rpx(o))
      tx_at(F_BODY, bx + 48, yy, fit(c1 - bx - 110, th_ink()))
      a = rpx(o + 1)
      b = 0 - 1
      k = ry(RR_NP)
      for j 0 k
        if ry(RR_PRC + j * 8) == rpx(o)
          b = ry(RR_PRC + j * 8 + 1)
        end
      end
      rq_cell(0, a, c1 + 20, yy, th_ink())
      rq_cell(0, b, c2 + 20, yy, th_ink())
      if b >= 0
        rq_diff(a, b, c3, yy)
      end
    end
  end
endfn
fn rq_val i:i64 a:i64 b:i64 c:i64 d:i64 -> i64
  if i == 0
    ret a
  end
  if i == 1
    ret b
  end
  if i == 3
    ret c
  end
  ret d
endfn
fn rq_cell i:i64 v:i64 rx0:i64 y:i64 col:i64
  tx_open()
  if i <= 2
    tx_pc(v)
  end
  if i == 3
    tx_mem(v)
  end
  if i == 4
    tx_ms(v)
  end
  if i == 5
    tx_n(v)
  end
  tx_end(F_BODY, rx0, y, col)
endfn
; how much more or less a is than b, in percent of b: less is the good colour
fn rq_diff a:i64 b:i64 rx0:i64 y:i64
  tx_open()
  hu = PU_SLATE
  if b > 0
    d = (a - b) * 100 / b
    if d > 0
      tx_c('+')
      hu = PU_ROSE
    end
    if d < 0
      hu = PU_GREEN
    end
    tx_n(d)
    tx_c('%')
  else
    if a == b
      tx_k(AT_RC_SAME)
    else
      tx_dash()
    end
  end
  tx_end(F_BODY, rx0, y, pu_ink(hu))
endfn

; ---------------------------------------------------------------- clicks and keys
fn rp_copy win:i64
  rp_text()
  t = static RTX
  l = static RTN
  n = imin(l.u64[0], 16384)
  s = slice t 0 n
  clip_set(s)
  as_set(win, K_RERR, 5)
endfn

fn tr_click win:i64 hit:i64
  if hit >= 580
    if hit < 588
      as_set(win, K_RG, as_get(win, K_RG) ^ 1 << (hit - 580))
      if as_get(win, K_RG) == 0
        as_set(win, K_RG, 1)
      end
    end
  end
  if hit >= 530
    if hit <= 531
      as_set(win, K_RSC, hit - 530)
      if hit == 530
        n = static RCKN
        n.u64[0] = 0
      end
    end
  end
  if hit >= 540
    if hit < 571
      as_set(win, K_RSC, 1)
      rk_flip(pr_who(hit - 540))
    end
  end
  if hit == 532
    tr_start(win)
  end
  if hit == 533
    r = prf_do(2, 0)
    rc_fresh()
  end
  if hit == 534
    r = prf_do(3, 0)
  end
  if hit == 535
    as_set(win, K_RV, 0)
    as_set(win, K_RERR, 0)
    rl_make()
  end
  if hit == 536
    as_set(win, K_RV, 3)
    b = static RY
    b.u64[0] = 0
    rl_make()
  end
  if hit == 537
    rp_copy(win)
    r = launch(A_VEGA)
  end
  if hit == 538
    rp_copy(win)
  end
  if hit == 539
    as_set(win, K_RV, 1)
    as_set(win, K_RERR, 0)
  end
  if hit >= 571
    if hit <= 572
      n = imax(rpx(RR_NM), 1)
      as_set(win, K_RMOM, (as_get(win, K_RMOM) + n + (hit - 571) * 2 - 1) % n)
      as_set(win, K_RERR, 0)
    end
  end
  if hit == 573
    l = static RTN
    l.u64[0] = 0
    rt_moment(as_get(win, K_RMOM))
    t = static RTX
    n = l.u64[0]
    s = slice t 0 n
    clip_set(s)
    as_set(win, K_RERR, 5)
  end
  if hit >= 600
    if hit < 612
      if as_get(win, K_RV) == 3
        rq_open(win, hit - 600)
      else
        rp_open(win, hit - 600)
      end
    end
    if hit >= 620
      if hit < 630
        as_set(win, K_RMOM, hit - 620)
        as_set(win, K_RV, 2)
        as_set(win, K_RERR, 0)
      end
    end
  end
endfn
fn tr_key win:i64 c:i64 mods:i64
  v = as_get(win, K_RV)
  if c == 27
    if v >= 2
      as_set(win, K_RV, 1)
    else
      as_set(win, K_RV, 0)
    end
    ret
  end
  if v == 2
    if c == 200
      tr_click(win, 571)
    end
    if c == 201
      tr_click(win, 572)
    end
    ret
  end
  if v == 1
    d = 0
    if c == 212
      d = 0 - 1
    end
    if c == 213
      d = 1
    end
    if c == 202
      d = 0 - 1
    end
    if c == 203
      d = 1
    end
    as_set(win, K_RSCR, imax(as_get(win, K_RSCR) + d, 0))
    ret
  end
  if v == 0
    if c == 109
      if rc_state() == 1
        r = prf_do(3, 0)
      end
    end
  end
endfn
