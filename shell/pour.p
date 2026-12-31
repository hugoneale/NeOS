; pour.p: the soda runs into the empty glass at start-up and out of it at the end (the films of shell/flow.p).
; The strip's soda is the 512 x 32 columns of shell/soda.p (SDD). What is not in the glass waits in a reserve, column for
; column, and each frame as much is let in, or taken out, as the film says for that place on the screen: a front that runs
; from the left edge to the right. The soda that is in the glass goes on flowing by its own rules, so the front slumps, runs
; ahead and makes waves as a real one does, and reserve and glass together always hold the same amount.
; PRR: the reserve. PRP: for each cut, how much of its soda is in the glass (of 256). PRC: 0 anything in the reserve
static PRR 131072
static PRP 4096
static PRC 8

; how much of the soda the film wants in the glass at screen column x (of 256)
fn pr_want x:i64 -> i64
  k = fl_kind()
  t = fl_t()
  W = gget(G_W)
  soft = W / 6
  if k == FL_START
    front = fl_io(fl_seg(t, 1500, 3900)) * (W + soft) / 256
    ret clamp((front - x) * 256 / soft, 0, 256)
  end
  if fl_leaving() != 0
    front = fl_io(fl_seg(t, 500, 2400)) * (W + soft) / 256
    ret 256 - clamp((front - x) * 256 / soft, 0, 256)
  end
  ret 256
endfn

; every frame, before the background is drawn
fn pr_step
  c = static PRC
  k = fl_kind()
  busy = c.u64[0]
  if k == FL_START
    busy = 1
  end
  if fl_leaving() != 0
    busy = 1
  end
  if busy == 0
    ret
  end
  sc = static SDC
  if sc.u64[0] == 0
    ; the soda has not been started yet: its first frame comes first
    ret
  end
  d = static SDD
  r = static PRR
  p = static PRP
  pl = static SDP
  if c.u64[0] == 0
    for i 0 SD_N
      p.u64[i] = 256
    end
    for i 0 16384
      r.u64[i] = 0
    end
  end
  left = 0
  for i 0 SD_N
    x = pl.u64[(SD_N + i) * 4] / 16
    want = pr_want(x)
    have = p.u64[i]
    if want > have
      for j 0 SD_NX
        o = j * 512 + i
        a = r.u64[o] * (want - have) / (256 - have)
        r.u64[o] = r.u64[o] - a
        d.u64[o] = d.u64[o] + a
      end
    end
    if want < have
      for j 0 SD_NX
        o = j * 512 + i
        a = d.u64[o] * (have - want) / have
        d.u64[o] = d.u64[o] - a
        r.u64[o] = r.u64[o] + a
      end
    end
    p.u64[i] = want
    if want < 256
      left = 1
    end
  end
  c.u64[0] = left
endfn
