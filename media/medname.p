; media/medname.p: what a film's file is, told from its name and the folders it lies in. Compact P-Type, no input but the text, no
; output but MNT and MNN, so the same name always gives the same answer. Every name here starts with mn_ or MN.
;   mn_read(p, n)   p the path below the folder the user chose, n its bytes: "Shows/Blue Harbour/Season 2/05 - The Tide.mp4".
;                   The answer is the kind: MN_FILM, MN_EPISODE or MN_OWN (the user's own video: a camera or a phone named it)
;   MNT             0 the title of the film or the show, 1 the name of the episode: 128 bytes each, ended by a zero
;   mn_get(MN_...)  the year, the season and the episode, 0 when the name does not say
; How names are read: dots and lines under letters are spaces when the name has no spaces of its own; the episode is looked for first
; (S02E05, 2x05, Season 2 Episode 5, or a number in a folder called Season 2), then the year, then the first word that only says how the
; file was made (1080p, BluRay, x264): the title ends there. tests/test_media_names.py holds the names this is tried on.
const MN_FILM 1
const MN_EPISODE 2
const MN_OWN 3
const MN_KIND 0
const MN_YEAR 1
const MN_SEASON 2
const MN_EP 3
const MN_LAST 4       ; the last episode of a file that holds several, else 0
const MN_LEN 5        ; bytes of the three texts (5, 6, 7)
const MN_NEXTYEAR 8   ; the last year a film can be from, 0: 2030
const MN_N 9          ; words of the text that is read
const MN_AT 10        ; the episode's mark: its first word, and how many words it takes
const MN_USED 11
const MN_BN 12        ; bytes in MNB
static MNN 128
static MNT 384
; the text that is read, as words with one space between, and the words: where each starts, its bytes, 1 when it stood in ( ),
; 2 when in [ ]
static MNB 256
static MNW 1536
const MN_MAXW 48

; words that only say how a file was made
bytes MN_TAGS1 " 480p 540p 576p 720p 720i 1080p 1080i 1440p 2160p 4320p bluray blu-ray brrip bdrip bdremux webrip web-dl webdl web-rip hdtv dvdrip dvdscr hdrip hdcam "
bytes MN_TAGS2 " x264 x265 h264 h265 h.264 h.265 hevc avc xvid divx aac aac2 ac3 eac3 dts dts-hd truehd ddp5 dd5 10bit 8bit remux repack multisubs hdr10 mpeg4 "
; words that say it only when such a word or the year follows: "Charlotte's Web" is a film
bytes MN_TAGS3 " web hdr uhd dvd bd 4k proper limited internal "
; the names of files that say nothing
bytes MN_BLANK " movie film video feature title main "
bytes MN_CAMERA " img vid mvi dsc dscn dscf pxl mov gopr dji recording screen-recording clip "

fn mn_get i:i64 -> i64
  s = static MNN
  ret s.u64[i]
endfn

fn mn_set i:i64 v:i64
  s = static MNN
  s.u64[i] = v
endfn

fn mn_low c:i64 -> i64
  if c >= 65
    if c <= 90
      ret c + 32
    end
  end
  ret c
endfn

fn mn_ws k:i64 -> i64
  w = static MNW
  ret w.u64[k * 3]
endfn

fn mn_wl k:i64 -> i64
  w = static MNW
  ret w.u64[k * 3 + 1]
endfn

fn mn_wb k:i64 -> i64
  w = static MNW
  ret w.u64[k * 3 + 2]
endfn

; the letter at i of word k, small; 0 after its end
fn mn_ch k:i64 i:i64 -> i64
  if k >= mn_get(MN_N)
    ret 0
  end
  if i >= mn_wl(k)
    ret 0
  end
  b = static MNB
  ret mn_low(b[mn_ws(k) + i])
endfn

; the number word k is, -1 when it is none
fn mn_num k:i64 -> i64
  if k >= mn_get(MN_N)
    ret 0 - 1
  end
  n = mn_wl(k)
  if n > 9
    ret 0 - 1
  end
  v = 0
  for i 0 n
    c = mn_ch(k, i)
    if c < 48
      ret 0 - 1
    end
    if c > 57
      ret 0 - 1
    end
    v = v * 10 + c - 48
  end
  if n == 0
    ret 0 - 1
  end
  ret v
endfn

; the digits of word k from i on: the number * 16 + how many of them
fn mn_digits k:i64 i:i64 -> i64
  v = 0
  n = 0
  loop
    c = mn_ch(k, i + n)
    if c < 48
      break
    end
    if c > 57
      break
    end
    if n >= 8
      break
    end
    v = v * 10 + c - 48
    n += 1
  end
  ret v * 16 + n
endfn

fn mn_letter l:i64 i:i64 -> i64
  if l == 1
    ret MN_TAGS1(i)
  end
  if l == 2
    ret MN_TAGS2(i)
  end
  if l == 3
    ret MN_TAGS3(i)
  end
  if l == 4
    ret MN_BLANK(i)
  end
  ret MN_CAMERA(i)
endfn

fn mn_letters l:i64 -> i64
  if l == 1
    ret MN_TAGS1.len
  end
  if l == 2
    ret MN_TAGS2.len
  end
  if l == 3
    ret MN_TAGS3.len
  end
  if l == 4
    ret MN_BLANK.len
  end
  ret MN_CAMERA.len
endfn

; 1 when word k is one of list l
fn mn_in l:i64 k:i64 -> i64
  n = mn_letters(l)
  wn = mn_wl(k)
  at = 1
  while at < n
    i = 0
    same = 1
    loop
      c = mn_letter(l, at + i)
      if c == 32
        break
      end
      if c != mn_ch(k, i)
        same = 0
      end
      i += 1
    end
    if same == 1
      if i == wn
        ret 1
      end
    end
    at += i + 1
  end
  ret 0
endfn

fn mn_hard k:i64 -> i64
  if mn_in(1, k) != 0
    ret 1
  end
  ret mn_in(2, k)
endfn

; word k is exactly these n letters (up to 8, packed with the first one lowest)
fn mn_isw k:i64 n:i64 key:i64 -> i64
  if k >= mn_get(MN_N)
    ret 0
  end
  if mn_wl(k) != n
    ret 0
  end
  for i 0 n
    if mn_ch(k, i) != (key >> (i * 8)) & 255
      ret 0
    end
  end
  ret 1
endfn

; p[a .. e] as words into MNB and MNW
fn mn_words p:buf a:i64 e:i64
  b = static MNB
  w = static MNW
  sp = 0
  for i a e
    if p[i] == 32
      sp = 1
    end
  end
  o = 0
  k = 0
  in = 0
  br = 0
  for i a e
    c = p[i]
    gap = 0
    if c == 32
      gap = 5
    end
    if c == 95
      gap = 5
    end
    if c == 46
      if sp == 0
        gap = 5
      end
    end
    if c == 40
      gap = 2
    end
    if c == 91
      gap = 4
    end
    if c == 41
      gap = 3
    end
    if c == 93
      gap = 3
    end
    if gap != 0
      in = 0
      if gap & 1 == 0
        br = gap / 2
      end
      if gap == 3
        br = 0
      end
    else
      if in == 0
        if k < MN_MAXW
          if o < 250
            if k > 0
              b[o] = 32
              o += 1
            end
            w.u64[k * 3] = o
            w.u64[k * 3 + 1] = 0
            w.u64[k * 3 + 2] = br
            k += 1
            in = 1
          end
        end
      end
      if in == 1
        if o < 254
          b[o] = c
          o += 1
          w.u64[k * 3 - 2] = o - w.u64[k * 3 - 3]
        end
      end
    end
  end
  mn_set(MN_N, k)
  mn_set(MN_BN, o)
endfn

; words a up to z into text t, without lines and commas at either end; its length
fn mn_put t:i64 a:i64 z:i64 -> i64
  b = static MNB
  o = static MNT
  n = 0
  while a < z
    if mn_isw(a, 1, 45) == 0
      break
    end
    a += 1
  end
  while z > a
    if mn_isw(z - 1, 1, 45) == 0
      break
    end
    z -= 1
  end
  if a < z
    s = mn_ws(a)
    e = mn_ws(z - 1) + mn_wl(z - 1)
    while e > s + 1
      c = b[e - 1]
      if c != 44
        if c != 45
          if c != 46
            break
          end
        end
      end
      ; "S.W.A.T." keeps its last dot: only a dot after a space or a line goes
      if c == 46
        break
      end
      e -= 1
    end
    n = e - s
    if n > 127
      n = 127
      ; not in the middle of a letter
      while n > 0
        if b[s + n] & 0xc0 != 0x80
          break
        end
        n -= 1
      end
    end
    for i 0 n
      o[t * 128 + i] = b[s + i]
    end
  end
  o[t * 128 + n] = 0
  mn_set(MN_LEN + t, n)
  ret n
endfn

; where the year is among the words from a on, before the first word about the making: its index, else -1. One in brackets goes first,
; then the last one: "Blade Runner 2049 2017 1080p" is from 2017
fn mn_year a:i64 -> i64
  n = mn_get(MN_N)
  top = mn_get(MN_NEXTYEAR)
  if top == 0
    top = 2030
  end
  at = 0 - 1
  for k a n
    if mn_hard(k) != 0
      ret at
    end
    if mn_wl(k) == 4
      v = mn_num(k)
      if v >= 1900
        if v <= top
          if mn_wb(k) != 0
            ret k
          end
          at = k
        end
      end
    end
  end
  ret at
endfn

; the first word that is not in [ ]: "[Group] Blue Harbour - 05"
fn mn_first -> i64
  n = mn_get(MN_N)
  for k 0 n
    if mn_wb(k) != 2
      ret k
    end
  end
  ret 0
endfn

; the words in front of cut, where the words about the making begin, that are about it too: "The Tide WEB x264". "Charlotte's Web 1080p"
; keeps its Web: in front of a size it is a word like any other
fn mn_trim a:i64 cut:i64 -> i64
  if cut >= mn_get(MN_N)
    ret cut
  end
  c = mn_ch(cut, 0)
  while cut > a
    if mn_in(3, cut - 1) == 0
      break
    end
    if c >= 48
      if c <= 57
        if mn_isw(cut - 1, 3, 0x626577) != 0
          break
        end
      end
    end
    cut -= 1
  end
  ret cut
endfn

; the title in the words a up to z: up to the year or the first word about the making. Into text t; sets the year when there is one
fn mn_title t:i64 a:i64 -> i64
  n = mn_get(MN_N)
  cut = n
  y = mn_year(a + 1)
  if y >= 0
    mn_set(MN_YEAR, mn_num(y))
    ret mn_put(t, a, y)
  else
    from = a + 1
    for k from n
      if cut == n
        if mn_hard(k) + mn_wb(k) / 2 != 0
          cut = k
        end
      end
    end
  end
  ret mn_put(t, a, mn_trim(a + 1, cut))
endfn

fn mn_found k:i64 used:i64 season:i64 ep:i64 last:i64 -> i64
  mn_set(MN_AT, k)
  mn_set(MN_USED, used)
  mn_set(MN_SEASON, season)
  mn_set(MN_EP, ep)
  if last > ep
    mn_set(MN_LAST, last)
  end
  ret 1
endfn

; word k says "season" or "series"
fn mn_isseason k:i64 -> i64
  if mn_isw(k, 6, 0x6e6f73616573) != 0
    ret 1
  end
  ret mn_isw(k, 6, 0x736569726573)
endfn

; what follows an episode number in the same word from i on: another one (E06, -E06, -06); 0 when nothing does
fn mn_more k:i64 i:i64 -> i64
  c = mn_ch(k, i)
  if c == 45
    i += 1
    c = mn_ch(k, i)
  else
    if c != 101
      ret 0
    end
  end
  if c == 101
    i += 1
  end
  d = mn_digits(k, i)
  if d & 15 == 0
    ret 0
  end
  ret d >> 4
endfn

; does the episode's mark start with word k? season: what the folder says, -1 when it says nothing
fn mn_mark k:i64 season:i64 -> i64
  c = mn_ch(k, 0)
  if c == 115
    ; S02E05, S02 E05, S02E05-E06
    d = mn_digits(k, 1)
    n = d & 15
    if n >= 1
      if n <= 2
        s = d >> 4
        if mn_ch(k, 1 + n) == 101
          e = mn_digits(k, 2 + n)
          if e & 15 != 0
            ret mn_found(k, 1, s, e >> 4, mn_more(k, 2 + n + (e & 15)))
          end
        end
        if mn_wl(k) == 1 + n
          j = k + 1
          if mn_isw(j, 1, 45) != 0
            j += 1
          end
          if mn_ch(j, 0) == 101
            i = 1
            if mn_ch(j, 1) == 112
              i = 2
            end
            e = mn_digits(j, i)
            if e & 15 != 0
              ret mn_found(k, j + 1 - k, s, e >> 4, mn_more(j, i + (e & 15)))
            end
          end
        end
      end
    end
    ; Season 2 Episode 5
    if mn_isseason(k) != 0
      s = mn_num(k + 1)
      if s >= 0
        j = k + 2
        if mn_isw(j, 1, 45) != 0
          j += 1
        end
        if mn_isw(j, 7, 0x65646f73697065) != 0
          v = mn_num(j + 1)
          if v >= 0
            ret mn_found(k, j + 2 - k, s, v, 0)
          end
        end
      end
    end
    ret 0
  end
  if c == 101
    ; E05, Ep05, Ep 5, Episode 5: the season is the folder's, or the first
    i = 1
    if mn_ch(k, 1) == 112
      i = 2
    end
    e = mn_digits(k, i)
    if e & 15 != 0
      if mn_ch(k, i + (e & 15)) == 0
        ret mn_found(k, 1, imax(season, 1), e >> 4, 0)
      end
    end
    word = mn_isw(k, 2, 0x7065) + mn_isw(k, 7, 0x65646f73697065)
    if word != 0
      v = mn_num(k + 1)
      if v >= 0
        ret mn_found(k, 2, imax(season, 1), v, 0)
      end
    end
    ret 0
  end
  if c >= 48
    if c <= 57
      ; 2x05, never 1920x1080
      d = mn_digits(k, 0)
      n = d & 15
      if n <= 2
        if mn_ch(k, n) == 120
          e = mn_digits(k, n + 1)
          if e & 15 >= 2
            if e & 15 <= 3
              ret mn_found(k, 1, d >> 4, e >> 4, 0)
            end
          end
        end
      end
    end
  end
  ret 0
endfn

; the season the words of a folder say, -1 when they say none; MN_AT: how many words stand before it
fn mn_folder -> i64
  n = mn_get(MN_N)
  mn_set(MN_AT, 0)
  for k 0 n
    if mn_isseason(k) != 0
      v = mn_num(k + 1)
      if v >= 0
        mn_set(MN_AT, k)
        ret v
      end
    end
    if mn_ch(k, 0) == 115
      d = mn_digits(k, 1)
      if d & 15 != 0
        if d & 15 <= 2
          if mn_wl(k) == 1 + (d & 15)
            mn_set(MN_AT, k)
            ret d >> 4
          end
        end
      end
    end
  end
  if n == 1
    if mn_isw(0, 8, 0x736c616963657073) != 0
      ret 0
    end
  end
  ret 0 - 1
endfn

; 1 when the words are a name a camera, a phone or a recorder gives
fn mn_camera -> i64
  if mn_num(0) >= 20000101
    if mn_num(0) <= 20991231
      mn_set(MN_YEAR, mn_num(0) / 10000)
      ret 1
    end
  end
  ; 2024-05-01
  d = mn_digits(0, 0)
  if d & 15 == 4
    if mn_ch(0, 4) == 45
      if mn_ch(0, 7) == 45
        if d >> 4 >= 1990
          mn_set(MN_YEAR, d >> 4)
          ret 1
        end
      end
    end
  end
  ; GX010042, GH010042 and the like
  if mn_ch(0, 0) == 103
    if mn_wl(0) == 8
      if mn_digits(0, 2) & 15 == 6
        ret 1
      end
    end
  end
  hit = 0
  if mn_in(5, 0) != 0
    ; a number has to follow: "Clip" and "Recording" alone are titles
    d = mn_digits(1, 0)
    if d & 15 != 0
      hit = 1
      if d & 15 == 8
        if d >> 4 >= 19900101
          mn_set(MN_YEAR, (d >> 4) / 10000)
        end
      end
    end
  end
  if mn_isw(0, 8, 0x7070617374616877) != 0
    hit = 1
  end
  if mn_isw(0, 6, 0x6e6565726373) != 0
    if mn_ch(1, 0) == 114
      if mn_ch(1, 2) == 99
        hit = 1
      end
    end
  end
  ret hit
endfn

; texts a and b say the same, whatever the size of their letters
fn mn_same a:i64 b:i64 -> i64
  n = mn_get(MN_LEN + a)
  if n != mn_get(MN_LEN + b)
    ret 0
  end
  t = static MNT
  for i 0 n
    if mn_low(t[a * 128 + i]) != mn_low(t[b * 128 + i])
      ret 0
    end
  end
  ret 1
endfn

fn mn_copy a:i64 b:i64
  t = static MNT
  for i 0 128
    t[b * 128 + i] = t[a * 128 + i]
  end
  mn_set(MN_LEN + b, mn_get(MN_LEN + a))
endfn

fn mn_read p:buf n:i64 -> i64
  for i 0 8
    mn_set(i, 0)
  end
  t = static MNT
  for i 0 3
    t[i * 128] = 0
  end
  ; the last three steps of the path: the file from f0, its folder f1 .. f0 - 1, and the folder of that f2 .. f1 - 1
  f0 = 0
  f1 = 0
  f2 = 0
  e = 0
  for i 0 n
    if p[i] == 47
      f2 = f1
      f1 = f0
      f0 = i + 1
      e = 0
    end
    if p[i] == 46
      e = i
    end
  end
  if e <= f0
    e = n
  end
  season = 0 - 1
  if f0 > f1
    mn_words(p, f1, f0 - 1)
    season = mn_folder()
    if season >= 0
      ; "Blue Harbour Season 2": the show is in the same folder's name
      if mn_get(MN_AT) > 0
        x = mn_put(0, 0, mn_get(MN_AT))
      else
        if f1 > f2
          mn_words(p, f2, f1 - 1)
          x = mn_title(0, mn_first())
        end
      end
    end
  end
  mn_words(p, f0, e)
  words = mn_get(MN_N)
  for k 0 words
    if mn_mark(k, season) != 0
      ret mn_episode(p, f1, f0)
    end
  end
  if season >= 0
    ; "05 - The Tide", "5. The Tide"
    d = mn_digits(0, 0)
    c = mn_ch(0, d & 15)
    if d & 15 >= 1
      if d & 15 <= 3
        if c * (c - 46) == 0
          x = mn_found(0, 1, season, d >> 4, 0)
          ret mn_episode(p, f1, f0)
        end
      end
    end
  end
  ; "Show - 05" and nothing after it but how it was made
  for k 2 words
    if mn_isw(k - 1, 1, 45) != 0
      if mn_num(k) >= 0
        if mn_wl(k) >= 2
          if mn_wl(k) <= 3
            last = 0
            if k + 1 == words
              last = 1
            else
              last = mn_wb(k + 1) + mn_hard(k + 1)
            end
            if last != 0
              x = mn_found(k, 1, 1, mn_num(k), 0)
              ret mn_episode(p, f1, f0)
            end
          end
        end
      end
    end
  end
  if mn_camera() != 0
    x = mn_put(0, 0, words)
    mn_set(MN_KIND, MN_OWN)
    ret MN_OWN
  end
  blank = 0
  if words == 1
    blank = mn_in(4, 0)
  end
  if words > 0
    if mn_in(4, 0) != 0
      if mn_num(1) >= 0
        if words == 2
          blank = 1
        end
      end
    end
  end
  x = mn_title(0, mn_first())
  year = mn_get(MN_YEAR)
  ; the folder may know more: "Long Way Round (2004)/movie.mp4"
  if f0 > f1
    if year == 0
      mn_words(p, f1, f0 - 1)
      x = mn_title(2, mn_first())
      if mn_get(MN_YEAR) != 0
        if blank != 0
          mn_copy(2, 0)
        end
        if mn_same(2, 0) == 0
          mn_set(MN_YEAR, 0)
        end
      else
        if blank != 0
          mn_copy(2, 0)
        end
      end
    end
  end
  mn_set(MN_KIND, MN_FILM)
  ret MN_FILM
endfn

; the episode's mark has been found among the words of the file: the show before it, its name after it
fn mn_episode p:buf f1:i64 f0:i64 -> i64
  at = mn_get(MN_AT)
  nx = at + mn_get(MN_USED)
  n = mn_get(MN_N)
  cut = n
  for k nx n
    if cut == n
      if mn_hard(k) != 0
        cut = k
      end
      ; "[Group]" after the episode is not part of its name
      if mn_wb(k) == 2
        cut = k
      end
    end
  end
  x = mn_put(1, nx, mn_trim(nx, cut))
  if at > 0
    ; the year of a show stands at the end of its name: "Blue Harbour (2019) S01E01"
    z = at
    y = mn_year(1)
    if y > 0
      if y < at
        mn_set(MN_YEAR, mn_num(y))
        z = y
      end
    end
    x = mn_put(0, mn_first(), z)
  end
  if mn_get(MN_LEN) == 0
    if f0 > f1
      mn_words(p, f1, f0 - 1)
      x = mn_title(0, mn_first())
    end
  end
  mn_set(MN_KIND, MN_EPISODE)
  ret MN_EPISODE
endfn
