; pkg/pdf: signing. The name is drawn onto the page as the outlines of its letters (so that it looks the same on every computer)
; and the file is saved with that added behind its end, as the format provides: nothing of the original is changed.
; fixed pieces of what is written, ~ for the end of a line
bytes PDF_WL " 0 obj~<< /Length  >>~stream~~endstream~endobj~ 0 obj~<< /Contents [ 0 R ] >>~endobj~xref~trailer~<< /Size  /Prev  >>~startxref~~%%EOF~ /Type /XRef /W [1 4 2] /Index [ ] /Length 28q~Q~q~0.09 0.14 0.42 rg~ cm~f~Q~ m~ l~ c~h~ 0 0  00000 n ~ 1~ 2~-signed.pdfstartxref~ >>~0 1~0000000000 65535 f ~"
const PDF_W_FREE 1573133
const PDF_W_SX 655615
const PDF_W_DEND 262409
const PDF_W_OBJLEN 1179648
const PDF_W_STRM 720914
const PDF_W_ENDS 1179677
const PDF_W_OBJD 589871
const PDF_W_CONT 786488
const PDF_W_REF 262212
const PDF_W_ENDP 852040
const PDF_W_XREF 327765
const PDF_W_TRAIL 655450
const PDF_W_SIZE 458852
const PDF_W_PREV 458859
const PDF_W_END 917618
const PDF_W_EOF 458880
const PDF_W_XS 2097287
const PDF_W_XLEN 852135
const PDF_W_Q 131252
const PDF_W_INK 1441974
const PDF_W_CM 262348
const PDF_W_F 131280
const PDF_W_QQ 131282
const PDF_W_M 196820
const PDF_W_L 196823
const PDF_W_C 196826
const PDF_W_H 131293
const PDF_W_ZERO 327903
const PDF_W_ENT 655588
const PDF_W_ONE 196846
const PDF_W_TWO 196849
const PDF_W_SIGNED 721140
static PDF_SN 96
const PDF_WP 48
const PDF_SNN 49
const PDF_SGX 50
const PDF_SGY 51
const PDF_SGP 52
const PDF_SIGN 53
const PDF_SGF 54
const PDF_PENX 55
const PDF_SGSIZE 26

; ---------------------------------------------------------------- writing behind the end of the file
fn pdf_wc c:i64
  f = static PDF_F
  p = pdf_g(PDF_WP)
  if p < 4194000
    f[p] = c
    pdf_s(PDF_WP, p + 1)
  end
endfn

; a fixed piece: k = where << 0 | how long << 16
fn pdf_wl k:i64
  o = k & 65535
  n = k >> 16
  for i 0 n
    c = PDF_WL(o + i)
    if c == 126
      c = 10
    end
    pdf_wc(c)
  end
endfn

; a whole number, at least `pad` digits wide
fn pdf_wi v:i64 pad:i64
  b = static PDF_NB
  if v < 0
    pdf_wc(45)
    v = 0 - v
  end
  n = 0
  loop
    b[n] = 48 + v % 10
    n += 1
    v = v / 10
    if v == 0
      break
    end
  end
  while n < pad
    b[n] = 48
    n += 1
  end
  while n > 0
    n -= 1
    pdf_wc(b[n])
  end
endfn

; a number given in 65536ths, with five places behind the point
fn pdf_wfix v:i64
  if v < 0
    pdf_wc(45)
    v = 0 - v
  end
  pdf_wi(v >> 16, 1)
  pdf_wc(46)
  pdf_wi(((v & 65535) * 100000) >> 16, 5)
endfn

fn pdf_wxy x:i64 y:i64
  pdf_wi(x, 1)
  pdf_wc(32)
  pdf_wi(y, 1)
  pdf_wc(32)
endfn

; ---------------------------------------------------------------- the outlines of the letters
; a curve of the kind typefaces use (one point off it) from (x0, y0) to (x1, y1), both in sixths of a unit; q: the point off
; it, in whole units, x << 32 | y
fn pdf_quad x0:i64 y0:i64 q:i64 x1:i64 y1:i64
  qx = sar(q, 32)
  qy = sar(q << 32, 32)
  pdf_wxy(x0 / 3 + 4 * qx, y0 / 3 + 4 * qy)
  pdf_wxy(x1 / 3 + 4 * qx, y1 / 3 + 4 * qy)
  pdf_wi(x1, 1)
  pdf_wc(32)
  pdf_wi(y1, 1)
  pdf_wl(PDF_W_C)
endfn

; one outline: the points s to e of the letter the typeface engine has just read
fn pdf_contour s:i64 e:i64
  px = static TTPX
  py = static TTPY
  pf = static TTPF
  n = e - s + 1
  if n < 2
    ret
  end
  ox = pdf_g(PDF_PENX) * 6
  j0 = 0
  sx = 0
  sy = 0
  if pf[s] & 1 != 0
    sx = px.u64[s] * 6
    sy = py.u64[s] * 6
    j0 = 1
  else
    if pf[e] & 1 != 0
      sx = px.u64[e] * 6
      sy = py.u64[e] * 6
    else
      sx = (px.u64[s] + px.u64[e]) * 3
      sy = (py.u64[s] + py.u64[e]) * 3
    end
  end
  pdf_wi(sx + ox, 1)
  pdf_wc(32)
  pdf_wi(sy, 1)
  pdf_wl(PDF_W_M)
  cx = sx
  cy = sy
  pend = 0
  q = 0
  for k 0 n
    i = s + (j0 + k) % n
    x = px.u64[i]
    y = py.u64[i]
    if pf[i] & 1 != 0
      if pend != 0
        pdf_quad(cx + ox, cy, q, x * 6 + ox, y * 6)
      else
        pdf_wi(x * 6 + ox, 1)
        pdf_wc(32)
        pdf_wi(y * 6, 1)
        pdf_wl(PDF_W_L)
      end
      cx = x * 6
      cy = y * 6
      pend = 0
    else
      if pend != 0
        mx = (sar(q, 32) - ox / 6 + x) * 3
        my = (sar(q << 32, 32) + y) * 3
        pdf_quad(cx + ox, cy, q, mx + ox, my)
        cx = mx
        cy = my
      end
      q = ((x + ox / 6) << 32) | (y & 0xffffffff)
      pend = 1
    end
  end
  if pend != 0
    pdf_quad(cx + ox, cy, q, sx + ox, sy)
  end
  pdf_wl(PDF_W_H)
endfn

; what draws the name: written at PDF_WP on
fn pdf_sign_ink
  sn = static PDF_SN
  pe = static TTPE
  fu = pdf_g(PDF_SGF)
  f = fu & 255
  up = tt_f(f, TT_F_UPEM)
  pdf_wl(PDF_W_INK)
  ; the place: counted from the lower left of the paper, as the format does
  pg = pdf_g(PDF_SGP)
  x = pdf_g(PDF_SGX) + pdf_box(pg, 0)
  y = pdf_box(pg, 3) - pdf_g(PDF_SGY)
  sc = (PDF_SGSIZE << 16) / (6 * up)
  pdf_wfix(sc)
  pdf_wl(PDF_W_ZERO)
  pdf_wfix(sc)
  pdf_wc(32)
  pdf_wfix(x)
  pdf_wc(32)
  pdf_wfix(y)
  pdf_wl(PDF_W_CM)
  n = pdf_g(PDF_SNN)
  pdf_s(PDF_PENX, 0)
  for i 0 n
    g = tt_glyph_of(f, sn[i])
    tt_xs(TT_X_NP, 0)
    tt_xs(TT_X_NC, 0)
    if tt_outline(f, g, 0) != 0
      np = tt_x(TT_X_NP)
      nc = tt_x(TT_X_NC)
      s = 0
      for c 0 nc
        e = pe.u64[c]
        if e < np
          pdf_contour(s, e)
        end
        s = e + 1
      end
      if nc > 0
        pdf_wl(PDF_W_F)
      end
    end
    pdf_s(PDF_PENX, pdf_g(PDF_PENX) + tt_gadv(f, g))
  end
  pdf_wl(PDF_W_QQ)
endfn

; ---------------------------------------------------------------- the page and the table, written anew
; 1 for the keys of a dictionary that are not copied: mode 0 a page (its Contents), 1 the end of the file
fn pdf_dropped k:i64 mode:i64 -> i64
  if mode == 0
    if k == PDF_N_CONTENTS
      ret 1
    end
    ret 0
  end
  if k == PDF_N_SIZE
    ret 1
  end
  if k == PDF_N_PREV
    ret 1
  end
  if k == PDF_N_XREFSTM
    ret 1
  end
  if k == PDF_N_TYPE
    ret 1
  end
  if k == PDF_N_W
    ret 1
  end
  if k == PDF_N_INDEX
    ret 1
  end
  if k == PDF_N_LENGTH
    ret 1
  end
  if k == PDF_N_FILTER
    ret 1
  end
  if k == PDF_N_DECODEPARMS
    ret 1
  end
  ret 0
endfn

; copy what the dictionary at cur holds, as it is written, but for the keys pdf_dropped names
fn pdf_copy_dict cur:i64 mode:i64
  back = pdf_g(PDF_LC)
  sp = pdf_g(PDF_SP)
  pdf_s(PDF_LC, cur)
  if pdf_tok() == 4
    loop
      from = pdf_g(PDF_LC)
      t = pdf_tok()
      if t != 2
        break
      end
      k = pdf_g(PDF_TV)
      t = pdf_tok2()
      pdf_skipv(t)
      to = pdf_g(PDF_LC)
      if pdf_dropped(k, mode) == 0
        pdf_wc(10)
        ; the space in front of the key is not wanted
        while from < to
          if pdf_space(pdf_b(from)) == 0
            break
          end
          from += 1
        end
        while from < to
          pdf_wc(pdf_b(from))
          from += 1
        end
      end
      pdf_s(PDF_SP, sp)
    end
  end
  pdf_s(PDF_LC, back)
  pdf_s(PDF_SP, sp)
endfn

fn pdf_wref n:i64
  pdf_wc(32)
  pdf_wi(n, 1)
  pdf_wl(PDF_W_REF)
endfn

; a line of a table written as text
fn pdf_wentry off:i64
  pdf_wi(off, 10)
  pdf_wl(PDF_W_ENT)
endfn

; a line of a table kept in a stream: kind 1, where, 0
fn pdf_wentry_bin off:i64
  pdf_wc(1)
  pdf_wc((off >> 24) & 255)
  pdf_wc((off >> 16) & 255)
  pdf_wc((off >> 8) & 255)
  pdf_wc(off & 255)
  pdf_wc(0)
  pdf_wc(0)
endfn

; add the signature behind the end of the file in PDF_F. Returns the file's new length, or 0 when this file cannot take one
fn pdf_sign_write -> i64
  f = static PDF_F
  s = static PDF_S
  n = pdf_g(PDF_FLEN)
  trail = pdf_g(PDF_TRAIL)
  if trail == 0
    ret 0
  end
  size = pdf_dint(trail, PDF_N_SIZE, 0)
  if size <= 0
    ret 0
  end
  if size > 65000
    ret 0
  end
  pg = pdf_g(PDF_SGP)
  page = pdf_pg(pg, 0)
  pnum = pdf_pg(pg, 3)
  if pnum == 0
    ret 0
  end
  ; the drawing first, written far behind and then moved, since its length has to stand in front of it
  pdf_s(PDF_WP, n + 4096)
  pdf_sign_ink()
  inkn = pdf_g(PDF_WP) - (n + 4096)
  if inkn > PDF_SMAX
    ret 0
  end
  if pdf_g(PDF_WP) > 4000000
    ret 0
  end
  for i 0 inkn
    s[i] = f[n + 4096 + i]
  end
  pdf_s(PDF_WP, n)
  pdf_wc(10)
  ; A: what keeps the page's own drawing from reaching ours
  oa = pdf_g(PDF_WP)
  pdf_wi(size, 1)
  pdf_wl(PDF_W_OBJLEN)
  pdf_wi(2, 1)
  pdf_wl(PDF_W_STRM)
  pdf_wl(PDF_W_Q)
  pdf_wl(PDF_W_ENDS)
  ; B: the name
  ob = pdf_g(PDF_WP)
  pdf_wi(size + 1, 1)
  pdf_wl(PDF_W_OBJLEN)
  pdf_wi(inkn, 1)
  pdf_wl(PDF_W_STRM)
  for i 0 inkn
    pdf_wc(s[i])
  end
  pdf_wl(PDF_W_ENDS)
  ; the page again, drawing A, then what it drew before, then B
  op = pdf_g(PDF_WP)
  pdf_wi(pnum, 1)
  pdf_wl(PDF_W_OBJD)
  pdf_copy_dict(page, 0)
  pdf_wl(PDF_W_CONT)
  pdf_wref(size)
  at = pdf_dget(page, PDF_N_CONTENTS)
  if at != 0
    back = pdf_g(PDF_LC)
    pdf_s(PDF_LC, pdf_res(at))
    if pdf_tok() == 6
      loop
        if pdf_tok2() != 9
          break
        end
        pdf_wref(pdf_g(PDF_TV))
      end
    else
      r = pdf_refnum(at)
      if r != 0
        pdf_wref(r)
      end
    end
    pdf_s(PDF_LC, back)
  end
  pdf_wref(size + 1)
  pdf_wl(PDF_W_ENDP)
  ; the table of what is new, in the way the file kept its own
  ox = pdf_g(PDF_WP)
  if pdf_g(PDF_XSTM) != 0
    pdf_wi(size + 2, 1)
    pdf_wl(PDF_W_OBJD)
    pdf_copy_dict(trail, 1)
    pdf_wl(PDF_W_XS)
    pdf_wi(pnum, 1)
    pdf_wc(32)
    pdf_wi(1, 1)
    pdf_wc(32)
    pdf_wi(size, 1)
    pdf_wc(32)
    pdf_wi(3, 1)
    pdf_wl(PDF_W_XLEN)
    pdf_wl(PDF_W_SIZE)
    pdf_wi(size + 3, 1)
    pdf_wl(PDF_W_PREV)
    pdf_wi(pdf_g(PDF_START0), 1)
    pdf_wl(PDF_W_STRM)
    pdf_wentry_bin(op)
    pdf_wentry_bin(oa)
    pdf_wentry_bin(ob)
    pdf_wentry_bin(ox)
    pdf_wl(PDF_W_ENDS)
    pdf_wl(PDF_W_SX)
  else
    pdf_wl(PDF_W_XREF)
    pdf_wl(PDF_W_FREE)
    pdf_wi(pnum, 1)
    pdf_wl(PDF_W_ONE)
    pdf_wentry(op)
    pdf_wi(size, 1)
    pdf_wl(PDF_W_TWO)
    pdf_wentry(oa)
    pdf_wentry(ob)
    pdf_wl(PDF_W_TRAIL)
    pdf_copy_dict(trail, 1)
    pdf_wl(PDF_W_SIZE)
    pdf_wi(size + 2, 1)
    pdf_wl(PDF_W_PREV)
    pdf_wi(pdf_g(PDF_START0), 1)
    pdf_wl(PDF_W_DEND)
    pdf_wl(PDF_W_SX)
  end
  pdf_wi(ox, 1)
  pdf_wl(PDF_W_EOF)
  if pdf_g(PDF_WP) > 4190000
    ret 0
  end
  ret pdf_g(PDF_WP)
endfn
