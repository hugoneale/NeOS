; PS/2 scan code set 2 -> set 1 (what the NeBoot key decoder reads)
static S2T 256
static S2X 256
static S2S 64

fn kin_tables !hw
  t = static S2T
  st8 t 1 67
  st8 t 3 63
  st8 t 4 61
  st8 t 5 59
  st8 t 6 60
  st8 t 7 88
  st8 t 9 68
  st8 t 10 66
  st8 t 11 64
  st8 t 12 62
  st8 t 13 15
  st8 t 14 41
  st8 t 17 56
  st8 t 18 42
  st8 t 20 29
  st8 t 21 16
  st8 t 22 2
  st8 t 26 44
  st8 t 27 31
  st8 t 28 30
  st8 t 29 17
  st8 t 30 3
  st8 t 33 46
  st8 t 34 45
  st8 t 35 32
  st8 t 36 18
  st8 t 37 5
  st8 t 38 4
  st8 t 41 57
  st8 t 42 47
  st8 t 43 33
  st8 t 44 20
  st8 t 45 19
  st8 t 46 6
  st8 t 49 49
  st8 t 50 48
  st8 t 51 35
  st8 t 52 34
  st8 t 53 21
  st8 t 54 7
  st8 t 58 50
  st8 t 59 36
  st8 t 60 22
  st8 t 61 8
  st8 t 62 9
  st8 t 65 51
  st8 t 66 37
  st8 t 67 23
  st8 t 68 24
  st8 t 69 11
  st8 t 70 10
  st8 t 73 52
  st8 t 74 53
  st8 t 75 38
  st8 t 76 39
  st8 t 77 25
  st8 t 78 12
  st8 t 82 40
  st8 t 84 26
  st8 t 85 13
  st8 t 88 58
  st8 t 89 54
  st8 t 90 28
  st8 t 91 27
  st8 t 93 43
  st8 t 97 86
  st8 t 102 14
  st8 t 105 79
  st8 t 107 75
  st8 t 108 71
  st8 t 112 82
  st8 t 113 83
  st8 t 114 80
  st8 t 115 76
  st8 t 116 77
  st8 t 117 72
  st8 t 118 1
  st8 t 119 69
  st8 t 120 87
  st8 t 121 78
  st8 t 122 81
  st8 t 123 74
  st8 t 124 55
  st8 t 125 73
  st8 t 126 70
  st8 t 131 65
  x = static S2X
  st8 x 17 56
  st8 x 20 29
  ; 5 and 6: darker and brighter, which the firmware tells of (kernel/acpi.p); no keyboard sends them
  st8 x 5 76
  st8 x 6 84
  st8 x 21 16
  st8 x 33 46
  st8 x 35 32
  st8 x 47 93
  st8 x 50 48
  st8 x 52 34
  st8 x 59 36
  st8 x 77 25
  st8 x 31 91
  st8 x 39 92
  st8 x 74 53
  st8 x 90 28
  st8 x 105 79
  st8 x 107 75
  st8 x 108 71
  st8 x 112 82
  st8 x 113 83
  st8 x 114 80
  st8 x 124 55
  st8 x 116 77
  st8 x 117 72
  st8 x 122 81
  st8 x 125 73
endfn

; next scan code in set 1, or -1: turns the kernel's set 2 byte stream (F0 break prefix, E0 extended) into set 1
fn kin_scan !hw -> i64
  s = static S2S
  pend = ld64 s 0
  if ne pend 0
    st64 s 0 0
    r = sub pend 1
    ret r
  end
  loop
    c = call kbd_read
    if lt c 0
      ret -1
    end
    if eq c 0xe0
      st64 s 1 1
      cont
    end
    if eq c 0xf0
      st64 s 2 1
      cont
    end
    if eq c 0xe1
      cont
    end
    ex = ld64 s 1
    br = ld64 s 2
    st64 s 1 0
    st64 s 2 0
    v = 0
    if ne ex 0
      t = static S2X
      v = ld8 t c
    else
      t = static S2T
      v = ld8 t c
    end
    if eq v 0
      cont
    end
    if ne br 0
      v = or v 0x80
    end
    if ne ex 0
      p = add v 1
      st64 s 0 p
      ret 0xe0
    end
    ret v
  end
  ret -1
endfn
