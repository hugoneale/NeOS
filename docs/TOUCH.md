# Trackpads, touch screens and the keys of a laptop

A laptop's own trackpad and touch screen do not hang on USB. They sit on an I2C bus, and only the firmware's ACPI tables say that
they are there, on which bus and under which address. This page is about finding them, talking to them and what the fingers mean,
and about the keys with pictures on them.

Written from the public specifications (HID over I2C 1.0, the HID usage tables, ACPI 6, the DesignWare I2C controller's registers as
FreeBSD's BSD-licensed `ig4` driver documents them). No code of Linux is in it.

## Map of the code

| File | What |
|---|---|
| `kernel/i2cdev.p`, `i2crow.p` | goes through the ACPI tables for devices that are `PNP0C50`: bus controller, address, speed, where the descriptor is; switches them on |
| `kernel/i2chid.p` | the bus controller (AMD's and Intel's are the same design) and the HID-over-I2C protocol, polled |
| `kernel/touch.p` | what the reports of a digitizer mean, and what the fingers ask for |
| `svc/touch.p` | the service: a ring 3 program that gets the registers of those bus controllers and the right to move the pointer, nothing else |
| `kernel/hotkey.p`, `ec_events` in `kernel/acpi.p` | brighter and darker, which the firmware keeps to itself |
| `shell/fkeys.p` | what F1 to F12 and the keys for sound and light do in the desktop |

The service is the module `touch` and is loaded only when the tables name such a device. It ends and starts again like the others
([SERVICES.md](SERVICES.md)).

## What fingers do

- **Trackpad:** one finger moves; a tap or a press clicks; two fingers tapping, or a press in the lower right corner, is the right
  button; three fingers the middle one. Tap, then touch and move, drags. Two fingers scroll. A palm is ignored.
- **Touch screen:** touching clicks where the finger is; holding still for 0.7 seconds is the right button; two fingers scroll.
- **Pen:** hovering moves, touching clicks, the side button is the right one.

## Keys

| Key | What |
|---|---|
| F1 | Getting started |
| F2 | rename, in Files |
| F3 | find, in Files, the Browser and the Editor |
| F5 | load again, in the Browser |
| F6 | round the controls |
| F11 | the window fills the screen, and back |
| Alt+F4 | closes the window |
| Louder, quieter, silence | the volume, shown while it changes |
| Play, next, previous, stop | the music player |
| Brighter, darker | the picture's brightness. NeOS tints the picture; it does not turn the lamp behind the screen down yet, so it saves no power |

## What is checked, and what is not

| Test | What it proves |
|---|---|
| `tests/test_touch.py` | both devices made up on this machine: descriptors, gestures, errors of the bus, a device that stops answering |
| `tests/test_aml.py i2c keys` | the devices and the keys for the light are found in the tables of real laptops |
| `tests/test_fkeys.py` | the keys in the desktop |
| `tests/test_laptop.py` | the whole system in a QEMU with both devices and a keyboard controller in it: pointing, tapping, sound and light keys, the service taken out and put back (`tests/qemu-i2chid/build.sh` builds that QEMU; without it only the keys are tested) |

**On a real laptop:** an HP Pavilion 15-eh1 (Ryzen 5 5500U), 2 January 2027. Its owner reports that the trackpad, the touch screen, the volume keys and
the sound work. The brightness keys are not confirmed there yet, and no other laptop has been tried. Not done: USB keyboards' own keys for sound and light, touch screens and
touchpads on USB through `touch.p` (those keep the simpler way of `kernel/hid.p`), the installer's disc, gestures of three and four
fingers, trackpads on SMBus, and the settings for the touchpad.
