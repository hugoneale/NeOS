; apps/check.p: Program Check. A program from another system (a Windows .exe first of all) is opened here, not started: the window
; says what it is, what its list of Windows functions shows it can ask for, with the function that shows each point, and what is
; unusual about it (apps/pe.p reads the file; nothing in it is run). From here it can be moved to Quarantine, or started in a sealed
; box when it is of a kind the box can run (docs/WINAPPS.md, W.2 and W.4).
const C_INO 0       ; the file + 1
const C_TAB 1
const C_MSG 2       ; a line under the buttons: an app string + 1
; for the tests: what kind of file + 1, what it can ask for, what is unusual, and how the move went (1 moved, 2 not)
const C_FORM 3
const C_ASKS 4
const C_WARN 5
const C_MOVED 6
const C_MAY 7         ; what the user allows it + 1, as last shown
const CK_ROW 26
static CKB 256
; the file whose answer PES holds now + 1, and its size
static CKS 16

fn ck_init win:i64
  for k 0 8
    as_set(win, k, 0)
  end
endfn

fn ck_load win:i64 ino:i64
  as_set(win, C_INO, ino + 1)
  as_set(win, C_TAB, 0)
  as_set(win, C_MSG, 0)
  as_set(win, C_MOVED, 0)
  c = static CKS
  c.u64[0] = 0
endfn

; where the bytes of file ino lie in VD (a program outside the kernel has its own copy of the one file: prog/check.p)
fn ck_src ino:i64 -> i64
  ret vget(ino, V_OFF)
endfn

; 1 when PES holds the answer for this window's file
fn ck_scan win:i64 -> i64
  i = as_get(win, C_INO)
  if i == 0
    ret 0
  end
  ino = i - 1
  if vfs_kind(ino) != VKIND_FILE
    ret 0
  end
  c = static CKS
  sz = afs_size(ino)
  same = 0
  if c.u64[0] == i
    if c.u64[1] == sz
      same = 1
    end
  end
  if same == 0
    f = pe_scan(ck_src(ino), sz)
    c.u64[0] = i
    c.u64[1] = sz
  end
  as_set(win, C_FORM, pe_get(PE_FORM) + 1)
  as_set(win, C_ASKS, pe_get(PE_ASKS))
  as_set(win, C_WARN, pe_get(PE_WARN))
  ret 1
endfn

fn ck_qdir make:i64 -> i64
  q = files_path(AT_CK_QPATH)
  if q == 0
    if make != 0
      h = files_path(AT_P_HOME)
      nb = static ATB
      n = atext(AT_CK_QNAME)
      s = slice nb 0 n
      q = vfs_make(h, s, VKIND_DIR)
    end
  end
  ret q
endfn

fn ck_inq ino:i64 -> i64
  q = ck_qdir(0)
  if q == 0
    ret 0
  end
  ret vfs_is_under(ino, q)
endfn

; is this a program the sealed box can start: 64-bit Windows, a program, for the Terminal, and not .NET
fn ck_runs -> i64
  if pe_get(PE_FORM) != PEF_WIN
    ret 0
  end
  if pe_get(PE_MACH) != 2
    ret 0
  end
  if pe_get(PE_TYPE) != 1
    ret 0
  end
  if pe_get(PE_DOTNET) != 0
    ret 0
  end
  if pe_get(PE_SUB) != 3
    ret 0
  end
  ret 1
endfn

fn ck_click win:i64 hit:i64
  if hit >= 10
    if hit <= 12
      as_set(win, C_TAB, hit - 10)
    end
  end
  if hit == 20
    i = as_get(win, C_INO)
    if i != 0
      if ck_runs() != 0
        if bp_set(i - 1, (bp_get(i - 1) & 1) ^ 1) == 0
          as_set(win, C_MSG, AT_CK_PFAIL + 1)
        end
      end
    end
  end
  if hit == 3
    i = as_get(win, C_INO)
    if i != 0
      app_open_file(A_BOX, i - 1)
    end
  end
  if hit == 4
    i = as_get(win, C_INO)
    if i != 0
      q = ck_qdir(1)
      t = static CKB
      n = vfs_name(i - 1, t)
      s = slice t 0 n
      ok = 0
      if q != 0
        ok = vfs_move(i - 1, q, s)
      end
      if ok != 0
        as_set(win, C_MSG, AT_CK_MOVED + 1)
        as_set(win, C_MOVED, 1)
      else
        as_set(win, C_MSG, AT_CK_NOMOVE + 1)
        as_set(win, C_MOVED, 2)
      end
    end
  end
endfn

; text of the file into CKB, made safe to draw: v = place | letters << 32, letters of one byte (wide 0) or two. Its length
fn ck_text v:i64 wide:i64 -> i64
  b = static CKB
  o = v & 0xffffffff
  n = imin(v >> 32, 56)
  for i 0 n
    c = 0
    if wide != 0
      c = pe_u16(o + i * 2)
      if c == 0x2014
        c = 45
      end
      if c == 0x2013
        c = 45
      end
    else
      c = pe_u8(o + i)
    end
    if c < 32
      c = 63
    end
    if c > 126
      c = 63
    end
    b[i] = c
  end
  ret n
endfn

; the top: what the file calls itself, what it is, and who it says it is from
fn ck_head win:i64 x:i64 y:i64 w:i64
  ink = th_ink()
  mut = th_muted()
  b = static CKB
  tile(75, x, y, 44, PU_TEAL)
  n = ck_text(pe_get(PE_V_PROD), 1)
  if n == 0
    n = ck_text(pe_get(PE_V_DESC), 1)
  end
  if n == 0
    n = imin(vfs_name(as_get(win, C_INO) - 1, b), 56)
  end
  s = slice b 0 n
  a = dt(F_ROWT, x + 58, y, s, ink)
  form = pe_get(PE_FORM)
  k = AT_CK_F0 + form
  if form == PEF_WIN
    if pe_get(PE_TYPE) == 2
      k = AT_CK_F1L
    end
    if pe_get(PE_TYPE) == 3
      k = AT_CK_F1D
    end
    if pe_get(PE_DOTNET) != 0
      k = AT_CK_F1N
    end
  end
  a = dk(F_SMALL, x + 58, y + 26, k, mut)
  if form == PEF_WIN
    a += dk(F_SMALL, x + 58 + a, y + 26, AT_CK_M0 + pe_get(PE_MACH), mut)
    if pe_get(PE_TYPE) == 1
      sub = pe_get(PE_SUB)
      if sub == 2
        a += dk(F_SMALL, x + 58 + a, y + 26, AT_CK_S2, mut)
      end
      if sub == 3
        a += dk(F_SMALL, x + 58 + a, y + 26, AT_CK_S3, mut)
      end
    end
    n = ck_text(pe_get(PE_V_CO), 1)
    if n == 0
      a = dk(F_BODY, x, y + 62, AT_CK_NOFROM, ink)
    else
      a = dk(F_BODY, x, y + 62, AT_CK_FROM, ink)
      s = slice b 0 n
      a += dt(F_BODY, x + a, y + 62, s, th_acc_text())
    end
    k = AT_CK_UNPROVEN
    if pe_get(PE_SIGNED) != 0
      k = AT_CK_SIGNED
    end
    a = dk(F_SMALL, x, y + 86, k, mut)
  end
endfn

; what its imports show: one row for each kind, with the function (or the library) that showed it on the right
fn ck_asks x:i64 y:i64 w:i64
  ink = th_ink()
  mut = th_muted()
  b = static CKB
  asks = pe_get(PE_ASKS)
  k = AT_CK_ATLEAST
  if pe_get(PE_DOTNET) != 0
    k = AT_CK_DOTNET
  end
  a = dk(F_SMALL, x, y, k, mut)
  rows = 0
  for c 0 PEA_N
    if ((asks >> c) & 1) != 0
      rows += 1
    end
  end
  if rows == 0
    a = dk(F_BODY, x, y + 34, AT_CK_ANONE, ink)
    ret
  end
  edged(x, y + 28, w, rows * CK_ROW + 16, 10)
  ry = y + 36
  for c 0 PEA_N
    if ((asks >> c) & 1) != 0
      a = dk(F_BODY, x + 16, ry + 2, AT_CK_A0 + c, ink)
      v = pe_get(PE_EV + c * 2)
      if v == 0
        v = pe_get(PE_EV + c * 2 + 1)
      end
      n = ck_text(v, 0)
      s = slice b 0 n
      dsr(F_SMALL, x + w - 16, ry + 4, s, mut)
      ry += CK_ROW
    end
  end
  ; "30 libraries, 347 functions"
  ry += 16
  a = dnum(F_SMALL, x, ry, pe_get(PE_NDLL), mut)
  a += dk(F_SMALL, x + a, ry, AT_CK_LIBS, mut)
  a += dnum(F_SMALL, x + a, ry, pe_get(PE_NFN), mut)
  a += dk(F_SMALL, x + a, ry, AT_CK_FNS, mut)
endfn

; what the user lets it have, one switch each
fn ck_allow win:i64 x:i64 y:i64 w:i64
  ink = th_ink()
  mut = th_muted()
  ino = as_get(win, C_INO) - 1
  a = dk(F_SMALL, x, y, AT_CK_PINTRO, mut)
  edged(x, y + 28, w, 70, 10)
  a = dk(F_BODY, x + 16, y + 40, AT_CK_PFILES, ink)
  may = bp_get(ino) & 1
  as_set(win, C_MAY, may + 1)
  toggle(20, x + w - 62, y + 50, may)
  if ck_runs() == 0
    ux_off(x + w - 62, y + 50, 46, 26, T_W_WINBOX)
  end
  d = 0
  if may != 0
    d = bp_dir(ino, 0)
  end
  if d != 0
    a = dk(F_SMALL, x + 16, y + 66, AT_CK_PIN, mut)
    b = static CKB
    n = vfs_name(d, b)
    s = slice b 0 n
    a = dt(F_SMALL, x + 16 + a, y + 66, s, mut)
  else
    a = dk(F_SMALL, x + 16, y + 66, AT_CK_POFF, mut)
  end
  a = dk(F_SMALL, x, y + 114, AT_CK_PNOTE, mut)
endfn

; what is unusual about it, and what kind of installer it is
fn ck_warns x:i64 y:i64 w:i64
  ink = th_ink()
  mut = th_muted()
  warn = pe_get(PE_WARN)
  inst = pe_get(PE_INST)
  rows = 0
  for c 0 8
    if ((warn >> c) & 1) != 0
      rows += 1
    end
  end
  if inst != 0
    rows += 1
  end
  ry = y
  if rows == 0
    a = dk(F_BODY, x, ry, AT_CK_WNONE, ink)
    ry += 30
  else
    edged(x, y, w, rows * CK_ROW + 16, 10)
    ry = y + 8
    for c 0 8
      if ((warn >> c) & 1) != 0
        ic(60, x + 14, ry + 3, 18, pu_ink(PU_AMBER))
        a = dk(F_BODY, x + 42, ry + 2, AT_CK_W0 + c, ink)
        ry += CK_ROW
      end
    end
    if inst != 0
      ic(21, x + 14, ry + 3, 18, mut)
      a = dk(F_BODY, x + 42, ry + 2, AT_CK_I0 + inst, ink)
      ry += CK_ROW
    end
    ry += 24
  end
  a = dk(F_SMALL, x, ry, AT_CK_NOTSCAN, mut)
  a = dk(F_SMALL, x, ry + 22, AT_CK_BOX, mut)
endfn

fn ck_draw win:i64 x:i64 y:i64 w:i64 h:i64
  appcard(x, y, w, h)
  ink = th_ink()
  mut = th_muted()
  bx = x + 24
  bw = w - 48
  yy = y + TITLEH + 18
  by = y + h - 76
  if ck_scan(win) == 0
    tile(75, bx, yy, 44, PU_TEAL)
    a = dk(F_ROWT, bx + 58, yy, AT_CK_TITLE, ink)
    a = dk(F_SMALL, bx + 58, yy + 26, AT_CK_NONE, mut)
    btn(3, bx, by, 220, AT_CK_RUN)
    ux_off(bx, by, 220, 36, T_W_NOPROG)
    btn(4, bx + bw - 220, by, 220, AT_CK_QUAR)
    ux_off(bx + bw - 220, by, 220, 36, T_W_NOPROG)
    ret
  end
  ck_head(win, bx, yy, bw)
  tip_area(1, bx, yy, bw, 100)
  form = pe_get(PE_FORM)
  if form == PEF_WIN
    tab = as_get(win, C_TAB)
    segs(10, bx, yy + 120, (3 << 32) | 160, (AT_CK_TAB0 << 8) | tab)
    if tab == 0
      ck_asks(bx, yy + 172, bw)
    end
    if tab == 1
      ck_warns(bx, yy + 172, bw)
    end
    if tab == 2
      ck_allow(win, bx, yy + 172, bw)
    end
  else
    k = AT_CK_OTHER
    if form == 0
      k = AT_CK_NOTPROG
    end
    a = dk(F_BODY, bx, yy + 62, k, ink)
  end
  btn(3, bx, by, 220, AT_CK_RUN)
  if ck_runs() == 0
    ux_off(bx, by, 220, 36, T_W_WINBOX)
  else
    if ck_inq(as_get(win, C_INO) - 1) != 0
      ux_off(bx, by, 220, 36, T_W_QRUN)
    end
  end
  btn(4, bx + bw - 220, by, 220, AT_CK_QUAR)
  if ck_inq(as_get(win, C_INO) - 1) != 0
    ux_off(bx + bw - 220, by, 220, 36, T_W_INQUAR)
  end
  m = as_get(win, C_MSG)
  if m != 0
    dkr(F_SMALL, bx + bw, by + 44, m - 1, mut)
  end
endfn
