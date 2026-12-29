/* Self-checking AML for tests/test_aml.py: every method T... gives 0 when the interpreter did what ACPI says, else the
   number of the check that failed. The same file runs under ACPICA's acpiexec, which says whether the checks are right. */
DefinitionBlock ("", "DSDT", 2, "NEOS", "AMLTEST", 1)
{
    Name (GI01, 5)
    Name (GS01, "hello")
    Name (GB01, Buffer (4) { 1, 2, 3, 4 })
    Name (GP01, Package (4) { 10, "two", Buffer () { 3 }, Package () { 7, 8 } })
    Name (CNT, 0)
    Mutex (MTX0, 0)
    Event (EVT0)

    OperationRegion (MEM0, SystemMemory, 0x1000, 0x100)
    Field (MEM0, ByteAcc, NoLock, Preserve)
    {
        MB0, 8, MB1, 8, MW0, 16, MD0, 32,
        Offset (0x10),
        BIT0, 1, BIT1, 1, NIB0, 4, , 2, TEN0, 10, , 6,
        Offset (0x20),
        MQ0, 64, BIG0, 128
    }
    Field (MEM0, DWordAcc, NoLock, WriteAsOnes)
    {
        Offset (0x40), W1A, 4, W1B, 4
    }
    Field (MEM0, WordAcc, NoLock, WriteAsZeros)
    {
        Offset (0x48), W0A, 4, W0B, 4
    }
    OperationRegion (IO0, SystemIO, 0x70, 2)
    Field (IO0, ByteAcc, NoLock, Preserve) { IDX0, 8, DAT0, 8 }
    IndexField (IDX0, DAT0, ByteAcc, NoLock, Preserve)
    {
        Offset (0x10), IX10, 8, IX11, 8, IXW, 16
    }
    OperationRegion (ECR, EmbeddedControl, 0, 0x100)
    Field (ECR, ByteAcc, Lock, Preserve)
    {
        EC00, 8, EC01, 8, ECW2, 16, Offset (0x10), ECS0, 64, ECB1, 1, ECB2, 1
    }

    Method (ADD2, 2) { Return (Arg0 + Arg1) }
    Method (FACT, 1) { If (Arg0 <= 1) { Return (1) } Return (Arg0 * FACT (Arg0 - 1)) }
    Method (SETR, 2) { Arg0 = Arg1 }
    Method (BUMP, 0) { CNT++ }
    Method (NORT, 0) { Local0 = 1 }

    Method (T001) { /* integer arithmetic */
        If (ADD2 (2, 3) != 5) { Return (1) }
        Local0 = 10; Local0 -= 3; If (Local0 != 7) { Return (2) }
        Local0 *= 6; If (Local0 != 42) { Return (3) }
        Divide (Local0, 5, Local1, Local2); If (Local1 != 2) { Return (4) } If (Local2 != 8) { Return (5) }
        If ((Local0 % 5) != 2) { Return (6) }
        If ((1 << 40) != 0x10000000000) { Return (7) }
        If ((0xFF00 >> 8) != 0xFF) { Return (8) }
        If ((0xF0 & 0x3C) != 0x30) { Return (9) }
        If ((0xF0 | 0x0F) != 0xFF) { Return (10) }
        If ((0xF0 ^ 0xFF) != 0x0F) { Return (11) }
        If (~0 != 0xFFFFFFFFFFFFFFFF) { Return (12) }
        If (NAnd (3, 1) != 0xFFFFFFFFFFFFFFFE) { Return (13) }
        If (NOr (3, 4) != 0xFFFFFFFFFFFFFFF8) { Return (14) }
        If (FindSetLeftBit (0x90) != 8) { Return (15) }
        If (FindSetRightBit (0x90) != 5) { Return (16) }
        If (FindSetRightBit (0) != 0) { Return (17) }
        If (Ones != 0xFFFFFFFFFFFFFFFF) { Return (18) }
        If (FACT (10) != 3628800) { Return (19) }
        If ((0 - 1) != Ones) { Return (20) }
        Return (0)
    }
    Method (T002) { /* comparisons and logic */
        If (!(3 < 5)) { Return (1) }
        If (5 < 3) { Return (2) }
        If (!(5 >= 5)) { Return (3) }
        If (!(0xFFFFFFFFFFFFFFFF > 1)) { Return (4) }
        If (!(1 && 2)) { Return (5) }
        If (1 && 0) { Return (6) }
        If (!(0 || 2)) { Return (7) }
        If ("abc" != "abc") { Return (8) }
        If (!("abc" < "abd")) { Return (9) }
        If (!("ab" < "abc")) { Return (10) }
        If (Buffer () { 1, 2 } != Buffer () { 1, 2 }) { Return (11) }
        If ((3 == 3) != Ones) { Return (12) }
        Return (0)
    }
    Method (T003) { /* loops */
        Local0 = 0; Local1 = 0
        While (Local0 < 10) { Local0++; If (Local0 == 3) { Continue } If (Local0 == 8) { Break } Local1 += Local0 }
        If (Local1 != 25) { Return (1) }
        Local0 = 5; Local2 = 0
        While (Local0) { Local0--; Local3 = 3; While (Local3) { Local3--; Local2++ } }
        If (Local2 != 15) { Return (2) }
        Return (0)
    }
    Method (T004) { /* If and Else */
        Local0 = 2
        If (Local0 == 1) { Local1 = 10 } ElseIf (Local0 == 2) { Local1 = 20 } Else { Local1 = 30 }
        If (Local1 != 20) { Return (1) }
        If (Local0 == 2) { If (Local0 == 3) { Local1 = 1 } } Else { Local1 = 2 }
        If (Local1 != 20) { Return (2) }
        Return (0)
    }
    Method (T005) { /* strings and buffers */
        Local0 = Concatenate ("ab", "cd"); If (Local0 != "abcd") { Return (1) }
        If (SizeOf (Local0) != 4) { Return (2) }
        If (SizeOf (GB01) != 4) { Return (3) }
        If (SizeOf (GP01) != 4) { Return (4) }
        Local1 = Concatenate (Buffer () { 1 }, Buffer () { 2, 3 })
        If (SizeOf (Local1) != 3) { Return (5) }
        If (DerefOf (Local1 [2]) != 3) { Return (6) }
        Local2 = Mid ("abcdef", 2, 3); If (Local2 != "cde") { Return (7) }
        Local2 = ToInteger ("0x1F"); If (Local2 != 31) { Return (8) }
        Local2 = ToInteger ("123"); If (Local2 != 123) { Return (9) }
        Local2 = ToBuffer (0x0102030405060708)
        If (SizeOf (Local2) != 8) { Return (10) }
        If (DerefOf (Local2 [0]) != 8) { Return (11) }
        Local3 = ToString (Buffer () { 0x41, 0x42, 0x43, 0, 0x44 }); If (Local3 != "ABC") { Return (12) }
        Local3 = ToString (Buffer () { 0x41, 0x42, 0x43 }, 2); If (Local3 != "AB") { Return (13) }
        Local3 = ToDecimalString (1234); If (Local3 != "1234") { Return (14) }
        Local4 = Buffer (3) { }
        Local4 [1] = 0x55
        If (DerefOf (Local4 [1]) != 0x55) { Return (15) }
        If (DerefOf (Local4 [0]) != 0) { Return (16) }
        Local5 = Concatenate (1, 2)
        If (SizeOf (Local5) != 16) { Return (17) }
        If (ToInteger (Buffer () { 0x34, 0x12 }) != 0x1234) { Return (18) }
        If (ObjectType (Local0) != 2) { Return (19) }
        If (ObjectType (Local1) != 3) { Return (20) }
        If (ObjectType (GP01) != 4) { Return (21) }
        If (ObjectType (GI01) != 1) { Return (22) }
        If (ObjectType (Local7) != 0) { Return (23) }
        If (ObjectType (T005) != 8) { Return (24) }
        If (FromBCD (0x1234) != 1234) { Return (25) }
        If (ToBCD (1234) != 0x1234) { Return (26) }
        Return (0)
    }
    Method (T006) { /* packages */
        If (DerefOf (GP01 [0]) != 10) { Return (1) }
        If (DerefOf (GP01 [1]) != "two") { Return (2) }
        If (DerefOf (DerefOf (GP01 [3]) [1]) != 8) { Return (3) }
        Local0 = Package (3) { 1, 2 }
        Local0 [2] = 99
        If (DerefOf (Local0 [2]) != 99) { Return (4) }
        Local0 [0] = "str"
        If (DerefOf (Local0 [0]) != "str") { Return (5) }
        Local1 = Local0
        Local1 [1] = 77
        If (DerefOf (Local0 [1]) != 2) { Return (6) }
        GP01 [0] = 11
        If (DerefOf (GP01 [0]) != 11) { Return (7) }
        GP01 [0] = 10
        Local2 = 5
        Local3 = Package (Local2) { 1 }
        If (SizeOf (Local3) != 5) { Return (8) }
        If (Match (Package () { 1, 5, 9, 12 }, MEQ, 9, MTR, 0, 0) != 2) { Return (9) }
        If (Match (Package () { 1, 5, 9, 12 }, MGT, 5, MLT, 12, 0) != 2) { Return (10) }
        If (Match (Package () { 1, 5, 9, 12 }, MEQ, 4, MTR, 0, 0) != Ones) { Return (11) }
        Return (0)
    }
    Method (T007) { /* named objects keep what is stored */
        GI01 = 6; If (GI01 != 6) { Return (1) }
        GI01 = 5
        BUMP (); BUMP (); If (CNT != 2) { Return (2) }
        CNT = 0
        GS01 = "bye"; If (GS01 != "bye") { Return (3) }
        GS01 = "a longer string than before"; If (SizeOf (GS01) != 27) { Return (4) }
        GS01 = "hello"
        GB01 [0] = 9; If (DerefOf (GB01 [0]) != 9) { Return (5) }
        GB01 [0] = 1
        Return (0)
    }
    Method (T008) { /* memory fields */
        MB0 = 0x12; MB1 = 0x34
        If (MW0 != 0) { Return (1) }
        MW0 = 0xBEEF
        If (MD0 != 0) { Return (2) }
        MD0 = 0x11223344
        If (MB0 != 0x12) { Return (3) }
        If (MB1 != 0x34) { Return (4) }
        If (MW0 != 0xBEEF) { Return (5) }
        If (MD0 != 0x11223344) { Return (6) }
        NIB0 = 0xF; BIT0 = 0; BIT1 = 1
        If (NIB0 != 0xF) { Return (7) }
        If (BIT1 != 1) { Return (8) }
        If (BIT0 != 0) { Return (9) }
        TEN0 = 0x2AB
        If (TEN0 != 0x2AB) { Return (10) }
        If (NIB0 != 0xF) { Return (11) }
        NIB0 = 5
        If (TEN0 != 0x2AB) { Return (12) }
        If (BIT1 != 1) { Return (13) }
        MQ0 = 0x0102030405060708
        If (MQ0 != 0x0102030405060708) { Return (14) }
        BIG0 = Buffer (16) { 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16 }
        Local0 = BIG0
        If (ObjectType (Local0) != 3) { Return (15) }
        If (SizeOf (Local0) != 16) { Return (16) }
        If (DerefOf (Local0 [15]) != 16) { Return (17) }
        MB0 = 0x1FF /* cut to the field */
        If (MB0 != 0xFF) { Return (18) }
        If (MB1 != 0x34) { Return (19) }
        Return (0)
    }
    Method (T009) { /* update rules */
        W1A = 3
        If (W1A != 3) { Return (1) }
        If (W1B != 0xF) { Return (2) }
        W0B = 0xF
        W0A = 5
        If (W0A != 5) { Return (3) }
        If (W0B != 0) { Return (4) }
        Return (0)
    }
    Method (T010) { /* index fields */
        IX10 = 0xAA
        If (IDX0 != 0x10) { Return (1) }
        If (DAT0 != 0xAA) { Return (2) }
        IXW = 0x1234
        If (IDX0 != 0x13) { Return (3) }
        Return (0)
    }
    Method (T011) { /* buffer fields */
        Local0 = Buffer (8) { }
        CreateByteField (Local0, 0, BF0)
        CreateWordField (Local0, 1, BF1)
        CreateDWordField (Local0, 4, BF2)
        CreateBitField (Local0, 24, BF3)
        CreateField (Local0, 25, 3, BF4)
        BF0 = 0x11; BF1 = 0x2233; BF2 = 0x44556677; BF3 = 1; BF4 = 5
        If (DerefOf (Local0 [0]) != 0x11) { Return (1) }
        If (DerefOf (Local0 [1]) != 0x33) { Return (2) }
        If (DerefOf (Local0 [2]) != 0x22) { Return (3) }
        If (DerefOf (Local0 [3]) != 0x0B) { Return (4) }
        If (BF2 != 0x44556677) { Return (5) }
        If (ToInteger (BF4) != 5) { Return (6) }
        If (ObjectType (BF4) != 14) { Return (8) }
        Local1 = BF4 /* what CreateField makes reads as a buffer, however short */
        If (ObjectType (Local1) != 3) { Return (9) }
        Local1 = BF1
        If (ObjectType (Local1) != 1) { Return (10) }
        Name (LBUF, Buffer (16) { })
        CreateQWordField (LBUF, 8, BQ)
        BQ = 0x8877665544332211
        If (DerefOf (LBUF [15]) != 0x88) { Return (7) }
        Return (0)
    }
    Method (T012) { /* references */
        Local0 = 1
        SETR (RefOf (Local0), 9)
        If (Local0 != 9) { Return (1) }
        Local1 = RefOf (GI01)
        If (DerefOf (Local1) != 5) { Return (2) }
        If (!CondRefOf (GI01, Local2)) { Return (3) }
        If (CondRefOf (NOPE)) { Return (4) }
        If (DerefOf (Local2) != 5) { Return (5) }
        Local3 = Package () { 1, 2, 3 }
        Local4 = Local3 [1]
        If (DerefOf (Local4) != 2) { Return (6) }
        Local4 = 5 /* a local that held a reference is simply overwritten */
        If (DerefOf (Local3 [1]) != 2) { Return (7) }
        Return (0)
    }
    Method (T013) { /* names a method makes for itself go away */
        Name (TMP1, 3)
        TMP1 += 4
        If (TMP1 != 7) { Return (1) }
        Return (0)
    }
    Method (T014) { /* T013 again: its name must be new */
        If (T013 () != 0) { Return (1) }
        If (T013 () != 0) { Return (2) }
        If (CondRefOf (TMP1)) { Return (3) }
        NORT ()
        Return (0)
    }
    Method (T015) { /* embedded controller fields */
        EC00 = 0x5A
        If (EC00 != 0x5A) { Return (1) }
        ECW2 = 0x1234
        If (EC01 != 0) { Return (2) }
        If (ECW2 != 0x1234) { Return (3) }
        ECB2 = 1
        If (ECB1 != 0) { Return (4) }
        If (ECB2 != 1) { Return (5) }
        Return (0)
    }
    Method (T016) { /* mutexes, events, sleeping, the timer, notify: nothing may stop */
        Acquire (MTX0, 0xFFFF)
        Release (MTX0)
        If (Acquire (MTX0, 100)) { Return (1) }
        Release (MTX0)
        Signal (EVT0)
        Reset (EVT0)
        Sleep (5)
        Stall (10)
        Local0 = Timer
        Local1 = Timer
        If (Local1 <= Local0) { Return (2) }
        Notify (\_SB.DEV0, 0x80)
        Debug = "a line for the debug object"
        Return (0)
    }
    Method (T017) { /* what the system says it is */
        If (!\_OSI ("Windows 2015")) { Return (1) }
        If (\_OSI ("Linux")) { Return (2) }
        If (\_REV != 2) { Return (3) }
        Return (0)
    }
    Method (T018) { /* scopes and paths */
        If (\_SB.DEV0.VAL0 != 0x77) { Return (1) }
        If (\_SB.DEV0.GETV () != 0x77) { Return (2) }
        If (\_SB.DEV0.SUB0.UP () != 0x77) { Return (3) }
        If (\_SB.DEV0.SUB0.UP2 () != 5) { Return (4) }
        If (\_SB.DEV0.ALI0 != 0x77) { Return (5) }
        If (\_SB.DEV0.LATE () != 0x99) { Return (6) }
        Return (0)
    }
    Method (T019) { /* copies: a local is its own object */
        Local0 = GB01
        Local0 [0] = 0xEE
        If (DerefOf (GB01 [0]) != 1) { Return (1) }
        Local1 = GI01
        Local1++
        If (GI01 != 5) { Return (2) }
        Local2 = 7
        Local3 = Local2
        Local3++
        If (Local2 != 7) { Return (3) }
        Return (0)
    }
    Method (T020) { /* many rounds: memory must be given back */
        Local0 = 0
        Local1 = 0
        While (Local0 < 20000)
        {
            Local2 = Concatenate ("x", "y")
            Local3 = Buffer (16) { }
            Local1 += SizeOf (Local2)
            Local0++
            T013 ()
        }
        If (Local1 != 40000) { Return (1) }
        Return (0)
    }
    Method (T021) { /* strings as numbers, numbers as strings */
        Local0 = "12" + 1 /* text is read in base 16 where a number is wanted */
        If (Local0 != 0x13) { Return (1) }
        Local1 = Concatenate ("v", 0x1A)
        If (Local1 != "v000000000000001A") { Return (2) }
        Return (0)
    }
    Method (T022, 0, Serialized) { /* a region and fields made inside a method */
        OperationRegion (LREG, SystemMemory, 0x2000, 0x10)
        Field (LREG, AnyAcc, NoLock, Preserve) { LF0, 8, LF1, 24 }
        LF1 = 0xABCDEF
        LF0 = 1
        If (LF1 != 0xABCDEF) { Return (1) }
        Return (0)
    }
    Method (T023) { If (T022 () != 0) { Return (1) } If (T022 () != 0) { Return (2) } Return (0) }
    Method (T024) { /* results of expressions used directly */
        Local0 = DerefOf (\_SB.DEV0.PK () [1])
        If (Local0 != 22) { Return (1) }
        If (\_SB.DEV0.PK2 () != 3) { Return (2) }
        Return (0)
    }

    Scope (\_SB)
    {
        Device (DEV0)
        {
            Name (_HID, EisaId ("PNP0C0A"))
            Name (VAL0, 0x77)
            Alias (VAL0, ALI0)
            Name (INIT, 0)
            Method (_INI) { INIT = 1 }
            Method (GETV) { Return (VAL0) }
            Method (LATE) { Return (LAT0) }
            Method (PK) { Return (Package () { 11, 22, 33 }) }
            Method (PK2) { Local0 = PK () Return (SizeOf (Local0)) }
            Device (SUB0)
            {
                Name (_ADR, 0x00010002)
                Method (UP) { Return (VAL0) }
                Method (UP2) { Return (GI01) }
            }
            Name (LAT0, 0x99)
        }
        Device (DEV1)
        {
            Name (_HID, "ACPI0003")
            Method (_STA) { Return (0) }
            Name (INIT, 0)
            Method (_INI) { INIT = 1 }
        }
    }
}
