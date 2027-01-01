; pkg/modemedia: the mode "Films and music" (shell/mode.p, docs/MODES.md). Its own shell is drawn but not built; until then the mode is one
; page with the three apps that play and show things, which open on the desktop. It covers the whole screen and leaves the top left corner to
; the switcher. Every name here starts with mdm_ or MDM_: tools/genapps.py checks it.
; The card the keys are on lives in the window's cells: it is still there when the mode comes back from being kept ready, and the first one
; after an unload.
const MDM_ON 0
const MDM_N 3

fn mdm_init win:i64
  as_set(win, MDM_ON, 0)
endfn

fn mdm_app i:i64 -> i64
  if i == 1
    ret A_VIDEO
  end
  if i == 2
    ret A_PHOTOS
  end
  ret A_MUSIC
endfn

fn mdm_draw win:i64 x:i64 y:i64 w:i64 h:i64
  rrect(x, y, w, h, pk(0, 0x14090d, 256))
  ; the measures are those of 1920 x 1080
  u = w * 256 / 1920
  ink = 0xffffff
  dim = 0xdcc6cb
  f = F_BODY
  ft = F_WORD
  if h >= 860
    f = F_SUB2
    ft = F_TITLE
  end
  ; beside the switcher, which has one size everywhere
  dk(F_SUB, x + 84, y + 22, AT_MDM_HELLO, ink)
  dk(ft, x + 72 * u / 256, y + 112 * u / 256, AT_MDM_HEAD, ink)
  dk(f, x + 72 * u / 256, y + 230 * u / 256, AT_MDM_HINT, dim)
  cw = 568 * u / 256
  ch = 420 * u / 256
  cy = y + 300 * u / 256
  s = 104
  on = as_get(win, MDM_ON)
  for i 0 MDM_N
    cx = x + (72 + i * 604) * u / 256
    if i == on
      rrect(cx - 12, cy - 12, cw + 24, ch + 24, pk(40, 0xff5a5f, 105))
      rrect(cx - 8, cy - 8, cw + 16, ch + 16, pk(36, ink, 256))
      rrect(cx - 4, cy - 4, cw + 8, ch + 8, pk(32, 0x14090d, 256))
    end
    rrect(cx, cy, cw, ch, pk(28, 0x2c1a20, 256))
    app_tile(mdm_app(i), cx + (cw - s) / 2, cy + 156 * u / 256 - s / 2, s)
    dkc(F_SUB, cx, cw, cy + 262 * u / 256, AT_MDM_A1 + i, ink)
    dkc(f, cx, cw, cy + 326 * u / 256, AT_MDM_B1 + i, dim)
    hit(1 + i, cx, cy, cw, ch)
  end
  dk(f, x + 72 * u / 256, y + 1018 * u / 256, AT_MDM_KEYS, dim)
endfn

; app i opens on the desktop, and one goes there with it
fn mdm_open_it win:i64 i:i64
  as_set(win, MDM_ON, i)
  nw = launch(mdm_app(i))
  mds_leave()
endfn

fn mdm_click win:i64 hit:i64 x:i64 y:i64
  if hit >= 1
    if hit <= MDM_N
      mdm_open_it(win, hit - 1)
    end
  end
endfn

fn mdm_key win:i64 c:i64 mods:i64
  on = as_get(win, MDM_ON)
  if c == 200
    as_set(win, MDM_ON, imax(on - 1, 0))
  end
  if c == 201
    as_set(win, MDM_ON, imin(on + 1, MDM_N - 1))
  end
  if c == 9
    as_set(win, MDM_ON, (on + 1) % MDM_N)
  end
  ; Enter is 10 from a keyboard and 13 from the simulator's script
  if either(c, 10, 13) != 0
    mdm_open_it(win, on)
  end
endfn
