# box/win_math.s: the mathematics of the C library, for programs in the sealed box. These run inside the box, as the program's own code:
# they need nothing from the host, so no question is asked and a call costs what it costs on Windows. tools/genmath.py turns this file
# into box/win_math.p; tests/test_winmath.py holds every function against the C library of the machine that runs it.
# Windows' way of calling: numbers with a point in xmm0 and xmm1, a second whole number or address in rdx, the answer in xmm0 or rax.
# The work is done in the 80-bit registers and rounded once at the end. Programs keep those registers at 53 bits, so each function
# sets 64 and puts back what it found.
.intel_syntax noprefix
.text
.macro IN
    sub rsp, 40
    fnstcw [rsp+32]
    mov word ptr [rsp+34], 0x37f
    fldcw [rsp+34]
    movsd [rsp], xmm0
    fld qword ptr [rsp]
.endm
.macro IN2          # the second number is on top
    IN
    movsd [rsp+8], xmm1
    fld qword ptr [rsp+8]
.endm
.macro CTL v        # another way of rounding
    mov word ptr [rsp+34], \v
    fldcw [rsp+34]
.endm
out:
    fstp qword ptr [rsp]
    movsd xmm0, [rsp]
    fldcw [rsp+32]
    add rsp, 40
    ret
.macro OUT
    jmp out
.endm
.macro ABOVE c, to  # to `to` when the size of the number on top is c or more. No number at all counts as not above
    fld st(0)
    fabs
    fld tbyte ptr [rip+\c]
    fcomip st, st(1)
    fstp st(0)
    jp 77f
    jbe \to
77:
.endm
.macro NAN to
    fucomi st, st(0)
    jp \to
.endm

# ---- turns: the number on top less the nearest multiple n of a quarter turn; eax: n
reduce:
    xor eax, eax
    ABOVE c_big, 5f
    ABOVE c_pi4, 1f
    ret
5:  # beyond 2^31 no table of pi is kept: the rest is as exact as a pi of 64 bits lets it be
    fld tbyte ptr [rip+c_2pi]
    fxch
6:  fprem1
    fnstsw ax
    test ah, 4
    jnz 6b
    fstp st(1)
1:  fld tbyte ptr [rip+c_2opi]
    fmul st, st(1)
    frndint
    fld st(0)
    fistp qword ptr [rsp+16+8]
    mov eax, [rsp+16+8]
    fld tbyte ptr [rip+c_p1]
    fmul st, st(1)
    fsubp st(2), st
    fld tbyte ptr [rip+c_p2]
    fmul st, st(1)
    fsubp st(2), st
    fld tbyte ptr [rip+c_p3]
    fmulp st(1), st
    fsubp st(1), st
    ret
f_cos:
    IN
    call reduce
    inc eax
    jmp 1f
f_sin:
    IN
    call reduce
1:  test al, 1
    jz 2f
    fcos
    jmp 3f
2:  fsin
3:  test al, 2
    jz 4f
    fchs
4:  OUT
f_tan:
    IN
    call reduce
    fsincos
    test al, 1
    jz 1f
    fxch
    fchs
1:  fdivp st(1), st
    OUT
f_asin:
    IN
    call root
    fpatan
    OUT
f_acos:
    IN
    call root
    fxch
    fpatan
    OUT
root:               # the root of 1 - x x, on top of x
    fld1
    fsub st, st(1)
    fld1
    fadd st, st(2)
    fmulp st(1), st
    fsqrt
    ret
f_atan:
    IN
    fld1
    fpatan
    OUT
f_atan2:
    IN2
    fpatan
    OUT

# ---- powers and logarithms
split:              # x -> t, n: x = (n + t) ln 2, t at most a half
    fldl2e
    fmul st, st(1)
    frndint
    fld tbyte ptr [rip+c_l1]
    fmul st, st(1)
    fsubp st(2), st
    fld tbyte ptr [rip+c_l2]
    fmul st, st(1)
    fsubp st(2), st
    fxch
    fldl2e
    fmulp st(1), st
    ret
eto:                # e to the number on top
    call split
two:                # t, n -> 2 to the n + t
    f2xm1
    fld1
    faddp st(1), st
    fscale
    fstp st(1)
    ret
etom1:              # the same less 1, exact also where that is close to nothing
    call split
    f2xm1
    fscale
    fxch
    fld1
    fscale
    fstp st(1)
    fld1
    fsubp st(1), st
    faddp st(1), st
    ret
f_exp:
    IN
    ABOVE c_11000, m_far
    NAN 1f
    call eto
1:  OUT
m_far:                # so large that the answer is nothing or without end
    ftst
    fnstsw ax
    fstp st(0)
    test ah, 1
    jz 1f
    fldz
    OUT
1:  fld tbyte ptr [rip+c_inf]
    OUT
f_expm1:
    IN
    ABOVE c_11000, 2f
    NAN 1f
    ABOVE c_tiny, 3f
1:  OUT
3:  call etom1
    OUT
2:  ftst
    fnstsw ax
    test ah, 1
    jz m_far
    fstp st(0)
    fld1
    fchs
    OUT
f_log:
    IN
    fldln2
    jmp 1f
f_log10:
    IN
    fldlg2
    jmp 1f
f_log2:
    IN
    fld1
1:  fxch
    fyl2x
    OUT
lp1:                # the logarithm of 1 + the number on top
    ABOVE c_029, 1f
    fldln2
    fxch
    fyl2xp1
    ret
1:  fld1
    faddp st(1), st
    fldln2
    fxch
    fyl2x
    ret
f_log1p:
    IN
    call lp1
    OUT

whole:              # is the number whose bits are in rcx whole? dl: 0 no, 1 odd, 2 even
    mov rdx, rcx
    shr rdx, 52
    and edx, 0x7ff
    sub edx, 1023
    jl 1f
    cmp edx, 52
    jg 2f
    mov r8, rcx
    mov ecx, 52
    sub ecx, edx
    mov r9, 1
    shl r9, 52
    or r8, r9
    mov r9, r8
    shr r8, cl
    mov r10, r8
    shl r10, cl
    shl r9, 11
    shl r10, 11
    cmp r9, r10
    jne 1f
    mov edx, 2
    test r8b, 1
    jz 3f
    mov edx, 1
3:  ret
1:  xor edx, edx
    ret
2:  mov edx, 2
    ret
f_exp2:
    movapd xmm1, xmm0
    mov eax, 0x40000000
    shl rax, 32
    movq xmm0, rax
f_pow:
    movq rax, xmm0
    movq rcx, xmm1
    mov r11d, 0x3ff00000
    shl r11, 32         # 1
    mov r8, rcx
    add r8, r8
    jz 1f               # to the 0: 1
    cmp rax, r11
    je 1f
    ucomisd xmm0, xmm1
    jp 2f
    movabs r9, 0xffe0000000000000
    mov r10, rax
    add r10, r10        # x without its sign
    cmp r8, r9
    je 3f               # to the infinite
    call whole
    movabs r9, 0xffe0000000000000
    mov r10, rax
    add r10, r10
    test r10, r10
    jz 4f
    cmp r10, r9
    je 4f
    test rax, rax
    jns 5f
    test dl, dl
    jnz 5f
    xorpd xmm0, xmm0    # a root of what is below 0
    divsd xmm0, xmm0
    ret
1:  movq xmm0, r11
    ret
2:  addsd xmm0, xmm1
    ret
3:  add r11, r11
    cmp r10, r11
    jne 6f
    shr r11, 1
    jmp 1b
6:  seta al             # larger than 1 to the endless, or smaller to the endless below 0
    movq rcx, xmm1
    shr rcx, 63
    xor al, cl
    xor edx, edx
    jmp 7f
4:  test r10, r10       # 0 or the endless itself
    setnz al
    movq rcx, xmm1
    shr rcx, 63
    xor al, cl
    movq rcx, xmm0
    shr rcx, 63
    and edx, 1
    and edx, ecx
7:  shr r9, 1
    test al, al
    jnz 8f
    xor r9d, r9d
8:  shl rdx, 63
    or r9, rdx
    movq xmm0, r9
    ret
5:  shr rax, 63
    and edx, eax        # the answer is below 0
    IN2
    fxch
    fabs
    fyl2x
    fld st(0)
    frndint
    fsub st(1), st
    fxch
    call two
    test dl, dl
    jz 9f
    fchs
9:  OUT
f_cbrt:
    movq rax, xmm0
    add rax, rax
    jz 1f
    movabs rcx, 0xffe0000000000000
    cmp rax, rcx
    jae 1f
    IN
    fabs
    fld1
    fxch
    fyl2x
    fld tbyte ptr [rip+c_3]
    fdivp st(1), st
    fld st(0)
    frndint
    fsub st(1), st
    fxch
    call two
sign:               # with the sign of what came in
    test byte ptr [rsp+7], 0x80
    jz 2f
    fchs
2:  OUT
1:  ret

f_sinh:
    IN
    ABOVE c_11000, 2f
    NAN 1f
    ABOVE c_tiny, 3f
1:  OUT
2:  fmul qword ptr [rip+c_huge]
    OUT
3:  fabs
    call etom1
    fld st(0)
    fld1
    fadd st, st(1)
    fdivp st(1), st
    faddp st(1), st
    fmul dword ptr [rip+c_half]
    jmp sign
f_cosh:
    IN
    fabs
    ABOVE c_11000, 2b
    NAN 1b
    call eto
    fld1
    fdiv st, st(1)
    faddp st(1), st
    fmul dword ptr [rip+c_half]
    OUT
f_tanh:
    IN
    ABOVE c_22, 2f
    NAN 1b
    ABOVE c_tiny, 3f
    OUT
2:  fstp st(0)
    fld1
    jmp sign
3:  fabs
    fadd st, st(0)
    call etom1
    fld1
    fadd st, st(0)
    fadd st, st(1)
    fdivp st(1), st
    jmp sign
f_asinh:
    IN
    ABOVE c_1e300, 2f
    NAN 1b
    ABOVE c_tiny, 3f
    OUT
2:  fabs                # so large that 1 makes no difference; the endless stays
    fadd st, st(0)
    fldln2
    fxch
    fyl2x
    jmp sign
3:  fabs                # log(1 + x + x x / (1 + root(1 + x x)))
    fld st(0)
    fmul st, st(0)
    fld1
    fadd st, st(1)
    fsqrt
    fld1
    faddp st(1), st
    fdivp st(1), st
    faddp st(1), st
    call lp1
    jmp sign
f_acosh:
    IN
    fld1
    fcomip st, st(1)    # below 1 there is none
    jbe 1f
    fldz
    fdiv st, st(0)
    fmulp st(1), st
    OUT
1:  fld1
    fsubp st(1), st     # t = x - 1: log(1 + t + root(t (t + 2)))
    fld1
    fadd st, st(0)
    fadd st, st(1)
    fmul st, st(1)
    fsqrt
    faddp st(1), st
    call lp1
    OUT
f_atanh:
    IN
    fabs
    fld1
    fsub st, st(1)
    fxch
    fadd st, st(0)
    fdivrp st(1), st
    call lp1
    fmul dword ptr [rip+c_half]
    jmp sign

# ---- roots, rests and rounding
f_sqrt:
    sqrtsd xmm0, xmm0
    ret
f_sqrtf:
    sqrtss xmm0, xmm0
    ret
f_fabs:
    movq rax, xmm0
    btr rax, 63
    movq xmm0, rax
    ret
f_fabsf:
    movd eax, xmm0
    btr eax, 31
    movd xmm0, eax
    ret
f_hypot:
    IN2
    fmul st, st(0)
    fxch
    fmul st, st(0)
    faddp st(1), st
    fsqrt
    OUT
f_fmod:
    IN2
    fxch
1:  fprem
    fnstsw ax
    test ah, 4
    jnz 1b
    fstp st(1)
    OUT
f_floor:
    IN
    CTL 0x77f
    jmp 1f
f_ceil:
    IN
    CTL 0xb7f
    jmp 1f
f_trunc:
    IN
    CTL 0xf7f
    jmp 1f
f_rint:
    IN
1:  frndint
    OUT
f_round:
    IN
    CTL 0xf7f
    fabs
    fadd dword ptr [rip+c_half]
    frndint
    jmp sign
f_modf:
    IN
    CTL 0xf7f
    fld st(0)
    frndint
    fst qword ptr [rdx]
    ABOVE c_1e300, 1f   # the endless has no rest
    fsubp st(1), st
    fabs
    jmp sign
1:  fstp st(0)
    fstp st(0)
    fldz
    jmp sign
f_frexp:
    movq rax, xmm0
    xor r8d, r8d
    mov r9, rax
    add r9, r9
    jz 1f
    shr r9, 53
    cmp r9d, 0x7ff
    je 1f
    test r9d, r9d
    jnz 2f
    mov r8d, 0x43500000 # too small for a full number: times 2 to the 54th first
    shl r8, 32
    movq xmm1, r8
    mulsd xmm0, xmm1
    movq rax, xmm0
    mov r9, rax
    add r9, r9
    shr r9, 53
    mov r8d, -54
2:  lea r8d, [r8+r9-1022]
    movabs r9, 0x800fffffffffffff
    and rax, r9
    mov r9d, 0x3fe00000
    shl r9, 32
    or rax, r9
    movq xmm0, rax
1:  mov [rdx], r8d
    ret
f_ldexp:
    IN
    mov [rsp+8], edx
    fild dword ptr [rsp+8]
    fxch
    fscale
    fstp st(1)
    OUT
f_copysign:
    movq rax, xmm0
    movq rcx, xmm1
    btr rax, 63
    shr rcx, 63
    shl rcx, 63
    or rax, rcx
    movq xmm0, rax
    ret
f_chgsign:
    movq rax, xmm0
    btc rax, 63
    movq xmm0, rax
    ret
f_fmin:
    ucomisd xmm1, xmm1
    jp 1f
    ucomisd xmm0, xmm0
    jp 2f
    minsd xmm0, xmm1
1:  ret
2:  movapd xmm0, xmm1
    ret
f_fmax:
    ucomisd xmm1, xmm1
    jp 1b
    ucomisd xmm0, xmm0
    jp 2b
    maxsd xmm0, xmm1
    ret
f_llrint:
    cvtsd2si rax, xmm0
    ret
f_lrint:
    cvtsd2si eax, xmm0
    ret
f_llround:
    sub rsp, 40
    call f_round
    add rsp, 40
    jmp f_llrint

# ---- what kind of number it is, and whole numbers
f_isnan:
    xor eax, eax
    ucomisd xmm0, xmm0
    setp al
    ret
f_finite:
    movq rax, xmm0
    shr rax, 52
    and eax, 0x7ff
    sub eax, 0x7ff
    shr eax, 31
    ret
f_fpclass:          # 2 none, 4 -endless, 8 below 0, 0x10 below 0 and very small, 0x20 -0, 0x40 0, 0x80, 0x100, 0x200 the same above 0
    movq rcx, xmm0
    mov rdx, rcx
    add rdx, rdx
    mov eax, 0x20
    jz 1f
    mov eax, 0x10
    shr rdx, 53
    jz 1f
    mov eax, 8
    cmp edx, 0x7ff
    jne 1f
    mov eax, 2
    ucomisd xmm0, xmm0
    jp 2f
    mov eax, 4
1:  test rcx, rcx
    js 2f
    bsf ecx, eax
    neg ecx
    add ecx, 11
    mov eax, 1
    shl eax, cl
2:  ret
f_clearfp:
    xor eax, eax
f_fpreset:
    ret
f_controlfp:
    mov eax, 0x9001f
    ret
f_labs:
    mov eax, ecx
    neg eax
    cmovs eax, ecx
    ret
f_llabs:
    mov rax, rcx
    neg rax
    cmovs rax, rcx
    ret

# ---- the same for short numbers
f_modff:
    cvtss2sd xmm0, xmm0
    sub rsp, 40
    mov r8, rdx
    lea rdx, [rsp+32]
    call f_modf
    cvtsd2ss xmm1, [rsp+32]
    movss [r8], xmm1
    jmp 1f
f_ldexpf:
    cvtss2sd xmm0, xmm0
    sub rsp, 40
    call f_ldexp
1:  add rsp, 40
    cvtsd2ss xmm0, xmm0
    ret
.macro SHORT n
f_\n\()f:
    lea rax, [rip+f_\n]
    jmp short1
.endm
.macro SHORT2 n
f_\n\()f:
    lea rax, [rip+f_\n]
    cvtss2sd xmm1, xmm1
    jmp short1
.endm
short1:
    cvtss2sd xmm0, xmm0
    sub rsp, 40
    call rax
    jmp 1b
SHORT sin
SHORT cos
SHORT tan
SHORT asin
SHORT acos
SHORT atan
SHORT exp
SHORT log
SHORT log10
SHORT log2
SHORT sinh
SHORT cosh
SHORT tanh
SHORT floor
SHORT ceil
SHORT trunc
SHORT round
SHORT rint
SHORT cbrt
SHORT exp2
SHORT expm1
SHORT log1p
SHORT2 atan2
SHORT2 pow
SHORT2 fmod
SHORT2 hypot

.balign 8
c_huge: .quad 0x7fefffffffffffff
c_half: .long 0x3f000000
c_p1: .quad 0xc90fdaa200000000
    .short 0x3fff      # a quarter turn in three parts: 33 bits, 33 bits, the rest
c_p2: .quad 0x85a308d300000000
    .short 0x3fdd
c_p3: .quad 0x98cc51701b839a25
    .short 0x3fba
c_2opi: .quad 0xa2f9836e4e44152a
    .short 0x3ffe      # 2 / pi
c_2pi: .quad 0xc90fdaa22168c235
    .short 0x4001      # 2 pi
c_pi4: .quad 0xc7ae147ae147ae14
    .short 0x3ffe      # below it a turn needs no reducing
c_big: .quad 0x8000000000000000
    .short 0x401e
c_l1: .quad 0xb17217f7d1cf0000
    .short 0x3ffe      # ln 2 in two parts
c_l2: .quad 0xf35793c7673007e6
    .short 0x3fcd
c_11000: .quad 0xabe0000000000000
    .short 0x400c
c_22: .quad 0xb000000000000000
    .short 0x4003
c_tiny: .quad 0x8000000000000000
    .short 0x3fd7
c_029: .quad 0x947ae147ae147ae1
    .short 0x3ffd
c_3: .quad 0xc000000000000000
    .short 0x4000
c_1e300: .quad 0xbf21e44003acdd2d
    .short 0x43e3
c_inf: .quad 0x8000000000000000
    .short 0x7fff
