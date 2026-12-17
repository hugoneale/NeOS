; Bedrock only: the repair agent's answer scrolls into the trace (terminal tile 0). Needs boot/main.p's TL and tslot.
; move finished lines of the transcript into the Bedrock trace (terminal tile 0); flush = 1 also writes the partial line
fn vega_bed_pump flush:i64
  o = static VG_OUT
  ln = static VG_LN
  tl = static TL
  cur = call vg_get 10
  n = call vg_get 2
  ll = call vg_get 11
  while lt cur n
    c = ld8 o cur
    cur = add cur 1
    emit = 0
    if eq c 10
      emit = 1
    else
      st8 ln ll c
      ll = add ll 1
      if ge ll 88
        emit = 1
      end
    end
    if ne emit 0
      off = call tslot
      for j 0 ll
        cc = ld8 ln j
        p = add off j
        st8 tl p cc
      end
      ll = 0
    end
  end
  if ne flush 0
    if gt ll 0
      off = call tslot
      for j 0 ll
        cc = ld8 ln j
        p = add off j
        st8 tl p cc
      end
      ll = 0
    end
  end
  call vg_set 10 cur
  call vg_set 11 ll
endfn
