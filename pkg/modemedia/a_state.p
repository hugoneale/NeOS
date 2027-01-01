; pkg/modemedia: NeoMedia, the shell of the mode "Films and music" (docs/MODES.md). It covers the whole screen and leaves the top left
; corner to the switcher. a_state.p: the window's cells, measures, words; b_song.p the songs that play; c_film.p the film that plays;
; d_cover.p pictures; e_view.p what is on the screen; f_hand.p keys, presses and time.
; Every name here starts with mdm_ or MDM_ (tools/genapps.py checks it).
;
; The cells 0 to 49 belong to the film (media/filmplay.p). A thing of the library is kept by its file's number (mdm_k gives its place).
const MDM_PAGE 50     ; PG_..., below
const MDM_FOC 51      ; the control the keys are on, 0 none yet
const MDM_ARG 52      ; what the page is about: a file's number, for songs of several kinds see MDM_WHAT
const MDM_WHAT 53     ; a page of songs: 0 an album, 1 all by an artist, 2 the loved ones, 3 recordings, 4 all songs
const MDM_FILT 54     ; films: 0 all, 1 not seen yet, 2 your own videos, 3 wanted
const MDM_TAB 55      ; music: 0 albums, 1 songs, 2 artists, 3 loved, 4 recordings
const MDM_TOP 56      ; the first row of the list on the screen
const MDM_COLS 57     ; how many stand beside each other, and how many rows are seen, as last laid out
const MDM_ROWS 58
const MDM_LN 59       ; the list (MDM_LI): how many
const MDM_LSTAMP 60   ; what it was made from
const MDM_LIGHT 61    ; 1: light and dark as the desktop; 0: always dark
const MDM_PADS 62     ; controllers
const MDM_TYPE 63     ; the search has the keys
const MDM_QN 64       ; letters in the search
const MDM_BK 65       ; pages to go back to (MDM_BS)
const MDM_BEAT 66     ; goes up when the picture has to be drawn again
const MDM_AGE 67
const MDM_SEAS 68     ; the season a show's page shows
const MDM_MENU 69     ; the quick menu is open
const MDM_SHOW 70     ; the tick somebody last did something: the controls over a film go after a while
const MDM_MX 71       ; where the pointer was
const MDM_MY 72
const MDM_SUBS 73     ; 1: written words are shown
const MDM_SN 74       ; pieces of them, and the one on the screen + 1
const MDM_SC 75
const MDM_SLEEP 76    ; 0 off, 1 at the end of this, else minutes
const MDM_SLAT 77     ; the tick it ends at
const MDM_NEXT 78     ; the tick the next episode begins at, 0 none
const MDM_NOTE 79     ; the tick how far was last noted
const MDM_BARX 80     ; the bars for clicks: where in the film or song, and how loud
const MDM_BARW 81
const MDM_VOLX 82
const MDM_VOLW 83
const MDM_SHOT 84     ; the slot pictures are worked out in
const MDM_WANT 85     ; a cover is missing: its place in MDM_CO + 1
const MDM_QUIET 86    ; the page "now playing" rests
const MDM_CHN 87      ; chapters of the film of this page
const MDM_BARN 88
; the song
const MDM_SST 90      ; 0 none, 1 plays, 2 rests
const MDM_SINO 91     ; its file, + 1
const MDM_SBASE 92    ; the frame the stream was started or emptied at
const MDM_SHAVE 93    ; frames worked out and not handed over, and where they start
const MDM_SOFF 94
const MDM_SEOF 95
const MDM_SRATE 96
const MDM_STOT 97
const MDM_SPOS 98
const MDM_SLIVE 99    ; 1: it is heard
const MDM_SQ 100      ; its place in the songs to play (MDM_QU), and how many there are
const MDM_SQN 101
const MDM_SHUF 102
const MDM_REP 103     ; 0 once through, 1 all again, 2 this one again
const MDM_RND 104
const MDM_ERR 105     ; 1: the last one could not be played
const MDM_SEC 106     ; the place in seconds: what is on the screen changes with it
const MDM_TOLD 107     ; the tick something the user chose was changed, + 1: not written down yet
const MDM_BARE 108     ; the corner of the switcher is empty
const MDM_AWAY 109     ; 1: another mode has been in front

const MDM_P_HOME 0
const MDM_P_FILMS 1
const MDM_P_SHOWS 2
const MDM_P_MUSIC 3
const MDM_P_SET 4
const MDM_P_FILM 5
const MDM_P_SHOW 6
const MDM_P_SONGS 7
const MDM_P_NOW 8
const MDM_P_WATCH 9
const MDM_P_FIND 10

; the list of the page, file numbers; the songs to play
static MDM_LI 16384
static MDM_QU 16384
; pages to go back to: page, argument, what, control, first row, list tab or filter
static MDM_BS 512
static MDM_FO 4104
static MDM_GE 64
static MDM_TX 1024
static MDM_SE 128       ; the search
static MDM_IT 2048      ; lists of a moment

fn mdm_k ino:i64 -> i64
  m = static MLM
  if ino <= 0
    ret 0 - 1
  end
  if ino >= 8192
    ret 0 - 1
  end
  ret m.u32[ino] - 1
endfn

; what is on the screen has to be drawn again
fn mdm_beat win:i64
  as_set(win, MDM_BEAT, (as_get(win, MDM_BEAT) + 1) & 0xffffff)
endfn

fn mdm_g k:i64 -> i64
  l = static MDM_GE
  ret l.u64[k]
endfn
; a measure of the drawing (1920 x 1080) on this screen
fn mdm_v n:i64 -> i64
  ret (n * mdm_g(0) + 512) >> 10
endfn
fn mdm_measure x:i64 y:i64 w:i64 h:i64
  l = static MDM_GE
  l.u64[0] = imin(w * 1024 / 1920, h * 1024 / 1080)
  l.u64[3] = x
  l.u64[4] = y
  l.u64[5] = w
  l.u64[6] = h
  f = static MDM_FO
  f.u64[0] = 0
endfn
; letters: 0 small 1 reading 2 buttons 3 headings 4 a page's name 5 the name of a film on its page
fn mdm_f r:i64 -> i64
  big = 0
  if mdm_g(0) >= 860
    big = 6
  end
  r += big
  if r == 0
    ret F_SMALL
  end
  if r == 1
    ret F_BODY
  end
  if r == 2
    ret F_BTN
  end
  if r == 3
    ret F_SUB
  end
  if r == 4
    ret F_H1
  end
  if r == 5
    ret F_WORD
  end
  if r == 6
    ret F_BODY
  end
  if r == 7
    ret F_SUB2
  end
  if r == 8
    ret F_SUB
  end
  if r == 9
    ret F_SUB
  end
  if r == 10
    ret F_WORD
  end
  ret F_TITLE
endfn
fn mdm_lh f:i64 -> i64
  if f == F_SMALL
    ret F_SMALL_LH
  end
  if f == F_BODY
    ret F_BODY_LH
  end
  if f == F_BTN
    ret F_BTN_LH
  end
  if f == F_SUB2
    ret F_SUB2_LH
  end
  if f == F_SUB
    ret F_SUB_LH
  end
  if f == F_H1
    ret F_H1_LH
  end
  if f == F_WORD
    ret F_WORD_LH
  end
  ret F_TITLE_LH
endfn

; ---------------------------------------------------------------- colours
fn mdm_day win:i64 -> i64
  if as_get(win, MDM_LIGHT) == 0
    ret 0
  end
  p = as_get(win, MDM_PAGE)
  if p == MDM_P_FILM
    ret 0
  end
  if p == MDM_P_SHOW
    ret 0
  end
  if p == MDM_P_WATCH
    ret 0
  end
  if th_dark() != 0
    ret 0
  end
  ret 1
endfn
fn mdm_ink win:i64 -> i64
  if mdm_day(win) != 0
    ret 0x23131a
  end
  ret 0xffffff
endfn
fn mdm_dim win:i64 -> i64
  if mdm_day(win) != 0
    ret 0x5f434b
  end
  ret 0xd2bfc5
endfn
; a plate things stand on
fn mdm_plate win:i64 -> i64
  if mdm_day(win) != 0
    ret 0xfffaf8
  end
  ret 0x2b1b21
endfn
fn mdm_ground win:i64 -> i64
  if mdm_day(win) != 0
    ret 0xf6e0dc
  end
  ret 0x150b0f
endfn
const MDM_RED 0xff5a5f

; ---------------------------------------------------------------- words, gathered in MDM_TX: each answers the new length
fn mdm_str n:i64 k:i64 -> i64
  a = static ATB
  b = static MDM_TX
  m = atext(k)
  for i 0 m
    b[n + i] = a[i]
  end
  ret n + m
endfn
fn mdm_int n:i64 v:i64 -> i64
  b = static MDM_TX
  ret uw_itoa(b, n, v)
endfn
fn mdm_chr n:i64 c:i64 -> i64
  b = static MDM_TX
  b[n] = c
  ret n + 1
endfn
; a text of the library
fn mdm_lib n:i64 at:i64 -> i64
  b = static MDM_TX
  ret n + ml_copy(at, b, n, 200)
endfn
; 42:10, 1:06:10
fn mdm_clock n:i64 ms:i64 -> i64
  s = imax(ms, 0) / 1000
  if s >= 3600
    n = mdm_int(n, s / 3600)
    n = mdm_chr(n, 58)
    n = mdm_chr(n, 48 + s / 600 % 6)
  else
    if s >= 600
      n = mdm_chr(n, 48 + s / 600)
    end
  end
  n = mdm_chr(n, 48 + s / 60 % 10)
  n = mdm_chr(n, 58)
  n = mdm_chr(n, 48 + s % 60 / 10)
  ret mdm_chr(n, 48 + s % 10)
endfn
; 1 h 06 min, 24 min, 40 s
fn mdm_span n:i64 ms:i64 -> i64
  s = imax(ms, 0) / 1000
  if s < 60
    n = mdm_int(n, s)
    n = mdm_chr(n, 32)
    ret mdm_str(n, AT_MDM_SECS)
  end
  m = (s + 30) / 60
  if m >= 60
    n = mdm_int(n, m / 60)
    n = mdm_chr(n, 32)
    n = mdm_str(n, AT_MDM_HOUR)
    n = mdm_chr(n, 32)
    n = mdm_chr(n, 48 + m % 60 / 10)
    n = mdm_chr(n, 48 + m % 10)
  else
    n = mdm_int(n, m)
  end
  n = mdm_chr(n, 32)
  ret mdm_str(n, AT_MDM_MIN)
endfn
; the time of the day, minutes from midnight: 9:41 PM
fn mdm_hour n:i64 t:i64 -> i64
  t = t % 1440
  h = t / 60
  q = h % 12
  if q == 0
    q = 12
  end
  n = mdm_int(n, q)
  n = mdm_chr(n, 58)
  n = mdm_chr(n, 48 + t % 60 / 10)
  n = mdm_chr(n, 48 + t % 10)
  n = mdm_chr(n, 32)
  c = 65
  if h >= 12
    c = 80
  end
  n = mdm_chr(n, c)
  ret mdm_chr(n, 77)
endfn
fn mdm_now -> i64
  hm = gget(G_HM)
  ret hm / 100 * 60 + hm % 100
endfn

; the n gathered letters at x y, cut with three dots at w; wc = fit(w, colour)
fn mdm_say f:i64 x:i64 y:i64 n:i64 wc:i64
  b = static MDM_TX
  s = slice b 0 n
  w = wc >> 24
  if tbuf_w(f, s) > w
    ; "..." is as wide as it is; the letters before it make room
    while n > 0
      n = u8_back(b, n)
      b[n] = 46
      b[n + 1] = 46
      b[n + 2] = 46
      m = n + 3
      t = slice b 0 m
      if tbuf_w(f, t) <= w
        break
      end
    end
    m = n + 3
    t = slice b 0 m
    dt(f, x, y, t, wc & 0xffffff)
    ret
  end
  dt(f, x, y, s, wc & 0xffffff)
endfn
fn mdm_say_r f:i64 rx:i64 y:i64 n:i64 col:i64
  b = static MDM_TX
  s = slice b 0 n
  dsr(f, rx, y, s, col)
endfn
fn mdm_wide f:i64 n:i64 -> i64
  b = static MDM_TX
  s = slice b 0 n
  ret tbuf_w(f, s)
endfn

; ---------------------------------------------------------------- what it is called
; the title of thing k: a film's, or "4. The Lamplighter" of an episode
fn mdm_title k:i64 -> i64
  t = ml_i(k, MI_TITLE)
  n = 0
  if ml_i(k, MI_KIND) == MLK_EPISODE
    n = mdm_int(0, ml_i(k, MI_NUM))
    if ml_i(k, MI_LAST) > 0
      n = mdm_chr(n, 45)
      n = mdm_int(n, ml_i(k, MI_LAST))
    end
    n = mdm_chr(n, 46)
    n = mdm_chr(n, 32)
    if t == 0
      ; "Episode 4"
      n = mdm_str(0, AT_MDM_EPISODE)
      n = mdm_chr(n, 32)
      ret mdm_int(n, ml_i(k, MI_NUM))
    end
  end
  ret mdm_lib(n, t)
endfn
