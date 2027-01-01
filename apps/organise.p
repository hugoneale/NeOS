; apps/organise.p: which files belong together. Files gives it the names, kinds and months of what is chosen and gets folders back.
; It only decides: it opens no file, moves nothing and needs no language model, so the same files always give the same folders.
;   By what they are about: names that share a word go together, the word most of them share first. Words that say nothing (a camera's
;   IMG, copy, final, the, und ...) and numbers do not count, and invoice and invoices are one word. Pictures that share no word go
;   to one folder. A file it is not sure about stays where it is.
;   By kind, by month: one folder for each. A folder never moves, and a kind it does not know stays.
; or_begin, or_add for each entry of the choice, or_run; then or_of says the group of an entry (-1: it stays), or_gkind, or_gval and
; or_gname say what a group is, or_taken and or_dirid whether the place has a folder or a file of that name already.
; The caller lists all folders and files of the place with or_seen first, so that a new name is never one that is taken.
const OR_MAX 2048        ; entries of a choice, as many as one Undo takes back (FU_MAX)
const OR_NAME 256        ; bytes kept of a name
const OR_WMAX 16384      ; words in all names together
const OR_GMAX 24         ; folders; what would need more stays
const OR_SMAX 1024       ; folders and files of the place that are remembered
const OR_ABOUT 1
const OR_KIND 2
const OR_MONTH 3
; kinds of a file. 0: not known
const OR_K_PIC 1
const OR_K_DOC 2
const OR_K_SND 3
const OR_K_VID 4
const OR_K_ZIP 5
const OR_K_DIR 6
; what a group stands for
const OR_G_WORD 1        ; or_gname has the word
const OR_G_KIND 2        ; or_gval is an OR_K_
const OR_G_MONTH 3       ; or_gval is year * 12 + month (0 to 11)
const OR_G_NAME 4        ; the user named it: or_gname has the name
static ORN 524288        ; the names, OR_NAME each
static ORE 65536         ; for each entry four words: length of its name, kind, month, group + 1
static ORW 524288        ; the words, four each: hash, entry, where it begins | its length << 16, the word it is one with (its first)
static ORC 131072        ; for each word that is the first of its kind: how many entries that are still free have it
static ORH 262144        ; hash table: a word + 1
static ORG 1024          ; the groups, four words each: what, value, entries, the word
static ORS 65536         ; names of the place, 64 bytes each
static ORQ 16384         ; for each of them: length | (it is a folder) << 16, its entry in the caller's words
static ORU 1536          ; the names the user gave, 64 bytes for each group
static ORB 64            ; 0 entries, 1 words, 2 groups, 3 names of the place, 4 entries that did not fit

fn orb k:i64 -> i64
  b = static ORB
  ret b.u64[k]
endfn
fn orb_set k:i64 v:i64
  b = static ORB
  b.u64[k] = v
endfn
fn or_low c:i64 -> i64
  if c >= 65
    if c <= 90
      ret c + 32
    end
  end
  ret c
endfn
; the small letter for byte c of s at i: A to Z, and the letters with marks from À to Þ, which are two bytes, the first 195
fn or_small s:buf i:i64 -> i64
  c = s[i]
  if c < 128
    r = or_low(c)
    ret r
  end
  if i > 0
    j = i - 1
    if s[j] == 195
      if c >= 128
        if c <= 158
          if c != 151
            ret c + 32
          end
        end
      end
    end
  end
  ret c
endfn
; 1 a letter (every byte above 127 is part of one), 2 a figure, 0 neither
fn or_class c:i64 -> i64
  if c >= 128
    ret 1
  end
  d = or_low(c)
  if d >= 97
    if d <= 122
      ret 1
    end
  end
  if c >= 48
    if c <= 57
      ret 2
    end
  end
  ret 0
endfn

fn or_begin
  for k 0 5
    orb_set(k, 0)
  end
endfn

; a name of the place, and what the caller calls it
fn or_seen s:buf n:i64 dir:i64 id:i64
  k = orb(3)
  if k >= OR_SMAX
    ret
  end
  if n > 64
    ret
  end
  t = static ORS
  q = static ORQ
  at = k * 64
  for i 0 n
    t[at + i] = s[i]
  end
  q.u64[k * 2] = n | (dir << 16)
  q.u64[k * 2 + 1] = id
  orb_set(3, k + 1)
endfn

; where the ending of a name begins (its dot), or its length
fn or_dot s:buf n:i64 -> i64
  i = n - 1
  while i > 0
    if s[i] == 46
      if n - i <= 9
        ret i
      end
      ret n
    end
    i -= 1
  end
  ret n
endfn
; the kind by the ending, up to four letters packed as they are read
fn or_kind s:buf n:i64 -> i64
  d = or_dot(s, n)
  m = n - d - 1
  if m < 1
    ret 0
  end
  if m > 5
    ret 0
  end
  v = 0
  for i 0 m
    j = d + 1 + i
    v = (v << 8) | or_low(s[j])
  end
  ret or_end(v)
endfn
; a further ending is one more line
fn or_end v:i64 -> i64
  if v == 0x6a7067    ; jpg
    ret OR_K_PIC
  end
  if v == 0x6a706567    ; jpeg
    ret OR_K_PIC
  end
  if v == 0x706e67    ; png
    ret OR_K_PIC
  end
  if v == 0x676966    ; gif
    ret OR_K_PIC
  end
  if v == 0x626d70    ; bmp
    ret OR_K_PIC
  end
  if v == 0x77656270    ; webp
    ret OR_K_PIC
  end
  if v == 0x737667    ; svg
    ret OR_K_PIC
  end
  if v == 0x746966    ; tif
    ret OR_K_PIC
  end
  if v == 0x74696666    ; tiff
    ret OR_K_PIC
  end
  if v == 0x68656963    ; heic
    ret OR_K_PIC
  end
  if v == 0x716f69    ; qoi
    ret OR_K_PIC
  end
  if v == 0x69636f    ; ico
    ret OR_K_PIC
  end
  if v == 0x747874    ; txt
    ret OR_K_DOC
  end
  if v == 0x6d64    ; md
    ret OR_K_DOC
  end
  if v == 0x706466    ; pdf
    ret OR_K_DOC
  end
  if v == 0x646f63    ; doc
    ret OR_K_DOC
  end
  if v == 0x646f6378    ; docx
    ret OR_K_DOC
  end
  if v == 0x6f6474    ; odt
    ret OR_K_DOC
  end
  if v == 0x727466    ; rtf
    ret OR_K_DOC
  end
  if v == 0x786c73    ; xls
    ret OR_K_DOC
  end
  if v == 0x786c7378    ; xlsx
    ret OR_K_DOC
  end
  if v == 0x6f6473    ; ods
    ret OR_K_DOC
  end
  if v == 0x637376    ; csv
    ret OR_K_DOC
  end
  if v == 0x707074    ; ppt
    ret OR_K_DOC
  end
  if v == 0x70707478    ; pptx
    ret OR_K_DOC
  end
  if v == 0x6f6470    ; odp
    ret OR_K_DOC
  end
  if v == 0x65707562    ; epub
    ret OR_K_DOC
  end
  if v == 0x68746d6c    ; html
    ret OR_K_DOC
  end
  if v == 0x68746d    ; htm
    ret OR_K_DOC
  end
  if v == 0x776176    ; wav
    ret OR_K_SND
  end
  if v == 0x6d7033    ; mp3
    ret OR_K_SND
  end
  if v == 0x6f6767    ; ogg
    ret OR_K_SND
  end
  if v == 0x666c6163    ; flac
    ret OR_K_SND
  end
  if v == 0x6d3461    ; m4a
    ret OR_K_SND
  end
  if v == 0x616163    ; aac
    ret OR_K_SND
  end
  if v == 0x6f707573    ; opus
    ret OR_K_SND
  end
  if v == 0x6d6964    ; mid
    ret OR_K_SND
  end
  if v == 0x6d7034    ; mp4
    ret OR_K_VID
  end
  if v == 0x6d6b76    ; mkv
    ret OR_K_VID
  end
  if v == 0x6d6f76    ; mov
    ret OR_K_VID
  end
  if v == 0x617669    ; avi
    ret OR_K_VID
  end
  if v == 0x7765626d    ; webm
    ret OR_K_VID
  end
  if v == 0x6d7067    ; mpg
    ret OR_K_VID
  end
  if v == 0x6d706567    ; mpeg
    ret OR_K_VID
  end
  if v == 0x6d3476    ; m4v
    ret OR_K_VID
  end
  if v == 0x7a6970    ; zip
    ret OR_K_ZIP
  end
  if v == 0x677a    ; gz
    ret OR_K_ZIP
  end
  if v == 0x746172    ; tar
    ret OR_K_ZIP
  end
  if v == 0x377a    ; 7z
    ret OR_K_ZIP
  end
  if v == 0x726172    ; rar
    ret OR_K_ZIP
  end
  if v == 0x787a    ; xz
    ret OR_K_ZIP
  end
  if v == 0x627a32    ; bz2
    ret OR_K_ZIP
  end
  if v == 0x74677a    ; tgz
    ret OR_K_ZIP
  end
  ret 0
endfn
; words that say nothing about a file, by their hash (or_hash)
fn or_empty h:i64 -> i64
  if h == 0x2b9cee187735054d    ; img
    ret 1
  end
  if h == 0x4a50171ea6a31ffe    ; dsc
    ret 1
  end
  if h == 0x69be96619561ebe3    ; dscn
    ret 1
  end
  if h == 0x69be9e619561955b    ; dscf
    ret 1
  end
  if h == 0x77e9761ae9da3351    ; pxl
    ret 1
  end
  if h == 0x7ea4019281fe611    ; mvi
    ret 1
  end
  if h == 0x68e8fa1a09fdb246    ; vid
    ret 1
  end
  if h == 0x2ab61289d098dcde    ; image
    ret 1
  end
  if h == 0x31e7a66a5149213d    ; photo
    ret 1
  end
  if h == 0x394c70f7ead70458    ; picture
    ret 1
  end
  if h == 0x5d30f17fe5b81a3f    ; foto
    ret 1
  end
  if h == 0x5ebc489d2552e9aa    ; bild
    ret 1
  end
  if h == 0x152a53bfd6ee8eca    ; screenshot
    ret 1
  end
  if h == 0xbe4c62d76910338    ; screen
    ret 1
  end
  if h == 0x46dc621ad46d3a12    ; shot
    ret 1
  end
  if h == 0x775d051f0fffbead    ; scan
    ret 1
  end
  if h == 0x11d92dce5ba6afb5    ; scanned
    ret 1
  end
  if h == 0xdaeb816f0bd2300    ; document
    ret 1
  end
  if h == 0x4aaf3f1ea10d8772    ; doc
    ret 1
  end
  if h == 0x2ad0117da6aae1e4    ; file
    ret 1
  end
  if h == 0x102879f45d29a51e    ; untitled
    ret 1
  end
  if h == 0xcdb6afda5bcb591    ; unnamed
    ret 1
  end
  if h == 0x2138d5182cb71ff8    ; new
    ret 1
  end
  if h == 0x1a0fad19f1ade8bf    ; old
    ret 1
  end
  if h == 0xbf90391464cf26c    ; copy
    ret 1
  end
  if h == 0xf84f9b62bb1de0    ; kopie
    ret 1
  end
  if h == 0x7c324d83c3350936    ; final
    ret 1
  end
  if h == 0x1641a1c9bf954ea4    ; draft
    ret 1
  end
  if h == 0x3b62c629431edb53    ; version
    ret 1
  end
  if h == 0x9e9b01d2fb92a99    ; rev
    ret 1
  end
  if h == 0x56f5c91bf3cf9db6    ; the
    ret 1
  end
  if h == 0x66f7971e32a34a4e    ; and
    ret 1
  end
  if h == 0x5cb2781e1b4a1a57    ; for
    ret 1
  end
  if h == 0x7f84507b2b874373    ; from
    ret 1
  end
  if h == 0x266b06f366f8f55b    ; with
    ret 1
  end
  if h == 0x75a6c8c2d7a62788    ; into
    ret 1
  end
  if h == 0x2587bcee1e74df38    ; this
    ret 1
  end
  if h == 0x256cadee19573875    ; that
    ret 1
  end
  if h == 0x6af1ba750a39135a    ; these
    ret 1
  end
  if h == 0x53470d4f32b38b67    ; your
    ret 1
  end
  if h == 0x8a94307f01a392e    ; my
    ret 1
  end
  if h == 0x19f79919ee070450    ; our
    ret 1
  end
  if h == 0x215ad6182f582f83    ; not
    ret 1
  end
  if h == 0x611e1910528204    ; but
    ret 1
  end
  if h == 0x66f09b1e329d026c    ; all
    ret 1
  end
  if h == 0x6756c81e3fc69a85    ; are
    ret 1
  end
  if h == 0x5eade81bbd13f5f8    ; was
    ret 1
  end
  if h == 0x1a08aa19f18f0c66    ; one
    ret 1
  end
  if h == 0x5714d31bfcda0fc3    ; two
    ret 1
  end
  if h == 0x4cadb31b5b740e33    ; und
    ret 1
  end
  if h == 0x4a9a261ea0b0c9f7    ; der
    ret 1
  end
  if h == 0x4aa82d1ea12f2ab6    ; die
    ret 1
  end
  if h == 0x4a8d2f1ea03e06d8    ; das
    ret 1
  end
  if h == 0x7f44d1928f439bd    ; mit
    ret 1
  end
  if h == 0x68fd241a0922723e    ; von
    ret 1
  end
  if h == 0x5c90801e1a390105    ; fur
    ret 1
  end
  if h == 0x17670072ab1c685c    ; für
    ret 1
  end
  if h == 0x42defb1ee6b317f8    ; ein
    ret 1
  end
  if h == 0x65b40563694c7eec    ; eine
    ret 1
  end
  if h == 0x4e92041ff3397ec2    ; zur
    ret 1
  end
  if h == 0x4e91ef1ff3264293    ; zum
    ret 1
  end
  if h == 0x12727f198e5fb633    ; les
    ret 1
  end
  if h == 0x4a9a271ea0b0c224    ; des
    ret 1
  end
  if h == 0x4cadb41b5b743864    ; une
    ret 1
  end
  if h == 0xc36ef09c92cce4a    ; pour
    ret 1
  end
  if h == 0x64dc94870f7e4917    ; avec
    ret 1
  end
  if h == 0x2718d1d4e83cf0f    ; sur
    ret 1
  end
  if h == 0x5a56b631dcafcd8    ; dans
    ret 1
  end
  if h == 0x125087198f2b4ee5    ; los
    ret 1
  end
  if h == 0x126587198eedeaff    ; las
    ret 1
  end
  if h == 0x4a9a241ea0b0d50d    ; del
    ret 1
  end
  if h == 0x7604f11ebd26ece3    ; con
    ret 1
  end
  if h == 0x3b1120df64ebfe4    ; para
    ret 1
  end
  if h == 0x779b5a1aea95e27c    ; por
    ret 1
  end
  if h == 0x4cadb01b5b741128    ; una
    ret 1
  end
  if h == 0x3a6f7ff0a9d96e72    ; download
    ret 1
  end
  if h == 0x5700c81bfc6d9b84    ; tmp
    ret 1
  end
  if h == 0x7a4cf6e8cbb54eff    ; temp
    ret 1
  end
  if h == 0x79e6e6e8d64b1c5d    ; test
    ret 1
  end
  if h == 0x3bf8fbbb0e9fa10b    ; note
    ret 1
  end
  if h == 0x38b2a0df7fcd979    ; page
    ret 1
  end
  if h == 0x3b1250df64f67bb    ; part
    ret 1
  end
  ret 0
endfn
; the hash of the word at `at`, n bytes: small letters, without the s of many
fn or_hash s:buf at:i64 n:i64 -> i64
  m = or_stem(s, at, n)
  v = 0xcbf29ce484222325
  for i 0 m
    v = (v ^ or_small(s, at + i)) * 0x100000001b3
  end
  ret (v ^ (v >> 29)) & 0x7fffffffffffffff
endfn
; how much of a word counts: invoices is invoice, glass stays glass
fn or_stem s:buf at:i64 n:i64 -> i64
  if n < 5
    ret n
  end
  j = at + n - 1
  if or_low(s[j]) != 115
    ret n
  end
  j -= 1
  if or_low(s[j]) == 115
    ret n
  end
  ret n - 1
endfn
; are word a and word b the same
fn or_same a:i64 b:i64 -> i64
  w = static ORW
  s = static ORN
  if w.u64[a * 4] != w.u64[b * 4]
    ret 0
  end
  pa = w.u64[a * 4 + 2]
  pb = w.u64[b * 4 + 2]
  xa = pa & 65535
  xb = pb & 65535
  xa += w.u64[a * 4 + 1] * OR_NAME
  xb += w.u64[b * 4 + 1] * OR_NAME
  na = or_stem(s, xa, pa >> 16)
  nb = or_stem(s, xb, pb >> 16)
  if na != nb
    ret 0
  end
  for i 0 na
    if or_small(s, xa + i) != or_small(s, xb + i)
      ret 0
    end
  end
  ret 1
endfn

; one more word of entry e: from byte at of its name, n bytes
fn or_word e:i64 at:i64 n:i64
  s = static ORN
  w = static ORW
  c = static ORC
  t = static ORH
  k = orb(1)
  if k >= OR_WMAX
    ret
  end
  h = or_hash(s, e * OR_NAME + at, n)
  if or_empty(h) != 0
    ret
  end
  w.u64[k * 4] = h
  w.u64[k * 4 + 1] = e
  w.u64[k * 4 + 2] = at | (n << 16)
  c.u64[k] = 0
  p = h & 32767
  f = 0
  loop
    f = t.u64[p]
    if f == 0
      break
    end
    if or_same(f - 1, k) != 0
      break
    end
    p = (p + 1) & 32767
  end
  if f == 0
    t.u64[p] = k + 1
    f = k + 1
  end
  f -= 1
  w.u64[k * 4 + 3] = f
  orb_set(1, k + 1)
  ; twice in one name is once
  i = k - 1
  while i >= 0
    if w.u64[i * 4 + 1] != e
      break
    end
    if w.u64[i * 4 + 3] == f
      ret
    end
    i -= 1
  end
  c.u64[f] = c.u64[f] + 1
endfn

; the words of a name: letters in a row, at least three of them. A small letter before a capital ends one (GardenPlan)
fn or_words e:i64
  s = static ORN
  x = static ORE
  n = x.u64[e * 4]
  o = e * OR_NAME
  u = slice s o OR_NAME
  n = or_dot(u, n)
  a = 0
  while a < n
    if or_class(s[o + a]) != 1
      a += 1
    else
      z = a + 1
      chars = 1
      while z < n
        d = s[o + z]
        if or_class(d) != 1
          break
        end
        if d >= 65
          if d <= 90
            q = s[o + z - 1]
            if q >= 97
              if q <= 122
                break
              end
            end
          end
        end
        if (d & 192) != 128
          chars += 1
        end
        z += 1
      end
      if chars >= 3
        or_word(e, a, z - a)
      end
      a = z
    end
  end
endfn

; an entry of the choice: its name, whether it is a folder, the month it was last changed (year * 12 + month). Its number, or -1
fn or_add s:buf n:i64 dir:i64 month:i64 -> i64
  e = orb(0)
  if e >= OR_MAX
    orb_set(4, orb(4) + 1)
    ret -1
  end
  t = static ORN
  x = static ORE
  m = n
  if m > OR_NAME
    m = OR_NAME
  end
  for i 0 m
    t[e * OR_NAME + i] = s[i]
  end
  k = OR_K_DIR
  if dir == 0
    k = or_kind(s, n)
  end
  x.u64[e * 4] = m
  x.u64[e * 4 + 1] = k
  x.u64[e * 4 + 2] = month
  x.u64[e * 4 + 3] = 0
  orb_set(0, e + 1)
  ret e
endfn

fn or_group_new what:i64 v:i64 -> i64
  g = orb(2)
  if g >= OR_GMAX
    ret -1
  end
  t = static ORG
  t.u64[g * 4] = what
  t.u64[g * 4 + 1] = v
  t.u64[g * 4 + 2] = 0
  t.u64[g * 4 + 3] = v
  orb_set(2, g + 1)
  ret g
endfn
fn or_put e:i64 g:i64
  x = static ORE
  t = static ORG
  x.u64[e * 4 + 3] = g + 1
  t.u64[g * 4 + 2] = t.u64[g * 4 + 2] + 1
endfn
fn or_find what:i64 v:i64 -> i64
  t = static ORG
  n = orb(2)
  for g 0 n
    if t.u64[g * 4] == what
      if t.u64[g * 4 + 1] == v
        ret g
      end
    end
  end
  r = or_group_new(what, v)
  ret r
endfn

; the word that most entries without a group share, at least two of them; of two such words the longer, then the first. -1: none
fn or_best -> i64
  w = static ORW
  c = static ORC
  n = orb(1)
  best = -1
  bc = 1
  bl = 0
  for k 0 n
    if w.u64[k * 4 + 3] == k
      v = c.u64[k]
      l = w.u64[k * 4 + 2] >> 16
      if v > bc
        best = k
        bc = v
        bl = l
      else
        if v == bc
          if v > 1
            if l > bl
              best = k
              bl = l
            end
          end
        end
      end
    end
  end
  ret best
endfn
; every free entry that has word k goes to group g, and its other words count one less
fn or_take k:i64 g:i64
  w = static ORW
  c = static ORC
  x = static ORE
  n = orb(1)
  a = 0
  while a < n
    e = w.u64[a * 4 + 1]
    z = a
    has = 0
    while z < n
      if w.u64[z * 4 + 1] != e
        break
      end
      if w.u64[z * 4 + 3] == k
        has = 1
      end
      z += 1
    end
    if x.u64[e * 4 + 3] != 0
      has = 0
    end
    if has != 0
      or_put(e, g)
      for i a z
        f = w.u64[i * 4 + 3]
        twice = 0
        for j a i
          if w.u64[j * 4 + 3] == f
            twice = 1
          end
        end
        if twice == 0
          c.u64[f] = c.u64[f] - 1
        end
      end
    end
    a = z
  end
endfn

; sort them. How many groups there are
fn or_run how:i64 -> i64
  x = static ORE
  n = orb(0)
  orb_set(1, 0)
  orb_set(2, 0)
  for e 0 n
    x.u64[e * 4 + 3] = 0
  end
  if how == OR_ABOUT
    t = static ORH
    for i 0 32768
      t.u64[i] = 0
    end
    for e 0 n
      if x.u64[e * 4 + 1] != OR_K_DIR
        or_words(e)
      end
    end
    loop
      k = or_best()
      if k < 0
        break
      end
      ; the last place is kept for the pictures
      if orb(2) >= OR_GMAX - 1
        break
      end
      g = or_group_new(OR_G_WORD, k)
      or_take(k, g)
    end
    pics = 0
    for e 0 n
      if x.u64[e * 4 + 1] == OR_K_PIC
        if x.u64[e * 4 + 3] == 0
          pics += 1
        end
      end
    end
    if pics >= 2
      g = or_group_new(OR_G_KIND, OR_K_PIC)
      for e 0 n
        if x.u64[e * 4 + 1] == OR_K_PIC
          if x.u64[e * 4 + 3] == 0
            or_put(e, g)
          end
        end
      end
    end
  else
    for e 0 n
      k = x.u64[e * 4 + 1]
      v = k
      what = OR_G_KIND
      if how == OR_MONTH
        v = x.u64[e * 4 + 2]
        what = OR_G_MONTH
      end
      if k == OR_K_DIR
        v = 0
      end
      if v > 0
        g = or_find(what, v)
        if g >= 0
          or_put(e, g)
        end
      end
    end
  end
  ret orb(2)
endfn

; the group of entry e, or -1: it stays
fn or_of e:i64 -> i64
  x = static ORE
  ret x.u64[e * 4 + 3] - 1
endfn
; the user puts entry e into group g (-1: it stays). A folder cannot be put anywhere
fn or_move e:i64 g:i64
  x = static ORE
  t = static ORG
  if x.u64[e * 4 + 1] == OR_K_DIR
    ret
  end
  o = x.u64[e * 4 + 3]
  if o > 0
    o -= 1
    t.u64[o * 4 + 2] = t.u64[o * 4 + 2] - 1
  end
  x.u64[e * 4 + 3] = 0
  if g >= 0
    or_put(e, g)
  end
endfn
; a new group with the name s, n bytes, 60 at most; -1 when there are too many
fn or_named s:buf n:i64 -> i64
  g = or_group_new(OR_G_NAME, n)
  if g < 0
    ret -1
  end
  u = static ORU
  for i 0 n
    u[g * 64 + i] = s[i]
  end
  ret g
endfn
; no groups: everything stays
fn or_clear
  x = static ORE
  n = orb(0)
  orb_set(2, 0)
  for e 0 n
    x.u64[e * 4 + 3] = 0
  end
endfn
fn or_count -> i64
  ret orb(0)
endfn
fn or_groups -> i64
  ret orb(2)
endfn
fn or_ekind e:i64 -> i64
  x = static ORE
  ret x.u64[e * 4 + 1]
endfn
fn or_emonth e:i64 -> i64
  x = static ORE
  ret x.u64[e * 4 + 2]
endfn
; the name of entry e into d; its length
fn or_ename e:i64 d:buf -> i64
  x = static ORE
  s = static ORN
  n = x.u64[e * 4]
  for i 0 n
    d[i] = s[e * OR_NAME + i]
  end
  ret n
endfn
; does the name of entry e have the n bytes of s in it, where a word begins? Capitals do not matter
fn or_has e:i64 s:buf n:i64 -> i64
  x = static ORE
  t = static ORN
  m = x.u64[e * 4]
  o = e * OR_NAME
  u = slice t o OR_NAME
  i = 0
  while i + n <= m
    ok = 1
    if i > 0
      if or_class(u[i - 1]) == or_class(u[i])
        ok = 0
        ; tripPlan: a capital after a small letter begins a word
        if u[i] >= 65
          if u[i] <= 90
            if u[i - 1] >= 97
              ok = 1
            end
          end
        end
      end
    end
    if ok != 0
      for k 0 n
        if or_small(u, i + k) != or_small(s, k)
          ok = 0
          break
        end
      end
    end
    if ok != 0
      ret 1
    end
    i += 1
  end
  ret 0
endfn

; n digits of s from at as a number
fn or_digits s:buf at:i64 n:i64 -> i64
  v = 0
  for i 0 n
    v = v * 10 + s[at + i] - 48
  end
  ret v
endfn
fn or_ym y:i64 m:i64 -> i64
  if y < 1970
    ret 0
  end
  if y > 2099
    ret 0
  end
  if m < 1
    ret 0
  end
  if m > 12
    ret 0
  end
  ret y * 12 + m - 1
endfn
; the month a name says (NeOS keeps no date of a file): 20260314 as cameras write it, 2026-03 and 2026-03-14 with - _ . or a space,
; 14.03.2026. year * 12 + month (0 to 11), or 0
fn or_month s:buf n:i64 -> i64
  a = 0
  while a < n
    z = a
    while z < n
      if s[z] < 48
        break
      end
      if s[z] > 57
        break
      end
      z += 1
    end
    l = z - a
    r = 0
    if l == 8
      l = 14
    end
    if l == 14
      d = or_digits(s, a + 6, 2)
      if d >= 1
        if d <= 31
          r = or_ym(or_digits(s, a, 4), or_digits(s, a + 4, 2))
        end
      end
    end
    if l == 4
      r = or_after(s, n, z)
      if r > 0
        r = or_ym(or_digits(s, a, 4), r)
      else
        ; 14.03.2026
        if a >= 6
          if s[a - 1] == 46
            if s[a - 4] == 46
              if or_two(s, n, a - 6) > 0
                r = or_ym(or_digits(s, a, 4), or_two(s, n, a - 3))
              end
            end
          end
        end
      end
    end
    if r > 0
      ret r
    end
    a = z + 1
  end
  ret 0
endfn
; the two digits at s[at], -1 when they are not there or are more or less than two
fn or_two s:buf n:i64 at:i64 -> i64
  if at + 2 > n
    ret -1
  end
  for i 0 2
    if s[at + i] - 48 u>= 10
      ret -1
    end
  end
  if at + 2 < n
    if s[at + 2] - 48 u< 10
      ret -1
    end
  end
  if at > 0
    if s[at - 1] - 48 u< 10
      ret -1
    end
  end
  ret or_digits(s, at, 2)
endfn
; a month after a year that ends at z: a mark, then two digits. 0: none
fn or_after s:buf n:i64 z:i64 -> i64
  if z >= n
    ret 0
  end
  c = s[z]
  ok = 0
  if c == 45
    ok = 1
  end
  if c == 95
    ok = 1
  end
  if c == 46
    ok = 1
  end
  if c == 32
    ok = 1
  end
  if ok == 0
    ret 0
  end
  m = or_two(s, n, z + 1)
  if m < 1
    ret 0
  end
  if m > 12
    ret 0
  end
  ret m
endfn

fn or_gkind g:i64 -> i64
  t = static ORG
  ret t.u64[g * 4]
endfn
fn or_gval g:i64 -> i64
  t = static ORG
  ret t.u64[g * 4 + 1]
endfn
fn or_gcount g:i64 -> i64
  t = static ORG
  ret t.u64[g * 4 + 2]
endfn
; the name of a group that stands for a word: the word as its first file writes it, with a capital. Its length; d has 64 bytes
fn or_gname g:i64 d:buf -> i64
  if or_gkind(g) == OR_G_NAME
    u = static ORU
    n = or_gval(g)
    for i 0 n
      d[i] = u[g * 64 + i]
    end
    ret n
  end
  if or_gkind(g) != OR_G_WORD
    ret 0
  end
  s = static ORN
  w = static ORW
  k = or_gval(g)
  p = w.u64[k * 4 + 2]
  at = p & 65535
  at += w.u64[k * 4 + 1] * OR_NAME
  n = p >> 16
  if n > 60
    n = 60
    while n > 0
      if (s[at + n] & 192) != 128
        break
      end
      n -= 1
    end
  end
  for i 0 n
    d[i] = s[at + i]
  end
  if d[0] >= 97
    if d[0] <= 122
      d[0] = d[0] - 32
    end
  end
  if n >= 2
    if d[0] == 195
      if d[1] >= 160
        if d[1] != 183
          if d[1] != 191
            d[1] = d[1] - 32
          end
        end
      end
    end
  end
  ret n
endfn

; is name s taken in the place? 0 no, 1 by a file, 2 by a folder (or_dirid says which). Capitals do not matter
fn or_taken s:buf n:i64 -> i64
  r = or_look(s, n)
  if r < 0
    ret 0
  end
  q = static ORQ
  if (q.u64[r * 2] >> 16) != 0
    ret 2
  end
  ret 1
endfn
fn or_dirid s:buf n:i64 -> i64
  r = or_look(s, n)
  if r < 0
    ret -1
  end
  q = static ORQ
  ret q.u64[r * 2 + 1]
endfn
fn or_look s:buf n:i64 -> i64
  t = static ORS
  q = static ORQ
  m = orb(3)
  for k 0 m
    if (q.u64[k * 2] & 65535) == n
      at = k * 64
      u = slice t at 64
      ok = 1
      for i 0 n
        if or_small(u, i) != or_small(s, i)
          ok = 0
          break
        end
      end
      if ok != 0
        ret k
      end
    end
  end
  ret -1
endfn
