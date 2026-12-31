; apps/vfs.p: the NeOS virtual file system the apps use: a tree of files and folders in RAM.
; This is the interface the storage work plugs into (NeoFS): apps only ever call the vfs_* functions below,
; so replacing the bodies with block-device-backed ones changes nothing in Files, Editor, Terminal or Viewer.
;   inodes are small integers (root = 1, 0 = none)    paths use '/' and may be relative to a folder inode
;   vfs_find/vfs_make/afs_read/afs_write/vfs_trunc/vfs_remove/afs_rename/vfs_copy/vfs_list/vfs_path/afs_resolve
const VKIND_FILE 1
const VKIND_DIR 2
const VMAXINO 8192
const VSTRIDE 13
const VARENA 33554432
const V_KIND 0
const V_PARENT 1
const V_OFF 2
const V_SIZE 3
const V_CAP 4
const V_TIME 5
const V_NLEN 6
const V_NAME 7
const V_VER 11
const V_FROM 12
; a file kept on the drive: its bytes are not in VD. V_OFF holds this mark, V_CAP is 0, or, while it is still being copied, the number
; of the file it is copied from + 1. Only the NeOS image has such files (shell/bigfile.p reads and writes them); music, films and
; photos are larger than the memory set aside for the home folder
const VBIG 4611686018427387904
; from this size on a file is kept on the drive: more than 2 MiB, the most that devices share with each other (HV_BIG, shell/hive.p)
const VBIGAT 2097153
; what happened to the names of such files and is still to be done on the drive: for each of up to VLOGN steps the lengths of two paths,
; then the path it had (from byte 16) and the path it has (from byte 1024). shell/bigfile.p does them, in order, before anything else
; there. VX cells: 2 a copy waits to be made, 3 steps noted, 4 a name changed or went away
const VLOGN 32
static VLG 65536
static VN 851968
static VD 33554432
static VX 1024
static VNB 64
static VNB2 64

fn vget i:i64 k:i64 -> i64
  t = static VN
  ret t.u64[i * VSTRIDE + k]
endfn

fn vset i:i64 k:i64 v:i64
  t = static VN
  t.u64[i * VSTRIDE + k] = v
endfn

fn vfs_kind i:i64 -> i64
  ret vget(i, V_KIND)
endfn

fn vfs_big i:i64 -> i64
  if vget(i, V_KIND) != VKIND_FILE
    ret 0
  end
  if vget(i, V_OFF) == VBIG
    ret 1
  end
  ret 0
endfn

; is i a file kept on the drive, or a folder with one in it
fn vfs_bigin i:i64 -> i64
  for c 2 VMAXINO
    if vfs_big(c) != 0
      if vfs_is_under(c, i) != 0
        ret 1
      end
    end
  end
  ret 0
endfn

; the entry of the root that i is in, or is
fn vfs_top i:i64 -> i64
  c = i
  while c > 1
    p = vget(c, V_PARENT)
    if p <= 1
      break
    end
    c = p
  end
  ret c
endfn

; letters in the path of i, and how deep it lies: length << 8 | depth
fn vfs_far i:i64 -> i64
  n = 0
  d = 0
  c = i
  while c > 1
    n += 1 + (vget(c, V_NLEN) & 255)
    d += 1
    c = vget(c, V_PARENT)
  end
  ret (n << 8) | d
endfn

; may i be in dir under a name of nl letters: a name has at most 31, nothing in i comes to lie deeper than vfs_make allows, and the path
; of a file kept on the drive stays one that the drive opens (255)
fn vfs_fits i:i64 dir:i64 nl:i64 -> i64
  if nl > 31
    ret 0
  end
  a = vfs_far(i)
  b = vfs_far(dir)
  dn = (b >> 8) + 1 + nl - (a >> 8)
  dd = (b & 255) + 1 - (a & 255)
  for c 2 VMAXINO
    if vget(c, V_KIND) != 0
      if vfs_is_under(c, i) != 0
        f = vfs_far(c)
        if (f & 255) + dd > 23
          ret 0
        end
        if vfs_big(c) != 0
          if (f >> 8) + dn > 255
            ret 0
          end
        end
      end
    end
  end
  ret 1
endfn

; a step for the drive, first half: where i is now. 0 when there is no room for another step, and then the name must stay
fn vfs_log_from i:i64 -> i64
  x = static VX
  l = static VLG
  k = x.u64[3]
  if k >= VLOGN
    ret 0
  end
  o = k * 2048 + 16
  p = slice l o 1000
  l.u64[k * 256] = vfs_path(i, p)
  ret 1
endfn

; and the second: where i is after the change
fn vfs_log_to i:i64
  x = static VX
  l = static VLG
  k = x.u64[3]
  o = k * 2048 + 1024
  p = slice l o 1000
  l.u64[k * 256 + 1] = vfs_path(i, p)
  x.u64[3] = k + 1
endfn

; file i is about to be removed and copies of it may still be under way (a move done as copy and remove). The first of them takes over
; its bytes on the drive, which are the ones it was going to get; the others go on from that one
fn vfs_heir i:i64
  own = vget(i, V_CAP)
  h = 0
  for j 2 VMAXINO
    if vfs_big(j) != 0
      if vget(j, V_CAP) == i + 1
        if own != 0
          ; i is itself a copy that is not complete: go on from what it is a copy of
          vset(j, V_CAP, own)
        else
          if h == 0
            if vfs_log_from(i) != 0
              vfs_log_to(j)
              vset(j, V_SIZE, vget(i, V_SIZE))
              vset(j, V_CAP, 0)
              vset(j, V_VER, pst_bump())
              h = j
            end
          else
            vset(j, V_CAP, h + 1)
          end
        end
      end
    end
  end
endfn

fn afs_size i:i64 -> i64
  ret vget(i, V_SIZE)
endfn

fn vfs_parent i:i64 -> i64
  ret vget(i, V_PARENT)
endfn

fn vfs_time i:i64 -> i64
  ret vget(i, V_TIME)
endfn

; bytes the files take (VX cell 0 is where the next file goes: room given back lies below it until vpack closes the gaps)
fn vfs_used -> i64
  t = 0
  for i 2 VMAXINO
    if vget(i, V_KIND) == VKIND_FILE
      t += vget(i, V_CAP)
    end
  end
  ret t
endfn

fn vfs_files -> i64
  n = 0
  for i 1 VMAXINO
    if vget(i, V_KIND) != 0
      n += 1
    end
  end
  ret n
endfn

; copy the name of i into dst, returns its length
fn vfs_name i:i64 dst:buf -> i64
  n = vget(i, V_NLEN)
  t = static VN
  for k 0 n
    dst[k] = t.u8[(i * VSTRIDE + V_NAME) * 8 + k]
  end
  ret n
endfn

fn vsetname i:i64 s:buf
  n = len(s)
  if n > 31
    n = 31
  end
  t = static VN
  for k 0 n
    t.u8[(i * VSTRIDE + V_NAME) * 8 + k] = s[k]
  end
  vset(i, V_NLEN, n)
endfn

; the child of dir called name, or 0
fn vfs_find dir:i64 name:buf -> i64
  b = static VNB
  m = len(name)
  for i 1 VMAXINO
    if vget(i, V_PARENT) == dir
      if vget(i, V_KIND) != 0
        if vget(i, V_NLEN) == m
          n = vfs_name(i, b)
          s = slice b 0 n
          if uw_eq(s, n, name, m) != 0
            ret i
          end
        end
      end
    end
  end
  ret 0
endfn

; new file or folder under dir; 0 when the name is taken, empty, too long, or the table is full
fn vfs_make dir:i64 name:buf kind:i64 -> i64
  n = len(name)
  if n == 0
    ret 0
  end
  if n > 31
    ret 0
  end
  if vget(dir, V_KIND) != VKIND_DIR
    ret 0
  end
  for q 0 n
    if name[q] == 47
      ret 0
    end
  end
  if vfs_find(dir, name) != 0
    ret 0
  end
  ; not deeper than a path the kernel takes
  c = dir
  deep = 0
  while c > 1
    c = vget(c, V_PARENT)
    deep += 1
  end
  if deep > 22
    ret 0
  end
  id = 2
  while id < VMAXINO
    if vget(id, V_KIND) == 0
      break
    end
    id += 1
  end
  if id >= VMAXINO
    ret 0
  end
  for k 0 VSTRIDE
    vset(id, k, 0)
  end
  vset(id, V_KIND, kind)
  vset(id, V_PARENT, dir)
  vset(id, V_TIME, gget(G_TICK))
  vsetname(id, name)
  vset(id, V_VER, pst_bump())
  ret id
endfn

; close the gaps that deleted and moved files left: every file slides down to where the one before it ends
fn vpack
  x = static VX
  d = static VD
  to = 0
  from = 0
  loop
    ; the first file at or after from
    id = 0
    low = VARENA
    for i 2 VMAXINO
      if vget(i, V_KIND) == VKIND_FILE
        if vget(i, V_CAP) > 0
          o = vget(i, V_OFF)
          if o >= from
            if o < low
              low = o
              id = i
            end
          end
        end
      end
    end
    if id == 0
      break
    end
    cap = vget(id, V_CAP)
    from = low + cap
    if to != low
      sz = vget(id, V_SIZE)
      for k 0 sz
        d[to + k] = d[low + k]
      end
      vset(id, V_OFF, to)
    end
    to += cap
  end
  x.u64[0] = to
endfn

; make sure file i can hold cap bytes: move it to the end of the arena when it has to grow; 1 on success
fn vgrow i:i64 cap:i64 -> i64
  if vget(i, V_OFF) == VBIG
    ret 0
  end
  old = vget(i, V_CAP)
  if cap <= old
    ret 1
  end
  x = static VX
  top = x.u64[0]
  off = vget(i, V_OFF)
  nc = (cap + 255) / 256 * 256
  if nc < 256
    nc = 256
  end
  d = static VD
  ; the last block grows in place
  if off + old == top
    if off + nc <= VARENA
      vset(i, V_CAP, nc)
      x.u64[0] = off + nc
      ret 1
    end
  end
  if top + nc > VARENA
    if vfs_used() + nc > VARENA
      ret 0
    end
    vpack()
    top = x.u64[0]
    off = vget(i, V_OFF)
  end
  sz = vget(i, V_SIZE)
  for k 0 sz
    d[top + k] = d[off + k]
  end
  vset(i, V_OFF, top)
  vset(i, V_CAP, nc)
  x.u64[0] = top + nc
  ret 1
endfn

fn afs_read i:i64 off:i64 dst:buf n:i64 -> i64
  if vget(i, V_OFF) == VBIG
    ret 0
  end
  sz = vget(i, V_SIZE)
  if off >= sz
    ret 0
  end
  if off + n > sz
    n = sz - off
  end
  d = static VD
  base = vget(i, V_OFF) + off
  for k 0 n
    dst[k] = d[base + k]
  end
  ret n
endfn

; write n bytes of src at off (the file grows); returns bytes written
fn afs_write i:i64 off:i64 src:buf n:i64 -> i64
  if vget(i, V_KIND) != VKIND_FILE
    ret 0
  end
  if vgrow(i, off + n) == 0
    ret 0
  end
  d = static VD
  base = vget(i, V_OFF) + off
  for k 0 n
    d[base + k] = src[k]
  end
  if off + n > vget(i, V_SIZE)
    vset(i, V_SIZE, off + n)
  end
  vset(i, V_TIME, gget(G_TICK))
  vset(i, V_VER, pst_bump())
  ret n
endfn

; the whole file becomes the n bytes of src. When there is no room for them the old contents stay and the answer is 0
fn afs_put i:i64 src:buf n:i64 -> i64
  if vget(i, V_KIND) != VKIND_FILE
    ret 0
  end
  if vgrow(i, n) == 0
    ret 0
  end
  vset(i, V_SIZE, 0)
  afs_write(i, 0, src, n)
  ret 1
endfn

fn vfs_trunc i:i64 n:i64
  if vget(i, V_OFF) == VBIG
    ret
  end
  if n < vget(i, V_SIZE)
    vset(i, V_SIZE, n)
    vset(i, V_VER, pst_bump())
  end
endfn

; unlink a file or a folder with everything in it; 0 for the root
fn vfs_remove i:i64 -> i64
  if i <= 1
    ret 0
  end
  if vget(i, V_KIND) == VKIND_DIR
    for c 2 VMAXINO
      if vget(c, V_KIND) != 0
        if vget(c, V_PARENT) == i
          if vfs_remove(c) == 0
            ret 0
          end
        end
      end
    end
  end
  x = static VX
  if vfs_big(i) != 0
    if x.u64[2] != 0
      if x.u64[3] >= VLOGN
        ; a copy may be about to take over its bytes, and there is no room to note that
        ret 0
      end
      vfs_heir(i)
    end
  end
  x.u64[4] = 1
  vset(i, V_KIND, 0)
  pst_drop()
  pst_bump()
  ret 1
endfn

fn afs_rename i:i64 name:buf -> i64
  p = vget(i, V_PARENT)
  e = vfs_find(p, name)
  if e != 0
    ret 0
  end
  if len(name) == 0
    ret 0
  end
  if vfs_fits(i, p, len(name)) == 0
    ret 0
  end
  big = vfs_bigin(i)
  if big != 0
    if vfs_log_from(i) == 0
      ret 0
    end
  end
  vsetname(i, name)
  if big != 0
    vfs_log_to(i)
  end
  pst_drop()
  vfs_touch(i)
  ret 1
endfn

; a moved file has to be written again under its new path, so everything inside it gets a new version
fn vfs_touch i:i64
  vset(i, V_VER, pst_bump())
  if vget(i, V_KIND) == VKIND_DIR
    for c 2 VMAXINO
      if vget(c, V_KIND) != 0
        if vget(c, V_PARENT) == i
          vfs_touch(c)
        end
      end
    end
  end
endfn

; move i under dir as name; 0 when the name is taken or a folder would go inside itself
fn vfs_move i:i64 dir:i64 name:buf -> i64
  if vget(dir, V_KIND) != VKIND_DIR
    ret 0
  end
  if vfs_is_under(dir, i) != 0
    ret 0
  end
  e = vfs_find(dir, name)
  if e != 0
    if e != i
      ret 0
    end
  end
  if vfs_fits(i, dir, len(name)) == 0
    ret 0
  end
  big = vfs_bigin(i)
  if big != 0
    ; such files are nowhere but on the drive, which holds /home alone: they do not leave it
    if vfs_top(dir) != vfs_top(i)
      ret 0
    end
    if vfs_log_from(i) == 0
      ret 0
    end
  end
  vset(i, V_PARENT, dir)
  vsetname(i, name)
  if big != 0
    vfs_log_to(i)
  end
  pst_drop()
  vfs_touch(i)
  ret 1
endfn

fn vfs_is_under i:i64 anc:i64 -> i64
  c = i
  while c > 0
    if c == anc
      ret 1
    end
    c = vget(c, V_PARENT)
  end
  ret 0
endfn

; copy file or folder i under dir as name; returns the new inode
fn vfs_copy i:i64 dir:i64 name:buf -> i64
  if vfs_is_under(dir, i) != 0
    if vget(i, V_KIND) == VKIND_DIR
      ret 0
    end
  end
  if vfs_bigin(i) != 0
    ; the same for a copy: nothing outside /home is saved, and there is nowhere else for these bytes
    if vfs_top(dir) != vfs_top(i)
      ret 0
    end
    if vfs_fits(i, dir, len(name)) == 0
      ret 0
    end
  end
  k = vget(i, V_KIND)
  j = vfs_make(dir, name, k)
  if j == 0
    ret 0
  end
  if vfs_big(i) != 0
    ; its bytes are on the drive: the copy is made there, a piece at a time (shell/bigfile.p), and grows as it is
    vset(j, V_OFF, VBIG)
    vset(j, V_CAP, i + 1)
    x = static VX
    x.u64[2] = 1
    ret j
  end
  if k == VKIND_FILE
    sz = vget(i, V_SIZE)
    if vgrow(j, sz) == 0
      vset(j, V_KIND, 0)
      ret 0
    end
    d = static VD
    s = vget(i, V_OFF)
    t = vget(j, V_OFF)
    for q 0 sz
      d[t + q] = d[s + q]
    end
    vset(j, V_SIZE, sz)
  else
    nb = static VNB2
    for c 2 VMAXINO
      if vget(c, V_KIND) != 0
        if vget(c, V_PARENT) == i
          n = vfs_name(c, nb)
          s = slice nb 0 n
          vfs_copy(c, j, s)
        end
      end
    end
  end
  ret j
endfn

; children of dir sorted (folders first, then by name, ignoring case) as inode numbers into out cells; returns the count
fn vfs_list dir:i64 out:buf64 -> i64
  n = 0
  cap = len(out) / 8
  for i 2 VMAXINO
    if vget(i, V_KIND) != 0
      if vget(i, V_PARENT) == dir
        if n < cap
          out[n] = i
          n += 1
        end
      end
    end
  end
  ; Shell sort: a folder may hold two thousand files and is put in order again for every picture
  gap = 1
  while gap * 3 < n
    gap = gap * 3 + 1
  end
  while gap > 0
    for a gap n
      v = out[a]
      b = a
      while b >= gap
        if vless(v, out[b - gap]) == 0
          break
        end
        out[b] = out[b - gap]
        b -= gap
      end
      out[b] = v
    end
    gap = gap / 3
  end
  ret n
endfn

; 1 when a sorts before b
fn vless a:i64 b:i64 -> i64
  ka = vget(a, V_KIND)
  kb = vget(b, V_KIND)
  if ka != kb
    if ka == VKIND_DIR
      ret 1
    end
    ret 0
  end
  p = static VNB
  q = static VNB2
  na = vfs_name(a, p)
  nb = vfs_name(b, q)
  m = imin(na, nb)
  for k 0 m
    x = p[k]
    y = q[k]
    if x >= 65
      if x <= 90
        x += 32
      end
    end
    if y >= 65
      if y <= 90
        y += 32
      end
    end
    if x != y
      if x < y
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

; absolute path of i into dst ("/" for the root); returns the length
fn vfs_path i:i64 dst:buf -> i64
  if i <= 1
    dst[0] = 47
    ret 1
  end
  ; collect parents on a stack in VX cells 8..
  x = static VX
  d = 0
  c = i
  while c > 1
    x.u64[8 + d] = c
    d += 1
    c = vget(c, V_PARENT)
  end
  n = 0
  while d > 0
    d -= 1
    dst[n] = 47
    n += 1
    c = x.u64[8 + d]
    rest = len(dst) - n
    t = slice dst n rest
    n += vfs_name(c, t)
  end
  ret n
endfn

; resolve path p (absolute, or relative to cwd; "." and ".." work); 0 when it does not exist
fn afs_resolve cwd:i64 p:buf -> i64
  n = len(p)
  cur = cwd
  i = 0
  if n > 0
    if p[0] == 47
      cur = 1
      i = 1
    end
  end
  nb = static VNB2
  while i < n
    k = 0
    while i < n
      if p[i] == 47
        break
      end
      if k < 40
        nb[k] = p[i]
      end
      k += 1
      i += 1
    end
    i += 1
    if k > 0
      s = slice nb 0 k
      if k == 1
        if nb[0] == 46
          s = slice nb 0 0
          k = 0
        end
      end
      if k == 2
        if nb[0] == 46
          if nb[1] == 46
            cur = imax(vget(cur, V_PARENT), 1)
            k = 0
          end
        end
      end
      if k > 0
        if k > 31
          ret 0
        end
        cur = vfs_find(cur, s)
        if cur == 0
          ret 0
        end
      end
    end
  end
  ret cur
endfn

; ---------------------------------------------------------------- seed content
fn vseed_dir dir:i64 k:i64 -> i64
  b = static ATB
  n = atext(k)
  s = slice b 0 n
  ret vfs_make(dir, s, VKIND_DIR)
endfn

fn vseed_file dir:i64 kname:i64 ktext:i64 -> i64
  b = static ATB
  n = atext(kname)
  s = slice b 0 n
  f = vfs_make(dir, s, VKIND_FILE)
  n = atext(ktext)
  s = slice b 0 n
  afs_write(f, 0, s, n)
  ret f
endfn

fn vfs_init
  vset(1, V_KIND, VKIND_DIR)
  vset(1, V_PARENT, 0)
  vset(1, V_NLEN, 0)
  home = vseed_dir(1, AT_D_HOME)
  neo = vseed_dir(home, AT_D_NEO)
  doc = vseed_dir(neo, AT_D_DOCS)
  pic = vseed_dir(neo, AT_D_PICS)
  vseed_dir(neo, AT_D_DESK)
  vseed_dir(neo, AT_D_DOWN)
  etc = vseed_dir(1, AT_D_ETC)
  sysd = vseed_dir(1, AT_D_SYSTEM)
  vseed_file(doc, AT_F_WELCOME, AT_C_WELCOME)
  vseed_file(doc, AT_F_TODO, AT_C_TODO)
  vseed_file(doc, AT_F_POEM, AT_C_POEM)
  vseed_file(neo, AT_F_README, AT_C_README)
  vseed_file(etc, AT_F_HOST, AT_C_HOST)
  vseed_file(etc, AT_F_OSREL, AT_C_OSREL)
  vseed_file(sysd, AT_F_KERN, AT_C_KERN)
  vseed_file(sysd, AT_F_BEDROCK, AT_C_BEDROCK)
  img_seed(pic)
  faces_seed(sysd)
  seed_more(neo)
endfn
