; shell/hive.p: files and settings shared between paired devices, and revoking a device (docs/DEVICES.md). Compact P-Type.
; Runs in the desktop's tick (shr_tick, from lkf_tick in shell/persist.p). The network thread only carries batches of records
; (SHRO out, SHRI in, apps/link.p), inside the connection two paired devices already have. Nothing moves until both users have turned
; sharing on for the other device.
;
; What is shared: the folder /home/neo/Shared with everything in it, and the settings named in SHR_SETS.
;
; Every shared file has an entry: its path, what is in it (a 128-bit number worked out from the contents), when it last changed and
; on which device (the stamp), and the up to six versions it came from. Two devices compare entries. For one path:
;   the same contents            nothing to do; the later stamp is kept
;   one came from the other      the newer one is taken
;   neither came from the other  both were changed while apart. The later stamp stays under the name; the other is kept beside it
;                                as "name (other xxxx).ext" by the device that wrote it. Nothing a person wrote is thrown away
;   deleted on one, changed on the other   the changed file stays
; A deleted file leaves an entry that says so, and goes to the Recycle bin on the devices that take the deletion over.
; A setting is one value with a stamp: the later stamp wins. A setting nobody changed since sharing began is left alone on each device.
; The stamp is the clock's time, pushed past every stamp seen so far, so a clock that runs behind cannot make a new change look old.
;
; A device does not do what another says: paths are checked to stay inside Shared, sizes and values are checked, and contents are only
; put in place once all of them have arrived and give the number the entry promised.
const SHR_MAX 256
const SHR_WANTS 64
const SHR_BIG 2097152
const SHR_F_USED 1
const SHR_F_GONE 2
const SHR_F_MINE 4
const SHR_F_OUT 8
; dark, accent, notifications, usage figures, less motion, VEGA, lock after, contrast, big text, night light, 24 hours, theme, by the clock
const SHR_SETS 0xbfe43
const SHR_MAGIC 0x3156484e
; the entries, 256 bytes each. Words: 0 flags, 1 2 stamp (time, device), 3 size, 4 5 contents, 6 to 11 came from, 12 inode here,
; 13 its version when last looked at, 14 length of the path, 15 (in SHRN) the row + 1 it is wanted from; path from byte 128
static SHRX 65536
; kept with them in /hive. Words: 0 magic, 1 the latest stamp seen, 2 this device, 3 other versions kept; 8 + 3k setting k: value,
; stamp; 128 + 5e a revoked device: its key (4 words) and a count, odd when it is revoked, even when it was paired again since
static SHRS 4096
static SHRN 16384
; per paired row, 32 words: 0 whose row it is (the first 8 bytes of its key), 1 its sum is known, 2 3 its sum, 4 5 the sum last
; sent to it, 6 when, 7 where in the list + 1, 8 9 10 11 both sums when the list was last begun, 12 when, 13 it wants contents,
; 14 15 which, 16 from where, 17 state as last printed + 1
static SHRP 2048
; the file being fetched. Words: 0 on, 1 row, 2 bytes here, 3 inode they go to, 4 when something last came, 5 ask now, 6 since
; when; its entry from byte 256
static SHRF 512
static SHRT 4096
static SHRA 1024
static SHRE 256
static SHRNM 64
static SHRM 8192
; 0 last look at the folder, 1 to be saved, 2 last save, 3 folder, 4 5 sum, 6 sum is right, 7 whose turn, 8 9 sum as printed,
; 10 11 result of shr_hash, 12 length of the folder's path, 13 loaded, 16 result of shr_dir, 18 count of the newest copy on the drive, 19 which
static SHRC 256
static SHRWK 70000

fn shr_dirty
  c = static SHRC
  q = static SHRQ
  c.u64[1] = 1
  c.u64[6] = 0
  q.u64[5] = q.u64[5] + 1
  dv_bump()
endfn

fn shr_now -> i64 !hw
  s = static SHRS
  t = rtc_now()
  if t <= s.u64[1]
    t = s.u64[1] + 1
  end
  s.u64[1] = t
  ret t
endfn

fn shr_seen t
  s = static SHRS
  if t > s.u64[1]
    if t < 0x7fffffffffff
      s.u64[1] = t
    end
  end
endfn

; 1 when stamp a is later than stamp b
fn shr_newer at ad bt bd -> i64
  if at > bt
    ret 1
  end
  if at == bt
    if ad u> bd
      ret 1
    end
  end
  ret 0
endfn

; the contents of file ino as two numbers, into SHRC 10 and 11
fn shr_hash ino
  t = static SHRT
  c = static SHRC
  a = 0xcbf29ce484222325
  b = 0x9e3779b97f4a7c15
  sz = afs_size(ino)
  off = 0
  while off < sz
    n = afs_read(ino, off, t, 4096)
    if n == 0
      break
    end
    for i 0 n
      x = t[i]
      a = (a ^ x) * 0x100000001b3
      b = (b ^ x) * 0xff51afd7ed558ccd
      b = b ^ (b >> 31)
    end
    off += n
  end
  a = (a ^ sz) * 0x100000001b3
  b = (b ^ sz) * 0xff51afd7ed558ccd
  b = b ^ (b >> 29)
  if a == 0
    a = 1
  end
  c.u64[10] = a
  c.u64[11] = b
endfn

fn shr_has e:buf id -> i64
  if id == 0
    ret 0
  end
  for k 6 12
    if e.u64[k] == id
      ret 1
    end
  end
  ret 0
endfn

; entry l is here, entry r came. 0 keep what is here, 1 take what came, 2 take it and keep what is here beside it, 3 keep what
; is here though it is the other device's turn to keep its own beside it, 4 the same contents: take the stamp that came
fn shr_judge l:buf r:buf -> i64
  lid = l.u64[4]
  rid = r.u64[4]
  later = shr_newer(r.u64[1], r.u64[2], l.u64[1], l.u64[2])
  if lid == rid
    if l.u64[5] == r.u64[5]
      if later != 0
        ret 4
      end
      ret 0
    end
  end
  if shr_has(r, lid) != 0
    ret 1
  end
  if shr_has(l, rid) != 0
    ret 0
  end
  lg = l.u64[0] & SHR_F_GONE
  rg = r.u64[0] & SHR_F_GONE
  if lg != rg
    if rg != 0
      ret 3
    end
    ret 1
  end
  if later != 0
    ret 2
  end
  ret 3
endfn

; the entry with path p, or -1
fn shr_find p:buf n -> i64
  x = static SHRX
  for i 0 SHR_MAX
    b = i * 32
    if x.u64[b] != 0
      if x.u64[b + 14] == n
        same = 1
        o = i * 256 + 128
        for k 0 n
          if x[o + k] != p[k]
            same = 0
            break
          end
        end
        if same != 0
          ret i
        end
      end
    end
  end
  ret -1
endfn

fn shr_free -> i64
  x = static SHRX
  for i 0 SHR_MAX
    if x.u64[i * 32] == 0
      ret i
    end
  end
  q = static SHRQ
  q.u64[4] = q.u64[4] | SHR_P_MANY
  ret -1
endfn

; a path from another device: inside the folder, in names this system can hold
fn shr_okpath p:buf n -> i64
  if n == 0
    ret 0
  end
  if n > 127
    ret 0
  end
  k = 0
  dots = 0
  for i 0 n
    c = p[i]
    if c == 47
      if k == 0
        ret 0
      end
      if k == dots
        if k < 3
          ret 0
        end
      end
      k = 0
      dots = 0
    else
      if c < 32
        ret 0
      end
      if c > 126
        ret 0
      end
      if c == 92
        ret 0
      end
      if c == 46
        dots += 1
      end
      k += 1
      if k > 31
        ret 0
      end
    end
  end
  if k == 0
    ret 0
  end
  if k == dots
    if k < 3
      ret 0
    end
  end
  ret 1
endfn

; the folder Shared, made when make is set; 0 when it is not there
fn shr_root make -> i64
  b = static ATB
  c = static SHRC
  n = atext(AT_SHR_DIR)
  s = slice b 0 n
  h = afs_resolve(1, s)
  if h == 0
    if make != 0
      s = slice b 0 9
      d = afs_resolve(1, s)
      if d != 0
        m = n - 10
        s = slice b 10 m
        h = vfs_make(d, s, VKIND_DIR)
      end
    end
  end
  if h != 0
    if vfs_kind(h) != VKIND_DIR
      h = 0
    end
  end
  c.u64[3] = h
  c.u64[12] = n
  ret h
endfn

; the folder that path p ends in, made on the way when make is set, or 0. SHRC 16 gets where the last name starts
fn shr_dir p:buf n make -> i64
  c = static SHRC
  d = c.u64[3]
  if d == 0
    ret 0
  end
  a = 0
  for i 0 n
    if p[i] == 47
      m = i - a
      s = slice p a m
      e = vfs_find(d, s)
      if e == 0
        if make == 0
          ret 0
        end
        e = vfs_make(d, s, VKIND_DIR)
        if e == 0
          ret 0
        end
      end
      if vfs_kind(e) != VKIND_DIR
        ret 0
      end
      d = e
      a = i + 1
    end
  end
  c.u64[16] = a
  ret d
endfn

; the file at path p, or 0
fn shr_node p:buf n -> i64
  c = static SHRC
  d = shr_dir(p, n, 0)
  if d == 0
    ret 0
  end
  a = c.u64[16]
  m = n - a
  s = slice p a m
  f = vfs_find(d, s)
  if f != 0
    if vfs_kind(f) != VKIND_FILE
      f = 0
    end
  end
  ret f
endfn

; the path of file ino below the folder into SHRA; its length, or 0 when it is too long to share
fn shr_rel ino -> i64
  a = static SHRA
  c = static SHRC
  ; 31 letters a name: nothing deeper than 20 folders is looked at
  d = 0
  k = ino
  while k > 1
    d += 1
    k = vfs_parent(k)
  end
  if d > 20
    ret 0
  end
  n = vfs_path(ino, a)
  skip = c.u64[12] + 1
  if n <= skip
    ret 0
  end
  m = n - skip
  if m > 127
    ret 0
  end
  for i 0 m
    a[i] = a[skip + i]
  end
  ret m
endfn

; ---------------------------------------------------------------- what changed here
; the entry's contents are replaced by what the file holds now: a new stamp, and where it came from
fn shr_changed i id0 id1 sz gone !hw
  x = static SHRX
  s = static SHRS
  b = i * 32
  f = x.u64[b]
  if f & SHR_F_OUT != 0
    k = 11
    while k > 6
      x.u64[b + k] = x.u64[b + k - 1]
      k -= 1
    end
    x.u64[b + 6] = x.u64[b + 4]
  end
  t = shr_now()
  x.u64[b + 1] = t
  x.u64[b + 2] = s.u64[2]
  x.u64[b + 3] = sz
  x.u64[b + 4] = id0
  x.u64[b + 5] = id1
  f = SHR_F_USED | SHR_F_MINE
  if gone != 0
    f = SHR_F_USED | SHR_F_GONE
    x.u64[b + 4] = ((t * 0x100000001b3) ^ s.u64[2]) | 1
    x.u64[b + 5] = 0
    x.u64[b + 3] = 0
    x.u64[b + 12] = 0
  end
  x.u64[b] = f
  shr_dirty()
endfn

; look at the folder: files that are new, changed or gone get their entries. One changed file a call: working out what is in a
; file takes time, and the desktop draws in between. 1 when everything has been looked at
fn shr_scan -> i64 !hw
  x = static SHRX
  m = static SHRM
  a = static SHRA
  c = static SHRC
  q = static SHRQ
  root = c.u64[3]
  for i 0 1024
    m.u64[i] = 0
  end
  live = 0
  for i 0 SHR_MAX
    b = i * 32
    if x.u64[b] & 3 == SHR_F_USED
      live += 1
      ino = x.u64[b + 12]
      if ino != 0
        ok = 0
        if vfs_kind(ino) == VKIND_FILE
          if vget(ino, V_VER) == x.u64[b + 13]
            ok = 1
          end
        end
        if ok != 0
          m[ino] = 1
        else
          x.u64[b + 12] = 0
        end
      end
    end
  end
  q.u64[1] = live
  skipped = 0
  for ino 2 VMAXINO
    if vfs_kind(ino) == VKIND_FILE
      if m[ino] == 0
        if vfs_is_under(ino, root) != 0
          n = shr_rel(ino)
          big = 0
          if afs_size(ino) > SHR_BIG
            big = 1
          end
          ; kept on the drive because memory was full: its bytes are not at hand here
          if vfs_big(ino) != 0
            big = 1
          end
          if n == 0
            big = 1
          end
          if big != 0
            skipped = 1
            ; one that was shared while it was smaller keeps its entry: it is not taken for deleted
            if n != 0
              p = slice a 0 n
              i = shr_find(p, n)
              if i >= 0
                if x.u64[i * 32] & 3 == SHR_F_USED
                  x.u64[i * 32 + 12] = ino
                  x.u64[i * 32 + 13] = 0 - 1
                end
              end
            end
          else
            p = slice a 0 n
            i = shr_find(p, n)
            if i < 0
              i = shr_free()
              if i < 0
                ret 1
              end
              b = i * 32
              for k 0 32
                x.u64[b + k] = 0
              end
              x.u64[b + 14] = n
              for k 0 n
                x[i * 256 + 128 + k] = a[k]
              end
            end
            b = i * 32
            shr_hash(ino)
            same = 0
            if x.u64[b] & 3 == SHR_F_USED
              if x.u64[b + 4] == c.u64[10]
                if x.u64[b + 5] == c.u64[11]
                  same = 1
                end
              end
            end
            if same == 0
              shr_changed(i, c.u64[10], c.u64[11], afs_size(ino), 0)
            end
            x.u64[b + 12] = ino
            x.u64[b + 13] = vget(ino, V_VER)
            ret 0
          end
        end
      end
    end
  end
  for i 0 SHR_MAX
    b = i * 32
    if x.u64[b] & 3 == SHR_F_USED
      if x.u64[b + 12] == 0
        shr_changed(i, 0, 0, 0, 1)
      end
    end
  end
  if skipped != 0
    q.u64[4] = q.u64[4] | SHR_P_BIG
  else
    q.u64[4] = q.u64[4] & (0 - 1 - SHR_P_BIG)
  end
  ret 1
endfn

; settings changed here get a stamp
fn shr_sets !hw
  s = static SHRS
  ; a look on trial is not a choice yet: it is shared when it is kept, and not at all when it goes back
  if lk_trial() != 0
    ret
  end
  for k 0 32
    if (SHR_SETS >> k) & 1 != 0
      v = ss_get(k)
      if s.u64[8 + 3 * k] != v
        s.u64[8 + 3 * k] = v
        s.u64[9 + 3 * k] = shr_now()
        s.u64[10 + 3 * k] = s.u64[2]
        shr_dirty()
      end
    end
  end
endfn

; ---------------------------------------------------------------- the sum of it all
; two devices with the same sum have the same shared files, settings and revoked devices
fn shr_sum
  x = static SHRX
  s = static SHRS
  c = static SHRC
  if c.u64[6] != 0
    ret
  end
  a = 0
  d = 0
  for i 0 SHR_MAX
    b = i * 32
    if x.u64[b] != 0
      h = 0xcbf29ce484222325
      n = x.u64[b + 14]
      o = i * 256 + 128
      for k 0 n
        h = (h ^ x[o + k]) * 0x100000001b3
      end
      h = (h ^ (x.u64[b] & SHR_F_GONE)) * 0x100000001b3
      for k 1 6
        h = (h ^ x.u64[b + k]) * 0x100000001b3
        h = h ^ (h >> 29)
      end
      a += h
      d += (h ^ 0x5bd1e995) * 0xff51afd7ed558ccd
    end
  end
  for k 0 32
    if s.u64[9 + 3 * k] != 0
      h = 0x9e3779b97f4a7c15 + k
      for j 0 3
        h = (h ^ s.u64[8 + 3 * k + j]) * 0x100000001b3
        h = h ^ (h >> 29)
      end
      a += h
      d += (h ^ 0x5bd1e995) * 0xff51afd7ed558ccd
    end
  end
  for e 0 16
    if s.u64[132 + 5 * e] != 0
      h = 0x2545f4914f6cdd1d
      for j 0 5
        h = (h ^ s.u64[128 + 5 * e + j]) * 0x100000001b3
        h = h ^ (h >> 29)
      end
      a += h
      d += (h ^ 0x5bd1e995) * 0xff51afd7ed558ccd
    end
  end
  c.u64[4] = a
  c.u64[5] = d
  c.u64[6] = 1
endfn

; debug console, for the tests: "{h", the sum in sixteen letters, ":", files and deleted entries, "}" each time it changes
fn shr_say !hw
  x = static SHRX
  c = static SHRC
  shr_sum()
  if c.u64[8] == c.u64[4]
    if c.u64[9] == c.u64[5]
      ret
    end
  end
  c.u64[8] = c.u64[4]
  c.u64[9] = c.u64[5]
  outb 0xe9 123
  outb 0xe9 104
  v = c.u64[4] ^ c.u64[5]
  for i 0 16
    n = ((v >> (i * 4)) & 15) + 97
    if n >= 107
      n += 1
    end
    outb 0xe9 n
  end
  outb 0xe9 58
  live = 0
  gone = 0
  for i 0 SHR_MAX
    f = x.u64[i * 32]
    if f != 0
      if f & SHR_F_GONE != 0
        gone += 1
      else
        live += 1
      end
    end
  end
  n = 48 + live % 10
  outb 0xe9 n
  outb 0xe9 58
  n = 48 + gone % 10
  outb 0xe9 n
  outb 0xe9 125
endfn

; ---------------------------------------------------------------- kept on the drive: /etc/hive.a and /etc/hive.b
; Two copies, written in turn, each over itself. The one being written may be cut short by a power cut or a full drive; the other
; is then still whole, and the sum in each says which is. Writing over a file takes no new blocks, so a drive that has filled up
; since still takes every change, and when the list grows it may use the room NeFS keeps back for what is in /etc (kernel/vfs.p).
; Words: 0 magic, 1 a count that goes up with every save, 2 bytes in all, 3 sum of what follows; then the first 208 words of SHRS,
; the number of entries, and for each its words 0 to 14 and its path, filled up to whole words
const SHR_MAGIC2 0x3256484e

; the path of copy k into SHRA; its length
fn shr_path k -> i64
  p = static SHRA
  p.u64[0] = 0x7669682f6374652f
  p.u64[1] = 0x612e65 + (k << 16)
  ret 11
endfn

fn shr_fsum n -> i64
  w = static SHRWK
  h = 0xcbf29ce484222325
  i = 4
  while i < n / 8
    h = (h ^ w.u64[i]) * 0x100000001b3
    h = h ^ (h >> 29)
    i += 1
  end
  ret h
endfn

; copy k into SHRWK: its count when it is whole, else 0
fn shr_read k !hw -> i64
  w = static SHRWK
  p = static SHRA
  n = shr_path(k)
  w.u64[0] = 0
  fd = vfs_open(p, n, 1)
  if fd < 0
    ret 0
  end
  g = vfs_read(fd, w, 69992)
  cc = vfs_close(fd)
  if g < 1704
    ret 0
  end
  if w.u64[0] != SHR_MAGIC2
    ret 0
  end
  n = w.u64[2]
  if n > g
    ret 0
  end
  if n < 1704
    ret 0
  end
  if n & 7 != 0
    ret 0
  end
  if shr_fsum(n) != w.u64[3]
    ret 0
  end
  if w.u64[1] == 0
    ret 0
  end
  ret w.u64[1]
endfn

fn shr_load !hw
  w = static SHRWK
  x = static SHRX
  s = static SHRS
  p = static SHRA
  c = static SHRC
  ; the form of the first version, which nobody outside the tests had: its room is given back
  p.u64[0] = 0x657669682f
  cc = vfs_unlink(p, 5)
  p.u64[0] = 0x6d742e657669682f
  p.u64[1] = 0x70
  cc = vfs_unlink(p, 9)
  a = shr_read(0)
  b = shr_read(1)
  best = 0
  if b > a
    best = 1
  end
  c.u64[18] = shr_read(best)
  c.u64[19] = best
  if c.u64[18] != 0
    for i 0 208
      s.u64[i] = w.u64[4 + i]
    end
    cnt = w.u64[212]
    pos = 213
    lim = w.u64[2] / 8
    j = 0
    while cnt > 0
      cnt -= 1
      if pos + 15 > lim
        break
      end
      n = w.u64[pos + 14]
      if n > 127
        break
      end
      m = (n + 7) / 8
      if pos + 15 + m > lim
        break
      end
      if j < SHR_MAX
        for k 0 32
          x.u64[j * 32 + k] = 0
        end
        for k 0 12
          x.u64[j * 32 + k] = w.u64[pos + k]
        end
        x.u64[j * 32 + 14] = n
        for k 0 n
          x[j * 256 + 128 + k] = w[(pos + 15) * 8 + k]
        end
        j += 1
      end
      pos += 15 + m
    end
  end
  if s.u64[0] != SHR_MAGIC
    for i 0 512
      s.u64[i] = 0
    end
    s.u64[0] = SHR_MAGIC
    for k 0 32
      s.u64[8 + 3 * k] = ss_get(k)
    end
  end
endfn

; 1 when it is on the drive: written over the older of the two copies
fn shr_save -> i64 !hw
  w = static SHRWK
  x = static SHRX
  s = static SHRS
  p = static SHRA
  c = static SHRC
  for i 0 208
    w.u64[4 + i] = s.u64[i]
  end
  cnt = 0
  pos = 213
  for i 0 SHR_MAX
    if x.u64[i * 32] != 0
      n = x.u64[i * 32 + 14]
      m = (n + 7) / 8
      for k 0 15
        w.u64[pos + k] = x.u64[i * 32 + k]
      end
      w.u64[pos + 12] = 0
      w.u64[pos + 13] = 0
      for k 0 m
        w.u64[pos + 15 + k] = 0
      end
      for k 0 n
        w[(pos + 15) * 8 + k] = x[i * 256 + 128 + k]
      end
      pos += 15 + m
      cnt += 1
    end
  end
  w.u64[212] = cnt
  tot = pos * 8
  w.u64[0] = SHR_MAGIC2
  w.u64[1] = c.u64[18] + 1
  w.u64[2] = tot
  w.u64[3] = shr_fsum(tot)
  k = 1 - c.u64[19]
  n = shr_path(k)
  fd = vfs_open(p, n, 6)
  if fd < 0
    ret 0
  end
  g = vfs_write(fd, w, tot)
  cc = vfs_close(fd)
  cc = vfs_sync()
  if g != tot
    ret 0
  end
  c.u64[18] = c.u64[18] + 1
  c.u64[19] = k
  ret 1
endfn

; ---------------------------------------------------------------- taking over what another device has
; file node goes to the Recycle bin, where it can be put back
fn shr_bin node !hw
  b = static ATB
  nm = static SHRNM
  ; the bin is a second place on the drive until the first is cleared. With no room for that the file would stay where it was
  ; and be taken for new at the next start: then it is removed for good, which needs no room
  if vfs_free_blocks() * 4096 < afs_size(node) + 16384
    x = vfs_remove(node)
    ret
  end
  n = atext(AT_P_BIN)
  s = slice b 0 n
  bin = afs_resolve(1, s)
  if bin == 0
    s = slice b 0 5
    h = afs_resolve(1, s)
    if h != 0
      m = n - 6
      s = slice b 6 m
      bin = vfs_make(h, s, VKIND_DIR)
    end
  end
  if bin == 0
    x = vfs_remove(node)
    ret
  end
  n = vfs_name(node, nm)
  s = slice nm 0 n
  old = vfs_find(bin, s)
  if old != 0
    x = vfs_remove(old)
  end
  vset(node, V_FROM, vfs_parent(node))
  if vfs_move(node, bin, s) == 0
    x = vfs_remove(node)
  end
endfn

; the file of entry i stays, under another name: "name (other xxxx).ext", the letters from what is in it. It gets an entry of its own
fn shr_beside i !hw
  x = static SHRX
  nm = static SHRNM
  a = static SHRA
  s = static SHRS
  q = static SHRQ
  b = i * 32
  node = x.u64[b + 12]
  if node == 0
    ret
  end
  if vfs_kind(node) != VKIND_FILE
    ret
  end
  n = vfs_name(node, nm)
  dot = n
  k = n
  while k > 1
    k -= 1
    if nm[k] == 46
      dot = k
      break
    end
  end
  el = n - dot
  if el > 9
    dot = n
    el = 0
  end
  sl = dot
  if sl + 13 + el > 31
    sl = 31 - 13 - el
  end
  ; the ending moves up, last letter first
  k = el
  while k > 0
    k -= 1
    nm[sl + 13 + k] = nm[dot + k]
  end
  nm.u64[4] = 0x726568746f2820
  for k 0 7
    nm[sl + k] = nm[32 + k]
  end
  nm[sl + 7] = 32
  v = x.u64[b + 4]
  for k 0 4
    nm[sl + 8 + k] = 97 + ((v >> (k * 4)) & 15)
  end
  nm[sl + 12] = 41
  m = sl + 13 + el
  t = slice nm 0 m
  dir = vfs_parent(node)
  if vfs_find(dir, t) != 0
    ; the same contents are there under that name already
    r = vfs_remove(node)
    x.u64[b + 12] = 0
    ret
  end
  if afs_rename(node, t) == 0
    ret
  end
  x.u64[b + 12] = 0
  n = shr_rel(node)
  if n == 0
    ret
  end
  j = shr_free()
  if j < 0
    ret
  end
  e = j * 32
  for k 0 32
    x.u64[e + k] = 0
  end
  x.u64[e + 14] = n
  for k 0 n
    x[j * 256 + 128 + k] = a[k]
  end
  x.u64[e] = SHR_F_USED | SHR_F_MINE
  x.u64[e + 1] = shr_now()
  x.u64[e + 2] = s.u64[2]
  x.u64[e + 3] = x.u64[b + 3]
  x.u64[e + 4] = x.u64[b + 4]
  x.u64[e + 5] = x.u64[b + 5]
  x.u64[e + 12] = node
  x.u64[e + 13] = vget(node, V_VER)
  s.u64[3] = s.u64[3] + 1
  q.u64[3] = s.u64[3]
endfn

; entry r, which came from another device, takes the place of what is here. Its contents are in file tmp (0: it has none, or
; they are here already). 1 when that is done
fn shr_adopt r:buf tmp !hw -> i64
  x = static SHRX
  t = static SHRT
  q = static SHRQ
  c = static SHRC
  n = r.u64[14]
  p = slice r 128 n
  i = shr_find(p, n)
  j = 1
  if i >= 0
    off = i * 256
    l = slice x off 256
    j = shr_judge(l, r)
    if j == 0
      ret 1
    end
    if j == 3
      ret 1
    end
    ; a file here that has changed since it was last looked at is looked at first
    node = shr_node(p, n)
    if node != 0
      if x.u64[i * 32 + 12] != node
        ret 0
      end
      if x.u64[i * 32 + 13] != vget(node, V_VER)
        ret 0
      end
    end
    if j == 2
      if l.u64[0] & 6 == SHR_F_MINE
        shr_beside(i)
        if shr_node(p, n) != 0
          ret 0
        end
      end
    end
  else
    if shr_node(p, n) != 0
      ret 0
    end
    i = shr_free()
    if i < 0
      ret 0
    end
    for k 0 32
      x.u64[i * 32 + k] = 0
    end
  end
  b = i * 32
  node = shr_node(p, n)
  gone = r.u64[0] & SHR_F_GONE
  if gone != 0
    if node != 0
      shr_bin(node)
    end
    node = 0
  else
    if j != 4
      sz = r.u64[3]
      if node == 0
        d = shr_dir(p, n, 1)
        if d != 0
          a = c.u64[16]
          m = n - a
          s = slice p a m
          node = vfs_make(d, s, VKIND_FILE)
        end
      end
      if node == 0
        q.u64[4] = q.u64[4] | SHR_P_ROOM
        ret 0
      end
      if vgrow(node, sz) == 0
        q.u64[4] = q.u64[4] | SHR_P_ROOM
        if x.u64[b] == 0
          y = vfs_remove(node)
        end
        ret 0
      end
      vfs_trunc(node, 0)
      if sz == 0
        ; an empty file: its version still has to move, so that it is written to the drive
        vfs_touch(node)
      end
      off = 0
      while off < sz
        g = afs_read(tmp, off, t, 4096)
        if g == 0
          break
        end
        w = slice t 0 g
        y = afs_write(node, off, w, g)
        off += g
      end
    end
  end
  for k 0 12
    x.u64[b + k] = r.u64[k]
  end
  f = SHR_F_USED | SHR_F_OUT
  if gone != 0
    f = f | SHR_F_GONE
  end
  x.u64[b] = f
  x.u64[b + 12] = node
  x.u64[b + 13] = 0
  if node != 0
    x.u64[b + 13] = vget(node, V_VER)
  end
  x.u64[b + 14] = n
  for k 0 n
    x[i * 256 + 128 + k] = p[k]
  end
  shr_seen(r.u64[1])
  q.u64[4] = q.u64[4] & (0 - 1 - SHR_P_ROOM)
  shr_dirty()
  ret 1
endfn

; an entry came from row: nothing, taken at once, or its contents are asked for
fn shr_take row r:buf !hw
  x = static SHRX
  w = static SHRN
  q = static SHRQ
  n = r.u64[14]
  if n > 127
    ret
  end
  p = slice r 128 n
  if shr_okpath(p, n) == 0
    ret
  end
  gone = r.u64[0] & SHR_F_GONE
  sz = r.u64[3]
  if sz u> SHR_BIG
    q.u64[4] = q.u64[4] | SHR_P_BIG
    ret
  end
  if r.u64[4] == 0
    ret
  end
  i = shr_find(p, n)
  need = 1
  if i >= 0
    off = i * 256
    l = slice x off 256
    j = shr_judge(l, r)
    if j == 0
      ret
    end
    if j == 3
      ret
    end
    if j == 4
      need = 0
    end
  end
  if gone != 0
    need = 0
  end
  if sz == 0
    need = 0
  end
  if need == 0
    y = shr_adopt(r, 0)
    ret
  end
  ; its contents have to come first: remember it
  spot = -1
  for k 0 SHR_WANTS
    b = k * 32
    if w.u64[b] == 0
      if spot < 0
        spot = k
      end
    else
      if w.u64[b + 14] == n
        same = 1
        for e 0 n
          if w[k * 256 + 128 + e] != p[e]
            same = 0
            break
          end
        end
        if same != 0
          spot = k
          break
        end
      end
    end
  end
  if spot < 0
    ret
  end
  b = spot * 32
  for k 0 32
    w.u64[b + k] = r.u64[k]
  end
  w.u64[b] = r.u64[0] | SHR_F_USED
  w.u64[b + 15] = row + 1
endfn

; settings from another device: the later stamp wins, and only values this system knows are taken
fn shr_sets_in r:buf !hw
  s = static SHRS
  looks = 0
  for k 0 32
    if (SHR_SETS >> k) & 1 != 0
      v = r.u64[4 + 3 * k]
      t = r.u64[5 + 3 * k]
      d = r.u64[6 + 3 * k]
      lim = 2
      if k == S_ACC
        lim = 6
      end
      if k == S_THEME
        lim = 3
      end
      if k == S_LOCK
        lim = 5
      end
      if t > 0
        if v u< lim
          if shr_newer(t, d, s.u64[9 + 3 * k], s.u64[10 + 3 * k]) != 0
            shr_seen(t)
            s.u64[8 + 3 * k] = v
            s.u64[9 + 3 * k] = t
            s.u64[10 + 3 * k] = d
            if ss_get(k) != v
              ss_put(k, v)
              if k == S_DARK
                looks = 1
              end
              if k == S_THEME
                looks = 1
              end
            end
            shr_dirty()
          end
        end
      end
    end
  end
  ; a kept look (apps/look.p) is read again at start-up and would put its own light or dark and theme back: it is written anew
  if looks != 0
    if lk_trial() == 0
      if lk_file(0) != 0
        lk_begin()
        lk_save()
      end
    end
  end
endfn

; ---------------------------------------------------------------- revoked devices
; where the key at byte o of k stands in the list, or -1
fn shr_rev_at k:buf o -> i64
  s = static SHRS
  for e 0 16
    b = 128 + 5 * e
    if s.u64[b + 4] != 0
      same = 1
      for j 0 4
        if s.u64[b + j] != k.u64[o / 8 + j]
          same = 0
        end
      end
      if same != 0
        ret e
      end
    end
  end
  ret -1
endfn

; the key at byte o of k has count n: taken over when that is more than is known here
fn shr_rev_put k:buf o n
  s = static SHRS
  if n == 0
    ret
  end
  e = shr_rev_at(k, o)
  if e < 0
    for j 0 16
      if e < 0
        if s.u64[132 + 5 * j] == 0
          e = j
        end
      end
    end
    if e < 0
      ; the list is full: the one with the oldest place goes
      e = s.u64[3] % 16
    end
    b = 128 + 5 * e
    for j 0 4
      s.u64[b + j] = k.u64[o / 8 + j]
    end
    s.u64[b + 4] = 0
  end
  b = 128 + 5 * e
  if n > s.u64[b + 4]
    s.u64[b + 4] = n
    shr_dirty()
  end
endfn

; the user revokes row r here
fn shr_revoke r
  p = static LKPE
  s = static SHRS
  o = r * 256 + 128
  e = shr_rev_at(p, o)
  n = 1
  if e >= 0
    n = s.u64[132 + 5 * e] | 1
  end
  shr_rev_put(p, o, n)
endfn

; a paired device that is revoked is forgotten, one a call. A device the user has just paired again by comparing the digits is his
; choice: its count becomes even, which the other devices take over
fn shr_enforce !hw
  p = static LKPE
  s = static SHRS
  d = static DVS
  just = d.u64[11]
  d.u64[11] = 0
  for r 0 8
    if p.u64[r * 32] != 0
      e = shr_rev_at(p, r * 256 + 128)
      if e >= 0
        n = s.u64[132 + 5 * e]
        if n & 1 != 0
          if just == r + 1
            s.u64[132 + 5 * e] = n + 1
            shr_dirty()
          else
            if d.u64[0] == 0
              x = dv_forget(r)
              ; debug console, for the tests: "{x" and the row
              outb 0xe9 123
              outb 0xe9 120
              c = 48 + r
              outb 0xe9 c
              outb 0xe9 125
              ret
            end
          end
        end
      end
    end
  end
endfn

; ---------------------------------------------------------------- records
; room for a record of n bytes in SHRO: where it starts, or -1
fn shr_rec n -> i64
  o = static SHRO
  tot = o.u64[2]
  m = (n + 7) & (0 - 8)
  if tot + m + 72 > 65600
    ret -1
  end
  o.u64[(tot + 64) / 8] = n
  o.u64[2] = tot + 8 + m
  ret (tot + 72) / 8
endfn

; what is in the batch that came from row
fn shr_in row !hw
  h = static SHRI
  e = static SHRE
  f = static SHRF
  pp = static SHRP
  c = static SHRC
  tot = h.u64[2]
  if tot > 65536
    ret
  end
  pb = row * 32
  pos = 0
  moved = 0
  while pos < tot
    w = (pos + 64) / 8
    n = h.u64[w]
    if n > 1080
      break
    end
    if n < 8
      break
    end
    w += 1
    k = h.u64[w]
    if k == 1
      if n >= 800
        o = w * 8
        r = slice h o 800
        shr_sets_in(r)
        pp.u64[pb + 1] = 1
        pp.u64[pb + 2] = h.u64[w + 1]
        pp.u64[pb + 3] = h.u64[w + 2]
      end
    end
    if k == 2
      if n >= 648
        for j 0 16
          shr_rev_put(h, w * 8 + 8 + j * 40, h.u64[w + 5 + j * 5])
        end
      end
    end
    if k == 3
      if n >= 112
        pl = h.u64[w + 13]
        if pl <= 127
          if n >= 112 + pl
            for j 0 32
              e.u64[j] = 0
            end
            for j 0 12
              e.u64[j] = h.u64[w + 1 + j]
            end
            e.u64[14] = pl
            for j 0 pl
              e[128 + j] = h[w * 8 + 112 + j]
            end
            shr_take(row, e)
          end
        end
      end
    end
    if k == 5
      if n >= 32
        pp.u64[pb + 13] = 1
        pp.u64[pb + 14] = h.u64[w + 1]
        pp.u64[pb + 15] = h.u64[w + 2]
        pp.u64[pb + 16] = h.u64[w + 3]
      end
    end
    if k == 6
      if n >= 48
        g = h.u64[w + 5]
        if n >= 48 + g
          if shr_data(row, w, g) != 0
            moved = 1
          end
        end
      end
    end
    pos += 8 + ((n + 7) & (0 - 8))
  end
  if moved != 0
    if f.u64[0] != 0
      f.u64[5] = 1
    end
  end
endfn

; contents came: record at word w of SHRI, g bytes of them. 1 when they were the ones waited for
fn shr_data row w g !hw -> i64
  h = static SHRI
  f = static SHRF
  c = static SHRC
  if f.u64[0] == 0
    ret 0
  end
  if f.u64[1] != row
    ret 0
  end
  if h.u64[w + 1] != f.u64[36]
    ret 0
  end
  if h.u64[w + 2] != f.u64[37]
    ret 0
  end
  if h.u64[w + 3] != f.u64[2]
    ret 0
  end
  sz = f.u64[35]
  off = f.u64[2]
  if off + g > sz
    ret 0
  end
  tmp = f.u64[3]
  if g != 0
    o = w * 8 + 48
    s = slice h o g
    if afs_write(tmp, off, s, g) != g
      shr_drop()
      ret 0
    end
  end
  f.u64[2] = off + g
  f.u64[4] = ms_now()
  if off + g == sz
    shr_hash(tmp)
    if c.u64[10] == f.u64[36]
      if c.u64[11] == f.u64[37]
        r = slice f 256 256
        y = shr_adopt(r, tmp)
      end
    end
    shr_drop()
    ret 0
  end
  ret 1
endfn

; the fetch is over, done or not: the file the bytes went to is removed
fn shr_drop
  f = static SHRF
  if f.u64[3] != 0
    if vfs_kind(f.u64[3]) == VKIND_FILE
      x = vfs_remove(f.u64[3])
    end
  end
  f.u64[0] = 0
  f.u64[3] = 0
endfn

; the next wanted entry of a device that is there becomes the fetch
fn shr_next !hw
  w = static SHRN
  f = static SHRF
  nm = static SHRNM
  x = static SHRX
  now = ms_now()
  if f.u64[0] != 0
    r = f.u64[1]
    ok = 0
    if dv_get(r, DV_ONLINE) != 0
      if dv_get(r, DV_SHARED) != 0
        ok = 1
      end
    end
    ; a minute without a byte: let it go, the entry comes again with the next list
    if now - f.u64[4] > 60000
      ok = 0
    end
    if ok == 0
      shr_drop()
    else
      if now - f.u64[4] > 8000
        if now - f.u64[6] > 8000
          f.u64[5] = 1
          f.u64[6] = now
        end
      end
    end
    ret
  end
  for k 0 SHR_WANTS
    b = k * 32
    if w.u64[b] != 0
      r = w.u64[b + 15] - 1
      ok = 0
      if r u< 8
        if dv_get(r, DV_ONLINE) != 0
          if dv_get(r, DV_SHARED) != 0
            ok = 1
          end
        end
      end
      if ok == 0
        w.u64[b] = 0
      else
        ; still wanted? what is here may have moved on since
        o = k * 256
        e = slice w o 256
        n = e.u64[14]
        p = slice e 128 n
        i = shr_find(p, n)
        j = 1
        if i >= 0
          o = i * 256
          l = slice x o 256
          j = shr_judge(l, e)
        end
        w.u64[b] = 0
        if j == 1
          ok = 2
        end
        if j == 2
          ok = 2
        end
        if ok == 2
          for z 0 32
            f.u64[32 + z] = e.u64[z]
          end
          nm.u64[0] = 0x61702d657669682e
          nm.u64[1] = 0x7472
          s = slice nm 0 10
          t = vfs_find(1, s)
          if t != 0
            y = vfs_remove(t)
          end
          t = vfs_make(1, s, VKIND_FILE)
          if t == 0
            ret
          end
          f.u64[1] = r
          f.u64[2] = 0
          f.u64[3] = t
          f.u64[4] = now
          f.u64[5] = 1
          f.u64[6] = now
          f.u64[0] = 1
          ret
        end
      end
    end
  end
endfn

; a batch for row r, when there is something to say. 1 when one is ready
fn shr_out r !hw -> i64
  o = static SHRO
  x = static SHRX
  s = static SHRS
  pp = static SHRP
  c = static SHRC
  f = static SHRF
  t = static SHRT
  q = static SHRQ
  shr_sum()
  pb = r * 32
  now = ms_now()
  o.u64[2] = 0
  ; how things are here, and the revoked devices
  say = 0
  if pp.u64[pb + 4] != c.u64[4]
    say = 1
  end
  if pp.u64[pb + 5] != c.u64[5]
    say = 1
  end
  if now - pp.u64[pb + 6] > 15000
    say = 1
  end
  if say != 0
    w = shr_rec(800)
    o.u64[w] = 1
    o.u64[w + 1] = c.u64[4]
    o.u64[w + 2] = c.u64[5]
    o.u64[w + 3] = 0
    for k 0 96
      o.u64[w + 4 + k] = s.u64[8 + k]
    end
    any = 0
    for e 0 16
      if s.u64[132 + 5 * e] != 0
        any = 1
      end
    end
    if any != 0
      w = shr_rec(648)
      o.u64[w] = 2
      for k 0 80
        o.u64[w + 1 + k] = s.u64[128 + k]
      end
    end
    pp.u64[pb + 4] = c.u64[4]
    pp.u64[pb + 5] = c.u64[5]
    pp.u64[pb + 6] = now
  end
  ; the list of entries, when the two devices differ and it has not been sent for this pair of sums
  if pp.u64[pb + 1] != 0
    if pp.u64[pb + 7] == 0
      differ = 0
      if pp.u64[pb + 2] != c.u64[4]
        differ = 1
      end
      if pp.u64[pb + 3] != c.u64[5]
        differ = 1
      end
      if differ != 0
        fresh = 0
        if pp.u64[pb + 8] != c.u64[4]
          fresh = 1
        end
        if pp.u64[pb + 9] != c.u64[5]
          fresh = 1
        end
        if pp.u64[pb + 10] != pp.u64[pb + 2]
          fresh = 1
        end
        if pp.u64[pb + 11] != pp.u64[pb + 3]
          fresh = 1
        end
        if now - pp.u64[pb + 12] > 30000
          fresh = 1
        end
        if fresh != 0
          pp.u64[pb + 7] = 1
          pp.u64[pb + 8] = c.u64[4]
          pp.u64[pb + 9] = c.u64[5]
          pp.u64[pb + 10] = pp.u64[pb + 2]
          pp.u64[pb + 11] = pp.u64[pb + 3]
          pp.u64[pb + 12] = now
        end
      end
    end
  end
  if pp.u64[pb + 7] != 0
    i = pp.u64[pb + 7] - 1
    while i < SHR_MAX
      b = i * 32
      if x.u64[b] != 0
        if o.u64[2] > 40000
          break
        end
        n = x.u64[b + 14]
        w = shr_rec(112 + n)
        o.u64[w] = 3
        for k 0 12
          o.u64[w + 1 + k] = x.u64[b + k]
        end
        o.u64[w + 13] = n
        for k 0 n
          o[w * 8 + 112 + k] = x[i * 256 + 128 + k]
        end
        if x.u64[b] & SHR_F_OUT == 0
          x.u64[b] = x.u64[b] | SHR_F_OUT
          c.u64[1] = 1
        end
      end
      i += 1
    end
    pp.u64[pb + 7] = i + 1
    if i >= SHR_MAX
      pp.u64[pb + 7] = 0
    end
  end
  ; ask for the contents being fetched
  if f.u64[0] != 0
    if f.u64[1] == r
      if f.u64[5] != 0
        w = shr_rec(32)
        o.u64[w] = 5
        o.u64[w + 1] = f.u64[36]
        o.u64[w + 2] = f.u64[37]
        o.u64[w + 3] = f.u64[2]
        f.u64[5] = 0
        f.u64[6] = now
      end
    end
  end
  ; contents it asked for
  if pp.u64[pb + 13] != 0
    pp.u64[pb + 13] = 0
    ino = 0
    for i 0 SHR_MAX
      b = i * 32
      if x.u64[b] & 3 == SHR_F_USED
        if x.u64[b + 4] == pp.u64[pb + 14]
          if x.u64[b + 5] == pp.u64[pb + 15]
            ino = x.u64[b + 12]
          end
        end
      end
    end
    if ino != 0
      if vfs_kind(ino) != VKIND_FILE
        ino = 0
      end
    end
    if ino != 0
      off = pp.u64[pb + 16]
      sz = afs_size(ino)
      while o.u64[2] < 64000
        if off > sz
          break
        end
        g = 0
        if off < sz
          g = afs_read(ino, off, t, 1000)
        end
        w = shr_rec(48 + g)
        o.u64[w] = 6
        o.u64[w + 1] = pp.u64[pb + 14]
        o.u64[w + 2] = pp.u64[pb + 15]
        o.u64[w + 3] = off
        o.u64[w + 4] = sz
        o.u64[w + 5] = g
        for k 0 g
          o[w * 8 + 48 + k] = t[k]
        end
        off += g
        if off >= sz
          break
        end
      end
    end
  end
  more = 0
  if pp.u64[pb + 7] != 0
    more = 1
  end
  if f.u64[0] != 0
    if f.u64[1] == r
      more = 1
    end
  end
  q.u64[16 + r] = more
  if o.u64[2] == 0
    ret 0
  end
  o.u64[1] = r
  o.u64[0] = 1
  ret 1
endfn

; how far each device is, for the panel, and on the debug console for the tests: "{s", the row, the state, "}"
fn shr_states !hw
  pp = static SHRP
  c = static SHRC
  q = static SHRQ
  w = static SHRN
  f = static SHRF
  shr_sum()
  for r 0 8
    pb = r * 32
    st = SHR_ST_OFF
    if dv_get(r, 0) != 0
      if dv_get(r, DV_SHARED) != 0
        st = SHR_ST_WAIT
        if dv_get(r, DV_ONLINE) != 0
          if pp.u64[pb + 1] != 0
            st = SHR_ST_WORK
            if pp.u64[pb + 2] == c.u64[4]
              if pp.u64[pb + 3] == c.u64[5]
                st = SHR_ST_SAME
              end
            end
          end
        else
          ; what it said is old once it is away, and it is told anew how things are here when it is back
          for j 1 17
            pp.u64[pb + j] = 0
          end
        end
      end
    end
    q.u64[8 + r] = st
    if pp.u64[pb + 17] != st + 1
      pp.u64[pb + 17] = st + 1
      outb 0xe9 123
      outb 0xe9 115
      n = 48 + r
      outb 0xe9 n
      n = 48 + st
      outb 0xe9 n
      outb 0xe9 125
      dv_bump()
    end
  end
  n = 0
  for k 0 SHR_WANTS
    if w.u64[k * 32] != 0
      n += 1
    end
  end
  if f.u64[0] != 0
    n += 1
  end
  q.u64[2] = n
endfn

; a row that now holds another device, or none: what was known about the old one goes
fn shr_rows
  pp = static SHRP
  p = static LKPE
  f = static SHRF
  for r 0 8
    k = 0
    if p.u64[r * 32] != 0
      k = p.u64[r * 32 + 16] | 1
    end
    if pp.u64[r * 32] != k
      for j 0 32
        pp.u64[r * 32 + j] = 0
      end
      pp.u64[r * 32] = k
      if f.u64[0] != 0
        if f.u64[1] == r
          shr_drop()
        end
      end
    end
  end
endfn

; once, when the drive is open and the files are in place (pst_boot)
fn shr_start !hw
  c = static SHRC
  q = static SHRQ
  s = static SHRS
  shr_load()
  q.u64[3] = s.u64[3]
  c.u64[13] = 1
endfn

; every tick of the desktop
fn shr_tick !hw
  c = static SHRC
  q = static SHRQ
  h = static SHRI
  o = static SHRO
  p = static LKPE
  if c.u64[13] == 0
    ret
  end
  ; this device's own key is made by the network side at its first round
  d = static LKID
  s = static SHRS
  if d.u64[12] == 0
    ret
  end
  s.u64[2] = d.u64[4]
  if q.u64[0] != 0
    r = q.u64[0] - 1
    shr_revoke(r)
    x = dv_forget(r)
    q.u64[0] = 0
  end
  shr_enforce()
  shr_rows()
  on = 0
  for r 0 8
    if p.u64[r * 32] != 0
      if p.u64[r * 32 + DV_SHARED] != 0
        on = 1
      end
    end
  end
  now = ms_now()
  if on != 0
    if h.u64[0] == 1
      r = h.u64[1]
      if r u< 8
        if dv_get(r, DV_SHARED) != 0
          if shr_root(1) != 0
            shr_in(r)
          end
        end
      end
      h.u64[0] = 0
    end
    if now - c.u64[0] > 500
      c.u64[0] = now
      if shr_root(1) != 0
        shr_sets()
        for k 0 4
          if shr_scan() != 0
            break
          end
        end
      end
    end
    shr_next()
    if o.u64[0] == 0
      for k 0 8
        r = (c.u64[7] + 1 + k) % 8
        if dv_get(r, 0) != 0
          if dv_get(r, DV_SHARED) != 0
            if dv_get(r, DV_ONLINE) != 0
              if shr_out(r) != 0
                c.u64[7] = r
                break
              end
            end
          end
        end
      end
    end
  end
  shr_states()
  shr_say()
  ; onto the drive two seconds after the last change. Debug console: "{v" and whether it is there, "}"
  if c.u64[1] != 0
    if now - c.u64[2] > 2000
      c.u64[2] = now
      c.u64[1] = 0
      g = shr_save()
      ; the bell says what did not reach the drive (PSV, shell/persist.p)
      sv = static PSV
      if g == 0
        c.u64[1] = 1
        q.u64[4] = q.u64[4] | SHR_P_SAVE
        sv.u64[6] = 1
      else
        q.u64[4] = q.u64[4] & (0 - 1 - SHR_P_SAVE)
        sv.u64[6] = 0
      end
      outb 0xe9 123
      outb 0xe9 118
      n = 48 + g
      outb 0xe9 n
      outb 0xe9 125
    end
  end
endfn
