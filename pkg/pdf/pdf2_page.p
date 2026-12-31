; pkg/pdf: the pages of a file and its fonts. A font here is: which NeOS face stands in for it (by its name and what its
; descriptor says: serifs, fixed pitch, italic), how wide the file says each letter is, and which letter each code means
; (the file's own table to Unicode first, then its encoding and the names of its glyphs).
; names of glyphs and the Windows-1252 byte each stands for
table PDF_GN 0x7f1c473aa 32 0x39382ffb724 33 0x10be7d059c152d6 34 0x4e0b833499a21dc6 35 0x389eab4bd50 36 0x2066227cfd19d 37 0x75c2c7fb7fd1c5c9 38 0x9af259b663b904 39 0x87b4815f814f2101 40 0x715e33df95599d2e 41 0xe63c835e072db2 42 0xf1e77ee 43 0x6d8c9ea85 44 0x3ae88d73696 45 0x3f5062c372d 46 0x7f13b4571 47 0x1073a930 48 0x1d4996 49 0x1e9d68 50 0x8024431c2 51 0xdc838fa 52 0xdc6a73a 53 0x1e533e 54 0x7f0509ecd 55 0x6fb15f0d3 56 0xed90ffa 57 0x6d8c9a88f 58 0x8b5a3514500001c9 59 0xe936b3d 60 0x6fc2c048c 61 0x1dd77aecd376a 62 0x10be776770c8bf2 63 0x3217 64 0x41 65 0x42 66 0x43 67 0x44 68 0x45 69 0x46 70 0x47 71 0x48 72 0x49 73 0x4a 74 0x4b 75 0x4c 76 0x4d 77 0x4e 78 0x4f 79 0x50 80 0x51 81 0x52 82 0x53 83 0x54 84 0x55 85 0x56 86 0x57 87 0x58 88 0x59 89 0x5a 90 0xcfde1399237cb867 91 0x76da7363c8c37f3a 92 0x5ea4075d92ae1660 93 0xc09fb7886e4c7ec8 94 0x95427f4275adfc82 95 0x71f648ccd 96 0x61 97 0x62 98 0x63 99 0x64 100 0x65 101 0x66 102 0x67 103 0x68 104 0x69 105 0x6a 106 0x6b 107 0x6c 108 0x6d 109 0x6e 110 0x6f 111 0x70 112 0x71 113 0x72 114 0x73 115 0x74 116 0x75 117 0x76 118 0x77 119 0x78 120 0x79 121 0x7a 122 0x770266557b3eb9c6 123 0x19db87 124 0xe63a5dbe7af4c9fd 125 0x49c697e0fc587ce7 126 0x95dc8a9 128 0x289ff16bff41f242 130 0x39bad7cb05e 131 0x4f49beb6ba28b0b3 132 0xef84a0b48e66a9 133 0x388f447f3ba 134 0x7942c6f3eaade5b4 135 0x7939eb4fbb0c45e4 136 0x7a0a91fd60ae026f 137 0x2f062cf7294 138 0x4d12a8da86c225f 139 0x28b2 140 0x32f436d82b9 142 0x89179f9def0096d7 145 0x2716add1b728e9b0 146 0x4f49beb6bb80be4d 147 0x92bc97825cbd1b12 148 0x3785cfe6e5e 149 0x392d3960d63 150 0x392c2085712 151 0x80264eca4 152 0x8cacb2423a1b321d 153 0x40fd358e0f4 154 0x7708c67d99315048 155 0x3932 156 0x44eb3f6f119 158 0x6c0c773d91f60b17 159 0xc67e22cf8f74292a 161 0xd5eae3c 162 0x11097269e854c7c 163 0xeaf9eca1a4e6dd 164 0x1fe35e 165 0x7702a6f739696ac6 166 0x2142b40e22a55 167 0xed1c73daf4d61e 168 0x782fbe4a45c03d43 169 0xbb73aa46ecceed6a 170 0xfc5ad90bcf39ad13 171 0xb6b556d5dac7dae 172 0xb16e56925ee1b4a2 174 0x3d9cb684ad6 175 0x3893a81ae54 176 0x87ce6f387010192a 177 0x6b414f680 180 0x383c 181 0x87b4813b192ac18e 182 0x2f17ff0867314985 183 0x1caa005cd94f2 184 0xf493b9b7d220e1b8 186 0x227d110b745f4a64 187 0xe338c97a270527b6 188 0x20219673c1181 189 0xac73fd6d859b3241 190 0x2579dc52ca43f258 191 0x24efbfbb500 192 0x24e90ac1eb3 193 0xf5332ad70645cd 194 0x24fdefc14d7 195 0x4f296763385783ff 196 0x4845d90f9 197 0x2188 198 0x9f622b456ed7d3 199 0x272ea0ce2cc 200 0x2727ebd4c7f 201 0xbe7ad13072589c71 202 0x53f9ea079c9c9a83 203 0x296d81e1098 204 0x2966cce7a4b 205 0x7c006f360daaf315 206 0x58ca6cac00e1b107 207 0x124d31 208 0x2c4a4b3e9ae 209 0x2ccbd37d54a 210 0x2cc51e83efd 211 0x9848dc3e76a6750b 212 0x2cda0383521 213 0x600330a2974952cd 214 0x1027f238a29d054 215 0x2cd8f0e8dee 216 0x302a25199fc 217 0x302370203af 218 0xb4914946dfa1f701 219 0x673bf4992db0f493 220 0x3262513317b 221 0x5d08ca537 222 0xeb1c700e200c66bb 223 0x36e6c852360 224 0x36e01358d13 225 0xed222357b198faed 226 0x36f4f858337 227 0x75ad7c865a80381f 228 0x6b6145b19 229 0x3208 230 0xeaa6ba3226d933 231 0x3925a96512c 232 0x391ef46badf 233 0xaaa7c15d4ceb5191 234 0x7a7dff2abec54ea3 235 0x3b648a77ef8 236 0x3b5dd57e8ab 237 0x682d5f62e83da835 238 0x7f4e81cf230a6527 239 0x1aae51 240 0x3e4153d580e 241 0x3ec2dc143aa 242 0x3ebc271ad5d 243 0x8475cc6b51392a2b 244 0x3ed10c1a381 245 0x868745c5b97206ed 246 0x38982b8b7d9 247 0x3ecff97fc4e 248 0x42212db085c 249 0x421a78b720f 250 0xa0be3973ba34ac21 251 0x8dc009bc4fd9a8b3 252 0x445959c9fdb 253 0x802436f57 254 0x92908c60b41ebf37 255 0x787857f40 45 0x1fd15df284cee 32 0x8b5caf5e3f12a09f 45 0x4df90fb34488f6a2 45
const PDF_GN_N 217
; glyphs that are several letters: 1 ff 2 fi 3 fl 4 ffi 5 ffl
table PDF_LIG 0x3498 1 0x349b 2 0x349e 3 0x1aea31 4 0x1aea34 5
; Mac OS Roman from 128 on as Windows-1252
table PDF_MAC 196 197 199 201 209 214 220 225 224 226 228 227 229 231 233 232 234 235 237 236 238 239 241 243 242 244 246 245 250 249 251 252 134 176 162 163 167 149 182 223 174 169 153 180 168 0 198 216 0 177 0 0 165 181 0 0 0 0 0 170 186 0 230 248 191 161 172 0 131 0 0 171 187 133 160 192 195 213 140 156 150 151 147 148 145 146 247 0 255 159 0 128 139 155 0 0 135 183 130 132 137 194 202 193 203 200 205 206 207 204 211 212 0 210 218 219 217 0 136 152 175 0 0 0 184 0 0 0
; the pages: for each the cursor of its dictionary, of its resources and of its box, and its object's number
static PDF_PG 131072
const PDF_PMAX 4000
; the fonts met so far: 8 numbers each
static PDF_FT 8192
const PDF_FMAX 120
; widths (1000ths of the size) and letters by font and code: key + 1 << 32 | value, found by hashing
static PDF_WM 524288
static PDF_UM 524288
static PDF_NB 256
const PDF_NPAGES 20
const PDF_NFONT 21
const PDF_FAM 60

fn pdf_pg i:i64 k:i64 -> i64
  p = static PDF_PG
  ret p.u64[i * 4 + k]
endfn

; go through the tree of pages below the node at cur. res, box: what the nodes above give their pages
fn pdf_walk cur:i64 res:i64 box:i64 num:i64 depth:i64
  p = static PDF_PG
  cur = pdf_res(cur)
  if cur == 0
    ret
  end
  if depth > 24
    ret
  end
  at = pdf_dget(cur, PDF_N_RESOURCES)
  if at != 0
    res = pdf_res(at)
  end
  at = pdf_dget(cur, PDF_N_MEDIABOX)
  if at != 0
    box = pdf_res(at)
  end
  kids = pdf_res(pdf_dget(cur, PDF_N_KIDS))
  if kids == 0
    n = pdf_g(PDF_NPAGES)
    if n < PDF_PMAX
      p.u64[n * 4] = cur
      p.u64[n * 4 + 1] = res
      p.u64[n * 4 + 2] = box
      p.u64[n * 4 + 3] = num
      pdf_s(PDF_NPAGES, n + 1)
    end
    ret
  end
  back = pdf_g(PDF_LC)
  pdf_s(PDF_LC, kids)
  if pdf_tok() == 6
    loop
      t = pdf_tok2()
      if t != 9
        break
      end
      child = pdf_g(PDF_TV)
      here = pdf_g(PDF_LC)
      pdf_walk(pdf_obj(child), res, box, child, depth + 1)
      pdf_s(PDF_LC, here)
      if pdf_g(PDF_NPAGES) >= PDF_PMAX
        break
      end
    end
  end
  pdf_s(PDF_LC, back)
endfn

; find the pages. 1 when there is at least one
fn pdf_pages -> i64
  pdf_s(PDF_NPAGES, 0)
  root = pdf_obj(pdf_g(PDF_ROOT))
  pdf_walk(pdf_dget(root, PDF_N_PAGES), 0, 0, 0, 0)
  if pdf_g(PDF_NPAGES) == 0
    ret 0
  end
  ret 1
endfn

; number k (0 to 3) of the box of page i, in 65536ths of a point; Letter paper when the file gives none
fn pdf_box i:i64 k:i64 -> i64
  cur = pdf_pg(i, 2)
  v = 0
  if k == 2
    v = 612 << 16
  end
  if k == 3
    v = 792 << 16
  end
  if cur == 0
    ret v
  end
  back = pdf_g(PDF_LC)
  pdf_s(PDF_LC, cur)
  if pdf_tok() == 6
    for j 0 4
      t = pdf_tok2()
      w = 0
      if t == 1
        w = pdf_g(PDF_TV)
      end
      if t == 9
        w = pdf_num(pdf_obj(pdf_g(PDF_TV)), 0)
      end
      if j == k
        v = w
      end
    end
  end
  pdf_s(PDF_LC, back)
  ret v
endfn

; ---------------------------------------------------------------- the two tables found by hashing
fn pdf_map_put which:i64 key:i64 v:i64
  m = static PDF_WM
  if which != 0
    m = static PDF_UM
  end
  i = (key * 2654435761) & 65535
  for k 0 65536
    e = m.u64[i]
    if e == 0
      m.u64[i] = ((key + 1) << 32) | (v & 0xffffffff)
      ret
    end
    if (e >> 32) == key + 1
      ret
    end
    i = (i + 1) & 65535
  end
endfn

; -1 when there is no entry
fn pdf_map_get which:i64 key:i64 -> i64
  m = static PDF_WM
  if which != 0
    m = static PDF_UM
  end
  i = (key * 2654435761) & 65535
  for k 0 65536
    e = m.u64[i]
    if e == 0
      ret 0 - 1
    end
    if (e >> 32) == key + 1
      ret e & 0xffffffff
    end
    i = (i + 1) & 65535
  end
  ret 0 - 1
endfn

; ---------------------------------------------------------------- letters
; a Unicode character as up to three Windows-1252 bytes packed low first; 0 when these faces cannot show it
fn pdf_uni u:i64 -> i64
  if u < 32
    ret 0
  end
  if u < 127
    ret u
  end
  if u >= 160
    if u < 256
      if u == 160
        ret 32
      end
      if u == 173
        ret 45
      end
      ret u
    end
  end
  for i 0 32
    if TT_CP(i) == u
      ret 128 + i
    end
  end
  if u >= 0xfb00
    if u <= 0xfb04
      ret pdf_lig(u - 0xfb00 + 1)
    end
  end
  if u >= 0x2000
    if u <= 0x200a
      ret 32
    end
  end
  if u == 0x2010
    ret 45
  end
  if u == 0x2011
    ret 45
  end
  if u == 0x2212
    ret 45
  end
  if u == 0x2032
    ret 39
  end
  if u == 0x2033
    ret 34
  end
  if u == 0x2044
    ret 47
  end
  if u == 0x2215
    ret 47
  end
  if u == 0x25cf
    ret 0x95
  end
  if u == 0x2219
    ret 0xb7
  end
  ret 0
endfn

fn pdf_lig k:i64 -> i64
  if k == 1
    ret 0x6666
  end
  if k == 2
    ret 0x6966
  end
  if k == 3
    ret 0x6c66
  end
  if k == 4
    ret 0x696666
  end
  ret 0x6c6666
endfn

; the letter a glyph's name stands for (packed as pdf_uni does), or 0
fn pdf_glyph_name k:i64 -> i64
  for i 0 PDF_GN_N
    if PDF_GN(i * 2) == k
      ret PDF_GN(i * 2 + 1)
    end
  end
  for i 0 5
    if PDF_LIG(i * 2) == k
      ret pdf_lig(PDF_LIG(i * 2 + 1))
    end
  end
  ret 0
endfn

; ---------------------------------------------------------------- fonts
fn pdf_ft i:i64 k:i64 -> i64
  t = static PDF_FT
  ret t.u64[i * 8 + k]
endfn

fn pdf_fts i:i64 k:i64 v:i64
  t = static PDF_FT
  t.u64[i * 8 + k] = v
endfn

; the name at cur, in small letters, into PDF_NB (a subset's "ABCDEF+" in front left out); returns its length
fn pdf_name_text cur:i64 -> i64
  b = static PDF_NB
  cur = pdf_res(cur)
  n = 0
  if cur == 0
    ret 0
  end
  if pdf_b(cur) != 47
    ; a space or two may stand before it
    for k 0 4
      if pdf_b(cur) == 47
        break
      end
      cur += 1
    end
  end
  if pdf_b(cur) != 47
    ret 0
  end
  cur += 1
  loop
    c = pdf_b(cur)
    if pdf_delim(c) != 0
      break
    end
    if c == 43
      n = 0
    else
      if n < 200
        b[n] = tt_low(c)
        n += 1
      end
    end
    cur += 1
  end
  ret n
endfn

; 1 when the name in PDF_NB (n long) holds the letters packed in w (up to 8, first letter lowest)
fn pdf_has n:i64 w:i64 -> i64
  b = static PDF_NB
  m = 0
  t = w
  while t != 0
    m += 1
    t = t >> 8
  end
  if m == 0
    ret 0
  end
  if m > n
    ret 0
  end
  lim = n - m + 1
  for i 0 lim
    ok = 1
    for j 0 m
      if b[i + j] != (w >> (j * 8)) & 255
        ok = 0
        break
      end
    end
    if ok != 0
      ret 1
    end
  end
  ret 0
endfn

; which face stands in for the font whose dictionary is at cur (desc: the one that holds its descriptor)
fn pdf_face cur:i64 desc:i64 -> i64
  n = pdf_name_text(pdf_dget(cur, PDF_N_BASEFONT))
  fam = 0
  st = 0
  ; by name: 0 without serifs, 1 with, 2 typewriter
  serif = 0
  if pdf_has(n, 0x656d6974) != 0
    serif = 1
  end
  if pdf_has(n, 0x6669726573) != 0
    if pdf_has(n, 0x736e6173) == 0
      serif = 1
    end
  end
  if pdf_has(n, 0x6e616d6f72) != 0
    serif = 1
  end
  if pdf_has(n, 0x6d6f726e) != 0
    serif = 1
  end
  if pdf_has(n, 0x67726f6567) != 0
    serif = 1
  end
  if pdf_has(n, 0x6d61726167) != 0
    serif = 1
  end
  if pdf_has(n, 0x6e6f696e696d) != 0
    serif = 1
  end
  if pdf_has(n, 0x74616c6170) != 0
    serif = 1
  end
  if pdf_has(n, 0x6b6f6f62) != 0
    serif = 1
  end
  if pdf_has(n, 0x726d63) != 0
    serif = 1
  end
  if pdf_has(n, 0x78626d63) != 0
    serif = 1
    st = st | 1
  end
  if pdf_has(n, 0x69746d63) != 0
    serif = 1
    st = st | 2
  end
  if pdf_has(n, 0x6c736d63) != 0
    serif = 1
    st = st | 2
  end
  if pdf_has(n, 0x726d6c) != 0
    serif = 1
  end
  if pdf_has(n, 0x6d726673) != 0
    serif = 1
  end
  mono = 0
  if pdf_has(n, 0x72756f63) != 0
    mono = 1
  end
  if pdf_has(n, 0x6f6e6f6d) != 0
    mono = 1
  end
  if pdf_has(n, 0x6c6f736e6f63) != 0
    mono = 1
  end
  if pdf_has(n, 0x74746d63) != 0
    mono = 1
  end
  if pdf_has(n, 0x65646f63) != 0
    mono = 1
  end
  if pdf_has(n, 0x646c6f62) != 0
    st = st | 1
  end
  if pdf_has(n, 0x6b63616c62) != 0
    st = st | 1
  end
  if pdf_has(n, 0x7976616568) != 0
    st = st | 1
  end
  if pdf_has(n, 0x696d6564) != 0
    st = st | 1
  end
  if pdf_has(n, 0x6c617469) != 0
    st = st | 2
  end
  if pdf_has(n, 0x7571696c626f) != 0
    st = st | 2
  end
  ; what the descriptor says wins over the name for serifs and pitch
  fd = pdf_dget(desc, PDF_N_FONTDESCRIPTOR)
  if fd != 0
    fl = pdf_dint(fd, PDF_N_FLAGS, 0 - 1)
    if fl >= 0
      if fl & 1 != 0
        mono = 1
      end
      if fl & 2 != 0
        if n > 0
          if pdf_has(n, 0x736e6173) == 0
            serif = 1
          end
        end
      end
      if fl & 64 != 0
        st = st | 2
      end
      if fl & 0x40000 != 0
        st = st | 1
      end
    end
  end
  fam = pdf_g(PDF_FAM)
  if serif != 0
    fam = pdf_g(PDF_FAM + 1)
  end
  if mono != 0
    fam = pdf_g(PDF_FAM + 2)
  end
  ret tt_pick(fam, st)
endfn

; the widths of a font with one byte a letter
fn pdf_widths f:i64 cur:i64
  first = pdf_dint(cur, PDF_N_FIRSTCHAR, 0)
  at = pdf_res(pdf_dget(cur, PDF_N_WIDTHS))
  if at == 0
    ret
  end
  back = pdf_g(PDF_LC)
  pdf_s(PDF_LC, at)
  if pdf_tok() == 6
    for i 0 256
      t = pdf_tok2()
      w = 0
      if t == 1
        w = pdf_g(PDF_TV)
      else
        if t == 9
          w = pdf_num(pdf_obj(pdf_g(PDF_TV)), 0)
        else
          break
        end
      end
      pdf_map_put(0, (f << 16) | ((first + i) & 65535), sar(w, 16))
    end
  end
  pdf_s(PDF_LC, back)
  pdf_fts(f, 4, 1)
endfn

; the widths of a font with two bytes a letter: c [w w w] or first last w
fn pdf_cid_widths f:i64 at:i64
  at = pdf_res(at)
  if at == 0
    ret
  end
  back = pdf_g(PDF_LC)
  pdf_s(PDF_LC, at)
  count = 0
  if pdf_tok() == 6
    loop
      if pdf_tok() != 1
        break
      end
      c = sar(pdf_g(PDF_TV), 16)
      t = pdf_tok()
      if t == 6
        loop
          if pdf_tok() != 1
            break
          end
          pdf_map_put(0, (f << 16) | (c & 65535), sar(pdf_g(PDF_TV), 16))
          c += 1
          count += 1
        end
      else
        if t != 1
          break
        end
        last = sar(pdf_g(PDF_TV), 16)
        if pdf_tok() != 1
          break
        end
        w = sar(pdf_g(PDF_TV), 16)
        last = imin(last, c + 4000)
        if last < c
          break
        end
        e = last + 1
        for k c e
          pdf_map_put(0, (f << 16) | (k & 65535), w)
        end
        count += e - c
      end
      if count > 30000
        break
      end
    end
  end
  pdf_s(PDF_LC, back)
endfn

; the letters an encoding moves: n /name /name ... in its Differences
fn pdf_differences f:i64 enc:i64
  at = pdf_res(pdf_dget(enc, PDF_N_DIFFERENCES))
  if at == 0
    ret
  end
  back = pdf_g(PDF_LC)
  pdf_s(PDF_LC, at)
  code = 0
  if pdf_tok() == 6
    loop
      t = pdf_tok()
      if t == 1
        code = sar(pdf_g(PDF_TV), 16)
      else
        if t != 2
          break
        end
        v = pdf_glyph_name(pdf_g(PDF_TV))
        if v != 0
          pdf_map_put(1, (f << 16) | (code & 255), v)
        end
        code += 1
      end
    end
  end
  pdf_s(PDF_LC, back)
endfn

; the string just read (PDF_TS, PDF_TL) as one number, most significant byte first
fn pdf_strnum -> i64
  st = static PDF_STR
  o = pdf_g(PDF_TS)
  n = imin(pdf_g(PDF_TL), 4)
  v = 0
  for i 0 n
    v = (v << 8) | st[o + i]
  end
  ret v
endfn

; the string just read as letters: 16 bit units of Unicode, packed as pdf_uni does (three bytes at most)
fn pdf_strtext -> i64
  st = static PDF_STR
  o = pdf_g(PDF_TS)
  n = pdf_g(PDF_TL) / 2
  v = 0
  sh = 0
  for i 0 n
    u = (st[o + i * 2] << 8) | st[o + i * 2 + 1]
    c = pdf_uni(u)
    while c != 0
      if sh < 24
        v = v | ((c & 255) << sh)
        sh += 8
      end
      c = c >> 8
    end
  end
  ret v
endfn

; the file's own table from codes to Unicode: a stream of "n beginbfchar <code> <text> ..." and "beginbfrange <lo> <hi> <text>"
fn pdf_tounicode f:i64 cur:i64
  cur = pdf_res(cur)
  if cur == 0
    ret
  end
  top = pdf_g(PDF_LASTX)
  e = pdf_stream(cur, top)
  if e < 0
    ret
  end
  back = pdf_g(PDF_LC)
  sp = pdf_g(PDF_SP)
  pdf_s(PDF_LASTX, e)
  pdf_s(PDF_LC, (2 << 40) | top)
  mode = 0
  count = 0
  loop
    pdf_s(PDF_SP, sp)
    t = pdf_tok()
    if t == 0
      break
    end
    if t == 8
      k = pdf_g(PDF_TV)
      mode = 0
      if k == PDF_K_L_BEGINBFCHAR
        mode = 1
      end
      if k == PDF_K_L_BEGINBFRANGE
        mode = 2
      end
    end
    if t == 3
      if mode == 1
        code = pdf_strnum()
        if pdf_tok() == 3
          pdf_map_put(1, (f << 16) | (code & 65535), pdf_strtext())
          count += 1
        end
      end
      if mode == 2
        lo = pdf_strnum()
        if pdf_tok() == 3
          hi = imin(pdf_strnum(), lo + 4000)
          t = pdf_tok()
          if t == 3
            ; the texts of the run follow one another: only the last unit counts up
            st = static PDF_STR
            n = pdf_g(PDF_TL)
            o = pdf_g(PDF_TS)
            e2 = hi + 1
            for c lo e2
              pdf_map_put(1, (f << 16) | (c & 65535), pdf_strtext())
              if n >= 2
                u = ((st[o + n - 2] << 8) | st[o + n - 1]) + 1
                st[o + n - 2] = (u >> 8) & 255
                st[o + n - 1] = u & 255
              end
              count += 1
            end
          end
          if t == 6
            c = lo
            loop
              if pdf_tok() != 3
                break
              end
              pdf_map_put(1, (f << 16) | (c & 65535), pdf_strtext())
              c += 1
              count += 1
            end
          end
        end
      end
    end
    if count > 40000
      break
    end
  end
  pdf_s(PDF_SP, sp)
  pdf_s(PDF_LASTX, top)
  pdf_s(PDF_LC, back)
  pdf_fts(f, 5, 1)
endfn

; the font whose dictionary is at cur, known by key: its place in the table of fonts (read on first use)
fn pdf_font cur:i64 key:i64 -> i64
  n = pdf_g(PDF_NFONT)
  for i 0 n
    if pdf_ft(i, 0) == key
      ret i
    end
  end
  if n >= PDF_FMAX
    ret 0
  end
  f = n
  pdf_s(PDF_NFONT, n + 1)
  pdf_fts(f, 0, key)
  pdf_fts(f, 1, 0)
  pdf_fts(f, 3, 0 - 1)
  pdf_fts(f, 4, 0)
  pdf_fts(f, 5, 0)
  pdf_fts(f, 6, 0)
  desc = cur
  if pdf_name(pdf_dget(cur, PDF_N_SUBTYPE)) == PDF_N_TYPE0
    pdf_fts(f, 1, 1)
    d = pdf_res(pdf_dget(cur, PDF_N_DESCENDANTFONTS))
    if d != 0
      back = pdf_g(PDF_LC)
      pdf_s(PDF_LC, d)
      if pdf_tok() == 6
        d = pdf_res(pdf_g(PDF_LC))
      end
      pdf_s(PDF_LC, back)
      desc = d
      pdf_fts(f, 3, pdf_dint(d, PDF_N_DW, 1000))
      pdf_cid_widths(f, pdf_dget(d, PDF_N_W))
    end
  else
    pdf_widths(f, cur)
    enc = pdf_dget(cur, PDF_N_ENCODING)
    if enc != 0
      k = pdf_name(enc)
      if k == 0
        k = pdf_name(pdf_dget(enc, PDF_N_BASEENCODING))
        pdf_differences(f, enc)
      end
      if k == PDF_N_MACROMANENCODING
        pdf_fts(f, 6, 1)
      end
    end
  end
  pdf_fts(f, 2, pdf_face(cur, desc))
  pdf_tounicode(f, pdf_dget(cur, PDF_N_TOUNICODE))
  ret f
endfn

; what code c of font f shows: up to three bytes packed low first, 0 for nothing these faces have
fn pdf_letter f:i64 c:i64 -> i64
  v = pdf_map_get(1, (f << 16) | (c & 65535))
  if v >= 0
    ret v
  end
  if pdf_ft(f, 1) != 0
    ; two bytes a letter and no table: only when the file has none at all are the codes taken for Unicode
    if pdf_ft(f, 5) != 0
      ret 0
    end
    ret pdf_uni(c)
  end
  if c < 32
    ret 0
  end
  if c >= 128
    if pdf_ft(f, 6) != 0
      ret PDF_MAC(c - 128)
    end
  end
  ret c
endfn

; how far code c of font f moves the pen, in 1000ths of the size
fn pdf_cwidth f:i64 c:i64 -> i64
  w = pdf_map_get(0, (f << 16) | (c & 65535))
  if w >= 0
    ret w
  end
  if pdf_ft(f, 3) >= 0
    ret pdf_ft(f, 3)
  end
  ; the file gives no widths (the fourteen fonts every reader knows): those of the face that stands in
  v = pdf_letter(f, c) & 255
  if v == 0
    ret 500
  end
  ret tt_adv(pdf_ft(f, 2), 1000, v) / 64
endfn
