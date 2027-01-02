; media/medlib.p: the library of films, shows and music: which there are in the folders the user chose, in order, and how far each was
; watched or heard. Compact P-Type. It reads the folders and never changes anything in them; what it writes is one text file of its own
; (ML_FILE below), and nothing leaves this PC. Names of films come from media/medname.p, those of songs from media/medtag.p.
;   ml_start()             forget everything, read how far things were watched, begin with the folders
;   ml_again()             look at the folders again: what is known stays, what is gone goes
;   b = ml_step()          a little of that work, small enough for one turn of a program; 1 while there is more
;   ml_get(ML_STAMP)       goes up each time the lists have changed
; The things:
;   ml_i(k, MI_...)        what is known of thing k, 0 up to ml_get(ML_N); a text is a place in MLT (ml_len, ml_copy)
;   ml_x(i)                the i-th thing in order: films by title, episodes by show, season and number, own videos, songs by artist, album,
;                          disc and track, recordings
;   ml_g(g, MG_...)        group g, 0 up to ml_get(ML_GN): a film, a show, an album, one video or one recording; its things are ml_x(first)
;                          up to first + count
; How far:
;   ml_note(k, pos, ms)    it is at pos ms of ms now. Near the end it counts as seen, once more, and starts from the front next time
;   ml_mark(k, bit, on)    1 loved, 2 wanted                     ml_seen(k, on)    seen to the end, or not, because the user says so
;   ml_carry(what, out)    what to go on with, the last used first: 1 films and shows (the episode begun, or the one after the last seen),
;                          2 albums
;   ml_save()              writes the file when something changed
;   ml_chosen(d), ml_choose(d, on)    the folders to look in: is this one of them; take it in or leave it out
; The file holds one line a thing: place in seconds | length in seconds | times to the end | when last | marks | path. It can be read and
; edited with Notepad. A file that was moved is found again by its name and size.
; Every name here starts with ml_ or ML, MI_, MG_. tests/test_media_library.py tries it on a tree of files.
const ML_MAX 4096
const ML_GMAX 4096
const ML_WMAX 4096
const ML_TSIZE 786432
const ML_N 0
const ML_TN 1         ; bytes of texts in MLT, one is always taken: place 0 is the empty text
const ML_STATE 2      ; 0 rest, 1 the folders, 2 looking into files, 3 put in order
const ML_GEN 3
const ML_QN 4         ; folders to read, and which is next
const ML_QI 5
const ML_LN 6         ; the folder being read: its files, and which is next
const ML_LI 7
const ML_DIR 8
const ML_ROOT 9       ; bytes of the path of the folder chosen by the user, that this one lies in
const ML_LOOK 10
const ML_GN 11
const ML_STAMP 12
const ML_INO 13       ; the file mt_pull reads
const ML_WN 14        ; lines about how far
const ML_WTN 15
const ML_DIRTY 16
const ML_PN 17        ; pictures in the folder being read
const ML_FULL 18      ; 1: more things than there is room for
const ML_LOOKS 19     ; files looked into since the last time in order
const ML_CHANGED 20
const ML_SEEK 21
static MLS 512

; what is known of a thing: 32 numbers of 32 bits
const MI_INO 0
const MI_KIND 1       ; MLK_...
const MI_TITLE 2      ; of the film, the episode or the song
const MI_GROUP 3      ; the show or the album
const MI_BY 4         ; the artist
const MI_ALBY 5       ; the artist of the whole album
const MI_YEAR 6
const MI_PART 7       ; season or disc
const MI_NUM 8        ; episode or track
const MI_LAST 9       ; the last episode of a file that holds several
const MI_MS 10
const MI_ART 11       ; the picture in the file: where, and its bytes
const MI_ARTN 12
const MI_W 13         ; a film's size in dots
const MI_H 14
const MI_SIZE 15      ; bytes of the file (its low 32 bits)
const MI_FLAGS 16     ; 1 looked into, 2 sound, 4 written words, 8 tags were found
const MI_GEN 17
const MI_LINE 18      ; its line about how far, + 1
const MI_PIC 19       ; a picture beside it
const MI_DIR 20
const MI_BASE 21      ; a number made from its name without the ending
const MI_NAME 22      ; the same with the ending
const MI_FILM 23      ; 1: pictures and sound, 0: sound alone
const MLK_FILM 1
const MLK_EPISODE 2
const MLK_OWN 3
const MLK_SONG 4
const MLK_REC 5
static MLI 524288
static MLT 786432
; thing + 1 by the number of its file; the picture of a folder (poster.jpg and the like) by the folder's number
static MLM 32768
static MLC 32768
static MLX 16384
static MLY 16384
; a group: 8 numbers of 32 bits
const MG_KIND 0
const MG_FIRST 1
const MG_COUNT 2
const MG_TITLE 3
const MG_BY 4
const MG_YEAR 5
const MG_PARTS 6      ; seasons
static MLG 131072
; folders to read: the number, the bytes of the chosen folder's path, how deep
static MLQ 24576
static MLL 16384
static MLP 4096
static MLB 1024
static MLB2 1024
; how far: 8 numbers a line
const MW_POS 0        ; seconds
const MW_LEN 1
const MW_TIMES 2
const MW_WHEN 3       ; minutes since 1970
const MW_MARKS 4
const MW_PATH 5       ; the path in MLWT
const MW_KEY 6        ; a number made from the path, and one from the file's name alone
const MW_NAME 7
static MLW 262144
static MLWT 524288
static MLWF 655360

bytes ML_HOME "/home/neo"
bytes ML_VIDEOS "/home/neo/Videos"
bytes ML_MUSIC "/home/neo/Music"
bytes ML_DOCS "/home/neo/Documents"
bytes ML_MEDIA "Media"
bytes ML_FILE "watched.txt"
bytes ML_FOLDERS "folders.txt"
bytes ML_PREFS "settings.txt"
bytes ML_HEAD "# How far you have watched and heard: place in seconds | length | times to the end | last time | marks (1 loved, 2 wanted) | file"
bytes ML_FILMEXT " mp4 m4v mov mpg mpeg m1v mpv "
bytes ML_SONGEXT " mp3 mp2 wav wave flac ogg oga m4a m4b "
bytes ML_PICEXT " jpg jpeg png "
bytes ML_PICNAME " poster cover folder front "
bytes ML_RECNAME "recording"

fn ml_get i:i64 -> i64
  s = static MLS
  ret s.u64[i]
endfn

fn ml_set i:i64 v:i64
  s = static MLS
  s.u64[i] = v
endfn

fn ml_i k:i64 f:i64 -> i64
  s = static MLI
  ret s.u32[k * 32 + f]
endfn

fn ml_put k:i64 f:i64 v:i64
  s = static MLI
  s.u32[k * 32 + f] = v
endfn

fn ml_x i:i64 -> i64
  s = static MLX
  ret s.u32[i]
endfn

fn ml_g g:i64 f:i64 -> i64
  s = static MLG
  ret s.u32[g * 8 + f]
endfn

fn ml_w l:i64 f:i64 -> i64
  s = static MLW
  ret s.u64[l * 8 + f]
endfn

fn ml_wput l:i64 f:i64 v:i64
  s = static MLW
  s.u64[l * 8 + f] = v
endfn

; the reader of tags asks for its bytes here
fn mt_pull off:i64 n:i64 -> i64
  d = static MTIN
  s = slice d 0 n
  ret afs_read(ml_get(ML_INO), off, s, n)
endfn

; ---------------------------------------------------------------- texts
; n bytes of b from a on as a text: its place, 0 for nothing (or when there is no room)
fn ml_text b:buf a:i64 n:i64 -> i64
  at = ml_get(ML_TN)
  n = imin(n, 200)
  if n <= 0
    ret 0
  end
  if at + n + 1 > ML_TSIZE
    ml_set(ML_FULL, 1)
    ret 0
  end
  t = static MLT
  for i 0 n
    t[at + i] = b[a + i]
  end
  t[at + n] = 0
  ml_set(ML_TN, at + n + 1)
  ret at
endfn

fn ml_len at:i64 -> i64
  t = static MLT
  n = 0
  while n < 201
    if t[at + n] == 0
      break
    end
    n += 1
  end
  ret n
endfn

; the text into b from o on, at most cap bytes; how many
fn ml_copy at:i64 b:buf o:i64 cap:i64 -> i64
  t = static MLT
  n = imin(ml_len(at), cap)
  for i 0 n
    b[o + i] = t[at + i]
  end
  ret n
endfn

; a letter as it is sorted and compared: small, without its mark. Two bytes from 0xc3 on are the letters of western Europe; what the
; second one means: its letter, in the order of Unicode
bytes ML_PLAIN "aaaaaaaceeeeiiiidnooooo*ouuuuytsaaaaaaaceeeeiiiidnooooo/ouuuuyty"
; the letter at p of a text: letter * 8 + bytes
fn ml_fold p:i64 -> i64
  t = static MLT
  c = t[p]
  if c == 0
    ret 0
  end
  if c == 0xc3
    d = t[p + 1]
    if d >= 128
      if d < 192
        ret ML_PLAIN(d - 128) * 8 + 2
      end
    end
  end
  ret mn_low(c) * 8 + 1
endfn

; where the sorting of a text begins: after "The ", "A " and "An "
fn ml_sortat p:i64 -> i64
  t = static MLT
  if mn_low(t[p]) == 116
    if mn_low(t[p + 1]) == 104
      if mn_low(t[p + 2]) == 101
        if t[p + 3] == 32
          ret p + 4
        end
      end
    end
  end
  if p > 0
    if mn_low(t[p]) == 97
      if t[p + 1] == 32
        ret p + 2
      end
      if mn_low(t[p + 1]) == 110
        if t[p + 2] == 32
          ret p + 3
        end
      end
    end
  end
  ret p
endfn

; -1, 0 or 1: text a stands before, beside or after b
fn ml_cmp a:i64 b:i64 -> i64
  if a == b
    ret 0
  end
  if a == 0
    ret 1
  end
  if b == 0
    ret 0 - 1
  end
  p = ml_sortat(a)
  q = ml_sortat(b)
  for i 0 200
    x = ml_fold(p)
    y = ml_fold(q)
    if x >> 3 != y >> 3
      if x >> 3 < y >> 3
        ret 0 - 1
      end
      ret 1
    end
    if x == 0
      ret 0
    end
    p += x & 7
    q += y & 7
  end
  ret 0
endfn

; a number made from n bytes of b from a on, whatever the size of their letters; never 0
fn ml_key b:buf a:i64 n:i64 -> i64
  h = 0x811c9dc5
  for i 0 n
    h = (h ^ mn_low(b[a + i])) * 0x01000193 & 0xffffffff
  end
  ret imax(h, 1)
endfn

fn ml_word l:i64 i:i64 -> i64
  if l == 1
    ret ML_FILMEXT(i)
  end
  if l == 2
    ret ML_SONGEXT(i)
  end
  if l == 3
    ret ML_PICEXT(i)
  end
  ret ML_PICNAME(i)
endfn

fn ml_words l:i64 -> i64
  if l == 1
    ret ML_FILMEXT.len
  end
  if l == 2
    ret ML_SONGEXT.len
  end
  if l == 3
    ret ML_PICEXT.len
  end
  ret ML_PICNAME.len
endfn

; 1 when b[a .. a + n] is a word of list l
fn ml_in l:i64 b:buf a:i64 n:i64 -> i64
  m = ml_words(l)
  at = 1
  while at < m
    i = 0
    same = 1
    loop
      c = ml_word(l, at + i)
      if c == 32
        break
      end
      if i < n
        if c != mn_low(b[a + i])
          same = 0
        end
      end
      i += 1
    end
    if same == 1
      if i == n
        ret 1
      end
    end
    at += i + 1
  end
  ret 0
endfn

; a fixed path or name into MLB2; its length
fn ml_fixed w:i64 -> i64
  b = static MLB2
  n = 0
  if w == 0
    n = ML_VIDEOS.len
    for i 0 n
      b[i] = ML_VIDEOS(i)
    end
  end
  if w == 1
    n = ML_MUSIC.len
    for i 0 n
      b[i] = ML_MUSIC(i)
    end
  end
  if w == 2
    n = ML_DOCS.len
    for i 0 n
      b[i] = ML_DOCS(i)
    end
  end
  if w == 3
    n = ML_MEDIA.len
    for i 0 n
      b[i] = ML_MEDIA(i)
    end
  end
  if w == 4
    n = ML_FILE.len
    for i 0 n
      b[i] = ML_FILE(i)
    end
  end
  if w == 6
    n = ML_PREFS.len
    for i 0 n
      b[i] = ML_PREFS(i)
    end
  end
  if w == 5
    n = ML_FOLDERS.len
    for i 0 n
      b[i] = ML_FOLDERS(i)
    end
  end
  ret n
endfn

; the file watched.txt (4), folders.txt (5) or settings.txt (6) in Documents/Media; make 1: it is made when it is not there
fn ml_own w:i64 make:i64 -> i64
  b = static MLB2
  n = ml_fixed(2)
  s = slice b 0 n
  d = afs_resolve(1, s)
  if d == 0
    ret 0
  end
  n = ml_fixed(3)
  s = slice b 0 n
  m = vfs_find(d, s)
  if m == 0
    if make == 0
      ret 0
    end
    m = vfs_make(d, s, VKIND_DIR)
    if m == 0
      ret 0
    end
  end
  n = ml_fixed(w)
  s = slice b 0 n
  f = vfs_find(m, s)
  if f == 0
    if make != 0
      f = vfs_make(m, s, VKIND_FILE)
    end
  end
  ret f
endfn

; ---------------------------------------------------------------- the day
fn ml_now -> i64
  ; the clock is hours * 100 + minutes
  hm = gget(G_HM)
  ret gget(G_DAY) * 1440 + hm / 100 * 60 + hm % 100
endfn

; two digits at b[o]
fn ml_two b:buf o:i64 v:i64
  b[o] = 48 + v / 10 % 10
  b[o + 1] = 48 + v % 10
endfn

; minutes since 1970 as 2027-01-01 16:40, 16 bytes
fn ml_date b:buf o:i64 t:i64
  d = t / 1440 + 719468
  era = d / 146097
  doe = d % 146097
  yoe = (doe - doe / 1460 + doe / 36524 - doe / 146096) / 365
  doy = doe - (365 * yoe + yoe / 4 - yoe / 100)
  mp = (5 * doy + 2) / 153
  day = doy - (153 * mp + 2) / 5 + 1
  m = mp + 3
  y = yoe + era * 400
  if m > 12
    m -= 12
    y += 1
  end
  ml_two(b, o, y / 100)
  ml_two(b, o + 2, y)
  b[o + 4] = 45
  ml_two(b, o + 5, m)
  b[o + 7] = 45
  ml_two(b, o + 8, day)
  b[o + 10] = 32
  ml_two(b, o + 11, t % 1440 / 60)
  b[o + 13] = 58
  ml_two(b, o + 14, t % 60)
endfn

fn ml_num b:buf o:i64 n:i64 -> i64
  v = 0
  for i 0 n
    v = v * 10 + clamp(b[o + i] - 48, 0, 9)
  end
  ret v
endfn

; and back; 0 when it is no date
fn ml_undate b:buf o:i64 n:i64 -> i64
  if n < 16
    ret 0
  end
  y = ml_num(b, o, 4)
  m = ml_num(b, o + 5, 2)
  d = ml_num(b, o + 8, 2)
  if y < 1970
    ret 0
  end
  if m <= 2
    y -= 1
    m += 12
  end
  era = y / 400
  yoe = y % 400
  doy = (153 * (m - 3) + 2) / 5 + d - 1
  doe = yoe * 365 + yoe / 4 - yoe / 100 + doy
  t = (era * 146097 + doe - 719468) * 1440
  ret imax(t + ml_num(b, o + 11, 2) * 60 + ml_num(b, o + 14, 2), 0)
endfn

; ---------------------------------------------------------------- how far: the file
; the line for a path of n bytes in b; 0 when there is none
fn ml_line b:buf n:i64 -> i64
  key = ml_key(b, 0, n)
  m = ml_get(ML_WN)
  t = static MLWT
  for l 0 m
    if ml_w(l, MW_KEY) == key
      p = ml_w(l, MW_PATH)
      same = 1
      for i 0 n
        if t[p + i] != b[i]
          same = 0
        end
      end
      if same == 1
        if t[p + n] == 0
          ret l + 1
        end
      end
    end
  end
  ret 0
endfn

; a new line for the path; 0 when the table is full: then the one used longest ago is taken
fn ml_newline b:buf n:i64 -> i64
  l = ml_get(ML_WN)
  if l >= ML_WMAX
    l = 0
    for i 1 ML_WMAX
      if ml_w(i, MW_WHEN) < ml_w(l, MW_WHEN)
        l = i
      end
    end
    ; whose line it was has none now
    many = ml_get(ML_N)
    for k 0 many
      if ml_i(k, MI_LINE) == l + 1
        ml_put(k, MI_LINE, 0)
      end
    end
  else
    ml_set(ML_WN, l + 1)
  end
  for i 0 8
    ml_wput(l, i, 0)
  end
  ml_wpath(l, b, n)
  ret l + 1
endfn

fn ml_wpath l:i64 b:buf n:i64
  t = static MLWT
  at = ml_get(ML_WTN)
  if at + n + 1 > len(t)
    at = ml_wpack()
    if at + n + 1 > len(t)
      ret
    end
  end
  from = 0
  for i 0 n
    t[at + i] = b[i]
    if b[i] == 47
      from = i + 1
    end
  end
  t[at + n] = 0
  ml_set(ML_WTN, at + n + 1)
  ml_wput(l, MW_PATH, at)
  ml_wput(l, MW_KEY, ml_key(b, 0, n))
  ml_wput(l, MW_NAME, ml_key(b, from, n - from))
endfn

; the paths without the gaps the changed ones left; the lines go in the order of their paths, so each moves down at most once
fn ml_wpack -> i64
  t = static MLWT
  f = static MLWF
  m = ml_get(ML_WN)
  o = 0
  for l 0 m
    p = ml_w(l, MW_PATH)
    i = 0
    loop
      c = t[p + i]
      f[o + i] = c
      i += 1
      if c == 0
        break
      end
    end
    ml_wput(l, MW_PATH, o)
    o += i
  end
  for i 0 o
    t[i] = f[i]
  end
  ml_set(ML_WTN, o)
  ret o
endfn

fn ml_read
  ml_set(ML_WN, 0)
  ml_set(ML_WTN, 0)
  f = ml_own(4, 0)
  if f == 0
    ret
  end
  b = static MLWF
  n = imin(afs_size(f), len(b))
  s = slice b 0 n
  n = afs_read(f, 0, s, n)
  a = 0
  for i 0 n
    if b[i] == 10
      ml_readline(a, i)
      a = i + 1
    end
  end
  if a < n
    ml_readline(a, n)
  end
endfn

; one line of the file, MLWF from a to e
static MLF 128
fn ml_readline a:i64 e:i64
  b = static MLWF
  f = static MLF
  if a >= e
    ret
  end
  if b[a] == 35
    ret
  end
  if b[e - 1] == 13
    e -= 1
  end
  ; where the five numbers end
  k = 0
  p = a
  for i a e
    if k < 5
      if b[i] == 124
        f.u64[k * 2] = p
        f.u64[k * 2 + 1] = i - p
        p = i + 1
        k += 1
      end
    end
  end
  if k < 5
    ret
  end
  if p >= e
    ret
  end
  if e - p > 1000
    ret
  end
  if ml_get(ML_WN) >= ML_WMAX
    ret
  end
  n = e - p
  s = slice b p n
  l = ml_newline(s, n) - 1
  for i 0 5
    o = f.u64[i * 2]
    m = f.u64[i * 2 + 1]
    if i == 3
      ml_wput(l, MW_WHEN, ml_undate(b, o, m))
    else
      v = 0
      m = imin(m, 9)
      for j 0 m
        c = b[o + j]
        if c >= 48
          if c <= 57
            v = v * 10 + c - 48
          end
        end
      end
      if i == 4
        ml_wput(l, MW_MARKS, v)
      else
        ml_wput(l, i, v)
      end
    end
  end
endfn

fn ml_dec b:buf o:i64 v:i64 -> i64
  n = 1
  t = v
  while t >= 10
    t = t / 10
    n += 1
  end
  for i 0 n
    b[o + n - 1 - i] = 48 + v % 10
    v = v / 10
  end
  ret o + n
endfn

fn ml_save
  if ml_get(ML_DIRTY) == 0
    ret
  end
  f = ml_own(4, 1)
  if f == 0
    ret
  end
  b = static MLWF
  t = static MLWT
  o = ML_HEAD.len
  for i 0 o
    b[i] = ML_HEAD(i)
  end
  b[o] = 10
  o += 1
  m = ml_get(ML_WN)
  for l 0 m
    if o + 1100 < len(b)
      o = ml_dec(b, o, ml_w(l, MW_POS))
      b[o] = 124
      o = ml_dec(b, o + 1, ml_w(l, MW_LEN))
      b[o] = 124
      o = ml_dec(b, o + 1, ml_w(l, MW_TIMES))
      b[o] = 124
      ml_date(b, o + 1, ml_w(l, MW_WHEN))
      o += 17
      b[o] = 124
      o = ml_dec(b, o + 1, ml_w(l, MW_MARKS))
      b[o] = 124
      o += 1
      p = ml_w(l, MW_PATH)
      while t[p] != 0
        b[o] = t[p]
        o += 1
        p += 1
      end
      b[o] = 10
      o += 1
    end
  end
  if afs_put(f, b, o) >= 0
    ml_set(ML_DIRTY, 0)
  end
endfn

; the line of thing k; make 1: a new one when it has none
fn ml_lineof k:i64 make:i64 -> i64
  l = ml_i(k, MI_LINE)
  if l != 0
    ret l
  end
  if make == 0
    ret 0
  end
  b = static MLB
  n = vfs_path(ml_i(k, MI_INO), b)
  l = ml_newline(b, n)
  ml_put(k, MI_LINE, l)
  ret l
endfn

fn ml_note k:i64 pos:i64 ms:i64
  s = pos / 1000
  all = ms / 1000
  l = ml_i(k, MI_LINE)
  if l == 0
    ; what was only looked at for a moment leaves nothing behind
    if s < 20
      if s * 3 < all
        ret
      end
    end
    l = ml_lineof(k, 1)
  end
  l -= 1
  old = ml_w(l, MW_POS)
  if all > 0
    ml_wput(l, MW_LEN, all)
    if all - s <= clamp(all / 20, 2, 240)
      if old != 0
        ml_wput(l, MW_TIMES, ml_w(l, MW_TIMES) + 1)
      else
        ; seen to the end already in this round: nothing new until it has been further in front again
        if ml_w(l, MW_TIMES) == 0
          ml_wput(l, MW_TIMES, 1)
        end
      end
      s = 0
    end
  end
  ml_wput(l, MW_POS, s)
  ml_wput(l, MW_WHEN, ml_now())
  ml_set(ML_DIRTY, 1)
endfn

fn ml_mark k:i64 bit:i64 on:i64
  l = ml_lineof(k, 1) - 1
  v = ml_w(l, MW_MARKS)
  v = v | bit
  if on == 0
    v = v ^ bit
  end
  ml_wput(l, MW_MARKS, v)
  ml_set(ML_DIRTY, 1)
endfn

; thing k was seen to the end (1), or has never been (0), because the user says so
fn ml_seen k:i64 on:i64
  l = ml_lineof(k, 1) - 1
  ml_wput(l, MW_TIMES, on)
  ml_wput(l, MW_POS, 0)
  ml_wput(l, MW_WHEN, ml_now())
  ml_set(ML_DIRTY, 1)
endfn

; how far thing k is, in ms; how often it was seen to the end; its marks; when last
fn ml_far k:i64 what:i64 -> i64
  l = ml_i(k, MI_LINE)
  if l == 0
    ret 0
  end
  v = ml_w(l - 1, what)
  if what == MW_POS
    v = v * 1000
  end
  ret v
endfn

; ---------------------------------------------------------------- the folders
fn ml_start
  for i 0 64
    ml_set(i, 0)
  end
  ml_set(ML_TN, 1)
  m = static MLM
  c = static MLC
  for i 0 8192
    m.u32[i] = 0
    c.u32[i] = 0
  end
  ml_read()
  ml_again()
endfn

fn ml_queue d:i64 root:i64 deep:i64
  q = static MLQ
  n = ml_get(ML_QN)
  if d <= 0
    ret
  end
  if n >= 1024
    ret
  end
  ; the same folder twice, or a folder inside a chosen one that was chosen too
  for i 0 n
    if q.u64[i * 3] == d
      ret
    end
  end
  q.u64[n * 3] = d
  q.u64[n * 3 + 1] = root
  q.u64[n * 3 + 2] = deep
  ml_set(ML_QN, n + 1)
endfn

fn ml_root b:buf n:i64
  if n < 1
    ret
  end
  s = slice b 0 n
  d = afs_resolve(1, s)
  if d == 0
    ret
  end
  if vfs_kind(d) != VKIND_DIR
    ret
  end
  ml_queue(d, n, 0)
endfn

; the folders the user chose: the lines of folders.txt, or Videos and Music
fn ml_again
  ml_set(ML_QN, 0)
  ml_set(ML_QI, 0)
  ml_set(ML_LN, 0)
  ml_set(ML_LI, 0)
  ml_set(ML_DIR, 0)
  ml_set(ML_GEN, ml_get(ML_GEN) + 1)
  ml_set(ML_STATE, 1)
  f = ml_own(5, 0)
  if f != 0
    b = static MLB
    n = imin(afs_size(f), 1024)
    s = slice b 0 n
    n = afs_read(f, 0, s, n)
    a = 0
    z = n + 1
    for i 0 z
      cut = 0
      if i == n
        cut = 1
      else
        if b[i] == 10
          cut = 1
        end
      end
      if cut == 1
        m = i - a
        if m > 1
          r = slice b a m
          ml_root(r, m)
        end
        a = i + 1
      end
    end
    ret
  end
  for w 0 2
    n = ml_fixed(w)
    b = static MLB2
    ml_root(b, n)
  end
endfn

; is folder d one of those the user chose
fn ml_chosen d:i64 -> i64
  q = static MLQ
  n = ml_get(ML_QN)
  for i 0 n
    if q.u64[i * 3] == d
      if q.u64[i * 3 + 2] == 0
        ret 1
      end
    end
  end
  ret 0
endfn
; folder d is looked into from now on, or not any more: the list is written down and everything read again. 0: it could not be written
fn ml_choose d:i64 on:i64 -> i64
  q = static MLQ
  n = ml_get(ML_QN)
  f = ml_own(5, 1)
  if f == 0
    ret 0
  end
  b = static MLB
  o = 0
  z = n + on
  for i 0 z
    g = d
    take = on
    if i < n
      g = q.u64[i * 3]
      take = 0
      if q.u64[i * 3 + 2] == 0
        if g != d
          take = 1
        end
      end
    end
    if take != 0
      if o < 800
        s = slice b o 200
        o += vfs_path(g, s)
        b[o] = 10
        o += 1
      end
    end
  end
  if o == 0
    ; none at all: a line with nothing in it says so
    b[0] = 10
    o = 1
  end
  s = slice b 0 o
  if afs_put(f, s, o) < 0
    ret 0
  end
  ml_again()
  ret 1
endfn

fn ml_step -> i64
  st = ml_get(ML_STATE)
  if st == 1
    ml_folders()
    ret 1
  end
  if st == 2
    ml_look()
    ret 1
  end
  if st == 3
    ml_order()
    ml_set(ML_STATE, 0)
  end
  ret 0
endfn

fn ml_folders
  if ml_get(ML_LI) >= ml_get(ML_LN)
    if ml_get(ML_DIR) != 0
      ml_pictures()
      ml_set(ML_DIR, 0)
    end
    i = ml_get(ML_QI)
    if i >= ml_get(ML_QN)
      ml_gone()
      ml_order()
      ml_set(ML_LOOK, 0)
      ml_set(ML_LOOKS, 0)
      ml_set(ML_STATE, 2)
      ret
    end
    q = static MLQ
    l = static MLL
    d = q.u64[i * 3]
    ml_set(ML_QI, i + 1)
    ml_set(ML_DIR, d)
    ml_set(ML_ROOT, q.u64[i * 3 + 1])
    ml_set(ML_SEEK, q.u64[i * 3 + 2])
    ml_set(ML_LN, vfs_list(d, l))
    ml_set(ML_LI, 0)
    ml_set(ML_PN, 0)
    c = static MLC
    if d < 8192
      c.u32[d] = 0
    end
    ret
  end
  ; a few files a turn
  for turn 0 12
    i = ml_get(ML_LI)
    if i < ml_get(ML_LN)
      l = static MLL
      ino = l.u64[i]
      ml_set(ML_LI, i + 1)
      if vfs_kind(ino) == VKIND_DIR
        if ml_get(ML_SEEK) < 8
          ml_queue(ino, ml_get(ML_ROOT), ml_get(ML_SEEK) + 1)
        end
      else
        ml_file(ino)
      end
    end
  end
endfn

; a file of the folder: a film, a song, a picture, or nothing of ours
fn ml_file ino:i64
  b = static MLB2
  n = vfs_name(ino, b)
  if n > 250
    ret
  end
  if ino >= 8192
    ret
  end
  e = n
  for i 1 n
    if b[i] == 46
      e = i
    end
  end
  if e >= n
    ret
  end
  ; names that begin with a dot are not for people
  if b[0] == 46
    ret
  end
  what = ml_in(1, b, e + 1, n - e - 1) + ml_in(2, b, e + 1, n - e - 1) * 2 + ml_in(3, b, e + 1, n - e - 1) * 4
  if what == 0
    ret
  end
  base = ml_key(b, 0, e)
  if what == 4
    if ml_in(4, b, 0, e) != 0
      c = static MLC
      c.u32[ml_get(ML_DIR)] = ino
    else
      p = static MLP
      pn = ml_get(ML_PN)
      if pn < 256
        p.u64[pn * 2] = ino
        p.u64[pn * 2 + 1] = base
        ml_set(ML_PN, pn + 1)
      end
    end
    ret
  end
  m = static MLM
  k = m.u32[ino] - 1
  name = ml_key(b, 0, n)
  size = afs_size(ino) & 0xffffffff
  if k >= 0
    if ml_i(k, MI_NAME) == name
      if ml_i(k, MI_SIZE) == size
        if ml_i(k, MI_DIR) == ml_get(ML_DIR)
          ml_put(k, MI_GEN, ml_get(ML_GEN))
          ml_put(k, MI_PIC, 0)
          ret
        end
      end
    end
  else
    k = ml_get(ML_N)
    if k >= ML_MAX
      ml_set(ML_FULL, 1)
      ret
    end
    ml_set(ML_N, k + 1)
  end
  for i 0 32
    ml_put(k, i, 0)
  end
  m.u32[ino] = k + 1
  ml_put(k, MI_INO, ino)
  ml_put(k, MI_NAME, name)
  ml_put(k, MI_BASE, base)
  ml_put(k, MI_SIZE, size)
  ml_put(k, MI_DIR, ml_get(ML_DIR))
  ml_put(k, MI_GEN, ml_get(ML_GEN))
  ml_set(ML_CHANGED, 1)
  q = static MLB
  pn = vfs_path(ino, q)
  ml_put(k, MI_LINE, ml_findline(q, pn, name))
  ; the path below the chosen folder
  r = ml_get(ML_ROOT)
  if q[r] == 47
    r += 1
  end
  if what == 1
    ml_film(k, r, pn)
  else
    ml_song(k, r, pn)
  end
endfn

; its line: of this path, or of a file of this name that is not where it was
fn ml_findline q:buf n:i64 name:i64 -> i64
  l = ml_line(q, n)
  if l != 0
    ret l
  end
  m = ml_get(ML_WN)
  t = static MLWT
  hit = 0
  for i 0 m
    if ml_w(i, MW_NAME) == name
      if hit == 0
        p = ml_w(i, MW_PATH)
        e = p
        while t[e] != 0
          e += 1
        end
        z = e - p
        s = slice t p z
        if afs_resolve(1, s) == 0
          hit = i + 1
        end
      end
    end
  end
  if hit != 0
    ml_wpath(hit - 1, q, n)
    ml_set(ML_DIRTY, 1)
  end
  ret hit
endfn

; the last step of the path of n bytes in MLB before place e: where it starts
fn ml_back e:i64 low:i64 -> i64
  q = static MLB
  while e > low
    if q[e - 1] == 47
      break
    end
    e -= 1
  end
  ret e
endfn

fn ml_film k:i64 r:i64 n:i64
  q = static MLB
  z = n - r
  s = slice q r z
  kind = mn_read(s, z)
  o = static MNT
  ml_put(k, MI_KIND, kind)
  ml_put(k, MI_FILM, 1)
  ml_put(k, MI_YEAR, mn_get(MN_YEAR))
  title = ml_text(o, 0, mn_get(MN_LEN))
  if title == 0
    ; the chosen folder is the show's own
    a = ml_back(r - 1, 0)
    title = ml_text(q, a, r - 1 - a)
  end
  if kind == MN_EPISODE
    ml_put(k, MI_GROUP, title)
    ml_put(k, MI_TITLE, ml_text(o, 128, mn_get(MN_LEN + 1)))
    ml_put(k, MI_PART, mn_get(MN_SEASON))
    ml_put(k, MI_NUM, mn_get(MN_EP))
    ml_put(k, MI_LAST, mn_get(MN_LAST))
  else
    ml_put(k, MI_TITLE, title)
  end
endfn

; a song's names from its file and its folders, until the file itself has been looked into: "Artist/Album/03 Title.mp3", "Artist - Title.mp3"
fn ml_song k:i64 r:i64 n:i64
  q = static MLB
  f = ml_back(n, r)
  e = n
  for i f n
    if q[i] == 46
      e = i
    end
  end
  ml_put(k, MI_KIND, MLK_SONG)
  ; what Recorder makes: "Recording 3.wav"
  m = ML_RECNAME.len
  if e - f >= m
    same = 1
    for i 0 m
      if mn_low(q[f + i]) != ML_RECNAME(i)
        same = 0
      end
    end
    if same == 1
      ml_put(k, MI_KIND, MLK_REC)
      ml_put(k, MI_TITLE, ml_text(q, f, e - f))
      ret
    end
  end
  a = f
  v = 0
  while a < e
    if q[a] < 48
      break
    end
    if q[a] > 57
      break
    end
    v = v * 10 + q[a] - 48
    a += 1
  end
  d = a - f
  ; a number of one to three digits and a space, a dot or a line after it
  if d >= 1
    if d <= 3
      b = a
      while b < e
        c = q[b]
        if c != 32
          if c != 46
            if c != 45
              if c != 95
                break
              end
            end
          end
        end
        b += 1
      end
      if b > a
        if b < e
          if d == 3
            ; 203: disc 2, track 3
            ml_put(k, MI_PART, v / 100)
            v = v % 100
          end
          ml_put(k, MI_NUM, v)
          f = b
        end
      end
    end
  end
  by = 0
  for i f e
    if by == 0
      if i + 3 < e
        if q[i] == 32
          if q[i + 1] == 45
            if q[i + 2] == 32
              by = i
            end
          end
        end
      end
    end
  end
  if by > f
    ml_put(k, MI_BY, ml_text(q, f, by - f))
    f = by + 3
  end
  ml_put(k, MI_TITLE, ml_text(q, f, e - f))
  ; the album is the folder, the artist the folder of that
  a = ml_back(n, r)
  if a > r
    b = ml_back(a - 1, r)
    ml_put(k, MI_GROUP, ml_text(q, b, a - 1 - b))
    if b > r
      c = ml_back(b - 1, r)
      ml_put(k, MI_ALBY, ml_text(q, c, b - 1 - c))
      if by == 0
        ml_put(k, MI_BY, ml_i(k, MI_ALBY))
      end
    end
  end
endfn

; the folder has been read: each picture that is called like a film or a song goes to it
fn ml_pictures
  p = static MLP
  pn = ml_get(ML_PN)
  d = ml_get(ML_DIR)
  n = ml_get(ML_N)
  if pn == 0
    ret
  end
  for k 0 n
    if ml_i(k, MI_DIR) == d
      for i 0 pn
        if p.u64[i * 2 + 1] == ml_i(k, MI_BASE)
          ml_put(k, MI_PIC, p.u64[i * 2])
        end
      end
    end
  end
endfn

; what was not met this time is gone
fn ml_gone
  n = ml_get(ML_N)
  g = ml_get(ML_GEN)
  m = static MLM
  o = 0
  for k 0 n
    ino = ml_i(k, MI_INO)
    if ml_i(k, MI_GEN) == g
      if o < k
        for i 0 32
          ml_put(o, i, ml_i(k, i))
        end
        m.u32[ino] = o + 1
      end
      o += 1
    else
      if m.u32[ino] == k + 1
        m.u32[ino] = 0
      end
      ml_set(ML_CHANGED, 1)
    end
  end
  ml_set(ML_N, o)
endfn

; one file looked into
fn ml_look
  n = ml_get(ML_N)
  k = ml_get(ML_LOOK)
  while k < n
    if ml_i(k, MI_FLAGS) & 1 == 0
      break
    end
    k += 1
  end
  ml_set(ML_LOOK, k + 1)
  if k >= n
    ml_set(ML_STATE, 3)
    if ml_get(ML_LOOKS) == 0
      ml_set(ML_STATE, 0)
    end
    ret
  end
  ml_set(ML_INO, ml_i(k, MI_INO))
  size = afs_size(ml_i(k, MI_INO))
  kind = mt_read(size)
  fl = 1
  if mt_get(MT_SND) != 0
    fl += 2
  end
  if mt_get(MT_SUBS) != 0
    fl += 4
  end
  ml_put(k, MI_MS, imin(mt_get(MT_MS), 0xffffffff))
  ml_put(k, MI_ART, mt_get(MT_ART) & 0xffffffff)
  ml_put(k, MI_ARTN, mt_get(MT_ARTN) & 0xffffffff)
  ml_put(k, MI_W, mt_get(MT_W) & 0xffff)
  ml_put(k, MI_H, mt_get(MT_H) & 0xffff)
  if ml_i(k, MI_KIND) == MLK_SONG
    t = static MTT
    if mt_get(MT_LEN) > 0
      fl += 8
      ml_put(k, MI_TITLE, ml_text(t, 0, mt_get(MT_LEN)))
    end
    if mt_get(MT_LEN + 1) > 0
      ml_put(k, MI_BY, ml_text(t, 128, mt_get(MT_LEN + 1)))
      ; the folder was only a guess at who made the album
      ml_put(k, MI_ALBY, 0)
    end
    if mt_get(MT_LEN + 2) > 0
      ml_put(k, MI_GROUP, ml_text(t, 256, mt_get(MT_LEN + 2)))
    end
    if mt_get(MT_LEN + 3) > 0
      ml_put(k, MI_ALBY, ml_text(t, 384, mt_get(MT_LEN + 3)))
    end
    if mt_get(MT_TRACK) > 0
      ml_put(k, MI_NUM, imin(mt_get(MT_TRACK), 9999))
      ml_put(k, MI_PART, imin(mt_get(MT_DISC), 999))
    end
  end
  if ml_i(k, MI_YEAR) == 0
    ml_put(k, MI_YEAR, imin(mt_get(MT_YEAR), 9999))
  end
  ml_put(k, MI_FLAGS, fl)
  ml_set(ML_CHANGED, 1)
  ml_set(ML_LOOKS, ml_get(ML_LOOKS) + 1)
  ; a long list fills while one watches
  if ml_get(ML_LOOKS) % 64 == 0
    ml_order()
  end
endfn

; ---------------------------------------------------------------- the order
; who an album is filed under
fn ml_who k:i64 -> i64
  w = ml_i(k, MI_ALBY)
  if w == 0
    w = ml_i(k, MI_BY)
  end
  ret w
endfn

; -1, 0, 1: thing a stands before, beside or after b
fn ml_before a:i64 b:i64 -> i64
  x = ml_i(a, MI_KIND)
  y = ml_i(b, MI_KIND)
  if x != y
    if x < y
      ret 0 - 1
    end
    ret 1
  end
  if x == MLK_SONG
    c = ml_cmp(ml_who(a), ml_who(b))
    if c != 0
      ret c
    end
  end
  grouped = 0
  if x == MLK_SONG
    grouped = 1
  end
  if x == MLK_EPISODE
    grouped = 1
  end
  if grouped == 1
    c = ml_cmp(ml_i(a, MI_GROUP), ml_i(b, MI_GROUP))
    if c != 0
      ret c
    end
    for f MI_PART MI_LAST
      p = ml_i(a, f)
      q = ml_i(b, f)
      if x == MLK_SONG
        if f == MI_PART
          ; no disc said is the first
          p = imax(p, 1)
          q = imax(q, 1)
        else
          if p == 0
            p = 10000
          end
          if q == 0
            q = 10000
          end
        end
      end
      if p < q
        ret 0 - 1
      end
      if p > q
        ret 1
      end
    end
  end
  c = ml_cmp(ml_i(a, MI_TITLE), ml_i(b, MI_TITLE))
  if c != 0
    ret c
  end
  if ml_i(a, MI_INO) < ml_i(b, MI_INO)
    ret 0 - 1
  end
  ret 1
endfn

; songs of one folder and one album by different people, with nobody named for the whole: an album by several artists. Their MI_ALBY
; becomes the word for that, which sorts last among the letters
bytes ML_VARIOUS "Various artists"
fn ml_various
  n = ml_get(ML_N)
  y = static MLY
  ; the first song of each folder
  for i 0 4096
    y.u32[i] = 0
  end
  word = 0
  for k 0 n
    if ml_i(k, MI_KIND) == MLK_SONG
      if ml_i(k, MI_ALBY) == 0
        if ml_i(k, MI_GROUP) != 0
          s = ml_i(k, MI_DIR) & 4095
          o = y.u32[s] - 1
          if o < 0
            y.u32[s] = k + 1
          else
            if ml_i(o, MI_DIR) == ml_i(k, MI_DIR)
              if ml_cmp(ml_i(o, MI_GROUP), ml_i(k, MI_GROUP)) == 0
                if ml_cmp(ml_i(o, MI_BY), ml_i(k, MI_BY)) != 0
                  if word == 0
                    b = static MLB2
                    m = ML_VARIOUS.len
                    for i 0 m
                      b[i] = ML_VARIOUS(i)
                    end
                    word = ml_text(b, 0, m)
                  end
                  ; the whole folder's songs of this album
                  for j 0 n
                    if ml_i(j, MI_DIR) == ml_i(k, MI_DIR)
                      if ml_cmp(ml_i(j, MI_GROUP), ml_i(k, MI_GROUP)) == 0
                        ml_put(j, MI_ALBY, word)
                      end
                    end
                  end
                end
              end
            end
          end
        end
      end
    end
  end
endfn

fn ml_order
  if ml_get(ML_CHANGED) == 0
    ret
  end
  ml_set(ML_CHANGED, 0)
  ml_various()
  n = ml_get(ML_N)
  x = static MLX
  y = static MLY
  for i 0 n
    x.u32[i] = i
  end
  w = 1
  while w < n
    i = 0
    while i < n
      a = i
      m = imin(i + w, n)
      b = m
      e = imin(i + w * 2, n)
      for o i e
        left = 0
        if a < m
          left = 1
          if b < e
            if ml_before(x.u32[a], x.u32[b]) > 0
              left = 0
            end
          end
        end
        if left == 1
          y.u32[o] = x.u32[a]
          a += 1
        else
          y.u32[o] = x.u32[b]
          b += 1
        end
      end
      i = e
    end
    for i 0 n
      x.u32[i] = y.u32[i]
    end
    w = w * 2
  end
  ml_groups()
  ml_set(ML_STAMP, ml_get(ML_STAMP) + 1)
endfn

fn ml_groups
  n = ml_get(ML_N)
  g = static MLG
  c = 0 - 1
  last = 0 - 1
  for i 0 n
    k = ml_x(i)
    kind = ml_i(k, MI_KIND)
    new = 1
    if last >= 0
      if ml_i(last, MI_KIND) == kind
        if kind == MLK_EPISODE
          new = ml_cmp(ml_i(last, MI_GROUP), ml_i(k, MI_GROUP))
        end
        if kind == MLK_SONG
          new = ml_cmp(ml_i(last, MI_GROUP), ml_i(k, MI_GROUP)) | ml_cmp(ml_who(last), ml_who(k))
        end
      end
    end
    if new != 0
      c += 1
      o = c * 8
      g.u32[o + MG_KIND] = kind
      g.u32[o + MG_FIRST] = i
      g.u32[o + MG_COUNT] = 1
      g.u32[o + MG_TITLE] = ml_i(k, MI_TITLE)
      g.u32[o + MG_BY] = 0
      if kind == MLK_EPISODE
        g.u32[o + MG_TITLE] = ml_i(k, MI_GROUP)
      end
      if kind == MLK_SONG
        g.u32[o + MG_TITLE] = ml_i(k, MI_GROUP)
        g.u32[o + MG_BY] = ml_who(k)
      end
      g.u32[o + MG_YEAR] = ml_i(k, MI_YEAR)
      g.u32[o + MG_PARTS] = 1
    else
      o = c * 8
      g.u32[o + MG_COUNT] = g.u32[o + MG_COUNT] + 1
      if ml_i(k, MI_PART) != ml_i(last, MI_PART)
        g.u32[o + MG_PARTS] = g.u32[o + MG_PARTS] + 1
      end
      if g.u32[o + MG_YEAR] == 0
        g.u32[o + MG_YEAR] = ml_i(k, MI_YEAR)
      end
    end
    last = k
  end
  ml_set(ML_GN, c + 1)
endfn

; the group thing k is in
fn ml_groupof k:i64 -> i64
  n = ml_get(ML_GN)
  m = ml_get(ML_N)
  at = 0 - 1
  for i 0 m
    if ml_x(i) == k
      at = i
    end
  end
  for g 0 n
    f = ml_g(g, MG_FIRST)
    if at >= f
      if at < f + ml_g(g, MG_COUNT)
        ret g
      end
    end
  end
  ret 0 - 1
endfn

; the thing after k in its group, dir 1, or before it, -1; -1 when there is none
fn ml_next k:i64 dir:i64 -> i64
  g = ml_groupof(k)
  if g < 0
    ret 0 - 1
  end
  f = ml_g(g, MG_FIRST)
  n = ml_g(g, MG_COUNT)
  for i 0 n
    if ml_x(f + i) == k
      j = i + dir
      if j < 0
        ret 0 - 1
      end
      if j >= n
        ret 0 - 1
      end
      ret ml_x(f + j)
    end
  end
  ret 0 - 1
endfn

; the picture of thing k that lies beside it as a file of its own, 0 none: its own, its folder's, or that of the folder above when it
; lies in a season's folder or a disc's. A picture inside the file is at MI_ART
fn ml_picture k:i64 -> i64
  p = ml_i(k, MI_PIC)
  if p != 0
    ret p
  end
  c = static MLC
  d = ml_i(k, MI_DIR)
  if d < 8192
    if c.u32[d] != 0
      ret c.u32[d]
    end
  end
  if ml_i(k, MI_KIND) == MLK_EPISODE
    d = vfs_parent(d)
    if d > 0
      if d < 8192
        ret c.u32[d]
      end
    end
  end
  ret 0
endfn

; what to go on with. out: two numbers each, the thing and when it was last used; how many
fn ml_carry what:i64 out:buf -> i64
  n = 0
  most = len(out) / 16
  gn = ml_get(ML_GN)
  for g 0 gn
    kind = ml_g(g, MG_KIND)
    k = 0 - 1
    when = 0
    look = 0
    if what == 1
      if kind <= MLK_OWN
        look = 1
      end
    end
    if what == 2
      if kind == MLK_SONG
        look = 1
      end
    end
    if look != 0
      f = ml_g(g, MG_FIRST)
      c = ml_g(g, MG_COUNT)
      z = f + c
      for i f z
        j = ml_x(i)
        t = ml_far(j, MW_WHEN)
        if ml_i(j, MI_LINE) != 0
          if t >= when
            if ml_far(j, MW_POS) + ml_far(j, MW_TIMES) != 0
              k = j
              when = t
            end
          end
        end
      end
      if k >= 0
        if ml_far(k, MW_POS) == 0
          ; it was seen to the end: the next one, when that has not been
          k = ml_next(k, 1)
          if k >= 0
            if ml_far(k, MW_TIMES) != 0
              if what == 1
                k = 0 - 1
              end
            end
          end
        end
      end
    end
    if k >= 0
      n = ml_into(out, n, most, k, when)
    end
  end
  ret n
endfn

; the thing into the list, the last used first
fn ml_into out:buf n:i64 most:i64 k:i64 when:i64 -> i64
  i = n
  while i > 0
    if out.u64[i * 2 - 1] >= when
      break
    end
    if i < most
      out.u64[i * 2] = out.u64[i * 2 - 2]
      out.u64[i * 2 + 1] = out.u64[i * 2 - 1]
    end
    i -= 1
  end
  if i >= most
    ret n
  end
  out.u64[i * 2] = k
  out.u64[i * 2 + 1] = when
  ret imin(n + 1, most)
endfn
