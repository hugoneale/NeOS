; The row of keys above the numbers, and the keys with pictures on them: louder, quieter, silence, play, next, brighter. They come from a
; laptop's or a PC's keyboard (boot/hw.p gives them their codes; from a USB keyboard only F1 to F12 come yet) and mean the same
; everywhere, whatever window is in front. Compact P-Type.
;
;   F1 Getting started    F2 rename, in Files    F3 find, in Files, the Browser and the Editor    F5 load again, in the Browser
;   F6 round the controls (shell/input.p)        F11 the window fills the screen, and back
;   Alt+F4 closes. The others are kept for programs that ask for them: what is not used here goes no further, so that no text
;   field takes it for a letter
const K_F2 205
const K_F3 206
const K_F4 207
const K_F1 218
const K_F5 219
const K_F7 220
const K_F9 221
const K_F10 222
const K_F11 223
const K_F12 224
const K_MUTE 225
const K_QUIET 226
const K_LOUD 227
const K_PLAY 228
const K_NEXT 229
const K_PREV 230
const K_STOP 231
const K_DIM 232
const K_BRIGHT 233
; when the volume's panel, opened by a key, is put away again (tick_real), 0 when it is not ours
static FKT 16

; the volume's panel for two seconds, as it opens below the speaker
fn fk_show
  t = static FKT
  m = gget(G_MENU)
  if m != 0
    if m != 10
      ret
    end
    if t.u64[0] == 0
      ; somebody opened it with the pointer: it stays
      ret
    end
  end
  gset(G_MENU, 10)
  t.u64[0] = tick_real() + 60
endfn

fn fk_tick
  t = static FKT
  if t.u64[0] == 0
    ret
  end
  if gget(G_MENU) != 10
    t.u64[0] = 0
    ret
  end
  if tick_real() > t.u64[0]
    gset(G_MENU, 0)
    t.u64[0] = 0
  end
endfn

; a player's key: space, n and p are what Music itself goes by
fn fk_music c
  id = tl_player()
  if id != 0
    apps_key(id, c, 0)
  end
endfn

; 1 when the key was one of these
fn fk_key c mods -> i64
  desk = 0
  if gget(G_STAGE) == ST_DESK
    desk = 1
  end
  if c >= K_MUTE
    if c > K_BRIGHT
      ret 0
    end
    if c == K_MUTE
      set_flip(S_MUTE)
    end
    if (c - K_QUIET) u< 2
      d = 5
      if c == K_QUIET
        d = -5
      end
      ss_put(S_VOL, clamp(ss_get(S_VOL) + d, 0, 100))
      if d > 0
        if ss_get(S_MUTE) != 0
          set_flip(S_MUTE)
        end
      end
    end
    if c <= K_LOUD
      if desk != 0
        fk_show()
      end
    end
    if c == K_PLAY
      fk_music(32)
    end
    if c == K_NEXT
      fk_music(110)
    end
    if c == K_PREV
      fk_music(112)
    end
    if c == K_STOP
      id = tl_player()
      if id != 0
        t = static TSAY
        if t[id * 128] == 1
          fk_music(32)
        end
      end
    end
    if c >= K_DIM
      d = 10
      if c == K_DIM
        d = -10
      end
      ss_put(S_BRIGHT, clamp(ss_get(S_BRIGHT) + d, 20, 100))
    end
    ret 1
  end
  if desk == 0
    if c >= K_F1
      ret 1
    end
    ret 0
  end
  f = gget(G_FOCUS)
  a = 0 - 1
  if f != 0
    a = wget(f, W_APP)
  end
  if gget(G_START) | gget(G_MENU) != 0
    a = 0 - 1
  end
  if c == K_F3
    if mods == 0
      if a == A_FILES
        apps_key(f, 102, 4)
      end
      if a == A_BROWSER
        apps_key(f, 102, 4)
      end
      if a == A_EDIT
        apps_key(f, 102, 4)
      end
      ret 1
    end
  end
  if c < K_F1
    ret 0
  end
  if c == K_F5
    if a == A_BROWSER
      apps_key(f, 114, 4)
    end
  end
  if c == K_F11
    if a >= 0
      if pn_is(a) == 0
        wm_toggle_max(f)
      end
    end
  end
  if c == K_F1
    launch(A_START)
  end
  ret 1
endfn
