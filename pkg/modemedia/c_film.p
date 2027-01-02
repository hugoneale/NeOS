; pkg/modemedia, c_film.p: the film that plays: where it begins, the words written for it, what comes after it, and when to stop.
fn mdm_film_note win:i64 now:i64
  k = mdm_k(as_get(win, FLM_INO) - 1)
  if k < 0
    ret
  end
  ml_note(k, as_get(win, FLM_POS), as_get(win, FLM_MS))
  if now != 0
    ml_save()
  end
endfn

fn mdm_film_end win:i64
  if as_get(win, FLM_ST) == 0
    ret
  end
  mdm_film_note(win, 1)
  flm_close(win)
  as_set(win, MDM_NEXT, 0)
  mdm_beat(win)
endfn

; the film in file ino plays: from where it was left (how 0) or from the start (1). 1 when it does
fn mdm_film win:i64 ino:i64 how:i64 -> i64
  mdm_film_end(win)
  mdm_song_end(win)
  as_set(win, MDM_NEXT, 0)
  as_set(win, MDM_SN, 0)
  as_set(win, MDM_SC, 0)
  mdm_beat(win)
  ok = flm_play(win, ino)
  if ok == 0
    as_set(win, MDM_ERR, 1)
    ret 0
  end
  as_set(win, MDM_ERR, 0)
  k = mdm_k(ino)
  if k >= 0
    if how == 0
      at = ml_far(k, MW_POS)
      if at > 0
        ; a little before, to find into it again
        flm_seek(win, imax(at - 3000, 0))
      end
    end
  end
  mdm_subs(win, ino)
  as_set(win, MDM_NOTE, gget(G_TICK))
  as_set(win, MDM_SHOW, gget(G_TICK))
  ret 1
endfn

; ---------------------------------------------------------------- written words
; the file with the words of film ino: in its folder, named like it ("Film.srt"), or with a language behind ("Film.en.srt"); 0 none
fn mdm_subfile ino:i64 -> i64
  l = static MDM_IT
  b = static MDM_TX
  n = vfs_name(ino, b)
  e = n
  for i 1 n
    if b[i] == 46
      e = i
    end
  end
  c = 512
  d = vfs_parent(ino)
  many = imin(vfs_list(d, l), 256)
  hit = 0
  len1 = 1000
  for i 0 many
    f = l.u64[i]
    t = slice b c 256
    m = vfs_name(f, t)
    if m > e + 3
      ext = (mn_low(b[c + m - 3]) << 16) | (mn_low(b[c + m - 2]) << 8) | mn_low(b[c + m - 1])
      good = 0
      if ext == 0x737274
        good = 1
      end
      if ext == 0x767474
        good = 1
      end
      for j 0 e
        if mn_low(b[j]) != mn_low(b[c + j])
          good = 0
        end
      end
      if b[c + e] != 46
        good = 0
      end
      ; the shortest name: the one without a language
      if good == 1
        if m < len1
          hit = f
          len1 = m
        end
      end
    end
  end
  ret hit
endfn

fn mdm_subs win:i64 ino:i64
  f = mdm_subfile(ino)
  if f == 0
    ret
  end
  ml_set(ML_INO, f)
  as_set(win, MDM_SN, sb_read(afs_size(f)))
endfn

; ---------------------------------------------------------------- once a turn
fn mdm_film_turn win:i64
  if flm_turn(win) == 0
    ret
  end
  t = gget(G_TICK)
  st = as_get(win, FLM_ST)
  c = 0
  if as_get(win, MDM_SN) > 0
    if as_get(win, MDM_SUBS) != 0
      c = sb_at(as_get(win, FLM_POS)) + 1
    end
  end
  if c != as_get(win, MDM_SC)
    as_set(win, MDM_SC, c)
    mdm_beat(win)
  end
  if st == 1
    if t - as_get(win, MDM_NOTE) > 150
      as_set(win, MDM_NOTE, t)
      mdm_film_note(win, 0)
    end
  end
  if st == 3
    if as_get(win, MDM_NEXT) == 0
      ; the end: what comes next
      k = mdm_k(as_get(win, FLM_INO) - 1)
      mdm_film_note(win, 1)
      n = 0 - 1
      if k >= 0
        if ml_i(k, MI_KIND) == MLK_EPISODE
          n = ml_next(k, 1)
        end
      end
      if as_get(win, MDM_SLEEP) == 1
        as_set(win, MDM_SLEEP, 0)
        n = 0 - 1
      end
      if n < 0
        mdm_back(win)
        ret
      end
      as_set(win, MDM_NEXT, t + 300)
      mdm_beat(win)
    else
      if t >= as_get(win, MDM_NEXT)
        mdm_film_on(win, 1)
      end
    end
  end
endfn

; the episode after this one (1) or before it (-1)
fn mdm_film_on win:i64 dir:i64
  k = mdm_k(as_get(win, FLM_INO) - 1)
  if k < 0
    ret
  end
  n = ml_next(k, dir)
  if n < 0
    ret
  end
  ino = ml_i(n, MI_INO)
  how = 0
  if ml_far(n, MW_TIMES) > 0
    how = 1
  end
  if mdm_film(win, ino, how) == 0
    mdm_back(win)
  end
endfn

; the time to stop has come
fn mdm_sleep_turn win:i64
  s = as_get(win, MDM_SLEEP)
  if s < 2
    ret
  end
  if gget(G_TICK) < as_get(win, MDM_SLAT)
    ret
  end
  as_set(win, MDM_SLEEP, 0)
  if as_get(win, FLM_ST) == 1
    flm_toggle(win)
    mdm_film_note(win, 1)
  end
  if as_get(win, MDM_SST) == 1
    mdm_song_rest(win)
  end
  mdm_beat(win)
endfn
; off, at the end, 15, 30, 60 minutes
fn mdm_sleep_set win:i64
  s = as_get(win, MDM_SLEEP)
  n = 0
  if s == 0
    n = 1
  end
  if s == 1
    n = 15
  end
  if s == 15
    n = 30
  end
  if s == 30
    n = 60
  end
  as_set(win, MDM_SLEEP, n)
  as_set(win, MDM_SLAT, gget(G_TICK) + n * 1800)
  mdm_beat(win)
endfn
