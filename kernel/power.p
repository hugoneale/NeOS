; Power off and restart the way the PC's own ACPI tables say. Every PC has its own ports for this: only QEMU's are the same on many VMs.
; Power off writes the sleep type of state S5 and the start bit to the PM1 control register. The type is in the DSDT, a table of byte code;
; the package \_S5_ in it is plain data in every PC, so no byte code is run.

fn a_r8 a:i64 -> i64 !hw
  w = phys a 1
  r = ld8 w 0
  ret r
endfn

; four bytes at a, at any address
fn a_r32 a:i64 -> i64 !hw
  w = phys a 4
  r = 0
  for i 0 4
    b = ld8 w i
    s = shl i 3
    b = shl b s
    r = or r b
  end
  ret r
endfn

fn a_r64 a:i64 -> i64 !hw
  lo = call a_r32 a
  b = add a 4
  hi = call a_r32 b
  hi = shl hi 32
  r = or lo hi
  ret r
endfn

; the field at off in the FADT at fa when the table is long enough, else 0; n is 4 or 8
fn fadt_get fa:i64 off:i64 n:i64 -> i64 !hw
  a = add fa 4
  len = call a_r32 a
  e = add off n
  if ugt e len
    ret 0
  end
  a = add fa off
  if eq n 8
    r = call a_r64 a
    ret r
  end
  r = call a_r32 a
  ret r
endfn

; the sleep types of S5 in the DSDT at da: type for register a, and the one for b in bits 8 up; -1 when it says nothing
fn s5_types da:i64 -> i64 !hw
  a = add da 4
  len = call a_r32 a
  if ult len 48
    ret -1
  end
  if ugt len 0x1000000
    ret -1
  end
  w = phys da len
  lim = sub len 12
  for i 36 lim
    m = 0
    for q 0 5
      j = add i q
      x = ld8 w j
      m = shl m 8
      m = or m x
    end
    if eq m 0x5f53355f12
      ; package: its length takes 1 to 4 bytes, then the number of elements, then the elements
      j = add i 5
      x = ld8 w j
      x = shr x 6
      j = add j x
      j = add j 2
      r = 0
      for k 0 2
        if uge j lim
          ret -1
        end
        x = ld8 w j
        v = x
        j = add j 1
        if eq x 10
          v = ld8 w j
          j = add j 1
        end
        if eq x 11
          v = ld8 w j
          j = add j 2
        end
        v = and v 7
        s = shl k 3
        v = shl v s
        r = or r v
      end
      ret r
    end
  end
  ret -1
endfn

; the PM1 control port: the 64-bit field at xo wins when it names an I/O port, else the old one at off
fn pm1_port fa:i64 off:i64 xo:i64 -> i64 !hw
  a = add xo 4
  p = call fadt_get fa a 8
  if ne p 0
    b = add fa xo
    sp = call a_r8 b
    if eq sp 1
      ret p
    end
  end
  p = call fadt_get fa off 4
  ret p
endfn

fn pm1_go p:i64 typ:i64 !hw
  v = inw p
  v = and v 0xc3ff
  t = shl typ 10
  v = or v t
  outw p v
  v = or v 0x2000
  outw p v
endfn

; does not come back when it worked
fn acpi_off !hw
  fa = call acpi_table 0x50434146
  if eq fa 0
    ret
  end
  da = call fadt_get fa 140 8
  if eq da 0
    da = call fadt_get fa 40 4
  end
  if eq da 0
    ret
  end
  t = call s5_types da
  if lt t 0
    ret
  end
  ta = and t 7
  tb = shr t 8
  fl = call fadt_get fa 112 4
  hr = and fl 0x100000
  if ne hr 0
    ; a PC without the old registers
    p = call fadt_get fa 248 8
    b = add fa 244
    sp = call a_r8 b
    if ne p 0
      v = shl ta 2
      v = or v 0x20
      call gas_put sp p v
    end
  else
    pa = call pm1_port fa 64 172
    pb = call pm1_port fa 68 184
    if eq pa 0
      ret
    end
    ; the firmware may still own these registers: ask for them
    v = inw pa
    v = and v 1
    if eq v 0
      sm = call fadt_get fa 48 4
      b = add fa 52
      en = call a_r8 b
      if ne sm 0
        if ne en 0
          outb sm en
          t0 = rdtsc
          loop
            v = inw pa
            v = and v 1
            if ne v 0
              break
            end
            late = call waited t0 8
            if ne late 0
              break
            end
          end
        end
      end
    end
    cli
    if ne pb 0
      call pm1_go pb tb
    end
    call pm1_go pa ta
  end
  t0 = rdtsc
  loop
    late = call waited t0 4
    if ne late 0
      break
    end
  end
endfn

; one byte to a register of space sp: 0 memory, 1 I/O port
fn gas_put sp:i64 a:i64 v:i64 !hw
  if eq sp 1
    outb a v
  end
  if eq sp 0
    m = call mmio_map a 4096
    if ne m 0
      w = phys m 1
      st8 w 0 v
    end
  end
endfn

; does not come back when it worked
fn acpi_reset !hw
  fa = call acpi_table 0x50434146
  if eq fa 0
    ret
  end
  fl = call fadt_get fa 112 4
  fl = and fl 0x400
  if eq fl 0
    ret
  end
  p = call fadt_get fa 120 8
  if eq p 0
    ret
  end
  b = add fa 116
  sp = call a_r8 b
  b = add fa 128
  v = call a_r8 b
  cli
  call gas_put sp p v
  call power_wait
endfn

; about half a second at most: the machine should be gone by now
fn power_wait !hw
  t0 = rdtsc
  loop
    late = call waited t0 1
    if ne late 0
      break
    end
  end
endfn

fn pc_reset !hw
  call acpi_reset
  outb 0x64 0xfe
  call power_wait
  ; a PC without a keyboard controller
  outb 0xcf9 2
  outb 0xcf9 6
endfn
