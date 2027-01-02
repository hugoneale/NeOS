; pkg/modemedia, b_song.p: the songs that play, one after the other, and what goes on with them while other pages are open. The decoders
; hold one file: a film ends the song, and a song the film. MDM_QU holds the files of the songs to play.
fn mdm_song_end win:i64
  if as_get(win, MDM_SST) == 0
    ret
  end
  mdm_song_note(win, 1)
  if md_mine(win) != 0
    md_out_close()
  end
  as_set(win, MDM_SST, 0)
  as_set(win, MDM_SINO, 0)
  mdm_beat(win)
endfn

; how far the song is, into the library; at once when it ends
fn mdm_song_note win:i64 now:i64
  k = mdm_k(as_get(win, MDM_SINO) - 1)
  if k < 0
    ret
  end
  rate = imax(as_get(win, MDM_SRATE), 1)
  ml_note(k, as_get(win, MDM_SPOS) * 1000 / rate, as_get(win, MDM_STOT) * 1000 / rate)
  if now != 0
    ml_save()
  end
endfn

; song i of MDM_QU plays; 1 when it does
fn mdm_song win:i64 i:i64 -> i64
  q = static MDM_QU
  if i < 0
    ret 0
  end
  if i >= as_get(win, MDM_SQN)
    ret 0
  end
  if as_get(win, FLM_ST) != 0
    mdm_film_end(win)
  end
  mdm_song_note(win, 0)
  ino = q.u32[i]
  md_out_close()
  md_src(win, ino, 0)
  as_set(win, MDM_SQ, i)
  mdm_beat(win)
  if snd_open(md_size()) == 0
    as_set(win, MDM_SST, 0)
    as_set(win, MDM_SINO, 0)
    as_set(win, MDM_ERR, 1)
    ret 0
  end
  md_out_vol(as_get(win, FLM_VOL))
  live = md_out_open(sn_get(SN_RATE), sn_get(SN_CHN))
  as_set(win, MDM_SST, 1)
  as_set(win, MDM_SINO, ino + 1)
  as_set(win, MDM_SRATE, imax(sn_get(SN_RATE), 1))
  as_set(win, MDM_STOT, sn_get(SN_TOTAL))
  as_set(win, MDM_SLIVE, live)
  as_set(win, MDM_SBASE, 0)
  as_set(win, MDM_SHAVE, 0)
  as_set(win, MDM_SOFF, 0)
  as_set(win, MDM_SEOF, 0)
  as_set(win, MDM_SPOS, 0)
  as_set(win, MDM_ERR, 0)
  as_set(win, MDM_NOTE, gget(G_TICK))
  ret 1
endfn

fn mdm_song_seek win:i64 ms:i64
  if as_get(win, MDM_SST) == 0
    ret
  end
  if md_mine(win) == 0
    ret
  end
  tot = as_get(win, MDM_STOT)
  if tot == 0
    ret
  end
  at = snd_seek(clamp(ms * as_get(win, MDM_SRATE) / 1000, 0, imax(tot - 1, 0)))
  md_out_flush()
  as_set(win, MDM_SBASE, at)
  as_set(win, MDM_SPOS, at)
  as_set(win, MDM_SHAVE, 0)
  as_set(win, MDM_SOFF, 0)
  as_set(win, MDM_SEOF, 0)
  mdm_beat(win)
endfn

; where the song is, and how long it lasts, in ms
fn mdm_song_at win:i64 -> i64
  ret as_get(win, MDM_SPOS) * 1000 / imax(as_get(win, MDM_SRATE), 1)
endfn
fn mdm_song_ms win:i64 -> i64
  ret as_get(win, MDM_STOT) * 1000 / imax(as_get(win, MDM_SRATE), 1)
endfn

fn mdm_song_rest win:i64
  st = as_get(win, MDM_SST)
  if st == 1
    md_out_pause(1)
    as_set(win, MDM_SST, 2)
    mdm_song_note(win, 1)
  end
  if st == 2
    md_out_pause(0)
    as_set(win, MDM_SST, 1)
  end
  mdm_beat(win)
endfn

; the one after this (dir 1) or before it (-1). auto: it ended by itself
fn mdm_song_step win:i64 dir:i64 auto:i64
  n = as_get(win, MDM_SQN)
  if n == 0
    mdm_song_end(win)
    ret
  end
  if auto == 0
    if dir < 0
      ; back goes to the start first, when it is further than three seconds
      if mdm_song_at(win) > 3000
        mdm_song_seek(win, 0)
        ret
      end
    end
  end
  i = as_get(win, MDM_SQ) + dir
  if auto != 0
    if as_get(win, MDM_REP) == 2
      i -= dir
    end
  end
  if i >= n
    if auto != 0
      if as_get(win, MDM_REP) == 0
        mdm_song_end(win)
        ret
      end
    end
    i = 0
  end
  if i < 0
    i = n - 1
  end
  ; one that cannot be played is passed over, but not for ever
  for turn 0 20
    if mdm_song(win, i) != 0
      ret
    end
    i += dir
    if i >= n
      ret
    end
    if i < 0
      ret
    end
  end
endfn

; what is still to come in any order: each one goes to a place picked among those after it
fn mdm_shuffle win:i64
  q = static MDM_QU
  n = as_get(win, MDM_SQN)
  r = as_get(win, MDM_RND) + gget(G_TICK)
  from = as_get(win, MDM_SQ) + 1
  for i from n
    r = (r * 1103515245 + 12345) & 0x7fffffff
    j = i + (r >> 8) % (n - i)
    t = q.u32[i]
    q.u32[i] = q.u32[j]
    q.u32[j] = t
  end
  as_set(win, MDM_RND, r)
endfn

; the songs of a group of the library become the ones to play, from the one in file `ino` on
fn mdm_album win:i64 g:i64 ino:i64
  q = static MDM_QU
  n = ml_g(g, MG_COUNT)
  f = ml_g(g, MG_FIRST)
  at = 0
  n = imin(n, 4096)
  for i 0 n
    q.u32[i] = ml_i(ml_x(f + i), MI_INO)
    if q.u32[i] == ino
      at = i
    end
  end
  mdm_queue(win, n, at)
endfn
; MDM_QU holds n songs: begin with the one at `at`
fn mdm_queue win:i64 n:i64 at:i64
  as_set(win, MDM_SQN, n)
  as_set(win, MDM_SQ, at)
  if as_get(win, MDM_SHUF) != 0
    q = static MDM_QU
    t = q.u32[0]
    q.u32[0] = q.u32[at]
    q.u32[at] = t
    as_set(win, MDM_SQ, 0)
    mdm_shuffle(win)
    at = 0
  end
  if mdm_song(win, at) == 0
    mdm_song_step(win, 1, 1)
  end
endfn
; the songs of the list on the screen
fn mdm_listen win:i64 at:i64
  q = static MDM_QU
  l = static MDM_LI
  n = as_get(win, MDM_LN)
  for i 0 n
    q.u32[i] = l.u32[i]
  end
  mdm_queue(win, n, at)
endfn

; once a turn
fn mdm_song_turn win:i64
  st = as_get(win, MDM_SST)
  if st == 0
    ret
  end
  ; in the simulator all windows share the decoders: another one has taken them
  if md_mine(win) == 0
    as_set(win, MDM_SST, 0)
    as_set(win, MDM_SINO, 0)
    mdm_beat(win)
    ret
  end
  md_out_poll()
  as_set(win, MDM_SPOS, as_get(win, MDM_SBASE) + md_out_heard())
  if st != 1
    ret
  end
  if as_get(win, MDM_SEOF) != 0
    if md_out_idle() != 0
      if as_get(win, MDM_SLEEP) == 1
        as_set(win, MDM_SLEEP, 0)
        mdm_song_end(win)
        ret
      end
      mdm_song_step(win, 1, 1)
      ret
    end
  end
  pcm = static SNPCM
  room = md_out_room()
  have = as_get(win, MDM_SHAVE)
  off = as_get(win, MDM_SOFF)
  for turn 0 64
    if room <= 0
      break
    end
    if have == 0
      if as_get(win, MDM_SEOF) != 0
        break
      end
      have = snd_next()
      off = 0
      if have <= 0
        have = 0
        as_set(win, MDM_SEOF, 1)
        break
      end
    end
    k = imin(have, room)
    md_out_write(pcm, off, k)
    off += k
    have -= k
    room -= k
  end
  as_set(win, MDM_SHAVE, have)
  as_set(win, MDM_SOFF, off)
  if gget(G_TICK) - as_get(win, MDM_NOTE) > 300
    as_set(win, MDM_NOTE, gget(G_TICK))
    mdm_song_note(win, 0)
  end
endfn
