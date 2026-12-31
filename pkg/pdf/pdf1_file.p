; pkg/pdf: reading a PDF file. This part: unpacking (inflate, RFC 1951), the words of the format, objects and where they are.
; A place in the file's data is a "cursor": which store << 40 | where in it. Stores: 0 the file itself (PDF_F), 1 objects that
; were unpacked from object streams (PDF_AR), 2 the stream being read (PDF_S). Every name starts with pdf_ or PDF_.
static PDF_F 4194304
static PDF_AR 3145728
static PDF_S 3145728
static PDF_X 4096
static PDF_STR 65536
; where every object is: kind (0 none, 1 in the file, 2 in an object stream, 3 unpacked) | value << 8
static PDF_XR 524288
const PDF_XMAX 65536
const PDF_SMAX 3145000
const PDF_ARMAX 3145000
; inflate: the code tables (counts and symbols, lengths) and the bit reader's state
static PDF_ZH 2048
static PDF_ZL 1024
table PDF_ZLB 3 4 5 6 7 8 9 10 11 13 15 17 19 23 27 31 35 43 51 59 67 83 99 115 131 163 195 227 258
table PDF_ZLX 0 0 0 0 0 0 0 0 1 1 1 1 2 2 2 2 3 3 3 3 4 4 4 4 5 5 5 5 0
table PDF_ZDB 1 2 3 4 5 7 9 13 17 25 33 49 65 97 129 193 257 385 513 769 1025 1537 2049 3073 4097 6145 8193 12289 16385 24577
table PDF_ZDX 0 0 0 0 1 1 2 2 3 3 4 4 5 5 6 6 7 7 8 8 9 9 10 10 11 11 12 12 13 13
table PDF_ZORD 16 17 18 0 8 7 9 6 10 5 11 4 12 3 13 2 14 1 15
const PDF_FLEN 0
const PDF_ZB 1
const PDF_ZN 2
const PDF_ZP 3
const PDF_ZE 4
const PDF_ZERR 5
const PDF_LC 6
const PDF_TV 7
const PDF_TI 8
const PDF_TS 9
const PDF_TL 10
const PDF_SP 11
const PDF_ARTOP 12
const PDF_NOBJ 13
const PDF_ROOT 14
const PDF_ENC 15
const PDF_XSTM 16
const PDF_DEPTH 17
const PDF_LASTX 18
const PDF_TRAIL 46
const PDF_START0 47
const PDF_N_LENGTH 0x2b1a707e116
const PDF_N_FILTER 0x27c07e3ba44
const PDF_N_FLATEDECODE 0xef5259f12a39257e
const PDF_N_DECODEPARMS 0x43330861b54eb765
const PDF_N_PREDICTOR 0x61582cddcb5ca03c
const PDF_N_COLUMNS 0x137e3d0aea63d
const PDF_N_TYPE 0xb615fd2
const PDF_N_XREF 0xbe05a3f
const PDF_N_W 0x57
const PDF_N_INDEX 0x51040b95e
const PDF_N_SIZE 0xb3ae6c5
const PDF_N_PREV 0xad64e97
const PDF_N_ROOT 0xb1a25ce
const PDF_N_ENCRYPT 0x1410ba0306645
const PDF_N_XREFSTM 0x19765a86f8ed9
const PDF_N_OBJSTM 0x2cc645d2d61
const PDF_N_N 0x4e
const PDF_N_FIRST 0x4daefc408
const PDF_N_PAGES 0x589638dcc
const PDF_N_KIDS 0xa286eb9
const PDF_N_COUNT 0x4a7153943
const PDF_N_MEDIABOX 0xb6f0c0b3f06963
const PDF_N_CROPBOX 0x137fef72de587
const PDF_N_RESOURCES 0x63a21b13726acde9
const PDF_N_CONTENTS 0x9f99a5adc785ea
const PDF_N_FONT 0x97e8207
const PDF_N_XOBJECT 0x1974a81c76def
const PDF_N_SUBTYPE 0x181a45149e11e
const PDF_N_IMAGE 0x5101da39b
const PDF_N_FORM 0x97e840c
const PDF_N_BASEFONT 0x9cff5332bde4b4
const PDF_N_ENCODING 0xa448f2c148fcbb
const PDF_N_DIFFERENCES 0xbd6d1e430a0db206
const PDF_N_TOUNICODE 0x662157e3517056b2
const PDF_N_DESCENDANTFONTS 0x8e9502787a6ca95f
const PDF_N_DW 0x2323
const PDF_N_WIDTHS 0x314ba9a5199
const PDF_N_FIRSTCHAR 0x5539f74344b873d6
const PDF_N_LASTCHAR 0xb484c0e39c4f28
const PDF_N_WINANSIENCODING 0x9bad202fdeb5f8ce
const PDF_N_MACROMANENCODING 0xaf80c68e98cbf289
const PDF_N_TYPE0 0x5d2d408a6
const PDF_N_PAGE 0xad1dbf3
const PDF_N_PARENT 0x2d54f6ae2f2
const PDF_N_ROTATE 0x2e83c77045b
const PDF_N_FONTDESCRIPTOR 0x1d0948e84dc2b7de
const PDF_N_FLAGS 0x4db52331b
const PDF_N_CATALOG 0x137669931e5cd
const PDF_N_MATRIX 0x2ba5d2600b9
const PDF_N_BBOX 0x8e9838d
const PDF_N_FL 0x243e
const PDF_N_COLORS 0x2617ea7d54c
const PDF_N_BITSPERCOMPONENT 0x3274ff052c0e95ea
const PDF_N_WIDTH 0x605553562
const PDF_N_HEIGHT 0x28db84b292b
const PDF_N_INFO 0x9e523b2
const PDF_N_TITLE 0x5d0b03ee4
const PDF_K_L_OBJ 0x1d4377
const PDF_K_L_ENDOBJ 0x392d399af30
const PDF_K_L_STREAM 0x4110005b500
const PDF_K_L_ENDSTREAM 0x7a956e19c7539303
const PDF_K_R 0x52
const PDF_K_L_XREF 0x10326ebf
const PDF_K_L_TRAILER 0x2193896b89cbb
const PDF_K_L_STARTXREF 0x8b7d4660d9dcfe31
const PDF_K_L_TRUE 0xfa94082
const PDF_K_L_FALSE 0x70b928f0b
const PDF_K_L_NULL 0xedc3367
const PDF_K_BT 0x221a
const PDF_K_ET 0x23a3
const PDF_K_T_F 0x2b62
const PDF_K_T_D 0x2b60
const PDF_K_TD 0x2b40
const PDF_K_T_M 0x2b69
const PDF_K_TSTAR 0x2b26
const PDF_K_T_J 0x2b66
const PDF_K_TJ 0x2b46
const PDF_K_TL 0x2b48
const PDF_K_T_C 0x2b5f
const PDF_K_T_W 0x2b73
const PDF_K_T_Z 0x2b76
const PDF_K_T_S 0x2b6f
const PDF_K_L_Q 0x71
const PDF_K_Q 0x51
const PDF_K_L_CM 0x3316
const PDF_K_L_M 0x6d
const PDF_K_L_L 0x6c
const PDF_K_L_C 0x63
const PDF_K_L_V 0x76
const PDF_K_L_Y 0x79
const PDF_K_L_H 0x68
const PDF_K_L_RE 0x3abb
const PDF_K_S 0x53
const PDF_K_L_S 0x73
const PDF_K_L_F 0x66
const PDF_K_F 0x46
const PDF_K_L_FSTAR 0x345c
const PDF_K_B 0x42
const PDF_K_BSTAR 0x21f0
const PDF_K_L_B 0x62
const PDF_K_L_BSTAR 0x3250
const PDF_K_L_N 0x6e
const PDF_K_W 0x57
const PDF_K_WSTAR 0x2caf
const PDF_K_L_G 0x67
const PDF_K_G 0x47
const PDF_K_L_RG 0x3abd
const PDF_K_RG 0x2a3d
const PDF_K_L_K 0x6b
const PDF_K_K 0x4b
const PDF_K_L_SC 0x3b3c
const PDF_K_L_SCN 0x1e5022
const PDF_K_SC 0x2abc
const PDF_K_SCN 0x15de82
const PDF_K_L_CS 0x331c
const PDF_K_CS 0x229c
const PDF_K_D_O 0x233b
const PDF_K_BI 0x220f
const PDF_K_ID 0x259f
const PDF_K_EI 0x2398
const PDF_K_QUOTE 0x27
const PDF_K_DQUOTE 0x22
const PDF_K_L_W 0x77
const PDF_K_L_D 0x64
const PDF_K_L_J 0x6a
const PDF_K_J 0x4a
const PDF_K_M 0x4d
const PDF_K_L_GS 0x3528
const PDF_K_L_SH 0x3b41
const PDF_K_L_RI 0x3abf
const PDF_K_L_I 0x69
const PDF_K_BDC 0x116b61
const PDF_K_BMC 0x116ffc
const PDF_K_EMC 0x123917
const PDF_K_DP 0x231c
const PDF_K_MP 0x27b7
const PDF_K_BX 0x221e
const PDF_K_EX 0x23a7
const PDF_K_T_R 0x2b6e
const PDF_K_L_BEGINBFCHAR 0xd55fbd32f8f7ad43
const PDF_K_L_ENDBFCHAR 0x7a956d801bc8d4fd
const PDF_K_L_BEGINBFRANGE 0x2ffdd1166d1e9b04
const PDF_K_L_ENDBFRANGE 0xba77088f3e25ef32
const PDF_N_BASEENCODING 0xf6611f0cb4c73378
const PDF_N_EXTGSTATE 0x542926611c903d6f
const PDF_N_ASCII85DECODE 0xde8927e1ad3b02b0
const PDF_N_A85 0x112226
const PDF_N_ASCIIHEXDECODE 0xf3e347c003175514
const PDF_N_AHX 0x112a99

fn pdf_g k:i64 -> i64
  t = static PDF_X
  ret t.u64[k]
endfn

fn pdf_s k:i64 v:i64
  t = static PDF_X
  t.u64[k] = v
endfn

; ---------------------------------------------------------------- inflate
fn pdf_zbits n:i64 -> i64
  f = static PDF_F
  b = pdf_g(PDF_ZB)
  c = pdf_g(PDF_ZN)
  p = pdf_g(PDF_ZP)
  e = pdf_g(PDF_ZE)
  while c < n
    if p >= e
      pdf_s(PDF_ZERR, 1)
      ret 0
    end
    b = b | (f[p] << c)
    p += 1
    c += 8
  end
  v = b & ((1 << n) - 1)
  pdf_s(PDF_ZB, b >> n)
  pdf_s(PDF_ZN, c - n)
  pdf_s(PDF_ZP, p)
  ret v
endfn

; the next symbol of the code whose table starts at base
fn pdf_zsym base:i64 -> i64
  f = static PDF_F
  h = static PDF_ZH
  b = pdf_g(PDF_ZB)
  c = pdf_g(PDF_ZN)
  p = pdf_g(PDF_ZP)
  e = pdf_g(PDF_ZE)
  code = 0
  first = 0
  index = 0
  for l 1 16
    if c == 0
      if p >= e
        pdf_s(PDF_ZERR, 1)
        ret 0
      end
      b = f[p]
      p += 1
      c = 8
    end
    code = code | (b & 1)
    b = b >> 1
    c -= 1
    count = h.u16[base + l]
    if code - count < first
      pdf_s(PDF_ZB, b)
      pdf_s(PDF_ZN, c)
      pdf_s(PDF_ZP, p)
      ret h.u16[base + 16 + index + code - first]
    end
    index += count
    first += count
    first = first << 1
    code = code << 1
  end
  pdf_s(PDF_ZERR, 1)
  ret 0
endfn

; the table at base for n symbols whose code lengths are in PDF_ZL from lo on
fn pdf_zbuild base:i64 lo:i64 n:i64
  h = static PDF_ZH
  zl = static PDF_ZL
  for i 0 16
    h.u16[base + i] = 0
    h.u16[960 + i] = 0
  end
  for i 0 n
    k = zl.u16[lo + i]
    h.u16[base + k] = h.u16[base + k] + 1
  end
  h.u16[base] = 0
  ; where the symbols of each length start
  for i 1 15
    h.u16[960 + i + 1] = h.u16[960 + i] + h.u16[base + i]
  end
  for i 0 n
    k = zl.u16[lo + i]
    if k != 0
      o = h.u16[960 + k]
      h.u16[base + 16 + o] = i
      h.u16[960 + k] = o + 1
    end
  end
endfn

; the letters and copies of one block, into PDF_S from o on; returns the new o
fn pdf_zblock o:i64 base0:i64 -> i64
  s = static PDF_S
  loop
    sym = pdf_zsym(0)
    if pdf_g(PDF_ZERR) != 0
      ret o
    end
    if sym < 256
      if o >= PDF_SMAX
        pdf_s(PDF_ZERR, 2)
        ret o
      end
      s[o] = sym
      o += 1
    else
      if sym == 256
        ret o
      end
      sym -= 257
      if sym >= 29
        pdf_s(PDF_ZERR, 1)
        ret o
      end
      n = PDF_ZLB(sym) + pdf_zbits(PDF_ZLX(sym))
      ds = pdf_zsym(320)
      if ds >= 30
        pdf_s(PDF_ZERR, 1)
        ret o
      end
      dist = PDF_ZDB(ds) + pdf_zbits(PDF_ZDX(ds))
      if dist > o - base0
        pdf_s(PDF_ZERR, 1)
        ret o
      end
      if o + n > PDF_SMAX
        pdf_s(PDF_ZERR, 2)
        ret o
      end
      for i 0 n
        s[o + i] = s[o + i - dist]
      end
      o += n
    end
  end
  ret o
endfn

; the code lengths of a block that brings its own codes
fn pdf_zdynamic -> i64
  zl = static PDF_ZL
  hlit = pdf_zbits(5) + 257
  hdist = pdf_zbits(5) + 1
  hclen = pdf_zbits(4) + 4
  if hlit > 286
    ret 0
  end
  if hdist > 30
    ret 0
  end
  for i 0 19
    zl.u16[i] = 0
  end
  for i 0 hclen
    zl.u16[PDF_ZORD(i)] = pdf_zbits(3)
  end
  pdf_zbuild(0, 0, 19)
  total = hlit + hdist
  i = 0
  while i < total
    sym = pdf_zsym(0)
    if pdf_g(PDF_ZERR) != 0
      ret 0
    end
    if sym < 16
      zl.u16[32 + i] = sym
      i += 1
    else
      v = 0
      rep = 0
      if sym == 16
        if i == 0
          ret 0
        end
        v = zl.u16[32 + i - 1]
        rep = 3 + pdf_zbits(2)
      end
      if sym == 17
        rep = 3 + pdf_zbits(3)
      end
      if sym == 18
        rep = 11 + pdf_zbits(7)
      end
      if i + rep > total
        ret 0
      end
      for k 0 rep
        zl.u16[32 + i + k] = v
      end
      i += rep
    end
  end
  pdf_zbuild(0, 32, hlit)
  pdf_zbuild(320, 32 + hlit, hdist)
  ret 1
endfn

; unpack the zlib data at p of the file, n bytes long, into PDF_S from o on. Returns the place behind what came out, or -1
fn pdf_inflate p:i64 n:i64 o:i64 -> i64
  f = static PDF_F
  s = static PDF_S
  zl = static PDF_ZL
  base0 = o
  if n < 2
    ret 0 - 1
  end
  pdf_s(PDF_ZB, 0)
  pdf_s(PDF_ZN, 0)
  pdf_s(PDF_ZP, p + 2)
  pdf_s(PDF_ZE, p + n)
  pdf_s(PDF_ZERR, 0)
  loop
    last = pdf_zbits(1)
    kind = pdf_zbits(2)
    if pdf_g(PDF_ZERR) != 0
      break
    end
    if kind == 3
      pdf_s(PDF_ZERR, 1)
      break
    end
    if kind == 0
      pdf_s(PDF_ZB, 0)
      pdf_s(PDF_ZN, 0)
      q = pdf_g(PDF_ZP)
      if q + 4 > p + n
        pdf_s(PDF_ZERR, 1)
        break
      end
      m = f[q] | (f[q + 1] << 8)
      q += 4
      if q + m > p + n
        pdf_s(PDF_ZERR, 1)
        break
      end
      if o + m > PDF_SMAX
        pdf_s(PDF_ZERR, 2)
        break
      end
      for i 0 m
        s[o + i] = f[q + i]
      end
      o += m
      pdf_s(PDF_ZP, q + m)
    else
      if kind == 1
        for i 0 144
          zl.u16[i] = 8
        end
        for i 144 256
          zl.u16[i] = 9
        end
        for i 256 280
          zl.u16[i] = 7
        end
        for i 280 288
          zl.u16[i] = 8
        end
        pdf_zbuild(0, 0, 288)
        for i 0 30
          zl.u16[i] = 5
        end
        pdf_zbuild(320, 0, 30)
      else
        if pdf_zdynamic() == 0
          pdf_s(PDF_ZERR, 1)
          break
        end
      end
      o = pdf_zblock(o, base0)
      if pdf_g(PDF_ZERR) != 0
        break
      end
    end
    if last != 0
      break
    end
  end
  ; what came out before the data broke off is still worth showing
  if pdf_g(PDF_ZERR) != 0
    if o == base0
      ret 0 - 1
    end
  end
  ret o
endfn

; undo the PNG row filters of the data in PDF_S from o to e, rows of cols bytes (each with one byte in front): in place.
; Returns the new end
fn pdf_unfilter o:i64 e:i64 cols:i64 -> i64
  s = static PDF_S
  rows = (e - o) / (cols + 1)
  w = o
  for r 0 rows
    src = o + r * (cols + 1)
    ft = s[src]
    for i 0 cols
      v = s[src + 1 + i]
      a = 0
      b = 0
      c = 0
      if i > 0
        a = s[w + i - 1]
      end
      if r > 0
        b = s[w + i - cols]
        if i > 0
          c = s[w + i - cols - 1]
        end
      end
      if ft == 1
        v += a
      end
      if ft == 2
        v += b
      end
      if ft == 3
        v += (a + b) >> 1
      end
      if ft == 4
        pa = b - c
        pb = a - c
        pc = pa + pb
        if pa < 0
          pa = 0 - pa
        end
        if pb < 0
          pb = 0 - pb
        end
        if pc < 0
          pc = 0 - pc
        end
        pr = c
        if pb <= pc
          pr = b
        end
        if pa <= pb
          if pa <= pc
            pr = a
          end
        end
        v += pr
      end
      s[w + i] = v & 255
    end
    w += cols
  end
  ret w
endfn

; ---------------------------------------------------------------- the words of the format
; the byte at a cursor, or -1 behind the end of its store
fn pdf_b cur:i64 -> i64
  p = cur & 0xffffffffff
  k = cur >> 40
  if k == 0
    if p >= pdf_g(PDF_FLEN)
      ret 0 - 1
    end
    f = static PDF_F
    ret f[p]
  end
  if k == 1
    if p >= pdf_g(PDF_ARTOP)
      ret 0 - 1
    end
    a = static PDF_AR
    ret a[p]
  end
  if p >= pdf_g(PDF_LASTX)
    ret 0 - 1
  end
  s = static PDF_S
  ret s[p]
endfn

fn pdf_space c:i64 -> i64
  if c == 32
    ret 1
  end
  if c == 10
    ret 1
  end
  if c == 13
    ret 1
  end
  if c == 9
    ret 1
  end
  if c == 12
    ret 1
  end
  if c == 0
    ret 1
  end
  ret 0
endfn

; 1 for the signs that end a word
fn pdf_delim c:i64 -> i64
  if c < 0
    ret 1
  end
  if pdf_space(c) != 0
    ret 1
  end
  if c == 47
    ret 1
  end
  if c == 40
    ret 1
  end
  if c == 41
    ret 1
  end
  if c == 60
    ret 1
  end
  if c == 62
    ret 1
  end
  if c == 91
    ret 1
  end
  if c == 93
    ret 1
  end
  if c == 123
    ret 1
  end
  if c == 125
    ret 1
  end
  if c == 37
    ret 1
  end
  ret 0
endfn

fn pdf_hexv c:i64 -> i64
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
  ret 0 - 1
endfn

; a byte into the pool of strings
fn pdf_sput c:i64
  st = static PDF_STR
  n = pdf_g(PDF_SP)
  if n < 65000
    st[n] = c
    pdf_s(PDF_SP, n + 1)
  end
endfn

; a string in round brackets, the cursor behind its opening bracket: into the pool, escapes undone
fn pdf_lit cur:i64 -> i64
  depth = 1
  loop
    c = pdf_b(cur)
    if c < 0
      break
    end
    cur += 1
    if c == 92
      c = pdf_b(cur)
      cur += 1
      done = 0
      if c == 110
        pdf_sput(10)
        done = 1
      end
      if c == 114
        pdf_sput(13)
        done = 1
      end
      if c == 116
        pdf_sput(9)
        done = 1
      end
      if c == 98
        pdf_sput(8)
        done = 1
      end
      if c == 102
        pdf_sput(12)
        done = 1
      end
      if c == 10
        done = 1
      end
      if c == 13
        if pdf_b(cur) == 10
          cur += 1
        end
        done = 1
      end
      if done == 0
        if c >= 48
          if c <= 55
            v = c - 48
            for k 0 2
              d = pdf_b(cur)
              if d >= 48
                if d <= 55
                  v = v * 8 + d - 48
                  cur += 1
                end
              end
            end
            pdf_sput(v & 255)
            done = 1
          end
        end
      end
      if done == 0
        pdf_sput(c)
      end
    else
      if c == 40
        depth += 1
      end
      if c == 41
        depth -= 1
        if depth == 0
          break
        end
      end
      pdf_sput(c)
    end
  end
  ret cur
endfn

; the next word at the reading place PDF_LC. What it is: 0 the end, 1 a number (PDF_TV its value in 65536ths, PDF_TI 1 when it
; was written whole), 2 a name (PDF_TV its hash), 3 a string (PDF_TS, PDF_TL: where in the pool), 4 << 5 >> 6 [ 7 ],
; 8 any other word (PDF_TV its hash)
fn pdf_tok -> i64
  cur = pdf_g(PDF_LC)
  c = 0
  loop
    c = pdf_b(cur)
    if c < 0
      pdf_s(PDF_LC, cur)
      ret 0
    end
    if c == 37
      loop
        c = pdf_b(cur)
        if c < 0
          break
        end
        if c == 10
          break
        end
        if c == 13
          break
        end
        cur += 1
      end
    else
      if pdf_space(c) == 0
        break
      end
      cur += 1
    end
  end
  if c == 47
    cur += 1
    k = 0
    loop
      c = pdf_b(cur)
      if pdf_delim(c) != 0
        break
      end
      if c == 35
        a = pdf_hexv(pdf_b(cur + 1))
        b = pdf_hexv(pdf_b(cur + 2))
        if a >= 0
          if b >= 0
            c = a * 16 + b
            cur += 2
          end
        end
      end
      k = k * 131 + c
      cur += 1
    end
    pdf_s(PDF_TV, k)
    pdf_s(PDF_LC, cur)
    ret 2
  end
  if c == 40
    pdf_s(PDF_TS, pdf_g(PDF_SP))
    cur = pdf_lit(cur + 1)
    pdf_s(PDF_TL, pdf_g(PDF_SP) - pdf_g(PDF_TS))
    pdf_s(PDF_LC, cur)
    ret 3
  end
  if c == 60
    if pdf_b(cur + 1) == 60
      pdf_s(PDF_LC, cur + 2)
      ret 4
    end
    cur += 1
    pdf_s(PDF_TS, pdf_g(PDF_SP))
    hi = 0 - 1
    loop
      c = pdf_b(cur)
      if c < 0
        break
      end
      cur += 1
      if c == 62
        break
      end
      v = pdf_hexv(c)
      if v >= 0
        if hi < 0
          hi = v
        else
          pdf_sput(hi * 16 + v)
          hi = 0 - 1
        end
      end
    end
    if hi >= 0
      pdf_sput(hi * 16)
    end
    pdf_s(PDF_TL, pdf_g(PDF_SP) - pdf_g(PDF_TS))
    pdf_s(PDF_LC, cur)
    ret 3
  end
  if c == 62
    if pdf_b(cur + 1) == 62
      pdf_s(PDF_LC, cur + 2)
      ret 5
    end
    pdf_s(PDF_LC, cur + 1)
    pdf_s(PDF_TV, 62)
    ret 8
  end
  if c == 91
    pdf_s(PDF_LC, cur + 1)
    ret 6
  end
  if c == 93
    pdf_s(PDF_LC, cur + 1)
    ret 7
  end
  isnum = 0
  if c >= 48
    if c <= 57
      isnum = 1
    end
  end
  if c == 45
    isnum = 1
  end
  if c == 43
    isnum = 1
  end
  if c == 46
    isnum = 1
  end
  if isnum != 0
    neg = 0
    if c == 45
      neg = 1
      cur += 1
    end
    if c == 43
      cur += 1
    end
    v = 0
    whole = 1
    loop
      c = pdf_b(cur)
      if c < 48
        break
      end
      if c > 57
        break
      end
      if v < 100000000000
        v = v * 10 + c - 48
      end
      cur += 1
    end
    v = v << 16
    if c == 46
      whole = 0
      cur += 1
      fr = 0
      div = 1
      loop
        c = pdf_b(cur)
        if c < 48
          break
        end
        if c > 57
          break
        end
        if div < 1000000
          fr = fr * 10 + c - 48
          div = div * 10
        end
        cur += 1
      end
      v += (fr * 65536 + div / 2) / div
    end
    ; a number runs to the next sign that ends a word (some files write 1.-2)
    loop
      c = pdf_b(cur)
      if pdf_delim(c) != 0
        break
      end
      cur += 1
    end
    if neg != 0
      v = 0 - v
    end
    pdf_s(PDF_TV, v)
    pdf_s(PDF_TI, whole)
    pdf_s(PDF_LC, cur)
    ret 1
  end
  ; any other word
  k = 0
  n = 0
  loop
    c = pdf_b(cur)
    if n > 0
      if pdf_delim(c) != 0
        break
      end
    end
    if c < 0
      break
    end
    k = k * 131 + c
    n += 1
    cur += 1
    ; a bracket or brace by itself is a word
    if pdf_delim(c) != 0
      break
    end
  end
  pdf_s(PDF_TV, k)
  pdf_s(PDF_LC, cur)
  ret 8
endfn

; the next word, where "12 0 R" counts as one: 9, with PDF_TV the object's number
fn pdf_tok2 -> i64
  t = pdf_tok()
  if t != 1
    ret t
  end
  if pdf_g(PDF_TI) == 0
    ret t
  end
  v = pdf_g(PDF_TV)
  back = pdf_g(PDF_LC)
  if pdf_tok() == 1
    if pdf_g(PDF_TI) != 0
      if pdf_tok() == 8
        if pdf_g(PDF_TV) == PDF_K_R
          pdf_s(PDF_TV, v >> 16)
          ret 9
        end
      end
    end
  end
  pdf_s(PDF_LC, back)
  pdf_s(PDF_TV, v)
  pdf_s(PDF_TI, 1)
  ret 1
endfn

; skip the rest of a value whose first word, of kind t, was just read
fn pdf_skipv t:i64
  if t == 4
    depth = 1
    loop
      u = pdf_tok()
      if u == 0
        break
      end
      if u == 4
        depth += 1
      end
      if u == 6
        depth += 1
      end
      if u == 5
        depth -= 1
      end
      if u == 7
        depth -= 1
      end
      if depth <= 0
        break
      end
    end
  end
  if t == 6
    depth = 1
    loop
      u = pdf_tok()
      if u == 0
        break
      end
      if u == 4
        depth += 1
      end
      if u == 6
        depth += 1
      end
      if u == 5
        depth -= 1
      end
      if u == 7
        depth -= 1
      end
      if depth <= 0
        break
      end
    end
  end
endfn

; ---------------------------------------------------------------- objects
fn pdf_xr n:i64 -> i64
  x = static PDF_XR
  if n u>= PDF_XMAX
    ret 0
  end
  ret x.u64[n]
endfn

fn pdf_xrs n:i64 v:i64
  x = static PDF_XR
  if n u< PDF_XMAX
    x.u64[n] = v
  end
endfn

; where object n's value starts (a cursor), or 0 when there is no such object
fn pdf_obj n:i64 -> i64
  v = pdf_xr(n)
  k = v & 255
  if k == 0
    ret 0
  end
  if k == 2
    pdf_unpack((v >> 8) & 0xffffff)
    v = pdf_xr(n)
    k = v & 255
  end
  if k == 3
    ret (1 << 40) | (v >> 8)
  end
  if k != 1
    ret 0
  end
  back = pdf_g(PDF_LC)
  pdf_s(PDF_LC, v >> 8)
  ok = 0
  if pdf_tok() == 1
    if pdf_tok() == 1
      if pdf_tok() == 8
        if pdf_g(PDF_TV) == PDF_K_L_OBJ
          ok = pdf_g(PDF_LC)
        end
      end
    end
  end
  pdf_s(PDF_LC, back)
  ret ok
endfn

; the value at cur, followed through "n 0 R" to the object it names; 0 when that is missing
fn pdf_res cur:i64 -> i64
  back = pdf_g(PDF_LC)
  for k 0 8
    if cur == 0
      break
    end
    pdf_s(PDF_LC, cur)
    if pdf_tok2() != 9
      break
    end
    cur = pdf_obj(pdf_g(PDF_TV))
  end
  pdf_s(PDF_LC, back)
  ret cur
endfn

; in the dictionary at cur (or the object it names): where the value of key stands, or 0
fn pdf_dget cur:i64 key:i64 -> i64
  cur = pdf_res(cur)
  if cur == 0
    ret 0
  end
  back = pdf_g(PDF_LC)
  sp = pdf_g(PDF_SP)
  pdf_s(PDF_LC, cur)
  found = 0
  if pdf_tok() == 4
    loop
      t = pdf_tok()
      if t == 5
        break
      end
      if t == 0
        break
      end
      if t == 2
        k = pdf_g(PDF_TV)
        at = pdf_g(PDF_LC)
        if k == key
          found = at
          break
        end
        t = pdf_tok2()
        pdf_skipv(t)
      else
        pdf_skipv(t)
      end
    end
  end
  pdf_s(PDF_LC, back)
  pdf_s(PDF_SP, sp)
  ret found
endfn

; the number at cur (through a reference), in 65536ths; dflt when there is none
fn pdf_num cur:i64 dflt:i64 -> i64
  cur = pdf_res(cur)
  if cur == 0
    ret dflt
  end
  back = pdf_g(PDF_LC)
  pdf_s(PDF_LC, cur)
  v = dflt
  if pdf_tok() == 1
    v = pdf_g(PDF_TV)
  end
  pdf_s(PDF_LC, back)
  ret v
endfn

; the whole number of key in the dictionary at cur
fn pdf_dint cur:i64 key:i64 dflt:i64 -> i64
  at = pdf_dget(cur, key)
  if at == 0
    ret dflt
  end
  ret sar(pdf_num(at, dflt << 16), 16)
endfn

; the name at cur (through a reference) as its hash, or 0. A name in square brackets counts: [/FlateDecode]
fn pdf_name cur:i64 -> i64
  cur = pdf_res(cur)
  if cur == 0
    ret 0
  end
  back = pdf_g(PDF_LC)
  pdf_s(PDF_LC, cur)
  v = 0
  t = pdf_tok()
  if t == 6
    t = pdf_tok()
    if t == 2
      v = pdf_g(PDF_TV)
      ; two filters one behind the other are more than this reader undoes
      if pdf_tok() != 7
        v = 1
      end
    end
  else
    if t == 2
      v = pdf_g(PDF_TV)
    end
  end
  pdf_s(PDF_LC, back)
  ret v
endfn

; the number of the object that the reference at cur names, or 0
fn pdf_refnum cur:i64 -> i64
  if cur == 0
    ret 0
  end
  back = pdf_g(PDF_LC)
  pdf_s(PDF_LC, cur)
  v = 0
  if pdf_tok2() == 9
    v = pdf_g(PDF_TV)
  end
  pdf_s(PDF_LC, back)
  ret v
endfn

; the stream of the object whose dictionary is at cur (in the file), unpacked into PDF_S from o on. Returns the place behind
; it, or -1 when it cannot be read (a filter this reader does not have)
fn pdf_stream cur:i64 o:i64 -> i64
  f = static PDF_F
  s = static PDF_S
  if cur == 0
    ret 0 - 1
  end
  if (cur >> 40) != 0
    ret 0 - 1
  end
  n = pdf_dint(cur, PDF_N_LENGTH, 0 - 1)
  fl = pdf_filter(cur, 0)
  fl2 = pdf_filter(cur, 1)
  ; behind the dictionary: the word stream and a line end
  back = pdf_g(PDF_LC)
  pdf_s(PDF_LC, cur)
  t = pdf_tok()
  pdf_skipv(t)
  ok = 0
  if pdf_tok() == 8
    if pdf_g(PDF_TV) == PDF_K_L_STREAM
      ok = 1
    end
  end
  p = pdf_g(PDF_LC)
  pdf_s(PDF_LC, back)
  if ok == 0
    ret 0 - 1
  end
  flen = pdf_g(PDF_FLEN)
  if p < flen
    if f[p] == 13
      p += 1
    end
  end
  if p < flen
    if f[p] == 10
      p += 1
    end
  end
  if n < 0
    n = flen - p
  end
  if p + n > flen
    n = flen - p
  end
  ; packed as text first: unpack that into the room behind the file, and go on from there
  astext = 0
  if fl == PDF_N_ASCII85DECODE
    astext = 1
  end
  if fl == PDF_N_A85
    astext = 1
  end
  if fl == PDF_N_ASCIIHEXDECODE
    astext = 2
  end
  if fl == PDF_N_AHX
    astext = 2
  end
  if astext != 0
    n = pdf_untext(p, n, astext)
    if n < 0
      ret 0 - 1
    end
    p = flen + 16
    fl = fl2
    fl2 = pdf_filter(cur, 2)
  end
  if fl2 != 0
    ret 0 - 1
  end
  if fl == 0
    if o + n > PDF_SMAX
      ret 0 - 1
    end
    for i 0 n
      s[o + i] = f[p + i]
    end
    ret o + n
  end
  if fl == PDF_N_FL
    fl = PDF_N_FLATEDECODE
  end
  if fl != PDF_N_FLATEDECODE
    ret 0 - 1
  end
  e = pdf_inflate(p, n, o)
  if e < 0
    ret 0 - 1
  end
  ; rows that were filtered before packing
  at = pdf_dget(cur, PDF_N_DECODEPARMS)
  if at != 0
    if pdf_dint(at, PDF_N_PREDICTOR, 1) >= 10
      cols = pdf_dint(at, PDF_N_COLUMNS, 1) * pdf_dint(at, PDF_N_COLORS, 1) * pdf_dint(at, PDF_N_BITSPERCOMPONENT, 8) / 8
      if cols > 0
        e = pdf_unfilter(o, e, cols)
      end
    end
  end
  ret e
endfn

; the n bytes at p of the file, written as text (kind 1 in fives of 85 letters, 2 as hexadecimal), into the room behind the
; file's end plus 16. Returns how many bytes that gave, or -1
fn pdf_untext p:i64 n:i64 kind:i64 -> i64
  f = static PDF_F
  o = pdf_g(PDF_FLEN) + 16
  base = o
  e = p + n
  if o + n > 4190000
    ret 0 - 1
  end
  if kind == 2
    have = 0
    v = 0
    while p < e
      c = f[p]
      p += 1
      if c == 62
        break
      end
      d = pdf_hexv(c)
      if d >= 0
        v = (v << 4) | d
        have += 1
        if have == 2
          f[o] = v
          o += 1
          have = 0
          v = 0
        end
      end
    end
    if have == 1
      f[o] = v << 4
      o += 1
    end
    ret o - base
  end
  k = 0
  v = 0
  while p < e
    c = f[p]
    p += 1
    if c == 126
      break
    end
    if c == 122
      if k == 0
        for z 0 4
          f[o + z] = 0
        end
        o += 4
      end
    else
      if c >= 33
        if c <= 117
          v = v * 85 + (c - 33)
          k += 1
          if k == 5
            f[o] = (v >> 24) & 255
            f[o + 1] = (v >> 16) & 255
            f[o + 2] = (v >> 8) & 255
            f[o + 3] = v & 255
            o += 4
            k = 0
            v = 0
          end
        end
      end
    end
  end
  if k > 1
    m = k
    while m < 5
      v = v * 85 + 84
      m += 1
    end
    k1 = k - 1
    for i 0 k1
      f[o] = (v >> (24 - i * 8)) & 255
      o += 1
    end
  end
  ret o - base
endfn

; filter number i (from 0) of the stream whose dictionary is at cur, as its name's hash; 0 when there are not that many
fn pdf_filter cur:i64 i:i64 -> i64
  at = pdf_res(pdf_dget(cur, PDF_N_FILTER))
  if at == 0
    ret 0
  end
  back = pdf_g(PDF_LC)
  pdf_s(PDF_LC, at)
  v = 0
  t = pdf_tok()
  if t == 2
    if i == 0
      v = pdf_g(PDF_TV)
    end
  end
  if t == 6
    for k 0 4
      if pdf_tok() != 2
        break
      end
      if k == i
        v = pdf_g(PDF_TV)
      end
    end
  end
  pdf_s(PDF_LC, back)
  ret v
endfn

; unpack object stream number sn: its objects go to PDF_AR and the table of objects points at them there
fn pdf_unpack sn:i64
  s = static PDF_S
  a = static PDF_AR
  x = static PDF_XR
  cur = pdf_obj(sn)
  if cur == 0
    ret
  end
  ; the stream being read may be in PDF_S already: this one goes behind it, and is forgotten again after
  o = pdf_g(PDF_LASTX)
  e = pdf_stream(cur, o)
  n = pdf_dint(cur, PDF_N_N, 0)
  first = pdf_dint(cur, PDF_N_FIRST, 0)
  top = pdf_g(PDF_ARTOP)
  if e < 0
    n = 0
  end
  if top + (e - o) + 16 > PDF_ARMAX
    n = 0
  end
  if n > 0
    m = e - o
    for i 0 m
      a[top + i] = s[o + i]
    end
    ; a space behind the last object, so that its last word ends
    a[top + m] = 32
    pdf_s(PDF_ARTOP, top + m + 8)
    ; the pairs at the head: an object's number and where it starts behind `first`
    back = pdf_g(PDF_LC)
    pdf_s(PDF_LC, (1 << 40) | top)
    for i 0 n
      if pdf_tok() != 1
        break
      end
      num = sar(pdf_g(PDF_TV), 16)
      if pdf_tok() != 1
        break
      end
      off = sar(pdf_g(PDF_TV), 16)
      v = pdf_xr(num)
      if v & 255 == 2
        if (v >> 8) & 0xffffff == sn
          pdf_xrs(num, 3 | ((top + first + off) << 8))
        end
      end
    end
    pdf_s(PDF_LC, back)
  end
  ; whatever still says it is in this stream is not to be had: do not try again
  for i 0 PDF_XMAX
    v = x.u64[i]
    if v & 255 == 2
      if (v >> 8) & 0xffffff == sn
        x.u64[i] = 0
      end
    end
  end
endfn

; ---------------------------------------------------------------- the table of objects
; a table written as text at p ("xref", then runs of 20 byte lines); returns the cursor behind the word trailer, or 0
fn pdf_xref_text p:i64 -> i64
  f = static PDF_F
  pdf_s(PDF_LC, p)
  if pdf_tok() != 8
    ret 0
  end
  if pdf_g(PDF_TV) != PDF_K_L_XREF
    ret 0
  end
  loop
    back = pdf_g(PDF_LC)
    t = pdf_tok()
    if t == 8
      if pdf_g(PDF_TV) == PDF_K_L_TRAILER
        ret pdf_g(PDF_LC)
      end
      ret 0
    end
    if t != 1
      ret 0
    end
    start = sar(pdf_g(PDF_TV), 16)
    if pdf_tok() != 1
      ret 0
    end
    cnt = sar(pdf_g(PDF_TV), 16)
    for i 0 cnt
      if pdf_tok() != 1
        ret 0
      end
      off = sar(pdf_g(PDF_TV), 16)
      if pdf_tok() != 1
        ret 0
      end
      if pdf_tok() != 8
        ret 0
      end
      ; n: in use
      if pdf_g(PDF_TV) == 110
        if pdf_xr(start + i) == 0
          if off > 0
            pdf_xrs(start + i, 1 | (off << 8))
          end
        end
      end
    end
  end
  ret 0
endfn

; a number of w bytes at p of PDF_S, most significant first
fn pdf_be p:i64 w:i64 -> i64
  s = static PDF_S
  v = 0
  for i 0 w
    v = (v << 8) | s[p + i]
  end
  ret v
endfn

; a table kept in a stream: the object at p. Returns the cursor of its dictionary, or 0
fn pdf_xref_stream p:i64 -> i64
  pdf_s(PDF_LC, p)
  ok = 0
  if pdf_tok() == 1
    if pdf_tok() == 1
      if pdf_tok() == 8
        if pdf_g(PDF_TV) == PDF_K_L_OBJ
          ok = 1
        end
      end
    end
  end
  if ok == 0
    ret 0
  end
  cur = pdf_g(PDF_LC)
  e = pdf_stream(cur, 0)
  if e < 0
    ret 0
  end
  ; the widths of the three numbers of a line
  at = pdf_dget(cur, PDF_N_W)
  if at == 0
    ret 0
  end
  pdf_s(PDF_LC, at)
  if pdf_tok() != 6
    ret 0
  end
  pdf_tok()
  w0 = sar(pdf_g(PDF_TV), 16)
  pdf_tok()
  w1 = sar(pdf_g(PDF_TV), 16)
  pdf_tok()
  w2 = sar(pdf_g(PDF_TV), 16)
  wid = w0 + w1 + w2
  if wid <= 0
    ret 0
  end
  if wid > 24
    ret 0
  end
  size = pdf_dint(cur, PDF_N_SIZE, 0)
  ; which objects the lines are for: runs of first and count; without the list, all from 0
  ix = pdf_dget(cur, PDF_N_INDEX)
  ixp = 0
  if ix != 0
    pdf_s(PDF_LC, ix)
    if pdf_tok() == 6
      ixp = pdf_g(PDF_LC)
    end
  end
  p = 0
  loop
    start = 0
    cnt = size
    if ixp != 0
      pdf_s(PDF_LC, ixp)
      if pdf_tok() != 1
        break
      end
      start = sar(pdf_g(PDF_TV), 16)
      if pdf_tok() != 1
        break
      end
      cnt = sar(pdf_g(PDF_TV), 16)
      ixp = pdf_g(PDF_LC)
    end
    for i 0 cnt
      if p + wid > e
        break
      end
      kind = 1
      if w0 > 0
        kind = pdf_be(p, w0)
      end
      a = pdf_be(p + w0, w1)
      b = pdf_be(p + w0 + w1, w2)
      p += wid
      if pdf_xr(start + i) == 0
        if kind == 1
          if a > 0
            pdf_xrs(start + i, 1 | (a << 8))
          end
        end
        if kind == 2
          ; in object stream a, as its b-th: the place is found when the stream is unpacked
          pdf_xrs(start + i, 2 | (a << 8))
        end
      end
    end
    if ixp == 0
      break
    end
  end
  ret cur
endfn

; no table could be read: look through the whole file for "n g obj" and for the newest Root
fn pdf_rebuild
  f = static PDF_F
  n = pdf_g(PDF_FLEN)
  i = 0
  while i < n - 6
    ; the word obj with a space before it
    if f[i] == 111
      if f[i + 1] == 98
        if f[i + 2] == 106
          if pdf_delim(f[i + 3]) != 0
            ; back over "n g " in front of it
            p = i - 1
            while p > 0
              if pdf_space(f[p]) == 0
                break
              end
              p -= 1
            end
            while p > 0
              if f[p] < 48
                break
              end
              if f[p] > 57
                break
              end
              p -= 1
            end
            while p > 0
              if pdf_space(f[p]) == 0
                break
              end
              p -= 1
            end
            q = p
            while q > 0
              if f[q - 1] < 48
                break
              end
              if f[q - 1] > 57
                break
              end
              q -= 1
            end
            if q <= p
              if f[q] >= 48
                if f[q] <= 57
                  pdf_s(PDF_LC, q)
                  if pdf_tok() == 1
                    num = sar(pdf_g(PDF_TV), 16)
                    pdf_xrs(num, 1 | (q << 8))
                    cur = pdf_obj(num)
                    if pdf_name(pdf_dget(cur, PDF_N_TYPE)) == PDF_N_CATALOG
                      pdf_s(PDF_ROOT, num)
                    end
                  end
                end
              end
            end
          end
        end
      end
    end
    i += 1
  end
endfn

; read the tables of objects, newest first. 1 when the file can be read
fn pdf_tables -> i64
  f = static PDF_F
  x = static PDF_XR
  n = pdf_g(PDF_FLEN)
  for i 0 PDF_XMAX
    x.u64[i] = 0
  end
  pdf_s(PDF_ARTOP, 16)
  pdf_s(PDF_ROOT, 0)
  pdf_s(PDF_ENC, 0)
  pdf_s(PDF_XSTM, 0)
  pdf_s(PDF_TRAIL, 0)
  pdf_s(PDF_START0, 0)
  pdf_s(PDF_LASTX, 0)
  pdf_s(PDF_SP, 0)
  ; the word startxref near the end, and the number behind it
  p = n - 9
  lim = imax(n - 2048, 0)
  start = 0 - 1
  while p >= lim
    if f[p] == 115
      if f[p + 1] == 116
        if f[p + 5] == 120
          if f[p + 8] == 102
            pdf_s(PDF_LC, p + 9)
            if pdf_tok() == 1
              start = sar(pdf_g(PDF_TV), 16)
            end
            break
          end
        end
      end
    end
    p -= 1
  end
  for round 0 64
    if start <= 0
      break
    end
    if start >= n
      break
    end
    d = pdf_xref_text(start)
    if d == 0
      d = pdf_xref_stream(start)
      if d != 0
        pdf_s(PDF_XSTM, 1)
      end
    else
      ; a table as text may name a second one kept in a stream
      xs = pdf_dint(d, PDF_N_XREFSTM, 0)
      if xs > 0
        if xs < n
          pdf_xref_stream(xs)
        end
      end
    end
    if d == 0
      break
    end
    if round == 0
      pdf_s(PDF_TRAIL, d)
      pdf_s(PDF_START0, start)
    end
    if pdf_g(PDF_ROOT) == 0
      pdf_s(PDF_ROOT, pdf_refnum(pdf_dget(d, PDF_N_ROOT)))
    end
    if pdf_dget(d, PDF_N_ENCRYPT) != 0
      pdf_s(PDF_ENC, 1)
    end
    start = pdf_dint(d, PDF_N_PREV, 0)
  end
  if pdf_g(PDF_ROOT) == 0
    pdf_rebuild()
  else
    if pdf_obj(pdf_g(PDF_ROOT)) == 0
      pdf_rebuild()
    end
  end
  if pdf_g(PDF_ROOT) == 0
    ret 0
  end
  ret 1
endfn
