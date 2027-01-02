; shell/perfmon.p: the performance monitor (docs/PERFORMANCE.md). NeOS image only; compact P-Type (lowered by `p op`).
;
; A kernel thread of its own looks at the counters once a second and keeps what it found: the last ten minutes second by second, the last
; hour minute by minute, the last 64 pictures, the last 256 things that happened. The Task Manager and the System Monitor ask with
; prf_get, and prf_do runs the recorder: every reading for an hour at most, in memory alone, until someone fetches it or drops it.
;
; What it costs it measures itself (prf_get 6, word 5). Everything is counted where it happens by additions; there is no sampling and no
; interrupt of its own. Nothing here names a file, an address, a window's title or a text: kinds, numbers of apps, and amounts.
; Shares are tenths of a percent of the whole machine, all its cores together; -1 is "not measured", never 0.

const PQ_N 48            ; curves: 0 busy, 1 memory, 2 down, 3 up, 4 read, 5 written, 6 pictures, 7 their time, 8 late ones, 9 the slowest, 16 + n core n
const PQ_SEC 600
const PQ_MIN 60
const PQ_EV 256
const PQ_SLOW 50000      ; a picture that took this many microseconds is an event (one a second at most, the slowest)
const PQ_LATE 16667
const PQ_HOUR 3600
const PQ_BYTES 4194304
const PQ_TAIL 8192       ; what the longest reading may need

; PQS: 0 readings, 1 clocks at the last one, 2 ms at the last one, 3 second it stands for, 4 clocks in a microsecond, 5 events so far, 6 half of
; PQP that holds the finished table, 7 window in front, 8 clocks the monitor itself used since the recording began, 9 the thread + 1,
; 10 KiB of the image and its large buffers, 11 the second of the last whole minute, 12 agent's process, 13 its generation, 14 its agent
static PQS 256
static PQNOW 256         ; the words of prf_get 0
static PQCO 256          ; each core's own share
static PQL 4096          ; counters as they were: 0 to 10, 16 + core, 48 + thread, 128 + thread, 192 + process, 224 + process, 256 + window
static PQP 8192          ; the table of processes, twice: one is read while the other is made
; of each process: 0 generation + 1, 1 second it began, 2 highest KiB, 3 kind, 4 app, 5 window
static PQW 2048
static PQT 115200        ; the curves by the second, 4 bytes a value, one more than it is (0: none)
static PQM 11520         ; by the minute
; pictures: 0 how many so far, 1 clocks at the last mark, 2 to 4 clocks of its stages; since the last reading: 5 pictures, 6 to 8 clocks of
; the stages, 9 longest in clocks, 10 late ones, 11 tiles painted, 12 tiles there were, 13 to 15 stages and 16 window of the slowest one
static PQF 256
static PQFR 2048         ; the last 64: three stages in microseconds and the window that took longest
static PQFU 128          ; what was painted for each window up to the picture before
static PQE 16384         ; what happened, 8 words each
static PQB 128           ; the windows there were: app + 1
; the recorder: 0 state, 1 readings, 2 bytes, 3 lost, 4 slow moments, 6 second it began, 7 groups, 8 clocks at its begin, 9 number of the recording
static PQR 128
static PQREC 4194304     ; the record, taken when a recording starts (kernel/LATE)

const PG_CPU 1
const PG_MEM 2
const PG_DISK 4
const PG_NET 8
const PG_PIC 16
const PG_SVC 32
const PG_AGENT 64
const PG_KERN 128

fn pq_s k:i64 -> i64
  s = static PQS
  ret s.u64[k]
endfn
fn pq_set k:i64 v:i64
  s = static PQS
  s.u64[k] = v
endfn
; how far counter k went since the last reading
fn pq_moved k:i64 v:i64 -> i64
  l = static PQL
  was = l.u64[k]
  l.u64[k] = v
  ret imax(v - was, 0)
endfn
; clocks as microseconds
fn pq_us c:i64 -> i64
  ret c / imax(pq_s(4), 1)
endfn

; ---------------------------------------------------------------- pictures: boot/main.p says when a stage begins
; 0 the desktop begins to say what is to be drawn, 1 it has, 2 that is painted, 3 the screen has it
fn prf_lap k:i64 !hw
  t = rdtsc
  f = irq_save()
  p = static PQF
  if k > 0
    if p.u64[1] != 0
      p.u64[1 + k] = t - p.u64[1]
    end
  end
  on = p.u64[1]
  p.u64[1] = t
  if k == 3
    p.u64[1] = 0
    if on != 0
      pq_picture()
    end
  end
  irq_restore(f)
endfn
fn pq_picture
  p = static PQF
  u = static PQFU
  a = p.u64[2] + p.u64[3] + p.u64[4]
  best = 0
  bv = 0
  for w 0 WMAXW
    v = rp_work(w)
    d = v - u.u64[w]
    u.u64[w] = v
    if d > bv
      bv = d
      best = w
    end
  end
  o = (p.u64[0] & 63) * 4
  r = static PQFR
  for i 0 3
    r.u64[o + i] = pq_us(p.u64[2 + i])
    p.u64[6 + i] = p.u64[6 + i] + p.u64[2 + i]
  end
  r.u64[o + 3] = best
  p.u64[0] = p.u64[0] + 1
  p.u64[5] = p.u64[5] + 1
  if pq_us(a) > PQ_LATE
    p.u64[10] = p.u64[10] + 1
  end
  if a > p.u64[9]
    p.u64[9] = a
    for i 0 3
      p.u64[13 + i] = p.u64[2 + i]
    end
    p.u64[16] = best
  end
  p.u64[11] = p.u64[11] + rps(5)
  p.u64[12] = p.u64[12] + ((gget(G_W) + 31) >> 5) * ((gget(G_H) + 31) >> 5)
endfn

; ---------------------------------------------------------------- what happened
; kind k about `who` (kind << 32 | app), with a value and two more words
fn pq_event k:i64 who:i64 v:i64 a:i64 b:i64
  e = static PQE
  n = pq_s(5) + 1
  pq_set(5, n)
  o = (n & 255) * 8
  e.u64[o] = n
  e.u64[o + 1] = pq_s(3)
  e.u64[o + 2] = k
  e.u64[o + 3] = who >> 32
  e.u64[o + 4] = who & 0xffffffff
  e.u64[o + 5] = v
  e.u64[o + 6] = a
  e.u64[o + 7] = b
  r = static PQR
  if r.u64[0] == 1
    if k == 4
      r.u64[4] = r.u64[4] + 1
    end
    if pq_open(3, 7) != 0
      pq_w(pq_s(3) - r.u64[6])
      pq_w(k)
      pq_w(who >> 32)
      pq_w(who & 0xffffffff)
      pq_w(v)
      pq_w(a)
      pq_w(b)
    end
  end
endfn

; ---------------------------------------------------------------- the record: words of 32 bits
; begin an entry of n words: 0 when there is no room
fn pq_open tag:i64 n:i64 -> i64
  r = static PQR
  if r.u64[2] + (n + 1) * 4 > PQ_BYTES
    r.u64[3] = r.u64[3] + 1
    ret 0
  end
  pq_w(tag | n << 8)
  ret 1
endfn
; one word of it. What was not measured is 0 here: the groups in the head say what was
fn pq_w v:i64
  r = static PQR
  b = static PQREC
  at = r.u64[2]
  b.u32[at >> 2] = clamp(v, 0, 0xffffffff)
  r.u64[2] = at + 4
endfn

; ---------------------------------------------------------------- who is who
; what process p is: kind << 32 | app. A number for a service as prf_get 2 has it (docs/PERFORMANCE.md)
fn pq_who p:i64 -> i64
  if p == pq_s(12)
    if pget(p, P_GEN) == pq_s(13)
      ret TKK_AGENT << 32 | pq_s(14)
    end
  end
  for s 0 SVC_MAX
    if sv_get(s, SV_STATE) != SS_NONE
      if sv_get(s, SV_PID) == p
        if sv_get(s, SV_GEN) == pget(p, P_GEN)
          c = sv_get(s, SV_NAME) & 255
          k = 5
          if c == 'n'
            k = 1
          end
          if c == 'f'
            k = 2
          end
          if c == 's'
            k = 3
          end
          if c == 'u'
            k = 4
          end
          if c == 'd'
            k = 6
          end
          ret k
        end
      end
    end
  end
  w = pq_win(p)
  if w != 0
    ret TKK_PROG << 32 | wget(w, W_APP)
  end
  ; a program without a window belongs to the Terminal
  ret TKK_PROG << 32 | A_TERM
endfn
; the window process p fills, or 0
fn pq_win p:i64 -> i64
  for w 1 WMAXW
    if wget(w, W_USED) != 0
      if ua_get(w, UA_ST) == US_RUN
        if ua_get(w, UA_PID) == p
          ret w
        end
      end
    end
  end
  ret 0
endfn
; how often the service with process p was started again
fn pq_again p:i64 -> i64
  for s 0 SVC_MAX
    if sv_get(s, SV_STATE) == SS_RUN
      if sv_get(s, SV_PID) == p
        ret sv_get(s, SV_RESTARTS)
      end
    end
  end
  ret 0
endfn

; the processes that began and ended since the last reading (kernel/prfev.p)
fn pq_queue
  q = static PVQ
  w = static PQW
  while q.u64[1] < q.u64[0]
    o = 8 + (q.u64[1] & 63) * 6
    k = q.u64[o]
    p = q.u64[o + 1] & 31
    g = q.u64[o + 2]
    b = p * 8
    if k == 1
      w.u64[b] = g + 1
      w.u64[b + 1] = pq_s(3)
      w.u64[b + 2] = 0
      w.u64[b + 3] = -1
      who = pq_who(p)
      if pget(p, P_GEN) == g
        w.u64[b + 3] = who >> 32
        w.u64[b + 4] = who & 0xffffffff
      end
      kind = 1
      if who >> 32 == TKK_AGENT
        kind = 8
      end
      v = pq_again(p)
      if v > 0
        kind = 3
      end
      pq_event(kind, who, v, 0, 0)
    else
      who = TKK_PROG << 32 | A_TERM
      if w.u64[b] == g + 1
        if w.u64[b + 3] >= 0
          who = w.u64[b + 3] << 32 | w.u64[b + 4]
        end
      end
      kind = 2
      if who >> 32 == TKK_AGENT
        kind = 9
      end
      hi = imax(q.u64[o + 5], w.u64[b + 2] * pq_eq(w.u64[b], g + 1))
      pq_event(kind, who, q.u64[o + 3], pq_us(q.u64[o + 4]) / 1000, hi)
    end
    q.u64[1] = q.u64[1] + 1
  end
endfn
fn pq_eq a:i64 b:i64 -> i64
  if a == b
    ret 1
  end
  ret 0
endfn
; windows that opened, closed and came to the front
fn pq_windows
  b = static PQB
  for w 1 WMAXW
    a = 0
    if wget(w, W_USED) != 0
      if wm_dying(w) == 0
        a = wget(w, W_APP) + 1
      end
    end
    was = b.u64[w]
    if a != was
      b.u64[w] = a
      if was != 0
        pq_event(7, TKK_WIN << 32 | was - 1, 0, 0, 0)
      end
      if a != 0
        pq_event(6, TKK_WIN << 32 | a - 1, 0, 0, 0)
      end
    end
  end
  f = gget(G_FOCUS) & 15
  if f != pq_s(7)
    pq_set(7, f)
    if f != 0
      if b.u64[f] != 0
        pq_event(5, TKK_WIN << 32 | b.u64[f] - 1, 0, 0, 0)
      end
    end
  end
endfn

; ---------------------------------------------------------------- the curves
fn pq_put w:i64 v:i64 n:i64
  t = static PQT
  at = pq_s(3)
  v = clamp(v, -1, 0xfffffffe) + 1
  for i 0 n
    t.u32[w * PQ_SEC + (at - i + PQ_SEC) % PQ_SEC] = v
  end
endfn
; the average of n seconds of curve w up to second e, or -1
fn pq_mean w:i64 e:i64 n:i64 -> i64
  t = static PQT
  sum = 0
  k = 0
  for i 0 n
    if e - i >= 0
      v = t.u32[w * PQ_SEC + (e - i) % PQ_SEC]
      if v != 0
        sum += v - 1
        k += 1
      end
    end
  end
  if k == 0
    ret -1
  end
  ret sum / k
endfn
; the minutes that are over
fn pq_minute
  m = static PQM
  now = pq_s(3)
  while pq_s(11) + 60 <= now
    e = pq_s(11) + 60
    pq_set(11, e)
    for w 0 PQ_N
      v = -1
      if now - e < PQ_SEC - 60
        v = pq_mean(w, e - 1, 60)
      end
      m.u32[w * PQ_MIN + (e / 60 - 1) % PQ_MIN] = v + 1
    end
  end
endfn

; ---------------------------------------------------------------- one reading
fn pq_thread arg:i64 !hw
  next = tsc_ms()
  loop
    now = tsc_ms()
    if now >= next
      pq_read(now)
      next = imax(next + 1000, now + 200)
    end
    sched_sleep(clamp((next - now + 9) / 10, 1, 100))
  end
endfn

fn pq_start !hw
  e = fnaddr pq_thread
  t = thread_create(e, 0, 1)
  pq_set(9, t + 1)
endfn
; how much memory the large buffers took (boot/os.p measures it)
fn pq_late frames:i64
  pq_set(10, frames * 4)
endfn

; a share of the whole machine from clocks
fn pq_share c:i64 el:i64 -> i64
  ret clamp(c * 1000 / imax(el * imax(sys_get(SYS_CPUS), 1), 1), 0, 1000)
endfn

fn pq_read ms:i64 !hw
  c0 = rdtsc
  s = static PQS
  n = static PQNOW
  el = c0 - s.u64[1]
  dms = ms - s.u64[2]
  first = s.u64[1]
  s.u64[1] = c0
  s.u64[2] = ms
  if dms <= 0
    ret
  end
  if first == 0
    s.u64[3] = ms / 1000
    s.u64[11] = ms / 60000 * 60
    el = 1
  else
    s.u64[4] = imax(el / (dms * 1000), 1)
  end
  was = s.u64[3]
  s.u64[3] = ms / 1000
  gap = clamp(s.u64[3] - was, 1, PQ_SEC)
  ; a recording that has run its hour ends here, whatever was asked of it
  r = static PQR
  if r.u64[0] == 1
    if s.u64[3] - r.u64[6] >= PQ_HOUR
      r.u64[0] = 2
    end
    if r.u64[2] + PQ_TAIL > PQ_BYTES
      r.u64[0] = 2
    end
  end
  g = static AGP
  s.u64[12] = g.u64[0]
  s.u64[13] = g.u64[1]
  s.u64[14] = g.u64[2]
  n.u64[0] = 1
  n.u64[2] = s.u64[3]
  cores = imax(sys_get(SYS_CPUS), 1)
  used = clamp(smp_get(SM_ONLINE), 1, MAXCPU)
  n.u64[3] = cores
  n.u64[4] = used
  n.u64[5] = s.u64[4]
  ; what each core did not rest
  co = static PQCO
  busy = 0
  for c 0 MAXCPU
    v = -1
    if c < used
      idle = pq_moved(16 + c, kv_clocks(cpu_get(c, CF_IDLE)))
      v = clamp(1000 - idle * 1000 / imax(el, 1), 0, 1000)
      busy += imax(el - idle, 0)
    end
    co.u64[c] = v
    pq_put(16 + c, v, gap)
  end
  n.u64[6] = pq_share(busy, el)
  pq_rate(7, 1, sch_get(2), dms)
  pq_rate(8, 2, kv_get(PV_IRQ), dms)
  pq_rate(9, 3, kv_get(PV_CALL), dms)
  pq_rate(10, 4, kv_get(PV_FAULT), dms)
  pq_rate(17, 5, kv_get(PV_RD), dms)
  pq_rate(18, 6, kv_get(PV_WR), dms)
  v = pq_moved(7, kv_get(PV_BUSY))
  n.u64[19] = clamp(v * 1000 / imax(el, 1), 0, 1000)
  k = pq_moved(8, kv_get(PV_REQ))
  n.u64[20] = pq_us(v) / imax(k, 1)
  pq_rate(21, 9, nc_cached(12), dms)
  pq_rate(22, 10, nc_cached(11), dms)
  if first == 0
    pq_queue()
    ret
  end
  pq_frames(dms)
  pq_queue()
  pq_table(el, dms)
  pq_windows()
  n.u64[1] = s.u64[0] + 1
  s.u64[0] = s.u64[0] + 1
  tot = imax(n.u64[11], 1)
  pq_put(0, n.u64[6], gap)
  pq_put(1, n.u64[12] * 1000 / tot, gap)
  pq_put(2, n.u64[21], gap)
  pq_put(3, n.u64[22], gap)
  pq_put(4, n.u64[17], gap)
  pq_put(5, n.u64[18], gap)
  pq_put(6, n.u64[23], gap)
  pq_put(7, n.u64[24], gap)
  pq_last60()
  pq_minute()
  if r.u64[0] == 1
    pq_record()
  end
  c1 = rdtsc
  s.u64[8] = s.u64[8] + c1 - c0
endfn
; word w of now: counter v a second
fn pq_rate w:i64 k:i64 v:i64 ms:i64
  n = static PQNOW
  n.u64[w] = pq_moved(k, v) * 1000 / ms
endfn

; the pictures since the last reading
fn pq_frames dms:i64 !hw
  n = static PQNOW
  p = static PQF
  f = irq_save()
  k = p.u64[5]
  n.u64[23] = (k * 1000 + dms / 2) / dms
  k1 = imax(k, 1)
  n.u64[25] = pq_us(p.u64[6]) / k1
  n.u64[26] = pq_us(p.u64[7]) / k1
  n.u64[27] = pq_us(p.u64[8]) / k1
  n.u64[24] = n.u64[25] + n.u64[26] + n.u64[27]
  n.u64[28] = p.u64[11] * 1000 / imax(p.u64[12], 1)
  n.u64[31] = imin(gq_get(23), 1)
  if n.u64[31] != 0
    n.u64[28] = -1
  end
  late = p.u64[10]
  slow = pq_us(p.u64[9])
  a = pq_us(p.u64[13])
  b = pq_us(p.u64[14])
  w = p.u64[16] & 15
  for i 5 17
    p.u64[i] = 0
  end
  irq_restore(f)
  pq_put(8, late, 1)
  pq_put(9, slow, 1)
  if slow >= PQ_SLOW
    who = 0
    if w != 0
      if wget(w, W_USED) != 0
        who = TKK_WIN << 32 | wget(w, W_APP)
      end
    end
    pq_event(4, who, slow / 1000, a, b)
  end
endfn
; late pictures and the slowest of the last minute
fn pq_last60
  n = static PQNOW
  t = static PQT
  late = 0
  slow = 0
  at = pq_s(3)
  for i 0 60
    if at - i >= 0
      j = (at - i) % PQ_SEC
      late += imax(t.u32[8 * PQ_SEC + j], 1) - 1
      slow = imax(slow, imax(t.u32[9 * PQ_SEC + j], 1) - 1)
    end
  end
  n.u64[29] = late
  n.u64[30] = slow
endfn

; ---------------------------------------------------------------- the table of processes
; where row n of the table in the making begins; it is empty and counted
fn pq_row p:buf who:i64 pid:i64 -> i64
  k = p.u64[0]
  if k >= 31
    k = 30
  else
    p.u64[0] = k + 1
  end
  o = 1 + k * 16
  for i 0 16
    p.u64[o + i] = -1
  end
  p.u64[o] = who >> 32
  p.u64[o + 1] = pid
  p.u64[o + 2] = 0
  p.u64[o + 3] = 0
  p.u64[o + 4] = who & 0xffffffff
  p.u64[o + 10] = 0
  p.u64[o + 12] = 0
  p.u64[o + 14] = 1
  p.u64[o + 15] = 0
  ret o
endfn
; thread t as row o: its clocks, its wake-ups and what it had in all
fn pq_thr p:buf o:i64 t:i64 el:i64 dms:i64 !hw
  c = kv_clocks(t)
  p.u64[o + 5] = pq_share(pq_moved(48 + t, c), el)
  p.u64[o + 7] = pq_moved(128 + t, tget(t, T_RUNS)) * 1000 / dms
  p.u64[o + 11] = pq_us(c) / 1000
endfn
fn pq_more p:buf o:i64 k:i64 v:i64
  p.u64[o + k] = imax(p.u64[o + k], 0) + v
endfn
; a kernel thread's share goes to the row of what it works for, which is made when it is not there
fn pq_join p:buf app:i64 t:i64 el:i64 dms:i64 !hw
  o = 0
  n = p.u64[0]
  for i 0 n
    if p.u64[1 + i * 16] == TKK_SYS
      if p.u64[1 + i * 16 + 4] == app
        o = 1 + i * 16
      end
    end
  end
  if o == 0
    o = pq_row(p, app, -1)
  end
  c = kv_clocks(t)
  pq_more(p, o, 5, pq_share(pq_moved(48 + t, c), el))
  pq_more(p, o, 7, pq_moved(128 + t, tget(t, T_RUNS)) * 1000 / dms)
  pq_more(p, o, 11, pq_us(c) / 1000)
endfn

fn pq_table el:i64 dms:i64 !hw
  s = static PQS
  n = static PQNOW
  half = s.u64[6] ^ 1
  all = static PQP
  bo = half * 4096
  p = slice all bo 4096
  w = static PQW
  p.u64[0] = 0
  ot = static OSTH
  ; the desktop draws and answers on the first thread of all
  desk = pq_row(p, 0, -1)
  pq_thr(p, desk, 0, el, dms)
  p.u64[desk + 13] = n.u64[24]
  ; what the last second's pictures were painted for
  px = 0
  pw = static PQL
  for i 0 WMAXW
    v = pq_moved(256 + i, rp_work(i))
    pw.u64[288 + i] = v
    px += v
  end
  prog = 0
  for q 1 MAXPROC
    if pget(q, P_STATE) == PS_RUN
      if pget(q, P_USED) != 0
        b = q * 8
        g = pget(q, P_GEN)
        if w.u64[b] != g + 1
          w.u64[b] = g + 1
          w.u64[b + 1] = s.u64[3]
          w.u64[b + 2] = 0
        end
        who = pq_who(q)
        w.u64[b + 3] = who >> 32
        w.u64[b + 4] = who & 0xffffffff
        o = pq_row(p, who, q)
        t = pget(q, P_TID)
        pq_thr(p, o, t, el, dms)
        p.u64[o + 2] = g
        p.u64[o + 11] = pq_us(kv_mine(q)) / 1000
        kb = kv_kib(q)
        p.u64[o + 6] = kb
        prog += kb
        w.u64[b + 2] = imax(w.u64[b + 2], kb)
        p.u64[o + 8] = pq_moved(192 + q, kv_calls(q)) * 1000 / dms
        p.u64[o + 9] = pq_moved(224 + q, kv_files(q)) * 1000 / dms
        p.u64[o + 10] = w.u64[b + 1]
        wn = pq_win(q)
        p.u64[o + 3] = wn
        ; asleep in the call that waits for a key, a click or the time
        if pget(q, P_NR) == SYS_EVENT
          if tget(t, T_STATE) == S_BLOCKED
            p.u64[o + 14] = 2
          end
        end
        if wn != 0
          p.u64[o + 13] = n.u64[26] * pw.u64[288 + wn] / imax(px, 1)
          if wget(wn, W_MIN) != 0
            p.u64[o + 14] = 0
          end
          if uv_get(q, UV_EVH) > uv_get(q, UV_EVT)
            p.u64[o + 12] = imax(ticks_now() - uv_get(q, UV_ASKED), 0) * 10
          end
        end
      end
    end
  end
  ; the kernel's own threads: the network's and USB's belong to those, the language model has a row, the rest is the kernel
  ai = mdl_get(6)
  kern = pq_row(p, 5, -1)
  p.u64[kern + 5] = 0
  p.u64[kern + 7] = 0
  p.u64[kern + 11] = 0
  for t 1 MAXT
    st = tget(t, T_STATE)
    own = 5
    if st == S_FREE
      own = 0
    end
    if tget(t, T_PROC) != 0
      own = 0
    end
    for c 0 MAXCPU
      if cpu_get(c, CF_IDLE) == t
        own = 0
      end
    end
    if own != 0
      if t == ot.u64[0]
        own = 4
      end
      if t == ot.u64[1]
        own = 1
      end
      if t == ai
        own = 7
      end
      pq_join(p, own, t, el, dms)
    end
  end
  ; memory: programs by their pages; the desktop is the image and its large buffers; what is left the kernel handed out
  tot = pmm_total() * 4
  taken = tot - pmm_free_count() * 4
  desk_kb = s.u64[10]
  aikb = bud_used(BUD_AI) * 4
  n.u64[11] = tot
  n.u64[12] = taken
  n.u64[14] = imin(desk_kb, taken)
  n.u64[15] = prog + aikb
  n.u64[13] = imax(taken - n.u64[14] - prog - aikb, 0)
  n.u64[16] = -1
  p.u64[desk + 6] = n.u64[14]
  p.u64[kern + 6] = n.u64[13]
  if aikb != 0
    k = p.u64[0]
    for i 0 k
      if p.u64[1 + i * 16] == TKK_SYS
        if p.u64[1 + i * 16 + 4] == 7
          p.u64[1 + i * 16 + 6] = aikb
        end
      end
    end
  end
  ; windows the desktop draws itself have no processor time of their own that is measured, but what was painted for them is
  for i 1 WMAXW
    if p.u64[0] < 31
      if wget(i, W_USED) != 0
        if wm_dying(i) == 0
          if ua_get(i, UA_ST) != US_RUN
            a = wget(i, W_APP)
            o = pq_row(p, TKK_WIN << 32 | a, -1)
            p.u64[o + 3] = i
            p.u64[o + 6] = (app_mem(a, i) + 1023) / 1024
            p.u64[o + 13] = n.u64[26] * pw.u64[288 + i] / imax(px, 1)
            if wget(i, W_MIN) != 0
              p.u64[o + 14] = 0
            end
            if ua_get(i, UA_ST) == US_DEAD
              p.u64[o + 14] = 3
            end
          end
        end
      end
    end
  end
  s.u64[6] = half
endfn

; ---------------------------------------------------------------- recording
fn pq_when g:i64 v:i64 -> i64
  r = static PQR
  if r.u64[7] & g == 0
    ret 0
  end
  ret v
endfn
fn pq_record
  r = static PQR
  n = static PQNOW
  if pq_open(1, 14) == 0
    ret
  end
  r.u64[1] = r.u64[1] + 1
  pq_w(pq_s(3) - r.u64[6])
  pq_w(pq_when(PG_CPU, n.u64[6]))
  pq_w(pq_when(PG_MEM, n.u64[12]))
  pq_w(pq_when(PG_DISK, n.u64[17]))
  pq_w(pq_when(PG_DISK, n.u64[18]))
  pq_w(pq_when(PG_NET, n.u64[21]))
  pq_w(pq_when(PG_NET, n.u64[22]))
  pq_w(pq_when(PG_PIC, n.u64[23]))
  ; the slowest picture of this second, not the average: a report names that one
  t = static PQT
  pq_w(pq_when(PG_PIC, imax(t.u32[9 * PQ_SEC + pq_s(3) % PQ_SEC], 1) - 1))
  pq_w(pq_when(PG_PIC, imax(t.u32[8 * PQ_SEC + pq_s(3) % PQ_SEC], 1) - 1))
  for i 7 11
    pq_w(pq_when(PG_KERN, n.u64[i]))
  end
  all = static PQP
  bo = pq_s(6) * 4096
  p = slice all bo 4096
  k = p.u64[0]
  for i 0 k
    o = 1 + i * 16
    kind = p.u64[o]
    yes = 1
    if kind == TKK_SYS
      if p.u64[o + 4] != 0
        yes = pq_when(PG_SVC, 1)
      end
    end
    if kind == TKK_AGENT
      yes = pq_when(PG_AGENT, 1)
    end
    ; one that did nothing worth a tenth of a percent is left out, but for the first reading, which says who was there
    if r.u64[1] > 1
      if p.u64[o + 5] <= 0
        if p.u64[o + 9] <= 0
          if p.u64[o + 13] <= 0
            yes = 0
          end
        end
      end
    end
    if yes != 0
      if pq_open(2, 7) != 0
        pq_w(kind | (p.u64[o + 4] & 255) << 8 | (p.u64[o + 1] & 255) << 16 | (p.u64[o + 2] & 255) << 24)
        pq_w(pq_when(PG_CPU, p.u64[o + 5]))
        pq_w(pq_when(PG_MEM, p.u64[o + 6]))
        pq_w(pq_when(PG_KERN, p.u64[o + 7]))
        pq_w(pq_when(PG_KERN, p.u64[o + 8]))
        pq_w(pq_when(PG_DISK, p.u64[o + 9]))
        pq_w(pq_when(PG_PIC, p.u64[o + 13]))
      end
    end
  end
  if r.u64[1] >= PQ_HOUR
    r.u64[0] = 2
  end
endfn
; what the monitor itself took while it recorded, in tenths of a percent
fn pq_cost -> i64
  r = static PQR
  if r.u64[0] == 0
    ret 0
  end
  ret pq_share(pq_s(8), pq_s(1) - r.u64[8])
endfn

; ---------------------------------------------------------------- asked from outside (docs/PERFORMANCE.md)
fn prf_do op:i64 a:i64 -> i64
  r = static PQR
  if op == 1
    if r.u64[0] == 1
      ret -16
    end
    if pq_s(0) == 0
      ret -11
    end
    if r.u64[0] == 0
      if bud_may(BUD_PROG, PQ_BYTES / 4096) == 0
        ret -12
      end
      if late_try(LATE_PQREC, LATE_PQREC_BYTES) == 0
        ret -12
      end
    end
    for i 1 8
      r.u64[i] = 0
    end
    r.u64[6] = pq_s(3)
    r.u64[7] = a & 255
    r.u64[8] = pq_s(1)
    pq_set(8, 0)
    r.u64[9] = r.u64[9] + 1
    r.u64[0] = 1
    ret 0
  end
  if op == 2
    if r.u64[0] == 1
      r.u64[0] = 2
    end
    ret 0
  end
  if op == 3
    pq_event(10, 0, 0, 0, 0)
    ret 0
  end
  if op == 4
    if r.u64[0] == 1
      ret -16
    end
    if r.u64[0] == 2
      r.u64[0] = 0
      late_give(LATE_PQREC, LATE_PQREC_BYTES)
    end
    ret 0
  end
  ret -22
endfn

fn prf_get k:i64 a:i64 o:buf -> i64
  cap = len(o) / 8
  if pq_s(0) == 0
    ret 0
  end
  if k == 0
    n = static PQNOW
    for i 0 32
      o.u64[i] = n.u64[i]
    end
    ret 256
  end
  if k == 1
    c = static PQCO
    n = clamp(sys_get(SYS_CPUS), 1, 64)
    for i 0 n
      o.u64[i] = -1
      if i < MAXCPU
        o.u64[i] = c.u64[i]
      end
    end
    ret n * 8
  end
  if k == 2
    all = static PQP
    bo = pq_s(6) * 4096
    p = slice all bo 4096
    n = imin(p.u64[0], (cap - 1) / 16)
    e = 1 + n * 16
    for i 0 e
      o.u64[i] = p.u64[i]
    end
    o.u64[0] = n
    ret e * 8
  end
  if k == 3
    ret pq_curve(a & 255, a >> 8, o)
  end
  if k == 4
    f = static PQF
    r = static PQFR
    all = f.u64[0]
    n = imin(all, 64)
    for i 0 n
      b = ((all - n + i) & 63) * 4
      for j 0 4
        o.u64[1 + i * 4 + j] = r.u64[b + j]
      end
    end
    o.u64[0] = n
    ret 8 + n * 32
  end
  if k == 5
    ret pq_events(a, o, imin((cap - 2) / 8, 31))
  end
  if k == 6
    r = static PQR
    for i 0 8
      o.u64[i] = r.u64[i]
    end
    if r.u64[0] != 0
      o.u64[2] = r.u64[2] + 64
    end
    o.u64[5] = pq_cost()
    ret 64
  end
  if k == 7
    ret pq_piece(a, o)
  end
  ret 0
endfn
fn pq_curve w:i64 r:i64 o:buf -> i64
  if w >= PQ_N
    ret 0
  end
  if r u> 2
    ret 0
  end
  now = pq_s(3)
  m = static PQM
  for i 0 60
    v = -1
    if r == 0
      v = pq_mean(w, now - 59 + i, 1)
    end
    if r == 1
      v = pq_mean(w, now - (59 - i) * 10, 10)
    end
    if r == 2
      e = pq_s(11) / 60 - 60 + i
      if e >= 0
        v = m.u32[w * PQ_MIN + e % PQ_MIN] - 1
      end
    end
    o.u64[i] = v
  end
  ret 480
endfn
fn pq_events a:i64 o:buf most:i64 -> i64
  e = static PQE
  n = pq_s(5)
  from = imax(a + 1, imax(n - PQ_EV + 1, 1))
  o.u64[1] = 0
  if from > a + 1
    if a > 0
      o.u64[1] = from - a - 1
    end
  end
  k = clamp(n - from + 1, 0, most)
  for i 0 k
    b = ((from + i) & 255) * 8
    for j 0 8
      o.u64[2 + i * 8 + j] = e.u64[b + j]
    end
  end
  o.u64[0] = k
  ret 16 + k * 64
endfn
; the record from byte a on: its head of 64 bytes, then what was written
fn pq_piece a:i64 o:buf -> i64
  r = static PQR
  if r.u64[0] == 0
    ret 0
  end
  if (a & 3) != 0
    ret 0
  end
  b = static PQREC
  at = a / 4
  n = clamp(r.u64[2] / 4 + 16 - at, 0, len(o) / 4)
  for i 0 n
    j = at + i
    v = 0
    if j >= 16
      v = b.u32[j - 16]
    else
      if j == 0
        v = 0x50524631
      end
      if j == 1
        v = 1
      end
      if j == 2
        v = r.u64[7]
      end
      if j == 3
        v = r.u64[1]
      end
      if j == 4
        v = r.u64[6]
      end
      if j == 5
        v = imax(sys_get(SYS_CPUS), 1)
      end
      if j == 6
        v = pmm_total() * 4
      end
      if j == 7
        v = pq_cost()
      end
      if j == 8
        v = r.u64[3]
      end
    end
    o.u32[i] = v
  end
  ret n * 4
endfn
