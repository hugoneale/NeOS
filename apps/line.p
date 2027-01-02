; apps/line.p: the line of text every app and the desktop types into. Compact P-Type.
; An app keeps its text in a buffer and its length in a cell, and for a key calls n = ln_edit(b, n, cap, c), or ln_secret for a password.
; It draws with tfield, sfield or field_text (apps/sdk.p). Everything else is here, once: the caret, what is selected, Ctrl+A, C, X and V,
; Shift and Ctrl with the arrows, Home and End.
;
; Only one line has the keys at a time, so there is one caret. It belongs to the text it was last set for: LN keeps that text's length and a
; sum over its bytes, and any other text (another field, or one the app has filled in or emptied) starts with the caret at its end.
; Text is UTF-8: a letter is one to four bytes, and the caret never stands inside one.
; LN: 0 the modifiers of the key being handled, 1 the caret, 2 the other end of what is selected (the caret: nothing is), 3 the length and
; 4 the sum of the text, 5 whether it is a secret. Where it was drawn last: 6 x, 7 y, 8 the font, 9 its first byte that is shown, 10 how wide,
; 11 how many bytes, 14 the length and 15 the sum of all of it, 12 while a text of several lines is being changed, 13 where the caret is, + 1, when the app keeps it. LNT holds those bytes, for the pointer
static LN 128
static LNT 2048
const LN_CHAR 16777216      ; a key that is a letter by its Unicode number: LN_CHAR | number
; 1 when v is a or b
fn either v:i64 a:i64 b:i64 -> i64
  if v == a
    ret 1
  end
  if v == b
    ret 1
  end
  ret 0
endfn
fn ln k:i64 -> i64
  t = static LN
  ret t.u64[k]
endfn
fn ln_note k:i64 v:i64
  t = static LN
  t.u64[k] = v
endfn
; the modifiers of the key that is handed on next: 1 Super, 2 Alt, 4 Ctrl, 8 Shift
fn ln_mods m:i64
  ln_note(0, m)
endfn

fn ln_sum s:buf n:i64 -> i64
  h = 1469598103934665603
  for i 0 n
    h = (h ^ s[i]) * 1099511628211
  end
  ret h
endfn
; the caret is the one of the first n bytes of b: as it was when they are the text it was last set for, else at their end
fn ln_use b:buf n:i64
  if ln(3) == n
    if ln(4) == ln_sum(b, n)
      ret
    end
  end
  ln_at(b, n, n, n)
endfn
; 1 when the first n bytes of b are the text the caret was last set for. Drawing asks this and sets nothing: a window behind is drawn too,
; while another line has the keys
fn ln_is b:buf n:i64 -> i64
  if ln(3) == n
    if ln(4) == ln_sum(b, n)
      ret 1
    end
  end
  ret 0
endfn
; the same for an app that keeps the caret itself, at cur
fn ln_has b:buf n:i64 cur:i64 -> i64
  if ln(1) != cur
    ret 0
  end
  ret ln_is(b, n)
endfn
; the text is b[0..n): the caret stands at cur, what is selected goes from there to an
fn ln_at b:buf n:i64 cur:i64 an:i64
  ln_note(1, cur)
  ln_note(2, an)
  ln_note(3, n)
  ln_note(4, ln_sum(b, n))
endfn
fn ln_lo -> i64
  ret imin(ln(1), ln(2))
endfn
fn ln_hi -> i64
  ret imax(ln(1), ln(2))
endfn

; ---------------------------------------------------------------- letters of more than one byte
; 1 for a byte that goes on with the letter before it
fn u8_in c:i64 -> i64
  if c & 0xc0 == 0x80
    ret 1
  end
  ret 0
endfn
; how many bytes follow the first byte c of a letter
fn u8_more c:i64 -> i64
  if c < 0xc2
    ret 0
  end
  if c < 0xe0
    ret 1
  end
  if c < 0xf0
    ret 2
  end
  if c < 0xf5
    ret 3
  end
  ret 0
endfn
; where the letter before i begins, and where the one after the letter at i does
fn u8_back b:buf i:i64 -> i64
  if i > 0
    i -= 1
  end
  while i > 0
    if u8_in(b[i]) == 0
      break
    end
    i -= 1
  end
  ret i
endfn
fn u8_on b:buf n:i64 i:i64 -> i64
  if i < n
    i += 1
  end
  while i < n
    if u8_in(b[i]) == 0
      break
    end
    i += 1
  end
  ret i
endfn
; a cut at e in the n bytes of b moved to between two letters: back, or on when nothing would be left of the piece that starts at p
fn u8_whole b:buf n:i64 p:i64 e:i64 -> i64
  if e >= n
    ret n
  end
  k = e
  while u8_in(b[k]) != 0
    k -= 1
    if k <= p
      ret u8_on(b, n, p)
    end
  end
  ret k
endfn
; letter number u into o; how many bytes
fn u8_put o:buf u:i64 -> i64
  if u < 128
    o[0] = u
    ret 1
  end
  if u < 2048
    o[0] = 0xc0 | (u >> 6)
    o[1] = 0x80 | (u & 63)
    ret 2
  end
  if u < 65536
    o[0] = 0xe0 | (u >> 12)
    o[1] = 0x80 | ((u >> 6) & 63)
    o[2] = 0x80 | (u & 63)
    ret 3
  end
  o[0] = 0xf0 | ((u >> 18) & 7)
  o[1] = 0x80 | ((u >> 12) & 63)
  o[2] = 0x80 | ((u >> 6) & 63)
  o[3] = 0x80 | (u & 63)
  ret 4
endfn
; In a window whose letters are all of one width (F_MONO: the Editor, the Terminal) an emoji takes two places and everything else one.
; How many places bytes i to e of b take, and where the byte is that `w` places after i reach
fn mono_one b:buf i:i64 k:i64 -> i64
  if k == 1
    ret 1
  end
  t = static MONOB
  for j 0 k
    t[j] = b[i + j]
  end
  s = slice t 0 k
  ret (dtw(F_MONO, s) + 4) / 9
endfn
static MONOB 8
fn mono_w b:buf i:i64 e:i64 -> i64
  w = 0
  while i < e
    k = 1
    if b[i] >= 0xc2
      k = u8_on(b, e, i) - i
    end
    w += mono_one(b, i, imin(k, 8))
    i += k
  end
  ret w
endfn
fn mono_at b:buf i:i64 e:i64 w:i64 -> i64
  while i < e
    k = 1
    if b[i] >= 0xc2
      k = u8_on(b, e, i) - i
    end
    w -= mono_one(b, i, imin(k, 8))
    if w < 0
      break
    end
    i += k
  end
  ret i
endfn
; the signs NeOS's own texts pack into one byte from 128 on (apps/gentexts.py, EXTRA), as letters anybody can read; c as it is otherwise.
; How many bytes
fn sign_put o:buf c:i64 -> i64
  if c - 128 u>= 16
    o[0] = c
    ret 1
  end
  t = 0x2022
  if c == 129
    t = 0xb7
  end
  if c == 130
    t = 0x2191
  end
  if c == 131
    t = 0x2193
  end
  if c == 132
    t = 0x2014
  end
  if c == 133
    t = 0x2026
  end
  if c == 134
    t = 0x25b6
  end
  if c == 135
    t = 0x2713
  end
  if c == 136
    t = 0x25cb
  end
  if c == 137
    t = 0x25cf
  end
  if c == 138
    t = 0x2192
  end
  if c == 139
    t = 0xbb
  end
  if c == 140
    t = 0xd7
  end
  if c == 141
    t = 0xf7
  end
  if c == 142
    t = 0x2212
  end
  if c == 143
    t = 0x2190
  end
  ret u8_put(o, t)
endfn
; as many of the n bytes of s as fit in cap without cutting a letter
fn u8_fit s:buf n:i64 cap:i64 -> i64
  if n <= cap
    ret n
  end
  n = imax(cap, 0)
  while n > 0
    if u8_in(s[n]) == 0
      break
    end
    n -= 1
  end
  ret n
endfn

fn word_gap ch:i64 -> i64
  if ch == 32
    ret 1
  end
  if ch == 10
    ret 1
  end
  ret 0
endfn
; where a caret at cur goes by one word: c 200 to the start of the word before, 201 to the start of the next one
fn word_step b:buf n:i64 cur:i64 c:i64 -> i64
  if c == 201
    while cur < n
      if word_gap(b[cur]) != 0
        break
      end
      cur += 1
    end
    while cur < n
      if word_gap(b[cur]) == 0
        break
      end
      cur += 1
    end
    ret cur
  end
  while cur > 0
    if word_gap(b[cur - 1]) == 0
      break
    end
    cur -= 1
  end
  while cur > 0
    if word_gap(b[cur - 1]) != 0
      break
    end
    cur -= 1
  end
  ret cur
endfn

; ---------------------------------------------------------------- a key
; b[lo..hi) goes; the new length
fn ln_cut b:buf n:i64 lo:i64 hi:i64 -> i64
  d = hi - lo
  i = hi
  while i < n
    b[i - d] = b[i]
    i += 1
  end
  ln_at(b, n - d, lo, lo)
  ret n - d
endfn
; the m bytes of s take the place of what is selected, as far as there is room: nc = length << 32 | room; the new length
fn ln_put b:buf s:buf nc:i64 m:i64 -> i64
  n = nc >> 32
  cap = nc & 0xffffffff
  n = ln_cut(b, n, ln_lo(), ln_hi())
  m = u8_fit(s, m, cap - n)
  cur = ln(1)
  i = n
  while i > cur
    i -= 1
    b[i + m] = b[i]
  end
  for j 0 m
    b[cur + j] = s[j]
  end
  ln_at(b, n + m, cur + m, cur + m)
  ret n + m
endfn
static LNP 4096
; the clipboard as one line: a new line or a tab inside it is a space, those at its ends and other signs that are no letter are left out
fn ln_clip -> i64
  c = static CLIP
  p = static LNP
  m = imin(clip_len(), 4096)
  m = u8_fit(c, m, 4095)
  n = 0
  sp = 0
  for i 0 m
    ch = c[i]
    if ch < 32
      if ch != 13
        sp = 1
      end
    else
      if ch != 127
        if sp != 0
          if n > 0
            p[n] = 32
            n += 1
          end
          sp = 0
        end
        p[n] = ch
        n += 1
      end
    end
  end
  ret n
endfn
; the same for a text of several lines: what is pasted keeps its lines
fn ln_area b:buf n:i64 cap:i64 c:i64 -> i64
  ln_note(5, 0)
  ln_note(12, 1)
  n = ln_key(b, n, cap, c)
  ln_note(12, 0)
  if ln(0) & 4 != 0
    n = ln_without(b, n, 13)
  end
  ret n
endfn
; an app that keeps the caret itself says where it is before a key, and asks ln(1) after it. What is selected stays while the caret is
; where it was left
fn ln_join b:buf n:i64 cur:i64
  ln_use(b, n)
  if ln(1) != cur
    ln_at(b, n, cur, cur)
  end
endfn
; the app moves the caret (a line up or down): with Shift the other end of what is selected stays
fn ln_go b:buf n:i64 cur:i64
  ln_use(b, n)
  an = cur
  if ln(0) & 8 != 0
    an = ln(2)
  end
  ln_at(b, n, cur, an)
endfn
; all of the text is selected: what is typed next takes its place
fn ln_all b:buf n:i64
  ln_at(b, n, n, 0)
endfn
fn ln_edit b:buf n:i64 cap:i64 c:i64 -> i64
  ln_note(5, 0)
  ret ln_key(b, n, cap, c)
endfn
; the same for a password or a key: it can be pasted, never copied or cut, so it does not get into the clipboard or its history
fn ln_secret b:buf n:i64 cap:i64 c:i64 -> i64
  ln_note(5, 1)
  ret ln_key(b, n, cap, c)
endfn
; the same for a password of NeOS itself, which is kept as the keys it is typed with (kl_canon in shell/fkeys.p): with a layout that has
; letters beyond ASCII on its keys those are taken too
fn ln_ownpw b:buf n:i64 cap:i64 c:i64 -> i64
  ln_note(5, 1)
  if ss_get(S_KBD) != 0
    ln_note(5, 2)
  end
  ret ln_key(b, n, cap, c)
endfn
fn ln_key b:buf n:i64 cap:i64 c:i64 -> i64
  ln_use(b, n)
  m = ln(0)
  lo = ln_lo()
  hi = ln_hi()
  cur = ln(1)
  ctrl = m & 4
  if c >= LN_CHAR
    p = static LNP
    ; a password stays in the letters every keyboard has: NeBoot asks for it before there is anything else
    if ln(5) == 1
      ret n
    end
    ret ln_put(b, p, n << 32 | cap, u8_put(p, c & 0x1fffff))
  end
  if ctrl != 0
    k = c | 32
    if c == 97
      ln_at(b, n, n, 0)
      ret n
    end
    if k == 118
      q = static LNP
      if ln(12) != 0
        q2 = static CLIP
        ret ln_put(b, q2, n << 32 | cap, clip_len())
      end
      ret ln_put(b, q, n << 32 | cap, ln_clip())
    end
    out = 0
    if c == 99
      out = 1
    end
    if k == 120
      out = 2
    end
    if out != 0
      if lo < hi
        if ln(5) == 0
          w = hi - lo
          s = slice b lo w
          clip_set(s)
          if out == 2
            ret ln_cut(b, n, lo, hi)
          end
        end
      end
      ret n
    end
  end
  ; the arrows, Home and End move the caret; with Shift the other end stays where it is
  to = 0 - 1
  if c == 200
    to = u8_back(b, cur)
    if ctrl != 0
      to = word_step(b, n, cur, 200)
    end
    if m & 8 == 0
      if lo < hi
        to = lo
      end
    end
  end
  if c == 201
    to = u8_on(b, n, cur)
    if ctrl != 0
      to = word_step(b, n, cur, 201)
    end
    if m & 8 == 0
      if lo < hi
        to = hi
      end
    end
  end
  if c == 208
    to = 0
  end
  if c == 214
    to = n
  end
  if to >= 0
    if m & 8 != 0
      ln_at(b, n, to, ln(2))
    else
      ln_at(b, n, to, to)
    end
    ret n
  end
  if c == 8
    if lo == hi
      lo = u8_back(b, cur)
      if ctrl != 0
        lo = word_step(b, n, cur, 200)
      end
    end
    ret ln_cut(b, n, lo, hi)
  end
  if c == 127
    if lo == hi
      hi = u8_on(b, n, cur)
      if ctrl != 0
        hi = word_step(b, n, cur, 201)
      end
    end
    ret ln_cut(b, n, lo, hi)
  end
  if c == 10
    if ln(12) != 0
      w = static LNP
      w[0] = 10
      ret ln_put(b, w, n << 32 | cap, 1)
    end
  end
  if m & 6 == 0
    if c >= 32
      if c <= 126
        o = static LNP
        o[0] = c
        ret ln_put(b, o, n << 32 | cap, 1)
      end
    end
  end
  ret n
endfn
; a byte a field does not take (47, the stroke, in a name) is gone again, also out of what was pasted; the new length
fn ln_without b:buf n:i64 c:i64 -> i64
  k = 0
  cur = ln(1)
  for i 0 n
    if b[i] == c
      if i < ln(1)
        cur -= 1
      end
    else
      b[k] = b[i]
      k += 1
    end
  end
  if k != n
    ln_at(b, k, cur, cur)
  end
  ret k
endfn
; 1 when c is a key a line uses: a letter, or one that moves or takes out. For an app whose field has the keys wherever they were
fn ln_takes c:i64 -> i64
  if c >= LN_CHAR
    ret 1
  end
  if ln(0) & 4 != 0
    if c == 99
      ret 1
    end
    k = c | 32
    if c == 97
      ret 1
    end
    if k == 118
      ret 1
    end
    if k == 120
      ret 1
    end
  end
  if c == 8
    ret 1
  end
  if c >= 32
    if c <= 127
      if ln(0) & 4 == 0
        ret 1
      end
      if c == 127
        ret 1
      end
    end
  end
  if c == 214
    ret 1
  end
  if c == 208
    ret 1
  end
  if c >= 200
    if c <= 201
      ret 1
    end
  end
  ret 0
endfn
; is something selected in the line that has the keys, and may it be copied
fn ln_sel -> i64
  if ln(5) != 0
    ret 0
  end
  if ln(1) != ln(2)
    ret 1
  end
  ret 0
endfn

; ---------------------------------------------------------------- drawing
; the line that has the keys: s from x on, no wider than wc >> 24, in the colour wc & 0xffffff. What does not fit scrolls with the caret
fn ln_draw f:i64 x:i64 y:i64 s:buf wc:i64
  n = len(s)
  w = (wc >> 24) - 4
  same = 0
  if ln(3) == n
    ; the dots of a password are not its letters, so there the length alone has to do
    same = ln(5)
    if same == 0
      if ln(4) == ln_sum(s, n)
        same = 1
      end
    end
  end
  cur = n
  if ln(13) != 0
    cur = imin(ln(13) - 1, n)
    if cur != ln(1)
      same = 0
    end
    ln_note(13, 0)
  end
  an = cur
  if same != 0
    cur = ln(1)
    an = ln(2)
  end
  from = 0
  t = slice s 0 cur
  if dtw(f, t) > w
    lo = 0
    hi = cur
    while lo < hi
      mid = (lo + hi) / 2
      k = cur - mid
      t = slice s mid k
      if dtw(f, t) <= w
        hi = mid
      else
        lo = mid + 1
      end
    end
    from = lo
    while from < cur
      if u8_in(s[from]) == 0
        break
      end
      from += 1
    end
  end
  m = cur - from
  t = slice s from m
  cx = x + dtw(f, t)
  if cur != an
    a = imax(imin(cur, an), from) - from
    t = slice s from a
    x0 = dtw(f, t)
    b = imax(cur, an) - from
    t = slice s from b
    x1 = imin(dtw(f, t), w + 4)
    if x1 > x0
      rrect(x + x0, y - 1, x1 - x0, 22, pk(3, th_soft(), 90))
    end
  end
  m = n - from
  t = slice s from m
  r = dtf(f, x, y, t, wc)
  rrect(cx + 2, y, 2, 20, pk(1, th_ink(), 256))
  ln_note(6, x)
  ln_note(7, y)
  ln_note(8, f)
  ln_note(9, from)
  ln_note(10, w)
  m = u8_fit(t, m, 2048)
  ln_note(11, m)
  ln_note(14, n)
  ln_note(15, ln_sum(s, n))
  o = static LNT
  for i 0 m
    o[i] = t[i]
  end
endfn
; what is selected of one line of a longer text, drawn before its letters: s is the line, which begins at place p of the text
fn ln_mark f:i64 xy:i64 h:i64 s:buf p:i64
  n = len(s)
  a = clamp(ln_lo() - p, 0, n)
  z = clamp(ln_hi() - p, 0, n)
  more = 0
  if ln_hi() > p + n
    if ln_lo() <= p + n
      ; the end of the line is in it too
      more = 6
    end
  end
  if z + more <= a
    ret
  end
  t = slice s 0 a
  x0 = dtw(f, t)
  t = slice s 0 z
  rrect((xy >> 16) + x0, xy & 65535, dtw(f, t) - x0 + more, h, pk(3, th_soft(), 90))
endfn
; the pointer went down at x, y. On the line that has the keys the caret goes there
fn ln_press x:i64 y:i64
  d = x - ln(6)
  if d < 0 - 8
    ret
  end
  if d > ln(10) + 8
    ret
  end
  if y < ln(7) - 6
    ret
  end
  if y > ln(7) + 26
    ret
  end
  t = static LNT
  n = ln(11)
  i = 0
  was = 0
  while i < n
    j = u8_on(t, n, i)
    s = slice t 0 j
    w = dtw(ln(8), s)
    if d < (was + w) / 2
      break
    end
    was = w
    i = j
  end
  if ln(5) == 0
    if ln(4) != ln(15)
      ln_note(2, ln(9) + i)
    end
    ln_note(3, ln(14))
    ln_note(4, ln(15))
  end
  i = imin(ln(9) + i, ln(3))
  ln_note(1, i)
  if ln(0) & 8 == 0
    ln_note(2, i)
  end
endfn
