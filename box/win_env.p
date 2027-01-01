; box/win_env.p: what a program may know of the computer it runs on, and single keys (after box/win_in.p). The environment is the same
; for every program and says nothing about the person or the machine (the words are in tools/genwin.py); what the program changes
; is its own. A key goes to the program as it is pressed once it asks for keys (_getch, _kbhit), a line with Enter otherwise.
; The file that includes this one brings, beside those of box/win_in.p, wh_inkey (keys go in one by one from now on; 1: the
; program waits for one) and wh_cls (what was written is wiped away).
;
; the block at WB_ENV: the addresses of the strings NAME=value, with a 0 after the last, then where the program says it stands, then
; "Press any key", then the strings it begins with
const WE_MAX 63
const WE_SELF 512
const WE_PAUSE 544
const WE_TEXT 584

; before the program starts; 1 when there is no room
fn wb_envinit -> i64 !hw !os
  s = static WB
  e = wb_alloc(2048, 16)
  if e == 0
    ret 1
  end
  wb_zero(e, 2048)
  s.u64[WB_ENV] = e
  wb_envtext(e + WE_SELF)
  a = e + WE_TEXT
  k = 0
  while wg8(a) != 0
    wp64(e + k * 8, a)
    k += 1
    while wg8(a) != 0
      a += 1
    end
    a += 1
  end
  ; __initenv, _environ, _acmdln, _wcmdln
  d = s.u64[WB_TEB] + 4096
  wp64(d + 0xa18, e)
  wp64(d + 0xa20, e)
  wp64(d + 0xa28, s.u64[WB_CMD])
  wp64(d + 0xa30, s.u64[WB_CMD] + 512)
  ret 0
endfn

; letter i of the text at a, of bytes (w 1) or of 16-bit letters (w 2)
fn we_ch a:i64 i:i64 w:i64 -> i64 !hw
  if w == 1
    ret wg8(a + i)
  end
  c = wg16(a + i * 2)
  if c u> 126
    c = 63
  end
  ret c
endfn

fn we_len a:i64 w:i64 -> i64 !hw
  for i 0 4096
    if we_ch(a, i, w) == 0
      ret i
    end
  end
  ret 4096
endfn

fn we_up c:i64 -> i64
  if c - 97 u< 26
    ret c - 32
  end
  ret c
endfn

; which of the strings has the name at q (it ends with 0 or =); -1 none. Capitals make no difference
fn we_find q:i64 w:i64 -> i64 !hw
  e = wb_get(WB_ENV)
  for k 0 WE_MAX
    p = wg64(e + k * 8)
    if p == 0
      ret -1
    end
    i = 0
    x = 0
    y = 0
    while i < 256
      x = we_up(wg8(p + i))
      y = we_up(we_ch(q, i, w))
      if y == 61
        y = 0
      end
      if y == 0 break
      if x != y break
      i += 1
    end
    if y == 0
      if x == 61
        if i > 0
          ret k
        end
      end
    end
  end
  ret -1
endfn

; where the value in string k begins
fn we_val k:i64 -> i64 !hw
  p = wg64(wb_get(WB_ENV) + k * 8)
  for i 0 256
    if wg8(p + i) == 61
      ret p + i + 1
    end
  end
  ret p
endfn

; the name at q gets the value at v; no value (v 0, or an empty one) takes it out. 1 when that went well
fn we_set q:i64 v:i64 w:i64 -> i64 !hw !os
  e = wb_get(WB_ENV)
  n = 0
  while n < 256
    c = we_ch(q, n, w)
    if c == 0 break
    if c == 61 break
    n += 1
  end
  if n == 0
    ret 0
  end
  if n == 256
    ret 0
  end
  m = 0
  if v != 0
    m = we_len(v, w)
  end
  k = we_find(q, w)
  if m == 0
    if k >= 0
      while k < WE_MAX
        wp64(e + k * 8, wg64(e + k * 8 + 8))
        k += 1
      end
    end
    ret 1
  end
  if k < 0
    k = 0
    while wg64(e + k * 8) != 0
      k += 1
      if k >= WE_MAX
        ret 0
      end
    end
    wp64(e + k * 8 + 8, 0)
  end
  p = wb_alloc(n + m + 2, 16)
  if p == 0
    ret 0
  end
  for i 0 n
    wp8(p + i, we_ch(q, i, w))
  end
  wp8(p + n, 61)
  for i 0 m
    wp8(p + n + 1 + i, we_ch(v, i, w))
  end
  wp8(p + n + 1 + m, 0)
  wp64(e + k * 8, p)
  ret 1
endfn

; the text at a (bytes) into the program's n letters at b: how many letters it has, or how many are needed when they do not fit
fn we_give a:i64 b:i64 n:i64 w:i64 -> i64 !hw
  m = we_len(a, 1)
  if m >= n
    ret m + 1
  end
  if wg_ok(b, (m + 1) * w) == 0
    ret 0
  end
  k = m + 1
  for i 0 k
    c = wg8(a + i)
    wp8(b + i * w, c)
    if w == 2
      wp8(b + i * 2 + 1, 0)
    end
  end
  ret m
endfn

; a copy of the value in string k for the program, of 16-bit letters
fn we_wide k:i64 -> i64 !hw !os
  a = we_val(k)
  n = we_len(a, 1) + 1
  b = wb_alloc(n * 2, 16)
  if b != 0
    x = we_give(a, b, n, 2)
  end
  ret b
endfn

; one key: the letter, or -1 when there is none yet and the program has been put aside
fn we_key f:i64 -> i64 !hw !os
  c = static WBC
  if wy_n() == 0
    if wh_inend() != 0
      ret 3
    end
    wh_inkey(1)
    c.u64[16] = c.u64[16] - 2
    r = wq_wait(WK_IN, wh_inn(), 0, -1, f)
    ret -1 - r
  end
  v = wy_at(0)
  wy_drop(1)
  ; Enter from a line that was typed before
  if v == 13
    if wy_n() != 0
      if wy_at(0) == 10
        wy_drop(1)
      end
    end
  end
  ret v
endfn

; is the text at a the command `v` (its first letters, n of them) and nothing or a blank after it?
fn we_cmd a:i64 v:i64 n:i64 -> i64 !hw
  for i 0 n
    if (wg8(a + i) | 32) != (v >> (i * 8)) & 255
      ret 0
    end
  end
  c = wg8(a + n)
  if c == 0
    ret 1
  end
  if c == 32
    ret 1
  end
  ret 0
endfn

fn we_system f:i64 -> i64 !hw !os
  c = static WBC
  s = static WYS
  a = c.u64[13]
  if a == 0
    ret wf_ret(0)
  end
  if wg_ok(a, 1) == 0
    ret wb_bad(a)
  end
  ; pause
  if we_cmd(a, 0x6573756170, 5) != 0
    p = wb_get(WB_ENV) + WE_PAUSE
    if s.u64[11] == 0
      s.u64[11] = 1
      wb_outn(p, 32)
    end
    k = we_key(f)
    if k < 0
      ret -1 - k
    end
    s.u64[11] = 0
    wb_outn(p + 32, 1)
    ret wf_ret(0)
  end
  ; cls
  if we_cmd(a, 0x736c63, 3) != 0
    wh_cls()
    ret wf_ret(0)
  end
  ; there is no other command, and no other program to start
  ret wf_ret(1)
endfn

fn we_keys f:i64 -> i64 !hw !os
  c = static WBC
  s = static WB
  if f == WBF_SYSTEM
    ret we_system(f)
  end
  m = 0
  if f == WBF_U_GETCH
    m = 1
  end
  if f == WBF_U_GETCHE
    m = 2
  end
  if m != 0
    k = we_key(f)
    if k < 0
      ret -1 - k
    end
    if m == 2
      o = s.u64[WB_TEB] + 4096 + 0xd20
      wp8(o, k)
      wb_out(o, 1)
    end
    ret wf_ret(k)
  end
  if f == WBF_U_KBHIT
    wh_inkey(0)
    r = 0
    if wy_n() != 0
      r = 1
    end
    ret wf_ret(r)
  end
  if f == WBF_U_PUTCH
    o = s.u64[WB_TEB] + 4096 + 0xd20
    wp8(o, c.u64[13])
    wb_out(o, 1)
    ret wf_ret(c.u64[13] & 255)
  end
  if f == WBF_U_UNGETCH
    y = static WYS
    y.u64[0] = (c.u64[13] & 255) + 1
    ret wf_ret(c.u64[13] & 255)
  end
  if f == WBF_FLUSH_CONSOLE_INPUT_BUFFER
    wh_indrop(wh_inn())
    ret wf_ret(1)
  end
  ret 0
endfn

fn we_vars f:i64 -> i64 !hw !os
  c = static WBC
  a0 = c.u64[13]
  a1 = c.u64[12]
  a2 = c.u64[7] & 0xffffffff
  e = wb_get(WB_ENV)
  w = 0
  if f == WBF_GETENV
    w = 1
  end
  if f == WBF_U_WGETENV
    w = 2
  end
  if w != 0
    k = we_find(a0, w)
    if k < 0
      ret wf_ret(0)
    end
    if w == 2
      ret wf_ret(we_wide(k))
    end
    ret wf_ret(we_val(k))
  end
  if f == WBF_U_PUTENV
    w = 1
  end
  if f == WBF_U_WPUTENV
    w = 2
  end
  if w != 0
    ; NAME=value in one
    i = 0
    while i < 256
      x = we_ch(a0, i, w)
      if x == 0
        ret wf_ret(0xffffffff)
      end
      if x == 61 break
      i += 1
    end
    ret wf_ret0(we_set(a0, a0 + (i + 1) * w, w))
  end
  if f == WBF_U_PUTENV_S
    if we_set(a0, a1, 1) != 0
      ret wf_ret(0)
    end
    ret wf_ret(22)
  end
  if f == WBF_SET_ENVIRONMENT_VARIABLE_A
    w = 1
  end
  if f == WBF_SET_ENVIRONMENT_VARIABLE_W
    w = 2
  end
  if w != 0
    r = we_set(a0, a1, w)
    if r == 0
      wf_err(87)
    end
    ret wf_ret(r)
  end
  if f == WBF_GET_ENVIRONMENT_VARIABLE_A
    w = 1
  end
  if f == WBF_GET_ENVIRONMENT_VARIABLE_W
    w = 2
  end
  if w != 0
    k = we_find(a0, w)
    if k < 0
      wf_err(203)
      ret wf_ret(0)
    end
    ret wf_ret(we_give(we_val(k), a1, a2, w))
  end
  if f == WBF_GET_ENVIRONMENT_STRINGS
    w = 1
  end
  if f == WBF_GET_ENVIRONMENT_STRINGS_W
    w = 2
  end
  if w != 0
    n = 2
    for k 0 WE_MAX
      p = wg64(e + k * 8)
      if p == 0 break
      n = n + we_len(p, 1) + 1
    end
    b = wb_alloc(n * w, 16)
    if b == 0
      ret wf_ret(0)
    end
    wb_zero(b, n * w)
    o = b
    for k 0 WE_MAX
      p = wg64(e + k * 8)
      if p == 0 break
      m = we_len(p, 1) + 1
      x = we_give(p, o, m, w)
      o = o + m * w
    end
    ret wf_ret(b)
  end
  if f == WBF_FREE_ENVIRONMENT_STRINGS_A
    w = 1
  end
  if f == WBF_FREE_ENVIRONMENT_STRINGS_W
    w = 1
  end
  if w != 0
    ret wf_ret(wb_free(a0))
  end
  ret 0
endfn

; questions about the machine and the program itself
fn wb_env f:i64 -> i64 !hw !os
  c = static WBC
  s = static WB
  a0 = c.u64[13]
  a1 = c.u64[12]
  r = we_vars(f)
  if r != 0
    ret r
  end
  r = we_keys(f)
  if r != 0
    ret r
  end
  w = 0
  if f == WBF_GET_MODULE_FILE_NAME_A
    w = 1
  end
  if f == WBF_GET_MODULE_FILE_NAME_W
    w = 2
  end
  if w != 0
    if a0 != 0
      if a0 != s.u64[WB_IMG]
        wf_err(126)
        ret wf_ret(0)
      end
    end
    n = c.u64[7] & 0xffffffff
    r = we_give(s.u64[WB_ENV] + WE_SELF, a1, n, w)
    if r > n
      wf_err(122)
      r = 0
    end
    ret wf_ret(r)
  end
  if f == WBF_GET_STARTUP_INFO_A
    w = 1
  end
  if f == WBF_GET_STARTUP_INFO_W
    w = 1
  end
  if w != 0
    if wg_ok(a0, 104) == 0
      ret wb_bad(a0)
    end
    wb_zero(a0, 104)
    wp32(a0, 104)
    ret wf_ret(0)
  end
  if f == WBF_LOCAL_ALLOC
    w = 1
  end
  if f == WBF_GLOBAL_ALLOC
    w = 1
  end
  if w != 0
    r = wb_alloc(a1, 16)
    if r != 0
      if (a0 & 0x40) != 0
        wb_zero(r, a1)
      end
    end
    ret wf_ret(r)
  end
  if f == WBF_LOCAL_FREE
    w = 1
  end
  if f == WBF_GLOBAL_FREE
    w = 1
  end
  if w != 0
    if a0 != 0
      if wb_free(a0) == 0
        ret wf_ret(a0)
      end
    end
    ret wf_ret(0)
  end
  if f == WBF_GET_VERSION
    ; Windows 10, 19045
    ret wf_ret(0x4a65000a)
  end
  if f == WBF_GET_VERSION_EX_A
    w = 148
  end
  if f == WBF_GET_VERSION_EX_W
    w = 276
  end
  if w != 0
    if wg_ok(a0, w) == 0
      ret wb_bad(a0)
    end
    if wg32(a0) < w
      wf_err(122)
      ret wf_ret(0)
    end
    wb_zero(a0 + 4, w - 4)
    wp32(a0 + 4, 10)
    wp32(a0 + 12, 19045)
    wp32(a0 + 16, 2)
    ret wf_ret(1)
  end
  if f == WBF_IS_DEBUGGER_PRESENT
    ret wf_ret(0)
  end
  if f == WBF_OUTPUT_DEBUG_STRING_A
    ret wf_ret(0)
  end
  if f == WBF_OUTPUT_DEBUG_STRING_W
    ret wf_ret(0)
  end
  if f == WBF_IS_PROCESSOR_FEATURE_PRESENT
    ; SSE, SSE2
    r = 0
    if (a0 & 0xffffffff) == 6
      r = 1
    end
    if (a0 & 0xffffffff) == 10
      r = 1
    end
    ret wf_ret(r)
  end
  ret 0
endfn
