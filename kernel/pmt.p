; The ACPI timer: 3,579,545 counts a second on every PC that has ACPI, also where the old timer chip is switched off. boot/clock.p
; measures with it. This runs before the kernel's own page tables, so a firmware table above 4 GiB is out of reach and left alone.
fn pmt_low a:i64 -> i64
  if eq a 0
    ret 0
  end
  if ugt a 0xfffff000
    ret 0
  end
  ret 1
endfn

; the timer's port, 0 when this PC has none
fn pmt_port -> i64 !hw
  rp = call acpi_rsdp
  ok = call pmt_low rp
  if eq ok 0
    ret 0
  end
  w = phys rp 36
  rs = ld32 w 4
  es = 4
  rev = ld8 w 15
  if uge rev 2
    xs = ld64 w 3
    ok = call pmt_low xs
    if ne ok 0
      rs = xs
      es = 8
    end
  end
  ok = call pmt_low rs
  if eq ok 0
    ret 0
  end
  h = phys rs 8
  n = ld32 h 1
  if ult n 36
    ret 0
  end
  n = sub n 36
  n = udiv n es
  if ugt n 256
    n = 256
  end
  for i 0 n
    k = mul i es
    k = add k 36
    k = add k rs
    aw = phys k 8
    a = ld32 aw 0
    if eq es 8
      a = ld64 aw 0
    end
    ok = call pmt_low a
    if ne ok 0
      t = phys a 232
      sig = ld32 t 0
      if eq sig 0x50434146
        p = ld32 t 19
        if eq p 0
          ; the newer field: word 52 says what kind of address it is (1: a port), words 53 and 54 are the address
          ln = ld32 t 1
          if uge ln 220
            sp = ld8 t 208
            if eq sp 1
              p = ld32 t 53
            end
          end
        end
        if ugt p 0xffff
          p = 0
        end
        ret p
      end
    end
  end
  ret 0
endfn
