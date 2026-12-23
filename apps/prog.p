; apps/prog.p: windows whose app is a program outside the kernel (docs/PROGRAMS.md). Pure: no hardware here, so every build has it.
; The program sends a drawing list; it is replayed below with the SDK, so themes and the graphics driver treat it like any other app.
; Nothing in a list is trusted: each entry is cut to the window's content, so a program can neither paint over its neighbours
; nor imitate a title bar. shell/usrwin.p moves lists, keys and clicks between here and the kernel, in the NeOS image only.
const UA_ST 0
const UA_PID 1
const UA_PROG 2
const UA_VER 3
const UA_LEN 4
const UA_W 5
const UA_H 6
const UA_GEN 7
const UA_EH 8
const UA_ET 9
const UA_CODE 10
; states of a window
const US_NONE 0
const US_WANT 1
const US_RUN 2
const US_DEAD 3
; the programs that come with NeOS, in the order of prog/PROGS
const PROG_CALC 0
const UL_CARD 1
const UL_RECT 2
const UL_TEXT 3
const UL_LINE 4
const UL_KEY 5
const UL_HIT 6
const UL_BTN 7
const UA_AGAIN 1
const UA_CLOSE 2
; per window 16 words; then what happened to it and is not sent yet: 32 events of 4 words; then its list
static UAT 2048
static UAQ 16384
static UAL 262144
; what the shell wants of process p: 1 to end, its window is gone; 2 to fault
static UAK 128
; 1 when programs can run here (the drive is open and they are installed)
static UAON 8

fn ua_get win:i64 k:i64 -> i64
  t = static UAT
  ret t.u64[win * 16 + k]
endfn

fn ua_set win:i64 k:i64 v:i64
  t = static UAT
  t.u64[win * 16 + k] = v
endfn

fn ua_on -> i64
  t = static UAON
  ret t.u64[0]
endfn

fn ua_enable v:i64
  t = static UAON
  t.u64[0] = v
endfn

; a window opened for app a: 1 when a program outside the kernel will fill it
fn ua_open win:i64 a:i64 -> i64
  for k 0 16
    ua_set(win, k, 0)
  end
  if ua_on() == 0
    ret 0
  end
  if a != A_CALC
    ret 0
  end
  ua_set(win, UA_PROG, PROG_CALC)
  ua_set(win, UA_ST, US_WANT)
  ret 1
endfn

fn ua_closed win:i64
  if ua_get(win, UA_ST) == US_RUN
    k = static UAK
    p = ua_get(win, UA_PID) & 15
    k.u64[p] = 1
  end
  ua_set(win, UA_ST, US_NONE)
endfn

; make the program of window win fault (Terminal: crash)
fn ua_crash win:i64 -> i64
  if win < 1
    ret 0
  end
  if win >= WMAXW
    ret 0
  end
  if ua_get(win, UA_ST) != US_RUN
    ret 0
  end
  k = static UAK
  p = ua_get(win, UA_PID) & 15
  k.u64[p] = 2
  ret 1
endfn

; note something for the program; when it lets 32 pile up the newest are dropped
fn ua_event win:i64 kind:i64 a:i64 b:i64 c:i64
  h = ua_get(win, UA_EH)
  if h - ua_get(win, UA_ET) >= 32
    ret
  end
  q = static UAQ
  i = win * 128 + (h & 31) * 4
  q.u64[i] = kind
  q.u64[i + 1] = a
  q.u64[i + 2] = b
  q.u64[i + 3] = c
  ua_set(win, UA_EH, h + 1)
endfn

fn ua_key win:i64 c:i64 mods:i64 -> i64
  st = ua_get(win, UA_ST)
  if st == US_NONE
    ret 0
  end
  if st == US_DEAD
    if c == 13
      ua_set(win, UA_ST, US_WANT)
    end
    ret 1
  end
  ua_event(win, 2, c, mods, 0)
  ret 1
endfn

fn ua_click win:i64 hit:i64 x:i64 y:i64 -> i64
  st = ua_get(win, UA_ST)
  if st == US_NONE
    ret 0
  end
  if st == US_DEAD
    if hit == UA_AGAIN
      ua_set(win, UA_ST, US_WANT)
    end
    if hit == UA_CLOSE
      wm_close(win)
    end
    ret 1
  end
  ua_event(win, 3, hit, x - wget(win, W_X), y - wget(win, W_Y))
  ret 1
endfn

; ---------------------------------------------------------------- the drawing list
; fonts and colours have numbers of their own: a program on a drive must outlive the font table of the build it came with
fn ua_font n:i64 -> i64
  if n == 2
    ret F_SMALL
  end
  if n == 3
    ret F_ROWT
  end
  if n == 4
    ret F_MONO
  end
  if n == 5
    ret F_H2
  end
  if n == 6
    ret F_BTN
  end
  if n == 7
    ret F_TITLE
  end
  if n == 8
    ret F_WORD
  end
  if n == 9
    ret F_TINY
  end
  ret F_BODY
endfn

fn ua_col c:i64 -> i64
  if c & 0x1000000 == 0
    ret c & 0xffffff
  end
  c = c & 255
  if c == 2
    ret th_muted()
  end
  ; 6: the accent as a text colour
  if c == 6
    ret th_acc_text()
  end
  if c == 7
    ret th_edge()
  end
  if c == 8
    ret th_field()
  end
  if c == 3
    ret th_acc()
  end
  if c == 4
    ret th_line()
  end
  if c == 5
    ret th_card()
  end
  ret th_ink()
endfn

fn ua_text f:i64 x:i64 y:i64 s:buf wc:i64
  dtf(f, x, y, s, wc)
endfn

; an entry is five words and then its text, filled up to a whole word:
;   0  what | text bytes << 16 | extra << 32      1  x      2  y      3  w << 16 | h, or a width
;   4  colour | opacity << 32 | radius << 48, or colour | alignment << 32
fn ua_draw win:i64 x:i64 y:i64 w:i64 h:i64 -> i64
  st = ua_get(win, UA_ST)
  if st == US_NONE
    ret 0
  end
  appcard(x, y, w, h)
  if st == US_DEAD
    dkc(F_ROWT, x, w, y + h / 2 - 70, AT_PROG_DEAD, th_ink())
    dkc(F_BODY, x, w, y + h / 2 - 36, AT_PROG_DEAD2, th_muted())
    hot_set(1)
    btn(UA_AGAIN, x + w / 2 - 146, y + h / 2 + 10, 140, AT_PROG_AGAIN)
    btn(UA_CLOSE, x + w / 2 + 6, y + h / 2 + 10, 140, AT_PROG_CLOSE)
    ret 1
  end
  l = static UAL
  n = ua_get(win, UA_LEN) / 8
  ; the program is still being read from the drive or has not drawn yet: say so, or the window shows up blank
  if n == 0
    dkc(F_BODY, x, w, y + h / 2 - 8, AT_PROG_OPENING, th_muted())
    ret 1
  end
  o = win * 2048
  i = 0
  bot = h - 8
  ; the shell's table of clickable places is shared: one window takes 96 at most
  hits = 0
  while i + 5 <= n
    a = l.u64[o + i]
    ex = l.u64[o + i + 1]
    ey = l.u64[o + i + 2]
    d = l.u64[o + i + 3]
    c = l.u64[o + i + 4]
    what = a & 65535
    sl = (a >> 16) & 65535
    ax = (a >> 32) & 0xffffffff
    i += 5
    so = (o + i) * 8
    i += (sl + 7) / 8
    if i > n
      break
    end
    s = slice l so sl
    ok = 1
    if ex < 8
      ok = 0
    end
    if ey < TITLEH
      ok = 0
    end
    if what >= UL_KEY
      hits += 1
      if hits > 96
        ok = 0
      end
    end
    if ex >= w - 8
      ok = 0
    end
    if ey >= bot
      ok = 0
    end
    ew = (d >> 16) & 65535
    eh = d & 65535
    if what == UL_LINE
      ew = d & 65535
      eh = 1
    end
    if ok != 0
      ew = imin(ew, w - 8 - ex)
      eh = imin(eh, bot - ey)
      if what == UL_RECT
        al = imin((c >> 32) & 65535, 256)
        rd = imin((c >> 48) & 32767, imin(ew, eh) / 2)
        rrect(x + ex, y + ey, ew, eh, pk(rd, ua_col(c & 0x1ffffff), al))
      end
      if what == UL_LINE
        sep(x + ex, y + ey, ew)
      end
      if what == UL_HIT
        hit(imin(ax & 1023, 998), x + ex, y + ey, ew, eh)
      end
      if what == UL_KEY
        if eh >= 28
          kind_set(imin((ax >> 16) & 255, 3))
          key_btn(imin(ax & 1023, 998), x + ex, y + ey, (ew << 16) | eh, s)
        end
      end
      if what == UL_BTN
        if bot - ey >= 34
          hot_set((ax >> 16) & 1)
          btns(imin(ax & 1023, 998), x + ex, y + ey, ew, s)
        end
      end
      if what == UL_TEXT
        f = ua_font(ax & 255)
        if bot - ey >= fasc(f)
          col = ua_col(c & 0x1ffffff)
          al = (c >> 32) & 3
          room = w - 8 - ex
          if al == 2
            ; ends at x
            tw = dtw(f, s)
            if tw <= ex - 8
              dt(f, x + ex - tw, y + ey, s, col)
            end
          else
            mw = d & 65535
            if mw != 0
              room = imin(room, mw)
            end
            if al == 1
              tw = dtw(f, s)
              if tw < room
                ex += (room - tw) / 2
              end
            end
            ua_text(f, x + ex, y + ey, s, fit(room, col))
          end
        end
      end
    end
  end
  ret 1
endfn
