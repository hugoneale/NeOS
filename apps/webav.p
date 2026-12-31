; apps/webav.p: sound and films in a page. The readers are those of the music and video apps (media/): MP4 with H.264 and AAC, MP3, WAV,
; FLAC and Ogg Vorbis. One element at a time has them: when another begins to play, the one before stops where it is.
; The file is never fetched whole when it is long: it comes in pieces (a `range` line in the request) into MMC, those just in front of
; where the readers are first. A reader that asks for bytes that are not here yet gets none and what it made of that is thrown away
; (MM_MISS): when they have come it is sent to the same place in the film again.
; The words of MMS:
; 0 nothing, 1 the file is being looked at, 2 open, 3 played to its end, 4 it cannot be played
const MM_ST 0
; it is to play
const MM_ON 2
; 1 a film, 2 sound alone
const MM_KIND 3
; how long, 0 when the file does not say
const MM_MS 4
; 0 to 100, + 1; 0: not set, full
const MM_VOL 5
const MM_MUTE 6
const MM_LOOP 7
; bytes of the file, 0 not known yet
const MM_SIZE 8
; the place a reader asked for that is not here + 1
const MM_MISS 9
; the place that is being fetched + 1
const MM_ASK 10
const MM_HOPS 11
; its place in the desktop's sheet of pictures, and how large
const MM_SLOT 12
const MM_SLW 13
const MM_SLH 14
; where the readers of the sound and of the pictures asked last + 1
const MM_LP0 15
const MM_LP1 16
; 1 the next picture is shown at once, 2 the same one again
const MM_FORCE 17
const MM_READY 18
const MM_DUE 19
const MM_VEOF 20
const MM_AEOF 21
; the sound is the clock
const MM_SND 22
const MM_ABASE 23
const MM_RATE 24
; frames of sound that wait in SNPCM, and from where
const MM_HAVE 25
const MM_OFF 26
; the clock without sound: ms, and the tick it runs from
const MM_CACC 27
const MM_CT0 28
; where it is, ms
const MM_POS 29
; go to this ms + 1
const MM_SEEK 30
const MM_BAD 31
const MM_GOOD 32
const MM_DET 33
; a picture is in the slot
const MM_PIC 34
; the room on the page
const MM_AW 35
const MM_AH 36
; the tick of the last word to the scripts on where it is
const MM_TOLD 37
const MM_ULEN 38
const MM_STALL 39
; the tab it belongs to
const MM_TAB 40
; 1 the memory is there, 2 there is none
const MM_ROOMS 41
const MM_TRY 42
const MM_FAST 43
const MM_HASSND 44
; the stream of sound is open
const MM_OPENED 45
; the tick at which the pointer last moved over it
const MM_MOVED 46
const MM_PTR 47
; the slot before, shown until the next drawing, + when
const MM_HELD 48
; the kernel takes the pictures straight from MVPIX (system call 54, kernel/game.p)
const MM_DIRECT 49
; the pieces of the file: MMB, two words each: which + 1, and how many bytes of it are here
const MC_BLK 262144
const MC_N 64
static MMC 16777216
static MROOMZ 16
; what the player looks at before it has that memory stands behind it
static MMS 1024
static MMU 4096
static MMH 8192
static MMR 4096
static MMB 1024

fn mm k:i64 -> i64
  s = static MMS
  ret s.u64[k]
endfn

fn mm_set k:i64 v:i64
  s = static MMS
  s.u64[k] = v
endfn

; the memory from MROOM on, asked for when the first film or sound of a page is to play
fn mm_room -> i64
  if mm(MM_ROOMS) != 0
    ret mm(MM_ROOMS) & 1
  end
  s = static MROOM
  e = static MROOMZ
  n = 1
  while n > 0
    n = syscall 4096 s e
    if n < 0
      mm_set(MM_ROOMS, 2)
      ret 0
    end
  end
  mm_set(MM_ROOMS, 1)
  ret 1
endfn

; ---------------------------------------------------------------- the pieces of the file
fn mc_find b:i64 -> i64
  t = static MMB
  for i 0 MC_N
    if t.u64[i * 2] == b + 1
      ret i
    end
  end
  ret 0 - 1
endfn

; how many bytes from p on are here, in the piece p is in
fn mm_there p:i64 -> i64
  s = mc_find(p / MC_BLK)
  if s < 0
    ret 0
  end
  t = static MMB
  ret wmax(t.u64[s * 2 + 1] - p % MC_BLK, 0)
endfn

; a place for piece b: its own, a free one, or that of the piece that is needed last
fn mc_new b:i64 -> i64
  s = mc_find(b)
  if s >= 0
    ret s
  end
  t = static MMB
  cur = wmax(mm(MM_LP0), 1) - 1
  if mm(MM_KIND) == 1
    if mm(MM_LP1) != 0
      cur = wmin(cur, mm(MM_LP1) - 1)
    end
  end
  cur = cur / MC_BLK
  far = 0 - 1
  s = 0
  for i 0 MC_N
    k = t.u64[i * 2]
    if k == 0
      ret i
    end
    d = k - 1 - cur
    if d < 0
      d = (0 - d) * 4
    end
    if d > far
      far = d
      s = i
    end
  end
  ret s
endfn

; what the readers ask for: up to 128 KiB of the file from off on, to dst from base on
fn md_pull off:i64 dst:buf base:i64 -> i64
  if off < 0
    ret 0
  end
  n = wmin(mm(MM_SIZE) - off, 131072)
  if n <= 0
    ret 0
  end
  c = static MMC
  got = 0
  while got < n
    p = off + got
    m = wmin(mm_there(p), n - got)
    if m <= 0
      break
    end
    a = mc_find(p / MC_BLK) * MC_BLK + p % MC_BLK
    d = base + got
    for i 0 m
      dst[d + i] = c[a + i]
    end
    got += m
  end
  if got == 0
    if mm(MM_MISS) == 0
      mm_set(MM_MISS, off + 1)
    end
  end
  ret got
endfn

fn snd_pull off:i64 -> i64
  mm_set(MM_LP0, off + 1)
  d = static SNIN
  ret md_pull(off, d, 0)
endfn

fn mpg_pull off:i64 w:i64 -> i64
  mm_set(MM_LP1, off + 1)
  d = static MVIN
  ret md_pull(off, d, w * 131072)
endfn

; the first piece from p on, within 4 MiB, that is not here; -1 when all are
fn mm_gap p:i64 -> i64
  b = p / MC_BLK
  for i 0 16
    if (b + i) * MC_BLK >= mm(MM_SIZE)
      ret 0 - 1
    end
    if mc_find(b + i) < 0
      ret b + i
    end
  end
  ret 0 - 1
endfn

; the place to fetch next, -1 for nothing
fn mm_want -> i64
  if mm(MM_SIZE) == 0
    ret 0
  end
  m = mm(MM_MISS)
  if m != 0
    if mm_there(m - 1) != 0
      ret 0 - 1
    end
    ret (m - 1) / MC_BLK * MC_BLK
  end
  oc_ = 0
  if mm(MM_ST) < 2
    oc_ = 1
  end
  if oc_ == 0
    if mm(MM_ON) == 0
      oc_ = 1
    end
  end
  if oc_ != 0
    ret 0 - 1
  end
  a = mm_gap(wmax(mm(MM_LP0), 1) - 1)
  if mm(MM_KIND) == 1
    if mm(MM_LP1) != 0
      b = mm_gap(mm(MM_LP1) - 1)
      if b >= 0
        oc_ = 0
        if a < 0
          oc_ = 1
        end
        if oc_ == 0
          if b < a
            oc_ = 1
          end
        end
        if oc_ != 0
          a = b
        end
      end
    end
  end
  if a < 0
    ret 0 - 1
  end
  ret a * MC_BLK
endfn

; ---------------------------------------------------------------- the network
; v in digits at place n of b; the place behind them
fn mm_dec b:buf n:i64 v:i64 -> i64
  if v >= 10
    n = mm_dec(b, n, v / 10)
  end
  b[n] = 48 + v % 10
  ret n + 1
endfn

; ask for what comes from place p on. 1 when the desktop took it
fn mm_ask p:i64 -> i64
  un = mm(MM_ULEN)
  w = static MMU
  u = slice w 0 un
  h = static MMH
  one = slice h 0 1
  if page_add(0, one) == 0
    ret 0
  end
  q = static BRU
  qn = bg(B_ULEN)
  page = slice q 0 qn
  if ck_same(page, u) != 0
    if br_line(u, 0) < 0
      ret 0
    end
  end
  ; range: bytes=from-to
  e = p + 2 * MC_BLK - 1
  if mm(MM_SIZE) == 0
    e = p + MC_BLK - 1
  end
  if mm(MM_SIZE) != 0
    e = wmin(e, mm(MM_SIZE) - 1)
  end
  h.u64[0] = 0x62203a65676e6172
  h.u64[1] = 0x3d73657479
  n = mm_dec(h, 13, p)
  h[n] = 45
  n = mm_dec(h, n + 1, e)
  l = slice h 0 n
  if page_add(5, l) == 0
    ret 0
  end
  if page_ask(u) == 0
    mm_fail(2)
    ret 0
  end
  wk_ask(u, 0x544547)
  mm_set(MM_ASK, p + 1)
  ret 1
endfn

; digits of MMH from i on, before z: the number, -1 without one
fn mm_num i:i64 z:i64 -> i64
  h = static MMH
  v = 0 - 1
  while i < z
    c = h[i]
    oc_ = 0
    if c < 48
      oc_ = 1
    end
    if oc_ == 0
      if c > 57
        oc_ = 1
      end
    end
    if oc_ != 0
      break
    end
    v = wmax(v, 0) * 10 + c - 48
    if v > 0xffffffffffff
      ret 0 - 1
    end
    i += 1
  end
  ret v
endfn

; the answer to mm_ask is here
fn mm_got code:i64
  j = 0
  p = mm(MM_ASK) - 1
  mm_set(MM_ASK, 0)
  oc_ = 0
  if mm(MM_ST) == 0
    oc_ = 1
  end
  if oc_ == 0
    if mm(MM_ST) == 4
      oc_ = 1
    end
  end
  if oc_ != 0
    ret
  end
  if code != 0
    mm_fail(2)
    ret
  end
  h = static MMH
  a = slice h 0 4032
  n = page_part(0, a)
  if n == 4032
    a = slice h 4032 4032
    n += wmax(page_part(4032, a), 0)
  end
  if n < 13
    mm_fail(2)
    ret
  end
  st = (h[9] - 48) * 100 + (h[10] - 48) * 10 + h[11] - 48
  b0 = 0
  from = 0
  all = 0 - 1
  odd = 0
  to = 0
  ton = 0
  i = 0
  while i < n
    e = i
    while e < n
      if h[e] == 10
        break
      end
      e += 1
    end
    z = e
    if z > i
      if h[z - 1] == 13
        z -= 1
      end
    end
    if z == i
      b0 = e + 1
      break
    end
    k = i
    x = 0xcbf29ce484222325
    while k < z
      if h[k] == 58
        break
      end
      x = (x ^ w_lower(h[k])) * 0x100000001b3
      k += 1
    end
    k += 1
    while k < z
      if h[k] != 32
        break
      end
      k += 1
    end
    if x == HH_LOCATION
      to = k
      ton = z - k
    end
    oc_ = 0
    if x == HH_TRANSFER_ENCODING
      oc_ = 1
    end
    if oc_ == 0
      if x == HH_CONTENT_ENCODING
        oc_ = 1
      end
    end
    if oc_ != 0
      odd = 1
    end
    if x == HH_CONTENT_RANGE
      from = mm_num(k + 6, z)
      while k < z
        if h[k] == 47
          break
        end
        k += 1
      end
      all = mm_num(k + 1, z)
    end
    i = e + 1
  end
  if st >= 301
    if st <= 308
      if ton > 0
        if mm(MM_HOPS) >= 6
          mm_fail(2)
          ret
        end
        mm_set(MM_HOPS, mm(MM_HOPS) + 1)
        t = static BRT
        m = wmin(ton, 3000)
        for j 0 m
          t[j] = h[to + j]
        end
        w = static MMU
        un = mm(MM_ULEN)
        u = slice w 0 un
        m = br_resolve(u, m)
        if m < 9
          mm_fail(2)
          ret
        end
        o = static BRO
        for j 0 m
          w[j] = o[j]
        end
        mm_set(MM_ULEN, m)
        ret
      end
    end
  end
  oc_ = 0
  if b0 == 0
    oc_ = 1
  end
  if oc_ == 0
    if odd != 0
      oc_ = 1
    end
  end
  if oc_ != 0
    mm_fail(4)
    ret
  end
  left = page_size() - b0
  if st == 200
    from = 0
    all = left
  else
    oc_ = 0
    if st != 206
      oc_ = 1
    end
    if oc_ == 0
      if from != p
        oc_ = 1
      end
    end
    if oc_ != 0
      mm_fail(4)
      ret
    end
  end
  oc_ = 0
  if all <= 0
    oc_ = 1
  end
  if oc_ == 0
    if left <= 0
      oc_ = 1
    end
  end
  if oc_ != 0
    mm_fail(4)
    ret
  end
  if mm(MM_SIZE) != 0
    if mm(MM_SIZE) != all
      mm_fail(4)
      ret
    end
  end
  mm_set(MM_SIZE, all)
  t = static MMB
  c = static MMC
  while left > 0
    b = from / MC_BLK
    s = mc_new(b)
    m = wmin(left, MC_BLK)
    t.u64[s * 2] = 0
    got = 0
    while got < m
      k = wmin(m - got, 4032)
      a1 = s * MC_BLK + got
      o = slice c a1 k
      r = page_part(b0 + got, o)
      if r <= 0
        break
      end
      got += r
    end
    t.u64[s * 2] = b + 1
    t.u64[s * 2 + 1] = got
    if got < m
      break
    end
    from += m
    b0 += m
    left -= m
  end
  ; the same piece again and again, and never what is asked for: enough
  if mm(MM_MISS) != 0
    if mm_there(mm(MM_MISS) - 1) != 0
      mm_set(MM_TRY, 0)
    else
      mm_set(MM_TRY, mm(MM_TRY) + 1)
      if mm(MM_TRY) > 3
        mm_fail(4)
      end
    end
  end
endfn

; ---------------------------------------------------------------- the scripts of the page
fn mm_here -> i64
  if mm(MM_TAB) == tb(TB_ORD + tb(TB_CUR))
    ret 1
  end
  ret 0
endfn

; 1 it is open, 2 its first picture is there, 3 it plays, 4 it waits for the network, 5 it has moved on, 6 it is at the place it was
; sent to, 7 it is over, 8 it cannot be played, 9 its picture changed its size
fn mm_tell k:i64
  oc_ = 0
  if pj(0) == 0
    oc_ = 1
  end
  if oc_ == 0
    if mm_here() == 0
      oc_ = 1
    end
  end
  if oc_ != 0
    ret
  end
  js_push(jint(k))
  r = pj_call(JA_media, 1)
  pj_soon()
endfn

fn mm_fail why:i64
  mm_quiet()
  mm_set(MM_ST, 4)
  mm_set(MM_ON, 0)
  mm_set(MM_MISS, 0)
  mm_set(MM_BAD, why)
  mm_tell(8)
endfn

; ---------------------------------------------------------------- opening
fn mm_quiet
  if mm(MM_OPENED) != 0
    md_out_close()
  end
  mm_set(MM_OPENED, 0)
endfn

fn mm_unheld
  if mm(MM_HELD) != 0
    r = d_pix_free(mm(MM_HELD))
  end
  mm_set(MM_HELD, 0)
endfn

fn mm_unslot
  mm_unheld()
  if mm(MM_SLOT) != 0
    r = d_pix_free(mm(MM_SLOT))
  end
  mm_set(MM_SLOT, 0)
  mm_set(MM_PIC, 0)
endfn

; nothing plays, nothing is fetched
fn mm_stop
  if mm(MM_ST) == 0
    ret
  end
  mm_quiet()
  mm_unslot()
  mm_set(MM_ST, 0)
  mm_set(MM_ON, 0)
  wg_set(G_MNODE, 0)
  wg_set(G_MWH, 0)
endfn

; the page of this tab goes
fn mm_leave
  if mm_here() != 0
    mm_stop()
  end
endfn

; what the un bytes in MMU name, for element n (0: only scripts know it)
fn mm_start un:i64 n:i64
  i = 0
  a = mm(MM_ASK)
  mm_stop()
  if un < 9
    ret
  end
  v = mm(MM_VOL)
  mu = mm(MM_MUTE)
  room = mm(MM_ROOMS)
  for i 0 128
    mm_set(i, 0)
  end
  mm_set(MM_ROOMS, room)
  mm_set(MM_VOL, v)
  mm_set(MM_MUTE, mu)
  mm_set(MM_ULEN, un)
  mm_set(MM_TAB, tb(TB_ORD + tb(TB_CUR)))
  wg_set(G_MNODE, n)
  mm_set(MM_ST, 1)
  ; an answer on its way belongs to the one before: it is waited for and thrown away
  if a != 0
    mm_set(MM_ASK, 0 - 1)
  end
  if mm_room() == 0
    mm_fail(3)
    ret
  end
  t = static MMB
  for i 0 128
    t.u64[i] = 0
  end
endfn

; 1 when the file is a film: H.264 in an MP4 file (as media/film.p does it for the Video app)
fn mm_film size:i64 -> i64
  snd_begin(size)
  k = (sn_u8(4) << 24) | (sn_u8(5) << 16) | (sn_u8(6) << 8) | sn_u8(7)
  if k != 0x66747970
    if k != 0x6d6f6f76
      if k != 0x6d646174
        if k != 0x77696465
          if k != 0x66726565
            ret 0
          end
        end
      end
    end
  end
  for i 0 128
    mv_set(i, 0)
  end
  mv_set(MV_SIZE, size)
  mv_set(MV_DIRECT, 1)
  snd = 0
  if mp4_open(size) != 0
    if m4a_open() != 0
      snd = SK_M4A
    end
  end
  sn_set(SN_KIND, snd)
  if m4_get(0, M4K_HAVE) == 0
    ret 0
  end
  if h2_open() == 0
    ret 0
  end
  sp = h2_g(HK_SEL)
  w = h2_g(HK_LW) - h2_sg(sp, SP_CL) - h2_sg(sp, SP_CR)
  h = h2_g(HK_MH) * 16 - h2_sg(sp, SP_CT) - h2_sg(sp, SP_CB)
  mv_set(MV_W, w)
  mv_set(MV_H, h)
  mv_set(MV_LW, h2_g(HK_LW))
  mv_set(MV_LH, h2_g(HK_MH) * 16)
  a = h2_sg(sp, SP_SARW)
  b = h2_sg(sp, SP_SARH)
  if a * b != 0
    if a > b
      w = clamp(w * a / b, 1, 8192)
    else
      h = clamp(h * b / a, 1, 8192)
    end
  end
  mv_set(MV_DW, w)
  mv_set(MV_DH, h)
  ts = wmax(m4_get(0, M4K_TS), 1)
  n = m4_get(0, M4K_N)
  tot = wmax(m4_get(0, M4K_TOTAL), 1)
  mv_set(MV_MS, tot * 1000 / ts)
  mv_set(MV_FPSN, clamp(n * ts * 1000 / tot, 1, 1000000))
  mv_set(MV_FPSD, 1000)
  mv_set(MV_SND, snd)
  mv_set(MV_AT0, 0)
  ret 1
endfn

fn mm_open
  snd = 0
  size = mm(MM_SIZE)
  mm_set(MM_LP0, 0)
  mm_set(MM_LP1, 0)
  h2_set(HK_FAST, 0)
  k = mm_film(size)
  if mm(MM_MISS) != 0
    ret
  end
  if k != 0
    mm_set(MM_KIND, 1)
    mm_set(MM_MS, mv_get(MV_MS))
    snd = mv_get(MV_SND)
    wg_set(G_MWH, (mv_get(MV_DW) << 32) | mv_get(MV_DH))
    bg_set(B_LW, 0)
  else
    snd = snd_open(size)
    if mm(MM_MISS) != 0
      ret
    end
    if snd == 0
      mm_fail(4)
      ret
    end
    mm_set(MM_KIND, 2)
    mm_set(MM_MS, sn_get(SN_TOTAL) * 1000 / wmax(sn_get(SN_RATE), 1))
  end
  mm_set(MM_HASSND, 0)
  if snd != 0
    mm_set(MM_HASSND, 1)
  end
  mm_set(MM_SND, mm(MM_HASSND))
  mm_set(MM_RATE, 1)
  if snd != 0
    mm_set(MM_RATE, wmax(sn_get(SN_RATE), 1))
  end
  mm_set(MM_FORCE, 1)
  mm_set(MM_ST, 2)
  mm_tell(1)
  if mm(MM_KIND) == 2
    mm_tell(2)
  end
endfn

; ---------------------------------------------------------------- playing
fn mm_clock -> i64
  if mm(MM_SND) != 0
    if mm(MM_OPENED) != 0
      ret mm(MM_ABASE) + md_out_heard() * 1000 / wmax(mm(MM_RATE), 1)
    end
  end
  t = mm(MM_CACC)
  if mm(MM_ON) != 0
    if mm(MM_STALL) == 0
      if mm(MM_ST) == 2
        t += (gget(G_TICK) - mm(MM_CT0)) * 1000 / 30
      end
    end
  end
  ret t
endfn

fn mm_clock_set ms:i64
  mm_set(MM_CACC, ms)
  mm_set(MM_CT0, gget(G_TICK))
endfn

fn mm_loud
  v = 100
  if mm(MM_VOL) != 0
    v = mm(MM_VOL) - 1
  end
  if mm(MM_MUTE) != 0
    v = 0
  end
  if mm(MM_OPENED) != 0
    md_out_vol(v)
  end
endfn

; it plays from where it is
fn mm_go
  oc_ = 0
  if mm(MM_ST) == 0
    oc_ = 1
  end
  if oc_ == 0
    if mm(MM_ST) == 4
      oc_ = 1
    end
  end
  if oc_ != 0
    ret
  end
  if mm(MM_ON) != 0
    ret
  end
  t = mm(MM_POS)
  if mm(MM_ST) == 3
    mm_set(MM_ST, 2)
    mm_set(MM_SEEK, 1)
    t = 0
  end
  mm_set(MM_ON, 1)
  mm_clock_set(t)
  if mm(MM_OPENED) != 0
    md_out_pause(0)
  end
endfn

fn mm_rest
  if mm(MM_ON) == 0
    ret
  end
  t = mm(MM_POS)
  if mm(MM_ST) == 2
    t = mm_clock()
  end
  mm_set(MM_ON, 0)
  mm_set(MM_POS, t)
  mm_clock_set(t)
  if mm(MM_OPENED) != 0
    md_out_pause(1)
  end
endfn

fn mm_seek
  ms = wmax(mm(MM_SEEK) - 1, 0)
  if mm(MM_MS) != 0
    ms = wmin(ms, mm(MM_MS))
  end
  t = ms
  if mm(MM_KIND) == 1
    t = h2_seek(ms)
    if t >= 0
      if mv_get(MV_SND) != 0
        r = wmax(sn_get(SN_RATE), 1)
        mv_set(MV_AT0, m4a_seek(wmin(t * r / 1000, sn_get(SN_TOTAL))) * 1000 / r)
      end
    end
  else
    r = wmax(sn_get(SN_RATE), 1)
    t = snd_seek(ms * r / 1000) * 1000 / r
  end
  ; bytes that are not here yet: again when they are
  if mm(MM_MISS) != 0
    ret
  end
  mm_set(MM_SEEK, 0)
  if mm(MM_ST) == 3
    mm_set(MM_ST, 2)
  end
  mm_set(MM_VEOF, 0)
  mm_set(MM_READY, 0)
  mm_set(MM_AEOF, 0)
  mm_set(MM_HAVE, 0)
  if mm(MM_KIND) == 1
    if t < 0
      mm_set(MM_VEOF, 1)
      t = ms
    else
      mm_set(MM_READY, 1)
      mm_set(MM_DUE, t)
      mm_set(MM_FORCE, 1)
    end
  end
  mm_set(MM_SND, mm(MM_HASSND))
  if mm(MM_HASSND) != 0
    mm_set(MM_ABASE, t)
    if mm(MM_KIND) == 1
      mm_set(MM_ABASE, mv_get(MV_AT0))
    end
    if mm(MM_OPENED) != 0
      md_out_flush()
    end
  end
  mm_clock_set(t)
  mm_set(MM_POS, t)
  mm_tell(6)
endfn

; as much sound as fits is worked out and sent
fn mm_feed
  pcm = static SNPCM
  room = md_out_room()
  have = mm(MM_HAVE)
  off = mm(MM_OFF)
  for turn 0 64
    if room <= 0
      break
    end
    if have == 0
      if mm(MM_AEOF) != 0
        break
      end
      if mm(MM_KIND) == 1
        have = m4a_next()
      else
        have = snd_next()
      end
      off = 0
      if mm(MM_MISS) != 0
        have = 0
        break
      end
      if have <= 0
        have = 0
        mm_set(MM_AEOF, 1)
        break
      end
    end
    k = wmin(have, room)
    md_out_write(pcm, off, k)
    off += k
    have -= k
    room -= k
  end
  mm_set(MM_HAVE, have)
  mm_set(MM_OFF, off)
endfn

; the picture in MVPIX goes to slot sl in requests: the way when the kernel does not take it
fn mm_put_all sl:i64 pw:i64 ph:i64
  src = static MVPIX
  row = static MMR
  ; as many dots as a request holds at a time, over the ends of rows
  all = pw * ph
  p = 0
  x = 0
  o = 0
  q = 0
  while p < all
    m = wmin(all - p, 1008)
    for i 0 m
      row.u32[i] = src.u32[o + x]
      x += 1
      if x >= pw
        x = 0
        o += 640
      end
    end
    nb = m * 4
    s = slice row 0 nb
    if d_pix_put(sl, p * 4, s) == 0
      break
    end
    p += m
    q += 1
    ; that takes a while on a slow machine: the sound must not run dry
    if q & 31 == 0
      if mm(MM_ON) != 0
        if mm(MM_SND) != 0
          if mm(MM_OPENED) != 0
            md_out_poll()
            mm_feed()
          end
        end
      end
    end
  end
endfn

; the picture the decoder holds goes to the desktop, at the film's size or that of its place on the page, whichever is smaller
fn mm_show
  dw = wmax(mv_get(MV_DW), 1)
  dh = wmax(mv_get(MV_DH), 1)
  pw = dw
  ph = dh
  if mm(MM_AW) != 0
    if mm(MM_AW) < pw
      pw = wmax(mm(MM_AW), 16)
      ph = pw * dh / dw
    end
  end
  if pw > 640
    pw = 640
    ph = pw * dh / dw
  end
  if ph > 480
    ph = 480
    pw = ph * dw / dh
  end
  if mm(MM_DET) != 0
    ; never so small that it could not be seen as what it is
    pw = wmax(pw >> mm(MM_DET), wmin(pw, 160))
    ph = pw * dh / dw
  end
  ; the desktop draws a picture at eight times its size at most
  if pw * 8 < mm(MM_AW)
    pw = wmin(mm(MM_AW) / 8 + 1, 640)
    ph = pw * dh / dw
  end
  pw = clamp(pw, 16, 640)
  ph = clamp(ph, 12, 480)
  mm_unheld()
  sl = mm(MM_SLOT)
  oc_ = 0
  if sl == 0
    oc_ = 1
  end
  if oc_ == 0
    if mm(MM_SLW) != pw
      oc_ = 1
    end
  end
  if oc_ == 0
    if mm(MM_SLH) != ph
      oc_ = 1
    end
  end
  if oc_ != 0
    ; the one before stays until the page is drawn with the new one; without room for both it goes first
    mm_set(MM_HELD, sl)
    mm_set(MM_SLOT, 0)
    mm_set(MM_PIC, 0)
    sl = d_pix_new(pw, ph)
    if sl <= 0
      mm_unheld()
      sl = d_pix_new(pw, ph)
    end
    if sl <= 0
      ret
    end
    mm_set(MM_SLOT, sl)
    mm_set(MM_SLW, pw)
    mm_set(MM_SLH, ph)
    mm_set(MM_DIRECT, d_pix_fast(sl))
  end
  if h2_g(HK_SHOWN) == 0
    ret
  end
  f = static H2F
  sp = h2_g(HK_SEL)
  a = (h2_g(HK_SHOWN) - 1) * h2_g(HK_FSZ)
  t = h2_sg(sp, SP_CT)
  l = h2_sg(sp, SP_CL)
  lw = h2_g(HK_LW)
  mv_set(MV_FBY, a + t * lw + l)
  mv_set(MV_FBC, a + h2_g(HK_YSZ) + (t >> 1) * (lw >> 1) + (l >> 1))
  mv_set(MV_HAVE, 1)
  mv_show(f, pw, ph, 1)
  src = static MVPIX
  y = 0
  if mm(MM_DIRECT) > 0
    most = wmax(16384 / pw, 1)
    while y < ph
      m = wmin(most, ph - y)
      last = 0
      if y + m == ph
        last = 1
      end
      nb = ((m - 1) * 640 + pw) * 4
      o = y * 2560
      s = slice src o nb
      what = y | (m << 16) | (last << 32)
      r = syscall 54 s what 2560
      if r < 0
        break
      end
      y += m
    end
  end
  if y < ph
    mm_put_all(sl, pw, ph)
  end
  mm_set(MM_PIC, 1)
endfn

; the pictures that are due at clk; the last of them is shown
fn mm_pictures clk:i64
  one = wmax(1000 * 1000 / wmax(mv_get(MV_FPSN), 1), 1)
  left = 0
  t0 = syscall 6
  for turn 0 30
    if mm(MM_READY) == 0
      if mm(MM_VEOF) != 0
        break
      end
      k = h2_frame()
      if mm(MM_MISS) != 0
        ret
      end
      if k == 0
        mm_set(MM_VEOF, 1)
        break
      end
      mm_set(MM_READY, 1)
      mm_set(MM_DUE, wmax(h2_g(HK_DUE), 0))
    end
    due = mm(MM_DUE)
    force = mm(MM_FORCE)
    if force == 1
      if mm(MM_SND) == 0
        mm_clock_set(due)
        clk = due
      end
    else
      if due > clk
        break
      end
    end
    mm_set(MM_READY, 0)
    oc_ = 0
    if due + one <= clk
      if turn < 29
        if force != 1
          oc_ = 1
        end
      end
    end
    if oc_ != 0
      left += 1
      if left & 1 == 0
        if mm(MM_SND) != 0
          if mm(MM_OPENED) != 0
            md_out_poll()
            mm_feed()
          end
        end
      end
      if mm(MM_MISS) != 0
        ret
      end
    else
      mm_set(MM_FORCE, 0)
      was = mm(MM_PIC)
      mm_show()
      if was == 0
        mm_tell(2)
      end
      break
    end
  end
  ; a machine that cannot keep up: pictures nothing leans on are left out, then the others are made smaller
  ; When it is the desktop that takes its time, the decoder is quick, and smaller pictures would gain nothing
  t1 = syscall 6
  if left >= 3
    if t1 - t0 >= 5
      h2_set(HK_FAST, 1 + (mm(MM_DET) >> 1))
      mm_set(MM_GOOD, 0)
      mm_set(MM_BAD, mm(MM_BAD) + 1)
      if mm(MM_BAD) >= 2
        mm_set(MM_BAD, 0)
        if mm(MM_DET) < 2
          mm_set(MM_DET, mm(MM_DET) + 1)
        end
      end
    end
  end
  if left == 0
    mm_set(MM_BAD, 0)
    mm_set(MM_GOOD, mm(MM_GOOD) + 1)
    if mm(MM_GOOD) == 60
      h2_set(HK_FAST, 0)
    end
    if mm(MM_GOOD) >= 600
      mm_set(MM_GOOD, 0)
      if mm(MM_DET) != 0
        mm_set(MM_DET, mm(MM_DET) - 1)
      end
    end
  end
endfn

fn mm_run
  on = mm(MM_ON)
  if mm(MM_ST) == 3
    ret
  end
  if on != 0
    if mm(MM_HASSND) != 0
      if mm(MM_OPENED) == 0
        mm_set(MM_OPENED, 1)
        mm_loud()
        r = md_out_open(sn_get(SN_RATE), sn_get(SN_CHN))
        mm_loud()
        if mm(MM_KIND) == 1
          if mm(MM_POS) == 0
            mm_set(MM_ABASE, mv_get(MV_AT0))
          end
        end
      end
    end
  end
  if on != 0
    if mm(MM_SND) != 0
      md_out_poll()
      mm_feed()
      if mm(MM_MISS) != 0
        ret
      end
      if mm(MM_AEOF) != 0
        if md_out_idle() != 0
          ; the sound is over before the pictures are: the ticks are the clock from here
          t = mm_clock()
          mm_set(MM_SND, 0)
          mm_clock_set(t)
        end
      end
    end
  end
  clk = mm_clock()
  mm_set(MM_POS, clk)
  if mm(MM_KIND) == 1
    oc_ = 0
    if on != 0
      oc_ = 1
    end
    if oc_ == 0
      if mm(MM_FORCE) == 1
        oc_ = 1
      end
    end
    if oc_ != 0
      mm_pictures(clk)
    end
    if mm(MM_MISS) != 0
      ret
    end
  end
  if on == 0
    ret
  end
  if mm(MM_TOLD) == 0
    mm_set(MM_TOLD, 1)
    mm_tell(3)
  end
  if gget(G_TICK) - mm(MM_TOLD) >= 8
    mm_set(MM_TOLD, gget(G_TICK))
    mm_tell(5)
  end
  if mm(MM_SND) != 0
    ret
  end
  if mm(MM_KIND) == 1
    oc_ = 0
    if mm(MM_VEOF) == 0
      oc_ = 1
    end
    if oc_ == 0
      if mm(MM_READY) != 0
        oc_ = 1
      end
    end
    if oc_ != 0
      ret
    end
  end
  if mm(MM_MS) == 0
    mm_set(MM_MS, clk)
  end
  ; over
  if mm(MM_LOOP) != 0
    mm_set(MM_SEEK, 1)
    ret
  end
  mm_set(MM_POS, mm(MM_MS))
  mm_set(MM_ST, 3)
  mm_set(MM_ON, 0)
  mm_set(MM_TOLD, 0)
  if mm(MM_OPENED) != 0
    md_out_pause(1)
  end
  mm_tell(7)
endfn

; a turn, about thirty times a second. 1 while the network works for it
fn mm_tick -> i64
  if mm(MM_ASK) != 0
    s = page_state()
    if s >= 10
      wk_got(s - 10)
      if mm(MM_ASK) == 0 - 1
        mm_set(MM_ASK, 0)
      else
        mm_got(s - 10)
      end
    else
      if s == 0
        if mm(MM_ASK) == 0 - 1
          mm_set(MM_ASK, 0)
        else
          mm_got(5)
        end
      end
    end
  end
  st = mm(MM_ST)
  oc_ = 0
  if st == 0
    oc_ = 1
  end
  if oc_ == 0
    if st == 4
      oc_ = 1
    end
  end
  if oc_ != 0
    ret mm_busy()
  end
  if mm(MM_ASK) == 0
    w = mm_want()
    if w >= 0
      if bg(B_STATE) != BS_LOADING
        if bg(B_XLOAD) != 1
          if ww(4) == 0
            r = mm_ask(w)
          end
        end
      end
    end
  end
  if mm(MM_ST) == 4
    ret mm_busy()
  end
  m = mm(MM_MISS)
  if m != 0
    if mm_there(m - 1) == 0
      if mm(MM_STALL) == 0
        if st >= 2
          t = mm_clock()
          mm_set(MM_POS, t)
          mm_set(MM_STALL, 1)
          mm_clock_set(t)
          if mm(MM_ON) != 0
            mm_tell(4)
          end
        end
      end
      ret mm_busy()
    end
    mm_set(MM_MISS, 0)
    mm_set(MM_STALL, 0)
    if st >= 2
      if mm(MM_SEEK) == 0
        mm_set(MM_SEEK, mm(MM_POS) + 1)
      end
    end
    if st >= 2
      if mm(MM_ON) != 0
        mm_set(MM_TOLD, 0)
      end
    end
  end
  if st == 1
    if mm(MM_SIZE) != 0
      mm_open()
    end
    ret mm_busy()
  end
  if mm(MM_SEEK) != 0
    mm_seek()
  end
  if mm(MM_MISS) == 0
    mm_run()
  end
  ret mm_busy()
endfn

fn mm_busy -> i64
  if mm(MM_ASK) != 0
    ret 1
  end
  ret 0
endfn

; ---------------------------------------------------------------- on the page
; the address element n plays, whole, into BRO: its src, or that of the first <source> in it of a kind that is known. Its length
fn mm_src n:i64 -> i64
  i = 0
  x = static WTX
  k = na_find(n, HA_SRC)
  if k < 0
    c = nd(n, N_FIRST)
    while c != 0
      if nd(c, N_KIND) == NK_EL
        if nd(c, N_TAG) == TG_SOURCE
          k = na_find(c, HA_SRC)
          y = na_find(c, HA_TYPE)
          ok = 1
          if y >= 0
            a = na_off(y)
            m = na_len(y)
            ok = 0
            for i 0 m
              if i + 3 < m
                v = (w_lower(x[a + i]) << 16) | (w_lower(x[a + i + 1]) << 8) | w_lower(x[a + i + 2])
                ; mp4, m4v, m4a, mpe(g), mp3, wav, fla(c), ogg behind audio/, qui(cktime)
                oc_ = 0
                if v == 0x6d7034
                  oc_ = 1
                end
                if oc_ == 0
                  if v == 0x6d3476
                    oc_ = 1
                  end
                end
                if oc_ == 0
                  if v == 0x6d3461
                    oc_ = 1
                  end
                end
                if oc_ == 0
                  if v == 0x6d7065
                    oc_ = 1
                  end
                end
                if oc_ == 0
                  if v == 0x776176
                    oc_ = 1
                  end
                end
                if oc_ == 0
                  if v == 0x666c61
                    oc_ = 1
                  end
                end
                if oc_ == 0
                  if v == 0x717569
                    oc_ = 1
                  end
                end
                if oc_ != 0
                  ok = 1
                end
              end
              if i + 3 == m
                v = (w_lower(x[a + i]) << 16) | (w_lower(x[a + i + 1]) << 8) | w_lower(x[a + i + 2])
                oc_ = 0
                if v == 0x6d7034
                  oc_ = 1
                end
                if oc_ == 0
                  if v == 0x6d3476
                    oc_ = 1
                  end
                end
                if oc_ == 0
                  if v == 0x6d3461
                    oc_ = 1
                  end
                end
                if oc_ == 0
                  if v == 0x6d7033
                    oc_ = 1
                  end
                end
                if oc_ == 0
                  if v == 0x776176
                    oc_ = 1
                  end
                end
                if oc_ != 0
                  ok = 1
                end
                if v == 0x6f6767
                  if w_lower(x[a]) == 97
                    ok = 1
                  end
                end
              end
            end
          end
          if k >= 0
            if ok != 0
              break
            end
          end
          k = 0 - 1
        end
      end
      c = nd(c, N_NEXT)
    end
  end
  if k < 0
    ret 0
  end
  m = wmin(na_len(k), 3000)
  a = na_off(k)
  t = static BRT
  for i 0 m
    t[i] = x[a + i]
  end
  u = static BRU
  un = bg(B_ULEN)
  b = slice u 0 un
  ret br_resolve(b, m)
endfn

; element n is the one with the readers: 1. One that was so before the page was made anew is known by its address
fn mm_mine n:i64 -> i64
  if mm(MM_ST) == 0
    ret 0
  end
  if wg(G_MNODE) == n
    ret 1
  end
  oc_ = 0
  if wg(G_MNODE) != 0
    oc_ = 1
  end
  if oc_ == 0
    if mm_here() == 0
      oc_ = 1
    end
  end
  if oc_ != 0
    ret 0
  end
  m = mm_src(n)
  if m != mm(MM_ULEN)
    ret 0
  end
  o = static BRO
  u = static MMU
  for i 0 m
    if o[i] != u[i]
      ret 0
    end
  end
  wg_set(G_MNODE, n)
  if mm(MM_KIND) == 1
    wg_set(G_MWH, (mv_get(MV_DW) << 32) | mv_get(MV_DH))
  end
  ret 1
endfn

; element n gets the readers, without the scripts' doing
fn mm_take n:i64
  if mm_mine(n) != 0
    ret
  end
  m = mm_src(n)
  o = static BRO
  u = static MMU
  mm_stop()
  for i 0 m
    u[i] = o[i]
  end
  mm_start(m, n)
  mm_set(MM_MUTE, 0)
  mm_set(MM_LOOP, 0)
  if na_find(n, HA_MUTED) >= 0
    mm_set(MM_MUTE, 1)
  end
  if na_find(n, HA_LOOP) >= 0
    mm_set(MM_LOOP, 1)
  end
endfn

; a page without scripts that has just come: what plays by itself (only without sound), else the first film shows its first picture
fn mm_auto
  oc_ = 0
  if wg(G_MLOOK) != 0
    oc_ = 1
  end
  if oc_ == 0
    if pj(0) != 0
      oc_ = 1
    end
  end
  if oc_ == 0
    if bg(B_LW) == 0
      oc_ = 1
    end
  end
  if oc_ != 0
    ret
  end
  wg_set(G_MLOOK, 1)
  nn = wg(G_NN)
  first = 0
  for n 2 nn
    if nd(n, N_KIND) == NK_EL
      if nd(n, N_TAG) == TG_VIDEO
        if st(n, S_DISP) != D_NONE
          if na_find(n, HA_AUTOPLAY) >= 0
            if na_find(n, HA_MUTED) >= 0
              if mm(MM_ON) == 0
                mm_take(n)
                mm_go()
              end
              ret
            end
          end
          if first == 0
            if na_find(n, HA_POSTER) < 0
              if na_word(n, HA_PRELOAD) != KW_NONE
                first = n
              end
            end
          end
        end
      end
    end
  end
  if first != 0
    if mm(MM_ST) == 0
      mm_take(first)
    end
  end
endfn

fn mm_time ms:i64 at:i64 -> i64
  t = static MMR
  s = ms / 1000
  if s >= 3600
    at = mm_dec(t, at, s / 3600)
    t[at] = 58
    at += 1
    if s / 60 % 60 < 10
      t[at] = 48
      at += 1
    end
  end
  at = mm_dec(t, at, s / 60 % 60)
  t[at] = 58
  at += 1
  if s % 60 < 10
    t[at] = 48
    at += 1
  end
  ret mm_dec(t, at, s % 60)
endfn

; the sign for playing (on 0) or resting (1), h high
fn mm_sign x:i64 y:i64 h:i64 on:i64 c:i64
  if on != 0
    w = h * 3 / 10
    crect(x, y, w, h, pk(1, c, 256))
    crect(x + h - w - 1, y, w, h, pk(1, c, 256))
    ret
  end
  for i 0 h
    d = i
    if i >= h / 2
      d = h - 1 - i
    end
    crect(x, y + i, wmax(d * 2 * 9 / 10, 1), 1, pk(0, c, 256))
  end
endfn
const MM_BAR 36

; where the line that shows how far it is lies on a bar w wide: its start << 32 | how long
fn mm_line w:i64 -> i64
  a = 130
  if w < 260
    a = 40
  end
  ret (a << 32) | wmax(w - a - 44, 1)
endfn

; the player at (x, y) on the screen, w << 16 | h large (instead of the one in apps/webfx.p)
fn wd_media n:i64 x:i64 y:i64 wh:i64
  ink = 0
  dim = 0
  i = 0
  w = wh >> 16
  h = wh & 65535
  me = mm_mine(n)
  film = 0
  if nd(n, N_TAG) == TG_VIDEO
    film = 1
  end
  bar = 0
  if na_find(n, HA_CONTROLS) >= 0
    bar = 1
  end
  on = 0
  if me != 0
    on = mm(MM_ON)
  end
  if film != 0
    if me != 0
      mm_set(MM_AW, w)
      mm_set(MM_AH, h)
    end
    pic = 0
    if me != 0
      pic = mm(MM_PIC)
    end
    if pic != 0
      ; the whole picture, in the middle of its place
      dw = wmax(mv_get(MV_DW), 1)
      dh = wmax(mv_get(MV_DH), 1)
      fit = pw_fit(n, dw, dh, w, h)
      fw = fit >> 32
      fh = fit & 0xffffffff
      oc_ = 0
      if fw < w - 1
        oc_ = 1
      end
      if oc_ == 0
        if fh < h - 1
          oc_ = 1
        end
      end
      if oc_ != 0
        crect(x, y, w, h, pk(0, 0, 256))
      end
      z = clamp((fw * 100 + mm(MM_SLW) - 1) / wmax(mm(MM_SLW), 1), 1, 800)
      sx = 0
      sy = 0
      if fw > w
        sx = (fw - w) / 2 * 100 / z
        fw = w
      end
      if fh > h
        sy = (fh - h) / 2 * 100 / z
        fh = h
      end
      pw_all()
      mm_put(z, x + (w - fw) / 2, y + (h - fh) / 2, (fw << 16) | fh, (sx << 32) | sy)
    else
      r = wi_find(n)
      seen = 0
      if r >= 0
        if wi_get(r, 1) == 2
          seen = 1
        end
      end
      if seen != 0
        pw_all()
        pw_show(r, x, y, w, h)
      else
        crect(x, y, w, h, pk(0, 0x101216, 256))
      end
    end
    if me != 0
      if mm(MM_ST) == 4
        wd_say_mid(x, y, w, h)
        ret
      end
    end
    oc_ = 0
    if on == 0
      if pj(0) == 0
        oc_ = 1
      end
    end
    if oc_ == 0
      if on == 0
        if bar != 0
          oc_ = 1
        end
      end
    end
    if oc_ != 0
      if w >= 90
        if h >= 70
          q = 56
          crect(x + (w - q) / 2, y + (h - q) / 2, q, q, pk(q / 2, 0, 150))
          mm_sign(x + w / 2 - 8, y + h / 2 - 11, 22, 0, 0xffffff)
        end
      end
    end
    oc_ = 0
    if bar == 0
      oc_ = 1
    end
    if oc_ == 0
      if h < 60
        oc_ = 1
      end
    end
    if oc_ != 0
      ret
    end
    ; while it plays the bar is there only under the pointer, and goes when that rests
    if on != 0
      if nd_in(wg(G_HOV), n) == 0
        ret
      end
      if env(147) != mm(MM_PTR)
        mm_set(MM_PTR, env(147))
        mm_set(MM_MOVED, gget(G_TICK))
      end
      if gget(G_TICK) - mm(MM_MOVED) > 75
        ret
      end
    end
    y = y + h - MM_BAR
    h = MM_BAR
    crect(x, y, w, h, pk(0, 0, 170))
    ink = 0xffffff
    dim = 0x8a8f99
  else
    if bar == 0
      ret
    end
    crect(x, y, w, h, pk(wmin(h / 2, 24), 0xf1f3f4, 256))
    ink = 0x202124
    dim = 0xb8bcc4
    if me != 0
      if mm(MM_ST) == 4
        wd_say_mid(x, y, w, h)
        ret
      end
    end
  end
  mid = y + h / 2
  mm_sign(x + 16, mid - 7, 14, on, ink)
  pos = 0
  ms = 0
  if me != 0
    pos = mm(MM_POS)
    ms = mm(MM_MS)
  end
  if mm(MM_SEEK) != 0
    if me != 0
      pos = mm(MM_SEEK) - 1
    end
  end
  l = mm_line(w)
  if l >> 32 > 100
    t = static MMR
    k = mm_time(pos, 0)
    t[k] = 32
    t[k + 1] = 47
    t[k + 2] = 32
    k = mm_time(ms, k + 3)
    s = slice t 0 k
    dt(F_SMALL, x + 42, mid - wf_lh(F_SMALL) / 2, s, ink)
  end
  lx = x + (l >> 32)
  lw = l & 0xffffffff
  crect(lx, mid - 2, lw, 4, pk(2, dim, 256))
  if ms != 0
    k = clamp(pos * lw / ms, 0, lw)
    crect(lx, mid - 2, k, 4, pk(2, 0x1a73e8, 256))
    crect(lx + k - 6, mid - 6, 12, 12, pk(6, ink, 256))
  end
  ; the loudspeaker; crossed out when it is silent
  sx = x + w - 32
  crect(sx, mid - 3, 5, 6, pk(0, ink, 256))
  for i 0 6
    crect(sx + 4 + i, mid - 3 - i, 1, 6 + i * 2, pk(0, ink, 256))
  end
  mu = 0
  if na_find(n, HA_MUTED) >= 0
    mu = 1
  end
  if me != 0
    mu = mm(MM_MUTE)
  end
  if mu != 0
    for i 0 12
      crect(sx + 2 + i, mid - 7 + i, 2, 2, pk(0, 0xd93025, 256))
    end
  else
    crect(sx + 12, mid - 4, 2, 8, pk(1, ink, 256))
    crect(sx + 15, mid - 6, 2, 12, pk(1, ink, 256))
  end
endfn

; the slot at z percent
fn mm_put z:i64 x:i64 y:i64 wh:i64 sxy:i64
  w = wh >> 16
  h = wh & 65535
  ; cut to the page's window and to what hides it
  x0 = wmax(x, lb(L_PX0))
  y0 = wmax(y, lb(L_PY0))
  x1 = wmin(x + w, lb(L_PX1))
  y1 = wmin(wmin(y + h, lb(L_PY1)), wg(G_CLIP1))
  y0 = wmax(y0, wg(G_CLIP0))
  if lb(L_CUT) != 0
    x0 = wmax(x0, lb(L_CX0))
    y0 = wmax(y0, lb(L_CY0))
    x1 = wmin(x1, lb(L_CX1))
    y1 = wmin(y1, lb(L_CY1))
  end
  oc_ = 0
  if x1 <= x0
    oc_ = 1
  end
  if oc_ == 0
    if y1 <= y0
      oc_ = 1
    end
  end
  if oc_ != 0
    ret
  end
  sx = (sxy >> 32) + (x0 - x) * 100 / z
  sy = (sxy & 0xffffffff) + (y0 - y) * 100 / z
  pic_show(mm(MM_SLOT) | (z << 8), (x0 << 32) | y0, ((x1 - x0) << 16) | (y1 - y0), (sx << 32) | sy)
endfn

fn wd_say_mid x:i64 y:i64 w:i64 h:i64
  wd_label_t(x, y + (h - wf_lh(F_SMALL)) / 2, w, AT_BR_NOPLAY)
endfn

fn wd_label_t x:i64 y:i64 w:i64 t:i64
  dkc(F_SMALL, x, w, y, t, 0x9aa0a6)
endfn

; a press at (x, y) of element n, on the page: what it means. 0 nothing, 1 play or rest, 2 loud or silent, 3 | ms << 4 go there
fn mm_spot n:i64 x:i64 y:i64 -> i64
  bar = 0
  if na_find(n, HA_CONTROLS) >= 0
    bar = 1
  end
  if bar == 0
    if pj(0) != 0
      ret 0
    end
  end
  k = br_piece(n)
  if k < 0
    ret 0
  end
  w = fr(k, FR_W)
  h = fr(k, FR_H)
  oc_ = 0
  if nd(n, N_TAG) == TG_VIDEO
    if y < h - MM_BAR
      oc_ = 1
    end
  end
  if oc_ == 0
    if bar == 0
      oc_ = 1
    end
  end
  if oc_ != 0
    ret 1
  end
  l = mm_line(w)
  a = l >> 32
  m = l & 0xffffffff
  if x >= w - 40
    ret 2
  end
  if x >= a - 8
    if mm_mine(n) != 0
      if mm(MM_MS) != 0
        ret 3 | (clamp(x - a, 0, m) * mm(MM_MS) / m << 4)
      end
    end
  end
  if x < 40
    ret 1
  end
  ret 0
endfn

; pressed, on a page without scripts. 1 when it was for the player
fn mm_press n:i64 x:i64 y:i64 -> i64
  while n > 1
    oc_ = 0
    if nd(n, N_TAG) == TG_VIDEO
      oc_ = 1
    end
    if oc_ == 0
      if nd(n, N_TAG) == TG_AUDIO
        oc_ = 1
      end
    end
    if oc_ != 0
      break
    end
    n = nd(n, N_PAR)
  end
  if n < 2
    ret 0
  end
  k = br_piece(n)
  if k < 0
    ret 0
  end
  v = mm_spot(n, x - fr(k, FR_X), y - br_field_y(n))
  if v & 15 == 1
    if mm_mine(n) != 0
      if mm(MM_ON) != 0
        mm_rest()
        ret 1
      end
    end
    mm_take(n)
    mm_go()
  end
  if v & 15 == 2
    mm_take(n)
    mm_set(MM_MUTE, 1 - mm(MM_MUTE))
    mm_loud()
  end
  if v & 15 == 3
    mm_set(MM_SEEK, (v >> 4) + 1)
  end
  ret 1
endfn

; ---------------------------------------------------------------- $dom.av(element, what, value) for the scripts
fn jl_pav t:i64 a:i64 n:i64 -> i64
  e = jarg(a, n, 0)
  op = jarg_int(a, n, 1, 0)
  v = jarg_int(a, n, 2, 0)
  if op < 5
    if op < 2
      if op == 0
        ; the readers go to this element: v is the address
        mm_stop()
        u = static MMU
        s = slice u 0 3000
        m = ww_put(jarg(a, n, 2), s)
        mm_start(m, pj_node(e))
      else
        if op == 1
          mm_go()
        end
      end
    else
      if op < 3
        if op == 2
          mm_rest()
        end
      else
        if op == 3
          mm_set(MM_SEEK, wmax(v, 0) + 1)
        else
          if op == 4
            mm_set(MM_VOL, clamp(v, 0, 100) + 1)
            mm_loud()
          end
        end
      end
    end
  else
    if op < 7
      if op == 5
        mm_set(MM_MUTE, v & 1)
        mm_loud()
      else
        if op == 6
          mm_set(MM_LOOP, v & 1)
        end
      end
    else
      if op < 8
        if op == 7
          mm_stop()
        end
      else
        if op == 8
          k = pj_node(e)
          if k == 0
            ret JV_INT0
          end
          b = br_piece(k)
          if b < 0
            ret JV_INT0
          end
          ret jint(mm_spot(k, v - fr(b, FR_X), jarg_int(a, n, 3, 0) - fr(b, FR_Y)))
        else
          if op == 9
            r = ja_new(0)
            ja_push(r, jint(mm(MM_ST)))
            p = mm(MM_POS)
            if mm(MM_SEEK) != 0
              p = mm(MM_SEEK) - 1
            end
            ja_push(r, jint(p))
            ja_push(r, jint(mm(MM_MS)))
            w = 0
            h = 0
            if mm(MM_KIND) == 1
              if mm(MM_ST) >= 2
                w = mv_get(MV_W)
                h = mv_get(MV_H)
              end
            end
            ja_push(r, jint(w))
            ja_push(r, jint(h))
            ja_push(r, jint(mm(MM_HASSND)))
            ret r
          end
        end
      end
    end
  end
  ret JV_UNDEF
endfn
