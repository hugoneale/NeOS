/* A laptop's trackpad and touch screen for the virtual machine, as real laptops describe theirs: tests/test_laptop.py hands this table to
   a QEMU that has the hardware (tests/qemu-i2chid). The trackpad hangs on a controller named the way AMD's are, behind a power
   resource; the touch screen on a PCI one, the way Intel's are. The lid is there because only a laptop's firmware is started. */
DefinitionBlock ("", "SSDT", 2, "NEOS", "TESTI2C", 1)
{
    Scope (\_SB)
    {
        Device (LID0) { Name (_HID, EisaId ("PNP0C0D")) Method (_LID) { Return (1) } }
        Name (PWON, 0)
        PowerResource (PTPD, 0, 0)
        {
            Method (_STA) { Return (PWON) }
            Method (_ON) { PWON = 1 }
            Method (_OFF) { PWON = 0 }
        }
        Device (I2CD)
        {
            Name (_HID, "AMDI0010")
            Name (_UID, 3)
            Name (_CRS, ResourceTemplate () { IRQ (Edge, ActiveHigh, Exclusive) {6} Memory32Fixed (ReadWrite, 0xFEDC5000, 0x1000) })
            Device (TPD0)
            {
                Name (_HID, "SYNA32AA")
                Name (_CID, "PNP0C50")
                Name (_PR0, Package () { PTPD })
                Method (_STA) { Return (0x0F) }
                Name (RBUF, ResourceTemplate ()
                {
                    I2cSerialBusV2 (0x2C, ControllerInitiated, 400000, AddressingMode7Bit, "\\_SB.I2CD")
                    GpioInt (Level, ActiveLow, ExclusiveAndWake, PullUp, 0, "\\_SB.GPIO") {9}
                })
                Method (_CRS) { Return (RBUF) }
                Method (_DSM, 4)
                {
                    If (Arg0 == ToUUID ("3cdff6f7-4267-4555-ad05-b30a3d8938de"))
                    {
                        If (Arg2 == 0) { Return (Buffer () { 3 }) }
                        /* a pad that was not switched on does not say where its description is */
                        If ((Arg2 == 1) && PWON) { Return (0x20) }
                    }
                    Return (Buffer () { 0 })
                }
            }
        }
        Device (GPIO) { Name (_HID, "AMDI0030") }
    }
    External (\_SB.PCI0, DeviceObj)
    Scope (\_SB.PCI0)
    {
        /* the keys for the screen's light: the embedded controller raises an event, its method tells the screen */
        Device (GFX0) { Name (_ADR, 0x00080000) Device (LCD) { Name (_ADR, 0x0110) } }
        Device (EC0)
        {
            Name (_HID, EisaId ("PNP0C09"))
            Name (_CRS, ResourceTemplate () { IO (Decode16, 0x62, 0x62, 0, 1) IO (Decode16, 0x66, 0x66, 0, 1) })
            Method (_Q10) { Notify (\_SB.PCI0.GFX0.LCD, 0x87) }
            Method (_Q11) { Notify (\_SB.PCI0.GFX0.LCD, 0x86) }
        }
        Device (I2C1)
        {
            Name (_ADR, 0x000D0000)
            Device (TPL0)
            {
                Name (_HID, "ELAN2514")
                Name (_CID, "ACPI0C50")
                Name (_CRS, ResourceTemplate () { I2cSerialBusV2 (0x10, ControllerInitiated, 400000, AddressingMode7Bit, "\\_SB.PCI0.I2C1") })
                Method (_DSM, 4) { If (Arg2 == 1) { Return (1) } Return (Buffer () { 3 }) }
            }
        }
    }
}
