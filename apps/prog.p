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
; asked whether it may close, at this tick + 1 (0: not asked); 1 while it holds unsaved work
const UA_ASKED 11
const UA_DIRTY 12
; a file it is to open as soon as it runs, + 1
const UA_FILE 13
; when it was last told that time has passed
const UA_TICKED 14
const UA_ICAT 15
; states of a window
const US_NONE 0
const US_WANT 1
const US_RUN 2
const US_DEAD 3
const UL_CARD 1
const UL_RECT 2
const UL_TEXT 3
const UL_LINE 4
const UL_KEY 5
const UL_HIT 6
const UL_BTN 7
const UL_IC 8
const UL_ICON 9
const UL_TILE 10
const UL_CUR 11
const UL_SLIDER 12
const UL_OFF 13
const UL_ICAT 14
const UL_ICL 15
const UL_BRAND 16
const UL_PIC 17
const UL_FICON 18
const UL_FACE 19
const UL_GRAD 20
const UL_ART 25
const UL_CURVE 21
const UL_ICRING 22
const UL_AGENT 23
const UL_RUN 36
const UL_GLIDE 37
const UL_PIX 28
const UL_DRAG 29
const UL_CARRY 24
; what a thing does (shell/tip.p): the screen the program shows (ax), its own words for control ax, a thing to read
; what a program marks as private whatever it is made of (24 to 29 are taken, and 32 to 35 the browser's): from here to the next one
const UL_PRIV 26
const UL_OPEN 27
const UL_TIPPG 48
const UL_TIP 49
const UL_TIPA 50
const UL_BST 51        ; where a button is, while the layout is edited (bst_mark)
const UL_LAY 52        ; what it laid out with Lattice, while the layout is edited (prog/lay.p): how many, then each
const UL_LAYE 53
const UA_AGAIN 1
const UA_CLOSE 2
; per window 16 words; then what happened to it and is not sent yet: 128 events of 4 words, so that what is typed while a
; program starts or is busy is not lost; then its list
static UAT 2048
static UAQ 65536
static UAL 1048576
; what the shell wants of process p: 1 to end, its window is gone; 2 to fault
static UAK 256
; 1 when programs can run here (the drive is open and they are installed)
static UAON 8
; the readings of a curve while it is drawn
static UAH 480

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
  ; the programs that come with NeOS and the app each one is (prog/PROGS)
  for i 0 PROG_N
    if prog_app(i) == a
      ua_set(win, UA_PROG, i)
      ua_set(win, UA_ST, US_WANT)
      ret 1
    end
  end
  ret 0
endfn

fn ua_closed win:i64
  if ua_get(win, UA_ST) == US_RUN
    k = static UAK
    p = ua_get(win, UA_PID) & 31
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
  p = ua_get(win, UA_PID) & 31
  k.u64[p] = 2
  ret 1
endfn

; note something for the program; when it lets 128 pile up the newest are dropped
fn ua_event win:i64 kind:i64 a:i64 b:i64 c:i64
  h = ua_get(win, UA_EH)
  if h - ua_get(win, UA_ET) >= 128
    ret
  end
  q = static UAQ
  i = win * 512 + (h & 127) * 4
  q.u64[i] = kind
  q.u64[i + 1] = a
  q.u64[i + 2] = b
  q.u64[i + 3] = c
  ua_set(win, UA_EH, h + 1)
endfn

; show part a of what the program has (Settings: one of its pages). Told as an event, so a program that is only just starting
; hears it too
fn ua_show win:i64 a:i64
  if ua_get(win, UA_ST) != US_NONE
    ua_event(win, 9, a, 0, 0)
  end
endfn

; a program that stopped is to run again in its window: what was meant for the one that stopped is not for the new one
fn ua_again win:i64
  ua_set(win, UA_EH, 0)
  ua_set(win, UA_ET, 0)
  ; what was in its tabs went with it: it begins with one
  se_again(win)
  ts_closed(win)
  ts_open(win, wget(win, W_APP))
  ua_set(win, UA_ST, US_WANT)
  ; or with what the desktop has kept of them (shell/session.p)
  se_again2(win)
endfn

fn ua_key win:i64 c:i64 mods:i64 -> i64
  st = ua_get(win, UA_ST)
  if st == US_NONE
    ret 0
  end
  if st == US_DEAD
    if c == 13
      ua_again(win)
    end
    ret 1
  end
  ua_event(win, 2, c, mods, 0)
  ret 1
endfn

; the keys held down with the click an app is told about: 4 Ctrl, 8 Shift
fn click_mods -> i64
  ret gget(G_CMODS)
endfn

fn ua_click win:i64 hit:i64 x:i64 y:i64 -> i64
  st = ua_get(win, UA_ST)
  if st == US_NONE
    ret 0
  end
  if st == US_DEAD
    if hit == UA_AGAIN
      ua_again(win)
    end
    if hit == UA_CLOSE
      wm_close(win)
    end
    ret 1
  end
  ; the keys held with it travel above the row
  ua_event(win, 3, hit, x - wget(win, W_X) - ts_side(win), (y - wget(win, W_Y)) | click_mods() << 32)
  ret 1
endfn

; the right button on control hit: the program answers with a list (d_ctx, shell/deskcalls.p). One that has stopped gets the window's menu
fn ua_right win:i64 hit:i64 -> i64
  st = ua_get(win, UA_ST)
  if st == US_NONE
    ret 0
  end
  if st == US_DEAD
    ctx_new()
    ctx_show(win)
    ret 1
  end
  ua_event(win, 10, hit, 0, 0)
  ret 1
endfn

; what is carried away from control id, and files let go over it (shell/carry.p)
fn ua_drag win:i64 id:i64 -> i64
  if ua_get(win, UA_ST) == US_NONE
    ret 0
  end
  ua_event(win, 11, id, 0, 0)
  ret 1
endfn
fn ua_drop win:i64 id:i64 mods:i64 -> i64
  if ua_get(win, UA_ST) == US_NONE
    ret 0
  end
  ua_event(win, 12, id, mods, 0)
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
  if n == 10
    ret F_MONO2
  end
  if n == 11
    ret F_H1
  end
  if n == 12
    ret F_SUB
  end
  if n == 13
    ret F_SUB2
  end
  if n == 14
    ret F_TERM13
  end
  if n == 15
    ret F_TERM22
  end
  if n == 16
    ret F_TERM18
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
; a plain box that reaches the bottom of a window's content and one of its sides (co 1 the left, 2 the right) ends in the window's round corner. For
; each of the last 14 lines, from the bottom up: how far its end stands back, in sixteenths of a point, for a radius of 15
fn ua_corner x:i64 y:i64 wh:i64 col:i64 co:i64
  w = wh >> 32
  h = wh & 0xffffffff
  rrect(x, y, w, h - 14, pk(0, col, 256))
  for j 0 14
    v = 0x202a3745566b87b3
    if j >= 8
      v = 0x0103070b1117
    end
    v = (v >> ((j & 7) * 8)) & 255
    n = (v + 15) >> 4
    a = (n * 16 - v) * 16
    x0 = x
    x1 = x + w
    yy = y + h - 1 - j
    if co & 1 != 0
      x0 += n
      if a > 0
        rrect(x0 - 1, yy, 1, 1, pk(0, col, a))
      end
    end
    if co & 2 != 0
      x1 -= n
      if x1 < x
        a = 0
      end
      if a > 0
        rrect(x1, yy, 1, 1, pk(0, col, a))
      end
    end
    if x1 > x0
      rrect(x0, yy, x1 - x0, 1, pk(0, col, 256))
    end
  end
endfn

; the same for corners of radius r, other than the 14 they ship with
fn ua_round x:i64 y:i64 wh:i64 cs:i64 r:i64
  w = wh >> 32
  h = wh & 0xffffffff
  col = cs & 0xffffff
  rrect(x, y, w, h - r, pk(0, col, 256))
  for j 0 r
    d = r * 2 - j * 2 - 1
    s = r * 16 - isqrt(4 * r * r - d * d) * 8
    i = (imax(s, 0) + 15) / 16
    x0 = x + ((cs >> 24) & 1) * i
    x1 = x + w - ((cs >> 25) & 1) * i
    rrect(x0, y + h - r + (r - 1 - j), x1 - x0, 1, pk(0, col, 256))
  end
endfn
; 1 for what puts something to be read or looked at on the screen; 0 for places to press, pointers and what steers the drawing
fn ua_shows what:i64 -> i64
  if what == UL_HIT
    ret 0
  end
  if what == UL_CUR
    ret 0
  end
  if what == UL_OFF
    ret 0
  end
  if what == UL_TIPA
    ret 0
  end
  if what == UL_TIPPG
    ret 0
  end
  if what == UL_DRAG
    ret 0
  end
  if what == UL_CARRY
    ret 0
  end
  if what == UL_GLIDE
    ret 0
  end
  ret 1
endfn
fn ua_draw win:i64 x:i64 y:i64 w:i64 h:i64 -> i64
  st = ua_get(win, UA_ST)
  if st == US_NONE
    ret 0
  end
  ; a panel at the side of the screen stands on the side's own glass
  if wm_docked(win) == 0
    appcard(x, y, w, h)
  end
  if st == US_DEAD
    ; -12: it was never started, for want of memory (shell/usrwin.p). That is no error of the app's, and there is no report
    if ua_get(win, UA_CODE) == -12
      dkc(F_ROWT, x, w, y + h / 2 - 70, AT_PROG_ROOM, th_ink())
      dkc(F_BODY, x, w, y + h / 2 - 36, AT_PROG_ROOM2, th_muted())
    else
      dkc(F_ROWT, x, w, y + h / 2 - 70, AT_PROG_DEAD, th_ink())
      dkc(F_BODY, x, w, y + h / 2 - 36, AT_PROG_DEAD2, th_muted())
    end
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
  o = win * 8192
  i = 0
  ; what a program may paint on: the content of its window, a pixel inside its edge
  lef = 1
  rig = w - 1
  bot = h - 1
  ; the shell of a mode has no title bar: all of the screen is its own (shell/mode.p)
  top = TITLEH
  if mds_of(wget(win, W_APP)) != 0
    top = 0
    lef = 0
    rig = w
    bot = h
  end
  ; the shell's table of clickable places is shared: one window takes 200 at most
  hits = 0
  ; privacy mode: 1 while the words of this window are covered, and 1 inside a part the program marked
  pmn = pm_now()
  pmi = 0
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
    ew = (d >> 16) & 65535
    eh = d & 65535
    if what == UL_LINE
      ew = d & 65535
      eh = 1
    end
    ; boxes are cut to the content; everything else must lie inside it whole or is left out
    box = 0
    if what == UL_RECT
      box = 1
    end
    if what == UL_LINE
      box = 1
    end
    if what == UL_HIT
      box = 1
    end
    if what == UL_CUR
      box = 1
    end
    if what == UL_OFF
      box = 1
    end
    if what == UL_PIC
      box = 1
    end
    if what == UL_RUN
      box = 1
    end
    ; where a run of letters starts: its pen and its line, which may lie outside the box it is cut to
    rox = ex + ((c >> 24) & 65535) - 32768
    roy = ey + ((c >> 40) & 65535) - 32768
    if what == UL_DRAG
      box = 1
    end
    if what == UL_CARRY
      box = 1
    end
    if what == UL_TIPA
      box = 1
    end
    if what == UL_BST
      box = 1
    end
    if (what - UL_LAY) * (what - UL_LAYE) == 0
      box = 1
    end
    if what == UL_PIX
      box = 1
    end
    ; the corner of a box before it is cut
    bx0 = ex
    by0 = ey
    ; where the whole picture would lie, before the entry is cut to the window
    pox = ex - ((c >> 48) & 65535)
    poy = ey - ((c >> 32) & 65535)
    ok = 1
    if ex < 0 - 4096
      ok = 0
    end
    if ey < 0 - 4096
      ok = 0
    end
    if ex > 8192
      ok = 0
    end
    if ey > 8192
      ok = 0
    end
    if ok != 0
      if box != 0
        if ex < lef
          ew -= lef - ex
          ex = lef
        end
        if ey < top
          eh -= top - ey
          ey = top
        end
        ew = imin(ew, rig - ex)
        eh = imin(eh, bot - ey)
        if ew <= 0
          ok = 0
        end
        if eh <= 0
          ok = 0
        end
      else
        if ex < lef
          ok = 0
        end
        if ey < top
          ok = 0
        end
        if ex >= rig
          ok = 0
        end
        if ey >= bot
          ok = 0
        end
      end
    end
    if what == UL_HIT
      hits += 1
    end
    if what == UL_KEY
      hits += 1
    end
    if what == UL_BTN
      hits += 1
    end
    if what == UL_OFF
      hits += 1
    end
    if hits > 200
      ok = 0
    end
    if ok == 0
      ; a box of a travelling part that is not in sight
      if what == UL_RECT
        glide_next()
      end
    end
    if pmn != 0
      if what == UL_OPEN
        pmi = 0
      end
      if what == UL_PRIV
        pmi = 1
        if ok != 0
          rrect(x + ex, y + ey, imin(ew, rig - ex), imin(eh, bot - ey), pk(6, mix(th_card(), th_ink(), 76), 256))
        end
      end
      if what == UL_RECT
        ; the bar where typing goes on (apps/line.p): its place would say how long the covered words are
        if (ew << 16) | eh == 131092
          ok = 0
        end
      end
      if ua_shows(what) != 0
        if pmi != 0
          ok = 0
        end
        if ok != 0
          ; pictures and letters of the program's own: nobody but the program knows what is on them
          k = 0
          if what == UL_PIX
            k = 1
          end
          if what == UL_PIC
            k = 1
          end
          if what == UL_RUN
            k = 1
          end
          if k != 0
            ok = 0
            rrect(x + ex, y + ey, imin(ew, rig - ex), imin(eh, bot - ey), pk(6, mix(th_card(), th_ink(), 40), 256))
          end
          if what == UL_TIP
            if ax & 65536 == 0
              ok = 0
            end
          end
          if what == UL_TEXT
            if ax & 256 == 0
              if pm_plain(s) == 0
                ok = 0
                f = ua_font(ax & 255)
                al = (c >> 32) & 3
                room = d & 65535
                bw = fasc(f) * 9
                if al == 2
                  ex = imax(ex - bw, lef)
                end
                if al == 1
                  bw = imin(bw, imax(room - 12, 8))
                  ex += (room - bw) / 2
                  room = bw
                end
                if room == 0
                  room = bw
                end
                if bot - ey >= fasc(f)
                  bw = pm_bar(f, x + ex, y + ey, imax(imin(room, rig - ex), 1))
                end
              end
            end
          end
        end
      end
    end
    if ok != 0
      if what == UL_GLIDE
        glide(x + ex, y + ey, imin(c & 65535, 4096), imin(ax & 255, 3) | (ax & 256))
      end
      if what == UL_RECT
        al = imin((c >> 32) & 65535, 256)
        rd = imin((c >> 48) & 32767, imin(ew, eh) / 2)
        co = 0
        if rd == 0
          if al == 256
            if ey + eh >= bot
              if eh > 14
                ; with tabs down the side the left corner is theirs
                if ex <= lef
                  if ts_side(win) == 0
                    co = 1
                  end
                end
                if ex + ew >= rig
                  co = co | 2
                end
              end
            end
          end
        end
        if co != 0
          sr = sheet_r(h)
          if sr == 14
            ua_corner(x + ex, y + ey, (ew << 32) | eh, ua_col(c & 0x1ffffff), co)
          else
            ua_round(x + ex, y + ey, (ew << 32) | eh, ua_col(c & 0x1ffffff) | co << 24, imin(sr, eh))
          end
        else
          rrect(x + ex, y + ey, ew, eh, pk(rd, ua_col(c & 0x1ffffff), al))
        end
      end
      if what == UL_LINE
        sep(x + ex, y + ey, ew)
      end
      if what == UL_HIT
        hit(imin(ax & 1023, 998), x + ex, y + ey, ew, eh)
      end
      if what == UL_TIPA
        tip_area(imin(ax & 511, 400), x + ex, y + ey, ew, eh)
      end
      if what == UL_BST
        bst_mark(imin(ax & 1023, 998), x + ex, y + ey, ew | (c & 1) << 32)
      end
      if what == UL_LAY
        lay_head(win, c & 511)
      end
      if what == UL_LAYE
        lay_row(win, ax, x + ex, y + ey, ew << 32 | eh, c)
      end
      if what == UL_TIPPG
        tip_page(ax & 63)
      end
      if what == UL_TIP
        tips(ax & 4095, s)
      end
      if what == UL_CUR
        cur_area(x + ex, y + ey, ew, eh, imin(ax & 255, CU_WAIT))
      end
      if what == UL_PIC
        if wget(win, W_APP) == A_IMG
          view_blit(x + pox, y + poy, ax & 1023, ((x + ex) << 32) | (y + ey), (ew << 32) | eh, c & 0xffffffff)
        end
      end
      if what == UL_OFF
        if ax & 1024 == 0
          ux_off(x + ex, y + ey, ew, eh, ax & 1023)
        else
          ux_hint(x + ex, y + ey, ew, eh, ax & 1023)
        end
      end
      ; letters from the window's own sheet (apps/sheet.p checks every one), cut to the box
      if what == UL_RUN
        sh_clip(x + ex, y + ey, x + ex + ew, y + ey + eh)
        sh_run(win, x + rox, y + roy, c & 0xffffff, s)
        sh_clip(0, 0, 0, 0)
      end
      if what == UL_CARRY
        ew = imin(ew, rig - ex)
        eh = imin(eh, bot - ey)
        cy_area((win << 12) | imin(ax & 1023, 998), x + ex, y + ey, ew, eh, (ax >> 12) & 31)
      end
      if what == UL_SLIDER
        ew = imin(ew, rig - ex)
        eh = imin(eh, bot - ey)
        ux_slider((win << 12) | imin(ax & 1023, 998), x + ex, y + ey, ew, eh)
      end
      ; a piece of one of its own pictures: ax is slot | zoom << 8 | radius << 18 | smooth << 25, c the slot's pixel at the corner of the box before the cut
      if what == UL_PIX
        ps = ax & 255
        if ps != 0
          if ps < PIX_N
            if pix_g(ps, 0) == win + 1
              ew = imin(ew, rig - ex)
              eh = imin(eh, bot - ey)
              if ew > 0
                if eh > 0
                  pix_paint(ax & 0x3ffffff, x + bx0, y + by0, ((x + ex) << 48) | ((y + ey) << 32) | (ew << 16) | eh, c)
                end
              end
            end
          end
        end
      end
      if what == UL_DRAG
        ew = imin(ew, rig - ex)
        eh = imin(eh, bot - ey)
        if ew > 0
          if eh > 0
            uk = imin(ax & 1023, 998)
            ux_drag_rows((win << 12) | uk, clamp(c, 0, 999 - uk), x + ex, y + ey, ew, eh)
          end
        end
      end
      if what == UL_KEY
        ew = imin(ew, rig - ex)
        eh = imin(eh, bot - ey)
        if eh >= 28
          kind_set(imin((ax >> 16) & 255, 3))
          key_btn(imin(ax & 1023, 998), x + ex, y + ey, (ew << 16) | eh, s)
        end
      end
      if what == UL_BTN
        ew = imin(ew, rig - ex)
        if bot - ey >= 34
          hot_set((ax >> 16) & 1)
          btns(imin(ax & 1023, 998), x + ex, y + ey, ew, s)
        end
      end
      ; pictures of the desktop's own: a square of d pixels, and it must fit
      sq = d & 1023
      fits = 0
      if sq > 0
        if ex + sq <= rig
          if ey + sq <= bot
            fits = 1
          end
        end
      end
      if fits != 0
        if what == UL_IC
          ic(ax & 255, x + ex, y + ey, sq, c & 0xffffff)
        end
        if what == UL_ICON
          icon(ax & 255, x + ex, y + ey, sq, c & 7)
        end
        if what == UL_TILE
          tile(ax & 255, x + ex, y + ey, sq, c & 7)
        end
        if what == UL_ICAT
          ic_at(x + ex, y + ey, sq, c & 0xffffff)
          ua_set(win, UA_ICAT, 1)
        end
        if what == UL_FACE
          ws_portrait(x + ex + sq / 2, y + ey + sq / 2, sq / 2, ua_font(ax & 255))
        end
        if what == UL_FICON
          if icf(ax & 255, x + ex, y + ey, sq, c & 0xffffff) == 0
            ic(ax & 255, x + ex, y + ey, sq, (c >> 24) & 0xffffff)
          end
        end
        ; an agent's moving picture (shell/ui.p), which the desktop has: which agent, and in which of its three moods
        if what == UL_AGENT
          if sq == AG_SIZE
            agent_sprite(imin(ax & 15, 4), imin((ax >> 8) & 3, 2), x + ex, y + ey)
          end
        end
      end
      if what == UL_ICAT
        ua_set(win, UA_ICAT, fits)
      end
      ; a rounded box that runs from one colour at the left to another at the right (shell/draw2.p): whole or not at all
      if what == UL_GRAD
        if ew > 0
          if eh > 0
            if ex + ew <= rig
              if ey + eh <= bot
                rd = imin((ax >> 16) & 255, imin(ew, eh) / 2)
                grad(x + ex, y + ey, ew, eh, (rd << 16) | imin(ax & 511, 256), c & 0xffffffffffff)
              end
            end
          end
        end
      end
      ; the picture of a game that comes with NeOS (shell/gameart.p)
      if what == UL_ART
        if ew > 0
          if eh > 0
            if ex + ew <= rig
              if ey + eh <= bot
                art(ax & 31, x + ex, y + ey, (ew << 16) | eh, c & 0xffff)
              end
            end
          end
        end
      end
      ; one of the curves of the system's last minute (shell/pstbump.p): the desktop has the readings, the program says where,
      ; in which colour and to what height (0: as high as the highest reading)
      if what == UL_CURVE
        if ew > 1
          if eh > 4
            if ex + ew <= rig
              if ey + eh <= bot
                k = imin(ax & 7, 5)
                top = (c >> 32) & 65535
                hv = static UAH
                for j 0 60
                  hv.u64[j] = sys_hist(k, j)
                  if (c >> 32) & 65535 == 0
                    top = imax(top, hv.u64[j])
                  end
                end
                spark(x + ex, y + ey, (ew << 40) | (eh << 24) | ua_col(c & 0x1ffffff), hv, (60 << 40) | imax(top, 1))
              end
            end
          end
        end
      end
      ; the NeOS mark on its tile, in one of its three sizes, or the picture of a theme (3, 7, 11)
      if what == UL_BRAND
        bw = 44
        bh = 34
        if ax & 3 == 1
          bw = 54
          bh = 42
        end
        if ax & 3 == 2
          bw = 144
          bh = 110
        end
        if ax & 3 == 3
          bw = I_LOOK0_W
          bh = I_LOOK0_H
        end
        if ex + bw <= rig
          if ey + bh <= bot
            brand(x + ex, y + ey, ax & 15)
          end
        end
      end
      if what == UL_TEXT
        f = ua_font(ax & 255)
        if bot - ey >= fasc(f)
          col = ua_col(c & 0x1ffffff)
          al = (c >> 32) & 3
          room = rig - ex
          if al == 2
            ; ends at x
            tw = dtw(f, s)
            if tw <= ex - lef
              was = pm_raw(1)
              r = dt(f, x + ex - tw, y + ey, s, col)
              was = pm_raw(was)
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
            was = pm_raw(1)
            ua_text(f, x + ex, y + ey, s, fit(room, col))
            was = pm_raw(was)
          end
        end
      end
    end
    ; a stroke of a line icon, in the 24 units of the square the entry before it set up; only inside that square
    if what == UL_ICL
      if ua_get(win, UA_ICAT) != 0
        ic_l(clamp(ex, 0, 24), clamp(ey, 0, 24), clamp((d >> 16) & 255, 0, 24), clamp(d & 255, 0, 24))
      end
    end
    ; a ring of such an icon: its middle and how far out it reaches
    if what == UL_ICRING
      if ua_get(win, UA_ICAT) != 0
        ic_ring(clamp(ex, 0, 24), clamp(ey, 0, 24), clamp(d & 255, 0, 12))
      end
    end
  end
  ua_set(win, UA_ICAT, 0)
  gl = static GLP
  gl.u64[0] = 0
  ret 1
endfn
