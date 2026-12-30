; a short wait in timer ticks (10 ms) for the sound drivers, inside the kernel. The sound service has its own (svc/sound.p)
fn au_wait n:i64 !hw
  c = 0
  p = call lapic_present
  if ne p 0
    c = 2
  end
  t0 = call kst_get c
  lim = add t0 n
  loop
    now = call kst_get c
    if uge now lim
      break
    end
    sti
    hlt
  end
endfn
