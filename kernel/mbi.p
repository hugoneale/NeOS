; Multiboot information: command line and memory map.
static CMD 256
static MBS 64
static MODT 200
; MODT words: 0 module count (at most 16), then per module 3 words from 1: start, end (exclusive), command line address
; MBS words: 0 mbinfo address, 1 flags, 2 cmdline length, 3 mmap address, 4 mmap length, 5 cmdline address

fn mb_init !hw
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
