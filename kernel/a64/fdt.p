; Flattened device tree (the loader passes its address in x0, the compiler keeps it for `bootarg`): the RAM base and
; size from the memory node's `reg` (two address cells, two size cells, as QEMU virt writes it) and the kernel
; command line from /chosen/bootargs.
static FDT 128
; FDT words: 0 dtb address, 1 ram base, 2 ram size, 3 command line address, 4 command line length, 5 dtb size, 6 ok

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

; do the n (at most 8) bytes at byte offset boff of w spell the packed text p? exact = the next byte must be NUL
; (a property name), otherwise a prefix match is enough (a node name followed by @unit-address)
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

fn fdt_hdr -> i64 !hw
  f = static FDT
  dtb = bootarg
  st64 f 0 dtb
  if eq dtb 0
    ret 0
  end
  h = phys dtb 64
  magic = call be32 h 0
  if ne magic 0xd00dfeed
    ret 0
  end
  x = call be32 h 1
  st64 f 5 x
  x = call be32 h 2
  st64 f 7 x
  x = call be32 h 3
  st64 f 8 x
  ret 1
endfn

fn fdt_init !hw
  ok = call fdt_hdr
  if eq ok 0
    ret
  end
  call fdt_walk
endfn

fn fdt_walk !hw
  f = static FDT
  dtb = ld64 f 0
  total = ld64 f 5
  w = phys dtb total
  offs = ld64 f 7
  offstr = ld64 f 8
  wi = shr offs 2
  depth = 0
  kind = 0
  loop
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
        m = call fdt_is w boff 0x79726f6d656d 6 0
        if ne m 0
          kind = 1
        end
        m = call fdt_is w boff 0x6e65736f6863 6 0
        if ne m 0
          kind = 2
        end
      end
      n = add n 3
      n = shr n 2
      wi = add wi n
    end
    if eq tok 2
      depth = sub depth 1
      if ult depth 2
        kind = 0
      end
    end
    if eq tok 3
      plen = call be32 w wi
      wn = add wi 1
      no = call be32 w wn
      wi = add wi 1
      dw = add wi 1
      wi = add dw 0
      nb = add offstr no
      if eq kind 1
        m = call fdt_is w nb 0x676572 3 1
        if ne m 0
          hi = call be32 w dw
          k = add dw 1
          lo = call be32 w k
          base = shl hi 32
          base = or base lo
          k = add dw 2
          hi = call be32 w k
          k = add dw 3
          lo = call be32 w k
          size = shl hi 32
          size = or size lo
          st64 f 1 base
          st64 f 2 size
        end
      end
      if eq kind 2
        m = call fdt_is w nb 0x73677261746f6f62 8 1
        if ne m 0
          ca = shl dw 2
          ca = add ca dtb
          st64 f 3 ca
          cl = sub plen 1
          st64 f 4 cl
        end
      end
      lw = add plen 3
      lw = shr lw 2
      wi = add wi lw
    end
  end
  st64 f 6 1
endfn

; does the command line contain the n (at most 8) bytes of the packed text p?
fn cmd_has p:i64 n:i64 -> i64 !hw
  ca = call fdt_get 3
  clen = call fdt_get 4
  r = 0
  if ne ca 0
    if ule n clen
      c = phys ca clen
      lim = sub clen n
      lim = add lim 1
      for i 0 lim
        ok = call fdt_is c i p n 0
        if ne ok 0
          r = 1
        end
      end
    end
  end
  ret r
endfn

; print the command line
fn cmd_show !hw
  ca = call fdt_get 3
  clen = call fdt_get 4
  if ne ca 0
    c = phys ca clen
    call kputs c clen
  end
endfn
