; svc/files.p: the file system as a service. NeFS, its journal and block cache, and the calls on paths and open files
; (kernel/nefs_blk.p, kernel/nefs.p, kernel/vfs.p: the same sources the kernel's own tests run) as a process outside the kernel.
; It drives no device and holds no key. The volume it stands on stays in the kernel (kernel/vol.p): this process asks for a
; block by its number and gets it unsealed, hands one over and it is sealed and written. So a fault in here ends one process,
; and what it could reach is the files, which are its work anyway, never the key or another program's memory.
;
; Two kinds of link reach /run/files, both from the kernel:
;   the volume (kernel/volsrv.p) says hello with 2. From then on this side asks on that link: five words (what, block, the
;     address of the 4096 bytes here), one word back.
;       1 read block  2 write block  3 how many blocks  4 adopt the volume NeBoot unlocked  5 grow it to its drive
;       6, 7 sealing format 2 on, off  8 mark it as format 2  9 a word of the volume's state  10 the drive writes out what it holds
;   the client (kernel/vfscli.p) says hello with 1 and learns where the transfer buffer of 64 KiB is; paths and file contents
;     go through it, copied by the kernel. Requests are five words, answers up to 256 bytes with the result first:
;       3 adopt and mount  4 open(path length, how)  5 close  6 read(file, bytes)  7 write(file, bytes)  8 seek  9 size
;       10 stat  11 mkdir  12 unlink  13 rename (second path at 1024)  14 readdir(path length, index)  15 sync
;       16 mounted, blocks, free blocks  17 check that everything the file system stands on opens (Bedrock)
;     -11 means: the volume has not said hello yet, ask again.
const FX_SIZE 65536
static FQ 256
static FA 256
static FX 66560
static FVB 4096
static FVQ 64
static FVA 64
static FST 32
; FST: 0 the volume's link + 1

; ---------------------------------------------------------------- the volume, from in here
fn fv_ask op:i64 bno:i64 -> i64 !hw
  s = static FST
  q = static FVQ
  a = static FVA
  b = static FVB
  l = ld64 s 0
  if eq l 0
    ret -5
  end
  l = sub l 1
  ba = addr b
  st64 q 0 op
  st64 q 1 bno
  st64 q 2 ba
  st64 q 3 0
  st64 q 4 0
  m = slice q 0 40
  r = syscall 18 l m 1
  if lt r 0
    ret -5
  end
  an = slice a 0 64
  n = syscall 19 l an 1
  if lt n 8
    ret -5
  end
  r = ld64 a 0
  ret r
endfn

fn vol_read dst:buf bno:i64 -> i64 !hw
  r = call fv_ask 1 bno
  if ne r 0
    ret r
  end
  b = static FVB
  for i 0 512
    x = ld64 b i
    st64 dst i x
  end
  ret 0
endfn

fn vol_write src:buf bno:i64 -> i64 !hw
  b = static FVB
  for i 0 512
    x = ld64 src i
    st64 b i x
  end
  r = call fv_ask 2 bno
  ret r
endfn

fn vol_blocks -> i64 !hw
  r = call fv_ask 3 0
  if lt r 0
    r = 0
  end
  ret r
endfn

fn vol_adopt dev:i64 -> i64 !hw
  r = call fv_ask 4 0
  ret r
endfn

fn vol_grow !hw
  r = call fv_ask 5 0
endfn

fn vol2_on !hw
  r = call fv_ask 6 0
endfn

fn vol2_off !hw
  r = call fv_ask 7 0
endfn

fn vol2_mark !hw -> i64
  r = call fv_ask 8 0
  ret r
endfn

fn vol_word w:i64 -> i64 !hw
  r = call fv_ask 9 w
  ret r
endfn

fn blk_flush !hw
  r = call fv_ask 10 0
endfn

; a password never comes here: unlocking and sealing a fresh drive are the kernel's and the installer's
fn vol_attach dev:i64 -> i64
  ret -38
endfn

fn vol_unlock pw:buf n:i64 -> i64
  ret 0
endfn

fn vol_format dev:i64 pw:buf n:i64 rounds:i64 nsec:i64 -> i64
  ret -38
endfn

; ---------------------------------------------------------------- the requests
; does everything the file system stands on (superblock, journal, bitmap, inodes) open with its tags? Reads only
fn fs_check -> i64 !hw
  a = call vol_adopt 0
  r = call nf_probe
  if eq r 1
    z = static NFZ
    ds = ld64 z 7
    b = static FVB
    for bn 1 ds
      rc = call fv_ask 1 bn
      if ne rc 0
        r = 0
        break
      end
    end
  end
  ret r
endfn

; answer the request in FQ; returns the length of the answer in FA
fn fs_serve -> i64 !hw
  q = static FQ
  a = static FA
  x = static FX
  s = static FST
  op = ld64 q 0
  a1 = ld64 q 1
  a2 = ld64 q 2
  a3 = ld64 q 3
  if eq op 1
    xa = addr x
    st64 a 0 0
    st64 a 1 xa
    st64 a 2 FX_SIZE
    ret 24
  end
  vl = ld64 s 0
  if eq vl 0
    st64 a 0 -11
    ret 8
  end
  r = -38
  ln = 8
  if eq op 3
    r = call vfs_adopt 0
  end
  if eq op 5
    r = call vfs_close a1
  end
  if eq op 8
    r = call vfs_seek a1 a2
  end
  if eq op 9
    r = call vfs_size a1
  end
  if eq op 15
    r = call vfs_sync
  end
  if eq op 16
    r = call vfs_mounted
    v = call nf_get 1
    st64 a 1 v
    v = call nf_free_user
    st64 a 2 v
    ln = 24
  end
  if eq op 17
    r = call fs_check
  end
  ; a file's bytes: never more than the transfer buffer holds
  if eq op 6
    r = -22
    if ule a2 FX_SIZE
      d = slice x 0 a2
      r = call vfs_read a1 d a2
    end
  end
  if eq op 7
    r = -22
    if ule a2 FX_SIZE
      d = slice x 0 a2
      r = call vfs_write a1 d a2
    end
  end
  ; one path at the start of the transfer buffer
  pth = 0
  if eq op 4
    pth = 1
  end
  if uge op 10
    if ule op 14
      pth = 1
    end
  end
  if ne pth 0
    r = -36
    k = sub a1 1
    if ult k 1023
      p = slice x 0 a1
      if eq op 4
        r = call vfs_open p a1 a2
      end
      if eq op 10
        r = call vfs_stat p a1
        for i 0 7
          v = call vfs_stat_get i
          j = add i 1
          st64 a j v
        end
        ln = 64
      end
      if eq op 11
        r = call vfs_mkdir p a1
      end
      if eq op 12
        r = call vfs_unlink p a1
      end
      if eq op 13
        r = -36
        k = sub a2 1
        if ult k 1023
          p2 = slice x 1024 a2
          r = call vfs_rename p a1 p2 a2
        end
      end
      if eq op 14
        r = call vfs_readdir p a1 a2
        nl = 0
        if gt r 0
          nl = call vfs_name_len
          if ugt nl 64
            nl = 64
          end
          for i 0 nl
            c = call vfs_name_byte i
            j = add i 64
            st8 a j c
          end
        end
        st64 a 1 nl
        ln = 128
      end
    end
  end
  st64 a 0 r
  ret ln
endfn

fn main -> i64 !hw
  q = static FQ
  a = static FA
  s = static FST
  loop
    busy = 0
    for l 0 4
      rq = slice q 0 256
      n = syscall 19 l rq 0
      if eq n -32
        x = syscall 20 l
        vl = ld64 s 0
        vl = sub vl 1
        if eq vl l
          st64 s 0 0
        end
      end
      if ge n 40
        op = ld64 q 0
        ln = 8
        if eq op 2
          vl = add l 1
          st64 s 0 vl
          st64 a 0 0
        else
          ln = call fs_serve
        end
        ans = slice a 0 ln
        x = syscall 18 l ans 1
        busy = 1
      end
    end
    if eq busy 0
      call svc_nap 100
    end
  end
  ret 0
endfn

; the journal's test hook of the kernel's own tests; nothing sets it here
fn kexit c:i64
  r = syscall 0 c
endfn
