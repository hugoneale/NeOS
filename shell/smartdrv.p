; What drivers learned (kernel/smart.p, docs/SMART.md), kept on the drive, and the user's say in it.
;
; The kernel has every driver's record in memory (kernel/udev.p). This file writes them to /etc/drivers on the sealed drive when one has
; changed, and hands what was there to the kernel once the drive is open. A driver waits for its note to be written before it
; tries a level. So a level that stops the whole PC is found, undone and refused at the next start, like one that stops the driver only.
; A record is checked by its own driver; here it is 64 words of nobody's business.
;
; Settings cell S_LEARN is the user's say: bit 0 set means learning is off; the bits above count how often "forget" was asked for, so that
; a request that came while the driver was out is still seen.
;
; The file: "NSD1", 8 words that say which class each record belongs to (the class + 1, 0 none), 8 records of 64 words
const SDV_SIZE 4168
const SDV_NET 2
static SDVB 4168
; 0 the path, 2 the new file's path
static SDVP 64
; 0 the count of the record last written, 1 1 once the drive's records were read, 2 1 when the network driver took its own over (or had
; none), 3 how many "forget" were carried out, 4 when writing last failed, 5 ticks of the last look
static SDVS 64

fn sdv_path which:i64 -> i64
  p = static SDVP
  st64 p 0 0x6972642f6374652f
  st64 p 1 0x73726576
  st64 p 2 0x6972642f6374652f
  st64 p 3 0x77656e2e73726576
  if eq which 0
    ret 12
  end
  ret 16
endfn

; once, when the drive is open and the settings are loaded (pst_boot)
fn sdv_load !hw
  s = static SDVS
  b = static SDVB
  n = call sdv_path 0
  p = static SDVP
  v = slice p 0 12
  fd = call vfs_open v 12 1
  if ge fd 0
    n = call vfs_read fd b SDV_SIZE
    c = call vfs_close fd
    m = ld64 b 0
    if eq n SDV_SIZE
      if eq m 0x3144534e
        e = static SMSE
        d = static SMSD
        for i 0 512
          j = add i 9
          w = ld64 b j
          st64 d i w
        end
        for i 0 8
          j = add i 1
          w = ld64 b j
          st64 e i w
        end
      end
    end
  end
  w = call ss_get S_LEARN
  w = shr w 1
  st64 s 3 w
  st64 s 1 1
  ; from here on a driver may try something: it will be written down
  call smst_mode 2
endfn

; write the records when one has changed; from the shell's thread, which is the one the file system listens to
fn sdv_tick !hw
  s = static SDVS
  on = ld64 s 1
  if eq on 0
    ret
  end
  call sdv_fact
  g = call smst_gen
  was = ld64 s 0
  if eq g was
    ret
  end
  ; nothing is written over what the drive had before its driver has seen it
  t = ld64 s 2
  if eq t 0
    ret
  end
  now = call ticks_now
  f = ld64 s 4
  if ne f 0
    d = sub now f
    if ult d 500
      ret
    end
  end
  b = static SDVB
  e = static SMSC
  d = static SMST
  od = static SMSD
  oe = static SMSE
  fl = call irq_save
  st64 b 0 0x3144534e
  for i 0 8
    w = ld64 e i
    old = 0
    if eq w 0
      ; a class whose driver has not run at this start keeps what the drive had
      w = ld64 oe i
      old = 1
      for k 0 8
        x = ld64 e k
        if eq x w
          w = 0
        end
      end
    end
    j = add i 1
    st64 b j w
    o = shl i 6
    for k 0 64
      q = add o k
      x = ld64 d q
      if ne old 0
        x = ld64 od q
      end
      q = add q 9
      st64 b q x
    end
  end
  g = call smst_gen
  call irq_restore fl
  n = call sdv_path 1
  p = static SDVP
  v = slice p 16 16
  ok = 0
  fd = call vfs_open v 16 14
  if ge fd 0
    w = call vfs_write fd b SDV_SIZE
    c = call vfs_close fd
    if eq w SDV_SIZE
      to = slice p 0 12
      c = call vfs_rename v 16 to 12
      if eq c 0
        ok = 1
      end
    else
      ; not all of it went in: the old file stays, and the half copy does not stay in the way
      c = call vfs_unlink v 16
    end
  end
  if eq ok 0
    st64 s 4 now
    ret
  end
  st64 s 4 0
  st64 s 0 g
  call smst_kept g
  ; debug console, for the tests: what drivers learned is on the drive
  outb 0xe9 100
  outb 0xe9 82
endfn

; SYS_LEARN for the apps, and what the Terminal asked for
fn sdv_fact !hw
  c = call sys_get SYS_LEARNGO
  if ne c 0
    call sys_set SYS_LEARNGO 0
    v = call ss_get S_LEARN
    if eq c 1
      v = and v -2
    end
    if eq c 2
      v = or v 1
    end
    if eq c 3
      v = add v 2
    end
    call ss_put S_LEARN v
  end
  r = 0
  m = call smst_get SDV_NET 0
  if eq m 0x31524d53
    r = 1
    st = call smst_get SDV_NET 3
    if eq st 1
      r = 2
    end
    off = call smst_get SDV_NET 27
    if ne off 0
      r = 3
    end
    ; the RTL8125 is told by no register: nothing to learn
    k = call nc_cached 13
    if eq k 4
      r = 4
    end
    l = call smst_get SDV_NET 28
    l = and l 15
    l = shl l 4
    r = or r l
    v = call smst_get SDV_NET 12
    v = call sdv_cap v 8
    r = or r v
    v = call smst_get SDV_NET 13
    v = call sdv_cap v 16
    r = or r v
    v = call smst_get SDV_NET 14
    x = call smst_get SDV_NET 15
    v = add v x
    v = call sdv_cap v 24
    r = or r v
  end
  call sys_set SYS_LEARN r
endfn

fn sdv_cap v:i64 sh:i64 -> i64
  if ugt v 255
    v = 255
  end
  v = shl v sh
  ret v
endfn

; the network thread's part, twice a second: the requests the driver has to answer itself. s: the network's state
fn sdv_net s:i64 !hw
  t = static SDVS
  on = ld64 t 1
  if eq on 0
    ret
  end
  ; without an adapter, or while its driver is out, there is nobody to ask; what a class without a driver had stays as it is
  m = call smst_get SDV_NET 0
  if ne m 0x31524d53
    st64 t 2 1
    ret
  end
  if eq s 0
    ret
  end
  done = ld64 t 2
  if eq done 0
    r = call nc_smart 6 0 0
    if eq r -100
      ret
    end
    st64 t 2 1
  end
  v = call ss_get S_LEARN
  off = and v 1
  have = call smst_get SDV_NET 27
  if ne have off
    w = xor off 1
    r = call nc_smart 4 w 0
  end
  n = shr v 1
  was = ld64 t 3
  if ne n was
    r = call nc_smart 5 0 0
    if ne r -100
      st64 t 3 n
    end
  end
endfn
