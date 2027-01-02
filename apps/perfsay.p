; apps/perfsay.p: one measurement as its picture, its colour, its number and its words: for the Task Manager, the System Monitor and the strip
; (shell/perfbar.p). m: 0 processor, 1 memory, 2 drive, 3 network, 4 screen, 5 battery. Compact P-Type.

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
      ; few because each takes long is not rest
      if pf_now(NW_PAVG) < 33000
        ret 1
      end
    end
  end
  ret 0
endfn

; a bar of 6 pixels: part of most
fn tm_bar x:i64 y:i64 w:i64 part:i64 most:i64 hu:i64
  rrect(x, y, w, 6, pk(3, th_ink(), 26))
  if part > 0
    rrect(x, y, clamp(w * part / imax(most, 1), 6, w), 6, pk(3, pu_bar(hu), 256))
  end
endfn

; a quiet note: a dot and words on a pale pill; the width it took
fn tm_pill x:i64 y:i64 k:i64 hu:i64 -> i64
  w = dkw(F_SMALL, k) + 34
  rrect(x, y, w, 26, pk(13, pu_tint(hu), 256))
  rrect(x + 12, y + 9, 8, 8, pk(4, pu_bar(hu), 256))
  dk(F_SMALL, x + 26, y + 4, k, pu_ink(hu))
  ret w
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

static TMPK 80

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
