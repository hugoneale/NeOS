; edit.p: what is seen of Edit layout: the bar of tools over the dock, the card beside the chosen thing, and the line that takes a wish in words.
; What is chosen and dragged is in shell/latui.p, how a thing with a look of its own is drawn in shell/style.p, and every change, whatever
; made it, is one record of shell/latedit.p: so all of it is kept, and goes back with Undo. docs/LATTICE.md, "Edit layout".
; Compact P-Type (lowered by `p op`).
; cells: 0 the tool in use, 1 for only this, all of its kind or everything, 2 the strip of colours is open, 3 4 its hue and how light, 5 letters in
; the line, 6 the line has the keys, 7 what it answers (a string, or 0), 8 when that was said, 9 the side of the card + 1, 10 the slider that is held,
; 11 to 14 the card's place, 15 the card is closed, 16 the part the line is for when nothing is chosen (PT_), 17 the colour everything was given + 1,
; 18 the thing the card was last drawn for, 19 20 the top and the height of the bar of tools
static EYS 192
static EYB 128           ; the line
static EYL 128
static EYW 1024          ; how easily writing reads on the two bars and on what was drawn last, 0 to 2
const UX_EY 3680
const EY_N 110
const EY_TOOLS 13        ; 0 Undo 1 Redo 2 Put back 3 Move 4 Size 5 Room 6 Hide 7 Colour 8 Shape 9 See-through 10 Text 11 Shadow 12 Bars
const EY_SAY 13
const EY_DONE 14
const EY_X 16
const EY_SC 17           ; 17 to 19 only this, all of its kind, everything
const EY_SW 24           ; 24 to 30 the colours, the last opens the strip
const EY_HUE 31
const EY_DEEP 32
const EY_SL 34           ; 34 corners, 35 see-through
const EY_T 36            ; the tiles of the groups, four each from here
const EY_MAX 120
const EY_W 380
; what is chosen
const EC_NONE 0
const EC_BARS 1
const EC_WINS 2
const EC_MENUS 3
const EC_BTNS 4
const EC_PART 5
; the groups of the card
const EG_PLACE 0
const EG_SEEN 1
const EG_FILL 2
const EG_FORM 3
const EG_ROUND 4
const EG_SIZE 5
const EG_SHOW 6
const EG_CLEAR 7
const EG_DEEP 8
const EG_TSIZE 9
const EG_ORDER 10
const EG_WIDE 11
const EG_ROOM 12
const EG_HIDE 13
const EG_N 14
; the colours that are offered, and the words a look of one thing can be asked for in: the word, which kind of change (LP_), how much
static EY_COLS hex fbeeec2b26241b2b552c6a526b4bb8c43a4e
bytes EY_WORDS "square 8 1 sharp 8 1 soft 8 9 softer 8 9 round 8 15 rounded 8 15 rounder 8 21 pill 8 256 clear 9 31 glass 9 31 glassy 9 31 see-through 9 31 transparent 9 41 solid 9 1 opaque 9 1 flat 10 1 shadow 10 2 deep 10 3 deeper 10 3 floats 10 3 tiny 11 1 small 11 1 smaller 11 1 medium 11 2 big 11 3 bigger 11 3 large 11 3 larger 11 3 icon 12 1 icons 12 1 picture 12 1 word 12 2 words 12 2 both 12 3 attach 1 1 attached 1 1 edge 1 1 float 1 0 floating 1 0 autohide 5 1 auto-hide 5 1 auto 5 1 using 5 1 hide 5 2 hidden 5 2 always 5 0 show 5 0 stay 5 0 pin 5 0 ."

fn ey k:i64 -> i64
  s = static EYS
  ret s.u64[k]
endfn
fn ey_set k:i64 v:i64
  s = static EYS
  s.u64[k] = v
endfn
fn ey_is id:i64 -> i64
  if (id - UX_EY) u< EY_N
    ret 1
  end
  ret 0
endfn
fn ey_kind s:i64 -> i64
  if s == 0
    ret EC_NONE
  end
  if s == LS_BARS
    ret EC_BARS
  end
  if s == LS_APPW
    ret EC_WINS
  end
  if s >= LS_BTN
    if s < LS_WT
      ret EC_BTNS
    end
  end
  if (s - LS_MENU) u< 700
    if lte(2) == KEY_ALL
      ret EC_MENUS
    end
  end
  ret EC_PART
endfn
fn ey_what -> i64
  ret ey_kind(lte(1))
endfn
; everything, when nothing is chosen
fn ey_scope -> i64
  if lte(1) == 0
    ret 2
  end
  ret ey(1)
endfn
fn ey_fresh
  ey_set(1, 0)
  ey_set(2, 0)
  ey_set(15, 0)
  ey_set(7, 0)
  ey_set(6, 0)
  t = 7
  if ey_what() == EC_PART
    t = 3
  end
  ey_set(0, t)
endfn
; opened from a menu: part p of the desktop (PT_), window w, with the line ready to be typed in
fn ey_open p:i64 w:i64
  lt_edit(1)
  if p == PT_TOP
    lte_set(1, LS_BARS)
    lte_set(2, 1)
  end
  if p == PT_DOCK
    lte_set(1, LS_BARS)
    lte_set(2, 2)
  end
  if p == PT_WIN
    if w != 0
      lte_set(1, LS_APPW)
      lte_set(2, wget(w, W_APP))
      lte_set(16, w)
    end
  end
  ey_fresh()
  ey_set(16, p)
  ey_set(5, 0)
  ey_set(6, 1)
endfn
; is x, y on the bar of tools or on the card?
fn ey_at x:i64 y:i64 -> i64
  if lt_on() == 0
    ret 0
  end
  if gget(G_START) != 0
    ret 0
  end
  k = ux_key(x, y)
  if ey_is(k) != 0
    ret 1
  end
  if (y - ey(19)) u< ey(20)
    if k == UX_BLOCK
      ret 1
    end
  end
  if (x - ey(11)) u< ey(13)
    if (y - ey(12)) u< ey(14)
      ret 1
    end
  end
  ret 0
endfn

; ---------------------------------------------------------------- what a thing looks like now, and giving it another look
; one value for the thing chosen, for its kind, or for everything; 0: as it ships
fn ey_val what:i64 -> i64
  q = ey_scope()
  k = ey_what()
  if q == 0
    ret sty_get(lte(1), lte(2), k, what)
  end
  if q == 1
    if what == LP_PLACE
      ret le_get(LS_BARS, 1, what)
    end
    if what == LP_HIDE
      ret le_get(LS_BARS, 1, what)
    end
    ret le_get(LS_KIND, k, what)
  end
  if what == LP_FILL
    if lk(LK_HUE) < 0
      ret 0
    end
    ret ey(17)
  end
  if what == LP_FORM
    c = lk(LK_CORNER)
    if c < 0
      ret 0
    end
    ret c * 14 / 8 + 1
  end
  if what == LP_CLEAR
    c = lk(LK_CARD_OPACITY)
    if c < 0
      ret 0
    end
    ret 101 - c * 100 / 256
  end
  ret le_get(LS_KIND, OF_WIN, what)
endfn
; what things of kind k were given by themselves is taken away, for what is now said for all of them. 0: every kind
fn ey_sweep k:i64 what:i64
  n = lec(6)
  for j 0 n
    s = le_rec(j, 0)
    if s >= 0
      if le_rec(j, 2) == what
        c = s
        if s == LS_KIND
          c = 0 - 1
          if k == 0
            c = 0
          end
        end
        if k != 0
          ; a menu keeps its look under a key of its own among its entries
          c = 0
          if s == LS_BARS
            c = EC_BARS
          end
          if s == LS_APPW
            c = EC_WINS
          end
          if (s - LS_MENU) u< 700
            c = EC_MENUS
          end
          if (s - LS_BTN) u< 1000
            c = EC_BTNS
          end
          if c != k
            c = 0 - 1
          end
        end
        if c >= 0
          le_put(s, le_rec(j, 1), what, 0)
        end
      end
    end
  end
endfn
; the whole look takes a number: the same numbers VEGA, Settings and a theme change (apps/look.txt)
fn ey_look what:i64 v:i64
  le_look()
  lk_begin()
  if what == LP_FILL
    ey_set(17, v)
    if v == 0
      for k LK_HUE LK_SCENE
        lkv_set(LKB_DRAFT, k, 0 - 1)
      end
      for k 0 LK_CARD_OPACITY
        lkv_set(LKB_DRAFT, k, 0 - 1)
      end
      lkv_set(LKB_DRAFT, LK_ACCENT, 0 - 1)
      for k LK_GLASS LK_SCENE_A
        lkv_set(LKB_DRAFT, k, 0 - 1)
      end
    else
      gn_lch(v - 1)
      L = gns(0)
      C = gns(1)
      dark = ss_get(S_DARK)
      if L < 300
        dark = 1
      end
      if L > 900
        dark = 0
      end
      lkv_set(LKB_DRAFT, LK_HUE, gns(2))
      lkv_set(LKB_DRAFT, LK_VIVID, clamp(C * 100 / 180, 0, 100))
      lkv_set(LKB_DRAFT, LK_TINT, clamp(C * 2 / 3, 8, 60))
      lkv_set(LKB_DRAFT, LK_TONE, 88 - dark * 74)
      gn_grow()
    end
  end
  if what == LP_FORM
    c = 0 - 1
    if v > 0
      c = clamp(((v - 1) * 8 + 7) / 14, 0, 24)
    end
    lkv_set(LKB_DRAFT, LK_CORNER, c)
  end
  if what == LP_CLEAR
    c = 0 - 1
    if v > 0
      c = clamp((101 - v) * 256 / 100, 120, 256)
    end
    lkv_set(LKB_DRAFT, LK_CARD_OPACITY, c)
  end
  gns_set(17, 1)
  bad = lk_go()
  gns_set(17, 0)
  ; the editor has a way back of its own, so nothing is on trial
  lks_set(1, 0)
  if le_held() == 0
    lk_save()
  end
endfn
; kind of change what becomes v, for what the card is for. All of it is one step, also while a slider is held
fn ey_put what:i64 v:i64
  q = ey_scope()
  k = ey_what()
  was = le_held()
  if was == 0
    le_hold(1)
  end
  if q == 0
    le_put(lte(1), lte(2), what, v)
  end
  if q == 1
    if k == EC_BARS
      if (what - LP_PLACE) * (what - LP_HIDE) == 0
        le_put(LS_BARS, 1, what, v)
        le_put(LS_BARS, 2, what, v)
        k = 0
      end
    end
    if k != 0
      ey_sweep(k, what)
      le_put(LS_KIND, k, what, v)
    end
  end
  if q == 2
    ey_sweep(0, what)
    if what == LP_DEEP
      for j OF_BARS 5
        le_put(LS_KIND, j, what, v)
      end
    else
      ey_look(what, v)
    end
  end
  if was == 0
    le_hold(0)
  end
endfn
; the whole look as it ships, as far as the editor changes it
fn ey_plain
  if lks(0) == 0
    ret
  end
  le_look()
  for k 0 LK_N
    if (k - LK_DARK) * (k - LK_THEME) * (k - LK_PULSE) != 0
      lkv_set(LKB_NOW, k, 0 - 1)
    end
  end
  ss_put(S_BIGTEXT, 0)
  ey_set(17, 0)
  lk_apply()
  lk_save()
endfn
; what is offered has to be read on: a colour on which neither white nor black writing does is made darker until white does
fn ey_safe c:i64 -> i64
  if lk_contrast(0xffffff, c) >= 46
    ret c
  end
  if lk_contrast(0x1c1216, c) >= 47
    ret c
  end
  gn_lch(c)
  L = gns(0)
  C = gns(1)
  H = gns(2)
  ret gn_fit(gn_read(L, C, H, 0xffffff, 46, 0 - 6), C, H)
endfn
fn ey_col i:i64 -> i64
  t = static EY_COLS
  ret t[i * 3] << 16 | t[i * 3 + 1] << 8 | t[i * 3 + 2]
endfn
; the colour the strip stands at
fn ey_mine -> i64
  ret ey_safe(gn_fit(160 + ey(4) * 79 / 10, 150, ey(3)))
endfn
; the form tile i stands for
fn ey_form i:i64 -> i64
  if i == 0
    ret 1
  end
  if i == 1
    ret 9
  end
  if i == 3
    ret LR_PILL + 1
  end
  if ey_what() == EC_BTNS
    ret 14
  end
  ret 15
endfn

; ---------------------------------------------------------------- choosing
; row i belongs to a bar or a window: that one's row, or -1
fn ey_whole i:i64 -> i64
  if i < 0
    ret 0 - 1
  end
  s = ltr(i, 0)
  n = lte(9)
  if s == LS_DOCK
    ret ey_row(LS_BARS, 2)
  end
  if (s - LS_BAR) * (s - LS_LEFT) == 0
    ret ey_row(LS_BARS, 1)
  end
  for j 0 n
    if ltr(j, 7) & 255 == ltr(i, 7) & 255
      if ltr(j, 0) == LS_APPW
        ret j
      end
      if ltr(j, 1) == KEY_ALL
        ret j
      end
    end
  end
  ret 0 - 1
endfn
fn ey_row s:i64 k:i64 -> i64
  n = lte(9)
  for j 0 n
    if ltr(j, 0) == s
      if ltr(j, 1) == k
        ret j
      end
    end
  end
  ret 0 - 1
endfn
fn ey_pick i:i64
  if i < 0
    ret
  end
  lte_set(1, ltr(i, 0))
  lte_set(2, ltr(i, 1))
  lte_set(16, ltr(i, 7) & 255)
  ey_fresh()
endfn
; why tool t cannot be used now, or 0
fn ey_why t:i64 -> i64
  k = ey_what()
  if t == 0
    if le_undos() == 0
      ret AT_LT_NONE
    end
  end
  if t == 1
    if le_redos() == 0
      ret AT_LY_NOREDO
    end
  end
  if t == 2
    if le_any() + el_ge(lk(LK_HUE), 0) + el_ge(lk(LK_CORNER), 0) + ss_get(S_BIGTEXT) == 0
      ret AT_LT_NONE
    end
  end
  if (t - 3) u< 4
    if k == EC_NONE
      ret AT_LT_PICK
    end
    if k == EC_BARS
      if (t - 4) u< 2
        ret AT_LY_NOBAR
      end
    end
    if k == EC_WINS
      if t <= 4
        ret AT_LY_NOWIN
      end
      ret AT_LY_NOPART
    end
    if k == EC_MENUS
      ret AT_LY_NOPART
    end
    if k == EC_BTNS
      if t != 4
        ret AT_LY_NOBTN
      end
    end
  end
  ret 0
endfn
; the group of the card tool t is about
fn ey_group t:i64 -> i64
  k = ey_what()
  if ey_scope() == 2
    k = EC_NONE
  end
  if t == 12
    ret EG_PLACE
  end
  if t == 3
    if k == EC_BARS
      ret EG_PLACE
    end
    ret EG_ORDER
  end
  if t == 4
    if k == EC_BTNS
      ret EG_SIZE
    end
    ret EG_WIDE
  end
  if t == 5
    ret EG_ROOM
  end
  if t == 6
    if k == EC_BARS
      ret EG_SEEN
    end
    ret EG_HIDE
  end
  if t == 7
    ret EG_FILL
  end
  if t == 8
    if (k - EC_BARS) * (k - EC_BTNS) == 0
      ret EG_FORM
    end
    ret EG_ROUND
  end
  if t == 9
    ret EG_CLEAR
  end
  if t == 10
    ret EG_TSIZE
  end
  ret EG_DEEP
endfn
; the groups of the card, one bit each
fn ey_groups -> i64
  k = ey_what()
  if ey_scope() == 2
    ret 1 << EG_FILL | 1 << EG_ROUND | 1 << EG_CLEAR | 1 << EG_DEEP | 1 << EG_TSIZE
  end
  if k == EC_BARS
    ret 1 << EG_PLACE | 1 << EG_SEEN | 1 << EG_FILL | 1 << EG_FORM | 1 << EG_CLEAR | 1 << EG_DEEP
  end
  if k == EC_BTNS
    m = 1 << EG_FILL | 1 << EG_FORM | 1 << EG_SIZE | 1 << EG_DEEP
    i = lt_row()
    both = ey(1)
    if i >= 0
      both |= (ltr(i, 7) >> 32) & 1
    end
    if both != 0
      m |= 1 << EG_SHOW
    end
    ret m
  end
  if k == EC_PART
    ret 1 << EG_ORDER | 1 << EG_WIDE | 1 << EG_ROOM | 1 << EG_HIDE
  end
  ret 1 << EG_FILL | 1 << EG_ROUND | 1 << EG_CLEAR | 1 << EG_DEEP
endfn
fn ey_tool t:i64
  if ey_why(t) != 0
    ret
  end
  ey_set(7, 0)
  if t == 0
    le_undo()
    ret
  end
  if t == 1
    le_redo()
    ret
  end
  if t == 2
    lt_do(1)
    ret
  end
  if t == 12
    ; the top bar, and pressed again the dock: also when they are hidden
    d = 1
    if lte(1) == LS_BARS
      d = 3 - lte(2)
    end
    lte_set(1, LS_BARS)
    lte_set(2, d)
    lte_set(16, 0)
    ey_fresh()
    ey_set(0, 12)
    ret
  end
  ey_set(15, 0)
  if ey_what() == EC_PART
    if t == 6
      lt_do(6)
      ret
    end
    if t >= 7
      ; how it looks is a matter of the bar or the window it is in
      if t != 10
        i = ey_whole(lt_row())
        if i >= 0
          ey_pick(i)
        else
          ey_set(1, 2)
        end
      end
    end
  end
  if t == 10
    ey_set(1, 2)
  end
  if (ey_groups() >> ey_group(t)) & 1 == 0
    ; a thing without it: for all of them
    ey_set(1, 2)
  end
  ey_set(0, t)
endfn

; ---------------------------------------------------------------- said in words
fn ey_say k:i64
  ey_set(7, k)
  ey_set(8, mo_clock())
endfn
fn ey_letter c:i64 -> i64
  if (c - 97) u< 26
    ret 1
  end
  if c == 45
    ret 1
  end
  ret 0
endfn
; the word of n letters at a of the line in the table: kind of change << 16 | how much, or -1
fn ey_word l:buf a:i64 n:i64 -> i64
  p = 0
  while EY_WORDS(p) != 46
    i = 0
    ok = 1
    while EY_WORDS(p) != 32
      if i >= n
        ok = 0
      else
        if EY_WORDS(p) != l[a + i]
          ok = 0
        end
      end
      i += 1
      p += 1
    end
    if i != n
      ok = 0
    end
    v = 0
    w = 0
    p += 1
    for k 0 2
      w = v
      v = 0
      while EY_WORDS(p) != 32
        v = v * 10 + EY_WORDS(p) - 48
        p += 1
      end
      p += 1
    end
    if ok != 0
      ret w << 16 | v
    end
  end
  ret 0 - 1
endfn
fn ey_search l:buf n:i64 -> i64
  for i 0 n
    if i + 6 <= n
      if l[i] << 40 | l[i + 1] << 32 | l[i + 2] << 24 | l[i + 3] << 16 | l[i + 4] << 8 | l[i + 5] == 0x736561726368
        ret 1
      end
    end
  end
  ret 0
endfn
; can the thing that is chosen have this?
fn ey_has what:i64 -> i64
  k = ey_what()
  if k == EC_PART
    if what == LP_HIDE
      ret 1
    end
    ret 0
  end
  if (what - LP_PLACE) * (what - LP_HIDE) == 0
    ret el_ge(1, iabs(k - EC_BARS) + 1)
  end
  if (what - LP_SIZE) * (what - LP_SHOW) == 0
    ret el_ge(1, iabs(k - EC_BTNS) + 1)
  end
  if what == LP_CLEAR
    if k == EC_BTNS
      ret 0
    end
  end
  ret 1
endfn
; the part of the desktop the words of a whole look are about
fn ey_part -> i64
  if ey_scope() == 2
    if lte(1) == 0
      ret imax(ey(16), 0)
    end
    ret PT_ALL
  end
  k = ey_what()
  if k == EC_BARS
    ret PT_TOP + lte(2) - 1
  end
  if k == EC_WINS
    ret PT_WIN
  end
  if k == EC_MENUS
    ret PT_WIN
  end
  ret PT_ALL
endfn
; do what stands in the line
fn ey_run
  n = ey(5)
  b = static EYB
  l = static EYL
  for i 0 n
    l[i] = dr_low(b[i])
  end
  if n == 0
    ret
  end
  a = static ATB
  w = atext(AT_T_UNDO)
  back = gn_back(l, n)
  if uw_eq(l, n, a, w) != 0
    back = 1
  end
  if back != 0
    if le_undos() == 0
      ey_say(AT_BW_NOUNDO)
    else
      le_undo()
      ey_set(5, 0)
      ey_say(AT_BW_WENT)
    end
    ret
  end
  for i 0 n
    if l[i] == 63
      ; a question is not a wish
      ey_say(AT_BW_NOWORD)
      ret
    end
  end
  le_hold(1)
  did = 0
  ; what the chosen thing can be given by itself
  if ey_scope() < 2
    no = 0
    i = 0
    while i < n
      if ey_letter(l[i]) == 0
        i += 1
      else
        e = i
        while e < n
          if ey_letter(l[e]) == 0
            break
          end
          e += 1
        end
        if e - i == 2
          if l[i] == 110
            if l[i + 1] == 111
              no = 1
            end
          end
        end
        k = ey_word(l, i, e - i)
        if k >= 0
          what = k >> 16
          v = k & 0xffff
          mine = ey_has(what)
          if what == LP_HIDE
            ; "hide the search" is about the line in the dock, not about the dock
            if ey_search(l, n) != 0
              mine = 0
            end
          end
          if mine != 0
            if what == LP_DEEP
              if no != 0
                v = 1
              end
            end
            if ey_what() == EC_PART
              v = 1
            end
            if what == LP_HIDE
              if did == 0x10000 + LP_HIDE
                ; "hide it when I am not using it"
                v = 1
              end
            end
            ey_put(what, v)
            did = 0x10000 + what
            for j i e
              l[j] = 32
            end
          end
        end
        i = e
      end
    end
  end
  r = BW_NONE
  s = slice l 0 n
  if ey_scope() < 2
    r = ey_hue(l, n)
  end
  if r == BW_NONE
    if did == 0
      r = ey_whole_look(l, n)
    end
  end
  le_hold(0)
  ey_set(6, 1)
  if r == BW_ON + 16
    ; the answer is there already: a photo stands where the picture would be
    ret
  end
  if r == BW_DIM
    ey_say(AT_BW_DIM)
    ret
  end
  if r == BW_ON
    did = 1
  end
  if did == 0
    if r == BW_SAME
      ey_say(AT_BW_SAME)
    else
      ey_say(AT_BW_NOWORD)
    end
    ret
  end
  ey_set(5, 0)
  if r == BW_ON
    if gns(13) != 0
      ey_say(AT_BW_SOME)
      ret
    end
  end
  ey_say(AT_LY_DID)
endfn
; words about colour, for a thing that can have one of its own: they start from the colour it has
fn ey_hue l:buf n:i64 -> i64
  k = ey_what()
  if (k - 1) u>= 4
    ret BW_NONE
  end
  gn_pass(l, n, 0)
  if gns(12) == 0
    ret BW_NONE
  end
  if gns(16) != 0
    ; the words name another part
    ret BW_NONE
  end
  was = ey_val(LP_FILL) - 1
  p = PT_TOP
  if k == EC_BARS
    p = PT_TOP + lte(2) - 1
  else
    if was < 0
      was = th_acc()
      if k != EC_BTNS
        was = mix(was, ui_glass(), 190)
      end
    end
    s = static DKS
    keep = s.u64[0]
    s.u64[0 + PT_TOP - 1] = was
  end
  bw_load(p)
  gns_set(10, 0)
  gn_pass(l, n, 1)
  did = gns(10)
  colour = 1 << LK_HUE | 1 << LK_VIVID | 1 << LK_TONE | 1 << LK_TINT | 1 << LK_CONTRAST
  if did & colour == 0
    ret BW_NONE
  end
  if gng(LK_HUE) < 0
    gn_lch(bar_tint(p))
    gng_set(LK_HUE, gns(2))
  end
  bw_show(p, did)
  ey_put(LP_FILL, ey_safe(bw_bar()) + 1)
  ret BW_ON
endfn
; words for everything, or for a part that has numbers of its own in the whole look
fn ey_whole_look l:buf n:i64 -> i64
  p = ey_part()
  if p == PT_WALL
    if ss_get(S_WALLPIC) != 0
      ey_say(AT_BW_PHOTO)
      ret BW_ON + 16
    end
  end
  le_look()
  r = BW_NONE
  if p == PT_ALL
    s = slice l 0 n
    if lk_say(s) == 1
      r = BW_ON
    end
  end
  if r == BW_NONE
    r = bw_go(l, n, p)
  end
  if r == BW_ON
    lks_set(1, 0)
    lk_save()
    if gns(16) != 0
      p = gns(16) - 1
    end
    ; one owner for each colour: what was chosen for the bar by itself makes room for what was said
    if p == PT_TOP
      le_put(LS_BARS, 1, LP_FILL, 0)
    end
    if p == PT_DOCK
      le_put(LS_BARS, 2, LP_FILL, 0)
    end
    if p == PT_ALL
      ey_sweep(0, LP_FILL)
      gn_lch(th_acc0())
      ey_set(17, th_acc0() + 1)
    end
  else
    le_unlook()
  end
  ret r
endfn
fn ey_key c:i64 mods:i64 -> i64
  if ey(6) == 0
    ret 0
  end
  if gget(G_START) + gget(G_MENU) + ov(0) != 0
    ret 0
  end
  if mods & 3 != 0
    ret 0
  end
  if c == 27
    if ey(5) != 0
      ey_set(5, 0)
      ret 1
    end
    lt_edit(0)
    ret 1
  end
  if c == 9
    if mods & 8 != 0
      ux_prev()
    else
      ux_next()
    end
    ret 1
  end
  if mods & 4 != 0
    if ln_takes(c) == 0
      ret 0
    end
  end
  if (c - 10) * (c - 13) == 0
    if gget(G_KF) != 0
      ret 0
    end
    ey_run()
    ret 1
  end
  if ln_takes(c) == 0
    ret 0
  end
  gset(G_KF, 0)
  b = static EYB
  if ey(5) == 0
    if c == 208
      ; nothing to rub out: Delete is for what is chosen
      ret 0
    end
  end
  ey_set(5, ln_edit(b, ey(5), EY_MAX, c))
  ey_set(7, 0)
  ret 1
endfn

; ---------------------------------------------------------------- pressed
; slider j (EY_HUE, EY_DEEP, EY_SL ...) at x
fn ey_slide j:i64 x:i64
  v = slider_val(ey(11) + 20, ey(13) - 40, x)
  if j == EY_HUE
    ey_set(3, v * 359 / 100)
    ey_put(LP_FILL, ey_mine() + 1)
  end
  if j == EY_DEEP
    ey_set(4, v)
    ey_put(LP_FILL, ey_mine() + 1)
  end
  if j == EY_SL
    ey_put(LP_FORM, v * 28 / 100 + 1)
  end
  if j == EY_SL + 1
    ey_put(LP_CLEAR, v * 60 / 100 + 1)
  end
endfn
; a press, before anything else sees it: 1 when a slider was taken hold of
fn ey_down id:i64 x:i64 -> i64
  j = id - UX_EY
  ok = 0
  if (j - EY_HUE) u< 2
    ok = 1
  end
  if (j - EY_SL) u< 2
    ok = 1
  end
  if ok == 0
    ret 0
  end
  le_hold(1)
  ey_set(10, j)
  ey_slide(j, x)
  ret 1
endfn
fn ey_moved x:i64
  ey_slide(ey(10), x)
endfn
fn ey_up
  ey_set(10, 0)
  le_hold(0)
  if ey_scope() == 2
    lk_save()
  end
endfn
; tile i of group g
fn ey_tile g:i64 i:i64
  if g == EG_PLACE
    ey_put(LP_PLACE, i)
  end
  if g == EG_SEEN
    ey_put(LP_HIDE, i)
  end
  if g == EG_FORM
    ey_put(LP_FORM, ey_form(i))
  end
  if g == EG_SIZE
    ey_put(LP_SIZE, i + 1)
  end
  if g == EG_SHOW
    ey_put(LP_SHOW, i + 1)
  end
  if g == EG_DEEP
    ey_put(LP_DEEP, i + 1)
  end
  if g == EG_TSIZE
    le_look()
    ss_put(S_BIGTEXT, i)
    lkv_set(LKB_NOW, LK_TEXT_BIG, i)
    lk_save()
  end
  if g == EG_ORDER
    lt_step(i * 2 - 1)
  end
  if g == EG_WIDE
    lt_do(2 + i)
  end
  if g == EG_ROOM
    lt_do(4 + i)
  end
  if g == EG_HIDE
    if i == 0
      lt_do(6)
    else
      j = ey_whole(lt_row())
      if j >= 0
        ey_pick(j)
      end
    end
  end
endfn
fn ey_click id:i64 x:i64
  j = id - UX_EY
  if j != EY_SAY
    ey_set(6, 0)
  end
  if j < EY_TOOLS
    ey_tool(j)
  end
  if j == EY_SAY
    ey_set(6, 1)
    ey_set(7, 0)
  end
  if j == EY_DONE
    lt_edit(0)
  end
  if j == EY_X
    ey_set(15, 1)
    lte_set(1, 0)
  end
  if (j - EY_SC) u< 3
    ey_set(1, j - EY_SC)
    ey_set(2, 0)
    if (ey_groups() >> ey_group(ey(0))) & 1 == 0
      ey_set(0, 7)
    end
  end
  if (j - EY_SW) u< 7
    i = j - EY_SW
    if i < 6
      ey_set(2, 0)
      v = ey_col(i) + 1
      if ey_val(LP_FILL) == v
        ; pressed again: as it ships
        v = 0
      end
      ey_put(LP_FILL, v)
    else
      ey_set(2, 1 - ey(2))
      c = ey_val(LP_FILL) - 1
      if c < 0
        c = th_acc()
      end
      gn_lch(c)
      ey_set(3, gns(2))
      ey_set(4, clamp((gns(0) - 160) * 10 / 79, 0, 100))
    end
  end
  if (j - EY_HUE) u< 2
    ey_slide(j, x)
  end
  if (j - EY_SL) u< 2
    ey_slide(j, x)
  end
  if j >= EY_T
    if j < EY_T + 4 * EG_N
      ey_tile((j - EY_T) / 4, (j - EY_T) & 3)
    else
      ; the line of a closed group
      for t 3 EY_TOOLS
        if ey_group(t) == j - EY_T - 4 * EG_N
          ey_set(0, t)
          break
        end
      end
    end
  end
endfn

; ---------------------------------------------------------------- drawing: the bar of tools
fn ey_line -> i64
  if th_dark() != 0
    ret 0x8fb4ff
  end
  ret 0x3f6fd8
endfn
; words k right of x, ending at it
fn ey_right f:i64 x:i64 y:i64 k:i64 col:i64
  dk(f, x - dkw(f, k), y, k, col)
endfn
fn ey_icon t:i64 -> i64
  if t == 0
    ret 212
  end
  if t == 1
    ret 190
  end
  if t == 2
    ret 191
  end
  ret 189 + t
endfn
fn ey_bar
  W = gget(G_W)
  el_begin(0, 32)
  r = el_open(EK_ROW, 1)
  el_pad(r, 2, 2, 1)
  el_flag(r, EF_LOCK)
  all = 0
  for i 0 EY_TOOLS
    m = imax(lt_wide(F_SMALL, AT_LY_T0 + i) + 12, 58)
    all += m
    q1 = el_box(10 + i, 40, m, 56)
    el_flag(q1, EF_HIT)
  end
  q2 = el_box(40, 150, 300, 44)
  el(q2, EC_GROW, 1)
  d = lt_wide(F_BTN, AT_LT_B7) + 52
  q1 = el_box(41, 44, d, 44)
  el_flag(q1, EF_HIT)
  el_close()
  el_up_all()
  w = imin(W - 48, el_get(r, EC_LW))
  h = 72
  x = (W - w) / 2
  y = gget(G_H) - dock_full() - 12 - h
  ey_set(19, y)
  ey_set(20, h)
  lt_solve(LS_TOOL, x, y, w, h)
  desk_panel(x, y, w, h, 250)
  ux_hit(UX_BLOCK, x, y, w, h)
  ; words leave together, so that no tool looks poorer than its neighbour
  words = 1
  for i 0 EY_TOOLS
    if el_get(1 + i, EC_W) < lt_wide(F_SMALL, AT_LY_T0 + i) + 4
      words = 0
    end
  end
  for i 0 EY_TOOLS
    bx = el_get(1 + i, EC_X)
    bw = el_get(1 + i, EC_W)
    col = th_ink()
    on = 0
    if i == ey(0)
      if i >= 3
        if ey(15) == 0
          on = 1
        end
      end
    end
    if on != 0
      rrect(bx, y + 8, bw, 56, pk(12, th_acc(), 256))
      col = 0xffffff
    end
    if words != 0
      ic(ey_icon(i), bx + (bw - 20) / 2, y + 16, 20, col)
      dkc(F_SMALL, bx, bw, y + 39, AT_LY_T0 + i, col)
    else
      ic(ey_icon(i), bx + (bw - 22) / 2, y + 25, 22, col)
    end
    ux_hit(UX_EY + i, bx, y + 8, bw, 56)
    why = ey_why(i)
    if why != 0
      ux_off(bx, y + 8, bw, 56, 512 + why)
    end
    if (i - 2) * (i - 6) * (i - 11) == 0
      rrect(bx + bw + 1, y + 18, 1, 36, pk(0, th_line(), 256))
    end
  end
  ; the line
  sx = el_get(1 + EY_TOOLS, EC_X) + 6
  sw = el_get(1 + EY_TOOLS, EC_W) - 12
  f = ey(6)
  n = ey(5)
  b = static EYB
  q = slice b 0 n
  cur_area(sx, y + 14, sw, 44, CU_TEXT)
  edge = th_edge()
  if f != 0
    edge = ey_line()
  end
  rrect(sx, y + 14, sw, 44, pk(22, edge, 256))
  rrect(sx + 1 + f, y + 15 + f, sw - 2 - 2 * f, 42 - 2 * f, pk(21 - f, th_field(), 256))
  ic(214, sx + 14, y + 27, 18, pu_ink(PU_VIOLET))
  if n == 0
    k = AT_LY_HINT
    if ey_what() == EC_PART
      k = AT_LY_HINT1
    end
    if ey_scope() == 2
      k = AT_LY_HINT2
    end
    z = atext(k)
    a = static ATB
    zs = slice a 0 z
    dtf(F_SMALL, sx + 42, y + 27, zs, fit(sw - 56, th_muted()))
  end
  field_text(sx + 40, y + 18, sw - 56, q, f)
  ux_hit(UX_EY + EY_SAY, sx, y + 14, sw, 44)
  ; done
  dx = el_get(2 + EY_TOOLS, EC_X)
  dw = el_get(2 + EY_TOOLS, EC_W)
  rrect(dx, y + 14, dw, 44, pk(12, th_acc(), 256))
  if dw >= d - 8
    ic(213, dx + 14, y + 27, 18, 0xffffff)
    dk(F_BTN, dx + 38, y + 26, AT_LT_B7, 0xffffff)
  else
    ic(213, dx + (dw - 18) / 2, y + 27, 18, 0xffffff)
  end
  ux_hit(UX_EY + EY_DONE, dx, y + 14, dw, 44)
  ; its answer, for eight seconds
  k = ey(7)
  if k != 0
    if mo_clock() - ey(8) > 8000
      ey_set(7, 0)
    end
    tw = lt_wide(F_SMALL, k) + 32
    tx = clamp(sx, x, imax(x, x + w - tw))
    desk_panel(tx, y - 44, tw, 36, 250)
    ux_hit(UX_BLOCK, tx, y - 44, tw, 36)
    dk(F_SMALL, tx + 16, y - 35, k, th_ink())
  end
endfn

; ---------------------------------------------------------------- drawing: the card
; what group g says at its right: a string, or a number in hundredths << 20
fn ey_now g:i64 -> i64
  if g == EG_PLACE
    ret AT_LT_S0 + imin(ey_val(LP_PLACE), 1)
  end
  if g == EG_SEEN
    ret AT_LY_P0 + clamp(ey_val(LP_HIDE), 0, 2)
  end
  if g == EG_FILL
    v = ey_val(LP_FILL)
    if v == 0
      ret AT_LY_ASIS
    end
    for i 0 6
      if v == ey_col(i) + 1
        ret AT_LY_C0 + i
      end
    end
    ret AT_LY_C0 + 6
  end
  if g == EG_FORM
    ret AT_LY_F0 + ey_lit(g)
  end
  if g == EG_ROUND
    v = ey_val(LP_FORM)
    if v == 0
      v = 15
    end
    if v <= 1
      ret AT_LY_F0
    end
    if v < 15
      ret AT_LY_F0 + 1
    end
    ret AT_LY_F0 + 2
  end
  if g == EG_SIZE
    ret AT_LY_Z0 + ey_lit(g)
  end
  if g == EG_SHOW
    ret AT_LY_W0 + ey_lit(g)
  end
  if g == EG_CLEAR
    v = ey_val(LP_CLEAR)
    if v == 0
      ret AT_LY_ASIS
    end
    ret (v - 1) << 20 | 1 << 40
  end
  if g == EG_DEEP
    ret AT_LY_D0 + ey_lit(g)
  end
  if g == EG_TSIZE
    ret AT_LY_X0 + ey_lit(g)
  end
  ret 0 - 1
endfn
; which tile of group g is the one in use, or -1
fn ey_lit g:i64 -> i64
  if g == EG_PLACE
    ret imin(ey_val(LP_PLACE), 1)
  end
  if g == EG_SEEN
    ret clamp(ey_val(LP_HIDE), 0, 2)
  end
  if g == EG_FORM
    v = ey_val(LP_FORM)
    if v == 0
      if ey_what() == EC_BTNS
        ret 1
      end
      ret 2
    end
    if v > 60
      ret 3
    end
    if v <= 4
      ret 0
    end
    if v <= 11
      ret 1
    end
    ret 2
  end
  if g == EG_SIZE
    v = ey_val(LP_SIZE)
    if v == 0
      ret 1
    end
    ret v - 1
  end
  if g == EG_SHOW
    v = ey_val(LP_SHOW)
    if v == 0
      ret 2
    end
    ret v - 1
  end
  if g == EG_DEEP
    v = ey_val(LP_DEEP)
    if v == 0
      ret 1
    end
    ret v - 1
  end
  if g == EG_TSIZE
    ret imin(ss_get(S_BIGTEXT), 1)
  end
  ret 0 - 1
endfn
fn ey_tiles g:i64 -> i64
  if g == EG_FORM
    ret 4
  end
  if (g - EG_SEEN) * (g - EG_SIZE) * (g - EG_SHOW) * (g - EG_DEEP) == 0
    ret 3
  end
  ret 2
endfn
; the first word of its tiles
fn ey_word0 g:i64 -> i64
  if g == EG_PLACE
    ret AT_LT_S0
  end
  if g == EG_SEEN
    ret AT_LY_P0
  end
  if g == EG_FORM
    ret AT_LY_F0
  end
  if g == EG_SIZE
    ret AT_LY_Z0
  end
  if g == EG_SHOW
    ret AT_LY_W0
  end
  if g == EG_DEEP
    ret AT_LY_D0
  end
  if g == EG_TSIZE
    ret AT_LY_X0
  end
  ret AT_LY_O0 + (g - EG_ORDER) * 2
endfn
; what is drawn on tile i of group g, in the middle of cx and 24 high from y on
fn ey_pic g:i64 i:i64 cx:i64 y:i64 col:i64
  a = 0
  s = 20
  if g == EG_PLACE
    a = 203 + i
  end
  if g == EG_SEEN
    a = 205 + i
  end
  if g == EG_SIZE
    a = 193
    s = 14 + i * 4
  end
  if g == EG_TSIZE
    a = 199
    s = 18 + i * 4
  end
  if g == EG_SHOW
    a = 214
    if i == 1
      a = 199
    end
    if i == 2
      a = 210
    end
  end
  if g == EG_HIDE
    a = 195
    if i == 1
      a = 209
    end
  end
  if g == EG_ORDER
    a = 90
    if i == 1
      a = 190
    end
  end
  if g == EG_WIDE
    a = 193
    s = 14 + i * 8
  end
  if g == EG_ROOM
    a = 194
    s = 14 + i * 8
  end
  if a != 0
    ic(a, cx - s / 2, y + (24 - s) / 2, s, col)
    ret
  end
  ; a small box of that form, or with that shadow
  r = 1
  h = 20
  if g == EG_FORM
    r = 1 + i * 4
    if i == 3
      h = 14
      r = 7
    end
  end
  by = y + (24 - h) / 2
  if g == EG_DEEP
    r = 2
    if i == 1
      rrect(cx - 14, by + 3, 28, h, pk(4, 0x000000, 46))
    end
    if i == 2
      rrect(cx - 15, by + 5, 30, h, pk(5, 0x000000, 60))
      rrect(cx - 13, by + 4, 26, h, pk(4, 0x000000, 80))
    end
  end
  rrect(cx - 15, by, 30, h, pk(r, col, 256))
  rrect(cx - 13, by + 2, 26, h - 4, pk(imax(r - 2, 0), th_field(), 256))
endfn
fn ey_gicon g:i64 -> i64
  if g == EG_PLACE
    ret 201
  end
  if g == EG_SEEN
    ret 202
  end
  if g == EG_FILL
    ret 196
  end
  if g == EG_FORM
    ret 197
  end
  if g == EG_ROUND
    ret 197
  end
  if g == EG_SIZE
    ret 193
  end
  if g == EG_SHOW
    ret 199
  end
  if g == EG_CLEAR
    ret 198
  end
  if g == EG_DEEP
    ret 200
  end
  if g == EG_TSIZE
    ret 199
  end
  if g == EG_HIDE
    ret 195
  end
  ret 192 + g - EG_ORDER
endfn
; how high the body of group g is
fn ey_high g:i64 -> i64
  if g == EG_FILL
    ret 40 + ey(2) * 60
  end
  if (g - EG_ROUND) * (g - EG_CLEAR) == 0
    ret 24
  end
  ret 60
endfn
; a slider from x on, w wide, at v of 100, over a strip of colours when what is 1 (hue) or 2 (how light)
fn ey_strip x:i64 y:i64 w:i64 v:i64 what:i64
  for i 0 40
    c = 0
    if what == 1
      c = gn_fit(620, 150, i * 9)
    else
      c = gn_fit(160 + i * 20, 150, ey(3))
    end
    x0 = x + w * i / 40
    rrect(x0, y + 8, x + w * (i + 1) / 40 - x0, 8, pk(0, c, 256))
  end
  k = x + w * v / 100
  rrect(k - 10, y + 2, 20, 20, pk(10, th_ink(), 200))
  rrect(k - 8, y + 4, 16, 16, pk(8, 0xffffff, 256))
  rrect(k - 6, y + 6, 12, 12, pk(6, ey_mine(), 256))
  hit(UX_EY + EY_HUE + what - 1, x - 6, y - 4, w + 12, 32)
  ux_slider(UX_EY + EY_HUE + what - 1, x - 6, y - 4, w + 12, 32)
endfn
fn ey_body g:i64 x:i64 y:i64 w:i64
  if g == EG_FILL
    v = ey_val(LP_FILL)
    lit = 0 - 1
    if v != 0
      lit = 6
      for i 0 6
        if v == ey_col(i) + 1
          lit = i
        end
      end
    end
    for i 0 7
      cx = x + i * 48
      if i == lit
        rrect(cx - 4, y - 3, 44, 44, pk(22, ey_line(), 256))
        rrect(cx - 2, y - 1, 40, 40, pk(20, th_card(), 256))
      end
      if i < 6
        rrect(cx, y + 1, 36, 36, pk(18, th_outline(), 150))
        rrect(cx + 1, y + 2, 34, 34, pk(17, ey_col(i), 256))
        if i == lit
          ic(213, cx + 10, y + 11, 16, ink_on(ey_col(i)))
        end
      else
        rrect(cx, y + 1, 36, 36, pk(18, th_field(), 256))
        for j 0 10
          a = j * 36
          rrect(cx + 18 + 12 * gn_cos(a) / 4096 - 4, y + 19 + 12 * gn_sin(a) / 4096 - 4, 8, 8, pk(4, gn_fit(650, 150, a), 256))
        end
      end
      hit(UX_EY + EY_SW + i, cx - 2, y - 1, 40, 40)
    end
    if ey(2) != 0
      ey_strip(x, y + 48, w, ey(3) * 100 / 359, 1)
      ey_strip(x, y + 78, w, ey(4), 2)
    end
    ret
  end
  if g == EG_ROUND
    v = ey_val(LP_FORM)
    if v == 0
      v = 15
    end
    slider(UX_EY + EY_SL, x, y, w, imin(v - 1, 28) * 100 / 28)
    ret
  end
  if g == EG_CLEAR
    v = ey_val(LP_CLEAR)
    if v == 0
      v = 5
      if ey_what() == EC_BARS
        v = 32
      end
    end
    slider(UX_EY + EY_SL + 1, x, y, w, imin(v - 1, 60) * 100 / 60)
    ret
  end
  n = ey_tiles(g)
  lit = ey_lit(g)
  k = ey_word0(g)
  tw = (w - (n - 1) * 8) / n
  for i 0 n
    tx = x + i * (tw + 8)
    if i == lit
      rrect(tx, y, tw, 60, pk(12, ey_line(), 256))
      rrect(tx + 2, y + 2, tw - 4, 56, pk(10, th_field(), 256))
    else
      rrect(tx, y, tw, 60, pk(12, th_ink(), 18))
    end
    ey_pic(g, i, tx + tw / 2, y + 9, th_ink())
    dkc(F_SMALL, tx, tw, y + 36, k + i, th_ink())
    hit(UX_EY + EY_T + g * 4 + i, tx, y, tw, 60)
  end
endfn
; the words at the head of the card: the title, or an app's name | 1 << 32
fn ey_title -> i64
  k = ey_what()
  if k == EC_NONE
    ret AT_BW_ALL
  end
  if k == EC_BARS
    ret AT_LT_N0 + lte(2) - 1
  end
  if k == EC_WINS
    ret app_tk(lte(2)) | 1 << 32
  end
  if k == EC_MENUS
    ret AT_LY_MENU
  end
  if k == EC_BTNS
    ret AT_LY_BTN
  end
  ret AT_LY_PART
endfn
fn ey_about -> i64
  ret AT_LY_A0 + ey_what()
endfn
fn ey_face -> i64
  k = ey_what()
  if k == EC_BARS
    ret 211 - (lte(2) - 1) * 3
  end
  if (k - EC_WINS) * (k - EC_MENUS) == 0
    ret 209
  end
  if k == EC_BTNS
    ret 210
  end
  if k == EC_NONE
    ret 196
  end
  ret 192
endfn
; how well writing reads on what is chosen, times 10: measured where it is drawn when something shows through, else on its own colour
fn ey_reads -> i64
  k = ey_what()
  if ey_scope() == 2
    ret lk_contrast(th_ink(), th_card())
  end
  if k == EC_BARS
    ret ey_seen(lte(2) - 1)
  end
  v = ey_val(LP_FILL)
  if k == EC_BTNS
    if v == 0
      ret lk_contrast(th_ink(), th_field())
    end
    ret lk_contrast(ink_on(v - 1), v - 1)
  end
  ink = th_ink()
  on = ui_glass()
  if v != 0
    c = static STC
    o = sty_grow(v - 1, ss_get(S_DARK))
    ink = c.u64[o + 2]
    on = c.u64[o + 6]
  end
  ret lk_contrast(ink, on)
endfn
fn ey_seen b:i64 -> i64
  t = static EYW
  ret t.u64[b]
endfn
; bar p was drawn in tint, with writing in ink
fn ey_saw p:i64 tint:i64 ink:i64
  t = static EYW
  t.u64[p - PT_TOP] = lk_contrast(ink, tint)
endfn
fn ey_card
  if ey(15) != 0
    ey_set(13, 0)
    ret
  end
  W = gget(G_W)
  i = lt_row()
  if lte(1) != 0
    if i < 0
      ; the thing is not on the screen now: a menu that closed, a window that was put away
      if ey_what() != EC_BARS
        ey_set(13, 0)
        ret
      end
    end
  end
  m = ey_groups()
  w = imin(EY_W, W - 24)
  top = bar_foot() + 8
  low = ey(19) - 8
  k = ey_what()
  scopes = 1
  if (k - EC_NONE) * (k - EC_PART) == 0
    scopes = 0
  end
  foot = 1
  if k == EC_PART
    foot = 0
  end
  head = 72 + scopes * 50
  tall = head + foot * 60 + 6
  for g 0 EG_N
    if (m >> g) & 1 != 0
      tall += 26 + ey_high(g) + 14
    end
  end
  ; a low screen: only the group in use is open, the others are a line each
  only = 0 - 1
  if tall > low - top
    only = ey_group(ey(0))
    if (m >> only) & 1 == 0
      only = EG_FILL
    end
    tall = head + foot * 60 + 6
    for g 0 EG_N
      if (m >> g) & 1 != 0
        tall += 34
        if g == only
          tall += ey_high(g) + 6
        end
      end
    end
  end
  x = W - w - 24
  y = top
  if i >= 0
    el_anchor(ltr(i, 3) - 6, ltr(i, 4) - 6, ltr(i, 5) + 12, ltr(i, 6) + 12)
    el_bounds(12, top, W - 24, low - top)
    ; under the top bar at its end, where it covers the least; else beside the thing, its upper edge with the thing's
    along = 1
    if k == EC_BARS
      along = 2
    end
    el_float(w, tall, 2, ey(9), along)
    x = el_at(0)
    y = el_at(1)
    ey_set(9, el_at(4) + 1)
  end
  ey_set(11, x)
  ey_set(12, y)
  ey_set(13, w)
  ey_set(14, tall)
  desk_panel(x, y, w, tall, 252)
  ux_hit(UX_BLOCK, x, y, w, tall)
  ink = th_ink()
  mut = th_muted()
  rrect(x + 20, y + 16, 40, 40, pk(12, ink, 18))
  ic(ey_face(), x + 30, y + 26, 20, ink)
  t = ey_title()
  if t >> 32 != 0
    r = utx(F_BTN, F_BTN_ASC, x + 72, y + 17, t & 0xffffffff, ink)
  else
    dk(F_BTN, x + 72, y + 17, t, ink)
  end
  if k == EC_BTNS
    r = utx(F_SMALL, F_SMALL_ASC, x + 72, y + 38, app_tk(lte(1) - LS_BTN), mut)
  else
    dk(F_SMALL, x + 72, y + 38, ey_about(), mut)
  end
  ic(54, x + w - 42, y + 27, 18, ink)
  hit(UX_EY + EY_X, x + w - 51, y + 18, 36, 36)
  yy = y + 72
  if scopes != 0
    sw = (w - 40) / 3
    track(x + 20, yy, sw * 3, 36, 9)
    seg_pill(x + 20, yy, x + 20 + ey(1) * sw, sw)
    seg(UX_EY + EY_SC, x + 20, yy, sw, AT_BW_THIS << 1)
    seg(UX_EY + EY_SC + 1, x + 20 + sw, yy, sw, (AT_LY_K0 + k - 1) << 1)
    seg(UX_EY + EY_SC + 2, x + 20 + 2 * sw, yy, sw, AT_BW_ALL << 1)
    yy += 50
  end
  for g 0 EG_N
    if (m >> g) & 1 != 0
      c = ink
      if g == ey_group(ey(0))
        c = th_acc_text()
      end
      ic(ey_gicon(g), x + 20, yy + 1, 18, c)
      dk(F_BTN, x + 46, yy, AT_LY_G0 + g, c)
      v = ey_now(g)
      if v >= 1 << 40
        b = static EYL
        n = uw_utoa(b, 0, (v >> 20) & 0xff)
        b[n] = 37
        m2 = n + 1
        s = slice b 0 m2
        dsr(F_SMALL, x + w - 20, yy + 1, s, mut)
      else
        if v >= 0
          ey_right(F_SMALL, x + w - 20, yy + 1, v, mut)
        end
      end
      if only < 0
        ey_body(g, x + 20, yy + 26, w - 40)
        yy += 26 + ey_high(g) + 14
      else
        if g == only
          ey_body(g, x + 20, yy + 28, w - 40)
          yy += ey_high(g) + 6
        else
          hit(UX_EY + EY_T + 4 * EG_N + g, x + 12, yy - 6, w - 24, 32)
        end
        yy += 34
      end
    end
  end
  if foot != 0
    good = ey_reads()
    c = PU_GREEN
    if good < 45
      c = PU_AMBER
    end
    rrect(x + 20, yy, w - 40, 50, pk(12, pu_tint(c), 256))
    ic(202, x + 34, yy + 15, 20, pu_ink(c))
    b = static EYL
    n = uw_utoa(b, 0, good / 10)
    if good % 10 != 0
      b[n] = 46
      b[n + 1] = 48 + good % 10
      n += 2
    end
    s = slice b 0 n
    a = dk(F_SMALL, x + 66, yy + 7, AT_LY_READ, pu_ink(c))
    dt(F_SMALL, x + 66 + a, yy + 7, s, pu_ink(c))
    a += tbuf_w(F_SMALL, s)
    dk(F_SMALL, x + 66 + a, yy + 7, AT_LY_TO1, pu_ink(c))
    t = AT_LY_R0
    if ey_val(LP_CLEAR) != 0
      t = AT_LY_R1
    end
    dk(F_SMALL, x + 66, yy + 26, t, pu_ink(c))
  end
endfn
; a line round what is chosen, with a handle at each corner and side, and its name
fn ey_ring
  i = lt_row()
  if i < 0
    ret
  end
  x = ltr(i, 3) - 4
  y = ltr(i, 4) - 4
  w = ltr(i, 5) + 8
  h = ltr(i, 6) + 8
  if w <= 8
    ret
  end
  line = ey_line()
  lt_frame(x, y, w, h, 2 << 40 | pk(0, line, 256))
  k = ey_what()
  if k != EC_PART
    for j 0 9
      if j != 4
        hx = x + (j % 3) * (w - 2) / 2 + 1
        hy = y + (j / 3) * (h - 2) / 2 + 1
        rrect(hx - 5, hy - 5, 10, 10, pk(5, line, 256))
        rrect(hx - 3, hy - 3, 6, 6, pk(3, 0xffffff, 256))
      end
    end
  else
    rrect(x + w - 6, y + h / 2 - 10, 10, 20, pk(5, line, 256))
    rrect(x + w - 3, y + h / 2 - 7, 4, 14, pk(2, 0xffffff, 256))
  end
  ; the name over it, or under it where there is no room
  t = ey_title()
  tw = 0
  if t >> 32 != 0
    tw = utw(F_SMALL, t & 0xffffffff) + 20
  else
    tw = lt_wide(F_SMALL, t) + 20
  end
  ty = y - 32
  if ty < 2
    ty = y + h + 8
  end
  if k == EC_BARS
    if lte(2) == 2
      ; the tools stand right over the dock
      x += w + 8
      ty = y + 4
    end
  end
  tx = clamp(x, 4, gget(G_W) - tw - 4)
  rrect(tx, ty, tw, 26, pk(8, line, 256))
  c = ink_on(line)
  if t >> 32 != 0
    r = utx(F_SMALL, F_SMALL_ASC, tx + 10, ty + 4, t & 0xffffffff, c)
  else
    dk(F_SMALL, tx + 10, ty + 4, t, c)
  end
endfn
fn ey_draw
  if lt_on() == 0
    ey_set(13, 0)
    ey_set(20, 0)
    ret
  end
  if gget(G_START) != 0
    ret
  end
  ; what is held finds its place also while the hand rests
  if lte(4) != 0
    used = lt_move(gget(G_MX), gget(G_MY))
  end
  was = cw()
  cw_set(0)
  if lte(1) != 0
    ey_ring()
  end
  ey_bar()
  if lte(4) * lte(11) == 0
    ey_card()
  end
  cw_set(was)
endfn
