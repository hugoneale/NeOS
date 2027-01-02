; shell/tabs.p (compact P-Type): the tabs of a window, one system for every app that has them (docs/TABS.md).
; The row of tabs stands in the title bar and belongs to the desktop, not to the app: which tabs there are, their order, groups and
; pins, dragging, tearing off into a window, joining another window, the keys. So they behave the same everywhere, and a program that
; hangs still has tabs that move. What is IN a tab belongs to its app, which knows it by a number from 0 to 31, its slot. The
; desktop tells the app what is wanted (ts_send; apps/tabs.p is the app's end):
;   1 show slot      2 close slot (transfer t keeps it for Ctrl+Shift+T)      3 a new tab in slot
;   4 pack slot into transfer t and let go of it      5 take transfer t into slot      6 pack slot into transfer t and keep it
;   (7 and 8 are the two buttons of the Terminal, 9 puts a tab beside another: apps/termwin.p)
;   10 as 6, but to be read after a restart too: files by their paths, nothing secret (shell/session.p). 2 packs the same way
; and the app answers with ts_say (name, picture, unsaved, loading), ts_on, ts_new, ts_gone, ts_room, ts_give, ts_given, ts_take, ts_took.
; A tab that goes to another window goes as bytes only its own app can read. The desktop stores and forwards them and hands them to
; a window of the same app, never to another.
const TSN 32
const TSG_N 8
const TSG_E 9
; per window 32 words
static TSW 4096
const TW_ON 0       ; 1: this window has tabs
const TW_CNT 1
const TW_ACT 2      ; the slot that is shown
const TW_FRZ 3      ; after a close with the mouse the others keep their width until the pointer leaves the row (1/256 px; 0: no)
const TW_HOT 4      ; what is under the pointer (ts_at), 0 nothing
const TW_WID 5      ; the width of one tab as laid out last, 1/256 px
const TW_ANCH 6     ; where a selection with Shift begins: a slot
const TW_WAIT 7     ; how many tabs are on their way here
const TW_END 8      ; 1: every tab has left; the window goes when the last of them is packed
const TW_PLUS 9     ; the button for a new tab: where it is, where it is going
const TW_PLUST 10
const TW_LAID 11    ; when it was laid out last
const TW_PRIV 12    ; 1: the tab in front is a private one
const TW_PAPER 18   ; the ground the app wants behind its page (ts_paper), 0 the glass of every window
; per window 32 tabs of 32 words
static TST 131072
const TT_USED 0
const TT_FLAG 1
const TT_GRP 2      ; 1 to 8, 0 none
const TT_SEL 3      ; bit 0: selected with others; bit 1: in the hand
const TT_X 4        ; where it is drawn, from the window's left edge, and how wide, 1/256 px
const TT_W 5
const TT_ICON 6     ; picture | purpose << 16
const TT_NLEN 7
const TT_NAME 8     ; 64 bytes
const TT_SLEN 16
const TT_SUB 17     ; 96 bytes: the path or the address, for the card
const TT_TX 29      ; where it is going
const TT_TW 30
const TT_FROM 31    ; while it is only shown here: the window << 8 | slot it is still in, | 65536
const TF_PIN 1
const TF_DIRTY 2
const TF_LOAD 4
const TF_PRIV 8
const TF_SND 16
const TF_DONE 32     ; what was asked for in it has ended well while another tab was in front, or with an error
const TF_BAD 64
; the order of the row: 32 slots per window
static TSO 4096
; per window 8 groups of 16 words: 0 used, 1 colour, 2 folded, 3 bytes of the name, 4 to 7 the name, 8 x, 9 w, 10 11 where they are going, 12 its picture (tg_pic), 0 none
static TSG 16384
; what the pointer holds
static TSD 512
const TD_K 0        ; 0 nothing, 1 a button, 2 a tab was pressed, 3 a group's name was pressed, 4 tabs move along the row, 5 a window of tabs
const TD_W 1        ; the window
const TD_HIT 2      ; what was pressed (ts_at)
const TD_GX 3       ; how far into the dragged tabs the pointer holds them
const TD_X 4        ; the pointer
const TD_ORG 5      ; the window they came from, 0 when the whole window was taken
const TD_PLC 6      ; and their place in it
const TD_TGT 7      ; the window they are shown in now, not yet let go
const TD_BW 8       ; their width together, px
const TD_RECV 9     ; 1 while a window opens that is to receive tabs
const TD_CARD 10    ; the card under a tab: window << 12 | slot + 1, 0 none; since when the pointer rests; where it is drawn
const TD_CSINCE 11
const TD_CX 12
const TD_CSEEN 13
const TD_BGRP 14    ; the group whose box is open: window << 8 | group; 15: 1 while its name has the keys
const TD_BKEY 15
const TD_SPR 16     ; files are carried over a tab: which (as TD_CARD), since when
const TD_SPRT 17
const TD_MODE 18    ; how the source window stood, for Escape
; the source's order and groups as they were when the drag began
static TSB 1024
; tabs on their way: 40 of 8 words: 0 state (0 free, 1 asked for, 2 its bytes are here, 3 the taker was told), 1 to window, 2 to slot, 3 from
; window, 4 where in TXB, 5 bytes, 6 what becomes of it (TXK_), 7 the slot it leaves + 1
static TSX 2560
const TX_N 40
const TXB_MAX 4194304
static TXB 4194304
static TXU 8
static TXW 320       ; since when each has been on its way
; the tabs closed last: 32 of 56 words: 0 app + 1 (0 free), 1 the piece with what was in it + 1 (shell/session.p), 2 when (sev 0), 3 what was
; closed in one go has the same number, 4 its place in the row, 8.. the record as in TST, 40.. its group as in TSG
const TC_N 32
const TC_W 56
static TSC 14336
const TC_MAX 960000   ; the largest tab that is kept after it closed
; tx 6: what becomes of it, 0 it goes to another window
const TXK_CLOSE 1     ; it is kept for Ctrl+Shift+T; above bit 8 the number of what was closed in one go
const TXK_KEEP 2      ; it is kept in case the window or the machine goes (shell/session.p)

const TS_TOP 7       ; from the window's top to a tab's
const TS_LEFT 10      ; before the first tab when none of the window's buttons stands there
const TS_MAXW 232
const TS_PINW 42
const TS_LIST 36     ; the arrow before them: every tab in a list

fn tw w:i64 k:i64 -> i64
  t = static TSW
  ret t.u64[w * 32 + k]
endfn
fn tw_set w:i64 k:i64 v:i64
  t = static TSW
  t.u64[w * 32 + k] = v
endfn
fn tt w:i64 s:i64 k:i64 -> i64
  t = static TST
  ret t.u64[(w * TSN + s) * 32 + k]
endfn
fn tt_set w:i64 s:i64 k:i64 v:i64
  t = static TST
  t.u64[(w * TSN + s) * 32 + k] = v
endfn
; the slot at place p of the row
fn to w:i64 p:i64 -> i64
  t = static TSO
  ret t.u64[w * TSN + p]
endfn
fn to_set w:i64 p:i64 s:i64
  t = static TSO
  t.u64[w * TSN + p] = s
endfn
fn tgr w:i64 g:i64 k:i64 -> i64
  t = static TSG
  ret t.u64[(w * TSG_N + g - 1) * 16 + k]
endfn
fn tg_set w:i64 g:i64 k:i64 v:i64
  t = static TSG
  t.u64[(w * TSG_N + g - 1) * 16 + k] = v
endfn
fn td k:i64 -> i64
  t = static TSD
  ret t.u64[k]
endfn
fn td_set k:i64 v:i64
  t = static TSD
  t.u64[k] = v
endfn
fn txf t:i64 k:i64 -> i64
  b = static TSX
  ret b.u64[t * 8 + k]
endfn
fn tx_set t:i64 k:i64 v:i64
  b = static TSX
  b.u64[t * 8 + k] = v
endfn

; the apps whose windows have tabs
fn ts_app a:i64 -> i64
  if a == A_EDIT
    ret 1
  end
  if a == A_FILES
    ret 1
  end
  if a == A_SET
    ret 1
  end
  if a == A_BROWSER
    ret 1
  end
  if a == A_TERM
    ret 1
  end
  ret 0
endfn
; the app of window w says what its page lies on: 0 the glass of every window, else 1 << 56 | how solid, 0 to 255, << 24 | colour
fn ts_paper w:i64 v:i64
  if ts_has(w) == 0
    ret
  end
  if v != 0
    v = 1 << 56 | (v & 0xffffffff)
  end
  tw_set(w, TW_PAPER, v)
endfn
; the colour of the tab in front, and its ink
fn ts_ground w:i64 -> i64
  v = tw(w, TW_PAPER)
  if v != 0
    ret v & 0xffffff
  end
  ret tc_card()
endfn
fn ts_ink w:i64 -> i64
  v = tw(w, TW_PAPER)
  if v == 0
    ret th_ink()
  end
  if (v >> 16 & 255) * 77 + (v >> 8 & 255) * 150 + (v & 255) * 29 < 32768
    ret 0xf6f2f0
  end
  ret 0x2a1216
endfn
; the buttons an app has of its own before the window's (the Terminal: two side by side, and its styles): how much room they take
fn ts_own w:i64 -> i64
  if wget(w, W_APP) == A_TERM
    ret 68
  end
  ret 0
endfn
fn ts_has w:i64 -> i64
  if w <= 0
    ret 0
  end
  if w >= WMAXW
    ret 0
  end
  if wget(w, W_USED) == 0
    ret 0
  end
  ret tw(w, TW_ON)
endfn

; the place of slot s in the row of w, or -1
fn ts_place w:i64 s:i64 -> i64
  n = tw(w, TW_CNT)
  for p 0 n
    if to(w, p) == s
      ret p
    end
  end
  ret 0 - 1
endfn
fn ts_free w:i64 -> i64
  for s 0 TSN
    if tt(w, s, TT_USED) == 0
      ret s
    end
  end
  ret 0 - 1
endfn

; ---------------------------------------------------------------- the app's end
fn ts_send w:i64 op:i64 s:i64 t:i64
  ; a tab that sleeps (shell/session.p) is given to its app before anything is done with what is in it
  if (0x254 >> op) & 1 != 0
    if sel(w, s, 3) != 0
      ok = se_wake(w, s)
    end
  end
  if ua_get(w, UA_ST) != US_NONE
    ua_event(w, 14, op, s, t)
    ret
  end
  apps_tab(w, op, s, t)
endfn

; a tab is opened in slot s at place p, with the app's name until it says its own
fn ts_put w:i64 s:i64 p:i64
  for k 0 32
    tt_set(w, s, k, 0)
  end
  a = wget(w, W_APP)
  se_slot(w, s)
  tt_set(w, s, TT_USED, 1)
  tt_set(w, s, TT_ICON, app_glyph(a) | app_purpose(a) << 16)
  n = tw(w, TW_CNT)
  p = clamp(p, 0, n)
  i = n
  while i > p
    to_set(w, i, to(w, i - 1))
    i -= 1
  end
  to_set(w, p, s)
  tw_set(w, TW_CNT, n + 1)
endfn
; and leaves the row
fn ts_drop w:i64 s:i64
  p = ts_place(w, s)
  if p < 0
    ret
  end
  n = tw(w, TW_CNT) - 1
  for i p n
    to_set(w, i, to(w, i + 1))
  end
  tw_set(w, TW_CNT, n)
  tt_set(w, s, TT_USED, 0)
  se_slot(w, s)
endfn

; a window opened for app a (apps_open, before the app's own init)
fn ts_open w:i64 a:i64
  for k 0 32
    tw_set(w, k, 0)
  end
  for s 0 TSN
    tt_set(w, s, TT_USED, 0)
  end
  for g 1 TSG_E
    tg_set(w, g, 0, 0)
  end
  if ts_app(a) == 0
    ret
  end
  tw_set(w, TW_ON, 1)
  tw_set(w, TW_VERT, vt_last(a))
  if td(TD_RECV) == 0
    ts_put(w, 0, 0)
    ; it is there at once: only a tab that joins others grows
    tw_set(w, TW_LAID, 0)
  end
endfn
; a window is closing: what was on its way from it will not come, what was on its way to it is not wanted
fn ts_closed w:i64
  if tw(w, TW_ON) == 0
    ret
  end
  tw_set(w, TW_ON, 0)
  tw_set(w, TW_CNT, 0)
  for t 0 TX_N
    st = txf(t, 0)
    if st != 0
      if txf(t, 1) == w
        if txf(t, 6) == 0
          tx_free(t)
          st = 0
        end
      end
    end
    if st == 1
      if txf(t, 3) == w
        tx_done(t, 0)
      end
    end
  end
  if td(TD_BGRP) >> 8 == w
    if td(TD_BGRP) != 0
      ts_bclose()
    end
  end
  if td(TD_CARD) >> 12 == w
    td_set(TD_CARD, 0)
  end
  if td(TD_K) != 0
    if td(TD_W) == w
      td_set(TD_K, 0)
    end
  end
endfn

fn ts_go w:i64 s:i64
  if tt(w, s, TT_USED) == 0
    ret
  end
  ; the tabs of a folded group unfold when one of them is to be seen
  g = tt(w, s, TT_GRP)
  if g != 0
    tg_set(w, g, 2, 0)
  end
  if tw(w, TW_ACT) == s
    ret
  end
  tw_set(w, TW_ACT, s)
  if tt(w, s, TT_FROM) == 0
    if sel(w, s, 3) != 0
      ok = se_wake(w, s)
    else
      ts_send(w, 1, s, 0)
    end
  end
endfn
; a new tab at place p, in group g
fn ts_add w:i64 p:i64 g:i64 -> i64
  s = ts_free(w)
  if s < 0
    ret 0 - 1
  end
  ts_put(w, s, p)
  tt_set(w, s, TT_GRP, g)
  tw_set(w, TW_ACT, s)
  tw_set(w, TW_FRZ, 0)
  ts_unsel(w)
  ts_send(w, 3, s, 0)
  ret s
endfn
fn ts_unsel w:i64
  for s 0 TSN
    tt_set(w, s, TT_SEL, 0)
  end
endfn
; how many are selected
fn ts_sels w:i64 -> i64
  n = tw(w, TW_CNT)
  r = 0
  for p 0 n
    r += tt(w, to(w, p), TT_SEL) & 1
  end
  ret r
endfn

fn ts_close w:i64 s:i64
  if tt(w, s, TT_USED) == 0
    ret
  end
  if tw(w, TW_CNT) <= 1
    wm_close(w)
    ret
  end
  ; what is closed in one go (ts_closes) comes back in one go
  if sev(2) == 0
    sev_set(11, sev(11) + 1)
  end
  if sel(w, s, 3) != 0
    if tt(w, s, TT_FLAG) & TF_DIRTY == 0
      ; its app has never seen it
      tc_add(w, s, sel(w, s, 0), sev(11))
      ts_gone(w, s)
      ret
    end
  end
  t = tx_new(w, 0, 0)
  if t >= 0
    tx_set(t, 6, TXK_CLOSE | sev(11) << 8)
    tx_set(t, 7, s + 1)
    ts_send(w, 2, s, t)
  else
    ts_send(w, 2, s, 0 - 1)
  end
endfn

; ---------------------------------------------------------------- bytes on their way
fn tx_new src:i64 dst:i64 slot:i64 -> i64
  for t 0 TX_N
    if txf(t, 0) == 0
      tx_set(t, 0, 1)
      tx_set(t, 1, dst)
      tx_set(t, 2, slot)
      tx_set(t, 3, src)
      tx_set(t, 4, 0)
      tx_set(t, 5, 0)
      tx_set(t, 6, 0)
      tx_set(t, 7, 0)
      if dst != 0
        tw_set(dst, TW_WAIT, tw(dst, TW_WAIT) + 1)
      end
      c = static TXW
      c.u64[t] = mo_real()
      ret t
    end
  end
  ret 0 - 1
endfn
fn tx_free t:i64
  d = txf(t, 1)
  if d != 0
    tw_set(d, TW_WAIT, imax(tw(d, TW_WAIT) - 1, 0))
  end
  tx_set(t, 0, 0)
  ; the room is given back when nothing is on its way any more
  u = static TXU
  for i 0 TX_N
    if txf(i, 0) != 0
      ret
    end
  end
  u.u64[0] = 0
endfn
; n bytes of transfer t have come (0: none, the tab starts afresh there)
fn tx_done t:i64 n:i64
  src = txf(t, 3)
  if n < 0
    ts_back(t)
    ret
  end
  tx_set(t, 5, n)
  if txf(t, 6) != 0
    if txf(t, 6) == TXK_KEEP
      se_kept(t, n)
    else
      ts_keep(t, n)
    end
    tx_free(t)
  else
    tx_set(t, 0, 3)
    d = txf(t, 1)
    s = txf(t, 2)
    ; shown first, while the window still holds the picture that came with the tab (ts_waits), so that the one before is not seen again
    if tw(d, TW_ACT) == s
      ts_send(d, 1, s, 0)
    end
    ts_send(d, 5, s, t)
  end
  ; an emptied window goes with its last tab
  if tw(src, TW_END) != 0
    for i 0 TX_N
      if txf(i, 0) == 1
        if txf(i, 3) == src
          ret
        end
      end
    end
    tw_set(src, TW_END, 0)
    ts_shut(src)
  end
endfn
; the window it was in could not hand it over, or did not answer: the tab goes back there, with all that is in it
fn ts_back t:i64
  if txf(t, 6) == TXK_KEEP
    ; there was no room: again in a while
    se_mark(txf(t, 3), txf(t, 7) - 1)
    tx_free(t)
    ret
  end
  src = txf(t, 3)
  o = txf(t, 7) - 1
  d = txf(t, 1)
  s = txf(t, 2)
  ok = 0
  if o >= 0
    if ts_has(src) != 0
      if tt(src, o, TT_USED) == 0
        if d != 0
          ok = 1
        end
      end
    end
  end
  if ok == 0
    tx_done(t, 0)
    ret
  end
  tx_free(t)
  ts_put(src, o, tw(src, TW_CNT))
  r = static TST
  for k 0 32
    r.u64[(src * TSN + o) * 32 + k] = r.u64[(d * TSN + s) * 32 + k]
  end
  tt_set(src, o, TT_GRP, 0)
  tt_set(src, o, TT_SEL, 0)
  if tw(src, TW_END) != 0
    tw_set(src, TW_END, 0)
    wset(src, W_MIN, 0)
    tw_set(src, TW_ACT, 0 - 1)
    ts_go(src, o)
  end
  ts_gone(d, s)
endfn
; close window w, which has nothing in it any more: nothing is asked
fn ts_shut w:i64
  if wget(w, W_USED) == 0
    ret
  end
  ua_set(w, UA_DIRTY, 0)
  wm_close(w)
endfn
; is transfer t one that window w may write to (st 1) or read from (st 3)
fn tx_ok w:i64 t:i64 st:i64 -> i64
  if t < 0
    ret 0
  end
  if t >= TX_N
    ret 0
  end
  if txf(t, 0) != st
    ret 0
  end
  if st == 1
    if txf(t, 3) == w
      ret 1
    end
    ret 0
  end
  if txf(t, 1) == w
    ret 1
  end
  ret 0
endfn

; what an app calls. w is its window (for a program the desktop fills that in)
; is there room for n bytes in transfer t? Asked once, before the first of them
fn ts_room w:i64 t:i64 n:i64 -> i64
  if tx_ok(w, t, 1) == 0
    ret 0
  end
  if n < 0
    ret 0
  end
  if txf(t, 6) != 0
    if n > TC_MAX
      ret 0
    end
  end
  u = static TXU
  if n > TXB_MAX - u.u64[0]
    ret 0
  end
  tx_set(t, 4, u.u64[0])
  tx_set(t, 5, n)
  u.u64[0] = u.u64[0] + n
  ret 1
endfn
fn ts_give w:i64 t:i64 off:i64 s:buf -> i64
  if tx_ok(w, t, 1) == 0
    ret 0
  end
  n = len(s)
  if off < 0
    ret 0
  end
  if off > txf(t, 5)
    ret 0
  end
  if n > txf(t, 5) - off
    ret 0
  end
  b = static TXB
  o = txf(t, 4) + off
  for i 0 n
    b[o + i] = s[i]
  end
  ret 1
endfn
fn ts_given w:i64 t:i64 n:i64
  if tx_ok(w, t, 1) == 0
    ret
  end
  tx_done(t, clamp(n, 0 - 1, txf(t, 5)))
endfn
fn ts_size w:i64 t:i64 -> i64
  if tx_ok(w, t, 3) == 0
    ret 0
  end
  ret txf(t, 5)
endfn
fn ts_take w:i64 t:i64 off:i64 o:buf -> i64
  if tx_ok(w, t, 3) == 0
    ret 0
  end
  if off < 0
    ret 0
  end
  n = txf(t, 5) - off
  if n <= 0
    ret 0
  end
  n = imin(n, len(o))
  b = static TXB
  a = txf(t, 4) + off
  for i 0 n
    o[i] = b[a + i]
  end
  ret n
endfn
fn ts_took w:i64 t:i64
  if tx_ok(w, t, 3) == 0
    ret
  end
  tx_free(t)
endfn
; the name of the tab in slot s, then a 0 and its path or address; meta: flags | picture << 8 | purpose << 24
fn ts_say w:i64 s:i64 meta:i64 str:buf
  if ts_has(w) == 0
    ret
  end
  if s < 0
    ret
  end
  if s >= TSN
    ret
  end
  if tt(w, s, TT_USED) == 0
    ret
  end
  ; it shows something else for a moment: what belongs in it is still on its way
  if ts_coming(w, s) >= 0
    ret
  end
  tt_set(w, s, TT_FLAG, (tt(w, s, TT_FLAG) & TF_PIN) | (meta & (TF_DIRTY | TF_LOAD | TF_PRIV | TF_SND | TF_DONE | TF_BAD)))
  g = (meta >> 8) & 0xffff
  if g != 0
    tt_set(w, s, TT_ICON, g | ((meta >> 24) & 7) << 16 | (tt(w, s, TT_ICON) >> 32) << 32)
  end
  t = static TST
  n = len(str)
  k = 0
  while k < n
    if str[k] == 0
      break
    end
    k += 1
  end
  m = imin(k, 64)
  at = ((w * TSN + s) * 32 + TT_NAME) * 8
  for i 0 m
    t[at + i] = ts_ch(str[i])
  end
  tt_set(w, s, TT_NLEN, m)
  m = clamp(n - k - 1, 0, 96)
  at = ((w * TSN + s) * 32 + TT_SUB) * 8
  for i 0 m
    t[at + i] = ts_ch(str[k + 1 + i])
  end
  tt_set(w, s, TT_SLEN, m)
  ; it shows something else now: that is kept soon (shell/session.p)
  se_mark(w, s)
  if (meta & TF_PRIV) != 0
    sel_set(w, s, 0, 0)
  end
endfn
; a name is one line
fn ts_ch c:i64 -> i64
  if c < 32
    ret 32
  end
  ret c
endfn
; the app shows slot s by itself (it has a question to ask about it)
fn ts_on w:i64 s:i64
  if s < 0
    ret
  end
  if s >= TSN
    ret
  end
  if tt(w, s, TT_USED) != 0
    tw_set(w, TW_ACT, s)
  end
endfn
; the app opens a tab by itself, beside the one that is shown: its slot, or -1
fn ts_new w:i64 -> i64
  if ts_has(w) == 0
    ret 0 - 1
  end
  s = ts_free(w)
  if s < 0
    ret s
  end
  a = tw(w, TW_ACT)
  p = ts_place(w, a) + 1
  pn = ts_pins(w)
  ts_put(w, s, imax(p, pn))
  if p > pn
    tt_set(w, s, TT_GRP, tt(w, a, TT_GRP))
  end
  tw_set(w, TW_ACT, s)
  ret s
endfn
; slot s is closed: the one that was behind it comes forward, the next to the right or else to the left
fn ts_gone w:i64 s:i64
  if ts_has(w) == 0
    ret
  end
  if s < 0
    ret
  end
  if s >= TSN
    ret
  end
  p = ts_place(w, s)
  if p < 0
    ret
  end
  ts_drop(w, s)
  ts_tidy(w)
  n = tw(w, TW_CNT)
  if n == 0
    ts_shut(w)
    ret
  end
  if tw(w, TW_ACT) == s
    q = ts_near(w, p)
    tw_set(w, TW_ACT, 0 - 1)
    ts_go(w, to(w, q))
  end
endfn
; the place to show when the tab at p has gone; one in a folded group only when there is no other
fn ts_near w:i64 p:i64 -> i64
  n = tw(w, TW_CNT)
  for q p n
    if ts_folded(w, to(w, q)) == 0
      ret q
    end
  end
  q = imin(p, n) - 1
  while q >= 0
    if ts_folded(w, to(w, q)) == 0
      ret q
    end
    q -= 1
  end
  ret imin(p, n - 1)
endfn
fn ts_folded w:i64 s:i64 -> i64
  g = tt(w, s, TT_GRP)
  if g == 0
    ret 0
  end
  ret tgr(w, g, 2)
endfn

; ---------------------------------------------------------------- closed tabs, for Ctrl+Shift+T
; the tab in slot s of w is closing and piece k (+ 1; shell/session.p) has what was in it. batch: what was closed in one go has one number
fn tc_add w:i64 s:i64 k:i64 batch:i64
  c = static TSC
  best = 0
  bt = 1 << 60
  for i 0 TC_N
    q = c.u64[i * TC_W + 2]
    if c.u64[i * TC_W] == 0
      q = 0 - 1
    end
    if q < bt
      bt = q
      best = i
    end
  end
  o = best * TC_W
  sev_set(0, sev(0) + 1)
  c.u64[o] = wget(w, W_APP) + 1
  c.u64[o + 1] = k
  c.u64[o + 2] = sev(0)
  c.u64[o + 3] = batch
  c.u64[o + 4] = imax(ts_place(w, s), 0)
  r = static TST
  a = (w * TSN + s) * 32
  for i 0 32
    c.u64[o + 8 + i] = r.u64[a + i]
  end
  c.u64[o + 8 + TT_SEL] = 0
  g = static TSG
  q = tt(w, s, TT_GRP)
  for i 0 16
    c.u64[o + 40 + i] = 0
    if q != 0
      c.u64[o + 40 + i] = g.u64[(w * TSG_N + q - 1) * 16 + i]
    end
  end
  sev_set(4, 1)
endfn
; transfer t holds what was in a tab that is closing (tx 7: its slot + 1): kept with its name
fn ts_keep t:i64 n:i64
  w = txf(t, 3)
  s = tw(w, TW_ACT)
  if txf(t, 7) != 0
    s = txf(t, 7) - 1
  end
  if n == 0
    ret
  end
  k = se_store(t, n, 0)
  if k != 0
    tc_add(w, s, k, txf(t, 6) >> 8)
  end
endfn
; the tab of this app that was closed last: its place, 1000 and the record of a window (shell/session.p) when that closed later, or -1
fn ts_last a:i64 -> i64
  c = static TSC
  r = 0 - 1
  t = 0
  for i 0 TC_N
    if c.u64[i * TC_W] == a + 1
      if c.u64[i * TC_W + 2] > t
        t = c.u64[i * TC_W + 2]
        r = i
      end
    end
  end
  q = se_closed(a)
  if q >= 0
    if ser(q, 11) > t
      ret 1000 + q
    end
  end
  ret r
endfn
; the group of closed tab i in window w: the one it was in when it is still there, else the same one anew; 0 none
fn tc_group w:i64 i:i64 -> i64
  c = static TSC
  g = static TSG
  o = i * TC_W + 40
  if c.u64[o] == 0
    ret 0
  end
  free = 0
  for h 1 TSG_E
    b = (w * TSG_N + h - 1) * 16
    if g.u64[b] == 0
      if free == 0
        free = h
      end
    else
      same = 1
      for k 3 8
        if g.u64[b + k] != c.u64[o + k]
          same = 0
        end
      end
      if g.u64[b + 1] != c.u64[o + 1]
        same = 0
      end
      if same != 0
        ret h
      end
    end
  end
  if free != 0
    for k 0 16
      g.u64[(w * TSG_N + free - 1) * 16 + k] = c.u64[o + k]
    end
    tg_set(w, free, 2, 0)
  end
  ret free
endfn
; what was closed last comes back where it was: one tab, all that were closed in one go, or the window
fn ts_reopen w:i64
  i = ts_last(wget(w, W_APP))
  if i < 0
    ret
  end
  if i >= 1000
    se_reopen(i - 1000)
    ret
  end
  c = static TSC
  r = static TST
  a = c.u64[i * TC_W]
  batch = c.u64[i * TC_W + 3]
  front = 0 - 1
  loop
    ; from left to right, so that each finds its place again
    i = 0 - 1
    at = 1 << 60
    for k 0 TC_N
      if c.u64[k * TC_W] == a
        if c.u64[k * TC_W + 3] == batch
          if c.u64[k * TC_W + 4] < at
            at = c.u64[k * TC_W + 4]
            i = k
          end
        end
      end
    end
    if i < 0
      break
    end
    s = ts_free(w)
    if s < 0
      break
    end
    g = tc_group(w, i)
    o = i * TC_W
    pin = c.u64[o + 8 + TT_FLAG] & TF_PIN
    n = ts_pins(w)
    if pin != 0
      at = imin(at, n)
    else
      at = imax(at, n)
    end
    ts_put(w, s, at)
    b = (w * TSN + s) * 32
    for k TT_ICON TT_TX
      r.u64[b + k] = c.u64[o + 8 + k]
    end
    tt_set(w, s, TT_FLAG, pin | (c.u64[o + 8 + TT_FLAG] & TF_DIRTY))
    tt_set(w, s, TT_GRP, g)
    sel_set(w, s, 0, c.u64[o + 1])
    sel_set(w, s, 3, 1)
    c.u64[o] = 0
    front = s
  end
  if front < 0
    ret
  end
  ts_tidy(w)
  sev_set(4, 1)
  tw_set(w, TW_FRZ, 0)
  ts_go(w, front)
endfn
; ---------------------------------------------------------------- order, pins and groups
fn ts_pins w:i64 -> i64
  n = tw(w, TW_CNT)
  r = 0
  for p 0 n
    r += tt(w, to(w, p), TT_FLAG) & TF_PIN
  end
  ret r
endfn
; how many tabs group g has
fn ts_gcount w:i64 g:i64 -> i64
  n = tw(w, TW_CNT)
  r = 0
  for p 0 n
    if tt(w, to(w, p), TT_GRP) == g
      r += 1
    end
  end
  ret r
endfn
; the first place of group g, or -1
fn ts_gfirst w:i64 g:i64 -> i64
  n = tw(w, TW_CNT)
  for p 0 n
    if tt(w, to(w, p), TT_GRP) == g
      ret p
    end
  end
  ret 0 - 1
endfn
; groups without tabs are gone
fn ts_tidy w:i64
  for g 1 TSG_E
    if tgr(w, g, 0) != 0
      if ts_gcount(w, g) == 0
        tg_set(w, g, 0, 0)
        if td(TD_BGRP) == w << 8 | g
          ts_bclose()
        end
      end
    end
  end
endfn
; the marked tabs, in their order, go together before the k-th of the others
static TSL 256
fn ts_block w:i64 k:i64
  l = static TSL
  n = tw(w, TW_CNT)
  for p 0 n
    l.u64[p] = to(w, p)
  end
  q = 0
  c = 0
  m = n + 1
  for p 0 m
    end_ = 0
    if p == n
      end_ = 1
    end
    if c == k
      for i 0 n
        s = l.u64[i]
        if tt(w, s, TT_SEL) & 2 != 0
          to_set(w, q, s)
          q += 1
        end
      end
      c += 1
    end
    if end_ == 0
      s = l.u64[p]
      if tt(w, s, TT_SEL) & 2 == 0
        to_set(w, q, s)
        q += 1
        c += 1
      end
    end
  end
endfn
; an unused group with a colour no other has; 0 when there are eight
fn ts_gnew w:i64 -> i64
  g = 0
  for i 1 TSG_E
    if g == 0
      if tgr(w, i, 0) == 0
        g = i
      end
    end
  end
  if g == 0
    ret 0
  end
  used = 0
  for i 1 TSG_E
    if tgr(w, i, 0) != 0
      used = used | 1 << tgr(w, i, 1)
    end
  end
  c = 1
  while c < 8
    if (used >> c) & 1 == 0
      break
    end
    c += 1
  end
  for k 0 16
    tg_set(w, g, k, 0)
  end
  tg_set(w, g, 0, 1)
  tg_set(w, g, 1, c & 7)
  ret g
endfn
; the selected tabs, or slot s alone when it is not among them, get mark v in bit 1 of TT_SEL; how many they are
fn ts_mark w:i64 s:i64 -> i64
  n = tw(w, TW_CNT)
  all = tt(w, s, TT_SEL) & 1
  r = 0
  for p 0 n
    q = to(w, p)
    v = tt(w, q, TT_SEL) & 1
    on = 0
    if q == s
      on = 1
    end
    if all != 0
      on = v
    end
    tt_set(w, q, TT_SEL, v | on << 1)
    r += on
  end
  ret r
endfn
fn ts_unmark w:i64
  for s 0 TSN
    tt_set(w, s, TT_SEL, tt(w, s, TT_SEL) & 1)
  end
endfn
; the marked tabs go into group g (0: out of every group). They stand together: behind the group's tabs, or where the first of them is
fn ts_into w:i64 g:i64
  n = tw(w, TW_CNT)
  k = 0         ; counts the others
  at = 0 - 1    ; before which of them
  pins = 0
  old = 0
  for p 0 n
    s = to(w, p)
    if tt(w, s, TT_SEL) & 2 != 0
      if at < 0
        at = k
        old = tt(w, s, TT_GRP)
      end
      tt_set(w, s, TT_GRP, 0)
      tt_set(w, s, TT_FLAG, tt(w, s, TT_FLAG) & ~TF_PIN)
    else
      k += 1
      pins += tt(w, s, TT_FLAG) & TF_PIN
    end
  end
  near = g
  if g == 0
    near = old
  end
  k = 0
  for p 0 n
    s = to(w, p)
    if tt(w, s, TT_SEL) & 2 == 0
      k += 1
      if near != 0
        if tt(w, s, TT_GRP) == near
          at = k
        end
      end
    end
  end
  at = ts_edge(w, imax(at, pins))
  ts_block(w, at)
  for p 0 n
    s = to(w, p)
    if tt(w, s, TT_SEL) & 2 != 0
      tt_set(w, s, TT_GRP, g)
    end
  end
  ts_tidy(w)
endfn
; before the k-th of the others, but not in the middle of a group: behind it
fn ts_edge w:i64 k:i64 -> i64
  n = tw(w, TW_CNT)
  c = 0
  last = 0
  for p 0 n
    s = to(w, p)
    if tt(w, s, TT_SEL) & 2 == 0
      g = tt(w, s, TT_GRP)
      if c == k
        if g != 0
          if g == last
            k += 1
          end
        end
      end
      last = g
      c += 1
    end
  end
  ret k
endfn
fn ts_group w:i64 s:i64
  g = ts_gnew(w)
  if g == 0
    ret
  end
  r = ts_mark(w, s)
  ts_into(w, g)
  ts_unmark(w)
  ts_unsel(w)
  ts_bopen(w, g)
endfn
; pin slot s, or unpin it: the pinned ones stand first
fn ts_pin w:i64 s:i64
  if ts_place(w, s) < 0
    ret
  end
  k = ts_pins(w)
  f = tt(w, s, TT_FLAG)
  ts_unmark(w)
  tt_set(w, s, TT_SEL, 2)
  if f & TF_PIN != 0
    ts_block(w, k - 1)
  else
    tt_set(w, s, TT_GRP, 0)
    ts_block(w, k)
  end
  tt_set(w, s, TT_FLAG, f ^ TF_PIN)
  tt_set(w, s, TT_SEL, 0)
  ts_tidy(w)
endfn
