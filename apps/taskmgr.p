; apps/taskmgr.p: Task Manager. Processes tab: every open window with its app, the pixels it painted in its last frame
; ("Paint", counted by the SDK's rrect), the memory its state buffers hold, and its state; select one and End task closes
; it. Performance tab: paint load over the last minute, window count, uptime and the RAM file system.
const K_TAB 0
const K_SEL 1
const K_N 2
const K_LAST 3
; the Circuits tab: the job picked in the list, the length of the request being typed, what the last try to start one answered
const K_CSEL 4
const K_QN 5
const K_CMSG 6
; a message for the online AI service that waits for Allow: where the page shown starts and where it ends
const K_BOFF 7
const K_BEND 8
; 1 once the window has turned to the tab the waiting message is on
const K_BSEEN 9
static TMQ 128
static TMH 512
static TMT 64
static TMR 16
static TMN 64
static TMB 2048

fn task_init win:i64
  for k 0 10
    as_set(win, k, 0)
  end
endfn

; bytes of state an app window keeps in RAM (the sizes of its static buffers, per window)
fn app_mem a:i64 win:i64 -> i64
  if a == A_EDIT
    ret 16384 + 200
  end
  if a == A_TERM
    ret TROWS * TERM_STRIDE + 1536 + 128
  end
  if a == A_FILES
    ret 1280 + 256
  end
  if a == A_IMG
    ret as_get(win, I_W) * as_get(win, I_H) * 4 + 128
  end
  if a == A_CALC
    ret 640
  end
  if a == A_TASK
    ret 1024
  end
  ret 512
endfn

fn task_total_paint -> i64
  t = 0
  for i 1 WMAXW
    if wget(i, W_USED) != 0
      t += as_get(i, 126)
    end
  end
  ret t
endfn

; one sample every 6 ticks into the ring (60 samples = about 12 s at 30 fps)
fn task_tick win:i64
  if bridge_state() == 1
    if as_get(win, K_BSEEN) == 0
      as_set(win, K_BSEEN, 1)
      as_set(win, K_BOFF, 0)
      as_set(win, K_TAB, 3)
    end
  else
    as_set(win, K_BSEEN, 0)
  end
  n = as_get(win, K_N)
  if gget(G_TICK) % 6 != 0
    ret
  end
  h = static TMH
  h.u64[n % 60] = task_total_paint()
  as_set(win, K_N, n + 1)
endfn

fn task_click win:i64 hit:i64 x:i64 y:i64
  if hit == 1
    as_set(win, K_TAB, 0)
  end
  if hit == 2
    as_set(win, K_TAB, 1)
  end
  if hit == 4
    as_set(win, K_TAB, 2)
  end
  if hit == 7
    as_set(win, K_TAB, 3)
  end
  if hit == 5
    agx_approve(1)
  end
  if hit == 6
    agx_approve(0)
  end
  if hit >= 14
    if hit <= 16
      tc_bclick(win, hit)
    end
  end
  if hit >= 8
    if hit <= 13
      task_cclick(win, hit)
      ret
    end
  end
  if hit >= 300
    if hit < 316
      as_set(win, K_CSEL, hit - 300)
      as_set(win, K_CMSG, 0)
    end
    ret
  end
  if hit >= 200
    agx_ask_default(hit - 200)
    ret
  end
  if hit == 3
    id = as_get(win, K_SEL)
    if id > 0
      if wget(id, W_USED) != 0
        wm_close(id)
      end
    end
  end
  if hit >= 100
    if hit < 200
      as_set(win, K_SEL, hit - 100)
    end
  end
endfn

fn task_key win:i64 c:i64 mods:i64
  if c == 9
    as_set(win, K_TAB, (as_get(win, K_TAB) + 1) % 4)
    ret
  end
  if as_get(win, K_TAB) == 3
    task_ckey(win, c, mods)
    ret
  end
  if as_get(win, K_TAB) == 2
    ; Agents tab: 1..5 run an agent, A allows and D denies the question that waits
    if c >= 49
      if c <= 53
        agx_ask_default(c - 49)
      end
    end
    if c == 97
      agx_approve(1)
    end
    if c == 100
      agx_approve(0)
    end
    ret
  end
  if c == 202
    task_step(win, 0 - 1)
  end
  if c == 203
    task_step(win, 1)
  end
  if c == 127
    task_click(win, 3, 0, 0)
  end
endfn

fn task_step win:i64 d:i64
  id = as_get(win, K_SEL)
  for k 1 WMAXW
    j = id + d * k
    if j > 0
      if j < WMAXW
        if wget(j, W_USED) != 0
          as_set(win, K_SEL, j)
          ret
        end
      end
    end
  end
endfn

fn task_draw win:i64 x:i64 y:i64 w:i64 h:i64
  appcard(x, y, w, h)
  ink = th_ink()
  mut = th_muted()
  top = y + TITLEH + 12
  tab = as_get(win, K_TAB)
  bx = x + 24
  track(bx, top, 546, 36, 9)
  if tab == 0
    seg_pill(bx, top, bx, 138)
  end
  if tab == 1
    seg_pill(bx, top, bx + 138, 150)
  end
  if tab == 2
    seg_pill(bx, top, bx + 288, 128)
  end
  if tab == 3
    seg_pill(bx, top, bx + 416, 130)
  end
  seg(1, bx, top, 138, AT_TM_PROC << 1 | sel_flag(tab, 0))
  seg(2, bx + 138, top, 150, AT_TM_PERF << 1 | sel_flag(tab, 1))
  seg(4, bx + 288, top, 128, AT_TM_AGENTS << 1 | sel_flag(tab, 2))
  seg(7, bx + 416, top, 130, AT_TM_CIRCUITS << 1 | sel_flag(tab, 3))
  if tab == 0
    task_procs(win, x, y, w, h)
  end
  if tab == 1
    task_perf(win, x, y, w, h)
  end
  if tab == 2
    task_agents(win, x, y, w, h)
  end
  if tab == 3
    task_circuits(win, x, y, w, h)
  end
endfn

fn task_procs win:i64 x:i64 y:i64 w:i64 h:i64
  ink = th_ink()
  mut = th_muted()
  top = y + TITLEH + 12
  bx = x + 24
  tw = w - 48
  hy = top + 52
  dk(F_SMALL, bx + 44, hy, AT_TM_NAME, mut)
  dk(F_SMALL, bx + tw - 430, hy, AT_TM_WIN, mut)
  dk(F_SMALL, bx + tw - 350, hy, AT_TM_PAINT, mut)
  dk(F_SMALL, bx + tw - 230, hy, AT_TM_MEM, mut)
  dk(F_SMALL, bx + tw - 110, hy, AT_TM_STATE, mut)
  sep(bx, hy + 26, tw)
  tip_area(1, bx, hy - 4, tw, 28)
  btn(3, x + w - 24 - 130, top, 130, AT_TM_END)
  nm = static TMT
  sel = as_get(win, K_SEL)
  if sel > 0
    if wget(sel, W_USED) == 0
      sel = 0
    end
  end
  if sel <= 0
    ux_off(x + w - 24 - 130, top, 130, 36, T_W_NOTASK)
  end
  ry = hy + 34
  n = 0
  for i 1 WMAXW
    if wget(i, W_USED) != 0
      a = wget(i, W_APP)
      selflag = 0
      if i == sel
        selflag = 1
      end
      row_bg(bx - 6, ry, tw + 12, 36, selflag)
      nn = app_name(a, nm)
      ns = slice nm 0 nn
      app_tile(a, bx, ry + 6, 24)
      dt(F_BODY, bx + 44, ry + 6, ns, ink)
      dnum(F_BODY, bx + tw - 430, ry + 6, i, mut)
      pnt = as_get(i, 126)
      pa = dmpx(F_BODY, bx + tw - 350, ry + 6, pnt, mut)
      mem = app_mem(a, i)
      mb = dnum(F_BODY, bx + tw - 230, ry + 6, (mem + 1023) / 1024, mut)
      dk(F_BODY, bx + tw - 230 + mb, ry + 6, AT_TM_KB, mut)
      ks = AT_TM_RUNNING
      if wget(i, W_MIN) != 0
        ks = AT_TM_MINIMISED
      end
      dk(F_BODY, bx + tw - 110, ry + 6, ks, mut)
      hit(100 + i, bx - 6, ry, tw + 12, 36)
      ry += 38
      n += 1
    end
  end
  ; footer
  fy = y + h - 64
  sep(bx, fy - 8, tw)
  a = dnum(F_SMALL, bx, fy, n, mut)
  k2 = AT_TM_APPS
  if n == 1
    k2 = AT_TM_APP
  end
  dk(F_SMALL, bx + a, fy, k2, mut)
  dk(F_SMALL, bx, fy + 22, AT_TM_NOTE, mut)
endfn

; paint pixels as "1.3 Mpx": returns the width
fn dmpx f:i64 x:i64 y:i64 px:i64 col:i64 -> i64
  b = static TMR
  v = px / 10000
  n = uw_utoa(b, 0, v / 100)
  b[n] = 46
  b[n + 1] = 48 + v / 10 % 10
  b[n + 2] = 48 + v % 10
  n3 = n + 3
  s = slice b 0 n3
  w2 = dt(f, x, y, s, col)
  ret w2
endfn

fn task_perf win:i64 x:i64 y:i64 w:i64 h:i64
  ink = th_ink()
  mut = th_muted()
  top = y + TITLEH + 12
  bx = x + 24
  tw = w - 48
  ; paint load chart
  dk(F_ROWT, bx, top + 52, AT_TM_PAINTL, ink)
  cy = top + 92
  ch = 150
  rrect(bx, cy, tw, ch, pk(8, th_ink(), 12))
  tip_area(2, bx, cy - 40, tw, ch + 40)
  tip_area(5, bx, cy + ch + 24, 220, 70)
  tip_area(6, bx + 230, cy + ch + 24, 220, 70)
  tip_area(7, bx + 460, cy + ch + 24, 170, 70)
  tip_area(8, bx + 640, cy + ch + 24, 170, 70)
  hist = static TMH
  n = as_get(win, K_N)
  bw = (tw - 20) / 60
  mx = 1
  for i 0 60
    mx = imax(mx, hist.u64[i])
  end
  mx = imax(mx, 400000)
  cnt = imin(n, 60)
  for i 0 cnt
    idx = n - cnt + i
    v = hist.u64[idx % 60]
    bh = v * (ch - 20) / mx
    sl = 60 - cnt + i
    rrect(bx + 10 + sl * bw, cy + ch - 10 - bh, bw - 1, imax(bh, 1), pk(2, pu_bar(PU_GREEN), 256))
  end
  tot = task_total_paint()
  s1 = static TMR
  dmpx(F_SMALL, bx + tw - 110, cy + 8, tot, mut)
  ; counters
  ky = cy + ch + 28
  dk(F_BODY, bx, ky, AT_TM_WINS, mut)
  nw = 0
  for i 1 WMAXW
    if wget(i, W_USED) != 0
      nw += 1
    end
  end
  dnum(F_ROWT, bx, ky + 26, nw, ink)
  dk(F_BODY, bx + 230, ky, AT_TM_UP, mut)
  secs = tick_real() * 33 / 1000
  a = dnum(F_ROWT, bx + 230, ky + 26, secs, ink)
  dk(F_ROWT, bx + 230 + a + 4, ky + 26, AT_TM_SEC, mut)
  dk(F_BODY, bx + 460, ky, AT_TM_FILES, mut)
  dnum(F_ROWT, bx + 460, ky + 26, vfs_files(), ink)
  dk(F_BODY, bx + 640, ky, AT_TM_DRIVE, mut)
  kb = vfs_used() / 1024
  b2 = dnum(F_ROWT, bx + 640, ky + 26, kb, ink)
  dk(F_ROWT, bx + 640 + b2 + 4, ky + 26, AT_TM_KB, mut)
  bar(bx + 640, ky + 62, 150, imax(vfs_used() * 100 / VARENA, 2), pu_bar(PU_AMBER))
endfn

; Agents tab: the Bedrock specialists (ai/agent*.p, shell/agentui.p). One row each, a Run button that gives the agent its standing
; request: the language model chooses the tool for it, and the fixed steps run when there is no model or its answer names no tool. Then the question of a tool that needs the user, the last report, and the ledger's hash chain
fn task_agents win:i64 x:i64 y:i64 w:i64 h:i64
  ink = th_ink()
  mut = th_muted()
  top = y + TITLEH + 12
  bx = x + 24
  tw = w - 48
  if agx_have() == 0
    dk(F_BODY, bx, top + 64, AT_AG_NOBUILD, mut)
    ret
  end
  n = agx_count()
  nb = static TMN
  for i 0 n
    ry = top + 52 + i * 46
    rrect(bx, ry, tw, 40, pk(8, th_ink(), 10))
    nl = agx_name(i, nb)
    sn = slice nb 0 nl
    dt(F_ROWT, bx + 14, ry + 8, sn, ink)
    st = agx_state(i)
    k = AT_AG_ASLEEP
    if st == 2
      k = AT_AG_AWAKE
    end
    if st == 4
      k = AT_AG_ASKING
    end
    if agx_thinking() == i + 1
      k = AT_AG_THINKING
    end
    dk(F_SMALL, bx + 200, ry + 12, k, mut)
    dk(F_SMALL, bx + 360, ry + 12, AT_AG_LEVEL, mut)
    dnum(F_SMALL, bx + 408, ry + 12, agx_mandate(i), mut)
    a2 = dnum(F_SMALL, bx + 470, ry + 12, agx_done(i), mut)
    dk(F_SMALL, bx + 476 + a2, ry + 12, AT_AG_DONE, mut)
    btn(200 + i, bx + tw - 110, ry + 4, 100, AT_AG_RUN)
  end
  yy = top + 52 + n * 46 + 6
  if agx_pending() != 0
    rrect(bx, yy, tw, 44, pk(8, pu_tint(PU_AMBER), 256))
    dk(F_BODY, bx + 14, yy + 12, AT_AG_ASKING, ink)
    btn(5, bx + tw - 230, yy + 4, 100, AT_AG_ALLOW)
    btn(6, bx + tw - 120, yy + 4, 100, AT_AG_DENY)
    yy += 52
  end
  dk(F_SMALL, bx, yy, AT_AG_REPORT, mut)
  tip_area(3, bx, yy - 4, tw, 180)
  yy += 22
  ; who chose the tools of the last task: the model (with the tool it named), or the fixed steps and why
  how = agx_how()
  if how == 1
    a5 = dk(F_SMALL, bx, yy, AT_AG_BY_MODEL, mut)
    cl = agx_chosen(nb)
    cs = slice nb 0 cl
    a6 = dt(F_SMALL, bx + a5 + 6, yy, cs, ink)
    dnum(F_SMALL, bx + a5 + a6 + 12, yy, agx_chosen_arg(), ink)
    yy += 20
  end
  if how == 2
    dk(F_SMALL, bx, yy, AT_AG_BY_SCRIPT, mut)
    yy += 20
  end
  if how == 3
    dk(F_SMALL, bx, yy, AT_AG_BY_FALLBACK, mut)
    yy += 20
  end
  rb = static TMB
  rl = agx_report(rb, 2000)
  if rl == 0
    dk(F_SMALL, bx, yy, AT_AG_HINT, mut)
  end
  ls = 0
  lines = 0
  rl1 = rl + 1
  for j 0 rl1
    c = 10
    if j < rl
      c = rb[j]
    end
    if c == 10
      ln = j - ls
      if ln > 110
        ln = 110
      end
      if ln > 0
        if lines < 8
          sl = slice rb ls ln
          dt(F_SMALL, bx, yy + lines * 18, sl, ink)
          lines += 1
        end
      end
      ls = j + 1
    end
  end
  fy = y + h - 34
  dk(F_SMALL, bx, fy, AT_AG_LEDGER, mut)
  a3 = dnum(F_SMALL, bx + 130, fy, agx_ledger(), ink)
  v = agx_verify()
  if v == 0
    dk(F_SMALL, bx + 130 + a3 + 12, fy, AT_AG_CHAIN_OK, mut)
  else
    a4 = dk(F_SMALL, bx + 130 + a3 + 12, fy, AT_AG_CHAIN_BAD, mut)
    dnum(F_SMALL, bx + 130 + a3 + 20 + a4, fy, v, ink)
  end
  ; how many tasks each brain has chosen the tools for since start
  cx = bx + tw - 330
  a7 = dk(F_SMALL, cx, fy, AT_AG_COUNTS, mut)
  a8 = dnum(F_SMALL, cx + a7 + 6, fy, agx_by_model(), ink)
  a9 = dk(F_SMALL, cx + a7 + a8 + 14, fy, AT_AG_COUNTS2, mut)
  dnum(F_SMALL, cx + a7 + a8 + a9 + 20, fy, agx_by_script(), ink)
endfn

; ---------------------------------------------------------------- the Circuits tab (roadmap C.1 and C.3)
; A job of the agents is a circuit: a fixed path of steps. The tab takes a request in words (the Coordinator's rules place it,
; or ask which job was meant), lists the jobs, and draws the picked or running one as a diagram with the step it is at lit.

; 1 while a job runs or waits
fn tc_busy -> i64
  st = agc_state()
  if st >= 1
    if st <= 3
      ret 1
    end
  end
  ret 0
endfn

; send what is typed to the Coordinator; the job it chose becomes the one shown
fn tc_send win:i64
  n = as_get(win, K_QN)
  if n == 0
    ret
  end
  q = static TMQ
  s = slice q 0 n
  r = agc_ask(s)
  as_set(win, K_QN, 0)
  as_set(win, K_CMSG, 0)
  if r > 0
    as_set(win, K_CSEL, r - 1)
  end
  if r < 0
    as_set(win, K_CMSG, 1)
  end
endfn

fn tc_start win:i64
  r = agc_start(as_get(win, K_CSEL))
  as_set(win, K_CMSG, 0)
  if r != 0
    as_set(win, K_CMSG, 1)
  end
endfn

; the user's answer to "which job did you mean": which 0 the nearest, 1 the second, 2 none
fn tc_pick win:i64 which:i64
  c = 0 - 1
  if which == 0
    c = agc_best()
  end
  if which == 1
    c = agc_second()
  end
  r = agc_pick1(c + 1)
  as_set(win, K_CMSG, 0)
  if c >= 0
    as_set(win, K_CSEL, c)
    if r != 0
      as_set(win, K_CMSG, 1)
    end
  end
endfn

; A message for the online AI service waits (ai/bridge.p): 14 Allow, which counts only when its last page is the one shown,
; 15 Deny, 16 the next page
fn tc_bclick win:i64 hit:i64
  if bridge_state() != 1
    ret
  end
  if hit == 14
    if as_get(win, K_BEND) >= bridge_text_len()
      bridge_decide(1)
      as_set(win, K_BOFF, 0)
    end
  end
  if hit == 15
    bridge_decide(0)
    as_set(win, K_BOFF, 0)
  end
  if hit == 16
    e = as_get(win, K_BEND)
    if e >= bridge_text_len()
      e = 0
    end
    as_set(win, K_BOFF, e)
  end
endfn

; the words an online service gave for this job, above the job's report, broken between words; the height they take. Two
; lines are left for the report
fn tc_words bx:i64 y0:i64 room:i64 -> i64
  rb = static TMB
  ws = slice rb 0 1000
  n = bridge_words(ws)
  if n == 0
    ret 0
  end
  if room < 4
    ret 0
  end
  dk(F_SMALL, bx, y0, AT_CI_BR_WORDS, th_muted())
  lines = 1
  ls = 0
  while ls < n
    if lines >= room - 2
      break
    end
    e = imin(ls + 110, n)
    if e < n
      k = e
      while k > ls + 40
        if rb[k] == 32
          break
        end
        k -= 1
      end
      if rb[k] == 32
        e = k
      end
    end
    ln = e - ls
    sl = slice rb ls ln
    dt(F_SMALL, bx, y0 + lines * 18, sl, th_ink())
    lines += 1
    ls = e
    if ls < n
      if rb[ls] == 32
        ls += 1
      end
    end
  end
  ret lines * 18 + 6
endfn

; the message, every sign of it, in pages of as many lines as fit; Allow stands under its last page only
fn tc_bridge win:i64 bx:i64 y2:i64 tw:i64 fy:i64
  nb = static TMN
  rb = static TMB
  amb = pu_ink(PU_AMBER)
  rrect(bx, y2, tw, 44, pk(8, pu_tint(PU_AMBER), 256))
  a1 = dk(F_BODY, bx + 14, y2 + 12, AT_CI_BR_ASK, amb)
  hs = slice nb 0 64
  hl = bridge_host(bridge_service(), hs)
  hs2 = slice nb 0 hl
  dt(F_BODY, bx + 22 + a1, y2 + 12, hs2, amb)
  off = as_get(win, K_BOFF)
  total = bridge_text_len()
  rs = slice rb 0 1400
  rn = bridge_text(rs, 1400, off)
  y0 = y2 + 56
  room = (fy - y0 - 4) / 18
  lines = 0
  ls = 0
  while ls < rn
    if lines >= room
      break
    end
    e = ls
    while e < rn
      if rb[e] == 10
        break
      end
      if e - ls >= 110
        break
      end
      e += 1
    end
    ln = e - ls
    if ln > 0
      sl = slice rb ls ln
      dt(F_SMALL, bx, y0 + lines * 18, sl, th_ink())
    end
    lines += 1
    ls = e
    if ls < rn
      if rb[ls] == 10
        ls += 1
      end
    end
  end
  as_set(win, K_BEND, off + ls)
  if off + ls >= total
    btn(14, bx + tw - 230, y2 + 4, 100, AT_AG_ALLOW)
    dk(F_SMALL, bx, fy, AT_CI_BR_KEYS, th_muted())
  else
    btn(16, bx + tw - 230, y2 + 4, 100, AT_CI_BR_MORE)
    dk(F_SMALL, bx, fy, AT_CI_BR_PAGE, th_muted())
  end
  btn(15, bx + tw - 120, y2 + 4, 100, AT_AG_DENY)
endfn

fn task_cclick win:i64 hit:i64
  if hit == 8
    tc_send(win)
  end
  if hit == 9
    tc_start(win)
  end
  if hit == 10
    agc_stop()
  end
  if hit >= 11
    tc_pick(win, hit - 11)
  end
endfn

; keys: a question that waits takes A and D; the Coordinator's question 1, 2 and 0; otherwise the keys type the request,
; Enter sends it (or, with nothing typed, starts the job picked in the list), the arrows pick a job, Esc stops the job that runs
fn task_ckey win:i64 c:i64 mods:i64
  if bridge_state() == 1
    ; Allow takes Ctrl and Enter: what it sends cannot be taken back, and a letter may still be meant for the field above
    if c == 13
      if mods == 4
        tc_bclick(win, 14)
      end
    end
    if c == 100
      tc_bclick(win, 15)
    end
    if c == 32
      tc_bclick(win, 16)
    end
    ret
  end
  if agx_pending() != 0
    if c == 97
      agx_approve(1)
    end
    if c == 100
      agx_approve(0)
    end
    ret
  end
  if agc_asked() != 0
    if c == 49
      tc_pick(win, 0)
    end
    if c == 50
      tc_pick(win, 1)
    end
    if c == 48
      tc_pick(win, 2)
    end
    if c == 27
      tc_pick(win, 2)
    end
    ret
  end
  n = as_get(win, K_QN)
  if c == 13
    if n > 0
      tc_send(win)
    else
      tc_start(win)
    end
    ret
  end
  if c == 27
    if tc_busy() != 0
      agc_stop()
    else
      as_set(win, K_QN, 0)
    end
    ret
  end
  if c == 8
    if n > 0
      as_set(win, K_QN, n - 1)
    end
    ret
  end
  sel = as_get(win, K_CSEL)
  if c == 202
    if sel > 0
      as_set(win, K_CSEL, sel - 1)
    end
    ret
  end
  if c == 203
    if sel + 1 < agc_count()
      as_set(win, K_CSEL, sel + 1)
    end
    ret
  end
  if c >= 32
    if c < 127
      if n < 100
        q = static TMQ
        q[n] = c
        as_set(win, K_QN, n + 1)
      end
    end
  end
endfn

; one step's dot: how it stands (0 not reached, 1 now, 2 done, 3 waiting for the user, 4 failed, 5 passed over, 6 the user
; said no, 7 waiting for the model's words)
fn tc_dot x:i64 y:i64 st:i64
  if st == 0
    rrect(x, y, 14, 14, pk(7, th_muted(), 70))
    rrect(x + 2, y + 2, 10, 10, pk(5, th_card(), 256))
    ret
  end
  col = th_acc()
  halo = 0
  if st == 1
    halo = 1
  end
  if st == 7
    halo = 1
  end
  if st == 2
    col = pu_bar(PU_GREEN)
  end
  if st == 3
    col = pu_bar(PU_AMBER)
    halo = 1
  end
  if st == 4
    col = pu_bar(PU_ROSE)
  end
  if st == 6
    col = pu_bar(PU_ROSE)
  end
  if st == 5
    col = pu_bar(PU_SLATE)
  end
  if halo != 0
    rrect(x - 5, y - 5, 24, 24, pk(12, col, 64))
  end
  rrect(x, y, 14, 14, pk(7, col, 256))
endfn

fn task_circuits win:i64 x:i64 y:i64 w:i64 h:i64
  ink = th_ink()
  mut = th_muted()
  top = y + TITLEH + 12
  bx = x + 24
  tw = w - 48
  if agx_have() == 0
    dk(F_BODY, bx, top + 64, AT_AG_NOBUILD, mut)
    ret
  end
  nb = static TMN
  y1 = top + 52
  pend = agx_pending()
  asked = agc_asked()
  busy = tc_busy()
  ; the request
  q = static TMQ
  n = as_get(win, K_QN)
  qs = slice q 0 n
  foc = 1
  if pend != 0
    foc = 0
  end
  if asked != 0
    foc = 0
  end
  if bridge_state() == 1
    foc = 0
  end
  tfield(bx, y1, tw - 112, qs, foc)
  if n == 0
    dk(F_SMALL, bx + 20, y1 + 9, AT_CI_HINT, mut)
  end
  btn(8, bx + tw - 100, y1, 100, AT_CI_ASK)
  y2 = y1 + 48
  act = agc_active() - 1
  if bridge_state() == 1
    tc_bridge(win, bx, y2, tw, y + h - 34)
    ret
  end
  if pend != 0
    ; a step that asks: who, which tool, Allow and Deny
    rrect(bx, y2, tw, 44, pk(8, pu_tint(PU_AMBER), 256))
    nl = agx_name(pend - 2, nb)
    sn = slice nb 0 nl
    a1 = dt(F_BODY, bx + 14, y2 + 12, sn, pu_ink(PU_AMBER))
    a2 = 0
    if act >= 0
      if agc_state() == 2
        tl = agc_step_tool(act, agc_cursor(), nb)
        st2 = slice nb 0 tl
        a2 = dt(F_BODY, bx + 22 + a1, y2 + 12, st2, pu_ink(PU_AMBER))
        a2 += 8
      end
    end
    dk(F_BODY, bx + 22 + a1 + a2, y2 + 12, AT_CI_GATE, pu_ink(PU_AMBER))
    btn(5, bx + tw - 230, y2 + 4, 100, AT_AG_ALLOW)
    btn(6, bx + tw - 120, y2 + 4, 100, AT_AG_DENY)
    y2 += 52
  else
    if asked != 0
      ; the Coordinator is not sure: the nearest jobs to pick from, or none
      rrect(bx, y2, tw, 44, pk(8, pu_tint(PU_BLUE), 256))
      a1 = dk(F_BODY, bx + 14, y2 + 12, AT_CI_NOTSURE, pu_ink(PU_BLUE))
      px = bx + tw - 130
      btn(13, px, y2 + 4, 120, AT_CI_NONE)
      c2 = agc_second()
      if c2 >= 0
        tl = agc_title(c2, nb)
        st2 = slice nb 0 tl
        px -= 210
        btns(12, px, y2 + 4, 200, st2)
      end
      c1 = agc_best()
      if c1 >= 0
        tl = agc_title(c1, nb)
        st2 = slice nb 0 tl
        px -= 210
        btns(11, px, y2 + 4, 200, st2)
      end
      y2 += 52
    end
  end
  ; the jobs
  nc = agc_count()
  sel = as_get(win, K_CSEL)
  ; the list follows the job that runs, so that it stays shown when it ends
  if busy != 0
    if sel != act
      as_set(win, K_CSEL, act)
    end
    sel = act
  end
  rows = 0
  for c 0 nc
    if agc_steps(c) != 0
      if rows < 7
        ry = y2 + rows * 40
        on = 0
        if sel == c
          on = 1
        end
        row_bg(bx, ry, 256, 36, on)
        tl = agc_title(c, nb)
        st2 = slice nb 0 tl
        dt(F_BODY, bx + 12, ry + 8, st2, ink)
        hit(300 + c, bx, ry, 256, 36)
        rows += 1
      end
    end
  end
  by = y2 + rows * 40 + 8
  if busy != 0
    btn(10, bx, by, 120, AT_CI_STOP)
  else
    hot_set(1)
    btn(9, bx, by, 120, AT_CI_RUN)
  end
  if as_get(win, K_CMSG) != 0
    dk(F_SMALL, bx, by + 44, AT_CI_NOSTART, pu_ink(PU_ROSE))
  end
  ; the diagram: the job that runs (the list follows it, so it stays shown when it ends), or the one picked in the list
  show = sel
  live = 0
  if show == act
    live = 1
  end
  dx = bx + 290
  tip_area(4, dx, y2, tw - 290, y + h - y2 - 12)
  tl = agc_title(show, nb)
  st2 = slice nb 0 tl
  a1 = dt(F_ROWT, dx, y2 + 2, st2, ink)
  if live != 0
    st = agc_state()
    k = AT_CI_ST_RUN
    pc = PU_BLUE
    if st == 2
      k = AT_CI_ST_USER
      pc = PU_AMBER
    end
    if st == 3
      k = AT_CI_ST_MODEL
    end
    if st == 4
      k = AT_CI_ST_DONE
      pc = PU_GREEN
    end
    if st == 5
      k = AT_CI_ST_STOP
      pc = PU_ROSE
    end
    kw = dkw(F_SMALL, k)
    rrect(dx + a1 + 14, y2 + 2, kw + 20, 22, pk(11, pu_tint(pc), 256))
    dk(F_SMALL, dx + a1 + 24, y2 + 4, k, pu_ink(pc))
  end
  ns = agc_steps(show)
  for i 0 ns
    sy = y2 + 34 + i * 26
    st = 0
    if live != 0
      st = agc_step_state(i)
    end
    if i + 1 < ns
      rrect(dx + 6, sy + 14, 2, 14, pk(1, th_line(), 256))
    end
    tc_dot(dx, sy, st)
    col = ink
    if st == 0
      if live != 0
        col = mut
      end
    end
    if st == 5
      col = mut
    end
    nl = agx_name(agc_step(show, i, 0), nb)
    sn = slice nb 0 nl
    a1 = dt(F_SMALL, dx + 28, sy - 1, sn, col)
    if agc_step(show, i, 2) == 3
      dk(F_SMALL, dx + 36 + a1, sy - 1, AT_CI_WORDS, mut)
    else
      tl = agc_step_tool(show, i, nb)
      st2 = slice nb 0 tl
      dt(F_SMALL, dx + 36 + a1, sy - 1, st2, mut)
    end
    if agc_step(show, i, 3) != 0
      kw = dkw(F_SMALL, AT_CI_ASKS)
      rrect(dx + 300, sy - 3, kw + 20, 20, pk(10, pu_tint(PU_AMBER), 256))
      dk(F_SMALL, dx + 310, sy - 2, AT_CI_ASKS, pu_ink(PU_AMBER))
    end
  end
  ; the report of the job that runs or ran last: its last lines
  fy = y + h - 34
  ry0 = y2 + 34 + ns * 26 + 6
  left = by + 70
  if left > ry0
    ry0 = left
  end
  ry0 += tc_words(bx, ry0, (fy - ry0 - 4) / 18)
  room = (fy - ry0 - 4) / 18
  rb = static TMB
  rl = agc_report_len()
  if rl == 0
    if room > 0
      dk(F_SMALL, bx, ry0, AT_CI_IDLE, mut)
    end
  end
  off = 0
  if rl > 1400
    off = rl - 1400
  end
  rn = agc_report(rb, 1400, off)
  ; where the last `room` lines start
  ls = rn
  cnt = 0
  j = rn
  while j > 0
    j -= 1
    if rb[j] == 10
      if j + 1 < rn
        cnt += 1
        if cnt > room
          break
        end
        ls = j + 1
      end
    end
  end
  if j == 0
    if cnt < room
      if off == 0
        ls = 0
      end
    end
  end
  lines = 0
  j = ls
  while j <= rn
    c = 10
    if j < rn
      c = rb[j]
    end
    if c == 10
      ln = j - ls
      if ln > 118
        ln = 118
      end
      if ln > 0
        if lines < room
          sl = slice rb ls ln
          dt(F_SMALL, bx, ry0 + lines * 18, sl, ink)
          lines += 1
        end
      end
      ls = j + 1
    end
    j += 1
  end
  ; jobs since start, model calls, what the router did
  a1 = dk(F_SMALL, bx, fy, AT_CI_JOBS, mut)
  a2 = dnum(F_SMALL, bx + a1 + 6, fy, agc_jobs(), ink)
  cx = bx + a1 + a2 + 26
  a1 = dk(F_SMALL, cx, fy, AT_CI_MODEL, mut)
  a2 = dnum(F_SMALL, cx + a1 + 6, fy, agc_model_calls(), ink)
  cx = cx + a1 + a2 + 26
  a1 = dk(F_SMALL, cx, fy, AT_CI_PLACED, mut)
  a2 = dnum(F_SMALL, cx + a1 + 6, fy, agc_routed(0), ink)
  cx = cx + a1 + a2 + 26
  a1 = dk(F_SMALL, cx, fy, AT_CI_ASKED, mut)
  dnum(F_SMALL, cx + a1 + 6, fy, agc_routed(1), ink)
endfn

; its part of the File (1), Edit (2) and View (3) menus of the top bar
fn task_bar win:i64 m:i64
  ctx_new()
  if m == 1
    ctx_hit(AT_CX_END, 54, 3, ctx_if(as_get(win, K_SEL), T_W_NOTASK))
  end
  ctx_show(win)
endfn
; the right button (apps/sdk.p, ctx_show): on an app in the list, which it chooses
fn task_right win:i64 hit:i64
  if ctx_bar(hit) != 0
    task_bar(win, ctx_bar(hit))
    ret
  end
  ctx_new()
  if hit >= 100
    if hit < 200
      as_set(win, K_SEL, hit - 100)
      ctx_hit(AT_CX_END, 54, 3, 0)
    end
  end
  ctx_show(win)
endfn
