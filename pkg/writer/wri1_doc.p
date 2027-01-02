; pkg/writer: a document with styles. This file: the document itself and the steps that can be undone.
; The text is one byte a letter (Windows-1252), a line end (10) closes every paragraph, the last one too. Beside every byte
; stand 32 bits that say how it looks (a picture is letter 1, see wri1_pic.p):
;   0-3 family  4-11 size in points  12 bold  13 italic  14 underlined  15 struck through  16-19 colour (WRI_PAL)
; and on a line end also how its paragraph is set:
;   24-25 left, centred, right, both edges  26-27 no list, bullets, numbers  28-29 line spacing 1, 1.15, 1.5, 2  30-31 indent
; Every name starts with wri_ or WRI_.
const WRI_MAX 60000
const WRI_CHAR 0xffffff
const WRI_PARA 0xff000000
const WRI_B 0x1000
const WRI_I 0x2000
const WRI_U 0x4000
const WRI_S 0x8000
static WRI_T 65536
static WRI_A 262144
static WRI_X 1024
; what was there before each change, and before each undoing: saved bytes and looks, then five numbers
static WRI_UN 393216
static WRI_RE 393216
static WRI_Q 327680
; which face draws a family in a style: family * 4 + bold and italic, + 1
static WRI_USE 512
const WRI_LEN 0
const WRI_CUR 1
const WRI_ANC 2
const WRI_PEND 3
const WRI_SCROLL 4
const WRI_ZOOM 5
const WRI_NLINES 6
const WRI_NPAGES 7
const WRI_STALE 8
const WRI_INO 9
const WRI_UNSAVED 10
const WRI_MODE 11
const WRI_MENU 12
const WRI_PAPER 13
const WRI_PCOL 15
const WRI_VX 16
const WRI_VY 17
const WRI_VW 18
const WRI_VH 19
const WRI_NAMEN 20
const WRI_MSG 21
const WRI_CLICKT 22
const WRI_CLICKP 23
const WRI_UTOP 24
const WRI_RTOP 25
const WRI_TYPING 26
const WRI_READY 27
const WRI_NOPEN 28
const WRI_PW 29
const WRI_PH 30
const WRI_MARG 31
const WRI_LW 32
const WRI_LSP 33
const WRI_LLAST 34
const WRI_LASC 35
const WRI_LDESC 36
const WRI_WORDS 37
const WRI_TOTALH 38
const WRI_OPENTOP 39
const WRI_PENDON 40
const WRI_SANS 41
const WRI_FINDN 42
const WRI_CLIPN 43

table WRI_PAL 0x1a1a1a 0x5f6368 0x9aa0a6 0xc8102e 0xd9620f 0xb58900 0x1f7a40 0x12807a 0x1f66c8 0x1b3a8a 0x7b3fc4 0xc2338b 0x7a4a2a 0xffffff 0xe53935 0x00897b

fn wri_g k:i64 -> i64
  t = static WRI_X
  ret t.u64[k]
endfn

fn wri_s k:i64 v:i64
  t = static WRI_X
  t.u64[k] = v
endfn

fn wri_ch i:i64 -> i64
  t = static WRI_T
  ret t[i]
endfn

fn wri_at i:i64 -> i64
  a = static WRI_A
  ret a.u32[i]
endfn

; which face draws look a (tt_pick is asked once for each family and style)
fn wri_use a:i64 -> i64
  u = static WRI_USE
  k = (a & 15) * 4 + ((a >> 12) & 3)
  v = u.u64[k]
  if v == 0
    fam = a & 15
    if fam >= tt_families()
      fam = wri_g(WRI_SANS)
    end
    v = tt_pick(fam, (a >> 12) & 3) + 1
    u.u64[k] = v
  end
  ret v - 1
endfn

; how many pixels high look a is drawn at the zoom of now
fn wri_px a:i64 -> i64
  p = ((a >> 4) & 255) * wri_g(WRI_ZOOM) / 75
  if p < 4
    p = 4
  end
  ret p
endfn

; ---------------------------------------------------------------- what can be undone
; note on stack (0 undo, 1 redo) what stands at pos, del bytes long, before ins bytes take its place
fn wri_note which:i64 pos:i64 del:i64 ins:i64
  s = static WRI_UN
  t = static WRI_T
  a = static WRI_A
  if which != 0
    s = static WRI_RE
  end
  top = wri_g(WRI_UTOP + which)
  need = ((del * 5 + 7) & (0 - 8)) + 40
  if need > 393216
    wri_s(WRI_UTOP + which, 0)
    ret
  end
  if top + need > 393216
    top = 0
  end
  for i 0 del
    s[top + i] = t[pos + i]
  end
  o = (top + del + 3) / 4
  for i 0 del
    s.u32[o + i] = a.u32[pos + i]
  end
  h = (top + need - 40) / 8
  s.u64[h] = pos
  s.u64[h + 1] = del
  s.u64[h + 2] = ins
  s.u64[h + 3] = top
  s.u64[h + 4] = wri_g(WRI_CUR)
  wri_s(WRI_UTOP + which, top + need)
endfn

; make room: del bytes at pos give way to ins bytes (their contents are whatever was there). 0 when the document would be too long
fn wri_gap pos:i64 del:i64 ins:i64 -> i64
  t = static WRI_T
  a = static WRI_A
  n = wri_g(WRI_LEN)
  if n - del + ins > WRI_MAX
    ret 0
  end
  tail = n - pos - del
  if ins < del
    for i 0 tail
      t[pos + ins + i] = t[pos + del + i]
      a.u32[pos + ins + i] = a.u32[pos + del + i]
    end
  end
  if ins > del
    i = tail
    while i > 0
      i -= 1
      t[pos + ins + i] = t[pos + del + i]
      a.u32[pos + ins + i] = a.u32[pos + del + i]
    end
  end
  wri_s(WRI_LEN, n - del + ins)
  wri_s(WRI_STALE, 1)
  wri_s(WRI_UNSAVED, 1)
  ret 1
endfn

; take the newest step from one stack back, noting on the other how to do it again. which: 0 undo, 1 redo. 1 when there was one
fn wri_back which:i64 -> i64
  s = static WRI_UN
  t = static WRI_T
  a = static WRI_A
  q = static WRI_Q
  if which != 0
    s = static WRI_RE
  end
  top = wri_g(WRI_UTOP + which)
  if top == 0
    ret 0
  end
  h = (top - 40) / 8
  pos = s.u64[h]
  del = s.u64[h + 1]
  ins = s.u64[h + 2]
  base = s.u64[h + 3]
  cur = s.u64[h + 4]
  for i 0 del
    q[i] = s[base + i]
  end
  o = (base + del + 3) / 4
  for i 0 del
    q.u32[16384 + i] = s.u32[o + i]
  end
  wri_s(WRI_UTOP + which, base)
  wri_note(1 - which, pos, ins, del)
  if wri_gap(pos, ins, del) == 0
    ret 0
  end
  for i 0 del
    t[pos + i] = q[i]
    a.u32[pos + i] = q.u32[16384 + i]
  end
  wri_s(WRI_CUR, cur)
  wri_s(WRI_ANC, cur)
  wri_s(WRI_TYPING, 0)
  ret 1
endfn

; ---------------------------------------------------------------- changes
; the look of the paragraph that holds pos: the bits on its line end
fn wri_para pos:i64 -> i64
  t = static WRI_T
  n = wri_g(WRI_LEN)
  i = pos
  while i < n
    if t[i] == 10
      ret wri_at(i) & WRI_PARA
    end
    i += 1
  end
  ret 0
endfn

; s takes the place of del bytes at pos, in look at (a line end in s keeps its paragraph's setting). 0 when there is no room
fn wri_put pos:i64 del:i64 s:buf at:i64 -> i64
  t = static WRI_T
  a = static WRI_A
  ins = len(s)
  if wri_g(WRI_LEN) - del + ins > WRI_MAX
    ret 0
  end
  para = wri_para(pos + del)
  wri_note(0, pos, del, ins)
  wri_s(WRI_RTOP, 0)
  if wri_gap(pos, del, ins) == 0
    ret 0
  end
  at = at & WRI_CHAR
  for i 0 ins
    c = s[i]
    v = at
    if c == 10
      v = at | para
    end
    if c == 13
      c = 32
    end
    t[pos + i] = c
    a.u32[pos + i] = v
  end
  ret 1
endfn

; the two ends of what is chosen, lower first: lo << 32 | hi; equal when nothing is
fn wri_sel -> i64
  c = wri_g(WRI_CUR)
  d = wri_g(WRI_ANC)
  if c < d
    ret (c << 32) | d
  end
  ret (d << 32) | c
endfn

; the look that the next typed letter takes: what the toolbar set, else that of the letter before the caret
fn wri_pend -> i64
  if wri_g(WRI_PENDON) != 0
    ret wri_g(WRI_PEND)
  end
  c = wri_g(WRI_CUR)
  if c > 0
    if wri_ch(c - 1) != 10
      if wri_ch(c - 1) != WRI_PIC
        ret wri_at(c - 1) & WRI_CHAR
      end
    end
  end
  ret wri_lk(c) & WRI_CHAR
endfn

; type s over what is chosen
fn wri_type s:buf
  r = wri_sel()
  lo = r >> 32
  hi = r & 0xffffffff
  at = wri_pend()
  one = 0
  if hi == lo
    if len(s) == 1
      if s[0] != 10
        one = 1
      end
    end
  end
  ; letters typed one after the other are undone together
  if one != 0
    if wri_g(WRI_TYPING) == lo
      if wri_g(WRI_UTOP) != 0
        u = static WRI_UN
        t = static WRI_T
        a = static WRI_A
        if wri_gap(lo, 0, 1) != 0
          t[lo] = s[0]
          a.u32[lo] = at
          h = (wri_g(WRI_UTOP) - 40) / 8
          u.u64[h + 2] = u.u64[h + 2] + 1
          wri_s(WRI_CUR, lo + 1)
          wri_s(WRI_ANC, lo + 1)
          wri_s(WRI_TYPING, lo + 1)
          wri_s(WRI_RTOP, 0)
        end
        ret
      end
    end
  end
  if wri_put(lo, hi - lo, s, at) != 0
    wri_s(WRI_CUR, lo + len(s))
    wri_s(WRI_ANC, lo + len(s))
    wri_s(WRI_TYPING, 0)
    if one != 0
      wri_s(WRI_TYPING, lo + 1)
    end
  end
endfn

; delete what is chosen, or else the letter before (back = 1) or after the caret. The line end that closes the document stays
fn wri_delete back:i64
  u = static WRI_Q
  r = wri_sel()
  lo = r >> 32
  hi = r & 0xffffffff
  if hi == lo
    if back != 0
      if lo == 0
        ret
      end
      lo -= 1
    else
      hi += 1
    end
  end
  if hi > wri_g(WRI_LEN) - 1
    hi = wri_g(WRI_LEN) - 1
  end
  if hi <= lo
    ret
  end
  e = slice u 0 0
  wri_put(lo, hi - lo, e, 0)
  wri_s(WRI_CUR, lo)
  wri_s(WRI_ANC, lo)
  wri_s(WRI_TYPING, 0)
endfn

; change the look of what is chosen: the bits in mask become those of val. With nothing chosen it is the look of what is typed next
fn wri_look mask:i64 val:i64
  a = static WRI_A
  r = wri_sel()
  lo = r >> 32
  hi = r & 0xffffffff
  if hi == lo
    wri_s(WRI_PEND, (wri_pend() & (WRI_CHAR ^ mask)) | val)
    wri_s(WRI_PENDON, 1)
    ret
  end
  wri_note(0, lo, hi - lo, hi - lo)
  wri_s(WRI_RTOP, 0)
  for i lo hi
    if wri_ch(i) != WRI_PIC
      a.u32[i] = (a.u32[i] & (0xffffffff ^ mask)) | val
    end
  end
  wri_s(WRI_STALE, 1)
  wri_s(WRI_UNSAVED, 1)
  wri_s(WRI_TYPING, 0)
endfn

; change how the paragraphs that hold the caret or what is chosen are set
fn wri_set_para mask:i64 val:i64
  t = static WRI_T
  a = static WRI_A
  r = wri_sel()
  lo = r >> 32
  hi = r & 0xffffffff
  n = wri_g(WRI_LEN)
  ; to the line end that closes the last paragraph touched
  while hi < n - 1
    if t[hi] == 10
      break
    end
    hi += 1
  end
  wri_note(0, lo, hi + 1 - lo, hi + 1 - lo)
  wri_s(WRI_RTOP, 0)
  e = hi + 1
  for i lo e
    if t[i] == 10
      a.u32[i] = (a.u32[i] & (0xffffffff ^ mask)) | val
    end
  end
  wri_s(WRI_STALE, 1)
  wri_s(WRI_UNSAVED, 1)
  wri_s(WRI_TYPING, 0)
endfn

; an empty document in the plain look
fn wri_clear
  wri_pic_clear()
  t = static WRI_T
  a = static WRI_A
  u = static WRI_USE
  for i 0 64
    u.u64[i] = 0
  end
  t[0] = 10
  a.u32[0] = wri_g(WRI_SANS) | (12 << 4)
  wri_s(WRI_LEN, 1)
  wri_s(WRI_CUR, 0)
  wri_s(WRI_ANC, 0)
  wri_s(WRI_PENDON, 0)
  wri_s(WRI_SCROLL, 0)
  wri_s(WRI_UTOP, 0)
  wri_s(WRI_RTOP, 0)
  wri_s(WRI_TYPING, 0)
  wri_s(WRI_STALE, 1)
  wri_s(WRI_UNSAVED, 0)
  wri_s(WRI_INO, 0)
  wri_s(WRI_FROM, 0)
  wri_s(WRI_NAMEN, 0)
endfn
