; apps/tmpages.p: the pages of the Task Manager that show what is measured: Processes, Performance, Services, History and the Overview
; with cards that can be moved. apps/taskmgr.p has the frame around them, the agents and the circuits; apps/tmrec.p the recorder.
; The numbers come from apps/perf.p. What is not measured is a dash.

; the window's cells (the first ten are in apps/taskmgr.p)
const K_KEY 11        ; the chosen process (pr_key)
const K_SORT 12       ; the column the list goes by, and 1 when the smallest comes first
const K_DIR 13
const K_FILT 14       ; 0 everything, 1 apps, 2 agents, 3 NeOS
const K_POP 16        ; 1 while the list of columns is open
const K_FIND 17       ; how many letters are typed in the search field
const K_SCR 18        ; the first row shown
const K_SHUT 19       ; the groups that are folded up, a bit each
const K_MET 22        ; the measurement shown on the Performance page
const K_RANGE 23      ; 0 a minute, 1 ten, 2 an hour
const K_EDIT 24       ; 1 while the Overview is being changed
const K_CARD 25       ; the chosen card + 1
const K_DRAG 26       ; what the held pointer does: 1 moves the card, 2 its corner
const K_MX 27
const K_MY 28
const K_OX 29         ; where in the card it was taken
const K_OY 30
const K_PANE 36       ; 1: a narrow window shows the details in place of the list
const K_HSCR 37
const K_OSCR 38       ; the first line of cards shown
const K_FOC 40        ; 1 while the search field has the keys
const K_WAITK 44      ; the process the user lets be though it does not answer
const K_COPIED 45     ; when something was copied, for the word on the button
const K_ROOM 46       ; how many rows the list has room for (set while it is drawn)

; what is kept (a file in Documents/Performance): see op_ below
static OPV 1024
; the order the rows are shown in: a row, or 1000 + a group
static PRO 640
static PRON 8
static TMF 64         ; what is typed in the search field

const OP_VER 0
const OP_COLS 1       ; the columns shown, a bit each
const OP_ORD 2        ; their order, four bits each
const OP_GROUP 3      ; 1: apps, agents and NeOS apart
const OP_TIGHT 4      ; 1: rows close together
const OP_PAGE 5       ; the page it opens with, + 1
const OP_LAY 8        ; the cards: 6 words each
const OP_N 80
const LY_ON 0
const LY_X 1
const LY_Y 2
const LY_W 3
const LY_H 4
const LY_MODE 5       ; 0 both, 1 graph, 2 number
const LY_CARDS 12
const LY_COLS 4

; ---------------------------------------------------------------- small pieces
fn tm_card x:i64 y:i64 w:i64 h:i64
  edged(x, y, w, h, 10)
endfn

; a quiet note: a dot and words on a pale pill; the width it took
fn tm_pill x:i64 y:i64 k:i64 hu:i64 -> i64
  w = dkw(F_SMALL, k) + 34
  rrect(x, y, w, 26, pk(13, pu_tint(hu), 256))
  rrect(x + 12, y + 9, 8, 8, pk(4, pu_bar(hu), 256))
  dk(F_SMALL, x + 26, y + 4, k, pu_ink(hu))
  ret w
endfn

; a bar of 6 pixels: part of most
fn tm_bar x:i64 y:i64 w:i64 part:i64 most:i64 hu:i64
  rrect(x, y, w, 6, pk(3, th_ink(), 26))
  if part > 0
    rrect(x, y, clamp(w * part / imax(most, 1), 6, w), 6, pk(3, pu_bar(hu), 256))
  end
endfn

; a fact: small words over the line put together with tx_, and small words under it (0: none)
fn tm_fact x:i64 y:i64 w:i64 k:i64 under:i64
  dk(F_SMALL, x, y, k, th_muted())
  tx_at(F_ROWT, x, y + 20, fit(w, th_ink()))
  if under != 0
    dk(F_SMALL, x, y + 46, under, th_muted())
  end
endfn

; a line of a table: words at the left, the line put together with tx_ at the right, a thin line under it
fn tm_line x:i64 y:i64 w:i64 k:i64
  dk(F_SMALL, x, y + 7, k, th_muted())
  tx_end(F_SMALL, x + w, y + 7, th_ink())
  rrect(x, y + 33, w, 1, pk(0, th_line(), 256))
endfn

fn pr_icon i:i64 x:i64 y:i64 s:i64
  k = pr_get(i, PR_KIND)
  a = pr_get(i, PR_APP)
  if k == TKK_AGENT
    icon(35, x, y, s, PU_VIOLET)
    ret
  end
  if k == TKK_SYS
    icon(ps_glyph(a), x, y, s, PU_SLATE)
    ret
  end
  icon(app_glyph(a), x, y, s, app_purpose(a))
endfn

; the n processes with most of fact f, one under the other, lh apart; what none has is not listed. hu colours the bars
static TMPK 80
fn tm_top x:i64 y:i64 w:i64 nl:i64 f:i64 hu:i64
  t = static TMPK
  want = imin(nl >> 32, 8)
  lh = nl & 0xffffffff
  n = pr_n()
  got = 0
  for r 0 want
    best = 0 - 1
    bv = 0
    for i 0 n
      v = pr_get(i, f)
      if v > bv
        seen = 0
        for j 0 got
          if t.u64[j] == i
            seen = 1
          end
        end
        if seen == 0
          bv = v
          best = i
        end
      end
    end
    if best < 0
      break
    end
    t.u64[got] = best
    got += 1
  end
  if got == 0
    dk(F_SMALL, x, y + 2, AT_TM_NONE, th_muted())
    ret
  end
  most = pr_get(t.u64[0], f)
  for r 0 got
    i = t.u64[r]
    yy = y + r * lh
    pr_icon(i, x, yy, 20)
    nw = imin(w * 36 / 100, 150)
    tx_open()
    tx_row(i)
    tx_at(F_SMALL, x + 32, yy + 1, fit(nw - 8, th_ink()))
    tm_bar(x + 32 + nw, yy + 7, w - nw - 32 - 78, pr_get(i, f), most, hu)
    tx_open()
    pr_put(i, f)
    tx_end(F_SMALL, x + w, yy + 1, th_ink())
  end
endfn

; fact f of row i as words
fn pr_put i:i64 f:i64
  v = pr_get(i, f)
  if f == PR_CPU
    tx_pc(v)
    ret
  end
  if f == PR_KIB
    tx_mem(v)
    ret
  end
  if f == PR_FILE
    tx_rate(v)
    ret
  end
  if f == PR_DRAW
    tx_ms(v)
    ret
  end
  if v < 0
    tx_dash()
    ret
  end
  if f == PR_START
    tx_hm(pf_clock(v))
    ret
  end
  if f == PR_TIME
    if v < 10000
      tx_d(v / 100)
      tx_k(AT_TM_S)
    else
      tx_dur(v / 1000)
    end
    ret
  end
  tx_n(v)
endfn

; ---------------------------------------------------------------- what is kept: the columns, the order, the cards
fn op_get k:i64 -> i64
  o = static OPV
  ret o.u64[k & 127]
endfn
fn op_set k:i64 v:i64
  o = static OPV
  o.u64[k & 127] = v
endfn
fn la c:i64 k:i64 -> i64
  ret op_get(OP_LAY + c * 6 + k)
endfn
fn la_set c:i64 k:i64 v:i64
  op_set(OP_LAY + c * 6 + k, v)
endfn

; the cards as they come: on, place, size
fn ly_first
  ly_one(0, 1, 0, 0, 2, 1)
  ly_one(1, 1, 2, 0, 2, 1)
  ly_one(2, 1, 0, 1, 1, 1)
  ly_one(3, 1, 1, 1, 1, 1)
  ly_one(6, 1, 2, 1, 2, 2)
  ly_one(4, 1, 0, 2, 1, 1)
  ly_one(5, 1, 1, 2, 1, 1)
  ly_one(7, 1, 0, 3, 2, 1)
  ly_one(8, 1, 2, 3, 2, 1)
  ly_one(9, 0, 0, 9, 2, 1)
  ly_one(10, 0, 0, 9, 2, 1)
  ly_one(11, 0, 0, 9, 2, 1)
endfn
fn ly_one c:i64 on:i64 x:i64 y:i64 w:i64 h:i64
  la_set(c, LY_ON, on)
  la_set(c, LY_X, x)
  la_set(c, LY_Y, y)
  la_set(c, LY_W, w)
  la_set(c, LY_H, h)
  la_set(c, LY_MODE, 0)
endfn

fn op_first
  op_set(OP_VER, 1)
  op_set(OP_COLS, 0x8f)
  op_set(OP_ORD, 0x76543210)
  op_set(OP_GROUP, 1)
  op_set(OP_TIGHT, 0)
  op_set(OP_PAGE, 5)
  ly_first()
endfn

; what a file says may be anything: every number is brought into its bounds, and an order that is none is put back
fn op_mend
  op_set(OP_COLS, op_get(OP_COLS) & 255)
  seen = 0
  for i 0 8
    seen = seen | 1 << (op_get(OP_ORD) >> (i * 4) & 15)
  end
  if seen != 255
    op_set(OP_ORD, 0x76543210)
  end
  op_set(OP_GROUP, op_get(OP_GROUP) & 1)
  op_set(OP_TIGHT, op_get(OP_TIGHT) & 1)
  op_set(OP_PAGE, clamp(op_get(OP_PAGE), 1, 9))
  for c 0 LY_CARDS
    la_set(c, LY_ON, la(c, LY_ON) & 1)
    la_set(c, LY_W, clamp(la(c, LY_W), 1, LY_COLS))
    la_set(c, LY_H, clamp(la(c, LY_H), 1, 3))
    la_set(c, LY_X, clamp(la(c, LY_X), 0, LY_COLS - la(c, LY_W)))
    la_set(c, LY_Y, clamp(la(c, LY_Y), 0, 40))
    la_set(c, LY_MODE, clamp(la(c, LY_MODE), 0, 2))
  end
  ly_settle(0 - 1)
endfn

; the folder Documents/Performance; made when make is 1. 0 when there is none
fn tm_dir make:i64 -> i64
  b = static ATB
  n = atext(AT_TM_HOME)
  s = slice b 0 n
  home = afs_resolve(1, s)
  if home == 0
    ret 0
  end
  n = atext(AT_TM_FOLDER)
  s = slice b 0 n
  d = vfs_find(home, s)
  if d == 0
    if make != 0
      d = vfs_make(home, s, VKIND_DIR)
    end
  end
  ret imax(d, 0)
endfn

; the numbers of the file, a space between them
fn op_save
  d = tm_dir(1)
  if d == 0
    ret
  end
  b = static ATB
  n = atext(AT_TM_LAYFILE)
  s = slice b 0 n
  f = vfs_find(d, s)
  if f == 0
    f = vfs_make(d, s, VKIND_FILE)
  end
  if f <= 0
    ret
  end
  tx_open()
  tx_k(AT_TM_LAYHEAD)
  for i 0 OP_N
    tx_raw(op_get(i))
    tx_c(32)
  end
  t = static TXLB
  m = tx_len()
  u = slice t 0 m
  m = afs_put(f, u, m)
endfn
; a number without commas
fn tx_raw v:i64
  if v >= 10
    tx_raw(v / 10)
  end
  tx_c(48 + v % 10)
endfn

fn op_load
  op_first()
  d = tm_dir(0)
  if d == 0
    ret
  end
  b = static ATB
  n = atext(AT_TM_LAYFILE)
  s = slice b 0 n
  f = vfs_find(d, s)
  if f == 0
    ret
  end
  q = static PFQ
  n = afs_read(f, 0, q, imin(afs_size(f), 1000))
  ; the words at the front end with a colon
  i = 0
  while i < n
    i += 1
    if q[i - 1] == ':'
      break
    end
  end
  k = 0
  v = 0
  got = 0
  while i < n
    c = q[i]
    i += 1
    if c >= 48
      if c <= 57
        v = (v * 10 + c - 48) & 0xffffffffff
        got = 1
      end
    else
      if got != 0
        if k < OP_N
          op_set(k, v)
        end
        k += 1
        v = 0
        got = 0
      end
    end
  end
  if k < OP_N
    op_first()
    ret
  end
  if op_get(OP_VER) != 1
    op_first()
    ret
  end
  op_mend()
endfn

; ---------------------------------------------------------------- Processes
; the columns: 0 processor, 1 memory, 2 files, 3 wake-ups, 4 system calls, 5 started, 6 processor time, 7 the last minute
fn co_at p:i64 -> i64
  ret op_get(OP_ORD) >> (p * 4) & 7
endfn
fn co_on c:i64 -> i64
  ret op_get(OP_COLS) >> c & 1
endfn
fn co_w c:i64 -> i64
  if c == 2
    ret 112
  end
  if c == 7
    ret 92
  end
  ret 92
endfn
fn co_fact c:i64 -> i64
  if c == 0
    ret PR_CPU
  end
  if c == 1
    ret PR_KIB
  end
  if c == 2
    ret PR_FILE
  end
  if c == 3
    ret PR_WAKE
  end
  if c == 4
    ret PR_SYS
  end
  if c == 5
    ret PR_START
  end
  if c == 6
    ret PR_TIME
  end
  ret PR_CPU
endfn

fn pr_group i:i64 -> i64
  k = pr_get(i, PR_KIND)
  if k == TKK_AGENT
    ret 1
  end
  if k == TKK_SYS
    ret 2
  end
  ret 0
endfn

fn low_c c:i64 -> i64
  if c >= 65
    if c <= 90
      ret c + 32
    end
  end
  ret c
endfn

; 1 when the name of row i holds what is typed
fn pr_hit win:i64 i:i64 -> i64
  n = as_get(win, K_FIND)
  if n == 0
    ret 1
  end
  m = static PFM
  f = static TMF
  l = pr_get(i, PR_NL)
  for a 0 32
    if a + n <= l
      ok = 1
      for j 0 n
        if low_c(m[i * 32 + a + j]) != low_c(f[j])
          ok = 0
        end
      end
      if ok != 0
        ret 1
      end
    end
  end
  ret 0
endfn

; row a before row b?
fn pr_before win:i64 a:i64 b:i64 -> i64
  f = co_fact(as_get(win, K_SORT))
  if as_get(win, K_SORT) == 8
    ; by name
    m = static PFM
    for j 0 32
      p = low_c(m[a * 32 + j])
      q = low_c(m[b * 32 + j])
      if j >= pr_get(a, PR_NL)
        p = 0
      end
      if j >= pr_get(b, PR_NL)
        q = 0
      end
      if p != q
        r = 0
        if p < q
          r = 1
        end
        ret r ^ as_get(win, K_DIR)
      end
    end
    ret 0
  end
  u = pr_get(a, f)
  v = pr_get(b, f)
  if u == v
    ret 0
  end
  ; what is not measured is always last
  if u < 0
    ret 0
  end
  if v < 0
    ret 1
  end
  r = 0
  if u > v
    r = 1
  end
  ret r ^ as_get(win, K_DIR)
endfn

fn pro_add v:i64
  p = static PRO
  n = static PRON
  if n.u64[0] < 80
    p.u64[n.u64[0]] = v
    n.u64[0] = n.u64[0] + 1
  end
endfn

; the rows as they are shown: the groups with what is in them, or one list
fn pr_order win:i64
  p = static PRO
  c = static PRON
  c.u64[0] = 0
  n = pr_n()
  grp = op_get(OP_GROUP)
  f = as_get(win, K_FILT)
  for g 0 3
    from = c.u64[0]
    head = 0
    if f == 0
      if grp != 0
        head = 1
      end
    end
    any = 0
    for i 0 n
      take = pr_hit(win, i)
      if pr_group(i) != g
        if grp != 0
          take = 0
        end
        if f != 0
          take = 0
        end
      end
      if f != 0
        if f - 1 != g
          take = 0
        end
      end
      if f + grp == 0
        if g != 0
          take = 0
        end
      end
      if take != 0
        any += 1
        if head != 0
          if any == 1
            pro_add(1000 + g)
            from = c.u64[0]
          end
        end
        if (as_get(win, K_SHUT) >> g & 1) * head == 0
          ; into its place among the rows of the group
          pro_add(i)
          j = c.u64[0] - 1
          while j > from
            if pr_before(win, i, p.u64[j - 1]) == 0
              break
            end
            p.u64[j] = p.u64[j - 1]
            j -= 1
          end
          p.u64[j] = i
        end
      end
    end
  end
endfn
fn pro_n -> i64
  n = static PRON
  ret n.u64[0]
endfn
fn pro i:i64 -> i64
  p = static PRO
  ret p.u64[i & 79]
endfn

; the sum of fact f over the rows, or over a group (g below 3); -1 when none has it
fn pr_sum f:i64 g:i64 -> i64
  n = pr_n()
  t = 0 - 1
  for i 0 n
    v = pr_get(i, f)
    if v >= 0
      if g >= 3
        t = imax(t, 0) + v
      else
        if pr_group(i) == g
          t = imax(t, 0) + v
        end
      end
    end
  end
  ret t
endfn

; the whole computer's number over column c, into the line; what it shows for the sort is the arrow of the head
fn co_total c:i64
  if c == 0
    tx_pc(pf_now(NW_BUSY))
  end
  if c == 1
    tx_mem(pf_now(NW_TAKEN))
  end
  if c == 2
    tx_rate(pr_sum(PR_FILE, 3))
  end
  if c == 3
    v = pr_sum(PR_WAKE, 3)
    if v < 0
      tx_dash()
    else
      tx_n(v)
    end
  end
  if c == 4
    v = pf_now(NW_SYS)
    if v < 0
      tx_dash()
    else
      tx_n(v)
    end
  end
endfn

fn co_hue c:i64 -> i64
  if c == 1
    ret PU_VIOLET
  end
  if c == 2
    ret PU_AMBER
  end
  ret PU_GREEN
endfn

; the columns that have room beside a name of 190 pixels: how many places of the order to look at are shown; the width they take
static COX 128
fn co_lay room:i64 -> i64
  t = static COX
  used = 0
  for p 0 8
    c = co_at(p)
    t.u64[8 + p] = 0
    if co_on(c) != 0
      if used + co_w(c) <= room - 190
        t.u64[8 + p] = 1
        used += co_w(c)
      end
    end
  end
  ret used
endfn
fn co_shown p:i64 -> i64
  t = static COX
  ret t.u64[8 + (p & 7)]
endfn

; one cell of a row: its colour as long as its share of the most in the column, then the number
fn co_cell i:i64 c:i64 x:i64 y:i64 hm:i64
  w = co_w(c) - 8
  h = hm >> 48
  most = hm & 0xffffffffffff
  f = co_fact(c)
  v = pr_get(i, f)
  if c == 7
    graph_row(x + 4, y + 2, (w - 4) << 16 | (h - 4), pu_bar(PU_GREEN), pr_key(i))
    ret
  end
  if c <= 2
    rrect(x, y + 3, w, h - 6, pk(5, th_ink(), 12))
    if v > 0
      rrect(x, y + 3, clamp(w * v / imax(most, 1), 4, w), h - 6, pk(5, pu_bar(co_hue(c)), 84))
    end
  end
  tx_open()
  pr_put(i, f)
  col = th_ink()
  if v <= 0
    col = th_muted()
  end
  tx_end(F_SMALL, x + w - 8, y + (h - 20) / 2, col)
endfn

; a word about the state of row i, 0 when it just runs
fn pr_say win:i64 i:i64 -> i64
  k = pr_get(i, PR_KIND)
  s = pr_get(i, PR_ST)
  if k == TKK_SYS
    if s == 0
      if pr_get(i, PR_APP) == PS_NET
        ret AT_TM_NOLINK
      end
    end
    ret 0
  end
  if pr_get(i, PR_WIN) == win
    ret AT_TM_THIS
  end
  if k == TKK_AGENT
    ret AT_TM_AG0 + clamp(s, 0, 3)
  end
  if s == 0
    ret AT_TM_MIN0
  end
  if s == 3
    ret AT_TM_ENDED
  end
  ret 0
endfn

fn pr_row win:i64 i:i64 x:i64 y:i64 w:i64 h:i64
  key = pr_key(i)
  on = 0
  if as_get(win, K_KEY) == key
    on = 1
  end
  row_bg(x, y, w, h, on)
  pr_icon(i, x + 10, y + (h - 20) / 2, 20)
  cw0 = co_lay(w)
  nx = x + 42
  nw = w - cw0 - 46
  tx_open()
  tx_row(i)
  a = tx_at(F_BODY, nx, y + (h - 21) / 2, fit(nw, th_ink()))
  k = pr_say(win, i)
  if k != 0
    if a + 12 + dkw(F_SMALL, k) <= nw
      dk(F_SMALL, nx + a + 10, y + (h - 20) / 2, k, th_muted())
    end
  end
  xx = x + w - cw0 + 4
  for p 0 8
    if co_shown(p) != 0
      c = co_at(p)
      most = 0
      if c <= 2
        n = pr_n()
        for j 0 n
          most = imax(most, pr_get(j, co_fact(c)))
        end
      end
      co_cell(i, c, xx, y, h << 48 | most & 0xffffffffffff)
      xx += co_w(c)
    end
  end
  hit(100 + i, x, y, w, h)
endfn

; the head of the table: the whole computer's number over each column, its name, and an arrow where the list goes by it
fn pr_head win:i64 x:i64 y:i64 w:i64
  cw0 = co_lay(w)
  so = as_get(win, K_SORT)
  mut = th_muted()
  dk(F_SMALL, x + 10, y + 22, AT_TM_NAME, mut)
  hit(68, x, y, w - cw0, 44)
  if so == 8
    pr_arrow(win, x + 14 + dkw(F_SMALL, AT_TM_NAME), y + 24)
  end
  xx = x + w - cw0 + 4
  for p 0 8
    if co_shown(p) != 0
      c = co_at(p)
      rx = xx + co_w(c) - 16
      if c < 5
        tx_open()
        co_total(c)
        tx_end(F_BTN, rx, y, th_ink())
      end
      if so == c
        dkr(F_SMALL, rx - 16, y + 22, AT_TM_C0 + c, th_ink())
        pr_arrow(win, rx - 12, y + 24)
      else
        dkr(F_SMALL, rx, y + 22, AT_TM_C0 + c, mut)
      end
      hit(60 + c, xx - 4, y, co_w(c), 44)
      xx += co_w(c)
    end
  end
  sep(x, y + 47, w)
endfn
fn pr_arrow win:i64 x:i64 y:i64
  g = 131
  if as_get(win, K_DIR) != 0
    g = 130
  end
  tx_open()
  tx_c(g)
  tx_at(F_SMALL, x, y - 2, fit(20, th_ink()))
endfn

; the list itself
fn pr_list win:i64 x:i64 y:i64 w:i64 h:i64
  pr_head(win, x, y, w)
  y += 52
  h -= 52
  rh = 34
  if op_get(OP_TIGHT) != 0
    rh = 26
  end
  n = pro_n()
  room = imax(h / rh, 1)
  as_set(win, K_ROOM, room)
  top = clamp(as_get(win, K_SCR), 0, imax(n - room, 0))
  as_set(win, K_SCR, top)
  lw = w
  if n > room
    lw = w - 12
    th = imax(h * room / n, 24)
    rrect(x + w - 6, y + (h - th) * top / imax(n - room, 1), 4, th, pk(2, th_muted(), 130))
  end
  for j 0 room
    if top + j < n
      v = pro(top + j)
      yy = y + j * rh
      if v >= 1000
        g = v - 1000
        pr_ghead(win, g, x, yy, lw << 16 | rh)
      else
        pr_row(win, v, x, yy, lw, rh)
      end
    end
  end
  if n == 0
    k = AT_TM_NOFIND
    if as_get(win, K_FIND) == 0
      k = AT_TM_NONE
    end
    dk(F_BODY, x + 10, y + 12, k, th_muted())
  end
endfn
fn pr_ghead win:i64 g:i64 x:i64 y:i64 wh:i64
  rh = wh & 65535
  w = wh >> 16
  ic_at(x + 11, y + (rh - 18) / 2, 18, th_muted())
  if as_get(win, K_SHUT) >> g & 1 == 0
    ic_l(6, 9, 12, 15)
    ic_l(12, 15, 18, 9)
  else
    ic_l(9, 6, 15, 12)
    ic_l(15, 12, 9, 18)
  end
  a = dk(F_BTN, x + 42, y + (rh - 21) / 2, AT_TM_G0 + g, th_ink())
  n = pr_n()
  t = 0
  for i 0 n
    if pr_group(i) == g
      t += 1
    end
  end
  tx_open()
  tx_n(t)
  tx_at(F_SMALL, x + 50 + a, y + (rh - 20) / 2, fit(60, th_muted()))
  s = pr_sum(PR_CPU, g)
  if as_get(win, K_SHUT) >> g & 1 != 0
    if s >= 0
      tx_open()
      tx_pc(s)
      tx_end(F_SMALL, x + w - 12, y + (rh - 20) / 2, th_muted())
    end
  end
  hit(54 + g, x, y, w, rh)
endfn

; everything about the chosen process
fn pr_pane win:i64 x:i64 y:i64 w:i64 h:i64
  tm_card(x, y, w, h)
  mut = th_muted()
  i = pr_find(as_get(win, K_KEY))
  ix = x + 18
  iw = w - 36
  if i < 0
    dk(F_BTN, ix, y + 18, AT_TM_PICK, th_ink())
    tx_open()
    tx_k(AT_TM_PICK2)
    tx_wrap(F_SMALL, ix, y + 44, fit(iw, mut), 20 << 32 | 4)
    ret
  end
  pr_icon(i, ix, y + 18, 40)
  tx_open()
  tx_row(i)
  tx_at(F_ROWT, ix + 54, y + 16, fit(iw - 54, th_ink()))
  dk(F_SMALL, ix + 54, y + 40, AT_TM_K0 + pr_get(i, PR_KIND), mut)
  yy = y + 76
  tx_open()
  tx_pc(pr_get(i, PR_CPU))
  tm_line(ix, yy, iw, AT_TM_C0)
  if h > 480
    graph_row(ix, yy + 36, iw << 16 | 56, pu_bar(PU_GREEN), pr_key(i))
    yy += 64
  end
  yy += 34
  tx_open()
  tx_mem(pr_get(i, PR_KIB))
  tm_line(ix, yy, iw, AT_TM_C0 + 1)
  yy += 34
  end0 = y + h - 124
  for k 0 7
    if yy + 34 <= end0
      f = PR_FILE
      lab = AT_TM_C0 + 2
      if k == 1
        f = PR_START
        lab = AT_TM_C0 + 5
      end
      if k == 2
        f = PR_TIME
        lab = AT_TM_C0 + 6
      end
      if k == 3
        f = PR_SYS
        lab = AT_TM_D_SYS
      end
      if k == 4
        f = PR_WAKE
        lab = AT_TM_D_WAKE
      end
      if k == 5
        f = PR_DRAW
        lab = AT_TM_D_DRAW
      end
      if k == 6
        f = PR_PID
        lab = AT_TM_D_PID
      end
      tx_open()
      pr_put(i, f)
      tm_line(ix, yy, iw, lab)
      yy += 34
    end
  end
  ; what ending it means
  w2 = pr_get(i, PR_WIN)
  tx_open()
  if w2 > 0
    tx_k(AT_TM_ENDSAY)
  else
    if pr_get(i, PR_KIND) == TKK_AGENT
      tx_k(AT_TM_ENDAG)
    else
      tx_k(AT_TM_ENDSYS)
    end
  end
  tx_wrap(F_SMALL, ix, y + h - 118, fit(iw, mut), 19 << 32 | 3)
  hw = (iw - 10) / 2
  if w2 > 0
    btn(43, ix, y + h - 54, hw, AT_TM_GOTO)
    btni(3, ix + hw + 10, y + h - 54, hw, 54 << 16 | AT_TM_ENDB)
  else
    if pr_get(i, PR_KIND) == TKK_AGENT
      btn(46, ix, y + h - 54, iw, AT_TM_SEEAG)
    end
  end
endfn

; a process that has let its events wait for five seconds or more, and that the user has not let be: its row, or -1
fn pr_hung win:i64 -> i64
  n = pr_n()
  ; one that was let be and answers again is told of the next time
  if pr_get(pr_find(as_get(win, K_WAITK)), PR_WAIT) < 5000
    as_set(win, K_WAITK, 0)
  end
  for i 0 n
    if pr_get(i, PR_WAIT) >= 5000
      if pr_get(i, PR_WIN) > 0
        if pr_key(i) != as_get(win, K_WAITK)
          ret i
        end
      end
    end
  end
  ret 0 - 1
endfn

fn pg_procs win:i64 x:i64 y:i64 w:i64 h:i64
  pr_order(win)
  nar = 0
  if w < 780
    nar = 1
  end
  bx = x + 24
  bw = w - 48
  ty = y + 20
  if nar == 0
    dk(F_H2, bx, y + 16, AT_TM_PROC, th_ink())
    tx_open()
    tx_n(pr_n())
    tx_k(AT_TM_NRUN)
    if pf_ok() != 0
      tx_c(32)
      tx_k(AT_TM_ADDS)
    end
    tx_at(F_SMALL, bx, y + 52, fit(bw, th_muted()))
    ty = y + 82
  end
  ; the tools
  f = static TMF
  fl = as_get(win, K_FIND)
  s = slice f 0 fl
  fx = bx
  if nar == 0
    segs(50, bx, ty, 4 << 32 | 76, AT_TM_F0 << 8 | as_get(win, K_FILT))
    fx = bx + 4 * 76 + 14
  end
  fw = imin(bw - (fx - bx) - 130 * (2 - nar), 260)
  if nar != 0
    fw = imin(bw - 104, 260)
  end
  sfield(fx, ty, fw, s, as_get(win, K_FOC))
  hit(41, fx, ty, fw, 36)
  if nar != 0
    btnv(42, bx + bw - 88, ty, 40, 84 + 11 * (1 - as_get(win, K_PANE)))
    btnv(40, bx + bw - 40, ty, 40, 76)
  else
    btni(40, bx + bw - 120, ty, 120, 76 << 16 | AT_TM_COLS)
  end
  ty += 50
  i = pr_hung(win)
  if i >= 0
    rrect(bx, ty, bw, 44, pk(8, pu_tint(PU_AMBER), 256))
    tx_open()
    tx_row(i)
    tx_k(AT_TM_HUNG)
    tx_dur(pr_get(i, PR_WAIT) / 1000)
    tx_at(F_BODY, bx + 14, ty + 11, fit(bw - 240, pu_ink(PU_AMBER)))
    btn(44, bx + bw - 214, ty + 4, 100, AT_TM_LETBE)
    btn(45, bx + bw - 106, ty + 4, 100, AT_TM_ENDB)
    ty += 54
  end
  lh = y + h - ty - 16
  pw = 0
  if nar == 0
    pw = 270
  end
  if nar * as_get(win, K_PANE) != 0
    pr_pane(win, bx, ty, bw, lh)
  else
    pr_list(win, bx, ty, bw - pw - (pw + 255) / 256 * 8, lh)
    if pw != 0
      pr_pane(win, bx + bw - pw + 8, ty, pw - 8, lh)
    end
  end
  if as_get(win, K_POP) != 0
    pr_cols(win, bx + bw - 300, y + 20 + 104 * (1 - nar))
  end
endfn

; the list of columns: a switch and two arrows each, then how the rows stand
fn pr_cols win:i64 x:i64 y:i64
  if y < 60
    y += 40
  end
  rrect(x + 2, y + 4, 300, 404, pk(12, 0x30121a, 40))
  tm_card(x, y, 300, 404)
  ; what lies under it cannot be pressed through it
  hit(47, x, y, 300, 404)
  dk(F_BTN, x + 16, y + 14, AT_TM_COLS, th_ink())
  for p 0 8
    c = co_at(p)
    yy = y + 42 + p * 33
    dk(F_BODY, x + 16, yy + 5, AT_TM_C0 + c, th_ink())
    toggle(80 + c, x + 236, yy + 3, co_on(c))
    if p > 0
      ic(85, x + 172, yy + 8, 16, th_muted())
      hit(330 + p, x + 164, yy, 32, 32)
    end
    if p < 7
      ic(86, x + 204, yy + 8, 16, th_muted())
      hit(346 + p, x + 196, yy, 32, 32)
    end
  end
  sep(x + 16, y + 314, 268)
  dk(F_BODY, x + 16, y + 328, AT_TM_OGROUP, th_ink())
  toggle(90, x + 236, y + 326, op_get(OP_GROUP))
  dk(F_BODY, x + 16, y + 364, AT_TM_OTIGHT, th_ink())
  toggle(91, x + 236, y + 362, op_get(OP_TIGHT))
endfn

fn pr_end win:i64 i:i64
  w = pr_get(i, PR_WIN)
  if w > 0
    if wget(w, W_USED) != 0
      wm_close(w)
      pf_stale()
    end
  end
endfn

; the row chosen with the arrows: d rows on from the chosen one
fn pr_move win:i64 d:i64
  pr_order(win)
  n = pro_n()
  at = 0 - 1
  key = as_get(win, K_KEY)
  for j 0 n
    if pro(j) < 1000
      if pr_key(pro(j)) == key
        at = j
      end
    end
  end
  if at < 0
    if d < 0
      at = n
    end
  end
  loop
    at += d
    if at < 0
      ret
    end
    if at >= n
      ret
    end
    if pro(at) < 1000
      break
    end
  end
  as_set(win, K_KEY, pr_key(pro(at)))
  room = imax(as_get(win, K_ROOM), 1)
  top = as_get(win, K_SCR)
  if at < top
    top = at
  end
  if at >= top + room
    top = at - room + 1
  end
  as_set(win, K_SCR, top)
endfn

; column place p moves by one (d 1 or -1)
fn co_swap p:i64 d:i64
  q = p + d
  if q u> 7
    ret
  end
  o = op_get(OP_ORD)
  a = o >> (p * 4) & 15
  b = o >> (q * 4) & 15
  o = o - (a << (p * 4)) - (b << (q * 4)) + (a << (q * 4)) + (b << (p * 4))
  op_set(OP_ORD, o)
  op_save()
endfn

fn pr_click win:i64 hit:i64
  as_set(win, K_FOC, 0)
  if hit == 3
    pr_end(win, pr_find(as_get(win, K_KEY)))
  end
  if hit == 40
    as_set(win, K_POP, 1 - as_get(win, K_POP))
    ret
  end
  if hit == 41
    as_set(win, K_FOC, 1)
  end
  if hit == 42
    as_set(win, K_PANE, 1 - as_get(win, K_PANE))
  end
  if hit == 43
    w = pr_get(pr_find(as_get(win, K_KEY)), PR_WIN)
    if w > 0
      if wget(w, W_MIN) != 0
        wm_restore(w)
      end
      wm_raise(w)
    end
  end
  i = pr_hung(win)
  if i >= 0
    if hit == 44
      as_set(win, K_WAITK, pr_key(i))
    end
    if hit == 45
      pr_end(win, i)
    end
  end
  if hit == 46
    as_set(win, K_TAB, 2)
  end
  if hit >= 50
    if hit <= 53
      as_set(win, K_FILT, hit - 50)
      as_set(win, K_SCR, 0)
    end
  end
  if hit >= 54
    if hit <= 56
      as_set(win, K_SHUT, as_get(win, K_SHUT) ^ 1 << (hit - 54))
    end
  end
  if hit >= 60
    if hit <= 68
      c = hit - 60
      if c == 7
        c = 0
      end
      if as_get(win, K_SORT) == c
        as_set(win, K_DIR, 1 - as_get(win, K_DIR))
      else
        as_set(win, K_SORT, c)
        as_set(win, K_DIR, 0)
      end
    end
  end
  if hit >= 80
    if hit <= 87
      op_set(OP_COLS, op_get(OP_COLS) ^ 1 << (hit - 80))
      op_save()
    end
    if hit == 90
      op_set(OP_GROUP, 1 - op_get(OP_GROUP))
      op_save()
    end
    if hit == 91
      op_set(OP_TIGHT, 1 - op_get(OP_TIGHT))
      op_save()
    end
  end
  if hit >= 330
    if hit <= 337
      co_swap(hit - 330, 0 - 1)
    end
    if hit >= 346
      if hit <= 353
        co_swap(hit - 346, 1)
      end
    end
  end
  if hit >= 100
    if hit < 200
      as_set(win, K_KEY, pr_key(hit - 100))
      as_set(win, K_POP, 0)
    end
  end
endfn

fn pr_keyed win:i64 c:i64 mods:i64
  if c == 202
    pr_move(win, 0 - 1)
    ret
  end
  if c == 203
    pr_move(win, 1)
    ret
  end
  if c == 210
    as_set(win, K_SCR, imax(as_get(win, K_SCR) - as_get(win, K_ROOM), 0))
    ret
  end
  if c == 211
    as_set(win, K_SCR, as_get(win, K_SCR) + as_get(win, K_ROOM))
    ret
  end
  if c == 212
    as_set(win, K_SCR, imax(as_get(win, K_SCR) - (mods >> 8) * 3, 0))
    ret
  end
  if c == 213
    as_set(win, K_SCR, as_get(win, K_SCR) + (mods >> 8) * 3)
    ret
  end
  if c == 127
    pr_end(win, pr_find(as_get(win, K_KEY)))
    ret
  end
  if c == 27
    if as_get(win, K_POP) != 0
      as_set(win, K_POP, 0)
      ret
    end
    as_set(win, K_FIND, 0)
    as_set(win, K_FOC, 0)
    ret
  end
  f = static TMF
  n = ln_edit(f, as_get(win, K_FIND), 24, c)
  if n != as_get(win, K_FIND)
    as_set(win, K_FOC, 1)
    as_set(win, K_SCR, 0)
  end
  as_set(win, K_FIND, n)
endfn

; ---------------------------------------------------------------- Performance
; the measurements: 0 processor, 1 memory, 2 drive, 3 network, 4 screen, 5 battery
fn me_hue m:i64 -> i64
  if m == 0
    ret PU_GREEN
  end
  if m == 1
    ret PU_VIOLET
  end
  if m == 2
    ret PU_AMBER
  end
  if m == 3
    ret PU_BLUE
  end
  if m == 4
    ret PU_ROSE
  end
  ret PU_TEAL
endfn
fn me_ic m:i64 -> i64
  if m == 0
    ret 45
  end
  if m == 1
    ret 49
  end
  if m == 2
    ret 50
  end
  if m == 3
    ret 10
  end
  if m == 4
    ret 27
  end
  ret 20
endfn
fn me_curve m:i64 -> i64
  if m == 1
    ret PC_MEM
  end
  if m == 2
    ret PC_RD
  end
  if m == 3
    ret PC_DN
  end
  if m == 4
    ret PC_PTIME
  end
  ret PC_BUSY
endfn
; the least a full height stands for, so that a computer at rest looks at rest
fn me_low m:i64 -> i64
  if m == 0
    ret 300
  end
  if m == 1
    ret 1000
  end
  if m == 4
    ret 20000
  end
  ret 200000
endfn

; 1 when this PC has measurement m (a battery)
fn me_has m:i64 -> i64
  if m == 5
    if sys_get(SYS_BATST) & 16 == 0
      ret 0
    end
  end
  ret 1
endfn

; the number of measurement m into the line
fn me_val m:i64
  if m == 0
    tx_pc(pf_now(NW_BUSY))
  end
  if m == 1
    tx_mem(pf_now(NW_TAKEN))
  end
  if m == 2
    v = pf_now(NW_RD)
    if v >= 0
      v += imax(pf_now(NW_WR), 0)
    end
    tx_rate(v)
  end
  if m == 3
    v = pf_now(NW_DN)
    if v >= 0
      v += imax(pf_now(NW_UP), 0)
    end
    tx_rate(v)
  end
  if m == 4
    tx_ms(pf_now(NW_PAVG))
  end
  if m == 5
    v = sys_get(SYS_BATT)
    if v < 0
      tx_dash()
    else
      tx_n(v)
      tx_c('%')
    end
  end
endfn
; and what it is out of, or how things stand
fn me_sub m:i64
  if m == 0
    if pf_now(NW_CORES) > 0
      tx_n(pf_now(NW_CORES))
      k = AT_PN_CORES
      if pf_now(NW_CORES) == 1
        k = AT_PN_CORE
      end
      tx_k(k)
      if pf_now(NW_MHZ) > 0
        tx_k(AT_TM_AT)
        tx_d(pf_now(NW_MHZ) / 100)
        tx_k(AT_PN_GHZ)
      end
    end
  end
  if m == 1
    if pf_now(NW_MEM) > 0
      tx_k(AT_TM_OFM)
      tx_mem(pf_now(NW_MEM))
    end
  end
  if m == 2
    a = sys_get(SYS_DISK)
    if a > 0
      tx_n((a - sys_get(SYS_DISKFREE)) * 100 / a)
      tx_k(AT_TM_FULL)
    else
      tx_k(AT_PN_NODRIVE)
    end
  end
  if m == 3
    tx_k(AT_TM_LINK0 + imin(sys_get(SYS_LINK) & 1, 1))
  end
  if m == 4
    if pf_now(NW_PICS) >= 0
      if scr_rests() != 0
        tx_k(AT_TM_RESTING)
      end
      tx_n(pf_now(NW_PICS))
      tx_k(AT_TM_APICS)
    end
  end
  if m == 5
    v = sys_get(SYS_BATST)
    if v & 2 != 0
      tx_k(AT_TM_CHARGING)
      ret
    end
    if sys_get(SYS_BATMIN) >= 0
      tx_dur(sys_get(SYS_BATMIN) * 60)
      tx_k(AT_TM_LEFT)
    else
      if v & 8 != 0
        tx_k(AT_TM_MAINS)
      end
    end
  end
endfn
; few pictures, because nothing moves: a good state
fn scr_rests -> i64
  if pf_now(NW_PICS) >= 0
    if pf_now(NW_PICS) <= 15
      ret 1
    end
  end
  ret 0
endfn

; the list of measurements at the left, a small curve beside each
fn me_list win:i64 x:i64 y:i64 w:i64
  at = y
  rh = 78
  if w <= 120
    rh = 44
  end
  for m 0 6
    if me_has(m) != 0
      on = 0
      if as_get(win, K_MET) == m
        on = 1
      end
      row_bg(x, at, w, rh, on)
      hu = me_hue(m)
      ic(me_ic(m), x + 13, at + 13, 18, pu_ink(hu))
      if w > 120
        dk(F_BTN, x + 40, at + 10, AT_TM_M0 + m, th_ink())
        tx_open()
        me_val(m)
        tx_at(F_SMALL, x + 40, at + 31, fit(w - 130, th_ink()))
        tx_open()
        me_sub(m)
        tx_at(F_TINY, x + 40, at + 51, fit(w - 52, th_muted()))
        if m < 5
          pf_curve(me_curve(m), 0)
          graph_pf(x + w - 84, at + 12, 72 << 16 | 36, pu_bar(hu), graph_top(me_low(m)))
        end
      end
      hit(400 + m, x, at, w, rh)
      at += rh + 6
    end
  end
endfn

; a curve in a card of its own with lines and the numbers at them; top 0: as high as the highest value, at least low
fn me_graph win:i64 x:i64 y:i64 wh:i64 which:i64 mk:i64
  m = mk & 15
  k = mk >> 8
  w = wh >> 16
  h = wh & 65535
  r = as_get(win, K_RANGE)
  tm_card(x, y, w, h)
  dk(F_SMALL, x + 18, y + 14, k, th_muted())
  tx_end(F_ROWT, x + w - 18, y + 12, th_ink())
  pf_curve(which, r)
  low = me_low(m)
  if which == PC_MEM
    low = 1000
  end
  top = graph_top(low)
  ; a round height: 1, 2 or 5 and noughts
  s = 1
  if which >= PC_DN
    if which <= PC_WR
      ; bytes: round in KB or in MB
      s = 1024
      if top > 1048576
        s = 1048576
      end
    end
  end
  while s * 10 < top
    s *= 10
  end
  t = s * 10
  if s * 5 >= top
    t = s * 5
  end
  if s * 2 >= top
    t = s * 2
  end
  if which < 2
    t = imin(t, 1000)
  end
  gx = x + 72
  gw = w - 90
  gy = y + 46
  gh = h - 78
  for i 0 3
    ly0 = gy + gh * i / 2
    rrect(gx, ly0, gw, 1, pk(0, th_line(), 200))
    v = t * (2 - i) / 2
    tx_open()
    if which < 2
      tx_n(v / 10)
      tx_c('%')
    else
      if which == PC_PTIME
        tx_n(v / 1000)
        tx_k(AT_PN_MS)
      else
        tx_rate(v)
      end
    end
    tx_end(F_TINY, gx - 8, ly0 - 8, th_muted())
  end
  graph_pf(gx, gy, gw << 16 | gh, pu_bar(me_hue(m)), t)
  dk(F_TINY, gx, y + h - 26, AT_TM_AGO0 + r, th_muted())
  dkr(F_TINY, gx + gw, y + h - 26, AT_TM_NOWW, th_muted())
  v = static PFV
  n = 0
  for i 0 60
    if v.u64[i] >= 0
      n += 1
    end
  end
  if n < 2
    dkc(F_SMALL, gx, gw, gy + gh / 2 - 10, AT_TM_NOREAD, th_muted())
  else
    if r == 0
      if which == PC_BUSY
        me_peak(gx, gy, gw, gh, t)
      end
    end
  end
endfn

; what happened at the highest point of the last minute, when something that was written down happened there, and only then
fn me_peak gx:i64 gy:i64 gw:i64 gh:i64 top:i64
  v = static PFV
  at = 0
  for i 0 60
    if v.u64[i] > v.u64[at]
      at = i
    end
  end
  if v.u64[at] < 150
    ret
  end
  sec = pf_now(NW_SEC) - 59 + at
  n = pvt_n()
  for i 0 n
    k = pvt_get(i, 2)
    if any2(k, PE_OPEN, PE_BEGAN) + any2(k, PE_AGAIN, PE_AGON) != 0
      d = pvt_get(i, 1) - sec
      if d <= 1
        if d >= 0 - 3
          tx_open()
          pv_words(i)
          w = tx_wide(F_TINY) + 20
          px = gx + gw * at / 59
          lx = clamp(px + 8, gx, gx + gw - w)
          rrect(px, gy, 1, gh, pk(0, th_muted(), 160))
          edged(lx, gy + 4, w, 26, 6)
          tx_at(F_TINY, lx + 10, gy + 9, fit(w, th_ink()))
          ret
        end
      end
    end
  end
endfn

; a count a second as a fact
fn me_count x:i64 y:i64 w:i64 k:i64 v:i64
  tx_open()
  if v < 0
    tx_dash()
  else
    tx_n(v)
  end
  tm_fact(x, y, w, k, AT_TM_ASEC)
endfn

fn pe_cpu win:i64 x:i64 y:i64 w:i64 h:i64
  n = clamp(pf_now(NW_CORES), 0, 64)
  ; the cores: as many tiles in a line as fit, in two lines at most
  per = clamp(w / 150, 1, 16)
  if n > per
    ; two lines of the same length
    if (n + 1) / 2 <= per
      per = (n + 1) / 2
    end
  end
  lines = clamp((n + per - 1) / per, 0, 2)
  th = 84
  if lines * per < n
    ; too many for tiles with a curve: small ones
    per = clamp(w / 64, 1, 32)
    if (n + 1) / 2 <= per
      per = (n + 1) / 2
    end
    lines = clamp((n + per - 1) / per, 0, 2)
    th = 44
  end
  if n < 2
    lines = 0
  end
  low = 92
  gh = h - low - 12 - lines * (th + 10)
  tx_open()
  me_val(0)
  me_graph(win, x, y, w << 16 | gh, PC_BUSY, AT_TM_WHOLE << 8)
  cy = y + gh + 12
  tw = (w - (per - 1) * 10) / per
  if lines > 0
    for i 0 n
      if i < per * lines
        cx = x + i % per * (tw + 10)
        ty = cy + i / per * (th + 10)
        v = pf_core(i)
        tm_card(cx, ty, tw, th)
        tx_open()
        if th > 50
          tx_k(AT_TM_CORE)
        end
        tx_n(i + 1)
        tx_at(F_TINY, cx + 10, ty + 8, fit(tw - 20, th_muted()))
        if v < 0
          if th > 50
            dk(F_SMALL, cx + 10, ty + 40, AT_TM_NOTUSED, th_muted())
          end
        else
          tx_open()
          tx_n(v / 10)
          tx_c('%')
          if th > 50
            tx_end(F_TINY, cx + tw - 10, ty + 8, th_ink())
            pf_curve(PC_CORE + i, as_get(win, K_RANGE))
            graph_pf(cx + 10, ty + 30, (tw - 20) << 16 | 46, pu_bar(PU_GREEN), 1000)
          else
            tx_at(F_TINY, cx + 10, ty + 23, fit(tw - 12, th_ink()))
          end
        end
      end
    end
    cy += lines * (th + 10)
  end
  tm_card(x, cy, w, low - 2)
  nf = clamp((w - 36) / 110, 3, 5)
  fw = (w - 36) / nf
  me_count(x + 18, cy + 12, fw, AT_TM_SWITCH, pf_now(NW_SW))
  me_count(x + 18 + fw, cy + 12, fw, AT_TM_IRQ, pf_now(NW_IRQ))
  if nf > 3
    me_count(x + 18 + fw * 2, cy + 12, fw, AT_TM_CALLS, pf_now(NW_SYS))
  end
  if nf > 4
    me_count(x + 18 + fw * 3, cy + 12, fw, AT_TM_FAULTS, pf_now(NW_PF))
  end
  ux = x + 18 + fw * (nf - 1)
  tx_open()
  tx_dur(pf_now(NW_SEC) / 60 * 60)
  tm_fact(ux, cy + 12, fw, AT_TM_UPT, 0)
  tx_open()
  if pf_minute() >= 0
    tx_k(AT_TM_SINCE)
    tx_hm(pf_clock(0))
  end
  tx_at(F_SMALL, ux, cy + 58, fit(fw, th_muted()))
endfn

; memory split into its parts: a bar, and the words for it under it when there is room
fn mem_bar x:i64 y:i64 w:i64 h:i64 full:i64
  all = pf_now(NW_MEM)
  if all <= 0
    dk(F_SMALL, x, y, AT_TM_NOTMEAS, th_muted())
    ret
  end
  taken = pf_now(NW_TAKEN)
  left = taken
  rrect(x, y, w, h, pk(h / 2, th_ink(), 30))
  xx = x
  tx0 = x
  ty = y + h + 12
  for i 0 4
    v = pf_now(NW_PROG)
    hu = PU_BLUE
    if i == 1
      v = pf_now(NW_DESK)
      hu = PU_ROSE
    end
    if i == 2
      v = pf_now(NW_KERN)
      hu = PU_SLATE
    end
    if i == 3
      ; what nobody claimed, when the parts are known
      v = left
      hu = PU_AMBER
    end
    if v > 0
      bw = imax(w * v / all, 4)
      if xx + bw <= x + w
        rrect(xx, y, bw - 2, h, pk(4, pu_bar(hu), 256))
      end
      xx += bw
      left -= v
      tx_open()
      tx_k(AT_TM_P0 + i)
      tx_c(32)
      tx_mem(v)
      tw = tx_wide(F_SMALL)
      if tx0 + tw + 18 > x + w
        tx0 = x
        ty += 22
      end
      if ty + 20 <= full
        rrect(tx0, ty + 5, 10, 10, pk(3, pu_bar(hu), 256))
        tx_at(F_SMALL, tx0 + 16, ty, fit(w, th_ink()))
      end
      tx0 += tw + 36
    end
  end
  tx_open()
  tx_k(AT_TM_P0 + 4)
  tx_c(32)
  tx_mem(all - taken)
  if tx0 + tx_wide(F_SMALL) + 18 > x + w
    tx0 = x
    ty += 22
  end
  if ty + 20 <= full
    rrect(tx0, ty + 5, 10, 10, pk(3, th_ink(), 40))
    tx_at(F_SMALL, tx0 + 16, ty, fit(w, th_ink()))
  end
endfn

fn pe_mem win:i64 x:i64 y:i64 w:i64 h:i64
  low = 210
  gh = h - low - 124
  tx_open()
  me_val(1)
  me_graph(win, x, y, w << 16 | gh, PC_MEM, AT_TM_MEMT << 8 | 1)
  cy = y + gh + 12
  tm_card(x, cy, w, 100)
  dk(F_BTN, x + 18, cy + 12, AT_TM_PARTS, th_ink())
  mem_bar(x + 18, cy + 42, w - 36, 16, cy + 98)
  cy += 112
  tm_card(x, cy, w, low)
  dk(F_BTN, x + 18, cy + 12, AT_TM_WHOMEM, th_ink())
  tm_top(x + 18, cy + 44, w - 36, 5 << 32 | 32, PR_KIB, PU_VIOLET)
endfn

fn pe_drive win:i64 x:i64 y:i64 w:i64 h:i64
  low = 210
  hw = (w - 12) / 2
  gh = h - low - 12 - 102
  tx_open()
  tx_rate(pf_now(NW_RD))
  me_graph(win, x, y, hw << 16 | gh, PC_RD, AT_TM_READ << 8 | 2)
  tx_open()
  tx_rate(pf_now(NW_WR))
  me_graph(win, x + hw + 12, y, hw << 16 | gh, PC_WR, AT_TM_WRITE << 8 | 2)
  cy = y + gh + 12
  tm_card(x, cy, w, 90)
  fw = (w - 36) / 4
  tx_open()
  tx_pc(pf_now(NW_DBUSY))
  tm_fact(x + 18, cy + 12, fw, AT_TM_DBUSY, AT_TM_OFTIME)
  tx_open()
  tx_ms(pf_now(NW_DANS))
  tm_fact(x + 18 + fw, cy + 12, fw, AT_TM_ANSWER, AT_TM_AVER)
  tx_open()
  a = sys_get(SYS_DISK)
  if a > 0
    tx_mem(a - sys_get(SYS_DISKFREE))
  else
    tx_dash()
  end
  tm_fact(x + 18 + fw * 2, cy + 12, fw, AT_TM_TAKENW, 0)
  tx_open()
  if a > 0
    tx_mem(sys_get(SYS_DISKFREE))
  else
    tx_dash()
  end
  tm_fact(x + 18 + fw * 3, cy + 12, fw, AT_TM_FREEW, 0)
  cy += 102
  tm_card(x, cy, w, low)
  dk(F_BTN, x + 18, cy + 12, AT_TM_WHOFILE, th_ink())
  tm_top(x + 18, cy + 44, w - 36, 5 << 32 | 32, PR_FILE, PU_AMBER)
endfn

fn pe_net win:i64 x:i64 y:i64 w:i64 h:i64
  gh = (h - 24 - 90) / 2
  tx_open()
  tx_rate(pf_now(NW_DN))
  me_graph(win, x, y, w << 16 | gh, PC_DN, AT_TM_DOWNL << 8 | 3)
  tx_open()
  tx_rate(pf_now(NW_UP))
  me_graph(win, x, y + gh + 12, w << 16 | gh, PC_UP, AT_TM_UPL << 8 | 3)
  cy = y + gh * 2 + 24
  tm_card(x, cy, w, 90)
  tx_open()
  me_sub(3)
  tm_fact(x + 18, cy + 12, 180, AT_TM_LINKW, 0)
  tx_open()
  tx_k(AT_TM_NETSAY)
  tx_wrap(F_SMALL, x + 220, cy + 16, fit(w - 240, th_muted()), 20 << 32 | 3)
endfn

; the last 64 pictures of the desktop, a bar each: drawing, putting together, sending
fn scr_bars x:i64 y:i64 w:i64 h:i64
  n = pf_pics()
  top = 20000
  for i 0 n
    top = imax(top, pf_pic(i, 0) + pf_pic(i, 1) + pf_pic(i, 2))
  end
  if n == 0
    dkc(F_SMALL, x, w, y + h / 2 - 10, AT_TM_NOREAD, th_muted())
    ret
  end
  bw = imax(w / 64, 3)
  for i 0 n
    bx = x + w - (n - i) * bw
    yy = y + h
    for k 0 3
      v = imax(pf_pic(i, k), 0)
      bh = v * h / top
      hu = PU_BLUE
      if k == 1
        hu = PU_ROSE
      end
      if k == 2
        hu = PU_AMBER
      end
      if bh > 0
        rrect(bx, yy - bh, bw - 1, bh, pk(0, pu_bar(hu), 256))
        yy -= bh
      end
    end
  end
  ly0 = y + h - 16667 * h / top
  k = w / 10
  for i 0 k
    rrect(x + i * 10, ly0, 5, 1, pk(0, th_muted(), 256))
  end
  dkr(F_TINY, x + w, ly0 - 18, AT_TM_LINE60, th_muted())
endfn

fn pe_screen win:i64 x:i64 y:i64 w:i64 h:i64
  if scr_rests() != 0
    rrect(x, y, w, 36, pk(8, pu_tint(PU_GREEN), 256))
    rrect(x + 14, y + 14, 8, 8, pk(4, pu_bar(PU_GREEN), 256))
    tx_open()
    tx_k(AT_TM_RESTSAY)
    tx_n(pf_now(NW_PICS))
    tx_k(AT_TM_RESTSAY2)
    tx_at(F_SMALL, x + 32, y + 8, fit(w - 46, pu_ink(PU_GREEN)))
    y += 48
    h -= 48
  end
  low = 196
  gh = h - low - 12
  tm_card(x, y, w, gh)
  dk(F_SMALL, x + 18, y + 14, AT_TM_LAST64, th_muted())
  tx_open()
  me_val(4)
  tx_end(F_ROWT, x + w - 18, y + 12, th_ink())
  lx = x + 18
  for k 0 3
    hu = PU_BLUE
    if k == 1
      hu = PU_ROSE
    end
    if k == 2
      hu = PU_AMBER
    end
    rrect(lx, y + 43, 10, 10, pk(3, pu_bar(hu), 256))
    lx += 16 + dk(F_SMALL, lx + 16, y + 38, AT_TM_ST0 + k, th_ink()) + 22
  end
  scr_bars(x + 18, y + 72, w - 36, gh - 104)
  dk(F_TINY, x + 18, y + gh - 24, AT_TM_OLDEST, th_muted())
  dkr(F_TINY, x + w - 18, y + gh - 24, AT_TM_NEWEST, th_muted())
  cy = y + gh + 12
  hw = (w - 12) / 2
  tm_card(x, cy, hw, low)
  dk(F_BTN, x + 18, cy + 12, AT_TM_WHODRAW, th_ink())
  tm_top(x + 18, cy + 46, hw - 36, 4 << 32 | 34, PR_DRAW, PU_GREEN)
  rx = x + hw + 12
  tm_card(rx, cy, hw, low)
  fw = (hw - 36) / 2
  tx_open()
  tx_ms(pf_now(NW_PMAX))
  tm_fact(rx + 18, cy + 14, fw, AT_TM_SLOWEST, AT_TM_LASTMIN)
  tx_open()
  if pf_now(NW_PLATE) < 0
    tx_dash()
  else
    tx_n(pf_now(NW_PLATE))
  end
  tm_fact(rx + 18 + fw, cy + 14, fw, AT_TM_OVER, AT_TM_LASTMIN)
  tx_open()
  tx_pc(pf_now(NW_PCHG))
  tm_fact(rx + 18, cy + 104, fw, AT_TM_CHANGED, AT_TM_OFSCR)
  tx_open()
  v = pf_now(NW_GPU)
  if v < 0
    tx_dash()
  else
    tx_k(AT_TM_GPU0 + imin(v, 1))
  end
  tm_fact(rx + 18 + fw, cy + 104, fw, AT_TM_DRAWNBY, 0)
endfn

fn pe_batt win:i64 x:i64 y:i64 w:i64 h:i64
  tm_card(x, y, w, 170)
  v = sys_get(SYS_BATT)
  tx_open()
  me_val(5)
  tx_at(F_H1, x + 22, y + 22, fit(200, th_ink()))
  tx_open()
  me_sub(5)
  tx_at(F_BODY, x + 22, y + 74, fit(w - 44, th_muted()))
  bw = w - 44
  rrect(x + 22, y + 116, bw, 16, pk(8, th_ink(), 30))
  if v > 0
    hu = PU_TEAL
    if sys_get(SYS_BATST) & 4 != 0
      hu = PU_ROSE
    end
    rrect(x + 22, y + 116, imax(bw * imin(v, 100) / 100, 16), 16, pk(8, pu_bar(hu), 256))
  end
  cy = y + 182
  tm_card(x, cy, w, 210)
  dk(F_BTN, x + 18, cy + 12, AT_TM_WHOPOW, th_ink())
  tm_top(x + 18, cy + 44, w - 36, 5 << 32 | 32, PR_TIME, PU_TEAL)
endfn

fn pg_perf win:i64 x:i64 y:i64 w:i64 h:i64
  lw = 220
  if w < 780
    lw = 44
  end
  m = as_get(win, K_MET)
  if me_has(m) == 0
    m = 0
  end
  me_list(win, x + 14, y + 16, lw)
  px = x + lw + 32
  pw = w - lw - 32 - 24
  dk(F_H2, px, y + 16, AT_TM_M0 + m, th_ink())
  tx_open()
  me_sub(m)
  tx_at(F_SMALL, px, y + 52, fit(pw - 320, th_muted()))
  rx = px + pw
  if m < 5
    btn(413, rx - 88, y + 22, 88, AT_TM_COPY + tm_just(win))
    if m != 4
      segs(410, rx - 100 - 3 * 72, y + 22, 3 << 32 | 72, AT_TM_R0 << 8 | as_get(win, K_RANGE))
    end
  end
  py = y + 84
  ph = h - 84 - 18
  if pf_ok() == 0
    tx_open()
    tx_k(AT_TM_NOMON)
    tx_wrap(F_BODY, px, py + 8, fit(pw, th_muted()), 24 << 32 | 4)
    ret
  end
  if m == 0
    pe_cpu(win, px, py, pw, ph)
  end
  if m == 1
    pe_mem(win, px, py, pw, ph)
  end
  if m == 2
    pe_drive(win, px, py, pw, ph)
  end
  if m == 3
    pe_net(win, px, py, pw, ph)
  end
  if m == 4
    pe_screen(win, px, py, pw, ph)
  end
  if m == 5
    pe_batt(win, px, py, pw, ph)
  end
endfn
; 1 for two seconds after something was copied: the word on the button
fn tm_just win:i64 -> i64
  t = as_get(win, K_COPIED)
  if t != 0
    if tick_real() - t < 60
      ret 1
    end
  end
  ret 0
endfn
; all measurements as text, a line each, to the clipboard
fn me_copy win:i64
  tx_open()
  for m 0 6
    if me_has(m) != 0
      tx_k(AT_TM_M0 + m)
      tx_c(':')
      tx_c(32)
      me_val(m)
      tx_c(32)
      me_sub(m)
      tx_c(10)
    end
  end
  b = static TXLB
  n = tx_len()
  s = slice b 0 n
  clip_set(s)
  as_set(win, K_COPIED, tick_real())
endfn

; ---------------------------------------------------------------- Services
; the parts of NeOS that run outside the kernel: how service i stands (0 none, 1 running, 2 down) and how often it was started again
fn sv_state i:i64 -> i64
  if i == 0
    ret sys_get(SYS_SVCS) & 255
  end
  if i == 1
    ret sys_get(SYS_DSKS) & 255
  end
  if i == 2
    ret sys_get(SYS_DSKS) >> 8 & 255
  end
  if i == 3
    ret sys_get(SYS_XSVS) & 255
  end
  ret sys_get(SYS_XSVS) >> 8 & 255
endfn
fn sv_again i:i64 -> i64
  if i == 0
    ret sys_get(SYS_SVCR) & 0xffff
  end
  if i == 1
    ret sys_get(SYS_DSKR) & 0xffff
  end
  if i == 2
    ret sys_get(SYS_DSKR) >> 16 & 0xffff
  end
  if i == 3
    ret sys_get(SYS_XSVR) & 0xffff
  end
  ret sys_get(SYS_XSVR) >> 16 & 0xffff
endfn
; which process of NeOS it is
fn sv_ps i:i64 -> i64
  if i == 0
    ret PS_NET
  end
  if i == 1
    ret PS_DRIVE
  end
  if i == 2
    ret PS_FILES
  end
  if i == 3
    ret PS_SOUND
  end
  ret PS_USB
endfn
fn sv_row i:i64 -> i64
  n = pr_n()
  for r 0 n
    if pr_get(r, PR_KIND) == TKK_SYS
      if pr_get(r, PR_APP) == sv_ps(i)
        ret r
      end
    end
  end
  ret 0 - 1
endfn
fn sv_fact r:i64 f:i64 -> i64
  if r < 0
    ret 0 - 1
  end
  ret pr_get(r, f)
endfn
; how it stands, as words in the line
fn sv_say i:i64
  s = sv_state(i)
  if s != 1
    tx_k(AT_TM_SV0 + imin(s, 2))
    ret
  end
  n = sv_again(i)
  if n == 0
    tx_k(AT_TM_SV0 + 1)
    ret
  end
  if n == 1
    tx_k(AT_TM_AGAIN1)
    ret
  end
  tx_k(AT_TM_AGAIN)
  tx_n(n)
  tx_k(AT_TM_TIMES)
endfn
; the services in short, for the card
fn sv_short x:i64 y:i64 w:i64 h:i64
  lh = clamp(h / 5, 17, 32)
  for i 0 5
    if (i + 1) * lh <= h + 4
      yy = y + i * lh
      icon(ps_glyph(sv_ps(i)), x, yy, imin(lh, 20), PU_SLATE)
      dk(F_SMALL, x + 32, yy + 1, ps_name(sv_ps(i)), th_ink())
      tx_open()
      sv_say(i)
      tx_end(F_SMALL, x + w - 26, yy + 1, th_muted())
      if sv_state(i) == 1
        ic(52, x + w - 18, yy + 3, 15, pu_ink(PU_GREEN))
      end
      if sv_state(i) == 2
        ic(25, x + w - 18, yy + 3, 15, pu_ink(PU_ROSE))
      end
    end
  end
endfn

fn pg_serv win:i64 x:i64 y:i64 w:i64 h:i64
  bx = x + 24
  bw = w - 48
  dk(F_H2, bx, y + 16, AT_TM_SERV, th_ink())
  tx_open()
  tx_k(AT_TM_SERVSAY)
  tx_at(F_SMALL, bx, y + 52, fit(bw, th_muted()))
  yy = y + 90
  for i 0 5
    r = sv_row(i)
    tm_card(bx, yy, bw, 74)
    icon(ps_glyph(sv_ps(i)), bx + 18, yy + 19, 36, PU_SLATE)
    dk(F_BTN, bx + 70, yy + 14, ps_name(sv_ps(i)), th_ink())
    tx_open()
    tx_k(AT_TM_SD0 + i)
    tx_at(F_SMALL, bx + 70, yy + 38, fit(bw - 420, th_muted()))
    cx = bx + bw - 330
    if bw > 640
      tx_open()
      tx_pc(sv_fact(r, PR_CPU))
      tm_fact2(cx, yy + 14, AT_TM_C0)
      tx_open()
      tx_mem(sv_fact(r, PR_KIB))
      tm_fact2(cx + 100, yy + 14, AT_TM_C0 + 1)
    end
    tx_open()
    sv_say(i)
    col = pu_ink(PU_GREEN)
    if sv_state(i) == 2
      col = pu_ink(PU_ROSE)
    end
    if sv_state(i) == 0
      col = th_muted()
    end
    tx_end(F_SMALL, bx + bw - 18, yy + 26, col)
    tip_area(10 + i, bx, yy, bw, 74)
    yy += 84
  end
  tx_open()
  tx_k(AT_TM_SERVNOTE)
  tx_wrap(F_SMALL, bx, yy + 4, fit(bw, th_muted()), 20 << 32 | 3)
endfn
fn tm_fact2 x:i64 y:i64 k:i64
  tx_at(F_BTN, x, y, fit(96, th_ink()))
  dk(F_SMALL, x, y + 23, k, th_muted())
endfn

; ---------------------------------------------------------------- History: what was written down since the start
; event i as words
fn pv_words i:i64
  k = pvt_get(i, 2)
  kind = pvt_get(i, 3)
  a = pvt_get(i, 4)
  v = pvt_get(i, 5)
  pv_say(k, kind, a, v)
endfn
fn pv_say k:i64 kind:i64 a:i64 v:i64
  if k == PE_MARK
    tx_k(AT_TM_E0 + 10)
    ret
  end
  if k == PE_LATE
    tx_k(AT_TM_E0 + 4)
    tx_n(v)
    tx_k(AT_PN_MS)
    if a >= 0
      tx_k(AT_TM_LATEBY)
      tx_who(kind, a)
    end
    ret
  end
  tx_who(kind, a)
  if k == PE_ENDED
    if v != 0
      tx_k(AT_TM_ECRASH)
      ret
    end
  end
  tx_k(AT_TM_E0 + clamp(k, 0, 10))
endfn
fn pv_hue i:i64 -> i64
  k = pvt_get(i, 2)
  if k == PE_LATE
    ret PU_AMBER
  end
  if k == PE_AGAIN
    ret PU_ROSE
  end
  if k == PE_ENDED
    if pvt_get(i, 5) != 0
      ret PU_ROSE
    end
  end
  if any2(k, PE_AGON, PE_AGOFF) != 0
    ret PU_VIOLET
  end
  ret PU_SLATE
endfn
fn any2 a:i64 b:i64 c:i64 -> i64
  if a == b
    ret 1
  end
  if a == c
    ret 1
  end
  ret 0
endfn
; the newest events, lh apart, from the one at place from; only those worth a look when few is 1
fn pv_list x:i64 y:i64 w:i64 h:i64 fl:i64
  from = fl >> 32
  few = fl & 1
  n = pvt_n()
  yy = y
  seen = 0
  for i 0 n
    show = 1
    if few != 0
      if pv_hue(i) == PU_SLATE
        show = 0
      end
    end
    if show != 0
      if seen >= from
        if yy + 26 <= y + h
          tx_open()
          tx_hm(pf_clock(pvt_get(i, 1)))
          tx_at(F_SMALL, x, yy + 2, fit(60, th_muted()))
          rrect(x + 58, yy + 8, 8, 8, pk(4, pu_bar(pv_hue(i)), 256))
          tx_open()
          pv_words(i)
          tx_at(F_SMALL, x + 78, yy + 2, fit(w - 78, th_ink()))
          yy += 30
        end
      end
      seen += 1
    end
  end
  if yy == y
    k = AT_TM_QUIET
    if pf_have() == 0
      k = AT_TM_NOEVENTS
    end
    tx_open()
    tx_k(k)
    tx_wrap(F_SMALL, x, y, fit(w, th_muted()), 20 << 32 | 3)
  end
endfn

fn pg_hist win:i64 x:i64 y:i64 w:i64 h:i64
  bx = x + 24
  bw = w - 48
  dk(F_H2, bx, y + 16, AT_TM_HIST, th_ink())
  tx_open()
  tx_k(AT_TM_HISTSAY)
  if pf_s(4) > 0
    tx_c(32)
    tx_n(pf_s(4))
    tx_k(AT_TM_LOST)
  end
  tx_at(F_SMALL, bx, y + 52, fit(bw, th_muted()))
  tm_card(bx, y + 86, bw, h - 104)
  room = (h - 104 - 36) / 30
  top = clamp(as_get(win, K_HSCR), 0, imax(pvt_n() - room, 0))
  as_set(win, K_HSCR, top)
  pv_list(bx + 20, y + 104, bw - 40, h - 104 - 36, top << 32)
endfn

; ---------------------------------------------------------------- the Overview: cards on a grid of four columns
; The cards fall upwards: each goes as high as the ones before it let it, and the one that is held has the first choice.
static LYT 1024       ; the places as shown (4 words each: x, y, w, h), which one is placed, and eight layouts to go back to
static LYU 5376
static LYUN 16

fn lat c:i64 k:i64 -> i64
  t = static LYT
  ret t.u64[c * 4 + k]
endfn

fn ly_free c:i64 x:i64 y:i64 -> i64
  t = static LYT
  w = t.u64[c * 4 + 2]
  h = t.u64[c * 4 + 3]
  for d 0 LY_CARDS
    if t.u64[64 + d] != 0
      if x < t.u64[d * 4] + t.u64[d * 4 + 2]
        if t.u64[d * 4] < x + w
          if y < t.u64[d * 4 + 1] + t.u64[d * 4 + 3]
            if t.u64[d * 4 + 1] < y + h
              ret 0
            end
          end
        end
      end
    end
  end
  ret 1
endfn

; the places for cols columns into LYT; held: the card that is in the hand, or -1. The lines used
fn ly_place cols:i64 held:i64 -> i64
  t = static LYT
  for c 0 LY_CARDS
    t.u64[64 + c] = 0
    w = imin(la(c, LY_W), cols)
    t.u64[c * 4 + 2] = w
    t.u64[c * 4 + 3] = la(c, LY_H)
    t.u64[c * 4] = imin(la(c, LY_X), cols - w)
  end
  rows = 0
  for turn 0 LY_CARDS
    ; the next one by line and column; the held one first
    best = 0 - 1
    bv = 100000
    for c 0 LY_CARDS
      if la(c, LY_ON) != 0
        if t.u64[64 + c] == 0
          v = la(c, LY_Y) * 16 + la(c, LY_X) * 2 + 1
          if c == held
            v = 0 - 1
          end
          if v < bv
            bv = v
            best = c
          end
        end
      end
    end
    if best < 0
      break
    end
    y = 0
    if best == held
      y = la(best, LY_Y)
    end
    while y < 60
      if ly_free(best, t.u64[best * 4], y) != 0
        break
      end
      y += 1
    end
    t.u64[best * 4 + 1] = y
    t.u64[64 + best] = 1
    rows = imax(rows, y + t.u64[best * 4 + 3])
  end
  ret rows
endfn
; the places become the kept ones. A card that was held alone in the air falls like the others
fn ly_settle held:i64
  r = ly_place(LY_COLS, held)
  ly_take()
  if held >= 0
    r = ly_place(LY_COLS, 0 - 1)
    ly_take()
  end
endfn
fn ly_take
  for c 0 LY_CARDS
    if la(c, LY_ON) != 0
      la_set(c, LY_X, lat(c, 0))
      la_set(c, LY_Y, lat(c, 1))
    end
  end
endfn

; before a change: the layout as it is, for Undo
fn ly_mark
  u = static LYU
  n = static LYUN
  at = n.u64[0] % 8 * 72
  for i 0 72
    u.u64[at + i] = op_get(OP_LAY + i)
  end
  n.u64[0] = n.u64[0] + 1
  n.u64[1] = imin(n.u64[1] + 1, 8)
endfn
fn ly_undo
  u = static LYU
  n = static LYUN
  if n.u64[1] == 0
    ret
  end
  n.u64[0] = n.u64[0] - 1
  n.u64[1] = n.u64[1] - 1
  at = n.u64[0] % 8 * 72
  for i 0 72
    op_set(OP_LAY + i, u.u64[at + i])
  end
endfn
fn ly_back -> i64
  n = static LYUN
  ret n.u64[1]
endfn

fn cd_ic c:i64 -> i64
  if c == 2
    ret 10
  end
  if c == 3
    ret 50
  end
  if c < 6
    ret me_ic(c)
  end
  if c == 6
    ret 84
  end
  if c == 7
    ret 133
  end
  if c == 8
    ret 24
  end
  if c == 9
    ret 35
  end
  if c == 10
    ret 45
  end
  ret 44
endfn
; the cards 2 and 3 are network and drive; as measurements they are 3 and 2
fn cd_me c:i64 -> i64
  if c == 2
    ret 3
  end
  if c == 3
    ret 2
  end
  ret c
endfn

; card c in its box: a pale one with its number and curve, or a white one with a list
fn cd_draw win:i64 c:i64 x:i64 y:i64 wh:i64
  w = wh >> 16
  h = wh & 65535
  mode = la(c, LY_MODE)
  if c < 6
    m = cd_me(c)
    hu = me_hue(m)
    rrect(x, y, w, h, pk(12, pu_tint(hu), 256))
    ic(cd_ic(c), x + 20, y + 15, 18, pu_ink(hu))
    dk(F_BTN, x + 48, y + 14, AT_TM_CD0 + c, pu_ink(hu))
    if me_has(m) == 0
      dk(F_SMALL, x + 20, y + 48, AT_TM_NOBATT, th_muted())
      ret
    end
    at = y + 40
    if mode != 1
      tx_open()
      me_val(m)
      a = tx_at(F_H2, x + 20, at, fit(w - 40, th_ink()))
      tx_open()
      me_sub(m)
      if w > 360
        tx_at(F_SMALL, x + 30 + a, at + 11, fit(w - a - 48, th_muted()))
      else
        tx_at(F_TINY, x + 20, y + h - 26, fit(w - 40, th_muted()))
        h -= 20
      end
      at += 42
    end
    if mode != 2
      room = y + h - at - 12
      if room > 14
        if m == 1
          mem_bar(x + 20, at + 4, w - 40, 14, y + h)
        else
          if m == 5
            v = clamp(sys_get(SYS_BATT), 0, 100)
            rrect(x + 20, at + 8, w - 40, 14, pk(7, pu_bar(hu), 70))
            rrect(x + 20, at + 8, imax((w - 40) * v / 100, 14), 14, pk(7, pu_bar(hu), 256))
          else
            pf_curve(me_curve(m), 0)
            graph_pf(x + 20, at, (w - 40) << 16 | room, pu_bar(hu), graph_top(me_low(m)))
          end
        end
      end
    end
    ret
  end
  tm_card(x, y, w, h)
  ic(cd_ic(c), x + 20, y + 14, 18, th_muted())
  dk(F_BTN, x + 48, y + 13, AT_TM_CD0 + c, th_ink())
  ix = x + 20
  iy = y + 46
  iw = w - 40
  ih = h - 58
  if c == 6
    n = clamp(ih / 36, 1, 8)
    if pf_ok() == 0
      dk(F_SMALL, ix, iy, AT_TM_NOTMEAS, th_muted())
    else
      tm_top(ix, iy, iw, n << 32 | 36, PR_CPU, PU_GREEN)
    end
  end
  if c == 7
    sv_short(ix, iy, iw, ih)
  end
  if c == 8
    pv_list(ix, iy, iw, ih, 1)
  end
  if c == 9
    ag_short(ix, iy, iw, ih)
  end
  if c == 10
    n = clamp(pf_now(NW_CORES), 1, 32)
    bw = imin((iw + 6) / n, 40)
    for i 0 n
      v = pf_core(i)
      rrect(ix + i * bw, iy, bw - 6, ih, pk(4, th_ink(), 20))
      if v > 0
        bh = imax(ih * v / 1000, 4)
        rrect(ix + i * bw, iy + ih - bh, bw - 6, bh, pk(4, pu_bar(PU_GREEN), 256))
      end
    end
  end
  if c == 11
    rc_short(win, ix, iy, iw, ih)
  end
endfn
fn ag_short x:i64 y:i64 w:i64 h:i64
  if agx_have() == 0
    dk(F_SMALL, x, y, AT_TM_NONE, th_muted())
    ret
  end
  b = static TMN
  n = agx_count()
  for i 0 n
    if (i + 1) * 26 <= h + 4
      l = agx_name(i, b)
      s = slice b 0 l
      dt(F_SMALL, x, y + i * 26, s, th_ink())
      st = agx_state(i)
      v = 0
      if st == 2
        v = 1
      end
      if st == 4
        v = 2
      end
      dkr(F_SMALL, x + w, y + i * 26, AT_TM_AG0 + v, th_muted())
    end
  end
endfn

; where card c is on the page, packed: x << 48 | y << 32 | w << 16 | h, from the left top of the grid
fn cd_box c:i64 gw:i64 cols:i64 rh:i64 top:i64 -> i64
  cw0 = (gw - (cols - 1) * 14) / cols
  x = lat(c, 0) * (cw0 + 14)
  y = (lat(c, 1) - top) * (rh + 14)
  w = lat(c, 2) * (cw0 + 14) - 14
  h = lat(c, 3) * (rh + 14) - 14
  ret x << 48 | (y & 0xffff) << 32 | w << 16 | h
endfn

fn ov_state -> i64
  if pf_ok() == 0
    ret AT_TM_UNMEAS
  end
  if pf_now(NW_BUSY) >= 850
    ret AT_TM_BUSY
  end
  if pf_now(NW_MEM) > 0
    if pf_now(NW_TAKEN) * 10 / pf_now(NW_MEM) >= 9
      ret AT_TM_MEMFULL
    end
  end
  ret AT_TM_HEALTHY
endfn

static OVG 64         ; the grid while it was last drawn: x, y, width, columns, line height, first line, lines
fn pg_over win:i64 x:i64 y:i64 w:i64 h:i64
  g = static OVG
  bx = x + 24
  bw = w - 48
  ed = as_get(win, K_EDIT)
  dk(F_H2, bx, y + 16, AT_TM_OVER0, th_ink())
  cols = LY_COLS
  if w < 780
    cols = 2
    ed = 0
  end
  if ed != 0
    dk(F_SMALL, bx, y + 54, AT_TM_EDSAY, th_muted())
    bw -= 262
  else
    k = ov_state()
    hu = PU_GREEN
    if k != AT_TM_HEALTHY
      hu = PU_AMBER
    end
    tm_pill(bx, y + 52, k, hu)
    if cols == 4
      btni(440, bx + bw - 130, y + 24, 130, 28 << 16 | AT_TM_EDIT)
    end
  end
  gy = y + 94
  gh = h - 94 - 18
  if ed != 0
    gh -= 62
  end
  held = 0 - 1
  if as_get(win, K_DRAG) != 0
    held = as_get(win, K_CARD) - 1
  end
  rows = ly_place(cols, held)
  rh = clamp((gh - (rows - 1) * 14) / imax(rows, 1), 142, 190)
  fits = imax((gh + 14) / (rh + 14), 1)
  top = clamp(as_get(win, K_OSCR), 0, imax(rows - fits, 0))
  as_set(win, K_OSCR, top)
  g.u64[0] = bx
  g.u64[1] = gy
  g.u64[2] = bw
  g.u64[3] = cols
  g.u64[4] = rh
  g.u64[5] = top
  g.u64[6] = rows
  if rows > fits
    th = imax(gh * fits / rows, 24)
    rrect(bx + bw + 8, gy + (gh - th) * top / (rows - fits), 4, th, pk(2, th_muted(), 130))
  end
  for c 0 LY_CARDS
    if la(c, LY_ON) != 0
      if lat(c, 1) >= top
        b = cd_box(c, bw, cols, rh, top)
        cy = gy + (b >> 32 & 0xffff)
        if cy + (b & 0xffff) <= gy + gh + 2
          cx = bx + (b >> 48)
          if c == held
            ; the place it would take
            rrect(cx, cy, b >> 16 & 0xffff, b & 0xffff, pk(12, th_acc(), 40))
          else
            cd_draw(win, c, cx, cy, b & 0xffffffff)
            if ed != 0
              cd_edit(win, c, cx, cy, b & 0xffffffff)
            else
              if c < 11
                hit(480 + c, cx, cy, b >> 16 & 0xffff, b & 0xffff)
              end
            end
          end
        end
      end
    end
  end
  if ed != 0
    ov_shelf(win, bx + bw + 20, y + 20, 242, h - 38)
    ov_tools(win, bx, y + h - 62, bw)
    if held >= 0
      ov_held(win, held, cd_wh(held))
    end
  end
endfn
; the size of card c as last placed
fn cd_wh c:i64 -> i64
  g = static OVG
  ret cd_box(c, g.u64[2], g.u64[3], g.u64[4], g.u64[5]) & 0xffffffff
endfn
; the card that is in the hand, under the pointer
fn ov_held win:i64 c:i64 wh:i64
  g = static OVG
  if as_get(win, K_DRAG) == 2
    b = cd_box(c, g.u64[2], g.u64[3], g.u64[4], g.u64[5])
    cd_draw(win, c, g.u64[0] + (b >> 48), g.u64[1] + (b >> 32 & 0xffff), wh)
    cd_edit(win, c, g.u64[0] + (b >> 48), g.u64[1] + (b >> 32 & 0xffff), wh)
    ret
  end
  x = as_get(win, K_MX) - as_get(win, K_OX)
  y = as_get(win, K_MY) - as_get(win, K_OY)
  rrect(x + 3, y + 8, wh >> 16, wh & 65535, pk(14, 0x30121a, 60))
  cd_draw(win, c, x, y, wh)
  ; the held pointer is followed all over the window
  drag_area(460 + c, x, y, wh >> 16, wh & 65535)
endfn
; while it is being changed: an edge, a place to hold, a corner to pull
fn cd_edit win:i64 c:i64 x:i64 y:i64 wh:i64
  w = wh >> 16
  h = wh & 65535
  if as_get(win, K_CARD) == c + 1
    col = th_acc_text()
    rrect(x, y, w, 2, pk(1, col, 256))
    rrect(x, y + h - 2, w, 2, pk(1, col, 256))
    rrect(x, y, 2, h, pk(1, col, 256))
    rrect(x + w - 2, y, 2, h, pk(1, col, 256))
  end
  drag_area(460 + c, x, y, w, h)
  rrect(x + w - 15, y + h - 15, 18, 18, pk(9, th_acc_text(), 256))
  rrect(x + w - 13, y + h - 13, 14, 14, pk(7, th_card(), 256))
  drag_area(500 + c, x + w - 32, y + h - 32, 36, 36)
endfn
; every card with a switch, and what the chosen one shows
fn ov_shelf win:i64 x:i64 y:i64 w:i64 h:i64
  tm_card(x, y, w, h)
  dk(F_BTN, x + 18, y + 14, AT_TM_CARDS, th_ink())
  dk(F_SMALL, x + 18, y + 36, AT_TM_CARDSAY, th_muted())
  lh = clamp((h - 170) / LY_CARDS, 33, 42)
  for c 0 LY_CARDS
    yy = y + 64 + c * lh
    if yy + lh < y + h - 84
      ic(cd_ic(c), x + 18, yy + 7, 18, th_muted())
      dk(F_BODY, x + 46, yy + 5, AT_TM_CD0 + c, th_ink())
      toggle(640 + c, x + w - 62, yy + 3, la(c, LY_ON))
    end
  end
  c = as_get(win, K_CARD) - 1
  if c >= 0
    if c < 6
      tx_open()
      tx_k(AT_TM_CD0 + c)
      tx_k(AT_TM_SHOWS)
      tx_at(F_SMALL, x + 18, y + h - 78, fit(w - 36, th_ink()))
      segs(447, x + 15, y + h - 52, 3 << 32 | 71, AT_TM_SH0 << 8 | la(c, LY_MODE))
    end
  end
endfn
fn ov_tools win:i64 x:i64 y:i64 w:i64
  ; Undo, Put back | Smaller, Larger, Hide | Done
  xx = x
  btni(442, xx, y, 96, 56 << 16 | AT_TM_UNDO)
  if ly_back() == 0
    ux_off(xx, y, 96, 36, T_W_NOUNDO)
  end
  btni(443, xx + 104, y, 118, 51 << 16 | AT_TM_PUTBACK)
  xx += 250
  btnv(444, xx, y, 44, 58)
  btnv(445, xx + 52, y, 44, 83)
  btni(446, xx + 104, y, 92, 54 << 16 | AT_TM_HIDE)
  if as_get(win, K_CARD) == 0
    ux_off(xx, y, 196, 36, T_W_NOSEL)
  end
  hot_set(1)
  btni(441, x + w - 110, y, 110, 52 << 16 | AT_TM_DONE)
endfn

; a card pulled or its corner: phase 1 taken, 2 moved, 3 let go
fn tv_drag win:i64 id:i64 ph:i64 x:i64 y:i64
  g = static OVG
  corner = 0
  c = id - 460
  if id >= 500
    corner = 1
    c = id - 500
  end
  if c u>= LY_CARDS
    ret
  end
  as_set(win, K_MX, x)
  as_set(win, K_MY, y)
  cw0 = (g.u64[2] - (g.u64[3] - 1) * 14) / imax(g.u64[3], 1) + 14
  lh = g.u64[4] + 14
  if ph == 1
    as_set(win, K_CARD, c + 1)
    b = cd_box(c, g.u64[2], g.u64[3], g.u64[4], g.u64[5])
    as_set(win, K_OX, x - g.u64[0] - (b >> 48))
    as_set(win, K_OY, y - g.u64[1] - (b >> 32 & 0xffff))
    ret
  end
  if as_get(win, K_CARD) != c + 1
    ret
  end
  if ph == 2
    if as_get(win, K_DRAG) == 0
      ly_mark()
      as_set(win, K_DRAG, 1 + corner)
    end
    if corner != 0
      ; the edge follows the pointer, a column and a line at a time
      w = (x - g.u64[0] + cw0 / 2) / cw0 - la(c, LY_X)
      h = (y - g.u64[1] + lh / 2) / lh + g.u64[5] - la(c, LY_Y)
      la_set(c, LY_W, clamp(w, 1, LY_COLS - la(c, LY_X)))
      la_set(c, LY_H, clamp(h, 1, 3))
    else
      px = imax(x - as_get(win, K_OX) - g.u64[0] + cw0 / 2, 0) / cw0
      py = imax(y - as_get(win, K_OY) - g.u64[1] + lh / 2, 0) / lh + g.u64[5]
      la_set(c, LY_X, clamp(px, 0, LY_COLS - la(c, LY_W)))
      la_set(c, LY_Y, clamp(py, 0, imax(g.u64[6], 1)))
    end
    ret
  end
  if as_get(win, K_DRAG) != 0
    as_set(win, K_DRAG, 0)
    ly_settle(c)
    op_save()
  end
endfn

; the chosen card one step larger or smaller: wider first, then higher
fn ly_grow c:i64 d:i64
  w = la(c, LY_W)
  h = la(c, LY_H)
  if d > 0
    if w < LY_COLS
      w += 1
    else
      h = imin(h + 1, 3)
    end
  else
    if h > 1
      h -= 1
    else
      w = imax(w - 1, 1)
    end
  end
  la_set(c, LY_W, w)
  la_set(c, LY_H, h)
  la_set(c, LY_X, imin(la(c, LY_X), LY_COLS - w))
endfn

fn tv_click win:i64 hit:i64
  c = as_get(win, K_CARD) - 1
  if hit == 440
    as_set(win, K_EDIT, 1)
    as_set(win, K_CARD, 0)
    n = static LYUN
    n.u64[1] = 0
    ret
  end
  if hit == 441
    as_set(win, K_EDIT, 0)
    ret
  end
  if hit >= 480
    if hit < 492
      ov_open(win, hit - 480)
      ret
    end
  end
  if as_get(win, K_EDIT) == 0
    ret
  end
  if hit == 442
    ly_undo()
    op_save()
    ret
  end
  if hit == 443
    ly_mark()
    ly_first()
    as_set(win, K_CARD, 0)
    op_save()
    ret
  end
  if hit >= 640
    if hit < 652
      ly_mark()
      c = hit - 640
      la_set(c, LY_ON, 1 - la(c, LY_ON))
      if la(c, LY_ON) != 0
        la_set(c, LY_Y, 40)
        as_set(win, K_CARD, c + 1)
      end
      ly_settle(0 - 1)
      op_save()
    end
    ret
  end
  if c < 0
    ret
  end
  if hit >= 444
    if hit <= 449
      ly_mark()
      if hit == 444
        ly_grow(c, 0 - 1)
      end
      if hit == 445
        ly_grow(c, 1)
      end
      if hit == 446
        la_set(c, LY_ON, 0)
        as_set(win, K_CARD, 0)
      end
      if hit >= 447
        la_set(c, LY_MODE, hit - 447)
      end
      ly_settle(0 - 1)
      op_save()
    end
  end
endfn
; a card pressed: the page that says more about it
fn ov_open win:i64 c:i64
  p = 1
  if c < 6
    as_set(win, K_MET, cd_me(c))
  end
  if c == 6
    p = 0
  end
  if c == 7
    p = 5
  end
  if c == 8
    p = 6
  end
  if c == 9
    p = 2
  end
  if c == 10
    as_set(win, K_MET, 0)
  end
  as_set(win, K_TAB, p)
endfn
; the arrows move the chosen card, for who does not pull
fn tv_key win:i64 c:i64 mods:i64
  if c == 212
    as_set(win, K_OSCR, imax(as_get(win, K_OSCR) - 1, 0))
    ret
  end
  if c == 213
    as_set(win, K_OSCR, as_get(win, K_OSCR) + 1)
    ret
  end
  if as_get(win, K_EDIT) == 0
    ret
  end
  k = as_get(win, K_CARD) - 1
  if c == 27
    as_set(win, K_EDIT, 0)
    ret
  end
  if k < 0
    ret
  end
  if c >= 200
    if c <= 203
      ly_mark()
      x = la(k, LY_X)
      y = la(k, LY_Y)
      if c == 200
        x -= 1
      end
      if c == 201
        x += 1
      end
      if c == 202
        y -= 1
      end
      if c == 203
        y += la(k, LY_H)
      end
      la_set(k, LY_X, clamp(x, 0, LY_COLS - la(k, LY_W)))
      la_set(k, LY_Y, clamp(y, 0, 40))
      ly_settle(k)
      op_save()
    end
  end
  if c == 127
    tv_click(win, 446)
  end
endfn
