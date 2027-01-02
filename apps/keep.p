; apps/keep.p (compact P-Type): what an app without tabs shows is there again when it is opened the next time, and after a restart
; (shell/session.p; docs/TABS.md, "What comes back"). The app has one function, <prefix>_kept(win) in pkg/, that names what it keeps, in a fixed
; order, with the kp_ functions below. It runs when its window is to be kept, and again in a new window to put everything back: each kp_
; function writes in the one case and reads in the other. What an app does only when it is back stands behind kp_back(). Never name a
; password, a key or anything else that is not to be on the drive.
; 0 what goes on: 1 counting, 2 writing, 3 reading; 1 the transfer; 2 how many words so far; 3 how many there are; 4 1: what was read does not
; fit, and the rest stays as it is; 5 1: there was no room for everything, the large things are left out; 6 where the words in KPS begin
static KPV 64
static KPS 3968
static KPN 1032

fn kp k:i64 -> i64
  v = static KPV
  ret v.u64[k]
endfn
fn kp_set k:i64 x:i64
  v = static KPV
  v.u64[k] = x
endfn
; 1 while a window gets back what was kept
fn kp_back -> i64
  if kp(0) == 3
    ret 1
  end
  ret 0
endfn
; what was read makes no sense: nothing more is taken from it
fn kp_bad
  kp_set(4, 1)
endfn
fn kp_isbad -> i64
  ret kp(4)
endfn
; there is nothing in this window worth keeping
fn kp_none
  if kp(0) != 3
    kp_set(4, 1)
  end
endfn
; 1 when there was no room: leave out what is large
fn kp_less -> i64
  ret kp(5)
endfn
; one number: v goes out, or what was kept of it comes back. v itself when there is nothing to come
fn kp_word v:i64 -> i64
  i = kp(2)
  m = kp(0)
  if kp(4) != 0
    ret v
  end
  kp_set(2, i + 1)
  if m == 1
    ret v
  end
  b = static KPS
  o = i % 496
  if m == 2
    b.u64[o] = v
    if o == 495
      kp_send(496)
    end
    ret v
  end
  if i >= kp(3)
    kp_set(4, 1)
    ret v
  end
  if o == 0
    if tk_take(kp(6), kp(1), i * 8, b) < imin((kp(3) - i) * 8, 3968)
      kp_set(4, 1)
      ret v
    end
  end
  ret b.u64[o]
endfn
fn kp_send n:i64
  b = static KPS
  e = n * 8
  s = slice b 0 e
  if tk_give(kp(6), kp(1), (kp(2) - n) * 8, s) == 0
    kp_set(4, 1)
  end
endfn
; the first call of every app: n changes when the app keeps something else than before, and what an older one kept is left alone. 0: stop
fn kp_ver n:i64 -> i64
  if kp_word(0x504b0000 | n) != (0x504b0000 | n)
    kp_set(4, 1)
  end
  if kp(4) != 0
    ret 0
  end
  ret 1
endfn
; n of the window's numbers from a on
fn kp_cells win:i64 a:i64 n:i64
  e = a + n
  for k a e
    as_set(win, k, kp_word(as_get(win, k)))
  end
endfn
; a number from lo to hi: one outside stays as it is now
fn kp_in v:i64 lo:i64 hi:i64 -> i64
  x = kp_word(v)
  if x < lo
    ret v
  end
  if x > hi
    ret v
  end
  ret x
endfn
fn kp_cell win:i64 k:i64 lo:i64 hi:i64
  as_set(win, k, kp_in(as_get(win, k), lo, hi))
endfn
; the first n bytes of b; how many there are now. More than fit make no sense
fn kp_bytes b:buf n:i64 -> i64
  was = n
  n = kp_word(n)
  if n u> len(b)
    kp_bad()
    ret was
  end
  w = n / 8
  for i 0 w
    b.u64[i] = kp_word(b.u64[i])
  end
  r = n - w * 8
  if r != 0
    v = 0
    for i 0 r
      v = v | b[w * 8 + i] << (i * 8)
    end
    v = kp_word(v)
    for i 0 r
      b[w * 8 + i] = (v >> (i * 8)) & 255
    end
  end
  if kp(4) != 0
    ret was
  end
  ret n
endfn
; all n words of b, most of them 0: only those that are not go along
fn kp_sparse b:buf n:i64
  if kp(0) == 3
    i = 0
    loop
      h = kp_word(0 - 1)
      if h == 0 - 1
        ret
      end
      a = h & 0xffffffff
      c = h >> 32
      if a < i
        kp_bad()
        ret
      end
      if a + c > n
        kp_bad()
        ret
      end
      while i < a
        b.u64[i] = 0
        i += 1
      end
      for k 0 c
        b.u64[i] = kp_word(0)
        i += 1
      end
      if a == n
        ret
      end
    end
    ret
  end
  i = 0
  loop
    while i < n
      if b.u64[i] != 0
        break
      end
      i += 1
    end
    e = i
    while e < n
      if b.u64[e] == 0
        break
      end
      e += 1
    end
    h = kp_word(i | (e - i) << 32)
    if i == n
      ret
    end
    while i < e
      h = kp_word(b.u64[i])
      i += 1
    end
  end
endfn
; a file or a folder, which has another number after a restart: it is kept as its path. 0 when it is not there any more
fn kp_file ino:i64 -> i64
  b = static KPN
  n = 0
  if kp(0) != 3
    if ino > 0
      if vfs_kind(ino) != 0
        s = slice b 0 1024
        n = vfs_path(ino, s)
      end
    end
  end
  s = slice b 0 1024
  n = kp_bytes(s, n)
  if kp(0) != 3
    ret ino
  end
  if kp(4) != 0
    ret 0
  end
  if n == 0
    ret 0
  end
  s = slice b 0 n
  ret afs_resolve(1, s)
endfn

; the desktop wants it (the numbers are those of apps/tabs.p): 10 hand over, 5 take
fn kp_ev win:i64 op:i64 s:i64 t:i64
  kp_set(1, t)
  kp_set(5, 0)
  kp_set(6, win)
  if op == 5
    kp_set(0, 3)
    kp_set(2, 0)
    kp_set(4, 0)
    kp_set(3, tk_size(win, t) / 8)
    if kp(3) > 0
      kp_app(win)
    end
    tk_took(win, t)
  end
  if op == 10
    loop
      kp_set(0, 1)
      kp_set(2, 0)
      kp_set(4, 0)
      kp_app(win)
      if kp(4) != 0
        tk_given(win, t, 0)
        break
      end
      n = kp(2)
      if tk_room(win, t, n * 8) != 0
        kp_set(0, 2)
        kp_set(2, 0)
        kp_app(win)
        r = kp(2) % 496
        if r != 0
          kp_send(r)
        end
        if kp(4) != 0
          n = 0
        end
        if kp(2) != n
          n = 0
        end
        tk_given(win, t, n * 8)
        break
      end
      if kp(5) != 0
        ; not even that: what was kept before stays
        tk_given(win, t, 0 - 1)
        break
      end
      kp_set(5, 1)
    end
  end
  kp_set(0, 0)
endfn
; the program of this window ends: what changed since it was last kept goes along
fn kp_bye win:i64
  t = tk_ask(win, 0)
  if t >= 0
    kp_ev(win, 10, 0, t)
  end
endfn
