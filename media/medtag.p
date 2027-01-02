; media/medtag.p: what a song's or a film's file says about itself, read a few KB at a time: who it is by, how long it lasts, where its
; picture lies. For a library of hundreds of files: nothing is decoded, and the decoders (media/snd.p, media/film.p), which hold the file
; that plays, are not touched. Compact P-Type. Every name here starts with mt_ or MT.
;   The program brings   mt_pull(off, n) -> got   up to n bytes (4032 at most) of the file from off into MTIN
;   k = mt_read(size)    what it is: 0 nothing this knows, else MT_MP3, MT_FLAC, MT_OGG, MT_WAV, MT_MP4, MT_MPG
;   MTT                  the title, the artist, the album, the artist of the whole album: 128 bytes each, UTF-8, ended by a zero
;   mt_get(MT_...)       the track, the disc and the year (0 unknown), the length in ms (0 unknown), the cover's place and size
;                        in the file (0 none), and for a film its size in dots, whether it has sound and written words
; Every place a file names is checked against its size, and every walk ends after a number of steps.
; tests/test_media_tags.py holds it against files ffmpeg writes and against damaged ones.
const MT_MP3 1
const MT_FLAC 2
const MT_OGG 3
const MT_WAV 4
const MT_MP4 5
const MT_MPG 6
const MT_KIND 0
const MT_TRACK 1
const MT_DISC 2
const MT_YEAR 3
const MT_MS 4
const MT_ART 5
const MT_ARTN 6
const MT_W 7
const MT_H 8
const MT_SND 9
const MT_SUBS 10
const MT_SIZE 11
const MT_WAT 12       ; the window: where in the file it starts, and its bytes
const MT_WN 13
const MT_LEN 14       ; bytes of the four texts (14 to 17)
const MT_UNS 18       ; an ID3 tag whose FF 00 stands for FF
const MT_HOLD 19      ; of a letter that takes two halves, the first
const MT_OAT 20       ; an Ogg file is walked along: where, the end of this page's bytes
const MT_OEND 21
const MT_OBAD 22
const MT_RATE 23
const MT_PULLS 24     ; how often the file was read from
const MT_CHAP 25      ; where the list of chapters is in an MP4, and its bytes
const MT_CHAPN 26
static MTS 256
static MTT 512
static MTIN 4096
; the chapters: when each begins, in ms, and its name, 56 bytes ended by a zero
static MTC 2048

fn mt_get i:i64 -> i64
  s = static MTS
  ret s.u64[i]
endfn

fn mt_set i:i64 v:i64
  s = static MTS
  s.u64[i] = v
endfn

; the byte at p of the file, 0 outside it
fn mt_u8 p:i64 -> i64
  b = static MTIN
  o = p - mt_get(MT_WAT)
  if o >= 0
    if o < mt_get(MT_WN)
      ret b[o]
    end
  end
  if p < 0
    ret 0
  end
  if p >= mt_get(MT_SIZE)
    ret 0
  end
  n = mt_pull(p, imin(mt_get(MT_SIZE) - p, 4032))
  mt_set(MT_PULLS, mt_get(MT_PULLS) + 1)
  mt_set(MT_WAT, p)
  mt_set(MT_WN, clamp(n, 0, 4032))
  if n <= 0
    ret 0
  end
  ret b[0]
endfn

; 1 when v is one of the three
fn mt_any v:i64 a:i64 b:i64 c:i64 -> i64
  if v == a
    ret 1
  end
  if v == b
    ret 1
  end
  if v == c
    ret 1
  end
  ret 0
endfn

fn mt_be p:i64 n:i64 -> i64
  v = 0
  for i 0 n
    v = (v << 8) | mt_u8(p + i)
  end
  ret v
endfn

fn mt_le p:i64 n:i64 -> i64
  v = 0
  for i 0 n
    v |= mt_u8(p + i) << (i * 8)
  end
  ret v
endfn

; ---------------------------------------------------------------- texts
; one letter at the end of text t
fn mt_ch t:i64 c:i64
  o = static MTT
  n = mt_get(MT_LEN + t)
  if n > 122
    ret
  end
  if c < 32
    c = 32
  end
  q = t * 128 + n
  if c < 0x80
    o[q] = c
    n += 1
  else
    if c < 0x800
      o[q] = 0xc0 | (c >> 6)
      o[q + 1] = 0x80 | (c & 63)
      n += 2
    else
      if c < 0x10000
        o[q] = 0xe0 | (c >> 12)
        o[q + 1] = 0x80 | ((c >> 6) & 63)
        o[q + 2] = 0x80 | (c & 63)
        n += 3
      else
        o[q] = 0xf0 | ((c >> 18) & 7)
        o[q + 1] = 0x80 | ((c >> 12) & 63)
        o[q + 2] = 0x80 | ((c >> 6) & 63)
        o[q + 3] = 0x80 | (c & 63)
        n += 4
      end
    end
  end
  o[t * 128 + n] = 0
  mt_set(MT_LEN + t, n)
endfn

fn mt_clear t:i64
  o = static MTT
  o[t * 128] = 0
  mt_set(MT_LEN + t, 0)
  mt_set(MT_HOLD, 0)
endfn

; spaces at the end go
fn mt_trim t:i64
  o = static MTT
  n = mt_get(MT_LEN + t)
  while n > 0
    if o[t * 128 + n - 1] != 32
      break
    end
    n -= 1
  end
  o[t * 128 + n] = 0
  mt_set(MT_LEN + t, n)
endfn

; the length of the UTF-8 letter at p, and the letter: letter * 8 + length. A byte that begins none is taken as Latin-1
fn mt_utf8 p:i64 left:i64 -> i64
  c = mt_u8(p)
  k = 1
  v = c
  if c >= 0xc2
    if c < 0xe0
      k = 2
      v = c & 31
    else
      if c < 0xf0
        k = 3
        v = c & 15
      else
        if c < 0xf5
          k = 4
          v = c & 7
        end
      end
    end
  end
  if k > left
    ret c * 8 + 1
  end
  for i 1 k
    d = mt_u8(p + i)
    if d & 0xc0 != 0x80
      ret c * 8 + 1
    end
    v = (v << 6) | (d & 63)
  end
  ret v * 8 + k
endfn

; the n bytes at p as text t. how: 0 Latin-1, 1 UTF-16 with a mark in front that says which byte is first, 2 UTF-16 with the high byte
; first, 3 UTF-8 (the numbers of an ID3 tag)
fn mt_text t:i64 p:i64 n:i64 how:i64
  mt_clear(t)
  n = imin(n, 1024)
  i = 0
  little = 0
  uns = 0
  if how == 1
    little = 1
    uns = mt_get(MT_UNS)
  end
  while i < n
    if mt_get(MT_LEN + t) > 120
      break
    end
    if how == 0
      c = mt_u8(p + i)
      if c == 0
        break
      end
      mt_ch(t, c)
      i += 1
    else
      if how == 3
        r = mt_utf8(p + i, n - i)
        if r >> 3 == 0
          break
        end
        mt_ch(t, r >> 3)
        i += r & 7
      else
        a = mt_u8(p + i)
        i += 1
        if uns != 0
          if a == 255
            if mt_u8(p + i) == 0
              i += 1
            end
          end
        end
        b = mt_u8(p + i)
        i += 1
        if uns != 0
          if b == 255
            if mt_u8(p + i) == 0
              i += 1
            end
          end
        end
        c = a * 256 + b
        if little == 1
          c = b * 256 + a
        end
        if c == 0
          break
        end
        if c == 0xfffe
          little = 1 - little
        else
          if c != 0xfeff
            mt_wide(t, c)
          end
        end
      end
    end
  end
  mt_trim(t)
endfn

; half a letter of UTF-16, or a whole one
fn mt_wide t:i64 c:i64
  if c >= 0xd800
    if c < 0xdc00
      mt_set(MT_HOLD, c)
      ret
    end
    if c < 0xe000
      h = mt_get(MT_HOLD)
      if h != 0
        mt_ch(t, 0x10000 + ((h - 0xd800) << 10) + c - 0xdc00)
      end
      mt_set(MT_HOLD, 0)
      ret
    end
  end
  mt_ch(t, c)
endfn

; the number at the start of text t ("3/12", "2019-05-01")
fn mt_num t:i64 -> i64
  o = static MTT
  v = 0
  for i 0 9
    c = o[t * 128 + i]
    if c < 48
      break
    end
    if c > 57
      break
    end
    v = v * 10 + c - 48
  end
  ret v
endfn

; a text that says a number: read into text 3 and put back
static MTK 128
fn mt_number k:i64 p:i64 n:i64 how:i64
  o = static MTT
  b = static MTK
  for i 0 128
    b[i] = o[384 + i]
  end
  l = mt_get(MT_LEN + 3)
  mt_text(3, p, n, how)
  v = mt_num(3)
  for i 0 128
    o[384 + i] = b[i]
  end
  mt_set(MT_LEN + 3, l)
  if k == MT_YEAR
    if v > 9999
      v = v / 10000
    end
  end
  if v > 0
    mt_set(k, v)
  end
endfn

; ---------------------------------------------------------------- ID3
fn mt_sync p:i64 -> i64
  ret ((mt_u8(p) & 127) << 21) | ((mt_u8(p + 1) & 127) << 14) | ((mt_u8(p + 2) & 127) << 7) | (mt_u8(p + 3) & 127)
endfn

; where the picture's bytes start in the body of a picture frame at p, n bytes; ver: the tag's version
fn mt_pic p:i64 n:i64 ver:i64
  e = p + n
  how = mt_u8(p)
  q = p + 1
  if ver == 2
    q += 3
  else
    for i 0 64
      q += 1
      if mt_u8(q - 1) == 0
        break
      end
    end
  end
  ; the kind: 3 is the front; another one is taken while there is none
  front = mt_u8(q)
  q += 1
  two = 0
  if how == 1
    two = 1
  end
  if how == 2
    two = 1
  end
  for i 0 512
    if two == 1
      q += 2
      if mt_be(q - 2, 2) == 0
        break
      end
    else
      q += 1
      if mt_u8(q - 1) == 0
        break
      end
    end
  end
  if q >= e
    ret
  end
  if front != 3
    if mt_get(MT_ARTN) != 0
      ret
    end
  end
  mt_set(MT_ART, q)
  mt_set(MT_ARTN, e - q)
endfn

; what the frame says: a small number for the ones read. Version 2.2 names them with three letters
fn mt_frame id:i64 -> i64
  if mt_any(id, 0x54543200, 0x54495432, 0x54495432) != 0
    ret 1
  end
  if mt_any(id, 0x54503100, 0x54504531, 0x54504531) != 0
    ret 2
  end
  if mt_any(id, 0x54414c00, 0x54414c42, 0x54414c42) != 0
    ret 3
  end
  if mt_any(id, 0x54503200, 0x54504532, 0x54504532) != 0
    ret 4
  end
  if mt_any(id, 0x54524b00, 0x5452434b, 0x5452434b) != 0
    ret 5
  end
  if mt_any(id, 0x54504100, 0x54504f53, 0x54504f53) != 0
    ret 6
  end
  if mt_any(id, 0x54594500, 0x54594552, 0x54445243) != 0
    ret 7
  end
  if mt_any(id, 0x50494300, 0x41504943, 0x41504943) != 0
    ret 8
  end
  ret 0
endfn

; the tag at p; where the file goes on after it
fn mt_id3 p:i64 -> i64
  if mt_be(p, 3) != 0x494433
    ret p
  end
  ver = mt_u8(p + 3)
  flags = mt_u8(p + 5)
  e = p + 10 + mt_sync(p + 6)
  mt_set(MT_UNS, (flags >> 7) & 1)
  q = p + 10
  if flags & 64 != 0
    if ver == 4
      q += mt_sync(q)
    else
      if ver == 3
        q += mt_be(q, 4) + 4
      end
    end
  end
  hl = 10
  if ver == 2
    hl = 6
  end
  for turn 0 400
    if q + hl >= e
      break
    end
    id = 0
    n = 0
    if ver == 2
      id = mt_be(q, 3) << 8
      n = mt_be(q + 3, 3)
    else
      id = mt_be(q, 4)
      n = mt_be(q + 4, 4)
      if ver == 4
        n = mt_sync(q + 4)
      end
    end
    if id == 0
      break
    end
    b = q + hl
    n = imin(n, e - b)
    if n > 1
      k = mt_frame(id)
      if ver == 4
        if mt_u8(q + 9) & 1 != 0
          ; the frame begins with its length once more
          b += 4
          n -= 4
        end
      end
      how = mt_u8(b)
      if k >= 1
        if k <= 4
          mt_text(k - 1, b + 1, n - 1, how)
        else
          if k == 8
            mt_pic(b, n, ver)
          else
            mt_number(MT_TRACK + k - 5, b + 1, n - 1, how)
          end
        end
      end
    end
    q = b + imax(n, 0)
  end
  ret imin(e, mt_get(MT_SIZE))
endfn

; the old tag in the last 128 bytes, for what the new one did not say
fn mt_id3v1
  p = mt_get(MT_SIZE) - 128
  if p < 0
    ret
  end
  if mt_be(p, 3) != 0x544147
    ret
  end
  for t 0 3
    if mt_get(MT_LEN + t) == 0
      mt_text(t, p + 3 + t * 30, 30, 0)
    end
  end
  if mt_get(MT_YEAR) == 0
    mt_number(MT_YEAR, p + 93, 4, 0)
  end
  if mt_get(MT_TRACK) == 0
    if mt_u8(p + 125) == 0
      mt_set(MT_TRACK, mt_u8(p + 126))
    end
  end
endfn

; ---------------------------------------------------------------- MP3
; kbit a second: layers 1, 2, 3 of version 1, then layer 1 and layers 2 and 3 of the slower ones
table MT_BR 0 32 64 96 128 160 192 224 256 288 320 352 384 416 448 0 0 32 48 56 64 80 96 112 128 160 192 224 256 320 384 0 0 32 40 48 56 64 80 96 112 128 160 192 224 256 320 0 0 32 48 56 64 80 96 112 128 144 160 176 192 224 256 0 0 8 16 24 32 40 48 56 64 80 96 112 128 144 160 0
table MT_SR 44100 48000 32000 0

fn mt_mp3 p:i64 -> i64
  size = mt_get(MT_SIZE)
  at = 0 - 1
  for i 0 8192
    if at < 0
      if p + i + 4 < size
        if mt_u8(p + i) == 255
          h = mt_be(p + i, 4)
          if mt_head(h) != 0
            ; another one where this one says it ends, or it was chance
            if mt_head(mt_be(p + i + mt_step(h), 4)) == mt_head(h)
              at = p + i
            end
          end
        end
      end
    end
  end
  if at < 0
    ret 0
  end
  h = mt_be(at, 4)
  rate = mt_rate(h)
  each = mt_each(h)
  ; the word Xing stands behind the side information
  side = 32
  if (h >> 19) & 3 != 3
    side = 17
  end
  if (h >> 6) & 3 == 3
    side = side / 2 + 1
  end
  frames = 0
  x = at + 4 + side
  w = mt_be(x, 4)
  if mt_any(w, 0x58696e67, 0x496e666f, 0x496e666f) != 0
    if mt_u8(x + 7) & 1 != 0
      frames = mt_be(x + 8, 4)
    end
  end
  if mt_be(at + 36, 4) == 0x56425249
    frames = mt_be(at + 50, 4)
  end
  if frames > 0
    mt_set(MT_MS, frames * each * 1000 / rate)
  else
    end = size
    if mt_be(size - 128, 3) == 0x544147
      end = size - 128
    end
    mt_set(MT_MS, (end - at) * 8 / imax(mt_kbit(h), 1))
  end
  mt_set(MT_SND, 1)
  ret MT_MP3
endfn

; what stays the same in every block of a file: 0 when this is no block's head
fn mt_head h:i64 -> i64
  if h & 0xffe00000 != 0xffe00000
    ret 0
  end
  if (h >> 19) & 3 == 1
    ret 0
  end
  if (h >> 17) & 3 == 0
    ret 0
  end
  b = (h >> 12) & 15
  if b * (b - 15) == 0
    ret 0
  end
  if (h >> 10) & 3 == 3
    ret 0
  end
  ret h & 0xfffe0c00
endfn

fn mt_rate h:i64 -> i64
  r = MT_SR((h >> 10) & 3)
  v = (h >> 19) & 3
  if v == 2
    r = r / 2
  end
  if v == 0
    r = r / 4
  end
  ret imax(r, 1)
endfn

fn mt_kbit h:i64 -> i64
  lay = 4 - ((h >> 17) & 3)
  row = lay - 1
  if (h >> 19) & 3 != 3
    row = 3
    if lay > 1
      row = 4
    end
  end
  ret MT_BR(row * 16 + ((h >> 12) & 15))
endfn

; frames of sound in a block
fn mt_each h:i64 -> i64
  lay = 4 - ((h >> 17) & 3)
  if lay == 1
    ret 384
  end
  if lay == 3
    if (h >> 19) & 3 != 3
      ret 576
    end
  end
  ret 1152
endfn

; bytes of the block
fn mt_step h:i64 -> i64
  pad = (h >> 9) & 1
  lay = 4 - ((h >> 17) & 3)
  if lay == 1
    ret (12000 * mt_kbit(h) / mt_rate(h) + pad) * 4
  end
  ret mt_each(h) / 8 * 1000 * mt_kbit(h) / mt_rate(h) + pad
endfn

; ---------------------------------------------------------------- Vorbis comments, in FLAC and in Ogg
; the small number of a comment's name: n bytes at p up to its '='; the names in any size of letter
static MTKEY 32
fn mt_key -> i64
  k = static MTKEY
  a = k.u64[0]
  b = k.u64[1]
  if a == 0x454c544954
    ret 1
  end
  if a == 0x545349545241
    ret 2
  end
  if a == 0x4d55424c41
    ret 3
  end
  if a == 0x52414d55424c41
    ret 0
  end
  if a == 0x5452414d55424c41
    ; ALBUMARTIST
    if b == 0x545349
      ret 4
    end
  end
  if a == 0x4152204d55424c41
    ret 0
  end
  if a == 0x5241204d55424c41
    ; ALBUM ARTIST
    if b == 0x54534954
      ret 4
    end
  end
  if a == 0x4d554e4b43415254
    if b == 0x524542
      ret 5
    end
  end
  if a == 0x424d554e43534944
    if b == 0x5245
      ret 6
    end
  end
  if a == 0x45544144
    ret 7
  end
  if a == 0x52414559
    ret 7
  end
  ret 0
endfn

fn mt_said k:i64 p:i64 n:i64
  if k == 0
    ret
  end
  if k <= 4
    mt_text(k - 1, p, n, 3)
  else
    mt_number(MT_TRACK + k - 5, p, n, 3)
  end
endfn

; the comments of a FLAC file, n bytes at p
fn mt_notes p:i64 n:i64
  e = p + n
  q = p + 4 + mt_le(p, 4)
  many = imin(mt_le(q, 4), 400)
  q += 4
  k = static MTKEY
  for c 0 many
    if q + 4 > e
      break
    end
    l = mt_le(q, 4)
    q += 4
    if l > e - q
      break
    end
    k.u64[0] = 0
    k.u64[1] = 0
    sign = 0 - 1
    for i 0 16
      if sign < 0
        if i < l
          b = mt_u8(q + i)
          if b == 61
            sign = i
          else
            if b >= 97
              b -= 32
            end
            k[i] = b
          end
        end
      end
    end
    if sign > 0
      mt_said(mt_key(), q + sign + 1, l - sign - 1)
    end
    q += l
  end
endfn

fn mt_flac p:i64 -> i64
  if mt_be(p, 4) != 0x664c6143
    ret 0
  end
  q = p + 4
  for turn 0 200
    h = mt_u8(q)
    n = mt_be(q + 1, 3)
    b = q + 4
    k = h & 127
    if k == 0
      rate = mt_be(b + 10, 3) >> 4
      all = mt_be(b + 13, 5) & 0xfffffffff
      mt_set(MT_MS, all * 1000 / imax(rate, 1))
    end
    if k == 4
      mt_notes(b, n)
    end
    if k == 6
      kind = mt_be(b, 4)
      o = b + 8 + mt_be(b + 4, 4)
      o += 4 + mt_be(o, 4) + 16
      l = mt_be(o, 4)
      o += 4
      if o + l <= mt_get(MT_SIZE)
        if mt_get(MT_ARTN) == 0
          kind = 3
        end
        if kind == 3
          mt_set(MT_ART, o)
          mt_set(MT_ARTN, l)
        end
      end
    end
    q = b + n
    if h & 128 != 0
      break
    end
    if q >= mt_get(MT_SIZE)
      break
    end
  end
  mt_set(MT_SND, 1)
  ret MT_FLAC
endfn

; ---------------------------------------------------------------- Ogg
; the page at p: where its bytes start goes to MT_OAT, where they end to MT_OEND; 0 when there is no page
fn mt_page p:i64 -> i64
  if mt_be(p, 4) != 0x4f676753
    mt_set(MT_OBAD, 1)
    ret 0
  end
  n = mt_u8(p + 26)
  s = 0
  for i 0 n
    s += mt_u8(p + 27 + i)
  end
  mt_set(MT_OAT, p + 27 + n)
  mt_set(MT_OEND, p + 27 + n + s)
  ret 1
endfn

; the next byte of the stream, over the heads of the pages
fn mt_onext -> i64
  for turn 0 4
    p = mt_get(MT_OAT)
    if p < mt_get(MT_OEND)
      mt_set(MT_OAT, p + 1)
      ret mt_u8(p)
    end
    if mt_get(MT_OBAD) != 0
      ret 0
    end
    x = mt_page(mt_get(MT_OEND))
  end
  ret 0
endfn

fn mt_ole n:i64 -> i64
  v = 0
  for i 0 n
    v |= mt_onext() << (i * 8)
  end
  ret v
endfn

; n bytes further
fn mt_oskip n:i64
  for turn 0 4000
    if n <= 0
      break
    end
    if mt_get(MT_OBAD) != 0
      break
    end
    have = mt_get(MT_OEND) - mt_get(MT_OAT)
    if have <= 0
      x = mt_page(mt_get(MT_OEND))
    else
      k = imin(have, n)
      mt_set(MT_OAT, mt_get(MT_OAT) + k)
      n -= k
    end
  end
endfn

; a comment's words are gathered here when they lie over the edge of a page; short ones never do in files met so far, so a comment
; that does is read as far as the page goes
fn mt_ogg -> i64
  mt_set(MT_OBAD, 0)
  if mt_page(0) == 0
    ret 0
  end
  p = mt_get(MT_OAT)
  rate = 0
  opus = 0
  if mt_be(p, 4) == 0x01766f72
    rate = mt_le(p + 12, 4)
  end
  if mt_be(p, 4) == 0x4f707573
    rate = 48000
    opus = 1
  end
  if rate == 0
    ret 0
  end
  mt_set(MT_OAT, mt_get(MT_OEND))
  mt_oskip(7 + opus)
  mt_oskip(mt_ole(4))
  many = imin(mt_ole(4), 400)
  k = static MTKEY
  for c 0 many
    if mt_get(MT_OBAD) != 0
      break
    end
    l = mt_ole(4)
    k.u64[0] = 0
    k.u64[1] = 0
    i = 0
    sign = 0
    while i < imin(l, 16)
      b = mt_onext()
      i += 1
      if b == 61
        sign = 1
        break
      end
      if b >= 97
        b -= 32
      end
      k[i - 1] = b
    end
    if sign == 1
      w = mt_key()
      if w != 0
        mt_said(w, mt_get(MT_OAT), imin(l - i, mt_get(MT_OEND) - mt_get(MT_OAT)))
      end
    end
    mt_oskip(l - i)
  end
  ; the length stands in the last page
  size = mt_get(MT_SIZE)
  at = size - 27
  low = imax(size - 65400, 0)
  while at >= low
    ; backwards, a window at a time
    w0 = imax(at - 4000, low)
    hit = 0 - 1
    i = w0
    while i <= at
      if mt_u8(i) == 0x4f
        if mt_be(i, 4) == 0x4f676753
          hit = i
        end
      end
      i += 1
    end
    if hit >= 0
      g = mt_le(hit + 6, 8)
      if g > 0
        mt_set(MT_MS, g * 1000 / imax(rate, 1))
      end
      break
    end
    at = w0 - 1
  end
  mt_set(MT_SND, 1)
  ret MT_OGG
endfn

; ---------------------------------------------------------------- WAV
fn mt_wav -> i64
  if mt_be(0, 4) != 0x52494646
    ret 0
  end
  if mt_be(8, 4) != 0x57415645
    ret 0
  end
  q = 12
  per = 0
  for turn 0 100
    if q + 8 > mt_get(MT_SIZE)
      break
    end
    id = mt_be(q, 4)
    n = mt_le(q + 4, 4)
    b = q + 8
    if id == 0x666d7420
      per = mt_le(b + 8, 4)
    end
    if id == 0x64617461
      mt_set(MT_MS, imin(n, mt_get(MT_SIZE) - b) * 1000 / imax(per, 1))
    end
    if id == 0x4c495354
      if mt_be(b, 4) == 0x494e464f
        mt_info(b + 4, b + n)
      end
    end
    q = b + n + (n & 1)
  end
  mt_set(MT_SND, 1)
  ret MT_WAV
endfn

fn mt_info q:i64 e:i64
  for turn 0 100
    if q + 8 > e
      break
    end
    id = mt_be(q, 4)
    n = mt_le(q + 4, 4)
    b = q + 8
    n = imin(n, imax(e - b, 0))
    if id == 0x494e414d
      mt_text(0, b, n, 3)
    end
    if id == 0x49415254
      mt_text(1, b, n, 3)
    end
    if id == 0x49505244
      mt_text(2, b, n, 3)
    end
    if mt_any(id, 0x49545243, 0x4950524b, 0x4954524b) != 0
      mt_number(MT_TRACK, b, n, 3)
    end
    if id == 0x49435244
      mt_number(MT_YEAR, b, n, 3)
    end
    q = b + n + (n & 1)
  end
endfn

; ---------------------------------------------------------------- MP4
; 1 when the box holds boxes that are looked into
fn mt_inside id:i64 -> i64
  if mt_any(id, 0x6d6f6f76, 0x7472616b, 0x6d646961) != 0
    ret 1
  end
  if mt_any(id, 0x75647461, 0x696c7374, 0x696c7374) != 0
    ret 1
  end
  ret 0
endfn

; a word of the file's own list: its box id, its body at b, n bytes. In it stands a box `data`, with what kind of value it is
fn mt_item id:i64 b:i64 n:i64
  if mt_be(b + 4, 4) != 0x64617461
    ret
  end
  l = imin(mt_be(b, 4), n) - 16
  v = b + 16
  if l <= 0
    ret
  end
  if id == 0xa96e616d
    mt_text(0, v, l, 3)
  end
  if id == 0xa9415254
    mt_text(1, v, l, 3)
  end
  if id == 0xa9616c62
    mt_text(2, v, l, 3)
  end
  if id == 0x61415254
    mt_text(3, v, l, 3)
  end
  if id == 0xa9646179
    mt_number(MT_YEAR, v, l, 3)
  end
  if id == 0x74726b6e
    mt_set(MT_TRACK, mt_be(v + 2, 2))
  end
  if id == 0x6469736b
    mt_set(MT_DISC, mt_be(v + 2, 2))
  end
  if id == 0x636f7672
    if v + l <= mt_get(MT_SIZE)
      mt_set(MT_ART, v)
      mt_set(MT_ARTN, l)
    end
  end
endfn

fn mt_mp4 -> i64
  if mt_be(4, 4) != 0x66747970
    if mt_be(4, 4) != 0x6d6f6f76
      ret 0
    end
  end
  size = mt_get(MT_SIZE)
  q = 0
  list = 0
  tw = 0
  th = 0
  for turn 0 4000
    if q + 8 > size
      break
    end
    n = mt_be(q, 4)
    id = mt_be(q + 4, 4)
    b = q + 8
    if n == 1
      n = mt_be(q + 8, 8)
      b = q + 16
    end
    if n == 0
      n = size - q
    end
    if n < b - q
      break
    end
    e = q + n
    if e < q
      break
    end
    into = mt_inside(id)
    if id == 0x696c7374
      list = e
    end
    if id == 0x6d657461
      ; in an MP4 four bytes stand before its boxes, in a .mov none
      into = 1
      if mt_be(b + 4, 4) != 0x68646c72
        b += 4
      end
    end
    if id == 0x6d766864
      if mt_u8(b) == 1
        mt_long(mt_be(b + 24, 8), mt_be(b + 20, 4))
      else
        mt_long(mt_be(b + 16, 4), mt_be(b + 12, 4))
      end
    end
    if id == 0x6368706c
      mt_set(MT_CHAP, b)
      mt_set(MT_CHAPN, e - b)
    end
    if id == 0x746b6864
      tw = mt_be(e - 8, 4) >> 16
      th = mt_be(e - 4, 4) >> 16
    end
    if id == 0x68646c72
      k = mt_be(b + 8, 4)
      if k == 0x76696465
        if mt_get(MT_W) == 0
          mt_set(MT_W, tw)
          mt_set(MT_H, th)
        end
      end
      if k == 0x736f756e
        mt_set(MT_SND, 1)
      end
      if mt_any(k, 0x7362746c, 0x74657874, 0x73756274) != 0
        mt_set(MT_SUBS, mt_get(MT_SUBS) + 1)
      end
    end
    if q < list
      if into == 0
        mt_item(id, b, e - b)
      end
    end
    if into == 1
      q = b
    else
      q = e
    end
  end
  ret MT_MP4
endfn

; the chapters of the film mt_read has just read into MTC; how many, 32 at most
fn mt_chapters -> i64
  p = mt_get(MT_CHAP)
  if p == 0
    ret 0
  end
  e = p + mt_get(MT_CHAPN)
  q = p + 4
  if mt_u8(p) != 0
    q += 4
  end
  n = imin(mt_u8(q), 32)
  q += 1
  c = static MTC
  o = static MTT
  k = 0
  for i 0 n
    if q + 9 <= e
      l = mt_u8(q + 8)
      mt_text(0, q + 9, l, 3)
      c.u64[k * 8] = mt_be(q, 8) / 10000
      m = mt_get(MT_LEN)
      if m > 55
        m = 55
        while m > 0
          if o[m] & 0xc0 != 0x80
            break
          end
          m -= 1
        end
      end
      while m > 0
        if o[m - 1] != 32
          break
        end
        m -= 1
      end
      for j 0 m
        c.u8[k * 64 + 8 + j] = o[j]
      end
      c.u8[k * 64 + 8 + m] = 0
      k += 1
      q += 9 + l
    end
  end
  ret k
endfn

fn mt_long all:i64 each:i64
  if each > 0
    mt_set(MT_MS, all / each * 1000 + all % each * 1000 / each)
  end
endfn

; ----------------------------------------------------------------
fn mt_read size:i64 -> i64
  for i 0 32
    mt_set(i, 0)
  end
  for t 0 4
    mt_clear(t)
  end
  mt_set(MT_SIZE, size)
  if size < 64
    ret 0
  end
  k = mt_mp4()
  if k == 0
    k = mt_wav()
  end
  if k == 0
    k = mt_ogg()
  end
  if k == 0
    b = mt_be(0, 4)
    if mt_any(b, 0x1ba, 0x1b3, 0x1b3) != 0
      k = MT_MPG
    end
  end
  if k == 0
    p = 0
    ; two tags in a row are met
    for turn 0 3
      p = mt_id3(p)
    end
    k = mt_flac(p)
    if k == 0
      k = mt_mp3(p)
      if k != 0
        mt_id3v1()
      end
    end
  end
  mt_set(MT_KIND, k)
  ret k
endfn
