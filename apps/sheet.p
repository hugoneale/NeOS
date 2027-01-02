; apps/sheet.p: letters that a program draws itself (the desktop's side). Compact P-Type.
; An office app reads typeface files and turns letters into pictures inside its own program (type/tt.p); the desktop never reads a
; typeface. What reaches the desktop is finished: a byte for each pixel saying how much of it a letter covers. A window that
; draws such letters gets a sheet, half a megabyte of the memory behind the asset pack, and
;   sheet_put(off, bytes)        copies pictures into it (prog/desk.txt: d_sheet_put). A picture is 8 bytes (width, height, how far
;                                right of the pen its left edge is, how far above the line its top is: 16 bits each, the last two
;                                with a sign) and then width x height bytes
;   sheet_run(x, y, col, recs)   paints pictures of the window's own sheet in one colour, the pen starting at x on the line y
;                                (drawing-list entry UL_RUN, apps/prog.p). A record is 4 bytes: where the picture is in the
;                                sheet / 8, and from bit 17 how far the pen has moved, in pixels
;   sheet_clip(x, y, w, h)       what the following runs may paint on (w = 0: the whole content of the window)
; What is checked, here and not in the program: a window reaches its own sheet and no other; a picture whose 8 bytes or whose
; pixels reach past what the window has written is left out whole; nothing is painted outside the window's content. A sheet goes
; back when its window closes. With four sheets taken, sheet_put answers 0 and the app draws with the desktop's fonts instead.
; On the processor the pictures are blended like the desktop's own letters; on the graphics card they go through the same atlas
; (GT_GLYPH), because the sheets lie in the same memory as the asset pack.
const SHEET_N 4
const SHEET_BYTES 524288
; for each sheet: the window that has it + 1, how far it is written
static SHEETT 128
; what may be painted on now: left, top, right, bottom on the screen; right = 0: no limit but the window
static SHEETC 64

; the sheet of window win, or -1
fn sh_of win:i64 -> i64
  t = static SHEETT
  for i 0 SHEET_N
    if t.u64[i * 2] == win + 1
      ret i
    end
  end
  ret 0 - 1
endfn

; the sheet of window win, a free one if it has none yet; -1 when all are taken
fn sh_take win:i64 -> i64
  t = static SHEETT
  i = sh_of(win)
  if i >= 0
    ret i
  end
  for k 0 SHEET_N
    if t.u64[k * 2] == 0
      t.u64[k * 2] = win + 1
      t.u64[k * 2 + 1] = 0
      ret k
    end
  end
  ret 0 - 1
endfn

; the window is closing: its sheet is free again, and what the card kept of it is forgotten
fn sh_free win:i64
  t = static SHEETT
  i = sh_of(win)
  if i < 0
    ret
  end
  t.u64[i * 2] = 0
  t.u64[i * 2 + 1] = 0
  gq_forget()
endfn

; copy s into the sheet of window win at off. 0 when it does not fit or no sheet is free
fn sh_put win:i64 off:i64 s:buf -> i64
  a = static ASSETS
  t = static SHEETT
  n = len(s)
  if n == 0
    ret 0
  end
  if off u> SHEET_BYTES
    ret 0
  end
  if n u> SHEET_BYTES - off
    ret 0
  end
  i = sh_take(win)
  if i < 0
    ret 0
  end
  base = ASSET_ROOM + i * SHEET_BYTES + off
  for k 0 n
    a[base + k] = s[k]
  end
  top = t.u64[i * 2 + 1]
  ; written over: the card may hold the old pictures
  if off < top
    gq_forget()
  end
  if off + n > top
    t.u64[i * 2 + 1] = off + n
  end
  ret 1
endfn

fn sh_clip x0:i64 y0:i64 x1:i64 y1:i64
  c = static SHEETC
  c.u64[0] = x0
  c.u64[1] = y0
  c.u64[2] = x1
  c.u64[3] = y1
endfn

; the picture at ofs in the asset memory (wh = width << 16 | height) with its top left corner at (x, y), in colour col:
; only what lies inside the limits (SHEETC 4..7) is painted
fn sh_blit ofs:i64 x:i64 y:i64 wh:i64 col:i64
  c = static SHEETC
  w = wh >> 16
  h = wh & 65535
  x0 = imax(x, c.u64[4])
  y0 = imax(y, c.u64[5])
  x1 = imin(x + w, c.u64[6])
  y1 = imin(y + h, c.u64[7])
  if x1 <= x0
    ret
  end
  if y1 <= y0
    ret
  end
  if gq_on() != 0
    at = gq_find(GT_GLYPH, ofs, w, h)
    if at < 0
      ret
    end
    k = gq_quad(x0, y0, x1 - x0, y1 - y0, GK_GLYPH)
    gq_put(k + 5, 256)
    gq_put(k + 8, at >> 16)
    gq_put(k + 9, at & 0xffff)
    gq_put(k + 10, x)
    gq_put(k + 11, y)
    gq_put(k + 13, col)
    ret
  end
  if rp_on() != 0
    k = rp_new(OP_SHEET, x0, y0, x1, y1)
    rp_arg(k, 0, ofs)
    rp_arg(k, 1, (x << 32) | (y & 0xffffffff))
    rp_arg(k, 2, wh)
    rp_arg(k, 3, col)
    rp_arg(k, 4, gq_get(26))
    rp_seal(k, 5)
    ret
  end
  clip_to(x0, y0, x1, y1)
  sh_cpu(ofs, x, y, wh, col)
  clip(0, 0, 0, 0)
endfn
; what of it lies in the clip
fn sh_cpu ofs:i64 x:i64 y:i64 wh:i64 col:i64
  fb = static FB
  a = static ASSETS
  w = wh >> 16
  x0 = clx(x)
  x1 = clx(x + w)
  y0 = cly(y)
  y1 = cly(y + (wh & 65535))
  gw = gget(G_W)
  for py y0 y1
    src = ofs + (py - y) * w - x
    row = py * gw
    for px x0 x1
      cv = a[src + px]
      if cv != 0
        fb.u32[row + px] = mix(fb.u32[row + px], col, cv + (cv >> 7))
      end
    end
  end
endfn

; paint the pictures that recs names from the sheet of window win, the pen starting at x on the line y
fn sh_run win:i64 x:i64 y:i64 col:i64 recs:buf32
  a = static ASSETS
  t = static SHEETT
  c = static SHEETC
  i = sh_of(win)
  if i < 0
    ret
  end
  ; the content of the window, and inside it what the app asked for
  wx = wget(win, W_X)
  wy = wget(win, W_Y)
  x0 = imax(wx + 1, 0)
  y0 = imax(wy + TITLEH, 0)
  x1 = imin(wx + wget(win, W_W) - 1, gget(G_W))
  y1 = imin(wy + wget(win, W_H) - 1, gget(G_H))
  if c.u64[2] != 0
    x0 = imax(x0, c.u64[0])
    y0 = imax(y0, c.u64[1])
    x1 = imin(x1, c.u64[2])
    y1 = imin(y1, c.u64[3])
  end
  c.u64[4] = x0
  c.u64[5] = y0
  c.u64[6] = x1
  c.u64[7] = y1
  base = ASSET_ROOM + i * SHEET_BYTES
  top = t.u64[i * 2 + 1]
  n = len(recs) / 4
  pc = win * 128 + 127
  for k 0 n
    r = recs[k]
    at = (r & 0x1ffff) << 3
    if at + 8 <= top
      q = (base + at) / 2
      w = a.u16[q]
      h = a.u16[q + 1]
      if w * h != 0
        if at + 8 + w * h <= top
          bx = (a.u16[q + 2] ^ 0x8000) - 0x8000
          by = (a.u16[q + 3] ^ 0x8000) - 0x8000
          sh_blit(base + at + 8, x + (r >> 17) + bx, y - by, (w << 16) | h, col & 0xffffff)
        end
      end
    end
  end
  ; what the Task Manager counts as painted
  s = static AST
  s.u64[pc] = s.u64[pc] + n * 140
endfn

; ---------------------------------------------------------------- the typefaces NeOS brings along
; the files in the asset pack (tools/mkassets.py: P_FACES) as /system/fonts/<name>, made when the desktop starts: `sysd` is /system
fn faces_seed sysd:i64
  a = static ASSETS
  nb = static VNB2
  nb.u64[0] = 0x73746e6f66
  s = slice nb 0 5
  dir = vfs_make(sysd, s, VKIND_DIR)
  if dir == 0
    ret
  end
  for i 0 P_FACES_N
    e = P_FACES + i * 32
    off = a.u32[e / 4]
    n = a.u32[e / 4 + 1]
    m = 0
    while m < 24
      ch = a[e + 8 + m]
      if ch == 0
        break
      end
      nb[m] = ch
      m += 1
    end
    s = slice nb 0 m
    f = vfs_make(dir, s, VKIND_FILE)
    if f != 0
      s = slice a off n
      afs_write(f, 0, s, n)
    end
  end
endfn
