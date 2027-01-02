; svc/say.p: a line on the console from a service that learns: letters are gathered and sent with the line's end. The words themselves are
; functions made by svc/gen_text.py (build/smarttext.p).
static SAYL 256
static SAYC 16
static SAYM 32

fn putc c:i64
  b = static SAYL
  s = static SAYC
  n = ld64 s 0
  if ult n 250
    st8 b n c
    n = add n 1
    st64 s 0 n
  end
endfn

; up to eight letters in a word, the first one lowest
fn putw w:i64
  x = w
  loop
    c = and x 255
    if eq c 0
      break
    end
    call putc c
    x = shr x 8
  end
endfn

fn knl
  b = static SAYL
  s = static SAYC
  call putc 10
  n = ld64 s 0
  t = slice b 0 n
  r = syscall 1 1 t
  st64 s 0 0
endfn

fn kdec v:i64
  b = static SAYM
  n = 0
  x = v
  loop
    q = urem x 10
    x = udiv x 10
    c = add q 48
    st8 b n c
    n = add n 1
    if eq x 0
      break
    end
  end
  loop
    if eq n 0
      break
    end
    n = sub n 1
    c = ld8 b n
    call putc c
  end
endfn
