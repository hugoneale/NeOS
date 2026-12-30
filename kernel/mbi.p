; Multiboot information: command line and memory map.
static CMD 256
static MBS 64
static MODT 392
; MODT words: 0 module count (at most 16), then per module 3 words from 1: start, end (exclusive), command line address
; MBS words: 0 mbinfo address, 1 flags, 2 cmdline length, 3 mmap address, 4 mmap length, 5 cmdline address, 6 1 when UEFI firmware started us

; what a multiboot2 loader adds, which is how a PC that starts through UEFI gets here (tools/mb2wrap.py):
; FWB  the firmware's picture: 0 address (0: none), 1 bytes from line to line, 2 width, 3 height, 4 to 6 where red, green and blue start
; RSDPB  a copy of the ACPI root pointer (UEFI keeps it nowhere the kernel could find it); word 7 is 1 when there is one
; MMB  the memory map in the multiboot 1 layout, which pmm.p and vm.p read
static FWB 64
static RSDPB 64
static MMB 8192
static MODP 4096

fn mb2_init a:i64 !hw
  m = static MBS
  w = phys a 8
  tot = ld32 w 0
  o = 8
  while ult o tot
    ta = add a o
    w = phys ta 48
    ty = ld32 w 0
    ty = and ty 65535
    sz = ld32 w 1
    if ult sz 8
      break
    end
    if eq ty 0
      break
    end
    if eq ty 1
      n = sub sz 9
      if ugt n 254
        n = 254
      end
      c = static CMD
      x = add ta 8
      src = phys x 256
      for i 0 n
        ch = ld8 src i
        st8 c i ch
      end
      st64 m 2 n
    end
    if eq ty 3
      mt = static MODT
      mc = ld64 mt 0
      if ult mc 16
        j = mul mc 3
        j = add j 1
        x = ld32 w 2
        e = ld32 w 3
        if ult x 4096
          ; GRUB for UEFI puts the first module at address 0, where the kernel keeps a page that faults: take a copy
          n = sub e x
          if ule n 4096
            pb = static MODP
            src = phys x 4096
            for i 0 n
              ch = ld8 src i
              st8 pb i ch
            end
            x = addr pb
            e = add x n
          end
        end
        st64 mt j x
        j = add j 1
        st64 mt j e
        j = add j 1
        x = add ta 16
        st64 mt j x
        mc = add mc 1
        st64 mt 0 mc
      end
    end
    if eq ty 6
      es = ld32 w 2
      d = static MMB
      n = 0
      x = 16
      while ult x sz
        if uge n 340
          break
        end
        y = add ta x
        ew = phys y 24
        k = mul n 6
        st32 d k 20
        for i 0 5
          v = ld32 ew i
          k = add k 1
          st32 d k v
        end
        n = add n 1
        x = add x es
      end
      da = addr d
      st64 m 3 da
      n = mul n 24
      st64 m 4 n
    end
    if eq ty 8
      ; type 1 is a picture of plain colours; only 32 bits a pixel are used
      bt = ld32 w 7
      kind = shr bt 8
      kind = and kind 255
      bpp = and bt 255
      f = static FWB
      if eq kind 1
        if eq bpp 32
          v = ld64 w 1
          st64 f 0 v
          v = ld32 w 4
          st64 f 1 v
          v = ld32 w 5
          st64 f 2 v
          v = ld32 w 6
          st64 f 3 v
          v = ld8 w 32
          st64 f 4 v
          v = ld8 w 34
          st64 f 5 v
          v = ld8 w 36
          st64 f 6 v
        end
      end
    end
    if eq ty 12
      st64 m 6 1
    end
    r = 0
    if eq ty 14
      r = 1
    end
    if eq ty 15
      r = 1
    end
    if ne r 0
      d = static RSDPB
      n = sub sz 8
      if ugt n 40
        n = 40
      end
      for i 0 n
        k = add i 8
        v = ld8 w k
        st8 d i v
      end
      st64 d 7 1
    end
    o = add o sz
    o = add o 7
    o = and o -8
  end
endfn

fn mb_init !hw
  mg = mbmagic
  if eq mg 0x36d76289
    x = mbinfo
    call mb2_init x
    ret
  end
  m = static MBS
  a = mbinfo
  st64 m 0 a
  w = phys a 128
  fl = ld32 w 0
  st64 m 1 fl
  c = static CMD
  t = and fl 4
  if ne t 0
    cp = ld32 w 4
    st64 m 5 cp
    src = phys cp 255
    n = 0
    for i 0 255
      ch = ld8 src i
      if eq ch 0
        break
      end
      st8 c i ch
      n = add n 1
    end
    st64 m 2 n
  end
  t = and fl 8
  if ne t 0
    mc = ld32 w 5
    ma = ld32 w 6
    mt = static MODT
    if ugt mc 16
      mc = 16
    end
    st64 mt 0 mc
    for i 0 mc
      e = mul i 16
      e = add e ma
      mw = phys e 16
      m0 = ld32 mw 0
      m1 = ld32 mw 1
      m2 = ld32 mw 2
      j = mul i 3
      j = add j 1
      st64 mt j m0
      j = add j 1
      st64 mt j m1
      j = add j 1
      st64 mt j m2
    end
  end
  t = and fl 64
  if ne t 0
    ml = ld32 w 11
    ma = ld32 w 12
    st64 m 3 ma
    st64 m 4 ml
  end
endfn

; did UEFI firmware start this PC
fn mb_efi -> i64
  m = static MBS
  r = ld64 m 6
  ret r
endfn

; 1 when the packed pattern (first n bytes of p, at most 8) occurs in the command line
fn cmd_has p:i64 n:i64 -> i64
  m = static MBS
  c = static CMD
  len = ld64 m 2
  r = 0
  if ule n len
    lim = sub len n
    lim = add lim 1
    for i 0 lim
      ok = 1
      for j 0 n
        a = add i j
        ch = ld8 c a
        sh = mul j 8
        want = shr p sh
        want = and want 255
        if ne ch want
          ok = 0
        end
      end
      if ne ok 0
        r = 1
      end
    end
  end
  ret r
endfn

; modules loaded by the boot loader: count, and start / end of module i (physical addresses)
fn mod_count -> i64
  mt = static MODT
  r = ld64 mt 0
  ret r
endfn

fn mod_start i:i64 -> i64
  mt = static MODT
  j = mul i 3
  j = add j 1
  r = ld64 mt j
  ret r
endfn

fn mod_end i:i64 -> i64
  mt = static MODT
  j = mul i 3
  j = add j 2
  r = ld64 mt j
  ret r
endfn
