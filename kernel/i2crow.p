; What is known of a trackpad or touch screen on an I2C bus: the rows kernel/i2cdev.p fills from the PC's ACPI tables and the driver
; (kernel/i2chid.p) works from, each on its own side of the system calls. Compact P-Type.
;
; IHD: word 0 how many there are (at most 4), then from word 16 on 16 words for each:
const IH_BASE 0
; where the controller's registers are, and how many bytes of them
const IH_SIZE 1
const IH_ADDR 2
; the device's address on the bus, the speed in Hz it may be talked to at, the register of its HID description
const IH_SPEED 3
const IH_REG 4
; the clock counts the tables give for that speed: high, low, data hold (0: none given)
const IH_HCNT 5
const IH_LCNT 6
const IH_HOLD 7
const IH_KIND 8
; whose controller: 1 AMD's or an older Intel one, named by the tables; 2 Intel's, a PCI device
const IH_BDF 9
const IH_NODE 10
const IH_CTRL 11
const IH_MAX 4
static IHD 1024

fn ih_get i k -> i64
  d = static IHD
  ret d.u64[16 + i * 16 + k]
endfn

fn ih_set i k v
  d = static IHD
  d.u64[16 + i * 16 + k] = v
endfn

fn ih_count -> i64
  d = static IHD
  ret d.u64[0]
endfn

