; The keys a laptop's firmware keeps to itself: darker and brighter. They send no letter; the keyboard's controller raises an event, the event
; runs a method of the ACPI tables (_Qxx), and that tells the built-in screen "darker, please" (the values 87 and 86 of the ACPI
; standard). The power thread (kernel/acpi.p) asks the controller ten times a second and hands the key to the desktop.
; tests/aml_host.p runs this same file on the tables of real laptops. Compact P-Type.

; run the method for event q of the controller, device n: what the keys in it are, 1 darker, 2 brighter, 4 something else told
fn hk_query n q -> i64 !hw
  name = 0x515f
  for k 0 2
    c = ((q >> (4 - k * 4)) & 15) + 48
    if c u> 57
      c += 7
    end
    name = name | (c << (16 + k * 8))
  end
  m = ns_child(n, name)
  if m == 0
    ret 0
  end
  amn_clear()
  aml_begin()
  x = aml_eval(m)
  r = 0
  c = amn_count()
  if c u> 8
    c = 8
  end
  for i 0 c
    d = amn_get(i, 0)
    v = amn_get(i, 1)
    w = 4
    if d != 0
      ; a screen is an output of a graphics device: it has an address, and is neither a battery nor a button with an id
      if ns_child(d, 0x5244415f) != 0
        if ns_child(d, 0x4449485f) == 0
          if v == 0x87
            w = 1
          end
          if v == 0x86
            w = 2
          end
        end
      end
    end
    r = r | w
  end
  ret r
endfn
