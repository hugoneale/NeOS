; pkg/sheets: what is done to cells: changes that can be undone, names that move with a copied formula, filling, sorting, files.
; The steps that can be taken back, one behind the other. A step: cell (2 bytes), its look (2), the length of its text (1),
; the text, then the length of all that (2) and the number of the action it belongs to (1). Undo from 0, redo from SPS_UHALF
static SPS_U 524288
const SPS_UHALF 262144
static SPS_T 4096
; SPS_X: the tops of the two stacks, the action counted
const SPS_UTOP 24
const SPS_RTOP 25
const SPS_ACT 26
const SPS_DIRTY 27
const SPS_CUR 28
const SPS_ANC 29
const SPS_MSG 30
const SPS_INO 31
const SPS_NAMEN 32

; note what cell holds now on stack which (0 undo, 1 redo)
fn sps_note which:i64 cell:i64
  u = static SPS_U
  h = static SPS_H
  base = which * SPS_UHALF
  top = sps_g(SPS_UTOP + which)
  t = sps_c(cell, 0)
  n = t >> 32
  o = t & 0xffffffff
  if top + n + 8 > SPS_UHALF
    ; full: forget the oldest by starting again
    top = 0
  end
  p = base + top
  u[p] = cell & 255
  u[p + 1] = cell >> 8
  look = sps_c(cell, 2) & SPS_LOOK
  u[p + 2] = look & 255
  u[p + 3] = look >> 8
  u[p + 4] = n
  for i 0 n
    u[p + 5 + i] = h[o + i]
  end
  q = p + 5 + n
  u[q] = (n + 8) & 255
  u[q + 1] = (n + 8) >> 8
  u[q + 2] = sps_g(SPS_ACT) & 255
  sps_s(SPS_UTOP + which, top + n + 8)
endfn

; put s into cell so that it can be undone
fn sps_change cell:i64 s:buf
  sps_note(0, cell)
  sps_s(SPS_RTOP, 0)
  if sps_set(cell, s) == 0
    sps_s(SPS_MSG, AT_SPS_M_FULL)
  end
  sps_s(SPS_DIRTY, 1)
endfn

; change how cell looks so that it can be undone
fn sps_relook cell:i64 mask:i64 val:i64
  sps_note(0, cell)
  sps_s(SPS_RTOP, 0)
  w = sps_c(cell, 2)
  sps_cs(cell, 2, (w & (0xffffffff ^ mask)) | val)
  sps_s(SPS_DIRTY, 1)
endfn

; a new action begins: what follows is undone together
fn sps_act
  sps_s(SPS_ACT, sps_g(SPS_ACT) + 1)
endfn

; take the newest action on stack which back, noting on the other how to do it again. 1 when there was one
fn sps_back which:i64 -> i64
  u = static SPS_U
  t = static SPS_T
  base = which * SPS_UHALF
  top = sps_g(SPS_UTOP + which)
  if top == 0
    ret 0
  end
  act = u[base + top - 1]
  sps_act()
  last = 0
  loop
    if top == 0
      break
    end
    q = base + top
    if u[q - 1] != act
      break
    end
    size = u[q - 3] | (u[q - 2] << 8)
    p = q - size
    cell = u[p] | (u[p + 1] << 8)
    look = u[p + 2] | (u[p + 3] << 8)
    n = u[p + 4]
    for i 0 n
      t[i] = u[p + 5 + i]
    end
    top -= size
    sps_note(1 - which, cell)
    s = slice t 0 n
    sps_cs(cell, 2, (sps_c(cell, 2) & (0xffffffff ^ SPS_LOOK)) | look)
    sps_set(cell, s)
    last = cell
  end
  sps_s(SPS_UTOP + which, top)
  sps_s(SPS_CUR, last)
  sps_s(SPS_ANC, last)
  sps_s(SPS_DIRTY, 1)
  ret 1
endfn

; ---------------------------------------------------------------- names that move
; the formula src as it reads dr rows down and dc columns right: names without $ move, those that leave the table become #REF!
fn sps_shift src:buf dst:buf drc:i64 -> i64
  n = len(src)
  dr = sar(drc, 32)
  dc = sar(drc << 32, 32)
  o = 0
  i = 0
  if n == 0
    ret 0
  end
  if src[0] != 61
    for k 0 n
      dst[k] = src[k]
    end
    ret n
  end
  prev = 0
  col = 0
  row = 0
  nd = 0
  d = 0
  while i < n
    c = src[i]
    ; a name starts here if nothing of a longer name stands before it
    j = i
    absc = 0
    absr = 0
    isref = 0
    if sps_alnum(prev) == 0
      if c == 36
        absc = 1
        j += 1
      end
      if j < n
        col = (src[j] & 0xdf) - 65
        if col u< 26
          if src[j] >= 65
            j += 1
            if j < n
              if src[j] == 36
                absr = 1
                j += 1
              end
            end
            row = 0
            nd = 0
            while j < n
              d = src[j]
              if d < 48
                break
              end
              if d > 57
                break
              end
              row = row * 10 + d - 48
              nd += 1
              j += 1
            end
            if nd > 0
              if nd < 5
                isref = 1
                if j < n
                  if sps_alnum(src[j]) != 0
                    isref = 0
                  end
                  if src[j] == 40
                    isref = 0
                  end
                end
              end
            end
          end
        end
      end
    end
    if isref != 0
      if absc == 0
        col += dc
      end
      if absr == 0
        row += dr
      end
      bad = 0
      if col u>= 26
        bad = 1
      end
      if row < 1
        bad = 1
      end
      if row > SPS_ROWS
        bad = 1
      end
      if o < 230
        if bad != 0
          dst[o] = 35
          dst[o + 1] = 82
          dst[o + 2] = 69
          dst[o + 3] = 70
          dst[o + 4] = 33
          o += 5
        else
          if absc != 0
            dst[o] = 36
            o += 1
          end
          dst[o] = 65 + col
          o += 1
          if absr != 0
            dst[o] = 36
            o += 1
          end
          o = sps_digits(dst, o, row, 0)
        end
      end
      prev = 48
      i = j
    else
      if o < 250
        dst[o] = c
        o += 1
      end
      prev = c
      i += 1
    end
  end
  ret o
endfn

fn sps_alnum c:i64 -> i64
  if c >= 48
    if c <= 57
      ret 1
    end
  end
  c = c & 0xdf
  if c >= 65
    if c <= 90
      ret 1
    end
  end
  ret 0
endfn

; what is chosen: r0 | c0 << 16 | r1 << 32 | c1 << 48, the ends counted in
fn sps_range -> i64
  a = sps_g(SPS_CUR)
  b = sps_g(SPS_ANC)
  r0 = imin(a / SPS_COLS, b / SPS_COLS)
  r1 = imax(a / SPS_COLS, b / SPS_COLS)
  c0 = imin(a % SPS_COLS, b % SPS_COLS)
  c1 = imax(a % SPS_COLS, b % SPS_COLS)
  ret r0 | (c0 << 16) | (r1 << 32) | (c1 << 48)
endfn

; copy cell from to cell to, its names moved by the way between them, and its look
fn sps_copy_cell from:i64 to:i64
  t = static SPS_T
  a = slice t 0 256
  n = sps_text(from, a)
  a = slice t 0 n
  b = slice t 256 256
  dr = to / SPS_COLS - from / SPS_COLS
  dc = to % SPS_COLS - from % SPS_COLS
  m = sps_shift(a, b, (dr << 32) | (dc & 0xffffffff))
  b = slice t 256 m
  sps_change(to, b)
  sps_cs(to, 2, (sps_c(to, 2) & (0xffffffff ^ SPS_LOOK)) | (sps_c(from, 2) & SPS_LOOK))
endfn

; fill what is chosen from its top row (down = 1) or its left column
fn sps_fill down:i64
  r = sps_range()
  r0 = r & 65535
  c0 = (r >> 16) & 65535
  r1 = ((r >> 32) & 65535) + 1
  c1 = ((r >> 48) & 65535) + 1
  sps_act()
  for rr r0 r1
    for cc c0 c1
      if down != 0
        if rr > r0
          sps_copy_cell(r0 * SPS_COLS + cc, rr * SPS_COLS + cc)
        end
      else
        if cc > c0
          sps_copy_cell(rr * SPS_COLS + c0, rr * SPS_COLS + cc)
        end
      end
    end
  end
endfn

; empty what is chosen
fn sps_clear_sel
  t = static SPS_T
  r = sps_range()
  r0 = r & 65535
  c0 = (r >> 16) & 65535
  r1 = imin(((r >> 32) & 65535) + 1, imax(sps_g(SPS_USEDR), r0 + 1))
  c1 = ((r >> 48) & 65535) + 1
  e = slice t 0 0
  sps_act()
  for rr r0 r1
    for cc c0 c1
      cell = rr * SPS_COLS + cc
      if sps_c(cell, 0) != 0
        sps_change(cell, e)
      end
    end
  end
endfn

; ---------------------------------------------------------------- sorting
; rows by their order: the row numbers, then for the writing back the texts
static SPS_SO 4096

; 1 when cell a belongs before cell b: numbers before text before nothing, numbers by size, text by letters (capitals the same)
fn sps_before a:i64 b:i64 -> i64
  h = static SPS_H
  ka = sps_kind(a)
  kb = sps_kind(b)
  ra = 2
  rb = 2
  if ka == SPS_K_NUM
    ra = 0
  end
  if ka == SPS_K_FORM
    ra = 0
  end
  if ka == SPS_K_TEXT
    ra = 1
  end
  if kb == SPS_K_NUM
    rb = 0
  end
  if kb == SPS_K_FORM
    rb = 0
  end
  if kb == SPS_K_TEXT
    rb = 1
  end
  if ra != rb
    if ra < rb
      ret 1
    end
    ret 0
  end
  if ra == 0
    if sps_c(a, 1) < sps_c(b, 1)
      ret 1
    end
    ret 0
  end
  if ra == 2
    ret 0
  end
  ta = sps_c(a, 0)
  tb = sps_c(b, 0)
  na = ta >> 32
  nb = tb >> 32
  oa = ta & 0xffffffff
  ob = tb & 0xffffffff
  n = imin(na, nb)
  for i 0 n
    ca = sps_low(h[oa + i])
    cb = sps_low(h[ob + i])
    if ca != cb
      if ca < cb
        ret 1
      end
      ret 0
    end
  end
  if na < nb
    ret 1
  end
  ret 0
endfn

fn sps_low c:i64 -> i64
  if c >= 65
    if c <= 90
      ret c + 32
    end
  end
  ret c
endfn

; sort the rows of what is chosen by the column the cursor is in; with one cell chosen, all the rows of the table below the
; first, which is taken for the headings. down: largest first
fn sps_sort down:i64
  so = static SPS_SO
  g = static SPS_H2
  t = static SPS_T
  r = sps_range()
  r0 = r & 65535
  c0 = (r >> 16) & 65535
  r1 = ((r >> 32) & 65535) + 1
  c1 = ((r >> 48) & 65535) + 1
  key = sps_g(SPS_CUR) % SPS_COLS
  if sps_g(SPS_CUR) == sps_g(SPS_ANC)
    r0 = 1
    r1 = sps_g(SPS_USEDR)
    c0 = 0
    c1 = sps_g(SPS_USEDC)
  end
  r1 = imin(r1, sps_g(SPS_USEDR))
  n = r1 - r0
  if n < 2
    ret
  end
  for i 0 n
    so.u64[i] = r0 + i
  end
  ; by insertion: rows that are equal keep their order
  for i 1 n
    v = so.u64[i]
    j = i
    while j > 0
      p = so.u64[j - 1]
      fwd = sps_before(v * SPS_COLS + key, p * SPS_COLS + key)
      if down != 0
        fwd = sps_before(p * SPS_COLS + key, v * SPS_COLS + key)
        ; nothing stays at the end either way
        if sps_kind(v * SPS_COLS + key) == SPS_K_NONE
          fwd = 0
        end
        if sps_kind(p * SPS_COLS + key) == SPS_K_NONE
          if sps_kind(v * SPS_COLS + key) != SPS_K_NONE
            fwd = 1
          end
        end
      end
      if fwd == 0
        break
      end
      so.u64[j] = p
      j -= 1
    end
    so.u64[j] = v
  end
  ; the texts and looks of all the rows, in their new order, set aside; then written back with their names moved
  o = 0
  for i 0 n
    from = so.u64[i]
    for cc c0 c1
      cell = from * SPS_COLS + cc
      a = slice g o 256
      m = sps_text(cell, a)
      g[o + 256] = m
      g[o + 257] = sps_c(cell, 2) & 255
      g[o + 258] = (sps_c(cell, 2) >> 8) & 7
      o += 260
    end
  end
  sps_act()
  o = 0
  for i 0 n
    from = so.u64[i]
    to = r0 + i
    for cc c0 c1
      cell = to * SPS_COLS + cc
      m = g[o + 256]
      a = slice g o m
      b = slice t 0 256
      k = sps_shift(a, b, ((to - from) << 32))
      b = slice t 0 k
      look = (g[o + 257] | (g[o + 258] << 8)) & SPS_LOOK
      if from != to
        sps_change(cell, b)
        sps_cs(cell, 2, (sps_c(cell, 2) & (0xffffffff ^ SPS_LOOK)) | look)
      end
      o += 260
    end
  end
endfn

; ---------------------------------------------------------------- files: comma separated values
static SPS_F 524288
const SPS_FN 33

fn sps_o c:i64
  f = static SPS_F
  n = sps_g(SPS_FN)
  if n < 524000
    f[n] = c
    sps_s(SPS_FN, n + 1)
  end
endfn

; the table as text into SPS_F: formulas as they were typed, numbers as they are shown. sepc: what stands between cells
; (a comma for a file, a tab for the clipboard). Only rows r0 to r1 and columns c0 to c1, packed in rc like sps_range
fn sps_write rc:i64 sepc:i64 -> i64
  t = static SPS_T
  r0 = rc & 65535
  c0 = (rc >> 16) & 65535
  r1 = ((rc >> 32) & 65535) + 1
  c1 = ((rc >> 48) & 65535) + 1
  sps_s(SPS_FN, 0)
  for rr r0 r1
    for cc c0 c1
      cell = rr * SPS_COLS + cc
      if cc > c0
        sps_o(sepc)
      end
      b = slice t 0 256
      n = sps_text(cell, b)
      w = sps_c(cell, 2)
      if w & 15 == SPS_K_NUM
        n = sps_fmt(sps_c(cell, 1), (w >> 4) & 15, b)
      end
      q = 0
      for i 0 n
        c = t[i]
        if c == sepc
          q = 1
        end
        if c == 34
          q = 1
        end
        if c == 10
          q = 1
        end
      end
      if q != 0
        sps_o(34)
      end
      for i 0 n
        if t[i] == 34
          sps_o(34)
        end
        sps_o(t[i])
      end
      if q != 0
        sps_o(34)
      end
    end
    sps_o(13)
    sps_o(10)
  end
  ret sps_g(SPS_FN)
endfn

; the text in SPS_F (n bytes) into the table from cell at on. Commas, semicolons or tabs between cells: whichever the first
; line has most of. undo: 1 when the cells are to be changed so that it can be undone (pasting), 0 for a file just opened
fn sps_read n:i64 at:i64 undo:i64
  f = static SPS_F
  t = static SPS_T
  nc = 0
  ns = 0
  nt = 0
  for i 0 n
    c = f[i]
    if c == 10
      break
    end
    if c == 44
      nc += 1
    end
    if c == 59
      ns += 1
    end
    if c == 9
      nt += 1
    end
  end
  sepc = 44
  if ns > nc
    sepc = 59
    nc = ns
  end
  if nt > nc
    sepc = 9
  end
  row = at / SPS_COLS
  col0 = at % SPS_COLS
  col = col0
  i = 0
  ; a mark at the start of the file is no text
  if n >= 3
    if f[0] == 0xef
      if f[1] == 0xbb
        i = 3
      end
    end
  end
  m = 0
  inq = 0
  loop
    c = 0 - 1
    if i < n
      c = f[i]
    end
    i += 1
    done = 0
    if inq != 0
      if c == 34
        if i < n
          if f[i] == 34
            i += 1
            if m < 250
              t[m] = 34
              m += 1
            end
          else
            inq = 0
          end
        else
          inq = 0
        end
      else
        if c < 0
          done = 2
        else
          if m < 250
            t[m] = c
            m += 1
          end
        end
      end
    else
      if c == 34
        if m == 0
          inq = 1
        else
          t[m] = c
          m += 1
        end
      else
        if c == sepc
          done = 1
        end
        if c == 10
          done = 2
        end
        if c < 0
          done = 2
        end
        if done == 0
          if c != 13
            if m < 250
              t[m] = c
              m += 1
            end
          end
        end
      end
    end
    if c < 0
      if m == 0
        if col == col0
          break
        end
      end
    end
    if done != 0
      if row < SPS_ROWS
        if col < SPS_COLS
          s = slice t 0 m
          cell = row * SPS_COLS + col
          if undo != 0
            sps_change(cell, s)
          else
            sps_set(cell, s)
          end
        end
      end
      m = 0
      col += 1
      if done == 2
        row += 1
        col = col0
      end
    end
    if c < 0
      break
    end
  end
endfn

; an empty table
fn sps_empty
  c = static SPS_C
  for i 0 41600
    c.u64[i] = 0
  end
  sps_s(SPS_HTOP, 0)
  sps_s(SPS_UTOP, 0)
  sps_s(SPS_RTOP, 0)
  sps_s(SPS_CUR, 0)
  sps_s(SPS_ANC, 0)
  sps_s(SPS_DIRTY, 0)
  sps_s(SPS_INO, 0)
  sps_s(SPS_NAMEN, 0)
  sps_s(SPS_USEDR, 0)
  sps_s(SPS_USEDC, 0)
endfn
