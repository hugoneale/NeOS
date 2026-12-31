; apps/fileop.p: file jobs. Files hands a copy, a move, a trip to the Recycle bin or back, a delete for good or the emptying of
; the bin to this engine, which does the work in steps, one slice per shell tick, so a long job never holds the desktop still.
;   A job that is over within 400 ms shows nothing: the first slice runs at once, so a small job is done before its caller returns.
;   A longer one opens a small window (A_MOVE) in which the files hop from one folder to the other. What it shows is measured:
;   the bar is bytes copied here plus bytes written to the sealed drive, the name is the file being worked on, and a file lands
;   in the picture each time a real one is finished.
;   Cancel is safe: a copy takes away what it had made so far, a move goes back where it came from, and a delete for good
;   stops and says how many are gone. A job that fails says why and what state the files are in; it never says "done".
; One job at a time: fop_busy() is 1 while one runs, and Files asks the user to wait.
const FO_STATE 0
const FO_KIND 1
const FO_N 2        ; entries in the lists
const FO_CUR 3      ; the entry being worked on
const FO_OFF 4      ; bytes of it done
const FO_TOTB 5
const FO_DONEB 6
const FO_DONEN 7
const FO_T0 8       ; real milliseconds when it began
const FO_WIN 9      ; its window, or 0
const FO_FWIN 10    ; the Files window that asked
const FO_ROOT 11    ; copy: the new top inode; move: the moved one
const FO_FROM 12
const FO_TO 13
const FO_BUDGET 14  ; bytes per slice, 0 = 2 MiB (the tests make it small)
const FO_SAVEDB 15
const FO_WHY 16     ; 1 no room or name taken, 2 the original changed or went away, 3 the drive could not be written
const FO_TEND 17    ; real milliseconds when it ended
const FO_PASS0 18   ; saves that had finished when the work here was done
const FO_OLDN 19
const FO_NEWN 20
const FO_LAND 21    ; motion clock when a file last arrived
const FO_SHOWN 22
const FO_ITEMS 23   ; removals per slice, 0 = 48
const FO_SAVEDN 24
const FO_DRIVE 25   ; a drive is mounted: the job ends when its files are on it
const FO_LEFT 26    ; delete: entries still to remove, from the end of the list
const FO_BACK 27    ; after a stop or a failure: 1 it is back where it was, 2 it could not go back
const FO_VIEW 28    ; the state the window shows: the job's, and when the job is over the way it ended, while the window fades
const FO_AX 40
const FO_BX 41
const FO_CY 42
const FOS_WORK 1
const FOS_SAVE 2
const FOS_DONE 3
const FOS_FAIL 4
const FOS_STOP 5
const FOK_COPY 1
const FOK_MOVE 2
const FOK_BIN 3
const FOK_BACK 4
const FOK_DEL 5
const FOK_EMPTY 6
static FOJ 512
static FOS 65536    ; the inodes of the job, a folder before what is in it
static FOD 65536    ; copy: the new inode of each
static FOP 65536    ; the entry of the folder each is in
static FON 64       ; the name the top one gets
static FOO 64       ; the name a moved one had
static FOT 160

fn fo_get k:i64 -> i64
  j = static FOJ
  ret j.u64[k]
endfn
fn fo_set k:i64 v:i64
  j = static FOJ
  j.u64[k] = v
endfn

; 1 while a job is working or waiting for the drive
fn fop_busy -> i64
  st = fo_get(FO_STATE)
  if st == FOS_WORK
    ret 1
  end
  if st == FOS_SAVE
    ret 1
  end
  ret 0
endfn

fn fo_begin win:i64 kind:i64
  old = fo_get(FO_WIN)
  if old != 0
    if wget(old, W_USED) != 0
      if wget(old, W_APP) == A_MOVE
        wm_close(old)
      end
    end
  end
  b = fo_get(FO_BUDGET)
  it = fo_get(FO_ITEMS)
  for k 0 48
    fo_set(k, 0)
  end
  fo_set(FO_BUDGET, b)
  fo_set(FO_ITEMS, it)
  fo_set(FO_STATE, FOS_WORK)
  fo_set(FO_KIND, kind)
  fo_set(FO_FWIN, win)
  fo_set(FO_T0, mo_real())
  fo_set(FO_DRIVE, pst_ready())
endfn

fn fo_add ino:i64 par:i64
  n = fo_get(FO_N)
  if n >= VMAXINO
    ret
  end
  s = static FOS
  d = static FOD
  p = static FOP
  s.u64[n] = ino
  d.u64[n] = 0
  p.u64[n] = par
  fo_set(FO_N, n + 1)
  if vget(ino, V_KIND) == VKIND_FILE
    fo_set(FO_TOTB, fo_get(FO_TOTB) + vget(ino, V_SIZE))
  end
endfn

; everything inside the entries from index i on joins the list, each folder before what it holds
fn fo_walk i:i64
  s = static FOS
  while i < fo_get(FO_N)
    ino = s.u64[i]
    if vget(ino, V_KIND) == VKIND_DIR
      for c 2 VMAXINO
        if vget(c, V_KIND) != 0
          if vget(c, V_PARENT) == ino
            fo_add(c, i)
          end
        end
      end
    end
    i += 1
  end
endfn

; tell the Files window that asked, when it is still there
fn fo_say k:i64
  w = fo_get(FO_FWIN)
  if w == 0
    ret
  end
  if wget(w, W_USED) == 0
    ret
  end
  if wget(w, W_APP) != A_FILES
    ret
  end
  files_say(w, k)
endfn

; what the window shows
fn fo_view -> i64
  st = fo_get(FO_STATE)
  if st == 0
    st = fo_get(FO_VIEW)
  end
  ret st
endfn

; the job is over; with no window there is nothing left to show
fn fo_end st:i64
  fo_set(FO_VIEW, st)
  fo_set(FO_STATE, st)
  fo_set(FO_TEND, mo_real())
  if fo_get(FO_WIN) == 0
    fo_set(FO_STATE, 0)
  end
endfn

fn fo_finish
  kind = fo_get(FO_KIND)
  k = AT_FILES_PASTED
  if kind == FOK_COPY
    files_push(FU_MADE, fo_get(FO_ROOT), fo_get(FO_TO))
  end
  if kind == FOK_MOVE
    k = AT_FILES_MOVED
  end
  if kind == FOK_BIN
    k = AT_FILES_BINNED
  end
  if kind == FOK_BACK
    k = AT_FILES_RESTORED
  end
  if kind >= FOK_DEL
    k = AT_FILES_GONE
  end
  fo_say(k)
  fo_set(FO_LAND, mo_clock())
  fo_end(FOS_DONE)
endfn

; a moved thing returns to its folder under its old name
fn fo_put_back
  ino = fo_get(FO_ROOT)
  ob = static FOO
  n = fo_get(FO_OLDN)
  s = slice ob 0 n
  fo_set(FO_BACK, 2)
  if vget(ino, V_KIND) != 0
    if vfs_move(ino, fo_get(FO_FROM), s) != 0
      files_pop(ino)
      fo_set(FO_BACK, 1)
    end
  end
endfn

; take back what can be taken back: the copy made so far goes away, a moved thing goes home
fn fo_revert
  kind = fo_get(FO_KIND)
  if kind == FOK_COPY
    r = fo_get(FO_ROOT)
    if r != 0
      vfs_remove(r)
      fo_set(FO_ROOT, 0)
    end
    fo_set(FO_BACK, 1)
  end
  if kind >= FOK_MOVE
    if kind <= FOK_BACK
      fo_put_back()
    end
  end
endfn

fn fo_fail why:i64
  fo_revert()
  fo_set(FO_WHY, why)
  k = AT_FILES_NOROOM
  if why == 2
    k = AT_FILES_CHANGED
  end
  if why == 3
    k = AT_FILES_NODRIVE
  end
  fo_say(k)
  fo_end(FOS_FAIL)
endfn

; 1 when the job can still be stopped: not while a delete for good waits for the drive, there is nothing to take back then
fn fop_can_stop -> i64
  st = fo_get(FO_STATE)
  if st == FOS_WORK
    ret 1
  end
  if st == FOS_SAVE
    if fo_get(FO_KIND) < FOK_DEL
      ret 1
    end
  end
  ret 0
endfn

fn fop_cancel
  if fop_can_stop() == 0
    ret
  end
  fo_revert()
  fo_say(AT_FILES_STOPPED)
  fo_end(FOS_STOP)
endfn

; the work here is done: with a drive the job goes on until its files are written there
fn fo_worked
  if fo_get(FO_DRIVE) != 0
    fo_set(FO_STATE, FOS_SAVE)
    fo_set(FO_PASS0, pst_passes())
    ret
  end
  fo_finish()
endfn

; one slice of a copy: folders are made, files filled a piece at a time. A file's size is what has been copied of it, so the
; packer (vpack) keeps every byte when it moves things to make room
fn fo_copy_step
  s = static FOS
  d = static FOD
  p = static FOP
  left = fo_get(FO_BUDGET)
  if left == 0
    left = 2097152
  end
  made = 64
  n = fo_get(FO_N)
  while left > 0
    i = fo_get(FO_CUR)
    if i >= n
      break
    end
    if made == 0
      break
    end
    src = s.u64[i]
    kd = vget(src, V_KIND)
    if kd == 0
      fo_fail(2)
      ret
    end
    j = d.u64[i]
    if j == 0
      to = fo_get(FO_TO)
      nb = static FON
      nl = fo_get(FO_NEWN)
      if i > 0
        to = d.u64[p.u64[i]]
        nl = vfs_name(src, nb)
      end
      nm = slice nb 0 nl
      j = vfs_make(to, nm, kd)
      if j == 0
        fo_fail(1)
        ret
      end
      if i == 0
        fo_set(FO_ROOT, j)
      end
      d.u64[i] = j
      fo_set(FO_OFF, 0)
      made -= 1
      if vfs_big(src) != 0
        ; its bytes are on the drive: the copy is made there, a piece each round (shell/bigfile.p), and this job watches it grow
        vset(j, V_OFF, VBIG)
        vset(j, V_CAP, src + 1)
        x = static VX
        x.u64[2] = 1
        ret
      end
      if kd == VKIND_FILE
        if vgrow(j, vget(src, V_SIZE)) == 0
          fo_fail(1)
          ret
        end
      end
    end
    if vget(j, V_KIND) != kd
      ; somebody removed the copy while it was being made; one of a large file goes away when the drive has no room for it
      if vfs_big(src) != 0
        fo_fail(3)
      else
        fo_fail(2)
      end
      ret
    end
    fin = 1
    big = vfs_big(j)
    if vfs_big(src) != big
      ; the original grew and went to the drive while it was copied in memory
      fo_fail(2)
      ret
    end
    if big != 0
      off = vget(j, V_SIZE)
      fo_set(FO_DONEB, fo_get(FO_DONEB) + off - fo_get(FO_OFF))
      fo_set(FO_OFF, off)
      if vget(j, V_CAP) != 0
        ret
      end
      if off != vget(src, V_SIZE)
        fo_fail(2)
        ret
      end
      kd = 0
    end
    if kd == VKIND_FILE
      sz = vget(src, V_SIZE)
      off = fo_get(FO_OFF)
      if off > sz
        off = sz
      end
      m = imin(sz - off, left)
      if vgrow(j, off + m) == 0
        fo_fail(1)
        ret
      end
      vd = static VD
      a = vget(src, V_OFF) + off
      b = vget(j, V_OFF) + off
      for q 0 m
        vd[b + q] = vd[a + q]
      end
      off += m
      left -= m
      vset(j, V_SIZE, off)
      fo_set(FO_OFF, off)
      fo_set(FO_DONEB, fo_get(FO_DONEB) + m)
      if off < sz
        fin = 0
      else
        vset(j, V_VER, pst_bump())
      end
    end
    if fin != 0
      fo_set(FO_CUR, i + 1)
      fo_set(FO_DONEN, fo_get(FO_DONEN) + 1)
      fo_set(FO_LAND, mo_clock())
    end
  end
  if fo_get(FO_CUR) >= n
    fo_worked()
  end
endfn

; one slice of a delete for good: from the end of the list, so what is in a folder goes before the folder
fn fo_del_step
  s = static FOS
  it = fo_get(FO_ITEMS)
  if it == 0
    it = 48
  end
  while it > 0
    l = fo_get(FO_LEFT)
    if l == 0
      break
    end
    l -= 1
    fo_set(FO_LEFT, l)
    fo_set(FO_CUR, l)
    ino = s.u64[l]
    if vget(ino, V_KIND) != 0
      if vget(ino, V_KIND) == VKIND_FILE
        fo_set(FO_DONEB, fo_get(FO_DONEB) + vget(ino, V_SIZE))
      end
      vfs_remove(ino)
    end
    fo_set(FO_DONEN, fo_get(FO_DONEN) + 1)
    fo_set(FO_LAND, mo_clock())
    it -= 1
  end
  if fo_get(FO_LEFT) == 0
    if fo_get(FO_KIND) == FOK_EMPTY
      files_forget()
    end
    fo_worked()
  end
endfn

; waiting for the drive: count what of the job is written there. Only what is under /home is kept on the drive at all
fn fo_save_step
  pst_hurry()
  kind = fo_get(FO_KIND)
  if kind >= FOK_DEL
    if pst_passes() != fo_get(FO_PASS0)
      if pst_drops() == 0
        fo_finish()
      else
        if pst_fails() != 0
          fo_fail(3)
        end
      end
    end
    ret
  end
  s = static FOS
  if kind == FOK_COPY
    s = static FOD
  end
  home = files_path(AT_P_HOMES)
  n = fo_get(FO_N)
  sb = 0
  sn = 0
  for i 0 n
    ino = s.u64[i]
    ok = 0
    if vget(ino, V_KIND) == 0
      ok = 1
    else
      if vfs_is_under(ino, home) == 0
        ok = 1
      end
      if pst_mark(ino) == vget(ino, V_VER)
        ok = 1
      end
    end
    if ok != 0
      sn += 1
      if vget(ino, V_KIND) == VKIND_FILE
        sb += vget(ino, V_SIZE)
      end
    end
  end
  fo_set(FO_SAVEDB, sb)
  if sn > fo_get(FO_SAVEDN)
    fo_set(FO_LAND, mo_clock())
  end
  fo_set(FO_SAVEDN, sn)
  if sn >= n
    fo_finish()
    ret
  end
  if pst_passes() != fo_get(FO_PASS0)
    if pst_fails() != 0
      fo_fail(3)
    end
  end
endfn

; once per shell tick, and once when a job begins
fn fop_step
  st = fo_get(FO_STATE)
  if st == 0
    ret
  end
  if st == FOS_WORK
    if fo_get(FO_KIND) == FOK_COPY
      fo_copy_step()
    else
      fo_del_step()
    end
    st = fo_get(FO_STATE)
  else
    if st == FOS_SAVE
      fo_save_step()
      st = fo_get(FO_STATE)
    end
  end
  now = mo_real()
  if st <= FOS_SAVE
    if st != 0
      if fo_get(FO_SHOWN) == 0
        if now - fo_get(FO_T0) >= 400
          fo_set(FO_SHOWN, 1)
          fo_set(FO_WIN, wm_open(A_MOVE))
        end
      end
    end
    ret
  end
  win = fo_get(FO_WIN)
  if win == 0
    fo_set(FO_STATE, 0)
    ret
  end
  age = now - fo_get(FO_TEND)
  if st == FOS_DONE
    if age > 900
      wm_close(win)
    end
  end
  if st == FOS_STOP
    if age > 2400
      wm_close(win)
    end
  end
endfn

; the window was closed: a running job goes on without it
fn fop_closed win:i64
  if win == fo_get(FO_WIN)
    fo_set(FO_WIN, 0)
    if fop_busy() == 0
      fo_set(FO_STATE, 0)
    end
  end
endfn

; ---------------------------------------------------------------- what Files asks for
; copy src into dir as name; 0 when another job runs or a folder would go into itself
fn fop_copy win:i64 src:i64 dir:i64 name:buf -> i64
  if fop_busy() != 0
    ret 0
  end
  if vget(src, V_KIND) == VKIND_DIR
    if vfs_is_under(dir, src) != 0
      ret 0
    end
  end
  if vfs_bigin(src) != 0
    ; files kept on the drive stay in /home (vfs_copy)
    if vfs_top(dir) != vfs_top(src)
      ret 0
    end
    if vfs_fits(src, dir, len(name)) == 0
      ret 0
    end
  end
  fo_begin(win, FOK_COPY)
  nb = static FON
  n = imin(len(name), 31)
  for k 0 n
    nb[k] = name[k]
  end
  fo_set(FO_NEWN, n)
  fo_set(FO_FROM, vget(src, V_PARENT))
  fo_set(FO_TO, dir)
  fo_add(src, 0)
  fo_walk(0)
  fop_step()
  ret 1
endfn

; move ino into dir as name (kind FOK_MOVE, FOK_BIN or FOK_BACK); 0 when it cannot go there, and then nothing has changed
fn fop_move win:i64 kind:i64 ino:i64 dir:i64 name:buf -> i64
  if fop_busy() != 0
    ret 0
  end
  from = vget(ino, V_PARENT)
  fo_begin(win, kind)
  ob = static FOO
  fo_set(FO_OLDN, vfs_name(ino, ob))
  fo_set(FO_FROM, from)
  fo_set(FO_TO, dir)
  fo_set(FO_ROOT, ino)
  nb = static FON
  n = imin(len(name), 31)
  for k 0 n
    nb[k] = name[k]
  end
  to = slice nb 0 n
  files_push(FU_MOVED, ino, from)
  if vfs_move(ino, dir, to) == 0
    files_pop(ino)
    fo_set(FO_STATE, 0)
    ret 0
  end
  if kind == FOK_BIN
    vset(ino, V_FROM, from)
  end
  fo_add(ino, 0)
  fo_walk(0)
  n = fo_get(FO_N)
  fo_set(FO_CUR, n)
  fo_set(FO_DONEN, n)
  fo_set(FO_DONEB, fo_get(FO_TOTB))
  fo_worked()
  ret 1
endfn

; delete ino for good, or with kind FOK_EMPTY everything in folder ino
fn fop_delete win:i64 kind:i64 ino:i64 -> i64
  if fop_busy() != 0
    ret 0
  end
  fo_begin(win, kind)
  fo_set(FO_FROM, vget(ino, V_PARENT))
  if kind == FOK_EMPTY
    fo_set(FO_FROM, ino)
    for c 2 VMAXINO
      if vget(c, V_KIND) != 0
        if vget(c, V_PARENT) == ino
          fo_add(c, 0)
        end
      end
    end
  else
    fo_add(ino, 0)
  end
  fo_walk(0)
  fo_set(FO_LEFT, fo_get(FO_N))
  fop_step()
  ret 1
endfn

; ---------------------------------------------------------------- the window
; how far the job is, 0 to 100, from what has been measured: bytes (or items when there are no bytes) done here, and with a
; drive the same again written there. A move is done here at once, so only the drive counts for it
fn fop_pct -> i64
  st = fo_view()
  if st == FOS_DONE
    ret 100
  end
  num = fo_get(FO_DONEB)
  den = fo_get(FO_TOTB)
  sv = fo_get(FO_SAVEDB)
  if den == 0
    num = fo_get(FO_DONEN)
    den = fo_get(FO_N)
    sv = fo_get(FO_SAVEDN)
  end
  kind = fo_get(FO_KIND)
  if fo_get(FO_DRIVE) != 0
    if kind >= FOK_DEL
      ; the drive forgets them in one go at the end: the last tenth of the bar
      num = num * 9
      den = den * 10
    else
      if kind == FOK_COPY
        num += sv
        den = den * 2
      else
        num = sv
      end
    end
  end
  if den == 0
    ret 0
  end
  pc = num * 100 / den
  ret imin(pc, 99)
endfn

; the place on the path between the two folders, u from 0 to 1000: x << 16 | y. The path is a hop, highest in the middle
fn fo_arc u:i64 -> i64
  ax = fo_get(FO_AX)
  bx = fo_get(FO_BX)
  px = ax + (bx - ax) * u / 1000
  py = fo_get(FO_CY) - 14 - 58 * 4 * u * (1000 - u) / 1000000
  ret (px << 16) | py
endfn

; a four-point twinkle
fn fo_spark cx:i64 cy:i64 r:i64 p:i64
  col = p & 0xffffff
  a = p >> 24
  ; three layers, each shorter and thicker than the one before: arms that taper to a point
  for k 0 3
    l = r - k * r / 3
    t = k + 1
    rrect(cx - t, cy - l, t * 2, l * 2, pk(t, col, a))
    rrect(cx - l, cy - t, l * 2, t * 2, pk(t, col, a))
  end
endfn

; text k into FOT at n; returns the new length
fn fo_app n:i64 k:i64 -> i64
  t = static FOT
  a = static ATB
  m = atext(k)
  for i 0 m
    if n < 150
      t[n] = a[i]
      n += 1
    end
  end
  ret n
endfn
fn fo_app_size n:i64 v:i64 -> i64
  t = static FOT
  z = static FSZ
  m = fsize(v, z)
  for i 0 m
    t[n] = z[i]
    n += 1
  end
  ret n
endfn

; the folder picture of one end: the bin when that is where it is, else a folder
fn fo_end_glyph dir:i64 -> i64
  b = files_bin(0)
  if b != 0
    if vfs_is_under(dir, b) != 0
      ret 31
    end
  end
  ret 1
endfn

fn fo_name_under dir:i64 cx:i64 y:i64
  t = static FOT
  n = vfs_name(dir, t)
  if dir == 1
    n = fo_app(0, AT_FILES_DRIVE)
  end
  s = slice t 0 n
  dsc(F_SMALL, cx - 75, y, s, fit(150, th_muted()))
endfn

; the sentence under the heading when the job is over: what state the files are in
fn fo_outcome -> i64
  st = fo_view()
  kind = fo_get(FO_KIND)
  back = fo_get(FO_BACK)
  why = fo_get(FO_WHY)
  if st == FOS_DONE
    ret AT_FO_DONE
  end
  if kind == FOK_COPY
    if st == FOS_STOP
      ret AT_FO_STOP_COPY
    end
    if why == 1
      ret AT_FO_FAIL_ROOM
    end
    if why == 2
      ret AT_FO_FAIL_GONE
    end
    ret AT_FO_FAIL_DRIVE_C
  end
  if kind >= FOK_DEL
    if st == FOS_STOP
      ret AT_FO_STOP_DEL
    end
    ret AT_FO_FAIL_DRIVE_D
  end
  if back == 2
    ret AT_FO_NOT_BACK
  end
  if st == FOS_STOP
    ret AT_FO_STOP_MOVE
  end
  ret AT_FO_FAIL_DRIVE_M
endfn

fn fop_draw win:i64 x:i64 y:i64 w:i64 h:i64
  appcard(x, y, w, h)
  st = fo_view()
  kind = fo_get(FO_KIND)
  ink = th_ink()
  mut = th_muted()
  top = y + TITLEH
  t = mo_clock()
  still = ss_get(S_REDUCE)
  run = fop_busy()
  ax = x + 78
  bx = x + w - 78
  cy = top + 104
  mid = x + w / 2
  fo_set(FO_AX, ax)
  fo_set(FO_BX, bx)
  fo_set(FO_CY, cy)
  n = fo_get(FO_N)
  rose = mix(th_acc(), 0xffffff, 110)
  ; the ground under each end
  rrect(ax - 40, cy + 34, 80, 10, pk(5, rose, 70))
  rrect(bx - 40, cy + 34, 80, 10, pk(5, rose, 70))
  ; the path: a row of dots, one of them lit and walking while the job runs
  lit = 99
  if run != 0
    if still == 0
      lit = (t / 110) % 11
    end
  end
  for k 0 11
    q = fo_arc(140 + k * 72)
    r = 2
    a = 90
    if k == lit
      r = 3
      a = 230
    end
    rrect((q >> 16) - r, (q & 0xffff) - r, r * 2, r * 2, pk(r, rose, a))
  end
  ; the files on their way: as many as are still to go, three at most, each a picture of the kind being worked on
  if run != 0
    cur = fo_get(FO_CUR)
    g = 71
    if cur < n
      s = static FOS
      if vget(s.u64[cur], V_KIND) == VKIND_DIR
        g = 1
      end
    end
    fly = imin(imax(n - fo_get(FO_DONEN), 1), 3)
    if still != 0
      q = fo_arc(500)
      icon(g, (q >> 16) - 18, (q & 0xffff) - 18, 36, PU_SLATE)
    else
      for k 0 fly
        u = ((t + k * 430) % 1290) * 1000 / 1290
        e = u * u / 1000 * (3000 - 2 * u) / 1000
        q = fo_arc(e)
        sz = 22 + 20 * 4 * e * (1000 - e) / 1000000
        if kind >= FOK_DEL
          ; what is deleted grows small on the way and is gone at the end
          sz = sz * (1000 - e * e / 1000) / 1000
        end
        if sz >= 6
          icon(g, (q >> 16) - sz / 2, (q & 0xffff) - sz / 2, sz, PU_SLATE)
        end
      end
    end
  end
  ; the two ends. The one under the pointer rises a little; the far one swells for a moment each time a file arrives
  sa = 68
  sb = 68
  mx = gget(G_MX)
  my = gget(G_MY)
  if my > cy - 36
    if my < cy + 36
      if mx > ax - 36
        if mx < ax + 36
          sa = 76
        end
      end
      if mx > bx - 36
        if mx < bx + 36
          sb = 76
        end
      end
    end
  end
  age = t - fo_get(FO_LAND)
  if still != 0
    age = 9999
  end
  if fo_get(FO_LAND) == 0
    age = 9999
  end
  if age < 260
    sb += 10 * (260 - age) / 260
  end
  icon(fo_end_glyph(fo_get(FO_FROM)), ax - sa / 2, cy - sa / 2 - (sa - 68) / 2, sa, PU_AMBER)
  if kind >= FOK_DEL
    ; nowhere: a small pale cloud that twinkles
    cl = mix(th_card(), rose, 90)
    rrect(bx - 30, cy - 6, 60, 26, pk(13, cl, 256))
    rrect(bx - 18, cy - 22, 30, 30, pk(15, cl, 256))
    rrect(bx - 2, cy - 14, 26, 26, pk(13, cl, 256))
    tw = 5
    if still == 0
      tw = 4 + ((t / 90) % 6)
      if tw > 6
        tw = 13 - tw
      end
    end
    fo_spark(bx + 26, cy - 24, tw + 2, (200 << 24) | rose)
    fo_spark(bx - 30, cy - 14, 9 - tw, (160 << 24) | rose)
  else
    dg = 1
    if kind == FOK_BIN
      dg = 31
    end
    icon(dg, bx - sb / 2, cy - sb / 2 - (sb - 68) / 2, sb, PU_AMBER)
  end
  if age < 520
    ; twinkles rise from where the file landed and fade
    al = 256 * (520 - age) / 520
    up = age / 26
    fo_spark(bx - 34, cy - 36 - up, 8, (al << 24) | rose)
    fo_spark(bx + 38, cy - 28 - up, 7, (al << 24) | rose)
    fo_spark(bx + 6, cy - 54 - up, 6, (al << 24) | rose)
  end
  fo_name_under(fo_get(FO_FROM), ax, cy + 50)
  if kind < FOK_DEL
    fo_name_under(fo_get(FO_TO), bx, cy + 50)
  else
    dkc(F_SMALL, bx - 75, 150, cy + 50, AT_FO_NOWHERE, mut)
  end
  ; over: a tick in a green round, or a calm amber mark when it did not go through
  if st >= FOS_DONE
    col = 0x7cc79a
    if st != FOS_DONE
      col = 0xe9b06a
    end
    rrect(mid - 21, cy - 21, 42, 42, pk(21, col, 256))
    if st == FOS_DONE
      ic_at(mid - 12, cy - 12, 24, 0xffffff)
      ic_l(5, 12, 10, 17)
      ic_l(10, 17, 19, 7)
    else
      rrect(mid - 2, cy - 12, 4, 15, pk(2, 0xffffff, 256))
      rrect(mid - 2, cy + 7, 4, 4, pk(2, 0xffffff, 256))
    end
  end
  ; words: what is being done, to which file, and how much of it is done
  tx = x + 24
  hy = top + 178
  tb = static FOT
  hk = AT_FO_V1 + kind - 1
  if st == FOS_STOP
    hk = AT_FO_HSTOP
  end
  if st == FOS_FAIL
    hk = AT_FO_HFAIL
  end
  if st == FOS_DONE
    hk = AT_FO_DONE
  end
  dk(F_BODY, tx, hy, hk, ink)
  if run != 0
    cur = fo_get(FO_CUR)
    nl = 0
    if st == FOS_SAVE
      sk = AT_FO_SAVING
      if kind >= FOK_DEL
        sk = AT_FO_SAVING_D
      end
      nl = fo_app(0, sk)
    else
      if cur < n
        s2 = static FOS
        nl = vfs_name(s2.u64[cur], tb)
      end
    end
    ns = slice tb 0 nl
    dtf(F_SMALL, tx, hy + 28, ns, fit(w - 48, mut))
  else
    if st != FOS_DONE
      dk(F_SMALL, tx, hy + 28, fo_outcome(), mut)
    end
  end
  ; the bar and the count show what is done. After a copy or a move was taken back there is nothing done to show
  shown = 1
  if st >= FOS_FAIL
    if kind < FOK_DEL
      shown = 0
    end
  end
  if shown != 0
    pc = fop_pct()
    bw = w - 48 - 56
    bar(tx, hy + 62, bw, pc, th_soft())
    nl = uw_utoa(tb, 0, pc)
    tb[nl] = 37
    nl += 1
    ps = slice tb 0 nl
    dsr(F_SMALL, x + w - 24, hy + 55, ps, mut)
    ; "3 of 12 items" and, when there are bytes to count, "1.2 MB of 4.0 MB"
    nl = uw_utoa(tb, 0, fo_get(FO_DONEN))
    nl = fo_app(nl, AT_FO_OF)
    nl = uw_utoa(tb, nl, n)
    ik = AT_FILES_ITEMS
    if n == 1
      ik = AT_FILES_ITEM
    end
    nl = fo_app(nl, ik)
    if fo_get(FO_TOTB) > 0
      nl = fo_app(nl, AT_FO_DOT)
      nl = fo_app_size(nl, fo_get(FO_DONEB))
      nl = fo_app(nl, AT_FO_OF)
      nl = fo_app_size(nl, fo_get(FO_TOTB))
    end
    cs = slice tb 0 nl
    dt(F_SMALL, tx, hy + 82, cs, mut)
  end
  by = y + h - 52
  if fop_can_stop() != 0
    btn(1, x + w - 24 - 96, by, 96, AT_FILES_CANCEL)
  else
    if run == 0
      hot_set(1)
      btn(2, x + w - 24 - 96, by, 96, AT_FO_CLOSE)
    end
  end
endfn

fn fop_click win:i64 hit:i64
  if hit == 1
    fop_cancel()
  end
  if hit == 2
    wm_close(win)
  end
endfn

; Esc stops a running job; Esc or Enter closes the window of one that is over
fn fop_key win:i64 c:i64
  if fop_busy() != 0
    if c == 27
      fop_cancel()
    end
    ret
  end
  if c == 27
    wm_close(win)
  end
  if c == 13
    wm_close(win)
  end
endfn
