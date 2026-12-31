; apps/traces.p: what NeOS notices of its user's work, a guess at the next step scored against two simple guesses, and what the
; work shows about its user. Roadmap E.3. Off until its user says "notice my work" to VEGA; "stop noticing my work" stops it,
; "forget my work" starts again from nothing, "my work" shows what it has.
; What is noticed: an app opened, a file opened in an app, a file saved, in order, with the day and time each task started.
; Names and times. No keys, no words, nothing of what is in a file or a window, and nothing leaves the machine.
; A task is the steps from signing in, or from the first step after 30 minutes without one, to the next such break.
; Everything is in /home/neo/Engram/work.txt, read before every step and written after it: the file is what is known.
;   guesses 12 right 7 habit 5 mostused 3
;   task 2026-12-23 0930
;   open 7 Calculator
;   file 3 Editor | notes.txt
;   save 3 Editor | notes.txt
; The loop, at every step (tr_step): the three guesses made after the last step are checked against this one and the score is
; kept; the step is written; three new guesses are made from the file as it now is.
;   mine      the step that most often followed the last two steps; when those two were never seen together, the next line
;   habit     the step that most often followed the last step (what apps/habits.p does for apps); else the next line
;   mostused  the commonest step
; A guess is checked only by a step it had not seen, so the score is on data the guess was not made from (rule 8). A guess is
; shown by "my work" and does nothing else: nothing in NeOS reads one to open, prepare or allow anything (rule 6).
; A full file drops its oldest task to make room: old work fades. (The memory file never does that; this one is a log.)
const TR_FULL 7600
const TR_NL 640
const TR_GAP 30
const TR_FEW 200
; lines of the file in EGT: [i] where it starts, [640+i] its length, [1280+i] 0 a task line 1 a step 2 anything else,
; [1920+i] a step's number: 1 + the first line with the same bytes (0 for a task line)
static TRI 20480
; the task lines and steps in order: [k] the line, [640+k] its number
static TRD 10240
; kept while NeOS runs: 0 a step was seen since signing in  1 the minute of the day of the last step + 1 (0 no clock)
; 2 guesses are waiting  3,4,5 their lengths  6 an app is being opened for a file  7 bytes in EGT  8 lines  9 steps and task lines
; 10 how often the last pick was seen  11 out of how many  12,13,14 lengths of what the work shows  15,16,17 how sure
; 18,19,20,21 the score: guesses, mine right, habit right, mostused right  22 status of the file
static TRR 256
static TRL 128
static TRG 384
static TRP 600
static TRW 256

fn tr_file make:i64 -> i64
  d = eg_dir(make)
  if d == 0
    ret 0
  end
  b = static ATB
  n = atext(AT_TR_FILE)
  s = slice b 0 n
  f = vfs_find(d, s)
  if f == 0
    if make != 0
      f = vfs_make(d, s, VKIND_FILE)
    end
  end
  ret f
endfn

; the n bytes of EGT taken apart into lines and steps
fn tr_lines n:i64
  t = static EGT
  x = static TRI
  d = static TRD
  r = static TRR
  r.u64[7] = n
  for i 18 22
    r.u64[i] = 0
  end
  nl = 0
  ns = 0
  st = 1
  p = 0
  while p < n
    e = p
    while e < n
      if t[e] == 10
        break
      end
      e += 1
    end
    m = e - p
    c = 0
    if m > 0
      c = t[p]
    end
    kind = 2
    if m > 5
      if t[p + 4] == 32
        if c == 111
          kind = 1
        end
        if c == 102
          kind = 1
        end
        if c == 115
          kind = 1
        end
      end
    end
    if m >= 4
      if c == 116
        if t[p + 1] == 97
          if t[p + 2] == 115
            if t[p + 3] == 107
              kind = 0
            end
          end
        end
      end
    end
    keep = 1
    if m == 0
      keep = 0
    end
    if c == 33
      st = 2
      keep = 0
    end
    if c == 35
      if p == 0
        keep = 0
      end
    end
    if c == 103
      ; the score: four numbers
      keep = 0
      k = 0
      v = 0
      in = 0
      e1 = e + 1
      for q p e1
        ch = 0
        if q < e
          ch = t[q]
        end
        dg = 0
        if ch >= 48
          if ch <= 57
            dg = 1
          end
        end
        if dg != 0
          if v < 100000
            v = v * 10 + ch - 48
          end
          in = 1
        else
          if in != 0
            if k < 4
              r.u64[18 + k] = v
            end
            k += 1
            v = 0
            in = 0
          end
        end
      end
    end
    if keep != 0
      if nl < TR_NL
        x.u64[nl] = p
        x.u64[640 + nl] = m
        x.u64[1280 + nl] = kind
        x.u64[1920 + nl] = 0
        if kind < 2
          d.u64[ns] = nl
          ns += 1
        end
        nl += 1
      end
    end
    p = e + 1
  end
  r.u64[8] = nl
  r.u64[9] = ns
  r.u64[22] = st
endfn

; the file into EGT and taken apart. 0 there is no file (nothing is noticed), 1 noticing, 2 the file says !off
fn tr_read -> i64
  r = static TRR
  f = tr_file(0)
  if f == 0
    tr_lines(0)
    r.u64[22] = 0
    ret 0
  end
  t = static EGT
  n = afs_read(f, 0, t, 8000)
  tr_lines(n)
  ret r.u64[22]
endfn

; 1 when lines i and j have the same bytes
fn tr_eq i:i64 j:i64 -> i64
  x = static TRI
  t = static EGT
  m = x.u64[640 + i]
  if x.u64[640 + j] != m
    ret 0
  end
  a = x.u64[i]
  b = x.u64[j]
  for k 0 m
    if t[a + k] != t[b + k]
      ret 0
    end
  end
  ret 1
endfn

; every step gets its number: the same step has the same number wherever it stands
fn tr_ids
  x = static TRI
  d = static TRD
  r = static TRR
  ns = r.u64[9]
  for k 0 ns
    i = d.u64[k]
    id = 0
    if x.u64[1280 + i] == 1
      id = i + 1
      for j 0 k
        o = d.u64[j]
        if x.u64[1280 + o] == 1
          if tr_eq(o, i) != 0
            id = x.u64[1920 + o]
            break
          end
        end
      end
    end
    x.u64[1920 + i] = id
    d.u64[640 + k] = id
  end
endfn

; 1 when the step at place k may be picked: it followed c1 (order 1) and c2 before that (order 2), and its line starts with ch
fn tr_cand k:i64 order:i64 c1:i64 c2:i64 ch:i64 -> i64
  d = static TRD
  if d.u64[640 + k] == 0
    ret 0
  end
  if order >= 1
    if d.u64[640 + k - 1] != c1
      ret 0
    end
  end
  if order >= 2
    if d.u64[640 + k - 2] != c2
      ret 0
    end
  end
  if ch != 0
    x = static TRI
    t = static EGT
    if t[x.u64[d.u64[k]]] != ch
      ret 0
    end
  end
  ret 1
endfn

; the commonest of the steps that may be picked, the latest when two are as common: its line + 1, or 0 when there is none.
; TRR 10 is how often it was seen and TRR 11 out of how many
fn tr_pick order:i64 c1:i64 c2:i64 ch:i64 -> i64
  d = static TRD
  r = static TRR
  ns = r.u64[9]
  best = 0
  at = 0
  all = 0
  for k order ns
    if tr_cand(k, order, c1, c2, ch) != 0
      all += 1
      c = 0
      for j order ns
        if d.u64[640 + j] == d.u64[640 + k]
          if tr_cand(j, order, c1, c2, ch) != 0
            c += 1
          end
        end
      end
      if c >= best
        best = c
        at = d.u64[k] + 1
      end
    end
  end
  r.u64[10] = best
  r.u64[11] = all
  ret at
endfn

; the guess of the given order for what follows the last step, falling back to the simpler ones: a line + 1, or 0
fn tr_guess order:i64 -> i64
  d = static TRD
  r = static TRR
  ns = r.u64[9]
  if ns == 0
    ret 0
  end
  c1 = d.u64[640 + ns - 1]
  g = 0
  if order >= 2
    if ns >= 2
      g = tr_pick(2, c1, d.u64[640 + ns - 2], 0)
    end
  end
  if g == 0
    if order >= 1
      g = tr_pick(1, c1, 0, 0)
    end
  end
  if g == 0
    g = tr_pick(0, 0, 0, 0)
  end
  ret g
endfn

; the three guesses from the file as it is, into TRG
fn tr_guesses
  x = static TRI
  t = static EGT
  r = static TRR
  g = static TRG
  for k 0 3
    r.u64[3 + k] = 0
    at = tr_guess(2 - k)
    if at != 0
      a = x.u64[at - 1]
      m = x.u64[640 + at - 1]
      if m <= 120
        for i 0 m
          g[k * 128 + i] = t[a + i]
        end
        r.u64[3 + k] = m
      end
    end
  end
  r.u64[2] = 1
endfn

; the file written from EGT's lines; off = 1 keeps the line that says nothing is noticed. The oldest task goes when it is full
fn tr_save off:i64
  f = tr_file(1)
  if f == 0
    ret
  end
  x = static TRI
  t = static EGT
  r = static TRR
  o = static EGO
  nl = r.u64[8]
  body = 0
  for i 0 nl
    body += x.u64[640 + i] + 1
  end
  skip = 0
  while body > TR_FULL - 400
    if skip >= nl
      break
    end
    body -= x.u64[640 + skip] + 1
    skip += 1
    while skip < nl
      if x.u64[1280 + skip] == 0
        break
      end
      body -= x.u64[640 + skip] + 1
      skip += 1
    end
  end
  p = hb_k(o, 0, AT_TR_HEAD)
  if off != 0
    p = hb_k(o, p, AT_TR_OFFLINE)
  end
  p = hb_k(o, p, AT_TR_L_G)
  p = uw_utoa(o, p, r.u64[18])
  p = hb_k(o, p, AT_TR_L_R)
  p = uw_utoa(o, p, r.u64[19])
  p = hb_k(o, p, AT_TR_L_H)
  p = uw_utoa(o, p, r.u64[20])
  p = hb_k(o, p, AT_TR_L_M)
  p = uw_utoa(o, p, r.u64[21])
  o[p] = 10
  p += 1
  for i skip nl
    a = x.u64[i]
    m = x.u64[640 + i]
    for k 0 m
      o[p + k] = t[a + k]
    end
    p += m
    o[p] = 10
    p += 1
  end
  afs_put(f, o, p)
endfn

; the minute of the day + 1, or 0 when there is no clock
fn tr_now -> i64
  v = gget(G_HM)
  if v == 0
    ret 0
  end
  v -= 1
  if v / 100 > 23
    ret 0
  end
  ret v / 100 * 60 + v % 100 + 1
endfn

; an app that is opened to show a file is one step, the file's, not two
fn tr_hush on:i64
  r = static TRR
  r.u64[6] = on
endfn

; a step: kind 0 app opened, 1 file ino opened in app, 2 file ino saved from app. Nothing happens unless noticing is on
fn tr_step kind:i64 app:i64 ino:i64
  r = static TRR
  if kind == 0
    if r.u64[6] != 0
      ret
    end
  end
  if app < 1
    ret
  end
  if tr_read() != 1
    ; a guess made before noticing stopped is not checked against a step taken after it starts again
    r.u64[0] = 0
    r.u64[2] = 0
    ret
  end
  t = static EGT
  x = static TRI
  d = static TRD
  l = static TRL
  g = static TRG
  ; the step as its line
  m = hb_k(l, 0, AT_TR_L_OPEN + kind)
  m = hb_app(l, m, app)
  if kind != 0
    l[m] = 32
    l[m + 1] = 124
    l[m + 2] = 32
    m += 3
    nb = static TRW
    k = vfs_name(ino, nb)
    for i 0 k
      c = nb[i]
      if c < 32
        c = 63
      end
      l[m + i] = c
    end
    m += k
  end
  n = r.u64[7]
  ns = r.u64[9]
  now = tr_now()
  fresh = 0
  if r.u64[0] == 0
    fresh = 1
  end
  if ns == 0
    fresh = 1
  end
  if now != 0
    if r.u64[1] != 0
      if (now + 1440 - r.u64[1]) % 1440 >= TR_GAP
        fresh = 1
      end
    end
  end
  r.u64[1] = now
  if n > 0
    if t[n - 1] != 10
      t[n] = 10
      n += 1
    end
  end
  if fresh == 0
    ; the same step again (a second save) is not a new step
    last = d.u64[ns - 1]
    if x.u64[1280 + last] == 1
      if x.u64[640 + last] == m
        same = 1
        a = x.u64[last]
        for i 0 m
          if t[a + i] != l[i]
            same = 0
          end
        end
        if same != 0
          ret
        end
      end
    end
    if r.u64[2] != 0
      r.u64[18] = r.u64[18] + 1
      for k 0 3
        if r.u64[3 + k] == m
          same = 1
          for i 0 m
            if g[k * 128 + i] != l[i]
              same = 0
            end
          end
          if same != 0
            r.u64[19 + k] = r.u64[19 + k] + 1
          end
        end
      end
      if r.u64[18] >= 99999
        for k 18 22
          r.u64[k] = r.u64[k] / 2
        end
      end
    end
  else
    ; a new task: its line, with the day and the time when there is a clock
    n = hb_k(t, n, AT_TR_L_TASK)
    t[n] = 32
    cal_stamp(t, n + 1, cal_today())
    n += 11
    if now != 0
      v = (now - 1) / 60 * 100 + (now - 1) % 60
      t[n] = 32
      t[n + 1] = 48 + v / 1000
      t[n + 2] = 48 + v / 100 % 10
      t[n + 3] = 48 + v / 10 % 10
      t[n + 4] = 48 + v % 10
      n += 5
    end
    t[n] = 10
    n += 1
  end
  for i 0 m
    t[n + i] = l[i]
  end
  n += m
  t[n] = 10
  n += 1
  ; the score read from the file is kept over the second reading
  s0 = r.u64[18]
  s1 = r.u64[19]
  s2 = r.u64[20]
  s3 = r.u64[21]
  tr_lines(n)
  r.u64[18] = s0
  r.u64[19] = s1
  r.u64[20] = s2
  r.u64[21] = s3
  tr_ids()
  tr_guesses()
  r.u64[0] = 1
  tr_save(0)
endfn

; the Editor saved file ino. As a program outside the kernel the Editor asks the desktop instead (prog/desk.txt, ud_tr_saved)
fn d_tr_saved ino:i64
  tr_step(2, A_EDIT, ino)
endfn

; forget the work: the steps and the score. Noticing stays as it was
fn tr_wipe
  s = tr_read()
  if s == 0
    ret
  end
  tr_lines(0)
  r = static TRR
  r.u64[0] = 0
  r.u64[2] = 0
  tr_save(s - 1)
endfn

; the step written in the m bytes of s, in words, into o at p: "open notes.txt in Editor"
fn tr_nice o:buf p:i64 s:buf m:i64 -> i64
  q = 5
  while q < m
    c = s[q]
    if c == 32
      break
    end
    q += 1
  end
  q += 1
  bar = q
  while bar < m
    if s[bar] == 124
      break
    end
    bar += 1
  end
  if s[0] == 115
    p = hb_k(o, p, AT_TR_W_SAVE)
  else
    p = hb_k(o, p, AT_TR_W_OPEN)
  end
  if bar >= m
    for i q m
      o[p] = s[i]
      p += 1
    end
    ret p
  end
  b2 = bar + 2
  for i b2 m
    o[p] = s[i]
    p += 1
  end
  p = hb_k(o, p, AT_TR_W_IN)
  b1 = bar - 1
  for i q b1
    o[p] = s[i]
    p += 1
  end
  ret p
endfn

; " (4 of 5 tasks)" or openings, from the last pick
fn tr_of o:buf p:i64 k:i64 -> i64
  r = static TRR
  o[p] = 32
  o[p + 1] = 40
  p = uw_utoa(o, p + 2, r.u64[10])
  p = hb_k(o, p, AT_TR_P_OF)
  p = uw_utoa(o, p, r.u64[11])
  ret hb_k(o, p, k)
endfn

; 1 when the last pick held in more than half of at least 5; how sure goes to TRR 15 + w: one more than it held in two more
; than it was looked at, of 1000, so that 5 of 5 is not "certain"
fn tr_sure w:i64 -> i64
  r = static TRR
  k = r.u64[10]
  n = r.u64[11]
  r.u64[12 + w] = 0
  if n < 5
    ret 0
  end
  if k * 2 <= n
    ret 0
  end
  r.u64[15 + w] = (k + 1) * 1000 / (n + 2)
  ret 1
endfn

; what the work shows, each in its own 200 bytes of TRP; how many there are. The file must have been read (tr_read, tr_ids)
fn tr_prefs -> i64
  x = static TRI
  t = static EGT
  r = static TRR
  d = static TRD
  w = static TRP
  found = 0
  for i 12 15
    r.u64[i] = 0
  end
  ; the step most tasks start with
  at = tr_pick(1, 0, 0, 0)
  if at != 0
    if tr_sure(0) != 0
      p = hb_k(w, 0, AT_TR_P_LEAD)
      p = hb_k(w, p, AT_TR_P_1)
      m = x.u64[640 + at - 1]
      a = x.u64[at - 1]
      s = slice t a m
      p = tr_nice(w, p, s, m)
      p = tr_of(w, p, AT_TR_P_N1)
      if p <= 160
        r.u64[12] = p
        found += 1
      end
    end
  end
  ; the file opened most
  at = tr_pick(0, 0, 0, 102)
  if at != 0
    if tr_sure(1) != 0
      p = hb_k(w, 200, AT_TR_P_LEAD)
      p = hb_k(w, p, AT_TR_P_2)
      a = x.u64[at - 1]
      m = x.u64[640 + at - 1]
      bar = 0
      while bar < m
        if t[a + bar] == 124
          break
        end
        bar += 1
      end
      b2 = bar + 2
      for i b2 m
        w[p] = t[a + i]
        p += 1
      end
      p = tr_of(w, p, AT_TR_P_N2)
      if p <= 360
        r.u64[13] = p - 200
        found += 1
      end
    end
  end
  ; the quarter of the day most tasks start in, of the tasks that have a time
  nl = r.u64[8]
  best = 0
  bq = 0
  all = 0
  for q 0 4
    c = 0
    for i 0 nl
      if x.u64[1280 + i] == 0
        if x.u64[640 + i] == 20
          a = x.u64[i]
          h = (t[a + 16] - 48) * 10 + t[a + 17] - 48
          if h / 6 == q
            c += 1
          end
        end
      end
    end
    all += c
    if c > best
      best = c
      bq = q
    end
  end
  r.u64[10] = best
  r.u64[11] = all
  if tr_sure(2) != 0
    p = hb_k(w, 400, AT_TR_P_LEAD)
    p = hb_k(w, p, AT_TR_P_3)
    p = hb_k(w, p, AT_HB_Q0 + bq)
    p = tr_of(w, p, AT_TR_P_N1)
    r.u64[14] = p - 400
    found += 1
  end
  ret found
endfn

; what the work shows, number k, into the memory file as a noticed line with how sure it is. The line is read back as a claim
; (ct_memory) before it is written, and a line it does not accept is not written. An older noticed line of the same sort is
; replaced and gives the new one its number. The memory's number; 0 when it was not kept
fn tr_keep k:i64 -> i64
  r = static TRR
  w = static TRP
  t = static EGT
  o = static EGO
  x = static EGS
  l = static TRW
  b = static ATB
  m = r.u64[12 + k]
  if m == 0
    ret 0
  end
  f = eg_file(1)
  if f == 0
    ret 0
  end
  lead = atext(AT_TR_P_LEAD)
  lead += atext(AT_TR_P_1 + k)
  n = eg_load()
  id = 0
  top = 0
  p = 0
  while p < n
    if eg_line(p, n) != 0
      if x.u64[1] > top
        top = x.u64[1]
      end
      ; the noticed line of the same sort keeps its number
      if x.u64[2] == 2
        if x.u64[4] >= lead
          same = 1
          a = x.u64[3]
          for i 0 lead
            if t[a + i] != w[k * 200 + i]
              same = 0
            end
          end
          if same != 0
            id = x.u64[1]
          end
        end
      end
    end
    p = x.u64[5]
  end
  if id == 0
    id = top + 1
  end
  ; "12 noticed 2026-12-23 857 | words"
  q = uw_utoa(l, 0, id)
  l[q] = 32
  q = hb_k(l, q + 1, AT_EG_NOTICED)
  l[q] = 32
  cal_stamp(l, q + 1, cal_today())
  q += 11
  l[q] = 32
  q = uw_utoa(l, q + 1, r.u64[15 + k])
  l[q] = 32
  l[q + 1] = 124
  l[q + 2] = 32
  q += 3
  for i 0 m
    l[q + i] = w[k * 200 + i]
  end
  q += m
  l[q] = 10
  q += 1
  for i 0 q
    t[i] = l[i]
  end
  if eg_line(0, q) == 0
    ret 0
  end
  if ct_memory() == 0
    ret 0
  end
  ; the file again, without the noticed line that says the same sort of thing
  n = eg_load()
  e = 0
  p = 0
  while p < n
    keep = 1
    if eg_line(p, n) != 0
      if x.u64[2] == 2
        if x.u64[4] >= lead
          keep = 0
          a = x.u64[3]
          for i 0 lead
            if t[a + i] != w[k * 200 + i]
              keep = 1
            end
          end
        end
      end
    end
    z = x.u64[5]
    if z > n
      z = n
    end
    if keep != 0
      for i p z
        o[e] = t[i]
        e += 1
      end
    end
    p = x.u64[5]
  end
  if e > 0
    if o[e - 1] != 10
      o[e] = 10
      e += 1
    end
  end
  if e + q > EG_FULL
    ret 0
  end
  for i 0 q
    o[e + i] = l[i]
  end
  if afs_put(f, o, e + q) == 0
    ret 0
  end
  ret id
endfn

; s said to VEGA in conversation f. 1 when it was about the work: done and answered. Called before the habits and the memory
fn tr_say f:i64 s:buf -> i64
  l = static EGL
  o = static EGR
  r = static TRR
  x = static TRI
  t = static EGT
  w = static TRP
  n = len(s)
  if n > 60
    ret 0
  end
  while n > 0
    c = s[n - 1]
    k = 0
    if c <= 32
      k = 1
    end
    if c == 46
      k = 1
    end
    if c == 63
      k = 1
    end
    if k == 0
      break
    end
    n -= 1
  end
  if n == 0
    ret 0
  end
  for i 0 n
    l[i] = eg_low(s[i])
  end
  k = 0
  if eg_is(n, AT_TR_C_ON) != 0
    k = 1
  end
  if eg_is(n, AT_TR_C_ON2) != 0
    k = 1
  end
  if k != 0
    if tr_read() != 1
      r.u64[0] = 0
      r.u64[2] = 0
    end
    tr_save(0)
    p = hb_k(o, 0, AT_TR_R_ON)
    eg_reply(f, p)
    ret 1
  end
  if eg_is(n, AT_TR_C_OFF) != 0
    p = hb_k(o, 0, AT_TR_R_NOFILE)
    if tr_read() != 0
      tr_save(1)
      p = hb_k(o, 0, AT_TR_R_OFF)
    end
    eg_reply(f, p)
    ret 1
  end
  if eg_is(n, AT_TR_C_WIPE) != 0
    tr_wipe()
    p = hb_k(o, 0, AT_TR_R_WIPED)
    eg_reply(f, p)
    ret 1
  end
  act = 0
  if eg_is(n, AT_TR_C_SHOW) != 0
    act = 1
  end
  if eg_is(n, AT_TR_C_SHOW2) != 0
    act = 1
  end
  if eg_is(n, AT_TR_C_LEARN) != 0
    act = 2
  end
  if eg_is(n, AT_TR_C_LEARN2) != 0
    act = 2
  end
  if eg_is(n, AT_TR_C_KEEP) != 0
    act = 3
  end
  if act == 0
    ret 0
  end
  st = tr_read()
  if st == 0
    p = hb_k(o, 0, AT_TR_R_NOFILE)
    eg_reply(f, p)
    ret 1
  end
  tr_ids()
  if act >= 2
    if tr_prefs() == 0
      p = hb_k(o, 0, AT_TR_R_NOLEARN)
      eg_reply(f, p)
      ret 1
    end
  end
  if act == 2
    p = hb_k(o, 0, AT_TR_R_LEARN)
    for j 0 3
      m = r.u64[12 + j]
      if m != 0
        o[p] = 10
        o[p + 1] = 45
        o[p + 2] = 32
        p += 3
        ; without "Noticed, not told: ", which the heading has said
        b = atext(AT_TR_P_LEAD)
        for i b m
          o[p] = w[j * 200 + i]
          p += 1
        end
        p -= 1
        p = hb_k(o, p, AT_TR_R_SURE)
        p = uw_utoa(o, p, r.u64[15 + j])
        p = hb_k(o, p, AT_TR_R_SURE2)
      end
    end
    eg_reply(f, p)
    ret 1
  end
  if act == 3
    p = hb_k(o, 0, AT_TR_R_KEEP)
    any = 0
    for j 0 3
      id = tr_keep(j)
      if id != 0
        if any != 0
          o[p] = 44
          o[p + 1] = 32
          p += 2
        end
        p = uw_utoa(o, p, id)
        any = 1
      end
    end
    if any == 0
      p = hb_k(o, 0, AT_TR_R_FULL)
    else
      o[p] = 46
      p += 1
    end
    eg_reply(f, p)
    ret 1
  end
  p = 0
  if st == 2
    p = hb_k(o, p, AT_TR_R_PAUSED)
    o[p] = 10
    p += 1
  end
  ns = r.u64[9]
  tasks = 0
  nl = r.u64[8]
  for i 0 nl
    if x.u64[1280 + i] == 0
      tasks += 1
    end
  end
  p = hb_k(o, p, AT_TR_R_KEPT1)
  p = uw_utoa(o, p, ns - tasks)
  p = hb_k(o, p, AT_TR_R_KEPT2)
  p = uw_utoa(o, p, tasks)
  p = hb_k(o, p, AT_TR_R_KEPT3)
  o[p] = 10
  p += 1
  ; the score, what the two simple guesses would have scored, and what that is worth
  p = hb_k(o, p, AT_TR_R_SC1)
  p = uw_utoa(o, p, r.u64[19])
  p = hb_k(o, p, AT_TR_R_SC2)
  p = uw_utoa(o, p, r.u64[18])
  p = hb_k(o, p, AT_TR_R_SC3)
  p = uw_utoa(o, p, r.u64[20])
  p = hb_k(o, p, AT_TR_R_SC4)
  p = uw_utoa(o, p, r.u64[21])
  o[p] = 46
  o[p + 1] = 10
  p += 2
  v = AT_TR_R_WORSE
  if r.u64[19] > r.u64[20]
    if r.u64[19] > r.u64[21]
      v = AT_TR_R_BETTER
    end
  end
  if r.u64[18] < TR_FEW
    v = AT_TR_R_FEW
  end
  p = hb_k(o, p, v)
  if st == 1
    if r.u64[0] != 0
      at = tr_guess(2)
      if at != 0
        o[p] = 10
        p = hb_k(o, p + 1, AT_TR_R_GUESS)
        m = x.u64[640 + at - 1]
        a = x.u64[at - 1]
        sl = slice t a m
        p = tr_nice(o, p, sl, m)
      end
    end
  end
  eg_reply(f, p)
  ret 1
endfn
