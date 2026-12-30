; What the loader hands over, on AArch64: a flattened device tree (its address arrives in x0 and the compiler keeps it for `bootarg`).
; mb_init reads it into the same tables the x86 kernel fills from the multiboot information, so the frame allocator, the paging
; code and everything that asks `cmd_has` are the shared source:
;   CMD, MBS   the command line (/chosen/bootargs) and where the memory map is
;   MMB        the memory map in the multiboot 1 layout: one entry for each range of a /memory node
;   MODT       module 0 is what the loader passed as an initial ram disk (/chosen/linux,initrd-start and -end), if anything
;   FDT        the tree itself, and where the board's PCI configuration space is (the node pcie@...)
static CMD 256
static MBS 64
static MODT 392
static FWB 64
static RSDPB 64
static MMB 8192
static MODP 4096
static FDT 256
; FDT words: 16 processors named in the tree, 17 to 24 what each calls itself (MPIDR), then
; FDT words: 0 tree address, 5 its size, 7 and 8 where its structure and its strings start, 9 and 10 PCI configuration space
; (address, size), 11 and 12 the initial ram disk, 13 memory ranges found

fn fdt_get i:i64 -> i64
  f = static FDT
  r = ld64 f i
  ret r
endfn

fn be32 w:buf i:i64 -> i64
  x = ld32 w i
  r = bswap32 x
  ret r
endfn

; do the n (at most 8) bytes at byte offset boff of w spell the packed text p? exact: the next byte must be the end of the text
fn fdt_is w:buf boff:i64 p:i64 n:i64 exact:i64 -> i64
  ok = 1
  for j 0 n
    a = add boff j
    ch = ld8 w a
    sh = mul j 8
    want = shr p sh
    want = and want 255
    if ne ch want
      ok = 0
    end
  end
  if ne exact 0
    a = add boff n
    ch = ld8 w a
    if ne ch 0
      ok = 0
    end
  end
  ret ok
endfn

; one or two cells at word dw as a number
fn fdt_cells w:buf dw:i64 n:i64 -> i64
  r = call be32 w dw
  if uge n 2
    k = add dw 1
    lo = call be32 w k
    r = shl r 32
    r = or r lo
  end
  ret r
endfn

fn mmb_add base:i64 size:i64
  f = static FDT
  d = static MMB
  n = ld64 f 13
  if uge n 300
    ret
  end
  k = mul n 6
  st32 d k 20
  k = add k 1
  st32 d k base
  k = add k 1
  x = shr base 32
  st32 d k x
  k = add k 1
  st32 d k size
  k = add k 1
  x = shr size 32
  st32 d k x
  k = add k 1
  st32 d k 1
  n = add n 1
  st64 f 13 n
endfn

fn fdt_walk !hw
  f = static FDT
  m = static MBS
  dtb = ld64 f 0
  total = ld64 f 5
  w = phys dtb total
  offs = ld64 f 7
  offstr = ld64 f 8
  wi = shr offs 2
  lim = shr total 2
  depth = 0
  kind = 0
  incpu = 0
  loop
    if uge wi lim
      break
    end
    tok = call be32 w wi
    wi = add wi 1
    if eq tok 9
      break
    end
    if eq tok 1
      boff = shl wi 2
      n = 0
      loop
        a = add boff n
        ch = ld8 w a
        n = add n 1
        if eq ch 0
          break
        end
      end
      depth = add depth 1
      if eq depth 2
        kind = 0
        x = call fdt_is w boff 0x79726f6d656d 6 0
        if ne x 0
          kind = 1
        end
        x = call fdt_is w boff 0x6e65736f6863 6 1
        if ne x 0
          kind = 2
        end
        x = call fdt_is w boff 0x4065696370 5 0
        if ne x 0
          kind = 3
        end
        x = call fdt_is w boff 0x73757063 4 1
        if ne x 0
          kind = 4
        end
      end
      ; a processor: /cpus/cpu@N
      incpu = 0
      if eq depth 3
        if eq kind 4
          x = call fdt_is w boff 0x40757063 4 0
          if ne x 0
            incpu = 1
          end
        end
      end
      n = add n 3
      n = shr n 2
      wi = add wi n
    end
    if eq tok 2
      incpu = 0
      depth = sub depth 1
      if ult depth 2
        kind = 0
      end
    end
    if eq tok 3
      plen = call be32 w wi
      wn = add wi 1
      no = call be32 w wn
      dw = add wi 2
      nb = add offstr no
      if eq depth 3
        if ne incpu 0
          isreg = call fdt_is w nb 0x676572 3 1
          if ne isreg 0
            nc = ld64 f 16
            if ult nc 8
              cells = shr plen 2
              v = call fdt_cells w dw cells
              k = add nc 17
              st64 f k v
              nc = add nc 1
              st64 f 16 nc
            end
            incpu = 0
          end
        end
      end
      if eq depth 2
        isreg = call fdt_is w nb 0x676572 3 1
        if eq kind 1
          if ne isreg 0
            ; ranges of two cells for the address and two for the size, as this board writes them
            nr = shr plen 4
            for k 0 nr
              q = shl k 2
              q = add q dw
              base = call fdt_cells w q 2
              q = add q 2
              size = call fdt_cells w q 2
              call mmb_add base size
            end
          end
        end
        if eq kind 3
          if ne isreg 0
            base = call fdt_cells w dw 2
            q = add dw 2
            size = call fdt_cells w q 2
            st64 f 9 base
            st64 f 10 size
          end
        end
        if eq kind 2
          x = call fdt_is w nb 0x73677261746f6f62 8 1
          if ne x 0
            c = static CMD
            n = sub plen 1
            if ugt n 254
              n = 254
            end
            o = shl dw 2
            for i 0 n
              a = add o i
              ch = ld8 w a
              st8 c i ch
            end
            st64 m 2 n
          end
          x = call fdt_is w nb 0x6e692c78756e696c 8 0
          if ne x 0
            nb2 = add nb 8
            y = call fdt_is w nb2 0x6174732d64727469 8 0
            z = call fdt_is w nb2 0x646e652d64727469 8 1
            cells = shr plen 2
            v = call fdt_cells w dw cells
            if ne y 0
              st64 f 11 v
            end
            if ne z 0
              st64 f 12 v
            end
          end
        end
      end
      lw = add plen 3
      lw = shr lw 2
      wi = add dw lw
    end
  end
endfn

fn mb_init !hw
  f = static FDT
  m = static MBS
  c = static CMD
  ca = addr c
  st64 m 5 ca
  dtb = bootarg
  ok = 0
  if ne dtb 0
    h = phys dtb 64
    magic = call be32 h 0
    if eq magic 0xd00dfeed
      ok = 1
      st64 f 0 dtb
      st64 m 0 dtb
      x = call be32 h 1
      st64 f 5 x
      x = call be32 h 2
      st64 f 7 x
      x = call be32 h 3
      st64 f 8 x
      call fdt_walk
    end
  end
  n = ld64 f 13
  if eq n 0
    ; no tree, or one without memory: what QEMU's board has at the least
    call mmb_add 0x40000000 0x8000000
    n = 1
  end
  d = static MMB
  da = addr d
  st64 m 3 da
  n = mul n 24
  st64 m 4 n
  a = ld64 f 11
  e = ld64 f 12
  if ne a 0
    if ugt e a
      mt = static MODT
      st64 mt 0 1
      st64 mt 1 a
      st64 mt 2 e
    end
  end
endfn

; the tree is in memory the frame allocator would otherwise give out: called once, right after pmm_init
fn fdt_reserve !hw
  f = static FDT
  a = ld64 f 0
  if eq a 0
    ret
  end
  n = ld64 f 5
  e = add a n
  e = add e 4095
  e = shr e 12
  a = shr a 12
  call pmm_reserve a e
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
