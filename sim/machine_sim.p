; sim/machine_sim.p (compact P-Type): what the Terminal's commands (apps/cm_sys.p) ask the kernel, answered by the simulator. Numbers made
; up once, so a test can compare them; the real ones come from shell/machine.p and boot/netask.p
static MCSR 8
static MCSN 32
static MCSP "Simulated processor"
fn mc_facts kind:i64 from:i64 o:buf -> i64
  if kind == 0
    w = static MCSP
    for i 0 48
      o[i] = 0
    end
    for i 0 19
      o[i] = w[i]
    end
    o.u64[6] = 19
    ret 56
  end
  if kind == 1
    for i 0 14
      o.u64[i] = 0
    end
    o.u64[0] = 3
    o.u64[1] = 0x0a00020f
    o.u64[2] = 0xffffff00
    o.u64[3] = 0x0a000202
    o.u64[4] = 0x0a000203
    o.u64[6] = 0x563412005452
    o.u64[7] = 12
    o.u64[8] = 34
    o.u64[11] = 2048
    o.u64[12] = 4096
    ret 112
  end
  if kind == 2
    o.u64[0] = 0
    if from == 0
      o.u64[0] = 2
      o.u64[1] = 8
      o.u64[2] = 0x1db68086
      o.u64[3] = 0x060000
      o.u64[4] = 24
      o.u64[5] = 0x1000144d
      o.u64[6] = 0x010802
    end
    ret 56
  end
  o.u64[0] = 2
  o.u64[1] = 3
  o.u64[2] = 2097152
  o.u64[3] = 7
  o.u64[4] = 65536
  ret 40
endfn
fn mc_random o:buf -> i64
  s = static MCSR
  n = imin(len(o), 1024)
  for i 0 n
    x = s.u64[0] * 6364136223846793005 + 1442695040888963407
    s.u64[0] = x
    o[i] = x >> 40
  end
  ret n
endfn
; one name is known here; everything answers after 20 ms but the address that ends in 9
fn mc_net_ask what:i64 s:buf -> i64
  q = static MCSN
  q.u64[0] = 2
  q.u64[1] = 0
  q.u64[2] = 0
  if uw_eq(s, len(s), "gateway.local", 13) != 0
    q.u64[0] = 1
    q.u64[1] = 0x0a000202
  end
  if s[len(s) - 1] == 57
    q.u64[0] = 1
    q.u64[1] = 0x0a000209
    if what == 2
      q.u64[0] = 3
    end
    ret 1
  end
  if what == 2
    if q.u64[0] == 1
      q.u64[2] = 21
    end
  end
  ret 1
endfn
fn mc_net_got o:buf -> i64
  q = static MCSN
  o.u64[1] = q.u64[1]
  o.u64[2] = q.u64[2]
  ret q.u64[0]
endfn
; here everything is there from the start
fn mc_room s:buf e:buf -> i64
  ret 1
endfn
fn mc_me o:buf -> i64
  n = atext(AT_TERM_WHOAMI)
  b = static ATB
  for i 0 n
    o[i] = b[i]
  end
  ret n
endfn
fn cm_clipout
  c = static CLIP
  n = clip_len()
  for i 0 n
    out_c(c[i])
  end
  if n > 0
    if c[n - 1] != 10
      out_nl()
    end
  end
endfn
