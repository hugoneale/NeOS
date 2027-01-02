; pkg/writer: the window. Two rows of tools, the pages, a line of facts at the foot; lists and questions lie over the pages.
static WRI_NM 96
static WRI_OL 4096
static WRI_LS 16384
static WRI_FD 64
; what was copied here, with its looks: text, then from byte 16384 on the looks
static WRI_CL 81920
static WRI_WB 256
bytes WRI_P_HOME "/home/neo"
bytes WRI_P_DOCS "Documents"
table WRI_SIZES 8 9 10 11 12 14 16 18 20 24 28 32 36 48 60 72
const WRI_NEXT 62
const WRI_GOAL 63
const WRI_CLICKS 64
const WRI_OVER 65
const WRI_FDN 66
const WRI_WASTXT 67
const WRI_OSEL 68
const WRI_SERIF 69
const WRI_MONO 70
; the plain text it was read from, 0 when it is a document of its own
const WRI_FROM 71
bytes WRI_P_SERIF "serif"
bytes WRI_P_MONO "mono"

; ---------------------------------------------------------------- files
; the folder new documents go to: /home/neo/Documents
fn wri_docs -> i64
  b = static WRI_WB
  n = WRI_P_HOME.len
  for i 0 n
    b[i] = WRI_P_HOME(i)
  end
  s = slice b 0 n
  home = afs_resolve(1, s)
  if home == 0
    ret 0
  end
  n = WRI_P_DOCS.len
  for i 0 n
    b[i] = WRI_P_DOCS(i)
  end
  s = slice b 0 n
  d = vfs_find(home, s)
  if d == 0
    d = vfs_make(home, s, VKIND_DIR)
  end
  ret d
endfn

; what file i is by its name: 1 Rich Text, 2 plain text, 0 neither
fn wri_kind i:i64 -> i64
  b = static WRI_WB
  if vfs_kind(i) != VKIND_FILE
    ret 0
  end
  t = slice b 128 96
  n = vfs_name(i, t)
  if n < 5
    ret 0
  end
  if b[128 + n - 4] != 46
    ret 0
  end
  e = (tt_low(b[128 + n - 3]) << 16) | (tt_low(b[128 + n - 2]) << 8) | tt_low(b[128 + n - 1])
  if e == 0x727466
    ret 1
  end
  if e == 0x747874
    ret 2
  end
  ret 0
endfn

fn wri_scan d:i64
  l = static WRI_LS
  o = static WRI_OL
  n = imin(vfs_list(d, l), 2000)
  k = wri_g(WRI_NOPEN)
  for i 0 n
    f = l.u64[i]
    if wri_kind(f) != 0
      if k < 200
        o.u64[k] = f
        k += 1
      end
    end
  end
  wri_s(WRI_NOPEN, k)
endfn

; every document in the home folder and the folders in it
fn wri_find_docs
  l = static WRI_LS
  o = static WRI_OL
  wri_s(WRI_NOPEN, 0)
  d = wri_docs()
  if d == 0
    ret
  end
  home = vfs_parent(d)
  wri_scan(d)
  wri_scan(home)
  n = imin(vfs_list(home, l), 2000)
  m = 0
  for i 0 n
    f = l.u64[i]
    if vfs_kind(f) == VKIND_DIR
      if f != d
        if m < 24
          o.u64[220 + m] = f
          m += 1
        end
      end
    end
  end
  for i 0 m
    wri_scan(o.u64[220 + i])
  end
  wri_s(WRI_OPENTOP, 0)
  wri_s(WRI_OSEL, 0)
endfn

; read file ino into the window
fn wri_load ino:i64
  f = static WRI_F
  b = static WRI_NM
  n = afs_size(ino)
  if n > WRI_FMAX
    wri_s(WRI_MSG, AT_WRI_M_BIG)
    ret
  end
  if wri_f_room(imax(n, 16)) == 0
    wri_s(WRI_MSG, AT_WRI_M_BIG)
    ret
  end
  if afs_read(ino, 0, f, n) != n
    wri_s(WRI_MSG, AT_WRI_M_BIG)
    ret
  end
  wri_clear()
  wri_s(WRI_MSG, 0)
  wri_s(WRI_WASTXT, 0)
  if wri_r_rtf(n) == 0
    wri_r_txt(n)
    wri_s(WRI_WASTXT, 1)
    wri_s(WRI_MSG, AT_WRI_M_TXT)
  end
  if wri_g(WRI_LEN) >= WRI_MAX - 2
    wri_s(WRI_MSG, AT_WRI_M_LONG)
  end
  t = slice b 0 90
  m = vfs_name(ino, t)
  wri_s(WRI_INO, ino)
  ; a text file is not written over: its name is ready for a Rich Text copy
  if wri_g(WRI_WASTXT) != 0
    wri_s(WRI_INO, 0)
    wri_s(WRI_FROM, ino)
    if m > 4
      b[m - 3] = 114
      b[m - 2] = 116
      b[m - 1] = 102
    end
  end
  wri_s(WRI_NAMEN, m)
  wri_s(WRI_STALE, 1)
  wri_s(WRI_UNSAVED, 0)
  wri_s(WRI_MODE, 0)
endfn

; write the document to file ino
fn wri_store ino:i64
  f = static WRI_F
  wri_s(WRI_FFULL, 0)
  n = wri_w_rtf()
  if wri_g(WRI_FFULL) != 0
    ; not all of it could be written: the file stays as it was
    wri_s(WRI_MSG, AT_WRI_M_FULL)
    ret
  end
  if afs_put(ino, f, n) == 0
    wri_s(WRI_MSG, AT_WRI_M_FULL)
    ret
  end
  wri_s(WRI_INO, ino)
  wri_s(WRI_UNSAVED, 0)
  wri_s(WRI_WASTXT, 0)
  wri_s(WRI_MSG, AT_WRI_M_SAVED)
  wri_s(WRI_MODE, 0)
  wri_after()
endfn

; what was waiting for the document to be saved or given up: 1 a new one, 2 the list to open from, 4 closing
fn wri_after
  nx = wri_g(WRI_NEXT)
  wri_s(WRI_NEXT, 0)
  if nx == 1
    wri_clear()
    wri_s(WRI_MSG, 0)
  end
  if nx == 2
    wri_find_docs()
    wri_s(WRI_MODE, 1)
  end
  if nx == 4
    wri_s(WRI_UNSAVED, 0)
    wm_close(cw())
  end
  if nx & 255 == 5
    wri_load(nx >> 8)
  end
endfn

; save under the name in the field
fn wri_save_named
  b = static WRI_NM
  n = wri_g(WRI_NAMEN)
  if n == 0
    wri_s(WRI_MSG, AT_WRI_M_NAME)
    ret
  end
  ; .rtf unless the name ends so
  has = 0
  if n > 4
    if b[n - 4] == 46
      if tt_low(b[n - 3]) == 114
        if tt_low(b[n - 2]) == 116
          if tt_low(b[n - 1]) == 102
            has = 1
          end
        end
      end
    end
  end
  if has == 0
    if n > 80
      n = 80
    end
    b[n] = 46
    b[n + 1] = 114
    b[n + 2] = 116
    b[n + 3] = 102
    n += 4
    wri_s(WRI_NAMEN, n)
  end
  d = wri_docs()
  if d == 0
    wri_s(WRI_MSG, AT_WRI_M_FULL)
    ret
  end
  s = slice b 0 n
  ino = vfs_find(d, s)
  if ino != 0
    if ino != wri_g(WRI_INO)
      if wri_g(WRI_OVER) != ino
        wri_s(WRI_OVER, ino)
        wri_s(WRI_MSG, AT_WRI_M_EXISTS)
        ret
      end
    end
  else
    ino = vfs_make(d, s, VKIND_FILE)
    if ino == 0
      wri_s(WRI_MSG, AT_WRI_M_FULL)
      ret
    end
  end
  wri_s(WRI_OVER, 0)
  wri_store(ino)
endfn

fn wri_save
  if wri_g(WRI_INO) == 0
    wri_s(WRI_MODE, 2)
    wri_s(WRI_OVER, 0)
    ret
  end
  wri_store(wri_g(WRI_INO))
endfn

; do nx (see wri_after), asking first when there is work to lose
fn wri_then nx:i64
  wri_s(WRI_NEXT, nx)
  wri_s(WRI_MENU, 0)
  if wri_g(WRI_UNSAVED) != 0
    wri_s(WRI_MODE, 3)
    ret
  end
  wri_after()
endfn

; ---------------------------------------------------------------- copy, paste, find
fn wri_copy
  c = static WRI_CL
  t = static WRI_T
  a = static WRI_A
  r = wri_sel()
  lo = r >> 32
  n = imin((r & 0xffffffff) - lo, 16384)
  if n <= 0
    ret
  end
  if n == 1
    if t[lo] == WRI_PIC
      wri_pic_copy(wri_at(lo) & 63)
      ret
    end
  end
  for i 0 n
    c[i] = t[lo + i]
    c.u32[4096 + i] = a.u32[lo + i]
  end
  wri_s(WRI_CLIPN, n)
  ; the clipboard is UTF-8 like the rest of NeOS, this document is a byte a letter
  u = static WRI_U8
  m = 0
  for i 0 n
    v = c[i]
    if v - 128 u< 32
      v = TT_CP(v - 128)
    end
    if v != WRI_PIC
      o = slice u m 4
      m += u8_put(o, v)
    end
  end
  m = u8_fit(u, m, 16384)
  s = slice u 0 m
  clip_set(s)
  ; and with its looks, for every app that reads Rich Text
  wri_s(WRI_RTO, 1)
  wri_s(WRI_FFULL, 0)
  m = wri_w_part(lo, lo + n) + wri_g(WRI_FFULL) * 65536
  wri_s(WRI_RTO, 0)
  f = static WRI_F
  wri_s(WRI_BIG, 1)
  if m <= 16384
    wri_s(WRI_BIG, 0)
    s = slice f 0 m
    col = WRI_PAL((wri_lk(lo) >> 16) & 15)
    if col == WRI_PAL(0)
      col = 0
    end
    clip_form(0, s, col | (A_WRITER + 1) << 24)
  end
endfn
static WRI_U8 49160
; the clipboard in this document's letters, into WRI_U8: how many
fn wri_clip -> i64
  k = static CLIP
  u = static WRI_U8
  n = clip_len()
  s = slice k 0 n
  m = 0
  i = 0
  while i < n
    r = tt_next(TT_U8, s, i)
    i += r >> 32
    b = r & 0xffffffff
    if b >= 256
      ; this document has no such letter
      wri_s(WRI_MSG, AT_WRI_M_LETTER)
      b = 63
    end
    u[m] = b
    m += 1
  end
  ret m
endfn

const WRI_BIG 78
const WRI_PLO 79
const WRI_PLN 80
const WRI_PBA 81
const WRI_PPA 82
const WRI_PHOW 83
const WRI_PWHO 84
; what was copied here last is still what the clipboard holds: 1 when WRI_CL can be taken as it is. n letters of it are in WRI_U8
fn wri_ours n:i64 -> i64
  c = static WRI_CL
  k = static WRI_U8
  m = wri_g(WRI_CLIPN)
  if m == 0
    ret 0
  end
  if clip_rlen() == 0
    if wri_g(WRI_BIG) == 0
      ret 0
    end
  end
  j = 0
  for i 0 m
    if c[i] != WRI_PIC
      if j >= n
        ret 0
      end
      if k[j] != c[i]
        ret 0
      end
      j += 1
    end
  end
  if j != n
    ret 0
  end
  ret 1
endfn

; what is on the clipboard with its looks, into WRI_CL: how many letters, 0 when it has no looks
fn wri_styled n:i64 -> i64
  wri_s(WRI_PWHO, A_WRITER + 1)
  if wri_ours(n) != 0
    ret wri_g(WRI_CLIPN)
  end
  wri_s(WRI_PWHO, (clip_look() >> 24) & 511)
  m = clip_rich()
  if m < 6
    ret 0
  end
  if wri_f_room(m) == 0
    ret 0
  end
  f = static WRI_F
  k = static CLIPR
  for i 0 m
    f[i] = k[i]
  end
  paper = wri_g(WRI_PAPER)
  wri_s(WRI_RTO, 1)
  ok = wri_r_run(m)
  wri_s(WRI_RTO, 0)
  wri_s(WRI_PAPER, paper)
  wri_s(WRI_CLIPN, 0)
  if ok == 0
    ret 0
  end
  ret wri_g(WRI_RN)
endfn

; letter 1 with look v takes the place of what is chosen
fn wri_put_pic i:i64
  if i < 0
    wri_s(WRI_MSG, AT_WRI_M_PIC)
    ret
  end
  b = static WRI_WB
  b[0] = WRI_PIC
  if gget(G_TICK) < wri_g(WRI_BELOW)
    wri_s(WRI_BELOW, 0)
    n = wri_g(WRI_LEN) - 1
    wri_s(WRI_CUR, n)
    wri_s(WRI_ANC, n)
    b[0] = 10
    s = slice b 0 1
    wri_type(s)
    b[0] = WRI_PIC
  end
  s = slice b 0 1
  r = wri_sel()
  lo = r >> 32
  if wri_put(lo, (r & 0xffffffff) - lo, s, wri_pic_look(i, 0)) == 0
    wri_s(WRI_MSG, AT_WRI_M_LONG)
    ret
  end
  wri_s(WRI_CUR, lo + 1)
  wri_s(WRI_ANC, lo + 1)
  wri_s(WRI_TYPING, 0)
endfn

; files that were copied or carried here: the pictures among them go into the document. 0 when there was none
fn wri_put_files -> i64
  m = clip_rich()
  k = static CLIPR
  dir = 0
  done = 0
  a = 0
  while a < m
    e = a
    while e < m
      if k[e] == 10
        break
      end
      e += 1
    end
    w = e - a
    if w > 4
      s = slice k a w
      if k[a] == 47
        dir = afs_resolve(1, s)
      else
        end_ = tt_low(k[e - 3]) << 16 | tt_low(k[e - 2]) << 8 | tt_low(k[e - 1])
        pic = 0
        if end_ == 0x706e67
          pic = 1
        end
        if end_ == 0x6a7067
          pic = 1
        end
        if end_ == 0x706567
          pic = 1
        end
        if pic != 0
          if dir != 0
            ino = vfs_find(dir, s)
            if ino != 0
              wri_put_pic(wri_pic_from(ino))
              done += 1
            end
          end
        end
      end
    end
    a = e + 1
  end
  ret done
endfn

; paste: a picture, the pictures among files, or text with its looks (wri_restyle has the other ways, asked for just after), else plain
; text in the look of now
fn wri_paste
  if clip_kind() == 1
    wri_put_pic(wri_pic_from(0))
    ret
  end
  if clip_kind() == 2
    if wri_put_files() != 0
      ret
    end
  end
  c = static WRI_CL
  k = static WRI_U8
  n = wri_clip()
  if n == 0
    ret
  end
  m = 0
  if clip_kind() == 0
    m = wri_styled(n)
  end
  r = wri_sel()
  lo = r >> 32
  base = wri_pend()
  para = wri_para(r & 0xffffffff)
  if m != 0
    n = m
  else
    for i 0 n
      c[i] = k[i]
    end
    wri_s(WRI_CLIPN, 0)
  end
  s = slice c 0 n
  if wri_put(lo, (r & 0xffffffff) - lo, s, base) == 0
    wri_s(WRI_MSG, AT_WRI_M_LONG)
    ret
  end
  wri_s(WRI_CUR, lo + n)
  wri_s(WRI_ANC, lo + n)
  wri_s(WRI_TYPING, 0)
  if m == 0
    ret
  end
  wri_s(WRI_PLO, lo)
  wri_s(WRI_PLN, n)
  wri_s(WRI_PBA, base & WRI_CHAR)
  wri_s(WRI_PPA, para)
  if wri_restyle(0) != 0
    wri_s(WRI_MENU, 3)
  end
endfn

; the text pasted last is set as it was where it comes from (0), in the face, size and colour of this document (1) or wholly in the look
; around it (2). 1 when it had another look than that
fn wri_restyle how:i64 -> i64
  c = static WRI_CL
  a = static WRI_A
  lo = wri_g(WRI_PLO)
  n = wri_g(WRI_PLN)
  base = wri_g(WRI_PBA)
  para = wri_g(WRI_PPA)
  other = 0
  for i 0 n
    v = c.u32[4096 + i]
    if c[i] != WRI_PIC
      p = 0
      if c[i] == 10
        p = v & WRI_PARA
        if p != para
          other = 1
        end
        if how == 2
          p = para
        end
      end
      if v & WRI_CHAR != base
        other = 1
      end
      if how == 1
        v = (base & 0xf0fff) | (v & 0xf000)
      end
      if how == 2
        v = base
      end
      v = (v & WRI_CHAR) | p
    end
    a.u32[lo + i] = v
  end
  wri_s(WRI_PHOW, how)
  wri_s(WRI_STALE, 1)
  wri_s(WRI_UNSAVED, 1)
  ret other
endfn

; choose the next place the words in the find field stand, from the caret on and round again; capitals do not matter
fn wri_find_next
  t = static WRI_T
  q = static WRI_FD
  m = wri_g(WRI_FDN)
  n = wri_g(WRI_LEN)
  if m == 0
    ret
  end
  r = wri_sel()
  from = r & 0xffffffff
  if (r >> 32) == from
    from = r >> 32
  end
  for k 0 n
    p = from + k
    if p >= n
      p -= n
    end
    if p + m <= n
      ok = 1
      for j 0 m
        if tt_low(t[p + j]) != tt_low(q[j])
          ok = 0
          break
        end
      end
      if ok != 0
        wri_s(WRI_ANC, p)
        wri_s(WRI_CUR, p + m)
        wri_s(WRI_MSG, 0)
        wri_show()
        ret
      end
    end
  end
  wri_s(WRI_MSG, AT_WRI_M_NOTF)
endfn

; ---------------------------------------------------------------- moving
fn wri_is_word c:i64 -> i64
  if c > 32
    ret 1
  end
  ret 0
endfn

; the caret goes to place p; with Shift what lies between stays chosen
fn wri_go p:i64 mods:i64
  p = clamp(p, 0, wri_g(WRI_LEN) - 1)
  wri_s(WRI_CUR, p)
  if mods & 8 == 0
    wri_s(WRI_ANC, p)
  end
  wri_s(WRI_PENDON, 0)
  wri_s(WRI_TYPING, 0)
endfn

; up or down d lines, keeping to the height the caret came from
fn wri_vert d:i64 mods:i64
  wri_layout()
  cur = wri_g(WRI_CUR)
  ln = wri_line_of(cur)
  gx = wri_g(WRI_GOAL)
  if gx < 0
    gx = wri_xof(ln, cur)
  end
  to = clamp(ln + d, 0, wri_g(WRI_NLINES) - 1)
  if to == ln
    if d < 0
      wri_go(0, mods)
    else
      wri_go(wri_g(WRI_LEN) - 1, mods)
    end
  else
    wri_go(wri_at_x(to, gx), mods)
  end
  wri_s(WRI_GOAL, gx)
endfn

; the word around place p becomes what is chosen
fn wri_pick_word p:i64
  t = static WRI_T
  n = wri_g(WRI_LEN) - 1
  lo = p
  hi = p
  while lo > 0
    if wri_is_word(t[lo - 1]) == 0
      break
    end
    lo -= 1
  end
  while hi < n
    if wri_is_word(t[hi]) == 0
      break
    end
    hi += 1
  end
  wri_s(WRI_ANC, lo)
  wri_s(WRI_CUR, hi)
endfn

fn wri_pick_para p:i64
  t = static WRI_T
  n = wri_g(WRI_LEN) - 1
  lo = p
  hi = p
  while lo > 0
    if t[lo - 1] == 10
      break
    end
    lo -= 1
  end
  while hi < n
    if t[hi] == 10
      break
    end
    hi += 1
  end
  wri_s(WRI_ANC, lo)
  wri_s(WRI_CUR, hi)
endfn

; ---------------------------------------------------------------- the tools
; the look the tools show: of what is chosen, else of what is typed next
fn wri_now -> i64
  r = wri_sel()
  if (r >> 32) != (r & 0xffffffff)
    ret wri_lk(r >> 32) & WRI_CHAR
  end
  ret wri_pend()
endfn

; step the size to the next in the list, up or down
fn wri_size_step d:i64
  r = wri_sel()
  lo = r >> 32
  if (r & 0xffffffff) == lo + 1
    if wri_ch(lo) == WRI_PIC
      ; the picture that is chosen, a tenth of the page at a time
      a = static WRI_A
      v = wri_at(lo)
      wri_note(0, lo, 1, 1)
      wri_s(WRI_RTOP, 0)
      a.u32[lo] = (v & WRI_PARA) | wri_pic_look(v & 63, imax(((v >> 8) & 1023) + d * 60, 24))
      wri_s(WRI_STALE, 1)
      wri_s(WRI_UNSAVED, 1)
      wri_s(WRI_TYPING, 0)
      ret
    end
  end
  pt = (wri_now() >> 4) & 255
  to = pt
  if d > 0
    to = 72
    for i 0 16
      k = 15 - i
      if WRI_SIZES(k) > pt
        to = WRI_SIZES(k)
      end
    end
  else
    to = 8
    for i 0 16
      if WRI_SIZES(i) < pt
        to = WRI_SIZES(i)
      end
    end
  end
  wri_look(0xff0, to << 4)
endfn

fn wri_flip bit:i64
  if wri_now() & bit != 0
    wri_look(bit, 0)
  else
    wri_look(bit, bit)
  end
endfn

fn wri_zoom d:i64
  z = clamp(wri_g(WRI_ZOOM) + d, 50, 200)
  wri_s(WRI_ZOOM, z)
  wri_s(WRI_STALE, 1)
endfn

fn wri_indent d:i64
  pa = wri_para(wri_g(WRI_CUR))
  lev = clamp(((pa >> 30) & 3) + d, 0, 3)
  wri_set_para(0xc0000000, lev << 30)
endfn

; where everything is (apps/frame.p): two rows of tools, 1 the pages, 2 the foot. Among the tools: 3 how large the page is shown,
; 4 the typeface, 5 the size of the letters, 6 their colour
fn wri_tree
  a = wri_now()
  pa = wri_para(wri_g(WRI_CUR))
  fm_begin()
  r = el_open(EK_COL, 255)
  el_pad(r, 0, 0, 0)
  i = el_open(EK_COL, 7)
  el_pad(i, 4, 1, 2)
  el(i, EC_GROW, 1)
  i = fm_tools()
  el_pad(i, 0, 0, 1)
  i = fm_word_tool(10, 64, 5 << 16 | AT_WRI_NEW, 0)
  i = fm_word_tool(11, 68, 1 << 16 | AT_WRI_OPEN, 0)
  i = fm_word_tool(12, 64, 34 << 16 | AT_WRI_SAVE, 0)
  i = fm_word_tool(13, 88, 226 << 16 | AT_WRI_SAVEAS, 0)
  el(i, EC_RANK, 6)
  fm_gap(1)
  i = fm_word_tool(14, 68, 212 << 16 | AT_WRI_UNDO, 0)
  i = fm_word_tool(15, 68, 190 << 16 | AT_WRI_REDO, 0)
  fm_gap(2)
  i = fm_word_tool(19, 64, 19 << 16 | AT_WRI_FIND, 0)
  fm_gap(3)
  i = fm_tool(16, 36, 58 << 16)
  el(i, EC_RANK, 3)
  i = fm_part(3, 48, 48, 36)
  el(i, EC_RANK, 3)
  i = fm_tool(17, 36, 83 << 16)
  el(i, EC_RANK, 3)
  fm_gap(4)
  i = fm_word_tool(18, 72, AT_WRI_A4 + wri_g(WRI_PAPER), 0)
  el(i, EC_RANK, 5)
  el_close()
  i = fm_tools()
  el_pad(i, 0, 0, 1)
  i = fm_part(4, 110, 150, 36)
  i = fm_tool(21, 32, 58 << 16)
  el(i, EC_RANK, 4)
  i = fm_part(5, 32, 32, 36)
  el(i, EC_RANK, 4)
  i = fm_tool(22, 32, 83 << 16)
  el(i, EC_RANK, 4)
  fm_gap(5)
  for k 0 4
    i = fm_word_tool(23 + k, 36, AT_WRI_BB + k, (a >> (12 + k)) & 1)
    el(i, EC_RANK, 2)
  end
  i = fm_part(6, 44, 44, 36)
  fm_gap(6)
  for k 0 4
    hot_set(sel_flag((pa >> 24) & 3, k))
    i = fm_tool(30 + k, 40, (215 + k) << 16)
    el(i, EC_RANK, 3)
  end
  fm_gap(7)
  for k 0 2
    hot_set(sel_flag((pa >> 26) & 3, k + 1))
    i = fm_tool(34 + k, 40, (219 + k) << 16)
    el(i, EC_RANK, 4)
  end
  i = fm_word_tool(36, 52, AT_WRI_SP0 + ((pa >> 28) & 3), 0)
  el(i, EC_RANK, 6)
  i = fm_tool(37, 84, 85 << 16 | AT_WRI_OUT)
  el(i, EC_RANK, 5)
  i = fm_tool(38, 84, 86 << 16 | AT_WRI_IN)
  el(i, EC_RANK, 5)
  el_close()
  el_close()
  i = fm_part(1, 200, 600, 60)
  el(i, EC_GROW, 1)
  el(i, EC_GROWY, 1)
  i = fm_part(2, 200, 600, 30)
  el(i, EC_GROW, 1)
  el_close()
endfn
; what stands between the tools and is no button of the frame
fn wri_tools win:i64
  b = static WRI_WB
  a = wri_now()
  fm_draw(A_WRITER, win)
  i = fm_at(3)
  if fm_w(i) != 0
    n = uw_itoa(b, 0, wri_g(WRI_ZOOM))
    b[n] = 37
    n += 1
    s = slice b 0 n
    dsc(F_BTN, fm_x(i), fm_y(i) + 8, s, fit(fm_w(i), th_ink()))
  end
  i = fm_at(4)
  if fm_w(i) != 0
    fam = a & 15
    if fam >= tt_families()
      fam = wri_g(WRI_SANS)
    end
    n = tt_fam_name(fam, b)
    s = slice b 0 n
    hot_set(sel_flag(wri_g(WRI_MENU), 1))
    btns(20, fm_x(i), fm_y(i), fm_w(i), s)
  end
  i = fm_at(5)
  if fm_w(i) != 0
    n = uw_itoa(b, 0, (a >> 4) & 255)
    s = slice b 0 n
    dsc(F_BTN, fm_x(i), fm_y(i) + 8, s, fit(fm_w(i), th_ink()))
  end
  i = fm_at(6)
  if fm_w(i) != 0
    tx = fm_x(i)
    y = fm_y(i)
    btn_box(tx, y, 44, 36, sel_flag(wri_g(WRI_MENU), 2))
    rrect(tx + 11, y + 8, 22, 20, pk(5, th_line(), 256))
    rrect(tx + 12, y + 9, 20, 18, pk(4, WRI_PAL((a >> 16) & 15), 256))
    hit(27, tx, y, 44, 36)
  end
endfn

; the lists that drop from the tools
fn wri_menus
  b = static WRI_WB
  m = wri_g(WRI_MENU)
  if m == 1
    nf = imin(tt_families(), 16)
    i = fm_at(4)
    mx = fm_x(i)
    my = fm_y(i) + 40
    rrect(mx, my + 2, 260, nf * 36 + 12, pk(10, 0x30121a, 50))
    rrect(mx, my, 260, nf * 36 + 12, pk(10, th_card(), 256))
    hit(99, mx, my, 260, nf * 36 + 12)
    for k 0 nf
      n = tt_fam_name(k, b)
      s = slice b 0 n
      fu = tt_pick(k, 0)
      tt_text(fu, 18, ((mx + 16) << 16) | (my + 30 + k * 36), s, th_ink())
      hit(100 + k, mx + 4, my + 6 + k * 36, 252, 36)
    end
  end
  if m == 2
    i = fm_at(6)
    mx = fm_x(i)
    my = fm_y(i) + 40
    rrect(mx, my + 2, 292, 84, pk(10, 0x30121a, 50))
    rrect(mx, my, 292, 84, pk(10, th_card(), 256))
    hit(99, mx, my, 292, 84)
    for k 0 16
      sx = mx + 12 + (k & 7) * 34
      sy = my + 12 + (k >> 3) * 34
      rrect(sx, sy, 28, 28, pk(6, th_line(), 256))
      rrect(sx + 1, sy + 1, 26, 26, pk(5, WRI_PAL(k), 256))
      hit(150 + k, sx, sy, 30, 30)
    end
  end
endfn

table WRI_HOWK 107 109 116
table WRI_HOWI 120 76 136
; how the text that was just pasted is to look: below its end
fn wri_how
  b = static WRI_WB
  ln = wri_line_of(wri_g(WRI_CUR))
  w = 320
  h = 158
  mx = wri_page_x() + wri_xof(ln, wri_g(WRI_CUR)) + 16
  my = wri_line_sy(ln) + wri_l(ln, WRI_L_H) + 10
  if my + h > wri_g(WRI_VY) + wri_g(WRI_VH) - 8
    my = imax(wri_line_sy(ln) - h - 10, wri_g(WRI_VY) + 8)
  end
  mx = clamp(mx, wri_g(WRI_VX) + 8, imax(wri_g(WRI_VX) + wri_g(WRI_VW) - w - 8, wri_g(WRI_VX) + 8))
  rrect(mx, my + 3, w, h, pk(12, 0x30121a, 50))
  edged(mx, my, w, h, 12)
  hit(99, mx, my, w, h)
  who = AT_WRI_PASTED
  if wri_g(WRI_PWHO) == A_WRITER + 1
    who = AT_WRI_PASTEDW
  end
  if wri_g(WRI_PWHO) == A_BROWSER + 1
    who = AT_WRI_PASTEDB
  end
  dk(F_SMALL, mx + 16, my + 11, who, th_muted())
  for i 0 3
    ry = my + 36 + i * 39
    on = 0
    if wri_g(WRI_PHOW) == i
      on = 1
    end
    row_bg(mx + 6, ry, w - 12, 38, on)
    ic(WRI_HOWI(i), mx + 16, ry + 10, 18, th_ink())
    dk(F_BODY, mx + 46, ry + 9, AT_WRI_HOW0 + i, th_ink())
    rrect(mx + w - 74, ry + 7, 60, 24, pk(6, th_line(), 200))
    dk(F_SMALL, mx + w - 65, ry + 10, AT_WRI_HOWK0 + i, th_muted())
    hit(190 + i, mx + 6, ry, w - 12, 38)
  end
endfn

; ---------------------------------------------------------------- what lies over the pages
fn wri_card x:i64 y:i64 w:i64 h:i64
  rrect(x, y + 3, w, h, pk(14, 0x30121a, 60))
  rrect(x, y, w, h, pk(14, th_card(), 256))
  hit(99, x, y, w, h)
endfn

fn wri_over_open x:i64 y:i64 w:i64 h:i64
  b = static WRI_WB
  o = static WRI_OL
  cw2 = imin(w - 80, 720)
  cx = x + (w - cw2) / 2
  cy = y + 150
  ch = h - 200
  wri_card(cx, cy, cw2, ch)
  dk(F_ROWT, cx + 24, cy + 20, AT_WRI_OPENT, th_ink())
  dk(F_SMALL, cx + 24, cy + 54, AT_WRI_OPENH, th_muted())
  n = wri_g(WRI_NOPEN)
  if n == 0
    dk(F_BODY, cx + 24, cy + 100, AT_WRI_NONE, th_muted())
  end
  rows = (ch - 150) / 40
  top = wri_g(WRI_OPENTOP)
  sel = wri_g(WRI_OSEL)
  for r 0 rows
    i = top + r
    if i < n
      ry = cy + 86 + r * 40
      on = 0
      if i == sel
        on = 1
      end
      row_bg(cx + 12, ry, cw2 - 24, 38, on)
      f = o.u64[i]
      file_icon(cx + 22, ry + 7, IC_FILE)
      t = slice b 0 96
      m = vfs_name(f, t)
      t = slice b 0 m
      dtf(F_BODY, cx + 58, ry + 8, t, fit(cw2 - 330, th_ink()))
      t = slice b 96 96
      m = vfs_path(vfs_parent(f), t)
      t = slice b 96 m
      dtf(F_SMALL, cx + cw2 - 250, ry + 10, t, fit(226, th_muted()))
      hit(200 + r, cx + 12, ry, cw2 - 24, 38)
    end
  end
  btn(60, cx + cw2 - 120, cy + ch - 52, 96, AT_WRI_CANCEL)
endfn

fn wri_over_save x:i64 y:i64 w:i64 h:i64
  b = static WRI_NM
  cx = x + (w - 520) / 2
  cy = y + 190
  wri_card(cx, cy, 520, 210)
  dk(F_ROWT, cx + 24, cy + 20, AT_WRI_SAVET, th_ink())
  dk(F_SMALL, cx + 24, cy + 54, AT_WRI_SAVEH, th_muted())
  n = wri_g(WRI_NAMEN)
  s = slice b 0 n
  tfield(cx + 24, cy + 90, 472, s, 1)
  hit(61, cx + 24, cy + 90, 472, 36)
  btn(63, cx + 296, cy + 150, 96, AT_WRI_CANCEL)
  hot_set(1)
  btn(62, cx + 400, cy + 150, 96, AT_WRI_SAVE)
endfn

fn wri_over_ask x:i64 y:i64 w:i64 h:i64
  cx = x + (w - 520) / 2
  cy = y + 190
  wri_card(cx, cy, 520, 170)
  dk(F_ROWT, cx + 24, cy + 20, AT_WRI_ASKT, th_ink())
  dk(F_SMALL, cx + 24, cy + 54, AT_WRI_ASKH, th_muted())
  btn(66, cx + 152, cy + 110, 96, AT_WRI_CANCEL)
  btn(64, cx + 256, cy + 110, 136, AT_WRI_DONT)
  hot_set(1)
  btn(65, cx + 400, cy + 110, 96, AT_WRI_SAVE)
endfn

fn wri_over_find x:i64 y:i64 w:i64
  q = static WRI_FD
  cx = x + w - 420
  cy = y + 150
  wri_card(cx, cy, 390, 92)
  n = wri_g(WRI_FDN)
  s = slice q 0 n
  sfield(cx + 16, cy + 14, 358, s, 1)
  dk(F_SMALL, cx + 18, cy + 60, AT_WRI_FINDH, th_muted())
endfn

; the line of facts at the foot
fn wri_foot x:i64 y:i64 w:i64
  b = static WRI_WB
  nm = static WRI_NM
  mut = th_muted()
  ln = wri_line_of(wri_g(WRI_CUR))
  tx = x + 16
  tx += dk(F_SMALL, tx, y, AT_WRI_PAGE, mut) + 5
  tx += dnum(F_SMALL, tx, y, wri_l(ln, WRI_L_PAGE) + 1, mut) + 5
  tx += dk(F_SMALL, tx, y, AT_WRI_OF, mut) + 5
  tx += dnum(F_SMALL, tx, y, wri_g(WRI_NPAGES), mut) + 20
  tx += dnum(F_SMALL, tx, y, wri_g(WRI_WORDS), mut) + 5
  tx += dk(F_SMALL, tx, y, AT_WRI_WORDS_, mut) + 20
  n = wri_g(WRI_NAMEN)
  if n == 0
    tx += dk(F_SMALL, tx, y, AT_WRI_UNTITLED, mut)
  else
    s = slice nm 0 n
    tx += dtf(F_SMALL, tx, y, s, fit(260, mut))
  end
  if wri_g(WRI_UNSAVED) != 0
    tx += 8
    tx += dk(F_SMALL, tx, y, AT_WRI_CHANGED, mut)
  end
  k = wri_g(WRI_MSG)
  if k != 0
    dkr(F_SMALL, x + w - 16, y, k, th_ink())
  end
endfn

; what the tests look at
fn wri_mirror win:i64
  if wri_g(WRI_READY) != 1
    ret
  end
  wri_layout()
  as_set(win, 0, wri_g(WRI_LEN))
  as_set(win, 1, wri_g(WRI_CUR))
  as_set(win, 2, wri_g(WRI_ANC))
  as_set(win, 3, wri_g(WRI_NPAGES))
  as_set(win, 4, wri_g(WRI_WORDS))
  as_set(win, 5, wri_g(WRI_UNSAVED))
  as_set(win, 6, wri_g(WRI_MODE))
  as_set(win, 7, wri_now())
  as_set(win, 8, wri_para(wri_g(WRI_CUR)) >> 24)
  as_set(win, 9, wri_g(WRI_NLINES))
  as_set(win, 10, wri_g(WRI_INO))
  as_set(win, 11, wri_g(WRI_NOPEN))
  as_set(win, 12, wri_g(WRI_NPIC))
  as_set(win, 13, wri_g(WRI_MENU))
endfn

fn wri_draw win:i64 x:i64 y:i64 w:i64 h:i64
  tt_frame()
  if wri_g(WRI_READY) != 1
    dk(F_BODY, x + 24, y + 70, AT_WRI_M_NOFONT, th_ink())
    ret
  end
  wri_tree()
  fm_solve(A_WRITER, x, y + TITLEH, w, h - TITLEH)
  i = fm_at(1)
  vx = fm_x(i)
  vy = fm_y(i) + 4
  vh = imax(fm_h(i) - 4, 40)
  vw = imax(fm_w(i), 60)
  wri_s(WRI_VX, vx)
  wri_s(WRI_VY, vy)
  wri_s(WRI_VW, vw - 14)
  wri_s(WRI_VH, vh)
  wri_layout()
  wri_mirror(win)
  wri_s(WRI_SCROLL, clamp(wri_g(WRI_SCROLL), 0, wri_scroll_max()))
  rrect(vx, vy, vw, vh, pk(0, th_line(), 120))
  focus = 0
  if wri_g(WRI_MODE) == 0
    focus = 1
  end
  wri_draw_doc(focus)
  cur_area(vx, vy, vw - 14, vh, CU_TEXT)
  drag_area(1, vx, vy, vw - 14, vh)
  carry_area(1, vx, vy, vw - 14, vh, 24)
  ; where the view is in the whole
  all = wri_scroll_max() + vh
  th = imax(vh * vh / all, 24)
  ty = vy + (vh - th) * wri_g(WRI_SCROLL) / imax(wri_scroll_max(), 1)
  rrect(vx + vw - 10, ty, 6, th, pk(3, th_muted(), 140))
  hit(2, vx + vw - 14, vy, 14, imax(ty - vy, 1))
  hit(3, vx + vw - 14, ty + th, 14, imax(vy + vh - ty - th, 1))
  wri_tools(win)
  i = fm_at(2)
  if fm_w(i) != 0
    wri_foot(fm_x(i), fm_y(i) + 7, fm_w(i))
  end
  m = wri_g(WRI_MODE)
  if m == 1
    wri_over_open(x, y, w, h)
  end
  if m == 2
    wri_over_save(x, y, w, h)
  end
  if m == 3
    wri_over_ask(x, y, w, h)
  end
  if m == 4
    wri_over_find(x, y, w)
  end
  wri_menus()
  if wri_g(WRI_MENU) == 3
    wri_how()
  end
endfn

; ---------------------------------------------------------------- the mouse
fn wri_click_doc x:i64 y:i64
  wri_layout()
  ln = wri_line_at(y)
  p = wri_at_x(ln, x - wri_page_x())
  now = gget(G_TICK)
  again = 0
  if wri_g(WRI_CLICKP) == p + 1
    if now - wri_g(WRI_CLICKT) < 14
      again = wri_g(WRI_CLICKS) + 1
    end
  end
  wri_s(WRI_CLICKP, p + 1)
  wri_s(WRI_CLICKT, now)
  wri_s(WRI_CLICKS, again)
  wri_go(p, 0)
  if again == 1
    wri_pick_word(p)
  end
  if again >= 2
    wri_pick_para(p)
  end
  j = wri_pic_hit(x, y)
  if j >= 0
    wri_s(WRI_ANC, j)
    wri_s(WRI_CUR, j + 1)
  end
  wri_s(WRI_GOAL, 0 - 1)
endfn

fn wri_click_tool hit:i64
  if hit == 10
    wri_then(1)
  end
  if hit == 11
    wri_then(2)
  end
  if hit == 12
    wri_save()
  end
  if hit == 13
    wri_s(WRI_MODE, 2)
    wri_s(WRI_OVER, 0)
    wri_s(WRI_INO, 0)
  end
  if hit == 14
    wri_back(0)
  end
  if hit == 15
    wri_back(1)
  end
  if hit == 16
    wri_zoom(0 - 10)
  end
  if hit == 17
    wri_zoom(10)
  end
  if hit == 18
    wri_s(WRI_PAPER, 1 - wri_g(WRI_PAPER))
    wri_s(WRI_STALE, 1)
    wri_s(WRI_UNSAVED, 1)
  end
  if hit == 19
    wri_s(WRI_MODE, 4)
  end
  if hit == 21
    wri_size_step(0 - 1)
  end
  if hit == 22
    wri_size_step(1)
  end
  if hit == 23
    wri_flip(WRI_B)
  end
  if hit == 24
    wri_flip(WRI_I)
  end
  if hit == 25
    wri_flip(WRI_U)
  end
  if hit == 26
    wri_flip(WRI_S)
  end
  if hit >= 30
    if hit < 34
      wri_set_para(0x03000000, (hit - 30) << 24)
    end
  end
  if hit == 34
    wri_list(1)
  end
  if hit == 35
    wri_list(2)
  end
  if hit == 36
    pa = wri_para(wri_g(WRI_CUR))
    wri_set_para(0x30000000, ((((pa >> 28) & 3) + 1) & 3) << 28)
  end
  if hit == 37
    wri_indent(0 - 1)
  end
  if hit == 38
    wri_indent(1)
  end
endfn

; bullets or numbers on, or off when the paragraph has them already
fn wri_list kind:i64
  pa = wri_para(wri_g(WRI_CUR))
  if (pa >> 26) & 3 == kind
    kind = 0
  end
  wri_set_para(0x0c000000, kind << 26)
endfn

fn wri_click win:i64 hit:i64 x:i64 y:i64
  wri_click2(hit, x, y)
  wri_mirror(win)
endfn

const WRI_HELD 85
const WRI_HX 86
const WRI_HY 87
const WRI_OVERP 88
const WRI_BELOW 89
; the held pointer on the pages: ph 1 the button goes down, 2 it moves, 3 it comes up; 4 something is carried over them, 5 it has left
fn wri_held ph:i64 x:i64 y:i64
  wri_s(WRI_OVERP, 0)
  if ph == 5
    ; let go, or gone: a picture that comes now is the one that was carried
    if wri_g(WRI_BELOW) != 0
      wri_s(WRI_BELOW, gget(G_TICK) + 30)
    end
    ret
  end
  wri_layout()
  p = wri_at_x(wri_line_at(y), x - wri_page_x())
  if ph == 4
    wri_s(WRI_OVERP, p + 1)
    wri_s(WRI_BELOW, 0)
    ln = wri_g(WRI_NLINES) - 1
    if y > wri_line_sy(ln) + wri_l(ln, WRI_L_H)
      n = wri_g(WRI_LEN)
      if n > 1
        if wri_ch(n - 2) != 10
          ; below the text: a picture gets a line of its own
          wri_s(WRI_OVERP, n)
          wri_s(WRI_BELOW, gget(G_TICK) + 30)
        end
      end
    end
    ret
  end
  if ph == 1
    wri_s(WRI_HX, x)
    wri_s(WRI_HY, y)
    wri_s(WRI_HELD, 1)
    r = wri_sel()
    if p >= r >> 32
      if p < r & 0xffffffff
        if wri_g(WRI_CLICKP) != p + 1
          ; on what is chosen: it is dragged away, or this is a press like any other
          wri_s(WRI_HELD, 2)
          ret
        end
      end
    end
    wri_click_doc(x, y)
    if wri_pic_hit(x, y) >= 0
      wri_s(WRI_HELD, 3)
    end
    ret
  end
  dx = x - wri_g(WRI_HX)
  dy = y - wri_g(WRI_HY)
  k = wri_g(WRI_HELD)
  if ph == 2
    if dx * dx + dy * dy >= 36
      if k == 1
        if p != wri_g(WRI_CUR)
          wri_go(p, 8)
          wri_show()
        end
      end
      if k >= 2
        wri_s(WRI_HELD, 0)
        wri_copy()
        carry_clip(cw())
      end
    end
    ret
  end
  if k == 2
    wri_click_doc(x, y)
  end
  wri_s(WRI_HELD, 0)
endfn

fn wri_click2 hit:i64 x:i64 y:i64
  o = static WRI_OL
  if wri_g(WRI_READY) != 1
    ret
  end
  ph = hit >> 12
  hit = hit & 4095
  mode = wri_g(WRI_MODE)
  if ph > 1
    if mode == 0
      wri_held(ph, x, y)
    end
    ret
  end
  menu = wri_g(WRI_MENU)
  wri_s(WRI_MENU, 0)
  if hit >= 100
    if hit < 116
      wri_look(15, hit - 100)
      ret
    end
  end
  if hit >= 150
    if hit < 166
      wri_look(0xf0000, (hit - 150) << 16)
      ret
    end
  end
  if hit == 99
    wri_s(WRI_MENU, menu)
    ret
  end
  if hit - 190 u< 3
    r = wri_restyle(hit - 190)
    ret
  end
  if mode == 1
    if hit >= 200
      i = wri_g(WRI_OPENTOP) + hit - 200
      if i < wri_g(WRI_NOPEN)
        wri_load(o.u64[i])
      end
      ret
    end
    wri_s(WRI_MODE, 0)
    ret
  end
  if mode == 2
    if hit == 61
      ret
    end
    if hit == 62
      wri_save_named()
      ret
    end
    wri_s(WRI_MODE, 0)
    wri_s(WRI_NEXT, 0)
    ret
  end
  if mode == 3
    if hit == 64
      wri_s(WRI_MODE, 0)
      wri_s(WRI_UNSAVED, 0)
      wri_after()
      ret
    end
    if hit == 65
      wri_s(WRI_MODE, 0)
      wri_save()
      ret
    end
    wri_s(WRI_MODE, 0)
    wri_s(WRI_NEXT, 0)
    ret
  end
  if mode == 4
    wri_s(WRI_MODE, 0)
  end
  wri_s(WRI_MSG, 0)
  if hit == 1
    if ph == 1
      wri_held(1, x, y)
    else
      wri_click_doc(x, y)
    end
    ret
  end
  if hit == 2
    wri_s(WRI_SCROLL, imax(wri_g(WRI_SCROLL) - wri_g(WRI_VH) * 4 / 5, 0))
  end
  if hit == 3
    wri_s(WRI_SCROLL, imin(wri_g(WRI_SCROLL) + wri_g(WRI_VH) * 4 / 5, wri_scroll_max()))
  end
  if hit == 20
    if menu != 1
      wri_s(WRI_MENU, 1)
    end
  end
  if hit == 27
    if menu != 2
      wri_s(WRI_MENU, 2)
    end
  end
  wri_click_tool(hit)
endfn

; ---------------------------------------------------------------- the keys
; a key for a one-line field of at most max letters: text in b, its length in cell k
fn wri_field b:buf k:i64 c:i64 max:i64
  wri_s(k, ln_without(b, ln_edit(b, wri_g(k), max, c), 47))
endfn

fn wri_key_ctrl c:i64
  b = static WRI_WB
  if c < 128
    c = tt_low(c)
  end
  if c == 98
    wri_flip(WRI_B)
  end
  if c == 105
    wri_flip(WRI_I)
  end
  if c == 117
    wri_flip(WRI_U)
  end
  if c == 122
    wri_back(0)
    wri_show()
  end
  if c == 121
    wri_back(1)
    wri_show()
  end
  if c == 97
    wri_s(WRI_ANC, 0)
    wri_s(WRI_CUR, wri_g(WRI_LEN) - 1)
  end
  if c == 99
    wri_copy()
  end
  if c == 120
    r = wri_sel()
    if (r >> 32) != (r & 0xffffffff)
      wri_copy()
      wri_delete(0)
      wri_show()
    end
  end
  if c == 118
    wri_paste()
    wri_show()
  end
  if c == 115
    wri_save()
  end
  if c == 111
    wri_then(2)
  end
  if c == 110
    wri_then(1)
  end
  if c == 102
    wri_s(WRI_MODE, 4)
  end
  if c == 108
    wri_set_para(0x03000000, 0)
  end
  if c == 101
    wri_set_para(0x03000000, 1 << 24)
  end
  if c == 114
    wri_set_para(0x03000000, 2 << 24)
  end
  if c == 106
    wri_set_para(0x03000000, 3 << 24)
  end
  if c == 61
    wri_zoom(10)
  end
  if c == 45
    wri_zoom(0 - 10)
  end
  ; Ctrl with up and down: a screen at a time
  if c == 202
    wri_s(WRI_SCROLL, imax(wri_g(WRI_SCROLL) - wri_g(WRI_VH) * 4 / 5, 0))
  end
  if c == 203
    wri_s(WRI_SCROLL, imin(wri_g(WRI_SCROLL) + wri_g(WRI_VH) * 4 / 5, wri_scroll_max()))
  end
endfn

; the keys while a list or a question lies over the pages
fn wri_key_over mode:i64 c:i64
  o = static WRI_OL
  nm = static WRI_NM
  q = static WRI_FD
  if c == 27
    wri_s(WRI_MODE, 0)
    wri_s(WRI_NEXT, 0)
    ret
  end
  if mode == 1
    n = wri_g(WRI_NOPEN)
    sel = wri_g(WRI_OSEL)
    if c == 202
      sel = imax(sel - 1, 0)
    end
    if c == 203
      sel = imin(sel + 1, imax(n - 1, 0))
    end
    wri_s(WRI_OSEL, sel)
    top = wri_g(WRI_OPENTOP)
    if sel < top
      top = sel
    end
    if sel > top + 9
      top = sel - 9
    end
    wri_s(WRI_OPENTOP, top)
    if c == 13
      if sel < n
        wri_load(o.u64[sel])
      end
    end
  end
  if mode == 2
    if c == 13
      wri_save_named()
      ret
    end
    wri_s(WRI_OVER, 0)
    wri_field(nm, WRI_NAMEN, c, 80)
  end
  if mode == 3
    if c == 13
      wri_s(WRI_MODE, 0)
      wri_save()
    end
  end
  if mode == 4
    if c == 13
      wri_find_next()
      ret
    end
    wri_field(q, WRI_FDN, c, 60)
  end
endfn

fn wri_key win:i64 c:i64 mods:i64
  wri_key2(c, mods)
  wri_mirror(win)
endfn

fn wri_key2 c:i64 mods:i64
  b = static WRI_WB
  if wri_g(WRI_READY) != 1
    ret
  end
  menu = wri_g(WRI_MENU)
  wri_s(WRI_MENU, 0)
  wri_s(WRI_CLICKP, 0)
  mode = wri_g(WRI_MODE)
  if mods & 4 != 0
    if menu == 3
      ; the choice after pasting: Ctrl with the letter that stands there
      for i 0 3
        if tt_low(c & 127) == WRI_HOWK(i)
          r = wri_restyle(i)
          ret
        end
      end
    end
    if mode == 0
      wri_key_ctrl(c)
      ret
    end
    if c == 115
      wri_key_ctrl(c)
      ret
    end
  end
  if mode != 0
    wri_key_over(mode, c)
    ret
  end
  wri_s(WRI_MSG, 0)
  cur = wri_g(WRI_CUR)
  if c == 202
    wri_vert(0 - 1, mods)
    wri_show()
    ret
  end
  if c == 203
    wri_vert(1, mods)
    wri_show()
    ret
  end
  wri_s(WRI_GOAL, 0 - 1)
  if c == 200
    r = wri_sel()
    if mods & 8 == 0
      if (r >> 32) != (r & 0xffffffff)
        cur = (r >> 32) + 1
      end
    end
    wri_go(cur - 1, mods)
  end
  if c == 201
    r = wri_sel()
    if mods & 8 == 0
      if (r >> 32) != (r & 0xffffffff)
        cur = (r & 0xffffffff) - 1
      end
    end
    wri_go(cur + 1, mods)
  end
  if c == 214
    ; End: the end of the line, before the break or the space it ends with
    wri_layout()
    ln = wri_line_of(cur)
    e = wri_l(ln, WRI_L_END)
    if e > wri_l(ln, WRI_L_START)
      if e < wri_g(WRI_LEN)
        e -= 1
      end
    end
    wri_go(e, mods)
  end
  if c == 208
    wri_layout()
    wri_go(wri_l(wri_line_of(cur), WRI_L_START), mods)
  end
  if c == 8
    wri_delete(1)
  end
  if c == 127
    wri_delete(0)
  end
  if c == 13
    b[0] = 10
    s = slice b 0 1
    wri_type(s)
  end
  if c == 9
    b[0] = 9
    s = slice b 0 1
    wri_type(s)
  end
  if c >= 32
    if c < 127
      b[0] = c
      s = slice b 0 1
      wri_type(s)
    end
  end
  if c >= LN_CHAR
    u = slice b 0 8
    u[u8_put(u, c & 0x1fffff)] = 0
    r = tt_next(TT_U8, u, 0) & 0xffffffff
    if r >= 256
      wri_s(WRI_MSG, AT_WRI_M_LETTER)
    else
      b[0] = r
      s = slice b 0 1
      wri_type(s)
    end
  end
  wri_show()
endfn

; ---------------------------------------------------------------- the window's life
fn wri_init win:i64
  x = static WRI_X
  b = static WRI_WB
  for i 0 128
    x.u64[i] = 0
  end
  tt_load_all()
  if tt_families() == 0
    ret
  end
  s = slice b 0 0
  wri_s(WRI_SANS, tt_fam_like(s))
  for i 0 5
    b[i] = WRI_P_SERIF(i)
  end
  s = slice b 0 5
  wri_s(WRI_SERIF, tt_fam_like(s))
  for i 0 4
    b[i] = WRI_P_MONO(i)
  end
  s = slice b 0 4
  wri_s(WRI_MONO, tt_fam_like(s))
  wri_s(WRI_ZOOM, 100)
  wri_s(WRI_GOAL, 0 - 1)
  wri_clear()
  wri_s(WRI_READY, 1)
  wri_mirror(win)
endfn

; a file handed over by Files or the Terminal: when there is work that is not saved, ask first
fn wri_open win:i64 ino:i64
  if wri_g(WRI_READY) != 1
    ret
  end
  if vfs_kind(ino) == VKIND_FILE
    wri_then(5 | (ino << 8))
  end
  wri_mirror(win)
endfn

fn wri_unsaved win:i64 -> i64
  ret wri_g(WRI_UNSAVED)
endfn

; closing with work that is not saved: ask in the window
fn wri_may_close win:i64 -> i64
  if wri_g(WRI_UNSAVED) == 0
    ret 1
  end
  wri_s(WRI_NEXT, 4)
  wri_s(WRI_MODE, 3)
  wri_s(WRI_MENU, 0)
  ret 0
endfn

; what is there again when it is opened the next time (apps/keep.p): the document as its file is now, or, when it was not saved, every letter
; with its looks; and where it was read to. What can be undone is not
fn wri_kept win:i64
  if wri_g(WRI_READY) != 1
    kp_none()
    ret
  end
  if kp_ver(1) == 0
    ret
  end
  t = static WRI_T
  a = static WRI_A
  nm = static WRI_NM
  d = kp_in(wri_g(WRI_UNSAVED), 0, 1)
  f = wri_g(WRI_INO)
  if f == 0
    if d == 0
      f = wri_g(WRI_FROM)
    end
  end
  ino = kp_file(f)
  cur = kp_word(wri_g(WRI_CUR))
  sc = kp_word(wri_g(WRI_SCROLL))
  z = kp_in(wri_g(WRI_ZOOM), 25, 400)
  if d == 0
    if kp_back() == 0
      if ino == 0
        kp_none()
      end
      ret
    end
    if ino == 0
      ret
    end
    wri_load(ino)
  else
    if kp_back() != 0
      wri_clear()
    end
    paper = kp_in(wri_g(WRI_PAPER), 0, 1)
    s = slice nm 0 90
    nn = kp_bytes(s, wri_g(WRI_NAMEN))
    s = slice t 0 WRI_MAX
    n = kp_bytes(s, wri_g(WRI_LEN))
    w = (n + 1) / 2
    for i 0 w
      a.u64[i] = kp_word(a.u64[i])
    end
    if kp_back() == 0
      ret
    end
    bad = kp_isbad()
    if n < 1
      bad = 1
    else
      if t[n - 1] != 10
        bad = 1
      end
    end
    if bad != 0
      wri_clear()
      ret
    end
    wri_s(WRI_LEN, n)
    wri_s(WRI_PAPER, paper)
    wri_s(WRI_NAMEN, nn)
    wri_s(WRI_INO, ino)
    wri_s(WRI_UNSAVED, 1)
    wri_s(WRI_STALE, 1)
  end
  cur = clamp(cur, 0, imax(wri_g(WRI_LEN) - 1, 0))
  wri_s(WRI_CUR, cur)
  wri_s(WRI_ANC, cur)
  wri_s(WRI_ZOOM, z)
  wri_s(WRI_SCROLL, imax(sc, 0))
  wri_mirror(win)
endfn
