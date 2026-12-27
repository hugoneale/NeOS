; Engram contract tests as a Linux program (tools/build_contracts.sh, read by tests/test_contracts.py). The first byte of the input
; chooses what is done; the rest is a memory file.
;   M  every line through eg_line, ct_memory and ct_text:  L <line is a memory> <it is a claim>, then  V <id> <value>  and  T <the line written back>
;   g  a node, an edge, an intent and an audit line written and read back as V lines
;   a  a node with no stamp   b  an intent stamped as stated   c  an intent from the user's own words   d  an intent that expires
;      before it starts   e  a second claim on one stamp   f  a claim read from empty memory: each must stop the program
static TO 65536
static TS 64
static GR 256
static EGT 8192
static EGS 512

fn to_c c !os
  s = static TS
  o = static TO
  n = s.u64[0]
  if n < 65000
    o[n] = c
    s.u64[0] = n + 1
  end
endfn

fn to_dec v !os
  if v < 0
    to_c(45)
    v = 0 - v
  end
  k = 1
  while v / k >= 10
    k = k * 10
  end
  while k > 0
    to_c(48 + v / k % 10)
    k = k / 10
  end
endfn

fn flush !os
  s = static TS
  o = static TO
  n = s.u64[0]
  p = 0
  while p < n
    q = n - p
    w = slice o p q
    r = syscall 1 1 w
    if r <= 0
      ret
    end
    p += r
  end
  s.u64[0] = 0
endfn

fn val id v !os
  to_c(86)
  to_c(32)
  to_dec(id)
  to_c(32)
  to_dec(v)
  to_c(10)
endfn

fn lines n !os
  m = static CTM
  o = static CTO
  x = static EGS
  p = 0
  while p < n
    r = eg_line(p, n)
    k = 0
    if r == 1
      k = ct_memory()
    end
    to_c(76)
    to_c(32)
    to_dec(r)
    to_c(32)
    to_dec(k)
    to_c(10)
    if k == 1
      at = get m Memory.at 0
      s = get m Memory.src 0
      c = get m Memory.conf 0
      e = get m Memory.epi 0
      val(1, raw(at))
      val(2, srckind(s))
      val(3, srcref(s))
      val(4, raw(c))
      val(5, raw(e))
      tl = ct_text()
      to_c(84)
      to_c(32)
      j = 0
      while j < tl
        to_c(o[j])
        j += 1
      end
      to_c(10)
    end
    p = x.u64[5]
  end
endfn

fn stamp_guess
  ct_stamp(time(1000), src(Src.model, 3), conf(640), epi(Epi.predicted))
endfn

fn main -> i64 !os
  t = static EGT
  g = static GR
  n = 0
  loop
    q = 8000 - n
    w = slice t n q
    r = syscall 0 0 w
    if r <= 0
      break
    end
    n += r
  end
  if n == 0
    ret 2
  end
  mode = t[0]
  if mode == 77
    k = 1
    while k < n
      t[k - 1] = t[k]
      k += 1
    end
    lines(n - 1)
    flush()
    ret 0
  end
  if mode == 103
    ct_stamp(time(5000), src(Src.told, 4), conf(Conf.max), epi(Epi.stated))
    ct_node(g, 0, 77, NodeKind.person, 4)
    c = get g Node.conf 0
    s = get g Node.src 0
    val(10, raw(c))
    val(11, srckind(s))
    ct_stamp(time(5000), src(Src.derived, 77), conf(700), epi(Epi.inferred))
    ct_edge(g, 32, 77, 78, Rel.likes)
    e = get g Edge.epi 32
    val(12, raw(e))
    val(13, g.u32[14])
    stamp_guess()
    ct_intent(g, 64, 9, 1234, time(1060))
    val(14, ct_intent_live(g, 64, time(1059)))
    val(15, ct_intent_live(g, 64, time(1060)))
    s = get g Intent.src 64
    val(16, srckind(s))
    ct_audit(g, 128, time(6000), src(Src.system, 1), AuditWhat.read)
    ct_audit_of(g, 128, 4)
    val(18, g.u64[18])
    at = get g Audit.at 128
    val(17, raw(at))
    flush()
    ret 0
  end
  if mode == 97
    ct_node(g, 0, 1, NodeKind.thing, 0)
  end
  if mode == 98
    ct_stamp(time(1000), src(Src.model, 3), conf(640), epi(Epi.stated))
    ct_intent(g, 64, 9, 1234, time(1060))
  end
  if mode == 99
    ct_stamp(time(1000), src(Src.told, 3), conf(640), epi(Epi.predicted))
    ct_intent(g, 64, 9, 1234, time(1060))
  end
  if mode == 100
    stamp_guess()
    ct_intent(g, 64, 9, 1234, time(1000))
  end
  if mode == 101
    stamp_guess()
    ct_node(g, 0, 1, NodeKind.thing, 0)
    ct_node(g, 32, 2, NodeKind.thing, 0)
  end
  if mode == 102
    c = get g Node.conf 0
    s = get g Node.src 0
    val(20, srckind(s))
  end
  val(99, 1)
  flush()
  ret 1
endfn
