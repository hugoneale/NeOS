; apps/cm_sys.p (compact P-Type): the Terminal's commands for this PC, its network, its settings, apps and windows, and for the Terminal itself.
; What the desktop measured is in sys_get. What only the kernel knows comes by mc_facts, and a question to the network goes by mc_net_ask
; (shell/machine.p; both only for the Terminal, right tm)
static CMSF 4096

; ---------------------------------------------------------------- this PC
fn cm_fact k:i64 -> i64
  f = static CMSF
  ret f.u64[k]
endfn
; the processor's name: 48 letters with zeros and blanks at their ends
fn out_cpu
  f = static CMSF
  if mc_facts(0, 0, f) == 0
    out("unknown")
    ret
  end
  a = 0
  e = 48
  while a < e
    if f[a] > 32
      break
    end
    a += 1
  end
  while e > a
    if f[e - 1] > 32
      break
    end
    e -= 1
  end
  was = 0
  for i a e
    if f[i] + was != 64
      out_c(f[i])
    end
    was = f[i]
  end
endfn
fn cm_measured -> i64
  if sys_get(SYS_OK) != 0
    ret 1
  end
  nsh_fail("nothing has been measured yet. Try again in a second")
  ret 0
endfn
fn out_mb v:i64
  if v >= 10240
    out_num((v + 512) / 1024)
    out(" GB")
    ret
  end
  out_num(v)
  out(" MB")
endfn
fn cm_account
  b = static CMSF
  n = mc_me(b)
  if n == 0
    out("neo")
  else
    out(slice(b, 0, n))
  end
endfn
fn cm_me win:i64
  if nsh_ok(0, 0) == 0
    ret
  end
  cm_account()
  out_nl()
endfn
fn cm_machine win:i64
  if nsh_ok(0, 0) == 0
    ret
  end
  b = static ATB
  n = atext(AT_TERM_VER)
  out_kv("system", slice(b, 0, n))
  n = atext(AT_TERM_HOSTNAME)
  out_kv("name", slice(b, 0, n))
  out_key("account")
  cm_account()
  out_nl()
  out_key("processor")
  out_cpu()
  out_nl()
  if sys_get(SYS_OK) != 0
    out_kn("cores", sys_get(SYS_CPUS))
    out_key("memory")
    out_mb(sys_get(SYS_RAM))
    out_nl()
    if sys_get(SYS_DISK) > 0
      out_key("drive")
      out_size(sys_get(SYS_DISKFREE) * 1024, 0)
      out(" free of ")
      out_size(sys_get(SYS_DISK) * 1024, 0)
      out_nl()
    end
  end
  out_key("screen")
  out_num(gget(G_W))
  out(" x ")
  out_num(gget(G_H))
  out_nl()
  out_key("running for")
  out_secs(cm_upsecs())
  out_nl()
endfn
fn cm_processor win:i64
  if nsh_ok(0, 0) * cm_measured() == 0
    ret
  end
  out_key("name")
  out_cpu()
  out_nl()
  out_kn("cores", sys_get(SYS_CPUS))
  if sys_get(SYS_MHZ) > 0
    out_key("speed")
    out_num(sys_get(SYS_MHZ))
    out_line(" MHz")
  end
  out_key("busy")
  out_num(sys_get(SYS_LOAD))
  out_line("%")
  f = static CMSF
  if mc_facts(0, 0, f) != 0
    v = f.u64[6]
    out_key("can do")
    w = "sse3\x00aes\x00avx\x00avx2\x00random numbers\x00virtual machines\x00"
    p = 0
    for i 0 6
      q = p
      while w[q] != 0
        q += 1
      end
      if v >> i & 1 != 0
        out(slice(w, p, q - p))
        out("  ")
      end
      p = q + 1
    end
    out_nl()
  end
endfn
; every task: its share of the processor, its memory, its name. how 1: in the order of memory
fn cm_tasklist how:i64
  n = tk_count()
  w = static CMA
  m = 0
  for i 0 n
    w.u64[i] = i
  end
  b = static CMN
  f = TK_CPU
  if how != 0
    f = TK_KIB
  end
  for i 1 n
    x = w.u64[i]
    j = i
    while j > 0
      if tk_get(w.u64[j - 1], f) >= tk_get(x, f)
        break
      end
      w.u64[j] = w.u64[j - 1]
      j -= 1
    end
    w.u64[j] = x
  end
  out_col(TLK_MUTED)
  out_line("  CPU %     memory  name")
  out_col(TLK_INK)
  for i 0 n
    x = w.u64[i]
    c = tk_get(x, TK_CPU)
    if c < 0
      out("      -")
    else
      out_numw(c / 10, 5)
      out_c(46)
      out_c(48 + c % 10)
    end
    k = tk_get(x, TK_KIB)
    if k > 0
      out_size(k * 1024, 11)
    else
      out_sp(10)
      out_c(45)
    end
    out_sp(2)
    l = tk_name(x, b)
    out(slice(b, 0, l))
    v = tk_get(x, TK_WIN)
    if v > 0
      out_col(TLK_MUTED)
      out("  window ")
      out_num(v)
      out_col(TLK_INK)
    end
    if tk_get(x, TK_STATE) == 3
      out("  (stopped)")
    end
    out_nl()
  end
endfn
fn cm_memory win:i64
  if nsh_ok(0, 0) * cm_measured() == 0
    ret
  end
  out_key("all")
  out_mb(sys_get(SYS_RAM))
  out_nl()
  out_key("in use")
  out_mb(sys_get(SYS_RAMUSED))
  out(", ")
  out_num(sys_get(SYS_RAMUSED) * 100 / imax(sys_get(SYS_RAM), 1))
  out_line("%")
  out_key("free")
  out_mb(sys_get(SYS_RAM) - sys_get(SYS_RAMUSED))
  out_nl()
  out_nl()
  cm_tasklist(1)
endfn
fn cm_tasks win:i64
  if nsh_ok(0, 0) == 0
    ret
  end
  cm_tasklist(0)
endfn
fn cm_gauge s:buf v:i64
  out_key(s)
  out_numw(v, 3)
  out("%  ")
  out_col(TLK_NAME)
  to1 = v * 30 / 100
  for i 0 to1
    out_c(35)
  end
  out_col(TLK_INK)
  out_nl()
endfn
fn cm_rate s:buf v:i64
  out_key(s)
  out_size(v, 9)
  out_line(" a second")
endfn
fn cm_load win:i64
  if nsh_ok(0, 0) * cm_measured() == 0
    ret
  end
  cm_gauge("processor", sys_get(SYS_LOAD))
  cm_gauge("memory", sys_get(SYS_RAMUSED) * 100 / imax(sys_get(SYS_RAM), 1))
  if sys_get(SYS_DISK) > 0
    cm_gauge("drive", 100 - sys_get(SYS_DISKFREE) * 100 / sys_get(SYS_DISK))
  end
  cm_rate("drive reads", sys_get(SYS_RDB))
  cm_rate("drive writes", sys_get(SYS_WRB))
  cm_rate("network in", sys_get(SYS_RXB))
  cm_rate("network out", sys_get(SYS_TXB))
endfn
static CMPN "\x86\x80Intel\n\xde\x10NVIDIA\n\x02\x10AMD graphics\n\x22\x10AMD\n\xec\x10Realtek\n\xe4\x14Broadcom\n\x8c\x16Qualcomm Atheros\n\xcb\x17Qualcomm\n\xc3\x14MediaTek\n\x36\x1bRed Hat\n\xf4\x1avirtio\n\x34\x12QEMU\n\xad\x15VMware\n\xee\x80VirtualBox\n\x4d\x14Samsung\n\xb7\x15SanDisk\n\x87\x19Phison\n\x5c\x1cSK hynix\n\x44\x13Micron\n\x21\x1bASMedia\n\x8a\x1dAmazon\n\xe0\x1aGoogle\n"
static CMPK "\x01\x01IDE controller\n\x01\x06SATA controller\n\x01\x08NVMe drive\n\x01\xffdrive controller\n\x02\x00wired network\n\x02\x80wireless network\n\x02\xffnetwork\n\x03\xffgraphics\n\x04\x03sound\n\x04\xffsound or video\n\x05\xffmemory\n\x06\x00processor bridge\n\x06\x01board\n\x06\x04bridge to a slot\n\x06\xffbridge\n\x07\xffserial port\n\x08\xffboard part\n\x09\xffinput\n\x0c\x03USB controller\n\x0c\x05board sensors\n\x0c\xffserial bus\n\x0d\xffwireless\n\x10\xffencryption\n\x11\xffsignal processor\n\x12\xffaccelerator\n"
fn cm_hex4 v:i64
  out_c(cm_hexdigit(v >> 12))
  out_c(cm_hexdigit(v >> 8))
  out_c(cm_hexdigit(v >> 4))
  out_c(cm_hexdigit(v))
endfn
; the words behind two bytes of a table: a and b, or a and 255 for any b. How many letters were written
fn out_known t:buf a:i64 b:i64 any:i64 -> i64
  n = len(t)
  i = 0
  while i < n
    e = i + 2
    while t[e] != 10
      e += 1
    end
    hit = 0
    if t[i] == a
      hit = is_eq(t[i + 1], b) + any * is_eq(t[i + 1], 255)
    end
    if hit != 0
      out(slice(t, i + 2, e - i - 2))
      ret e - i - 2
    end
    i = e + 1
  end
  ret 0
endfn
fn cm_hardware win:i64
  if nsh_ok(0, 0) == 0
    ret
  end
  f = static CMSF
  n = 0
  from = 0
  loop
    if mc_facts(2, from, f) == 0
      break
    end
    m = f.u64[0]
    if m == 0
      break
    end
    for i 0 m
      b = f.u64[1 + i * 3]
      id = f.u64[2 + i * 3]
      cl = f.u64[3 + i * 3]
      k = static CMPK
      l = out_known(k, cl >> 16 & 255, cl >> 8 & 255, 1)
      if l == 0
        out("other")
        l = 5
      end
      out_sp(imax(20 - l, 1))
      v = static CMPN
      l = out_known(v, id & 255, id >> 8 & 255, 0)
      if l == 0
        out("maker ")
        cm_hex4(id)
        l = 10
      end
      out_sp(imax(18 - l, 1))
      out_col(TLK_MUTED)
      cm_hex4(id)
      out_c(58)
      cm_hex4(id >> 16)
      out("  at ")
      out_num(b >> 8 & 255)
      out_c(46)
      out_num(b >> 3 & 31)
      out_c(46)
      out_num(b & 7)
      out_col(TLK_INK)
      out_nl()
      n += 1
    end
    from += m
  end
  if n == 0
    nsh_note("nothing to show here")
  end
endfn
static CMDK "virtual drive\nSATA drive\nNVMe drive\nIDE drive\nthe drive NeOS started from\ndrive\nUSB drive\n"
fn cm_drives win:i64
  if nsh_ok(0, 0) == 0
    ret
  end
  f = static CMSF
  if mc_facts(3, 0, f) == 0
    nsh_note("nothing to show here")
    ret
  end
  n = f.u64[0]
  t = static CMDK
  for i 0 n
    k = f.u64[1 + i * 2]
    out_numw(i + 1, 3)
    out_sp(2)
    out_size(f.u64[2 + i * 2] * 512, 12)
    out_sp(2)
    p = 0
    if btw(k, 1, 7) == 0
      k = 6
    end
    while k > 1
      if t[p] == 10
        k -= 1
      end
      p += 1
    end
    while t[p] != 10
      out_c(t[p])
      p += 1
    end
    out_nl()
  end
  if sys_get(SYS_DISK) > 0
    out_key("NeOS has")
    out_size(sys_get(SYS_DISK) * 1024, 0)
    out(", ")
    out_size(sys_get(SYS_DISKFREE) * 1024, 0)
    out_line(" free")
  end
endfn
fn cm_reports win:i64
  if nsh_ok(0, 1) * cm_isnums(1) == 0
    ret
  end
  d = vfs_find(files_path(AT_P_HOME), "Reports")
  g = static NSHG
  n = 0
  if d != 0
    n = vfs_list(d, slice(g, 0, 65536))
    cm_sortfiles(n, 2)
  end
  if n == 0
    nsh_note("nothing has gone wrong")
    ret
  end
  if arg_n() > 1
    k = arg_num(1)
    if btw(k, 1, n) == 0
      nsh_errk("there is no report ", 1)
      ret
    end
    if inp_add(g.u64[k - 1]) != 0
      out_in(0, inp_l())
    end
    ret
  end
  to2 = imin(n, 50)
  for i 0 to2
    out_numw(i + 1, 3)
    out_sp(2)
    cm_item(g.u64[i])
    out_nl()
  end
endfn

; ---------------------------------------------------------------- network
fn out_ip v:i64
  out_num(v >> 24 & 255)
  out_c(46)
  out_num(v >> 16 & 255)
  out_c(46)
  out_num(v >> 8 & 255)
  out_c(46)
  out_num(v & 255)
endfn
fn cm_ipline s:buf v:i64
  if v != 0
    out_key(s)
    out_ip(v)
    out_nl()
  end
endfn
fn cm_network win:i64
  if nsh_ok(0, 0) == 0
    ret
  end
  f = static CMSF
  if mc_facts(1, 0, f) == 0
    nsh_fail("there is no network here")
    ret
  end
  if f.u64[0] == 0
    out_kv("network", "not connected")
  else
    out_kv("network", "connected")
  end
  cm_ipline("address", f.u64[1])
  cm_ipline("mask", f.u64[2])
  cm_ipline("router", f.u64[3])
  cm_ipline("name server", f.u64[4])
  m = f.u64[6]
  if m != 0
    out_key("adapter")
    for i 0 6
      if i > 0
        out_c(58)
      end
      b = m >> ((5 - i) * 8) & 255
      out_c(cm_hexdigit(b >> 4))
      out_c(cm_hexdigit(b))
    end
    out_nl()
  end
endfn
fn cm_traffic win:i64
  if nsh_ok(0, 0) == 0
    ret
  end
  f = static CMSF
  if mc_facts(1, 0, f) == 0
    nsh_fail("there is no network here")
    ret
  end
  out_key("in")
  out_size(f.u64[12], 10)
  out_numw(f.u64[8], 10)
  out(" packets ")
  out_size(sys_get(SYS_RXB), 9)
  out_line(" a second")
  out_key("out")
  out_size(f.u64[11], 10)
  out_numw(f.u64[7], 10)
  out(" packets ")
  out_size(sys_get(SYS_TXB), 9)
  out_line(" a second")
  out_kn("lost", f.u64[9] + f.u64[10])
endfn
; 1 find the address of a name, 2 and ask it for an answer. The network thread does it, and the answer comes with a tick (cm_netdone)
fn cm_netask what:i64
  if nsh_ok(1, 1) == 0
    ret
  end
  if nq(NQ_TTY) == 0
    nsh_fail("the answer comes later, so it goes into no file and no other command")
    ret
  end
  p = static NSHAP
  n = arg_l(1)
  s = slice(p, arg_s(1), n)
  ok = btw(n, 1, 200)
  for i 0 n
    if nsh_isname(s[i]) + either(s[i], 46, 45) == 0
      ok = 0
    end
  end
  if ok == 0
    nsh_errk("not a name or an address: ", 1)
    ret
  end
  if mc_net_ask(what, s) == 0
    nsh_fail("the network is busy with another question, or there is none")
    ret
  end
  w = nq(NQ_WIN)
  njob_set(w, NJ_KIND, 5)
  njob_set(w, NJ_DUE, tick_real() + 900)
  nsh_note("asking")
endfn
fn cm_lookup win:i64
  cm_netask(1)
endfn
fn cm_ping win:i64
  cm_netask(2)
endfn
; the answer, when it is there: words 0 what came of it (0 not yet, 1 there, 2 no address, 3 no answer, 4 no network), 1 the address, 2 thousandths of a second
fn cm_netdone win:i64
  f = static CMSF
  r = mc_net_got(f)
  if r == 0
    if tick_real() > njob_get(win, NJ_DUE)
      njob_set(win, NJ_KIND, 0)
      nsh_fail("no answer")
    end
    ret
  end
  njob_set(win, NJ_KIND, 0)
  if r == 4
    nsh_fail("there is no network")
    ret
  end
  if r == 2
    nsh_fail("no address is known for that name")
    ret
  end
  nq_set(NQ_TTY, 1)
  out_ip(f.u64[1])
  if r == 3
    out(" does not answer. Many computers are set to keep quiet")
  end
  if f.u64[2] > 0
    out(" answers after ")
    if f.u64[2] < 11
      out("less than 10")
    else
      out_num(f.u64[2])
    end
    out(" ms")
  end
  out_nl()
  nsh_show(win)
endfn

; ---------------------------------------------------------------- settings
; what can be set here: its name, what kind it is (0 on or off, 1 a number, 2 on or off the other way round), its number (S_ in apps/sdk.p) and the least of it
static CMSE "dark\n\x00\x00\x00auto\n\x00\x13\x00bright\n\x01\x02\x14volume\n\x01\x03\x00sounds\n\x01\x1c\x00silent\n\x00\x1b\x00night\n\x00\x0f\x00messages\n\x00\x06\x00stillness\n\x00\x0a\x00contrast\n\x00\x0d\x00largetext\n\x00\x0e\x00tiles\n\x02\x2a\x00"
fn cm_setwhat i:i64
  if i == 0
    out_line("dark mode")
  end
  if i == 1
    out_line("light by day and dark by night")
  end
  if i == 2
    out_line("how bright the screen is, 20 to 100")
  end
  if i == 3
    out_line("how loud sounds are, 0 to 100")
  end
  if i == 4
    out_line("how loud NeOS itself is, 0 to 100")
  end
  if i == 5
    out_line("no sound at all")
  end
  if i == 6
    out_line("night light, warmer colours")
  end
  if i == 7
    out_line("messages in the corner")
  end
  if i == 8
    out_line("less movement")
  end
  if i == 9
    out_line("more contrast")
  end
  if i == 10
    out_line("larger text")
  end
  if i == 11
    out_line("tiles on the desktop")
  end
endfn
; where setting s is in CMSE: behind its name, or 0. CMSF word 500 is which one
fn cm_setat s:buf -> i64
  t = static CMSE
  f = static CMSF
  i = 0
  k = 0
  while i < len(t)
    e = i
    while t[e] != 10
      e += 1
    end
    if uw_eq(slice(t, i, e - i), e - i, s, len(s)) != 0
      f.u64[500] = k
      ret e + 1
    end
    i = e + 4
    k += 1
  end
  ret 0
endfn
fn cm_setsay at:i64
  t = static CMSE
  v = ss_get(t[at + 1])
  if t[at] == 1
    out_num(v)
    ret
  end
  if t[at] == 2
    v = v ^ 1
  end
  if v != 0
    out("on")
  else
    out("off")
  end
endfn
; give setting s the value of word k, or say what it is when there is no such word
fn cm_setto s:buf k:i64
  t = static CMSE
  p = static NSHAP
  at = cm_setat(s)
  if at == 0
    nsh_err("no such setting. setting alone lists them: ", s)
    ret
  end
  key = t[at + 1]
  was = ss_get(key)
  if k >= arg_n()
    cm_setsay(at)
    out_nl()
    ret
  end
  v = 0 - 1
  if arg_is(k, "on") + arg_is(k, "yes") != 0
    v = 1
  end
  if arg_is(k, "off") + arg_is(k, "no") != 0
    v = 0
  end
  if t[at] == 1
    if v >= 0
      nsh_errk("this one is a number, not ", k)
      ret
    end
    a = arg_s(k)
    n = arg_l(k)
    step = 0
    if n > 1
      if p[a] == 43
        step = 1
      end
      if p[a] == 45
        step = 0 - 1
      end
    end
    i = 0
    if step != 0
      i = 1
    end
    if i >= n
      nsh_usage()
      ret
    end
    for j i n
      if btw(p[a + j], 48, 57) == 0
        nsh_errk("not a number: ", k)
        ret
      end
    end
    v = nsh_num(slice(p, a + i, imin(n - i, 6)))
    if step != 0
      v = was + v * step
    end
    v = clamp(v, t[at + 2], 100)
  else
    if v < 0
      nsh_errk("on or off, not ", k)
      ret
    end
    if t[at] == 2
      v = v ^ 1
    end
  end
  if key == S_DARK
    ss_put(S_AUTO, 0)
  end
  ss_put(key, v)
  if ss_get(key) != v
    nsh_fail("the theme that is on does not have that")
  end
endfn
fn cm_setting win:i64
  if nsh_ok(0, 2) == 0
    ret
  end
  p = static NSHAP
  if arg_n() > 1
    cm_setto(slice(p, arg_s(1), arg_l(1)), 2)
    ret
  end
  t = static CMSE
  i = 0
  k = 0
  while i < len(t)
    e = i
    while t[e] != 10
      e += 1
    end
    out_col(TLK_NAME)
    out(slice(t, i, e - i))
    out_col(TLK_INK)
    out_sp(12 - e + i)
    at = nq(NQ_OUTL)
    cm_setsay(e + 1)
    out_sp(6 - nq(NQ_OUTL) + at)
    out_col(TLK_MUTED)
    cm_setwhat(k)
    i = e + 4
    k += 1
  end
endfn
fn cm_dark win:i64
  if nsh_ok(0, 1) == 0
    ret
  end
  if arg_is(1, "auto") != 0
    ss_put(S_AUTO, 1)
    ret
  end
  cm_setto("dark", 1)
endfn
fn cm_night win:i64
  if nsh_ok(0, 1) != 0
    cm_setto("night", 1)
  end
endfn
fn cm_bright win:i64
  if nsh_ok(0, 1) != 0
    cm_setto("bright", 1)
  end
endfn
fn cm_volume win:i64
  if nsh_ok(0, 1) == 0
    ret
  end
  if arg_is(1, "off") != 0
    ss_put(S_MUTE, 1)
    ret
  end
  if arg_n() > 1
    ss_put(S_MUTE, 0)
    if arg_is(1, "on") != 0
      ret
    end
  end
  if is_eq(arg_n(), 1) * is_ne(ss_get(S_MUTE), 0) != 0
    out("off, otherwise ")
  end
  cm_setto("volume", 1)
endfn

; ---------------------------------------------------------------- apps and windows
; the app that is called s, or whose name begins with it, or has it in it; 0 none
fn cm_app s:buf -> i64
  b = static CMN
  best = 0
  rank = 0
  for a 1 NAPPS
    n = app_name(a, b)
    if n > 0
      r = 0
      at = cm_where(slice(b, 0, n), 0, s, 0)
      if at >= 0
        r = 1
        if at == 0
          r = 2
          if n == len(s)
            r = 3
          end
        end
      end
      if r > rank
        rank = r
        best = a
      end
    end
  end
  ret best
endfn
fn cm_apps win:i64
  b = static CMN
  p = static NSHAP
  w = 24
  per = imax(term_cols(nq(NQ_WIN)) / w, 1)
  if nq(NQ_TTY) == 0
    per = 1
  end
  k = 0
  for a 1 NAPPS
    n = app_name(a, b)
    ok = is_gt(n, 0)
    if is_gt(arg_n(), 1) * ok != 0
      ok = cm_within(slice(b, 0, n), slice(p, arg_s(1), arg_l(1)))
    end
    if ok != 0
      out(slice(b, 0, n))
      k += 1
      if k % per == 0
        out_nl()
      else
        out_sp(imax(w - n, 1))
      end
    end
  end
  if k % per != 0
    out_nl()
  end
endfn
fn cm_open win:i64
  if arg_n() < 2
    nsh_usage()
    ret
  end
  p = static NSHAP
  f = 0
  if arg_n() == 2
    f = nsh_at(1)
  end
  if f != 0
    if vfs_kind(f) == VKIND_DIR
      app_open_file(A_FILES, f)
      ret
    end
    a = file_app(f)
    if file_kind(f) == 2
      a = A_IMG
    end
    app_open_file(a, f)
    ret
  end
  ; an app: its name may have several words
  n = nq(NQ_AP)
  m = arg_n()
  for k 1 m
    if k > 1
      nw_c(32)
    end
    nw_s(slice(p, arg_s(k), arg_l(k)))
  end
  s = slice(p, n, nq(NQ_AP) - n)
  a = cm_app(s)
  if a == 0
    nsh_err("there is no file and no app called ", s)
    ret
  end
  if launch(a) == 0
    nsh_fail("too many windows are open. Close one, then try again")
  end
endfn
fn cm_windows win:i64
  if nsh_ok(0, 0) == 0
    ret
  end
  tw_load()
  b = static CMN
  for i 1 WMAXW
    if tw_get(i, W_USED) != 0
      out_col(TLK_NAME)
      out_numw(i, 3)
      out_col(TLK_INK)
      out_sp(2)
      n = app_name(tw_get(i, W_APP), b)
      out(slice(b, 0, n))
      if tw_get(i, W_MIN) != 0
        out_col(TLK_MUTED)
        out("  put away")
        out_col(TLK_INK)
      end
      out_nl()
    end
  end
endfn
; the window that word 1 means: its number, or the name of its app; 0 and an error when there is none
fn cm_window -> i64
  p = static NSHAP
  tw_load()
  i = 0
  if arg_isnum(1) != 0
    i = arg_num(1)
    if btw(i, 1, WMAXW - 1) == 0
      i = 0
    end
  else
    s = slice(p, arg_s(1), arg_l(1))
    b = static CMN
    for k 1 WMAXW
      if tw_get(k, W_USED) != 0
        n = app_name(tw_get(k, W_APP), b)
        if cm_within(slice(b, 0, n), s) != 0
          i = k
        end
      end
    end
  end
  if i != 0
    if tw_get(i, W_USED) == 0
      i = 0
    end
  end
  if i == 0
    nsh_errk("there is no window ", 1)
  end
  ret i
endfn
fn cm_front win:i64
  if nsh_ok(1, 1) == 0
    ret
  end
  i = cm_window()
  if i != 0
    wm_restore(i)
    wm_raise(i)
  end
endfn
fn cm_close win:i64
  if nsh_ok(1, 1) == 0
    ret
  end
  i = cm_window()
  if i != 0
    wm_close(i)
  end
endfn
fn cm_exit win:i64
  wm_close(win & 15)
endfn

; ---------------------------------------------------------------- values and nicknames
; let a = b, let a b: where the value starts among the words, 0 and an error when the line is none of these
fn cm_valueat -> i64
  n = arg_n()
  if arg_is(2, "=") != 0
    if n < 4
      nsh_usage()
      ret 0
    end
    ret 3
  end
  if n < 3
    nsh_usage()
    ret 0
  end
  ret 2
endfn
; name=value as one word becomes two
fn cm_cutname
  p = static NSHAP
  t = static NSHAT
  if arg_n() < 2
    ret
  end
  a = arg_s(1)
  l = arg_l(1)
  for i 1 l
    if p[a + i] == 61
      n = t.u64[0]
      if n >= NSH_ARGS
        ret
      end
      k = n
      while k > 2
        for j 1 4
          t.u64[k * 3 + j] = t.u64[(k - 1) * 3 + j]
        end
        k -= 1
      end
      t.u64[0] = n + 1
      t.u64[5] = i
      t.u64[7] = a + i + 1
      t.u64[8] = l - i - 1
      t.u64[9] = 0
      if l - i - 1 == 0
        if n > 2
          arg_drop(2)
        end
      end
      ret
    end
  end
endfn
fn cm_wordsfrom k:i64 -> i64
  p = static NSHAP
  n = nq(NQ_AP)
  m = arg_n()
  for i k m
    if i > k
      nw_c(32)
    end
    nw_s(slice(p, arg_s(i), arg_l(i)))
  end
  ret n
endfn
fn cm_let win:i64
  if arg_n() == 1
    cm_values(NV_LET)
    ret
  end
  cm_cutname()
  k = cm_valueat()
  if k == 0
    ret
  end
  if cm_goodname(1) == 0
    ret
  end
  p = static NSHAP
  nm = slice(p, arg_s(1), arg_l(1))
  ; $n + 1 is worked out: whole numbers with + - * / % between them
  n = arg_n()
  sum = is_gt(n - k, 2) * ((n - k) % 2)
  for i k n
    if (i - k) % 2 == 0
      sum = sum * arg_isnum(i) * is_eq(arg_q(i), 0)
    else
      if arg_l(i) != 1
        sum = 0
      end
    end
  end
  if sum != 0
    v = mq_words(k)
    if mq(2) != 0
      nsh_fail("this is not a sum")
      ret
    end
    r = nv_num(NV_LET, nm, ftoi(v))
    ret
  end
  a = cm_wordsfrom(k)
  r = nv_set(NV_LET, nm, slice(p, a, nq(NQ_AP) - a))
endfn
fn cm_nick win:i64
  if arg_n() == 1
    cm_values(NV_NICK)
    ret
  end
  cm_cutname()
  k = cm_valueat()
  if k == 0
    ret
  end
  if cm_goodname(1) == 0
    ret
  end
  p = static NSHAP
  nm = slice(p, arg_s(1), arg_l(1))
  ; two names that have to keep their meaning, or nothing could be put right again
  if arg_is(1, "forget") + arg_is(1, "nick") != 0
    nsh_errk("this word keeps its own meaning: ", 1)
    ret
  end
  a = cm_wordsfrom(k)
  if nv_set(NV_NICK, nm, slice(p, a, nq(NQ_AP) - a)) != 0
    nsh_keep()
  end
endfn
fn cm_forget win:i64
  if nsh_ok(1, NSH_ARGS) == 0
    ret
  end
  p = static NSHAP
  v = static NSHV
  n = arg_n()
  kept = 0
  for k 1 n
    s = slice(p, arg_s(k), arg_l(k))
    found = 0
    for kind 1 4
      i = nv_find(kind, s)
      if i >= 0
        v[i * 256] = 0
        found = 1
        if kind != NV_LET
          kept = 1
        end
      end
    end
    if found == 0
      nsh_errk("nothing is called ", k)
    end
  end
  if kept != 0
    nsh_keep()
  end
endfn
fn cm_fail win:i64
  if arg_n() > 1
    p = static NSHAP
    a = cm_wordsfrom(1)
    nsh_fail(slice(p, a, nq(NQ_AP) - a))
  end
  nq_set(NQ_FAIL, 1)
endfn
; the line that is typed next is $answer (nsh_line)
fn cm_input win:i64
  if nq(NQ_TTY) == 0
    nsh_fail("input waits for you, so it stands alone in its line, without > or |")
    ret
  end
  if arg_n() > 1
    cm_outwords(1)
    out_nl()
  end
  nq_set(NQ_WAIT, NSH_FAR)
endfn
fn cm_nothing win:i64
endfn

; ---------------------------------------------------------------- help
fn cm_hpart c:i64 which:i64 -> i64
  ; where the usage (0) or what it does (1) of command c stands in CMH: start << 16 | length
  h = static CMH
  a = cmx(c)
  n = h[a] + h[a + 1] * 256
  if which != 0
    a += 2 + n
    n = h[a] + h[a + 1] * 256
  end
  ret (a + 2) << 16 | n
endfn
; one command: how it is written, and under it what it does. wide: both on one line
fn cm_helpone c:i64
  h = static CMH
  v = cm_hpart(c, 0)
  out_col(TLK_NAME)
  out(slice(h, v >> 16, v & 65535))
  out_col(TLK_INK)
  out_nl()
  v = cm_hpart(c, 1)
  a = v >> 16
  e = a + (v & 65535)
  room = imax(term_cols(nq(NQ_WIN)) - 6, 20)
  while a < e
    q = imin(a + room, e)
    if q < e
      while q > a
        if h[q] == 32
          break
        end
        q -= 1
      end
      if q == a
        q = imin(a + room, e)
      end
    end
    out_sp(4)
    out(slice(h, a, q - a))
    out_nl()
    a = q
    if a < e
      if h[a] == 32
        a += 1
      end
    end
  end
endfn
; the names of group g, or the words that stand for it (what 1)
fn cm_group g:i64 what:i64 -> i64
  t = static CMG
  p = 0
  to3 = g * 2 + what
  for i 0 to3
    p += 1 + t[p]
  end
  ret (p + 1) << 16 | t[p]
endfn
fn cm_helpgroup g:i64
  k = static CMK
  for c 0 CM_N
    if k[c * 2] == g
      cm_helpone(c)
    end
  end
endfn
fn cm_help win:i64
  t = static CMG
  k = static CMK
  b = static CMN
  p = static NSHAP
  if arg_n() == 1
    cols = term_cols(nq(NQ_WIN))
    for g 0 CMG_N
      v = cm_group(g, 0)
      out_col(TLK_MUTED)
      out(slice(t, v >> 16, v & 65535))
      out_sp(11 - (v & 65535))
      out_col(TLK_INK)
      x = 11
      for c 0 CM_N
        if k[c * 2] == g
          n = cm_name(c, b)
          if x + n + 2 > cols
            out_nl()
            out_sp(11)
            x = 11
          end
          out(slice(b, 0, n))
          out_sp(2)
          x += n + 2
        end
      end
      out_nl()
    end
    out_col(TLK_MUTED)
    out_line("help and a command, a group, or a Windows or Linux name says more")
    out_line("help pipes: how commands work together")
    out_col(TLK_INK)
    ret
  end
  if arg_is(1, "all") != 0
    for g 0 CMG_N
      v = cm_group(g, 1)
      out_nl()
      out_line(slice(t, v >> 16, v & 65535))
      cm_helpgroup(g)
    end
    ret
  end
  if arg_is(1, "pipes") != 0
    cm_helppipes()
    ret
  end
  m = arg_n()
  for i 1 m
    s = slice(p, arg_s(i), arg_l(i))
    r = nv_find(NV_NICK, s)
    found = 0
    if r >= 0
      kv = static NSHV
      out(s)
      out(" is your own name for: ")
      out_line(slice(kv, r * 256 + 26, nv_len(r)))
      found = 1
    end
    r = cm_find(s)
    if r >= 0
      if (r & 3) > 1
        out(s)
        out(" is ")
        n = cm_name(r >> 2, b)
        out(slice(b, 0, n))
        out_line(" in NeOS:")
      end
      cm_helpone(r >> 2)
      found = 1
    end
    for z 0 1
      for g 0 CMG_N
        v = cm_group(g, 0)
        if uw_eq(slice(t, v >> 16, v & 65535), v & 65535, s, len(s)) != 0
          cm_helpgroup(g)
          found = 1
        end
      end
    end
    if found == 0
      ; a word out of what a command does
      h = static CMH
      for c 0 CM_N
        v = cm_hpart(c, 1)
        if cm_within(slice(h, v >> 16, v & 65535), s) != 0
          cm_helpone(c)
          found = 1
        end
      end
    end
    if found == 0
      found = cm_none(s)
    end
    if found == 0
      nsh_errk("there is no command and no help for ", i)
    end
  end
endfn
fn cm_helppipes
  out_line("show a.txt | sift tea       what the first one says goes into the second")
  out_line("list > names.txt            into a file; >> adds to it, < takes from one")
  out_line("one ; two                   one after the other; && only if it went well, || only if not")
  out_line("*.txt  a?.txt               every file whose name fits")
  out_line("\"two words\"  'just $this'   belong together; in '...' nothing is filled in")
  out_line("$name  $here $home $today   the value of let; ~ is your home folder, @work a place")
  out_line("Tab completes, Up brings back a command, Ctrl+C stops what waits")
  out_line("A script is a file with one command on each line. # begins a note, $1 is its first word,")
  out_line("and if ... then, repeat ... do, each ... do and while ... do go on until a line says end")
endfn
fn cm_which win:i64
  if nsh_ok(1, NSH_ARGS) == 0
    ret
  end
  p = static NSHAP
  b = static CMN
  m = arg_n()
  for i 1 m
    s = slice(p, arg_s(i), arg_l(i))
    found = 0
    r = nv_find(NV_NICK, s)
    if r >= 0
      v = static NSHV
      out(s)
      out(": your own name for ")
      out_line(slice(v, r * 256 + 26, nv_len(r)))
      found = 1
    end
    r = cm_find(s)
    if r >= 0
      out(s)
      if (r & 3) == 0
        out_line(": a command")
      else
        if (r & 3) == 1
          out(": another name for ")
        end
        if (r & 3) == 2
          out(": the Windows name for ")
        end
        if (r & 3) == 3
          out(": the Linux name for ")
        end
        n = cm_name(r >> 2, b)
        out_line(slice(b, 0, n))
      end
      found = 1
    end
    a = cm_app(s)
    if a > 0
      n = app_name(a, b)
      if is_eq(n, len(s)) + is_eq(found, 0) != 0
        out(s)
        out(": the app ")
        out_line(slice(b, 0, n))
        found = 1
      end
    end
    if found == 0
      nsh_errk("nothing is called ", i)
    end
  end
endfn
fn cm_history win:i64
  w = nq(NQ_WIN)
  h = static THIST
  hn = tq_get(w, T_HN)
  from4 = imax(hn - 16, 0)
  for i from4 hn
    b = (w * 16 + i % 16) * 96
    out_col(TLK_MUTED)
    out_numw(i + 1, 4)
    out_col(TLK_INK)
    out_sp(2)
    out_line(slice(h, b, h[b + 95]))
  end
endfn

; ---------------------------------------------------------------- small things
; the large letters: 5 dots wide and 7 high, each line of 5 bits in a byte, from ! to Z
static CMBF hex 040404040400040a0a00000000000a0a1f0a1f0a0a040f140e051e04181902040813030c12140815120d0404000000000002040808080402080402020204080004150e1504000004041f040400000000000c04080000001f00000000000000000c0c000102040810000e11131519110e040c040404040e0e11010204081f1f02040201110e02060a121f02021f101e0101110e0608101e11110e1f0102040808080e11110e11110e0e11110f01020c000c0c000c0c00000c0c000c04080204081008040200001f001f0000080402010204080e1101020400040e11010d15150e0e1111111f11111e11111e11111e0e11101010110e1c12111111121c1f10101e10101f1f10101e1010100e11101711110f1111111f1111110e04040404040e0702020202120c111214181412111010101010101f111b1515111111111119151311110e11111111110e1e11111e1010100e11111115120d1e11111e1412110f10100e01011e1f0404040404041111111111110e11111111110a041111111515150a11110a040a11111111110a0404041f01020408101f
fn cm_banner win:i64
  if nsh_ok(0, NSH_ARGS) * cm_wordsin() == 0
    ret
  end
  f = static CMBF
  n = imin(inp_l(), 23)
  for y 0 7
    for i 0 n
      c = inp_at(i)
      if btw(c, 'a', 'z') != 0
        c -= 32
      end
      v = 0
      if btw(c, 33, 90) != 0
        v = f[(c - 33) * 7 + y]
      end
      if c > 31
        for x 0 5
          if v >> (4 - x) & 1 != 0
            out_c(35)
          else
            out_c(32)
          end
        end
        out_c(32)
      end
    end
    out_nl()
  end
endfn
static CMSY "A file you can find is worth two you remember.\nThe best backup is the one that was made yesterday.\nSlow is smooth, and smooth is fast.\nFirst make it work, then make it clear, then make it quick.\nNothing is as permanent as a file called temp.\nA good name saves a long note.\nWhoever asks twice learns once.\nEvery large program began as a small one that worked.\nThe shortest way through a folder is a good search.\nIf it is not written down, it did not happen.\nMeasure first. Guess later.\nA quiet machine is a happy machine.\nWhat you delete today you will look for tomorrow.\nSimple things stay.\nDo one thing at a time, and let the pipe do the rest.\nA password on paper is safe from everyone who is not in the room.\n"
fn cm_saying win:i64
  t = static CMSY
  n = 0
  for i 0 len(t)
    n += is_eq(t[i], 10)
  end
  k = cm_chance(n)
  p = 0
  while k > 0
    if t[p] == 10
      k -= 1
    end
    p += 1
  end
  while t[p] != 10
    out_c(t[p])
    p += 1
  end
  out_nl()
endfn
