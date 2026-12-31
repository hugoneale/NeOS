; pkg/modemedia: the shell of the mode "Films and music", empty for now (shell/mode.p, docs/MODES.md). It covers the whole screen and leaves
; the top left corner to the switcher. Every name here starts with mdm_ or MDM_: tools/genapps.py checks it.
; The count lives in the window's cells: it is still there when the mode comes back from being kept ready, and 0 after an unload.
const MDM_COUNT 0

fn mdm_init win:i64
  as_set(win, MDM_COUNT, 0)
endfn

fn mdm_draw win:i64 x:i64 y:i64 w:i64 h:i64
  rrect(x, y, w, h, pk(0, 0x14090d, 256))
  dk(F_H2, x + 96, y + 20, AT_MDM_HELLO, 0xffffff)
  dk(F_BODY, x + 96, y + 120, AT_MDM_HINT, 0xdcc6cb)
  nw = dnum(F_H1, x + 96, y + 160, as_get(win, MDM_COUNT), 0xffffff)
  btn(1, x + 96, y + 240, 140, AT_MDM_MORE)
endfn

fn mdm_click win:i64 hit:i64 x:i64 y:i64
  if hit == 1
    as_set(win, MDM_COUNT, as_get(win, MDM_COUNT) + 1)
  end
endfn

fn mdm_key win:i64 c:i64 mods:i64
  ; Enter is 10 from a keyboard and 13 from the simulator's script
  if c == 10
    c = 13
  end
  if c == 13
    as_set(win, MDM_COUNT, as_get(win, MDM_COUNT) + 1)
  end
endfn
