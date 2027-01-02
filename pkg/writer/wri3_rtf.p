; pkg/writer: reading and writing Rich Text (.rtf), the format WordPad writes and Word, Pages and TextEdit read.
; Written: typefaces by name (the NeOS faces under the names of the faces they are as wide as: Arial, Times New Roman, Courier
; New), size, bold, italic, underline, strike, colour, the four ways to set a paragraph, line spacing, indent, bullets and numbers
; the way WordPad writes them, paper size, pictures (PNG and JPEG). Read: the same, from any writer; what it does not know (tables, styles,
; fields) is left out and its text kept where there is text.
static WRI_F 12582912
const WRI_FMAX 12582000
; which family a font number of the file is, which colour of ours a colour number is
static WRI_FM 2048
static WRI_CM 512
; for every open group: the look, and what kind of group it is
static WRI_STK 2048
static WRI_NB 96
const WRI_FN 44
const WRI_RA 45
const WRI_RP 46
const WRI_RSKIP 47
const WRI_RMODE 48
const WRI_RDEPTH 49
const WRI_RFONT 50
const WRI_RNAME 51
const WRI_RRGB 52
const WRI_RNCOL 53
const WRI_RDEFF 54
const WRI_RUC 55
const WRI_RLI 56
const WRI_RN 57
const WRI_RPOS 58
const WRI_RARG 59
const WRI_RHAS 60
const WRI_RSEEN 61
const WRI_K_FONTTBL 0x1d8c4a814e303
const WRI_K_COLORTBL 0xeade224d71daa7
const WRI_K_STYLESHEET 0x61535adf5b946996
const WRI_K_INFO 0xe2ed712
const WRI_K_PICT 0xf1da59e
const WRI_K_HEADER 0x3ad27c1600d
const WRI_K_FOOTER 0x39be226575b
const WRI_K_HEADERL 0x1e19b57f42713
const WRI_K_HEADERR 0x1e19b57f42719
const WRI_K_HEADERF 0x1e19b57f4270d
const WRI_K_FOOTERL 0x1d8c4b99eb3fd
const WRI_K_FOOTERR 0x1d8c4b99eb403
const WRI_K_FOOTERF 0x1d8c4b99eb3f7
const WRI_K_PNTEXT 0x3f5a46b33c3
const WRI_K_LISTTEXT 0xffee157c794ca7
const WRI_K_PNLVLBLT 0x1096d6422f77876
const WRI_K_PNLVLBODY 0x87d2fa3de4a365c6
const WRI_K_PNDEC 0x7bcd77fa0
const WRI_K_PAR 0x1d8605
const WRI_K_LINE 0xe9474c4
const WRI_K_TAB 0x1e9219
const WRI_K_PARD 0xf1b94f3
const WRI_K_PLAIN 0x7bc921d66
const WRI_K_F 0x66
const WRI_K_FS 0x34a5
const WRI_K_B 0x62
const WRI_K_I 0x69
const WRI_K_UL 0x3c4b
const WRI_K_ULNONE 0x4226a1a07eb
const WRI_K_STRIKE 0x4110006c63a
const WRI_K_CF 0x330f
const WRI_K_QL 0x3a3f
const WRI_K_QC 0x3a36
const WRI_K_QR 0x3a45
const WRI_K_QJ 0x3a3d
const WRI_K_LI 0x37ad
const WRI_K_SL 0x3b45
const WRI_K_DEFF 0xd80f7b1
const WRI_K_U 0x75
const WRI_K_UC 0x3c42
const WRI_K_EMDASH 0x392c2085712
const WRI_K_ENDASH 0x392d3960d63
const WRI_K_BULLET 0x3785cfe6e5e
const WRI_K_LQUOTE 0x3d1eb2812c4
const WRI_K_RQUOTE 0x407d041d776
const WRI_K_LDBLQUOTE 0x82eac3dc4e90200e
const WRI_K_RDBLQUOTE 0x8a2387d2e4f7c1d4
const WRI_K_RED 0x1e0e15
const WRI_K_GREEN 0x71f659047
const WRI_K_BLUE 0xd3e3966
const WRI_K_PAPERW 0x3f4bfafb82b
const WRI_K_OBJECT 0x3ebd4eb49b7
const WRI_K_SECT 0xf83824b
const WRI_K_PAGE 0xf1b8f53
const WRI_K_CELL 0xd5ead2e
const WRI_K_ROW 0x1e1346
const WRI_K_BIN 0x19df9b
const WRI_K_SHPPICT 0x2144717181241
const WRI_K_PICWGOAL 0x1095617d4b95a44
const WRI_K_PICSCALEX 0x87c70e0da4b3c988

; ---------------------------------------------------------------- writing
; WRI_F can hold n bytes now: its memory is taken a megabyte at a time (the `later` line of app.txt)
const WRI_FHAS 90
const WRI_FFULL 91
fn wri_f_room n:i64 -> i64
  if n <= wri_g(WRI_FHAS)
    ret 1
  end
  if n > WRI_FMAX
    wri_s(WRI_FFULL, 1)
    ret 0
  end
  f = static WRI_F
  m = imin(n + 1048576, WRI_FMAX)
  s = slice f 0 m
  if late_room(s) == 0
    wri_s(WRI_FFULL, 1)
    ret 0
  end
  wri_s(WRI_FHAS, m)
  ret 1
endfn
fn wri_o c:i64
  f = static WRI_F
  n = wri_g(WRI_FN)
  if wri_f_room(n + 1) != 0
    f[n] = c
    wri_s(WRI_FN, n + 1)
  end
endfn

; an app string
fn wri_ok k:i64
  b = static ATB
  n = atext(k)
  for i 0 n
    wri_o(b[i])
  end
endfn

fn wri_on v:i64
  b = static WRI_NB
  n = uw_itoa(b, 0, v)
  for i 0 n
    wri_o(b[i])
  end
endfn

; a control word with its number
fn wri_okn k:i64 v:i64
  wri_ok(k)
  wri_on(v)
endfn

fn wri_hex v:i64
  d = v & 15
  if d < 10
    wri_o(48 + d)
  else
    wri_o(87 + d)
  end
endfn

; the table of typefaces: every family that is here, the NeOS faces under the names other computers know
fn wri_w_fonts
  b = static WRI_NB
  nf = imin(tt_families(), 16)
  for k 0 nf
    wri_ok(AT_WRI_R_F)
    wri_on(k)
    kind = AT_WRI_R_NIL
    alias = 0
    if k == wri_g(WRI_SANS)
      kind = AT_WRI_R_SWISS
      alias = AT_WRI_R_ARIAL
    end
    if k == wri_g(WRI_SERIF)
      kind = AT_WRI_R_ROMAN
      alias = AT_WRI_R_TIMES
    end
    if k == wri_g(WRI_MONO)
      kind = AT_WRI_R_MODERN
      alias = AT_WRI_R_COURIER
    end
    wri_ok(kind)
    if alias != 0
      wri_ok(alias)
    else
      n = tt_fam_name(k, b)
      for i 0 n
        wri_o(b[i])
      end
    end
    wri_o(59)
    wri_o(125)
  end
endfn

; the paragraph that ends with the line end at pe: how it is set. num: its number in a numbered list
fn wri_w_para pe:i64 num:i64
  pa = wri_at(pe)
  wri_ok(AT_WRI_R_PARD)
  wri_ok(AT_WRI_R_QL + ((pa >> 24) & 3))
  sp = (pa >> 28) & 3
  if sp == 1
    wri_ok(AT_WRI_R_SL115)
  end
  if sp == 2
    wri_ok(AT_WRI_R_SL15)
  end
  if sp == 3
    wri_ok(AT_WRI_R_SL2)
  end
  li = ((pa >> 30) & 3) * 540
  kind = (pa >> 26) & 3
  if kind != 0
    li += 450
    wri_ok(AT_WRI_R_FI)
  end
  if li != 0
    wri_okn(AT_WRI_R_LI, li)
  end
  if kind == 1
    wri_ok(AT_WRI_R_BUL)
  end
  if kind == 2
    wri_ok(AT_WRI_R_NUM1)
    wri_on(num)
    wri_ok(AT_WRI_R_NUM2)
  end
endfn

; picture letter with look a: its file as hexadecimal digits, its size on paper in 1440ths of an inch
fn wri_w_pic a:i64
  b = static WRI_PB
  i = a & 63
  o = wri_p(i, 0)
  n = wri_p(i, 1)
  wh = wri_p(i, 2)
  w = (a >> 8) & 1023
  k = AT_WRI_R_PNG
  if b[o] == 255
    k = AT_WRI_R_JPEG
  end
  wri_ok(k)
  wri_okn(AT_WRI_R_PICW, wh >> 16)
  wri_okn(AT_WRI_R_PICH, wh & 65535)
  wri_okn(AT_WRI_R_GOALW, w * 15)
  wri_okn(AT_WRI_R_GOALH, w * (wh & 65535) * 15 / (wh >> 16))
  for j 0 n
    if j % 64 == 0
      wri_o(10)
    end
    wri_hex(b[o + j] >> 4)
    wri_hex(b[o + j])
  end
  wri_o(125)
endfn

; the letters from rs to re, all in one look, as a group
fn wri_w_run rs:i64 re:i64
  t = static WRI_T
  if re <= rs
    ret
  end
  a = wri_lk(rs)
  if t[rs] == WRI_PIC
    ; without pictures (WRI_RTO) it is for the clipboard, where the text alone goes this way
    if wri_g(WRI_RTO) == 0
      for j rs re
        wri_w_pic(wri_at(j))
      end
    end
    ret
  end
  wri_o(123)
  wri_okn(AT_WRI_R_FNUM, a & 15)
  wri_okn(AT_WRI_R_FS, ((a >> 4) & 255) * 2)
  wri_okn(AT_WRI_R_CF, ((a >> 16) & 15) + 1)
  if a & WRI_B != 0
    wri_ok(AT_WRI_R_B)
  end
  if a & WRI_I != 0
    wri_ok(AT_WRI_R_I)
  end
  if a & WRI_U != 0
    wri_ok(AT_WRI_R_UL)
  end
  if a & WRI_S != 0
    wri_ok(AT_WRI_R_STRIKE)
  end
  wri_o(32)
  for j rs re
    c = t[j]
    if c == 10
      wri_ok(AT_WRI_R_PAR)
      c = 9
    end
    if c == 9
      if t[j] == 9
        wri_ok(AT_WRI_R_TAB)
      end
    else
      if c >= 128
        wri_o(92)
        wri_o(39)
        wri_hex(c >> 4)
        wri_hex(c)
      else
        if c == 92
          wri_o(92)
        end
        if c == 123
          wri_o(92)
        end
        if c == 125
          wri_o(92)
        end
        wri_o(c)
      end
    end
  end
  wri_o(125)
endfn

; 1 when places i and j are letters in one look
fn wri_alike i:i64 j:i64 -> i64
  if wri_at(i) & WRI_CHAR != wri_at(j) & WRI_CHAR
    ret 0
  end
  p = 0
  q = 0
  if wri_ch(i) == WRI_PIC
    p = 1
  end
  if wri_ch(j) == WRI_PIC
    q = 1
  end
  if p != q
    ret 0
  end
  ret 1
endfn

; the whole document as Rich Text into WRI_F; returns its length
fn wri_w_rtf -> i64
  wri_s(WRI_RTO, 0)
  ret wri_w_part(0, wri_g(WRI_LEN))
endfn
; the same for what stands from lo to hi
fn wri_w_part lo:i64 hi:i64 -> i64
  t = static WRI_T
  wri_s(WRI_FN, 0)
  wri_ok(AT_WRI_R_HEAD)
  wri_w_fonts()
  wri_ok(AT_WRI_R_COLS)
  for k 0 16
    c = WRI_PAL(k)
    wri_okn(AT_WRI_R_RED, (c >> 16) & 255)
    wri_okn(AT_WRI_R_GREEN, (c >> 8) & 255)
    wri_okn(AT_WRI_R_BLUE, c & 255)
    wri_o(59)
  end
  wri_o(125)
  wri_ok(AT_WRI_R_A4 + wri_g(WRI_PAPER))
  wri_ok(AT_WRI_R_MARG)
  wri_o(10)
  ps = lo
  num = 0
  for i lo hi
    if t[i] == 10
      if (wri_at(i) >> 26) & 3 == 2
        num += 1
      else
        num = 0
      end
      wri_w_para(i, num)
      ; the line end goes with the last run: its look is that of an empty paragraph, and decides how tall its line is
      rs = ps
      for j ps i
        if wri_alike(j + 1, rs) == 0
          wri_w_run(rs, j + 1)
          rs = j + 1
        end
      end
      wri_w_run(rs, i + 1)
      wri_o(10)
      ps = i + 1
    end
  end
  if ps < hi
    ; the last paragraph is not whole: how it is set, its letters, and no end
    pe = hi
    while t[pe] != 10
      pe += 1
    end
    wri_w_para(pe, num + 1)
    rs = ps
    e = hi - 1
    for j ps e
      if wri_alike(j + 1, rs) == 0
        wri_w_run(rs, j + 1)
        rs = j + 1
      end
    end
    wri_w_run(rs, hi)
  end
  wri_o(125)
  wri_o(10)
  ret wri_g(WRI_FN)
endfn

; ---------------------------------------------------------------- reading
; add a letter to the document in the look of now
fn wri_r_put c:i64
  if wri_g(WRI_RSKIP) > 0
    wri_s(WRI_RSKIP, wri_g(WRI_RSKIP) - 1)
    ret
  end
  mode = wri_g(WRI_RMODE)
  if mode == 1
    ; the name of a typeface, up to the semicolon
    b = static WRI_NB
    n = wri_g(WRI_RNAME)
    if c == 59
      s = slice b 0 n
      f = wri_g(WRI_RFONT)
      if f < 256
        m = static WRI_FM
        m.u64[f] = imin(tt_fam_like(s), 15) + 1
      end
      wri_s(WRI_RNAME, 0)
      ret
    end
    if n < 60
      if n + c > 32
        b[n] = c
        wri_s(WRI_RNAME, n + 1)
      end
    end
    ret
  end
  if mode == 2
    ; a colour is finished at its semicolon: ours that is nearest
    if c == 59
      wri_r_colour()
    end
    ret
  end
  if mode == 4
    ; a picture: two digits make a byte of its file
    if c > 32
      n = wri_g(WRI_RPN)
      o = wri_g(WRI_PUSED) + (n >> 1)
      if wri_pb_room(o + 1) != 0
        b = static WRI_PB
        if n & 1 == 0
          b[o] = wri_r_hexv(c) << 4
        else
          b[o] = b[o] | wri_r_hexv(c)
        end
        wri_s(WRI_RPN, n + 1)
      end
    end
    ret
  end
  if mode != 0
    ret
  end
  v = wri_g(WRI_RA) & WRI_CHAR
  if c == 10
    v = v | wri_r_para()
  end
  wri_r_letter(c, v)
endfn
; letter c in look v at the end of the document that is read, or of what is pasted (WRI_RTO 1)
fn wri_r_letter c:i64 v:i64
  t = static WRI_T
  a = static WRI_A
  n = wri_g(WRI_RN)
  if wri_g(WRI_RTO) != 0
    if n < 16384
      q = static WRI_CL
      q[n] = c
      q.u32[4096 + n] = v
      wri_s(WRI_RN, n + 1)
    end
    ret
  end
  if n >= WRI_MAX - 2
    ret
  end
  t[n] = c
  a.u32[n] = v
  wri_s(WRI_RN, n + 1)
endfn

; the group of a picture is over: a letter for it, when it is one that can be shown
fn wri_r_pic
  n = wri_g(WRI_RPN) >> 1
  i = 0 - 1
  if wri_pb_room(wri_g(WRI_PUSED) + n) != 0
    i = wri_pic_add(n)
  end
  if i < 0
    ret
  end
  w = wri_g(WRI_RPW) * wri_g(WRI_RPSX) / 1500
  wri_r_letter(WRI_PIC, wri_pic_look(i, w))
endfn

; how the paragraph being read is set, as the bits of its line end
fn wri_r_para -> i64
  p = wri_g(WRI_RP)
  li = wri_g(WRI_RLI)
  if (p >> 26) & 3 != 0
    li -= 360
  end
  lev = clamp((li + 200) / 540, 0, 3)
  ret (p & 0x3f000000) | (lev << 30)
endfn

; the colour whose red, green and blue were just read gets the number of the nearest of ours
fn wri_r_colour
  m = static WRI_CM
  k = wri_g(WRI_RNCOL)
  rgb = wri_g(WRI_RRGB)
  best = 0
  if wri_g(WRI_RHAS) != 0
    bd = 1 << 40
    for i 0 16
      c = WRI_PAL(i)
      dr = ((c >> 16) & 255) - ((rgb >> 16) & 255)
      dg = ((c >> 8) & 255) - ((rgb >> 8) & 255)
      db = (c & 255) - (rgb & 255)
      d = dr * dr + dg * dg + db * db
      if d < bd
        bd = d
        best = i
      end
    end
  end
  if k < 64
    m.u64[k] = best
  end
  wri_s(WRI_RNCOL, k + 1)
  wri_s(WRI_RRGB, 0)
  wri_s(WRI_RHAS, 0)
endfn

; a Unicode character as a byte of Windows-1252, or a question mark
fn wri_r_uni v:i64 -> i64
  if v < 0
    v += 65536
  end
  if v < 128
    ret v
  end
  if v >= 160
    if v < 256
      ret v
    end
  end
  for i 0 32
    if TT_CP(i) == v
      ret 128 + i
    end
  end
  ret 63
endfn

; set or clear a bit of the look: v is the word's number, 1 when it had none
fn wri_r_bit bit:i64 v:i64
  a = wri_g(WRI_RA)
  if v != 0
    a = a | bit
  else
    a = a & (WRI_CHAR ^ bit)
  end
  wri_s(WRI_RA, a)
endfn

; a control word (k: its hash) with number v (has = 0: it had none)
fn wri_r_word k:i64 v:i64 has:i64
  mode = wri_g(WRI_RMODE)
  ; the kinds of group: 1 the typefaces, 2 the colours, 3 left out
  if k == WRI_K_FONTTBL
    wri_s(WRI_RMODE, 1)
    wri_s(WRI_RNAME, 0)
    ret
  end
  if k == WRI_K_COLORTBL
    wri_s(WRI_RMODE, 2)
    wri_s(WRI_RNCOL, 0)
    wri_s(WRI_RRGB, 0)
    wri_s(WRI_RHAS, 0)
    ret
  end
  if k == WRI_K_PICT
    if mode == 0
      wri_s(WRI_RMODE, 4)
      wri_s(WRI_RPN, 0)
      wri_s(WRI_RPW, 0)
      wri_s(WRI_RPSX, 100)
    else
      wri_s(WRI_RMODE, 3)
    end
    ret
  end
  if k == WRI_K_SHPPICT
    ; how Word wraps a picture: a group that need not be known, and is
    wri_s(WRI_RMODE, 0)
    ret
  end
  if mode == 4
    if k == WRI_K_PICWGOAL
      wri_s(WRI_RPW, v)
    end
    if k == WRI_K_PICSCALEX
      wri_s(WRI_RPSX, clamp(v, 1, 1000))
    end
    if k == WRI_K_BIN
      wri_s(WRI_RARG, v)
    end
    ret
  end
  skip = 0
  if k == WRI_K_STYLESHEET
    skip = 1
  end
  if k == WRI_K_INFO
    skip = 1
  end
  if k == WRI_K_OBJECT
    skip = 1
  end
  if k == WRI_K_PNTEXT
    skip = 1
  end
  if k == WRI_K_LISTTEXT
    skip = 1
  end
  if k == WRI_K_HEADER
    skip = 1
  end
  if k == WRI_K_HEADERL
    skip = 1
  end
  if k == WRI_K_HEADERR
    skip = 1
  end
  if k == WRI_K_HEADERF
    skip = 1
  end
  if k == WRI_K_FOOTER
    skip = 1
  end
  if k == WRI_K_FOOTERL
    skip = 1
  end
  if k == WRI_K_FOOTERR
    skip = 1
  end
  if k == WRI_K_FOOTERF
    skip = 1
  end
  if skip != 0
    wri_s(WRI_RMODE, 3)
    ret
  end
  ; how a list is marked stands in a group that is otherwise left out
  if k == WRI_K_PNLVLBLT
    wri_s(WRI_RP, (wri_g(WRI_RP) & (0xffffffff ^ 0x0c000000)) | (1 << 26))
    ret
  end
  if k == WRI_K_PNLVLBODY
    wri_s(WRI_RP, (wri_g(WRI_RP) & (0xffffffff ^ 0x0c000000)) | (2 << 26))
    ret
  end
  if k == WRI_K_PNDEC
    wri_s(WRI_RP, (wri_g(WRI_RP) & (0xffffffff ^ 0x0c000000)) | (2 << 26))
    ret
  end
  if k == WRI_K_BIN
    wri_s(WRI_RARG, v)
    ret
  end
  if mode == 1
    if k == WRI_K_F
      wri_s(WRI_RFONT, v)
    end
    ret
  end
  if mode == 2
    if k == WRI_K_RED
      wri_s(WRI_RRGB, (wri_g(WRI_RRGB) & 0x00ffff) | ((v & 255) << 16))
      wri_s(WRI_RHAS, 1)
    end
    if k == WRI_K_GREEN
      wri_s(WRI_RRGB, (wri_g(WRI_RRGB) & 0xff00ff) | ((v & 255) << 8))
      wri_s(WRI_RHAS, 1)
    end
    if k == WRI_K_BLUE
      wri_s(WRI_RRGB, (wri_g(WRI_RRGB) & 0xffff00) | (v & 255))
      wri_s(WRI_RHAS, 1)
    end
    ret
  end
  if mode != 0
    ret
  end
  wri_r_word2(k, v, has)
endfn

; the words that change the document itself
fn wri_r_word2 k:i64 v:i64 has:i64
  m = static WRI_FM
  cm = static WRI_CM
  on = 1
  if has != 0
    on = v
  end
  if k == WRI_K_PAR
    wri_r_put(10)
  end
  if k == WRI_K_LINE
    wri_r_put(10)
  end
  if k == WRI_K_SECT
    wri_r_put(10)
  end
  if k == WRI_K_PAGE
    wri_r_put(10)
  end
  if k == WRI_K_ROW
    wri_r_put(10)
  end
  if k == WRI_K_TAB
    wri_r_put(9)
  end
  if k == WRI_K_CELL
    wri_r_put(9)
  end
  if k == WRI_K_PARD
    wri_s(WRI_RP, 0)
    wri_s(WRI_RLI, 0)
  end
  if k == WRI_K_PLAIN
    wri_s(WRI_RA, wri_r_font(wri_g(WRI_RDEFF)) | (12 << 4))
  end
  if k == WRI_K_F
    wri_s(WRI_RA, (wri_g(WRI_RA) & (WRI_CHAR ^ 15)) | wri_r_font(v))
    wri_s(WRI_RSEEN, 1)
  end
  if k == WRI_K_FS
    wri_s(WRI_RA, (wri_g(WRI_RA) & (WRI_CHAR ^ 0xff0)) | (clamp(v / 2, 4, 200) << 4))
  end
  if k == WRI_K_B
    wri_r_bit(WRI_B, on)
  end
  if k == WRI_K_I
    wri_r_bit(WRI_I, on)
  end
  if k == WRI_K_UL
    wri_r_bit(WRI_U, on)
  end
  if k == WRI_K_ULNONE
    wri_r_bit(WRI_U, 0)
  end
  if k == WRI_K_STRIKE
    wri_r_bit(WRI_S, on)
  end
  if k == WRI_K_CF
    c = 0
    if v u< 64
      c = cm.u64[v]
    end
    wri_s(WRI_RA, (wri_g(WRI_RA) & (WRI_CHAR ^ 0xf0000)) | (c << 16))
  end
  if k == WRI_K_QL
    wri_s(WRI_RP, wri_g(WRI_RP) & (0xffffffff ^ 0x03000000))
  end
  if k == WRI_K_QC
    wri_s(WRI_RP, (wri_g(WRI_RP) & (0xffffffff ^ 0x03000000)) | (1 << 24))
  end
  if k == WRI_K_QR
    wri_s(WRI_RP, (wri_g(WRI_RP) & (0xffffffff ^ 0x03000000)) | (2 << 24))
  end
  if k == WRI_K_QJ
    wri_s(WRI_RP, (wri_g(WRI_RP) & (0xffffffff ^ 0x03000000)) | (3 << 24))
  end
  if k == WRI_K_LI
    wri_s(WRI_RLI, v)
  end
  if k == WRI_K_SL
    sp = 0
    if v > 250
      sp = 1
    end
    if v > 300
      sp = 2
    end
    if v > 420
      sp = 3
    end
    wri_s(WRI_RP, (wri_g(WRI_RP) & (0xffffffff ^ 0x30000000)) | (sp << 28))
  end
  if k == WRI_K_DEFF
    wri_s(WRI_RDEFF, v)
  end
  if k == WRI_K_UC
    wri_s(WRI_RUC, v)
  end
  if k == WRI_K_U
    wri_r_put(wri_r_uni(v))
    wri_s(WRI_RSKIP, wri_g(WRI_RUC))
  end
  if k == WRI_K_EMDASH
    wri_r_put(0x97)
  end
  if k == WRI_K_ENDASH
    wri_r_put(0x96)
  end
  if k == WRI_K_BULLET
    wri_r_put(0x95)
  end
  if k == WRI_K_LQUOTE
    wri_r_put(0x91)
  end
  if k == WRI_K_RQUOTE
    wri_r_put(0x92)
  end
  if k == WRI_K_LDBLQUOTE
    wri_r_put(0x93)
  end
  if k == WRI_K_RDBLQUOTE
    wri_r_put(0x94)
  end
  if k == WRI_K_PAPERW
    if v == 12240
      wri_s(WRI_PAPER, 1)
    else
      wri_s(WRI_PAPER, 0)
    end
  end
endfn

; the family of font number f of the file
fn wri_r_font f:i64 -> i64
  m = static WRI_FM
  if f u< 256
    v = m.u64[f]
    if v != 0
      ret v - 1
    end
  end
  ret wri_g(WRI_SANS)
endfn

fn wri_r_hexv c:i64 -> i64
  if c >= 48
    if c <= 57
      ret c - 48
    end
  end
  c = c | 32
  if c >= 97
    if c <= 102
      ret c - 87
    end
  end
  ret 0
endfn

; what follows a backslash at p: a word with its number, or a sign. Returns the place behind it
fn wri_r_ctl p:i64 n:i64 -> i64
  f = static WRI_F
  if p >= n
    ret p
  end
  c = f[p]
  letter = 0
  if (c | 32) >= 97
    if (c | 32) <= 122
      letter = 1
    end
  end
  if letter == 0
    p += 1
    if c == 39
      if p + 2 <= n
        wri_r_put(wri_r_hexv(f[p]) * 16 + wri_r_hexv(f[p + 1]))
      end
      ret p + 2
    end
    if c == 42
      ; a group a reader may leave out if it does not know it: this one leaves them all out
      wri_s(WRI_RMODE, 3)
      ret p
    end
    if c == 126
      wri_r_put(160)
      ret p
    end
    if c == 95
      wri_r_put(45)
      ret p
    end
    if c == 45
      ret p
    end
    if c == 10
      wri_r_word(WRI_K_PAR, 0, 0)
      ret p
    end
    if c == 13
      wri_r_word(WRI_K_PAR, 0, 0)
      ret p
    end
    ; a backslash, a brace: the sign itself
    wri_r_put(c)
    ret p
  end
  k = 0
  while p < n
    c = f[p]
    if (c | 32) < 97
      break
    end
    if (c | 32) > 122
      break
    end
    k = k * 131 + c
    p += 1
  end
  v = 0
  has = 0
  neg = 0
  if p < n
    if f[p] == 45
      neg = 1
      p += 1
    end
  end
  while p < n
    c = f[p]
    if c < 48
      break
    end
    if c > 57
      break
    end
    if v < 100000000
      v = v * 10 + c - 48
    end
    has = 1
    p += 1
  end
  if neg != 0
    v = 0 - v
  end
  if p < n
    if f[p] == 32
      p += 1
    end
  end
  wri_r_word(k, v, has)
  ; bytes that are no text follow \bin
  if k == WRI_K_BIN
    if v > 0
      if wri_g(WRI_RMODE) == 4
        o = wri_g(WRI_PUSED)
        if wri_pb_room(o + v) != 0
          if p + v <= n
            b = static WRI_PB
            for i 0 v
              b[o + i] = f[p + i]
            end
            wri_s(WRI_RPN, v * 2)
          end
        end
      end
      p += v
    end
  end
  ret p
endfn

; the Rich Text in WRI_F (n bytes) becomes the document. 0 when it is not Rich Text
fn wri_r_rtf n:i64 -> i64
  wri_s(WRI_RTO, 0)
  if wri_r_run(n) == 0
    ret 0
  end
  wri_r_done()
  ret 1
endfn
; the same without an end to it, or (WRI_RTO 1) into WRI_CL to be pasted
fn wri_r_run n:i64 -> i64
  f = static WRI_F
  st = static WRI_STK
  m = static WRI_FM
  if n < 6
    ret 0
  end
  if f.u32[0] != 0x74725c7b
    ret 0
  end
  for i 0 256
    m.u64[i] = 0
  end
  wri_s(WRI_RA, wri_g(WRI_SANS) | (12 << 4))
  wri_s(WRI_RP, 0)
  wri_s(WRI_RLI, 0)
  wri_s(WRI_RSKIP, 0)
  wri_s(WRI_RMODE, 0)
  wri_s(WRI_RDEFF, 0)
  wri_s(WRI_RUC, 1)
  wri_s(WRI_RN, 0)
  wri_s(WRI_RSEEN, 0)
  wri_s(WRI_PAPER, 0)
  depth = 0
  p = 0
  while p < n
    c = f[p]
    p += 1
    if c == 123
      if depth < 120
        st.u64[depth * 2] = wri_g(WRI_RA)
        st.u64[depth * 2 + 1] = wri_g(WRI_RMODE)
      end
      depth += 1
    else
      if c == 125
        if depth > 0
          depth -= 1
        end
        if depth < 120
          was = wri_g(WRI_RMODE)
          wri_s(WRI_RA, st.u64[depth * 2])
          wri_s(WRI_RMODE, st.u64[depth * 2 + 1])
          ; the typefaces are known now: text before any \f is in the file's default face
          if was == 1
            if wri_g(WRI_RMODE) == 0
              if wri_g(WRI_RSEEN) == 0
                wri_s(WRI_RA, (wri_g(WRI_RA) & (WRI_CHAR ^ 15)) | wri_r_font(wri_g(WRI_RDEFF)))
              end
            end
          end
          if was == 4
            if wri_g(WRI_RMODE) == 0
              wri_r_pic()
            end
          end
        end
      else
        if c == 92
          p = wri_r_ctl(p, n)
        else
          if c >= 32
            wri_r_put(c)
          end
          if c == 9
            wri_r_put(9)
          end
        end
      end
    end
  end
  ret 1
endfn

; close what was read as a document: it ends with a line end
fn wri_r_done
  t = static WRI_T
  a = static WRI_A
  n = wri_g(WRI_RN)
  close = 1
  if n > 0
    if t[n - 1] == 10
      close = 0
    end
  end
  if close != 0
    t[n] = 10
    a.u32[n] = (wri_g(WRI_RA) & WRI_CHAR) | wri_r_para()
    n += 1
  end
  wri_s(WRI_LEN, n)
endfn

; plain text in WRI_F (n bytes, UTF-8 or Windows-1252) becomes the document
fn wri_r_txt n:i64
  wri_s(WRI_RTO, 0)
  f = static WRI_F
  wri_s(WRI_RA, wri_g(WRI_SANS) | (12 << 4))
  wri_s(WRI_RP, 0)
  wri_s(WRI_RLI, 0)
  wri_s(WRI_RSKIP, 0)
  wri_s(WRI_RMODE, 0)
  wri_s(WRI_RN, 0)
  p = 0
  while p < n
    c = f[p]
    p += 1
    if c >= 0xc2
      if c < 0xe0
        if p < n
          if f[p] & 0xc0 == 0x80
            c = wri_r_uni(((c & 31) << 6) | (f[p] & 63))
            p += 1
          end
        end
      else
        if c < 0xf0
          if p + 1 < n
            if f[p] & 0xc0 == 0x80
              c = wri_r_uni(((c & 15) << 12) | ((f[p] & 63) << 6) | (f[p + 1] & 63))
              p += 2
            end
          end
        end
      end
    end
    if c >= 32
      wri_r_put(c)
    end
    if c == 10
      wri_r_put(10)
    end
    if c == 9
      wri_r_put(9)
    end
  end
  wri_r_done()
endfn
