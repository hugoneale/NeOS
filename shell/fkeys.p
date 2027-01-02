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
  kl_use(ss_get(S_KBD))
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

; ---------------------------------------------------------------- keyboard layouts
; boot/keys.py says what is printed on the keys of each layout, boot/hw.p which key was pressed (KLS). Everything before the desktop,
; the unlocking of the drive above all, reads the keys as an American keyboard: nobody has said otherwise yet. So that a password
; opens the same lock everywhere, NeOS's own passwords are kept as the keys they are typed with, by their American letters (kl_canon): a
; new layout locks nobody out. docs/KEYS.md
const KL_DEAD 0x8000

; the layout in use from now on
fn kl_use i
  s = static KLS
  if i u>= KL_N
    i = 0
  end
  if s.u64[4] == i
    ret
  end
  if s.u64[7] == 0
    s.u64[7] = 1
    kld_fill()
    klc_fill()
  end
  t = static KLTAB
  d = static KLD
  for k 0 512
    t.u16[k] = 0
  end
  w = kl_where(i)
  a = w & 0xffff
  n = w >> 16
  for k 0 n
    e = d.u32[a + k] & 0xffffffff
    at = ((e >> 8) & 3) * 128 + (e & 127)
    t.u16[at] = e >> 16
  end
  for k 1 4
    s.u64[k] = 0
  end
  s.u64[5] = 0
  s.u64[6] = 0
  s.u64[4] = i
endfn

; a letter as a key for the desktop: those of ASCII as they are, the others as apps/line.p wants them
fn kl_ch v -> i64
  if v u>= 128
    ret LN_CHAR | v
  end
  ret v
endfn

; the letter with this accent on it, 0 when there is none
fn kl_comp acc v -> i64
  t = static KLC
  want = (acc << 8) | v
  for i 0 KL_NC
    e = t.u32[i] & 0xffffffff
    if e >> 16 == want
      ret e & 0xffff
    end
  end
  ret 0
endfn

; the letter that was held back behind an accent that fits on nothing, 0 for none: it comes before the next key
fn kl_next -> i64
  s = static KLS
  c = s.u64[6]
  s.u64[6] = 0
  ret c
endfn

; what boot/hw.p made of a key, c, as the layout in use has it. 0: nothing yet, an accent waits for its letter
fn kl_key c -> i64
  s = static KLS
  sc = s.u64[0]
  s.u64[0] = 0
  if sc == 0
    if c != 0
      ; an arrow, Enter, Escape: the accent is forgotten
      s.u64[5] = 0
    end
    ret c
  end
  if s.u64[4] == 0
    ret c
  end
  sc -= 1
  t = static KLTAB
  lv = 0
  if s.u64[1] != 0
    lv = 128
  end
  v = 0
  if s.u64[2] != 0
    v = t.u16[lv + 256 + sc]
  end
  if v == 0
    v = t.u16[lv + sc]
  end
  if v == 0
    ret c
  end
  if s.u64[3] != 0
    ; a shortcut goes by the letter on the key. Where the digits need Shift, and where the letter is none of ASCII, by the American one
    if v u>= 128
      ret c
    end
    if c - 48 u< 10
      ret c
    end
    ret v
  end
  acc = s.u64[5]
  s.u64[5] = 0
  if v u>= KL_DEAD
    v = v & 0x7fff
    if acc != 0
      ret kl_ch(acc)
    end
    s.u64[5] = v
    ret 0
  end
  if acc != 0
    if v == 32
      ret kl_ch(acc)
    end
    w = kl_comp(acc, v)
    if w != 0
      ; not when the letter has a key of its own: one way only to type each (docs/KEYS.md)
      if kl_back(w) == 0
        ret kl_ch(w)
      end
    end
    s.u64[6] = kl_ch(v)
    ret kl_ch(acc)
  end
  ret kl_ch(v)
endfn

; the American letter on the key that gives v (with KL_DEAD: that waits with this accent), 0 when no key does
fn kl_back v -> i64
  t = static KLTAB
  for i 0 512
    if t.u16[i] == v
      a = static KMAP
      if (i & 128) != 0
        a = static KMAPS
      end
      ret a[i & 127]
    end
  end
  ret 0
endfn

static KLOUT 256
; a typed password, n bytes of UTF-8 (128 at most), as the keys it was typed with; in place, -> how many
fn kl_canon b:buf n -> i64
  s = static KLS
  if s.u64[4] == 0
    ret n
  end
  n = imin(n, 128)
  w = static KLOUT
  i = 0
  o = 0
  while i < n
    v = b[i]
    i += 1
    if v u>= 0xc0
      if i < n
        if v u< 0xe0
          v = ((v & 31) << 6) | (b[i] & 63)
          i += 1
        else
          if i + 1 < n
            v = ((v & 15) << 12) | ((b[i] & 63) << 6) | (b[i + 1] & 63)
          end
          i += 2
        end
      end
    end
    k = kl_back(v)
    if k != 0
      w[o] = k
      o += 1
    else
      ; two keys made it: an accent and its letter, or the accent and the space bar
      t = static KLC
      p = v
      q = 32
      for j 0 KL_NC
        e = t.u32[j] & 0xffffffff
        if (e & 0xffff) == v
          if kl_back((e >> 24) | KL_DEAD) != 0
            p = e >> 24
            q = (e >> 16) & 255
            break
          end
        end
      end
      k = kl_back(p | KL_DEAD)
      if k != 0
        w[o] = k
        w[o + 1] = kl_back(q)
        o += 2
      else
        w[o] = v
        o += 1
      end
    end
  end
  o = imin(o, len(b))
  for j 0 o
    b[j] = w[j]
  end
  for j o n
    b[j] = 0
  end
  for j 0 o
    w[j] = 0
  end
  ret o
endfn
