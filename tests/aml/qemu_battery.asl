/* A battery, a mains adapter and a lid for the virtual machine, which has none: tests/test_battery.py hands this table to QEMU
   (-acpitable) and plays the embedded controller over the second serial port. A byte below 0x80 is the charge in percent;
   a byte from 0x80 up carries the state: 1 discharging, 2 charging, 4 critical, 8 on mains, 0x10 battery in, 0x20 lid closed. */
DefinitionBlock ("", "SSDT", 2, "NEOS", "TESTBAT", 1)
{
    Scope (\_SB)
    {
        OperationRegion (UART, SystemIO, 0x2F8, 8)
        Field (UART, ByteAcc, NoLock, Preserve) { RBR, 8, IER, 8, IIR, 8, LCR, 8, MCR, 8, LSR, 8 }
        Name (BPCT, 100)
        Name (BFLG, 0x18)
        Name (POLL, 0)
        Method (PUMP, 0, Serialized)
        {
            /* QEMU hands the port one byte at a time, the next one a moment after the last was read: a state and its
               percentage come as two bytes, and a reading between them would mix the new state with the old charge.
               So after a byte the next one is waited for, for 5 ms at most */
            Local0 = 0
            Local3 = 0
            While (Local0 < 64)
            {
                Local2 = 0
                While (!(LSR & 1) && (Local2 < Local3)) { Stall (100) Local2++ }
                If (!(LSR & 1)) { Break }
                Local3 = 50
                Local1 = RBR
                If (Local1 & 0x80) { BFLG = (Local1 & 0x7F) } Else { BPCT = Local1 }
                Local0++
            }
        }
        Device (BAT0)
        {
            Name (_HID, EisaId ("PNP0C0A"))
            Name (_UID, 1)
            Method (_INI) { LCR = 3 MCR = 3 }
            Method (_STA) { PUMP () If (BFLG & 0x10) { Return (0x1F) } Return (0x0F) }
            Method (_BIF)
            {
                Return (Package (13) { 0, 50000, 48000, 1, 11400, 4800, 2400, 480, 480, "NEOS-TEST", "0001", "LION", "NeOS" })
            }
            Name (PBST, Package (4) { 0, 0, 0, 11100 })
            Method (_BST)
            {
                PUMP ()
                POLL++
                PBST [0] = (BFLG & 7)
                If (BFLG & 3) { PBST [1] = 12000 } Else { PBST [1] = 0 }
                PBST [2] = (BPCT * 480)
                Return (PBST)
            }
        }
        Device (ADP1)
        {
            Name (_HID, "ACPI0003")
            Method (_PSR) { PUMP () Return (((BFLG >> 3) & 1)) }
        }
        Device (LID0)
        {
            Name (_HID, EisaId ("PNP0C0D"))
            Method (_LID) { PUMP () If (BFLG & 0x20) { Return (0) } Return (1) }
        }
    }
}
