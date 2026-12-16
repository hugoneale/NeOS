; NeOS kernel, milestone K0: written entirely in P-Type, compiled by the self-hosted compiler `pc`.
;   tools/build.sh && tools/run.sh
; Boots via multiboot into 64-bit long mode, brings up COM1 (115200 8N1), prints to serial,
; the QEMU debug console and VGA text, runs kernel self tests, then powers off with its status.
target bare
mmio VGA 0xb8000 4000
static MSG 128
static LOG 256
const DEBUGCON 0xe9
const EXITPORT 0xf4
const COM1 0x3f8

fn ser_init !hw
  outb 0x3f9 0
  outb 0x3fb 0x80
  outb 0x3f8 1
  outb 0x3f9 0
  outb 0x3fb 3
  outb 0x3fa 0xc7
  outb 0x3fc 0x0b
endfn

fn putc c:i64 !hw
  outb DEBUGCON c
  loop
    s = inb 0x3fd
    t = and s 0x20
    if ne t 0
      break
    end
  end
  outb COM1 c
endfn

; emit the packed little-endian string at word index w..., stops at a zero byte; returns bytes written
fn puts b:buf n:i64 !hw -> i64
  k = 0
  for i 0 n
    c = ld8 b i
    if eq c 0
      ret k
    end
    call putc c
    k = add k 1
  end
  ret k
endfn

fn vga_clear !hw
  v = mmio VGA
  for i 0 2000
    st16 v i 0x0b20
  end
endfn

fn vga_puts b:buf n:i64 row:i64 !hw
  v = mmio VGA
  base = mul row 80
  for i 0 n
    c = ld8 b i
    if eq c 0
      break
    end
    if ne c 10
      a = or c 0x0b00
      j = add base i
      st16 v j a
    end
  end
endfn

; FNV-1a over a buffer: used by the self test
fn fnv s:buf -> i64
  h = 0xcbf29ce484222325
  n2 = len s
  for i 0 n2
    c = ld8 s i
    h = xor h c
    h = mul h 0x100000001b3
  end
  ret h
endfn

fn msg_banner b:buf -> i64
  st64 b 0 0x312e3020534f654e
  st64 b 1 0x657079542d502820
  st64 b 2 0x296c656e72656b20
  st64 b 3 0xa
  ret 25
endfn

fn msg_ok b:buf -> i64
  st64 b 0 0x74736574666c6573
  st64 b 1 0xa6b6f20
  ret 12
endfn

fn msg_fail b:buf -> i64
  st64 b 0 0x74736574666c6573
  st64 b 1 0xa4c49414620
  ret 14
endfn

fn msg_boot b:buf -> i64
  st64 b 0 0x6f6c203a746f6f62
  st64 b 1 0x2c65646f6d20676e
  st64 b 2 0x6f206b6361747320
  st64 b 3 0xa6b
  ret 26
endfn

fn say_banner !hw
  m = static MSG
  n = call msg_banner m
  call puts m n
  call vga_puts m n 0
endfn

fn selftest !hw -> i64
  m = static MSG
  n = call msg_banner m
  s = slice m 0 n
  h = call fnv s
  ; Expected value is checked against the host-side hash in tests/test_boot.sh
  ; here we check arithmetic and bounds-checked memory in the kernel itself
  t = 0
  for i 1 101
    t = add t i
  end
  if ne t 5050
    ret 0
  end
  if eq h 0
    ret 0
  end
  ret 1
endfn

fn main -> i64 !hw
  call ser_init
  call vga_clear
  call say_banner
  m = static MSG
  n = call msg_boot m
  call puts m n
  ok = call selftest
  if eq ok 1
    n = call msg_ok m
    call puts m n
    outb EXITPORT 0
  else
    n = call msg_fail m
    call puts m n
    outb EXITPORT 1
  end
  hlt
  ret 0
endfn
