; The bridge to an online AI service (ai/bridge.p) as a Linux program, without the part that sends (boot/bridge.p).
; tests/test_bridge.py writes commands to its standard input, one a line, and reads `V id value` and `R id` blocks. A command is a
; letter, a number and then text, in which byte 1 stands for a line feed and byte 2 for a carriage return.
; tools/build_bridge.sh puts the printing helpers of tests/circuit_main.p before this.
static BIN 65536
static BPK 1088
static BTX 4096

fn b_text p:i64 e:i64 -> i64
  b = static BIN
  n = 0
  while lt p e
    c = ld8 b p
    if eq c 1
      st8 b p 10
    end
    if eq c 2
      st8 b p 13
    end
    p = add p 1
    n = add n 1
  end
  ret n
endfn

fn b_state !os
  v = call bridge_on
  call val 1 v
  v = call bridge_state
  call val 2 v
  v = call bridge_why
  call val 3 v
  v = call bridge_sent
  call val 4 v
  v = call bg 20
  call val 5 v
  h = static BRH
  n = call bg 19
  call blk 6 h n
endfn

fn b_more c:i64 k:i64 p:i64 n:i64 !os
  b = static BIN
  x = static BTX
  if eq c 113
    q = static BRQ
    rn = call bg 3
    call blk 11 q rn
  end
  if eq c 97
    ; a: an answer with HTTP status k is in
    r = static BRR
    for i 0 n
      j = add p i
      v = ld8 b j
      st8 r i v
    end
    call bs 25 n
    call bs 5 k
    call bs 1 4
  end
  if eq c 114
    d = slice x 0 1000
    rn = call bridge_take d 1000
    call blk 12 x rn
    v = call bridge_tokens 0
    call val 7 v
    v = call bridge_tokens 1
    call val 8 v
    r = static BRA
    rn = call bg 6
    call blk 13 r rn
  end
  if eq c 112
    ; p: packed, emptied, unpacked
    d = static BPK
    v = call bridge_pack d
    call val 9 v
    for i 0 256
      g = static BRG
      if lt i 32
        st64 g i 0
      end
    end
    kb = static BRK
    call ag_zero kb
    mb = static BRM
    call ag_zero mb
    if ne k 0
      ; one byte of the file is wrong
      st8 d 0 0
    end
    v = call bridge_unpack d
    call val 10 v
  end
  if eq c 108
    m = call ag_led_count
    for i 0 m
      v = call ag_led_get i 3
      call val 20 v
      v = call ag_led_get i 4
      call val 21 v
    end
  end
  if eq c 119
    d = slice x 0 1000
    v = call bridge_words d
    call blk 22 x v
  end
  if eq c 122
    call bridge_clear
    q = static BRQ
    v = 0
    for i 0 8192
      w = ld8 q i
      v = or v w
    end
    r = static BRR
    for i 0 16384
      w = ld8 r i
      v = or v w
    end
    call val 14 v
  end
endfn

fn b_cmd c:i64 k:i64 p:i64 n:i64 !os
  b = static BIN
  t = slice b p n
  x = static BTX
  if eq c 115
    call bridge_service_set k
    ret
  end
  if eq c 107
    v = call bridge_key_set k t
    call val 15 v
    ret
  end
  if eq c 109
    v = call bridge_model_set k t
    call val 16 v
    ret
  end
  if eq c 77
    d = slice x 0 64
    m = call bridge_model k d
    call blk 17 x m
    ret
  end
  if eq c 111
    v = call bridge_offer k t
    call val 18 v
    ret
  end
  if eq c 121
    call bridge_decide k
    ret
  end
  if eq c 116
    m = 0
    loop
      d = slice x 0 100
      v = call bridge_text d 100 m
      if eq v 0
        break
      end
      ; pages join to the whole message
      for i 0 v
        w = ld8 x i
        q = static CIN
        j = add m i
        st8 q j w
      end
      m = add m v
    end
    q = static CIN
    call blk 19 q m
    ret
  end
  if eq c 104
    call b_state
    ret
  end
  if eq c 102
    call bridge_forget
    ret
  end
  if eq c 120
    call bridge_drop
    ret
  end
  call b_more c k p n
endfn

fn main -> i64 !os
  call ag_init
  call bridge_init
  b = static BIN
  n = 0
  loop
    room = sub 65000 n
    if le room 0
      break
    end
    w = slice b n room
    r = syscall 0 0 w
    if le r 0
      break
    end
    n = add n r
  end
  p = 0
  while lt p n
    e = p
    while lt e n
      c = ld8 b e
      if eq c 10
        break
      end
      e = add e 1
    end
    c = ld8 b p
    q = add p 1
    k = 0
    while lt q e
      v = ld8 b q
      v = sub v 48
      if ugt v 9
        break
      end
      k = mul k 10
      k = add k v
      q = add q 1
    end
    if lt q e
      q = add q 1
    end
    m = call b_text q e
    call b_cmd c k q m
    p = add e 1
  end
  call flush
  ret 0
endfn
