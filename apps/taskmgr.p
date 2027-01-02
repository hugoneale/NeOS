; apps/taskmgr.p: the Task Manager: the list of its pages at the left, what a click and a key do on each, the Options, and the two pages
; about the agents: Agents and Circuits. The pages with measurements are in apps/tmpages.p, the recorder in apps/tmrec.p, the numbers
; themselves in apps/perf.p (docs/APPS.md, "Task Manager").
const K_TAB 0          ; the page (tm_page1)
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
static TMN 64
static TMB 2048

fn task_init win:i64
  for k 0 64
    as_set(win, k, 0)
  end
  op_load()
  as_set(win, K_TAB, op_get(OP_PAGE) - 1)
  tr_init(win)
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
  r = pf_load()
  tr_tick(win)
endfn

; the pages, as K_TAB holds them: 0 Processes, 1 Performance, 2 Agents, 3 Circuits, 4 Overview, 5 Services, 6 History, 7 Recordings,
; 8 Options. In the list at the left they stand in the order of use
const TM_PAGES 9
fn tm_page1 i:i64 -> i64
  ret 0x876325104 >> (i * 4) & 15
endfn

fn task_click win:i64 hit:i64 x:i64 y:i64
  ph = hit >> 12
  if ph != 0
    tv_drag(win, hit & 4095, ph, x, y)
    ret
  end
  if hit >= 30
    if hit <= 38
      as_set(win, K_TAB, hit - 30)
      as_set(win, K_POP, 0)
      as_set(win, K_EDIT, 0)
      as_set(win, K_DRAG, 0)
      if hit == 37
        as_set(win, K_RV, 0)
      end
      ret
    end
  end
  tab = as_get(win, K_TAB)
  if tab == 0
    pr_click(win, hit)
    ret
  end
  if tab == 1
    if hit >= 400
      if hit <= 405
        as_set(win, K_MET, hit - 400)
      end
    end
    if hit >= 410
      if hit <= 412
        as_set(win, K_RANGE, hit - 410)
      end
    end
    if hit == 413
      me_copy(win)
    end
    ret
  end
  if tab == 4
    tv_click(win, hit)
    ret
  end
  if tab == 7
    tr_click(win, hit)
    ret
  end
  if tab == 8
    to_click(win, hit)
    ret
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
  end
endfn

fn task_key win:i64 c:i64 mods:i64
  tab = as_get(win, K_TAB)
  if c == 9
    ; the next page, or with Shift the one before
    at = 0
    for i 0 TM_PAGES
      if tm_page1(i) == tab
        at = i
      end
    end
    d = 1
    if mods & 8 != 0
      d = TM_PAGES - 1
    end
    task_click(win, 30 + tm_page1((at + d) % TM_PAGES), 0, 0)
    ret
  end
  if tab == 0
    pr_keyed(win, c, mods)
    ret
  end
  if tab == 1
    m = as_get(win, K_MET)
    if c == 202
      as_set(win, K_MET, imax(m - 1, 0))
    end
    if c == 203
      as_set(win, K_MET, imin(m + 1, 4 + me_has(5)))
    end
    if c >= 49
      if c <= 51
        as_set(win, K_RANGE, c - 49)
      end
    end
    if mods & 4 != 0
      if c == 99
        me_copy(win)
      end
    end
    ret
  end
  if tab == 4
    tv_key(win, c, mods)
    ret
  end
  if tab == 6
    hs = as_get(win, K_HSCR)
    if c == 212
      hs -= (mods >> 8) * 3
    end
    if c == 213
      hs += (mods >> 8) * 3
    end
    if c == 202
      hs -= 1
    end
    if c == 203
      hs += 1
    end
    as_set(win, K_HSCR, imax(hs, 0))
    ret
  end
  if tab == 7
    tr_key(win, c, mods)
    ret
  end
  if tab == 3
    task_ckey(win, c, mods)
    ret
  end
  if tab == 2
    ; Agents: 1..5 run an agent, A allows and D denies the question that waits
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
  end
endfn

fn tm_gl p:i64 -> i64
  if p == 0
    ret 84
  end
  if p == 1
    ret 44
  end
  if p == 2
    ret 35
  end
  if p == 3
    ret 130
  end
  if p == 4
    ret 22
  end
  if p == 5
    ret 133
  end
  if p == 6
    ret 24
  end
  ret 4
endfn

; the list of pages at the left: words when there is room, else the pictures alone
fn tm_rail win:i64 x:i64 y:i64 wh:i64
  w = wh >> 16
  h = wh & 65535
  tab = as_get(win, K_TAB)
  for i 0 TM_PAGES
    p = tm_page1(i)
    yy = y + 14 + i * 42
    if p == 8
      yy = y + h - 50
    end
    on = 0
    if tab == p
      on = 1
    end
    row_bg(x + 10, yy, w - 20, 38, on)
    col = th_muted()
    if on != 0
      col = th_acc_text()
    end
    if p == 7
      rrect(x + 26, yy + 14, 10, 10, pk(5, pu_bar(PU_ROSE), 256))
      if rc_state() == 1
        rrect(x + 22, yy + 10, 18, 18, pk(9, pu_bar(PU_ROSE), 70))
      end
    else
      ic(tm_gl(p), x + 21, yy + 10, 18, col)
    end
    if w > 100
      tx_open()
      tx_k(AT_TM_N0 + p)
      tx_at(F_BTN, x + 50, yy + 9, fit(w - 64, th_ink()))
    end
    hit(30 + p, x + 10, yy, w - 20, 38)
  end
  rrect(x + w - 1, y, 1, h, pk(0, th_line(), 256))
endfn

fn task_draw win:i64 x:i64 y:i64 w:i64 h:i64
  appcard(x, y, w, h)
  r = pf_load()
  tab = as_get(win, K_TAB)
  rw = 176
  if w < 980
    rw = 58
  end
  py = y + TITLEH + 1
  ph = h - TITLEH - 1
  tm_rail(win, x, py, rw << 16 | ph)
  px = x + rw
  pw = w - rw
  if tab == 0
    pg_procs(win, px, py, pw, ph)
  end
  if tab == 1
    pg_perf(win, px, py, pw, ph)
  end
  if tab == 4
    pg_over(win, px, py, pw, ph)
  end
  if tab == 5
    pg_serv(win, px, py, pw, ph)
  end
  if tab == 6
    pg_hist(win, px, py, pw, ph)
  end
  if tab == 7
    pg_rec(win, px, py, pw, ph)
  end
  if tab == 8
    pg_opts(win, px, py, pw, ph)
  end
  ; the two below begin under a line of tabs that is no longer there
  if tab == 2
    dk(F_H2, px + 24, py + 16, AT_TM_AGENTS, th_ink())
    task_agents(win, px, y, pw, h)
  end
  if tab == 3
    dk(F_H2, px + 24, py + 16, AT_TM_CIRCUITS, th_ink())
    task_circuits(win, px, y, pw, h)
  end
endfn

; ---------------------------------------------------------------- Options: which page comes first, and how the list looks
fn pg_opts win:i64 x:i64 y:i64 w:i64 h:i64
  bx = x + 24
  bw = imin(w - 48, 640)
  dk(F_H2, bx, y + 16, AT_TM_N0 + 8, th_ink())
  tm_card(bx, y + 70, bw, 200)
  dk(F_BTN, bx + 18, y + 84, AT_TM_OPENS, th_ink())
  for i 0 7
    p = tm_page1(i)
    if p != 7
      cw0 = (bw - 36) / 3
      cx = bx + 18 + i % 3 * cw0
      cy = y + 116 + i / 3 * 46
      on = 0
      if op_get(OP_PAGE) == p + 1
        on = 1
      end
      if on != 0
        rrect(cx, cy, cw0 - 8, 38, pk(8, th_acc_text(), 256))
        rrect(cx + 2, cy + 2, cw0 - 12, 34, pk(6, th_card(), 256))
      else
        edged(cx, cy, cw0 - 8, 38, 8)
      end
      ic(tm_gl(p), cx + 12, cy + 10, 18, th_muted())
      dk(F_BTN, cx + 40, cy + 9, AT_TM_N0 + p, th_ink())
      hit(420 + p, cx, cy, cw0 - 8, 38)
    end
  end
  tm_card(bx, y + 284, bw, 108)
  dk(F_BODY, bx + 18, y + 302, AT_TM_OGROUP, th_ink())
  toggle(90, bx + bw - 64, y + 300, op_get(OP_GROUP))
  sep(bx + 18, y + 338, bw - 36)
  dk(F_BODY, bx + 18, y + 354, AT_TM_OTIGHT, th_ink())
  toggle(91, bx + bw - 64, y + 352, op_get(OP_TIGHT))
  tm_card(bx, y + 406, bw, 108)
  dk(F_BODY, bx + 18, y + 424, AT_TM_OBAR, th_ink())
  toggle(92, bx + bw - 64, y + 422, ss_get(S_PERF) & 1)
  sep(bx + 18, y + 460, bw - 36)
  dk(F_BODY, bx + 18, y + 476, AT_TM_OSTRIP, th_ink())
  toggle(93, bx + bw - 64, y + 474, (ss_get(S_PERF) >> 1) & 1)
  tx_open()
  tx_k(AT_TM_OPTSAY)
  tx_wrap(F_SMALL, bx, y + 530, fit(bw, th_muted()), 20 << 32 | 3)
endfn
fn to_click win:i64 hit:i64
  if hit == 90
    op_set(OP_GROUP, 1 - op_get(OP_GROUP))
    op_save()
  end
  if hit == 91
    op_set(OP_TIGHT, 1 - op_get(OP_TIGHT))
    op_save()
  end
  if hit == 92
    pfb_show(ss_get(S_PERF) ^ 1)
  end
  if hit == 93
    pfb_show(ss_get(S_PERF) ^ 2)
  end
  if hit >= 420
    if hit <= 428
      op_set(OP_PAGE, hit - 419)
      op_save()
    end
  end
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
  q = static TMQ
  as_set(win, K_QN, ln_edit(q, n, 100, c))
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
    can = 0
    if as_get(win, K_TAB) == 0
      if pr_get(pr_find(as_get(win, K_KEY)), PR_WIN) > 0
        can = 1
      end
    end
    ctx_hit(AT_CX_END, 54, 3, ctx_if(can, T_W_NOTASK))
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
      if as_get(win, K_TAB) == 0
        as_set(win, K_KEY, pr_key(hit - 100))
        no = 0
        if pr_get(hit - 100, PR_WIN) <= 0
          no = T_W_NOTASK
        end
        ctx_hit(AT_TM_GOTO, 95, 43, no)
        ctx_hit(AT_CX_END, 54, 3, no)
      end
    end
  end
  ctx_show(win)
endfn
