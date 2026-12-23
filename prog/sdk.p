; prog/sdk.p: the app SDK for a program outside the kernel. It has the functions of apps/sdk.p under the same names, so an app's source
; (apps/calc.p) builds for either side; here they write entries of a drawing list, which the shell checks and paints (docs/PROGRAMS.md).
; A program is one window: `win` is always 1, and x y of its origin are 0.
; The program brings app_init, app_key, app_click, app_draw and app_size.
const F_BODY 1
const F_SMALL 2
const F_ROWT 3
const F_MONO 4
const F_H2 5
const F_BTN 6
const F_TITLE 7
const F_WORD 8
const F_TINY 9
const PL_WORDS 2048
static PL 16384
static PST 1024
static PEV 32
static PX 32
static PNAME 64

fn as_get id:i64 k:i64 -> i64
  t = static PST
  ret t.u64[k & 127]
endfn

fn as_set id:i64 k:i64 v:i64
  t = static PST
  t.u64[k & 127] = v
endfn

fn th_ink -> i64
  ret 0x1000001
endfn

fn th_muted -> i64
  ret 0x1000002
endfn

fn th_acc -> i64
  ret 0x1000003
endfn

fn th_line -> i64
  ret 0x1000004
endfn

fn th_card -> i64
  ret 0x1000005
endfn

; the accent where it carries text
fn th_acc_text -> i64
  ret 0x1000006
endfn

fn imin a:i64 b:i64 -> i64
  if a < b
    ret a
  end
  ret b
endfn

fn imax a:i64 b:i64 -> i64
  if a > b
    ret a
  end
  ret b
endfn

fn fit w:i64 col:i64 -> i64
  ret (w << 32) | col
endfn

fn pk r:i64 col:i64 a:i64 -> i64
  ret (r << 48) | (a << 32) | col
endfn

; PX: 0 words in the list, 1 kind of the next key, 2 look of the next button
fn px k:i64 -> i64
  t = static PX
  ret t.u64[k]
endfn

fn px_set k:i64 v:i64
  t = static PX
  t.u64[k] = v
endfn

fn pl_new
  px_set(0, 0)
endfn

; an entry without text; what may carry the length of one that pl_str adds next
fn pl_put what:i64 x:i64 y:i64 d:i64 c:i64
  l = static PL
  n = px(0)
  if n + 5 + ((what >> 16) & 65535) / 8 + 1 > PL_WORDS
    ret
  end
  l.u64[n] = what
  l.u64[n + 1] = x
  l.u64[n + 2] = y
  l.u64[n + 3] = d
  l.u64[n + 4] = c
  px_set(0, n + 5)
endfn

fn pl_str s:buf
  l = static PL
  n = px(0)
  m = len(s)
  w = (m + 7) / 8
  if n + w > PL_WORDS
    ret
  end
  for i 0 w
    l.u64[n + i] = 0
  end
  for i 0 m
    l[n * 8 + i] = s[i]
  end
  px_set(0, n + w)
endfn

fn kind_set v:i64
  px_set(1, v)
endfn

fn hot_set v:i64
  px_set(2, v)
endfn

fn appcard x:i64 y:i64 w:i64 h:i64
endfn

fn rrect x:i64 y:i64 w:i64 h:i64 p:i64
  pl_put(2, x, y, (w << 16) | h, p)
endfn

; a filled box with a thin edge; r = radius
fn edged x:i64 y:i64 w:i64 h:i64 r:i64
  rrect(x, y, w, h, pk(r, 0x1000007, 256))
  rrect(x + 1, y + 1, w - 2, h - 2, pk(r - 1, 0x1000008, 256))
endfn

fn sep x:i64 y:i64 w:i64
  pl_put(4, x, y, w, 0)
endfn

fn hit id:i64 x:i64 y:i64 w:i64 h:i64
  pl_put(6 | (id << 32), x, y, (w << 16) | h, 0)
endfn

fn key_btn id:i64 x:i64 y:i64 wh:i64 s:buf
  k = px(1)
  px_set(1, 0)
  pl_put(5 | (len(s) << 16) | (id << 32) | (k << 48), x, y, wh, 0)
  pl_str(s)
endfn

fn btns id:i64 x:i64 y:i64 w:i64 s:buf
  k = px(2)
  px_set(2, 0)
  pl_put(7 | (len(s) << 16) | (id << 32) | (k << 48), x, y, (w << 16) | 34, 0)
  pl_str(s)
endfn

fn dt f:i64 x:i64 y:i64 s:buf col:i64 -> i64 !os
  pl_put(3 | (len(s) << 16) | (f << 32), x, y, 0, col)
  pl_str(s)
  ret dtw(f, s)
endfn

fn dtf f:i64 x:i64 y:i64 s:buf wc:i64 -> i64
  pl_put(3 | (len(s) << 16) | (f << 32), x, y, wc >> 32, wc & 0x1ffffff)
  pl_str(s)
  ret 0
endfn

fn dsr f:i64 rx:i64 y:i64 s:buf col:i64
  pl_put(3 | (len(s) << 16) | (f << 32), rx, y, 0, col | (2 << 32))
  pl_str(s)
endfn
