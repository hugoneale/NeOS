; apps/notes.p: Notes. The notes are text files in Documents/Notes, named "Note 1", "Note 2" ...; the first line of a note is its
; title in the list at the left, newest first. Typing writes into the open note, or starts one; it is kept a moment after the last
; key and whenever the note is left. Ctrl+N starts a note, Ctrl+C copies the whole note, Ctrl+V pastes at the caret.
; Delete moves a note to the Recycle bin. An empty note is thrown away when it is left.
; A note holds up to 32,000 characters. Lists to tick: a line that starts with "[ ] " shows a box, "[x] " a ticked one; a click
; on the box ticks it, Ctrl+L (or Checklist) makes the line one or plain again, Enter goes on with the next box and Enter on an
; empty box ends the list. In the file it stays those plain characters. Folders are the folders inside Documents/Notes: the row
; under New note steps through them, + names a new one, Move puts the open note in the next folder.
const N_INO 0
const N_LEN 1
const N_CUR 2
const N_TOP 3
const N_DIRTY 4     ; ticks until the note is kept, 0 = kept
const N_LTOP 5
const N_MSG 6
const N_MSGT 7
const N_W 8         ; width of a line, set by nt_draw
const N_VIS 9
const N_TX 10       ; left edge of the words on the screen
const N_FOLD 11     ; 0 = the Notes folder itself, 1 and up = the folders inside it
const N_MODE 12     ; 1 = a new folder is being named
const N_FLEN 13
const NT_CAP 32000
const NT_SLOT 32768
static NTB 524288   ; 32768 bytes a window
static NTL 16016    ; where each line starts, filled by nt_wrap
static NTS 1280
static NTH 128
static NTD 8        ; the folder the list shows
static NTF 264      ; the folders inside Notes
static NTN 32       ; the name of a new folder as it is typed

fn nt_init win:i64
  for k 11 14
    as_set(win, k, 0)
  end
  nt_use(win)
  n = nt_list()
  if n > 0
    nt_load(win, nt_at(0))
  end
endfn

; the notes, newest first: how many; nt_at gives one
fn nt_list -> i64
  d = static NTD
  dir = d.u64[0]
  if dir == 0
    ret 0
  end
  l = static NTS
  s = slice l 0 1280
  m = vfs_list(dir, s)
  n = 0
  for i 0 m
    if vfs_kind(l.u64[i]) == VKIND_FILE
      l.u64[n] = l.u64[i]
      n += 1
    end
  end
  ; the numbers in the names grow, so the highest number is the newest
  for i 1 n
    ino = l.u64[i]
    v = nt_number(ino)
    j = i
    while j > 0
      if nt_number(l.u64[j - 1]) >= v
        break
      end
      l.u64[j] = l.u64[j - 1]
      j -= 1
    end
    l.u64[j] = ino
  end
  ret n
endfn
fn nt_at i:i64 -> i64
  l = static NTS
  ret l.u64[i]
endfn
fn nt_number ino:i64 -> i64
  b = static NTH
  n = vfs_name(ino, b)
  v = 0
  for i 0 n
    if b[i] >= 48
      if b[i] <= 57
        v = v * 10 + b[i] - 48
      end
    end
  end
  ret v
endfn

fn nt_say win:i64 k:i64
  as_set(win, N_MSG, k)
  as_set(win, N_MSGT, 90)
endfn

fn nt_load win:i64 ino:i64
  b = static NTB
  at = win * NT_SLOT
  n = imin(afs_size(ino), NT_CAP)
  s = slice b at n
  if n > 0
    n = afs_read(ino, 0, s, n)
  end
  as_set(win, N_INO, ino)
  as_set(win, N_LEN, n)
  as_set(win, N_CUR, n)
  as_set(win, N_TOP, 0)
  as_set(win, N_DIRTY, 0)
endfn

fn nt_save win:i64
  if as_get(win, N_DIRTY) == 0
    ret
  end
  as_set(win, N_DIRTY, 0)
  ino = as_get(win, N_INO)
  if ino == 0
    ret
  end
  if vfs_kind(ino) != VKIND_FILE
    ret
  end
  b = static NTB
  at = win * NT_SLOT
  n = as_get(win, N_LEN)
  s = slice b at n
  afs_put(ino, s, n)
endfn

; keep the note, or throw it away when nothing was written in it
fn nt_leave win:i64
  nt_save(win)
  ino = as_get(win, N_INO)
  if ino != 0
    if as_get(win, N_LEN) == 0
      if vfs_kind(ino) == VKIND_FILE
        vfs_remove(ino)
      end
      as_set(win, N_INO, 0)
    end
  end
endfn

; the Notes folder, made when it is not there yet
fn nt_root -> i64
  dir = files_path(AT_P_NOTES)
  if dir == 0
    t = static ATB
    docs = files_path(AT_P_DOCS)
    n = atext(AT_F_NOTES)
    s = slice t 0 n
    dir = vfs_make(docs, s, VKIND_DIR)
  end
  ret dir
endfn

; the folders inside Notes, into NTF; how many (32 at most)
fn nt_folders -> i64
  root = files_path(AT_P_NOTES)
  if root == 0
    ret 0
  end
  l = static NTS
  f = static NTF
  s = slice l 0 1280
  m = vfs_list(root, s)
  n = 0
  for i 0 m
    if vfs_kind(l.u64[i]) == VKIND_DIR
      if n < 32
        f.u64[n] = l.u64[i]
        n += 1
      end
    end
  end
  ret n
endfn

; the folder this window shows becomes the one nt_list reads
fn nt_use win:i64
  d = static NTD
  f = static NTF
  dir = files_path(AT_P_NOTES)
  k = as_get(win, N_FOLD)
  if k > 0
    if k > nt_folders()
      as_set(win, N_FOLD, 0)
    else
      dir = f.u64[k - 1]
    end
  end
  d.u64[0] = dir
endfn

; step to the folder before or after, and open its newest note
fn nt_step win:i64 d:i64
  nt_leave(win)
  n = nt_folders() + 1
  as_set(win, N_FOLD, (as_get(win, N_FOLD) + n + d) % n)
  nt_open_first(win)
endfn

fn nt_open_first win:i64
  nt_use(win)
  as_set(win, N_INO, 0)
  as_set(win, N_LEN, 0)
  as_set(win, N_CUR, 0)
  as_set(win, N_LTOP, 0)
  if nt_list() > 0
    nt_load(win, nt_at(0))
  end
endfn

; the name typed becomes a folder inside Notes, and the list shows it
fn nt_mkdir win:i64
  n = as_get(win, N_FLEN)
  as_set(win, N_MODE, 0)
  if n == 0
    ret
  end
  root = nt_root()
  nb = static NTN
  s = slice nb 0 n
  made = 0
  if root != 0
    made = vfs_make(root, s, VKIND_DIR)
  end
  if made == 0
    nt_say(win, AT_NOTE_NOROOM)
    ret
  end
  nt_leave(win)
  m = nt_folders()
  f = static NTF
  for i 0 m
    if f.u64[i] == made
      as_set(win, N_FOLD, i + 1)
    end
  end
  nt_open_first(win)
endfn

; the open note goes to the next folder, and the list follows it
fn nt_move win:i64
  nt_save(win)
  ino = as_get(win, N_INO)
  if ino == 0
    ret
  end
  m = nt_folders()
  if m == 0
    nt_say(win, AT_NOTE_NOFOLD)
    ret
  end
  k = (as_get(win, N_FOLD) + 1) % (m + 1)
  f = static NTF
  dir = files_path(AT_P_NOTES)
  if k > 0
    dir = f.u64[k - 1]
  end
  fl = files_free_name(ino, dir)
  nb = static FTMP
  s = slice nb 0 fl
  if fl == 0
    nt_say(win, AT_FILES_NOROOM)
    ret
  end
  if vfs_move(ino, dir, s) == 0
    nt_say(win, AT_FILES_NOROOM)
    ret
  end
  as_set(win, N_FOLD, k)
  nt_use(win)
  nt_say(win, AT_NOTE_MOVED)
endfn

; ---------------------------------------------------------------- lists to tick
; the start of the paragraph that holds place p
fn nt_para win:i64 p:i64 -> i64
  b = static NTB
  at = win * NT_SLOT
  while p > 0
    if b[at + p - 1] == 10
      break
    end
    p -= 1
  end
  ret p
endfn

; what stands at the paragraph start p: 0 plain words, 1 a box "[ ] ", 2 a ticked box "[x] "
fn nt_box win:i64 p:i64 -> i64
  if p + 4 > as_get(win, N_LEN)
    ret 0
  end
  b = static NTB
  at = win * NT_SLOT + p
  if b[at] != 91
    ret 0
  end
  if b[at + 2] != 93
    ret 0
  end
  if b[at + 3] != 32
    ret 0
  end
  if b[at + 1] == 32
    ret 1
  end
  if b[at + 1] == 120
    ret 2
  end
  ret 0
endfn

; the line of the caret becomes a box to tick, or plain again
fn nt_listline win:i64
  cur = as_get(win, N_CUR)
  ps = nt_para(win, cur)
  if nt_box(win, ps) != 0
    for i 0 4
      nt_cut(win, ps + 4 - i)
    end
    as_set(win, N_CUR, imax(cur - 4, ps))
    ret
  end
  as_set(win, N_CUR, ps)
  nt_put(win, 91)
  nt_put(win, 32)
  nt_put(win, 93)
  nt_put(win, 32)
  if as_get(win, N_CUR) == ps + 4
    as_set(win, N_CUR, cur + 4)
  end
endfn

; Enter: a list goes on with the next box; Enter on an empty box ends the list
fn nt_enter win:i64
  cur = as_get(win, N_CUR)
  ps = nt_para(win, cur)
  if nt_box(win, ps) == 0
    nt_put(win, 10)
    ret
  end
  b = static NTB
  at = win * NT_SLOT
  last = 0
  if ps + 4 >= as_get(win, N_LEN)
    last = 1
  else
    if b[at + ps + 4] == 10
      last = 1
    end
  end
  if last != 0
    if cur == ps + 4
      nt_listline(win)
      ret
    end
  end
  nt_put(win, 10)
  nt_put(win, 91)
  nt_put(win, 32)
  nt_put(win, 93)
  nt_put(win, 32)
endfn

fn nt_new win:i64
  nt_leave(win)
  dir = nt_root()
  if dir != 0
    nt_use(win)
    d = static NTD
    dir = d.u64[0]
  end
  t = static ATB
  if dir == 0
    nt_say(win, AT_NOTE_NOROOM)
    ret
  end
  num = 1
  if nt_list() > 0
    num = nt_number(nt_at(0)) + 1
  end
  b = static NTH
  n = atext(AT_F_NOTE)
  for i 0 n
    b[i] = t[i]
  end
  n = uw_itoa(b, n, num)
  for i 0 4
    b[n + i] = (0x7478742e >> (i * 8)) & 255
  end
  n2 = n + 4
  s2 = slice b 0 n2
  ino = vfs_make(dir, s2, VKIND_FILE)
  if ino == 0
    nt_say(win, AT_NOTE_NOROOM)
    ret
  end
  nt_load(win, ino)
  as_set(win, N_LTOP, 0)
endfn

fn nt_delete win:i64
  nt_save(win)
  ino = as_get(win, N_INO)
  if ino == 0
    ret
  end
  bin = files_bin(1)
  m = files_free_name(ino, bin)
  nb = static FTMP
  s = slice nb 0 m
  if m == 0
    nt_say(win, AT_FILES_NOROOM)
    ret
  end
  from = vget(ino, V_PARENT)
  files_push(FU_MOVED, ino, from)
  vset(ino, V_FROM, from)
  if vfs_move(ino, bin, s) == 0
    nt_say(win, AT_FILES_NOROOM)
    ret
  end
  as_set(win, N_INO, 0)
  as_set(win, N_LEN, 0)
  as_set(win, N_CUR, 0)
  if nt_list() > 0
    nt_load(win, nt_at(0))
  end
  nt_say(win, AT_NOTE_BINNED)
endfn

; break the note into lines no wider than N_W, at spaces where it can; NTL gets the start of each; returns how many
fn nt_wrap win:i64 -> i64
  b = static NTB
  l = static NTL
  at = win * NT_SLOT
  n = as_get(win, N_LEN)
  wide = imax(as_get(win, N_W), 60)
  s = slice b at n
  p = 0
  ln = 0
  while ln < 2000
    l.u64[ln] = p
    ln += 1
    e = p
    while e < n
      if b[at + e] == 10
        break
      end
      e += 1
    end
    if e > p + 240
      e = u8_whole(s, n, p, p + 240)
    end
    if nt_width(win, p, e) > wide
      lo = p + 1
      hi = e
      while lo < hi
        mid = (lo + hi + 1) / 2
        if nt_width(win, p, mid) <= wide
          lo = mid
        else
          hi = mid - 1
        end
      end
      e = u8_whole(s, n, p, lo)
      k = e
      while k > p
        if b[at + k - 1] == 32
          break
        end
        k -= 1
      end
      if k > p
        e = k
      end
      p = e
    else
      if e >= n
        break
      end
      p = e
      if b[at + e] == 10
        p = e + 1
      end
    end
  end
  l.u64[ln] = n + 1
  ret ln
endfn

fn nt_width win:i64 p:i64 e:i64 -> i64
  b = static NTB
  at = win * NT_SLOT + p
  n = e - p
  s = slice b at n
  ret dtw(F_BODY, s)
endfn

; the line the caret is on, after nt_wrap
fn nt_line win:i64 lines:i64 -> i64
  l = static NTL
  cur = as_get(win, N_CUR)
  r = 0
  for i 0 lines
    if l.u64[i] <= cur
      r = i
    end
  end
  ret r
endfn

; the end of line i: before its line break
fn nt_end win:i64 i:i64 -> i64
  l = static NTL
  b = static NTB
  e = l.u64[i + 1]
  n = as_get(win, N_LEN)
  if e > n
    ret n
  end
  if e > l.u64[i]
    if b[win * NT_SLOT + e - 1] == 10
      e -= 1
    end
  end
  ret e
endfn

; the place in line i nearest to px pixels from its start
fn nt_near win:i64 i:i64 px:i64 -> i64
  l = static NTL
  p = l.u64[i]
  e = nt_end(win, i)
  b = static NTB
  at = win * NT_SLOT
  n = as_get(win, N_LEN)
  s = slice b at n
  k = p
  while k < e
    q = u8_on(s, e, k)
    if (nt_width(win, p, k) + nt_width(win, p, q)) / 2 >= px
      break
    end
    k = q
  end
  ret k
endfn

fn nt_vert win:i64 d:i64
  lines = nt_wrap(win)
  i = nt_line(win, lines)
  l = static NTL
  j = i + d
  if j < 0
    as_set(win, N_CUR, 0)
    ret
  end
  if j >= lines
    as_set(win, N_CUR, as_get(win, N_LEN))
    ret
  end
  px = nt_width(win, l.u64[i], as_get(win, N_CUR))
  as_set(win, N_CUR, nt_near(win, j, px))
endfn

fn nt_put win:i64 c:i64
  if as_get(win, N_INO) == 0
    nt_new(win)
    if as_get(win, N_INO) == 0
      ret
    end
  end
  n = as_get(win, N_LEN)
  if n >= NT_CAP
    nt_say(win, AT_NOTE_FULL)
    ret
  end
  b = static NTB
  at = win * NT_SLOT
  cur = as_get(win, N_CUR)
  k = n
  while k > cur
    b[at + k] = b[at + k - 1]
    k -= 1
  end
  b[at + cur] = c
  as_set(win, N_LEN, n + 1)
  as_set(win, N_CUR, cur + 1)
  as_set(win, N_DIRTY, 20)
endfn

; take out the character before place p
fn nt_cut win:i64 p:i64
  n = as_get(win, N_LEN)
  if p < 1
    ret
  end
  if p > n
    ret
  end
  b = static NTB
  at = win * NT_SLOT
  for k p n
    b[at + k - 1] = b[at + k]
  end
  as_set(win, N_LEN, n - 1)
  as_set(win, N_CUR, p - 1)
  as_set(win, N_DIRTY, 20)
endfn

fn nt_copy win:i64
  b = static NTB
  at = win * NT_SLOT
  n = as_get(win, N_LEN)
  if n > 0
    s = slice b at n
    clip_set(s)
    nt_say(win, AT_NOTE_COPIED)
  end
endfn

; the text and the caret of the note as apps/line.p wants them: before a key, and after the caret was moved here
fn nt_join win:i64
  b = static NTB
  at = win * NT_SLOT
  s = slice b at NT_SLOT
  ln_join(s, as_get(win, N_LEN), as_get(win, N_CUR))
endfn
fn nt_went win:i64
  b = static NTB
  at = win * NT_SLOT
  s = slice b at NT_SLOT
  ln_go(s, as_get(win, N_LEN), as_get(win, N_CUR))
endfn
; a key that is the text's: a letter, Backspace, left and right, Ctrl+A, C, X, V
fn nt_type win:i64 c:i64
  if as_get(win, N_INO) == 0
    nt_new(win)
    if as_get(win, N_INO) == 0
      ret
    end
  end
  b = static NTB
  at = win * NT_SLOT
  s = slice b at NT_SLOT
  n = as_get(win, N_LEN)
  nt_join(win)
  was = ln(4)
  m = ln_area(s, n, NT_CAP, c)
  as_set(win, N_LEN, m)
  as_set(win, N_CUR, ln(1))
  if ln(4) != was
    as_set(win, N_DIRTY, 20)
  else
    if n >= NT_CAP
      if c >= 32
        if c < 127
          nt_say(win, AT_NOTE_FULL)
        end
      end
    end
  end
endfn

fn nt_key win:i64 c:i64 mods:i64
  nt_use(win)
  if as_get(win, N_MODE) == 1
    if c == 27
      as_set(win, N_MODE, 0)
      ret
    end
    if c == 13
      nt_mkdir(win)
      ret
    end
    if c != 47
      nb = static NTN
      as_set(win, N_FLEN, ln_without(nb, ln_edit(nb, as_get(win, N_FLEN), 24, c), 47))
    end
    ret
  end
  if mods == 4
    if c == 108
      nt_listline(win)
    end
    if c == 110
      nt_new(win)
    end
    if c == 99
      ; what is selected, else the whole note
      nt_join(win)
      if ln_sel() == 0
        if mods & 32 != 0
          ; the middle button asks for what is chosen and nothing else (shell/carry.p)
          ret
        end
        nt_copy(win)
        ret
      end
    end
  end
  if c == 13
    nt_join(win)
    if ln_sel() != 0
      nt_type(win, 8)
    end
    nt_enter(win)
  end
  if ln_takes(c) != 0
    nt_type(win, c)
  end
  if c == 202
    nt_join(win)
    nt_vert(win, 0 - 1)
    nt_went(win)
  end
  if c == 203
    nt_join(win)
    nt_vert(win, 1)
    nt_went(win)
  end
endfn

fn nt_click win:i64 hit:i64 x:i64
  nt_use(win)
  if hit == 4
    nt_step(win, 0 - 1)
  end
  if hit == 5
    nt_step(win, 1)
  end
  if hit == 6
    nt_listline(win)
  end
  if hit == 7
    nt_move(win)
  end
  if hit == 8
    as_set(win, N_MODE, 1 - as_get(win, N_MODE))
    as_set(win, N_FLEN, 0)
  end
  if hit == 1
    nt_new(win)
  end
  if hit == 2
    nt_copy(win)
  end
  if hit == 3
    nt_delete(win)
  end
  if hit >= 10
    if hit < 100
      nt_save(win)
      n = nt_list()
      i = as_get(win, N_LTOP) + hit - 10
      if i < n
        ino = nt_at(i)
        if ino != as_get(win, N_INO)
          nt_leave(win)
          nt_load(win, ino)
        end
      end
    end
  end
  if hit >= 100
    lines = nt_wrap(win)
    i = as_get(win, N_TOP) + hit - 100
    if i < lines
      ; a click on a box ticks it, or takes the tick away
      l = static NTL
      p = l.u64[i]
      if p == nt_para(win, p)
        if nt_box(win, p) != 0
          if x - as_get(win, N_TX) < nt_width(win, p, p + 4)
            b = static NTB
            at = win * NT_SLOT + p + 1
            b[at] = 152 - b[at]
            as_set(win, N_DIRTY, 20)
            ret
          end
        end
      end
      nt_join(win)
      as_set(win, N_CUR, nt_near(win, i, x - as_get(win, N_TX)))
    else
      nt_join(win)
      as_set(win, N_CUR, as_get(win, N_LEN))
    end
    nt_went(win)
  end
endfn

; the held pointer on the text (drag_rows): hit is the line that was pressed, above it 1 pressed, 2 moved, 3 let go. It chooses text, or drags
; away what is chosen
static NTHELD 32
fn nt_held win:i64 hit:i64 x:i64 y:i64
  h = static NTHELD
  ph = hit >> 12
  hit = hit & 4095
  if ph < 2
    h.u64[0] = 0
    if hit >= 100
      if ph == 1
        h.u64[0] = 1
        h.u64[1] = hit << 32 | x
        h.u64[2] = y
        if nt_inside(win, hit - 100, x) != 0
          h.u64[0] = 2
          ret
        end
      end
    end
    nt_click(win, hit, x)
    ret
  end
  k = h.u64[0]
  px = h.u64[1] & 0xffffffff
  dx = x - px
  dy = y - h.u64[2]
  if ph == 3
    h.u64[0] = 0
    if k == 2
      nt_click(win, h.u64[1] >> 32, px)
    end
    ret
  end
  if dx * dx + dy * dy < 36
    ret
  end
  if k == 2
    h.u64[0] = 0
    ln_mods(4)
    nt_key(win, 99, 4)
    ln_mods(0)
    carry_clip(win)
  end
  if k == 1
    lines = nt_wrap(win)
    i = imax(as_get(win, N_TOP) + (y - h.u64[3]) / 28, 0)
    at = as_get(win, N_LEN)
    if i < lines
      at = nt_near(win, i, x - as_get(win, N_TX))
    end
    nt_join(win)
    as_set(win, N_CUR, at)
    b = static NTB
    o = win * NT_SLOT
    s = slice b o NT_SLOT
    ln_at(s, as_get(win, N_LEN), at, ln(2))
  end
endfn
; 1 when the press at x in line r of the picture is on what is chosen
fn nt_inside win:i64 r:i64 x:i64 -> i64
  b = static NTB
  o = win * NT_SLOT
  s = slice b o NT_SLOT
  if ln_has(s, as_get(win, N_LEN), as_get(win, N_CUR)) == 0
    ret 0
  end
  i = as_get(win, N_TOP) + r
  if i >= nt_wrap(win)
    ret 0
  end
  at = nt_near(win, i, x - as_get(win, N_TX))
  if at < ln_lo()
    ret 0
  end
  if at >= ln_hi()
    ret 0
  end
  ret 1
endfn

fn nt_tick win:i64
  t = as_get(win, N_MSGT)
  if t > 0
    as_set(win, N_MSGT, t - 1)
  end
  d = as_get(win, N_DIRTY)
  if d == 1
    nt_save(win)
  end
  if d > 1
    as_set(win, N_DIRTY, d - 1)
  end
endfn

; line `which` of what is written in ino that is not empty, into NTH; returns the length
fn nt_head win:i64 ino:i64 which:i64 -> i64
  h = static NTH
  s = slice h 0 128
  n = 0
  if ino == as_get(win, N_INO)
    b = static NTB
    n = imin(as_get(win, N_LEN), 128)
    for i 0 n
      h[i] = b[win * NT_SLOT + i]
    end
  else
    n = imin(afs_size(ino), 128)
    if n > 0
      n = afs_read(ino, 0, s, n)
    end
  end
  p = 0
  seen = 0 - 1
  while p < n
    e = p
    while e < n
      if h[e] == 10
        break
      end
      e += 1
    end
    if e > p
      seen += 1
      if seen == which
        for i p e
          h[i - p] = h[i]
        end
        ret e - p
      end
    end
    p = e + 1
  end
  ret 0
endfn

; where everything of the window is: on the left the button for a new note, the folder and the notes in it, beside that the tools and the paper
fn nt_frame win:i64 w:i64
  sw = 260
  if w < 640
    sw = 200
  end
  if w < 540
    sw = 160
  end
  fm_begin()
  r = el_open(EK_ROW, 255)
  el_pad(r, 0, 0, 0)
  i = el_open(EK_COL, 1)
  el_pad(i, 4, 3, 3)
  el(i, EC_MW, sw)
  el(i, EC_MAXW, sw)
  i = fm_tool(1, sw - 32, 28 << 16 | AT_NOTE_NEW)
  el(i, EC_GROW, 1)
  i = el_open(EK_ROW, 2)
  el_pad(i, 0, 0, 1)
  el(i, EC_GROW, 1)
  if as_get(win, N_MODE) == 0
    i = fm_tool(4, 32, 85 << 16)
  end
  i = fm_part(3, 30, 60, 36)
  el(i, EC_GROW, 1)
  if as_get(win, N_MODE) == 0
    i = fm_tool(5, 32, 86 << 16)
    i = fm_tool(8, 32, 83 << 16)
  end
  el_close()
  i = fm_part(4, 120, sw - 32, 60)
  el(i, EC_GROW, 1)
  el(i, EC_GROWY, 1)
  el_close()
  i = el_open(EK_COL, 5)
  el_pad(i, 4, 3, 3)
  el(i, EC_GROW, 1)
  i = fm_tools()
  i = fm_tool(2, 90, 29 << 16 | AT_NOTE_COPY)
  i = fm_tool(3, 102, 31 << 16 | AT_NOTE_DEL)
  i = fm_tool(6, 104, AT_NOTE_LIST)
  el(i, EC_RANK, 3)
  i = fm_tool(7, 74, AT_NOTE_MOVE)
  el(i, EC_RANK, 2)
  i = fm_part(6, 80, 120, 36)      ; what it has to say
  el(i, EC_GROW, 1)
  el(i, EC_RANK, 5)
  el_close()
  i = fm_part(7, 150, 400, 120)
  el(i, EC_GROW, 1)
  el(i, EC_GROWY, 1)
  el_close()
  el_close()
endfn
; the line under element key, as wide as the column i it stands in
fn nt_sep win:i64 key:i64 i:i64
  j = fm_at(key)
  if fm_w(j) != 0
    sep(fm_x(i) + 1, fm_y(j) + fm_h(j) + 6, fm_w(i) - 1)
  end
endfn
; the folder the list shows, or the field for the name of a new one
fn nt_folder win:i64 x:i64 y:i64 w:i64
  ink = th_ink()
  hb = static NTH
  if as_get(win, N_MODE) == 1
    k1 = static NTN
    fl = as_get(win, N_FLEN)
    fs = slice k1 0 fl
    tfield(x, y, w, fs, 1)
    if fl == 0
      fm_word(F_SMALL, x + 18, y + 10, AT_NOTE_FNAME, fit(w - 28, th_muted()))
    end
  else
    fk = as_get(win, N_FOLD)
    if fk == 0
      dkc(F_BODY, x, w, y + 7, AT_NOTE_ROOT, ink)
    else
      fo = static NTF
      fl = vfs_name(fo.u64[fk - 1], hb)
      fs = slice hb 0 fl
      dsc(F_BODY, x, y + 7, fs, fit(w, ink))
    end
  end
endfn
fn nt_rows win:i64 x:i64 y:i64 w:i64 h:i64
  ink = th_ink()
  mut = th_muted()
  hb = static NTH
  ino = as_get(win, N_INO)
  n = nt_list()
  vis = imax(h / 60, 1)
  sel = 0
  for i 0 n
    if nt_at(i) == ino
      sel = i
    end
  end
  lt = uw_scroll_to(as_get(win, N_LTOP), sel, vis, n)
  as_set(win, N_LTOP, lt)
  for r 0 vis
    i = lt + r
    if i < n
      it = nt_at(i)
      ry = y + r * 60
      row_bg(x, ry, w, 56, sel_flag(it, ino))
      icon(71, x + 8, ry + 16, 24, PU_YELLOW)
      m = nt_head(win, it, 0)
      if m > 0
        t = slice hb 0 m
        dtf(F_BODY, x + 40, ry + 7, t, fit(w - 52, ink))
      else
        dk(F_BODY, x + 40, ry + 7, AT_NOTE_NEW, mut)
      end
      m = nt_head(win, it, 1)
      if m > 0
        t2 = slice hb 0 m
        dtf(F_SMALL, x + 40, ry + 30, t2, fit(w - 52, mut))
      end
      hit(10 + r, x, ry, w, 56)
    end
  end
  if n == 0
    fm_word(F_SMALL, x + 4, y + 12, AT_NOTE_NONE, fit(w - 4, mut))
  end
endfn
fn nt_draw win:i64 x:i64 y:i64 w:i64 h:i64
  nt_use(win)
  appcard(x, y, w, h)
  ink = th_ink()
  mut = th_muted()
  ino = as_get(win, N_INO)
  if ino != 0
    ; it was removed from somewhere else, or put in the bin
    if vfs_kind(ino) != VKIND_FILE
      as_set(win, N_INO, 0)
      as_set(win, N_LEN, 0)
      as_set(win, N_CUR, 0)
      ino = 0
    end
  end
  nt_frame(win, w)
  fm_solve(A_NOTE, x, y + TITLEH, w, h - TITLEH)
  fm_draw(A_NOTE, win)
  if as_get(win, N_LEN) == 0
    fm_off(2, T_W_NONOTE)
  end
  if ino == 0
    fm_off(3, T_W_NONOTE)
    fm_off(7, T_W_NONOTE)
  end
  ; the list, and the folder it shows: step through them, or name a new one
  hb = static NTH
  k1 = static NTN
  i = fm_at(1)
  side = fm_w(i)
  if side != 0
    rrect(fm_x(i) + side, y + TITLEH, 1, h - TITLEH - 1, pk(0, th_line(), 256))
    nt_sep(win, FM_TOOL | 1, i)
    nt_sep(win, 2, i)
  end
  i = fm_at(3)
  fx = fm_x(i)
  fy = fm_y(i)
  fw = fm_w(i)
  if fw != 0
    nt_folder(win, fx, fy, fw)
  end
  n = nt_list()
  i = fm_at(4)
  if fm_w(i) != 0
    nt_rows(win, fm_x(i), fm_y(i), fm_w(i), fm_h(i))
  end
  ; the note
  if as_get(win, N_MSGT) > 0
    i = fm_at(6)
    if fm_w(i) != 0
      dkr(F_SMALL, fm_x(i) + fm_w(i), fm_y(i) + 9, as_get(win, N_MSG), mut)
    end
  end
  nt_sep(win, FM_TOOL | 2, fm_at(5))
  i = fm_at(7)
  px = fm_x(i)
  py = fm_y(i)
  pw = fm_w(i)
  ph = fm_h(i)
  if pw == 0
    ret
  end
  ; paper: warm, ruled every 28 pixels
  paper = 0xfff8e6
  rule = 0xf0e2c2
  if st_dark() != 0
    ; the same warm paper by lamplight: a little amber in the glass, not an olive sheet
    paper = mix(th_field(), 0xb98a4a, 18)
    rule = mix(th_field(), 0xb98a4a, 52)
  end
  rrect(px - 1, py - 1, pw + 2, ph + 2, pk(9, th_edge(), 256))
  rrect(px, py, pw, ph, pk(8, paper, 256))
  vl = (ph - 20) / 28
  tx = px + 20
  as_set(win, N_TX, tx)
  as_set(win, N_W, pw - 40)
  as_set(win, N_VIS, vl)
  for r 0 vl
    rrect(px + 12, py + 38 + r * 28, pw - 24, 1, pk(0, rule, 256))
  end
  lines = nt_wrap(win)
  cl = nt_line(win, lines)
  tp = uw_scroll_to(as_get(win, N_TOP), cl, vl, lines)
  as_set(win, N_TOP, tp)
  b = static NTB
  l = static NTL
  at = win * NT_SLOT
  _so = at
  own = slice b _so NT_SLOT
  sel = 0
  if as_get(win, N_MODE) == 0
    sel = ln_has(own, as_get(win, N_LEN), as_get(win, N_CUR))
  end
  for r 0 vl
    i = tp + r
    ry = py + 10 + r * 28
    if i < lines
      p = l.u64[i]
      m = nt_end(win, i) - p
      a = at + p
      bx = 0
      if p == nt_para(win, p)
        bx = nt_box(win, p)
      end
      if bx != 0
        ; a box to tick stands where its four characters would
        w4 = nt_width(win, p, p + 4)
        a += 4
        m = imax(m - 4, 0)
        t3 = slice b a m
        if sel != 0
          ln_mark(F_BODY, (tx + w4) << 16 | (ry + 3), 22, t3, p + 4)
        end
        if bx == 2
          rrect(tx, ry + 7, 15, 15, pk(4, th_acc(), 256))
          ic(52, tx + 1, ry + 8, 13, 0xffffff)
          tw = dt(F_BODY, tx + w4, ry + 4, t3, mut)
          rrect(tx + w4, ry + 15, tw, 1, pk(0, mut, 256))
        else
          rrect(tx, ry + 7, 15, 15, pk(4, mut, 256))
          rrect(tx + 2, ry + 9, 11, 11, pk(2, paper, 256))
          dt(F_BODY, tx + w4, ry + 4, t3, ink)
        end
      else
        t3 = slice b a m
        if sel != 0
          ln_mark(F_BODY, tx << 16 | (ry + 3), 22, t3, p)
        end
        dt(F_BODY, tx, ry + 4, t3, ink)
      end
      if i == cl
        if (tick_real() / 18) % 2 == 0
          rrect(tx + nt_width(win, p, as_get(win, N_CUR)), ry + 4, 2, 20, pk(1, ink, 256))
        end
      end
    end
    hit(100 + r, px, ry, pw, 28)
    cur_area(px, ry, pw, 28, CU_TEXT)
  end
  hh = static NTHELD
  hh.u64[3] = py + 10
  drag_rows(100, vl, px, py + 10, pw, vl * 28)
  if as_get(win, N_LEN) == 0
    fm_word(F_BODY, tx + 6, py + 14, AT_NOTE_HINT, fit(imax(pw - 40, 0), mut))
  end
endfn

; its part of the File (1), Edit (2) and View (3) menus of the top bar
fn nt_bar win:i64 m:i64
  ctx_new()
  if m == 1
    ctx_hit(AT_CX_NEWNOTE, 28, 1, 0)
    ctx_hit(AT_CX_DELNOTE, 31, 3, ctx_if(as_get(win, N_INO), T_W_NONOTE))
  end
  if m == 2
    nt_join(win)
    ctx_edit(ctx_if(as_get(win, N_LEN), T_W_NONOTE))
  end
  ctx_show(win)
endfn
; the right button (apps/sdk.p, ctx_show): on a note in the list, which it opens, or on the paper
fn nt_right win:i64 hit:i64
  if ctx_bar(hit) != 0
    nt_bar(win, ctx_bar(hit))
    ret
  end
  if hit >= 10
    if hit < 100
      nt_click(win, hit, 0)
    end
  end
  no = ctx_if(as_get(win, N_LEN), T_W_NONOTE)
  ctx_new()
  nt_join(win)
  ctx_edit(no)
  ctx_sep()
  ctx_hit(AT_CX_NEWNOTE, 28, 1, 0)
  ctx_hit(AT_CX_DELNOTE, 31, 3, ctx_if(as_get(win, N_INO), T_W_NONOTE))
  ctx_show(win)
endfn

; what is there again when it is opened the next time (apps/keep.p): the note, its folder and where the caret was. The words are in its file
fn nt_kept win:i64
  if kp_ver(1) == 0
    ret
  end
  f = static NTF
  d = static NTD
  nt_use(win)
  dir = kp_file(d.u64[0])
  ino = kp_file(as_get(win, N_INO))
  cur = kp_word(as_get(win, N_CUR))
  top = kp_word(as_get(win, N_TOP))
  ltop = kp_word(as_get(win, N_LTOP))
  if kp_back() == 0
    ret
  end
  if kp_isbad() != 0
    ret
  end
  n = nt_folders()
  k = 0
  for i 0 n
    if f.u64[i] == dir
      k = i + 1
    end
  end
  as_set(win, N_FOLD, k)
  nt_use(win)
  if ino != 0
    if vget(ino, V_PARENT) == d.u64[0]
      nt_load(win, ino)
      as_set(win, N_CUR, clamp(cur, 0, as_get(win, N_LEN)))
      as_set(win, N_TOP, clamp(top, 0, 4000))
      as_set(win, N_LTOP, clamp(ltop, 0, 200))
      ret
    end
  end
  if k != 0
    nt_open_first(win)
  end
endfn
