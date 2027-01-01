; pkg/modemedia, g_hand.p: what the pages list, presses, keys, controllers (shell/modegame.p turns them into keys) and time.
const MDM_KX 232      ; X of a controller, and its Y, L and R
const MDM_KY 233
const MDM_KL 234
const MDM_KR 235

; ---------------------------------------------------------------- lists
fn mdm_add win:i64 k:i64
  l = static MDM_LI
  n = as_get(win, MDM_LN)
  if k >= 0
    if n < 4096
      l.u32[n] = ml_i(k, MI_INO)
      as_set(win, MDM_LN, n + 1)
    end
  end
endfn
; is a thing of k's group in the list already, from place a on
fn mdm_there win:i64 a:i64 g:i64 -> i64
  l = static MDM_LI
  n = as_get(win, MDM_LN)
  for i a n
    if ml_groupof(mdm_k(l.u32[i])) == g
      ret 1
    end
  end
  ret 0
endfn
; up to four from the library behind what is there: what 1 films and shows, 2 albums
fn mdm_more win:i64 from:i64 what:i64
  n = ml_get(ML_GN)
  for g 0 n
    if as_get(win, MDM_LN) - from >= 4
      ret
    end
    d = ml_g(g, MG_KIND)
    ok = 0
    if what == 1
      if d <= MLK_OWN
        ok = 1
      end
    end
    if what == 2
      if d == MLK_SONG
        ok = 1
      end
    end
    if ok == 1
      if mdm_there(win, from, g) == 0
        k = ml_x(ml_g(g, MG_FIRST))
        if d == MLK_EPISODE
          k = mdm_goon(g)
        end
        mdm_add(win, k)
      end
    end
  end
endfn
fn mdm_fill_home win:i64
  b = static MDM_BS
  o = static MDM_IT
  q = slice o 0 64
  n = ml_carry(1, q)
  b.u64[62] = n
  for i 0 n
    mdm_add(win, o.u64[i * 2])
  end
  mdm_more(win, 0, 1)
  m = as_get(win, MDM_LN)
  b.u64[63] = m
  n = ml_carry(2, q)
  b.u64[61] = n
  for i 0 n
    mdm_add(win, o.u64[i * 2])
  end
  mdm_more(win, m, 2)
endfn
fn mdm_fill_films win:i64
  n = ml_get(ML_GN)
  v = as_get(win, MDM_FILT)
  for g 0 n
    d = ml_g(g, MG_KIND)
    k = ml_x(ml_g(g, MG_FIRST))
    ok = 0
    if d == MLK_FILM
      ok = 1
    end
    if d == MLK_OWN
      ok = 1
    end
    if v == 1
      if ml_far(k, MW_TIMES) > 0
        ok = 0
      end
    end
    if v == 2
      if d != MLK_OWN
        ok = 0
      end
    end
    if v == 3
      if ml_far(k, MW_MARKS) & 2 == 0
        ok = 0
      end
    end
    if ok == 1
      mdm_add(win, k)
    end
  end
endfn
; the first thing of every group of this kind
fn mdm_fill_kind win:i64 d:i64
  n = ml_get(ML_GN)
  for g 0 n
    if ml_g(g, MG_KIND) == d
      mdm_add(win, ml_x(ml_g(g, MG_FIRST)))
    end
  end
endfn
fn mdm_fill_music win:i64
  t = as_get(win, MDM_TAB)
  n = ml_get(ML_N)
  if t == 0
    mdm_fill_kind(win, MLK_SONG)
    ret
  end
  if t == 4
    mdm_fill_kind(win, MLK_REC)
    ret
  end
  last = 0 - 1
  for i 0 n
    k = ml_x(i)
    d = ml_i(k, MI_KIND)
    ok = 0
    if d == MLK_SONG
      ok = 1
      if t == 2
        ; they stand in order of who they are by
        if mdm_by(k) == 0
          ok = 0
        else
          if last >= 0
            if ml_cmp(mdm_by(k), mdm_by(last)) == 0
              ok = 0
            end
          end
        end
        if ok == 1
          last = k
        end
      end
    end
    if t == 3
      ok = 0
      if d >= MLK_SONG
        ok = ml_far(k, MW_MARKS) & 1
      end
    end
    if ok == 1
      mdm_add(win, k)
    end
  end
endfn
fn mdm_fill_songs win:i64
  k = mdm_k(as_get(win, MDM_ARG))
  if k < 0
    ret
  end
  if as_get(win, MDM_WHAT) == 0
    g = ml_groupof(k)
    if g >= 0
      f = ml_g(g, MG_FIRST)
      e = f + ml_g(g, MG_COUNT)
      for i f e
        mdm_add(win, ml_x(i))
      end
    end
    ret
  end
  n = ml_get(ML_N)
  a = mdm_by(k)
  for i 0 n
    j = ml_x(i)
    if ml_i(j, MI_KIND) == MLK_SONG
      if ml_cmp(mdm_by(j), a) == 0
        mdm_add(win, j)
      end
    end
  end
endfn
fn mdm_fill_season win:i64
  k = mdm_k(as_get(win, MDM_ARG))
  g = ml_groupof(k)
  if g < 0
    ret
  end
  f = ml_g(g, MG_FIRST)
  e = f + ml_g(g, MG_COUNT)
  s = as_get(win, MDM_SEAS)
  for i f e
    j = ml_x(i)
    if ml_i(j, MI_PART) == s
      mdm_add(win, j)
    end
  end
endfn
; the folders of the user's own, and those chosen that lie elsewhere
fn mdm_fill_folders win:i64
  l = static MDM_LI
  o = static MDM_IT
  p = static MDM_TX
  ; "/home/neo"
  p.u64[0] = 0x656e2f656d6f682f
  p[8] = 111
  s = slice p 0 9
  d = afs_resolve(1, s)
  n = 0
  if d != 0
    n = imin(vfs_list(d, o), 256)
  end
  c = 0
  for i 0 n
    f = o.u64[i]
    if vfs_kind(f) == VKIND_DIR
      m = vfs_name(f, p)
      if p[0] != 46
        if c < 12
          l.u32[c] = f
          c += 1
        end
      end
    end
  end
  q = static MLQ
  n = ml_get(ML_QN)
  for i 0 n
    if q.u64[i * 3 + 2] == 0
      f = q.u64[i * 3]
      new = 1
      for j 0 c
        if l.u32[j] == f
          new = 0
        end
      end
      if new == 1
        if c < 12
          l.u32[c] = f
          c += 1
        end
      end
    end
  end
  as_set(win, MDM_LN, c)
endfn
; what the letters in the search are found in: names of films, shows, songs, albums and who made them
fn mdm_found_in at:i64 m:i64 -> i64
  if at == 0
    ret 0
  end
  q = static MDM_SE
  t = static MLT
  n = ml_len(at)
  if m > n
    ret 0
  end
  e = n - m + 1
  for i 0 e
    same = 1
    for j 0 m
      if mn_low(t[at + i + j]) != mn_low(q[j])
        same = 0
        break
      end
    end
    if same == 1
      ret 1
    end
  end
  ret 0
endfn
fn mdm_fill_find win:i64
  m = as_get(win, MDM_QN)
  if m == 0
    ret
  end
  n = ml_get(ML_GN)
  ; shows once, by their name; then everything by its own
  for g 0 n
    if ml_g(g, MG_KIND) == MLK_EPISODE
      if mdm_found_in(ml_g(g, MG_TITLE), m) != 0
        mdm_add(win, ml_x(ml_g(g, MG_FIRST)))
      end
    end
  end
  n = ml_get(ML_N)
  for turn 0 2
    for i 0 n
      k = ml_x(i)
      if ml_i(k, MI_KIND) != MLK_EPISODE
        hit1 = mdm_found_in(ml_i(k, MI_TITLE), m)
        if turn == 1
          if hit1 != 0
            hit1 = 0
          else
            hit1 = mdm_found_in(ml_i(k, MI_BY), m) | mdm_found_in(ml_i(k, MI_GROUP), m)
          end
        end
        if hit1 != 0
          if as_get(win, MDM_LN) < 400
            mdm_add(win, k)
          end
        end
      end
    end
  end
endfn
fn mdm_fill win:i64
  p = as_get(win, MDM_PAGE)
  as_set(win, MDM_LN, 0)
  if p == MDM_P_HOME
    mdm_fill_home(win)
  end
  if p == MDM_P_FILMS
    mdm_fill_films(win)
  end
  if p == MDM_P_SHOWS
    mdm_fill_kind(win, MLK_EPISODE)
  end
  if p == MDM_P_MUSIC
    mdm_fill_music(win)
  end
  if p == MDM_P_SHOW
    mdm_fill_season(win)
  end
  if p == MDM_P_SONGS
    mdm_fill_songs(win)
  end
  if p == MDM_P_SET
    mdm_fill_folders(win)
  end
  if p == MDM_P_FIND
    mdm_fill_find(win)
  end
  n = as_get(win, MDM_LN)
  if as_get(win, MDM_TOP) * imax(as_get(win, MDM_COLS), 1) >= n
    as_set(win, MDM_TOP, 0)
  end
  as_set(win, MDM_LSTAMP, ml_get(ML_STAMP))
  f = as_get(win, MDM_FOC)
  if f == 62
    if n > 0
      ; something was found: the keys go there
      as_set(win, MDM_FOC, 0)
    end
  end
  mdm_beat(win)
endfn

; ---------------------------------------------------------------- pages
; where the keys begin on this page
fn mdm_first win:i64
  p = as_get(win, MDM_PAGE)
  f = 100
  if as_get(win, MDM_LN) == 0
    f = 62
  end
  if p == MDM_P_SET
    f = 200
  end
  if p == MDM_P_FILM
    f = 31
    k = mdm_k(as_get(win, MDM_ARG))
    if k >= 0
      if ml_far(k, MW_POS) > 0
        f = 30
      end
    end
  end
  if p == MDM_P_SHOW
    f = 34
  end
  if p == MDM_P_SONGS
    f = 35
  end
  if p == MDM_P_NOW
    f = 72
  end
  if p == MDM_P_WATCH
    f = 52
  end
  if p == MDM_P_FIND
    if as_get(win, MDM_LN) == 0
      f = 15
    end
  end
  as_set(win, MDM_FOC, f)
endfn

; page p alone, with nothing behind it
fn mdm_to win:i64 p:i64
  as_set(win, MDM_BK, 0)
  as_set(win, MDM_ARG, 0)
  mdm_show(win, p)
endfn
fn mdm_show win:i64 p:i64
  mdm_covers_again()
  as_set(win, MDM_PAGE, p)
  as_set(win, MDM_FOC, 0)
  as_set(win, MDM_TOP, 0)
  as_set(win, MDM_TYPE, 0)
  as_set(win, MDM_MENU, 0)
  as_set(win, MDM_QUIET, 0)
  as_set(win, MDM_SHOW, gget(G_TICK))
  if p != MDM_P_FIND
    as_set(win, MDM_QN, 0)
  end
  mdm_fill(win)
endfn
; page p over the one that is there: Esc comes back to it
fn mdm_over win:i64 p:i64 arg:i64
  b = static MDM_BS
  n = as_get(win, MDM_BK)
  if n >= 7
    n = 6
  end
  o = n * 8
  b.u64[o] = as_get(win, MDM_PAGE)
  b.u64[o + 1] = as_get(win, MDM_ARG)
  b.u64[o + 2] = as_get(win, MDM_WHAT)
  b.u64[o + 3] = as_get(win, MDM_FOC)
  b.u64[o + 4] = as_get(win, MDM_TOP)
  b.u64[o + 5] = as_get(win, MDM_SEAS)
  as_set(win, MDM_BK, n + 1)
  as_set(win, MDM_ARG, arg)
  mdm_show(win, p)
endfn
; one of the five pages this one was reached from
fn mdm_root win:i64 -> i64
  b = static MDM_BS
  n = as_get(win, MDM_BK)
  while n > 0
    n -= 1
    if b.u64[n * 8] <= MDM_P_SET
      ret b.u64[n * 8]
    end
  end
  ret MDM_P_HOME
endfn
fn mdm_back win:i64
  p = as_get(win, MDM_PAGE)
  if p == MDM_P_WATCH
    if as_get(win, MDM_MENU) != 0
      as_set(win, MDM_MENU, 0)
      as_set(win, MDM_FOC, 56)
      mdm_beat(win)
      ret
    end
    mdm_film_end(win)
  end
  n = as_get(win, MDM_BK)
  if n == 0
    if p != MDM_P_HOME
      mdm_to(win, MDM_P_HOME)
    end
    ret
  end
  b = static MDM_BS
  n -= 1
  o = n * 8
  as_set(win, MDM_BK, n)
  as_set(win, MDM_ARG, b.u64[o + 1])
  as_set(win, MDM_WHAT, b.u64[o + 2])
  as_set(win, MDM_SEAS, b.u64[o + 5])
  p = b.u64[o]
  mdm_show(win, p)
  as_set(win, MDM_FOC, b.u64[o + 3])
  as_set(win, MDM_TOP, b.u64[o + 4])
  if p == MDM_P_FILM
    ; its first button may be another one now
    as_set(win, MDM_FOC, 0)
  end
endfn

; ---------------------------------------------------------------- what is pressed
fn mdm_chapters win:i64 ino:i64
  ml_set(ML_INO, ino)
  n = 0
  if mt_read(afs_size(ino)) == MT_MP4
    n = mt_chapters()
  end
  as_set(win, MDM_CHN, n)
  as_set(win, MDM_BARN, 0)
endfn
; the film in file ino plays, over the page that is there
fn mdm_start win:i64 ino:i64 how:i64
  if ino <= 0
    ret
  end
  if mdm_film(win, ino, how) == 0
    ret
  end
  if as_get(win, MDM_PAGE) != MDM_P_WATCH
    mdm_over(win, MDM_P_WATCH, ino)
  end
  mdm_chapters(win, ino)
endfn
; the page of a film
fn mdm_film_page win:i64 ino:i64
  b = static MDM_BS
  b.u64[60] = 0
  if mdm_subfile(ino) != 0
    b.u64[60] = ino
  end
  mdm_over(win, MDM_P_FILM, ino)
  mdm_chapters(win, ino)
endfn
fn mdm_show_page win:i64 k:i64
  ino = ml_i(k, MI_INO)
  mdm_over(win, MDM_P_SHOW, ino)
  g = ml_groupof(k)
  if g >= 0
    as_set(win, MDM_SEAS, ml_i(mdm_goon(g), MI_PART))
  end
  mdm_fill(win)
endfn
; the page that belongs to thing k
fn mdm_page_of win:i64 k:i64
  d = ml_i(k, MI_KIND)
  ino = ml_i(k, MI_INO)
  if d == MLK_EPISODE
    mdm_show_page(win, k)
    ret
  end
  if d >= MLK_SONG
    as_set(win, MDM_WHAT, 0)
    mdm_over(win, MDM_P_SONGS, ino)
    ret
  end
  mdm_film_page(win, ino)
endfn
; its songs, from this one on
fn mdm_hear win:i64 k:i64
  g = ml_groupof(k)
  if g >= 0
    mdm_album(win, g, ml_i(k, MI_INO))
  end
endfn
fn mdm_love win:i64 k:i64
  if k < 0
    ret
  end
  on = 1
  if ml_far(k, MW_MARKS) & 1 != 0
    on = 0
  end
  ml_mark(k, 1, on)
  ml_save()
  mdm_beat(win)
endfn
fn mdm_want win:i64 k:i64
  on = 1
  if ml_far(k, MW_MARKS) & 2 != 0
    on = 0
  end
  ml_mark(k, 2, on)
  ml_save()
  mdm_beat(win)
endfn
; seen, or not
fn mdm_see win:i64 k:i64
  if ml_far(k, MW_TIMES) > 0
    ml_seen(k, 0)
  else
    ml_seen(k, 1)
  end
  ml_save()
  mdm_beat(win)
endfn

; thing v on the screen. how 1: what a press does; 2: the other thing it can do (X, or the right button)
fn mdm_pick win:i64 v:i64 how:i64
  l = static MDM_LI
  b = static MDM_BS
  p = as_get(win, MDM_PAGE)
  if p == MDM_P_NOW
    q = static MDM_QU
    ok = mdm_song(win, as_get(win, MDM_SQ) + 1 + v - 100)
    ret
  end
  at = v
  if p != MDM_P_HOME
    at += as_get(win, MDM_TOP) * as_get(win, MDM_COLS)
  end
  if at >= as_get(win, MDM_LN)
    ret
  end
  ino = l.u32[at]
  k = mdm_k(ino)
  if k < 0
    ret
  end
  d = ml_i(k, MI_KIND)
  if p == MDM_P_HOME
    if how == 2
      mdm_page_of(win, k)
      ret
    end
    if at < b.u64[63]
      mdm_start(win, ino, 0)
    else
      mdm_hear(win, k)
      if as_get(win, MDM_SST) != 0
        mdm_over(win, MDM_P_NOW, 0)
      end
    end
    ret
  end
  if p == MDM_P_FILMS
    if how == 2
      mdm_start(win, ino, 0)
    else
      mdm_film_page(win, ino)
    end
    ret
  end
  if p == MDM_P_SHOWS
    if how == 2
      g = ml_groupof(k)
      if g >= 0
        mdm_start(win, ml_i(mdm_goon(g), MI_INO), 0)
      end
    else
      mdm_show_page(win, k)
    end
    ret
  end
  if p == MDM_P_SHOW
    if how == 2
      mdm_see(win, k)
    else
      mdm_start(win, ino, 0)
    end
    ret
  end
  if p == MDM_P_FIND
    if d < MLK_SONG
      mdm_page_of(win, k)
    else
      if how == 2
        mdm_page_of(win, k)
      else
        mdm_hear(win, k)
      end
    end
    ret
  end
  ; music
  t = as_get(win, MDM_TAB)
  if p == MDM_P_MUSIC
    if t == 0
      if how == 2
        mdm_hear(win, k)
      else
        as_set(win, MDM_WHAT, 0)
        mdm_over(win, MDM_P_SONGS, ino)
      end
      ret
    end
    if t == 2
      as_set(win, MDM_WHAT, 1)
      mdm_over(win, MDM_P_SONGS, ino)
      ret
    end
  end
  if how == 2
    mdm_love(win, k)
    ret
  end
  if as_get(win, MDM_SINO) == ino + 1
    mdm_over(win, MDM_P_NOW, 0)
    ret
  end
  mdm_listen(win, at)
endfn

fn mdm_filter win:i64 v:i64
  cell = MDM_FILT
  if as_get(win, MDM_PAGE) == MDM_P_MUSIC
    cell = MDM_TAB
  end
  as_set(win, cell, v)
  as_set(win, MDM_TOP, 0)
  as_set(win, MDM_FOC, 20 + v)
  mdm_fill(win)
endfn

; control id does what it is for; how as for mdm_pick
fn mdm_do win:i64 id:i64 how:i64
  if id >= 10
    if id < 15
      mdm_to(win, id - 10)
      ret
    end
  end
  if id == 15
    mdm_find(win)
    ret
  end
  if id == 16
    mdm_over(win, MDM_P_NOW, 0)
    ret
  end
  if id == 17
    mdm_song_rest(win)
    ret
  end
  if id >= 20
    if id < 30
      mdm_filter(win, id - 20)
      ret
    end
    if id < 40
      mdm_do_page(win, id)
      ret
    end
    if id < 50
      g = ml_groupof(mdm_k(as_get(win, MDM_ARG)))
      if g >= 0
        as_set(win, MDM_SEAS, mdm_season(g, id - 40))
        as_set(win, MDM_TOP, 0)
        mdm_fill(win)
      end
      ret
    end
    if id < 60
      mdm_do_film(win, id)
      ret
    end
    if id < 70
      mdm_do_set(win, id)
      ret
    end
    if id < 80
      mdm_do_song(win, id)
      ret
    end
    if id < 100
      mdm_do_film(win, id)
      ret
    end
  end
  if id >= 100
    if id < 200
      mdm_pick(win, id - 100, how)
      ret
    end
    if id < 220
      if as_get(win, MDM_PAGE) == MDM_P_NOW
        mdm_pick(win, id - 100, how)
        ret
      end
      l = static MDM_LI
      d = l.u32[id - 200]
      ok = ml_choose(d, 1 - ml_chosen(d))
      mdm_beat(win)
      ret
    end
  end
  if id >= 310
    c = id - 310
    m = static MTC
    ms = m.u64[c * 8]
    ino = as_get(win, MDM_ARG)
    mdm_start(win, ino, 1)
    if as_get(win, FLM_ST) != 0
      flm_seek(win, ms)
    end
  end
endfn
; the buttons of a film's, a show's and an album's page
fn mdm_do_page win:i64 id:i64
  ino = as_get(win, MDM_ARG)
  k = mdm_k(ino)
  if k < 0
    ret
  end
  if id == 30
    mdm_start(win, ino, 0)
  end
  if id == 31
    mdm_start(win, ino, 1)
  end
  if id == 32
    mdm_want(win, k)
  end
  if id == 33
    mdm_see(win, k)
  end
  if id == 34
    g = ml_groupof(k)
    if g >= 0
      mdm_start(win, ml_i(mdm_goon(g), MI_INO), 0)
    end
  end
  if id == 35
    as_set(win, MDM_SHUF, 0)
    mdm_listen(win, 0)
  end
  if id == 36
    n = as_get(win, MDM_LN)
    if n > 0
      as_set(win, MDM_SHUF, 1)
      mdm_listen(win, (as_get(win, MDM_RND) + gget(G_TICK)) % n)
    end
  end
endfn
fn mdm_do_set win:i64 id:i64
  if id <= 61
    as_set(win, MDM_SUBS, id - 60)
    mdm_keep(win)
  end
  if id == 62
    ml_again()
  end
  if id == 63
    mdm_to(win, MDM_P_SET)
  end
  if id == 64
    as_set(win, MDM_LIGHT, 0)
    mdm_keep(win)
  end
  if id == 65
    as_set(win, MDM_LIGHT, 1)
    mdm_keep(win)
  end
  if id == 66
    ml_set(ML_DIRTY, 1)
    ml_save()
    f = ml_own(4, 1)
    if f != 0
      app_open_file(A_EDIT, f)
      mds_leave()
    end
  end
  if id == 67
    w = launch(A_SET)
    mds_leave()
  end
  mdm_beat(win)
endfn
fn mdm_do_song win:i64 id:i64
  if id == 70
    v = 1 - as_get(win, MDM_SHUF)
    as_set(win, MDM_SHUF, v)
    if v != 0
      mdm_shuffle(win)
    end
    mdm_keep(win)
  end
  if id == 71
    mdm_song_step(win, 0 - 1, 0)
  end
  if id == 72
    mdm_song_rest(win)
  end
  if id == 73
    mdm_song_step(win, 1, 0)
  end
  if id == 74
    as_set(win, MDM_REP, (as_get(win, MDM_REP) + 1) % 3)
    mdm_keep(win)
  end
  if id == 75
    mdm_love(win, mdm_k(as_get(win, MDM_SINO) - 1))
  end
  if id == 76
    mdm_sleep_set(win)
  end
  mdm_beat(win)
endfn
fn mdm_jump win:i64 d:i64
  flm_seek(win, as_get(win, FLM_POS) + d)
  as_set(win, MDM_NEXT, 0)
  mdm_beat(win)
endfn
fn mdm_do_film win:i64 id:i64
  if id == 50
    mdm_film_on(win, 0 - 1)
  end
  if id == 51
    mdm_jump(win, 0 - 10000)
  end
  if id == 52
    as_set(win, MDM_NEXT, 0)
    flm_toggle(win)
    mdm_film_note(win, 1)
  end
  if id == 53
    mdm_jump(win, 10000)
  end
  if id == 54
    mdm_film_on(win, 1)
  end
  if id == 57
    mdm_film_on(win, 1)
  end
  if id == 55
    as_set(win, MDM_SUBS, 1 - as_get(win, MDM_SUBS))
    mdm_keep(win)
  end
  if id == 80
    as_set(win, MDM_SUBS, 1 - as_get(win, MDM_SUBS))
    mdm_keep(win)
  end
  if id == 56
    mdm_menu(win)
  end
  if id == 58
    mdm_back(win)
  end
  if id == 59
    as_set(win, MDM_MENU, 0)
    mdm_back(win)
  end
  if id == 81
    mdm_sleep_set(win)
  end
  if id == 82
    flm_seek(win, 0)
    as_set(win, MDM_MENU, 0)
    as_set(win, MDM_FOC, 52)
  end
  if id >= 90
    m = static MTC
    c = as_get(win, MDM_BARN) - 1 + id - 90
    if c >= 0
      if c < as_get(win, MDM_CHN)
        flm_seek(win, m.u64[c * 8])
        as_set(win, MDM_MENU, 0)
        as_set(win, MDM_FOC, 52)
      end
    end
  end
  mdm_beat(win)
endfn
fn mdm_menu win:i64
  v = 1 - as_get(win, MDM_MENU)
  as_set(win, MDM_MENU, v)
  as_set(win, MDM_BARN, 0)
  as_set(win, MDM_FOC, 56)
  if v != 0
    as_set(win, MDM_FOC, 80)
  end
  mdm_beat(win)
endfn

; the search has the keys
fn mdm_find win:i64
  p = as_get(win, MDM_PAGE)
  if p != MDM_P_FIND
    mdm_over(win, MDM_P_FIND, 0)
  end
  as_set(win, MDM_TYPE, 1)
  as_set(win, MDM_FOC, 15)
endfn

; something was done: the controls over a film stay, the page of a song wakes
fn mdm_awake win:i64
  as_set(win, MDM_SHOW, gget(G_TICK))
  if as_get(win, MDM_QUIET) != 0
    as_set(win, MDM_QUIET, 0)
    mdm_beat(win)
  end
endfn

; the bar for the place and the one for the sound, taken hold of at x
fn mdm_slide win:i64 id:i64 x:i64
  if id == 300
    w = imax(as_get(win, MDM_BARW), 1)
    v = clamp(x - as_get(win, MDM_BARX), 0, w)
    if as_get(win, MDM_PAGE) == MDM_P_WATCH
      as_set(win, MDM_NEXT, 0)
      flm_seek(win, as_get(win, FLM_MS) * v / w)
    else
      mdm_song_seek(win, mdm_song_ms(win) * v / w)
    end
  end
  if id == 301
    w = imax(as_get(win, MDM_VOLW), 1)
    flm_vol(win, clamp(x - as_get(win, MDM_VOLX), 0, w) * 100 / w)
    mdm_keep(win)
  end
  mdm_beat(win)
endfn

fn mdm_click win:i64 id:i64 x:i64 y:i64
  mdm_awake(win)
  if id != 15
    if as_get(win, MDM_TYPE) != 0
      as_set(win, MDM_TYPE, 0)
    end
  end
  if id == 300
    mdm_slide(win, id, x)
    ret
  end
  if id == 301
    mdm_slide(win, id, x)
    ret
  end
  if id == 0
    if as_get(win, MDM_PAGE) == MDM_P_WATCH
      if as_get(win, MDM_MENU) != 0
        as_set(win, MDM_MENU, 0)
        mdm_beat(win)
      else
        mdm_do_film(win, 52)
      end
    end
    ret
  end
  mdm_do(win, id, 1)
endfn

; ---------------------------------------------------------------- keys
fn mdm_abs v:i64 -> i64
  ret imax(v, 0 - v)
endfn
; how far control o lies from control a in direction c (200 left, 201 right, 202 up, 203 down), -1 when it does not lie that way at all
fn mdm_gap a:i64 o:i64 c:i64 -> i64
  f = static MDM_FO
  ax = f.u64[a + 1]
  ay = f.u64[a + 2]
  aw = f.u64[a + 3]
  ah = f.u64[a + 4]
  bx = f.u64[o + 1]
  by = f.u64[o + 2]
  bw = f.u64[o + 3]
  bh = f.u64[o + 4]
  if c >= 202
    ; up and down as left and right, turned
    t = ax
    ax = ay
    ay = t
    t = aw
    aw = ah
    ah = t
    t = bx
    bx = by
    by = t
    t = bw
    bw = bh
    bh = t
  end
  d = 0
  if c & 1 == 0
    d = ax - (bx + bw)
  else
    d = bx - (ax + aw)
  end
  if d < 0 - 14
    ret 0 - 1
  end
  ; beside the way: nothing while the two overlap
  e = imax(by - (ay + ah), ay - (by + bh))
  if e < 0
    e = 0
  end
  if c < 202
    if e > 0
      ; left and right stay in the row
      ret 0 - 1
    end
  else
    ; up and down go to the nearest row, and there to what is nearest: no row is passed over
    ret imax(d, 0) / 24 * 8192 + e * 2 + mdm_abs(ay * 2 + ah - by * 2 - bh) / 4
  end
  ret imax(d, 0) * 4 + e * 8 + mdm_abs(ay * 2 + ah - by * 2 - bh) / 4
endfn
fn mdm_near win:i64 c:i64 -> i64
  f = static MDM_FO
  n = f.u64[0]
  cur = as_get(win, MDM_FOC)
  a = 0 - 1
  for i 0 n
    if f.u64[1 + i * 5] == cur
      a = 1 + i * 5
    end
  end
  if a < 0
    ret 0 - 1
  end
  best = 0
  bd = 1 << 40
  for i 0 n
    o = 1 + i * 5
    if o != a
      d = mdm_gap(a, o, c)
      if d >= 0
        if d < bd
          bd = d
          best = f.u64[o]
        end
      end
    end
  end
  ret best
endfn
fn mdm_has_list win:i64 -> i64
  p = as_get(win, MDM_PAGE)
  if p == MDM_P_HOME
    ret 0
  end
  if p == MDM_P_SET
    ret 0
  end
  if p == MDM_P_NOW
    ret 0
  end
  if p == MDM_P_FILM
    ret 0
  end
  if p == MDM_P_WATCH
    ret 0
  end
  ret 1
endfn
; the list on by d rows, as far as there are any; 1 when it moved
fn mdm_scroll win:i64 d:i64 -> i64
  if mdm_has_list(win) == 0
    ret 0
  end
  cols = imax(as_get(win, MDM_COLS), 1)
  all = (as_get(win, MDM_LN) + cols - 1) / cols
  top = as_get(win, MDM_TOP)
  new = clamp(top + d, 0, imax(all - as_get(win, MDM_ROWS), 0))
  if new == top
    ret 0
  end
  as_set(win, MDM_TOP, new)
  mdm_beat(win)
  ret 1
endfn
; 1 when a control is a line of the list on this page
fn mdm_listed win:i64 id:i64 -> i64
  if id < 100
    ret 0
  end
  if mdm_has_list(win) == 0
    ret 0
  end
  if as_get(win, MDM_TOP) * imax(as_get(win, MDM_COLS), 1) + id - 100 < as_get(win, MDM_LN)
    ret 1
  end
  ret 0
endfn
; the arrow keys inside a list, by its numbers: a line that is still on its way in is no less there. 0 when the way leads out of it
fn mdm_walk win:i64 c:i64 v:i64 -> i64
  cols = imax(as_get(win, MDM_COLS), 1)
  top = as_get(win, MDM_TOP)
  at = top * cols + v
  n = as_get(win, MDM_LN)
  to = at
  if c == 200
    if v % cols != 0
      to = at - 1
    end
  end
  if c == 201
    if v % cols < cols - 1
      to = imin(at + 1, n - 1)
    end
  end
  if c == 202
    if at >= cols
      to = at - cols
    end
  end
  if c == 203
    ; from above a last row that is not full: to its end
    if at / cols < (n - 1) / cols
      to = imin(at + cols, n - 1)
    end
  end
  if to == at
    ret 0
  end
  if to < top * cols
    ok = mdm_scroll(win, 0 - 1)
  end
  if to / cols >= top + as_get(win, MDM_ROWS)
    ok = mdm_scroll(win, 1)
  end
  as_set(win, MDM_FOC, 100 + to - as_get(win, MDM_TOP) * cols)
  mdm_beat(win)
  ret 1
endfn
fn mdm_move win:i64 c:i64
  cur = as_get(win, MDM_FOC)
  if cur == 300
    ; on the bars left and right move what they show
    if c < 202
      d = 10000
      if c == 200
        d = 0 - 10000
      end
      if as_get(win, MDM_PAGE) == MDM_P_WATCH
        mdm_jump(win, d)
      else
        mdm_song_seek(win, imax(mdm_song_at(win) + d, 0))
      end
      ret
    end
  end
  if cur == 301
    if c < 202
      mdm_loud(win, c * 10 - 2005)
      ret
    end
  end
  if mdm_listed(win, cur) != 0
    if mdm_walk(win, c, cur - 100) != 0
      ret
    end
  end
  b = mdm_near(win, c)
  if b < 0
    ; not on the screen: gone, or a line of the list that is still on its way in
    if mdm_listed(win, cur) == 0
      as_set(win, MDM_FOC, 0)
    end
  end
  if b > 0
    as_set(win, MDM_FOC, b)
  end
  mdm_beat(win)
endfn
fn mdm_loud win:i64 d:i64
  flm_vol(win, as_get(win, FLM_VOL) + d)
  mdm_keep(win)
  mdm_beat(win)
endfn

; one page on or back along the bar
fn mdm_turn win:i64 d:i64
  p = as_get(win, MDM_PAGE)
  if p > MDM_P_SET
    p = mdm_root(win)
  end
  mdm_to(win, (p + d + 5) % 5)
endfn

fn mdm_key win:i64 c:i64 mods:i64
  up = mdm_controls(win)
  mdm_awake(win)
  ; Enter is 10 from a keyboard and 13 from the simulator's script
  if c == 10
    c = 13
  end
  if as_get(win, MDM_TYPE) != 0
    if mdm_key_find(win, c) != 0
      ret
    end
  end
  if c == 27
    mdm_back(win)
    ret
  end
  ; the wheel
  if c == 212
    mdm_wheel(win, 0 - imax(mods, 1))
    ret
  end
  if c == 213
    mdm_wheel(win, imax(mods, 1))
    ret
  end
  p = as_get(win, MDM_PAGE)
  if p == MDM_P_WATCH
    mdm_key_film(win, c, up)
    ret
  end
  if c == MDM_KL
    if p == MDM_P_NOW
      mdm_song_step(win, 0 - 1, 0)
    else
      mdm_turn(win, 0 - 1)
    end
    ret
  end
  if c == MDM_KR
    if p == MDM_P_NOW
      mdm_song_step(win, 1, 0)
    else
      mdm_turn(win, 1)
    end
    ret
  end
  if c == 9
    if (mods & 8) != 0
      mdm_turn(win, 0 - 1)
    else
      mdm_turn(win, 1)
    end
    ret
  end
  if c == MDM_KY
    mdm_find(win)
    ret
  end
  if c >= 200
    if c <= 203
      mdm_move(win, c)
      ret
    end
  end
  foc = as_get(win, MDM_FOC)
  if c == 13
    if (mods & 8) != 0
      c = MDM_KX
    else
      mdm_do(win, foc, 1)
      ret
    end
  end
  if c == 32
    if as_get(win, MDM_SST) != 0
      mdm_song_rest(win)
      ret
    end
    c = MDM_KX
  end
  if c == MDM_KX
    if p == MDM_P_NOW
      mdm_love(win, mdm_k(as_get(win, MDM_SINO) - 1))
    else
      mdm_do(win, foc, 2)
    end
    ret
  end
  ; letters begin a search
  if mods & 7 == 0
    if c > 32
      if c < 127
        if p != MDM_P_NOW
          mdm_find(win)
          ok = mdm_key_find(win, c)
        end
      end
    end
  end
endfn
; a key while the search has them; 1 when it was for the search
fn mdm_key_find win:i64 c:i64 -> i64
  if c == 27
    as_set(win, MDM_TYPE, 0)
    if as_get(win, MDM_QN) == 0
      mdm_back(win)
    else
      as_set(win, MDM_FOC, 0)
    end
    mdm_beat(win)
    ret 1
  end
  if c == 13
    as_set(win, MDM_TYPE, 0)
    as_set(win, MDM_FOC, 0)
    mdm_beat(win)
    ret 1
  end
  if c == 202
    ret 1
  end
  if c == 203
    as_set(win, MDM_TYPE, 0)
    as_set(win, MDM_FOC, 0)
    mdm_beat(win)
    ret 1
  end
  if c >= MDM_KX
    as_set(win, MDM_TYPE, 0)
    ret 0
  end
  if c == 212
    ret 0
  end
  if c == 213
    ret 0
  end
  if c == 9
    as_set(win, MDM_TYPE, 0)
    ret 0
  end
  q = static MDM_SE
  n = as_get(win, MDM_QN)
  as_set(win, MDM_QN, ln_edit(q, n, 40, c))
  as_set(win, MDM_TOP, 0)
  mdm_fill(win)
  ret 1
endfn
; a key while a film plays; up: its controls were on the screen
fn mdm_key_film win:i64 c:i64 up:i64
  foc = as_get(win, MDM_FOC)
  if c == 32
    mdm_do_film(win, 52)
    ret
  end
  if c == MDM_KX
    mdm_menu(win)
    ret
  end
  if c == MDM_KL
    mdm_film_on(win, 0 - 1)
    ret
  end
  if c == MDM_KR
    mdm_film_on(win, 1)
    ret
  end
  if c == 43
    mdm_loud(win, 5)
    ret
  end
  if c == 61
    mdm_loud(win, 5)
    ret
  end
  if c == 45
    mdm_loud(win, 0 - 5)
    ret
  end
  if mn_low(c) == 109
    ; m
    mdm_menu(win)
    ret
  end
  if mn_low(c) == 115
    ; s
    mdm_do_film(win, 55)
    ret
  end
  if as_get(win, MDM_NEXT) != 0
    if c == 13
      if foc < 57
        mdm_film_on(win, 1)
        ret
      end
    end
  end
  if up == 0
    ; the picture alone: left and right go ten seconds, the others only bring the controls
    as_set(win, MDM_FOC, 52)
    if c == 200
      mdm_jump(win, 0 - 10000)
    end
    if c == 201
      mdm_jump(win, 10000)
    end
    if c == 13
      mdm_do_film(win, 52)
    end
    mdm_beat(win)
    ret
  end
  if c == 13
    mdm_do(win, foc, 1)
    ret
  end
  if c >= 200
    if c <= 203
      if as_get(win, MDM_MENU) != 0
        mdm_move_menu(win, c)
      else
        mdm_move(win, c)
      end
    end
  end
endfn
; in the quick menu up and down, and the chapters go past
fn mdm_move_menu win:i64 c:i64
  foc = as_get(win, MDM_FOC)
  n = as_get(win, MDM_CHN)
  see = imin(n, 7)
  from = as_get(win, MDM_BARN) - 1
  d = 0
  if c == 202
    d = 0 - 1
  end
  if c == 203
    d = 1
  end
  if d == 0
    ret
  end
  at = foc - 80
  if foc >= 90
    at = 3 + foc - 90
  end
  at += d
  if at < 0
    at = 0
  end
  if at == 2
    if d < 0
      if from > 0
        as_set(win, MDM_BARN, from)
        at = 3
      end
    end
  end
  if at >= 3 + see
    at = 2 + see
    if n > 0
      if from + see < n
        as_set(win, MDM_BARN, from + 2)
      end
    end
  end
  if at < 3
    as_set(win, MDM_FOC, 80 + at)
  else
    as_set(win, MDM_FOC, 87 + at)
  end
  mdm_beat(win)
endfn
fn mdm_wheel win:i64 d:i64
  p = as_get(win, MDM_PAGE)
  if p == MDM_P_WATCH
    mdm_loud(win, 0 - d * 5)
    ret
  end
  if p == MDM_P_NOW
    mdm_loud(win, 0 - d * 5)
    ret
  end
  ok = mdm_scroll(win, d)
endfn

; ---------------------------------------------------------------- what the user chose: Documents/Media/settings.txt, five numbers
fn mdm_prefs win:i64
  as_set(win, FLM_VOL, 80)
  as_set(win, MDM_SUBS, 1)
  f = ml_own(6, 0)
  if f == 0
    ret
  end
  b = static MDM_TX
  n = afs_size(f)
  if n < 5
    ret
  end
  s = slice b 0 64
  n = afs_read(f, 0, s, imin(n, 64))
  v = 0
  k = 0
  for i 0 n
    c = b[i]
    if c >= 48
      if c <= 57
        v = imin(v * 10 + c - 48, 1000)
      end
    else
      mdm_pref(win, k, v)
      k += 1
      v = 0
    end
  end
endfn
fn mdm_pref win:i64 k:i64 v:i64
  if k == 0
    as_set(win, MDM_LIGHT, imin(v, 1))
  end
  if k == 1
    as_set(win, MDM_SUBS, imin(v, 1))
  end
  if k == 2
    as_set(win, FLM_VOL, imin(v, 100))
  end
  if k == 3
    as_set(win, MDM_SHUF, imin(v, 1))
  end
  if k == 4
    as_set(win, MDM_REP, imin(v, 2))
  end
endfn
; written down a second after the last change: a bar that is pulled changes many times
fn mdm_keep win:i64
  as_set(win, MDM_TOLD, 1 + gget(G_TICK))
endfn
fn mdm_keep_now win:i64
  as_set(win, MDM_TOLD, 0)
  f = ml_own(6, 1)
  if f == 0
    ret
  end
  n = 0
  for k 0 5
    v = as_get(win, MDM_LIGHT)
    if k == 1
      v = as_get(win, MDM_SUBS)
    end
    if k == 2
      v = as_get(win, FLM_VOL)
    end
    if k == 3
      v = as_get(win, MDM_SHUF)
    end
    if k == 4
      v = as_get(win, MDM_REP)
    end
    n = mdm_int(n, v)
    n = mdm_chr(n, 10)
  end
  b = static MDM_TX
  s = slice b 0 n
  ok = afs_put(f, s, n)
endfn

; ---------------------------------------------------------------- the window's life
fn mdm_init win:i64
  for i 0 126
    as_set(win, i, 0)
  end
  b = static MDM_BS
  for i 0 64
    b.u64[i] = 0
  end
  mdm_covers_gone()
  mdm_prefs(win)
  as_set(win, MDM_SHOW, gget(G_TICK))
  ml_start()
  mdm_fill(win)
endfn

; the window goes: how far everything was is written down, and the sound ends
fn mdm_leave win:i64
  mdm_film_end(win)
  mdm_song_end(win)
  if as_get(win, MDM_TOLD) != 0
    mdm_keep_now(win)
  end
  ml_save()
  mdm_covers_gone()
  if as_get(win, MDM_SHOT) != 0
    pix_free(as_get(win, MDM_SHOT))
    as_set(win, MDM_SHOT, 0)
  end
endfn

fn mdm_tick win:i64
  t = gget(G_TICK)
  a = as_get(win, MDM_AGE) + 1
  as_set(win, MDM_AGE, a)
  if a % 8 == 0
    ; another mode in front: a song goes on, a film waits
    if mds_info(399) != 2
      if as_get(win, FLM_ST) == 1
        flm_toggle(win)
        mdm_film_note(win, 1)
        as_set(win, MDM_SHOW, t)
      end
      as_set(win, MDM_AWAY, 1)
    else
      if as_get(win, MDM_AWAY) != 0
        ; back from elsewhere, where files may have come or gone
        as_set(win, MDM_AWAY, 0)
        ml_again()
      end
    end
  end
  if a % 30 == 1
    as_set(win, MDM_PADS, mds_info(0))
  end
  if as_get(win, MDM_TOLD) != 0
    if t - as_get(win, MDM_TOLD) > 30
      mdm_keep_now(win)
    end
  end
  ; the library, a little at a time, and not while a picture of a film is due
  busy = 0
  if as_get(win, FLM_ST) != 1
    busy = ml_step()
  end
  if ml_get(ML_STAMP) != as_get(win, MDM_LSTAMP)
    mdm_fill(win)
  end
  mdm_song_turn(win)
  mdm_film_turn(win)
  mdm_sleep_turn(win)
  mdm_cover_work(win)
  p = as_get(win, MDM_PAGE)
  ; the pointer brings the controls back
  x = gget(G_MX)
  y = gget(G_MY)
  if x != as_get(win, MDM_MX)
    mdm_awake(win)
  end
  if y != as_get(win, MDM_MY)
    mdm_awake(win)
  end
  as_set(win, MDM_MX, x)
  as_set(win, MDM_MY, y)
  if p == MDM_P_NOW
    if as_get(win, MDM_SST) == 1
      if t - as_get(win, MDM_SHOW) > 1800
        if as_get(win, MDM_QUIET) == 0
          as_set(win, MDM_QUIET, 1)
          mdm_beat(win)
        end
      end
    end
  end
  ; over a film that nobody touches the corner is empty too
  bare = 0
  if p == MDM_P_WATCH
    bare = 1 - mdm_controls(win)
  end
  if bare != as_get(win, MDM_BARE)
    as_set(win, MDM_BARE, bare)
    mds_bare(bare)
  end
  s = mdm_song_at(win) / 1000 + as_get(win, FLM_POS) / 1000 * 8192 + mdm_controls(win)
  if s != as_get(win, MDM_SEC)
    as_set(win, MDM_SEC, s)
    mdm_beat(win)
  end
endfn
