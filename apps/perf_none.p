; apps/perf_none.p: the answers of the performance monitor where there is none (the simulators, and an image built without it).
; The real one has the same two names (docs/APPS.md, "What the Task Manager reads"); tools/build_apps.sh says which is built in.

; facts of kind k as 64-bit words in o; the bytes written, 0 when there is nothing. Without a monitor there are only the curves
; of the last minute that the desktop keeps itself (sys_hist)
fn prf_get k:i64 a:i64 o:buf -> i64
  if k != 3
    ret 0
  end
  w = a & 255
  if a >> 8 != 0
    ret 0
  end
  if w > 5
    ret 0
  end
  if sys_get(SYS_OK) == 0
    ret 0
  end
  up = sys_get(SYS_UP)
  for i 0 60
    v = sys_hist(w, i)
    if w == PC_BUSY
      v = pf_whole(v * 10)
    end
    if w == PC_MEM
      v = v * 10
    end
    if up < 60 - i
      v = 0 - 1
    end
    o.u64[i] = v
  end
  ret 480
endfn

; the recorder: 1 start with the groups a, 2 stop, 3 mark this moment, 4 drop a finished one. Below 0: refused
fn prf_do op:i64 a:i64 -> i64
  ret 0 - 38
endfn
