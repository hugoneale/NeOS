; apps/frame.p: the frame of an app on Lattice (shell/lattice.p, docs/LATTICE.md "An app"): its row of tools, a side, the work, what stands at the
; foot. The app says what there is, fm_solve finds every place, and the app draws its own parts where fm_at says they are. What it gets for it: the
; tools show only their pictures when the window is narrow, nothing runs into anything else, and in Edit layout each tool and each part
; can be moved, resized and hidden. The same source runs inside the kernel and as a program (prog/lay.p). Compact P-Type (lowered by `p op`).
;
;   fm_begin()                          then containers with el_open and the parts:
;   fm_tools()                          a row for tools; el_close() ends it
;   fm_tool(id, w, icon << 16 | word)   a button w wide; hot_set(1) before it makes it the filled one
;   fm_word_tool(id, w, icon << 16 | word, on)   one that shows its word alone, and its picture where there is no room
;   fm_gap(key)                         room between two groups of tools
;   fm_part(key, least, likes, h)       something the app draws itself. key: 1 to 255, its own
;   fm_solve(app, x, y, w, h)
;   fm_draw(win)                        the tools, and where everything is for Edit layout
;   fm_word(font, x, y, word, fit(w, colour))   a word of the app, cut when there is no room for it
;   i = fm_at(key)                      then fm_x(i) fm_y(i) fm_w(i) fm_h(i); 0 wide when it was hidden or had no room
const FM_TOOL 0x50000     ; the number of a tool: its id beside this
const FM_TAG 0x2000000000000000
const FM_HOT 0x1000000000000000
const FM_WORD 0x800000000000000
fn fm_begin
  el_begin(0, 32)
endfn
fn fm_tools -> i64
  i = el_open(EK_ROW, 255)
  el_pad(i, 0, 0, 2)
  el(i, EC_GROW, 1)
  ret i
endfn
fn fm_tool id:i64 w:i64 ki:i64 -> i64
  i = el_box(FM_TOOL | id, w, w, 36)
  t = FM_TAG | ki
  if hot_take() != 0
    t = t | FM_HOT
  end
  el(i, EC_TAG, t)
  if ki >> 16 != 0
    if w > 40
      el(i, EC_SW, 40)
    end
  end
  el_flag(i, EF_HIT)
  ret i
endfn
; a button that shows its word alone, or its picture alone where there is no room for words; lit when on
fn fm_word_tool id:i64 w:i64 ki:i64 on:i64 -> i64
  hot_set(on)
  i = fm_tool(id, w, ki)
  el(i, EC_TAG, el_get(i, EC_TAG) | FM_WORD)
  ret i
endfn
; room between two groups of tools
fn fm_gap key:i64
  i = el_box(0x60000 | key, 8, 8, 1)
  el_flag(i, EF_LOCK)
endfn
fn fm_part key:i64 least:i64 likes:i64 h:i64 -> i64
  i = el_box(key, least, likes, h)
  ret i
endfn
fn fm_solve app:i64 x:i64 y:i64 w:i64 h:i64
  lt_plain(LS_WIN + app, x, y, w, h)
endfn
fn fm_at key:i64 -> i64
  ret le_at(key)
endfn
fn fm_x i:i64 -> i64
  ret el_get(i, EC_X)
endfn
fn fm_y i:i64 -> i64
  ret el_get(i, EC_Y)
endfn
fn fm_w i:i64 -> i64
  if i < 0
    ret 0
  end
  if el_get(i, EC_OFF) != 0
    ret 0
  end
  ret el_get(i, EC_W)
endfn
fn fm_h i:i64 -> i64
  ret el_get(i, EC_H)
endfn
; a tool that cannot be used now, and why
fn fm_off id:i64 why:i64
  i = le_at(FM_TOOL | id)
  w = fm_w(i)
  if w != 0
    ux_off(fm_x(i), fm_y(i), w, 36, why)
  end
endfn
; an app string in the width packed in wc (fit), cut when it is longer
fn fm_word f:i64 x:i64 y:i64 k:i64 wc:i64
  b = static ATB
  n = atext(k)
  s = slice b 0 n
  dtf(f, x, y, s, wc)
endfn
fn fm_draw app:i64 win:i64
  n = el_count()
  for i 0 n
    t = el_get(i, EC_TAG)
    w = 0
    if t & FM_TAG != 0
      w = fm_w(i)
    end
    if w != 0
      x = fm_x(i)
      y = fm_y(i)
      ki = t & 0xffffffff
      id = el_get(i, EC_KEY) & 0xffff
      if t & FM_HOT != 0
        hot_set(1)
      end
      if ki >> 16 == 0
        btn(id, x, y, w, ki)
      else
        need = dkw(F_BTN, ki & 65535) + 12
        if t & FM_WORD == 0
          need += 24
        end
        if ki & 65535 == 0
          need = w + 1
        end
        if w < need
          ; the picture alone: pointed at, it says its word
          btnv(id, x, y, w, ki >> 16)
          if ki & 65535 != 0
            ux_hint(x, y, w, 36, 512 + (ki & 65535))
          end
        else
          if t & FM_WORD != 0
            btn(id, x, y, w, ki & 65535)
          else
            btni(id, x, y, w, ki)
          end
        end
      end
    end
  end
  lt_over(LS_WIN + app, win)
endfn
; an app that is a side and the work beside it: part 1 the side, as = app << 16 | the width it likes, and part 2 the rest. In a narrow window
; the side gives way, and in Edit layout it is made wider, put on the other side, or hidden
fn fm_beside as:i64 win:i64 x:i64 y:i64 w:i64 h:i64
  side = as & 65535
  fm_begin()
  r = el_open(EK_ROW, 255)
  el_pad(r, 0, 0, 0)
  i = fm_part(1, clamp(w * 2 / 5, 130, side), side, 100)
  el(i, EC_GROWY, 1)
  i = fm_part(2, 130, 600, 100)
  el(i, EC_GROW, 1)
  el(i, EC_GROWY, 1)
  el_close()
  fm_solve(as >> 16, x, y + TITLEH, w, h - TITLEH)
  fm_draw(as >> 16, win)
endfn
