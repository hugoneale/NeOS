; gpt.p: what is on a disk before NeOS goes on it, and the way NeOS goes beside it (docs/INSTALL.md, "Beside another system").
; The installer reads the partition table (GPT) and takes it at its word only when both copies are whole and say the same. It finds
; the free space between the partitions, and when the owner chooses one it adds two lines to the table for NeOS's two partitions
; there. Every other line, the disk's own name and sector 0 stay byte for byte what they were, and so does every sector outside that
; free space: kernel/blk.p refuses the write (blk_fence), whoever asks. The table itself can be written only during gp_apply.
; Compact P-Type (lowered by `p op`).
; GS words
const GP_CODE 0
const GP_NPART 1
const GP_FOREIGN 2
const GP_NFREE 3
const GP_SLOTA 4
const GP_SLOTB 5
; a NeOS found on the disk: where its start partition and its drive begin, the sectors of the drive, 1 when it has the whole disk
const GP_NEP1 6
const GP_NEP2 7
const GP_NEP2N 8
const GP_WHOLE 9
; what was chosen: 0 the whole disk, 1 a free space beside what is there, 2 a NeOS that stands beside something is put back
const GP_MODE 10
const GP_PICK 11
const GP_NOPT 12
const GP_SHOWN 13
; and the size of the start partition it has: 65536 sectors, or 32768 when a NeOS from before 0.15.0 set the disk up
const GP_NEP1N 14
; codes of gp_scan: 0 nothing on the disk, 1 a table that can be relied on, 2 the older MBR table, 3 a table that is damaged or unusual
const GP_MINFREE 131072
const GP_ALIGN 2048
static GS 128
; the two largest free spaces: first sector and sectors
static GFR 32
; the choices offered, in order: 1 << 48 | free space, 2 << 48 repair, 3 << 48 the whole disk
static GOP 64
; the partitions to show, at most 16: kind << 56 | sectors.
; kinds: 0 other, 1 EFI system, 2 Linux, 3 Linux swap, 4 Windows, 5 macOS, 6 NeOS, 7 BIOS boot, 8 NeOS start
static GPL 128
static GHA 512
static GHB 512
static GEB 16384

fn gp_get k:i64 -> i64
  s = static GS
  ret s.u64[k]
endfn
fn gp_set k:i64 v:i64
  s = static GS
  s.u64[k] = v
endfn
fn gp_free_at i:i64 -> i64
  f = static GFR
  ret f.u64[(i & 1) * 2]
endfn
fn gp_free_n i:i64 -> i64
  f = static GFR
  ret f.u64[(i & 1) * 2 + 1]
endfn
fn gp_opt i:i64 -> i64
  o = static GOP
  ret o.u64[i & 7]
endfn
fn gp_part i:i64 -> i64
  p = static GPL
  ret p.u64[i & 15]
endfn

; the checksum of a table's heading, as it should stand at its byte 16
fn gp_hcrc h:buf -> i64 !hw
  ha = addr h
  c = h.u32[4]
  h.u32[4] = 0
  v = crc32(ha, 92)
  h.u32[4] = c
  ret v
endfn

; 1 when h is the heading of a table that lies at sector me, with the other copy at alt and its lines at ent, on a disk of sec sectors
fn gp_hdr_ok h:buf me:i64 alt:i64 ent:i64 sec:i64 -> i64 !hw
  if h.u64[0] != 0x5452415020494645
    ret 0
  end
  if h.u32[2] != 0x10000
    ret 0
  end
  if h.u32[3] != 92
    ret 0
  end
  if h.u64[3] != me
    ret 0
  end
  if h.u64[4] != alt
    ret 0
  end
  if h.u64[9] != ent
    ret 0
  end
  if h.u32[20] != 128
    ret 0
  end
  if h.u32[21] != 128
    ret 0
  end
  fu = h.u64[5]
  lu = h.u64[6]
  if fu u< 34
    ret 0
  end
  if lu u> sec - 34
    ret 0
  end
  if fu u> lu
    ret 0
  end
  if gp_hcrc(h) != h.u32[4]
    ret 0
  end
  ret 1
endfn

; read both copies of the table. 0 nothing there, 1 both whole and the same (lines in GPTE, headings in GHA and GHB), 2 an MBR, 3 not to be relied on
fn gp_load dev:i64 sec:i64 -> i64 !hw
  v = static VB
  a = static GHA
  b = static GHB
  g = static GPTE
  e = static GEB
  ga = addr g
  if blk_rw(dev, 0, 0, 1, v) != 0
    ret 3
  end
  sig = v.u16[255]
  ee = 0
  oth = 0
  for i 0 4
    t = v[450 + i * 16]
    if t == 0xee
      ee = 1
    else
      if t != 0
        oth = 1
      end
    end
  end
  if blk_rw(dev, 0, 1, 1, a) != 0
    ret 3
  end
  if a.u64[0] != 0x5452415020494645
    if ee != 0
      ret 3
    end
    if sig == 0xaa55
      if oth != 0
        ret 2
      end
    end
    ret 0
  end
  if sig != 0xaa55
    ret 3
  end
  if ee == 0
    ret 3
  end
  if gp_hdr_ok(a, 1, sec - 1, 2, sec) == 0
    ret 3
  end
  if blk_rw(dev, 0, 2, 32, g) != 0
    ret 3
  end
  if crc32(ga, 16384) != a.u32[22]
    ret 3
  end
  if blk_rw(dev, 0, sec - 1, 1, b) != 0
    ret 3
  end
  if gp_hdr_ok(b, sec - 1, 1, sec - 33, sec) == 0
    ret 3
  end
  if b.u32[22] != a.u32[22]
    ret 3
  end
  for i 5 9
    if b.u64[i] != a.u64[i]
      ret 3
    end
  end
  if blk_rw(dev, 0, sec - 33, 32, e) != 0
    ret 3
  end
  if bufeq(g, e, 16384) == 0
    ret 3
  end
  ret 1
endfn

; 1 when line i of the table is in use
fn gp_used i:i64 -> i64
  g = static GPTE
  if (g.u64[i * 16] | g.u64[i * 16 + 1]) != 0
    ret 1
  end
  ret 0
endfn

; 1 when no partition in the table has a sector between lo and hi (both counted); line skip is not looked at
fn gp_clear lo:i64 hi:i64 skip:i64 -> i64
  g = static GPTE
  for j 0 128
    if j != skip
      if gp_used(j) != 0
        if g.u64[j * 16 + 4] u<= hi
          if g.u64[j * 16 + 5] u>= lo
            ret 0
          end
        end
      end
    end
  end
  ret 1
endfn

; every partition inside the part of the disk the table gives out, none over another; notes two empty lines. 1 when so
fn gp_lines_ok -> i64
  g = static GPTE
  a = static GHA
  fu = a.u64[5]
  lu = a.u64[6]
  n = 0
  sa = -1
  sb = -1
  for i 0 128
    if gp_used(i) != 0
      n += 1
      f = g.u64[i * 16 + 4]
      l = g.u64[i * 16 + 5]
      if f u< fu
        ret 0
      end
      if l u> lu
        ret 0
      end
      if f u> l
        ret 0
      end
      if gp_clear(f, l, i) == 0
        ret 0
      end
    else
      if sa < 0
        sa = i
      else
        if sb < 0
          sb = i
        end
      end
    end
  end
  gp_set(GP_NPART, n)
  gp_set(GP_SLOTA, sa)
  gp_set(GP_SLOTB, sb)
  ret 1
endfn

; what kind of partition a type is, from its first eight bytes
fn gp_kind t:i64 -> i64
  if t == 0x11d2f81fc12a7328
    ret 1
  end
  if t == 0x477284830fc63daf
    ret 2
  end
  if t == 0x44c2f507e6d6d379
    ret 2
  end
  if t == 0x4f132eb4933ac7e1
    ret 2
  end
  if t == 0x4db1e8cd4f68bce3
    ret 2
  end
  if t == 0x426259e6bc13c2ff
    ret 2
  end
  if t == 0x43c4a4ab0657fd6d
    ret 3
  end
  if t == 0x4433b9e5ebd0a0a2
    ret 4
  end
  if t == 0x4db80b5ce3c9e316
    ret 4
  end
  if t == 0x4d4006d1de94bba4
    ret 4
  end
  if t == 0x11aa00007c3457ef
    ret 5
  end
  if t == 0x11aa000048465300
    ret 5
  end
  if t == 0x697664724e654f53
    ret 6
  end
  if t == 0x6e6f644921686148
    ret 7
  end
  ret 0
endfn

; a NeOS on this disk: a partition of NeOS's type that begins with a NeSecure heading, and its start partition right in front of it, in
; one of the two sizes it has had (install/inst.p P1SIZE, P1OLD)
fn gp_find_neos dev:i64 !hw
  g = static GPTE
  v = static VB
  for i 0 128
    if gp_used(i) != 0
      if g.u64[i * 16] == 0x697664724e654f53
        if g.u64[i * 16 + 1] == 0x362a9f0b1c7de1a5
          f = g.u64[i * 16 + 4]
          n = gp_start_n(f)
          if n != 0
            if blk_rw(dev, 0, f, 1, v) == 0
              if v.u64[0] == 0x313056434553454e
                gp_set(GP_NEP1, f - n)
                gp_set(GP_NEP1N, n)
                gp_set(GP_NEP2, f)
                gp_set(GP_NEP2N, g.u64[i * 16 + 5] - f + 1)
                if f == 2048 + n
                  gp_set(GP_WHOLE, 1)
                end
                ret
              end
            end
          end
        end
      end
    end
  end
endfn

; the sectors of the EFI system partition that ends right before sector f, when it is as large as NeOS makes it; or 0
fn gp_start_n f:i64 -> i64
  g = static GPTE
  for j 0 128
    if g.u64[j * 16] == 0x11d2f81fc12a7328
      if g.u64[j * 16 + 5] == f - 1
        n = f - g.u64[j * 16 + 4]
        if n == P1SIZE
          ret n
        end
        if n == P1OLD
          ret n
        end
      end
    end
  end
  ret 0
endfn

; the partitions to show, and how many of them are not NeOS's own
fn gp_list
  g = static GPTE
  p = static GPL
  n = 0
  fo = 0
  p1 = gp_get(GP_NEP1)
  for i 0 128
    if gp_used(i) != 0
      k = gp_kind(g.u64[i * 16])
      f = g.u64[i * 16 + 4]
      if p1 != 0
        if f == p1
          k = 8
        end
      end
      if k < 6
        fo += 1
      end
      if n < 16
        p.u64[n] = k << 56 | (g.u64[i * 16 + 5] - f + 1)
        n += 1
      end
    end
  end
  gp_set(GP_SHOWN, n)
  gp_set(GP_FOREIGN, fo)
endfn

; one free space, from sector lo to hi: kept when it is one of the two largest that hold NeOS. Its edges are moved in to whole MiB
fn gp_gap lo:i64 hi:i64
  fr = static GFR
  s = (lo + GP_ALIGN - 1) & -GP_ALIGN
  e = (hi + 1) & -GP_ALIGN
  if e u<= s
    ret
  end
  n = e - s
  if n u< GP_MINFREE
    ret
  end
  c = gp_get(GP_NFREE)
  if c < 2
    fr.u64[c * 2] = s
    fr.u64[c * 2 + 1] = n
    gp_set(GP_NFREE, c + 1)
    ret
  end
  w = 0
  if fr.u64[3] u< fr.u64[1]
    w = 1
  end
  if n u> fr.u64[w * 2 + 1]
    fr.u64[w * 2] = s
    fr.u64[w * 2 + 1] = n
  end
endfn

; the free spaces: what lies between one partition and the next, from the first sector the table gives out to the last
fn gp_gaps
  g = static GPTE
  a = static GHA
  cur = a.u64[5]
  lu = a.u64[6]
  for round 0 130
    nx = -1
    for i 0 128
      if gp_used(i) != 0
        f = g.u64[i * 16 + 4]
        if f u>= cur
          if nx < 0
            nx = i
          else
            if f u< g.u64[nx * 16 + 4]
              nx = i
            end
          end
        end
      end
    end
    if nx < 0
      if cur u<= lu
        gp_gap(cur, lu)
      end
      ret
    end
    f = g.u64[nx * 16 + 4]
    if f u> cur
      gp_gap(cur, f - 1)
    end
    cur = g.u64[nx * 16 + 5] + 1
  end
endfn

; the choices, in the order they are offered: the free spaces, putting NeOS back, the whole disk
fn gp_opts
  o = static GOP
  n = 0
  if gp_get(GP_CODE) == 1
    if gp_get(GP_SLOTB) >= 0
      c = gp_get(GP_NFREE)
      for i 0 c
        o.u64[n] = 1 << 48 | i
        n += 1
      end
    end
    if gp_get(GP_NEP2) != 0
      o.u64[n] = 2 << 48
      n += 1
    end
  end
  o.u64[n] = 3 << 48
  n += 1
  gp_set(GP_NOPT, n)
endfn

; look at the disk. Returns the code (see above); everything found is in GS
fn gp_scan dev:i64 sec:i64 -> i64 !hw
  s = static GS
  for i 0 16
    s.u64[i] = 0
  end
  c = gp_load(dev, sec)
  if c == 1
    if gp_lines_ok() == 0
      c = 3
    end
  end
  gp_set(GP_CODE, c)
  if c == 1
    gp_find_neos(dev)
    gp_list()
    gp_gaps()
  end
  gp_opts()
  ret c
endfn

; 1 when the owner has to be asked where NeOS goes: something that is not NeOS's own is on the disk, or may be
fn gp_ask -> i64
  c = gp_get(GP_CODE)
  if c == 0
    ret 0
  end
  if c == 1
    if gp_get(GP_FOREIGN) == 0
      ret 0
    end
  end
  ret 1
endfn

; put the checksums of the lines into heading h, then its own
fn gp_seal h:buf c:i64 !hw
  h.u32[22] = c
  h.u32[4] = gp_hcrc(h)
endfn

; NeOS's two lines go into the table: the start partition at p1 and the drive behind it, n sectors. The copy at the end of the disk is
; written first and the first copy last, so that at every moment one whole table is on the disk: the old one, or the new one.
; Nothing else in the table or its headings changes. 0 when done
fn gp_apply sec:i64 p1:i64 n:i64 -> i64 !hw
  g = static GPTE
  a = static GHA
  b = static GHB
  ga = addr g
  aa = addr a
  ba = addr b
  sa = gp_get(GP_SLOTA)
  sb = gp_get(GP_SLOTB)
  p2 = p1 + P1SIZE
  if sb < 0
    ret -20
  end
  if gp_clear(p1, p2 + n - 1, -1) == 0
    ret -21
  end
  if p1 u< a.u64[5]
    ret -21
  end
  if p2 + n - 1 u> a.u64[6]
    ret -21
  end
  for i 0 16
    g.u64[sa * 16 + i] = 0
    g.u64[sb * 16 + i] = 0
  end
  is_set(11, p1)
  is_set(12, p2 - 1)
  is_set(13, 0x11d2f81fc12a7328)
  is_set(14, 0x3bc93ec9a0004bba)
  gpt_entry_n(sa, 0)
  is_set(11, p2)
  is_set(12, p2 + n - 1)
  is_set(13, 0x697664724e654f53)
  is_set(14, 0x362a9f0b1c7de1a5)
  gpt_entry_n(sb, 1)
  c = crc32(ga, 16384)
  gp_seal(a, c)
  gp_seal(b, c)
  blk_fence_table(1)
  rc = wr_ver(sec - 33, 32, ga)
  if rc == 0
    rc = wr_ver(sec - 1, 1, ba)
  end
  if rc == 0
    rc = wr_ver(2, 32, ga)
  end
  if rc == 0
    rc = wr_ver(1, 1, aa)
  end
  blk_fence_table(0)
  ret rc
endfn

; ---------------------------------------------------------------- the question, in characters (install/pic.p draws the same)
fn gp_kind_name k:i64 !hw
  if k == 0
    is_T_PK0()
  end
  if k == 1
    is_T_PK1()
  end
  if k == 2
    is_T_PK2()
  end
  if k == 3
    is_T_PK3()
  end
  if k == 4
    is_T_PK4()
  end
  if k == 5
    is_T_PK5()
  end
  if k == 6
    is_T_PK6()
  end
  if k == 7
    is_T_PK7()
  end
  if k == 8
    is_T_PK8()
  end
endfn

fn gp_show_parts !hw
  n = gp_get(GP_SHOWN)
  is_T_WH1()
  cnl()
  for i 0 n
    v = gp_part(i)
    cputc(32)
    cputc(32)
    cputc(45)
    cputc(32)
    gp_kind_name(v >> 56)
    cputc(32)
    size_print(v & 0xffffffffffffff)
    cnl()
  end
  if gp_get(GP_NPART) > n
    is_T_WHMORE()
    cnl()
  end
endfn

fn gp_show_opts !hw
  n = gp_get(GP_NOPT)
  for i 0 n
    v = gp_opt(i)
    k = v >> 48
    cputc(32)
    cputc(32)
    cdec(i + 1)
    cputc(41)
    cputc(32)
    if k == 1
      is_T_WHF()
      size_print(gp_free_n(v & 1))
      is_T_WHF2()
    end
    if k == 2
      is_T_WHR()
    end
    if k == 3
      is_T_WHE()
    end
    cnl()
  end
endfn

; why there is no free space to choose, when there is none
fn gp_show_why !hw
  c = gp_get(GP_CODE)
  if c == 2
    is_T_WHOLD()
    cnl()
    ret
  end
  if c == 3
    is_T_WHBAD()
    cnl()
    ret
  end
  if gp_get(GP_SLOTB) < 0
    is_T_WHFULL()
    cnl()
    ret
  end
  if gp_get(GP_NFREE) == 0
    is_T_WHNOFREE()
    cnl()
    is_T_WHNOFREE2()
    cnl()
  end
endfn
