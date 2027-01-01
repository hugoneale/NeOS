; tests/js_host.p: runs the script on its input, the way the browser's pages do, for tests/test_js.py. console.log writes a line.
static OUT 65552
static OUTN 8

fn jd_get o:i64 k:i64 -> i64
  ret JV_HOLE
endfn

fn jd_set o:i64 k:i64 v:i64 -> i64
  ret 0
endfn

fn jd_del o:i64 k:i64 -> i64
  ret 0
endfn

fn jd_keys o:i64 a:i64
  ret
endfn

fn jd_roots
  ret
endfn

fn jx_reported p:i64 !os
  jx_report(jh(jp(p) + JO_A))
endfn

fn jx_now -> i64 !os
  t = static JBYTES
  r = syscall 228 0 t
  ret t.u64[0] * 1000 + t.u64[1] / 1000000
endfn

fn jx_seed
  g = static JSEED
  g.u64[0] = 12345678901234567
  g.u64[1] = 98765432109876543
endfn

fn h_flush !os
  o = static OUT
  n = static OUTN
  a1_ = n.u64[0]
  s = slice o 0 a1_
  r = syscall 1 1 s
  n.u64[0] = 0
endfn

fn h_text v:i64 !os
  o = static OUT
  n = static OUTN
  m = js_len(v)
  i = 0
  while i < m
    e = jmin(i + 10000, m)
    if n.u64[0] > 32000
      h_flush()
    end
    a1_ = n.u64[0]
    a2_ = 65536 - n.u64[0]
    w = slice o a1_ a2_
    n.u64[0] = n.u64[0] + js_bytes(js_sub(v, i, e), w)
    i = e
  end
endfn

fn jl_log t:i64 a:i64 n:i64 -> i64 !os
  o = static OUT
  z = static OUTN
  for i 0 n
    if i != 0
      h_text(ja(JA_space))
    end
    v = js_st(a + i)
    if (v >> 48) == JT_SYM
      v = js_symshow(v)
    end
    v = js_str(v)
    if v == JV_EXC
      ret v
    end
    h_text(v)
  end
  o[z.u64[0]] = 10
  z.u64[0] = z.u64[0] + 1
  if z.u64[0] > 32000
    h_flush()
  end
  ret JV_UNDEF
endfn

fn jx_report e:i64 !os
  h_text(ja(JA_uncaught))
  jgs(JG_EXC, JV_UNDEF)
  v = js_str(e)
  if v == JV_EXC
    ret
  end
  h_text(v)
  h_text(ja(JA_linebreak))
endfn

; setTimeout of the host: what waits is run in the order of its time, at once
fn jl_timeout t:i64 a:i64 n:i64 -> i64
  l = jgl(JR_TIMERS)
  ja_push(l, jint(jarg_int(a, n, 1, 0) + jival(jgl(JR_CLOCK))))
  ja_push(l, jarg(a, n, 0))
  ret jint(ja_len(l))
endfn
const JR_TIMERS 65
const JR_CLOCK 66

fn main -> i64 !os
  b = static JSB
  n = 0
  loop
    s = slice b n 65536
    r = syscall 0 0 s
    if r <= 0
      break
    end
    n += r
  end
  jl_setup()
  jgs(JR_TIMERS, ja_new(0))
  jgs(JR_CLOCK, JV_INT0)
  js_keepsrc(n)
  f = jx_compile(n, 0)
  if f == 0
    jx_report(jgl(JG_EXC))
    h_flush()
    ret 1
  end
  r = jx_runpiece(f)
  if r == JV_EXC
    if jgl(JG_DEAD) == 0
      jx_report(jgl(JG_EXC))
    end
  end
  r = jx_jobs()
  loop
    l = jgl(JR_TIMERS)
    n = ja_len(l)
    best = -1
    i = 0
    while i < n
      if jl_get(l, i + 1) != JV_UNDEF
        if best < 0
          best = i
        else
          if jival(jl_get(l, i)) < jival(jl_get(l, best))
            best = i
          end
        end
      end
      i += 2
    end
    oc_ = 0
    if best < 0
      oc_ = 1
    end
    if oc_ == 0
      if jgl(JG_DEAD) != 0
        oc_ = 1
      end
    end
    if oc_ != 0
      break
    end
    f = jl_get(l, best + 1)
    jgs(JR_CLOCK, jl_get(l, best))
    r = jl_set(l, best + 1, JV_UNDEF)
    r = js_call0(f, JV_UNDEF)
    if r == JV_EXC
      if jgl(JG_DEAD) == 0
        jx_report(jgl(JG_EXC))
      end
    end
    r = jx_jobs()
  end
  if jgl(JG_DEAD) != 0
    h_text(ja(JA_dead))
    h_text(js_str(jint(jgl(JG_DEAD))))
    h_text(ja(JA_linebreak))
  end
  h_flush()
  ret 0
endfn
