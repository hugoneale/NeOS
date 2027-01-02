; cursor.p: which mouse pointer to show, and where its picture is (tools/cursors.py draws them). Compact P-Type (lowered by `p op`).
; Whatever is painted says what the pointer looks like over it: cur_area. The last one painted lies on top, so it decides; a sheet of glass
; asks for the arrow. cur_pick turns that into CRS word 0 at the end of a frame, and one of three draws it: the shell itself in the
; simulator, boot/cursor.p straight on the screen, gpu/exec.p on the graphics card.
const CU_ARROW 0
const CU_TEXT 1
const CU_HAND 2
const CU_EW 3
const CU_NS 4
const CU_NWSE 5
const CU_NESW 6
const CU_WAIT 7
const CU_NONE 15          ; nothing: after the eight pictures of the waiting one
const CU_N 600
static CRS 16
static CRA 9608

fn cur_clear
  t = static CRA
  t.u64[0] = 0
endfn
fn cur_area x:i64 y:i64 w:i64 h:i64 k:i64
  t = static CRA
  n = t.u64[0]
  if n >= CU_N
    ret
  end
  t.u64[n * 2 + 1] = ((x + 8192) << 32) | (y + 8192)
  t.u64[n * 2 + 2] = (w << 32) | (h << 8) | k
  t.u64[0] = n + 1
endfn
fn cur_at x:i64 y:i64 -> i64
  t = static CRA
  i = t.u64[0]
  while i > 0
    i -= 1
    p = t.u64[i * 2 + 1]
    q = t.u64[i * 2 + 2]
    dx = x + 8192 - (p >> 32)
    dy = y + 8192 - (p & 0xffffffff)
    if dx >= 0
      if dy >= 0
        if dx < q >> 32
          if dy < (q >> 8) & 0xffffff
            ret q & 255
          end
        end
      end
    end
  end
  ret CU_ARROW
endfn

fn cur_set k:i64
  c = static CRS
  c.u64[0] = k
endfn
fn cur_kind -> i64
  c = static CRS
  ret c.u64[0]
endfn

; the shape for this frame
fn cur_pick
  k = cur_at(gget(G_MX), gget(G_MY))
  if gget(G_STAGE) == ST_DESK
    d = gget(G_DRAG)
    if d != 0
      ; the shape stays through a drag, wherever the hand goes
      k = CU_ARROW
      v = gget(G_DKIND)
      if v == 2
        k = CU_NWSE
      end
      if v == 3
        k = CU_EW
      end
      if v == 4
        k = CU_NS
      end
    end
  end
  if mds_away() != 0
    k = CU_NONE
  end
  if gget(G_POWER) != 0
    k = CU_WAIT
  end
  cur_set(k)
endfn

; the picture: byte offset in the asset pack. The waiting one turns
fn cur_pic -> i64
  k = cur_kind()
  if k == CU_WAIT
    k += mo_clock() / 90 % 8
  end
  ret I_CUR + k * I_CUR_W * I_CUR_W * 4
endfn
; the point in the picture that points, x << 16 | y (HOT in tools/cursors.py)
fn cur_hot -> i64
  k = cur_kind()
  if k == CU_ARROW
    ret 9 << 16 | 6
  end
  if k == CU_HAND
    ret 15 << 16 | 6
  end
  ret 20 << 16 | 20
endfn
