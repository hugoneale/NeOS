; WS2: AHCI SATA host controller driver (PCI class 01:06). Polled, one command slot, 48-bit LBA DMA through the shared
; bounce buffer. Up to two ports with an ATA disk attached get a block device each.
static AHS 16
; AHS words: 0 arena for the ports' command memory (from dma_alloc; the controller is told dma_pa of it), 1 ports found

fn ahci_wait_clear w:buf idx:i64 mask:i64 -> i64 !hw
  for i 0 2000000
    v = ld32 w idx
    m = and v mask
    if eq m 0
      ret 0
    end
  end
  ret -1
endfn

; stop a port's command engine
fn ahci_stop w:buf pi:i64 !hw
  base = shl pi 5
  base = add base 64
  cmd = add base 6
  ; clear ST (bit 0) and FRE (bit 4), wait for CR and FR to drop
  v = ld32 w cmd
  nm = xor 0x11 -1
  v = and v nm
  st32 w cmd v
  call ahci_wait_clear w cmd 0xc000
endfn

fn ahci_init -> i64 !hw
  s = static AHS
  bdf = call pci_find_cs 0x0106 0
  if lt bdf 0
    ret 0
  end
  call pci_enable bdf
  abar = call pci_bar bdf 5
  w = phys abar 8192
  ; AHCI enable (GHC.AE, bit 31)
  g = ld32 w 1
  g = or g 0x80000000
  st32 w 1 g
  pi = ld32 w 3
  a = ld64 s 0
  if eq a 0
    a = call dma_alloc 8192
    if eq a 0
      ret 0
    end
    st64 s 0 a
  end
  found = 0
  for p 0 32
    bit = shr pi p
    bit = and bit 1
    if ne bit 0
      if ult found 2
        base = shl p 5
        base = add base 64
        ssts = add base 10
        det = ld32 w ssts
        det = and det 15
        sg = add base 9
        sig = ld32 w sg
        if eq det 3
          if eq sig 0x101
            call ahci_stop w p
            arena = shl found 12
            arena = add arena a
            ; command list at +0, received FIS at +1024, command table at +2048
            clb = add base 0
            ap = call dma_pa arena
            st32 w clb ap
            clbu = add base 1
            st32 w clbu 0
            fb = add base 2
            fa = add ap 1024
            st32 w fb fa
            fbu = add base 3
            st32 w fbu 0
            serr = add base 12
            st32 w serr 0xffffffff
            is = add base 4
            st32 w is 0xffffffff
            cmd = add base 6
            c = ld32 w cmd
            c = or c 0x10
            st32 w cmd c
            c = or c 1
            st32 w cmd c
            ; identify: sector count in words 100-103
            row = call blk_add 2 0 abar p arena
            if ge row 0
              rr = call blk_row row
              rc = call ahci_cmd rr 0 0 1 0xec
              if eq rc 0
                bp = call blk_bounce
                bw = phys bp 512
                cap = ld64 bw 25
                t = static BLKT
                r1 = call blk_row row
                r1 = add r1 1
                st64 t r1 cap
                found = add found 1
              else
                t = static BLKT
                st64 t 0 row
              end
            end
          end
        end
      end
    end
  end
  st64 s 1 found
  ret found
endfn

; issue one ATA command on the row's port: cmd 0x25 read DMA ext, 0x35 write DMA ext, 0xec identify, 0xea flush (n 0: no data)
fn ahci_cmd row:i64 wr:i64 lba:i64 n:i64 cmd:i64 -> i64 !hw
  t = static BLKT
  k = add row 2
  abar = ld64 t k
  k = add row 3
  p = ld64 t k
  k = add row 4
  arena = ld64 t k
  w = phys abar 8192
  base = shl p 5
  base = add base 64
  bp = call blk_bounce
  mw = phys arena 4096
  ; command header 0 (8 dwords at arena + 0): CFL 5, write bit, one PRD
  h = 5
  if ne wr 0
    h = or h 0x40
  end
  if ne n 0
    h = or h 0x10000
  end
  st32 mw 0 h
  st32 mw 1 0
  ap = call dma_pa arena
  ct = add ap 2048
  st32 mw 2 ct
  st32 mw 3 0
  ; command table at +2048: CFIS (dword index 512), PRD at +0x80
  for i 0 32
    j = add i 512
    st32 mw j 0
  end
  st8 mw 2048 0x27
  st8 mw 2049 0x80
  st8 mw 2050 cmd
  st8 mw 2052 lba
  l = shr lba 8
  st8 mw 2053 l
  l = shr lba 16
  st8 mw 2054 l
  st8 mw 2055 0x40
  l = shr lba 24
  st8 mw 2056 l
  l = shr lba 32
  st8 mw 2057 l
  l = shr lba 40
  st8 mw 2058 l
  st8 mw 2060 n
  l = shr n 8
  st8 mw 2061 l
  ; PRD: base, 0, byte count - 1
  d = add ct 128
  bpp = call dma_pa bp
  st32 mw 544 bpp
  st32 mw 545 0
  st32 mw 546 0
  nb = shl n 9
  if ne n 0
    nb = sub nb 1
  end
  st32 mw 547 nb
  is = add base 4
  st32 w is 0xffffffff
  ci = add base 14
  st32 w ci 1
  t0 = rdtsc
  loop
    v = ld32 w ci
    v = and v 1
    if eq v 0
      tf = add base 8
      x = ld32 w tf
      x = and x 0x89
      if ne x 0
        ret -5
      end
      ret 0
    end
    is2 = ld32 w is
    e = and is2 0x40000000
    if ne e 0
      ret -6
    end
    late = call waited t0 64
    if ne late 0
      break
    end
  end
  ret -4
endfn

fn ahci_rw row:i64 wr:i64 lba:i64 n:i64 -> i64 !hw
  c = 0x25
  if ne wr 0
    c = 0x35
  end
  r = call ahci_cmd row wr lba n c
  ret r
endfn
