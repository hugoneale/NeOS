; prog/panel.p: what the system panels (apps/panels.p) stand on as programs of their own. In the desktop they used the desktop's
; own texts and looked at its windows themselves; here those are questions to the desktop (prog/desk.txt). Most cost nothing: they
; come with the state every program is told, or are asked in one request a picture with all the others (d_many).
static TXT 256

; text k of the desktop (shell/text.p) into TXT; its length
fn text k:i64 -> i64
  b = static TXT
  ret imin(d_text(k, b), 256)
endfn

fn utx f:i64 asc:i64 x:i64 y:i64 k:i64 col:i64 -> i64
  n = text(k)
  b = static TXT
  s = slice b 0 n
  ret dt(f, x, y, s, col)
endfn

fn utw f:i64 k:i64 -> i64
  n = text(k)
  b = static TXT
  s = slice b 0 n
  ret dtw(f, s)
endfn

fn t_small x:i64 y:i64 k:i64 col:i64 -> i64
  ret utx(F_SMALL, F_SMALL_ASC, x, y, k, col)
endfn

; 1 while the panel stands at a side of the screen; as a window of its own it has a title bar and a card under it
fn wm_docked id:i64 -> i64
  if id == env(0)
    ret env(145)
  end
  ret 0
endfn

; a curve of the system's last minute: the desktop has the readings and draws it (apps/prog.p, entry 21). mx is the height
; of the box in the curve's own measure, 0 for as high as its highest reading
fn pn_curve x:i64 y:i64 wh:i64 k:i64 mx:i64 hu:i64
  pl_put(21 | (k << 32), x, y, wh, (pu_bar(hu) & 0x1ffffff) | (mx << 32))
endfn

fn pn_line x:i64 y:i64 wh:i64 k:i64 col:i64
  pl_put(21 | (k << 32), x, y, wh, (col & 0x1ffffff) | (100 << 32))
endfn

; a letter as its small form, for a search that does not mind capitals
fn dr_low c:i64 -> i64
  if c >= 65
    if c <= 90
      ret c + 32
    end
  end
  ret c
endfn

; an agent's moving picture, 48 pixels: the desktop has the pictures (drawing entry 23)
fn agent_sprite i:i64 mood:i64 x:i64 y:i64
  pl_put(23 | ((clamp(i, 0, 4) | (clamp(mood, 0, 2) << 8)) << 32), x, y, 48, 0)
endfn
