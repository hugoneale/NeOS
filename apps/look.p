; apps/look.p: the interface as numbers that can be changed while it runs, by the user, by VEGA and by any agent (docs/LOOK.md).
; Every change goes the same way: a draft, checks (limits of apps/look.txt, and text that can be read on its background), then a trial of 20
; seconds that goes back by itself unless someone keeps it. Eight kept steps can be undone. What is kept stands in
; /home/neo/Interface/interface.txt, a plain "token = value" file that is read at start-up and can be edited, sent to someone or replaced.
; Nothing here is code: a wrong value can make NeOS ugly for 20 seconds, never broken.
const LK_TRIAL 600
; draft, in effect, before the trial; then 8 steps of undo. LK_W words each
const LK_W 48
static LKV 4224
const LKB_DRAFT 0
const LKB_NOW 48
const LKB_WAS 96
const LKB_UNDO 144
; 0 values are set up, 1 tick the trial ends at, or 0, 2 steps of undo kept, 3 number of changes so far, 4 whether the clock chose light or dark
; before the trial, 5 the accent was chosen by hand and the file still has the old one, 6 the height kept free for the dock when it was last looked at
static LKS 64
static LKT 2048
static LKN 16

fn lks k:i64 -> i64
  s = static LKS
  ret s.u64[k]
endfn

fn lks_set k:i64 v:i64
  s = static LKS
  s.u64[k] = v
endfn

fn lkv b:i64 k:i64 -> i64
  v = static LKV
  ret v.u64[b + k]
endfn

fn lkv_set b:i64 k:i64 x:i64
  v = static LKV
  v.u64[b + k] = x
endfn

; colours of its own for the sheet that is being drawn (shell/style.p): 0 on, 1 dark, 2 ink, 3 muted, 4 line, 5 card, 6 glass, 7 field, 8 accent
static LKO 80
fn lko_off
  o = static LKO
  o.u64[0] = 0
endfn
fn lko_set k:i64 v:i64
  o = static LKO
  o.u64[0] = 1
  o.u64[k + 1] = v
endfn
fn lko_on -> i64
  o = static LKO
  ret o.u64[0]
endfn
; whether what is drawn now stands on a dark sheet: whoever draws asks this. S_DARK is what the person chose for the desktop
fn st_dark -> i64
  o = static LKO
  if o.u64[0] != 0
    ret o.u64[1]
  end
  ret ss_get(S_DARK)
endfn
fn lko k:i64 -> i64
  o = static LKO
  if k <= LK_CARD
    ret o.u64[2 + k]
  end
  if k == LK_ACCENT
    ret o.u64[8]
  end
  if k == LK_GLASS
    ret o.u64[6]
  end
  if k == LK_FIELD
    ret o.u64[7]
  end
  ret 0 - 1
endfn
; what token k is now, or -1 when the theme decides
fn lk k:i64 -> i64
  if lko_on() != 0
    v = lko(k)
    if v >= 0
      ret v
    end
  end
  if lks(0) == 0
    ret 0 - 1
  end
  ; the text and card colours of a look were made for light or for dark: in the other mode the theme's own are used
  if lk_toned(k) != 0
    if lk_stale() != 0
      ret 0 - 1
    end
  end
  ret lkv(LKB_NOW, k)
endfn

; the colours that only fit light or only fit dark
fn lk_toned k:i64 -> i64
  if k <= LK_CARD
    ret 1
  end
  if k >= LK_GLASS
    if k <= LK_BAR
      ret 1
    end
  end
  ret 0
endfn

; light or dark was changed by hand since the look was put on
fn lk_stale -> i64
  d = lkv(LKB_NOW, LK_DARK)
  if d < 0
    ret 0
  end
  if d == ss_get(S_DARK)
    ret 0
  end
  ret 1
endfn

; an accent chosen by hand takes the place of the look's
fn lk_acc_off
  if lks(0) == 0
    ret
  end
  if lkv(LKB_NOW, LK_ACCENT) >= 0
    lkv_set(LKB_NOW, LK_ACCENT, 0 - 1)
    lkv_set(LKB_NOW, LK_ROOM, 0 - 1)
    lks_set(5, 1)
  end
endfn

fn lk_or k:i64 d:i64 -> i64
  v = lk(k)
  if v < 0
    ret d
  end
  ret v
endfn

fn lk_copy a:i64 b:i64
  for k 0 LK_W
    lkv_set(b, k, lkv(a, k))
  end
endfn

fn lk_init
  if lks(0) != 0
    ret
  end
  for i 0 11
    for k 0 LK_W
      lkv_set(i * LK_W, k, 0 - 1)
    end
  end
  lks_set(0, 1)
endfn

; dark and theme are settings of their own, so they are read from there and written back
fn lk_begin
  lk_init()
  if lk_stale() != 0
    if lkv(LKB_NOW, LK_HUE) >= 0
      ; a grown look has both: the same look, grown again for the other light
      lkv_set(LKB_NOW, LK_TONE, 100 - lkv(LKB_NOW, LK_TONE))
      lk_copy(LKB_NOW, LKB_DRAFT)
      gn_grow()
      lkv_set(LKB_DRAFT, LK_DARK, ss_get(S_DARK))
      ; a bar or a background with a look of its own keeps it in both lights
      for k LK_BAR_TOP LK_DOCK_SIZE
        lkv_set(LKB_DRAFT, k, lkv(LKB_NOW, k))
      end
      if imax(lkv(LKB_NOW, LK_OWN), 0) & 1 != 0
        for k LK_SCENE_A LK_PULSE
          lkv_set(LKB_DRAFT, k, lkv(LKB_NOW, k))
        end
        lkv_set(LKB_DRAFT, LK_OWN, 1)
      end
      lk_copy(LKB_DRAFT, LKB_NOW)
    else
      for k 0 4
        lkv_set(LKB_NOW, k, 0 - 1)
      end
      for k LK_GLASS LK_SCENE_A
        lkv_set(LKB_NOW, k, 0 - 1)
      end
    end
  end
  lkv_set(LKB_NOW, LK_DARK, ss_get(S_DARK))
  lkv_set(LKB_NOW, LK_THEME, ss_get(S_THEME))
  lkv_set(LKB_NOW, LK_TEXT_BIG, imin(ss_get(S_BIGTEXT), 1))
  lk_copy(LKB_NOW, LKB_DRAFT)
endfn

fn lk_apply
  if lkv(LKB_NOW, LK_THEME) != ss_get(S_THEME)
    ss_put(S_THEME, lkv(LKB_NOW, LK_THEME))
  end
  ; the clock would take a look's light or dark away again
  if lkv(LKB_NOW, LK_DARK) != ss_get(S_DARK)
    ss_put(S_AUTO, 0)
  end
  ; after the theme, because marble refuses dark
  ss_put(S_DARK, lkv(LKB_NOW, LK_DARK))
  if lkv(LKB_NOW, LK_TEXT_BIG) >= 0
    ss_put(S_BIGTEXT, lkv(LKB_NOW, LK_TEXT_BIG))
  end
  ; a dock of another height leaves another room to the windows
  tb = taskband()
  if lks(6) != tb
    if lks(6) + tb != 72
      wm_fit()
    end
    lks_set(6, tb)
  end
  ; a calm look moves slower and a lively one faster: 70 to 130 percent
  e = lkv(LKB_NOW, LK_ENERGY)
  if e < 0
    e = 50
  end
  mo_tempo_set(70 + e * 6 / 10)
  lks_set(3, lks(3) + 1)
endfn

; a value in the draft: 1 when it is allowed
fn lk_put k:i64 v:i64 -> i64
  if k < 0
    ret 0
  end
  if k >= LK_N
    ret 0
  end
  if v != 0 - 1
    if v < lk_min(k)
      ret 0
    end
    if v > lk_max(k)
      ret 0
    end
  else
    if k == LK_DARK
      ret 0
    end
    if k == LK_THEME
      ret 0
    end
  end
  lkv_set(LKB_DRAFT, k, v)
  ret 1
endfn

; contrast of two colours in tenths: 45 is what text needs
fn lk_contrast a:i64 b:i64 -> i64
  x = lk_lum(a) + 500
  y = lk_lum(b) + 500
  ret imax(x, y) * 10 / imin(x, y)
endfn

; luminance times 10000, with the screen's curve taken as x^2.2 between x^2 and x^3
fn lk_ch c:i64 -> i64
  c = c * 1000 / 255
  s = c * c / 1000
  q = s * c / 1000
  ret (s * 8 + q * 2) / 10
endfn

fn lk_lum c:i64 -> i64
  ret (lk_ch((c >> 16) & 255) * 2126 + lk_ch((c >> 8) & 255) * 7152 + lk_ch(c & 255) * 722) / 1000
endfn

; 0, or 1 + the first token in effect that makes something hard to read
fn lk_check -> i64
  if lkv(LKB_NOW, LK_DARK) != ss_get(S_DARK)
    ret 1 + LK_DARK
  end
  bg = th_card()
  if lk_contrast(th_ink(), bg) < 45
    ret 1 + LK_INK
  end
  if lk_contrast(th_muted(), bg) < 45
    ret 1 + LK_MUTED
  end
  ; buttons carry white text on the accent
  if lk_contrast(0xffffff, th_acc()) < 45
    if lkv(LKB_NOW, LK_ACCENT) >= 0
      ret 1 + LK_ACCENT
    end
  end
  ret 0
endfn

; try the draft. 0 when it is on, else 1 + the token that stands in the way, and nothing has changed
fn lk_go -> i64
  if lks(1) == 0
    lk_copy(LKB_NOW, LKB_WAS)
    lks_set(4, ss_get(S_AUTO))
  end
  ; one of the numbers a look is grown from has changed: its colours are worked out again
  if gn_changed() > gns(17)
    gn_grow()
  end
  lk_copy(LKB_DRAFT, LKB_NOW)
  lk_apply()
  bad = lk_check()
  if bad != 0
    lk_back()
    ret bad
  end
  lks_set(1, lk_now() + LK_TRIAL)
  ret 0
endfn

; to how it was before the trial
fn lk_back
  lk_copy(LKB_WAS, LKB_NOW)
  lk_apply()
  ss_put(S_AUTO, lks(4))
  lks_set(1, 0)
endfn

; the time in thirtieths of a second: by the computer's clock, or by the pictures drawn where there is none (the simulator)
fn lk_now -> i64
  if sys_get(SYS_SEC) != 0
    ret sys_get(SYS_SEC) * 30
  end
  ret gget(G_TICK)
endfn

; seconds a trial still has, or 0 when none is on: for a "Keep this look?" notice
fn lk_trial -> i64
  if lks(1) == 0
    ret 0
  end
  ret imax((lks(1) - lk_now() + 29) / 30, 1)
endfn

fn lk_tick
  if lks(1) != 0
    if lk_now() >= lks(1)
      lk_back()
    end
    ret
  end
  ; light, dark, theme or accent were changed by hand: what is kept in the file has to say the same, or the next start brings the old look back
  if lks(0) == 0
    ret
  end
  if lks(5) + lk_stale() != 0
    lks_set(5, 0)
    lk_begin()
    if lk_file(0) != 0
      lk_save()
    end
  end
endfn

; keep the look on trial: 1, or 0 when there is none
fn lk_keep -> i64
  if lks(1) == 0
    ret 0
  end
  lks_set(1, 0)
  n = lks(2)
  if n == 8
    for i 0 7
      lk_copy(LKB_UNDO + i * LK_W + LK_W, LKB_UNDO + i * LK_W)
    end
    n = 7
  end
  lk_copy(LKB_WAS, LKB_UNDO + n * LK_W)
  lks_set(2, n + 1)
  lk_save()
  ret 1
endfn

; end the trial, or take back the last kept change. 1 when something went back
fn lk_undo -> i64
  if lks(1) != 0
    lk_back()
    ret 1
  end
  n = lks(2)
  if n == 0
    ret 0
  end
  lk_copy(LKB_UNDO + n * LK_W - LK_W, LKB_NOW)
  lks_set(2, n - 1)
  lk_apply()
  lk_save()
  ret 1
endfn

fn lk_can_undo -> i64
  ret lks(1) + lks(2)
endfn

; ---------------------------------------------------------------- names and text
; the token called s, or -1
fn lk_find s:buf -> i64
  b = static ATB
  for k 0 LK_N
    n = atext(AT_LK_T0 + k)
    if uw_eq(b, n, s, len(s)) != 0
      ret k
    end
  end
  ret 0 - 1
endfn

; "12", "-1", "0x1f2a3c" or "#1f2a3c"; -9 for anything else
fn lk_num s:buf -> i64
  n = len(s)
  if n == 0
    ret 0 - 9
  end
  i = 0
  base = 10
  neg = 0
  if s[0] == 35
    base = 16
    i = 1
  end
  if s[0] == 45
    neg = 1
    i = 1
  end
  if n > 2
    if s[1] == 120
      base = 16
      i = 2
    end
  end
  if n - i > 8
    ret 0 - 9
  end
  if i >= n
    ret 0 - 9
  end
  v = 0
  while i < n
    c = s[i]
    d = 99
    if c >= 48
      if c <= 57
        d = c - 48
      end
    end
    c = c | 32
    if c >= 97
      if c <= 102
        d = c - 87
      end
    end
    if d >= base
      ret 0 - 9
    end
    v = v * base + d
    i += 1
  end
  if neg != 0
    v = 0 - v
  end
  ret v
endfn

; lines "token = value" into the draft; "#" starts a remark. 0, or the number of the first line that is wrong
fn lk_read s:buf -> i64
  n = len(s)
  i = 0
  ln = 0
  while i < n
    ln += 1
    a = i
    eq_ = 0
    while i < n
      if s[i] == 10
        break
      end
      if s[i] == 61
        if eq_ == 0
          eq_ = i
        end
      end
      i += 1
    end
    e = i
    i += 1
    while a < e
      if s[a] != 32
        break
      end
      a += 1
    end
    while e > a
      if s[e - 1] > 32
        break
      end
      e -= 1
    end
    if a < e
      if s[a] != 35
        if eq_ == 0
          ret ln
        end
        z = eq_
        while z > a
          if s[z - 1] != 32
            break
          end
          z -= 1
        end
        v0 = eq_ + 1
        while v0 < e
          if s[v0] != 32
            break
          end
          v0 += 1
        end
        nl = z - a
        nm = slice s a nl
        vl = e - v0
        vs = slice s v0 vl
        if lk_put(lk_find(nm), lk_num(vs)) == 0
          ret ln
        end
      end
    end
  end
  ret 0
endfn

; the look in effect as text into LKT; returns the length
fn lk_text -> i64
  t = static LKT
  b = static ATB
  p = 0
  for k 0 LK_N
    n = atext(AT_LK_T0 + k)
    for i 0 n
      t[p + i] = b[i]
    end
    p += n
    t[p] = 32
    t[p + 1] = 61
    t[p + 2] = 32
    p += 3
    v = lkv(LKB_NOW, k)
    if v < 0
      t[p] = 45
      t[p + 1] = 49
      p += 2
    else
      if lk_kind(k) == 0
        p = uw_utoa(t, p, v)
      else
        t[p] = 48
        t[p + 1] = 120
        p += 2
        for i 0 6
          d = (v >> (20 - i * 4)) & 15
          if d > 9
            d += 39
          end
          t[p] = 48 + d
          p += 1
        end
      end
    end
    t[p] = 10
    p += 1
  end
  ret p
endfn

; the file, made when it is not there; 0 when it cannot be
fn lk_file make:i64 -> i64
  b = static ATB
  n = atext(AT_LK_DIR)
  s = slice b 0 9
  home = afs_resolve(1, s)
  if home == 0
    ret 0
  end
  m = n - 10
  s = slice b 10 m
  d = vfs_find(home, s)
  if d == 0
    if make == 0
      ret 0
    end
    d = vfs_make(home, s, VKIND_DIR)
  end
  n = atext(AT_LK_FILE)
  s = slice b 0 n
  f = vfs_find(d, s)
  if f == 0
    if make != 0
      f = vfs_make(d, s, VKIND_FILE)
    end
  end
  ret f
endfn

fn lk_save
  f = lk_file(1)
  if f == 0
    ret
  end
  n = lk_text()
  t = static LKT
  vfs_trunc(f, 0)
  afs_write(f, 0, t, n)
endfn

; the draft from the file; 0, the line that is wrong, or -1 when there is no file
fn lk_from_file -> i64
  lk_begin()
  f = lk_file(0)
  if f == 0
    ret 0 - 1
  end
  t = static LKT
  n = afs_read(f, 0, t, 2048)
  s = slice t 0 n
  ret lk_read(s)
endfn

; at start-up, once the files are there: what was kept, if it still passes the checks
fn lk_start
  if lk_from_file() != 0
    ret
  end
  ; the colours in the file stand as they are, also one changed by hand after the look was grown
  for k LK_HUE LK_GLASS
    lkv_set(LKB_NOW, k, lkv(LKB_DRAFT, k))
  end
  ; bigger text is a setting with a place of its own, which may have changed since
  lkv_set(LKB_DRAFT, LK_TEXT_BIG, imin(ss_get(S_BIGTEXT), 1))
  if lk_go() == 0
    lks_set(1, 0)
  end
endfn

; ---------------------------------------------------------------- looks by name, and asking in words
; look i as the draft
fn lk_named i:i64
  lk_begin()
  ; a look by name is not a grown one
  for k LK_HUE LK_N
    if gn_shape(k) == 0
      lkv_set(LKB_DRAFT, k, 0 - 1)
    end
  end
  for k 0 LK_N
    v = lk_look(i, k)
    if v != 0 - 2
      lkv_set(LKB_DRAFT, k, v)
    end
  end
  ; a dark look asked for on marble, which has none: it comes with the lava
  if lkv(LKB_DRAFT, LK_DARK) == 1
    if lkv(LKB_DRAFT, LK_THEME) == 2
      lkv_set(LKB_DRAFT, LK_THEME, 0)
    end
  end
endfn

; does s say one of the known words? 0 no, 1 a look is on trial, 2 kept, 3 gone back, 4 nothing to go back to
fn lk_say s:buf -> i64
  n = len(s)
  if n > 200
    ret 0
  end
  b = static ATB
  low = static LKT
  for i 0 n
    c = s[i]
    if c >= 65
      if c <= 90
        c += 32
      end
    end
    low[i] = c
  end
  w = atext(AT_T_KEEP)
  if uw_eq(low, n, b, w) != 0
    if lk_keep() != 0
      ret 2
    end
    ret 0
  end
  if gn_back(low, n) != 0
    if lk_undo() != 0
      ret 3
    end
    ret 4
  end
  w = atext(AT_T_UNDO)
  if uw_eq(low, n, b, w) != 0
    if lk_undo() != 0
      ret 3
    end
    ret 4
  end
  ; "make it look like windows xp": the word look (or theme), and a look's own word
  w = atext(AT_T_C_LOOK)
  if uw_find(low, n, b, w) != 0
    for i 0 LK_LOOKS
      w = atext(AT_LK_W0 + i * 2)
      if uw_find(low, n, b, w) != 0
        lk_named(i)
        if lk_go() == 0
          ret 1
        end
      end
    end
  end
  ; any other words: "make it calmer and blue" (apps/gene.p). low holds the words in small letters
  ret gn_say(low, n)
endfn
