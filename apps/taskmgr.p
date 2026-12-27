; apps/taskmgr.p: Task Manager. Processes tab: every open window with its app, the pixels it painted in its last frame
; ("Paint", counted by the SDK's rrect), the memory its state buffers hold, and its state; select one and End task closes
; it. Performance tab: paint load over the last minute, window count, uptime and the RAM file system.
const K_TAB 0
const K_SEL 1
const K_N 2
const K_LAST 3
static TMH 512
static TMT 64
static TMR 16
static TMN 64
static TMB 2048

fn task_init win:i64
  for k 0 8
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
  if hit == 5
    agx_approve(1)
  end
  if hit == 6
    agx_approve(0)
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
    as_set(win, K_TAB, (as_get(win, K_TAB) + 1) % 3)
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
  track(bx, top, 426, 36, 9)
  seg(1, bx, top, 138, AT_TM_PROC << 1 | sel_flag(tab, 0))
  seg(2, bx + 138, top, 150, AT_TM_PERF << 1 | sel_flag(tab, 1))
  seg(4, bx + 288, top, 138, AT_TM_AGENTS << 1 | sel_flag(tab, 2))
  if tab == 0
    task_procs(win, x, y, w, h)
  end
  if tab == 1
    task_perf(win, x, y, w, h)
  end
  if tab == 2
    task_agents(win, x, y, w, h)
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
  secs = gget(G_TICK) * 33 / 1000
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
