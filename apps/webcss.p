; apps/webcss.p: style sheets, and from them how every element looks. The second part of the page engine (after apps/webdom.p).
; A sheet is read once into three tables:
;   WRL   one entry for every selector: its parts, how much it weighs, and its declarations (6 words)
;   WSL   the parts of the selectors, 16 words each (SP_ below), left to right; a selector is tried from its last part
;   WDC   the declarations, 2 words each: which property (P_, and 1 << 16 when marked important) and its value
; Then ws_all gives every element 64 words in WST (S_ below): what it took from its parent, changed by every rule that fits
; it, in the order of the sheets, the heavier rule winning, then by what the element says itself (style="").
; Read: type, class, id and attribute selectors, descendants, children and siblings, :first-child, :last-child, :link, :root,
; @media by the window's width. Left out, and said so in docs/BROWSER.md: var(), calc(), :hover and the other states, ::before
; and ::after, floats, positions, grids, animations, pictures as backgrounds. What is not understood is skipped, not guessed.
const WMAXR 12000
const WMAXP 30000
const WMAXD 60000
static WRL 576000
static WSL 3840000
static WDC 960000
static WST 15360000
static WPV 1024
static WPS 1024
; a number read by cv_num: where it ended, and whether a '%' followed
static WNUM 16
; the page's own names for values (--name: value): the name's number, which sheet, and where the value stands in it
const WMAXV 4096
static WVAR 131072
; a value with its var(--name) parts filled in, and a second one for names that stand for names
const WVB_MAX 4096
static WVB 4096
static WVC 4096
const G_VARN 47
const G_VARPASS 48
; parts of a selector
const SP_COMB 0
const SP_TAG 1
const SP_ID 2
const SP_C1 3
const SP_PS 6
const SP_AN 7
const SP_AV 8
; which child: how many apart + 1000, the first + 1000 << 16, 1 << 32 when only elements of its kind count, 1 << 33 from the end
const SP_NTH 9
; how the attribute is compared: 0 there or the same, else the sign before the '='; and a second attribute
const SP_AO 10
const SP_BN 11
const SP_BV 12
const SP_BO 13
; :not( ) and :is( ): the first of a chain of parts (SP_COMB: the next one), from the end of WSL down
const SP_NOT 14
const SP_IS 15
; properties as the declarations name them
const P_DISP 0
const P_COLOR 1
const P_BG 2
const P_FS 3
const P_BOLD 4
const P_ITALIC 5
const P_DECO 6
const P_ALIGN 7
const P_WS 8
const P_LST 9
const P_LH 10
const P_TT 11
const P_VIS 12
const P_MONO 13
const P_MT 14
const P_MR 15
const P_MB 16
const P_ML 17
const P_PT 18
const P_PR 19
const P_PB 20
const P_PL 21
const P_BT 22
const P_BR 23
const P_BB 24
const P_BL 25
const P_BCOL 26
const P_W 27
const P_H 28
const P_MAXW 29
const P_MINW 30
const P_RAD 31
const P_FLOAT 32
const P_POS 33
const P_BOXS 34
const P_FDIR 35
const P_FWRAP 36
const P_BCOLL 37
const P_BSPACE 38
; and more of them, with their numbers from 40 on, in tools/genweb.py; apps/webmore.p reads those
; the style of an element
const S_DISP 0
const S_COLOR 1
const S_BG 2
const S_FS 3
const S_FL 4
const S_ALIGN 5
const S_WS 6
const S_LST 7
const S_LH 8
const S_TT 9
const S_MT 10
const S_MR 11
const S_MB 12
const S_ML 13
const S_PT 14
const S_PR 15
const S_PB 16
const S_PL 17
const S_BT 18
const S_BR 19
const S_BB 20
const S_BL 21
const S_BCOL 22
const S_W 23
const S_H 24
const S_MAXW 25
const S_MINW 26
const S_RAD 27
const S_FONT 28
const S_MISC 29
const S_SPACE 30
; how a box stands among others (apps/webmore.p fills these in): what it takes of the room that is left or missing (thousandths),
; its size along the row, where things go in it (A_), its turn, the gaps
const S_GROW 31
const S_SHRINK 32
const S_BASIS 33
const S_JUST 34
const S_AI 35
const S_AS 36
const S_AC 37
const S_ORDER 38
const S_GAPR 39
const S_GAPC 40
; taken out of the page or moved: S_POS 0 in its place, 1 relative, 2 absolute, 3 fixed, 4 sticky; the four sides; what lies on top
const S_TOP 41
const S_RIGHT 42
const S_BOTTOM 43
const S_LEFT 44
const S_Z 45
const S_OVER 46
const S_CLEAR 47
const S_MINH 48
const S_MAXH 49
; a grid: its columns and rows and the names of its parts (rows of WGT), where a part of it stands
const S_GTC 50
const S_GTR 51
const S_GTA 52
const S_GCOL 53
const S_GLINE 54
const S_GAREA 55
const S_GAR 56
const S_JI 57
const S_JS 58
const S_ASPECT 59
const S_POS 60
const S_FLOAT 61
const S_TRX 62
const S_TRY 63
; what lies behind the box: rows of WBX + 1 with the texts of background-image, -size, -position, -repeat. How an <svg> is drawn: a colour
; with 1 << 32, 2 << 32 for none, 3 << 32 for the text's colour, 0 when nothing is said; the width of its lines in thousandths
const S_BGI 64
const S_BGS 65
const S_BGP 66
const S_BGR 67
const S_FILL 68
const S_STROKE 69
const S_STROKEW 70
; how much of what lies under it shows through, with that of the elements around it: thousandths
const S_CLEARLY 71
; S_FL
const SF_BOLD 1
const SF_ITALIC 2
const SF_UNDER 4
const SF_STRIKE 8
const SF_MONO 16
const SF_HIDDEN 32
; S_MISC
const SM_BBOX 1
const SM_COLUMN 2
const SM_WRAP 4
const SM_COLLAPSE 8
; the row or the column runs backwards; holds its floats; the way across the line: 64 middle, 128 top; the parts of a grid fill
; columns first
const SM_BACK 16
const SM_CFIX 32
const SM_MID 64
const SM_TOP 128
const SM_GCOLS 256
const D_NONE 0
const D_BLOCK 1
const D_INLINE 2
const D_IBLOCK 3
const D_LI 4
const D_TABLE 5
const D_TR 6
const D_TD 7
const D_TRG 8
const D_FLEX 9
const D_GRID 10
const D_IFLEX 11
const D_IGRID 12
const D_ROOT 13
; a length as a declaration holds it: thousandths * 16 + unit
const LU_PX 1
const LU_EM 2
const LU_PCT 3
const LU_AUTO 4
const LU_REM 5
const LU_VW 6
const LU_VH 7
const LU_NUM 8
; one that is worked out (calc, min, max, clamp): a row of WCAL
const LU_CALC 9
; a share of what is left in a grid
const LU_FR 10
const W_NONE 0x4000000000000000
; in place of a value: as the element around it has it
const V_UP 0x4000000000000001
; a length in a style: pixels, or WL_PCT + thousandths of a percent, or WL_AUTO
const WL_PCT 0x10000000000
const WL_AUTO 0x20000000000
; a length that is partly a share: WL_CALC + a row of WLC
const WL_CALC 0x18000000000

fn st n:i64 k:i64 -> i64
  t = static WST
  ret t.u64[n * 80 + k]
endfn

fn st_set n:i64 k:i64 v:i64
  t = static WST
  t.u64[n * 80 + k] = v
endfn

; a byte of the sheet being read, 0 past its end
fn cb i:i64 -> i64
  if i u>= wg(G_CEND)
    ret 0
  end
  m = wg(G_CSRC)
  if m == 0
    u = static WUA
    ret u[i]
  end
  if m == 1
    s = static WSRC
    ret s[i]
  end
  if m == 3
    if i u>= WVB_MAX
      ret 0
    end
    v = static WVB
    ret v[i]
  end
  if m == 4
    if i u>= WVB_MAX
      ret 0
    end
    x = static WVC
    ret x[i]
  end
  if m == 5
    if i u>= WBT_MAX
      ret 0
    end
    y = static WBT
    ret y[i]
  end
  if m == 7
    if i u>= WXS_MAX
      ret 0
    end
    e = static WXS
    ret e[i]
  end
  t = static WTX
  ret t[i]
endfn

fn wh_css a:i64 n:i64 lo:i64 -> i64
  h = 0xcbf29ce484222325
  for i 0 n
    c = cb(a + i)
    if lo != 0
      c = w_lower(c)
    end
    h = (h ^ c) * 0x100000001b3
  end
  ret h
endfn

; a name in a selector: "md\:flex" is the class md:flex, "\32 xl" is 2xl
fn wh_id a:i64 n:i64 -> i64
  h = 0xcbf29ce484222325
  e = a + n
  i = a
  while i < e
    c = cb(i)
    i += 1
    if c == 92
      c = cb(i)
      v = 0
      k = 0
      while k < 6
        d = w_lower(cb(i + k))
        x = d - 48
        if d >= 97
          x = d - 87
        end
        if x u> 15
          break
        end
        if x > 9
          if d < 97
            break
          end
        end
        v = v * 16 + x
        k += 1
      end
      i += 1
      if k > 0
        i += k - 1
        c = v
        if cb(i) == 32
          i += 1
        end
      end
    end
    h = (h ^ c) * 0x100000001b3
  end
  ret h
endfn

; past blanks and comments
fn cs_ws i:i64 z:i64 -> i64
  while i < z
    c = cb(i)
    if w_space(c) != 0
      i += 1
      cont
    end
    if c == 47
      if cb(i + 1) == 42
        i += 2
        while i < z
          if cb(i) == 42
            if cb(i + 1) == 47
              break
            end
          end
          i += 1
        end
        i += 2
        cont
      end
    end
    break
  end
  if i > z
    i = z
  end
  ret i
endfn

; 1 for a byte a name may hold
fn cs_namec c:i64 -> i64
  if w_alnum(c) != 0
    ret 1
  end
  if c == 45
    ret 1
  end
  if c == 95
    ret 1
  end
  if c >= 128
    ret 1
  end
  ret 0
endfn

fn cs_ident i:i64 z:i64 -> i64
  while i < z
    c = cb(i)
    if c == 92
      i += 2
      cont
    end
    if cs_namec(c) == 0
      break
    end
    i += 1
  end
  if i > z
    i = z
  end
  ret i
endfn

; past a quoted text that starts at i
fn cs_quote i:i64 z:i64 -> i64
  q = cb(i)
  i += 1
  while i < z
    c = cb(i)
    if c == 92
      i += 2
      cont
    end
    if c == q
      ret i + 1
    end
    i += 1
  end
  ret z
endfn

; the brace that closes the one at i, or z
fn cs_block_end i:i64 z:i64 -> i64
  d = 0
  while i < z
    c = cb(i)
    q = 0
    if c == 34
      q = 1
    end
    if c == 39
      q = 1
    end
    if q != 0
      i = cs_quote(i, z)
      cont
    end
    if c == 123
      d += 1
    end
    if c == 125
      d -= 1
      if d <= 0
        ret i
      end
    end
    i += 1
  end
  ret z
endfn

; the end of the value that starts at i: the next ';' outside brackets and quotes, or z
fn cs_value_end i:i64 z:i64 -> i64
  d = 0
  while i < z
    c = cb(i)
    q = 0
    if c == 34
      q = 1
    end
    if c == 39
      q = 1
    end
    if q != 0
      i = cs_quote(i, z)
      cont
    end
    if c == 40
      d += 1
    end
    if c == 41
      d -= 1
    end
    if c == 59
      if d <= 0
        ret i
      end
    end
    i += 1
  end
  ret z
endfn

; past blanks, commas and slashes between the words of a value
fn cv_sep i:i64 z:i64 -> i64
  while i < z
    c = cb(i)
    ok = w_space(c)
    if c == 44
      ok = 1
    end
    if c == 47
      ok = 1
    end
    if ok == 0
      break
    end
    i += 1
  end
  ret i
endfn

; the end of the word of a value that starts at i (brackets and quotes stay whole); always past i
fn cv_tok i:i64 z:i64 -> i64
  d = 0
  a = i
  while i < z
    c = cb(i)
    q = 0
    if c == 34
      q = 1
    end
    if c == 39
      q = 1
    end
    if q != 0
      i = cs_quote(i, z)
      cont
    end
    if c == 40
      d += 1
    end
    if c == 41
      d -= 1
    end
    if d <= 0
      stop = w_space(c)
      if c == 44
        stop = 1
      end
      if c == 47
        stop = 1
      end
      if stop != 0
        break
      end
    end
    i += 1
  end
  if i == a
    i = a + 1
  end
  if i > z
    i = z
  end
  ret i
endfn

; ---------------------------------------------------------------- values
; a number at i, in thousandths; WNUM says where it ended (at i when there was none) and whether '%' followed
; a number by itself, or worked out from some: calc(-10), calc(10 * -1). W_NONE when [a, z) is none
fn cv_plain a:i64 z:i64 -> i64
  e = cs_ident(a, z)
  if e > a
    if cb(e) == 40
      if wh_css(a, e - a, 1) != KW_CALC
        ret W_NONE
      end
      i = cs_ws(e + 1, z)
      v = 0
      op = 43
      loop
        if cb(i) == 40
          i = cs_ws(i + 1, z)
        end
        m = cv_num(i, z)
        j = cv_numend()
        if j == i
          ret W_NONE
        end
        if op == 43
          v += m
        end
        if op == 45
          v -= m
        end
        if op == 42
          v = v * m / 1000
        end
        if op == 47
          if m == 0
            ret W_NONE
          end
          v = v * 1000 / m
        end
        i = cs_ws(j, z)
        while cb(i) == 41
          i = cs_ws(i + 1, z)
        end
        if i >= z
          ret v
        end
        op = cb(i)
        i = cs_ws(i + 1, z)
      end
    end
  end
  m = cv_num(a, z)
  if cv_numend() > a
    if cv_numpct() != 0
      ret m / 100
    end
    ret m
  end
  ret W_NONE
endfn

fn cv_num i:i64 z:i64 -> i64
  w = static WNUM
  a = i
  neg = 0
  c = cb(i)
  if c == 45
    neg = 1
    i += 1
  end
  if c == 43
    i += 1
  end
  v = 0
  nd = 0
  while i < z
    c = cb(i) - 48
    if c u> 9
      break
    end
    if v < 10000000
      v = v * 10 + c
    end
    i += 1
    nd += 1
  end
  m = v * 1000
  if cb(i) == 46
    i += 1
    sc = 100
    while i < z
      c = cb(i) - 48
      if c u> 9
        break
      end
      m += c * sc
      sc = sc / 10
      i += 1
      nd += 1
    end
  end
  if nd == 0
    w.u64[0] = a
    w.u64[1] = 0
    ret 0
  end
  p = 0
  if cb(i) == 37
    if i < z
      p = 1
      i += 1
    end
  end
  w.u64[0] = i
  w.u64[1] = p
  if neg != 0
    m = 0 - m
  end
  ret m
endfn

fn cv_numend -> i64
  w = static WNUM
  ret w.u64[0]
endfn

fn cv_numpct -> i64
  w = static WNUM
  ret w.u64[1]
endfn

; a length in [a, z): thousandths * 16 + unit, or W_NONE
fn cv_len a:i64 z:i64 -> i64
  if cb(z - 1) == 41
    ret cv_calc(a, z)
  end
  m = cv_num(a, z)
  i = cv_numend()
  if i == a
    if wh_css(a, z - a, 1) == KW_AUTO
      ret LU_AUTO
    end
    ret W_NONE
  end
  if cv_numpct() != 0
    if i != z
      ret W_NONE
    end
    ret m * 16 + LU_PCT
  end
  if i == z
    if m == 0
      ret LU_PX
    end
    ret m * 16 + LU_NUM
  end
  u = wh_css(i, z - i, 1)
  if u == KW_PX
    ret m * 16 + LU_PX
  end
  if u == KW_EM
    ret m * 16 + LU_EM
  end
  if u == KW_REM
    ret m * 16 + LU_REM
  end
  if u == KW_PT
    ret (m * 4 / 3) * 16 + LU_PX
  end
  if u == KW_VW
    ret m * 16 + LU_VW
  end
  if u == KW_VH
    ret m * 16 + LU_VH
  end
  if u == KW_VMIN
    ret m * 16 + LU_VW
  end
  if u == KW_VMAX
    ret m * 16 + LU_VW
  end
  if u == KW_EX
    ret (m / 2) * 16 + LU_EM
  end
  if u == KW_CH
    ret (m / 2) * 16 + LU_EM
  end
  if u == KW_PC
    ret (m * 16) * 16 + LU_PX
  end
  if u == KW_IN
    ret (m * 96) * 16 + LU_PX
  end
  if u == KW_CM
    ret (m * 378 / 10) * 16 + LU_PX
  end
  if u == KW_MM
    ret (m * 378 / 100) * 16 + LU_PX
  end
  ret W_NONE
endfn

; a colour that lets what is behind it through: al thousandths of it cover. In the bits above the colour: how much shows through,
; of 256; nothing above an opaque colour. -1 when nothing of it is left
fn cv_alpha rgb:i64 al:i64 -> i64
  if al <= 0
    ret -1
  end
  if al >= 1000
    ret rgb
  end
  t = 256 - al * 256 / 1000
  if t < 1
    ret rgb
  end
  if t > 255
    t = 255
  end
  ret rgb | (t << 24)
endfn

; n hexadecimal digits at a as a colour (3, 4, 6 or 8 of them), -2 when they are not
fn cv_hex a:i64 n:i64 -> i64
  v = 0
  for i 0 n
    d = w_hexv(cb(a + i))
    if d < 0
      ret -2
    end
    v = (v << 4) | d
  end
  al = 255
  if n == 4
    al = (v & 15) * 17
    v = v >> 4
    n = 3
  end
  if n == 8
    al = v & 255
    v = v >> 8
    n = 6
  end
  if n == 3
    r = (v >> 8) & 15
    g = (v >> 4) & 15
    b = v & 15
    v = (r * 17 << 16) | (g * 17 << 8) | (b * 17)
    n = 6
  end
  if n == 6
    ret cv_alpha(v, al * 1000 / 255)
  end
  ret -2
endfn

fn cv_byte m:i64 pct:i64 -> i64
  v = m / 1000
  if pct != 0
    v = m * 255 / 100000
  end
  if v < 0
    v = 0
  end
  if v > 255
    v = 255
  end
  ret v
endfn

; hue in degrees, the other two in thousandths of a percent
fn cv_hsl hd:i64 s:i64 l:i64 -> i64
  hd = hd % 360
  if hd < 0
    hd += 360
  end
  s = s / 100
  l = l / 100
  if s > 1000
    s = 1000
  end
  if l > 1000
    l = 1000
  end
  t = 2 * l - 1000
  if t < 0
    t = 0 - t
  end
  c = (1000 - t) * s / 1000
  u = (hd * 1000 / 60) % 2000 - 1000
  if u < 0
    u = 0 - u
  end
  x = c * (1000 - u) / 1000
  m = l - c / 2
  k = hd / 60
  r = 0
  g = 0
  b = 0
  if k == 0
    r = c
    g = x
  end
  if k == 1
    r = x
    g = c
  end
  if k == 2
    g = c
    b = x
  end
  if k == 3
    g = x
    b = c
  end
  if k == 4
    r = x
    b = c
  end
  if k == 5
    r = c
    b = x
  end
  r = cv_byte((r + m) * 255 + 500, 0)
  g = cv_byte((g + m) * 255 + 500, 0)
  b = cv_byte((b + m) * 255 + 500, 0)
  ret (r << 16) | (g << 8) | b
endfn

; a colour in [a, z): 0xRRGGBB, -1 for none at all, -2 when it is no colour
fn cv_color a:i64 z:i64 -> i64
  if z <= a
    ret -2
  end
  if cb(a) == 35
    ret cv_hex(a + 1, z - a - 1)
  end
  e = cs_ident(a, z)
  if e == z
    hh = wh_css(a, z - a, 1)
    if hh == KW_TRANSPARENT
      ret -1
    end
    t = static WCOL
    for i 0 WCOL_N
      if t.u64[i * 2] == hh
        ret t.u64[i * 2 + 1]
      end
    end
    ret -2
  end
  if cb(e) != 40
    ret -2
  end
  f = wh_css(a, e - a, 1)
  hsl = 0
  ok = 0
  if f == KW_RGB
    ok = 1
  end
  if f == KW_RGBA
    ok = 1
  end
  if f == KW_HSL
    ok = 1
    hsl = 1
  end
  if f == KW_HSLA
    ok = 1
    hsl = 1
  end
  if ok == 0
    ret -2
  end
  i = e + 1
  v0 = 0
  v1 = 0
  v2 = 0
  al = 1000
  for k 0 4
    i = cv_sep(i, z)
    m = cv_num(i, z)
    j = cv_numend()
    if j == i
      if k < 3
        ret -2
      end
      break
    end
    p = cv_numpct()
    i = cs_ident(j, z)
    if k == 3
      al = m
      if p != 0
        al = m / 100
      end
    else
      if hsl == 0
        m = cv_byte(m, p)
      end
      if k == 0
        v0 = m
      end
      if k == 1
        v1 = m
      end
      if k == 2
        v2 = m
      end
    end
  end
  if hsl != 0
    ret cv_alpha(cv_hsl(v0 / 1000, v1, v2), al)
  end
  ret cv_alpha((v0 << 16) | (v1 << 8) | v2, al)
endfn

; ---------------------------------------------------------------- texts that are read when they are needed
; WBX: a row of 4 words for each: its number (of the letters and the sheet), where it is in WBT, how long, where its sheet begins in WXS (-1:
; the page itself). A new page starts with none
const WBT_MAX 262144
const WBX_N 1024
static WBT 262144
static WBX 32768
const G_BXN 59
const G_BTN 60
; how deep css_unfold is in itself: it writes at the end of WBT
const G_UNF 62
fn bx_text a:i64 z:i64 -> i64
  h = wh_css(a, z - a, 0)
  from = -1
  if wg(G_CSRC) == 7
    x = static WXR
    k = wg(G_XSN)
    for i 0 k
      if a >= x.u64[i * 2]
        if a < x.u64[i * 2 + 1]
          from = x.u64[i * 2]
        end
      end
    end
  end
  h = (h ^ from) * 0x100000001b3
  t = static WBX
  n = wg(G_BXN)
  for i 0 n
    if t.u64[i * 4] == h
      ret i + 1
    end
  end
  m = z - a
  at = wg(G_BTN)
  if n >= WBX_N
    ret 0
  end
  if at + m > WBT_MAX - 8192
    ret 0
  end
  y = static WBT
  for i 0 m
    y[at + i] = cb(a + i)
  end
  t.u64[n * 4] = h
  t.u64[n * 4 + 1] = at
  t.u64[n * 4 + 2] = m
  t.u64[n * 4 + 3] = from
  wg_set(G_BXN, n + 1)
  wg_set(G_BTN, at + m)
  ret n + 1
endfn

; 1 when [a, z) names a file or a gradient
fn bx_pic a:i64 z:i64 -> i64
  while a < z
    if cb(a) == 40
      h = 0
      e = a
      while a > 0
        if w_alnum(cb(a - 1)) == 0
          if cb(a - 1) != 45
            break
          end
        end
        a -= 1
      end
      c = w_lower(cb(e - 1))
      if e - a == 3
        if c == 108
          ret 1
        end
      end
      if e - a >= 14
        if c == 116
          ret 1
        end
      end
      a = e
    end
    a += 1
  end
  ret 0
endfn

; the paint of a drawing, as S_FILL keeps it
fn cv_ink a:i64 z:i64 -> i64
  h = wh_css(a, z - a, 1)
  if h == KW_NONE
    ret 2 << 32
  end
  if h == KW_CURRENTCOLOR
    ret 3 << 32
  end
  c = cv_color(a, z)
  if c == -1
    ret 2 << 32
  end
  if c == -2
    ret 0
  end
  ret (1 << 32) | (c & 0xffffff)
endfn

; ---------------------------------------------------------------- declarations
fn cd_put p:i64 v:i64
  n = wg(G_DCN)
  if n >= WMAXD
    ret
  end
  d = static WDC
  d.u64[n * 2] = p | (wg(G_IMP) << 16)
  d.u64[n * 2 + 1] = v
  wg_set(G_DCN, n + 1)
endfn

; the property a name with one length stands for, -1 for another kind
fn cd_lenprop h:i64 -> i64
  r = -1
  if h == CP_WIDTH
    r = P_W
  end
  if h == CP_HEIGHT
    r = P_H
  end
  if h == CP_MAX_WIDTH
    r = P_MAXW
  end
  if h == CP_MIN_WIDTH
    r = P_MINW
  end
  if h == CP_MARGIN_TOP
    r = P_MT
  end
  if h == CP_MARGIN_RIGHT
    r = P_MR
  end
  if h == CP_MARGIN_BOTTOM
    r = P_MB
  end
  if h == CP_MARGIN_LEFT
    r = P_ML
  end
  if h == CP_PADDING_TOP
    r = P_PT
  end
  if h == CP_PADDING_RIGHT
    r = P_PR
  end
  if h == CP_PADDING_BOTTOM
    r = P_PB
  end
  if h == CP_PADDING_LEFT
    r = P_PL
  end
  if h == CP_BORDER_TOP_WIDTH
    r = P_BT
  end
  if h == CP_BORDER_RIGHT_WIDTH
    r = P_BR
  end
  if h == CP_BORDER_BOTTOM_WIDTH
    r = P_BB
  end
  if h == CP_BORDER_LEFT_WIDTH
    r = P_BL
  end
  if h == CP_BORDER_RADIUS
    r = P_RAD
  end
  if h == CP_BORDER_SPACING
    r = P_BSPACE
  end
  if h == CP_LINE_HEIGHT
    r = P_LH
  end
  ret r
endfn

; a border's width: a length, or one of three words
fn cv_bwidth a:i64 z:i64 -> i64
  v = cv_len(a, z)
  if v != W_NONE
    if v & 15 == LU_AUTO
      ret W_NONE
    end
    ret v
  end
  hh = wh_css(a, z - a, 1)
  if hh == KW_THIN
    ret 1000 * 16 + LU_PX
  end
  if hh == KW_MEDIUM
    ret 3000 * 16 + LU_PX
  end
  if hh == KW_THICK
    ret 5000 * 16 + LU_PX
  end
  ret W_NONE
endfn

; 1 for a word that names how a border's line is drawn, 2 for the two that say it is not drawn, 0 for another word
fn cv_bstyle hh:i64 -> i64
  r = 0
  if hh == KW_NONE
    r = 2
  end
  if hh == KW_HIDDEN
    r = 2
  end
  if hh == KW_SOLID
    r = 1
  end
  if hh == KW_DASHED
    r = 1
  end
  if hh == KW_DOTTED
    r = 1
  end
  if hh == KW_DOUBLE
    r = 1
  end
  if hh == KW_GROOVE
    r = 1
  end
  if hh == KW_RIDGE
    r = 1
  end
  if hh == KW_INSET
    r = 1
  end
  if hh == KW_OUTSET
    r = 1
  end
  ret r
endfn

; up to four lengths for the four sides, first property p (top, right, bottom, left follow each other)
fn cd_sides p:i64 a:i64 z:i64 border:i64
  v0 = W_NONE
  v1 = W_NONE
  v2 = W_NONE
  v3 = W_NONE
  n = 0
  i = a
  loop
    i = cv_sep(i, z)
    if i >= z
      break
    end
    e = cv_tok(i, z)
    v = W_NONE
    if border != 0
      v = cv_bwidth(i, e)
    else
      v = cv_len(i, e)
    end
    if v == W_NONE
      ret
    end
    if n == 0
      v0 = v
    end
    if n == 1
      v1 = v
    end
    if n == 2
      v2 = v
    end
    if n == 3
      v3 = v
    end
    n += 1
    i = e
  end
  if n == 0
    ret
  end
  if n == 1
    v1 = v0
  end
  if n < 3
    v2 = v0
  end
  if n < 4
    v3 = v1
  end
  cd_put(p, v0)
  cd_put(p + 1, v1)
  cd_put(p + 2, v2)
  cd_put(p + 3, v3)
endfn

; "1px solid red" for one side (p) or for all four (p < 0)
fn cd_border p:i64 a:i64 z:i64
  wd = W_NONE
  sty = 0
  col = -2
  i = a
  loop
    i = cv_sep(i, z)
    if i >= z
      break
    end
    e = cv_tok(i, z)
    v = cv_bwidth(i, e)
    if v != W_NONE
      wd = v
    else
      s = cv_bstyle(wh_css(i, e - i, 1))
      if s != 0
        sty = s
      else
        c = cd_edge(i, e)
        if c >= 0
          col = c
        end
      end
    end
    i = e
  end
  if sty == 2
    wd = LU_PX
  end
  if wd == W_NONE
    wd = LU_PX
    if sty == 1
      wd = 3000 * 16 + LU_PX
    end
  end
  if p < 0
    cd_put(P_BT, wd)
    cd_put(P_BR, wd)
    cd_put(P_BB, wd)
    cd_put(P_BL, wd)
  else
    cd_put(p, wd)
  end
  if col >= 0
    if p < 0
      cd_put(P_BCOL, col)
    else
      cd_put(P_BC0 + p - P_BT, col)
    end
  end
endfn

fn cd_display hh:i64
  d = -1
  if hh == KW_NONE
    d = D_NONE
  end
  if hh == KW_BLOCK
    d = D_BLOCK
  end
  if hh == KW_FLOW_ROOT
    d = D_ROOT
  end
  if hh == KW_GRID
    d = D_GRID
  end
  if hh == KW_INLINE
    d = D_INLINE
  end
  if hh == KW_CONTENTS
    d = D_INLINE
  end
  if hh == KW_INLINE_BLOCK
    d = D_IBLOCK
  end
  if hh == KW_INLINE_FLEX
    d = D_IFLEX
  end
  if hh == KW_INLINE_GRID
    d = D_IGRID
  end
  if hh == KW_LIST_ITEM
    d = D_LI
  end
  if hh == KW_TABLE
    d = D_TABLE
  end
  if hh == KW_INLINE_TABLE
    d = D_TABLE
  end
  if hh == KW_TABLE_ROW
    d = D_TR
  end
  if hh == KW_TABLE_CELL
    d = D_TD
  end
  if hh == KW_TABLE_ROW_GROUP
    d = D_TRG
  end
  if hh == KW_TABLE_HEADER_GROUP
    d = D_TRG
  end
  if hh == KW_TABLE_FOOTER_GROUP
    d = D_TRG
  end
  if hh == KW_TABLE_CAPTION
    d = D_BLOCK
  end
  if hh == KW_FLEX
    d = D_FLEX
  end
  if d >= 0
    cd_put(P_DISP, d)
  end
endfn

; a font's size as a word
fn cv_fsize a:i64 z:i64 -> i64
  v = cv_len(a, z)
  if v != W_NONE
    u = v & 15
    if u == LU_AUTO
      ret W_NONE
    end
    if u == LU_NUM
      ret W_NONE
    end
    if u == LU_PCT
      ret (sar(v - u, 4) / 100) * 16 + LU_EM
    end
    ret v
  end
  hh = wh_css(a, z - a, 1)
  px = 0
  if hh == KW_XX_SMALL
    px = 9
  end
  if hh == KW_X_SMALL
    px = 10
  end
  if hh == KW_SMALL
    px = 13
  end
  if hh == KW_MEDIUM
    px = 16
  end
  if hh == KW_LARGE
    px = 18
  end
  if hh == KW_X_LARGE
    px = 24
  end
  if hh == KW_XX_LARGE
    px = 32
  end
  if px != 0
    ret px * 16000 + LU_PX
  end
  if hh == KW_SMALLER
    ret 833 * 16 + LU_EM
  end
  if hh == KW_LARGER
    ret 1200 * 16 + LU_EM
  end
  ret W_NONE
endfn

; 1 bold, 0 not, -1 no weight at all
fn cv_weight a:i64 z:i64 -> i64
  hh = wh_css(a, z - a, 1)
  if hh == KW_BOLD
    ret 1
  end
  if hh == KW_BOLDER
    ret 1
  end
  if hh == KW_NORMAL
    ret 0
  end
  if hh == KW_LIGHTER
    ret 0
  end
  m = cv_num(a, z)
  if cv_numend() == z
    if m >= 600000
      ret 1
    end
    if m >= 1000
      ret 0
    end
  end
  ret -1
endfn

; "/ 1.5" after the size in a font: how high its line is, normal without it. Returns where to go on
fn cd_lead i:i64 z:i64 -> i64
  a = i
  while a < z
    if w_space(cb(a)) == 0
      break
    end
    a += 1
  end
  v = LU_AUTO
  if a < z
    if cb(a) == 47
      a += 1
      while a < z
        if w_space(cb(a)) == 0
          break
        end
        a += 1
      end
      i = cv_tok(a, z)
      v = cv_len(a, i)
      if v == W_NONE
        v = LU_AUTO
      end
    end
  end
  cd_put(P_LH, v)
  ret i
endfn

; the words of a value one by one, for the properties that are lists of words
fn cd_words h:i64 a:i64 z:i64
  i = a
  mono = 0
  deco = 0
  seen = 0
  bold = 0
  ital = 0
  loop
    i = cv_sep(i, z)
    if i >= z
      break
    end
    e = cv_tok(i, z)
    hh = wh_css(i, e - i, 1)
    if h == CP_FONT_FAMILY
      if hh == KW_MONOSPACE
        mono = 1
      end
      if hh == KW_COURIER
        mono = 1
      end
    end
    if h == CP_FONT
      if hh == KW_MONOSPACE
        mono = 1
      end
      w = cv_weight(i, e)
      if w == 1
        bold = 1
      end
      if hh == KW_ITALIC
        ital = 1
      end
      if seen == 0
        if w < 0
          v = cv_fsize(i, e)
          if v != W_NONE
            cd_put(P_FS, v)
            seen = 1
            e = cd_lead(e, z)
          end
        end
      end
    end
    if h == CP_BACKGROUND
      c = cv_color(i, e)
      if c != -2
        cd_put(P_BG, c)
        seen = 1
      end
      if hh == KW_NONE
        if seen == 0
          cd_put(P_BG, -1)
        end
      end
    end
    if h == CP_TEXT_DECORATION
      if hh == KW_UNDERLINE
        deco = deco | SF_UNDER
      end
      if hh == KW_LINE_THROUGH
        deco = deco | SF_STRIKE
      end
      if hh == KW_NONE
        seen = 1
      end
      if deco != 0
        seen = 1
      end
    end
    if h == CP_LIST_STYLE
      l = -1
      if hh == KW_NONE
        l = 0
      end
      if hh == KW_DISC
        l = 1
      end
      if hh == KW_CIRCLE
        l = 2
      end
      if hh == KW_SQUARE
        l = 3
      end
      if hh == KW_DECIMAL
        l = 4
      end
      if l >= 0
        cd_put(P_LST, l)
      end
    end
    if h == CP_FLEX_FLOW
      if hh == KW_COLUMN
        cd_put(P_FDIR, 1)
      end
      if hh == KW_COLUMN_REVERSE
        cd_put(P_FDIR, 3)
      end
      if hh == KW_ROW_REVERSE
        cd_put(P_FDIR, 2)
      end
      if hh == KW_ROW
        cd_put(P_FDIR, 0)
      end
      if hh == KW_WRAP
        cd_put(P_FWRAP, 1)
      end
      if hh == KW_NOWRAP
        cd_put(P_FWRAP, 0)
      end
    end
    if h == CP_BORDER_STYLE
      if seen == 0
        seen = 1
        if cv_bstyle(hh) == 2
          cd_put(P_BT, LU_PX)
          cd_put(P_BR, LU_PX)
          cd_put(P_BB, LU_PX)
          cd_put(P_BL, LU_PX)
        end
      end
    end
    i = e
  end
  if h == CP_FONT_FAMILY
    cd_put(P_MONO, mono)
  end
  if h == CP_FONT
    if seen != 0
      cd_put(P_BOLD, bold)
      cd_put(P_ITALIC, ital)
    end
    cd_put(P_MONO, mono)
  end
  if h == CP_TEXT_DECORATION
    if seen != 0
      cd_put(P_DECO, deco)
    end
  end
endfn

; the properties whose value is one word
fn cd_word h:i64 hh:i64
  if h == CP_DISPLAY
    cd_display(hh)
  end
  if h == CP_TEXT_ALIGN
    a = -1
    if hh == KW_LEFT
      a = 0
    end
    if hh == KW_START
      a = 0
    end
    if hh == KW_JUSTIFY
      a = 0
    end
    if hh == KW_CENTER
      a = 1
    end
    if hh == KW_RIGHT
      a = 2
    end
    if hh == KW_END
      a = 2
    end
    if a >= 0
      cd_put(P_ALIGN, a)
    end
  end
  if h == CP_FONT_STYLE
    if hh == KW_ITALIC
      cd_put(P_ITALIC, 1)
    end
    if hh == KW_OBLIQUE
      cd_put(P_ITALIC, 1)
    end
    if hh == KW_NORMAL
      cd_put(P_ITALIC, 0)
    end
  end
  if h == CP_WHITE_SPACE
    if hh == KW_NORMAL
      cd_put(P_WS, 0)
    end
    if hh == KW_PRE_LINE
      cd_put(P_WS, 0)
    end
    if hh == KW_PRE
      cd_put(P_WS, 1)
    end
    if hh == KW_PRE_WRAP
      cd_put(P_WS, 1)
    end
    if hh == KW_NOWRAP
      cd_put(P_WS, 2)
    end
  end
  if h == CP_TEXT_TRANSFORM
    if hh == KW_NONE
      cd_put(P_TT, 0)
    end
    if hh == KW_UPPERCASE
      cd_put(P_TT, 1)
    end
    if hh == KW_LOWERCASE
      cd_put(P_TT, 2)
    end
    if hh == KW_CAPITALIZE
      cd_put(P_TT, 3)
    end
  end
  if h == CP_VISIBILITY
    if hh == KW_VISIBLE
      cd_put(P_VIS, 0)
    end
    if hh == KW_HIDDEN
      cd_put(P_VIS, 1)
    end
    if hh == KW_COLLAPSE
      cd_put(P_VIS, 1)
    end
  end
  if h == CP_FLOAT
    if hh == KW_NONE
      cd_put(P_FLOAT, 0)
    end
    if hh == KW_LEFT
      cd_put(P_FLOAT, 1)
    end
    if hh == KW_RIGHT
      cd_put(P_FLOAT, 2)
    end
  end
  if h == CP_POSITION
    v = -1
    if hh == KW_STATIC
      v = 0
    end
    if hh == KW_RELATIVE
      v = 1
    end
    if hh == KW_ABSOLUTE
      v = 2
    end
    if hh == KW_FIXED
      v = 3
    end
    if hh == KW_STICKY
      v = 4
    end
    if v >= 0
      cd_put(P_POS, v)
    end
  end
  if h == CP_BOX_SIZING
    if hh == KW_BORDER_BOX
      cd_put(P_BOXS, 1)
    end
    if hh == KW_CONTENT_BOX
      cd_put(P_BOXS, 0)
    end
  end
  if h == CP_FLEX_DIRECTION
    if hh == KW_ROW
      cd_put(P_FDIR, 0)
    end
    if hh == KW_ROW_REVERSE
      cd_put(P_FDIR, 2)
    end
    if hh == KW_COLUMN
      cd_put(P_FDIR, 1)
    end
    if hh == KW_COLUMN_REVERSE
      cd_put(P_FDIR, 3)
    end
  end
  if h == CP_FLEX_WRAP
    if hh == KW_NOWRAP
      cd_put(P_FWRAP, 0)
    end
    if hh == KW_WRAP
      cd_put(P_FWRAP, 1)
    end
    if hh == KW_WRAP_REVERSE
      cd_put(P_FWRAP, 1)
    end
  end
  if h == CP_BORDER_COLLAPSE
    if hh == KW_COLLAPSE
      cd_put(P_BCOLL, 1)
    end
    if hh == KW_SEPARATE
      cd_put(P_BCOLL, 0)
    end
  end
endfn

; one declaration: the property's name as a number, its value in [a, z)
; "inherit" and "unset": what the element would have had without any of its own rules. Only for what is passed down anyway
fn cd_inherit h:i64 hh:i64 -> i64
  ok = 0
  if hh == KW_INHERIT
    ok = 1
  end
  if hh == KW_UNSET
    ok = 1
  end
  if hh == KW_REVERT
    ok = 2
  end
  if hh == KW_REVERT_LAYER
    ok = 2
  end
  if ok == 0
    ret 0
  end
  if ok == 2
    ret 1
  end
  p = -1
  q = -1
  if h == CP_COLOR
    p = P_COLOR
  end
  if h == CP_TEXT_DECORATION
    p = P_DECO
  end
  if h == CP_TEXT_DECORATION_LINE
    p = P_DECO
  end
  if h == CP_FONT_SIZE
    p = P_FS
  end
  if h == CP_FONT_WEIGHT
    p = P_BOLD
  end
  if h == CP_FONT_STYLE
    p = P_ITALIC
  end
  if h == CP_FONT_FAMILY
    p = P_MONO
  end
  if h == CP_LINE_HEIGHT
    p = P_LH
  end
  if h == CP_TEXT_ALIGN
    p = P_ALIGN
  end
  if h == CP_LIST_STYLE
    p = P_LST
  end
  if h == CP_TEXT_TRANSFORM
    p = P_TT
  end
  if h == CP_WHITE_SPACE
    p = P_WS
  end
  if h == CP_FONT
    p = P_FS
    cd_put(P_BOLD, V_UP)
    cd_put(P_ITALIC, V_UP)
    cd_put(P_MONO, V_UP)
    cd_put(P_LH, V_UP)
  end
  if p >= 0
    cd_put(p, V_UP)
  end
  ret 1
endfn

fn css_decl h:i64 a:i64 z:i64
  if cd_inherit(h, wh_css(a, z - a, 1)) != 0
    ret
  end
  if cd_more(h, a, z) != 0
    ret
  end
  if cd_fx(h, a, z) != 0
    ret
  end
  p = cd_lenprop(h)
  if p >= 0
    e = cv_tok(a, z)
    v = W_NONE
    border = 0
    if p >= P_BT
      if p <= P_BL
        border = 1
      end
    end
    if border != 0
      v = cv_bwidth(a, e)
    else
      v = cv_len(a, e)
    end
    if p == P_LH
      if wh_css(a, z - a, 1) == KW_NORMAL
        v = LU_AUTO
      end
    else
      if v & 15 == LU_NUM
        v = W_NONE
      end
    end
    if v != W_NONE
      cd_put(p, v)
    end
    ret
  end
  if h == CP_COLOR
    c = cv_color(a, z)
    if c >= 0
      cd_put(P_COLOR, c)
    end
    ret
  end
  clip = 0
  if h == CP_BACKGROUND_CLIP
    clip = 1
  end
  if h == CP__WEBKIT_BACKGROUND_CLIP
    clip = 1
  end
  if clip != 0
    v = 0
    if wh_css(a, z - a, 1) == KW_TEXT
      v = 1
    end
    cd_put(P_BCLIP, v)
    ret
  end
  bgp = -1
  if h == CP_BACKGROUND_IMAGE
    bgp = P_BGI
  end
  if h == CP_BACKGROUND_SIZE
    bgp = P_BGS
  end
  if h == CP_BACKGROUND_POSITION
    bgp = P_BGP
  end
  if h == CP_BACKGROUND_REPEAT
    bgp = P_BGR
  end
  if bgp >= 0
    v = bx_text(a, z)
    if bgp == P_BGI
      if bx_pic(a, z) == 0
        v = 0
      end
    end
    cd_put(bgp, v)
    ret
  end
  if h == CP_FILL
    cd_put(P_FILL, cv_ink(a, z))
    ret
  end
  if h == CP_STROKE
    cd_put(P_STROKE, cv_ink(a, z))
    ret
  end
  if h == CP_STROKE_WIDTH
    v = cv_len(a, z)
    if v != W_NONE
      if v & 15 != LU_CALC
        cd_put(P_STROKEW, sar(v - (v & 15), 4))
      end
    end
    ret
  end
  if h == CP_BACKGROUND
    v = 0
    if bx_pic(a, z) != 0
      v = bx_text(a, z)
    end
    cd_put(P_BGI, v)
    cd_put(P_BGS, 0)
    cd_put(P_BGP, 0)
    cd_put(P_BGR, 0)
  end
  if h == CP_BACKGROUND_COLOR
    c = cv_color(a, z)
    if c != -2
      cd_put(P_BG, c)
    end
    ret
  end
  if h == CP_FONT_SIZE
    v = cv_fsize(a, z)
    if v != W_NONE
      cd_put(P_FS, v)
    end
    ret
  end
  if h == CP_FONT_WEIGHT
    w = cv_weight(a, z)
    if w >= 0
      cd_put(P_BOLD, w)
    end
    ret
  end
  if h == CP_MARGIN
    cd_sides(P_MT, a, z, 0)
    ret
  end
  if h == CP_PADDING
    cd_sides(P_PT, a, z, 0)
    ret
  end
  if h == CP_BORDER_WIDTH
    cd_sides(P_BT, a, z, 1)
    ret
  end
  if h == CP_BORDER
    cd_border(-1, a, z)
    ret
  end
  if h == CP_BORDER_TOP
    cd_border(P_BT, a, z)
    ret
  end
  if h == CP_BORDER_RIGHT
    cd_border(P_BR, a, z)
    ret
  end
  if h == CP_BORDER_BOTTOM
    cd_border(P_BB, a, z)
    ret
  end
  if h == CP_BORDER_LEFT
    cd_border(P_BL, a, z)
    ret
  end
  ; one side's line switched off
  sp = -1
  if h == CP_BORDER_TOP_STYLE
    sp = P_BT
  end
  if h == CP_BORDER_RIGHT_STYLE
    sp = P_BR
  end
  if h == CP_BORDER_BOTTOM_STYLE
    sp = P_BB
  end
  if h == CP_BORDER_LEFT_STYLE
    sp = P_BL
  end
  if sp >= 0
    if cv_bstyle(wh_css(a, z - a, 1)) == 2
      cd_put(sp, LU_PX)
    end
    ret
  end
  many = 0
  if h == CP_FONT_FAMILY
    many = 1
  end
  if h == CP_FONT
    many = 1
  end
  if h == CP_BACKGROUND
    many = 1
  end
  if h == CP_TEXT_DECORATION
    many = 1
  end
  if h == CP_TEXT_DECORATION_LINE
    h = CP_TEXT_DECORATION
    many = 1
  end
  if h == CP_LIST_STYLE
    many = 1
  end
  if h == CP_LIST_STYLE_TYPE
    h = CP_LIST_STYLE
    many = 1
  end
  if h == CP_FLEX_FLOW
    many = 1
  end
  if h == CP_BORDER_COLOR
    many = 1
  end
  if h == CP_BORDER_STYLE
    many = 1
  end
  if many != 0
    cd_words(h, a, z)
    ret
  end
  cd_word(h, wh_css(a, z - a, 1))
endfn

; ---------------------------------------------------------------- the page's own names for values
fn var_def h:i64 a:i64 z:i64
  n = wg(G_VARN)
  if n >= WMAXV
    ret
  end
  v = static WVAR
  v.u64[n * 4] = h
  v.u64[n * 4 + 1] = wg(G_CSRC)
  v.u64[n * 4 + 2] = a
  v.u64[n * 4 + 3] = z
  wg_set(G_VARN, n + 1)
endfn

; the last value given to the name h: its place in WVAR, or -1
fn var_find h:i64 -> i64
  v = static WVAR
  k = wg(G_VARN)
  while k > 0
    k -= 1
    if v.u64[k * 4] == h
      ret k
    end
  end
  ret -1
endfn

fn var_out which:i64 k:i64 c:i64 -> i64
  if k >= WVB_MAX
    ret k
  end
  if which == 3
    b = static WVB
    b[k] = c
  else
    d = static WVC
    d[k] = c
  end
  ret k + 1
endfn

; the value in [a, z) of the sheet being read, written to WVB (which 3) or WVC (4) with every var(--name) replaced by what the
; name stands for, or by what follows its comma. Returns the length, -1 when a name stands for nothing
fn var_expand a:i64 z:i64 which:i64 -> i64
  out = 0
  i = a
  v = static WVAR
  while i < z
    is = 0
    if cb(i) == 118
      if cb(i + 1) == 97
        if cb(i + 2) == 114
          if cb(i + 3) == 40
            is = 1
          end
        end
      end
    end
    if is == 0
      out = var_out(which, out, cb(i))
      i += 1
      cont
    end
    j = cs_ws(i + 4, z)
    e = cs_ident(j, z)
    hh = wh_css(j, e - j, 0)
    k = e
    d = 1
    fb = -1
    while k < z
      c = cb(k)
      if c == 40
        d += 1
      end
      if c == 41
        d -= 1
        if d == 0
          break
        end
      end
      if c == 44
        if d == 1
          if fb < 0
            fb = k + 1
          end
        end
      end
      k += 1
    end
    vi = var_find(hh)
    if vi >= 0
      src = wg(G_CSRC)
      cend = wg(G_CEND)
      va = v.u64[vi * 4 + 2]
      vz = v.u64[vi * 4 + 3]
      wg_set(G_CSRC, v.u64[vi * 4 + 1])
      wg_set(G_CEND, vz)
      for q va vz
        out = var_out(which, out, cb(q))
      end
      wg_set(G_CSRC, src)
      wg_set(G_CEND, cend)
    else
      if fb < 0
        ret -1
      end
      for q fb k
        out = var_out(which, out, cb(q))
      end
    end
    i = k + 1
  end
  ret out
endfn

; 1 when "var(" stands in [a, z)
fn var_in a:i64 z:i64 -> i64
  i = a
  while i + 3 < z
    if cb(i) == 118
      if cb(i + 1) == 97
        if cb(i + 2) == 114
          if cb(i + 3) == 40
            ret 1
          end
        end
      end
    end
    i += 1
  end
  ret 0
endfn

; a declaration whose value names other values: filled in (names that stand for names too, three deep), then read
fn css_var_decl h:i64 a:i64 z:i64
  src = wg(G_CSRC)
  cend = wg(G_CEND)
  n = var_expand(a, z, 3)
  for round 0 3
    if n < 0
      break
    end
    wg_set(G_CSRC, 3)
    wg_set(G_CEND, n)
    if var_in(0, n) == 0
      break
    end
    m = var_expand(0, n, 4)
    if m >= 0
      b = static WVB
      c = static WVC
      for q 0 m
        b[q] = c[q]
      end
    end
    n = m
  end
  if n > 0
    wg_set(G_CSRC, 3)
    wg_set(G_CEND, n)
    if var_in(0, n) == 0
      v0 = cs_ws(0, n)
      v1 = n
      while v1 > v0
        if w_space(cb(v1 - 1)) == 0
          break
        end
        v1 -= 1
      end
      if v1 > v0
        css_decl(h, v0, v1)
      end
    end
  end
  wg_set(G_CSRC, src)
  wg_set(G_CEND, cend)
endfn

; the declarations in [a, z)
fn css_decls a:i64 z:i64
  i = a
  loop
    i = cs_ws(i, z)
    if i >= z
      break
    end
    if cb(i) == 59
      i += 1
      cont
    end
    e = cs_ident(i, z)
    h = wh_css(i, e - i, 1)
    j = cs_ws(e, z)
    ve = cs_value_end(j, z)
    if e > i
      if cb(j) == 58
        v0 = cs_ws(j + 1, ve)
        v1 = ve
        ; "!important" off the end, then the blanks
        imp = 0
        k = v0
        while k < v1
          if cb(k) == 33
            imp = 1
            v1 = k
          end
          k += 1
        end
        while v1 > v0
          if w_space(cb(v1 - 1)) == 0
            break
          end
          v1 -= 1
        end
        if v1 > v0
          own = 0
          if cb(i) == 45
            if cb(i + 1) == 45
              own = 1
            end
          end
          if own != 0
            if wg(G_VARPASS) != 0
              var_def(wh_css(i, e - i, 0), v0, v1)
            end
          else
            if wg(G_VARPASS) == 0
              wg_set(G_IMP, imp)
              if var_in(v0, v1) != 0
                css_var_decl(h, v0, v1)
              else
                css_decl(h, v0, v1)
              end
              wg_set(G_IMP, 0)
            end
          end
        end
      end
    end
    i = ve + 1
  end
endfn

; ---------------------------------------------------------------- selectors
fn sl_set p:i64 k:i64 v:i64
  s = static WSL
  s.u64[p * 16 + k] = v
endfn

fn sl p:i64 k:i64 -> i64
  s = static WSL
  ret s.u64[p * 16 + k]
endfn

; a list of parts in brackets, [i, z): the first of the chain, 0 when one of them could not be read
fn css_inner i:i64 z:i64 -> i64
  first = 0
  most = 0
  loop
    i = cs_ws(i, z)
    if i >= z
      break
    end
    if cb(i) == 44
      i += 1
      cont
    end
    p = wm(6) - 1
    if p <= wg(G_SLN) + 8
      ret 0
    end
    wm_set(6, p)
    for q 0 16
      sl_set(p, q, 0)
    end
    keep = wm(7)
    wm_set(7, 0)
    e = css_part(i, z, p)
    most = wmax(most, wm(7))
    wm_set(7, keep)
    if e == i
      ret 0
    end
    sl_set(p, SP_COMB, first)
    first = p
    i = cs_ws(e, z)
    if i < z
      if cb(i) != 44
        ; one part under another inside the brackets: not followed
        ret 0
      end
    end
  end
  wm_set(7, wm(7) + most)
  ret first
endfn

; what stands in :nth-child( ): even, odd, 3, 2n + 1
fn css_nth i:i64 z:i64 -> i64
  i = cs_ws(i, z)
  e = cs_ident(i, z)
  c = w_lower(cb(i))
  if c == 101
    ret 1002 | (1000 << 16)
  end
  if c == 111
    ret 1002 | (1001 << 16)
  end
  a = 0
  b = 0
  m = cv_num(i, z) / 1000
  j = cv_numend()
  if j == i
    m = 1
    if c == 45
      m = -1
      j = i + 1
    end
    if c == 43
      j = i + 1
    end
  end
  if w_lower(cb(j)) == 110
    a = m
    j = cs_ws(j + 1, z)
    sign = 1
    if cb(j) == 45
      sign = -1
      j = cs_ws(j + 1, z)
    end
    if cb(j) == 43
      j = cs_ws(j + 1, z)
    end
    b = sign * cv_num(j, z) / 1000
  else
    b = m
  end
  if a < -900
    a = -900
  end
  if b < -900
    b = -900
  end
  ret wmin(a + 1000, 60000) | (wmin(b + 1000, 60000) << 16)
endfn

; an attribute's value, kept for comparing pieces of it: where it stands in WAVS << 16 | how long it is
static WAVS 65536
fn css_keep a:i64 n:i64 -> i64
  t = static WAVS
  at = wm(8)
  n = wmin(n, 200)
  if at + n > 65000
    ret 0
  end
  for i 0 n
    t[at + i] = cb(a + i)
  end
  wm_set(8, at + n)
  ret (at << 16) | n
endfn

; one part of a selector at i (a name, classes, an id, attributes, :states) into row p. Returns where it ends; wm(7) grows by what
; it weighs
fn css_part i:i64 z:i64 p:i64 -> i64
  ncls = 0
  got = 0
  spec = 0
  loop
    if i >= z
      break
    end
    c = cb(i)
    if c == 42
      i += 1
      got = 1
      cont
    end
    if c == 46
      e = cs_ident(i + 1, z)
      if ncls < 3
        sl_set(p, SP_C1 + ncls, wh_id(i + 1, e - i - 1))
        ncls += 1
      end
      spec += 256
      i = e
      got = 1
      cont
    end
    if c == 35
      e = cs_ident(i + 1, z)
      sl_set(p, SP_ID, wh_id(i + 1, e - i - 1))
      spec += 65536
      i = e
      got = 1
      cont
    end
    if c == 91
      i = css_attr(i, z, p)
      spec += 256
      got = 1
      cont
    end
    if c == 58
      i = css_state(i, z, p)
      spec += wm(9)
      got = 1
      cont
    end
    if cs_namec(c) != 0
      if got == 0
        e = cs_ident(i, z)
        sl_set(p, SP_TAG, wh_css(i, e - i, 1))
        spec += 1
        i = e
        got = 1
        cont
      end
    end
    break
  end
  wm_set(7, wm(7) + spec)
  ret i
endfn

; [name], [name=value] and the ways of comparing a piece: ^= $= *= ~= |=
fn css_attr i:i64 z:i64 p:i64 -> i64
  i = cs_ws(i + 1, z)
  e = cs_ident(i, z)
  k = SP_AN
  v = SP_AV
  o = SP_AO
  if sl(p, SP_AN) != 0
    k = SP_BN
    v = SP_BV
    o = SP_BO
    if sl(p, SP_BN) != 0
      sl_set(p, SP_PS, sl(p, SP_PS) | 4)
    end
  end
  sl_set(p, k, wh_css(i, e - i, 1))
  i = cs_ws(e, z)
  c = cb(i)
  op = 0
  if cb(i + 1) == 61
    if c != 61
      op = c
      i += 1
      c = 61
    end
  end
  if c == 61
    i = cs_ws(i + 1, z)
    q = cb(i)
    a = i
    n = 0
    quoted = 0
    if q == 34
      quoted = 1
    end
    if q == 39
      quoted = 1
    end
    if quoted != 0
      i = cs_quote(i, z)
      a += 1
      n = i - a - 1
    else
      i = cs_ident(i, z)
      n = i - a
    end
    if op == 0
      sl_set(p, v, wh_css(a, n, 0))
    else
      sl_set(p, v, css_keep(a, n))
      sl_set(p, o, op)
      if n <= 0
        ; an empty piece is in nothing
        sl_set(p, SP_PS, sl(p, SP_PS) | 4)
      end
    end
  end
  while i < z
    if cb(i) == 93
      break
    end
    i += 1
  end
  ret i + 1
endfn

; :name, ::name or :name( ) at i; what it weighs goes to wm(9)
fn css_state i:i64 z:i64 p:i64 -> i64
  i += 1
  if cb(i) == 58
    i += 1
  end
  e = cs_ident(i, z)
  hh = wh_css(i, e - i, 1)
  wm_set(9, 256)
  a = e
  b = e
  i = e
  if cb(e) == 40
    a = e + 1
    d = 0
    b = e
    while b < z
      if cb(b) == 40
        d += 1
      end
      if cb(b) == 41
        d -= 1
        if d == 0
          break
        end
      end
      b += 1
    end
    i = b + 1
  end
  f = css_live(hh, p)
  if f == 0
    f = 4
  end
  if hh == KW_AFTER
    f = 32
  end
  if hh == KW_FIRST_CHILD
    f = 1
  end
  if hh == KW_LAST_CHILD
    f = 2
  end
  if hh == KW_ONLY_CHILD
    f = 3
  end
  if hh == KW_LINK
    f = 8
  end
  if hh == KW_ANY_LINK
    f = 8
  end
  if hh == KW_ROOT
    f = 16
  end
  if hh == KW_EMPTY
    f = 64
  end
  if hh == KW_CHECKED
    f = 128
  end
  if hh == HA_DISABLED
    f = 256
  end
  if hh == KW_ENABLED
    f = 512
  end
  nth = 0
  if hh == KW_NTH_CHILD
    nth = css_nth(a, b)
  end
  if hh == KW_NTH_LAST_CHILD
    nth = css_nth(a, b) | (1 << 33)
  end
  if hh == KW_NTH_OF_TYPE
    nth = css_nth(a, b) | (1 << 32)
  end
  if hh == KW_FIRST_OF_TYPE
    nth = 1000 | (1001 << 16) | (1 << 32)
  end
  if hh == KW_LAST_OF_TYPE
    nth = 1000 | (1001 << 16) | (3 << 32)
  end
  if nth != 0
    f = 0
    if sl(p, SP_NTH) != 0
      f = 4
    end
    sl_set(p, SP_NTH, nth)
  end
  one = 0
  if hh == KW_IS
    one = 1
  end
  if hh == KW_WHERE
    one = 1
  end
  if hh == KW__WEBKIT_ANY
    one = 1
  end
  if hh == KW_NOT
    one = 2
  end
  how = 0
  if hh == KW_HAS
    ; one part, somewhere inside, right inside (>) or next (+)
    one = 2
    how = 1 << 20
    a = cs_ws(a, b)
    if cb(a) == 62
      how = 1 << 21
      a += 1
    end
    if cb(a) == 43
      how = 1 << 22
      a += 1
    end
    if css_comma(a, b) < b
      ; "or" is not followed: such a rule never holds
      sl_set(p, SP_PS, sl(p, SP_PS) | 4)
      ret i
    end
  end
  if one != 0
    keep = wm(7)
    k = css_inner(a, b)
    if k != 0
      if how != 0
        sl_set(k, SP_PS, sl(k, SP_PS) | how)
      end
    end
    wm_set(9, wm(7) - keep)
    wm_set(7, keep)
    if hh == KW_WHERE
      wm_set(9, 0)
    end
    f = 0
    if k == 0
      f = 4
    end
    if one == 1
      if sl(p, SP_IS) != 0
        f = 4
      end
      sl_set(p, SP_IS, k)
    else
      ; more than one :not( ): one chain
      if sl(p, SP_NOT) != 0
        if k != 0
          y = k
          while sl(y, SP_COMB) != 0
            y = sl(y, SP_COMB)
          end
          sl_set(y, SP_COMB, sl(p, SP_NOT))
        end
      end
      sl_set(p, SP_NOT, k)
    end
  end
  sl_set(p, SP_PS, sl(p, SP_PS) | f)
  ret i
endfn

; a selector in [a, z) with its declarations (d0, dn). ua 1: of NeOS's own sheet, which weighs nothing
; from a to the comma outside of brackets, or z
fn css_comma a:i64 z:i64 -> i64
  d = 0
  while a < z
    c = cb(a)
    if c == 40
      d += 1
    end
    if c == 91
      d += 1
    end
    if c == 41
      d -= 1
    end
    if c == 93
      d -= 1
    end
    if c == 44
      if d <= 0
        ret a
      end
    end
    a += 1
  end
  ret z
endfn

; ":is(.a .b, .c) .d" is written out as ".a .b .d" and ".c .d". 1 when it was, 0 when nothing in [a, z) needs it
fn css_unfold a:i64 z:i64 d0:i64 dn:i64 ua:i64 -> i64
  i = a
  b = 0
  k = a
  while i < z
    if cb(i) == 58
      e = cs_ident(i + 1, z)
      if cb(e) == 40
        h = wh_css(i + 1, e - i - 1, 1)
        ok = 0
        if h == KW_IS
          ok = 1
        end
        if h == KW_WHERE
          ok = 1
        end
        if ok != 0
          ; the end of the brackets, and whether one part stands under another in them
          k = e
          d = 0
          deep = 0
          word = 0
          gap = 0
          while k < z
            c = cb(k)
            if c == 40
              d += 1
            end
            if c == 41
              d -= 1
              if d == 0
                break
              end
            end
            if d == 1
              part = 1
              if c == 44
                word = 0
                gap = 0
                part = 0
              end
              if c == 40
                part = 0
              end
              if w_space(c) != 0
                gap = word
                part = 0
              end
              if c == 62
                deep = 1
              end
              if c == 43
                deep = 1
              end
              if c == 126
                if cb(k + 1) != 61
                  deep = 1
                end
              end
              if part != 0
                if gap != 0
                  deep = 1
                end
                word = 1
              end
            end
            k += 1
          end
          if deep != 0
            b = e + 1
            break
          end
        end
      end
    end
    i += 1
  end
  if b == 0
    ret 0
  end
  lv = wg(G_UNF)
  if lv >= 4
    ret 1
  end
  wg_set(G_UNF, lv + 1)
  src = wg(G_CSRC)
  end_ = wg(G_CEND)
  y = static WBT
  o = WBT_MAX - 8192 + lv * 2048
  p = b
  while p <= k
    e = wmin(css_comma(p, k), k)
    if (i - a) + (e - p) + (z - k) < 2040
      m = o
      for q a i
        y[m] = cb(q)
        m += 1
      end
      p0 = cs_ws(p, k)
      for q p0 e
        y[m] = cb(q)
        m += 1
      end
      p1 = k + 1
      for q p1 z
        y[m] = cb(q)
        m += 1
      end
      wg_set(G_CSRC, 5)
      wg_set(G_CEND, m)
      css_selector(o, m, d0, dn, ua)
      wg_set(G_CSRC, src)
      wg_set(G_CEND, end_)
    end
    p = e + 1
  end
  wg_set(G_UNF, lv)
  ret 1
endfn

fn css_selector a:i64 z:i64 d0:i64 dn:i64 ua:i64
  if css_unfold(a, z, d0, dn, ua) != 0
    ret
  end
  p0 = wg(G_SLN)
  np = 0
  comb = 0
  spec = 0
  i = a
  loop
    j = cs_ws(i, z)
    if j > i
      if comb == 0
        comb = 1
      end
    end
    i = j
    if i >= z
      break
    end
    c = cb(i)
    k = 0
    if c == 62
      k = 2
    end
    if c == 43
      k = 3
    end
    if c == 126
      k = 4
    end
    if k != 0
      comb = k
      i += 1
      cont
    end
    p = p0 + np
    if p >= WMAXP
      wg_set(G_SLN, p0)
      ret
    end
    if p >= wm(6)
      wg_set(G_SLN, p0)
      ret
    end
    for q 0 16
      sl_set(p, q, 0)
    end
    if np != 0
      if comb == 0
        comb = 1
      end
      sl_set(p, SP_COMB, comb)
    end
    comb = 0
    wm_set(7, 0)
    e = css_part(i, z, p)
    spec += wm(7)
    got = e - i
    i = e
    if got == 0
      ; a sign this reader does not know: the whole selector is dropped
      wg_set(G_SLN, p0)
      ret
    end
    np += 1
    wg_set(G_SLN, p0 + np)
  end
  if np == 0
    ret
  end
  r = wg(G_RLN)
  if r >= WMAXR
    wg_set(G_SLN, p0)
    ret
  end
  t = static WRL
  if ua != 0
    spec = 0
  end
  t.u64[r * 6] = p0
  t.u64[r * 6 + 1] = np
  t.u64[r * 6 + 2] = spec
  t.u64[r * 6 + 3] = d0
  t.u64[r * 6 + 4] = dn
  wg_set(G_RLN, r + 1)
endfn

; a rule at i: selectors, '{', declarations, '}'. Returns where it ends
fn css_rule i:i64 z:i64 ua:i64 -> i64
  s0 = i
  lb = i
  while lb < z
    c = cb(lb)
    if c == 123
      break
    end
    if c == 59
      ret lb + 1
    end
    if c == 125
      ret lb + 1
    end
    lb += 1
  end
  if lb >= z
    ret z
  end
  e = cs_block_end(lb, z)
  d0 = wg(G_DCN)
  css_decls(lb + 1, e)
  dn = wg(G_DCN) - d0
  if dn != 0
    a = s0
    d = 0
    k = s0
    while k <= lb
      c = cb(k)
      if c == 40
        d += 1
      end
      if c == 91
        d += 1
      end
      if c == 41
        d -= 1
      end
      if c == 93
        d -= 1
      end
      cut = 0
      if k == lb
        cut = 1
      end
      if c == 44
        if d <= 0
          cut = 1
        end
      end
      if cut != 0
        css_selector(a, k, d0, dn, ua)
        a = k + 1
      end
      k += 1
    end
  end
  ret e + 1
endfn

; a length in a question about the window, in pixels; -1 when it is none
fn mq_px a:i64 z:i64 -> i64
  a = cs_ws(a, z)
  while z > a
    if w_space(cb(z - 1)) == 0
      break
    end
    z -= 1
  end
  v = W_NONE
  if z > a
    v = cv_len(a, z)
  end
  if v == W_NONE
    ret -1
  end
  u = v & 15
  px = sar(v - u, 4)
  if u == LU_EM
    px = px * 16
  end
  if u == LU_REM
    px = px * 16
  end
  if u == LU_CALC
    ret -1
  end
  ret ws_zoom(px / 1000)
endfn

; one question in brackets, [a, z): (min-width: 600px), (width >= 600px), (400px <= width < 900px), (hover: hover) ...
fn mq_one a:i64 z:i64 -> i64
  i = cs_ws(a, z)
  if cb(i) == 40
    ; a question inside a question
    ret css_media(i, z)
  end
  e = cs_ident(i, z)
  f = wh_css(i, e - i, 1)
  j = cs_ws(e, z)
  if f == KW_NOT
    ret 1 - css_media(j, z)
  end
  if cb(j) == 58
    j = cs_ws(j + 1, z)
    px = mq_px(j, z)
    if f == CP_MIN_WIDTH
      if px >= 0
        if wg(G_VW) >= px
          ret 1
        end
      end
      ret 0
    end
    if f == CP_MAX_WIDTH
      if wg(G_VW) <= px
        ret 1
      end
      ret 0
    end
    if f == CP_MIN_HEIGHT
      if px >= 0
        if wg(G_VH) >= px
          ret 1
        end
      end
      ret 0
    end
    if f == CP_MAX_HEIGHT
      if wg(G_VH) <= px
        ret 1
      end
      ret 0
    end
    k = cs_ident(j, z)
    hh = wh_css(j, k - j, 1)
    if hh == KW_HOVER
      ret 1
    end
    if hh == KW_FINE
      ret 1
    end
    if hh == KW_NO_PREFERENCE
      ret 1
    end
    if hh == KW_LIGHT
      ret 1
    end
    if hh == KW_LANDSCAPE
      if wg(G_VW) >= wg(G_VH)
        ret 1
      end
      ret 0
    end
    if hh == KW_PORTRAIT
      if wg(G_VW) < wg(G_VH)
        ret 1
      end
    end
    ret 0
  end
  ; compared with signs: which way, and what is on which side
  size = 0
  if f == CP_WIDTH
    size = wg(G_VW)
  end
  if f == CP_HEIGHT
    size = wg(G_VH)
  end
  ok = 1
  left = i
  k = i
  seen = 0
  while k < z
    c = cb(k)
    sign = 0
    if c == 60
      sign = 1
    end
    if c == 62
      sign = 2
    end
    if sign == 0
      k += 1
      cont
    end
    same = 0
    r = k + 1
    if cb(r) == 61
      same = 1
      r += 1
    end
    re = r
    while re < z
      c = cb(re)
      if c == 60
        break
      end
      if c == 62
        break
      end
      re += 1
    end
    x = mq_side(left, k)
    y = mq_side(r, re)
    if x < 0
      ret 0
    end
    if y < 0
      ret 0
    end
    seen = 1
    if x == y
      if same == 0
        ok = 0
      end
    else
      if sign == 1
        if x > y
          ok = 0
        end
      else
        if x < y
          ok = 0
        end
      end
    end
    left = r
    k = r
  end
  if seen == 0
    ; (hover), (color): asked whether there is such a thing
    if f == CP_COLOR
      ret 1
    end
    if f == KW_HOVER
      ret 1
    end
    ret 0
  end
  ret ok
endfn

; one side of such a comparison: the window's width or height, or a length
fn mq_side a:i64 z:i64 -> i64
  a = cs_ws(a, z)
  e = cs_ident(a, z)
  f = wh_css(a, e - a, 1)
  if f == CP_WIDTH
    ret wg(G_VW)
  end
  if f == CP_HEIGHT
    ret wg(G_VH)
  end
  ret mq_px(a, z)
endfn

; "@media ..." up to the '{' at lb: 1 when it holds for this window
fn css_media i:i64 lb:i64 -> i64
  res = 0
  cur = 1
  neg = 0
  loop
    i = cs_ws(i, lb)
    if i >= lb
      break
    end
    c = cb(i)
    if c == 44
      if cur != neg
        res = 1
      end
      cur = 1
      neg = 0
      i += 1
      cont
    end
    if c == 40
      e = i
      d = 0
      while e < lb
        if cb(e) == 40
          d += 1
        end
        if cb(e) == 41
          d -= 1
          if d == 0
            break
          end
        end
        e += 1
      end
      if mq_one(i + 1, e) == 0
        cur = 0
      end
      i = e + 1
      cont
    end
    e = cs_ident(i, lb)
    if e == i
      i += 1
      cont
    end
    f = wh_css(i, e - i, 1)
    ok = 0
    if f == KW_SCREEN
      ok = 1
    end
    if f == KW_ALL
      ok = 1
    end
    if f == KW_AND
      ok = 1
    end
    if f == KW_ONLY
      ok = 1
    end
    if f == KW_NOT
      ok = 1
      neg = 1
    end
    if ok == 0
      cur = 0
    end
    i = e
  end
  if cur != neg
    res = 1
  end
  ret res
endfn

; a sheet, or the inside of an @media block, in [a, z)
fn css_sheet a:i64 z:i64 ua:i64
  i = a
  loop
    i = cs_ws(i, z)
    if i >= z
      break
    end
    c = cb(i)
    if c == 125
      i += 1
      cont
    end
    if c == 60
      ; "<!--" and "-->" of old pages
      i += 1
      while i < z
        c = cb(i)
        if c != 33
          if c != 45
            break
          end
        end
        i += 1
      end
      cont
    end
    if c == 45
      if cb(i + 1) == 45
        if cb(i + 2) == 62
          i += 3
          cont
        end
      end
    end
    if c == 64
      e = cs_ident(i + 1, z)
      f = wh_css(i + 1, e - i - 1, 1)
      lb = e
      semi = 0
      while lb < z
        c = cb(lb)
        if c == 123
          break
        end
        if c == 59
          semi = 1
          break
        end
        lb += 1
      end
      if lb >= z
        break
      end
      if semi != 0
        i = lb + 1
        cont
      end
      be = cs_block_end(lb, z)
      take = 0
      if f == KW_MEDIA
        take = css_media(e, lb)
      end
      ; what a browser is asked whether it knows is taken as known; layers in the order they stand
      if f == KW_SUPPORTS
        take = 1
        if wh_css(cs_ws(e, lb), 3, 1) == KW_NOT
          take = 0
        end
      end
      if f == KW_LAYER
        take = 1
      end
      if take != 0
        if lb < be
          if wg(G_DEPTH) < 8
            wg_set(G_DEPTH, wg(G_DEPTH) + 1)
            css_sheet(lb + 1, be, ua)
            wg_set(G_DEPTH, wg(G_DEPTH) - 1)
          end
        end
      end
      i = be + 1
      cont
    end
    i = css_rule(i, z, ua)
  end
endfn

; ---------------------------------------------------------------- which rules fit an element
fn ws_hascls n:i64 h:i64 -> i64
  v = nd(n, N_CLS)
  c = static WCL
  a = v >> 8
  k = v & 255
  for i 0 k
    if c.u64[a + i] == h
      ret 1
    end
  end
  ret 0
endfn

; the element before n under the same parent, 0 when it is the first
fn nd_prev_el n:i64 -> i64
  p = nd(n, N_PREV)
  while p != 0
    if nd(p, N_KIND) == NK_EL
      ret p
    end
    p = nd(p, N_PREV)
  end
  ret 0
endfn

; whether element n has attribute an, with value av compared as op says
fn ws_attr n:i64 an:i64 av:i64 op:i64 -> i64
  k = na_find(n, an)
  if k < 0
    ret 0
  end
  if av == 0
    ret 1
  end
  a = na_off(k)
  m = na_len(k)
  if op == 0
    if wh_tx(a, m, 0) == av
      ret 1
    end
    ret 0
  end
  t = static WTX
  v = static WAVS
  at = av >> 16
  q = av & 0xffff
  lo = 0
  hi = m - q
  if hi < 0
    ret 0
  end
  if op == 94
    hi = 0
  end
  if op == 124
    hi = 0
  end
  if op == 36
    lo = hi
  end
  while lo <= hi
    i = 0
    while i < q
      if t[a + lo + i] != v[at + i]
        break
      end
      i += 1
    end
    if i == q
      ok = 1
      if op == 126
        ; a whole word of it
        if lo > 0
          ok = w_space(t[a + lo - 1])
        end
        if lo + q < m
          ok = ok & w_space(t[a + lo + q])
        end
      end
      if op == 124
        if q < m
          if t[a + q] != 45
            ok = 0
          end
        end
      end
      if ok != 0
        ret 1
      end
    end
    lo += 1
  end
  ret 0
endfn

; whether n is the child :nth-child( ) and its like mean
fn ws_nth n:i64 v:i64 -> i64
  a = (v & 0xffff) - 1000
  b = ((v >> 16) & 0xffff) - 1000
  how = v >> 32
  tag = nd(n, N_TAG)
  k = 1
  q = n
  loop
    if how & 2 != 0
      q = nd(q, N_NEXT)
    else
      q = nd(q, N_PREV)
    end
    if q == 0
      break
    end
    if nd(q, N_KIND) == NK_EL
      if how & 1 == 0
        k += 1
      else
        if nd(q, N_TAG) == tag
          k += 1
        end
      end
    end
  end
  d = k - b
  if a == 0
    if d == 0
      ret 1
    end
    ret 0
  end
  if a < 0
    a = 0 - a
    d = 0 - d
  end
  if d < 0
    ret 0
  end
  if d % a == 0
    ret 1
  end
  ret 0
endfn

; whether something in n (how 1), right in it (2) or next to it (4) fits part p
fn ws_has p:i64 n:i64 how:i64 -> i64
  if how == 4
    k = nd(n, N_NEXT)
    while k != 0
      if nd(k, N_KIND) == NK_EL
        ret ws_simple(p, k)
      end
      k = nd(k, N_NEXT)
    end
    ret 0
  end
  k = nd(n, N_FIRST)
  while k != 0
    if nd(k, N_KIND) == NK_EL
      if ws_simple(p, k) != 0
        ret 1
      end
      if how == 1
        if nd(k, N_FIRST) != 0
          k = nd(k, N_FIRST)
          cont
        end
      end
    end
    while nd(k, N_NEXT) == 0
      k = nd(k, N_PAR)
      if k == n
        ret 0
      end
      if k == 0
        ret 0
      end
    end
    k = nd(k, N_NEXT)
  end
  ret 0
endfn

fn ws_simple p:i64 n:i64 -> i64
  ps = sl(p, SP_PS)
  if ps & 4 != 0
    ret 0
  end
  t = sl(p, SP_TAG)
  if t != 0
    if nd(n, N_TAG) != t
      ret 0
    end
  end
  t = sl(p, SP_ID)
  if t != 0
    if nd(n, N_ID) != t
      ret 0
    end
  end
  for k 0 3
    t = sl(p, SP_C1 + k)
    if t != 0
      if ws_hascls(n, t) == 0
        ret 0
      end
    end
  end
  if sl(p, SP_AN) != 0
    if ws_attr(n, sl(p, SP_AN), sl(p, SP_AV), sl(p, SP_AO)) == 0
      ret 0
    end
    if sl(p, SP_BN) != 0
      if ws_attr(n, sl(p, SP_BN), sl(p, SP_BV), sl(p, SP_BO)) == 0
        ret 0
      end
    end
  end
  t = sl(p, SP_NTH)
  if t != 0
    if ws_nth(n, t) == 0
      ret 0
    end
  end
  t = sl(p, SP_NOT)
  while t != 0
    how = sl(t, SP_PS) >> 20
    if how != 0
      if ws_has(t, n, how) == 0
        ret 0
      end
      t = sl(t, SP_COMB)
      cont
    end
    if ws_simple(t, n) != 0
      ret 0
    end
    t = sl(t, SP_COMB)
  end
  t = sl(p, SP_IS)
  if t != 0
    while t != 0
      if ws_simple(t, n) != 0
        break
      end
      t = sl(t, SP_COMB)
    end
    if t == 0
      ret 0
    end
  end
  if ps == 0
    ret 1
  end
  if ps & 1 != 0
    if nd_prev_el(n) != 0
      ret 0
    end
  end
  if ps & 2 != 0
    q = nd(n, N_NEXT)
    while q != 0
      if nd(q, N_KIND) == NK_EL
        ret 0
      end
      q = nd(q, N_NEXT)
    end
  end
  if ps & 8 != 0
    if nd(n, N_TAG) != TG_A
      ret 0
    end
    if na_find(n, HA_HREF) < 0
      ret 0
    end
  end
  if ps & 16 != 0
    if nd(n, N_PAR) != 1
      ret 0
    end
  end
  if ps & 64 != 0
    q = nd(n, N_FIRST)
    if q != 0
      ret 0
    end
  end
  if ps & 128 != 0
    if ws_ticked(n) == 0
      ret 0
    end
  end
  if ps & 256 != 0
    if na_find(n, HA_DISABLED) < 0
      ret 0
    end
  end
  if ps & (PS_HOVER | PS_FOCUS | PS_WITHIN) != 0
    if ws_live(n, ps) == 0
      ret 0
    end
  end
  if ps & 512 != 0
    if na_find(n, HA_DISABLED) >= 0
      ret 0
    end
  end
  ret 1
endfn

; 1 when rule r fits element n
fn ws_match r:i64 n:i64 -> i64
  t = static WRL
  p0 = t.u64[r * 6]
  p = p0 + t.u64[r * 6 + 1] - 1
  if ws_simple(p, n) == 0
    ret 0
  end
  cur = n
  while p > p0
    comb = sl(p, SP_COMB)
    p -= 1
    found = 0
    if comb == 1
      a = nd(cur, N_PAR)
      while a > 1
        if ws_simple(p, a) != 0
          found = a
          break
        end
        a = nd(a, N_PAR)
      end
    end
    if comb == 2
      a = nd(cur, N_PAR)
      if a > 1
        if ws_simple(p, a) != 0
          found = a
        end
      end
    end
    if comb == 3
      a = nd_prev_el(cur)
      if a != 0
        if ws_simple(p, a) != 0
          found = a
        end
      end
    end
    if comb == 4
      a = nd_prev_el(cur)
      while a != 0
        if ws_simple(p, a) != 0
          found = a
          break
        end
        a = nd_prev_el(a)
      end
    end
    if found == 0
      ret 0
    end
    cur = found
  end
  ret 1
endfn

; declarations d0 .. d0 + dn - 1 laid over what the element has so far, when they weigh at least as much
fn ws_apply d0:i64 dn:i64 spec:i64
  d = static WDC
  pv = static WPV
  ps = static WPS
  for i 0 dn
    w = d.u64[(d0 + i) * 2]
    p = w & 0xffff
    s = spec
    if w >> 16 != 0
      s = spec + 0x10000000
    end
    if p < P_COUNT
      if s >= ps.u64[p]
        pv.u64[p] = d.u64[(d0 + i) * 2 + 1]
        ps.u64[p] = s
      end
    end
  end
endfn

; what an attribute of old HTML asks for: it gives way to every rule of the page
fn ws_hint p:i64 v:i64
  ps = static WPS
  pv = static WPV
  if ps.u64[p] <= 0
    pv.u64[p] = v
    ps.u64[p] = 0
  end
endfn

; a colour in an attribute: "#fc0", "ffcc00" or a name
fn ws_attr_color n:i64 h:i64 -> i64
  k = na_find(n, h)
  if k < 0
    ret -2
  end
  wg_set(G_CSRC, 2)
  wg_set(G_CEND, wg(G_TXN))
  a = na_off(k)
  m = na_len(k)
  c = cv_color(a, a + m)
  if c == -2
    if m == 6
      c = cv_hex(a, 6)
    end
  end
  ret c
endfn

; width="200" or width="50%"
fn ws_attr_len n:i64 h:i64 p:i64
  v = na_num(n, h)
  if v < 0
    ret
  end
  if na_pct(n, h) != 0
    ws_hint(p, v * 16000 + LU_PCT)
  else
    ws_hint(p, v * 16000 + LU_PX)
  end
endfn

fn ws_hints n:i64 tag:i64
  c = ws_attr_color(n, HA_BGCOLOR)
  if c >= 0
    ws_hint(P_BG, c)
  end
  a = na_word(n, HA_ALIGN)
  if a == KW_CENTER
    ws_hint(P_ALIGN, 1)
  end
  if a == KW_RIGHT
    ws_hint(P_ALIGN, 2)
  end
  if a == KW_LEFT
    ws_hint(P_ALIGN, 0)
  end
  sized = 0
  if tag == TG_VIDEO
    sized = 1
  end
  if tag == TG_CANVAS
    sized = 1
  end
  if tag == TG_IMG
    sized = 1
  end
  if tag == TG_SVG
    sized = 1
  end
  if tag == TG_TABLE
    sized = 1
  end
  if tag == TG_TD
    sized = 1
  end
  if tag == TG_TH
    sized = 1
  end
  if tag == TG_HR
    sized = 1
  end
  if sized != 0
    ws_attr_len(n, HA_WIDTH, P_W)
    if tag != TG_TABLE
      ws_attr_len(n, HA_HEIGHT, P_H)
    end
  end
  if tag == TG_FONT
    c = ws_attr_color(n, HA_COLOR)
    if c >= 0
      ws_hint(P_COLOR, c)
    end
    v = na_num(n, HA_SIZE)
    if v >= 1
      px = 16
      if v == 1
        px = 10
      end
      if v == 2
        px = 13
      end
      if v == 4
        px = 18
      end
      if v == 5
        px = 24
      end
      if v == 6
        px = 32
      end
      if v >= 7
        px = 48
      end
      ws_hint(P_FS, px * 16000 + LU_PX)
    end
  end
  if tag == TG_TABLE
    v = na_num(n, HA_BORDER)
    if v > 0
      for k 0 4
        ws_hint(P_BT + k, v * 16000 + LU_PX)
      end
      ws_hint(P_BCOL, 0x9a9a9a)
    end
    v = na_num(n, HA_CELLSPACING)
    if v >= 0
      ws_hint(P_BSPACE, v * 16000 + LU_PX)
    end
  end
  cell = 0
  if tag == TG_TD
    cell = 1
  end
  if tag == TG_TH
    cell = 1
  end
  if cell != 0
    if na_find(n, HA_NOWRAP) >= 0
      ws_hint(P_WS, 2)
    end
    ; the table's own attributes reach its cells
    t = nd(n, N_PAR)
    for k 0 3
      if t > 1
        if nd(t, N_TAG) != TG_TABLE
          t = nd(t, N_PAR)
        end
      end
    end
    if nd(t, N_TAG) == TG_TABLE
      v = na_num(t, HA_BORDER)
      if v > 0
        for k 0 4
          ws_hint(P_BT + k, 16000 + LU_PX)
        end
        ws_hint(P_BCOL, 0x9a9a9a)
      end
      v = na_num(t, HA_CELLPADDING)
      if v >= 0
        for k 0 4
          ws_hint(P_PT + k, v * 16000 + LU_PX)
        end
      end
    end
  end
  if tag == TG_INPUT
    if na_word(n, HA_TYPE) == KW_HIDDEN
      ws_hint(P_DISP, D_NONE)
    end
  end
endfn

; a declaration's length as pixels for an element whose letters are fs high; pct 1 keeps a percentage for the layout
; v pixels of the page as pixels of the screen
fn ws_zoom v:i64 -> i64
  z = wg(G_ZM)
  if z == 0
    ret v
  end
  r = v * z / 100
  if r == 0
    ; a thin line stays a line
    if v > 0
      ret 1
    end
    if v < 0
      ret 0 - 1
    end
  end
  ret r
endfn

fn ws_len v:i64 fs:i64 pct:i64 -> i64
  u = v & 15
  m = sar(v - u, 4)
  if u == LU_PX
    ret ws_zoom(m / 1000)
  end
  if u == LU_EM
    ret m * fs / 1000
  end
  if u == LU_REM
    ret m * ws_zoom(16) / 1000
  end
  if u == LU_AUTO
    ret WL_AUTO
  end
  if u == LU_PCT
    if pct != 0
      if m < 0
        m = 0
      end
      ret WL_PCT + m
    end
    ret 0
  end
  if u == LU_CALC
    ret wc_len(m, fs, pct)
  end
  if u == LU_VW
    ret m * wg(G_VW) / 100000
  end
  if u == LU_VH
    ret m * wg(G_VH) / 100000
  end
  ret m / 1000
endfn

; the font of the desktop that comes nearest
fn ws_font fs:i64 fl:i64 -> i64
  if fl & SF_MONO != 0
    if fs >= 17
      ret F_MONO2
    end
    ret F_MONO
  end
  if fs <= 13
    ret F_TINY
  end
  if fs <= 15
    ret F_SMALL
  end
  if fs <= 17
    if fl & SF_BOLD != 0
      ret F_BTN
    end
    ret F_BODY
  end
  if fs <= 22
    ret F_ROWT
  end
  if fs <= 26
    ret F_SUB
  end
  if fs <= 32
    ret F_H2
  end
  ret F_H1
endfn

fn ws_flag n:i64 p:i64 bit:i64
  ps = static WPS
  pv = static WPV
  if ps.u64[p] < 0
    ret
  end
  f = st(n, S_FL) & (0 - 1 - bit)
  if pv.u64[p] != 0
    f = f | bit
  end
  st_set(n, S_FL, f)
endfn

fn ws_misc n:i64 p:i64 bit:i64
  ps = static WPS
  pv = static WPV
  if ps.u64[p] < 0
    ret
  end
  if pv.u64[p] != 0
    st_set(n, S_MISC, st(n, S_MISC) | bit)
  end
endfn

; the style of element n from what is in WPV, on top of its parent's
fn ws_compute n:i64
  ps = static WPS
  pv = static WPV
  for k 0 P_COUNT
    if pv.u64[k] == V_UP
      ps.u64[k] = -1
    end
  end
  par = nd(n, N_PAR)
  for k 0 80
    st_set(n, k, 0)
  end
  st_set(n, S_DISP, D_INLINE)
  st_set(n, S_COLOR, st(par, S_COLOR))
  st_set(n, S_BG, -1)
  st_set(n, S_FS, st(par, S_FS))
  st_set(n, S_FL, st(par, S_FL))
  st_set(n, S_ALIGN, st(par, S_ALIGN))
  st_set(n, S_WS, st(par, S_WS))
  st_set(n, S_LST, st(par, S_LST))
  st_set(n, S_LH, st(par, S_LH))
  st_set(n, S_TT, st(par, S_TT))
  st_set(n, S_BCOL, -1)
  for k 0 3
    st_set(n, S_FILL + k, st(par, S_FILL + k))
    if ps.u64[P_FILL + k] >= 0
      st_set(n, S_FILL + k, pv.u64[P_FILL + k])
    end
  end
  for k 0 4
    if ps.u64[P_BGI + k] >= 0
      st_set(n, S_BGI + k, pv.u64[P_BGI + k])
    end
  end
  if ps.u64[P_BCLIP] >= 0
    if pv.u64[P_BCLIP] != 0
      ; colours that only show through the letters: those have their own colour here
      st_set(n, S_BGI, 0)
      ps.u64[P_BG] = -1
    end
  end
  st_set(n, S_W, WL_AUTO)
  st_set(n, S_H, WL_AUTO)
  st_set(n, S_MAXW, WL_AUTO)
  st_set(n, S_SPACE, -1)
  if ps.u64[P_FS] >= 0
    fs = ws_len(pv.u64[P_FS], st(par, S_FS), 0)
    if fs < 6
      fs = 6
    end
    if fs > 200
      fs = 200
    end
    st_set(n, S_FS, fs)
  end
  fs = st(n, S_FS)
  if ps.u64[P_DISP] >= 0
    st_set(n, S_DISP, pv.u64[P_DISP])
  end
  if ps.u64[P_COLOR] >= 0
    st_set(n, S_COLOR, pv.u64[P_COLOR] & 0xffffff)
  end
  if ps.u64[P_BG] >= 0
    st_set(n, S_BG, pv.u64[P_BG])
  end
  ws_flag(n, P_BOLD, SF_BOLD)
  ws_flag(n, P_ITALIC, SF_ITALIC)
  ws_flag(n, P_MONO, SF_MONO)
  ws_flag(n, P_VIS, SF_HIDDEN)
  if ps.u64[P_DECO] >= 0
    f = st(n, S_FL) & (0 - 1 - SF_UNDER - SF_STRIKE)
    st_set(n, S_FL, f | pv.u64[P_DECO])
  end
  if ps.u64[P_ALIGN] >= 0
    st_set(n, S_ALIGN, pv.u64[P_ALIGN])
  end
  if ps.u64[P_WS] >= 0
    st_set(n, S_WS, pv.u64[P_WS])
  end
  if ps.u64[P_LST] >= 0
    st_set(n, S_LST, pv.u64[P_LST])
  end
  if ps.u64[P_TT] >= 0
    st_set(n, S_TT, pv.u64[P_TT])
  end
  if ps.u64[P_LH] >= 0
    v = pv.u64[P_LH]
    u = v & 15
    lh = 0
    if u == LU_NUM
      ; a bare number stays a number for the children: kept below zero
      lh = 0 - sar(v - u, 4)
    else
      if u == LU_PCT
        lh = sar(v - u, 4) * fs / 100000
      else
        if u != LU_AUTO
          lh = ws_len(v, fs, 0)
        end
      end
    end
    st_set(n, S_LH, lh)
  end
  for k 0 4
    if ps.u64[P_MT + k] >= 0
      st_set(n, S_MT + k, ws_len(pv.u64[P_MT + k], fs, 1))
    end
    if ps.u64[P_PT + k] >= 0
      v = ws_len(pv.u64[P_PT + k], fs, 1)
      if v < 0
        v = 0
      end
      if v == WL_AUTO
        v = 0
      end
      st_set(n, S_PT + k, v)
    end
    if ps.u64[P_BT + k] >= 0
      e = pv.u64[P_BT + k]
      v = ws_len(e, fs, 0)
      if v >= WL_PCT
        v = 0
      end
      if v < 0
        v = 0
      end
      if v == 0
        if e > 15
          v = 1
        end
      end
      if v > 64
        v = 64
      end
      st_set(n, S_BT + k, v)
    end
  end
  if ps.u64[P_BCOL] >= 0
    st_set(n, S_BCOL, pv.u64[P_BCOL] & 0xffffffff)
  end
  if ps.u64[P_W] >= 0
    st_set(n, S_W, ws_len(pv.u64[P_W], fs, 1))
  end
  if ps.u64[P_H] >= 0
    v = ws_len(pv.u64[P_H], fs, 1)
    st_set(n, S_H, v)
  end
  if ps.u64[P_MAXW] >= 0
    st_set(n, S_MAXW, ws_len(pv.u64[P_MAXW], fs, 1))
  end
  if ps.u64[P_MINW] >= 0
    v = ws_len(pv.u64[P_MINW], fs, 1)
    if v == WL_AUTO
      v = 0
    end
    st_set(n, S_MINW, v)
  end
  if ps.u64[P_RAD] >= 0
    v = ws_len(pv.u64[P_RAD], fs, 1)
    if v == WL_AUTO
      v = 0
    end
    share = 0
    if v >= WL_PCT
      share = 1
    end
    if v < 0
      v = 0
    end
    if share == 0
      v = wmin(v, 4000)
    end
    st_set(n, S_RAD, v)
  end
  if ps.u64[P_BSPACE] >= 0
    v = ws_len(pv.u64[P_BSPACE], fs, 0)
    if v < 0
      v = 0
    end
    if v > 100
      v = 100
    end
    st_set(n, S_SPACE, v)
  end
  ws_misc(n, P_BOXS, SM_BBOX)
  ws_misc(n, P_FWRAP, SM_WRAP)
  ws_misc(n, P_BCOLL, SM_COLLAPSE)
  ws_more(n, fs)
  ws_fx(n)
  if wm(5) != 0
    st_set(n, S_MISC, st(n, S_MISC) | SM_CFIX)
  end
  st_set(n, S_FONT, ws_font(fs, st(n, S_FL)))
endfn

; what comes after an element's content is made by ws_made; one thing it is used for is seen to here: an ::after that clears makes the box
; as high as its floats
fn ws_after d0:i64 dn:i64
  d = static WDC
  for i 0 dn
    if d.u64[(d0 + i) * 2] & 0xffff == P_CLEAR
      if d.u64[(d0 + i) * 2 + 1] != 0
        wm_set(5, 1)
      end
    end
  end
endfn

fn ws_node n:i64
  wm_set(5, 0)
  pv0 = static WPV
  ps = static WPS
  for k 0 P_COUNT
    pv0.u64[k] = 0
    ps.u64[k] = -1
  end
  par = nd(n, N_PAR)
  if st(par, S_DISP) == D_NONE
    if par != 1
      ; inside what is not shown nothing is shown
      for k 0 80
        st_set(n, k, 0)
      end
      ret
    end
  end
  t = static WRL
  rn = wg(G_RLN)
  tag = nd(n, N_TAG)
  r = -1
  while r + 1 < rn
    r += 1
    ; the last part's tag first: most rules fall here
    p = t.u64[r * 6] + t.u64[r * 6 + 1] - 1
    q = sl(p, SP_TAG)
    go = 1
    if q != 0
      if q != tag
        go = 0
      end
    end
    if go != 0
      if ws_match(r, n) != 0
        q = sl(p, SP_PS) & (PS_BEFORE | PS_AFTER)
        if q != 0
          if q & PS_AFTER != 0
            ws_after(t.u64[r * 6 + 3], t.u64[r * 6 + 4])
          end
          ws_later(n, r, q)
          cont
        end
        ws_apply(t.u64[r * 6 + 3], t.u64[r * 6 + 4], t.u64[r * 6 + 2])
      end
    end
  end
  ws_hints(n, tag)
  k = na_find(n, HA_STYLE)
  if k >= 0
    d0 = wg(G_DCN)
    wg_set(G_CSRC, 2)
    wg_set(G_CEND, wg(G_TXN))
    a = na_off(k)
    css_decls(a, a + na_len(k))
    ws_apply(d0, wg(G_DCN) - d0, 0x1000000)
    wg_set(G_DCN, d0)
  end
  ws_compute(n)
endfn

; sheet i that came as a file, behind those it asks for itself
fn ws_sheet i:i64
  x = static WXR
  xn = wg(G_XSN)
  k = i + 1
  while k < xn
    if x.u64[WXS_N * 2 + k] == i + 1
      ws_sheet(k)
    end
    k += 1
  end
  wg_set(G_CSRC, 7)
  wg_set(G_CEND, x.u64[i * 2 + 1])
  css_sheet(x.u64[i * 2], x.u64[i * 2 + 1], 0)
endfn

; the page's style sheets in turn: those from files of their own, then those written in the page (a page that mixes
; the two usually names its files first)
fn ws_sheets
  x = static WXR
  xn = wg(G_XSN)
  for i 0 xn
    if x.u64[WXS_N * 2 + i] == 0
      ws_sheet(i)
    end
  end
  r = static WCSR
  k = wg(G_CSRN)
  for i 0 k
    wg_set(G_CSRC, 1)
    wg_set(G_CEND, wg(G_SRCN))
    css_sheet(r.u64[i * 2], r.u64[i * 2 + 1], 0)
  end
endfn

; every element's style. vw, vh: the window the page is shown in
fn ws_all vw:i64 vh:i64
  wg_set(G_VW, vw)
  wg_set(G_VH, vh)
  wg_set(G_RLN, 0)
  wg_set(G_DCN, 0)
  wg_set(G_SLN, 0)
  wg_set(G_IMP, 0)
  wg_set(G_DEPTH, 0)
  wm_reset()
  wg_set(G_VARN, 0)
  ws_clean()
  ; first the page's own names for values, wherever they are given, then the rules that use them
  wg_set(G_VARPASS, 1)
  ws_sheets()
  wg_set(G_VARPASS, 0)
  wg_set(G_RLN, 0)
  wg_set(G_DCN, 0)
  wg_set(G_SLN, 0)
  wm_set(6, WMAXP)
  wm_set(8, 0)
  wg_set(G_HVN, 0)
  wg_set(G_CHN, 0)
  wg_set(G_CTU, 0)
  wg_set(G_CSRC, 0)
  wg_set(G_CEND, WUA_N)
  css_sheet(0, WUA_N, 1)
  ws_sheets()
  for q 0 128
    st_set(0, q, 0)
  end
  st_set(1, S_DISP, D_BLOCK)
  st_set(1, S_COLOR, 0x101418)
  st_set(1, S_BG, -1)
  st_set(1, S_FS, ws_zoom(16))
  st_set(1, S_BCOL, -1)
  st_set(1, S_W, WL_AUTO)
  st_set(1, S_H, WL_AUTO)
  st_set(1, S_MAXW, WL_AUTO)
  st_set(1, S_LST, 1)
  st_set(1, S_FONT, F_BODY)
  st_set(1, S_SPACE, -1)
  ws_plain(1)
  nn = wg(G_NN)
  for n 2 nn
    if nd(n, N_KIND) == NK_EL
      ws_node(n)
    end
  end
  ws_made()
endfn
