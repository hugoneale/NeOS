target user
; test program for kernel/hvcall.p: starts Linux from the files in /home/neo/Linux, shows its console, types one line to it and waits for
; its end. 0 when it all went as it should. Run by kernel/ktesthvl.p (tests/test_twin_linux.py)
static B 256
fn main -> i64 !hw !os
  b = static B
  s = 0
  r = syscall 51 4
  if ne r 1
    ret 1
  end
  ; sizes that are refused
  r = syscall 48 16
  if ne r -22
    ret 2
  end
  r = syscall 48 4096
  if ne r -22
    ret 3
  end
  r = syscall 48 256
  if ne r 0
    ret 4
  end
  ; one guest at a time
  r = syscall 48 256
  if ne r -16
    ret 5
  end
  ; starting takes as long as the files take to read
  loop
    s = syscall 51 0
    if ne s 1
      break
    end
    r = syscall 3 2
  end
  if ne s 2
    if ne s 3
      r = syscall 51 2
      r = add r 20
      ret r
    end
  end
  ; an address that is not this program's: refused, and nothing of the console is lost
  loop
    r = syscall 49 0x100000 64
    if ne r 0
      break
    end
    r = syscall 3 1
  end
  if ne r -14
    ret 6
  end
  ; "echo by-$((6*7))-hand", enter
  st64 b 0 0x2d7962206f686365
  st64 b 1 0x2929372a36282824
  st64 b 2 0x0a646e61682d
  t = slice b 0 22
  r = syscall 50 t
  if ne r 22
    ret 7
  end
  loop
    n = syscall 49 b
    if lt n 0
      ret 8
    end
    if ne n 0
      t = slice b 0 n
      r = syscall 1 1 t
    else
      s = syscall 51 0
      if ne s 2
        break
      end
      r = syscall 3 1
    end
  end
  if ne s 3
    ret 9
  end
  ; it asked for a restart: reason 2
  r = syscall 51 1
  if ne r 2
    ret 10
  end
  r = syscall 51 3
  if eq r 0
    ret 11
  end
  r = syscall 52
  if ne r 0
    ret 12
  end
  for i 0 500
    s = syscall 51 0
    if eq s 0
      ret 0
    end
    r = syscall 3 2
  end
  ret 13
endfn
