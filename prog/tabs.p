; prog/tabs.p (compact P-Type): what apps/tabs.p asks of the desktop, for a program (shell/tabs.p; system call 21, prog/desk.txt). The desktop
; knows which window asks, so the window is not sent
fn tk_say win:i64 s:i64 m:i64 o:buf
  d_ts_say(s, m, o)
endfn
fn tk_on win:i64 s:i64
  d_ts_on(s)
endfn
fn tk_new win:i64 -> i64
  ret d_ts_new()
endfn
fn tk_gone win:i64 s:i64
  d_ts_gone(s)
endfn
fn tk_room win:i64 t:i64 n:i64 -> i64
  ret d_ts_room(t, n)
endfn
fn tk_give win:i64 t:i64 at:i64 s:buf -> i64
  ret d_ts_give(t, at, s)
endfn
fn tk_given win:i64 t:i64 n:i64
  d_ts_given(t, n)
endfn
fn tk_size win:i64 t:i64 -> i64
  ret d_ts_size(t)
endfn
fn tk_take win:i64 t:i64 at:i64 o:buf -> i64
  ret d_ts_take(t, at, o)
endfn
fn tk_took win:i64 t:i64
  d_ts_took(t)
endfn
; this program is about to end: the transfer for what is in slot s, -1 when the desktop does not want it
fn tk_ask win:i64 s:i64 -> i64
  ret d_ts_ask(s)
endfn
; what was closed in this program is not to come back
fn tk_forget
  d_ts_forget()
endfn
; another window of this program, beside this one
fn tk_window win:i64
  d_win_more()
endfn

; the ground behind this window, as tms_paper in apps/termlook.p says it
fn tk_paper win:i64 v:i64
  d_ts_paper(v)
endfn

; where the tabs of this window stand: 0 on top, 1 at the side, 2 at the side and folded; -1 only asks. The answer is what was chosen
fn tk_vert win:i64 m:i64 -> i64
  ret d_ts_vert(m)
endfn
; the site's own picture for slot s: 32 x 32 pixels 0xAARRGGBB, or nothing for none. Sent at the size it is drawn, 16 x 16: each pixel
; is the mean of four, weighed by how solid they are
static TKI 1024
fn tk_site win:i64 s:i64 b:buf
  o = static TKI
  if len(b) < 4096
    e = slice o 0 0
    d_ts_site(s, e)
    ret
  end
  for y 0 16
    for x 0 16
      a = 0
      r = 0
      g = 0
      l = 0
      for k 0 4
        c = b.u32[(y * 2 + (k >> 1)) * 32 + x * 2 + (k & 1)]
        w = c >> 24
        a += w
        r += ((c >> 16) & 255) * w
        g += ((c >> 8) & 255) * w
        l += (c & 255) * w
      end
      v = 0
      if a != 0
        v = (a / 4) << 24 | (r / a) << 16 | (g / a) << 8 | l / a
      end
      o.u32[y * 16 + x] = v
    end
  end
  d_ts_site(s, o)
endfn
